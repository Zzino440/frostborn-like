"""Fronda d'abete: rametto di aghi veri dipinto dall'alto, asciutto e carico di neve. Scrive l'atlante delle fronde.
  python frond.py <cartella>
Le altre specie usano la stessa tela: Cell() → tri() per ogni triangolo → done(), snow() per la neve, atlas() per scrivere le quattro celle."""
import math, os, sys
import numpy as np
from PIL import Image, ImageDraw
unit = lambda v: v / max(np.linalg.norm(v), 1e-9)
UP = np.array([0, 0, 1.0])
CW, CH, X, Y0, Y1 = 512, 768, .33, -.04, 1.05          # cella e che cosa inquadra
rgb = lambda s: np.array([int(s[i:i + 2], 16) for i in (0, 2, 4)], float) / 255
def bend(p): return np.array([p[0], p[1], p[2] - .30 * abs(p[0]) - .06 * p[1] ** 2])

KINDS = [(3, 21, .42, 1.0), (11, 20, .41, 1.0), (23, 22, .30, .9), (31, 19, .32, .8)]      # seme, getti per lato, quanto sporgono, quanti rametti secondari; i primi due per l'asse del ramo, gli altri, stretti, per i rametti di lato
def sprig(seed):
    _, N1, OUT, SUB = next(k for k in KINDS if k[0] == seed); r = np.random.default_rng(seed); needles, wood, axes = [], [], []
    def shoot(a, d, L, first, big, rank, turn=0.0, shine=1.0):
        """un getto con i suoi aghi; `turn` = quanto si piega in avanti lungo la via, `shine` = quanto e' nuova la punta"""
        d = unit(d); perp = np.array([-d[1], d[0], 0]); at = lambda t: a + (d * t + perp * .5 * turn * t * t) * L; go = lambda t: unit(d + perp * turn * t); n = max(int(L / .0115), 4)
        for i in range(n + 1):
            t = first + (1 - first) * i / n; c = at(t); e = go(t); side = unit(np.cross(e, UP)); up = np.cross(side, e); s = big * (1 - .42 * t) * r.uniform(.78, 1.18)
            for k in range(3):
                q = [side, -side, up * .9 + side * r.uniform(-.8, .8)][k]
                w = unit(e * r.uniform(.8, 1.2) * (1 + .9 * (i == n)) + q * r.uniform(.72, 1.0) + up * r.uniform(-.1, .25))
                needles.append((bend(c), bend(c + w * s), .0056 * r.uniform(.85, 1.2), t, rank, c[1], r.random(), shine))
        needles.append((bend(at(1)), bend(at(1) + go(1) * big * .7), .0058, 1, rank, at(1)[1], r.random(), shine))
        m = 14 if rank == 0 else 4; z0 = -.05 if rank == 0 else -.03           # lo stelo comincia prima della cella: si infila nel legno
        for i in range(m): t0, t1 = z0 + (1 - z0) * i / m, z0 + (1 - z0) * (i + 1) / m; wood.append((bend(at(t0)), bend(at(t1)), (.0125 if rank == 0 else .0056) * (1 - .78 * t0) * r.uniform(.92, 1.08), at(t0)[1]))
        axes.append((a, d, L, rank)); return at
    shoot(np.zeros(3), np.array([0, 1, 0.0]), .97, .05, .040, 0)
    for i in range(N1):
        y = float(np.clip(.045 + .86 * ((i + r.uniform(-.34, .34)) / (N1 - 1)) ** .95 if i else .05, .04, .93)); s = 1 if i % 2 else -1
        if i > 2 and r.random() < .05: continue                       # qualcuno manca
        L = OUT * min(1, (y + .15) / .36) * (1 - y) ** .66 * (r.uniform(.80, 1.14) if r.random() < .72 else r.uniform(.50, .80)) + .03
        a = math.radians(r.uniform(47, 60) - 15 * y); L = min(L, .305 / math.sin(a)); o = np.array([0, y, 0]); d = np.array([s * math.sin(a), math.cos(a), r.uniform(-.05, .12)]); shine = r.uniform(.45, 1.12); turn = s * r.uniform(.05, .42)
        at = shoot(o, d, L, 0, .035, 1, turn, shine); n = int(L / .062 * SUB)
        for j in range(n):                                            # rametti dei rametti: più lunghi vicino al ramo, corti verso la punta
            t = .10 + .66 * (j + r.uniform(-.3, .3)) / max(n, 1); q = 1 if (j + i) % 2 else -1; b = a * s - turn * t + q * math.radians(r.uniform(30, 46)); l = L * .36 * (1 - t) ** .8 * r.uniform(.65, 1.2) + .010
            shoot(at(t), np.array([math.sin(b), math.cos(b), r.uniform(-.02, .06)]), l, 0, .030, 2, 0, shine)
    for _ in range(int(2400 * SUB)):                                  # sotto, vicino all'asse: aghi in ombra fra un getto e l'altro
        y = r.uniform(.03, .90); x = r.triangular(-1, 0, 1) * .125 * min(1, (y + .02) / .24) * (1 - .55 * y); s = 1 if x > 0 else -1; a = s * math.radians(r.uniform(28, 62)); p = bend(np.array([x, y, 0])) - UP * r.uniform(.030, .050)
        needles.append((p, p + np.array([math.sin(a), math.cos(a), r.uniform(-.15, .05)]) * r.uniform(.026, .040), .0056, r.uniform(0, .35), 3, y, r.random(), 1.0))
    return needles, wood, axes

