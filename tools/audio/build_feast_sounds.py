"""Suoni delle feste (EventSounds, scheda Eroe): ognuna ha il suo strumento, così si riconosce senza guardare (2026-12-24).

Prima corni, tamburo e voce di gola stavano in tutte. Adesso i corni restano al re e al focolare che sale, e:
  livello    la lira: le tre note con cui comincia la musica del titolo (re la re), poi l'accordo intero su un tamburo
  runa       cristallo e pietra: due rintocchi quando è pronta; scalpello e poi i rintocchi che sbocciano quando si incide
  pezzo      metallo e corde sfiorate verso l'alto: corte per un raro, due ottave e una campana per un epico
  obiettivo  un tocco di legno e due note: torna spesso, deve restare piccolo
  sigillo    una campana di bronzo

Uso: python tools/audio/build_feast_sounds.py [cartella di prova]     (di base scrive in assets/third_party/freesound/progress;
     nella cartella di prova mette anche due alternative per il livello)
Non scarica niente. Lira, ciotola e tamburo si riprendono dalle musiche del progetto, dove suonano da soli: la stessa nota di
lira torna fino a otto volte, si allineano le copie e la media copre il vento. Lo scalpello è in art/sounds, vetro, campana e
legno vengono dal pacchetto Kenney Impact Sounds. Tutto CC0. Da ascoltare: scelto con le misure, non ancora a orecchio.
"""
import sys

import sound_kit
from sound_kit import *

OUT = Path(sys.argv[1]) if len(sys.argv) > 1 else FS / "progress"
KENNEY = Path.home() / "Downloads/Game Dev/kenney_impact-sounds/Audio"
P = "third_party/freesound/progress/"
L = lambda x, db=-20.0: level(x, db)
midi = lambda n: 440 * 2 ** ((n - 69) / 12)
LYRE_FROM = "«Lyre.flac» di Hedmarking - https://freesound.org/s/191883/ (note riprese da music_title_a_v01.ogg)"
BOWL_FROM = "«Singing Bowl - Soft Stick Meditative Hit» di Rimych - https://freesound.org/s/616335/ (ripresa da music_barrow_a_v01.ogg)"
DRUM_FROM = "«BASS BENDIR» di hadescolossus - https://freesound.org/s/696751/ (un colpo ripreso da music_barrow_a_v01.ogg)"
CHISEL_FROM = "«chisel in the quarry» di Artiom_Constantinov - https://freesound.org/s/841053/ (art/sounds/chisel_quarry.ogg)"
D3, A3, D4, E4, G4, A4, D5, E5, G5, A5, D6, E6, A6, D7 = 50, 57, 62, 64, 67, 69, 74, 76, 79, 81, 86, 88, 93, 98


def uses(source):
    """Segna la sorgente per LICENSE.txt, una volta per suono."""
    if source not in sound_kit._used:
        sound_kit._used.append(source)


def pack(name, st=0.0, af=""):
    """Un suono del pacchetto Kenney (CC0, fuori dal progetto)."""
    uses("«Impact Sounds» di Kenney - https://www.kenney.nl/assets/impact-sounds")
    chain = ["aresample=%d" % SR] + (["asetrate=%d" % round(SR * 2 ** (st / 12)), "aresample=%d" % SR] if st else []) + ([af] if af else [])
    cmd = ["ffmpeg", "-v", "error", "-i", str(KENNEY / (name + ".ogg")), "-af", ",".join(chain), "-ac", "1", "-ar", str(SR), "-f", "f32le", "-"]
    return np.frombuffer(subprocess.run(cmd, capture_output=True, check=True).stdout, np.float32).copy()


