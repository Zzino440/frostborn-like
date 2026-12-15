# Bozza a macchie di colore del plastico 80x64 m (16 px/m), con le 7 zone vere, per Klein Edit.
import sys, math, random
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

W, H, S = 1280, 1024, 16
out = sys.argv[1]   # uso: python tools/world_map_guide.py <out.png>; posizioni = Places di world_map.tscn
rng = np.random.default_rng(7)

def px(x, z): return (W / 2 + x * S, H / 2 + z * S)

# rumore morbido a più ottave
def noise(scale, seed):
    r = np.random.default_rng(seed)
    acc = np.zeros((H, W))
    for o, amp in ((scale, 1.0), (scale / 2, 0.5), (scale / 4, 0.25)):
        g = r.random((int(H / o) + 2, int(W / o) + 2))
        im = Image.fromarray((g * 255).astype(np.uint8)).resize((W + int(o) * 2, H + int(o) * 2), Image.BICUBIC)
        acc += np.asarray(im, float)[:H, :W] / 255 * amp
    return acc / 1.75

yy, xx = np.mgrid[0:H, 0:W]
mx, mz = (xx - W / 2) / S, (yy - H / 2) / S
ring = np.sqrt((mx / 40) ** 2 + (mz / 32) ** 2) / 0.85 + (noise(160, 1) - 0.5) * 0.35

def c(h): return np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)], float)
MEADOW, GRASS2, DRY, EARTH, STONE, DARKROCK, SNOW = map(c, ["#7fa04e", "#5f8a3c", "#b59a5a", "#8a6a45", "#8d8a80", "#4a4a4f", "#eef0f2"])

def lerp(a, b, t): return a + (b - a) * np.clip(t, 0, 1)[..., None]
img = lerp(MEADOW, GRASS2, noise(60, 2))
img = lerp(img, DRY, (ring - 0.35) / 0.2)
img = lerp(img, EARTH, (ring - 0.5) / 0.15 * noise(80, 3) * 1.6)
img = lerp(img, STONE, (ring - 0.7) / 0.15 * noise(70, 4) * 1.4)
img = lerp(img, SNOW, (ring - 0.82) / 0.15)
img = lerp(img, SNOW, (ring - 0.6) / 0.4 * (noise(30, 5) > 0.62))  # chiazze di neve

def blob(x, z, r, col, seed, alpha=1.0, mix=None):
    global img
    cx, cy = px(x, z)
    d = np.sqrt((xx - cx) ** 2 + (yy - cy) ** 2) / (r * S)
    d = d + (noise(40, seed) - 0.5) * 0.7
    m = np.clip((1 - d) * 3, 0, 1) * alpha
    colr = col if mix is None else lerp(col, mix, noise(25, seed + 50))
    img = lerp(img, colr if colr.ndim == 3 else np.broadcast_to(colr, img.shape), m)

FOREST, DARKWOOD, DEADWOOD, RUST = map(c, ["#2f5a2a", "#1f3a2a", "#6b5e52", "#8a4a32"])
blob(0, 0, 5.5, MEADOW, 10)                                   # base: prato
blob(12, -7, 5.5, FOREST, 11, mix=GRASS2)                       # bosco di pini (facile)
blob(-12, -6, 5.5, STONE, 12, mix=MEADOW)                       # pietraia (facile)
blob(20, 12, 6, DARKWOOD, 13, mix=FOREST)                       # bosco cupo (impegnativa)
blob(-19, 13, 6, DARKROCK, 14, mix=EARTH)                       # gola delle rocce (impegnativa)
blob(28, -17, 6, DEADWOOD, 15, mix=SNOW)                        # foresta morta (pericolosa)
blob(-28, -16, 6.5, DARKROCK, 16, mix=SNOW)                     # picchi di ferro (pericolosa)
blob(-26, -14, 2.0, RUST, 17, alpha=0.6)

im = Image.fromarray(np.clip(img, 0, 255).astype(np.uint8))
dr = ImageDraw.Draw(im)
PATH = (150, 120, 85)
for (x, z) in [(12, -7), (-12, -6), (20, 12), (-19, 13), (28, -17), (-28, -16)]:
    pts, (ax, az) = [], (0.0, 0.0)
    for i in range(21):
        t = i / 20
        k = math.sin(t * math.pi) * 2.5 * (1 if x > 0 else -1)
        pts.append(px(ax + (x - ax) * t - z / 30 * k, az + (z - az) * t + x / 30 * k))
    dr.line(pts, fill=PATH, width=7, joint="curve")
im = im.filter(ImageFilter.GaussianBlur(1.5))
# bordo che sfuma nella nebbia bianca
edge = np.clip((np.maximum(abs(mx) / 40, abs(mz) / 32) - 0.86) / 0.14, 0, 1) ** 1.5
a = np.asarray(im, float)
a = lerp(a, c("#f4f5f6"), edge)
Image.fromarray(a.astype(np.uint8)).save(out)
print(out)
