"""Il guscio delle stanze: muri a secco su un piede di massi, cime di roccia che si perdono nel buio, pavimenti di lastre
irregolari, bordi verso la camera, pilastri, scale."""
from .core import *

EDGE = 0.045      # quanto le lastre sporgono (o rientrano) oltre il quadrato di 2 m: vedi `warp`


# --- muri ---------------------------------------------------------------------------------------------------------------

def stone(p, x, z, w, h, y, tint, light, earth=0.0, corners=8):
    """Una pietra del muro: faccia bombata, bordo smussato che entra nel giunto."""
    a, b = w / 2 - 0.005, h / 2 - 0.005
    if corners == 8:
        k = min(a, b) * rng.uniform(0.25, 0.5)
        ring = [(-a + k, -b), (a - k * rng.uniform(0.4, 1.2), -b), (a, -b + k), (a, b - k * rng.uniform(0.4, 1.2)), (a - k, b),
                (-a + k * rng.uniform(0.4, 1.2), b), (-a, b - k), (-a, -b + k * rng.uniform(0.4, 1.2))]
    else:
        ring = [(-a, -b), (a, -b), (a, b), (-a, b)]
    ring = [(u + rng.uniform(-0.012, 0.012), v + rng.uniform(-0.012, 0.012)) for u, v in ring]
    n = len(ring)
    bevel = min(rng.uniform(0.022, 0.045), a * 0.3, b * 0.35)
    tilt, lean = rng.uniform(-0.05, 0.05), rng.uniform(-0.05, 0.05)
    tmp = bmesh.new()
    low = [tmp.verts.new((x + u, y + 0.07, z + v)) for u, v in ring]
    top = [tmp.verts.new((x + u * (1 - bevel / a), y + u * tilt + v * lean + rng.uniform(-0.006, 0.006), z + v * (1 - bevel / b))) for u, v in ring]
    mid = tmp.verts.new((x + rng.uniform(-0.2, 0.2) * a, y - 0.022, z + rng.uniform(-0.2, 0.2) * b))
    for i in range(n):
        j = (i + 1) % n
        tmp.faces.new([low[i], low[j], top[j], top[i]])
        tmp.faces.new([top[i], top[j], mid])
    edge = y + 0.06
    p._add(tmp, lambda c, nn: (light * (0.42 if c.y > edge - 0.005 else 1.0) * (0.86 if c.z < z else 1.0), tint, earth))
    tmp.free()


def lean_out(z):
    """Le file in cima sporgono una sull'altra: la stanza si stringe verso il soffitto."""
    return 0.14 * min(max((z - 1.95) / 0.65, 0.0), 1.0) ** 1.3


def masonry(p, x0, x1, z0=0.0, z1=WALL_H, y=0.0, base=True, rows=(0.24, 0.34, 0.42, 0.52), lengths=(0.42, 1.15), holes=()):
    """Muro a secco fra x0–x1 e z0–z1. `holes` = rettangoli (x0, x1, z0, z1) dove non mettere pietre."""
    z = z0
    if base:
        x = x0
        while x < x1 - 0.02:                         # piede di massi
            w = rng.uniform(0.62, 1.05)
            if x1 - x - w < 0.5:
                w = x1 - x
            h = rng.uniform(0.5, 0.66)
            p.rock((x + w / 2, y + 0.16, h / 2 - 0.04), (w + 0.03, rng.uniform(0.44, 0.54), h + 0.1), cuts=2, rough=0.07, square=0.72, keep=FACE,
                   light=0.95, earth=rng.choice((0, 0, 0.3)))
            x += w
        z = z0 + 0.5
    while z < z1 - 0.04:
        h = min(rng.choice(rows), z1 - z)
        if z1 - z - h < 0.14:
            h = z1 - z
        x = x0
        while x < x1 - 0.02:
            w = rng.uniform(*lengths)
            if x1 - x - w < 0.26:
                w = x1 - x
            cx, cz = x + w / 2, z + h / 2
            if not any(a - 0.02 < cx < b + 0.02 and c - 0.02 < cz < d + 0.02 for a, b, c, d in holes):
                stone(p, cx, cz, w, h, y - lean_out(cz) + rng.uniform(-0.06, 0.035), rng.random(), 1.0,
                      earth=rng.choice((0, 0, 0, 0.3, 0.5)) if cz > 1.8 else rng.choice((0, 0, 0, 0, 0.25)), corners=8 if w > 0.42 and h > 0.27 else 4)
            x += w
        z += h
    # il buio dei giunti
    if not holes:
        rows = [(z0, 0.075), (min(1.95, z1 - 0.1), 0.075), (z1, 0.09 - lean_out(z1))]
        p.grid([[Vector((x0, y + d, z)), Vector((x1, y + d, z))] for z, d in rows], plain(0.3, 0.3, 0.5))


