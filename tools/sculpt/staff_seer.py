"""Bastone del veggente, il non comune del mago (`weapon_staff_seer`): frassino annerito col fuoco dove sale intagliato un serpente chiaro, orlato di
filo di bronzo e con le rune sul dorso come quelli delle pietre runiche; la presa allacciata con le borchie; in cima un calice di foglie di bronzo con
le ambre e un cesto di ferro ritorto che tiene la brace, coi sonagli appesi alle punte, come i bastoni di ferro delle indovine. Il nastro è la fascia
tessuta della veste, l'ambra quella del suo fermaglio (`seer.py`). Attrezzi, assi e comandi: staves.py."""
import numpy as np
from scipy.spatial import cKDTree

import staves
from gown import RUNES, strokes, tablet
from paint import flat, mix, rgb
from sdf import F, V, box, egg, fbm, join, limb, noise, smooth
from sdf import turn as spun
from staves import bony, coal, embers, feather, finish, grain, line, plumage, span, stick, strand, turning, wood

ALSO = (staves,)
D = 1.0
GRIP, HANDLE = 1.095, .043                                          # dove si stringe e quanto è grosso lì
R = line([(-.02, .0140), (.06, .0148), (.35, .0163), (.70, .0166), (.95, .0160), (1.23, .0160), (1.40, .0150), (1.46, .0146)])
COAL, HOT = (0, 0, 1.573), (.0385, .0375, .0500)
TOP, FOOT = 1.690, 1.462                                            # da dove a dove va il cesto
OCHRE, UMBER, CREAM = rgb(168, 118, 52), rgb(58, 38, 28), rgb(206, 190, 156)


# --- il serpente -------------------------------------------------------------------------------------------------------------------------------
# Si disegna sulla pelle dell'asta srotolata: `arc` = metri attorno (0 davanti), z = quota.

SKIN = .0163
PITCH = .119                                                        # quanto sale a ogni giro
LEAN = np.arctan(PITCH / (2 * np.pi * SKIN))
GAP = PITCH * np.cos(LEAN) / 2                                      # dalla sua riga di mezzo a metà strada fra un giro e l'altro
KNOT = PITCH * np.cos(LEAN) ** 2 / np.sin(LEAN) / 2                 # un occhio dell'intreccio: così fra un giro e l'altro combacia
CARVED = (.172, .908)                                               # dove l'asta è annerita e intagliata


def _spine():
    """La riga di mezzo: a spirale, e in cima si raddrizza e guarda in su. Punti (arco, quota), versi, strada fatta, mezza larghezza."""
    z = np.linspace(.186, .800, 2600)
    turns = np.stack([z / PITCH * 2 * np.pi * SKIN, z], 1)
    t = np.linspace(0, 1, 260)[1:, None]
    top = np.array([7 * 2 * np.pi * SKIN, 7 * PITCH])
    bend = (1 - t) ** 2 * turns[-1] + 2 * t * (1 - t) * top + t ** 2 * (top + (0, .024))
    dots = np.concatenate([turns, bend])
    way = np.gradient(dots, axis=0)
    way /= np.linalg.norm(way, axis=1, keepdims=True)
    run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(dots, axis=0), axis=1))])
    half = line([(0, .0002), (.05, .0034), (.16, .0094), (.29, .0150), (run[-1] - .055, .0150), (run[-1] - .012, .0118), (run[-1], .0118)])(run)[0]
    dots[:, 0] = (dots[:, 0] + np.pi * SKIN) % (2 * np.pi * SKIN) - np.pi * SKIN
    return dots, way, run, half


SPINE, WAY, RUN, HALF = _spine()
BACK = cKDTree(np.concatenate([SPINE + (k * 2 * np.pi * SKIN, 0) for k in (-1, 0, 1)]))


