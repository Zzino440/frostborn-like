"""Ricolora i cappelli di un gruppo di funghi (Meshy) nella texture base, stessa forma: variante di colore.
blender --background --factory-startup --python recolor_caps.py -- <in.glb> <out.glb> [--color 0.62,0.08,0.05]
  [--spots 70] [--base 0.3] [--seed 1]
Cappelli = facce sopra --base (frazione dell'altezza: sotto c'è il ceppo) con colore saturo (gambi e lamelle sono chiari
e restano). Il nuovo colore tiene il chiaroscuro della texture; --spots aggiunge puntini bianchi (fungo rosso classico).
"""
import sys, bpy, numpy as np

a = sys.argv[sys.argv.index("--") + 1:]
src, out = a[0], a[1]
def arg(n, d):
    return a[a.index(n) + 1] if n in a else d
color = np.array([float(x) for x in arg("--color", "0.62,0.08,0.05").split(",")], np.float32)
NSP, BASE = int(arg("--spots", "70")), float(arg("--base", "0.3"))
rng = np.random.default_rng(int(arg("--seed", "1")))

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
ob = next(o for o in bpy.context.scene.objects if o.type == "MESH")
me = ob.data
mat = me.materials[0]
bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
img = bsdf.inputs["Base Color"].links[0].from_node.image
w, h = img.size
px = np.array(img.pixels[:], np.float32).reshape(h, w, 4)

# facce dei cappelli e dei gambi (sopra il ceppo), disegnate in una maschera UV
zs = np.array([(ob.matrix_world @ v.co).z for v in me.vertices])
zcut = zs.min() + BASE * (zs.max() - zs.min())
uv = me.uv_layers.active.data
up = np.zeros((h, w), bool)  # righe dal basso come img.pixels
me.calc_loop_triangles()
for t in me.loop_triangles:
    if min(zs[i] for i in t.vertices) < zcut:
        continue
    q = np.array([(uv[l].uv.x * w, uv[l].uv.y * h) for l in t.loops])
    x0, y0 = np.floor(q.min(0)).astype(int).clip(0, [w - 1, h - 1])
    x1, y1 = np.ceil(q.max(0)).astype(int).clip(0, [w - 1, h - 1])
    gy, gx = np.mgrid[y0:y1 + 1, x0:x1 + 1] + 0.5
    (ax, ay), (bx, by), (cx_, cy_) = q
    den = (by - cy_) * (ax - cx_) + (cx_ - bx) * (ay - cy_)
    if abs(den) < 1e-9:
        continue
    l1 = ((by - cy_) * (gx - cx_) + (cx_ - bx) * (gy - cy_)) / den
    l2 = ((cy_ - ay) * (gx - cx_) + (ax - cx_) * (gy - cy_)) / den
    e = 0.02
    up[y0:y1 + 1, x0:x1 + 1] |= (l1 >= -e) & (l2 >= -e) & (1 - l1 - l2 >= -e)
rgb = px[..., :3]
mx, mn = rgb.max(2), rgb.min(2)
sat = (mx - mn) / np.maximum(mx, 1e-4)
cap = up & (sat > 0.25) & (rgb[..., 0] >= rgb[..., 2])
lum = rgb.mean(2)
rel = lum / lum[cap].mean()
rgb[cap] = np.clip(color * rel[cap, None], 0, 1)
# puntini bianchi sparsi dentro i cappelli
ys, xs = np.nonzero(cap)
yy, xx = np.mgrid[0:h, 0:w]
for i in rng.choice(len(ys), min(NSP, len(ys)), replace=False):
    r = rng.uniform(0.006, 0.013) * w
    cy, cx = ys[i], xs[i]
    y0, y1, x0, x1 = int(max(cy - r, 0)), int(min(cy + r + 1, h)), int(max(cx - r, 0)), int(min(cx + r + 1, w))
    d = np.hypot(yy[y0:y1, x0:x1] - cy, xx[y0:y1, x0:x1] - cx) / r
    m = (d < 1) & cap[y0:y1, x0:x1]
    rgb[y0:y1, x0:x1][m] = (np.array([0.92, 0.9, 0.84]) * (0.85 + 0.15 * rel[y0:y1, x0:x1][m, None]))
px[..., :3] = rgb
img.pixels = px.ravel()
img.pack()
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_yup=True)
print(f"RECOLOR cap_px={int(cap.sum())} ({cap.mean()*100:.1f}%) spots={NSP}")
