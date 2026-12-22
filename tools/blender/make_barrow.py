"""Tumulo: apre la porta nel modello generato, mette il corridoio buio dietro e la lastra "Door" che la chiude.

Il modello arriva con la collina che scende dietro l'architrave, una stanza vuota dentro e i fianchi troppo larghi.
Qui, in ordine: via le facce che non si vedono mai (stanza interna, sotto), taglio della collina dentro la porta,
erba del terreno sulla collina (materiale "grass", che l'import sostituisce con ruin_barrow_base_grass_material.tres),
fianchi stretti, corridoio di 2,3 m che finisce nel nero (dipinto nello spazio dell'atlante liberato), lastra scolpita
con la sua texture e la maschera di luce per game/world/ambience/snow_glow.gdshader.

Uso (Blender headless), dopo finish_model.py e split_parts.py --rest Mound --part Stones:<scatola>:
  blender --background --factory-startup --python tools/blender/make_barrow.py -- <in.glb> <out.glb> <glow.png>
      --rock <ground_rock_base_albedo_height.png>      pietra della lastra
      --bricks u0,v0,u1,v1                             pezzo di muro a secco dell'atlante da ripetere nel corridoio
Nodi in uscita: Barrow (due materiali: "barrow" pietre e corridoio, "grass" collina), Door (origine al centro della base), Entrance (punto davanti alla porta).
Assi di Blender: la porta guarda -Y, cioè +Z in Godot. Origine al centro della base. Stampa "STATS".
"""
import os
import random
import sys

import bpy
import bmesh
import numpy as np
from mathutils import Matrix, Vector

DOOR_X = (-0.316, 1.067)     # luce tra i due montanti nel modello di partenza (m)
CUT_HALF, CUT_TOP, CUT_BACK = 0.78, 2.05, -0.75     # scatola tolta dalla collina, dietro montanti e architrave
SQUEEZE = ((-0.97, 0.62), (1.76, 0.93))             # oltre i montanti la larghezza si riduce di tanto
HALL_HALF, HALL_TOP, HALL_BACK = 0.745, 1.97, 0.35  # corridoio, 5 cm dietro gli stipiti così non restano fessure
SLAB = (1.46, 2.02, 0.22)                           # lastra: larga, alta, spessa
SLAB_Y = -2.12                                      # faccia davanti della lastra, appena dentro i montanti
SLAB_PX = 512
GRASS_TILE = 4.0                                    # m, come uv_scale 0,25 in terrain_assets.tres

args = sys.argv[sys.argv.index("--") + 1:]
src, out, glow_path = args[:3]
rock_path = args[args.index("--rock") + 1]
bricks = tuple(float(v) for v in args[args.index("--bricks") + 1].split(","))
random.seed(7)
axis = sum(DOOR_X) / 2

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
mound, stones = bpy.data.objects["Mound"], bpy.data.objects["Stones"]
for obj in (mound, stones):
    obj.data.transform(obj.matrix_world)
    obj.matrix_world.identity()


def pixels_of(image: bpy.types.Image) -> np.ndarray:
    data = np.empty(image.size[0] * image.size[1] * 4, dtype=np.float32)
    image.pixels.foreach_get(data)
    return data.reshape(image.size[1], image.size[0], 4)


def store(image: bpy.types.Image, data: np.ndarray) -> None:
    image.pixels.foreach_set(data.astype(np.float32).ravel())
    image.update()
    image.pack()  # senza update + pack l'export riscrive i byte originali


def smoothstep(a: float, b: float, x: np.ndarray) -> np.ndarray:
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


# --- Collina: solo il guscio esterno, col buco della porta -------------------------------------------------------
bm = bmesh.new()
bm.from_mesh(mound.data)
before = len(bm.faces)
middle = Vector((0.1, 0.1, 0.4))
hidden = []
for face in bm.faces:
    center = face.calc_center_median()
    if face.normal.dot(center - middle) < 0 or (face.normal.z < -0.6 and center.z < 0.4):
        hidden.append(face)
