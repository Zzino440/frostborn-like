# Suoni di fucina e banco (docs/gameplay.md -> «Stazioni e metallo»). Serve ffmpeg nel PATH.
# Scelti da Claude su richiesta dell'utente («vedi tu», 2026-12-18) dall'ascolto in prova_fucina; criteri:
# fuoco = la stufa chiusa (più vicina a una fornace), tratto di 12 s con meno scoppi forti, scoppi smorzati, loop senza giunta;
# mantice = soffi umani -8 semitoni senza inspiro, passa-basso (aria spinta, non voce); pronto = tintinnio Kenney + sfrigolio
# (i due tratti più «sibilanti»: energia sopra 3 kHz 0,39); sega e pialla = colpi interi a timbro medio, niente estremi.
# Uso: python tools/audio/build_forge_sounds.py "<Downloads/Game Dev>" assets/third_party/freesound
import subprocess, sys, os, numpy as np

root, out = sys.argv[1], sys.argv[2]
FS = os.path.join(root, "free sounds", "forge")
DW = os.path.join(root, "free sounds", "Darkworld Audio - Survival Effects [Free]", "Human")
KN = os.path.join(root, "kenney_impact-sounds", "Audio")
sr = 44100

STOVE = "fire_stove_mcmikai_532191.ogg"
SIZZLE = [("quench_jokallset_395864.ogg", 2.0, 2.2), ("blacksmith_workshop_filmbakery_137836.ogg", 118.0, 2.2)]
CLINK = ["impactMetal_light_001.ogg", "impactMetal_light_003.ogg"]
BREATH = [1, 2, 3]                                   # HumanBreathingOut N
SAW_WIN = 80.0                                       # colpi cercati in handsaw da 6 s per 80 s (come nell'ascolto)
SAW = [6, 8, 9, 10, 12, 14]                          # numeri dell'ascolto D_sega
# pialla: n-esimo colpo nella sua registrazione (ascolto E_pialla: lunga 03/04/06; n5 12/14/08 = 6°/8°/2° colpo)
PLANE_IDX = {"plane_jointer_svanne78_204403.ogg": [3, 4, 6], "plane_victor5_deqsterslab_847374.ogg": [6, 8, 2]}


def load(f, af=""):
    a = ["ffmpeg", "-v", "error", "-i", f, "-ac", "1", "-ar", str(sr)] + (["-af", af] if af else []) + ["-f", "f32le", "-"]
    return np.frombuffer(subprocess.run(a, capture_output=True).stdout, np.float32).copy()


def env(x, ms=20):
    h = int(sr * ms / 1000); n = len(x) // h
    return 20 * np.log10(np.sqrt((x[:n * h].reshape(n, h) ** 2).mean(1)) + 1e-9), h


def strokes(x, min_len, max_len, thr=12):
    """Colpi = tratti sopra (20° percentile + thr) dB, uniti se le pause sono sotto 0,1 s (come cands.py dell'ascolto)."""
    db, h = env(x); base = np.percentile(db, 20); on = db > base + thr; ev = []; i = 0
    while i < len(on):
        if on[i]:
            j = i
            while j < len(on) and (on[j] or (j + 5 < len(on) and on[j:j + 5].any())):
                j += 1
            if (j - i) * h >= min_len * sr:
                ev.append((max(0, i * h - int(.03 * sr)), min(j * h + int(.08 * sr), i * h + int(max_len * sr))))
            i = j
        else:
            i += 1
    return ev


def fade(x, fi, fo):
    x = x.copy(); n = int(fi * sr); m = int(fo * sr)
    if n: x[:n] *= np.linspace(0, 1, n)
    if m: x[-m:] *= np.linspace(1, 0, m)
    return x


def level(x, rms_db, peak_db=-1.5):
    g = 10 ** (rms_db / 20) / np.sqrt((x ** 2).mean() + 1e-12)
    return x * min(g, 10 ** (peak_db / 20) / (np.abs(x).max() + 1e-9))


