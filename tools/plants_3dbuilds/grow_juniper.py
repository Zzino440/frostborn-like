"""Cespuglio di ginepro: rametti di aghi veri, la crescita, i pezzi per 3D Builds e la texture da gioco.

  python tools/plants_3dbuilds/grow_juniper.py <cartella> [--seed 5] [--step 0.108] [--leaf 0.29] [--tall 0.52] [--wide 0.55]

Il rametto è geometria: un asse, i getti ai lati, gli aghi attorno. La stessa forma (a due densità) fa il cespuglio nell'artefatto
e, vista dall'alto, la texture ritagliata delle fronde. Sagoma: cupole; le fronde escono dalla cima di ognuna verso fuori e in giù,
a embrice, quelle di sopra sulle radici di quelle di sotto.
Scrive plant.json (metri, Z in su), color.png (atlante 512, alfa = ritaglio), un STL per colore (mm) e project/ con le parti.
"""
import base64, json, math, os, struct, sys
import numpy as np
from PIL import Image

out = sys.argv[1]
def arg(n, d): return type(d)(sys.argv[sys.argv.index(n) + 1]) if n in sys.argv else d
SEED, STEP, LEAF, TALL, WIDE = arg("--seed", 5), arg("--step", .108), arg("--leaf", .29), arg("--tall", .52), arg("--wide", .55)
unit = lambda v: v / max(np.linalg.norm(v), 1e-9)
UP = np.array([0, 0, 1.0])
os.makedirs(out + "/project", exist_ok=True)

# --- rametto, lungo 1: x di lato, y lungo, z in su -------------------------------------------------------------
def bend(p): return np.array([p[0], p[1], p[2] + .07 * math.sin(math.pi * min(max(p[1], 0), 1)) - .05 * max(p[1], 0) ** 2 - .35 * p[0] ** 2])
def sprig(seed, gap, fat, per):
    """aghi (radice, punta, mezza larghezza, posto lungo la fronda, a caso) e legno (da, a, raggio)"""
    r = np.random.default_rng(seed); needles, wood = [], []
    def shoot(a, d, L, first):
        d = unit(d); side = unit(np.cross(d, UP)); up = np.cross(side, d); n = max(int(L / gap), 2)
        for i in range(n + 1):
            t = first + (1 - first) * i / n; c = a + d * L * t; big = .098 * (1 - .3 * t) * r.uniform(.85, 1.12)
            for k in range(per):
                s = [side, -side, up * .8 + side * r.uniform(-.7, .7)][k]; w = unit(d * r.uniform(.75, 1.0) * (1 + .8 * (i == n)) + s * r.uniform(.75, 1.05) + up * r.uniform(-.05, .22))
                needles.append((bend(c), bend(c + w * big), fat * r.uniform(.85, 1.15), c[1] + .1 * t, r.random()))
        needles.append((bend(a + d * L), bend(a + d * (L + .06)), fat, a[1] + L * .7, r.random()))
        m = 4
        for i in range(m): wood.append((bend(a + d * L * i / m), bend(a + d * L * (i + 1) / m), .011 * (1 - .7 * i / m) * (1.5 if first else 1)))
    shoot(np.zeros(3), np.array([0, 1, 0.0]), .9, .12)
    for i in range(10):
        y = .06 + .68 * i / 9; s = 1 if i % 2 else -1; L = .45 * min(1, (y + .2) / .36) * (1 - y) ** .45 * r.uniform(.82, 1.12); a = math.radians(r.uniform(42, 54) - 8 * y)
        shoot(np.array([0, y, 0]), np.array([s * math.sin(a), math.cos(a), r.uniform(-.05, .16)]), L, 0)
    return needles, wood
def spindle(a, b, w, m=None):
    """ago a due facce in vista, chiuso: sei triangoli"""
    d = unit(b - a); s = unit(np.cross(d, UP)); u = np.cross(s, d); c = a + (b - a) * .35 if m is None else m
    q = [c + s * w, c - s * w * .5 + u * w * .8, c - s * w * .5 - u * w * .8]; q = [c + s * w, c + u * w * .75, c - s * w] if m is None else q
    return [[a, q[i], q[(i + 1) % 3]] for i in range(3)] + [[b, q[(i + 1) % 3], q[i]] for i in range(3)]
def cone(a, b, w):
    """ago per l'artefatto, chiuso: quattro triangoli"""
    d = unit(b - a); s = unit(np.cross(d, UP)); u = np.cross(s, d); q = [a + s * w, a + u * w * .8, a - s * w]
    return [[q[0], q[2], q[1]]] + [[q[i], q[(i + 1) % 3], b] for i in range(3)]
