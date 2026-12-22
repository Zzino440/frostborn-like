"""Kit dell'interno dei tumuli (docs/dungeon.md → «Il kit»): muri a secco, nicchie, pavimento di lastre, pilastri, portali,
scale, sarcofago col coperchio, porta ad anelli, grata, braciere, torcia, urne, lastre a scatto, ascia a pendolo.
Tutto fatto qui, blocco per blocco, senza modelli generati. La pietra non ha UV: la proietta lo shader
(game/world/barrow/barrow_stone.gdshader), che legge dai colori dei vertici:
  R = luce che arriva nella fessura (0 in fondo ai giunti, 1 in faccia) · G = tinta del blocco · B = quanto è terra o muschio ·
  A = cosa fa quando sta fra la camera e il PG: 1 si abbassa (muri), 0,5 resta com'è (cose basse), 0 sparisce (architravi).
Uso: blender --background --factory-startup --python tools/blender/make_barrow_kit.py -- <uscita.glb>
Assi di Blender: la faccia dei muri guarda -Y, cioè +Z in Godot; origine a terra, al centro della faccia. Stampa "STATS".
"""
import math
import random
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

out = sys.argv[sys.argv.index("--") + 1]
rng = random.Random(11)
bpy.ops.wm.read_factory_settings(use_empty=True)

WALL_H = 2.6
CELL = 2.0


class Piece:
    """Una mesh del kit: blocchi smussati con i colori dei vertici già dentro."""

    def __init__(self, name, cut=1.0):
        self.name = name
        self.cut = cut
        self.bm = bmesh.new()
        self.color = self.bm.loops.layers.float_color.new("Color")

    def paint(self, faces, fn, cut):
        for f in faces:
            for loop in f.loops:
                r, g, b = fn(loop.vert.co, f.normal)
                loop[self.color] = (min(max(r, 0), 1), min(max(g, 0), 1), min(max(b, 0), 1), cut)

    def block(self, center, size, rot=0.0, bevel=0.025, jitter=0.02, tint=None, front=None, earth=0.0, tilt=0.0,
              matrix=None, keep=None, light=1.0, cut=None):
        """Blocco di pietra. `front` = direzione della faccia in luce (None = tutte); `keep` = solo le facce che guardano lì."""
        tmp = bmesh.new()
        bmesh.ops.create_cube(tmp, size=1.0)
        for v in tmp.verts:
            v.co = Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
            v.co += Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-1, 1))) * jitter
        if bevel > 0:
            bmesh.ops.bevel(tmp, geom=tmp.edges[:], offset=min(bevel, min(size) * 0.32), segments=1, affect="EDGES", profile=0.6)
        m = matrix or (Matrix.Translation(center) @ Matrix.Rotation(rot, 4, "Z") @ Matrix.Rotation(tilt, 4, "X"))
        tmp.transform(m)
        tmp.normal_update()
        if keep is not None:
            gone = [f for f in tmp.faces if all(f.normal.dot(k) < 0.25 for k in keep)]
            bmesh.ops.delete(tmp, geom=gone, context="FACES")
        shade = rng.random() if tint is None else tint
        c = Vector(center)
        half = Vector(size) * 0.5

        def value(p, n):
            deep = 1.0
            if front is not None:
                depth = (p - c).dot(front) / max(abs(half.dot(Vector((abs(front.x), abs(front.y), abs(front.z))))), 0.01)
                deep = 1.0 if depth > 0.62 else 0.22
            return deep * light, shade, earth

        self._add(tmp, value, cut)
        tmp.free()
        return self

    def _add(self, tmp, value, cut=None):
        index = {}
        for v in tmp.verts:
            index[v.index] = self.bm.verts.new(v.co)
        faces = []
        for f in tmp.faces:
            nf = self.bm.faces.new([index[v.index] for v in f.verts])
            nf.normal_update()
            nf.smooth = True
            faces.append(nf)
        self.paint(faces, value, self.cut if cut is None else cut)

    def grid(self, points, value):
        """Superficie da una griglia di punti (righe di uguale lunghezza)."""
        tmp = bmesh.new()
        rows = [[tmp.verts.new(p) for p in row] for row in points]
        for a, b in zip(rows, rows[1:]):
            for i in range(len(a) - 1):
                tmp.faces.new([a[i], a[i + 1], b[i + 1], b[i]])
        tmp.verts.index_update()
        tmp.normal_update()
        self._add(tmp, value)
        tmp.free()

    def lathe(self, profile, segments, value, at=(0, 0, 0)):
        """Solido di rotazione: profilo (raggio, altezza) dal basso."""
        tmp = bmesh.new()
        rings = []
        for r, z in profile:
            rings.append([tmp.verts.new((at[0] + math.cos(i / segments * math.tau) * r, at[1] + math.sin(i / segments * math.tau) * r,
                                         at[2] + z)) for i in range(segments)])
        for a, b in zip(rings, rings[1:]):
            for i in range(segments):
                j = (i + 1) % segments
                tmp.faces.new([a[i], a[j], b[j], b[i]])
        tmp.verts.index_update()
        tmp.normal_update()
        self._add(tmp, value)
        tmp.free()

    def done(self, sharp=0.9):
        mesh = bpy.data.meshes.new(self.name)
        self.bm.to_mesh(mesh)
        self.bm.free()
        obj = bpy.data.objects.new(self.name, mesh)
        bpy.context.scene.collection.objects.link(obj)
        mesh.set_sharp_from_angle(angle=sharp)
        mod = obj.modifiers.new("n", "WEIGHTED_NORMAL")
        mod.keep_sharp = True
        mesh.calc_loop_triangles()
        print("STATS", self.name, len(mesh.loop_triangles))
        return obj


