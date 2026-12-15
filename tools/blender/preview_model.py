"""Anteprima di un modello 3D: un'unica immagine con 6 viste + numeri (triangoli, dimensioni, texture).

Uso (Blender headless, si chiude da solo):
  blender.exe --background --factory-startup --python tools/blender/preview_model.py -- <modello.glb> <anteprima.png>

Viste (riga 1): fronte, lato, retro, 3/4 dall'alto.
Viste (riga 2): camera di gioco (inclinazione 55°, come playground_camera.gd), wireframe.
I numeri vengono stampati su stdout nella riga che inizia con "STATS".
"""
import math
import os
import sys

import bpy
import numpy as np
from mathutils import Vector

GAME_PITCH_DEG = 55.0  # tenere allineato a playground/common/playground_camera.gd
TILE = 512
WIRE_MAX_TRIS = 60000  # oltre, il wireframe è troppo fitto per leggersi (e lento): si mostra un riquadro vuoto

src, out = sys.argv[sys.argv.index("--") + 1:][:2]

# --- scena pulita + import -------------------------------------------------
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
# modelli con scheletro: l'import crea un'icosfera di 2 m come forma delle ossa, che falserebbe misure e inquadratura
for shape in {pb.custom_shape for a in bpy.context.scene.objects if a.type == "ARMATURE"
              for pb in a.pose.bones if pb.custom_shape}:
    bpy.data.objects.remove(shape)
meshes =[o for o in bpy.context.scene.objects if o.type == "MESH"]

deps = bpy.context.evaluated_depsgraph_get()
tris = 0
for o in meshes:
    m = o.evaluated_get(deps).to_mesh()
    m.calc_loop_triangles()
    tris += len(m.loop_triangles)
    o.evaluated_get(deps).to_mesh_clear()

pts = [o.matrix_world @ Vector(c) for o in meshes for c in o.bound_box]
lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
center, size = (lo + hi) / 2, hi - lo
radius = size.length / 2

texs = sorted({f"{im.size[0]}x{im.size[1]}" for im in bpy.data.images if im.size[0]})
print(f"STATS tris={tris} size_m={size.x:.2f}x{size.y:.2f}x{size.z:.2f} "
      f"textures={len([i for i in bpy.data.images if i.size[0]])} ({', '.join(texs)}) "
      f"file_mb={os.path.getsize(src) / 1048576:.1f}")

# --- luci, mondo, render ---------------------------------------------------
scene = bpy.context.scene
scene.render.engine = "BLENDER_EEVEE"
scene.render.resolution_x = scene.render.resolution_y = TILE
scene.render.film_transparent = False
scene.view_settings.view_transform = "Standard"
world = bpy.data.worlds.new("w")
world.use_nodes = True
world.node_tree.nodes["Background"].inputs[0].default_value = (0.18, 0.18, 0.19, 1)
world.node_tree.nodes["Background"].inputs[1].default_value = 2.0
scene.world = world
for name, energy, rot in (("key", 5.0, (50, 0, 30)), ("fill", 2.0, (60, 0, 200))):
    sun = bpy.data.objects.new(name, bpy.data.lights.new(name, "SUN"))
    sun.data.energy = energy
    sun.rotation_euler = tuple(math.radians(v) for v in rot)
    scene.collection.objects.link(sun)

cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
cam.data.lens = 85
scene.collection.objects.link(cam)
scene.camera = cam
dist = radius / math.tan(cam.data.angle / 2) * 1.1


def shot(azim_deg, elev_deg, path):
    a, e = math.radians(azim_deg), math.radians(elev_deg)
    d = Vector((math.sin(a) * math.cos(e), -math.cos(a) * math.cos(e), math.sin(e)))
    cam.location = center + d * dist
    cam.rotation_euler = (center - cam.location).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)


tmp = os.path.splitext(out)[0] + "_tmp_"
views = [(0, 10), (90, 10), (180, 10), (35, 35), (0, GAME_PITCH_DEG)]  # glTF: fronte = -Y di Blender
paths = []
for i, (az, el) in enumerate(views):
    p = f"{tmp}{i}.png"
    shot(az, el, p)
    paths.append(p)

# wireframe: copia con modificatore Wireframe e materiale emissivo
p = f"{tmp}w.png"
if tris <= WIRE_MAX_TRIS:
    wmat = bpy.data.materials.new("wire")
    wmat.use_nodes = True
    nt = wmat.node_tree
    nt.nodes.clear()
    em = nt.nodes.new("ShaderNodeEmission")
    em.inputs[0].default_value = (0.9, 0.9, 0.9, 1)
    nt.links.new(em.outputs[0], nt.nodes.new("ShaderNodeOutputMaterial").inputs[0])
    for o in meshes:
        o.data.materials.clear()
        o.data.materials.append(wmat)
        mod = o.modifiers.new("w", "WIREFRAME")
        mod.thickness = radius * 0.002
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.05, 0.05, 0.06, 1)
    shot(35, 35, p)
    paths.append(p)
else:
    paths.append(None)

# --- composizione 3x2 ------------------------------------------------------
def load(path):
    if path is None:
        return np.full((TILE, TILE, 4), (0.1, 0.1, 0.1, 1.0), np.float32)
    im = bpy.data.images.load(path)
    a = np.array(im.pixels[:], np.float32).reshape(TILE, TILE, 4)
    bpy.data.images.remove(im)
    os.remove(path)
    return a


t = [load(x) for x in paths]
grid = np.concatenate([np.concatenate(t[3:6], 1), np.concatenate(t[0:3], 1)], 0)  # pixels di Blender partono dal basso
img = bpy.data.images.new("preview", grid.shape[1], grid.shape[0], alpha=True)
img.pixels = grid.ravel()
img.filepath_raw = out
img.file_format = "PNG"
img.save()
print(f"PREVIEW {out}")
