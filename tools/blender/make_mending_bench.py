"""Banco delle riparazioni: modello da gioco fatto da script, senza crediti. Forma, UV e colore PBR.

Uso (Blender headless):
  blender --background --factory-startup --python tools/blender/make_mending_bench.py -- <out.glb> [--px 512]

--px = lato della texture (si dipinge al doppio e si riduce). Toni presi dalle texture di banco del falegname, conceria e fucina.

Due oggetti: `Body` (tavolo, cavalletto, vaschetta, roba sul piano, scudo) e `Grindstone` (mola, mozzo, asse, manovella), con
l'origine sull'asse: in Godot gira con `rotation.z`. Assi di Blender: davanti = -Y, metri, poggiato a terra e centrato.
Ogni faccia porta il suo materiale (`part`), il pezzo (`piece`) e il verso della venatura (`way`). Stampa "STATS".
"""
import math
import random
import sys
from pathlib import Path

import bpy
import bmesh
import numpy as np
from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).parent))
from atlas_paint import noise, pixels_of, smoothstep, store, texels

args = sys.argv[sys.argv.index("--") + 1:]
out = args[0]
size = int(args[args.index("--px") + 1]) if "--px" in args else 512
px = size * 2
random.seed(5)
WOOD, PALE, STONE, IRON, STEEL, LEATHER, PAINT, WATER, THREAD, RED, CREAM, CLAY = range(12)
AXLE = Vector((-0.515, 0.0, 0.545))                          # centro della mola
TOP = 0.80                                                  # quota del piano
V = Vector

bpy.ops.wm.read_factory_settings(use_empty=True)
bm = bmesh.new()
tag = bm.faces.layers.int.new("part")
soft = bm.faces.layers.int.new("round")
which = bm.faces.layers.int.new("piece")
turning = bm.faces.layers.int.new("wheel")
along = bm.faces.layers.float_vector.new("way")
pieces = 0
counts: dict = {}


def skin(rings: list, part: int, caps: bool = True, gentle: bool = False, way: Vector | None = None) -> list:
    """Pelle fra anelli di punti con lo stesso numero di lati; `way` = verso della venatura (di suo, dal primo anello all'ultimo)."""
    global pieces
    pieces += 1
    if way is None:
        way = sum(rings[-1], V()) / len(rings[-1]) - sum(rings[0], V()) / len(rings[0])
    rows = [[bm.verts.new(p) for p in ring] for ring in rings]
    new = [bm.faces.new((a[k], a[(k + 1) % len(a)], b[(k + 1) % len(a)], b[k])) for a, b in zip(rows, rows[1:]) for k in range(len(a))]
    if caps:
        new += [bm.faces.new(rows[0]), bm.faces.new(rows[-1])]
    bmesh.ops.recalc_face_normals(bm, faces=new)
    for f in new:
        f[tag] = part
        f[soft] = int(gentle and len(f.verts) == 4)
        f[which], f[along] = pieces, way.normalized() if way.length > 1e-6 else V((1, 0, 0))
    return new


def frame(way: Vector, up: Vector) -> tuple:
    side = way.cross(up).normalized()
    return side, side.cross(way).normalized()


def beam(a: Vector, b: Vector, wide: float, high: float, part: int = WOOD, cut: float = 0.009, up: Vector = V((0, 0, 1)), rough: float = 0.004, end: float = 1.0) -> None:
    """Trave squadrata con gli spigoli smussati e un po' storta; `end` = quanto si stringe in fondo."""
    side, over = frame((b - a).normalized(), up)
    w, h = wide / 2, high / 2
    shape = ((w, h - cut), (w - cut, h), (cut - w, h), (-w, h - cut), (-w, cut - h), (cut - w, -h), (w - cut, -h), (w, cut - h)) if cut else ((w, h), (-w, h), (-w, -h), (w, -h))
    rings = []
    for p, k in ((a, 1.0), (b, end)):
        ds, do = random.uniform(-rough, rough), random.uniform(-rough, rough)
        rings.append([p + side * (s * k + ds) + over * (o * k + do) for s, o in shape])
    skin(rings, part)


def turned(foot: Vector, way: Vector, profile: tuple, sides: int, part: int, caps: bool = True, gentle: bool = True) -> None:
    """Pezzo tornito: profilo (quota, raggio) lungo `way`."""
    side, over = frame(way, V((0, 0, 1)) if abs(way.z) < 0.9 else V((1, 0, 0)))
    skin([[foot + way * z + (side * math.cos(math.tau * (k + 0.5) / sides) + over * math.sin(math.tau * (k + 0.5) / sides)) * r for k in range(sides)] for z, r in profile], part, caps, gentle)


def tube(points: list, radii: list, sides: int, part: int) -> None:
    rings = []
    for i, p in enumerate(points):
        way = (points[min(i + 1, len(points) - 1)] - points[max(i - 1, 0)]).normalized()
        side, over = frame(way, V((0, 0, 1)) if abs(way.z) < 0.9 else V((0, 1, 0)))
        rings.append([p + (side * math.cos(math.tau * (k + 0.5) / sides) + over * math.sin(math.tau * (k + 0.5) / sides)) * radii[i] for k in range(sides)])
    skin(rings, part, True, True)


def slab(outline: list, low: float, high: float, part: int, place: Matrix = Matrix(), inset: float = 0.0) -> None:
    """Sagoma piatta con lo spessore; `inset` = bordo di sopra smussato."""
    mid = sum((V((x, y, 0)) for x, y in outline), V()) / len(outline)
    ring = lambda z, k: [place @ (mid + (V((x, y, 0)) - mid) * (1 - k / max((V((x, y, 0)) - mid).length, 1e-6)) + V((0, 0, z))) for x, y in outline]
    skin([ring(low, 0), ring(high - inset, 0), ring(high, inset)] if inset else [ring(low, 0), ring(high, 0)], part, way=place.to_3x3() @ V((0, 1, 0)))


def section(name: str) -> None:
    done = sum(counts.values())
    counts[name] = sum(len(f.verts) - 2 for f in bm.faces) - done


