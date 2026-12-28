"""Bastone di frassino, il comune del mago (`weapon_staff_base`): un ramo nodoso con la corteccia rimasta in cima e in fondo, la presa di cuoio
e in cima le radici carbonizzate che stringono una brace del focolare. Attrezzi, assi e comandi: staves.py."""
import numpy as np

import staves
from gown import RUNES, strokes
from paint import flat, mix, rgb
from sdf import F, V, both, egg, fbm, join, limb, noise, smooth
from staves import bark, bony, bound, coal, cracks, embers, feather, finish, grain, knots, line, plumage, strand, stretch, turning, twine, wood, wrapped

ALSO = (staves,)
D = 1.0
GRIP, HANDLE = 1.075, .043                                          # dove si stringe e quanto è grosso lì
LINE = line([(-.02, .010, .014), (.0, .010, .014), (.20, .021, .004), (.47, -.008, -.010), (.74, -.013, .006), (.97, 0, 0), (1.16, 0, 0), (1.31, .015, -.006), (1.43, .010, .003), (1.52, 0, 0)])
R = line([(-.02, .0118), (0, .0118), (.03, .0146), (.40, .0160), (.80, .0170), (1.05, .0176), (1.22, .0180), (1.36, .0192), (1.45, .0222), (1.52, .0250)])
KNOTS = [(.175, 40, .017, .0070), (.345, -120, .015, .0060), (.555, 75, .019, .0080), (.735, -50, .015, .0060), (.880, 160, .014, .0050), (1.305, -35, .019, .0085), (1.390, 135, .017, .0080)]
COAL, HOT = (0, 0, 1.615), (.045, .044, .053)
RUNE = 1.232                                                        # kenaz, la fiaccola, bruciata sopra la presa


def centred(p):
    x, y = LINE(p[:, 2])
    return np.stack([p[:, 0] - x, p[:, 1] - y, p[:, 2]], 1)


def rind(q):
    """1 dov'è rimasta la corteccia: in cima e in basso, staccata a strappi."""
    a, z = turning(q)[0], q[:, 2]
    jag = .075 * (noise(np.stack([np.cos(a) * .02, np.sin(a) * .02, z * .10], 1), .017, 3) - .5)
    return np.maximum(smooth(-.0025, .0025, z - 1.292 - jag), smooth(.0025, -.0025, z - .555 - jag * 1.6) * smooth(-.0025, .0025, z - .088 - jag * .5))


def rune(q):
    a = turning(q)[0]
    return smooth(.0021, .0010, strokes(a * .0180 / .017, (q[:, 2] - RUNE) / .021, RUNES["kenaz"]) * .017)


def shaft(p):
    q = centred(p)
    a, far = turning(q)
    z = q[:, 2]
    swell, _ = knots(a, z, KNOTS)
    b = rind(q)
    r = R(z)[0] + swell + .0024 * b + .0009 * np.sin(a * 2 + z * 11) + .0007 * np.sin(a * 3 - z * 17)
    if D:
        r = r + b * .0026 * (bark(q) - .65) + (1 - b) * .0007 * (grain(q) - .5) - .0013 * rune(q)
    return (far - r) * .92


def grip(p):
    q = centred(p)
    return wrapped(q, .0174, .965, 1.186, .0041, .0235)[0]


def ties(p):
    """Le due legature che fermano il cuoio."""
    q = centred(p)
    return np.minimum(bound(q, .0186, .957, .9745, .0019), bound(q, .0188, 1.1775, 1.195, .0019))


# --- la testa -------------------------------------------------------------------------------------------------------------------------------

