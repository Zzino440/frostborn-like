"""Giacimento (roccia): divide il modello finito in masso + rocce piccole e aggiunge i punti di incastro del minerale.

Uso (Blender headless, dopo finish_model.py --no-upright):
  blender.exe --background --factory-startup --python tools/blender/split_deposit.py -- <in.glb> <out.glb> [--angle 35] [--ores 8] [--whole] [--socket 0.16]

--whole = niente divisione: un solo pezzo "Boulder" con le rocce piccole attaccate (scelta attuale, 2026-12-09), solo i punti Ore.
Divisione: TRELLIS fonde le rocce piccole al masso dove si toccano. Gli spigoli concavi più chiusi di --angle gradi
fanno da taglio; le isole di facce che ne escono sono i pezzi. La più grande è "Boulder", quelle con almeno il 3% delle
facce sono "Rock_NN", le altre tornano al pezzo con cui confinano di più. I buchi del taglio si chiudono.
Ogni pezzo ha l'origine al centro della propria base (il gioco li sposta e ruota attorno a quel punto).
Punti "Ore_NN" (figli di Boulder): in fila lungo una crepa della metà alta, su facce rivolte in alto (normale Z ≥ 0,6),
quindi visibili dalla camera di gioco con qualunque rotazione (la vena che affiora). Attorno a ogni punto la roccia è
scavata (cavità di raggio --socket, profonda il 45%, pareti ripide e fondo piatto, bordo rialzato) e un solco unisce i punti: il grumo entra nella
pietra. Asse X del punto lungo la vena (i grumi allungati la seguono).
Il punto sta a metà cavità;
asse Z di Blender (= Y di Godot) lungo la normale della superficie. Il gioco ci mette i grumi del minerale.
Stampa "PIECES" e "ORES".
"""
import sys
from collections import Counter

import bmesh
import bpy
from mathutils import Matrix, Vector
from mathutils.kdtree import KDTree

args = sys.argv[sys.argv.index("--") + 1:]
src, out = args[:2]
angle = float(args[args.index("--angle") + 1]) if "--angle" in args else 35.0
n_ores = int(args[args.index("--ores") + 1]) if "--ores" in args else 8
if "--whole" in args:   # pezzo unico: nessun taglio
    angle = 181.0

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
obj = [o for o in bpy.context.scene.objects if o.type == "MESH"][0]

# Unisce i vertici doppi delle cuciture UV (altrimenti la mesh è già "a pezzi" lungo le UV)
bm = bmesh.new()
bm.from_mesh(obj.data)
bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0005)
bm.faces.ensure_lookup_table()

# Isole di facce separate dagli spigoli concavi chiusi
import math
lim = math.radians(angle)
cut = {e for e in bm.edges if e.is_manifold and e.calc_face_angle_signed(0.0) < -lim}
island = {}
islands = []
for f in bm.faces:
    if f in island:
        continue
    idx = len(islands)
    stack, members = [f], []
    island[f] = idx
    while stack:
        g = stack.pop()
        members.append(g)
        for e in g.edges:
            if e in cut:
                continue
            for h in e.link_faces:
                if h not in island:
                    island[h] = idx
                    stack.append(h)
    islands.append(members)

total = len(bm.faces)
big = [i for i, m in enumerate(islands) if len(m) >= 0.03 * total]
# Le isole piccole (spigoli, schegge) tornano al pezzo grande con cui condividono più bordo
changed = True
while changed:
    changed = False
    for i, m in enumerate(islands):
        if i in big or not m:
            continue
        c = Counter(island[h] for g in m for e in g.edges for h in e.link_faces if island[h] != i)
        if not c:
            continue
        j = c.most_common(1)[0][0]
        for g in m:
            island[g] = j
        islands[j].extend(m)
        islands[i] = []
        changed = True
big = sorted([i for i in big if islands[i]], key=lambda i: -len(islands[i]))
print("PIECES", [len(islands[i]) for i in big], f"(angle {angle})")

