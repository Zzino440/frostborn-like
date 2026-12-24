"""Trama del metallo fuso dei tumuli (game/world/barrow/barrow_melt.gdshader): 512 px che si ripetono, tre misure in un'immagine, ricavate
da una crosta generata con ComfyUI (prompt accanto all'immagine).
R = crosta, 0 nelle vene e 1 in mezzo alle zolle · G = nuvole larghe, dove è più caldo · B = rilievo delle scorie.
Uso: python -I tools/barrow_melt_tex.py <immagine> <uscita.png>
"""
import sys

import numpy as np
from PIL import Image

N = 512
LAP = 220                      # quanto si sovrappongono i due lati prima di tagliarli lungo la strada dove si somigliano di più


def seam(cost):
    """Taglio dall'alto in basso dove `cost` è più basso; parte e arriva alla stessa colonna, o ripetendo l'immagine si vedrebbe."""
    h, w = cost.shape
    best = None
    for start in range(4, w - 4, 8):
        total = np.full((h, w), 1e9)
        total[0, start] = cost[0, start]
        for y in range(1, h):
            up = total[y - 1]
            total[y] = cost[y] + np.minimum(up, np.minimum(np.roll(up, 1), np.roll(up, -1)))
            total[y, 0] = total[y, -1] = 1e9
        if best is None or total[-1, start] < best[0]:
            path = [start]
            for y in range(h - 1, 0, -1):
                x = path[-1]
                near = total[y - 1, x - 1:x + 2]
                path.append(x - 1 + int(near.argmin()))
            best = (total[-1, start], path[::-1])
    return np.array(best[1])


def wrap(image):
    """Rende periodica in orizzontale: il lato destro finisce sul sinistro, cucito lungo il taglio."""
    w = image.shape[1]
    left, right = image[:, :LAP], image[:, w - LAP:]
    cut = seam(((left - right) ** 2).sum(-1))
    x = np.arange(LAP)[None, :]
    side = np.clip((x - cut[:, None]) / 3.0 + 0.5, 0, 1)[..., None]       # tre pixel di sfumatura
    out = image[:, :w - LAP].copy()
    out[:, :LAP] = right * (1 - side) + left * side
    return out


def blur(a, size):
    f = np.fft.rfft2(a)
    y, x = np.fft.fftfreq(a.shape[0])[:, None], np.fft.rfftfreq(a.shape[1])[None, :]
    return np.fft.irfft2(f * np.exp(-2 * (np.pi * size) ** 2 * (x * x + y * y)), a.shape)


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def spread(a, low=2, high=98):
    lo, hi = np.percentile(a, low), np.percentile(a, high)
    return np.clip((a - lo) / (hi - lo), 0, 1)


def clouds():
    rng = np.random.default_rng(31)
    return spread(blur(rng.random((N, N)), 46) / blur(rng.random((N, N)), 46).std() + 0.5 * blur(rng.random((N, N)), 18) / blur(rng.random((N, N)), 18).std())


def channels(path):
    image = np.asarray(Image.open(path).convert("RGB"), np.float64) / 255.0
    image = wrap(wrap(image).swapaxes(0, 1)).swapaxes(0, 1)
    small = [np.asarray(Image.fromarray((image[..., i] * 255).astype(np.uint8)).resize((N, N), Image.LANCZOS), np.float64) / 255.0 for i in range(3)]
    red, green, blue = small
    glow = np.clip(red - blue, 0, 1)                         # quanto brucia: vene 1, letto fra le zolle poco, zolle niente
    cold = 1 - step(0.03, 0.34, glow)
    crust = 0.45 * spread(blur(cold, 9)) + 0.3 * spread(blur(cold, 3)) + 0.25 * cold
    crust *= 1 - 0.8 * step(0.35, 0.8, glow)
    crust = crust.ravel().argsort().argsort().reshape(N, N) / (N * N - 1.0)       # metà dei punti sotto 0,5: la soglia dello shader è la quota scoperta
    light = 0.3 * red + 0.59 * green + 0.11 * blue
    light = np.where(glow > 0.12, blur(light * (glow <= 0.12), 5) / np.maximum(blur((glow <= 0.12).astype(float), 5), 0.05), light)
    relief = spread(light - 0.7 * blur(light, 14))
    return np.stack([crust, clouds(), relief], -1)


if __name__ == "__main__":
    out = channels(sys.argv[1])
    Image.fromarray((out * 255).astype(np.uint8), "RGB").save(sys.argv[2])
    print("media", out.mean((0, 1)).round(3))
