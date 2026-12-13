"""Capo da gioco = mesh pulita ricavata dal corpo + aspetto di TRELLIS.2 trasferito (docs/character.md → "Vestiti").

TRELLIS fa capi belli da vedere ma con una mesh da scultura: doppia parete (dentro nero), bozzi e orli frastagliati
quando la si riduce. Qui il modello di TRELLIS (alta risoluzione) fa solo da "scultura":
1. `fit_wear.fit`: TRELLIS nella posa di riposo del corpo (braccia in T), fuori dalla pelle;
2. `make_wear.build_tunic`: tunica pulita dal corpo, pesata come la pelle, con polsini e orlo dove finisce TRELLIS;
3. ogni vertice della tunica pulita va sulla parete esterna di TRELLIS (raggio lungo la normale, ultimo impatto entro
   `--reach`), poi lo spostamento si leviga e si rispetta la distanza dalla pelle;
4. UV nuove, colore e normali cotti da TRELLIS (Cycles, "selected to active"), materiale unico;
5. export come gli altri vestiti.

    blender.exe --background art/blender/characters/char_body_base_male_v07.blend --python tools/blender/bake_wear.py --
        <trellis_hires.glb> <uscita.glb> --lift 1.7
    braghe: ... --item trousers --name wear_trousers_base --top 1.11 --hem 0 --waist -1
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


def _load(name):
    ns = {"__name__": name}
    exec(open(os.path.join(PROJECT, "tools", "blender", name + ".py"), encoding="utf-8").read(), ns)
    return ns


def parse():
    p = argparse.ArgumentParser()
    p.add_argument("src", help="TRELLIS ad alta risoluzione (.glb)")
    p.add_argument("out")
    p.add_argument("--name", default="wear_tunic_base")
    p.add_argument("--item", default="tunic", choices=("tunic", "trousers", "boots", "gloves", "cap"))
    p.add_argument("--top", type=float, default=1.56)
    p.add_argument("--hem", type=float, default=0.72)
    p.add_argument("--waist", type=float, default=1.02)
    p.add_argument("--hips", type=float, default=0.5)
    p.add_argument("--clearance", type=float, default=0.012)
    p.add_argument("--lift", type=float, default=1.0)
    p.add_argument("--tris", type=int, default=1000, help="busto e maniche della mesh pulita")
    p.add_argument("--rings", type=int, default=8, help="anelli della gonna")
    p.add_argument("--reach", type=float, default=0.10, help="distanza massima tra mesh pulita e TRELLIS (m)")
    p.add_argument("--tex", type=int, default=1024)
    p.add_argument("--cuff", type=float, default=0.0,
                   help="tunica: polsini a questa x (quota sul v04, es. 0.60 al polso) se le maniche di TRELLIS sono "
                        "bucate (cotta di maglia) e l'apertura non si trova")
    p.add_argument("--pauldrons", action="store_true",
                   help="tunica: spallacci rigidi a due lame sopra il guscio (tools/blender/armor_plates.py)")
    p.add_argument("--knees", action="store_true", help="braghe: ginocchiere a cupola sopra il guscio (armor_plates.py)")
    p.add_argument("--greaves", action="store_true", help="braghe: schinieri sopra il guscio (armor_plates.py)")
    p.add_argument("--fingers", action="store_true",
                   help="guanti: dita coperte (mano intera del corpo); pressatura e bake sulla scultura solo fino alle nocche")
    p.add_argument("--bracers", action="store_true",
                   help="guanti: lama del bracciale, costa del bordo e piastra del dorso della mano (armor_plates.py)")
    p.add_argument("--hem-at", type=float, default=0.0,
                   help="tunica: orlo della mesh pulita a questa altezza (quota sul v04) se la gonna di TRELLIS è bucata")
    p.add_argument("--tilt", type=float, default=0.0, help="cuffia: inclinazione dell'orlo in gradi, davanti più su")
    p.add_argument("--cut-below", type=float, default=0.0,
                   help="toglie la scultura sotto questa altezza (braghe: i piedi nudi di TRELLIS, sennò il bake mette la loro pelle sotto il polsino)")
    # le quote sono sul corpo v04: fit_wear.to_body le porta sul corpo aperto
    return _load("fit_wear")["to_body"](p.parse_args(sys.argv[sys.argv.index("--") + 1:]))


def drop_inner_wall(sculpt, skin, arm_skin):
    """TRELLIS fa il capo a doppia parete: via le facce rivolte verso il corpo, sennò il bake delle normali le prende
    (macchie gialle e verdi, la stoffa a chiazze). Le maniche si confrontano solo con la pelle del braccio: col busto
    vicino, il sotto della manica larga sembrava rivolto verso la pelle e spariva."""
    bm = bmesh.new()
    bm.from_mesh(sculpt.data)
    mw = sculpt.matrix_world
    inner = []
    for f in bm.faces:
        c = mw @ f.calc_center_median()
        hit, _, _, _ = (arm_skin if abs(c.x) > 0.3 else skin).find_nearest(c)
        if hit is not None and (mw.to_3x3() @ f.normal).dot(c - hit) < 0:
            inner.append(f)
    bmesh.ops.delete(bm, geom=inner, context="FACES")
    bm.to_mesh(sculpt.data)
    bm.free()
    return len(inner)


def _rim_loops(sculpt):
    """Aperture di TRELLIS (bordi rimasti dopo aver tolto la parete interna): [(punti, lunghezza)]."""
    bm = bmesh.new()
    bm.from_mesh(sculpt.data)
    mw = sculpt.matrix_world
    edges = [e for e in bm.edges if e.is_boundary]
    parent = {}
    def root(v):
        while parent.setdefault(v, v) != v:
            v = parent[v]
        return v
    for e in edges:
        a, b = root(e.verts[0].index), root(e.verts[1].index)
        parent[a] = b
    groups = {}
    for e in edges:
        g = groups.setdefault(root(e.verts[0].index), [set(), 0.0])
        g[0].update(v.index for v in e.verts)
        g[1] += e.calc_length() * mw.to_scale().x
    bm.verts.ensure_lookup_table()
    out = [([mw @ bm.verts[i].co for i in idx], length) for idx, length in groups.values()]
    bm.free()
    return out


def press(obj, sculpt, reach, clearance, skin, caps=(), legs_below=0.0):
    """Porta ogni vertice di `obj` sulla parete esterna di `sculpt`; restituisce quanti non l'hanno trovata.
    `caps` = [(z_min, z_max, distanza)]: lì il capo resta al massimo a quella distanza dalla pelle, perché sopra c'è un
    altro capo (braghe sotto la gonna della tunica e dentro gli stivali) che altrimenti verrebbe bucato.
    `legs_below`: sotto questa altezza un vertice non prende impatti dall'altra parte (x di segno opposto): l'interno
    coscia guarda l'altra gamba e la prendeva, e tra le gambe restava un telo fino al polpaccio."""
    bm = bmesh.new()
    bm.from_mesh(sculpt.data)
    bm.transform(sculpt.matrix_world)
    tree = BVHTree.FromBMesh(bm)
    bm.free()
    me = obj.data
    mw = obj.matrix_world
    inv = mw.inverted()
    bm = bmesh.new()
    bm.from_mesh(me)
    bm.normal_update()
    delta = []
    for v in bm.verts:
        p = mw @ v.co
        n = (mw.to_3x3() @ v.normal).normalized()
        origin = p - n * 0.04
        last, travelled = None, 0.0
        while travelled < reach + 0.04:
            hit, _, _, dist = tree.ray_cast(origin, n, reach + 0.04 - travelled)
            if hit is None:
                break
            if p.z < legs_below and abs(p.x) > 0.01 and hit.x * p.x < 0:
                break
            last = hit
            origin = hit + n * 1e-4
            travelled += dist + 1e-4
        delta.append((last + n * 0.002 - p) if last is not None else None)
    missing = sum(d is None for d in delta)
    lost = [mw @ v.co for v, d in zip(bm.verts, delta) if d is None]
    if lost:
        import collections
        zones = collections.Counter(("manica" if abs(p.x) > 0.3 else "busto") + (" dietro" if p.y > 0.0 else " davanti")
                                    + (" alto" if p.z > 1.3 else (" cintura" if p.z > 0.9 else " gonna")) for p in lost)
        print("BAKE senza TRELLIS per zona:", dict(zones))
    # dove TRELLIS non c'è (oltre polsini e orlo) si prende lo spostamento medio dei vicini
    nbr = [[e.other_vert(v).index for e in v.link_edges] for v in bm.verts]
    for _ in range(20):
        for i, d in enumerate(delta):
            if d is None:
                known = [delta[j] for j in nbr[i] if delta[j] is not None]
                if known:
                    delta[i] = sum(known, Vector()) / len(known)
    delta = [d if d is not None else Vector() for d in delta]
    for _ in range(2):  # niente punte: spostamento levigato
        delta = [delta[i] * 0.5 + sum((delta[j] for j in nbr[i]), Vector()) * (0.5 / max(1, len(nbr[i])))
                 for i in range(len(delta))]
    for v, d in zip(bm.verts, delta):
        v.co = inv @ (mw @ v.co + d)
    for v in bm.verts:  # distanza minima dalla pelle (e massima sotto altri capi)
        p = mw @ v.co
        hit, normal, _, _ = skin.find_nearest(p)
        if hit is None:
            continue
        gap = (p - hit).dot(normal)
        if gap < clearance:
            v.co = inv @ (hit + normal * clearance)
        for z0, z1, most in caps:
            if z0 < p.z < z1 and gap > most:
                v.co = inv @ (p - normal * (gap - most))
    bm.to_mesh(me)
    bm.free()
    return missing


