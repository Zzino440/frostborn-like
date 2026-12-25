"""Dal kit di 3D Builds (gen_timber.py) al modello da gioco, in Blender.
  blender --background --factory-startup --python tools/props_3dbuilds/kit.py -- low <cartella>
      ogni pezzo diventa una mesh leggera appoggiata alla sua scultura (<cartella>/<pezzo>.stl, mm), con le UV nell'atlante, e la scultura si
      cuoce in <cartella>/maps.npz: normali, ombre di contatto, posizione nel pezzo, pezzo. Poi si dipinge con paint.py.
  blender --background --factory-startup --python tools/props_3dbuilds/kit.py -- mount <cartella> <kit_….json> <out.glb> <nome del materiale>
      monta i pezzi come nell'artefatto in una mesh sola, con ombre e tinte nei colori dei vertici.
Metri, assi di Blender (x destra, y lontano, z su).
"""
import glob, json, math, os, pickle, sys
import bpy, numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import low_single
from mathutils import Vector
from mathutils.bvhtree import BVHTree

A = sys.argv[sys.argv.index("--") + 1:]
MODE, WORK = A[0], A[1]
# posto di ogni pezzo nell'atlante: x, y (dall'alto), larghezza, altezza, in pixel su 1024. Le stesse di paint.py.
CELL = {"trunk": (0, 0, 128, 512), "pole": (128, 0, 64, 512), "plank_a": (192, 0, 72, 512), "plank_b": (264, 0, 72, 512), "plank_c": (336, 0, 72, 512),
    "hide": (408, 0, 312, 384), "rung": (408, 384, 40, 128), "end": (448, 384, 64, 64), "hurdle": (720, 0, 304, 200), "wrap": (720, 200, 304, 72), "skull": (720, 272, 240, 240),
    "cover": (0, 512, 384, 400), "furs": (384, 512, 320, 160), "stone_a": (704, 512, 160, 160), "stone_b": (864, 512, 160, 160), "basket": (384, 672, 320, 104), "basket_top": (704, 672, 104, 104)}
PAD = 2.5
kits = [json.load(open(f)) for f in glob.glob(os.path.join(WORK, "kit*.json"))]; marks = {k: v for q in kits for k, v in q["marks"].items()}; SIDE = kits[0].get("side", 1024); BAKE = SIDE * 2
SOLO = kits[0].get("pieces", {})                    # gli oggetti di gen_single.py: posto nell'atlante e sculture da cuocere insieme ("over")
if SOLO: CELL = {k: tuple(q["cell"]) for k, q in SOLO.items()}


def at(name, u, v):
    """Da 0..1 dentro la cella (v = 0 in basso) alle UV dell'atlante."""
    x, y, w, h = CELL[name]; return ((x + PAD + u * (w - 2 * PAD)) / SIDE, 1 - (y + h - PAD - v * (h - 2 * PAD)) / SIDE)


def dense(name):
    d = open(os.path.join(WORK, name + ".stl"), "rb").read(); n = int.from_bytes(d[80:84], "little")
    t = np.frombuffer(d[84:], dtype=np.dtype([("n", "<f4", 3), ("v", "<f4", (3, 3)), ("a", "<u2")]), count=n)["v"].reshape(-1, 3).astype(float) / 1000
    v, i = np.unique(np.round(t, 6), axis=0, return_inverse=True); f = i.reshape(-1, 3)
    return v, f[(f[:, 0] != f[:, 1]) & (f[:, 1] != f[:, 2]) & (f[:, 0] != f[:, 2])]


class Low:
    """Mesh leggera: punti, facce con le UV di ogni angolo, e quali facce portano la cottura (le altre riusano un pezzo già cotto)."""
    def __init__(self, name): self.name = name; self.v = []; self.f = []; self.uv = []; self.bake = []
    def p(self, q): self.v.append(tuple(float(x) for x in q)); return len(self.v) - 1
    def face(self, ids, uv, bake=True): self.f.append(list(ids)); self.uv.append(list(uv)); self.bake.append(bake)


def ray(T, o, d, far=5.):
    h = T.ray_cast(Vector(o), Vector(d).normalized(), far); return None if h[0] is None else np.array(h[0])


