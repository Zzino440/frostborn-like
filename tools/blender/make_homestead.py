"""Pezzi della casa che lavora: orto, capanno del taglialegna, tettoia della legna, legna da ardere (docs/gameplay.md).

Uso (Blender headless):
  blender --background --factory-startup --python tools/blender/make_homestead.py -- assets/environment/buildings/homestead

Scrive i `_model_v01.glb` di build_garden, build_woodcutter, build_woodshed, build_chopping_block (la legna attorno: il ceppo è quello del
pino) e build_firewood_log, _half, _chips. Come make_raid_props.py:
nessuna texture nei .glb, i materiali hanno solo il nome e l'import di Godot li sostituisce con quelli del kit dei muri (wood_log,
wood_plank) e coi due di questa cartella (soil, wood_cut). Nelle texture del kit la venatura corre lungo U.
Origine a terra al centro, 1 unità = 1 metro, su = Z, davanti = -Y (in Godot +Z, verso la camera). Stampa "STATS".
"""
import math
import os
import random
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector, noise

out = sys.argv[sys.argv.index("--") + 1]
rng = random.Random(11)
LOG_R, LOG_LONG = 0.112, 0.66          # un legno della catasta (WoodPile usa le stesse misure)


class Shape:
    """Un nodo in costruzione: facce con UV, colore dei vertici e materiale."""

    def __init__(self, name: str, slots: tuple):
        self.name, self.slots, self.bm = name, slots, bmesh.new()
        self.uv = self.bm.loops.layers.uv.new("UVMap")
        self.color = self.bm.loops.layers.float_color.new("Col")

    def face(self, points, uvs, shades, slot, smooth=False):
        face = self.bm.faces.new([self.bm.verts.new(p) for p in points])
        face.material_index, face.smooth = self.slots.index(slot), smooth
        for loop, uv, shade in zip(face.loops, uvs, shades):
            loop[self.uv].uv = uv
            loop[self.color] = (*shade, 1.0)

    def log(self, a, b, r0, r1, shade=1.0, sides=8, bend=0.0, cut="wood_cut"):
        """Tronchetto da a a b, un po' storto (`bend`), con le teste tagliate."""
        a, b = Vector(a), Vector(b)
        turn = Vector((0, 0, 1)).rotation_difference(b - a)
        side = turn @ Vector((math.cos(a.x * 9), math.sin(a.x * 9), 0)) * bend
        rings = [(a, r0), ((a + b) / 2 + side, (r0 + r1) / 2 * rng.uniform(0.95, 1.06)), (b, r1)] if bend else [(a, r0), (b, r1)]
        off, spin = rng.random(), rng.random()
        tones = [rng.uniform(0.86, 1.08) * shade for _ in range(sides)]
        ring = lambda c, r: [c + turn @ Vector((math.cos(math.tau * k / sides) * r, math.sin(math.tau * k / sides) * r, 0)) for k in range(sides)]
        along = 0.0
        for (c0, q0), (c1, q1) in zip(rings, rings[1:]):
            low, high, step = ring(c0, q0), ring(c1, q1), (c1 - c0).length
            for k in range(sides):
                n = (k + 1) % sides
                v0, v1 = spin + 0.5 * k / sides, spin + 0.5 * (k + 1) / sides
                u0, u1 = off + along * 0.6, off + (along + step) * 0.6
                t0, t1 = (tones[k],) * 3, (tones[n],) * 3
                self.face([low[k], low[n], high[n], high[k]], [(u0, v0), (u0, v1), (u1, v1), (u1, v0)], [t0, t1, t1, t0], "wood_log", True)
            along += step
        for center, r, flip in ((a, r0, True), (b, r1, False)):
            points = ring(center, r)
            uvs = [(0.5 + 0.44 * math.cos(math.tau * k / sides), 0.5 + 0.44 * math.sin(math.tau * k / sides)) for k in range(sides)]
            if flip:
                points.reverse()
                uvs.reverse()
            self.face(points, uvs, [(shade,) * 3] * sides, cut)

    def board(self, a, b, wide, thick, shade=(1, 1, 1), up=(0, 0, 1)):
        """Asse da a a b (centro della faccia di sotto), larga `wide` di traverso e spessa `thick` verso `up`."""
        a, b = Vector(a), Vector(b)
        ahead = (b - a).normalized()
        side = ahead.cross(Vector(up)).normalized() * wide / 2
        top = side.cross(ahead).normalized() * thick
        length, off, row = (b - a).length, rng.random(), rng.randrange(8) / 8
        p = [a - side, a + side, b + side, b - side]
        q = [x + top for x in p]
        wear = [tuple(c * rng.uniform(0.9, 1.06) for c in shade) for _ in range(4)]
        u, v0, v1 = off + length * 0.5, row + 0.012, row + 0.112
        flat = [(off, v0), (off, v1), (u, v1), (u, v0)]
        self.face(q, flat, wear, "wood_plank")
        self.face(p[::-1], flat[::-1], [tuple(c * 0.6 for c in x) for x in wear], "wood_plank")
        for i in range(4):
            n = (i + 1) % 4
            edge = [(off, v0), (off + (p[n] - p[i]).length * 0.5, v0), (off + (p[n] - p[i]).length * 0.5, v0 + 0.03), (off, v0 + 0.03)]
            self.face([p[i], p[n], q[n], q[i]], edge, [tuple(c * 0.78 for c in shade)] * 4, "wood_plank")

    def finish(self, materials, closed=True):
        bmesh.ops.remove_doubles(self.bm, verts=self.bm.verts[:], dist=1e-5)
        if closed:                     # una superficie aperta (la terra) ha già il verso giusto
            bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces[:])
        mesh = bpy.data.meshes.new(self.name)
        self.bm.to_mesh(mesh)
        self.bm.free()
        for slot in self.slots:
            mesh.materials.append(materials[slot])
        obj = bpy.data.objects.new(self.name, mesh)
        bpy.context.scene.collection.objects.link(obj)
        mesh.calc_loop_triangles()
        return len(mesh.loop_triangles)


