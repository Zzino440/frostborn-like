"""Un pezzo dei tumuli nato da un modello generato (torcia, statua): misure, posto, colori dei vertici e ombra d'angolo come quelli
del kit (convenzioni in make_barrow_kit.py; docs/dungeon.md → «Il kit»), e per chi ha la texture i due file che legge lo shader.
Uso: blender --background --factory-startup --python tools/blender/barrow_meshy_piece.py -- <torch|statue> <sorgente.glb> <uscita.glb> [<colore+altezza.png> <normali.png>]
Il modello generato guarda +Z di Godot (-Y qui). Torcia: origine a terra sul filo del muro. Statua: origine a terra, al centro del piede.
"""
import math
import os
import sys

import bpy
import numpy as np
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sys.dont_write_bytecode = True
from barrow_kit.core import STATS, Piece

SIDE = 512                 # lato delle texture della torcia
TORCH = (1.3, 1.15)        # altezza della torcia, altezza da terra del fondo della piastra (m)
STATUE = 2.75              # altezza della statua (m)

kind, source, out, *maps = sys.argv[sys.argv.index("--") + 1:]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=source)
model = next(o for o in bpy.context.scene.objects if o.type == "MESH")
mesh = model.data
mesh.transform(model.matrix_world)
low = Vector([min(v.co[i] for v in mesh.vertices) for i in range(3)])
high = Vector([max(v.co[i] for v in mesh.vertices) for i in range(3)])
size = high - low
if kind == "torch":
    s = TORCH[0] / size.z
    mesh.transform(Matrix.Translation((0, 0.012, TORCH[1])) @ Matrix.Scale(s, 4) @ Matrix.Translation((-(low.x + high.x) / 2, -high.y, -low.z)))
else:
    s = STATUE / size.z
    mesh.transform(Matrix.Scale(s, 4) @ Matrix.Translation((-(low.x + high.x) / 2, -(low.y + high.y) / 2, -low.z)))

if kind == "torch":
    top = TORCH[1] + TORCH[0]
    axis = -(size.y - size.x / 2) * s          # la gabbia è tonda: il suo centro sta mezza larghezza dietro il bordo davanti
    piece = Piece("torch", 0.0, atlas=True, ground=False, wall=True)

    def value(p, n):
        ember = 0.0
        far = math.hypot(p.x, p.y - axis)
        if far < 0.22:                         # la legna: nera e rossa in cima, spenta dentro la gabbia
            ember = min(max((p.z - (top - 0.4)) / 0.3, 0.0), 1.0) ** 1.3
        return 1.0, 0.6, ember
else:
    piece = Piece("statue", 1.0)

    def value(p, n):
        return 1.0, 0.35 if p.z < 0.22 else 0.72, 0.0

uv = mesh.uv_layers.active.data if kind == "torch" else None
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
    new.normal_update()
    for loop, k in zip(new.loops, face.loop_indices):
        r, g, b = value(loop.vert.co, new.normal)
        loop[piece.color] = (r, g, b, piece.cut)
        if uv:
            loop[piece.uv].uv = uv[k].uv
bpy.data.objects.remove(model)
piece.done(sharp=0.7, shade=1.1 if kind == "torch" else 1.45, reach=0.22 if kind == "torch" else 0.5, rays=40)
print("STATS", STATS)
if kind == "torch":
    print("STATS fuoco a", round(-axis, 3), "m dal muro, cima", round(top, 3))


def pixels(node):
    image = node.image
    image.scale(SIDE, SIDE)
    return np.array(image.pixels[:]).reshape(SIDE, SIDE, 4)


def save(array, path):
    image = bpy.data.images.new("out", SIDE, SIDE, alpha=True)
    image.alpha_mode = "CHANNEL_PACKED"
    image.pixels = array.astype(np.float32).ravel()
    image.filepath_raw = path
    image.file_format = "PNG"
    image.save()


if maps:
    nodes = bpy.data.materials[0].node_tree.nodes
    shader = next(n for n in nodes if n.type == "BSDF_PRINCIPLED")
    color = pixels(shader.inputs["Base Color"].links[0].from_node)
    bump = pixels(next(n for n in nodes if n.type == "NORMAL_MAP").inputs["Color"].links[0].from_node)
    # il generato non dà l'altezza: si legge dal chiaroscuro, senza le macchie grandi
    grey = color[..., :3].mean(axis=2)
    soft = grey.copy()
    for _ in range(24):
        soft = (soft + np.roll(soft, 1, 0) + np.roll(soft, -1, 0) + np.roll(soft, 1, 1) + np.roll(soft, -1, 1)) / 5
    color[..., 3] = np.clip(0.5 + (grey - soft) * 3.0, 0.0, 1.0)
    save(color, maps[0])
    bump[..., :2] = np.clip(0.5 + (bump[..., :2] - 0.5) * 3.0, 0.0, 1.0)      # da lontano il rilievo del generato non si vede
    bump[..., 3] = 1.0
    save(bump, maps[1])
    print("STATS colore medio", color[..., :3].mean(axis=(0, 1)).round(3))
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_apply=True, export_materials="NONE", export_yup=True,
                          export_vertex_color="ACTIVE", export_all_vertex_colors=True, export_animations=False)
