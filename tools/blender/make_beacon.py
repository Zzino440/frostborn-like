"""Pira di vetta: base di pietre, catasta quadrata di tronchi incrociati e pali a cono nel mezzo.

Uso (Blender headless):
  blender --background --factory-startup --python tools/blender/make_beacon.py -- <out.glb> <ruin_campfire_base_model.glb>

Dal fuoco spento delle rovine vengono solo le forme delle pietre, alleggerite. Nessuna texture nel .glb: i materiali hanno solo il nome e in Godot l'import li sostituisce con quelli che il
gioco ha già in memoria (log e log_end = tronchi dei muri, stone = roccia del terreno).
Nodi: Stones, Logs (catasta), Poles (pali: senza, la pira sembra a metà), FireTop (vuoto, dove si accende).
Origine al centro della base, 1 unità = 1 metro. Stampa "STATS".
"""
import math
import os
import random
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

LAYERS = 7
STEP = 0.212               # un giro di tronchi ogni tanto in altezza: un po' meno del diametro, come se fossero intaccati
SIDE = (0.64, 0.42)        # distanza dell'asse dei tronchi dal centro, primo e ultimo giro
LOG_R = (0.132, 0.106)     # raggio, primo e ultimo giro
OVER = 0.19                # quanto spuntano oltre l'incrocio
FLOOR = 0.33               # quota su cui poggia la catasta
HEIGHT = 2.6
POLES = 8
SIDES = 8
ROCK_TILE = 1.5            # m di roccia per ripetizione della texture
STONE_FACES = 0.62         # quota di triangoli tenuta nelle pietre

out, stones_path = sys.argv[sys.argv.index("--") + 1:][:2]
rng = random.Random(11)
bpy.ops.wm.read_factory_settings(use_empty=True)
materials = {name: bpy.data.materials.new(name) for name in ("log", "log_end", "stone")}


class Shape:
    """Un nodo in costruzione: facce con UV, colore dei vertici (moltiplica la texture) e materiale."""

    def __init__(self, name: str, slots: tuple):
        self.name, self.slots, self.bm = name, slots, bmesh.new()
        self.uv = self.bm.loops.layers.uv.new("UVMap")
        self.color = self.bm.loops.layers.float_color.new("Col")

    def face(self, points: list, uvs: list, shades: list, slot: str, smooth: bool = True) -> None:
        face = self.bm.faces.new([self.bm.verts.new(p) for p in points])
        face.material_index, face.smooth = self.slots.index(slot), smooth
        for loop, uv, shade in zip(face.loops, uvs, shades):
            loop[self.uv].uv = uv
            loop[self.color] = (*shade, 1.0)

    def finish(self, sharp: float, closed: bool = True) -> int:
        bmesh.ops.remove_doubles(self.bm, verts=self.bm.verts[:], dist=1e-4)
        if closed:
            bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces[:])     # verso fuori: la neve guarda le normali
        mesh = bpy.data.meshes.new(self.name)
        self.bm.to_mesh(mesh)
        self.bm.free()
        mesh.set_sharp_from_angle(angle=math.radians(sharp))
        for slot in self.slots:
            mesh.materials.append(materials[slot])
        mesh.color_attributes.active_color_index = 0
        mesh.color_attributes.render_color_index = 0
        bpy.context.scene.collection.objects.link(bpy.data.objects.new(self.name, mesh))
        mesh.calc_loop_triangles()
        co = np.array([v.co[:] for v in mesh.vertices])
        print(f"PART {self.name}: tris={len(mesh.loop_triangles)} lo={np.round(co.min(0), 2)} hi={np.round(co.max(0), 2)}")
        return len(mesh.loop_triangles)


def shaded(point: Vector, tint: float) -> tuple:
    """Più scuro verso il cuore della catasta e verso terra (occlusione finta); sopra la catasta torna chiaro."""
    inside = min(1.0, max(abs(point.x), abs(point.y)) / 0.55) ** 1.5
    above = min(1.0, max(0.0, (point.z - 1.45) / 0.5))
    low = min(1.0, max(0.0, (point.z - 0.2) / 0.5))
    k = tint * (0.4 + 0.6 * max(inside, above)) * (0.72 + 0.28 * low)
    return (k, k, k)


