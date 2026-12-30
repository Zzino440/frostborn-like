"""Ciuffi di pino: aghi lunghi a pennello in cima ai rametti, dipinti dall'alto, asciutti e con la neve. Scrive l'atlante delle fronde dei pini.
  python tuft.py <cartella>
La stessa tela dell'abete (frond.py). Gli aghi vanno a mazzetti: nel gioco un pixel vale un centimetro, un ago solo sarebbe polvere."""
import itertools, math, sys
import numpy as np
from PIL import Image, ImageDraw
from frond import Cell, spindle, rod, rgb, atlas, laid, holes, blur, noise, unit, UP, CW, CH, X, Y0, Y1

TONES = ("1b2720", "3d533e", "627755", "8a976b")          # dal buio sotto alla punta nuova: verde azzurro spento
BARKS = ("4c3d32", "6f523f")
#        dove, gradi (0 = verso la punta), lungo, nudo fino a: i getti di ogni cella. Le prime due sono rami (anello della nuvola), le altre stelle (dorso)
CELLS = [
    dict(seed=5, stem=(.010, .52), shoots=[(.12, 62, .14, .1), (.24, -54, .18, .1), (.38, 50, .17, .1), (.45, -36, .19, .1), (.52, 6, .25, .1)]),
    dict(seed=8, stem=(-.016, .50), shoots=[(.13, -60, .14, .1), (.26, 56, .18, .1), (.36, -46, .19, .1), (.46, 34, .20, .1), (.50, -10, .26, .1)]),
    dict(seed=13, star=True, stem=(.006, .46), shoots=[(.46, 3, .29, .2), (.45, 58, .19, .2), (.45, -54, .20, .2), (.43, 118, .17, .2), (.43, -120, .17, .2), (.42, 178, .13, .2)]),
    dict(seed=19, star=True, stem=(-.010, .43), shoots=[(.43, -22, .29, .2), (.43, 34, .27, .2), (.41, -82, .18, .2), (.41, 92, .18, .2), (.40, 150, .16, .2), (.40, -144, .16, .2)]),
]


