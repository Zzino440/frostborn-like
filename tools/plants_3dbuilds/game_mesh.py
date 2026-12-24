"""Modello da gioco del cespuglio dalla crescita di grow.py: foglie vere a nastro (niente ritaglio alfa), una texture, un materiale.
  blender --background --factory-startup --python tools/plants_3dbuilds/game_mesh.py -- <plant.json> <texture.png> <out.glb> <nome> <triangoli al massimo>
Normali: metà della foglia, metà della chioma, così la massa prende luce come un corpo solo e le foglie si staccano lo stesso.
Le bacche sono una mesh a parte, «berries», e il resto «leaves»: nell'orto garden_look.gd nasconde le mesh con «berr» nel nome finché non sono mature.
Entro il tetto di triangoli tiene le foglie più scoperte viste dall'alto. Alfa del colore dei vertici = quanta neve prende il punto (bacche poca).
"""
import sys, json, math, os, bpy, numpy as np
A = sys.argv[sys.argv.index("--") + 1:]; D = json.load(open(A[0])); NAME = A[3]
unit = lambda v: v / max(np.linalg.norm(v), 1e-9)
V, N, UV, F = [], [], [], []
def add(p, n, uv, faces):
    b = len(V); V.extend(p); N.extend(n); UV.extend(uv); F.extend([[b + i for i in f] for f in faces])
def half(v):
    s = math.pi * (.62 * v + .38 * v * v); return .0283 + .2583 * (.45 * math.sin(s) + .55 * math.sqrt(max(math.sin(s), 0)))
def blade(u, v): return np.array([half(v) * u, v, .1 * math.sin(math.pi * v) - .1 * v * v + .075 * u * u * math.sin(math.pi * v)])
CELL = [(0, 0), (256, 0), (512, 0), (768, 0), (0, 512), (256, 512)]
def strip(vs):
    """foglia a nastro: base, coppie di punti sul bordo, punta. Il contorno è tondo, la conca la danno le normali della foglia vera"""
    k = [(0, 0)] + [(s, v) for v in vs for s in (-1, 1)] + [(0, 1.0)]; m = len(k) - 1; t = [[0, 2, 1]]
    for i in range(1, m - 2, 2): t += [[i, i + 1, i + 3], [i, i + 3, i + 2]]
    e = 1e-3; n = [np.cross(blade(u + e, v) - blade(u - e, v), blade(u, min(v + e, .97)) - blade(u, min(v, .97) - e)) if 0 < v < 1 else np.array([0, 0, 1.0]) for u, v in k]
    return np.array([blade(*q) for q in k]), np.array([unit(q) for q in n]), t + [[m - 2, m - 1, m]]
BIG, SMALL, UNDER = strip((.13, .38, .66, .88)), strip((.2, .56, .86)), strip((.24, .74))        # 8, 6 e 4 triangoli
rng = np.random.default_rng(1); core = np.array([0, 0, .16])
def cellof(tone): return {0: 3, 1: rng.choice([0, 1, 0, 1, 1, 0, 3, 5]), 2: rng.choice([0, 1, 1, 2]), 3: 2, 4: 4}[int(tone)]
def uvs(cell, P):
    x, y = CELL[cell]; return [((x + 256 * min(max((p[0] * 120 + 36) / 72, .01), .99)) / 1024, 1 - (y + 512 * (1 - min(max(p[1] * 120 / 122, .01), .99))) / 1024) for p in P]
L0 = np.array(D["leaves"]); BUDGET, side = int(A[4]), 8; made = []
for q in L0:
    P, Q, tri = UNDER if q[13] == 4 else BIG if q[12] > .108 else SMALL; R = q[3:12].reshape(3, 3); made.append((q[:3] + P * q[12] @ R, Q @ R, uvs(cellof(q[13]), P), tri))
