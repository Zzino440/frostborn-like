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


# Gambe (bake_wear.py --knees --greaves, braghe huscarl). Asse della gamba = ginocchio (testa di B-shin) → caviglia
# (testa di B-foot); davanti = -y. Quote in m sul corpo aperto (v07): ginocchio a ~0,51, caviglia a ~0,07.
# (cima e fondo rispetto al ginocchio, distanza dal guscio ai bordi, cupola in più al centro, arco ±°, contorno tondo 0-1)
KNEE = (0.07, -0.065, 0.024, 0.024, 55, 1.0)    # bordo fuori dallo schiniere, cupola ~5 cm come nel concept
KNEE_GRID = (5, 5)
KNEE_FLAT = 0.3                                  # pesi quasi come la pelle: più rigida, in corsa si staccava dal ginocchio
GREAVE = (-0.05, -0.38, 0.012, 0.012, 60, 0.0)   # da sotto la ginocchiera a ~0,13 da terra (sopra le scarpe huscarl)
GREAVE_GRID = (5, 6)
GREAVE_FLAT = 0.85                               # quasi rigido sullo stinco


def _shell(obj):
    mw = obj.matrix_world
    me = obj.data
    world = [mw @ v.co for v in me.vertices]
    tree = BVHTree.FromPolygons(world, [p.vertices[:] for p in me.polygons])
    kd = KDTree(len(world))
    for i, p in enumerate(world):
        kd.insert(p, i)
    kd.balance()
    return tree, kd, [{g.group: g.weight for g in v.groups} for v in me.vertices]


def _leg_lame(bm, deform, obj, shell, side, spec, grid_size, flat):
    """Una lama davanti alla gamba: griglia proiettata dall'asse sul guscio, scostata di off + dome al centro."""
    tree, kd, weights = shell
    mw, inv = obj.matrix_world, obj.matrix_world.inverted()
    arm = bpy.data.objects["Armature"]
    bone = lambda n: arm.matrix_world @ arm.data.bones[n].head_local
    knee, ankle = bone("B-shin.L"), bone("B-foot.L")
    knee.x, ankle.x = side * knee.x, side * ankle.x
    axis = (ankle - knee).normalized()
    front = Vector((0.0, -1.0, 0.0))
    front = (front - axis * front.dot(axis)).normalized()
    across = axis.cross(front)
    top, bottom, off, dome, arc, roundness = spec
    rows, cols = grid_size
    z0, z1 = knee.z + top, knee.z + bottom  # quote rispetto al ginocchio (positivo = sopra)
    grid, dirs = [], []
    for i in range(rows):
        z = z0 + (z1 - z0) * i / (rows - 1)
        o = knee + axis * ((knee.z - z) / max(1e-6, -axis.z))
        row, drow = [], []
        r = -1 + 2 * i / (rows - 1)
        width = 1 - roundness * (1 - math.sqrt(max(0.0, 1 - 0.75 * r * r)))  # ai capi il contorno si stringe
        for k in range(cols):
            u = -1 + 2 * k / (cols - 1)
            th = math.radians(arc) * u * width
            d = front * math.cos(th) + across * math.sin(th)
            hit = tree.ray_cast(o, d)[0]
            if hit is None:
                hit = tree.find_nearest(o + d * 0.1)[0]
            row.append(hit + d * (off + dome * max(0.0, 1 - r * r) * max(0.0, 1 - u * u)))
            drow.append(d)
        grid.append(row)
        dirs.append(drow)
    local = [[weights[kd.find(p)[1]] for p in row] for row in grid]
    mean = {}
    for row in local:
        for w in row:
            for g, v in w.items():
                mean[g] = mean.get(g, 0.0) + v / (rows * cols)
    verts = [[None] * cols for _ in range(rows)]
    for i in range(rows):
        for k in range(cols):
            v = bm.verts.new(inv @ grid[i][k])
            w = local[i][k]
            for g in set(w) | set(mean):
                x = (1 - flat) * w.get(g, 0.0) + flat * mean.get(g, 0.0)
                if x > 1e-4:
                    v[deform][g] = x
            verts[i][k] = v
    center = sum((p for row in grid for p in row), Vector()) / (rows * cols)
    tris = 0
    for i in range(rows - 1):
        for k in range(cols - 1):
            f = bm.faces.new((verts[i][k], verts[i + 1][k], verts[i + 1][k + 1], verts[i][k + 1]))
            f.normal_update()
            if (mw.to_3x3() @ f.normal).dot(dirs[i][k]) < 0:
                f.normal_flip()
            f.smooth = True
            tris += 2
    ring = ([(0, k) for k in range(cols)] + [(i, cols - 1) for i in range(1, rows)]
            + [(rows - 1, k) for k in range(cols - 2, -1, -1)] + [(i, 0) for i in range(rows - 2, 0, -1)])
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
    return tris


