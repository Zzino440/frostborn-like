"""Piante basse a cards (erba alta, felce): poche cards con ritaglio alfa attorno a un punto, aperte verso l'esterno.

Uso (Blender headless):
  blender.exe --background --factory-startup --python tools/blender/make_plant_cards.py -- <out.glb>
      --kind grass|fern --tex <texture.png su fondo bianco> [--height 0.5] [--cards N] [--seed N] [--sat 1.7] [--gain 0.85]
      [--tilt 18,35] [--arch 15,30] [--foot 0.35]   (solo grass: inclinazione dalla verticale e piega, gradi min,max)

grass = ciuffo visto di lato (texture col piede in basso): cards in piedi ma inclinate verso l'esterno a ventaglio,
        piegate ad arco; dalla camera a 55° non si leggono come linee (le cards verticali incrociate sì).
felce = fronda vista dall'alto (texture col gambo in basso): due giri di fronde già fogliate da terra (il gambo nudo della
        texture si taglia: dalla camera spariva e la pianta sembrava sospesa), quelle fuori ricadono fino al suolo, quelle dentro stanno su.
Il fondo bianco diventa trasparente e prende il colore medio (niente aloni). Un solo materiale, con "grass"/"fern"
nel nome: import_vegetation.gd lo riconosce come fronda (fremito) e, sotto 1,5 m, come pianta bassa.
Normali girate verso l'alto (niente facce scure da sotto). Origine al centro della base. Stampa una riga "STATS".
"""
import math
import os
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Vector

args = sys.argv[sys.argv.index("--") + 1:]
out = args[0]


def arg(name, default=None):
    return args[args.index(name) + 1] if name in args else default


KIND = arg("--kind", "grass")
H = float(arg("--height", "0.65" if KIND == "grass" else "0.45"))
N = int(arg("--cards", "5" if KIND == "grass" else "14"))
rng = np.random.default_rng(int(arg("--seed", "1")))
TEX = 512
SAT = float(arg("--sat", "1.7"))
GAIN = float(arg("--gain", "0.85"))
TILT = [float(x) for x in arg("--tilt", "18,35").split(",")]  # texture di un ciuffo intero: quasi dritte (es. 4,9)
ARCH = [float(x) for x in arg("--arch", "15,30").split(",")]
FOOT = float(arg("--foot", "0.35"))  # larghezza al piede (1 = piano largo uguale: la texture non si deforma)
Z = Vector((0, 0, 1))

bpy.ops.wm.read_factory_settings(use_empty=True)


def load_np(path):
    im = bpy.data.images.load(path)
    w, h = im.size
    a = np.array(im.pixels[:], np.float32).reshape(h, w, 4)
    bpy.data.images.remove(im)
    return a


def resize(a, w, h):
    ys = (np.arange(h) + 0.5) * a.shape[0] / h
    xs = (np.arange(w) + 0.5) * a.shape[1] / w
    return a[ys.astype(int).clip(0, a.shape[0] - 1)][:, xs.astype(int).clip(0, a.shape[1] - 1)]


def cutout(path):
    """Ritaglia dal fondo bianco, stretto sul contenuto. -> (rgba TEXxTEX, larghezza/altezza)"""
    a = load_np(path)
    alpha = np.clip((0.86 - a[..., :3].max(2)) / 0.12, 0, 1)
    ys, xs = np.nonzero(alpha > 0.5)
    y0, y1, x0, x1 = ys.min(), ys.max() + 1, xs.min(), xs.max() + 1
    a, alpha = a[y0:y1, x0:x1], alpha[y0:y1, x0:x1]
    mean = (a[..., :3] * alpha[..., None]).sum((0, 1)) / alpha.sum()
    rgb = a[..., :3] * alpha[..., None] + mean * (1 - alpha[..., None])
    lum = rgb.mean(2, keepdims=True)  # più saturo e più scuro: con la luce A (AgX) l'oliva della texture esce grigiastro
    rgb = (lum + (rgb - lum) * SAT) * GAIN
    return resize(np.dstack([np.clip(rgb, 0, 1), alpha]), TEX, TEX), (x1 - x0) / (y1 - y0)


tex, aspect = cutout(arg("--tex"))
img = bpy.data.images.new(f"plant_{KIND}", TEX, TEX, alpha=True)
img.pixels = tex.astype(np.float32).ravel()
img.filepath_raw = os.path.splitext(out)[0] + ".png"
img.file_format = "PNG"
img.save()
img.pack()

bm = bmesh.new()
uvl = bm.loops.layers.uv.new()
normals = {}