def foot(p, x0, x1, y=0.0, n=6):
    """Terra e schegge ai piedi del muro: il pavimento non finisce con un taglio."""
    near, far = [], []
    for i in range(n + 1):
        x = x0 + (x1 - x0) * i / n
        d = 0.23 + (0.09 * math.sin(i * 2.3 + x0 * 5) + rng.uniform(-0.04, 0.07) if 0 < i < n else 0.0)
        far.append(Vector((x, y - d, -0.03)))
        near.append(Vector((x, y + 0.05, 0.13)))
    half = [a.lerp(b, 0.5) + UP * 0.012 for a, b in zip(far, near)]
    p.grid([far, half, near], lambda c, nn: (0.3 + 0.7 * min(max((y - c.y) / 0.3, 0), 1), 0.4, 0.5))


def crest(p, x0, x1, z=WALL_H, back=1.7, y=0.0, stones=True, cols=5):
    """Cima del muro: pietre sbrecciate sul filo e roccia viva che sale, si spezza e sparisce nel nero."""
    lift = [0.0, 0.10, 0.26, 0.30, 0.16, -0.1]
    far = [0.0, 0.14, 0.42, 0.8, 1.25, back]
    rows = []
    for j, (dz, d) in enumerate(zip(lift, far)):
        row = []
        for i in range(cols + 1):
            x = x0 + (x1 - x0) * i / cols
            inner = 0 < i < cols
            bump = 0.13 * math.sin(j * 2.1) if not inner else rng.uniform(-0.13, 0.17)      # ai lati sempre uguale: i muri si saldano
            row.append(Vector((x + (rng.uniform(-0.08, 0.08) if inner else 0), y - lean_out(z) * 0.8 + d + (rng.uniform(-0.05, 0.05) if inner and j else 0), z - 0.02 + dz + (bump if j else 0))))
        rows.append(row)
    p.grid(rows, lambda c, nn: (0.95 * max(0.0, 1 - max(0.0, c.y - y - 0.05) / (back * 0.72)) ** 1.1, 0.35, 0.36 + 0.3 * lump(c, 9.0, 1.6)), cut=0.0)      # davanti al PG sparisce: abbassata sarebbe un tappo nero largo quasi due metri
    if stones:
        x = x0
        while x < x1 - 0.05:
            w = rng.uniform(0.32, 0.72)
            if x1 - x - w < 0.3:
                w = x1 - x
            if rng.random() < 0.8:
                h = rng.uniform(0.16, 0.34)
                p.rock((x + w / 2, y - lean_out(z) + 0.2, z + h * 0.32), (w * 0.98, rng.uniform(0.36, 0.5), h), cuts=1, rough=0.1, square=0.75, rot=rng.uniform(-0.08, 0.08),
                       keep=SEEN, light=0.95)
            x += w


