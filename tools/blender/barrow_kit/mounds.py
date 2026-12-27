"""I tumuli dei re sulla mappa del mondo, uno per re (docs/world.md → «Mappa del mondo» → *Tumuli dei re*). Da fuori si vedono solo lì, quindi
dicono già chi c'è sotto: le corna e i cani di Vemund, la crosta calda e l'incudine di Ketill, le zanne e il ghiaccio di Skarde, le pietre
senza segni attorno all'acqua del Senza Nome.
Misure al doppio della mappa (in scena stanno a 0,5, come i luoghi delle terre). Assi di Blender: la porta guarda −Y, da dove guarda la
camera, che non gira mai: il retro non si fa. Origine a terra, in mezzo al tumulo.
Colori dei vertici come negli ingressi delle cripte (mouths.py): R luce, qui anche con l'ombra del sole della mappa, G tinta, B cosa ricopre
la pietra (0 roccia, 0,5 terra, 1 zolle) o quanto un arredo fa luce da sé, A quanto lo tocca il chiarore del re (1 = brace viva: lì R è quanto
scotta). Quello che si muove (cani di nebbia, scintille, neve, luci) è un pezzo a parte, `Air`: lo muovono gli shader king_*.gdshader."""
from .core import *
from .mouths import Mouth, blob, boulder, chip, curve, horse_skull, moved, mossy, slab, smooth, tuft
from .props import QUARTER, antler, bone, spike
from .shell import bend, blunt, inset, split

SUN = Vector((-0.66, -0.42, 0.62)).normalized()      # come `Sun` di world_map.tscn
DOOR = 1.22                                          # mezza larghezza della porta
PITCH = math.radians(52)                             # WorldMapCamera
TALL = Vector((0, math.sin(PITCH), math.cos(PITCH))) # l'alto dello schermo


class Mound(Mouth):
    """Un tumulo: `top(x, y)` è la sua altezza; `lamps` = da dove viene la luce del re: punto, quanto arriva lontano, forza."""

    def __init__(self, king):
        super().__init__(king)
        self.top = lambda x, y: 0.0
        self.lamps = []
        self.air = Air()

    def hill(self, x, y):
        return self.top(x, y)

    soil = lie = hill

    def ground(self, size=9):
        out = bmesh.new()
        out.faces.new([out.verts.new(q) for q in ((-size, -size, 0), (size, -size, 0), (size, size, 0), (-size, size, 0))])
        return out

    def shade(self, strength=1.0, reach=1.5, rays=26, dark=0.5):
        """Angoli bui, ombra del sole (che sulla mappa sta fermo) e luce del re, tutto nei vertici: in gioco non costa niente."""
        world = self.ground()
        for piece in (self.stone, self.props):
            made = {v: world.verts.new(v.co) for v in piece.bm.verts}
            for f in piece.bm.faces:
                try:
                    world.faces.new([made[v] for v in f.verts])
                except ValueError:
                    pass
        world.normal_update()
        tree = BVHTree.FromBMesh(world)
        world.free()
        dirs = []
        for i in range(rays):
            r, a = math.sqrt((i + 0.5) / rays), i * 2.39996
            dirs.append(Vector((math.cos(a) * r, math.sin(a) * r, math.sqrt(1 - r * r))))
        for piece in (self.stone, self.props):
            done = {}
            for v in piece.bm.verts:
                v.normal_update()
            for f in piece.bm.faces:
                if f.tag:
                    continue
                for loop in f.loops:
                    n = (f.normal + loop.vert.normal * 0.6).normalized()
                    key = (loop.vert.index, round(n.x, 1), round(n.y, 1), round(n.z, 1))
                    if key not in done:
                        start = loop.vert.co + n * 0.03
                        start.z = max(start.z, 0.03)
                        m = n.to_track_quat("Z", "Y").to_matrix()
                        shut = 0.0
                        for d in dirs:
                            hit = tree.ray_cast(start, m @ d, reach)
                            if hit[0] is not None:
                                shut += 1 - hit[3] / reach
                        lit = max(0.0, 1 - shut / rays * strength)
                        face = n.dot(SUN)
                        if face > 0.0:
                            hid = sum(tree.ray_cast(start, (SUN + Vector(j) * 0.05).normalized(), 14)[0] is not None for j in ((0, 0, 0), (1, 0, 0.6), (-1, 0.4, -0.4))) / 3
                            lit *= 1 - dark * hid * min(1.0, face * 2.5)
                        done[key] = (lit, self._lamplight(tree, start, n))
                    c = loop[piece.color]
                    lit, glow = done[key]
                    loop[piece.color] = (c[0] * lit, c[1], c[2], max(c[3], glow))

    def _lamplight(self, tree, at, n):
        out = 0.0
        for spot, reach, power in self.lamps:
            to = spot - at
            far = to.length
            if far > reach:
                continue
            to.normalize()
            face = max(0.0, n.dot(to))
            if face > 0.0 and tree.ray_cast(at, to, far - 0.12)[0] is None:
                out += power * (0.25 + 0.75 * face) * (1 - far / reach) ** 1.6
        return min(0.85, out)                # 1 è della brace viva


class Air:
    """Quello che si muove attorno a un tumulo. Il colore del vertice dice allo shader chi è e quando parte."""

    def __init__(self):
        self.bm = bmesh.new()
        self.uv = self.bm.loops.layers.uv.new("UVMap")
        self.color = self.bm.loops.layers.float_color.new("Color")

    def face(self, points, uvs, color):
        f = self.bm.faces.new([self.bm.verts.new(q) for q in points])
        f.smooth = True
        for i, loop in enumerate(f.loops):
            loop[self.uv].uv = uvs[i]
            loop[self.color] = color[i] if isinstance(color, list) else color

    def card(self, at, color, lying=False):
        """Un quadrato di un'unità attorno ad `at`, girato verso la camera (che non gira mai) o steso a terra: la misura la dà lo shader."""
        up = Vector((0, 1, 0)) if lying else TALL
        self.face([Vector(at) + Vector((a, 0, 0)) + up * b for a, b in ((-0.5, -0.5), (0.5, -0.5), (0.5, 0.5), (-0.5, 0.5))], ((0, 0), (1, 0), (1, 1), (0, 1)), color)

    def done(self, name):
        mesh = bpy.data.meshes.new(name)
        self.bm.normal_update()
        self.bm.to_mesh(mesh)
        self.bm.free()
        obj = bpy.data.objects.new(name, mesh)
        bpy.context.scene.collection.objects.link(obj)
        mesh.calc_loop_triangles()
        STATS.append((name, len(mesh.loop_triangles), False, tuple(round(d, 2) for d in obj.dimensions)))
        return obj