FRONT = Vector((0, -1, 0))
UP = Vector((0, 0, 1))
SEEN = (FRONT, UP, Vector((1, 0, 0)), Vector((-1, 0, 0)))
FACE = (FRONT, UP)      # i muri: i fianchi delle lastre stanno nei giunti, non si vedono


def courses(piece, x0, x1, z0, z1, y=0.0, depth=0.3, hole=None):
    """Muro a secco fra x0–x1 e z0–z1: corsi di altezza diversa, lastre di lunghezza diversa, giunti sfalsati."""
    z = z0
    row = 0
    while z < z1 - 0.05:
        h = rng.choice((0.15, 0.19, 0.24, 0.3)) if row else 0.34
        h = min(h, z1 - z)
        if z1 - z - h < 0.09:
            h = z1 - z
        x = x0
        while x < x1 - 0.02:
            w = rng.uniform(0.34, 0.95) * (0.8 if h < 0.18 else 1.0)
            if x1 - x - w < 0.24:
                w = x1 - x
            cx, cz = x + w / 2, z + h / 2
            if not (hole and hole[0] - 0.02 < cx < hole[1] + 0.02 and cz < hole[2]):
                out_by = rng.uniform(-0.05, 0.035)
                floor_dark = 0.62 + 0.38 * min(1.0, cz / 0.8)
                piece.block((cx, y + depth / 2 + out_by, cz), (w - 0.022, depth, h - 0.02), jitter=0.013, bevel=0.022,
                            front=FRONT, keep=FACE, tilt=rng.uniform(-0.03, 0.03), light=floor_dark,
                            earth=rng.choice((0, 0, 0, 0.0, 0.25, 0.5)) if cz > 1.7 or cz < 0.3 else 0.0)
            x += w
        z += h
        row += 1


def earth_top(piece, x0, x1, z=WALL_H, back=1.5, y=0.0):
    """Terra e zolle sopra il muro, che sfumano nel buio verso l'esterno."""
    rows = []
    for j in range(5):
        t = j / 4
        rows.append([Vector((x0 + (x1 - x0) * i / 4, y + 0.06 + t * back,
                             z + 0.02 + (0.16 * math.sin(t * 2.2) + rng.uniform(-0.03, 0.05) if 0 < i < 4 or j else 0.0)
                             + (0.1 * math.sin(t * 2.2) if i in (0, 4) else 0))) for i in range(5)])
    piece.grid(rows, lambda p, n: (max(0.0, 0.85 - (p.y - y) / back * 0.95), 0.4, 1.0))


# --- muri -------------------------------------------------------------------------------------------------------------
for k in range(3):
    p = Piece(f"wall_{k}")
    courses(p, -1, 1, 0, WALL_H)
    earth_top(p, -1, 1)
    p.done()

# mezzo modulo (1 m) per pareggiare le misure
p = Piece("wall_half")
courses(p, -0.5, 0.5, 0, WALL_H)
earth_top(p, -0.5, 0.5)
p.done()

# bordo basso verso la camera: un corso solo (il muro intero nasconderebbe il PG e non si vedrebbe mai)
p = Piece("ledge", 0.5)
x = -1.0
while x < 0.98:
    w = rng.uniform(0.4, 0.8)
    if 1.0 - x - w < 0.3:
        w = 1.0 - x
    p.block((x + w / 2, 0.17 + rng.uniform(-0.02, 0.02), 0.13), (w - 0.02, 0.34, 0.3), bevel=0.035, jitter=0.02, keep=(UP, FRONT, -FRONT), light=0.8,
            earth=rng.choice((0, 0, 0.3)))
    x += w
rows = [[Vector((-1 + i, 0.32 + 0.42 * j, 0.2 - 0.02 * j)) for i in range(3)] for j in range(5)]
p.grid(rows, lambda c, n: (max(0.0, 0.8 - (c.y - 0.3) / 1.5), 0.4, 1.0))
p.done()