def tube(name, T, sides, n, caps=(True, True)):
    m = marks[name]; ax, dm, L = np.array(m["axis"]) / 1000, np.array(m["diam"]) / 1000, m["length"] / 1000; low = Low(name); rings = []
    z0, z1 = -dm[0] * .30, L - dm[-1] * .10; an = [2 * math.pi * i / sides for i in range(sides)]
    for z in np.linspace(z0, z1, n):
        c = np.array([np.interp(z, ax[:, 2], ax[:, k]) for k in (0, 1)] + [z]); half = np.interp(z, ax[:, 2], dm) / 2; r = []
        for a in an:
            h = ray(T, c, (math.cos(a), math.sin(a), 0)); r.append(half if h is None else np.linalg.norm(h - c))
        r = np.clip(r, .82 * np.median(r), 1.10 * np.median(r)); ring = [c + np.array([math.cos(a), math.sin(a), 0]) * q for a, q in zip(an, r)]
        if z == z1:                                 # la cima segue il taglio d'ascia
            for q, a, k in zip(ring, an, r):
                h = ray(T, c + np.array([math.cos(a) * k * .9, math.sin(a) * k * .9, .3]), (0, 0, -1)); q[2] = h[2] if h is not None and h[2] > z - dm[-1] else z
        rings.append([low.p(q) for q in ring])
    v = np.linspace(0, 1, n)
    for j in range(n - 1):
        for i in range(sides):
            k = (i + 1) % sides; low.face((rings[j][i], rings[j][k], rings[j + 1][k], rings[j + 1][i]), [at(name, i / sides, v[j]), at(name, (i + 1) / sides, v[j]), at(name, (i + 1) / sides, v[j + 1]), at(name, i / sides, v[j + 1])])
    for on, ring, turn in ((caps[0], rings[0], -1), (caps[1], rings[-1], 1)):
        if on:
            o = list(range(sides))[::turn]; low.face([ring[i] for i in o], [at("end", .5 + .47 * math.cos(an[i]), .5 + .47 * math.sin(an[i])) for i in o], False)
    if name == "trunk":                             # i monconi dei rami
        for bx, by, bz, tx, ty, tz, r0, r1 in m["stubs"]:
            b, t = np.array([bx, by, bz]) / 1000, np.array([tx, ty, tz]) / 1000; w = (t - b) / np.linalg.norm(t - b); x = np.cross(w, (0, 0, 1)); x /= np.linalg.norm(x); y = np.cross(w, x)
            u = (math.atan2(b[1] - np.interp(b[2], ax[:, 2], ax[:, 1]), b[0] - np.interp(b[2], ax[:, 2], ax[:, 0])) / (2 * math.pi)) % 1; h = (b[2] - z0) / (z1 - z0); u, h = min(max(u, .06), .94), min(max(h, .02), .97)
            q = [[low.p(o + (x * math.cos(k * math.pi / 2 + .6) + y * math.sin(k * math.pi / 2 + .6)) * r / 1000) for k in range(4)] for o, r in ((b, r0), (t, r1))]
            for k in range(4):
                j = (k + 1) % 4; low.face((q[0][j], q[0][k], q[1][k], q[1][j]), [at(name, u - .04 + .02 * c, h + .012 * d) for c, d in ((k + 1, -1), (k, -1), (k, 1), (k + 1, 1))], False)
            low.face(q[1][::-1], [at("end", .5 + .3 * math.cos(k * math.pi / 2), .5 + .3 * math.sin(k * math.pi / 2)) for k in (3, 2, 1, 0)], False)
    return low


def plank(name, T):
    m = marks[name]; L, W, t = (q / 1000 for q in m["size"]); ring = np.array(m["ring"]) / 1000; n = len(ring); low = Low(name)
    keep = [0, 2, 4, 6, 8] + list(range(9, n - 9)) + [n - 9, n - 7, n - 5, n - 3, n - 1]; ring = ring[keep]; n = len(ring)
    U = lambda q: (.05 + .90 * np.clip(q[1] / W + .5, 0, 1), .012 + .976 * np.clip(q[0] / L + .5, 0, 1))
    top = [low.p((*q, t / 2)) for q in ring]; bot = [low.p((*q, -t / 2)) for q in ring]; uv = [U(q) for q in ring]
    low.face(top, [at(name, *q) for q in uv]); low.face(bot[::-1], [at(name, *q) for q in uv[::-1]], False)
    for i in range(n):
        k = (i + 1) % n; e = ring[k] - ring[i]; out = np.array([e[1], -e[0]]) / np.linalg.norm(e); a, b = uv[i], uv[k]
        low.face((bot[i], bot[k], top[k], top[i]), [at(name, *np.clip((q[0] + out[1] * .05, q[1] + out[0] * .012), 0, 1)) for q in (a, b)] + [at(name, *b), at(name, *a)])
    return low