def dome(wide, deep, high, y=0.0, lumps=0.2, seed=0.0, flat=0.25, turn=0.0):
    """Un poggio: pieno in cima, molle al piede, coi suoi avvallamenti."""
    c, s = math.cos(turn), math.sin(turn)

    def top(x, u):
        v = u - y
        d = math.hypot((x * c + v * s) / wide, (v * c - x * s) / deep) * (1 + 0.05 * math.sin(math.atan2(v, x) * 3 + seed))
        k = 1 - smooth(flat, 1.0, d)
        return max(0.0, high * k + lumps * lump((x * 0.8, u * 0.8, 0.0), seed) * smooth(0.0, 0.35, k))
    return top


def court(front=-4.9, door=-2.0, mouth=2.35, half=1.5, n=7):
    """Il cortile davanti alla porta, svasato: il suo ciglio da davanti a sinistra, sopra la porta, a davanti a destra."""
    left = [(-(mouth + (half - mouth) * t ** 0.75) - 0.12 * math.sin(t * math.pi * 2), front + (door - front) * t) for t in (i / (n - 1) for i in range(n))]
    over = [(-half + 2 * half * i / 9, door + 0.12 - 0.1 * math.sin(i / 9 * math.pi)) for i in range(1, 9)]
    return left, over, [(-x, y) for x, y in reversed(left)]


def turf(m, inner, wide, deep, y, many=9, light=1.0, tint=0.5, cover=1.0, open_=0.42, raw=False, glow=None, lift=0.0):
    """Il manto del tumulo in un pezzo solo: dal ciglio del cortile (`inner`) fin dove il poggio finisce nel prato."""
    n = len(inner)
    rows = []
    for r in range(many + 1):
        k = r / many
        row = []
        for i, (x, u) in enumerate(inner):
            a = -math.pi / 2 - open_ - (math.tau - 2 * open_) * i / (n - 1)
            wild = 1 + 0.05 * math.sin(a * 5 + 1.3) + 0.03 * math.sin(a * 9)
            ox, oy = math.cos(a) * wide * wild, y + math.sin(a) * deep * wild
            if i in (0, n - 1):                    # davanti i due cigli arrivano al prato senza angoli
                ox, oy = x * (1 + 0.35), u - 0.1
            px, py = x + (ox - x) * k, u + (oy - u) * k
            z = m.top(px, py) * (1 - smooth(0.86, 1.0, k)) + lift - 0.05 * smooth(0.8, 1.0, k)
            row.append(Vector((px, py, z)))
        rows.append(row)
    shade = tint if callable(tint) else lambda c, k=tint: min(1.0, max(0.0, k + 0.32 * lump((c.x * 0.7, c.y * 0.7, 0), 1.0)))
    over = cover if callable(cover) else lambda c, k=cover: k
    bright = light if callable(light) else lambda c, k=light: k
    m.stone.grid(rows, lambda c, nn: (bright(c), shade(c), over(c)), raw=raw, cut=glow)
    return rows


def revet(m, a, b, high, size=0.3, light=1.0, cover=(0.0, 0.0, 0.3), stick=0.12, low=-0.15, lean=0.14, tint=None):
    """Muro a secco da `a` a `b` alto `high(u)`: le pietre guardano a destra di chi va da `a` a `b`."""
    p = m.stone
    a, b = Vector((*a, 0)), Vector((*b, 0))
    way, length = (b - a).normalized(), (b - a).length
    face = Vector((way.y, -way.x, 0))
    turn = Matrix(((way.x, -face.x, 0, a.x), (way.y, -face.y, 0, a.y), (0, 0, 1, 0), (0, 0, 0, 1)))
    batter = Matrix(((1, 0, 0, 0), (0, 1, lean, 0), (0, 0, 1, 0), (0, 0, 0, 1)))
    n = 6
    poly = [(0, low), (length, low)] + [(length * i / n, high(length * i / n)) for i in range(n, -1, -1)]
    area_ = sum((high(length * (i + 0.5) / n) - low) * length / n for i in range(n))
    with moved(p, turn @ batter):
        for piece in split(poly, max(3, round(area_ / size)), 0.32, 0.3, wide=1.4):
            chip(p, blunt(bend(piece), 0.14), rng.random() if tint is None else tint * rng.uniform(0.7, 1.3), rng.choice(cover), light, out=stick * rng.random() ** 1.6, bevel=0.1)
        p.grid([[Vector((length * i / n, 0.08, low)) for i in range(n + 1)], [Vector((length * i / n, 0.08, high(length * i / n))) for i in range(n + 1)]], plain(0.35 * light, 0.3, 0.8))


def throat(m, outline, y, depth=2.2, light=0.55, floor=0.16):
    """Il corridoio dentro la porta: si perde nel nero. `outline` = contorno (x, z) dal piede sinistro, sopra, al piede destro."""
    fade = lambda c, n: (light * max(0.0, 1 - (c.y - y) / depth) ** 1.4, 0.4, 0.15)
    p = m.stone
    p.grid([[Vector((x, y + depth * j / 4, z)) for x, z in outline] for j in range(5)], fade, flip=True)
    x0, x1 = outline[0][0], outline[-1][0]
    p.grid([[Vector((x0 + (x1 - x0) * i / 4, y - 0.15 + (depth + 0.15) * j / 4, floor)) for i in range(5)] for j in range(5)], fade)
    p.grid([[Vector((x, y + depth, floor)) for x, _ in outline], [Vector((x, y + depth, max(z, floor))) for x, z in outline]], plain(0.0, 0.0), raw=True)


ARCH = [(-DOOR, 0.0), (-DOOR * 1.04, 0.9), (-DOOR * 0.96, 1.7), (-DOOR * 0.8, 2.2), (0.0, 2.34), (DOOR * 0.8, 2.2), (DOOR * 0.98, 1.7), (DOOR * 1.02, 0.9), (DOOR, 0.0)]


def flags(m, n=12, far=-5.7, cover=0.3, light=1.12, tint=0.62, moss=0.0):
    """Lastre rotte davanti alla porta: fitte sulla soglia, poi sempre più rade nel prato."""
    edge = [(-1.15, -1.75), (-1.45, -3.1), (-1.75, -4.4), (-1.0, -5.1), (0.2, -5.35), (1.15, -5.0), (1.7, -4.3), (1.45, -3.1), (1.15, -1.75)]
    with mossy(m.stone, moss, None, 0.2):
        for piece in split(edge[::-1] if area_sign(edge) < 0 else edge, n, 0.6, 0.34, wide=1.2):
            u = sum(q[1] for q in piece) / len(piece)
            slab(m.stone, blunt(bend(inset(piece, rng.uniform(0.03, 0.07) + 0.05 * smooth(-3.6, -5.2, u))), 0.12), 0.2 + rng.uniform(-0.02, 0.03) - 0.06 * smooth(-3.6, -5.2, u), thick=0.24, light=light,
                 tint=tint * rng.uniform(0.7, 1.25), sag=0.015, rim=cover, bevel=0.05, tilt=(rng.uniform(-0.03, 0.03), rng.uniform(-0.03, 0.03)))
        for i in range(5):
            u = -5.5 + (far - 0.4 + 5.5) * i / 4
            r = rng.uniform(0.24, 0.42)
            slab(m.stone, blunt(blob(rng.uniform(-1.1, 1.1), u, r * 1.25, r, 7), 0.07), 0.13, thick=0.18, light=light, tint=tint, rim=cover, bevel=0.05, sag=0.01)


