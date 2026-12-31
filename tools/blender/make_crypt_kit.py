"""Pezzi delle tombe in fondo alle cripte (docs/dungeon.md → «Cripte»): quello che dice di chi è la bara prima che si apra. Le porte del
Portachiusa, i graffi dello Scarno, le bende del Veglio, le catene dei Legati; più chi le radici si sono preso e il legno marcio.
Stesse regole del kit comune (make_barrow_kit.py: colori dei vertici, assi, origini), in un file suo. I pezzi che cominciano per `wall_` stanno
appesi a un muro e si abbassano con lui (BarrowRoom._faces_south).
Uso: blender --background --factory-startup --python tools/blender/make_crypt_kit.py -- <uscita.glb>
"""
import os
import sys

import bpy

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sys.dont_write_bytecode = True
from barrow_kit import core
from barrow_kit.core import *
from barrow_kit.dead import QUARTER, links, prone
from barrow_kit.props import candle, plank_box

LINK = 0.125                      # metri fra un anello e il successivo: grossi, si devono vedere dalla camera di gioco


# --- il Portachiusa: porte che non danno da nessuna parte ----------------------------------------------------------------------------------

def plank(p, a, b, wide, thick=0.05, mat="old_oak", tint=None, up=UP, broken=False, keep=None):
    """Asse da `a` a `b`, larga `wide`; `up` = da che parte guarda la faccia larga, `broken` = finisce in una scheggia."""
    a, b, up = Vector(a), Vector(b), Vector(up)
    d = b - a
    side = up.cross(d).normalized()
    face = d.normalized().cross(side) * -1.0
    frame = Matrix((side, d.normalized(), face)).transposed().to_4x4()
    tint = rng.uniform(0.2, 0.9) if tint is None else tint
    p.block((0, 0, 0), (wide, d.length, thick), matrix=Matrix.Translation((a + b) / 2) @ frame, bevel=0.01, jitter=0.006, mat=mat, tint=tint, keep=keep)
    if broken:
        for x, long in ((-0.3, 0.16), (0.02, 0.26), (0.3, 0.1)):
            foot = b + side * wide * x - d.normalized() * 0.02
            p.loft([[foot + side * wide * 0.16 * s + face * thick * 0.42 * t for s, t in ((-1, -1), (1, -1), (1, 1), (-1, 1))], [foot + d.normalized() * long] * 4],
                   plain(1.0, tint), mat=mat)


def doors():
    p = Piece("wall_door", atlas=True, wall=True)             # due battenti chiusi, la sbarra, due assi inchiodate sopra
    for side in (-1, 1):
        plank_box(p, (side * 0.88, -0.11, 1.09), (0.19, 0.24, 2.2), 0.35, "old_oak", keep=SEEN)
    plank_box(p, (0, -0.12, 2.27), (2.12, 0.28, 0.2), 0.45, "old_oak", keep=SEEN)
    for i in range(8):
        plank_box(p, (-0.7 + 0.2 * i, -0.06 - 0.012 * (i % 3), 1.08), (0.19, 0.07, 2.12 - 0.03 * (i % 2)), rng.uniform(0.25, 0.95), keep=FACE, bevel=0.008)
    for z in (0.42, 1.72):
        for side in (-1, 1):
            p.block((side * 0.41, -0.125, z), (0.72, 0.03, 0.09), bevel=0.006, jitter=0.0, mat="iron", tint=0.7, keep=SEEN)
    plank_box(p, (0.02, -0.2, 1.02), (1.96, 0.13, 0.19), 0.8, keep=SEEN, bevel=0.018)
    for side in (-1, 1):
        p.block((side * 0.6, -0.21, 1.0), (0.09, 0.17, 0.27), bevel=0.01, jitter=0.0, mat="iron", tint=0.5, keep=SEEN)
    plank(p, (-0.86, -0.17, 1.95), (0.8, -0.17, 1.42), 0.17, 0.045, tint=0.7, up=FRONT)
    plank(p, (-0.8, -0.17, 0.3), (0.84, -0.17, 0.66), 0.16, 0.045, tint=0.3, up=FRONT)
    p.done()

    p = Piece("door_down", 0.5, atlas=True)                   # un battente a terra, sfondato: chi l'ha buttato giù ci è passato in mezzo
    lean = Matrix.Rotation(0.05, 4, "Y")
    def at(x, y, z):
        return lean @ Vector((x, y, z))
    for i, (low, high, snapped) in enumerate(((-1.08, 1.06, False), (-1.06, 1.08, False), (-1.08, 0.16, True), (-1.05, -0.28, True), (-1.07, 1.05, False))):
        plank(p, at(-0.42 + i * 0.21, low, 0.075), at(-0.42 + i * 0.21, high, 0.075 + 0.01 * (i % 2)), 0.2, 0.06, "oak", 0.3 + 0.13 * i, broken=snapped)
    for y in (-0.75, 0.72):
        p.block((0, 0, 0), (0.98 if y < 0 else 0.62, 0.09, 0.03), matrix=Matrix.Translation(at(0.0 if y < 0 else -0.18, y, 0.125)) @ lean, bevel=0.006, jitter=0.0, mat="iron", tint=0.7)
    plank(p, (0.32, 0.5, 0.05), (0.98, 0.98, 0.04), 0.18, 0.055, "oak", 0.6, broken=True)
    plank(p, (-0.95, -0.35, 0.04), (-0.62, -0.98, 0.05), 0.16, 0.055, "oak", 0.45, broken=True)
    for x, y, s in ((0.55, 0.2, 0.15), (0.12, 0.5, 0.11), (-0.72, 0.3, 0.12), (0.72, -0.72, 0.13)):
        plank(p, (x, y, 0.03), (x + rng.uniform(-s, s), y + s, 0.035), 0.05, 0.03, "oak", 0.9)
    p.done(1.0)