def rod(a, b, r):
    d = unit(b - a); e = unit(np.cross(d, [.31, .2, .9])); f = np.cross(d, e); A = [a + r * (e * math.cos(t) + f * math.sin(t)) for t in (0, 2.0944, 4.1888)]; B = [q + (b - a) for q in A]; T = [[A[0], A[2], A[1]], B]
    for i in range(3): j = (i + 1) % 3; T += [[A[i], A[j], B[j]], [A[i], B[j], B[i]]]
    return T

# --- texture: il rametto visto dall'alto -------------------------------------------------------------------------
CW, CH, X, Y0, Y1 = 512, 768, .43, -.06, 1.05          # cella, e che cosa inquadra
rgb = lambda s: np.array([int(s[i:i + 2], 16) for i in (0, 2, 4)], float) / 255
def blur(a, s):
    r = int(3 * s) + 1; k = np.exp(-(np.arange(-r, r + 1) / s) ** 2 / 2); k /= k.sum()
    for ax in (0, 1): a = np.apply_along_axis(lambda x: np.convolve(np.pad(x, r, "edge"), k, "valid"), ax, a)
    return a
def paint(seed):
    ne, wo = sprig(seed, .03, .0155, 3); Z = np.full((CH, CW), -9.0); C = np.zeros((CH, CW, 3)); lamp = unit(np.array([-.45, .35, .8]))
    def tri(t, col):
        t = np.array(t); n = np.cross(t[1] - t[0], t[2] - t[0]); n = n if n[2] > 0 else -n
        if np.linalg.norm(n) < 1e-12: return
        px = np.column_stack([(t[:, 0] + X) / (2 * X) * CW, (Y1 - t[:, 1]) / (Y1 - Y0) * CH]); x0, y0 = np.floor(px.min(0)).astype(int).clip(0); x1, y1 = np.ceil(px.max(0)).astype(int) + 1; x1, y1 = min(x1, CW), min(y1, CH)
        if x1 <= x0 or y1 <= y0: return
        gx, gy = np.meshgrid(np.arange(x0, x1) + .5, np.arange(y0, y1) + .5); (ax, ay), (bx, by), (cx, cy) = px; D = (by - cy) * (ax - cx) + (cx - bx) * (ay - cy)
        if abs(D) < 1e-9: return
        u = ((by - cy) * (gx - cx) + (cx - bx) * (gy - cy)) / D; v = ((cy - ay) * (gx - cx) + (ax - cx) * (gy - cy)) / D; w = 1 - u - v; z = u * t[0, 2] + v * t[1, 2] + w * t[2, 2]
        ok = (u >= -.02) & (v >= -.02) & (w >= -.02) & (z > Z[y0:y1, x0:x1]); Z[y0:y1, x0:x1][ok] = z[ok]
        lit = .62 + .5 * max(unit(n) @ lamp, 0); C[y0:y1, x0:x1][ok] = (np.stack([u, v, w], -1) @ np.array(col) * lit)[ok]
    dark, mid, light, tipc, old = map(rgb, ("264a34", "548550", "a2c46a", "e2eba2", "9a7044"))
    for a, b, w, pos, q in ne:
        base = dark + (mid - dark) * min(1, .35 + pos * .9) ; base = base + (light - base) * max(0, pos - .42) * 1.1; base = base * (.86 + .28 * q); tip = base + (tipc - base) * (.45 + .4 * pos)
        if q > .985: base, tip = old * .8, old
        for i, t in enumerate(spindle(a, b, w)): tri(t, [base * .55 if i < 3 else tip, (base + tip) / 2, (base + tip) / 2])
    for a, b, w in wo:
        for t in rod(a, b, w): tri(t, [rgb("5a4433")] * 3)
    ok = Z > -8; z = np.where(ok, Z, Z[ok].min()); deep = np.clip((blur(z, 11) - z) / .035, 0, 1); C *= (1 - .62 * deep)[..., None]
    a = ok.astype(float); s = blur(a, 14); far = np.stack([blur(C[..., i] * a, 14) for i in range(3)], -1) / np.maximum(s, .02)[..., None]; far[s < .02] = C[ok].mean(0)
    return np.where(ok[..., None], C, far).clip(0, 1), a
def hull(a):
    """contorno stretto della carta: radice, due coppie di punti, punta; il più piccolo che lascia fuori meno dell'1% del rametto"""
    ys, xs = np.nonzero(a > .5); y = Y1 - (ys + .5) / CH * (Y1 - Y0); x = np.abs((xs + .5) / CW * 2 * X - X); best = None; top = y.max() + .012
    for y1 in np.arange(.12, .42, .04):
        for y2 in np.arange(y1 + .2, .98, .04):
            for w1 in np.arange(.2, .43, .02):
                for w2 in np.arange(.08, .43, .02):
                    area = w1 * (y1 - Y0) + (w1 + w2) * (y2 - y1) + w2 * (top - y2)
                    if best and area >= best[0]: continue
                    if (x > np.interp(y, [Y0, y1, y2, top], [.03, w1, w2, .01])).mean() < .012: best = (area, y1, w1, y2, w2, top)
    return [float(q) for q in best[1:]]
