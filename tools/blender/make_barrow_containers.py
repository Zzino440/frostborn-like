"""I contenitori dei tumuli e delle cripte (docs/dungeon.md → «I contenitori»): sarcofago, avventuriero morto, tavola delle offerte, giara
sigillata, forziere di ferro, il baule di ogni re e il corredo delle cripte. Stesse regole del kit comune (make_barrow_kit.py: colori dei
vertici, assi, origini), coi suoi attrezzi e i suoi pezzi, in un file suo.
Ogni contenitore è fatto di: il corpo, quello che si muove (`_lid`, `_flap`, `_lock`, `_ice`), quello che si vede solo da aperto (`_in`).
Il fronte guarda −Y (in gioco +Z, verso la camera). I coperchi a cerniera hanno l'origine sulla cerniera: dove va messa lo dice
BarrowContainer.SHAPES (game/world/barrow/containers/barrow_container.gd).
Uso: blender --background --factory-startup --python tools/blender/make_barrow_containers.py -- <uscita.glb>
"""
import math
import os
import sys

import bpy

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sys.dont_write_bytecode = True
from barrow_kit import core
from barrow_kit.core import BACK, FRONT, SEEN, TAU, UP, Matrix, Piece, Vector, lump, place, plain, rng
from barrow_kit.dead import cloak, seated
from barrow_kit.doors import braid
from barrow_kit.props import QUARTER, antler, bone, candle, plank_box, ribs, skull, spike, sword
from barrow_kit.relics import axe_flat, cup, horn, round_shield

INNER = 0.42                          # luce delle facce dentro: buio, ma si legge che c'è un fondo
METALS = (("bone", 0.52), ("bronze", 1.0), ("bone", 0.62), ("ice", 0.4), ("bone", 0.45), ("iron", 1.0))      # monete: argento annerito, più o meno, e qualche pezzo dorato


# --- pezzi che tornano -------------------------------------------------------------------------------------------------------

def coin(p, at, tilt=0.0, turn=0.0, r=0.034, tint=0.9, mat="bone"):
    """Moneta: d'argento o di bronzo dorato (METALS)."""
    m = place(at, rz=turn, rx=tilt)
    edge = [Vector((math.cos(k / 7 * TAU) * r, math.sin(k / 7 * TAU) * r, 0)) for k in range(8)]
    p.grid([[m @ q for q in edge], [m @ (q * 0.97 + UP * 0.009) for q in edge], [m @ (q * 0.02 + UP * 0.011) for q in edge]],
           lambda c, n: (1.0, tint * rng.uniform(0.92, 1.0), 0.0), mat=mat, fit=(0.12, 0.1))


def ring(p, matrix, r=0.05, thick=0.009, mat="bronze", tint=1.0, sides=9):
    """Bracciale o anello di ferro, in piano nel suo spazio."""
    p.tube([matrix @ Vector((math.cos(k / sides * TAU) * r, math.sin(k / sides * TAU) * r, 0)) for k in range(sides + 1)], thick, 4, plain(1.0, tint), mat=mat, cap=False)


def rivets(p, points, normal, r=0.016, mat="iron", tint=1.0):
    turn = Vector(normal).to_track_quat("Z", "Y").to_matrix().to_4x4()
    for at in points:
        p.lathe([(r, 0.0), (r * 0.8, r * 0.5), (0.001, r * 0.75)], 5, plain(1.0, tint), mat=mat, matrix=Matrix.Translation(at) @ turn)


def chain(p, a, b, step=0.105, r=0.021, wide=0.042):
    """Catena grossa di bronzo: sul ferro del forziere una di ferro non si vedrebbe."""
    a, b = Vector(a), Vector(b)
    turn = (b - a).to_track_quat("Z", "Y").to_matrix().to_4x4()
    many = max(round((b - a).length / step), 1)
    for i in range(many):
        m = Matrix.Translation(a.lerp(b, (i + 0.5) / many)) @ turn @ Matrix.Rotation(QUARTER * (i % 2), 4, "Z")
        p.tube([m @ Vector((x * wide, 0, z * 0.07)) for x, z in ((1, -1), (1, 1), (-1, 1), (-1, -1), (1, -1))], r, 4, plain(1.0, 0.8), mat="bronze", cap=False)


def runes(p, start, step, normal, many, high=0.15):
    """Una riga di rune incise: un'asta e uno o due rametti ciascuna."""
    start, step, normal = Vector(start), Vector(step), Vector(normal)
    along = step.normalized()
    for i in range(many):
        at = start + step * i
        p.ribbon([at, at + UP * high], 0.02, 0.012, normal, plain(0.5, 0.2))
        for k in range(rng.randint(1, 2)):
            z = high * rng.choice((0.35, 0.6, 0.95))
            side = rng.choice((-1, 1))
            p.ribbon([at + UP * z, at + UP * (z - high * 0.32) + along * side * step.length * 0.36], 0.018, 0.012, normal, plain(0.5, 0.2))


def hoard(p, at, size, coins=26, extra=True):
    """Il mucchio che luccica: monete, un bracciale, una coppa. `size` = (metà larghezza, metà profondità, altezza)."""
    m = Matrix.Translation(at)
    rows = [[m @ Vector((math.cos(a) * size[0] * r * (1 + 0.1 * math.sin(a * 3 + r)), math.sin(a) * size[1] * r, size[2] * z)) for a in [k / 11 * TAU for k in range(11)]] for r, z in ((1.0, -0.15), (0.72, 0.5), (0.3, 0.92), (0.0, 1.0))]
    p.loft(rows, lambda c, n: (0.42 + 0.2 * max(n.z, 0), 0.42, 0.0), mat="iron")          # sotto, in ombra: sono le monete a prendere la luce
    for i in range(coins):
        a, r = i * 2.4 + 0.4, math.sqrt((i + 0.5) / coins) * 0.95
        z = size[2] * (1.03 - 0.78 * r ** 1.6)
        mat, tint = METALS[i % len(METALS)]
        coin(p, m @ Vector((math.cos(a) * size[0] * r, math.sin(a) * size[1] * r, z)), rng.uniform(0.08, 0.6), a + QUARTER, rng.uniform(0.032, 0.046), tint, mat)
    if extra:
        ring(p, m @ place((-size[0] * 0.42, -size[1] * 0.3, size[2] * 0.98), rx=0.35, ry=-0.2), 0.07, 0.013)
        ring(p, m @ place((-size[0] * 0.12, -size[1] * 0.55, size[2] * 0.76), rx=0.6), 0.055, 0.011, "bone", 0.6)
        cup(p, m @ Vector((size[0] * 0.42, size[1] * 0.1, size[2] * 0.66)), 1.35, 0.7)


def box(p, w, d, z0, z1, thick, mat, tint, jitter=0.004, bevel=0.012, slope=0.0, **kw):
    """Cassa aperta: quattro sponde e un fondo. `slope` = quanto si allarga in basso (come le casse dei falegnami del nord)."""
    h, mid = z1 - z0, (z0 + z1) / 2
    lean = math.atan2(slope, h)
    for s in (-1, 1):
        p.block((0, 0, 0), (w, thick, h), matrix=place((0, s * (d / 2 - thick / 2 + slope / 2), mid), rx=s * lean), bevel=bevel, jitter=jitter, mat=mat, tint=tint, **kw)
        p.block((0, 0, 0), (thick, d - thick * 1.6, h), matrix=place((s * (w / 2 - thick / 2), 0, mid)), bevel=bevel, jitter=jitter, mat=mat, tint=tint * 0.9, **kw)
    p.block((0, 0, z0 + 0.015), (w - thick, d - thick, 0.03), bevel=0, jitter=0, mat=mat, tint=tint * 0.4, light=INNER)


