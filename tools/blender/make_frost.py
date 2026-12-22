"""Cristalli di gelo: i gruppi del minerale di ferro con le punte affilate, ridipinti di ghiaccio, e la roccia innevata.
Prismi grossi e basta: aghi sottili in più (provati e tolti) da lontano facevano sembrare il gruppo un ciuffo d'erba blu.

Uso (Blender headless), dalla radice del progetto:
  blender --background --factory-startup --python tools/blender/make_frost.py -- [--icon <modello_per_icona.glb>]
Dopo: import di Godot (i materiali esterni sono già nei .glb.import).

Scrive in assets/environment/ores/frost/ e assets/environment/rocks/frost/:
- ore_frost_base / ore_frost_small: i gruppi, stesse misure e stesso uso di quelli del ferro (DepositData.ore_model,
  ore_small_model), una texture per tutti e due;
- rock_frost_base / rock_frost_small: roccia completa (nodi Rock e Crystals) per chi non usa il sistema dei giacimenti;
- le texture: ghiaccio (colore, ORM, luce) e calcare con la neve dipinta dove la pietra guarda in su.
I .glb non hanno immagini: i materiali (ice, stone) li mette l'import di Godot. Con --icon esce anche un .glb con la
texture dentro (un pezzo solo, come gli altri minerali), da dare a render_icon.py.
Origine al centro della base, 1 unità = 1 metro. Stampa "STATS".
"""
import math
import os
import random
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
from atlas_paint import noise as noise3  # noqa: E402

IRON = "assets/environment/ores/iron/ore_iron_{}_model_v01.glb"
STONE = "assets/environment/rocks/limestone/rock_limestone_base_model_v03.glb"
ORES, ROCKS = "assets/environment/ores/frost", "assets/environment/rocks/frost"
IRON_FACES = {"base": 0.75, "small": 1.0}         # quota di facce tenute del gruppo del ferro
DEEP = (0.05, 0.17, 0.35)                 # colore dei vertici alla base (lineare): il ghiaccio è più blu in fondo
ASIDE = (0.34, 0.50, 0.66)                # faccette che guardano di lato: più scure e più blu; in alto e in punta restano chiare
TIPS = ((0.0, -0.01, 0.50), (-0.13, -0.20, 0.29), (-0.17, 0.08, 0.31), (0.17, 0.19, 0.35), (0.17, -0.10, 0.25))  # cime
PINCH_FROM, PINCH, STRETCH = 0.50, 0.80, 0.14      # da dove si stringe ogni cristallo, quanto, e di quanto si allunga
BLUNT = 2.6                               # più alto = prisma grosso con la punta corta, più basso = lama
SHARDS = (((0, 0, 0), 4, 0, 1.0, 0.185), ((0.10, 0.02, 0.17), 30, 20, 0.62, 0.115),        # icona: piede, inclinazione,
          ((-0.09, -0.05, 0.14), 34, 200, 0.55, 0.105), ((0.02, -0.12, 0.10), 38, 285, 0.40, 0.085))      # giro, lunghezza, raggio
NECK = 0.72                               # dove comincia la punta di ogni scheggia dell'icona (0-1)
ROCK_FACES = {"base": 0.33, "small": 0.13}

args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
icon_path = args[args.index("--icon") + 1] if "--icon" in args else ""
os.makedirs(ORES, exist_ok=True)
os.makedirs(ROCKS, exist_ok=True)
rng = random.Random(4)
np.random.seed(4)


