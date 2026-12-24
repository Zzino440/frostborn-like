"""Fa crescere un cespuglio a rosette (foglie larghe, bacche facoltative) e lo scrive per 3D Builds e per il modello da gioco.

  python tools/plants_3dbuilds/grow.py <cartella> [--seed 4] [--clusters 15] [--step 0.15] [--tall 0.66] [--wide 0.5] [--leaf 0.125]

Sagoma: unione di cupole (una al centro, sei attorno), non una mezza sfera. Sulla sua superficie punti a distanza minima `step`: ognuno è
una rosetta di sei foglie aperta verso fuori e verso l'alto, con i rami che ci arrivano dal piede; sotto, foglie d'ombra che chiudono i vuoti.
Scrive plant.json (metri, Z in su: posa di ogni foglia e bacca, linee dei rami) e un STL chiuso per colore, in mm, per l'artefatto.
La foglia è la stessa formula di leaf.part (scultura, da cui viene la texture).
"""
import json, math, os, struct, sys
import numpy as np

out = sys.argv[1]
def arg(n, d): return type(d)(sys.argv[sys.argv.index(n) + 1]) if n in sys.argv else d
SEED, CLUSTERS, STEP = arg("--seed", 4), arg("--clusters", 15), arg("--step", 0.15)
TALL, WIDE, LEAF = arg("--tall", 0.66), arg("--wide", 0.5), arg("--leaf", 0.125)
rng = np.random.default_rng(SEED)
unit = lambda v: v / np.linalg.norm(v)
UP = np.array([0, 0, 1.0])

# --- sagoma: cupole ---------------------------------------------------------------------
lobes = [(np.array([0, 0, 0.0]), np.array([WIDE * .8, WIDE * .78, TALL]))]
ph = rng.uniform(0, 6.28)
for k in range(6):
    a = ph + k * math.pi / 3 + rng.normal(0, .14)
    r = WIDE * rng.uniform(.56, .7)
    lobes.append((np.array([math.cos(a) * r, math.sin(a) * r, .02]),
                  np.array([WIDE * rng.uniform(.5, .62)] * 2 + [TALL * rng.uniform(.52, .8)])))
def inside(p, skip, grow=1.0):
    return any(k != skip and (((p - c) / (r * grow)) ** 2).sum() < 1 for k, (c, r) in enumerate(lobes))
def scatter(step, depth, low, tries=9000):
    """punti sulla superficie (affondata di depth), a distanza minima step; prima l'alto, che dalla camera si vede"""
    pts = []
    cand = []
    for _ in range(tries):
        k = rng.integers(len(lobes)); c, r = lobes[k]; r = r - depth
        d = unit(rng.normal(size=3)); d[2] = abs(d[2])
        p = c + d * r
        if p[2] < low or any(j != k and (((p - c2) / (r2 - depth)) ** 2).sum() < 1 for j, (c2, r2) in enumerate(lobes)): continue
        cand.append((p, unit(d / r)))
    for p, n in cand:
        if all(np.linalg.norm(p - q) > step * (.84 if n[2] > .8 else 1) for q, _ in pts): pts.append((p, n))
    return pts

# --- foglie -----------------------------------------------------------------------------
leaves, berries, stems = [], [], []       # foglia: [origine, x, y, z, lunghezza, tono 0-3]
def leaf(o, along, face, L, tone):
    y = unit(along); low = (.012 - o[2]) / (L * .95)                    # la punta non entra nel terreno: la foglia si appoggia
    if y[2] < low: y = unit(np.array([*(unit(np.array([y[0], y[1], 1e-6])) * math.sqrt(max(1 - low * low, .05)))[:2], low]))
    z = unit(face - y * (face @ y)); x = np.cross(y, z)
    leaves.append([*o, *x, *y, *z, L, tone])