# fregio e lastra scolpita: una faccia liscia per le incisioni (barrow_sign.gdshader)
p = Piece("frieze")
p.block((0, 0.04, 1.5), (1.92, 0.24, 0.66), front=FRONT, keep=SEEN, tint=0.9, bevel=0.04, jitter=0.012)
p.done()
p = Piece("slab")
p.block((0, 0.02, 1.35), (1.3, 0.3, 1.3), front=FRONT, keep=SEEN, tint=0.95, bevel=0.07, jitter=0.03)
p.done()

# nicchia: due montanti, architrave, fondo buio; dentro ci sta un corpo in piedi
p = Piece("niche")
courses(p, -1, -0.62, 0, WALL_H)
courses(p, 0.62, 1, 0, WALL_H)
courses(p, -0.62, 0.62, 2.32, WALL_H)
for side in (-1, 1):
    p.block((side * 0.61, 0.1, 1.04), (0.2, 0.36, 2.08), front=FRONT, keep=SEEN, tint=0.75, jitter=0.02, bevel=0.035)
p.block((0, 0.08, 2.2), (1.46, 0.42, 0.26), front=FRONT, keep=SEEN, tint=0.8, jitter=0.02, bevel=0.04)
p.block((0, 0.35, 0.05), (1.04, 0.95, 0.1), keep=SEEN, tint=0.5, bevel=0.02, light=0.8)
for q, light in ((((-0.52, 0.12, 0), (-0.52, 0.86, 0), 2.1), 0.5), (((0.52, 0.86, 0), (0.52, 0.12, 0), 2.1), 0.5),
                 (((-0.52, 0.86, 0), (0.52, 0.86, 0), 2.1), 0.3)):
    a, b, h = q
    rows = [[Vector(a).lerp(Vector(b), i / 3) + UP * (h * j / 4) for i in range(4)] for j in range(5)]
    p.grid(rows, lambda c, n, l=light: (l * (0.35 + 0.65 * max(0.0, 1 - c.y / 0.9)) * (0.6 + 0.4 * min(1, c.z)), 0.3, 0.0))
earth_top(p, -1, 1)
p.done()

# loculi: due ripiani con ossa coperte, per i muri dove non si sveglia nessuno
p = Piece("shelves")
courses(p, -1, -0.86, 0, WALL_H)
courses(p, 0.86, 1, 0, WALL_H)
courses(p, -0.86, 0.86, 0, 0.42)
courses(p, -0.86, 0.86, 2.14, WALL_H)
for z in (0.46, 1.3):
    p.block((0, 0.16, z), (1.78, 0.46, 0.13), front=FRONT, keep=SEEN, tint=0.7, bevel=0.03)
    rows = [[Vector((-0.86 + 1.72 * i / 3, 0.62, z + 0.05 + 0.8 * j / 3)) for i in range(4)] for j in range(4)]
    p.grid(rows, lambda c, n: (0.16, 0.3, 0.0))
    for side, d in ((-0.86, 1), (0.86, -1)):
        rows = [[Vector((side, 0.0 + 0.62 * (i if d > 0 else 1 - i), z + 0.05 + 0.8 * j / 2)) for i in (0, 1)] for j in range(3)]
        p.grid(rows, lambda c, n: (0.45 - 0.4 * c.y, 0.3, 0.0))
    # fagotto di lino: un corpo avvolto
    body = []
    for i in range(9):
        t = i / 8
        r = 0.17 * (0.55 + 0.6 * math.sin(math.pi * min(t * 1.15, 1.0))) * (1.0 if t < 0.8 else 0.8)
        body.append([Vector((-0.72 + 1.44 * t, 0.33 + math.cos(a) * r, z + 0.07 + abs(r * 0.75) + math.sin(a) * r * 0.75))
                     for a in [k / 7 * math.tau for k in range(8)]])
    p.grid(body, lambda c, n: (0.35 + 0.6 * max(0.0, -n.y * 0.6 + n.z * 0.6), 0.95, 0.35))
earth_top(p, -1, 1)
p.done()

# muro crepato della stanza nascosta: pietre scure e larghe, coi vuoti neri
p = Piece("wall_cracked")
for i, (x, z, w, h) in enumerate(((-0.62, 0.25, 0.62, 0.46), (0.05, 0.2, 0.62, 0.36), (0.66, 0.28, 0.5, 0.52), (-0.7, 0.7, 0.44, 0.36),
                                  (-0.14, 0.62, 0.56, 0.4), (0.5, 0.78, 0.6, 0.38), (-0.55, 1.15, 0.6, 0.42), (0.14, 1.08, 0.58, 0.36),
                                  (0.72, 1.2, 0.42, 0.36), (-0.2, 1.52, 0.66, 0.34), (0.5, 1.58, 0.6, 0.36), (-0.74, 1.58, 0.36, 0.36),
                                  (-0.5, 1.95, 0.62, 0.34), (0.2, 1.92, 0.62, 0.34), (0.75, 1.98, 0.36, 0.38))):
    p.block((x, 0.12 + rng.uniform(-0.1, 0.05), z), (w, 0.36, h), front=FRONT, tint=0.9, jitter=0.05, bevel=0.05,
            tilt=rng.uniform(-0.12, 0.12), rot=rng.uniform(-0.1, 0.1), light=1.1)