def _backstop(obj, sculpt, item):
    """Copia della mesh pulita 25 mm più dentro, col colore medio della stoffa e normali piatte: dove TRELLIS non c'è
    (orli obliqui di maniche e scollo) il bake prende questa invece del nero. Blender sceglie l'impatto più vicino alla
    superficie, non il primo: a 5 mm la rete batteva la cintura di TRELLIS (dietro la cintura usciva a chiazze verdi)."""
    import numpy as np
    src = sculpt.data.materials[0]
    img = next(n for n in src.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"].links[0].from_node.image
    px = np.array(img.pixels[:], dtype=np.float32).reshape(-1, 4)[:, :3]
    cloth = px[_load("fit_wear")["cloth_mask"](px, item) & (px.sum(1) > 0.05)]
    color = np.median(cloth, axis=0)
    back = obj.copy()
    back.data = obj.data.copy()
    back.modifiers.clear()
    bpy.context.scene.collection.objects.link(back)
    bm = bmesh.new()
    bm.from_mesh(back.data)
    bm.normal_update()
    for v in bm.verts:
        v.co -= v.normal * (0.025 / back.matrix_world.to_scale().x)
    bm.to_mesh(back.data)
    bm.free()
    mat = bpy.data.materials.new("backstop")
    mat.use_nodes = True
    bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (*[float(c) ** 2.2 for c in color], 1.0)  # pixel sRGB → lineare
    back.data.materials.clear()
    back.data.materials.append(mat)
    return back


def bake(obj, sculpt, size, out_dir, name, item):
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 1
    bake = scene.render.bake
    bake.use_selected_to_active = True
    bake.cage_extrusion = 0.03
    bake.max_ray_distance = 0.08
    bake.margin = 8

    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=1.15, island_margin=0.01)
    # smart_project lascia vuota quasi due terzi della texture (torso huscarl: 36%): reimpacchetta sulla forma vera
    bpy.ops.uv.pack_islands(shape_method="CONCAVE", rotate=True, margin=0.004)
    bpy.ops.object.mode_set(mode="OBJECT")

    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Metallic"].default_value = 0.0
    bsdf.inputs["Roughness"].default_value = 0.9
    images = {}
    for kind in ("color", "normal"):
        img = bpy.data.images.new("%s_%s" % (name, kind), size, size)
        if kind == "normal":
            img.colorspace_settings.name = "Non-Color"
        tex = nt.nodes.new("ShaderNodeTexImage")
        tex.image = img
        images[kind] = (img, tex)
    back = _backstop(obj, sculpt, item)
    obj.data.materials.clear()
    obj.data.materials.append(mat)
    for kind, bake_type, extra in (("color", "DIFFUSE", {"pass_filter": {"COLOR"}}),
                                   ("normal", "NORMAL", {"normal_space": "TANGENT"})):
        nt.nodes.active = images[kind][1]
        sculpt.select_set(True)
        back.select_set(True)
        obj.select_set(True)
        bpy.context.view_layer.objects.active = obj
        bpy.ops.object.bake(type=bake_type, **extra)
        img = images[kind][0]
        img.filepath_raw = os.path.join(out_dir, img.name + ".png")
        img.file_format = "PNG"
        img.save()
        img.pack()
        print("BAKE", kind, "→", img.filepath_raw)
    bpy.data.objects.remove(back)
    nt.links.new(images["color"][1].outputs["Color"], bsdf.inputs["Base Color"])
    nmap = nt.nodes.new("ShaderNodeNormalMap")
    nt.links.new(images["normal"][1].outputs["Color"], nmap.inputs["Color"])
    nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])


