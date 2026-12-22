"""Zaino perduto: il sacco grande del carro rovesciato (ruin_cart), messo in piedi, con cinghie e una coperta arrotolata.

Uso (Blender headless):
  blender --background --factory-startup --python tools/blender/make_sack.py -- <ruin_cart.glb> <out.glb> <cloth_albedo.png> <cloth_normal.png>

Del carro si usa solo la forma (nell'atlante il sacco è una macchia di pochi pixel). La texture è una tela ripetibile
fatta qui (256 px); i colori di tela, cuoio e lana sono nei vertici, con ombre calcolate dai raggi.
Nodo `Sack`, fronte verso -Y (= +Z in Godot), schiena piatta dietro, origine al centro della base. Stampa "STATS".
"""
import math
import os
import random
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

SCALE = 0.57
CUT = 0.43                    # il sacco grande finisce qui (y nel carro); più avanti ce n'è uno piccolo aperto
BED = 0.985                   # quota del pianale
FACES = 0.6                   # quota di triangoli tenuta
TILE = 0.32                   # m di tela per ripetizione
STRAP = 0.042                 # larghezza delle cinghie
LEAN = (math.radians(-7), math.radians(4))
CLOTH, LEATHER = (0.50, 0.37, 0.215), (0.082, 0.040, 0.022)     # lineari, moltiplicano la tela
CORD = (0.20, 0.125, 0.065)
WOOL, STRIPE = (0.235, 0.040, 0.030), (0.46, 0.30, 0.12)

cart, out, albedo_path, normal_path = sys.argv[sys.argv.index("--") + 1:][:4]
random.seed(5)
np.random.seed(5)
bpy.ops.wm.read_factory_settings(use_empty=True)


# --- Tela ripetibile ---------------------------------------------------------------------------------------------
N, THREAD = 256, 8
rows, cols = np.mgrid[0:N, 0:N]
i, j = cols // THREAD, rows // THREAD
over = (i + j) % 2 == 0
warp = np.sin(np.pi * (cols % THREAD + 0.5) / THREAD) * (0.75 + 0.25 * np.sin(np.pi * (rows % THREAD + 0.5) / THREAD))
weft = np.sin(np.pi * (rows % THREAD + 0.5) / THREAD) * (0.75 + 0.25 * np.sin(np.pi * (cols % THREAD + 0.5) / THREAD))
height = np.where(over, warp, weft)
count = N // THREAD
tone = np.where(over, np.random.uniform(-1, 1, count)[i], np.random.uniform(-1, 1, count)[j])
wave = np.fft.fft2(np.random.randn(N, N))
freq = np.hypot(np.fft.fftfreq(N)[:, None], np.fft.fftfreq(N)[None]) * N
blur = np.real(np.fft.ifft2(wave * np.exp(-((freq - 3) / 2.5) ** 2)))
blur /= np.abs(blur).max()
shade = np.clip(0.60 + 0.30 * height + 0.06 * tone + 0.10 * blur, 0, 1)
gx, gy = np.roll(height, -1, 1) - np.roll(height, 1, 1), np.roll(height, -1, 0) - np.roll(height, 1, 0)
length = np.sqrt((gx * 0.7) ** 2 + (gy * 0.7) ** 2 + 1)
bumps = np.dstack([0.5 - 0.35 * gx / length, 0.5 - 0.35 * gy / length, 0.5 + 0.5 / length])
for path, data in ((albedo_path, np.dstack([shade, shade * 0.985, shade * 0.96])), (normal_path, bumps)):
    image = bpy.data.images.new(os.path.basename(path), N, N)
    image.pixels.foreach_set(np.dstack([data, np.ones((N, N))]).astype(np.float32).ravel())
    image.filepath_raw, image.file_format = path, "PNG"
    image.save()
    bpy.data.images.remove(image)

# --- Sacco: facce color tela del carro, gruppo più grande ---------------------------------------------------------
bpy.ops.import_scene.gltf(filepath=cart)
source = next(o for o in bpy.data.objects if o.type == "MESH")
source.data.transform(source.matrix_world)
shader = next(n for n in source.data.materials[0].node_tree.nodes if n.type == "BSDF_PRINCIPLED")
picture = shader.inputs["Base Color"].links[0].from_node.image
wide, tall = picture.size
pixels = np.array(picture.pixels[:], dtype=np.float32).reshape(tall, wide, 4)
bm = bmesh.new()
bm.from_mesh(source.data)
bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-4)
uv = bm.loops.layers.uv.active


