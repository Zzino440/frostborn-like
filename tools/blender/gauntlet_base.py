# Base «mani, armatura»: guanto d'arme a pezzi rigidi sopra un sottoguanto, in grigio (skill asset-outfit).
#   blender.exe --background <corpo v07.blend> --python tools/blender/gauntlet_base.py -- <ricetta.py> <out.glb>
# La BASE è uguale per tutti i guanti d'arme: sottoguanto = mano e avambraccio del corpo (stessa topologia e pesi)
# scostati di pochi mm; sopra, pezzi tutti rigidi (un osso per pezzo): polsino a profilo sull'avambraccio, piastra del
# dorso a campana (mano), una piastra per falange. Distanze dalla pelle e inizio del guanto: tools/blender/wear_rules.py.
# La RICETTA (tools/blender/wear_recipes/<id>.py) dà il nome del capo e le forme del suo concept: orlo arrotolato, lama
# diagonale con aletta, fascia del polso, rivetti, misure di polsino e piastre. Un guanto nuovo = una ricetta nuova, non
# uno script nuovo; un pezzo che la base non ha si aggiunge qui come pezzo facoltativo (None = assente).
# Cambiare un numero cambia le UV: la texture del capo va ridipinta (UltraTex).
import bpy, bmesh, math, sys, os
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree

PROJECT = "Z:/Zzino/Projects/My Projects/frostborn-like"
RECIPE, OUT = sys.argv[sys.argv.index("--") + 1:][:2]
NS = {"__name__": "armor_plates"}
exec(open(os.path.join(PROJECT, "tools/blender/armor_plates.py"), encoding="utf-8").read(), NS)
RULES = {"__name__": "wear_rules"}
exec(open(os.path.join(PROJECT, "tools/blender/wear_rules.py"), encoding="utf-8").read(), RULES)

# --- La base: quote lungo il braccio a partire dalle ossa, così seguono il corpo (v07 tra parentesi); arrotondate al
# millimetro, perché un micron di differenza basta a cambiare l'impacchettamento delle UV ---
CUFF_PAST_WRIST = 0.019        # il polsino finisce poco oltre il polso (0,718)
UNDER_BEFORE_WRIST = 0.049     # il sottoguanto parte dentro il polsino (0,65): prima è coperto
TIP_PAST_HAND = 0.003          # da qui (0,80) sono dita: sottoguanto più aderente
FINGER_OFF = 0.0025
FINGERS = ("indexFinger", "middleFinger", "ringFinger", "pinky")

# --- Valori di partenza: la ricetta può cambiare solo questi nomi ---
DEFAULTS = dict(
    NAME=None,                     # id del capo: oggetto, materiale e texture
    CUFF_SEG=16, CUFF_ST=6,        # polsino: segmenti attorno, stazioni lungo
    CUFF_CLEAR=(0.001, 0.004, 0.008, 0.2),  # oltre ARMOR_CLEAR: in cima, in più verso il polso, svasatura dell'orlo, su che tratto (t)
    UNDER_RATIO=0.35,              # semplificazione del sottoguanto (la mano del corpo è densa)
    THICK=0.004,                   # spessore della parete del polsino
    FINGER_PLATE=(0.10, 0.95, 0.0035, 0.0025, 75, 0.3), FINGER_GRID=(2, 3),   # None: dita senza piastre
    BELL=(-0.028, 0.092, 0.006, 0.013, 80),   # piastra del dorso: da, a (lungo la mano), scostamento in cima e in fondo, arco
    BELL_GRID=(5, 9),
    EDGE=0.003,                    # spessore visibile dei bordi di lame e piastre
    ROLL=None,                     # orlo arrotolato in cima al polsino: (raggio, lati)
    LAME=None,                     # lama diagonale: (cima t, inclinazione, scostamento, fine t)
    WING=None,                     # aletta a punta della lama sul lato del pollice: (su, fuori)
    BAND=None,                     # fascia del polso: (da t, a t, scostamento, oltre la fine del polsino in m)
    RIVET=(0.0032, 0.0022),        # rivetti a cupola: raggio, altezza
    CUFF_RIVETS=(),                # sul polsino: (t, angolo dal lato del pollice)
    LAME_RIVETS=(),                # lungo la cima della lama: angoli
    BAND_RIVETS=(),                # sulla fascia: angoli
    BELL_RIVETS=(),                # sulla piastra del dorso: (riga, colonna) della griglia
    UV_GAIN={1: 1.7, 2: 0.5},      # più texture al polsino fuori, meno a dentro e orli
)
recipe = {}
exec(open(os.path.join(PROJECT, RECIPE), encoding="utf-8").read(), recipe)
unknown = [k for k in recipe if k.isupper() and k not in DEFAULTS]
if unknown or not recipe.get("NAME"):
    raise SystemExit("BASE ricetta %s: %s" % (RECIPE, "nomi sconosciuti %s" % unknown if unknown else "manca NAME"))