def wrap(name, T, sides=9):
    m = marks[name]; rope, inner = m["rope"] / 1000, m["inner"] / 2000; h = m["turns"] * rope * .51; low = Low(name); an = [2 * math.pi * i / sides for i in range(sides)]
    out = float(np.median([np.hypot(*ray(T, (math.cos(a) * .4, math.sin(a) * .4, z), (-math.cos(a), -math.sin(a), 0))[:2]) for a in np.linspace(0, 6.2, 40) for z in (-.04, 0, .04)]))
    rings = [[low.p((math.cos(a) * r, math.sin(a) * r, z)) for a in an] for r, z in ((inner, -h), (out, -h * .84), (out, h * .84), (inner, h))]; v = (0, .09, .91, 1)
    for j in range(3):
        for i in range(sides):
            k = (i + 1) % sides; low.face((rings[j][i], rings[j][k], rings[j + 1][k], rings[j + 1][i]), [at(name, i / sides, v[j]), at(name, (i + 1) / sides, v[j]), at(name, (i + 1) / sides, v[j + 1]), at(name, i / sides, v[j + 1])])
    y = -out - rope * .2; c = lambda u, w: at(name, .75 + u, .5 + w)       # il nodo e i due capi, sul davanti
    k = [low.p(q) for q in ((rope * 2.2, y + .01, rope * .4), (0, y + .01, rope * .6), (-rope * .1, y + .01, -rope * 1.2), (rope * 2.1, y + .01, -rope * 1.3), (rope, y - rope * 1.1, -rope * .4))]
    for a, b in ((0, 1), (1, 2), (2, 3), (3, 0)): low.face((k[a], k[b], k[4]), [c(0, .1), c(.03, .1), c(.015, .3)], False)
    for s in (-1, 1):
        q = [[low.p((rope + s * rope * x + w * rope * .5, y - rope * d, -rope * z)) for w in (-1, 1)] for x, d, z in ((.4, .5, 1.), (1.1, .5, 3.2), (.8, .1, 5.6 + s))]
        for j in (0, 1): low.face((q[j + 1][0], q[j + 1][1], q[j][1], q[j][0]), [c(0, -.2), c(.03, -.2), c(.03, .2), c(0, .2)], False)
    return low


def hurdle(name, T):
    m = marks[name]; wide, tall = (q / 1000 for q in m["size"]); X, Z0, Z1 = .72, -.07, .91; low = Low(name); r = np.random.default_rng(3)
    U = lambda x, z: at(name, x / (2 * X) + .5, (z - Z0) / (Z1 - Z0)); side = {}
    for s in (-1, 1):
        side[s] = []
        for k in range(5):
            z = .05 + (tall - .10) * k / 4; h = [ray(T, (s * 1., y, z + e), (-s, 0, 0)) for y in (-.02, 0, .02) for e in (-.03, 0, .03)]; h = [abs(q[0]) for q in h if q is not None]
            side[s].append((s * (max(h) if h else wide / 2), -.055 if k == 0 else .05 + (tall - .10) * (k - .5) / 4, tall - .005 if k == 4 else .05 + (tall - .10) * (k + .5) / 4))
    ring = [q for x, a, b in side[1] for q in ((x, a), (x, b))] + [q for x, a, b in side[-1][::-1] for q in ((x, b), (x, a))]; n = len(ring)
    fr, bk = ([low.p((x, y, z)) for x, z in ring] for y in (-.022, .022))
    low.face(fr, [U(*q) for q in ring]); low.face(bk[::-1], [U(*q) for q in ring[::-1]], False)
    for i in range(n - 1):
        k = i + 1; low.face((bk[i], bk[k], fr[k], fr[i]), [U(ring[i][0] * .97, ring[i][1]), U(ring[k][0] * .97, ring[k][1]), U(*ring[k]), U(*ring[i])], False)
    for x in np.array(m["stakes"]) / 1000:           # i paletti che spuntano sopra
        h = ray(T, (x, 0, 2), (0, 0, -1)); z = h[2] if h is not None else tall + .05; w = .020
        for y, o in ((-.018, 1), (.018, -1)):
            q = [(x - w, tall - .02), (x + w, tall - .02), (x + w * .7, z), (x - w * .7, z)][::o]; low.face([low.p((a, y, b)) for a, b in q], [U(*k) for k in q], o == 1)
    return low


