"""Bastone del veggente, il non comune del mago (`weapon_staff_seer`): frassino tornito con le rune bruciate a spirale, presa allacciata, puntale e
collari di bronzo, e in cima un cesto di ferro ritorto che tiene la brace, come i bastoni di ferro delle indovine. Il nastro è la fascia tessuta
della veste (`seer.py`). Attrezzi, assi e comandi: staves.py."""
import numpy as np
from scipy.spatial import cKDTree

import staves
from gown import RUNES, strokes, tablet
from paint import flat, mix, rgb
from sdf import F, V, egg, fbm, join, limb, noise, smooth
from staves import bound, brass, coal, embers, feather, finish, forged, grain, line, plumage, span, strand, stretch, turning, wood

ALSO = (staves,)
D = 1.0
GRIP, HANDLE = 1.095, .043                                          # dove si stringe e quanto è grosso lì
R = line([(-.02, .0140), (.06, .0148), (.35, .0163), (.70, .0166), (.95, .0160), (1.23, .0160), (1.40, .0150), (1.46, .0146)])
COAL, HOT = (0, 0, 1.573), (.0385, .0375, .0500)
TOP, FOOT = 1.690, 1.462                                            # da dove a dove va il cesto
OCHRE, UMBER, CREAM = rgb(168, 118, 52), rgb(58, 38, 28), rgb(206, 190, 156)


# --- asta ------------------------------------------------------------------------------------------------------------------------------------

PITCH, LEAN = .118, np.arctan(.118 / (2 * np.pi * .0163))           # la fascia delle rune: quanto sale a ogni giro, e la sua pendenza


def spell(q):
    """Le rune fra due righe, a spirale: 1 sul segno bruciato."""
    a, z = turning(q)[0], q[:, 2]
    n = np.round(z / PITCH - a / (2 * np.pi))
    across = (z - PITCH * (a / (2 * np.pi) + n)) * np.cos(LEAN)
    along = (a + 2 * np.pi * n) * .0163 * np.cos(LEAN) + z * np.sin(LEAN)
    cell = np.floor(along / .0285)
    out = np.full(len(q), 9.0, F)
    for k, name in enumerate(RUNES):
        k_ = (cell * 3 + np.floor(cell / 5)) % len(RUNES) == k
        if k_.any():
            out[k_] = strokes((along[k_] / .0285 - cell[k_] - .5) * .0285 / .0112, across[k_] / .0112, RUNES[name]) * .0112
    mark = np.maximum(smooth(.0019, .0009, out), smooth(.0017, .0008, np.abs(np.abs(across) - .0168)))
    return mark * np.maximum(smooth(.300, .315, z) * smooth(.905, .890, z), smooth(1.255, 1.262, z) * smooth(1.368, 1.360, z))


def shaft(p):
    a, far = turning(p)
    z = p[:, 2]
    r = R(z)[0] + .0004 * np.sin(a * 2 + z * 9)
    for at, high in ((.105, .0026), (.118, .0018), (.925, .0022), (.938, .0030), (1.252, .0026), (1.376, .0022)):                 # le modanature del tornio
        r = r + high * np.exp(-((z - at) / .0052) ** 2)
    if D:
        r = r + .0005 * (grain(p) - .5) - .0010 * spell(p)
    return (far - r) * .95


def ferrule(p):
    """Il puntale di bronzo: quello che batte per terra."""
    d = limb(p, (0, 0, .004), (0, 0, .062), .0052, .0166)
    d = join(d, egg(p, (0, 0, .066), (.0208, .0208, .0085)), .002)
    d = np.minimum(d, np.maximum(turning(p)[1] - .0178, span(p[:, 2], .066, .090)))
    return np.maximum(d, -p[:, 2]) + D * .0008 * smooth(.0022, .0010, np.abs(p[:, 2] - .080))


# --- presa -----------------------------------------------------------------------------------------------------------------------------------

def lace(p):
    """Il laccio d'ocra incrociato sul cuoio: distanza dal filo più vicino."""
    a, z = turning(p)[0], p[:, 2]
    out = np.full(len(p), 9.0, F)
    for hand in (1, -1):
        turn = (z / .046 - hand * a / (2 * np.pi)) % 1.0 - .5
        out = np.minimum(out, np.abs(turn) * .046 * .92)
    return out


def grip(p):
    _, far = turning(p)
    d = lace(p)
    bulge = D * (.0013 * np.sqrt(np.maximum(1 - (d / .0026) ** 2, 0)) - .0009 * np.exp(-((d - .0034) / .0013) ** 2) + .0004 * noise(p, .004, 5))
    return np.maximum(far - .0206 - bulge, span(p[:, 2], .962, 1.228))