def cheeks(m, left, right, moss=0.5, size=(0.5, 0.85), **kw):
    """Pietre grosse ai due lati del cortile, dove il muretto scende al prato: da sole le sue file si leggono come una riga di sassolini."""
    for line in (left, right[::-1]):
        for i, t in enumerate((rng.uniform(0.02, 0.12), rng.uniform(0.3, 0.38), rng.uniform(0.56, 0.66))):
            k = t * (len(line) - 1)
            q = Vector(line[int(k)]).lerp(Vector(line[min(int(k) + 1, len(line) - 1)]), k % 1)
            r = rng.uniform(*size) * (0.8 + 0.5 * t)
            out = 0.12 if q.x > 0 else -0.12
            boulder(m, m.stone, q.x + out * rng.uniform(0.4, 3.0), q.y + rng.uniform(-0.15, 0.15), (r * 1.1, r * 1.2, r * 1.0), sink=0.2, moss=moss, shape="crag" if i % 2 else "rock", z=m.top(q.x, q.y) * 0.75, cuts=2, planes=9, **kw)


def area_sign(poly):
    return sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(poly, poly[1:] + poly[:1]))


def kerb(m, n, wide, deep, y, size=(0.5, 0.95), gap=0.62, moss=0.8, **kw):
    """Le pietre che tengono il piede del tumulo, ognuna per conto suo."""
    for i in range(n):
        a = -math.pi / 2 - gap - (math.tau - 2 * gap) * (i + rng.uniform(-0.25, 0.25)) / (n - 1)
        x, u = math.cos(a) * wide * rng.uniform(0.96, 1.04), y + math.sin(a) * deep * rng.uniform(0.96, 1.04)
        if u > y + deep * 0.75:                 # dietro non si vedono
            continue
        k = rng.uniform(*size)
        boulder(m, m.stone, x, u, (k * 1.15, k * 0.8, k * 1.05), sink=0.24, moss=moss, shape="crag" if i % 3 else "rock", z=0.0, cuts=1 if i % 3 == 0 else 2, planes=9, **kw)


# --- Vemund, il Cacciatore: sepolto coi suoi cani ------------------------------------------------------------------------------------

def hound(m, x, y, turn=0.0, s=1.0, z=0.0, mirror=1):
    """Un cane di pietra seduto, consumato dal muschio. Guarda −Y prima di `turn`: di traverso, dall'alto se ne legge il profilo."""
    p = m.stone
    old = lambda t: lambda c, n: (1.0, t, 0.9 if n.z > 0.62 and lump((c.x * 1.9, c.y * 1.9, 0.0), 4.0) > 0.14 else 0.0)
    with moved(p, place((x, y, z), rz=turn, s=(s * mirror, s, s))), mossy(p, 0.25, None, 0.6):
        p.tube([(0, 1.12, 0.2), (0, 0.98, 0.62), (0, 0.55, 1.16), (0, 0.1, 1.68), (0, -0.2, 2.12), (0, -0.3, 2.5)], [0.34, 0.58, 0.55, 0.53, 0.38, 0.3], 8, old(0.62), cap=True)      # groppa, schiena, collo
        p.tube([(0, 0.02, 2.62), (0, -0.32, 2.74), (0, -0.62, 2.66), (0, -0.92, 2.5), (0, -1.36, 2.4), (0, -1.6, 2.36)], [0.18, 0.34, 0.31, 0.22, 0.18, 0.1], 7, old(0.72))      # testa e muso
        p.tube([(0, -0.55, 2.42), (0, -0.95, 2.26), (0, -1.36, 2.2)], [0.17, 0.13, 0.06], 5, plain(0.8, 0.5))
        for k in (-1, 1):
            p.tube([(k * 0.2, -0.22, 2.88), (k * 0.27, -0.1, 3.2), (k * 0.28, 0.02, 3.48)], [0.16, 0.13, 0.015], 5, plain(1.0, 0.85), flat=0.5)        # le orecchie dritte
            p.rock((k * 0.42, 0.6, 0.46), (0.52, 1.25, 0.98), cuts=1, rough=0.06, square=0.2, tint=0.6, keep=SEEN + (BACK,))                          # le cosce
            p.tube([(k * 0.27, -0.14, 1.66), (k * 0.3, -0.42, 0.9), (k * 0.3, -0.5, 0.16)], [0.26, 0.18, 0.15], 6, plain(1.0, 0.6))                 # le zampe davanti
            p.block((k * 0.3, -0.68, 0.12), (0.34, 0.54, 0.26), bevel=0.07, jitter=0.02, tint=0.62)
            p.block((k * 0.47, 0.0, 0.12), (0.34, 0.62, 0.26), bevel=0.07, jitter=0.02, tint=0.58)
        p.tube([(0, 1.25, 0.2), (0.35, 1.65, 0.14), (0.95, 1.6, 0.13), (1.3, 1.2, 0.12)], [0.2, 0.17, 0.13, 0.04], 5, plain(1.0, 0.6))                      # la coda stesa
        p.crag((0.05, 0.2, 0.0), (1.9, 3.0, 0.34), cuts=2, planes=8, bite=0.2, tint=0.4)                                                              # il basamento


RUN = (5.75, 5.95, 0.75)                             # l'anello dove corrono i cani di nebbia: mezze misure e centro (king_hounds.gdshader)


