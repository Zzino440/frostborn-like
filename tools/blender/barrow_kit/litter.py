"""Quello che si ammucchia per terra (docs/dungeon.md → «Detriti»): la terra che risale i muri e riempie gli angoli, la gonna attorno a pilastri
e sarcofagi, la polvere sulle lastre, e le manciate di cose piccole: schegge, ghiaia, radichette, ossicini, cocci, foglie, scorie, canne.
Dai 20 ai 150 triangoli l'uno, bassi, senza niente sotto. Li mette BarrowDecor, che non ci dà collisioni: ci si cammina sopra.
Nei pezzi di pietra l'alfa va da 0,5 a 0,7 (`cap`): quanto ci si è posato di quello che ricopre la pietra in quel luogo. Lo stesso cumulo è di
neve nel Gelido, di cenere dal Fabbro, di muschio dal Cacciatore, di limo dal Senza Nome."""
from .core import *

SUNK = -0.04                                          # l'orlo sta sotto la terra e le lastre: dove riaffiora lo decidono loro, mai una riga dritta
ENDS = ((0.3, 0.12), (0.68, 0.28))                    # un capo del cumulo, basso o alto: metri fuori dal muro, altezza. I vicini combaciano
SLOPE = ((1.0, None), (0.64, 0.2), (0.3, 0.66))      # il fianco: a che parte del cumulo, a che parte dell'altezza (l'orlo è a SUNK)


def mix(a, b, t):
    return a + (b - a) * t


def chip(p, at, size, flat=0.3, sides=5, light=1.0, mat=None, lean=0.22, long=None):
    """Scheggia mezza sepolta: un contorno storto, la faccia di sopra più stretta e inclinata, la terra che le sale sull'orlo."""
    m = place(at, rz=rng.uniform(0, TAU), rx=rng.uniform(-lean, lean), ry=rng.uniform(-lean, lean))
    long = long or rng.uniform(1.15, 1.8)
    low, top = [], []
    for i in range(sides):
        a = (i + rng.uniform(-0.3, 0.3)) / sides * TAU
        r, k = size * 0.5 * rng.uniform(0.75, 1.2), rng.uniform(0.35, 0.72)
        x, y = math.cos(a) * r * long, math.sin(a) * r
        low.append(Vector((x, y, -0.3 * size * flat)))
        top.append(Vector((x * k, y * k, size * flat * rng.uniform(0.55, 1.1))))
    middle = sum(top, Vector()) / sides
    tint, foot_z, dust = rng.random(), at[2] + size * flat * 0.1, rng.uniform(0.1, 0.42)
    p.loft([low, top, [middle] * sides], lambda c, n: (light, tint, 0.0 if p.atlas else 0.85 if c.z < foot_z else dust), mat, m)


def pebble(p, at, size, mat=None, light=1.0):
    """Sasso di pochi centimetri, basso: quattro o cinque facce che guardano in su. A cono erano piramidi nere."""
    n, turn, long = rng.choice((4, 5)), rng.uniform(0, TAU), rng.uniform(1.0, 1.45)
    ring = []
    for i in range(n):
        a, r = i / n * TAU, size * 0.5 * rng.uniform(0.8, 1.15)
        x, y = math.cos(a) * r * long, math.sin(a) * r
        ring.append(Vector((at[0] + x * math.cos(turn) - y * math.sin(turn), at[1] + x * math.sin(turn) + y * math.cos(turn), at[2] - size * 0.1)))
    tip = Vector((at[0] + rng.uniform(-0.15, 0.15) * size, at[1] + rng.uniform(-0.15, 0.15) * size, at[2] + size * rng.uniform(0.2, 0.32)))
    tint, dust = rng.random(), rng.uniform(0.0, 0.45)
    p.loft([ring, [tip] * n], lambda c, n: (light, tint, 0.0 if p.atlas else 0.8 if c.z < at[2] else dust), mat)


# --- terra -------------------------------------------------------------------------------------------------------------------------------

def side(out, high, d):
    """Altezza del cumulo a `d` metri dal muro."""
    marks = [(out * a, SUNK if b is None else high * b) for a, b in SLOPE] + [(-0.22, high)]
    for (d0, z0), (d1, z1) in zip(marks, marks[1:]):
        if d >= d1:
            return z1 + (z0 - z1) * min((d - d1) / (d0 - d1), 1.0)
    return high


