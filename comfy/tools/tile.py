"""Rende tileabile una texture generata (albedo) e ne fa l'anteprima ripetuta.

Uso:
  python comfy/tools/tile.py make    IN.png OUT.png [--band 200]   # texture senza giunture
  python comfy/tools/tile.py preview IN.png OUT.png [--n 3]        # IN ripetuta n×n per controllare le giunture

Come funziona: l'immagine viene spostata di metà (np.roll), così i bordi vengono dall'interno dell'originale e
sono continui tra loro; la giuntura finisce a croce nel centro. Sulla croce si sfuma l'originale non spostato
(che lì non ha giunture). La fusione conserva la varianza (Heitz & Neyret 2018) per non lasciare bande
sbiadite dove le due immagini si mescolano. Adatto a texture uniformi (erba, terra, ghiaia): con elementi
grandi e riconoscibili la sfumatura può mostrare doppi contorni.
"""
import argparse

import numpy as np
from PIL import Image


def load(p):
    return np.asarray(Image.open(p).convert("RGB")).astype(np.float32)


def save(a, p):
    Image.fromarray(np.clip(a, 0, 255).astype(np.uint8)).save(p)


def cross_mask(h, w, band):
    # 1 sulla croce centrale, sfumato a 0 entro `band` pixel dal centro.
    def ramp(n):
        d = np.abs(np.arange(n) - (n - 1) / 2)
        return np.clip(1 - d / band, 0, 1)
    m = np.maximum(ramp(w)[None, :], ramp(h)[:, None])
    return (m * m * (3 - 2 * m))[..., None]  # smoothstep


def make(a, band):
    h, w = a.shape[:2]
    off = np.roll(a, (h // 2, w // 2), axis=(0, 1))
    m = cross_mask(h, w, band)
    mean = a.mean((0, 1))
    mix = (off - mean) * (1 - m) + (a - mean) * m
    return mix / np.sqrt((1 - m) ** 2 + m ** 2) + mean


def main():
    p = argparse.ArgumentParser()
    p.add_argument("mode", choices=["make", "preview"])
    p.add_argument("src")
    p.add_argument("dst")
    p.add_argument("--band", type=int, default=200)
    p.add_argument("--n", type=int, default=3)
    a = p.parse_args()
    im = load(a.src)
    save(make(im, a.band) if a.mode == "make" else np.tile(im, (a.n, a.n, 1)), a.dst)


if __name__ == "__main__":
    main()
