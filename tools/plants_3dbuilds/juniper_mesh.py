"""Modello da gioco del ginepro dalla crescita di grow_juniper.py: una carta piegata per fronda, un atlante, un materiale ritagliato.
  blender --background --factory-startup --python tools/plants_3dbuilds/juniper_mesh.py -- <plant.json> <color.png> <out.glb> <nome>
La carta segue il contorno del rametto (otto triangoli, piegata sulla nervatura e curva come lui): poca aria trasparente da disegnare.
Normali: metà della fronda, metà della chioma, come nel cespuglio di bacche. Colore dei vertici = luce che arriva al punto (radice e
fronde interne più scure); alfa sempre 1, perché wind_sway_cutout.gdshader la moltiplica al ritaglio.
"""
import sys, json, math, os, bpy, numpy as np
A = sys.argv[sys.argv.index("--") + 1:]; D = json.load(open(A[0])); NAME = A[3]; X, Y0, Y1 = D["frame"]
unit = lambda v: v / max(np.linalg.norm(v), 1e-9)
V, N, UV, C, F = [], [], [], [], []
def add(p, n, uv, c, faces):
    b = len(V); V.extend(p); N.extend(n); UV.extend(uv); C.extend(c); F.extend([[b + i for i in f] for f in faces])
bend = lambda x, y: np.array([x, y, .07 * math.sin(math.pi * min(max(y, 0), 1)) - .05 * max(y, 0) ** 2 - .35 * x * x])
fr = np.array(D["fronds"]); core = np.array([0, 0, .1]); rng = np.random.default_rng(2); tall = fr[:, 2].max()
for f in fr:
    y1, w1, y2, w2, top = D["hulls"][int(f[14])]; R = f[3:12].reshape(3, 3); L, tone = f[12], int(f[13])
    k = [(0, Y0)] + [(s * w, y) for y, w in ((y1, w1), (y2, w2)) for s in (-1, 0, 1)] + [(0, top)]
    tri = [[0, 2, 1], [0, 3, 2], [1, 2, 5], [1, 5, 4], [2, 3, 6], [2, 6, 5], [4, 5, 7], [5, 6, 7]]
    P = np.array([f[:3] + bend(*q) * L @ R for q in k]); n = [unit(R[2] * .9 + R[0] * q[0] * .9) for q in k]
    own = rng.uniform(.84, 1.06)
    lit = [own * {0: .5, 1: .9, 2: .97, 3: 1.0}[tone] * np.interp(q[1], [0, .45, 1], [.5, .9, 1.06]) * np.interp(p[2] / tall, [0, .5, 1], [.74, .92, 1.04]) for q, p in zip(k, P)]
    add(list(P), [unit(a * .55 + unit((p - core) * [1, 1, 1.3]) * .5 + [0, 0, .12]) for a, p in zip(n, P)],
        [((int(f[14]) * 512 + 512 * (q[0] + X) / (2 * X)) / 1024, 1 - 768 * (Y1 - q[1]) / (Y1 - Y0) / 1024) for q in k], [[min(q, 1)] * 3 + [1] for q in lit], tri)
inner = fr[fr[:, 13] == 0]; base = inner[:, :3] + inner[:, 6:9] * .1; nr = 10; p, n, uv = [], [], []   # interno: fogliame scuro, dentro le fronde d'ombra
for i, h in enumerate((-.03, .36, .58)):
    for j in range(nr + 1):
        a = 2 * math.pi * (j % nr) / nr; d = np.array([math.cos(a), math.sin(a), 0]); q = base[base[:, :2] @ d[:2] > 0]; r = np.percentile(q[:, :2] @ d[:2], 90) * (.86, .74, .42)[i]
        p.append(d * r + [0, 0, base[:, 2].max() * h]); n.append(unit(d + [0, 0, (-.15, .5, 1.6)[i]]))   # in alto guarda in su: prende neve come le fronde, sennò tra una e l'altra si vedeva nero
        uv.append(((8 + 752 * abs(j % 10 - 5) / 5) / 1024, 1 - (1016 - 110 * i) / 1024))
p.append(np.array([0, 0, base[:, 2].max() * .68])); n.append(np.array([0, 0, 1.0])); uv.append((384 / 1024, 1 - 780 / 1024)); w = nr + 1
add(p, n, uv, [[.55] * 3 + [1]] * len(p), [t for i in range(2) for j in range(nr) for t in ([i * w + j, i * w + j + 1, (i + 1) * w + j + 1], [i * w + j, (i + 1) * w + j + 1, (i + 1) * w + j])] + [[2 * w + j, 2 * w + j + 1, 3 * w] for j in range(nr)])
for s in D["stems"][:5]:                                                                                # rami, tre lati
    s = np.array(s)[[0, 2, 3]]; p, n, uv = [], [], []
    for i, q in enumerate(s):
        d = unit(s[min(i + 1, 2), :3] - s[max(i - 1, 0), :3]); e = unit(np.cross(d, [.31, .2, .1])); g = np.cross(d, e)
        for j in range(4): o = e * math.cos(j * 2.0944) + g * math.sin(j * 2.0944); p.append(q[:3] + o * q[3]); n.append(o); uv.append(((776 + 78 * j) / 1024, 1 - (776 + 115 * i) / 1024))
    add(p, n, uv, [[.7] * 3 + [1]] * len(p), [t for i in range(2) for j in range(3) for t in ([i * 4 + j, i * 4 + j + 1, i * 4 + j + 5], [i * 4 + j, i * 4 + j + 5, i * 4 + j + 4])])

bpy.ops.wm.read_factory_settings(use_empty=True)
V, N, UV, C, F = map(np.array, (V, N, UV, C, F)); me = bpy.data.meshes.new(NAME); me.from_pydata(V.tolist(), [], F.tolist()); lay = me.uv_layers.new(name="UVMap")
lay.data.foreach_set("uv", UV[F.ravel()].astype(np.float32).ravel()); me.shade_smooth(); me.normals_split_custom_set_from_vertices(N.tolist())
ca = me.color_attributes.new("Color", "FLOAT_COLOR", "POINT"); ca.data.foreach_set("color", C.astype(np.float32).ravel()); me.color_attributes.active_color = ca
m = bpy.data.materials.new(NAME + "_foliage"); m.use_nodes = True; nt = m.node_tree; b = next(x for x in nt.nodes if x.type == "BSDF_PRINCIPLED"); t = nt.nodes.new("ShaderNodeTexImage"); k = nt.nodes.new("ShaderNodeMath"); k.operation = "ROUND"
im = bpy.data.images.load(os.path.abspath(A[1])); im.name = NAME + "_color"; im.pack(); t.image = im; b.inputs["Roughness"].default_value = .85; m.use_backface_culling = False
nt.links.new(t.outputs["Color"], b.inputs["Base Color"]); nt.links.new(t.outputs["Alpha"], k.inputs[0]); nt.links.new(k.outputs[0], b.inputs["Alpha"])
me.materials.append(m); bpy.context.scene.collection.objects.link(bpy.data.objects.new(NAME, me))
bpy.ops.export_scene.gltf(filepath=os.path.abspath(A[2]), export_format="GLB", export_yup=True, export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_active_vertex_color_when_no_material=True)
print("GAME", NAME, "tris", len(F), "fronde", len(fr), "size", np.ptp(V, axis=0).round(2), "z", V[:, 2].min().round(3), V[:, 2].max().round(3))