def walls():
    for k in range(3):
        p = Piece(f"wall_{k}")
        masonry(p, -1, 1)
        foot(p, -1, 1)
        crest(p, -1, 1)
        p.done()
    p = Piece("wall_half")
    masonry(p, -0.5, 0.5)
    foot(p, -0.5, 0.5, n=3)
    crest(p, -0.5, 0.5, cols=3)
    p.done()

    # massi veri fino a mezza altezza: la roccia della collina che affiora
    p = Piece("wall_boulder")
    for x, z, w, h in ((-0.58, 0.52, 0.94, 1.16), (0.4, 0.4, 1.24, 0.9), (0.62, 1.08, 0.8, 0.7), (-0.05, 1.22, 0.74, 0.76), (-0.72, 1.42, 0.62, 0.7)):
        p.rock((x, 0.2, z), (w, rng.uniform(0.56, 0.7), h), cuts=2, rough=0.09, square=0.6, keep=SEEN, earth=rng.choice((0, 0.3)))
    masonry(p, -1, 1, 1.66, WALL_H, base=False)
    p.grid([[Vector((-1, 0.14, 0)), Vector((1, 0.14, 0))], [Vector((-1, 0.14, 1.8)), Vector((1, 0.14, 1.8))]], plain(0.08, 0.3, 0.4))
    foot(p, -1, 1)
    crest(p, -1, 1)
    p.done()

    # contrafforte: due speroni di lastre che salgono fino in cima
    p = Piece("wall_buttress")
    masonry(p, -1, 1)
    for side in (-1, 1):
        z = 0.0
        while z < 2.5:
            h = rng.uniform(0.24, 0.42)
            d = 0.42 - 0.22 * min(z / 2.0, 1.0) + lean_out(z)
            p.block((side * 0.76, -d / 2 + 0.05, z + h / 2), (0.44 + rng.uniform(-0.03, 0.03), d + 0.1, h - 0.012), bevel=0.04, jitter=0.02, keep=SEEN, tint=rng.random())
            z += h
    p.rock((0, -0.04, 2.5), (2.04, 0.5, 0.32), cuts=2, rough=0.04, square=0.9, keep=SEEN, tint=0.8)
    foot(p, -1, 1)
    crest(p, -1, 1)
    p.done()

    # crollo: il muro ha ceduto e la terra è scesa nella stanza
    p = Piece("wall_fallen")
    masonry(p, -1, 1, 0, 1.24, rows=(0.28, 0.36))
    for x, y, z, s in ((-0.7, 0.1, 1.4, 0.55), (0.72, 0.14, 1.5, 0.7), (0.2, 0.3, 1.32, 0.42), (-0.2, 0.36, 1.6, 0.5), (0.85, 0.3, 2.0, 0.5), (-0.85, 0.3, 1.95, 0.6)):
        p.rock((x, y, z), (s * 1.2, s * 0.8, s * 0.8), cuts=1, rough=0.12, rot=rng.uniform(-0.4, 0.4), keep=SEEN)
    rows = []
    for j, (y, z) in enumerate(((-0.02, 1.16), (0.12, 1.5), (0.4, 2.05), (0.6, 2.62), (1.0, 2.75), (1.7, 2.5))):
        rows.append([Vector((-1 + 2 * i / 6, y + (rng.uniform(-0.1, 0.1) if 0 < i < 6 else 0), z + (rng.uniform(-0.1, 0.12) if 0 < i < 6 else 0))) for i in range(7)])
    p.grid(rows, lambda c, n: (0.95 * max(0.0, 1 - max(0.0, c.y - 0.3) / 1.3), 0.4, 0.5))
    for i in range(12):
        s = rng.uniform(0.14, 0.42)
        d = rng.uniform(0.05, 0.62)
        p.rock((rng.uniform(-0.75, 0.75), -d, s * 0.25), (s * 1.2, s, s * 0.8), cuts=1 if s > 0.28 else 0, rough=0.16, rot=rng.uniform(0, 3), keep=SEEN)
    foot(p, -1, 1)
    p.done()

    # spigolo che riempie il buco fra due cime ad angolo: origine nell'angolo della stanza, si stende verso −x e +y
    p = Piece("wall_corner", ground=False)
    rows = []
    for j in range(5):
        y = 1.7 * j / 4
        rows.append([Vector((-1.7 * (1 - i / 4), y, WALL_H + 0.24 * math.sin(min(1.0, (i / 4 + 0.0)) * 1.2) * 0 + 0.12 + 0.2 * math.sin(j * 1.1) * math.sin((4 - i) * 1.1)
                             + rng.uniform(-0.05, 0.1))) for i in range(5)])
    p.grid(rows, lambda c, n: (0.95 * max(0.0, 1 - math.hypot(c.x, c.y) / 1.25), 0.4, 0.4), cut=0.0)
    p.rock((-0.12, 0.12, WALL_H - 0.02), (0.6, 0.6, 0.5), cuts=1, rough=0.1, keep=SEEN, cut=0.0)
    p.rock((-0.5, 0.42, WALL_H + 0.1), (0.5, 0.42, 0.36), cuts=1, rough=0.12, rot=0.5, keep=SEEN, cut=0.0)
    p.done()

    # fregio e lastra scolpita: una faccia liscia per le incisioni (barrow_sign.gdshader)
    p = Piece("frieze", ground=False)
    p.block((0, 0.04, 1.5), (1.92, 0.24, 0.66), front=FRONT, keep=SEEN, tint=0.9, bevel=0.04, jitter=0.012)
    p.done()
    p = Piece("slab", ground=False)
    p.block((0, 0.02, 1.35), (1.3, 0.3, 1.3), front=FRONT, keep=SEEN, tint=0.95, bevel=0.07, jitter=0.03)
    p.done()

    # nicchia: due montanti, architrave, fondo buio; dentro ci sta un corpo in piedi
    p = Piece("niche")
    masonry(p, -1, 1, holes=((-0.72, 0.72, 0, 2.34),), base=False)
    for side in (-1, 1):
        p.rock((side * 0.86, 0.12, 0.24), (0.36, 0.5, 0.6), cuts=1, rough=0.06, square=0.8, keep=SEEN)
        p.block((side * 0.61, 0.08, 1.04), (0.2, 0.4, 2.08), front=FRONT, keep=SEEN, tint=0.75, jitter=0.02, bevel=0.035)
        p.grid([[Vector((side * 0.99, 0.075, 0)), Vector((side * 0.7, 0.075, 0))][::side * -1], [Vector((side * 0.99, 0.0, WALL_H)), Vector((side * 0.7, 0.0, WALL_H))][::side * -1]],
               plain(0.1, 0.3))
    p.rock((0, 0.06, 2.2), (1.56, 0.5, 0.32), cuts=2, rough=0.03, square=0.92, keep=SEEN + (-UP,), tint=0.8)
    p.block((0, 0.35, 0.05), (1.04, 0.95, 0.1), keep=SEEN, tint=0.5, bevel=0.02, light=0.8)
    for a, b, h, light in (((-0.52, 0.12, 0), (-0.52, 0.86, 0), 2.1, 0.5), ((0.52, 0.86, 0), (0.52, 0.12, 0), 2.1, 0.5), ((-0.52, 0.86, 0), (0.52, 0.86, 0), 2.1, 0.3)):
        rows = [[Vector(a).lerp(Vector(b), i / 2) + UP * (h * j / 3) for i in range(3)] for j in range(4)]
        p.grid(rows, lambda c, n, l=light: (l * (0.35 + 0.65 * max(0.0, 1 - c.y / 0.9)) * (0.6 + 0.4 * min(1, c.z)), 0.3, 0.0))
    crest(p, -1, 1)
    p.done()

    # loculi: due ripiani con corpi avvolti, per i muri dove non si sveglia nessuno
    p = Piece("shelves")
    masonry(p, -1, 1, holes=((-0.86, 0.86, 0.42, 2.12),), base=False)
    p.grid([[Vector((-1, 0.075, 0)), Vector((1, 0.075, 0))], [Vector((-1, 0.075, 0.44)), Vector((1, 0.075, 0.44))]], plain(0.1, 0.3))
    p.grid([[Vector((-1, 0.075, 2.12)), Vector((1, 0.075, 2.12))], [Vector((-1, -0.03, WALL_H)), Vector((1, -0.03, WALL_H))]], plain(0.1, 0.3))
    for side in (-1, 1):
        p.rock((side * 0.94, 0.14, 1.2), (0.2, 0.42, 2.0), cuts=2, rough=0.04, square=0.9, keep=SEEN)
    for z in (0.46, 1.3):
        p.rock((0, 0.16, z), (1.84, 0.56, 0.16), cuts=2, rough=0.03, square=0.95, keep=SEEN, tint=0.7)
        p.grid([[Vector((-0.88 + 1.76 * i / 2, 0.62, z + 0.05 + 0.8 * j)) for i in range(3)] for j in range(2)], plain(0.12, 0.3))
        for side, d in ((-0.86, 1), (0.86, -1)):
            p.grid([[Vector((side, 0.62 * (i if d > 0 else 1 - i), z + 0.05 + 0.8 * j)) for i in (0, 1)] for j in range(2)], lambda c, n: (0.4 - 0.4 * c.y, 0.3, 0.0))
        rings = []                       # fagotto di lino: un corpo avvolto
        for i in range(8):
            t = i / 7
            r = 0.17 * (0.5 + 0.65 * math.sin(math.pi * min(t * 1.15, 1.0))) * (1.0 if t < 0.8 else 0.85)
            rings.append([Vector((-0.74 + 1.48 * t, 0.3 - math.cos(a) * r, z + 0.07 + r * 0.7 + math.sin(a) * r * 0.75)) for a in [k / 7 * TAU for k in range(7)]])
        p.loft(rings, lambda c, n: (0.4 + 0.6 * max(0.0, n.z * 0.7 - n.y * 0.5), 0.95, 0.3))
    crest(p, -1, 1)
    p.done()

    # muro crepato della stanza nascosta: pietre scure e larghe, coi vuoti neri
    p = Piece("wall_cracked")
    for x, z, w, h in ((-0.62, 0.25, 0.62, 0.46), (0.05, 0.2, 0.62, 0.36), (0.66, 0.28, 0.5, 0.52), (-0.7, 0.7, 0.44, 0.36),
                       (-0.14, 0.62, 0.56, 0.4), (0.5, 0.78, 0.6, 0.38), (-0.55, 1.15, 0.6, 0.42), (0.14, 1.08, 0.58, 0.36),
                       (0.72, 1.2, 0.42, 0.36), (-0.2, 1.52, 0.66, 0.34), (0.5, 1.58, 0.6, 0.36), (-0.74, 1.58, 0.36, 0.36),
                       (-0.5, 1.95, 0.62, 0.34), (0.2, 1.92, 0.62, 0.34), (0.75, 1.98, 0.36, 0.38)):
        p.block((x, 0.12 + rng.uniform(-0.1, 0.05), z), (w, 0.36, h), front=FRONT, tint=0.9, jitter=0.05, bevel=0.05,
                tilt=rng.uniform(-0.12, 0.12), rot=rng.uniform(-0.1, 0.1), light=1.0)
    p.grid([[Vector((-1 + i, 0.42, 1.1 * j)) for i in range(3)] for j in range(3)], plain(0.0, 0.0))
    p.done()