def carving(q):
    """L'intaglio, tutto 0–1: il corpo, il filo di bronzo sui bordi, le rune sul dorso, e quanto sporge la treccia fra un giro e l'altro."""
    arc, z = turning(q)[0] * SKIN, q[:, 2]
    i = BACK.query(np.stack([arc, z], 1))[1]
    k, i = i // len(SPINE) - 1, i % len(SPINE)
    off = np.stack([arc - SPINE[i, 0] - k * 2 * np.pi * SKIN, z - SPINE[i, 1]], 1)
    across = (off[:, 1] * WAY[i, 0] - off[:, 0] * WAY[i, 1]).astype(F)
    side, half = np.abs(across), HALF[i].astype(F)
    inside = (z > SPINE[0, 1] - .004) & (z < SPINE[-1, 1] + .004)
    body = smooth(half + .0005, half - .0008, side) * inside
    wire = smooth(.0013, .0006, np.abs(side - half)) * smooth(.0030, .0060, half) * inside

    run = RUN[i].astype(F)
    cell = np.floor(run / .0300)
    sign = np.full(len(q), 9.0, F)
    for j, name in enumerate(RUNES):
        k_ = (cell * 3 + np.floor(cell / 5)) % len(RUNES) == j
        if k_.any():
            sign[k_] = strokes((run[k_] / .0300 - cell[k_] - .5) * .0300 / .0094, across[k_] / .0094, RUNES[name]) * .0094
    rune = smooth(.0021, .0011, sign) * smooth(.285, .300, run) * smooth(RUN[-1] - .050, RUN[-1] - .060, run)

    n = np.round(z / PITCH - arc / (2 * np.pi * SKIN))                                    # due fili che si scavalcano, a metà strada fra un giro e l'altro
    mid = PITCH * (arc / (2 * np.pi * SKIN) + n)
    far = (z - mid) * np.cos(LEAN)
    far = far - np.where(far > 0, 1, -1) * GAP
    way = 2 * np.pi * (mid / np.sin(LEAN) + (z - mid) * np.sin(LEAN)) / KNOT
    steep = np.sqrt(1 + (.0098 * 2 * np.pi / KNOT * np.cos(way)) ** 2)
    one, two = np.abs(far - .0098 * np.sin(way)) / steep, np.abs(far + .0098 * np.sin(way)) / steep
    over, under = np.where(np.cos(way) > 0, one, two), np.where(np.cos(way) > 0, two, one)
    rope = lambda d: np.sqrt(np.maximum(1 - (d / .0029) ** 2, 0))
    eye = np.hypot((way / np.pi - .5 - np.round(way / np.pi - .5)) * KNOT / 2, far)
    plait = np.maximum(np.maximum(rope(over), rope(under) * smooth(.0032, .0042, over)), .8 * np.sqrt(np.maximum(1 - (eye / .0024) ** 2, 0)))
    ends = np.maximum(smooth(.0014, .0008, np.abs(z - .1830)), smooth(.0014, .0008, np.abs(z - .7710)))
    plait = np.maximum(plait * smooth(.1845, .1855, z) * smooth(.7695, .7685, z), ends) * smooth(half + .0018, half + .0030, side)
    return body, wire, rune, plait


def tongue(q):
    """Quattro lingue di bronzo che dal puntale salgono sul legno, ognuna col suo chiodo: dentro (0–1), chiodo (0–1)."""
    a, z = turning(q)[0], q[:, 2]
    arc = np.abs((a / (np.pi / 2) + .5) % 1.0 - .5) * np.pi / 2 * .0152
    wide = .0088 * np.sqrt(np.clip((.146 - z) / .060, 0, 1)) * (1 - .22 * smooth(.092, .104, z) * smooth(.124, .110, z))
    return smooth(wide + .0004, wide - .0006, arc) * (z > .080), np.sqrt(np.maximum(1 - (np.hypot(arc, z - .110) / .0026) ** 2, 0))


def wrap(z):
    """Il filo di bronzo girato stretto sotto la presa: dentro (0–1)."""
    return smooth(.9155, .9165, z) * smooth(.9405, .9395, z)


def shaft(p):
    a, far = turning(p)
    z = p[:, 2]
    r = R(z)[0] + .0003 * np.sin(a * 2 + z * 9)
    for at, high in ((.1680, .0022), (.9105, .0024), (.9455, .0024), (1.252, .0026), (1.376, .0022)):                             # le modanature del tornio
        r = r + high * np.exp(-((z - at) / .0036) ** 2)
    if D:
        zone = smooth(CARVED[0], CARVED[0] + .002, z) * smooth(CARVED[1], CARVED[1] - .002, z)
        body, wire, rune, plait = carving(p)
        in_, nail = tongue(p)
        r = r + .0005 * (grain(p) - .5) * (1 - zone * (1 - body)) - .0013 * zone * (1 - body) + .0013 * zone * plait - .0012 * rune + .0004 * wire
        r = r + .0012 * in_ + .0010 * nail * in_ + wrap(z) * (.0008 + .0011 * np.abs(np.sin(np.pi * (z / .0026 - a / (2 * np.pi)))))
    return (far - r) * .95


PALE = rgb(190, 132, 74), rgb(158, 106, 58), rgb(110, 72, 42)      # il legno del serpente
SKULL = line([(.838, .0110, .0010), (.852, .0122, .0036), (.866, .0168, .0074), (.876, .0172, .0088), (.886, .0140, .0082), (.895, .0100, .0066), (.902, .0074, .0048), (.9065, .0010, .0004)])      # la testa: mezza larghezza e sporgenza
EYE = (.0092, .8780)


def serpent(p):
    """La testa, che guarda in su sotto la presa: occhi a mandorla, le narici, la riga della bocca lungo i fianchi."""
    a, far = turning(p)
    arc, z = a * SKIN, p[:, 2]
    half, high = SKULL(z)
    side = np.abs(arc) / np.maximum(half, 1e-4)
    h = np.where(side < 1, high * np.maximum(1 - side ** 2.4, 0) ** .55, -.0040 * np.minimum(side - 1, 1)) - .0014
    if D:
        x = np.abs(arc)
        lid = np.hypot((x - EYE[0]) * 1.5, (z - EYE[1]) * .86)
        h = h + .0013 * smooth(.0062, .0050, lid) - .0010 * smooth(.0046, .0040, lid) + .0010 * smooth(.0034, .0026, lid)
        h = h - .0012 * smooth(.0011, .0004, np.abs(x - half * .74 - .0006)) * smooth(.872, .880, z)                             # la bocca
        h = h - .0016 * smooth(.0017, .0008, np.hypot(x - .0034, z - .8985)) + .0010 * smooth(.0016, .0006, x) * smooth(.862, .872, z)
        h = h - .0008 * (np.sin((z - x * .9) * 1500) > .35) * smooth(.866, .860, z)                                            # le squame del collo
    return (far - R(z)[0] - h) * .8