def _claws():
    """Cinque radici: escono dal collo, girano attorno alla brace e si chiudono sopra. Punti e grossezza."""
    path = [(1.440, .006, 0), (1.490, .022, 3), (1.530, .045, 9), (1.573, .0605, 17), (1.620, .0620, 28), (1.664, .051, 41), (1.701, .037, 56), (1.732, .030, 73)]
    out = []
    for side, wide, tall, thick, tip in ((8, 1.0, 1.0, .0158, (.016, .020)), (82, 1.06, .955, .0140, (.026, .004)), (150, .97, 1.04, .0150, (.006, .030)),
                                         (222, 1.05, .94, .0134, (.028, -.002)), (296, 1.0, 1.02, .0152, (.012, .024))):
        dots = []
        for z, far, go in path:
            w = np.radians(side + go)
            x, y = (float(k[0]) for k in LINE(np.array([z])))
            dots.append((x + np.sin(w) * far * wide, y - np.cos(w) * far * wide, COAL[2] + (z - COAL[2]) * (tall if z > COAL[2] else 1)))
        for share, more in ((.45, 88), (1.0, 104)):                                                                                # la punta si arriccia in fuori
            w = np.radians(side + more)
            dots.append((np.sin(w) * (.030 + tip[0] * share), -np.cos(w) * (.030 + tip[0] * share), dots[7][2] + tip[1] * share ** .8))
        out.append((dots, thick))
    return out


CLAWS = _claws()


def _tendrils():
    """Radichette che partono dalle radici grosse e si arricciano: indice della radice, da quale punto, verso dove, lunghezza."""
    out = []
    for i, at, way, long in ((0, 3, (.65, -.75, -.10), .040), (1, 5, (.85, .30, .35), .034), (2, 3, (.25, .95, -.05), .042), (4, 4, (-.90, -.35, .15), .038)):
        a, w = np.array(CLAWS[i][0][at]), np.array(way) / np.linalg.norm(way)
        side = np.cross(w, (0, 0, 1.0))
        out.append([a, a + w * long * .45 + (0, 0, -long * .10), a + w * long * .85 + side * long * .22 + (0, 0, long * .10), a + w * long * .92 + side * long * .50 + (0, 0, long * .42)])
    return out


TENDRILS = _tendrils()


def far_from(p):
    return np.linalg.norm(p - V(*COAL), axis=1)


def burnt(p):
    """Quanto la radice è già carbone (0–1), verso la brace."""
    return smooth(.128, .078, far_from(p) + .034 * (fbm(p, .03, 5) - .5))


def claw(p):
    q = p + (np.stack([noise(p, .030, 3), noise(p, .030, 5), noise(p, .030, 8)], 1) - .5) * .012
    d = both(limb(q, (.0095, .003, 1.40), (0, 0, 1.512), .0205, .0235), 1.436 - p[:, 2], .002)
    for dots, thick in CLAWS:
        n = len(dots) - 1
        one = np.full(len(p), 9.0, F)
        for i in range(n):
            one = join(one, limb(q, dots[i], dots[i + 1], thick * (1 - .87 * (i / n) ** 1.1), thick * (1 - .87 * ((i + 1) / n) ** 1.1)), .004)
        d = join(d, one, .009)
    for dots in TENDRILS:
        one = np.full(len(p), 9.0, F)
        for i, (a, b) in enumerate(zip(dots, dots[1:])):
            one = join(one, limb(q, a, b, .0054 - .0014 * i, .0040 - .0013 * i), .002)
        d = join(d, one, .006)
    c = centred(p)
    d = np.maximum(d, np.hypot(c[:, 0], c[:, 1]) - .0240 - .9 * np.maximum(p[:, 2] - 1.465, 0))                         # sotto la legatura, non sopra
    if D:
        char = burnt(p)
        d = d - .0020 * (noise(q * V(1, 1, .45), .0065, 4) - .5) * (1 - .6 * char) + char * .0013 * smooth(.16, .0, cracks(p, .0125))                        # il carbone si spacca a scaglie
    return d * .9


def ember(p):
    return coal(p, COAL, HOT, 3) - D * .0010 * (noise(p, .006, 2) - .5)


# --- quello che pende -------------------------------------------------------------------------------------------------------------------------

def by(z, side, far):
    """Il punto a `far` metri dall'asse, a `side` gradi dal davanti."""
    x, y = (float(k[0]) for k in LINE(np.array([z])))
    return x + np.sin(np.radians(side)) * far, y - np.cos(np.radians(side)) * far, z