def collars(p):
    """Gli anelli di bronzo che chiudono la presa: tre giri, quello in mezzo a tacche."""
    a, far = turning(p)
    d = np.full(len(p), 9.0, F)
    for at in (.958, 1.232):
        z = np.abs(p[:, 2] - at)
        prof = .0208 + .0032 * np.sqrt(np.maximum(1 - (z / .0085) ** 2, 0))
        if D:
            prof = prof - .0012 * smooth(.0012, .0004, np.abs(z - .0042)) - .0008 * (np.sin(a * 22) > .2) * (z < .0036)
        d = np.minimum(d, np.maximum(far - prof, z - .0088))
    return d * .9


# --- testa -----------------------------------------------------------------------------------------------------------------------------------

def _rods():
    """Cinque tondini ritorti: escono dal calice, si allargano attorno alla brace, passano nell'anello e si aprono in punte, come le radici del bastone comune."""
    dots, along, which, side = [], [], [], []
    for k in range(5):
        t = np.linspace(0, 1, 260)
        wide = .0105 + .0520 * np.sin(np.pi * t ** .93) ** .80
        turn = 2 * np.pi * k / 5 + 2.35 * t
        body = np.stack([np.sin(turn) * wide, -np.cos(turn) * wide, FOOT + (TOP - FOOT) * t], 1)
        s = np.linspace(0, 1, 160)                                                       # le punte: su, in fuori, e ricadono
        bend = np.radians(6 + 118 * s ** 1.25)
        step = (.092, .078, .088, .074, .084)[k] / len(s)
        out, up = np.cumsum(np.sin(bend)) * step + .0105, np.cumsum(np.cos(bend)) * step + TOP
        b = 2 * np.pi * k / 5 + 2.35 + .50 * s
        curl = np.stack([np.sin(b) * out, -np.cos(b) * out, up], 1)
        one = np.concatenate([body, curl])
        dots.append(one)
        along.append(np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(one, axis=0), axis=1))]))
        which.append(np.concatenate([np.zeros(len(t)), s]))
    return np.concatenate(dots), np.concatenate(along).astype(F), np.concatenate(which).astype(F)


ROD, ROD_RUN, ROD_CURL = _rods()
RODS = cKDTree(ROD)


def cage(p):
    far, i = RODS.query(p)
    thick = .0062 - .0034 * ROD_CURL[i] ** 1.6
    if D:                                                                                # ferro quadro ritorto: gli spigoli girano a vite
        q = p - ROD[i]
        turn = np.arctan2(q[:, 2] + .3 * q[:, 0], q[:, 0] * np.cos(ROD_RUN[i] * 3) + q[:, 1])
        thick = thick + .0009 * (np.abs(np.sin(2 * turn + ROD_RUN[i] * 330)) - .6) * (1 - ROD_CURL[i]) + .0004 * noise(p, .004, 3)
    return far - thick


def socket(p):
    """Il calice di bronzo sotto il cesto e l'anello che lo chiude sopra, con la punta."""
    a, far = turning(p)
    z = p[:, 2]
    cup = line([(1.396, .0178), (1.402, .0200), (1.409, .0186), (1.424, .0178), (1.440, .0196), (1.452, .0238), (1.460, .0252), (1.468, .0205), (1.474, .0120)])(z)[0]
    cap = line([(1.676, .0120), (1.682, .0190), (1.689, .0214), (1.697, .0190), (1.704, .0112), (1.712, .0098), (1.724, .0128), (1.738, .0112), (1.756, .0046), (1.768, .0012)])(z)[0]
    if D:
        cup = cup - .0011 * smooth(.0012, .0004, np.abs(z - 1.4315)) - .0010 * (np.sin(a * 16) > .1) * smooth(.0052, .0042, np.abs(z - 1.458))
        cap = cap - .0010 * (np.sin(a * 14) > .1) * smooth(.0042, .0034, np.abs(z - 1.689))
    return np.minimum(np.maximum(far - cup, span(z, 1.396, 1.474)), np.maximum(far - cap, span(z, 1.676, 1.768))) * .75


def ember(p):
    return coal(p, COAL, HOT, 6) - D * .0010 * (noise(p, .006, 2) - .5)


# --- quello che pende --------------------------------------------------------------------------------------------------------------------------

def at(z, side, far):
    """Il punto a `far` metri dall'asse, a `side` gradi dal davanti."""
    return np.sin(np.radians(side)) * far, -np.cos(np.radians(side)) * far, z


WIDE = .0225
#        quota: lontananza dall'asse, gradi, quanto si gira su sé stesso (gradi)
TAILS = [line([(1.392, .0205, -30, 0), (1.368, .0290, -34, 10), (1.318, .0400, -46, 34), (1.262, .0395, -40, 6), (1.200, .0470, -47, -30), (1.140, .0500, -44, -6)]),
         line([(1.392, .0205, 6, 0), (1.372, .0290, 4, -8), (1.330, .0365, -2, -26), (1.285, .0350, 4, -4), (1.236, .0410, -1, 20), (1.205, .0420, 0, 12)])]
