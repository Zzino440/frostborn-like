"""Il guscio delle stanze: muri a secco su un piede di massi, cime di roccia che si perdono nel buio, pavimenti di lastre
irregolari, bordi verso la camera, pilastri, scale."""
from .core import *

JOINT = 0.03      # quanto il giunto dei muri sta dietro la faccia delle pietre: poco, o diventa una riga nera


# --- muri ---------------------------------------------------------------------------------------------------------------

def stone(p, poly, y, tint, earth=0.0):
    """Una pietra del muro (contorno x, z antiorario visto dalla stanza): faccia bombata, bordo tondo che finisce nella terra del giunto."""
    n = len(poly)
    cx, cz = sum(q[0] for q in poly) / n, sum(q[1] for q in poly) / n
    reach = min(math.dist(q, (cx, cz)) for q in poly)
    bevel = min(rng.uniform(0.045, 0.085), reach * 0.4)
    tilt, lean = rng.uniform(-0.07, 0.07), rng.uniform(-0.07, 0.07)
    out = lambda z: y - lean_out(z)
    tmp = bmesh.new()
    low = [tmp.verts.new((u, out(v) + JOINT + 0.02, v)) for u, v in poly]
    top = []
    for u, v in poly:
        k = 1 - bevel / max(math.dist((u, v), (cx, cz)), 0.08)
        u, v = cx + (u - cx) * k, cz + (v - cz) * k
        top.append(tmp.verts.new((u, out(v) + (u - cx) * tilt + (v - cz) * lean + rng.uniform(-0.012, 0.012), v)))
    mid = tmp.verts.new((cx, out(cz) - rng.uniform(0.03, 0.055), cz))
    for i in range(n):
        j = (i + 1) % n
        tmp.faces.new([low[i], low[j], top[j], top[i]])
        tmp.faces.new([top[i], top[j], mid])
    joint = {tuple(v.co) for v in low}
    p._add(tmp, lambda c, nn: ((0.8 if tuple(c) in joint else 1.0) * (0.92 if c.z < cz else 1.0), tint, max(earth, 0.7) if tuple(c) in joint else earth))
    tmp.free()


def lean_out(z):
    """Le file in cima sporgono una sull'altra: la stanza si stringe verso il soffitto."""
    return 0.14 * min(max((z - 1.95) / 0.65, 0.0), 1.0) ** 1.3


def area(poly):
    return abs(sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(poly, poly[1:] + poly[:1]))) / 2


def split(start, count, skew, even, wide=1.0):
    """Divide un poligono in `count` pezzi irregolari: si taglia sempre il più grande, di traverso, mai proprio dritto né a metà.
    `wide` = quanto i pezzi restano più larghi che alti."""
    out = [start]
    while len(out) < count:
        big = max(out, key=lambda q: area(q) * rng.uniform(0.7, 1.3))
        out.remove(big)
        xs, ys = [q[0] for q in big], [q[1] for q in big]
        across = max(xs) - min(xs) > (max(ys) - min(ys)) * wide * rng.uniform(0.85, 1.15)
        ang = (0.0 if across else math.pi / 2) + rng.uniform(-skew, skew)
        t = rng.uniform(even, 1 - even)
        at = (min(xs) + (max(xs) - min(xs)) * t, min(ys) + (max(ys) - min(ys)) * t)
        a, b = math.cos(ang), math.sin(ang)
        d = a * at[0] + b * at[1]
        out += [clip(big, a, b, d), clip(big, -a, -b, -d)]
    return [q for q in out if len(q) >= 3]


def tidy(poly, least=0.1):
    out = []
    for p in poly:
        if not out or math.dist(p, out[-1]) > least:
            out.append(p)
    if len(out) > 3 and math.dist(out[0], out[-1]) < least:
        out.pop()
    return out


