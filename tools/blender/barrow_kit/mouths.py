"""Gli ingressi delle cripte (docs/dungeon.md → «Gli ingressi»): una scala che scende in una trincea scavata nel terreno vero e una porta
buia, diversa in ogni terra. Qui c'è solo quello che non è terreno: il rialzo e lo scavo li fa il gioco (CryptEntrance.shape_ground),
con le stesse misure scritte qui sotto (`GROUNDS`): cambiandone una si cambia anche nella scena.
Assi di Blender: si guarda verso +Y, quindi la camera del gioco sta a −Y e la scala scende allontanandosi. Origine a terra, sul filo dove
finisce la rampa più mezzo metro (la porta sta a Y_DOOR).
Colori dei vertici: R luce (0 = nero: il fondo del cunicolo), G tinta del blocco, B quello che ricopre (0 roccia, 0,5 terra, 1 zolle; negli arredi brace),
A quanto lo tocca il chiarore che viene da sotto (cotto qui)."""
from .core import *
from .dead import hand, links, shaft
from .props import QUARTER, antler, bone, plank_box, skull, spike, sword
from .relics import round_shield
from .shell import blunt, bend, inset, split

RISE, RUN, STEPS = 0.2, 0.42, 5      # larghi e bassi: la camera guarda la rampa quasi di taglio
Y_TOP, Y_LAND, Y_DOOR, Y_END = -1.6, 0.5, 1.2, 2.15
FLOOR = -RISE * STEPS
HEAD = 0.92                          # quota della testa della porta: la luce è larga 1,5 m e alta quasi due
PIT = {-1: -0.9, 0: -1.35, 1: -1.65, 2: -2.3}        # la terra sotto la scala, vertice per vertice (|x| ≤ 1): CryptEntrance.PIT
WIDE, NARROW = 1.5, 0.95             # mezza larghezza della trincea in cima e alla porta
GLOW_AT = Vector((0.0, 1.85, -0.6))

# terra → rialzo dietro la porta: raggio di lato, altezza, raggio in fondo, y del centro
GROUNDS = {
    "pine_forest": (4.2, 2.0, 4.0, 2.9),
    "stone_field": (3.7, 0.9, 3.4, 2.6),
    "dark_wood": (4.2, 1.5, 4.0, 2.9),
    "rock_gorge": (4.0, 0.9, 3.6, 3.0),
    "dead_forest": (3.6, 0.45, 3.4, 1.6),
    "iron_peaks": (4.2, 1.1, 3.8, 3.0),
}


def smooth(a, b, x):
    k = min(max((x - a) / (b - a), 0.0), 1.0)
    return k * k * (3 - 2 * k)


def half_width(y):
    return WIDE + (NARROW - WIDE) * smooth(Y_TOP, Y_DOOR, y)


def rim(side, y):
    """Il ciglio della trincea da un lato: mai dritto, e in cima si apre."""
    return half_width(y) + 0.26 * (1 - smooth(Y_TOP - 0.3, Y_TOP + 0.6, y)) + 0.06 * lump((side * 3.1, y * 1.4, 0.0), 8.0)


def bed(y):
    """Quota della scala a questa y (il filo delle pedate)."""
    return min(0.0, max(FLOOR, -RISE * math.ceil((y - Y_TOP) / RUN - 1e-6))) if y > Y_TOP else 0.0


def curve(points, n=None):
    """Linea morbida per i punti dati, in `n` tratti."""
    pts = [Vector(q) for q in points]
    last = len(pts) - 1
    n = n or last * 2
    out = []
    for i in range(n + 1):
        t = i / n * last
        k = min(int(t), last - 1)
        t -= k
        a, b, c, d = pts[max(k - 1, 0)], pts[k], pts[k + 1], pts[min(k + 2, last)]
        out.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return out


def blend(a, b, k):
    return tuple(u + (v - u) * k for u, v in zip(a, b))


def blob(x, y, rx, ry, k=7, rough=0.16, turn=None):
    """Contorno di una pietra piana, antiorario."""
    turn = rng.uniform(0, TAU) if turn is None else turn
    return [(x + math.cos(turn + (a + rng.uniform(-0.2, 0.2)) / k * TAU) * rx * rng.uniform(1 - rough, 1 + rough),
             y + math.sin(turn + (a + rng.uniform(-0.2, 0.2)) / k * TAU) * ry * rng.uniform(1 - rough, 1 + rough)) for a in range(k)]


class Timber(Piece):
    """Legno grosso (tronchi, radici) con un materiale di Godot che si ripete, colore nei vertici: qui `value` è proprio il colore."""

    def __init__(self, name, along=1.5, around=1.0, upright=False):
        super().__init__(name, 1.0)
        self.uv = self.bm.loops.layers.uv.new("UV")
        self.along, self.around, self.upright = along, around, upright      # metri di una ripetizione; `upright` = la vena corre in v

    def skin(self, rings, value, tips=(False, False)):
        """Pelle fra anelli chiusi di punti, dal primo all'ultimo; `tips` = tappo a ventaglio in fondo e in cima."""
        n = len(rings[0])
        tmp = bmesh.new()
        built = [[tmp.verts.new(q) for q in ring] for ring in rings]
        long = [0.0]
        for a, b in zip(rings, rings[1:]):
            long.append(long[-1] + (sum(a, Vector()) / n - sum(b, Vector()) / n).length)
        turn = max(1, round(max(sum((a - b).length for a, b in zip(r, r[1:] + r[:1])) for r in rings) / self.around))
        shift, uvs = rng.random(), []
        at = lambda j, k: (long[j] / self.along + shift, k / n * turn + shift * 3.7)
        for j in range(len(rings) - 1):
            for i in range(n):
                k = (i + 1) % n
                tmp.faces.new([built[j][i], built[j][k], built[j + 1][k], built[j + 1][i]])
                uvs.append([at(j, i), at(j, i + 1), at(j + 1, i + 1), at(j + 1, i)])
        for end, on in ((0, tips[0]), (len(rings) - 1, tips[1])):
            if on:
                c = tmp.verts.new(sum(rings[end], Vector()) / n)
                for i in range(n):
                    k = (i + 1) % n
                    tmp.faces.new([built[end][k], built[end][i], c] if end == 0 else [built[end][i], built[end][k], c])
                    uvs.append([at(end, i + 1), at(end, i), at(end, i + 0.5)] if end == 0 else [at(end, i), at(end, i + 1), at(end, i + 0.5)])
        if self.upright:
            uvs = [[(v, u) for u, v in face] for face in uvs]
        tmp.normal_update()
        self._add(tmp, value, uvs=uvs)
        tmp.free()

    def log(self, path, radii, sides=8, color=(1, 1, 1), tips=(False, False), bump=0.06, value=None):
        """Tronco o radice lungo una linea di punti."""
        path = [Vector(q) for q in path]
        rings, side = [], None
        seed = rng.uniform(0, 40)
        for i, q in enumerate(path):
            t = (path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]).normalized()
            if side is None:
                side = t.cross(UP if abs(t.z) < 0.9 else FRONT).normalized()
            side = (side - t * side.dot(t)).normalized()
            other = t.cross(side)
            r = radii[i] if isinstance(radii, (list, tuple)) else radii
            ring = []
            for k in range(sides):
                a = k / sides * TAU
                wave = 1 + bump * lump((math.cos(a) * 1.3, math.sin(a) * 1.3, i * 0.7), seed, 1.4)
                ring.append(q + (side * math.cos(a) + other * math.sin(a)) * r * wave)
            rings.append(ring)
        self.skin(rings, value or (lambda c, nn: color), tips)


    def trunk(self, points, thick, thin, sides=8, color=(0.8, 0.76, 0.72), n=None, tips=(False, False), moss=0.0, bump=0.1, dark=None):
        """Tronco o radice com'è in natura: storto, coi nodi, il muschio dove guarda in su. `dark(punto)` = quanta luce gli resta."""
        path = curve(points, n)
        last, seed = len(path) - 1, rng.uniform(0, 30)
        radii = [(thick + (thin - thick) * i / last) * (1 + 0.09 * math.sin(i * 1.9 + seed)) for i in range(last + 1)]

        def value(c, nn):
            green = moss * smooth(0.05, 0.75, nn.z) * smooth(-0.35, 0.35, lump(c, seed, 1.6))
            return blend(blend(color, MOSS, green), (0, 0, 0), 0.0 if dark is None else 1 - dark(c))

        self.log(path, radii, sides, tips=tips, bump=bump, value=value)

    def sheet(self, rows, value, flip=False):
        """Pelle aperta (il fianco di un ceppo cavo): righe dal basso in alto, ognuna da sinistra a destra, con la trama in metri veri."""
        tmp = bmesh.new()
        built = [[tmp.verts.new(q) for q in row] for row in rows]
        wide = [0.0]
        for i in range(len(rows[0]) - 1):
            wide.append(wide[-1] + sum((row[i + 1] - row[i]).length for row in rows) / len(rows))
        uvs = []
        for j in range(len(rows) - 1):
            for i in range(len(rows[0]) - 1):
                q = [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]
                if flip:
                    q.reverse()
                tmp.faces.new([built[b][a] for a, b in q])
                at = [(rows[b][a].z / self.along, wide[a] / self.around) for a, b in q]
                uvs.append([(v, u) for u, v in at] if self.upright else at)
        tmp.normal_update()
        self._add(tmp, value, uvs=uvs)
        tmp.free()


MOSS = (0.46, 0.52, 0.27)


class Mouth:
    """Un ingresso: la pietra (trama proiettata dallo shader), gli arredi (atlante) e dove serve il legno grosso, con un'ombra d'angolo sola."""

    def __init__(self, land, **timber):
        self.land = land
        self.stone = Piece("stone_" + land, 0.0)
        self.props = Piece("props_" + land, 0.0, atlas=True)
        self.wood = Timber("wood_" + land, **timber)
        self.fires = []                      # dove brucia il fuoco dei morti
        self.solids = []                     # cosa ferma chi cammina, oltre alla scala: x, y, raggio, altezza
        self.laid = self.stone.bm.faces.layers.int.new("laid")      # facce stese sul terreno: l'ombra cotta parte da sopra
        rng.seed(zlib.crc32(land.encode()))

    def hill(self, x, y):
        """Altezza del terreno attorno, senza lo scavo: la stessa formula di CryptEntrance."""
        wide, high, deep, middle = GROUNDS[self.land]
        return high * (1 - smooth(0.2, 1.0, math.hypot(x / wide, (y - middle) / deep)))

    def soil(self, x, y):
        """Quota della terra ai vertici da un metro, scavo compreso."""
        if abs(x) <= 1 and round(y) in PIT:
            return PIT[round(y)]
        return self.hill(x, y)

    def lie(self, x, y):
        """Quota della terra in un punto qualsiasi, come la disegna il gioco: vertici da un metro e la diagonale di ogni casella."""
        x0, y0 = math.floor(x), math.floor(y)
        u, v = x - x0, y - y0
        a, b, c, d = self.soil(x0, y0), self.soil(x0 + 1, y0), self.soil(x0, y0 + 1), self.soil(x0 + 1, y0 + 1)
        return a + (b - a) * u + (c - a) * v if u + v <= 1 else d + (c - d) * (1 - u) + (b - d) * (1 - v)

    def ground(self, size=8):
        """La terra attorno come facce: per l'ombra cotta e per l'anteprima."""
        out = bmesh.new()
        grid = [[out.verts.new((x, y, self.soil(x, y))) for x in range(-size, size + 1)] for y in range(-size, size + 1)]
        for a, b in zip(grid, grid[1:]):
            for i in range(size * 2):
                # la diagonale del terreno del gioco va da (0,0) a (1,1) in x e z, e z è −y
                out.faces.new([a[i], a[i + 1], b[i]])
                out.faces.new([a[i + 1], b[i + 1], b[i]])
        return out

    def shade(self, strength=1.1, reach=0.7, rays=30, props=0.9):
        world = self.ground()
        for piece in (self.stone, self.props, self.wood):
            piece.bm.verts.ensure_lookup_table()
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
        for piece, power in ((self.stone, strength), (self.props, props), (self.wood, props)):
            done = {}
            for v in piece.bm.verts:
                v.normal_update()
            for f in piece.bm.faces:
                for loop in f.loops:
                    n = (f.normal + loop.vert.normal * 0.6).normalized()
                    key = (loop.vert.index, round(n.x, 1), round(n.y, 1), round(n.z, 1))
                    if key not in done:
                        m = n.to_track_quat("Z", "Y").to_matrix()
                        start = loop.vert.co + n * 0.015
                        if piece is self.stone and f[self.laid]:
                            start.z = max(start.z, self.lie(start.x, start.y) + 0.04)
                        shut = 0.0
                        for d in dirs:
                            hit = tree.ray_cast(start, m @ d, reach)
                            if hit[0] is not None:
                                shut += 1 - hit[3] / reach
                        done[key] = (max(0.0, 1 - shut / rays * power), self._glow(tree, start, n))
                    c = loop[piece.color]
                    lit, glow = done[key]
                    if piece is self.wood:             # qui i tre canali sono il colore
                        loop[piece.color] = (c[0] * lit, c[1] * lit, c[2] * lit, 1.0)
                        continue
                    loop[piece.color] = (c[0] if f.tag else c[0] * lit, c[1], c[2], c[3] if f.tag else max(c[3], glow))

    @staticmethod
    def _glow(tree, at, n):
        """Il chiarore freddo che sale dal cunicolo."""
        to = GLOW_AT - at
        far = to.length
        if far > 3.6:
            return 0.0
        to.normalize()
        face = max(0.0, n.dot(to))
        if face <= 0.0:
            return 0.0
        hit = tree.ray_cast(at, to, far - 0.05)
        if hit[0] is not None:
            return 0.0
        return min(0.8, 0.7 * (0.3 + 0.7 * face) / (0.6 + far * far * 0.7) * (1 - smooth(2.4, 3.6, far)))

    def done(self, sharp=0.9):
        for piece in (self.stone, self.props, self.wood):
            piece.bm.verts.index_update()
        self.shade()
        return [piece.done(sharp=sharp, shade=0) for piece in (self.stone, self.props, self.wood) if len(piece.bm.faces)]