def leg_plates(obj, knees=True, greaves=True):
    """Ginocchiere a cupola e schinieri sopra il guscio delle braghe. Restituisce (tris ginocchiere, tris schinieri)."""
    shell = _shell(obj)
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    deform = bm.verts.layers.deform.verify()
    tk = tg = 0
    for side in (1, -1):
        if greaves:  # prima lo schiniere: la ginocchiera gli si sovrappone sopra
            tg += _leg_lame(bm, deform, obj, shell, side, GREAVE, GREAVE_GRID, GREAVE_FLAT)
        if knees:
            tk += _leg_lame(bm, deform, obj, shell, side, KNEE, KNEE_GRID, KNEE_FLAT)
    bm.to_mesh(obj.data)
    bm.free()
    return tk, tg


# Braccia (bake_wear.py --bracers, bracciali huscarl), braccia in T col dorso della mano in alto (+z). Asse
# dell'avambraccio = gomito (testa di B-forearm) → polso (testa di B-hand); della mano = polso → coda di B-hand.
# (da, a: metri lungo l'asse dal polso, negativi verso il gomito; distanza dal guscio ai bordi; cupola al centro;
#  arco ±° attorno al dorso; contorno tondo 0-1)
BRACER_LAME = (-0.10, -0.012, 0.014, 0.006, 85, 0.0)  # lama bassa del bracciale, sopra il tubo, fino al polso
BRACER_RIM = (None, 0.016, 0.007, 0.0, 178, 0.0)      # costa del bordo in cima al tubo (da = inizio del guscio)
HAND_PLATE = (0.012, 0.072, 0.009, 0.006, 55, 0.5)    # piastra del dorso della mano, fino alle nocche
BRACER_GRID, RIM_GRID, HAND_GRID = (5, 7), (2, 14), (4, 5)
BRACER_FLAT, HAND_FLAT = 0.85, 0.9                    # quasi rigide sull'avambraccio e sulla mano
# falangi (dita coperte): (da, a: frazioni dell'osso; distanza dal guscio; cupola; arco ±°; contorno tondo)
FINGER_PLATE = (0.12, 0.92, 0.004, 0.002, 70, 0.3)
FINGER_GRID, FINGER_RIM = (2, 3), 0.005
FINGERS = ("indexFinger", "middleFinger", "ringFinger", "pinky")


