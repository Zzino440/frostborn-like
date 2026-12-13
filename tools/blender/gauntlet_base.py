# Mesh di base del guanto d'arme (slot mani, strato armatura), in grigio.
# blender.exe --background <corpo v07.blend> --python gauntlet_base.py -- out.glb
# Strato sotto: mano e avambraccio del corpo (stessa topologia e pesi) scostati di pochi mm.
# Strato sopra, tutto rigido (un osso per pezzo): polsino a profilo sull'avambraccio, piastra del dorso sulla mano,
# una piastra per falange.
import bpy, bmesh, math, sys, os
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree

PROJECT = "Z:/Zzino/Projects/My Projects/frostborn-like"
OUT = sys.argv[sys.argv.index("--") + 1]
NS = {"__name__": "armor_plates"}
exec(open(os.path.join(PROJECT, "tools/blender/armor_plates.py"), encoding="utf-8").read(), NS)

START, CUFF_END = 0.552, 0.718      # polsino: da dentro la finestra delle regole a poco oltre il polso
UNDER_OFF, FINGER_OFF, TIP = 0.004, 0.0025, 0.80
UNDER_FROM = 0.65                  # il sottoguanto parte dentro il polsino (prima è coperto)
CUFF_SEG, CUFF_ST = 16, 6
UNDER_RATIO = 0.35                 # semplificazione del sottoguanto (la mano del corpo è densa)
THICK = 0.004
MIN_CLEAR = 0.010                  # distanza minima dalla pelle in ogni direzione (oltre lo spessore)
HAND_PLATE = (-0.010, 0.100, 0.006, 0.006, 75, 0.35)
HAND_GRID = (7, 9)
FINGER_PLATE = (0.10, 0.95, 0.0035, 0.0025, 75, 0.3)
FINGER_GRID = (3, 4)
FINGERS = ("indexFinger", "middleFinger", "ringFinger", "pinky")

body = bpy.data.objects["char_body_base_male_v07_game"]
arm = bpy.data.objects["Armature"]
bw = body.matrix_world
bones = lambda n: (arm.matrix_world @ arm.data.bones[n].head_local, arm.matrix_world @ arm.data.bones[n].tail_local)

# --- strato sotto ---
g = body.copy(); g.data = body.data.copy(); bpy.context.collection.objects.link(g)
if g.data.shape_keys:
    g.shape_key_clear()
g.modifiers.clear()
g.parent = None
g.data.transform(bw); g.matrix_world = Matrix()
bm = bmesh.new(); bm.from_mesh(g.data)
bmesh.ops.delete(bm, geom=[f for f in bm.faces if any(abs(v.co.x) < UNDER_FROM for v in f.verts)], context="FACES")
bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
bm.normal_update()
for v in bm.verts:
    v.co += v.normal * (FINGER_OFF if abs(v.co.x) > TIP else UNDER_OFF)
bm.to_mesh(g.data); bm.free()
dec = g.modifiers.new("Decimate", "DECIMATE"); dec.ratio = UNDER_RATIO
with bpy.context.temp_override(object=g, active_object=g, selected_objects=[g]):
    bpy.ops.object.modifier_apply(modifier=dec.name)
bm = bmesh.new(); bm.from_mesh(g.data)
under_tris = sum(len(f.verts) - 2 for f in bm.faces)
deform = bm.verts.layers.deform.verify()
part = bm.faces.layers.int.new("part")       # 0 sottoguanto, 1 polsino fuori, 2 polsino dentro e orli, 3 piastre
uvl = bm.loops.layers.uv.verify()
bm.verts.ensure_lookup_table()
tree = BVHTree.FromBMesh(bm)
kd = KDTree(len(bm.verts))
for v in bm.verts:
    kd.insert(v.co, v.index)
kd.balance()
shell = (tree, kd, [dict(v[deform]) for v in bm.verts])

