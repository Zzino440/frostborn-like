"""Cure per le icone: le bende (rotoli di striscia di lino, col tessuto dipinto da qui) e la pozione di gelo (boccetta col cristallo che si
scioglie). Solo per il render dell'icona (render_icon.py --prop): nel gioco stanno nello zaino e non hanno un modello.
blender --background --factory-startup --python tools/blender/make_cures.py -- <cartella d'uscita>"""
import math
import random
import sys

import bmesh
import bpy
import numpy as np

out = sys.argv[sys.argv.index("--") + 1]
LINEN = (0.47, 0.405, 0.31)
RED = (0.2, 0.016, 0.011)        # stoffa tinta di robbia
WAIST = 0.44                     # altezza del laccio sul rotolo
T = 13                           # pixel per filo della trama


def clear():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def save(name):
    bpy.ops.export_scene.gltf(filepath="%s/%s.glb" % (out, name), export_apply=True)


def material(name, color, rough, metal=0.0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    node = shader(mat)
    node.inputs["Base Color"].default_value = (*color, 1)
    node.inputs["Metallic"].default_value = metal
    node.inputs["Roughness"].default_value = rough
    return mat


def shader(mat):
    return next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")


def mesh(name, points, faces, mat, uvs=None):
    data = bpy.data.meshes.new(name)
    data.from_pydata(points, [], faces)
    if uvs:
        layer = data.uv_layers.new(name="UVMap")
        for loop in data.loops:
            layer.data[loop.index].uv = uvs[loop.vertex_index]
    data.materials.append(mat)
    for poly in data.polygons:
        poly.use_smooth = True
    obj = bpy.data.objects.new(name, data)
    bpy.context.scene.collection.objects.link(obj)
    return obj


# --- lino -----------------------------------------------------------------------------------------------------------------

def blur(a, n):
    for axis in (0, 1):
        a = sum(np.roll(a, k, axis) for k in range(-n, n + 1)) / (2 * n + 1)
    return a


def linen(base):
    """Striscia di lino grezzo: u lungo la striscia (si ripete), v da un bordo all'altro. Fili più grossi e più sottili, macchie scure
    di chi l'ha già usata, bordi sporchi. Colore e rilievo."""
    w, h, rnd = 2048, 512, np.random.default_rng(7)
    y, x = np.mgrid[0:h, 0:w]
    warp = rnd.uniform(0.6, 1.0, w // T + 1).repeat(T)[None, :w]
    weft = rnd.uniform(0.6, 1.0, h // T + 1).repeat(T)[:h, None]
    over = ((x // T + y // T) % 2).astype(float)
    round_x, round_y = np.sin(np.pi * ((x % T) + 0.5) / T), np.sin(np.pi * ((y % T) + 0.5) / T)
    height = np.where(over > 0, round_x * (0.7 + 0.3 * round_y) * warp, round_y * (0.7 + 0.3 * round_x) * weft)
    tone = 0.42 + 0.58 * height + 0.08 * (rnd.random((h, w)) - 0.5)
    patches = blur(rnd.random((h, w)), 40)
    patches = (patches - patches.min()) / (patches.max() - patches.min())
    color = np.array(base)[None, None] * tone[..., None]
    color *= (1 - 0.5 * patches[..., None] ** 1.5 * np.array([0.7, 0.9, 1.15]))
    v = np.abs((y + 0.5) / h - 0.5) * 2
    edge = np.clip((v - 0.86) / 0.14, 0, 1)
    color *= 1 - 0.62 * edge[..., None]
    dx, dy = np.roll(height, -1, 1) - np.roll(height, 1, 1), np.roll(height, -1, 0) - np.roll(height, 1, 0)
    normal = np.dstack([-dx * 1.6, -dy * 1.6, np.ones((h, w))])
    normal = normal / np.linalg.norm(normal, axis=2, keepdims=True) * 0.5 + 0.5
    return color, normal


def image(name, pixels, data=False):
    h, w = pixels.shape[:2]
    img = bpy.data.images.new(name, w, h, is_data=data)
    if not data:                 # i colori qui sono lineari, l'immagine è sRGB
        pixels = np.where(pixels <= 0.0031308, pixels * 12.92, 1.055 * np.clip(pixels, 0, None) ** (1 / 2.4) - 0.055)
    full = np.ones((h, w, 4), np.float32)
    full[..., :3] = np.clip(pixels, 0, 1)
    img.pixels.foreach_set(full.ravel())
    img.filepath_raw, img.file_format = "%s/%s.png" % (out, name), "PNG"
    img.save()
    return img


def cloth(name, base):
    mat = material(name, (1, 1, 1), 0.95)
    color, normal = linen(base)
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    a, b, bump = nodes.new("ShaderNodeTexImage"), nodes.new("ShaderNodeTexImage"), nodes.new("ShaderNodeNormalMap")
    a.image, b.image = image(name + "_color", color), image(name + "_normal", normal, True)
    links.new(a.outputs["Color"], shader(mat).inputs["Base Color"])
    links.new(b.outputs["Color"], bump.inputs["Color"])
    links.new(bump.outputs["Normal"], shader(mat).inputs["Normal"])
    return mat


def torn(length, rnd, deep, step=0.05):
    """Quanto manca di bordo lungo la striscia: strappato a mano, tacche a punta ogni tanto e un orlo che non è mai dritto."""
    line = np.zeros(len(length))
    at = 0.0
    while at < length[-1]:
        wide, cut = step * rnd.uniform(0.35, 1.5), deep * rnd.random() ** 3
        line = np.maximum(line, cut * np.clip(1 - np.abs(length - at) / wide, 0, 1))
        at += step * rnd.uniform(0.5, 1.6)
    return line + deep * 0.1 * np.array([rnd.random() for _ in length])


def strip(name, path, width, thick, mat, seed=0, scale=1.0, across=(0, 1, 0), deep=0.05, waves=0.006, narrow=None):
    """Striscia di tessuto con lo spessore: `path` = punti del centro (la direzione dello spessore viene dal percorso), `width` lungo
    `across`. I bordi sono strappati (`deep`), la stoffa fa grinze (`waves`), `narrow` = quota di larghezza punto per punto."""
    rnd = random.Random(seed)
    path, across = np.array(path, float), np.array(across, float)
    along = np.gradient(path, axis=0)
    along /= np.linalg.norm(along, axis=1, keepdims=True)
    up = np.cross(along, across)
    up /= np.linalg.norm(up, axis=1, keepdims=True)
    length = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))])
    edges = [torn(length, rnd, deep), torn(length, rnd, deep)]
    drift = [(rnd.uniform(1.5, 4.0), rnd.uniform(0, 6.28), rnd.uniform(0.004, 0.014)) for _ in range(4)]
    folds = [(rnd.uniform(4, 13), rnd.uniform(-9, 9), rnd.uniform(0, 6.28), rnd.uniform(0.3, 1.0)) for _ in range(6)]
    cuts = np.concatenate([[-1.0], np.linspace(-0.97, 0.97, 13), [1.0]])
    ring, points, uvs, faces = len(cuts) * 2, [], [], []
    for k in range(len(path)):
        shift = sum(s * math.sin(f * length[k] + p) for f, p, s in drift)
        half = width / 2 * (narrow[k] if narrow is not None else 1.0)
        low, high = -half + edges[0][k], half - edges[1][k]
        for side in (1, -1):
            for c in cuts if side > 0 else cuts[::-1]:
                y = low + (high - low) * (c + 1) / 2
                fold = waves * sum(s * math.sin(f * length[k] + g * y + p) for f, g, p, s in folds)
                points.append(path[k] + across * (y + shift) + up[k] * (side * thick / 2 * (0.4 if abs(c) == 1.0 else 1.0) + fold))
                uvs.append((length[k] * scale, 0.5 + y / width * 0.985))
    for k in range(len(path) - 1):
        for i in range(ring):
            j = (i + 1) % ring
            faces.append((k * ring + i, k * ring + j, (k + 1) * ring + j, (k + 1) * ring + i))
    faces += [tuple(range(ring))[::-1], tuple((len(path) - 1) * ring + i for i in range(ring))]
    return mesh(name, [tuple(p) for p in points], faces, mat, uvs)


def thread(points, radius, mat, name="Thread"):
    curve = bpy.data.curves.new(name, "CURVE")
    curve.dimensions, curve.bevel_depth, curve.bevel_resolution = "3D", radius, 2
    line = curve.splines.new("NURBS")
    line.points.add(len(points) - 1)
    for point, at in zip(line.points, points):
        point.co = (*at, 1)
    line.use_endpoint_u, line.order_u = True, 3
    curve.materials.append(mat)
    bpy.context.scene.collection.objects.link(bpy.data.objects.new(name, curve))


def oval(a):
    """Un rotolo fatto a mano non è tondo."""
    return 1 + 0.07 * math.cos(2 * a + 0.5) + 0.03 * math.cos(3 * a + 1.9)


def spiral(center, inner, outer, turns, start, each=70):
    """Dal cuore verso fuori, nel piano XZ; finisce all'angolo `start`."""
    line = []
    for k in range(int(turns * each) + 1):
        t = k / int(turns * each)
        a = start - (1 - t) * turns * 2 * math.pi
        r = (inner + (outer - inner) * t) * (1 + (oval(a) - 1) * t)
        line.append((center[0] + r * math.cos(a), center[1], center[2] + r * math.sin(a)))
    return line


def smooth(points, each=8):
    """Curva morbida per i punti dati (Catmull-Rom)."""
    p = np.array([points[0]] + list(points) + [points[-1]], float)
    out_ = []
    for i in range(1, len(p) - 2):
        for t in np.linspace(0, 1, each, endpoint=False):
            out_.append(0.5 * (2 * p[i] + (p[i + 1] - p[i - 1]) * t + (2 * p[i - 1] - 5 * p[i] + 4 * p[i + 1] - p[i + 2]) * t ** 2 + (3 * p[i] - p[i - 1] - 3 * p[i + 1] + p[i + 2]) * t ** 3))
    return [tuple(v) for v in out_] + [tuple(p[-2])]


def bandage():
    """Un rotolo di lino in piedi, irregolare e coi bordi strappati, stretto in vita da una striscia rossa annodata davanti."""
    clear()
    lino, red = cloth("linen", LINEN), cloth("tie", RED)
    r, tall = 0.3, 0.92
    flat = [(x, z, tall / 2) for x, _, z in spiral((0, 0, 0), 0.03, r, 5.2, -1.9)]
    strip("Roll", flat, tall, 0.036, lino, seed=2, scale=0.45, across=(0, 0, 1), deep=0.05, waves=0.003)
    tight = 1 - 0.13 + 0.05 * WAIST / tall
    ring = [((r * oval(a) * tight + 0.026) * math.cos(a), (r * oval(a) * tight + 0.026) * math.sin(a), WAIST + 0.012 * math.sin(a * 2)) for a in np.linspace(-1.35, 2 * math.pi - 1.1, 90)]
    strip("Tie", ring, 0.13, 0.02, red, seed=6, scale=1.2, across=(0, 0, 1), deep=0.02, waves=0.004)
    front = np.array([(r * oval(-1.22) * tight + 0.04) * math.cos(-1.22), (r * oval(-1.22) * tight + 0.04) * math.sin(-1.22), WAIST])
    away, along = np.array([math.cos(-1.22), math.sin(-1.22), 0]), np.array([-math.sin(-1.22), math.cos(-1.22), 0])
    bpy.ops.mesh.primitive_uv_sphere_add(radius=0.062, location=tuple(front + away * 0.02), segments=20, ring_count=12)
    knot = bpy.context.object
    knot.scale, knot.rotation_euler.z = (0.8, 1.1, 1.0), -1.22
    knot.data.materials.append(red)
    for poly in knot.data.polygons:
        poly.use_smooth = True
    for turn, far, down in ((-1, 0.17, 0.3), (1, 0.12, 0.36)):
        end = smooth([tuple(front + away * 0.03), tuple(front + away * 0.09 + along * turn * far * 0.4 + np.array([0, 0, 0.01])), tuple(front + away * 0.11 + along * turn * far * 0.8 - np.array([0, 0, down * 0.45])),
                tuple(front + away * 0.11 + along * turn * far - np.array([0, 0, down]))], 12)
        strip("End", end, 0.1, 0.018, red, seed=20 + turn, scale=1.2, across=tuple(along * 0.93 + np.array([0, 0, 0.36 * turn])), deep=0.03, waves=0.003)
    for obj in bpy.context.scene.objects:                  # stretto in vita, slargato in cima e in fondo
        if obj.name.startswith("Roll"):
            for v in obj.data.vertices:
                k = 1 - 0.13 * math.exp(-((v.co.z - WAIST) / 0.13) ** 2) + 0.05 * (v.co.z / tall)
                v.co.x, v.co.y = v.co.x * k, v.co.y * k
    save("con_bandage_base")


# --- pozione ---------------------------------------------------------------------------------------------------------------

def lathe(name, profile, mat, sides=40, at=(0, 0, 0)):
    """Solido di rivoluzione da (raggio, z)."""
    mesh = bpy.data.meshes.new(name)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    bm = bmesh.new()
    rings = [[bm.verts.new((r * math.cos(2 * math.pi * k / sides), r * math.sin(2 * math.pi * k / sides), z))
              for k in range(sides)] for r, z in profile]
    for a, b in zip(rings, rings[1:]):
        for k in range(sides):
            bm.faces.new((a[k], a[(k + 1) % sides], b[(k + 1) % sides], b[k]))
    bm.faces.new(reversed(rings[0]))
    bm.faces.new(rings[-1])
    for f in bm.faces:
        f.smooth = len(f.verts) == 4
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    mesh.materials.append(mat)
    obj.location = at
    return obj


def tube(name, path, radii, mat, sides=32, closed_end=True):
    """Tubo che segue i punti di `path` (nel piano XZ), raggio per punto."""
    mesh = bpy.data.meshes.new(name)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    bm = bmesh.new()
    rings = []
    for i, ((x, z), r) in enumerate(zip(path, radii)):
        (x0, z0), (x1, z1) = path[max(i - 1, 0)], path[min(i + 1, len(path) - 1)]
        long = math.hypot(x1 - x0, z1 - z0)
        nx, nz = -(z1 - z0) / long, (x1 - x0) / long
        rings.append([bm.verts.new((x + nx * r * math.cos(t), r * math.sin(t), z + nz * r * math.cos(t)))
                      for t in [2 * math.pi * k / sides for k in range(sides)]])
    for a, b in zip(rings, rings[1:]):
        for k in range(sides):
            bm.faces.new((a[k], a[(k + 1) % sides], b[(k + 1) % sides], b[k]))
    if closed_end:
        bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for f in bm.faces:
        f.smooth = len(f.verts) == 4
    bm.to_mesh(mesh)
    bm.free()
    mesh.materials.append(mat)
    return obj


def potion():
    """Boccetta panciuta di vetro scuro: il liquido azzurro con le punte del cristallo, tappo di sughero e laccio al collo."""
    clear()
    glass, liquid = material("glass", (0.09, 0.17, 0.19), 0.07), material("liquid", (0.015, 0.13, 0.24), 0.08)
    shader(liquid).inputs["Emission Color"].default_value = (0.03, 0.3, 0.5, 1)
    shader(liquid).inputs["Emission Strength"].default_value = 0.28
    lathe("Flask", [(0.2, 0.0), (0.3, 0.03), (0.37, 0.14), (0.385, 0.27), (0.36, 0.39)], liquid)
    lathe("Shoulder", [(0.36, 0.39), (0.3, 0.5), (0.19, 0.59), (0.125, 0.66), (0.115, 0.8), (0.12, 0.84), (0.165, 0.86), (0.165, 0.91), (0.12, 0.925)], glass)
    lathe("Line", [(0.355, 0.386), (0.366, 0.39), (0.364, 0.4), (0.35, 0.404)], material("line", (0.2, 0.5, 0.62), 0.15))
    lathe("Cork", [(0.11, 0.9), (0.118, 1.02), (0.105, 1.045), (0.02, 1.05)], material("cork", (0.27, 0.15, 0.07), 0.9))
    cord = material("cord", (0.11, 0.05, 0.022), 0.75)
    for z in (0.69, 0.735):
        bpy.ops.mesh.primitive_torus_add(major_radius=0.128, minor_radius=0.022, location=(0, 0, z), rotation=(0.05, 0.03, 0))
        bpy.context.object.data.materials.append(cord)
        for poly in bpy.context.object.data.polygons:
            poly.use_smooth = True
    tube("End", [(0.12, 0.72), (0.2, 0.66), (0.24, 0.55), (0.25, 0.46)], [0.018, 0.017, 0.016, 0.02], cord, 12)
    ice = material("ice", (0.5, 0.78, 0.88), 0.12)
    for turn, z, size, tilt in ((0.22, 0.2, 0.075, 0.3), (0.5, 0.235, 0.1, -0.1), (0.8, 0.19, 0.07, -0.45)):   # il cristallo che si scioglie: tre punte, appena sotto il vetro
        bpy.ops.mesh.primitive_cone_add(vertices=6, radius1=size * 0.42, radius2=0.0, depth=size * 2.1, location=(0.372 * math.sin(turn), -0.372 * math.cos(turn), z), rotation=(0.04, tilt, turn))
        bpy.context.object.data.materials.append(ice)
    save("con_potion_frost")


if __name__ == "__main__":
    bandage()
    potion()
