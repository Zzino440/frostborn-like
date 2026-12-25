"""Funghi da raccogliere: porcini (base) e cappelli rossi (red), quattro o cinque su un cuscinetto di muschio. Forme tornite,
texture dipinta qui; l'alfa del colore dei vertici dice quanta neve prende il punto (wind_sway.gdshader). Più larghi e chiari
del vero: dalla camera di gioco un fungo vero è un puntino. Misure in metri, già finali (art/style-guide.md → «Misure delle piante»).

blender --background --factory-startup --python tools/blender/make_mushrooms.py -- <base|red> <uscita.glb> [--icon] [--seed 3]
--icon = due funghi senza muschio, più lisci e con la texture doppia: per render_icon.py, non per il gioco.
"""
import math
import random
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

args = sys.argv[sys.argv.index("--") + 1:]
KIND, OUT = args[:2]
ICON = "--icon" in args
SEED = int(args[args.index("--seed") + 1]) if "--seed" in args else 3
TEX = 1024 if ICON else 512
SMOOTH = 3 if ICON else 1        # quante volte più lati e anelli

# riquadri dell'atlante (centro e raggio in UV, v dal basso)
CAP, UNDER, MOSS, R = (0.25, 0.75), (0.75, 0.75), (0.75, 0.25), 0.235
STEM = (0.02, 0.02, 0.46, 0.46)  # u, v, larghezza, altezza
WART = (0.51, 0.51)

# profili (raggio, altezza) dal centro del cappello al bordo, poi sotto
LOOK = {
    "base": dict(cap=[(0, 1), (0.42, 0.94), (0.76, 0.72), (0.96, 0.38), (1, 0.12), (0.93, -0.04)], under=[(0.6, 0.0), (0.2, 0.1)],
                 stem=[(0, 1.2), (0.22, 1.35), (0.55, 1.05), (1, 0.8)]),
    "red": dict(cap=[(0, 1), (0.38, 0.93), (0.7, 0.7), (0.92, 0.36), (1, 0.04), (0.96, -0.06)], under=[(0.55, 0.1), (0.16, 0.24)],
                stem=[(0, 1.55), (0.14, 1.5), (0.3, 1.0), (1, 0.78)]),
}[KIND]
SNOW = 0.55                      # i cappelli ne tengono metà: anche nella neve si vedono e si raccolgono
# x, y, altezza, raggio e spessore del cappello, raggio del gambo, verso e quanto pende (gradi)
GROUP = {
    "base": [(0.02, 0.04, 0.25, 0.115, 0.078, 0.036, 60, 5), (-0.15, -0.03, 0.165, 0.088, 0.062, 0.03, 200, 16),
             (0.14, -0.08, 0.145, 0.078, 0.056, 0.028, 320, 17), (-0.02, -0.155, 0.085, 0.052, 0.046, 0.022, 265, 14),
             (0.17, 0.1, 0.1, 0.055, 0.046, 0.022, 30, 18)],
    "red": [(-0.02, 0.05, 0.27, 0.12, 0.07, 0.023, 110, 4), (0.15, -0.02, 0.18, 0.086, 0.064, 0.019, 340, 13),
            (-0.15, -0.06, 0.13, 0.062, 0.062, 0.017, 215, 14), (0.03, -0.15, 0.075, 0.04, 0.05, 0.015, 280, 10)],
}[KIND]
if ICON:
    GROUP = {"base": [(-0.045, 0.03, 0.2, 0.108, 0.082, 0.04, 150, 6), (0.105, -0.05, 0.125, 0.074, 0.06, 0.031, 330, 15)],
             "red": [(-0.045, 0.03, 0.225, 0.115, 0.076, 0.025, 150, 5), (0.1, -0.05, 0.135, 0.07, 0.062, 0.02, 330, 14)]}[KIND]


# --- texture ----------------------------------------------------------------
rng = np.random.default_rng(SEED)


def noise(u, v, cells, octaves=4):
    """rumore a valori, che si ripete in u (0–1) ogni giro: serve agli angoli"""
    out, amp, total = 0.0, 1.0, 0.0
    cu, cv = cells
    for _ in range(octaves):
        grid = rng.random((cv + 2, cu))
        x, y = (u % 1.0) * cu, np.clip(v, 0, 1) * cv
        x0, y0 = np.floor(x).astype(int), np.floor(y).astype(int)
        fx, fy = x - x0, y - y0
        fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
        a = grid[y0, x0 % cu] * (1 - fx) + grid[y0, (x0 + 1) % cu] * fx
        b = grid[y0 + 1, x0 % cu] * (1 - fx) + grid[y0 + 1, (x0 + 1) % cu] * fx
        out, total = out + amp * (a * (1 - fy) + b * fy), total + amp
        amp, cu, cv = amp * 0.55, cu * 2, cv * 2
    return out / total