def spindle(a, b, w):
    d = unit(b - a); s = unit(np.cross(d, UP)); u = np.cross(s, d); c = a + (b - a) * .38; q = [c + s * w, c + u * w * .8, c - s * w]
    return [[a, q[i], q[(i + 1) % 3]] for i in range(2)] + [[b, q[(i + 1) % 3], q[i]] for i in range(2)]
def rod(a, b, r):
    d = unit(b - a); s = unit(np.cross(d, UP)); u = np.cross(s, d); q = [(s * math.cos(k * math.pi / 5) + u * math.sin(k * math.pi / 5)) * r for k in range(6)]; T = []
    for i in range(5): T += [[a + q[i], a + q[i + 1], b + q[i + 1]], [a + q[i], b + q[i + 1], b + q[i]]]
    return T
def blur(a, s):
    r = int(3 * s) + 1; k = np.exp(-(np.arange(-r, r + 1) / s) ** 2 / 2); k /= k.sum()
    for ax in (0, 1): a = np.apply_along_axis(lambda x: np.convolve(np.pad(x, r, "edge"), k, "valid"), ax, a)
    return a
def noise(shape, s, seed):
    n = blur(np.random.default_rng(seed).normal(size=shape), s); return n / n.std()
px = lambda p: np.column_stack([(p[:, 0] + X) / (2 * X) * CW, (Y1 - p[:, 1]) / (Y1 - Y0) * CH])

class Cell:
    """una cella dipinta dall'alto: triangoli nello spazio della fronda (x di lato, y dal ramo alla punta, z in su), la luce da in alto a sinistra"""
    def __init__(s): s.Z = np.full((CH, CW), -9.0); s.C = np.zeros((CH, CW, 3)); s.lamp = unit(np.array([-.40, .30, .86]))
    def tri(s, t, col):
        """`col` = il colore dei tre vertici"""
        Z, C = s.Z, s.C; t = np.array(t); n = np.cross(t[1] - t[0], t[2] - t[0]); n = n if n[2] > 0 else -n
        if np.linalg.norm(n) < 1e-12: return
        p = px(t); x0, y0 = np.floor(p.min(0)).astype(int).clip(0); x1, y1 = np.ceil(p.max(0)).astype(int) + 1; x1, y1 = min(x1, CW), min(y1, CH)
        if x1 <= x0 or y1 <= y0: return
        gx, gy = np.meshgrid(np.arange(x0, x1) + .5, np.arange(y0, y1) + .5); (ax, ay), (bx, by), (cx, cy) = p; D = (by - cy) * (ax - cx) + (cx - bx) * (ay - cy)
        if abs(D) < 1e-9: return
        u = ((by - cy) * (gx - cx) + (cx - bx) * (gy - cy)) / D; v = ((cy - ay) * (gx - cx) + (ax - cx) * (gy - cy)) / D; w = 1 - u - v; z = u * t[0, 2] + v * t[1, 2] + w * t[2, 2]
        ok = (u >= -.03) & (v >= -.03) & (w >= -.03) & (z > Z[y0:y1, x0:x1]); Z[y0:y1, x0:x1][ok] = z[ok]
        lit = .60 + .52 * max(unit(n) @ s.lamp, 0); C[y0:y1, x0:x1][ok] = (np.stack([u, v, w], -1) @ np.array(col) * lit)[ok]
    def done(s, small=900, axis=.10):
        """ombra fra i pezzi, colore anche dove e' trasparente, fori piccoli (`small` pixel) o vicini all'asse chiusi. Torna colore, alfa, pieno com'era"""
        Z, C = s.Z, s.C; ok = Z > -8; z = np.where(ok, Z, Z[ok].min()); deep = np.clip((blur(z, 9) - z) / .03, 0, 1); C *= (1 - .55 * deep)[..., None]
        raw = ok.astype(float)
        def fill(C, a, s=9):                             # colore vicino anche dove è trasparente: niente alone nei mip
            w = blur(a, s); far = np.stack([blur(C[..., i] * a, s) for i in range(3)], -1) / np.maximum(w, .02)[..., None]; far[w < .02] = C[a > .5].mean(0); return C * a[..., None] + far * (1 - a)[..., None]
        C = fill(C, raw, 4); soft = blur(raw, 3.0); a = np.clip((soft - .38) / .22, 0, 1)          # chiude i fori sotto i 9 pixel, tiene i vuoti fra un getto e l'altro
        for ys, xs in holes(a > .5):                     # fori chiusi vicino all'asse o piccoli: lì ci sono altri aghi, in ombra
            if len(ys) < small or abs((xs.mean() + .5) / CW * 2 * X - X) < axis: a[ys, xs] = 1; C[ys, xs] *= .85
        return C.clip(0, 1), np.maximum(a, 0), raw

