"""Capo intero da Tripo (skill asset-outfit → references/capo-singolo.md): messo sul corpo SENZA
deformarlo. Scala uniforme e spostamento presi dalle viste del concept bloccato (come meshy_fit_simple.py), pesi copiati
dalla pelle, materiale e texture di Tripo tenuti. Poi le due correzioni trovate sul torso huscarl v07:
spallacci rigidi per pezzo (sempre, sul torso) e manica riportata in asse col braccio (solo con --sleeve-axis, perché
sposta la manica: prima guarda la riga SLEEVE e chiedi all'utente).

  blender.exe --background art/blender/characters/char_body_base_male_v09.blend --python tools/blender/tripo_fit.py -- \
      <tripo.glb|fbx> <front.png> <side.png> <body_views.txt> <out_dir> --name wear_mail_huscarl [--sleeve-axis] [--tex 1024]

Scrive in <out_dir>: <name>_hires.glb (texture di Tripo intere, per l'icona), <name>_<tex>.glb (da dare a
tools/finish_wear.py) e <name>_fit.blend (file di lavoro, da aprire in Blender per i ritocchi a mano via MCP).
Righe: PLACE (scala e spostamento), SKIN (pelle fuori dal capo a riposo), WEIGHTS, PAULDRON (pezzi resi rigidi),
SLEEVE (scarto della manica dall'osso, in mm, al gomito e al polso), MOVE (spostamento massimo dei vertici).
"""
import argparse, os, re, sys

import bpy
import numpy as np
from mathutils import Vector, kdtree
from mathutils.bvhtree import BVHTree

BODY = "char_body_base_male_v09_game"
PAULDRON_ARM = 0.65    # quota del braccio nello spallaccio rigido (il resto alla spalla): al 100% sul braccio la piastra
#                        gira in verticale e scopre la spalla, a 0,5 resta ad ala (meshy_fit_simple.py)
PAULDRON_R = 0.16      # pezzo dello spallaccio: centro entro 16 cm dalla testa dell'omero e sopra di essa
PART_MIN = 80          # sotto questi vertici è un rivetto: prende i pesi del pezzo su cui sta
RIVET_GAP = 0.02       # rivetto sullo spallaccio se il suo centro è entro 2 cm dalla piastra
SLICE = 0.04           # manica: sezioni di 4 cm lungo il braccio
SLEEVE_RAMP = (0.06, 0.21)  # manica: correzione da 0 a piena tra 6 e 21 cm oltre la testa dell'omero (la cima resta
#                             attaccata al busto sotto lo spallaccio)

argv = sys.argv[sys.argv.index("--") + 1:]
ap = argparse.ArgumentParser()
ap.add_argument("src"); ap.add_argument("front"); ap.add_argument("side"); ap.add_argument("views"); ap.add_argument("out")
ap.add_argument("--name", required=True)
ap.add_argument("--sleeve-axis", action="store_true")
ap.add_argument("--tex", type=int, default=1024)
a = ap.parse_args(argv)
os.makedirs(a.out, exist_ok=True)


def extent(path):
    im = bpy.data.images.load(path)
    w, h = im.size
    px = (np.array(im.pixels[:], np.float32).reshape(h, w, 4)[::-1, :, :3] * 255).astype(int)
    bg = px[5:20, 5:20].reshape(-1, 3).mean(0)
    ys, xs = np.where(np.abs(px - bg).sum(2) > 40)
    return xs.min(), xs.max(), ys.min(), ys.max()


# 1. sul corpo: scala uniforme e spostamento dall'ingombro delle viste (stessa camera dei render del corpo)
txt = open(a.views, encoding="utf-8").read()
mpp = float(re.search(r"([\d.]+) mm/px", txt).group(1)) / 1000
cen = [float(v) for v in re.search(r"centro inquadratura[^:]*: \(([^)]*)\)", txt).group(1).split(",")]
half = int(re.search(r"risoluzione (\d+) px", txt).group(1)) // 2
fx0, fx1, fy0, fy1 = extent(a.front)
sx0, sx1, _, _ = extent(a.side)
target_w = (fx1 - fx0) * mpp
target = np.array([cen[0] + ((fx0 + fx1) / 2 - half) * mpp, cen[1] + ((sx0 + sx1) / 2 - half) * mpp,
                   cen[2] + (half - fy0) * mpp])

