"""Voci e corpo delle figure delle cripte (docs/dungeon.md → «Le figure delle cripte»).

Uso: AUDIO_SRC=<cartella delle sorgenti> python tools/audio/build_crypt_sounds.py [gaunt…]
Uscita: assets/third_party/freesound/crypts/ e randomizer in game/world/enemies/sounds/.
Lo Scarno: aria in una gola secca. Non ringhia mai: aspira, sibila, urla sottile; sotto, ossa che schioccano e unghie sulla pietra.
Il draugr ha il rantolo basso, lui sta un'ottava sopra: al buio si capisce chi c'è.
Tempi presi dalle clip (tools/sculpt/gaunt_clips.py): ogni verso monta sul colpo che annuncia (LANDS), poi check_sync.py.
"""
import sys

from sound_kit import *

OUT = FS / "crypts"
RES = "game/world/enemies/sounds"
ONLY = sys.argv[1:]
SHRIEK = 442564      # due urla roche e sottili
WAIL = 433735        # urla soffiate, che salgono
GASP = 511256        # aria presa di colpo, vera
SUCK = 487070        # sangue succhiato
RASP = 189281        # respiro roco vicino al microfono
BARK = 377337        # versi corti di gola
SCREECH = 196128     # urla quasi fischiate
KNUCKLES = 653113    # collo e dita che scrocchiano
BONES = 621977       # ossa che schioccano

LANDS = {"gaunt_rake": 0.42, "gaunt_frenzy": 0.42, "gaunt_bite": 0.56, "gaunt_leap": 1.05, "gaunt_leaps": 1.05, "gaunt_pounce": 0.95,
         "gaunt_inhale": 1.20}

names: dict[str, list[str]] = {}


def L(x):
    return level(x, -20)


def out(group, i, x, lufs, note, wet=-13.0, **kw):
    f = OUT / f"{group}_{i:02d}.ogg"
    save(room(x, "pietra", wet) if wet else x, f, lufs, note, **kw)
    names.setdefault(group, []).append(f.relative_to(ROOT).as_posix())


def bend(x, points):
    """Altezza che cambia nel verso: [(secondi, semitoni)…] a spezzata, a nastro."""
    t = np.arange(len(x)) / SR
    way = np.cumsum(2 ** (np.interp(t, [p[0] for p in points], [p[1] for p in points]) / 12))
    way = way[way < len(x) - 1]
    return np.interp(way, np.arange(len(x)), x).astype(np.float32)


# --- la gola ----------------------------------------------------------------------------------------------------------

def shriek(part, a, d, st=0.0):
    return rec(SHRIEK, (0.04, 1.74)[part] + a, d, st, af="highpass=f=190")


def wail(a, d, st=0.0):
    return rec(WAIL, a, d, st, af="highpass=f=240,lowpass=f=8500")


def gasp(i, st=0.0, d=1.1):
    """Aria presa di colpo: comincia piano e si strozza in fondo, un secondo circa; o solo i primi `d` secondi."""
    a, whole = ((38.0, 1.02), (45.12, 0.95), (51.88, 1.10))[i % 3]
    return fade(rec(GASP, a, whole, st, af="highpass=f=280,lowpass=f=9000")[:int(d * SR)], 0.05, 0.05)


def sigh(i, d, st=0.0):
    """L'aria che esce tutta."""
    return fade(rec(GASP, (40.55, 47.1)[i % 2], d, st, af="highpass=f=220,lowpass=f=7000"), 0.15, d * 0.6)


def rasp(a, d, st=3.0):
    return fade(rec(RASP, a, d, st, af="highpass=f=260,lowpass=f=8000"), 0.1, 0.2)


def suck(a, d, st=0.0):
    return rec(SUCK, a, d, st, af="highpass=f=160")


def bark(i, st=5.0):
    a, d = ((14.02, 0.30), (14.52, 0.42), (13.18, 0.28))[i % 3]
    return fade(rec(BARK, a, d, st, af="highpass=f=260"), 0.008, 0.14)


# --- il corpo ---------------------------------------------------------------------------------------------------------

def crack(i, st=0.0):
    sid, a = ((KNUCKLES, 7.40), (KNUCKLES, 8.165), (BONES, 0.205), (KNUCKLES, 8.31), (BONES, 0.478), (KNUCKLES, 9.515), (BONES, 0.80), (KNUCKLES, 0.565))[i % 8]
    return fade(rec(sid, a, 0.10, st, af="highpass=f=130"), 0.001, 0.07)


def cracks(times, st=0.0, first=0, db=0.0):
    """Una fila di scrocchi, mai due uguali di seguito: [(secondo, dB)…]."""
    return [(L(crack(first + k, st - 1.5 * (k % 3))), t, g + db) for k, (t, g) in enumerate(times)]


