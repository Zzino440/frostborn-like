"""UV e materiale del set colorato su un capo pesato (glb di export_wear), facce abbinate esatte, forma e pesi invariati.

  blender.exe --background --factory-startup --python tools/blender/tripo_uv_transfer.py -- <check/wear_<capo>_<outfit>.glb> \
      <set_colorato.glb> <capo: tunic|trousers|boots|hood|bracers|cap|coat|gloves> <out.glb> <json di tripo_set_align.py>
I capi del set si riconoscono dai triangoli (TN, valori del seidr e del raider: aggiungi quelli di un altro set). Atteso: 0 angoli senza faccia esatta.
"""

import bpy, sys, numpy as np
from mathutils import Vector, Matrix
from mathutils.kdtree import KDTree
from mathutils.bvhtree import BVHTree
chk_path, set_path, part, out = sys.argv[sys.argv.index("--")+1:][:4]
TN = {5197:"boots",2606:"bracers",4350:"hood",1552:"trousers",6038:"tunic",
      5240:"boots",2815:"cap",16770:"coat",5130:"gloves",1953:"trousers",  # seidr; raider (2026-12-15)
      1726:"boots",1315:"bracers",10053:"coat",2769:"trousers"}  # runekeeper (2026-12-16)
import os
OUTFIT = os.path.basename(chk_path).split(".")[0].split("_")[-1]  # wear_<capo>_<outfit>.glb
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=chk_path)
garment = next(o for o in bpy.data.objects if o.type=="MESH" and o.name.endswith("_chk"))
arm = next(o for o in bpy.data.objects if o.type=="ARMATURE")
before = set(bpy.data.objects)
bpy.ops.import_scene.gltf(filepath=set_path)
setobjs = [o for o in bpy.data.objects if o not in before and o.type=="MESH"]
def tris(o): o.data.calc_loop_triangles(); return len(o.data.loop_triangles)
tex = next(o for o in setobjs if TN[tris(o)]==part)
# riferimento: capo pesato in coordinate mondo (mesh in riposo)
G = [garment.matrix_world @ v.co for v in garment.data.vertices]
T0 = np.array([tex.matrix_world @ v.co for v in tex.data.vertices])
Gn = np.array(G)
import json
A = np.array(json.load(open(sys.argv[sys.argv.index('--')+5])))
tex.matrix_world = Matrix(A.tolist()) @ tex.matrix_world
bpy.context.view_layer.update()
tme = tex.data; tmw = tex.matrix_world
tv = [tmw @ v.co for v in tme.vertices]
bvh = BVHTree.FromPolygons(tv, [tuple(p.vertices) for p in tme.polygons])
tuv = tme.uv_layers.active.data
me = garment.data
while me.uv_layers: me.uv_layers.remove(me.uv_layers[0])
uvl = me.uv_layers.new(name="UVMap")
TOL = 0.0005
tkd = KDTree(len(tv)); [tkd.insert(p,i) for i,p in enumerate(tv)]; tkd.balance()
vloops = {}
for tl in tme.loops: vloops.setdefault(tl.vertex_index, []).append(tl.index)
loop_face = {}
for tp in tme.polygons:
    for tl in tp.loop_indices: loop_face[tl] = tp
worst = 0; fallback = 0
for p in me.polygons:
    pts = [G[i] for i in p.vertices]
    c = sum(pts, Vector()) / len(pts)
    for li in p.loop_indices:
        vp = G[me.loops[li].vertex_index]
        cand = []
        for (_, ti, d) in tkd.find_range(vp, TOL):
            for tl in vloops.get(ti, []):
                F = loop_face[tl]
                if all(min((tv[v]-q).length for q in pts) < TOL for v in F.vertices): cand.append(tl)
        if cand:
            uvs = {tuple(np.round(tuv[tl].uv, 5)) for tl in cand}
            best = cand[0]
        else:
            fallback += 1
            q = vp + 0.15*(c - vp); loc, n, fi, d = bvh.find_nearest(q)
            best = min(tme.polygons[fi].loop_indices, key=lambda tl: (tv[tme.loops[tl].vertex_index]-vp).length)
            worst = max(worst, (tv[tme.loops[best].vertex_index]-vp).length)
        uvl.data[li].uv = tuv[best].uv
print(f"UV {part}: angoli senza faccia esatta {fallback} su {len(me.loops)}")
me.materials.clear(); me.materials.append(tme.materials[0])
for p in me.polygons: p.material_index = 0
mat = tme.materials[0]; mat.name = f"wear_{part}_{OUTFIT}"
bpy.ops.object.select_all(action="DESELECT"); arm.select_set(True); garment.select_set(True)
bpy.context.view_layer.objects.active = garment
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", use_selection=True, export_animations=False, export_image_format="AUTO")
print("OUT", out)
