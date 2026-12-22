"""Capelli e barba del PG da una scultura TRELLIS.2 della testa intera (docs/character.md → "Capelli e barba").

Il concept è un busto di argilla grigia con capelli e barba (art/concept/characters/hair/): TRELLIS fa la testa intera,
quindi la scultura si allinea da sola alla nostra (ICP sulla pelle di argilla) e i capelli finiscono già al posto giusto.

    blender.exe --background art/blender/characters/char_body_base_male_v09.blend --python tools/blender/bake_hair.py --
        <trellis alta.glb> <cartella uscita> [--hair char_hair_short] [--beard char_beard_boxed] [--tex 1024]

1. scultura: un oggetto, cuciture saldate, metallo 0; ogni faccia è capello o argilla dal colore della texture;
2. allineamento: similitudine (ICP con scarto dei peggiori) dei punti di argilla sulla pelle della testa del corpo pieno;
3. gusci: facce della testa del corpo da gioco sotto i capelli (raggio verso fuori che incontra prima capello che
   argilla), divise in capelli e barba, isole piccole tolte (sopracciglia della scultura), poi spinte fino alla
   superficie dei capelli (bordo a filo della pelle);
4. bake di colore e normali dalla scultura con l'argilla ridipinta del colore dei capelli (bordi senza grigio), colore
   portato in toni chiari da tingere nel gioco (`CharacterAppearance.hair_color`);
5. export di ogni pezzo con `Armature`, tutto il peso su B-head, come la cuffia.
Righe: HAIR …
"""
import argparse
import math
import os
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree

PROJECT = os.environ.get("FROSTBORN_ROOT", r"Z:\Zzino\Projects\My Projects\frostborn-like")   # un worktree si indica qui
BODY = "char_body_base_male_v09_skin_game"   # testa da gioco (UV e pesi non servono: i gusci sono pezzi rigidi)
FULL = "char_body_base_male_v09"        # corpo pieno adattato: pelle densa per l'ICP


def parse():
    p = argparse.ArgumentParser()
    p.add_argument("src")
    p.add_argument("out_dir")
    p.add_argument("--hair", default="char_hair_short")
    p.add_argument("--beard", default="char_beard_boxed")
    p.add_argument("--tex", type=int, default=1024)
    p.add_argument("--game", default=BODY, help="corpo da gioco (v09: char_body_base_male_v09_skin_game, con pelle e occhi)")
    p.add_argument("--full", default=FULL, help="corpo pieno adattato (v09: char_body_base_male_v09)")
    p.add_argument("--reach", type=float, default=0.08, help="spessore massimo dei capelli dalla pelle (m)")
    p.add_argument("--edge", type=float, default=0.002, help="distanza dalla pelle del bordo dei gusci (m)")
    p.add_argument("--split-z", type=float, default=0.0,
                   help="sotto questa altezza e davanti all'orecchio è barba (0 = all'altezza degli occhi)")
    p.add_argument("--check", help="salva qui il .blend dopo l'allineamento e i gusci, senza bake")
    return p.parse_args(sys.argv[sys.argv.index("--") + 1:])


# --- 1. scultura --------------------------------------------------------------------------------------------------

def load_sculpt(path):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=path)
    new = [o for o in bpy.data.objects if o not in before]
    meshes = [o for o in new if o.type == "MESH"]
    bpy.ops.object.select_all(action="DESELECT")
    for o in meshes:
        o.select_set(True)
    bpy.context.view_layer.objects.active = meshes[0]
    if len(meshes) > 1:
        bpy.ops.object.join()
    obj = bpy.context.view_layer.objects.active
    obj.parent = None
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    for o in new:
        if o != obj and o.name in bpy.data.objects:
            bpy.data.objects.remove(o)
    obj.name = obj.data.name = "sculpt"
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    bm.to_mesh(obj.data)
    bm.free()
    mat = obj.data.materials[0]
    bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    for link in list(bsdf.inputs["Metallic"].links):
        mat.node_tree.links.remove(link)
    bsdf.inputs["Metallic"].default_value = 0.0
    image = bsdf.inputs["Base Color"].links[0].from_node.image
    return obj, image


def image_px(image):
    w, h = image.size
    return np.array(image.pixels[:], dtype=np.float32).reshape(h, w, 4)


