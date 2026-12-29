"""Bastone del cervo, il raro del mago (`weapon_staff_stag`): la quercia diventa il collo e la testa di un cervo, i palchi veri salgono attorno alla
brace e la tengono fra le punte. Sull'asta, tinta di verde, sale lo stesso ramo di palco della veste, intarsiato in osso; presa di pelle pomellata,
collana d'ambra, stola d'oro, punte di palco appese (`stag.py`). Puntale, anelli e bronzo vengono da staff_seer.py; assi e comandi: staves.py."""
import numpy as np
from scipy.spatial import cKDTree

import staff_seer as S
import staves
from gown import RUNES, strokes
from paint import flat, mix, rgb
from sdf import F, V, egg, fbm, join, limb, noise, smooth
from staves import coal, cracks, embers, finish, grain, line, span, stick, strand, turning, wood

ALSO = (staves, S)
D = 1.0
GRIP, HANDLE = S.GRIP, S.HANDLE
FACING = 55                                                         # gradi: così in mano il cervo guarda dove guarda il mago
R = line([(-.02, .0140), (.06, .0148), (.35, .0163), (.70, .0166), (.95, .0160), (1.23, .0160), (1.36, .0166)])
COAL, HOT = (0, .012, 1.590), (.0430, .0420, .0520)
MOSS, MOSS_DARK = rgb(92, 94, 46), rgb(58, 62, 32)
GOLD, UMBER, IVORY = rgb(178, 124, 52), rgb(58, 38, 28), rgb(218, 200, 162)
DEER, DEER_DARK = rgb(146, 94, 56), rgb(98, 61, 38)
OAK = rgb(142, 97, 58), rgb(112, 74, 44), rgb(72, 47, 30)


# --- asta ------------------------------------------------------------------------------------------------------------------------------------

SKIN = .0163
AROUND = 2 * np.pi * SKIN
INLAID = (.176, .906)                                               # dove l'asta è tinta e intarsiata


def _branches():
    """I due palchi che salgono, davanti e dietro, sull'asta srotolata: punti (arco, quota) e mezza grossezza."""
    dots, half = [], []
    for side in (0, 1):
        base, sway = side * AROUND / 2, (1, -1)[side]
        z = np.linspace(INLAID[0] + .014, INLAID[1] - .016, 2400)
        x = lambda h: base + sway * .0062 * np.sin((h - .19) * 2 * np.pi / .148)
        dots.append(np.stack([x(z), z], 1))
        half.append(np.interp(z, (z[0], z[0] + .03, z[-1] - .05, z[-1]), (.0010, .0031, .0028, .0008)))
        for k, h in enumerate(np.arange(INLAID[0] + .040, INLAID[1] - .050, .037)):              # le punte, una per parte
            t = np.linspace(0, 1, 90)
            way = sway * (1 if k % 2 else -1)
            dots.append(np.stack([x(h) + way * .0185 * np.sin(t * np.pi / 2) ** .8, h + .030 * t ** 1.5], 1))
            half.append(.0027 * (1 - t) ** .55 + .0004)
    return np.concatenate(dots), np.concatenate(half).astype(F)


BRANCH, BRANCH_HALF = _branches()
BRANCHES = cKDTree(np.concatenate([BRANCH + (k * AROUND, 0) for k in (-1, 0, 1)]))
POINTS = (("TipL", (-.052, -.016, 1.812)), ("TipR", (.052, -.016, 1.812)))      # i fuochi in punta ai palchi (Staff)
SIGNS = ("kenaz", "ansuz", "perth")                                 # sul collo, sopra la presa: ardono


def inlay(q):
    """Distanza dall'intarsio d'osso (sotto zero = dentro)."""
    far, i = BRANCHES.query(np.stack([turning(q)[0] * SKIN, q[:, 2]], 1), k=4)
    return (far - BRANCH_HALF[i % len(BRANCH)]).min(1).astype(F)


def signs(q):
    """Le tre rune del collo, davanti (0–1)."""
    arc, z = turning(q)[0] * SKIN, q[:, 2]
    d = np.full(len(q), 9.0, F)
    for k, name in enumerate(SIGNS):
        d = np.minimum(d, strokes(arc / .0092, (z - 1.263 - k * .0250) / .0092, RUNES[name]) * .0092)
    return smooth(.0019, .0010, d)


