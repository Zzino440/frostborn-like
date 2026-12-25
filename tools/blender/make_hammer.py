"""Martello di Ketill il Fabbro, arma epica a due mani: modello da gioco fatto da script, senza crediti. Forma, UV, colore PBR e brace.

Uso (Blender headless), poi slim_model.py --tex 512 per la versione da gioco:
  blender --background --factory-startup --python tools/blender/make_hammer.py -- <out.glb> [--sides 12] [--px 1024]

--sides = lati del manico (12 in gioco, 24 per l'icona); --px = lato della texture.
Assi di Blender: pomo in basso e testa in alto (Z), le due facce che battono a +X e -X. Metri. Concept: weapon_hammer_smith_concept_v01.
Si modella la metà davanti (+Y) e si specchia: davanti e dietro usano la stessa texture. La brace della crepa è una texture
di emissione a parte: nel colore la crepa resta scura, così si accende e si spegne in gioco. Grana di ferro, bronzo e cuoio da
tre campioni in art/concept/items/weapons/hammer/materials/. Punti Grip e Grip2. Stampa "STATS".
"""
import math
import random
import sys
from pathlib import Path

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).parent))
from atlas_paint import noise, pixels_of, smoothstep, store, texels

args = sys.argv[sys.argv.index("--") + 1:]
out = args[0]
sides = int(args[args.index("--sides") + 1]) if "--sides" in args else 12
px = int(args[args.index("--px") + 1]) if "--px" in args else 1024

GRIP_Z, GRIP2_Z, HANDLE = 0.300, 0.190, 0.050
random.seed(11)
HEAD, HEAD_FROM = 1.20, 1.190                                # la testa si disegna a misura 1 e si ingrandisce da qui alla fine: peso
MID = 1.300                                                 # quota del centro della testa
IRON, SPIKE, BRONZE, LEATHER, SHAFT, CLAW, NAIL, NECK = range(8)
# manico, dal basso: quota, raggio, materiale del tratto che comincia qui (due quote uguali = gradino)
POLE = ((0.000, 0.001, SPIKE), (0.045, 0.019, SPIKE), (0.080, 0.030, SPIKE), (0.080, 0.044, SPIKE), (0.087, 0.052, SPIKE), (0.101, 0.052, SPIKE), (0.110, 0.036, SPIKE), (0.110, 0.0295, LEATHER), (0.148, 0.0290, SPIKE), (0.150, 0.0320, SPIKE), (0.163, 0.0320, SPIKE), (0.165, 0.0275, LEATHER),
        (0.400, 0.0250, BRONZE), (0.400, 0.0330, BRONZE), (0.406, 0.0370, BRONZE), (0.430, 0.0370, BRONZE), (0.436, 0.0330, BRONZE), (0.436, 0.0235, SHAFT),
        (0.520, 0.0235, SHAFT), (0.520, 0.0310, SHAFT), (0.572, 0.0310, BRONZE), (0.572, 0.0355, BRONZE), (0.592, 0.0355, BRONZE), (0.592, 0.0230, SHAFT),
        (0.985, 0.0240, BRONZE), (0.985, 0.0375, BRONZE), (0.992, 0.0425, BRONZE), (1.016, 0.0425, BRONZE), (1.023, 0.0375, BRONZE), (1.023, 0.0310, LEATHER),
        (1.082, 0.0330, BRONZE), (1.082, 0.0455, BRONZE), (1.090, 0.0505, BRONZE), (1.112, 0.0505, BRONZE), (1.120, 0.0455, BRONZE), (1.120, 0.0300, BRONZE))
# testa: x, mezza profondità, mezza altezza, smusso (sezione a otto lati)
CORE = ((-0.080, 0.098, 0.104, 0.048), (0.080, 0.098, 0.104, 0.048))
BLOCK = ((0.100, 0.105, 0.113, 0.053), (0.122, 0.115, 0.123, 0.058), (0.226, 0.120, 0.128, 0.060), (0.250, 0.092, 0.100, 0.046))
BITES = ((0.234, 1, 0.105, (0.75, 0.35, 0.62), 0.0), (0.224, -1, 0.120, (0.55, 0.60, -0.55), 0.004))                # spigoli sbeccati
BAND_X, BAND_W, BAND_OUT = 0.092, 0.040, 0.018              # fasce della gabbia
STUDS = {-1: ((0.078, 0.0105), (0.139, 0.0115), (0.208, 0.0105)), 1: ((0.078, 0.0105), (0.164, 0.0115), (0.217, 0.0100))}    # chiodi: quota lungo la fascia e raggio
CROWN = ((-0.120, 0.100, -26, 0.025), (-0.040, 0.180, -8, 0.034), (0.044, 0.150, 9, 0.031), (0.122, 0.108, 28, 0.025))   # x, lunghezza, inclinazione, raggio
# crepa sul davanti: rami spezzati che partono dal punto più caldo e dividono il ferro in quattro lastre, in senso orario. Punti in
# (x, q): q = metri lungo il contorno della testa partendo dal mezzo di sopra (0,06-0,11 sotto la traversa, 0,11-0,25 davanti, poi il collo)
HOT = (0.035, 0.162)
CRACKS = (((0.032, 0.150), (0.013, 0.131), (-0.007, 0.113), (-0.027, 0.099), (-0.038, 0.087), (-0.044, 0.075), (-0.056, 0.058)),
          ((0.036, 0.143), (0.038, 0.125), (0.047, 0.110), (0.055, 0.096), (0.059, 0.087), (0.066, 0.068)),
          ((0.042, 0.172), (0.051, 0.185), (0.058, 0.204), (0.064, 0.236), (0.071, 0.268), (0.078, 0.318)),
          ((0.033, 0.176), (0.024, 0.193), (0.013, 0.214), (0.005, 0.243), (-0.006, 0.284), (-0.032, 0.340)))