NEEDLES = ("1c2b23", "43583d", "6b8150", "94a268")          # dal buio sotto alla punta nuova
def paint(seed, parts=None, tones=NEEDLES, barks=("5b4a3d", "664a36"), over=None):
    """`parts` = aghi (da, a, larghezza, quanto in fuori 0-1, ordine del getto, y, caso, quanto e' nuovo), stelo (da, a, raggio, y), assi: come li fa sprig;
    `over(cella)` = quello che una specie ha in piu' sopra gli aghi"""
    ne, wo, axes = parts or sprig(seed); cell = Cell(); tri = cell.tri; qr = np.random.default_rng(seed + 9); dark, mid, light, new = map(rgb, tones)
    for a, b, w, t, rank, y, q, shine in ne:
        out_ = min(1, .10 + (.30 * t if rank == 0 else .98 * t ** .75 * shine if rank == 1 else .46 * t * shine) + .10 * y)         # verso la punta di ogni getto più chiaro: crescita nuova
        base = dark + (mid - dark) * out_; base = base + (light - base) * max(0, out_ - .55) * 1.15; base = base * (.86 + .28 * q); tip = base + (new - base) * (.10 + .46 * max(0, t - .40) * (rank < 2 or .6) + .06 * y)
        for i, s in enumerate(spindle(a, b, w)): tri(s, [base * .55 if i < 2 else tip, (base + tip) / 2, (base + tip) / 2])
    old, young = map(rgb, barks)                                                       # come la corteccia del ramo, più caldo verso la punta
    for a, b, w, y in wo:
        c = (old + (young - old) * min(max(y, 0) * 1.6, 1)) * (.88 + .24 * qr.random())
        for t in rod(a, b, w): tri(t, [c] * 3)
    if over: over(cell)
    C, a, raw = cell.done(); return (C, a, *laid(snow(seed, raw)))

def laid(s):
    """la neve di snow() come la vuole l'atlante: il gioco legge il colore come sRGB"""
    crest, thick = s; return np.repeat(crest.clip(0, 1)[..., None] ** (1 / 2.2), 3, -1), thick

def holes(full):
    """i vuoti che non toccano il bordo della cella"""
    free = ~full; seen = np.zeros_like(full); out_ = []
    for y0, x0 in zip(*np.nonzero(free)):
        if seen[y0, x0]: continue
        seen[y0, x0] = True; stack, got, edge = [(y0, x0)], [], False
        while stack:
            y, x = stack.pop(); got.append((y, x))
            for v, u in ((y + 1, x), (y - 1, x), (y, x + 1), (y, x - 1)):
                if not (0 <= v < CH and 0 <= u < CW): edge = True
                elif free[v, u] and not seen[v, u]: seen[v, u] = True; stack.append((v, u))
        if not edge: q = np.array(got); out_.append((q[:, 0], q[:, 1]))
    return out_

