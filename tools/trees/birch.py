"""Betulla: foglie dipinte a rametti che pendono, corteccia bianca, crescita. Viva, secca, spezzata, coi loro ceppi.
  python birch.py <cartella> [leaf wood live dead broken]      senza parole tutto (~2 min); poi into_game.py <cartella> birch"""
import math, os, sys
import numpy as np
from PIL import Image
import frond, kit, trunk, cut, snag
from kit import UP, unit
from trunk import rgb, step, blur, fbm, lamp, Foot
D = sys.argv[1] if len(sys.argv) > 1 else "."

# --- foglie: rametti che pendono, foglioline a rombo attaccate col loro picciolo ---------------------------------------------
LEAF = ("4a5031", "6d693c", "907c42", "6a5038")                            # verde, verde-oro, giallo, foglia secca
SPRAY = [(5, 6, .29, .058, .40), (12, 6, .26, .060, .52), (21, 5, .24, .060, .86), (33, 4, .18, .062, .30)]        # seme, rametti di lato, quanto sono lunghi, un nodo ogni, tono: il terzo e' quello giallo, l'ultimo stretto e verde
def leaf(cell, o, way, l, roll, pitch, tint, r):
    """una foglia: rombo con la punta lunga, piegato sulla nervatura; `way` = angolo dal verso del rametto"""
    a = np.array([math.sin(way) * math.cos(pitch), math.cos(way) * math.cos(pitch), math.sin(pitch)]); s0 = np.array([math.cos(way), -math.sin(way), 0]); n0 = np.cross(s0, a); s = s0 * math.cos(roll) + n0 * math.sin(roll); n = np.cross(s, a); w = l * r.uniform(.36, .44); fold = r.uniform(.12, .34)
    at = lambda t, x: o + a * l * t + s * w * x - n * w * abs(x) * fold; base, tip = at(.0, 0), at(1.0, 0); mid = at(.46, 0); green, olive, gold, dry = map(rgb, LEAF)
    c = green + (olive - green) * min(tint * 2, 1); c = c + (gold - c) * max(tint * 2 - 1, 0); c = c * r.uniform(.88, 1.10); old = r.random() < .05; c = dry * r.uniform(.8, 1.1) if old else c; rim = c + (gold - c) * .28; vein = c * .84
    for g in (-1, 1):
        q = [base, at(.16, g * .62), at(.36, g), at(.62, g * .66), at(.84, g * .22), tip]
        for i in range(5): cell.tri([q[i], q[i + 1], mid], [vein * .82 if i == 0 else rim, rim, vein])
def paint_spray(seed):
    _, sides, out, gap, hue = next(k for k in SPRAY if k[0] == seed); r = np.random.default_rng(seed); cell = frond.Cell(); twig = [rgb("4a3733"), rgb("6a4a35")]
    def stem(o, way, L, rad, turn, first):
        """un rametto: si piega verso il basso, le foglie una di qua e una di la' a ogni nodo"""
        k = max(int(L / .05), 3); pts, a = [o], way
        for i in range(k): a = a * (1 - turn) + r.normal(0, .07); pts.append(pts[-1] + np.array([math.sin(a), math.cos(a), r.normal(-.05, .10)]) * L / k)
        P = np.array(pts); s = np.linspace(0, 1, k + 1); at = lambda t: np.array([np.interp(t, s, P[:, i]) for i in range(3)]); go = lambda t: (lambda d: math.atan2(d[0], d[1]))(at(min(t + .08, 1)) - at(max(t - .08, 0)))
        for i in range(k):
            c = twig[0] + (twig[1] - twig[0]) * s[i]
            for t in frond.rod(pts[i], pts[i + 1], rad * (1 - .6 * s[i])): cell.tri(t, [c * r.uniform(.9, 1.1)] * 3)
        y, g = first, r.choice([-1, 1]); tone = r.normal(0, .10)
        while y < L:
            t = y / L; g = -g; big = r.uniform(.082, .112) * (1 - .20 * t); way_ = go(t) * .55 + g * math.radians(r.uniform(28, 74)); o_ = at(t); p = np.array([math.sin(way_), math.cos(way_), r.uniform(-.1, .5)]) * r.uniform(.018, .034)
            for tt in frond.rod(o_, o_ + p, .0034): cell.tri(tt, [twig[1] * 1.15] * 3)
            leaf(cell, o_ + p + UP * r.uniform(-.02, .03), way_ + r.normal(0, .22), big, r.normal(0, .55), r.normal(-.15, .30), float(np.clip(hue - .06 + tone + r.normal(0, .17) + .16 * t, 0, 1)), r); y += gap * r.uniform(.75, 1.25)
        leaf(cell, at(1), go(1) + r.normal(0, .2), r.uniform(.085, .108), r.normal(0, .4), r.normal(-.1, .2), float(np.clip(hue + .1 + tone + r.normal(0, .12), 0, 1)), r); return at
    main = stem(np.array([0, -.05, 0.0]), 0.0, .95, .0085, .35, .12)
    for i in range(sides):
        t = .13 + .60 * (i + r.uniform(-.2, .2)) / max(sides - 1, 1); g = 1 if (i + seed) % 2 else -1; o = main(t); L = out * r.uniform(.80, 1.15) * (1 - .30 * t); stem(o, g * math.radians(r.uniform(38, 58)), L, .0055, .13, .05)
    c, a, raw = cell.done(small=260, axis=0); return c, a, *frond.laid(leaf_snow(seed, raw))
def leaf_snow(seed, raw):
    """neve su un rametto che pende: si ferma dove esce di lato, vicino al ramo, in cuscini che fanno ponte fra le foglie; dove cade dritto quasi niente, e li' si vedono le foglie"""
    r = np.random.default_rng(seed + 60); gx, gy = np.meshgrid(np.arange(frond.CW) + .5, np.arange(frond.CH) + .5); x = gx / frond.CW * 2 * kit.X - kit.X; y = kit.Y1 - gy / frond.CH * (kit.Y1 - kit.Y0); thick = frond.blur(raw, 15); body = np.clip((frond.blur(raw, 11) - .20) / .26, 0, 1)
    wx, wy = x + .016 * frond.noise(raw.shape, 26, seed + 61) + .007 * frond.noise(raw.shape, 11, seed + 62), y + .016 * frond.noise(raw.shape, 26, seed + 63) + .007 * frond.noise(raw.shape, 11, seed + 64); H = np.zeros(raw.shape); seats = []
    for i, j in zip(r.integers(frond.CH, size=6000), r.integers(frond.CW, size=6000)):
        a, b = x[i, j], y[i, j]; low = float(step(.30, .72, b)); near = .115 + .10 * low
        if thick[i, j] < .34 or any((a - p) ** 2 + (b - q) ** 2 < near ** 2 for p, q in seats): continue
        seats.append((a, b)); rho = r.uniform(.070, .098) * (1 - .48 * low); e = np.hypot((wx - a) / (rho * 1.25), (wy - b) / rho); H = np.maximum(H, r.uniform(.72, 1.0) * (1 - .50 * low) * np.sqrt(np.clip(1 - e * e, 0, 1)))
    A = (frond.blur(H, 4) * body * 1.06).clip(0, .96); fold = np.clip(.60 + 2.0 * (frond.blur(A, 3) - frond.blur(A, 15)) + .32 * (A - .45), 0, 1); return frond.blur(fold, 2), frond.blur(A, 1.5)

