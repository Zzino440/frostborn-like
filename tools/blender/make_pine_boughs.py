"""Pino rado "a rami veri": tronco e rami portanti in geometria, ciuffi di aghi e rametti secchi come cards.

Uso (Blender headless):
  blender.exe --background --factory-startup --python tools/blender/make_pine_boughs.py -- <out.glb>
      --sprig <ciuffo.png su fondo bianco> --twig <ramo_secco.png su fondo bianco> --bark <corteccia_tileabile.png>
      [--variant base|dead|broken] [--height 6.0] [--seed N]

Varianti: "dead" = stesso albero secco (niente aghi, rami e tronco alto sbiancati, cima spezzata, solo rametti);
"broken" = tronco spezzato a metà con il legno chiaro a vista e pochi monconi. Per queste due --sprig non serve.

Struttura: tronco visibile dalla base alla cima; pochi palchi staccati tra loro; ogni ramo portante è un tubo
a 3 lati (materiale corteccia) con 4-6 ciuffi appesi ai lati e in punta; rametti secchi (cards) sul tronco e
tra i palchi. Ciuffo e rametto stanno in un solo atlante (1024x512, alpha a ritaglio): 2 materiali in tutto.
Le due texture hanno il fusto in basso; il fondo bianco diventa trasparente e prende il colore medio (niente aloni).
Origine al centro della base. Le LOD le genera l'import di Godot. Stampa una riga "STATS".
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


H = float(arg("--height", "6.0"))
K = H / 6.0  # le misure sotto sono pensate per 6 m
VARIANT = arg("--variant", "base")
rng = np.random.default_rng(int(arg("--seed", "1")))
R0 = (0.28 if VARIANT == "broken" else 0.24) * K
Z_TOP = {"base": H, "dead": 0.9 * H, "broken": 0.5 * H}[VARIANT]  # dove finisce il tronco
TAPER = {"base": 0.9, "dead": 0.55, "broken": 0.7}[VARIANT]  # i tronchi spezzati finiscono larghi, non a punta
TEX = 512
Z = Vector((0, 0, 1))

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


def cutout(path, gain, grow):
    """Ritaglia dal fondo bianco. grow = pixel di ingrossamento dell'alpha (rametti sottili). -> (rgba TEXxTEX, aspetto)"""
    a = load_np(path)
    alpha = np.clip((0.86 - a[..., :3].max(2)) / 0.12, 0, 1)
    ys, xs = np.nonzero(alpha > 0.5)
    y0, y1, x0, x1 = ys.min(), ys.max() + 1, xs.min(), xs.max() + 1
    a, alpha = a[y0:y1, x0:x1], alpha[y0:y1, x0:x1]
    mean = (a[..., :3] * alpha[..., None]).sum((0, 1)) / alpha.sum()
    rgb = a[..., :3] * alpha[..., None] + mean * (1 - alpha[..., None])
    for _ in range(grow):
        p = np.pad(alpha, 1)
        alpha = np.max([p[1:-1, 1:-1], p[:-2, 1:-1], p[2:, 1:-1], p[1:-1, :-2], p[1:-1, 2:]], axis=0)
    a = np.dstack([np.clip(rgb * np.array(gain), 0, 1), alpha])
    return resize(a, TEX, TEX), (x1 - x0) / (y1 - y0)


base_noext = os.path.splitext(out)[0]
twig, twig_aspect = cutout(arg("--twig"), (1.5, 1.45, 1.4) if VARIANT == "dead" else (1.15, 1.1, 1.05), 3)
if VARIANT == "base":
    sprig, sprig_aspect = cutout(arg("--sprig"), (1.1, 1.25, 1.0), 0)
    foliage_img = to_image("pine_foliage", np.hstack([sprig, twig]), base_noext + "_foliage.png")
    U_SPRIG, U_TWIG = (0.002, 0.498), (0.502, 0.998)
else:  # senza aghi: l'atlante è il solo rametto
    foliage_img = to_image("pine_twigs", twig, base_noext + "_twigs.png")
    U_TWIG = (0.002, 0.998)