def vault(p, w, deep, high, mat, tint, light=1.0, grow=0.0, x0=0.0, steps=7, cap=True):
    """Coperchio a botte lungo X, con la cerniera nell'origine: va da y = 0 a y = −deep. `grow` = più grande di tanto (le fasce)."""
    def arc(x):
        out = []
        for k in range(steps + 1):
            a = k / steps * math.pi
            out.append(Vector((x, -deep / 2 + math.cos(a) * (deep / 2 + grow), math.sin(a) ** 0.8 * (high + grow))))
        return out
    a, b = arc(x0 - w / 2), arc(x0 + w / 2)
    p.grid([a, b], plain(light, tint), mat=mat, fit=(min(1.0, w / 0.6), 1.0), flip=False)
    if cap:
        for row, turned in ((a, True), (b, False)):
            mid = Vector((row[0].x, -deep / 2, 0))
            for q, r in zip(row, row[1:]):
                p.grid([[mid, mid], [r, q] if turned else [q, r]], plain(light * 0.9, tint), mat=mat, fit=(0.3, 0.4))


# --- il sarcofago ------------------------------------------------------------------------------------------------------------

def tomb():
    w, long, h, thick = 1.02, 2.12, 0.62, 0.15
    p = Piece("loot_tomb", 0.5)                           # vasca di pietra grezza, a misura d'uomo: più bassa e consumata di quella di un re
    p.rock((0, 0, 0.04), (w + 0.3, long + 0.28, 0.2), cuts=2, rough=0.06, square=0.84, tint=0.3, light=0.9)
    for s in (-1, 1):
        p.rock((s * (w - thick) / 2, 0, 0.1 + h / 2), (thick, long, h), cuts=3, rough=0.03, square=0.95, tint=0.65 + 0.12 * s)
        p.rock((0, s * (long - thick) / 2, 0.1 + h / 2), (w - thick * 1.4, thick, h), cuts=2, rough=0.03, square=0.95, tint=0.75)
        out = Vector((s, 0, 0))
        runes(p, (s * (w / 2 + 0.004), -0.82, 0.34), (0, 0.15, 0), out, 12)
        for z in (0.29, 0.54):
            p.ribbon([(s * (w / 2 + 0.002), -0.92, z), (s * (w / 2 + 0.002), 0.0, z + 0.005), (s * (w / 2 + 0.002), 0.92, z)], 0.03, 0.02, out, plain(1.0, 0.9))
    braid(p, (-0.4, -long / 2 - 0.002, 0.42), (0.4, -long / 2 - 0.002, 0.42), FRONT, 0.1, 0.075, 0.04, 1.5, plain(1.0, 1.0), steps=6)
    p.grid([[Vector((-w / 2 + w * i / 2, -long / 2 + long * j / 2, 0.17)) for i in range(3)] for j in range(3)], plain(0.16, 0.2, 0.5))
    for x, y, s in ((-0.62, -1.06, 0.2), (-0.46, -1.24, 0.13), (0.6, -1.1, 0.16), (0.66, 0.7, 0.2), (-0.68, 0.42, 0.15)):      # quello che si è staccato
        p.rock((x, y, s * 0.2), (s * 1.3, s, s * 0.75), cuts=1, rough=0.14, square=0.4, rot=rng.uniform(0, 3), keep=SEEN + (BACK,), earth=0.2)
    p.done(sharp=0.8)

    p = Piece("loot_tomb_lid", 0.5, ground=False)         # lastra con lo scudo e l'ascia di chi ci riposa: un re ha sé stesso, lui le sue armi
    p.rock((0, 0, 0.085), (w + 0.16, long + 0.14, 0.18), cuts=3, rough=0.026, square=0.93, tint=0.7)
    top = 0.158                                           # un dito sotto il filo della lastra. Tutto sporge di un palmo ed è più chiaro: basso, da lontano
    y = 0.47                                              # lo scudo spariva, e la spada che c'era sotto restava una croce
    p.lathe([(0.355, top), (0.35, top + 0.06), (0.33, top + 0.072), (0.295, top + 0.072), (0.28, top + 0.05), (0.125, top + 0.078), (0.105, top + 0.13), (0.06, top + 0.155), (0.001, top + 0.16)],
            14, plain(1.0, 1.0), at=(0, y, 0))
    for k in range(6):
        a = k / 6 * TAU + 0.3
        p.ribbon([(math.cos(a) * 0.13, y + math.sin(a) * 0.13, top + 0.076), (math.cos(a) * 0.285, y + math.sin(a) * 0.285, top + 0.052)], 0.035, 0.018, UP, plain(1.0, 1.0))
    foot, head = Vector((-0.24, 0.16, 0)), Vector((0.22, -0.92, 0))           # l'ascia di traverso, col manico che esce da sotto lo scudo
    way = (head - foot).normalized()
    out = Vector((way.y, -way.x, 0))
    eye = head - way * 0.15
    blade = [(-0.07, 0.0, 0.13), (0.05, 0.0, 0.15), (0.17, 0.01, 0.19), (0.28, 0.03, 0.32), (0.36, 0.045, 0.48)]      # verso il taglio, lungo il manico, largo
    for z, grown, high, value in ((0.172, 0.06, 0.009, plain(0.62, 0.62)), (top, 0.0, 0.085, plain(1.0, 1.0))):      # prima il buio che ha attorno, poi lei
        up = UP * z
        p.ribbon([foot + up, foot.lerp(head, 0.5) + up, head + way * grown * 0.5 + up], 0.085 + grown, high * 0.88, UP, value)
        p.ribbon([eye + out * (o + (0.5 * grown if o > 0.3 else 0.0)) + way * l + up for o, l, _ in blade], [wide + grown for _, _, wide in blade],
                 [high * k for k in (0.95, 1.0, 0.9, 0.8, 0.7)], UP, value)
    for s in (-1, 1):
        p.ribbon([(s * 0.43, -0.94, top - 0.004), (s * 0.44, 0.0, top), (s * 0.43, 0.94, top - 0.004)], 0.05, 0.024, UP, plain(0.95, 0.95))
    p.done(sharp=0.8, shade=0.8, reach=0.2)

    p = Piece("loot_tomb_in", 0.5, atlas=True, ground=False)     # chi ci riposa, e in fondo quello che gli hanno lasciato
    p.grid([[Vector((x, y, 0.2 + 0.018 * math.sin(x * 9 + y * 6))) for x in (-0.35, -0.12, 0.12, 0.35)] for y in (-0.9, -0.45, 0.0, 0.45, 0.9)], plain(0.62, 0.4), mat="linen", plan=(0.9, 1.9))
    skull(p, (0.02, 0.74, 0.21), 0.35, 1.0, -0.7, light=0.85)
    ribs(p, (0.0, 0.36, 0.22), 0.0, 0.95, 4)
    for x, y, l, a in ((-0.2, 0.22, 0.34, 1.45), (0.21, 0.2, 0.34, 1.75), (-0.09, -0.2, 0.42, 1.52), (0.1, -0.18, 0.42, 1.66)):
        bone(p, (x, y, 0.24), l, a, 0.0, 0.023, 0.85)
    p.done(shade=0.6)