def heap(p, shape, x0, x1, n):
    """Terra appoggiata al muro (y = 0) da x0 a x1. `shape(t)` → metri fuori dal muro, altezza."""
    seed = rng.uniform(0, 50)
    rows = [[] for _ in range(len(SLOPE) + 1)]
    for i in range(n + 1):
        t = i / n
        free = min(math.sin(t * math.pi) * 2.0, 1.0)              # ai capi niente gobbe: lì comincia il pezzo accanto
        out, high = shape(t)
        x = mix(x0, x1, t)
        out = max(out + free * 0.24 * lump((t * 6.0, 0, 0), seed), 0.16)
        for j, (a, b) in enumerate(SLOPE):
            z = SUNK if b is None else high * b + free * 0.035 * lump((t * 6.0, j * 1.7, 0), seed + 9)
            rows[j].append(Vector((x + free * 0.04 * lump((t * 8, j, 0), seed + 4), -out * a, z)))
        rows[-1].append(Vector((x, 0.22, high + free * 0.03 * lump((t * 5.0, 9, 0), seed))))
    p.grid(rows, rubble(seed))


def rubble(seed):
    """Terra con chiazze di pietrisco: dove B scende lo shader fa affiorare la pietra."""
    return lambda c, n: (1.0, 0.5, 0.95 - 0.42 * min(max(lump(c, seed + 3, 3.2) * 1.6 + 0.35, 0.0), 1.0) * min(max((c.z + 0.02) / 0.06, 0.0), 1.0))


def strew(p, shape, x0, x1, big, small, size=(0.14, 0.3)):
    """Pietre mezze sepolte nel cumulo: le grosse vicino al muro, la ghiaia che rotola fino all'orlo."""
    for k in range(big + small):
        t = rng.uniform(0.1, 0.9)
        out, high = shape(t)
        if k < big:
            s, d = rng.uniform(*size), rng.uniform(0.05, 0.6) * out
            p.crag((mix(x0, x1, t), -d, max(side(out, high, d), 0.0) + s * 0.08), (s * 1.4, s, s * 0.7), rot=rng.uniform(0, 3), lean=(rng.uniform(-0.3, 0.3), rng.uniform(-0.3, 0.3)), cuts=1, planes=6,
                   keep=SEEN, earth=rng.choice((0, 0, 0.3)))
        else:
            s, d = rng.uniform(0.06, 0.15), rng.uniform(0.35, 1.3) * out
            at = (mix(x0, x1, t), -d, max(side(out, high, d), -0.012))
            chip(p, at, s * 1.3) if k % 3 == 0 else pebble(p, at, s)


def settled(high):
    """Quello che ricopre la pietra si ferma in alto, contro il muro, e su ogni faccia in piano; l'orlo resta terra."""
    return lambda c, n: 1.15 * min(max((c.z + 0.02) / max(high, 0.05), 0.0), 1.0) * min(max(n.z * 1.6 - 0.35, 0.0), 1.0)


def banks():
    # `litter_bank_<capo sinistro><capo destro>_<quale>`: un cumulo lungo un lato di muro; visto dalla stanza, con la sinistra a −X
    for left in (0, 1):
        for right in (0, 1):
            for k in range(2):
                p = Piece(f"litter_bank_{left}{right}_{k}", 0.5, ground=False, wall=True)
                skew, more, up = rng.uniform(0.75, 1.35), rng.uniform(0.12, 0.3), rng.uniform(0.05, 0.13)

                def shape(t, a=ENDS[left], b=ENDS[right]):
                    s, arch = t * t * (3 - 2 * t), math.sin(t ** skew * math.pi)
                    return mix(a[0], b[0], s) + more * arch, mix(a[1], b[1], s) + up * arch

                heap(p, shape, -1.0, 1.0, 7)
                strew(p, shape, -1.0, 1.0, 1, 6)
                p.done(sharp=0.95, shade=0.7, reach=0.3)
                cap(p, 0.26)


