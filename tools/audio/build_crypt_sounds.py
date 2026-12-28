"""Voci e corpo delle figure delle cripte (docs/dungeon.md → «Le figure delle cripte»).

Uso: AUDIO_SRC=<cartella delle sorgenti> python tools/audio/build_crypt_sounds.py [gaunt swathed…]
Uscita: assets/third_party/freesound/crypts/ e randomizer in game/world/enemies/sounds/.
Lo Scarno: aria in una gola secca. Non ringhia mai: aspira, sibila, urla sottile; sotto, ossa che schioccano e unghie sulla pietra.
Il draugr ha il rantolo basso, lui sta un'ottava sopra: al buio si capisce chi c'è.
Il Veglio: non ha più voce, sussurra in due (la seconda un'ottava sotto); quando chiama è vento in un camino. Sotto, stoffa e ferro.
Tempi presi dalle clip (tools/sculpt/<figura>_clips.py): ogni verso monta sul colpo che annuncia (LANDS), poi check_sync.py.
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
WHISPER = 438989     # sussurro vicino, cinque parole staccate
MURMUR = 832266      # tante voci che bisbigliano insieme, piano

LANDS = {"gaunt_rake": 0.42, "gaunt_frenzy": 0.42, "gaunt_bite": 0.56, "gaunt_leap": 1.05, "gaunt_leaps": 1.05, "gaunt_pounce": 0.95,
         "gaunt_inhale": 1.20,
         "swathed_jab": 0.52, "swathed_lash": 1.0, "swathed_crack": 1.05, "swathed_wail": 1.10, "swathed_raise": 1.0, "swathed_call": 1.40,
         "swathed_palms": 0.48, "swathed_fling": 1.15, "swathed_ash": 1.10, "swathed_rush": 0.95, "swathed_pyre": 1.0}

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


# --- il Veglio --------------------------------------------------------------------------------------------------------

def long(sid, a, d, st=0.0, af="highpass=f=110"):
    """Un tratto che dura `d` secondi dopo il cambio d'altezza."""
    return rec(sid, a, d * 2 ** (st / 12), st, af=af)


def whisper(i, st=-2.0, low=-4.0):
    """Una parola sussurrata due volte insieme: la seconda un'ottava sotto e un filo in ritardo."""
    a, d = ((0.40, 0.64), (1.52, 0.46), (2.06, 0.42), (2.84, 0.36), (3.62, 0.34))[i % 5]
    one = fade(rec(WHISPER, a, d, st, af="highpass=f=200"), 0.04, 0.12)
    two = fade(rec(WHISPER, a, d, st - 12.0, tape=False, af="highpass=f=120"), 0.05, 0.14)
    return place([(L(one), 0.0, 0), (L(two), 0.05, low)], d + 0.5)


def murmur(a, d, st=-3.0):
    return fade(long(MURMUR, a, d, st, "highpass=f=250"), d * 0.35, d * 0.25)


def hollow(i, d, st=-7.0):
    """Il lamento: vento in un camino, due altezze che non vanno d'accordo."""
    a = (1.0, 2.6, 6.35, 10.62)[i % 4]
    one, two = long(BARK, a, d, st, "highpass=f=130,lowpass=f=5200"), long(WAIL, (1.95, 5.45, 6.4, 0.6)[i % 4], d, st - 3.5, "highpass=f=110,lowpass=f=4200")
    return place([(L(one), 0.0, 0), (L(two), 0.0, -2)], d)


def scrap(i, d=0.5, st=0.0):
    """Stoffa che si muove: strofinio, senza colpi."""
    a = (0.72, 0.50, 0.86, 0.60)[i % 4]
    return fade(own(f"third_party/freesound/home/bandage_0{i % 2 + 1}.ogg", a, d * 2 ** (st / 12), st, af="highpass=f=140"), 0.04, d * 0.5)


def flap(i, st=0.0, d=0.22):
    """Un lembo che schiocca: il massimo a un decimo."""
    return fade(own(f"third_party/freesound/building/build_place_banner_0{i % 2 + 1}.ogg", 0.05, d * 2 ** (st / 12), st, af="highpass=f=120"), 0.01, d * 0.6)


