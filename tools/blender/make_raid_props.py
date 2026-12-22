"""Oggetti dell'assalto alla base: corno di guerra sul palo e pali aguzzi.

Uso (Blender headless):
  blender --background --factory-startup --python tools/blender/make_raid_props.py -- <cartella>

Scrive <cartella>/build_war_horn_model_v01.glb e build_spikes_wood_model_v01.glb. Nessuna texture nei .glb: i materiali hanno solo il
nome e in Godot l'import li sostituisce con quelli del gioco (wood_log e wood_log_end = tronchi dei muri, iron = ferro, horn = corno,
colorato dai vertici). Origine a terra al centro, 1 unità = 1 metro, su = Z (glTF lo gira). Stampa "STATS".
"""
import math
import os
import random
import sys

import bmesh
import bpy
from mathutils import Matrix, Quaternion, Vector

out = sys.argv[sys.argv.index("--") + 1]
rng = random.Random(7)


class Shape:
    """Un nodo in costruzione: facce con UV, colore dei vertici e materiale."""

    def __init__(self, name: str, slots: tuple):
        self.name, self.slots, self.bm = name, slots, bmesh.new()
        self.uv = self.bm.loops.layers.uv.new("UVMap")
        self.color = self.bm.loops.layers.float_color.new("Col")

    def face(self, points, uvs, shades, slot, smooth=True):
        face = self.bm.faces.new([self.bm.verts.new(p) for p in points])
        face.material_index, face.smooth = self.slots.index(slot), smooth
        for loop, uv, shade in zip(face.loops, uvs, shades):
            loop[self.uv].uv = uv
            loop[self.color] = (*shade, 1.0)

    def tube(self, rings, slot, shades, sides=8, tile=1.0):
        """Tubo lungo gli anelli [(centro, giro, raggio)], con la texture che corre per il lungo."""
        along = 0.0
        for i in range(len(rings) - 1):
            (c0, q0, r0), (c1, q1, r1) = rings[i], rings[i + 1]
            step = (c1 - c0).length
            for k in range(sides):
                a0, a1 = math.tau * k / sides, math.tau * (k + 1) / sides
                p = [c0 + q0 @ Vector((math.cos(a0) * r0, math.sin(a0) * r0, 0)), c0 + q0 @ Vector((math.cos(a1) * r0, math.sin(a1) * r0, 0)),
                     c1 + q1 @ Vector((math.cos(a1) * r1, math.sin(a1) * r1, 0)), c1 + q1 @ Vector((math.cos(a0) * r1, math.sin(a0) * r1, 0))]
                u0, u1 = k / sides, (k + 1) / sides
                self.face(p, [(u0, along * tile), (u1, along * tile), (u1, (along + step) * tile), (u0, (along + step) * tile)],
                          [shades[i], shades[i], shades[i + 1], shades[i + 1]], slot)
            along += step

    def cap(self, center, turn, radius, slot, shade, sides=8, flip=False):
        ring = [center + turn @ Vector((math.cos(math.tau * k / sides) * radius, math.sin(math.tau * k / sides) * radius, 0)) for k in range(sides)]
        uvs = [(0.5 + 0.48 * math.cos(math.tau * k / sides), 0.5 + 0.48 * math.sin(math.tau * k / sides)) for k in range(sides)]
        if flip:
            ring.reverse()
            uvs.reverse()
        self.face(ring, uvs, [shade] * sides, slot, False)

    def log(self, a, b, r0, r1, shade=(1, 1, 1), sides=8, tip=0.0):
        """Tronchetto da a a b; `tip` > 0 = l'ultimo pezzo è appuntito, col legno chiaro."""
        a, b = Vector(a), Vector(b)
        turn = Vector((0, 0, 1)).rotation_difference(b - a)
        end = b if tip == 0.0 else b - (b - a).normalized() * tip
        self.tube([(a, turn, r0), (end, turn, r1)], "wood_log", [shade, shade], sides)
        self.cap(a, turn, r0, "wood_log_end", shade, sides, True)
        if tip == 0.0:
            self.cap(b, turn, r1, "wood_log_end", shade, sides)
        else:
            self.tube([(end, turn, r1), (b, turn, 0.004)], "wood_log_end", [(1.0, 0.96, 0.88), (0.86, 0.78, 0.66)], sides)

    def finish(self, materials):
        bmesh.ops.remove_doubles(self.bm, verts=self.bm.verts[:], dist=1e-5)
        mesh = bpy.data.meshes.new(self.name)
        self.bm.to_mesh(mesh)
        self.bm.free()
        for slot in self.slots:
            mesh.materials.append(materials[slot])
        obj = bpy.data.objects.new(self.name, mesh)
        bpy.context.scene.collection.objects.link(obj)
        mesh.calc_loop_triangles()
        return len(mesh.loop_triangles)