def nooks():
    # `litter_nook`: la terra che riempie un angolo, come la ragnatela: X lungo un muro, −Y lungo l'altro
    for k in range(3):
        p = Piece(f"litter_nook_{k}", 0.5, ground=False)
        seed = rng.uniform(0, 50)
        c, n = Vector((-0.22, 0.22, 0)), 6
        tall = (0.3, 0.38, 0.24)[k]
        rows = []
        for far, z in ((1.0, None), (0.68, 0.26), (0.36, 0.7), (0.0, 1.0)):
            rows.append([])
            for i in range(n + 1):
                a = i / n * math.pi / 2
                reach = (1.12, 1.4, 1.25)[k] * (1 + 0.16 * lump((a * 3, 0, 0), seed)) * far
                up = SUNK if z is None else tall * z + 0.03 * lump((a * 4, far * 3, 0), seed + 7)
                rows[-1].append(c + Vector((math.cos(a) * reach, -math.sin(a) * reach, up)))
        p.grid([r[::-1] for r in rows], rubble(seed))
        for i in range(7):
            a, d = rng.uniform(0.12, 1.45), rng.uniform(0.35, 1.0)
            at = c + Vector((math.cos(a) * d * 1.25, -math.sin(a) * d * 1.25, max(tall * (1 - d) * 0.9, -0.012)))
            if i < 1:
                s = rng.uniform(0.18, 0.32)
                p.crag((at.x, at.y, at.z + s * 0.1), (s * 1.3, s, s * 0.8), rot=a, lean=(rng.uniform(-0.3, 0.3), rng.uniform(-0.3, 0.3)), cuts=1, planes=6, keep=SEEN + (BACK,), earth=rng.choice((0, 0.3)))
            elif i % 2:
                chip(p, at, rng.uniform(0.08, 0.18))
            else:
                pebble(p, at, rng.uniform(0.05, 0.1))
        p.done(sharp=0.95, shade=0.6, reach=0.3)
        cap(p, tall)


def rings():
    # `litter_ring`: la gonna di terra attorno a quello che sta in piedi in mezzo alla stanza (raggio 1 m circa)
    for k in range(3):
        p = Piece(f"litter_ring_{k}", 0.5, ground=False)
        a0, b0, n = rng.uniform(0, TAU), rng.uniform(0, TAU), 13
        around = []
        for far, z in ((1.0, None), (0.74, 0.055), (0.42, 0.17)):
            around.append([])
            for a in (i / n * TAU for i in range(n)):
                reach = far * (1.08 * (1 + 0.13 * math.sin(2 * a + a0) + 0.1 * math.sin(3 * a + b0)) if far > 0.5 else 1.0)
                around[-1].append(Vector((math.cos(a) * reach, math.sin(a) * reach, SUNK if z is None else z + 0.025 * math.sin(3 * a + b0 + far * 4))))
        p.loft(around, rubble(a0))
        for i in range(7):
            a, r = i / 7 * TAU + rng.uniform(-0.4, 0.4), rng.uniform(0.72, 1.12)
            at = (math.cos(a) * r, math.sin(a) * r, max(0.16 - (r - 0.42) * 0.3, -0.01))
            chip(p, at, rng.uniform(0.09, 0.22)) if i % 2 else pebble(p, at, rng.uniform(0.06, 0.11))
        p.done(sharp=0.95, shade=0.5, reach=0.25)
        cap(p, 0.2)


def leans():
    # `litter_lean`: un cumulo basso che finisce da tutte e due le parti, per i fianchi di un sarcofago o di una tavola
    for k in range(2):
        p = Piece(f"litter_lean_{k}", 0.5, ground=False, wall=True)
        skew = (0.8, 1.3)[k]

        def shape(t):
            arch = math.sin(t ** skew * math.pi)
            return 0.05 + 0.36 * arch, 0.02 + 0.13 * arch

        heap(p, shape, -0.78, 0.78, 6)
        strew(p, shape, -0.78, 0.78, 0, 5)
        p.done(sharp=0.95, shade=0.6, reach=0.25)
        cap(p, 0.13)


def lens(p, wide, long, high, sides, earth, wobble=0.16):
    """Un velo di terra: orlo sotto le lastre, in mezzo appena sopra. `earth` = quanta terra dall'orlo al centro: all'orlo tutta, o si vede
    dove comincia (è la stessa terra del pavimento, stesso materiale)."""
    a0, b0 = rng.uniform(0, TAU), rng.uniform(0, TAU)
    rings = []
    for far, z in ((1.0, SUNK * 0.7), (0.62, high * 0.8), (0.0, high)):
        rings.append([Vector((math.cos(a) * wide * far * r, math.sin(a) * long * far * r, z)) for a, r in ((i / sides * TAU, 1 + wobble * math.sin(2 * i / sides * TAU + a0) + wobble * 0.8 * math.sin(3 * i / sides * TAU + b0)) for i in range(sides))])
    edge = {tuple(v): 0 for v in rings[0]} | {tuple(v): 1 for v in rings[1]}
    p.loft(rings, lambda c, n: (1.0, 0.4, earth[edge.get(tuple(c), 2)]))