bk = resize(load_np(arg("--bark")), TEX, TEX)
bk[..., 3] = 1
bark_img = to_image("pine_bark", bk, base_noext + "_bark.png")
if VARIANT != "base":  # legno senza corteccia, ricavato dalla corteccia: grigio sbiancato (secco) o chiaro appena spezzato
    grey = bk[..., :3].mean(2, keepdims=True)
    if VARIANT == "dead":
        rgb = (0.25 * bk[..., :3] + 0.75 * grey) * 1.7 + 0.16
    else:
        rgb = (grey * 2.0 + 0.3) * np.array([1.0, 0.86, 0.64])
    wood_img = to_image("pine_wood", np.dstack([np.clip(rgb, 0, 1), bk[..., 3]]), base_noext + "_wood.png")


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


# --- geometria -------------------------------------------------------------------
bm = bmesh.new()
uvl = bm.loops.layers.uv.new()
normals = {}  # vertice delle cards -> normale personalizzata


def face(vs, uvs, mat):
    f = bm.faces.new(vs)
    for loop, uv in zip(f.loops, uvs):
        loop[uvl].uv = uv
    f.smooth = True
    f.material_index = mat


lean = Vector((rng.normal(0, 0.12), rng.normal(0, 0.12), 0)) * K
bend_ph = rng.uniform(0, 2 * math.pi)


def center(z):  # asse del tronco: leggermente inclinato e un po' storto
    t = z / H
    wob = 0.07 * K * math.sin(2.6 * math.pi * t) * t
    return lean * t ** 2 + Vector((wob * math.cos(bend_ph), wob * math.sin(bend_ph), z))


def trunk_r(z):
    return R0 * (1 - TAPER * z / H)


# tronco a 8 lati fino in cima, piede allargato in radici
M, roots_ph = 8, rng.uniform(0, 2 * math.pi)
zs = [-0.3 * K, 0.0, 0.22 * K, 0.55 * K] + list(np.linspace(1.1 * K, Z_TOP - (0.5 * K if VARIANT == 'base' else 0), {'base': 7, 'dead': 13, 'broken': 5}[VARIANT]))
# le estrazioni in più solo per le varianti: il base deve restare identico a parità di seed
bare_from = [(0.4 + rng.uniform(-0.16, 0.16)) * H for _ in range(M)] if VARIANT == "dead" else []  # lingue di corteccia
side_ph = rng.uniform(0, 2 * math.pi) if VARIANT != "base" else 0.0  # lato alto della spaccatura
torn = set(rng.choice(M, 3, replace=False).tolist()) if VARIANT == "broken" else set()  # strisce di corteccia strappata


def split_side(j):  # 1 sul lato delle schegge alte, -1 su quello strappato in basso
    return math.cos(2 * math.pi * j / M - side_ph)


rings = []
for z in zs:
    ring = []
    for j in range(M):
        a = 2 * math.pi * j / M
        flare = 1 + 1.1 * math.exp(-max(z, 0) / (0.3 * K)) * max(0.0, math.cos(2 * a + roots_ph)) ** 2
        r = trunk_r(z) * flare * (1 + rng.normal(0, 0.05))
        ring.append(bm.verts.new(center(z) + Vector((r * math.cos(a), r * math.sin(a), 0))))
    rings.append(ring)
for k in range(len(rings) - 1):
    for j in range(M):
        j2 = (j + 1) % M
        u1, u2 = 2 * j / M, 2 * (j + 1) / M
        v1, v2 = zs[k] / (1.2 * K), zs[k + 1] / (1.2 * K)
        bare = VARIANT == "dead" and zs[k] > bare_from[j]  # in alto la corteccia è caduta
        bare = bare or (k == len(rings) - 2 and j in torn)  # legno strappato sotto la spaccatura
        face([rings[k][j], rings[k][j2], rings[k + 1][j2], rings[k + 1][j]], [(u1, v1), (u2, v1), (u2, v2), (u1, v2)],
             2 if bare else 0)
if VARIANT == "base":
    apex = bm.verts.new(center(H))