def shaft(p):
    a, far = turning(p)
    z = p[:, 2]
    r = R(z)[0] + .0003 * np.sin(a * 2 + z * 9)
    for at, high in ((.1700, .0024), (.9120, .0026), (.9455, .0024), (1.250, .0024)):
        r = r + high * np.exp(-((z - at) / .0036) ** 2)
    if D:
        zone = smooth(INLAID[0], INLAID[0] + .002, z) * smooth(INLAID[1], INLAID[1] - .002, z)
        in_, nail = S.tongue(p)
        d = inlay(p)
        r = r + .0005 * (grain(p) - .5) * (1 - smooth(.0004, -.0004, d) * zone) + zone * (.0008 * smooth(.0004, -.0006, d) - .0009 * smooth(.0010, .0004, np.abs(d - .0009)))
        r = r - .0013 * signs(p) + .0012 * in_ + .0010 * nail * in_ + S.wrap(z) * (.0008 + .0011 * np.abs(np.sin(np.pi * (z / .0026 - a / (2 * np.pi)))))
    return (far - r) * .95


def seam(p):
    """La cucitura della presa, dietro: distanza di lato, e i punti a croce (0–1)."""
    a = np.angle(np.exp(1j * (turning(p)[0] - np.pi)))
    x, z = a * .0206, p[:, 2]
    t = (z / .0125) % 1.0 - .5
    cross = np.minimum(np.abs(np.abs(x) - np.abs(t) * .0125), 9)
    return np.abs(x), smooth(.0013, .0007, cross) * (np.abs(x) < .0066)


def grip(p):
    _, far = turning(p)
    x, sewn = seam(p)
    bulge = D * (.0010 * sewn - .0010 * smooth(.0011, .0004, x) + .0005 * noise(p, .004, 5) + .0008 * noise(p, .018, 3))
    for at in (.968, 1.222):                                                             # il cordolo ai due capi
        bulge = bulge + D * .0014 * np.sqrt(np.maximum(1 - ((p[:, 2] - at) / .0042) ** 2, 0))
    return np.maximum(far - .0202 - bulge, span(p[:, 2], .962, 1.228))


# --- la testa di cervo -----------------------------------------------------------------------------------------------------------------------
# Si guarda la metà destra (x > 0): l'altra è uguale.

# Il muso si disegna di profilo, steso dritto: `s` corre dalla nuca al naso, `h` è l'altezza sopra la linea della nuca, `x` di lato.

NAPE, LONG = V(0, .004, 1.5200), .114
DOWN = np.radians(38)
FORWARD, OVER = V(0, -np.cos(DOWN), -np.sin(DOWN)), V(0, -np.sin(DOWN), np.cos(DOWN))
#                quota di LONG:  sopra,  sotto,  mezza larghezza
PROFILE = np.array([(-.04, -.0060, -.0380, .0200), (.12, .0000, -.0500, .0250), (.28, .0030, -.0550, .0272), (.40, .0008, -.0530, .0268), (.50, -.0062, -.0475, .0222), (.62, -.0098, -.0420, .0176),
                    (.76, -.0092, -.0385, .0152), (.88, -.0092, -.0385, .0164), (.96, -.0112, -.0372, .0154), (1.02, -.0160, -.0330, .0116)])
EYE_AT = (.0485, -.0150)


def half(p):
    return np.stack([np.abs(p[:, 0]), p[:, 1], p[:, 2]], 1)


def skull(p):
    """Le tre misure del muso: di lato, verso il naso, sopra la nuca."""
    r = p - NAPE
    return np.abs(p[:, 0]), r @ FORWARD, r @ OVER


def on_skull(x, s, h):
    return V(x, 0, 0) + NAPE + FORWARD * s + OVER * h


def almond(s, h):
    """L'occhio, a mandorla: sotto 1 = dentro."""
    u = (s - EYE_AT[0]) / .0088
    v = (h - EYE_AT[1] + .30 * (s - EYE_AT[0])) / .0052
    return np.abs(v) + np.minimum(u * u, 4)


def curl(s, h):
    """La voluta intagliata sulla guancia: distanza dal solco."""
    u, v = s - .0290, h + .0340
    r, a = np.hypot(u, v), np.arctan2(v, u)
    turn = (r / .0037 - (a + 2.2) / (2 * np.pi)) % 1.0
    d = np.minimum(turn, 1 - turn) * .0037
    tail = np.where((s > .0285) & (s < .062), np.abs(h + .0340 + .0112 * np.cos((s - .0290) * 62)), 9.0)
    return np.minimum(np.where(r < .0112, d, 9.0), tail)


