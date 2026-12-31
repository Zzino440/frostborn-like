"""La statua dei tumuli, nata da un modello generato: misura, posto, colori dei vertici e ombra d'angolo come quelli del kit (convenzioni in
make_barrow_kit.py; docs/dungeon.md → «Il kit»). La torcia che si faceva qui non c'è più: make_barrow_lights.py.
Uso: blender --background --factory-startup --python tools/blender/barrow_meshy_piece.py -- <sorgente.glb> <uscita.glb>
Il modello generato guarda +Z di Godot (-Y qui); l'origine va a terra, al centro del piede.
"""
import os
import sys

import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sys.dont_write_bytecode = True
from barrow_kit.core import STATS, Piece

TALL = 2.75              # altezza della statua (m)

source, out = sys.argv[sys.argv.index("--") + 1:]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=source)
model = next(o for o in bpy.context.scene.objects if o.type == "MESH")
mesh = model.data
mesh.transform(model.matrix_world)
low = Vector([min(v.co[i] for v in mesh.vertices) for i in range(3)])
high = Vector([max(v.co[i] for v in mesh.vertices) for i in range(3)])
mesh.transform(Matrix.Scale(TALL / (high.z - low.z), 4) @ Matrix.Translation((-(low.x + high.x) / 2, -(low.y + high.y) / 2, -low.z)))

piece = Piece("statue", 1.0)
verts = {}
for face in mesh.polygons:
    corners = []
    for i in face.vertices:
        key = tuple(round(c, 5) for c in mesh.vertices[i].co)      # i vertici doppi delle cuciture tornano uno solo
        if key not in verts:
            verts[key] = piece.bm.verts.new(mesh.vertices[i].co)
        corners.append(verts[key])
    if len(set(corners)) < 3 or piece.bm.faces.get(corners):
        continue
    new = piece.bm.faces.new(corners)
    new.smooth = True
    new.normal_update()                    # `done` cerca gli spigoli vivi dalle normali
    for loop in new.loops:
        loop[piece.color] = (1.0, 0.35 if loop.vert.co.z < 0.22 else 0.72, 0.0, piece.cut)
bpy.data.objects.remove(model)
piece.done(sharp=0.7, shade=1.45, reach=0.5, rays=40)
print("STATS", STATS)
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_apply=True, export_materials="NONE", export_yup=True,
                          export_vertex_color="ACTIVE", export_all_vertex_colors=True, export_animations=False)
