"""Bastoni del mago: gli attrezzi in comune (asta, legno, cuoio, corda, brace, penne) di `staff_base.py` e `staff_seer.py`.
`python tools/sculpt/build.py staff_base|staff_seer <cartella> 512` (~40 s), poi `tools/blender/make_staff.py`.
Metri veri, dritto lungo Z col puntale a 0; −Y è davanti (il lato che si vede quando lo si porta)."""
import numpy as np
from scipy.interpolate import PchipInterpolator

from paint import flat, mix, rgb
from sdf import F, V, cells, fbm, join, limb, noise, smooth

D = 1.0                                                             # 0 = forma grossa (mesh), 1 = anche il rilievo fine (texture): lo cambia build.py


def line(points):
    """Una curva morbida per punti (z, valore, valore…): ritorna la funzione che dà i valori a ogni quota."""
    a = np.array(sorted(points), float)
    curve = PchipInterpolator(a[:, 0], a[:, 1:], extrapolate=False)
    fine = np.linspace(a[0, 0], a[-1, 0], 500)
    val = curve(fine)
    return lambda z: [np.interp(z, fine, val[:, i]).astype(F) for i in range(val.shape[1])]


def turning(q):
    """Angolo attorno all'asta (0 davanti) e raggio."""
    return np.arctan2(q[:, 0], -q[:, 1]), np.hypot(q[:, 0], q[:, 1])


def span(z, low, high):
    """Distanza fuori dal tratto di asta fra `low` e `high`."""
    return np.maximum(low - z, z - high)


def knots(a, z, spots):
    """Nodi del legno: `spots` = [(quota, gradi, grandezza, sporgenza)]. Quanto sporge il raggio e quanto si è vicini al nodo (0–1)."""
    out, near = np.zeros(len(z), F), np.zeros(len(z), F)
    for at, side, big, high in spots:
        turn = np.angle(np.exp(1j * (a - np.radians(side))))
        k = np.exp(-(((z - at) / big) ** 2 + (turn * .019 / big) ** 2))
        out, near = out + high * k, np.maximum(near, k)
    return out, near


def grain(q):
    """Le vene del legno, lunghe: 0–1."""
    s = q * V(1, 1, .06)
    return .6 * noise(s, .0042, 3) + .4 * noise(s, .011, 8)


def bark(q):
    """Corteccia del frassino: solchi lunghi che si intrecciano a rombi. 0 in fondo al solco, 1 sulla costa."""
    s = q * V(1, 1, .16) + (.0045 * (noise(q, .016, 5) - .5))[:, None]
    f1, f2 = cells(s, .0078, 2)
    return smooth(.0, .42, f2 - f1) * (.70 + .30 * noise(q * V(1, 1, .3), .0035, 6))


def stretch(shape, low, high, tail=.014):
    """Un pezzo d'asta. Ogni capo entra per `tail` in quello vicino e lì si assottiglia: così il taglio non si vede (senza, un anello chiaro a ogni giunta)."""
    return lambda p: np.maximum(shape(p) + .004 * smooth(.0, .007, span(p[:, 2], low - tail + .007, high + tail - .007)), span(p[:, 2], low - tail, high + tail))


def stick(radius, cuts, sides=12):
    """Un'asta dritta e liscia fatta a mano, un pezzo fra una quota e l'altra di `cuts`: i pezzi hanno in comune i punti del bordo, quindi la giunta non si vede
    (con `stretch`, da vicino, restavano i triangolini dove un pezzo entra nell'altro). Per `MADE` di build.py."""
    a = np.linspace(0, 2 * np.pi, sides, endpoint=False)
    out = []
    for low, high in zip(cuts, cuts[1:]):
        v = np.concatenate([np.stack([np.sin(a) * r, -np.cos(a) * r, a * 0 + z], 1) for z, r in ((low, radius(low)), (high, radius(high)))]).astype(F)
        i = np.arange(sides)
        j = (i + 1) % sides
        out.append((v, np.concatenate([np.stack([i, j, j + sides], 1), np.stack([i, j + sides, i + sides], 1)]).astype(np.int32)))
    return out


def wrapped(q, r, low, high, thick, pitch, hand=1):
    """Una striscia di cuoio girata a elica: distanza, e dove si è nella spira (0–1)."""
    a, far = turning(q)
    turn = (q[:, 2] / pitch - hand * a / (2 * np.pi)) % 1.0
    lap = thick * (.72 + .28 * smooth(1.0, .80, turn)) - D * .0011 * np.exp(-((turn - .985) / .035) ** 2) - D * .0011 * np.exp(-((turn + .015) / .035) ** 2)
    return np.maximum(far - r - lap, span(q[:, 2], low, high)), turn