BONE, QUILL = by(1.372, -12, .0355), by(1.385, 42, .0370)                   # dove pendono l'ossicino e la penna


def lashing(p):
    """La legatura sotto la testa, i due laccetti e un nodo dove comincia la penna."""
    d = bound(centred(p), .0250, 1.4270, 1.4640, .0026)
    for end, side in ((BONE, -12), (QUILL, 42)):
        d = np.minimum(d, strand([by(1.440, side, .0255), by(1.420, side, .0335), end], .0022, .0052)(p))
    return np.minimum(d, egg(p, QUILL, (.0042, .0042, .0050)))


def bone(p):
    """Una falange di lupo, forata in cima."""
    a, b = np.array(BONE) - (0, 0, .002), np.array(by(1.330, -16, .0365))
    d = limb(p, a, b, .0040, .0036)
    for c, big in ((a, .0062), (b, .0056)):
        d = join(d, join(egg(p, c + (.0030, 0, 0), (big * .75, big * .8, big)), egg(p, c - (.0030, 0, 0), (big * .75, big * .8, big)), .0012), .003)
    return d


PLUME, PLUME_AT = feather(QUILL, by(1.200, 44, .0560), .036, (.60, -1, .10), .012)


# --- colori ---------------------------------------------------------------------------------------------------------------------------------

def ash(p, edge, deep, up):
    q = centred(p)
    a, z, n = turning(q)[0], q[:, 2], len(p)
    b = rind(q)
    near = knots(a, z, KNOTS)[1]
    bare = wood(q, rgb(158, 122, 82), rgb(122, 88, 56), rgb(84, 58, 38))
    ridge = bark(q)
    skin = mix(flat(rgb(74, 60, 47), n), flat(rgb(126, 110, 88), n), ridge) * (.80 + .34 * fbm(q, .05, 9))[:, None]
    skin = mix(skin, mix(flat(rgb(134, 132, 104), n), flat(rgb(104, 108, 70), n), noise(q, .006, 4)), smooth(.56, .68, fbm(q, .042, 21)) * ridge * .75)       # licheni
    c = mix(bare, skin, b)
    c = mix(c, flat(rgb(62, 40, 27), n), near ** 2 * .65)
    c = mix(c, flat(rgb(34, 23, 18), n), rune(q) * .92)
    c = c * (1 - .42 * smooth(.10, .0, z))[:, None]                                                          # il puntale: terra e umido
    c = c * (1 - .30 * smooth(1.40, 1.47, z))[:, None]                                                       # su, il primo nero del fuoco
    return finish(c, edge * (1 - .5 * b), deep, rgb(186, 150, 104), .84 + .10 * b, .55)


def charred(p, edge, deep, up):
    """Radice che finisce in carbone verso la brace."""
    n = len(p)
    char = burnt(p)
    s = p * V(1, 1, .5)
    live = mix(flat(rgb(112, 84, 56), n), flat(rgb(74, 54, 38), n), noise(s, .006, 3)) * (.8 + .35 * fbm(p, .02, 8))[:, None]
    black = mix(flat(rgb(46, 39, 36), n), flat(rgb(82, 73, 67), n), smooth(.0, .5, cracks(p, .0125)) * (.5 + .5 * noise(p, .005, 6)))
    black = mix(black, flat(rgb(150, 140, 130), n), smooth(.56, .72, fbm(p, .016, 14)) * smooth(-.3, .5, up) * .55)                   # cenere sopra
    c, rough, metal, _ = finish(mix(live, black, char), edge * (.7 - .3 * char), deep * .9, rgb(158, 130, 98), .92, .45)
    return c, rough, metal, 0


def grip_paint(p, edge, deep, up):
    q = centred(p)
    turn = wrapped(q, .0174, .965, 1.186, .0041, .0235)[1]
    c = staves.leather(q, turn, rgb(104, 66, 40), rgb(74, 46, 30), rgb(150, 104, 66))
    return finish(c, edge * .7, deep, rgb(158, 110, 70), .62, .5)


def coal_paint(p, edge, deep, up):
    c, glow = embers(p, HOT[0])
    return c, np.full(len(p), .85, F), np.zeros(len(p), F), glow