def whoosh(i, st=0.0):
    return fade(own(f"third_party/freesound/blows/swing_whirl_{i % 3 + 1:02d}.ogg", st=st, af="highpass=f=130"), 0.03, 0.15)


def snap(i):
    """La punta di una frusta di stoffa: uno schiocco secco e corto."""
    return place([(L(flap(i, 9.0, 0.10)), 0.0, 0), (L(fade(rec(KNUCKLES, (7.40, 8.165, 9.515)[i % 3], 0.05, 5.0, af="highpass=f=900"), 0.0, 0.03)), 0.055, 3)], 0.2)


def rattle(times, st=0.0, first=0, db=0.0):
    """I ferri appesi alla verga: [(secondo, dB)…]."""
    cuts = ((1, 0.98), (1, 1.585), (1, 1.925), (1, 0.215))
    return [(L(fade(own(f"third_party/freesound/barrow/iron_tick_0{cuts[(first + k) % 4][0]}.ogg", cuts[(first + k) % 4][1], 0.35, st + (k * 5 % 3) - 1.0), 0.001, 0.25)), t, g + db) for k, (t, g) in enumerate(times)]


def knock(i, st=0.0):
    """Il puntale sulla pietra: legno, pietra e un ferro che resta a vibrare."""
    tip = fade(own(f"third_party/freesound/footstep_rock_{(2, 5, 8)[i % 3]:02d}.ogg", 0.0, 0.3, st - 3.0), 0.001, 0.15)
    ring = fade(own(f"third_party/freesound/omen/omen_hammer_0{i % 3 + 1}.ogg", 0.0, 1.1, st + 5.0, af="highpass=f=260"), 0.001, 0.9)
    return place([(L(tip), 0.0, 0), (L(ring), 0.0, -9)] + rattle([(0.02, -6), (0.09, -10), (0.17, -13)], 2.0, i), 1.2)


def flames(a, d, st=0.0, i=0):
    """Fuoco che prende fiato: la vampata sta nei primi tre decimi."""
    return fade(own(f"third_party/freesound/barrow/brazier_light_0{i % 2 + 1}.ogg", a, d * 2 ** (st / 12), st, af="highpass=f=90"), 0.03, d * 0.4)


def roar(i, d=0.9, st=0.0):
    return fade(own(f"third_party/freesound/blows/fire_burst_0{i % 3 + 1}.ogg", 0.0, d * 2 ** (st / 12), st), 0.004, d * 0.5)


def thud(st=-5.0, i=0):
    """Un corpo leggero e tanta stoffa."""
    return place([(L(fade(own(f"third_party/freesound/blows/body_bone_0{i % 3 + 1}.ogg", 0.0, 0.4, st), 0.001, 0.25)), 0.0, 0), (L(flap(i, -4.0, 0.4)), 0.0, -2)], 0.55)


def v_idle(i):
    if i == 0:
        return place([(L(whisper(0)), 0.0, 0), (L(whisper(1, -3.0)), 0.95, -2), (L(scrap(0, 0.6, -3.0)), 0.5, -12)], 2.2)
    if i == 1:
        return place([(L(fade(long(GASP, 40.55, 1.7, -6.0, "highpass=f=140,lowpass=f=5000"), 0.3, 0.9)), 0.0, 0), (L(murmur(1.0, 1.6)), 0.3, -8)] + rattle([(1.25, -14), (1.36, -18)]), 2.2)
    return place(rattle([(0.0, -9), (0.14, -13), (0.31, -11)], -2.0, 1) + [(L(whisper(2, -4.0)), 0.35, 0), (L(whisper(4, -4.0)), 0.95, -3)], 2.0)


def v_alert(i):
    v = rising(fade(hollow(i, 1.5, -6.0 + i), 0.25, 0.5), 0.75, -16.0, -6.0)
    return place([(L(v), 0.05, 0), (L(whisper(0 if i == 0 else 3, -1.0)), 0.0, -3), (L(murmur(12.4, 1.2, -2.0)), 0.3, -9)] + rattle([(0.10, -10), (0.22, -12)], first=i), 1.9)