# --- lo Scarno: ci si gratta le unghie ----------------------------------------------------------------------------------------------------

def scratch(p, start, turn, long, bend, wide):
    """Un'unghiata nella pietra: l'orlo chiaro dove si è scheggiata, il solco scuro in mezzo, che si assottiglia."""
    path = []
    for k in range(8):
        t = k / 7
        a = turn + bend * (t - 0.5)
        path.append(Vector(start) + Vector((math.cos(a), math.sin(a), 0)) * long * (t - 0.5))
    way = [(path[min(k + 1, 7)] - path[max(k - 1, 0)]).normalized().cross(UP) for k in range(8)]
    fat = [math.sin(min(k / 7 * 1.25 + 0.12, 1.0) * math.pi) ** 0.6 for k in range(8)]
    for z, w, light, mat in ((0.02, wide, 0.62, "bone"), (0.025, wide * 0.5, 0.1, "slag")):
        p.grid([[q - s * w * f * 0.5 + UP * z, q + s * w * f * 0.5 + UP * z] for q, s, f in zip(path, way, fat)], plain(light, 0.6), mat=mat, plan=(0.8, 0.8))


def claws():
    p = Piece("claws", 0.5, atlas=True)
    for x, y, turn, long in ((-0.1, 0.35, 1.35, 1.25), (0.3, -0.45, 1.95, 1.0)):
        side = Vector((math.sin(turn), -math.cos(turn), 0))
        for i in range(4):
            slip = (i - 1.5) * 0.125
            scratch(p, Vector((x, y, 0)) + side * slip + Vector((math.cos(turn), math.sin(turn), 0)) * rng.uniform(-0.09, 0.09), turn + rng.uniform(-0.05, 0.05),
                    long * (0.82, 1.0, 0.95, 0.7)[i], 0.35, 0.08)
    p.done(shade=0)


# --- il Veglio: bende --------------------------------------------------------------------------------------------------------------------

def band(p, path, wide, value, across, both=False):
    """Una striscia di lino lungo `path`; `across` = di traverso, in ogni punto. La trama è quella della cera, liscia: il riquadro del lino ha già i
    giri di una fasciatura, e una striscia sola sembrava una corda a righe."""
    for a in range(0, len(path) - 1, 4):       # ogni quattro punti ricomincia: su tutta la striscia si tirava
        part = range(a, min(a + 5, len(path)))
        p.grid([[path[k] - across[k] * wide / 2, path[k], path[k] + across[k] * wide / 2] for k in part], value, mat="wax", fit=(0.45, 1.0), both=both)


