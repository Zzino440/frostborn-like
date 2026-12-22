"""Ritocchi di forma e colore dei modelli generati, uno per oggetto, decisi in metri sul modello (atlas_paint.py).

Uso (Blender headless), dopo finish_model.py e split_parts.py, prima di slim_model.py:
  blender --background --factory-startup --python tools/blender/retouch_props.py -- <oggetto> <in.glb> <out.glb>

hearth     focolare: una pietra dell'anello copiata in ognuno dei due varchi dei pali (con i pali in vista resta quasi
           tutta dentro il palo), letto di cenere con carboni e mozziconi bruciati su un materiale suo ("ash", che la neve
           non copre), fuliggine diversa da pietra a pietra al posto della macchia tonda uguale su tutte.
tannery    conceria: corde tutte dello stesso colore (metà erano quasi bianche), via la riga chiara sulla pelle.
runestone  pietra runica: via il reticolo di righe chiare e dritte sul fianco della lastra.
Stampa "RETOUCH" per ogni passaggio e "STATS".
"""
import math
import os
import random
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Vector

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
from atlas_paint import blur, color_image, noise, pixels_of, smoothstep, store, texels  # noqa: E402

kind, src, out = sys.argv[sys.argv.index("--") + 1:][:3]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)


def blend(a: np.ndarray, b: tuple, k: np.ndarray) -> np.ndarray:
    return a + (np.array(b, dtype=np.float32) - a) * k[..., None]


# --- Focolare -------------------------------------------------------------------------------------------------------
SLOTS = ((0.0, (256, 288), 0.685), (180.0, (76, 108), 0.700))   # varco (gradi), pietra da copiare (da, a), fin dove arriva (m)
SLOT_HALF = 9.0                    # gradi: i bordi finiscono dentro le due pietre vicine
SLOT_IN = 0.452                    # m dal centro
BED = ((0.0, 0.072), (0.24, 0.070), (0.42, 0.083), (0.57, 0.098))   # (raggio, quota): sopra la lastra del pavimento (0,06), sotto la brace (0,13)
BED_SIDES = 16
ASH_PX = 256
ASH_UV = (0.43, 0.57, 0.42)        # cerchio del letto nella texture; sotto resta una striscia per il legno bruciato
CHAR_V = 0.13                      # altezza della striscia
STUBS = ((31, 0.335, 0.19, 0.037, 16), (77, 0.31, 0.14, 0.042, -26), (186, 0.33, 0.18, 0.036, 22),
         (292, 0.325, 0.16, 0.040, -14))   # angolo, raggio, lunghezza, spessore, girato di


def slot_stone(ring: bpy.types.Mesh, slot: float, source: tuple, reach: float) -> bpy.types.Mesh:
    """Copia di una pietra dell'anello, tagliata lungo le due valli e stretta nel varco."""
    first, last = (math.radians(a) for a in source)
    bm = bmesh.new()
    bm.from_mesh(ring)
    turn = lambda p: math.atan2(p.y, p.x) % math.tau
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if not first - 0.3 < turn(f.calc_center_median()) < last + 0.3], context="FACES")
    for angle, sign in ((first, -1), (last, 1)):
        bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, 0),
                               plane_no=Vector((-math.sin(angle), math.cos(angle), 0)) * sign, clear_outer=True)
    near = min(v.co.to_2d().length for v in bm.verts)
    far = max(v.co.to_2d().length for v in bm.verts)
    for vert in bm.verts:
        across = (turn(vert.co) - (first + last) / 2) / (last - first) * 2      # -1..1
        angle = math.radians(slot + SLOT_HALF * across)
        radius = SLOT_IN + (vert.co.to_2d().length - near) / (far - near) * (reach - SLOT_IN)
        vert.co = Vector((math.cos(angle) * radius, math.sin(angle) * radius, vert.co.z * 0.95))
    mesh = bpy.data.meshes.new("slot")
    bm.to_mesh(mesh)
    bm.free()
    return mesh