def bound(q, r, low, high, thick):
    """Una corda girata stretta, a spire una sull'altra."""
    a, far = turning(q)
    turn = (q[:, 2] / (thick * 2) - a / (2 * np.pi)) % 1.0 - .5
    coil = np.sqrt(np.maximum(thick ** 2 - (turn * thick * 2) ** 2, 0)) if D else thick * .82
    return np.maximum(far - r - coil, span(q[:, 2], low, high)) * .8


def strand(points, thick, twist=0.0):
    """Un cordoncino lungo i punti; con `twist` (metri) i capi ritorti si vedono."""
    def f(p):
        d = np.full(len(p), 9.0, F)
        for a, b in zip(points, points[1:]):
            d = join(d, limb(p, a, b, thick, thick), .0015)
        return d - (D * thick * .18 * np.sin((p[:, 2] + (p[:, 0] - p[:, 1]) * .7) / twist * 2 * np.pi) if twist else 0)
    return f


def feather(root, tip, wide, out, curl=.0):
    """Penna appesa: lamina da `root` a `tip`, larga `wide`, che guarda verso `out`; `curl` = quanto si incurva (metri). La terza cosa che dà
    (`where`) sono le misure della penna in ogni punto, per dipingerla."""
    root, tip = np.array(root, float), np.array(tip, float)
    way = tip - root
    long = np.linalg.norm(way)
    way /= long
    out = np.array(out, float) - way * np.dot(out, way)
    out /= np.linalg.norm(out)
    side = np.cross(way, out)

    def where(p):
        q = p - root.astype(F)
        s, u = q @ way.astype(F) / long, q @ side.astype(F)
        return s, u - curl * .35 * np.sin(np.clip(s, 0, 1) * np.pi), q @ out.astype(F) - curl * np.clip(s, 0, 1) ** 2

    def f(p):
        s, u, h = where(p)
        t = np.clip(s, 0, 1)
        half = wide / 2 * np.clip(smooth(.10, .26, t) * (1 - .30 * t) * np.sqrt(np.clip((1.02 - t) / .22, 0, 1)), .07, 1)
        vane = np.maximum(np.abs(u) - half, np.abs(h + u * u * 6.0) - .0012 - .0010 * smooth(.6, 0, np.abs(u) / half))
        return np.maximum(vane, np.maximum(-s, s - 1) * long) * .75
    return f, where


def coal(p, c, r, seed=1):
    """Un pezzo di brace: facce spaccate, non una palla."""
    q = (p - V(*c)) / V(*r)
    far = np.linalg.norm(q, axis=1)
    chip = np.full(len(p), -9.0, F)
    rng = np.random.default_rng(seed)
    for w in rng.normal(size=(11, 3)):
        w /= np.linalg.norm(w)
        chip = np.maximum(chip, q @ w.astype(F) - rng.uniform(.74, .90))
    return np.maximum(far - 1, chip) * min(r)


# --- colori ---------------------------------------------------------------------------------------------------------------------------------

def wood(q, a, b, dark):
    """Legno spoglio, lisciato dalle mani."""
    n, g = len(q), grain(q)
    c = mix(flat(a, n), flat(b, n), smooth(.30, .72, g))
    c = mix(c, flat(dark, n), smooth(.60, .80, noise(q * V(1, 1, .05), .0065, 12)) * .55)
    return c * (.88 + .24 * fbm(q * V(1, 1, .3), .07, 4))[:, None]


def finish(c, edge, deep, light, rough, worn=.6, metal=0.0, glow=0.0):
    n = len(c)
    c = mix(c, c * .30, np.clip(deep * 1.05, 0, .85))
    return mix(c, flat(light, n), np.clip(edge * 1.1 - .12, 0, worn)), np.broadcast_to(np.asarray(rough, F), (n,)).copy(), np.full(n, metal, F), glow


def leather(q, turn, a, b, light):
    """Cuoio dell'impugnatura: lucido dove si stringe, scuro nella giunta fra le spire."""
    n = len(q)
    c = mix(flat(a, n), flat(b, n), smooth(.3, .75, fbm(q, .035, 3))) * (.84 + .30 * noise(q, .0035, 9))[:, None]
    return c * (.52 + .48 * smooth(0, .10, turn) * smooth(1.0, .93, turn))[:, None]