# --- la lira ----------------------------------------------------------------------------------------------------------
# Dove suona ogni nota nella musica del titolo (build_drum_music.py, title).
PHRASES = ((16.0, "D3 A3 D4"), (28.0, "A3 G3 F3 D3"), (41.0, "D3 A3 C4 A3"), (54.0, "D4 C4 A3 G3 D3"), (68.0, "C4 G3 F3"),
           (81.0, "D3 A3 D4 F4"), (94.0, "D4 C4 A3 D3"), (107.0, "A3 D3"))
STEP = (1.25, 1.88, 1.25, 2.5, 1.25)
PITCH = {"D3": 50, "F3": 53, "G3": 55, "A3": 57, "C4": 60, "D4": 62, "F4": 65}
LEAD = 0.09                                    # secondi prima dell'attacco in ogni nota ripresa


def takes():
    """nota -> la media delle sue copie, allineate sull'attacco."""
    x = own("audio/music/title/music_title_a_v01.ogg")
    high = fx(x, "highpass=f=500")
    at = {}
    for t, line in PHRASES:
        for k, name in enumerate(line.split()):
            at.setdefault(name, []).append(t)
            t += STEP[k % 5]
    cut = lambda sig, t, d: sig[int(t * SR):int(t * SR) + int(d * SR)]
    out = {}
    for name, times in at.items():
        first, rows = cut(high, times[0] - LEAD + 0.04, 0.35), []
        for t in times:
            near = cut(high, t - LEAD, 0.43)
            k = int(np.argmax(np.correlate(near, first, "valid")))
            same = near[k:k + len(first)]
            rows.append(cut(x, t - LEAD + k / SR - 0.04, 1.2) * float(first @ same / (same @ same)))
        out[name] = np.mean(rows, 0)
    return out


def strings(y, f0, most=16):
    """Le armoniche di una nota: (frequenza, inviluppo complesso) di quelle che escono dal vento."""
    a = int((LEAD + 0.03) * SR)
    n, seg = 2 ** 17, y[a:a + int(0.42 * SR)]
    m, f = np.abs(np.fft.rfft(seg * np.hanning(len(seg)), n)), np.fft.rfftfreq(n, 1 / SR)
    t, w = np.arange(len(y)) / SR, np.hanning(int(0.022 * SR))
    out = []
    for h in range(1, most + 1):
        near = np.where(np.abs(f - h * f0) < max(12, h * f0 * 0.025))[0]
        k = near[np.argmax(m[near])]
        floor = np.median(m[(np.abs(f - f[k]) > 25) & (np.abs(f - f[k]) < f0 * 0.45)])
        if m[k] > floor * 4:
            out.append((f[k], np.convolve(y * np.exp(-2j * np.pi * f[k] * t), w / w.sum(), "same") * 2))
    return out


LYRE = takes()
_strings = {name: strings(y, midi(PITCH[name])) for name, y in LYRE.items()}


def pluck(note, ring=1.6, soft=0.0, seed=0):
    """Una corda di lira a qualunque altezza: il tocco vero della registrazione, le sue armoniche e una coda che dura `ring`
    secondi (nel brano la nota è già sfumata a 0,7 s). `soft` = quanto è spenta in alto, in dB per armonica."""
    uses(LYRE_FROM)
    rng = np.random.default_rng(note * 10 + seed)
    low = note - 12 if note > 66 else note     # le corde acute: la stessa lira, un'ottava più piccola
    name = min(PITCH, key=lambda n: (abs(PITCH[n] - low), n))
    ratio = midi(note) / midi(PITCH[name])
    n = int((ring + 0.1) * SR)
    t = np.arange(n) / SR
    out = np.zeros(n)
    start = int(LEAD * SR)
    for h, (f, env) in enumerate(_strings[name], 1):
        if f * ratio > 9000:
            continue
        real = env[start:start + int(0.30 * SR)]
        amp = np.abs(real)
        a = np.median(amp[int(0.10 * SR):int(0.26 * SR)])          # da qui in poi la corda si spegne da sola
        fall = ring * 0.42 / (1 + 0.22 * (h - 1)) * (1 + 0.1 * rng.standard_normal())
        late = np.maximum(0, t - 0.18)
        tail = a * (0.6 * np.exp(-late / (fall * 0.55)) + 0.4 * np.exp(-late / (fall * 1.35))) * (1 + 0.05 * np.sin(2 * np.pi * (1.1 + 0.4 * h) * t + h))
        e = tail.copy()
        k = min(n, len(real))
        mix = np.clip((np.arange(k) / SR - 0.10) / 0.12, 0, 1)
        e[:k] = amp[:k] * (1 - mix) + tail[:k] * mix
        turn = np.angle(real[int(0.05 * SR)])
        out += e * np.cos(2 * np.pi * f * ratio * t + turn) * gain(-soft * (h - 1))
    x = LYRE[name]                                                   # il tocco del dito: quello che nel primo istante non è nota
    touch = fx(fade(x[start - int(0.004 * SR):start + int(0.045 * SR)], 0.001, 0.035), "highpass=f=700")
    out[:len(touch)] += touch * gain(-soft * 2)
    return L(fade(out.astype(np.float32), 0.001, ring * 0.35))