def v_hurt(i):
    return place([(L(bark(i, -4.0)), 0.02, 0), (L(whisper(3 + i, 2.0)), 0.06, -5), (L(flap(i, 2.0, 0.2)), 0.0, -6)], 0.65)


def v_death(i):
    """La voce scende e finisce in aria: il resto (la verga, la stoffa che cade) lo suona chi muore."""
    v = bend(hollow(2 + i, 1.9, -5.0), [(0.0, 2.0), (0.5, 0.0), (1.5, -9.0)])
    return place([(L(fade(v, 0.02, 0.8)), 0.0, 0), (L(whisper(0, -5.0)), 0.9, -5), (L(fade(long(GASP, 47.1, 1.4, -7.0, "highpass=f=120,lowpass=f=4500"), 0.3, 0.9)), 1.2, -4)], 2.7)


def v_step(i):
    """La veste sulla pietra, e sotto un piede che si sente appena."""
    return place([(L(scrap(i, 0.42, -2.0 + i)), 0.0, 0), (L(fade(own(f"third_party/freesound/footstep_rock_{(2, 5, 8, 12)[i % 4]:02d}.ogg", 0.0, 0.18, -4.0, af="lowpass=f=1500"), 0.002, 0.1)), 0.05, -9)], 0.5)


def v_drag(i):
    """La benda parte, prende, e lui le va dietro: tocca terra a 0,42."""
    return place([(L(snap(i)), 0.0, -2), (L(whoosh(i, 3.0)), 0.0, -3), (L(scrap(i, 0.5, 4.0)), 0.04, -1), (L(thud(-3.0, i)), 0.42, -8), (L(whisper(3, 1.0)), 0.02, -9)], 0.95)


def v_jab(i):
    p = []
    for k, t in enumerate((0.52, 0.98)):
        air = whoosh(i + k, 5.0)
        p += [(L(air), t - 0.03 - peak_time(air), 0), (L(rising(fade(bark(i + k, -3.0 + k), 0.02, 0.1), 0.1)), t - 0.16, -3)] + rattle([(t + 0.02, -9), (t + 0.10, -13)], 1.0, k)
    return place(p + [(L(whisper(3 + i, -1.0)), 0.05, -7)], 1.4)


def v_staff(i):
    return place([(L(fade(own(f"third_party/freesound/fight/blow_fist_0{i % 3 + 1}.ogg", 0.0, 0.3, -2.0), 0.001, 0.15)), 0.0, 0), (L(crack(i + 1, -5.0)), 0.0, -6)] + rattle([(0.0, -5), (0.07, -9)], 3.0, i), 0.55)


def v_slap(i):
    """Stoffa bagnata addosso al PG."""
    return place([(L(fade(own(f"third_party/freesound/fight/blow_fist_0{i % 3 + 1}.ogg", 0.0, 0.3, 1.0), 0.001, 0.15)), 0.0, 0), (L(flap(i, 5.0, 0.2)), 0.0, 0)], 0.45)


def v_lash(i):
    """Aria presa piano, poi la benda falcia: passa davanti a lui in `LANDS` e va oltre."""
    one, two = whoosh(i, -3.0), whoosh(i + 1, 1.0)
    return place([(L(rising(gasp(i, -3.0, 0.8), 0.7)), 0.02, -6), (L(scrap(i, 0.35, 2.0)), 0.62, -6), (L(one), 1.0 - peak_time(one), 1), (L(two), 1.05 - peak_time(two), -2),
                  (L(flap(i, 4.0, 0.3)), 0.96, -3), (L(snap(i)), 1.22, -6), (L(rising(fade(hollow(3, 0.7, -3.0), 0.1, 0.3), 0.25)), 0.80, -5)], 1.7)


