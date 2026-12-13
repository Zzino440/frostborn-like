"""Capo Meshy fatto da viste disegnate sul corpo bloccato (docs/meshy.md, «concept bloccato»): solo spostamento e
scala uniforme presi dalle immagini, pesi copiati dalla pelle, pelle che buca spinta fuori. Niente ricerca per pezzi.

  blender.exe --background art/blender/characters/char_body_base_male_v07.blend --python tools/blender/meshy_fit_simple.py -- \
      <meshy.glb> <front.png> <side.png> <body_views.txt> <out.glb> --name wear_mail_huscarl [--tris 8000]

<front.png>/<side.png> le viste mandate a Meshy (fondo uniforme, stessa camera dei render del corpo): l'ingombro del
capo in pixel, con scala e centro di body_views.txt, dà la sua misura in metri sul corpo.
"""
import argparse, os, re, sys

import bmesh
import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

BODY = "char_body_base_male_v07_game"
PUSH = 0.012   # distanza minima dalla pelle dopo la spinta (m)
HIGH_TRIS = 500000
COLLAR_UP = 0.03     # collarino: al più 3 cm sopra la base del collo (B-neck)
SLEEVE_MAX = 0.03    # maniche: al più 3 cm dalla pelle (Meshy le gonfiava fino a 13)
PAULDRON_R = 0.16    # spallaccio: entro 16 cm dalla testa dell'omero, sopra di essa…
PAULDRON_OFF = 0.025 # …e staccato dalla pelle più di 2,5 cm (la manica di maglia aderisce, la piastra no)
SKIRT_PUSH = 0.02    # gonna: 2 cm dalle cosce (in corsa la coscia avanza dentro la gonna)
SKIRT_LEG = 0.15     # gonna: quota della coscia propria…
SKIRT_MIX = 0.15     # …e della media delle due cosce; il resto al bacino

p = argparse.ArgumentParser()
for k in ("glb", "front", "side", "views", "out"):
    p.add_argument(k)
p.add_argument("--name", required=True)
p.add_argument("--tris", type=int, default=5000)
p.add_argument("--tex", type=int, default=1024)
a = p.parse_args(sys.argv[sys.argv.index("--") + 1:])


def extent(path):
    im = bpy.data.images.load(path)
    w, h = im.size
    px = (np.array(im.pixels[:], np.float32).reshape(h, w, 4)[::-1, :, :3] * 255).astype(int)  # Blender: righe dal basso
    bg = px[5:20, 5:20].reshape(-1, 3).mean(0)
    ys, xs = np.where(np.abs(px - bg).sum(2) > 40)
    return xs.min(), xs.max(), ys.min(), ys.max()


txt = open(a.views, encoding="utf-8").read()
mpp = float(re.search(r"([\d.]+) mm/px", txt).group(1)) / 1000
cen = [float(v) for v in re.search(r"centro inquadratura[^:]*: \(([^)]*)\)", txt).group(1).split(",")]
fx0, fx1, fy0, fy1 = extent(a.front)
sx0, sx1, _, _ = extent(a.side)
half = 512
# vista davanti: x immagine = +x mondo; vista di lato (da +x): x immagine = +y mondo
target_w = (fx1 - fx0) * mpp
target_top = cen[2] + (half - fy0) * mpp
target_cx = cen[0] + ((fx0 + fx1) / 2 - half) * mpp
target_cy = cen[1] + ((sx0 + sx1) / 2 - half) * mpp

body = bpy.data.objects[BODY]
arm = bpy.data.objects["Armature"]
arm.data.pose_position = "REST"
before = set(bpy.data.objects)
bpy.ops.import_scene.gltf(filepath=a.glb)
high = next(o for o in bpy.data.objects if o not in before and o.type == "MESH")
for o in [o for o in bpy.data.objects if o not in before and o is not high]:
    bpy.data.objects.remove(o)
