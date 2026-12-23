# Quello che resta di un non morto sbriciolato (docs/world.md → «Come finiscono i nemici»): gabbia toracica, teschio, ossa lunghe, stracci
# e cenere. Tutto da script: una mesh sola, colori nei vertici (con l'ombra delle parti vicine già dentro), nessuna texture.
#   blender.exe --background --python tools/blender/make_draugr_remains.py -- <uscita.glb>
import bpy, sys, math, random
from mathutils import Vector, Matrix, Euler, noise
from mathutils.bvhtree import BVHTree

out = sys.argv[-1]
random.seed(4)
bpy.ops.wm.read_factory_settings(use_empty=True)

BONE = (0.60, 0.53, 0.40)
OLD = (0.42, 0.35, 0.25)
DARK = (0.07, 0.06, 0.05)
RAG = (0.27, 0.19, 0.14)
LINEN = (0.38, 0.34, 0.27)
ASH = (0.36, 0.34, 0.31)

verts, faces, paint = [], [], []


def add(vs, fs, colors, m=Matrix.Identity(4)):
    n = len(verts)
    verts.extend(m @ Vector(v) for v in vs)
    faces.extend([tuple(i + n for i in f) for f in fs])
    paint.extend(colors)


def mix(a, b, t):
    return tuple(a[i] + (b[i] - a[i]) * t for i in range(3))


def tube(points, radii, sides=5, m=Matrix.Identity(4), color=BONE, tip=OLD):
    pts = [Vector(p) for p in points]
    vs, fs, cs = [], [], []
    side = None
    for i, p in enumerate(pts):
        d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        side = (d.orthogonal() if side is None else side - d * side.dot(d)).normalized()
        up = d.cross(side)
        for k in range(sides):
            a = math.tau * k / sides
            vs.append(p + (side * math.cos(a) + up * math.sin(a)) * radii[i])
            cs.append(mix(color, tip, 0.8 if i in (0, len(pts) - 1) else random.uniform(0.0, 0.35)))
    for i in range(len(pts) - 1):
        for k in range(sides):
            a, b = i * sides + k, i * sides + (k + 1) % sides
            fs.append((a, b, b + sides, a + sides))
    fs.append(tuple(range(sides - 1, -1, -1)))
    fs.append(tuple(range(len(vs) - sides, len(vs))))
    add(vs, fs, cs, m)


def turn(x, y, z):
    return Euler([math.radians(a) for a in (x, y, z)]).to_matrix().to_4x4()


# --- gabbia toracica: spina a terra, coste che salgono e si chiudono; qualcuna spezzata
def ribcage(m):
    long = 0.44
    tube([(0.012 * math.sin(i * 1.3), -long * 0.62 + long * 1.35 * i / 9, 0.03 + 0.012 * math.sin(i * 0.7)) for i in range(10)],
         [0.024 if i % 2 else 0.017 for i in range(10)], 6, m)
    for i in range(7):
        t = i / 6
        y = -long / 2 + long * t
        full = math.sin(math.pi * (0.22 + 0.62 * t))
        w, h = 0.175 * full, 0.115 * full + 0.03
        for s in (-1, 1):
            end = random.choice((0.5, 0.72, 0.95, 1.0, 1.0)) if s > 0 else random.choice((0.8, 1.0, 1.0))
            pts, rs = [], []
            for k in range(7):
                a = math.radians(-82 + 150 * end * k / 6)
                pts.append((s * w * math.cos(a), y - 0.07 * k / 6, 0.03 + h * (1 + math.sin(a))))
                rs.append(0.0135 * (1.0 - 0.35 * k / 6))
            tube(pts, rs, 4, m)


# --- osso lungo: canna sottile, capi grossi
def long_bone(length, m, thick=0.019, broken=False):
    prof = [(0.0, 1.25), (0.05, 1.75), (0.14, 1.05), (0.5, 0.8), (0.86, 1.0), (0.95, 1.6), (1.0, 1.1)]
    if broken:
        prof = prof[:4] + [(0.62, 0.75), (0.7, 0.3)]
    tube([(0.012 * math.sin(math.pi * p), length * (p - 0.5), thick * 1.5) for p, _ in prof], [thick * r for _, r in prof], 6, m)