def ferrule(p):
    """Il puntale di bronzo: quello che batte per terra."""
    d = limb(p, (0, 0, .004), (0, 0, .062), .0052, .0170)
    d = join(d, egg(p, (0, 0, .066), (.0214, .0214, .0088)), .002)
    d = np.minimum(d, np.maximum(turning(p)[1] - .0182, span(p[:, 2], .066, .092)))
    a = turning(p)[0]
    return np.maximum(d, -p[:, 2]) + D * (.0009 * smooth(.0020, .0008, np.abs(p[:, 2] - .080)) + .0008 * smooth(.35, .10, np.abs((a * 6 / np.pi + p[:, 2] * 90) % 2 - 1)) * smooth(.056, .050, p[:, 2]))


# --- presa -----------------------------------------------------------------------------------------------------------------------------------

def lace(p):
    """Il laccio d'ocra incrociato sul cuoio: distanza dal filo più vicino, e dalla borchia sull'incrocio."""
    a, z = turning(p)[0], p[:, 2]
    out = np.full(len(p), 9.0, F)
    for hand in (1, -1):
        turn = (z / .046 - hand * a / (2 * np.pi)) % 1.0 - .5
        out = np.minimum(out, np.abs(turn) * .046 * .92)
    row = z / .046 - .5
    front = np.hypot(a * .0206, (row - np.round(row)) * .046)
    back = np.hypot((np.pi - np.abs(a)) * .0206, (row + .5 - np.round(row + .5)) * .046)
    return out, np.minimum(front, back)


def grip(p):
    _, far = turning(p)
    d, stud = lace(p)
    bulge = D * (.0013 * np.sqrt(np.maximum(1 - (d / .0026) ** 2, 0)) - .0009 * np.exp(-((d - .0034) / .0013) ** 2) + .0004 * noise(p, .004, 5))
    bulge = np.maximum(bulge, D * .0024 * np.sqrt(np.maximum(1 - (stud / .0040) ** 2, 0)))
    return np.maximum(far - .0206 - bulge, span(p[:, 2], .962, 1.228))


def collars(p):
    """Gli anelli di bronzo che chiudono la presa: un cordone fra due fili."""
    a, far = turning(p)
    d = np.full(len(p), 9.0, F)
    for at in (.958, 1.232):
        z = np.abs(p[:, 2] - at)
        prof = .0208 + .0036 * np.sqrt(np.maximum(1 - (z / .0088) ** 2, 0))
        if D:
            prof = prof - .0014 * smooth(.0012, .0004, np.abs(z - .0050)) - .0013 * smooth(.30, .0, np.abs((a * 9 / np.pi + (p[:, 2] - at) * 130) % 1.0 - .5)) * (z < .0044)
        d = np.minimum(d, np.maximum(far - prof, z - .0092))
    return d * .9


# --- testa -----------------------------------------------------------------------------------------------------------------------------------

def _rods():
    """Cinque tondini ritorti: escono dal calice, si allargano attorno alla brace, passano nell'anello e si aprono in punte, come le radici del bastone comune."""
    dots, along, which = [], [], []
    for k in range(5):
        t = np.linspace(0, 1, 260)
        wide = .0105 + .0520 * np.sin(np.pi * t ** .93) ** .80
        turn = 2 * np.pi * k / 5 + 2.35 * t
        body = np.stack([np.sin(turn) * wide, -np.cos(turn) * wide, FOOT + (TOP - FOOT) * t], 1)
        s = np.linspace(0, 1, 160)                                                       # le punte: su, in fuori, e ricadono
        bend = np.radians(6 + 130 * s ** 1.25)
        step = (.096, .082, .092, .078, .088)[k] / len(s)
        out, up = np.cumsum(np.sin(bend)) * step + .0105, np.cumsum(np.cos(bend)) * step + TOP
        b = 2 * np.pi * k / 5 + 2.35 + .50 * s
        curl = np.stack([np.sin(b) * out, -np.cos(b) * out, up], 1)
        one = np.concatenate([body, curl])
        dots.append(one)
        along.append(np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(one, axis=0), axis=1))]))
        which.append(np.concatenate([np.zeros(len(t)), s]))
    return np.stack(dots), np.concatenate(along).astype(F), np.concatenate(which).astype(F)


RODDED, ROD_RUN, ROD_CURL = _rods()
ROD = RODDED.reshape(-1, 3)
RODS = cKDTree(ROD)
BANDS = [tuple(one[138]) for one in RODDED]                         # un anello di bronzo dove ogni tondino è più in fuori
TIPS = [tuple(one[260 + 140]) for one in RODDED]