def veils():
    # `litter_dust`: polvere e terra portate sopra le lastre, dove non passa nessuno
    for k in range(3):
        p = Piece(f"litter_dust_{k}", 0.5, ground=False)
        lens(p, (0.62, 0.85, 0.5)[k], (0.5, 0.55, 0.78)[k], 0.014, 11, (1.0, 1.0, 1.0))
        for _ in range(3):
            a, r = rng.uniform(0, TAU), rng.uniform(0.1, 0.6)
            pebble(p, (math.cos(a) * r, math.sin(a) * r, 0.004), rng.uniform(0.04, 0.08))
        p.done(sharp=1.2, shade=0)
        cap(p, 1.0, (0.0, 0.15, 0.4))
    # `litter_drift`: quello che lì cade o cresce, in un cuscino basso: neve, cenere, muschio, limo
    for k in range(3):
        p = Piece(f"litter_drift_{k}", 0.5, ground=False)
        lens(p, (1.0, 0.72, 1.2)[k], (0.72, 0.66, 0.7)[k], (0.075, 0.1, 0.06)[k], 13, (0.95, 0.95, 0.95), 0.22)
        p.done(sharp=1.4, shade=0)
        cap(p, 1.0, (0.0, 0.42, 1.0))


def cap(p, high, rings=None):
    """Alla fine, sulla mesh già fatta: l'alfa. Di `settled` a chiazze, o per un velo di `lens` quanta all'orlo, a metà e al centro."""
    mesh = bpy.data.objects[p.name].data
    colors, how, seed = mesh.color_attributes["Color"], settled(high), rng.uniform(0, 50)

    def much(q, n):
        if rings:
            return rings[0] if q.z < -0.01 else rings[2] if q.xy.length < 0.01 else rings[1]
        free = 1 - min(abs(q.x), 1.0) ** 4                    # ai capi di un cumulo niente chiazze: il vicino ne avrebbe altre
        return how(q, n) * mix(0.75, min(max(0.72 + 1.3 * lump(q, seed, 2.1), 0.1), 1.3), free)

    for poly in mesh.polygons:
        for i in poly.loop_indices:
            c = colors.data[i].color
            colors.data[i].color = (c[0], c[1], c[2], 0.5 + 0.2 * min(max(much(mesh.vertices[mesh.loops[i].vertex_index].co, poly.normal), 0.0), 1.0))


# --- manciate ----------------------------------------------------------------------------------------------------------------------------

def spill(count, reach, far=0.25):
    """Posti di una manciata caduta lì: più fitti in mezzo, qualcuno rotolato lontano."""
    out = []
    while len(out) < count:
        a, r = rng.uniform(0, TAU), reach * (rng.random() ** 0.8 if rng.random() > far else rng.uniform(1.0, 1.5))
        q = (math.cos(a) * r, math.sin(a) * r * 0.8)
        if all(math.dist(q, o) > 0.05 for o in out):
            out.append(q)
    return out


def stones():
    for k in range(3):                                # pietre venute giù, mezze sepolte nella terra che hanno smosso, e quello che ne è saltato via
        p = Piece(f"litter_chips_{k}", 0.5, ground=False)
        lens(p, (0.5, 0.56, 0.46)[k], (0.42, 0.4, 0.46)[k], 0.04, 9, (0.95, 0.95, 0.9))
        big = ((0.32, 0.17), (0.24, 0.22), (0.4,))[k]
        for i, s in enumerate(big):
            a = rng.uniform(0, TAU) if i == 0 else a + rng.uniform(2.0, 4.0)
            r = 0.0 if len(big) == 1 else 0.17
            p.crag((math.cos(a) * r, math.sin(a) * r, 0.02 + s * 0.1), (s * 1.45, s, s * 0.6), rot=rng.uniform(0, 3), lean=(rng.uniform(-0.25, 0.25), rng.uniform(-0.25, 0.25)), cuts=1, planes=7, bite=0.32, keep=SEEN + (BACK,), earth=(0.0, 0.3)[i % 2])
        for i, (x, y) in enumerate(spill(5 if k < 2 else 6, 0.42)):
            chip(p, (x * 1.25, y * 1.25, 0.0), rng.uniform(0.09, 0.2)) if i % 2 else pebble(p, (x * 1.3, y * 1.3, 0.0), rng.uniform(0.07, 0.13))
        p.done(sharp=0.8, shade=0.9, reach=0.2)
        cap(p, 0.16)
    for k in range(2):                                # ghiaia
        p = Piece(f"litter_gravel_{k}", 0.5, ground=False)
        for i, (x, y) in enumerate(spill(12, 0.42)):
            chip(p, (x, y, 0.0), rng.uniform(0.1, 0.17), sides=4) if i < 2 else pebble(p, (x, y, 0.0), rng.uniform(0.055, 0.13))
        p.done(sharp=1.3, shade=0.6, reach=0.12)