def ear(q):
    """Orecchio: una foglia concava che va in fuori e un po' in dietro."""
    a, b = V(.021, .010, 1.4990), V(.0880, .034, 1.5080)
    way = (b - a) / np.linalg.norm(b - a)
    look = V(.25, -.95, .20)
    look = look - way * (look @ way)
    look /= np.linalg.norm(look)
    side = np.cross(way, look)
    s = (q - a) @ way / np.linalg.norm(b - a)
    u, h = (q - a) @ side, (q - a) @ look
    wide = .0235 * np.sqrt(np.clip(s * .8 + .06, 0, 1)) * np.clip((1.02 - s) / .60, 0, 1) ** .70 + .0004
    cup = h - 13 * u * u + .006 * np.sin(np.clip(s, 0, 1) * np.pi)
    d = np.maximum(np.abs(cup) - .0026, np.abs(u) - wide)
    return np.maximum(d, np.maximum(-s - .10, s - 1.02) * .055) * .7


def locks(p):
    """La criniera: ciocche che scendono, una fila sfalsata sull'altra. Quanto sporgono (0–1) e dove si è nella ciocca (0 = in mezzo)."""
    a, z = np.arctan2(p[:, 0], -(p[:, 1] - .005)), p[:, 2]
    best, core = np.zeros(len(p), F), np.ones(len(p), F)
    for k in (0, 1):                                                                     # la fila di sopra copre quella di sotto
        row = np.floor(z / .0215 + .5 * k) - .5 * k
        t = z / .0215 - row                                                              # 0 in punta, 1 alla radice
        n = 11
        u = (a / (2 * np.pi) * n + .5 * (row * 2 % 2) + .10 * np.sin(row * 5) + .22 * (1 - t) * np.sin(row * 3 + 1)) % 1.0 - .5
        wide = .52 * np.clip(t + .06, 0, 1) ** .60
        side = np.abs(u) / np.maximum(wide, .02)
        high = np.sqrt(np.maximum(1 - side ** 2, 0)) * (1.05 - .75 * t)
        core, best = np.where(high > best, side, core), np.maximum(best, high)
    return best, core


def maned(p):
    """Dove c'è la criniera (0–1): dal collare fin sotto la mandibola, e dietro fino alla nuca."""
    z, y = p[:, 2], p[:, 1]
    return smooth(1.350, 1.358, z) * smooth(1.462 + np.clip(y, -.02, .03) * 1.2, 1.440 + np.clip(y, -.02, .03) * 1.2, z) * smooth(-.046, -.036, y)


def band(p):
    """Il cerchietto di bronzo sulla fronte, da un palco all'altro, con una punta che scende in mezzo: distanza dal suo filo, sulla pelle."""
    x, s, h = skull(p)
    peak = .0350 + .0085 * np.clip(1 - x / .011, 0, 1)
    return np.where(h > -.0190, np.maximum(.0270 + .0004 - s, s - peak), 9.0)


GEM = on_skull(0, .0355, .0020)


def head(p):
    q = half(p)
    x, s, h = skull(p)
    u = s / LONG
    top, low, wide = (np.interp(u, PROFILE[:, 0], PROFILE[:, k]) for k in (1, 2, 3))
    tall, mid = (top - low) / 2, (top + low) / 2
    t = (h - mid) / tall
    wide = wide * (1 - .30 * np.clip(t, 0, 1.2) ** 2 * smooth(.42, .60, u) - .34 * np.clip(-t, 0, 1.2) ** 1.6)                              # il naso stretto sopra, la mandibola sotto
    face = ((x / wide) ** 2.5 + np.abs(t) ** 2.5) ** .4
    face = (face - 1) * np.minimum(wide, tall) * .8
    face = -join(-face, -np.maximum(s - LONG, -.004 - s), .010)
    d = join(limb(p, (0, 0, 1.334), (0, .003, 1.398), .0185, .0300), limb(p, (0, .003, 1.398), (0, .010, 1.478), .0300, .0255), .012)      # il collo, che si gonfia nella criniera
    d = join(d, face, .012)
    d = join(d, limb(q, on_skull(.0190, .0300, -.0040), on_skull(.0196, .0560, -.0100), .0056, .0034), .008)                               # l'arcata, che ombreggia l'occhio
    d = join(d, egg(q, on_skull(.0170, .0300, -.0330), (.0110, .0170, .0170)), .006)                                                      # la guancia
    d = join(d, egg(q, (.0190, .0030, 1.5080), (.0125, .0125, .0110)), .005)                                                               # da dove nascono i palchi
    d = join(d, ear(q), .003)
    if D:
        m, (high, core) = maned(p), locks(p)
        eye = almond(s, h)
        side = smooth(.008, .012, x)
        d = d + side * (.0022 * smooth(1.45, 1.05, eye) - .0030 * np.sqrt(np.clip(1 - eye, 0, 1)) - .0010 * smooth(.35, .10, np.abs(eye - 1.50)))   # l'orbita, il bulbo, le palpebre
        tear = np.abs(h - EYE_AT[1] + .0030 + .45 * (s - .0560)) + 9 * np.maximum(np.maximum(.0560 - s, s - .0690), 0)
        d = d + side * .0013 * smooth(.0018, .0006, tear)
        d = d + .0030 * smooth(1.0, .45, np.hypot((s - .1075) / .0052, (h + .0185 + .5 * (s - .1075)) / .0036)) * smooth(.004, .007, x)      # le narici
        d = d + .0012 * smooth(.0010, .0004, np.abs(s - .1015 - .30 * (h + .015))) * smooth(-.0275, -.0250, h)                             # il bordo del tartufo
        mouth = np.abs(h + .0292 + .0020 * np.sin((s - .068) * 95))
        d = d + .0022 * smooth(.0017, .0006, mouth) * smooth(.0620, .0700, s)
        d = d + .0010 * smooth(.0010, .0003, curl(s, h)) * side * (1 - m)
        d = d - m * (.0046 * high - .0020) + m * .0006 * (np.sin(core * 11) > .2) * (core < 1)
        d = d - .0014 * smooth(.0006, -.0004, band(p)) + .0008 * smooth(.0007, .0002, np.abs(band(p) - .0008))
        d = d + .0003 * (grain(p) - .5) * (1 - m)
    return d * .80