# --- bordi verso la camera ------------------------------------------------------------------------------------------------

def apron(p, x0, x1, y0, y1, height, cols=6):
    """Roccia bassa e rotta che dal bordo della stanza scende nel buio."""
    rows = []
    for j in range(5):
        t = j / 4
        row = []
        for i in range(cols + 1):
            inner = 0 < i < cols
            row.append(Vector((x0 + (x1 - x0) * i / cols + (rng.uniform(-0.09, 0.09) if inner else 0), y0 + (y1 - y0) * t + (rng.uniform(-0.08, 0.08) if inner and j else 0),
                               height * (1 - t ** 1.5) - 0.12 * t + (rng.uniform(-0.07, 0.05) if inner and j else -0.03 * math.sin(j * 2.0)))))
        rows.append(row)
    p.grid(rows, lambda c, n: (0.9 * max(0.0, 1 - (c.y - y0) / (y1 - y0) * 1.08), 0.4, 0.4 + 0.35 * lump(c, 2.0, 1.8)))


def edges():
    # bordo basso verso la camera: il muro intero nasconderebbe il PG e non si vedrebbe mai
    p = Piece("ledge", 0.5)
    x = -1.0
    while x < 0.98:
        w = rng.uniform(0.42, 0.86)
        if 1.0 - x - w < 0.34:
            w = 1.0 - x
        h = rng.uniform(0.2, 0.34)
        p.rock((x + w / 2, 0.17 + rng.uniform(-0.05, 0.05), h / 2 - 0.02), (w + 0.01, rng.uniform(0.34, 0.5), h + 0.05), cuts=1, rough=0.09, square=0.75,
               keep=(UP, FRONT, -FRONT), light=0.95, earth=rng.choice((0, 0, 0.35)))
        x += w
    apron(p, -1, 1, 0.3, 1.5, 0.17)
    for i in range(4):
        s = rng.uniform(0.14, 0.3)
        y = rng.uniform(0.5, 1.0)
        p.rock((rng.uniform(-0.8, 0.8), y, 0.06), (s * 1.3, s, s * 0.8), cuts=0, rough=0.16, rot=rng.uniform(0, 3), light=0.8 * (1 - (y - 0.3) / 1.2))
    p.done()
    # la stessa roccia senza il filo di pietre: per i pezzi di pavimento che finiscono nel vuoto (sotto 0,3 m)
    p = Piece("rock_edge", 0.5)
    for x, w, h in ((-0.7, 0.62, 0.22), (-0.12, 0.6, 0.12), (0.56, 0.9, 0.26)):
        p.rock((x, 0.12 + rng.uniform(-0.06, 0.06), h / 2 - 0.03), (w, rng.uniform(0.4, 0.6), h + 0.06), cuts=1, rough=0.12, square=0.55, keep=(UP, FRONT, -FRONT), earth=0.2)
    apron(p, -1, 1, 0.16, 1.5, 0.12)
    p.done()
    # spigolo: origine nell'angolo della stanza, si stende verso −x e +y
    p = Piece("rock_edge_corner", 0.5)
    rows = [[Vector((-1.4 * (1 - i / 4), 1.4 * j / 4, 0.13 * (1 - min(1.0, math.hypot(1 - i / 4, j / 4))) - 0.03 + rng.uniform(-0.04, 0.05))) for i in range(5)] for j in range(5)]
    p.grid(rows, lambda c, n: (0.85 * max(0.0, 1 - math.hypot(c.x, c.y) / 1.25), 0.4, 0.45))
    p.rock((-0.2, 0.2, 0.03), (0.62, 0.54, 0.3), cuts=1, rough=0.14, square=0.4, rot=0.6, keep=SEEN + (BACK,), light=0.65, tint=0.4)
    p.done()


