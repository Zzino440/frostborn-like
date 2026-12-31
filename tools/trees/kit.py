"""Pezzi comuni degli alberi da script: maglia, tronco, rami, fronde lungo una curva, luce del cielo cotta nei vertici, .glb.
Colore dei vertici, fronde: r = luce, g = tono, b = quanto flette (0 tronco, 1 punta), a = colmo della neve; UV2.x = fase del ramo.
Legno: r = luce, g = legno secco, b = quanto flette, a = 0 pigna, da .2 a 1 il raggio del ramo fino a 32 mm; UV2 = fase, peso del suolo."""
import itertools, json, math, struct
import numpy as np
unit = lambda v: v / max(np.linalg.norm(v), 1e-9)
UP = np.array([0, 0, 1.0]); X, Y0, Y1 = .33, -.04, 1.05; CW, CH = 512, 768      # una cella dell'atlante delle fronde: che cosa inquadra, in pixel

def outline(a, cut):
    """contorno stretto di una fronda: righe alle quote `cut` e mezza larghezza a ognuna, la carta piu' piccola che la contiene"""
    ys, xs = np.nonzero(a > .5); y = Y1 - (ys + .5) / CH * (Y1 - Y0); x = np.abs((xs + .5) / CW * 2 * X - X); rows = [Y0, *cut, float(y.max()) + .01]; best = None
    for w in itertools.product(np.arange(.06, .335, .015), repeat=len(cut)):
        q = [.03, *w, .015]; area = sum((q[i] + q[i + 1]) * (rows[i + 1] - rows[i]) for i in range(len(rows) - 1))
        if best and area >= best[0]: continue
        if (x > np.interp(y, rows, q)).mean() < .014: best = (area, w)
    return rows, [float(q) for q in best[1]], best[0], float((a > .5).mean() * 2 * X * (Y1 - Y0))