# --- gli altri --------------------------------------------------------------------------------------------------------
_bowl = own("audio/music/barrow/music_barrow_a_v01.ogg", 40.0, 3.9)
_drum = own("audio/music/barrow/music_barrow_a_v01.ogg", 34.02, 2.6, af="highpass=f=55")
_chisel = own("../art/sounds/chisel_quarry.ogg")
sound_kit._used.clear()                        # da qui ogni festa segna le sue


def crystal(note, ring=1.5):
    """Un rintocco di cristallo: la ciotola di bronzo tre o quattro ottave più piccola, con un tocco di vetro sull'attacco.
    Così in alto la registrazione finirebbe in un terzo di secondo: il colpo è il suo, poi continuano le sue due note, che
    dopo l'attacco sono pure (re e, quasi due ottave sopra, il la un po' calante che la fa suonare di bronzo)."""
    uses(BOWL_FROM)
    st, f = note - D3, midi(note)
    t = np.arange(int(ring * SR)) / SR
    y = np.zeros(len(t))
    for k, (ratio, db, fall) in enumerate(((1.0, 0, 0.34), (1.0016, -9, 0.40), (2.917, -13, 0.16), (5.556, -26, 0.08))):
        if f * ratio < 12000:
            y += np.sin(2 * np.pi * f * ratio * t + k) * np.exp(-t / (ring * fall)) * gain(db)
    y = L(fade(y.astype(np.float32), 0.004, ring * 0.3))
    hit = fx(_bowl, "asetrate=%d,aresample=%d,highpass=f=%d" % (round(SR * 2 ** (st / 12)), SR, f * 0.7))[:int(0.05 * SR)]
    glass = fx(pack("impactGlass_medium_004", note - 81.35)[:int(0.12 * SR)], "highpass=f=%d" % (f * 0.7))
    for x, db in ((hit, -8), (glass, -10)):
        y[:len(x)] += L(fade(x, 0.001, len(x) / SR * 0.7)) * gain(db)
    return L(y)


def drum(st=0.0, d=1.3):
    """Un colpo solo di tamburo a cornice."""
    uses(DRUM_FROM)
    x = fx(_drum, "asetrate=%d,aresample=%d" % (round(SR * 2 ** (st / 12)), SR)) if st else _drum
    return L(warm(fade(head(x, d), 0.001, d * 0.6), 0.6))


def coin(i, st=0.0, d=0.4):
    return L(fade(own(P + f"coin_silver_0{i}.ogg", 0.0, d, st), 0.002, d * 0.6))


def sweep(notes, step, ring=1.4, swell=6.0, seed=0):
    """Le corde sfiorate una dopo l'altra: ogni nota un filo più forte, mai a tempo perfetto."""
    rng = np.random.default_rng(40 + seed)
    out, t = [], 0.0
    for k, note in enumerate(notes):
        out.append((pluck(note, ring, 0.6, k), max(0.0, t + rng.normal(0, 0.003)), -swell * (1 - k / max(1, len(notes) - 1))))
        t += step * (1 - 0.25 * k / len(notes))
    return out