# --- pavimento -------------------------------------------------------------------------------------------------------------

def warp(x, y):
    """I lati del quadrato fanno una esse sempre uguale, che combacia col vicino comunque sia girato: la griglia non si legge."""
    s = lambda t: EDGE * (math.sin(math.pi * t) - math.sin(TAU * t))
    return x + s(y) * x * x, y - s(x) * y * y


def clip(poly, a, b, c):
    """Tiene la parte di poligono dove a·x + b·y ≤ c."""
    out = []
    for p, q in zip(poly, poly[1:] + poly[:1]):
        dp, dq = a * p[0] + b * p[1] - c, a * q[0] + b * q[1] - c
        if dp <= 0:
            out.append(p)
        if dp * dq < 0:
            t = dp / (dp - dq)
            out.append((p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t))
    return out


def area(poly):
    return abs(sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(poly, poly[1:] + poly[:1]))) / 2


def shards(count, skew=0.16, even=0.35):
    """Divide il quadrato in lastroni irregolari: si taglia sempre il più grande, di traverso, mai proprio dritto né a metà."""
    out = [[(-1, -1), (1, -1), (1, 1), (-1, 1)]]
    while len(out) < count:
        big = max(out, key=lambda q: area(q) * rng.uniform(0.7, 1.3))
        out.remove(big)
        xs, ys = [q[0] for q in big], [q[1] for q in big]
        wide = max(xs) - min(xs) > (max(ys) - min(ys)) * rng.uniform(0.85, 1.15)
        ang = (0.0 if wide else math.pi / 2) + rng.uniform(-skew, skew)
        t = rng.uniform(even, 1 - even)
        at = (min(xs) + (max(xs) - min(xs)) * t, min(ys) + (max(ys) - min(ys)) * t)
        a, b = math.cos(ang), math.sin(ang)
        d = a * at[0] + b * at[1]
        out += [clip(big, a, b, d), clip(big, -a, -b, -d)]
    return out