rows = [[Vector((-1 + 2 * i / 2, 0.42, 2.2 * j / 2)) for i in range(3)] for j in range(3)]
p.grid(rows, lambda c, n: (0.0, 0.0, 0.0))
p.done()

# --- pavimento: lastre irregolari ---------------------------------------------------------------------------------------
for k in range(4):
    p = Piece(f"floor_{k}", 0.5)
    y = -1.0
    while y < 0.98:
        d = rng.uniform(0.42, 0.78)
        if 1.0 - y - d < 0.34:
            d = 1.0 - y
        x = -1.0
        while x < 0.98:
            w = rng.uniform(0.46, 1.05)
            if 1.0 - x - w < 0.36:
                w = 1.0 - x
            z = rng.uniform(-0.016, 0.006)
            sunk = rng.random() < 0.08
            p.block((x + w / 2, y + d / 2, -0.06 + z - (0.03 if sunk else 0)), (w - 0.02, d - 0.02, 0.12), jitter=0.014, bevel=0.018,
                    front=UP, keep=(UP, FRONT), tilt=rng.uniform(-0.008, 0.008), earth=0.6 if sunk else rng.choice((0, 0, 0, 0.18)))
            x += w
        y += d
    # terra battuta fra le lastre
    rows = [[Vector((-1 + i, -1 + j, -0.045)) for i in range(3)] for j in range(3)]
    p.grid(rows, lambda c, n: (0.3, 0.3, 1.0))
    p.done()

# --- pilastri ------------------------------------------------------------------------------------------------------------
def pillar(name, height, broken=False):
    q = Piece(name)
    q.block((0, 0, 0.11), (1.02, 1.02, 0.24), tint=0.6, bevel=0.04, light=0.85)
    z = 0.22
    while z < height - 0.02:
        h = min(rng.uniform(0.34, 0.5), height - z)
        s = 0.74 - 0.05 * (z / height)
        q.block((rng.uniform(-0.012, 0.012), rng.uniform(-0.012, 0.012), z + h / 2), (s, s, h - 0.018), rot=rng.uniform(-0.03, 0.03),
                bevel=0.045, jitter=0.014, light=0.7 + 0.3 * min(1, z / 0.8))
        z += h
    if broken:
        q.block((0.05, 0.02, z + 0.08), (0.6, 0.6, 0.26), tilt=0.22, jitter=0.07, bevel=0.06, tint=0.8)
        for a, r, s in ((0.4, 0.85, 0.34), (2.1, 0.8, 0.26), (4.0, 0.9, 0.42), (5.2, 0.78, 0.22)):
            q.block((math.cos(a) * r, math.sin(a) * r, s * 0.32), (s * 1.3, s, s * 0.7), rot=a * 1.7, jitter=0.05, bevel=0.05)
    else:
        q.block((0, 0, height + 0.12), (1.0, 1.0, 0.26), tint=0.7, bevel=0.05)
    return q.done()


pillar("pillar", 2.3)
pillar("pillar_broken", 0.95, True)
pillar("pillar_low", 1.25)

# --- portale fra due stanze: due monoliti e un architrave, col passaggio profondo 1,5 m ------------------------------------
p = Piece("arch")
for side in (-1, 1):
    p.block((side * 1.28, 0.02, 1.1), (0.52, 0.56, 2.2), tint=0.85, bevel=0.07, jitter=0.045, front=FRONT, light=0.95)
    p.block((side * 1.28, 1.28, 1.1), (0.52, 0.5, 2.2), tint=0.6, bevel=0.07, jitter=0.04, light=0.6)
    rows = [[Vector((side * 1.1, 0.2 + 0.9 * (i / 3 if side < 0 else 1 - i / 3), 2.2 * j / 4)) for i in range(4)] for j in range(5)]
    p.grid(rows, lambda c, n: (0.45, 0.4, 0.0))
p.block((0, 0.0, 2.42), (3.3, 0.66, 0.5), tint=0.9, bevel=0.09, jitter=0.05, front=FRONT, cut=0.0)
p.block((0, 1.2, 2.42), (3.1, 0.6, 0.46), tint=0.5, bevel=0.08, jitter=0.04, light=0.5, cut=0.0)
p.done()

# soglia: lastra larga sotto il portale
p = Piece("sill", 0.5)
p.block((0, 0.7, -0.05), (2.4, 1.7, 0.12), tint=0.8, bevel=0.03, front=UP)
p.done()