# --- teschio: cranio, faccia e mandibola fusi, orbite e naso scavati
def skull(m):
    parts = []

    def ball(at, size, turnx=0):
        bpy.ops.mesh.primitive_uv_sphere_add(segments=20, ring_count=12, radius=1.0)
        o = bpy.context.object
        o.data.transform(Matrix.Translation(at) @ turn(turnx, 0, 0) @ Matrix.Diagonal((*size, 1)))
        parts.append(o)

    ball((0, 0.02, 0.105), (0.078, 0.098, 0.082))
    ball((0, -0.05, 0.05), (0.052, 0.045, 0.055))
    ball((0, -0.045, 0.012), (0.05, 0.05, 0.022))
    for s in (-1, 1):
        ball((s * 0.052, -0.052, 0.062), (0.022, 0.03, 0.018))
        ball((s * 0.032, -0.068, 0.103), (0.034, 0.02, 0.014))
    bpy.ops.object.select_all(action='DESELECT')
    for o in parts:
        o.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()
    head = bpy.context.object
    r = head.modifiers.new("r", 'REMESH')
    r.mode, r.voxel_size = 'VOXEL', 0.007
    bpy.ops.object.modifier_apply(modifier="r")
    holes = [(Vector((s * 0.031, -0.092, 0.078)), 0.0235) for s in (-1, 1)] + [(Vector((0, -0.102, 0.048)), 0.0125)]
    for v in head.data.vertices:
        for c, r in holes:
            d = v.co - c
            if d.length < r * 1.25:
                v.co.y += 0.034 * (1 - (d.length / (r * 1.25)) ** 2)
    d = head.modifiers.new("d", 'DECIMATE')
    d.ratio = 420 / (2 * len(head.data.polygons))
    bpy.ops.object.modifier_apply(modifier="d")
    cs = []
    for v in head.data.vertices:
        near = min((v.co - c - Vector((0, 0.02, 0))).length / r for c, r in holes)
        teeth = 0.55 if v.co.y < -0.075 and 0.018 < v.co.z < 0.03 else 0.0
        cs.append(mix(DARK, mix(BONE, OLD, max(teeth, random.uniform(0, 0.25))), max(0.0, min(1.0, (near - 0.95) * 3.5))))
    add([v.co.copy() for v in head.data.vertices], [tuple(f.vertices) for f in head.data.polygons], cs, m)
    bpy.data.objects.remove(head)


# --- straccio: un telo spiegazzato coi bordi strappati
def rag(cx, cy, w, l, spin, color, seed, lift=0.0):
    nx, ny = 9, 8
    m = Matrix.Translation((cx, cy, 0)) @ turn(0, 0, spin)
    vs, cs = [], []
    for j in range(ny):
        for i in range(nx):
            u, v = i / (nx - 1) - 0.5, j / (ny - 1) - 0.5
            torn = noise.noise(Vector((u * 9, v * 9, seed))) * 0.09
            x, y = u * w * (1 + torn), v * l * (1 + torn * 1.4)
            fold = noise.noise(Vector((u * 4.0, v * 2.2, seed + 9)))
            edge = max(abs(u), abs(v)) * 2
            z = 0.018 + lift * (1 - edge) + 0.055 * abs(fold) * (1 - 0.6 * edge) - 0.012 * max(edge - 0.75, 0) * 4
            vs.append((x, y, z))
            cs.append(mix(color, DARK, 0.45 * (1 - min(1.0, abs(fold) * 3.0))))
    fs = [(j * nx + i, j * nx + i + 1, (j + 1) * nx + i + 1, (j + 1) * nx + i) for j in range(ny - 1) for i in range(nx - 1)
          if not (i in (0, nx - 2) and random.random() < 0.35) and not (j in (0, ny - 2) and random.random() < 0.3)]
    add(vs, fs, cs, m)