def brow_gem(p):
    """L'ambra sulla fronte."""
    return egg(p, GEM, (.0076, .0070, .0086))


BEAM = [(.020, .003, 1.508, .0140), (.042, .020, 1.534, .0126), (.078, .030, 1.566, .0116), (.101, .030, 1.616, .0106), (.105, .017, 1.674, .0094), (.093, .000, 1.732, .0074), (.071, -.011, 1.778, .0050), (.052, -.016, 1.812, .0020)]
SPIKES = [[(.034, .012, 1.522, .0104), (.056, -.026, 1.530, .0088), (.060, -.054, 1.560, .0066), (.046, -.062, 1.606, .0022)],                      # davanti alla brace
          [(.095, .031, 1.600, .0094), (.121, .020, 1.616, .0070), (.134, .004, 1.660, .0022)],                                                      # in fuori
          [(.104, .024, 1.646, .0086), (.080, .046, 1.660, .0066), (.050, .046, 1.690, .0022)],                                                      # sopra la brace, dietro
          [(.104, .013, 1.686, .0084), (.126, .024, 1.718, .0060), (.130, .028, 1.768, .0020)],
          [(.093, .000, 1.732, .0066), (.104, .015, 1.772, .0046), (.102, .023, 1.814, .0020)]]
TIPS = np.array([BEAM[-1][:3]] + [s[-1][:3] for s in SPIKES], F)


def antlers(p):
    q = half(p)
    out = np.full(len(p), 9.0, F)
    for points in (BEAM, *SPIKES):
        for a, b in zip(points[:-1], points[1:]):
            out = join(out, limb(q, a[:3], b[:3], a[3], b[3]), .004 if points is BEAM else .006)
    base = limb(q, (.0185, .002, 1.5035), (.0225, .005, 1.5105), .0172, .0165)                                                             # la rosa
    if D:
        base = base - .0026 * noise(p, .007, 2)
        out = out - .0019 * (noise(p * V(1, 1, .30), .0052, 4) - .5) - .0011 * (fbm(p, .013, 6) - .5)
    return join(out, base, .003)


def cradle(p):
    """Quattro griffe di bronzo che escono dalla nuca e reggono la brace."""
    d = join(limb(p, (0, .006, 1.500), (0, .012, 1.522), .0150, .0170), egg(p, (0, .012, 1.5300), (.0265, .0265, .0100)), .004)
    for k in range(4):
        b = np.pi / 4 + k * np.pi / 2
        dots = [(np.sin(b) * r, .012 - np.cos(b) * r, h) for h, r in ((1.528, .016), (1.545, .0370), (1.572, .0480), (1.604, .0460), (1.630, .0350))]
        for i, (m, n) in enumerate(zip(dots, dots[1:])):
            d = join(d, limb(p, m, n, .0050 - .0009 * i, .0041 - .0009 * i), .002)
    if D:
        d = d + .0009 * smooth(.0012, .0004, np.abs(p[:, 2] - 1.530))
    return d


def ember(p):
    return coal(p, COAL, HOT, 9) - D * .0010 * (noise(p, .006, 2) - .5)


# --- quello che porta ------------------------------------------------------------------------------------------------------------------------

ROUND = [np.sign(k) * abs(k) ** .92 * 2.55 for k in np.linspace(-1, 1, 11)]
NECKLACE = [(np.sin(b) * (.0335 + .0040 * np.cos(b / 2) ** 4), .006 - np.cos(b) * (.0318 + .0062 * np.cos(b / 2) ** 4), 1.402 - .034 * np.cos(b / 2) ** 4) for b in ROUND]
BEAD = [.0056 + .0044 * np.cos(b / 2) ** 4 for b in ROUND]