bmesh.ops.delete(bm, geom=hidden, context="FACES")
for at, normal in (((axis - CUT_HALF, 0, 0), (1, 0, 0)), ((axis + CUT_HALF, 0, 0), (1, 0, 0)), ((0, 0, CUT_TOP), (0, 0, 1))):
    bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=at, plane_no=normal)
doorway = [f for f in bm.faces if abs(f.calc_center_median().x - axis) < CUT_HALF
           and f.calc_center_median().z < CUT_TOP and f.calc_center_median().y < CUT_BACK]
bmesh.ops.delete(bm, geom=doorway, context="FACES")
bm.to_mesh(mound.data)
mound.data.set_sharp_from_angle(angle=1.05)   # il taglio non deve lasciare spigoli finti sull'erba
print(f"MOUND facce {before} -> {len(bm.faces)} (nascoste {len(hidden)}, porta {len(doorway)})")
bm.free()

# --- Atlante: quadrato libero più grande, dove dipingere il corridoio ---------------------------------------------
GRID = 256
HALL_CELLS = 88    # lato massimo del corridoio nell'atlante, su GRID
used = np.zeros((GRID, GRID), dtype=bool)
for mesh in (stones.data,):   # la collina non usa più l'atlante
    mesh.calc_loop_triangles()
    uv = np.empty(len(mesh.loops) * 2, dtype=np.float32)
    mesh.uv_layers.active.data.foreach_get("uv", uv)
    uv = uv.reshape(-1, 2) * GRID - 0.5
    for tri in mesh.loop_triangles:
        a, b, c = uv[list(tri.loops)]
        area = (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
        lo = np.maximum(np.floor(np.minimum(np.minimum(a, b), c)).astype(int) - 1, 0)
        hi = np.minimum(np.ceil(np.maximum(np.maximum(a, b), c)).astype(int) + 2, GRID)
        ys, xs = np.mgrid[lo[1]:hi[1], lo[0]:hi[0]]
        if abs(area) < 1e-9:
            continue
        w0 = ((b[0] - xs) * (c[1] - ys) - (b[1] - ys) * (c[0] - xs)) / area
        w1 = ((c[0] - xs) * (a[1] - ys) - (c[1] - ys) * (a[0] - xs)) / area
        used[lo[1]:hi[1], lo[0]:hi[0]] |= (w0 >= -0.15) & (w1 >= -0.15) & (w0 + w1 <= 1.15)
free = np.zeros((GRID + 1, GRID + 1), dtype=int)
for y in range(GRID):
    for x in range(GRID):
        free[y + 1, x + 1] = 0 if used[y, x] else min(HALL_CELLS, 1 + min(free[y, x + 1], free[y + 1, x], free[y, x]))
side = int(free.max())
top, right = np.unravel_index(int(free.argmax()), free.shape)
patch = ((right - side + 1) / GRID, (top - side + 1) / GRID, (right - 1) / GRID, (top - 1) / GRID)
print(f"HALL spazio nell'atlante: {side}/{GRID}, uv {np.round(patch, 3)}")

shader = next(n for n in stones.data.materials[0].node_tree.nodes if n.type == "BSDF_PRINCIPLED")
color_image = shader.inputs["Base Color"].links[0].from_node.image
normal_image = shader.inputs["Normal"].links[0].from_node.inputs["Color"].links[0].from_node.image
orm_image = next(i for i in bpy.data.images if i.size[0] and i not in (color_image, normal_image))
size = color_image.size[0]
x0, y0, x1, y1 = (int(v * size) for v in patch)
color, normal, orm = pixels_of(color_image), pixels_of(normal_image), pixels_of(orm_image)
wall = color[int(bricks[1] * size):int(bricks[3] * size), int(bricks[0] * size):int(bricks[2] * size), :3]
wall_normal = normal[int(bricks[1] * size):int(bricks[3] * size), int(bricks[0] * size):int(bricks[2] * size), :3]
rows, cols = np.mgrid[0:y1 - y0, 0:x1 - x0]
u, v = cols / (x1 - x0), rows / (y1 - y0)
# tre ripetizioni in profondità, due in altezza, specchiate perché i bordi combacino
fold = lambda t: 1 - np.abs((t % 2) - 1)
iy = (fold(v * 2) * (wall.shape[0] - 1)).astype(int)
ix = (fold(u * 3) * (wall.shape[1] - 1)).astype(int)
dark = 0.42 * (1 - smoothstep(0.0, 0.8, u)) ** 1.5
color[y0:y1, x0:x1, :3] = wall[iy, ix] * dark[..., None]
normal[y0:y1, x0:x1, :3] = (0.5, 0.5, 1.0)
normal[y0:y1, x0:x1, :2] = 0.5 + (wall_normal[iy, ix][..., :2] - 0.5) * (1 - u)[..., None] * 0.5
orm[y0:y1, x0:x1, :3] = (1.0, 0.95, 0.0)
store(color_image, color)
store(normal_image, normal)
store(orm_image, orm)

# --- Fianchi più stretti e porta al centro -----------------------------------------------------------------------
for obj in (mound, stones):
    for vert in obj.data.vertices:
        x = vert.co.x
        if x < SQUEEZE[0][0]:
            x = SQUEEZE[0][0] + (x - SQUEEZE[0][0]) * SQUEEZE[0][1]
        elif x > SQUEEZE[1][0]:
            x = SQUEEZE[1][0] + (x - SQUEEZE[1][0]) * SQUEEZE[1][1]
        vert.co.x = x - axis
    obj.data.update()

# --- Erba: la stessa del terreno, una ripetizione ogni 4 m ---------------------------------------------------------
# UV a raggiera dalla cima, con la distanza lungo il pendio: niente giunte e fili d'erba che salgono verso la cima
summit = max((v.co for v in mound.data.vertices), key=lambda c: c.z).copy()
summit.x, summit.y = 0.0, 0.2
grass_uv = mound.data.uv_layers.active.data
for loop in mound.data.loops:
    p = mound.data.vertices[loop.vertex_index].co - summit
    flat_distance = max(1e-4, p.xy.length)
    along = np.hypot(flat_distance, p.z) / flat_distance
    grass_uv[loop.index].uv = (p.x * along / GRASS_TILE, p.y * along / GRASS_TILE)
grass = bpy.data.materials.new("grass")
mound.data.materials[0] = grass

# --- Corridoio: pareti, soffitto, pavimento e fondo ---------------------------------------------------------------
def to_uv(depth: float, across: float) -> tuple:
    return patch[0] + (patch[2] - patch[0]) * depth, patch[1] + (patch[3] - patch[1]) * across


hall = bpy.data.meshes.new("Hall")
bm = bmesh.new()
layer = bm.loops.layers.uv.new(mound.data.uv_layers.active.name)
START = -2.0
depth_of = lambda y: (y - START) / (HALL_BACK - START)
h, t, e = HALL_HALF, HALL_TOP, HALL_BACK


def quad(corners: list, uvs: list) -> None:
    face = bm.faces.new([bm.verts.new(c) for c in corners])
    for loop, at in zip(face.loops, uvs):
        loop[layer].uv = to_uv(*at)


walls_from, floor_from, roof_from = -1.80, -1.95, -1.62
quad([(-h, walls_from, 0), (-h, e, 0), (-h, e, t), (-h, walls_from, t)],
     [(depth_of(walls_from), 0), (1, 0), (1, 1), (depth_of(walls_from), 1)])
quad([(h, e, 0), (h, walls_from, 0), (h, walls_from, t), (h, e, t)],
     [(1, 0), (depth_of(walls_from), 0), (depth_of(walls_from), 1), (1, 1)])
quad([(-h - 0.1, roof_from, t), (-h - 0.1, e, t), (h + 0.1, e, t), (h + 0.1, roof_from, t)],
     [(depth_of(roof_from), 0), (1, 0), (1, 1), (depth_of(roof_from), 1)])
quad([(-h - 0.1, floor_from, 0.03), (h + 0.1, floor_from, 0.03), (h + 0.1, e, 0.03), (-h - 0.1, e, 0.03)],
     [(depth_of(floor_from), 0), (depth_of(floor_from), 1), (1, 1), (1, 0)])
quad([(-h, e, 0), (h, e, 0), (h, e, t), (-h, e, t)], [(0.97, 0), (0.97, 0), (0.97, 1), (0.97, 1)])
bm.to_mesh(hall)
bm.free()
hall.materials.append(stones.data.materials[0])
# Normali un po' verso il basso (il pavimento come il fondo): la neve degli shader si posa anche sulle pareti
# verticali scure, e d'inverno il corridoio diventerebbe grigio
tilted = []
for polygon in hall.polygons:
    normal = Vector((0, -1, 0)) if polygon.normal.z > 0.5 else polygon.normal.copy()
    normal.z = min(normal.z, -0.45)
    tilted += [tuple(normal.normalized())] * polygon.loop_total
hall.normals_split_custom_set(tilted)
passage = bpy.data.objects.new("Hall", hall)
bpy.context.scene.collection.objects.link(passage)

bpy.ops.object.select_all(action="DESELECT")
for obj in (mound, stones, passage):
    obj.select_set(True)
bpy.context.view_layer.objects.active = stones
bpy.ops.object.join()
barrow = stones
barrow.name = barrow.data.name = "Barrow"
barrow.data.materials[0].name = "barrow"
print("MATERIALI", [m.name for m in barrow.data.materials])

# --- Lastra: texture scolpita ------------------------------------------------------------------------------------
rock = bpy.data.images.load(rock_path)
source = pixels_of(rock)[..., :3]
n = SLAB_PX
front_w, front_h = 0.70, 0.96            # la faccia davanti nell'atlante della lastra; a destra una striscia per i fianchi
step = source.shape[0] / (n * 1.35)      # 1,35 = quanta roccia entra nella texture
rows, cols = np.mgrid[0:n, 0:n]
stone = source[((rows * step + 180).astype(int)) % source.shape[0], ((cols * step + 560).astype(int)) % source.shape[1]]
grey = stone.mean(2, keepdims=True)
stone = (stone * 0.45 + grey * 0.55) * np.array((1.03, 1.02, 0.98)) * 1.12
x = (cols / n / front_w - 0.5 - 0.01) * SLAB[0]           # metri sulla lastra: x dal centro, z dalla base
z = (rows / n / front_h - 0.02) * SLAB[1]


def stroke(ax: float, az: float, bx: float, bz: float) -> np.ndarray:
    dx, dz = bx - ax, bz - az
    k = np.clip(((x - ax) * dx + (z - az) * dz) / (dx * dx + dz * dz), 0, 1)
    return np.hypot(x - ax - dx * k, z - az - dz * k)


ring_x, ring_z = 0.0, 1.06   # bassa: dalla camera del gioco l'architrave copre il quarto alto della lastra
ring = np.abs(np.hypot(x - ring_x, z - ring_z) - 0.40)
box = np.maximum(np.abs(x) - 0.55, np.abs(z - 1.02) - 0.84)
border = np.abs(box)
tree = stroke(0, ring_z - 0.29, 0, ring_z + 0.31)
for level, reach in ((ring_z + 0.26, 0.11), (ring_z + 0.12, 0.17), (ring_z - 0.02, 0.23)):   # albero: tre coppie di rami che scendono
    for s in (-1, 1):
        tree = np.minimum(tree, stroke(0, level, s * reach, level - reach * 0.85))
band = np.minimum(stroke(-0.55, 0.36, 0.55, 0.36), stroke(-0.55, 0.60, 0.55, 0.60))
teeth = np.full_like(x, 9.0)
for i in range(8):
    a = -0.55 + i * 1.1 / 8
    teeth = np.minimum(teeth, np.minimum(stroke(a, 0.38, a + 0.069, 0.58), stroke(a + 0.069, 0.58, a + 0.1375, 0.38)))
groove = lambda d, w: 1 - smoothstep(w * 0.55, w, d)
lit = np.maximum(np.maximum(groove(ring, 0.030), groove(tree, 0.032)), 0.45 * groove(teeth, 0.020))
carved = np.maximum.reduce([groove(ring, 0.030), groove(tree, 0.032), groove(teeth, 0.020), groove(band, 0.018), groove(border, 0.024)])
in_front = (cols / n < front_w + 0.01)
lit, carved = lit * in_front, carved * in_front
worn = np.maximum.reduce([1 - smoothstep(0.03, 0.055, d) for d in (ring, tree, border)]) * in_front * (1 - carved)
shade = 1 - 0.5 * carved + 0.18 * worn
foot = 1 - 0.35 * (1 - smoothstep(0.0, 0.5, z)) * in_front                # più scura e verde al piede
picture = np.ones((n, n, 4), dtype=np.float32)
picture[..., :3] = np.clip(stone * shade[..., None] * np.dstack([foot, foot ** 0.8, foot]), 0, 1)
slab_color = bpy.data.images.new("door_color", n, n)
store(slab_color, picture)

height = -carved * 1.0 + (stone.mean(2) - stone.mean()) * 1.2
for _ in range(2):
    height = (height + np.roll(height, 1, 0) + np.roll(height, -1, 0) + np.roll(height, 1, 1) + np.roll(height, -1, 1)) / 5
gx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * 1.6
gy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * 1.6
length = np.sqrt(gx * gx + gy * gy + 1)
relief = np.ones((n, n, 4), dtype=np.float32)
relief[..., 0], relief[..., 1], relief[..., 2] = 0.5 - gx / length * 0.5, 0.5 - gy / length * 0.5, 0.5 + 0.5 / length
slab_normal = bpy.data.images.new("door_normal", n, n, is_data=True)
store(slab_normal, relief)

mask = bpy.data.images.new("glow", n, n, is_data=True)
mask.pixels.foreach_set(np.dstack([lit, lit, lit, np.ones_like(lit)]).astype(np.float32).ravel())
mask.filepath_raw = glow_path
mask.file_format = "PNG"
mask.save()
bpy.data.images.remove(mask)

material = bpy.data.materials.new("door")
material.use_nodes = True
nodes, links = material.node_tree.nodes, material.node_tree.links
principled = next(node for node in nodes if node.type == "BSDF_PRINCIPLED")
principled.inputs["Roughness"].default_value = 0.9
principled.inputs["Metallic"].default_value = 0.0
color_node, normal_node, bump = nodes.new("ShaderNodeTexImage"), nodes.new("ShaderNodeTexImage"), nodes.new("ShaderNodeNormalMap")
color_node.image, normal_node.image = slab_color, slab_normal
links.new(color_node.outputs["Color"], principled.inputs["Base Color"])
links.new(normal_node.outputs["Color"], bump.inputs["Color"])
links.new(bump.outputs["Normal"], principled.inputs["Normal"])

# --- Lastra: forma. Griglia davanti e dietro con i bordi mossi, spigolo smussato ----------------------------------
slab = bpy.data.meshes.new("Door")
bm = bmesh.new()
layer = bm.loops.layers.uv.new("UVMap")
w, tall, thick = SLAB
xs = (-0.5, -0.44, -0.15, 0.15, 0.44, 0.5)
zs = (0.0, 0.035, 0.25, 0.5, 0.75, 0.965, 1.0)
jitter = {}


def corner(i: int, k: int, front: bool) -> Vector:
    edge = i in (0, len(xs) - 1) or k in (0, len(zs) - 1)
    if (i, k) not in jitter:
        push = 0.028 if edge else 0.0
        jitter[i, k] = (random.uniform(-push, push), random.uniform(-push, push) if k else 0.0, random.uniform(-0.012, 0.012))
    a, b, c = jitter[i, k]
    chip = 0.05 if (i, k) in ((0, len(zs) - 1), (len(xs) - 1, len(zs) - 1)) else 0.0   # angoli in alto scheggiati
    sink = 0.045 if edge else 0.0
    y = SLAB_Y + sink + c if front else SLAB_Y + thick - sink
    return Vector((xs[i] * w + a - np.sign(xs[i]) * chip, y, max(0.0, zs[k] * tall + b - chip)))


grids = [[[bm.verts.new(corner(i, k, front)) for k in range(len(zs))] for i in range(len(xs))] for front in (True, False)]


def add(verts: list, plain: bool) -> None:
    face = bm.faces.new(verts)
    face.smooth = True
    for loop in face.loops:
        p = loop.vert.co
        if plain:   # fianchi e dietro: la striscia liscia a destra
            loop[layer].uv = (0.76 + 0.2 * (p.y - SLAB_Y) / thick, 0.02 + 0.94 * p.z / tall)
        else:
            loop[layer].uv = ((p.x / w + 0.5 + 0.01) * front_w, (p.z / tall + 0.02) * front_h)


for i in range(len(xs) - 1):
    for k in range(len(zs) - 1):
        f, b = grids
        add([f[i][k], f[i + 1][k], f[i + 1][k + 1], f[i][k + 1]], False)
add([grids[1][0][0], grids[1][0][-1], grids[1][-1][-1], grids[1][-1][0]], True)
rim = [(i, 0) for i in range(len(xs))] + [(len(xs) - 1, k) for k in range(1, len(zs))]
rim += [(i, len(zs) - 1) for i in range(len(xs) - 2, -1, -1)] + [(0, k) for k in range(len(zs) - 2, 0, -1)]
for (i, k), (p, q) in zip(rim, rim[1:] + rim[:1]):
    if k == 0 and q == 0:
        continue   # sotto non si vede
    add([grids[0][p][q], grids[0][i][k], grids[1][i][k], grids[1][p][q]], True)
bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
bm.to_mesh(slab)
bm.free()
slab.materials.append(material)
slab.transform(Matrix.Translation((0, -SLAB_Y - thick / 2, 0)))
door = bpy.data.objects.new("Door", slab)
door.location = (0, SLAB_Y + thick / 2, 0)
bpy.context.scene.collection.objects.link(door)

# --- Origine al centro della base ---------------------------------------------------------------------------------
points = np.array([v.co[:] for v in barrow.data.vertices])
shift = Vector((-(points[:, 0].min() + points[:, 0].max()) / 2, -(points[:, 1].min() + points[:, 1].max()) / 2, 0))
shift.x = 0.0   # in larghezza l'origine resta sull'asse della porta
barrow.data.transform(Matrix.Translation(shift))
door.location += shift
entrance = bpy.data.objects.new("Entrance", None)
entrance.location = Vector((0, points[:, 1].min(), 0)) + shift + Vector((0, -0.6, 0))
bpy.context.scene.collection.objects.link(entrance)

total = 0
for obj in (barrow, door):
    obj.data.calc_loop_triangles()
    total += len(obj.data.loop_triangles)
    corners = np.array([(obj.matrix_world @ v.co)[:] for v in obj.data.vertices])
    print(f"PART {obj.name}: tris={len(obj.data.loop_triangles)} lo={np.round(corners.min(0), 2)} hi={np.round(corners.max(0), 2)}")
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", use_selection=False, export_yup=True,
                          export_apply=True, export_extras=True, export_image_format="AUTO")
print(f"STATS tris={total} file_mb={os.path.getsize(out) / 1048576:.2f}")