# Un oggetto per pezzo: separa per isola, chiude i buchi
piece_of = {f.index: (big.index(island[f]) if island[f] in big else 0) for f in bm.faces}
layer = bm.faces.layers.int.new("piece")   # rialloca le facce: da qui solo indici
bm.faces.ensure_lookup_table()
for f in bm.faces:
    f[layer] = piece_of[f.index]
bm.to_mesh(obj.data)
bm.free()

pieces = []
for k in range(len(big)):
    me = obj.data.copy()
    b = bmesh.new()
    b.from_mesh(me)
    lay = b.faces.layers.int["piece"]
    bmesh.ops.delete(b, geom=[f for f in b.faces if f[lay] != k], context="FACES")
    b.faces.layers.int.remove(lay)
    edges = [e for e in b.edges if e.is_boundary]
    if edges:
        bmesh.ops.holes_fill(b, edges=edges, sides=0)
        bmesh.ops.triangulate(b, faces=[f for f in b.faces if len(f.verts) > 3])
    b.normal_update()
    b.to_mesh(me)
    b.free()
    name = "Boulder" if k == 0 else f"Rock_{k:02d}"
    o = bpy.data.objects.new(name, me)
    me.name = name
    bpy.context.scene.collection.objects.link(o)
    # origine al centro della base del pezzo
    vs = [v.co for v in me.vertices]
    lo = Vector((min(v.x for v in vs), min(v.y for v in vs), min(v.z for v in vs)))
    hi = Vector((max(v.x for v in vs), max(v.y for v in vs), max(v.z for v in vs)))
    base = Vector(((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, lo.z))
    me.transform(Matrix.Translation(-base))
    o.location = base
    pieces.append(o)
bpy.data.objects.remove(obj, do_unlink=True)
bpy.context.view_layer.update()   # matrix_world dei pezzi aggiornata con la nuova origine

# Punti Ore: crepa sulle facce alte del masso, rivolte verso l'alto (vena ben visibile)
boulder = pieces[0]
me = boulder.data
height = max(v.co.z for v in me.vertices)
kd = KDTree(len(me.vertices))
for v in me.vertices:
    kd.insert(v.co, v.index)
kd.balance()
cand = []
for v in me.vertices:
    # solo facce rivolte in alto nella metà alta: si vedono dalla camera di gioco con qualunque rotazione
    if v.normal.z < 0.6 or v.co.z < 0.55 * height:
        continue
    near = kd.find_range(v.co, 0.10)
    if len(near) < 4:
        continue
    mean = sum((c for c, _, _ in near), Vector()) / len(near)
    depth = (mean - v.co).dot(v.normal)   # > 0: il vertice sta in un solco (crepa poco profonda: il grumo ci si appoggia)
    if depth > -0.005:
        cand.append((depth * 20 + v.normal.z, v.co.copy(), v.normal.copy()))
cand.sort(key=lambda c: -c[0])
chosen = [cand[0]]
direction = None
for _ in range(n_ores * 4):
    if len(chosen) >= n_ores:
        break
    last = chosen[-1][1]
    best = None
    for c in cand:
        d = c[1] - last
        if not 0.12 <= d.length <= 0.30 or any((c[1] - o[1]).length < 0.12 for o in chosen):
            continue
        if direction is not None and d.normalized().dot(direction) < 0.3:
            continue
        if best is None or c[0] > best[0]:
            best = c
    if best is None:
        if direction is not None and len(chosen) > 1:   # dall'altra estremità della vena
            chosen.reverse()
            direction = (chosen[-1][1] - chosen[-2][1]).normalized()
            continue
        break
    direction = (best[1] - last).normalized()
    chosen.append(best)
# Incastri: cavità attorno a ogni punto e solco della vena tra punti vicini, scavati nella roccia (il grumo ci entra
# e la pietra gli fa da bordo). Mesh infittita lì attorno, altrimenti la cavità resta a spigoli.
sock_r = float(args[args.index("--socket") + 1]) if "--socket" in args else 0.16
sock_d = sock_r * 0.45         # profondità della cavità
vein_w, vein_d = sock_r * 0.35, sock_r * 0.3
pts = [c[1] for c in chosen]
segs = list(zip(pts, pts[1:]))


def seg_dist(p, a, b):
    ab = b - a
    t = max(0.0, min(1.0, (p - a).dot(ab) / ab.length_squared))
    return (p - (a + ab * t)).length


def near_vein(p, r):
    return min(min((p - q).length for q in pts) - r, min((seg_dist(p, a, b) for a, b in segs), default=9) - r * 0.6)


b = bmesh.new()
b.from_mesh(me)
for _ in range(1):
    edges = [e for e in b.edges if near_vein((e.verts[0].co + e.verts[1].co) / 2, sock_r * 1.5) < 0]
    bmesh.ops.subdivide_edges(b, edges=edges, cuts=1, use_grid_fill=True)
bmesh.ops.triangulate(b, faces=[f for f in b.faces if len(f.verts) > 3])
b.normal_update()
moved = 0
lip = sock_d * 0.45            # bordo rialzato attorno a cavità e vena: la pietra "avvolge" il grumo


def smooth(w):
    return w * w * (3 - 2 * w)


def wall(t):   # pareti ripide e fondo piatto: il grumo sta "incastonato", non in una conca morbida
    return smooth(max(0.0, min(1.0, (1 - t) / 0.35)))


for v in b.verts:
    u = min((v.co - q).length for q in pts) / sock_r
    uv = min((seg_dist(v.co, a, c) for a, c in segs), default=9) / vein_w
    d = max(sock_d * wall(u), vein_d * wall(uv))
    if d == 0:   # fuori: bordo rialzato tra 1 e 1,4 raggi, che si chiude sopra il bordo del grumo
        ring = lambda t: math.sin(math.pi * (t - 1) / 0.4) if 1 < t < 1.4 else 0.0
        d = -max(lip * ring(u), lip * 0.7 * ring(uv))
    if d != 0:
        nrm = min(chosen, key=lambda c: (v.co - c[1]).length)[2]
        v.co -= nrm.normalized() * d
        moved += 1
b.to_mesh(me)
b.free()
me.update()
# il punto Ore scende a metà cavità: il grumo, centrato lì, resta semi-sepolto
chosen = [(s, co - n.normalized() * sock_d * 0.5, n) for s, co, n in chosen]
print(f"SOCKETS raggio {sock_r:.2f} m, profondità {sock_d:.3f} m, vena {vein_w:.3f}x{vein_d:.3f} m, vertici spostati {moved}")

for i, (_, co, n) in enumerate(chosen, 1):
    e = bpy.data.objects.new(f"Ore_{i:02d}", None)
    e.empty_display_size = 0.05
    z = n.normalized()
    # X lungo la vena (verso il punto vicino), nel piano della superficie: i grumi allungati la seguono
    nb = chosen[i] if i < len(chosen) else chosen[i - 2]
    t = (nb[1] - co) if i < len(chosen) else (co - nb[1])
    x = (t - z * t.dot(z)).normalized()
    e.matrix_world = Matrix.Translation(boulder.matrix_world @ co) @ Matrix((x, z.cross(x), z)).transposed().to_4x4()
    bpy.context.scene.collection.objects.link(e)
    e.parent = boulder
    e.matrix_parent_inverse = boulder.matrix_world.inverted()
print("ORES", len(chosen), [tuple(round(c, 2) for c in (boulder.matrix_world @ co)) for _, co, _ in chosen])

bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", use_selection=False,
                          export_yup=True, export_apply=True, export_extras=True)
tris = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in pieces)
print("STATS pieces=" + ",".join(f"{o.name}:{len(o.data.polygons)}" for o in pieces) + f" tris={tris}")