def cracks(p, size, seed=4):
    """Le crepe di un carbone: distanza da quella più vicina, in frazioni di `size`. Storte, se no sembrano una rete."""
    q = p + (np.stack([noise(p, size * .42, 3), noise(p, size * .42, 5), noise(p, size * .42, 8)], 1) - .5) * size * .85
    f1, f2 = cells(q, size, seed)
    return f2 - f1


def embers(p, r):
    """La brace: crosta scura con un velo di cenere, e nelle crepe il fuoco, più vivo da una parte. Colore e quanto arde (0–1)."""
    n = len(p)
    heat = smooth(.36, .66, fbm(p, r * 1.2, 11))
    wide, fine = cracks(p, r * .60), cracks(p, r * .30, 9)
    glow = np.maximum(smooth(.07 + .08 * heat, .0, wide) * (.60 + .40 * heat), smooth(.03 + .10 * heat, .0, fine) * (.20 + .40 * heat))
    glow = np.clip(glow * (.62 + .62 * noise(p, r * .20, 13)) + .09 * heat, 0, 1)                                               # non uguale dappertutto: dove la crepa è larga faceva una macchia
    c = mix(flat(rgb(38, 31, 29), n), flat(rgb(84, 74, 68), n), smooth(.3, .8, noise(p, r * .16, 3)))
    c = mix(c, flat(rgb(150, 140, 130), n), smooth(.52, .72, fbm(p, r * .55, 21)) * .55)                                      # la cenere
    return mix(c, flat(rgb(206, 92, 30), n), glow), glow


def plumage(where, dark, pale, bars=5.0):
    """Barbe della penna: chiare, a fasce scure come quelle dei rapaci, col calamo chiaro."""
    def paint(p, edge, deep, up):
        n = len(p)
        s, u, _ = where(p)
        barb = .5 + .5 * np.sin((s * 95 - np.abs(u) * 900) * 2.2)
        rough = noise(np.stack([s, u * 9, s * 0], 1), .05, 2)
        band = smooth(.42, .60, .5 + .5 * np.sin((s - np.abs(u) * 4) * bars * 2 * np.pi) + .35 * (rough - .5)) * smooth(.10, .20, s)
        c = mix(flat(pale, n), flat(dark, n), np.maximum(band * .85, smooth(.86, .95, s))) * (.80 + .26 * barb)[:, None] * (.85 + .25 * rough)[:, None]
        c = mix(c, flat(rgb(196, 178, 142), n), smooth(.0013, .0006, np.abs(u)) * smooth(1.0, .8, s))
        return finish(c, edge * .3, deep * .5, pale, .80)
    return paint


def bony(p, edge, deep, up):
    n = len(p)
    c = mix(flat(rgb(168, 148, 112), n), flat(rgb(128, 104, 74), n), fbm(p, .012, 6))
    c = mix(c, flat(rgb(86, 66, 48), n), smooth(.55, .75, fbm(p, .006, 9)) * .6)
    return finish(c, edge * .6, deep, rgb(196, 178, 142), .68)


def twine(a=rgb(128, 104, 72), b=rgb(88, 68, 48)):
    def paint(p, edge, deep, up):
        n = len(p)
        c = mix(flat(a, n), flat(b, n), noise(p, .004, 3)) * (.82 + .3 * noise(p, .0016, 7))[:, None]
        return finish(c, edge * .7, deep * 1.2, rgb(172, 148, 108), .92)
    return paint


def forged(p, edge, deep, up):
    """Ferro battuto e annerito, caldo di tinta (quello blu riflette il cielo): spigoli lucidi, un filo di ruggine negli incavi."""
    n = len(p)
    c = mix(flat(rgb(84, 74, 66), n), flat(rgb(52, 45, 41), n), fbm(p, .014, 2)) * (.84 + .3 * noise(p, .003, 5))[:, None]
    c = mix(c, flat(rgb(96, 56, 32), n), smooth(.52, .74, fbm(p, .020, 7) + deep * .2) * .55)
    c, rough, _, _ = finish(c, edge * 1.1, deep, rgb(150, 136, 120), .56, .75)
    return c, rough, np.full(n, .30, F), 0


def brass(p, edge, deep, up):
    """Bronzo tenuto in mano: scuro negli incavi, vivo sugli spigoli, un velo di verderame."""
    n = len(p)
    c = mix(flat(rgb(142, 104, 50), n), flat(rgb(104, 74, 38), n), fbm(p, .012, 2))
    c = mix(c, flat(rgb(88, 112, 88), n), smooth(.56, .76, fbm(p, .013, 7) + deep * .3) * .55)
    c, rough, _, _ = finish(c, edge * 1.2, deep * 1.1, rgb(214, 176, 104), .42, .8)
    return c, rough, np.full(n, .50, F), 0