else:  # spezzato: bordo a schegge più alto da un lato, incavo di legno nudo in mezzo
    for j, v in enumerate(rings[-1]):
        if VARIANT == "dead":
            v.co.z += rng.uniform(0.0, 0.45) * K
        else:  # bordo della corteccia frastagliato, un po' più alto da un lato
            v.co.z += (rng.uniform(0.0, 0.3) + 0.2 * max(0.0, split_side(j))) * K
    apex = bm.verts.new(center(Z_TOP - 0.1 * K))
    if VARIANT == "broken":  # fascio di schegge di legno chiaro che esce dalla spaccatura, più alte da un lato
        r_top = trunk_r(Z_TOP)
        for _ in range(6):
            a = side_ph + rng.normal(0, 1.0)
            out_d = Vector((math.cos(a), math.sin(a), 0))
            c0 = center(Z_TOP - 0.15 * K) + out_d * r_top * rng.uniform(0.15, 0.7)
            hgt = (0.3 + 0.75 * rng.uniform(0.3, 1.0) * max(0.2, math.cos(a - side_ph))) * K
            rs = rng.uniform(0.3, 0.5) * r_top
            ph3 = rng.uniform(0, 2 * math.pi)
            ring3 = [bm.verts.new(c0 + rs * Vector((math.cos(ph3 + 2.094 * i), math.sin(ph3 + 2.094 * i), 0))) for i in range(3)]
            tip = bm.verts.new(c0 + Z * hgt + out_d * rng.uniform(0.0, 0.08) * K)
            for i in range(3):
                face([ring3[i], ring3[(i + 1) % 3], tip], [(i / 3, 0), ((i + 1) / 3, 0), ((i + .5) / 3, 1.5)], 2)
for j in range(M):
    face([rings[-1][j], rings[-1][(j + 1) % M], apex], [(2 * j / M, 5), (2 * (j + 1) / M, 5), (2 * (j + .5) / M, 5.3)],
         0 if VARIANT == "base" else 2)


def curve(base, yaw, pitch, droop, L):
    """Punto a s in [0,1] di un ramo che parte a 'pitch' e poi cade."""
    d = Vector((math.cos(yaw), math.sin(yaw), 0))
    return lambda s: base + d * (L * s) + Z * (L * (math.tan(pitch) * s - droop * s * s))


def tube(p, r0, seg=3, sides=3, mat=0):  # ramo portante: tubo che si assottiglia e finisce a punta
    prev = None
    for i in range(seg):
        s = i / seg
        d = (p(s + 0.05) - p(s)).normalized()
        e1 = d.cross(Z).normalized()
        e2 = e1.cross(d)
        r = r0 * (1 - 0.75 * s)
        ring = [bm.verts.new(p(s) + r * (math.cos(2 * math.pi * j / sides) * e2 + math.sin(2 * math.pi * j / sides) * e1))
                for j in range(sides)]
        if prev:
            for j in range(sides):
                j2 = (j + 1) % sides
                face([prev[j], prev[j2], ring[j2], ring[j]],
                     [(j / sides, s * 2 - .67), ((j + 1) / sides, s * 2 - .67), ((j + 1) / sides, s * 2), (j / sides, s * 2)], mat)
        prev = ring
    tip = bm.verts.new(p(1))
    for j in range(sides):
        face([prev[j], prev[(j + 1) % sides], tip], [(j / sides, 1.4), ((j + 1) / sides, 1.4), ((j + .5) / sides, 2)], mat)


def card(base, yaw, pitch, droop, L, W, roll, u, crown_c, seg=2):
    """Card lungo una curva cadente, larga W, ruotata di 'roll' attorno al proprio asse."""
    p = curve(base, yaw, pitch, droop, L)
    side = Vector((-math.sin(yaw), math.cos(yaw), 0))
    side = (side * math.cos(roll) + Z * math.sin(roll)).normalized()
    left, right = [], []
    for i in range(seg + 1):
        s = i / seg
        for lst, sgn in ((left, -1), (right, 1)):
            v = bm.verts.new(p(s) + side * (sgn * W / 2))
            n = v.co - crown_c
            n.z *= 0.6
            normals[v] = (n.normalized() + Z * 0.7).normalized()
            lst.append(v)
    for i in range(seg):
        v0, v1 = i / seg, (i + 1) / seg
        face([left[i], right[i], right[i + 1], left[i + 1]], [(u[0], v0), (u[1], v0), (u[1], v1), (u[0], v1)], 1)