# --- tavolo -----------------------------------------------------------------
X0, X1 = -0.135, 0.838
for y0, y1, lift in ((-0.335, -0.118, 0.0), (-0.112, 0.112, 0.004), (0.118, 0.335, -0.002)):    # tre assi spesse
    a, b = X0 + random.uniform(-0.012, 0.012), X1 + random.uniform(-0.018, 0.0)
    beam(V((a, (y0 + y1) / 2, TOP - 0.034 + lift)), V((b, (y0 + y1) / 2, TOP - 0.034 + lift)), y1 - y0, 0.068, cut=0.011, rough=0.002)
for x in (0.0, 0.70):
    beam(V((x, -0.285, 0.700)), V((x, 0.285, 0.700)), 0.075, 0.064)
    for y in (-1, 1):
        beam(V((x, y * 0.235, 0.735)), V((x + (0.035 if x else -0.015), y * 0.285, 0.0)), 0.092, 0.092, cut=0.013, up=V((0, 1, 0)), end=0.92)
    beam(V((x + 0.01, -0.265, 0.215)), V((x + 0.01, 0.265, 0.215)), 0.050, 0.062)
for y in (-1, 1):
    beam(V((-0.045, y * 0.232, 0.640)), V((0.750, y * 0.232, 0.640)), 0.042, 0.088)
for y in (-0.165, 0.0, 0.165):                              # ripiano
    beam(V((-0.075 + random.uniform(-0.01, 0.01), y, 0.262)), V((0.790 + random.uniform(-0.01, 0.01), y, 0.262)), 0.150, 0.030, cut=0.0)
beam(V((0.045, 0.262, 0.250)), V((0.665, 0.250, 0.600)), 0.030, 0.060, up=V((0, 1, 0)))       # saetta dietro
section("tavolo")

# --- cavalletto e vaschetta ---------------------------------------------------
for y in (-0.130, 0.130):
    for way in (-1, 1):
        beam(AXLE + V((way * 0.030, y, 0.035)), V((AXLE.x + way * 0.235, y * 1.22, 0.0)), 0.058, 0.056, up=V((0, 1, 0)), cut=0.010)
    turned(AXLE + V((0, y - 0.034, 0)), V((0, 1, 0)), ((0.0, 0.052), (0.068, 0.052)), 8, WOOD, gentle=False)      # testa del cavalletto
    beam(V((AXLE.x - 0.200, y * 1.03, 0.135)), V((AXLE.x + 0.200, y * 1.03, 0.135)), 0.036, 0.052)
for x in (-0.125, 0.125):
    beam(V((AXLE.x + x, -0.170, 0.150)), V((AXLE.x + x, 0.170, 0.150)), 0.044, 0.036)
half, deep, low, high, wall = 0.262, 0.094, 0.168, 0.335, 0.018                                # vaschetta: fuori, bordo, dentro fino all'acqua
box = lambda x, y, z: [V((AXLE.x + sx * x, sy * y, z)) for sx, sy in ((1, 1), (-1, 1), (-1, -1), (1, -1))]
skin([box(half - 0.028, deep - 0.010, low), box(half, deep, high), box(half - wall, deep - wall, high), box(half - wall - 0.006, deep - wall - 0.002, high - 0.030)], WOOD, caps=False, way=V((1, 0, 0)))
water = bm.faces.new([bm.verts.new(p) for p in box(half - wall - 0.006, deep - wall - 0.002, high - 0.030)])
water[tag], water[which], water[along] = WATER, pieces + 500, V((1, 0, 0))
water.normal_update()
if water.normal.z < 0:
    water.normal_flip()
section("cavalletto")

# --- sul piano ------------------------------------------------------------------
UP = V((0, 0, 1))


def lay(x: float, y: float, degrees: float, z: float = TOP + 0.003) -> Matrix:
    return Matrix.Translation((x, y, z)) @ Matrix.Rotation(math.radians(degrees), 4, "Z")


place = lay(0.335, 0.045, 172)                              # spada da rifare: lama verso la mola, un dente nel filo
section_of = lambda x, w, t: [place @ V((x, y, 0.014 + z)) for y, z in ((w, 0), (0, t), (-w, 0), (0, -t))]
skin([section_of(x, w, t) for x, w, t in ((0.0, 0.031, 0.0065), (0.17, 0.029, 0.006), (0.30, 0.027, 0.0055), (0.375, 0.020, 0.005), (0.425, 0.0015, 0.001))], STEEL)
beam(place @ V((-0.008, -0.068, 0.016)), place @ V((-0.008, 0.068, 0.016)), 0.022, 0.024, IRON, 0.005, rough=0.0)
turned(place @ V((-0.018, 0, 0.018)), (place.to_3x3() @ V((-1, 0, 0))), ((0.0, 0.0145), (0.05, 0.017), (0.110, 0.0135)), 8, LEATHER)
turned(place @ V((-0.126, 0, 0.018)), (place.to_3x3() @ V((-1, 0, 0))), ((0.0, 0.018), (0.012, 0.026), (0.026, 0.022), (0.034, 0.010)), 8, IRON)

place = lay(0.640, 0.165, 28)                               # martello
beam(place @ V((-0.050, 0, 0.030)), place @ V((0.052, 0, 0.030)), 0.052, 0.054, IRON, 0.011, rough=0.0)
tube([place @ V((0, 0.030, 0.030)), place @ V((0, -0.12, 0.020)), place @ V((0, -0.265, 0.013))], [0.0125, 0.0135, 0.0160], 7, PALE)

place = lay(0.150, 0.215, -8)                                # pinze: due ganasce incrociate sul perno
for way in (-1, 1):
    line = ((-0.075, 0.004), (-0.050, 0.024), (-0.018, 0.018), (0.010, -0.006), (0.110, -0.034), (0.225, -0.026))
    tube([place @ V((x, way * y, 0.011 + 0.006 * (way > 0))) for x, y in line], [0.006, 0.0095, 0.011, 0.011, 0.0085, 0.007], 5, IRON)
turned(place @ V((0.0, 0, 0.002)), UP, ((0.0, 0.014), (0.026, 0.014), (0.031, 0.008)), 7, IRON)

