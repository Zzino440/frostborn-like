"""Capo da un modello Meshy diviso in pezzi (Auto Split) + strato morbido dal corpo. docs/meshy.md.

Uso (nel file del corpo, come bake_wear.py):
  blender.exe --background art/blender/characters/char_body_base_male_v09.blend --python tools/blender/meshy_wear.py -- \
      <split.glb> <alta.glb> <uscita.glb> --name wear_mail_huscarl --soft 12,13,14 [--bone 11=B-chest] \
      [--item tunic --cuff 0.655 --hem-at 0.74] [--plates-tris 4000] [--tex 1024]

Passi (nessuno deforma i pezzi di Meshy: solo spostamento e scala uniforme, pezzo per pezzo):
1. allineamento globale di pezzi e versione alta sul corpo a riposo (T): scala per asse da punti misurati
   (punte delle maniche → polsi, cima delle spalle e orlo → quote del capo), centro in profondità sul petto;
2. i pezzi morbidi (`--soft`: maniche e gonna di maglia) si tolgono: li sostituisce lo strato dal corpo (passo 6);
3. i pezzi rigidi si riducono (`--plates-tris` in tutto) e prendono UV e normali cotte dalla versione alta (GPU),
   ancora nello spazio dell'allineamento globale, dove pezzo e versione alta coincidono;
4. ogni pezzo va su un osso solo (il più vicino tra anca, spina, petto, braccio; `--bone id=osso` per sceglierlo);
5. ogni pezzo si sposta (±12 cm) e si scala attorno al suo osso finché la pelle vicina sta ad almeno ARMOR_CLEAR
   (wear_rules.py, 90% dei punti), con meno scala e meno spostamento possibili; i pezzi ad anello (cintura,
   pettorale) si allargano solo in orizzontale;
6. strato morbido dal corpo (make_wear.build_tunic per il torso), pesi della pelle; UV comuni ai pezzi e un materiale
   solo con colore base su immagine (grigio, poi UltraTex) e normal map piatta sullo strato;
7. un solo oggetto (strato + pezzi), esportato con l'armatura; accanto il .blend e la normal map dei pezzi.
Righe MESHY nel log: allineamento, osso, spostamento, scala e copertura di ogni pezzo.
"""
import argparse
import math
import os
import sys

import bmesh
import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

PROJECT = r"Z:\Zzino\Projects\My Projects\frostborn-like"
BODY = "char_body_base_male_v09_game"
DEPTH_MARGIN = 0.07  # capo pieno di Meshy: petto del corpo + 3,5 cm davanti e dietro (pelle, distanza, spessore)
CANDIDATES = ("B-hips", "B-spine", "B-chest", "B-neck", "B-upperArm.L", "B-upperArm.R")
# pelle che un pezzo su quell'osso deve coprire (regioni di split_body.py)
MIN_SCALE = 0.97     # un pezzo non esce più piccolo di come l'ha disegnato Meshy (le falde si stringevano del 15%)
MOVE_COST = 1.0      # spostare un pezzo costa quanto lo spazio che fa guadagnare (la cintura scivolava 9 cm sotto)
RING_THICK = 0.01    # spessore di un anello (cintura, piastra): il contorno esterno meno questo è la parete interna
RING_NEAR = 0.12     # un anello gira attorno al corpo: conta la pelle entro 12 cm (la cintura larga non ne aveva entro 5)
RING_MIN_SCALE = 0.7  # un anello si stringe sul corpo (un pezzo piatto no: MIN_SCALE)
NEAR = 0.05          # pelle che conta per un pezzo: entro 5 cm dalla sua superficie
BONE_SKIN = {"B-neck": {"head", "torso"}, "B-hips": {"pelvis", "thigh"}, "B-spine": {"torso", "pelvis"}, "B-chest": {"torso"},
             "B-upperArm.L": {"upperarm", "torso"}, "B-upperArm.R": {"upperarm", "torso"}}


def _load(name):
    ns = {"__name__": name}
    exec(open(os.path.join(PROJECT, "tools", "blender", name + ".py"), encoding="utf-8").read(), ns)
    return ns