class moved:
    """Quello che si aggiunge a `piece` qui dentro si sposta tutto insieme con `matrix`, poi con `warp(punto)`."""

    def __init__(self, piece, matrix, warp=None):
        self.piece, self.matrix, self.warp = piece, matrix, warp

    def __enter__(self):
        self.first = len(self.piece.bm.verts)
        return self.piece

    def __exit__(self, *_):
        self.piece.bm.verts.ensure_lookup_table()
        new = self.piece.bm.verts[self.first:]
        for v in new:
            v.co = self.matrix @ v.co
            if self.warp:
                v.co = self.warp(v.co)
        flips = self.matrix.determinant() < 0
        for f in {f for v in new for f in v.link_faces}:
            if flips:
                f.normal_flip()
            f.normal_update()


class mossy:
    """Quello che si aggiunge a `piece` qui dentro prende muschio o terra (il canale B) dove guarda in su e al piede, a quota `foot`."""

    def __init__(self, piece, amount=0.8, foot=None, low=0.3):
        self.piece, self.amount, self.foot, self.low = piece, amount, foot, low

    def __enter__(self):
        self.first = len(self.piece.bm.faces)
        return self.piece

    def __exit__(self, *_):
        bm = self.piece.bm
        bm.faces.ensure_lookup_table()
        new = bm.faces[self.first:]
        for v in {v for f in new for v in f.verts}:
            v.normal_update()
        seed = rng.uniform(0, 30)
        for f in new:
            for loop in f.loops:
                q, c = loop.vert.co, loop[self.piece.color]
                over = self.amount * smooth(self.low, 0.95, loop.vert.normal.z) * (0.72 + 0.5 * lump(q, seed, 1.4))
                if self.foot is not None:
                    over = max(over, 0.5 * (1 - smooth(0.0, 0.14, q.z - self.foot)))
                loop[self.piece.color] = (c[0], c[1], min(1.0, max(c[2], over)), c[3])


# --- quello che c'è in tutte ---------------------------------------------------------------------------------------------------

def slab(p, outline, top, thick=0.14, **kw):
    """Lastra calpestata a una quota qualsiasi."""
    with moved(p, Matrix.Translation((0, 0, top))):
        p.flag(outline, 0.0, foot=-thick, **kw)


def lip(k):
    """Il ciglio di un gradino: gira e non è mai lo stesso."""
    return lambda x: 0.07 * math.cos(x * 1.5) - 0.045 + 0.05 * lump((x * 1.2, k * 3.3, 0.0), 4.0)


def descent(p, light=1.0, tint=None):
    """Oltre la porta i gradini si perdono nel nero."""
    for k in range(1, 5):
        y0 = Y_DOOR + 0.2 + 0.2 * (k - 1)
        slab(p, blunt([(-0.9, y0 - 0.04), (0.9, y0 - 0.04), (0.9, y0 + 0.22), (0.2, y0 + 0.25), (-0.9, y0 + 0.2)], 0.03), FLOOR - RISE * 0.8 * k,
             light=light * max(0.0, 0.42 - 0.13 * k), tint=tint, rim=0.0)


def steps(p, light=1.0, cover=0.3, tint=None, sag=0.014):
    """La rampa di pietra: ogni gradino in due o tre pezzi mai uguali, col ciglio che gira, più buio via via che scende; poi il pianerottolo."""
    rows = [(Y_TOP + RUN * (k - 1), Y_TOP + RUN * k, -RISE * k, k) for k in range(1, STEPS)] + [(Y_LAND - RUN, Y_DOOR - 0.12, FLOOR, STEPS), (Y_DOOR - 0.14, Y_DOOR + 0.24, FLOOR + 0.03, STEPS + 1)]
    for y0, y1, z, k in rows:
        w = max(rim(-1, (y0 + y1) / 2), rim(1, (y0 + y1) / 2)) + 0.08
        edge = lip(k)
        cuts = sorted(rng.uniform(-0.62, 0.62) * w for _ in range(1 if k % 3 == 1 else 2))
        joints = [(-w, -w)] + [(c + d, c - d) for c in cuts for d in (rng.uniform(-0.09, 0.09),)] + [(w, w)]
        for (a0, a1), (b0, b1) in zip(joints, joints[1:]):
            if b0 - a0 < 0.24 or b1 - a1 < 0.24:
                continue
            g = 0.014
            near = [(a0 + g + (b0 - a0 - 2 * g) * t, y0 - 0.1) for t in (0, 0.5, 1)]
            far = [(x, y1 + edge(x) + rng.uniform(-0.02, 0.02)) for t in (0, 0.35, 0.7, 1) for x in (b1 - g + (a1 - b1 + 2 * g) * t,)]
            slab(p, blunt(near + far, 0.06), z + rng.uniform(-0.018, 0.014), light=light * (1 - 0.04 * k), tint=tint, sag=sag, bevel=0.03, rim=cover,
                 tilt=(rng.uniform(-0.03, 0.03), rng.uniform(-0.04, 0.02)))
    descent(p, light, tint)


def earthen(p, light=1.0, tint=0.6, cover=0.52):
    """La rampa di terra battuta: pedate consumate in mezzo, col ciglio tondo."""
    rows, n = [], 8
    levels = [(Y_TOP - 0.55, 0.015, 0), (Y_TOP - 0.05, 0.015, 0)]
    for k in range(1, STEPS + 1):
        levels += [(Y_TOP + RUN * (k - 1) + 0.03, -RISE * k + 0.01, k), ((Y_TOP + RUN * k if k < STEPS else Y_DOOR + 0.25) - 0.05, -RISE * k, k)]
    for y, z, k in levels:
        w = max(rim(-1, y), rim(1, y)) + 0.12
        edge = lip(k)
        rows.append([Vector((x, y + edge(x), z - 0.03 * (1 - (x / w) ** 2) + 0.012 * lump((x, y, 0), 3.0, 3.0))) for x in (-w + 2 * w * i / n for i in range(n + 1))])
    p.grid(rows, lambda c, nn: (light * (1 + 0.2 * min(0.0, c.z)), tint, cover))
    descent(p, light, tint)


def treadstones(p, light=1.0, cover=0.36, tint=None):
    """Pietre piane affondate nelle pedate di terra, una o due per gradino."""
    for k in range(1, STEPS + 1):
        y = Y_TOP + RUN * (k - 0.5) + (0.05 if k < STEPS else 0.12)
        for x in ((-0.5, 0.42) if k % 2 else (rng.uniform(-0.2, 0.25),)):
            x += rng.uniform(-0.14, 0.14)
            slab(p, blunt(blob(x, y, rng.uniform(0.26, 0.4), rng.uniform(0.13, 0.17)), 0.04), -RISE * k + rng.uniform(0.012, 0.028), thick=0.07, light=light * (1 - 0.035 * k),
                 tint=tint, rim=cover, sag=0.006, tilt=(rng.uniform(-0.05, 0.05), rng.uniform(-0.04, 0.04)))


def hollow(p, outline, light=0.45, y0=Y_DOOR, y1=Y_END):
    """Il buio dentro la porta, con la forma dell'apertura (dal piede sinistro, sopra, al piede destro): in mezzo metro è nero."""
    fade = lambda c, n: (light * max(0.0, 1 - (c.y - y0) / 0.65) ** 1.5, 0.4, 0.1)
    p.grid([[Vector((x, y0 + (y1 - y0) * j / 4, z)) for x, z in outline] for j in range(5)], fade, flip=True)
    p.grid([[Vector((x, y1, FLOOR - 1.3)) for x, _ in outline], [Vector((x, y1, z)) for x, z in outline]], plain(0.0, 0.0), raw=True)


def trodden(m, x, y):
    """Quanto la terra lì è calpestata, da 0 (il suolo del rialzo) a 1 (il sentiero): la formula di CryptEntrance._tread."""
    z = -y
    stir = 0.35 * math.sin(x * 2.7 + z * 1.3) + 0.25 * math.sin(z * 3.1 - x * 0.8)
    way = (1 - smooth(0.9, 2.1, abs(x - 0.5 * math.sin(z * 0.8 - 1.6)) + stir)) * (1 - smooth(4, 8, z + stir)) if z > 0 else 0.0
    ring = 1 - smooth(1.4, 2.8, math.hypot(x, max(abs(z - 0.8) - 1.2, 0.0)) + stir)
    return smooth(-0.35, 0.35, max(way, ring) - smooth(0.02, 0.25, m.hill(x, y) / GROUNDS[m.land][1] + stir * 0.1))


def spoil(m, high=0.4, out=0.55, wide=0.4, y1=2.6):
    """Terra scavata buttata sui bordi: argini molli, mai uguali, da dare a `mantle` come `roof`."""
    def top(x, y):
        side = 1 if x > 0 else -1
        far = abs(x) - rim(side, min(y, Y_DOOR)) - out
        lumps = 0.62 + 0.55 * lump((y * 1.5, side * 2.0, 0.0), 3.0) + 0.22 * lump((x * 2.6, y * 2.6, 0.0), 6.0)
        return m.hill(x, y) + high * math.exp(-(far / wide) ** 2) * max(0.05, lumps) * smooth(Y_TOP - 1.0, Y_TOP + 0.2, y) * (1 - smooth(y1 - 0.9, y1, y))
    return top