def grow(cell):
    """aghi (da, a, larghezza, quanto e' in fuori, y, caso, verso l'alto) e steli (da, a, raggio, y) di una cella; e dove posa la neve"""
    r = np.random.default_rng(cell["seed"]); needles, wood, lobes = [], [], []; sx, sy = cell["stem"]
    stem = lambda y: np.array([sx * math.sin(math.pi * min(y / sy, 1)), y, -.02 * (y / sy) ** 2])
    for i in range(12): a, b = (-.05 + (sy + .05) * q / 12 for q in (i, i + 1)); wood.append((stem(a), stem(b), .0135 * (1 - .40 * max(a, 0) / sy), a))
    def lock(c, w, l, t, shine, thin=False):
        """una ciocca: aghi dallo stesso punto, quelli di lato piu' corti. Le sottili (`thin`) sporgono come punte, le altre riempiono in ombra"""
        w = unit(w); across = unit(np.cross(w, UP)); n = 5 if thin else 7; q = r.random(); l *= r.uniform(1.06, 1.30) if thin else r.uniform(.68, .86); open_ = .075 if thin else .19
        for k in range(n):
            f = (k + r.uniform(.25, .75)) / n * 2 - 1; d = unit(w + across * f * open_ + UP * (r.uniform(.02, .12) if thin else r.uniform(-.14, .0))); a = c + across * f * .004 + w * r.uniform(-.006, .006); needles.append((a, a + d * l * (1 - .34 * abs(f) ** 1.3) * r.uniform(.88, 1.06), .0040 * r.uniform(.85, 1.2), min(t, 1) * (1.0 if thin else .55), c[1], .5 * q + .5 * r.random(), shine))
    def brush(pos, go, L, bare, long, shine, step=.050):
        """un getto: ciocche ai lati, poi in cima si apre a ventaglio come un pennello; una sottile, una piena"""
        n = max(int(round((1 - bare) * L / step)), 2); s0 = r.choice([-1, 1]); turn = lambda e, a: e * math.cos(a) + unit(np.cross(e, UP)) * math.sin(a)
        for i in range(4 * n): t = bare + (1 - bare) * (i // 2 + .5 + r.uniform(-.28, .28)) / (2 * n); u = (t - bare) / (1 - bare); lock(pos(t), turn(go(t), math.radians(np.interp(u, [0, 1], [94, 62]) + r.normal(0, 6)) * s0 * (1 if i // 2 % 2 else -1)) + UP * r.uniform(-.12, .08), long, .30 + .55 * u, shine, i % 2 == 0)
        for i, a in enumerate(np.linspace(-72, 72, 11)): lock(pos(1) - go(1) * .012, turn(go(1), math.radians(a + r.normal(0, 3))) + UP * r.uniform(-.02, .12), long, 1.0, shine, i % 2 == 0)
        for i in range(n + 2): t = bare + (1 - bare) * (i + r.uniform(.2, .8)) / (n + 2); lock(pos(t) + UP * .016, turn(go(t), math.radians(r.uniform(-60, 60))) + UP * r.uniform(.45, 1.0), long * .90, .60 + .40 * t, shine, True)      # sul dorso, di scorcio
    for at, deg, L, bare in cell["shoots"]:
        o = stem(at); a = math.radians(deg) + r.normal(0, .03); turn = -.36 * math.sin(a) * (1 if abs(deg) < 100 else -.4); shine = r.uniform(.72, 1.10); lift = r.uniform(.0, .10)
        way = lambda t: np.array([math.sin(a + turn * t), math.cos(a + turn * t), lift]); line = [o]; m = 10
        for i in range(m): line.append(line[-1] + unit(way((i + .5) / m)) * L / m)
        pos = lambda t: np.array([np.interp(t * m, range(m + 1), [p[k] for p in line]) for k in range(3)]); go = lambda t: unit(way(t))
        for i in range(m): wood.append((line[i], line[i + 1], .0080 * (1 - .55 * i / m), line[i][1]))
        brush(pos, go, L, bare, .150 * r.uniform(.92, 1.08), shine); lobes.append((o * .4 + pos(bare + .1) * .6, pos(.96), L))
    if cell.get("star"):                                         # il getto di mezzo guarda in su: copre il punto da cui partono gli altri
        for i in range(15): a = i * 2.4 + r.normal(0, .15); d = np.array([math.cos(a), math.sin(a), 0]); lock(stem(sy) + d * .010 + UP * (.030 + .002 * i), d * (1.5 - .08 * i) + UP * (.35 + .09 * i), .150, .45 + .04 * i, 1.0, i % 3 != 0)
    wide = max(max(abs(n[1][0]) for n in needles), .305); fit = lambda p: p * [.305 / wide, 1, 1]          # niente aghi sul bordo della cella: di la' ce n'e' un'altra
    return [(fit(a), fit(b), *q) for a, b, *q in needles], [(fit(a), fit(b), *q) for a, b, *q in wood], [(fit(a), fit(b), L) for a, b, L in lobes]


def outline(a, k=3):
    """contorno stretto: come kit.outline, ma cerca anche le quote (una stella e' larga in mezzo, un ramo in punta)"""
    ys, xs = np.nonzero(a > .5); y = Y1 - (ys + .5) / CH * (Y1 - Y0); x = np.abs((xs + .5) / CW * 2 * X - X); top = float(y.max()) + .01; ny, nx = 96, 66; yb = np.clip(((y - Y0) / (top - Y0) * ny).astype(int), 0, ny - 1); xb = np.clip((x / .33 * nx).astype(int), 0, nx - 1)
    cnt = np.zeros((ny, nx + 1)); np.add.at(cnt, (yb, xb), 1); beyond = cnt[:, ::-1].cumsum(1)[:, ::-1]; mid = Y0 + (np.arange(ny) + .5) / ny * (top - Y0); W = np.array(list(itertools.product(np.arange(.045, .331, .019), repeat=k))); best = None
    for cut in itertools.combinations(np.arange(.10, .96, .07), k):
        rows = np.array([Y0, *cut, top]); 
        if top - cut[-1] < .03: continue
        q = np.column_stack([np.full(len(W), .03), W, np.full(len(W), .015)]); area = ((q[:, :-1] + q[:, 1:]) * np.diff(rows)).sum(1); near = np.argsort(area)[:len(W) if best is None else int((area < best[0]).sum())]
        if not len(near): continue
        i = np.clip(np.searchsorted(rows, mid) - 1, 0, k); f = (mid - rows[i]) / (rows[i + 1] - rows[i]); hw = q[near][:, i] * (1 - f) + q[near][:, i + 1] * f; out = beyond[np.arange(ny)[None], np.clip(np.ceil(hw / .33 * nx), 0, nx).astype(int)].sum(1) / len(x); good = np.nonzero(out < .012)[0]
        if len(good): j = near[good[0]]; best = (float(area[j]), [float(v) for v in rows], [float(v) for v in W[j]])
    return best[1], best[2], best[0], float((a > .5).mean() * 2 * X * (Y1 - Y0))


def lines(cells):
    """i quattro contorni, asciutti e con la neve insieme"""
    cell = lambda i, snow: cells[i // 2 * CH:i // 2 * CH + CH, (i % 2 + 2 * snow) * CW:(i % 2 + 2 * snow + 1) * CW, 3]; out = [outline(np.maximum(cell(i, 0), (cell(i, 1) > .30) * 1.0)) for i in range(4)]
    print("CONTORNO", [("carta", round(l[2], 3), "piena", round(l[3], 3), [round(q, 2) for q in l[0][1:-1]], [round(q, 2) for q in l[1]]) for l in out]); return out


def paint(cell):
    needles, wood, lobes = grow(cell); s = Cell(); r = np.random.default_rng(cell["seed"] + 9); dark, mid, light, new = map(rgb, TONES); old, young = map(rgb, BARKS)
    for a, b, w, t, y, q, shine in needles:
        out = min(1, .16 + .72 * t * shine + .10 * y); base = dark + (mid - dark) * min(out * 1.25, 1); base = base + (light - base) * max(0, out - .42) * .95; base = base * (.84 + .32 * q); tip = base + (new - base) * (.16 + .40 * max(0, t - .35) * shine)
        for i, tri in enumerate(spindle(a, b, w)): s.tri(tri, [base * .50 if i < 2 else tip, (base + tip) / 2, (base + tip) / 2])
    for a, b, w, y in wood:
        c = (old + (young - old) * min(max(y, 0) * 1.4, 1)) * (.86 + .28 * r.random())
        for t in rod(a, b, w): s.tri(t, [c] * 3)
    c, _, raw = s.done(small=0, axis=0); a = np.clip((blur(raw, 1.5) - .40) / .24, 0, 1)          # gli aghi restano staccati: da lontano li fonde la media
    for ys, xs in holes(a > .5):
        if len(ys) < 1100: a[ys, xs] = 1; c[ys, xs] *= .72       # piu' piccoli di tre centimetri: nel gioco sarebbero puntini
    return (c, a, *laid(cushions(cell["seed"], np.maximum(raw, a), lobes, cell.get("star"))))


def cushions(seed, raw, lobes, star):
    """la neve sui pini si posa a cuscini tondi: uno grosso su ogni getto, uno piccolo verso la punta; in mezzo alla stella un mucchio. Come frond.snow: spessore e pieghe"""
    r = np.random.default_rng(seed + 50); gx, gy = np.meshgrid(np.arange(CW) + .5, np.arange(CH) + .5); x = gx / CW * 2 * X - X; y = Y1 - gy / CH * (Y1 - Y0)
    shut = Image.fromarray(((blur(raw, 8) > .36) * 255).astype(np.uint8)); edge = Image.new("L", (CW + 2, CH + 2), 0); edge.paste(shut, (1, 1)); ImageDraw.floodfill(edge, (0, 0), 128); body = np.maximum(raw, np.array(edge)[1:-1, 1:-1] == 0)
    n1, n2 = noise((CH, CW), 40, seed), noise((CH, CW), 14, seed + 7); wx = x + .015 * n1 + .0085 * noise((CH, CW), 19, seed + 11); wy = y + .015 * noise((CH, CW), 40, seed + 3) + .0085 * noise((CH, CW), 19, seed + 13); H = np.zeros((CH, CW))
    def lump(a, b, rho, amp, tail):
        nonlocal H; d = b[:2] - a[:2]; L = max(np.linalg.norm(d), 1e-3); d = d / L; t = ((wx - a[0]) * d[0] + (wy - a[1]) * d[1]).clip(0, L); e = np.sqrt((wx - a[0] - d[0] * t) ** 2 + (wy - a[1] - d[1] * t) ** 2) / (rho * (1 - .18 * t / L + .14 * np.sin(t / rho * r.uniform(1.0, 1.7) + r.uniform(0, 6.3))))
        q = np.where(e < 1, np.sqrt(np.clip(1 - e * e, 0, 1)) * .72, 0) + .28 * np.exp(-1.6 * e * e); q = q * amp * (1 - tail * t / L); H = np.log(np.exp(17 * H) + np.exp(17 * q)) / 17
    if star: c = np.mean([a for a, _, _ in lobes], 0); q = unit(np.append(r.normal(size=2), 0)) * .045; lump(c - q, c - q * .4, .074, .92, 0); lump(c + q, c + q * 1.7, .058, .80, 0)
    for a, b, L in lobes:
        d = b - a; side = np.array([-d[1], d[0], 0]) / max(np.linalg.norm(d[:2]), 1e-3); amp = r.uniform(.66, 1.0) if r.random() > (.34 if star else .12) else .36; k = r.uniform(.52, .70) if star else r.uniform(.34, .50); w = side * r.normal(0, .018)
        lump(a + d * k + w, a + d * (k + r.uniform(.12, .26)) - w, r.uniform(.058, .076), amp, .1); lump(a + d * r.uniform(.94, 1.04) + side * r.normal(0, .024), a + d * 1.02, r.uniform(.036, .050), amp * r.uniform(.55, .95), 0)
        if not star and r.random() < .5: e = a + d * r.uniform(.02, .16) + side * r.choice([-1, 1]) * .024; lump(e, e + d * .05, r.uniform(.034, .046), r.uniform(.45, .8), 0)
    H -= math.log(2) / 17; near = np.clip((blur(body, 15) - .34) / .26, 0, 1); near = near * near * (3 - 2 * near) * np.clip((blur(body, 9) - .24) / .30, 0, 1); A = ((H + .040 * n2 * np.clip(H * 3, 0, 1) + .03 * n1) * near).clip(0, 1)
    return blur(np.clip(.62 + 1.9 * (blur(A, 3) - blur(A, 17)) + .34 * (A - .45), 0, 1), 2), blur(A, 1.5)


if __name__ == "__main__": atlas([paint(c) for c in CELLS], sys.argv[1])
