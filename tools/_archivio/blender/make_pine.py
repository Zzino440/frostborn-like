"""Pino low-poly costruito da script (al posto di TRELLIS, che spezza i palchi di aghi in schegge).

Uso (Blender headless):
  blender.exe --background --factory-startup --python tools/blender/make_pine.py -- <out.glb> [--preset base|sparse] [--seed N]

Forma: tronco a 8 lati con radici e rami secchi + palchi di aghi a "gonna" (cono cadente chiuso, bordo a punte).
--preset base   = concept tree_pine_base_concept_v01 (5 palchi pieni, 8 m)
--preset sparse = meno fogliame, metà tronco nudo con monconi, palchi con buchi (9 m)
Texture unica 512 dipinta da script (corteccia | sotto dei palchi | sopra dei palchi), salvata accanto al .glb.
Origine al centro della base, poggia su Y=0 in Godot. Le LOD le genera l'import di Godot.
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
preset = args[args.index("--preset") + 1] if "--preset" in args else "base"
seed = int(args[args.index("--seed") + 1]) if "--seed" in args else 1
rng = np.random.default_rng(seed)

# --- parametri ---------------------------------------------------------------
# palchi: (z della punta del cono, raggio, caduta del bordo, lobi, quota di lobi "bucati")
PRESETS = {
    "base": dict(H=8.0, r0=0.40, layers=[(4.1, 2.3, 1.6, 9, 0.0), (5.0, 1.95, 1.35, 8, 0.0), (5.9, 1.6, 1.15, 8, 0.0),
                                         (6.9, 1.25, 1.0, 7, 0.0), (8.0, 0.85, 1.25, 6, 0.0)],
                 branches=[(2.0, 0.9), (1.9, 0.8)], stubs=0),
    "sparse": dict(H=9.0, r0=0.38, layers=[(5.6, 1.9, 1.3, 7, 0.35), (6.7, 1.6, 1.15, 7, 0.35), (7.8, 1.2, 1.0, 6, 0.25),
                                           (9.0, 0.75, 1.2, 5, 0.0)],
                   branches=[(3.6, 1.0)], stubs=5),
}
P = PRESETS[preset]
H, R0 = P["H"], P["r0"]
TEX = 512

bpy.ops.wm.read_factory_settings(use_empty=True)
bm = bmesh.new()
uvl = bm.loops.layers.uv.new()


def face(vs, uvs):
    f = bm.faces.new(vs)
    for loop, uv in zip(f.loops, uvs):
        loop[uvl].uv = uv
    f.smooth = True
    return f


# --- atlante UV: u 0-0.25 corteccia, 0.25-0.5 sotto dei palchi, 0.5-1 sopra dei palchi ---
def bark_u(a):
    return 0.006 + 0.238 * a


def trunk_radius(z):
    return R0 * (1 - 0.85 * z / H) + 0.3 * R0 * math.exp(-max(z, 0) / 0.45)


# --- tronco -----------------------------------------------------------------
M = 8
zs = [-0.3, 0.0, 0.4, 1.2, 2.4, 3.6, 4.8, 6.0, 7.0, H - 0.5]
zs = [z for z in zs if z < H - 0.4]
rings = []
for z in zs:
    r = trunk_radius(z)
    ring = []
    for j in range(M):
        a = 2 * math.pi * j / M
        rr = r * (1 + rng.normal(0, 0.05))
        ring.append(bm.verts.new((rr * math.cos(a), rr * math.sin(a), z)))
    rings.append(ring)
for k in range(len(rings) - 1):
    lo, hi = rings[k], rings[k + 1]
    for j in range(M):
        j2 = (j + 1) % M
        u1, u2 = bark_u(j / M), bark_u((j + 1) / M)
        v1, v2 = zs[k] / 2.5, zs[k + 1] / 2.5
        face([lo[j], lo[j2], hi[j2], hi[j]], [(u1, v1), (u2, v1), (u2, v2), (u1, v2)])
apex = bm.verts.new((0, 0, H - 0.3))
for j in range(M):
    j2 = (j + 1) % M
    face([rings[-1][j], rings[-1][j2], apex],
         [(bark_u(j / M), 3.0), (bark_u((j + 1) / M), 3.0), (bark_u((j + 0.5) / M), 3.2)])


# --- rami e radici: tubo rastremato che finisce a punta ------------------------
def limb(p0, p1, r0, sides=4, v0=0.0):
    p0, p1 = Vector(p0), Vector(p1)
    d = (p1 - p0).normalized()
    e1 = d.cross(Vector((0, 0, 1)) if abs(d.z) < 0.9 else Vector((1, 0, 0))).normalized()
    e2 = d.cross(e1)
    e1, e2 = e2, e1  # e1 x e2 = d: anello antiorario attorno all'asse
    ring = [bm.verts.new(p0 + r0 * (math.cos(2 * math.pi * j / sides) * e1 + math.sin(2 * math.pi * j / sides) * e2))
            for j in range(sides)]
    tip = bm.verts.new(p1)
    L = (p1 - p0).length
    for j in range(sides):
        j2 = (j + 1) % sides
        face([ring[j], ring[j2], tip], [(bark_u(j / sides), v0), (bark_u((j + 1) / sides), v0),
                                        (bark_u((j + 0.5) / sides), v0 + L / 2.5)])


def outward(a, up, length, z, r_at):
    base = (r_at * 0.6 * math.cos(a), r_at * 0.6 * math.sin(a), z)
    tip = (base[0] + length * math.cos(a) * math.cos(up), base[1] + length * math.sin(a) * math.cos(up),
           z + length * math.sin(up))
    return base, tip


# radici: 5, dal tronco verso il terreno
for k in range(5):
    a = 2 * math.pi * k / 5 + rng.uniform(-0.3, 0.3)
    rb = trunk_radius(0.0)
    p0 = (rb * 0.5 * math.cos(a), rb * 0.5 * math.sin(a), 0.55)
    ln = rng.uniform(0.5, 0.7)
    p1 = ((rb + ln) * math.cos(a), (rb + ln) * math.sin(a), -0.12)
    limb(p0, p1, R0 * 0.6, sides=5)

# rami secchi con una forcella
for z, ln in P["branches"]:
    a = rng.uniform(0, 2 * math.pi)
    up = math.radians(rng.uniform(15, 30))
    p0, p1 = outward(a, up, ln, z, trunk_radius(z))
    limb(p0, p1, 0.07, sides=4)
    mid = Vector(p0).lerp(Vector(p1), 0.55)
    a2 = a + rng.choice([-1, 1]) * 0.6
    limb(mid, mid + Vector((0.4 * math.cos(a2), 0.4 * math.sin(a2), 0.25)), 0.035, sides=3)

# monconi lungo il tronco nudo
lowest = min(l[0] - l[2] for l in P["layers"])
for _ in range(P["stubs"]):
    z = rng.uniform(1.2, lowest)
    a = rng.uniform(0, 2 * math.pi)
    p0, p1 = outward(a, math.radians(rng.uniform(-10, 20)), rng.uniform(0.2, 0.4), z, trunk_radius(z))
    limb(p0, p1, 0.06, sides=4)


# --- palchi di aghi a "gonna" -------------------------------------------------
TIP = [0.0, 0.62, 0.48, 1.0, 0.48, 0.62]  # 6 punti per lobo: valle, punta laterale, rientro, punta, rientro, punta laterale
NP = len(TIP)


def skirt(ztop, R, drop, N, holes):
    Ms = N * NP
    th0 = rng.uniform(0, 2 * math.pi)
    sc = rng.uniform(0.88, 1.08, N)
    sc[rng.random(N) < holes] = 0.5
    thick = 0.45 * drop

    def r_out(j):
        lobe, ph = (j // NP) % N, j % NP
        s = min(sc[lobe], sc[lobe - 1]) if ph == 0 else sc[lobe]
        return R * s * (0.68 + 0.32 * TIP[ph])

    def z_top(t, j):
        return ztop - drop * t ** 1.3 - 0.25 * drop * TIP[j % NP] * t ** 3

    def xy(r, j):
        th = th0 + 2 * math.pi * j / Ms
        return r * math.cos(th), r * math.sin(th)

    # sopra: centro + anelli a t = 0.35, 0.7, 1
    ts = [0.35, 0.7, 1.0]
    c = bm.verts.new((0, 0, ztop))
    top, outline = [], []
    for t in ts:
        ring = []
        for j in range(Ms):
            r = r_out(j) * t * (1 + rng.normal(0, 0.04))
            x, y = xy(r, j)
            ring.append(bm.verts.new((x, y, z_top(t, j) + rng.normal(0, 0.05 * drop))))
        top.append(ring)
    outline = [v.co.copy() for v in top[-1]]

    def tu(t):
        return min(0.505 + 0.49 * t, 0.995)

    for j in range(Ms):
        j2 = (j + 1) % Ms
        face([c, top[0][j], top[0][j2]], [(tu(0), (j + 0.5) / NP), (tu(ts[0]), j / NP), (tu(ts[0]), (j + 1) / NP)])
        for k in range(len(ts) - 1):
            a, b = top[k], top[k + 1]
            face([a[j], b[j], b[j2], a[j2]], [(tu(ts[k]), j / NP), (tu(ts[k + 1]), j / NP),
                                              (tu(ts[k + 1]), (j + 1) / NP), (tu(ts[k]), (j + 1) / NP)])

    # sotto: centro più basso + anello a t = 0.55 + bordo (stessa posizione del bordo di sopra, vertici separati)
    cu = bm.verts.new((0, 0, ztop - thick))
    mid = []
    for j in range(Ms):
        x, y = xy(r_out(j) * 0.55, j)
        mid.append(bm.verts.new((x, y, z_top(0.55, j) - thick * 0.45 ** 0.8)))
    edge = [bm.verts.new(p) for p in outline]

    def bu(t):
        return 0.255 + 0.24 * t

    for j in range(Ms):
        j2 = (j + 1) % Ms
        face([cu, mid[j2], mid[j]], [(bu(0), (j + 0.5) / NP), (bu(0.55), (j + 1) / NP), (bu(0.55), j / NP)])
        face([mid[j], mid[j2], edge[j2], edge[j]], [(bu(0.55), j / NP), (bu(0.55), (j + 1) / NP),
                                                    (bu(1), (j + 1) / NP), (bu(1), j / NP)])


for layer in P["layers"]:
    skirt(*layer)


# --- texture dipinta: rumore periodico (si ripete senza giunture) ---------------
def noise(h, w, ay, ax, beta=1.2):
    ky = np.fft.fftfreq(h)[:, None] * h
    kx = np.fft.fftfreq(w)[None, :] * w
    k = np.sqrt((ky * ay) ** 2 + (kx * ax) ** 2)
    k[0, 0] = 1
    amp = 1 / k ** beta
    amp[0, 0] = 0
    n = np.real(np.fft.ifft2(amp * np.exp(1j * rng.uniform(0, 2 * math.pi, (h, w)))))
    return (n - n.min()) / (n.max() - n.min())


def mix(a, b, t):
    a, b = np.array(a), np.array(b)
    return a + (b - a) * np.clip(t, 0, 1)[..., None]


img = np.zeros((TEX, TEX, 3))
# corteccia: placche chiare separate da crepe verticali scure
bw = TEX // 4
n1, n2 = noise(TEX, bw, 4, 1), noise(TEX, bw, 1, 1, 1.5)
cracks = np.clip((0.42 - n1) * 6, 0, 1)
img[:, :bw] = mix(mix((0.13, 0.09, 0.065), (0.25, 0.18, 0.13), n2 * 0.8 + 0.1), (0.05, 0.035, 0.03), cracks)
# aghi: u = dal tronco alla punta (scuro -> chiaro), v = posizione nel lobo (costola centrale più chiara)
fw = TEX // 2
g = np.linspace(0, 1, fw)[None, :]
v = np.linspace(0, 1, TEX)[:, None]
ridge = 1 - np.abs(2 * v - 1)
streak = noise(TEX, fw, 1, 6)
fine = noise(TEX, fw, 1, 2, 0.8)
fish = 0.5 + 0.5 * np.sin(2 * math.pi * (g * 16 - np.abs(v - 0.5) * 10))  # aghi a spina di pesce dalla costola
light = 0.15 + 0.4 * g + 0.25 * ridge * g + 0.3 * (streak - 0.5) + 0.3 * (fish - 0.5) * (0.4 + 0.6 * fine)
img[:, TEX // 2:] = mix((0.04, 0.075, 0.075), (0.24, 0.35, 0.33), light)
uw = TEX // 4
gu = np.linspace(0, 1, uw)[None, :]
img[:, bw:bw + uw] = mix((0.035, 0.06, 0.06), (0.12, 0.19, 0.18), 0.3 + 0.5 * gu + 0.4 * (noise(TEX, uw, 1, 5) - 0.5))

tex_path = os.path.splitext(out)[0] + "_tex.png"
im = bpy.data.images.new("pine_tex", TEX, TEX, alpha=False)
rgba = np.concatenate([np.clip(img, 0, 1), np.ones((TEX, TEX, 1))], 2)
im.pixels = rgba.astype(np.float32).ravel()
im.filepath_raw = tex_path
im.file_format = "PNG"
im.save()
im.pack()

# --- oggetto, materiale, export -----------------------------------------------
mesh = bpy.data.meshes.new("tree_pine")
bm.to_mesh(mesh)
bm.free()
obj = bpy.data.objects.new("tree_pine", mesh)
bpy.context.scene.collection.objects.link(obj)

mat = bpy.data.materials.new("tree_pine")
mat.use_nodes = True
nt = mat.node_tree
bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
tn = nt.nodes.new("ShaderNodeTexImage")
tn.image = im
nt.links.new(tn.outputs["Color"], bsdf.inputs["Base Color"])
bsdf.inputs["Roughness"].default_value = 0.92
mesh.materials.append(mat)

mesh.calc_loop_triangles()
tris = len(mesh.loop_triangles)
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_yup=True)
lo = [min(v.co[i] for v in mesh.vertices) for i in range(3)]
hi = [max(v.co[i] for v in mesh.vertices) for i in range(3)]
print(f"STATS preset={preset} seed={seed} tris={tris} size_m={hi[0]-lo[0]:.2f}x{hi[1]-lo[1]:.2f}x{hi[2]:.2f} "
      f"texture={TEX} file_mb={os.path.getsize(out) / 1048576:.2f}")