def v_crack(i):
    """La benda sale dietro di lui, resta un attimo in alto, e schiocca dritta davanti."""
    up, down = whoosh(i, -5.0), whoosh(i + 1, 2.0)
    return place([(L(whisper(i, -1.0)), 0.02, -6), (L(up), 0.52, -10), (L(scrap(i + 1, 0.4, 3.0)), 0.5, -11), (L(down), 0.95 - peak_time(down), -7), (L(snap(i)), 0.995, 9), (L(snap(i + 1)), 1.015, 4),
                  (L(rising(fade(bark(i, -4.0), 0.03, 0.12), 0.12)), 0.84, -8)], 1.6)


def v_wail(i):
    """Si riempie per un secondo, poi tutta la voce che ha, e le altre dietro."""
    low = fade(bend(long(WAIL, (6.35, 1.9)[i], 1.15, -5.0, "highpass=f=130,lowpass=f=6000"), [(0.0, -3.0), (0.12, 0.0), (0.7, 0.6), (1.1, -3.0)]), 0.02, 0.35)
    return place([(L(rising(fade(long(GASP, 38.0, 1.05, -2.0, "highpass=f=150,lowpass=f=7000"), 0.25, 0.03), 0.95)), 0.03, -5), (L(murmur(24.6, 0.9, -1.0)), 0.2, -10),
                  (L(low), 1.08, 1), (L(fade(hollow(2 * i, 1.1, -2.0), 0.02, 0.4)), 1.09, 0), (L(fade(shriek(i, 0.0, 0.7, -5.0), 0.02, 0.3)), 1.10, -4), (L(fade(murmur(12.4, 1.3, 1.0), 0.02, 0.6)), 1.12, -7)], 2.5)


def v_raise(i):
    """La verga sale e i ferri tremano sempre più fitti; poi l'aria del colpo, che cade in `LANDS`."""
    down = whoosh(i, -4.0)
    ticks = [(0.10, -14), (0.24, -12), (0.36, -11), (0.47, -9), (0.55, -8), (0.62, -7), (0.69, -6), (0.75, -6), (0.81, -5)]
    return place(rattle(ticks, 1.0 + i, i) + [(L(rising(fade(hollow(i, 0.95, -6.0), 0.3, 0.06), 0.85, -18.0)), 0.04, 0), (L(down), 0.97 - peak_time(down), -2)], 1.4)


def v_toll(i):
    """Il colpo sulla pietra: legno, un tonfo sotto, e il ferro che suona come una campana rotta."""
    bell = fade(own(f"third_party/freesound/omen/omen_hammer_0{i % 3 + 1}.ogg", 0.0, 1.5, -3.0 - i), 0.001, 1.0)
    low = fade(own(f"third_party/freesound/blows/slam_stone_0{i % 3 + 1}.ogg", 0.0, 0.7, -2.0), 0.001, 0.4)
    return place([(L(low), 0.0, 1), (L(bell), 0.0, -1), (L(knock(i)), 0.0, -2)], 1.6)


def v_call():
    """Tre colpi piano, i bisbigli che crescono; a 1,86 tira su la mano e chiama."""
    p = [(L(knock(k, -1.0 * k)), t, -3 + 1.5 * k) for k, t in enumerate((0.50, 0.95, 1.40))]
    p += [(L(curve(murmur(4.7, 2.0, -2.0), [(0, -14), (1.4, -2), (2.0, 0)])), 0.1, -6), (L(whisper(0)), 0.55, -8), (L(whisper(1)), 1.02, -6)]
    cry = bend(long(WAIL, 5.4, 1.5, -7.0, "highpass=f=120,lowpass=f=5500"), [(0.0, -4.0), (0.3, 0.0), (0.9, 1.5), (1.3, -2.0)])
    return place(p + [(L(fade(cry, 0.10, 0.5)), 1.72, 3), (L(fade(hollow(2, 1.4, -5.0), 0.15, 0.5)), 1.74, 1), (L(fade(murmur(12.4, 1.6, 0.0), 0.1, 0.8)), 1.8, -5)], 3.6)


def v_palms(i):
    p = [(L(rising(gasp(i, 0.0, 0.32), 0.25)), 0.02, -7)]
    for k, t in enumerate((0.48, 0.90)):
        air = whoosh(i + k, 3.0)
        p += [(L(air), t - 0.03 - peak_time(air), -1), (L(flames(0.05, 0.6, 3.0 + k, i + k)), t - 0.14, 0), (L(rising(fade(bark(i + k, -2.0 + k), 0.02, 0.1), 0.1)), t - 0.14, -3)]
    return place(p, 1.5)