def lines(cells, cuts):
    """il contorno delle quattro celle, asciutte e con la neve insieme"""
    cell = lambda i, snow: cells[i // 2 * CH:i // 2 * CH + CH, (i % 2 + 2 * snow) * CW:(i % 2 + 2 * snow + 1) * CW, 3]
    out = [outline(np.maximum(cell(i, 0), (cell(i, 1) > .12) * 1.0), cuts[i]) for i in range(4)]; print("CONTORNO", [("carta", round(l[2], 3), "piena", round(l[3], 3)) for l in out]); return out

class Mesh:
    def __init__(s): s.p, s.n, s.uv, s.uv2, s.c, s.f = [], [], [], [], [], []
    def add(s, p, n, uv, uv2, c, faces):
        b = len(s.p); s.p += [np.asarray(q, float) for q in p]; s.n += [unit(np.asarray(q, float)) for q in n]; s.uv += list(uv); s.uv2 += list(uv2); s.c += [list(q) for q in c]; s.f += [[b + i for i in t] for t in faces]

class Tree:
    """un albero che cresce; `bones` = dove c'e' legno (punto, raggio): serve a controllare che ogni fronda nasca da li'"""
    def __init__(s, r, lines=(), tone=.5): s.r, s.lines, s.tone = r, lines, tone; s.leaf, s.wood = Mesh(), Mesh(); s.bones, s.cards = [], []
    def trunk(s, foot, axis, thick, H, foot_light, light, band=(.010, .36), end=.985):
        """piede scolpito con le radici, poi il fusto sottile: riparte dall'ultimo anello, stesse colonne, niente giunta. Un anello al metro: li' la corteccia si specchia"""
        s.bones += [(axis(z), max(thick(z), .010)) for z in np.arange(0, H, .01)]; P, N, UV, G, F = foot.mesh(); C = []; P = P.tolist()
        for i, p in enumerate(P): z = p[2]; P[i] = [*(np.array(p[:2]) + axis(max(z, 0))[:2]), z]; C.append([foot_light(z), 0, 0, 1])
        s.wood.add(P, N, UV, [(0, g) for g in G], C, F); top = foot.top
        w = 13; P0, N0, U0 = np.array(P[-w:]), np.array(N[-w:]), [q[0] for q in UV[-w:]]; zs = [top + q for q in range(int(H * end - top - .25) + 1)] + [H * end]; P, N, UV, C = [], [], [], []
        for i, z in enumerate(zs):
            o = axis(z); q = (z - top) % 2; q = q if q < 1 else 2 - q
            for j in range(w):
                d = P0[j] - axis(top); d[2] = 0; d = unit(d); P.append(P0[j] if i == 0 else o + d * max(thick(z), .010)); N.append(N0[j] if i == 0 else d); UV.append((U0[j], band[0] + band[1] * q)); C.append([light(z), 0, 0, 1])
        F = [t for i in range(len(zs) - 1) for j in range(w - 1) for t in ([i * w + j, i * w + j + 1, (i + 1) * w + j + 1], [i * w + j, (i + 1) * w + j + 1, (i + 1) * w + j])]
        s.wood.add(P, N, UV, [(0, 0)] * len(P), C, F)
    def tube(s, pts, rads, k, light, dry=0.0, flex=None, phase=0.0, cone=0.0, soil=0.0, tall=None, point=False, mouth=None, band=(.03, .38, .20)):
        """un ramo di `k` lati lungo `pts`. `tall` = piu' alto che largo (l'attacco), `mouth` = verso del primo anello, `band` = da che riga a che riga della corteccia, e quante al metro"""
        r = s.r; p, n, uv, c, f = [], [], [], [], []; L = 0.0; u0 = r.uniform(0, .7); far = sum(np.linalg.norm(pts[i + 1] - pts[i]) for i in range(len(pts) - 1)); v0 = r.uniform(band[0], max(band[1] - band[2] * far, band[0] + .001))
        for i, q in enumerate(pts):
            d = mouth if i == 0 and mouth is not None else unit(pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]); e = unit(np.cross(d, UP + [.01, 0, 0])); g = np.cross(e, d); L += np.linalg.norm(q - pts[i - 1]) if i else 0; hi = tall[i] if tall else 1.0; dy = dry[i] if isinstance(dry, (list, tuple)) else dry
            taper = (rads[max(i - 1, 0)] - rads[min(i + 1, len(pts) - 1)]) / max(np.linalg.norm(pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]), 1e-6)
            for j in range(k + 1):
                a = 2 * math.pi * (j % k) / k + .3; co, si = math.cos(a), math.sin(a); lowd = hi if si < 0 else 1 + (hi - 1) * .35; o = unit(e * co + g * si / lowd); p.append(q + (e * co + g * si * lowd) * rads[i]); n.append(unit(o + d * taper)); m = v0 + min(L * band[2], band[1] - band[0])
                uv.append((u0 + j / k * .25, m)); c.append([light[i] * (.70 + .30 * max(o[2], -.3)), dy, 0 if flex is None else flex[i], 0 if cone else .2 + .8 * min(rads[i] / .032, 1)])
        for i in range(len(pts) - 1): s.bones.extend((pts[i] + (pts[i + 1] - pts[i]) * q, rads[i] + (rads[i + 1] - rads[i]) * q) for q in np.linspace(0, 1, 60))
        w = k + 1; f = [t for i in range(len(pts) - 1) for j in range(k) for t in ([i * w + j, (i + 1) * w + j + 1, i * w + j + 1], [i * w + j, (i + 1) * w + j, (i + 1) * w + j + 1])[:1 if point and i == len(pts) - 2 else 2]]
        s.wood.add(p, n, uv, [(phase, soil)] * len(p), c, f)
    def dead(s, o, d, l, rad, forks):
        """ramo secco: nasce dal suo colletto, si torce, si biforca, finisce spezzato"""
        r = s.r; q = unit(np.cross(UP, d)); p1 = o + d * l * .5 + UP * r.uniform(-.02, .09) * l + q * r.uniform(-.06, .06) * l; p2 = o + d * l + q * r.uniform(-.24, .24) * l + UP * r.uniform(-.20, .05) * l
        s.tube([o - d * .045 - UP * rad * .5, o + d * rad * 1.6, p1, p2], [rad * 2.0, rad * 1.12, rad * .74, max(rad * .30, .006)], 5 if rad > .021 else 4, [.62, .80, .95, 1.0], [.0, .35, 1.0, 1.0], tall=[1.4, 1.1, 1, 1], mouth=unit(d * [1, 1, 0]))
        for k in range(forks):
            t = r.uniform(.30, .92); c = o + (p1 - o) * min(t * 2, 1) + (p2 - p1) * max(t * 2 - 1, 0); e = unit(d * .8 + q * (1 if k % 2 else -1) * r.uniform(.7, 1.1) + UP * r.uniform(-.35, .30)); l2 = l * r.uniform(.24, .46) * (1.15 - t * .6); s.tube([c, c + e * l2 * .55 + UP * .02 * l, c + e * l2 + q * r.uniform(-.05, .05) * l], [rad * .56, max(rad * .40, .006), .004], 3, [.88, 1.0, 1.0], 1.0)
    def card(s, line, up, L, light, flex0, flex1, phase, tent, kind, lift=0.0):
        """una fronda lungo la curva `line(b)`, b 0 = attacco, 1 = punta: lo stelo dipinto passa esattamente di li'"""
        r = s.r; rows, ws, *_ = s.lines[kind]; k = len(ws); q = [(0, rows[0])] + [(g * w, t) for t, w in zip(rows[1:-1], ws) for g in (-1, 0, 1)] + [(0, rows[-1])]; m = 1 if r.random() < .5 else -1; P, NN = [], []
        for a, b in q:
            y = unit(line(b + .03) - line(b - .03)); n = up(b); n = unit(n - y * (n @ y)); x = np.cross(y, n); P.append(line(b) + x * a * L - UP * tent * abs(a) * (.4 + .6 * max(b, 0)) * L); NN.append(unit(n * (1 - lift) + UP * lift * 1.4 + x * a * 1.1))
        uv = [((kind % 2 + (m * a + X) / (2 * X)) / 4, (kind // 2 + (Y1 - b) / (Y1 - Y0)) / 2) for a, b in q]
        F = [[0, 2, 1], [0, 3, 2]] + [t for i in range(1, 3 * k - 3, 3) for t in ([i, i + 1, i + 4], [i, i + 4, i + 3], [i + 1, i + 2, i + 5], [i + 1, i + 5, i + 4])] + [[3 * k - 2, 3 * k - 1, 3 * k + 1], [3 * k - 1, 3 * k, 3 * k + 1]]
        fl = [flex0 + (flex1 - flex0) * max(b, 0) for a, b in q]; s.cards.append((line(0), len(s.bones))); s.bones.extend((line(b), .007) for b in np.linspace(.03, .97, 60))      # anche lo stelo dipinto e' legno: ci nascono i rametti piu' in fuori
        s.leaf.add(P, NN, uv, [(phase, 0)] * len(q), [[light, s.tone, f, (1 if a == 0 else 0) * math.sin(math.pi * min(max(b, .04), .96))] for f, (a, b) in zip(fl, q)], F)       # a = colmo: qui la neve gonfia il ramo
    def check(s):
        """ogni attacco contro tutto il legno tranne il proprio stelo: meno di 6 mm"""
        B, R = np.array([q[0] for q in s.bones]), np.array([q[1] for q in s.bones]); off = [float(min((np.linalg.norm(B[:n] - o, axis=1) - R[:n]).min(), (np.linalg.norm(B[n + 60:] - o, axis=1) - R[n + 60:]).min() if n + 60 < len(B) else 9)) for o, n in s.cards]
        if max(off) >= .006: print("  staccate:", [(np.round(o, 2).tolist(), round(q * 1000)) for (o, _), q in zip(s.cards, off) if q >= .006][:12])
        print("ATTACCO", "ok" if max(off) < .006 else "SBAGLIATO", len(s.cards), "fronde, la peggiore a", round(max(off) * 1000, 1), "mm dal legno,", sum(q >= .006 for q in off), "staccate")

def ray(o, y, n, L, droop):
    """fronda dritta che appena si piega: cima e ciuffi"""
    y = unit(y); n = unit(n - y * (n @ y)); return (lambda b: o + (y * b + n * .05 * math.sin(math.pi * min(max(b, 0), 1)) - UP * droop * max(b, 0) ** 2) * L), (lambda b: n), L

def sky(leaf, pts, nrm, rays=40, reach=2.2, shut=.42):
    """quanta luce del cielo coperto arriva a ogni punto: raggi verso l'alto contro le carte (piene per due terzi)"""
    P = np.array(leaf.p); T = P[np.array(leaf.f)]; a, e1, e2 = T[:, 0], T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]; out = np.zeros(len(pts)); W = 0
    for k in range(rays):
        z = math.sqrt((k + .5) / rays) * .93 + .07; t = k * 2.399963; q = math.sqrt(max(1 - z * z, 0)); d = np.array([q * math.cos(t), q * math.sin(t), z]); h = np.cross(d, e2); det = (e1 * h).sum(1); inv = 1 / np.where(np.abs(det) < 1e-9, 1e-9, det); through = np.ones(len(pts))
        for i0 in range(0, len(pts), 256):
            o = pts[i0:i0 + 256] + nrm[i0:i0 + 256] * .02 + d * .05; s = o[:, None] - a[None]; u = (s * h).sum(2) * inv; qv = np.cross(s, e1[None]); v = (qv * d).sum(2) * inv; w = (qv * e2[None]).sum(2) * inv
            hit = ((u > 0) & (v > 0) & (u + v < 1) & (w > 0) & (w < reach)).sum(1); through[i0:i0 + 256] = shut ** hit
        out += through; W += 1
    return out / W

def glb(path, parts, name):
    """parts: [(nome, Mesh)], il nome è quello del materiale; `name` = il nodo. Z in su -> Y in su"""
    B = bytearray(); views, acc, prim = [], [], []
    def put(a, ctype, kind, target=None, mm=False):
        while len(B) % 4: B.append(0)
        views.append(dict(buffer=0, byteOffset=len(B), byteLength=a.nbytes, **({"target": target} if target else {}))); B.extend(a.tobytes()); acc.append(dict(bufferView=len(views) - 1, componentType=ctype, count=len(a), type=kind, **(dict(min=a.min(0).tolist(), max=a.max(0).tolist()) if mm else {}))); return len(acc) - 1
    turn = lambda v: np.array(v)[:, [0, 2, 1]] * [1, 1, -1]
    for k, (_, m) in enumerate(parts):
        P, N, F = np.array(m.p), np.array(m.n), np.array(m.f)                       # nessuna faccia guarda dalla parte sbagliata: sparirebbe (cull_back)
        back = (np.cross(P[F[:, 1]] - P[F[:, 0]], P[F[:, 2]] - P[F[:, 0]]) * N[F].sum(1)).sum(1) < 0; F[back] = F[back][:, [0, 2, 1]]; m.f = F
        prim.append(dict(attributes=dict(POSITION=put(turn(m.p).astype("<f4"), 5126, "VEC3", 34962, True), NORMAL=put(turn(m.n).astype("<f4"), 5126, "VEC3", 34962), TEXCOORD_0=put(np.array(m.uv, "<f4"), 5126, "VEC2", 34962), TEXCOORD_1=put(np.array(m.uv2, "<f4"), 5126, "VEC2", 34962), COLOR_0=put(np.clip(np.array(m.c), 0, 1).astype("<f4"), 5126, "VEC4", 34962)), indices=put(np.array(m.f, "<u4").ravel(), 5125, "SCALAR", 34963), material=k))
    while len(B) % 4: B.append(0)
    J = dict(asset=dict(version="2.0"), scene=0, scenes=[dict(nodes=[0])], nodes=[dict(mesh=0, name=name)], meshes=[dict(primitives=prim)], materials=[dict(name=n) for n, _ in parts], buffers=[dict(byteLength=len(B))], bufferViews=views, accessors=acc)
    j = json.dumps(J).encode(); j += b" " * (-len(j) % 4)
    open(path, "wb").write(struct.pack("<III", 0x46546C67, 2, 28 + len(j) + len(B)) + struct.pack("<II", len(j), 0x4E4F534A) + j + struct.pack("<II", len(B), 0x004E4942) + bytes(B))

def cones(m, spots=((-2.35, .62), (-.95, .88), (-1.75, 1.02)), seed=21):
    """pigne a terra (angolo, metri), uguali per l'albero e per il suo ceppo: quando l'albero cade restano li'"""
    r = np.random.default_rng(seed)
    for a0, q in spots:
        a = a0 + r.uniform(-.1, .1); c = np.array([math.cos(a) * q, math.sin(a) * q, .022]); a = r.uniform(0, 6.28); d = np.array([math.cos(a), math.sin(a), 0]); e = np.array([-d[1], d[0], 0]); l = r.uniform(.11, .15); P, N, UV, C = [], [], [], []; u0 = r.uniform(0, .7)
        for t, w, li in ((0, .008, .72), (.24, .023, .92), (.62, .020, .92), (1, .002, .8)):
            for j in range(5): o = e * math.cos(j * math.pi / 2 + .3) + UP * math.sin(j * math.pi / 2 + .3); P.append(c + d * l * t + o * w); N.append(o); UV.append((u0 + j / 4 * .25, .05 + .06 * t)); C.append([li * (.70 + .30 * max(o[2], -.3)), 0, 0, 0])
        F = [t for i in range(3) for j in range(4) for t in ([i * 5 + j, i * 5 + j + 1, (i + 1) * 5 + j + 1], [i * 5 + j, (i + 1) * 5 + j + 1, (i + 1) * 5 + j])]; T = np.array(P)[np.array(F)]
        if (np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]) * np.array(N)[np.array(F)].mean(1)).sum() < 0: F = [t[::-1] for t in F]
        m.add(P, N, UV, [(0, 1.0)] * len(P), C, F)

FOOT_LIGHT = lambda z: np.interp(z, [-.1, .0, .10, .40, 1.1, 1.95], [1.0, .92, .74, .96, .92, .70])
def piece(part, foot=None, litter=None):
    """ceppo (piede vero fin sotto la tacca + cima strappata) o fondo del troncone, con lo stesso materiale dell'albero"""
    m = Mesh()
    if foot:
        P, N, UV, G, F = foot.mesh(top=.69, fine=7); P = P.tolist(); m.add(P, N, UV, [(1 if p[2] > .6 else 0, g) for p, g in zip(P, G)], [[np.interp(p[2], [-.1, .0, .10, .40, 1.1], [1.0, .92, .74, .96, .92]), 0, 0, 1] for p in P], F)
        if litter: litter(m)
    m.add(part.p, part.n, part.uv, [(k, q) for k, q in zip(part.kind, part.soil)], [[min(l, 1), 0, 0, 1] for l in part.light], part.f); return m
