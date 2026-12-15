"""Alleggerisce un .glb finito: texture più piccole, JPEG invece di PNG, meno triangoli. Punti vuoti (Grip, Ore…) intatti.

Uso (Blender headless):
  blender.exe --background --factory-startup --python tools/blender/slim_model.py -- <in.glb> <out.glb> [--tex 512] [--tris 2000] [--png] [--fill [soglia]]

--tex  = lato massimo delle texture (ridimensiona solo se più grandi).
--tris = triangoli finali (decimazione "collapse" che tiene i bordi UV); omesso = invariati.
--png  = tiene il PNG (default JPEG: in Godot le texture vengono comunque ricompresse in VRAM, il JPEG pesa solo meno su disco).
--fill = riempie i punti neri della texture del colore con il colore valido più vicino (TRELLIS sotto ~1500 tris lascia
         nere le zone dove la mesh ridotta resta dentro il volume: sasso da 800 tris, 11% della texture).
         Soglia = luminosità sotto cui un punto è un buco (0-1, default 0.06 = solo nero puro; pietra chiara: 0.19,
         i buchi hanno il bordo grigio scuro; non usarla alta su materiali scuri come la corteccia).
Stampa "STATS".
"""
import os
import sys

import bpy

args = sys.argv[sys.argv.index("--") + 1:]
src, out = args[:2]
tex = int(args[args.index("--tex") + 1]) if "--tex" in args else 512
tris = int(args[args.index("--tris") + 1]) if "--tris" in args else None

bpy.ops.wm.read_factory_settings(use_empty=True)
# modelli animati (Meshy, 30 fps): a 24 fps, quelli della scena vuota, l'export ricampiona e accorcia le clip
bpy.context.scene.render.fps = 30
bpy.ops.import_scene.gltf(filepath=src)
# modelli con scheletro: l'icosfera che l'import crea come forma delle ossa non si esporta ma falserebbe i triangoli
for shape in {pb.custom_shape for a in bpy.context.scene.objects if a.type == "ARMATURE"
              for pb in a.pose.bones if pb.custom_shape}:
    bpy.data.objects.remove(shape)

if "--fill" in args:
    import numpy as np
    nxt = args[args.index("--fill") + 1:][:1]
    fill = float(nxt[0]) if nxt and not nxt[0].startswith("--") else 0.06
    for mat in bpy.data.materials:
        bsdf = next((n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None) if mat.use_nodes else None
        link = bsdf.inputs["Base Color"].links[0] if bsdf and bsdf.inputs["Base Color"].links else None
        im = link.from_node.image if link and link.from_node.type == "TEX_IMAGE" else None
        if not im:
            continue
        w, h = im.size
        px = np.empty(w * h * 4, dtype=np.float32)
        im.pixels.foreach_get(px)
        px = px.reshape(h, w, 4)
        hole = px[..., :3].max(-1) < fill
        filled = int(hole.sum())
        while hole.any():  # si allarga dai bordi: ogni buco prende la media dei vicini già validi
            acc = np.zeros_like(px[..., :3])
            cnt = np.zeros((h, w), dtype=np.float32)
            for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
                ok = np.roll(~hole, (dy, dx), (0, 1))
                acc += np.roll(px[..., :3], (dy, dx), (0, 1)) * ok[..., None]
                cnt += ok
            new = hole & (cnt > 0)
            if not new.any():
                break
            px[new, :3] = acc[new] / cnt[new][:, None]
            hole &= ~new
        im.pixels.foreach_set(px.ravel())
        im.update()
        im.pack()  # senza update + pack l'export riscrive i byte originali
        print(f"FILL {im.name}: {100 * filled / (w * h):.1f}% riempito")

for im in bpy.data.images:
    w, h = im.size
    if max(w, h) > tex:
        im.scale(max(1, w * tex // max(w, h)), max(1, h * tex // max(w, h)))

total = 0
for o in [o for o in bpy.context.scene.objects if o.type == "MESH"]:
    o.data.calc_loop_triangles()
    n = len(o.data.loop_triangles)
    if tris and n > tris:
        m = o.modifiers.new("slim", "DECIMATE")
        m.ratio = tris / n
        m.delimit = {"UV", "SEAM"}
        bpy.context.view_layer.objects.active = o
        bpy.ops.object.modifier_apply(modifier=m.name)
        o.data.calc_loop_triangles()
    total += len(o.data.loop_triangles)

bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", use_selection=False, export_yup=True,
                          export_apply=True, export_extras=True,
                          export_image_format="AUTO" if "--png" in args else "JPEG", export_jpeg_quality=85)
print(f"STATS tris={total} textures={sorted({tuple(i.size) for i in bpy.data.images if i.size[0]})} "
      f"file_mb={os.path.getsize(out) / 1048576:.2f}")
