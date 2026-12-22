# Base pulita del plastico 80x64 m (16 px/m): campiture morbide, ruscelli e sentieri, niente oggetti né luce dipinta.
# Uso: python tools/world_map_ground.py <colore.png> <maschera.png>   (posizioni = Places di world_map.tscn)
# colore: RGB = colore del suolo, A = acqua. maschera: R terra/sentiero, G sottobosco, B roccia, A neve (resto = erba).
# La grana, la luce e le normal le aggiunge lo shader del plastico (diorama_terrain.gdshader).
import sys, math
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

W, H, S = 1280, 1024, 16
out_color, out_mask = sys.argv[1], sys.argv[2]
yy, xx = np.mgrid[0:H, 0:W]
mx, mz = (xx - W / 2) / S, (yy - H / 2) / S


def px(x, z): return (W / 2 + x * S, H / 2 + z * S)


def noise(scale, seed):
    r = np.random.default_rng(seed)
    acc = np.zeros((H, W))
    for o, amp in ((scale, 1.0), (scale / 2, 0.5), (scale / 4, 0.25)):
        g = r.random((int(H / o) + 2, int(W / o) + 2))
        im = Image.fromarray((g * 255).astype(np.uint8)).resize((W + int(o) * 2, H + int(o) * 2), Image.BICUBIC)
        acc += np.asarray(im, float)[:H, :W] / 255 * amp
    return acc / 1.75


def sstep(a, b, t): t = np.clip((t - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def c(h): return np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)], float)
def lerp(a, b, t): return a + (b - a) * np.clip(t, 0, 1)[..., None]


# anello: 0 al centro (base), ~1 sulle zone pericolose; bordo mosso dal rumore
ring = np.sqrt((mx / 40) ** 2 + (mz / 32) ** 2) / 0.85 + (noise(220, 1) - 0.5) * 0.3

MEADOW, MEADOW2, DRY, EARTH, GRAVEL, DARKROCK, FROST, SNOW, FOREST, DARKFOREST = map(c, [
    "#6a7355", "#58674c", "#7d7a64", "#716655", "#83888a", "#636b75", "#a9b6c1", "#ccd6df", "#46583c", "#35473a"])

# campiture grandi, poche, morbide
img = lerp(MEADOW, MEADOW2, sstep(0.35, 0.65, noise(260, 2)))
img = lerp(img, c("#77785a"), sstep(0.55, 0.75, noise(150, 6)) * 0.7)     # chiazze più chiare e calde
img = lerp(img, c("#546547"), sstep(0.58, 0.8, noise(120, 7)) * 0.6)      # chiazze più fresche
img = lerp(img, DRY, sstep(0.45, 0.7, ring) * 0.8 * sstep(0.3, 0.6, noise(200, 3)))
img = lerp(img, EARTH, sstep(0.62, 0.8, ring) * sstep(0.35, 0.6, noise(240, 4)) * 0.5)
img = lerp(img, FROST, sstep(0.82, 1.0, ring))
img = lerp(img, SNOW, sstep(0.98, 1.15, ring))
m_dirt = sstep(0.62, 0.8, ring) * sstep(0.35, 0.6, noise(240, 4)) * 0.7
m_forest = np.zeros((H, W)); m_rock = np.zeros((H, W)); m_snow = sstep(0.82, 1.1, ring)


def blob(x, z, r, col, seed, mask=None, amount=1.0, edge=0.5):
    """Macchia morbida e irregolare di raggio r metri attorno a (x, z)."""
    global img
    cx, cy = px(x, z)
    d = np.sqrt((xx - cx) ** 2 + (yy - cy) ** 2) / (r * S) + (noise(70, seed) - 0.5) * 0.9
    m = sstep(1.0, 1.0 - edge, d) * amount
    img = lerp(img, col, m)
    if mask is not None:
        mask += m - mask * m   # unione morbida
    return m