body = bpy.data.objects[BODY]
arm = bpy.data.objects["Armature"]
arm.data.pose_position = "REST"
before = set(bpy.data.objects)
(bpy.ops.import_scene.fbx if a.src.lower().endswith(".fbx") else bpy.ops.import_scene.gltf)(filepath=a.src)
obj = next(o for o in bpy.data.objects if o not in before and o.type == "MESH")
for o in [o for o in bpy.data.objects if o not in before and o is not obj]:
    bpy.data.objects.remove(o)
mw = obj.matrix_world.copy(); obj.parent = None; obj.data.transform(mw); obj.matrix_world.identity()
obj.name = obj.data.name = a.name
me = obj.data
vs = np.array([v.co[:] for v in me.vertices])
lo, hi = vs.min(0), vs.max(0)
s = target_w / (hi[0] - lo[0])
c = (lo + hi) / 2
off = target - np.array([c[0] * s, c[1] * s, hi[2] * s])
placed = vs * s + off
me.vertices.foreach_set("co", placed.astype(np.float32).ravel()); me.update()
print(f"PLACE scala_uniforme={s:.4f} spostamento={np.round(off, 4)} ingombro_m={np.round(placed.max(0) - placed.min(0), 3)}"
      f" da z={placed[:, 2].min():.3f} a z={placed[:, 2].max():.3f}")

# pelle fuori dal capo a riposo (vertici del corpo entro 8 cm dal capo, dal lato esterno): dove il capo nasconde il
# corpo (hides del .tres) non si vede; altrove va guardata nel viewer
deps = bpy.context.evaluated_depsgraph_get()
bvh = BVHTree.FromObject(obj, deps)
near = out = 0
for v in body.data.vertices:
    p = body.matrix_world @ v.co
    if not (placed[:, 2].min() < p.z < placed[:, 2].max()):
        continue
    loc, nrm, _, _ = bvh.find_nearest(p, 0.08)
    if loc is not None:
        near += 1; out += (p - loc).dot(nrm) > 0.002
print(f"SKIN vertici del corpo vicini al capo={near} fuori={out} ({100 * out / max(near, 1):.1f}%)")

# 2. pesi copiati dalla pelle (nessun vertice mosso)
for g in body.vertex_groups:
    obj.vertex_groups.new(name=g.name)
bpy.context.view_layer.objects.active = obj
dt = obj.modifiers.new("dt", "DATA_TRANSFER")
dt.object = body; dt.use_vert_data = True; dt.data_types_verts = {"VGROUP_WEIGHTS"}
dt.vert_mapping = "POLYINTERP_NEAREST"; dt.layers_vgroup_select_src = "ALL"; dt.layers_vgroup_select_dst = "NAME"
bpy.ops.object.modifier_apply(modifier=dt.name)
used = {g.group for v in me.vertices for g in v.groups if g.weight > 0}
for g in [g for g in obj.vertex_groups if g.index not in used]:
    obj.vertex_groups.remove(g)
G = {g.name: g for g in obj.vertex_groups}


def weights(i):
    return {obj.vertex_groups[g.group].name: g.weight for g in me.vertices[i].groups}


def set_weights(i, w):
    for g in list(me.vertices[i].groups):
        obj.vertex_groups[g.group].remove([i])
    for n, x in w.items():
        if x > 1e-4:
            G[n].add([i], x, "REPLACE")


# pezzi veri del capo: isole con le cuciture UV unite per posizione (nel glb i vertici sono divisi sulle cuciture)
n = len(me.vertices)
par = list(range(n))


def root(i):
    while par[i] != i:
        par[i] = par[par[i]]; i = par[i]
    return i