# pelle da cucire: posata sul piano e giù dal bordo davanti
grid, xs = [], (0.055, 0.115, 0.190, 0.265, 0.330)
drop = ((-0.150, 0.010), (-0.225, 0.007), (-0.325, 0.010), (-0.351, -0.012), (-0.356, -0.090), (-0.350, -0.165))
wave = ((0.030, 0.012, 0.0, 0.016, 0.040), (0.008, 0, 0, 0, 0.006), (0, 0, 0, 0, 0), (0, 0, 0, 0, 0), (0.004, 0.0, 0.004, 0, 0.0), (0.050, 0.010, -0.012, 0.012, 0.022))
for i, (y, z) in enumerate(drop):
    row = []
    for j, x in enumerate(xs):
        lean = 0.020 * math.sin(i * 1.4) * (1 if j in (0, 4) else 0.3)
        bulge = -0.010 * math.sin(j * 2.1) if i > 3 else 0.0
        row.append(V((x + lean, y + bulge - (wave[i][j] if i == 0 else 0), TOP + 0.004 + z + (wave[i][j] if i == 5 else 0))))
    grid.append(row)
THICK = 0.007
sheets = []
for under in (0, 1):
    sheets.append([[bm.verts.new(p - (V((0, 0, THICK)) if i < 3 else V((0, -THICK, 0))) * under) for p in row] for i, row in enumerate(grid)])
hide = []
for i in range(len(grid) - 1):
    for j in range(len(xs) - 1):
        hide.append(bm.faces.new((sheets[0][i][j], sheets[0][i + 1][j], sheets[0][i + 1][j + 1], sheets[0][i][j + 1])))
last = len(grid) - 1
rim = [(0, j) for j in range(len(xs))] + [(i, len(xs) - 1) for i in range(1, last + 1)] + [(last, j) for j in range(len(xs) - 2, -1, -1)] + [(i, 0) for i in range(last - 1, 0, -1)]
for (a, b), (c, d) in zip(rim, rim[1:] + rim[:1]):
    hide.append(bm.faces.new((sheets[0][a][b], sheets[0][c][d], sheets[1][c][d], sheets[1][a][b])))
for f in hide:
    f[tag], f[soft], f[which], f[along] = LEATHER, 1, 999, V((0, 1, 0))
bmesh.ops.recalc_face_normals(bm, faces=hide)
if hide[0].normal.z < 0:
    bmesh.ops.reverse_faces(bm, faces=hide)
bmesh.ops.delete(bm, geom=[v for row in sheets[1] for v in row if not v.link_faces], context="VERTS")
turned(V((0.385, -0.215, TOP + 0.002)), UP, ((0.0, 0.034), (0.010, 0.034), (0.010, 0.022), (0.030, 0.027), (0.050, 0.022), (0.050, 0.034), (0.060, 0.034)), 9, THREAD)   # rocchetto di filo
tube([V((0.200, -0.215, TOP + 0.016)), V((0.262, -0.200, TOP + 0.028))], [0.0125, 0.0100], 6, PALE)      # punteruolo piantato nella pelle
tube([V((0.200, -0.215, TOP + 0.016)), V((0.145, -0.228, TOP + 0.010))], [0.0045, 0.0010], 4, STEEL)
beam(V((0.012, -0.165, TOP + 0.017)), V((-0.080, -0.275, TOP + 0.017)), 0.052, 0.030, STONE, 0.006)         # cote
turned(V((0.735, -0.215, TOP + 0.002)), UP, ((0.0, 0.032), (0.030, 0.043), (0.066, 0.036), (0.072, 0.040), (0.072, 0.031), (0.050, 0.030)), 10, CLAY)      # tazza coi chiodi
for x, y, lean in ((0.010, 0.006, 0.4), (-0.012, 0.010, -0.35), (0.002, -0.014, 0.15)):
    foot = V((0.735 + x, -0.215 + y, TOP + 0.050))
    tube([foot, foot + V((lean * 0.05, y, 0.058))], [0.0035, 0.0035], 4, IRON)
    turned(foot + V((lean * 0.05, y, 0.056)), UP, ((0.0, 0.009), (0.006, 0.006)), 5, IRON)
section("sul piano")

# --- ripiano --------------------------------------------------------------------
turned(V((0.080, 0.230, 0.342)), V((0, -1, 0)), ((0.0, 0.066), (0.470, 0.062)), 10, LEATHER)              # pelli arrotolate
turned(V((0.080, 0.090, 0.342)), V((0, -1, 0)), ((0.0, 0.071), (0.020, 0.071)), 10, THREAD)
turned(V((0.202, 0.215, 0.324)), V((0.05, -1, 0)).normalized(), ((0.0, 0.048), (0.420, 0.046)), 9, LEATHER)
for i, (y, z) in enumerate(((0.120, 0.295), (0.060, 0.295), (0.090, 0.330))):
    beam(V((0.345, y, z)), V((0.760, y + 0.02 * (i - 1), z)), 0.050, 0.032, IRON, 0.006)                    # verghe di ferro
section("ripiano")

# --- scudo appoggiato, con un'asse nuova e una spezzata ----------------------------
R = 0.300
lean = Matrix.Translation((0.560, -0.452, 0.300)) @ Matrix.Rotation(math.radians(74), 4, "X") @ Matrix.Rotation(math.radians(-7), 4, "Z")
cuts = (-0.290, -0.190, -0.093, 0.004, 0.100, 0.195, 0.290)
arc = lambda x: math.sqrt(max((R - 0.006) ** 2 - x * x, 0.0))
for i, (a, b) in enumerate(zip(cuts, cuts[1:])):
    a, b, m = a + 0.002, b - 0.002, (a + b) / 2
    under = [(a, -arc(a)), (m, -arc(m)), (b, -arc(b))]
    over = [(b, arc(b)), (m, arc(m)), (a, arc(a))]
    if i == 1:                                              # spezzata: finisce a schegge
        over = [(b, 0.150), (m + 0.022, 0.095), (m, 0.172), (m - 0.024, 0.118), (a, 0.185)]
    slab(under + over, -0.010, 0.012 + (0.006 if i == 4 else 0.0), PALE if i == 4 else RED if i % 2 == 0 else CREAM, lean)