def later(parts, t, db=0.0):
    return [(x, at + t, g + db) for x, at, g in parts]


# --- le feste ---------------------------------------------------------------------------------------------------------
def level_up():
    chord = [(pluck(n, 2.3, 0.2, 5), 0.60 + 0.022 * k, g) for k, (n, g) in enumerate(((D4, -6), (A4, -5), (D5, -4), (E5, -10), (A5, -4), (D6, -2)))]
    p = [(drum(0, 0.9), 0.0, -9), (pluck(D4, 1.2, 0.2), 0.0, -4), (pluck(A4, 1.2, 0.2), 0.19, -3), (pluck(D5, 1.2, 0.2), 0.38, -2),
         (drum(-2, 1.4), 0.60, -4), (pluck(D3, 2.2), 0.60, -6), (coin(1, -3), 0.61, -17)] + chord
    p += [(crystal(D6, 1.8), 0.72, -13), (crystal(A6, 1.6), 0.88, -15), (crystal(D7, 1.4), 1.04, -19)]
    save(room(place(p, 2.5, 0.9), "sala", -12), OUT / "level_up.ogg", -18.0,
         "livello nuovo: le tre note di lira del titolo (re la re), poi l'accordo intero sul tamburo; 2,6 s", tail=36, end=0.8)


def rune_ready():
    p = [(crystal(D6, 1.1), 0.0, -2), (crystal(A6, 1.2), 0.17, -1), (crystal(D5, 1.2), 0.17, -9)]
    save(room(place(p, 1.2, 0.6), "sala", -11), OUT / "rune_ready.ogg", -20.0, "una runa da incidere: due rintocchi di cristallo; 1,5 s", tail=30, end=0.5)


def rune_carve():
    uses(CHISEL_FROM)
    bloom = [(D5, 0.90, -4), (A5, 0.97, -4), (D6, 1.05, -2), (E6, 1.15, -9), (A6, 1.26, -4), (D7, 1.40, -9)]
    p = [(L(_chisel), 0.0, 1)] + [(crystal(n, 1.7), t, g) for n, t, g in bloom] + [(pluck(D3, 1.9), 0.90, -9)]
    save(room(place(p, 2.6, 0.9), "sala", -12), OUT / "rune_carve.ogg", -18.5,
         "runa incisa: lo scalpello, poi la runa si accende in rintocchi di cristallo; 3,1 s", tail=38, end=0.8)


def goal_done():
    wood = L(fade(pack("impactWood_light_000", -3), 0.001, 0.1))
    p = [(wood, 0.0, -8), (pluck(A4, 0.7, 0.5), 0.02, -3), (pluck(D5, 0.9, 0.5), 0.14, 0)]
    save(room(place(p, 1.0, 0.5), "pietra", -12), OUT / "goal_done.ogg", -20.0, "obiettivo raggiunto: un tocco di legno e due note di lira; 0,9 s", tail=34, end=0.4)


def find_rare():
    p = [(coin(2, -3), 0.0, -5)] + later(sweep((D4, E4, G4, A4, D5), 0.055, 0.8), 0.07, -3) + [(pluck(A5, 1.1, 0.2), 0.34, 0), (coin(1), 0.34, -14)]
    save(room(place(p, 1.35, 0.6), "pietra", -11), OUT / "recipe_new.ogg", -19.0, "un pezzo raro trovato o creato: metallo e le corde della lira sfiorate verso l'alto; 1,2 s", tail=34, end=0.5)