def lights(name, q, n):
    """La luce della brace sul legno che la stringe: niente lampade vere, sta nella texture che arde."""
    if name not in ("claw", "neck", "lashing"):
        return np.zeros(len(q), F)
    way = V(*COAL) - q
    far = np.linalg.norm(way, axis=1)
    face = np.clip((n * way).sum(1) / far, 0, 1)
    crack = smooth(.16, .02, cracks(q, .0125)) * smooth(.076, .056, far) * smooth(-.15, .45, face)
    return np.clip(.40 * face * smooth(.105, .045, far) + .50 * crack, 0, 1).astype(F)


PARTS = {
    "foot": ([(stretch(shaft, .014, .335), "ash")], (-.030, -.040, -.006), (.060, .055, .356), .0040, 78, "staff"),
    "shin": ([(stretch(shaft, .335, .655), "ash")], (-.050, -.050, .314), (.050, .045, .676), .0040, 78, "staff"),
    "thigh": ([(stretch(shaft, .655, .962), "ash")], (-.050, -.040, .634), (.040, .045, .983), .0040, 70, "staff"),
    "grip": ([(grip, "grip")], (-.028, -.028, .955), (.028, .028, 1.196), .0032, 92, "staff"),
    "ties": ([(ties, "tie")], (-.030, -.030, .950), (.030, .030, 1.202), .0024, 64, "staff"),
    "neck": ([(stretch(shaft, 1.190, 1.446), "ash")], (-.040, -.045, 1.169), (.055, .040, 1.467), .0036, 104, "staff"),
    "claw": ([(claw, "claw")], (-.135, -.135, 1.430), (.135, .135, 1.810), .0030, 640, "staff"),
    "coal": ([(ember, "coal")], (-.056, -.056, 1.552), (.056, .056, 1.678), .0040, 92, "staff"),
    "lashing": ([(lashing, "cord")], (-.034, -.042, 1.374), (.045, .034, 1.468), .0015, 140, "staff"),
    "bone": ([(bone, "bony")], (-.016, -.048, 1.318), (.016, -.024, 1.382), .0012, 48, "staff"),
    "plume": ([(PLUME, "plume")], (.000, -.070, 1.185), (.080, -.008, 1.394), .0011, 60, "staff"),
}
PAINT = {"ash": ash, "claw": charred, "grip": grip_paint, "coal": coal_paint, "cord": twine(), "tie": twine(rgb(120, 92, 60), rgb(80, 58, 40)), "bony": bony,
         "plume": plumage(PLUME_AT, rgb(64, 45, 33), rgb(158, 126, 88))}
UNSEEN = {k: (lambda m, n, low=low, high=high: (np.abs(n[:, 2]) > .8) & ((m[:, 2] < low) | (m[:, 2] > high)))                    # i tagli fra un pezzo e l'altro
          for k, low, high in (("foot", -9, .345), ("shin", .325, .665), ("thigh", .645, .972), ("neck", 1.180, 1.456), ("claw", 1.439, 9), ("grip", .968, 1.183))}
WHOLE = {**dict.fromkeys(("foot", "shin", "thigh", "neck"), shaft), "grip": lambda p: turning(centred(p))[1] - .021}
ATLASES = {"staff": 1.0}
DENSITY = {"foot": .80, "shin": .80, "thigh": .85, "coal": 1.7, "claw": .95, "plume": 1.25, "bone": 1.1}
SHEETS = ("plume",)
MIRRORED, FINE, THIN = (), tuple(PARTS), ("claw", "lashing", "bone", "plume", "ties")
NEAR = {"foot": ["foot", "shin"], "shin": ["foot", "shin", "thigh"], "thigh": ["shin", "thigh", "grip"], "grip": ["thigh", "grip", "ties", "neck"], "ties": ["grip", "ties"],
        "neck": ["neck", "grip", "claw", "lashing"], "claw": ["claw", "coal", "neck"], "coal": ["claw"], "lashing": ["neck", "lashing", "claw"], "bone": ["bone", "neck"],
        "plume": ["plume", "neck"]}
