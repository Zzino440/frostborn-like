"""Abete: crescita, carte strette sul contorno, luce del cielo cotta nei vertici, corteccia dipinta. Scrive un .glb per seme (solo forma:
le texture sono tre .png in comune, i materiali quelli del gioco).
  python fir.py <cartella con cells.npy> --seeds 1,2,3 [--tall 5.1] [--wide 1.95]
Colore dei vertici, fronde: r = luce, g = tono, b = quanto flette (0 tronco, 1 punta), a = colmo della neve; UV2.x = fase del ramo.
Legno: r = luce, g = legno secco, b = quanto flette, a = 1 - pigna; UV2 = fase, peso del suolo."""
import itertools, json, math, os, struct, sys
import trunk, cut
import numpy as np
from PIL import Image
D = sys.argv[1]
def arg(n, d): return type(d)(sys.argv[sys.argv.index(n) + 1]) if n in sys.argv else d
SEEDS = [int(q) for q in arg("--seeds", "1").split(",")]; TALL, WIDE, LOW, SKIRT = arg("--tall", 5.1), arg("--wide", 2.0), arg("--low", 1.75), arg("--skirt", .0)
unit = lambda v: v / max(np.linalg.norm(v), 1e-9)
UP = np.array([0, 0, 1.0]); X, Y0, Y1 = .33, -.04, 1.05; CW, CH = 512, 768
rgb = lambda s: np.array([int(s[i:i + 2], 16) for i in (0, 2, 4)], float) / 255
def blur(a, s, wrap=False):
    r = int(3 * s) + 1; k = np.exp(-(np.arange(-r, r + 1) / s) ** 2 / 2); k /= k.sum()
    for ax in (0, 1): a = np.apply_along_axis(lambda x: np.convolve(np.pad(x, r, "wrap" if wrap else "edge"), k, "valid"), ax, a)
    return a

# --- atlante delle fronde: quattro rametti a sinistra, la loro neve a destra (stessa cella, mezzo atlante più in là) ---------
cells = np.load(D + "/cells.npy"); rng = np.random.default_rng(3)
atlas = trunk.shrink(np.clip(cells, 0, 1), (1024, 512))

# --- corteccia: scaglie d'abete, ripetibile, calda -----------------------------------------------------------------------
trunk.paint().save(D + "/wood.png")

# --- contorno stretto di ogni fronda, asciutta e con la neve insieme -----------------------------------------------------
def outline(a, cut):
    ys, xs = np.nonzero(a > .5); y = Y1 - (ys + .5) / CH * (Y1 - Y0); x = np.abs((xs + .5) / CW * 2 * X - X); rows = [Y0, *cut, float(y.max()) + .01]; best = None
    for w in itertools.product(np.arange(.06, .335, .015), repeat=len(cut)):
        q = [.03, *w, .015]; area = sum((q[i] + q[i + 1]) * (rows[i + 1] - rows[i]) for i in range(len(rows) - 1))
        if best and area >= best[0]: continue
        if (x > np.interp(y, rows, q)).mean() < .014: best = (area, w)
    return rows, [float(q) for q in best[1]], best[0], float((a > .5).mean() * 2 * X * (Y1 - Y0))