tips = scatter(STEP, .045, .07)
for p, n in tips:
    a = unit(n * .8 + UP * .42 + rng.normal(0, .1, 3))
    e = unit(np.cross(a, rng.normal(size=3))); f = np.cross(a, e)
    h = p[2] / TALL
    tone = 2 if h > .62 else 1
    count = 6
    for k in range(count):
        t = 2.39996 * k + rng.normal(0, .12)
        rad = e * math.cos(t) + f * math.sin(t)
        opening = math.radians(np.interp(k, [0, count - 1], [80, 38]) + rng.normal(0, 6))
        L = LEAF * np.interp(k, [0, count - 1], [1.12, .74]) * rng.uniform(.9, 1.1)
        o = p + rad * .008 + a * (.006 * k)
        leaf(o, a * math.cos(opening) + rad * math.sin(opening), a, L, min(3, max(0, tone + (1 if k >= 4 else 0) - (1 if rng.random() < .18 else 0))))
fill = scatter(STEP * .7, .1, .03)
for p, n in fill:
    e = unit(np.cross(n, rng.normal(size=3)))
    for s in (1, -1): leaf(p - e * s * .01, e * s + n * .22, n, LEAF * 1.3, 4)

# --- bacche: a grappoli di tre in mezzo alle rosette, lontani tra loro, più in alto che in basso -------------------
if CLUSTERS:
    order = [int(np.argmax([p[2] for p, _ in tips]))]
    while len(order) < min(CLUSTERS, len(tips)):
        d = [min(np.linalg.norm(p - tips[j][0]) for j in order) * (.6 + p[2]) if p[2] > .14 else 0 for p, _ in tips]
        order.append(int(np.argmax(d)))
    for i in order:
        p, n = tips[i]; a = unit(n * .8 + UP * .5); e = unit(np.cross(a, rng.normal(size=3))); f = np.cross(a, e)
        many = 4 if rng.random() < .3 else 3
        for k in range(many):
            t = 2 * math.pi * k / many + rng.normal(0, .15)
            rad = e * math.cos(t) + f * math.sin(t); r = rng.uniform(.027, .033)
            berries.append([*(p + a * (.062 + rng.uniform(-.008, .012)) + rad * (.034 if many == 3 else .041)), *unit(a + rad * .8 + UP * .4), r])

# --- rami: dal piede alle rosette più lontane tra loro ---------------------------------------------------------------
pick = [0]
while len(pick) < min(13, len(tips)):
    pick.append(int(np.argmax([min(np.linalg.norm(p - tips[j][0]) for j in pick) for p, _ in tips])))
for i in pick:
    p, n = tips[i]; b = np.array([p[0], p[1], 0]) * .1 + np.array([0, 0, -.03]); m = np.array([p[0] * .5, p[1] * .5, p[2] * .72])
    q = lambda s: b * (1 - s) ** 2 + 2 * m * s * (1 - s) + p * s * s
    stems.append([[*q(s), .013 * (1 - .65 * s)] for s in np.linspace(0, 1, 5)])

os.makedirs(out, exist_ok=True)
json.dump(dict(leaves=np.round(leaves, 5).tolist(), berries=np.round(berries, 5).tolist() if berries else [], stems=[np.round(s, 5).tolist() for s in stems]), open(out + "/plant.json", "w"))

# --- STL per l'artefatto (mm) ------------------------------------------------------------------------------------------
def half(v):
    s = math.pi * (.62 * v + .38 * v * v); return .0283 + .2583 * (.45 * math.sin(s) + .55 * math.sqrt(max(math.sin(s), 0)))