def is_cloth(face: bmesh.types.BMFace) -> bool:
    corners = [loop[uv].uv for loop in face.loops]
    middle = sum(corners, Vector((0, 0))) / len(corners)
    spots = [middle] + [(c + middle) / 2 for c in corners]
    r, _, b = np.mean([pixels[int(p.y % 1 * tall) % tall, int(p.x % 1 * wide) % wide, :3] for p in spots], axis=0)
    at = face.calc_center_median()
    return r > 0.16 and r - b > 0.035 and at.z > 0.69 and abs(at.x) < 0.75


cloth, best = {f for f in bm.faces if is_cloth(f)}, set()
left = set(cloth)
while left:
    stack = [left.pop()]
    group = set(stack)
    while stack:
        for edge in stack.pop().edges:
            for other in edge.link_faces:
                if other in left:
                    left.discard(other)
                    group.add(other)
                    stack.append(other)
    best = max(best, group, key=len)
bmesh.ops.delete(bm, geom=[f for f in bm.faces if f not in best], context="FACES")


def close() -> None:
    bmesh.ops.holes_fill(bm, edges=[e for e in bm.edges if e.is_boundary], sides=0)
    bmesh.ops.triangulate(bm, faces=bm.faces[:])


for vert in bm.verts:           # dove toccava il pianale: bordo portato in piano e chiuso, sarà la schiena
    if vert.is_boundary:
        vert.co.z = BED
close()
bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, CUT, 0), plane_no=(0, -1, 0), clear_outer=True)
close()                         # il taglio, sarà la base
# in piedi: il collo (y nel carro) va in alto, il lato che poggiava sul pianale diventa la schiena
bm.transform(Matrix.Scale(SCALE, 4) @ Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1))))
points = np.array([v.co[:] for v in bm.verts])
bm.transform(Matrix.Translation((-(points[:, 0].min() + points[:, 0].max()) / 2, -(points[:, 1].min() + points[:, 1].max()) / 2, -points[:, 2].min())))
bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
bpy.data.batch_remove(list(bpy.data.objects))
body = bpy.data.objects.new("Body", bpy.data.meshes.new("Body"))
bpy.context.scene.collection.objects.link(body)
bm.to_mesh(body.data)
bm.free()
less = body.modifiers.new("less", "DECIMATE")
less.ratio = FACES
bm = bmesh.new()
bm.from_object(body, bpy.context.evaluated_depsgraph_get())
bm.normal_update()
top = max(v.co.z for v in bm.verts)
tree = BVHTree.FromBMesh(bm)
print(f"BODY facce={len(bm.faces)} alto={top:.2f} largo={max(v.co.x for v in bm.verts) * 2:.2f}")

final = bmesh.new()
color = final.loops.layers.float_color.new("Col")
uv = final.loops.layers.uv.new("UVMap")


def add(faces: list, paint) -> None:
    """Aggiunge facce (liste di punti) con il colore dato da paint(punto)."""
    made = {}
    for corners in faces:
        verts = []
        for p in corners:
            key = tuple(round(c, 5) for c in p)
            if key not in made:
                made[key] = final.verts.new(p)
            if made[key] not in verts:
                verts.append(made[key])
        if len(verts) < 3 or final.faces.get(verts):
            continue
        face = final.faces.new(verts)
        face.smooth = True
        for loop in face.loops:
            loop[color] = (*paint(loop.vert.co), 1.0)


neck = top - 0.085
add([[v.co.copy() for v in f.verts] for f in bm.faces], lambda p: CORD if neck - 0.012 < p.z < neck + 0.035 and p.xy.length < 0.09 else CLOTH)


def strap(plane: Vector, at: float, keep) -> None:
    """Striscia di superficie tra due piani paralleli, sollevata di pochi millimetri e coi bordi chiusi."""
    strip = bm.copy()
    for sign in (1, -1):
        bmesh.ops.bisect_plane(strip, geom=strip.verts[:] + strip.edges[:] + strip.faces[:], plane_co=plane * (at + sign * STRAP / 2),
                               plane_no=plane * sign, clear_outer=True)
    bmesh.ops.delete(strip, geom=[f for f in strip.faces if not keep(f.calc_center_median())], context="FACES")
    strip.normal_update()
    lift = {v: v.co + v.normal * 0.010 for v in strip.verts}
    sheets = [[lift[v] for v in f.verts] for f in strip.faces]
    sheets += [[lift[e.verts[0]], lift[e.verts[1]], e.verts[1].co - e.verts[1].normal * 0.004, e.verts[0].co - e.verts[0].normal * 0.004]
               for e in strip.edges if e.is_boundary]
    add(sheets, lambda p: LEATHER)
    strip.free()


for x in (-0.105, 0.115):
    strap(Vector((1, 0, 0)), x, lambda p: p.z > 0.03)
strap(Vector((0, 0, 1)), 0.17, lambda p: True)