def curved(poly):
    """Il contorno piegato da `warp`, con un punto in più a metà dei lati lunghi sul bordo, e senza spigoli troppo vicini."""
    out = []
    for p, q in zip(poly, poly[1:] + poly[:1]):
        out.append(p)
        for k in (0, 1):
            if abs(p[k] - q[k]) < 1e-5 and abs(abs(p[k]) - 1) < 1e-5:
                lo, hi = p[1 - k], q[1 - k]
                for s in sorted((-0.75, -0.33, 0.0, 0.33, 0.75), reverse=hi < lo):
                    if min(lo, hi) + 0.14 < s < max(lo, hi) - 0.14:
                        out.append((p[0], s) if k == 0 else (s, p[1]))
    return tidy([warp(*q) for q in out])


def tidy(poly, least=0.1):
    out = []
    for p in poly:
        if not out or math.dist(p, out[-1]) > least:
            out.append(p)
    if len(out) > 3 and math.dist(out[0], out[-1]) < least:
        out.pop()
    return out


def inset(poly, gap):
    c = (sum(x for x, _ in poly) / len(poly), sum(y for _, y in poly) / len(poly))
    out = []
    n = len(poly)
    for i in range(n):
        a, b, d = Vector(poly[i - 1]), Vector(poly[i]), Vector(poly[(i + 1) % n])
        e1, e2 = (b - a).normalized(), (d - b).normalized()
        n1, n2 = Vector((-e1.y, e1.x)), Vector((-e2.y, e2.x))
        m = (n1 + n2)
        m = m / max(m.length_squared / 2, 0.5)
        q = b + m * gap
        out.append((q.x + rng.uniform(-0.012, 0.012), q.y + rng.uniform(-0.012, 0.012)))
    return out


def soil(p, depth=-0.062, wave=0.02, light=0.6, n=4):
    rows = [[Vector((*warp(-1 + 2 * i / n, -1 + 2 * j / n), depth + (wave * lump((i, j, 0), rng.uniform(0, 9), 1.3) if 0 < i < n and 0 < j < n else 0))) for i in range(n + 1)] for j in range(n + 1)]
    p.grid(rows, lambda c, nn: (light, 0.3, 0.55), raw=True)


def gravel(p, count, area=0.9, size=(0.05, 0.12), at=(0, 0), z=-0.03):
    for _ in range(count):
        s = rng.uniform(*size)
        p.rock((at[0] + rng.uniform(-area, area), at[1] + rng.uniform(-area, area), z + s * 0.2), (s * 1.3, s, s * 0.8), cuts=0, rough=0.25, rot=rng.uniform(0, 3), keep=SEEN + (BACK,))


def flags(p, cells, gap=0.016, level=0.012, sunk=0.1, missing=0.0, worn=0.0, bevel=0.028):
    for poly in cells:
        poly = curved(poly)
        if len(poly) < 3 or rng.random() < missing:
            continue
        low = 0.018 if rng.random() < sunk else 0.0
        p.flag(inset(poly, gap + rng.uniform(0, 0.012)), rng.uniform(-level, level * 0.6) - low, tint=rng.random(), light=0.9 if low else rng.uniform(0.88, 1.0),
               earth=0.2 if low else rng.choice((0, 0, 0, 0.14, 0.22)), bevel=bevel, sag=worn * rng.uniform(0.6, 1.0), tilt=(rng.uniform(-0.014, 0.014), rng.uniform(-0.014, 0.014)))


def cracked(poly, pieces):
    """Una lastra spezzata: la taglia a caso in più parti che restano vicine."""
    out = [poly]
    for _ in range(pieces - 1):
        big = max(out, key=area)
        for _try in range(20):                   # niente schegge lunghe e sottili
            c = (sum(x for x, _ in big) / len(big) + rng.uniform(-0.12, 0.12), sum(y for _, y in big) / len(big) + rng.uniform(-0.12, 0.12))
            ang = rng.uniform(0, math.pi)
            a, b = math.cos(ang), math.sin(ang)
            d = a * c[0] + b * c[1]
            two = [clip(big, a, b, d), clip(big, -a, -b, -d)]
            if min(area(q) / max(math.dist(u, v) for u in q for v in q) ** 2 for q in two) > 0.28:
                out.remove(big)
                out += two
                break
    return [q for q in out if len(q) >= 3]