def parse():
    p = argparse.ArgumentParser()
    p.add_argument("split")
    p.add_argument("high")
    p.add_argument("out")
    p.add_argument("--name", required=True)
    p.add_argument("--soft", default="", help="id dei pezzi morbidi da togliere (sostituiti dallo strato dal corpo)")
    p.add_argument("--bone", action="append", default=[], help="id=osso, per scegliere l'osso di un pezzo")
    p.add_argument("--item", default="tunic", choices=("tunic",))
    p.add_argument("--cuff", type=float, default=0.655, help="polsini (quota sul v04, come bake_wear.py)")
    p.add_argument("--hem-at", type=float, default=0.74, help="orlo (quota sul v04)")
    p.add_argument("--top", type=float, default=1.56, help="cima delle spalle del capo (quota sul v04)")
    p.add_argument("--layer-tris", type=int, default=850)
    p.add_argument("--plates-tris", type=int, default=4000)
    p.add_argument("--high-tris", type=int, default=500000)
    p.add_argument("--tex", type=int, default=1024)
    return p.parse_args(sys.argv[sys.argv.index("--") + 1:])


def tris(o):
    return sum(len(p.vertices) - 2 for p in o.data.polygons)


def import_meshes(path):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=path)
    new = [o for o in bpy.data.objects if o not in before]
    meshes = [o for o in new if o.type == "MESH"]
    for o in meshes:
        mw = o.matrix_world.copy()
        o.parent = None
        o.matrix_world = mw
    for o in new:
        if o.type != "MESH":
            bpy.data.objects.remove(o)
    for o in meshes:
        o.data = o.data.copy()
        o.data.transform(o.matrix_world)
        o.matrix_world.identity()
        bm = bmesh.new()
        bm.from_mesh(o.data)
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)  # Meshy divide i vertici alle cuciture UV
        bm.to_mesh(o.data)
        bm.free()
        o.data.materials.clear()
        for ca in list(o.data.color_attributes):  # Auto Split colora ogni pezzo (per la stampa): il glTF li moltiplica
            o.data.color_attributes.remove(ca)
    return meshes


def decimate(o, target):
    if tris(o) <= target:
        return
    m = o.modifiers.new("dec", "DECIMATE")
    m.ratio = target / tris(o)
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.modifier_apply(modifier=m.name)


def bone_seg(arm, name):
    b = arm.data.bones[name]
    return arm.matrix_world @ b.head_local, arm.matrix_world @ b.tail_local


def closest_on_seg(p, a, b):
    ab = b - a
    t = max(0.0, min(1.0, (p - a).dot(ab) / ab.length_squared))
    return a + ab * t


def global_align(parts, high, body, arm, a, Z):
    """Scala per asse + spostamento, uguale per tutti i pezzi e per la versione alta."""
    vs = [v.co for o in parts for v in o.data.vertices]
    mn = Vector((min(v.x for v in vs), min(v.y for v in vs), min(v.z for v in vs)))
    mx = Vector((max(v.x for v in vs), max(v.y for v in vs), max(v.z for v in vs)))
    cx, half = (mn.x + mx.x) / 2, (mx.x - mn.x) / 2
    top_m = max(v.z for v in vs if abs(v.x - cx) < 0.4 * half)  # spalle e collo, non le maniche
    wrist = arm.matrix_world @ arm.data.bones["B-hand.L"].head_local
    top, hem = Z(a.top), Z(a.hem_at)
    sx = abs(wrist.x) / half
    sz = (top - hem) / (top_m - mn.z)
    bw = [body.matrix_world @ v.co for v in body.data.vertices]
    chest = [p for p in bw if 1.2 < p.z < 1.4 and abs(p.x) < 0.15]
    body_cy = (min(p.y for p in chest) + max(p.y for p in chest)) / 2
    # profondità dal petto: il capo largo quanto il petto del corpo più DEPTH_MARGIN (la scala media lo faceva
    # troppo sottile e la schiena usciva dallo schienale)
    band = [v for v in vs if 1.2 < (v.z - mn.z) * sz + hem < 1.4 and abs(v.x - cx) * sx < 0.15]
    sy = (max(p.y for p in chest) - min(p.y for p in chest) + DEPTH_MARGIN) / (max(v.y for v in band) - min(v.y for v in band))
    cy = (mn.y + mx.y) / 2
    for o in parts + [high]:
        for v in o.data.vertices:
            c = v.co
            v.co = Vector(((c.x - cx) * sx, (c.y - cy) * sy + body_cy, (c.z - mn.z) * sz + hem))
        o.data.update()
    print("MESHY allineamento: scala x %.3f y %.3f z %.3f, spalle %.3f orlo %.3f" % (sx, sy, sz, top, hem))