def necklace(p):
    d = np.full(len(p), 9.0, F)
    for at, big in zip(NECKLACE, BEAD):
        d = np.minimum(d, egg(p, at, (big, big, big * .92)))
    return np.minimum(d, strand(NECKLACE, .0022)(p))


def pendant(p):
    """La medaglia di bronzo in fondo alla collana, con la runa."""
    q = p - V(0, -.0300, 1.3435)
    r = np.hypot(q[:, 0], q[:, 2])
    d = np.maximum(r - .0165, np.abs(q[:, 1]) - .0034)
    if D:
        d = d - .0010 * smooth(.0016, .0008, np.abs(r - .0143)) + .0014 * smooth(.0021, .0011, strokes(q[:, 0] / .0092, q[:, 2] / .0092, RUNES["ansuz"]) * .0092)
    return d


TIE, WIDE, LOW = 1.3300, .0265, 1.118
TAIL = line([(1.338, .0225, -52), (1.314, .0300, -54), (1.270, .0385, -60), (1.215, .0400, -56), (1.160, .0450, -61), (1.110, .0470, -59)])


def tail_at(p):
    far, side = TAIL(p[:, 2])
    s, b = np.radians(side), np.radians(side + 14 * np.sin((p[:, 2] - 1.10) * 26))
    x, y = p[:, 0] - np.sin(s) * far, p[:, 1] + np.cos(s) * far
    return x * np.cos(b) + y * np.sin(b), x * np.sin(b) - y * np.cos(b), p[:, 2] - LOW


def stole(p):
    """La stola: un giro sotto il collo e un capo lungo, a punta, con le rune."""
    _, far = turning(p)
    z = p[:, 2]
    d = np.maximum(np.abs(far - .0192) - .0032, np.abs(z - TIE) - .0125)
    d = join(d, egg(p, S.at(TIE, -50, .0235), (.0095, .0085, .0125)), .003)
    u, h, low = tail_at(p)
    cup = h + 6.0 * u * u
    return np.minimum(d, np.maximum.reduce([np.abs(u) - WIDE / 2, np.abs(cup) - .0016, (np.abs(u) * .9 - low - .002) * .75, z - 1.340])) * .85


#         gradi, lontananza, quota in cima, lunghezza, grossezza, punta che scappa di lato
HUNG = ((52, .0330, 1.292, .086, .0074, .012), (80, .0350, 1.262, .070, .0066, -.010))


def tines(p):
    """Due punte di palco appese ai laccetti, coi cappucci di bronzo."""
    d = np.full(len(p), 9.0, F)
    for side, far, top, long, big, off in HUNG:
        a, b, c = S.at(top, side, far), S.at(top - long * .55, side + off * 300, far + .005), S.at(top - long, side + off * 900, far + .003)
        d = np.minimum(d, join(limb(p, a, b, big, big * .72), limb(p, b, c, big * .72, .0014), .003))
    return d - (D * .0007 * (noise(p * V(1, 1, .3), .004, 4) - .5))


def caps(p):
    d = np.full(len(p), 9.0, F)
    for side, far, top, long, big, off in HUNG:
        a = S.at(top + .002, side, far)
        d = np.minimum(d, egg(p, a, (big * 1.28, big * 1.28, .0098)))
        d = np.minimum(d, strand([S.at(1.342, side, .0205), S.at((1.342 + top) / 2 + .008, side, (.0215 + far) / 2 + .003), S.at(top + .006, side, far)], .0021)(p))
    return d


BELLS = (.1270, .0135, 1.6300)


def bells(p):
    """Una foglietta di bronzo appesa a ogni palco."""
    q = half(p) - V(*BELLS)
    cord = np.maximum(np.hypot(q[:, 0], q[:, 1]) - .0024, np.maximum(-.040 - q[:, 2], q[:, 2] - .002))
    w = q[:, 2] + .056
    wide = .0112 * np.clip(np.minimum((w + .0185) / .0095, (.0205 - w) / .0290), 0, 1)
    leaf = np.maximum.reduce([np.abs(q[:, 0]) - wide, np.abs(q[:, 1]) - .0026 * np.clip(wide / .0060, .4, 1), np.abs(w) - .0200])
    if D:
        leaf = leaf + .0007 * smooth(.0014, .0006, np.abs(wide - np.abs(q[:, 0]) - .0026))
    return np.minimum(cord, leaf) * .7


# --- colori ------------------------------------------------------------------------------------------------------------------------------------