def sheet(name, su, sv):
    """Telo: la griglia della scultura sopra, più rada sotto."""
    g = np.array(marks[name]["grid"]) / 1000; nv, nu = g.shape[:2]; low = Low(name); t = marks[name]["thick"] / 1000
    def lay(us, vs, dz, up):
        ids = [[low.p(g[j, i] + (0, 0, dz)) for i in us] for j in vs]; uv = [[at(name, i / (nu - 1), j / (nv - 1)) for i in us] for j in vs]
        for j in range(len(vs) - 1):
            for i in range(len(us) - 1):
                q = [(j, i), (j, i + 1), (j + 1, i + 1), (j + 1, i)][::up]; low.face([ids[a][b] for a, b in q], [uv[a][b] for a, b in q], False)
    lay(list(range(0, nu, su)), list(range(0, nv, sv)), t, 1); lay(list(range(0, nu, 2)), list(range(0, nv, 2)), 0, -1); return low


def dome(name, T, sides=6, polar=(46, 96)):
    v = dense(name)[0]; c = np.array([0, 0, v[:, 2].max() * .42]); low = Low(name); hit = lambda d: ray(T, c + np.array(d) * .6, -np.array(d)); top = low.p(hit((0, 0, 1))); rings = []; lim = 104.
    for g in polar:
        e = math.radians(g); rings.append([low.p(hit((math.sin(e) * math.cos(a), math.sin(e) * math.sin(a), math.cos(e)))) for a in (2 * math.pi * (i + (.5 if g > 60 else 0)) / sides for i in range(sides))])
    U = lambda g, i, o: at(name, .5 + .5 * g / lim * math.cos(2 * math.pi * (i + o) / sides), .5 + .5 * g / lim * math.sin(2 * math.pi * (i + o) / sides))
    for i in range(sides):
        k = (i + 1) % sides; low.face((top, rings[0][i], rings[0][k]), [U(0, 0, 0), U(polar[0], i, 0), U(polar[0], k, 0)])
        low.face((rings[0][i], rings[1][i], rings[0][k]), [U(polar[0], i, 0), U(polar[1], i, .5), U(polar[0], k, 0)]); low.face((rings[0][k], rings[1][i], rings[1][k]), [U(polar[0], k, 0), U(polar[1], i, .5), U(polar[1], k, .5)])
    return low


def basket(name, T, sides=11):
    d, h = (q / 1000 for q in marks[name]["size"]); low = Low(name); an = [2 * math.pi * i / sides for i in range(sides)]; zs = (.004, h * .42, h * .80, h + .002); rings = []
    for z in zs: r = np.median([np.hypot(*q[:2]) for q in (ray(T, (math.cos(a), math.sin(a), min(z, h - .012)), (-math.cos(a), -math.sin(a), 0)) for a in np.linspace(0, 6.2, 24)) if q is not None]); rings.append([low.p((math.cos(a) * r, math.sin(a) * r, z)) for a in an])
    for j in range(3):
        for i in range(sides): k = (i + 1) % sides; low.face((rings[j][i], rings[j][k], rings[j + 1][k], rings[j + 1][i]), [at(name, i / sides, zs[j] / h), at(name, (i + 1) / sides, zs[j] / h), at(name, (i + 1) / sides, min(zs[j + 1] / h, 1)), at(name, i / sides, min(zs[j + 1] / h, 1))])
    R = np.hypot(*low.v[rings[-1][0]][:2]); inner = [low.p((math.cos(a) * (R - .034), math.sin(a) * (R - .034), h - .016)) for a in an]
    for i in range(sides): k = (i + 1) % sides; low.face((rings[-1][i], rings[-1][k], inner[k], inner[i]), [at(name, i / sides, 1), at(name, (i + 1) / sides, 1), at(name, (i + 1) / sides, .92), at(name, i / sides, .92)], False)
    low.face(inner, [at("basket_top", .5 + .48 * math.cos(a), .5 + .48 * math.sin(a)) for a in an])
    for s in (1, -1):
        arc = [np.array(q) for q in ((s * R, -.070, h - .014), (s * (R + .012), -.045, h + .052), (s * (R + .012), .045, h + .052), (s * R, .070, h - .014))]; w = .011
        tri = [[low.p(q + np.array(o) * w) for o in ((s, 0, 0), (-s * .5, 0, .87), (-s * .5, 0, -.87))] for q in arc]
        for j in range(3):
            for i in range(3): k = (i + 1) % 3; q = [(j, i), (j, k), (j + 1, k), (j + 1, i)][::-s]; low.face([tri[a][b] for a, b in q], [at(name, .3 + .05 * a, .90 + .03 * b) for a, b in q], False)
    return low