N = 22
around = [[lean @ V((math.cos(math.tau * k / N) * r, math.sin(math.tau * k / N) * r, z)) for k in range(N)] for r, z in ((R - 0.032, 0.012), (R - 0.028, 0.021), (R + 0.004, 0.018), (R + 0.004, -0.014), (R - 0.026, -0.014))]
skin(around, IRON, caps=False, way=lean.to_3x3() @ UP)
turned(lean @ V((0, 0, 0.010)), lean.to_3x3() @ UP, ((0.0, 0.098), (0.007, 0.094), (0.010, 0.072), (0.036, 0.058), (0.052, 0.032), (0.057, 0.004)), 12, IRON)
beam(lean @ V((-0.225, 0.0, -0.022)), lean @ V((0.235, 0.0, -0.022)), 0.040, 0.024, WOOD, 0.0, up=lean.to_3x3() @ UP)
for k in range(4):
    angle = math.tau * (k + 0.5) / 4
    turned(lean @ V((math.cos(angle) * 0.084, math.sin(angle) * 0.084, 0.012)), lean.to_3x3() @ UP, ((0.0, 0.010), (0.010, 0.006)), 6, IRON)
section("scudo")
body_faces = len(bm.faces)

# --- mola: pietra consumata, più larga da un lato, e manovella ------------------------
AY = V((0, 1, 0))
M, wide = 26, 0.054
edge = [0.326 + 0.006 * math.sin(3 * math.tau * k / M) + random.uniform(-0.0045, 0.0045) for k in range(M)]
edge[7] -= 0.014                                            # una sbeccatura
edge[8] -= 0.009
circle = lambda r, y: [AXLE + V((math.cos(math.tau * k / M) * (edge[k] + r), y, math.sin(math.tau * k / M) * (edge[k] + r))) for k in range(M)]
skin([circle(-0.250, -wide + 0.006), circle(-0.024, -wide), circle(-0.004, -wide + 0.014), circle(-0.011, 0.0), circle(-0.002, wide - 0.012), circle(-0.022, wide), circle(-0.250, wide - 0.006)], STONE, caps=False, gentle=True, way=AY)
hub = 0.088
skin([[AXLE + V((x * hub, y, z * hub)) for x, z in ((1, 0.35), (0.35, 1), (-0.35, 1), (-1, 0.35), (-1, -0.35), (-0.35, -1), (0.35, -1), (1, -0.35))] for y in (-0.078, 0.078)], WOOD)      # mozzo di legno
turned(AXLE + V((0, -0.236, 0)), AY, ((0.0, 0.019), (0.420, 0.019)), 8, IRON)
arm = AXLE + V((0, -0.222, 0))
reach = V((math.cos(math.radians(24)), 0, math.sin(math.radians(24)))) * 0.165
beam(arm - reach * 0.14, arm + reach, 0.036, 0.018, IRON, 0.005, up=AY, rough=0.0, end=0.85)
turned(arm + reach * 0.95 + V((0, 0.006, 0)), -AY, ((0.0, 0.010), (0.022, 0.010), (0.022, 0.018), (0.070, 0.023), (0.118, 0.017)), 8, PALE)
section("mola")

bm.faces.ensure_lookup_table()
for i, f in enumerate(bm.faces):
    f.smooth = True
    f[turning] = int(i >= body_faces)
bm.normal_update()
for e in bm.edges:
    gentle = all(f[soft] for f in e.link_faces)
    e.smooth = len(e.link_faces) == 2 and e.calc_face_angle() < math.radians(88 if all(f[which] == 999 for f in e.link_faces) else 50 if gentle else 24)   # 999: la pelle piega morbida sul bordo
for v in bm.verts:
    v.co.z = max(v.co.z, 0.0)
bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
mesh = bpy.data.meshes.new("build_mending_bench")
bm.to_mesh(mesh)
bm.free()
whole = bpy.data.objects.new("whole", mesh)
bpy.context.scene.collection.objects.link(whole)

# --- UV: un'isola per lato, poi più punti dove si guarda (piano, roba sopra, scudo) e meno sotto e dietro ------------
bpy.context.view_layer.objects.active = whole
whole.select_set(True)
bpy.ops.object.mode_set(mode="EDIT")
bpy.ops.mesh.select_all(action="SELECT")
bpy.ops.uv.smart_project(angle_limit=math.radians(55), island_margin=0.003, area_weight=0.0, correct_aspect=False, scale_to_bounds=False)
bpy.ops.object.mode_set(mode="OBJECT")
uvs = mesh.uv_layers.active.data
group = list(range(len(mesh.polygons)))


def root(i: int) -> int:
    while group[i] != i:
        group[i] = group[group[i]]
        i = group[i]
    return i


seen: dict = {}
for f in mesh.polygons:
    corners = [(f.vertices[k], tuple(round(c, 5) for c in uvs[loop].uv)) for k, loop in enumerate(f.loop_indices)]
    for a, b in zip(corners, corners[1:] + corners[:1]):
        side = frozenset((a, b))
        if side in seen:
            group[root(f.index)] = root(seen[side])
        seen[side] = f.index
islands: dict = {}
for f in mesh.polygons:
    islands.setdefault(root(f.index), []).append(f)
of = lambda name: np.array([d.value for d in mesh.attributes[name].data])
kind = of("part")
for faces in islands.values():
    area = sum(f.area for f in faces)
    face_way = sum((f.normal * f.area for f in faces), V()) / area
    mid = sum((f.center * f.area for f in faces), V()) / area
    dense = 1.0
    if mid.z > TOP - 0.01 and mid.x > X0 - 0.05:
        dense = 1.70 if mid.z > TOP + 0.001 else 1.65
    elif mid.y < -0.40:
        dense = 1.55
    if face_way.z < -0.6 or (mid.z < 0.60 and mid.x > 0.0 and mid.y > -0.30 and face_way.z < 0.6):
        dense *= 0.45
    elif face_way.y > 0.6:
        dense *= 0.70
    for f in faces:
        for loop in f.loop_indices:
            uvs[loop].uv *= dense
bpy.ops.object.mode_set(mode="EDIT")
bpy.ops.uv.select_all(action="SELECT")
bpy.ops.uv.pack_islands(rotate=True, scale=True, margin_method="FRACTION", margin=0.0025, shape_method="CONCAVE")
bpy.ops.object.mode_set(mode="OBJECT")