# --- corteccia: bianca coi segni neri, scura e a placche in basso. In fondo alla texture, dove c'e' solo suolo, i colori dei rami ---
#         angolo  lungo  mezza larghezza  cresta  piega: come trunk.ROOTS, piu' magre
ROOTS = [(-128, .92, .098, .125, -.18), (-66, .74, .084, .100, .12), (-10, .98, .100, .130, .22), (47, .64, .082, .090, -.08), (104, .78, .086, .105, .12), (166, .94, .098, .125, -.24)]
STEM = [(.42, .1405, .47), (.56, .1335, .53), (.68, .1300, .58), (.80, .1270, .63), (1.35, .1160, .80), (2.05, .1030, 1.0)]
FOOT = Foot(ROOTS, STEM, wide=.13 / .19, ribs=.085)
BARK_V = (.63 - .53) / .24                       # quanta texture passa in un metro attorno alla tacca
WHITE = (.010, .385)                              # la fascia bianca che si ripete lungo il fusto: gli orli combaciano
LIMB = (.925, .988)                               # la striscia dei rami, lungo u: nero, il rovescio della corteccia, poi dal bianco dei rami grossi al bruno viola dei rametti
PITCH = .30                                      # …e lungo il fusto sopra il piede
DEAD = Foot(ROOTS, STEM + [(2.65, .098, 1.19), (3.30, .090, 1.5)], wide=.13 / .19, ribs=.085, size=(384, 768))      # secca e spezzata: l'ultimo tratto non e' fusto, li' stanno il legno nudo e la striscia dei rami
WHITE_D, LIMB_D, BARE = (1 - 1.19 / 1.5, .50), (.004, .036), (.050, .190)
PATCH = [(-72, 1.58, .085, .22), (-126, 2.10, .070, .14), (-40, 2.38, .080, .09), (-162, 1.40, .060, .11), (24, 1.80, .090, .22), (104, 2.20, .085, .17)]      # dove la corteccia se n'e' andata: angolo, quota, mezza larghezza, mezza altezza
def grain(k, sy, sx, seed):
    """rumore stirato di traverso: la corteccia di betulla e' fatta di veli orizzontali"""
    a = np.random.default_rng(seed).normal(size=(k.H, k.W)); r = [int(3 * s) + 1 for s in (sy, sx)]
    for ax, s, mode in ((0, sy, "edge"), (1, sx, "wrap")): x = np.arange(-r[ax], r[ax] + 1); g = np.exp(-(x / s) ** 2 / 2); g /= g.sum(); a = np.apply_along_axis(lambda q: np.convolve(np.pad(q, r[ax], mode), g, "valid"), ax, a)
    return a / a.std()
