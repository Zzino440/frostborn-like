"""Dipinge l'atlante del kit di legno dei predoni sulle mappe cotte da kit.py.
  python tools/props_3dbuilds/paint.py <cartella con maps.npz e kit_*.json> <uscita senza estensione>
Scrive <uscita>_albedo_v01.png e <uscita>_normal_v01.png (1024). Il legno viene dalle texture dei muri del gioco (stesso legno delle palizzate),
nodi, corteccia, spaccature, corda, vimini, pelli e osso si dipingono da qui, sulle posizioni della scultura.
"""
import glob, json, os, sys
import numpy as np
from PIL import Image

WORK, OUT = sys.argv[1], sys.argv[2]
WALL = "assets/environment/buildings/wall/"
N, K = 2048, 2
CELL = {"trunk": (0, 0, 128, 512), "pole": (128, 0, 64, 512), "plank_a": (192, 0, 72, 512), "plank_b": (264, 0, 72, 512), "plank_c": (336, 0, 72, 512),
    "hide": (408, 0, 312, 384), "rung": (408, 384, 40, 128), "end": (448, 384, 64, 64), "hurdle": (720, 0, 304, 200), "wrap": (720, 200, 304, 72), "skull": (720, 272, 240, 240),
    "cover": (0, 512, 384, 400), "furs": (384, 512, 320, 160), "stone_a": (704, 512, 160, 160), "stone_b": (864, 512, 160, 160), "basket": (384, 672, 320, 104), "basket_top": (704, 672, 104, 104)}
marks = {}
for f in glob.glob(os.path.join(WORK, "kit_*.json")): marks.update(json.load(open(f))["marks"])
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


# ---------------------------------------------------------------- legno: le foto dei muri, con la vena in verticale
LOG = photo("build_wall_wood_log_albedo_v01.png").transpose(1, 0, 2); PLANK = photo("build_wall_wood_plank_albedo_v01.png")
def grain(h, w, turns, along, shift, seed):
    """Il legno dei muri attorno a un palo: `turns` del disegno in giro, ripetuto `along` volte per il lungo, senza il verde del muschio."""
    t = fit(LOG[:, :int(512 * turns)] if turns <= 1 else LOG, int(h / along), w); t = np.concatenate([t if i % 2 == 0 else t[::-1] for i in range(int(along) + 1)])[:h]; t = np.roll(t, shift, 1); g = t.mean(2, keepdims=True)
    green = np.clip((t[..., 1:2] - np.maximum(t[..., :1], t[..., 2:])) * 14, 0, 1); return t * (1 - green * .8) + g * np.array([1.04, .99, .9]) * green * .8


def fuss(name, c, lum, knots, dark="33261c", edge=.16, crack=.85):
    """Quello che la scultura dice a un legno: spaccature scure, spigoli chiari e consumati, nodi, ombra di contatto."""
    s = box(name); v = cavity(name); a = np.where(baked[s], ao[s], 1); c = mix(c, rgb(dark), np.clip(-v * 1.3, 0, 1) * crack); c = c * (1 + edge * np.clip(v, 0, 1))[..., None]; c = c * (.45 + .55 * a)[..., None]
    if knots:
        d = near(pos[s], [k[:3] for k in knots], [k[3] * 2.6 for k in knots]); c = mix(c, rgb("2f2119"), smooth(.45, .75, d) * .8); c = mix(c, rgb("8a6f4e"), np.exp(-((d - .33) / .10) ** 2) * .45)
    return c