mw = high.matrix_world.copy(); high.parent = None; high.data.transform(mw); high.matrix_world.identity()
for ca in list(high.data.color_attributes):
    high.data.color_attributes.remove(ca)
vs = np.array([v.co[:] for v in high.data.vertices])
lo, hi = vs.min(0), vs.max(0)
s = target_w / (hi[0] - lo[0])
c = (lo + hi) / 2
off = np.array([target_cx, target_cy, target_top]) - np.array([c[0] * s, c[1] * s, hi[2] * s])
high.data.vertices.foreach_set("co", (vs * s + off).astype(np.float32).ravel())
high.data.update()


def decimate(o, n):
    m = o.modifiers.new("d", "DECIMATE")
    m.ratio = min(1.0, n / max(1, len(o.data.polygons)))
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.modifier_apply(modifier=m.name)


decimate(high, HIGH_TRIS)  # versione alta per il bake: basta mezzo milione di triangoli
obj = high.copy(); obj.data = high.data.copy(); bpy.context.scene.collection.objects.link(obj)
# riduzione a scalini (un salto unico da 500 k a 6 k lasciava punte e triangoli rotti), poi via i triangoli
# degeneri e una levigatura che conserva il volume: il dettaglio fine torna con la normal map
for n in (60000, 15000, a.tris):
    decimate(obj, n)
bm = bmesh.new(); bm.from_mesh(obj.data)
bmesh.ops.dissolve_degenerate(bm, edges=bm.edges, dist=0.002)
bmesh.ops.triangulate(bm, faces=bm.faces)
bm.to_mesh(obj.data); bm.free()
sm = obj.modifiers.new("ls", "LAPLACIANSMOOTH")
sm.lambda_factor = 0.4; sm.iterations = 4; sm.use_volume_preserve = True; sm.use_normalized = True
bpy.context.view_layer.objects.active = obj
bpy.ops.object.modifier_apply(modifier=sm.name)
print("SIMPLE scala %.3f spostamento (%.3f %.3f %.3f) larghezza %.3f cima %.3f" % (s, *off, target_w, target_top))

# pelle che buca: vertici del capo dentro il corpo (o a meno di PUSH) spinti fuori lungo la normale della pelle
bw = [body.matrix_world @ v.co for v in body.data.vertices]
tree = BVHTree.FromPolygons(bw, [tuple(pl.vertices) for pl in body.data.polygons])
moved = 0
neck_z = (arm.matrix_world @ arm.data.bones["B-neck"].head_local).z
for v in obj.data.vertices:
    loc, nor, _, d = tree.find_nearest(v.co, 0.08)
    if loc is None:
        continue
    out = (v.co - loc).dot(nor)
    if out < PUSH:
        v.co = loc + nor * PUSH
        moved += 1
# collarino: non sale oltre COLLAR_UP sopra la base del collo (Meshy lo portava al mento e il collo lo bucava);
# la parte sopra si porta a quell'altezza, poi si leviga e si rispinge fuori dalla pelle (spinta = punte)
neck_xy = (arm.matrix_world @ arm.data.bones["B-neck"].head_local).xy
cap_z = neck_z + COLLAR_UP
for v in obj.data.vertices:
    if v.co.z > cap_z and (v.co.xy - neck_xy).length < 0.13:
        v.co.z = cap_z
bm = bmesh.new(); bm.from_mesh(obj.data); bm.verts.ensure_lookup_table()
collar = [v for v in bm.verts if v.co.z > neck_z - 0.06]
for _ in range(4):
    bmesh.ops.smooth_vert(bm, verts=collar, factor=0.5, use_axis_x=True, use_axis_y=True, use_axis_z=True)
    for v in collar:
        loc, nor, _, d = tree.find_nearest(v.co, 0.08)
        if loc is not None and (v.co - loc).dot(nor) < PUSH:
            v.co = loc + nor * PUSH
            v.co.z = min(v.co.z, cap_z)  # la spinta lungo la normale della gola lo rialzava