ber = []
for i, b in enumerate(D["berries"]):                                  # bacca a 8 spicchi, chiusa solo dove si vede: il polo è la corona
    c, a, r = np.array(b[:3]), unit(np.array(b[3:6])), b[6]; e = unit(np.cross(a, [.3, .5, .8])); f = np.cross(a, e); x = 512 + 256 * (i % 3 == 2); p, n, uv, T = [], [], [], []
    for s, ph in enumerate((0, .27, .62)):
        for k in range(side + 1):
            t = 2 * math.pi * k / side; d = a * math.cos(math.pi * ph) + (e * math.cos(t) + f * math.sin(t)) * math.sin(math.pi * ph); p.append(c + d * r * (1.07 if s else .97)); n.append(d); uv.append(((x + 2 + 252 * k / side) / 1024, 1 - (512 + 2 + 124 * ph) / 1024))
    w = side + 1
    for k in range(side): T += [[k, w + k, w + k + 1], [w + k, 2 * w + k, 2 * w + k + 1], [w + k, 2 * w + k + 1, w + k + 1]]
    ber.append((p, n, uv, T))
# quello che non si vede non si tiene: per ogni foglia, quanta parte è scoperta guardando dall'alto (25-75 gradi, da tutti i lati)
from mathutils import Vector
from mathutils.bvhtree import BVHTree
vs, fs, own = [], [], []
for j, (p, _, _, t) in enumerate(made + ber):
    o = len(vs); vs += [list(map(float, q)) for q in p]; fs += [[o + i for i in f] for f in t]; own += [j] * len(t)
tree = BVHTree.FromPolygons(vs, fs); dirs = [Vector((math.cos(h) * math.cos(a), math.sin(a), math.sin(h) * math.cos(a))).xzy for a in (.44, .79, 1.05, 1.31) for h in np.linspace(0, 2 * math.pi, 12, endpoint=False) + a]
def seen(j, lift=.0015):
    p, _, _, t = made[j]; hit = tot = 0
    for f in t:
        a, b, c = (np.array(p[i]) for i in f); area = np.linalg.norm(np.cross(b - a, c - a)); m = (a + b + c) / 3
        for d in dirs: tot += area; hit += area * (tree.ray_cast(Vector(m) + d * lift, d)[0] is None)
    return hit / tot * (sum(np.linalg.norm(np.cross(np.array(p[f[1]]) - p[f[0]], np.array(p[f[2]]) - p[f[0]])) for f in t) / len(t)) ** .5     # superficie scoperta per triangolo speso
score = np.array([seen(j) for j in range(len(made))]); spent = sum(len(b[3]) for b in ber) + 45 + 5 * 12; keep = []
for j in np.argsort(-score):
    if L0[j, 13] == 4 and L0[j, 2] < .12: continue                    # foglie d'ombra a terra: spuntavano dal bordo, scure
    if spent + len(made[j][3]) > BUDGET: break
    keep.append(int(j)); spent += len(made[j][3])
print("FOGLIE tenute", len(keep), "su", len(made), "d'ombra", int((L0[keep, 13] == 4).sum()), "ultima", round(float(score[keep[-1]] / score.max()), 3))
SNOW = []                                                             # quanta neve prende (alfa del colore dei vertici)
for j in sorted(keep):
    p, n, uv, tri = made[j]
    add(list(p), [unit(a * .62 + unit((b - core) * [1, 1, 1.2]) * .45 + np.array([0, 0, .12])) for a, b in zip(n, p)], uv, tri); SNOW += [rng.uniform(.3, .65) if L0[j, 13] != 4 else .3] * len(p)
b0 = len(V)
for b in ber: add(*b); SNOW += [.35] * side + [.35] + [.12] * (len(b[0]) - side - 1)
b1 = len(V)
for s in D["stems"][:5]:                                              # rami: tre lati, due tratti; dall'alto se ne vedono pochi
    s = np.array(s)[[0, 2, 4]]; p, n, uv = [], [], []
    for i, q in enumerate(s):
        d = unit(s[min(i + 1, 2), :3] - s[max(i - 1, 0), :3]); e = unit(np.cross(d, [.31, .2, .1])); f = np.cross(d, e)
        for k in range(4): o = e * math.cos(k * 2.0944) + f * math.sin(k * 2.0944); p.append(q[:3] + o * q[3] * 1.2); n.append(o); uv.append(((514 + 84 * k) / 1024, 1 - (642 + 60 * i) / 1024))
    add(p, n, uv, [t for i in range(2) for k in range(3) for t in ([i * 4 + k, i * 4 + k + 1, i * 4 + k + 5], [i * 4 + k, i * 4 + k + 5, i * 4 + k + 4])]); SNOW += [.3] * len(p)