# --- Coperta arrotolata, di traverso dietro il collo ---------------------------------------------------------------
hit = tree.ray_cast(Vector((0.0, 0.055, 2.0)), Vector((0, 0, -1)))[0]
RADIUS, HALF = 0.068, 0.235
axis_y, axis_z = 0.06, (hit.z if hit else top - 0.1) + RADIUS * 0.72
bands = (-1.0, -0.96, -0.80, -0.72, -0.64, 0.0, 0.64, 0.72, 0.80, 0.96, 1.0)
tint = lambda p: STRIPE if 0.69 < abs(p.x) / HALF < 0.83 and (p.yz - Vector((axis_y, axis_z))).length > RADIUS * 0.8 else WOOL
rings = []
for t in bands:
    r = RADIUS * (0.86 if abs(t) == 1 else 1.0) * random.uniform(0.96, 1.05)
    rings.append([Vector((t * HALF, axis_y + r * math.cos(a), axis_z + r * math.sin(a))) for a in [2 * math.pi * k / 10 for k in range(10)]])
roll = [[rings[n][k], rings[n][(k + 1) % 10], rings[n + 1][(k + 1) % 10], rings[n + 1][k]] for n in range(len(rings) - 1) for k in range(10)]
for ring, sign in ((rings[0], 1), (rings[-1], -1)):
    middle = sum(ring, Vector()) / 10 + Vector((sign * 0.012, 0, 0))
    roll += [[ring[k], ring[(k + 1) % 10], middle] for k in range(10)]
add(roll, tint)
for x in (-0.105, 0.115):       # le due cinghie che la tengono
    loops = [[Vector((x + s * STRAP / 2, axis_y + (RADIUS + 0.007) * math.cos(a), axis_z + (RADIUS + 0.007) * math.sin(a)))
              for a in [2 * math.pi * k / 10 for k in range(10)]] for s in (-1, 1)]
    add([[loops[0][k], loops[0][(k + 1) % 10], loops[1][(k + 1) % 10], loops[1][k]] for k in range(10)], lambda p: LEATHER)
bm.free()

# --- Ombre, tela, posa ---------------------------------------------------------------------------------------------
bmesh.ops.recalc_face_normals(final, faces=final.faces[:])
bmesh.ops.triangulate(final, faces=final.faces[:])
final.normal_update()
tree = BVHTree.FromBMesh(final)
rays = []
while len(rays) < 40:
    d = Vector((random.gauss(0, 1), random.gauss(0, 1), random.gauss(0, 1))).normalized()
    rays.append(d)
for vert in final.verts:
    seen = total = 0.0
    for d in rays:
        weight = d.dot(vert.normal)
        if weight <= 0.05:
            continue
        total += weight
        start = vert.co + vert.normal * 0.004 + d * 0.004
        ground = d.z < 0 and start.z / -d.z < 0.35
        if not ground and tree.ray_cast(start, d, 0.22)[0] is None:
            seen += weight
    light = 0.42 + 0.58 * (seen / total if total else 1.0)
    dirt = min(1.0, 0.72 + vert.co.z * 2.2)        # il fondo è più sporco
    for loop in vert.link_loops:
        c = loop[color]
        loop[color] = (c[0] * light * dirt, c[1] * light * dirt, c[2] * light * dirt * (0.9 + 0.1 * dirt), 1.0)
for face in final.faces:
    main = max(range(3), key=lambda k: abs(face.normal[k]))
    plane = [k for k in range(3) if k != main]
    for loop in face.loops:
        loop[uv].uv = (loop.vert.co[plane[0]] / TILE, loop.vert.co[plane[1]] / TILE)
final.transform(Matrix.Translation((0, 0, -0.03)) @ Matrix.Rotation(LEAN[0], 4, "X") @ Matrix.Rotation(LEAN[1], 4, "Y"))
mesh = bpy.data.meshes.new("Sack")
final.to_mesh(mesh)
final.free()
mesh.set_sharp_from_angle(angle=math.radians(62))
mesh.materials.append(bpy.data.materials.new("cloth"))
mesh.color_attributes.active_color_index = mesh.color_attributes.render_color_index = 0
bpy.data.batch_remove(list(bpy.data.objects))
bpy.context.scene.collection.objects.link(bpy.data.objects.new("Sack", mesh))
co = np.array([v.co[:] for v in mesh.vertices])
mesh.transform(Matrix.Translation((-(co[:, 0].min() + co[:, 0].max()) / 2, -(co[:, 1].min() + co[:, 1].max()) / 2, 0)))
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", use_selection=False, export_yup=True, export_apply=True,
                          export_vertex_color="ACTIVE", export_all_vertex_colors=False)
print(f"STATS tris={len(mesh.polygons)} misure={np.round(np.ptp(co, axis=0), 2)} file_mb={os.path.getsize(out) / 1048576:.2f}")