globals().update(DEFAULTS)
globals().update({k: v for k, v in recipe.items() if k in DEFAULTS})
UNDER_OFF, MIN_CLEAR = RULES["UNDER"], RULES["ARMOR_CLEAR"]

body = bpy.data.objects["char_body_base_male_v07_game"]
arm = bpy.data.objects["Armature"]
bw = body.matrix_world
bones = lambda n: (arm.matrix_world @ arm.data.bones[n].head_local, arm.matrix_world @ arm.data.bones[n].tail_local)
L = RULES["lines"]()
START, CUFF_END = round(L["forearm"] + RULES["GLOVE_START"], 3), round(L["wrist"] + CUFF_PAST_WRIST, 3)
UNDER_FROM, TIP = round(L["wrist"] - UNDER_BEFORE_WRIST, 3), round(bones("B-hand.L")[1].x + TIP_PAST_HAND, 3)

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

def face(vs, out_dir, kind=3):
    f = bm.faces.new(vs); f.normal_update(); f.smooth = True; f[part] = kind
    if f.normal.dot(out_dir) < 0:
        f.normal_flip()
    return f

def vert(p, gi):
    v = bm.verts.new(p); v[deform][gi] = 1.0
    return v

def rivet(p, n, gi):
    """Cupola a 6 spicchi appoggiata sulla superficie, sullo stesso osso del pezzo."""
    t1 = n.orthogonal().normalized(); t2 = n.cross(t1)
    ring = [vert(p + n * 0.0004 + (t1 * math.cos(a) + t2 * math.sin(a)) * RIVET[0], gi)
            for a in (2 * math.pi * j / 6 for j in range(6))]
    top = vert(p + n * RIVET[1], gi)
    for j in range(6):
        f = face((ring[j], ring[(j + 1) % 6], top), n)
        f.smooth = False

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
        sec = [p for p in body_pts if abs(p.x - s * x) < 0.012 and p.x * s > 0]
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
        clear = MIN_CLEAR + CUFF_CLEAR[0] + CUFF_CLEAR[1] * t + CUFF_CLEAR[2] * max(0.0, 1 - t / CUFF_CLEAR[3]) ** 2   # orlo svasato solo in cima
        x = START + (CUFF_END - START) * t
        sec = [p for p in body_pts if abs(p.x - s * x) < 0.015 and p.x * s > 0]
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

    # superficie del polsino in coordinate (t lungo, angolo): per appoggiarci lame, orlo e rivetti
    Rr = [[(rings[i][k] - cs[i]).length for k in range(n)] for i in range(CUFF_ST)]
    def dirn(a):
        return across * math.cos(a) + front * math.sin(a)
    def surf(t, a, extra=0.0):
        fi = min(max(t, 0.0), 1.0) * (CUFF_ST - 1); i0 = min(int(fi), CUFF_ST - 2); u = fi - i0
        fk = (a % (2 * math.pi)) / (2 * math.pi) * n; k0 = int(fk) % n; w = fk - int(fk)
        r = lambda i: Rr[i][k0] * (1 - w) + Rr[i][(k0 + 1) % n] * w
        c = cs[i0] * (1 - u) + cs[i0 + 1] * u
        over = max(0.0, t - 1.0) * (CUFF_END - START)          # oltre la fine: si prosegue lungo l'asse
        return c + fore * over + dirn(a) * (r(i0) * (1 - u) + r(i0 + 1) * u + extra)
    angs = [2 * math.pi * k / n for k in range(n)]

    # orlo arrotolato: tubo attorno al bordo in cima
    if ROLL:
        radius, sides = ROLL
        tube = []
        for a in angs:
            c = surf(0.0, a, -THICK / 2); d = dirn(a)
            tube.append([vert(c + (d * math.cos(f_) - fore * math.sin(f_)) * radius, gi)
                         for f_ in (2 * math.pi * j / sides for j in range(sides))])
        for k in range(n):
            for j in range(sides):
                a, b = tube[k][j], tube[(k + 1) % n][j]
                c_, d_ = tube[(k + 1) % n][(j + 1) % sides], tube[k][(j + 1) % sides]
                mid = (a.co + c_.co) / 2
                face((a, b, c_, d_), mid - surf(0.0, angs[k], -THICK / 2))

    # lama diagonale con aletta sul lato del pollice
    phi = 0.0 if s == 1 else math.pi
    if LAME:
        l_top, l_slant, l_off, l_end = LAME
        w_up, w_out = WING or (0.0, 0.0)
        def lame_top(a):
            wing = max(0.0, math.cos(a - phi)) ** 4
            return l_top - l_slant * math.cos(a - phi) - w_up * wing, w_out * wing
        rows_t = []
        for a in angs:
            t0, out = lame_top(a)
            rows_t.append([(t0, out), (t0 + (l_end - t0) * 0.5, out * 0.3), (l_end, 0.0)])
        lame = [[vert(surf(t, a, l_off + o), gi) for (t, o) in rows_t[k]] for k, a in enumerate(angs)]
        lip = [vert(surf(rows_t[k][0][0], a, 0.001), gi) for k, a in enumerate(angs)]
        for k in range(n):
            k1 = (k + 1) % n
            for r in range(2):
                face((lame[k][r], lame[k1][r], lame[k1][r + 1], lame[k][r + 1]), dirn(angs[k]))
            face((lame[k][0], lame[k1][0], lip[k1], lip[k]), -fore)          # bordo della lama (spessore che si vede)
    # fascia del polso, sopra la lama
    if BAND:
        t_a, t_b, off_b, past = BAND
        t_end = 1.0 + past / (CUFF_END - START)
        band = [[vert(surf(t, a, off_b), gi) for t in (t_a, t_end)] for a in angs]
        band_in = [[vert(surf(t, a, off_b - EDGE), gi) for t in (t_a, t_end)] for a in angs]
        for k in range(n):
            k1 = (k + 1) % n
            face((band[k][0], band[k1][0], band[k1][1], band[k][1]), dirn(angs[k]))
            face((band[k][0], band[k1][0], band_in[k1][0], band_in[k][0]), -fore)
            face((band[k][1], band[k1][1], band_in[k1][1], band_in[k][1]), fore)
    # rivetti: sul polsino, lungo la lama, sulla fascia del polso
    for t, a in CUFF_RIVETS:
        rivet(surf(t, phi + a), dirn(phi + a), gi)
    for a in LAME_RIVETS if LAME else ():
        t0, out = lame_top(phi + a)
        rivet(surf(t0 + 0.07, phi + a, l_off + out * 0.8), dirn(phi + a), gi)
    for a in BAND_RIVETS if BAND else ():
        rivet(surf((t_a + t_end) / 2, phi + a, off_b), dirn(phi + a), gi)