def use_gpu():
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    prefs = bpy.context.preferences.addons["cycles"].preferences
    for kind in ("OPTIX", "CUDA"):
        try:
            prefs.compute_device_type = kind
        except TypeError:
            continue
        prefs.get_devices()
        devs = [d for d in prefs.devices if d.type == kind]
        if devs:
            for d in prefs.devices:
                d.use = d.type == kind
            sc.cycles.device = "GPU"
            return kind
    sc.cycles.device = "CPU"
    return "CPU"


def outward_normals(o):
    """Normali verso fuori anche dove normals_make_consistent sbaglia (geometria dentro i pezzi dello split: ~1.400
    facce su 4.000 verso dentro, dipinte come «coperte» e invisibili in Godot). Un raggio che esce da un solido chiuso
    attraversa un numero pari di pareti: se dalla faccia lungo la normale se ne contano dispari, la normale entra."""
    me = o.data
    tree = BVHTree.FromPolygons([v.co for v in me.vertices], [tuple(p.vertices) for p in me.polygons])
    flip = []
    for p in me.polygons:
        n, t, k = p.normal, 1e-4, 0
        c = p.center
        while t < 3.0:
            h = tree.ray_cast(c + n * t, n, 3.0 - t)
            if h[0] is None:
                break
            k += 1
            t += h[3] + 1e-4
        if k % 2:
            flip.append(p.index)
    bm = bmesh.new()
    bm.from_mesh(me)
    bm.faces.ensure_lookup_table()
    bmesh.ops.reverse_faces(bm, faces=[bm.faces[i] for i in flip])
    bm.to_mesh(me)
    bm.free()
    me.update()
    return len(flip)


def bake_normals(plates, layer, high, size, out_dir, name):
    """UV di pezzi e strato in un'unica mappa (UltraTex dipinge un oggetto solo), normali dei pezzi dalla versione alta."""
    sc = bpy.context.scene
    print("MESHY bake su", use_gpu())
    sc.cycles.samples = 1
    bpy.ops.object.select_all(action="DESELECT")
    plates.select_set(True)
    bpy.context.view_layer.objects.active = plates
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    # lo split di Meshy lascia pezzi con le normali verso l'interno (rilievo cotto al contrario, giallo-verde)
    bpy.ops.mesh.normals_make_consistent(inside=False)
    bpy.ops.mesh.faces_shade_smooth()  # con le facce piatte il rilievo restava a triangoloni
    bpy.ops.object.mode_set(mode="OBJECT")
    print("MESHY normali girate verso fuori: %d facce" % outward_normals(plates))
    layer.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")  # modifica di più oggetti: le isole si impacchettano insieme
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=0.01)
    bpy.ops.uv.pack_islands(margin=0.004)
    bpy.ops.object.mode_set(mode="OBJECT")
    img = bpy.data.images.new(name + "_normal", size, size)
    img.colorspace_settings.name = "Non-Color"
    img.generated_color = (0.5, 0.5, 1.0, 1.0)  # piatta dove non arriva il bake (strato di maglia)
    col = bpy.data.images.new(name + "_color", size, size)
    col.generated_color = (0.25, 0.25, 0.26, 1.0)
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Metallic"].default_value = 0.5
    bsdf.inputs["Roughness"].default_value = 0.45
    ctex = nt.nodes.new("ShaderNodeTexImage")  # ultratex_apply_color.py cerca l'immagine sul colore base
    ctex.image = col
    nt.links.new(ctex.outputs["Color"], bsdf.inputs["Base Color"])
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = img
    nt.nodes.active = tex
    for o in (plates, layer):
        o.data.materials.clear()
        o.data.materials.append(mat)
    layer.select_set(False)
    high.select_set(True)
    plates.select_set(True)
    bpy.context.view_layer.objects.active = plates
    sc.render.bake.use_selected_to_active = True
    sc.render.bake.use_cage = False
    sc.render.bake.cage_extrusion = 0.02
    sc.render.bake.max_ray_distance = 0.05
    sc.render.bake.margin = 4
    bpy.ops.object.bake(type="NORMAL", normal_space="TANGENT")
    for im, stem in ((img, "_normal.png"), (col, "_color.png")):
        im.filepath_raw = os.path.join(out_dir, name + stem)
        im.file_format = "PNG"
        im.save()
    path = img.filepath_raw
    nmap = nt.nodes.new("ShaderNodeNormalMap")
    nt.links.new(tex.outputs["Color"], nmap.inputs["Color"])
    nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])
    print("MESHY normali →", path)


