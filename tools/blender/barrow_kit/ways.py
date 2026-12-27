"""Le due porte fra un tumulo e il mondo di fuori (docs/dungeon.md → «Entrare e uscire»): quella da cui si scende, che la camera guarda da
fuori e resta senza architrave (coprirebbe chi entra), e quella in cima alla scala d'uscita, intera, con la collina che le si chiude sopra.
Il giorno che c'è oltre non è qui: lo fa BarrowDay. Origine a terra, in mezzo alla soglia; il davanti guarda la camera."""
import math

from mathutils import Vector

from .core import BACK, SEEN, UP, Piece, plain, rng

ROUND = SEEN + (BACK,)


def heap(p, side, spots, dark=1.0):
    """Massi ammucchiati contro uno stipite: (x, y, z, largo, fondo, alto)."""
    for x, y, z, w, d, h in spots:
        p.crag((side * x + rng.uniform(-0.05, 0.05), y, z), (w, d, h), rot=rng.uniform(-0.6, 0.6), lean=(rng.uniform(-0.14, 0.14), rng.uniform(-0.14, 0.14)),
               cuts=2, planes=11, bite=0.3, square=0.6, keep=ROUND, light=dark, earth=rng.choice((0, 0, 0.25)))


def bank(p, side, x0, x1, tops, y0, y1, earth=0.7):
    """Terra franata fra i massi: scende da `tops` a zero, verso fuori e verso la camera."""
    rows = []
    for j in range(5):
        v = j / 4
        rows.append([Vector((side * (x0 + (x1 - x0) * i / 5), y0 + (y1 - y0) * v, max(tops * (1 - i / 5) ** 0.8 * math.sin(math.pi * min(0.5 + v * 0.5, 1.0)) + rng.uniform(-0.04, 0.05), -0.05))) for i in range(6)])
    p.grid(rows, plain(0.95, 0.4, earth), flip=side < 0)


def sill(p, wide, y0, y1):
    """La soglia: due lastre consumate in mezzo da chi è passato."""
    cut = rng.uniform(-0.25, 0.25)
    for x0, x1 in ((-wide, cut - 0.02), (cut + 0.02, wide)):
        p.flag([(x0, y0), (x1, y0 + 0.03), (x1 + 0.03, y1), (x0 + 0.04, y1 - 0.04)], 0.05, tint=0.8, sag=0.03, bevel=0.05)


def root(p, points, r, light=0.75):
    p.tube(points, [r * (1 - 0.8 * i / (len(points) - 1)) for i in range(len(points))], 5, lambda q, n: (light, 0.15, 0.75), cap=True)


def down():
    # si arriva da qui: due pietre alte ai lati, una caduta, la terra che ci è franata dentro
    p = Piece("way_down", 0.5)
    p.crag((-1.32, 0.05, 1.12), (0.74, 0.7, 2.5), rot=0.12, lean=(0.03, 0.07), cuts=3, planes=12, bite=0.2, square=0.7, keep=ROUND)
    p.crag((1.36, 0.0, 0.98), (0.8, 0.66, 2.2), rot=-0.16, lean=(-0.02, -0.09), cuts=3, planes=12, bite=0.2, square=0.7, keep=ROUND)
    heap(p, -1, ((1.95, 0.1, 0.55, 0.9, 0.9, 1.3), (2.6, 0.0, 0.3, 0.9, 0.8, 0.8), (1.5, -0.55, 0.2, 0.55, 0.5, 0.5), (2.15, -0.5, 0.12, 0.6, 0.5, 0.4), (1.62, 0.75, 0.6, 0.8, 0.9, 1.4)))
    heap(p, 1, ((2.0, 0.12, 0.62, 0.95, 0.9, 1.45), (2.7, 0.05, 0.28, 0.8, 0.8, 0.75), (1.62, -0.5, 0.16, 0.5, 0.5, 0.42), (1.66, 0.8, 0.6, 0.8, 0.9, 1.35)))
    # l'architrave è venuto giù di traverso, contro la pietra di destra
    p.crag((2.05, -0.62, 0.5), (2.0, 0.55, 0.5), rot=-0.5, lean=(0.1, -0.42), cuts=3, planes=10, bite=0.22, square=0.78, keep=ROUND)
    for side in (-1, 1):
        bank(p, side, 0.95, 3.1, 0.75, 0.6, -0.95)
    sill(p, 1.0, -0.42, 0.34)
    for x, y, z, w in ((-0.86, -0.3, 0.06, 0.24), (0.9, 0.2, 0.05, 0.2), (0.72, -0.52, 0.03, 0.15), (-0.7, 0.42, 0.04, 0.17)):
        p.crag((x, y, z), (w * 1.2, w, w * 0.8), rot=rng.uniform(0, 3), cuts=1, planes=6, keep=ROUND)
    root(p, ((-1.2, -0.3, 1.9), (-1.02, -0.42, 1.35), (-1.05, -0.4, 0.8), (-0.86, -0.45, 0.3), (-0.95, -0.55, 0.02)), 0.06)
    root(p, ((-1.45, -0.3, 1.6), (-1.36, -0.45, 1.0), (-1.5, -0.5, 0.4), (-1.4, -0.7, 0.02)), 0.05)
    p.done(sharp=0.62, shade=0.8, reach=0.45)