ENDS = (1.146, 1.212)


def tail_at(p, k):
    """Dove si è su un capo del nastro: di traverso, fuori, distanza dal fondo."""
    far, side, twist = TAILS[k](p[:, 2])
    s, b = np.radians(side), np.radians(side + twist)
    x, y = p[:, 0] - np.sin(s) * far, p[:, 1] + np.cos(s) * far
    return x * np.cos(b) + y * np.sin(b), x * np.sin(b) - y * np.cos(b), p[:, 2] - ENDS[k]


def ribbon(p):
    a, far = turning(p)
    z = p[:, 2]
    d = np.maximum(np.abs(far - .0196) - .0030, np.abs(z - 1.3845) - .0112)                                  # il giro attorno all'asta
    d = join(d, egg(p, at(1.3845, -12, .0240), (.0105, .0075, .0120)), .003)                                 # il nodo
    for k in range(2):
        u, h, low = tail_at(p, k)
        cup = h + 7.0 * u * u
        d = np.minimum(d, np.maximum.reduce([np.abs(u) - WIDE / 2, np.abs(cup) - .0016, -low - .004 * np.cos(u * 240) * D, z - 1.392]))
    return d * .85


def beads(p):
    """Tre perle di vetro e un sonaglio di bronzo su un laccetto."""
    top, low = at(1.386, 112, .0215), at(1.268, 116, .0330)
    d = strand([top, at(1.366, 114, .0310), low], .0017, .0045)(p)
    for z, big, _ in BEADS:
        d = np.minimum(d, egg(p, at(z, 115, .0322), (big, big, big * .86)))
    return d


BEADS = ((1.330, .0078, rgb(176, 108, 44)), (1.314, .0070, rgb(66, 94, 116)), (1.2985, .0078, rgb(186, 170, 138)), (1.2745, .0092, None))
PLUME, PLUME_AT = feather(at(1.380, 48, .0235), at(1.176, 52, .0500), .037, (.72, -1, .10), .014)


# --- colori ------------------------------------------------------------------------------------------------------------------------------------

def ash(p, edge, deep, up):
    z = p[:, 2]
    c = wood(p, rgb(118, 78, 46), rgb(86, 55, 34), rgb(56, 36, 25))
    c = mix(c, flat(rgb(26, 18, 15), len(p)), spell(p) * .94)
    c = c * (1 - .22 * smooth(1.30, 1.40, z))[:, None]
    return finish(c, edge * .8, deep, rgb(168, 122, 76), .56, .5)


def grip_paint(p, edge, deep, up):
    n = len(p)
    d = lace(p)
    c = mix(flat(rgb(82, 53, 36), n), flat(rgb(56, 37, 27), n), smooth(.3, .75, fbm(p, .03, 3))) * (.84 + .30 * noise(p, .0032, 9))[:, None]
    c = mix(c, c * .45, smooth(.0062, .0030, d))
    c = mix(c, mix(flat(OCHRE, n), flat(OCHRE * .70, n), noise(p, .0030, 4)), smooth(.0030, .0023, d))
    return finish(c, edge * .5, deep * .8, rgb(178, 134, 78), .66, .4)


def ribbon_paint(p, edge, deep, up):
    n, z = len(p), p[:, 2]
    a, far = turning(p)
    parts = [tail_at(p, k) for k in range(2)]
    off = np.stack([np.abs(h + 7.0 * u * u) + np.maximum(np.abs(u) - WIDE / 2, 0) for u, h, _ in parts])
    k = off.argmin(0)
    across, low = np.where(k == 0, parts[0][0], parts[1][0]), np.where(k == 0, parts[0][2], parts[1][2])
    around = z > 1.3915
    c = tablet(flat(OCHRE, n), np.where(around, a * .0205, z), np.where(around, z - 1.3845, across), WIDE * .97, OCHRE, UMBER, CREAM)
    fringe = smooth(.026, .023, low) * ~around
    c = mix(c, flat(OCHRE * .92, n) * (.62 + .5 * (np.sin(across * 2600) > -.2))[:, None], fringe)
    c = c * (.88 + .24 * fbm(p, .03, 2))[:, None]
    return finish(c, edge * .25, deep, CREAM, .92)