def rgb(*c):
    return np.array(c, float) / 255.0


def mix(a, b, t):
    t = np.clip(t, 0, 1)[..., None]
    return a * (1 - t) + b * t


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def paint():
    y, x = (np.mgrid[0:TEX, 0:TEX] + 0.5) / TEX      # riga 0 in basso, come i pixel di Blender
    img = np.zeros((TEX, TEX, 3))

    # cappello, dall'alto
    r, a = np.hypot(x - CAP[0], y - CAP[1]) / R, np.arctan2(y - CAP[1], x - CAP[0]) / (2 * math.pi) + 0.5
    blot, fine, ray = noise(a, r / 1.6, (5, 4)), noise(a, r / 1.6, (28, 20), 3), noise(a, r * 0.15, (46, 1), 3)
    if KIND == "base":
        c = mix(rgb(96, 57, 35), rgb(150, 101, 66), step(0.15, 0.95, r + (blot - 0.5) * 0.7))
        c = mix(c, rgb(70, 39, 24), step(0.62, 0.8, blot) * 0.45)
        c = c * (0.86 + 0.28 * fine + 0.14 * (ray - 0.5))[..., None]
        for _ in range(7):                            # la pelle che si spacca, chiara
            a0, r0, long = rng.random(), rng.uniform(0.5, 0.75), rng.uniform(0.14, 0.26)
            off = np.abs((a - a0 + 0.5 + (noise(a, r, (9, 9), 2) - 0.5) * 0.03) % 1.0 - 0.5) * 2 * math.pi * r
            along = np.clip(1 - np.abs(r - r0 - long / 2) / (long / 2), 0, 1)
            c = mix(c, rgb(214, 190, 150), step(0.0, 0.012, 0.022 * np.sqrt(along) - off) * 0.9)
        c = mix(c, rgb(206, 176, 134), step(0.93, 1.0, r) * 0.85)
    else:
        c = mix(rgb(158, 22, 14), rgb(196, 46, 22), step(0.2, 1.0, r + (blot - 0.5) * 0.6))
        c = c * (0.86 + 0.24 * fine + 0.2 * (ray - 0.5) * r)[..., None]
        for _ in range(26):                           # scagliette piatte fra le verruche vere
            a0, r0, s = rng.random() * 2 * math.pi, math.sqrt(rng.uniform(0.02, 0.95)), rng.uniform(0.014, 0.034)
            d = np.hypot((x - CAP[0]) / R + math.cos(a0) * r0, (y - CAP[1]) / R + math.sin(a0) * r0)
            c = mix(c, rgb(232, 222, 198), step(0.0, 0.012, s - d + (fine - 0.5) * 0.02))
        c = mix(c, rgb(222, 150, 96), step(0.96, 1.0, r) * 0.6)
    img[:] = c

    # sotto il cappello: pori nei porcini, lamelle nei rossi
    q = (x >= 0.5) & (y >= 0.5)
    r, a = np.hypot(x - UNDER[0], y - UNDER[1]) / R, np.arctan2(y - UNDER[1], x - UNDER[0]) / (2 * math.pi) + 0.5
    if KIND == "base":
        c = mix(rgb(196, 178, 122), rgb(222, 206, 160), step(0.3, 1.0, r)) * (0.8 + 0.4 * noise(a, r / 1.6, (90, 60), 2))[..., None]
    else:
        gill = 0.5 + 0.5 * np.cos(a * 2 * math.pi * 44)
        c = mix(rgb(150, 138, 116), rgb(234, 226, 206), gill * 0.75 + 0.25 * step(0.8, 1.0, r))
    img[q] = (c * (0.62 + 0.38 * step(0.2, 0.95, r))[..., None])[q]

    # gambo: u giro, v altezza
    q = (x < 0.5) & (y < 0.5)
    u, v = (x - STEM[0]) / STEM[2], (y - STEM[1]) / STEM[3]
    streak, blot, net = noise(u, v, (26, 2), 3), noise(u, v, (6, 5)), noise(u, v, (22, 26), 2)
    c = mix(rgb(222, 208, 178), rgb(178, 150, 112), step(0.45, 0.85, streak) * 0.6) if KIND == "base" else \
        mix(rgb(236, 230, 214), rgb(204, 192, 166), step(0.5, 0.9, streak) * 0.6)
    if KIND == "base":
        c = mix(c, rgb(134, 98, 66), step(0.66, 0.74, net) * step(0.25, 0.7, v) * 0.5)
    else:
        c = mix(c, rgb(172, 154, 118), (step(0.4, 0.9, np.cos(v * 2 * math.pi * 11 + blot * 4)) * step(0.4, 0.05, v)) * 0.6)
    c = mix(c, rgb(84, 66, 42), step(0.24, 0.0, v + (blot - 0.5) * 0.22) * 0.8)       # terra al piede
    img[q] = (c * (0.9 + 0.2 * blot)[..., None])[q]

    # muschio: verde spento, terra e aghi verso l'orlo
    q = (x >= 0.5) & (y < 0.5)
    r = np.hypot(x - MOSS[0], y - MOSS[1]) / R
    mx, my = (x - 0.5) * 2, y * 2
    lump, tuft = noise(mx, my, (9, 9), 3), noise(mx, my, (52, 52), 2)
    c = mix(rgb(40, 47, 25), rgb(94, 101, 50), step(0.2, 0.8, lump * 0.55 + tuft * 0.45))
    c = mix(c, rgb(66, 53, 44) * (0.6 + 0.7 * tuft)[..., None], step(0.42, 0.72, r + (lump - 0.5) * 0.7))
    for _ in range(46):                               # aghi caduti
        px, py, t, long = rng.uniform(0.52, 0.98), rng.uniform(0.02, 0.48), rng.uniform(0, math.pi), rng.uniform(0.018, 0.034)
        dx, dy = x - px, y - py
        along, across = dx * math.cos(t) + dy * math.sin(t), np.abs(-dx * math.sin(t) + dy * math.cos(t))
        c = mix(c, rgb(146, 98, 58), step(0.0022, 0.0008, across) * (np.abs(along) < long) * 0.8)
    img[q] = c[q]

    # bianco delle verruche e dell'anello
    q = (np.abs(x - WART[0] - 0.015) < 0.05) & (np.abs(y - WART[1] - 0.015) < 0.05) & (np.hypot(x - UNDER[0], y - UNDER[1]) > R) \
        & (np.hypot(x - CAP[0], y - CAP[1]) > R) & (x > 0.485) & (y > 0.485)
    img[q] = rgb(238, 230, 208)
    return np.clip(img, 0, 1)


