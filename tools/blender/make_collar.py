"""Collo di pelliccia sulle spalle (outfit base), senza TRELLIS: il concept di pelliccia sfrangiata manda TRELLIS.2 fuori
memoria (skill asset-outfit → Problemi noti). La forma si ricava dalla tunica indossata, la pelliccia sta nella texture.

    blender.exe --background art/blender/characters/char_body_base_male_v07.blend --python tools/blender/make_collar.py -- \
        <tunica_hires.glb> <out.glb> [--seg 32] [--rings 7]

Griglia ad anelli: per ogni angolo attorno al collo un raggio parte da un punto sull'asse del collo e scende verso
fuori; dove incontra la tunica nasce un "meridiano" che segue la superficie dallo scollo fino alla lunghezza voluta
(più lunga sui lati, fino alla punta della spalla; più corta davanti e dietro). Ogni punto si alza lungo la normale
della tunica secondo un profilo di spessore: zero allo scollo e all'orlo (che si ripiegano sotto), gonfio in mezzo, così
il bordo esce tondo. UV: u attorno al collo, v dallo scollo all'orlo (il pelo scende verso l'orlo).
Pesi: copiati dal vertice più vicino della tunica (il collo si muove come la stoffa sotto), poi levigati lungo l'anello.
Esce il glb (Armature + mesh `wear_collar_base`) e il .blend accanto.
"""
import argparse
import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree

PROJECT = r"Z:\Zzino\Projects\My Projects\frostborn-like"
BODY = "char_body_base_male_v07_game"
_marks = {"__name__": "body_marks"}
exec(open(os.path.join(PROJECT, "tools", "blender", "body_marks.py"), encoding="utf-8").read(), _marks)
Z, X = _marks["mapper"](bpy.data.objects[BODY])

AXIS = Vector((0.0, -0.01, 0.0))   # asse del collo in pianta (davanti = -y)
CENTER_Z = Z(1.30)                 # i raggi puntano qui, dentro il petto (prendono anche petto e schiena, ripidi)
A_IN = 80.0                        # elevazione (gradi) da cui si cerca lo scollo della tunica, scendendo
# elevazione dell'orlo: lati fino alla punta della spalla, davanti e dietro su petto e schiena alta
A_SIDE, A_FRONT, A_BACK = 44.0, 40.0, 50.0
BACK_EDGE_Z = Z(1.44)              # dietro l'orlo si ferma a questa altezza: la schiena è ripida e a raggi uguali scendeva a V
REPEAT = 3.0                       # ripetizioni della texture attorno al collo (ciocche non schiacciate)
V_SPAN = 0.5                       # quanta altezza della texture copre il collo dallo scollo all'orlo (ciocche grandi)
TEX = 512                          # lato delle texture nel glb
# file di ciuffi: (t della radice, quante attorno al collo, lunghezza m, quanto si alza la punta m)
CARD_ROWS = [(0.30, 34, -0.075, 0.012), (0.0, 36, 0.07, 0.02), (0.18, 40, 0.075, 0.016), (0.36, 44, 0.08, 0.014), (0.55, 46, 0.08, 0.014),
             (0.74, 50, 0.085, 0.012)]
CARD_WIDTH = 0.05
SMOOTH = 5                         # passate di levigatura della griglia
# spessore lungo il meridiano (t 0 → 1): rotolo allo scollo, gonfio in mezzo, orlo tondo ripiegato sotto
THICK = [(0.0, 0.024), (0.12, 0.050), (0.35, 0.065), (0.65, 0.058), (0.85, 0.040), (0.95, 0.022), (1.0, 0.008)]
NECK_TOP = Z(1.53)                  # base del collo (pelle della testa sotto, niente mento) presa nella superficie
GAP = 0.03                         # distanza minima della base dal busto liscio; dove la tunica sta più fuori, sopra la tunica
NECK_CLEAR = 0.014                 # distanza minima dalla pelle del collo
# bordo che sale attorno al collo: cima dietro e sui lati sotto la nuca, davanti sotto il mento (lì c'è la barba)
RISE_TOP_BACK, RISE_TOP_FRONT = 1.588, 1.535   # quota della cima (m, corpo v07)
RISE_RINGS = 3
RISE_CLEAR = (0.032, 0.02)        # distanza dalla pelle del collo: alla base (sopra la tunica) e in cima
RISE_NECK = 0.75                  # quanto pesa B-neck in cima al bordo (alla base: i pesi del guscio)
# file di ciuffi sul bordo: (frazione d'altezza della radice, quanti, quanto sporgono sopra la cima m)
RISE_CARDS = [(0.0, 32, 0.02), (0.5, 34, 0.03)]
COLOR = (0.15, 0.105, 0.072)        # guscio sotto i ciuffi: il tono medio del pelo, così tra un ciuffo e l'altro non si vede un buco