def _sides():
    """Due versi di traverso a ogni punto dei tondini, che non girano su sé stessi: su questi si conta la vite."""
    one, two = [], []
    for dots in RODDED:
        way = np.gradient(dots, axis=0)
        way /= np.linalg.norm(way, axis=1, keepdims=True)
        side = np.cross(way[0], (0, 0, 1.0))
        side /= np.linalg.norm(side)
        for w in way:
            side = side - w * (side @ w)
            side /= np.linalg.norm(side)
            one.append(side)
            two.append(np.cross(w, side))
    return np.array(one), np.array(two)


ROD_X, ROD_Y = _sides()


def screw(p, i):
    """Quanto si è su uno spigolo del ferro ritorto (0–1)."""
    q = p - ROD[i]
    return np.abs(np.sin(2 * np.arctan2((q * ROD_Y[i]).sum(1), (q * ROD_X[i]).sum(1)) + ROD_RUN[i] * 150)).astype(F)


def cage(p):
    far, i = RODS.query(p)
    thick = .0068 - .0038 * ROD_CURL[i] ** 1.6
    if D:                                                                                # ferro quadro ritorto: gli spigoli girano a vite
        thick = thick + .0016 * (screw(p, i) - .6) * (1 - ROD_CURL[i]) + .0004 * noise(p, .004, 3)
    return far - thick


def bands(p):
    d = np.full(len(p), 9.0, F)
    for at in BANDS:
        q = p - V(*at)
        d = np.minimum(d, egg(p, at, (.0106, .0106, .0086)) + D * .0010 * smooth(.0012, .0004, np.abs(np.abs(q[:, 2]) - .0030)))
    return d


def _leaves():
    """Le foglie del calice, una per tondino, dietro cui spariscono i loro piedi: punti di mezzo, verso, in fuori, di lato, e quanto si è in cima (0–1)."""
    out = []
    for one in RODDED:
        c = one[:86]
        way = np.gradient(c, axis=0)
        way /= np.linalg.norm(way, axis=1, keepdims=True)
        away = c - np.array(COAL) + (0, 0, .02)
        away -= way * (away * way).sum(1, keepdims=True)
        away /= np.linalg.norm(away, axis=1, keepdims=True)
        out.append((c, way, away, np.cross(way, away), np.linspace(0, 1, len(c))))
    return [np.concatenate(a) for a in zip(*out)]


LEAF, LEAF_WAY, LEAF_OUT, LEAF_SIDE, LEAF_UP = _leaves()
LEAFS = cKDTree(LEAF)
LEAF_WIDE = line([(0, .0125), (.22, .0150), (.50, .0125), (.75, .0072), (.92, .0026), (1, .0002)])


def leaf_at(p):
    """Dove si è sulla foglia più vicina: di lato, in fuori dal tondino, quanto in cima, scarto oltre i capi."""
    i = LEAFS.query(p)[1]
    q = p - LEAF[i]
    return (q * LEAF_SIDE[i]).sum(1), (q * LEAF_OUT[i]).sum(1), LEAF_UP[i].astype(F), np.abs((q * LEAF_WAY[i]).sum(1))


def leaves(p):
    u, h, s, past = leaf_at(p)
    half = LEAF_WIDE(s)[0]
    mid = .0092 + .0085 * s ** 3 - 13.0 * u * u
    thick = .0012
    if D:
        mid = mid + .0010 * np.exp(-(u / .0011) ** 2) * (1 - s) ** .5 + .0007 * smooth(.0022, .0014, half - np.abs(u))
    return np.maximum.reduce([np.abs(h - mid) - thick, np.abs(u) - half, past - .003]) * .7


CUP = line([(1.390, .0172), (1.396, .0204), (1.4035, .0186), (1.412, .0192), (1.428, .0226), (1.448, .0240), (1.459, .0268), (1.467, .0262), (1.474, .0130)])
CAP = line([(1.676, .0120), (1.682, .0194), (1.689, .0218), (1.697, .0194), (1.704, .0122), (1.710, .0118), (1.718, .0152), (1.7245, .0152), (1.7280, .0060)])


def band_gems(a, z):
    """La fascia del calice: distanza dall'ambra più vicina (nove, piccole: due grosse sembravano occhi) e i triangoli incisi fra l'una e l'altra (0–1)."""
    u = (a * 9 / (2 * np.pi)) % 1.0 - .5
    cut_ = np.minimum(np.abs(np.abs(np.abs(u) - .5) * .0162 * 1.5 + np.abs(z - 1.4335) * 1.0 - .0092), np.abs(np.abs(z - 1.4335) - .0128))
    return np.hypot(u * .0162, z - 1.4335), smooth(.0010, .0004, cut_) * smooth(.0150, .0142, np.abs(z - 1.4335))


