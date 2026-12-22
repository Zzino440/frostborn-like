"""Atlante dei materiali degli arredi dei tumuli (docs/dungeon.md → «Il kit»): 16 riquadri da 256 px, dipinti qui coi numeri,
senza foto né sorgenti esterne. Escono due immagini: colore con l'altezza nell'alfa, e normali. I riquadri li sa anche
tools/blender/barrow_kit/core.py (`CELLS`): stesso ordine, da sinistra a destra e dall'alto in basso.
Uso: python3 -I tools/barrow_props_atlas.py <cartella>
"""
import math
import sys

import numpy as np
from PIL import Image

out = sys.argv[1]
N = 256
rng = np.random.default_rng(7)
V, U = np.mgrid[0:N, 0:N] / N      # V = lungo la vena, U = di traverso


def noise(fu, fv, octaves=4, gain=0.5):
    """Rumore che si ripete, fra 0 e 1: `fu`, `fv` = quante gobbe per riquadro nei due versi."""
    total = np.zeros((N, N))
    amp = 1.0
    for _ in range(octaves):
        grid = rng.random((max(1, int(fv)), max(1, int(fu))))
        gv, gu = grid.shape
        y, x = V * gv, U * gu
        y0, x0 = np.floor(y).astype(int), np.floor(x).astype(int)
        ty, tx = y - y0, x - x0
        ty, tx = ty * ty * (3 - 2 * ty), tx * tx * (3 - 2 * tx)
        a = grid[y0 % gv, x0 % gu] * (1 - tx) + grid[y0 % gv, (x0 + 1) % gu] * tx
        b = grid[(y0 + 1) % gv, x0 % gu] * (1 - tx) + grid[(y0 + 1) % gv, (x0 + 1) % gu] * tx
        total += (a * (1 - ty) + b * ty) * amp
        amp *= gain
        fu, fv = min(fu * 2, N), min(fv * 2, N)
    lo, hi = np.percentile(total, 1), np.percentile(total, 99)
    return np.clip((total - lo) / (hi - lo), 0, 1)


def cells(count):
    """Celle di Voronoi che si ripetono: distanza dal centro più vicino e dal bordo, tinta a caso della cella."""
    pts = rng.random((count, 2))
    best = np.full((N, N), 9.0)
    second = best.copy()
    tint = np.zeros((N, N))
    for x, y in pts:
        dx, dy = np.abs(U - x), np.abs(V - y)
        d = np.hypot(np.minimum(dx, 1 - dx), np.minimum(dy, 1 - dy))
        near = d < best
        second = np.where(near, best, np.minimum(second, d))
        tint = np.where(near, rng.random(), tint)
        best = np.where(near, d, best)
    return best * math.sqrt(count), (second - best) * math.sqrt(count), tint


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def ramp(t, *stops):
    """Colori (0–255) a intervalli uguali lungo t."""
    t = np.clip(t, 0, 1) * (len(stops) - 1)
    i = np.minimum(t.astype(int), len(stops) - 2)
    s = np.array(stops, float)
    return s[i] * (1 - (t - i))[..., None] + s[i + 1] * (t - i)[..., None]


def braid(width=0.07, period=0.5, amp=0.24, across=0.5):
    """Treccia a due capi lungo V: altezza (0 fondo, 1 dorso); agli incroci un capo passa sopra e l'altro sotto."""
    h = np.zeros((N, N))
    t = np.linspace(-0.1, 1.1, 700)
    for k in (0, 1):
        phase = t / period * math.tau + k * math.pi
        best, over = np.full((N, N), 9.0), np.zeros((N, N))
        for x, y, o in zip(across + amp * np.sin(phase), t, 0.78 + 0.22 * np.cos(phase)):
            d = np.hypot(U - x, V - y)
            near = d < best
            best, over = np.where(near, d, best), np.where(near, o, over)
        body = np.clip(1 - (best / width) ** 2, 0, 1) ** 0.4 * over
        h = np.maximum(h, body * (1 - 0.35 * step(width * 0.3, width * 0.1, best)))       # solco in mezzo al capo
    return h


def wood(dark, mid, light, cracks=5):
    warp = noise(2, 3) * 0.10
    grain = noise(46, 3, 3)
    lines = 0.5 + 0.5 * np.sin((U + warp) * math.tau * 9 + noise(3, 2) * 7)
    adze = noise(5, 9, 2)                                    # colpi d'ascia
    t = grain * 0.5 + lines * 0.22 + adze * 0.28
    h = grain * 0.35 + adze * 0.45 + 0.2
    split = np.zeros((N, N))
    for _ in range(cracks):
        x, y, l = rng.random(), rng.random(), rng.uniform(0.12, 0.4)
        d = np.abs(U - x - (noise(1, 3, 2) - 0.5) * 0.06)
        split = np.maximum(split, step(0.012, 0.002, d) * step(l, l * 0.6, np.abs(V - y)))
    color = ramp(t, dark, mid, light) * (1 - 0.75 * split)[..., None]
    return color, h * (1 - 0.8 * split)