def sprig_card(base, yaw, pitch, L, crown_c):
    card(base, yaw, pitch, rng.uniform(0.25, 0.45), L, L * sprig_aspect, math.radians(rng.normal(0, 18)), U_SPRIG, crown_c)


def twig_card(base, yaw, pitch, L, crown_c):
    card(base, yaw, pitch, 0.1, L, L * twig_aspect, math.radians(rng.uniform(-70, 70)), U_TWIG, crown_c, seg=1)


def bough(z, yaw, L, r0):
    """Ramo portante con i suoi ciuffi: due file alterne ai lati e uno in punta."""
    base = center(z) + Vector((math.cos(yaw), math.sin(yaw), 0)) * trunk_r(z) * 0.4
    pitch, droop = math.radians(rng.uniform(8, 22)), rng.uniform(0.35, 0.55)
    p = curve(base, yaw, pitch, droop, L)
    tube(p, r0)
    crown_c = center(z - 0.4 * K)
    sl = min(0.95 * K, 0.4 * K + 0.5 * L)  # lunghezza dei ciuffi
    n = max(3, round(L / (0.36 * K)))
    for i in range(n):
        s = 0.25 + 0.65 * i / (n - 1)
        sgn = 1 if i % 2 else -1
        y, ls = yaw + sgn * math.radians(rng.uniform(35, 65)), sl * rng.uniform(0.8, 1.0) * (1.1 - 0.35 * s)
        sprig_card(p(s), y, math.radians(rng.uniform(-22, -5)), ls, crown_c)
        if rng.random() < 0.25:  # secondo ciuffo più cadente sotto il primo: dà spessore al ramo
            sprig_card(p(s) - Z * 0.1 * K, y - sgn * math.radians(rng.uniform(10, 30)), math.radians(rng.uniform(-45, -28)),
                       ls * 0.85, crown_c)
    sprig_card(p(0.82), yaw + rng.normal(0, 0.15), math.radians(rng.uniform(-25, -8)), sl * 0.9, crown_c)
    if rng.random() < 0.35:  # rametto secco che sporge sotto il ramo
        twig_card(p(0.25), yaw + rng.choice([-1, 1]) * 0.5, math.radians(-25), 0.6 * K, crown_c)


def dead_bough(z, yaw, L, r0, mat):
    """Ramo secco: tubo quasi dritto con rametti spogli ai lati e in punta."""
    base = center(z) + Vector((math.cos(yaw), math.sin(yaw), 0)) * trunk_r(z) * 0.4
    p = curve(base, yaw, math.radians(rng.uniform(0, 15)), rng.uniform(0.2, 0.4), L)
    tube(p, r0, mat=mat)
    n = max(1, round(L / (0.45 * K)))
    for i in range(n):
        s = 0.35 + 0.5 * i / max(1, n - 1)
        sgn = 1 if i % 2 else -1
        tl = rng.uniform(0.55, 0.8) * K * (1.1 - 0.4 * s)
        card(p(s), yaw + sgn * math.radians(rng.uniform(30, 55)), math.radians(rng.uniform(-10, 10)), 0.1, tl,
             tl * twig_aspect, math.radians(rng.normal(0, 30)), U_TWIG, center(z), seg=1)
    card(p(0.8), yaw + rng.normal(0, 0.15), math.radians(rng.uniform(-10, 5)), 0.1, 0.6 * K, 0.6 * K * twig_aspect,
         math.radians(rng.normal(0, 30)), U_TWIG, center(z), seg=1)