def beads_paint(p, edge, deep, up):
    n = len(p)
    c, rough, metal = flat(rgb(96, 70, 46), n), np.full(n, .9, F), np.zeros(n, F)
    for z, big, tone in BEADS:
        k = np.linalg.norm(p - V(*at(z, 115, .0322)), axis=1) < big * 1.06
        if tone is None:
            b, r, m, _ = brass(p, edge * .4, deep, up)
            c[k], rough[k], metal[k] = b[k], r[k], m[k]
        else:
            c[k], rough[k] = (tone * (.82 + .4 * noise(p, .004, 3))[:, None])[k], .26
    return mix(c, c * .35, np.clip(deep, 0, .8)), rough, metal, 0


def coal_paint(p, edge, deep, up):
    c, glow = embers(p - V(*COAL), HOT[0])
    return c, np.full(len(p), .85, F), np.zeros(len(p), F), glow


def lights(name, q, n):
    """La luce della brace sul ferro e sul bronzo che la tengono: sta nella texture che arde."""
    if name not in ("cage", "socket"):
        return np.zeros(len(q), F)
    way = V(*COAL) - q
    far = np.linalg.norm(way, axis=1)
    face = np.clip((n * way).sum(1) / far, 0, 1)
    return np.clip(.44 * face * smooth(.120, .035, far) * smooth(1.72, 1.68, q[:, 2]), 0, 1).astype(F)


PARTS = {
    "ferrule": ([(ferrule, "brass")], (-.026, -.026, -.004), (.026, .026, .096), .0026, 60, "staff"),
    "foot": ([(stretch(shaft, .092, .350), "ash")], (-.026, -.026, .070), (.026, .026, .372), .0032, 58, "staff"),
    "shin": ([(stretch(shaft, .350, .640), "ash")], (-.024, -.024, .328), (.024, .024, .662), .0032, 44, "staff"),
    "thigh": ([(stretch(shaft, .640, .950), "ash")], (-.026, -.026, .618), (.026, .026, .972), .0032, 58, "staff"),
    "grip": ([(grip, "grip")], (-.028, -.028, .954), (.028, .028, 1.236), .0032, 64, "staff"),
    "collars": ([(collars, "brass")], (-.030, -.030, .944), (.030, .030, 1.246), .0024, 96, "staff"),
    "neck": ([(stretch(shaft, 1.240, 1.400), "ash")], (-.026, -.026, 1.220), (.026, .026, 1.420), .0030, 58, "staff"),
    "socket": ([(socket, "brass")], (-.030, -.030, 1.390), (.030, .030, 1.774), .0024, 164, "staff"),
    "cage": ([(cage, "forged")], (-.090, -.090, 1.452), (.090, .090, 1.780), .0021, 530, "staff"),
    "coal": ([(ember, "coal")], (-.046, -.046, 1.512), (.046, .046, 1.636), .0036, 88, "staff"),
    "ribbon": ([(ribbon, "ribbon")], (-.066, -.066, 1.134), (.036, .030, 1.402), .0016, 136, "staff"),
    "beads": ([(beads, "beads")], (.008, -.010, 1.256), (.046, .034, 1.394), .0013, 84, "staff"),
    "plume": ([(PLUME, "plume")], (.000, -.076, 1.160), (.080, .004, 1.392), .0011, 58, "staff"),
}
PAINT = {"ash": ash, "brass": brass, "forged": forged, "grip": grip_paint, "coal": coal_paint, "ribbon": ribbon_paint, "beads": beads_paint,
         "plume": plumage(PLUME_AT, rgb(64, 45, 33), rgb(166, 138, 100))}
UNSEEN = {k: (lambda m, n, low=low, high=high: (np.abs(n[:, 2]) > .8) & ((m[:, 2] < low) | (m[:, 2] > high)))                    # i tagli fra un pezzo e l'altro
          for k, low, high in (("foot", .082, .360), ("shin", .340, .650), ("thigh", .630, .960), ("neck", 1.230, 1.410), ("grip", .966, 1.224))}
WHOLE = {**dict.fromkeys(("foot", "shin", "thigh", "neck"), shaft), "grip": lambda p: turning(p)[1] - .0206}
ATLASES = {"staff": 1.0}
DENSITY = {"foot": .85, "coal": 1.6, "cage": .80, "ribbon": 1.15, "plume": 1.15, "socket": 1.1}
SHEETS = ("plume", "ribbon")
MIRRORED, FINE, THIN = (), tuple(PARTS), ("cage", "ribbon", "beads", "plume", "collars", "socket", "ferrule")
NEAR = {"ferrule": ["ferrule", "foot"], "foot": ["foot", "ferrule"], "shin": ["shin"], "thigh": ["thigh", "collars"], "grip": ["grip", "collars"], "collars": ["grip", "collars"],
        "neck": ["neck", "ribbon", "socket"], "socket": ["socket", "cage"], "cage": ["cage", "coal", "socket"], "coal": ["cage"], "ribbon": ["ribbon", "neck"], "beads": ["beads", "neck"],
        "plume": ["plume", "neck"]}