def linens():
    for n, (many, seed) in enumerate(((9, 0.0), (8, 7.0))):   # stese ad asciugare su un palo, lunghe e corte
        p = Piece("wall_linen_%d" % n, atlas=True, wall=True)
        p.tube([(-0.98, -0.16, 2.2), (0.0, -0.17, 2.17), (0.98, -0.16, 2.21)], 0.027, 5, plain(1.0, 0.5), mat="old_oak")
        for side in (-1, 1):
            p.tube([(side * 0.8, 0.0, 2.16), (side * 0.8, -0.2, 2.16)], 0.024, 4, plain(1.0, 0.4), mat="iron")
        for i in range(many):
            x = -0.85 + 1.7 * (i + 0.5) / many + rng.uniform(-0.04, 0.04)
            wide, long = rng.uniform(0.11, 0.17), rng.uniform(0.7, 1.95)
            low = max(2.19 - long, 0.55)              # più su del moncone che resta quando il muro si abbassa: spariscono con lui (BarrowRoom.hung)
            sway, turn = rng.uniform(-0.06, 0.06), rng.uniform(-0.5, 0.5)
            path, across = [], []
            for k in range(9):
                t = k / 8
                path.append(Vector((x + sway * t * t + 0.018 * lump((x * 5, 0, t * 4), seed), -0.2 - 0.035 * math.sin(t * 5 + i) - 0.03 * t, 2.2 + (low - 2.2) * t)))
                a = turn * t + 0.35 * lump((x * 3, 2.0, t * 3), seed)
                across.append(Vector((math.cos(a), math.sin(a), 0)))
            band(p, path, wide, plain(0.9, rng.uniform(0.35, 0.95)), across)
            p.grid([[path[0] + Vector((s * wide / 2, 0.0, 0.0)), path[0] + Vector((s * wide / 2, 0.055, 0.03)), path[0] + Vector((s * wide / 2, 0.09, -0.06))] for s in (-1, 1)],
                   plain(0.95, 0.7), mat="wax", fit=(0.45, 0.2), both=True)          # dove passa sopra il palo
        p.done(1.0, shade=1.0)

    p = Piece("linen_floor", 0.5, atlas=True)                 # un rotolo che si è disfatto
    path, across = [], []
    for k in range(17):
        t = k / 16
        path.append(Vector((-1.05 + 2.0 * t, 0.34 * math.sin(t * 5.4), 0.028 + 0.02 * max(math.sin(t * 19.0), 0.0))))
    for k in range(17):
        way = (path[min(k + 1, 16)] - path[max(k - 1, 0)]).normalized()
        across.append((UP.cross(way) + UP * 0.12 * math.sin(k * 1.7)).normalized())
    band(p, path[::-1], 0.15, plain(1.0, 0.75), across[::-1])
    end = path[-1] + Vector((0.06, 0.0, 0.075))
    p.lathe([(0.001, -0.075), (0.092, -0.075), (0.097, 0.0), (0.092, 0.075), (0.001, 0.075)], 9, plain(1.0, 0.6), mat="linen", matrix=place(end, rz=0.35, rx=QUARTER))
    p.lathe([(0.028, -0.08), (0.028, 0.08)], 5, plain(0.25, 0.1), mat="slag", matrix=place(end, rz=0.35, rx=QUARTER))
    p.done(1.0)

    p = Piece("dead_wrapped", 0.5, atlas=True)                # fasciato dalla testa ai piedi, su una barella di assi; la testa a nord
    for x in (-0.21, 0.0, 0.21):
        plank(p, (x, -1.05, 0.27), (x + 0.01, 1.04 - 0.05 * abs(x), 0.27), 0.2, 0.05, "oak", rng.uniform(0.3, 0.9))
    for y in (-0.72, 0.68):
        plank_box(p, (0, y, 0.2), (0.74, 0.11, 0.08), 0.4)
        for side in (-1, 1):
            plank_box(p, (side * 0.3, y, 0.08), (0.09, 0.1, 0.2), 0.3)
    body = ((-0.93, 0.085, 0.12), (-0.86, 0.105, 0.125), (-0.76, 0.1, 0.085), (-0.56, 0.12, 0.09), (-0.42, 0.135, 0.1), (-0.2, 0.17, 0.115), (-0.06, 0.185, 0.115), (0.12, 0.175, 0.11),
            (0.32, 0.21, 0.13), (0.48, 0.225, 0.125), (0.56, 0.17, 0.1), (0.61, 0.085, 0.085), (0.67, 0.098, 0.105), (0.78, 0.108, 0.118), (0.87, 0.085, 0.095), (0.91, 0.03, 0.03))
    def girth(y):
        for (y0, a0, b0), (y1, a1, b1) in zip(body, body[1:]):
            if y <= y1:
                t = (y - y0) / (y1 - y0)
                return a0 + (a1 - a0) * t, b0 + (b1 - b0) * t
        return body[-1][1:]
    y, k = -0.93, 0
    while y < 0.86:                                           # una fascia dopo l'altra, storte, ognuna sopra il bordo di quella prima
        step = rng.uniform(0.085, 0.125)
        tilt, tint = 0.16 * (1 if k % 2 else -1) + rng.uniform(-0.05, 0.05), rng.uniform(0.3, 0.95)
        rings = []
        for at, more in ((y - 0.02, 1.0), (y + step * 0.6, 1.07), (y + step, 1.05)):
            a, b = girth(min(max(at, -0.93), 0.9))
            rings.append([Vector((math.cos(q) * a * more, at + tilt * math.cos(q) * a, 0.3 + b + math.sin(q) * b * more)) for q in (i / 9 * TAU for i in range(9))])
        p.loft(rings[::-1], plain(1.0, tint), mat="linen")
        y, k = y + step, k + 1
    p.lathe([(0.09, 0.0), (0.06, 0.028), (0.001, 0.036)], 9, plain(1.0, 0.7), mat="linen", matrix=place((0, 0.86, 0.4), rx=-QUARTER))
    p.lathe([(0.088, 0.0), (0.06, 0.02), (0.001, 0.028)], 9, plain(0.9, 0.5), mat="linen", matrix=place((0, -0.93, 0.42), rx=QUARTER))
    for side, y in ((-1, 0.15), (1, -0.35)):                  # due capi che pendono dalle assi
        path = [Vector((side * x, y + 0.03 * j, z)) for j, (x, z) in enumerate(((0.16, 0.47), (0.27, 0.37), (0.35, 0.315), (0.375, 0.2), (0.39, 0.06)))]
        band(p, path if side < 0 else path[::-1], 0.12, plain(1.0, 0.85), [Vector((0, 1, 0.0))] * 5)
    for x, y, h in ((-0.52, 0.86, 0.17), (-0.6, 0.72, 0.1), (0.55, 0.9, 0.13)):
        candle(p, x, y, 0.0, h, 0.03, h != 0.1)
    p.done(1.0)