def oak(p, edge, deep, up):
    n, z = len(p), p[:, 2]
    zone = smooth(INLAID[0], INLAID[0] + .002, z) * smooth(INLAID[1], INLAID[1] - .002, z)
    in_, _ = S.tongue(p)
    d, rune = inlay(p), signs(p)
    c = wood(p, *OAK)
    green = mix(flat(MOSS, n), flat(MOSS_DARK, n), smooth(.30, .75, grain(p))) * (.80 + .4 * noise(p, .006, 6))[:, None]
    c = mix(c, green, zone * .92)
    bone = mix(flat(IVORY, n), flat(rgb(184, 158, 116), n), fbm(p * V(1, 1, .4), .012, 6))
    c = mix(c, flat(rgb(26, 24, 16), n), smooth(.0016, .0004, np.abs(d - .0008)) * zone * .8)
    c = mix(c, bone, smooth(.0003, -.0005, d) * zone)
    c = mix(c, flat(rgb(26, 17, 13), n), rune * .92)
    c, rough, metal, _ = finish(c, edge * .7, deep * (1 - .6 * rune), rgb(196, 158, 108), .54, .5)
    shine = np.maximum(in_, S.wrap(z))
    b, b_rough, b_metal, _ = S.bright(p, edge, deep, up)
    return mix(c, b, shine), rough + (b_rough - rough) * shine, metal + (b_metal - metal) * shine, rune * .62


def head_paint(p, edge, deep, up):
    n = len(p)
    x, s, h = skull(p)
    m, (high, core) = maned(p), locks(p)
    face, side = 1 - m, smooth(.008, .012, x)
    c = wood(p, rgb(214, 136, 72), rgb(184, 110, 56), rgb(134, 80, 44))
    c = mix(c, wood(p, rgb(186, 116, 62), rgb(146, 88, 48), rgb(96, 60, 36)) * (.62 + .62 * high)[:, None], m)
    eye = almond(s, h)
    pale = np.maximum.reduce([smooth(3.4, 1.6, eye) * side * .55, smooth(.0800, .0960, s) * .72, smooth(-.0260, -.0330, h) * smooth(.040, .070, s) * .75]) * face
    c = mix(c, flat(rgb(248, 214, 160), n), pale)                                                                                        # chiaro attorno all'occhio, sul muso e sotto
    c = mix(c, flat(rgb(88, 54, 35), n), smooth(.0110, .0040, x) * smooth(.036, .046, s) * smooth(.092, .076, s) * smooth(-.013, -.008, h) * .60 * face)   # la lista scura sul naso
    c = mix(c, flat(rgb(50, 31, 23), n), smooth(.0010, .0003, curl(s, h)) * side * face * .75)
    q = half(p)
    inside = smooth(.032, .042, q[:, 0]) * smooth(.0004, -.0014, p[:, 1] - .012 - .30 * (q[:, 0] - .021))
    c = mix(c, flat(rgb(206, 164, 120), n), inside * .55)
    c, rough, metal, _ = finish(c, edge * .8, deep * .85, rgb(232, 194, 142), .56, .60)
    nose = smooth(.1010, .1025, s - .30 * (h + .015)) * smooth(-.0280, -.0262, h)
    c = mix(c, flat(rgb(44, 27, 21), n), smooth(.0016, .0007, np.abs(h + .0292 + .0020 * np.sin((s - .068) * 95))) * smooth(.062, .070, s) * .85)
    c = mix(c, flat(rgb(30, 21, 19), n), nose * .95)
    rough = rough - .22 * nose
    lid = smooth(2.1, 1.5, eye) * side
    c = mix(c, flat(rgb(28, 18, 15), n), lid * .95)
    ball = smooth(1.02, .86, eye) * side
    c = mix(c, mix(flat(rgb(214, 96, 22), n), flat(rgb(255, 190, 90), n), smooth(.6, .15, eye)), ball)
    on = smooth(.0004, -.0004, band(p))
    b, b_rough, b_metal, _ = S.bright(p, edge * .6, deep * .7, up)
    return mix(c, b, on), rough + (b_rough - rough) * on, metal + (b_metal - metal) * on, ball * (.42 + .30 * smooth(.7, .1, eye))


def medal(p, edge, deep, up):
    c, rough, metal, _ = S.bright(p, edge, deep, up)
    mark = smooth(.0022, .0012, strokes(p[:, 0] / .0092, (p[:, 2] - 1.3435) / .0092, RUNES["ansuz"]) * .0092) * (p[:, 1] < -.0300)
    return mix(c, flat(rgb(40, 24, 16), len(p)), mark * .9), rough, metal, 0


