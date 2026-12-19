"""Grappoli di bacche in geometria su un cespuglio a fronde (cespuglio di bacche, 2026-12-19): nella texture delle
fronde le bacche del rametto sono troppo piccole e spariscono; qui diventano piccole sfere rosse sparse sulla chioma.
I punti si prendono sulla cupola d'appoggio (--shell, la stessa di make_bush_boughs.py) sulle facce rivolte in su o di
lato, spinti fuori lungo la normale. Materiale "berry_leaf": import_vegetation.gd lo fa fremere come le fronde.

Uso (Blender headless):
  blender.exe --background --factory-startup --python tools/blender/add_berries.py -- <in.glb> <out.glb>
      --shell <cupola.glb> [--clusters 30] [--per 3] [--radius 0.04] [--offset 0.1] [--color 0.55,0.04,0.05] [--seed 1]
"""
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Vector

args = sys.argv[sys.argv.index("--") + 1:]
src, out = args[0], args[1]


def arg(name, default=None):
    return args[args.index(name) + 1] if name in args else default


NC = int(arg("--clusters", "30"))
PER = int(arg("--per", "3"))
R = float(arg("--radius", "0.04"))
OFF = float(arg("--offset", "0.1"))
COL = [float(x) for x in arg("--color", "0.55,0.04,0.05").split(",")]
rng = np.random.default_rng(int(arg("--seed", "1")))

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=arg("--shell"))
shell = next(o for o in bpy.context.scene.objects if o.type == "MESH")
sm = shell.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
mw = shell.matrix_world
faces = [(mw @ p.center, (mw.to_3x3() @ p.normal).normalized(), p.area) for p in sm.polygons]
faces = [f for f in faces if f[1].z > -0.1]  # niente punti sotto la chioma
for o in list(bpy.context.scene.objects):
    bpy.data.objects.remove(o)

bpy.ops.import_scene.gltf(filepath=src)
w = np.array([f[2] for f in faces])
pick = rng.choice(len(faces), NC, replace=False, p=w / w.sum())

bm = bmesh.new()
for i in pick:
    c, n, _ = faces[i]
    base = c + n * OFF * rng.uniform(0.7, 1.2)
    side = n.cross(Vector((0, 0, 1)))
    side = side.normalized() if side.length > 1e-3 else Vector((1, 0, 0))
    up = n.cross(side).normalized()
    for k in range(PER):
        a = 2 * np.pi * k / PER + rng.uniform(-0.4, 0.4)
        p = base + (side * np.cos(a) + up * np.sin(a)) * R * 1.3
        r = R * rng.uniform(0.85, 1.15)
        ret = bmesh.ops.create_icosphere(bm, subdivisions=1, radius=r)
        bmesh.ops.translate(bm, verts=ret["verts"], vec=p)
for f in bm.faces:
    f.smooth = True
mesh = bpy.data.meshes.new("berries")
bm.to_mesh(mesh)
bm.free()
mat = bpy.data.materials.new("berry_leaf")
mat.use_nodes = True
b = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
b.inputs["Base Color"].default_value = (*COL, 1)
b.inputs["Roughness"].default_value = 0.55
mesh.materials.append(mat)
obj = bpy.data.objects.new("berries", mesh)
bpy.context.scene.collection.objects.link(obj)

bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_yup=True, export_image_format="AUTO")
tris = sum(len(p.vertices) - 2 for o in bpy.context.scene.objects if o.type == "MESH" for p in o.data.polygons)
print(f"STATS berries={NC * PER} tris_total={tris}")