def hair_pixels(rgb):
    """Capelli = scuri o colorati; argilla = grigio chiaro poco saturo (anche la falda bianca)."""
    mx, mn = rgb.max(-1), rgb.min(-1)
    sat = (mx - mn) / np.maximum(mx, 1e-4)
    lum = rgb @ np.array([0.299, 0.587, 0.114], np.float32)
    return (lum < 0.30) | (sat > 0.35)


def face_classes(obj, px):
    """Per faccia: True se capello (colore della texture al centro UV della faccia)."""
    h, w = px.shape[:2]
    uv = obj.data.uv_layers.active.data
    mask = hair_pixels(px[:, :, :3])
    out = np.zeros(len(obj.data.polygons), bool)
    for p in obj.data.polygons:
        u = sum((uv[i].uv for i in p.loop_indices), Vector((0, 0))) / p.loop_total
        x = min(w - 1, max(0, int(u.x * w)))
        y = min(h - 1, max(0, int(u.y * h)))
        out[p.index] = mask[y, x]
    return out


def repaint_clay(image, px):
    """L'argilla prende il colore mediano dei capelli: il bake ai bordi dei gusci non porta grigio."""
    rgb = px[:, :, :3]
    mask = hair_pixels(rgb) & (rgb.sum(-1) > 0.05)
    median = np.median(rgb[mask], axis=0)
    rgb[~mask] = median
    px[:, :, :3] = rgb
    image.pixels[:] = px.ravel()
    image.pack()
    return median


# --- 2. allineamento ----------------------------------------------------------------------------------------------

def similarity(src, dst):
    a0, b0 = src - src.mean(0), dst - dst.mean(0)
    u, s, vt = np.linalg.svd(b0.T @ a0)
    d = np.sign(np.linalg.det(u @ vt))
    D = np.diag([1, 1, d])
    r = u @ D @ vt
    scale = (s * np.diag(D)).sum() / (a0 ** 2).sum()
    t = dst.mean(0) - scale * r @ src.mean(0)
    return scale, r, t


def to_matrix(scale, r, t):
    m = Matrix.Identity(4)
    for i in range(3):
        for j in range(3):
            m[i][j] = r[i, j] * scale
        m[i][3] = t[i]
    return m


def head_skin(full):
    g = full.vertex_groups["B-head"].index
    fw = full.matrix_world
    return np.array([fw @ v.co for v in full.data.vertices
                     if any(e.group == g and e.weight > 0.5 for e in v.groups)])


HAIR_TOP = 0.02      # capelli sopra il cranio (m)
BEARD_DROP = 0.035   # barba sotto il mento (m)
TRIS = {"hair": 900, "beard": 600}   # dopo la decimazione (corpo 9972, budget del PG vestito ~10-12k)
LIPS = (0.03, 0.008, 0.004)   # mezza larghezza, sotto e sopra la fessura (m)
MOUSTACHE = 0.032    # mezza larghezza dei baffi (m), fino agli angoli della bocca
STUBBLE_SMOOTH = 6   # passate in più per la sfumatura sulla pelle
SMOOTH = 3            # passate di levigatura del campo capelli/pelle (bordo più morbido)
INSET = 0.003        # guscio un po' dentro la scultura: spinto fino al filo, tra le ciocche sporgeva


def chin_z(skin):
    """Mento: dove il profilo davanti (y minima sulla linea di mezzo) torna più indietro di colpo sotto il naso."""
    mid = skin[np.abs(skin[:, 0]) < 0.02]
    nose = mid[np.argmin(mid[:, 1])]
    bands = np.arange(nose[2] - 0.03, nose[2] - 0.16, -0.005)
    front = [mid[(mid[:, 2] < z) & (mid[:, 2] >= z - 0.005), 1].min(initial=np.inf) for z in bands]
    jump = np.diff(front)
    return float(bands[int(np.argmax(np.where(np.isfinite(jump), jump, -1))) + 1])