# --- scala d'ingresso: 10 gradini, scende verso +Y (Godot −Z) -----------------------------------------------------------------
p = Piece("stairs", 0.5)
for i in range(10):
    z = 2.4 - i * 0.24
    x = -1.2
    while x < 1.18:
        w = rng.uniform(0.6, 1.1)
        if 1.2 - x - w < 0.4:
            w = 1.2 - x
        p.block((x + w / 2, 0.18 + i * 0.36, z - 0.2), (w - 0.02, 0.42, 0.4), front=UP, keep=(UP, FRONT, -FRONT), bevel=0.03, jitter=0.015,
                light=0.8 + 0.2 * (1 - i / 9), earth=0.35 * (1 - i / 9))
        x += w
p.done()

# --- sarcofago e coperchio ---------------------------------------------------------------------------------------------------
p = Piece("sarcophagus", 0.5)
W, L, H = 1.25, 2.5, 0.85
p.block((0, 0, 0.09), (W + 0.3, L + 0.3, 0.2), tint=0.5, bevel=0.05, light=0.8)
for side in (-1, 1):
    p.block((side * (W / 2 - 0.09), 0, 0.2 + (H - 0.2) / 2), (0.18, L, H - 0.2), tint=0.8, bevel=0.035, jitter=0.012)
    p.block((0, side * (L / 2 - 0.09), 0.2 + (H - 0.2) / 2), (W - 0.36, 0.18, H - 0.2), tint=0.8, bevel=0.03, jitter=0.01)
    for y in (-0.92, 0, 0.92):
        p.block((side * (W / 2 + 0.03), y, 0.2 + (H - 0.2) / 2), (0.1, 0.16, H - 0.2), tint=1.0, bevel=0.03, jitter=0.01)
rows = [[Vector((-W / 2 + W * i / 2, -L / 2 + L * j / 2, 0.24)) for i in range(3)] for j in range(3)]
p.grid(rows, lambda c, n: (0.1, 0.2, 0.3))
p.done()

p = Piece("lid", 0.5)
p.block((0, 0, 0.09), (W + 0.2, L + 0.2, 0.18), tint=0.95, bevel=0.05, jitter=0.02)
p.block((0, 0, 0.22), (W - 0.12, L - 0.14, 0.12), tint=0.85, bevel=0.05, jitter=0.012)
p.block((0, 0, 0.31), (0.3, L - 0.5, 0.1), tint=1.0, bevel=0.04, jitter=0.01)
p.done()

# --- porta ad anelli: cornice, tre anelli, mozzo ----------------------------------------------------------------------------------
R = 1.32
p = Piece("ringdoor_frame")
STONES = 14
for i in range(STONES):
    a = math.pi * (i + 0.5) / STONES
    m = Matrix.Translation((math.cos(a) * (R + 0.24), 0.02, R + 0.02 + math.sin(a) * (R + 0.24))) @ Matrix.Rotation(-a, 4, "Y")
    p.block((0, 0, 0), (0.44, 0.62, math.pi * (R + 0.26) / STONES - 0.025), matrix=m, tint=0.7 + 0.3 * (i % 2), bevel=0.04, jitter=0.016)
for side in (-1, 1):
    p.block((side * (R + 0.26), 0.02, 0.66), (0.46, 0.62, 1.32), tint=0.85, bevel=0.06, jitter=0.03)
courses(p, -3, -R - 0.42, 0, WALL_H + 0.45, y=0.1)
courses(p, R + 0.42, 3, 0, WALL_H + 0.45, y=0.1)
p.block((0, 0.12, 2 * R + 0.68), (3.4, 0.5, 0.34), tint=0.9, bevel=0.07, jitter=0.03, front=FRONT)
earth_top(p, -3, 3, WALL_H + 0.45, 1.6, 0.1)
p.done()


def ring(name, r0, r1, thick, tint):
    q = Piece(name)
    seg = 48
    b = 0.022
    prof = ((r0, 0.0), (r0, -thick + b), (r0 + b, -thick), (r1 - b, -thick), (r1, -thick + b), (r1, 0.0))
    tmp = bmesh.new()
    rows = [[tmp.verts.new((math.cos(i / seg * math.tau) * r, y, math.sin(i / seg * math.tau) * r)) for i in range(seg)] for r, y in prof]
    for a, bb in zip(rows, rows[1:]):
        for i in range(seg):
            j = (i + 1) % seg
            tmp.faces.new([a[i], a[j], bb[j], bb[i]])
    tmp.verts.index_update()
    bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces)
    tmp.normal_update()
    if sum(f.normal.dot(FRONT) for f in tmp.faces) < 0:
        bmesh.ops.reverse_faces(tmp, faces=tmp.faces)
        tmp.normal_update()
    q._add(tmp, lambda c, n: (1.0 if c.y < -thick + 0.03 else 0.3, tint, 0.0))
    tmp.free()
    # tacche che dividono l'anello in sei
    for i in range(6):
        a = i / 6 * math.tau + math.tau / 12
        m = Matrix.Rotation(-a, 4, "Y") @ Matrix.Translation(((r0 + r1) / 2, -thick - 0.004, 0))
        q.block((0, 0, 0), (r1 - r0 - 0.05, 0.03, 0.035), matrix=m, tint=0.1, bevel=0.008, jitter=0.0, light=0.35)
    return q.done()


