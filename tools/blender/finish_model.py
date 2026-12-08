"""Finitura di un modello TRELLIS.2 per il gioco: scala reale, origine, un solo oggetto, export .glb pulito.

Uso (Blender headless):
  blender.exe --background --factory-startup --python tools/blender/finish_model.py -- <in.glb> <out.glb> <dimensione_m> [--grip <altezza_m>]

<dimensione_m> = lato più lungo dell'oggetto in metri (es. 0.7 per il piccone): il modello viene scalato in proporzione.
--grip = oggetti da impugnare: aggiunge il punto "Grip" sull'asse del manico, <altezza_m> dalla sua estremità bassa
  (centro del pugno). L'asse si ricava dal 40% basso del modello (il manico), quindi va bene anche se TRELLIS lo fa inclinato.
  Assi in Godot: +Y lungo il manico verso la testa, +X verso il lato che colpisce, nel piano principale dell'oggetto
  (se il lato è al contrario, ruota Grip di 180° su Y in Blender).
  Il gioco allinea Grip al punto di presa della mano (docs/character.md → "Oggetti in mano").
Origine: centro della base (il modello poggia su Y=0 in Godot). Assi glTF standard (+Y su, fronte -Z… come esce da TRELLIS).
Materiale e texture restano quelli di TRELLIS (colore, ORM, normal): l'exporter glTF li reimpacchetta.
Stampa una riga "STATS" con triangoli, dimensioni, texture.
"""
import os
import sys

import bpy
from mathutils import Vector

args = sys.argv[sys.argv.index("--") + 1:]
src, out, size_m = args[:3]
size_m = float(size_m)
grip_m = float(args[args.index("--grip") + 1]) if "--grip" in args else None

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

# Punto di presa: empty sull'asse del manico (Z di Blender = Y di Godot)
if grip_m is not None:
    from mathutils import Matrix
    height = (hi - lo).z
    # centro (x, y) del manico a fette di altezza, nel 40% basso del modello
    zs, xs, ys = [], [], []
    for i in range(8):
        z0, z1 = height * 0.4 * i / 8, height * 0.4 * (i + 1) / 8
        sl = [v.co for v in obj.data.vertices if z0 <= v.co.z < z1]
        if sl:
            zs.append((z0 + z1) / 2)
            xs.append((min(c.x for c in sl) + max(c.x for c in sl)) / 2)
            ys.append((min(c.y for c in sl) + max(c.y for c in sl)) / 2)
    def fit(a, b):  # retta b = m*a + q ai minimi quadrati
        n, sa, sb = len(a), sum(a), sum(b)
        m = (n * sum(i * j for i, j in zip(a, b)) - sa * sb) / (n * sum(i * i for i in a) - sa * sa)
        return m, (sb - m * sa) / n
    mx, qx = fit(zs, xs)
    my, qy = fit(zs, ys)
    axis = Vector((mx, my, 1.0)).normalized()
    side = Vector((0, 1, 0)).cross(axis).normalized()   # perpendicolare al manico nel piano X-Z di Blender
    grip = bpy.data.objects.new("Grip", None)
    grip.matrix_world = Matrix.Translation(Vector((qx, qy, 0.0)) + axis * grip_m) @ Matrix(
        (side, axis.cross(side), axis)).transposed().to_4x4()
    bpy.context.scene.collection.objects.link(grip)
    print(f"GRIP manico inclinato di {axis.angle(Vector((0, 0, 1))) * 57.2958:.1f} gradi, punto {tuple(round(c, 3) for c in grip.location)}")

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
      f"file_mb={os.path.getsize(out) / 1048576:.2f}" + (f" grip_m={grip_m}" if grip_m is not None else ""))