# --- cenere: un velo basso che verso il bordo sfuma (alfa nei vertici, un materiale suo)
def ash(radius, height):
    rings, sides = 6, 20
    vs, cs, fs = [(0, 0, height)], [(*ASH, 0.9)], []
    for r in range(1, rings + 1):
        for k in range(sides):
            a = math.tau * k / sides
            far = radius * r / rings * (1 + 0.28 * noise.noise(Vector((math.cos(a) * 1.4, math.sin(a) * 1.4, 3.0))))
            z = height * (1 - (r / rings) ** 1.6) + 0.012
            vs.append((far * math.cos(a), far * math.sin(a), z))
            cs.append((*mix(ASH, DARK, 0.3 * random.random()), 0.9 * (1 - (r / rings) ** 1.5) * random.uniform(0.7, 1.0)))
    for k in range(sides):
        fs.append((0, 1 + k, 1 + (k + 1) % sides))
        for r in range(rings - 1):
            a, b = 1 + r * sides + k, 1 + r * sides + (k + 1) % sides
            fs.append((a, a + sides, b + sides, b))
    return vs, fs, cs


rag(0.1, 0.12, 0.72, 0.6, 28, RAG, 1.0, 0.05)
rag(-0.24, 0.22, 0.3, 0.42, -40, LINEN, 5.0)
ribcage(Matrix.Translation((0.0, 0.06, 0.04)) @ turn(0, 16, 24))
skull(Matrix.Translation((-0.22, -0.3, 0.012)) @ turn(-28, 8, -24))
long_bone(0.44, Matrix.Translation((0.3, -0.16, 0.035)) @ turn(4, 0, 58), 0.021)
long_bone(0.4, Matrix.Translation((0.12, -0.33, 0.03)) @ turn(0, 0, -72))
long_bone(0.36, Matrix.Translation((-0.4, 0.02, 0.03)) @ turn(-5, 0, 16))
long_bone(0.34, Matrix.Translation((0.36, 0.3, 0.05)) @ turn(7, 0, -30), 0.017)
long_bone(0.38, Matrix.Translation((-0.1, 0.42, 0.03)) @ turn(0, 0, 98), 0.018, True)

mesh = bpy.data.meshes.new("Remains")
mesh.from_pydata(verts, [], faces)
mesh.update()
obj = bpy.data.objects.new("Remains", mesh)
bpy.context.scene.collection.objects.link(obj)

# ombra delle parti vicine, nei colori
tree = BVHTree.FromPolygons([v.co for v in mesh.vertices], [tuple(p.vertices) for p in mesh.polygons])
layer = mesh.color_attributes.new("Color", 'FLOAT_COLOR', 'POINT')
rays = []
while len(rays) < 48:
    d = Vector((random.uniform(-1, 1), random.uniform(-1, 1), random.uniform(0.05, 1)))
    if 0.1 < d.length < 1:
        rays.append(d.normalized())
for i, v in enumerate(mesh.vertices):
    up = v.normal if v.normal.z > -0.2 else -v.normal
    free = [d for d in rays if d.dot(up) > -0.1]
    hit = sum(1 for d in free if tree.ray_cast(v.co + up * 0.006 + d * 0.004, d, 0.35)[0]) / max(len(free), 1)
    low = min(1.0, 0.6 + max(v.co.z, 0) * 5)
    c = [((x / 12.92) if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4) * (1 - 0.72 * hit) * low for x in paint[i]]
    layer.data[i].color = (*c, 1)
mesh.materials.append(bpy.data.materials.new("remains"))
vs, fs, cs = ash(0.62, 0.045)
dust = bpy.data.meshes.new("Ash")
dust.from_pydata(vs, [], fs)
veil = dust.color_attributes.new("Color", 'FLOAT_COLOR', 'POINT')
for i, c in enumerate(cs):
    veil.data[i].color = (*[x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c[:3]], c[3])
dust.materials.append(bpy.data.materials.new("ash"))
pile = bpy.data.objects.new("Ash", dust)
bpy.context.scene.collection.objects.link(pile)
for p in dust.polygons:
    p.use_smooth = True
for p in mesh.polygons:
    p.use_smooth = True
bpy.ops.object.select_all(action='DESELECT')
obj.select_set(True)
bpy.context.view_layer.objects.active = obj
t = obj.modifiers.new("t", 'TRIANGULATE')
bpy.ops.object.modifier_apply(modifier="t")
print("RESTI", len(mesh.polygons), "tris", [round(d, 2) for d in obj.dimensions], "cenere", len(dust.polygons))
pile.select_set(True)
bpy.ops.export_scene.gltf(filepath=out, use_selection=True, export_format='GLB', export_apply=True, export_animations=False,
                          export_vertex_color='ACTIVE', export_all_vertex_colors=False)