ring("ring_outer", 0.94, R - 0.01, 0.16, 0.75)
ring("ring_middle", 0.56, 0.925, 0.21, 0.55)
ring("ring_inner", 0.2, 0.545, 0.26, 0.85)
p = Piece("ring_hub")
p.lathe([(0.19, 0.0), (0.19, 0.27), (0.15, 0.31), (0.001, 0.33)], 16, lambda c, n: (1.0, 0.95, 0.0))
hub = p.done()
hub.data.transform(Matrix.Rotation(math.radians(90), 4, "X"))
p = Piece("ringdoor_back")
rows = [[Vector((-R + 2 * R * i / 4, 0.02, 2 * R * j / 4)) for i in range(5)] for j in range(5)]
p.grid(rows, lambda c, n: (0.0, 0.0, 0.0))
p.done()

# --- grata di ferro -------------------------------------------------------------------------------------------------------------------
p = Piece("grate")
for i in range(9):
    x = -1.0 + 2.0 * i / 8
    p.block((x, 0, 1.08), (0.065, 0.065, 2.16), rot=math.radians(45), bevel=0.012, jitter=0.004, tint=0.4)
    p.block((x, 0, 2.2), (0.075, 0.075, 0.16), rot=math.radians(45), bevel=0.03, jitter=0.004, tint=0.8)
for z in (0.3, 1.1, 1.85):
    p.block((0, -0.045, z), (2.16, 0.035, 0.09), bevel=0.01, jitter=0.004, tint=0.6)
    for i in range(9):
        p.block((-1.0 + 2.0 * i / 8, -0.075, z), (0.045, 0.03, 0.045), bevel=0.012, jitter=0.0, tint=1.0)
p.done()

# --- fuoco: braciere di pietra e ferro, torcia a muro ----------------------------------------------------------------------------------------
p = Piece("brazier", 0.5)
p.block((0, 0, 0.08), (0.62, 0.62, 0.16), bevel=0.04, tint=0.5)
p.lathe([(0.2, 0.14), (0.15, 0.3), (0.15, 0.55), (0.24, 0.68), (0.42, 0.78), (0.46, 0.92), (0.4, 0.93), (0.34, 0.86), (0.001, 0.84)], 14,
        lambda c, n: (0.95 if c.z < 0.9 else 0.6, 0.7, 0.0))
p.done()
p = Piece("coals", 0.5)
for i in range(16):
    a, r = rng.uniform(0, math.tau), rng.uniform(0, 0.29)
    p.block((math.cos(a) * r, math.sin(a) * r, 0.89 + rng.uniform(0, 0.05)), (0.13, 0.11, 0.09), rot=rng.uniform(0, 3), bevel=0.025, jitter=0.02)
p.done()
p = Piece("torch_iron", 0.0)
p.block((0, -0.04, 1.55), (0.12, 0.05, 0.36), bevel=0.015, jitter=0.003, tint=0.4)
p.block((0, -0.16, 1.5), (0.05, 0.22, 0.05), bevel=0.01, jitter=0.0, tint=0.5)
p.lathe([(0.05, 1.5), (0.085, 1.58), (0.11, 1.72), (0.09, 1.72), (0.05, 1.62)], 8, lambda c, n: (0.9, 0.5, 0.0), at=(0, -0.27, 0))
p.done()
p = Piece("torch_wood", 0.0)
p.lathe([(0.03, 1.3), (0.045, 1.6), (0.05, 1.72), (0.075, 1.76), (0.08, 1.92), (0.05, 1.98), (0.001, 1.98)], 7, lambda c, n: (0.9, 0.3, 0.0), at=(0, -0.27, 0))
p.done()

