"""Stendardi delle terre (docs/progression.md → «Le terre conosciute»): sei tele tinte, ognuna col luogo unico della sua terra, e le icone.

Uso: python3 tools/land_banners.py
Stessa tela, stessa asta e stessa inquadratura degli stendardi di guerra (tools/war_banners.py), ma cucite in casa: niente buchi e poche
frange. Scrive in assets/environment/buildings/lands/build_banner_<terra>_cloth_v01.png e _icon_v01.png. I segni sono disegnati qui,
a mano libera: niente immagini di altri.
"""
import math
import os
import random

from war_banners import HERE, cloth, icon, line, poly, ring

OUT = os.path.join(HERE, "lands")
X, Y = 128, 178
# terra → tinta della tela, colore del segno, sfumatura in basso
LOOKS = {"pine_forest": ((52, 74, 56), (206, 200, 160), (34, 42, 32)), "stone_field": ((96, 98, 100), (226, 222, 208), (56, 56, 58)),
         "dark_wood": ((62, 50, 40), (204, 166, 104), (36, 28, 24)), "rock_gorge": ((128, 74, 46), (236, 214, 176), (72, 42, 30)),
         "dead_forest": ((58, 54, 72), (178, 196, 206), (34, 32, 44)), "iron_peaks": ((38, 64, 84), (222, 236, 242), (24, 40, 54))}


def pine(d, _n, c):
    """Due pini in piedi e quello caduto."""
    for dx, h in ((-40, 1.0), (34, 0.78)):
        x, foot = X + dx, Y + 34
        line(d, [(x, foot + 14), (x, foot - 20)], 9, c)
        for step in range(3):
            top, wide = foot - 26 - step * 34 * h, (44 - step * 9) * h
            poly(d, [(x - wide, top + 34 * h), (x, top - 14 * h), (x + wide, top + 34 * h)], c)
    line(d, [(X - 72, Y + 84), (X + 66, Y + 62)], 13, c)
    for i in range(5):
        x, y = X - 14 + i * 19, Y + 74 - i * 3
        line(d, [(x, y), (x + 13, y - 18)], 5, c)
        line(d, [(x, y), (x + 15, y + 15)], 5, c)


def colossus(d, _n, c):
    """La testa di pietra, spaccata a metà."""
    hole = LOOKS["stone_field"][0]
    poly(d, [(X - 50, Y - 58), (X - 26, Y - 84), (X + 22, Y - 86), (X + 50, Y - 60), (X + 54, Y + 2), (X + 38, Y + 62), (X + 14, Y + 88), (X - 14, Y + 88),
             (X - 38, Y + 62), (X - 54, Y + 2)], c)
    for s in (-1, 1):
        poly(d, [(X + 10 * s, Y - 18), (X + 40 * s, Y - 28), (X + 40 * s, Y - 14), (X + 12 * s, Y - 6)], hole)
    poly(d, [(X - 8, Y - 10), (X + 8, Y - 10), (X + 13, Y + 26), (X - 13, Y + 26)], hole)
    poly(d, [(X - 6, Y - 12), (X + 6, Y - 12), (X + 9, Y + 21), (X - 9, Y + 21)], c)
    line(d, [(X - 22, Y + 46), (X + 22, Y + 46)], 6, hole)
    line(d, [(X + 28, Y - 90), (X + 10, Y - 54), (X + 32, Y - 34), (X + 20, Y + 6), (X + 42, Y + 30), (X + 26, Y + 74)], 7, hole)


def oak(d, _n, c):
    """La quercia con le radici."""
    poly(d, [(X - 15, Y + 48), (X - 9, Y - 12), (X + 9, Y - 12), (X + 15, Y + 48)], c)
    for s in (-1, 1):
        line(d, [(X, Y - 4), (X + 34 * s, Y - 34)], 9, c)
        for reach, low in ((30, 76), (58, 66)):
            line(d, [(X + 8 * s, Y + 42), (X + reach * 0.6 * s, Y + 56), (X + reach * s, Y + low)], 8, c)
    line(d, [(X, Y + 44), (X, Y + 84)], 8, c)
    for x, y, r in ((0, -62, 34), (-36, -44, 27), (36, -44, 27), (-20, -78, 24), (20, -78, 24)):
        d.ellipse([(X + x - r) * 4, (Y + y - r) * 4, (X + x + r) * 4, (Y + y + r) * 4], fill=c)


def bones(d, _n, c):
    """Le costole del gigante che escono da terra."""
    line(d, [(X, Y - 84), (X, Y + 58)], 13, c)
    for i in range(4):
        y, wide = Y - 60 + i * 30, 70 - abs(i - 1) * 9
        for s in (-1, 1):
            arc = [(X + s * wide * math.sin(t * math.pi * 0.62), y + 34 * (1 - math.cos(t * math.pi * 0.62)) * 0.9) for t in [k / 8 for k in range(9)]]
            for k in range(8):
                line(d, arc[k:k + 2], 10 - k * 0.6, c)
    line(d, [(X - 78, Y + 80), (X - 30, Y + 70), (X + 26, Y + 76), (X + 78, Y + 68)], 7, c)


def stones(d, _n, c):
    """Il cerchio di pietre, col fuoco in mezzo."""
    for i in range(9):
        a = math.radians(i * 40 - 90)
        x, y, tall = X + math.cos(a) * 66, Y + math.sin(a) * 60, 17 + 4 * math.sin(i * 2.1)
        lean = 3 * math.sin(i * 1.7)
        poly(d, [(x - 9, y + tall), (x - 7 + lean, y - tall + 5), (x + 1 + lean, y - tall - 2), (x + 8 + lean, y - tall + 7), (x + 10, y + tall)], c)
    ring(d, X, Y + 2, 18, 6, c)


def ship(d, _n, c):
    """La nave: scafo, prua che si alza, vela a righe."""
    hole = LOOKS["iron_peaks"][0]
    poly(d, [(X - 78, Y + 6), (X - 62, Y + 34), (X + 62, Y + 34), (X + 78, Y + 6), (X + 56, Y + 62), (X + 30, Y + 74), (X - 30, Y + 74), (X - 56, Y + 62)], c)
    for s in (-1, 1):
        line(d, [(X + 70 * s, Y + 26), (X + 80 * s, Y - 4), (X + 72 * s, Y - 30)], 9, c)
        ring(d, X + 64 * s, Y - 34, 10, 6, c)
    line(d, [(X, Y + 40), (X, Y - 88)], 8, c)
    poly(d, [(X - 46, Y - 78), (X + 46, Y - 78), (X + 54, Y + 8), (X, Y + 18), (X - 54, Y + 8)], c)
    for dx in (-30, 0, 30):
        line(d, [(X + dx * 0.95, Y - 72), (X + dx * 1.1, Y + 4 + (6 if dx == 0 else 0))], 7, hole)
    line(d, [(X - 74, Y + 92), (X - 38, Y + 86), (X, Y + 92), (X + 38, Y + 86), (X + 74, Y + 92)], 6, c)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for i, (land, draw) in enumerate(zip(LOOKS, (pine, colossus, oak, bones, stones, ship)), 21):
        made = cloth(i, random.Random(i), LOOKS[land], draw, 5)
        made.save(os.path.join(OUT, f"build_banner_{land}_cloth_v01.png"))
        icon(made).save(os.path.join(OUT, f"build_banner_{land}_icon_v01.png"))
        print(land)
