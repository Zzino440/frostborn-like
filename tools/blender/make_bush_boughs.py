"""Cespuglio basso "a rami veri", come il pino base v02: fusti in geometria, ciuffi di aghi come cards.

Uso (Blender headless):
  blender.exe --background --factory-startup --python tools/blender/make_bush_boughs.py -- <out.glb>
      --sprig <ciuffo.png su fondo bianco> --twig <ramo_secco.png su fondo bianco> --bark <corteccia_tileabile.png>
      [--width 1.2] [--height 0.6] [--stems 13] [--seed N]
      [--shell <cupola.glb di make_bush.py> --fronds 150 --shell-tint 0.4 --shell-contrast 0.15] [--fronds-only]

Con --shell (cespuglio plant_bush v01, approvato il 2026-12-18): niente nucleo né fusti; le fronde si piantano nella
cupola piena fatta da make_bush.py, che dà massa e sagoma (le sole fronde sembravano una felce, la sola cupola un sasso
col muschio). La cupola è ricolorata col colore medio delle fronde (tinta 0,4, contrasto 0,15): coi suoi colori
restavano macchie chiare. Le fronde prendono la normale della cupola sotto: la luce è quella di una massa unica.

Perché: Meshy fa del fogliame una torta di anelli impilati e un guscio con texture sembra un sasso col muschio
(2026-12-18). Struttura: un nucleo basso a cupola (corteccia scurita, fa da ombra interna), fusti che partono dal
centro e salgono a ventaglio verso l'esterno, ciuffi alterni ai lati e in punta, qualche ciuffo dritto in cima e
qualche rametto secco. Stesse texture e stesso atlante del pino (ciuffo | rametto, alpha a ritaglio): il cespuglio
sta bene accanto ai pini. Con --fronds-only la cupola posa le fronde ma non resta nel modello (tutto freme col vento). Materiale "foliage": import_vegetation.gd lo fa fremere e, sotto 1,5 m, scostare al passaggio
del PG. Normali delle cards girate verso l'esterno della chioma. Origine al centro della base. Stampa una riga "STATS".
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


W = float(arg("--width", "1.2"))
H = float(arg("--height", "0.6"))
NS = int(arg("--stems", "13"))
rng = np.random.default_rng(int(arg("--seed", "1")))
K = H / 0.6  # misure pensate per 0,6 m di altezza
R = W / 2
TEX = 512
Z = Vector((0, 0, 1))

SHELL = arg("--shell")  # glb della cupola piena (make_bush.py): le fronde si piantano nella sua superficie
NF = int(arg("--fronds", "150"))

bpy.ops.wm.read_factory_settings(use_empty=True)
shell = None
if SHELL:
    bpy.ops.import_scene.gltf(filepath=SHELL)
    shell = next(o for o in bpy.context.scene.objects if o.type == "MESH")
    bpy.ops.object.select_all(action="DESELECT")
    shell.select_set(True)
    bpy.context.view_layer.objects.active = shell
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    shell.data.materials[0].name = "plant_bush_mass"
    shell.data.uv_layers[0].name = "UVMap"  # stesso nome delle cards: unendo resta un solo strato UV  # massa: si piega col vento ma non freme


# --- texture (come make_pine_boughs.py) ------------------------------------------------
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
    return resize(np.dstack([np.clip(rgb * np.array(gain), 0, 1), alpha]), TEX, TEX), (x1 - x0) / (y1 - y0)


base_noext = os.path.splitext(out)[0]
sprig, sprig_aspect = cutout(arg("--sprig"), (1.1, 1.25, 1.0), 0)
twig, twig_aspect = cutout(arg("--twig"), (1.15, 1.1, 1.05), 3)
foliage_img = to_image("bush_foliage", np.hstack([sprig, twig]), base_noext + "_foliage.png")
U_SPRIG, U_TWIG = (0.002, 0.498), (0.502, 0.998)
SHELL_TINT = float(arg("--shell-tint", "0.8"))   # luminosità della cupola rispetto al colore medio delle fronde
SHELL_CONTRAST = float(arg("--shell-contrast", "0.6"))  # quanto resta del chiaroscuro della texture della cupola
if shell:  # cupola ricolorata col colore medio delle fronde: niente macchie chiare o rosate sotto le fronde
    tn = next(n for n in shell.data.materials[0].node_tree.nodes if n.type == "TEX_IMAGE")
    im = tn.image
    w, h = im.size
    a = np.array(im.pixels[:], np.float32).reshape(h, w, 4)
    fm = (sprig[..., :3] * sprig[..., 3:]).sum((0, 1)) / sprig[..., 3].sum()
    lum = a[..., :3].mean(2, keepdims=True)
    rel = 1 + (lum / lum.mean() - 1) * SHELL_CONTRAST
    a[..., :3] = np.clip(fm * rel * SHELL_TINT, 0, 1)
    im.pixels = a.ravel()
    im.pack()
bk = resize(load_np(arg("--bark")), TEX, TEX)
bk[..., :3] *= 0.35  # nucleo e fusti più scuri: è l'ombra dentro il cespuglio
bk[..., 3] = 1
bark_img = to_image("bush_bark", bk, base_noext + "_bark.png")


def material(name, img, clip):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    tn = nt.nodes.new("ShaderNodeTexImage")
    tn.image = img
    nt.links.new(tn.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.9
    if clip:  # glTF alphaMode MASK
        rnd = nt.nodes.new("ShaderNodeMath")
        rnd.operation = "ROUND"
        nt.links.new(tn.outputs["Alpha"], rnd.inputs[0])
        nt.links.new(rnd.outputs[0], bsdf.inputs["Alpha"])
        m.use_backface_culling = False
    return m


# --- geometria -------------------------------------------------------------------------
bm = bmesh.new()
uvl = bm.loops.layers.uv.new("UVMap")
normals = {}
CROWN = Vector((0, 0, 0.12 * K))
card_normal = None  # centro da cui escono le normali delle cards


def face(vs, uvs, mat):
    f = bm.faces.new(vs)
    for loop, uv in zip(f.loops, uvs):
        loop[uvl].uv = uv
    f.smooth = True
    f.material_index = mat


# nucleo: cupola bassa e schiacciata, a 8 spicchi e 3 anelli, piede appena sotto terra (non con --shell)
if not SHELL:
    ring_z, ring_r = [-0.03, 0.12 * K, 0.22 * K], [0.55 * R, 0.42 * R, 0.2 * R]
    rings = []
    for z, r in zip(ring_z, ring_r):
        rings.append([bm.verts.new(Vector((r * math.cos(a) * rng.uniform(0.85, 1.1), r * math.sin(a) * rng.uniform(0.85, 1.1), z)))
                      for a in np.linspace(0, 2 * math.pi, 8, endpoint=False)])
    for k in range(len(rings) - 1):
        for j in range(8):
            j2 = (j + 1) % 8
            face([rings[k][j], rings[k][j2], rings[k + 1][j2], rings[k + 1][j]],
                 [(j / 4, k / 2), ((j + 1) / 4, k / 2), ((j + 1) / 4, (k + 1) / 2), (j / 4, (k + 1) / 2)], 0)
    top = bm.verts.new(Vector((0, 0, 0.26 * K)))
    for j in range(8):
        face([rings[-1][j], rings[-1][(j + 1) % 8], top], [(j / 4, 1), ((j + 1) / 4, 1), ((j + .5) / 4, 1.2)], 0)


def curve(base, yaw, pitch, droop, L):
    d = Vector((math.cos(yaw), math.sin(yaw), 0))
    return lambda s: base + d * (L * s) + Z * (L * (math.tan(pitch) * s - droop * s * s))


def tube(p, r0, seg=3, sides=3):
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
                     [(j / sides, s - .33), ((j + 1) / sides, s - .33), ((j + 1) / sides, s), (j / sides, s)], 0)
        prev = ring
    tip = bm.verts.new(p(1))
    for j in range(sides):
        face([prev[j], prev[(j + 1) % sides], tip], [(j / sides, .7), ((j + 1) / sides, .7), ((j + .5) / sides, 1)], 0)


def card(base, yaw, pitch, droop, L, Wd, roll, u, seg=2):
    p = curve(base, yaw, pitch, droop, L)
    side = Vector((-math.sin(yaw), math.cos(yaw), 0))
    side = (side * math.cos(roll) + Z * math.sin(roll)).normalized()
    left, right = [], []
    for i in range(seg + 1):
        s = i / seg
        for lst, sgn in ((left, -1), (right, 1)):
            v = bm.verts.new(p(s) + side * (sgn * Wd / 2))
            if card_normal is not None:  # --shell: stessa normale della cupola sotto, la luce è quella della massa
                normals[v] = card_normal
            else:
                n = v.co - CROWN
                n.z *= 0.6
                normals[v] = (n.normalized() + Z * 0.7).normalized()
            lst.append(v)
    for i in range(seg):
        v0, v1 = i / seg, (i + 1) / seg
        face([left[i], right[i], right[i + 1], left[i + 1]], [(u[0], v0), (u[1], v0), (u[1], v1), (u[0], v1)], 1)


def sprig_card(base, yaw, pitch, L):
    card(base, yaw, pitch, rng.uniform(0.2, 0.4), L, L * sprig_aspect, math.radians(rng.normal(0, 18)), U_SPRIG)


# --shell: fronde piantate nella cupola piena, sparse sull'area (in cima e sui fianchi), ognuna esce di 10-20 cm
# lungo la normale girata un po' in su: la cupola dà massa e sagoma, le fronde il bordo sfrangiato e la profondità
if SHELL:
    polys = [p for p in shell.data.polygons if p.normal.z > -0.3 and p.center.z > 0.04]
    area = np.array([p.area for p in polys])
    for idx in rng.choice(len(polys), NF, p=area / area.sum()):
        pl = polys[idx]
        vs = [shell.data.vertices[i].co for i in pl.vertices]
        w = rng.dirichlet(np.ones(len(vs)))
        c = sum((v * float(wi) for v, wi in zip(vs, w)), Vector())
        n = pl.normal.normalized()
        d = (n + Z * 0.1).normalized()
        card_normal = n
        yaw = math.atan2(d.y, d.x) if d.xy.length > 1e-3 else rng.uniform(0, 2 * math.pi)
        L = 0.2 * K * rng.uniform(0.8, 1.1)
        card(c - n * 0.06 * K, yaw + rng.normal(0, 0.25), 0.6 * math.asin(d.z), rng.uniform(0.2, 0.4),
             L, L * sprig_aspect, math.radians(rng.normal(0, 25)), U_SPRIG)
    if "--fronds-only" in args:  # senza cupola il centro resta vuoto: strato di fronde più dentro, quasi piatte
        for idx in rng.choice(len(polys), NF // 2, p=area / area.sum()):
            pl = polys[idx]
            c = pl.center.copy()
            n = pl.normal.normalized()
            c -= n * rng.uniform(0.12, 0.25) * K
            c.z = max(c.z, 0.08 * K)
            yaw = math.atan2(c.y, c.x) + rng.normal(0, 0.6)
            L = 0.22 * K * rng.uniform(0.85, 1.1)
            card_normal = (n + Z).normalized()
            card(c, yaw, math.radians(rng.uniform(0, 25)), rng.uniform(0.2, 0.4),
                 L, L * sprig_aspect, math.radians(rng.normal(0, 25)), U_SPRIG)
        top = max(v.co.z for v in shell.data.vertices)
        for k in range(36):  # cima: ciuffi dal centro verso fuori, chiudono il buco visto dall'alto
            yaw = rng.uniform(0, 2 * math.pi)
            r = rng.uniform(0.0, 0.3) * R
            c = Vector((math.cos(yaw) * r, math.sin(yaw) * r, top - rng.uniform(0.04, 0.16) * K))
            card_normal = Z
            L = 0.22 * K * rng.uniform(0.85, 1.1)
            card(c, yaw + rng.normal(0, 0.4), math.radians(rng.uniform(5, 30)), rng.uniform(0.2, 0.4),
                 L, L * sprig_aspect, math.radians(rng.normal(0, 25)), U_SPRIG)
else:
    # fusti a ventaglio dal centro: salgono verso l'esterno, ciuffi alterni ai lati e in punta
    ph = rng.uniform(0, 2 * math.pi)
    for k in range(NS):
        yaw = ph + 2 * math.pi * k / NS + rng.normal(0, 0.2)
        L = R * rng.uniform(0.55, 0.72)
        base = Vector((math.cos(yaw), math.sin(yaw), 0)) * 0.08 * R + Z * 0.04 * K
        p = curve(base, yaw, math.radians(rng.uniform(28, 42)), rng.uniform(0.25, 0.4), L)
        tube(p, 0.018 * K)
        sl = 0.24 * K
        for i in range(4):
            s = 0.3 + 0.18 * i
            sgn = 1 if (i + k) % 2 else -1
            sprig_card(p(s), yaw + sgn * math.radians(rng.uniform(35, 60)), math.radians(rng.uniform(-5, 25)),
                       sl * rng.uniform(0.85, 1.05))
        sprig_card(p(0.85), yaw + rng.normal(0, 0.15), math.radians(rng.uniform(-10, 10)), sl * 1.05)  # punta, verso fuori
        if rng.random() < 0.6:  # ciuffo basso e cadente: chiude il piede fino a terra
            sprig_card(p(0.55) - Z * 0.05 * K, yaw + rng.normal(0, 0.3), math.radians(rng.uniform(-40, -25)), sl * 0.9)

    # strato sulla cupola: ciuffi appoggiati che salgono lungo la superficie verso la cima, coprono il nucleo
    for k in range(30):
        yaw, el = rng.uniform(0, 2 * math.pi), rng.uniform(0.1, 1.2)
        d = Vector((math.cos(yaw), math.sin(yaw), 0))
        base = d * 0.5 * R * math.cos(el) + Z * (0.3 * K * math.sin(el) + 0.02)
        sprig_card(base, yaw + rng.normal(0, 0.4), math.radians(rng.uniform(-5, 30)) - el * 0.4, 0.24 * K * rng.uniform(0.85, 1.1))
    # cima: ciuffi più dritti attorno al centro, la cupola resta piena
    for k in range(9):
        yaw = rng.uniform(0, 2 * math.pi)
        base = Vector((math.cos(yaw), math.sin(yaw), 0)) * rng.uniform(0.0, 0.15) * R + Z * 0.24 * K
        sprig_card(base, yaw, math.radians(rng.uniform(20, 40)), 0.26 * K)

card_normal = None
# qualche rametto secco che sporge
for _ in range(3):
    yaw = rng.uniform(0, 2 * math.pi)
    base = Vector((math.cos(yaw), math.sin(yaw), 0)) * 0.3 * R + Z * 0.12 * K
    card(base, yaw, math.radians(rng.uniform(5, 25)), 0.1, 0.32 * K, 0.32 * K * twig_aspect,
         math.radians(rng.uniform(-60, 60)), U_TWIG, seg=1)

# --- oggetto, normali, materiali, export -------------------------------------------------
mesh = bpy.data.meshes.new("plant_bush")
bm.verts.index_update()
custom = {v.index: tuple(n) for v, n in normals.items()}
bm.to_mesh(mesh)
bm.free()
mesh.materials.append(material("plant_bush_bark", bark_img, False))
mesh.materials.append(material("plant_bush_foliage", foliage_img, True))
mesh.update()
mesh.normals_split_custom_set_from_vertices([custom.get(v.index, tuple(v.normal)) for v in mesh.vertices])
obj = bpy.data.objects.new("plant_bush", mesh)
bpy.context.scene.collection.objects.link(obj)
if shell and "--fronds-only" in args:  # la cupola serve solo a posare le fronde: non va nel modello
    bpy.data.objects.remove(shell)
elif shell:  # un solo oggetto: cupola + fronde
    bpy.ops.object.select_all(action="DESELECT")
    shell.select_set(True)
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.join()
    mesh = obj.data

mesh.calc_loop_triangles()
tris = len(mesh.loop_triangles)
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_yup=True)
co = np.array([v.co for v in mesh.vertices])
size = co.max(0) - co.min(0)
print(f"STATS tris={tris} size_m={size[0]:.2f}x{size[1]:.2f}x{co[:, 2].max():.2f} "
      f"textures={len(bpy.data.images)} file_mb={os.path.getsize(out) / 1048576:.2f}")