def palms(i, st=-2.0):
    """Mani aperte sulla pietra, e le unghie subito dietro."""
    slap = own(f"third_party/freesound/footstep_rock_{(2, 5, 8, 12)[i % 4]:02d}.ogg", 0.0, 0.3, st)
    nails = place([(L(crack(i + k, 7.0)), 0.016 * k, -3.0 * k) for k in range(3)], 0.16)
    return place([(L(fade(slap, 0.001, 0.15)), 0.0, 0), (L(nails), 0.01, -9)], 0.35)


def claws(at, i, db=0.0):
    """Unghiata nell'aria: il massimo del fruscio appena prima dell'impatto in `at`."""
    x = fade(own(f"third_party/freesound/blows/swing_blade_{i % 4 + 1:02d}.ogg", st=2.0 + (i % 3)), 0.004, 0.08)
    s = at - 0.045 - peak_time(x)
    return (L(x[int(max(0.0, -s) * SR):]), max(0.0, s), db)


def rising(x, top, low=-14.0, after=-9.0):
    """Cresce fino al secondo `top`, poi si lascia andare."""
    return curve(x, [(0.0, low), (top * 0.55, low * 0.45), (top, 0.0), (top + 0.12, -2.0), (len(x) / SR, after)])


# --- lo Scarno --------------------------------------------------------------------------------------------------------

def idle(i):
    if i == 0:      # l'aria entra piano, un osso, l'aria esce
        return place([(L(rasp(8.45, 1.25)), 0.0, -2), (L(sigh(0, 1.5, 2.0)), 1.15, -5)] + cracks([(1.02, -9)], first=3), 2.5)
    if i == 1:      # tre fiati corti, come chi fiuta
        return place([(L(gasp(1, 5.0, 0.32)), 0.0, -5), (L(gasp(2, 6.0, 0.28)), 0.40, -4), (L(gasp(0, 4.0, 0.40)), 0.76, -2),
                      (L(rasp(25.3, 0.9)), 1.15, -4)], 2.2)
    return place([(L(fade(wail(0.55, 1.0, -4.0), 0.3, 0.5)), 0.0, -7), (L(rasp(11.4, 1.2, 4.0)), 0.2, -2)] + cracks([(1.35, -7), (1.47, -10)], first=5), 2.0)


def alert(i):
    v = [(L(fade(wail(1.92, 1.40, 1.0), 0.02, 0.5)), 0.0, 0), (L(fade(shriek(0, 0.0, 1.1, 2.0), 0.02, 0.5)), 0.02, -4)] if i == 0 else \
        [(L(fade(wail(5.42, 1.30, 1.5), 0.02, 0.5)), 0.0, 0), (L(fade(shriek(1, 0.05, 1.15, 3.0), 0.03, 0.5)), 0.03, -4)]
    return place(v + cracks([(0.0, -8)], first=i), 1.6)


def hurt(i):
    return place([(L(bark(i)), 0.03, 0), (L(fade(shriek(i % 2, 0.12 + 0.2 * i, 0.32, 4.0 + i), 0.01, 0.2)), 0.04, -3)] + cracks([(0.0, -7)], first=i), 0.55)


def death(i):
    """L'urlo cade di tono e si spezza a 0,95 quando la schiena tocca; esce l'aria; a 1,80 l'ultimo scatto delle ossa."""
    v = bend(shriek(1, 0.0, 1.30, 3.0) if i == 0 else wail(6.7, 1.30, 3.0), [(0.0, 1.0), (0.45, 0.0), (0.95, -7.0)])[:int(0.98 * SR)]
    back = own("third_party/freesound/blows/body_bone_01.ogg" if i == 0 else "third_party/freesound/blows/body_bone_03.ogg", 0.0, 0.5, -5.0)
    return place([(L(fade(v, 0.01, 0.07)), 0.02, 0), (L(fade(back, 0.001, 0.3)), 0.945, 1), (L(own("third_party/freesound/barrow/bones_02.ogg", 0.0, 0.7)), 0.97, -5),
                  (L(sigh(1, 1.2, -1.0)), 1.08, -6)] + cracks([(1.80, -2), (1.86, -5), (1.97, -8), (2.20, -13)], first=2, st=-2.0), 2.6)


def rake(i):
    v = [lambda: shriek(0, 0.0, 0.95, 3.0), lambda: shriek(1, 0.2, 0.95, 1.5), lambda: wail(6.35, 1.0, 2.5)][i]()
    v = curve(fade(v, 0.06, 0.25), [(0, -13), (0.26, -5), (0.40, 0), (0.50, -7), (0.64, -9), (0.78, -2), (0.95, -12)])
    return place([(L(v), 0.03, 0), claws(0.42, i, 1), claws(0.80, i + 1, 0)] + cracks([(0.10, -10)], first=i), 1.15)