def mantle(m, p, roof=None, brow=None, wide=1.62, lift=0.05, light=0.95, tint=0.45, cover=1.0, reach=(2.85, 3.2), many=7):
    """La terra attorno alla trincea, in un pezzo solo: parte dal ciglio, gira sopra la porta e finisce nel prato con un orlo mosso. Copre il
    taglio del terreno e un metro in più: lì le sue normali sono piegate dallo scavo, e farebbero una fascia nera.
    `roof(x, y)` = quello che sta sopra la porta (zolle), dove è più alto del rialzo; `brow(x)` = y del suo orlo davanti. Ritorna l'orlo sopra
    la porta e i due cigli, da sinistra: ci pende l'erba."""
    roof = roof or (lambda x, y: -9.0)
    brow = brow or (lambda x: Y_DOOR - 0.12)
    given = cover if callable(cover) else lambda c, k=cover: k

    def cover(c):                      # dove passa il sentiero la terra è nuda, come nel terreno lì accanto
        t = trodden(m, c.x, c.y)
        return min(given(c), 1 - 0.64 * t if t < 0.5 else 0.86 - 0.36 * t)

    sides, arch = 9, 12

    def top(x, y, k):
        base = m.hill(x, y) + (lift + 0.03 * lump((x * 1.7, y * 1.7, 0), 5.0, 1.3)) * (1 - smooth(0.55, 1.0, k)) - 0.025 * smooth(0.7, 1.0, k)
        over = roof(x, y)
        return max(base, over) + 0.09 * max(0.0, 1 - abs(base - over) / 0.3) ** 2         # si fondono, senza spigolo

    def outer(side, y):                # davanti l'orlo gira e torna al ciglio, senza angoli
        u = min(1.0, max(0.0, (y - Y_TOP + 0.85) / 1.9))
        near = rim(side, y) + 0.1
        return Vector((side * (near + (reach[0] - near) * math.sqrt(1 - (1 - u) ** 2)), y - 0.1 * u))

    line = []                          # ciglio e, di fronte, dove finisce
    for j in range(sides):
        y = Y_TOP - 0.85 + (Y_DOOR - 0.3 - Y_TOP + 0.85) * (j / (sides - 1)) ** 1.25
        line.append((Vector((-rim(-1, y) - 0.02, y)), outer(-1, y)))
    for i in range(arch + 1):
        x = -wide + 2 * wide * i / arch
        a = math.pi * (1 - i / arch)
        line.append((Vector((x, brow(x))), Vector((reach[0] * math.cos(a), 1.0 + reach[1] * math.sin(a)))))
    for j in reversed(range(sides)):
        y = Y_TOP - 0.85 + (Y_DOOR - 0.3 - Y_TOP + 0.85) * (j / (sides - 1)) ** 1.25
        line.append((Vector((rim(1, y) + 0.02, y)), outer(1, y)))
    rows = []
    for r in range(many + 1):
        k = r / many
        row = []
        for i, (a, b) in enumerate(line):
            wild = 1 + 0.09 * lump((b.x, b.y, i * 0.4), 2.0, 0.9)
            q = a.lerp(Vector((b.x * wild, b.y * wild)), k ** 1.15)
            row.append(Vector((q.x, q.y, top(q.x, q.y, k))))
        rows.append(row)
    first = len(p.bm.faces)
    bare = {tuple(q) for q in rows[0][:sides] + rows[0][sides + arch + 1:]}                      # sul ciglio della scala l'erba non tiene: terra
    p.grid(rows, lambda c, nn: (light, min(1.0, max(0.0, tint + 0.35 * lump((c.x, c.y, 0), 1.0, 0.8))), min(0.55, cover(c)) if tuple(c) in bare else cover(c)))
    p.bm.faces.ensure_lookup_table()
    for f in p.bm.faces[first:]:
        f[m.laid] = 1
    return rows[0][sides:sides + arch + 1], rows[0][:sides], rows[0][sides + arch + 1:]


def fringe(m, line, way, n, long=0.2, tint=(0.35, 0.9), wide=0.03, back=0.05):
    """L'erba che pende da un orlo: ciuffi corti di nastri che scavalcano e ricadono verso `way` (vettore o funzione del punto)."""
    p = m.stone
    for _ in range(n):
        k = rng.random() * (len(line) - 1)
        i = int(k)
        at = line[i].lerp(line[i + 1], k - i)
        out = (way(at) if callable(way) else Vector(way)).normalized()
        across = Vector((-out.y, out.x, 0)).normalized()
        h = long * rng.uniform(0.55, 1.35)
        lean = rng.uniform(-0.5, 0.5)
        a = at - out * back * rng.uniform(0.2, 1.4) + UP * 0.012
        b = at + out * h * 0.3 + across * lean * h * 0.4 + UP * 0.045
        c = at + out * h * rng.uniform(0.35, 0.6) + across * lean * h - UP * h * rng.uniform(0.5, 1.0)
        w = wide * rng.uniform(0.7, 1.3)
        p.grid([[a - across * w, a + across * w], [b - across * w * 0.8, b + across * w * 0.8], [c - across * w * 0.12, c + across * w * 0.12]],
               plain(1.0, rng.uniform(*tint), 1.0), flip=out.y < -0.5 or abs(out.x) > 0.5)


def tuft(m, x, y, n=5, tall=0.3, tint=0.6, z=None):
    """Fili d'erba che spuntano da terra e ricadono in fuori."""
    p = m.stone
    z = m.hill(x, y) if z is None else z
    for i in range(n):
        a = rng.uniform(0, TAU)
        h = tall * rng.uniform(0.6, 1.2)
        d = Vector((math.cos(a), math.sin(a), 0))
        side = Vector((-d.y, d.x, 0)) * 0.022
        pts = [Vector((x, y, z - 0.03)), Vector((x, y, z)) + d * h * 0.35 + UP * h * 0.75, Vector((x, y, z)) + d * h * 0.9 + UP * h * 0.7]
        for turned in (False, True):
            p.grid([[q - side * (1 - k * 0.45), q + side * (1 - k * 0.45)] for k, q in enumerate(pts)], plain(0.95, tint, 1.0), flip=turned)


def dry_walls(m, p, lift=0.12, size=0.17, light=1.0, cover=(0, 0, 0.25), base=FLOOR - 0.15, stick=0.0):
    """I fianchi della trincea a secco: pietre spaccate, un po' inclinate in fuori, che seguono il ciglio e salgono col rialzo. `stick` =
    quanto sporge qualcuna."""
    for side in (-1, 1):
        front, back = Vector((side * WIDE, Y_TOP - 0.3, 0)), Vector((side * NARROW, Y_DOOR, 0))
        length = (back - front).length
        along = (back - front).normalized()
        start, way = (front, along) if side < 0 else (back, -along)
        inward = Vector((-side, 0, 0)) - along * along.dot(Vector((-side, 0, 0)))
        inward.normalize()
        turn = Matrix(((way.x, -inward.x, 0, start.x), (way.y, -inward.y, 0, start.y), (0, 0, 1, 0), (0, 0, 0, 1)))
        straight = lambda y: WIDE + (NARROW - WIDE) * (y - front.y) / (back.y - front.y)

        def low(u):
            y = (start + way * u).y
            return max(base, min(-0.02, -(y - Y_TOP) / RUN * RISE) - 0.12)

        def high(u):
            q = start + way * u
            return m.hill(max(abs(q.x), 1.2) + 0.4, q.y) + lift + 0.06 * lump((q.y * 2.3, side, 0), 3.0)

        n = 8
        poly = [(length * i / n, low(length * i / n)) for i in range(n + 1)] + [(length * i / n, high(length * i / n)) for i in range(n, -1, -1)]
        area = sum(abs(high(length * (i + 0.5) / n) - low(length * (i + 0.5) / n)) * length / n for i in range(n))
        batter = Matrix(((1, 0, 0, 0), (0, 1, 0.16, 0), (0, 0, 1, 0), (0, 0, 0, 1)))        # più in alto, più in fuori
        with moved(p, turn @ batter, lambda q: q + Vector((side * (rim(side, q.y) - straight(q.y)), 0, 0))):
            for piece in split(poly, max(4, round(area / size)), 0.32, 0.3, wide=1.4):
                chip(p, blunt(bend(piece), 0.11), rng.random(), rng.choice(cover), light, out=stick * rng.random() ** 2)
            rows = [[Vector((length * i / n, 0.06, low(length * i / n) - 0.1)) for i in range(n + 1)], [Vector((length * i / n, 0.06, high(length * i / n))) for i in range(n + 1)]]
            p.grid(rows, plain(0.4 * light, 0.3, 0.9))


def earth_walls(m, p, light=0.9, tint=0.4, cover=0.52, lift=0.06):
    """I fianchi della trincea di terra nuda, a gobbe."""
    for side in (-1, 1):
        rows, n, high = [], 9, 5
        for j in range(high + 1):
            row = []
            for i in range(n + 1):
                y = Y_TOP - 0.4 + (Y_DOOR + 0.1 - Y_TOP + 0.4) * i / n
                z0, z1 = bed(y) - 0.12, m.hill(rim(side, y) + 0.1, y) + lift
                t = j / high
                bulge = 0.07 * lump((y * 2.2, t * 2.5, side * 2.0), 7.0) + 0.05 * math.sin(t * math.pi)
                row.append(Vector((side * (rim(side, y) - 0.06 + 0.12 * t - bulge * (0 if j == high else 1)), y, z0 + (z1 - z0) * t)))
            rows.append(row)
        p.grid(rows, lambda c, nn: (light, tint, cover), flip=side > 0)


def chip(p, poly, tint, cover=0.0, light=1.0, out=0.0, bevel=0.06):
    """Una pietra di muro: contorno (x, z) antiorario visto da −Y, faccia bombata sul filo y = −out."""
    n = len(poly)
    if n < 3:
        return
    cx, cz = sum(q[0] for q in poly) / n, sum(q[1] for q in poly) / n
    reach = min(math.dist(q, (cx, cz)) for q in poly)
    edge = min(bevel, reach * 0.4)
    tmp = bmesh.new()
    low = [tmp.verts.new((u, 0.05, v)) for u, v in poly]
    top = []
    for u, v in poly:
        k = 1 - edge / max(math.dist((u, v), (cx, cz)), 0.08)
        top.append(tmp.verts.new((cx + (u - cx) * k, -out + rng.uniform(-0.02, 0.015), cz + (v - cz) * k)))
    mid = tmp.verts.new((cx, -out - rng.uniform(0.03, 0.07), cz))
    for i in range(n):
        j = (i + 1) % n
        tmp.faces.new([low[i], low[j], top[j], top[i]])
        tmp.faces.new([top[i], top[j], mid])
    deep = {tuple(v.co) for v in low}
    p._add(tmp, lambda c, nn: ((0.6 if tuple(c) in deep else 1.0) * light, tint, max(cover, 0.6) if tuple(c) in deep else cover))
    tmp.free()


def boulder(m, p, x, y, size, sink=0.3, moss=0.7, shape="rock", lean=(0.0, 0.0), rot=None, tint=None, light=1.0, z=None, planes=9, cuts=2, soil=0.0):
    """Un masso mezzo sepolto: terra al piede, e sopra quello che ci cresce. Con `soil` 0,5 è lui stesso un mucchio di terra."""
    s = size if isinstance(size, tuple) else (size * rng.uniform(0.95, 1.35), size * rng.uniform(0.8, 1.05), size * rng.uniform(0.6, 0.85))
    base = m.hill(x, y) if z is None else z
    rot = rng.uniform(-0.8, 0.8) if rot is None else rot
    at = (x, y, base + s[2] * (0.5 - sink))
    with mossy(p, moss, base):
        if shape == "rock":
            p.rock(at, s, cuts=cuts, rough=0.17, square=0.18, rot=rot, tint=rng.random() if tint is None else tint, keep=SEEN + (BACK,), light=light, earth=soil)
        else:
            p.crag(at, s, rot=rot, lean=lean, cuts=cuts, planes=planes, tint=rng.random() if tint is None else tint, keep=SEEN + (BACK,), light=light, earth=soil)


def apron(p, at=(0.0, -2.25), size=(1.45, 0.55), n=7, cover=0.36, light=0.95, tint=None, thick=0.1, top=0.03):
    """Le pietre piane in cima alla scala: una chiazza di lastre rotte, non una soglia squadrata."""
    edge = [(at[0] + math.cos(a) * size[0] * (1 + 0.13 * lump((a, 0, 0), 9.0, 1.4)), at[1] + math.sin(a) * size[1] * (1 + 0.16 * lump((a, 2, 0), 9.0, 1.4)))
            for a in (i / 14 * TAU for i in range(14))]
    for poly in split(edge, n, 0.6, 0.34, wide=1.25):
        c = Vector((sum(q[0] for q in poly) / len(poly), sum(q[1] for q in poly) / len(poly)))
        if area_of(poly) < 0.05:
            continue
        slab(p, blunt(bend(inset(poly, rng.uniform(0.012, 0.035))), 0.07), top + rng.uniform(-0.012, 0.022), thick=thick, light=light, tint=tint, sag=0.012, rim=cover,
             tilt=(rng.uniform(-0.035, 0.035), rng.uniform(-0.04, 0.03)))


def area_of(poly):
    return abs(sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(poly, poly[1:] + poly[:1]))) / 2


def trail(p, n=5, y0=-2.95, far=-4.6, cover=0.36, light=0.95):
    """Qualche pietra piana verso chi arriva, sempre più rada."""
    for i in range(n):
        y = y0 + (far - y0) * ((i + rng.uniform(0.2, 0.8)) / n) ** 1.2
        r = rng.uniform(0.16, 0.34) * (1 - 0.35 * i / n)
        slab(p, blunt(blob(0.55 * math.sin(y * 1.1) + rng.uniform(-0.3, 0.3), y, r * 1.25, r, rng.randint(6, 8)), 0.05), 0.022, thick=0.08, light=light, rim=min(1.0, cover * 1.3), sag=0.005,
             tilt=(rng.uniform(-0.04, 0.04), rng.uniform(-0.04, 0.04)))