def add_ash(bm: bmesh.types.BMesh, slot: int) -> None:
    """Letto a scodella (la cenere si ammucchia contro le pietre) e mozziconi mezzi sepolti."""
    uv = bm.loops.layers.uv.active
    rng = random.Random(4)
    rings = [[bm.verts.new((0, 0, BED[0][1]))]]
    for radius, z in BED[1:]:
        rings.append([bm.verts.new((math.cos(a) * radius, math.sin(a) * radius, z + rng.uniform(-0.006, 0.006)))
                      for a in (i * math.tau / BED_SIDES for i in range(BED_SIDES))])
    faces = []
    for i in range(BED_SIDES):
        j = (i + 1) % BED_SIDES
        faces.append(bm.faces.new((rings[0][0], rings[1][i], rings[1][j])))
        for inner, outer in zip(rings[1:], rings[2:]):
            faces.append(bm.faces.new((inner[i], outer[i], outer[j], inner[j])))
    for face in faces:
        face.smooth, face.material_index = True, slot
        for loop in face.loops:
            at = loop.vert.co.to_2d() / BED[-1][0] * ASH_UV[2]
            loop[uv].uv = (ASH_UV[0] + at.x, ASH_UV[1] + at.y)
    for angle, radius, length, thick, turned in STUBS:
        a, b = math.radians(angle), math.radians(angle + 180 + turned)
        middle = Vector((math.cos(a) * radius, math.sin(a) * radius, 0.080 + thick * 0.5))
        along = Vector((math.cos(b), math.sin(b), -0.13)).normalized()     # la punta bruciata guarda il centro e affonda
        side = along.cross(Vector((0, 0, 1))).normalized()
        up = side.cross(along)
        ends = []
        for t, k in ((-0.5, 1.0), (0.12, 0.95), (0.5, 0.66)):
            ends.append([bm.verts.new(middle + along * (length * t + (rng.uniform(-0.018, 0.018) if t == 0.5 else 0))
                                      + (side * math.cos(c) + up * math.sin(c)) * thick * k * rng.uniform(0.86, 1.10))
                         for c in (s * math.tau / 6 + turned for s in range(6))])
        made = []
        for first, second, u0, u1 in ((ends[0], ends[1], 0.10, 0.58), (ends[1], ends[2], 0.58, 0.97)):
            for s in range(6):
                n = (s + 1) % 6
                face = bm.faces.new((first[s], first[n], second[n], second[s]))
                for loop, at in zip(face.loops, ((u0, s), (u0, s + 1), (u1, s + 1), (u1, s))):
                    loop[uv].uv = (at[0], 0.008 + (CHAR_V - 0.03) * at[1] / 6)
                made.append(face)
        for end, u in ((ends[0][::-1], 0.05), (ends[2], 0.90)):
            face = bm.faces.new(end)
            for k, loop in enumerate(face.loops):
                loop[uv].uv = (u + 0.03 * math.cos(k), 0.05 + 0.03 * math.sin(k))
            made.append(face)
        bmesh.ops.recalc_face_normals(bm, faces=made)
        for face in made:
            face.smooth, face.material_index = False, slot