def ghost(m, which):
    """Un cane che corre, di nebbia, verso +X. R fase della zampa, G quanto oscilla, B quanto si disfa (1 = occhi), A quale cane."""
    air = m.air
    before = len(air.bm.verts)
    who = which / 8
    a = which * QUARTER
    rest = Vector((math.cos(a) * RUN[0], RUN[2] + math.sin(a) * RUN[1], 0))

    def tube(path, radii, sides, leg=0.0, swing=None, thin=None):
        path = [Vector(q) for q in path]
        rings = []
        for i, q in enumerate(path):
            t = (path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]).normalized()
            side = Vector((0, 1, 0)) if abs(t.y) < 0.9 else Vector((1, 0, 0))
            other = t.cross(side).normalized()
            rings.append([q + (side * math.cos(k / sides * math.tau) + other * math.sin(k / sides * math.tau)) * radii[i] for k in range(sides)])
        for i in range(len(path) - 1):
            for k in range(sides):
                j = (k + 1) % sides
                quad = [rings[i][k], rings[i][j], rings[i + 1][j], rings[i + 1][k]]
                w = [swing[i], swing[i], swing[i + 1], swing[i + 1]] if swing else [0.0] * 4
                d = [thin[i], thin[i], thin[i + 1], thin[i + 1]] if thin else [0.0] * 4
                air.face([rest + q for q in quad], [(q.x * 0.3 + 0.5, q.z * 0.5) for q in quad], [(leg, w[n], d[n], who) for n in range(4)])

    tube([(-0.72, 0, 0.84), (-0.42, 0, 0.9), (0.0, 0, 0.84), (0.38, 0, 0.86), (0.68, 0, 1.06), (0.95, 0, 1.2), (1.18, 0, 1.13), (1.45, 0, 1.05)], [0.1, 0.21, 0.19, 0.27, 0.17, 0.17, 0.1, 0.05], 6)
    tube([(-0.72, 0, 0.86), (-1.15, 0, 0.98), (-1.7, 0, 0.95)], [0.09, 0.08, 0.01], 3, thin=[0.1, 0.35, 0.7])
    for k in (-1, 1):
        tube([(0.36, k * 0.13, 0.78), (0.42, k * 0.14, 0.4), (0.5, k * 0.14, 0.0)], [0.11, 0.06, 0.035], 3, 0.1 + 0.07 * k, [0.0, 0.5, 1.0])
        tube([(-0.5, k * 0.13, 0.82), (-0.62, k * 0.14, 0.42), (-0.55, k * 0.14, 0.0)], [0.15, 0.065, 0.035], 3, 0.55 + 0.07 * k, [0.0, 0.5, 1.0])
        air.face([rest + Vector(q) for q in ((0.98, k * 0.05, 1.32), (0.9, k * 0.16, 1.3), (0.8, k * 0.14, 1.5))], [(0.5, 0.5)] * 3, (0.0, 0.0, 0.0, who))
    n = 6                                        # la scia di nebbia
    for i in range(n):
        x0, x1 = -0.5 - 2.6 * i / n, -0.5 - 2.6 * (i + 1) / n
        air.face([rest + Vector(q) for q in ((x0, 0, 0.05), (x1, 0, 0.05), (x1, 0, 1.15), (x0, 0, 1.15))], [(x0 * 0.3 + 0.5, 0.0), (x1 * 0.3 + 0.5, 0.0), (x1 * 0.3 + 0.5, 0.5), (x0 * 0.3 + 0.5, 0.5)],
                 [(0.0, 0.0, 0.35 + 0.6 * k / n, who) for k in (i, i + 1, i + 1, i)])
    air.bm.verts.ensure_lookup_table()
    bmesh.ops.remove_doubles(air.bm, verts=air.bm.verts[before:], dist=1e-4)      # lisci: se no sembrano di carta


def spear(m, x, y, tall=3.0, lean=(0.0, 0.0), hide=True):
    """Una lancia dei cinquanta, piantata nel tumulo con la sua pelle."""
    p = m.props
    a = Vector((x, y, m.top(x, y) - 0.25))
    d = Vector((lean[0], lean[1], 1)).normalized()
    b = a + d * tall
    p.tube([a, a.lerp(b, 0.5) + Vector((0.02, 0, 0)), b], [0.07, 0.065, 0.055], 5, plain(1.0, 0.95), mat="old_oak", cap=False)
    p.tube([b - d * 0.03, b + d * 0.2, b + d * 0.75], [0.055, 0.17, 0.01], 4, plain(1.0, 1.0), mat="iron", flat=0.4)
    if hide:                                    # il vento della mappa va verso destra
        long, w = rng.uniform(0.7, 1.05), rng.uniform(0.34, 0.46)
        rows = [[b - d * 0.1 + Vector((long * t, 0.12 * math.sin(t * 5 + x), -0.1 - 0.5 * t * t)) - UP * w * (1 - 0.35 * t) * k for k in (0.0, 0.5, 1.0)] for t in (0.0, 0.34, 0.68, 1.0)]
        p.grid(rows, plain(1.0, rng.uniform(0.35, 0.9)), mat="fur", both=True)


def hunter(m):
    s, p = m.stone, m.props
    wide, deep, y = 5.0, 5.5, 0.9
    m.top = dome(wide, deep, 3.75, y, 0.28, 2.0, flat=0.22)
    left, over, right = court()
    bare = lambda c: 1.0 - 0.45 * smooth(-0.1, 0.35, lump((c.x * 1.3, c.y * 1.3, 0.0), 5.0)) * smooth(1.0, 3.0, c.z)          # in cima l'erba è più rada
    turf(m, left + over + right, wide, deep, y, cover=bare)
    for side, line in ((-1, left), (1, right)):
        for q, w in zip(line, line[1:]):
            revet(m, q, w, lambda u, q=q, w=w: max(0.18, m.top(*Vector(q).lerp(Vector(w), u / math.dist(q, w)))) + 0.06, size=0.24, tint=0.55)
    # la porta: pietre dritte, il lastrone, il teschio dell'alce coi palchi larghi quanto il tumulo
    s.crag((-1.62, -2.15, 1.05), (0.86, 1.0, 2.8), rot=0.2, lean=(0.03, 0.05), cuts=3, planes=11, bite=0.24, tint=0.5)
    s.crag((1.6, -2.1, 1.02), (0.8, 1.05, 2.7), rot=-0.26, lean=(0.05, -0.07), cuts=3, planes=11, bite=0.26, tint=0.7)
    with mossy(s, 0.8, None, 0.55):
        s.crag((0.05, -2.02, 2.72), (4.5, 1.35, 0.86), rot=0.04, lean=(0.12, 0.03), cuts=4, planes=12, bite=0.24, square=0.6, tint=0.62)
    throat(m, ARCH, -1.95)
    flags(m)
    head = place((0.0, -2.75, 3.3), rx=-0.32, s=2.5)
    horse_skull(p, head)
    for side in (-1, 1):
        antler(p, (side * 0.2, -2.55, 3.5), side, 3.7, sweep=0.02)
    hound(m, -3.75, -3.95, 1.15, 1.12)
    hound(m, 3.7, -4.1, -1.2, 1.08, mirror=-1)
    for x, u, tall, a, b in ((-3.0, -0.6, 2.7, -0.2, -0.05), (-3.55, 0.7, 3.0, -0.26, 0.02), (-3.1, 2.1, 2.8, -0.16, 0.05), (-1.7, 2.9, 3.0, -0.08, 0.06), (0.2, 3.3, 3.1, 0.02, 0.06),
                             (1.9, 2.8, 2.9, 0.1, 0.04), (3.2, 1.7, 3.0, 0.2, 0.05), (3.65, 0.3, 2.7, 0.27, 0.0), (2.95, -0.8, 2.8, 0.2, -0.06)):
        spear(m, x, u, tall, (a + rng.uniform(-0.05, 0.05), b), hide=rng.random() < 0.75)
    kerb(m, 13, wide * 0.93, deep * 0.93, y)
    cheeks(m, left, right, moss=0.8)
    for i in range(26):
        a, r = rng.uniform(0, math.tau), math.sqrt(rng.uniform(0.05, 0.8))
        x, u = math.cos(a) * wide * r, y + math.sin(a) * deep * r
        if not (abs(x) < 2.6 and u < -1.6):
            tuft(m, x, u, 3, rng.uniform(0.35, 0.6), rng.uniform(0.35, 0.95))
    for x, u, a in ((-0.9, -5.4, 0.5), (1.2, -5.3, 2.0), (2.1, -5.6, 1.1)):         # quello che i cani hanno lasciato
        bone(p, (x, u, 0.08), 0.75, a, r=0.055)
    for i in range(4):
        ghost(m, i)
    for x, u, z, w in ((-0.42, -1.2, 0.95, 0.0), (0.5, -0.9, 0.7, 0.37), (0.12, -0.5, 1.25, 0.71)):            # chi guarda da dentro la porta
        for side in (-1, 1):
            m.air.card((x + side * 0.13, u, z), (w, 0.5 + 0.5 * side, 1.0, 1.0))