def socket(p):
    """Il calice di bronzo sotto il cesto, e l'anello che lo chiude sopra e tiene la goccia d'ambra fra quattro griffe."""
    a, far = turning(p)
    z = p[:, 2]
    cup, cap = CUP(z)[0], CAP(z)[0]
    if D:
        bead = lambda n, at, tall: np.sqrt(np.maximum(1 - ((a * n / (2 * np.pi)) % 1.0 * 2 - 1) ** 2 - ((z - at) / tall) ** 2, 0))
        cup = cup - .0011 * smooth(.0012, .0004, np.abs(z - 1.4115)) + .0013 * bead(26, 1.4605, .0034) - .0009 * smooth(.0012, .0004, np.abs(z - 1.4555))
        far_gem, line_ = band_gems(a, z)
        cup = cup + .0022 * np.sqrt(np.maximum(1 - (far_gem / .0046) ** 2, 0)) + .0009 * smooth(.0014, .0006, np.abs(far_gem - .0056)) - .0010 * line_
        cap = cap + .0012 * bead(20, 1.689, .0040)
    d = np.minimum(np.maximum(far - cup, span(z, 1.390, 1.474)), np.maximum(far - cap, span(z, 1.676, 1.728))) * .75
    for k in range(4):
        b = np.pi / 4 + k * np.pi / 2
        dots = [(np.sin(b) * r, -np.cos(b) * r, h) for h, r in ((1.721, .0135), (1.734, .0166), (1.7475, .0166), (1.7585, .0120))]
        for i, (m, n) in enumerate(zip(dots, dots[1:])):
            d = np.minimum(d, limb(p, m, n, .0026 - .0004 * i, .0022 - .0005 * i))
    return d


DROP = (0, 0, 1.7440)


def drop(p):
    return egg(p, DROP, (.0146, .0146, .0215))


def ember(p):
    return coal(p, COAL, HOT, 6) - D * .0010 * (noise(p, .006, 2) - .5)


# --- quello che pende --------------------------------------------------------------------------------------------------------------------------

def rattles(p):
    """Un sonaglio di bronzo appeso a ogni punta: l'anello e la foglietta."""
    d = np.full(len(p), 9.0, F)
    for k, (x, y, z) in enumerate(TIPS):
        b, low = np.arctan2(x, -y), (.0, .006, .002, .008, .004)[k]
        q = (p - V(x, y, z - .0300 - low)) @ spun((0, 0, 1), np.degrees(b)).astype(F)
        cord = np.maximum(np.abs(q[:, 0]) + np.abs(q[:, 1]) - .0022, np.abs(q[:, 2] - .024 - low / 2) - .012 - low / 2)
        wide = .0098 * np.clip(np.minimum((q[:, 2] + .0165) / .0085, (.0190 - q[:, 2]) / .0275), 0, 1)
        plate = np.maximum.reduce([np.abs(q[:, 0]) - wide, np.abs(q[:, 1]) - .0024 * np.clip(wide / .0060, .4, 1), np.abs(q[:, 2]) - .0180])
        if D:
            plate = plate + .0007 * smooth(.0014, .0006, np.abs(wide - np.abs(q[:, 0]) - .0024))
        d = np.minimum(d, np.minimum(cord, plate) * .7)
    return d


def at(z, side, far):
    """Il punto a `far` metri dall'asse, a `side` gradi dal davanti."""
    return np.sin(np.radians(side)) * far, -np.cos(np.radians(side)) * far, z


WIDE = .0225
#        quota: lontananza dall'asse, gradi, quanto si gira su sé stesso (gradi)
TAILS = [line([(1.384, .0205, -30, 0), (1.360, .0290, -34, 10), (1.310, .0400, -46, 34), (1.254, .0395, -40, 6), (1.192, .0470, -47, -30), (1.128, .0500, -44, -6)]),
         line([(1.384, .0205, 6, 0), (1.364, .0290, 4, -8), (1.322, .0365, -2, -26), (1.277, .0350, 4, -4), (1.228, .0410, -1, 20), (1.197, .0420, 0, 12)])]
ENDS = (1.134, 1.204)
TIE = 1.3765


def tail_at(p, k):
    """Dove si è su un capo del nastro: di traverso, fuori, distanza dal fondo."""
    far, side, twist = TAILS[k](p[:, 2])
    s, b = np.radians(side), np.radians(side + twist)
    x, y = p[:, 0] - np.sin(s) * far, p[:, 1] + np.cos(s) * far
    return x * np.cos(b) + y * np.sin(b), x * np.sin(b) - y * np.cos(b), p[:, 2] - ENDS[k]


def ribbon(p):
    a, far = turning(p)
    z = p[:, 2]
    d = np.maximum(np.abs(far - .0196) - .0030, np.abs(z - TIE) - .0112)                                     # il giro attorno all'asta
    d = join(d, egg(p, at(TIE, -12, .0240), (.0105, .0075, .0120)), .003)                                    # il nodo
    for k in range(2):
        u, h, low = tail_at(p, k)
        cup = h + 7.0 * u * u
        d = np.minimum(d, np.maximum.reduce([np.abs(u) - WIDE / 2, np.abs(cup) - .0016, -low - .004 * np.cos(u * 240) * D, z - 1.384]))
    return d * .85


