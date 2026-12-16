# Versi del lupo montati a strati dai pezzi scelti a orecchio in prova_lupo (export_wolf_candidates.py).
# Scelte dell'utente (2026-12-16): ringhio 12-17; guaito 1, 2, 11, 12 (troppo impauriti da soli: abbassati e
# mischiati al ringhio); morte 4, 5, 6, 13 + tonfo della caduta; ululato 1, 2, 3 accorciati; morsi da rendere "veri".
# Uscita: OUT/<suono>_NN.ogg. Tempi presi dalle clip del lupo: impatto del morso 0,38 s (creature_wolf_base_bite_v01),
# a terra nella morte ~0,68 s (wolf_dead), ululato wolf_idle1 5,0 s.
import subprocess, os, sys, glob, numpy as np
G = "C:/Users/Zzino/Downloads/Game Dev"
SRC = G + "/free sounds/wolf"
PROVA = G + "/prova_lupo"
K = G + "/kenney_impact-sounds/Audio"
D = G + "/free sounds/Darkworld Audio - Survival Effects [Free]"
OUT = sys.argv[1] if len(sys.argv) > 1 else PROVA + "/v1"
SR = 44100

BITE_AT = 0.38
FALL_AT = 0.68
HOWL_LEN = 4.6

def load(f, semitones=0.0):
    af = []
    if semitones:
        r = 2 ** (semitones / 12)
        af = ["-af", f"asetrate={SR * r:.0f},aresample={SR},atempo={1 / r:.4f}"]
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", f, "-ac", "1", "-ar", str(SR)] + af + ["-f", "f32le", "-"],
                         capture_output=True).stdout
    return np.frombuffer(raw, np.float32).copy()

def piece(fam, n):
    """(file, inizio, durata) del pezzo numero n di prova_lupo/<fam>."""
    for line in open(f"{PROVA}/{fam}/_sorgenti.txt"):
        k, f, s, d = line.split("\t")
        if int(k) == n:
            return f"{SRC}/{f}", float(s), float(d)

def cut(fam, n, semitones=0.0, length=None, offset=0.0):
    f, s, d = piece(fam, n)
    x = load(f, semitones)
    a = int((s + offset) * SR); b = a + int((length or d) * SR)
    return x[a:b].copy()

def onset(x):
    hop = 220; n = len(x) // hop
    db = 20 * np.log10(np.sqrt(np.mean(x[:n * hop].reshape(n, hop) ** 2, 1)) + 1e-9)
    return int(np.argmax(db > db.max() - 15)) * hop

def fade(x, fin=0.005, fout=0.1):
    x = x.copy(); i = int(fin * SR); o = min(int(fout * SR), len(x))
    if i: x[:i] *= np.linspace(0, 1, i)
    if o: x[-o:] *= np.linspace(1, 0, o)
    return x

def rms(x): return np.sqrt(np.mean(x ** 2)) + 1e-9
def level(x, db): return x * (10 ** (db / 20) / rms(x))

def place(parts, total):
    """parts: (segnale, tempo s, dB relativi). Somma su una traccia lunga total s."""
    out = np.zeros(int(total * SR), np.float32)
    for x, t, g in parts:
        a = int(t * SR); x = x[:len(out) - a] * 10 ** (g / 20)
        out[a:a + len(x)] += x
    return out

# Colla comune a tutti i versi, perché gli strati sembrino un suono solo: stessa piccola stanza (coda di bosco
# 0,35 s, rumore che decade, scuro) sotto ogni strato, poi passa-alto/passa-basso e compressione leggera sul totale.
_rng = np.random.default_rng(7)
_n = int(0.35 * SR)
IR = _rng.standard_normal(_n).astype(np.float32) * np.exp(-np.linspace(0, 7, _n)).astype(np.float32)
IR = np.convolve(IR, np.ones(12, np.float32) / 12, "same")   # più scura
IR /= np.sqrt(np.sum(IR ** 2))
WET_DB = -13
BUS = "highpass=f=70,lowpass=f=9000,acompressor=threshold=-24dB:ratio=3:attack=4:release=90:makeup=2"

