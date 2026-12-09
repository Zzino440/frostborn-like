"""Icona inventario dal modello 3D: set fisso uguale per tutti gli oggetti (art/style-guide.md → icone).

Uso (Blender headless):
  blender.exe --background --factory-startup --python tools/blender/render_icon.py -- <modello.glb> <icona.png> [--check <controllo.png>] [--toward <gradi>]

Set fisso: oggetto con l'asse lungo (Z di Blender = Y di Godot, come esce da finish_model.py) sulla diagonale, testa in alto
a destra, ruotato di 30° sul proprio asse per mostrare il volume; camera ortografica frontale leggermente dall'alto,
inquadratura automatica con margine; luce chiave + riempimento + controluce; sfondo trasparente, senza contorno (scelta utente); 256 px.
Usa la versione alta del modello (art/blender/.../*_hires.glb).
--toward = inclina la testa dell'oggetto verso la camera (default 0). Solo per oggetti che si riconoscono dalla faccia in testa
           (tronchetto: la sezione tonda con gli anelli, 40); attrezzi, armi e il resto restano a 0.
--check = immagine di controllo: l'icona su sfondo scuro e chiaro, a 256 e a 64 px.
"""
import math
import sys

import bpy
import numpy as np
from mathutils import Euler, Vector

SIZE = 256
MARGIN = 1.12        # spazio attorno all'oggetto
DIAGONAL_DEG = 45.0  # inclinazione dell'asse lungo nell'immagine
ROLL_DEG = 30.0      # rotazione dell'oggetto sul proprio asse (3/4)
PITCH_DEG = 15.0     # camera leggermente dall'alto

args = sys.argv[sys.argv.index("--") + 1:]
src, out = args[:2]
check = args[args.index("--check") + 1] if "--check" in args else None
toward = float(args[args.index("--toward") + 1]) if "--toward" in args else 0.0

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]

# Posa fissa: rollio sul proprio asse, poi asse lungo inclinato verso destra
root = bpy.data.objects.new("pose", None)
bpy.context.scene.collection.objects.link(root)
for o in bpy.context.scene.objects:
    if o.parent is None and o is not root:
        o.parent = root
root.rotation_euler = (Euler((math.radians(toward), 0, 0)).to_matrix()
                       @ Euler((0, math.radians(DIAGONAL_DEG), 0)).to_matrix()
                       @ Euler((0, 0, math.radians(ROLL_DEG))).to_matrix()).to_euler()
bpy.context.view_layer.update()

scene = bpy.context.scene
scene.render.engine = "BLENDER_EEVEE"
scene.render.resolution_x = scene.render.resolution_y = SIZE
scene.render.film_transparent = True
scene.render.image_settings.file_format = "PNG"
scene.render.image_settings.color_mode = "RGBA"
scene.view_settings.view_transform = "Standard"
world = bpy.data.worlds.new("w")
world.use_nodes = True
world.node_tree.nodes["Background"].inputs[0].default_value = (0.5, 0.5, 0.52, 1)
world.node_tree.nodes["Background"].inputs[1].default_value = 1.2
scene.world = world
for name, energy, rot in (("key", 6.0, (45, 0, -35)), ("fill", 2.0, (60, 0, 140)), ("rim", 4.0, (-60, 0, 20))):
    sun = bpy.data.objects.new(name, bpy.data.lights.new(name, "SUN"))
    sun.data.energy = energy
    sun.rotation_euler = tuple(math.radians(v) for v in rot)
    scene.collection.objects.link(sun)

# Camera ortografica da -Y (fronte), inclinata di PITCH_DEG, inquadrata sui vertici proiettati
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
cam.data.type = "ORTHO"
scene.collection.objects.link(cam)
scene.camera = cam
p = math.radians(PITCH_DEG)
fwd = Vector((0, math.cos(p), -math.sin(p)))
right = Vector((1, 0, 0))
up = right.cross(fwd)
deps = bpy.context.evaluated_depsgraph_get()
pts = []
for o in meshes:
    ev = o.evaluated_get(deps)
    pts += [ev.matrix_world @ v.co for v in ev.data.vertices]
xs = [v.dot(right) for v in pts]
ys = [v.dot(up) for v in pts]
zs = [v.dot(fwd) for v in pts]
center = right * (min(xs) + max(xs)) / 2 + up * (min(ys) + max(ys)) / 2
cam.location = center + fwd * (min(zs) - 1)
cam.rotation_euler = fwd.to_track_quat("-Z", "Y").to_euler()
cam.data.ortho_scale = max(max(xs) - min(xs), max(ys) - min(ys)) * MARGIN
cam.data.clip_end = max(zs) - min(zs) + 2

scene.render.filepath = out
bpy.ops.render.render(write_still=True)

print(f"ICON {out} {SIZE}px")

# Controllo: icona su sfondo scuro e chiaro, a 256 e 64 px (64 ingrandito senza filtro per vedere i pixel veri)
if check:
    im = bpy.data.images.load(out)
    a = np.array(im.pixels[:], np.float32).reshape(SIZE, SIZE, 4)
    a[..., :3] *= a[..., 3:4]  # premoltiplicato: la media dei bordi non scurisce
    small = a.reshape(64, SIZE // 64, 64, SIZE // 64, 4).mean((1, 3))
    small = small.repeat(SIZE // 64, 0).repeat(SIZE // 64, 1)
    tiles = []
    for bg in ((0.12, 0.12, 0.14), (0.78, 0.76, 0.72)):
        for t in (a, small):
            rgb = t[..., :3] + np.array(bg, np.float32) * (1 - t[..., 3:4])
            tiles.append(np.concatenate([rgb, np.ones((SIZE, SIZE, 1), np.float32)], 2))
    grid = np.concatenate(tiles, 1)
    img = bpy.data.images.new("check", grid.shape[1], grid.shape[0], alpha=True)
    img.pixels = grid.ravel()
    img.filepath_raw = check
    img.file_format = "PNG"
    img.save()
    print(f"CHECK {check}")