for e in me.edges:
    par[root(e.vertices[0])] = root(e.vertices[1])
kd = kdtree.KDTree(n)
for v in me.vertices:
    kd.insert(v.co, v.index)
kd.balance()
for v in me.vertices:
    for _, j, _ in kd.find_range(v.co, 1e-5):
        par[root(v.index)] = root(j)
parts = {}
for i in range(n):
    parts.setdefault(root(i), []).append(i)
P = {k: np.array([me.vertices[i].co[:] for i in vs]) for k, vs in parts.items()}
print(f"WEIGHTS pezzi={len(parts)} gruppi_ossa={len(obj.vertex_groups)}")


def bone(name):
    b = arm.data.bones[name]
    return arm.matrix_world @ b.head_local, arm.matrix_world @ b.tail_local


# 3. spallacci rigidi per pezzo: col capo pesato in posa a T e i pesi della pelle, la piastra va da 0 a 1 sul braccio e
#    col braccio giù si stira a cupola. Pezzo oltre la testa dell'omero: 0,65 braccio + 0,35 spalla; pezzo verso il
#    collo: tutto sulla spalla; rivetti coi pesi del punto più vicino della piastra su cui stanno.
big = [k for k, vs in parts.items() if len(vs) >= PART_MIN]
for side in ("L", "R"):
    sh, el = bone("B-upperArm." + side)[0], bone("B-forearm." + side)[0]
    sg = 1.0 if sh.x > 0 else -1.0
    sleeves = {k for k in big if (P[k][:, 0] * sg).max() > el.x * sg}
    plates = [k for k in big if k not in sleeves
              and np.linalg.norm(P[k].mean(0) - np.array(sh[:])) < PAULDRON_R and P[k].mean(0)[2] > sh.z]
    arm_w = {"B-upperArm." + side: PAULDRON_ARM, "B-shoulder." + side: 1 - PAULDRON_ARM}
    desc = []
    for k in plates:
        outer = P[k].mean(0)[0] * sg >= sh.x * sg
        for i in parts[k]:
            set_weights(i, arm_w if outer else {"B-shoulder." + side: 1.0})
        desc.append(f"{len(parts[k])}v {'braccio 0,65' if outer else 'spalla'}")
    rivets = 0
    if plates:
        pk = kdtree.KDTree(sum(len(parts[k]) for k in plates))
        m = 0
        for k in plates:
            for i in parts[k]:
                pk.insert(me.vertices[i].co, m); m += 1
        pk.balance()
        idx = [i for k in big for i in parts[k]]  # il rivetto segue il pezzo su cui sta davvero (piastra o schiena)
        ak = kdtree.KDTree(len(idx))
        for m, i in enumerate(idx):
            ak.insert(me.vertices[i].co, m)
        ak.balance()
        for k, vs in parts.items():
            if len(vs) < PART_MIN and pk.find(Vector(P[k].mean(0)))[2] < RIVET_GAP:
                    w = weights(idx[ak.find(Vector(P[k].mean(0)))[1]])
                    for i in vs:
                        set_weights(i, w)
                    rivets += 1
    print(f"PAULDRON {side}: pezzi {desc or 'nessuno'}, rivetti {rivets}")