# --- Ketill, il Fabbro: la pietra calda ----------------------------------------------------------------------------------------------

def smith(m):
    s, p = m.stone, m.props
    wide, deep, y = 4.9, 5.2, 0.8
    m.top = dome(wide, deep, 3.5, y, 0.22, 9.0, flat=0.2)
    left, over, right = court()
    # il cuore, che si vede solo dalle crepe, e sopra la crosta a pezzi
    heat = lambda c: (1 - smooth(0.45, 0.92, math.hypot(c.x / wide, (c.y - y) / deep))) * (0.35 + 0.65 * smooth(-0.35, 0.3, lump((c.x * 0.9, c.y * 0.9, 0.0), 17.0)))
    ring = left + over + right
    turf(m, ring, wide, deep, y, light=0.9, cover=0.5, tint=0.3, lift=-0.06)
    turf(m, ring[3:-3], wide * 0.95, deep * 0.95, y, many=12, light=heat, raw=True, glow=1.0, cover=0.0, lift=0.02, open_=0.62)
    edge = [(math.cos(i / 20 * math.tau) * wide * 1.02, y + math.sin(i / 20 * math.tau) * deep * 1.02) for i in range(20)]
    yard = lambda x, u: u < -1.75 and abs(x) < 1.5 + 0.85 * smooth(-2.0, -4.9, u)
    for piece in split(edge, 60, 0.5, 0.36, wide=1.0):
        c = (sum(q[0] for q in piece) / len(piece), sum(q[1] for q in piece) / len(piece))
        if yard(*c) or c[1] > y + deep * 0.86:
            continue
        crust(m, piece, c, rng.uniform(0.05, 0.13) * (1 - 0.6 * smooth(0.65, 1.0, math.hypot(c[0] / wide, (c[1] - y) / deep))), rng.uniform(0.2, 0.5))
    for side, line in ((-1, left), (1, right)):
        for q, w in zip(line, line[1:]):
            revet(m, q, w, lambda u, q=q, w=w: max(0.2, m.top(*Vector(q).lerp(Vector(w), u / math.dist(q, w)))) + 0.3, size=0.3, tint=0.3, cover=(0.0, 0.0, 0.4))
    # la porta: due pilastri fasciati di ferro, l'architrave di ferro
    for side in (-1, 1):
        s.block((side * 1.66, -2.2, 1.28), (0.86, 1.0, 2.7), bevel=0.12, jitter=0.05, tint=0.35, rot=side * -0.1)
        for z in (0.5, 1.45, 2.3):
            p.block((side * 1.66, -2.2, z), (1.0, 1.14, 0.2), bevel=0.04, jitter=0.015, mat="iron", tint=0.75, rot=side * -0.1)
        p.lathe([(0.2, 0.0), (0.16, 0.1), (0.001, 0.15)], 7, plain(1.0, 1.0), mat="iron", matrix=place((side * 1.66, -2.76, 1.45), rx=QUARTER))
    p.block((0.0, -2.2, 2.86), (4.4, 1.1, 0.5), bevel=0.1, jitter=0.03, mat="iron", tint=0.62)
    s.crag((0.0, -1.95, 3.3), (3.5, 1.2, 0.7), rot=-0.03, cuts=3, planes=10, bite=0.25, square=0.6, tint=0.35)
    p.lathe([(0.42, 0.0), (0.38, 0.12), (0.001, 0.2)], 8, lambda c, n: (1.0, 0.9, 0.0), mat="iron", matrix=place((0.0, -2.74, 2.88), rx=QUARTER))
    throat(m, ARCH, -1.95)
    for x, u, k in ((-0.55, -0.7, 0.9), (0.35, -0.55, 1.1), (0.0, -0.95, 0.75), (0.75, -0.9, 0.6), (-0.95, -0.35, 0.7)):         # la brace, in fondo
        s.rock((x, u, 0.12), (k, k * 0.8, k * 0.55), cuts=1, rough=0.2, square=0.3, light=0.36 + 0.25 * k, cut=1.0)
        s.bm.faces.ensure_lookup_table()
        for f in s.bm.faces[-24:]:
            f.tag = True
    m.lamps += [(Vector((0.0, -1.15, 1.0)), 6.0, 1.6), (Vector((0.0, 0.7, 6.0)), 3.2, 0.25)]
    flags(m, tint=0.4)
    # in cima l'incudine, col ferro ancora rosso, e il martello appoggiato com'è rimasto
    at = Matrix.Translation((0.05, 0.75, m.top(0.0, 0.75) + 0.1)) @ Matrix.Rotation(-0.1, 4, "Y") @ Matrix.Rotation(0.12, 4, "Z")
    iron = lambda size, z, tint, x=0.0, **kw: p.block((0, 0, 0), size, matrix=at @ Matrix.Translation((x, 0, z)), bevel=0.09, jitter=0.02, mat="iron", tint=tint, **kw)
    s.crag(at @ Vector((0, 0, 0.0)), (2.4, 1.9, 0.7), cuts=2, planes=10, bite=0.3, tint=0.35)
    iron((2.0, 1.3, 0.4), 0.42, 0.75, taper=(0.62, 0.66))
    iron((0.92, 0.7, 0.72), 0.95, 0.55, taper=(1.3, 1.15))
    iron((2.0, 1.02, 0.5), 1.52, 1.0, x=0.45)
    p.tube([at @ Vector(q) for q in ((-0.4, 0, 1.5), (-1.1, 0, 1.52), (-1.75, 0, 1.6), (-2.35, 0, 1.74))], [0.5, 0.42, 0.24, 0.02], 8, plain(1.0, 1.0), mat="iron", flat=0.55)
    p.block((0, 0, 0), (1.5, 0.3, 0.2), matrix=at @ Matrix.Translation((0.35, -0.12, 1.86)) @ Matrix.Rotation(0.3, 4, "Z"), bevel=0.05, jitter=0.02, mat="slag", tint=1.0, light=1.0, earth=1.0)
    foot, grip = Vector((2.5, -0.25, m.top(2.5, -0.25) + 0.62)), at @ Vector((1.0, 0.85, 3.2))
    way = (grip - foot).normalized()
    aim = way.to_track_quat("Z", "Y").to_matrix().to_4x4()
    p.block((0, 0, 0), (1.0, 1.75, 1.0), matrix=Matrix.Translation(foot) @ aim, bevel=0.14, jitter=0.02, mat="iron", tint=0.85)
    for k in (-1, 1):
        p.block((0, 0, 0), (1.12, 0.22, 1.12), matrix=Matrix.Translation(foot) @ aim @ Matrix.Translation((0, k * 0.62, 0)), bevel=0.05, jitter=0.01, mat="bronze", tint=0.8)
    p.tube([foot - way * 0.7, foot.lerp(grip, 0.5) + Vector((0.03, 0, 0.02)), grip], [0.14, 0.125, 0.115], 6, plain(1.0, 0.8), mat="oak")
    p.tube([foot.lerp(grip, 0.72), grip + way * 0.02], [0.15, 0.15], 6, plain(1.0, 0.35), mat="fur")
    # il camino, dove il fuoco respira
    cx, cy = -2.95, 1.75
    base = m.top(cx, cy)
    for k in range(3):
        r = 0.78 - 0.1 * k
        for i in range(6):
            a = (i + 0.5 * (k % 2)) / 6 * math.tau + rng.uniform(-0.1, 0.1)
            if math.sin(a) > 0.75:
                continue
            s.crag((cx + math.cos(a) * r, cy + math.sin(a) * r, base - 0.1 + 0.5 * k), (0.72, 0.56, 0.6), rot=a + math.pi / 2, cuts=1, planes=7, bite=0.25, tint=rng.uniform(0.1, 0.6))
    s.grid([[Vector((cx + math.cos(a) * r, cy + math.sin(a) * r, base + 0.72)) for a in (i / 8 * math.tau for i in range(9))] for r in (0.6, 0.02)], plain(0.62, 0.5, 0.0), cut=1.0, raw=True)
    m.lamps.append((Vector((cx, cy, base + 1.15)), 1.4, 0.8))
    for i in range(34):                         # faville: a ogni martellata dal camino, dal ferro sull'incudine e dalle crepe attorno
        where = (cx, cy, base + 0.9) if i < 16 else at @ Vector((0.35, -0.12, 1.95)) if i < 27 else (rng.uniform(-3.0, 3.0), rng.uniform(-0.6, 1.6), 3.0)
        m.air.card(where, (rng.random(), rng.random(), float(i % 2), rng.random()))
    # attorno: scorie, lingotti rimasti
    for i in range(12):
        a = rng.uniform(0.0, math.tau)
        x, u, k = math.cos(a) * wide * rng.uniform(1.0, 1.15), y + math.sin(a) * deep * rng.uniform(1.0, 1.12), rng.uniform(0.25, 0.6)
        if u < 3.5 and not (abs(x) < 2.0 and u < 0):
            boulder(m, s, x, u, (k * 1.3, k, k * 0.8), sink=0.25, moss=0.0, shape="crag", z=0.0, planes=9, tint=rng.uniform(0.0, 0.4))
    cheeks(m, left, right, moss=0.0, tint=0.2)
    for x, u, a, z in ((2.95, -5.0, 0.42, 0.12), (3.1, -4.66, 0.36, 0.12), (3.02, -4.84, 0.58, 0.32)):        # lingotti mai ritirati
        p.block((x, u, z), (0.72, 0.28, 0.2), rot=a, bevel=0.05, jitter=0.01, taper=(0.86, 0.7), mat="iron", tint=1.0)