cell = lambda i, snow: cells[i // 2 * CH:i // 2 * CH + CH, (i % 2 + 2 * snow) * CW:(i % 2 + 2 * snow + 1) * CW, 3]
LINES = [outline(np.maximum(cell(i, 0), (cell(i, 1) > .12) * 1.0), (.20, .50, .78) if i < 2 else (.30, .72)) for i in range(4)]      # le strette bastano con una riga in meno
print("CONTORNO", [("carta", round(l[2], 3), "piena", round(l[3], 3)) for l in LINES])

# ogni variante un portamento suo: alto, largo, dove comincia la chioma
SHAPE = {1: (5.35, 2.22, 1.72), 2: (6.0, 1.92, 1.95), 3: (4.55, 2.15, 1.42), 4: (5.0, 2.4, 1.85)}
CONES = {1: 7, 2: 6}
class Mesh:
    def __init__(s): s.p, s.n, s.uv, s.uv2, s.c, s.f = [], [], [], [], [], []
    def add(s, p, n, uv, uv2, c, faces):
        b = len(s.p); s.p += [np.asarray(q, float) for q in p]; s.n += [unit(np.asarray(q, float)) for q in n]; s.uv += list(uv); s.uv2 += list(uv2); s.c += [list(q) for q in c]; s.f += [[b + i for i in t] for t in faces]

def grow(seed):
    global TALL, WIDE, LOW
    TALL, WIDE, LOW = SHAPE.get(seed, (TALL, WIDE, LOW))
    r = np.random.default_rng(seed); H = TALL * r.uniform(.95, 1.05); ph = r.uniform(0, 6.28, 2); lean = r.normal(0, .014, 2)
    axis = lambda z: (lambda k: np.array([lean[0] * k + .07 * math.sin(2.6 * k / H * math.pi / 2 + ph[0]) * k / H, lean[1] * k + .07 * math.sin(2.2 * k / H * math.pi / 2 + ph[1]) * k / H, z]))(max(z - 1.0, 0))      # dritto fin sopra la tacca: un ceppo solo va bene per tutti
    thick = lambda z: float(np.interp(z, [0, trunk.TOP], [.19, .156])) if z < trunk.TOP else .156 * max(1 - (z - trunk.TOP) / (H - trunk.TOP), 0) ** 1.15
    leaf, wood = Mesh(), Mesh(); cards = []; bones = [(axis(z), max(thick(z), .010)) for z in np.arange(0, H, .01)]      # bones = dove c'e' legno: serve al controllo
    r.uniform(); P, N, UV, G, F = trunk.mesh(); C = []      # piede scolpito con le radici, poi il fusto sottile dentro la chioma
    P = P.tolist()
    for i, p in enumerate(P): z = p[2]; P[i] = [*(np.array(p[:2]) + axis(max(z, 0))[:2]), z]; C.append([np.interp(z, [-.1, .0, .10, .40, 1.1, 1.95], [1.0, .92, .74, .96, .92, .70]), 0, 0, 1])
    wood.add(P, N, UV, [(0, g) for g in G], C, F)
    w = 13; P0, N0, U0 = np.array(P[-w:]), np.array(N[-w:]), [q[0] for q in UV[-w:]]; zs = [trunk.TOP + q for q in range(int(H * .985 - trunk.TOP - .25) + 1)] + [H * .985]; P, N, UV, C = [], [], [], []      # il fusto riparte dall'ultimo anello del piede, stesse colonne: niente giunta. Un anello al metro: li' la corteccia si specchia
    for i, z in enumerate(zs):
        o = axis(z); q = (z - trunk.TOP) % 2; q = q if q < 1 else 2 - q
        for j in range(w):
            d = P0[j] - axis(trunk.TOP); d[2] = 0; d = unit(d); P.append(P0[j] if i == 0 else o + d * max(thick(z), .010)); N.append(N0[j] if i == 0 else d); UV.append((U0[j], .010 + .36 * q)); C.append([np.interp(z, [trunk.TOP, 2.6, H], [.70, .46, .62]), 0, 0, 1])
    F = [t for i in range(len(zs) - 1) for j in range(w - 1) for t in ([i * w + j, i * w + j + 1, (i + 1) * w + j + 1], [i * w + j, (i + 1) * w + j + 1, (i + 1) * w + j])]
    wood.add(P, N, UV, [(0, 0)] * len(P), C, F)
    def tube(pts, rads, k, light, dry=0.0, flex=None, phase=0.0, cone=0.0, soil=0.0, tall=None, point=False, mouth=None):
        p, n, uv, c, f = [], [], [], [], []; L = 0.0; u0 = r.uniform(0, .7); far = sum(np.linalg.norm(pts[i + 1] - pts[i]) for i in range(len(pts) - 1)); v0 = r.uniform(.03, max(.38 - .20 * far, .031))
        for i, q in enumerate(pts):
            d = mouth if i == 0 and mouth is not None else unit(pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]); e = unit(np.cross(d, UP + [.01, 0, 0])); g = np.cross(e, d); L += np.linalg.norm(q - pts[i - 1]) if i else 0; hi = tall[i] if tall else 1.0; dy = dry[i] if isinstance(dry, (list, tuple)) else dry
            taper = (rads[max(i - 1, 0)] - rads[min(i + 1, len(pts) - 1)]) / max(np.linalg.norm(pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]), 1e-6)
            for j in range(k + 1):
                a = 2 * math.pi * (j % k) / k + .3; co, si = math.cos(a), math.sin(a); lowd = hi if si < 0 else 1 + (hi - 1) * .35; o = unit(e * co + g * si / lowd); p.append(q + (e * co + g * si * lowd) * rads[i]); n.append(unit(o + d * taper)); m = v0 + min(L * .20, .35)
                uv.append((u0 + j / k * .25, m)); c.append([light[i] * (.70 + .30 * max(o[2], -.3)), dy, 0 if flex is None else flex[i], 1 - cone])
        for i in range(len(pts) - 1): bones.extend((pts[i] + (pts[i + 1] - pts[i]) * q, rads[i] + (rads[i + 1] - rads[i]) * q) for q in np.linspace(0, 1, 60))
        w = k + 1; f = [t for i in range(len(pts) - 1) for j in range(k) for t in ([i * w + j, (i + 1) * w + j + 1, i * w + j + 1], [i * w + j, (i + 1) * w + j, (i + 1) * w + j + 1])[:1 if point and i == len(pts) - 2 else 2]]
        wood.add(p, n, uv, [(phase, soil)] * len(p), c, f)
    def dead(o, d, l, rad, forks):                                  # ramo secco: nasce dal suo colletto, si torce, si biforca, finisce spezzato
        q = unit(np.cross(UP, d)); p1 = o + d * l * .5 + UP * r.uniform(-.02, .09) * l + q * r.uniform(-.06, .06) * l; p2 = o + d * l + q * r.uniform(-.24, .24) * l + UP * r.uniform(-.20, .05) * l
        tube([o - d * .045 - UP * rad * .5, o + d * rad * 1.6, p1, p2], [rad * 2.0, rad * 1.12, rad * .74, max(rad * .30, .006)], 5 if rad > .021 else 4, [.62, .80, .95, 1.0], [.0, .35, 1.0, 1.0], tall=[1.4, 1.1, 1, 1], mouth=unit(d * [1, 1, 0]))
        for k in range(forks):
            t = r.uniform(.30, .92); c = o + (p1 - o) * min(t * 2, 1) + (p2 - p1) * max(t * 2 - 1, 0); e = unit(d * .8 + q * (1 if k % 2 else -1) * r.uniform(.7, 1.1) + UP * r.uniform(-.35, .30)); l2 = l * r.uniform(.24, .46) * (1.15 - t * .6); tube([c, c + e * l2 * .55 + UP * .02 * l, c + e * l2 + q * r.uniform(-.05, .05) * l], [rad * .56, max(rad * .40, .006), .004], 3, [.88, 1.0, 1.0], 1.0)
    k = r.integers(6, 9); a0 = r.uniform(0, 6.28)
    for j in range(k):                                             # sotto la chioma: monconi e rami secchi, più lunghi salendo
        q = j / (k - 1); z = np.interp(q, [0, 1], [1.18, LOW + .14]) + r.uniform(-.07, .07); a = a0 + j * 2.399 + r.normal(0, .3); d = unit(np.array([math.cos(a), math.sin(a), r.uniform(-.12, .20)]))
        dead(axis(z) + d * thick(z) * .94, d, r.uniform(.12, .22) + .62 * q * r.uniform(.5, 1.0), .018 + .010 * q, int(round(3.4 * q * r.uniform(.5, 1.1))))
    # palchi: i rami scendono, si allargano e rialzano appena la punta
    lo, hi = LOW, H - .42; z, k = lo, 0; tiers = []
    while z < hi: tiers.append(z); z += (.60 - .30 * (z - lo) / (hi - lo)) * r.uniform(.92, 1.08)
    rprof = lambda z: WIDE * max(1 - (z - lo) / (H + .10 - lo), .06) ** .86 * (1 if z > lo + .1 else .90)
    rot = r.uniform(0, 6.28); wind = r.uniform(0, 6.28); tone = [.5]; fruit = []
    def card(line, up, L, light, flex0, flex1, phase, tent, kind, lift=0.0):
        """una fronda lungo la curva `line(b)`, b 0 = attacco, 1 = punta: lo stelo dipinto passa esattamente di li'"""
        rows, ws, *_ = LINES[kind]; k = len(ws); q = [(0, rows[0])] + [(s * w, t) for t, w in zip(rows[1:-1], ws) for s in (-1, 0, 1)] + [(0, rows[-1])]; m = 1 if r.random() < .5 else -1; P, NN = [], []
        for a, b in q:
            y = unit(line(b + .03) - line(b - .03)); n = up(b); n = unit(n - y * (n @ y)); x = np.cross(y, n); P.append(line(b) + x * a * L - UP * tent * abs(a) * (.4 + .6 * max(b, 0)) * L); NN.append(unit(n * (1 - lift) + UP * lift * 1.4 + x * a * 1.1))
        uv = [((kind % 2 + (m * a + X) / (2 * X)) / 4, (kind // 2 + (Y1 - b) / (Y1 - Y0)) / 2) for a, b in q]
        F = [[0, 2, 1], [0, 3, 2]] + [t for i in range(1, 3 * k - 3, 3) for t in ([i, i + 1, i + 4], [i, i + 4, i + 3], [i + 1, i + 2, i + 5], [i + 1, i + 5, i + 4])] + [[3 * k - 2, 3 * k - 1, 3 * k + 1], [3 * k - 1, 3 * k, 3 * k + 1]]
        fl = [flex0 + (flex1 - flex0) * max(b, 0) for a, b in q]; cards.append((line(0), len(bones))); bones.extend((line(b), .007) for b in np.linspace(.03, .97, 60))      # anche lo stelo dipinto e' legno: ci nascono i rametti piu' in fuori
        leaf.add(P, NN, uv, [(phase, 0)] * len(q), [[light, tone[0], f, (1 if a == 0 else 0) * math.sin(math.pi * min(max(b, .04), .96))] for f, (a, b) in zip(fl, q)], F)       # a = colmo: qui la neve gonfia il ramo
    def ray(o, y, n, L, droop):                                    # fronda dritta che appena si piega: cima e ciuffi
        y = unit(y); n = unit(n - y * (n @ y)); return (lambda b: o + (y * b + n * .05 * math.sin(math.pi * min(max(b, 0), 1)) - UP * droop * max(b, 0) ** 2) * L), (lambda b: n), L
    for i, z in enumerate(tiers):
        R = rprof(z); u = (z - lo) / (hi - lo); n = int(round(np.interp(u, [0, .5, 1], [7, 6, 4]))); rot += 2.4 + r.normal(0, .2)
        for j in range(n):
            a = rot + 2 * math.pi * j / n + r.normal(0, .17); lost = i < len(tiers) - 3 and r.random() < .09; tone[0] = float(np.clip(r.normal(.5, .24), 0, 1)); zz = z + r.normal(0, .07); d = np.array([math.cos(a), math.sin(a), 0]); south = max(-d[1], 0) ** 1.5 * (1 - u)
            if i == 0 and south > .55: continue
            len_ = R * r.uniform(.74, 1.16) * (1 - .36 * south) * (1 - .15 * max(math.cos(a - wind), 0)); zz += .16 * south; o = axis(zz) + d * thick(zz) * .82; ph_ = r.random(); kind = int(r.choice(4, p=[.36, .34, .18, .12] if u > .12 else [.28, .26, .14, .32]))
            if lost: dead(o, unit(d + UP * r.uniform(-.1, .25)), len_ * r.uniform(.30, .55), .020, 3); continue
            e0 = np.interp(u, [0, .5, .85, 1], [.02, .12, .42, .75]) + r.normal(0, .05); g = np.interp(u, [0, .5, 1], [.50, .42, .22]); c = np.interp(u, [0, 1], [.20, .06])
            rise = .050; path = lambda s: o + d * len_ * s + UP * len_ * (e0 * s - g * s ** 2 + c * s ** 3 + rise * (1 - math.exp(-s / .075))); tan = lambda s: unit(d + UP * (e0 - 2 * g * s + 3 * c * s ** 2 + rise / .075 * math.exp(-s / .075)))
            side = np.cross(UP, d); s0 = .24 if len_ > .7 else .0; back = d[1] > .38; long = len_ > .95
            rb = .012 + .011 * min(len_, 1.8); s_ = min(.055 / len_, .14); rad = lambda s: float(np.interp(s, [0, .30, .50, .70], [rb * 1.08, rb * .80, rb * .46, .003]))
            knots = [s_, .16 if back and long else .24, .42, .70] if long else [s_, .24, .68]; at = lambda s: np.array([np.interp(s, [0] + knots, [path(q)[i] for q in [0] + knots]) for i in range(3)]) if len_ > .30 else path(s)        # il legno vero e' spezzato: i rametti nascono da questo
            if len_ > .30: tube([path(0) - d * thick(zz) * .22 - UP * rb * .7] + [path(q) for q in knots], [rb * 2.0 + .008] + [rad(q) for q in knots], 5 if len_ > 1.2 and not back else 4, [.50, .62, .64, .64, .62, .60][:len(knots) + 1], 0, [0] + knots, ph_, tall=[1.45, 1.12, 1, 1, 1, 1][:len(knots) + 1], point=True, mouth=d)
            def along(sa, sb, over=0.0):                           # sull'asse del ramo: prima il legno la attraversa, poi affonda fra gli aghi
                s = lambda b: sa + (sb - sa) * b; hide = lambda q: float(np.interp(q, [.36, .56], [0, 1])) * (rad(q) + .012); L = sum(np.linalg.norm(path(s((k + 1) / 8)) - path(s(k / 8))) for k in range(8))
                real = lambda q: path(q) + (at(q) - path(q)) * float(np.interp(q, [sa + .08, sa + .24], [1, 0])); return (lambda b: real(s(b)) + UP * (hide(s(b)) + over * min(max(b, 0) / .25, 1))), (lambda b: UP - tan(s(b)) * tan(s(b))[2]), L
            def beside(s1, sg, L):                                 # rametto di lato: esce largo dal legno, poi si piega in avanti e pende
                t = tan(s1); y0 = unit(t * math.cos(1.06) + side * sg * math.sin(1.06)); y1 = unit(t * math.cos(.70) + side * sg * math.sin(.70) - UP * r.uniform(.30, .52)); p0 = at(s1); p1 = p0 + y0 * L * .46; p2 = p1 + y1 * L * .56
                return (lambda b: p0 * (1 - b) ** 2 + p1 * 2 * b * (1 - b) + p2 * b * b), (lambda b: UP + side * sg * .30), L
            wide_ = int(r.integers(2))
            if long and back: card(*along(.16, 1.04), .96, .16, 1.0, ph_, .40, wide_)
            elif long: card(*along(s0, .86), .92, s0, .86, ph_, .36, wide_); card(*along(.44, 1.04, .018), 1.0, .44, 1.0, ph_, .36, 1 - wide_)
            else: card(*along(s0, 1.02), 1.0, s0, 1.0, ph_, .34, int(r.integers(4)))
            m = (3 if back else 6) if long else 3 if len_ > .5 and not back else 0
            for q in range(m):
                s1 = (.20 + .095 * q if m == 6 else .30 + .15 * q) + r.uniform(-.02, .02); card(*beside(s1, 1 if (q + j) % 2 else -1, len_ * (.62 - .46 * s1) * r.uniform(.84, 1.14)), .94, s1, min(s1 + .5, 1), ph_, .34, 2 if r.random() < .6 else 3)
            if .42 < u < .93 and d[1] < .35 and len_ > .4: fruit.append((path(.86) + side * r.choice([-1, 1]) * len_ * .10, ph_))
    for z in np.arange(lo + .46 * (hi - lo), H - .5, .20):
        a = -math.pi / 2 + r.uniform(-.95, .95); d = np.array([math.cos(a), math.sin(a), 0]); L = rprof(z) * r.uniform(.42, .60) + .10; tone[0] = float(np.clip(r.normal(.42, .2), 0, 1)); y = unit(d + UP * r.uniform(-.05, .30)); card(*ray(axis(z) + d * .015, y, UP - y * y[2], L, .16), .90, .1, .7, r.random(), .34, int(r.integers(4)))
    tone[0] = .7
    for zt, nt, up, lt in ((H - .62, 5, .45, .44), (H - .40, 5, .85, .34), (H - .22, 4, 1.7, .25)):    # tre corone sempre più dritte e il getto
        for j in range(nt):
            a = rot + zt * 9 + j * 2 * math.pi / nt + r.normal(0, .15); d = np.array([math.cos(a), math.sin(a), 0]); card(*ray(axis(zt) + d * .012, d + UP * up, UP - d * up, lt * r.uniform(.82, 1.18), .06), 1.0, .2, .5, .3, .28, int(r.integers(4)), .45)
    for k in range(2): a = rot + k * math.pi / 2; card(*ray(axis(H - .16), UP + np.array([.04, -.10, 0]), np.array([math.cos(a), math.sin(a), .3]), .30, .0), 1.0, .3, .5, .3, .10, 2, .75)
    for k in r.permutation(len(fruit))[:CONES.get(seed, 0)]:         # pigne appese alle punte dei rami alti
        p, ph_ = fruit[k]
        for q in range(r.integers(1, 4)): c = p + np.append(r.normal(0, .05, 2), 0); l = r.uniform(.11, .15); tube([c, c - UP * l * .24, c - UP * l * .62, c - UP * l], [.007, .021, .019, .002], 4, [.8, 1.0, 1.0, .9], 0, [.8] * 4, ph_, 1.0, point=True)
    litter(wood)
    # interno scuro per ogni palco: chiude i buchi vicino al tronco
    for i, z in enumerate(tiers if SKIRT else []):
        R = rprof(z) * SKIRT; o = axis(z); m = 7; p, n, uv, c = [], [], [], []; q0 = r.uniform(0, 1)
        for ring, (rr, dz) in enumerate(((.05, .20), (R, -.02 - R * .20))):
            for j in range(m + 1):
                a = 2 * math.pi * (j % m) / m + i; jit = 1 + .16 * math.sin(5 * a + i) * ring; d = np.array([math.cos(a), math.sin(a), 0]); p.append(o + d * rr * jit + UP * dz); n.append(d * .7 + UP); uv.append((q0 % .55 + .4 * j / m, (1010 - 225 * ring) / 1024 if ring == 0 else 785 / 1024)); c.append([.62 if ring else .4, 0, .15 * ring, 1])
        leaf.add(p, n, uv, [(.5, 0)] * len(p), c, [t for j in range(m) for t in ([j, m + 1 + j, m + 2 + j], [j, m + 2 + j, j + 1])])
    look = np.array([0, -.643, .766]); P = np.array(leaf.p); leaf.f.sort(key=lambda t: -float(P[t].mean(0) @ look))      # davanti per prime
    B, R_ = np.array([q[0] for q in bones]), np.array([q[1] for q in bones]); off = [float(min((np.linalg.norm(B[:c[1]] - c[0], axis=1) - R_[:c[1]]).min(), (np.linalg.norm(B[c[1] + 60:] - c[0], axis=1) - R_[c[1] + 60:]).min() if c[1] + 60 < len(B) else 9)) for c in cards]      # ogni attacco contro tutto il legno tranne il proprio stelo
    if max(off) >= .006: print("  staccate:", [(np.round(c[0], 2).tolist(), round(o * 1000)) for c, o in zip(cards, off) if o >= .006][:12])
    print("ATTACCO", "ok" if max(off) < .006 else "SBAGLIATO", len(cards), "fronde, la peggiore a", round(max(off) * 1000, 1), "mm dal legno,", sum(q >= .006 for q in off), "staccate")
    return leaf, wood, cards, axis, rprof, tiers, H

def sky(leaf, wood, pts, nrm, rays=40, seed=1):
    """quanta luce del cielo coperto arriva a ogni punto: raggi verso l'alto contro le carte (piene per due terzi)"""
    P = np.array(leaf.p); T = P[np.array(leaf.f)]; a, e1, e2 = T[:, 0], T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]; r = np.random.default_rng(seed); out = np.zeros(len(pts)); W = 0
    for k in range(rays):
        z = math.sqrt((k + .5) / rays) * .93 + .07; t = k * 2.399963; q = math.sqrt(max(1 - z * z, 0)); d = np.array([q * math.cos(t), q * math.sin(t), z]); h = np.cross(d, e2); det = (e1 * h).sum(1); inv = 1 / np.where(np.abs(det) < 1e-9, 1e-9, det); through = np.ones(len(pts))
        for i0 in range(0, len(pts), 256):
            o = pts[i0:i0 + 256] + nrm[i0:i0 + 256] * .02 + d * .05; s = o[:, None] - a[None]; u = (s * h).sum(2) * inv; qv = np.cross(s, e1[None]); v = (qv * d).sum(2) * inv; w = (qv * e2[None]).sum(2) * inv
            hit = ((u > 0) & (v > 0) & (u + v < 1) & (w > 0) & (w < 2.2)).sum(1); through[i0:i0 + 256] = .42 ** hit
        out += through; W += 1
    return out / W

def glb(path, parts):
    """parts: [(nome, Mesh)], il nome è quello del materiale. Z in su -> Y in su"""
    B = bytearray(); views, acc, prim = [], [], []
    def put(a, ctype, kind, target=None, mm=False):
        while len(B) % 4: B.append(0)
        views.append(dict(buffer=0, byteOffset=len(B), byteLength=a.nbytes, **({"target": target} if target else {}))); B.extend(a.tobytes()); acc.append(dict(bufferView=len(views) - 1, componentType=ctype, count=len(a), type=kind, **(dict(min=a.min(0).tolist(), max=a.max(0).tolist()) if mm else {}))); return len(acc) - 1
    turn = lambda v: np.array(v)[:, [0, 2, 1]] * [1, 1, -1]
    for k, (name, m) in enumerate(parts):
        P, N, F = np.array(m.p), np.array(m.n), np.array(m.f)                       # nessuna faccia guarda dalla parte sbagliata: sparirebbe (cull_back)
        back = (np.cross(P[F[:, 1]] - P[F[:, 0]], P[F[:, 2]] - P[F[:, 0]]) * N[F].sum(1)).sum(1) < 0; F[back] = F[back][:, [0, 2, 1]]; m.f = F
        prim.append(dict(attributes=dict(POSITION=put(turn(m.p).astype("<f4"), 5126, "VEC3", 34962, True), NORMAL=put(turn(m.n).astype("<f4"), 5126, "VEC3", 34962), TEXCOORD_0=put(np.array(m.uv, "<f4"), 5126, "VEC2", 34962), TEXCOORD_1=put(np.array(m.uv2, "<f4"), 5126, "VEC2", 34962), COLOR_0=put(np.clip(np.array(m.c), 0, 1).astype("<f4"), 5126, "VEC4", 34962)), indices=put(np.array(m.f, "<u4").ravel(), 5125, "SCALAR", 34963), material=k))
    while len(B) % 4: B.append(0)
    J = dict(asset=dict(version="2.0"), scene=0, scenes=[dict(nodes=[0])], nodes=[dict(mesh=0, name="TreeFir")], meshes=[dict(primitives=prim)], materials=[dict(name=name) for name, _ in parts], buffers=[dict(byteLength=len(B))], bufferViews=views, accessors=acc)
    j = json.dumps(J).encode(); j += b" " * (-len(j) % 4)
    open(path, "wb").write(struct.pack("<III", 0x46546C67, 2, 28 + len(j) + len(B)) + struct.pack("<II", len(j), 0x4E4F534A) + j + struct.pack("<II", len(B), 0x004E4942) + bytes(B))

def litter(m):
    """tre pigne a terra, uguali per tutti gli abeti e per il ceppo: quando l'albero cade restano li'"""
    r = np.random.default_rng(21)
    for a0, q in ((-2.35, .62), (-.95, .88), (-1.75, 1.02)):
        a = a0 + r.uniform(-.1, .1); c = np.array([math.cos(a) * q, math.sin(a) * q, .022]); a = r.uniform(0, 6.28); d = np.array([math.cos(a), math.sin(a), 0]); e = np.array([-d[1], d[0], 0]); l = r.uniform(.11, .15); P, N, UV, C = [], [], [], []; u0 = r.uniform(0, .7)
        for t, w, li in ((0, .008, .72), (.24, .023, .92), (.62, .020, .92), (1, .002, .8)):
            for j in range(5): o = e * math.cos(j * math.pi / 2 + .3) + UP * math.sin(j * math.pi / 2 + .3); P.append(c + d * l * t + o * w); N.append(o); UV.append((u0 + j / 4 * .25, .05 + .06 * t)); C.append([li * (.70 + .30 * max(o[2], -.3)), 0, 0, 0])
        F = [t for i in range(3) for j in range(4) for t in ([i * 5 + j, i * 5 + j + 1, (i + 1) * 5 + j + 1], [i * 5 + j, (i + 1) * 5 + j + 1, (i + 1) * 5 + j])]; T = np.array(P)[np.array(F)]
        if (np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]) * np.array(N)[np.array(F)].mean(1)).sum() < 0: F = [t[::-1] for t in F]
        m.add(P, N, UV, [(0, 1.0)] * len(P), C, F)