def glue(x):
    n = len(x) + len(IR)
    wet = np.fft.irfft(np.fft.rfft(x, n) * np.fft.rfft(IR, n), n)[:n].astype(np.float32)
    out = np.zeros(n, np.float32); out[:len(x)] = x
    return out + wet * (rms(x) / rms(wet[:len(x)]) * 10 ** (WET_DB / 20))

def write(x, name, db=-18, bus=True):
    if bus:
        x = glue(x)
        raw = subprocess.run(["ffmpeg", "-v", "error", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-", "-af", BUS,
                              "-f", "f32le", "-"], input=x.astype(np.float32).tobytes(), capture_output=True).stdout
        x = np.frombuffer(raw, np.float32).copy()
    x = level(x, db); pk = np.abs(x).max()
    if pk > 0.89: x = x * (0.89 / pk)
    os.makedirs(OUT, exist_ok=True)
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-",
                    "-c:a", "libvorbis", "-q:a", "6", f"{OUT}/{name}.ogg"], input=x.astype(np.float32).tobytes(), check=True)

GROWLS = [12, 13, 14, 15, 16, 17]
YELPS = [1, 2, 11, 12]
DEATHS = [4, 5, 6, 13]
SNAPS = [1, 4, 13, 16]
PUNCH = [D + f"/Combat/DesignedPunch{i}.wav" for i in (1, 2, 3, 4)]

def raw(sid, start, length):
    """Tratto di una registrazione di free sounds/wolf per id Freesound."""
    x = load(glob.glob(f"{SRC}/{sid}__*.ogg")[0])
    return x[int(start * SR):int((start + length) * SR)].copy()

# Carne del morso (foley vero, CC0): colpi di carne + strappo corto. Caduta del corpo: cadute vere su foglie e terra
# (il «colpo morbido» di Kenney suonava come un tamburo). Tempi degli eventi misurati con export_wolf_candidates.events.
FLESH = [raw(344409, 0.92, 0.3), raw(344409, 2.56, 0.3), raw(344409, 4.09, 0.35), raw(779805, 0.0, 0.3)]
SLAP = raw(540077, 0.10, 0.3)
TEAR = raw(762900, 0.11, 0.3)
FALLS = [raw(853591, 10.72, 0.7), raw(853591, 12.0, 0.6), raw(853591, 0.6, 0.75), raw(853591, 8.39, 0.7)]
HEAVY = raw(504626, 0.1, 1.0)

def head(x, length):
    s = onset(x); return x[s:s + int(length * SR)]

# 1. Ringhio di avvistamento: i pezzi scelti così come sono, stesso cane = stessa voce.
for i, n in enumerate(GROWLS, 1):
    write(fade(cut("a_ringhio", n), 0.02, 0.2), f"wolf_growl_{i:02d}")

# 2. Morso, in due parti (v5, 2026-12-16: attacco della v3 tenuto dall'utente, carne della v4).
#    Attacco (sempre): ringhio che cresce + schiocco all'impatto (0,38 s). Carne (solo se prende il PG, suonata sul PG):
#    morso di animale grosso nella carne, scricchiolio umido (foley su peperone), denti sull'osso, colpo e strappo.
def soften(x, hz=4500):
    """Passa-basso a un polo: toglie lo scrocchio acuto dell'impatto."""
    a = np.exp(-2 * np.pi * hz / SR); y = np.empty_like(x); v = 0.0
    for k in range(len(x)): v = (1 - a) * x[k] + a * v; y[k] = v
    return y