def oak():
    return wood((40, 30, 22), (84, 62, 45), (128, 99, 72))


def old_oak():
    return wood((52, 45, 38), (98, 87, 74), (146, 132, 114), 8)


def carved():
    color, h = wood((46, 30, 19), (92, 62, 38), (138, 100, 66), 2)
    b = braid()
    edge = np.maximum(step(0.06, 0.03, U), step(0.94, 0.97, U))
    b = np.maximum(b, edge)
    return color * (0.32 + 0.95 * b)[..., None], h * 0.2 + b * 0.8


def clay():
    n, fine = noise(5, 5, 4), noise(40, 14, 3)
    color = ramp(n * 0.6 + fine * 0.4, (72, 36, 22), (124, 68, 42), (166, 104, 68))
    band = np.maximum(step(0.035, 0.02, np.abs(V - 0.3)), step(0.05, 0.035, np.abs(V - 0.5 - 0.04 * np.sin(U * math.tau * 6))))
    band = band * step(0.12, 0.4, n)
    return color * (1 - band)[..., None] + np.array((52, 34, 28.0)) * band[..., None], 0.4 + 0.3 * fine + 0.1 * n


def iron(rust):
    d, e, tint = cells(90)
    dents = np.clip(d, 0, 1)
    fine = noise(40, 40, 3)
    t = 0.25 + dents * 0.35 + fine * 0.3
    color = ramp(t, (24, 25, 28), (50, 52, 57), (92, 95, 100))
    r = step(1 - rust, 1.15 - rust, noise(6, 6, 5))
    color = color * (1 - r)[..., None] + ramp(fine, (42, 27, 19), (86, 54, 34), (120, 80, 50)) * r[..., None]
    return color, dents * 0.6 + fine * 0.25 + r * 0.15


def bone():
    n, fine = noise(4, 3, 5), noise(34, 6, 3)
    crack = step(0.06, 0.0, np.abs(noise(5, 3, 3) - 0.5))
    color = ramp(n * 0.6 + fine * 0.4, (98, 82, 60), (150, 136, 108), (192, 180, 152))
    return color * (1 - 0.45 * crack)[..., None], 0.6 + 0.3 * fine - 0.5 * crack


def fur():
    warp = (noise(3, 3, 2) - 0.5) * 0.25
    strands = np.zeros((N, N))
    for f in (60, 90):
        base = rng.random((14, f))
        y, x = V * 14, (U + warp) * f
        yi, xi = np.floor(y).astype(int), np.floor(x).astype(int)
        y2 = y + base[yi % 14, xi % f]
        fall = 1 - (y2 % 1.0)
        strands = np.maximum(strands, fall * (0.5 + 0.5 * base[np.floor(y2).astype(int) % 14, (xi * 7) % f]))
    t = strands * 0.7 + noise(4, 3, 3) * 0.3
    spine = np.exp(-((U - 0.5) / 0.16) ** 2)
    color = ramp(t, (44, 38, 34), (98, 86, 74), (158, 144, 124)) * (1 - 0.45 * spine)[..., None]
    return color, t


def cloth():
    weave = 0.5 + 0.25 * np.sin(U * math.tau * 64) + 0.25 * np.sin(V * math.tau * 64)
    dirt = noise(4, 3, 5)
    color = ramp(0.35 * weave + 0.65 * dirt, (58, 20, 16), (106, 38, 28), (140, 58, 40))
    b = braid(0.05, 0.5, 0.15)
    pale = np.array((176, 146, 96.0)) * (0.55 + 0.5 * dirt)[..., None]
    mark = step(0.15, 0.4, b) * step(0.02, 0.4, dirt)
    band = np.maximum(step(0.03, 0.02, np.abs(U - 0.17)), step(0.03, 0.02, np.abs(U - 0.83))) * step(0.1, 0.4, dirt)
    mark = np.maximum(mark, band)
    color = color * (1 - mark)[..., None] + pale * mark[..., None]
    return color, 0.4 + 0.3 * weave + 0.2 * mark


def wax():
    n = noise(6, 3, 4)
    return ramp(n * 0.6 + V * 0.4, (196, 176, 134), (172, 146, 102), (136, 104, 66)), 0.5 + 0.3 * n