# --- forme --------------------------------------------------------------------
bm = bmesh.new()
uv = bm.loops.layers.uv.new("UVMap")
tint = bm.verts.layers.float_color.new("Color")
rnd = random.Random(SEED)


def vert(p, snow=1.0):
    v = bm.verts.new(p)
    v[tint] = (1.0, 1.0, 1.0, snow)
    return v


def face(verts, uvs):
    f = bm.faces.new(verts)
    f.smooth = True
    for loop, c in zip(f.loops, uvs):
        loop[uv].uv = c


def dense(profile, times):
    """profilo con più punti, ammorbidito (solo icona)"""
    if times == 1:
        return profile
    out = []
    for i in range(len(profile) - 1):
        p = [Vector(profile[min(max(i + k, 0), len(profile) - 1)]) for k in (-1, 0, 1, 2)]
        for s in range(times):
            t = s / times
            out.append(tuple(0.5 * (2 * p[1] + (p[2] - p[0]) * t + (2 * p[0] - 5 * p[1] + 4 * p[2] - p[3]) * t * t
                                    + (3 * p[1] - p[0] - 3 * p[2] + p[3]) * t ** 3)))
    return out + [profile[-1]]


def on_disc(center, r, a):
    return (center[0] + R * r * math.cos(a), center[1] + R * r * math.sin(a))