bm.to_mesh(obj.data); bm.free()
print("SIMPLE vertici spinti fuori dalla pelle: %d su %d" % (moved, len(obj.data.vertices)))

# orlo: il capo non scende sotto la linea dell'orlo (wear_rules.HEM, sopra le ginocchia): la parte sotto l'anca si
# accorcia in proporzione (niente taglio netto: il retro di Meshy è più lungo del davanti)
RULES = {"__name__": "wear_rules"}
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "wear_rules.py"), encoding="utf-8").read(), RULES)
hem_line = RULES["lines"]()["hem"] + 0.005
hip_line = (arm.matrix_world @ arm.data.bones["B-thigh.L"].head_local).z
zlow = min(v.co.z for v in obj.data.vertices)
if zlow < hem_line:
    k = (hip_line - hem_line) / (hip_line - zlow)
    for v in obj.data.vertices:
        if v.co.z < hip_line:
            v.co.z = hip_line - (hip_line - v.co.z) * k
    print("SIMPLE gonna accorciata: orlo da %.3f a %.3f" % (zlow, hem_line))
for v in obj.data.vertices:  # gonna (anche accorciata) più staccata dalle cosce
    loc, nor, _, d = tree.find_nearest(v.co, 0.08)
    if loc is not None and v.co.z < hip_line and (v.co - loc).dot(nor) < SKIRT_PUSH:
        v.co = loc + nor * SKIRT_PUSH

# Meshy fa un pieno chiuso: un «pavimento» sotto la gonna, tappi ai polsi e al collo. Si tolgono le facce che chiudono
# le aperture: rivolte giù tra orlo e anca vicino alle gambe, rivolte verso la mano oltre il polso, in su dentro il collo
bm = bmesh.new(); bm.from_mesh(obj.data); bm.faces.ensure_lookup_table()
zmin = min(v.co.z for v in bm.verts)
hipz = (arm.matrix_world @ arm.data.bones["B-thigh.L"].head_local).z
neck = arm.matrix_world @ arm.data.bones["B-neck"].head_local
wrist = abs((arm.matrix_world @ arm.data.bones["B-hand.L"].head_local).x)
caps = []
for f in bm.faces:
    c = f.calc_center_median(); n = f.normal
    skin = tree.find_nearest(c)[3]
    if n.z < -0.7 and zmin - 0.01 < c.z < hipz and skin < 0.03:  # fino all'orlo: sopra 3 cm restava un orlo doppio
        caps.append(f)                       # pavimento della gonna (attraversato dalle cosce)
    elif abs(n.x) > 0.7 and abs(c.x) > wrist - 0.06 and n.x * c.x > 0:
        caps.append(f)                       # tappo del polsino
    elif n.z > 0.7 and c.z > neck.z - 0.04 and (c.xy - neck.xy).length < 0.08:
        caps.append(f)                       # tappo del collo
bmesh.ops.delete(bm, geom=caps, context="FACES")
bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
bm.to_mesh(obj.data); bm.free()
print("SIMPLE tappi tolti: %d facce" % len(caps))

# maniche di maglia: aderenti al braccio (al più SLEEVE_MAX dalla pelle). Gli spallacci no: tirarli strappava la
# giunzione spalla/manica. La spinta si attenua nei 4 cm oltre SLEEVE_MAX, poi i vertici mossi si levigano
sh_x = abs((arm.matrix_world @ arm.data.bones["B-upperArm.L"].head_local).x)
heads = [arm.matrix_world @ arm.data.bones["B-upperArm." + k].head_local for k in "LR"]
pulled = set()
for v in obj.data.vertices:
    if abs(v.co.x) < sh_x + 0.12:
        continue
    loc, nor, _, d = tree.find_nearest(v.co)
    if any((v.co - h).length < PAULDRON_R and v.co.z > h.z - 0.02 for h in heads) and d > PAULDRON_OFF:
        continue
    if d > SLEEVE_MAX:
        nd = SLEEVE_MAX + max(0.0, d - SLEEVE_MAX - 0.04) * 0.0 + min(d - SLEEVE_MAX, 0.04) * 0.25
        v.co = loc + (v.co - loc).normalized() * nd
        pulled.add(v.index)
