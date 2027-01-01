"""Attrezzi del kit dei tumuli: una mesh con luce, tinta e ombra d'angolo già nei vertici (convenzione in make_barrow_kit.py).
Due famiglie di pezzi: la pietra, senza UV (la trama la proietta lo shader), e gli arredi, che pescano dall'atlante dipinto da
tools/barrow_props_atlas.py. Negli arredi B non è terra ma brace: quanto il punto fa luce da sé."""
import math
import random
import zlib

import bmesh
import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

rng = random.Random(11)
TAU = math.tau
WALL_H = 2.6
FRONT = Vector((0, -1, 0))
BACK = Vector((0, 1, 0))
UP = Vector((0, 0, 1))
SEEN = (FRONT, UP, Vector((1, 0, 0)), Vector((-1, 0, 0)))
FACE = (FRONT, UP)      # i muri: i fianchi delle lastre stanno nei giunti, non si vedono

# riquadro dell'atlante → (posto, metri di traverso, metri lungo la vena)
CELLS = {"oak": (0, 0.6, 1.5), "old_oak": (1, 0.6, 1.5), "carved": (2, 0.3, 0.6), "iron": (3, 0.6, 0.6), "clay": (4, 0.6, 0.6),
         "bone": (5, 0.4, 0.5), "fur": (6, 1.0, 1.0), "cloth": (7, 0.9, 1.0), "wax": (8, 0.3, 0.3), "ice": (9, 0.9, 0.9),
         "slag": (10, 0.7, 0.7), "bark": (11, 0.4, 1.0), "linen": (12, 0.6, 0.8), "water": (13, 2.0, 2.0), "cap": (14, 0.4, 0.4),
         "bronze": (15, 0.5, 0.5)}
MARGIN = 0.05
STATS = []
LIGHT_TOPS = False      # cime chiare (`Piece._crown`): lo accende chi rifà il kit dei tumuli, gli altri restano com'erano


def rand_dir():
    return Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-1, 1)))


def place(at=(0, 0, 0), rz=0.0, rx=0.0, ry=0.0, s=1.0):
    return (Matrix.Translation(at) @ Matrix.Rotation(rz, 4, "Z") @ Matrix.Rotation(ry, 4, "Y") @ Matrix.Rotation(rx, 4, "X")
            @ Matrix.Diagonal((s, s, s, 1)) if not isinstance(s, tuple) else
            Matrix.Translation(at) @ Matrix.Rotation(rz, 4, "Z") @ Matrix.Rotation(ry, 4, "Y") @ Matrix.Rotation(rx, 4, "X")
            @ Matrix.Diagonal((*s, 1)))


def lump(p, seed=0.0, size=1.0):
    """Gobbe morbide, fra −1 e 1: lo stesso punto dà sempre lo stesso valore (i pezzi accanto combaciano)."""
    x, y, z = p[0] * size + seed, p[1] * size + seed * 1.7, p[2] * size - seed * 0.6
    return (math.sin(x * 2.1 + math.sin(y * 1.7) * 1.3) + math.sin(y * 2.9 + math.sin(z * 2.3 + 1.0) * 1.1)
            + math.sin(z * 2.5 + math.sin(x * 1.9 + 2.0) * 1.2)) / 3