# --- urne ----------------------------------------------------------------------------------------------------------------------------------------
for k, prof in enumerate((((0.001, 0.0), (0.13, 0.0), (0.15, 0.04), (0.25, 0.22), (0.27, 0.34), (0.2, 0.47), (0.12, 0.53), (0.12, 0.57), (0.16, 0.62), (0.12, 0.62), (0.09, 0.5)),
                          ((0.001, 0.0), (0.17, 0.0), (0.2, 0.05), (0.3, 0.16), (0.31, 0.24), (0.24, 0.34), (0.2, 0.37), (0.23, 0.42), (0.18, 0.42), (0.15, 0.32)),
                          ((0.001, 0.0), (0.1, 0.0), (0.12, 0.05), (0.17, 0.3), (0.18, 0.5), (0.13, 0.66), (0.09, 0.72), (0.13, 0.8), (0.09, 0.8), (0.06, 0.68)))):
    p = Piece(f"urn_{k}", 0.5)
    top = prof[-2][1]
    p.lathe(prof, 14, lambda c, n, t=top: ((0.25 if math.hypot(c.x, c.y) < 0.13 and c.z > t * 0.75 else 0.95) * (0.55 + 0.45 * min(1, c.z / 0.2)), 0.5, 0.0))
    p.done(1.2)
p = Piece("shard", 0.5)
rows = [[Vector((-0.09 + 0.18 * i / 2, -0.03 + 0.05 * abs(i - 1), -0.07 + 0.14 * j)) for i in range(3)] for j in range(2)]
p.grid(rows, lambda c, n: (0.9, 0.5, 0.0))
rows.reverse()
p.grid(rows, lambda c, n: (0.6, 0.5, 0.0))
p.done()

# --- trappole ---------------------------------------------------------------------------------------------------------------------------------------
p = Piece("plate", 0.5)
p.block((0, 0, 0.0), (1.3, 1.3, 0.12), tint=1.0, bevel=0.05, jitter=0.012, front=UP)
p.done()
p = Piece("vent", 0.5)
for i in range(5):
    p.block((-0.56 + 0.28 * i, 0, -0.02), (0.09, 1.3, 0.09), bevel=0.015, jitter=0.004, tint=0.4)
for side in (-1, 1):
    p.block((0, side * 0.66, -0.02), (1.4, 0.12, 0.12), bevel=0.02, jitter=0.01, tint=0.6)
    p.block((side * 0.68, 0, -0.02), (0.12, 1.3, 0.12), bevel=0.02, jitter=0.01, tint=0.6)
rows = [[Vector((-0.7 + 0.7 * i, -0.7 + 0.7 * j, -0.04)) for i in range(3)] for j in range(3)]
p.grid(rows, lambda c, n: (0.05, 0.0, 0.0))
p.done()
p = Piece("dart_face")      # testa di bestia che sputa dardi: muso, arcate, bocca nera
p.block((0, 0.05, 1.05), (0.72, 0.3, 0.86), tint=0.9, bevel=0.1, jitter=0.02)
p.block((0, -0.14, 0.98), (0.34, 0.24, 0.5), tint=1.0, bevel=0.07, jitter=0.012)
for side in (-1, 1):
    p.block((side * 0.2, -0.14, 1.27), (0.24, 0.12, 0.1), tint=1.0, bevel=0.03, jitter=0.008, matrix=Matrix.Translation((side * 0.2, -0.14, 1.27)) @ Matrix.Rotation(side * -0.45, 4, "Y"))
    p.block((side * 0.33, -0.02, 1.52), (0.14, 0.16, 0.26), tint=0.8, bevel=0.05, jitter=0.01, matrix=Matrix.Translation((side * 0.33, -0.02, 1.52)) @ Matrix.Rotation(side * 0.4, 4, "Y"))
    p.block((side * 0.1, -0.27, 0.86), (0.05, 0.05, 0.13), tint=1.0, bevel=0.015, jitter=0.0)
p.block((0, -0.25, 0.87), (0.24, 0.05, 0.16), tint=0.0, bevel=0.03, jitter=0.0, light=0.0)
p.done()
p = Piece("axe_shaft", 0.5)      # origine al perno, in alto
p.block((0, 0, -0.95), (0.09, 0.09, 1.9), bevel=0.02, jitter=0.004, tint=0.4)
p.block((0, 0, 0), (0.5, 0.2, 0.2), bevel=0.05, jitter=0.01, tint=0.7)
p.done()
p = Piece("axe_blade", 0.5)
tmp = bmesh.new()
outline = [(0.0, -1.62), (0.2, -1.66), (0.42, -1.45), (0.66, -1.36), (0.78, -1.74), (0.74, -2.05), (0.5, -2.3), (0.22, -2.4), (0.0, -2.42)]
outline += [(-x, z) for x, z in reversed(outline[1:-1])]
center = tmp.verts.new((0, -0.075, -1.98)), tmp.verts.new((0, 0.075, -1.98))
inner = [[tmp.verts.new((x * 0.72, s * 0.06, -1.98 + (z + 1.98) * 0.72)) for x, z in outline] for s in (-1, 1)]
rim = [tmp.verts.new((x, 0, z)) for x, z in outline]
n = len(outline)
for i in range(n):
    j = (i + 1) % n
    tmp.faces.new([center[0], inner[0][i], inner[0][j]])
    tmp.faces.new([center[1], inner[1][j], inner[1][i]])
    tmp.faces.new([inner[0][i], rim[i], rim[j], inner[0][j]])
    tmp.faces.new([inner[1][i], inner[1][j], rim[j], rim[i]])