# --- i Legati: la catena ------------------------------------------------------------------------------------------------------------------

def run(p, path, r=0.017):
    """Catena lungo una linea di punti, un anello di taglio e uno di faccia."""
    path = [Vector(q) for q in path]
    ways = [0.0]
    for a, b in zip(path, path[1:]):
        ways.append(ways[-1] + (b - a).length)
    def at(d):
        for k in range(len(path) - 1):
            if d <= ways[k + 1] or k == len(path) - 2:
                return path[k].lerp(path[k + 1], (d - ways[k]) / max(ways[k + 1] - ways[k], 1e-6))
    many = int(ways[-1] / LINK)
    for i in range(many):
        c, d = at((i + 0.5) * LINK), (at((i + 0.9) * LINK) - at((i + 0.1) * LINK)).normalized()
        m = Matrix.Translation(c) @ d.to_track_quat("Z", "Y").to_matrix().to_4x4() @ Matrix.Rotation(QUARTER * (i % 2) + 0.5, 4, "Z")
        p.tube([m @ Vector(v) for v in ((0.034, 0, -0.05), (0.022, 0, 0.074), (-0.022, 0, 0.074), (-0.034, 0, -0.05), (0.034, 0, -0.05))], r, 3, plain(1.0, 0.7), mat="iron", cap=False)


