"""Quercia del Bosco cupo (legno duro): tronco grosso e corto, rami robusti, chioma tonda di ciuffi di foglie ruggine.

Uso (Blender headless):
  blender --background --factory-startup --python tools/blender/make_oak.py -- <out.glb>
      --leaves <ciuffo.png con alpha, da tools/paint_leaves.py> --bark <corteccia_tileabile.png> [--seed N] [--stump | --bare]

Si deve distinguere dai pini a colpo d'occhio, dall'alto: sagoma tonda e larga invece che a punta, colore caldo, tronco
largo il doppio. `--stump`: solo il ceppo, col taglio chiaro; `--bare`: spoglia (Foresta morta), rami che si dividono e poche
foglie rimaste. Stesse regole di make_pine_boughs.py: cards per le fronde
(alpha a ritaglio), normali verso l'esterno della chioma, origine al centro della base, LOD dall'import di Godot.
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


rng = np.random.default_rng(int(arg("--seed", "3")))
STUMP = "--stump" in args
BARE = "--bare" in args
R0 = 0.42            # raggio del tronco a 0,8 m
H_TRUNK = 2.1        # dove si apre nei rami
CROWN = Vector((0, 0, 3.7))
CROWN_R = Vector((2.35, 2.35, 1.55))
Z = Vector((0, 0, 1))

bpy.ops.wm.read_factory_settings(use_empty=True)


def image(name, a, path):
    h, w = a.shape[:2]
    im = bpy.data.images.new(name, w, h, alpha=True)
    im.pixels = a.astype(np.float32).ravel()
    im.filepath_raw = path
    im.file_format = "PNG"
    im.save()
    im.pack()
    return im


def load(path):
    im = bpy.data.images.load(path)
    w, h = im.size
    return np.array(im.pixels[:], np.float32).reshape(h, w, 4)


stem = os.path.splitext(out)[0]
bark = load(arg("--bark"))
grey = bark[..., :3].mean(2, keepdims=True)
dark = np.clip((0.5 * bark[..., :3] + 0.5 * grey) * np.array([0.74, 0.66, 0.6]), 0, 1)
bark_img = image("oak_bark", np.dstack([dark, np.ones(bark.shape[:2])]), stem + "_bark.png")
if STUMP:
    n = 256
    yy, xx = np.mgrid[0:n, 0:n] / n - 0.5
    rad = np.hypot(xx, yy) * (1 + 0.05 * np.sin(3 * np.arctan2(yy, xx)))
    rings = 0.86 + 0.14 * np.sin(rad * 150 + 2 * np.sin(np.arctan2(yy, xx) * 2))
    crack = 1 - 0.45 * np.exp(-np.abs(np.sin(np.arctan2(yy, xx) * 2.5 + 0.6)) * 26) * (rad > 0.05)
    wood = np.dstack([0.74 * rings * crack, 0.54 * rings * crack, 0.34 * rings * crack])
    wood[rad > 0.46] = (0.2, 0.15, 0.12)
    cut_img = image("oak_cut", np.dstack([np.clip(wood, 0, 1), np.ones((n, n))]), stem + "_cut.png")
else:
    leaf_img = image("oak_foliage", load(arg("--leaves")), stem + "_foliage.png")


def material(name, img, clip):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    tn = nt.nodes.new("ShaderNodeTexImage")
    tn.image = img
    nt.links.new(tn.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.9
    if clip:  # glTF alphaMode MASK: alpha -> Math Round -> Alpha
        rnd = nt.nodes.new("ShaderNodeMath")
        rnd.operation = "ROUND"
        nt.links.new(tn.outputs["Alpha"], rnd.inputs[0])
        nt.links.new(rnd.outputs[0], bsdf.inputs["Alpha"])
        m.use_backface_culling = False
    return m


bm = bmesh.new()
uvl = bm.loops.layers.uv.new()
normals = {}


def face(vs, uvs, mat):
    f = bm.faces.new(vs)
    for loop, uv in zip(f.loops, uvs):
        loop[uvl].uv = uv
    f.smooth = True
    f.material_index = mat


# tronco a 10 lati, piede allargato in radici
M = 10
ph = rng.uniform(0, 2 * math.pi)
heights = [-0.3, 0.0, 0.18, 0.42] if STUMP else [-0.3, 0.0, 0.2, 0.5, 1.0, 1.6, H_TRUNK]
rings_v = []
for z in heights:
    ring = []
    for j in range(M):
        a = 2 * math.pi * j / M
        flare = 1 + 0.85 * math.exp(-max(z, 0) / 0.26) * max(0.0, math.cos(2.5 * a + ph)) ** 2
        r = R0 * (1.08 - 0.14 * max(z, 0)) * flare * (1 + rng.normal(0, 0.04))
        top = rng.uniform(-0.03, 0.05) if STUMP and z == heights[-1] else 0.0
        ring.append(bm.verts.new(Vector((r * math.cos(a), r * math.sin(a), z + top)) + Vector((0.05 * z, -0.04 * z, 0))))
    rings_v.append(ring)
for k in range(len(rings_v) - 1):
    for j in range(M):
        j2 = (j + 1) % M
        u1, u2, v1, v2 = 3 * j / M, 3 * (j + 1) / M, heights[k] / 1.1, heights[k + 1] / 1.1
        face([rings_v[k][j], rings_v[k][j2], rings_v[k + 1][j2], rings_v[k + 1][j]], [(u1, v1), (u2, v1), (u2, v2), (u1, v2)], 0)
apex = bm.verts.new(sum((v.co for v in rings_v[-1]), Vector()) / M + Z * (0.0 if STUMP else 0.25))
if STUMP:  # taglio chiaro con gli anelli: vertici suoi, spigolo netto
    lip = [bm.verts.new(v.co) for v in rings_v[-1]]
for j in range(M):
    a, a2 = 2 * math.pi * j / M, 2 * math.pi * (j + 1) / M
    if STUMP:
        face([lip[j], lip[(j + 1) % M], apex], [(0.5 + 0.49 * math.cos(a), 0.5 + 0.49 * math.sin(a)), (0.5 + 0.49 * math.cos(a2), 0.5 + 0.49 * math.sin(a2)), (0.5, 0.5)], 1)
    else:
        face([rings_v[-1][j], rings_v[-1][(j + 1) % M], apex], [(3 * j / M, 2), (3 * (j + 1) / M, 2), (3 * (j + .5) / M, 2.3)], 0)


def limb(p0, p1, r0, r1, sides=5, seg=3):
    """Ramo robusto, un po' arcuato, da p0 a p1."""
    d = (p1 - p0).normalized()
    e1 = d.cross(Z if abs(d.z) < 0.9 else Vector((1, 0, 0))).normalized()
    e2 = e1.cross(d)
    prev = None
    for i in range(seg + 1):
        s = i / seg
        c = p0.lerp(p1, s) + Z * 0.28 * math.sin(math.pi * s)
        r = r0 + (r1 - r0) * s
        ring = [bm.verts.new(c + r * (math.cos(2 * math.pi * j / sides) * e2 + math.sin(2 * math.pi * j / sides) * e1)) for j in range(sides)]
        if prev:
            for j in range(sides):
                j2 = (j + 1) % sides
                face([prev[j], prev[j2], ring[j2], ring[j]], [(j / sides, s * 1.5 - .5), ((j + 1) / sides, s * 1.5 - .5), ((j + 1) / sides, s * 1.5), (j / sides, s * 1.5)], 0)
        prev = ring