# le quattro lastre, ricalcate dal concept: sopra, scheggia di destra, sotto, la grande di sinistra
PLATES = (((-0.058, 0.022), (-0.051, 0.063), (-0.041, 0.073), (-0.038, 0.084), (-0.029, 0.092), (-0.015, 0.101), (0.003, 0.110), (0.017, 0.121),
           (0.022, 0.109), (0.035, 0.099), (0.045, 0.091), (0.046, 0.083), (0.054, 0.071), (0.056, 0.060), (0.076, 0.050), (0.076, 0.022)),
          ((0.076, 0.062), (0.067, 0.071), (0.066, 0.084), (0.061, 0.098), (0.050, 0.112), (0.043, 0.140), (0.046, 0.154), (0.048, 0.171), (0.057, 0.186),
           (0.062, 0.204), (0.069, 0.236), (0.076, 0.252)),
          ((0.036, 0.193), (0.048, 0.202), (0.054, 0.216), (0.059, 0.240), (0.069, 0.272), (0.076, 0.300), (0.076, 0.362), (-0.034, 0.362), (-0.024, 0.330),
           (-0.004, 0.299), (0.012, 0.265), (0.014, 0.236), (0.024, 0.212)),
          ((-0.076, 0.022), (-0.070, 0.022), (-0.066, 0.068), (-0.047, 0.083), (-0.042, 0.095), (-0.024, 0.109), (-0.025, 0.121), (-0.013, 0.149), (-0.003, 0.171),
           (-0.007, 0.194), (-0.015, 0.224), (-0.010, 0.241), (-0.024, 0.290), (-0.042, 0.329), (-0.050, 0.362), (-0.076, 0.362)))
CHIPS = (((0.236, 0.118), (0.196, 0.076), (0.202, 0.040), (0.180, 0.004)), ((-0.232, -0.110), (-0.200, -0.070), (-0.206, -0.030)),
         ((-0.150, 0.124), (-0.166, 0.080), (-0.156, 0.050)), ((0.150, -0.120), (0.168, -0.082), (0.160, -0.060)),
         ((-0.006, 0.040), (-0.026, 0.028), (-0.030, 0.006)), ((-0.074, -0.004), (-0.054, -0.020), (-0.038, -0.022)))    # crepe fredde: blocchi e lastra grande

bpy.ops.wm.read_factory_settings(use_empty=True)
bm = bmesh.new()
tag = bm.faces.layers.int.new("part")
big = bm.verts.layers.int.new("head")
soft = bm.faces.layers.int.new("round")
in_head = 0