def floors():
    for k, (count, broken) in enumerate(((6, 2), (8, 0), (7, 3), (5, 2))):
        p = Piece(f"floor_{k}", 0.5, ground=False)
        cells = shards(count)
        if broken:
            big = max(cells, key=len)
            cells.remove(big)
            cells += cracked(big, broken)
        flags(p, cells)
        soil(p, n=3)
        p.done(shade=1.1, reach=0.16)
    for k in range(2):                       # mancano lastre: terra, ghiaia e cocci
        p = Piece(f"floor_broken_{k}", 0.5, ground=False)
        flags(p, shards(10 + k), missing=0.4, sunk=0.4, level=0.022)
        soil(p, -0.03, 0.05, light=0.9, n=5)
        gravel(p, 16, size=(0.05, 0.17))
        p.done(shade=1.1, reach=0.2)
    for k in range(2):                       # sentiero consumato: lastroni lisci, scavati dai passi
        p = Piece(f"floor_path_{k}", 0.5, ground=False)
        flags(p, shards(4 + k), sunk=0.0, worn=0.022, gap=0.012, bevel=0.04, level=0.006)
        soil(p, n=3)
        p.done(shade=1.1, reach=0.16)
    p = Piece("floor_slab", 0.5, ground=False)       # un lastrone solo, crepato
    flags(p, cracked([(-1, -1), (0, -1), (1, -1), (1, 0), (1, 1), (0, 1), (-1, 1), (-1, 0)], 4), sunk=0.0, gap=0.008, level=0.008)
    soil(p, n=3)
    p.done(shade=1.1, reach=0.16)

    # crepe di brace: la pietra e, a parte, il fuoco che ci corre dentro (stessa origine, stesso giro)
    state = rng.getstate()
    p = Piece("floor_ember", 0.5, ground=False)
    cells = shards(9, 0.55)
    for poly in cells:
        p.flag(inset(curved(poly), 0.035), rng.uniform(-0.012, 0.008), tint=rng.uniform(0, 0.4), light=0.9, bevel=0.035)
    soil(p, -0.07, light=0.4, n=3)
    p.done(shade=1.0, reach=0.16)
    rng.setstate(state)
    p = Piece("ember_cracks", 0.5, atlas=True, ground=False)
    cells = shards(9, 0.55)
    seen = set()
    for poly in cells:
        for a, b in zip(poly, poly[1:] + poly[:1]):
            key = tuple(sorted(((round(a[0], 2), round(a[1], 2)), (round(b[0], 2), round(b[1], 2)))))
            if key in seen or max(abs(a[0]), abs(b[0])) > 0.99 and abs(a[0] - b[0]) < 0.01 or max(abs(a[1]), abs(b[1])) > 0.99 and abs(a[1] - b[1]) < 0.01:
                continue
            seen.add(key)
            heat = lambda c, n: (1.0, 0.8, max(0.0, 1.0 - (math.hypot(c.x, c.y) / 1.15) ** 2) * 0.95)
            path = [(*warp(a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t), -0.045) for t in (0, 0.5, 1)]
            p.ribbon(path, [0.06, 0.11, 0.06], 0.012, UP, heat, mat="slag")
    p.done(shade=0)

    # pozza: una conca tonda col giro di pietre; ci va sopra `puddle`, `ice_sheet` o niente (scala 0,78, y −0,06)
    p = Piece("floor_pool", 0.5, ground=False)
    around = [i / 9 * TAU + 0.2 + rng.uniform(-0.12, 0.12) for i in range(9)]
    rim = [rng.uniform(0.68, 0.8) for _ in around]
    def side(a):
        k = 1 / max(abs(math.cos(a)), abs(math.sin(a)))
        return (math.cos(a) * k, math.sin(a) * k)
    for i in range(9):
        a0, a1 = around[i], around[(i + 1) % 9] + (TAU if i == 8 else 0)
        poly = [(math.cos(a1) * rim[(i + 1) % 9], math.sin(a1) * rim[(i + 1) % 9]), (math.cos(a0) * rim[i], math.sin(a0) * rim[i]), side(a0)]
        poly += [side(c) for c in (math.radians(45 + 90 * k) for k in range(9)) if a0 < c < a1] + [side(a1)]
        c = Vector((math.cos((a0 + a1) / 2), math.sin((a0 + a1) / 2)))
        p.flag(inset(curved(poly), 0.016), rng.uniform(0.0, 0.03), tint=rng.random(), tilt=tuple(c * 0.03), foot=-0.2, bevel=0.035)
    rows = [[Vector((-0.85 + 1.7 * i / 4, -0.85 + 1.7 * j / 4, -0.16 + rng.uniform(-0.015, 0.02))) for i in range(5)] for j in range(5)]
    p.grid(rows, plain(0.7, 0.2, 0.3))
    soil(p, n=3, depth=-0.17)
    p.done(shade=1.0, reach=0.2)

    # griglia: un pozzetto quadrato in mezzo alle lastre, le sbarre a parte (ferro)
    p = Piece("floor_drain", 0.5, ground=False)
    for i in range(4):
        m = Matrix.Rotation(math.radians(90 * i), 4, "Z")
        for box in (((-1, -1), (0.12, -1), (0.0, -0.52), (-0.52, -0.52), (-0.98, -0.6)), ((0.14, -1), (0.98, -1), (0.6, -0.52), (0.02, -0.52))):
            pts = [warp(*(m @ Vector((*q, 0)))[:2]) for q in box]
            p.flag(inset(pts, 0.016), rng.uniform(-0.01, 0.006), tint=rng.random())
        p.block((0, 0, 0), (1.1, 0.1, 0.3), matrix=m @ Matrix.Translation((0, -0.5, -0.14)), tint=0.7, bevel=0.02, jitter=0.006, keep=(UP, m @ BACK))
    p.grid([[Vector((-0.5 + i, -0.5 + j, -0.28)) for i in (0, 1)] for j in (0, 1)], plain(0.05, 0.2, 1.0))
    soil(p, -0.29, light=0.1, n=2)
    p.done(shade=1.0, reach=0.25)
    p = Piece("floor_bars", 0.5, ground=False)
    for i in range(5):
        p.block((-0.36 + 0.18 * i, 0, -0.025), (0.05, 0.98, 0.05), bevel=0.0, jitter=0.003, tint=0.5, keep=SEEN)
    for y in (-0.25, 0.25):
        p.block((0, y, -0.012), (0.98, 0.06, 0.04), bevel=0.0, jitter=0.003, tint=0.8, keep=SEEN + (BACK,))
    p.done(shade=0)