def spray(c, out_dir, size, roll):
    """Ciuffo di foglie: una card curva di 2 segmenti, col rametto verso il centro della chioma."""
    d = out_dir.normalized()
    side = d.cross(Z)
    side = (side.normalized() if side.length > 0.05 else Vector((1, 0, 0)))
    up = side.cross(d)
    side = (side * math.cos(roll) + up * math.sin(roll)).normalized()
    drop = side.cross(d).normalized()
    left, right = [], []
    for i in range(3):
        s = i / 2
        p = c + d * (size * (s - 0.35)) - Z * (0.22 * size * s * s)
        for lst, sgn in ((left, -1), (right, 1)):
            v = bm.verts.new(p + side * (sgn * size * 0.5) + drop * 0.0)
            n = v.co - (CROWN - Z * 0.6)
            normals[v] = (n.normalized() + Z * 0.55).normalized()
            lst.append(v)
    for i in range(2):
        face([left[i], right[i], right[i + 1], left[i + 1]], [(0.002, i / 2), (0.998, i / 2), (0.998, (i + 1) / 2), (0.002, (i + 1) / 2)], 1)


if not STUMP:
    top = Vector((0.1, -0.08, H_TRUNK - 0.1))
    n = 6
    for k in range(n):
        a = 2 * math.pi * k / n + rng.normal(0, 0.18)
        tip = CROWN + Vector((math.cos(a) * CROWN_R.x * 0.66, math.sin(a) * CROWN_R.y * 0.66, rng.uniform(-0.45, 0.25)))
        limb(top - Z * rng.uniform(0.0, 0.35), tip, 0.17, 0.05)
        if BARE:  # i rami si dividono in dita storte
            for w in (0.45, 0.7, 0.98):
                start = (top - Z * 0.15).lerp(tip, w) + Z * 0.28 * math.sin(math.pi * w)
                for side in (-1, 1):
                    b = a + side * rng.uniform(0.35, 0.95)
                    reach = rng.uniform(0.8, 1.35) * (1.25 - 0.4 * w)
                    limb(start, start + Vector((math.cos(b) * reach, math.sin(b) * reach, rng.uniform(0.25, 1.0))), 0.055, 0.012, 3, 2)
    limb(top, CROWN + Z * 0.7, 0.2, 0.05)
    count = 13 if BARE else 92  # ciuffi sulla cupola: a spirale, fitti in alto (è da lì che si guarda), pochi sotto
    for i in range(count):
        t = (i + 0.5) / count
        zc = 1 - 1.45 * t
        a = i * 2.399963 + rng.normal(0, 0.2)
        rr = math.sqrt(max(0.0, 1 - zc * zc))
        out_d = Vector((rr * math.cos(a), rr * math.sin(a), zc))
        shell = rng.uniform(0.72, 0.98)
        p = CROWN + Vector((out_d.x * CROWN_R.x, out_d.y * CROWN_R.y, out_d.z * CROWN_R.z)) * shell
        lay = Vector((out_d.x, out_d.y, out_d.z * 0.35 + rng.uniform(-0.15, 0.2)))  # sdraiati verso l'esterno: dall'alto si vede la foglia, non il taglio
        if lay.length < 0.2:
            lay = Vector((math.cos(a), math.sin(a), 0.1))
        spray(p, lay, rng.uniform(0.6, 0.85) if BARE else rng.uniform(1.15, 1.6), rng.normal(0, 0.45))

name = "tree_oak_stump" if STUMP else "tree_oak"
mesh = bpy.data.meshes.new(name)
bm.verts.index_update()
custom = {v.index: tuple(nn) for v, nn in normals.items()}
bm.to_mesh(mesh)
bm.free()
mesh.materials.append(material("tree_oak_bark", bark_img, False))
mesh.materials.append(material("tree_oak_wood", cut_img, False) if STUMP else material("tree_oak_foliage", leaf_img, True))
mesh.update()
mesh.normals_split_custom_set_from_vertices([custom.get(v.index, tuple(v.normal)) for v in mesh.vertices])
obj = bpy.data.objects.new(name, mesh)
bpy.context.scene.collection.objects.link(obj)
mesh.calc_loop_triangles()
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_yup=True)
co = np.array([v.co for v in mesh.vertices])
size = co.max(0) - co.min(0)
print(f"STATS tris={len(mesh.loop_triangles)} size_m={size[0]:.2f}x{size[1]:.2f}x{co[:, 2].max():.2f} file_mb={os.path.getsize(out) / 1048576:.2f}")