# --- chi non è tornato a casa -----------------------------------------------------------------------------------------------

def fallen():
    p = Piece("loot_fallen", 0.5, atlas=True)             # seduto contro la sua gerla, il mantello rosso sotto: gli altri morti sono grigi
    cloak(p, (0.02, -0.42, 0), (1.15, 1.15), 0.1, "cloth", 0.75, 0.95)
    seated(p, gone={(3, 1)})
    p.rock((0.03, 0.2, 0.33), (0.52, 0.34, 0.66), cuts=2, rough=0.09, square=0.55, mat="bark", tint=0.75)            # la gerla
    for x in (-0.13, 0.17):
        p.ribbon([(x, 0.03, 0.12), (x, 0.0, 0.34), (x, 0.05, 0.6), (x, 0.2, 0.68), (x, 0.36, 0.6)], 0.045, 0.014, FRONT, plain(1.0, 0.3), mat="oak")
    p.tube([(-0.33, 0.2, 0.74), (0.03, 0.2, 0.755), (0.4, 0.21, 0.74)], [0.1, 0.108, 0.1], 8, plain(1.0, 0.9), mat="fur")      # la coperta arrotolata
    for x in (-0.2, 0.25):
        p.lathe([(0.108, -0.02), (0.114, 0.0), (0.108, 0.02)], 8, plain(1.0, 0.3), mat="oak", matrix=place((x, 0.2, 0.75), ry=QUARTER))
    axe_flat(p, place((0.56, -0.5, 0.012), rz=0.35, s=1.0))
    round_shield(p, place((0.42, 0.12, 0.33), rz=0.5, rx=1.25), 0.33, 1)
    p.tube([(0.36, -0.93, 0.02), (0.1, -1.05, 0.025)], [0.021, 0.017], 5, plain(1.0, 0.6), mat="old_oak")              # la torcia che non è bastata
    p.tube([(0.1, -1.05, 0.03), (0.0, -1.1, 0.034), (-0.08, -1.13, 0.03)], [0.03, 0.042, 0.02], 6, plain(0.35, 0.2), mat="bark")
    satchel(p)
    p.done(1.0)

    p = Piece("loot_fallen_lid", 0.5, atlas=True, ground=False)      # la patta della bisaccia: cerniera dietro, in alto
    rows = []
    for j, (y, z) in enumerate(((0.0, 0.0), (-0.08, 0.035), (-0.19, 0.03), (-0.27, -0.03), (-0.295, -0.13))):
        wide = 0.21 - 0.02 * max(j - 2, 0)
        rows.append([Vector((x * wide, y - (0.012 if abs(x) < 0.5 and j == 4 else 0.0), z - 0.012 * abs(x))) for x in (-1, -0.35, 0.35, 1)])
    p.grid(rows, plain(1.0, 0.5), mat="fur", both=True, fit=(0.35, 0.3))
    p.ribbon([(0, 0.0, 0.004), (0, -0.09, 0.04), (0, -0.2, 0.034), (0, -0.285, -0.03), (0, -0.31, -0.12)], 0.045, 0.012, UP, plain(1.0, 0.2), mat="oak")
    p.block((0, -0.31, -0.125), (0.06, 0.02, 0.05), bevel=0.006, jitter=0, mat="bronze", tint=1.0)
    p.done(1.2, shade=0.4)

    p = Piece("loot_fallen_in", 0.5, atlas=True, ground=False)       # quello che ha raccolto, all'orlo della bisaccia
    hoard(p, (-0.55, -0.42, 0.2), (0.15, 0.1, 0.09), 12, False)
    ring(p, place((-0.6, -0.5, 0.3), rx=0.5, ry=0.3), 0.055, 0.01)
    p.rock((-0.47, -0.37, 0.29), (0.13, 0.11, 0.1), cuts=1, rough=0.12, square=0.3, mat="linen", tint=0.8)
    p.done(shade=0.5)


BAG = Vector((-0.55, -0.3, 0.0))      # la bisaccia: dietro in basso


def satchel(p):
    """La bisaccia accanto a lui: cuoio floscio, aperta davanti e sopra (la chiude la patta)."""
    m = Matrix.Translation(BAG)
    rings = []
    for z, w, d in ((0.0, 0.2, 0.13), (0.03, 0.235, 0.155), (0.15, 0.235, 0.15), (0.245, 0.215, 0.13)):
        rings.append([m @ Vector((math.copysign(abs(math.cos(a)) ** 0.6, math.cos(a)) * w, -0.13 + math.copysign(abs(math.sin(a)) ** 0.6, math.sin(a)) * d, z)) for a in [(k + 0.5) / 10 * TAU for k in range(10)]])
    p.loft(rings, lambda c, n: (0.7 + 0.3 * min(c.z / 0.2, 1.0), 0.42, 0.0), mat="linen")
    p.loft([rings[3], [m @ ((q - m.translation) * 0.8 + Vector((0, -0.025, -0.02))) for q in rings[3]]], plain(0.2, 0.2), mat="bark")
    path = [m @ Vector(v) for v in ((-0.2, -0.05, 0.22), (-0.34, 0.06, 0.12), (-0.38, 0.12, 0.012), (-0.2, 0.22, 0.012), (0.08, 0.2, 0.012), (0.22, 0.05, 0.1), (0.2, -0.05, 0.22))]
    p.tube(path, 0.014, 4, plain(1.0, 0.3), mat="oak", flat=0.5)


# --- la tavola delle offerte -----------------------------------------------------------------------------------------------

def altar():
    p = Piece("loot_altar", 0.5)                          # una lastra grezza su due pietre, la faccia davanti incisa
    top = 0.72
    p.rock((0, 0.02, top - 0.02), (1.46, 0.82, 0.2), cuts=3, rough=0.045, square=0.86, tint=0.85)
    for s, wide in ((-1, 0.36), (1, 0.3)):
        p.rock((s * 0.46, 0.06, 0.3), (wide, 0.56, 0.66), cuts=2, rough=0.07, square=0.72, tint=0.45, rot=s * 0.1)
    p.rock((0.05, 0.2, 0.24), (0.5, 0.3, 0.5), cuts=1, rough=0.09, square=0.6, tint=0.3, light=0.7)
    for s in (-1, 1):
        braid(p, (s * 0.24, -0.4, top - 0.015), (s * 0.63, -0.385, top - 0.015), FRONT, 0.045, 0.036, 0.022, 1.5, plain(1.0, 1.0), steps=5)
    for x, y, s in ((-0.7, -0.24, 0.18), (0.66, -0.28, 0.14), (0.56, -0.44, 0.1), (-0.3, -0.36, 0.12)):
        p.rock((x, y, s * 0.2), (s * 1.3, s, s * 0.75), cuts=1, rough=0.14, square=0.4, rot=rng.uniform(0, 3), keep=SEEN + (BACK,), earth=0.2)
    p.done(sharp=0.8)

    high = top + 0.075
    for name, lit in (("loot_altar_lit", True), ("loot_altar_out", False)):       # prima di prendere, e dopo: spente le candele, vuota la ciotola
        p = Piece(name, 0.5, atlas=True, ground=False)
        rng.seed(31)                                       # uguali tranne quello che cambia
        drop = [(-0.47, 0.36), (-0.465, 0.58), (-0.42, high + 0.004), (0.0, high + 0.012), (0.36, high + 0.006)]
        p.grid([[Vector((-0.25 + 0.5 * i / 3 + 0.02 * math.sin(i * 4 + j), y - (0.02 * math.sin(i * 2.1) if j < 2 else 0), z + (0.06 * math.sin(i * 2.6) if j == 0 else 0))) for i in range(4)] for j, (y, z) in enumerate(drop)], plain(1.0, 0.85), mat="cloth")
        r = 0.21                                           # la ciotola di bronzo, in mezzo
        p.lathe([(r * 0.42, 0.0), (r * 0.46, 0.03), (r * 0.92, 0.1), (r, 0.14), (r * 1.04, 0.145), (r * 0.9, 0.135), (r * 0.6, 0.06), (0.001, 0.045)], 12,
                lambda c, n: (0.16 if math.hypot(c.x, c.y + 0.08) < r * 0.92 and c.z > high + 0.035 else 1.0, 0.95, 0.0), at=(0, -0.08, high), mat="bronze")
        if lit:
            hoard(p, (0, -0.08, high + 0.05), (0.17, 0.17, 0.12), 18, False)
            ring(p, place((-0.05, -0.12, high + 0.18), rx=0.45, ry=0.2), 0.062, 0.012)
            ring(p, place((0.07, -0.02, high + 0.165), rx=-0.3, ry=0.35), 0.045, 0.009, "iron")
        for x, y, h, wide in ((-0.6, 0.06, 0.2, 0.04), (-0.48, 0.2, 0.32, 0.036), (-0.4, 0.0, 0.11, 0.045), (0.5, 0.18, 0.28, 0.038), (0.6, 0.02, 0.14, 0.045), (0.4, 0.26, 0.17, 0.038)):
            candle(p, x, y, high - 0.01, h, wide, lit)
        skull(p, (0.34, -0.1, high), -0.35, 0.82)
        horn(p, (-0.42, -0.2, high), 0.5, 0.95)
        p.done(shade=0.9, reach=0.35)