tmp.verts.index_update()
bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces)
tmp.normal_update()
p._add(tmp, lambda c, nn: (1.0, 1.0 if abs(c.y) < 0.02 else 0.35, 0.0))
tmp.free()
p.done(0.4)

# --- stele e pilastro da girare, catena, radici, macerie ------------------------------------------------------------------------------------------------
p = Piece("stele", 0.5)
p.block((0, 0, 0.09), (1.05, 0.62, 0.2), tint=0.5, bevel=0.05)
p.block((0, 0, 0.95), (0.86, 0.26, 1.62), tint=0.95, bevel=0.06, jitter=0.035, light=1.0)
p.done()
p = Piece("turnstone", 0.5)      # pilastro a tre facce: ogni 120° un segno
p.lathe([(0.56, 0.0), (0.56, 0.16), (0.5, 0.2)], 18, lambda c, nn: (0.8, 0.5, 0.0))
tmp = bmesh.new()
prof = ((0.40, 0.2), (0.46, 0.26), (0.46, 1.42), (0.40, 1.5), (0.001, 1.56))
rows = []
for r, z in prof:
    rows.append([])
    for i in range(3):
        for d in (-0.92, 0.92):     # tre facce larghe con gli spigoli smussati
            a = math.radians(-90 + 120 * i) + d * 0.86
            rows[-1].append(tmp.verts.new((math.cos(a) * r * 1.18, math.sin(a) * r * 1.18, z)))
for a, b in zip(rows, rows[1:]):
    for i in range(6):
        j = (i + 1) % 6
        tmp.faces.new([a[i], a[j], b[j], b[i]])
tmp.verts.index_update()
bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces)
tmp.normal_update()
p._add(tmp, lambda c, nn: (0.65 + 0.35 * min(1, c.z / 0.9), 0.9, 0.0))
tmp.free()
p.done(0.35)
for k in range(2):
    p = Piece(f"roots_{k}", 0.0)
    for i in range(4 + k * 2):
        x = rng.uniform(-0.85, 0.85)
        a = rng.uniform(-0.6, 0.6)
        length = rng.uniform(0.7, 1.7)
        r0 = rng.uniform(0.028, 0.05)
        rows = []
        for j in range(8):
            t = j / 7
            c = Vector((x + math.sin(t * 5 + i) * 0.09 + a * t * 0.6, -0.06 - 0.05 * math.sin(t * 3 + i), WALL_H + 0.05 - t * length))
            r = r0 * (1 - t * 0.85)
            rows.append([c + Vector((math.cos(q / 5 * math.tau) * r, math.sin(q / 5 * math.tau) * r, 0)) for q in range(6)])
        p.grid(rows, lambda c, nn: (0.8, 0.3, 1.0))
    p.done(1.5)
p = Piece("rubble", 0.5)
for i in range(11):
    a, r = rng.uniform(0, math.tau), rng.uniform(0.1, 0.8)
    s = rng.uniform(0.12, 0.36) * (1.25 - r * 0.6)
    p.block((math.cos(a) * r, math.sin(a) * r * 0.7, s * 0.3), (s * 1.3, s, s * 0.75), rot=rng.uniform(0, 3), tilt=rng.uniform(-0.3, 0.3), jitter=0.035, bevel=0.035)
p.done()
p = Piece("chain", 0.0)
for i in range(9):
    z = 2.2 - i * 0.115
    ang = 0 if i % 2 else math.radians(90)
    m = Matrix.Translation((0, -0.14, z)) @ Matrix.Rotation(ang, 4, "Z")
    for dx, dz, sx, sz in ((-0.035, 0, 0.022, 0.13), (0.035, 0, 0.022, 0.13), (0, 0.055, 0.07, 0.022), (0, -0.055, 0.07, 0.022)):
        p.block((0, 0, 0), (sx, 0.022, sz), matrix=m @ Matrix.Translation((dx, 0, dz)), bevel=0.006, jitter=0.0, tint=0.6)
p.lathe([(0.001, 1.02), (0.07, 1.04), (0.09, 1.1), (0.05, 1.16), (0.001, 1.17)], 8, lambda c, nn: (0.9, 0.8, 0.0), at=(0, -0.14, 0))
p.done()

for obj in bpy.data.objects:
    obj.select_set(True)
total = sum(len(o.data.loop_triangles) for o in bpy.data.objects)
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_apply=True, export_materials="NONE", export_yup=True,
                          export_vertex_color="ACTIVE", export_all_vertex_colors=True, export_animations=False)
print("STATS totale", total, "pezzi", len(bpy.data.objects))