def scatter(m, p, n, near, far, size=(0.1, 0.3), moss=0.5, front=0.0, **kw):
    """Sassi sparsi attorno, fuori dalla scala e dal sentiero."""
    k = 0
    while k < n:
        a, r = rng.uniform(0, TAU), rng.uniform(near, far)
        x, y = math.cos(a) * r, 0.6 + math.sin(a) * r
        if abs(x) < 1.9 and y < 3.0 or y < Y_TOP - 2.2 + front:
            continue
        s = rng.uniform(*size)
        boulder(m, p, x, y, (s * 1.35, s, s * 0.8), sink=0.25, moss=moss, cuts=1, **kw)
        k += 1


def bowl(m, x, y, z, r=0.2, stand="stump"):
    """La coppa del fuoco dei morti, su un ceppo storto o su una pietra. Segna dove va la fiamma."""
    p = m.props
    base = m.hill(x, y)
    if stand == "stump":
        m.wood.trunk([(x, y, base - 0.15), (x + 0.03, y + 0.02, base + z * 0.5), (x, y, base + z)], r * 1.25, r * 0.86, 8, (0.72, 0.68, 0.64), moss=0.6, bump=0.16)
        p.lathe([(r * 0.86, 0.0), (0.001, 0.012)], 8, plain(0.8, 0.35), at=(x, y, base + z), mat="wax")
    else:
        with mossy(m.stone, 0.4, base):
            m.stone.crag((x, y, base + z / 2 - 0.1), (r * 2.6, r * 2.3, z + 0.24), rot=rng.uniform(-0.4, 0.4), cuts=2, planes=9, keep=SEEN + (BACK,), tint=rng.random())
    top = base + z + 0.015
    p.lathe([(r * 0.42, 0.0), (r * 0.5, 0.03), (r * 0.98, 0.12), (r * 1.04, 0.155), (r * 0.9, 0.15), (r * 0.6, 0.09), (0.001, 0.075)], 10,
            lambda c, n: (0.55 if n.z > 0.4 and c.z < top + 0.13 else 1.0, 0.75, 0.0), at=(x, y, top), mat="bronze", wobble=0.03)
    m.fires.append((x, y, top + 0.12))


def cap(p, x, y, z, s, tilt=0.0):
    """Un fungo dal cappello rosso."""
    mat = place((x, y, z), rx=tilt, rz=rng.uniform(0, 3), s=s)
    p.lathe([(0.035, -0.03), (0.026, 0.05), (0.024, 0.1)], 5, plain(0.95, 0.8), mat="wax", matrix=mat)
    p.lathe([(0.03, 0.09), (0.1, 0.085), (0.085, 0.13), (0.04, 0.16), (0.001, 0.168)], 7, plain(1.0, 0.95), mat="cap", matrix=mat)


def beast_head(p, at, turn, s=1.0, mat="old_oak", tint=0.95):
    """Testa di drago intagliata in cima a un tronco: collo a S, muso aperto, orecchio e ricciolo. Guarda −Y prima di `turn`."""
    m = place(at, rz=turn, s=s)
    neck = [m @ Vector(q) for q in ((0, 0.02, -0.1), (0, 0.05, 0.14), (0, 0.0, 0.34), (0, -0.13, 0.45), (0, -0.3, 0.43), (0, -0.46, 0.36))]
    p.tube(neck, [0.12 * s, 0.105 * s, 0.1 * s, 0.1 * s, 0.07 * s, 0.035 * s], 6, plain(1.0, tint), mat=mat)
    p.tube([m @ Vector(q) for q in ((0, -0.13, 0.34), (0, -0.27, 0.29), (0, -0.38, 0.23))], [0.05 * s, 0.038 * s, 0.012 * s], 4, plain(0.7, tint * 0.8), mat=mat)
    for k in (-1, 1):
        p.tube([m @ Vector(q) for q in ((k * 0.05, -0.06, 0.52), (k * 0.09, 0.08, 0.62), (k * 0.07, 0.2, 0.6))], [0.035 * s, 0.028 * s, 0.005 * s], 4, plain(1.0, tint * 0.7), mat=mat)
        p.lathe([(0.026, 0.0), (0.001, 0.02)], 5, plain(1.0, 1.0), mat="bronze", matrix=m @ place((k * 0.085, -0.17, 0.485), ry=k * QUARTER))
    crest_ = [m @ Vector(q) for q in ((0, 0.11, 0.1), (0, 0.13, 0.3), (0, 0.06, 0.5), (0, -0.05, 0.58))]
    p.tube(crest_, [0.02 * s, 0.045 * s, 0.045 * s, 0.01 * s], 4, plain(1.0, tint * 0.6), mat=mat, flat=0.4)


# --- Bosco di pini: la casa del morto, di zolle e tronchi storti -------------------------------------------------------------------

def pine_forest(m):
    s, p, w = m.stone, m.props, m.wood
    grey, warm, dim = (0.8, 0.76, 0.72), (0.95, 0.86, 0.76), (0.55, 0.5, 0.46)
    # la scala: terra battuta, rami storti a tenere i gradini, pietre affondate
    earthen(s)
    treadstones(s)
    for k in (0, 2, 3, 5):
        y, z, edge = Y_TOP + RUN * k, -RISE * k - 0.045, lip(k)
        skew = rng.uniform(-0.05, 0.05)
        r = rng.uniform(0.062, 0.088)
        pts = [(x, y + edge(max(-1.2, min(1.2, x))) + skew * x + rng.uniform(-0.012, 0.012), z + rng.uniform(-0.012, 0.014) + (0.05 if abs(x) > 1 else 0))
               for x in (-rim(-1, y) - 0.12, -0.5, 0.35, rim(1, y) + 0.12)]
        w.trunk(pts if k % 2 else pts[::-1], r, r * 0.78, 7, [warm, grey, (0.86, 0.8, 0.72)][k % 3], n=6, moss=0.35)
    hollow(s, [(-0.84, -2.2), (-0.88, -0.3), (-0.84, 0.35), (-0.74, 0.85), (-0.3, 1.04), (0.25, 1.06), (0.72, 0.88), (0.82, 0.3), (0.87, -0.4), (0.84, -2.2)])
    # il manto: dal prato sale sul tetto e scavalca l'arco dei tronchi
    roof = lambda x, y: (0.9 + 1.42 * (1 - (abs(x) / 1.74) ** 1.8) + 0.06 * lump((x * 1.6, y * 1.6, 0), 3.0, 1.3) - 0.17 * max(0.0, y - 1.7) ** 1.45) if abs(x) < 1.74 and y > 0.4 else -9.0
    brow = lambda x: 0.86 - 0.2 * (abs(x) / 1.62) ** 2 + 0.05 * lump((x * 2.2, 0, 0), 6.0)
    arch, left, right = mantle(m, s, roof, brow)
    under = [q + Vector((0, 0.05, -0.2 - 0.05 * lump((q.x * 3, 0, 0), 2.0))) for q in arch]
    s.grid([under, [q + Vector((0, -0.035, -0.09)) for q in arch], arch], plain(0.72, 0.25, 1.0))        # lo spessore delle zolle
    fringe(m, [q + Vector((0, -0.02, 0)) for q in arch], (0, -1, 0), 62, 0.24)
    fringe(m, left, (1, 0, 0), 34, 0.2)
    fringe(m, right, (-1, 0, 0), 34, 0.2)
    # i fianchi: tronchi stesi uno sull'altro, storti e di misure diverse, che seguono il ciglio
    for side in (-1, 1):
        for i, (y0, z) in enumerate(((-1.75, -0.02), (-1.5, -0.28), (-1.05, -0.53), (-0.5, -0.8), (0.05, -1.04), (-0.95, 0.24), (0.05, 0.5), (0.45, 0.78))):
            r = rng.uniform(0.11, 0.165)
            y0 += rng.uniform(-0.12, 0.12)
            sway = rng.uniform(-0.05, 0.05)
            pts = []
            for t in (0.0, 0.33, 0.66, 1.0):
                y = y0 + (Y_DOOR + 0.12 - y0) * t
                pts.append((side * (rim(side, y) + r * 0.75 + max(0.0, z) * 0.1 + rng.uniform(-0.025, 0.03)), y, z + sway * math.sin(t * math.pi) + rng.uniform(-0.02, 0.02)))
            w.trunk(pts, r, r * 0.86, 8, [grey, warm, (0.7, 0.67, 0.64)][i % 3], n=5, tips=(True, False), moss=0.55)
        for y, top in ((-1.2, 0.36), (-0.05, 0.66)):            # i paletti che li tengono, piantati storti
            x = side * (rim(side, y) - 0.05)
            w.trunk([(x, y, bed(y) - 0.2), (x + side * 0.05, y + 0.03, -0.05), (x + side * rng.uniform(0.05, 0.14), y + rng.uniform(-0.05, 0.05), top)], 0.085, 0.062, 6, dim, tips=(False, True), moss=0.3)
    # la porta: due tronchi curvi che si incrociano in cima, un architrave che s'inarca, stipiti nodosi
    for side, pts in ((-1, [(-1.46, 0.98, -0.3), (-1.6, 0.94, 0.42), (-1.5, 0.88, 0.98), (-1.16, 0.83, 1.42), (-0.68, 0.8, 1.84), (-0.02, 0.78, 2.16), (0.36, 0.78, 2.56)]),
                      (1, [(1.52, 1.0, -0.3), (1.62, 1.0, 0.36), (1.55, 0.98, 0.9), (1.24, 0.96, 1.38), (0.74, 0.94, 1.8), (0.06, 0.93, 2.14), (-0.34, 0.95, 2.62)])):
        w.trunk(pts, 0.19, 0.105, 9, grey if side < 0 else (0.86, 0.8, 0.74), n=14, moss=0.45, bump=0.12)
        beast_head(p, Vector(pts[-1]) + Vector((0, 0, 0.02)), side * -QUARTER + side * 0.2, 0.78)
        x = side * 0.93
        w.trunk([(x, 1.1, FLOOR - 0.15), (x * 1.04, 1.06, -0.35), (x * 0.92, 1.1, 0.25), (x * 1.02, 1.12, 0.92)], 0.15, 0.115, 8, warm, n=6, bump=0.15)
    w.trunk([(-1.6, 1.04, 0.72), (-0.75, 0.98, 0.98), (0.05, 0.95, 1.1), (0.8, 0.98, 1.0), (1.62, 1.05, 0.7)], 0.175, 0.14, 9, warm, n=8, tips=(True, True), moss=0.3, bump=0.12)
    s.grid([[Vector((x, 1.17, z)) for x in (-1.5, -1.1, -0.55, 0, 0.55, 1.1, 1.5) for z in (0.7 if low else roof(x, 1.0) - 0.22,)] for low in (True, False)], plain(0.0, 0.0), raw=True)
    x = -1.42
    while x < 1.36:                                          # le assi del frontone, spaccate e mai pari
        wide = rng.uniform(0.17, 0.34)
        at = x + wide / 2
        high = 0.9 + 1.42 * (1 - (min(abs(at) + 0.1, 1.7) / 1.74) ** 1.8) - rng.uniform(0.2, 0.34)
        if high > 1.0:
            plank_box(p, (at, 1.1 + rng.uniform(-0.03, 0.02), (0.85 + high) / 2), (wide - 0.015, 0.055, high - 0.85), rng.uniform(0.1, 0.55), mat="old_oak", grain=2, tilt=rng.uniform(-0.03, 0.03), jitter=0.016)
        x += wide
    for x, long in ((-0.55, 0.3), (-0.2, 0.18), (0.16, 0.36), (0.42, 0.22)):          # radichette che pendono nella porta
        w.trunk([(x, 0.98, 1.02), (x + rng.uniform(-0.05, 0.05), 0.95, 0.95 - long * 0.5), (x + rng.uniform(-0.09, 0.09), 0.97, 0.95 - long)], 0.02, 0.006, 4, dim, n=3)
    skull(p, (0, 0.8, 1.42), 0.0, 1.25, nod=0.25, tint=0.9)
    for side in (-1, 1):
        antler(p, (side * 0.09, 0.86, 1.62), side, 0.72)
    # radici che scendono dal rialzo dentro la trincea
    for side, pts, r in ((-1, [(-2.7, 0.95), (-2.1, 0.55), (-1.5, 0.35), (-1.08, 0.2, 0.0), (-1.0, 0.12, -0.55)], 0.085),
                         (1, [(2.75, 0.2), (2.15, -0.1), (1.62, -0.35), (1.2, -0.48, -0.12), (1.12, -0.5, -0.5)], 0.075),
                         (-1, [(-2.45, -0.75), (-1.95, -0.7), (-1.52, -0.82), (-1.33, -0.9, -0.2)], 0.06)):
        w.trunk([(q[0], q[1], q[2] if len(q) > 2 else m.hill(q[0], q[1]) + r * 0.7) for q in pts], r, r * 0.3, 6, (0.6, 0.53, 0.47), n=8, moss=0.4, bump=0.16)
    # attorno: massi col muschio agli angoli della bocca e ai piedi dei tronchi
    for x, y, k in ((-1.98, -1.98, 0.62), (-2.35, -1.55, 0.4), (-1.72, -2.36, 0.32), (1.92, -1.82, 0.5), (2.12, -2.2, 0.34), (-1.98, 0.62, 0.5), (1.95, 0.78, 0.6), (2.32, 0.35, 0.36), (-2.35, 0.95, 0.34)):
        boulder(m, s, x, y, k, moss=0.95)
    scatter(m, s, 9, 2.6, 3.8, (0.12, 0.26), moss=0.8)
    apron(s)
    trail(s, 5)
    bowl(m, -2.02, -1.2, 0.46)
    bowl(m, 2.12, -1.35, 0.42, stand="stone")
    for x, y, k in ((-1.2, 1.35, 1.0), (-1.02, 1.5, 0.7), (1.8, 0.2, 0.9), (1.92, 0.36, 0.65), (1.7, 0.02, 0.8), (-2.2, -0.5, 0.8), (-2.05, -0.36, 0.55), (0.95, 1.7, 0.75)):
        cap(p, x, y, max(roof(x, y), m.hill(x, y) + 0.05), k * 1.25, rng.uniform(-0.2, 0.2))
    for i in range(44):                                      # erba sulle zolle e lungo il rialzo
        a, r = rng.uniform(0, math.pi), rng.uniform(0.2, 1.0)
        x, y = math.cos(a) * 2.7 * r, 1.0 + math.sin(a) * 2.7 * r
        tuft(m, x, y, 4, rng.uniform(0.16, 0.32), rng.uniform(0.4, 0.95), max(roof(x, y), m.hill(x, y) + 0.05))
    for x, y in ((-2.3, 0.1), (2.35, -0.6), (-1.95, 1.1), (2.2, 1.1), (-2.45, -1.9), (2.45, -1.75), (-1.55, -2.6), (1.62, -2.5)):
        tuft(m, x, y, 6, 0.34)
    for x, y, a in ((0.95, -2.75, 0.5), (1.1, -2.9, 1.9)):       # quello che resta di un'offerta
        bone(p, (x, y, 0.04), 0.3, a, r=0.022)