# --- la giara sigillata -----------------------------------------------------------------------------------------------------

JAR = ((0.15, 0.0), (0.24, 0.1), (0.335, 0.3), (0.36, 0.46), (0.33, 0.62), (0.22, 0.76), (0.165, 0.83), (0.17, 0.88), (0.21, 0.92))


def jar_at(a, z):
    """Il punto della pancia a quell'angolo e a quell'altezza."""
    for (r0, z0), (r1, z1) in zip(JAR, JAR[1:]):
        if z <= z1:
            r = r0 + (r1 - r0) * (z - z0) / (z1 - z0)
            break
    return Vector((math.cos(a) * r, math.sin(a) * r, z))


def jar():
    def stones(p):
        for i in range(6):                                 # la tengono dritta
            a = i / 6 * TAU + 0.3
            s = rng.uniform(0.15, 0.22)
            p.rock((math.cos(a) * 0.32, math.sin(a) * 0.3, s * 0.3), (s * 1.3, s, s * 0.85), cuts=1, rough=0.12, square=0.35, rot=a, mat="slag", tint=0.6, light=0.85, keep=SEEN + (BACK,))

    p = Piece("loot_jar", 0.5, atlas=True)
    lean = place((0, 0, 0.02), rx=0.05, ry=-0.04)
    p.lathe(JAR, 14, plain(1.0, 0.8), mat="clay", matrix=lean, wobble=0.015)
    for s in (-1, 1):
        p.tube([lean @ Vector((s * v[0], 0, v[1])) for v in ((0.17, 0.82), (0.27, 0.84), (0.33, 0.76), (0.325, 0.66), (0.29, 0.61))], [0.03, 0.028, 0.026, 0.026, 0.03], 5, plain(1.0, 0.6), mat="clay", cap=False)
    p.lathe([(0.255, 0.8), (0.235, 0.84), (0.226, 0.9), (0.232, 0.935), (0.15, 0.965), (0.001, 0.975)], 12, plain(1.0, 0.75), mat="linen", matrix=lean, wobble=0.06)       # il telo cerato, legato
    for z, r in ((0.845, 0.245), (0.868, 0.24)):
        p.lathe([(r, z - 0.012), (r + 0.014, z), (r, z + 0.012)], 12, plain(1.0, 0.4), mat="oak", matrix=lean)
    p.lathe([(0.085, 0.968), (0.07, 0.99), (0.001, 0.992)], 9, plain(1.0, 0.9), mat="cap", matrix=lean, wobble=0.15)       # il sigillo
    for k in range(4):
        a = k / 4 * TAU + 0.6
        p.ribbon([lean @ Vector((0, 0, 0.985)), lean @ Vector((math.cos(a) * 0.16, math.sin(a) * 0.16, 0.968)), lean @ Vector((math.cos(a) * 0.235, math.sin(a) * 0.235, 0.92)), lean @ Vector((math.cos(a) * 0.25, math.sin(a) * 0.25, 0.85))], 0.022, 0.01, UP, plain(1.0, 0.4), mat="oak")
    stones(p)
    p.done(1.1)

    p = Piece("loot_jar_open", 0.5, atlas=True)           # il fondo che resta, coi denti, e i cocci attorno
    many = 14
    edge = [0.3 + 0.1 * math.sin(k * 2.3) + rng.uniform(-0.06, 0.08) for k in range(many)]
    edge.append(edge[0])
    for flip, thin, light in ((False, 1.0, 1.0), (True, 0.92, 0.4)):
        rows = []
        for t in (0.0, 0.25, 0.6, 1.0):
            rows.append([lean @ (jar_at(k / many * TAU, max(edge[k] * t, 0.0)) * (1 if thin == 1.0 else 1.0) - Vector((math.cos(k / many * TAU), math.sin(k / many * TAU), 0)) * (0.0 if thin == 1.0 else 0.025)) for k in range(many + 1)])
        p.grid(rows, plain(light, 0.8), mat="clay", flip=flip, fit=(1.0, 0.5))
    rim = [[lean @ jar_at(k / many * TAU, edge[k]) for k in range(many + 1)], [lean @ (jar_at(k / many * TAU, edge[k]) - Vector((math.cos(k / many * TAU), math.sin(k / many * TAU), 0)) * 0.025) for k in range(many + 1)]]
    p.grid(rim, plain(1.0, 1.0), mat="clay", fit=(1.0, 0.1))
    for i in range(9):
        a, r = i * 2.4 + 0.5, 0.42 + 0.36 * ((i * 0.37) % 1.0)
        m = place((math.cos(a) * r, math.sin(a) * r * 0.9 - 0.06, 0.02), rz=rng.uniform(0, TAU), rx=rng.uniform(-0.25, 0.25))
        wide, long = rng.uniform(0.07, 0.13), rng.uniform(0.08, 0.15)
        p.grid([[m @ Vector((x * wide * (1 - 0.3 * (y > 0) * (i % 2)), y * long + x * 0.02, 0.035 * (1 - x * x) + rng.uniform(0, 0.006))) for x in (-1, 0, 1)] for y in (-1, rng.uniform(0.6, 1.0))], plain(1.0, rng.uniform(0.6, 1.0)), mat="clay", both=True, fit=(0.35, 0.4))
    p.rock((-0.5, -0.34, 0.05), (0.3, 0.24, 0.1), cuts=1, rough=0.2, square=0.3, mat="linen", tint=0.6)                 # il telo, caduto con l'orlo
    stones(p)
    p.done(1.1)

    p = Piece("loot_jar_in", 0.5, atlas=True, ground=False)      # quello che ne è uscito
    hoard(p, (0.02, -0.02, 0.12), (0.24, 0.23, 0.16), 18)
    for i in range(11):                                    # le monete rotolate in avanti
        a, r = -QUARTER + rng.uniform(-0.8, 0.8), rng.uniform(0.42, 0.95)
        coin(p, (math.cos(a) * r, math.sin(a) * r, 0.014), rng.uniform(-0.12, 0.12), rng.uniform(0, 3), 0.04, *reversed(METALS[i % len(METALS)]))
    p.done(shade=0.5)