def pieces_apart() -> list:
    """Banco e mola come oggetti a sé, con la stessa texture; la mola ha l'origine sull'asse."""
    made = []
    for name, wheel, origin in (("Body", 0, V()), ("Grindstone", 1, AXLE)):
        one = bmesh.new()
        one.from_mesh(mesh)
        layer = one.faces.layers.int["wheel"]
        bmesh.ops.delete(one, geom=[f for f in one.faces if f[layer] != wheel], context="FACES")
        bmesh.ops.translate(one, verts=one.verts, vec=-origin)
        data = bpy.data.meshes.new(name)
        one.to_mesh(data)
        one.free()
        obj = bpy.data.objects.new(name, data)
        obj.location = origin
        bpy.context.scene.collection.objects.link(obj)
        made.append(obj)
    return made


def contact() -> np.ndarray:
    """Quanto cielo vede ogni punto (1 = aperto). La mola si cuoce da sola: gira, e l'ombra del cavalletto girerebbe con lei."""
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 40
    scene.world = bpy.data.worlds.new("contact")
    scene.world.light_settings.distance = 0.22
    scene.render.bake.margin = 6
    scene.render.bake.use_clear = False
    image = bpy.data.images.new("contact", px, px, alpha=False, float_buffer=True)
    image.colorspace_settings.name = "Non-Color"
    target = bpy.data.materials.new("contact")
    target.use_nodes = True
    node = target.node_tree.nodes.new("ShaderNodeTexImage")
    node.image = image
    target.node_tree.nodes.active = node
    body, wheel = pieces_apart()
    bpy.ops.mesh.primitive_plane_add(size=6)
    floor = bpy.context.object
    whole.hide_render = True
    for obj, hidden in ((body, None), (wheel, body)):
        obj.data.materials.append(target)
        if hidden:
            hidden.hide_render = True
        bpy.ops.object.select_all(action="DESELECT")
        obj.select_set(True)
        bpy.context.view_layer.objects.active = obj
        bpy.ops.object.bake(type="AO")
    for obj in (body, wheel, floor):
        bpy.data.objects.remove(obj)
    return pixels_of(image)[..., 0]


owner, at = texels(mesh, px, margin=6)
used = owner >= 0
who = owner[used]
P, N = at[used], np.array([f.normal[:] for f in mesh.polygons], np.float32)[who]
part, piece = kind[who], of("piece")[who]
way = np.array([d.vector[:] for d in mesh.attributes["way"].data], np.float32)[who]
flat = np.empty(len(mesh.loops) * 2, np.float32)
mesh.uv_layers.active.data.foreach_get("uv", flat)   # di nuovo dalla mesh: il riferimento di prima non vale dopo la modalità Edit
flat = flat.reshape(-1, 2)
spread = np.array([abs(sum(flat[a][0] * flat[b][1] - flat[b][0] * flat[a][1] for a, b in zip(f.loop_indices, list(f.loop_indices)[1:] + [f.loop_indices[0]]))) / 2 for f in mesh.polygons])
area = np.array([f.area for f in mesh.polygons])
meter = px * np.sqrt(spread / np.maximum(area, 1e-10))[who]   # punti della texture per metro


def rims() -> np.ndarray:
    """Distanza di ogni punto dagli spigoli vivi: lì legno e ferro si consumano e schiariscono."""
    order = np.argsort(who, kind="stable")
    first = np.searchsorted(who[order], np.arange(len(mesh.polygons) + 1))
    near = np.full(len(who), 1.0, np.float32)
    ed = bmesh.new()
    ed.from_mesh(mesh)
    for e in ed.edges:
        if e.smooth or len(e.link_faces) != 2:
            continue
        a, b = (np.array(v.co[:], np.float32) for v in e.verts)
        d = b - a
        for f in e.link_faces:
            m = order[first[f.index]:first[f.index + 1]]
            u = np.clip((P[m] - a) @ d / max(d @ d, 1e-12), 0, 1)
            near[m] = np.minimum(near[m], np.linalg.norm(P[m] - a - u[:, None] * d, axis=1))
    ed.free()
    return near


def mix(a, b, k: np.ndarray) -> np.ndarray:
    return np.asarray(a, np.float32) * (1 - k[..., None]) + np.asarray(b, np.float32) * k[..., None]


near, sky = rims(), contact()[used]
sky = np.where(piece == 999, np.maximum(sky, 0.72), sky)      # la pelle tocca il bordo del piano: lì la cottura fa una riga nera
color, height = np.zeros((len(P), 3), np.float32), np.zeros(len(P), np.float32)
rough, metal = np.full(len(P), 0.65, np.float32), np.zeros(len(P), np.float32)
chance = np.random.default_rng(3).random(2000).astype(np.float32)       # un numero a caso per pezzo


def timber(m: np.ndarray, dark: tuple, light: tuple, strength: float = 1.0) -> tuple:
    """Legno con la venatura lungo il pezzo: fibre fini, onde larghe, fessure sottili, testa ad anelli. (colore, rilievo)."""
    p, n, w, luck = P[m], N[m], way[m], chance[piece[m]]
    run = (p * w).sum(1, keepdims=True)
    across = p - run * w
    shift = luck[:, None] * 7
    warp = 0.010 * (noise(p + shift, 7, 21, 2) - 0.5)[:, None]
    fiber = noise((across + warp) * 150 + w * run * 7 + shift, 1.0, 1, 2)
    bands = noise((across + warp * 2) * 42 + w * run * 2.2 + shift, 1.0, 2, 2)
    split = noise((across + warp) * 34 + w * run * 1.7 + shift, 1.0, 3, 1)
    crack = (1 - smoothstep(0.006, 0.030, np.abs(split - 0.5))) * smoothstep(0.44, 0.58, noise(p + shift, 9, 4, 2))
    tone = np.clip(0.10 + 0.55 * bands + 0.95 * (fiber - 0.5) + 0.22 * (luck - 0.5) + 0.30 * (noise(p + shift, 5, 5, 3) - 0.5), 0, 1)
    c = mix(dark, light, tone)
    end = np.abs((n * w).sum(1)) > 0.8                       # testa del pezzo: anelli
    heart = np.linalg.norm(across - 0.03 * (luck[:, None] - 0.2), axis=1)
    ring = 0.5 + 0.5 * np.sin(np.linalg.norm(across % 0.16 - 0.08 + warp, axis=1) * 620)
    c = np.where(end[:, None], mix(dark, light, 0.35 + 0.45 * ring) * 1.10, c)
    c = mix(c, np.array(dark, np.float32) * 0.34, 0.85 * crack * ~end * strength)
    return c, (0.0011 * fiber + 0.0012 * bands - 0.0030 * crack * ~end) * strength


