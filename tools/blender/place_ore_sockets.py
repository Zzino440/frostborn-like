"""Giacimento (roccia) v03: punti `Ore_NN` per i gruppi di cristalli che sporgono dalla roccia, senza scavare la pietra.

Uso (Blender headless, dopo finish_model.py --no-upright e slim_model.py):
  blender.exe --background --factory-startup --python tools/blender/place_ore_sockets.py -- <in.glb> <out.glb> [--ores 4] [--seed 3]

Un pezzo unico "Boulder" (origine al centro della base) e N punti "Ore_NN" figli: uno in cima e gli altri sui fianchi
della metà alta, girati attorno alla roccia (con la rotazione a caso del gioco almeno uno sta sempre dal lato della camera).
Il punto sta sulla superficie; asse Z di Blender (= Y di Godot) tra la normale media della zona e la verticale, così
il gruppo esce dalla roccia verso l'alto. Il gioco (deposit.gd) ci mette il gruppo e lo affonda un po'.
Attorno a ogni punto, --small (3) punti piccoli "Ore_NN_a/b/c" sulla superficie a 0,17–0,3 m, per i gruppetti che
legano i gruppi grandi alla roccia (spariscono con il loro punto).
Sostituisce split_deposit.py (cavità e vena per i grumi piccoli, roccia v02). Stampa "ORES" e "STATS".
"""
import math
import random
import sys

import bpy
from mathutils import Matrix, Vector
from mathutils.kdtree import KDTree

args = sys.argv[sys.argv.index("--") + 1:]
src, out = args[:2]
n_ores = int(args[args.index("--ores") + 1]) if "--ores" in args else 4
random.seed(int(args[args.index("--seed") + 1]) if "--seed" in args else 3)
n_small = int(args[args.index("--small") + 1]) if "--small" in args else 3

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
obj = [o for o in bpy.context.scene.objects if o.type == "MESH"][0]
bpy.context.view_layer.objects.active = obj
obj.select_set(True)
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
obj.name = obj.data.name = "Boulder"
me = obj.data
vs = [v.co for v in me.vertices]
lo = Vector((min(v.x for v in vs), min(v.y for v in vs), min(v.z for v in vs)))
hi = Vector((max(v.x for v in vs), max(v.y for v in vs), max(v.z for v in vs)))
base = Vector(((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, lo.z))
me.transform(Matrix.Translation(-base))
obj.location = base
bpy.context.view_layer.update()
height = hi.z - lo.z

# Normale media della zona (la superficie di TRELLIS è irregolare: una faccia sola dà direzioni a caso)
kd = KDTree(len(me.polygons))
for p in me.polygons:
    kd.insert(p.center, p.index)
kd.balance()


def area_normal(co, r=0.14):
    n = Vector()
    for _, i, _ in kd.find_range(co, r):
        p = me.polygons[i]
        n += p.normal * p.area
    return n.normalized()


cands = []
for p in me.polygons:
    if p.center.z < 0.45 * height:
        continue
    n = area_normal(p.center)
    cands.append((p.center.copy(), n))

top = max((c for c in cands if c[1].z > 0.7), key=lambda c: c[0].z - 0.3 * Vector((c[0].x, c[0].y)).length)
chosen = [top]
start = random.uniform(0, math.tau)
for k in range(n_ores - 1):   # fianchi: un punto per settore attorno alla roccia, il più alto con la normale ancora un po' in su
    a = start + k * math.tau / (n_ores - 1)
    d = Vector((math.cos(a), math.sin(a), 0))
    side = [c for c in cands if 0.25 < c[1].z < 0.75 and Vector((c[1].x, c[1].y)).normalized().dot(d) > 0.85
            and all((c[0] - o[0]).length > 0.35 for o in chosen)]
    if side:
        chosen.append(max(side, key=lambda c: c[0].z))

up = Vector((0, 0, 1))
all_pts = [c for c, _ in chosen]


def add_point(name, co, n):
    z = (n + up * 0.6).normalized()
    x = (Vector((1, 0, 0)) - z * z.x).normalized()
    e = bpy.data.objects.new(name, None)
    e.empty_display_size = 0.05
    e.matrix_world = Matrix.Translation(obj.matrix_world @ co) @ Matrix((x, z.cross(x), z)).transposed().to_4x4()
    bpy.context.scene.collection.objects.link(e)
    e.parent = obj
    e.matrix_parent_inverse = obj.matrix_world.inverted()


n_smalls = 0
for i, (co, n) in enumerate(chosen, 1):
    add_point(f"Ore_{i:02d}", co, n)
    # gruppetti: facce vicine, non troppo in basso, distanti tra loro e dagli altri punti
    near = [(c.copy(), area_normal(c)) for _, k, _ in kd.find_range(co, 0.3)
            for c in [me.polygons[k].center] if (c - co).length > 0.17 and c.z > 0.3 * height]
    random.shuffle(near)
    picked = []
    for c, cn in near:
        if len(picked) == n_small:
            break
        if cn.z > 0.1 and all((c - q).length > 0.16 for q in all_pts + [p for p, _ in picked]):
            picked.append((c, cn))
    for j, (c, cn) in enumerate(picked):
        add_point(f"Ore_{i:02d}_{'abc'[j]}", c, cn)
    all_pts += [p for p, _ in picked]
    n_smalls += len(picked)
print("SMALL", n_smalls)
print("ORES", len(chosen), [(tuple(round(c, 2) for c in co), round(n.z, 2)) for co, n in chosen])

bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", use_selection=False,
                          export_yup=True, export_apply=True, export_extras=True)
print(f"STATS tris={sum(len(p.vertices) - 2 for p in me.polygons)} size_m={hi.x - lo.x:.2f}x{hi.y - lo.y:.2f}x{height:.2f}")
