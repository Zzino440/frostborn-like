"""Mappe della neve e delle macchie larghe del terreno (terrain_light.gdshader).

Uso:
  python comfy/tools/snow_maps.py detail ALBEDO_TILEABILE.png OUT.png   # grana della neve, media lineare 0,5
  python comfy/tools/snow_maps.py drift OUT.png [--seed 4]              # dune: R altezza (distribuzione uniforme), G e B pendenza x e z

Tutto gira sui bordi (FFT circolare), quindi resta tileabile.
"""
import argparse

import numpy as np
from PIL import Image


def low(a, sigma):
    fy, fx = np.fft.fftfreq(a.shape[0])[:, None], np.fft.fftfreq(a.shape[1])[None, :]
    return np.real(np.fft.ifft2(np.fft.fft2(a) * np.exp(-2 * (np.pi * sigma) ** 2 * (fx ** 2 + fy ** 2))))


def detail(src, out):
    a = np.asarray(Image.open(src).convert("RGB").resize((512, 512), Image.LANCZOS)).astype(np.float64) / 255
    a = np.where(a <= 0.04045, a / 12.92, ((a + 0.055) / 1.055) ** 2.4)
    for c in range(3):
        a[..., c] /= low(a[..., c], 60)          # via le chiazze larghe: ripetute si vedrebbero
    a = np.clip(a * 0.5, 0, 1)
    a = np.where(a <= 0.0031308, a * 12.92, 1.055 * a ** (1 / 2.4) - 0.055)
    Image.fromarray((a * 255 + 0.5).astype(np.uint8)).save(out)


def drift(out, seed):
    n = 256
    rng = np.random.default_rng(seed)
    h = np.zeros((n, n))
    for sigma, k in ((22, 1.0), (10, 0.55), (4.5, 0.22)):
        o = low(rng.standard_normal((n, n)), sigma)
        h += k * o / o.std()
    dx = np.roll(h, -1, 1) - np.roll(h, 1, 1)
    dz = np.roll(h, -1, 0) - np.roll(h, 1, 0)
    s = np.percentile(np.abs(np.stack([dx, dz])), 99.5)
    rank = h.ravel().argsort().argsort().reshape(n, n) / (n * n - 1)
    rgb = np.dstack([rank, np.clip(dx / s, -1, 1) * 0.5 + 0.5, np.clip(dz / s, -1, 1) * 0.5 + 0.5])
    Image.fromarray((rgb * 255 + 0.5).astype(np.uint8)).save(out)


p = argparse.ArgumentParser()
p.add_argument("mode", choices=["detail", "drift"])
p.add_argument("files", nargs="+")
p.add_argument("--seed", type=int, default=4)
a = p.parse_args()
detail(*a.files) if a.mode == "detail" else drift(a.files[0], a.seed)