# --- Pietraia: il dolmen dei disegni rossi ---------------------------------------------------------------------------------------

def drape(m, points, tree=None, lift=0.004):
    """I punti (x, y) posati su quello che c'è già di pietra, visto dall'alto."""
    tree = tree or BVHTree.FromBMesh(m.stone.bm)
    out = []
    for x, y in points:
        at, n = tree.ray_cast(Vector((x, y, 8)), Vector((0, 0, -1)))[:2]
        out.append(at + n * lift)
    return out


def drawing(m, tree, lines, at, s, wide=0.045, tint=0.95, mat="clay"):
    """Segni dipinti su una pietra: ogni linea è una lista di punti (destra, in su) attorno a `at`; `+y` è verso l'alto dello schermo."""
    for line in lines:
        pts = [Vector((at[0] + x * s, at[1] + y * s, 0)) for x, y in line]
        fine = [pts[0]]
        for a, b in zip(pts, pts[1:]):
            many = max(1, math.ceil((b - a).length / 0.1))
            fine += [a.lerp(b, (i + 1) / many) for i in range(many)]
        laid = drape(m, [(q.x + rng.uniform(-0.005, 0.005), q.y + rng.uniform(-0.005, 0.005)) for q in fine], tree)
        m.props.ribbon(laid, [wide * rng.uniform(0.75, 1.15) for _ in laid], 0.006, UP, plain(1.0, tint), mat=mat, tip=0.6)


def ring_of(r, n=12, cx=0.0, cy=0.0):
    return [(cx + math.cos(i / n * TAU) * r, cy + math.sin(i / n * TAU) * r) for i in range(n + 1)]


def ship_lines(crew=8):
    """La nave dei graffiti: scafo doppio, ruote arricciate, l'equipaggio in fila."""
    hull = [(-1.0, 0.36), (-0.93, 0.44), (-0.84, 0.36), (-0.82, 0.18), (-0.6, 0.04), (0, 0.0), (0.6, 0.04), (0.82, 0.2), (0.88, 0.42), (0.98, 0.5), (1.06, 0.42)]
    keel = [(-0.95, 0.0), (-0.72, -0.1), (0, -0.15), (0.72, -0.1), (1.0, 0.04)]
    return [hull, keel, [(-0.62, 0.04), (-0.68, -0.1)], [(0.62, 0.04), (0.68, -0.1)]] + [[(x, 0.05), (x + 0.015, 0.24 + 0.05 * (i % 3 == 1))] for i, x in ((i, -0.55 + 1.1 * i / (crew - 1)) for i in range(crew))]


def man_lines(axe=1):
    return [[(0, 0.5), (0, 0.18), (-0.13, -0.12)], [(0, 0.18), (0.13, -0.12)], [(-0.2, 0.3), (0, 0.4), (0.2 * axe, 0.62)], [(0.12 * axe, 0.7), (0.3 * axe, 0.62)], ring_of(0.05, 5, 0, 0.56)]


def stone_field(m):
    s, p = m.stone, m.props
    steps(s, cover=0.34)
    hollow(s, [(-0.86, -2.2), (-0.92, -0.5), (-0.86, 0.3), (-0.72, 0.86), (0.0, 1.0), (0.66, 0.94), (0.84, 0.4), (0.92, -0.4), (0.86, -2.2)])
    dry_walls(m, s, size=0.14, cover=(0, 0, 0.2), stick=0.07, lift=0.06)
    roof = lambda x, y: 1.0 + 0.05 * lump((x * 2, y * 2, 0), 4.0) - 0.3 * max(0.0, y - 1.9) ** 1.5 - 0.35 * max(0.0, abs(x) - 1.0) ** 1.5 if y > 0.5 else -9.0
    mantle(m, s, roof, lambda x: 1.1 - 0.12 * (abs(x) / 1.5) ** 2, wide=1.5, tint=0.5)
    # il dolmen: tre pietre dritte che reggono un lastrone
    s.crag((-1.24, 1.05, 0.3), (0.66, 0.85, 1.95), rot=0.25, lean=(0.03, 0.07), cuts=3, planes=12, bite=0.3, tint=0.35)
    s.crag((1.2, 1.12, 0.24), (0.58, 0.9, 1.85), rot=-0.3, lean=(0.05, -0.09), cuts=3, planes=12, bite=0.32, tint=0.75)
    s.crag((-1.3, 2.35, 0.55), (0.6, 0.7, 1.2), rot=0.7, lean=(-0.06, 0.1), tint=0.55)
    s.crag((1.28, 2.3, 0.5), (0.7, 0.6, 1.15), rot=-0.5, lean=(-0.05, -0.12), tint=0.2)
    first = len(s.bm.faces)
    s.crag((0.04, 1.42, 1.43), (3.7, 2.75, 0.66), rot=0.07, lean=(0.17, 0.045), cuts=4, planes=15, bite=0.26, square=0.5, tint=0.6, rough=0.025)
    s.bm.faces.ensure_lookup_table()
    top = bmesh.new()                                         # i disegni stanno solo sul lastrone
    for f in s.bm.faces[first:]:
        top.faces.new([top.verts.new(v.co) for v in f.verts])
    top.normal_update()
    tree = BVHTree.FromBMesh(top)
    top.free()
    drawing(m, tree, ship_lines(), (-0.05, 0.86), 0.95, wide=0.085)
    drawing(m, tree, [ring_of(0.3, 14), ring_of(0.13, 9), [(-0.3, 0), (0.3, 0)], [(0, -0.3), (0, 0.3)]], (-0.72, 1.78), 0.95, wide=0.075)
    drawing(m, tree, ship_lines(5), (0.66, 2.0), 0.46, wide=0.05)
    for x, y, k, a in ((-0.12, 1.45, 0.52, 1), (0.22, 1.5, 0.46, -1), (1.08, 1.42, 0.44, 1)):
        drawing(m, tree, man_lines(a), (x, y), k, wide=0.052)
    # il cumulo: pietre buttate una sull'altra, che si diradano nel prato
    for x, y, k in ((-1.78, 0.75, 0.62), (-1.72, 1.35, 0.7), (-1.95, 1.05, 0.55), (-1.8, 1.95, 0.72), (1.74, 0.85, 0.66), (1.7, 1.5, 0.7), (2.0, 1.15, 0.5), (1.85, 2.1, 0.66), (-1.62, 0.45, 0.42), (1.6, 0.5, 0.45)):
        boulder(m, s, x, y, (k * 1.2, k, k * 0.95), sink=0.12, moss=0.35, shape="crag", lean=(rng.uniform(-0.25, 0.25), rng.uniform(-0.2, 0.2)), cuts=2, planes=9)
    for i in range(38):
        a = rng.uniform(-0.35, math.pi + 0.35)
        r = 1.75 + 1.7 * rng.random() ** 1.5
        x, y = math.cos(a) * r * 1.08, 1.45 + math.sin(a) * r * 0.95
        k = rng.uniform(0.24, 0.55) * (1.15 - 0.22 * (r - 1.75))
        boulder(m, s, x, y, (k * 1.35, k, k * 0.72), sink=0.22, moss=0.5, shape="crag", lean=(rng.uniform(-0.3, 0.3), rng.uniform(-0.3, 0.3)), cuts=1, planes=6)
    for side in (-1, 1):                                      # le pietre del ciglio
        y = -1.75
        while y < 0.75:
            k = rng.uniform(0.26, 0.5)
            boulder(m, s, side * (rim(side, y) + k * 0.52 + 0.04), y + k / 2, (k * 1.05, k * 1.2, k * 0.75), sink=0.3, moss=0.45, shape="crag", lean=(0, side * rng.uniform(-0.1, 0.2)), cuts=1, planes=7)
            y += k * rng.uniform(1.0, 1.5)
    # le pietre dritte che accompagnano chi arriva, sempre più basse; una è caduta
    for x, y, k, h, lean in ((-2.2, -2.2, 0.55, 1.15, (0.1, -0.14)), (2.15, -1.95, 0.5, 0.95, (0.06, 0.2)), (-1.95, -3.55, 0.42, 0.66, (0.14, -0.05))):
        with mossy(s, 0.4, 0.0):
            s.crag((x, y, h * 0.4), (k, k * 0.62, h * 1.2), rot=rng.uniform(-0.5, 0.5), lean=lean, cuts=2, planes=11, bite=0.3, tint=rng.random(), keep=SEEN + (BACK,))
        m.solids.append((x, y, k * 0.42, h))
    boulder(m, s, 2.15, -3.25, (1.15, 0.5, 0.36), sink=0.25, moss=0.6, shape="crag", rot=0.9, planes=11)
    scatter(m, s, 14, 2.6, 4.2, (0.1, 0.24), moss=0.5)
    apron(s, size=(1.4, 0.5))
    trail(s, 5)
    bowl(m, -1.98, -1.0, 0.42, stand="stone")
    bowl(m, 2.05, -0.7, 0.46, stand="stone")


# --- Bosco cupo: la tana nel ceppo cavo -------------------------------------------------------------------------------------------