bm = bmesh.new(); bm.from_mesh(obj.data); bm.verts.ensure_lookup_table()
ring = {e.other_vert(bm.verts[i]).index for i in pulled for e in bm.verts[i].link_edges} | pulled
for _ in range(3):
    bmesh.ops.smooth_vert(bm, verts=[bm.verts[i] for i in ring], factor=0.5, use_axis_x=True, use_axis_y=True, use_axis_z=True)
bm.to_mesh(obj.data); bm.free()
pulled = len(pulled)
print("SIMPLE maniche avvicinate al braccio: %d vertici" % pulled)

# pesi copiati dalla pelle (Data Transfer, faccia più vicina)
obj.name = obj.data.name = a.name
for g in body.vertex_groups:
    obj.vertex_groups.new(name=g.name)
dt = obj.modifiers.new("dt", "DATA_TRANSFER")
dt.object = body
dt.use_vert_data = True
dt.data_types_verts = {"VGROUP_WEIGHTS"}
dt.vert_mapping = "POLYINTERP_NEAREST"
dt.layers_vgroup_select_src = "ALL"
dt.layers_vgroup_select_dst = "NAME"
bpy.ops.object.modifier_apply(modifier=dt.name)
# pesi corretti per due cose che la pelle non sa fare
G = {g.name: g for g in obj.vertex_groups}
bpos = lambda n: arm.matrix_world @ arm.data.bones[n].head_local


def weights(v):
    return {obj.vertex_groups[g.group].name: g.weight for g in v.groups if g.weight > 0}


def set_weights(v, w):
    tot = sum(w.values())
    for g in list(v.groups):
        obj.vertex_groups[g.group].remove([v.index])
    for n, x in w.items():
        if x > 1e-4:
            G[n].add([v.index], x / tot, "REPLACE")


# 1. spallacci rigidi: il pezzo che sta sopra la spalla, staccato dalla pelle, si muove in blocco (metà spalla,
#    metà braccio) invece di stirarsi coi pesi della pelle
pauldron = 0
for side in ("L", "R"):
    sh = bpos("B-upperArm." + side)
    for v in obj.data.vertices:
        d = v.co - sh
        loc, _, _, dist = tree.find_nearest(v.co, 1.0)
        if d.length < PAULDRON_R and v.co.z > sh.z - 0.02 and dist > PAULDRON_OFF and d.x * sh.x > -0.05:
            set_weights(v, {"B-upperArm." + side: 0.5, "B-shoulder." + side: 0.5})
            pauldron += 1
# 2. gonna: sotto l'anca le cosce pesano poco e uguali, il resto va al bacino (sennò si apre tra le gambe)
hip_z = bpos("B-thigh.L").z
skirt = 0
for v in obj.data.vertices:
    if v.co.z < hip_z:
        w = weights(v)
        t = w.get("B-thigh.L", 0) + w.get("B-thigh.R", 0)
        if t == 0:
            continue
        k = min(1.0, (hip_z - v.co.z) / 0.25)  # sfuma dal bacino all'orlo
        wl = SKIRT_LEG * w.get("B-thigh.L", 0) + SKIRT_MIX * t / 2
        wr = SKIRT_LEG * w.get("B-thigh.R", 0) + SKIRT_MIX * t / 2
        nw = {n: x for n, x in w.items() if not n.startswith(("B-thigh", "B-shin", "B-foot"))}
        nw["B-thigh.L"] = (1 - k) * w.get("B-thigh.L", 0) + k * wl
        nw["B-thigh.R"] = (1 - k) * w.get("B-thigh.R", 0) + k * wr
        nw["B-hips"] = nw.get("B-hips", 0) + (t - nw["B-thigh.L"] - nw["B-thigh.R"])
        set_weights(v, nw)
        skirt += 1