def shrink(name, tris, flat=False):
    """Pezzi senza un asse (teschio, pellicce): la scultura ridotta; UV a isole, oppure viste dall'alto (flat)."""
    v, f = dense(name); me = bpy.data.meshes.new("d"); me.from_pydata(v.tolist(), [], f.tolist()); ob = bpy.data.objects.new("d", me); bpy.context.scene.collection.objects.link(ob); bpy.context.view_layer.objects.active = ob; ob.select_set(True)
    mod = ob.modifiers.new("x", "DECIMATE"); mod.ratio = tris / len(f); bpy.ops.object.modifier_apply(modifier="x"); me = ob.data
    if not flat:
        bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.uv.smart_project(angle_limit=math.radians(62), island_margin=.018); bpy.ops.object.mode_set(mode="OBJECT")
    low = Low(name); co = np.empty(len(me.vertices) * 3, np.float32); me.vertices.foreach_get("co", co); co = co.reshape(-1, 3); [low.p(q) for q in co]; lo, hi = co[:, :2].min(0) - .004, co[:, :2].max(0) + .004
    for p in me.polygons:
        if flat and p.normal.z < -.3: continue      # il sotto sta a terra
        low.face(list(p.vertices), [at(name, *((co[i][:2] - lo) / (hi - lo))) for i in p.vertices] if flat else [at(name, *me.uv_layers.active.data[k].uv) for k in p.loop_indices])
    bpy.data.objects.remove(ob); return low


def normals(low, angle=52):
    """Normali degli angoli: lisce, con gli spigoli dove le facce piegano oltre `angle`."""
    me = bpy.data.meshes.new("n"); me.from_pydata(low.v, [], low.f); me.shade_smooth(); me.set_sharp_from_angle(angle=math.radians(angle)); me.update(); out = np.empty(len(me.loops) * 3, np.float32); me.corner_normals.foreach_get("vector", out); bpy.data.meshes.remove(me); return out.reshape(-1, 3)


def mesh(name, v, f, uv, no, col=None):
    me = bpy.data.meshes.new(name); me.from_pydata([tuple(q) for q in v], [], [tuple(q) for q in f]); l = me.uv_layers.new(name="UVMap"); l.data.foreach_set("uv", np.array([c for q in uv for c in q], np.float32).ravel())
    if col is not None: a = me.color_attributes.new("Color", "FLOAT_COLOR", "CORNER"); a.data.foreach_set("color", np.asarray(col, np.float32).ravel()); me.color_attributes.render_color_index = 0; me.color_attributes.active_color_index = 0
    me.shade_smooth(); me.normals_split_custom_set([tuple(q) for q in no]); ob = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(ob); return ob


BUILD = {"trunk": lambda n, T: tube(n, T, 9, 6, (False, True)), "pole": lambda n, T: tube(n, T, 6, 4), "rung": lambda n, T: tube(n, T, 5, 3), "plank_a": plank, "plank_b": plank, "plank_c": plank, "wrap": wrap, "hurdle": hurdle,
    "hide": lambda n, T: sheet(n, 1, 1), "cover": lambda n, T: sheet(n, 1, 1), "stone_a": dome, "stone_b": dome, "basket": basket, "skull": lambda n, T: shrink(n, 300), "furs": lambda n, T: shrink(n, 420, True)}
