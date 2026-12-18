"""Animale posato (corvo posato, 2026-12-18): scala reale, muso verso il fronte del gioco e testa staccata, per girarla
in Godot senza scheletro.

Uso (Blender headless):
  blender.exe --background --factory-startup --python tools/blender/split_head.py -- <in.glb> <out.glb>
      [--length 0.55] [--neck 0.68] [--rotz 90] [--darken 0.6]

--length = lunghezza finale (dal becco alla coda, lato orizzontale più lungo) in metri.
--rotz   = gradi di rotazione su Z perché la testa guardi verso +Y di Blender (fronte -Z in Godot); il modello di Tripo
           visto di lato ha la testa verso +X: 90.
--neck   = frazione dell'altezza oltre cui, nella metà davanti, le facce diventano "Head" (origine sul collo).
--darken = moltiplica il colore base.
Origine del corpo: centro della base (le zampe poggiano su Y=0 in Godot). Stampa "STATS" e "HEAD".
"""
import math
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

args = sys.argv[sys.argv.index("--") + 1:]
src, out = args[:2]
opt = lambda k, d: float(args[args.index(k) + 1]) if k in args else d
length, neck, rotz, darken = opt("--length", 0.55), opt("--neck", 0.68), opt("--rotz", 90.0), opt("--darken", 1.0)

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
bpy.ops.object.select_all(action="DESELECT")
for o in meshes:
    o.select_set(True)
bpy.context.view_layer.objects.active = meshes[0]
if len(meshes) > 1:
    bpy.ops.object.join()
obj = bpy.context.view_layer.objects.active
for o in list(bpy.context.scene.objects):
    if o != obj:
        bpy.data.objects.remove(o)
obj.parent = None
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
obj.data.transform(Matrix.Rotation(math.radians(rotz), 4, "Z"))
v = np.array([x.co[:] for x in obj.data.vertices])
s = length / max(np.ptp(v[:, 0]), np.ptp(v[:, 1]))
c = Vector(((v[:, 0].min() + v[:, 0].max()) / 2, (v[:, 1].min() + v[:, 1].max()) / 2, v[:, 2].min()))
obj.data.transform(Matrix.Scale(s, 4) @ Matrix.Translation(-c))
obj.data.update()

if darken != 1.0:
    for mat in obj.data.materials:
        b = next((n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None) if mat and mat.node_tree else None
        if b and b.inputs["Base Color"].links:
            img = b.inputs["Base Color"].links[0].from_node.image
            px = np.array(img.pixels[:], np.float32).reshape(-1, 4)
            px[:, :3] *= darken
            img.pixels = px.ravel()
            img.pack()

obj.name = "Body"
height = max(x.co.z for x in obj.data.vertices)
cut = neck * height
bm = bmesh.new()
bm.from_mesh(obj.data)
head_faces = {f for f in bm.faces if f.calc_center_median().z > cut and f.calc_center_median().y > 0.0}
ring = [v.co.copy() for f in head_faces for v in f.verts if abs(v.co.z - cut) < 0.03 * height]
bm_head = bm.copy()
bmesh.ops.delete(bm, geom=list(head_faces), context="FACES")
bm.to_mesh(obj.data)
bm.free()
centers = [f.calc_center_median() for f in bm_head.faces]
bmesh.ops.delete(bm_head, geom=[f for f, p in zip(list(bm_head.faces), centers) if not (p.z > cut and p.y > 0.0)], context="FACES")
me = bpy.data.meshes.new("Head")
bm_head.to_mesh(me)
bm_head.free()
for mat in obj.data.materials:
    me.materials.append(mat)
piv = sum(ring, Vector()) / len(ring) if ring else Vector((0, 0, cut))
me.transform(Matrix.Translation(-piv))
head = bpy.data.objects.new("Head", me)
bpy.context.scene.collection.objects.link(head)
head.parent = obj
head.location = piv
print("HEAD faces", len(me.polygons), "neck", tuple(round(x, 3) for x in piv), "body faces", len(obj.data.polygons))

bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_yup=True)
tris = sum(len(p.vertices) - 2 for o in bpy.context.scene.objects if o.type == "MESH" for p in o.data.polygons)
v = np.array([o.matrix_world @ x.co for o in bpy.context.scene.objects if o.type == "MESH" for x in o.data.vertices])
print("STATS tris=%d size_m=%s" % (tris, "x".join("%.2f" % d for d in np.ptp(v, 0))))