def veins(p):
    """Il fuoco che risale i palchi nelle crepe, vivo vicino alla brace (0–1)."""
    far = np.linalg.norm(p - V(*COAL), axis=1)
    crack = cracks(p * V(1, 1, .30), .0170, 5)
    return smooth(.115, .030, crack) * smooth(.150, .055, far) * (.55 + .60 * noise(p, .022, 14))


def antler_paint(p, edge, deep, up):
    n = len(p)
    tip = np.min(np.linalg.norm(half(p)[:, None] - TIPS[None], axis=2), axis=1)
    c = mix(flat(rgb(136, 104, 72), n), flat(rgb(96, 70, 48), n), smooth(.35, .7, fbm(p * V(1, 1, .4), .018, 6)))
    c = mix(c, flat(rgb(226, 208, 170), n), smooth(.075, .010, tip) * .94)
    c = mix(c, flat(rgb(190, 162, 122), n), np.clip(edge * 1.1, 0, .6))
    return mix(c, flat(rgb(44, 32, 24), n), np.clip(deep * 1.4, 0, .85)), np.full(n, .74, F), np.zeros(n, F), veins(p)


def tine_paint(p, edge, deep, up):
    n = len(p)
    tip = np.min([np.linalg.norm(p - V(*S.at(top - long, side + off * 900, far + .003)), axis=1) / long for side, far, top, long, big, off in HUNG], axis=0)
    c = mix(flat(rgb(120, 90, 62), n), flat(rgb(226, 208, 170), n), smooth(.85, .20, tip))
    return finish(c * (.84 + .3 * noise(p * V(1, 1, .3), .005, 4))[:, None], edge * .5, deep, IVORY, .55)


def hide(p, edge, deep, up):
    """Pelle di cervo rasata, coi pomelli chiari in fila; dietro la cucitura d'osso."""
    n = len(p)
    a, z = turning(p)[0], p[:, 2]
    c = mix(flat(DEER, n), flat(DEER_DARK, n), smooth(.35, .75, fbm(p, .05, 4)) * .8) * (.84 + .30 * noise(p * V(1, 1, .35), .0026, 9))[:, None]
    row = np.floor(z / .0205)
    turn_ = a / (2 * np.pi) * 6 + .5 * (row % 2)
    dice = lambda k: (np.sin(row * 12.9 + (np.floor(turn_) % 6) * 78.2 + k * 37.7) * 4375.85) % 1.0                                      # ogni pomello ha il suo posto e la sua misura
    wavy = (noise(p, .0045, 12) - .5) * .0030
    spot = np.hypot((turn_ % 1.0 - .5) * AROUND * 1.25 / 6 + (dice(1) - .5) * .0062, ((z / .0205) % 1.0 - .5) * .0205 * .78 + (dice(2) - .5) * .0050) + wavy
    big = np.where(dice(4) > .16, .0026 + .0024 * dice(3), -.01)
    x, sewn = seam(p)
    c = mix(c, flat(rgb(230, 208, 166), n), smooth(big + .0010, big - .0008, spot) * smooth(.0060, .0090, x) * .92)
    c = mix(c, flat(rgb(40, 26, 19), n), smooth(.0014, .0005, x) * .8)
    c = mix(c, flat(rgb(196, 170, 124), n), sewn * .95)
    edge_ = smooth(.0052, .0040, np.minimum(np.abs(z - .968), np.abs(z - 1.222)))
    c = mix(c, flat(rgb(84, 54, 36), n), edge_)
    return finish(c, edge * .4, deep * .8, rgb(196, 150, 100), .72, .35)


def stole_paint(p, edge, deep, up):
    n, z = len(p), p[:, 2]
    u, h, low = tail_at(p)
    on_tail = np.abs(h + 6.0 * u * u) + np.maximum(np.abs(u) - WIDE / 2, 0) < .0045
    c = flat(GOLD, n) * (.84 + .26 * (np.sin(u * 5200) * np.sin(z * 5200) * .5 + .5))[:, None]
    side = np.where(on_tail, WIDE / 2 - np.abs(u), .0125 - np.abs(z - TIE))
    c = mix(c, flat(UMBER, n), np.maximum(smooth(.0009, .0003, np.abs(side - .0040)), smooth(.0016, .0009, side)) * .95)
    d = np.full(n, 9.0, F)
    for k, name in enumerate(("gebo", "kenaz", "ansuz", "naudiz", "perth")):
        d = np.minimum(d, strokes(u / .0070, (z - 1.158 - k * .0265) / .0082, RUNES[name]) * .0074)
    c = mix(c, flat(rgb(48, 30, 22), n), smooth(.0018, .0010, d) * on_tail)
    c = c * (.86 + .26 * fbm(p, .03, 2))[:, None]
    return finish(c, edge * .25, deep, rgb(226, 188, 116), .90)


