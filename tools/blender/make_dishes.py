"""Piatti del paiolo per le icone: ciotola di legno con stufato, brodo o zuppa, boccale d'idromele, corno con l'infuso. Solo per il render dell'icona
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


def mushroom_slice(at, turn, size):
    """Fetta di porcino galleggiante: la sagoma col gambo, la buccia scura sul cappello."""
    cap = [(0.5 * math.cos(t), 0.12 + 0.42 * math.sin(t)) for t in [math.pi * k / 12 for k in range(13)]]
    outline = cap + [(-0.42, 0.02), (-0.15, 0.04), (-0.17, -0.42), (0.17, -0.42), (0.15, 0.04), (0.42, 0.02)]
    for scale, lift, color in ((1.0, 0.0, (0.2, 0.085, 0.03)), (0.87, 0.004, (0.78, 0.64, 0.42))):
        mesh = bpy.data.meshes.new("slice")
        obj = bpy.data.objects.new("slice", mesh)
        bpy.context.scene.collection.objects.link(obj)
        bm = bmesh.new()
        flat = bm.faces.new([bm.verts.new((x * scale, (y if scale == 1.0 else y * scale - 0.01), 0)) for x, y in outline])
        up = bmesh.ops.extrude_face_region(bm, geom=[flat])["geom"]
        bmesh.ops.translate(bm, vec=(0, 0, 0.12), verts=[v for v in up if isinstance(v, bmesh.types.BMVert)])
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bm.to_mesh(mesh)
        bm.free()
        mesh.materials.append(material("slice", color, 0.5))
        obj.scale = (size, size, size)
        obj.rotation_euler = (0.16, 0.1, turn)
        obj.location = (at[0], at[1], at[2] + lift)


def tube(name, path, radii, mat, sides=32, closed_end=True):
    """Tubo che segue i punti di `path` (nel piano XZ), raggio per punto."""
    mesh = bpy.data.meshes.new(name)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    bm = bmesh.new()
    rings = []
    for i, ((x, z), r) in enumerate(zip(path, radii)):
        (x0, z0), (x1, z1) = path[max(i - 1, 0)], path[min(i + 1, len(path) - 1)]
        long = math.hypot(x1 - x0, z1 - z0)
        nx, nz = -(z1 - z0) / long, (x1 - x0) / long
        rings.append([bm.verts.new((x + nx * r * math.cos(t), r * math.sin(t), z + nz * r * math.cos(t)))
                      for t in [2 * math.pi * k / sides for k in range(sides)]])
    for a, b in zip(rings, rings[1:]):
        for k in range(sides):
            bm.faces.new((a[k], a[(k + 1) % sides], b[(k + 1) % sides], b[k]))
    if closed_end:
        bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for f in bm.faces:
        f.smooth = len(f.verts) == 4
    bm.to_mesh(mesh)
    bm.free()
    mesh.materials.append(mat)
    return obj


def save(name):
    bpy.ops.export_scene.gltf(filepath=f"{out}/{name}.glb", export_format="GLB", export_apply=True)


BOWL = [(0.2, 0.0), (0.24, 0.02), (0.4, 0.13), (0.49, 0.28), (0.52, 0.4), (0.49, 0.41), (0.46, 0.3), (0.38, 0.17), (0.1, 0.12)]
SLICE = (0.56, 0.4, 0.22)
for name, broth, bits in (("con_soup_mushroom", (0.33, 0.2, 0.085), [((0.17, 0.27, 0.06), 0.024, 12)]),
                          ("con_stew_hunter", (0.23, 0.085, 0.025), [((0.2, 0.06, 0.03), 0.1, 7), ((0.72, 0.3, 0.07), 0.065, 5), ((0.2, 0.3, 0.07), 0.035, 7)]),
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
    if name == "con_soup_mushroom":
        for i, (a, r) in enumerate(((0.3, 0.2), (1.5, 0.24), (2.7, 0.2), (3.9, 0.23), (5.1, 0.22), (0, 0.0))):
            mushroom_slice((r * math.cos(a), r * math.sin(a), 0.352), a * 1.7 + i, 0.19)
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

# corno con l'infuso del berserkr: bocca in alto, fascia di ferro, liquido rosso cupo e un pezzo di cappello rosso
bpy.ops.wm.read_factory_settings(use_empty=True)
arc = [math.radians(t) for t in range(0, 118, 6)]
path = [(-0.62 + 0.62 * math.cos(t) + 0.3, 0.62 - 0.62 * math.sin(t)) for t in arc]          # bocca a destra in alto, punta a sinistra
radii = [0.2 * (1 - k / len(arc)) ** 0.8 + 0.014 for k in range(len(arc))]
tube("Horn", path, radii, material("horn", (0.36, 0.24, 0.13), 0.38))
tube("Tip", path[-6:], [r + 0.004 for r in radii[-6:]], material("tip", (0.06, 0.04, 0.03), 0.35))
iron = material("iron", (0.2, 0.2, 0.21), 0.35, 0.85)
tube("Rim", [(path[0][0], path[0][1] + 0.03), (path[0][0], path[0][1] + 0.028), path[0], path[1]], [0.185, 0.226, 0.226, 0.212], iron, closed_end=False)
tube("Band", path[7:9], [radii[7] + 0.016, radii[8] + 0.016], iron, closed_end=False)
lathe("Brew", [(0.186, 0.6), (0.186, 0.615), (0.02, 0.617)], material("brew", (0.3, 0.018, 0.012), 0.12), at=(path[0][0], 0, 0.01))
red, white = material("red", (0.55, 0.02, 0.012), 0.35), material("white", (0.88, 0.8, 0.66), 0.6)
lathe("Cap", [(0.005, 0.085), (0.05, 0.078), (0.088, 0.05), (0.104, 0.01), (0.09, -0.01)], red, at=(path[0][0] - 0.03, -0.02, 0.635))
rnd = random.Random(4)
for i in range(11):
    r, a = 0.095 * math.sqrt((i + 0.2) / 11), i * 2.4
    lump(rnd.uniform(0.012, 0.019), (path[0][0] - 0.03 + r * math.cos(a), -0.02 + r * math.sin(a), 0.635 + 0.085 * math.sqrt(max(0.0, 1 - (r / 0.104) ** 2))), white, i)
save("con_brew_berserker")
