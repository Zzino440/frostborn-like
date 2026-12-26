"""Arco e freccia: corda che si tende, scocco, volo, impatto su corpo, legno, terra e pietra (docs/combat.md → «La freccia»).

Uso: AUDIO_SRC=<cartella delle sorgenti> python tools/audio/build_bow_sounds.py
Uscita: assets/third_party/freesound/bow/ e randomizer in game/systems/combat/sounds/.
Versione «Morbida», scelta a orecchio dall'utente il 2026-12-26 fra tre versioni intere del tiro. Le regole che la tengono legata:
scocco e impatti dello stesso arciere e microfono (JoeDinesSound) con la loro coda, scatti abbassati sul corpo del suono, la stessa aria
aperta per tutti («radura»), un velo di vento dallo scocco all'impatto. I volumi fra un pezzo e l'altro stanno nei file: nel gioco 0 dB.
"""
from sound_kit import *

OUT = FS / "bow"
RES = "game/systems/combat/sounds"
DRAWN = 0.87                           # secondi della tensione in cui parte la freccia (`lands`): da lì la corda si scioglie sotto lo scocco
WET = -11
L = lambda x: level(x, -20)
low_pass = lambda f: f"highpass=f=70,lowpass=f={f}:p=1,lowpass=f={f * 1.6:.0f}"