def frenzy():
    """Quattro unghiate, un guaito l'una sempre più in alto, poi l'aria che manca: da lì è scoperto."""
    p = []
    for k, t in enumerate((0.42, 0.72, 1.02, 1.32)):
        cry = rising(fade(shriek(k % 2, 0.10 + 0.22 * k, 0.34, 2.0 + 1.2 * k), 0.03, 0.12), 0.16)
        p += [(L(cry), t - 0.17, -1 + 0.7 * k), claws(t, k, 0)]
    p += [(L(gasp(k, 3.0 - k, (0.42, 0.40, 0.46)[k])), t, g) for k, (t, g) in enumerate(((1.62, -2), (2.12, -4), (2.60, -7)))]
    return place(p, 3.05)


def bite():
    """Il fiato si riempie, poi i denti che si chiudono: due schiocchi attaccati e la carne sotto."""
    return place([(L(rising(gasp(0, 4.0, 0.55), 0.5)), 0.03, -2), (L(fade(shriek(0, 0.2, 0.4, 4.0), 0.03, 0.2)), 0.42, -7),
                  (L(fade(suck(4.92, 0.25, -2.0), 0.002, 0.15)), 0.565, -3)] + cracks([(0.55, 3), (0.572, 1)], st=-3.0), 1.0)


def jump(at, i):
    """Le ginocchia si piegano e schioccano, l'urlo parte coi piedi (mezzo secondo prima), le mani arrivano in `at`."""
    v = [lambda: shriek(0, 0.0, 0.85, 1.0), lambda: wail(6.45, 0.9, 1.5), lambda: shriek(1, 0.1, 0.9, 3.0)][i % 3]()
    air = fade(own(f"third_party/freesound/blows/swing_heavy_{i % 3 + 1:02d}.ogg", st=2.0), 0.02, 0.1)
    return [(L(rising(fade(v, 0.02, 0.2), 0.25, -8.0, -7.0)), at - 0.52, 0), (L(air), max(0.0, at - 0.22 - peak_time(air)), -4), (L(palms(i, -4.0)), at, 0)]


def leap(i):
    return place(jump(1.05, i) + [(L(gasp(i, 2.0, 0.5)), 0.02, -4)] + cracks([(0.12, -4), (0.23, -6), (0.31, -3)], first=i), 1.5)


def leaps():
    p = [(L(gasp(1, 2.0, 0.5)), 0.02, -4)] + cracks([(0.12, -4), (0.23, -6), (0.31, -3), (1.32, -5), (2.42, -4)])
    for k, t in enumerate((1.05, 2.15, 3.25)):
        p += [(x, s, g + 0.8 * k) for x, s, g in jump(t, k)]
    p += [(L(gasp(k, 2.0 - k, 0.44)), 3.70 + 0.55 * k, -2 - 2.5 * k) for k in range(3)]
    return place(p, 5.5)


def pounce(i):
    """Corre basso, quattro fiati col passo; si stacca urlando e atterra in `LANDS`."""
    p = [(L(gasp(k + i, 5.0 + k, 0.14)), 0.06 + 0.16 * k, -6 + k) for k in range(4)]
    return place(p + [(L(rising(fade(shriek(i, 0.0, 0.75, 2.5), 0.02, 0.2), 0.24, -10.0)), 0.70, 0), claws(0.95, i + 2, 0), (L(palms(i)), 0.99, -5)], 1.5)


def inhale():
    """L'aria corre dentro sempre più in fretta per 1,20 s, poi il sorso."""
    air = curve(fade(suck(14.75, 2.0, 7.0), 0.15, 0.03)[:int(1.2 * SR)], [(0, -18), (0.6, -7), (1.15, 0)])
    deep = curve(fade(rec(GASP, 38.0, 1.02, -4.0, af="highpass=f=200,lowpass=f=8000"), 0.2, 0.05)[:int(1.18 * SR)], [(0, -10), (1.1, 0)])
    return place([(L(air), 0.0, 0), (L(deep), 0.02, -2), (L(fade(wail(1.95, 1.2, -5.0), 0.5, 0.1)), 0.05, -10),
                  (L(fade(suck(3.55, 0.45, -3.0), 0.005, 0.15)), 1.20, 2), (L(sigh(0, 0.9, 1.0)), 1.55, -5)], 2.35)