for name, turns, tint, seed in (("trunk", 1, (1.12, .98, .82), 4), ("pole", .6, (1.42, 1.22, .97), 9), ("rung", .4, (1.55, 1.34, 1.05), 14)):
    s = box(name); h, w = col[s].shape[:2]; c = grain(h, w, turns, {"trunk": 2, "pole": 3, "rung": 1}[name], 31, seed) * np.array(tint); m = marks[name]
    c = c * (1 + .13 * rough(h, w, 120, 26, seed))[..., None]; lum = c.mean(2)
    if m.get("bark"):                               # corteccia rimasta: scura, a placche
        p = pos[s]; d = np.zeros((h, w))
        for q in m["bark"]: q = np.array(q) / 1000; d = np.maximum(d, 1 - np.linalg.norm((p - q[:3]) / (q[3:] * 1.12), axis=2))
        d = smooth(.02, .16, d + .10 * rough(h, w, 26, 14, seed + 3)); flake = rough(h, w, 22, 9, seed + 5); b = mix(np.broadcast_to(rgb("3d2e24"), (h, w, 3)), rgb("6a5442"), .45 + .4 * flake); b = mix(b, rgb("1f1712"), smooth(.7, 1.5, -flake)); c = mix(c, b, d * .92); lum = lum * (1 - d) + d * (.35 + .10 * flake)
    c = fuss(name, c, lum, m["knots"])
    if name == "rung": c = c * (.86 + .30 * np.exp(-(((np.arange(h) / h - .5) / .24) ** 2)))[:, None, None]        # in mezzo ci si mette il piede
    put(name, c, blur(lum, .8), 5)

for name, a, b, tint, seed in (("plank_a", 370, 454, (1.36, 1.22, 1.02), 21), ("plank_b", 69, 138, (1.22, 1.10, .94), 24), ("plank_c", 460, 511, (1.44, 1.26, 1.03), 27)):
    s = box(name); h, w = col[s].shape[:2]; c = fit(PLANK[a:b].transpose(1, 0, 2), h, w) * np.array(tint); c = c * (1 + .10 * rough(h, w, 160, 20, seed) + .06 * noise(h, w, 60, 3, seed + 4))[..., None]; lum = c.mean(2)
    c = fuss(name, c, lum, None, edge=.30); x = np.abs(np.arange(w) / w - .5) * 2; c = c * (1 + .10 * smooth(.62, .86, x) - .30 * smooth(.90, 1.0, x))[None, :, None]
    d = near(pos[s], marks[name]["pegs"], [21] * len(marks[name]["pegs"])); c = mix(c, rgb("2b2018"), smooth(.05, .3, d) * .75); c = mix(c, rgb("9b8461"), smooth(.4, .6, d) * .8)
    t = np.arange(h) / h; c = c * (1 - .22 * smooth(.93, 1, np.maximum(t, 1 - t)))[:, None, None]; put(name, c, blur(lum, .8), 5)

s = box("end"); h, w = col[s].shape[:2]; e = photo("build_wall_wood_log_end_albedo_v01.png")[27:229, 29:231]; c = fit(e, h, w) * np.array([1.62, 1.40, 1.08]); yy, xx = np.mgrid[0:h, 0:w]; r = np.hypot(xx - w / 2, yy - h / 2) / (w / 2)
c = c * (1 + .10 * rough(h, w, 14, 14, 33))[..., None]; put("end", mix(c, rgb("3a2c20"), smooth(.84, .97, r)))

# ---------------------------------------------------------------- vimini e corda
def withe(name, rows, seed, tone=("4f3f2f", "9a8461")):
    s = box(name); h, w = col[s].shape[:2]; p = pos[s]; v = cavity(name); a = np.where(baked[s], ao[s], .15); k = np.round(rows(p)).astype(int); pick = np.random.default_rng(seed).uniform(0, 1, 400)[np.clip(k, 0, 399)]
    c = mix(np.broadcast_to(rgb(tone[0]), (h, w, 3)), rgb(tone[1]), .30 + .55 * pick + .16 * rough(h, w, 5, 60, seed)); c = c * (1 + .20 * np.clip(v, 0, 1) - .25 * np.clip(-v, 0, 1))[..., None]; return s, h, w, p, c * (.16 + .92 * a ** 1.3)[..., None]