def beads(p):
    """Perle di vetro, un'ambra e un sonaglio di bronzo su un laccetto."""
    top, low = at(1.378, 112, .0215), at(1.246, 116, .0335)
    d = strand([top, at(1.358, 114, .0310), low], .0017, .0045)(p)
    for z, big, _ in BEADS:
        d = np.minimum(d, egg(p, at(z, 115, .0322), (big, big, big * .86)))
    return d


BEADS = ((1.330, .0072, rgb(66, 94, 116)), (1.3155, .0094, rgb(196, 112, 34)), (1.2990, .0072, rgb(186, 170, 138)), (1.2860, .0066, rgb(66, 94, 116)), (1.2735, .0072, rgb(150, 62, 40)), (1.2535, .0096, None))
PLUME, PLUME_AT = feather(at(1.372, 48, .0235), at(1.158, 52, .0500), .037, (.72, -1, .10), .014)
QUILL, QUILL_AT = feather(at(1.374, 76, .0225), at(1.206, 88, .0440), .029, (1, -.35, .10), .010)
TAG = at(1.312, -100, .0300)


def tag(p):
    """La targhetta d'osso con la runa, dal lato del nastro."""
    q = (p - V(*TAG)) @ spun((0, 0, 1), -100).astype(F)
    d = box(q, (0, 0, 0), (.0118, .0022, .0225), .0018)
    d = np.maximum(d, .0030 - np.hypot(q[:, 0], q[:, 2] - .0175))
    if D:
        d = d + .0011 * smooth(.0020, .0010, strokes(q[:, 0] / .0105, (q[:, 2] + .0035) / .0125, RUNES["perth"]) * .0110)
    return np.minimum(d, strand([at(1.378, -98, .0205), at(1.352, -100, .0290), at(1.330, -100, .0300)], .0014)(p))


# --- colori ------------------------------------------------------------------------------------------------------------------------------------

def bright(p, edge, deep, up):
    """Bronzo tenuto lucido dalle mani, come il fermaglio della veste: scuro solo negli incavi."""
    n = len(p)
    c = mix(flat(rgb(206, 138, 54), n), flat(rgb(164, 104, 42), n), fbm(p, .012, 2))
    c = mix(c, flat(rgb(104, 104, 70), n), smooth(.62, .80, fbm(p, .013, 7) + deep * .3) * .28)
    c, rough, _, _ = finish(c, edge * 1.2, deep * .95, rgb(255, 214, 132), .36, .85)
    return c, rough, np.full(n, .40, F), 0


def calyx(p, edge, deep, up):
    """Il bronzo del calice con le ambre piccole nella fascia."""
    c, rough, metal, _ = bright(p, edge, deep, up)
    far, _ = band_gems(turning(p)[0], p[:, 2])
    on = smooth(.0050, .0043, far)
    g, g_rough, _, g_lit = gem(p, edge, deep, up)
    return mix(c, g, on), rough + (g_rough - rough) * on, metal * (1 - on), g_lit * on


def leaf(p, edge, deep, up):
    """Il bronzo delle foglie: battuto e opaco (lucido rifletteva il cielo e veniva grigio), scuro verso il fondo, vivo sulla costa e sull'orlo."""
    n = len(p)
    u, _, s, _ = leaf_at(p)
    c, rough, _, _ = bright(p, edge * 0, deep, up)                                          # una lamina è tutta bordo: col bordo consumato veniva chiara dappertutto
    c = c * (.50 + .50 * smooth(.0, .55, s))[:, None] * (.86 + .28 * noise(p, .0045, 6))[:, None]
    ridge = np.maximum(smooth(.0016, .0007, np.abs(u)) * (1 - s) ** .5, smooth(.0019, .0010, LEAF_WIDE(s)[0] - np.abs(u)))
    c = mix(c, flat(rgb(255, 206, 118), n), ridge * .75)
    return c, np.maximum(rough, .56), np.full(n, .18, F), 0


def plate(p, edge, deep, up):
    c, rough, metal, _ = bright(p, edge * .30, deep * .6, up)
    return c * (.85 + .40 * noise(p, .0045, 6))[:, None], np.maximum(rough, .45), metal * .6, 0


def twisted(p, edge, deep, up):
    """Ferro quadro ritorto: gli spigoli a vite sono lucidi, le facce annerite."""
    n = len(p)
    _, i = RODS.query(p)
    c = mix(flat(rgb(104, 92, 82), n), flat(rgb(70, 60, 54), n), fbm(p, .014, 2)) * (.84 + .3 * noise(p, .003, 5))[:, None]
    c = mix(c, flat(rgb(112, 64, 36), n), smooth(.52, .74, fbm(p, .020, 7) + deep * .2) * .50)
    c = mix(c, flat(rgb(188, 170, 150), n), smooth(.72, .96, screw(p, i)) * (1 - ROD_CURL[i] * .4) * .62)
    c, rough, _, _ = finish(c, edge * 1.1, deep, rgb(196, 180, 160), .52, .75)
    return c, rough, np.full(n, .28, F), 0