class Piece:
    """Una mesh del kit. `cut` = cosa fa davanti al PG; `atlas` = arredo (UV e atlante); `ground`, `wall` = piani che fanno
    ombra: il pavimento e, per ciò che sta appeso o appoggiato, il muro dietro (y = 0)."""

    def __init__(self, name, cut=1.0, atlas=False, ground=True, wall=False):
        rng.seed(zlib.crc32(name.encode()))      # ogni pezzo il suo caso: rifarne uno non rimescola gli altri
        self.name, self.cut, self.atlas, self.ground, self.wall = name, cut, atlas, ground, wall
        self.bm = bmesh.new()
        self.color = self.bm.loops.layers.float_color.new("Color")
        self.uv = self.bm.loops.layers.uv.new("UV") if atlas else None

    # --- base: facce coi loro colori e il loro posto nell'atlante ---

    def _add(self, tmp, value, cut=None, uvs=None, smooth=True, raw=False):
        """Copia `tmp` nel pezzo. `value(punto, normale)` → luce, tinta, terra; `uvs[faccia][angolo]` già nell'atlante."""
        cut = self.cut if cut is None else cut
        tmp.verts.index_update()
        verts = [self.bm.verts.new(v.co) for v in tmp.verts]
        for k, f in enumerate(tmp.faces):
            nf = self.bm.faces.new([verts[v.index] for v in f.verts])
            nf.smooth = smooth
            nf.tag = raw                 # niente ombra d'angolo
            nf.normal_update()
            for i, loop in enumerate(nf.loops):
                r, g, b = value(loop.vert.co, nf.normal)
                loop[self.color] = (min(max(r, 0), 1), min(max(g, 0), 1), min(max(b, 0), 1), cut)
                if self.uv:
                    loop[self.uv].uv = uvs[k][i]

    @staticmethod
    def cell_uv(mat, a, b):
        """(a, b) fra 0 e 1 dentro il riquadro di `mat` → UV dell'atlante."""
        k = CELLS[mat][0]
        a, b = MARGIN + min(max(a, 0), 1) * (1 - 2 * MARGIN), MARGIN + min(max(b, 0), 1) * (1 - 2 * MARGIN)
        return Vector(((k % 4 + a) / 4, 1 - (k // 4 + b) / 4))

    def _box_uv(self, tmp, local, mat, grain, fit=None):
        """Proiezione a scatola nello spazio del blocco: `grain` = asse della vena; `fit` = la faccia riempie il riquadro."""
        place_, ulen, vlen = CELLS[mat]
        out = []
        shift = (rng.random(), rng.random())
        for f in tmp.faces:
            pts = [local[v.index] for v in f.verts]
            n = Vector()
            for p, q in zip(pts, pts[1:] + pts[:1]):
                n += (p - pts[0]).cross(q - pts[0])
            axis = max(range(3), key=lambda i: abs(n[i]))
            axes = [i for i in range(3) if i != axis]
            v_axis = grain if grain in axes else axes[1]
            u_axis = axes[0] if axes[1] == v_axis else axes[1]
            lo = [min(p[i] for p in local) for i in range(3)]
            hi = [max(p[i] for p in local) for i in range(3)]
            span_u, span_v = max(hi[u_axis] - lo[u_axis], 1e-4), max(hi[v_axis] - lo[v_axis], 1e-4)
            su, sv = (1.0, 1.0) if fit else (min(span_u / ulen, 1.0), min(span_v / vlen, 1.0))
            out.append([self.cell_uv(mat, shift[0] * (1 - su) + (p[u_axis] - lo[u_axis]) / span_u * su,
                                     shift[1] * (1 - sv) + (hi[v_axis] - p[v_axis]) / span_v * sv) for p in pts])
        return out

    # --- forme ---

    def block(self, center, size, rot=0.0, bevel=0.025, jitter=0.02, tint=None, front=None, earth=0.0, tilt=0.0,
              matrix=None, keep=None, light=1.0, cut=None, mat=None, grain=None, fit=None, taper=None, deep=0.55):
        """Blocco smussato. `front` = direzione della faccia in luce (None = tutte); `keep` = solo le facce che guardano lì;
        `taper` = quanto si stringe in cima (x, y); `deep` = luce dei fianchi, quando c'è `front`."""
        tmp = bmesh.new()
        bmesh.ops.create_cube(tmp, size=1.0)
        for v in tmp.verts:
            t = taper if taper and v.co.z > 0 else (1, 1)
            v.co = Vector((v.co.x * size[0] * t[0], v.co.y * size[1] * t[1], v.co.z * size[2]))
            v.co += rand_dir() * jitter
        if bevel > 0:
            bmesh.ops.bevel(tmp, geom=tmp.edges[:], offset=min(bevel, min(size) * 0.32), segments=1, affect="EDGES", profile=0.6)
        tmp.verts.index_update()
        local = [v.co.copy() for v in tmp.verts]
        uvs = None
        m = matrix or (Matrix.Translation(center) @ Matrix.Rotation(rot, 4, "Z") @ Matrix.Rotation(tilt, 4, "X"))
        if self.atlas:
            grain = max(range(3), key=lambda i: size[i]) if grain is None else grain
            uvs = self._box_uv(tmp, local, mat, grain, fit)
        tmp.transform(m)
        tmp.normal_update()
        if keep is not None:
            gone = {f for f in tmp.faces if all(f.normal.dot(k) < 0.25 for k in keep)}
            if uvs:
                uvs = [u for f, u in zip(tmp.faces, uvs) if f not in gone]
            bmesh.ops.delete(tmp, geom=list(gone), context="FACES")
        shade = rng.random() if tint is None else tint
        c = Vector(center)
        half = Vector(size) * 0.5

        def value(p, n):
            lit = 1.0
            if front is not None:
                depth = (p - c).dot(front) / max(abs(half.dot(Vector((abs(front.x), abs(front.y), abs(front.z))))), 0.01)
                lit = 1.0 if depth > 0.62 else deep
            return lit * light, shade, earth

        self._add(tmp, value, cut, uvs)
        tmp.free()
        return self

    def rock(self, center, size, cuts=1, rough=0.12, square=0.55, rot=0.0, tint=None, earth=0.0, keep=None, light=1.0, cut=None,
             mat=None, matrix=None, flat=False, raw=False):
        """Masso: un cubo suddiviso, arrotondato (`square` 1 = resta squadrato) e bozzato. `raw` = niente ombra d'angolo: un sasso solo per terra
        coi fianchi neri non si leggeva, restava una «V»."""
        tmp = bmesh.new()
        bmesh.ops.create_cube(tmp, size=2.0)
        if cuts:
            bmesh.ops.subdivide_edges(tmp, edges=tmp.edges[:], cuts=cuts, use_grid_fill=True)
        seed = rng.uniform(0, 50)
        for v in tmp.verts:
            ball = v.co.normalized() * 1.12
            p = ball.lerp(v.co, square)
            p *= 1 + rough * lump(p, seed, 1.6) + rough * rng.uniform(-0.5, 0.5)
            if not cuts:                         # otto spigoli soli: storti, o sembra una scatola
                p += Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-1, 1))) * (0.12 + rough)
                if v.co.z > 0:
                    p.x, p.y = p.x * 0.74, p.y * 0.74
            v.co = Vector((p.x * size[0] / 2, p.y * size[1] / 2, p.z * size[2] / 2))
        tmp.verts.index_update()
        local = [v.co.copy() for v in tmp.verts]
        uvs = self._box_uv(tmp, local, mat, 2) if self.atlas else None
        tmp.transform(matrix or (Matrix.Translation(center) @ Matrix.Rotation(rot, 4, "Z")))
        tmp.normal_update()
        if keep is not None:
            gone = {f for f in tmp.faces if all(f.normal.dot(k) < 0.15 for k in keep)}
            if uvs:
                uvs = [u for f, u in zip(tmp.faces, uvs) if f not in gone]
            bmesh.ops.delete(tmp, geom=list(gone), context="FACES")
        shade = rng.random() if tint is None else tint
        self._add(tmp, lambda p, n: (light, shade, earth), cut, uvs, not flat, raw)
        tmp.free()

    def crag(self, center, size, rot=0.0, lean=(0.0, 0.0), cuts=2, planes=9, bite=0.24, square=0.55, tint=None, earth=0.0, light=1.0, keep=SEEN, cut=None, rough=0.03):
        """Pietra spaccata: un masso a cui piani a caso hanno portato via un pezzo. Facce larghe e spigoli vivi, mai una scatola né un
        sasso di fiume. `light` può dipendere dal punto."""
        tmp = bmesh.new()
        bmesh.ops.create_cube(tmp, size=2.0)
        bmesh.ops.subdivide_edges(tmp, edges=tmp.edges[:], cuts=cuts, use_grid_fill=True)
        chops = []
        for _ in range(planes):
            n = rand_dir().normalized()
            chops.append((n, 1.0 - rng.uniform(0.15, 1.0) * bite + 0.18 * max(abs(n.x), abs(n.y), abs(n.z)) ** 4))
        seed = rng.uniform(0, 50)
        for v in tmp.verts:
            q = (v.co.normalized() * 1.18).lerp(v.co, square)
            for n, d in chops:
                over = q.dot(n) - d
                if over > 0:
                    q -= n * over
            q *= 1 + rough * lump(q, seed, 2.2)
            v.co = Vector((q.x * size[0] / 2, q.y * size[1] / 2, q.z * size[2] / 2))
        tmp.transform(Matrix.Translation(center) @ Matrix.Rotation(rot, 4, "Z") @ Matrix.Rotation(lean[0], 4, "X") @ Matrix.Rotation(lean[1], 4, "Y"))
        tmp.normal_update()
        bmesh.ops.delete(tmp, geom=[f for f in tmp.faces if all(f.normal.dot(k) < 0.12 for k in keep)], context="FACES")
        shade = rng.random() if tint is None else tint
        self._add(tmp, lambda p, n: (light(p) if callable(light) else light, shade, earth), cut)
        tmp.free()

    def chunk(self, center, size, rot=0.0, lean=(0.0, 0.0), planes=9, bite=0.3, square=0.35, tint=None, earth=0.0, light=1.0, keep=SEEN + (BACK,), cut=None,
              worn=0.13, flat=(), ground=None, cuts=(), matrix=None):
        """Pietra spaccata di soli piani veri: un blocco a cui ne tolgono via un pezzo `planes` piani a caso, e niente facce sprecate su una faccia
        già piana (`crag` ne ha tre volte tante). `bite` = quanto entrano; `square` = quanto restano dritte le facce del blocco; `worn` = gli
        spigoli più corti di così spariscono; `flat` = le direzioni in cui la faccia resta piana e intera; `ground` = sotto quest'altezza non
        c'è niente (il piede sta nella terra); `cuts` = piani voluti, (normale, distanza) nel blocco fra −1 e 1."""
        tmp = bmesh.new()
        bmesh.ops.create_cube(tmp, size=2.0)
        turn = rng.uniform(0, TAU)
        chops = [(Vector(n).normalized(), d) for n, d in cuts]
        for i in range(planes):                    # sparsi attorno, mai due quasi uguali: prima gli spigoli in alto, che si vedono
            a = turn + i * 2.39996 + rng.uniform(-0.35, 0.35)
            up = 0.75 - 1.35 * (i + 0.5) / planes + rng.uniform(-0.12, 0.12)
            side = math.sqrt(max(1 - up * up, 0.05))
            n = Vector((math.cos(a) * side, math.sin(a) * side, up)).normalized()
            if any(n.dot(d) > 0.55 for d in flat):
                continue
            corner = abs(n.x) + abs(n.y) + abs(n.z)          # quanto il blocco arriva lontano da quella parte
            chops.append((n, 1.0 + (corner - 1.0) * square - rng.uniform(0.25, 1.0) * bite * (corner - 0.55)))
        for n, d in chops:
            got = bmesh.ops.bisect_plane(tmp, geom=tmp.verts[:] + tmp.edges[:] + tmp.faces[:], dist=1e-5, plane_co=n * d, plane_no=n, clear_outer=True)
            rim = [e for e in got["geom_cut"] if isinstance(e, bmesh.types.BMEdge)]
            if len(rim) > 2:
                bmesh.ops.contextual_create(tmp, geom=rim)
        for v in tmp.verts:
            v.co = Vector((v.co.x * size[0] / 2, v.co.y * size[1] / 2, v.co.z * size[2] / 2))
        bmesh.ops.remove_doubles(tmp, verts=tmp.verts[:], dist=worn * min(size))
        tmp.transform(matrix or Matrix.Translation(center) @ Matrix.Rotation(rot, 4, "Z") @ Matrix.Rotation(lean[0], 4, "X") @ Matrix.Rotation(lean[1], 4, "Y"))
        self._hull(tmp, keep, ground)
        shade = rng.random() if tint is None else tint
        self._add(tmp, lambda p, n: (light(p) if callable(light) else light, shade, earth(p) if callable(earth) else earth), cut)
        tmp.free()

    @staticmethod
    def _hull(tmp, keep, ground=None):
        """Toglie quello che non si vede: sotto `ground`, e le facce che non guardano da nessuna parte di `keep`."""
        if ground is not None:
            bmesh.ops.bisect_plane(tmp, geom=tmp.verts[:] + tmp.edges[:] + tmp.faces[:], dist=1e-5, plane_co=(0, 0, ground), plane_no=(0, 0, -1), clear_outer=True)
        bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces[:])
        tmp.normal_update()
        if keep is not None:
            bmesh.ops.delete(tmp, geom=[f for f in tmp.faces if all(f.normal.dot(k) < 0.12 for k in keep)], context="FACES")

    def laid(self, center, size, turn=0.0, sides=7, tilt=(0.0, 0.0), worn=0.06, belly=0.86, tint=None, earth=0.0, light=1.0, cut=None, ragged=0.2, dip=0.0):
        """Pietra posata di piatto, come nei muri a secco: contorno storto, fianchi pieni, spigolo consumato, dorso piano dove la luce si ferma. Il
        fondo non c'è: poggia sempre su qualcosa. `belly` = quanto è più stretta al piede; `dip` = quanto il dorso è incavato."""
        w, d, h = size
        turns = [(i + rng.uniform(-0.28, 0.28)) / sides * TAU for i in range(sides)]
        ways = [rng.uniform(1 - ragged, 1 + ragged * 0.4) for _ in range(sides)]
        def ring(k, z, off=0.0, wob=0.0):
            return [Vector((math.cos(a) * (w / 2 * r * k - off), math.sin(a) * (d / 2 * r * k - off), z + rng.uniform(-wob, wob))) for a, r in zip(turns, ways)]
        rings = [ring(belly, -h / 2), ring(1.0, h * 0.5 - worn - h * rng.uniform(0.0, 0.18), 0.0, h * 0.06), ring(1.0, h / 2, worn * 1.2, h * 0.05), [Vector((0, 0, h / 2 - dip))] * sides]
        m = Matrix.Translation(center) @ Matrix.Rotation(turn, 4, "Z") @ Matrix.Rotation(tilt[0], 4, "X") @ Matrix.Rotation(tilt[1], 4, "Y")
        shade = rng.random() if tint is None else tint
        self.loft(rings, lambda p, n: (light(p) if callable(light) else light, shade, earth(p) if callable(earth) else earth), matrix=m, cut=cut)

    def berm(self, outline, out, high, ragged=0.35):
        """Terra che si è ammucchiata al piede di una cosa: dal contorno (antiorario) della pietra, alta `high`, scende storta fin sotto il
        pavimento, larga `out`. È la stessa terra del suolo, con la luce dipinta: l'ombra a raggi ne anneriva l'orlo, che sta sotto terra."""
        a, b, n = rng.uniform(0, TAU), rng.uniform(0, TAU), len(outline)
        rows = [[], [], []]
        for i in range(n):
            t = i / n * TAU
            before, here, after = (Vector(outline[(i + k) % n]) for k in (-1, 0, 1))
            away = (after - before).normalized()
            away = Vector((away.y, -away.x))
            k = 1 + ragged * (0.6 * math.sin(2 * t + a) + 0.4 * math.sin(3 * t + b)) + rng.uniform(-0.12, 0.12)
            h = high * (1 + 0.45 * math.sin(2 * t + b) + rng.uniform(-0.15, 0.15))
            for row, d, z in zip(rows, (0.0, out * 0.42 * k, out * k), (h, h * 0.42, -0.045)):
                row.append(Vector((here.x + away.x * d, here.y + away.y * d, z)))
        self.loft(rows[::-1], lambda p, n: (1.0 if p.z < high * 0.2 else 0.62 + 0.3 * max(0.0, 1 - p.z / high), 0.35, 0.95), raw=True)

    def groove(self, line, z, wide, tint, matrix=None):
        """Il solco dello scalpello attorno a una figura in rilievo: nero contro la figura, si perde nella lastra. `line` in senso antiorario."""
        line, rows, dark = [Vector((x, y, z)) for x, y in line], ([], []), set()
        for i, here in enumerate(line):
            t = (line[min(i + 1, len(line) - 1)] - line[max(i - 1, 0)]).normalized()
            out = Vector((t.y, -t.x, 0))
            rows[0].append(here + out * wide)
            rows[1].append(here - out * wide * 0.5)
            dark.add(tuple(round(c, 4) for c in rows[1][-1]))
        self.loft(rows, lambda p, n: (0.12 if tuple(round(c, 4) for c in p) in dark else 0.9, tint, 0.0), matrix=matrix, closed=False, raw=True)

    def flag(self, outline, top, light=1.0, tint=None, earth=0.0, bevel=0.03, sag=0.0, tilt=(0.0, 0.0), foot=-0.045, rim=0.42, side=0.8):
        """Lastra di pavimento: contorno (antiorario) visto da sopra, dorso consumato, orlo che scende nella terra. Sotto non c'è niente.
        `rim` = quanta terra c'è sull'orlo (lo shader la sfrangia con la trama), `side` = luce del fianco."""
        c = Vector((sum(p[0] for p in outline) / len(outline), sum(p[1] for p in outline) / len(outline)))
        n = len(outline)
        tmp = bmesh.new()

        def ring(shrink, z, wobble=0.0):
            out = []
            for p in outline:
                d = Vector((p[0], p[1])) - c
                q = c + d * max(0.0, 1 - shrink / max(d.length, 0.05))
                out.append(tmp.verts.new((q.x, q.y, z + (q.x - c.x) * tilt[0] + (q.y - c.y) * tilt[1] + rng.uniform(-wobble, wobble))))
            return out

        base, edge = ring(0.0, foot), ring(bevel * 1.5, top, 0.004)
        mid = tmp.verts.new((c.x, c.y, top - sag))
        for i in range(n):
            j = (i + 1) % n
            tmp.faces.new([base[i], base[j], edge[j], edge[i]])
            tmp.faces.new([edge[i], edge[j], mid])
        shade = rng.random() if tint is None else tint
        inner = {tuple(v.co): max(earth, rim) for v in edge} | {tuple(v.co): 0.95 for v in base}
        self._add(tmp, lambda p, nn: (light * (side if inner.get(tuple(p), 0) > 0.9 else 1.0), shade, inner.get(tuple(p), earth)))
        tmp.free()

    def grid(self, points, value, mat=None, fit=(1.0, 1.0), cut=None, both=False, flip=False, raw=False, plan=None):
        """Superficie da una griglia di punti (righe di uguale lunghezza). `fit` = quanta parte del riquadro copre;
        `plan` = (metri di traverso, metri lungo la vena): la trama si stende in pianta e non si tira dove la griglia si allarga."""
        for turned in ((False, True) if both else (flip,)):
            tmp = bmesh.new()
            rows = [[tmp.verts.new(p) for p in row] for row in points]
            uvs = []
            h, w = len(rows) - 1, len(rows[0]) - 1
            for j in range(h):
                for i in range(w):
                    q = [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]
                    if turned:
                        q.reverse()
                    tmp.faces.new([rows[y][x] for x, y in q])
                    if self.atlas:
                        uvs.append([self.cell_uv(mat, points[y][x].x / plan[0] + 0.5, points[y][x].y / plan[1] + 0.5) if plan else self.cell_uv(mat, x / w * fit[0], y / h * fit[1]) for x, y in q])
            tmp.normal_update()
            self._add(tmp, value, cut, uvs, raw=raw)
            tmp.free()

    def lathe(self, profile, segments, value, at=(0, 0, 0), mat=None, matrix=None, cut=None, wobble=0.0):
        """Solido di rotazione: profilo (raggio, altezza) dal basso."""
        ways = [1 + rng.uniform(-wobble, wobble) for _ in range(segments)]
        rings = [[Vector((math.cos(i / segments * TAU) * r * ways[i], math.sin(i / segments * TAU) * r * ways[i], z)) for i in range(segments)]
                 for r, z in profile]
        long = [0.0]
        for (r0, z0), (r1, z1) in zip(profile, profile[1:]):
            long.append(long[-1] + math.hypot(r1 - r0, z1 - z0))
        self.loft(rings, value, mat, matrix or Matrix.Translation(at), cut, long)

    def disc(self, rings, sides, value, mat, wobble=0.12):
        """Macchia piatta (acqua, ghiaccio, cera): anelli (raggio, altezza) da fuori a dentro, trama stesa in pianta."""
        a, b, c = (rng.uniform(0, TAU) for _ in range(3))
        ways = [1 + wobble * (0.5 * math.sin(2 * t + a) + 0.35 * math.sin(3 * t + b) + 0.2 * math.sin(5 * t + c)) for t in (i / sides * TAU for i in range(sides))]
        tmp = bmesh.new()
        big = rings[0][0] * (1 + wobble)
        rows = [[tmp.verts.new((math.cos(i / sides * TAU) * r * ways[i], math.sin(i / sides * TAU) * r * ways[i], z)) for i in range(sides)] for r, z in rings]
        for a, b in zip(rows, rows[1:]):
            for i in range(sides):
                j = (i + 1) % sides
                tmp.faces.new([a[i], a[j], b[j], b[i]])
        tmp.faces.new(rows[-1])
        tmp.normal_update()
        self._add(tmp, value, None, [[self.cell_uv(mat, 0.5 + v.co.x / big / 2, 0.5 - v.co.y / big / 2) for v in f.verts] for f in tmp.faces])
        tmp.free()

    def loft(self, rings, value, mat=None, matrix=None, cut=None, long=None, closed=True, raw=False):
        """Pelle fra anelli di punti (antiorari visti dalla cima). `long` = metri lungo il pezzo per ogni anello."""
        tmp = bmesh.new()
        n = len(rings[0])
        built = [[tmp.verts.new(ring[0])] * n if all((p - ring[0]).length < 1e-6 for p in ring) else [tmp.verts.new(p) for p in ring]
                 for ring in rings]        # un anello chiuso su un punto è una punta
        if long is None:
            long = [0.0]
            for a, b in zip(rings, rings[1:]):
                long.append(long[-1] + (sum(a, Vector()) / n - sum(b, Vector()) / n).length + 1e-4)
        uvs = []
        if self.atlas:
            _, ulen, vlen = CELLS[mat]
            around = max(sum((a - b).length for a, b in zip(r, r[1:] + r[:1])) for r in rings)
            su, sv = min(around / ulen, 1.0), min(long[-1] / vlen, 1.0)
            ou, ov = rng.random() * (1 - su), rng.random() * (1 - sv)
        for j in range(len(built) - 1):
            for i in range(n if closed else n - 1):
                k = (i + 1) % n
                corners = [built[j][i], built[j][k], built[j + 1][k], built[j + 1][i]]
                keep = [q for q in range(4) if corners[q] is not corners[q - 1]]
                if len(keep) < 3:
                    continue
                tmp.faces.new([corners[q] for q in keep])
                if self.atlas:
                    # andata e ritorno: niente salto dove l'anello si chiude
                    u = [ou + su * (1 - abs(2 * x / n - 1)) for x in (i, i + 1, i + 1, i)]
                    v = [ov + sv * (1 - long[y] / long[-1]) for y in (j, j, j + 1, j + 1)]
                    uvs.append([self.cell_uv(mat, u[q], v[q]) for q in keep])
        if matrix:
            tmp.transform(matrix)
        tmp.normal_update()
        self._add(tmp, value, cut, uvs, raw=raw)
        tmp.free()

    def tube(self, path, radii, segments, value, mat=None, matrix=None, cut=None, flat=1.0, cap=True):
        """Tubo lungo una linea di punti; `flat` = schiacciato lungo il secondo asse."""
        path = [Vector(p) for p in path]
        rings, side = [], None
        for i, p in enumerate(path):
            t = (path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]).normalized()
            if side is None:
                side = t.cross(UP if abs(t.z) < 0.9 else FRONT).normalized()
            side = (side - t * side.dot(t)).normalized()
            other = t.cross(side)
            r = radii[i] if isinstance(radii, (list, tuple)) else radii
            rings.append([p + side * math.cos(k / segments * TAU) * r + other * math.sin(k / segments * TAU) * r * flat for k in range(segments)])
        if cap:
            rings = [[path[0]] * segments] + rings + [[path[-1]] * segments]
        self.loft(rings, value, mat, matrix, cut)

    def ribbon(self, path, width, thick, normal, value, mat=None, matrix=None, cut=None, tip=1.0, ridge=False):
        """Fascia in rilievo su una faccia: dorso smussato e due fianchi. `normal` = da che parte sporge; `thick` anche per punto;
        `ridge` = a schiena d'asino, due sole facce: da lontano è lo stesso rilievo."""
        path = [Vector(p) for p in path]
        normal = Vector(normal)
        last = len(path) - 1
        rings = []
        for i, p in enumerate(path):
            t = (path[min(i + 1, last)] - path[max(i - 1, 0)]).normalized()
            side = t.cross(normal).normalized()
            w = (width[i] if isinstance(width, (list, tuple)) else width) / 2 * (tip if i in (0, last) else 1.0)
            h = thick[i] if isinstance(thick, (list, tuple)) else thick
            rings.append([p - side * w, p + normal * h, p + side * w] if ridge else [p - side * w, p - side * w * 0.62 + normal * h, p + side * w * 0.62 + normal * h, p + side * w])
        self.loft(rings, value, mat, matrix, cut, closed=False)

    # --- finitura ---

    def _shade(self, strength, reach, rays):
        """Ombra d'angolo nei vertici: raggi dal punto, quanto è chiuso entro `reach` metri. Va a moltiplicare R."""
        self.bm.verts.ensure_lookup_table()
        world = self.bm.copy()
        lo = [min(v.co[i] for v in world.verts) - 2 for i in range(3)]
        hi = [max(v.co[i] for v in world.verts) + 2 for i in range(3)]
        if self.ground:
            world.faces.new([world.verts.new((x, y, -0.02)) for x, y in ((lo[0], lo[1]), (hi[0], lo[1]), (hi[0], hi[1]), (lo[0], hi[1]))])
        if self.wall:
            world.faces.new([world.verts.new((x, 0.02, z)) for x, z in ((lo[0], lo[2]), (hi[0], lo[2]), (hi[0], hi[2]), (lo[0], hi[2]))])
        tree = BVHTree.FromBMesh(world)
        world.free()
        dirs = []
        for i in range(rays):                      # emisfero pesato col coseno
            r, a = math.sqrt((i + 0.5) / rays), i * 2.39996
            dirs.append(Vector((math.cos(a) * r, math.sin(a) * r, math.sqrt(1 - r * r))))
        done = {}
        for v in self.bm.verts:
            v.normal_update()
        for f in self.bm.faces:
            if f.tag:
                continue
            for loop in f.loops:
                n = (f.normal + loop.vert.normal * 0.6).normalized()
                key = (loop.vert.index, round(n.x, 1), round(n.y, 1), round(n.z, 1))
                if key not in done:
                    m = n.to_track_quat("Z", "Y").to_matrix()
                    start = loop.vert.co + n * 0.015
                    shut = 0.0
                    for d in dirs:
                        hit = tree.ray_cast(start, m @ d, reach)
                        if hit[0] is not None:
                            shut += 1 - hit[3] / reach
                    done[key] = max(0.0, 1 - shut / rays * strength)
                c = loop[self.color]
                loop[self.color] = (c[0] * done[key], c[1], c[2], c[3])

    def _crown(self, painted, least=0.9, above=0.25):
        """Cime chiare: dall'alto si vedono soprattutto quelle, e la luce ci arriva. L'ombra d'angolo lì non scende sotto `least` di com'era dipinto;
        le cime dei muri (A = 0) no, devono perdersi nel buio."""
        for f in self.bm.faces:
            if f.tag:
                continue
            for loop in f.loops:
                c = loop[self.color]
                if c[3] < 0.25:
                    continue
                n = (f.normal + loop.vert.normal * 0.6).normalized()
                up = min(max((n.z - 0.35) / 0.3, 0.0), 1.0) * min(max((loop.vert.co.z - above + 0.1) / 0.1, 0.0), 1.0)
                loop[self.color] = (max(c[0], painted[loop.index] * least * up), c[1], c[2], c[3])

    def done(self, sharp=0.9, shade=1.25, reach=0.55, rays=28):
        if shade:
            self.bm.verts.index_update()
            k = 0
            for f in self.bm.faces:
                for loop in f.loops:
                    loop.index = k
                    k += 1
            painted = [loop[self.color][0] for f in self.bm.faces for loop in f.loops]
            self._shade(shade, reach, rays)
            if LIGHT_TOPS:
                self._crown(painted)
        mesh = bpy.data.meshes.new(self.name)
        flat = [f for f in self.bm.faces if f.calc_area() < 1e-7]
        bmesh.ops.delete(self.bm, geom=flat, context="FACES")
        self.bm.to_mesh(mesh)
        self.bm.free()
        obj = bpy.data.objects.new(self.name, mesh)
        bpy.context.scene.collection.objects.link(obj)
        mesh.set_sharp_from_angle(angle=sharp)
        mod = obj.modifiers.new("n", "WEIGHTED_NORMAL")
        mod.keep_sharp = True
        mesh.calc_loop_triangles()
        STATS.append((self.name, len(mesh.loop_triangles), self.atlas, tuple(round(d, 2) for d in obj.dimensions)))
        return obj


def around(r, sides=11, oval=(1.0, 1.0)):
    """Contorno tondo, antiorario (`berm`)."""
    return [(math.cos(i / sides * TAU) * r * oval[0], math.sin(i / sides * TAU) * r * oval[1]) for i in range(sides)]


def plain(light=1.0, tint=0.5, earth=0.0):
    return lambda p, n: (light, tint, earth)


def climbs(p):
    """Terra che è salita sul piede di una pietra: lo shader ne sfrangia l'orlo con la trama."""
    return 0.95 * min(max(1.0 - p.z / 0.34, 0.0), 1.0)


def grow(z0, z1, tint=0.5, low=0.55, earth=0.0):
    """Più scuro in basso: da `low` a z0 fino a 1 a z1."""
    return lambda p, n: (low + (1 - low) * min(max((p.z - z0) / (z1 - z0), 0), 1), tint, earth)