def v_burn(i):
    return place([(L(roar(i, 0.45, 5.0)), 0.0, 0), (L(fade(own(f"third_party/freesound/fight/blow_fist_0{i % 3 + 1}.ogg", 0.0, 0.3), 0.001, 0.15)), 0.0, 1)], 0.6)


def v_fling():
    """Tre manciate: la mano si apre un terzo di secondo prima che la brace arrivi (1,15 1,70 2,25)."""
    p = [(L(flames(0.05, 0.9, 1.0)), 0.1, -7), (L(rising(gasp(0, -1.0, 0.5), 0.45)), 0.1, -6)]
    for k, t in enumerate((0.81, 1.36, 1.91)):
        air = whoosh(k, 1.0 + k)
        p += [(L(air), t - peak_time(air), -1), (L(flames(0.08, 0.5, 5.0 + k, k)), t - 0.12, 0), (L(rising(fade(bark(k, -3.0 + 1.5 * k), 0.02, 0.1), 0.1)), t - 0.14, -2)]
    return place(p, 2.9)


def v_ash():
    """Un mantice: tira su aria per un secondo, poi la soffia fuori che brucia."""
    inn = rising(fade(own("third_party/freesound/forge/forge_bellows_01.ogg", 0.0, 0.62, -7.0), 0.1, 0.05), 0.85, -12.0)
    blow = fade(own("third_party/freesound/forge/forge_bellows_01.ogg", 0.78, 0.68, -3.0), 0.02, 0.4)
    return place([(L(inn), 0.08, -3), (L(rising(gasp(0, -5.0, 1.0), 0.95)), 0.05, -5), (L(blow), 1.08, 1), (L(roar(1, 1.0, -3.0)), 1.10, 0), (L(fade(hollow(0, 0.9, -8.0), 0.02, 0.4)), 1.10, -2),
                  (L(flames(0.1, 1.2, -3.0, 1)), 1.15, -4)], 2.5)


def v_rush():
    """Un gemito che sale mentre le mani divampano; parte in `LANDS`, urlando."""
    up = bend(hollow(0, 1.2, -4.0), [(0.0, -5.0), (0.9, 1.0)])
    return place([(L(rising(fade(up, 0.2, 0.2), 0.85, -16.0)), 0.0, -2), (L(flames(0.05, 1.0, -1.0)), 0.42, -4), (L(roar(0, 1.0, -2.0)), 0.92, -1),
                  (L(fade(shriek(0, 0.0, 0.9, -3.0), 0.03, 0.4)), 0.90, 0), (L(fade(wail(6.6, 1.0, -3.0), 0.03, 0.5)), 0.92, -1), (L(flames(0.5, 1.0, 1.0, 1)), 1.1, -7)], 2.3)


def v_pyre():
    """Le mani in alto, la voce che sale; poi tutte e due per terra."""
    up = bend(hollow(3, 1.1, -5.0), [(0.0, -4.0), (0.85, 2.0)])
    return place([(L(rising(fade(up, 0.2, 0.05), 0.88, -14.0)), 0.02, -1), (L(flames(0.05, 0.9, 0.0, 1)), 0.25, -6), (L(palms(1, -6.0)), 1.0, 2), (L(thud(-7.0)), 1.0, 0), (L(fade(shriek(1, 0.1, 0.6, -4.0), 0.02, 0.3)), 0.96, -3)], 1.9)


def v_strain():
    """Le dita dentro le bende, che tirano: la stoffa scricchiola e non cede ancora."""
    return place([(L(curve(scrap(0, 0.75, -7.0), [(0, -10), (0.65, 0)])), 0.0, 0), (L(rising(fade(hollow(1, 0.75, -9.0), 0.2, 0.05), 0.65)), 0.0, -4)] + cracks([(0.30, -10), (0.48, -7), (0.60, -5)], -3.0), 0.8)


