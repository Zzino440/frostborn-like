"""Orlo schiarito da UltraTex: la fascia più bassa della gonna prende media e contrasto della fascia subito sopra.

UltraTex vede l'orlo anche dalla vista di sotto e lo dipinge più chiaro (torso huscarl: frangia biancastra). Qui si
trovano sulle UV le facce dell'orlo (fino a `--band` sopra il punto più basso del capo, braccia escluse) e quelle di
riferimento (da `--band` a 3 × `--band`), e nell'albedo a 4K i pixel dell'orlo vengono portati, canale per canale,
alla media e alla deviazione del riferimento (la trama della maglia resta), con 4 px di sfumatura.

Uso: blender.exe --background --factory-startup --python tools/blender/hem_tone.py -- \
         <capo.glb> <oggetto> <albedo_in.png> <albedo_out.png> [--band 0.04]
"""
import sys

import bpy
import numpy as np

args = sys.argv[sys.argv.index("--") + 1:]
src, name, img_in, img_out = args[:4]
band = float(args[args.index("--band") + 1]) if "--band" in args else 0.04
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
obj = bpy.data.objects[name]
me, mw = obj.data, obj.matrix_world
co = [mw @ v.co for v in me.vertices]
zmin = min(c.z for c in co)
uv = me.uv_layers.active.data
hem, ref = [], []
for p in me.polygons:
    zs = [co[i].z for i in p.vertices]
    if max(abs(co[i].x) for i in p.vertices) > 0.35:  # maniche
        continue
    poly = [tuple(uv[li].uv) for li in p.loop_indices]
    if min(zs) < zmin + band:
        hem.append(poly)
    elif min(zs) < zmin + 3 * band:
        ref.append(poly)
print("HEM zmin %.3f facce orlo %d riferimento %d" % (zmin, len(hem), len(ref)))

img = bpy.data.images.load(img_in)
w, h = img.size
px = np.array(img.pixels[:], np.float32).reshape(h, w, 4)  # riga 0 = v 0


def mask(polys):
    m = np.zeros((h, w), np.float32)
    for poly in polys:
        p = np.array(poly) * [w, h]
        for k in range(1, len(p) - 1):
            a, b, c = p[0], p[k], p[k + 1]
            x0, y0 = np.maximum(np.floor(np.minimum(np.minimum(a, b), c)).astype(int) - 2, 0)
            x1, y1 = np.minimum(np.ceil(np.maximum(np.maximum(a, b), c)).astype(int) + 2, [w - 1, h - 1])
            if x1 < x0 or y1 < y0:
                continue
            ys, xs = np.mgrid[y0:y1 + 1, x0:x1 + 1] + 0.5
            d = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
            if abs(d) < 1e-9:
                continue
            l1 = ((b[1] - c[1]) * (xs - c[0]) + (c[0] - b[0]) * (ys - c[1])) / d
            l2 = ((c[1] - a[1]) * (xs - c[0]) + (a[0] - c[0]) * (ys - c[1])) / d
            inside = (l1 >= -0.02) & (l2 >= -0.02) & (1 - l1 - l2 >= -0.02)
            m[y0:y1 + 1, x0:x1 + 1] = np.maximum(m[y0:y1 + 1, x0:x1 + 1], inside)
    return m


m_hem, m_ref = mask(hem), mask(ref) > 0.5
for _ in range(4):  # oltre il bordo delle isole (padding) e sfumatura
    m_hem = np.maximum.reduce([m_hem, np.roll(m_hem, 1, 0), np.roll(m_hem, -1, 0), np.roll(m_hem, 1, 1), np.roll(m_hem, -1, 1)])
for _ in range(4):
    m_hem = (m_hem + np.roll(m_hem, 1, 0) + np.roll(m_hem, -1, 0) + np.roll(m_hem, 1, 1) + np.roll(m_hem, -1, 1)) / 5
core = m_hem > 0.5
rgb = px[..., :3]
fixed = rgb.copy()
for ch in range(3):
    src_c, ref_c = rgb[..., ch][core], rgb[..., ch][m_ref & ~core]
    fixed[..., ch] = (rgb[..., ch] - src_c.mean()) / max(src_c.std(), 1e-4) * ref_c.std() + ref_c.mean()
    print("HEM canale %d: orlo %.3f±%.3f → %.3f±%.3f" % (ch, src_c.mean(), src_c.std(), ref_c.mean(), ref_c.std()))
px[..., :3] = rgb * (1 - m_hem[..., None]) + np.clip(fixed, 0, 1) * m_hem[..., None]
img.pixels[:] = px.ravel()
img.filepath_raw = img_out
img.file_format = "PNG"
img.save()
print("HEM →", img_out)
