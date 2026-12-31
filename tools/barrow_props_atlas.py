"""Atlante dei materiali degli arredi dei tumuli (docs/dungeon.md → «Il kit»): 16 riquadri da 256 px, dipinti qui coi numeri;
le due querce sono le tavole e i tronchi dei muri della base, così porte e panche sono lo stesso legno. Colori smorzati come fuori:
la luce delle torce scalda già da sola. Escono due immagini: colore con l'altezza nell'alfa, e normali. I riquadri li sa anche
tools/blender/barrow_kit/core.py (`CELLS`): stesso ordine, da sinistra a destra e dall'alto in basso.
Uso: python3 -I tools/barrow_props_atlas.py <cartella>
"""
import math
import os
import sys

import numpy as np
from PIL import Image

out = sys.argv[1]
WOOD = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../assets/environment/buildings/wall")
PLANKS = ((8, 60), (210, 258), (324, 364), (455, 508))      # tavole intere, senza le fessure
LOGS = ((270, 362), (140, 250))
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


def timber(name, boards, tint, level, contrast):
    """Legno della base (assets/environment/buildings/wall): `boards` = strisce (da, a) in pixel, messe in piedi una accanto all'altra."""
    img = Image.open(f"{WOOD}/build_wall_wood_{name}_albedo_v01.png").convert("RGB")
    strips = [img.crop((0, a, img.width, b)).rotate(90, expand=True).resize((N // len(boards), N), Image.LANCZOS) for a, b in boards]
    color = np.concatenate([np.asarray(s).astype(float) for s in strips], 1)
    color = np.pad(color, ((0, 0), (0, N - color.shape[1]), (0, 0)), "edge")
    grey = color.mean(2)
    h = np.clip(0.5 + (grey - grey.mean()) / 90, 0, 1)
    color = (color - color.mean((0, 1))) * contrast + color.mean((0, 1)) / grey.mean() * level
    return color * np.array(tint), h


def oak():
    return timber("plank", PLANKS, (1.13, 0.985, 0.83), 78, 0.9)


def old_oak():
    return timber("log", LOGS, (1.03, 1.0, 0.94), 92, 0.75)


def carved():
    color, h = wood((52, 41, 32), (92, 72, 55), (134, 108, 84), 2)
    b = braid()
    edge = np.maximum(step(0.06, 0.03, U), step(0.94, 0.97, U))
    b = np.maximum(b, edge)
    return color * (0.5 + 0.72 * b)[..., None], h * 0.2 + b * 0.8


def clay():
    n, fine = noise(5, 5, 4), noise(40, 14, 3)
    color = ramp(n * 0.6 + fine * 0.4, (74, 56, 46), (116, 88, 70), (152, 124, 102))
    band = np.maximum(step(0.035, 0.02, np.abs(V - 0.3)), step(0.05, 0.035, np.abs(V - 0.5 - 0.04 * np.sin(U * math.tau * 6))))
    band = band * step(0.12, 0.4, n)
    return color * (1 - band)[..., None] + np.array((58, 46, 40.0)) * band[..., None], 0.4 + 0.3 * fine + 0.1 * n


def iron(rust):
    d, e, tint = cells(90)
    dents = np.clip(d, 0, 1)
    fine = noise(40, 40, 3)
    t = 0.25 + dents * 0.35 + fine * 0.3
    color = ramp(t, (24, 25, 28), (50, 52, 57), (92, 95, 100))
    r = step(1 - rust, 1.15 - rust, noise(6, 6, 5))
    color = color * (1 - r)[..., None] + ramp(fine, (44, 33, 26), (80, 58, 43), (110, 82, 60)) * r[..., None]
    return color, dents * 0.6 + fine * 0.25 + r * 0.15


def bone():
    n, fine = noise(4, 3, 5), noise(34, 6, 3)
    crack = step(0.06, 0.0, np.abs(noise(5, 3, 3) - 0.5))
    color = ramp(n * 0.6 + fine * 0.4, (98, 82, 60), (150, 136, 108), (192, 180, 152))
    return color * (1 - 0.45 * crack)[..., None], 0.6 + 0.3 * fine - 0.5 * crack


def fur():
    """Pelo a ciocche sottili: dalla schiena (U = 0,5) scende verso i fianchi e la coda, le punte chiare sopra le radici scure di quelle dopo."""
    noise(3, 3, 2), rng.random((14, 60)), rng.random((14, 90))       # i numeri a caso di prima: così gli altri riquadri restano uguali
    patch = noise(4, 3, 3)
    own = np.random.default_rng(41)
    big = N * 3
    t = np.full((big, big), 0.12)
    roots = own.random((7600, 2)) * (1.0, 1.1) - (0.0, 0.08)
    for x, y in roots[np.argsort(-roots[:, 1])]:                     # dal fondo in su: ognuna copre la radice di quella sotto
        side = np.clip((x - 0.5) / 0.22, -1, 1)
        way = side * 0.62 + own.normal(0, 0.2) + 0.35 * (patch[int(np.clip(y, 0, 0.99) * N), int(x * N)] - 0.5)
        long, wide, bright = own.uniform(24, 50), own.uniform(2.6, 5.2), own.uniform(0.62, 1.12)
        x0, x1 = int(max(x * big - 40, 0)), int(min(x * big + 40, big))
        y0, y1 = int(max(y * big - 8, 0)), int(min(y * big + 56, big))
        if x1 <= x0 or y1 <= y0:
            continue
        gy, gx = np.mgrid[y0:y1, x0:x1]
        dx, dy = gx - x * big, gy - y * big
        along = (dx * math.sin(way) + dy * math.cos(way)) / long
        across = dx * math.cos(way) - dy * math.sin(way) + own.uniform(-7, 7) * along * along
        half = wide * np.clip(1 - along, 0, 1) ** 0.6
        inside = (along > 0) & (along < 1) & (np.abs(across) < half)
        lit = (0.1 + 0.85 * np.clip(along, 0, 1) ** 1.3) * bright * (1 - 0.35 * np.abs(across) / (half + 0.01))
        t[y0:y1, x0:x1] = np.where(inside, lit, t[y0:y1, x0:x1])
    t = np.clip(t, 0, 1).reshape(N, 3, N, 3).mean((1, 3)) * 0.8 + patch * 0.2
    spine = np.exp(-((U - 0.5) / 0.12) ** 2)
    color = ramp(t, (50, 43, 37), (122, 107, 91), (206, 187, 158)) * (1 - 0.3 * spine)[..., None]
    return color, t


def cloth():
    weave = 0.5 + 0.25 * np.sin(U * math.tau * 64) + 0.25 * np.sin(V * math.tau * 64)
    dirt = noise(4, 3, 5)
    color = ramp(0.35 * weave + 0.65 * dirt, (60, 32, 27), (100, 54, 43), (130, 78, 62))
    b = braid(0.05, 0.5, 0.15)
    pale = np.array((168, 148, 114.0)) * (0.55 + 0.5 * dirt)[..., None]
    mark = step(0.15, 0.4, b) * step(0.02, 0.4, dirt)
    band = np.maximum(step(0.03, 0.02, np.abs(U - 0.17)), step(0.03, 0.02, np.abs(U - 0.83))) * step(0.1, 0.4, dirt)
    mark = np.maximum(mark, band)
    color = color * (1 - mark)[..., None] + pale * mark[..., None]
    return color, 0.4 + 0.3 * weave + 0.2 * mark


def wax():
    n = noise(6, 3, 4)
    return ramp(n * 0.6 + V * 0.4, (192, 176, 142), (166, 146, 112), (130, 106, 76)), 0.5 + 0.3 * n


def fractures(count, seed):
    """Crepe del ghiaccio di lago: lunghe, quasi dritte, con qualche ramo che si assottiglia. La linea, e il velo che ha da un lato."""
    own = np.random.default_rng(seed)
    line, veil = np.zeros((N, N)), np.zeros((N, N))
    todo = [(own.random(), own.random(), own.random() * math.tau, own.uniform(0.7, 1.2), 1.0) for _ in range(count)]
    while todo:
        x, y, way, long, strong = todo.pop()
        left = long
        while left > 0:
            dx, dy = (U - x + 0.5) % 1 - 0.5, (V - y + 0.5) % 1 - 0.5
            far = np.hypot(dx, dy) * N
            aside = (dy * math.cos(way) - dx * math.sin(way)) * N
            thin = strong * (0.3 + 0.7 * left / long)
            line = np.maximum(line, thin * step(0.5 + 1.1 * thin, 0.2, far))
            veil = np.maximum(veil, thin * np.exp(-far / (16.0 * thin + 1)) * step(-1.0, 1.5, aside))
            if strong == 1.0 and own.random() < 0.016:
                todo.append((x, y, way + own.choice((-1, 1)) * own.uniform(0.35, 0.9), long * own.uniform(0.2, 0.45), 0.55))
            way += own.normal(0, 0.035) + (own.choice((-1, 1)) * own.uniform(0.2, 0.5) if own.random() < 0.03 else 0)
            x, y, left = x + math.cos(way) * 0.004, y + math.sin(way) * 0.004, left - 0.004
    return line, veil


def ice():
    cells(14)                                # i numeri a caso di prima: così gli altri riquadri restano uguali
    noise(5, 5, 3)
    n = noise(5, 5, 5)
    line, veil = fractures(5, 12)
    color = ramp(0.75 * n + 0.3 * veil, (59, 85, 106), (107, 139, 162), (162, 192, 209))
    white = 0.75 * line + 0.22 * veil
    color = color * (1 - white)[..., None] + np.array((196, 216, 224.0)) * white[..., None]
    return color, 0.4 + 0.3 * n + 0.2 * line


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
    color = color * (1 - 0.6 * moss)[..., None] + np.array((76, 84, 52.0)) * (0.6 * moss)[..., None]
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
    color = ramp(n * 0.5 + (1 - V) * 0.5, (98, 66, 46), (142, 102, 72), (184, 150, 112))
    s = step(0.34, 0.22, spots) * (tint > 0.35)
    return color * (1 - s)[..., None] + np.array((226, 208, 172.0)) * s[..., None], 0.5 + 0.3 * s + 0.15 * n


def bronze():
    d, e, tint = cells(120)
    n = noise(8, 8, 4)
    color = ramp(np.clip(d, 0, 1) * 0.35 + n * 0.45, (54, 44, 30), (118, 96, 62), (180, 154, 108))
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
Image.fromarray(color, "RGBA").save(f"{out}/barrow_props_base_albedo_height_v04.png")
# le normali a metà misura: i fusi sono piani come quelli delle terre, e la memoria va alla terra del pavimento
Image.fromarray(normal, "RGB").resize((N * 2, N * 2), Image.BOX).save(f"{out}/barrow_props_base_normal_v04.png")