def _interp(table, t):
    for (a, va), (b, vb) in zip(table, table[1:]):
        if t <= b:
            f = (t - a) / (b - a)
            f = f * f * (3 - 2 * f)
            return va + (vb - va) * f
    return table[-1][1]


def _alpha_end(theta):
    """Elevazione (gradi, dal centro nel petto) dell'orlo: θ=0 lato +x, π/2 dietro (+y), 3π/2 davanti."""
    c, s = math.cos(theta), math.sin(theta)
    front_back = A_BACK if s > 0 else A_FRONT
    return A_SIDE * c * c + front_back * s * s


def _cast(tree, theta, alpha):
    """Raggio da fuori verso il centro nel petto, alla direzione θ ed elevazione α: impatto sulla faccia esterna."""
    d = Vector((math.cos(theta) * math.cos(alpha), math.sin(theta) * math.cos(alpha), math.sin(alpha)))
    center = Vector((AXIS.x, AXIS.y, CENTER_Z))
    hit, normal, _, _ = tree.ray_cast(center + d * 0.8, -d, 0.8)
    if hit is None or normal.dot(d) <= 0:  # mancata, o parete interna vista dallo scollo
        return None
    return hit, normal


def _game_image(path, name, data, alpha=False):
    """Copia a TEX px della texture, col nome che l'export glTF userà per il file (Godot lo estrae così)."""
    src = bpy.data.images.load(path)
    if alpha:
        src.alpha_mode = "STRAIGHT"
    src.scale(TEX, TEX // 2 if alpha else TEX)
    out = os.path.join(bpy.app.tempdir, name + ".png")
    src.filepath_raw = out
    src.file_format = "PNG"
    src.save()
    img = bpy.data.images.load(out)
    img.name = name
    if data:
        img.colorspace_settings.name = "Non-Color"
    img.pack()
    return img


def _shell(grid, seg, rings, u, t):
    """Punto e normale del guscio a u (0..1 attorno al collo) e t (0 scollo … 1 orlo), interpolati sulla griglia."""
    x = (u % 1.0) * seg
    i = int(x) % seg
    j = (i + 1) % seg
    fx = x - int(x)
    y = min(max(t, 0.0), 1.0) * rings
    r = min(int(y), rings - 1)
    fy = y - r
    def at(a, b):
        return grid[a][b].co, grid[a][b].normal
    (p00, n00), (p01, n01), (p10, n10), (p11, n11) = at(i, r), at(i, r + 1), at(j, r), at(j, r + 1)
    p = (p00 * (1 - fy) + p01 * fy) * (1 - fx) + (p10 * (1 - fy) + p11 * fy) * fx
    n = (n00 * (1 - fy) + n01 * fy) * (1 - fx) + (n10 * (1 - fy) + n11 * fy) * fx
    return p, n.normalized(), grid[i if fx < 0.5 else j][min(rings, round(y))].index


def _add_riser(bm, uv, grid, seg, rings, skin, cards):
    """Bordo di pelo che sale dallo scollo del guscio attorno al collo, staccato dalla pelle, con ciuffi rivolti in su.
    Restituisce i vertici del bordo (in ordine) come (indice, vertice del guscio sotto, frazione d'altezza) e, per
    i vertici dei suoi ciuffi, il vertice del bordo sotto e la normale."""
    import random
    random.seed(11)
    ring = []
    rise = []  # per meridiano: [vertice del guscio, anello 1 … RISE_RINGS]
    for i in range(seg):
        theta = 2 * math.pi * i / seg
        d = Vector((math.cos(theta), math.sin(theta), 0.0))
        front = max(0.0, -math.sin(theta)) ** 2
        top = RISE_TOP_BACK + (RISE_TOP_FRONT - RISE_TOP_BACK) * front
        p0 = grid[i][0].co
        col = [grid[i][0]]
        for k in range(1, RISE_RINGS + 1):
            f = k / RISE_RINGS
            z = p0.z + max(0.0, top - p0.z) * f
            o = Vector((AXIS.x, AXIS.y, z)) + d * 0.3
            hit, _, _, dist = skin.ray_cast(o, -d, 0.3)
            r_skin = 0.3 - dist if hit else (p0 - Vector((AXIS.x, AXIS.y, p0.z))).length - RISE_CLEAR[0]
            clear = RISE_CLEAR[0] + (RISE_CLEAR[1] - RISE_CLEAR[0]) * f
            q = Vector((AXIS.x, AXIS.y, z)) + d * (r_skin + clear)
            q = p0.lerp(q, min(1.0, 0.5 + f))  # il primo anello parte dal guscio e piega verso l'alto
            v = bm.verts.new(q)
            col.append(v)
            ring.append((v, grid[i][0], f))
        rise.append(col)
    faces = []
    for i in range(seg):
        j = (i + 1) % seg
        for k in range(RISE_RINGS):
            f = bm.faces.new((rise[i][k], rise[j][k], rise[j][k + 1], rise[i][k + 1]))
            f.smooth = True
            for loop in f.loops:
                loop[uv].uv = (0.0, 1.0)
            faces.append((f, Vector((math.cos(2 * math.pi * i / seg), math.sin(2 * math.pi * i / seg), 0))))
    bm.normal_update()
    if sum(f.normal.dot(d) for f, d in faces) < 0:  # tutto il bordo guarda fuori
        for f, _ in faces:
            f.normal_flip()
    bm.verts.index_update()
    info = [(v.index, g.index, f) for v, g, f in ring]
    # ciuffi in su: radice sul bordo, punta oltre la cima, appena aperti verso fuori
    root_of, normal_of = {}, {}
    for h0, count, over in (RISE_CARDS if cards else []):
        for k in range(count):
            u = (k + random.uniform(-0.35, 0.35)) / count
            i = int(u * seg) % seg
            theta = 2 * math.pi * u
            d = Vector((math.cos(theta), math.sin(theta), 0.0))
            kr = min(RISE_RINGS - 1, int(h0 * RISE_RINGS))
            base = rise[i][kr].co
            top_v = rise[i][RISE_RINGS].co
            L = (top_v.z - base.z) + over * random.uniform(0.7, 1.3)
            if L < 0.025:
                continue
            up = (Vector((0, 0, 1.0)) + d * random.uniform(0.15, 0.4)).normalized()
            up = Matrix.Rotation(math.radians(random.uniform(-15, 15)), 3, d) @ up
            side = up.cross(d).normalized()
            w = CARD_WIDTH * random.uniform(0.85, 1.15)
            q = random.randrange(4)
            u0, u1 = ((q + 1) / 4, q / 4) if random.random() < 0.5 else (q / 4, (q + 1) / 4)
            verts = []
            for s_, under in ((0.0, rise[i][kr]), (0.5, rise[i][min(RISE_RINGS, kr + 1)]), (1.0, rise[i][RISE_RINGS])):
                p = base + d * 0.005 + up * L * s_ + d * 0.012 * s_ * s_
                ww = w * (1.0 - 0.15 * s_)
                pair = (bm.verts.new(p - side * ww / 2), bm.verts.new(p + side * ww / 2))
                for v in pair:
                    root_of[v] = under
                    normal_of[v] = d
                verts.append((*pair, 1.0 - s_ * 0.95))
            for a, b in zip(verts, verts[1:]):
                f = bm.faces.new((a[0], b[0], b[1], a[1]))
                f.material_index = 1
                f.smooth = True
                for loop, (uu, vv) in zip(f.loops, ((u0, a[2]), (u0, b[2]), (u1, b[2]), (u1, a[2]))):
                    loop[uv].uv = (uu, vv)
    bm.verts.index_update()
    return info, {v.index: r.index for v, r in root_of.items()}, {v.index: n for v, n in normal_of.items()}


def _add_cards(bm, uv, grid, seg, rings, tunic_tree):
    """Ciuffi: carte a due segmenti in file sovrapposte (come tegole) dallo scollo all'orlo, coi ciuffi dell'atlante
    (4 affiancati, radice in alto). L'ultima fila sporge oltre l'orlo e le punte si posano sulla tunica: la sagoma
    diventa irsuta e il collo non galleggia. Le file con lunghezza negativa puntano verso il collo (coprono lo scollo).
    Restituisce, per ogni vertice delle carte, il vertice del guscio sotto (per i pesi) e la normale del guscio alla radice."""
    import random
    random.seed(7)
    root_of, normal_of = {}, {}
    total = 0
    for t0, count, length, rise in CARD_ROWS:
        for k in range(count):
            u = (k + random.uniform(-0.3, 0.3)) / count
            L = length * random.uniform(0.7, 1.3)
            w = CARD_WIDTH * random.uniform(0.85, 1.15)
            p0, n0, root = _shell(grid, seg, rings, u, t0)
            p1, _, _ = _shell(grid, seg, rings, u, t0 + 0.05)
            down = (p1 - p0).normalized()
            # ogni carta ruotata un po' sulla superficie: i ciuffi non si allineano a righe
            down = Matrix.Rotation(math.radians(random.uniform(-18, 18)), 3, n0) @ down
            side = n0.cross(down).normalized()
            pts, under = [], []
            for s in (0.0, 0.5, 1.0):  # la carta segue il guscio e si alza verso la punta
                # lungo il meridiano: ~0,16 m dallo scollo all'orlo
                t = t0 + s * L / 0.16
                p, n, idx = _shell(grid, seg, rings, u, t)
                p = p + (down - (p1 - p0).normalized()) * s * L  # scarto laterale dovuto alla rotazione
                under.append(idx)
                if t > 1.0:  # oltre l'orlo: la punta ricade e si posa sulla tunica
                    p = p + (down * 0.5 + Vector((0, 0, -1.0))).normalized() * (t - 1.0) * 0.16
                    hit, hn, _, _ = tunic_tree.find_nearest(p)
                    if hit is not None:
                        hn = hn if hn.dot(n0) > 0 else -hn
                        p, n = hit, hn
                    pts.append(p + n * 0.006)
                    continue
                if t < 0.0:  # verso il collo: sale e copre lo scollo della tunica
                    p = p + (-down + Vector((0, 0, 1.0))).normalized() * (-t) * 0.16
                pts.append(p + n * (0.004 + rise * s))
            q = random.randrange(4)
            flip = random.random() < 0.5
            u0, u1 = (q + 1) / 4, q / 4
            if flip:
                u0, u1 = u1, u0
            verts = []
            for s, p, idx in zip((0.0, 0.5, 1.0), pts, under):
                ww = w * (1.0 - 0.15 * s)
                pair = (bm.verts.new(p - side * ww / 2), bm.verts.new(p + side * ww / 2))
                for v in pair:  # pesi del guscio sotto ogni punto: la carta si piega col guscio e non se ne stacca
                    root_of[v] = idx
                    normal_of[v] = n0
                verts.append((*pair, 1.0 - s * 0.95))
            for a, b in zip(verts, verts[1:]):
                f = bm.faces.new((a[0], b[0], b[1], a[1]))
                f.material_index = 1
                f.smooth = True
                for loop, (uu, vv) in zip(f.loops, ((u0, a[2]), (u0, b[2]), (u1, b[2]), (u1, a[2]))):
                    loop[uv].uv = (uu, vv)
                if f.normal.dot(n0) < 0:
                    f.normal_flip()
            total += 1
    bm.verts.index_update()
    print("COLLAR carte: %d" % total)
    return ({v.index: r for v, r in root_of.items()}, {v.index: n for v, n in normal_of.items()})


def build(tunic, seg, rings, albedo=None, normal=None, tufts=None):
    body = bpy.data.objects[BODY]
    tw = tunic.matrix_world
    tverts = [tw @ v.co for v in tunic.data.vertices]
    tun_tree = BVHTree.FromPolygons(tverts, [p.vertices[:] for p in tunic.data.polygons])
    bw = body.matrix_world
    bverts = [bw @ v.co for v in body.data.vertices]
    skin = BVHTree.FromPolygons(bverts, [p.vertices[:] for p in body.data.polygons])
    # base liscia: busto e braccia del corpo (la tunica di TRELLIS è piena di bozzi che bucherebbero l'orlo); senza la
    # testa, così i raggi vicino al collo non prendono il mento
    split_body = {"__name__": "split_body"}
    exec(open(os.path.join(PROJECT, "tools", "blender", "split_body.py")).read(), split_body)
    regions = split_body["face_regions"](body)
    tree = BVHTree.FromPolygons(bverts, [p.vertices[:] for p, r in zip(body.data.polygons, regions)
                                         if r in ("torso", "upperarm")
                                         or (r == "head" and p.center.z < NECK_TOP)])

    # griglia: meridiani di raggi verso il centro nel petto, dallo scollo della tunica all'orlo; poi levigata
    base, norm = [], []
    for i in range(seg):
        theta = 2 * math.pi * i / seg
        a_end = math.radians(_alpha_end(theta))
        if math.sin(theta) > 0.2:  # dietro: si ferma prima se scende sotto BACK_EDGE_Z
            a = math.radians(A_IN)
            while a > a_end:
                hit = _cast(tree, theta, a)
                if hit is not None and hit[0].z < BACK_EDGE_Z:
                    a_end = a
                    break
                a -= math.radians(0.25)
        # lo scollo del collo di pelliccia parte dallo scollo della tunica (più su i raggi entrano nel busto)
        a_in = math.radians(A_IN)
        while _cast(tree, theta, a_in) is None and a_in > a_end + 0.1:
            a_in -= math.radians(0.25)
        col_p, col_n = [], []
        for r in range(rings + 1):
            hit = _cast(tree, theta, a_in + (a_end - a_in) * r / rings)
            if hit is None or (col_p and (hit[0] - col_p[-1]).length > 0.05):  # buco o salto: ultimo punto buono
                hit = (col_p[-1], col_n[-1])
            col_p.append(hit[0])
            col_n.append(hit[1])
        base.append(col_p)
        norm.append(col_n)
    for grid_vals in (base, norm):
        for _ in range(SMOOTH):
            nxt = [[None] * (rings + 1) for _ in range(seg)]
            for i in range(seg):
                for r in range(rings + 1):
                    acc = grid_vals[i][r] * 0.5 + (grid_vals[i - 1][r] + grid_vals[(i + 1) % seg][r]) * 0.25
                    if 0 < r < rings:
                        acc = acc * 0.8 + (grid_vals[i][r - 1] + grid_vals[i][r + 1]) * 0.1
                    nxt[i][r] = acc
            for i in range(seg):
                for r in range(rings + 1):
                    grid_vals[i][r] = nxt[i][r]

    # quanto sta fuori la tunica lungo la normale (dietro al collo TRELLIS l'ha fatta più spessa): il collo le va sopra
    lift = [[GAP] * (rings + 1) for _ in range(seg)]
    for i in range(seg):
        for r in range(rings + 1):
            n = norm[i][r].normalized()
            hit, _, _, dist = tun_tree.ray_cast(base[i][r] + n * 0.15, -n, 0.15)
            if hit is not None:
                lift[i][r] = max(GAP, 0.15 - dist + 0.006)
    for _ in range(4):  # levigato (e mai più basso) perché i bozzi della tunica non diventino bozzi del collo
        lift = [[max(lift[i][r], 0.5 * lift[i][r] + 0.25 * (lift[i - 1][r] + lift[(i + 1) % seg][r]))
                 for r in range(rings + 1)] for i in range(seg)]
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    grid = []
    for i in range(seg):
        col = []
        for r in range(rings + 1):
            t = r / rings
            # lo scollo stringe il collo davanti; dietro resta alto sopra il colletto della tunica
            back = max(0.0, math.sin(2 * math.pi * i / seg))
            tight = 0.35 + 0.65 * back
            gap = lift[i][r] * (tight + (1 - tight) * min(1.0, t / 0.3))
            q = base[i][r] + norm[i][r].normalized() * (gap + _interp(THICK, t))
            hit, sn, _, _ = skin.find_nearest(q)
            if hit is not None and q.z > Z(1.48) and (q - hit).dot(sn) < NECK_CLEAR:
                q = hit + sn * NECK_CLEAR
            col.append(bm.verts.new(q))
        grid.append(col)
    bm.verts.index_update()
    for i in range(seg):
        j = (i + 1) % seg
        for r in range(rings):
            f = bm.faces.new((grid[i][r], grid[i][r + 1], grid[j][r + 1], grid[j][r]))
            f.smooth = True
            for loop, (ii, rr) in zip(f.loops, ((i, r), (i, r + 1), (i + 1, r + 1), (i + 1, r))):
                loop[uv].uv = (ii / seg * REPEAT, 1.0 - V_SPAN * rr / rings)  # v=1 allo scollo: il pelo scende verso l'orlo
    bm.normal_update()
    # le facce della griglia hanno tutte lo stesso verso: si gira tutto insieme se guarda verso il corpo (girandole una
    # per una, dove il collo è ripido dietro alcune finivano al contrario e in Godot sparivano)
    facing = sum(f.normal.dot(sum((norm[v.index // (rings + 1)][v.index % (rings + 1)] for v in f.verts), Vector()))
                 for f in bm.faces)
    if facing < 0:
        for f in bm.faces:
            f.normal_flip()
    bm.normal_update()
    riser, card_root, card_normal = _add_riser(bm, uv, grid, seg, rings, skin, bool(tufts))
    if tufts:
        more_root, more_normal = _add_cards(bm, uv, grid, seg, rings, tun_tree)
        card_root.update(more_root)
        card_normal.update(more_normal)
    mesh = bpy.data.meshes.new("wear_collar_base")
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new("wear_collar_base", mesh)
    bpy.context.scene.collection.objects.link(obj)
    mat = bpy.data.materials.new("wear_collar_fur")
    mat.use_nodes = True
    bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (*COLOR, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.95
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    if albedo:
        tex = nodes.new("ShaderNodeTexImage")
        tex.image = _game_image(albedo, "wear_collar_base_color", False)
        links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    if normal:
        tex = nodes.new("ShaderNodeTexImage")
        tex.image = _game_image(normal, "wear_collar_base_normal", True)
        nm = nodes.new("ShaderNodeNormalMap")
        links.new(tex.outputs["Color"], nm.inputs["Color"])
        links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
    mesh.materials.append(mat)
    if tufts:
        cmat = bpy.data.materials.new("wear_collar_fur_tufts")
        cmat.use_nodes = True
        cmat.use_backface_culling = False  # le carte si vedono dai due lati
        cb = next(n for n in cmat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
        cb.inputs["Roughness"].default_value = 0.9
        tex = cmat.node_tree.nodes.new("ShaderNodeTexImage")
        tex.image = _game_image(tufts, "wear_collar_base_tufts", False, alpha=True)
        cut = cmat.node_tree.nodes.new("ShaderNodeMath")
        cut.operation = "ROUND"  # l'export glTF lo legge come alphaMode MASK (ritaglio a 0,5)
        cmat.node_tree.links.new(tex.outputs["Color"], cb.inputs["Base Color"])
        cmat.node_tree.links.new(tex.outputs["Alpha"], cut.inputs[0])
        cmat.node_tree.links.new(cut.outputs[0], cb.inputs["Alpha"])
        mesh.materials.append(cmat)
        # le carte prendono la normale del guscio sotto: ombreggiate come una superficie morbida, non come fogli
        normals = [Vector(c.vector) for c in mesh.corner_normals]
        for poly in mesh.polygons:
            for li in poly.loop_indices:
                vi = mesh.loops[li].vertex_index
                if vi in card_normal:
                    normals[li] = card_normal[vi]
        mesh.normals_split_custom_set(normals)

    # pesi dalla tunica: vertice più vicino
    kd = KDTree(len(tverts))
    for k, p in enumerate(tverts):
        kd.insert(p, k)
    kd.balance()
    tnames = {g.index: g.name for g in tunic.vertex_groups}
    weights = []
    shell_count = seg * (rings + 1)  # i vertici del guscio vengono prima di quelli delle carte
    for v in mesh.vertices[:shell_count]:
        src = tunic.data.vertices[kd.find(v.co)[1]]
        weights.append({tnames[g.group]: g.weight for g in src.groups if g.weight > 0.001})
    # levigati lungo l'anello (tre vicini per lato), sennò sul davanti il peso salta tra le clavicole
    per_ring = rings + 1
    smooth = []
    for idx in range(shell_count):
        i, r = divmod(idx, per_ring)
        acc = {}
        for di, f in ((-2, 0.1), (-1, 0.2), (0, 0.4), (1, 0.2), (2, 0.1)):
            for k, w in weights[((i + di) % seg) * per_ring + r].items():
                acc[k] = acc.get(k, 0.0) + w * f
        total = sum(acc.values()) or 1.0
        smooth.append({k: w / total for k, w in acc.items()})
    for vi, root, f in riser:  # bordo sul collo: verso la cima segue B-neck, così il collo che gira non lo buca
        assert vi == len(smooth)
        w = {k: x * (1 - RISE_NECK * f) for k, x in smooth[root].items()}
        w["B-neck"] = w.get("B-neck", 0.0) + RISE_NECK * f
        smooth.append(w)
    for vi in sorted(card_root):  # ogni vertice di una carta si muove come il guscio sotto
        assert vi == len(smooth)
        smooth.append(smooth[card_root[vi]])
    for idx, ws in enumerate(smooth):
        for k, w in ws.items():
            g = obj.vertex_groups.get(k) or obj.vertex_groups.new(name=k)
            g.add([idx], w, "REPLACE")
    arm = bpy.data.objects["Armature"]
    obj.parent = body.parent
    obj.matrix_world = body.matrix_world  # i vertici sono già in coordinate del mondo (corpo nell'origine)
    mod = obj.modifiers.new("Armature", "ARMATURE")
    mod.object = arm
    print("COLLAR %d triangoli, %d ossa" % (len(mesh.polygons) * 2, len(obj.vertex_groups)))
    return obj


def main():
    argv = sys.argv[sys.argv.index("--") + 1:]
    p = argparse.ArgumentParser()
    p.add_argument("tunic")
    p.add_argument("out")
    p.add_argument("--seg", type=int, default=40)
    p.add_argument("--rings", type=int, default=7)
    p.add_argument("--albedo", help="texture tileabile del pelo (colore)")
    p.add_argument("--normal", help="normal map della stessa texture (OpenGL, Y+)")
    p.add_argument("--tufts", help="atlante dei ciuffi (4 affiancati, RGBA, radice in alto) per le carte")
    a = p.parse_args(argv)

    arm = bpy.data.objects["Armature"]
    arm.data.pose_position = "REST"  # misure e pesi sulla posa a riposo (il blend del corpo ha una clip attiva)
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=a.tunic)
    new = [o for o in bpy.data.objects if o not in before]
    tunic = next(o for o in new if o.type == "MESH" and o.name.startswith("wear_tunic"))
    obj = build(tunic, a.seg, a.rings, a.albedo, a.normal, a.tufts)
    # la tunica importata resta nel .blend (per le viste di controllo) legata allo scheletro del corpo
    for o in new:
        if o is not tunic:
            bpy.data.objects.remove(o)
    tunic.name = "wear_tunic_base"
    tunic.parent = obj.parent
    for m in tunic.modifiers:
        if m.type == "ARMATURE":
            m.object = arm
    arm.data.pose_position = "POSE"

    bpy.ops.object.select_all(action="DESELECT")
    arm.select_set(True)
    obj.select_set(True)
    bpy.context.view_layer.objects.active = arm
    os.makedirs(os.path.dirname(a.out), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=a.out, export_format="GLB", use_selection=True, export_animations=False,
                              export_skins=True, export_yup=True)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.splitext(a.out)[0] + ".blend", copy=True)
    print("COLLAR → %s" % a.out)


if __name__ == "__main__":
    main()
