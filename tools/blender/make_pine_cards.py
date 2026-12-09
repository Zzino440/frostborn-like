"""Pino con fogliame a "cards": rami piatti cadenti con texture di ramo ritagliata (alpha), tronco con corteccia tileabile.

Uso (Blender headless):
  blender.exe --background --factory-startup --python tools/blender/make_pine_cards.py -- <out.glb>
      --branch <ramo.png su fondo bianco> --bark <corteccia_tileabile.png> [--preset base|sparse] [--seed N]

Il ramo (generato con Klein su fondo bianco, base del ramo in basso) viene ritagliato: alpha dal fondo bianco,
colore del fondo sostituito con il verde medio (niente aloni bianchi con le mipmap), ritaglio al riquadro del ramo.
Materiali: corteccia (opaca, ripetuta) + aghi (alpha clip, due facce). Normali dei rami girate verso l'esterno della
chioma: la luce la legge come un volume. Origine al centro della base. Le LOD le genera l'import di Godot.
Stampa una riga "STATS".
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


branch_src, bark_src = arg("--branch"), arg("--bark")
preset = arg("--preset", "base")
rng = np.random.default_rng(int(arg("--seed", "1")))

PRESETS = {
    # H, raggio base tronco, quota del primo palco, rami per palco, lunghezza ramo più basso, palchi, rami secchi
    "base": dict(H=8.0, r0=0.36, z0=2.3, per=(6, 8), L0=2.3, whorls=11, dead=3, skip=0.0),
    "sparse": dict(H=9.0, r0=0.34, z0=4.2, per=(4, 6), L0=1.9, whorls=9, dead=5, skip=0.25),
}
P = PRESETS[preset]
H, R0 = P["H"], P["r0"]
TEX = 512

bpy.ops.wm.read_factory_settings(use_empty=True)


# --- texture -------------------------------------------------------------------
def load_np(path):
    im = bpy.data.images.load(path)
    w, h = im.size
    a = np.array(im.pixels[:], np.float32).reshape(h, w, 4)
    bpy.data.images.remove(im)
    return a


def to_image(name, a, path):
    h, w = a.shape[:2]
    im = bpy.data.images.new(name, w, h, alpha=True)
    im.pixels = a.astype(np.float32).ravel()
    im.filepath_raw = path
    im.file_format = "PNG"
    im.save()
    im.pack()
    return im


def resize(a, w, h):
    ys = (np.arange(h) + 0.5) * a.shape[0] / h
    xs = (np.arange(w) + 0.5) * a.shape[1] / w
    return a[ys.astype(int).clip(0, a.shape[0] - 1)][:, xs.astype(int).clip(0, a.shape[1] - 1)]


base_noext = os.path.splitext(out)[0]
br = load_np(branch_src)
lum = br[..., :3].max(2)
alpha = np.clip((0.86 - lum) / 0.12, 0, 1)  # fondo bianco -> trasparente
ys, xs = np.nonzero(alpha > 0.5)
y0, y1, x0, x1 = ys.min(), ys.max() + 1, xs.min(), xs.max() + 1
br = br[y0:y1, x0:x1]
alpha = alpha[y0:y1, x0:x1]
mean = (br[..., :3] * alpha[..., None]).sum((0, 1)) / alpha.sum()
br[..., :3] = br[..., :3] * alpha[..., None] + mean * (1 - alpha[..., None])
br[..., 3] = alpha
aspect = (x1 - x0) / (y1 - y0)  # larghezza / lunghezza del ramo
# schiarisce e scalda un po' gli aghi: dal fondo bianco escono troppo scuri e grigi sulla chioma
br[..., :3] = np.clip(br[..., :3] * np.array([1.45, 1.75, 1.5]), 0, 1)
br = resize(br, TEX, TEX)
branch_img = to_image("pine_branch", br, base_noext + "_branch.png")

bk = resize(load_np(bark_src), TEX, TEX)
bk[..., 3] = 1
bark_img = to_image("pine_bark", bk, base_noext + "_bark.png")


def material(name, img, cutout):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    tn = nt.nodes.new("ShaderNodeTexImage")
    tn.image = img
    nt.links.new(tn.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.9
    if cutout:  # glTF alphaMode MASK: alpha -> Math Round -> Alpha
        rnd = nt.nodes.new("ShaderNodeMath")
        rnd.operation = "ROUND"
        nt.links.new(tn.outputs["Alpha"], rnd.inputs[0])
        nt.links.new(rnd.outputs[0], bsdf.inputs["Alpha"])
        m.use_backface_culling = False
    return m


# --- geometria -------------------------------------------------------------------
bm = bmesh.new()
uvl = bm.loops.layers.uv.new()
normals = {}  # vertice -> normale personalizzata


def face(vs, uvs, mat):
    f = bm.faces.new(vs)
    for loop, uv in zip(f.loops, uvs):
        loop[uvl].uv = uv
    f.smooth = True
    f.material_index = mat
    return f


lean = Vector((rng.normal(0, 0.12), rng.normal(0, 0.12), 0))


def center(z):  # asse del tronco leggermente curvo
    return lean * (z / H) ** 2 + Vector((0, 0, z))


def trunk_r(z):
    return R0 * (1 - 0.8 * z / H)


# tronco a 10 lati con piede allargato in 5 radici
M, roots_ph = 10, rng.uniform(0, 2 * math.pi)
zs = [-0.3, 0.0, 0.25, 0.6] + list(np.arange(1.2, H - 1.6, 0.9)) + [H - 1.4]
rings = []
for z in zs:
    ring = []
    for j in range(M):
        a = 2 * math.pi * j / M
        flare = 1 + 0.9 * math.exp(-max(z, 0) / 0.35) * max(0.0, math.cos(2.5 * a + roots_ph)) ** 2
        r = trunk_r(z) * flare * (1 + rng.normal(0, 0.04))
        ring.append(bm.verts.new(center(z) + Vector((r * math.cos(a), r * math.sin(a), 0))))
    rings.append(ring)
for k in range(len(rings) - 1):
    for j in range(M):
        j2 = (j + 1) % M
        u1, u2 = 2 * j / M, 2 * (j + 1) / M
        v1, v2 = zs[k] / 1.6, zs[k + 1] / 1.6
        face([rings[k][j], rings[k][j2], rings[k + 1][j2], rings[k + 1][j]], [(u1, v1), (u2, v1), (u2, v2), (u1, v2)], 0)
apex = bm.verts.new(center(H - 1.0))
for j in range(M):
    face([rings[-1][j], rings[-1][(j + 1) % M], apex], [(2 * j / M, 5), (2 * (j + 1) / M, 5), (2 * (j + .5) / M, 5.3)], 0)


def limb(p0, p1, r0, sides=4):  # ramo secco: tubo che finisce a punta
    d = (p1 - p0).normalized()
    e1 = d.cross(Vector((0, 0, 1))).normalized()
    e2 = e1.cross(d)
    ring = [bm.verts.new(p0 + r0 * (math.cos(2 * math.pi * j / sides) * e2 + math.sin(2 * math.pi * j / sides) * e1))
            for j in range(sides)]
    tip = bm.verts.new(p1)
    for j in range(sides):
        face([ring[j], ring[(j + 1) % sides], tip], [(j / sides, 0), ((j + 1) / sides, 0), ((j + .5) / sides, 0.6)], 0)


z_first = P["z0"]
for _ in range(P["dead"]):
    z = rng.uniform(1.0, z_first + 0.3)
    a = rng.uniform(0, 2 * math.pi)
    d = Vector((math.cos(a), math.sin(a), rng.uniform(0.0, 0.4))).normalized()
    p0 = center(z) + d * trunk_r(z) * 0.5
    ln = rng.uniform(0.4, 1.0)
    p1 = p0 + d * ln
    limb(p0, p1, 0.05)
    if ln > 0.7:  # forcella
        mid = p0.lerp(p1, 0.5)
        d2 = (d + Vector((-d.y, d.x, 0.5)) * rng.choice([-1, 1]) * 0.6).normalized()
        limb(mid, mid + d2 * 0.35, 0.025, sides=3)


# rami a cards: striscia di 4 segmenti, all'inizio quasi orizzontale poi cadente
def card(base, yaw, pitch, droop, L, roll, crown_c):
    d = Vector((math.cos(yaw), math.sin(yaw), 0))
    side = Vector((-math.sin(yaw), math.cos(yaw), 0))
    side = (side * math.cos(roll) + Vector((0, 0, 1)) * math.sin(roll)).normalized()
    W = L * aspect * 1.0
    seg = 4
    left, right = [], []
    for i in range(seg + 1):
        s = i / seg
        p = base + d * (L * s) + Vector((0, 0, L * (math.tan(pitch) * s - droop * s * s)))
        w = W * (0.55 + 0.45 * min(1.0, s * 3))  # stretto alla base
        for lst, sgn in ((left, -1), (right, 1)):
            v = bm.verts.new(p + side * (sgn * w / 2))
            n = v.co - crown_c
            n.z *= 0.6
            normals[v] = (n.normalized() + Vector((0, 0, 0.6))).normalized()
            lst.append(v)
    for i in range(seg):
        v0, v1 = i / seg, (i + 1) / seg
        face([left[i], right[i], right[i + 1], left[i + 1]], [(0, v0), (1, v0), (1, v1), (0, v1)], 1)


whorls = P["whorls"]
for wi in range(whorls):
    t = wi / (whorls - 1)
    z = z_first + (H - 0.95 - z_first) * t ** 0.9
    L = P["L0"] * (1 - t) ** 0.85 + 0.35
    n = int(rng.integers(P["per"][0], P["per"][1] + 1))
    ph = rng.uniform(0, 2 * math.pi)
    crown_c = center(z - 0.3)
    for k in range(n):
        if rng.random() < P["skip"]:
            continue
        yaw = ph + 2 * math.pi * k / n + rng.normal(0, 0.2)
        Lk = L * rng.uniform(0.85, 1.1)
        base = center(z) + Vector((math.cos(yaw), math.sin(yaw), 0)) * trunk_r(z) * 0.3
        card(base, yaw, math.radians(rng.uniform(5, 18)), rng.uniform(0.35, 0.55), Lk, math.radians(rng.normal(0, 12)),
             crown_c)
        if Lk > 0.9:  # secondo ramo più corto sotto, per dare spessore al palco
            card(base - Vector((0, 0, 0.18)), yaw + rng.choice([-1, 1]) * 0.35, math.radians(0), 0.5, Lk * 0.7,
                 math.radians(rng.normal(0, 20)), crown_c)
# cima: palco piccolo e cadente sopra la fine del tronco (la punta a croce di cards in piedi è stata scartata)
for k in range(5):
    yaw = 2 * math.pi * k / 5 + rng.uniform(0, 0.4)
    card(center(H - 1.0), yaw, math.radians(22), 0.5, 0.65, math.radians(rng.normal(0, 15)), center(H - 2))


# --- oggetto, normali, materiali, export ---------------------------------------------
mesh = bpy.data.meshes.new("tree_pine")
vidx = {v: i for i, v in enumerate(bm.verts)}
bm.verts.index_update()
custom = [(0, 0, 0)] * len(bm.verts)
for v, n in normals.items():
    custom[v.index] = tuple(n)
needle_verts = {v.index for v in normals}
bm.to_mesh(mesh)
bm.free()
mesh.materials.append(material("tree_pine_bark", bark_img, False))
mesh.materials.append(material("tree_pine_needles", branch_img, True))
# normali: quelle dei rami girate verso fuori, quelle del tronco dal calcolo normale
mesh.update()
vn = [tuple(mesh.vertices[i].normal) if i not in needle_verts else custom[i] for i in range(len(mesh.vertices))]
mesh.normals_split_custom_set_from_vertices(vn)
obj = bpy.data.objects.new("tree_pine", mesh)
bpy.context.scene.collection.objects.link(obj)

mesh.calc_loop_triangles()
tris = len(mesh.loop_triangles)
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_yup=True)
co = np.array([v.co for v in mesh.vertices])
size = co.max(0) - co.min(0)
print(f"STATS preset={preset} tris={tris} size_m={size[0]:.2f}x{size[1]:.2f}x{co[:, 2].max():.2f} "
      f"textures=2x{TEX} branch_aspect={aspect:.2f} file_mb={os.path.getsize(out) / 1048576:.2f}")
