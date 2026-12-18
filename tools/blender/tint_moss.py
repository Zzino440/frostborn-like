"""Abbassa il verde (muschio, erba) del colore base di un .glb verso un bruno-grigio di terra, lasciando chiazze di muschio.
Uso: blender --background --factory-startup --python tint_moss.py -- <in.glb> <out.glb> [--keep 0.3] [--earth 0.32,0.29,0.25]
--keep  = quota di muschio che resta (chiazze dal rumore, 0..1)
--earth = colore di terra (sRGB 0..1) verso cui va il verde
Nato per la base della palizzata in rovina (2026-12-18): su ghiaia una striscia verde piena sembrava una zolla di prato.
"""
import sys
import bpy
import numpy as np

args = sys.argv[sys.argv.index("--") + 1:]
src, out = args[0], args[1]
keep = float(args[args.index("--keep") + 1]) if "--keep" in args else 0.3
earth = np.array([float(v) for v in (args[args.index("--earth") + 1] if "--earth" in args else "0.32,0.29,0.25").split(",")])

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)

images = set()
for mat in bpy.data.materials:
    if not mat.node_tree:
        continue
    bsdf = next((n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
    if bsdf and bsdf.inputs["Base Color"].is_linked:
        node = bsdf.inputs["Base Color"].links[0].from_node
        if node.type == "TEX_IMAGE" and node.image:
            images.add(node.image)

for img in images:
    w, h = img.size
    px = np.array(img.pixels[:], dtype=np.float32).reshape(h, w, 4)
    rgb = px[..., :3]
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    # quanto è verde: tinta tra giallo-verde e verde (50°–160°) con un minimo di saturazione (il muschio è oliva spento)
    mx, mn = rgb.max(-1), rgb.min(-1)
    d = np.maximum(mx - mn, 1e-6)
    hue = np.where(mx == g, 60.0 * ((b - r) / d) + 120.0, np.where(mx == r, (60.0 * ((g - b) / d)) % 360.0, 60.0 * ((r - g) / d) + 240.0))
    sat = (mx - mn) / np.maximum(mx, 1e-6)
    green = np.clip((hue - 50.0) / 15.0, 0, 1) * np.clip((160.0 - hue) / 15.0, 0, 1) * np.clip((sat - 0.12) / 0.1, 0, 1)
    # chiazze di muschio che restano: rumore a blocchi sfumato
    rng = np.random.default_rng(7)
    cells = rng.random((h // 32 + 2, w // 32 + 2)).astype(np.float32)
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32) / 32.0
    y0, x0 = yy.astype(int), xx.astype(int)
    fy, fx = yy - y0, xx - x0
    n = (cells[y0, x0] * (1 - fx) * (1 - fy) + cells[y0, x0 + 1] * fx * (1 - fy)
         + cells[y0 + 1, x0] * (1 - fx) * fy + cells[y0 + 1, x0 + 1] * fx * fy)
    moss = np.clip((keep - n) / 0.15 + 0.5, 0.0, 1.0)  # 1 = resta muschio
    amount = green * (1.0 - 0.85 * moss)
    lum = (0.3 * r + 0.59 * g + 0.11 * b)[..., None]
    target = earth[None, None, :] * (lum / 0.3)  # stessa luce del pixel, tinta di terra
    rgb[:] = rgb * (1 - amount[..., None]) + np.clip(target, 0, 1) * amount[..., None]
    img.pixels[:] = px.ravel()
    img.update()
    img.pack()
    print("TINT", img.name, f"{w}x{h}", "pixel verdi", int((green > 0.5).sum()))

bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", use_selection=False, export_yup=True,
                          export_image_format="JPEG", export_jpeg_quality=85)