REACH = {"oak_stump": .05, "anvil_log": .05, "wrap": .05, "hurdle": .06, "furs": .06, "skull": .03, "stone_a": .06, "stone_b": .06, "basket": .04, "trunk": .05, "pole": .03, "rung": .02}


def make_low():
    sc = bpy.context.scene
    for o in list(bpy.data.objects): bpy.data.objects.remove(o)
    sc.render.engine = "CYCLES"; sc.cycles.device = "CPU"; sc.cycles.samples = 24; sc.render.threads_mode = "FIXED"; sc.render.threads = 6; sc.world = sc.world or bpy.data.worlds.new("w"); sc.world.light_settings.distance = .12
    im = {k: bpy.data.images.new(k, BAKE, BAKE, alpha=True, float_buffer=True, is_data=True) for k in ("ts", "ao", "pos")}
    for i in im.values(): i.pixels.foreach_set(np.zeros(BAKE * BAKE * 4, np.float32))
    mb = bpy.data.materials.new("bake"); mb.use_nodes = True; tex = mb.node_tree.nodes.new("ShaderNodeTexImage"); mb.node_tree.nodes.active = tex
    mp = bpy.data.materials.new("pos"); mp.use_nodes = True; nt = mp.node_tree; nt.nodes.clear(); g = nt.nodes.new("ShaderNodeNewGeometry"); ad = nt.nodes.new("ShaderNodeVectorMath"); ad.operation = "ADD"; ad.inputs[1].default_value = (5, 5, 5)
    em = nt.nodes.new("ShaderNodeEmission"); o = nt.nodes.new("ShaderNodeOutputMaterial"); nt.links.new(g.outputs["Position"], ad.inputs[0]); nt.links.new(ad.outputs[0], em.inputs["Color"]); nt.links.new(em.outputs[0], o.inputs["Surface"])
    out = {}; total = 0
    for name in [n for n in CELL if n in (low_single.BUILD if SOLO else BUILD)]:
        path = os.path.join(WORK, name + ".stl")
        if not os.path.exists(path): print("manca", path); continue
        v, f = dense(name); T = BVHTree.FromPolygons(v.tolist(), f.tolist()); low = low_single.BUILD[name](Low, ray, at, name, T, marks[name]) if SOLO else BUILD[name](name, T); no = normals(low, 40 if SOLO else 52); out[name] = (low.v, low.f, low.uv, no); tr = sum(len(q) - 2 for q in low.f)
        print("LOW %-9s %4d triangoli" % (name, tr)); k = 0; F, U, N = [], [], []
        for q, u, b in zip(low.f, low.uv, low.bake):
            if b: F.append(q); U.append(u); N += no[k:k + len(q)].tolist()
            k += len(q)
        if not F: continue
        for k in SOLO.get(name, {}).get("over", []): a, b = dense(k); f = np.concatenate([f, b + len(v)]); v = np.concatenate([v, a])
        me = bpy.data.meshes.new("hi"); me.from_pydata(v.tolist(), [], f.tolist()); me.shade_smooth(); hi = bpy.data.objects.new("hi", me); sc.collection.objects.link(hi); me.materials.append(mp); lo = mesh("lo", low.v, F, U, N); lo.data.materials.append(mb)
        for x in bpy.context.selected_objects: x.select_set(False)
        hi.select_set(True); lo.select_set(True); bpy.context.view_layer.objects.active = lo; far = REACH.get(name, .03)
        for kind, img in (("NORMAL", "ts"), ("AO", "ao"), ("EMIT", "pos")):
            tex.image = im[img]; sc.cycles.samples = 48 if kind == "AO" else 6
            bpy.ops.object.bake(type=kind, use_selected_to_active=True, cage_extrusion=far, max_ray_distance=far * 2.2, margin=6, use_clear=False, normal_space="TANGENT") if kind == "NORMAL" else bpy.ops.object.bake(type=kind, use_selected_to_active=True, cage_extrusion=far, max_ray_distance=far * 2.2, margin=6, use_clear=False)
        bpy.data.objects.remove(hi); bpy.data.objects.remove(lo)
    z = {}
    for k, i in im.items(): a = np.empty(BAKE * BAKE * 4, np.float32); i.pixels.foreach_get(a); z[k] = a.reshape(BAKE, BAKE, 4)[::-1, :, :3].astype(np.float32)
    z["pos"] = z["pos"] - 5; np.savez(os.path.join(WORK, "maps.npz"), **z); pickle.dump(out, open(os.path.join(WORK, "low.pkl"), "wb")); print("MAPS", {k: (float(a.min()), float(a.max())) for k, a in z.items()})