# --- il forziere di ferro --------------------------------------------------------------------------------------------------

COFFER = (0.98, 0.6, 0.11, 0.55)      # larghezza, profondità, da che quota a che quota


def coffer():
    w, d, z0, z1 = COFFER
    p = Piece("loot_coffer", 0.5, atlas=True)
    for x in (-0.32, 0.32):
        plank_box(p, (x, 0, 0.055), (0.16, d + 0.16, 0.11), 0.4, mat="old_oak")
    box(p, w, d, z0, z1, 0.05, "iron", 0.62)
    for s in (-1, 1):                                      # fasce sugli spigoli e in mezzo, coi chiodi
        for x in (-w / 2 + 0.035, -0.17, 0.17, w / 2 - 0.035):
            p.block((x, s * (d / 2 + 0.008), (z0 + z1) / 2), (0.07, 0.022, z1 - z0 + 0.01), bevel=0.006, jitter=0.002, mat="iron", tint=1.0)
            rivets(p, [(x, s * (d / 2 + 0.018), z) for z in (z0 + 0.06, (z0 + z1) / 2, z1 - 0.06)], (0, s, 0))
        for y in (-d / 2 + 0.03, d / 2 - 0.03):
            p.block((s * (w / 2 + 0.008), y, (z0 + z1) / 2), (0.022, 0.07, z1 - z0 + 0.01), bevel=0.006, jitter=0.002, mat="iron", tint=1.0)
        p.block((s * (w / 2 + 0.01), 0, 0.37), (0.02, 0.16, 0.06), bevel=0.004, jitter=0, mat="iron", tint=0.9)
        ring(p, place((s * (w / 2 + 0.035), 0, 0.3), rz=0, ry=QUARTER + 0.1 * s), 0.075, 0.013, "iron", 1.0, 10)
    p.block((0, -d / 2 - 0.012, z0 + 0.055), (w, 0.02, 0.06), bevel=0.005, jitter=0.002, mat="iron", tint=0.9)
    p.block((0, -d / 2 - 0.014, 0.43), (0.2, 0.024, 0.17), bevel=0.008, jitter=0, mat="bronze", tint=0.9)          # la toppa
    p.block((0, -d / 2 - 0.028, 0.43), (0.03, 0.006, 0.07), bevel=0, jitter=0, mat="slag", tint=0.0, light=0.0)
    p.done()

    p = Piece("loot_coffer_lid", 0.5, atlas=True, ground=False)      # a botte, con le stesse fasce: cerniera a (0, d/2, z1)
    vault(p, w + 0.02, d + 0.02, 0.2, "iron", 0.5)
    p.grid([[Vector((-w / 2, -d - 0.01, 0.004)), Vector((w / 2, -d - 0.01, 0.004))], [Vector((-w / 2, -0.01, 0.004)), Vector((w / 2, -0.01, 0.004))]], plain(INNER, 0.3), mat="iron", flip=True)
    for x in (-w / 2 + 0.035, -0.17, 0.17, w / 2 - 0.035):
        vault(p, 0.07, d + 0.02, 0.2, "iron", 1.0, grow=0.016, x0=x, cap=False)
        rivets(p, [(x, -(d + 0.02) / 2 + math.cos(a) * ((d + 0.02) / 2 + 0.014), math.sin(a) ** 0.8 * 0.216) for a in (0.7, 1.57, 2.4)], (0, 0, 1), 0.017)
    p.block((0, -d - 0.02, 0.0), (0.12, 0.03, 0.14), bevel=0.008, jitter=0, mat="bronze", tint=0.9)
    p.done(0.7, shade=0.6, reach=0.25)

    p = Piece("loot_coffer_lock", 0.5, atlas=True, ground=False)     # la catena che lo attraversa e il lucchetto: dall'alto si legge che è chiuso
    front = -d / 2 - 0.045
    for s in (-1, 1):                                      # segue la botte del coperchio
        path = [Vector(v) for v in ((s * 0.36, d / 2 + 0.03, 0.3), (s * 0.34, d / 2 - 0.02, 0.64), (s * 0.24, 0.13, 0.765), (s * 0.15, -0.08, 0.785), (s * 0.08, -0.22, 0.745), (s * 0.04, -0.315, 0.65), (0, front - 0.02, 0.5))]
        for a, b in zip(path, path[1:]):
            chain(p, a, b)
    p.tube([(-0.055, front - 0.03, 0.36), (-0.055, front - 0.03, 0.43), (0.0, front - 0.03, 0.465), (0.055, front - 0.03, 0.43), (0.055, front - 0.03, 0.36)], 0.016, 6, plain(1.0, 1.0), mat="iron", cap=False)
    p.block((0, front - 0.03, 0.3), (0.17, 0.07, 0.15), bevel=0.016, jitter=0.002, mat="bronze", tint=1.0)
    p.block((0, front - 0.068, 0.3), (0.028, 0.006, 0.06), bevel=0, jitter=0, mat="slag", tint=0.0, light=0.0)
    p.done(shade=0.0)

    p = Piece("loot_coffer_in", 0.5, atlas=True, ground=False)
    hoard(p, (0.0, 0.0, 0.32), (0.4, 0.23, 0.17), 26)
    p.done(shade=0.5)

    p = Piece("loot_key", 0.5, atlas=True, ground=False)  # la chiave alla cintura del campione: grande, si vede; l'anello è l'origine, pende verso −Z
    ring(p, place((0, 0, 0), rx=QUARTER), 0.045, 0.011, "bronze", 1.0, 8)
    ring(p, place((0, 0, -0.085), ry=QUARTER, rx=QUARTER), 0.036, 0.01, "bronze", 1.0, 8)
    p.tube([(0, 0, -0.12), (0, 0, -0.3)], 0.013, 5, plain(1.0, 1.0), mat="bronze")
    for z, wide in ((-0.285, 0.07), (-0.245, 0.055)):
        p.block((wide / 2, 0, z), (wide, 0.016, 0.026), bevel=0, jitter=0, mat="bronze", tint=1.0)
    p.done(shade=0)


# --- i bauli dei re ----------------------------------------------------------------------------------------------------------

BIG = (1.2, 0.74, 0.1, 0.6)