# 4. manica in asse col braccio: scarto (y, avanti-dietro) del centro di ogni sezione dall'osso; con --sleeve-axis le
#    sezioni si spostano indietro dello scarto (forma delle sezioni invariata), sfumando a 0 verso la cima della manica
before_move = np.array([v.co[:] for v in me.vertices])
for side in ("L", "R"):
    chain = [bone(f"B-{b}.{side}") for b in ("upperArm", "forearm", "hand")]
    sh, el, wr = chain[0][0], chain[1][0], chain[2][0]
    sg = 1.0 if sh.x > 0 else -1.0
    sleeves = [k for k in big if (P[k][:, 0] * sg).max() > el.x * sg]
    if not sleeves:
        continue

    def bone_y(x):
        for h, t in chain:
            if min(h.x, t.x) <= x <= max(h.x, t.x):
                return h.y + (t.y - h.y) * (x - h.x) / (t.x - h.x)
        return chain[-1][1].y

    for k in sleeves:
        xs = P[k][:, 0] * sg
        mids, offs = [], []
        x = xs.min()
        while x < xs.max():
            m = (xs >= x) & (xs < x + SLICE)
            if m.sum() > 6:
                cx = P[k][m, 0].mean()
                mids.append(cx * sg); offs.append(P[k][m, 1].mean() - bone_y(cx))
            x += SLICE
        mids, offs = np.array(mids), np.array(offs)
        # una retta sul braccio e una sull'avambraccio, unite al gomito: segue la manica piegata senza seguire il rumore
        # delle singole sezioni (con la media mobile restavano 9 mm di scarto)
        ex = el.x * sg
        up, lo_ = mids < ex, mids >= ex
        fu = np.polyfit(mids[up], offs[up], 1) if up.sum() > 1 else np.array([0.0, offs[up].mean() if up.any() else 0.0])
        fl = np.polyfit(mids[lo_], offs[lo_], 1) if lo_.sum() > 1 else fu
        knots = np.array([mids.min(), ex, mids.max()])
        vals = np.array([np.polyval(fu, knots[0]), (np.polyval(fu, ex) + np.polyval(fl, ex)) / 2, np.polyval(fl, knots[2])])
        mids, sm = knots, vals
        at = lambda x: np.interp(x, mids, sm) * 1000
        print(f"SLEEVE {side} ({len(parts[k])}v): scarto in avanti(-)/indietro(+) mm braccio {at((sh.x + el.x) / 2 * sg):+.0f},"
              f" gomito {at(el.x * sg):+.0f}, polso {at(wr.x * sg):+.0f}" + ("" if a.sleeve_axis else " (non corretto)"))
        if a.sleeve_axis:
            r0, r1 = sh.x * sg + SLEEVE_RAMP[0], sh.x * sg + SLEEVE_RAMP[1]
            for i in parts[k]:
                co = me.vertices[i].co
                ramp = min(1.0, max(0.0, (co.x * sg - r0) / (r1 - r0)))
                co.y -= float(np.interp(co.x * sg, mids, sm)) * ramp
            Q = np.array([me.vertices[i].co[:] for i in parts[k]])
            res = []
            for x0 in np.arange(el.x * sg, wr.x * sg, SLICE):
                msk = (Q[:, 0] * sg >= x0) & (Q[:, 0] * sg < x0 + SLICE)
                if msk.sum() > 6:
                    res.append(abs(Q[msk, 1].mean() - bone_y(Q[msk, 0].mean())) * 1000)
            print(f"SLEEVE {side} dopo: scarto massimo dal gomito al polso {max(res):.0f} mm")
me.update()
moved = np.abs(np.array([v.co[:] for v in me.vertices]) - before_move).max() * 1000
print(f"MOVE spostamento massimo dei vertici dopo la posa: {moved:.1f} mm")

# 5. armatura, export: versione alta con le texture di Tripo intere, poi texture ridotte per il gioco
mw = obj.matrix_world.copy()
obj.parent = arm; obj.matrix_parent_inverse = arm.matrix_world.inverted(); obj.matrix_world = mw
obj.modifiers.new("Armature", "ARMATURE").object = arm


def export(path):
    for o in bpy.data.objects:
        o.select_set(False)
    arm.select_set(True); obj.select_set(True)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_animations=False)
    print("EXPORT ->", path)


bpy.ops.wm.save_as_mainfile(filepath=os.path.join(a.out, f"{a.name}_fit.blend"), copy=True)
export(os.path.join(a.out, f"{a.name}_hires.glb"))
for im in {nd.image for m in me.materials if m and m.node_tree for nd in m.node_tree.nodes if nd.type == "TEX_IMAGE" and nd.image}:
    if max(im.size) > a.tex:
        im.scale(a.tex, a.tex)
export(os.path.join(a.out, f"{a.name}_{a.tex}.glb"))