def log(shape: Shape, a: Vector, b: Vector, ra: float, rb: float, cut: tuple, sides: int = SIDES, rings: int = 2) -> None:
    """Tronco da `a` a `b`, con le teste smussate a colpi d'accetta (`cut` = lunghezza dello smusso alle due teste)."""
    along = (b - a).normalized()
    side = along.cross(Vector((0, 0, 1)) if abs(along.z) < 0.8 else Vector((1, 0, 0))).normalized()
    up = side.cross(along)
    length, tint = (b - a).length, rng.uniform(0.82, 1.12)
    roll, u0, v0 = rng.uniform(0, 6.28), rng.random(), rng.random()
    wrap = max(0.35, ra / 0.16)      # il muro usa tutta la texture attorno a un raggio di 0,16
    stops = [(0.0, 0.62)] + [(cut[0] + (length - cut[0] - cut[1]) * i / rings, 1.0) for i in range(rings + 1)] + [(length, 0.62)]
    loops = []
    for i, (s, squeeze) in enumerate(stops):
        inner = 1 < i < len(stops) - 2
        radius = (ra + (rb - ra) * s / length) * squeeze * (rng.uniform(0.94, 1.07) if inner else 1.0)
        middle = a + along * s + (side * rng.uniform(-0.014, 0.014) + up * rng.uniform(-0.014, 0.014) if inner else Vector())
        ring = []
        for k in range(sides):
            angle = roll + 2 * math.pi * k / sides
            chop = 1.0 if squeeze == 1.0 else rng.uniform(0.8, 1.15)
            slant = 0.0 if squeeze == 1.0 else rng.uniform(-0.02, 0.02)
            ring.append(middle + along * slant + (side * math.cos(angle) + up * math.sin(angle)) * radius * chop)
        loops.append((s, ring))
    disc = lambda k, r: (0.5 + r * math.cos(2 * math.pi * k / sides), 0.5 + r * math.sin(2 * math.pi * k / sides))
    for i in range(len(loops) - 1):
        (s0, r0), (s1, r1) = loops[i], loops[i + 1]
        head = i in (0, len(loops) - 2)
        for k in range(sides):
            n = (k + 1) % sides
            points = [r0[k], r0[n], r1[n], r1[k]]
            if head:     # smusso: legno chiaro degli anelli
                inner, outer = (0.24, 0.37) if i == 0 else (0.37, 0.24)
                uvs = [disc(k, inner), disc(k + 1, inner), disc(k + 1, outer), disc(k, outer)]
            else:
                uvs = [(u0 + s0 / 2, v0 + wrap * k / sides), (u0 + s0 / 2, v0 + wrap * (k + 1) / sides),
                       (u0 + s1 / 2, v0 + wrap * (k + 1) / sides), (u0 + s1 / 2, v0 + wrap * k / sides)]
            shape.face(points, uvs, [shaded(p, tint) for p in points], "log_end" if head else "log")
    for ring, flip in ((loops[0][1], True), (loops[-1][1], False)):
        order = list(range(sides))[::-1] if flip else list(range(sides))
        shape.face([ring[k] for k in order], [disc(k, 0.24) for k in order], [shaded(ring[k], tint) for k in order], "log_end")


# --- Pietre: forme del fuoco spento, rimesse attorno in due giri --------------------------------------------------
bpy.ops.import_scene.gltf(filepath=stones_path)
source = next(o for o in bpy.data.objects if o.type == "MESH")
source.data.transform(source.matrix_world)
source.matrix_world.identity()
bm = bmesh.new()
bm.from_mesh(source.data)
bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-4)
bm.to_mesh(source.data)
bm.free()
source.data.materials.clear()
bpy.context.view_layer.objects.active = source
source.select_set(True)
bpy.ops.object.mode_set(mode="EDIT")
bpy.ops.mesh.separate(type="LOOSE")
bpy.ops.object.mode_set(mode="OBJECT")
shapes = []
for piece in [o for o in bpy.data.objects if o.type == "MESH"]:
    points = np.array([v.co[:] for v in piece.data.vertices])
    size = np.ptp(points, axis=0)
    if len(piece.data.polygons) < 100 or size[2] < 0.12 or max(size[:2]) > 0.62 or size[2] > 0.2:
        continue     # rametti, cenere e tronchetti
    less = piece.modifiers.new("less", "DECIMATE")
    less.ratio = STONE_FACES
    mesh = piece.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
    middle = Vector((points.min(0) + points.max(0)) / 2)
    turn = Matrix.Rotation(-math.atan2(middle.y, middle.x), 3, "Z")     # col lato esterno verso +X
    local = [turn @ (v.co - middle) for v in mesh.vertices]
    size = np.ptp(np.array([p[:] for p in local]), axis=0)
    shapes.append(([Vector((p.x / size[0], p.y / size[1], p.z / size[2])) for p in local], [list(f.vertices) for f in mesh.polygons]))
bpy.data.batch_remove(list(bpy.data.objects))
print(f"STONES {len(shapes)} forme, facce {[len(s[1]) for s in shapes]}")

stones = Shape("Stones", ("stone",))