def inner_wall(tree, o, d, far=2.0):
    """Distanza da o della parete interna del pezzo lungo d: l'ultima faccia rivolta verso o. Lo split chiude i pezzi
    e lascia geometria dentro (la cintura: muri a 5 cm dall'osso); la prima faccia colpita non è la parete."""
    best, first, t = None, None, 0.0
    while t < far:
        loc, nor, _, dist = tree.ray_cast(o + d * t, d, far - t)
        if loc is None:
            break
        R = t + dist
        first = R if first is None else first
        if nor.dot(d) < 0:
            best = R
        t = R + 1e-4
    return best if best is not None else first


def fit_ring(verts, C, cen, lo, hi, skin_pts, clear):
    """Pezzo che gira attorno al corpo (cintura, pettorale, collarino): nella fascia centrale della sua altezza, contorno
    esterno del pezzo e contorno della pelle per spicchi di 22,5°, centrati l'uno sull'altro (solo in profondità: i pezzi
    stanno al centro); scala orizzontale = la più grande tra (pelle + distanza + spessore) / contorno, anche sotto 1
    (la cintura di Meshy è più larga della vita del PG). Niente raggi: lo split lascia geometria dentro i pezzi."""
    z0, z1 = lo.z + 0.2 * (hi.z - lo.z), hi.z - 0.2 * (hi.z - lo.z)
    band = [v.co for v in verts if z0 < v.co.z < z1]
    skin = [p for p in skin_pts if z0 < p.z < z1 and lo.x - 0.1 < p.x < hi.x + 0.1 and lo.y - 0.1 < p.y < hi.y + 0.1]
    if len(band) < 8 or len(skin) < 8:
        return C, Vector(), 1.0, 0.0, True
    cy_ring = (min(v.y for v in band) + max(v.y for v in band)) / 2
    cy_skin = (min(p.y for p in skin) + max(p.y for p in skin)) / 2
    t = Vector((0.0, cy_skin - cy_ring, 0.0))
    o = Vector((C.x, cy_skin, 0.0))
    bins = 16

    def polar(q):
        dx, dy = q.x - o.x, q.y - o.y
        return int((math.atan2(dy, dx) + math.pi) / (2 * math.pi) * bins) % bins, math.hypot(dx, dy)

    outer, body = [0.0] * bins, [0.0] * bins
    for v in band:
        k, r = polar(v + t)
        outer[k] = max(outer[k], r)
    for q in skin:
        k, r = polar(q)
        body[k] = max(body[k], r)
    need = [(body[k] + clear + RING_THICK) / outer[k] for k in range(bins) if outer[k] > 0.02 and body[k] > 0]
    if not need:
        return C, Vector(), 1.0, 0.0, True
    s = max(RING_MIN_SCALE, min(1.6, max(need)))
    for v in verts:
        w = v.co + t
        v.co = Vector((o.x + (w.x - o.x) * s, o.y + (w.y - o.y) * s, w.z))
    return C, t, s, len(need) / bins, True


