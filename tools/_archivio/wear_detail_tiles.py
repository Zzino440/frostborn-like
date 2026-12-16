"""Texturine di dettaglio dei vestiti (256 px, senza giunte), un livello per materiale: 0 maglia, 1 piastra graffiata,
2 cuoio, 3 tessuto (per ora piatto). Scrive due strisce 1024x256 (colore e normali) da importare come Texture2DArray
(4 fette orizzontali). Il colore ha media 0,5: lo shader lo usa come modulazione x2, quindi non cambia la tinta del capo.
Uso: python tools/wear_detail_tiles.py <cartella di uscita>"""
import sys, numpy as np
from PIL import Image

N = 256
rng = np.random.default_rng(7)
yy, xx = np.mgrid[0:N, 0:N].astype(float)


def wrap_d(a, b):
    d = np.abs(a - b) % N
    return np.minimum(d, N - d)


def blur(a, r):
    k = 2 * r + 1
    for ax in (0, 1):
        a = sum(np.roll(a, s, axis=ax) for s in range(-r, r + 1)) / k
    return a


def mail():
    # anelli 4-in-1: righe ogni 16 px sfalsate di mezzo passo, anelli inclinati a righe alterne
    h = np.zeros((N, N)); R, T = 11.0, 3.4
    for row in range(N // 16):
        cy = row * 16 + 8
        for col in range(N // 32):
            cx = col * 32 + 16 + (16 if row % 2 else 0)
            dx = (xx - cx + N / 2) % N - N / 2; dy = (yy - cy + N / 2) % N - N / 2
            d = np.hypot(dx, dy)
            t = np.clip(1 - ((d - R) / T) ** 2, 0, None) ** 0.5
            tilt = 0.55 + 0.45 * (dy / R) * (1 if row % 2 else -1)
            h = np.maximum(h, t * np.clip(tilt, 0.15, 1))
    col = 0.18 + 0.82 * h ** 0.8          # fessure scure, cime chiare
    return h * 1.0, col, 3.0


def plate():
    h = blur(rng.random((N, N)), 6) * 0.6 + blur(rng.random((N, N)), 2) * 0.15
    s = np.zeros((N, N))
    for _ in range(70):                   # graffi sottili
        x0, y0 = rng.random(2) * N; a = rng.random() * np.pi; ln = rng.uniform(8, 60)
        for t in np.linspace(0, ln, int(ln * 2)):
            x = int(x0 + np.cos(a) * t) % N; y = int(y0 + np.sin(a) * t) % N
            s[y, x] = max(s[y, x], rng.uniform(0.4, 1))
    s = np.maximum(s, blur(s, 1) * 0.6)
    h = h - s * 0.5
    col = 0.5 + (h - h.mean()) * 0.6 + s * 0.35
    return h, col, 1.2


def leather():
    h = blur(rng.random((N, N)), 3) * 0.7 + blur(rng.random((N, N)), 1) * 0.3
    h = h ** 1.5
    col = 0.5 + (h - h.mean()) * 1.2
    return h, col, 1.6


def flat():
    return np.zeros((N, N)), np.full((N, N), 0.5), 1.0


def normal(h, k):
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 0.5 * k
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 0.5 * k
    n = np.stack([-dx, dy, np.ones_like(h)], -1)   # verde in alto (OpenGL, come Godot)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    return n * 0.5 + 0.5


cols, nors = [], []
for f in (mail, plate, leather, flat):
    h, c, k = f()
    c = np.clip(c - c.mean() + 0.5, 0, 1)
    cols.append(np.stack([c] * 3, -1)); nors.append(normal(h, k))
out = sys.argv[1]
Image.fromarray((np.concatenate(cols, 1) * 255).astype(np.uint8)).save(out + "/wear_detail_albedo.png")
Image.fromarray((np.concatenate(nors, 1) * 255).astype(np.uint8)).save(out + "/wear_detail_normal.png")
print("TILES", out)