def load(path: str) -> dict:
    """Modello in un file vuoto: mesh in metri (Blender), immagini del materiale e punti vuoti."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=os.path.abspath(path))
    bpy.context.view_layer.update()
    obj = next(o for o in bpy.data.objects if o.type == "MESH")
    shader = next(n for n in obj.data.materials[0].node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    empties = {o.name: o.matrix_world.copy() for o in bpy.data.objects if o.type == "EMPTY"}
    color = shader.inputs["Base Color"].links[0].from_node.image
    normal = shader.inputs["Normal"].links[0].from_node.inputs["Color"].links[0].from_node.image
    orm = next(i for i in bpy.data.images if i.size[0] and i not in (color, normal))
    obj.data.transform(obj.matrix_world)
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    return {"bm": bm, "color": pixels_of(color), "orm": pixels_of(orm), "empties": empties}


def pixels_of(image: bpy.types.Image) -> np.ndarray:
    data = np.empty(image.size[0] * image.size[1] * 4, dtype=np.float32)
    image.pixels.foreach_get(data)
    return data.reshape(image.size[1], image.size[0], 4)[..., :3]


def save(path: str, data: np.ndarray) -> None:
    image = bpy.data.images.new("out", data.shape[1], data.shape[0])
    image.pixels.foreach_set(np.dstack([np.clip(data, 0, 1), np.ones(data.shape[:2])]).astype(np.float32).ravel())
    image.filepath_raw, image.file_format = os.path.abspath(path), "PNG"
    image.save()
    bpy.data.images.remove(image)


def smoothstep(a: float, b: float, x: np.ndarray) -> np.ndarray:
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def noise(size: int, cells: float) -> np.ndarray:
    """Rumore morbido ripetibile, -1..1."""
    freq = np.hypot(np.fft.fftfreq(size)[:, None], np.fft.fftfreq(size)[None]) * size
    data = np.real(np.fft.ifft2(np.fft.fft2(np.random.randn(size, size)) * np.exp(-((freq - cells) / (cells * 0.6)) ** 2)))
    return data / np.abs(data).max()


def blur(data: np.ndarray, times: int) -> np.ndarray:
    for _ in range(times):
        data = (data + np.roll(data, 1, 0) + np.roll(data, -1, 0) + np.roll(data, 1, 1) + np.roll(data, -1, 1)) / 5
    return data


def shards(xs: np.ndarray, ys: np.ndarray, area: tuple, count: int, thin: float) -> tuple:
    """Celle di Voronoi più lunghe che larghe su un'area (larga, alta): (crepe dritte tra una e l'altra 0..1, tono di
    ogni cella 0..1). `thin` = larghezza delle crepe, nella misura di xs e ys."""
    spots, tones = np.random.rand(count, 2) * area, np.random.rand(count).astype(np.float32)
    first, second = np.full(xs.shape, 1e9, dtype=np.float32), np.full(xs.shape, 1e9, dtype=np.float32)
    tone, other = np.zeros(xs.shape, dtype=np.float32), np.zeros(xs.shape, dtype=np.float32)
    for (x, y), t in zip(spots, tones):
        away = np.hypot(xs - x, (ys - y) * 0.55).astype(np.float32)
        nearest, next_one = away < first, (away >= first) & (away < second)
        second[nearest], other[nearest] = first[nearest], tone[nearest]
        first[nearest], tone[nearest] = away[nearest], t
        second[next_one], other[next_one] = away[next_one], t
    strength = (tone + other) % 1.0        # ogni crepa ha la sua forza, qualcuna non si vede
    return (1 - smoothstep(thin * 0.25, thin, second - first)) * smoothstep(0.25, 0.9, strength), tone


mix = lambda a, b, k: a * (1 - k[..., None]) + np.array(b, dtype=np.float32) * k[..., None]

# --- Ghiaccio: la texture del ferro ridipinta ----------------------------------------------------------------------
iron = load(IRON.format("base"))
size = iron["color"].shape[0]
light = iron["color"] @ np.array((0.3, 0.59, 0.11), dtype=np.float32)
crystal = smoothstep(0.12, 0.3, blur(iron["orm"][..., 2], 1))        # metallo = faccette; ruggine e pietra sotto
edge = smoothstep(0.42, 0.62, light) * crystal
cloud = noise(size, 5) * 0.6 + noise(size, 14) * 0.4
ice = mix(np.full((size, size, 3), (0.36, 0.63, 0.79), dtype=np.float32), (0.60, 0.83, 0.92), np.clip(0.5 + 0.8 * cloud, 0, 1))
rows, cols = np.mgrid[0:size, 0:size].astype(np.float32)
veins, planes = shards(cols, rows, (size, size), 70, 2.4)            # lastre e crepe dritte dentro il ghiaccio
ice = ice * (0.76 + 0.32 * planes[..., None])
ice = mix(ice, (0.88, 0.96, 1.0), veins * 0.45)
ice = mix(ice, (0.95, 0.99, 1.0), edge)
rime = np.full((size, size, 3), (0.80, 0.89, 0.95), dtype=np.float32) * (0.92 + 0.12 * cloud[..., None])
ice = ice * crystal[..., None] + rime * (1 - crystal[..., None])
ice *= 1 + 0.9 * (light - blur(light, 6))[..., None] * (1 - edge[..., None])      # graffi e crepe della texture di partenza
save(f"{ORES}/ore_frost_albedo_v01.png", ice)
rough = 0.20 * crystal + 0.85 * (1 - crystal) + 0.12 * veins * crystal
save(f"{ORES}/ore_frost_orm_v01.png", np.dstack([np.ones_like(rough), rough, np.zeros_like(rough)]))
glow = crystal * (0.22 + 0.48 * planes) + 0.5 * edge + 0.10 * (1 - crystal)     # la luce sta sugli spigoli, non sbianca le facce
save(f"{ORES}/ore_frost_glow_v01.png", np.dstack([glow] * 3))


# --- Gruppi: i cristalli del ferro ----------------------------------------------------------------------------------
def sharpen(bm: bmesh.types.BMesh) -> None:
    """Affila i cristalli: ognuno si stringe e si allunga verso la cima, lungo il proprio asse. Vale uguale per i due
    gruppi, che sono lo stesso pezzo con più o meno facce."""
    axes = []
    for tip in TIPS:
        tip = Vector(tip)
        foot = Vector((tip.x * 0.32, tip.y * 0.32, 0.05))
        axes.append((foot, (tip - foot).normalized(), (tip - foot).length))
    for vert in bm.verts:
        if vert.co.z < 0.10:
            continue
        best = None
        for foot, along, length in axes:
            t = (vert.co - foot).dot(along)
            off = (vert.co - foot - along * t).length
            if best is None or off < best[0]:
                best = (off, foot, along, length, t)
        _, foot, along, length, t = best
        k = min(1.0, max(0.0, (t / length - PINCH_FROM) / (1 - PINCH_FROM)))
        side = vert.co - foot - along * t
        vert.co = foot + along * (t + STRETCH * length * k * k) + side * (1 - PINCH * k ** BLUNT)


def decimated(bm: bmesh.types.BMesh, ratio: float) -> bmesh.types.BMesh:
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-4)      # gli UV stanno negli angoli delle facce: non si perdono
    mesh = bpy.data.meshes.new("less")
    bm.to_mesh(mesh)
    bm.free()
    holder = bpy.data.objects.new("less", mesh)
    bpy.context.scene.collection.objects.link(holder)
    holder.modifiers.new("less", "DECIMATE").ratio = ratio
    bpy.context.view_layer.update()
    less = bmesh.new()
    less.from_mesh(bpy.data.meshes.new_from_object(holder.evaluated_get(bpy.context.evaluated_depsgraph_get())))
    return less


def cluster(kind: str) -> bpy.types.Mesh:
    bm = load(IRON.format(kind))["bm"]
    if IRON_FACES[kind] < 1:
        bm = decimated(bm, IRON_FACES[kind])
    sharpen(bm)
    return finish(bm, 0.06, 0.46, True)


def shard_piece() -> bpy.types.Mesh:
    """Pezzo grezzo per l'icona: una scheggia grande a due punte con tre più piccole attaccate. Ogni faccia ha la sua
    casella nella texture di paint_shard (una riga per scheggia, una colonna per lato)."""
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    for row, (foot, lean, turn, length, radius) in enumerate(SHARDS):
        lean, turn = math.radians(lean), math.radians(turn)
        along = Vector((math.sin(lean) * math.cos(turn), math.sin(lean) * math.sin(turn), math.cos(lean)))
        a = along.orthogonal().normalized()
        b = along.cross(a)
        ring = [(a * math.cos(math.pi * k / 3 + turn) + b * math.sin(math.pi * k / 3 + turn)) * rng.uniform(0.84, 1.10) for k in range(6)]
        foot = Vector(foot)
        bottom = bm.verts.new(foot)
        low = [bm.verts.new(foot + along * length * rng.uniform(0.10, 0.17) + r * radius * 0.86) for r in ring]
        neck = [bm.verts.new(foot + along * length * rng.uniform(0.64, 0.76) + r * radius) for r in ring]
        tip = bm.verts.new(foot + along * length + a * radius * 0.15)
        for k in range(6):
            m = (k + 1) % 6
            for verts, spots in (((low[k], low[m], neck[m], neck[k]), ((0, 0.1), (1, 0.1), (1, NECK), (0, NECK))),
                                 ((neck[k], neck[m], tip), ((0, NECK), (1, NECK), (0.5, 1))),
                                 ((low[m], low[k], bottom), ((1, 0.1), (0, 0.1), (0.5, 0)))):
                for loop, (s, v) in zip(bm.faces.new(verts).loops, spots):
                    loop[uv].uv = ((k + s) / 6, (row + v) / len(SHARDS))
    return finish(bm, -1.0, -0.5)


def paint_shard(size: int = 768) -> np.ndarray:
    """Ghiaccio per l'icona: blu in fondo e chiaro in punta, spigoli chiari scheggiati, lastre e crepe dentro, brina alla
    base. Tutto si misura sul pezzo (metri) e non sulla texture: sulle facce lunghe le lastre diventavano strisce."""
    ys, xs = (np.mgrid[0:size, 0:size] + 0.5) / size
    col, row = np.floor(xs * 6), np.floor(ys * len(SHARDS))
    s, v = xs * 6 - col, ys * len(SHARDS) - row
    long, wide = (np.array([shard[k] for shard in SHARDS])[row.astype(int)] for k in (3, 4))
    shut = np.where(v > NECK, (1 - v) / (1 - NECK), np.minimum(1.0, v / 0.1))      # la faccia si chiude in punta e al piede
    x, y = (s - 0.5) * wide * shut, v * long
    spot = np.dstack([x, y, col * 3.7 + row * 29.0]).astype(np.float32)
    apart_x, apart_y = x + 0.12 + col * 0.24, y + row * 1.1                            # ogni faccia in un posto suo
    area = (1.44, 1.1 * len(SHARDS))
    veins, planes = shards(apart_x, apart_y, area, 220, 0.0042)
    fine, chips = shards(apart_x, apart_y, area, 640, 0.0028)
    data = mix(np.full((size, size, 3), (0.105, 0.245, 0.375), dtype=np.float32), (0.255, 0.485, 0.620), smoothstep(0.05, 0.55, v))
    data = mix(data, (0.550, 0.745, 0.820), smoothstep(0.5, 1.0, v))
    data *= (0.66 + 0.40 * planes + 0.20 * chips + 0.08 * ((col * 5 + row * 3) % 4 - 1.5) / 1.5)[..., None]
    data = mix(data, (0.80, 0.90, 0.94), np.clip(veins * 0.55 + fine * 0.22, 0, 1))
    half = np.where(v > NECK, 0.5 * (1 - (v - NECK) / (1 - NECK)), 0.5)      # mezza larghezza della faccia a quell'altezza
    grain, chip = noise3(spot, 190, 46, 2), noise3(spot, 70, 44, 2) - 0.5
    rim = np.maximum(1 - smoothstep(0.004, 0.038, half - np.abs(s - 0.5) + chip * 0.08),       # spigoli scheggiati
                     1 - smoothstep(0.002, 0.010, np.abs(v - NECK) + chip * 0.020))
    data = mix(data, (0.80, 0.90, 0.94), rim * 0.58) * (0.91 + 0.18 * grain)[..., None]
    rime = smoothstep(0.52, 0.72, noise3(spot, 24, 47, 3) + 0.34 * smoothstep(0.36, 0.0, v)
                      + 0.12 * (1 - smoothstep(0.0, 0.16, half - np.abs(s - 0.5))) + 0.22 * (grain - 0.5))
    return mix(data, (0.70, 0.81, 0.87), rime * (0.15 + 0.60 * grain))


def finish(bm: bmesh.types.BMesh, low: float, high: float, faceted: bool = False) -> bpy.types.Mesh:
    """Triangoli, facce piatte e colore dei vertici: blu da `low`, pieno da `high` (altezze in metri). Con `faceted` le
    faccette di lato sono più scure di quelle che guardano in su, ognuna col suo tono: il gruppo si legge anche da lontano."""
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    bm.normal_update()
    color = bm.loops.layers.float_color.new("Col")
    for face in bm.faces:
        face.smooth = False
        up = min(1.0, max(0.0, (face.normal.z + 0.05) / 0.80)) ** 1.5 if faceted else 1.0
        # il tono dipende dal verso della faccetta, non dal triangolo: i due triangoli di un lato restano uguali
        turn = math.atan2(face.normal.y, face.normal.x)
        tone = 0.90 + 0.14 * math.sin(turn * 3 + 1.0) * math.cos(turn * 2) if faceted else 1.0
        for loop in face.loops:
            k = min(1.0, max(0.0, (loop.vert.co.z - low) / (high - low)))
            clear = up + (1 - up) * 0.85 * k ** 2.5
            loop[color] = (*[min(1.0, (d + (1 - d) * k ** 0.8) * (s + (1 - s) * clear) * tone) for d, s in zip(DEEP, ASIDE)], 1.0)
    mesh = bpy.data.meshes.new("Crystals")
    bm.to_mesh(mesh)
    bm.free()
    if "custom_normal" in mesh.attributes:
        mesh.attributes.remove(mesh.attributes["custom_normal"])
    mesh.shade_flat()
    return mesh


def material(name: str, color: str = "", glowing: str = "", power: float = 0.0) -> bpy.types.Material:
    """Materiale col solo nome (gioco) o con le texture dentro (icona)."""
    made = bpy.data.materials.new(name)
    if color:
        nodes, links = made.node_tree.nodes, made.node_tree.links
        shader = next(n for n in nodes if n.type == "BSDF_PRINCIPLED")
        shader.inputs["Roughness"].default_value = 0.34
        for path, socket in ((color, "Base Color"), (glowing, "Emission Color")):
            image = nodes.new("ShaderNodeTexImage")
            image.image = bpy.data.images.load(os.path.abspath(path))
            links.new(image.outputs["Color"], shader.inputs[socket])
        shader.inputs["Emission Strength"].default_value = power
    return made


def export(path: str, parts: list) -> None:
    """parts = [(nome del nodo, mesh, materiale)]"""
    bpy.data.batch_remove(list(bpy.data.objects))
    total, corners = 0, []
    for name, mesh, slot in parts:
        mesh.materials.clear()
        mesh.materials.append(slot)
        if mesh.color_attributes:
            mesh.color_attributes.active_color_index = mesh.color_attributes.render_color_index = 0
        mesh.name = name
        bpy.context.scene.collection.objects.link(bpy.data.objects.new(name, mesh))
        mesh.calc_loop_triangles()
        total += len(mesh.loop_triangles)
        corners += [v.co[:] for v in mesh.vertices]
        print(f"PART {os.path.basename(path)} {name}: tris={len(mesh.loop_triangles)}")
    span = np.ptp(np.array(corners), axis=0)
    bpy.ops.export_scene.gltf(filepath=os.path.abspath(path), export_format="GLB", use_selection=False, export_yup=True,
                              export_apply=True, export_vertex_color="ACTIVE", export_all_vertex_colors=False)
    print(f"STATS {os.path.basename(path)} tris={total} misure={np.round(span, 2)}")


for kind in ("base", "small"):
    mesh = cluster(kind)
    export(f"{ORES}/ore_frost_{kind}_model_v01.glb", [("Crystals", mesh, material("ice"))])
if icon_path:
    painted = os.path.splitext(icon_path)[0] + "_albedo.png"
    save(painted, paint_shard())
    export(icon_path, [("Shard", shard_piece(), material("ice", painted, painted, 0.05))])

# --- Calcare con la neve dove guarda in su -------------------------------------------------------------------------
rng.seed(5)                 # le rocce escono uguali con o senza --icon
np.random.seed(5)
stone = load(STONE)
bm, size = stone["bm"], stone["color"].shape[0]
bm.normal_update()
uv = bm.loops.layers.uv.active
bmesh.ops.triangulate(bm, faces=bm.faces[:])
points = [m.translation for n, m in stone["empties"].items() if n.startswith("Ore_") and len(n) == 6]
weight, up, near = (np.zeros((size, size), dtype=np.float32) for _ in range(3))
welded = {}
for vert in bm.verts:       # normale media per posizione: il modello ha i vertici doppi agli spigoli
    welded.setdefault(tuple(round(c, 4) for c in vert.co), Vector()).__iadd__(sum((f.normal * f.calc_area() for f in vert.link_faces), Vector()))
for face in bm.faces:
    a, b, c = (np.array(loop[uv].uv[:]) * size - 0.5 for loop in face.loops)
    area = (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
    if abs(area) < 1e-9:
        continue
    lo = np.maximum(np.floor(np.minimum(np.minimum(a, b), c)).astype(int) - 1, 0)
    hi = np.minimum(np.ceil(np.maximum(np.maximum(a, b), c)).astype(int) + 2, size)
    ys, xs = np.mgrid[lo[1]:hi[1], lo[0]:hi[0]]
    w0 = ((b[0] - xs) * (c[1] - ys) - (b[1] - ys) * (c[0] - xs)) / area
    w1 = ((c[0] - xs) * (a[1] - ys) - (c[1] - ys) * (a[0] - xs)) / area
    w2 = 1 - w0 - w1
    hit = (w0 >= -0.03) & (w1 >= -0.03) & (w2 >= -0.03)
    normals = [welded[tuple(round(c, 4) for c in loop.vert.co)].normalized() for loop in face.loops]
    value = w0 * normals[0].z + w1 * normals[1].z + w2 * normals[2].z
    spot = np.stack([sum(w * loop.vert.co[k] for w, loop in zip((w0, w1, w2), face.loops)) for k in range(3)], -1)
    close = np.min([np.linalg.norm(spot - np.array(p[:]), axis=-1) for p in points], axis=0)
    window = (slice(lo[1], hi[1]), slice(lo[0], hi[0]))
    weight[window] = np.where(hit, 1, weight[window])
    up[window] = np.where(hit, value, up[window])
    near[window] = np.where(hit, 1 - np.clip(close / 0.34, 0, 1), near[window])
for _ in range(6):          # margini delle isole
    around = sum(np.roll(weight, s, axis) for s, axis in ((1, 0), (-1, 0), (1, 1), (-1, 1)))
    for layer in (up, near):
        spread = sum(np.roll(layer * weight, s, axis) for s, axis in ((1, 0), (-1, 0), (1, 1), (-1, 1)))
        layer[:] = np.where(weight > 0, layer, spread / np.maximum(around, 1))
    weight = np.maximum(weight, (around > 0).astype(np.float32))
rough_edge = noise(size, 26) * 0.5 + noise(size, 60) * 0.5
drift = noise(size, 7) * 0.6 + noise(size, 16) * 0.4                 # macchie larghe: dove la neve è sottile spunta la pietra
grey = stone["color"] @ np.array((0.3, 0.59, 0.11), dtype=np.float32)
relief = grey - blur(grey, 8)
snow = smoothstep(0.46, 0.60, up + rough_edge * 0.24 + drift * 0.30 - relief * 1.5)
cold = (stone["color"] * 0.55 + grey[..., None] * 0.45) * np.array((0.88, 0.99, 1.10), dtype=np.float32)
cold = mix(cold, (0.70, 0.86, 0.95), 0.55 * smoothstep(0.15, 0.85, near + rough_edge * 0.25))     # brina attorno ai cristalli
white = mix(np.full((size, size, 3), (0.80, 0.85, 0.91), dtype=np.float32), (0.60, 0.69, 0.79),     # avvallamenti azzurri
            0.75 * smoothstep(0.05, 0.70, noise(size, 12) * 0.7 - drift * 0.4 + rough_edge * 0.3))
white *= (1 + 0.06 * rough_edge + 1.1 * relief)[..., None]          # sotto la neve si legge ancora la pietra
save(f"{ROCKS}/rock_frost_albedo_v01.png", cold * (1 - snow[..., None]) + white * snow[..., None])


def boulder(kind: str, turn: float, scale: Vector) -> bpy.types.Mesh:
    less = decimated(bm.copy(), ROCK_FACES[kind])
    small = bpy.data.meshes.new("Rock")
    less.to_mesh(small)
    less.free()
    if "custom_normal" in small.attributes:
        small.attributes.remove(small.attributes["custom_normal"])
    small.set_sharp_from_angle(angle=math.radians(40))
    small.transform(Matrix.Rotation(turn, 4, "Z") @ Matrix.Diagonal((*scale, 1)))
    return small


# --- Rocce complete -------------------------------------------------------------------------------------------------
sockets = {n: m.copy() for n, m in stone["empties"].items() if n.startswith("Ore_")}
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=os.path.abspath(f"{ORES}/ore_frost_small_model_v01.glb"))
group = bmesh.new()         # il gruppo leggero anche sulla roccia grande: dalla camera di gioco non si distingue
group.from_mesh(next(o for o in bpy.data.objects if o.type == "MESH").data)
LAYOUT = {
    "base": (0.0, Vector((1, 1, 1)), (("Ore_01", 1.15), ("Ore_02", 0.95), ("Ore_03", 0.8), ("Ore_04", 0.7))),
    "small": (2.2, Vector((0.52, 0.46, 0.44)), (("Ore_01", 0.95), ("Ore_03", 0.6))),
}
for kind, (turn, scale, places) in LAYOUT.items():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    shape = Matrix.Rotation(turn, 4, "Z") @ Matrix.Diagonal((*scale, 1))
    joined = bmesh.new()
    for name, grow in places:
        socket = sockets[name]
        upward = (socket.to_3x3() @ Vector((0, 0, 1))).normalized()      # asse Y di Godot del punto = Z qui
        upward = (shape.to_3x3().inverted().transposed() @ upward).normalized()
        frame = Vector((0, 0, 1)).rotation_difference(upward).to_matrix().to_4x4() @ Matrix.Rotation(rng.uniform(0, 6.28), 4, "Z")
        spot = shape @ socket.translation - upward * 0.10 * grow
        piece = bpy.data.meshes.new("piece")
        group.to_mesh(piece)
        piece.transform(Matrix.Translation(spot) @ frame @ Matrix.Scale(grow, 4))
        joined.from_mesh(piece)
    crystals = bpy.data.meshes.new("Crystals")
    joined.to_mesh(crystals)
    joined.free()
    crystals.shade_flat()
    export(f"{ROCKS}/rock_frost_{kind}_model_v01.glb", [("Rock", boulder(kind, turn, scale), material("stone")), ("Crystals", crystals, material("ice"))])