def dark_wood(m):
    s, p, w = m.stone, m.props, m.wood
    bark, pale, deep = (0.72, 0.68, 0.62), (0.86, 0.78, 0.66), (0.34, 0.3, 0.26)
    earthen(s, tint=0.45)
    treadstones(s)
    earth_walls(m, s)
    # il ceppo: un guscio di corteccia aperto davanti da una spaccatura che sale a punta
    heart, wide = Vector((0.0, 2.72, 0.0)), 1.62
    split_at = ((-1.4, 0.94), (-0.6, 0.94), (0.1, 0.84), (0.6, 0.64), (1.0, 0.4), (1.35, 0.16), (1.6, 0.05), (4.0, 0.03))      # quota → mezza apertura

    def gap(z):
        for (z0, w0), (z1, w1) in zip(split_at, split_at[1:]):
            if z <= z1:
                return w0 + (w1 - w0) * max(0.0, (z - z0) / (z1 - z0))
        return 0.03

    def radius(a, z):
        foot = max(0.0, 1.35 - max(z, 0.0)) / 1.35
        flute = 0.075 * math.cos(a * 7 + 0.6) + 0.05 * math.cos(a * 11 + 2.0) + 0.05 * lump((math.cos(a) * 2, math.sin(a) * 2, z * 0.7), 5.0)
        return wide * (1 - 0.07 * max(0.0, z) + 0.34 * foot ** 2.2) * (1 + flute * (0.7 + 0.8 * foot))

    n = 30
    jag = [2.35 + 0.42 * lump((math.cos(i / n * TAU) * 1.7, math.sin(i / n * TAU) * 1.7, 0), 11.0) + 0.3 * rng.random() ** 2 * (1 if i % 2 else 0.3) + 0.35 * max(0.0, math.cos((i / n - 0.62) * TAU)) for i in range(n + 1)]
    at = lambda a, r, z: Vector((heart.x + math.sin(a) * r, heart.y - math.cos(a) * r, z))
    levels = (0.0, 0.16, 0.3, 0.42, 0.53, 0.64, 0.76, 0.88, 1.0)
    rows, inner = [], []
    for t in levels:
        row = []
        for i in range(n + 1):
            z = -1.35 + (jag[i] + 1.35) * t
            r0 = radius(0.0, z)
            g = math.asin(min(0.9, gap(z) / r0))
            a = g + (TAU - 2 * g) * i / n
            row.append(at(a, radius(a, z), z))
        z = row[0].z
        lips = []
        for q, side in ((row[0], 1), (row[-1], -1)):          # il labbro della spaccatura gira in dentro
            lips.append([q + Vector((side * -0.05, 0.12, 0)), q + Vector((side * 0.03, 0.34, 0))])
        rows.append([lips[0][1], lips[0][0]] + row + [lips[1][0], lips[1][1]])

    def skin(c, nn):
        green = 0.75 * smooth(1.5, 0.3, c.z) * smooth(-0.25, 0.4, lump(c, 9.0, 1.3))
        return blend(blend(bark, pale, smooth(1.7, 2.6, c.z) * 0.8), MOSS, green)

    w.sheet(rows, skin)
    crown = rows[-1][2:-2]
    down = [[q, Vector((heart.x + (q.x - heart.x) * 0.86, heart.y + (q.y - heart.y) * 0.86, q.z - 0.12)), Vector((heart.x + (q.x - heart.x) * 0.78, heart.y + (q.y - heart.y) * 0.78, 1.7)),
             Vector((heart.x + (q.x - heart.x) * 0.7, heart.y + (q.y - heart.y) * 0.7, 1.0))] for q in crown]
    w.sheet([[col[k] for col in down] for k in range(4)], lambda c, nn: blend((0, 0, 0), pale, smooth(1.2, 2.6, c.z) * 0.85))
    s.grid([[Vector((x, y, 1.05)) for x in (-1.5, 0, 1.5)] for y in (1.4, 2.7, 4.0)], plain(0.0, 0.0), raw=True)
    hollow(s, [(-0.98, -2.2), (-0.98, -0.5), (-0.9, 0.1), (-0.7, 0.62), (-0.42, 1.05), (-0.05, 1.5), (0.42, 1.05), (0.7, 0.62), (0.9, 0.1), (0.98, -0.5), (0.98, -2.2)], y0=Y_DOOR + 0.05)
    # la terra gira attorno al ceppo
    arch, left, right = mantle(m, s, lambda x, y: 1.72 - 1.05 * abs(x) if y > 1.2 and abs(x) < 1.3 else -9.0, lambda x: 1.36, wide=1.4, tint=0.4, reach=(2.95, 3.6))
    fringe(m, left, (1, 0, 0), 30, 0.2)
    fringe(m, right, (-1, 0, 0), 30, 0.2)
    # le radici: due abbracciano la scala fino in cima, le altre affondano nel rialzo
    def root(points, r, thin=0.3, sides=8, moss=0.7, color=bark, n=None):
        w.trunk([(q[0], q[1], q[2] if len(q) > 2 else m.hill(q[0], q[1]) + r * 0.45) for q in points], r, r * thin, sides, color, n=n or len(points) * 3, moss=moss, bump=0.14)
    root([(-1.05, 1.5, 0.95), (-1.22, 0.85, 0.72), (-1.42, 0.1, 0.42), (-1.62, -0.75, 0.2), (-1.95, -1.6, 0.14), (-2.65, -2.2, 0.05), (-3.25, -2.3, -0.12)], 0.3)
    root([(1.05, 1.5, 0.9), (1.25, 0.8, 0.74), (1.4, 0.15, 0.36), (1.72, -0.55, 0.26), (1.85, -1.35, 0.1), (2.3, -2.15, 0.12), (2.6, -2.95, -0.1)], 0.27)
    root([(-1.3, 1.9, 1.05), (-1.95, 1.4), (-2.6, 1.25), (-3.3, 0.7), (-3.9, 0.75, -0.1)], 0.24)
    root([(1.35, 2.0, 1.1), (2.1, 1.7), (2.75, 1.05), (3.5, 1.0), (4.0, 0.55, -0.1)], 0.22)
    root([(-1.3, 3.2, 1.2), (-2.1, 3.5), (-2.9, 3.4), (-3.6, 4.0, 0.0)], 0.22)
    root([(1.3, 3.3, 1.2), (2.0, 3.8), (2.9, 3.9), (3.5, 4.6, 0.0)], 0.2)
    for side, pts, r in ((-1, [(-1.5, 0.6, 0.75), (-1.05, 0.35, 0.42), (-0.98, 0.2, -0.2), (-1.05, 0.05, -0.85)], 0.075), (-1, [(-1.7, -0.3, 0.3), (-1.32, -0.42, 0.12), (-1.2, -0.5, -0.4), (-1.12, -0.3, -0.75)], 0.06),
                         (1, [(1.5, 0.4, 0.62), (1.08, 0.2, 0.3), (1.02, 0.1, -0.3), (0.95, -0.1, -0.95)], 0.07), (1, [(1.8, -0.7, 0.28), (1.42, -0.8, 0.1), (1.28, -0.75, -0.35), (1.2, -0.95, -0.55)], 0.055),
                         (1, [(1.4, 1.0, 0.9), (0.98, 0.85, 0.5), (0.88, 0.8, 0.0), (0.93, 0.7, -0.6)], 0.05)):
        root(pts, r, 0.4, 6, 0.3, (0.6, 0.55, 0.49), n=8)
    for k in (0, 2, 4):                                      # radici di traverso che fanno gradino
        y, z, edge = Y_TOP + RUN * k, -RISE * k - 0.04, lip(k)
        pts = [(x, y + edge(max(-1.2, min(1.2, x))) + rng.uniform(-0.04, 0.04), z + (0.06 if abs(x) > 1 else rng.uniform(-0.015, 0.02))) for x in (-rim(-1, y) - 0.15, -0.6, 0.25, rim(1, y) + 0.15)]
        w.trunk(pts if k % 4 else pts[::-1], 0.095, 0.055, 7, (0.66, 0.6, 0.53), n=8, moss=0.4, bump=0.18)
    # quello che ci hanno appeso: teschi, palchi, stracci
    skull(p, (0.02, 0.98, 1.62), 0.1, 1.35, nod=0.3, tint=0.85)
    for side in (-1, 1):
        antler(p, (side * 0.1 + 0.02, 1.05, 1.86), side, 0.95, sweep=0.05)
    skull(p, (-1.3, 0.72, 0.98), 0.5, 1.05, nod=0.35, tint=0.6, jaw=False)
    skull(p, (1.42, 0.55, 0.92), -0.45, 1.0, nod=0.3, tint=0.7, jaw=False)
    for x, y, z, long, mat, tint in ((-0.72, 0.9, 1.25, 0.62, "cloth", 0.75), (-0.98, 0.84, 1.1, 0.45, "linen", 0.5), (0.66, 0.92, 1.3, 0.5, "linen", 0.35), (0.92, 0.86, 1.12, 0.66, "cloth", 0.55)):
        strip = [Vector((x + 0.03 * math.sin(i * 2.1 + x * 9), y - 0.02 * i + 0.015 * math.sin(i * 1.7), z - long * i / 5)) for i in range(6)]
        half = [0.05, 0.055, 0.05, 0.055, 0.045, 0.02]
        p.grid([[q - Vector((h, 0, 0)), q + Vector((h, 0, 0))] for q, h in zip(strip[::-1], half[::-1])], plain(0.95, tint), mat=mat, fit=(0.5, 1.0), both=True)
    for x, y, k in ((-2.15, -2.35, 0.42), (-1.62, -2.42, 0.28), (1.62, -2.1, 0.4), (2.75, -1.7, 0.34), (-2.35, 0.3, 0.44), (2.3, 0.4, 0.5), (2.62, 0.05, 0.3)):
        boulder(m, s, x, y, k, moss=1.0)
    scatter(m, s, 8, 2.7, 4.0, (0.12, 0.26), moss=0.95)
    apron(s, n=6)
    trail(s, 5)
    bowl(m, -2.3, -0.95, 0.4, stand="stone")
    bowl(m, 2.3, -0.75, 0.4)
    for i in range(36):
        a, r = rng.uniform(-0.6, math.pi + 0.6), rng.uniform(1.9, 3.1)
        x, y = math.cos(a) * r, 2.3 + math.sin(a) * r * 0.9
        if abs(x) > 1.7 or y > 3.9:
            tuft(m, x, y, 4, rng.uniform(0.18, 0.34), rng.uniform(0.3, 0.9))
    for x, y in ((-2.0, 0.75), (2.05, 1.25), (-1.95, -0.2), (2.1, -1.55), (-2.9, -1.7)):
        tuft(m, x, y, 6, 0.32, 0.7)


# --- Gola delle rocce: la fenditura coi due guardiani -----------------------------------------------------------------------------

def statue(m, at, turn, s, cut=None, ratio=0.6, tilt=0.0, light=1.0, moss=0.35):
    """La statua dei tumuli, consumata e senza i suoi colori: qui è roccia come il resto. `cut` = (quota, True se resta il sotto)."""
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath="assets/environment/barrow/barrow_statue_base_model_v01.glb")
    new = [o for o in bpy.data.objects if o not in before]
    tmp = bmesh.new()
    for obj in new:
        if obj.type == "MESH":
            obj.modifiers.new("d", "DECIMATE").ratio = ratio
            deps = bpy.context.evaluated_depsgraph_get()
            tmp.from_object(obj, deps)
            tmp.transform(obj.matrix_world)
    for obj in new:
        bpy.data.objects.remove(obj)
    if cut:
        z, below = cut
        geom = tmp.verts[:] + tmp.edges[:] + tmp.faces[:]
        done = bmesh.ops.bisect_plane(tmp, geom=geom, plane_co=(0, 0, z), plane_no=(0.18, -0.12, 1), clear_outer=below, clear_inner=not below)
        rim_ = [e for e in done["geom_cut"] if isinstance(e, bmesh.types.BMEdge)]
        bmesh.ops.holes_fill(tmp, edges=rim_)
    tmp.transform(place(at, rz=turn, rx=tilt, s=s))
    tmp.normal_update()
    with mossy(m.stone, moss, at[2]):
        m.stone._add(tmp, plain(light, 0.62, 0.0))
    tmp.free()


def outline_path(points, n):
    """Punti a passo uguale lungo un contorno (x, z), con la direzione verso fuori."""
    fine = curve([Vector((x, 0, z)) for x, z in points], n * 6)
    long = [0.0]
    for a, b in zip(fine, fine[1:]):
        long.append(long[-1] + (b - a).length)
    out, k = [], 0
    for i in range(n + 1):
        want = long[-1] * i / n
        while k < len(long) - 2 and long[k + 1] < want:
            k += 1
        q = fine[k].lerp(fine[k + 1], (want - long[k]) / max(long[k + 1] - long[k], 1e-6))
        t = (fine[min(k + 2, len(fine) - 1)] - fine[max(k - 1, 0)]).normalized()
        out.append((q, Vector((-t.z, 0, t.x))))
    return out