cells = [paint(s) for s in (3, 8)]; hulls = [hull(a) for _, a in cells]
A = np.zeros((1024, 1024, 4)); A[..., 3] = 1
for i, (c, a) in enumerate(cells): A[:CH, i * CW:(i + 1) * CW] = np.dstack([c, a])
rng = np.random.default_rng(3); inner = Image.new("RGB", (768, 256), (17, 26, 18))                     # interno: rametti scuri uno sull'altro
for i in range(150):
    c, a = cells[i % 2]; k = .34 + .36 * i / 150; h = int(rng.uniform(150, 210)); turn = rng.uniform(0, 360); wh = (int(h * CW / CH), h)
    p, m = [Image.fromarray((np.clip(q, 0, 1) * 255).astype(np.uint8)).resize(wh, Image.LANCZOS).rotate(turn, expand=True, resample=Image.BICUBIC) for q in (c * k, a)]; inner.paste(p, (int(rng.uniform(-130, 740)), int(rng.uniform(-130, 230))), m)
A[768:, :768, :3] = np.array(inner, float) / 255
bark = np.repeat(rng.normal(size=(1, 64)), 4, 1) * .16 + rng.normal(size=(256, 256)) * .06; A[768:, 768:, :3] = np.clip(rgb("5a4535") * (1 + bark)[..., None], 0, 1)
Image.fromarray((A * 255).round().astype(np.uint8)).resize((512, 512), Image.BOX).save(out + "/color.png")

# --- crescita --------------------------------------------------------------------------------------------------------
rng = np.random.default_rng(SEED); lobes = [(np.zeros(3), np.array([WIDE * .7, WIDE * .66, TALL]))]; ph = rng.uniform(0, 6.28)
for k in range(6):
    a = ph + k * 2 * math.pi / 6 + rng.normal(0, .2); r = WIDE * rng.uniform(.55, .74); lobes.append((np.array([math.cos(a) * r, math.sin(a) * r, 0]), np.array([WIDE * rng.uniform(.46, .6)] * 2 + [TALL * rng.uniform(.55, .9)])))
def scatter(step, depth, low, tries=9000):
    pts = []
    for _ in range(tries):
        k = rng.integers(len(lobes)); c, r = lobes[k]; r = r - depth; d = unit(rng.normal(size=3)); d[2] = abs(d[2]); p = c + d * r
        if p[2] < low or any(j != k and (((p - c2) / (r2 - depth)) ** 2).sum() < 1 for j, (c2, r2) in enumerate(lobes)): continue
        if all(np.linalg.norm(p - q[0]) > step for q in pts): pts.append((p, unit(d / r), c))
    return pts
fronds = []                                              # [origine, x, y, z, lunghezza, tono 0-3, rametto]
def frond(o, along, face, L, tone):
    y = unit(along); low = (.02 - o[2]) / L
    if y[2] < low: y = unit(np.array([*(unit(np.array([y[0], y[1], 1e-6])) * math.sqrt(max(1 - low * low, .05)))[:2], low]))
    z = unit(face - y * (face @ y)); fronds.append([*o, *np.cross(y, z), *y, *z, L, tone, int(rng.integers(2))])
def slope(p, n, c):
    out_ = unit(np.array([*(p - c)[:2], 0]) + .35 * np.array([p[0], p[1], 0]) + rng.normal(0, .02, 3) * [1, 1, 0]); return unit(out_ - n * (out_ @ n) - UP * .0)
for p, n, c in scatter(STEP, .05, .07):
    t = slope(p, n, c); t = unit(t + np.cross(n, t) * rng.normal(0, .3)); h = p[2] / TALL; a = math.radians(np.interp(h, [0, 1], [58, 50]) + rng.normal(0, 7))
    frond(p - t * .05, t * math.cos(a) + n * math.sin(a), n + UP * .25, LEAF * rng.uniform(.86, 1.12), 2 if h > .5 else 1)
for i, (c, r) in enumerate(lobes):                         # ciuffi dritti sulla cima di ogni cupola
    m = 5 if i == 0 else 3; q = rng.uniform(0, 6.28)
    for k in range(m):
        a = q + 2 * math.pi * k / m; d = np.array([math.cos(a), math.sin(a), 0]); frond(c + UP * (r[2] - .13) + d * .01, d * .75 + UP * rng.uniform(.6, 1.2), UP - d * .3, LEAF * rng.uniform(.7, .85), 3)