def shackle(p, m, r=0.075, open_=True):
    """Un ceppo di ferro, aperto."""
    rings = []
    for k in range(9 if open_ else 10):
        a = (0.35 if open_ else 0.0) + k / 9 * TAU * (0.86 if open_ else 1.0)
        out = Vector((math.cos(a), math.sin(a), 0))
        rings.append([m @ (out * (r + d) + UP * z) for d, z in ((0.0, -0.03), (0.018, -0.03), (0.018, 0.03), (0.0, 0.03))])
    p.loft(rings, plain(1.0, 0.7), mat="iron")


def curl(a, b, sweep, waves, n=16, z=0.03):
    """Da `a` a `b` per terra, a onde."""
    a, b = Vector((*a, 0)), Vector((*b, 0))
    side = (b - a).normalized().cross(UP)
    return [a.lerp(b, k / n) + side * sweep * math.sin(k / n * math.pi * waves) + UP * z for k in range(n + 1)]


def chains():
    p = Piece("wall_chains", atlas=True, wall=True)           # due anelli nel muro, due catene fino a terra coi ceppi aperti
    for x, z, end in ((-0.52, 1.98, (-0.75, -0.85)), (0.46, 1.86, (0.28, -1.02))):
        p.lathe([(0.1, 0.0), (0.095, 0.03), (0.001, 0.036)], 7, plain(1.0, 0.6), mat="iron", matrix=place((x, -0.01, z), rx=QUARTER))
        shackle(p, place((x, -0.07, z - 0.03), ry=QUARTER), 0.045, False)
        run(p, [(x, -0.09, z - 0.09), (x + 0.02, -0.1, 0.9), (x, -0.13, 0.14)] + curl((x, -0.16), end, 0.09, 1.6, 6, 0.035))
        shackle(p, place((end[0], end[1] - 0.08, 0.05), rz=x * 3, rx=0.2), 0.08)
    p.done()

    p = Piece("chain_floor", 0.5, atlas=True)                 # quel che resta di una catena, coi suoi due ceppi
    run(p, curl((-1.25, -0.3), (1.2, 0.35), 0.4, 2.2))
    shackle(p, place((-1.35, -0.33, 0.05), rz=2.6, rx=0.15), 0.085)
    shackle(p, place((1.3, 0.38, 0.05), rz=-0.4, rx=-0.15), 0.085)
    p.done(1.0)

    p = Piece("gallows", 0.5, atlas=True)                     # la forca: una trave, una catena sola per due colli
    for side in (-1, 1):
        p.block((side * 0.95, 0, 1.3), (0.2, 0.2, 2.7), tilt=0.0, rot=0.1 * side, bevel=0.025, jitter=0.012, mat="old_oak", tint=0.4, taper=(0.86, 0.86))
        plank(p, (side * 0.93, -0.02, 1.95), (side * 0.42, -0.02, 2.5), 0.13, 0.1, "old_oak", 0.6, up=FRONT)
        for k in range(4):
            a = k * 1.7 + side
            p.rock((side * 0.95 + math.cos(a) * 0.2, math.sin(a) * 0.2, 0.05), (0.24, 0.2, 0.17), cuts=0, rough=0.12, rot=a, mat="slag", tint=0.8)
    p.block((0, 0, 2.66), (2.5, 0.19, 0.2), bevel=0.03, jitter=0.014, mat="old_oak", tint=0.55)
    for x in (-0.36, 0.4):
        run(p, [(x, -0.02, 2.56), (x + 0.01, -0.03, 1.55)])
        shackle(p, place((x + 0.01, -0.03, 1.42), rx=0.25, rz=x * 2), 0.11)
    links_over = [(-0.36, -0.13, 2.62), (-0.3, -0.12, 2.79), (0.0, 0.0, 2.8), (0.34, -0.12, 2.79), (0.4, -0.13, 2.62)]
    run(p, links_over)
    p.done(1.0)


# --- le terre ----------------------------------------------------------------------------------------------------------------------------

