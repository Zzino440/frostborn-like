"""Stendardi di guerra dell'assalto (docs/gameplay.md → «Assalto»): sette tele tinte e sfrangiate, un segno a livello, e le loro icone.

Uso: python3 tools/war_banners.py
Legge la tela e l'icona dello stendardo di lana (stessa asta, stessa inquadratura) e scrive in assets/environment/buildings/raid/
build_war_banner_<n>_cloth_v01.png e _icon_v01.png. I segni sono disegnati qui, a mano libera: niente immagini di altri.
"""
import math
import os
import random

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

HERE = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets/environment/buildings")
OUT = os.path.join(HERE, "raid")
W, H, BIG = 256, 448, 4
# tinta della tela, colore del segno, sfumatura in basso
LOOKS = [((74, 70, 58), (206, 190, 150), (52, 44, 36)), ((62, 72, 78), (214, 208, 190), (40, 44, 50)), ((70, 82, 60), (196, 182, 132), (48, 42, 30)),
         ((122, 54, 34), (226, 200, 148), (70, 32, 24)), ((40, 38, 42), (200, 74, 44), (24, 22, 26)), ((112, 140, 156), (236, 244, 248), (66, 92, 112)),
         ((34, 48, 66), (150, 210, 236), (20, 28, 42))]
# angoli della tela nell'icona dello stendardo di lana (256 px): alto sinistra, alto destra, basso sinistra
CORNERS = ((86.5, 31.0), (167.5, 59.0), (79.0, 185.0))


def poly(d, points, color):
    d.polygon([(x * BIG, y * BIG) for x, y in points], fill=color)


def line(d, points, width, color):
    d.line([(x * BIG, y * BIG) for x, y in points], fill=color, width=int(width * BIG), joint="curve")
    for x, y in points:
        r = width / 2
        d.ellipse([(x - r) * BIG, (y - r) * BIG, (x + r) * BIG, (y + r) * BIG], fill=color)


def ring(d, x, y, r, width, color):
    d.ellipse([(x - r) * BIG, (y - r) * BIG, (x + r) * BIG, (y + r) * BIG], outline=color, width=int(width * BIG))


