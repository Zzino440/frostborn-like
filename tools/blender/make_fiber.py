"""Ciuffo di fibre da raccogliere: tre fasci in un cespo solo, foglie larghe a nastro vere (niente ritaglio alfa), rigate per il
lungo, con fili di fibra chiari che si staccano dai bordi e ricadono. Niente spighe: sembrava grano. Un materiale,
una texture dipinta qui; l'alfa del colore dei vertici dice quanta neve prende il punto (wind_sway.gdshader). Misure in metri, già finali.
Ogni filo ha due facce staccate di 3 mm: lo shader opaco ribalta le normali viste da dietro, e i fili verso la camera uscivano neri.

blender --background --factory-startup --python tools/blender/make_fiber.py -- <uscita.glb> [--seed 4]
"""
import math
import random
import sys

import bpy
import numpy as np
from mathutils import Vector

args = sys.argv[sys.argv.index("--") + 1:]
OUT = args[0]
SEED = int(args[args.index("--seed") + 1]) if "--seed" in args else 4
TEX = 512
rnd, rng = random.Random(SEED), np.random.default_rng(SEED)
UP = Vector((0, 0, 1))
# fasci: x, y, altezza, raggio al piede, foglie
TUFTS = [(-0.04, 0.07, 1.0, 0.085, 21), (0.21, -0.1, 0.76, 0.065, 14), (-0.23, -0.13, 0.64, 0.06, 12)]
# colonne dell'atlante (8 larghe 64 px; v 0 = piede): 0-1 verde salvia, 2 verde chiaro, 3-4 foglia secca, 5 scuro, 6-7 fibra
FOOT = ["2c3a2a", "34442e", "46552f", "6e5a34", "5e4c2e", "222e24", "9c8250", "b09868"]
MID = ["5c8064", "6c8e6a", "88a266", "b4935a", "9a7c4c", "42604e", "d8bc84", "ead4a0"]
TIP = ["8cac7c", "a0ba84", "bcc88c", "d8b87c", "bc9862", "648468", "f0dcac", "fff0cc"]

rgb = lambda s: np.array([int(s[i:i + 2], 16) for i in (0, 2, 4)], float) / 255


def paint():
    img = np.zeros((TEX, TEX, 4), np.float32)
    img[..., 3] = 1
    v = ((np.arange(TEX) + 0.5) / TEX)[:, None]
    u = (np.arange(64) + 0.5) / 64
    for k in range(8):
        a, b, c = rgb(FOOT[k]), rgb(MID[k]), rgb(TIP[k])
        t = np.clip(v / 0.4, 0, 1)[..., None], np.clip((v - 0.5) / 0.45, 0, 1)[..., None]
        col = (a * (1 - t[0]) + b * t[0]) * (1 - t[1]) + c * t[1]
        col = np.repeat(col, 64, 1)
        streak = np.interp(u, np.linspace(0, 1, 23), rng.uniform(-1, 1, 23))[None, :, None]
        if k < 6:                                                                           # righe di fibra chiare e orlo sfibrato
            pale = np.clip(streak * 1.5 - 0.35, 0, 1) * 0.5 + 0.6 * np.exp(-((0.5 - np.abs(u - 0.5)) / 0.05) ** 2)[None, :, None]
            col = col * (1 + 0.16 * streak - 0.2 * np.exp(-((u - 0.5) / 0.05) ** 2)[None, :, None])
            col += (c * 1.05 - col) * np.clip(pale, 0, 1) * np.clip(v * 2.5, 0.1, 1)[..., None]
        else:
            col = col * (1 + 0.12 * streak)
        img[:, k * 64:(k + 1) * 64, :3] = np.clip(col, 0, 1)
    return img


V, N, UVS, SNOW, F = [], [], [], [], []


def add(points, normals, uvs, snow, faces):
    b = len(V)
    V.extend(points)
    N.extend(n.normalized() for n in normals)
    UVS.extend(uvs)
    SNOW.extend([snow] * len(points))
    F.extend([tuple(b + i for i in f) for f in faces])


def column(k, x, v):
    return ((k * 64 + 3 + 58 * x) / TEX, 0.005 + 0.99 * v)


def arc(foot, out, long, lean, curl, t):
    """filo che esce inclinato di `lean` e si piega sempre più in fuori di `curl` (radianti)"""
    p, steps = Vector(foot), 16
    for i in range(steps):
        a = lean + curl * ((i + 0.5) / steps * t) ** 1.6
        p += (out * math.sin(a) + UP * math.cos(a)) * long * t / steps
    return p, lean + curl * t ** 1.6