def _arm_lame(bm, deform, obj, shell, start, end, spec, grid_size, flat, bone=None):
    """Una lama sul dorso del braccio: griglia proiettata dall'asse start→end sul guscio, scostata di off + dome.
    `bone`: tutta sull'osso (falangi), invece dei pesi del guscio."""
    tree, kd, weights = shell
    mw, inv = obj.matrix_world, obj.matrix_world.inverted()
    axis = (end - start).normalized()
    front = Vector((0.0, 0.0, 1.0))
    front = (front - axis * front.dot(axis)).normalized()
    across = axis.cross(front)
    a0, a1, off, dome, arc, roundness = spec
    rows, cols = grid_size
    grid, dirs = [], []
    for i in range(rows):
        o = start + axis * (a0 + (a1 - a0) * i / (rows - 1))
        row, drow = [], []
        r = -1 + 2 * i / (rows - 1)
        width = 1 - roundness * (1 - math.sqrt(max(0.0, 1 - 0.75 * r * r)))
        for k in range(cols):
            u = -1 + 2 * k / (cols - 1)
            th = math.radians(arc) * u * width
            d = front * math.cos(th) + across * math.sin(th)
            hit = tree.ray_cast(o, d)[0]
            if hit is None:
                hit = tree.find_nearest(o + d * 0.1)[0]
            row.append(hit + d * (off + dome * max(0.0, 1 - r * r) * max(0.0, 1 - u * u)))
            drow.append(d)
        grid.append(row)
        dirs.append(drow)
    local = [[weights[kd.find(p)[1]] for p in row] for row in grid]
    mean = {}
    for row in local:
        for w in row:
            for g, v in w.items():
                mean[g] = mean.get(g, 0.0) + v / (rows * cols)
    verts = [[None] * cols for _ in range(rows)]
    for i in range(rows):
        for k in range(cols):
            v = bm.verts.new(inv @ grid[i][k])
            w = {obj.vertex_groups[bone].index: 1.0} if bone else local[i][k]
            for g in set(w) | (set() if bone else set(mean)):
                x = w.get(g, 0.0) if bone else (1 - flat) * w.get(g, 0.0) + flat * mean.get(g, 0.0)
                if x > 1e-4:
                    v[deform][g] = x
            verts[i][k] = v
    center = sum((p for row in grid for p in row), Vector()) / (rows * cols)
    tris = 0
    for i in range(rows - 1):
        for k in range(cols - 1):
            f = bm.faces.new((verts[i][k], verts[i + 1][k], verts[i + 1][k + 1], verts[i][k + 1]))
            f.normal_update()
            if (mw.to_3x3() @ f.normal).dot(dirs[i][k]) < 0:
                f.normal_flip()
            f.smooth = True
            tris += 2
    ring = ([(0, k) for k in range(cols)] + [(i, cols - 1) for i in range(1, rows)]
            + [(rows - 1, k) for k in range(cols - 2, -1, -1)] + [(i, 0) for i in range(rows - 2, 0, -1)])
    inner = {}
    for i, k in ring:
        v = bm.verts.new(inv @ (grid[i][k] - dirs[i][k] * (FINGER_RIM if bone else RIM)))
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
    return tris


def arm_plates(obj, fingers=False):
    """Bracciali: lama bassa sul tubo, costa del bordo in cima e piastra del dorso della mano, per lato.
    Restituisce i triangoli aggiunti."""
    shell = _shell(obj)
    arm = bpy.data.objects["Armature"]
    world = [obj.matrix_world @ v.co for v in obj.data.vertices]
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    deform = bm.verts.layers.deform.verify()
    tris = 0
    for side, s in ((1, "L"), (-1, "R")):
        elbow = arm.matrix_world @ arm.data.bones["B-forearm." + s].head_local
        wrist = arm.matrix_world @ arm.data.bones["B-hand." + s].head_local
        tip = arm.matrix_world @ arm.data.bones["B-hand." + s].tail_local
        top = min(abs(p.x) for p in world if p.x * side > 0)  # inizio del guscio lungo il braccio
        fore = (wrist - elbow).normalized()
        # sull'asse dell'avambraccio le quote sono dal polso: la costa parte dall'inizio del guscio
        rim = (-(abs(wrist.x) - top) + 0.002, -(abs(wrist.x) - top) + BRACER_RIM[1]) + BRACER_RIM[2:]
        tris += _arm_lame(bm, deform, obj, shell, wrist, wrist + fore, BRACER_LAME, BRACER_GRID, BRACER_FLAT)
        tris += _arm_lame(bm, deform, obj, shell, wrist, wrist + fore, rim, RIM_GRID, BRACER_FLAT)
        tris += _arm_lame(bm, deform, obj, shell, wrist, tip, HAND_PLATE, HAND_GRID, HAND_FLAT)
        if fingers:  # una piastra per falange, rigida sul suo osso (dita «a scaglie» dei guanti d'armatura)
            bones = ["B-%s0%d.%s" % (f, n, s) for f in FINGERS for n in (1, 2, 3)] + ["B-thumb0%d.%s" % (n, s) for n in (2, 3)]
            for name in bones:
                b = arm.data.bones.get(name)
                if b is None or name not in obj.vertex_groups:
                    continue
                head, tail = arm.matrix_world @ b.head_local, arm.matrix_world @ b.tail_local
                length = (tail - head).length
                spec = (FINGER_PLATE[0] * length, FINGER_PLATE[1] * length) + FINGER_PLATE[2:]
                tris += _arm_lame(bm, deform, obj, shell, head, tail, spec, FINGER_GRID, 1.0, bone=name)
    bm.to_mesh(obj.data)
    bm.free()
    return tris