CHOMP = raw(467701, 0.38, 0.75)                     # morso di animale grosso nella carne
CRUNCH = [raw(831735, t, 0.45) for t in (2.01, 4.0, 5.37, 19.52)]
BONE = raw(445987, 0.12, 0.35)
for i in range(4):
    # attacco come nella v3 (scelta dell'utente): ringhio che cresce + schiocco. Niente zuffa di cani sotto:
    # sono più cani insieme e «sembra che mordano più lupi».
    lead = fade(head(cut("a_ringhio", GROWLS[i + 2], semitones=-1), BITE_AT + 0.15), 0.12, 0.12)
    lead *= np.linspace(0.4, 1.0, len(lead))
    snap = fade(head(cut("b_morso", SNAPS[i], semitones=-4), 0.15), 0.008, 0.06)   # più grave: era troppo acuto
    bite = [(level(lead, -20), 0.0, 0), (level(snap, -20), BITE_AT - 0.01, -8)]
    write(place(bite, 0.75), f"wolf_bite_{i + 1:02d}")
    # carne della v4 (solo se prende il PG): morso nella carne, scricchiolio, osso, colpo e strappo
    chomp = fade(head(CHOMP if i % 2 == 0 else
                      load(glob.glob(f"{SRC}/467701__*.ogg")[0], semitones=-1.5)[int(0.38 * SR):int(1.13 * SR)], 0.6), 0.025, 0.3)
    # v7: impatto più morbido («troppo violento»): attacchi sfumati in 20-25 ms, colpo e osso più bassi, acuti smussati
    crunch = fade(head(CRUNCH[i], 0.4), 0.02, 0.2)
    bone = fade(head(BONE, 0.3), 0.02, 0.15)
    thud = fade(head(FLESH[i], 0.3), 0.025, 0.12)
    tear = fade(head(TEAR if i % 2 else SLAP, 0.25), 0.02, 0.12)
    flesh = [(level(chomp, -20), 0.0, 0), (level(crunch, -20), 0.0, -8), (level(bone, -20), 0.0, -15),
             (level(thud, -20), 0.0, -8), (level(tear, -20), 0.01, -12)]
    flesh = [(soften(x), t, g) for x, t, g in flesh]
    write(place(flesh, 0.7), f"wolf_bite_flesh_{i + 1:02d}", -19)
    # anteprima intera per l'ascolto (in gioco sono due suoni: la carne solo se il morso prende)
    write(place(bite + [(x, t + BITE_AT - 0.01, g - 3) for x, t, g in flesh], 1.15), f"_ascolto_morso_intero_{i + 1:02d}")

# 3. Colpito: colpo sordo + guaito più grave (-3 semitoni, meno «cagnolino») + coda di ringhio: ferito ma arrabbiato.
for i, n in enumerate(YELPS):
    thud = fade(head(load(PUNCH[(i + 1) % 4]), 0.25), 0.002, 0.1)
    yelp = fade(head(cut("c_guaito", n, semitones=-3), 0.35), 0.003, 0.12)
    tail = fade(head(cut("a_ringhio", GROWLS[i], semitones=-1), 0.55), 0.08, 0.3)   # entra sotto il guaito
    write(place([(level(thud, -20), 0.0, -2), (level(yelp, -20), 0.0, -3), (level(tail, -20), 0.1, -2)], 0.75),
          f"wolf_hurt_{i + 1:02d}")

# 4. Morte: guaito grave al colpo, tonfo del corpo a terra (0,68 s) con fruscio d'erba, lamento che si spegne.
for i, n in enumerate(DEATHS):
    yelp = fade(head(cut("c_guaito", YELPS[i], semitones=-3), 0.7), 0.003, 0.4)   # si allunga fino alla caduta
    body = fade(head(FALLS[i], 0.7), 0.002, 0.25)          # caduta vera con foglie schiacciate
    grass = fade(head(HEAVY, 0.6), 0.002, 0.25)            # peso: caduta pesante su terra, sotto
    moan = cut("d_morte", n, semitones=-2)
    moan = fade(moan[:int(1.8 * SR)], 0.25, 1.0)   # entra piano mentre cade
    write(place([(level(yelp, -20), 0.0, -2), (level(body, -20), FALL_AT, 1), (level(grass, -20), FALL_AT, -7),
                 (level(moan, -20), FALL_AT - 0.05, -5)], 2.6), f"wolf_death_{i + 1:02d}")

# 5. Ululato: lupo vero lontano, tagliato a HOWL_LEN s (sotto i 5,0 s della clip wolf_idle1) con coda sfumata.
for i, n in enumerate([1, 2, 3], 1):
    x = cut("e_ululato", n)
    x = x[onset(x):][:int(HOWL_LEN * SR)]
    write(fade(x, 0.15, 1.2), f"wolf_howl_{i:02d}", -20, bus=False)   # già con l'eco vera del bosco

print("ok", OUT)