def carved_arch(m, points, band=0.26, front=0.92, back=1.35, n=22, runes=True):
    """L'orlo di una porta scavata nella roccia: una fascia che gira tutta la fenditura, con l'intreccio in rilievo e le rune che si accendono."""
    s, p = m.stone, m.props
    way = outline_path(points, n)
    wave = [1 + 0.1 * math.sin(i * 1.9) + rng.uniform(-0.05, 0.05) for i in range(n + 1)]
    ring = lambda out, y: [q + d * out * wave[i] + Vector((0, y + 0.015 * math.sin(i * 2.3), 0)) for i, (q, d) in enumerate(way)]
    s.grid([ring(0.0, back), ring(0.0, front + 0.02), ring(0.05, front), ring(band - 0.04, front - 0.01), ring(band + 0.03, front + 0.05), ring(band + 0.12, back)], plain(1.0, 0.8), flip=False)
    for k in (0, 1):                                          # due capi che si scavalcano
        path, lift = [], []
        for i in range(n * 4 + 1):
            t = i / (n * 4) * n
            a, b = way[min(int(t), n - 1)], way[min(int(t), n - 1) + 1]
            f = t - min(int(t), n - 1)
            turn = t * 1.25 + k * math.pi
            path.append(a[0].lerp(b[0], f) + a[1].lerp(b[1], f) * (band * 0.52 + math.sin(turn) * band * 0.23) + Vector((0, front - 0.012, 0)))
            lift.append(0.026 * (0.7 + 0.45 * math.cos(turn)))
        s.ribbon(path, 0.05, lift, FRONT, plain(1.0, 1.0))


def runes_at(p, m, spots, tall=0.17, glow=0.75):
    """Rune incise che si accendono: aste e rami di una fila di segni. `spots` = (punto, verso della riga, in su, normale)."""
    signs = (((0, 0, 0, 1), (0, 1, 0.45, 0.72)), ((0, 0, 0, 1), (0, 0.55, 0.45, 0.85), (0, 0.55, 0.45, 0.25)), ((0, 0, 0, 1), (0, 0.35, 0.5, 0.65)), ((0, 0, 0, 1), (0, 1, 0.42, 0.75), (0, 0.7, 0.42, 0.45)),
             ((0, 0, 0.45, 1), (0, 1, 0.45, 0)), ((0.22, 0, 0.22, 1), (0.22, 0.6, 0, 1), (0.22, 0.6, 0.45, 1)))
    for i, (at, along, up, normal) in enumerate(spots):
        for x0, z0, x1, z1 in signs[(i * 5 + 2) % len(signs)]:
            a, b = (Vector(at) + along * (x - 0.22) * tall + up * z * tall for x, z in ((x0, z0), (x1, z1)))
            p.ribbon([a, b], 0.024, 0.01, normal, plain(1.0, 1.0, glow), mat="ice")


def rock_gorge(m):
    s, p = m.stone, m.props
    steps(s, cover=0.34, sag=0.02)
    mouth = [(-0.86, -2.2), (-0.96, -0.9), (-0.92, -0.1), (-0.74, 0.55), (-0.42, 1.12), (-0.06, 1.62), (0.36, 1.2), (0.7, 0.6), (0.9, -0.05), (0.95, -0.9), (0.86, -2.2)]
    hollow(s, mouth, y0=Y_DOOR + 0.1)
    dry_walls(m, s, size=0.3, cover=(0, 0, 0.15), stick=0.1, lift=0.02)
    mantle(m, s, lambda x, y: 1.85 - 1.05 * abs(x) if y > 1.2 and abs(x) < 1.6 else -9.0, lambda x: 1.4, wide=1.5, tint=0.5)
    # la rupe: tre masse che si toccano, spaccate in mezzo
    big = dict(cuts=4, planes=18, bite=0.34, square=0.5, rough=0.035, keep=SEEN + (BACK,))
    with mossy(s, 0.45, 0.35):
        s.crag((-1.78, 2.05, 0.85), (2.1, 2.15, 2.75), rot=0.22, lean=(0.05, 0.12), tint=0.45, **big)
        s.crag((1.82, 2.2, 0.7), (2.2, 2.2, 2.35), rot=-0.3, lean=(0.03, -0.14), tint=0.62, **big)
        s.crag((-0.15, 2.95, 1.2), (2.6, 1.9, 2.6), rot=0.1, lean=(-0.04, 0.03), tint=0.3, **big)
        s.crag((-0.35, 1.75, 2.02), (1.35, 1.1, 0.85), rot=-0.2, lean=(0.1, 0.32), tint=0.55, cuts=3, planes=12, bite=0.3, keep=SEEN + (BACK,))
        s.crag((0.62, 1.8, 1.72), (1.2, 1.1, 0.8), rot=0.35, lean=(0.06, -0.42), tint=0.7, cuts=3, planes=12, bite=0.3, keep=SEEN + (BACK,))
    for i, (q, d) in enumerate(outline_path(mouth[2:-2], 11)):       # la roccia si stringe attorno alla fenditura: l'arco è scavato lì, non appoggiato
        for far, y, k in ((0.52, 1.42, 0.78), (0.95, 1.62, 0.9)):
            c = q + d * far * rng.uniform(0.92, 1.12)
            s.crag((c.x, y + rng.uniform(-0.06, 0.1), c.z), (k * rng.uniform(0.9, 1.25), k * 0.95, k * rng.uniform(0.85, 1.2)), rot=rng.uniform(-0.5, 0.5), lean=(rng.uniform(-0.1, 0.3), rng.uniform(-0.3, 0.3)),
                   cuts=2, planes=11, bite=0.32, tint=rng.uniform(0.25, 0.8), keep=SEEN)
    carved_arch(m, mouth[1:-1])
    way = outline_path(mouth[2:-2], 10)
    runes_at(p, m, [(q + d * 0.36 + Vector((0, 0.9, -0.05)), Vector((d.z, 0, -d.x)), d, FRONT) for q, d in way[1:-1]], 0.15)
    # i guardiani: uno intero, l'altro spezzato alla cintola con la testa per terra
    statue(m, (-1.72, 0.52, 0.12), 0.18, 0.8)
    statue(m, (1.7, 0.6, 0.1), -0.2, 0.8, cut=(1.35, True))
    statue(m, (2.25, -1.55, 0.3), 1.9, 0.8, cut=(1.35, False), tilt=1.35)
    m.solids += [(-1.72, 0.5, 0.42, 2.3), (2.3, -1.75, 0.5, 0.7), (-2.0, 1.6, 0.9, 2.2), (2.1, 1.7, 1.0, 2.0)]
    for x, y, k in ((-2.35, 0.1, 0.5), (2.35, 0.35, 0.46), (-2.75, 1.0, 0.75), (2.95, 1.2, 0.7), (-1.98, -0.55, 0.34), (1.9, -0.35, 0.36), (-1.95, -1.9, 0.5), (-2.3, -1.4, 0.32), (1.75, -2.25, 0.3), (-1.2, 3.9, 0.7), (1.4, 4.0, 0.6)):
        boulder(m, s, x, y, (k * 1.2, k, k * 0.85), sink=0.28, moss=0.45, shape="crag", lean=(rng.uniform(-0.2, 0.2), rng.uniform(-0.2, 0.2)), planes=9)
    scatter(m, s, 18, 2.5, 4.2, (0.1, 0.3), moss=0.4, shape="crag")
    apron(s)
    trail(s, 5)
    bowl(m, -2.02, -1.02, 0.5, stand="stone")
    bowl(m, 1.98, -0.95, 0.46, stand="stone")


# --- Foresta morta: la tomba aperta da sotto ---------------------------------------------------------------------------------------

def horse_skull(p, m, light=1.0):
    """Teschio di cavallo che guarda −Y."""
    rings = []
    for y, rx, rz, z in ((0.2, 0.05, 0.05, 0.02), (0.1, 0.1, 0.105, 0.0), (-0.04, 0.105, 0.1, 0.0), (-0.18, 0.075, 0.08, -0.03), (-0.36, 0.05, 0.06, -0.07), (-0.5, 0.05, 0.055, -0.1), (-0.56, 0.025, 0.03, -0.11)):
        rings.append([Vector((math.cos(k / 7 * TAU) * rx, y, z + math.sin(k / 7 * TAU) * rz)) for k in range(7)])
    p.loft(rings, plain(light, 0.75), mat="bone", matrix=m)
    p.tube([m @ Vector(q) for q in ((0, 0.06, -0.1), (0, -0.18, -0.17), (0, -0.46, -0.19))], [0.05, 0.035, 0.018], 4, plain(light * 0.85, 0.55), mat="bone", flat=0.7)
    for side in (-1, 1):
        p.lathe([(0.036, 0.0), (0.001, 0.006)], 6, plain(0.0, 0.0), mat="slag", matrix=m @ place((side * 0.098, -0.03, 0.045), ry=side * QUARTER))
        p.lathe([(0.016, 0.0), (0.001, 0.004)], 5, plain(0.0, 0.0), mat="slag", matrix=m @ place((side * 0.03, -0.535, -0.09), rx=QUARTER * 0.9))