L = np.array([q[:3] for q in D["leaves"] if q[13] == 4]); top = L[:, 2].max(); nr = 9     # interno di fogliame scuro, più in dentro delle foglie d'ombra
p, n, uv, T = [], [], [], []
for i, h in enumerate((0.0, .36, .6)):
    for k in range(nr + 1):
        a = 2 * math.pi * (k % nr) / nr; d = np.array([math.cos(a), math.sin(a), 0]); near = L[(L[:, :2] @ d[:2] > 0)]; r = np.percentile(near[:, :2] @ d[:2], 93) * (.88, .78, .48)[i]
        p.append(d * r + [0, 0, top * h - .02 * (i == 0)]); n.append(unit(d + [0, 0, .15])); uv.append(((514 + 508 * abs(k % 6 - 3) / 3) / 1024, 1 - (1020 - 100 * i) / 1024))
for i in range(2):
    for k in range(nr): g = [i * (nr + 1) + k, i * (nr + 1) + k + 1, (i + 1) * (nr + 1) + k + 1, (i + 1) * (nr + 1) + k]; T += [[g[0], g[1], g[2]], [g[0], g[2], g[3]]]
p.append(np.array([0, 0, top * .7])); n.append(unit(np.array([.6, .6, .5]))); uv.append((768 / 1024, 1 - 772 / 1024))
T += [[2 * (nr + 1) + k, 2 * (nr + 1) + k + 1, len(p) - 1] for k in range(nr)]
add(p, n, uv, T); SNOW += [.15] * len(p)

bpy.ops.wm.read_factory_settings(use_empty=True)
V, N, UV, F, SNOW = map(np.array, (V, N, UV, F, SNOW)); fruit = np.zeros(len(V), bool); fruit[b0:b1] = True
m = bpy.data.materials.new(NAME + "_leaf"); m.use_nodes = True; b = next(x for x in m.node_tree.nodes if x.type == "BSDF_PRINCIPLED"); t = m.node_tree.nodes.new("ShaderNodeTexImage")
im = bpy.data.images.load(os.path.abspath(A[1])); im.name = NAME + "_color"; im.pack(); t.image = im; m.node_tree.links.new(t.outputs["Color"], b.inputs["Base Color"]); b.inputs["Roughness"].default_value = .78; m.use_backface_culling = False
for name, on in ([("leaves", ~fruit), ("berries", fruit)] if ber else [(NAME, ~fruit)]):
    at = np.cumsum(on) - 1; f = at[F[on[F[:, 0]]]]; me = bpy.data.meshes.new(name); me.from_pydata(V[on].tolist(), [], f.tolist()); lay = me.uv_layers.new(name="UVMap")
    lay.data.foreach_set("uv", UV[on][f.ravel()].astype(np.float32).ravel()); me.shade_smooth(); me.normals_split_custom_set_from_vertices(N[on].tolist())
    ca = me.color_attributes.new("Color", "FLOAT_COLOR", "POINT"); ca.data.foreach_set("color", np.column_stack([np.ones((on.sum(), 3)), SNOW[on]]).astype(np.float32).ravel()); me.color_attributes.active_color = ca
    me.materials.append(m); bpy.context.scene.collection.objects.link(bpy.data.objects.new(name, me))
bpy.ops.export_scene.gltf(filepath=os.path.abspath(A[2]), export_format="GLB", export_yup=True, export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_active_vertex_color_when_no_material=True); print("GAME", NAME, "tris", len(F), "size", np.ptp(V, axis=0).round(2))