def card(yaw, tilt0, arch, L, W, seg=3, lift=0.0, cut=0.0):
    """Card che parte dal centro con inclinazione tilt0 dalla verticale e si piega di 'arch' (rad) verso l'esterno.
    `cut` = quanta texture saltare in basso (gambo nudo)."""
    out_d = Vector((math.cos(yaw), math.sin(yaw), 0))
    side = Vector((-math.sin(yaw), math.cos(yaw), 0))
    pts, p = [], Vector((0, 0, lift))
    for i in range(seg + 1):
        pts.append(p.copy())
        a = tilt0 + arch * (i + 0.5) / seg
        p = p + (out_d * math.sin(a) + Z * math.cos(a)) * (L / seg)
    rows = []
    for i, c in enumerate(pts):
        w = W * (FOOT + (1 - FOOT) * min(1.0, i / max(1, seg - 1)))  # stretta al piede: il ciuffo nasce da un punto
        row = []
        for sgn in (-1, 1):
            v = bm.verts.new(c + side * (sgn * w / 2))
            normals[v] = (Z + out_d * 0.35).normalized()
            row.append(v)
        rows.append(row)
    for i in range(seg):
        v0, v1 = cut + (1 - cut) * i / seg, cut + (1 - cut) * (i + 1) / seg
        f = bm.faces.new([rows[i][0], rows[i][1], rows[i + 1][1], rows[i + 1][0]])
        for loop, uv in zip(f.loops, [(0.002, v0), (0.998, v0), (0.998, v1), (0.002, v1)]):
            loop[uvl].uv = uv
        f.smooth = True


ph = rng.uniform(0, 2 * math.pi)
OUTER = round(N * 0.64)
for k in range(N):
    yaw = ph + 2 * math.pi * k / N + rng.normal(0, 0.25)
    if KIND == "fern":  # ogni giro è distribuito per conto suo
        yaw = ph + 2 * math.pi * (k / OUTER if k < OUTER else (k + 0.4) / (N - OUTER)) + rng.normal(0, 0.15)
    if KIND == "grass":  # in piedi, aperte a ventaglio, la cima ricade un po'
        L = H * rng.uniform(0.85, 1.1)
        card(yaw, math.radians(rng.uniform(*TILT)), math.radians(rng.uniform(*ARCH)), L, L * aspect * 0.8)
    elif k < OUTER:  # giro di fuori: si aprono e ricadono, la punta sfiora terra
        L = H * 1.25 * rng.uniform(0.8, 1.1)
        card(yaw, math.radians(rng.uniform(32, 44)), math.radians(rng.uniform(84, 100)), L, L * aspect * 0.85, seg=4, cut=0.2)
    else:  # giro di dentro: più dritte, fanno l'altezza
        L = H * 1.25 * rng.uniform(0.85, 1.05)
        card(yaw, math.radians(rng.uniform(8, 20)), math.radians(rng.uniform(40, 58)), L, L * aspect * 0.85, seg=4, cut=0.2)

mesh = bpy.data.meshes.new(f"plant_{KIND}")
bm.verts.index_update()
custom = {v.index: tuple(n) for v, n in normals.items()}
bm.to_mesh(mesh)
bm.free()

m = bpy.data.materials.new(f"plant_{KIND}" if KIND == "grass" else "plant_fern_frond")
m.use_nodes = True
nt = m.node_tree
bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
tn = nt.nodes.new("ShaderNodeTexImage")
tn.image = img
nt.links.new(tn.outputs["Color"], bsdf.inputs["Base Color"])
bsdf.inputs["Roughness"].default_value = 0.9
rnd = nt.nodes.new("ShaderNodeMath")  # glTF alphaMode MASK
rnd.operation = "ROUND"
nt.links.new(tn.outputs["Alpha"], rnd.inputs[0])
nt.links.new(rnd.outputs[0], bsdf.inputs["Alpha"])
m.use_backface_culling = False
mesh.materials.append(m)
mesh.update()
mesh.normals_split_custom_set_from_vertices([custom.get(v.index, tuple(v.normal)) for v in mesh.vertices])
obj = bpy.data.objects.new(f"plant_{KIND}", mesh)
bpy.context.scene.collection.objects.link(obj)

mesh.calc_loop_triangles()
tris = len(mesh.loop_triangles)
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_yup=True)
co = np.array([v.co for v in mesh.vertices])
size = co.max(0) - co.min(0)
print(f"STATS kind={KIND} tris={tris} size_m={size[0]:.2f}x{size[1]:.2f}x{co[:, 2].max():.2f} "
      f"file_mb={os.path.getsize(out) / 1048576:.2f}")
