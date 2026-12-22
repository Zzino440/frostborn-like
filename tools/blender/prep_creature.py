"""Prepara per il rig un modello di creatura appena texturizzato (Meshy lo dà sfaccettato, centrato e alto 1).

Uso (Blender headless):
  blender --background --factory-startup --python tools/blender/prep_creature.py -- <in.glb> <out.glb>
      --height 2.7 | --scale 1.9 [--turn -90] [--smooth 60] [--piece-smooth 25] [--piece-faces 70]

--height = altezza finale in metri (tutto il modello); --scale = moltiplicatore, al posto di --height.
--turn   = gradi attorno alla verticale: il muso deve finire verso +Z del glTF, se no il rig fallisce
           (un modello di profilo che guarda +X vuole -90).
--smooth = angolo sotto cui uno spigolo è liscio (Meshy dopo la texture ha le normali piatte, una per faccia).
--piece-smooth, --piece-faces = pezzi staccati piccoli (cristalli, artigli): angolo più basso, restano sfaccettati.
Piedi a terra e centro in pianta; saldati i vertici doppi, UV e texture intatte. Stampa "STATS".
"""
import math
import sys

import bmesh
import bpy
from mathutils import Matrix

args = sys.argv[sys.argv.index("--") + 1:]
src, out = args[:2]


def opt(name: str, default: float) -> float:
    return float(args[args.index(name) + 1]) if name in args else default


bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
o = next(o for o in bpy.context.scene.objects if o.type == "MESH")
bpy.context.view_layer.objects.active = o
o.select_set(True)
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
bpy.ops.mesh.customdata_custom_splitnormals_clear()

bm = bmesh.new()
bm.from_mesh(o.data)
bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
bmesh.ops.transform(bm, matrix=Matrix.Rotation(math.radians(opt("--turn", 0.0)), 4, "Z"), verts=bm.verts)
lo = [min(v.co[i] for v in bm.verts) for i in range(3)]
hi = [max(v.co[i] for v in bm.verts) for i in range(3)]
scale = opt("--height", 0.0) / (hi[2] - lo[2]) if "--height" in args else opt("--scale", 1.0)
bmesh.ops.transform(bm, verts=bm.verts, matrix=Matrix.Scale(scale, 4) @ Matrix.Translation(
    (-(lo[0] + hi[0]) / 2, -(lo[1] + hi[1]) / 2, -lo[2])))

# pezzi staccati piccoli (cristalli, artigli): spigoli vivi già a pochi gradi
small = set()
seen = set()
for start in bm.verts:
    if start in seen:
        continue
    piece, stack = [], [start]
    seen.add(start)
    while stack:
        v = stack.pop()
        piece.append(v)
        for e in v.link_edges:
            w = e.other_vert(v)
            if w not in seen:
                seen.add(w)
                stack.append(w)
    faces = {f for v in piece for f in v.link_faces}
    if len(faces) <= opt("--piece-faces", 70):
        small |= {e for v in piece for e in v.link_edges}
smooth, piece_smooth = math.radians(opt("--smooth", 60)), math.radians(opt("--piece-smooth", 25))
for f in bm.faces:
    f.smooth = True
for e in bm.edges:
    limit = piece_smooth if e in small else smooth
    e.smooth = len(e.link_faces) != 2 or e.calc_face_angle(0.0) < limit
bm.to_mesh(o.data)
bm.free()
o.data.update()

bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_yup=True, export_apply=True,
                          export_image_format="AUTO", export_tangents=False)
o.data.calc_loop_triangles()
size = [round(max(v.co[i] for v in o.data.vertices) - min(v.co[i] for v in o.data.vertices), 3) for i in range(3)]
print(f"STATS tris={len(o.data.loop_triangles)} verts={len(o.data.vertices)} scala={scale:.3f} "
      f"larghezza/profondità/altezza={size}")
