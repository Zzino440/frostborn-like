"""Sulla punta rifatta: normal map piatta e occlusione (R della ORM) uniforme, sfumate al bordo (UV da boots_toe_fix.py).
Uso: blender --background --factory-startup --python tools/blender/boots_toe_maps.py -- <in.glb> <uv_mask.json> <out.glb>"""
import bpy, sys, json
import numpy as np
src, uvjson, dst = sys.argv[sys.argv.index("--") + 1:][:3]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
tris = json.load(open(uvjson))
def mask_for(w, h):
    m = np.zeros((h, w), np.float32)
    for poly in tris:
        p = np.array(poly) * [w, h]
        for k in range(1, len(p) - 1):
            a, b, c = p[0], p[k], p[k + 1]
            x0, y0 = np.floor(np.minimum(np.minimum(a, b), c)).astype(int) - 2
            x1, y1 = np.ceil(np.maximum(np.maximum(a, b), c)).astype(int) + 2
            x0, y0 = max(x0, 0), max(y0, 0); x1, y1 = min(x1, w - 1), min(y1, h - 1)
            if x1 < x0 or y1 < y0: continue
            ys, xs = np.mgrid[y0:y1 + 1, x0:x1 + 1] + 0.5
            d = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
            if abs(d) < 1e-9: continue
            l1 = ((b[1] - c[1]) * (xs - c[0]) + (c[0] - b[0]) * (ys - c[1])) / d
            l2 = ((c[1] - a[1]) * (xs - c[0]) + (a[0] - c[0]) * (ys - c[1])) / d
            l3 = 1 - l1 - l2
            e = -1.5 / max(w, h) * 0 - 0.02  # margine per non lasciare fessure
            inside = (l1 >= e) & (l2 >= e) & (l3 >= e)
            m[y0:y1 + 1, x0:x1 + 1] = np.maximum(m[y0:y1 + 1, x0:x1 + 1], inside)
    # dilata 2 px e sfuma 3 px
    for _ in range(2):
        m = np.maximum.reduce([m, np.roll(m, 1, 0), np.roll(m, -1, 0), np.roll(m, 1, 1), np.roll(m, -1, 1)])
    for _ in range(3):
        m = (m + np.roll(m, 1, 0) + np.roll(m, -1, 0) + np.roll(m, 1, 1) + np.roll(m, -1, 1)) / 5
    return m
for img in bpy.data.images:
    n = img.name.lower()
    if "normal" not in n and "orm" not in n: continue
    w, h = img.size
    px = np.array(img.pixels[:], np.float32).reshape(h, w, 4)  # riga 0 = basso = v 0
    m = mask_for(w, h)[..., None]
    if "normal" in n:
        px[..., :3] = px[..., :3] * (1 - m) + np.array([0.5, 0.5, 1.0]) * m
    else:
        r = np.median(px[..., 0][m[..., 0] < 0.01])
        px[..., 0] = px[..., 0] * (1 - m[..., 0]) + r * m[..., 0]
    img.pixels[:] = px.ravel()
    img.update()
    print("MASKED", img.name, w, h, "pix", int((m > 0.5).sum()))
bpy.ops.export_scene.gltf(filepath=dst, export_format="GLB", export_image_format="AUTO")