def spots(m: np.ndarray, places: list, radius: float) -> np.ndarray:
    """Teste di chiodo dipinte: 1 al centro, 0 sul bordo, negativo fuori."""
    best = np.full(m.sum(), -9.0, np.float32)
    for spot in places:
        best = np.maximum(best, 1 - np.linalg.norm(P[m] - np.array(spot, np.float32), axis=1) / radius)
    return best


def nailed(m: np.ndarray, places: list, radius: float, c: np.ndarray, h: np.ndarray) -> tuple:
    s = spots(m, places, radius)
    c = c * (1 - 0.55 * np.exp(-(np.maximum(-s, 0) / 0.45) ** 2) * (s <= 0))[:, None]                # sporco attorno
    head = smoothstep(-0.06, 0.10, s)
    c = mix(c, mix((0.165, 0.150, 0.128), (0.425, 0.395, 0.345), np.clip(s, 0, 1)), head)
    metal[m] = np.maximum(metal[m], 0.5 * head)
    return c, h + 0.0045 * head * np.sqrt(np.clip(s, 0, 1))


# con la luce del gioco grigi e ferro virano al blu: si dipingono più caldi di come sembrano giusti in Blender
DARK_WOOD, LIGHT_WOOD = (0.158, 0.112, 0.096), (0.330, 0.258, 0.214)
LEAN_IN = np.array(lean.inverted(), np.float32)
for one in np.unique(part):
    m = part == one
    p, n, luck, rim = P[m], N[m], chance[piece[m]], near[m]
    x, y, z = p.T
    worn = noise(p, 22, 31, 3)
    if one in (WOOD, PALE, RED, CREAM):
        c, h = timber(m, *((DARK_WOOD, LIGHT_WOOD) if one != PALE else ((0.350, 0.255, 0.170), (0.560, 0.430, 0.300))))
        r = 0.66 + 0.10 * (noise(p, 30, 32, 2) - 0.5)
        if one in (RED, CREAM):                             # vernice consumata lungo la vena e sui bordi
            bare, wood_h = c * 1.25, h
            local = p @ LEAN_IN[:3, :3].T + LEAN_IN[:3, 3]
            streaks = noise(local * np.array((150, 7, 40), np.float32), 1.0, 33, 3)
            rubbed = streaks + 0.30 * (noise(local, 12, 34, 3) - 0.5) + 0.20 * np.exp(-(rim / 0.010) ** 2) + 0.12 * smoothstep(0.20, 0.29, np.hypot(local[:, 0], local[:, 1]))
            coat = 1 - smoothstep(0.70, 0.76, rubbed)
            hue = ((0.360, 0.088, 0.070), (0.480, 0.140, 0.108)) if one == RED else ((0.500, 0.430, 0.330), (0.660, 0.580, 0.455))
            fresh = mix(*hue, np.clip(0.7 * noise(local, 16, 35, 3) + 0.6 * (streaks - 0.2), 0, 1))
            front = (n @ LEAN_IN[:3, :3].T)[:, 2] > 0.5
            snapped = (np.abs(local[:, 0] + 0.1415) < 0.050) & (local[:, 1] > 0.085)                  # orlo spezzato: legno vivo
            coat = coat * front * np.where(snapped, 1 - np.exp(-(rim / 0.012) ** 2), 1)
            c = np.where((snapped & ~front)[:, None], np.array((0.52, 0.40, 0.28), np.float32), c)
            c = mix(np.where(front[:, None], bare, c), fresh, coat)
            for cx, cy, turn in ((-0.03, -0.16, 0.9), (0.02, 0.19, -0.6), (-0.21, -0.05, 1.2)):        # tagli di lama
                u = (local[:, 0] - cx) * math.cos(turn) + (local[:, 1] - cy) * math.sin(turn)
                v = -(local[:, 0] - cx) * math.sin(turn) + (local[:, 1] - cy) * math.cos(turn)
                gash = (1 - smoothstep(0.0012, 0.0032, np.abs(v))) * (1 - smoothstep(0.035, 0.060, np.abs(u))) * front
                c, h = mix(c, (0.42, 0.31, 0.21), 0.85 * gash), h - 0.003 * gash
            h, r = h + 0.0010 * coat, r - 0.12 * coat
        edge = np.exp(-(rim / 0.0055) ** 2) * (0.35 + 0.65 * smoothstep(0.35, 0.65, worn))
        if one != PALE:
            c = mix(c, (0.420, 0.335, 0.268) if one == WOOD else (0.440, 0.330, 0.240), 0.62 * edge)                                      # spigoli lisi
        else:
            c = c * (1 + 0.16 * edge)[:, None]
        if one == WOOD:
            top = (n[:, 2] > 0.8) & (z > TOP - 0.02) & (x > X0 - 0.05)
            c = np.where(top[:, None], c * 1.10, c)
            for cx, cy, cr, dark in ((0.52, -0.10, 0.075, 0.42), (0.06, 0.10, 0.060, 0.35), (0.68, 0.24, 0.050, 0.45), (0.30, 0.24, 0.045, 0.30)):   # olio e bruciature
                blot = 1 - smoothstep(0.55, 1.0, np.hypot(x - cx, (y - cy) * 1.25) / cr + 0.8 * (noise(p, 28, 41, 3) - 0.5))
                c, r = c * (1 - dark * blot * top)[:, None], r - 0.18 * blot * top
            for i in range(26):                              # graffi di lavoro
                cx, cy, turn, long = X0 + chance[i] * 0.95, -0.32 + chance[i + 40] * 0.64, chance[i + 80] * 3.1, 0.02 + chance[i + 120] * 0.05
                u, v = (x - cx) * math.cos(turn) + (y - cy) * math.sin(turn), -(x - cx) * math.sin(turn) + (y - cy) * math.cos(turn)
                cut = (1 - smoothstep(0.0008, 0.0022, np.abs(v))) * (1 - smoothstep(long * 0.6, long, np.abs(u))) * top
                c, h = mix(c, (0.400, 0.312, 0.250), 0.60 * cut), h - 0.0018 * cut
            c, h = nailed(m, [(bx + dx, by, TOP) for bx in (0.0, 0.70) for dx in (0.0,) for by in (-0.29, -0.16, -0.06, 0.06, 0.16, 0.29)], 0.0115, c, h)
            c, h = nailed(m, [(bx, side * 0.302, bz) for bx in (0.0, 0.70) for side in (-1, 1) for bz in (0.640,)]
                          + [(AXLE.x + s * 0.262, side * 0.094, 0.300) for s in (-1, 1) for side in (-1, 1)], 0.016, c, h)
            damp = (x < -0.22) * (z < 0.36) * smoothstep(0.42, 0.62, noise(p * np.array((1, 1, 0.25), np.float32), 26, 43, 2)) * smoothstep(0.12, 0.30, z)
            c, r = c * (1 - 0.34 * damp)[:, None], r - 0.25 * damp                                   # acqua colata dalla vaschetta
        mud = (1 - smoothstep(0.0, 0.11, z + 0.05 * (noise(p, 20, 44, 2) - 0.5))) * (one == WOOD)
        c = mix(c, (0.155, 0.125, 0.100), 0.70 * mud)
    elif one == STONE:
        fine, broad = noise(p, 210, 51, 2), noise(p, 13, 52, 4)
        c = mix((0.345, 0.300, 0.240), (0.510, 0.456, 0.372), np.clip(0.55 * broad + 0.55 * fine, 0, 1))
        far = np.hypot(x - AXLE.x, z - AXLE.z)
        wheel = (x < -0.17) & (far < 0.36) & (np.abs(y) < 0.08)
        face = np.abs(n[:, 1]) > 0.8
        rings = noise(np.stack([far * 95, np.arctan2(z - AXLE.z, x - AXLE.x) * 0.9, y * 3], 1), 1.0, 53, 2)
        c = c * np.where(wheel & face, 0.84 + 0.32 * rings, 1.0)[:, None]                            # segni di scalpello in tondo
        tread = wheel & ~face & (far > 0.28)
        c = np.where(tread[:, None], mix(c * 0.80, (0.340, 0.262, 0.205), 0.40 * smoothstep(0.50, 0.70, noise(p, 9, 54, 3))), c)   # battistrada bagnato, un velo di ruggine
        wet = wheel & face
        c = c * (1 - 0.22 * wet * smoothstep(0.215, 0.285, far + 0.05 * (broad - 0.5)))[:, None]
        pits = smoothstep(0.66, 0.80, noise(p, 75, 55, 2))
        c = mix(c * (1 - 0.40 * pits)[:, None], (0.600, 0.545, 0.455), 0.60 * np.exp(-(rim / 0.007) ** 2) * smoothstep(0.40, 0.62, worn))
        c = c * (1 - 0.35 * np.exp(-((far - 0.088) / 0.016) ** 2) * wet)[:, None]
        h, r = 0.0016 * broad + 0.0012 * fine - 0.0022 * pits, np.where(tread, 0.42, 0.80 - 0.10 * fine)
    elif one in (IRON, STEEL):
        dents, scale_ = noise(p, 48, 61, 3), noise(p, 130, 62, 2)
        c = mix((0.186, 0.168, 0.142), (0.342, 0.314, 0.270), np.clip(0.60 * dents + 0.45 * scale_, 0, 1)) if one == IRON else mix((0.425, 0.405, 0.370), (0.630, 0.605, 0.555), 0.6 * dents + 0.4 * scale_)
        rust = smoothstep(0.58 if one == IRON else 0.64, 0.78, noise(p, 24, 63, 4) + 0.06 * (1 - sky[m]))
        c = mix(c, mix((0.215, 0.118, 0.078), (0.330, 0.180, 0.110), scale_), (0.55 if one == IRON else 0.65) * rust)
        shine = np.exp(-(rim / 0.0040) ** 2) * (0.30 + 0.70 * smoothstep(0.38, 0.62, worn))
        c = mix(c, (0.550, 0.515, 0.455) if one == IRON else (0.800, 0.775, 0.725), 0.70 * shine)
        h, r = 0.0016 * dents, 0.48 + 0.22 * rust - 0.10 * shine
        metal[m] = (0.50 if one == IRON else 0.60) * (1 - 0.75 * rust)
        if one == IRON:                                     # ribattini sul cerchio dello scudo
            c, h = nailed(m, [(lean @ V((math.cos(math.tau * k / 11) * (R - 0.012), math.sin(math.tau * k / 11) * (R - 0.012), 0.0195)))[:] for k in range(11)], 0.0105, c, h)
    elif one == LEATHER:
        grainy, soft_ = noise(p, 160, 71, 2), noise(p, 9, 72, 4)
        hide = piece[m] == 999
        roll = (z < 0.45)
        base = np.where(hide[:, None], mix((0.500, 0.360, 0.235), (0.690, 0.540, 0.385), soft_),
                        np.where(roll[:, None], mix((0.290, 0.200, 0.140), (0.440, 0.325, 0.232), 0.6 * soft_ + 0.5 * (luck - 0.3)), mix((0.170, 0.100, 0.070), (0.275, 0.172, 0.122), soft_)))
        c = base * (0.90 + 0.20 * grainy)[:, None]
        h, r = 0.0008 * grainy, np.full(len(p), 0.70, np.float32)
        c = c * (1 - 0.42 * np.exp(-(rim / 0.014) ** 2) * hide)[:, None]                             # bordo della pelle più scuro, come in conceria
        track = np.where(y > -0.335, -y, 0.335 + (TOP - z))                                          # quanto si è scesi lungo la pelle
        seam = np.abs(x - 0.246 - 0.006 * np.sin(track * 30))                                        # taglio ricucito
        c, h = mix(c, (0.210, 0.130, 0.085), 0.80 * hide * (1 - smoothstep(0.0016, 0.0034, seam)) * (track > 0.175)), h - 0.0018 * hide * (seam < 0.003) * (track > 0.175)
        stitch = hide * (seam < 0.0125) * (np.abs((track / 0.026) % 1 - 0.5) < 0.14) * (track > 0.255)
        c, h = mix(c, (0.760, 0.690, 0.540), stitch.astype(np.float32)), h + 0.0016 * stitch
        w = way[m]
        run = (p * w).sum(1)
        ends = roll & (np.abs((n * w).sum(1)) > 0.8)                                                 # testa del rotolo: la spirale
        middle = np.where(luck[:, None] >= 0, 0, 0) + np.stack([np.where(x < 0.147, 0.080, 0.202 - 0.02), np.where(x < 0.147, 0.342, 0.324)], 1)
        dx, dz = x - middle[:, 0], z - middle[:, 1]
        coil = (np.hypot(dx, dz) / 0.0135 + np.arctan2(dz, dx) / math.tau) % 1
        c = np.where(ends[:, None], c * (0.42 + 0.78 * smoothstep(0.12, 0.40, np.minimum(coil, 1 - coil)))[:, None], c)
        wrap = ~hide & ~roll                                                                         # impugnatura della spada: giri stretti
        turn = np.abs(((run / 0.0125) % 1) - 0.5) * 2
        c, h = c * np.where(wrap, 0.55 + 0.60 * smoothstep(0.0, 0.45, turn), 1.0)[:, None], h + 0.0016 * wrap * turn
    elif one == THREAD:
        turns = np.abs(((way[m] * p).sum(1) / 0.0052 % 1) - 0.5) * 2
        c = mix((0.430, 0.360, 0.255), (0.700, 0.620, 0.470), np.clip(0.25 + 0.60 * turns + 0.30 * (noise(p, 90, 81, 2) - 0.5), 0, 1))
        h, r = 0.0010 * turns, np.full(len(p), 0.85, np.float32)
    elif one == CLAY:
        c = mix((0.290, 0.170, 0.140), (0.450, 0.285, 0.235), 0.7 * noise(p, 30, 82, 3) + 0.3 * noise(p, 150, 83, 2))
        c = c * (1 + 0.35 * np.exp(-(rim / 0.004) ** 2))[:, None]
        h, r = 0.0010 * noise(p, 60, 84, 2), np.full(len(p), 0.72, np.float32)
    else:                                                    # acqua torbida della vaschetta
        c = mix((0.070, 0.088, 0.088), (0.130, 0.150, 0.145), noise(p, 16, 85, 3))
        h, r = 0.0024 * noise(p, 34, 86, 2), np.full(len(p), 0.12, np.float32)
    light = smoothstep(0.02, 0.85, sky[m])
    color[m], height[m] = c * (0.34 + 0.66 * light)[:, None], h
    rough[m] = r + 0.10 * (1 - light)