def king_hunter():
    w, d, z0, z1 = BIG
    p = Piece("loot_hunter", 0.5, atlas=True)             # il Cacciatore: tronchi spaccati, corna ai lati, la pelle sul coperchio
    for s in (-1, 1):
        for i, z in enumerate((0.17, 0.33, 0.49)):
            p.tube([(-w / 2, s * d * 0.44, z), (0, s * (d * 0.44 + 0.012), z + 0.004), (w / 2, s * d * 0.44, z)], [0.088, 0.095, 0.086], 6, plain(1.0, (0.4, 0.8, 0.6)[i]), mat="bark" if i != 1 else "oak")
        p.block((s * (w / 2 - 0.06), 0, 0.33), (0.07, d - 0.12, 0.5), bevel=0.012, jitter=0.006, mat="oak", tint=0.5)
        for y in (-d / 2 + 0.03, d / 2 - 0.03):            # pali agli angoli
            p.lathe([(0.075, 0.0), (0.07, 0.34), (0.066, 0.62), (0.05, 0.68), (0.001, 0.69)], 7, plain(1.0, 0.8), mat="old_oak", at=(s * (w / 2 - 0.02), y, 0), wobble=0.05)
        for z in (0.24, 0.5):                              # legature di corda
            p.lathe([(0.082, z - 0.03), (0.092, z), (0.082, z + 0.03)], 7, plain(1.0, 0.9), mat="linen", at=(s * (w / 2 - 0.02), -d / 2 + 0.03, 0))
        antler(p, (s * (w / 2 - 0.06), d / 2 - 0.06, 0.6), s, 0.78, 0.04)
    p.block((0, 0, 0.12), (w - 0.1, d - 0.1, 0.03), bevel=0, jitter=0, mat="oak", tint=0.1, light=INNER)
    for x, a in ((-0.3, 0.3), (0.0, -0.2), (0.34, 0.12)):  # zanne e ossa appese davanti
        p.tube([(x, -d / 2 - 0.06, 0.52), (x + 0.02 * a, -d / 2 - 0.085, 0.42), (x + 0.12 * a, -d / 2 - 0.075, 0.3)], [0.024, 0.02, 0.004], 5, plain(1.0, 0.9), mat="bone")
    p.done(1.0)

    p = Piece("loot_hunter_lid", 0.5, atlas=True, ground=False)      # tavolato con la pelle di lupo che pende davanti e di lato
    for i, y in enumerate((-0.12, -0.37, -0.62)):
        p.block((0, y, 0.03), (w - 0.06, 0.24, 0.06), bevel=0.014, jitter=0.01, mat="old_oak", tint=(0.3, 0.7, 0.5)[i])
    rows = []
    for j in range(8):
        t = j / 7
        y = 0.03 - t * (d + 0.13)
        over = max(0.0, (t - 0.86) / 0.14)
        z = 0.075 + 0.05 * math.sin(math.pi * min(t / 0.86, 1.0)) - 0.24 * over
        rows.append([])
        for i in range(9):
            u = i / 8 * 2 - 1
            wide = 0.52 * (1.0 + 0.1 * math.sin(t * 7 + (2 if u > 0 else 0)) + (0.12 if j in (1, 6) else 0.0))
            fall = max(0.0, abs(u) - 0.8) / 0.2
            rag = rng.uniform(-0.05, 0.05) if j == 7 else 0.0
            rows[-1].append(Vector((u * wide * 1.06, y - (0.03 * over), z - 0.02 * fall + 0.012 * math.sin(u * 9 + t * 11) + rag)))
    p.grid(rows, lambda c, n: (0.75 if abs(c.x) > 0.5 else 1.0, 0.5 + 0.22 * lump(c, 5.0, 2.0), 0.0), mat="fur", fit=(1.0, 0.95), both=True)
    beast(p, place((0, -d + 0.2, 0.13), rx=0.18))
    p.done(1.2, shade=0.6, reach=0.3)


def beast(p, m):
    """Il cranio di lupo cucito alla pelle: muso lungo verso −Y, zanne, orbite nere."""
    rings = []
    for y, rx, rz, z in ((0.14, 0.03, 0.03, 0.05), (0.09, 0.085, 0.06, 0.06), (0.0, 0.1, 0.07, 0.065), (-0.07, 0.07, 0.055, 0.05), (-0.18, 0.045, 0.036, 0.034), (-0.245, 0.03, 0.022, 0.026)):
        rings.append([m @ Vector((math.cos(k / 8 * TAU) * rx, y, z + math.sin(k / 8 * TAU) * rz)) for k in range(8)])
    p.loft(rings, plain(1.0, 0.95), mat="bone")
    for s in (-1, 1):
        p.lathe([(0.026, 0.0), (0.001, 0.004)], 5, plain(0.0, 0.0), mat="slag", matrix=m @ place((s * 0.058, -0.075, 0.095), rx=0.75, rz=s * 0.5))
        p.tube([m @ Vector(v) for v in ((s * 0.03, -0.225, 0.02), (s * 0.034, -0.24, -0.02), (s * 0.03, -0.235, -0.05))], [0.011, 0.009, 0.002], 4, plain(1.0, 1.0), mat="bone")
        p.tube([m @ Vector(v) for v in ((s * 0.09, 0.04, 0.05), (s * 0.115, -0.03, 0.03), (s * 0.075, -0.09, 0.025))], 0.013, 4, plain(1.0, 0.8), mat="bone")


def king_smith():
    w, d, z0, z1 = BIG
    p = Piece("loot_smith", 0.5, atlas=True)              # il Fabbro: una cassa di getto, piastre spesse con la brace che filtra dalle giunture
    box(p, w, d, z0, z1, 0.08, "iron", 0.2, bevel=0.02)
    for s in (-1, 1):
        for x in (-0.4, 0.0, 0.4):                         # piastre: fra l'una e l'altra arde
            p.block((x, s * (d / 2 + 0.02), 0.35), (0.355, 0.05, 0.42), bevel=0.022, jitter=0.004, mat="iron", tint=0.75)
        for x in (-0.2, 0.2):
            p.block((x, s * (d / 2 + 0.012), 0.35), (0.05, 0.03, 0.4), bevel=0, jitter=0, mat="slag", tint=0.6, earth=0.85)
        p.block((s * (w / 2 + 0.02), 0, 0.35), (0.05, d - 0.1, 0.42), bevel=0.022, jitter=0.004, mat="iron", tint=0.65)
        p.block((s * (w / 2 + 0.01), 0, 0.35), (0.03, d + 0.02, 0.3), bevel=0, jitter=0, mat="slag", tint=0.6, earth=0.6)
        for y in (-d / 2, d / 2):                          # zampe tozze
            p.block((s * (w / 2 - 0.07), y * 0.92, 0.08), (0.2, 0.18, 0.18), bevel=0.03, jitter=0.006, mat="iron", tint=0.3, taper=(0.8, 0.8))
        rivets(p, [(s * x, -d / 2 - 0.045, z) for x in (0.27, 0.53) for z in (0.19, 0.51)], (0, -1, 0), 0.022, "bronze")
    rivets(p, [(x, -d / 2 - 0.045, z) for x in (-0.13, 0.13) for z in (0.19, 0.51)], (0, -1, 0), 0.022, "bronze")
    for x, y, z, t in ((-0.52, -0.62, 0.05, 1.45), (-0.5, -0.82, 0.05, 1.7), (-0.5, -0.71, 0.15, 1.35), (0.62, -0.62, 0.05, 0.4)):          # lingotti lasciati lì
        p.block((0, 0, 0), (0.17, 0.42, 0.1), matrix=place((x, y, z), rz=t), bevel=0.018, jitter=0.004, taper=(0.75, 0.9), mat="bronze" if z > 0.1 else "iron", tint=0.9)
    p.done()

    p = Piece("loot_smith_lid", 0.5, atlas=True, ground=False)       # il coperchio: una lastra col maglio in rilievo, il filo rovente sotto
    p.block((0, -d / 2, 0.05), (w + 0.08, d + 0.1, 0.09), bevel=0.03, jitter=0.004, mat="iron", tint=0.55)
    p.block((0, -d / 2, 0.004), (w - 0.18, d - 0.16, 0.02), bevel=0, jitter=0, mat="iron", tint=0.5, light=INNER)
    for s in (-1, 1):
        p.block((0, -d / 2 + s * (d / 2 - 0.04), 0.004), (w - 0.06, 0.05, 0.02), bevel=0, jitter=0, mat="slag", tint=0.6, earth=0.8)
        p.block((s * (w / 2 - 0.05), -d / 2, 0.004), (0.05, d - 0.1, 0.02), bevel=0, jitter=0, mat="slag", tint=0.6, earth=0.8)
    p.block((0, -d / 2, 0.1), (w - 0.16, d - 0.14, 0.05), bevel=0.02, jitter=0.002, mat="iron", tint=0.85)
    p.block((0, -d / 2 - 0.02, 0.14), (0.09, 0.42, 0.05), bevel=0.014, jitter=0, mat="bronze", tint=0.8)
    p.block((0, -d / 2 + 0.16, 0.15), (0.36, 0.17, 0.08), bevel=0.02, jitter=0.002, mat="bronze", tint=1.0)
    for s in (-1, 1):
        braid(p, (s * 0.44, -d / 2 - 0.24, 0.125), (s * 0.44, -d / 2 + 0.24, 0.125), UP, 0.05, 0.036, 0.022, 1.5, plain(1.0, 1.0), steps=5, mat="bronze")
        rivets(p, [(s * (w / 2 - 0.03), y, 0.095) for y in (-0.06, -d / 2, -d + 0.06)], (0, 0, 1), 0.024, "bronze")
    p.done(shade=0.7, reach=0.2)