def start(*names):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    return {name: bpy.data.materials.new(name) for name in names}


def save(name, tris):
    path = os.path.join(out, name + ".glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_apply=True, export_vertex_color="ACTIVE", export_all_vertex_colors=True)
    print("STATS", name, "tris", tris, "bytes", os.path.getsize(path))


def roof(shape, half, front, back, z_front, z_back):
    """Falda che scende dietro: travetti sotto, assi per il lungo della pendenza, un secondo corso accavallato in basso."""
    slope = Vector((0, back - front, z_back - z_front))
    for x in (-half + 0.14, 0.0, half - 0.14):
        shape.log((x, front + 0.03, z_front - 0.045), (x, back - 0.03, z_back - 0.045), 0.035, 0.03, 0.8, 6)
    for course, (start_at, stop_at, lift) in enumerate(((0.0, 0.64, 0.035), (0.5, 1.04, 0.0))):
        x = -half
        while x < half - 0.03:
            wide = min(rng.uniform(0.15, 0.2), half - x)
            tone = rng.uniform(0.74, 1.08)
            shade = (tone, tone * rng.uniform(0.96, 1.02), tone * rng.uniform(0.9, 1.04))
            a = Vector((x + wide / 2, front, z_front)) + slope * (start_at + rng.uniform(-0.025, 0.02))
            b = Vector((x + wide / 2, front, z_front)) + slope * (stop_at + rng.uniform(-0.03, 0.03))
            lift_by = Vector((0, 0, lift + rng.uniform(0.0, 0.012)))
            shape.board(a + lift_by, b + lift_by, wide - 0.012, 0.026, shade)
            x += wide


# --- orto -------------------------------------------------------------------
materials = start("wood_log", "wood_cut", "soil")
frame = Shape("Frame", ("wood_log", "wood_cut"))
H = 0.79
for side in (-1, 1):
    frame.log((-0.9, side * H, 0.085), (0.9, side * (H + 0.012), 0.08), 0.082, 0.072, 1.05, 8, 0.012)
    frame.log((side * H, -0.88, 0.15), (side * (H - 0.01), 0.88, 0.145), 0.07, 0.078, 0.95, 8, 0.012)
for x in (-1, 1):
    for y in (-1, 1):
        frame.log((x * 0.69, y * 0.69, 0.0), (x * 0.685, y * 0.69, rng.uniform(0.27, 0.33)), 0.034, 0.028, 0.9, 6)
tris = frame.finish(materials)
soil = Shape("Soil", ("soil",))
N, HALF = 22, 0.76


def ground(x, y):
    """Quattro cumuli tondi, il solco in croce più basso."""
    hill = max(0.0, 1.0 - max(0.0, math.hypot(abs(x) - 0.37, abs(y) - 0.37) - 0.1) / 0.24)
    hill = hill * hill * (3 - 2 * hill)
    bumps = noise.noise(Vector((x * 9, y * 9, 1.7))) * 0.016 + noise.noise(Vector((x * 23, y * 23, 4.1))) * 0.009
    return 0.075 + 0.095 * hill + bumps, hill


for i in range(N):
    for j in range(N):
        points, uvs, shades = [], [], []
        for di, dj in ((0, 0), (1, 0), (1, 1), (0, 1)):
            x, y = (2 * (i + di) / N - 1) * HALF, (2 * (j + dj) / N - 1) * HALF
            z, hill = ground(x, y)
            tone = 0.5 + 0.42 * hill + noise.noise(Vector((x * 14, y * 14, 9.0))) * 0.16
            points.append((x, y, z))
            uvs.append((x * 0.62 + 0.31, y * 0.62 + 0.17))
            shades.append((tone, tone * 0.93, tone * 0.86))
        soil.face(points, uvs, shades, "soil", True)
tris += soil.finish(materials, False)
save("build_garden_model_v01", tris)

# --- capanno ----------------------------------------------------------------
materials = start("wood_log", "wood_cut", "wood_plank")
hut = Shape("Hut", ("wood_log", "wood_cut", "wood_plank"))
for x in (-0.74, 0.74):
    hut.log((x, 0.0, -0.06), (x * 0.985, 0.0, 1.72), 0.062, 0.05, 1.0, 8, 0.012)
    hut.log((x, 0.72, -0.06), (x * 0.985, 0.72, 1.24), 0.058, 0.05, 0.9, 8, 0.012)
    hut.log((x * 0.97, 0.02, 1.2), (x * 0.97, 0.4, 1.5), 0.028, 0.026, 0.85, 6)       # saetta
    for z in (0.42, 0.74):                                                              # sponde della catasta
        hut.board((x * 0.93, 0.02, z), (x * 0.93, 0.7, z - 0.02), 0.11, 0.022, (0.82, 0.8, 0.78), (-x, 0, 0))
hut.log((-0.86, -0.01, 1.7), (0.86, 0.01, 1.71), 0.05, 0.045, 0.95, 8, 0.01)
hut.log((-0.84, 0.72, 1.23), (0.84, 0.72, 1.24), 0.045, 0.042, 0.85, 8)
for y in (0.1, 0.52):                                                                   # i legni non toccano terra
    hut.log((-0.7, y, 0.05), (0.7, y, 0.05), 0.05, 0.048, 0.8, 6)
roof(hut, 0.87, -0.17, 0.92, 1.84, 1.24)
# cavalletto davanti, col tronco da tagliare di traverso
for x in (-0.62, -0.18):
    for lean in (-1, 1):
        hut.log((x, -0.5 + lean * 0.19, -0.02), (x, -0.5 - lean * 0.13, 0.56), 0.027, 0.024, 0.92, 6)
hut.log((-0.62, -0.5, 0.26), (-0.18, -0.5, 0.26), 0.02, 0.02, 0.85, 6)
hut.log((-0.8, -0.5, 0.485), (0.12, -0.5, 0.475), 0.092, 0.084, 1.08, 10, 0.006)
save("build_woodcutter_model_v01", hut.finish(materials))

# --- tettoia ----------------------------------------------------------------
materials = start("wood_log", "wood_cut", "wood_plank")
shed = Shape("Shed", ("wood_log", "wood_cut", "wood_plank"))
for x in (-0.74, 0.74):
    shed.log((x, -0.28, -0.06), (x, -0.28, 1.12), 0.055, 0.047, 1.0, 8, 0.01)
    shed.log((x, 0.36, -0.06), (x, 0.36, 0.86), 0.052, 0.046, 0.9, 8, 0.01)
    for z in (0.24, 0.5, 0.76):
        shed.board((x * 0.93, -0.26, z), (x * 0.93, 0.34, z - 0.015), 0.12, 0.022, (0.84, 0.81, 0.78), (-x, 0, 0))
for z in (0.3, 0.62):                                                                   # assi dietro
    shed.board((-0.76, 0.41, z), (0.76, 0.41, z + 0.01), 0.17, 0.024, (0.78, 0.76, 0.74), (0, 1, 0))
shed.log((-0.86, -0.28, 1.1), (0.86, -0.28, 1.11), 0.045, 0.042, 0.95, 8)
shed.log((-0.84, 0.36, 0.86), (0.84, 0.36, 0.86), 0.042, 0.04, 0.85, 8)
for y in (-0.2, 0.22):
    shed.log((-0.7, y, 0.05), (0.7, y, 0.05), 0.05, 0.048, 0.8, 6)
roof(shed, 0.87, -0.44, 0.54, 1.2, 0.84)
save("build_woodshed_model_v01", shed.finish(materials))

# --- legna ------------------------------------------------------------------
R, TALL, STEPS = 0.105, 0.36, 5


def split(shape, at, turn, tilt=0.0):
    """Mezzo ciocco, faccia spaccata verso +X; `tilt` = 90° lo sdraia con la spaccatura in alto."""
    place = Matrix.Translation(at) @ Matrix.Rotation(turn, 4, "Z") @ Matrix.Rotation(-tilt, 4, "Y")
    arc = [Vector((-math.sin(math.pi * k / STEPS) * R, -math.cos(math.pi * k / STEPS) * R, 0)) for k in range(STEPS + 1)]
    up = Vector((0, 0, TALL))
    put = lambda points: [place @ p for p in points]
    for k in range(STEPS):
        v0, v1 = 0.3 * k / STEPS, 0.3 * (k + 1) / STEPS
        shape.face(put([arc[k + 1], arc[k], arc[k] + up, arc[k + 1] + up]), [(0, v1), (0, v0), (0.22, v0), (0.22, v1)], [(1.1, 1.05, 1.0)] * 4, "wood_log", True)
    ring = [(0.5 + p.x / R * 0.44, 0.5 + p.y / R * 0.44) for p in arc]
    shape.face(put([p + up for p in arc][::-1]), ring[::-1], [(1, 1, 1)] * len(arc), "wood_cut")
    shape.face(put(arc), ring, [(1, 1, 1)] * len(arc), "wood_cut")
    shape.face(put([arc[0], arc[-1], arc[-1] + up, arc[0] + up]), [(0.1, 0.49), (0.86, 0.49), (0.86, 0.54), (0.1, 0.54)], [(1, 0.94, 0.84)] * 4, "wood_cut")   # gli anelli stirati: venatura per il lungo


def scatter(shape, many, near, far):
    """Schegge chiare a terra."""
    for _ in range(many):
        angle, away = rng.random() * math.tau, near + (far - near) * rng.random() ** 0.7
        c, turn, size = Vector((math.cos(angle) * away, math.sin(angle) * away, 0.014)), rng.random() * math.tau, rng.uniform(0.022, 0.05)
        a, b = Vector((math.cos(turn), math.sin(turn), rng.uniform(-0.2, 0.3))) * size, Vector((-math.sin(turn), math.cos(turn), 0)) * size * 0.4
        tone = rng.uniform(0.75, 1.0)
        shape.face([c - a - b, c + a - b * 0.5, c + a * 0.8 + b, c - a * 0.9 + b], [(0.45, 0.45), (0.55, 0.45), (0.55, 0.5), (0.45, 0.5)],
                   [(tone, tone * 0.95, tone * 0.85)] * 4, "wood_cut")


materials = start("wood_log", "wood_cut")                                              # un legno della catasta, sdraiato
log = Shape("Log", ("wood_log", "wood_cut"))
log.log((0, -LOG_LONG / 2, 0), (0, LOG_LONG / 2, 0), LOG_R, LOG_R * 0.97, 1.15, 9)
save("build_firewood_log_model_v01", log.finish(materials))

materials = start("wood_log", "wood_cut")                                              # mezzo ciocco: Bersi ne spacca due
half = Shape("Half", ("wood_log", "wood_cut"))
split(half, Vector((0, 0, 0)), 0.0)
save("build_firewood_half_model_v01", half.finish(materials))

materials = start("wood_cut")
chips = Shape("Chips", ("wood_cut",))
scatter(chips, 26, 0.3, 0.64)
save("build_firewood_chips_model_v01", chips.finish(materials, False))

materials = start("wood_log", "wood_cut")                                              # attorno al ceppo grande
heap = Shape("Splits", ("wood_log", "wood_cut"))
for x, y, z, turn, tilt in ((0.5, -0.34, 0.1, 0.5, 82), (0.42, -0.58, 0.1, 1.0, 95), (0.52, -0.42, 0.24, 1.9, 84), (-0.5, -0.4, 0.0, 2.2, 0), (-0.44, 0.42, 0.1, 2.5, 90)):
    split(heap, Vector((x, y, z)), turn, math.radians(tilt))
scatter(heap, 34, 0.36, 0.85)
save("build_chopping_block_model_v01", heap.finish(materials))
