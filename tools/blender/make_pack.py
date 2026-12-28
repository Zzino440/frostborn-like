"""Zaini addosso al PG: sacco rigido, punti d'aggancio e la striscia di cuoio che il gioco tende sul vestito (game/player/pack_fit.gd).

  blender --background --factory-startup --python tools/blender/make_pack.py -- <out.glb> base   <cartella di tools/sculpt/build.py pack_base>
  blender --background --factory-startup --python tools/blender/make_pack.py -- <out.glb> travel <cartella di tools/sculpt/build.py packs>

Metri del corpo in piedi, altezza vera; destra del PG = -X, dietro = +Y. La schiena è il piano y = 0: il gioco lo appoggia al vestito.
Nodi: `Pack` (il sacco), `Strap` (uno spallaccio steso: X larghezza, Z da 0 a 1 = dal sacco alla cima della spalla, −Y fuori),
`StrapTop` (attacco a sinistra, a destra si specchia), `Quiver` (dove va la faretra con questo zaino).
Le texture dei .glb di prova si rimpiccioliscono poi con slim_model.py --tex 512."""
import math
import os
import sys
import tempfile

import bpy
import numpy as np
from mathutils import Euler, Matrix

out, kind, src = sys.argv[sys.argv.index("--") + 1:][:3]
KINDS = {   # misura (metri per unità di bags.py), schiena e fondo, attacchi, larghezza dello spallaccio, colore del cuoio (sRGB), fibbia e cuciture, faretra (posizione, inclinazione di lato e in avanti)
    "base": dict(scale=(.285, .30), back=.275, low=1.055, top=(.050, .045, 1.345), wide=.026, color=(58, 34, 24), rich=False,
                 quiver=((-.205, .125, 1.215), 11, 0)),
    "travel": dict(scale=(.285, .30), back=.395, low=1.015, top=(.095, .012, 1.395), wide=.034, color=(66, 37, 25), rich=True, quiver=((-.262, .125, 1.235), 7, 0)),
}
K = KINDS[kind]
RINGS = 30
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene.collection


def material(name, color, orm, normal=None):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    tree = m.node_tree
    shade = next(n for n in tree.nodes if n.type == "BSDF_PRINCIPLED")

    def image(path, data):
        node = tree.nodes.new("ShaderNodeTexImage")
        node.image = bpy.data.images.load(path)
        if data:
            node.image.colorspace_settings.name = "Non-Color"
        return node.outputs[0]
    tree.links.new(image(color, False), shade.inputs["Base Color"])
    split = tree.nodes.new("ShaderNodeSeparateColor")
    tree.links.new(image(orm, True), split.inputs[0])
    tree.links.new(split.outputs[1], shade.inputs["Roughness"])
    tree.links.new(split.outputs[2], shade.inputs["Metallic"])
    if normal:
        bump = tree.nodes.new("ShaderNodeNormalMap")
        tree.links.new(image(normal, True), bump.inputs["Color"])
        tree.links.new(bump.outputs[0], shade.inputs["Normal"])
    return m


def make(name, v, t, uv, mat, n=None):
    """uv: una coppia per vertice, con v verso il basso."""
    me = bpy.data.meshes.new(name)
    me.from_pydata(np.asarray(v).tolist(), [], np.asarray(t).tolist())
    corner = np.empty(len(me.loops), int)
    me.loops.foreach_get("vertex_index", corner)
    flat = np.asarray(uv)[corner].copy()
    flat[:, 1] = 1 - flat[:, 1]
    me.uv_layers.new(name="UVMap").data.foreach_set("uv", flat.astype(np.float32).ravel())
    me.shade_smooth()
    if n is not None:
        me.normals_split_custom_set_from_vertices(np.asarray(n).tolist())
    me.materials.append(mat)
    ob = bpy.data.objects.new(name, me)
    scene.objects.link(ob)
    return ob


def sack():
    wide, tall = K["scale"]
    data = np.load(src + "/mesh.npz")
    vs, ns, uvs, ts, base = [], [], [], [], 0
    for name in dict.fromkeys(k.split("/")[0] for k in data.files):
        v, n = data[name + "/v"].astype(float), data[name + "/n"].astype(float)
        x, y = v[:, 0].copy(), v[:, 1].copy()
        beside = np.clip(np.abs(x) - .60, 0, None)                         # le tasche di lato, schiacciate: accanto passano le braccia
        x = np.sign(x) * (np.minimum(np.abs(x), .60) * wide + beside * .20)
        v = np.stack([-x, (K["back"] - y) * wide, v[:, 2] * tall + K["low"]], 1)        # davanti (−Y) diventa dietro al PG
        n = np.stack([-n[:, 0] / wide, -n[:, 1] / wide, n[:, 2] / tall], 1)
        vs.append(v), ns.append(n / np.linalg.norm(n, axis=1, keepdims=True)), uvs.append(data[name + "/uv"]), ts.append(data[name + "/t"] + base)
        base += len(v)
    look = material("backpack_" + kind, *(f"{src}/pack_{k}.png" for k in ("color", "orm", "normal")))
    return make("Pack", np.concatenate(vs), np.concatenate(ts), np.concatenate(uvs), look, np.concatenate(ns))