def sign(d, n, c):
    x, y = 128, 178
    if n == 1:                                                    # orme che salgono verso un fuoco
        for i, (dx, dy) in enumerate([(-30, 78), (26, 46), (-26, 12), (24, -18)]):
            poly(d, [(x + dx - 11, y + dy - 18), (x + dx + 11, y + dy - 18), (x + dx + 8, y + dy + 8), (x + dx - 8, y + dy + 8)], c)
            poly(d, [(x + dx - 7, y + dy + 13), (x + dx + 7, y + dy + 13), (x + dx + 6, y + dy + 24), (x + dx - 6, y + dy + 24)], c)
        poly(d, [(x - 2, y - 92), (x + 18, y - 62), (x + 12, y - 44), (x - 14, y - 44), (x - 20, y - 60)], c)
    elif n == 2:                                                  # testa di lupo di fronte
        poly(d, [(x - 62, y - 78), (x - 28, y - 42), (x, y - 50), (x + 28, y - 42), (x + 62, y - 78), (x + 58, y - 8), (x + 26, y + 36), (x + 14, y + 74),
                 (x - 14, y + 74), (x - 26, y + 36), (x - 58, y - 8)], c)
        hole = (62, 72, 78)
        poly(d, [(x - 40, y - 14), (x - 12, y + 2), (x - 30, y + 8)], hole)
        poly(d, [(x + 40, y - 14), (x + 12, y + 2), (x + 30, y + 8)], hole)
        poly(d, [(x - 10, y + 54), (x + 10, y + 54), (x, y + 66)], hole)
    elif n == 3:                                                  # tumulo con la porta e la luna sopra
        poly(d, [(x - 78, y + 62), (x - 60, y + 20), (x - 30, y - 6), (x, y - 14), (x + 30, y - 6), (x + 60, y + 20), (x + 78, y + 62)], c)
        poly(d, [(x - 15, y + 62), (x - 12, y + 18), (x + 12, y + 18), (x + 15, y + 62)], (70, 82, 60))
        ring(d, x, y - 58, 22, 9, c)
    elif n == 4:                                                  # due accette incrociate
        for s in (-1, 1):
            line(d, [(x - 52 * s, y + 70), (x + 46 * s, y - 62)], 10, c)
            poly(d, [(x + 30 * s, y - 70), (x + 74 * s, y - 86), (x + 80 * s, y - 34), (x + 50 * s, y - 40)], c)
    elif n == 5:                                                  # corno di guerra e tre punte
        arc = [(x + math.cos(a) * 62, y - 30 + math.sin(a) * 62) for a in [math.radians(20 + 14 * i) for i in range(11)]]
        for i in range(len(arc) - 1):
            line(d, arc[i:i + 2], 30 - 2.4 * i, c)
        for dx in (-36, 0, 36):
            poly(d, [(x + dx - 11, y + 86), (x + dx + 11, y + 86), (x + dx, y + 52)], c)
    elif n == 6:                                                  # stella di gelo
        for i in range(6):
            a = math.radians(60 * i + 30)
            tip = (x + math.cos(a) * 74, y + math.sin(a) * 74)
            line(d, [(x, y), tip], 8, c)
            for s in (-1, 1):
                b = a + s * math.radians(42)
                mid = (x + math.cos(a) * 44, y + math.sin(a) * 44)
                line(d, [mid, (mid[0] + math.cos(b) * 24, mid[1] + math.sin(b) * 24)], 6, c)
    else:                                                         # corona sopra una lancia
        poly(d, [(x - 58, y - 28), (x - 58, y - 76), (x - 30, y - 48), (x, y - 86), (x + 30, y - 48), (x + 58, y - 76), (x + 58, y - 28)], c)
        line(d, [(x, y - 10), (x, y + 96)], 9, c)
        poly(d, [(x - 20, y + 14), (x, y - 22), (x + 20, y + 14), (x, y + 30)], c)


def cloth(n, rng, look=None, draw=sign, frays=None):
    """La tela dipinta: `draw(d, n, colore)` mette il segno. Gli stendardi delle terre (tools/land_banners.py) passano i loro."""
    base, paint, low = look or LOOKS[n - 1]
    old = Image.open(os.path.join(HERE, "furniture/build_banner_wool_cloth_v01.png")).convert("RGBA")
    layer = Image.new("RGB", (W * BIG, H * BIG), base)
    d = ImageDraw.Draw(layer)
    draw(d, n, paint)
    for y in (26, 336):                                           # due strisce cucite
        line(d, [(14, y), (242, y)], 5, tuple(int(p * 0.8) for p in paint))
    layer = layer.resize((W, H), Image.LANCZOS)
    a = np.asarray(layer, dtype=np.float32) / 255.0
    noise = np.random.default_rng(n * 17)
    rough = np.asarray(Image.fromarray((noise.random((56, 32)) * 255).astype(np.uint8)).resize((W, H), Image.BICUBIC), dtype=np.float32) / 255.0
    fine = noise.random((H, W)).astype(np.float32)
    threads = np.asarray(Image.fromarray((noise.random((H, 40)) * 255).astype(np.uint8)).resize((W, H), Image.BICUBIC), dtype=np.float32) / 255.0
    ys, xs = np.mgrid[0:H, 0:W].astype(np.float32)
    weave = 0.94 + 0.05 * np.sin(xs * 2.1) * np.sin(ys * 2.1)
    folds = 0.9 + 0.11 * np.sin(xs / W * math.tau * 1.6 + 0.6) + 0.04 * np.sin(xs / W * math.tau * 4.1 + ys / 90)
    worn = np.clip(0.72 + (rough - 0.5) * 0.7 + (threads - 0.5) * 0.9, 0.3, 1.0)   # il colore dipinto se ne va lungo i fili
    plain = np.asarray(base, dtype=np.float32) / 255.0
    a = plain + (a - plain) * worn[..., None]
    dirt = np.clip((ys / H - 0.52) * 1.5 + (rough - 0.5) * 0.5, 0.0, 0.8)[..., None]
    a = a * (1 - dirt) + np.asarray(low, dtype=np.float32) / 255.0 * dirt
    a *= (weave * folds * (0.93 + 0.12 * fine))[..., None]
    alpha = np.asarray(old)[..., 3].astype(np.float32)
    shape = Image.fromarray(alpha.astype(np.uint8))
    s = ImageDraw.Draw(shape)
    for i in range(9 + n if frays is None else frays):            # sfrangiata in basso, lontano dall'asta
        side = -1 if i % 2 else 1
        x = 128 + side * rng.uniform(34, 124)
        edge = 380 + abs(x - 128) / 128 * 66
        deep, half = rng.uniform(12, 44), rng.uniform(2.5, 6)
        s.polygon([(x - half, edge + 8), (x + half, edge + 8), (x + rng.uniform(-3, 3), edge - deep)], fill=0)
    for _ in range(3 if frays is None else 0):                    # buchi
        x, y, r = rng.choice([-1, 1]) * rng.uniform(62, 104) + 128, rng.uniform(250, 326), rng.uniform(3, 7)
        s.ellipse([x - r, y - r * 1.6, x + r, y + r * 1.6], fill=0)
    out = np.dstack([np.clip(a, 0, 1) * 255, np.asarray(shape, dtype=np.float32)]).astype(np.uint8)
    return Image.fromarray(out, "RGBA")


