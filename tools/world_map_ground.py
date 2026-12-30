# Il plastico della mappa del mondo, tutto da script (docs/world.md → «Mappa del mondo» → *Plastico*): catene di monti sollevate e scavate
# dai fiumi, la gola, le terre, i sentieri, i posti di alberi e massi, e la luce: sole con le ombre, occlusione, colore, tutto in una
# texture sola, così in gioco il suolo si legge e basta. Lo lancia tools/world_map_bake.sh, che poi monta il risultato con
# tools/godot/bake_world_map.gd. Posizioni dei luoghi = Places di world_map.tscn. Bastano numpy e PIL.
#   python tools/world_map_ground.py land  <cartella di lavoro>             rilievo e terre            → land.npz, height.f32
#   python tools/world_map_ground.py paint <cartella di lavoro> <suolo.png> <grana.png>   alberi, luce, colore, mesh → *.f32, *.u32
#   python tools/world_map_ground.py trees <cartella di lavoro> <atlante.png>              celle riprese da Godot → atlante
import sys, os, math, time, json
import numpy as np
from PIL import Image, ImageDraw

WORK = sys.argv[2]
PAINTED = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../art/textures/world_map/ground_%s_painted_albedo_height_v01.png")
T0 = time.time()
def log(*a): print("%5.1f s " % (time.time() - T0), *a, flush=True)

CELL = 0.1875                                 # m fra due quote
X0, X1, Z0, Z1 = -96.0, 96.0, -72.0, 60.0     # la camera non vede oltre
NX, NZ = int(round((X1 - X0) / CELL)) + 1, int(round((Z1 - Z0) / CELL)) + 1
S = 1 / CELL
X, Z = np.meshgrid(np.linspace(X0, X1, NX, dtype=np.float32), np.linspace(Z0, Z1, NZ, dtype=np.float32))
PLACES = {  # x, z, raggio dello spiazzo piano, raggio senza alberi
    "base": (0, 0, 4.6, 5.0), "pine": (12, -7, 4.0, 3.0), "stone": (-12, -6, 4.2, 4.0), "dark": (20, 12, 4.0, 3.5), "gorge": (-19, 13, 3.6, 3.6),
    "dead": (28, -17, 4.2, 3.6), "iron": (-28, -16, 4.0, 3.8), "hunter": (0.5, -13, 3.2, 2.9), "smith": (1, 14.5, 3.2, 2.9),
    "frost": (14.5, -21, 3.2, 2.9), "nameless": (-13, -20.5, 3.2, 2.9)}
BARROWS = ("hunter", "smith", "frost", "nameless")
IDS = dict(base="place_base", pine="place_pine_forest", stone="place_stone_field", dark="place_dark_wood", gorge="place_rock_gorge", dead="place_dead_forest",
           iron="place_iron_peaks", **{k: "place_barrow_" + k for k in BARROWS})     # PlaceData.id
ROUTES = [  # sentieri: dalla base alle terre vicine, da quelle a quelle dietro, e ai tumuli (piega leggera, sempre dallo stesso lato)
    ("base", "pine", 0.12), ("base", "stone", -0.12), ("base", "dark", -0.1), ("base", "gorge", 0.1), ("pine", "dead", 0.1), ("stone", "iron", -0.1),
    ("base", "hunter", 0.08), ("base", "smith", -0.08), ("pine", "frost", -0.1), ("stone", "nameless", 0.1)]
RIDGES = [  # creste dei monti: (x, z, quota, mezza larghezza)
    [(-70, -36, 9, 17), (-56, -33, 9.5, 16), (-44, -30, 11.5, 15), (-35, -28, 10.5, 13), (-26, -33, 7.6, 12), (-17, -37, 6.4, 11), (-5, -39, 8.0, 12), (6, -38, 5.2, 11),
     (18, -40, 8.2, 13), (30, -36, 7.6, 13), (41, -30, 8.6, 13), (49, -19, 6.5, 12), (53, -5, 5.2, 11), (51, 9, 4, 11), (47, 22, 2.8, 11), (52, 34, 2, 11)],
    [(-37, -27, 10, 12), (-41, -17, 8.4, 11), (-42, -7, 6.2, 10), (-48, 3, 6.4, 12), (-51, 15, 4.6, 11), (-47, 27, 2.8, 11), (-52, 40, 2, 11)],
    [(-28, -32, 7, 8), (-21, -28.5, 3.2, 6)],
    [(40, -30, 7, 9), (36.5, -25, 3.4, 7)],
    [(-90, -10, 9, 17), (-84, -40, 11, 19), (-62, -58, 11, 18), (-36, -62, 9, 17), (-8, -60, 10, 18), (22, -62, 9, 17), (50, -56, 11, 19), (74, -40, 10, 18), (84, -12, 8, 17), (82, 16, 5, 15)]]
SUN = np.array([-0.66, 0.62, 0.42]); SUN /= np.linalg.norm(SUN)   # verso il sole, da sinistra e un po' davanti: come Sun di world_map.tscn
SCALE = 0.62                                  # la neve al sole passa 1: si salva più scura e la rialza lo shader (diorama_terrain.gdshader)