def rootlets():
    for k in range(3):                                # radichette secche, sottili come un dito
        p = Piece(f"litter_twigs_{k}", 0.5, atlas=True)
        for i in range(5):
            a, l, c = rng.uniform(0, TAU), rng.uniform(0.22, 0.5), rng.uniform(-0.3, 0.3)
            at = Vector((rng.uniform(-0.22, 0.22), rng.uniform(-0.18, 0.18), 0.0))
            d, s = Vector((math.cos(a), math.sin(a), 0)), Vector((-math.sin(a), math.cos(a), 0))
            r = rng.uniform(0.011, 0.018)
            path = [at - d * l * 0.5 + UP * 0.006, at - d * l * 0.12 + s * c * 0.16 + UP * rng.uniform(0.02, 0.05), at + d * l * 0.22 + s * c * 0.1 + UP * rng.uniform(0.012, 0.035), at + d * l * 0.55 - s * c * 0.1 + UP * 0.006]
            p.tube(path, [r, r * 0.95, r * 0.7, r * 0.25], 3, plain(1.0, rng.random()), mat="bark", cap=False)
        p.done(sharp=1.4, shade=0.6, reach=0.08)


def remains():
    for k in range(3):                                # ossicini: costole, falangi, un osso spezzato
        p = Piece(f"litter_bones_{k}", 0.5, atlas=True)
        spots = spill(6, 0.3)
        for i in range(2 if k else 3):
            x, y = spots[i]
            a, r = rng.uniform(0, TAU), rng.uniform(0.12, 0.18)
            m = place((x, y, 0.012), rz=a, rx=rng.uniform(-0.12, 0.12))
            p.tube([m @ Vector((math.cos(t) * r, math.sin(t) * r * 0.8, 0.01 * math.sin(t * 2))) for t in (0.0, 0.7, 1.4, 2.1, 2.7)], [0.008, 0.014, 0.015, 0.014, 0.006], 3, plain(1.0, rng.uniform(0.5, 1.0)), mat="bone", cap=False)
        for i in range(2, 4):
            x, y = spots[i]
            a, l = rng.uniform(0, TAU), rng.uniform(0.2, 0.32)
            d = Vector((math.cos(a), math.sin(a), 0.0)) * l * 0.5
            p.tube([Vector((x, y, 0.022)) - d, Vector((x, y, 0.018)) - d * 0.7, Vector((x, y, 0.018)) + d * 0.6, Vector((x, y, 0.022)) + d], [0.031, 0.017, 0.016, 0.025], 4, plain(1.0, rng.uniform(0.4, 1.0)), mat="bone", cap=False)
        for x, y in spots[4:]:
            pebble(p, (x * 1.3, y * 1.3, 0.004), rng.uniform(0.035, 0.055), mat="bone")
        if k == 2:                                    # mezza mandibola
            p.tube([(-0.1, 0.02, 0.03), (-0.05, -0.05, 0.02), (0.02, -0.06, 0.02), (0.08, 0.0, 0.03), (0.09, 0.05, 0.055)], [0.014, 0.019, 0.02, 0.018, 0.012], 4, plain(1.0, 0.8), mat="bone")
        p.done(sharp=1.2, shade=0.8, reach=0.1)
    for k in range(2):                                # cocci: spicchi di vaso, bombati, e il fondo di uno
        p = Piece(f"litter_sherds_{k}", 0.5, atlas=True)
        for x, y in spill(7, 0.32):
            m = place((x, y, 0.0), rz=rng.uniform(0, TAU), rx=rng.uniform(-0.25, 0.25), ry=rng.uniform(-0.25, 0.25))
            w, l, h = rng.uniform(0.045, 0.09), rng.uniform(0.05, 0.1), rng.uniform(0.02, 0.04)
            low, high = rng.uniform(0.6, 1.1), rng.uniform(0.5, 1.0)
            p.grid([[m @ Vector((-w * low, -l, 0)), m @ Vector((0, -l * 1.15, h)), m @ Vector((w * low, -l * 0.8, 0))], [m @ Vector((-w * high, l * 0.7, 0)), m @ Vector((0, l, h)), m @ Vector((w * high, l * 0.9, 0))]],
                   plain(rng.uniform(0.75, 1.0), rng.random()), mat="clay", fit=(0.3, 0.35))
        a = rng.uniform(0, TAU)
        p.lathe([(0.075, -0.01), (0.1, 0.035), (0.11, 0.075), (0.095, 0.07), (0.07, 0.02), (0.001, 0.014)], 6, plain(0.95, 0.5), mat="clay", matrix=place((math.cos(a) * 0.16, math.sin(a) * 0.12, 0.0), rx=rng.uniform(-0.3, 0.3), ry=0.25), wobble=0.12)
        p.done(sharp=1.0, shade=0.7, reach=0.12)