def icon(new):
    """L'icona della lana con la tela cambiata: stessa asta, stesse ombre."""
    old_cloth = Image.open(os.path.join(HERE, "furniture/build_banner_wool_cloth_v01.png")).convert("RGBA")
    old = np.asarray(Image.open(os.path.join(HERE, "furniture/build_banner_wool_icon_v01.png")).convert("RGBA"), dtype=np.float32)
    (ax, ay), (bx, by), (cx, cy) = CORNERS
    m = np.linalg.inv(np.array([[(bx - ax) / W, (cx - ax) / H, ax], [(by - ay) / W, (cy - ay) / H, ay], [0, 0, 1]]))
    warp = lambda im: np.asarray(im.transform((256, 256), Image.AFFINE, tuple(m[:2].flatten()), Image.BICUBIC), dtype=np.float32)
    was, now = warp(old_cloth), warp(new)
    ys, xs = np.mgrid[0:256, 0:256].astype(np.float32)
    down = m[1, 0] * xs + m[1, 1] * ys + m[1, 2]                   # riga della tela sotto ogni pixel
    red = np.clip((old[..., 0] - old[..., 1] * 1.55) / 12, 0, 1)     # in alto davanti c'è la traversa: lì cambia solo la lana rossa
    on = np.maximum(np.clip((down - 26) / 6, 0, 1), red) * (was[..., 3] / 255.0)
    light = np.clip(old[..., :3].mean(-1) / np.maximum(was[..., :3].mean(-1), 8), 0.7, 1.5)
    light = np.asarray(Image.fromarray((light * 100).astype(np.uint8)).filter(ImageFilter.GaussianBlur(5)), dtype=np.float32) / 100
    rgb = old[..., :3] * (1 - on[..., None]) + np.clip(now[..., :3] * light[..., None] * 1.08, 0, 255) * on[..., None]
    alpha = old[..., 3] * (1 - on) + now[..., 3] * on
    return Image.fromarray(np.dstack([rgb, alpha]).clip(0, 255).astype(np.uint8), "RGBA")


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for n in range(1, 8):
        made = cloth(n, random.Random(n))
        made.save(os.path.join(OUT, f"build_war_banner_{n}_cloth_v01.png"))
        icon(made).save(os.path.join(OUT, f"build_war_banner_{n}_icon_v01.png"))
        print("banner", n)