def ash_picture() -> np.ndarray:
    n = ASH_PX * 4               # dipinta quattro volte più grande e poi ridotta: bordi puliti
    rows, cols = np.mgrid[0:n, 0:n]
    u, v = ((cols + 0.5) / n).astype(np.float32), ((rows + 0.5) / n).astype(np.float32)
    x, y = ((u - ASH_UV[0]) / ASH_UV[2] * BED[-1][0], (v - ASH_UV[1]) / ASH_UV[2] * BED[-1][0])
    p = np.dstack([x, y, np.zeros_like(x)])
    far = np.hypot(x, y)
    bent = p + np.dstack([noise(p, 9, 31, 2) - 0.5, noise(p, 9, 32, 2) - 0.5, np.zeros_like(x)]) * 0.10
    wide, fine, crumbs = noise(bent, 8, 3, 5), noise(p, 45, 2, 3), noise(p, 130, 6, 2)
    pale = smoothstep(0.40, 0.66, wide + 0.16 * (1 - far / 0.34))
    picture = blend(np.full((n, n, 3), (0.30, 0.28, 0.262), dtype=np.float32), (0.565, 0.55, 0.525), pale)
    picture *= (0.74 + 0.52 * fine)[..., None]
    picture = blend(picture, (0.15, 0.14, 0.135), smoothstep(0.69, 0.78, crumbs) * 0.65)          # briciole di carbone
    soot = smoothstep(0.31, 0.46, far + (noise(bent, 9, 5, 4) - 0.5) * 0.46)
    picture = blend(picture, (0.115, 0.107, 0.102), soot * 0.90)
    rng = random.Random(9)
    for _ in range(46):          # carboni: scheggie a spigoli, una faccia più chiara, un'ombra sotto
        radius = 0.43 * math.sqrt(rng.uniform(0.03, 1.0))
        angle, size = rng.uniform(0, math.tau), rng.choice((0.010, 0.013, 0.017, 0.023))
        dx, dy = x - math.cos(angle) * radius, y - math.sin(angle) * radius
        near = np.hypot(dx, dy) < size * 2.6
        if not near.any():
            continue
        turns = sorted(rng.uniform(0, math.tau) for _ in range(6))
        sides = [(math.cos(a), math.sin(a), size * rng.uniform(0.62, 1.05)) for a in turns]
        px, py = dx[near], dy[near]
        reach = lambda sx, sy: np.maximum.reduce([np.hypot(px - sx, py - sy) - size * 1.35]
                                                 + [(px - sx) * a + (py - sy) * b - d for a, b, d in sides])
        spot = picture[near]
        spot = blend(spot, (0.10, 0.093, 0.09), (1 - smoothstep(-0.002, 0.007, reach(0.004, -0.005))) * 0.6)
        ridge = rng.uniform(0, math.tau)
        facet = smoothstep(-0.0015, 0.0015, px * math.cos(ridge) + py * math.sin(ridge))
        tone = 0.072 + 0.055 * facet + 0.03 * (fine[near] - 0.5)
        inside = 1 - smoothstep(-0.0012, 0.0012, reach(0, 0))
        spot += (tone[..., None] * np.array((1.0, 0.97, 0.95), dtype=np.float32) - spot) * inside[..., None]
        picture[near] = spot
    # striscia in basso: legno bruciato, marrone in testa e carbone a squame verso la punta
    strip = v < CHAR_V + 0.01
    q = np.dstack([u * 3.2, v * 9, np.zeros_like(u)])
    burnt = smoothstep(0.12, 0.40, u + (noise(q, 5, 11, 3) - 0.5) * 0.34)
    wood = blend(np.full((n, n, 3), (0.30, 0.222, 0.165), dtype=np.float32), (0.092, 0.086, 0.083), burnt)
    crack = np.maximum(smoothstep(0.90, 0.99, np.abs(np.sin(u * 30 + noise(q, 3, 12, 2) * 9))),
                       smoothstep(0.90, 0.99, np.abs(np.sin(v * 70 + noise(q, 3, 14, 2) * 7))))
    wood = blend(wood, (0.27, 0.26, 0.25), crack * burnt * 0.6)
    picture = np.where(strip[..., None], wood * (0.72 + 0.56 * noise(q, 14, 13, 3))[..., None], picture)
    picture = np.clip(picture, 0, 1).reshape(ASH_PX, 4, ASH_PX, 4, 3).mean((1, 3))
    return np.dstack([picture, np.ones((ASH_PX, ASH_PX), dtype=np.float32)])


