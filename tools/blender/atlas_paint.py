"""Dipingere sull'atlante di un modello sapendo dove sta ogni punto nello spazio (modulo, non si lancia da solo).

Lo usano gli script di finitura (es. retouch_props.py): `texels` dice per ogni punto della texture quale faccia lo usa e a
che posizione del modello corrisponde, così una macchia si decide in metri e non in pixel. Solo numpy: gira nel Python di
Blender. I colori sono quelli dell'immagine come salvata (sRGB, 0-1), le righe vanno dal basso in alto come in Blender.
"""
import bpy
import numpy as np


def pixels_of(image: bpy.types.Image) -> np.ndarray:
    data = np.empty(image.size[0] * image.size[1] * 4, dtype=np.float32)
    image.pixels.foreach_get(data)
    return data.reshape(image.size[1], image.size[0], 4)


def store(image: bpy.types.Image, data: np.ndarray) -> None:
    image.pixels.foreach_set(np.clip(data, 0, 1).astype(np.float32).ravel())
    image.update()
    image.pack()  # senza update + pack l'export riscrive i byte originali


def color_image(material: bpy.types.Material) -> bpy.types.Image:
    shader = next(n for n in material.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    return shader.inputs["Base Color"].links[0].from_node.image


def smoothstep(a: float, b: float, x: np.ndarray) -> np.ndarray:
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def texels(mesh: bpy.types.Mesh, size: int, margin: int = 4) -> tuple:
    """(faccia, posizione) per ogni punto della texture: faccia -1 dove non c'è niente, `margin` punti di bordo in più."""
    mesh.calc_loop_triangles()
    uv = np.empty(len(mesh.loops) * 2, dtype=np.float32)
    mesh.uv_layers.active.data.foreach_get("uv", uv)
    uv = uv.reshape(-1, 2) * size - 0.5
    face = np.full((size, size), -1, dtype=np.int32)
    at = np.zeros((size, size, 3), dtype=np.float32)
    for tri in mesh.loop_triangles:
        a, b, c = uv[list(tri.loops)]
        area = (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
        if abs(area) < 1e-9:
            continue
        lo = np.maximum(np.floor(np.minimum(np.minimum(a, b), c)).astype(int) - 1, 0)
        hi = np.minimum(np.ceil(np.maximum(np.maximum(a, b), c)).astype(int) + 2, size)
        if (hi <= lo).any():
            continue
        ys, xs = np.mgrid[lo[1]:hi[1], lo[0]:hi[0]]
        w0 = ((b[0] - xs) * (c[1] - ys) - (b[1] - ys) * (c[0] - xs)) / area
        w1 = ((c[0] - xs) * (a[1] - ys) - (c[1] - ys) * (a[0] - xs)) / area
        w2 = 1 - w0 - w1
        inside = (w0 >= -0.01) & (w1 >= -0.01) & (w2 >= -0.01)
        points = [np.array(mesh.vertices[v].co[:], dtype=np.float32) for v in tri.vertices]
        spot = w0[..., None] * points[0] + w1[..., None] * points[1] + w2[..., None] * points[2]
        face[lo[1]:hi[1], lo[0]:hi[0]][inside] = tri.polygon_index
        at[lo[1]:hi[1], lo[0]:hi[0]][inside] = spot[inside]
    for _ in range(margin):     # bordo contro le giunture: ogni punto vuoto prende il vicino già pieno
        for step, axis in ((1, 0), (-1, 0), (1, 1), (-1, 1)):
            near, spot = np.roll(face, step, axis), np.roll(at, step, axis)
            grow = (face < 0) & (near >= 0)
            face[grow], at[grow] = near[grow], spot[grow]
    return face, at


def blur(values: np.ndarray, mask: np.ndarray, radius: int) -> np.ndarray:
    """Media dei vicini dentro la maschera (tre passate di finestra quadrata): fuori non conta e non entra."""
    weight = mask.astype(np.float64)
    total = values.astype(np.float64) * weight
    window = 2 * radius + 1
    for _ in range(3):
        for axis in (0, 1):
            total, weight = (_box(v, window, axis) for v in (total, weight))
    return (total / np.maximum(weight, 1e-9)).astype(np.float32)


def _box(values: np.ndarray, window: int, axis: int) -> np.ndarray:
    pad = [(0, 0), (0, 0)]
    pad[axis] = (window // 2 + 1, window // 2)
    summed = np.cumsum(np.pad(values, pad), axis=axis)
    take = lambda a, b: summed[a:b] if axis == 0 else summed[:, a:b]
    n = values.shape[axis]
    return (take(window, window + n) - take(0, n)) / window


def noise(points: np.ndarray, scale: float, seed: int, octaves: int = 1) -> np.ndarray:
    """Rumore morbido 0-1 su punti (…, 3): `scale` = quante macchie per unità."""
    total, weight = np.zeros(points.shape[:-1], dtype=np.float32), 0.0
    for octave in range(octaves):
        p = points * scale * 2 ** octave + 17.3 * (seed + octave * 7)
        cell = np.floor(p).astype(np.int64)
        f = (p - cell).astype(np.float32)
        f = f * f * (3 - 2 * f)
        value = 0.0
        for corner in np.ndindex(2, 2, 2):
            n = cell + np.array(corner)
            h = (n[..., 0] * 374761393 + n[..., 1] * 668265263 + n[..., 2] * 2147483647 + seed * 1274126177) & 0xFFFFFFFF
            h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
            h = (h ^ (h >> 16)) & 0xFFFFFF
            k = np.prod([f[..., i] if corner[i] else 1 - f[..., i] for i in range(3)], axis=0)
            value = value + k * (h / 0xFFFFFF)
        amount = 0.5 ** octave
        total += value.astype(np.float32) * amount
        weight += amount
    return total / weight