full = np.zeros((px, px), np.float32)
full[used] = height
scale = np.zeros((px, px), np.float32)
scale[used] = meter
inside = used.copy()
for step, axis in ((1, 0), (-1, 0), (1, 1), (-1, 1)):
    inside &= np.roll(owner, step, axis) == owner
slope = [(np.roll(full, -1, a) - np.roll(full, 1, a)) / 2 * scale * inside for a in (1, 0)]
normal = np.dstack([-np.clip(slope[0], -1.0, 1.0), -np.clip(slope[1], -1.0, 1.0), np.ones((px, px))])


def sheet(values: np.ndarray, empty: tuple) -> np.ndarray:
    data = np.tile(np.array(empty, np.float32), (px, px, 1))
    data[used] = values
    return data.reshape(size, 2, size, 2, 3).mean((1, 3))      # metà lato: bordi e venature puliti


normal = normal.reshape(size, 2, size, 2, 3).mean((1, 3))
normal = normal / np.linalg.norm(normal, axis=2, keepdims=True) * 0.5 + 0.5
mat = bpy.data.materials.new("build_mending_bench")
mat.use_nodes = True
mat.use_backface_culling = True
tree = mat.node_tree
shader = next(n for n in tree.nodes if n.type == "BSDF_PRINCIPLED")