def crust(m, poly, c, thick, tint):
    """Un pezzo della crosta: bombato come il tumulo, coi bordi che scendono nella crepa."""
    gap = rng.uniform(0.018, 0.05)
    rim_ = bend(inset(poly, gap))
    n = len(rim_)
    if n < 3:
        return
    tmp = bmesh.new()
    z = lambda q, k: m.top(*q) + k
    out = [tmp.verts.new((*q, z(q, -0.12))) for q in rim_]
    top = []
    for q in rim_:
        k = 1 - 0.12 / max(math.dist(q, c), 0.2)
        w = (c[0] + (q[0] - c[0]) * k, c[1] + (q[1] - c[1]) * k)
        top.append(tmp.verts.new((*w, z(w, thick + rng.uniform(-0.03, 0.03)))))
    half = [tmp.verts.new((*w, z(w, thick + rng.uniform(0.02, 0.1)))) for w in ((c[0] + (q[0] - c[0]) * 0.45, c[1] + (q[1] - c[1]) * 0.45) for q in rim_)]
    mid = tmp.verts.new((*c, z(c, thick + 0.07)))
    for i in range(n):
        j = (i + 1) % n
        tmp.faces.new([out[i], out[j], top[j], top[i]])
        tmp.faces.new([top[i], top[j], half[j], half[i]])
        tmp.faces.new([half[i], half[j], mid])
    tmp.normal_update()
    if sum(f.normal.z for f in tmp.faces) < 0:
        bmesh.ops.reverse_faces(tmp, faces=tmp.faces[:])
    deep_ = {tuple(v.co) for v in out}
    far = lambda q: math.hypot(q.x / 4.9, (q.y - 0.8) / 5.2)
    m.stone._add(tmp, lambda q, nn: (0.6 if tuple(q) in deep_ else 1.0, tint, 0.55 * smooth(0.8, 1.05, far(q))))
    tmp.free()


# --- Skarde, il re del Gelo: non voleva marcire --------------------------------------------------------------------------------------

def shard(m, base, tip, r, tint=0.8, glow=0.4, sides=6):
    """Una lama di ghiaccio: sei facce mai uguali, la punta a scalpello, più chiara dove entra nel tumulo."""
    base, tip = Vector(base), Vector(tip)
    d = tip - base
    t = d.normalized()
    side = t.cross(UP if abs(t.z) < 0.95 else FRONT).normalized()
    other = t.cross(side)
    ways = [rng.uniform(0.72, 1.18) for _ in range(sides)]
    turn = rng.uniform(0, math.tau)
    off = (side * rng.uniform(-0.4, 0.4) + other * rng.uniform(-0.4, 0.4)) * r
    rings = []
    for k, wide in ((0.0, 0.86), (0.35, 1.0), (0.74, 0.82), (0.9, 0.46)):
        rings.append([base + d * (k + (0.05 * math.sin(i * 2.4 + turn) if k > 0.5 else 0.0)) + off * max(0.0, k - 0.5) + (side * math.cos(turn + i / sides * math.tau) + other * math.sin(turn + i / sides * math.tau)) * r * wide * ways[i]
                      for i in range(sides)])
    rings.append([tip + off * 0.6] * sides)
    length = d.length
    m.props.loft(rings, lambda c, n: (0.8 + 0.2 * min(1.0, (c - base).length / length), tint, glow * (1 - min(1.0, (c - base).length / length)) ** 1.3 + 0.05), mat="ice")


