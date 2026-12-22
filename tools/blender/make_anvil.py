"""Incudine della base: profilo disegnato qui ed estruso, corno a cono, faccia di sopra consumata (due materiali lisci).
blender --background --factory-startup --python tools/blender/make_anvil.py -- <out.glb>
Misure in metri, poggia a z 0, corno verso +X; sta sul ceppo (build_anvil.tscn)."""
import sys

import bmesh
import bpy

out = sys.argv[sys.argv.index("--") + 1]
bpy.ops.wm.read_factory_settings(use_empty=True)


def material(name, color, rough):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    node = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    node.inputs["Base Color"].default_value = (*color, 1)
    node.inputs["Metallic"].default_value = 0.8
    node.inputs["Roughness"].default_value = rough
    return mat


mesh = bpy.data.meshes.new("Anvil")
obj = bpy.data.objects.new("Anvil", mesh)
bpy.context.scene.collection.objects.link(obj)
mesh.materials.append(material("anvil_dark", (0.075, 0.08, 0.088), 0.55))
mesh.materials.append(material("anvil_face", (0.36, 0.37, 0.38), 0.32))
bm = bmesh.new()


def loft(sections):
    """Sezioni rettangolari (z, x0, x1, mezza larghezza) unite dal basso in alto."""
    rings = []
    for z, x0, x1, half in sections:
        rings.append([bm.verts.new(p) for p in ((x0, -half, z), (x1, -half, z), (x1, half, z), (x0, half, z))])
    for a, b in zip(rings, rings[1:]):
        for i in range(4):
            bm.faces.new((a[i], a[(i + 1) % 4], b[(i + 1) % 4], b[i]))
    bm.faces.new(reversed(rings[0]))
    return bm.faces.new(rings[-1])


loft([(0.0, -0.2, 0.2, 0.13), (0.06, -0.2, 0.2, 0.13), (0.1, -0.12, 0.12, 0.085), (0.18, -0.1, 0.1, 0.075),
      (0.24, -0.2, 0.15, 0.1)])
top = loft([(0.24, -0.24, 0.17, 0.1), (0.35, -0.27, 0.17, 0.105)])
top.material_index = 1
# Corno: anelli che si stringono verso +X e salgono un poco
steps, sides = 6, 10
from math import cos, pi, sin

previous = None
for s in range(steps + 1):
    t = s / steps
    r = 0.092 * (1 - t) ** 0.7 + 0.006
    ring = [bm.verts.new((0.165 + 0.26 * t, r * cos(2 * pi * k / sides), 0.29 + 0.03 * t + 0.62 * r * sin(2 * pi * k / sides)))
            for k in range(sides)]
    if previous:
        for k in range(sides):
            bm.faces.new((previous[k], ring[k], ring[(k + 1) % sides], previous[(k + 1) % sides]))
    previous = ring
bm.faces.new(previous)
bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
bm.to_mesh(mesh)
bm.free()
bevel = obj.modifiers.new("Bevel", "BEVEL")
bevel.width = 0.008
bevel.segments = 2
bevel.limit_method = "ANGLE"
for p in mesh.polygons:
    p.use_smooth = p.area < 0.002
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_apply=True)
print("STATS", sum(len(p.vertices) - 2 for p in obj.evaluated_get(bpy.context.evaluated_depsgraph_get()).data.polygons), "tris")
