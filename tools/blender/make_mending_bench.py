"""Banco delle riparazioni: modello da gioco fatto da script, senza crediti. Per ora la sola forma (il colore dopo l'ok).

Uso (Blender headless):
  blender --background --factory-startup --python tools/blender/make_mending_bench.py -- <out.glb>

Due oggetti: `Body` (tavolo, cavalletto, vaschetta, roba sul piano, scudo) e `Wheel` (mola, mozzo, asse, manovella), con
l'origine sull'asse: in Godot gira con `rotation.z`. Assi di Blender: davanti = -Y, metri, poggiato a terra e centrato.
Ogni faccia porta il numero del suo materiale nell'attributo `part`. Stampa "STATS".
"""
import math
import random
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

out = sys.argv[sys.argv.index("--") + 1]
random.seed(5)
WOOD, PALE, STONE, IRON, STEEL, LEATHER, PAINT, WATER, THREAD = range(9)
AXLE = Vector((-0.515, 0.0, 0.545))                          # centro della mola
TOP = 0.80                                                  # quota del piano
V = Vector

bpy.ops.wm.read_factory_settings(use_empty=True)
bm = bmesh.new()
tag = bm.faces.layers.int.new("part")
soft = bm.faces.layers.int.new("round")
counts: dict = {}


def skin(rings: list, part: int, caps: bool = True, gentle: bool = False) -> list:
    """Pelle fra anelli di punti con lo stesso numero di lati."""
    rows = [[bm.verts.new(p) for p in ring] for ring in rings]
    new = [bm.faces.new((a[k], a[(k + 1) % len(a)], b[(k + 1) % len(a)], b[k])) for a, b in zip(rows, rows[1:]) for k in range(len(a))]
    if caps:
        new += [bm.faces.new(rows[0]), bm.faces.new(rows[-1])]
    bmesh.ops.recalc_face_normals(bm, faces=new)
    for f in new:
        f[tag] = part
        f[soft] = int(gentle and len(f.verts) == 4)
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
    skin([ring(low, 0), ring(high - inset, 0), ring(high, inset)] if inset else [ring(low, 0), ring(high, 0)], part)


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
skin([box(half - 0.028, deep - 0.010, low), box(half, deep, high), box(half - wall, deep - wall, high), box(half - wall - 0.006, deep - wall - 0.002, high - 0.030)], WOOD, caps=False)
water = bm.faces.new([bm.verts.new(p) for p in box(half - wall - 0.006, deep - wall - 0.002, high - 0.030)])
water[tag] = WATER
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
wave = ((0.030, 0.012, 0.0, 0.016, 0.040), (0.008, 0, 0, 0, 0.006), (0, 0, 0, 0, 0), (0, 0, 0, 0, 0), (0.004, 0.0, 0.004, 0, 0.0), (0.050, 0.010, -0.012, 0.022, 0.062))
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
    f[tag], f[soft] = LEATHER, 1
bmesh.ops.recalc_face_normals(bm, faces=hide)
if hide[0].normal.z < 0:
    bmesh.ops.reverse_faces(bm, faces=hide)
bmesh.ops.delete(bm, geom=[v for row in sheets[1] for v in row if not v.link_faces], context="VERTS")
turned(V((0.385, -0.215, TOP + 0.002)), UP, ((0.0, 0.034), (0.010, 0.034), (0.010, 0.022), (0.030, 0.027), (0.050, 0.022), (0.050, 0.034), (0.060, 0.034)), 9, THREAD)   # rocchetto di filo
tube([V((0.200, -0.215, TOP + 0.016)), V((0.262, -0.200, TOP + 0.028))], [0.0125, 0.0100], 6, PALE)      # punteruolo piantato nella pelle
tube([V((0.200, -0.215, TOP + 0.016)), V((0.145, -0.228, TOP + 0.010))], [0.0045, 0.0010], 4, STEEL)
beam(V((0.012, -0.165, TOP + 0.017)), V((-0.080, -0.275, TOP + 0.017)), 0.052, 0.030, STONE, 0.006)         # cote
turned(V((0.735, -0.215, TOP + 0.002)), UP, ((0.0, 0.032), (0.030, 0.043), (0.066, 0.036), (0.072, 0.040), (0.072, 0.031), (0.050, 0.030)), 10, LEATHER)      # tazza coi chiodi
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
    slab(under + over, -0.010, 0.012 + (0.006 if i == 4 else 0.0), PALE if i == 4 else PAINT, lean)