s, h, w, p, c = withe("hurdle", lambda p: (p[..., 2] - .04) / (.69 / 8) + 20 * (p[..., 0] > 0), 41)
st = np.min(np.abs(p[..., 0:1] - np.array(marks["hurdle"]["stakes"]) / 1000), axis=2); on = (st < .026) & ((p[..., 1] < -.012) | (p[..., 2] > .78) | (p[..., 2] < .02)) & baked[s] & (np.abs(p[..., 1]) < .030)
c = mix(c, rgb("5d4a38") * (.75 + .35 * ao[s][..., None]) * (1 + .15 * rough(h, w, 30, 5, 44))[..., None], on * .8); c = np.where(baked[s][..., None], c, rgb("17120d")); put("hurdle", c)
s, h, w, p, c = withe("basket", lambda p: p[..., 2] / (.260 / 8), 47, ("5a4732", "ab9168")); c = np.where(baked[s][..., None], c, rgb("2a2017")); put("basket", c)
s = box("basket_top"); h, w = col[s].shape[:2]; f = rough(h, w, 40, 40, 51); c = mix(np.broadcast_to(rgb("6e6552"), (h, w, 3)), rgb("a39a80"), .5 + .3 * f) * (.35 + .65 * np.where(baked[s], ao[s], .4))[..., None]; put("basket_top", c, blur(f, 3), 3)

s = box("wrap"); h, w = col[s].shape[:2]; p = pos[s]; an = np.arctan2(p[..., 1], p[..., 0]) * .125; twist = np.sin(2 * np.pi * (an / .019 + p[..., 2] / .034)); v = cavity("wrap"); a = np.where(baked[s], ao[s], .3)
c = mix(np.broadcast_to(rgb("7d6440"), (h, w, 3)), rgb("c4a974"), .52 + .30 * twist + .20 * rough(h, w, 18, 40, 55)); c = c * ((.24 + .80 * a ** 1.2) * (1 + .15 * np.clip(v, 0, 1)))[..., None]; put("wrap", c, twist * .5, .5)


# ---------------------------------------------------------------- pelli cucite
def hides(name, seeds, seed, px_m, stripes=None):
    """Pelli di bestie diverse cucite a punti grossi: ognuna col suo colore, il pelo o il cuoio nudo, macchie, orlo consumato."""
    s = box(name); h, w = col[s].shape[:2]; r = np.random.default_rng(seed); yy, xx = np.mgrid[0:h, 0:w].astype(float); ny, nx = seeds
    wx, wy = xx + 20 * noise(h, w, 100, 100, seed) + 4 * noise(h, w, 34, 34, seed + 1), yy + 20 * noise(h, w, 100, 100, seed + 2) + 4 * noise(h, w, 34, 34, seed + 3)
    q = np.array([((i + .5 + r.uniform(-.24, .24) + (.25 if j % 2 else -.25)) * w / nx, (j + .5 + r.uniform(-.2, .2)) * h / ny) for j in range(ny) for i in range(nx)]); d = np.sqrt((wx[..., None] - q[:, 0]) ** 2 + (wy[..., None] - q[:, 1]) ** 2)
    o = np.argsort(d, axis=2)[..., :2]; f1, f2 = np.take_along_axis(d, o[..., :1], 2)[..., 0], np.take_along_axis(d, o[..., 1:], 2)[..., 0]; gap = np.linalg.norm(q[o[..., 0]] - q[o[..., 1]], axis=2); seam = (f2 ** 2 - f1 ** 2) / (2 * gap); me, other = o[..., 0], o[..., 1]
    tones = [("6b523c", "927654"), ("54443a", "7a6656"), ("7d6446", "a88c63"), ("433830", "685749"), ("8a765a", "b3a07e"), ("5f4631", "86684a")]; pick = r.permutation(len(q)) % len(tones); furry = r.random(len(q)) < .45; lean = r.uniform(-.5, .5, len(q))
    c = np.zeros((h, w, 3)); hgt = np.zeros((h, w)); big = rough(h, w, 70, 70, seed + 8)
    for i in range(len(q)):
        m = me == i; lo, hi = (rgb(t) for t in tones[pick[i]]); st = xx + yy * lean[i]; hair = np.sin(st / 2.1 + 2.2 * noise(h, w, 30, 9, seed + 20 + i)) * .5 + noise(h, w, 15, 2.4, seed + 50 + i) * .5
        t = .48 + .20 * big + (.26 * hair if furry[i] else .10 * noise(h, w, 7, 7, seed + 80 + i)); back = np.exp(-((wx - q[i, 0]) / (w / nx * .16)) ** 2); k = mix(np.broadcast_to(lo, (h, w, 3)), hi, t - (.32 * back if furry[i] else 0)); c[m] = k[m]; hgt[m] = (hair * .9 if furry[i] else noise(h, w, 9, 9, seed + 81 + i) * .35)[m]      # la riga scura della schiena
    c = c * (1 - .34 * np.exp(-(seam / 13) ** 2))[..., None]; c = mix(c, rgb("1d1510"), np.exp(-(seam / 2.4) ** 2) * .9)                   # la cucitura
    along = q[me] - q[other]; along = np.stack([-along[..., 1], along[..., 0]], 2) / gap[..., None]; run = (wx * along[..., 0] + wy * along[..., 1]) * np.where(me < other, 1, -1); stitch = (np.abs((run / 17) % 1 - .5) < .13) & (seam < 9.5); c = mix(c, rgb("c9b48a"), blur(stitch.astype(float), .7) * .9)
    b = np.minimum(np.minimum(xx, w - 1 - xx), np.minimum(yy, h - 1 - yy)) + 5 * noise(h, w, 20, 20, seed + 5); c = mix(c, rgb("a8946e"), np.exp(-((b - 9) / 5) ** 2) * .40); c = c * (.55 + .45 * smooth(-2, 9, b))[..., None]     # l'orlo: cuoio chiaro, poi sporco
    hole = np.minimum(np.abs(b - 17), 9); c = mix(c, rgb("221912"), ((hole < 2.6) & (np.abs(((xx + yy) / 46) % 1 - .5) < .06)) * .8)
    stain = smooth(.9, 2.0, rough(h, w, 60, 60, seed + 11)); c = c * (1 - .30 * stain)[..., None]
    hgt = hgt * .8 + 3.2 * smooth(0, 16, seam) + 1.2 * stitch + 3.0 * big
    if stripes is not None: c = c * (1 - .10 * np.clip(-stripes(xx / w), 0, 1) + .10 * np.clip(stripes(xx / w), 0, 1))[..., None]      # dove le pelli poggiano sui pali sono lise e più chiare
    put(name, c, blur(hgt, .7), .55)