def mushroom(x, y, height, cap_r, cap_h, stem_r, toward, lean):
    sides = (12 if cap_r > 0.08 else 10 if cap_r > 0.055 else 8) * SMOOTH
    foot = Vector((x, y, 0.0 if ICON else moss_at(x, y) - 0.012))
    out = Vector((math.cos(math.radians(toward)), math.sin(math.radians(toward)), 0))
    lean = math.radians(lean)
    top = foot + out * math.sin(lean) * height + Vector((0, 0, math.cos(lean) * height - cap_h * 0.8))
    bend = foot + (top - foot) * 0.55 - out * height * 0.05        # esce dritto e poi si piega
    axis = lambda t: foot * (1 - t) ** 2 + bend * 2 * t * (1 - t) + top * t * t

    # gambo
    n = 8 * SMOOTH
    rings = []
    stem = dense(LOOK["stem"], SMOOTH)
    for t, w in stem:
        c = axis(t)
        rings.append([vert(c + Vector((math.cos(k * 2 * math.pi / n), math.sin(k * 2 * math.pi / n), 0)) * stem_r * w) for k in range(n)])
    for (t0, _), (t1, _), a, b in zip(stem, stem[1:], rings, rings[1:]):
        for k in range(n):
            u0, u1 = STEM[0] + STEM[2] * k / n, STEM[0] + STEM[2] * (k + 1) / n
            v0, v1 = STEM[1] + STEM[3] * t0, STEM[1] + STEM[3] * t1
            face((a[k], a[(k + 1) % n], b[(k + 1) % n], b[k]), ((u0, v0), (u1, v0), (u1, v1), (u0, v1)))
    if KIND == "red" and cap_r > 0.055:                              # l'anello
        c, c1 = axis(0.74), axis(0.6)
        a = [vert(c + Vector((math.cos(k * 2 * math.pi / n), math.sin(k * 2 * math.pi / n), 0)) * stem_r * 0.86) for k in range(n)]
        b = [vert(c1 + Vector((math.cos(k * 2 * math.pi / n), math.sin(k * 2 * math.pi / n), 0)) * stem_r * (1.75 + 0.2 * math.sin(k * 2.1)))
             for k in range(n)]
        for k in range(n):
            face((b[k], b[(k + 1) % n], a[(k + 1) % n], a[k]), (WART, (WART[0] + .02, WART[1]), (WART[0] + .02, WART[1] + .02), (WART[0], WART[1] + .02)))

    # cappello: girato come pende il gambo
    turn = Matrix.Rotation(lean * 1.25, 3, Vector((0, 0, 1)).cross(out))
    p1, p2, spin = rnd.uniform(0, 6.28), rnd.uniform(0, 6.28), rnd.uniform(0, 6.28)

    def at(r, z, a):
        wide = 1 + 0.045 * math.sin(2 * a + p1) + 0.03 * math.sin(3 * a + p2)
        wave = 0.07 * math.sin(3 * a + p1) * r ** 3
        return top + turn @ Vector((math.cos(a) * r * wide * cap_r, math.sin(a) * r * wide * cap_r, (z + wave) * cap_h))

    cap = dense(LOOK["cap"], SMOOTH)
    lengths = [0.0]
    for (r0, z0), (r1, z1) in zip(cap, cap[1:]):
        lengths.append(lengths[-1] + math.hypot((r1 - r0) * cap_r, (z1 - z0) * cap_h))
    ang = [k * 2 * math.pi / sides for k in range(sides)]
    center = vert(at(0, 1, 0), SNOW)
    before, d0 = None, 0.0
    for (r, z), d in list(zip(cap, lengths))[1:]:
        ring, d = [vert(at(r, z, a), SNOW) for a in ang], d / lengths[-1]
        for k in range(sides):
            j = (k + 1) % sides
            a, b = ang[k] + spin, ang[k] + spin + 2 * math.pi / sides
            if before is None:
                face((center, ring[k], ring[j]), (CAP, on_disc(CAP, d, a), on_disc(CAP, d, b)))
            else:
                face((before[k], ring[k], ring[j], before[j]),
                     (on_disc(CAP, d0, a), on_disc(CAP, d, a), on_disc(CAP, d, b), on_disc(CAP, d0, b)))
        before, d0 = ring, d
    r0 = cap[-1][0]
    before = [vert(v.co) for v in before]                    # orlo netto fra sopra e sotto
    for r, z in dense(LOOK["under"], SMOOTH):
        ring = [vert(at(r, z, a)) for a in ang]
        for k in range(sides):
            j = (k + 1) % sides
            a, b = ang[k], ang[k] + 2 * math.pi / sides
            face((before[k], ring[k], ring[j], before[j]),
                 (on_disc(UNDER, r0, a), on_disc(UNDER, r, a), on_disc(UNDER, r, b), on_disc(UNDER, r0, b)))
        before, r0 = ring, r

    # verruche in rilievo, a spirale
    if KIND == "red":
        count = 15 if cap_r > 0.1 else 10 if cap_r > 0.055 else 6
        for i in range(count):
            r = math.sqrt((i + 0.35) / count) * 0.9
            a = i * 2.39996 + p1 + rnd.uniform(-0.2, 0.2)
            low = next(k for k in range(1, len(cap)) if cap[k][0] >= r)
            (ra, za), (rb, zb) = cap[low - 1], cap[low]
            z = za + (zb - za) * (r - ra) / (rb - ra)
            c = at(r, z, a)
            up = (at(r, z, a + 0.05) - c).cross(at(ra, za, a) - at(rb, zb, a)).normalized()
            if up.dot(turn @ Vector((0, 0, 1))) < 0:
                up = -up
            side = up.orthogonal().normalized()
            size = cap_r * rnd.uniform(0.1, 0.17) * (1.1 - 0.4 * r)
            m = 5 * (2 if ICON else 1)
            spin_w = rnd.uniform(0, 6.28)
            around = [side * math.cos(spin_w + k * 2 * math.pi / m) + up.cross(side) * math.sin(spin_w + k * 2 * math.pi / m) for k in range(m)]
            low_ring = [vert(c - up * size * 0.2 + d * size * rnd.uniform(0.85, 1.15)) for d in around]
            tip = vert(c + up * size * 0.62)
            for k in range(m):
                face((low_ring[k], low_ring[(k + 1) % m], tip), (WART, (WART[0] + .02, WART[1]), (WART[0] + .01, WART[1] + .02)))