def bell(start, end, gi):
    """Piastra del dorso a campana: segue il dorso della mano e si apre verso le nocche, bordo con spessore."""
    axis = (end - start).normalized()
    front = Vector((0, 0, 1)); front = (front - axis * front.dot(axis)).normalized(); across = axis.cross(front)
    a0, a1, off0, off1, arc = BELL; rows, cols = BELL_GRID
    grid, dirs = [], []
    for i in range(rows):
        r = i / (rows - 1); o = start + axis * (a0 + (a1 - a0) * r)
        row, drow = [], []
        for k in range(cols):
            u = -1 + 2 * k / (cols - 1); th = math.radians(arc) * u
            d = front * math.cos(th) + across * math.sin(th)
            hit = tree.ray_cast(o, d)[0] or tree.find_nearest(o + d * 0.1)[0]
            row.append(hit + d * (off0 + (off1 - off0) * r * r + 0.0015 * (1 - u * u))); drow.append(d)
        grid.append(row); dirs.append(drow)
    vs = [[vert(p, gi) for p in row] for row in grid]
    for i in range(rows - 1):
        for k in range(cols - 1):
            face((vs[i][k], vs[i + 1][k], vs[i + 1][k + 1], vs[i][k + 1]), dirs[i][k])
    ring = ([(0, k) for k in range(cols)] + [(i, cols - 1) for i in range(1, rows)]
            + [(rows - 1, k) for k in range(cols - 2, -1, -1)] + [(i, 0) for i in range(rows - 2, 0, -1)])
    inn = {ik: vert(grid[ik[0]][ik[1]] - dirs[ik[0]][ik[1]] * EDGE, gi) for ik in ring}
    center = sum((p for row in grid for p in row), Vector()) / (rows * cols)
    for j in range(len(ring)):
        a, b = ring[j], ring[(j + 1) % len(ring)]
        mid = (grid[a[0]][a[1]] + grid[b[0]][b[1]]) / 2
        face((vs[a[0]][a[1]], vs[b[0]][b[1]], inn[b], inn[a]), mid - center)
    for (i, k) in BELL_RIVETS:
        rivet(grid[i][k] + dirs[i][k] * 0.0003, dirs[i][k], gi)