def frost(m):
    s, p = m.stone, m.props
    wide, deep, y = 5.0, 5.3, 0.9
    m.top = dome(wide, deep, 3.3, y, 0.3, 14.0, flat=0.2)
    left, over, right = court()
    icy = lambda c: 0.0 if lump((c.x * 1.1, c.y * 1.1, 0.0), 3.0) > 0.42 and c.z > 0.5 else 1.0                   # la roccia esce dalla neve a chiazze
    turf(m, left + over + right, wide, deep, y, cover=icy, tint=0.6)
    for side, line in ((-1, left), (1, right)):
        for q, w in zip(line, line[1:]):
            revet(m, q, w, lambda u, q=q, w=w: max(0.18, m.top(*Vector(q).lerp(Vector(w), u / math.dist(q, w)))) + 0.04, size=0.32, tint=0.5, cover=(0.0, 0.0, 0.0))
    s.crag((-1.62, -2.12, 1.1), (0.86, 1.05, 2.8), rot=0.16, lean=(0.03, 0.06), cuts=3, planes=12, bite=0.26, tint=0.4)
    s.crag((1.62, -2.08, 1.05), (0.84, 1.05, 2.75), rot=-0.2, lean=(0.04, -0.06), cuts=3, planes=12, bite=0.26, tint=0.6)
    with mossy(s, 1.0, None, 0.5):
        s.crag((0.0, -2.0, 2.74), (4.3, 1.3, 0.84), rot=-0.03, lean=(0.1, -0.02), cuts=4, planes=12, bite=0.24, square=0.6, tint=0.5)
    # il ghiaccio chiude la porta, con la luce dietro
    throat(m, ARCH, -1.95)
    for i, (x, r, h) in enumerate(((-0.92, 0.34, 1.5), (-0.36, 0.4, 2.05), (0.3, 0.42, 1.75), (0.88, 0.36, 2.0), (-0.62, 0.26, 1.0), (0.6, 0.28, 1.15), (0.02, 0.26, 0.85))):
        shard(m, (x, -1.75 - 0.35 * (i > 3), -0.1), (x + rng.uniform(-0.15, 0.15), -1.85 - 0.45 * (i > 3), h), r, 0.95, 0.85)
    for i in range(11):
        x = -1.35 + 2.7 * i / 10
        a = Vector((x, -2.62, 2.45 + rng.uniform(-0.05, 0.05)))
        spike(p, a, a - UP * rng.uniform(0.3, 0.85), rng.uniform(0.06, 0.11), 0.95)
    m.lamps += [(Vector((0.0, -1.0, 0.9)), 5.5, 1.1), (Vector((0.1, 1.0, 4.6)), 3.6, 0.7)]
    # le zanne: due archi che si chiudono sopra la porta
    for side, pts in ((-1, ((-2.75, -3.15, -0.3), (-3.45, -3.2, 1.0), (-3.4, -3.15, 2.5), (-2.65, -3.1, 3.8), (-1.45, -3.05, 4.7), (0.15, -3.0, 5.0))),
                      (1, ((2.8, -3.25, -0.3), (3.5, -3.35, 1.0), (3.4, -3.4, 2.5), (2.6, -3.4, 3.7), (1.45, -3.4, 4.5), (-0.05, -3.35, 4.75)))):
        path = curve(pts, 13)
        p.tube(path, [0.47 * (1 - (i / 13) ** 1.7 * 0.93) for i in range(14)], 8, lambda c, n: (0.62 + 0.38 * smooth(-0.3, 1.6, c.z), 0.95, 0.0), mat="bone")
        s.crag((pts[0][0], pts[0][1], 0.15), (1.5, 1.2, 0.8), rot=side * 0.3, cuts=2, planes=9, tint=0.45)
    # la corona: il ghiaccio ha spaccato il tumulo da dentro
    for x, u, dx, dy, h, r in ((0.15, 1.0, 0.1, -0.1, 4.4, 0.78), (-1.15, 0.75, -0.95, -0.35, 3.5, 0.62), (1.45, 0.95, 1.05, -0.2, 3.7, 0.64), (-0.45, 2.0, -0.5, 0.55, 3.6, 0.6), (0.95, 2.1, 0.75, 0.5, 3.3, 0.56),
                               (-2.15, 1.35, -1.5, 0.0, 2.4, 0.48), (2.45, 1.5, 1.5, 0.1, 2.5, 0.48), (-1.95, -0.25, -1.2, -0.75, 1.9, 0.4), (2.2, -0.2, 1.15, -0.7, 1.8, 0.4), (-3.2, 0.7, -1.2, -0.3, 1.4, 0.34),
                               (3.35, 0.9, 1.1, -0.25, 1.5, 0.34), (0.55, 0.15, 0.25, -0.75, 2.1, 0.4), (-0.6, 0.1, -0.35, -0.7, 1.7, 0.36)):
        z = m.top(x, u)
        tip = (x + dx, u + dy, z + h * 0.92)
        shard(m, (x - dx * 0.2, u - dy * 0.2, z - 0.55), tip, r, rng.uniform(0.75, 1.0), 0.6)
        if h > 2.3:
            m.air.card(tip, (rng.random(), rng.random(), 0.5, 1.0))
        for _ in range(2 if h > 2.3 else 1):                         # luccichii, sulla faccia che guarda la camera
            t = rng.uniform(0.35, 0.95)
            m.air.card(Vector((x, u, z)).lerp(Vector(tip), t) + Vector((rng.uniform(-0.4, 0.4) * r, -r * 1.05, 0.25)), (rng.random(), rng.random(), 0.0, 1.0))
    flags(m, 10, moss=1.0, cover=1.0)
    kerb(m, 11, wide * 0.95, deep * 0.95, y, (0.5, 0.9), moss=1.0)
    cheeks(m, left, right, moss=1.0)
    for x, u, h, a in ((-4.35, -3.6, 1.5, -0.25), (-4.9, -2.7, 1.0, -0.4), (4.45, -3.5, 1.35, 0.3), (4.95, -2.4, 0.95, 0.42)):
        shard(m, (x, u, -0.15), (x + a * h, u - 0.15, h), 0.3, 0.9, 0.25)
    for i, (x, u) in enumerate(((-0.5, -2.9), (0.6, -3.6), (-0.3, -4.5), (0.4, -5.6))):          # il freddo che striscia fuori
        m.air.card((x, u, 0.16 + 0.03 * i), (i / 4, 0.5, 1.0, 1.0), lying=True)


# --- Il Senza Nome: nessun segno -----------------------------------------------------------------------------------------------------

