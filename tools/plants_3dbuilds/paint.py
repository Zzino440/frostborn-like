"""Dipinge la texture unica del cespuglio (foglie in sei tinte, bacca, corteccia, ombra) sul rilievo delle sculture.
  python tools/plants_3dbuilds/paint.py <mappe.npz di bake_leaf.py> <out.png> [lato finale, 512]
Celle nel quadrato 1024 (x, y dall'alto): foglie 256 x 512 a (0,0) (256,0) (512,0) (768,0) (0,512) (256,512); bacca 256 x 128 a (512,512)
e (768,512); corteccia 512 x 128 a (512,640); fogliame dell'interno 512 x 256 a (512,768). Le stesse di game_mesh.py.
"""
import sys, numpy as np
from PIL import Image
def blur(a, s):
    r = int(3 * s) + 1; k = np.exp(-(np.arange(-r, r + 1) / s) ** 2 / 2); k /= k.sum()
    for ax in (0, 1): a = np.apply_along_axis(lambda x: np.convolve(np.pad(x, r, "edge"), k, "valid"), ax, a)
    return a
m = np.load(sys.argv[1]); out = sys.argv[2]; side = int(sys.argv[3]) if len(sys.argv) > 3 else 512
rng = np.random.default_rng(3)
def noise(h, w, cells, seed):
    g = np.random.default_rng(seed).normal(size=(cells * h // 256 + 3, cells * w // 256 + 3)); z = np.array(Image.fromarray(g.astype(np.float32), "F").resize((w, h), Image.BICUBIC), float)
    return z / z.std()
mix = lambda a, b, t: a + (b - a) * np.clip(t, 0, 1)[..., None]
rgb = lambda s: np.array([int(s[i:i + 2], 16) for i in (0, 2, 4)], float) / 255
z = m["leaf"]; H, W = z.shape; ok = np.isfinite(z)
for r in range(H):                                              # fuori dal contorno: il colore del bordo, così l'orlo non ha fili chiari
    c = np.flatnonzero(ok[r]); z[r] = np.interp(np.arange(W), c, z[r, c]) if len(c) else np.nan
rows = np.flatnonzero(np.isfinite(z[:, 0])); z[:rows[0]] = z[rows[0]]; z[rows[-1]:] = z[rows[-1]]
relief = z - blur(z, 9); vein = np.clip(-relief / .45, 0, 1); puff = np.clip(relief / .3, -1, 1)
gy, gx = np.gradient(blur(z, 1)); light = np.clip((gx * -.5 + gy * .6) * 1.1 - blur((gx * -.5 + gy * .6) * 1.1, 14), -.5, .5)
v = (np.arange(H) + .5)[:, None] / H * np.ones((1, W)); u = np.abs((np.arange(W) + .5) / W * 2 - 1)[None] * np.ones((H, 1))
rim = np.clip((1 - blur(ok.astype(float), 6)) * 1.9, 0, 1)
def leaf(base, tip, rib, seed, spots=0.0, shade=1.0, rust=None):
    n1, n2 = noise(H, W, 5, seed), noise(H, W, 22, seed + 1)
    c = mix(np.broadcast_to(rgb(base), (H, W, 3)), rgb(tip), v * .75 + .16 * n1)
    if rust: c = mix(c, rgb(rust), np.clip((v - .52) * 2.2 + .35 * n1 + rim * .5, 0, .85))
    c = c * (1 + .10 * puff + .05 * n2 + .55 * light)[..., None]
    c = mix(c, rgb(rib), vein * .62)
    c = mix(c, rgb(rib) * .95, rim * .30)
    if spots: c = mix(c, rgb("4a3420"), np.clip((noise(H, W, 26, seed + 5) - 2.1) * 2, 0, 1) * spots)
    root = .52 + .48 * np.clip(v / .34, 0, 1) ** .8                # la base sta sotto le altre foglie della rosetta
    return np.clip(c * (root * shade)[..., None], 0, 1)[::-1]
A = np.zeros((1024, 1024, 3))
A[0:512, 0:256] = leaf("37582a", "5f8a40", "b4c877", 11)
A[0:512, 256:512] = leaf("406030", "6c9448", "bccb7c", 21, spots=.7)
A[0:512, 512:768] = leaf("5f8436", "9cbc54", "d6dd94", 31)         # foglie giovani in cima
A[0:512, 768:1024] = leaf("2c4a26", "477038", "86a160", 41)
A[512:1024, 0:256] = leaf("23351f", "2f472a", "42583a", 51, shade=.8)  # sotto
A[512:1024, 256:512] = leaf("4a5a30", "76783c", "a89a5c", 61, spots=.9, rust="7c4024")   # vecchia, verso la ruggine
q = m["berry"]; BH, BW = q.shape; p = (np.arange(BH) + .5)[:, None] / BH * np.ones((1, BW)); rel = q - blur(q, 6)
for x, a, b, s in ((512, "94100f", "dc2c22", 71), (768, "780c12", "b81c1c", 81)):
    n = noise(BH, BW, 8, s); c = mix(np.broadcast_to(rgb(a), (BH, BW, 3)), rgb(b), .75 - p * .75 + .12 * n)
    c = mix(c, rgb("e8806a"), np.exp(-((p - .33) / .07) ** 2) * .28)                       # riflesso della buccia, a fascia sotto il calice
    c = mix(c, rgb("2a1712"), np.clip((.135 - p) / .03, 0, 1) * np.clip(.55 + rel, .45, 1))   # corona secca
    A[512:640, x:x + 256] = np.clip(c, 0, 1)
g = noise(128, 512, 40, 91) * .5 + np.repeat(noise(128, 512, 60, 92)[:1], 128, 0) * .8
A[640:768, 512:1024] = np.clip(rgb("5a4636") * (1 + .22 * g)[..., None], 0, 1)
inner = Image.new("RGB", (512, 256), tuple(int(k * 255) for k in rgb("18220f"))); mask = Image.fromarray((ok[::-1] * 255).astype(np.uint8))     # interno: foglie scure sovrapposte, le ultime più chiare
for i in range(420):
    x = (0, 256, 0)[i % 3]; y = (512, 0, 0)[i % 3]; k = (.5, .34, .4)[i % 3] + .32 * i / 420; h = int(rng.uniform(58, 84)); turn = rng.uniform(0, 360)
    leafy = Image.fromarray((np.clip(A[y:y + 512, x:x + 256] * k, 0, 1) * 255).astype(np.uint8)).resize((int(h * .6), h), Image.LANCZOS).rotate(turn, expand=True, resample=Image.BICUBIC)
    m2 = mask.resize((int(h * .6), h), Image.LANCZOS).rotate(turn, expand=True, resample=Image.BICUBIC); inner.paste(leafy, (int(rng.uniform(-40, 500)), int(rng.uniform(-40, 245))), m2)
A[768:1024, 512:1024] = np.array(inner, float) / 255
g = A.mean(2, keepdims=True); green = (A[..., 1:2] > A[..., :1] * .96); A = np.where(green, g + (A - g) * .82, A)      # verdi spenti (art/style-guide.md), rossi pieni
Image.fromarray((A * 255).round().astype(np.uint8)).resize((side, side), Image.LANCZOS).save(out); print("PAINT", out, side)