hides("hide", (3, 3), 63, 284)
ribs = np.array([-1080, -530, 20, 550, 1090]) / 2980 + .5
hides("cover", (3, 4), 71, 256, lambda u: 2.2 * np.exp(-(np.min(np.abs(u[..., None] - ribs), axis=2) / .012) ** 2) - .35)

# ---------------------------------------------------------------- giaciglio, sassi, teschio
s = box("furs"); h, w = col[s].shape[:2]; p = pos[s]; a = np.where(baked[s], ao[s], .4); hair = noise(h, w, 2.4, 13, 81) * .6 + noise(h, w, 4, 26, 82) * .5; big = rough(h, w, 46, 46, 83)
c = mix(np.broadcast_to(rgb("4a3b30"), (h, w, 3)), rgb("8c7459"), .42 + .22 * hair + .16 * big); over = p[..., 0] < .17; c = np.where((over & (p[..., 2] > .10))[..., None], mix(np.broadcast_to(rgb("6f6a63"), (h, w, 3)), rgb("b4ab9b"), .42 + .24 * hair + .18 * big), c)
roll = p[..., 0] < -.685; c = np.where(roll[..., None], mix(np.broadcast_to(rgb("54412f"), (h, w, 3)), rgb("a18560"), .40 + .24 * noise(h, w, 13, 2.4, 85) + .16 * big), c); c = np.where((roll & ((np.abs(p[..., 1] + .17) < .013) | (np.abs(p[..., 1] - .18) < .013)))[..., None], rgb("c0a672"), c)
twig = noise(h, w, 3, 9, 88); c = np.where(((p[..., 2] < .062) & ~roll)[..., None], mix(np.broadcast_to(rgb("222c1f"), (h, w, 3)), rgb("4d5e3c"), .4 + .3 * twig), c); put("furs", c * (.30 + .74 * a)[..., None], blur(hair, .7), .9)

