"""Forma nuova su un capo già colorato: stessa topologia, solo vertici spostati (ritocco fatto dopo il colore).
UV, materiali e texture restano; posizione, normali e pesi dei vertici spostati vengono dalla forma nuova.

  blender.exe --background --factory-startup --python tools/blender/wear_reshape_colored.py -- <colorato.glb> \
      <vecchio.npy> <nuovo.npy> <normali.npy> <check nuovo.glb> <out.glb>
I tre .npy (posizioni mondo dei vertici del capo nel .blend di lavoro prima e dopo, normali nuove) si scrivono dal
Blender dell'utente; <check nuovo.glb> è l'uscita di export_wear della forma nuova (pesi). Atteso: 0 vertici senza
abbinamento.
"""
import bpy, sys, numpy as np
from mathutils import Vector
from mathutils.kdtree import KDTree
src, p_old, p_new, p_nrm, chk, dst = sys.argv[sys.argv.index("--") + 1:][:6]
O, N, VN = np.load(p_old), np.load(p_new), np.load(p_nrm)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=chk)
K = max((o for o in bpy.data.objects if o.type == "MESH"), key=lambda o: len(o.data.vertices))  # non la sfera delle ossa (42 vertici)
kw = {}  # pesi della forma nuova, per posizione
kd_k = KDTree(len(K.data.vertices))
for v in K.data.vertices: kd_k.insert(K.matrix_world @ v.co, v.index)
kd_k.balance()
kgroups = {g.index: g.name for g in K.vertex_groups}
before = set(bpy.data.objects)
bpy.ops.import_scene.gltf(filepath=src)
C = max((o for o in bpy.data.objects if o not in before and o.type == "MESH"), key=lambda o: len(o.data.vertices))
kd = KDTree(len(O))
for i, p in enumerate(O): kd.insert(Vector(p), i)
kd.balance()
mw = C.matrix_world; mi = mw.inverted(); m3 = mi.to_3x3()
me = C.data
normals = [Vector(n.vector) for n in me.corner_normals]
moved = {}; miss = 0
for v in me.vertices:
    co, i, d = kd.find(mw @ v.co)
    if d > 1e-4: miss += 1; continue
    if np.linalg.norm(N[i] - O[i]) > 1e-5: moved[v.index] = i
for vi, i in moved.items():
    me.vertices[vi].co = mi @ Vector(N[i])
for li, l in enumerate(me.loops):
    if l.vertex_index in moved: normals[li] = (m3 @ Vector(VN[moved[l.vertex_index]])).normalized()
me.normals_split_custom_set(normals)
names = {g.name for g in C.vertex_groups}
for vi, i in moved.items():  # pesi dalla forma nuova (export_wear li prende dalla pelle più vicina)
    v = me.vertices[vi]
    _, k, _ = kd_k.find(Vector(N[i]))
    for g in list(v.groups): C.vertex_groups[g.group].remove([vi])
    for g in K.data.vertices[k].groups:
        n = kgroups[g.group]
        if n not in names: C.vertex_groups.new(name=n); names.add(n)
        C.vertex_groups[n].add([vi], g.weight, "REPLACE")
me.update()
for o in before: bpy.data.objects.remove(o)  # il check serviva solo per i pesi
C.parent.name = C.parent.data.name = "Armature"  # era Armature.001: nel gioco il capo non si aggancia e resta enorme
print("RESHAPE %s: %d vertici, %d spostati, %d senza abbinamento" % (dst.replace("\\", "/").split("/")[-1], len(me.vertices), len(moved), miss))
bpy.ops.export_scene.gltf(filepath=dst, export_format="GLB", export_image_format="AUTO")