def king_frost():
    w, d, z0, z1 = BIG
    p = Piece("loot_frost", 0.5, atlas=True)              # il Gelido: quercia e bronzo stretti nel ghiaccio
    box(p, w, d, z0, z1, 0.06, "old_oak", 0.7, slope=0.05)
    for x in (-0.42, 0.42):
        p.block((0, 0, 0), (0.09, 0.02, z1 - z0), matrix=place((x, -d / 2 - 0.032, 0.35), rx=-0.1), bevel=0.005, jitter=0.002, mat="bronze", tint=0.9)
    p.block((0, 0, 0), (0.18, 0.024, 0.18), matrix=place((0, -d / 2 - 0.02, 0.46), rx=-0.1), bevel=0.008, jitter=0, mat="bronze", tint=1.0)
    p.disc([(0.98, -0.02), (0.8, 0.02), (0.5, 0.035)], 15, plain(0.85, 0.4), "ice", 0.25)      # la gelata attorno, e quello che resta quando si spacca
    for x, y, s in ((-0.62, -0.3, 0.42), (0.66, -0.22, 0.38), (-0.6, 0.26, 0.5), (0.6, 0.3, 0.46), (0.2, -0.5, 0.26), (-0.22, -0.52, 0.22)):
        p.rock((x, y, s * 0.24), (s * 1.2, s, s * 0.9), cuts=1, rough=0.2, square=0.3, rot=rng.uniform(0, 3), mat="ice", tint=rng.uniform(0.5, 1.0), flat=True, keep=SEEN + (BACK,))
    for base, tip, r in (((-0.7, 0.2, -0.04), (-0.98, 0.26, 0.82), 0.17), ((0.72, 0.24, -0.04), (0.96, 0.2, 0.7), 0.16), ((-0.56, 0.42, 0.0), (-0.66, 0.52, 0.98), 0.15)):
        spike(p, base, tip, r, rng.uniform(0.6, 1.0))
    p.done(0.5)

    p = Piece("loot_frost_lid", 0.5, atlas=True, ground=False)
    vault(p, w + 0.03, d + 0.06, 0.17, "old_oak", 0.8)
    p.grid([[Vector((-w / 2, -d - 0.03, 0.004)), Vector((w / 2, -d - 0.03, 0.004))], [Vector((-w / 2, -0.02, 0.004)), Vector((w / 2, -0.02, 0.004))]], plain(INNER, 0.3), mat="old_oak", flip=True)
    for x in (-0.42, 0.42):
        vault(p, 0.09, d + 0.06, 0.17, "bronze", 0.9, grow=0.016, x0=x, cap=False)
    p.block((0, -d - 0.05, 0.0), (0.13, 0.03, 0.13), bevel=0.008, jitter=0, mat="bronze", tint=0.9)
    p.done(0.7, shade=0.6, reach=0.25)

    p = Piece("loot_frost_ice", 0.5, atlas=True, ground=False)       # la crosta che lo tiene chiuso: si spacca in un colpo
    for x, y, z, s, t in ((-0.34, -0.28, 0.5, 0.52, 0.8), (0.36, -0.24, 0.52, 0.5, 1.0), (0.02, -0.36, 0.42, 0.44, 0.6), (-0.4, 0.14, 0.66, 0.5, 0.9), (0.34, 0.16, 0.68, 0.56, 0.7), (0.0, 0.02, 0.76, 0.46, 1.0)):
        p.rock((x, y, z), (s * 1.25, s, s * 0.66), cuts=1, rough=0.2, square=0.38, rot=rng.uniform(0, 3), mat="ice", tint=t, flat=True)
    for x, y, z, h in ((-0.5, -0.42, 0.42, 0.3), (0.52, -0.4, 0.44, 0.34), (0.16, -0.5, 0.36, 0.24), (-0.18, -0.5, 0.38, 0.28)):         # ghiaccioli davanti
        spike(p, (x, y, z), (x + 0.01, y - 0.03, z - h), 0.05, 0.9, sides=4)
    p.done(0.5, shade=0.8)

    p = Piece("loot_ice_chip", 0.5, atlas=True, ground=False)
    p.rock((0, 0, 0), (0.3, 0.2, 0.16), cuts=0, rough=0.25, mat="ice", tint=0.8, flat=True)
    p.done(0.5, shade=0)