for s, side in ((1, "L"), (-1, "R")):
    cuff(s, side)
    wrist, tip = bones("B-hand." + side)
    bm.faces.ensure_lookup_table(); n0 = len(bm.faces)
    if BELL:
        bell(wrist, tip, g.vertex_groups["B-hand." + side].index)
    names = ["B-%s0%d.%s" % (f, n, side) for f in FINGERS for n in (1, 2, 3)] + ["B-thumb0%d.%s" % (n, side) for n in (2, 3)]
    for name in names if FINGER_PLATE else ():
        h, t_ = bones(name)
        L = (t_ - h).length
        spec = (FINGER_PLATE[0] * L, FINGER_PLATE[1] * L) + FINGER_PLATE[2:]
        NS["_arm_lame"](bm, deform, g, shell, h, t_, spec, FINGER_GRID, 1.0, bone=name)
    bm.faces.ensure_lookup_table()
    for f in bm.faces[n0:]:
        f[part] = 3

# ogni pezzo rigido sta su un osso solo: così ruota intero e non si stira né si buca (i buchi delle prove del 2026-12-13
# venivano da pezzi rigidi con i pesi della pelle)
rigid = {v for f in bm.faces if f[part] != 0 for v in f.verts}
loose = [v for v in rigid if len(v[deform]) != 1 or abs(v[deform].values()[0] - 1.0) > 1e-6]
if loose:
    raise SystemExit("BASE %d vertici di pezzi rigidi con più ossa: ogni pezzo rigido va su un osso solo" % len(loose))
print("BASE pezzi rigidi: %d vertici, ognuno su un osso solo" % len(rigid))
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
img = bpy.data.images.new(NAME + "_color", 1024, 1024); img.pixels[:] = [0.5, 0.5, 0.5, 1.0] * (1024 * 1024)
img.filepath_raw = OUT[:-4] + "_color.png"; img.file_format = "PNG"; img.save()
mat = bpy.data.materials.new(NAME); mat.use_nodes = True
nt = mat.node_tree; bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
tex = nt.nodes.new("ShaderNodeTexImage"); tex.image = img
nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
g.data.materials.clear(); g.data.materials.append(mat)
g.name = g.data.name = NAME
g.modifiers.new("Armature", "ARMATURE").object = arm
g.parent = body.parent; g.matrix_world = Matrix()
tris = sum(len(p.vertices) - 2 for p in g.data.polygons)
print("BASE guanto d'arme %s: %d triangoli (sottoguanto %d; guida mani %d)" % (NAME, tris, under_tris, RULES["TRIS"]["hands"]))
bpy.ops.object.select_all(action="DESELECT")
arm.select_set(True); g.select_set(True); bpy.context.view_layer.objects.active = arm
bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", use_selection=True, export_animations=False,
                          export_skins=True, export_yup=True)
bpy.ops.wm.save_as_mainfile(filepath=OUT[:-4] + ".blend", copy=True)
print("BASE →", OUT)