def snow(seed, raw):
    """La neve posata. A = spessore 0-1: lo shader ne mostra la parte sopra una soglia che scende col carico, quindi prima si vedono le
    creste, poi i lobi si allargano e si fondono. Ogni lobo e' una cupola tonda che raccoglie due o tre getti. RGB = pieghe (scure) e colmi."""
    r = np.random.default_rng(seed + 50); gx, gy = np.meshgrid(np.arange(CW) + .5, np.arange(CH) + .5); x = gx / CW * 2 * X - X; y = Y1 - gy / CH * (Y1 - Y0)
    shut = Image.fromarray(((blur(raw, 7) > .40) * 255).astype(np.uint8)); edge = Image.new("L", (CW + 2, CH + 2), 0); edge.paste(shut, (1, 1)); ImageDraw.floodfill(edge, (0, 0), 128); hole = np.array(edge)[1:-1, 1:-1] == 0; body = np.maximum(raw, hole)       # la neve fa ponte sui vuoti
    half = np.array([np.abs(x[0][raw[j] > .5]).max() if (raw[j] > .5).any() else 0 for j in range(CH)]); half = np.convolve(np.pad(half, 60, "edge"), np.ones(121) / 121, "valid"); wide = lambda q: float(np.interp((Y1 - q) / (Y1 - Y0) * CH, np.arange(CH), half))
    n1, n2 = noise((CH, CW), 40, seed), noise((CH, CW), 14, seed + 7); wx, wy = x + .012 * n1 + .0065 * noise((CH, CW), 19, seed + 11), y + .012 * noise((CH, CW), 40, seed + 3) + .0065 * noise((CH, CW), 19, seed + 13)
    H = np.zeros((CH, CW))
    def lump(o, d, L, rho, amp, tail):                    # cupola allungata: tonda in testa, piu' bassa verso la punta
        nonlocal H; t = ((wx - o[0]) * d[0] + (wy - o[1]) * d[1]).clip(0, L); f = t / max(L, .01); e = np.sqrt((wx - o[0] - d[0] * t) ** 2 + (wy - o[1] - d[1] * t) ** 2) / (rho * (1 + r.uniform(-.34, .20) * f + r.uniform(.10, .26) * np.sin(t / rho * r.uniform(1.0, 1.7) + r.uniform(0, 6.3)))); q = np.sqrt(np.clip(1 - e * e, 0, 1)) * .72 + .28 * np.exp(-1.6 * e * e); q = np.where(e < 1, q, .28 * np.exp(-1.6 * e * e)); q *= amp * (1 - tail * t / max(L, .01))
        k = 17.0; H = np.log(np.exp(k * H) + np.exp(k * q)) / k     # massimo morbido: fra un lobo e l'altro resta una piega
    q = .03
    while q < .90:                                       # dorso: cuscini in fila di lunghezza e spessore diversi
        l = r.uniform(.05, .15); lump((r.normal(0, .008), q), (r.normal(0, .10), 1.0), l, r.uniform(.050, .074) * (1 - .38 * q), r.uniform(.66, 1.0), .10); q += l + r.uniform(.035, .075)
    for s in (-1, 1):
        q = .03 + r.uniform(0, .06)
        while q < .86:
            rho = r.uniform(.036, .058) * (1 - .30 * q); a = math.radians(50 - 14 * q + r.normal(0, 4)); L = max(wide(min(q + .09, .95)) / math.sin(a) * r.uniform(.40, .82) - rho * .5, .02); lump((s * .02, q + .015), (s * math.sin(a), math.cos(a)), L, rho, r.uniform(.40, .92) if r.random() > .18 else .22, .34); q += rho * r.uniform(1.75, 2.7)
    H -= math.log(2) / 17; near = np.clip((blur(body, 15) - .36) / .26, 0, 1); near = near * near * (3 - 2 * near) * np.clip((blur(body, 5) - .22) / .30, 0, 1); A = ((H + .040 * n2 * np.clip(H * 3, 0, 1) + .03 * n1) * near).clip(0, 1)
    fold = np.clip(.62 + 1.9 * (blur(A, 3) - blur(A, 17)) + .34 * (A - .45), 0, 1); return blur(fold, 2), blur(A, 1.5)
def atlas(cells, out):
    """le quattro celle (colore, alfa, colmi della neve, spessore) in cells.npy, e atlas_view.png da guardare"""
    os.makedirs(out, exist_ok=True); A = np.zeros((2 * CH, 4 * CW, 4), np.float32)                                # sinistra asciutto, destra neve: stessa cella, mezzo atlante più in là
    for i, (c, a, s, sa) in enumerate(cells): y, x = i // 2 * CH, i % 2 * CW; A[y:y + CH, x:x + CW] = np.dstack([c, a]); A[y:y + CH, x + 2 * CW:x + 3 * CW] = np.dstack([s, sa])
    np.save(out + "/cells.npy", A); bg = np.array([96, 88, 74]) / 255; v = A[..., :3] * A[..., 3:] + bg * (1 - A[..., 3:]); Image.fromarray((v * 255).astype(np.uint8)).save(out + "/atlas_view.png")
    print("FRONDA", [round(float(c[1].mean()), 3) for c in cells])

if __name__ == "__main__": atlas([paint(k[0]) for k in KINDS], sys.argv[1])