def bend(poly):
    """Un punto in più a metà dei lati lunghi, appena fuori filo: nessun giunto è dritto."""
    out = []
    for p, q in zip(poly, poly[1:] + poly[:1]):
        out.append(p)
        if math.dist(p, q) > 0.55:
            k = 0.05 * math.sin((p[0] + q[0]) * 3.1 + (p[1] + q[1]) * 4.7)       # lo stesso per i due pezzi che lo toccano
            n = (q[1] - p[1], p[0] - q[0]) if (p < q) else (p[1] - q[1], q[0] - p[0])
            out.append(((p[0] + q[0]) / 2 + n[0] * k, (p[1] + q[1]) / 2 + n[1] * k))
    return tidy(out, 0.07)


def masonry(p, x0, x1, z0=0.0, z1=WALL_H, y=0.0, base=True, size=0.42, holes=()):
    """Muro a secco fra x0–x1 e z0–z1: massi al piede, sopra pietre spaccate di ogni forma, larghe più che alte (`size` = m² l'una).
    `holes` = rettangoli (x0, x1, z0, z1) dove non mettere pietre."""
    z = z0
    if base:
        x = x0
        while x < x1 - 0.02:                         # piede di massi veri: la stessa roccia delle terre
            w = rng.uniform(0.62, 1.15)
            if x1 - x - w < 0.5:
                w = x1 - x
            h = rng.uniform(0.62, 0.98)
            p.rock((x + w / 2, y + 0.18, h / 2 - 0.06), (w * 1.1, rng.uniform(0.5, 0.62), h + 0.12), cuts=2, rough=0.1, square=0.4, keep=FACE,
                   earth=rng.choice((0, 0, 0.25)))
            x += w
        z = z0 + 0.55
    strips = [(x0, x1, z, z1)] if not holes else []
    for a, b, c, d in holes:                         # attorno al buco: due fianchi, e la fascia sopra
        strips += [(x0, a, z, d), (b, x1, z, d), (x0, x1, d, z1), (a, b, z, c)]
    for a, b, c, d in strips:
        if b - a < 0.08 or d - c < 0.08:
            continue
        middle, half = (a + b) / 2, (b - a) / 2
        for poly in split([(a, c), (b, c), (b, d), (a, d)], max(1, round((b - a) * (d - c) / size)), 0.22, 0.36, wide=1.55):
            wavy = []                                # i fianchi del pezzo ondeggiano sempre uguale: la giunta fra due muri non è un filo
            for u, v in bend(poly):
                side = (u - middle) / half
                wavy.append((u + 0.06 * math.sin(v * 4.6 + 0.6) * side ** 4, v))
            stone(p, blunt(wavy, 0.11), y + rng.uniform(-0.05, 0.02), rng.random(), rng.choice((0, 0, 0, 0.3)))
    # terra e muschio nei giunti
    if not holes:
        rows = [(z0, 0.06), (min(1.95, z1 - 0.1), JOINT), (z1, JOINT + 0.015 - lean_out(z1))]
        p.grid([[Vector((x0, y + d, z)), Vector((x1, y + d, z))] for z, d in rows], plain(0.72, 0.3, 0.9))


def foot(p, x0, x1, y=0.0, n=6):
    """Terra e schegge ai piedi del muro: il pavimento non finisce con un taglio."""
    near, far = [], []
    for i in range(n + 1):
        x = x0 + (x1 - x0) * i / n
        d = 0.23 + (0.09 * math.sin(i * 2.3 + x0 * 5) + rng.uniform(-0.04, 0.07) if 0 < i < n else 0.0)
        far.append(Vector((x, y - d, -0.03)))
        near.append(Vector((x, y + 0.05, 0.13)))
    half = [a.lerp(b, 0.5) + UP * 0.012 for a, b in zip(far, near)]
    p.grid([far, half, near], lambda c, nn: (0.6 + 0.4 * min(max((y - c.y) / 0.3, 0), 1), 0.4, 0.9))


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
            drop = rng.uniform(-0.26, 0.05) if inner and not j else 0.0       # il filo davanti scende a strappi sulle pietre: dritto era una riga
            row.append(Vector((x + (rng.uniform(-0.08, 0.08) if inner else 0), y - lean_out(z) * 0.8 + d + (rng.uniform(-0.05, 0.05) if inner and j else drop * 0.12), z - 0.02 + dz + (bump if j else drop))))
        rows.append(row)
    p.grid(rows, lambda c, nn: (0.95 * max(0.0, 1 - max(0.0, c.y - y - 0.05) / (back * 0.72)) ** 1.1, 0.35, 0.36 + 0.3 * lump(c, 9.0, 1.6)), cut=0.0)      # davanti al PG sparisce: abbassata sarebbe un tappo nero largo quasi due metri
    if stones:                               # massi di ogni misura, qualcuno manca: la cima non è mai una riga
        x = x0 + rng.uniform(-0.12, 0.1)
        while x < x1 - 0.12:
            w = rng.uniform(0.3, 0.95)
            h = w * rng.uniform(0.5, 0.8)
            p.crag((x + w / 2, y - lean_out(z) + 0.14 + 0.24 * w, z + h * 0.18 + rng.uniform(-0.08, 0.1)), (w * 1.1, rng.uniform(0.4, 0.62), h), rot=rng.uniform(-0.35, 0.35),
                   lean=(rng.uniform(-0.12, 0.12), rng.uniform(-0.18, 0.18)), cuts=2 if w > 0.6 else 1, planes=8, light=0.95)
            x += w * rng.uniform(0.85, 1.1) + (rng.uniform(0.1, 0.35) if rng.random() < 0.3 else 0.0)