def align(sculpt, classes, skin):
    """Punti fissi: cima dei capelli = cranio + HAIR_TOP, fondo della barba = mento − BEARD_DROP (scala e altezza),
    centro della testa a metà altezza (x, y); poi solo traslazione rifinita sull'argilla (non può rimpicciolire).
    L'ICP con la scala libera restringeva la scultura fino a farla stare sulla faccia."""
    c = np.array([p.center for p in sculpt.data.polygons])
    hair = c[classes]
    top_s, bottom_s = np.quantile(hair[:, 2], 0.999), np.quantile(hair[:, 2], 0.03)
    top, chin = skin[:, 2].max(), chin_z(skin)
    s = (top + HAIR_TOP - (chin - BEARD_DROP)) / (top_s - bottom_s)
    zm_s = 0.5 * (top_s + bottom_s)
    band = c[np.abs(c[:, 2] - zm_s) < 0.03 * (top_s - bottom_s)]
    band = band[np.abs(band[:, 0] - np.median(hair[:, 0])) < 0.5 * (top_s - bottom_s)]  # senza la falda
    zm = 0.5 * (top + chin)
    sk = skin[np.abs(skin[:, 2] - zm) < 0.01]
    ctr_s = 0.5 * (band.min(0) + band.max(0))
    ctr = 0.5 * (sk.min(0) + sk.max(0))
    t = np.array([ctr[0] - s * ctr_s[0], ctr[1] - s * ctr_s[1], top + HAIR_TOP - s * top_s])
    clay = c[~classes] * s + t
    clay = clay[(clay[:, 2] > chin - BEARD_DROP) & (clay[:, 2] < top)]
    kd = KDTree(len(skin))
    for i, p in enumerate(skin):
        kd.insert(p, i)
    kd.balance()
    shift = np.zeros(3)
    for it in range(20):
        d = np.array([kd.find(p)[0] for p in clay + shift]) - (clay + shift)
        e = np.linalg.norm(d, axis=1)
        step = d[e < np.quantile(e, 0.7)].mean(0)
        step[2] = 0.0  # l'altezza la fissano cima e mento
        shift += step
    err = np.linalg.norm(np.array([kd.find(p)[0] for p in clay + shift]) - (clay + shift), axis=1)
    print("HAIR punti fissi: cranio %.3f mento %.3f scala %.3f, rifinitura %s mm, scarto argilla mediano %.4f m"
          % (top, chin, s, np.round(shift * 1000, 1), np.median(err)))
    sculpt.data.transform(to_matrix(s, np.eye(3), t + shift))
    sculpt.data.update()


# --- 3. gusci -----------------------------------------------------------------------------------------------------