def v_rip():
    """Si strappano tutte insieme, e finalmente ha una voce. A 1,17 ritocca terra."""
    tear = [(L(flap(k, 7.0 - 2 * k, 0.16)), 0.035 * k, -1.5 * k) for k in range(6)]
    cry = bend(long(WAIL, 6.4, 1.3, -4.0, "highpass=f=130,lowpass=f=6500"), [(0.0, -5.0), (0.16, 0.0), (0.8, 1.0), (1.2, -3.0)])
    return place(tear + [(L(scrap(2, 0.5, 5.0)), 0.0, -2), (L(fade(cry, 0.03, 0.5)), 0.04, 3), (L(fade(hollow(0, 1.3, -4.0), 0.03, 0.5)), 0.04, 1), (L(fade(shriek(1, 0.0, 1.0, -6.0), 0.03, 0.5)), 0.05, -2),
                         (L(thud(-6.0, 1)), 1.17, 0)], 2.0)


def v_wake():
    """Tende la mano e la chiama; la benda la strappa da terra (0,62), gli arriva in mano (0,98), e la pianta (1,42)."""
    pull = whoosh(0, 1.0)
    return place([(L(whisper(0, -2.0)), 0.10, -2), (L(snap(1)), 0.60, -7), (L(scrap(1, 0.35, 5.0)), 0.62, -4), (L(pull), 0.92 - peak_time(pull), -3), (L(fade(own("third_party/freesound/fight/blow_fist_02.ogg", 0.0, 0.2, 5.0), 0.001, 0.1)), 0.98, -4)]
                 + rattle([(0.98, -3), (1.05, -7), (1.14, -10)], 0.0, 1) + [(L(v_toll(0)), 1.42, 4)], 3.0)


def v_light():
    """Apre e chiude i pugni finché non si accendono (1,28)."""
    return place(cracks([(0.42, -9), (0.55, -11), (0.72, -8), (0.90, -9), (1.02, -5), (1.07, -4)], -2.0) + [(L(rising(gasp(1, -5.0, 0.9), 0.85)), 0.35, -6), (L(roar(2, 0.9, 1.0)), 1.28, 1), (L(flames(0.12, 1.4)), 1.28, 0),
                 (L(fade(hollow(1, 0.9, -8.0), 0.05, 0.5)), 1.30, -3)], 2.8)


def v_drop():
    """Muore: le ginocchia a terra e la verga che cade (1,10), rimbalza (1,30) e si ferma; poi la stoffa si affloscia."""
    return place([(L(thud(-6.0)), 1.08, 1), (L(knock(1, 1.0)), 1.10, -1), (L(knock(2, 3.0)), 1.30, -5), (L(scrap(0, 0.9, -5.0)), 1.25, -5), (L(thud(-8.0, 2)), 1.64, -4)] + rattle([(1.36, -8), (1.47, -11), (1.63, -14)], 0.0, 2), 2.6)


def v_crumble():
    """Muore chi arde: in ginocchio (0,68), poi in avanti (2,02), e quello che resta scoppietta."""
    embers = [(L(own(f"third_party/freesound/story/story_ember_0{k % 6 + 1}.ogg")), 2.05 + 0.22 * k, -9 - 2 * k) for k in range(4)]
    return place([(L(thud(-6.0)), 0.68, -1), (L(flames(0.5, 1.2, -4.0)), 0.7, -8), (L(thud(-8.0, 1)), 2.02, 1), (L(roar(1, 0.8, -4.0)), 2.03, -4)] + embers, 3.4)