def walls():
    for k in range(3):
        p = Piece(f"wall_{k}")
        masonry(p, -1, 1)
        foot(p, -1, 1)
        crest(p, -1, 1)
        p.done(shade=0.8, reach=0.4)
    p = Piece("wall_half")
    masonry(p, -0.5, 0.5)
    foot(p, -0.5, 0.5, n=3)
    crest(p, -0.5, 0.5, cols=3)
    p.done(shade=0.8, reach=0.4)

    # massi veri fino a mezza altezza: la roccia della collina che affiora
    p = Piece("wall_boulder")
    for x, z, w, h in ((-0.58, 0.52, 0.94, 1.16), (0.4, 0.4, 1.24, 0.9), (0.62, 1.08, 0.8, 0.7), (-0.05, 1.22, 0.74, 0.76), (-0.72, 1.42, 0.62, 0.7)):
        p.rock((x, 0.2, z), (w, rng.uniform(0.56, 0.7), h), cuts=2, rough=0.1, square=0.42, keep=SEEN, earth=rng.choice((0, 0.3)))
    masonry(p, -1, 1, 1.66, WALL_H, base=False)
    p.grid([[Vector((-1, 0.14, 0)), Vector((1, 0.14, 0))], [Vector((-1, 0.14, 1.8)), Vector((1, 0.14, 1.8))]], plain(0.7, 0.3, 0.9))
    foot(p, -1, 1)
    crest(p, -1, 1)
    p.done(shade=0.8, reach=0.4)

    # contrafforte: due speroni di lastre che salgono fino in cima
    p = Piece("wall_buttress")
    masonry(p, -1, 1)
    for side in (-1, 1):
        z = 0.0
        while z < 2.5:
            h = rng.uniform(0.4, 0.66)
            d = 0.42 - 0.22 * min(z / 2.0, 1.0) + lean_out(z)
            p.block((side * 0.76, -d / 2 + 0.05, z + h / 2), (0.44 + rng.uniform(-0.03, 0.03), d + 0.1, h + 0.01), bevel=0.05, jitter=0.03, keep=SEEN, tint=rng.random())
            z += h
    p.rock((0, -0.04, 2.5), (2.04, 0.5, 0.32), cuts=2, rough=0.04, square=0.9, keep=SEEN, tint=0.8)
    foot(p, -1, 1)
    crest(p, -1, 1)
    p.done(shade=0.8, reach=0.4)

    # crollo: il muro ha ceduto e la terra è scesa nella stanza
    p = Piece("wall_fallen")
    masonry(p, -1, 1, 0, 1.24, size=0.3)
    for x, y, z, s in ((-0.7, 0.1, 1.4, 0.55), (0.72, 0.14, 1.5, 0.7), (0.2, 0.3, 1.32, 0.42), (-0.2, 0.36, 1.6, 0.5), (0.85, 0.3, 2.0, 0.5), (-0.85, 0.3, 1.95, 0.6)):
        p.rock((x, y, z), (s * 1.2, s * 0.8, s * 0.8), cuts=1, rough=0.14, square=0.35, rot=rng.uniform(-0.4, 0.4), keep=SEEN)
    rows = []
    for j, (y, z) in enumerate(((-0.02, 1.16), (0.12, 1.5), (0.4, 2.05), (0.6, 2.62), (1.0, 2.75), (1.7, 2.5))):
        rows.append([Vector((-1 + 2 * i / 6, y + (rng.uniform(-0.1, 0.1) if 0 < i < 6 else 0), z + (rng.uniform(-0.1, 0.12) if 0 < i < 6 else 0))) for i in range(7)])
    p.grid(rows, lambda c, n: (0.95 * max(0.0, 1 - max(0.0, c.y - 0.3) / 1.3), 0.4, 0.5))
    for i in range(12):
        s = rng.uniform(0.14, 0.42)
        d = rng.uniform(0.05, 0.62)
        p.rock((rng.uniform(-0.75, 0.75), -d, s * 0.25), (s * 1.2, s, s * 0.8), cuts=1, rough=0.14, square=0.35, rot=rng.uniform(0, 3), keep=SEEN)
    foot(p, -1, 1)
    p.done(shade=0.8, reach=0.4)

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
    p.done(shade=0.8, reach=0.4)

    # fregio e lastra scolpita: una faccia liscia per le incisioni (barrow_sign.gdshader)
    p = Piece("frieze", ground=False)
    p.block((0, 0.04, 1.5), (1.92, 0.24, 0.66), front=FRONT, keep=SEEN, tint=0.9, bevel=0.04, jitter=0.012)
    p.done(shade=0.8, reach=0.4)
    p = Piece("slab", ground=False)
    p.block((0, 0.02, 1.35), (1.3, 0.3, 1.3), front=FRONT, keep=SEEN, tint=0.95, bevel=0.07, jitter=0.03)
    p.done(shade=0.8, reach=0.4)

    # nicchia: due montanti, architrave, fondo buio; dentro ci sta un corpo in piedi
    p = Piece("niche")
    masonry(p, -1, 1, holes=((-0.72, 0.72, 0, 2.34),), base=False)
    for side in (-1, 1):
        p.rock((side * 0.86, 0.12, 0.24), (0.36, 0.5, 0.6), cuts=1, rough=0.06, square=0.8, keep=SEEN)
        p.block((side * 0.61, 0.08, 1.04), (0.2, 0.4, 2.08), front=FRONT, keep=SEEN, tint=0.75, jitter=0.02, bevel=0.035)
        p.grid([[Vector((side * 0.99, 0.075, 0)), Vector((side * 0.7, 0.075, 0))][::side * -1], [Vector((side * 0.99, 0.0, WALL_H)), Vector((side * 0.7, 0.0, WALL_H))][::side * -1]],
               plain(0.6, 0.3, 0.9))
    p.rock((0, 0.06, 2.2), (1.56, 0.5, 0.32), cuts=2, rough=0.03, square=0.92, keep=SEEN + (-UP,), tint=0.8)
    p.block((0, 0.35, 0.05), (1.04, 0.95, 0.1), keep=SEEN, tint=0.5, bevel=0.02, light=0.8)
    for a, b, h, light in (((-0.52, 0.12, 0), (-0.52, 0.86, 0), 2.1, 0.5), ((0.52, 0.86, 0), (0.52, 0.12, 0), 2.1, 0.5), ((-0.52, 0.86, 0), (0.52, 0.86, 0), 2.1, 0.3)):
        rows = [[Vector(a).lerp(Vector(b), i / 2) + UP * (h * j / 3) for i in range(3)] for j in range(4)]
        p.grid(rows, lambda c, n, l=light: (l * (0.35 + 0.65 * max(0.0, 1 - c.y / 0.9)) * (0.6 + 0.4 * min(1, c.z)), 0.3, 0.0))
    crest(p, -1, 1)
    p.done(shade=0.8, reach=0.4)

    # loculi: due ripiani con corpi avvolti, per i muri dove non si sveglia nessuno
    p = Piece("shelves")
    masonry(p, -1, 1, holes=((-0.86, 0.86, 0.42, 2.12),), base=False)
    p.grid([[Vector((-1, 0.075, 0)), Vector((1, 0.075, 0))], [Vector((-1, 0.075, 0.44)), Vector((1, 0.075, 0.44))]], plain(0.6, 0.3, 0.9))
    p.grid([[Vector((-1, 0.075, 2.12)), Vector((1, 0.075, 2.12))], [Vector((-1, -0.03, WALL_H)), Vector((1, -0.03, WALL_H))]], plain(0.6, 0.3, 0.9))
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
    p.done(shade=0.8, reach=0.4)

    # muro crepato della stanza nascosta: pietre scure e larghe, coi vuoti neri
    p = Piece("wall_cracked")
    for x, z, w, h in ((-0.62, 0.25, 0.62, 0.46), (0.05, 0.2, 0.62, 0.36), (0.66, 0.28, 0.5, 0.52), (-0.7, 0.7, 0.44, 0.36),
                       (-0.14, 0.62, 0.56, 0.4), (0.5, 0.78, 0.6, 0.38), (-0.55, 1.15, 0.6, 0.42), (0.14, 1.08, 0.58, 0.36),
                       (0.72, 1.2, 0.42, 0.36), (-0.2, 1.52, 0.66, 0.34), (0.5, 1.58, 0.6, 0.36), (-0.74, 1.58, 0.36, 0.36),
                       (-0.5, 1.95, 0.62, 0.34), (0.2, 1.92, 0.62, 0.34), (0.75, 1.98, 0.36, 0.38)):
        p.block((x, 0.12 + rng.uniform(-0.1, 0.05), z), (w, 0.36, h), front=FRONT, deep=0.22, tint=0.9, jitter=0.05, bevel=0.05,
                tilt=rng.uniform(-0.12, 0.12), rot=rng.uniform(-0.1, 0.1), light=1.0)
    p.grid([[Vector((-1 + i, 0.42, 1.1 * j)) for i in range(3)] for j in range(3)], plain(0.0, 0.0))
    p.done(shade=0.8, reach=0.4)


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
    # spigolo: origine nell'angolo della stanza, si stende verso −x e +y
    p = Piece("rock_edge_corner", 0.5)
    rows = [[Vector((-1.4 * (1 - i / 4), 1.4 * j / 4, 0.13 * (1 - min(1.0, math.hypot(1 - i / 4, j / 4))) - 0.03 + rng.uniform(-0.04, 0.05))) for i in range(5)] for j in range(5)]
    p.grid(rows, lambda c, n: (0.85 * max(0.0, 1 - math.hypot(c.x, c.y) / 1.25), 0.4, 0.45))
    p.rock((-0.2, 0.2, 0.03), (0.62, 0.54, 0.3), cuts=1, rough=0.14, square=0.4, rot=0.6, keep=SEEN + (BACK,), light=0.65, tint=0.4)
    p.done()


# --- pavimento -------------------------------------------------------------------------------------------------------------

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


def blunt(poly, k=0.09):
    """Spigoli vivi smussati a caso: lastre rotte e consumate, non piastrelle."""
    out = []
    n = len(poly)
    for i in range(n):
        a, b, c = Vector(poly[i - 1]), Vector(poly[i]), Vector(poly[(i + 1) % n])
        u, v = a - b, c - b
        if u.length < 0.12 or v.length < 0.12 or u.angle(v) > 2.5:
            out.append(tuple(b))
            continue
        out.append(tuple(b + u * min(k * rng.uniform(0.5, 1.6) / u.length, 0.27)))
        out.append(tuple(b + v * min(k * rng.uniform(0.5, 1.6) / v.length, 0.27)))
    return out


# --- portale vecchio, scale ----------------------------------------------------------------------------------------------------

def rest():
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
            p.block((x + w / 2, 0.18 + i * 0.36, z - 0.2), (w + 0.012, 0.42, 0.4), front=UP, keep=(UP, BACK), bevel=0.04, jitter=0.02,
                    light=0.8 + 0.2 * (1 - i / 9), earth=0.35 * (1 - i / 9))
            x += w
    p.done()


def build():
    walls()
    edges()
    rest()