def shells(a, game, full, sculpt, classes, chin):
    """Campo per vertice della testa densa: 1 se il raggio verso fuori incontra prima capello che argilla, levigato;
    ogni pezzo è la parte con campo × zona (barba o capelli, sfumata) sopra 0,5, tagliata lungo la curva a 0,5.
    Prendendo facce intere il bordo veniva a gradini (testa da gioco) o a scaletta (testa densa)."""
    split_body = {"__name__": "split_body"}
    exec(open(os.path.join(PROJECT, "tools", "blender", "split_body.py"), encoding="utf-8").read(), split_body)
    regions = split_body["face_regions"](full)
    eyes = {i for i, m in enumerate(game.data.materials) if m and m.name.startswith("char_eyes")}
    tree = BVHTree.FromObject(sculpt, bpy.context.evaluated_depsgraph_get())
    me = full.data
    gw = full.matrix_world
    head = {i for p in me.polygons if regions[p.index] == "head" for i in p.vertices}
    pos = np.array([gw @ v.co for v in me.vertices])
    field = np.zeros(len(me.vertices))
    for i in head:
        v = me.vertices[i]
        n = (gw.to_3x3() @ v.normal).normalized()
        loc, nor, idx, dist = tree.ray_cast(Vector(pos[i]) - n * 0.005, n, a.reach + 0.005)
        if loc is not None and classes[idx]:
            field[i] = 1.0
    field[(pos[:, 2] < chin - 0.01) & (pos[:, 1] < 0.04)] = 0.0  # collo sotto il mento: la barba sopra lo tirava giù
    mouth = mouth_z(pos, head, chin)
    lips = (np.abs(pos[:, 0]) < LIPS[0]) & (pos[:, 2] > mouth - LIPS[1]) & (pos[:, 2] < mouth + LIPS[2]) & (pos[:, 1] < -0.04)
    field[lips] = 0.0  # labbra libere: i baffi di TRELLIS scendevano sul labbro superiore
    mid = pos[(np.abs(pos[:, 0]) < 0.02) & (pos[:, 1] < -0.04) & (pos[:, 2] > chin)]
    nose = mid[np.argmin(mid[:, 1]), 2]
    tache = ((np.abs(pos[:, 0]) < MOUSTACHE) & (pos[:, 2] > mouth + LIPS[2]) & (pos[:, 2] < nose - 0.012)
             & (pos[:, 1] < -0.04))
    corners = ((np.abs(pos[:, 0]) > MOUSTACHE - 0.008) & (np.abs(pos[:, 0]) < MOUSTACHE + 0.008)
               & (pos[:, 2] > mouth - 0.025) & (pos[:, 2] < mouth + LIPS[2] + 0.004) & (pos[:, 1] < -0.04))
    under = ((np.abs(pos[:, 0]) < MOUSTACHE + 0.004) & (pos[:, 2] > chin - 0.01) & (pos[:, 2] < mouth - LIPS[1] - 0.003)
             & (pos[:, 1] < -0.04))
    tache |= corners | under  # anche il mento sotto il labbro: la scultura lì era argilla, il concept è barba piena  # raccordi agli angoli della bocca: i baffi da soli restavano staccati dalla barba
    field[tache] = 1.0  # baffi: dal labbro i raggi prendevano l'argilla (faccia della scultura ~1,7 cm fuori)
    print("HAIR bocca a %.3f m, %d vertici delle labbra liberi" % (mouth, int(lips.sum())))
    near = [[] for _ in me.vertices]
    for e in me.edges:
        near[e.vertices[0]].append(e.vertices[1])
        near[e.vertices[1]].append(e.vertices[0])
    for _ in range(SMOOTH):
        field = np.array([0.5 * field[i] + 0.5 * field[n].mean() if i in head and n else 0.0
                          for i, n in enumerate(near)])
    ge = game.matrix_world
    eye_z = max((ge @ game.data.vertices[i].co).z for p in game.data.polygons if p.material_index in eyes
                for i in p.vertices)
    split_z = a.split_z or eye_z - 0.01
    ear_y = 0.0
    beard = np.clip((split_z - pos[:, 2]) / 0.01 + 0.5, 0, 1) * np.clip((ear_y - pos[:, 1]) / 0.01 + 0.5, 0, 1)
    # maschera per la pelle (barba corta e attaccatura dipinte sotto il bordo dei gusci): campo allargato e sfumato
    stubble = field.copy()
    for _ in range(STUBBLE_SMOOTH):
        stubble = np.array([0.5 * stubble[i] + 0.5 * stubble[n].mean() if i in head and n else 0.0
                            for i, n in enumerate(near)])
    stubble[lips] = 0.0
    np.save(os.path.join(a.out_dir, "skin_stubble.npy"), np.stack([stubble * (1 - beard), stubble * beard]))
    return {"hair": make_shell(a, full, field * (1 - beard), tree, "hair"),
            "beard": make_shell(a, full, field * beard, tree, "beard")}


def mouth_z(pos, head, chin):
    """Fessura della bocca: tra mento e naso, la fascia di 5 mm con più vertici sulla linea di mezzo davanti (labbra
    fitte). Senza il limite del naso vincevano le palpebre."""
    idx = np.array(sorted(head))
    mid = pos[idx][(np.abs(pos[idx, 0]) < 0.02) & (pos[idx, 1] < -0.04)]
    nose = mid[np.argmin(mid[:, 1]), 2]
    mid = mid[(mid[:, 2] > chin) & (mid[:, 2] < nose - 0.01)]
    zs = np.arange(mid[:, 2].min(), mid[:, 2].max(), 0.005)
    counts = [((mid[:, 2] >= z) & (mid[:, 2] < z + 0.005)).sum() for z in zs]
    return float(zs[int(np.argmax(counts))] + 0.0025)


def iso_cut(bm, layer, level=0.5):
    """Taglia la mesh lungo la curva dove il campo vale `level` e toglie la parte sotto."""
    for e in list(bm.edges):
        v0, v1 = e.verts
        f0, f1 = v0[layer], v1[layer]
        if (f0 - level) * (f1 - level) < 0:
            _, nv = bmesh.utils.edge_split(e, v0, (level - f0) / (f1 - f0))
            nv[layer] = level
    for f in list(bm.faces):
        cut = [v for v in f.verts if v[layer] == level]
        if len(cut) == 2 and not any(cut[1] in e.verts for e in cut[0].link_edges):
            bmesh.ops.connect_verts(bm, verts=cut)
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if max(v[layer] for v in f.verts) <= level], context="FACES")
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")


