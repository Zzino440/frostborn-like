"""Roccia leggera per le rupi (game/world/cliffs/cliffs.gd): il masso di calcare ridotto a pochi triangoli e squadrato, da
ripetere a decine lungo una parete. Solo forma, UV e normali: il materiale lo mette la zona.

Uso (Blender headless):
  blender --background --factory-startup --python tools/blender/make_cliff_rock.py -- <masso.glb> <out.glb> [--tris 360]
"""
import sys

import bpy
from mathutils import Vector

args = sys.argv[sys.argv.index("--") + 1:]
src, out = args[:2]
tris = int(args[args.index("--tris") + 1]) if "--tris" in args else 360

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
rock = max((o for o in bpy.context.scene.objects if o.type == "MESH"), key=lambda o: len(o.data.polygons))
for o in list(bpy.context.scene.objects):
    if o != rock:
        bpy.data.objects.remove(o)
bpy.context.view_layer.objects.active = rock
rock.select_set(True)
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
rock.data.calc_loop_triangles()
mod = rock.modifiers.new("slim", "DECIMATE")
mod.ratio = tris / len(rock.data.loop_triangles)
bpy.ops.object.modifier_apply(modifier="slim")
# più squadrato: i fianchi si allargano verso il cubo, così due rocce vicine si chiudono e la cima resta piana
co = [v.co.copy() for v in rock.data.vertices]
lo = Vector((min(c[i] for c in co) for i in range(3)))
hi = Vector((max(c[i] for c in co) for i in range(3)))
mid, half = (lo + hi) * 0.5, (hi - lo) * 0.5
for v in rock.data.vertices:
    q = Vector(((v.co[i] - mid[i]) / half[i] for i in range(3)))
    m = max(abs(q.x), abs(q.y), abs(q.z), 1e-4)
    box = q / m
    v.co = Vector((mid[i] + half[i] * (q[i] * 0.55 + box[i] * 0.45 * min(1.0, q.length * 1.1)) for i in range(3)))
rock.data.materials.clear()
rock.name = rock.data.name = "Boulder"
for p in rock.data.polygons:
    p.use_smooth = True
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_yup=True, export_materials="NONE")
rock.data.calc_loop_triangles()
print(f"STATS tris={len(rock.data.loop_triangles)} size={[round(h * 2, 2) for h in half]}")