def ash(p, edge, deep, up):
    n, z = len(p), p[:, 2]
    zone = smooth(CARVED[0], CARVED[0] + .002, z) * smooth(CARVED[1], CARVED[1] - .002, z)
    body, wire, rune, plait = carving(p)
    in_, nail = tongue(p)
    c = wood(p, rgb(118, 78, 46), rgb(86, 55, 34), rgb(56, 36, 25))
    c = mix(c, flat(rgb(46, 32, 25), n) * (.75 + .5 * noise(p, .004, 6))[:, None], zone * (1 - body))
    c = mix(c, wood(p, rgb(116, 78, 47), rgb(92, 61, 38), rgb(64, 43, 29)), smooth(.15, .45, plait) * zone)
    c = mix(c, wood(p, *PALE), body)
    c = mix(c, flat(rgb(26, 17, 13), n), rune * .92)
    c = c * (1 - .22 * smooth(1.30, 1.40, z))[:, None]
    c, rough, metal, _ = finish(c, edge * .8, deep * (1 - .6 * rune), rgb(188, 144, 94), .56, .5)
    shine = np.maximum(np.maximum(wire, in_), wrap(z))
    b, b_rough, b_metal, _ = bright(p, edge, deep, up)
    return mix(c, b, shine), rough + (b_rough - rough) * shine, metal + (b_metal - metal) * shine, rune * .40


def serpent_paint(p, edge, deep, up):
    n = len(p)
    x, z = np.abs(turning(p)[0]) * SKIN, p[:, 2]
    lid = np.hypot((x - EYE[0]) * 1.5, (z - EYE[1]) * .86)
    c = wood(p, *PALE)
    c, rough, metal, _ = finish(c, edge * .8, deep * 1.1, rgb(196, 152, 100), .52, .55)
    ball = smooth(.0040, .0034, lid)
    c = mix(c, flat(rgb(204, 96, 28), n), ball)
    c = mix(c, flat(rgb(20, 12, 10), n), smooth(.0011, .0006, np.abs(x - EYE[0])) * ball)
    return c, np.where(ball > .5, .25, rough), metal, ball * .50


def grip_paint(p, edge, deep, up):
    n = len(p)
    d, stud = lace(p)
    c = mix(flat(rgb(82, 53, 36), n), flat(rgb(56, 37, 27), n), smooth(.3, .75, fbm(p, .03, 3))) * (.84 + .30 * noise(p, .0032, 9))[:, None]
    c = mix(c, c * .45, smooth(.0062, .0030, d))
    c = mix(c, mix(flat(OCHRE, n), flat(OCHRE * .70, n), noise(p, .0030, 4)), smooth(.0030, .0023, d))
    c, rough, metal, _ = finish(c, edge * .5, deep * .8, rgb(178, 134, 78), .66, .4)
    on = smooth(.0044, .0036, stud)
    b, b_rough, b_metal, _ = bright(p, edge, deep, up)
    return mix(c, b, on), rough + (b_rough - rough) * on, metal + (b_metal - metal) * on, 0


def ribbon_paint(p, edge, deep, up):
    n, z = len(p), p[:, 2]
    a, far = turning(p)
    parts = [tail_at(p, k) for k in range(2)]
    off = np.stack([np.abs(h + 7.0 * u * u) + np.maximum(np.abs(u) - WIDE / 2, 0) for u, h, _ in parts])
    k = off.argmin(0)
    across, low = np.where(k == 0, parts[0][0], parts[1][0]), np.where(k == 0, parts[0][2], parts[1][2])
    around = z > TIE + .007
    c = tablet(flat(OCHRE, n), np.where(around, a * .0205, z), np.where(around, z - TIE, across), WIDE * .97, OCHRE, UMBER, CREAM)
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
            b, r, m, _ = bright(p, edge * .4, deep, up)
            c[k], rough[k], metal[k] = b[k], r[k], m[k]
        else:
            c[k], rough[k] = (tone * (.82 + .4 * noise(p, .004, 3))[:, None])[k], .26
    return mix(c, c * .35, np.clip(deep, 0, .8)), rough, metal, 0


def tag_paint(p, edge, deep, up):
    n = len(p)
    q = (p - V(*TAG)) @ spun((0, 0, 1), -100).astype(F)
    c, rough, metal, _ = bony(p, edge, deep, up)
    mark = smooth(.0021, .0011, strokes(q[:, 0] / .0105, (q[:, 2] + .0035) / .0125, RUNES["perth"]) * .0110) * (np.abs(q[:, 1]) < .004)
    cord = (q[:, 2] > .0195) | (np.abs(q[:, 0]) > .013)
    c = mix(c, flat(rgb(30, 20, 16), n), mark * .9)
    return np.where(cord[:, None], flat(rgb(96, 70, 46), n), c), rough, metal, 0


def gem(p, edge, deep, up):
    """Ambra: miele chiaro in cui passa la luce della brace."""
    n = len(p)
    c = mix(flat(rgb(178, 84, 18), n), flat(rgb(234, 164, 62), n), smooth(.38, .68, fbm(p, .009, 3)))
    return c, np.full(n, .14, F), np.zeros(n, F), .20 + .16 * smooth(.40, .70, fbm(p, .009, 3))


def coal_paint(p, edge, deep, up):
    c, glow = embers(p - V(*COAL), HOT[0])
    return c, np.full(len(p), .85, F), np.zeros(len(p), F), glow