for name, seed, lo, hi in (("stone_a", 91, "4c5152", "8d9290"), ("stone_b", 95, "565552", "9a978e")):
    s = box(name); h, w = col[s].shape[:2]; v = cavity(name); f, g = rough(h, w, 60, 60, seed), rough(h, w, 14, 14, seed + 4); c = mix(np.broadcast_to(rgb(lo), (h, w, 3)), rgb(hi), .50 + .16 * f + .13 * g + .30 * v); lich = smooth(1.0, 1.7, rough(h, w, 26, 26, seed + 7)); c = mix(c, rgb("8f9a6c"), lich * .55)
    yy, xx = np.mgrid[0:h, 0:w]; r = np.hypot(xx - w / 2, yy - h / 2) / (w / 2); put(name, mix(c, rgb("3c332a"), smooth(.62, .95, r) * .7), blur(g, .8), 1.4)

s = box("skull"); h, w = col[s].shape[:2]; p = pos[s].copy(); p[..., 0] = np.abs(p[..., 0]); a = np.where(baked[s], ao[s], .6); v = cavity("skull"); H = np.array(marks["skull"]["horn"]) / 1000; line = np.concatenate([H[i] + (H[i + 1] - H[i]) * t for i in range(len(H) - 1) for t in np.linspace(0, 1, 6)[:-1, None, None]]).reshape(-1, 3)
d = np.linalg.norm(p[..., None, :] - line, axis=3); k = d.argmin(2) / len(line); horn = smooth(.052, .036, d.min(2) + .012 * k) * (k > .03); f = rough(h, w, 30, 30, 101)
c = mix(np.broadcast_to(rgb("b5a88a"), (h, w, 3)), rgb("ddd3b8"), .5 + .25 * f + .25 * v); c = mix(c, rgb("4a3826"), np.clip(1.25 - a * 1.25, 0, 1) + .5 * np.clip(-v, 0, 1)); ring = np.sin(k * 2 * np.pi * 15); hc = mix(np.broadcast_to(rgb("4a3b2d"), (h, w, 3)), rgb("7d6850"), .45 + .30 * ring + .15 * f - .5 * k); put("skull", mix(c, hc * (.55 + .45 * a)[..., None], horn))

# ---------------------------------------------------------------- fuori dalle isole: il colore vicino, così le mipmap non prendono il nero
empty = col.sum(2) == 0
for name in CELL:
    s = box(name)
    if name in ("skull", "stone_a", "stone_b", "furs"):
        c, ok = col[s], baked[s]; w1 = ok.astype(float); acc = c * w1[..., None]
        for q in (2, 5, 12): g = blur(w1, q); m = ~ok & (g > .02); fill = np.stack([blur(acc[..., i], q) for i in range(3)], 2) / g[..., None].clip(1e-4); c = np.where(m[..., None], fill, c); ok = ok | m; w1 = ok.astype(float); acc = c * w1[..., None]
        col[s] = c
col[empty] = rgb("6a5a48")
# sotto il cielo coperto la luce d'ambiente è azzurra: un legno grigio esce blu e uno bruno esce grigio, quindi le tinte partono più calde e scure
GRADE = {"hide": (.75, .67, .57), "cover": (.75, .67, .57), "stone_a": (.90, .87, .82), "stone_b": (.90, .87, .82), "skull": (.98, .92, .80), "furs": (.84, .76, .66)}
for name in CELL: col[box(name)] *= np.array(GRADE.get(name, (.88, .78, .64)))
half = lambda a: a.reshape(N // 2, 2, N // 2, 2, 3).mean((1, 3)); a = half(col); n = half(nor); n /= np.linalg.norm(n, axis=2, keepdims=True)
Image.fromarray((np.clip(a, 0, 1) * 255).round().astype(np.uint8)).save(OUT + "_albedo_v01.png"); Image.fromarray(((n * .5 + .5) * 255).round().astype(np.uint8)).save(OUT + "_normal_v01.png"); print("PAINT", OUT, a.reshape(-1, 3).mean(0).round(2))