def dead_forest(m):
    s, p, w = m.stone, m.props, m.wood
    grey = (0.62, 0.6, 0.6)
    steps(s, cover=0.42, tint=0.35, light=0.95)
    earth_walls(m, s, lift=0.02)
    hollow(s, [(-0.98, -2.2), (-1.0, -0.6), (-0.98, 0.1), (-0.86, 0.55), (-0.3, 0.78), (0.3, 0.76), (0.88, 0.5), (1.0, 0.05), (1.0, -0.6), (0.98, -2.2)])
    # la terra buttata fuori: argini molli attorno al buco, con le zolle rotolate
    heap = spoil(m, 0.62, 0.62, 0.42, y1=3.4)
    mantle(m, s, lambda x, y: max(heap(x, y), 0.86 - 0.3 * x * x if 0.9 < y < 1.8 and abs(x) < 1.1 else -9.0), lambda x: 1.0, wide=1.2, tint=0.4, many=9,
           cover=lambda c: 0.5 + 0.5 * smooth(0.12, 0.0, heap(c.x, c.y) - m.hill(c.x, c.y)))
    for i in range(30):
        side = rng.choice((-1, 1))
        y = rng.uniform(-2.0, 2.4)
        x = side * (rim(side, min(y, Y_DOOR)) + rng.uniform(0.25, 1.5))
        k = rng.uniform(0.1, 0.32)
        boulder(m, s, x, y, k, sink=0.25, moss=0.1, tint=rng.uniform(0.2, 0.8), soil=rng.choice((0.0, 0.5, 0.5)), z=heap(x, y), cuts=1)
    # la lastra che chiudeva la tomba: qualcosa l'ha sollevata da sotto, e se n'è staccato un pezzo
    lid = [(-1.72, 0.98), (-0.9, 0.84), (-0.2, 0.92), (0.42, 0.82), (0.62, 1.22), (0.5, 1.6), (0.86, 1.98), (0.74, 2.5), (0.98, 2.95), (0.6, 3.42), (-0.5, 3.52), (-1.5, 3.4), (-1.78, 2.6), (-1.66, 1.7)]
    fallen = [(1.2, 0.3), (1.95, 0.05), (2.75, 0.3), (2.95, 1.1), (2.7, 1.75), (2.05, 1.95), (1.72, 1.5), (1.38, 1.36), (1.5, 0.86)]
    first = len(s.bm.faces)
    with moved(s, Matrix.Translation((0, 0, 0.74))):
        s.flag(lid, 0.0, tilt=(0.03, -0.27), foot=-0.26, light=1.0, tint=0.55, sag=0.0, bevel=0.045, rim=0.1)
    with moved(s, Matrix.Translation((0, 0, 0.52))):
        s.flag(fallen, 0.0, tilt=(-0.2, -0.08), foot=-0.24, light=1.0, tint=0.6, sag=0.0, bevel=0.045, rim=0.15)
    s.bm.faces.ensure_lookup_table()
    top = bmesh.new()
    for f in s.bm.faces[first:]:
        top.faces.new([top.verts.new(v.co) for v in f.verts])
    top.normal_update()
    tree = BVHTree.FromBMesh(top)
    top.free()

    def carve(lines, wide=0.05, glow=0.0, mat="slag", tint=0.35):
        for line in lines:
            pts = [Vector((x, y, 0)) for x, y in line]
            fine = [pts[0]]
            for a, b in zip(pts, pts[1:]):
                many = max(1, math.ceil((b - a).length / 0.16))
                fine += [a.lerp(b, (i + 1) / many) for i in range(many)]
            laid = [q for q in ((tree.ray_cast(Vector((q.x, q.y, 6)), Vector((0, 0, -1)))) for q in fine) if q[0] is not None]
            if len(laid) > 1:
                p.ribbon([q[0] + q[1] * 0.004 for q in laid], [wide * rng.uniform(0.8, 1.2) for _ in laid], 0.008, UP, plain(1.0, tint, glow), mat=mat, tip=0.35)
    # chi ci dormiva, inciso: elmo, spalle, spada sul petto, e una cornice
    carve([ring_of(0.19, 10, -0.62, 2.95), [(-0.62, 2.76), (-0.62, 1.55)], [(-0.98, 2.62), (-0.26, 2.62)], [(-0.98, 2.62), (-1.02, 1.5)], [(-0.26, 2.62), (-0.22, 1.5)], [(-0.86, 2.36), (-0.38, 2.36)], [(-1.02, 1.5), (-0.22, 1.5)],
           [(-1.5, 3.2), (-1.45, 1.2), (-0.3, 1.1)], [(-1.5, 3.2), (0.45, 3.3)]], wide=0.06)
    # la crepa che si illumina
    carve([[(0.36, 0.86), (0.1, 1.3), (0.2, 1.75), (-0.05, 2.2), (0.12, 2.7), (0.02, 3.3)], [(0.2, 1.75), (0.6, 2.05)], [(-0.05, 2.2), (-0.42, 2.0), (-0.72, 2.12)], [(1.5, 0.9), (2.0, 0.95), (2.3, 0.7), (2.8, 0.8)], [(2.0, 0.95), (2.15, 1.5)]],
          wide=0.05, glow=0.8, mat="ice", tint=1.0)
    for x, y, z, k in ((-1.25, 1.02, 0.2, (0.62, 0.55, 0.85)), (0.95, 1.12, 0.16, (0.55, 0.6, 0.72)), (-1.5, 1.95, 0.42, (0.5, 0.7, 0.5))):          # le pietre che la reggono
        s.crag((x, y, z), k, rot=rng.uniform(-0.6, 0.6), lean=(rng.uniform(-0.2, 0.2), rng.uniform(-0.2, 0.2)), tint=rng.random(), planes=10, bite=0.3)
    # le catene che la tenevano giù
    for x, y, to, lean in ((-2.15, 0.95, (-2.75, -0.1), -0.25), (1.3, 2.75, (2.35, 2.6), 0.3), (-2.05, 3.15, (-2.9, 2.6), -0.3), (1.35, -0.2, (2.35, -0.62), 0.35)):
        z = m.hill(x, y)
        p.block((0, 0, 0), (0.075, 0.075, 0.95), matrix=place((x, y, z + 0.18), ry=lean, rx=0.12), bevel=0.012, jitter=0.006, mat="iron", tint=0.75)
        p.lathe([(0.05, -0.02), (0.085, 0.0), (0.05, 0.02)], 7, plain(1.0, 0.8), mat="iron", matrix=place((x + math.sin(lean) * 0.5, y - 0.05, z + 0.56), rx=QUARTER))
        a, b = Vector((x + math.sin(lean) * 0.52, y - 0.08, z + 0.52)), Vector((x + (to[0] - x) * 0.35, y + (to[1] - y) * 0.35, z + 0.07))
        links(p, a, b, step=0.13, r=0.02)
        links(p, b, Vector((to[0], to[1], m.hill(*to) + 0.05)), step=0.13, r=0.02)
    # il palo dell'insulto: un teschio di cavallo con la sua pelle, contro chi sta sotto
    x, y = -2.55, -1.15
    w.trunk([(x, y, -0.2), (x + 0.06, y + 0.02, 0.9), (x - 0.03, y, 1.9), (x + 0.05, y - 0.02, 2.75)], 0.075, 0.045, 7, grey, n=8, bump=0.14)
    w.trunk([(x - 0.42, y - 0.02, 2.16), (x, y - 0.07, 2.2), (x + 0.4, y - 0.02, 2.26)], 0.035, 0.026, 5, grey, n=4)
    horse_skull(p, place((x + 0.05, y - 0.08, 2.72), rz=0.55, rx=0.22, s=1.15))
    hide = [[Vector((x + (i / 4 - 0.5) * (0.78 - 0.3 * t + 0.06 * math.sin(j * 2)), y - 0.1 - 0.1 * math.sin(i * 1.7 + j) * t - 0.05 * t, 2.2 - 1.15 * t + (0.14 * abs(i - 2) / 2 if j == 4 else 0) + rng.uniform(-0.03, 0.03))) for i in range(5)] for j in range(5) for t in (j / 4,)]
    p.grid(hide[::-1], plain(0.95, 0.35), mat="fur", fit=(0.8, 1.0), both=True)
    m.solids += [(x, y, 0.16, 2.6), (-2.05, 0.2, 0.5, 0.7), (2.1, 0.0, 0.55, 0.7), (2.3, 1.0, 0.7, 0.8)]
    # un braccio che è rimasto fuori
    shaft(p, (1.52, -1.32, -0.12), (1.36, -1.42, 0.3), 0.022)
    hand(p, (1.36, -1.42, 0.31), (-0.25, -0.2, 1.0), (-0.8, -0.6, 0.0), curl=0.55)
    apron(s, size=(1.3, 0.42), n=5)
    trail(s, 4)
    bowl(m, 2.2, -2.15, 0.34, stand="stone")
    bowl(m, -1.95, -2.2, 0.36, stand="stone")


# --- Picchi di ferro: le due lastre nere e il ghiaccio ------------------------------------------------------------------------------

def iron_peaks(m):
    s, p = m.stone, m.props
    steps(s, cover=0.3, sag=0.02)
    mouth = [(-0.9, -2.2), (-0.98, -0.8), (-0.8, 0.0), (-0.5, 0.75), (-0.1, 1.5), (0.02, 1.62), (0.16, 1.5), (0.55, 0.75), (0.84, 0.0), (0.98, -0.8), (0.9, -2.2)]
    hollow(s, mouth)
    dry_walls(m, s, size=0.24, cover=(0, 0, 0.1), stick=0.09, lift=0.04)
    mantle(m, s, lambda x, y: (1.72 - 0.85 * abs(x) - 0.35 * max(0.0, y - 1.7) ** 1.4) if y > 0.8 and abs(x) < 1.6 else -9.0, lambda x: 1.25, wide=1.3, tint=0.5)
    slate = dict(cuts=4, planes=16, bite=0.3, square=0.62, rough=0.03, keep=SEEN + (BACK,))
    s.crag((-0.82, 1.55, 1.12), (0.62, 1.85, 3.7), rot=0.06, lean=(0.05, 0.56), tint=0.4, **slate)
    s.crag((0.96, 1.62, 0.92), (0.56, 1.65, 3.05), rot=-0.1, lean=(0.07, -0.53), tint=0.7, **slate)
    s.crag((0.1, 2.75, 1.0), (2.3, 1.1, 2.4), rot=0.12, lean=(-0.28, 0.05), tint=0.25, **slate)
    # le schegge attorno, piegate in fuori come una corona
    for x, y, k, h, a in ((-2.05, 1.15, 0.5, 1.7, -0.3), (-2.6, 0.45, 0.42, 1.15, -0.42), (2.1, 1.35, 0.52, 1.5, 0.34), (2.55, 0.5, 0.4, 1.0, 0.46), (-1.75, 2.65, 0.6, 2.0, -0.2), (1.85, 2.85, 0.6, 1.8, 0.24), (-2.05, -0.55, 0.34, 0.75, -0.38), (2.0, -0.95, 0.32, 0.65, 0.4)):
        with mossy(s, 0.2, m.hill(x, y)):
            s.crag((x, y, m.hill(x, y) + h * 0.36), (k, k * 0.72, h * 1.3), rot=rng.uniform(-0.4, 0.4), lean=(rng.uniform(-0.12, 0.06), a), cuts=2, planes=12, bite=0.32, tint=rng.random(), keep=SEEN + (BACK,))
        if h > 0.9:
            m.solids.append((x, y, k * 0.55, h))
    # il ghiaccio: candele sull'orlo della porta, una colata che scende sul fianco
    way = outline_path(mouth[2:-2], 17)
    for i, (q, d) in enumerate(way):
        if i % 6 == 5:
            continue
        long = rng.uniform(0.14, 0.42) * (1.35 - abs(i / 17 - 0.5) * 1.3)
        a = Vector((q.x, 0.72 + 0.12 * math.sin(i * 1.9), q.z + 0.06))
        spike(p, a, a - UP * long + Vector((0, 0.02, 0)), rng.uniform(0.026, 0.05), 0.9)
    for side, y0, y1 in ((-1, 0.75, -0.35), (1, 0.55, 0.0)):
        rows = []
        for j in range(7):
            t = j / 6
            row = []
            for i in range(6):
                y = y0 + (y1 - y0) * i / 5 + 0.05 * math.sin(j * 1.3 + i)
                z = m.hill(rim(side, y) + 0.2, y) + 0.1
                z = z + (bed(y) + 0.03 - z) * t ** 0.9
                bulge = 0.1 * math.sin(math.pi * min(1.0, t * 1.1)) + 0.05 * math.sin(i * 2.2 + j * 0.5)
                row.append(Vector((side * (rim(side, y) + 0.04 * (1 - t) ** 3 - bulge - 0.12 * t ** 6), y, z)))
            rows.append(row)
        p.grid(rows, plain(0.95, 0.75, 0.05), mat="ice", fit=(0.7, 1.0), flip=side > 0)
        for i in range(5):
            y = y0 + (y1 - y0) * (i + 0.5) / 5
            a = Vector((side * (rim(side, y) - 0.06), y, m.hill(rim(side, y) + 0.2, y) - rng.uniform(0.0, 0.3)))
            spike(p, a, a - UP * rng.uniform(0.25, 0.5), rng.uniform(0.03, 0.05), 0.85)
    for x, y, k in ((-0.35, Y_LAND + 0.3, 0.42), (0.45, -0.62, 0.3)):
        z = bed(y) + 0.02
        p.disc([(k, 0.004), (k * 0.8, 0.014)], 11, plain(0.9, 0.7, 0.04), "ice", wobble=0.25)
        p.bm.verts.ensure_lookup_table()
        for v in p.bm.verts[-22:]:
            v.co += Vector((x, y, z))
    # le spade di chi è salito a morire qui
    for x, y, a, b in ((-1.72, -1.72, 0.12, -0.16), (1.72, -1.5, -0.1, 0.22), (2.35, -1.95, 0.16, -0.1), (-2.5, -0.85, -0.05, 0.24)):
        z = m.hill(x, y)
        sword(p, place((x, y, z + 0.72), rx=a, ry=b, rz=rng.uniform(-0.5, 0.5), s=1.12), 0.95)
    round_shield(p, place((-1.98, -1.62, 0.36), rx=1.05, ry=-0.25, rz=-0.3), 0.42, 2, gone=(3, 4))
    round_shield(p, place((2.1, -2.3, 0.07), rx=0.12, rz=0.6), 0.42, 1, gone=(8,))
    for x, y, k in ((-1.7, -2.25, 0.4), (1.98, -1.9, 0.34), (-2.3, 0.0, 0.42), (2.3, 0.0, 0.45), (-2.9, 1.5, 0.55), (2.95, 1.7, 0.5)):
        boulder(m, s, x, y, (k * 1.2, k, k * 0.8), sink=0.28, moss=0.2, shape="crag", planes=10)
    scatter(m, s, 16, 2.5, 4.0, (0.1, 0.28), moss=0.2, shape="crag")
    apron(s, cover=0.35, top=0.012)                          # la neve copre i giunti: resta fuori appena qualche pietra
    trail(s, 2, far=-3.7)
    bowl(m, -1.92, -1.1, 0.5, stand="stone")
    bowl(m, 1.98, -0.4, 0.5, stand="stone")


LANDS = {
    "pine_forest": (pine_forest, {}),
    "stone_field": (stone_field, {}),
    "dark_wood": (dark_wood, {"along": 1.6, "around": 1.1, "upright": True}),
    "rock_gorge": (rock_gorge, {}),
    "dead_forest": (dead_forest, {}),
    "iron_peaks": (iron_peaks, {}),
}


def build(land):
    make, timber = LANDS[land]
    m = Mouth(land, **timber)
    make(m)
    m.done()
    return m