N = 22
around = [[lean @ V((math.cos(math.tau * k / N) * r, math.sin(math.tau * k / N) * r, z)) for k in range(N)] for r, z in ((R - 0.032, 0.012), (R - 0.028, 0.021), (R + 0.004, 0.018), (R + 0.004, -0.014), (R - 0.026, -0.014))]
skin(around, IRON, caps=False)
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
skin([circle(-0.250, -wide + 0.006), circle(-0.024, -wide), circle(-0.004, -wide + 0.014), circle(-0.011, 0.0), circle(-0.002, wide - 0.012), circle(-0.022, wide), circle(-0.250, wide - 0.006)], STONE, caps=False, gentle=True)
hub = 0.088
skin([[AXLE + V((x * hub, y, z * hub)) for x, z in ((1, 0.35), (0.35, 1), (-0.35, 1), (-1, 0.35), (-1, -0.35), (-0.35, -1), (0.35, -1), (1, -0.35))] for y in (-0.078, 0.078)], WOOD)      # mozzo di legno
turned(AXLE + V((0, -0.236, 0)), AY, ((0.0, 0.019), (0.420, 0.019)), 8, IRON)
arm = AXLE + V((0, -0.222, 0))
reach = V((math.cos(math.radians(24)), 0, math.sin(math.radians(24)))) * 0.165
beam(arm - reach * 0.14, arm + reach, 0.036, 0.018, IRON, 0.005, up=AY, rough=0.0, end=0.85)
turned(arm + reach * 0.95 + V((0, 0.006, 0)), -AY, ((0.0, 0.010), (0.022, 0.010), (0.022, 0.018), (0.070, 0.023), (0.118, 0.017)), 8, PALE)
section("mola")

faces = bm.faces[:]
bm.normal_update()
for f in faces:
    f.smooth = True
for e in bm.edges:
    gentle = all(f[soft] for f in e.link_faces)
    e.smooth = len(e.link_faces) == 2 and e.calc_face_angle() < math.radians(50 if gentle else 24)


def finish(name: str, keep: range, origin: Vector) -> bpy.types.Object:
    part = bm.copy()
    part.faces.ensure_lookup_table()
    bmesh.ops.delete(part, geom=[f for f in part.faces if f.index not in keep], context="FACES")
    bmesh.ops.translate(part, verts=part.verts, vec=-origin)
    bmesh.ops.triangulate(part, faces=[f for f in part.faces if len(f.verts) > 4])
    mesh = bpy.data.meshes.new(name)
    for f in part.faces:
        f.material_index = f[part.faces.layers.int["part"]]
    part.to_mesh(mesh)
    for paint in grey:
        mesh.materials.append(paint)
    part.free()
    obj = bpy.data.objects.new(name, mesh)
    obj.location = origin
    bpy.context.scene.collection.objects.link(obj)
    return obj


for v in bm.verts:
    v.co.z = max(v.co.z, 0.0)
bm.faces.index_update()
# finché non c'è la texture: un grigio per materiale, per leggere la forma
CLAY = (0.20, 0.50, 0.42, 0.10, 0.62, 0.30, 0.36, 0.06, 0.68)
grey = []
for i, tone in enumerate(CLAY):
    paint = bpy.data.materials.new(f"clay_{i}")
    paint.use_nodes = True
    next(n for n in paint.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"].default_value = (tone, tone, tone, 1)
    grey.append(paint)
made = [finish("Body", range(body_faces), V()), finish("Wheel", range(body_faces, len(bm.faces)), AXLE)]
bpy.context.view_layer.update()
points = [o.matrix_world @ v.co for o in made for v in o.data.vertices]
size = [(min(p[i] for p in points), max(p[i] for p in points)) for i in range(3)]
print("TRIS", counts)
print("STATS tris=%d misure %s" % (sum(counts.values()), " ".join("%.3f..%.3f" % s for s in size)))
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_yup=True)