# --- polsino: profilo attorno all'asse dell'avambraccio, rigido su B-forearm ---
body_pts = [bw @ v.co for v in body.data.vertices]
def cuff(s, side):
    elbow, wrist = bones("B-forearm." + side)[0], bones("B-hand." + side)[0]
    fore = (wrist - elbow).normalized()
    front = Vector((0, 0, 1)); front = (front - fore * front.dot(fore)).normalized()
    across = fore.cross(front)
    gi = g.vertex_groups["B-forearm." + side].index
    raw = []                                  # sezione del corpo per stazione (rumorosa: polso, pollice)
    for i in range(CUFF_ST):
        x = START + (CUFF_END - START) * i / (CUFF_ST - 1)
        sec = [p for p in body_pts if abs(p.x - s * x) < 0.012 and p.x * s > 0.4]
        c = sum(sec, Vector()) / len(sec)
        raw.append((c, max(abs((p - c).dot(across)) for p in sec), max(abs((p - c).dot(front)) for p in sec)))
    def fit(vals):                            # retta ai minimi quadrati sulle stazioni: polsino a tronco di cono pulito
        n_ = len(vals); ts = [i / (n_ - 1) for i in range(n_)]; mt = sum(ts) / n_; mv = sum(vals, vals[0] * 0) / n_
        k_ = sum(((t - mt) * (v - mv) for t, v in zip(ts, vals)), vals[0] * 0) / sum((t - mt) ** 2 for t in ts)
        return [mv + k_ * (t - mt) for t in ts]
    cs, rys, rzs = fit([r[0] for r in raw]), fit([r[1] for r in raw]), fit([r[2] for r in raw])
    rings = []
    for i in range(CUFF_ST):
        t = i / (CUFF_ST - 1)
        clear = 0.011 + 0.004 * t + 0.008 * max(0.0, 1 - t / 0.2) ** 2   # orlo svasato solo in cima
        x = START + (CUFF_END - START) * t
        sec = [p for p in body_pts if abs(p.x - s * x) < 0.015 and p.x * s > 0.4]
        ring = []
        for k in range(CUFF_SEG):
            ang = 2 * math.pi * k / CUFF_SEG
            d = across * math.cos(ang) + front * math.sin(ang)
            r_ell = ((rys[i] + clear) * math.cos(ang)) ** 2 + ((rzs[i] + clear) * math.sin(ang)) ** 2
            # pelle in quella direzione (settore di ±1,5 segmenti): l'ellisse sta dentro il riquadro, la pelle no
            skin = max([(q - cs[i]).dot(d) for q in sec
                        if (q - cs[i] - fore * (q - cs[i]).dot(fore)).normalized().dot(d) > math.cos(1.5 * 2 * math.pi / CUFF_SEG)] or [0])
            ring.append(cs[i] + d * max(math.sqrt(r_ell), skin + MIN_CLEAR))
        rings.append(ring)
    def inner(ring):
        c = sum(ring, Vector()) / len(ring)
        return [p + (c - p).normalized() * THICK for p in ring]
    outer = [[bm.verts.new(p) for p in r] for r in rings]
    inn = [[bm.verts.new(p) for p in inner(r)] for r in rings]   # parete interna anello per anello (dritta sbucava fuori)
    for row in outer + inn:
        for v in row:
            v[deform][gi] = 1.0
    def quad(a, b, c_, d, out_dir, kind=2, uv=None):
        f = bm.faces.new((a, b, c_, d)); f.normal_update(); f.smooth = True
        f[part] = kind
        if f.normal.dot(out_dir) < 0:
            f.normal_flip()
        if uv:
            for lp in f.loops:
                lp[uvl].uv = uv[lp.vert]
    n = CUFF_SEG
    circ = sum((rings[CUFF_ST // 2][k] - rings[CUFF_ST // 2][(k + 1) % n]).length for k in range(n))
    step = (CUFF_END - START) / (CUFF_ST - 1)
    for i in range(CUFF_ST - 1):
        cc = sum(rings[i], Vector()) / n
        for k in range(n):
            a, b = outer[i][k], outer[i][(k + 1) % n]
            c_, d = outer[i + 1][(k + 1) % n], outer[i + 1][k]
            uv = {a: (k / n * circ, i * step), b: ((k + 1) / n * circ, i * step),
                  c_: ((k + 1) / n * circ, (i + 1) * step), d: (k / n * circ, (i + 1) * step)}
            quad(a, b, c_, d, a.co - cc, 1, uv)
    cc = sum(rings[0], Vector()) / n
    for i in range(CUFF_ST - 1):
        for k in range(n):
            quad(inn[i][k], inn[i][(k + 1) % n], inn[i + 1][(k + 1) % n], inn[i + 1][k], sum(rings[i], Vector()) / n - rings[i][k])
    for k in range(n):  # orli con spessore
        quad(outer[0][k], outer[0][(k + 1) % n], inn[0][(k + 1) % n], inn[0][k], -fore)
        quad(outer[-1][k], outer[-1][(k + 1) % n], inn[-1][(k + 1) % n], inn[-1][k], fore)

for s, side in ((1, "L"), (-1, "R")):
    cuff(s, side)
    wrist, tip = bones("B-hand." + side)
    bm.faces.ensure_lookup_table(); n0 = len(bm.faces)
    NS["_arm_lame"](bm, deform, g, shell, wrist, tip, HAND_PLATE, HAND_GRID, 1.0, bone="B-hand." + side)
    names = ["B-%s0%d.%s" % (f, n, side) for f in FINGERS for n in (1, 2, 3)] + ["B-thumb0%d.%s" % (n, side) for n in (2, 3)]
    for name in names:
        h, t_ = bones(name)
        L = (t_ - h).length
        spec = (FINGER_PLATE[0] * L, FINGER_PLATE[1] * L) + FINGER_PLATE[2:]
        NS["_arm_lame"](bm, deform, g, shell, h, t_, spec, FINGER_GRID, 1.0, bone=name)
    bm.faces.ensure_lookup_table()
    for f in bm.faces[n0:]:
        f[part] = 3

bm.to_mesh(g.data); bm.free()
# UV: il polsino resta srotolato come un cilindro (striscia unica), il resto a isole proiettate; poi scala uniforme e impacchettate
pa = g.data.attributes["part"].data
bpy.context.view_layer.objects.active = g; g.select_set(True)
bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="DESELECT"); bpy.ops.object.mode_set(mode="OBJECT")
pa = g.data.attributes["part"].data
for poly in g.data.polygons:
    poly.select = pa[poly.index].value != 1
bpy.ops.object.mode_set(mode="EDIT")
bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=0.0, scale_to_bounds=False, correct_aspect=True)
bpy.ops.mesh.select_all(action="SELECT")
bpy.ops.uv.select_all(action="SELECT")
bpy.ops.uv.average_islands_scale()
bpy.ops.object.mode_set(mode="OBJECT")
UV_GAIN = {1: 1.7, 2: 0.5}                   # più texture al polsino fuori, meno a dentro e orli
uvd = g.data.uv_layers.active.data
pa = g.data.attributes["part"].data         # dopo il cambio di modo i dati si spostano
for kind, gain in UV_GAIN.items():
    faces = [p for p in g.data.polygons if pa[p.index].value == kind]
    loops = [i for p in faces for i in p.loop_indices]
    for i in loops:
        uvd[i].uv *= gain
bpy.ops.object.mode_set(mode="EDIT")
bpy.ops.mesh.select_all(action="SELECT")
bpy.ops.uv.select_all(action="SELECT")
bpy.ops.uv.pack_islands(rotate=True, margin=0.006)
bpy.ops.object.mode_set(mode="OBJECT")
img = bpy.data.images.new("wear_bracers_huscarl_color", 1024, 1024); img.pixels[:] = [0.5, 0.5, 0.5, 1.0] * (1024 * 1024)
img.filepath_raw = OUT[:-4] + "_color.png"; img.file_format = "PNG"; img.save()
mat = bpy.data.materials.new("wear_bracers_huscarl"); mat.use_nodes = True
nt = mat.node_tree; bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
tex = nt.nodes.new("ShaderNodeTexImage"); tex.image = img
nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
g.data.materials.clear(); g.data.materials.append(mat)
g.name = g.data.name = "wear_bracers_huscarl"
g.modifiers.new("Armature", "ARMATURE").object = arm
g.parent = body.parent; g.matrix_world = Matrix()
tris = sum(len(p.vertices) - 2 for p in g.data.polygons)
print("BASE guanto d'arme: %d triangoli (sottoguanto %d)" % (tris, under_tris))
bpy.ops.object.select_all(action="DESELECT")
arm.select_set(True); g.select_set(True); bpy.context.view_layer.objects.active = arm
bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", use_selection=True, export_animations=False,
                          export_skins=True, export_yup=True)
bpy.ops.wm.save_as_mainfile(filepath=OUT[:-4] + ".blend", copy=True)
print("BASE →", OUT)