def sky(co, no, T, rays=72, far=1.5):
    """Quota di cielo libero attorno a un punto, terreno compreso; None se il punto sta dentro un altro pezzo (un'estremità legata)."""
    u, w = (np.arange(rays) + .5) / rays, (np.arange(rays) * .61803398875) % 1; r = np.sqrt(u); t = np.cross(no, (1, 0, 0) if abs(no[0]) < .8 else (0, 1, 0)); t /= np.linalg.norm(t); b = np.cross(no, t); o = Vector(co + no * .02); shut = near = 0
    for x, y, z in zip(r * np.cos(2 * np.pi * w), r * np.sin(2 * np.pi * w), np.sqrt(1 - u)):
        d = x * t + y * b + z * no; h = T.ray_cast(o, Vector(d), far); s = h[3] if h[0] is not None else far
        if d[2] < -.02: s = min(s, max(co[2], .01) / -d[2])
        shut += 1 - min(s / far, 1); near += s < .05
    return None if near > rays * .55 else 1 - shut / rays


def mount(kit, out, mat):
    for o in list(bpy.data.objects): bpy.data.objects.remove(o)
    low = pickle.load(open(os.path.join(WORK, "low.pkl"), "rb")); items = [e for e in json.load(open(kit))["items"] if e["piece"] in low]; V, F, U, N, I = [], [], [], [], []; r = np.random.default_rng(7); tint = []
    for e in items:
        v, f, uv, no = low[e["piece"]]; M = np.array(e["matrix"]); R = np.linalg.inv(M[:3, :3]).T; b = len(V); V += (np.array(v) @ M[:3, :3].T + M[:3, 3]).tolist(); F += [[i + b for i in q] for q in f]; U += uv
        n = no @ R.T; N.append(n / np.linalg.norm(n, axis=1, keepdims=True)); I += [len(tint)] * len(f); warm = r.normal(0, .035); k = {"wrap": .10, "stone_a": .10, "stone_b": .10}.get(e["piece"], .085); tint.append(np.ones(3) if SOLO else np.clip(1 + r.normal(0, k), .80, 1.16) * np.array([1 + warm, 1, 1 - warm]))
    V, N = np.array(V), np.concatenate(N); T = BVHTree.FromPolygons(V.tolist(), F); at_v = {}; col = []; k = 0; memo = {}
    for q, i in zip(F, I):
        for j in q:
            key = (j, *np.round(N[k], 1)); memo.setdefault(key, None)
            if memo[key] is None: s = sky(V[j], N[k], T); memo[key] = -1 if s is None else s
            col.append((memo[key], i)); k += 1
    s, who = np.array(col).T; who = who.astype(int); mean = {i: (s[(who == i) & (s >= 0)].mean() if ((who == i) & (s >= 0)).any() else .5) for i in set(who)}; s = np.where(s < 0, [mean[i] * .8 for i in who], s)
    s = np.clip(.34 + .86 * s, .38, 1.0); h = V[np.array([j for q in F for j in q]), 2]; s *= 1 - .16 * np.clip(1 - h / .35, 0, 1)            # in basso il legno è sporco di terra
    c = np.ones((len(s), 4)); c[:, :3] = s[:, None] * np.array(tint)[who]; c[:, :3] = np.clip(c[:, :3], 0, 1); ob = mesh(os.path.splitext(os.path.basename(out))[0], V, F, U, N, c)
    m = bpy.data.materials.new(mat); m.use_nodes = True; ob.data.materials.append(m); ob.select_set(True)
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", use_selection=True, export_yup=True, export_normals=True, export_tangents=False, export_materials="EXPORT", export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_apply=False)
    lo, hi = V.min(0), V.max(0); print("MOUNT %s: %d triangoli, %.2f x %.2f x %.2f m, ombra media %.2f" % (os.path.basename(out), sum(len(q) - 2 for q in F), *(hi - lo), s.mean()))


if __name__ == "__main__":
    make_low() if MODE == "low" else mount(A[2], A[3], A[4])