def white(k, seed=11, dull=1.0):
    """la pelle bianca: veli crema e rosati, lenticelle, occhi neri, baffi sotto i rami caduti, lembi che si sollevano"""
    r = np.random.default_rng(seed); H, W = k.H, k.W; per = W / (2 * math.pi * k.around); ver = 1 / max(abs(k.ln[H // 4] - k.ln[H // 2]) / (H // 4), 1e-6)       # pixel per metro, di traverso e in su
    hue = grain(k, 16, 40, seed); veil = grain(k, ver / 169, 38, seed + 1); fine = grain(k, .8, 11, seed + 2); blot = k.N(30, seed + 3)
    c = rgb("978871")[None, None] * np.ones((H, W, 1)); c = c + (rgb("9f846c") - c) * np.clip(.35 + .55 * hue, 0, 1)[..., None] * .75; c = c + (rgb("7b7061") - c) * np.clip(.10 + .50 * blot, 0, .8)[..., None]; calm = .20 + .80 * step(.40, .85, k.z); c = c * (1 + (.036 * veil + .035 * fine) * calm)[..., None]
    h = (.08 * veil + .08 * fine) * calm; black = np.zeros((H, W)); ys, xs = np.arange(H), np.arange(W);
    def spot(y, x, hy, hx): i = ys[max(int(y - hy), 0):min(int(y + hy) + 1, H)]; j = np.arange(int(x - hx), int(x + hx) + 1); return np.ix_(i, j % W), (i - y)[:, None], (j - x)[None]
    # lembi: uno strappo di traverso, sopra l'orlo chiaro che si arriccia, sotto il velo rosato
    for _ in range(20):
        y, x, l, d = r.uniform(.04, .72) * H, r.uniform(0, W), r.uniform(.05, .17) * per, r.uniform(.012, .034) * ver; at, dy, dx = spot(y, x, d + 8, l); wob = 2.6 * np.sin(dx / l * 5 + r.uniform(0, 6)); e = np.clip(1.2 - (dx / l) ** 2 * 1.2, 0, 1) ** .6; q = dy - wob
        under = step(-.5, 1.5, q) * step(d * e, d * e * .55, q) * (e > .05); c[at] += (rgb("8f6a50") - c[at]) * (.62 * under)[..., None]; lip = np.exp(-((q + 1.6) / 1.4) ** 2) * e; c[at] += (rgb("b3a794") - c[at]) * (.55 * lip)[..., None]; h[at] += 1.6 * lip - 1.2 * np.exp(-((q - 1.2) / 1.6) ** 2) * e
    # lenticelle: trattini scuri, spesso in fila
    for _ in range(150):
        y, x0 = r.uniform(.0, .78) * H, r.uniform(0, W)
        for q in range(r.integers(1, 6)):
            x = x0 + q * r.uniform(.03, .09) * per; l = r.uniform(.008, .030) * per * (2.1 if r.random() < .10 else 1); t = r.uniform(1.0, 2.1); at, dy, dx = spot(y + r.normal(0, 2), x, 8, l); black[at] = np.maximum(black[at], r.uniform(.45, .95) * np.exp(-(dy / t) ** 2) * step(1.0, .55, np.abs(dx) / l))
    # occhi: dove la corteccia si apre, a rombo, ruvidi; baffi: l'accento nero sotto un ramo caduto
    ang = blur(np.random.default_rng(seed + 5).normal(size=(H, W)), 5, (False, True)); ang /= ang.std(); rough = np.zeros((H, W))
    for _ in range(36):
        y = r.beta(1.5, 1.1) * .66 * H; big = r.choice([.45, .9, 1.6], p=[.42, .33, .25]) * r.uniform(.8, 1.2); hy, hx = r.uniform(.028, .062) * ver * big, r.uniform(.018, .034) * per * big; at, dy, dx = spot(y, r.uniform(0, W), hy * 1.6, hx * 1.6); rough[at] = np.maximum(rough[at], step(1.12, .72, (np.abs(dy / hy) ** 1.3 + np.abs(dx / hx) ** 1.3) ** .8 + .30 * ang[at]))
    for _ in range(7):
        y = r.uniform(.14, .66) * H; hx = r.uniform(.045, .080) * per; hy = r.uniform(.022, .045) * ver; at, dy, dx = spot(y, r.uniform(0, W), hy * 2.2, hx * 1.1); q = np.abs(dx) / hx; arc = dy - hy * 1.3 * q ** 1.25; m = np.exp(-(arc / (4.2 * (1 - .75 * q).clip(.15) + 1.0 * np.abs(ang[at]))) ** 2) * step(1.0, .82, q); eye = step(1.15, .75, np.hypot(dx / (hx * .20), (dy + 1) / (hy * .42)) + .15 * ang[at]); rough[at] = np.maximum(rough[at], np.maximum(m, eye))
    rib = grain(k, 14, 1.6, seed + 6); dark = rgb("231d1a")[None, None] * (1 + .30 * np.clip(rib, -1.5, 2.2))[..., None]; dark = dark + rgb("6d6054") * (.20 * step(.7, 1.8, rib))[..., None]
    black = np.maximum(black * .92, 0); c = c * (1 - black[..., None]) + rgb("33271f") * black[..., None]; c = c * (1 - .94 * rough[..., None]) + dark * (.94 * rough[..., None]); h = h - 1.1 * rough - .5 * black + .35 * rib * rough
    lit = lamp(trunk.blur(h, 1.0, (False, True)), 1.6); return c * (.52 + .66 * lit)[..., None] * dull, lit, rough
def bark(k, seed=11):
    """tutta la pelle del tronco: in basso scura, a placche; il bianco comincia a lingue fra mezzo metro e uno"""
    c, lit, rough = white(k, seed); s, slit, edge, chip, crack = trunk.scales(k); s = (s @ np.array([.35, .5, .15]))[..., None] * np.array([1.40, 1.17, .95]) * (.74 + .34 * chip)[..., None]; P = k.P
    low = step(.0, .26, (.50 - k.z) + 1.05 * (fbm(P * [10, 10, 2.4], 91) - .5) + .42 * (fbm(P * [28, 28, 8], 92, 2) - .5)); keep = step(.52, .80, fbm(P * [30, 30, 7], 93, 2) + .55 * edge - .45 * low)[..., None]       # fra le placche resta qualche pezza bianca
    s = s + (c * .72 - s) * keep * .75; k_ = low[..., None]; return c * (1 - k_) + s * k_, lit * (1 - low) + slit * low, 1 - low * (1 - edge), .5 + (chip - .5) * low, 1 - (1 - crack) * k_
def finish(im, white=WHITE, limb=LIMB, tones=("7d7365", "70655a", "54473f", "43342f", "4b3931"), seed=11):
    """la fascia bianca si ripete senza stacco, e la striscia dei rami: a sinistra il nero dei baffi, poi dal ramo grosso al rametto"""
    p = np.asarray(im).astype(float) / 255; H, W = p.shape[:2]; a, b = round(white[0] * H), round(white[1] * H); n = round(.05 * H); q = step(0, 1, np.arange(n) / n)[:, None, None]; p[a:a + n, :, :3] = p[b:b + n, :, :3] * (1 - q) + p[a:a + n, :, :3] * q; m = min(a, 12); p[a - m:a, :, :3] = p[b - m:b, :, :3]
    r = np.random.default_rng(seed + 20); h0, h1 = max(round((limb[0] - .010) * H), 0), min(round((limb[1] + .010) * H), H); h = h1 - h0; u = (np.arange(W) + .5) / W; tone = np.stack([np.interp(u, [0, .055, .145, .22, .42, .70, 1], [rgb(q)[i] for q in ("241e1a", "2a231e") + tuple(tones)]) for i in range(3)], -1)
    n1 = trunk.blur(r.normal(size=(h, W)), 1.1, (True, False)); n1 /= n1.std(); n2 = trunk.blur(r.normal(size=(h, W)), 4, (True, False)); n2 /= n2.std(); dash = trunk.blur((r.random((h, W)) < .016) * 1.0, .8, (True, False)); p[h0:h1, :, :3] = tone[None] * (1 + .10 * n1 + .09 * n2)[..., None] * (1 - np.clip(dash * 3.2, 0, .55) * step(.12, .16, u)[None])[..., None]
    return Image.fromarray((p.clip(0, 1) * 255).round().astype(np.uint8), "RGBA")
def torn(k, c, lit):
    """secca: la corteccia si strappa di traverso e viene via a fogli, sotto c'e' il legno"""
    wood, _ = snag.silver(k, ("4c3c2e", "97836a", "8f613c")); ang = np.arctan2(k.P[..., 1], k.P[..., 0]); wild = 1.25 * (fbm(k.P * [9, 9, 9], 77, 2) - .5) + .75 * (fbm(k.P * [5, 5, 26], 74) - .5) + .30 * (fbm(k.P * [22, 22, 60], 75, 2) - .5); f = np.full(ang.shape, -9.0)
    for a, z, w, h in PATCH: da = np.abs((ang - math.radians(a) + math.pi) % (2 * math.pi) - math.pi) * .112 / w; f = np.maximum(f, 1 - (da ** 3 + np.abs((k.z - z) / h) ** 3) ** (1 / 3) + wild)
    f = np.where(k.z > 2.67, 9, f); bare = step(.0, .05, f)[..., None]; under = step(.17, .03, f)[..., None] * bare; lip = (step(-.10, -.01, f) * (1 - bare[..., 0]))[..., None]; old = step(.52, .78, fbm(k.P * [7, 7, 3], 76, 2))[..., None]
    c = c * (1 - .22 * old) + rgb("5d5a48") * .22 * old; c = c * (1 - .35 * lip) + rgb("a98e72") * (.6 + .5 * lit)[..., None] * .35 * lip; return c * (1 - bare) + wood * (1 - .45 * under) * bare
MOSS = (.62, "31341f", "62623c")
FLESH = ("c3a07c", "a87f5c", "7a573e", "3a2c24")      # legno di betulla, crema rosato
HOOF = ("3b2f25", "6f6050", "8d7c66", "b79d76")       # fungo a zoccolo: grigio a fasce, orlo chiaro

# --- crescita -------------------------------------------------------------------------------------------------------------
class Limb:
    """un ramo: punti, raggi, quanto flette; `at`, `go`, `bend` lungo il legno vero, che e' spezzato: tutto quello che ci nasce sopra parte di li'"""
    def __init__(s, pts, rads, flex, phase): s.pts, s.rads, s.flex, s.phase = [np.asarray(q, float) for q in pts], rads, flex, phase; d = [0] + [float(np.linalg.norm(b - a)) for a, b in zip(s.pts, s.pts[1:])]; s.L = sum(d); s.s = np.cumsum(d) / s.L
    def at(s, t): return np.array([np.interp(t, s.s, [q[i] for q in s.pts]) for i in range(3)])
    def go(s, t): return unit(s.at(min(t + .06, 1)) - s.at(max(t - .06, 0)))
    def bend(s, t): return float(np.interp(t, s.s, s.flex))
    def rad(s, t): return float(np.interp(t, s.s, s.rads))
def bezier(q, ts): return [q[0] * (1 - t) ** 3 + q[1] * 3 * t * (1 - t) ** 2 + q[2] * 3 * t * t * (1 - t) + q[3] * t ** 3 for t in ts]
TONE = lambda r: float(np.interp(r, [.002, .006, .011, .020, .034], [.96, .80, .56, .36, .17]))      # dove sta nella striscia un ramo di raggio `r`: i grossi bianchi, i rametti scuri

class Birch(snag.Snag):
    white, strip, pitch, bark = WHITE, LIMB, PITCH, FOOT      # dove stanno nella texture la fascia bianca e i rami, quanta ne passa in un metro di fusto
    free = ((0, .80, .050, .305),)                            # riquadri di corteccia intera (u da, a, v da, a): da qui prendono il colore i fogli staccati
    def stem(s, axis, thick, H, foot_light, light, gap=.45, end=.985, top=99.0):
        """piede scolpito, poi il fusto: stesse colonne, un anello ogni `gap` metri; finita la fascia bianca ricomincia, e combacia"""
        s.bones += [(axis(z), max(thick(z), .010)) for z in np.arange(0, H, .01)]; foot = s.bark; P, N, UV, G, F = foot.mesh(top=top); top = min(top, foot.top); P = P.tolist(); C = []
        for i, p in enumerate(P): z = p[2]; P[i] = [*(np.array(p[:2]) + axis(max(z, 0))[:2]), z]; C.append([foot_light(z), 0, 0, 1])
        s.wood.add(P, N, UV, [(0, g) for g in G], C, F); w = 2 * foot.nr + 1; s.pipe([(top, None)] + [(z, thick(z)) for z in np.arange(top + gap, H * end - gap * .4, gap)] + [(H * end, thick(H * end))], axis, np.array(P[-w:]), np.array(N[-w:]), [q[0] for q in UV[-w:]], light)
    def pipe(s, rings, axis, P0, N0, U0, light):
        """fusto bianco dagli anelli (quota, raggio): il primo e' quello dato"""
        a, b = s.white; V = s.pitch; top = rings[0][0]; c0 = axis(top); d0 = [unit((p - c0) * [1, 1, 0]) for p in P0]; w = len(P0); P, N, UV, C, F = [], [], [], [], []
        def ring(z, r, v):
            for j in range(w): P.append(P0[j] if r is None else axis(z) + d0[j] * max(r, .008)); N.append(N0[j] if r is None else d0[j]); UV.append((U0[j], v)); C.append([light(z), 0, 0, 1])
        ring(top, None, b); v = b
        for (z0, r0), (z1, r1) in zip(rings, rings[1:]):
            r0 = r0 or np.linalg.norm((P0[0] - c0)[:2]); z = z0
            while v - (z1 - z) * V < a - 1e-6: z += (v - a) / V; q = (z - z0) / (z1 - z0); ring(z, r0 + (r1 - r0) * q, a); n = len(P) // w; F += [(n - 2, n - 1)]; ring(z, r0 + (r1 - r0) * q, b); v = b
            v -= (z1 - z) * V; ring(z1, r1, v); n = len(P) // w; F += [(n - 2, n - 1)]
        F = [t for i, k in F for j in range(w - 1) for t in ([i * w + j, i * w + j + 1, k * w + j + 1], [i * w + j, k * w + j + 1, k * w + j])]; s.wood.add(P, N, UV, [(0, 0)] * len(P), C, F)
    def limb(s, b, k, light, collar=1.0):
        """il legno di un ramo di `k` lati; `collar` = quanto si allarga dove esce dal tronco. L'ultimo anello e' una punta"""
        n = len(b.pts); p, nn, uv, c = [], [], [], []; shift = s.r.uniform(-.03, .03); v0 = s.r.random()
        for i, q in enumerate(b.pts):
            d = unit(b.pts[min(i + 1, n - 1)] - b.pts[max(i - 1, 0)]); e = unit(np.cross(d, UP + [.01, .02, 0])); g = np.cross(e, d); fat = (collar if i == 0 else 1 + (collar - 1) * .12 if i == 1 else 1) * b.rads[i]; tall = 1.35 if i == 0 and collar > 1 else 1.0
            for j in range(k + 1):
                a = 2 * math.pi * (j % k) / k + .5; o = unit(e * math.cos(a) + g * math.sin(a)); p.append(q + (e * math.cos(a) + g * math.sin(a) * tall) * fat); nn.append(o); f = abs(((j / k + v0) % 1) * 2 - 1); uv.append((min(max(TONE(b.rads[i]) + shift, .16), .985), s.strip[0] + (s.strip[1] - s.strip[0]) * (.08 + .84 * f))); c.append([light[i] * (.72 + .28 * max(o[2], -.3)), 0, b.flex[i], .2 + .8 * min(b.rads[i] / .032, 1)])
        for i in range(n - 1): s.bones.extend((b.pts[i] + (b.pts[i + 1] - b.pts[i]) * q, b.rads[i] + (b.rads[i + 1] - b.rads[i]) * q) for q in np.linspace(0, 1, 40))
        w = k + 1; s.wood.add(p, nn, uv, [(b.phase, 0)] * len(p), c, [t for i in range(n - 1) for j in range(k) for t in ([i * w + j, (i + 1) * w + j + 1, i * w + j + 1], [i * w + j, (i + 1) * w + j, (i + 1) * w + j + 1])[:1 if i == n - 2 else 2]])
    def brow(s, axis, thick, z, a, w):
        """il baffo nero sotto l'attacco di un ramo: una falda sottile che abbraccia il fusto"""
        q = [(-1, -.95), (-.55, -.22), (0, .20), (.55, -.22), (1, -.95), (-.50, -.72), (0, -.62), (.50, -.72)]; r = s.r; P, N = [], []
        for x, y in q: b = a + x * w * r.uniform(.9, 1.1); zz = z + y * .075 * r.uniform(.85, 1.15); d = np.array([math.cos(b), math.sin(b), 0]); P.append(axis(zz) + d * (thick(zz) * 1.012 + .0025)); N.append(d)
        s.wood.add(P, N, [(.012 + (x + 1) * .014, sum(s.strip) / 2 + y * .2 * (s.strip[1] - s.strip[0])) for x, y in q], [(0, 0)] * 8, [[.85, 0, 0, 1]] * 8, [[0, 1, 5], [1, 6, 5], [1, 2, 6], [2, 3, 6], [3, 7, 6], [3, 4, 7]])
    def paper(s, rows, normals, fall):
        """un pezzo di corteccia staccato, a due facce: `rows` = coppie di punti lungo la piega; fuori bianco, sotto la stessa corteccia tinta di cuoio (alfa 0: il bruno delle pigne)"""
        n = len(rows); P = [q for r in rows for q in r]; NN = [q for q in normals for _ in (0, 1)]; F = [t for i in range(n - 1) for t in ([2 * i, 2 * i + 2, 2 * i + 3], [2 * i, 2 * i + 3, 2 * i + 1])]
        x, y = s.r.random(2); x *= len(s.free); a, b, c, d = s.free[int(x)]; u0, v0 = a + x % 1 * (b - a), c + y * (d - c); uv = [(u0 + i // 2 * .03, v0 + i % 2 * .03) for i in range(2 * n)]; f = [.02 * (i // 2) * fall for i in range(2 * n)]
        s.wood.add(P, NN, uv, [(0, 0)] * 2 * n, [[1, 0, q, 1] for q in f], F); s.wood.add([q - m * .003 for q, m in zip(P, NN)], [-m for m in NN], uv, [(0, 0)] * 2 * n, [[.34 - .10 * (i < 2), 0, q, 0] for i, q in enumerate(f)], [t[::-1] for t in F])
    def curl(s, o, d, w, h, roll):
        """un foglio che si stacca di lato e si arrotola: l'orlo libero e' strappato"""
        d = unit(d * [1, 1, 0]); e = np.array([-d[1], d[0], 0]) * (1 if roll > 0 else -1); roll = abs(roll); a, p, n = .10, [o.copy()], [d]
        for i in range(4): a += roll / 4; y = e * math.cos(a) + d * math.sin(a); p.append(p[-1] + y * w / 4); n.append(unit(d * math.cos(a) - e * math.sin(a)))
        r = s.r; s.paper([(q - UP * h * (z * r.uniform(.75, 1.25) + .05 * i), q + UP * h * (z * r.uniform(.75, 1.25) - .05 * i)) for i, (q, z) in enumerate(zip(p, (.50, .57, .53, .47, .36)))], n, 1)
    def flap(s, o, d, w, L):
        """una striscia strappata verso il basso: pende dall'orlo di sopra e mostra il rovescio"""
        d = unit(d * [1, 1, 0]); e = np.array([-d[1], d[0], 0]); r = s.r; p = [o, o + d * L * .24 - UP * L * .10, o + d * L * .40 - UP * L * .42, o + d * L * .30 - UP * L * .78]; w_ = [w * .50, w * .48, w * .44, w * .26]; g = r.uniform(-.35, .35) * L; n = [UP + d * .2, UP * .8 + d * .7, d, d * .9 - UP * .5]
        s.paper([(q - e * k * r.uniform(.8, 1.2) + e * g * i / 3, q + e * k * r.uniform(.8, 1.2) + e * g * i / 3) for i, (q, k) in enumerate(zip(p, w_))], [-unit(q) for q in n], 3)
    def hang(s, line, L, flex0, phase, kind, tone, slant, crest=.5, tent=.22, flex1=1.0):
        """un rametto di foglie lungo `line(b)`: la carta gira attorno al suo stelo finche' guarda la camera, che non gira mai; `slant` = quanto e' di traverso"""
        rows, ws, *_ = s.lines[kind]; k = len(ws); q = [(0, rows[0])] + [(g * w, t) for t, w in zip(rows[1:-1], ws) for g in (-1, 0, 1)] + [(0, rows[-1])]; m = 1 if s.r.random() < .5 else -1; P, NN = [], []; face = unit(np.array([slant, -1.0, .80]))
        for a, b in q: y = unit(line(b + .04) - line(b - .04)); n = unit(face - y * (face @ y)); x = np.cross(y, n); P.append(line(b) + x * a * L - n * tent * abs(a) * L); NN.append(n)
        uv = [((kind % 2 + (m * a + kit.X) / (2 * kit.X)) / 4, (kind // 2 + (kit.Y1 - b) / (kit.Y1 - kit.Y0)) / 2) for a, b in q]
        F = [[0, 2, 1], [0, 3, 2]] + [t for i in range(1, 3 * k - 3, 3) for t in ([i, i + 1, i + 4], [i, i + 4, i + 3], [i + 1, i + 2, i + 5], [i + 1, i + 5, i + 4])] + [[3 * k - 2, 3 * k - 1, 3 * k + 1], [3 * k - 1, 3 * k, 3 * k + 1]]
        fl = [flex0 + (flex1 - flex0) * max(b, 0) ** .8 for a, b in q]; s.cards.append((line(0), len(s.bones))); s.bones.extend((line(b), .006) for b in np.linspace(.03, .97, 60))
        s.leaf.add(P, NN, uv, [(phase, 0)] * len(q), [[1.0, tone, min(f, 1), crest * (a == 0) * math.sin(math.pi * min(max(b, .04), .96))] for f, (a, b) in zip(fl, q)], F)

#        alta, larga (raggio), primi rami, quanto serpeggia, dove si biforca (0 = mai)
SHAPE = {1: (5.55, 1.38, 1.62, .11, 0), 2: (6.10, 1.22, 1.85, .16, 0), 3: (5.10, 1.36, 1.72, .09, 1.40)}
def grow(seed):
    H, WIDE, LOW, WAVE, FORK = SHAPE[seed]; r = np.random.default_rng(seed + 40); T = Birch(r, LINES); ph = r.uniform(0, 6.28, 2); lean = r.normal(0, .035, 2)
    def way(k): e = k * k / (k + .7); return np.array([lean[0] * e + WAVE * math.sin(1.25 * k + ph[0]) * k / (k + 1.1) - WAVE * math.sin(ph[0]) * k / (k + 1.1), lean[1] * e + WAVE * .7 * (math.sin(1.05 * k + ph[1]) - math.sin(ph[1])) * k / (k + 1.1)])
    axis = lambda z: np.array([*(way(z - 1.0) if z > 1 else (0, 0)), z]); T0 = FOOT.top; quota, girth = [q[0] for q in FOOT.stem], [q[1] for q in FOOT.stem]; thick = lambda z: float(np.interp(z, quota, girth)) if z < T0 else girth[-1] * max(1 - (z - T0) / (H - T0), 0) ** .92
    T.stem(axis, thick, H, kit.FOOT_LIGHT, lambda z: np.interp(z, [T0, 3.0, H], [.92, .82, .95])); crown = [(axis, thick, LOW, H, 0.0, 6.283)]
    if FORK:                                                       # un secondo fusto, piu' sottile: esce di lato e poi sale anche lui
        a = r.uniform(-.5, .5); d2 = np.array([math.cos(a), math.sin(a), 0]); H2 = H - .55; r2 = .078; o2 = axis(FORK); axis2 = lambda z: (lambda k: np.array([*(axis(FORK) + d2 * (.98 * (1 - math.exp(-k / 1.25)) + .10 * k) + np.cross(UP, d2) * .10 * math.sin(1.3 * k))[:2], z]))(max(z - FORK, 0)); thick2 = lambda z: r2 * max(1 - (z - FORK) / (H2 - FORK), 0) ** .9
        A = np.linspace(0, 2 * math.pi, 10); ring = [np.array([math.cos(q), math.sin(q), 0]) for q in A]; T.pipe([(FORK, None)] + [(z, thick2(z)) for z in np.arange(FORK + .28, H2 - .15, .40)] + [(H2, .008)], axis2, np.array([axis2(FORK) + q * r2 for q in ring]), np.array(ring), [i / 9 for i in range(10)], lambda z: np.interp(z, [FORK, FORK + .35, 3.0, H2], [.45, .85, .85, .95])); T.bones += [(axis2(z), max(thick2(z), .008)) for z in np.arange(FORK, H2, .01)]
        crown = [(axis, thick, LOW + .1, H, a + math.pi - 2.25, 4.5), (axis2, thick2, LOW + .35, H2, a - 2.25, 4.5)]
    for _ in range(5):
        z = r.uniform(.95, 2.7); a = -math.pi / 2 + r.uniform(-1.7, 1.7); d = np.array([math.cos(a), math.sin(a), 0]); (T.flap(axis(z) + d * thick(z), d, r.uniform(.03, .05), r.uniform(.07, .13)) if _ < 2 else T.curl(axis(z) + d * (thick(z) * 1.01 + .003), d, r.uniform(.05, .10), r.uniform(.05, .09), r.choice([-1, 1]) * r.uniform(1.2, 2.4)))
    for axis_, thick_, lo, hi, a0, span in crown:
        rot = r.uniform(0, 6.28); z = lo
        while z < hi - .42:
            u = (z - lo) / (hi - lo); rot += 2.399 + r.normal(0, .28); a = a0 + (rot % 6.283) * span / 6.283; d = np.array([math.cos(a), math.sin(a), 0]); side = np.cross(UP, d); south = max(-d[1], 0) ** 1.5 * (1 - u)
            R = WIDE * np.interp(u, [0, .18, .45, .75, 1], [.66, .92, 1.0, .66, .26]) * r.uniform(.80, 1.14) * (1 - .34 * south); rise = R * np.interp(u, [0, .5, 1], [.66, .92, 1.7]) * r.uniform(.85, 1.15); drop = R * np.interp(u, [0, 1], [.26, .04]); o = axis_(z) + d * thick_(z) * .55; w = r.normal(0, .10, 2) * R; ph_ = r.random()
            q = [o, o + d * R * .28 + UP * rise * .60 + side * w[0], o + d * R * .70 + UP * rise * 1.10 + side * w[1], o + d * R + UP * (rise - drop)]; ts = [0, .20, .45, .72, 1] if R > .7 else [0, .35, 1]; r0 = min(.0085 + .0115 * R, thick_(z) * .62); gold = r.random() < .24; main = Limb(bezier(q, ts), [r0 * (1 - .80 * t) for t in ts[:-1]] + [.003], [.62 * t for t in ts], ph_)
            T.limb(main, 5 if r0 > .017 else 4, [.62, .80, .92, 1, 1][:len(ts)], 1.9)
            if d[1] < .55 and thick_(z) > .045: T.brow(axis_, thick_, z - r0 * .9, a, min(.050 / thick_(z), .78) * r.uniform(.8, 1.15))
            tone = float(np.clip(r.normal(.5, .24), 0, 1)); small = np.interp(u, [0, .5, 1], [1.0, .96, .72])
            def drape(b, t, g, L):                                 # un rametto che pende: esce di lato, poi cade
                p = b.at(t); y = b.go(t); s2 = unit(np.cross(UP, y)); out_ = unit(y * r.uniform(.35, .75) + s2 * g * r.uniform(.5, 1.0) + UP * r.uniform(-.05, .30)); flat = unit(out_ * [1, 1, 0]); p1 = p + out_ * L * .36; p2 = p1 + (flat * r.uniform(.12, .42) - UP) * L * .66; T.hang(lambda v: p * (1 - v) ** 2 + p1 * 2 * v * (1 - v) + p2 * v * v, L, b.bend(t), ph_, int(r.choice(4, p=[.06, .20, .70, .04] if gold else [.38, .34, .08, .20])), float(np.clip(tone + r.normal(0, .10), 0, 1)), d[0] * .45 + r.normal(0, .30))
            subs = 2 if R > .85 else 1 if R > .5 else 0; g0 = r.choice([-1, 1])
            for i in range(subs):
                t = .34 + .30 * i + r.uniform(-.05, .05); g = g0 * (1 if i % 2 else -1); p = main.at(t); y = main.go(t); s2 = unit(np.cross(UP, y)); L = R * r.uniform(.42, .58) * (1.15 - .4 * t); e = unit(y * .62 + s2 * g * .78 + UP * .16); b = Limb([p, p + e * L * .5 + UP * .05 * L, p + e * L * .98 - UP * .12 * L], [main.rad(t) * .66, main.rad(t) * .42, .0025], [main.bend(t), main.bend(t) + .12, main.bend(t) + .26], ph_); T.limb(b, 3, [.85, 1, 1])
                for t2, g2 in ((.38, -g), (.70, g), (.985, r.choice([-1, 1]))): drape(b, t2, g2, r.uniform(.66, .92) * small * (1.12 if t2 > .9 else 1))
            for t, g in ((.40, g0), (.58, -g0), (.74, g0), (.88, -g0), (.985, g0)) if R > .5 else ((.45, g0), (.72, -g0), (.985, g0)): drape(main, t, g, r.uniform(.66, .96) * small * (1.15 if t > .8 else 1))
            z += np.interp(u, [0, 1], [.27, .20]) * r.uniform(.85, 1.15)
        tip = axis_(hi * .985)                                     # la cima: getti dritti che si aprono
        for j in range(10): a = rot + j * 2.399; d = np.array([math.cos(a), math.sin(a), 0]); q = axis_(hi - .10 - .095 * j) if j else tip - UP * .01; L = r.uniform(.36, .50) + .012 * j; up = 1.5 - .13 * j; T.hang((lambda q, d, L, up: lambda v: q + unit(d + UP * up) * L * v - UP * .20 * L * v * v)(q, d, L, up), L, .35, .3, (1, 0, 3)[j % 3], .60, r.normal(0, .5), .3)
    T.check(); return T, axis, H, LOW, WIDE
def shade(T, axis, H, LOW, WIDE):
    """luce del cielo cotta e normali della chioma: un ovale morbido, mai girate dall'altra parte rispetto alla carta (il gioco le ribalterebbe)"""
    leaf_ = T.leaf; P, N = np.array(leaf_.p), np.array(leaf_.n); mid, half = (LOW + H) * .5 - .10, (H - LOW) * .5 + .4; out_ = []
    for p, n in zip(P, N): c = axis(p[2]); d = unit(np.array([*(p[:2] - c[:2]) / (WIDE * 1.15), (p[2] - mid) / half])); m = unit(d * .75 + UP * .45 + n * .35); m = m + n * max(.25 - m @ n, 0); out_.append(unit(m))
    S = kit.sky(leaf_, P, np.array(out_), shut=.58); S = np.clip((S - .10) / .66, 0, 1); C = np.array(leaf_.c); C[:, 0] = np.clip(.42 + .58 * S ** .8, 0, 1); C[:, 1] = np.clip(C[:, 1] + .30 * (1 - S), 0, 1);       # le foglie in ombra lasciano passare la luce: piu' calde, mai nere
    leaf_.c = C.tolist(); leaf_.n = out_; look = np.array([0, -.604, .797]); leaf_.f.sort(key=lambda t: -float(P[t].mean(0) @ look)); return S

def crust(im):
    """la striscia dei funghi a zoccolo, dal tronco all'orlo: crosta scura, qualche fascia mossa, orlo chiaro"""
    W, H = im.size; X0, X1, V0, _ = snag.SHELF; x0, x1, y0 = int(X0 * W), int(X1 * W), int(V0 * H); r = np.random.default_rng(8); n = trunk.blur(r.normal(size=(H - y0, x1 - x0)), 2.0, (True, False)); q = np.linspace(0, 1, x1 - x0)[None] + .035 * n / n.std(); a, b, c, d = map(rgb, HOOF)
    v = a + (b - a) * step(.0, .40, q)[..., None]; v = v + (c - v) * step(.45, .74, q)[..., None]; v = v + (d - v) * step(.80, .92, q)[..., None]; v = v * (1 - .20 * sum(np.exp(-((q - e) / .035) ** 2) for e in (.30, .52, .76)))[..., None]; p = np.asarray(im).copy(); p[y0:, x0:x1, :3] = (v.clip(0, 1) * 255).round(); return Image.fromarray(p, "RGBA")
class Husk(Birch):
    """una betulla morta: corteccia a brandelli, legno nudo, funghi a zoccolo"""
    white, strip, pitch, bark = WHITE_D, LIMB_D, PITCH / 1.5, DEAD
    free = ((.25, .49, .200, .212), (.64, .85, .345, .395), (0, .85, .490, .550))
    def snap(s, *a, **k):
        """la rottura di Snag, col legno nudo dov'e' in questa texture"""
        n = len(s.wood.uv); super().snap(*a, **k); s.wood.uv[n:] = [(u, BARE[0] + (BARE[1] - BARE[0]) * v / .285) for u, v in s.wood.uv[n:]]
    def hoof(s, o, d, w):
        """fungo a zoccolo: alto quanto largo, a gradoni grigi, piatto sotto"""
        d = unit(d * [1, 1, 0]); e = np.array([-d[1], d[0], 0]); A = np.linspace(-1.4, 1.4, 6); row = lambda out_, wide, z: [o + d * math.cos(a) * w * out_ + e * math.sin(a) * w * wide + UP * w * z for a in A]; p = [o - d * .03 + UP * w * .85] + row(.62, .74, .38) + row(.92, 1.0, -.10) + row(.92, 1.0, -.10) + [o - d * .03 - UP * w * .22]
        n = [UP + d * .6] + [UP * .75 + d * math.cos(a) + e * math.sin(a) for a in A] + [UP * .1 + d * math.cos(a) + e * math.sin(a) for a in A] + [-UP + d * .3 * math.cos(a) for a in A] + [d * .5 - UP]; X0, X1, V0, V1 = snag.SHELF; u = lambda q: X0 + .02 + (X1 - X0 - .04) * q; v = (V0 + V1) / 2
        s.wood.add(p, n, [(u(.10), v)] + [(u(.46), v)] * 6 + [(u(.90), v)] * 6 + [(u(.97), v)] * 7, [(0, 0)] * 20, [[1, 0, 0, 1]] * 13 + [[.62, 0, 0, 1]] * 6 + [[.42, 0, 0, 1]], [[0, 1 + i, 2 + i] for i in range(5)] + [t for i in range(5) for t in ([1 + i, 7 + i, 8 + i], [1 + i, 8 + i, 2 + i])] + [[19, 14 + i, 13 + i] for i in range(5)])
    def rags(s, axis, thick, H, n):
        """i fogli di corteccia ancora attaccati all'orlo delle pezze nude; sopra il piede la texture si ripete, e le pezze con lei"""
        spots = [(a + g * math.degrees(w / .112) * .92, z + k * (s.white[1] - s.white[0]) / s.pitch, h, g) for a, z, w, h in PATCH for g in (-1, 1) for k in range(3)]; spots = [q for q in spots if q[1] < H - .25 and abs((q[0] + 90 + 180) % 360 - 180) < 78]
        for i in s.r.permutation(len(spots))[:n]: a, z, h, g = spots[i]; d = np.array([math.cos(math.radians(a)), math.sin(math.radians(a)), 0]); s.curl(axis(z) + d * (thick(z) * 1.01 + .003), d, s.r.uniform(.09, .15), h * s.r.uniform(.9, 1.5), g * s.r.uniform(1.6, 3.0))
        for i in range(3 if H > 2 else 1): z = s.r.uniform(1.0, min(H - .3, 3.2)); a = math.radians(-90 + s.r.uniform(-75, 75)); d = np.array([math.cos(a), math.sin(a), 0]); s.flap(axis(z) + d * thick(z), d, s.r.uniform(.035, .065), s.r.uniform(.13, .26))
    def nude(s, a, z):
        """li' il fusto e' senza corteccia? (angolo in radianti)"""
        z = z if z < 2.61 else s.white[0] and 1.19 + (z - 1.19) % ((s.white[1] - s.white[0]) / s.pitch); return any(abs((a - math.radians(b) + math.pi) % (2 * math.pi) - math.pi) * .112 < w * 1.2 and abs(z - q) < h * 1.2 for b, q, w, h in PATCH)
    def bare(s, o, d, L, rad, rise, twigs, broken):
        """ramo secco: sale stretto, poi si piega fuori; i rametti ricadono. Tanti sono rotti"""
        r = s.r; side = unit(np.cross(UP, d)); w = r.normal(0, .12, 2) * L; q = [o, o + d * L * .26 + UP * L * rise * .62 + side * w[0], o + d * L * .68 + UP * L * rise * 1.08 + side * w[1], o + d * L + UP * L * (rise - .16)]; ts = ([0, .22, .55, .82] if broken else [0, .22, .5, .78, 1]) if L > .4 else [0, .55]; pts = bezier(q, ts); rads = [rad * (1 - .72 * t) for t in ts]
        if broken: pts.append(pts[-1] + unit(pts[-1] - pts[-2]) * rads[-1] * 2.4 + side * rads[-1] * r.uniform(-.8, .8)); rads.append(.002)
        else: rads[-1] = .003
        ph = r.random(); b = Limb(pts, rads, [.45 * min(np.linalg.norm(p - o) / 1.2, 1) for p in pts], ph); s.limb(b, 5 if rad > .016 else 4, ([.66, .86] + [1] * 9)[:len(pts)], 1.8)
        for i in range(twigs):
            t = (.26 + .68 * (i + r.uniform(.1, .9)) / twigs) * (.9 if broken else 1); g = 1 if i % 2 else -1; y = b.go(t); s2 = unit(np.cross(UP, y)); l = L * (.60 - .30 * t) * r.uniform(.6, 1.2) + .06; e = unit(y * r.uniform(.6, 1.0) + s2 * g * r.uniform(.6, 1.0) + UP * r.uniform(-.1, .3)); p = b.at(t); m = p + e * l * .5; z = m + unit(e * [1, 1, .2] - UP * r.uniform(.2, .8)) * l * .5; f = b.bend(t); k = max(b.rad(t) * .60, .005)
            s.limb(Limb([p, m, z], [k, k * .6, .002], [f, f + .12, f + .28], ph), 3, [.9, 1, 1])
            if l > .26: n = unit(e * .7 - s2 * g * r.uniform(.3, .9) - UP * r.uniform(.0, .5)); s.limb(Limb([m, m + n * l * .5], [k * .55, .002], [f + .12, f + .3], ph), 3, [1, 1])
def way2(r, wave, H):
    """asse di un tronco morto: dritto fin sopra la tacca, poi appena storto"""
    lean, ph = r.normal(0, .045, 2), r.uniform(0, 6.28, 2); g = lambda k, i: lean[i] * k * k / (k + .6) + wave * (math.sin(1.5 * k + ph[i]) - math.sin(ph[i])) * k / (k + 1.0); return lambda z: (lambda k: np.array([g(k, 0), g(k, 1), z]))(max(z - 1.0, 0))
QUOTA, GIRTH = [q[0] for q in DEAD.stem], [q[1] for q in DEAD.stem]
def dead(seed, H, top, lo, n, wide, rags, hoofs):
    """secca, con la cima spezzata a `H` metri dove il fusto e' spesso `top`"""
    r = np.random.default_rng(seed + 70); T = Husk(r); axis = way2(r, .09, H); T0 = 2.05; thick = lambda z: float(np.interp(z, QUOTA, GIRTH)) if z < T0 else top + (float(np.interp(T0, QUOTA, GIRTH)) - top) * max(1 - (z - T0) / (H - T0), 0); T.stem(axis, thick, H, snag.LIGHT, lambda z: 1.0, end=1.0, top=T0)
    ring = T.wood.p[-13:]; jag = np.append(q := r.uniform(-.09, .09, 12), q[0]); T.wood.p[-13:] = rim = [p + UP * j for p, j in zip(ring, jag)]; T.snap(rim, UP, .42, r.uniform(0, 6.28), 9, warm=.70); rot = r.uniform(0, 6.28)
    for i in range(n):
        u = i / max(n - 1, 1); z = lo + (H - .22 - lo) * u ** .92 + r.normal(0, .04); rot += 2.399 + r.normal(0, .3); d = np.array([math.cos(rot), math.sin(rot), 0]); south = max(-d[1], 0) ** 1.5 * (1 - u); stub = r.random() < .30; L = r.uniform(.12, .30) if stub else wide * np.interp(u, [0, .3, 1], [.8, 1.0, .52]) * r.uniform(.65, 1.2) * (1 - .30 * south); rad = .0085 + .0100 * min(L, 1.2) + .004 * stub
        T.bare(axis(z) + d * thick(z) * .6, d, L, rad, np.interp(u, [0, 1], [.75, 1.35]) * r.uniform(.8, 1.2), 0 if stub else int(3 + 5 * L), stub or r.random() < .40)
        if d[1] < .55 and not T.nude(rot, z): T.brow(axis, thick, z - rad * .9, rot, min(.050 / thick(z), .80) * r.uniform(.8, 1.2))
    T.rags(axis, thick, H, rags)
    for a, z, w in hoofs: d = np.array([math.cos(math.radians(a)), math.sin(math.radians(a)), 0]); T.hoof(axis(z) + d * thick(z) * .96, d, w)
    print(f"SECCA {seed}: tris {len(T.wood.f)}, misura {np.ptp(np.array(T.wood.p), axis=0).round(2)}"); return T
def broken(seed, h, tall, n, rags, hoofs):
    """spezzata a `h` metri: schegge alte da un lato, la corteccia che resta in piedi piu' del legno e si apre"""
    r = np.random.default_rng(seed + 90); T = Husk(r); side = r.uniform(3.6, 5.8); ph = r.uniform(0, 6.28, 3); axis = way2(r, .05, h); thick = lambda z: float(np.interp(z, QUOTA, GIRTH)); rim = lambda a: h + .06 * math.sin(3 * a + ph[0]) + .05 * math.sin(5 * a + ph[1]) + .035 * math.sin(11 * a + ph[2]) + tall * .60 * max(math.cos(a - side), 0) ** 6
    T.snap(snag.foot_to(T, DEAD, max(z for z in QUOTA if z < h - .12), axis, rim), UP, tall, side, 14, warm=.70)
    for i in range(3): a = side + math.pi + (i - 1) * 1.15 + r.normal(0, .2); d = np.array([math.cos(a), math.sin(a), 0]); T.curl(axis(h) + d * (thick(h) + .004) + UP * (rim(a) - h - .05), d, r.uniform(.07, .13), r.uniform(.14, .22), r.choice([-1, 1]) * r.uniform(1.2, 2.4))
    for i in range(n): z = np.interp(i, [0, max(n - 1, 1)], [1.20, h - .20]); a = side + 1.3 + i * 2.399; d = np.array([math.cos(a), math.sin(a), 0]); L = r.uniform(.14, .55); T.bare(axis(z) + d * thick(z) * .6, d, L, .010 + .012 * L, r.uniform(.6, 1.1), 2 if L > .3 else 0, True); T.nude(a, z) or T.brow(axis, thick, z - .012, a, .42)
    T.rags(axis, thick, h, rags)
    for a, z, w in hoofs: d = np.array([math.cos(math.radians(a)), math.sin(math.radians(a)), 0]); T.hoof(axis(z) + d * thick(z) * .96, d, w)
    print(f"SPEZZATA {seed}: tris {len(T.wood.f)}, misura {np.ptp(np.array(T.wood.p), axis=0).round(2)}"); return T
HUSKS = {"dead": [lambda: dead(1, 4.55, .044, 1.62, 15, 1.02, 5, [(-104, 1.30, .080), (-84, 1.86, .062)]), lambda: dead(2, 3.75, .058, 1.45, 13, 1.12, 4, [(-48, 1.18, .092), (-70, 1.42, .060), (-120, 1.75, .070)]), lambda: dead(3, 4.95, .036, 1.90, 17, .92, 5, [(-96, 1.62, .075)])],
    "broken": [lambda: broken(1, 2.05, .50, 3, 4, [(-100, 1.12, .090), (-78, 1.42, .070)]), lambda: broken(2, 1.45, .38, 1, 3, [(-60, 1.02, .085)]), lambda: broken(3, 2.55, .56, 4, 5, [(-112, 1.30, .080), (-92, 1.60, .062), (-70, 1.95, .070)])]}

TWIG = 4                                          # Litter.Kind
DRY = dict(butt="birch_butt", stump="birch_dead_stump", girth=.13, fx="wood", radius=.22, litter=0, litter_far=1.9)
GAME = {"birch": dict(folder="birch", node="TreeBirch", fronds="tree_birch_fronds", wood_of={"": "tree_birch_wood", "dead": "tree_birch_dead_wood", "broken": "tree_birch_dead_wood"},
    materials={"tree_birch_fronds": dict(albedo=(1, 1, 1), height=5.6, bend=.055, extra={"dust_at": .30}), "tree_birch_wood": dict(cut="tree_birch_cut", ground=0, height=5.6, bend=.055, extra={"girth": .13, "bark_v": round(BARK_V, 4), "bark_deep": 1.7}),
        "tree_birch_dead_wood": dict(cut="tree_birch_cut", ground=0, height=4.6, bend=.024, extra={"girth": .13, "bark_v": round(BARK_V / 1.5, 4), "bark_deep": 1.9})},
    scenes={"tree_birch": dict(looks=["birch_a", "birch_b", "birch_c"], butt="birch_butt", stump="birch_stump", girth=.13, sway=1.6, fx="birch", radius=.24, lying=(3.3, .36, 4.8), sheds={5: 26, TWIG: 8}, litter=0, litter_far=2.2),       # erba, non aghi: la chioma leggera lascia passare la luce
        "tree_birch_dead": dict(DRY, looks=["birch_dead_a", "birch_dead_b", "birch_dead_c"], hits=3, sway=1.2, icon="tree_dead", lying=(3.0, .13, 3.7), sheds={TWIG: 14}),
        "tree_birch_broken": dict(DRY, looks=["birch_broken_a", "birch_broken_b", "birch_broken_c"], keep_stump=True, hits=2, sway=.6, icon="tree_broken", lying=(1.0, .14, 1.5), sheds={TWIG: 6})})}

if __name__ == "__main__":
    os.makedirs(D, exist_ok=True); want = sys.argv[2:] or ["leaf", "wood", "live", "dead", "broken"]
    if "leaf" in want: frond.atlas([paint_spray(k[0]) for k in SPRAY], D)
    if "leaf" in want or "live" in want: cells = np.load(D + "/cells.npy"); trunk.shrink(np.clip(cells, 0, 1), (1024, 512)).save(D + "/tree_birch_fronds.png"); LINES = kit.lines(cells, [(.30, .62, .88)] * 2 + [(.34, .74)] * 2)
    if "wood" in want: finish(trunk.paint(FOOT, bark, moss=MOSS, root="5d5249")).save(D + "/tree_birch_wood.png"); cut.paint_cut(FLESH).save(D + "/tree_birch_cut.png")
    if "live" in want:
        for name, m in (("stump", kit.piece(cut.top(.13), FOOT)), ("butt", kit.piece(cut.butt(.13)))): kit.glb(f"{D}/tree_birch_{name}.glb", [("legno", m)], "TreeBirch"); print(name.upper(), "tris", len(m.f))
        for seed in SHAPE: T, *shape = grow(seed); S = shade(T, *shape); kit.glb(f"{D}/tree_birch_{chr(96 + seed)}.glb", [("fronde", T.leaf), ("legno", T.wood)], "TreeBirch"); A = np.array(T.leaf.p + T.wood.p); print(f"BETULLA {seed}: tris {len(T.leaf.f)} + {len(T.wood.f)} = {len(T.leaf.f) + len(T.wood.f)}, carte {len(T.cards)}, misura {np.ptp(A, axis=0).round(2)}, foglie da {min(q[2] for q in T.leaf.p):.2f} m, luce {S.min():.2f}-{S.max():.2f}")
    if "dead" in want or "broken" in want:
        crust(finish(trunk.paint(DEAD, lambda k: bark(k, 17), over=torn, moss=(.80, "31341f", "5f5c3a"), root="5d5249"), WHITE_D, LIMB_D, ("857b6e", "796f64", "62564c", "50433b", "57473c"), 17)).save(D + "/tree_birch_dead_wood.png"); m = kit.piece(cut.top(.13), DEAD); kit.glb(f"{D}/tree_birch_dead_stump.glb", [("legno", m)], "TreeBirch"); print("CEPPO SECCO tris", len(m.f))
        for name, make in HUSKS.items():
            for i, one in enumerate(make): kit.glb(f"{D}/tree_birch_{name}_{chr(97 + i)}.glb", [("legno", one().wood)], "TreeBirch")