# ---------------------------------------------------------------- arnesi
def sstep(a, b, t):
    t = np.clip((t - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def perlin(x, y, seed):
    n = 256
    ang = np.random.default_rng(seed).random((n, n)) * 2 * np.pi
    gx, gy = np.cos(ang).astype(np.float32), np.sin(ang).astype(np.float32)
    xi, yi = np.floor(x).astype(np.int32), np.floor(y).astype(np.int32)
    fx, fy = x - xi, y - yi
    u, v = fx ** 3 * (fx * (fx * 6 - 15) + 10), fy ** 3 * (fy * (fy * 6 - 15) + 10)
    def g(ix, iy):
        a, b = (yi + iy) % n, (xi + ix) % n
        return gx[a, b] * (fx - ix) + gy[a, b] * (fy - iy)
    return ((g(0, 0) * (1 - u) + g(1, 0) * u) * (1 - v) + (g(0, 1) * (1 - u) + g(1, 1) * u) * v) * 1.41


def fbm(x, y, seed, octaves=4):
    out, amp, tot = 0.0, 1.0, 0.0
    for o in range(octaves):
        out = out + perlin(x, y, seed + o) * amp
        tot += amp
        amp *= 0.5
        x, y = (x * 0.8 - y * 0.6) * 2.03, (x * 0.6 + y * 0.8) * 2.03
    return out / tot


def ridged(x, y, seed, octaves=4):
    out, amp, w, tot = 0.0, 1.0, 1.0, 0.0
    for o in range(octaves):
        n = np.clip(1 - np.abs(perlin(x, y, seed + o)) * 1.6, 0, 1) ** 2 * w
        out = out + n * amp
        tot += amp
        w = np.clip(n * 1.8, 0, 1)
        amp *= 0.5
        x, y = (x * 0.8 - y * 0.6) * 2.07, (x * 0.6 + y * 0.8) * 2.07
    return out / tot


def around(x, z, rx, rz=None, warp=0.0, seed=0, scale=9.0):
    """Distanza da (x, z) in raggi, col bordo mosso dal rumore."""
    d = np.hypot((X - x) / rx, (Z - z) / (rz or rx))
    return d + warp * fbm(X / scale, Z / scale, 900 + seed, 3) if warp else d


def grid(cell):
    return np.meshgrid(np.linspace(X0, X1, int(round((X1 - X0) / cell)) + 1), np.linspace(Z0, Z1, int(round((Z1 - Z0) / cell)) + 1))


def resize(a, shape):
    return np.asarray(Image.fromarray(np.asarray(a, np.float32), "F").resize((shape[1], shape[0]), Image.BICUBIC))


def blur(a, r):
    """Sfocatura a campana, r = scarto in punti (tre medie mobili)."""
    n = max(1, int(round(r)))
    for _ in range(3):
        for ax in (0, 1):
            p = np.pad(a, [(n + 1, n) if i == ax else (0, 0) for i in (0, 1)], mode="edge")
            c = np.cumsum(p, axis=ax, dtype=np.float64)
            m = c.shape[ax]
            a = ((np.take(c, range(2 * n + 1, m), ax) - np.take(c, range(0, m - 2 * n - 1), ax)) / (2 * n + 1)).astype(np.float32)
    return a


def at(a, x, z):
    """Lettura bilineare in metri."""
    u, v = np.clip((x - X0) * S, 0, NX - 1.001), np.clip((z - Z0) * S, 0, NZ - 1.001)
    i, j = u.astype(int), v.astype(int)
    fx, fz = u - i, v - j
    return (a[j, i] * (1 - fx) + a[j, i + 1] * fx) * (1 - fz) + (a[j + 1, i] * (1 - fx) + a[j + 1, i + 1] * fx) * fz


def lin(c): return np.where(c <= 0.04045, c / 12.92, ((np.maximum(c, 0) + 0.055) / 1.055) ** 2.4)
def srgb(c): c = np.clip(c, 0, 1); return np.where(c <= 0.0031308, c * 12.92, 1.055 * c ** (1 / 2.4) - 0.055)
def hexc(t): return np.array([int(t[i:i + 2], 16) for i in (1, 3, 5)], np.float32) / 255


def fog_ring(x, z):
    """Il mare di nebbia attorno al mondo: (quota del suo pelo, quanto è pieno 0..1). Il plastico sotto dove è pieno non si fa."""
    ring = np.hypot(x / 40, (z + 1) / 32) / 0.85
    return -0.6 + 3.7 * sstep(0.98, 1.55, ring) + 0.9 * sstep(1.5, 2.2, ring), sstep(1.35, 1.8, ring)


# ---------------------------------------------------------------- terre
def rivers(up, cell, steps=90, k=0.55, m=0.45, diff=0.02, seed=9):
    """Solleva `up` e lascia che l'acqua scavi (stream power, Braun e Willett 2013): ogni punto scende in base a quanto terreno ci scola."""
    H, W = up.shape
    h = up * 0.15 + np.random.default_rng(seed).random((H, W)) * 0.05 * cell
    fixed = up <= 1e-4
    fixed[0], fixed[-1], fixed[:, 0], fixed[:, -1] = True, True, True, True
    index = np.arange(H * W).reshape(H, W)
    still = fixed.ravel().tolist()
    for s in range(steps):
        h = np.where(fixed, h, h + up / steps)
        best, rec, dist = np.zeros((H, W)), index.copy(), np.ones((H, W))
        pad = np.pad(h, 1, mode="constant", constant_values=1e9)
        for a, b in ((-1, -1), (-1, 0), (-1, 1), (0, -1), (0, 1), (1, -1), (1, 0), (1, 1)):
            d = math.hypot(a, b) * cell
            fall = (h - pad[1 + a:1 + a + H, 1 + b:1 + b + W]) / d
            w = fall > best
            best, rec, dist = np.where(w, fall, best), np.where(w, index + a * W + b, rec), np.where(w, d, dist)
        order, to = np.argsort(h, axis=None).tolist(), rec.ravel().tolist()
        area = [cell * cell] * (H * W)
        for i in reversed(order):
            if to[i] != i:
                area[to[i]] += area[i]
        f = (k * np.asarray(area) ** m / dist.ravel()).tolist()
        hl = h.ravel().tolist()
        for i in order:
            if to[i] != i and not still[i]:
                hl[i] = (hl[i] + f[i] * hl[to[i]]) / (1.0 + f[i])
        h = np.asarray(hl).reshape(H, W)
        p = np.pad(h, 1, mode="edge")
        h = np.where(fixed, h, h + diff * (p[:-2, 1:-1] + p[2:, 1:-1] + p[1:-1, :-2] + p[1:-1, 2:] - 4 * h))
    return h


def relief(ring):
    Xb, Zb = grid(0.5)
    wx, wz = fbm(Xb / 22, Zb / 22, 40, 4) * 8, fbm(Xb / 22, Zb / 22, 50, 4) * 8     # creste storte
    up = np.zeros_like(Xb)
    for line in RIDGES:
        for (x0, z0, a0, r0), (x1, z1, a1, r1) in zip(line, line[1:]):
            dx, dz = x1 - x0, z1 - z0
            t = np.clip(((Xb + wx - x0) * dx + (Zb + wz - z0) * dz) / (dx * dx + dz * dz), 0, 1)
            d = np.hypot(Xb + wx - x0 - dx * t, Zb + wz - z0 - dz * t) / (r0 + (r1 - r0) * t)
            up = np.maximum(up, (a0 + (a1 - a0) * t) * np.clip(1 - d, 0, 1) ** 1.35)
    up *= 0.8 + 0.5 * fbm(Xb / 12, Zb / 12, 30, 3)
    m = rivers(np.where(up < 0.25, 0, up), 0.5)
    m = np.maximum(resize(m * 11.5 / np.percentile(m, 99.9), X.shape), 0)
    log("fiumi")
    foot = sstep(0.5, 2.2, m)                                                       # ai piedi dei monti niente rughe: falde lisce
    m = blur(m, 1.3 * S) * (1 - foot) + m * foot
    gz, gx = np.gradient(m, CELL)
    steep = np.clip(np.hypot(gx, gz) - 0.3, 0, 1) * foot
    m = np.maximum(m + steep * (0.30 * (ridged(X / 2.6, Z / 2.6, 60, 4) - 0.4) + 0.10 * fbm(X / 0.9, Z / 0.9, 66, 2)), 0)
    _, sea = fog_ring(X, Z)
    hills = sstep(-0.05, 0.6, fbm(X / 11, Z / 11, 5, 2)) * (0.6 + 1.5 * sstep(0.3, 0.9, ring)) * (1 - 0.8 * sea)
    h = 0.35 + 0.35 * fbm(X / 16, Z / 16, 1, 3) + hills * (1 - sstep(0, 2, m)) + m
    # la Gola delle rocce: un altopiano spaccato da un crepaccio che sbocca nello spiazzo del luogo
    ax, az, bx, bz = -16.5, 14.5, -38.0, 6.0
    t = np.clip(((X - ax) * (bx - ax) + (Z - az) * (bz - az)) / ((bx - ax) ** 2 + (bz - az) ** 2), 0, 1)
    line = np.hypot(X - (ax + (bx - ax) * t) + fbm(X / 6, Z / 6, 80, 4) * 2.4, Z - (az + (bz - az) * t) + fbm(X / 6, Z / 6, 84, 4) * 2.4 + 1.7 * np.sin(t * 8))
    top = sstep(1.0, 0.87, around(-26.5, 13, 11.5, 9.5, 0.35, 1) + 0.05 * fbm(X / 1.6, Z / 1.6, 86, 2)) * sstep(0.8 + 1.4 * (1 - t), 1.35 + 1.5 * (1 - t), line)
    second = sstep(-0.12, -0.05, fbm(X / 8, Z / 8, 75, 4)) + 0.8 * sstep(0.12, 0.18, fbm(X / 6, Z / 6, 79, 4))
    crags = ridged((X * 0.8 + Z * 0.6) / 4.2, (Z * 0.8 - X * 0.6) / 2.6, 88, 4)
    h = h + top * (1.5 + 1.1 * second + 0.35 * fbm(X / 3, Z / 3, 77, 3) + 0.75 * (crags - 0.45))
    for x, z, r, _ in PLACES.values():
        d = np.hypot(X - x, Z - z)
        flat = float(np.percentile(h[(d > r * 0.6) & (d < r * 1.5)], 30))
        h = flat + (h - flat) * sstep(r * 0.7, r * 1.6, d)
    return np.minimum(h, 12.5).astype(np.float32), m, top


def trails():
    """I sentieri disegnati sul suolo; i tracciati vanno anche al gioco (trails.json): il segnalino ci cammina sopra."""
    n = 3
    ways = {}
    rng = np.random.default_rng(21)
    im = Image.new("L", (NX * n, NZ * n), 0)
    pen = ImageDraw.Draw(im)
    for a, b, bend in ROUTES:
        (ax, az, ra, _), (bx, bz, rb, _) = PLACES[a], PLACES[b]
        far = math.hypot(bx - ax, bz - az)
        ux, uz = (bx - ax) / far, (bz - az) / far
        p0, p2 = (ax + ux * ra * 0.62, az + uz * ra * 0.62), (bx - ux * rb * 0.55, bz - uz * rb * 0.55)
        p1 = ((ax + bx) / 2 - uz * far * bend, (az + bz) / 2 + ux * far * bend)
        knots = max(2, round(far / 7))        # poche pieghe larghe e irregolari, nulle ai capi; larghezza che cambia
        off, wide = rng.normal(0, 1, knots + 2) * far * 0.045, rng.uniform(0.7, 1.15, knots + 2)
        off[0] = off[-1] = 0
        def smooth(arr, t):
            f = t * (len(arr) - 1)
            i = min(int(f), len(arr) - 2)
            u = f - i
            u = u * u * (3 - 2 * u)
            return arr[i] * (1 - u) + arr[i + 1] * u
        way = ways.setdefault(IDS[b], {"from": IDS[a], "points": []})
        for i in range(400):
            t = i / 399
            x = (1 - t) ** 2 * p0[0] + 2 * (1 - t) * t * p1[0] + t * t * p2[0]
            z = (1 - t) ** 2 * p0[1] + 2 * (1 - t) * t * p1[1] + t * t * p2[1]
            dx, dz = 2 * (1 - t) * (p1[0] - p0[0]) + 2 * t * (p2[0] - p1[0]), 2 * (1 - t) * (p1[1] - p0[1]) + 2 * t * (p2[1] - p1[1])
            d, w = math.hypot(dx, dz), smooth(off, t) * math.sin(t * math.pi) ** 0.5
            cx, cz = x - dz / d * w, z + dx / d * w
            if i % 21 == 0:                   # 20 punti, i capi compresi
                way["points"] += [round(float(cx), 2), round(float(cz), 2)]
            cx, cz = (cx - X0) * S * n, (cz - Z0) * S * n
            r = 0.25 * smooth(wide, t) * (0.6 + 0.4 * min(1, t * 8, (1 - t) * 8)) * (0.62 if b in BARROWS else 1.0) * S * n
            pen.ellipse([cx - r, cz - r, cx + r, cz + r], fill=255)
    json.dump(ways, open(WORK + "/trails.json", "w"))
    path = np.asarray(im.resize((NX, NZ), Image.BOX), np.float32) / 255
    return np.clip(blur(path, 1), 0, 1), np.clip(blur(path, 0.55 * S) * 5, 0, 1)


def make_land():
    ring = np.hypot(X / 40, Z / 32) / 0.85    # 0 alla base, ~1 sulle terre rosse, oltre i monti
    h, mount, top = relief(ring)
    log("rilievo %.2f..%.2f m" % (h.min(), h.max()))
    path, near_path = trails()
    def slanted(size, turn, seed, octaves):   # girato: dritto, il reticolo del rumore si vedrebbe nei bordi delle macchie
        c, s = math.cos(turn), math.sin(turn)
        return fbm((X * c - Z * s) / size, (X * s + Z * c) / size, seed, octaves)
    n1, n2, n3 = slanted(13, 0.5, 100, 4), slanted(5, 1.1, 110, 5), slanted(1.7, 0.35, 120, 4)
    gz, gx = np.gradient(h, CELL)
    slope = np.hypot(gx, gz)
    soft = blur(slope, 2)                     # la pendenza del versante, non del singolo sasso
    land = {k: sstep(1.0, 1.0 - e, around(PLACES[k][0], PLACES[k][1], r, None, 0.55, 200 + i, 6.0))
            for i, (k, r, e) in enumerate([("pine", 9.5, 0.45), ("dark", 11.5, 0.4), ("dead", 10.5, 0.5), ("stone", 7.5, 0.5), ("gorge", 9.0, 0.5), ("iron", 10.0, 0.5),
                                            ("frost", 6.5, 0.6), ("smith", 5.0, 0.7), ("nameless", 6.5, 0.6)])}
    cold = sstep(0.90, 1.32, ring + n1 * 0.55 + n2 * 0.25)                          # verso i monti gela, a chiazze
    cold = cold * (1 - 0.75 * land["dark"]) * (1 - 0.8 * land["gorge"]) * (1 - 0.6 * land["dead"])   # la Foresta morta è grigia, non bianca
    cold = np.maximum(cold, np.maximum(land["iron"] * 0.9, land["frost"] * 0.95))
    steep = slope * 0.6 + soft * 0.4
    rock = np.clip(sstep(1.05, 1.7, steep + n3 * 0.35) + sstep(0.75, 1.2, soft + n3 * 0.2) * sstep(1.0, 0.2, mount) * 0.8, 0, 1)
    rock = np.maximum(rock, np.maximum(top * 0.82, land["stone"] * sstep(-0.25, 0.25, n2 + 0.12) * 0.85))
    rock = np.maximum(rock, np.maximum(land["gorge"] * sstep(-0.2, 0.3, n2 + 0.05) * 0.8, land["iron"] * sstep(-0.05, 0.35, n2) * 0.8))
    snow = sstep(1.2, 3.8, mount + n2 * 1.4 + cold * 0.6) * sstep(2.1, 1.25, steep + n3 * 0.4 - sstep(5, 9, mount) * 0.45)   # sui ripidi non si ferma
    snow = np.maximum(snow, cold * sstep(-0.3, 0.35, n2 + 0.25 * n3 + (cold - 0.7) * 0.9 + land["iron"] * 0.22) * sstep(1.25, 0.8, soft) * 0.92 * sstep(0.7, 1.25, ring + land["iron"] * 0.5 + land["frost"] * 0.6))
    snow = np.maximum(snow, top * sstep(0.1, 0.5, n2) * 0.25)
    wood = np.clip(np.maximum(land["pine"], land["dark"]) + sstep(-0.08, 0.16, n1 + 0.45 * n2) * sstep(0.14, 0.34, ring) * 0.9, 0, 1)
    wood *= (1 - 0.85 * land["stone"]) * (1 - 0.8 * land["gorge"]) * (1 - land["dead"]) * (1 - 0.7 * land["iron"]) * (1 - top) * (1 - 0.9 * land["nameless"]) * (1 - 0.7 * land["smith"])
    wood = np.maximum(wood, sstep(0.25, 1.0, mount) * sstep(-0.45, 0.05, n2) * 0.95 * (1 - land["iron"]) * (1 - land["dead"]))   # le falde dei monti
    wood *= sstep(4.4, 2.4, mount + n2) * sstep(1.75, 1.2, soft)
    clear = np.ones_like(h)
    for k, (x, z, _, r) in PLACES.items():
        clear = np.minimum(clear, sstep(r * 0.9, r * 1.25, around(x, z + {"base": 0.0, "dark": 1.2}.get(k, 0.7), 1.0, None, 0.6, 300, 2.5)))
    wood *= clear * (1 - near_path)
    dirt = np.clip(path + sstep(1.0, 0.45, around(0.5, 0.9, 3.4, 3.0, 0.5, 20, 2.2)) * 0.85, 0, 1)
    for k in BARROWS:
        dirt = np.maximum(dirt, sstep(1.0, 0.3, around(PLACES[k][0], PLACES[k][1] + 1.7, 1.7, 1.2, 0.5, 21, 1.5)) * 0.6)
    np.savez_compressed(WORK + "/land.npz", **{k: np.asarray(v, np.float32) for k, v in dict(h=h, mount=mount, top=top, wood=wood, rock=rock, snow=snow, dirt=dirt, cold=cold, ring=ring,
            clear=clear, path=near_path, slope=slope, soft=soft, n1=n1, n2=n2, n3=n3).items()}, **{"L_" + k: v.astype(np.float32) for k, v in land.items()})
    h.tofile(WORK + "/height.f32")
    open(WORK + "/height.txt", "w").write("%d %d %f %f %f" % (NX, NZ, X0, Z0, CELL))
    log("terre")


# ---------------------------------------------------------------- alberi e massi
def scatter(density, gap, tries, seed):
    """Punti sparsi dove la densità lo dice, mai più vicini di `gap`."""
    r = np.random.default_rng(seed)
    cell, taken, out = gap / math.sqrt(2), {}, []
    xs, zs = r.uniform(X0 + 4, X1 - 4, tries), r.uniform(Z0 + 4, Z1 - 4, tries)
    keep = at(density, xs, zs) > r.random(tries)
    for x, z in zip(xs[keep], zs[keep]):
        c = (int(x // cell), int(z // cell))
        if any((q := taken.get((i, j))) and (q[0] - x) ** 2 + (q[1] - z) ** 2 < gap * gap for i in range(c[0] - 2, c[0] + 3) for j in range(c[1] - 2, c[1] + 3)):
            continue
        taken[c] = (x, z)
        out.append((x, z))
    return np.array(out).reshape(-1, 2)


def apart(a, b, d):
    """`a` senza quelli troppo vicini a un punto di `b`."""
    keep = np.ones(len(a), bool)
    for i in range(0, len(a), 400):
        keep[i:i + 400] = ((a[i:i + 400, None, :] - b[None]) ** 2).sum(2).min(1) > d * d
    return a[keep]


CELLS = dict(fir=(0, 5), scots=(5, 3), old=(8, 3), oak=(11, 1), birch=(12, 2), bent=(14, 2), char=(16, 6), crust=(22, 3), dead=(25, 1), rock=(26, 6))   # prima cella e quante: l'ordine di TREES in bake_world_map.gd


LIFT = dict(fir=1.7, old=1.9, scots=1.45, bent=1.45, oak=1.5, char=1.5, dead=1.3)   # quanto si schiarisce ognuno: da così lontano la chioma vera è troppo scura sul suolo chiaro


def species(D, out):
    """La cella di ognuno: ogni terra ha i suoi alberi, come nel gioco."""
    r = np.random.default_rng(6)
    kind, pick, luck = out[:, 0], r.random(len(out)), r.random(len(out))
    here = lambda *lands: np.max([at(D["L_" + k], out[:, 1], out[:, 3]) for k in lands], 0) > 0.3 + 0.25 * (r.random(len(out)) - 0.5)
    name = np.where(kind == 2, "rock", np.where(kind == 1, "dead", "fir")).astype(object)
    for lands, was, now in ((("pine",), 0, np.where(pick < 0.4, "scots", "fir")), (("dark",), 0, np.where(pick < 0.1, "oak", "old")), (("stone",), 0, "birch"), (("gorge",), 0, "bent"),
                            (("iron", "frost"), 0, "crust"), (("iron", "frost"), 1, "crust"), (("dead", "nameless"), 1, "char")):
        name = np.where((kind == was) & here(*lands), now, name)
    first, many = np.array([CELLS[k][0] for k in name]), np.array([CELLS[k][1] for k in name])
    return first + (luck * many).astype(int)


def plant(D):
    """[tipo (0 vivo, 1 secco, 2 masso), x, y, z, scala, caso, cella]"""
    level, core = fog_ring(X, Z)
    seen = np.where(D["h"] < level - 1.5, 0.0, 1.0) * (1 - core)                    # sotto la nebbia non servono
    calm = (1 - D["path"]) * seen
    green = scatter(D["wood"] * seen, 0.80, 260000, 31)
    dark = scatter(D["L_dark"] ** 0.7 * D["clear"] * calm, 0.72, 90000, 32)
    lone = scatter(0.012 * D["clear"] * calm * (1 - D["rock"]) * sstep(0.12, 0.3, D["ring"]) * (D["slope"] < 1.0), 1.6, 60000, 33)
    clumps = 0.06 + 0.94 * sstep(-0.05, 0.22, fbm(X / 4.1 + 7, Z / 4.1, 36, 2))         # a macchie, se no sembra un vivaio
    dead = scatter(((D["L_dead"] ** 0.8 * 0.95 + D["L_nameless"] * 0.6) * clumps * D["clear"] + 0.10 * D["cold"] * (1 - D["wood"]) * (D["mount"] < 1.5)) * calm * (D["slope"] < 1.2), 0.72, 80000, 34)
    rocks = scatter((D["L_stone"] * 0.42 + D["L_gorge"] * 0.30 * (1 - D["top"]) + D["L_iron"] * 0.34 + 0.006 + 0.12 * sstep(0.2, 0.9, D["mount"]) * sstep(3, 1.5, D["mount"]))
                    * D["clear"] * calm * (D["slope"] < 0.7) * (D["top"] < 0.1), 0.95, 60000, 35)
    green = apart(apart(green, dark, 0.7), dead, 0.7)
    lone = apart(apart(lone, green, 1.3), dark, 1.3)
    rocks = apart(apart(rocks, green, 0.6), dead, 0.6)
    out = []
    for kind, pts, lo, hi, seed in ((0, green, 0.22, 0.36, 1), (0, dark, 0.28, 0.44, 2), (0, lone, 0.22, 0.36, 3), (1, dead, 0.22, 0.38, 4), (2, rocks, 0.22, 0.7, 5)):
        r = np.random.default_rng(seed)
        size = lo + (hi - lo) * r.random(len(pts)) ** 1.3
        out.append(np.column_stack([np.full(len(pts), kind), pts[:, 0], at(D["h"], pts[:, 0], pts[:, 1]), pts[:, 1], size, r.random(len(pts))]))
    out = np.concatenate(out)
    out = np.column_stack([out, species(D, out)])
    for k in BARROWS:                         # i tumuli dei re: niente alberi addosso, né davanti a coprire la porta
        x, z = PLACES[k][:2]
        out = out[(np.hypot(out[:, 1] - x, out[:, 3] - z + 0.35) > 3.3) & ((abs(out[:, 1] - x) > 2.5) | (out[:, 3] < z) | (out[:, 3] > z + 4.4))]
    return out[np.argsort(out[:, 3])]         # da nord a sud: in gioco si disegnano in quest'ordine, da dietro in avanti


# ---------------------------------------------------------------- luce
def shift(a, dx, dz):
    """a letta in (x + dx, z + dz), in celle."""
    i, j = math.floor(dx), math.floor(dz)
    fx, fz = dx - i, dz - j
    H, W = a.shape
    def s(ii, jj):
        out = np.full_like(a, -1e3)
        x0, x1, y0, y1 = max(0, -ii), min(W, W - ii), max(0, -jj), min(H, H - jj)
        out[y0:y1, x0:x1] = a[y0 + jj:y1 + jj, x0 + ii:x1 + ii]
        return out
    return (s(i, j) * (1 - fx) + s(i + 1, j) * fx) * (1 - fz) + (s(i, j + 1) * (1 - fx) + s(i + 1, j + 1) * fx) * fz


def sunlight(ground, blocks, c, reach):
    """Quanta luce del sole arriva (0..1): si cammina verso il sole e si guarda se qualcosa sta sopra al raggio. Penombra che si allarga."""
    flat = math.hypot(SUN[0], SUN[2])
    rise, ux, uz = SUN[1] / flat, SUN[0] / flat, SUN[2] / flat
    sun = np.ones_like(ground)
    step, dist = c * 0.9, c * 1.2
    while dist * rise < reach:
        over = (ground + dist * rise - shift(blocks, ux * dist / c, uz * dist / c)) / (0.10 + dist * 0.05)
        sun = np.minimum(sun, np.clip(over + 0.5, 0, 1))
        step = min(step * 1.03, 0.30)
        dist += step
    return sun


def stamp(blocks, tris, c):
    """I modellini dei luoghi visti dall'alto (triangoli in metri, da bake_world_map.gd): fanno ombra anche loro."""
    for t in tris:
        a, b, y = (t[:, 0] - X0) / c, (t[:, 2] - Z0) / c, t[:, 1]
        i0, i1, j0, j1 = math.ceil(a.min()), int(a.max()) + 1, math.ceil(b.min()), int(b.max()) + 1
        det = (a[1] - a[0]) * (b[2] - b[0]) - (a[2] - a[0]) * (b[1] - b[0])
        if i0 >= i1 or j0 >= j1 or abs(det) < 1e-6:
            continue
        jj, ii = np.mgrid[j0:j1, i0:i1]
        p = ((ii - a[0]) * (b[2] - b[0]) - (a[2] - a[0]) * (jj - b[0])) / det
        q = ((a[1] - a[0]) * (jj - b[0]) - (ii - a[0]) * (b[1] - b[0])) / det
        box = blocks[j0:j1, i0:i1]
        box[:] = np.where((p >= 0) & (q >= 0) & (p + q <= 1), np.maximum(box, y[0] + p * (y[1] - y[0]) + q * (y[2] - y[0])), box)


def light_up(D, items):
    R = 2
    c = CELL / R
    H = resize(D["h"], ((NZ - 1) * R + 1, (NX - 1) * R + 1))
    gz, gx = np.gradient(H, c)
    ny = 1 / np.sqrt(gx * gx + gz * gz + 1)
    facing = np.clip((-gx * SUN[0] + SUN[1] - gz * SUN[2]) * ny, 0, 1)
    blocks = H.copy()
    stamp(blocks, np.fromfile(WORK + "/models.f32", np.float32).reshape(-1, 3, 3), c)
    yy, xx = np.mgrid[0:H.shape[0], 0:H.shape[1]]
    for kind, x, y, z, k, *_ in items:        # ogni albero è un cono, ogni masso una gobba: per l'ombra bastano
        tall, wide = ((8.0 * k, 1.75 * k), (6.2 * k, 0.5 * k), (0.95 * k, 0.8 * k))[int(kind)]
        r = int(wide / c) + 2
        cx, cz = (x - X0) / c, (z - Z0) / c
        i, j = slice(max(int(cx) - r, 0), int(cx) + r + 2), slice(max(int(cz) - r, 0), int(cz) + r + 2)
        d = np.hypot(xx[j, i] - cx, yy[j, i] - cz) * c / wide
        top = y + tall * (1 - d if kind < 2 else np.sqrt(np.clip(1 - d * d, 0, 1)))
        blocks[j, i] = np.where(d < 1, np.maximum(blocks[j, i], top), blocks[j, i])
    sun = sunlight(H, blocks, c, 11.0)
    log("ombre")
    ao = np.ones_like(H)
    for r, w in ((0.35, 0.55), (0.9, 0.5), (2.2, 0.4), (5.0, 0.3)):
        ao *= 1 - np.clip((blur(blocks, r / c) - H) / r, 0, 1) * w
    crown = sunlight(D["h"] + 1.4, D["h"], CELL, 11.0)                               # la luce sulle cime: solo i monti la tolgono
    log("occlusione")
    return H, ny, facing, sun, ao, crown


# ---------------------------------------------------------------- texture: più fitta dove stanno i luoghi (warp_x, warp_z = quelle dello shader)
TW, TH = 4096, 2048
def unwarp():
    u, v = (np.arange(TW) + 0.5) / TW, (np.arange(TH) + 0.5) / TH
    a = np.abs(u - 0.5)
    x = np.sign(u - 0.5) * np.where(a < 0.36, a / 0.36 * 46, 46 + (a - 0.36) / 0.14 * 50)
    z = np.where(v < 0.17, -72 + v / 0.17 * 36, np.where(v < 0.90, -36 + (v - 0.17) / 0.73 * 72, 36 + (v - 0.90) / 0.10 * 24))
    return x, z


def make_paint(ground_png, grain_png):
    D = dict(np.load(WORK + "/land.npz"))
    items = plant(D)
    log("alberi: vivi %d, secchi %d, massi %d" % tuple((items[:, 0] == k).sum() for k in range(3)))
    H, ny, facing, sun, ao, crown = light_up(D, items)
    small = lambda a: resize(a, D["h"].shape)
    level, _ = fog_ring(items[:, 1], items[:, 3])
    items = np.column_stack([items, at(crown, items[:, 1], items[:, 3]), at(small(ao), items[:, 1], items[:, 3]), at(D["snow"], items[:, 1], items[:, 3]), level])
    items.astype(np.float32).tofile(WORK + "/items.f32")

    x, z = unwarp()
    def warp(a):                              # dalla griglia alla texture, bilineare
        n, m = a.shape
        fu, fv = np.clip((x - X0) / (X1 - X0) * (m - 1), 0, m - 1.001), np.clip((z - Z0) / (Z1 - Z0) * (n - 1), 0, n - 1.001)
        i, j = fu.astype(int), fv.astype(int)
        fu, fv = (fu - i).astype(np.float32), (fv - j).astype(np.float32)[:, None]
        rows = a[j] * (1 - fv) + a[j + 1] * fv
        return (rows[:, i] * (1 - fu) + rows[:, i + 1] * fu).astype(np.float32)
    w = {k: warp(D[k]) for k in ("rock", "snow", "dirt", "wood", "cold", "ring", "n1", "n2", "n3", "mount", "top", "L_dark", "L_dead", "L_smith", "L_nameless", "L_gorge")}
    HH = warp(H)
    XX, ZZ = np.meshgrid(x.astype(np.float32), z.astype(np.float32))
    fine = fbm(XX / 0.42, ZZ / 0.42, 130, 3)
    def painted(name, metres, turn=0.0, seen=False):
        """Pennellate della texture dipinta attorno a 1. `seen`: proiettata come la vede la camera, così sui ripidi non si stira."""
        im = np.asarray(Image.open(PAINTED % name).convert("RGB"), np.float32) / 255
        im = lin(im)
        mip = max(1, int(im.shape[0] / metres / 30))
        n = im.shape[0] // mip
        im = im[:n * mip, :n * mip].reshape(n, mip, n, mip, 3).mean((1, 3))
        im = (im / im.mean((0, 1))).astype(np.float32)
        b = (ZZ * 0.788 - HH * 0.616) / 0.788 if seen else ZZ
        p, q = (XX * math.cos(turn) - b * math.sin(turn)) / metres, (XX * math.sin(turn) + b * math.cos(turn)) / metres
        return im[(q * n).astype(int) % n, (p * n).astype(int) % n]
    def mix(a, b, t): return a + (b - a) * np.clip(t, 0, 1)[..., None]
    def plain(t): return np.broadcast_to(hexc(t), HH.shape + (3,))
    g = mix(plain("#5f684c"), hexc("#4b5a41"), sstep(-0.2, 0.25, w["n1"]))
    g = mix(g, hexc("#70704f"), sstep(0.05, 0.4, w["n2"]) * 0.65)
    g = mix(g, hexc("#726e58"), sstep(0.45, 0.8, w["ring"]) * sstep(-0.1, 0.3, w["n1"]) * 0.7)
    g = mix(g, hexc("#414b35"), sstep(0.18, 0.34, fine + w["n3"] * 0.4) * 0.55)      # cespugli
    g = mix(g, hexc("#97a3ac"), w["cold"] * 0.7)
    g = mix(g, hexc("#33442f"), w["wood"] * 0.85)
    g = mix(g, hexc("#26352b"), w["L_dark"] * 0.6)
    g = mix(g, mix(plain("#76736a"), hexc("#615c52"), sstep(-0.1, 0.35, w["n2"])), w["L_dead"] * 0.92)       # cenere
    g = mix(g, hexc("#5d5e55"), w["L_nameless"] * 0.8)
    g = mix(g, hexc("#33302d"), w["L_smith"] * 0.75)                                 # terra bruciata
    g = lin(g) * (0.45 * painted("grass", 3.5) + 0.55 * painted("grass", 8.0, 0.64))
    d = lin(plain("#8a755a")) * (0.5 * painted("dirt", 3.5) + 0.5 * painted("dirt", 8.0, 0.64))
    r = mix(mix(plain("#666d74"), hexc("#7f8080"), sstep(-0.1, 0.35, w["n2"])), hexc("#59616a"), sstep(3.0, 3.5, w["mount"]) * 0.7)
    r = mix(r, mix(plain("#7f817f"), hexc("#99978f"), sstep(-0.1, 0.35, w["n2"])), np.maximum(w["top"], w["L_gorge"] * 0.7))    # la Gola è di pietra chiara
    bands = np.sin(HH * 9.0 + w["n2"] * 4) * 0.6 + w["n3"] * 0.8                      # strati della roccia tagliata
    r = r * (1 + 0.30 * np.maximum(w["top"], w["L_gorge"] * 0.5) * np.clip(bands, -1, 0.6))[..., None]
    strata = 0.80 + 0.36 * sstep(-0.3, 0.5, np.sin(HH * 5.2 + w["n2"] * 5 + w["n1"] * 3) * 0.6 + w["n3"]) - 0.22 * sstep(0.12, 0.3, fine) * w["top"]
    r = lin(r) * (0.4 * painted("rock", 4.0, 0.2, True) + 0.6 * painted("rock", 9.0, 0.9, True)) * strata[..., None]
    s = lin(mix(plain("#b4c0cb"), hexc("#9caabb"), sstep(-0.1, 0.4, w["n2"]) * 0.8)) * (0.5 * painted("snow", 4.0) + 0.5 * painted("snow", 9.0, 0.64))
    edge = lambda a, k: sstep(0.5 - k, 0.5 + k, a + w["n3"] * 0.22 + fine * 0.10)
    colour = mix(mix(mix(g, d, edge(w["dirt"], 0.35) * 0.9), r, edge(w["rock"], 0.25)), s, edge(w["snow"], 0.22))
    light = (warp(facing) * warp(sun))[..., None] * np.float32([1.42, 1.306, 1.136]) + ((0.5 + 0.5 * warp(ny)) * warp(ao))[..., None] * np.float32([0.40, 0.496, 0.656]) + np.float32([0.065, 0.072, 0.08])
    Image.fromarray((srgb(colour * light * SCALE) * 255 + np.random.default_rng(1).random(HH.shape)[..., None]).astype(np.uint8)).save(ground_png)
    log("suolo", TW, "x", TH)

    # la grana da vicino: chiaroscuro delle pennellate attorno a metà, R prato, G roccia, B neve
    def strokes(name):
        im = lin(np.asarray(Image.open(PAINTED % name).convert("RGB").resize((512, 512), Image.LANCZOS), np.float32) / 255) @ np.float32([0.3, 0.59, 0.11])
        return np.clip(im / im.mean() * 0.5, 0, 1)
    Image.fromarray((np.dstack([strokes("grass"), strokes("rock"), strokes("snow")]) * 255 + 0.5).astype(np.uint8)).save(grain_png)
    make_mesh(D, small(ny))
    make_sea(D)
    make_peaks(D)


# ---------------------------------------------------------------- mesh
def make_mesh(D, up, gap=0.11):
    """Triangoli grandi in piano e piccoli sui monti (RTIN, Evans 1998): si dimezza un triangolo solo dove l'errore di quota si vedrebbe."""
    n = 1024
    h = np.full((n + 1, n + 1), 0.0, np.float32)
    h[:NZ] = D["h"]
    h[NZ:] = D["h"][-1]
    level, core = fog_ring(X, Z)
    weight = np.zeros_like(h)
    seen = np.where((core > 0.9) & (D["h"] < level - 1.6), 0.0, 1.0)                 # i monti si guardano da lontano, sotto la nebbia non si guarda
    weight[:NZ] = seen * (1 - 0.62 * sstep(0.6, 3.0, D["mount"])) * (0.5 + 0.5 * sstep(1.7, 1.2, D["ring"]))
    tri = np.array([[0, 0, n, n, n, 0], [n, n, 0, 0, 0, n]])                         # a, b (ipotenusa), c: colonna e riga
    levels = []
    for _ in range(2 * 10):
        levels.append(tri)
        a, b, c = tri[:, 0:2], tri[:, 2:4], tri[:, 4:6]
        m = (a + b) // 2
        tri = np.concatenate([np.hstack([c, a, m]), np.hstack([b, c, m])])
    err = np.zeros_like(h)
    for tri in reversed(levels):
        a, b, c = tri[:, 0:2], tri[:, 2:4], tri[:, 4:6]
        m = (a + b) // 2
        e = np.abs((h[a[:, 1], a[:, 0]] + h[b[:, 1], b[:, 0]]) / 2 - h[m[:, 1], m[:, 0]]) * weight[m[:, 1], m[:, 0]]
        for p, q in ((a, c), (b, c)):         # l'errore dei figli risale, così non restano fessure
            k = (p + q) // 2
            e = np.maximum(e, np.where((np.abs(p - q).max(1) > 1), err[k[:, 1], k[:, 0]], 0))
        np.maximum.at(err, (m[:, 1], m[:, 0]), e)
    out, tri = [], levels[0]
    for depth in range(len(levels)):
        a, b, c = tri[:, 0:2], tri[:, 2:4], tri[:, 4:6]
        m = (a + b) // 2
        split = (err[m[:, 1], m[:, 0]] > gap) | (np.abs(a - b).max(1) > 64)
        if depth == len(levels) - 1:
            split[:] = False
        out.append(tri[~split])
        a, b, c, m = a[split], b[split], c[split], m[split]
        tri = np.concatenate([np.hstack([c, a, m]), np.hstack([b, c, m])])
    tri = np.concatenate(out)
    pts = tri.reshape(-1, 3, 2)
    inside = (pts[..., 1].max(1) < NZ)
    j, i = np.minimum(pts[..., 1], NZ - 1), pts[..., 0]
    shown = ((D["h"][j, i] > level[j, i] - 1.9) | (core[j, i] < 0.95)).any(1)
    pts = pts[inside & shown]
    ids, idx = np.unique(pts[..., 1] * (n + 1) + pts[..., 0], return_inverse=True)
    idx = idx.reshape(-1, 3)
    j, i = ids // (n + 1), ids % (n + 1)
    v = np.column_stack([X0 + i * CELL, D["h"][j, i], Z0 + j * CELL]).astype(np.float32)
    p = v[idx]
    down = np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0])[:, 1] > 0                  # Godot: visibili quelli in senso orario
    idx[down] = idx[down][:, [0, 2, 1]]
    bright = 0.10 * (1 - D["wood"] * 0.55) + (0.16 - 0.10) * np.clip(D["rock"], 0, 1)
    bright = bright * (1 - D["snow"]) + 0.42 * D["snow"]                              # quanto è chiaro il suolo senza luce: d'inverno se ne ricava la luce
    colour = np.column_stack([D["rock"][j, i], D["snow"][j, i], bright[j, i], up[j, i]])
    v.tofile(WORK + "/land_v.f32")
    np.clip(colour, 0, 1).astype(np.float32).tofile(WORK + "/land_c.f32")
    idx.astype(np.int32).tofile(WORK + "/land_i.i32")
    log("mesh: %d triangoli, %d vertici" % (len(idx), len(v)))


def make_sea(D):
    """Il mare di nebbia: una griglia larga col suo pelo in Y. Piena dove il plastico è di certo sotto, trasparente dove si sfilaccia sui monti."""
    step = 2.5
    xs, zs = np.arange(-150, 150.1, step), np.arange(-120, 100.1, step)
    gx, gz = np.meshgrid(xs, zs)
    level, core = fog_ring(gx, gz)
    inside = (gx > X0) & (gx < X1) & (gz > Z0) & (gz < Z1)
    high = np.where(inside, at(blur(D["h"], 2), gx.ravel(), gz.ravel()).reshape(gx.shape), 0.3)
    pad = np.pad(D["h"], 14, mode="edge")
    peak = np.where(inside, at(np.max([np.roll(np.roll(pad, a, 0), b, 1) for a in (-13, 0, 13) for b in (-13, 0, 13)], 0)[14:-14, 14:-14], gx.ravel(), gz.ravel()).reshape(gx.shape), 0.3)
    n = len(xs)
    full, part = [], []
    for j in range(len(zs) - 1):
        for i in range(n - 1):
            q = [(j, i), (j, i + 1), (j + 1, i), (j + 1, i + 1)]
            if max(level[a] for a in q) < min(D["h"].min(), 0.2) - 0.1 or max(level[a] - high[a] for a in q) < -2.6:
                continue                      # qui non arriva
            cell = [j * n + i, j * n + i + 1, (j + 1) * n + i, j * n + i + 1, (j + 1) * n + i + 1, (j + 1) * n + i]
            (full if min(core[a] for a in q) > 0.98 and max(peak[a] - level[a] for a in q) < -1.9 else part).extend(cell)
    for name, cells in (("full", full), ("part", part)):
        ids, idx = np.unique(cells, return_inverse=True)
        np.column_stack([gx.ravel()[ids], level.ravel()[ids], gz.ravel()[ids]]).astype(np.float32).tofile(WORK + "/sea_%s_v.f32" % name)
        idx.astype(np.int32).tofile(WORK + "/sea_%s_i.i32" % name)
    log("nebbia: %d celle piene, %d sfilacciate" % (len(full) // 6, len(part) // 6))


def make_peaks(D):
    """Le cime che si vedono, per la neve soffiata via: le più alte, lontane fra loro."""
    high = np.where((np.abs(X) < 78) & (Z > -60) & (Z < 30) & (D["mount"] > 5.5), D["h"], 0)
    out = []
    for k in np.argsort(-high, axis=None)[:60000]:
        j, i = divmod(int(k), NX)
        if high[j, i] > 0 and all((X[j, i] - a) ** 2 + (Z[j, i] - b) ** 2 > 81 for a, _, b in out):
            out.append((X[j, i], D["h"][j, i], Z[j, i]))
            if len(out) == 18:
                break
    np.array(out, np.float32).tofile(WORK + "/peaks.f32")
    log("cime: %d" % len(out))


# ---------------------------------------------------------------- atlante degli alberi
def make_trees(out):
    """Celle riprese dai modelli veri (bake_world_map.gd -- trees): in fila i modelli, sotto con poca neve e con tanta."""
    W, H, COLS, N = 128, 256, 16, 32
    sheet = np.zeros((6 * H, COLS * W, 4), np.float32)
    for snow in range(3):
        for i in range(N):
            a = np.asarray(Image.open("%s/cells/c_%d_%02d.png" % (WORK, snow, i)).convert("RGBA"), np.float32) / 255
            k = a.shape[0] // H
            alpha = a[..., 3:].reshape(H, k, W, k, 1).mean((1, 3))
            c = (lin(a[..., :3]) * a[..., 3:]).reshape(H, k, W, k, 3).mean((1, 3)) / np.maximum(alpha, 1e-4)
            name = next(k for k, (first, many) in CELLS.items() if first <= i < first + many)
            if i < 16:                        # verde freddo e spento, come le terre
                l = (c @ np.float32([0.3, 0.59, 0.11]))[..., None]
                c = (l + (c - l) * 0.80) * np.float32([1.30, 1.36, 1.42])
            c = c * LIFT.get(name, 1.0) ** (1.0, 0.4, 0.0)[snow]
            alpha[:, :2] = alpha[:, -2:] = alpha[:2] = alpha[-2:] = 0                # un bordo vuoto: nei mip le celle non si toccano
            full = (alpha > 0.02).astype(np.float32)
            mean = (c * alpha).sum((0, 1)) / max(alpha.sum(), 1e-6)
            c = c * full
            for _ in range(14):               # colore spinto fuori dalla sagoma, se no i bordi si scuriscono
                pc, pf = np.pad(c * full, ((1, 1), (1, 1), (0, 0))), np.pad(full, ((1, 1), (1, 1), (0, 0)))
                nc = sum(pc[1 + y:H + 1 + y, 1 + x:W + 1 + x] for y in (-1, 0, 1) for x in (-1, 0, 1))
                nf = sum(pf[1 + y:H + 1 + y, 1 + x:W + 1 + x] for y in (-1, 0, 1) for x in (-1, 0, 1))
                new = (full == 0) & (nf > 0)
                c, full = np.where(new, nc / np.maximum(nf, 1e-6), c), np.where(new, 1.0, full)
            y, x = (snow * 2 + i // COLS) * H, (i % COLS) * W
            sheet[y:y + H, x:x + W, :3] = srgb(np.where(full > 0, c, mean))
            sheet[y:y + H, x:x + W, 3:] = alpha
    Image.fromarray((sheet * 255 + 0.5).astype(np.uint8), "RGBA").save(out)
    log("atlante")


if __name__ == "__main__":
    {"land": make_land, "paint": lambda: make_paint(sys.argv[3], sys.argv[4]), "trees": lambda: make_trees(sys.argv[3])}[sys.argv[1]]()