def lights(name, q, n):
    """La luce della brace sul ferro e sul bronzo che la tengono: sta nella texture che arde."""
    if name not in ("cage", "socket", "leaves"):
        return np.zeros(len(q), F)
    way = V(*COAL) - q
    far = np.linalg.norm(way, axis=1)
    face = np.clip((n * way).sum(1) / far, 0, 1)
    return np.clip(.44 * face * smooth(.120, .035, far) * smooth(1.72, 1.68, q[:, 2]), 0, 1).astype(F)


PARTS = {
    "ferrule": ([(ferrule, "bright")], (-.026, -.026, -.004), (.026, .026, .098), .0026, 66, "staff"),
    **{k: ([(shaft, "ash")], None, None, 0, 0, "staff") for k in ("foot", "shin", "thigh", "neck")},                                   # già fatti: MADE
    "serpent": ([(serpent, "serpent")], (-.030, -.034, .838), (.030, .004, .912), .0016, 96, "staff"),
    "grip": ([(grip, "grip")], (-.028, -.028, .954), (.028, .028, 1.236), .0032, 64, "staff"),
    "collars": ([(collars, "bright")], (-.030, -.030, .944), (.030, .030, 1.246), .0024, 100, "staff"),
    "socket": ([(socket, "calyx"), (drop, "gem")], (-.032, -.032, 1.384), (.032, .032, 1.772), .0019, 300, "staff"),
    "leaves": ([(leaves, "leaf")], (-.084, -.084, 1.446), (.084, .084, 1.566), .0014, 170, "staff"),
    "cage": ([(cage, "twisted"), (bands, "bright"), (rattles, "plate")], (-.100, -.100, 1.452), (.100, .100, 1.790), .0018, 740, "staff"),   # i sonagli insieme: da soli `solid` li prende per briciole
    "coal": ([(ember, "coal")], (-.046, -.046, 1.512), (.046, .046, 1.636), .0036, 88, "staff"),
    "ribbon": ([(ribbon, "ribbon")], (-.066, -.066, 1.122), (.036, .030, 1.394), .0016, 136, "staff"),
    "beads": ([(beads, "beads")], (.008, -.010, 1.236), (.046, .034, 1.386), .0013, 116, "staff"),
    "tag": ([(tag, "tag")], (-.046, -.020, 1.280), (-.012, .024, 1.386), .0011, 40, "staff"),
    "plume": ([(PLUME, "plume")], (.000, -.076, 1.142), (.080, .004, 1.384), .0011, 58, "staff"),
    "quill": ([(QUILL, "quill")], (.006, -.040, 1.190), (.070, .034, 1.386), .0011, 46, "staff"),
}
PAINT = {"ash": ash, "bright": bright, "calyx": calyx, "leaf": leaf, "plate": plate, "twisted": twisted, "grip": grip_paint, "coal": coal_paint, "ribbon": ribbon_paint, "beads": beads_paint, "serpent": serpent_paint, "tag": tag_paint, "gem": gem,
         "plume": plumage(PLUME_AT, rgb(64, 45, 33), rgb(166, 138, 100)), "quill": plumage(QUILL_AT, rgb(44, 34, 30), rgb(112, 86, 62), 3.0)}
MADE = dict(zip(("foot", "shin", "thigh", None, "neck"), stick(lambda z: float(R(np.array([z]))[0][0]), (.088, .360, .645, .956, 1.234, 1.398))))
UNSEEN = {"grip": lambda m, n: (np.abs(n[:, 2]) > .8) & ((m[:, 2] < .966) | (m[:, 2] > 1.224)),                                  # i tagli, coperti dagli anelli
          "serpent": lambda m, n: turning(m)[1] < R(m[:, 2])[0] - .0010}                                                         # quello che sta dentro l'asta
WHOLE = {"grip": lambda p: turning(p)[1] - .0206}
ATLASES = {"staff": 1.0}
DENSITY = {"foot": .90, "serpent": 1.3, "coal": 1.4, "cage": .72, "ribbon": 1.0, "plume": 1.0, "socket": 1.1, "leaves": .95}
SHEETS = ("plume", "quill", "ribbon")
MIRRORED, FINE, THIN = (), tuple(PARTS), ("cage", "ribbon", "beads", "plume", "quill", "collars", "socket", "ferrule", "leaves", "tag", "serpent")
NEAR = {"ferrule": ["ferrule", "foot"], "foot": ["foot", "ferrule"], "shin": ["shin"], "thigh": ["thigh", "collars", "serpent"], "serpent": ["serpent", "thigh"], "grip": ["grip", "collars"],
        "collars": ["grip", "collars"], "neck": ["neck", "ribbon", "socket"], "socket": ["socket", "cage", "leaves"], "leaves": ["leaves", "cage", "socket"], "cage": ["cage", "coal", "socket", "leaves"],
        "coal": ["cage"], "ribbon": ["ribbon", "neck"], "beads": ["beads", "neck"], "tag": ["tag", "neck"], "plume": ["plume", "neck"], "quill": ["quill", "plume", "neck"]}