def king_nameless():
    w, d, z0, z1 = BIG
    p = Piece("loot_nameless", 0.5)                       # il Senza Nome: un reliquiario di pietra, una casa per un morto solo
    p.rock((0, 0, 0.05), (w + 0.42, d + 0.38, 0.2), cuts=2, rough=0.045, square=0.86, tint=0.3)
    for s in (-1, 1):
        p.block((0, s * (d / 2 - 0.06), 0.36), (w - 0.06, 0.12, 0.48), bevel=0.02, jitter=0.006, tint=0.75)
        p.block((s * (w / 2 - 0.07), 0, 0.36), (0.12, d - 0.2, 0.48), bevel=0.02, jitter=0.006, tint=0.7)
        for y in (-d / 2 + 0.03, d / 2 - 0.03):            # colonnine agli angoli
            p.rock((s * (w / 2 - 0.02), y, 0.37), (0.17, 0.17, 0.54), cuts=1, rough=0.03, square=0.82, tint=1.0)
    braid(p, (-0.42, -d / 2 - 0.002, 0.36), (0.42, -d / 2 - 0.002, 0.36), FRONT, 0.12, 0.08, 0.04, 2.0, plain(1.0, 1.0), steps=6)
    for z in (0.18, 0.54):
        p.ribbon([(-0.48, -d / 2 - 0.002, z), (0.48, -d / 2 - 0.002, z)], 0.04, 0.03, FRONT, plain(1.0, 0.95))
    p.grid([[Vector((-w / 2 + w * i / 2, -d / 2 + d * j / 2, 0.17)) for i in range(3)] for j in range(3)], plain(0.16, 0.2, 0.3))
    p.done(sharp=0.8)

    p = Piece("loot_nameless_lid", 0.5, ground=False)     # il tetto: due falde a scandole e due teste di bestia ai capi del colmo
    half, up = w / 2 + 0.07, 0.36
    for s in (-1, 1):                                      # falda davanti (−Y) e dietro
        for k in range(3):
            t0, t1 = k / 3, (k + 1) / 3 + 0.04
            a = Vector((0, -d / 2 + s * (d / 2 + 0.09) * (1 - t0), up * t0 + 0.03))
            b = Vector((0, -d / 2 + s * (d / 2 + 0.09) * (1 - t1), up * t1 + 0.03))
            m = Matrix.Translation((a + b) / 2 + Vector((0, s * 0.012, 0.012)))
            slope = math.atan2(up, d / 2 + 0.09)
            p.block((0, 0, 0), (half * 2 - 0.05 * k, (b - a).length, 0.07), matrix=m @ Matrix.Rotation(-s * slope, 4, "X"), bevel=0.02, jitter=0.008, tint=(0.7, 0.9, 0.8)[k])
    p.block((0, -d / 2, 0.02), (w + 0.02, d + 0.02, 0.05), bevel=0, jitter=0, tint=0.3, light=0.5)
    for s in (-1, 1):                                      # i timpani
        tmp = [Vector((s * (half - 0.06), -d / 2 - d / 2, 0.03)), Vector((s * (half - 0.06), -d / 2 + d / 2, 0.03)), Vector((s * (half - 0.06), -d / 2, up + 0.02))]
        p.grid([[tmp[0], tmp[1]], [tmp[2], tmp[2] + Vector((0, 0.001, 0))]], plain(0.8, 0.6), both=True)
        dragon(p, Vector((s * (half - 0.18), -d / 2, up + 0.04)), s)
    p.tube([(-half + 0.1, -d / 2, up + 0.05), (0, -d / 2, up + 0.06), (half - 0.1, -d / 2, up + 0.05)], 0.055, 5, plain(1.0, 1.0))
    p.done(sharp=0.7, shade=0.7, reach=0.25)

    p = Piece("loot_nameless_vigil", 0.5, atlas=True)     # chi lo veglia: teschi e candele sul gradino
    for x, y, t, s in ((-0.66, -0.42, 0.35, 0.95), (0.7, -0.36, -0.4, 1.0), (0.52, -0.52, -0.1, 0.85)):
        skull(p, (x, y, 0.13), t, s)
    for x, y, h, r in ((-0.44, -0.5, 0.16, 0.034), (-0.36, -0.54, 0.09, 0.04), (0.32, -0.54, 0.2, 0.032), (-0.74, -0.18, 0.26, 0.034), (-0.74, -0.06, 0.13, 0.038), (0.76, -0.1, 0.3, 0.034), (0.74, 0.04, 0.15, 0.036)):
        candle(p, x, y, 0.13, h, r)
    p.done(shade=0.8, reach=0.25)


def dragon(p, root, side):
    """Testa di bestia in cima al colmo, come sulle chiese di legno: collo che sale, cresta, fauci aperte verso l'esterno."""
    def at(x, z, y=0.0):
        return root + Vector((side * x, y, z))
    p.tube([at(0, 0), at(0.1, 0.09), at(0.13, 0.22), at(0.21, 0.31)], [0.08, 0.072, 0.06, 0.062], 6, plain(1.0, 0.95))
    p.tube([at(0.17, 0.3), at(0.27, 0.33), at(0.38, 0.285), at(0.45, 0.3)], [0.056, 0.066, 0.042, 0.02], 6, plain(1.0, 1.0))      # muso, il naso all'insù
    p.tube([at(0.22, 0.27), at(0.33, 0.2), at(0.41, 0.19)], [0.036, 0.03, 0.012], 5, plain(0.9, 0.9))                              # mascella
    for y in (-1, 1):
        p.tube([at(0.2, 0.35, y * 0.035), at(0.13, 0.42, y * 0.06), at(0.05, 0.44, y * 0.05)], [0.024, 0.018, 0.004], 4, plain(1.0, 1.0))      # orecchie


def grave():
    w, d, z0, z1 = 1.0, 0.52, 0.06, 0.46
    p = Piece("loot_grave", 0.5, atlas=True)              # il corredo di una cripta: la cassa di un artigiano, fianchi inclinati e coperchio a schiena d'asino
    box(p, w, d, z0, z1, 0.05, "oak", 0.6, slope=0.07)
    for s in (-1, 1):
        p.block((0, 0, 0), (0.05, d + 0.16, 0.46), matrix=place((s * (w / 2 - 0.07), 0, 0.25)), bevel=0.01, jitter=0.004, mat="old_oak", tint=0.7, taper=(1.0, 0.84))
    lean = place((0, -d / 2 - 0.037, 0.26), rx=-0.17)
    p.block((0, 0, 0), (0.66, 0.02, 0.3), matrix=lean, bevel=0.004, jitter=0.0, mat="carved", tint=1.0, fit=True, grain=0)
    for x in (-0.36, 0.36):
        p.block((0, 0, 0), (0.055, 0.026, 0.4), matrix=place((x, -d / 2 - 0.036, 0.26), rx=-0.17), bevel=0.005, jitter=0.001, mat="iron", tint=0.9)
    p.block((0, 0, 0), (0.15, 0.03, 0.15), matrix=place((0, -d / 2 - 0.03, 0.36), rx=-0.17), bevel=0.008, jitter=0, mat="bronze", tint=1.0)
    p.done()

    p = Piece("loot_grave_lid", 0.5, atlas=True, ground=False)
    vault(p, w + 0.06, d + 0.06, 0.13, "oak", 0.8, steps=6)
    p.grid([[Vector((-w / 2, -d - 0.02, 0.004)), Vector((w / 2, -d - 0.02, 0.004))], [Vector((-w / 2, -0.02, 0.004)), Vector((w / 2, -0.02, 0.004))]], plain(INNER, 0.3), mat="oak", flip=True)
    for x in (-0.36, 0.36):
        vault(p, 0.055, d + 0.06, 0.13, "iron", 0.9, grow=0.012, x0=x, steps=6, cap=False)
    p.block((0, -d - 0.045, -0.01), (0.07, 0.024, 0.12), bevel=0.006, jitter=0, mat="bronze", tint=1.0)
    p.done(0.7, shade=0.6, reach=0.2)

    p = Piece("loot_hoard", 0.5, atlas=True, ground=False)           # dentro i bauli: si vede da aperti, sparisce quando sono vuoti
    hoard(p, (0, 0, 0), (0.42, 0.22, 0.17), 26)
    p.done(shade=0.5)


out = sys.argv[sys.argv.index("--") + 1]
bpy.ops.wm.read_factory_settings(use_empty=True)
for make in (tomb, fallen, altar, jar, coffer, king_hunter, king_smith, king_frost, king_nameless, grave):
    make()
for name, tris, atlas, size in core.STATS:
    print("STATS", name, tris, "arredo" if atlas else "pietra", *size)
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_apply=True, export_materials="NONE", export_yup=True,
                          export_vertex_color="ACTIVE", export_all_vertex_colors=True, export_animations=False)
print("STATS totale", sum(s[1] for s in core.STATS), "pezzi", len(core.STATS))