def soften_pops(x, over_db=12.0):
    """Gli scoppi oltre (rms del fondo + over_db) scendono a quel tetto: niente schiocchi che saltano fuori dal loop.
    Fondo = mediana dell'inviluppo a 50 ms (un tetto sull'rms mobile saliva con lo scoppio stesso e non lo toccava)."""
    db, h = env(x, 50)
    ceil = 10 ** ((np.median(db) + over_db) / 20)
    a = np.abs(x); k = int(0.003 * sr)
    pk = np.maximum.reduce([np.roll(a, i) for i in range(-k, k + 1, 8)])   # picco vicino: guadagno che non segue l'onda
    g = np.minimum(1.0, ceil / (pk + 1e-9))
    g = np.convolve(g, np.ones(2 * k) / (2 * k), "same")
    y = x * np.minimum(g, 1.0)
    c = 2 * ceil                                    # quel che sfugge al guadagno: tetto morbido (tanh) a +6 dB
    return np.where(np.abs(y) > c, np.sign(y) * c * (1 + np.tanh(np.abs(y) / c - 1)), y)


def save(x, name):
    p = os.path.join(out, name); os.makedirs(os.path.dirname(p), exist_ok=True)
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(sr), "-ac", "1", "-i", "-",
                    "-c:a", "libvorbis", "-q:a", "6", p], input=x.astype(np.float32).tobytes())
    print(name, f"{len(x) / sr:.2f}s")


def mix(*layers):
    n = max(int(t * sr) + len(s) for s, t, _ in layers); y = np.zeros(n, np.float32)
    for s, t, g in layers:
        i = int(t * sr); y[i:i + len(s)] += s * 10 ** (g / 20)
    return y


# Fuoco: tratto di 13 s con lo scarto più piccolo tra scoppi e fondo, poi loop con dissolvenza incrociata di 1 s.
x = load(os.path.join(FS, STOVE), "highpass=f=60")
db, h = env(x, 50); L = int(13 * sr / h); best = None
for i in range(0, len(db) - L, 10):
    w = db[i:i + L]; score = w.max() - np.median(w)
    if best is None or score < best[0]:
        best = (score, i)
t0 = best[1] * h; print(f"fuoco: tratto da {t0 / sr:.1f} s, scoppi {best[0]:.1f} dB sopra il fondo")
s = soften_pops(x[t0:t0 + 13 * sr])
xf = sr; body, tail = s[:-xf], s[-xf:]
r = np.linspace(0, np.pi / 2, xf)
body[:xf] = body[:xf] * np.sin(r) + tail * np.cos(r)   # la coda entra nell'inizio: giunta che non si sente
save(level(body, -24), "forge/forge_fire_loop.ogg")

# Mantice: solo l'espiro (dal primo punto entro 12 dB dal picco), -8 semitoni, passa-basso.
for k, n in enumerate(BREATH, 1):
    b = load(os.path.join(DW, f"HumanBreathingOut{n}.wav"),
             f"asetrate={sr}*{2 ** (-8 / 12):.5f},aresample={sr},lowpass=f=1800,highpass=f=80")
    db, h = env(b, 10); i = np.nonzero(db > db.max() - 12)[0][0]; j = len(db) - np.nonzero(db[::-1] > db.max() - 30)[0][0]
    save(level(fade(b[max(0, i * h - int(0.06 * sr)):j * h], 0.06, 0.25), -22), f"forge/forge_bellows_{k:02d}.ogg")

# Lingotto pronto: tintinnio, sfrigolio che entra 0,08 s dopo e si spegne in 1,4 s.
for k, ((f, t, d), c) in enumerate(zip(SIZZLE, CLINK), 1):
    z = load(os.path.join(FS, f), "highpass=f=700")[int(t * sr):int((t + d) * sr)]
    z = fade(z, 0.03, 1.4) * np.exp(-np.linspace(0, 1.6, len(z)))
    m = load(os.path.join(KN, c))
    save(level(mix((level(m, -18), 0, 0), (level(z, -22), 0.08, 0)), -19), f"forge/forge_ready_{k:02d}.ogg")

# Banco: colpi di sega e passate di pialla, 0,9 s al massimo.
saw = load(os.path.join(FS, "handsaw_383725.ogg"), "highpass=f=100")[6 * sr:int((6 + SAW_WIN) * sr)]
ev = strokes(saw, 0.25, 1.2)
for n in SAW:
    a, b = ev[n - 1]
    save(level(fade(saw[a:a + min(b - a, int(0.9 * sr))], 0.01, 0.15), -25), f"crafting/craft_work_saw_{n:02d}.ogg")
k = 1
for f, idx in PLANE_IDX.items():
    p = load(os.path.join(FS, f), "highpass=f=100"); ev = strokes(p, 0.25, 1.6)
    for n in idx:
        a, b = ev[n - 1]
        save(level(fade(p[a:a + min(b - a, int(0.9 * sr))], 0.01, 0.15), -26), f"crafting/craft_work_plane_{k:02d}.ogg"); k += 1