def fit_piece(verts, bone, arm, skin_pts, clear):
    """Spostamento t (griglia ±12 cm, poi fine) e scala s attorno al punto dell'osso più vicino: pelle coperta a >= clear."""
    cen = sum((v.co for v in verts), Vector()) / len(verts)
    a, b = bone_seg(arm, bone)
    C = closest_on_seg(cen, a, b)
    bm = bmesh.new()
    for v in verts:
        bm.verts.new(v.co)
    bm.verts.ensure_lookup_table()
    idx = {v.index: i for i, v in enumerate(verts)}
    for f in verts[0].id_data.polygons:
        if f.vertices[0] in idx:
            bm.faces.new([bm.verts[idx[i]] for i in f.vertices])
    tree = BVHTree.FromBMesh(bm)
    bm.free()
    lo, hi = Vector((min(v.co.x for v in verts), min(v.co.y for v in verts), min(v.co.z for v in verts))), \
        Vector((max(v.co.x for v in verts), max(v.co.y for v in verts), max(v.co.z for v in verts)))
    pts = [p for p in skin_pts if all(lo[k] - 0.08 < p[k] < hi[k] + 0.08 for k in range(3))]
    if len(pts) > 400:
        pts = pts[:: len(pts) // 400 + 1]
    if not pts:
        return C, Vector(), 1.0, 0.0, False
    centred = abs(cen.x) < 0.05  # pezzi al centro restano simmetrici
    # anello: un pezzo che gira attorno all'osso (cintura, pettorale, collarino) si allarga solo in orizzontale,
    # sennò diventerebbe anche più alto. Si riconosce dai raggi orizzontali dal suo osso: quasi tutti lo colpiscono
    ring_hits = sum(1 for k in range(8) if tree.ray_cast(Vector((C.x, C.y, cen.z)),
                                                         Vector((math.cos(k * math.pi / 4), math.sin(k * math.pi / 4), 0)), 1.0)[0])
    ring = ring_hits >= 7
    if ring:
        return fit_ring(verts, C, cen, lo, hi, skin_pts, clear)

    def evaluate(t):
        needs, gaps = [], []
        for p in pts:
            q = p - t
            if tree.find_nearest(q, RING_NEAR if ring else NEAR)[0] is None:  # pelle lontana dal pezzo: non la copre
                continue
            o = Vector((C.x - t.x, C.y - t.y, q.z)) if ring else C - t
            d = q - o
            dist = d.length
            if dist < 1e-4:
                continue
            R = inner_wall(tree, o, d / dist)
            if R is None:
                continue
            needs.append((dist + clear) / R)
            gaps.append((R, dist))
        if len(needs) < 5:
            return None
        needs.sort()
        s = max(RING_MIN_SCALE if ring else MIN_SCALE, needs[int(0.9 * (len(needs) - 1))])
        if s > 1.6:
            return None
        mean_gap = sum(R * s - dist for R, dist in gaps) / len(gaps)
        # niente premio per «più pelle vicina»: era massimo col pezzo sepolto nel corpo (spallacci dentro il deltoide)
        return (len(needs), mean_gap + t.length * MOVE_COST + abs(s - 1) * 0.05, t, s)

    def grid(center, step, n):
        r = [step * k for k in range(-n, n + 1)]
        xs = (0.0,) if centred else r
        return [evaluate(center + Vector((x, y, z))) for x in xs for y in r for z in r]

    zero = evaluate(Vector())
    min_hits = max(5, 0.5 * zero[0]) if zero else 5  # il pezzo deve restare sulla pelle che copriva
    # grossa (±12 cm a passi di 4: un pezzo può arrivare ~10 cm fuori posto dall'allineamento globale), poi fine.
    # Un anello invece resta attorno al suo osso (±4 cm) e si stringe o si allarga: la cintura di Meshy, più larga
    # della vita del PG, scivolava 6 cm giù fino ai fianchi e lasciava una fascia di maglia sotto il pettorale
    coarse = (0.02, 2) if ring else (0.04, 3)
    results = [r for r in grid(Vector(), *coarse) if r and r[0] >= min_hits]
    if results:
        t0 = min(results, key=lambda r: r[1])[2]
        results += [r for r in grid(t0, 0.01, 1 if ring else 2) if r and r[0] >= min_hits]
    if not results:
        return C, Vector(), 1.0, 0.0, ring
    hits, _, t, s = min(results, key=lambda r: r[1])
    S = Vector((s, s, 1.0 if ring else s))
    for v in verts:
        w = v.co + t - C
        v.co = C + Vector((w.x * S.x, w.y * S.y, w.z * S.z))
    return C, t, s, hits / len(pts), ring


def main():
    a = parse()
    rules = _load("wear_rules")
    make_wear = _load("make_wear")
    split_body = _load("split_body")
    Z, X = make_wear["Z"], make_wear["X"]
    body = bpy.data.objects[BODY]
    arm = bpy.data.objects["Armature"]
    out_dir = os.path.dirname(a.out)

    parts = import_meshes(a.split)
    parts.sort(key=lambda o: int("".join(ch for ch in o.name.split("part")[-1] if ch.isdigit()) or 0))
    high = import_meshes(a.high)
    for o in high[1:]:
        bpy.data.objects.remove(o)
    high = high[0]
    decimate(high, a.high_tris)
    global_align(parts, high, body, arm, a, Z)

    soft = {int(s) for s in a.soft.split(",") if s.strip()}
    override = {int(k): v for k, v in (s.split("=") for s in a.bone)}
    rigid = []
    for i, o in enumerate(parts):
        if i in soft:
            bpy.data.objects.remove(o)
        else:
            rigid.append((i, o))
    total = sum(tris(o) for _, o in rigid)
    for i, o in rigid:
        decimate(o, max(60, int(tris(o) * a.plates_tris / total)))

    # un oggetto solo per UV e bake; il pezzo di ogni faccia resta in un attributo
    for i, o in rigid:
        attr = o.data.attributes.new("piece", "INT", "POINT")
        for k in range(len(o.data.vertices)):
            attr.data[k].value = i
    bpy.ops.object.select_all(action="DESELECT")
    for _, o in rigid:
        o.select_set(True)
    plates = rigid[0][1]
    bpy.context.view_layer.objects.active = plates
    bpy.ops.object.join()
    plates.name = plates.data.name = a.name + "_plates"
    # strato morbido dal corpo (come bake_wear.py → tunic, senza scultura)
    cfg = dict(make_wear["TUNIC"], tris=a.layer_tris, rings=8, cuff_x=X(a.cuff), hem_z=Z(a.hem_at), flare=0.03)
    layer = make_wear["build_tunic"](cfg)
    bm = bmesh.new()
    bm.from_mesh(layer.data)
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.material_index == 1], context="FACES")
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    bm.to_mesh(layer.data)
    bm.free()
    if not layer.data.uv_layers:
        layer.data.uv_layers.new(name="UVMap")
    for ca in list(layer.data.color_attributes):  # colori dei vertici del corpo: il capo uscirebbe nero
        layer.data.color_attributes.remove(ca)
    print("MESHY strato dal corpo: %d tris, pezzi: %d tris" % (tris(layer), tris(plates)))

    bake_normals(plates, layer, high, a.tex, out_dir, a.name)
    bpy.data.objects.remove(high)

    # pelle del corpo a riposo per regione
    regions = split_body["face_regions"](body)
    bw = [body.matrix_world @ v.co for v in body.data.vertices]
    vreg = {}
    for poly, r in zip(body.data.polygons, regions):
        for vi in poly.vertices:
            vreg.setdefault(vi, r)
    # i pezzi rigidi stanno sopra lo strato morbido (TUNIC offset dalla pelle) e non solo sopra la pelle
    clear = max(rules["ARMOR_CLEAR"], make_wear["TUNIC"]["offset"] + 0.005)
    print("MESHY distanza minima dalla pelle: %.3f" % clear)
    pid = plates.data.attributes["piece"].data
    by_piece = {}
    for v in plates.data.vertices:
        by_piece.setdefault(pid[v.index].value, []).append(v)
    for i, verts in sorted(by_piece.items()):
        cen = sum((v.co for v in verts), Vector()) / len(verts)
        bone = override.get(i) or min(CANDIDATES, key=lambda n: (cen - closest_on_seg(cen, *bone_seg(arm, n))).length)
        skin = [p for vi, p in enumerate(bw) if vreg.get(vi) in BONE_SKIN[bone]]
        C, t, s, cov, ring = fit_piece(verts, bone, arm, skin, clear)
        g = plates.vertex_groups.get(bone) or plates.vertex_groups.new(name=bone)
        g.add([v.index for v in verts], 1.0, "REPLACE")
        print("MESHY pezzo %2d: %4d vertici, osso %-13s %s spostato (%+.2f %+.2f %+.2f) scala %.2f pelle vicina %.0f%%"
              % (i, len(verts), bone, "anello" if ring else "piastra", t.x, t.y, t.z, s, 100 * cov))
    plates.data.update()

    # un oggetto, pesato sull'armatura
    plates.data.attributes.remove(plates.data.attributes["piece"])
    bpy.ops.object.select_all(action="DESELECT")
    layer.select_set(True)
    plates.select_set(True)
    bpy.context.view_layer.objects.active = layer
    bpy.ops.object.join()
    obj = layer
    obj.name = obj.data.name = a.name
    for p in obj.data.polygons:  # stesso materiale in due slot dopo l'unione: uno solo
        p.material_index = 0
    while len(obj.data.materials) > 1:
        obj.data.materials.pop(index=len(obj.data.materials) - 1)
    if obj.parent != arm:
        mw = obj.matrix_world.copy()
        obj.parent = arm
        obj.matrix_world = mw
    if not any(m.type == "ARMATURE" for m in obj.modifiers):
        obj.modifiers.new("Armature", "ARMATURE").object = arm
    print("MESHY %s: %d triangoli" % (a.name, tris(obj)))
    bpy.ops.object.select_all(action="DESELECT")
    arm.select_set(True)
    obj.select_set(True)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.export_scene.gltf(filepath=a.out, export_format="GLB", use_selection=True, export_animations=False,
                              export_skins=True, export_yup=True)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.splitext(a.out)[0] + ".blend", copy=True)
    print("MESHY →", a.out)


main()