def up():
    # si esce da qui: lo stipite di due pietre per parte, l'architrave, la collina sopra e le radici che pendono nella luce
    p = Piece("way_up", 0.5)
    for side, high, lean in ((-1, 2.5, 0.07), (1, 2.36, -0.09)):
        p.crag((side * 1.27, 0.02, high / 2 - 0.12), (0.76, 0.78, high + 0.1), rot=rng.uniform(-0.12, 0.12), lean=(0.03, lean), cuts=3, planes=12, bite=0.2, square=0.7)
        p.crag((side * 1.22, 0.78, 1.05), (0.72, 0.8, 2.3), rot=rng.uniform(-0.15, 0.15), lean=(0.0, lean * 0.6), cuts=2, planes=10, bite=0.22, square=0.72, light=0.8)
    p.crag((0.06, 0.02, 2.5), (3.5, 0.95, 0.68), rot=0.03, lean=(0.05, 0.035), cuts=4, planes=13, bite=0.2, square=0.8, keep=ROUND)
    p.crag((-0.1, 0.85, 2.44), (3.1, 0.75, 0.56), rot=-0.04, lean=(-0.05, -0.02), cuts=3, planes=10, bite=0.22, square=0.78, keep=ROUND, light=0.85)
    heap(p, -1, ((1.98, 0.12, 0.8, 0.95, 0.95, 1.75), (2.62, 0.2, 0.55, 0.95, 0.9, 1.25), (3.2, 0.25, 0.3, 0.85, 0.8, 0.75), (1.85, 0.2, 1.95, 0.85, 0.85, 0.9), (2.5, 0.35, 1.35, 0.8, 0.8, 0.7),
                 (1.62, -0.5, 0.2, 0.52, 0.48, 0.5), (2.25, -0.42, 0.16, 0.6, 0.5, 0.45)))
    heap(p, 1, ((2.02, 0.1, 0.75, 0.95, 0.95, 1.65), (2.7, 0.18, 0.5, 0.95, 0.9, 1.15), (3.25, 0.25, 0.25, 0.8, 0.8, 0.65), (1.9, 0.22, 1.85, 0.8, 0.85, 0.95), (2.55, 0.35, 1.25, 0.75, 0.8, 0.65),
                (1.7, -0.46, 0.2, 0.5, 0.5, 0.48)))
    # la collina sopra: un dorso di terra appoggiato all'architrave, che ai lati scende sui massi
    rows = []
    for j, (y, z) in enumerate(((-0.3, 2.72), (0.05, 3.02), (0.5, 3.12), (0.95, 2.92), (1.3, 2.5))):
        rows.append([Vector((x, y + rng.uniform(-0.06, 0.06), z - 0.12 * x * x + rng.uniform(-0.05, 0.05) + (0.0 if abs(x) < 2 else -0.25))) for x in (-3.0, -2.35, -1.7, -1.1, -0.5, 0.1, 0.7, 1.3, 1.9, 2.5, 3.05)])
    p.grid(rows, plain(0.95, 0.4, 0.85))
    for x, z, w in ((-0.9, 2.95, 0.34), (0.55, 3.05, 0.26), (1.35, 2.86, 0.4), (-1.7, 2.7, 0.3)):
        p.crag((x, -0.02, z), (w * 1.3, w, w), rot=rng.uniform(0, 3), cuts=1, planes=7, keep=ROUND)
    for side in (-1, 1):
        bank(p, side, 0.95, 3.4, 0.4, 0.5, -0.9)
    sill(p, 1.02, -0.45, 0.3)
    for path, r in ((((-0.78, -0.42, 2.34), (-0.7, -0.5, 2.0), (-0.8, -0.46, 1.62), (-0.72, -0.5, 1.3)), 0.05), (((-0.42, -0.42, 2.3), (-0.46, -0.5, 2.02), (-0.38, -0.47, 1.78)), 0.036),
                    (((0.3, -0.42, 2.32), (0.36, -0.5, 2.05), (0.28, -0.48, 1.86)), 0.032), (((0.8, -0.42, 2.34), (0.86, -0.5, 1.95), (0.78, -0.48, 1.5), (0.9, -0.5, 1.02), (0.84, -0.48, 0.7)), 0.055),
                    (((1.5, -0.44, 2.4), (1.2, -0.56, 2.5), (0.7, -0.54, 2.42), (0.2, -0.56, 2.52), (-0.35, -0.52, 2.44)), 0.07)):
        root(p, path, r)
    p.done(sharp=0.62, shade=0.8, reach=0.45)


def build():
    down()
    up()