def nameless(m):
    s, p = m.stone, m.props
    y = 0.5
    bank = lambda x, u: 0.78 * math.exp(-((math.hypot(x, u - y) - 4.75) / 0.62) ** 2) * (0.82 + 0.35 * lump((x * 0.9, u * 0.9, 0), 6.0)) * smooth(0.55, 1.5, math.hypot(x * 0.9, min(0.0, u + 1.5) * 0.0 + (3.0 if u > -2.5 else 0.0)))
    def hump(x, u):                              # basso e largo, già alto dietro l'architrave
        d = math.hypot(x / 3.35, (u - min(max(u, 0.9), 1.9)) / 2.5) * (1 + 0.05 * math.sin(math.atan2(u - 1.5, x) * 3))
        return max(0.0, (3.35 + 0.2 * lump((x * 0.8, u * 0.8, 0.0), 21.0)) * (1 - smooth(0.3, 1.0, d)))
    m.top = lambda x, u: max(bank(x, u), hump(x, u))
    dusk = lambda c: 1.0 - 0.35 * smooth(0.0, 0.4, lump((c.x * 1.2, c.y * 1.2, 0.0), 7.0))
    # l'argine, aperto davanti; dentro l'acqua nera
    rows = []
    for r in (3.7, 4.1, 4.5, 4.85, 5.3, 5.85):
        row = []
        for i in range(49):
            a = -math.pi / 2 + math.tau * i / 48
            k = r + 0.1 * math.sin(a * 4 + 1.0) + 0.06 * math.sin(a * 7)
            x, u = math.cos(a) * k, y + math.sin(a) * k
            row.append(Vector((x, u, (bank(x, u) if r < 5.8 else 0.0) + (0.02 if 3.8 < r < 5.8 else -0.04))))
        rows.append(row)
    s.grid(rows, lambda c, nn: (1.0, min(1.0, max(0.0, 0.4 + 0.3 * lump((c.x, c.y, 0), 2.0))), dusk(c) * (0.55 if c.z < 0.12 else 1.0)), flip=True)
    p.disc([(4.35, 0.055), (3.4, 0.06), (1.8, 0.06)], 36, plain(1.0, 0.75, 0.05), "water", wobble=0.03)
    p.bm.verts.ensure_lookup_table()
    for v in p.bm.verts:
        v.co.y += y
    # in mezzo, il poggio con la porta senza un segno
    inner = [(-2.0, -0.3), (-1.85, 0.05), (-1.7, 0.36)] + [(-1.5 + 3.0 * i / 10, 0.46 + 0.03 * math.sin(i / 10 * math.pi)) for i in range(11)] + [(1.7, 0.36), (1.85, 0.05), (2.0, -0.3)]
    turf(m, inner, 3.35, 2.85, 1.5, many=8, cover=dusk, tint=0.35, open_=0.7)
    smooth_ = dict(cuts=3, planes=5, bite=0.1, square=0.82, rough=0.015)
    s.crag((-1.45, 0.05, 1.45), (0.74, 0.95, 3.5), lean=(0.0, 0.05), tint=0.62, **smooth_)
    s.crag((1.45, 0.05, 1.45), (0.74, 0.95, 3.5), lean=(0.0, -0.05), tint=0.62, **smooth_)
    s.crag((0.0, 0.05, 3.4), (4.4, 1.15, 0.74), tint=0.7, **smooth_)
    for side in (-1, 1):                         # due battenti neri senza un segno; in mezzo, un filo di luce
        s.block((side * 0.6, 0.12, 1.56), (1.04, 0.22, 3.05), rot=side * 0.17, bevel=0.03, jitter=0.0, tint=0.0, light=0.3)
    s.grid([[Vector((x, 0.42, z)) for x in (-0.3, 0.3)] for z in (0.0, 1.5, 3.1)], plain(1.0, 0.5, 0.0), cut=1.0, raw=True)
    s.grid([[Vector((x, u, 0.24)) for x in (-1.3, 0.0, 1.3)] for u in (-0.55, 0.45)], plain(0.6, 0.5, 0.0))
    m.lamps += [(Vector((0.0, -0.2, 1.1)), 5.4, 1.3)]
    for k, (x, u, r) in enumerate(((0.1, -4.75, 0.72), (-0.18, -3.75, 0.62), (0.16, -2.85, 0.6), (-0.1, -1.95, 0.6), (0.06, -1.05, 0.66), (0.0, -0.3, 0.82))):
        slab(s, blunt(blob(x, u, r * 1.25, r * 0.62, 8, 0.1), 0.08), 0.27 + 0.012 * k, thick=0.3, light=1.0, tint=0.55, rim=0.0, bevel=0.06, sag=0.01)
    # le pietre attorno: tutte uguali, tutte chine verso la porta. Una manca.
    for i in range(11):
        a = -math.pi / 2 + math.tau * (i + 0.5) / 11
        if i in (0, 10) or i == 7:
            continue
        x, u = math.cos(a) * 4.85, y + math.sin(a) * 4.85
        tall = 3.3
        with mossy(s, 0.3, None, 0.6):
            s.crag((x, u, tall * 0.42), (1.0, 0.56, tall), rot=a + math.pi / 2, lean=(0.17, 0.0), tint=0.5, keep=SEEN + (BACK,), **smooth_)
    a = -math.pi / 2 + math.tau * 7.5 / 11
    x, u = math.cos(a) * 4.85, y + math.sin(a) * 4.85
    boulder(m, s, x + 0.5, u - 0.5, (0.8, 0.5, 0.35), sink=0.2, moss=0.2, z=bank(x, u))
    kerb(m, 10, 5.7, 5.6, y, (0.28, 0.5), moss=0.5)
    for side in (-1, 1):                         # dove il poggio entra nell'acqua
        for x, u, r in ((2.2, -0.35, 0.6), (2.65, 0.15, 0.5), (3.0, 0.7, 0.62), (3.3, 1.3, 0.5), (3.5, 1.95, 0.6)):
            boulder(m, s, side * (x + rng.uniform(-0.1, 0.1)), u + rng.uniform(-0.12, 0.12), (r * 1.2, r, r * 0.8), sink=0.25, moss=0.7, shape="crag" if r > 0.55 else "rock", z=0.05, cuts=2, planes=9, tint=0.4)
    for i in range(24):                          # canne morte sull'argine
        a = rng.uniform(0, math.tau)
        r = rng.choice((3.95, 5.35)) + rng.uniform(-0.2, 0.2)
        x, u = math.cos(a) * r, y + math.sin(a) * r
        if abs(x) > 1.2 or u > 0:
            tuft(m, x, u, 4, rng.uniform(0.4, 0.75), rng.uniform(0.1, 0.5), max(bank(x, u), 0.04))
    for i in range(7):                           # chi torna alla porta, uno dietro l'altro, e il suo riflesso (king_lights.gdshader)
        at = (0.0, -8.6 + 9.0 * i / 7, 0.9)
        m.air.card((at[0], at[1], 0.08), (i / 7, rng.random(), 1.0, 1.0), lying=True)
        m.air.card(at, (i / 7, rng.random(), 0.0, 1.0))


KINGS = {"hunter": hunter, "smith": smith, "frost": frost, "nameless": nameless}


def build(king):
    m = Mound(king)
    KINGS[king](m)
    for piece in (m.stone, m.props):
        piece.bm.verts.index_update()
    m.shade()
    return [piece.done(sharp=0.75, shade=0) for piece in (m.stone, m.props)] + [m.air.done("air_" + king)]