blob(0, 0, 7, MEADOW, 10)                                         # base: prato aperto
m_dirt += blob(0.6, 0.6, 3.6, c("#80684a"), 20, amount=0.8) * 0.8      # terra battuta attorno alla casa e al fuoco
blob(12, -7, 6.5, FOREST, 11, m_forest)                           # bosco di pini
blob(-12, -6, 6, GRAVEL, 12, m_rock, amount=0.8)                  # pietraia
blob(20, 12, 7, DARKFOREST, 13, m_forest)                         # bosco cupo
blob(-19, 13, 7, DARKROCK, 14, m_rock, amount=0.85)               # gola delle rocce
blob(28, -17, 7, FROST, 15, m_snow, amount=0.8)                   # foresta morta: brina
m_dirt += blob(28, -17, 5, EARTH, 18, amount=0.35) * 0.35          # terra che affiora tra i tronchi
blob(-28, -16, 7.5, DARKROCK, 16, m_rock)                         # picchi di ferro
blob(-28, -16, 6, SNOW, 17, m_snow, amount=0.55 * sstep(0.5, 0.7, noise(40, 19)), edge=0.3)   # neve a chiazze sulle cime

im = Image.fromarray(np.clip(img, 0, 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(3))
masks = [Image.fromarray((np.clip(m, 0, 1) * 255).astype(np.uint8)) for m in (m_dirt, m_forest, m_rock, m_snow)]


def curve(points, rng, wiggle, n=80):
    """Polilinea morbida che passa per i punti (metri), con un'ondulazione casuale."""
    out = []
    ph, ph2 = rng.random() * 6.28, rng.random() * 6.28
    for (ax, az), (bx, bz) in zip(points, points[1:]):
        L = math.hypot(bx - ax, bz - az)
        nx_, nz_ = -(bz - az) / L, (bx - ax) / L
        for i in range(n):
            t = i / n
            w = math.sin(t * math.pi) * (math.sin(t * 4.1 + ph) * 0.7 + math.sin(t * 9.3 + ph2) * 0.3) * wiggle
            out.append(px(ax + (bx - ax) * t + nx_ * w, az + (bz - az) * t + nz_ * w))
    out.append(px(*points[-1]))
    return out


rng = np.random.default_rng(21)
# sentieri: dalla base ai luoghi, fini, color terra battuta
paths = Image.new("L", (W, H), 0)
dp = ImageDraw.Draw(paths)
# Rete logica: dalla base alle zone vicine, dalle verdi alle rosse dietro di loro. Ogni tratto è una curva di Bézier
# morbida (piega leggera e sempre dallo stesso lato) che parte e arriva al bordo dello spiazzo dei luoghi.
PLACES = {"base": (0, 0), "pine": (12, -7), "stone": (-12, -6), "dark": (20, 12), "gorge": (-19, 13),
          "dead": (28, -17), "iron": (-28, -16)}
ROUTES = [("base", "pine", 0.12), ("base", "stone", -0.12), ("base", "dark", -0.1), ("base", "gorge", 0.1),
          ("pine", "dead", 0.1), ("stone", "iron", -0.1)]
SPOT = 3.6   # metri: il sentiero si ferma dove inizia lo spiazzo del luogo
for a_, b_, bend in ROUTES:
    (ax, az), (bx, bz) = PLACES[a_], PLACES[b_]
    L = math.hypot(bx - ax, bz - az)
    ux, uz = (bx - ax) / L, (bz - az) / L
    p0 = (ax + ux * SPOT, az + uz * SPOT)
    p2 = (bx - ux * SPOT, bz - uz * SPOT)
    p1 = ((ax + bx) / 2 - uz * L * bend, (az + bz) / 2 + ux * L * bend)
    # devia come un sentiero vero: poche pieghe larghe e irregolari (rumore liscio con 2–3 nodi a caso, non un'onda
    # regolare), nulle ai capi così parte e arriva sempre giusto; larghezza che cambia un po' lungo il tratto
    knots = max(2, round(L / 9))
    off = rng.normal(0, 1, knots + 2) * L * 0.035
    off[0] = off[-1] = 0
    wid = rng.uniform(0.75, 1.15, knots + 2)
    def smooth(arr, t):
        f = t * (len(arr) - 1)
        i = min(int(f), len(arr) - 2)
        u = f - i
        u = u * u * (3 - 2 * u)
        return arr[i] * (1 - u) + arr[i + 1] * u
    pts, ws = [], []
    for i in range(161):
        t = i / 160
        x = (1 - t) ** 2 * p0[0] + 2 * (1 - t) * t * p1[0] + t * t * p2[0]
        z = (1 - t) ** 2 * p0[1] + 2 * (1 - t) * t * p1[1] + t * t * p2[1]
        dx = 2 * (1 - t) * (p1[0] - p0[0]) + 2 * t * (p2[0] - p1[0])
        dz = 2 * (1 - t) * (p1[1] - p0[1]) + 2 * t * (p2[1] - p1[1])
        n = math.hypot(dx, dz)
        w = smooth(off, t) * math.sin(t * math.pi) ** 0.5
        pts.append(px(x - dz / n * w, z + dx / n * w))
        ws.append(7 * smooth(wid, t) * (0.6 + 0.4 * min(1, t * 8, (1 - t) * 8)))   # si stringe ai capi
    for q0, q1, wq in zip(pts, pts[1:], ws):
        r = wq / 2
        dp.ellipse([q0[0] - r, q0[1] - r, q0[0] + r, q0[1] + r], fill=255)
        dp.line([q0, q1], fill=255, width=max(1, int(wq)))
paths = paths.filter(ImageFilter.GaussianBlur(2.2))
# bordi rotti: dove il prato invade il sentiero si sfrangia, come terra battuta e non come una striscia dipinta
paths = Image.fromarray((sstep(0.2, 0.75, np.asarray(paths, float) / 255 * (0.55 + 0.9 * noise(10, 31))) * 255).astype(np.uint8))

# ruscelli: scendono dalle nevi verso il centro e finiscono in due laghetti. Spenti (2026-12-17, «sembrano robe
# strane»): si riprendono più avanti; con WATER = False la mappa non ha acqua.
WATER = False
water = Image.new("L", (W, H), 0)
dw = ImageDraw.Draw(water)
streams = [
    [(-9, -31), (-3, -22), (-8, -13), (-3, -5), (-4.5, 3.5)],     # dal nord tra pietraia e picchi al laghetto della base
    [(37, 9), (29, 2), (21, 3), (14, 1), (8.5, 5.5)],            # da est verso il prato
    [(-38, 1), (-29, 7), (-21, 3), (-13, 8)],                    # da ovest verso la gola
    [(9, 31), (4, 23), (8, 15), (2, 9)],                          # da sud
]
for s in streams if WATER else []:
    pts = curve(s, rng, 0.9, n=60)
    for i in range(len(pts) - 1):   # più largo a valle
        wdt = int(3 + 4 * i / len(pts))
        dw.line([pts[i], pts[i + 1]], fill=255, width=wdt)
for (x, z, r) in [(-4.5, 4.5, 1.6), (8.5, 5.5, 1.1)] if WATER else []:
    cx, cy = px(x, z)
    dw.ellipse([cx - r * S * 1.3, cy - r * S, cx + r * S * 1.3, cy + r * S], fill=255)
water = water.filter(ImageFilter.GaussianBlur(1.4))

a = np.asarray(im, float)
p = np.asarray(paths, float)[..., None] / 255
wa = np.asarray(water, float) / 255
a = a * (1 - p * 0.8) + c("#77664b") * p * 0.8   # terra chiara e poco satura, il resto lo dà la grana della terra
shore = np.asarray(water.filter(ImageFilter.GaussianBlur(5)), float)[..., None] / 255
a = a * (1 - shore * 0.25) + c("#6f6a4a") * shore * 0.25          # riva più scura e umida
a = lerp(a, c("#5f8fa0"), wa)
rgba = np.dstack([np.clip(a, 0, 255), wa * 255]).astype(np.uint8)
Image.fromarray(rgba, "RGBA").save(out_color)

md = np.maximum(np.asarray(masks[0], float), np.asarray(paths, float))
mask = np.dstack([md, np.asarray(masks[1], float), np.asarray(masks[2], float), np.asarray(masks[3], float)])
Image.fromarray(mask.astype(np.uint8), "RGBA").save(out_mask)
print(out_color, out_mask)
