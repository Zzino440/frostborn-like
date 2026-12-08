"""Finitura di un modello TRELLIS.2 per il gioco: scala reale, origine, un solo oggetto, export .glb pulito.

Uso (Blender headless):
  blender.exe --background --factory-startup --python tools/blender/finish_model.py -- <in.glb> <out.glb> <dimensione_m>

<dimensione_m> = lato più lungo dell'oggetto in metri (es. 0.7 per il piccone): il modello viene scalato in proporzione.
Origine: centro della base (il modello poggia su Y=0 in Godot). Assi glTF standard (+Y su, fronte -Z… come esce da TRELLIS).
Materiale e texture restano quelli di TRELLIS (colore, ORM, normal): l'exporter glTF li reimpacchetta.
Stampa una riga "STATS" con triangoli, dimensioni, texture.
"""
import os
import sys

import bpy
from mathutils import Vector

src, out, size_m = sys.argv[sys.argv.index("--") + 1:][:3]
size_m = float(size_m)

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]

# Un solo oggetto, trasformazioni applicate, senza genitori (empty dell'import)
bpy.ops.object.select_all(action="DESELECT")
for o in meshes:
    o.select_set(True)
bpy.context.view_layer.objects.active = meshes[0]
bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")
if len(meshes) > 1:
    bpy.ops.object.join()
obj = bpy.context.view_layer.objects.active
for o in [o for o in bpy.context.scene.objects if o is not obj]:
    bpy.data.objects.remove(o, do_unlink=True)
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

# Scala: lato più lungo = size_m
pts = [obj.matrix_world @ Vector(c) for c in obj.bound_box]
lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
k = size_m / max(hi - lo)
obj.scale = (k, k, k)
bpy.ops.object.transform_apply(scale=True)

# Origine al centro della base (Z di Blender = Y di Godot)
lo, hi = lo * k, hi * k
base = Vector(((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, lo.z))
obj.data.transform(__import__("mathutils").Matrix.Translation(-base))
obj.location = (0, 0, 0)
obj.name = obj.data.name = os.path.splitext(os.path.basename(out))[0]

obj.data.calc_loop_triangles()
tris = len(obj.data.loop_triangles)
dims = (hi - lo)

bpy.ops.export_scene.gltf(
    filepath=out, export_format="GLB", use_selection=False,
    export_image_format="AUTO", export_yup=True, export_apply=True,
)
texs = sorted({f"{im.size[0]}x{im.size[1]}" for im in bpy.data.images if im.size[0]})
print(f"STATS tris={tris} size_m={dims.x:.2f}x{dims.y:.2f}x{dims.z:.2f} "
      f"textures={len([i for i in bpy.data.images if i.size[0]])} ({', '.join(texs)}) "
      f"file_mb={os.path.getsize(out) / 1048576:.2f}")