def make_shell(a, full, field, tree, key):
    obj = full.copy()
    obj.data = full.data.copy()
    obj.name = obj.data.name = key
    bpy.context.scene.collection.objects.link(obj)
    obj.modifiers.clear()
    obj.vertex_groups.clear()
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    layer = bm.verts.layers.float.new("hair")
    bm.verts.ensure_lookup_table()
    for v in bm.verts:
        v[layer] = float(field[v.index])
    iso_cut(bm, layer)
    # isole piccole via (sopracciglia di argilla scura, macchie): si tiene ciò che ha almeno il 15% delle facce
    seen, islands = set(), []
    for f in bm.faces:
        if f in seen:
            continue
        stack, isl = [f], []
        seen.add(f)
        while stack:
            g = stack.pop()
            isl.append(g)
            for e in g.edges:
                for h in e.link_faces:
                    if h not in seen:
                        seen.add(h)
                        stack.append(h)
        islands.append(isl)
    big = max(len(i) for i in islands)
    drop = [f for i in islands if len(i) < 0.15 * big for f in i]
    bmesh.ops.delete(bm, geom=drop, context="FACES")
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    # spinta: ogni vertice fino al primo impatto verso fuori (capelli), levigata; il bordo resta a filo della pelle
    mw = obj.matrix_world
    inv = mw.inverted()
    bm.normal_update()
    skin = {v: (mw @ v.co, (mw.to_3x3() @ v.normal).normalized()) for v in bm.verts}
    push = {}
    for v, (p, n) in skin.items():
        loc, nor, idx, dist = tree.ray_cast(p - n * 0.005, n, a.reach + 0.005)
        push[v] = max(a.edge, dist - 0.005 - INSET) if loc is not None else a.edge
    for _ in range(4):
        push = {v: 0.5 * d + 0.5 * sum(push[e.other_vert(v)] for e in v.link_edges) / max(1, len(v.link_edges))
                for v, d in push.items()}
    # verso il bordo lo spessore cala fino a quello del bordo: due anelli di sfumatura
    boundary = {v for v in bm.verts if v.is_boundary}
    ring1 = {e.other_vert(v) for v in boundary for e in v.link_edges} - boundary
    ring2 = {e.other_vert(v) for v in ring1 for e in v.link_edges} - boundary - ring1
    for v in bm.verts:
        k = 0.0 if v in boundary else 0.33 if v in ring1 else 0.66 if v in ring2 else 1.0
        p, n = skin[v]
        v.co = inv @ (p + n * (a.edge + k * (push[v] - a.edge)))
    bm.to_mesh(obj.data)
    bm.free()
    for p in obj.data.polygons:
        p.use_smooth = True
    obj.data.materials.clear()
    tris = sum(len(p.vertices) - 2 for p in obj.data.polygons)
    if tris > TRIS[key]:
        dec = obj.modifiers.new("dec", "DECIMATE")
        dec.ratio = TRIS[key] / tris
        dec.use_symmetry = True
        dec.symmetry_axis = "X"
        bpy.context.view_layer.objects.active = obj
        bpy.ops.object.modifier_apply(modifier=dec.name)
    pushes = list(push.values())
    print("HAIR %s: %d → %d triangoli, spessore mediano %.3f m, massimo %.3f m"
          % (key, tris, sum(len(p.vertices) - 2 for p in obj.data.polygons), float(np.median(pushes)), max(pushes)))
    return obj


# --- 4-5. bake ed export --------------------------------------------------------------------------------------------