print("SIMPLE spallacci rigidi: %d vertici, gonna sul bacino: %d vertici" % (pauldron, skirt))

obj.parent = arm
obj.matrix_parent_inverse = arm.matrix_world.inverted()
obj.modifiers.new("Armature", "ARMATURE").object = arm
# UV, normali cotte dalla versione alta (GPU), colore base su immagine (poi UltraTex)
obj.data.materials.clear()
bpy.ops.object.select_all(action="DESELECT")
obj.select_set(True); bpy.context.view_layer.objects.active = obj
bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
bpy.ops.mesh.normals_make_consistent(inside=False); bpy.ops.mesh.faces_shade_smooth()
bpy.ops.uv.smart_project(angle_limit=1.15, island_margin=0.01); bpy.ops.uv.pack_islands(margin=0.004)
bpy.ops.object.mode_set(mode="OBJECT")
sc = bpy.context.scene; sc.render.engine = "CYCLES"
prefs = bpy.context.preferences.addons["cycles"].preferences
for kind in ("OPTIX", "CUDA"):
    try:
        prefs.compute_device_type = kind; prefs.get_devices()
        if any(d.type == kind for d in prefs.devices):
            for d in prefs.devices: d.use = d.type == kind
            sc.cycles.device = "GPU"; break
    except TypeError:
        pass
sc.cycles.samples = 1
nimg = bpy.data.images.new(a.name + "_normal", a.tex, a.tex); nimg.colorspace_settings.name = "Non-Color"
nimg.generated_color = (0.5, 0.5, 1, 1)
cimg = bpy.data.images.new(a.name + "_color", a.tex, a.tex); cimg.generated_color = (0.3, 0.3, 0.31, 1)
mat = bpy.data.materials.new(a.name); mat.use_nodes = True; nt = mat.node_tree
bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
bsdf.inputs["Metallic"].default_value = 0.5; bsdf.inputs["Roughness"].default_value = 0.5
ct = nt.nodes.new("ShaderNodeTexImage"); ct.image = cimg; nt.links.new(ct.outputs["Color"], bsdf.inputs["Base Color"])
nt_ = nt.nodes.new("ShaderNodeTexImage"); nt_.image = nimg; nt.nodes.active = nt_
obj.data.materials.append(mat)
high.select_set(True); obj.select_set(True); bpy.context.view_layer.objects.active = obj
b = sc.render.bake; b.use_selected_to_active = True; b.use_cage = False
b.cage_extrusion = 0.04; b.max_ray_distance = 0.12; b.margin = 4  # le maniche avvicinate stanno fino a 10 cm dentro l'alta
arm.data.pose_position = "REST"
bpy.ops.object.bake(type="NORMAL", normal_space="TANGENT")
out_dir = os.path.dirname(a.out)
for im, stem in ((nimg, "_normal.png"), (cimg, "_color.png")):
    im.filepath_raw = os.path.join(out_dir, a.name + stem); im.file_format = "PNG"; im.save()
nm = nt.nodes.new("ShaderNodeNormalMap")
nt.links.new(nt_.outputs["Color"], nm.inputs["Color"]); nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
bpy.data.objects.remove(high)
print("SIMPLE normali cotte dalla versione alta su", sc.cycles.device)
print("SIMPLE %s: %d triangoli" % (a.name, sum(len(pl.vertices) - 2 for pl in obj.data.polygons)))
bpy.ops.object.select_all(action="DESELECT")
arm.select_set(True); obj.select_set(True)
bpy.context.view_layer.objects.active = arm
bpy.ops.export_scene.gltf(filepath=a.out, export_format="GLB", use_selection=True, export_animations=False)
bpy.ops.wm.save_as_mainfile(filepath=os.path.splitext(a.out)[0] + ".blend", copy=True)
print("SIMPLE ->", a.out)