def solid(rings: list, part, caps: bool = True) -> list:
    """Pelle fra anelli di punti con lo stesso numero di lati; `part` = materiale, uno o uno per tratto; `caps` = chiude le due estremità."""
    rows = [[bm.verts.new(p) for p in ring] for ring in rings]
    new = []
    for i, (a, b) in enumerate(zip(rows, rows[1:])):
        for k in range(len(a)):
            f = bm.faces.new((a[k], a[(k + 1) % len(a)], b[(k + 1) % len(a)], b[k]))
            f[tag] = part[i] if isinstance(part, (list, tuple)) else part
            new.append(f)
    for ring in (rows[0], rows[-1]) if caps else ():
        f = bm.faces.new(ring)
        f[tag] = new[0][tag]
        new.append(f)
    for row in rows:
        for v in row:
            v[big] = in_head
    bmesh.ops.recalc_face_normals(bm, faces=new)
    middle = [sum((v.co for v in row), Vector()) / len(row) for row in rows]
    for f in new:
        f.normal_update()
    if sum((f.calc_center_median() - (middle[i // len(rows[0])] + middle[i // len(rows[0]) + 1]) / 2).dot(f.normal) * f.calc_area() for i, f in enumerate(new[:len(rows[0]) * (len(rows) - 1)])) < 0:
        for f in new:                                       # un tubo aperto può uscire rovesciato
            f.normal_flip()
    return new


def eight(x: float, deep: float, high: float, cut: float) -> list:
    corners = ((deep, high - cut), (deep - cut, high), (cut - deep, high), (-deep, high - cut), (-deep, cut - high), (cut - deep, -high), (deep - cut, -high), (deep, cut - high))
    return [Vector((x, y, MID + z)) for y, z in corners]


def tube(points: list, radii: list, count: int, part: int) -> None:
    rings = []
    for i, p in enumerate(points):
        way = (points[min(i + 1, len(points) - 1)] - points[max(i - 1, 0)]).normalized()
        side = Vector((0, 1, 0))
        up = way.cross(side).normalized()
        rings.append([p + radii[i] * (math.cos(math.tau * (k + 0.5) / count) * side + math.sin(math.tau * (k + 0.5) / count) * up) for k in range(count)])
    for f in solid(rings, part, caps=False):
        f[soft] = 1


for f in solid([[Vector((r * math.cos(math.tau * k / sides), r * math.sin(math.tau * k / sides), z)) for k in range(sides)] for z, r, _ in POLE],
               [m for _, _, m in POLE[:-1]], caps=False):
    f[soft] = 2
in_head = 1
solid([eight(*s) for s in CORE], IRON, caps=False)


def bite(faces: list, at: tuple, way: tuple) -> None:
    """Stacca una scheggia da uno spigolo: taglio piano, chiuso con ferro vivo."""
    faces = [f for f in faces if f.is_valid]
    geom = list({v for f in faces for v in f.verts}) + list({e for f in faces for e in f.edges}) + faces
    cut = bmesh.ops.bisect_plane(bm, geom=geom, plane_co=at, plane_no=Vector(way).normalized(), clear_outer=True, dist=1e-6)
    ring = [e for e in cut["geom_cut"] if isinstance(e, bmesh.types.BMEdge)]
    for f in bmesh.ops.edgeloop_fill(bm, edges=ring)["faces"]:
        f[tag] = IRON
        faces.append(f)
    bmesh.ops.recalc_face_normals(bm, faces=[f for f in faces if f.is_valid])
    for f in faces:
        if f.is_valid:
            for v in f.verts:
                v[big] = 1


# contorno del ferro fra le fasce (metà davanti) steso in lungo: quota q -> punto. L'ultimo tratto è l'imbuto che scende sul collo e si stringe
OUTLINE = [(0.0, 0.104), (0.050, 0.104), (0.098, 0.056), (0.098, -0.056), (0.034, -0.172)]
NARROW = 0.55
STOPS = [0.0]
for (ya, za), (yb, zb) in zip(OUTLINE, OUTLINE[1:]):
    STOPS.append(STOPS[-1] + math.hypot(yb - ya, zb - za))
WAYS = [Vector((za - zb, yb - ya)) / (q1 - q0) for (ya, za), (yb, zb), q0, q1 in zip(OUTLINE, OUTLINE[1:], STOPS, STOPS[1:])]     # normali (y, z)


def on_core(x: float, q: float, lift: float) -> Vector:
    i = max(k for k in range(4) if STOPS[k] <= q + 1e-7 or k == 0)
    (ya, za), (yb, zb) = OUTLINE[i], OUTLINE[i + 1]
    u = (q - STOPS[i]) / (STOPS[i + 1] - STOPS[i])
    normal = WAYS[i]
    for k in (i, i + 1):                                    # sugli spigoli la normale è quella di mezzo
        if abs(q - STOPS[k]) < 1e-6 and 0 < k < 4:
            normal = (WAYS[k - 1] + WAYS[k]) / 2
            normal = normal / normal.length_squared
    neck = max(0.0, (q - STOPS[3]) / (STOPS[4] - STOPS[3]))
    lift *= 1 - 0.80 * neck
    return Vector((x * (1 - NARROW * neck), ya + (yb - ya) * u + normal.x * lift, MID + za + (zb - za) * u + normal.y * lift))


for poly in PLATES:
    flat = bmesh.new()                                      # la lastra stesa in piano: si taglia dove la testa piega, poi si avvolge
    flat.faces.new([flat.verts.new((*p, 0)) for p in poly])
    for q in STOPS[1:-1]:
        bmesh.ops.bisect_plane(flat, geom=flat.verts[:] + flat.edges[:] + flat.faces[:], plane_co=(0, q, 0), plane_no=(0, 1, 0), dist=1e-6)
    lift, lean, rise = random.uniform(0.0120, 0.0150), random.uniform(-0.03, 0.03), random.uniform(-0.02, 0.02)
    cx, cq = (sum(v.co[k] for v in flat.verts) / len(flat.verts) for k in (0, 1))
    tops = {v: bm.verts.new(on_core(v.co.x, v.co.y, lift + lean * (v.co.x - cx) + rise * (v.co.y - cq))) for v in flat.verts}
    feet = {}

    def add(corners: list, outward: Vector) -> None:
        f = bm.faces.new(corners)
        f[tag] = IRON
        f.normal_update()
        if f.normal.dot(outward) < 0:
            f.normal_flip()

    for f in flat.faces:
        f.normal_update()
        if f.normal.z < 0:
            f.normal_flip()
        c = f.calc_center_median()
        add([tops[v] for v in f.verts], on_core(c.x, c.y, 0.02) - on_core(c.x, c.y, 0.0))
        for loop in f.loops:
            a, b = loop.vert, loop.link_loop_next.vert
            under = min(abs(a.co.x), abs(b.co.x)) > 0.0755 and max(a.co.y, b.co.y) < STOPS[3] + 1e-5 or max(a.co.y, b.co.y) < 0.0225 or min(a.co.y, b.co.y) > 0.3615
            if not loop.edge.is_boundary or under:          # i fianchi sotto le fasce, la corona e l'anello non si vedono
                continue
            for v in (a, b):
                if v not in feet:
                    feet[v] = bm.verts.new(on_core(v.co.x, v.co.y, -0.002))
            way, m = (b.co - a.co).normalized(), (a.co + b.co) / 2
            add([tops[a], tops[b], feet[b], feet[a]], on_core(m.x + way.y * 0.001, m.y - way.x * 0.001, 0.005) - on_core(m.x, m.y, 0.005))
    for v in list(tops.values()) + list(feet.values()):
        v[big] = 1
    flat.free()
for i, f in enumerate(solid([[Vector((x * w, y, MID + z)) for x, y in ((0.076, d), (-0.076, d), (-0.076, -d), (0.076, -d))] for w, d, z in ((1.0, 0.098, -0.056), (1 - NARROW, 0.034, -0.172))],
                            NECK, caps=False)):             # imbuto: davanti e dietro sono il fondo della crepa, i fianchi ferro
    if abs(f.normal.y) > 0.5:
        f[tag] = IRON


def stud(spot: Vector, out_way: Vector, size: float) -> None:
    side = out_way.cross(Vector((1, 0, 0))).normalized()
    other = out_way.cross(side)
    fine = sides > 12
    around = 16 if fine else 7
    ring = lambda w, h: [spot + out_way * h + w * size * (math.cos(math.tau * k / around) * side + math.sin(math.tau * k / around) * other) for k in range(around)]
    dome = solid([ring(1.0, -0.002), *([ring(0.90, size * 0.45), ring(0.52, size * 0.78)] if fine else [ring(0.76, size * 0.62)]), ring(0.02, size * 0.90)], NAIL, caps=False)
    for f in dome:
        f[soft] = 1


for way in (-1, 1):
    block = solid([eight(way * x, *rest) for x, *rest in BLOCK], IRON)
    for bx, by, bz, cut, off in BITES if way > 0 else BITES[::-1]:
        flip = 1 if way > 0 else -1                         # i due lati non sono sbeccati uguali
        depth = {0.105: 0.086, 0.120: 0.096}[bz] - off
        bite(block, (way * bx, by * depth, MID + flip * math.copysign(bz - 0.012, cut[2])), (way * cut[0], by * cut[1], flip * cut[2]))
        block = [f for f in bm.faces if f[tag] == IRON and min(way * v.co.x for v in f.verts) > 0.0995 and max(way * v.co.x for v in f.verts) > 0.12]
    mid, half = way * BAND_X, BAND_W / 2
    wide = (CORE[0][1] + BAND_OUT, CORE[0][2] + BAND_OUT, CORE[0][3] + 0.586 * BAND_OUT)
    low = (wide[0] - 0.005, wide[1] - 0.005, wide[2])
    body = CORE[0][1:]
    solid([eight(mid - half, *body), eight(mid - half, *low), eight(mid - half + 0.005, *wide), eight(mid + half - 0.005, *wide), eight(mid + half, *low), eight(mid + half, *body)], BRONZE, caps=False)
    for q, w in STUDS[way]:                                 # chiodi veri
        at_q = on_core(mid, q, BAND_OUT)
        stud(at_q, (at_q - on_core(mid, q, 0.0)).normalized(), w)
    for y0 in (-1, 1):                                      # in alto la fascia prosegue oltre lo spigolo, sullo stesso piano, e finisce a punta
        foot = [Vector((mid + dx, y0 * y, MID + z)) for dx, y, z in ((0.002 - half, 0.018, 0.116), (half - 0.002, 0.018, 0.116), (half - 0.002, 0.0675, 0.1140), (0.002 - half, 0.0675, 0.1140))]
        solid([foot, [Vector((mid + dx * 0.22, y0 * y, MID + 0.158)) for dx, y in ((-half, 0.0190), (half, 0.0190), (half, 0.0235), (-half, 0.0235))]], BRONZE)
    # artiglio: esce dallo spigolo basso della fascia, passa davanti al blocco e torna in giù (lo specchio ne fa un altro dietro)
    arc, girth = [Vector((way * 0.084, 0.060, MID - 0.050))], [0.0245]
    joints = 9 if sides <= 12 else 25
    for k in range(joints):
        u = k / (joints - 1)
        t = 0.05 + 2.60 * u
        arc.append(Vector((way * (0.100 + 0.064 * math.sin(t)), 0.100 + 0.024 * math.sin(t), MID - 0.140 + 0.062 * math.cos(t) - 0.006 * t)))
        girth.append(0.0245 * (1 - u ** 1.5) ** 0.9 + 0.0008)
    tube(arc, girth, 6 if sides <= 12 else 16, CLAW)
for y0 in (-1, 1):                                          # traversa fra le due fasce, sullo spigolo alto
    a, b = Vector((0, y0 * 0.0790, MID + 0.0900)), Vector((0, y0 * 0.0565, MID + 0.1125))
    n = Vector((0, y0, 1)).normalized() * 0.0065
    ring = lambda x: [Vector((x, 0, 0)) + p for p in (a - n, a + n, b + n, b - n)]
    solid([ring(-0.080), ring(0.080)], BRONZE)
# corona: una costola bassa e quattro punte a ventaglio
solid([[Vector((x, y, MID + z)) for y, z in ((0.036, 0.080), (0.024, top), (-0.024, top), (-0.036, 0.080))]
       for x, top in ((-0.165, 0.118), (-0.085, 0.148), (0.085, 0.148), (0.165, 0.118))], IRON)
for x, long, lean, r in CROWN:
    turn = Matrix.Rotation(math.radians(lean), 3, "Y")
    foot = Vector((x, 0, MID + 0.124))
    solid([[foot + turn @ Vector((c * r * w, s * r * 0.85 * w, h)) for c, s in ((1, 0), (0, 1), (-1, 0), (0, -1))] for h, w in ((0, 1.0), (long * 0.45, 0.66), (long, 0.02))], SPIKE)

# metà davanti, stesa sulla texture, poi specchiata
bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, 0), plane_no=(0, 1, 0), clear_inner=True, dist=1e-6)
bmesh.ops.dissolve_degenerate(bm, edges=bm.edges, dist=1e-5)
hidden = [f for f in bm.faces if all(abs(abs(v.co.x) - 0.110) < 1e-4 or abs(abs(v.co.x) - 0.100) < 1e-4 for v in f.verts) and abs(f.normal.x) > 0.9]
bmesh.ops.delete(bm, geom=hidden, context="FACES")          # facce chiuse fra nucleo, blocchi e fasce: non si vedono mai
mesh = bpy.data.meshes.new("weapon_hammer_smith")
bm.to_mesh(mesh)
bm.free()
obj = bpy.data.objects.new(Path(out).stem, mesh)
bpy.context.scene.collection.objects.link(obj)
bpy.context.view_layer.objects.active = obj
obj.select_set(True)
bpy.ops.object.mode_set(mode="EDIT")
bpy.ops.mesh.select_all(action="SELECT")
bpy.ops.uv.smart_project(angle_limit=math.radians(50), island_margin=0.006, area_weight=0.0, correct_aspect=False, scale_to_bounds=False)
bpy.ops.object.mode_set(mode="OBJECT")
# più punti di texture dove si guarda (crepa e lastre), meno sul manico, poi si impacchetta di nuovo
group = list(range(len(mesh.vertices)))


def root(v: int) -> int:
    while group[v] != v:
        group[v] = group[group[v]]
        v = group[v]
    return v


for e in mesh.edges:
    group[root(e.vertices[0])] = root(e.vertices[1])
reach = {}
for v in mesh.vertices:
    reach[root(v.index)] = max(reach.get(root(v.index), 0.0), abs(v.co.x))
kinds, rounds = mesh.attributes["part"].data, mesh.attributes["round"].data
for f in mesh.polygons:
    dense = 0.80 if rounds[f.index].value == 2 else 1.45 if kinds[f.index].value in (IRON, NECK) and reach[root(f.vertices[0])] < 0.081 else 1.50 if kinds[f.index].value == BRONZE else 1.0
    for loop in f.loop_indices:
        mesh.uv_layers.active.data[loop].uv *= dense
bpy.ops.object.mode_set(mode="EDIT")
bpy.ops.uv.select_all(action="SELECT")
bpy.ops.uv.pack_islands(rotate=True, scale=True, margin_method="FRACTION", margin=0.004, shape_method="CONCAVE")
bpy.ops.object.mode_set(mode="OBJECT")

parts = np.array([a.value for a in mesh.attributes["part"].data] + [-1])
owner, at = texels(mesh, px, margin=max(4, px // 128))
facing = np.array([p.normal[:] for p in mesh.polygons] + [(0, 0, 1)], np.float32)[owner]
part = np.where(owner >= 0, parts[owner], -1)
uv = np.empty(len(mesh.loops) * 2, np.float32)
mesh.uv_layers.active.data.foreach_get("uv", uv)
uv = uv.reshape(-1, 2)
flat = np.array([abs(sum(uv[a][0] * uv[b][1] - uv[b][0] * uv[a][1] for a, b in zip(p.loop_indices, list(p.loop_indices)[1:] + [p.loop_indices[0]]))) / 2 for p in mesh.polygons])
meter = px * np.sqrt(np.append(flat / np.maximum([p.area for p in mesh.polygons], 1e-10), 1.0))[owner]      # punti della texture per metro, faccia per faccia

color, height = np.zeros((px, px, 3), np.float32), np.zeros((px, px), np.float32)
rough, metal, ember = np.full((px, px), 0.6, np.float32), np.zeros((px, px), np.float32), np.zeros((px, px, 3), np.float32)
SOFT = 0.0009
SAMPLES = Path(__file__).parents[2] / "art/concept/items/weapons/hammer/materials"
SWATCH = {n: pixels_of(bpy.data.images.load(str(SAMPLES / f"{n}.jpg")))[..., :3] for n in ("iron", "bronze", "leather")}


def contact() -> np.ndarray:
    """Quanto cielo vede ogni punto (1 = aperto): scurisce gli incastri fra fasce, lastre, corna e punte."""
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 48
    scene.world = bpy.data.worlds.new("contact")
    scene.world.light_settings.distance = 0.09
    scene.render.bake.margin = max(4, px // 128)
    image = bpy.data.images.new("contact", px, px, alpha=False, float_buffer=True)
    image.colorspace_settings.name = "Non-Color"
    target = bpy.data.materials.new("contact")
    target.use_nodes = True
    node = target.node_tree.nodes.new("ShaderNodeTexImage")
    node.image = image
    target.node_tree.nodes.active = node
    mesh.materials.append(target)
    twin = bpy.data.objects.new("twin", mesh.copy())
    twin.scale.y = -1
    scene.collection.objects.link(twin)
    twin.select_set(False)
    bpy.ops.object.bake(type="AO")
    bpy.data.objects.remove(twin)
    mesh.materials.clear()
    return pixels_of(image)[..., 0]


def swatch(name: str, p: np.ndarray, n: np.ndarray, size: float, power: float) -> tuple:
    """Grana vera del materiale (rapporto col suo colore medio), stesa dal lato verso cui guarda la faccia; `size` = metri di un campione."""
    data = SWATCH[name]
    side = np.argmax(np.abs(n), axis=1)
    a, b = np.where(side == 0, p[:, 1] + 0.07, p[:, 0] + 0.20), np.where(side == 2, p[:, 1] + 0.07, p[:, 2] - 0.515)
    last = data.shape[0] - 1
    u, v = ((1 - np.abs((t / size) % 2 - 1)) * last for t in (a, b))                            # a specchio: niente giunture
    i, j = np.clip(u.astype(int), 0, last - 1), np.clip(v.astype(int), 0, last - 1)
    fu, fv = (u - i)[:, None], (v - j)[:, None]
    got = (data[j, i] * (1 - fu) + data[j, i + 1] * fu) * (1 - fv) + (data[j + 1, i] * (1 - fu) + data[j + 1, i + 1] * fu) * fv
    ratio = np.clip(got / data.mean((0, 1)), 0.35, 1.55) ** power
    return ratio, ratio.mean(1)


def mix(a, b, k: np.ndarray) -> np.ndarray:
    return np.asarray(a, np.float32) * (1 - k[..., None]) + np.asarray(b, np.float32) * k[..., None]


def path(points: tuple, x: np.ndarray, z: np.ndarray) -> tuple:
    """(distanza dalla spezzata, 0-1 lungo di essa)."""
    near, along = np.full(len(x), 1e9, np.float32), np.zeros(len(x), np.float32)
    for i, ((x0, z0), (x1, z1)) in enumerate(zip(points, points[1:])):
        dx, dz = x1 - x0, z1 - z0
        u = np.clip(((x - x0) * dx + (z - z0) * dz) / (dx * dx + dz * dz), 0, 1)
        d = np.hypot(x - x0 - u * dx, z - z0 - u * dz)
        along = np.where(d < near, (i + u) / (len(points) - 1), along)
        near = np.minimum(near, d)
    return near, along


def edges() -> np.ndarray:
    """Distanza di ogni punto dagli spigoli vivi del modello: lì il metallo si consuma e schiarisce."""
    near = np.full((px, px), 1.0, np.float32)
    ed = bmesh.new()
    ed.from_mesh(mesh)
    ed.faces.ensure_lookup_table()
    curved = ed.faces.layers.int["round"]
    for e in ed.edges:
        kind = {f[curved] for f in e.link_faces}            # 1 = artigli e chiodi, tutti tondi; 2 = manico, tondo ma con gli scalini vivi
        if len(e.link_faces) != 2 or kind == {1} or e.calc_face_angle() < math.radians(45 if kind == {2} else 26):
            continue
        a, b = (np.array(v.co[:], np.float32) for v in e.verts)
        for f in e.link_faces:
            m = owner == f.index
            p, d = at[m], b - a
            u = np.clip((p - a) @ d / max(d @ d, 1e-12), 0, 1)
            near[m] = np.minimum(near[m], np.linalg.norm(p - a - u[:, None] * d, axis=1))
    ed.free()
    return near


def unfold(p: np.ndarray, n: np.ndarray) -> tuple:
    """Punti stesi sul contorno del ferro: quota q, x senza la strettoia dell'imbuto, quanto sporgono, quanto la faccia segue il contorno (1) o gli sta di fianco (0)."""
    y, zz = p[:, 1], p[:, 2] - MID
    q, lifted, flush, best = np.zeros(len(p)), np.zeros(len(p)), np.zeros(len(p)), np.full(len(p), 1e9)
    for (ya, za), (yb, zb), q0, q1, w in zip(OUTLINE, OUTLINE[1:], STOPS, STOPS[1:], WAYS):
        u = np.clip(((y - ya) * (yb - ya) + (zz - za) * (zb - za)) / (q1 - q0) ** 2, 0, 1)
        d = np.hypot(y - ya - u * (yb - ya), zz - za - u * (zb - za))
        closer = d < best
        lifted, flush = np.where(closer, (y - ya) * w.x + (zz - za) * w.y, lifted), np.where(closer, np.abs(n[:, 1] * w.x + n[:, 2] * w.y), flush)
        q, best = np.where(closer, q0 + u * (q1 - q0), q), np.minimum(best, d)
    return q, p[:, 0] / (1 - NARROW * np.clip((q - STOPS[3]) / (STOPS[4] - STOPS[3]), 0, 1)), lifted, flush


rim, sky = edges(), contact()
print(f"CONTATTO min {sky[owner >= 0].min():.2f} media {sky[owner >= 0].mean():.2f}")
for one in range(8):
    m = part == one
    if not m.any():
        continue
    p, n, near = at[m], facing[m], rim[m]
    x, y, z = p.T
    zz = z - MID
    slant = np.stack([0.80 * x + 0.60 * z, y, 0.80 * z - 0.60 * x], axis=1)
    dents, worn = noise(slant, 42, 5, 3), noise(p, 60, 4, 3)
    shade = np.ones(len(p), np.float32)
    q, flat_x, lifted, flush = unfold(p, n)
    warm = np.zeros(len(p), np.float32)                                                         # luce della brace che arriva su quello che le sta attorno
    for branch in CRACKS:
        d, u = path((HOT,) + branch, flat_x, q)
        warm = np.maximum(warm, (1 - 0.50 * u) * np.exp(-(np.hypot(d, np.maximum(lifted - 0.016, 0)) / 0.028) ** 1.5))
    warm = warm * (z > 1.10)
    if one in (IRON, SPIKE, SHAFT, CLAW, NAIL, NECK):
        dark, light, gain, size, gloss = {IRON: ((0.140, 0.137, 0.135), (0.262, 0.257, 0.253), 1.15, 0.30, 0.46), NECK: ((0.060, 0.058, 0.057), (0.105, 0.102, 0.100), 1.15, 0.30, 0.85),
                                          SPIKE: ((0.250, 0.245, 0.238), (0.420, 0.412, 0.402), 1.15, 0.17, 0.42), SHAFT: ((0.084, 0.082, 0.082), (0.150, 0.147, 0.146), 1.1, 0.15, 0.27),
                                          CLAW: ((0.200, 0.197, 0.193), (0.325, 0.320, 0.314), 0.7, 0.22, 0.28), NAIL: ((0.400, 0.395, 0.385), (0.560, 0.553, 0.540), 0.6, 0.12, 0.34)}[one]
        ratio, fleck = swatch("iron", p, n, size, gain)
        plain = 1 - 0.6 * ((np.abs(n[:, 0]) > 0.9) & (np.abs(x) > 0.24))                        # facce che battono: meno grana, o si legge lo specchio
        ratio, fleck = 1 + (ratio - 1) * plain[:, None], 1 + (fleck - 1) * plain
        c = mix(dark, light, 0.5 + (smoothstep(0.25, 0.75, noise(slant, 11, 1, 4)) - 0.5) * (1.6 * plain - 0.6)) * ratio
        streak = noise(np.stack([0.7 * x + 0.7 * z, y, 0.7 * z - 0.7 * x], axis=1) * np.array((9, 60, 210), np.float32), 1.0, 14, 2)
        c = c * (0.90 + 0.20 * streak)[:, None]                                                 # spazzolatura
        if one in (IRON, NECK):
            c = c * (0.70 + 0.30 * smoothstep(-0.95, 0.35, n[:, 2]))[:, None]                   # le facce verso il pomo restano in ombra
        c = mix(c, (0.215, 0.135, 0.095), 0.42 * smoothstep(0.66, 0.84, noise(p, 34, 8, 4)))    # ruggine, poca
        h = 0.0016 * dents + 0.0011 * np.clip(fleck - 1, -0.8, 0.8)
        r = gloss + 0.16 * (1 - streak) + 0.10 * (noise(slant, 25, 10, 2) - 0.5)
        k = np.full(len(p), {SHAFT: 0.55, CLAW: 0.55, NAIL: 0.50, NECK: 0.15}.get(one, 0.42), np.float32)
        corner = smoothstep(0.42, 0.70, noise(p, 34, 4, 3))                                     # lo spigolo è vivo solo a tratti, più largo dov'è sbeccato
        wear = (1 - smoothstep(0.0003, 0.0010 + 0.0125 * corner * noise(p, 160, 6, 2), near)) * (0.10 + 0.90 * corner)
        c = c * (1 + (0.12 + 0.50 * corner) * np.exp(-(near / 0.0065) ** 2))[:, None]                             # spigolo smussato dall'uso: chiaro e morbido
        c = mix(c, (0.640, 0.635, 0.625), wear * (0.90 if one != SHAFT else 0.0))
        c = c * (1 - 0.30 * np.exp(-((near - 0.010) / 0.006) ** 2) * corner)[:, None]
        h = h - 0.0016 * wear * corner * noise(p, 210, 9, 2)
        if one == IRON:
            blow = (np.abs(n[:, 0]) > 0.9) * (np.abs(x) > 0.24)                                 # le due facce che battono: ammaccate, più vive al centro
            pits = smoothstep(0.60, 0.80, noise(p, 30, 90, 3))
            c = c * (1 + blow * (0.30 * np.exp(-(np.hypot(y, zz) / 0.055) ** 2) - 0.15 * pits))[:, None]
            h = h - 0.0012 * blow * pits
            jag = 0.0130 * (noise(p, 70, 60, 3) - 0.5)
            for points in CHIPS:                                                                # crepe fredde
                d, u = path(points, x, zz)
                cut = 1 - smoothstep(0.0008, 0.0026, d + 0.6 * jag + 0.0018 * u)
                cut *= np.abs(n[:, 0]) < 0.9
                side = np.exp(-((d + 0.6 * jag - 0.0040) / 0.0013) ** 2) * (np.abs(n[:, 0]) < 0.9) * noise(p, 90, 63, 2)       # labbro chiaro
                c, h = mix(mix(c, (0.55, 0.56, 0.58), 0.75 * side), (0.030, 0.029, 0.029), 0.95 * cut), h - 0.0045 * cut
            # brace sotto le lastre: il fondo del nucleo e il piede delle pareti
            middle = np.abs(flat_x) < 0.0775
            bed = middle & (lifted < 0.0006) & (np.abs(n[:, 0]) < 0.02)
            wall = middle & ~bed & (flush < 0.6) & (lifted < 0.020)
            top = middle & ~bed & (flush >= 0.6) & (lifted > 0.0015)
            crust, shake = noise(p, 85, 70, 4), 0.0050 * (noise(p, 60, 71, 3) - 0.5) + 0.0040 * (noise(p, 190, 72, 2) - 0.5)
            vein, glow = np.zeros(len(p), np.float32), np.zeros(len(p), np.float32)             # cuore della crepa, e quanto scalda attorno
            for branch in CRACKS:
                d, u = path((HOT,) + branch, flat_x, q)
                vein = np.maximum(vein, (1.05 - 0.50 * u) * np.exp(-((d + shake) / (0.0056 - 0.0030 * u)) ** 2))
                glow = np.maximum(glow, (1 - 0.55 * u) * np.exp(-((d + shake) / 0.0150) ** 2))
            vein = np.maximum(vein, 1.2 * np.exp(-((flat_x - HOT[0] + shake) / 0.0115) ** 2 - ((q - HOT[1] + shake) / 0.0220) ** 2)) * (1 - 0.7 * smoothstep(0.27, 0.34, q))
            away = np.full(len(p), 1.0, np.float32)                                             # distanza dalla lastra più vicina, negativa dentro
            for poly in PLATES:
                inside, d = np.zeros(len(p), bool), np.full(len(p), 1.0, np.float32)
                for (x0, q0), (x1, q1) in zip(poly, poly[1:] + poly[:1]):
                    ex, eq = x1 - x0, q1 - q0
                    u = np.clip(((flat_x - x0) * ex + (q - q0) * eq) / max(ex * ex + eq * eq, 1e-12), 0, 1)
                    d = np.minimum(d, np.hypot(flat_x - x0 - u * ex, q - q0 - u * eq))
                    if abs(eq) > 1e-9:
                        inside ^= ((q0 > q) != (q1 > q)) & (flat_x < ex * (q - q0) / eq + x0)
                away = np.minimum(away, np.where(inside, -d, d))
            heat = np.clip(vein * (0.72 + 0.56 * crust) + glow * (0.08 + 0.36 * crust), 0, 1)
            fire = lambda t: mix(mix(mix((0.20, 0.012, 0.0), (0.82, 0.20, 0.012), smoothstep(0.12, 0.46, t)), (1.0, 0.64, 0.17), smoothstep(0.56, 0.90, t)), (1.0, 0.86, 0.42), smoothstep(0.90, 1.0, t))
            low = np.clip(1 - np.maximum(lifted, 0) / 0.016, 0, 1) * wall
            near_fire = smoothstep(0.10, 0.45, warm)
            jagged = 1 - smoothstep(0.0, 0.0022, -away - 0.0065 * smoothstep(0.42, 0.78, noise(p, 75, 73, 3)) * near_fire)      # orlo rotto, non dritto
            singe = np.exp(-np.maximum(-away, 0) / 0.011) * warm * top * (0.55 + 0.90 * crust)                          # il ferro accanto alla brace è rovente
            ember[m] = fire(heat) * (bed * smoothstep(0.05, 0.22, heat))[:, None] + fire(np.clip(0.85 * glow * low, 0, 1)) * (0.75 * low * glow)[:, None] \
                + np.array((0.36, 0.055, 0.005), np.float32) * (singe * (0.50 + 0.50 * jagged))[:, None] + np.array((0.34, 0.062, 0.012), np.float32) * (warm ** 1.6 * bed * (0.25 + 1.1 * noise(p, 150, 74, 3)))[:, None] + np.array((0.16, 0.024, 0.005), np.float32) * (warm * wall)[:, None]
            c = mix(c, mix((0.045, 0.028, 0.024), (0.135, 0.064, 0.046), crust), np.where(bed, 0.96, 0.75 * wall))
            c = mix(c, (0.060, 0.034, 0.028), 0.85 * jagged * top * near_fire)
            h = np.where(bed, 0.005 * crust, h - 0.0030 * jagged * top * near_fire)
            r, k = np.where(bed, 0.95, r), np.where(bed, 0.0, k)
            shade = 1 - 0.55 * np.exp(-((np.abs(x) - 0.106) / 0.010) ** 2) * (np.abs(n[:, 0]) < 0.95) - 0.40 * np.exp(-((np.abs(x) - 0.071) / 0.006) ** 2) * top      # buio contro le fasce
        if one in (IRON, NECK, CLAW):
            ember[m] += np.array((0.36, 0.095, 0.040), np.float32) * (warm * (0.75 + 0.5 * noise(p, 40, 95, 2)) * (lifted > 0.0015) * (0.25 + 0.75 * smoothstep(0.3, 0.7, flush)))[:, None]
        if one == SPIKE:
            shade = 1 - 0.45 * np.exp(-((zz - 0.140) / 0.014) ** 2) * (np.abs(y) < 0.045)              # piede delle punte
    elif one == BRONZE:
        old = smoothstep(0.48, 0.76, noise(p, 30, 41, 4))
        ratio, fleck = swatch("bronze", p, n, 0.16, 1.25)
        c = mix(mix((0.275, 0.185, 0.120), (0.420, 0.295, 0.190), noise(p, 22, 40, 3)), (0.200, 0.105, 0.070), 0.70 * old) * ratio
        h, r, k = 0.0012 * noise(p, 45, 44, 3) + 0.0010 * np.clip(fleck - 1, -0.7, 0.7), 0.50 + 0.22 * old, 0.36 - 0.20 * old
        head = z > 1.13
        band = head & (np.abs(np.abs(x) - BAND_X) < BAND_W / 2) & (np.abs(n[:, 0]) < 0.4) & (lifted < 0.0187) & (q > 0.060)      # le punte in cima restano lisce
        across = np.abs(x) - BAND_X
        turned = np.arctan2(zz * 0.95, y) * 0.118                                                    # quanto si è girato attorno alla testa
        wave, reach, thick = 0.0560, 0.0084, 0.0036
        a = math.tau * turned / wave
        slope = np.sqrt(1 + (reach * math.tau / wave * np.cos(a)) ** 2)
        s1, s2 = thick - np.abs(across - reach * np.sin(a)) / slope, thick - np.abs(across + reach * np.sin(a)) / slope
        first = np.round(a / math.pi).astype(int) % 2 == 0
        top, under = np.where(first, s1, s2), np.where(first, s2, s1)
        ribbon, trench = np.maximum(top, np.minimum(under, -(top + 0.0012))), np.maximum(s1, s2)
        stud = np.full(len(p), -1.0, np.float32)
        for ring_z, ring_r in ((0.418, 0.037), (1.004, 0.0425), (1.101, 0.0505)):                # chiodi degli anelli del manico
            t = np.arctan2(y, x)
            for turn in (0.0, math.pi / 2, math.pi):
                stud = np.maximum(stud, np.where(~head, 0.0078 - np.hypot((t - turn) * ring_r, z - ring_z), -1))
        around = np.full(len(p), 1.0, np.float32)                                              # i chiodi delle fasce sono veri: qui solo lo sporco attorno
        for way, spots in STUDS.items():
            for sq, _ in spots:
                around = np.minimum(around, np.linalg.norm(p - np.array(on_core(way * BAND_X, sq, BAND_OUT)[:], np.float32), axis=1))
        c = c * np.where(head & (lifted > 0.0190), 0.74, 1.0)[:, None]                          # cuspidi e traversa più scure della fascia
        clear = band & (around > 0.0165)
        c = c * (1 - 0.55 * np.exp(-(np.maximum(around - 0.0105, 0) / 0.004) ** 2))[:, None]
        ribbon, trench = np.where(clear, ribbon, -1), np.where(clear, trench, -1)
        relief, nail = smoothstep(-SOFT, SOFT, ribbon), smoothstep(-SOFT, SOFT, stud)
        dug = np.maximum(smoothstep(-SOFT, SOFT, trench + 0.0016), smoothstep(-SOFT, SOFT, stud + 0.0024))
        c = mix(mix(c, (0.050, 0.032, 0.024), 0.92 * dug), c * 1.22, relief)
        c = mix(c, mix((0.30, 0.30, 0.31), (0.62, 0.62, 0.63), np.clip(stud / 0.009, 0, 1)), nail)
        h += 0.0024 * relief - 0.0018 * dug + 0.0050 * nail * np.sqrt(np.clip(stud / 0.009, 0, 1))
        rub = smoothstep(0.40, 0.68, worn)
        c = mix(c, (0.560, 0.425, 0.280), (1 - smoothstep(0.0005, 0.0015 + 0.0045 * rub, near)) * (0.25 + 0.60 * rub))
        ember[m] += np.array((0.42, 0.110, 0.030), np.float32) * (warm * head * (np.abs(x) < 0.0775))[:, None]      # il fianco della fascia verso la crepa si accende
    else:
        low = z < 0.7
        ratio, fleck = swatch("leather", np.stack([np.arctan2(y, x) * 0.028, y, z], axis=1), np.tile(np.array((0, 1, 0), np.float32), (len(p), 1)), 0.13, 1.3)
        c = mix((0.150, 0.082, 0.062), (0.240, 0.135, 0.098), noise(p, 26, 20, 3)) * ratio
        h = 0.0014 * np.clip(fleck - 1, -0.6, 0.6)
        r, k = 0.62 - 0.12 * noise(p, 60, 24, 2), np.zeros(len(p), np.float32)
        t = np.arctan2(y, x)
        # impugnatura: cuoio liscio con giri radi, tre giri stretti in basso, sotto l'anello d'acciaio un fregio
        turn = np.where(z < 0.205, (z - 0.165) / 0.0133, (z - 0.205) / 0.0480 + t / math.pi * 0.30) % 1
        step = np.where(z < 0.205, 0.0133, 0.0480)
        far = np.minimum(turn, 1 - turn) * step
        seam = (1 - smoothstep(0.0006, 0.0022, far)) * low * (z > 0.165)
        zig = np.abs(((t / math.pi * 5) % 1) - 0.5) * 2 * 0.026 + 0.116
        mark = np.minimum(np.abs(z - zig), np.abs(z - (0.258 - zig)))
        seam = np.maximum(seam, (1 - smoothstep(0.0012, 0.0024, mark)) * (z < 0.148))
        # legatura sotto la testa: strisce incrociate su cuoio nero
        a, b = np.abs((z - 1.052) - (t - math.pi / 2) * 0.020), np.abs((z - 1.052) + (t - math.pi / 2) * 0.020)
        band = np.minimum(a, b)
        c = np.where(low[:, None], c, mix(c * 0.45, c * 1.35, 1 - smoothstep(0.0075, 0.0090, band)))
        seam = np.maximum(seam, ~low * np.exp(-((band - 0.0088) / 0.0012) ** 2))
        h += 0.0022 * np.clip(np.where(low, np.sin(math.pi * turn) ** 0.5, 1 - smoothstep(0.0070, 0.0090, band)), 0, 1) - 0.0012 * seam
        c = mix(c, (0.040, 0.022, 0.018), 0.85 * seam)
        ends = np.where(low, np.minimum(np.abs(z - 0.110), 0.400 - z), np.minimum(z - 1.023, 1.082 - z))
        shade = 0.45 + 0.55 * smoothstep(0.0, 0.014, ends)
    open_sky = smoothstep(0.05, 0.85, sky[m])
    color[m], height[m], rough[m], metal[m] = c * (shade * (0.30 + 0.70 * open_sky))[:, None], h, r + 0.12 * (1 - open_sky), k

slope = [(np.roll(height, -1, a) - np.roll(height, 1, a)) / 2 * meter for a in (1, 0)]
same = (np.roll(owner, -1, 0) >= 0) & (np.roll(owner, 1, 0) >= 0) & (np.roll(owner, -1, 1) >= 0) & (np.roll(owner, 1, 1) >= 0)
normal = np.dstack([-np.clip(slope[0], -1.2, 1.2) * same, -np.clip(slope[1], -1.2, 1.2) * same, np.ones((px, px))])
normal = normal / np.linalg.norm(normal, axis=2, keepdims=True) * 0.5 + 0.5

mat = bpy.data.materials.new("weapon_hammer_smith")
mat.use_nodes = True
mat.use_backface_culling = True
tree = mat.node_tree
shader = next(n for n in tree.nodes if n.type == "BSDF_PRINCIPLED")


def picture(name: str, data: np.ndarray, space: str) -> bpy.types.Node:
    image = bpy.data.images.new(name, px, px, alpha=False)
    image.colorspace_settings.name = space
    store(image, np.dstack([data, np.ones((px, px))]))
    node = tree.nodes.new("ShaderNodeTexImage")
    node.image = image
    return node


tree.links.new(picture("hammer_color", color, "sRGB").outputs["Color"], shader.inputs["Base Color"])
split = tree.nodes.new("ShaderNodeSeparateColor")
tree.links.new(picture("hammer_orm", np.dstack([np.ones((px, px)), rough, metal]), "Non-Color").outputs["Color"], split.inputs[0])
tree.links.new(split.outputs[1], shader.inputs["Roughness"])
tree.links.new(split.outputs[2], shader.inputs["Metallic"])
bump = tree.nodes.new("ShaderNodeNormalMap")
tree.links.new(picture("hammer_normal", normal, "Non-Color").outputs["Color"], bump.inputs["Color"])
tree.links.new(bump.outputs["Normal"], shader.inputs["Normal"])
tree.links.new(picture("hammer_ember", ember, "sRGB").outputs["Color"], shader.inputs["Emission Color"])
shader.inputs["Emission Strength"].default_value = 2.0
mesh.materials.append(mat)

# specchio: la metà dietro riusa la stessa texture
bm = bmesh.new()
bm.from_mesh(mesh)
other = bmesh.ops.duplicate(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:])["geom"]
back = [g for g in other if isinstance(g, bmesh.types.BMFace)]
for v in (g for g in other if isinstance(g, bmesh.types.BMVert)):
    v.co.y = -v.co.y
bmesh.ops.reverse_faces(bm, faces=back)
bmesh.ops.remove_doubles(bm, verts=[v for v in bm.verts if abs(v.co.y) < 1e-5], dist=1e-5)
gentle = bm.faces.layers.int["round"]
for f in bm.faces:
    f.smooth = True
for e in bm.edges:
    kind = {f[gentle] for f in e.link_faces}
    e.smooth = len(e.link_faces) == 2 and (kind == {1} or e.calc_face_angle() < math.radians(38 if kind == {2} else 22))
mark = bm.verts.layers.int["head"]
for v in bm.verts:
    if v[mark]:
        v.co = Vector((v.co.x * HEAD, v.co.y * HEAD, HEAD_FROM + (v.co.z - HEAD_FROM) * HEAD))
bm.to_mesh(mesh)
bm.free()
names = ("ferro", "punte", "bronzo", "cuoio", "asta", "artigli", "chiodi", "collo")
counts = {names[i]: {f.index for f in mesh.polygons if mesh.attributes["part"].data[f.index].value == i} for i in range(8)}
for extra in ("part", "head", "round"):
    mesh.attributes.remove(mesh.attributes[extra])
for name, z in (("Grip", GRIP_Z), ("Grip2", GRIP2_Z)):
    grip = bpy.data.objects.new(name, None)
    grip.location = (0, 0, z)
    grip["handle_diameter"] = HANDLE
    bpy.context.scene.collection.objects.link(grip)
mesh.calc_loop_triangles()
bpy.context.view_layer.update()
print("TRIS", {n: sum(len(f.vertices) - 2 for f in mesh.polygons if f.index in keep) for n, keep in counts.items()})
print(f"STATS tris={len(mesh.loop_triangles)} size_m={obj.dimensions.x:.3f}x{obj.dimensions.y:.3f}x{obj.dimensions.z:.3f} tex={px} pieno={flat.sum():.0%} punti_per_metro={np.median(meter[owner >= 0]):.0f}, massimo {np.percentile(meter[owner >= 0], 95):.0f}")
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_image_format="AUTO", export_yup=True, export_extras=True)
