"""Alleggerisce un .glb finito: texture più piccole, JPEG invece di PNG, meno triangoli. Punti vuoti (Grip, Ore…) intatti.

Uso (Blender headless):
  blender.exe --background --factory-startup --python tools/blender/slim_model.py -- <in.glb> <out.glb> [--tex 512] [--tris 2000] [--png]

--tex  = lato massimo delle texture (ridimensiona solo se più grandi).
--tris = triangoli finali (decimazione "collapse" che tiene i bordi UV); omesso = invariati.
--png  = tiene il PNG (default JPEG: in Godot le texture vengono comunque ricompresse in VRAM, il JPEG pesa solo meno su disco).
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
bpy.ops.import_scene.gltf(filepath=src)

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
