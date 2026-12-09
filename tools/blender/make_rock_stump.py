"""Moncone del giacimento: schiaccia il masso finito sopra un'altezza invece di tagliarlo, così topologia,
UV e texture restano quelle della roccia (un taglio va chiuso con un tappo, e le UV del tappo saltano
tra le isole dell'atlante). Lo schiacciamento varia con un rumore liscio: il profilo resta irregolare.

Uso (Blender headless):
  blender.exe --background --factory-startup --python tools/blender/make_rock_stump.py -- <in.glb> <out.glb> [--height 0.22] [--squash 0.15] [--vary 0.12]

--height = frazione dell'altezza sopra cui si schiaccia; --squash = quanto resta della parte alta (0 = piatta);
--vary = quanto varia lo schiacciamento da un punto all'altro. I punti Ore_NN vengono tolti. Stampa "STATS".
"""
import math
import random
import sys

import bpy

args = sys.argv[sys.argv.index("--") + 1:]
src, out = args[:2]
def opt(name, default):
    return float(args[args.index(name) + 1]) if name in args else default
height = opt("--height", 0.22)
squash = opt("--squash", 0.15)
vary = opt("--vary", 0.12)

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
obj = [o for o in bpy.context.scene.objects if o.type == "MESH"][0]
for o in [o for o in bpy.context.scene.objects if o.type != "MESH"]:
    bpy.data.objects.remove(o)   # punti Ore_NN: il moncone non ha minerale

me = obj.data
zs = [v.co.z for v in me.vertices]
z0, z1 = min(zs), max(zs)
cut_z = z0 + (z1 - z0) * height

random.seed(7)
waves = [(random.uniform(3, 7), random.uniform(0, 6.3), random.uniform(0, 6.3)) for _ in range(3)]
for v in me.vertices:
    if v.co.z <= cut_z:
        continue
    n = sum(math.sin(v.co.x * f + a) * math.cos(v.co.y * f + b) for f, a, b in waves) / 3
    k = max(0.0, squash + n * vary)
    v.co.z = cut_z + (v.co.z - cut_z) * k

# Normali ricalcolate dalla forma nuova (quelle importate sono del masso alto)
if me.has_custom_normals:
    bpy.context.view_layer.objects.active = obj
    bpy.ops.mesh.customdata_custom_splitnormals_clear()
me.update()

bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", use_selection=False)
dims = obj.dimensions
print(f"STATS tris={sum(len(p.vertices) - 2 for p in me.polygons)} size={dims.x:.2f}x{dims.y:.2f}x{dims.z:.2f} cut_z={cut_z:.3f}")
