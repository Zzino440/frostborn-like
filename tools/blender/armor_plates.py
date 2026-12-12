"""Pezzi rigidi d'armatura sopra il guscio di un capo (bake_wear.py --pauldrons).

Il guscio nasce dalla pelle e non può avere piastre che sporgono: qui gli spallacci si costruiscono a parte, come
griglie proiettate dall'asse del braccio in T sul guscio (bordo pulito, non i triangoli del guscio) e scostate verso
fuori, con un bordo di spessore rivolto verso il corpo. Due lame per lato: la prima sulla spalla, la seconda sul
braccio, più fuori, che si sovrappone alla prima. Pesi copiati dal vertice del guscio più vicino e livellati su tutta
la lama (si muove quasi rigida). Tutto entra nella mesh del capo, stesso materiale: UV, bake e UltraTex li prendono
insieme al resto. Lunghezze in m sul corpo aperto (v07); spalla = coda dell'osso B-shoulder.
"""
import math

import bmesh
import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree

# (inizio e fine lungo il braccio dall'attacco della spalla, distanza dal guscio, arco massimo in gradi)
LAMES = ((-0.07, 0.05, 0.016, 100), (0.03, 0.12, 0.028, 110))
ROWS, COLS = 4, 6   # lungo il braccio, attorno al braccio (5×8: 400 triangoli, troppi)
RIM = 0.012         # spessore del bordo
FLAT = 0.6          # quanto i pesi della lama vanno verso la media (1 = rigida)


def pauldrons(obj):
    arm = bpy.data.objects["Armature"]
    joint = arm.matrix_world @ arm.data.bones["B-shoulder.L"].tail_local
    mw, inv = obj.matrix_world, obj.matrix_world.inverted()
    me = obj.data
    world = [mw @ v.co for v in me.vertices]
    tree = BVHTree.FromPolygons(world, [p.vertices[:] for p in me.polygons])
    kd = KDTree(len(world))
    for i, p in enumerate(world):
        kd.insert(p, i)
    kd.balance()
    weights = [{g.group: g.weight for g in v.groups} for v in me.vertices]

    bm = bmesh.new()
    bm.from_mesh(me)
    deform = bm.verts.layers.deform.verify()
    tris = 0
    for side in (1, -1):
        for x0, x1, off, arc in LAMES:
            grid, dirs = [], []
            for i in range(ROWS):
                x = joint.x + x0 + (x1 - x0) * i / (ROWS - 1)
                # vicino al collo l'arco si stringe: sennò la lama scende sul petto e sulla schiena
                t = min(1.0, max(0.0, (x - (joint.x - 0.07)) / 0.09))
                half = math.radians(60 + (arc - 60) * t)
                row, drow = [], []
                for k in range(COLS):
                    th = -half + 2 * half * k / (COLS - 1)
                    d = Vector((0.0, math.sin(th), math.cos(th)))
                    o = Vector((side * x, joint.y, joint.z))
                    hit = tree.ray_cast(o, d)[0]
                    if hit is None:
                        hit = tree.find_nearest(o + d * 0.1)[0]
                    row.append(hit + d * off)
                    drow.append(d)
                grid.append(row)
                dirs.append(drow)
            # pesi: vertice del guscio più vicino, poi verso la media della lama
            local = [[weights[kd.find(p)[1]] for p in row] for row in grid]
            mean = {}
            for row in local:
                for w in row:
                    for g, v in w.items():
                        mean[g] = mean.get(g, 0.0) + v / (ROWS * COLS)

            def mix(w):
                keys = set(w) | set(mean)
                return {g: (1 - FLAT) * w.get(g, 0.0) + FLAT * mean.get(g, 0.0) for g in keys}

            verts = [[None] * COLS for _ in range(ROWS)]
            for i in range(ROWS):
                for k in range(COLS):
                    v = bm.verts.new(inv @ grid[i][k])
                    for g, w in mix(local[i][k]).items():
                        if w > 1e-4:
                            v[deform][g] = w
                    verts[i][k] = v
            center = sum((p for row in grid for p in row), Vector()) / (ROWS * COLS)
            for i in range(ROWS - 1):
                for k in range(COLS - 1):
                    f = bm.faces.new((verts[i][k], verts[i + 1][k], verts[i + 1][k + 1], verts[i][k + 1]))
                    f.normal_update()
                    if (mw.to_3x3() @ f.normal).dot(dirs[i][k]) < 0:
                        f.normal_flip()
                    f.smooth = True
                    tris += 2
            # bordo: il contorno della griglia scende verso il corpo di RIM
            ring = ([(0, k) for k in range(COLS)] + [(i, COLS - 1) for i in range(1, ROWS)]
                    + [(ROWS - 1, k) for k in range(COLS - 2, -1, -1)] + [(i, 0) for i in range(ROWS - 2, 0, -1)])
            inner = {}
            for i, k in ring:
                v = bm.verts.new(inv @ (grid[i][k] - dirs[i][k] * RIM))
                for g, w in verts[i][k][deform].items():
                    v[deform][g] = w
                inner[(i, k)] = v
            for n in range(len(ring)):
                a, b = ring[n], ring[(n + 1) % len(ring)]
                f = bm.faces.new((verts[a[0]][a[1]], verts[b[0]][b[1]], inner[b], inner[a]))
                f.normal_update()
                mid = (grid[a[0]][a[1]] + grid[b[0]][b[1]]) / 2
                if (mw.to_3x3() @ f.normal).dot(mid - center) < 0:
                    f.normal_flip()
                tris += 2
    bm.to_mesh(me)
    bm.free()
    return tris