if VARIANT == "base":
    # palchi: pochi, staccati tra loro, rami che si accorciano salendo
    z_first, z_last, tiers = 2.0 * K, H - 0.95 * K, 6
    for ti in range(tiers):
        t = ti / (tiers - 1)
        z = z_first + (z_last - z_first) * t ** 0.9
        L = (1.25 * (1 - t) ** 0.8 + 0.4) * K
        n = int(rng.integers(3, 5))
        ph = rng.uniform(0, 2 * math.pi)
        for k in range(n):
            bough(z + rng.uniform(-0.18, 0.18) * K, ph + 2 * math.pi * k / n + rng.normal(0, 0.25), L * rng.uniform(0.8, 1.1),
                  (0.055 - 0.025 * t) * K)
    # cima: due giri di ciuffi corti attorno alla punta del tronco, che resta visibile
    for zt, nt, pt, lt in ((0.5, 4, 15, 0.6), (0.15, 3, 35, 0.4)):
        ph = rng.uniform(0, 2 * math.pi)
        for k in range(nt):
            sprig_card(center(H - zt * K), ph + 2 * math.pi * k / nt, math.radians(pt), lt * K, center(H - 0.3 * K))  # normali di lato: girate in su la cima esce più chiara del resto
    # rametti secchi sul tronco nudo e tra i palchi
    for z in list(rng.uniform(0.9 * K, z_first, 3)) + list(rng.uniform(z_first, z_last - K, 4)):
        yaw = rng.uniform(0, 2 * math.pi)
        base = center(z) + Vector((math.cos(yaw), math.sin(yaw), 0)) * trunk_r(z) * 0.5
        twig_card(base, yaw, math.radians(rng.uniform(0, 30)), rng.uniform(0.6, 1.0) * K, center(z))

elif VARIANT == "dead":  # stessi palchi, meno rami, tutti spogli e sbiancati
    z_first, z_last, tiers = 1.9 * K, Z_TOP - 0.5 * K, 6
    for ti in range(tiers):
        t = ti / (tiers - 1)
        ph = rng.uniform(0, 2 * math.pi)
        n = int(rng.integers(2, 4))
        for k in range(n):
            dead_bough(z_first + (z_last - z_first) * t + rng.uniform(-0.15, 0.15) * K,
                       ph + 2 * math.pi * k / n + rng.normal(0, 0.3), (1.2 * (1 - t) ** 0.8 + 0.5) * K * rng.uniform(0.8, 1.1),
                       (0.07 - 0.03 * t) * K, 2)
    for z in rng.uniform(1.0 * K, 1.7 * K, 2):  # monconi scuri sulla parte con la corteccia
        dead_bough(z, rng.uniform(0, 2 * math.pi), 0.5 * K, 0.05 * K, 0)
else:  # broken: pochi monconi sul tronco rimasto
    for z in np.linspace(1.1 * K, Z_TOP - 0.2 * K, 5):
        dead_bough(z + rng.uniform(-0.15, 0.15) * K, rng.uniform(0, 2 * math.pi), rng.uniform(0.45, 1.0) * K, 0.055 * K, 0)

# --- oggetto, normali, materiali, export ---------------------------------------------
mesh = bpy.data.meshes.new("tree_pine")
bm.verts.index_update()
custom = {v.index: tuple(n) for v, n in normals.items()}
bm.to_mesh(mesh)
bm.free()
mesh.materials.append(material("tree_pine_bark", bark_img, False))
mesh.materials.append(material("tree_pine_foliage" if VARIANT == "base" else "tree_pine_twigs", foliage_img, True))
if VARIANT != "base":
    mesh.materials.append(material("tree_pine_wood", wood_img, False))
mesh.update()
mesh.normals_split_custom_set_from_vertices([custom.get(v.index, tuple(v.normal)) for v in mesh.vertices])
obj = bpy.data.objects.new("tree_pine", mesh)
bpy.context.scene.collection.objects.link(obj)

mesh.calc_loop_triangles()
tris = len(mesh.loop_triangles)
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_yup=True)
co = np.array([v.co for v in mesh.vertices])
size = co.max(0) - co.min(0)
print(f"STATS variant={VARIANT} tris={tris} size_m={size[0]:.2f}x{size[1]:.2f}x{co[:, 2].max():.2f} "
      f"textures={len(bpy.data.images)} file_mb={os.path.getsize(out) / 1048576:.2f}")