def swathed():
    for i in range(3):
        out("swathed_idle", i + 1, v_idle(i), -24, "sussurri in due, stoffa e ferri che tintinnano", lead=None)
        out("swathed_hurt", i + 1, v_hurt(i), -20, "un colpo di fiato e la stoffa", squeeze=True, lead=None)
        out("swathed_toll", i + 1, v_toll(i), -17, "la verga sulla pietra: tonfo e una campana rotta", squeeze=True)
    for i in range(2):
        out("swathed_alert", i + 1, v_alert(i), -18, "ti ha visto: un lamento cavo che cresce", wet=-9.0, squeeze=True)
        out("swathed_death", i + 1, v_death(i), -19, "la voce scende e finisce in aria", wet=-9.0, squeeze=True)
        out("swathed_drag", i + 1, v_drag(i), -20, "la benda parte e lo trascina, a terra a 0,42 s", squeeze=True, lead=None)
        out("swathed_jab", i + 1, v_jab(i), -20, "due puntate con la verga a 0,52 e 0,98 s", squeeze=True, lead=None)
        out("swathed_staff", i + 1, v_staff(i), -18, "la verga che prende il PG", squeeze=True)
        out("swathed_slap", i + 1, v_slap(i), -18, "la benda, o la voce, che prende il PG", squeeze=True)
        out("swathed_lash", i + 1, v_lash(i), -18.5, "la benda che falcia, davanti a lui a 1,00 s", squeeze=True, lead=None)
        out("swathed_crack", i + 1, v_crack(i), -18, "la benda sale e schiocca a 1,05 s", squeeze=True, lead=None)
        out("swathed_wail", i + 1, v_wail(i), -16.5, "si riempie d'aria, urlo cavo da 1,10 a 1,80 s", wet=-9.0, squeeze=True, lead=None)
        out("swathed_raise", i + 1, v_raise(i), -20, "la verga sale, i ferri tremano, giù a 1,00 s", squeeze=True, lead=None)
        out("swathed_palms", i + 1, v_palms(i), -19, "due schiaffi di fuoco a 0,48 e 0,90 s", squeeze=True, lead=None)
        out("swathed_burn", i + 1, v_burn(i), -18, "la mano accesa che prende il PG", squeeze=True)
    out("swathed_call", 1, v_call(), -17.5, "tre colpi piano (0,50 0,95 1,40 s), poi chiama i morti a 1,86", wet=-8.0, squeeze=True, lead=None)
    out("swathed_fling", 1, v_fling(), -19, "tre manciate di brace lanciate a 0,81 1,36 1,91 s", squeeze=True, lead=None)
    out("swathed_ash", 1, v_ash(), -17, "un mantice che si riempie, il soffio a 1,10 s", squeeze=True, lead=None)
    out("swathed_rush", 1, v_rush(), -17, "un gemito che sale, parte urlando a 0,95 s", squeeze=True, lead=None)
    out("swathed_pyre", 1, v_pyre(), -18, "la voce che sale, le mani per terra a 1,00 s", squeeze=True, lead=None)
    out("swathed_strain", 1, v_strain(), -21, "le dita che tirano le bende", squeeze=True, lead=None)
    out("swathed_rip", 1, v_rip(), -15.5, "la furia: le bende si strappano e la voce esce", wet=-7.0, squeeze=True)
    out("swathed_wake", 1, v_wake(), -18, "chiama la verga, gli arriva a 0,98 s, la pianta a 1,42", squeeze=True, lead=None)
    out("swathed_light", 1, v_light(), -18, "le mani prendono fuoco a 1,28 s", squeeze=True, lead=None)
    out("swathed_drop", 1, v_drop(), -20, "muore: la verga a terra a 1,10 s, la stoffa si affloscia", squeeze=True, lead=None)
    out("swathed_crumble", 1, v_crumble(), -20, "muore chi arde: ginocchia a 0,68 s, giù a 2,02", squeeze=True, lead=None)
    for i in range(4):
        out("swathed_step", i + 1, v_step(i), -29, "la veste che striscia sulla pietra", wet=0)


for make in (gaunt, swathed):
    if not ONLY or make.__name__ in ONLY:
        make()
licence(OUT, "tools/audio/build_crypt_sounds.py", when="2026-12-28")
SINGLE = ("gaunt_breath", "gaunt_drop", "swathed_strain", "swathed_wake", "swathed_light", "swathed_drop", "swathed_crumble")
for g, files in names.items():
    if g not in SINGLE:
        bank(f"{RES}/{g}.tres", files, 1.08 if "step" in g else 1.04 if g in LANDS else 1.06, 1.5, LANDS.get(g, 0.0))