def scream():
    """La furia: parte già piena, tre gole insieme, e la cripta la rimanda. A 1,08 (1,66 della clip) ricade sulle mani."""
    return place([(L(fade(shriek(1, 0.0, 1.55, -1.5), 0.006, 0.6)), 0.0, 0), (L(fade(wail(6.60, 1.40, 0.0), 0.006, 0.5)), 0.0, -2),
                  (L(fade(rec(SCREECH, 0.12, 1.6, -4.0, af="highpass=f=300,lowpass=f=5000"), 0.02, 0.8)), 0.0, -12), (L(palms(1, -5.0)), 1.08, -3)], 2.0)


def drop():
    """In piedi, la testa di lato: il corpo si rimonta a scatti e cade sulle mani a 1,18."""
    p = cracks([(0.04, -3), (0.16, -7), (0.33, -4), (0.45, -8), (0.52, -5), (0.70, -2), (0.79, -6), (0.86, -4), (0.95, -7), (1.03, -5)], st=-2.0)
    return place(p + [(L(sigh(0, 1.0, -2.0)), 0.1, -12), (L(palms(0, -5.0)), 1.18, 1), (L(palms(2, -4.0)), 1.24, -4)] + cracks([(1.34, -9), (1.52, -12)], first=5), 1.8)


def drink(i):
    return place([(L(fade(suck((4.92, 8.2)[i], 0.55, 2.0), 0.005, 0.15)), 0.0, 0), (L(fade(suck(13.55, 0.35, -4.0), 0.005, 0.12)), 0.42, -1), (L(sigh(i, 0.6, 3.0)), 0.7, -7)], 1.25)


def step(i):
    return place([(L(palms(i, 1.0)), 0.0, 0), (L(crack(i + 2, -4.0)), 0.05, -13)], 0.3)


def gaunt():
    note = "gola secca"
    for i in range(3):
        out("gaunt_idle", i + 1, idle(i), -22, "respiro sottile che entra e che esce, un osso che si assesta", lead=None)
        out("gaunt_hurt", i + 1, hurt(i), -20, "guaito corto, solo voce e un osso", squeeze=True, lead=None)
        out("gaunt_rake", i + 1, rake(i), -18, "urlo che sale, unghiate a 0,42 e 0,80 s", squeeze=True, lead=None)
    for i in range(2):
        out("gaunt_alert", i + 1, alert(i), -17, "ti ha visto: urlo soffiato", wet=-10.0, squeeze=True)
        out("gaunt_death", i + 1, death(i), -18.5, "urlo che cade di tono, la schiena a terra a 0,95 s, l'aria che esce, l'ultimo scatto a 1,80 s", squeeze=True, lead=None)
        out("gaunt_leap", i + 1, leap(i), -17.5, "ginocchia che schioccano, urlo allo stacco, mani a terra a 1,05 s", squeeze=True, lead=None)
        out("gaunt_pounce", i + 1, pounce(i), -17.5, "quattro fiati di corsa, urlo, unghie a 0,95 s", squeeze=True, lead=None)
        out("gaunt_drink", i + 1, drink(i), -20, "beve: due sorsi e un sospiro", squeeze=True)
    out("gaunt_frenzy", 1, frenzy(), -17, "quattro unghiate a 0,42 0,72 1,02 1,32 s, poi senza fiato", squeeze=True, lead=None)
    out("gaunt_leaps", 1, leaps(), -17, "tre salti, mani a terra a 1,05 2,15 3,25 s, poi senza fiato", squeeze=True, lead=None)
    out("gaunt_bite", 1, bite(), -18, "aria presa di colpo, denti a 0,56 s", squeeze=True, lead=None)
    out("gaunt_inhale", 1, inhale(), -17, "aspira sempre più forte, il sorso a 1,20 s", squeeze=True, lead=None)
    out("gaunt_shriek", 1, scream(), -15.5, "la furia: tre gole insieme nella cripta", wet=-7.0, squeeze=True)
    out("gaunt_breath", 1, place([(L(gasp(1, -1.0)), 0.0, 0), (L(rasp(26.6, 0.7, 4.0)), 0.25, -9)], 1.1), -18, f"la prima aria dopo secoli, {note}", squeeze=True)
    out("gaunt_drop", 1, drop(), -18, "ossa che si rimontano, mani a terra a 1,18 s", squeeze=True, lead=None)
    for i in range(4):
        out("gaunt_step", i + 1, step(i), -26, "mano e unghie sulla pietra", wet=0)


for make in (gaunt,):
    if not ONLY or make.__name__ in ONLY:
        make()
licence(OUT, "tools/audio/build_crypt_sounds.py", when="2026-12-28")
SINGLE = ("gaunt_breath", "gaunt_drop")
for g, files in names.items():
    if g not in SINGLE:
        bank(f"{RES}/{g}.tres", files, 1.08 if "step" in g else 1.04 if g in LANDS else 1.06, 1.5, LANDS.get(g, 0.0))