def strap_look(folder):
    """Colore e ORM dello spallaccio: cuoio nei primi tre quarti, ferro nell'ultimo."""
    from PIL import Image
    h, w = 512, 128
    rng = np.random.default_rng(4)

    def soft(ny, nx):
        a = rng.random((ny, nx)).astype(np.float32)
        return np.asarray(Image.fromarray((a * 255).astype(np.uint8)).resize((w, h), Image.BICUBIC), np.float32) / 255
    y, x = np.mgrid[0:h, 0:w]
    u = np.clip((x + .5) / 96, 0, 1)
    c = np.array(K["color"], np.float32) / 255
    img = c * (.72 + .45 * soft(24, 5) + .22 * (soft(170, 42) - .5))[..., None]
    rim = np.minimum(u, 1 - u)
    img *= (.62 + .38 * np.clip(rim / .10, 0, 1))[..., None]
    img = img + (np.array((.62, .42, .27)) - img) * (.35 * np.clip(1 - rim / .05, 0, 1) * soft(60, 8))[..., None]     # orlo consumato
    if K["rich"]:
        stitch = (np.abs(rim - .15) < .022) & ((y / 11.0) % 1 < .62)
        img[stitch] = np.array((.70, .59, .41))
        for i in range(5):                                                 # i buchi della cinghia, sotto la fibbia
            img[np.hypot((u - .5) * 96, y - (300 + i * 20)) < 4.5] *= .25
    iron = np.array((.40, .40, .42)) * (.75 + .5 * soft(60, 16))[..., None]
    img = np.where((x >= 96)[..., None], iron, img)
    orm = np.stack([np.ones((h, w)), np.where(x >= 96, .48, .70), np.where(x >= 96, .75, 0.)], -1)
    paths = []
    for name, a in (("color", img), ("orm", orm)):
        paths.append(f"{folder}/strap_{name}.png")
        Image.fromarray((np.clip(a, 0, 1) * 255 + .5).astype(np.uint8)).save(paths[-1])
    return material("backpack_strap", *paths)


def strap(mat):
    """Spessore ±3 mm: ogni anello è un rettangolo, con gli spigoli doppi perché restino netti."""
    half, thick = K["wide"] / 2, .003
    v, t, uv, n = [], [], [], []

    def band(xa, ya, xb, yb, ua, ub, normal, z0=0.0, z1=1.0, rings=RINGS):
        start = len(v)
        for i in range(rings):
            z = z0 + (z1 - z0) * i / (rings - 1)
            for x, y, u in ((xa, ya, ua), (xb, yb, ub)):
                v.append((x, y, z)), uv.append((u, z)), n.append(normal)
        for i in range(rings - 1):
            a, b, c, d = (start + 2 * i + k for k in range(4))
            t.extend(((a, b, d), (a, d, c)))
    band(-half, -thick, half, -thick, .01, .74, (0, -1, 0))                  # fuori
    band(half, thick, -half, thick, .74, .01, (0, 1, 0))
    band(half, -thick, half, thick, .72, .745, (1, 0, 0))
    band(-half, thick, -half, -thick, .005, .03, (-1, 0, 0))
    if K["rich"]:                                                            # la fibbia dietro la spalla: cornice di ferro e ardiglione
        wide, high, bar, at = half + .008, .022, .006, .47
        for x0, x1, z0, z1 in ((-wide, wide, at - high, at - high + bar), (-wide, wide, at + high - bar, at + high), (-wide, -wide + bar, at - high, at + high),
                               (wide - bar, wide, at - high, at + high), (-.0025, .0025, at - high, at + high)):
            y0, y1 = -thick - .006, -thick + .001
            band(x0, y0, x1, y0, .80, .95, (0, -1, 0), z0, z1, 3)
            band(x1, y0, x1, y1, .80, .85, (1, 0, 0), z0, z1, 3)
            band(x0, y1, x0, y0, .80, .85, (-1, 0, 0), z0, z1, 3)
    return make("Strap", v, t, uv, mat, n)


with tempfile.TemporaryDirectory() as folder:
    pack = sack()
    strap(strap_look(folder))
    at, aside, ahead = K["quiver"]
    for name, matrix in (("StrapTop", Matrix.Translation(K["top"])), ("Quiver", Matrix.Translation(at) @ Euler((math.radians(ahead), -math.radians(aside), 0)).to_matrix().to_4x4())):
        point = bpy.data.objects.new(name, None)
        point.matrix_world = matrix
        scene.objects.link(point)
    for o in list(bpy.data.objects):
        if o.name not in ("Pack", "Strap", "StrapTop", "Quiver"):
            bpy.data.objects.remove(o)
    bpy.context.view_layer.update()
    co = np.array([v.co for v in pack.data.vertices])
    for o in (pack, bpy.data.objects["Strap"]):
        o.data.calc_loop_triangles()
    print("STATS tris", len(pack.data.loop_triangles), "+ 2 x", len(bpy.data.objects["Strap"].data.loop_triangles), "da", co.min(0).round(3), "a", co.max(0).round(3))
    bpy.ops.export_scene.gltf(filepath=os.path.abspath(out), export_format="GLB", export_yup=True, export_tangents=False, export_image_format="JPEG", export_image_quality=88)
