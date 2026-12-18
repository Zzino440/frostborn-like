"""Stacca le braci di una fucina in un oggetto a sé, per accenderle in gioco.

blender.exe --background --factory-startup --python tools/blender/add_embers.py -- <in.glb> <out.glb> --box x0 x1 y0 y1 z1 [--max-l 0.32] [--red]

Facce scure e grigie (luminanza del colore < --max-l, quasi senza saturazione) con il centro nel riquadro (m, assi di
Blender, z da 0 a z1) diventano l'oggetto `Embers` col materiale `Embers` (stessa texture: spente sembrano uguali); il
resto resta `Body`. Aggiunge il punto vuoto `FlameTop` al centro della bocca in cima (media dei vertici più alti), dove
il gioco mette la fiamma. --red colora `Embers` di rosso pieno per controllare in anteprima cosa ha preso.
Texture in JPEG come slim_model.py.
"""
import sys

import bmesh
import bpy
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:]
src, out = argv[0], argv[1]
x0, x1, y0, y1, z1 = (float(v) for v in argv[argv.index("--box") + 1:argv.index("--box") + 6])
max_l = float(argv[argv.index("--max-l") + 1]) if "--max-l" in argv else 0.32

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
body = [o for o in bpy.data.objects if o.type == "MESH"][0]
bpy.context.view_layer.objects.active = body
body.select_set(True)
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
body.name = "Body"

mat = body.data.materials[0]
img = next(n.image for n in mat.node_tree.nodes if n.type == "TEX_IMAGE"
           and any(l.to_socket.name == "Base Color" for l in n.outputs[0].links))
W, H = img.size
px = img.pixels[:]

bm = bmesh.new()
bm.from_mesh(body.data)
uv = bm.loops.layers.uv.active
picked = []
for f in bm.faces:
    c = f.calc_center_median()
    if not (x0 <= c.x <= x1 and y0 <= c.y <= y1 and c.z <= z1):
        continue
    u = sum(l[uv].uv.x for l in f.loops) / len(f.loops)
    v = sum(l[uv].uv.y for l in f.loops) / len(f.loops)
    i = (int((v % 1) * H) * W + int((u % 1) * W)) * 4
    r, g, b = px[i:i + 3]
    if 0.3 * r + 0.6 * g + 0.1 * b < max_l and max(r, g, b) - min(r, g, b) < 0.05:
        picked.append(f.index)
top = sorted(bm.verts, key=lambda v: -v.co.z)[:max(8, len(bm.verts) // 40)]
flame = sum((v.co for v in top), Vector()) / len(top)
bm.free()
print("EMBERS faces=%d flame_top=(%.3f, %.3f, %.3f)" % (len(picked), flame.x, flame.y, flame.z))

embers_mat = mat.copy()
embers_mat.name = "Embers"
if "--red" in argv:
    bsdf = next(n for n in embers_mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    for l in list(bsdf.inputs["Base Color"].links):
        embers_mat.node_tree.links.remove(l)
    bsdf.inputs["Base Color"].default_value = (1, 0, 0, 1)
body.data.materials.append(embers_mat)
slot = len(body.data.materials) - 1
for i in picked:
    body.data.polygons[i].material_index = slot
bpy.ops.object.mode_set(mode="EDIT")
bpy.ops.mesh.select_all(action="DESELECT")
bpy.ops.object.mode_set(mode="OBJECT")
for i in picked:
    body.data.polygons[i].select = True
bpy.ops.object.mode_set(mode="EDIT")
bpy.ops.mesh.separate(type="SELECTED")
bpy.ops.object.mode_set(mode="OBJECT")
embers = next(o for o in bpy.data.objects if o.type == "MESH" and o is not body)
embers.name = "Embers"
embers.data.materials.clear()
embers.data.materials.append(embers_mat)
body.data.materials.pop(index=slot)

empty = bpy.data.objects.new("FlameTop", None)
empty.location = flame
bpy.context.collection.objects.link(empty)

bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_image_format="JPEG", export_jpeg_quality=85)
print("EMBERS ok ->", out)