def main():
    global Z, X
    a = parse()
    fit_wear = _load("fit_wear")
    Z, X = fit_wear["Z"], fit_wear["X"]  # quote sul v04 → corpo aperto
    make_wear = _load("make_wear")
    sculpt, _ = fit_wear["fit"](a)
    body = bpy.data.objects[fit_wear["BODY"]]
    split_body = _load("split_body")
    regions = split_body["face_regions"](body)
    body_w = [body.matrix_world @ v.co for v in body.data.vertices]
    covered = fit_wear["ITEMS"][a.item]["covered"]
    skin = BVHTree.FromPolygons(body_w, [p.vertices[:] for p, r in zip(body.data.polygons, regions)
                                         if r in covered])
    arm_skin = BVHTree.FromPolygons(body_w, [p.vertices[:] for p, r in zip(body.data.polygons, regions)
                                             if r in ("upperarm", "forearm") or (a.item == "gloves" and r == "hands")])
    print("BAKE parete interna tolta: %d facce" % drop_inner_wall(sculpt, skin, arm_skin))
    if a.cut_below:
        bm = bmesh.new()
        bm.from_mesh(sculpt.data)
        mw = sculpt.matrix_world
        low = [f for f in bm.faces if (mw @ f.calc_center_median()).z < a.cut_below]
        bmesh.ops.delete(bm, geom=low, context="FACES")
        bm.to_mesh(sculpt.data)
        bm.free()
        print("BAKE scultura tolta sotto %.2f m: %d facce" % (a.cut_below, len(low)))
    if a.item == "gloves":
        # via le punte delle dita nude di TRELLIS oltre le nocche (--hem = distanza delle nocche dal centro):
        # sennò il bake mette la loro pelle sull'orlo del guanto
        bm = bmesh.new()
        bm.from_mesh(sculpt.data)
        mw = sculpt.matrix_world
        tips = [f for f in bm.faces if abs((mw @ f.calc_center_median()).x) > a.hem]
        bmesh.ops.delete(bm, geom=tips, context="FACES")
        bm.to_mesh(sculpt.data)
        bm.free()
        print("BAKE scultura tolta oltre le nocche (%.3f m): %d facce" % (a.hem, len(tips)))
    if a.item == "trousers":
        obj, caps = trousers(make_wear, a.tris)
    elif a.item == "gloves":
        # la fascia di TRELLIS, larga e squadrata, la stringe già fit_wear._place_gloves sull'avambraccio
        obj, caps = make_wear["build_gloves"](a.fingers), ()
    elif a.item == "boots":
        obj, caps = make_wear["build_boots"](a.tris), ()
    elif a.item == "cap":
        # orlo della mesh pulita appena sopra quello della scultura, sennò sotto la fascia di cuoio il bake trova la pelle
        # caps: alle tempie l'orlo prendeva l'impatto sbagliato e pendeva a punta fuori dalla testa
        obj, caps = make_wear["build_cap"](a.hem + 0.004, math.tan(math.radians(a.tilt)), a.tris), [(0.0, 2.0, 0.03)]
    else:
        obj, caps = tunic(a, sculpt, make_wear), ()
    # dita del guanto: le dita della scultura hanno una posa loro e non combaciano, restano sulla mano del corpo
    fingers = {v.index: v.co.copy() for v in obj.data.vertices
               if a.fingers and abs((obj.matrix_world @ v.co).x) > a.hem - 0.01}
    missing = press(obj, sculpt, a.reach, a.clearance, skin, caps, Z(0.85) if a.item in ("trousers", "boots") else 0.0)
    for i, co in fingers.items():
        obj.data.vertices[i].co = co
    if fingers:
        print("BAKE dita: %d vertici lasciati sulla mano del corpo" % len(fingers))
    if a.item == "boots":  # la pelle sotto il piede spinge la suola in giù: torna sul pavimento
        mw, inv = obj.matrix_world, obj.matrix_world.inverted()
        for v in obj.data.vertices:
            w = mw @ v.co
            if w.z < 0.004:
                v.co = inv @ Vector((w.x, w.y, 0.004))
    if a.item == "cap":  # niente sotto l'orlo: le punte delle tempie tornano sulla linea dell'orlo
        mw, inv = obj.matrix_world, obj.matrix_world.inverted()
        slope, low = math.tan(math.radians(a.tilt)), 0
        for v in obj.data.vertices:
            w = mw @ v.co
            brim = a.hem + 0.004 - slope * w.y
            if w.z < brim:
                v.co = inv @ Vector((w.x, w.y, brim))
                low += 1
        print("BAKE cuffia: %d vertici riportati sull'orlo" % low)
    print("BAKE vertici senza TRELLIS vicino: %d su %d" % (missing, len(obj.data.vertices)))
    if a.pauldrons:  # dopo press: le lame non vanno premute sulla scultura
        print("BAKE spallacci: %d triangoli" % _load("armor_plates")["pauldrons"](obj))
    if a.bracers:
        print("BAKE bracciali: %d triangoli" % _load("armor_plates")["arm_plates"](obj, a.fingers))
    if a.knees or a.greaves:
        print("BAKE ginocchiere %d, schinieri %d triangoli"
              % _load("armor_plates")["leg_plates"](obj, a.knees, a.greaves))

    out_dir = os.path.dirname(a.out)
    bake(obj, sculpt, a.tex, out_dir, a.name, a.item)
    if a.item == "trousers":
        # ogni gamba dalla sua parte e cavallo levigato: la stoffa gonfiata di una gamba sconfinava nell'altra e al centro
        # restavano schegge che non seguivano le gambe. Dopo il bake: prima, i raggi partirebbero da vertici spostati
        legs = _load("separate_legs")["separate_legs"]
        legs(obj)
        assert legs(obj, fix=False)[0] == 0, "gambe ancora incrociate"
    finish(a, obj, sculpt)


