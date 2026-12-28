"""Oggetti che stanno solo nello zaino (cibo, borse, materiali), da script e solo per il render dell'icona: attrezzi comuni a meats.py e
bags.py. Un modello = (posa, [(forma, colore, ruvidità o (ruvidità, metallo), angolo basso, angolo alto)]): forme a volumi (sdf.py),
colore dipinto sui vertici. Assi: X a destra, Z in alto, la camera guarda da −Y. I colori passano da `lin`, che li dimezza: le luci
dell'icona li schiariscono di circa due volte."""
import sys
from multiprocessing import get_context

import numpy as np

from sdf import F, grid, slope

_parts = []


def lin(r, g, b):
    """Colore come si vuole vedere nell'icona (sRGB 0–255) → colore del materiale."""
    c = np.array([r, g, b]) / 255
    return np.where(c < .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4).astype(F) * .5


def mix(a, b, t):
    return a + (b - a) * np.clip(t, 0, 1)[:, None]


def flat(color, p):
    return np.tile(color, (len(p), 1)).astype(F)


def piece(job):
    """Un pezzo fitto di triangoli, col colore e l'ombra degli incavi in ogni vertice."""
    from skimage.measure import marching_cubes
    i, step = job
    f, paint, rough, low, high = _parts[i]
    values, origin = grid(f, low, high, step)
    v, t, _, _ = marching_cubes(values, 0.0, spacing=(step,) * 3)
    v = (v + origin).astype(F)
    n = slope(f, v, .005)
    edge = np.clip((.03 + f(v - n * .03)) / .03 * 1.6, 0, 1)
    deep = np.clip((.03 - f(v + n * .03)) / .03 * 1.6, 0, 1)
    shade = np.zeros(len(v), F)
    for far, weight in ((.05, .4), (.12, .35), (.25, .25)):
        near = np.minimum.reduce([g[0](v + n * far) for g in _parts])
        shade += weight * np.clip((far - near) / far, 0, 1)
    color = paint(v, n, edge, deep) * (1 - .72 * np.clip(shade * 1.15, 0, 1))[:, None]
    return i, v, t[:, ::-1], np.clip(color, 0, 1), rough


def save(name, pose, made, out):
    import bpy
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for i, v, t, color, rough in made:
        me = bpy.data.meshes.new(f"{name}_{i}")
        me.from_pydata((v @ pose.T).tolist(), [], t.tolist())
        me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
        paint = me.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
        paint.data.foreach_set("color", np.hstack([color, np.ones((len(v), 1))]).astype(F).ravel())
        mat = bpy.data.materials.new(f"{name}_{i}")
        mat.use_nodes = True
        nodes = mat.node_tree.nodes
        bsdf = next(n for n in nodes if n.type == "BSDF_PRINCIPLED")
        bsdf.inputs["Roughness"].default_value, bsdf.inputs["Metallic"].default_value = rough if isinstance(rough, tuple) else (rough, 0.0)
        tone = nodes.new("ShaderNodeVertexColor")
        tone.layer_name = "Color"
        mat.node_tree.links.new(tone.outputs[0], bsdf.inputs["Base Color"])
        me.materials.append(mat)
        bpy.context.scene.collection.objects.link(bpy.data.objects.new(me.name, me))
    bpy.ops.export_scene.gltf(filepath=f"{out}/{name}.glb", export_format="GLB", export_vertex_color="MATERIAL")
    print(name, sum(len(m[2]) for m in made), "triangoli")


def run(models):
    """Da riga di comando: <cartella d'uscita> [passo] [parte del nome]."""
    global _parts
    out, step = sys.argv[1], float(sys.argv[2]) if len(sys.argv) > 2 else .006
    for name, (pose, parts) in models.items():
        if len(sys.argv) > 3 and sys.argv[3] not in name:
            continue
        _parts = parts
        with get_context("fork").Pool(4) as pool:
            made = pool.map(piece, [(i, step) for i in range(len(parts))], chunksize=1)
        save(name, np.asarray(pose()), made, out)