def find_epic():
    p = [(coin(2, -5), 0.0, -5), (coin(1, -2), 0.13, -10)] + later(sweep((D4, E4, G4, A4, D5, E5, G5, A5), 0.056, 1.1), 0.08, -4)
    p += [(pluck(n, 1.8, 0.2, 9), 0.52 + 0.018 * k, g) for k, (n, g) in enumerate(((A4, -7), (D5, -5), (A5, -4), (D6, -2)))]
    p += [(L(fade(pack("impactBell_heavy_001", 3.53), 0.002, 0.6)), 0.52, -3), (coin(1, -1), 0.53, -11)]
    p += [(crystal(A6, 1.6), 0.66, -9), (crystal(D7, 1.4), 0.80, -12), (crystal(A6, 1.2), 0.98, -16)]
    save(room(place(p, 2.3, 0.9), "sala", -12), OUT / "find_epic.ogg", -18.5,
         "un pezzo epico trovato o creato: due ottave di corde sfiorate fino a una campana, coi cristalli sopra; 2,3 s", tail=36, end=0.8)


def seal_get():
    uses(BOWL_FROM)
    bronze = L(fade(pack("impactBell_heavy_001", 3.53), 0.001, 0.6))
    bowl = lambda st, d: L(fade(fx(_bowl, "asetrate=%d,aresample=%d" % (round(SR * 2 ** (st / 12)), SR))[:int(d * SR)], 0.001, d * 0.6))
    p = [(coin(3, -9), 0.0, -8), (bowl(0, 2.2), 0.05, -2), (bowl(12, 1.9), 0.05, -4), (bronze, 0.05, -5), (pluck(D3, 1.6, 0.4), 0.06, -6)]
    save(room(place(p, 1.9, 0.9), "sala", -11), OUT / "seal_get.ogg", -18.5, "un sigillo in mano: bronzo antico che suona a lungo; 2,3 s", tail=38, end=0.8)


# --- alternative (solo con una cartella di prova) ---------------------------------------------------------------------
def level_up_allegro():
    """Come quello scelto ma in maggiore (fa diesis) e di corsa: più festa, meno saga."""
    run = [(pluck(n, 1.0, 0.2), 0.075 * k, -6 + k) for k, n in enumerate((D4, 66, A4, D5, 78))]
    chord = [(pluck(n, 2.2, 0.2, 5), 0.42 + 0.02 * k, g) for k, (n, g) in enumerate(((D4, -6), (A4, -5), (D5, -4), (78, -7), (A5, -4), (D6, -1)))]
    p = [(drum(-2, 1.4), 0.42, -4), (pluck(D3, 2.0), 0.42, -6), (coin(1, -3), 0.43, -15), (crystal(D6, 1.6), 0.54, -13), (crystal(A6, 1.5), 0.68, -14)] + run + chord
    save(room(place(p, 2.3, 0.9), "sala", -12), OUT / "level_up_allegro.ogg", -18.0, "alternativa", tail=36, end=0.8)


def level_up_corto():
    """Solo l'accordo sul tamburo: mezzo secondo e via."""
    chord = [(pluck(n, 1.7, 0.2, 5), 0.03 * k, g) for k, (n, g) in enumerate(((D4, -6), (A4, -5), (D5, -4), (A5, -4), (D6, -1)))]
    p = [(drum(-2, 1.2), 0.0, -4), (pluck(D3, 1.6), 0.0, -6), (coin(1, -3), 0.01, -15), (crystal(A6, 1.4), 0.17, -13)] + chord
    save(room(place(p, 1.6, 0.7), "sala", -13), OUT / "level_up_corto.ogg", -18.0, "alternativa", tail=34, end=0.6)


if __name__ == "__main__":
    feasts = [level_up, rune_ready, rune_carve, goal_done, find_rare, find_epic, seal_get]
    for feast in feasts + ([level_up_allegro, level_up_corto] if len(sys.argv) > 1 else []):
        feast()
    if len(sys.argv) == 1:
        licence(OUT, "tools/audio/build_progress_sounds.py e build_feast_sounds.py")