def trousers(make_wear, tris):
    """Braghe pulite di make_wear (vita 1,085, giù fino alla caviglia: senza stivali non resta il buco dello stinco)."""
    obj = make_wear["build_trousers"](tris)
    # sotto la gonna della tunica (orlo 0,743) e dentro il gambale degli stivali (fino a 0,43, a 2,2-2,6 cm dalla pelle)
    return obj, [(Z(0.76), 2.0, 0.015), (0.0, Z(0.44), 0.012)]


def tunic(a, sculpt, make_wear):
    # polsini e orlo dove TRELLIS ha l'apertura (bordi rimasti senza la parete interna), dalla parte più corta:
    # l'orlo della manica è obliquo e oltre il bake non trova niente (fasce nere)
    loops = _rim_loops(sculpt)
    cuff_loops = [l for l, length in loops if length > 0.2 and abs(sum(p.x for p in l) / len(l)) > X(0.4)]
    hem_loops = [l for l, length in loops if length > 0.6 and sum(p.z for p in l) / len(l) < Z(0.95)]
    cuffs = sorted(abs(p.x) for l in cuff_loops for p in l)
    hems = sorted(p.z for l in hem_loops for p in l)
    if a.cuff:
        cuffs = [X(a.cuff)]
    cuff = cuffs[len(cuffs) // 2]  # a metà dell'apertura obliqua; dove TRELLIS manca c'è la rete di bake()
    hem = Z(a.hem_at) if a.hem_at else hems[-len(hems) // 20 - 1] + 0.01
    cfg = dict(make_wear["TUNIC"], tris=a.tris, rings=a.rings, cuff_x=cuff, hem_z=hem, flare=0.03)
    print("BAKE polsini a %.3f (apertura TRELLIS %.3f-%.3f), orlo a %.3f (apertura %.3f-%.3f)"
          % (cuff, cuffs[0], cuffs[-1], hem, hems[0], hems[-1]))
    obj = make_wear["build_tunic"](cfg)
    # niente fascia separata per la cintura: premuta sulla stessa cintura di TRELLIS della tunica sotto, le due superfici
    # coincidevano e si alternavano a chiazze. Colore e rilievo della cintura arrivano dal bake sulla tunica
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.material_index == 1], context="FACES")
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    bm.to_mesh(obj.data)
    bm.free()
    return obj


def finish(a, obj, sculpt):
    bpy.data.objects.remove(sculpt)
    obj.name = obj.data.name = a.name  # col modello di TRELLIS nella scena prendeva il nome con ".001"
    print("BAKE %s: %d triangoli" % (a.name, sum(len(p.vertices) - 2 for p in obj.data.polygons)))

    arm = bpy.data.objects["Armature"]
    bpy.ops.object.select_all(action="DESELECT")
    arm.select_set(True)
    obj.select_set(True)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.export_scene.gltf(filepath=a.out, export_format="GLB", use_selection=True, export_animations=False,
                              export_skins=True, export_yup=True)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.splitext(a.out)[0] + ".blend", copy=True)
    print("BAKE →", a.out)


main()