def blade(u, v): return np.array([half(v) * u, v, .1 * math.sin(math.pi * v) - .1 * v * v + .075 * u * u * math.sin(math.pi * v)])   # lunga 1
VS, US = np.linspace(0, 1, 7), np.linspace(-1, 1, 5)
top = np.array([[blade(u, v) for u in US] for v in VS]).reshape(-1, 3); low = top - [0, 0, .018]
nu, nv = len(US), len(VS); F = []
for i in range(nv - 1):
    for j in range(nu - 1):
        a, b, c, d = i * nu + j, i * nu + j + 1, (i + 1) * nu + j + 1, (i + 1) * nu + j
        F += [[a, b, c], [a, c, d]]; N = nu * nv; F += [[a + N, c + N, b + N], [a + N, d + N, c + N]]
ring = [j for j in range(nu)] + [i * nu + nu - 1 for i in range(1, nv)] + [(nv - 1) * nu + j for j in range(nu - 2, -1, -1)] + [i * nu for i in range(nv - 2, 0, -1)]
for a, b in zip(ring, ring[1:] + ring[:1]): F += [[a, a + N, b + N], [a, b + N, b]]
LV, LF = np.vstack([top, low]), np.array(F)
def stl(name, tris):
    T = np.asarray(tris, float).reshape(-1, 3, 3) * 1000
    with open(f"{out}/{name}.stl", "wb") as f:
        f.write(bytes(80) + struct.pack("<I", len(T)))
        r = np.zeros(len(T), dtype=[("n", "<f4", 3), ("v", "<f4", (3, 3)), ("a", "<u2")]); r["v"] = T; f.write(r.tobytes())
def sphere(c, ax, r, nu=12, nv=8):
    e = unit(np.cross(ax, [.3, .5, .8])); f = np.cross(ax, e)
    P = lambda i, j: np.array(c) + r * (math.sin(math.pi * i / nv) * (e * math.cos(2 * math.pi * j / nu) + f * math.sin(2 * math.pi * j / nu)) + ax * math.cos(math.pi * i / nv))
    T = []
    for i in range(nv):
        for j in range(nu):
            if i < nv - 1: T.append([P(i, j), P(i + 1, j), P(i + 1, j + 1)])
            if i: T.append([P(i, j), P(i + 1, j + 1), P(i, j + 1)])
    return T
L = np.array(leaves)
for name, tones in dict(leaves_shade=(4, 0), leaves_mid=(1, 2), leaves_light=(3,)).items():
    T = []
    for q in L[np.isin(L[:, 13], tones)]: T.append((q[:3] + (LV * q[12]) @ q[3:12].reshape(3, 3))[LF])
    stl(name, np.concatenate(T))
if berries:
    stl("berries", np.concatenate([sphere(b[:3], np.array(b[3:6]), b[6]) for b in berries]))
    stl("crowns", np.concatenate([sphere(np.array(b[:3]) + np.array(b[3:6]) * b[6] * .93, np.array(b[3:6]), b[6] * .3, 7, 4) for b in berries]))
T = []
for s in stems:
    s = np.array(s); R = []
    for i, q in enumerate(s):
        d = unit(s[min(i + 1, len(s) - 1), :3] - s[max(i - 1, 0), :3]); e = unit(np.cross(d, [.31, .2, .1])); f = np.cross(d, e)
        R.append([q[:3] + q[3] * (e * math.cos(k * math.pi / 3) + f * math.sin(k * math.pi / 3)) for k in range(6)])
    for i in range(len(R) - 1):
        for k in range(6): a, b, c, d = R[i][k], R[i][(k + 1) % 6], R[i + 1][(k + 1) % 6], R[i + 1][k]; T += [[a, b, c], [a, c, d]]
    for k in range(1, 5): T += [[R[0][0], R[0][k + 1], R[0][k]], [R[-1][0], R[-1][k], R[-1][k + 1]]]
stl("stems", T)
P = L[:, :3]; print(f"CRESCITA rosette {len(tips)} foglie {len(L)} (d'ombra {2 * len(fill)}) bacche {len(berries)} rami {len(stems)} ingombro {np.ptp(P[:, 0]):.2f} x {np.ptp(P[:, 1]):.2f} x {P[:, 2].max():.2f}")