def start(names):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    return {name: bpy.data.materials.new(name) for name in names}


def save(name, tris):
    path = os.path.join(out, name + ".glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_apply=True, export_vertex_color="ACTIVE", export_all_vertex_colors=True)
    print("STATS", name, "tris", tris, "bytes", os.path.getsize(path))


# --- corno sul palo ---------------------------------------------------------
materials = start(("wood_log", "wood_log_end", "iron", "horn"))
post = Shape("Post", ("wood_log", "wood_log_end"))
post.log((0, 0, -0.12), (0.015, 0, 1.36), 0.075, 0.06)
post.log((-0.2, 0, 1.16), (0.22, 0, 1.2), 0.032, 0.028, sides=6)          # traversa a cui è appeso
post.log((-0.09, 0.03, 0.0), (-0.02, 0.0, 0.42), 0.04, 0.03, sides=6)      # puntello
tris = post.finish(materials)

horn = Shape("Horn", ("horn", "iron"))
STEPS = 12
rings, shades = [], []
for i in range(STEPS + 1):
    t = i / STEPS
    angle = math.radians(-62 + 128 * t)                                   # mezzaluna: boccaglio a sinistra, campana a destra
    center = Vector((math.sin(angle) * 0.42, 0.0, 0.42 - math.cos(angle) * 0.42 * 0.92))
    ahead = Vector((math.cos(angle), 0.0, math.sin(angle) * 0.92)).normalized()
    turn = Vector((0, 0, 1)).rotation_difference(ahead)
    radius = 0.016 + 0.098 * t ** 1.5
    rings.append((center, turn, radius))
    warm = 0.25 + 0.75 * min(1.0, abs(t - 0.1) * 1.5)
    shades.append((0.36 + 0.42 * warm, 0.27 + 0.4 * warm, 0.17 + 0.34 * warm))
horn.tube(rings, "horn", shades, 10)
c, q, r = rings[-1]
inner = q @ Vector((0, 0, -0.16))
horn.tube([(c, q, r), (c + inner, q, r * 0.5)], "horn", [(0.5, 0.4, 0.28), (0.05, 0.035, 0.025)], 10)   # dentro la campana
for at in (0, 4, 9, 12):                                                   # ghiere di ferro
    c, q, r = rings[at]
    width = q @ Vector((0, 0, 0.02 if at else 0.03))
    horn.tube([(c - width, q, r + 0.004), (c - width * 0.6, q, r + 0.013), (c + width * 0.6, q, r + 0.013), (c + width, q, r + 0.004)],
              "iron", [(1, 1, 1)] * 4, 10)
for at in (3, 8):                                                          # cinghia fino alla traversa
    c, _q, r = rings[at]
    top = Vector((c.x * 0.45, 0.0, 0.62))
    turn = Vector((0, 0, 1)).rotation_difference(top - c)
    horn.tube([(c, turn, 0.011), (top, turn, 0.011)], "horn", [(0.2, 0.13, 0.08)] * 2, 5)
tris += horn.finish(materials)
bpy.data.objects["Horn"].location = (0.0, -0.09, 0.56)
save("build_war_horn_model_v01", tris)

# --- pali aguzzi ------------------------------------------------------------
materials = start(("wood_log", "wood_log_end"))
spikes = Shape("Spikes", ("wood_log", "wood_log_end"))
for y in (-0.42, 0.42):
    spikes.log((-0.92, y, 0.1), (0.92, y * 0.98, 0.12), 0.062, 0.055, (0.86, 0.84, 0.82))
for row, y in enumerate((-0.42, 0.42)):
    for i in range(7):
        x = -0.78 + 0.26 * i + rng.uniform(-0.03, 0.03)
        out_way = -1 if row == 0 else 1
        lean = math.radians(rng.uniform(34, 46)) * (out_way if i % 2 == 0 else -out_way)
        length = rng.uniform(0.74, 0.92)
        foot = Vector((x, y - math.sin(lean) * 0.2, -0.05))
        top = foot + Vector((rng.uniform(-0.05, 0.05), math.sin(lean) * length, math.cos(lean) * length))
        shade = rng.uniform(0.78, 1.0)
        spikes.log(foot, top, 0.044, 0.036, (shade, shade, shade), 6, 0.2)
save("build_spikes_wood_model_v01", spikes.finish(materials))