DEAD_LEAF = (("clay", 0.62, 0.3), ("wax", 0.42, 0.2), ("bark", 1.0, 0.9), ("clay", 0.42, 0.8))      # riquadro, luce, tinta: marrone, mai chiare come coriandoli


def blown():
    for k in range(3):                                # foglie secche portate giù dal vento
        p = Piece(f"litter_leaves_{k}", 0.5, atlas=True)
        for i, (x, y) in enumerate(spill(17, 0.5, 0.4)):
            m = place((x, y, rng.uniform(0.006, 0.02)), rz=rng.uniform(0, TAU), rx=rng.uniform(-0.3, 0.3), ry=rng.uniform(-0.3, 0.3))
            l, w = rng.uniform(0.04, 0.065), rng.uniform(0.018, 0.032)
            curl = rng.uniform(0.004, 0.02)
            p.grid([[m @ Vector((-w, 0.1 * l, curl)), m @ Vector((0, -l, 0.0))], [m @ Vector((0, l, curl * 0.6)), m @ Vector((w, -0.1 * l, curl))]], plain(*DEAD_LEAF[i % 4][1:]), mat=DEAD_LEAF[i % 4][0], fit=(0.2, 0.25))
        p.done(sharp=1.4, shade=0)
    for k in range(2):                                # canne secche (Senza Nome)
        p = Piece(f"litter_reeds_{k}", 0.5, atlas=True)
        turn = rng.uniform(0, TAU)
        for i in range(8):
            a, l = turn + rng.uniform(-0.45, 0.45) + (1.3 if i > 5 else 0.0), rng.uniform(0.4, 0.8)
            at = Vector((rng.uniform(-0.16, 0.16), rng.uniform(-0.16, 0.16), 0.008 + 0.006 * i))
            d, s = Vector((math.cos(a), math.sin(a), 0)), Vector((-math.sin(a), math.cos(a), 0))
            p.tube([at - d * l * 0.5, at + s * rng.uniform(-0.04, 0.04) + UP * 0.012, at + d * l * 0.5], [0.011, 0.01, 0.004], 3, plain(rng.uniform(0.55, 0.95), rng.random()), mat="wax", cap=False)
        p.done(sharp=1.4, shade=0.5, reach=0.08)


def leavings():
    for k in range(2):                                # scorie fredde (Fabbro)
        p = Piece(f"litter_slag_{k}", 0.5, atlas=True)
        for i, (x, y) in enumerate(spill(7, 0.34)):
            chip(p, (x, y, 0.0), rng.uniform(0.07, 0.2 if i < 2 else 0.12), 0.55, 6 if i < 2 else 5, mat="slag", long=1.15)
        p.done(sharp=0.7, shade=0.9, reach=0.15)
    for k in range(2):                                # pezzi di ghiaccio caduti dal soffitto (Gelido)
        p = Piece(f"litter_ice_{k}", 0.5, atlas=True)
        for i, (x, y) in enumerate(spill(7, 0.34)):
            if i < 3:                                 # ghiaccioli spezzati
                a, l = rng.uniform(0, TAU), rng.uniform(0.12, 0.26)
                d = Vector((math.cos(a), math.sin(a), 0))
                p.tube([Vector((x, y, 0.02)) - d * l * 0.5, Vector((x, y, 0.022)), Vector((x, y, 0.01)) + d * l * 0.6], [0.03, 0.022, 0.004], 4, plain(1.0, rng.uniform(0.6, 1.0)), mat="ice")
            else:
                chip(p, (x, y, 0.0), rng.uniform(0.06, 0.13), 0.4, 4, mat="ice")
        p.done(sharp=0.6, shade=0.5, reach=0.1)


def build():
    banks()
    nooks()
    rings()
    leans()
    veils()
    stones()
    rootlets()
    remains()
    blown()
    leavings()