def moss_edge(a):
    return 0.29 * (1 + 0.12 * math.sin(2 * a + 0.6) + 0.1 * math.sin(3 * a + 2.1) + 0.07 * math.sin(5 * a))


def moss_at(x, y):
    r = math.hypot(x, y) / moss_edge(math.atan2(y, x))
    return 0.03 * max(0.0, 1 - r) ** 0.8 + 0.01 * math.sin(x * 31 + 1) * math.cos(y * 27) * max(0.0, 1 - r)


def moss():
    sides, rings = 14, [0.36, 0.7, 1.0]
    center = vert((0, 0, moss_at(0, 0)))
    before = None
    for r in rings:
        ring = []
        for k in range(sides):
            a = (k + (0.5 if r == 0.7 else 0)) * 2 * math.pi / sides
            d = moss_edge(a) * r * rnd.uniform(0.96, 1.04)
            x, y = math.cos(a) * d, math.sin(a) * d
            ring.append((vert((x, y, moss_at(x, y) if r < 1 else -0.035)), (MOSS[0] + x / 0.33 * R, MOSS[1] + y / 0.33 * R)))
        for k in range(sides):
            a, b = ring[k], ring[(k + 1) % sides]
            if before is None:
                face((center, a[0], b[0]), (MOSS, a[1], b[1]))
            else:
                c, d = before[k], before[(k + 1) % sides]
                face((c[0], a[0], b[0], d[0]), (c[1], a[1], b[1], d[1]))
        before = ring


bpy.ops.wm.read_factory_settings(use_empty=True)
if not ICON:
    moss()
for spec in GROUP:
    mushroom(*spec)

mesh = bpy.data.meshes.new(f"mushroom_{KIND}")
bm.to_mesh(mesh)
tris = sum(len(f.verts) - 2 for f in bm.faces)
bm.free()
obj = bpy.data.objects.new("Mushroom", mesh)
bpy.context.scene.collection.objects.link(obj)
mesh.color_attributes.render_color_index = 0        # è questo che esporta «ACTIVE»

pixels = np.ones((TEX, TEX, 4), np.float32)
pixels[..., :3] = paint()
image = bpy.data.images.new(f"mushroom_{KIND}_color", TEX, TEX)
image.pixels.foreach_set(pixels.ravel())
image.file_format = "PNG"
image.pack()
mat = bpy.data.materials.new(f"mushroom_{KIND}")
mat.use_nodes = True
nt = mat.node_tree
bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
bsdf.inputs["Roughness"].default_value = 0.55 if ICON else 0.72
bsdf.inputs["Metallic"].default_value = 0.0
tex = nt.nodes.new("ShaderNodeTexImage")
tex.image = image
nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
mesh.materials.append(mat)
bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", export_apply=True, export_vertex_color="ACTIVE", export_all_vertex_colors=False)
print(f"MUSHROOM {KIND}: {tris} tris, {len(GROUP)} funghi, texture {TEX}")
