"""Piatti del paiolo per le icone: ciotola di legno con stufato o brodo, boccale d'idromele. Solo per il render dell'icona
(render_icon.py): nel gioco i piatti stanno nello zaino e non hanno un modello.
blender --background --factory-startup --python tools/blender/make_dishes.py -- <cartella d'uscita>"""
import math
import random
import sys

import bmesh
import bpy

out = sys.argv[sys.argv.index("--") + 1]


def material(name, color, rough, metal=0.0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    node = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    node.inputs["Base Color"].default_value = (*color, 1)
    node.inputs["Metallic"].default_value = metal
    node.inputs["Roughness"].default_value = rough
    return mat


def lathe(name, profile, mat, sides=40, at=(0, 0, 0)):
    """Solido di rivoluzione da (raggio, z)."""
    mesh = bpy.data.meshes.new(name)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    bm = bmesh.new()
    rings = [[bm.verts.new((r * math.cos(2 * math.pi * k / sides), r * math.sin(2 * math.pi * k / sides), z))
              for k in range(sides)] for r, z in profile]
    for a, b in zip(rings, rings[1:]):
        for k in range(sides):
            bm.faces.new((a[k], a[(k + 1) % sides], b[(k + 1) % sides], b[k]))
    bm.faces.new(reversed(rings[0]))
    bm.faces.new(rings[-1])
    for f in bm.faces:
        f.smooth = len(f.verts) == 4
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    mesh.materials.append(mat)
    obj.location = at
    return obj


def lump(size, at, mat, seed):
    """Pezzo irregolare (carne, osso, spuma)."""
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=size, location=at)
    obj = bpy.context.object
    rnd = random.Random(seed)
    for v in obj.data.vertices:
        v.co *= rnd.uniform(0.8, 1.15)
    obj.scale = (1.2, 0.9, 0.7)
    obj.rotation_euler = (rnd.uniform(-.4, .4), rnd.uniform(-.4, .4), rnd.uniform(0, 6))
    obj.data.materials.append(mat)
    for p in obj.data.polygons:
        p.use_smooth = True


def save(name):
    bpy.ops.export_scene.gltf(filepath=f"{out}/{name}.glb", export_format="GLB", export_apply=True)


BOWL = [(0.2, 0.0), (0.24, 0.02), (0.4, 0.13), (0.49, 0.28), (0.52, 0.4), (0.49, 0.41), (0.46, 0.3), (0.38, 0.17), (0.1, 0.12)]
for name, broth, bits in (("con_stew_hunter", (0.23, 0.085, 0.025), [((0.2, 0.06, 0.03), 0.1, 7), ((0.72, 0.3, 0.07), 0.065, 5), ((0.2, 0.3, 0.07), 0.035, 7)]),
                          ("con_broth_bone", (0.55, 0.36, 0.13), [((0.85, 0.78, 0.62), 0.075, 4), ((0.2, 0.32, 0.08), 0.03, 10)])):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    lathe("Bowl", BOWL, material("wood", (0.19, 0.085, 0.035), 0.65))
    lathe("Broth", [(0.44, 0.31), (0.465, 0.335), (0.1, 0.34)], material("broth", broth, 0.18))
    rnd = random.Random(3)
    for color, size, count in bits:
        mat = material("bit", color, 0.45)
        for i in range(count):
            a, r = rnd.uniform(0, 6.28), 0.33 * math.sqrt(rnd.random())
            lump(size, (r * math.cos(a), r * math.sin(a), 0.345), mat, i)
    save(name)

bpy.ops.wm.read_factory_settings(use_empty=True)
wood = material("wood", (0.24, 0.115, 0.045), 0.6)
iron = material("iron", (0.13, 0.135, 0.14), 0.4, 0.85)
lathe("Mug", [(0.3, 0.0), (0.32, 0.03), (0.3, 0.35), (0.31, 0.72), (0.27, 0.72), (0.26, 0.6), (0.05, 0.6)], wood)
for z in (0.12, 0.56):
    lathe("Band", [(0.3, z), (0.33, z + 0.005), (0.33, z + 0.07), (0.3, z + 0.075)], iron)
lathe("Mead", [(0.25, 0.6), (0.265, 0.665), (0.05, 0.67)], material("mead", (0.75, 0.27, 0.05), 0.12))
foam = material("foam", (0.93, 0.83, 0.62), 0.7)
rnd = random.Random(5)
for i in range(16):
    a = rnd.uniform(0, 6.28)
    lump(rnd.uniform(0.045, 0.085), (0.2 * math.cos(a), 0.2 * math.sin(a), 0.69), foam, i)
bpy.ops.mesh.primitive_torus_add(major_radius=0.19, minor_radius=0.045, location=(0.36, 0, 0.36), rotation=(math.pi / 2, 0, 0))
bpy.context.object.scale = (0.85, 1.15, 1)
bpy.context.object.data.materials.append(wood)
for p in bpy.context.object.data.polygons:
    p.use_smooth = True
save("con_mead_berry")
