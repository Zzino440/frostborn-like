"""Fumo visto dall'alto per il banco di nebbia ai bordi (game/world/map_edge/fog_bank.gdshaderinc), ripetibile sui bordi.
R = spessore, G = luce (chiaro il fianco verso il sole, scure le pieghe). Banchi grandi e sbuffi, trascinati da un vento a
vortici che li tira in filamenti. Senza generatori di immagini: lo stesso seme dà lo stesso file.
Uso: python tools/fog_tex.py assets/environment/air/air_fog_bank_v01.png [seme]"""
import sys

import numpy as np
from PIL import Image

N = 512
SWIRL = 0.0042      # quanto il vento trascina: di più = filamenti più lunghi
STEPS = 14

out = sys.argv[1]
rng = np.random.default_rng(int(sys.argv[2]) if len(sys.argv) > 2 else 11)
y, x = np.mgrid[0:N, 0:N] / N


def perlin(cells):
    a = rng.random((cells, cells)) * 2 * np.pi
    gx, gy = np.cos(a), np.sin(a)
    px, py = x * cells, y * cells
    i, j = px.astype(int), py.astype(int)
    fx, fy = px - i, py - j

    def dot(di, dj):
        ii, jj = (i + di) % cells, (j + dj) % cells
        return gx[jj, ii] * (fx - di) + gy[jj, ii] * (fy - dj)

    u, v = (f * f * f * (f * (f * 6 - 15) + 10) for f in (fx, fy))
    return (dot(0, 0) * (1 - u) + dot(1, 0) * u) * (1 - v) + (dot(0, 1) * (1 - u) + dot(1, 1) * u) * v


def blur(a, sigma):
    f = np.fft.fftfreq(N)
    k = np.exp(-2 * (np.pi * sigma) ** 2 * (f[:, None] ** 2 + f[None, :] ** 2))
    return np.real(np.fft.ifft2(np.fft.fft2(a) * k))


def norm(a, low=0.5, high=99.5):
    p, q = np.percentile(a, [low, high])
    return np.clip((a - p) / (q - p), 0, 1)


def slope(a):
    return (np.roll(a, -1, 1) - np.roll(a, 1, 1)) / 2 * N, (np.roll(a, -1, 0) - np.roll(a, 1, 0)) / 2 * N


def sample(a, u, v):
    u, v = (u % 1) * N, (v % 1) * N
    i, j = np.floor(u).astype(int), np.floor(v).astype(int)
    fu, fv = u - i, v - j

    def at(di, dj):
        return a[(j + dj) % N, (i + di) % N]

    return (at(0, 0) * (1 - fu) + at(1, 0) * fu) * (1 - fv) + (at(0, 1) * (1 - fu) + at(1, 1) * fu) * fv


big = perlin(3) + 0.5 * perlin(6) + 0.2 * perlin(12)
puff = sum(blur(np.abs(perlin(c)), N / c * 0.07) * g for c, g in ((6, 1.0), (13, 0.5), (27, 0.18)))
thick = 0.62 * norm(big) + 0.5 * norm(puff)
stream = perlin(3) + 0.5 * perlin(6) + 0.2 * perlin(12)      # campo senza divergenza: gira e tira, non ammassa
vy, vx = slope(stream)
u, v = x.copy(), y.copy()
for _ in range(STEPS):
    du, dv = sample(vx, u, v), sample(vy, u, v)
    u -= du * SWIRL / STEPS
    v += dv * SWIRL / STEPS
thick = norm(blur(sample(thick, u, v), 2.2))
gx, gy = slope(blur(thick, 7.0))
side = np.tanh((gx * 0.6 + gy * 0.8) * 0.09)                 # luce da sinistra in alto, come il sole del gioco
light = norm(0.22 * side + 0.7 * (thick - blur(thick, 26)) + 0.45 * blur(thick, 6))
light = blur(light, 2.0)
rgb = np.stack([thick, light, np.zeros_like(thick)], -1)
Image.fromarray((rgb.clip(0, 1) * 255 + 0.5).astype(np.uint8)).save(out, optimize=True)
