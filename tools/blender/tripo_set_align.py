"""Trasformazione dal set colorato da Tripo (riscalato e spostato) al set sul corpo: stessa forma, ICP con scala.

  blender.exe --background --factory-startup --python tools/blender/tripo_set_align.py -- <set_sul_corpo.glb> <set_colorato.glb> <out.json>
Stampa SETALIGN (scarto in mm, atteso < 0,1). Il json va a tripo_uv_transfer.py.
"""
import bpy, sys, json, numpy as np
from mathutils.kdtree import KDTree
a, b, out = sys.argv[sys.argv.index("--")+1:][:3]
def pts(path):
    bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=path)
    return np.array([o.matrix_world @ v.co for o in bpy.data.objects if o.type=="MESH" for v in o.data.vertices])
A = pts(a); B = pts(b)
kd = KDTree(len(A)); [kd.insert(p,i) for i,p in enumerate(A)]; kd.balance()
s = (A.max(0)[2]-A.min(0)[2])/(B.max(0)[2]-B.min(0)[2])
M = np.eye(4); M[:3,:3] *= s; M[:3,3] = A.mean(0) - s*B.mean(0)
X = B*s + M[:3,3]
for it in range(40):
    Y = A[[kd.find(p)[1] for p in X]]
    mx, my = X.mean(0), Y.mean(0); xc, yc = X-mx, Y-my
    U, D, Vt = np.linalg.svd(yc.T @ xc / len(X)); Sg = np.eye(3); Sg[2,2] = np.sign(np.linalg.det(U@Vt))
    R = U@Sg@Vt; c = np.trace(np.diag(D)@Sg)/(xc**2).sum(1).mean()
    st = np.eye(4); st[:3,:3] = c*R; st[:3,3] = my - c*R@mx
    X = X@(c*R).T + st[:3,3]; M = st@M
r = np.array([kd.find(p)[2] for p in X]); print(f"SETALIGN max {r.max()*1000:.3f} mm medio {r.mean()*1000:.4f} mm scala {np.cbrt(np.linalg.det(M[:3,:3])):.5f}")
json.dump(M.tolist(), open(out,"w"))