def amber(p, edge, deep, up):
    c, rough, metal, glow = S.gem(p, edge, deep, up)
    cord = np.min([np.linalg.norm(p - V(*at), axis=1) / big for at, big in zip(NECKLACE, BEAD)], axis=0) > 1.12
    return np.where(cord[:, None], flat(rgb(70, 46, 32), len(p)), c), np.where(cord, .9, rough), metal, np.where(cord, 0, glow * .8)


def coal_paint(p, edge, deep, up):
    c, glow = embers(p - V(*COAL), HOT[0])
    return c, np.full(len(p), .85, F), np.zeros(len(p), F), glow


def lights(name, q, n):
    """La luce della brace su palchi, testa e griffe."""
    if name not in ("antlers", "head", "cradle"):
        return np.zeros(len(q), F)
    way = V(*COAL) - q
    far = np.linalg.norm(way, axis=1)
    face = np.clip((n * way).sum(1) / far, 0, 1)
    return np.clip(.40 * face * smooth(.135, .035, far), 0, 1).astype(F)


PARTS = {
    "ferrule": ([(S.ferrule, "bright")], (-.026, -.026, -.004), (.026, .026, .098), .0026, 66, "staff"),
    **{k: ([(shaft, "oak")], None, None, 0, 0, "staff") for k in ("foot", "shin", "thigh", "neck")},                                   # già fatti: MADE
    "grip": ([(grip, "hide")], (-.028, -.028, .954), (.028, .028, 1.236), .0032, 64, "staff"),
    "collars": ([(S.collars, "bright")], (-.030, -.030, .944), (.030, .030, 1.246), .0024, 100, "staff"),
    "head": ([(head, "head"), (brow_gem, "gem")], (-.100, -.112, 1.318), (.100, .056, 1.536), .0018, 820, "staff"),
    "antlers": ([(antlers, "antler")], (-.148, -.078, 1.480), (.148, .062, 1.828), .0024, 760, "staff"),
    "cradle": ([(cradle, "bright")], (-.060, -.048, 1.494), (.060, .072, 1.644), .0018, 190, "staff"),
    "coal": ([(ember, "coal")], (-.050, -.038, 1.530), (.050, .062, 1.650), .0036, 88, "staff"),
    "necklace": ([(necklace, "amber")], (-.050, -.052, 1.352), (.050, .048, 1.416), .0014, 250, "staff"),
    "pendant": ([(pendant, "medal")], (-.020, -.038, 1.322), (.020, -.024, 1.365), .0010, 60, "staff"),
    "stole": ([(stole, "stole")], (-.062, -.052, 1.108), (.030, .030, 1.356), .0016, 110, "staff"),
    "tines": ([(tines, "tine"), (caps, "bright")], (.004, -.040, 1.176), (.052, .020, 1.352), .0014, 120, "staff"),
    "bells": ([(bells, "plate")], (-.142, .002, 1.548), (.142, .028, 1.640), .0013, 90, "staff"),
}
PAINT = {"oak": oak, "bright": S.bright, "medal": medal, "plate": S.plate, "hide": hide, "head": head_paint, "antler": antler_paint, "tine": tine_paint, "coal": coal_paint, "gem": S.gem, "amber": amber, "stole": stole_paint}
MADE = dict(zip(("foot", "shin", "thigh", None, "neck"), stick(lambda z: float(R(np.array([z]))[0][0]), (.088, .360, .645, .956, 1.234, 1.345))))
UNSEEN = {"grip": lambda m, n: (np.abs(n[:, 2]) > .8) & ((m[:, 2] < .966) | (m[:, 2] > 1.224))}                                   # i tagli, coperti dagli anelli
WHOLE = {"grip": lambda p: turning(p)[1] - .0206}
ATLASES = {"staff": 1.0}
DENSITY = {"foot": .90, "coal": 1.3, "head": 1.45, "antlers": .72, "necklace": 1.1}
SHEETS = ("stole",)
MIRRORED, FINE, THIN = (), tuple(PARTS), ("stole", "necklace", "tines", "bells", "collars", "cradle", "ferrule", "antlers", "head", "pendant")
NEAR = {"ferrule": ["ferrule", "foot"], "foot": ["foot", "ferrule"], "shin": ["shin"], "thigh": ["thigh", "collars"], "grip": ["grip", "collars"], "collars": ["grip", "collars"],
        "neck": ["neck", "stole", "head"], "head": ["head", "antlers", "necklace"], "antlers": ["antlers", "head", "coal"], "cradle": ["cradle", "head", "coal"], "coal": ["cradle"],
        "necklace": ["necklace", "head"], "pendant": ["pendant", "neck"], "stole": ["stole", "neck"], "tines": ["tines", "neck"], "bells": ["bells"]}