def picture(name: str, data: np.ndarray, space: str) -> bpy.types.Node:
    image = bpy.data.images.new(name, size, size, alpha=False)
    image.colorspace_settings.name = space
    store(image, np.dstack([data, np.ones((size, size))]))
    node = tree.nodes.new("ShaderNodeTexImage")
    node.image = image
    return node


tree.links.new(picture("bench_color", sheet(color, (0.17, 0.125, 0.105)), "sRGB").outputs["Color"], shader.inputs["Base Color"])
parted = tree.nodes.new("ShaderNodeSeparateColor")
tree.links.new(picture("bench_orm", sheet(np.stack([np.ones(len(P)), np.clip(rough, 0.08, 1), metal], 1), (1, 0.7, 0)), "Non-Color").outputs["Color"], parted.inputs[0])
tree.links.new(parted.outputs[1], shader.inputs["Roughness"])
tree.links.new(parted.outputs[2], shader.inputs["Metallic"])
bump = tree.nodes.new("ShaderNodeNormalMap")
tree.links.new(picture("bench_normal", normal, "Non-Color").outputs["Color"], bump.inputs["Color"])
tree.links.new(bump.outputs["Normal"], shader.inputs["Normal"])

made = pieces_apart()
for obj in made:
    obj.data.materials.append(mat)
    for name in ("part", "round", "piece", "wheel", "way"):
        obj.data.attributes.remove(obj.data.attributes[name])
bpy.data.objects.remove(whole)
bpy.context.view_layer.update()
points = [o.matrix_world @ v.co for o in made for v in o.data.vertices]
box_size = [(min(q[i] for q in points), max(q[i] for q in points)) for i in range(3)]
print("TRIS", counts)
print("STATS tris=%d misure %s tex=%d pieno=%.0f%% punti_per_metro=%.0f" % (sum(counts.values()), " ".join("%.3f..%.3f" % s for s in box_size), size, 100 * spread.sum(), np.median(meter) / 2))
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_yup=True, export_image_format="JPEG", export_image_quality=88)
