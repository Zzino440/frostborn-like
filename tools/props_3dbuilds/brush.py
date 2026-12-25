"""Pennelli comuni a paint.py e paint_single.py: mappe cotte da kit.py, posto dei pezzi nell'atlante, rumori, grana, pieghe, salvataggio.
Chi li usa si lancia con <cartella con maps.npz e kit*.json> <uscita senza estensione>.
"""
import glob, json, os, sys
import numpy as np
from PIL import Image

WORK, OUT = sys.argv[1], sys.argv[2]
WALL = "assets/environment/buildings/wall/"
K = 2                                                   # si dipinge al doppio e si dimezza alla fine
kits = [json.load(open(f)) for f in glob.glob(os.path.join(WORK, "kit*.json"))]; marks = {k: v for q in kits for k, v in q["marks"].items()}; SIDE = kits[0].get("side", 1024); N = SIDE * K
CELL = {"trunk": (0, 0, 128, 512), "pole": (128, 0, 64, 512), "plank_a": (192, 0, 72, 512), "plank_b": (264, 0, 72, 512), "plank_c": (336, 0, 72, 512),
    "hide": (408, 0, 312, 384), "rung": (408, 384, 40, 128), "end": (448, 384, 64, 64), "hurdle": (720, 0, 304, 200), "wrap": (720, 200, 304, 72), "skull": (720, 272, 240, 240),
    "cover": (0, 512, 384, 400), "furs": (384, 512, 320, 160), "stone_a": (704, 512, 160, 160), "stone_b": (864, 512, 160, 160), "basket": (384, 672, 320, 104), "basket_top": (704, 672, 104, 104)}
CELL = {k: tuple(q["cell"]) for k, q in kits[0]["pieces"].items()} if "pieces" in kits[0] else CELL      # gli oggetti di gen_single.py portano il loro atlante
z = np.load(os.path.join(WORK, "maps.npz")); ts, ao, pos = z["ts"] * 2 - 1, z["ao"][..., 0], z["pos"]; baked = z["ts"].sum(2) > .05
col, nor = np.zeros((N, N, 3)), np.zeros((N, N, 3)); nor[..., 2] = 1

rgb = lambda s: np.array([int(s[i:i + 2], 16) for i in (0, 2, 4)], float) / 255
mix = lambda a, b, t: a + (b - a) * np.clip(t, 0, 1)[..., None]
smooth = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))


def blur(a, s):
    r = int(3 * s) + 1; k = np.exp(-(np.arange(-r, r + 1) / s) ** 2 / 2); k /= k.sum()
    for ax in (0, 1): a = np.apply_along_axis(lambda x: np.convolve(np.pad(x, r, "edge"), k, "valid"), ax, a)
    return a


def noise(h, w, sy, sx, seed):
    """Rumore morbido con macchie di sy x sx pixel, media 0 e scarto 1."""
    g = np.random.default_rng(seed).normal(size=(max(int(h / sy) + 3, 4), max(int(w / sx) + 3, 4))).astype(np.float32); a = np.array(Image.fromarray(g, "F").resize((w, h), Image.BICUBIC), float); return (a - a.mean()) / a.std()


def rough(h, w, sy, sx, seed): return (noise(h, w, sy, sx, seed) + .55 * noise(h, w, sy / 2, sx / 2, seed + 1) + .3 * noise(h, w, max(sy / 4, 1), max(sx / 4, 1), seed + 2)) / 1.2


def photo(name): return np.asarray(Image.open(WALL + name).convert("RGB"), float) / 255
def fit(a, h, w): return np.asarray(Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8)).resize((w, h), Image.LANCZOS), float) / 255


def box(name):
    x, y, w, h = (q * K for q in CELL[name]); return slice(y, y + h), slice(x, x + w)


def bumps(height, k):
    """Normali (verso l'alto dell'immagine = +y) di un'altezza in pixel."""
    gy, gx = np.gradient(height); n = np.stack([-gx * k, gy * k, np.ones_like(gx)], 2); return n / np.linalg.norm(n, axis=2, keepdims=True)


def put(name, c, height=None, k=1.):
    """Colora la cella; `height` aggiunge grana alle normali cotte (o le fa da sola dove non c'è cottura)."""
    s = box(name); col[s] = np.clip(c, 0, 1); base = ts[s] if baked[s].any() else np.dstack([np.zeros(c.shape[:2])] * 2 + [np.ones(c.shape[:2])]); base = np.where(baked[s][..., None], base, (0, 0, 1))
    if height is not None: d = bumps(height, k); base = np.dstack([base[..., 0] + d[..., 0], base[..., 1] + d[..., 1], base[..., 2] * d[..., 2]])
    nor[s] = base / np.linalg.norm(base, axis=2, keepdims=True).clip(1e-6)


def cavity(name):
    """Pieghe (−) e spigoli (+) dalla divergenza delle normali cotte."""
    s = box(name); n = ts[s] * baked[s][..., None]; d = np.gradient(n[..., 0], axis=1) - np.gradient(n[..., 1], axis=0); return np.clip(blur(d, 1.6) * 9, -1, 1)


def near(p, points, r):
    """1 al centro di uno dei punti (mm), 0 oltre il suo raggio r (mm)."""
    out = np.zeros(p.shape[:2])
    for q, k in zip(points, r): out = np.maximum(out, 1 - np.linalg.norm(p - np.array(q) / 1000, axis=2) / (k / 1000))
    return np.clip(out, 0, 1)


def save(isles, grade, back, orm=None):
    """Fuori dalle isole mette il colore vicino (le mipmap non prendono il nero), applica `grade` a ogni pezzo, dimezza e scrive le immagini."""
    empty = col.sum(2) == 0
    for name in isles:
        s = box(name); c, ok = col[s], baked[s]; w1 = ok.astype(float); acc = c * w1[..., None]
        for q in (2, 5, 12): g = blur(w1, q); m = ~ok & (g > .02); fill = np.stack([blur(acc[..., i], q) for i in range(3)], 2) / g[..., None].clip(1e-4); c = np.where(m[..., None], fill, c); ok = ok | m; w1 = ok.astype(float); acc = c * w1[..., None]
        col[s] = c
    col[empty] = rgb(back)
    for name in CELL: col[box(name)] *= np.array(grade(name))
    half = lambda a: a.reshape(N // 2, 2, N // 2, 2, 3).mean((1, 3)); a = half(col); n = half(nor); n /= np.linalg.norm(n, axis=2, keepdims=True); png = lambda q, end: Image.fromarray((np.clip(q, 0, 1) * 255).round().astype(np.uint8)).save(OUT + end)
    png(a, "_albedo_v01.png"); png(n * .5 + .5, "_normal_v01.png"); print("PAINT", OUT, a.reshape(-1, 3).mean(0).round(2))
    if orm is not None: png(half(orm), "_orm_v01.png")