def blade(foot, out, long, wide, lean, curl, col, twist, rows):
    side0 = out.cross(UP)
    for back in (0, 1):
        p, n, uv = [], [], []
        for t, w in rows:
            c, a = arc(foot, out, long, lean, curl, t)
            face = UP * math.sin(a) - out * math.cos(a)                                      # faccia di sopra, verso il centro
            side = side0 * math.cos(twist) + face * math.sin(twist)
            f = (face * math.cos(twist) - side0 * math.sin(twist)) * (-1 if back else 1)
            for s in ((-1, 1) if w else (0,)):
                p.append(c + side * s * wide * w / 2 + f * 0.0015)
                n.append(f * 0.55 + UP * 0.75 + out * 0.3 + side * s * 0.2)
                uv.append(column(col, 0.5 + s / 2, t))
        faces, m = [], len(p) - 1
        for i in range(0, m - 2, 2):
            faces += [(i, i + 1, i + 3), (i, i + 3, i + 2)]
        faces.append((m - 2, m - 1, m))
        a, b, c = (p[i] for i in faces[0])
        if (b - a).cross(c - a).dot(n[0] - UP * 0.75 - out * 0.3) < 0:
            faces = [f[::-1] for f in faces]
        add(p, n, uv, 0.05 if col > 5 else 0.22, faces)


LEAF = [(0, 0.5), (0.3, 1), (0.6, 0.92), (0.82, 0.6), (1, 0)]
THREAD = [(0, 0.7), (0.3, 1), (0.52, 1), (0.7, 0.9), (0.86, 0.65), (1, 0)]

for x, y, high, r, count in TUFTS:
    away = Vector((x, y, 0))
    for i in range(count):
        q = math.sqrt((i + 0.5) / count)                                                   # 0 al centro, 1 all'orlo
        a = i * 2.39996 + rnd.uniform(-0.25, 0.25)
        d = Vector((math.cos(a), math.sin(a), 0))
        out = (d + away * 0.9).normalized()
        dry = q > 0.75 and i % 4 == 0
        foot, long = away + d * r * q - UP * 0.02, high * rnd.uniform(0.88, 1.08) * (1.02 - 0.2 * q)
        wide, twist = rnd.uniform(0.058, 0.074), rnd.uniform(-0.45, 0.45)
        lean, curl = 0.06 + 0.4 * q + rnd.uniform(-0.05, 0.05), rnd.uniform(0.35, 0.65) + (1.1 if dry else 0.6 * q * rnd.random())
        blade(foot, out, long, wide, lean, curl, rnd.choice([3, 4]) if dry else rnd.choice([0, 1, 0, 1, 2, 5]), twist, LEAF)
        if i % 5 < 3:                                                                      # fili che si staccano dai bordi
            for side in ((-1, 1) if i % 5 else (1,)):
                t = rnd.uniform(0.42, 0.66)
                c, angle = arc(foot, out, long, lean, curl, t)
                e = out.cross(UP) * side
                blade(c + e * wide * 0.4, (out + e * rnd.uniform(0.4, 1.0)).normalized(), long * rnd.uniform(0.42, 0.6), 0.016,
                      angle, rnd.uniform(1.5, 2.1), rnd.choice([6, 7]), rnd.uniform(-0.4, 0.4), THREAD)

bpy.ops.wm.read_factory_settings(use_empty=True)
mesh = bpy.data.meshes.new("fiber_tuft")
mesh.from_pydata(V, [], F)
uv = mesh.uv_layers.new(name="UVMap")
for loop in mesh.loops:
    uv.data[loop.index].uv = UVS[loop.vertex_index]
mesh.shade_smooth()
mesh.normals_split_custom_set_from_vertices(N)
tint = mesh.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
for i, s in enumerate(SNOW):
    tint.data[i].color = (1, 1, 1, s)
mesh.color_attributes.active_color = tint
mesh.color_attributes.render_color_index = 0
bpy.context.scene.collection.objects.link(bpy.data.objects.new("FiberTuft", mesh))
image = bpy.data.images.new("plant_fiber_tuft_color", TEX, TEX)
image.pixels.foreach_set(paint().ravel())
image.file_format = "PNG"
image.pack()
mat = bpy.data.materials.new("plant_grass")
mat.use_nodes = True
mat.use_backface_culling = False
nt = mat.node_tree
bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
bsdf.inputs["Roughness"].default_value = 0.85
tex = nt.nodes.new("ShaderNodeTexImage")
tex.image = image
nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
mesh.materials.append(mat)
bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", export_vertex_color="ACTIVE", export_all_vertex_colors=False)
size = np.ptp(np.array(V), axis=0).round(2)
print("FIBER", len(F), "tris", size)