def bake(a, obj, sculpt, name):
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 1
    b = scene.render.bake
    b.use_selected_to_active = True
    b.cage_extrusion = 0.02
    b.max_ray_distance = 0.06
    b.margin = 8
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    while obj.data.uv_layers:
        obj.data.uv_layers.remove(obj.data.uv_layers[0])
    obj.data.uv_layers.new(name="UVMap")
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=1.15, island_margin=0.01)
    bpy.ops.object.mode_set(mode="OBJECT")
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Roughness"].default_value = 0.85
    images = {}
    for kind in ("color", "normal"):
        img = bpy.data.images.new("%s_%s" % (name, kind), a.tex, a.tex)
        if kind == "normal":
            img.colorspace_settings.name = "Non-Color"
        tex = nt.nodes.new("ShaderNodeTexImage")
        tex.image = img
        images[kind] = (img, tex)
    obj.data.materials.append(mat)
    for kind, bake_type, extra in (("color", "DIFFUSE", {"pass_filter": {"COLOR"}}),
                                   ("normal", "NORMAL", {"normal_space": "TANGENT"})):
        nt.nodes.active = images[kind][1]
        bpy.ops.object.select_all(action="DESELECT")
        sculpt.select_set(True)
        obj.select_set(True)
        bpy.context.view_layer.objects.active = obj
        bpy.ops.object.bake(type=bake_type, **extra)
    # colore in toni chiari: il gioco lo moltiplica per il colore dei capelli (mediana → 0,8)
    img = images["color"][0]
    px = image_px(img)
    rgb = px[:, :, :3]
    used = rgb.sum(-1) > 0.01
    lum = rgb @ np.array([0.2126, 0.7152, 0.0722], np.float32)
    k = 0.8 / max(1e-3, float(np.median(lum[used])))
    grey = np.clip(lum * k, 0, 1)[..., None]
    px[:, :, :3] = np.where(used[..., None], grey, 0.8)
    img.pixels[:] = px.ravel()
    for kind in ("color", "normal"):
        im = images[kind][0]
        im.filepath_raw = os.path.join(a.out_dir, im.name + ".png")
        im.file_format = "PNG"
        im.save()
        im.pack()
    nt.links.new(images["color"][1].outputs["Color"], bsdf.inputs["Base Color"])
    nmap = nt.nodes.new("ShaderNodeNormalMap")
    nt.links.new(images["normal"][1].outputs["Color"], nmap.inputs["Color"])
    nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])
    print("HAIR %s: bake %d px" % (name, a.tex))


def export(a, obj, name):
    arm = bpy.data.objects["Armature"]
    obj.name = obj.data.name = name
    g = obj.vertex_groups.new(name="B-head")
    g.add(range(len(obj.data.vertices)), 1.0, "REPLACE")
    obj.parent = arm
    obj.matrix_parent_inverse = arm.matrix_world.inverted()
    obj.modifiers.new("Armature", "ARMATURE").object = arm
    bpy.ops.object.select_all(action="DESELECT")
    arm.select_set(True)
    obj.select_set(True)
    bpy.context.view_layer.objects.active = arm
    out = os.path.join(a.out_dir, name + "_cand.glb")
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", use_selection=True, export_animations=False,
                              export_skins=True, export_yup=True)
    print("HAIR %s: %d triangoli → %s" % (name, sum(len(p.vertices) - 2 for p in obj.data.polygons), out))


def main():
    a = parse()
    os.makedirs(a.out_dir, exist_ok=True)
    arm = bpy.data.objects["Armature"]
    if arm.animation_data:
        arm.animation_data.action = None
    for pb in arm.pose.bones:
        pb.matrix_basis.identity()
    bpy.context.view_layer.update()
    sculpt, image = load_sculpt(a.src)
    px = image_px(image)
    classes = face_classes(sculpt, px)
    print("HAIR scultura: %d facce, %.0f%% capelli" % (len(classes), 100 * classes.mean()))
    skin = head_skin(bpy.data.objects[a.full])
    align(sculpt, classes, skin)
    pieces = shells(a, bpy.data.objects[a.game], bpy.data.objects[a.full], sculpt, classes, chin_z(skin))
    if a.check:
        bpy.ops.wm.save_as_mainfile(filepath=a.check, copy=True)
        print("HAIR controllo →", a.check)
        return
    color = repaint_clay(image, px)
    print("HAIR colore mediano dei capelli (sRGB) %.2f %.2f %.2f" % tuple(color))
    for key, name in (("hair", a.hair), ("beard", a.beard)):
        bake(a, pieces[key], sculpt, name)
        export(a, pieces[key], name)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(a.out_dir, "hair_work.blend"), copy=True)


main()