def lands():
    p = Piece("dead_rooted", 0.5, atlas=True)                 # le radici se lo sono preso
    prone(p, gone={(2, 1), (3, -1)}, light=0.85)
    for start, over, end, r in (((-0.95, 0.75), (-0.1, 0.25, 0.33), (0.75, -0.35), 0.055), ((-0.9, 0.15), (0.05, -0.12, 0.31), (0.85, 0.2), 0.045), ((0.8, 0.9), (0.1, 0.42, 0.3), (-0.65, -0.1), 0.05),
                                ((-0.75, -0.55), (0.02, -0.6, 0.24), (0.7, -0.95), 0.05), ((0.95, -0.55), (0.25, -0.9, 0.17), (-0.55, -1.25), 0.04), ((-0.55, 1.05), (0.05, 0.62, 0.3), (0.6, 0.55), 0.035)):
        top = Vector(over)
        a, b = Vector((*start, -0.05)), Vector((*end, -0.05))
        path = []
        for k in range(9):
            t = k / 8
            q = a * (1 - t) ** 2 + (top * 2 - (a + b) * 0.5) * 2 * t * (1 - t) + b * t * t
            path.append(q + Vector((0.05 * math.sin(k * 1.9 + r * 90), 0.05 * math.cos(k * 1.5 + r * 60), 0)))
        p.tube(path, [r * (1.15 - 0.75 * k / 8) for k in range(9)], 5, lambda c, n: (0.55 + 0.45 * max(n.z, 0.0), 0.5, 0.0), mat="bark")
    for x, y, s in ((-0.42, 0.32, 1.0), (-0.52, 0.22, 0.7), (0.46, -0.1, 0.85), (0.3, -1.02, 0.75), (0.4, -1.1, 0.55)):
        p.lathe([(0.018 * s, 0.0), (0.014 * s, 0.09 * s)], 5, plain(0.95, 0.8), at=(x, y, 0.0), mat="linen")
        p.lathe([(0.055 * s, 0.075 * s), (0.05 * s, 0.1 * s), (0.026 * s, 0.13 * s), (0.001, 0.14 * s)], 7, plain(1.0, 0.7), at=(x, y, 0.0), mat="cap", wobble=0.08)
    p.done(1.0)

    p = Piece("timber_down", 0.5, atlas=True)                 # puntelli marci venuti giù
    plank(p, (-1.25, -0.45, 0.13), (0.95, 0.4, 0.16), 0.24, 0.2, "old_oak", 0.25, broken=True)
    plank(p, (-0.55, 0.95, 0.12), (0.35, -0.35, 0.36), 0.22, 0.19, "old_oak", 0.5, broken=True)
    plank(p, (1.2, -0.75, 0.1), (0.25, -0.15, 0.11), 0.2, 0.17, "old_oak", 0.35, broken=True)
    plank(p, (-1.0, 0.45, 0.04), (0.2, 0.75, 0.05), 0.2, 0.05, "oak", 0.6, broken=True)
    plank(p, (-0.35, -0.85, 0.04), (0.65, -0.65, 0.05), 0.18, 0.05, "oak", 0.4)
    for x, y, z, s in ((-0.75, -0.24, 0.23, 1.0), (-0.62, -0.18, 0.235, 0.7), (0.5, 0.22, 0.25, 0.8), (-0.3, 0.6, 0.24, 0.75)):
        p.lathe([(0.075 * s, 0.0), (0.07 * s, 0.03 * s), (0.03 * s, 0.06 * s), (0.001, 0.065 * s)], 7, plain(1.0, 0.8), at=(x, y, z), mat="cap", wobble=0.12)
    p.done(1.0)


out = sys.argv[sys.argv.index("--") + 1]
bpy.ops.wm.read_factory_settings(use_empty=True)
for build in (doors, claws, linens, chains, lands):
    build()
for name, tris, atlas, size in core.STATS:
    print("STATS", name, tris, "arredo" if atlas else "pietra", *size)
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_apply=True, export_materials="NONE", export_yup=True,
                          export_vertex_color="ACTIVE", export_all_vertex_colors=True, export_animations=False)
print("STATS totale", sum(s[1] for s in core.STATS), "pezzi", len(core.STATS))
