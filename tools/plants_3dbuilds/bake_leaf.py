"""Dalle sculture di 3D Builds (foglia e bacca, STL in mm) alle mappe da dipingere: rilievo e luce visti dall'alto.
  blender --background --factory-startup --python tools/plants_3dbuilds/bake_leaf.py -- <foglia.stl> <bacca.stl> <out.npz>
Foglia: griglia 256 x 512 sul rettangolo x -36..36, y 0..122 mm. Bacca: 256 x 128, longitudine per angolo dal calice (riga 0 = calice).
"""
import sys, math, bpy, numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
A = sys.argv[sys.argv.index("--") + 1:]
def tree(p):
    d = open(p, "rb").read(); n = int.from_bytes(d[80:84], "little")
    t = np.frombuffer(d[84:], dtype=np.dtype([("n", "<f4", 3), ("v", "<f4", (3, 3)), ("a", "<u2")]), count=n)["v"].reshape(-1, 3).astype(float)
    v, i = np.unique(np.round(t, 3), axis=0, return_inverse=True)
    return BVHTree.FromPolygons(v.tolist(), i.reshape(-1, 3).tolist())
t = tree(A[0]); W, H = 256, 512; z = np.full((H, W), np.nan)
for r in range(H):
    for c in range(W):
        h = t.ray_cast(Vector((-36 + 72 * (c + .5) / W, 122 * (r + .5) / H, 100)), Vector((0, 0, -1)))
        if h[0]: z[r, c] = h[0].z
b = tree(A[1]); BW, BH = 256, 128; q = np.zeros((BH, BW))
for r in range(BH):
    for c in range(BW):
        p, a = math.pi * (r + .5) / BH, 2 * math.pi * c / BW; d = Vector((math.sin(p) * math.cos(a), math.sin(p) * math.sin(a), math.cos(p)))
        h = b.ray_cast(d * 60, -d); q[r, c] = h[0].length if h[0] else 25
np.savez(A[2], leaf=z, berry=q); print("BAKE", np.isfinite(z).mean(), q.min(), q.max())