def piece(part, foot=False):
    """ceppo (piede vero fin sotto la tacca + cima strappata) o fondo del troncone, con lo stesso materiale dell'albero"""
    m = Mesh()
    if foot:
        P, N, UV, G, F = trunk.mesh(top=.69, fine=7); P = P.tolist(); m.add(P, N, UV, [(1 if p[2] > .6 else 0, g) for p, g in zip(P, G)], [[np.interp(p[2], [-.1, .0, .10, .40, 1.1], [1.0, .92, .74, .96, .92]), 0, 0, 1] for p in P], F); litter(m)
    m.add(part.p, part.n, part.uv, [(k, s) for k, s in zip(part.kind, part.soil)], [[min(l, 1), 0, 0, 1] for l in part.light], part.f); return m

if __name__ == "__main__":
    cut.paint_cut().save(D + "/cut.png")
    for name, m in (("stump", piece(cut.top(), True)), ("butt", piece(cut.butt()))): glb(f"{D}/tree_fir_{name}.glb", [("legno", m)]); print(name.upper(), "tris", len(m.f), "quota", round(min(p[2] for p in m.p), 2), round(max(p[2] for p in m.p), 2))
    atlas.save(D + "/fronds.png")
    for seed in SEEDS:
        leaf, wood, cards, axis, rprof, tiers, H = grow(seed); P = np.array(leaf.p); N = np.array(leaf.n)
        S = sky(leaf, wood, P, N); S = np.clip((S - .12) / .62, 0, 1); C = np.array(leaf.c); C[:, 0] = np.clip(C[:, 0] * (.30 + .70 * S ** .8), 0, 1); leaf.c = C.tolist()
        out_ = []                                                 # normali: metà della carta, metà della chioma verso fuori
        for p, n in zip(P, N):
            o = axis(p[2]); d = p - o; d[2] = 0; out_.append(unit(n * .62 + unit(unit(d) * .8 + UP * .45) * .50 + UP * .10))
        leaf.n = out_
        glb(f"{D}/tree_fir_{chr(96 + seed)}.glb", [("fronde", leaf), ("legno", wood)]); A_ = np.concatenate([P, np.array(wood.p)])
        W_, NW = np.array(wood.p), np.array(wood.n); FW = np.array(wood.f); T = W_[FW]; bad = int(((np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]) * NW[FW].mean(1)).sum(1) < -1e-9).sum())
        if bad > 20: print("ATTENZIONE: facce del legno girate al rovescio", bad)
        print(f"ABETE {seed}: tris {len(leaf.f)} + {len(wood.f)} = {len(leaf.f) + len(wood.f)}, carte {len(cards)}, palchi {len(tiers)}, misura {np.ptp(A_, axis=0).round(2)}, luce {C[:, 0].min():.2f}-{C[:, 0].max():.2f}")