def stone(at: Vector, size: tuple, angle: float, shape: tuple) -> None:
    turn = Matrix.Rotation(angle, 3, "Z") @ Matrix.Rotation(rng.uniform(-0.09, 0.09), 3, "Y")
    tint, shift = rng.uniform(0.68, 0.92), Vector((rng.random(), rng.random(), rng.random()))
    points = [at + turn @ Vector((p.x * size[0], p.y * size[1], p.z * size[2])) for p in shape[0]]
    for face in shape[1]:
        corners = [points[i] for i in face]
        normal = (corners[1] - corners[0]).cross(corners[2] - corners[0])
        axis = max(range(3), key=lambda i: abs(normal[i]))
        plane = [i for i in range(3) if i != axis]
        uvs = [(p[plane[0]] / ROCK_TILE + shift[0], p[plane[1]] / ROCK_TILE + shift[1]) for p in corners]
        shades = []
        for p in corners:
            k = tint * (0.5 + 0.5 * min(1.0, max(0.0, p.z) / 0.16)) * (0.55 + 0.45 * min(1.0, max(0.0, (p.xy.length - 0.45) / 0.35)))
            shades.append((k, k, k * 0.98))
        stones.face(corners, uvs, shades, "stone")


for count, radius, height, depth, base in ((10, 0.97, 0.34, 0.44, -0.03), (7, 0.62, 0.36, 0.40, 0.02)):
    for i in range(count):
        angle = 2 * math.pi * (i + rng.uniform(-0.12, 0.12)) / count + count
        width = 2 * math.pi * radius / count * rng.uniform(0.98, 1.12)
        tall = height * rng.uniform(0.82, 1.08)
        at = Vector((math.cos(angle) * radius, math.sin(angle) * radius, base + tall / 2))
        stone(at, (depth * rng.uniform(0.9, 1.1), width, tall), angle, shapes[(i * 3 + count) % len(shapes)])

spin = [2 * math.pi * k / 10 for k in range(10)]      # fondo scuro: tra i tronchi non si vede il prato
stones.face([Vector((math.cos(a) * 0.66, math.sin(a) * 0.66, FLOOR - 0.1)) for a in spin],
            [(math.cos(a) * 0.44, math.sin(a) * 0.44) for a in spin], [(0.3, 0.3, 0.3)] * 10, "stone")

# --- Catasta -----------------------------------------------------------------------------------------------------
logs = Shape("Logs", ("log", "log_end"))
for layer in range(LAYERS):
    t = layer / (LAYERS - 1)
    side, radius = SIDE[0] + (SIDE[1] - SIDE[0]) * t, LOG_R[0] + (LOG_R[1] - LOG_R[0]) * t
    z = FLOOR + LOG_R[0] * 0.8 + layer * STEP
    spots = [-side, side] + ([rng.uniform(-0.1, 0.1)] if layer < LAYERS - 1 else [])
    for at in spots:
        reach = side + OVER + rng.uniform(-0.05, 0.07)
        skew, dip = rng.uniform(-0.035, 0.035), rng.uniform(-0.012, 0.012)
        ends = [Vector((-reach, at - skew, z - dip)), Vector((reach + rng.uniform(-0.05, 0.05), at + skew, z + dip))]
        if layer % 2:
            ends = [Vector((p.y, p.x, p.z)) for p in ends]
        if rng.random() < 0.5:
            ends.reverse()
        log(logs, ends[0], ends[1], radius * rng.uniform(1.0, 1.1), radius * rng.uniform(0.86, 0.96), (0.05, 0.05))

# --- Pali a cono, che spuntano dalla catasta ----------------------------------------------------------------------
poles = Shape("Poles", ("log", "log_end"))
for i in range(POLES):
    angle = 2 * math.pi * (i + rng.uniform(-0.15, 0.15)) / POLES
    foot = Vector((math.cos(angle) * 0.36, math.sin(angle) * 0.36, FLOOR + 0.55))
    cross = Vector((math.cos(angle + 1.9) * 0.10, math.sin(angle + 1.9) * 0.10, rng.uniform(1.88, 2.05)))
    lean = (cross - foot).normalized()
    top = HEIGHT if i == 2 else rng.uniform(2.2, 2.52)
    log(poles, foot, foot + lean * ((top - foot.z) / lean.z), 0.088 * rng.uniform(0.9, 1.1), 0.062, (0.03, 0.13), 6, 1)

total = stones.finish(38, closed=False) + logs.finish(42) + poles.finish(42)
fire = bpy.data.objects.new("FireTop", None)
fire.location = (0, 0, FLOOR + LAYERS * STEP - 0.05)
bpy.context.scene.collection.objects.link(fire)
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", use_selection=False, export_yup=True, export_apply=True,
                          export_vertex_color="ACTIVE", export_all_vertex_colors=False)
print(f"STATS tris={total} fuoco={fire.location.z:.2f} file_mb={os.path.getsize(out) / 1048576:.2f}")