def soft(x, crest=9.0, ms=5.0):
    """Toglie lo scatto: i picchi oltre `crest` dB sul corpo del suono (inviluppo a 40 ms) si abbassano, il resto non cambia."""
    n, m = int(0.003 * SR), int(0.04 * SR)
    ease = np.hanning(n) / np.hanning(n).sum()
    slow = np.sqrt(np.convolve(x ** 2, np.ones(m) / m, "same") + 1e-12)
    peak = np.lib.stride_tricks.sliding_window_view(np.pad(np.abs(x), n // 2, mode="edge"), n // 2 * 2 + 1).max(1)[:len(x)]
    g = np.minimum(1, slow * gain(crest) / np.maximum(peak, 1e-9)) ** 0.85
    return fade((x * np.convolve(np.pad(g, n, mode="edge"), ease, "same")[n:-n]).astype(np.float32), ms / 1000, 0.0)


def strike(sid, start, length, st=0.0, f=4200, out=None, crest=8.0):
    """Un colpo da una registrazione, dal suo attacco, con la coda che si spegne in `out` secondi."""
    x = head(rec(sid, start, length + 0.3, st, af=low_pass(f)), length, 12, 0.006)
    return fade(soft(x, crest), 0.004, out or length * 0.75)


def calm(sid, total, length, st, f, n):
    """L'`n`-esimo tratto più liscio della registrazione: niente ticchettii."""
    x, w, found, got = rec(sid, 0.2, total, st, af=low_pass(f)), int(length * SR), [], []
    for q in range(0, len(x) - w, SR // 10):
        e = np.sqrt((x[q:q + w][:w // 441 * 441].reshape(-1, 441) ** 2).mean(1)) + 1e-6
        if 20 * np.log10(e.mean()) > -62:
            found.append((e.max() / np.median(e), q))
    for _, q in sorted(found):
        if all(abs(q - other) > w * 0.6 for other in got):
            got.append(q)
    return soft(x[got[n]:got[n] + w], 5)


def swell(x, length, peak):
    """Cresce e si scioglie: niente inizio né fine netti."""
    x = x[:int(length * SR)]
    t = np.linspace(0, 1, len(x))
    return (x * np.where(t < peak, np.sin(t / peak * np.pi / 2) ** 1.6, np.cos((t - peak) / (1 - peak) * np.pi / 2) ** 2)).astype(np.float32)


def breath(st, f, rise, n):
    """L'aria della freccia: vento vero, pari di volume, che si chiude mentre lei si allontana. Nessuna nota dentro."""
    g = own(f"third_party/freesound/ambience/amb_gust_{n % 2 + 1:02d}.ogg", 0, 6.0)
    a = int(np.argmax(np.convolve(g ** 2, np.ones(SR), "valid")))
    x, m = g[a:a + int(0.85 * SR)], int(0.03 * SR)
    x = x / np.sqrt(np.convolve(x ** 2, np.ones(m) / m, "same") + 1e-9) * 0.1
    near, far = (fx(x, f"highpass=f=350,lowpass=f={q * 2 ** (st / 12):.0f}:p=1,lowpass=f={q * 2 ** (st / 12):.0f}") for q in (f, f * 0.4))
    t = np.linspace(0, 1, len(x))
    return fade(((near * (1 - t) + far * t) * np.exp(-3.2 * t))[:int(0.75 * SR)].astype(np.float32), rise, 0.45)


foot = lambda n: fade(own(f"third_party/freesound/footstep_forest_{n:02d}.ogg", 0.0, 0.5, af="lowpass=f=5000:p=1"), 0.006, 0.35)
target = lambda n, f: strike((534943, 534948, 534947, 534952, 534944, 534945)[n], 0, 0.45, 0, f)


def draw(n):
    return [(L(swell(calm(536187, 8.5, 1.1, -2, 2600, n), 0.97, 0.88)), 0, 0), (L(swell(calm(555307, 17.0, 1.1, 0, 3500, n), 0.97, 0.8)), 0, -5)]


def shot(n):
    string = strike((384915, 384916, 384918)[n], 0, 0.45, 3, 2200, 0.4, 7)
    return [(L(strike((534955, 534953, 534955)[n], (1.80, 2.50, 1.80)[n], 0.42, (0, 0, -1.2)[n], 4200, 0.35, 9)), 0, 0), (L(warm(string, 0.8)), 0, -3),
            (L(breath(-1, 2520, 0.05, n)), 0.03, -8)]


def body(n):
    return [(L(target(n, 3360)), 0, 0), (L(strike(207806, (0.15, 2.15, 4.15)[n], 0.32, -2, 2520, 0.25, 7)), 0.002, -6)]


SOUNDS = {      # nome: (strati, secondi, livello, che cos'è)
    "bow_draw": (draw, 1.02, -26, "corda e cuoio che si tendono"),   # fa anche da avviso: 3 dB sopra la pagina d'ascolto
    "arrow_shot": (shot, 0.9, -21, "corda che scocca, e l'aria della freccia che va"),
    "arrow_fly": (lambda n: [(L(breath(n - 3, 2100, 0.18, n + 1)), 0, 0)], 0.8, -30, "freccia in volo"),
    "arrow_body": (body, 0.6, -20, "freccia in un corpo"),
    "arrow_wood": (lambda n: [(L(strike(534956, 0, 0.6, (0, -1.2, 1)[n], 4200, 0.5)), 0, 0), (L(target(n + 3, 2520)), 0, -7)], 0.75, -20, "freccia nel legno"),
    "arrow_ground": (lambda n: [(L(target(n + 3, 1890)), 0, 0), (L(foot((6, 27, 33)[n])), 0.004, -4)], 0.7, -23, "freccia che si pianta a terra"),
    "arrow_stone": (lambda n: [(L(strike(841529, (0.86, 1.91, 2.77)[n], 0.6, -1.5, 4200, 0.5)), 0, 0), (L(target(n + 3, 2520)), 0, -6)], 0.8, -22,
        "freccia che rimbalza sulla pietra"),
}
ROOMS["radura"] = (0.75, 2600, 0.004)
for name, (layers, seconds, lufs, note) in SOUNDS.items():
    tense = name == "bow_draw"         # a tempo con la freccia: la testa non si taglia
    files = []
    for i in range(3):
        f = OUT / f"{name}_{i + 1:02d}.ogg"
        x = room(place(layers(i), seconds, 0.3), "radura", WET - 2 * tense)
        save(x, f, lufs, note, passes=3, end=0.12 if tense else 0.25, tail=52, quiet=30, lead=None if tense else 0.0)
        files.append(f.relative_to(ROOT).as_posix())
    bank(f"{RES}/{name}.tres", files, 1.04, 1.5, DRAWN if tense else 0.0)
licence(OUT, "tools/audio/build_bow_sounds.py", "Versione «Morbida», scelta dall'utente il 2026-12-26.", heard=True)