top = len(fronds)
for p, n, c in scatter(STEP * 1.12, .1, .06):
    t = slope(p, n, c); t = unit(t + np.cross(n, t) * rng.normal(0, .8)); frond(p - t * .1, t + n * .12, n, LEAF * 1.05, 0)
for f in fronds: f[0] *= .95; f[1] *= .95; f[2] = f[2] * 1.12 + .015                 # misura finale, nel gioco a scala 1: 1,5-1,6 m per 0,7
stems = []; tips = np.array([f[:3] for f in fronds[:top]]); pick = [0]
while len(pick) < 12: pick.append(int(np.argmax(np.min([np.linalg.norm(tips - tips[j], axis=1) for j in pick], 0))))
for i in pick:
    p = tips[i]; b = np.array([p[0], p[1], 0]) * .1 + [0, 0, -.03]; m = np.array([p[0] * .5, p[1] * .5, p[2] * .75]); stems.append([[*(b * (1 - s) ** 2 + 2 * m * s * (1 - s) + p * s * s), .015 * (1 - .6 * s)] for s in np.linspace(0, 1, 5)])
json.dump(dict(fronds=np.round(fronds, 5).tolist(), stems=np.round(stems, 5).tolist(), hulls=hulls, frame=[X, Y0, Y1]), open(out + "/plant.json", "w"))

# --- pezzi per l'artefatto ------------------------------------------------------------------------------------------------
def tris(seed):
    ne, wo = sprig(seed, .07, .026, 3); return np.array([t for a, b, w, *_ in ne for t in cone(a, b, w)]), np.array([t for a, b, w in wo[:4] for t in rod(a, b, w * 1.2)])
SP = [tris(s) for s in (3, 8)]; got = {k: [] for k in ("stems", "needles_shade", "needles_mid", "needles_high", "needles_light")}
for f in fronds:
    f = np.array(f); R = f[3:12].reshape(3, 3); ne, wo = SP[int(f[14])]
    for name, T in (({0: "needles_shade", 1: "needles_mid", 2: "needles_high", 3: "needles_light"}[int(f[13])], ne), ("stems", wo)): got[name].append(f[:3] + T * f[12] @ R)
got["stems"] += [np.array([t for a, b in zip(s, s[1:]) for t in rod(np.array(a[:3]), np.array(b[:3]), a[3])]) for s in stems]
LAB = dict(stems=("Rami", "Wood", 600, "#4a3a2c"), needles_shade=("Aghi in ombra", "Needle", 700, "#304f38"), needles_mid=("Aghi", "Needle", 700, "#4f7a4c"), needles_high=("Aghi in alto", "Needle", 700, "#6b9358"), needles_light=("Aghi giovani", "Needle", 700, "#93b46c")); use, joint = [], []
for n in ("needles_shade", "needles_mid"):                 # oltre 25.000 triangoli 3D Builds non importa il pezzo: due metà
    LAB[n + "_b"] = (LAB[n][0] + ", altra metà", *LAB[n][1:]); got[n].sort(key=lambda t: t[:, :, 0].mean()); h = len(got[n]) // 2; got[n + "_b"] = got[n][h:]; got[n] = got[n][:h]
for n, (label, mat, dens, color) in LAB.items():
    T = np.concatenate(got[n]) * 1000; r = np.zeros(len(T), dtype=[("n", "<f4", 3), ("v", "<f4", (3, 3)), ("a", "<u2")]); r["v"] = T; d = bytes(80) + struct.pack("<I", len(T)) + r.tobytes()
    open(f"{out}/project/{n}.stl.txt", "w", newline="").write(base64.b64encode(d).decode()); print(n, "tris", len(T), "MB", round(len(d) * 4 / 3e6, 1))
    open(f"{out}/project/{n}.part.txt", "w", encoding="utf-8", newline="\n").write(f'partdown 2\npart "{label}" {{\n  material "{mat}" (density: {dens} kg/m3)\n  color "{color}"\n  made by "growing"\n\n  // Forma già cresciuta a parte: ogni pezzo sta al suo posto nel cespuglio\n  body = import("{n}.stl")\n  frame zero = place(origin: [0, 0, 0], z: [0, 0, 1], x: [1, 0, 0])\n}}\n')
    use.append(f'  use {n} = part("{n}.part")'); joint.append(f"  joint hold_{n} = fixed(world, {n}.zero, same_way: true)")
open(out + "/project/main.asm.txt", "w", encoding="utf-8", newline="\n").write('partdown 2\nassembly "Cespuglio di ginepro" {\n' + "\n".join(use + joint) + "\n}\n")
print("GINEPRO fronde", top, "in ombra", len(fronds) - top, "contorni", np.round(hulls, 2).tolist())