def soot_stones(mesh: bpy.types.Mesh, image: bpy.types.Image) -> None:
    """Via la macchia tonda uguale su ogni pietra, poi fuliggine dal lato del fuoco con un bordo che cambia lungo l'anello."""
    size = image.size[0]
    face, at = texels(mesh, size)
    data = pixels_of(image)
    used = face >= 0
    up = np.array([p.normal.z for p in mesh.polygons], dtype=np.float32)[np.maximum(face, 0)]
    light = data[..., :3].mean(2)
    top = used & (up > 0.35)
    low = blur(light, top, size // 110)
    clean = float(np.percentile(low[top], 72))
    gain = np.clip(clean / np.maximum(low, 0.02), 1.0, 7.0)
    grey = np.median(data[top & (light > clean * 0.9)][:, :3], axis=0)
    flat = light * gain
    flat = clean + (flat - clean) * np.clip(1.6 / gain, 0.25, 1.0)      # dove si schiarisce tanto resta anche tanta grana
    fixed = flat[..., None] * (grey / grey.mean())
    amount = smoothstep(1.02, 1.35, gain) * top
    data[..., :3] += (fixed - data[..., :3]) * amount[..., None]
    print(f"RETOUCH macchie tonde: {int((amount > 0.5).sum())} punti schiariti, pietra {np.round(grey * 255)}")
    radius, angle = np.hypot(at[..., 0], at[..., 1]), np.arctan2(at[..., 1], at[..., 0])
    around = np.dstack([np.cos(angle), np.sin(angle), at[..., 2] * 0]).astype(np.float32)
    lick = 0.500 + 0.185 * (noise(around, 2.6, 21, 2) - 0.36)                                    # lingue larghe, diverse per pietra
    ragged = (noise(at, 26, 22, 3) - 0.5) * 0.10
    soot = 1 - smoothstep(-0.035, 0.085, radius - lick + ragged)
    soot *= 0.72 + 0.5 * noise(at, 14, 23, 2)
    inner = smoothstep(0.02, 0.16, at[..., 2])                                                    # in basso le tocca la cenere
    soot = np.clip(soot * (0.75 + 0.25 * inner), 0, 0.93) * used
    data[..., :3] = blend(data[..., :3], (0.085, 0.08, 0.078), soot)
    store(image, data)


def hearth() -> None:
    ring = bpy.data.objects["Ring"]
    mesh = ring.data
    soot_stones(mesh, color_image(mesh.materials[0]))
    copies = [slot_stone(mesh, *slot) for slot in SLOTS]
    bm = bmesh.new()
    bm.from_mesh(mesh)
    for copy in copies:
        bm.from_mesh(copy)
    before = len(bm.faces)
    add_ash(bm, 1)
    print(f"RETOUCH pietre nei varchi {[len(c.polygons) for c in copies]} facce, cenere e mozziconi {len(bm.faces) - before} facce")
    ash = bpy.data.materials.new("ash")
    ash.use_nodes = True
    shader = next(n for n in ash.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    shader.inputs["Roughness"].default_value = 0.95
    picture = bpy.data.images.new("ash", ASH_PX, ASH_PX)
    store(picture, ash_picture())
    node = ash.node_tree.nodes.new("ShaderNodeTexImage")
    node.image = picture
    ash.node_tree.links.new(node.outputs["Color"], shader.inputs["Base Color"])
    mesh.materials.append(ash)
    bm.to_mesh(mesh)
    bm.free()


# --- Conceria -------------------------------------------------------------------------------------------------------
def tannery() -> None:
    pass


# --- Pietra runica --------------------------------------------------------------------------------------------------
def runestone() -> None:
    pass


{"hearth": hearth, "tannery": tannery, "runestone": runestone}[kind]()
total = 0
for obj in [o for o in bpy.context.scene.objects if o.type == "MESH"]:
    obj.data.calc_loop_triangles()
    count = len(obj.data.loop_triangles)
    total += count
    print(f"PART {obj.name}: tris={count} materiali={[m.name for m in obj.data.materials]}")
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", use_selection=False, export_yup=True,
                          export_apply=True, export_extras=True, export_image_format="AUTO")
print(f"STATS tris={total} file_mb={os.path.getsize(out) / 1048576:.2f}")
