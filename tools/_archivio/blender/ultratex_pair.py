"""Guanti per UltraTex: i due pezzi in piedi e affiancati come nel concept (mano in basso, dorso verso -Y), UV invariate.
Uso: blender.exe --background --factory-startup --python tools/blender/ultratex_pair.py -- <guanti.glb> <out.glb>"""
import bpy, sys
from mathutils import Vector, Matrix
src, dst = sys.argv[sys.argv.index("--") + 1:][:2]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
o = next(ob for ob in bpy.data.objects if ob.type == "MESH" and ob.vertex_groups)   # il capo, non le forme d'osso
mw = o.matrix_world.copy()
o.parent = None; o.modifiers.clear()
o.data.transform(mw); o.matrix_world = Matrix()
sides = {s: [v for v in o.data.vertices if v.co.x * s > 0] for s in (1, -1)}   # prima di spostarne uno
for s in (1, -1):
    vs = sides[s]
    top = Vector((s * min(abs(v.co.x) for v in vs), sum(v.co.y for v in vs) / len(vs), sum(v.co.z for v in vs) / len(vs)))
    Rm = Matrix(((0.0, s * 1.0, 0.0), (0.0, 0.0, -1.0), (-s * 1.0, 0.0, 0.0)))
    place = Vector((s * 0.09, 0, 1.0))
    for v in vs:
        v.co = Rm @ (v.co - top) + place
for ob in list(bpy.data.objects):
    if ob is not o:
        bpy.data.objects.remove(ob)
xs=[v.co for v in o.data.vertices]
print("PAIR min", [round(min(p[i] for p in xs),3) for i in range(3)], "max", [round(max(p[i] for p in xs),3) for i in range(3)])
o.select_set(True)
bpy.ops.export_scene.gltf(filepath=dst, export_format="GLB", use_selection=True)
