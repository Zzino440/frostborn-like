"""Punta degli stivali: le dita del corpo (make_wear) la lasciano accartocciata. La sostituisce con una punta liscia:
levigatura sul grafo saldato + proiezione radiale sull'inviluppo convesso della punta, sfumata verso il collo del piede.
Uso: blender --background --factory-startup --python tools/blender/boots_toe_fix.py -- <stivali.glb> <out.glb> <uv_mask.json>"""
import bpy, bmesh, sys, json
import numpy as np
from mathutils import Vector

src, dst, uvjson = sys.argv[sys.argv.index("--") + 1:][:3]
TOE_LEN, BLEND, ZTOP = 0.085, 0.035, 0.115
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
o = bpy.data.objects["wear_boots_base"]
me = o.data
mw = o.matrix_world.copy()
P = np.array([tuple(mw @ v.co) for v in me.vertices])
keys = {}
node = np.array([keys.setdefault(tuple(np.round(p / 1e-5).astype(int)), len(keys)) for p in P])
Q = np.zeros((len(keys), 3))
Q[node] = P
nbr = [set() for _ in range(len(keys))]
for e in me.edges:
    a, b = node[e.vertices[0]], node[e.vertices[1]]
    if a != b:
        nbr[a].add(b); nbr[b].add(a)
W = np.zeros(len(keys))
newQ = Q.copy()
for sign in (1, -1):
    side = np.where(np.sign(Q[:, 0]) == sign)[0]
    ymin = Q[side, 1].min()
    ycut = ymin + TOE_LEN
    reg = side[(Q[side, 1] < ycut + BLEND) & (Q[side, 2] < ZTOP)]
    w = np.clip((ycut + BLEND - Q[reg, 1]) / BLEND, 0, 1)
    w = w * w * (3 - 2 * w)
    zfade = np.clip((ZTOP - Q[reg, 2]) / 0.03, 0, 1)
    w *= zfade
    W[reg] = w
    # inviluppo convesso della punta (posizioni originali)
    bm = bmesh.new()
    for p in Q[reg]:
        bm.verts.new(Vector(p))
    bmesh.ops.convex_hull(bm, input=bm.verts)
    bm.faces.ensure_lookup_table()
    planes = []
    for f in bm.faces:
        n = f.normal.copy(); n.normalize()
        planes.append((np.array(n), float(n.dot(f.verts[0].co))))
    bm.free()
    # orientare le normali verso l'esterno rispetto al centro
    C = np.array([Q[reg, 0].mean(), ymin + 0.11, 0.045])
    planes = [(n, d) if n @ C < d else (-n, -d) for n, d in planes]
    regset = set(reg.tolist())
    X = Q.copy()
    rmax = np.linalg.norm(Q[reg] - C, axis=1).max()
    for it in range(12):
        for _ in range(4):
            Y = X.copy()
            for i in reg:
                nb = [j for j in nbr[i]]
                if nb:
                    Y[i] = X[i] + 0.6 * (X[nb].mean(0) - X[i])
            X = Y
        for i in reg:
            d = X[i] - C
            ln = np.linalg.norm(d)
            if ln < 1e-6:
                continue
            d /= ln
            ts = [(dd - n @ C) / (n @ d) for n, dd in planes if n @ d > 1e-6]
            X[i] = C + min(min(ts), rmax) * d
    disp = np.linalg.norm(X[reg] - Q[reg], axis=1)
    print("DISP max", round(disp.max(), 3), "zmin", round(X[reg, 2].min(), 4), "ymin new", round(X[reg, 1].min(), 3))
    newQ[reg] = Q[reg] * (1 - w[:, None]) + X[reg] * w[:, None]
    print("SIDE", sign, "ymin", round(ymin, 3), "region", len(reg), "full", int((w > 0.99).sum()))
inv = mw.inverted()
for k, v in enumerate(me.vertices):
    v.co = inv @ Vector(newQ[node[k]])
me.update()
uv = me.uv_layers.active.data
tris = []
for poly in me.polygons:
    if max(W[node[vi]] for vi in poly.vertices) > 0.5:
        tris.append([tuple(uv[li].uv) for li in poly.loop_indices])
json.dump(tris, open(uvjson, "w"))
print("MASKFACES", len(tris))
bpy.ops.export_scene.gltf(filepath=dst, export_format="GLB", export_image_format="AUTO")