# --- pilastri, scale, portale vecchio -----------------------------------------------------------------------------------------

def pillar(name, height, broken=False):
    q = Piece(name)
    q.rock((0, 0, 0.13), (1.12, 1.12, 0.34), cuts=2, rough=0.05, square=0.86, tint=0.5, light=0.95)
    z = 0.26
    while z < height - 0.02:
        h = min(rng.uniform(0.4, 0.62), height - z)
        if height - z - h < 0.2:
            h = height - z
        s = 0.72 - 0.05 * (z / height)
        q.block((rng.uniform(-0.012, 0.012), rng.uniform(-0.012, 0.012), z + h / 2), (s, s, h - 0.012), rot=rng.uniform(-0.04, 0.04),
                bevel=0.055, jitter=0.012)
        z += h
    if broken:
        q.rock((0.05, 0.02, z + 0.06), (0.66, 0.62, 0.32), cuts=1, rough=0.16, square=0.7, tint=0.8)
        for a, r, s in ((0.4, 0.85, 0.42), (2.1, 0.8, 0.3), (4.0, 0.9, 0.5), (5.2, 0.78, 0.26)):
            q.rock((math.cos(a) * r, math.sin(a) * r, s * 0.26), (s * 1.3, s, s * 0.8), cuts=1, rough=0.12, rot=a * 1.7)
    else:                                     # capitello a mensole: due lastre che si allargano
        q.block((0, 0, height + 0.07), (0.86, 0.86, 0.16), tint=0.6, bevel=0.05, jitter=0.012)
        q.rock((0, 0, height + 0.24), (1.14, 1.14, 0.26), cuts=2, rough=0.05, square=0.88, tint=0.75)
    return q.done()


def rest():
    pillar("pillar", 2.3)
    pillar("pillar_broken", 0.95, True)
    pillar("pillar_low", 1.25)

    # portale semplice fra due stanze, senza porta
    p = Piece("arch")
    for side in (-1, 1):
        p.rock((side * 1.34, 0.04, 1.1), (0.58, 0.66, 2.36), cuts=2, rough=0.045, square=0.9, tint=0.85, light=1.0)
        p.rock((side * 1.36, -0.0, 0.16), (0.7, 0.86, 0.42), cuts=1, rough=0.06, square=0.85, tint=0.4)
        p.block((side * 1.3, 1.28, 1.1), (0.52, 0.5, 2.2), tint=0.6, bevel=0.07, jitter=0.04, light=0.6)
        p.grid([[Vector((side * 1.08, 0.2 + 0.9 * (i if side < 0 else 1 - i), 2.2 * j / 2)) for i in (0, 1)] for j in range(3)], plain(0.45, 0.4))
    p.rock((0, 0.02, 2.46), (3.4, 0.76, 0.54), cuts=3, rough=0.035, square=0.92, tint=0.9, cut=0.0)
    p.block((0, 1.2, 2.42), (3.1, 0.6, 0.46), tint=0.5, bevel=0.08, jitter=0.04, light=0.5, cut=0.0)
    p.done()

    # soglia: due lastre consumate sotto il portale
    p = Piece("sill", 0.5)
    for x0, x1 in ((-1.2, -0.15), (-0.13, 1.2)):
        p.flag([(x0, -0.15), (x1, -0.15), (x1 + 0.05, 0.7), (x1, 1.55), (x0, 1.55), (x0 - 0.02, 0.7)], 0.006, tint=0.8, sag=0.02, bevel=0.03)
    p.done(shade=0.6)

    # scala d'ingresso: 10 gradini, scende verso +Y (Godot −Z)
    p = Piece("stairs", 0.5)
    for i in range(10):
        z = 2.4 - i * 0.24
        x = -1.2
        while x < 1.18:
            w = rng.uniform(0.6, 1.1)
            if 1.2 - x - w < 0.4:
                w = 1.2 - x
            p.block((x + w / 2, 0.18 + i * 0.36, z - 0.2), (w - 0.015, 0.42, 0.4), front=UP, keep=(UP, BACK), bevel=0.04, jitter=0.02,
                    light=0.8 + 0.2 * (1 - i / 9), earth=0.35 * (1 - i / 9))
            x += w
    p.done()


def build():
    walls()
    edges()
    floors()
    rest()
