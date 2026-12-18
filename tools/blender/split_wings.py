"""Uccello in volo (corvo, 2026-12-18) pronto per il battito in Godot: lo mette orizzontale e stacca le due ali.

Uso (Blender headless):
  blender.exe --background --factory-startup --python tools/blender/split_wings.py -- <in.glb> <out.glb>
      [--span 0.9] [--shoulder 0.08] [--flip] [--darken 0.6] [--elbow 0.45]

Il modello (Tripo/Meshy, ali aperte come nel concept) può arrivare in piedi o inclinato. Le ali stanno lungo il lato
più lungo dell'ingombro; il corpo è la direzione di massima estensione dei vertici vicini al centro; la coda è
l'estremità del corpo più larga (ventaglio). Lo gira così: ali lungo X, testa verso +Y di Blender (fronte -Z in Godot),
dorso verso +Z. --flip = capovolto (pancia in su: le zampe vanno in basso).
--span     = apertura alare finale in metri.
--shoulder = metà larghezza del corpo in metri: oltre questa distanza dal centro le facce diventano WingL / WingR.
--darken   = moltiplica il colore base (Tripo fa il nero un po' grigio).
--elbow    = frazione della lunghezza dell'ala dove sta il gomito: oltre, le facce diventano <ala>Tip (figlia dell'ala,
             origine sul gomito), che nel battito si piega a parte. 0 = ala in un pezzo.
Escono tre oggetti: Body, WingL (x < 0), WingR (x > 0); l'origine di ogni ala è sulla spalla, così in Godot il battito è
una rotazione attorno a Y (asse del corpo, -Z in Godot) del nodo dell'ala. Origine di Body: centro dell'ingombro.
Stampa "STATS" e "WINGS".
"""
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

args = sys.argv[sys.argv.index("--") + 1:]
src, out = args[:2]
span = float(args[args.index("--span") + 1]) if "--span" in args else 0.9
shoulder = float(args[args.index("--shoulder") + 1]) if "--shoulder" in args else 0.08
darken = float(args[args.index("--darken") + 1]) if "--darken" in args else 1.0
flip = "--flip" in args
elbow = float(args[args.index("--elbow") + 1]) if "--elbow" in args else 0.0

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

v = np.array([x.co[:] for x in obj.data.vertices])
v -= (v.min(0) + v.max(0)) / 2
wing_ax = np.zeros(3)
wing_ax[int(np.argmax(v.max(0) - v.min(0)))] = 1.0
w = v @ wing_ax
core = v[np.abs(w) < 0.1 * (w.max() - w.min())]
core_c = core - core.mean(0)
core_c -= np.outer(core_c @ wing_ax, wing_ax)              # nel piano perpendicolare alle ali
_, vecs = np.linalg.eigh(core_c.T @ core_c)
body = vecs[:, 2]
t = core_c @ body
ends = [core[t < np.percentile(t, 12)], core[t > np.percentile(t, 88)]]
spread = [np.ptp(e @ wing_ax) for e in ends]
if spread[1] > spread[0]:                                   # coda (più larga) sul lato +: la testa è dall'altra parte
    body = -body
up = np.cross(wing_ax, body)
if flip:
    up = -up
    wing_ax = -wing_ax
rot = np.array([wing_ax, body, up])                         # righe: assi vecchi → X, Y, Z nuovi
m = Matrix(rot.tolist()).to_4x4()
obj.data.transform(m)
v = np.array([x.co[:] for x in obj.data.vertices])
center = (v.min(0) + v.max(0)) / 2
s = span / np.ptp(v[:, 0])
obj.data.transform(Matrix.Scale(s, 4) @ Matrix.Translation(Vector((-center).tolist())))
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
v = np.array([x.co[:] for x in obj.data.vertices])
for name, sign in (("WingR", 1), ("WingL", -1)):
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    faces = [f for f in bm.faces if sign * f.calc_center_median().x > shoulder]
    keep = set(faces)
    near = [vert.co.copy() for f in faces for vert in f.verts if abs(vert.co.x) < shoulder * 1.6]
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if f not in keep], context="FACES")
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    for mat in obj.data.materials:   # bm.to_mesh tiene gli indici, non gli slot
        me.materials.append(mat)
    bm.free()
    piv = Vector((sign * shoulder, sum(p.y for p in near) / max(len(near), 1), sum(p.z for p in near) / max(len(near), 1)))
    me.transform(Matrix.Translation(-piv))
    wing = bpy.data.objects.new(name, me)
    wing.location = piv
    bpy.context.scene.collection.objects.link(wing)
    print("WINGS", name, "faces", len(me.polygons), "pivot", tuple(round(c, 3) for c in piv))
    if elbow > 0.0:   # punta dell'ala (<name>Tip, figlia dell'ala): nel battito si piega a parte, come il gomito
        tip_dir = max((v.co for v in me.vertices), key=lambda c: abs(c.x)).normalized()
        cut = elbow * max(v.co.dot(tip_dir) for v in me.vertices)
        bm = bmesh.new()
        bm.from_mesh(me)
        out_faces = {f for f in bm.faces if f.calc_center_median().dot(tip_dir) > cut}
        edge = [v.co.copy() for f in out_faces for v in f.verts if abs(v.co.dot(tip_dir) - cut) < 0.06]
        bm_tip = bm.copy()
        bmesh.ops.delete(bm, geom=list(out_faces), context="FACES")
        bm.to_mesh(me)
        bm.free()
        bmesh.ops.delete(bm_tip, geom=[f for f in bm_tip.faces if f.calc_center_median().dot(tip_dir) <= cut], context="FACES")
        me_tip = bpy.data.meshes.new(name + "Tip")
        bm_tip.to_mesh(me_tip)
        bm_tip.free()
        for mat in obj.data.materials:
            me_tip.materials.append(mat)
        hinge = sum(edge, Vector()) / max(len(edge), 1) if edge else tip_dir * cut
        me_tip.transform(Matrix.Translation(-hinge))
        tip = bpy.data.objects.new(name + "Tip", me_tip)
        bpy.context.scene.collection.objects.link(tip)
        tip.parent = wing
        tip.location = hinge
        print("WINGS", name + "Tip", "faces", len(me_tip.polygons), "hinge", tuple(round(c, 3) for c in hinge))
bm = bmesh.new()
bm.from_mesh(obj.data)
bmesh.ops.delete(bm, geom=[f for f in bm.faces if abs(f.calc_center_median().x) > shoulder], context="FACES")
bm.to_mesh(obj.data)
bm.free()
print("WINGS Body faces", len(obj.data.polygons))

bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_yup=True)
tris = sum(len(p.vertices) - 2 for o in bpy.context.scene.objects if o.type == "MESH" for p in o.data.polygons)
v = np.array([o.matrix_world @ x.co for o in bpy.context.scene.objects if o.type == "MESH" for x in o.data.vertices])
print("STATS tris=%d size_m=%s" % (tris, "x".join("%.2f" % d for d in np.ptp(v, 0))))