def ice():
    d, e, tint = cells(14)
    vein = np.maximum(step(0.09, 0.0, e), step(0.03, 0.0, np.abs(noise(5, 5, 3) - 0.5)) * 0.7)
    n = noise(5, 5, 5)
    color = ramp(0.55 * n + 0.45 * tint, (36, 70, 98), (70, 116, 146), (120, 164, 186))
    color = color * (1 - vein)[..., None] + np.array((176, 206, 218.0)) * vein[..., None]
    return color, 0.4 + 0.3 * n + 0.3 * vein


def slag():
    d, e, tint = cells(46)
    n = noise(12, 12, 4)
    color = ramp(0.5 * tint + 0.5 * n, (20, 19, 20), (50, 46, 46), (92, 84, 80))
    r = step(0.55, 0.8, noise(5, 5, 4))
    color = color * (1 - 0.6 * r)[..., None] + np.array((96, 50, 28.0)) * (0.6 * r)[..., None]
    return color * (0.4 + 0.6 * step(0.0, 0.25, e))[..., None], np.clip(1.1 - d, 0, 1)


def bark():
    ridges = noise(16, 3, 4)
    n = noise(5, 5, 3)
    color = ramp(ridges * 0.75 + n * 0.25, (26, 21, 17), (62, 50, 40), (102, 86, 68))
    moss = step(0.66, 0.9, noise(4, 4, 4))
    color = color * (1 - 0.6 * moss)[..., None] + np.array((74, 86, 42.0)) * (0.6 * moss)[..., None]
    return color, ridges


def linen():
    folds = 0.5 + 0.5 * np.sin(V * math.tau * 5 + noise(2, 2, 2) * 5)
    dirt = noise(4, 4, 5)
    wrap = step(0.06, 0.0, np.abs((V * 7 + U * 0.8) % 1.0 - 0.5))
    color = ramp(dirt * 0.65 + folds * 0.35, (92, 78, 58), (146, 128, 98), (190, 174, 142)) * (1 - 0.4 * wrap)[..., None]
    return color, 0.3 + 0.5 * folds - 0.3 * wrap


def water():
    n = noise(3, 3, 4)
    ring = 0.5 + 0.5 * np.sin(np.hypot(U - 0.42, V - 0.55) * 60 + n * 5)
    color = ramp(n * 0.7 + ring * 0.12, (8, 11, 14), (22, 28, 33), (52, 62, 68))
    return color, 0.5 + 0.05 * ring


def cap():
    spots, e, tint = cells(22)
    n = noise(6, 6, 4)
    color = ramp(n * 0.5 + (1 - V) * 0.5, (104, 54, 26), (160, 96, 48), (202, 152, 92))
    s = step(0.34, 0.22, spots) * (tint > 0.35)
    return color * (1 - s)[..., None] + np.array((226, 208, 172.0)) * s[..., None], 0.5 + 0.3 * s + 0.15 * n


def bronze():
    d, e, tint = cells(120)
    n = noise(8, 8, 4)
    color = ramp(np.clip(d, 0, 1) * 0.35 + n * 0.45, (54, 38, 18), (128, 92, 42), (198, 156, 84))
    green = step(0.68, 0.9, noise(5, 5, 4)) * 0.6
    return color * (1 - green)[..., None] + np.array((62, 92, 74.0)) * green[..., None], np.clip(d, 0, 1) * 0.6 + n * 0.2


ORDER = (oak(), old_oak(), carved(), iron(0.18), clay(), bone(), fur(), cloth(),
         wax(), ice(), slag(), bark(), linen(), water(), cap(), bronze())

color = np.zeros((N * 4, N * 4, 4), np.uint8)
normal = np.zeros((N * 4, N * 4, 3), np.uint8)
for i, (rgb, h) in enumerate(ORDER):
    y, x = i // 4 * N, i % 4 * N
    h = np.clip(h, 0, 1)
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * -3.0
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 3.0       # verde in su (OpenGL)
    length = np.sqrt(dx * dx + dy * dy + 1)
    color[y:y + N, x:x + N, :3] = np.clip(rgb, 0, 255)
    color[y:y + N, x:x + N, 3] = np.clip(h * 255, 1, 255)
    normal[y:y + N, x:x + N] = np.stack([(dx / length + 1) * 127.5, (dy / length + 1) * 127.5, (1 / length + 1) * 127.5], -1)
Image.fromarray(color, "RGBA").save(f"{out}/barrow_props_base_albedo_height_v01.png")
Image.fromarray(normal, "RGB").save(f"{out}/barrow_props_base_normal_v01.png")
