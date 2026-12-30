"""Quercia vecchia di secoli: mazzetti di foglie secche ancora attaccate, corteccia a solchi, tronco basso che si apre in rami enormi e contorti. Viva
(`oak`) e spoglia (`oak_bare`) hanno lo stesso piede; ognuna il suo ceppo.
  python oak.py <cartella> [--only=leaves,bark,stump,live,bare]   (`live` vuole le foglie già fatte)
Scrive cells.npy e tree_oak_leaves.png (foglie), tree_oak_wood.png e tree_oak_bare_wood.png (cortecce), tree_oak_cut.png, tree_oak_a/b.glb,
tree_oak_bare_a/b.glb, i due ceppi e il fondo del tronco. Poi: python into_game.py <cartella> oak oak."""
import math, sys
import kit, trunk, cut, frond, snag
import numpy as np
from PIL import Image
from kit import UP, unit
from trunk import rgb, step, blur, fbm, lamp, plates, cubic, Foot
D = sys.argv[1] if len(sys.argv) > 1 else "."

# --- foglie: mazzetti dipinti dall'alto, piu' grandi del vero perche' i lobi si leggano da tredici metri ----------------------
LOBES = [(0, .010), (.07, .016), (.115, .070), (.155, .072), (.20, .030), (.28, .125), (.34, .138), (.395, .058), (.48, .195), (.56, .208), (.615, .092), (.70, .238), (.78, .228), (.825, .122), (.895, .168), (.945, .128), (.98, .062), (1.0, .0)]      # lungo la foglia, mezza larghezza
LOBES = cubic(np.array(LOBES), np.arange(len(LOBES), dtype=float), np.linspace(0, len(LOBES) - 1, 45)); LOBES[:, 1] = LOBES[:, 1].clip(0)
RUST = ("4f3924", "71492b", "835f37", "644f36", "5e5d39", "7e6a43")                        # bruno, ruggine, cuoio, nocciola, oliva, ocra
MIX = ((.18, .46, .24, .08, .02, .02), (.28, .28, .10, .26, .04, .04), (.30, .10, .02, .46, .06, .06), (.06, .08, .06, .28, .32, .20))     # quante di ognuna in ogni cella: due ruggine, una bruna, una ancora oliva
def leaf(cell, o, d, n, l, r, mix):
    """una foglia secca: nasce in `o`, va verso `d` con la faccia a `n`; piegata lungo la nervatura, punta e orli arricciati"""
    d = unit(d); n = unit(n - d * (n @ d)); s = np.cross(d, n); fold, curl, twist, wave, ph = r.uniform(.10, .55), r.uniform(-.55, .20), r.normal(0, .22), r.uniform(.010, .030), r.uniform(0, 6.28, 2); stalk = .10; wide = r.uniform(.92, 1.14)
    base = rgb(r.choice(RUST, p=mix)); base = base * np.array([.93, .98, .90]) * r.uniform(.84, 1.18);      # meno rosso e meno blu: cuoio, che sotto la luce fredda non vira al viola
    edge = base * np.array([.74, .70, .72]); rib = base * .72 + rgb("a8865c") * .24
    mid = lambda t: o + d * l * (stalk + (1 - stalk) * t) + n * l * (curl * t * t * .45); rows = []
    for t, w in LOBES:
        c = mid(t); q = [c]
        for g in (-1, 1): e = unit(s * g + n * twist * t); x = w * wide * l; ahead = .16 * w * l; q.append(c + e * x + d * ahead + n * (fold * x + wave * l * math.sin(17 * t + ph[(g + 1) // 2])))
        rows.append(q)
    for a, b in zip(rows[:-1], rows[1:]):
        for g in (1, 2): cell.tri([a[0], a[g], b[g]], [base, edge, edge]); cell.tri([a[0], b[g], b[0]], [base, edge, base])
    up = n * l * .012
    for i in range(0, 42, 6): cell.tri([mid(i / 44) + up - s * l * .011 * (1 - i / 50), mid(i / 44) + up + s * l * .011 * (1 - i / 50), mid((i + 6) / 44) + up], [rib] * 3)
    for t, w in ((.33, .115), (.54, .175), (.75, .195)):                     # nervature nei lobi
        for g in (-1, 1): c = mid(t - .10) + up; e = mid(t) + unit(s * g) * w * wide * l * .82 + n * fold * w * l * .82 + d * .1 * w * l + up; k = unit(np.cross(e - c, n)) * l * .007; cell.tri([c - k, c + k, e], [rib * .92] * 3)
    for a, b in ((o, mid(0)),):
        for t in frond.rod(a, b, l * .013): cell.tri(t, [rib * .9] * 3)
    return mid(.52), d, l

#        stelo fino a, foglie in punta (quante, lunghe), rametti di lato (y, lato, angolo, lungo, quante foglie, lunghe), foglie sole (y, lato, angolo, lunghe), seme
TWIGS = [(.64, 6, .33, [(.15, 1, 50, .17, 4, .25), (.27, -1, 54, .19, 4, .27), (.43, 1, 50, .15, 4, .26)], [(.09, -1, 62, .22), (.50, -1, 70, .26)], 4), (.68, 6, .30, [(.12, -1, 46, .17, 4, .24), (.25, 1, 52, .18, 4, .26), (.42, -1, 50, .15, 3, .25)], [(.18, 1, 60, .22), (.36, -1, 66, .24), (.55, 1, 68, .25)], 15),
    (.62, 5, .32, [(.18, -1, 48, .18, 4, .25), (.33, 1, 54, .17, 4, .26)], [(.10, 1, 60, .22), (.27, -1, 64, .24), (.48, -1, 70, .26)], 27), (.66, 6, .31, [(.14, 1, 48, .18, 4, .25), (.30, -1, 52, .18, 4, .26), (.46, 1, 52, .13, 3, .25)], [(.22, 1, 62, .22), (.40, 1, 66, .22)], 38)]
def bunch(k):
    """un ramoscello: mazzetti di foglie in cima e sui rametti, vuoti in mezzo"""
    top, n, long, sides, alone, seed = TWIGS[k]; r = np.random.default_rng(seed); cell = frond.Cell(); put = []; bark = rgb("5a4738"); O = np.zeros(3)
    def stalk(a, b, w, m):
        for i in range(m): p, q = a + (b - a) * i / m, a + (b - a) * (i + 1) / m; [cell.tri(t, [bark * r.uniform(.85, 1.1)] * 3) for t in frond.rod(p, q, w * (1 - .5 * i / m))]
    def add(o, a, l, z, tip, up=0.0):
        """una foglia da `o`, girata di `a` gradi: più corta se uscirebbe dalla cella"""
        a = math.radians(a); d = np.array([math.sin(a), math.cos(a), z]); room = (.306 - abs(o[0]) if d[0] * o[0] >= 0 else .306 + abs(o[0])) / max(abs(d[0]), .01); l = min(l, room)
        if l > .13: put.append(leaf(cell, o + UP * up, d, np.array([math.sin(a) * tip, math.cos(a) * tip, 1]), l, r, MIX[k]))
    def tuft(o, a0, n, long, wide):
        """un mazzetto: prima le foglie basse di lato, sopra quelle dritte"""
        w = np.linspace(-1, 1, n) if n > 1 else np.zeros(1)
        for i, q in enumerate(w[np.argsort(-np.abs(w))]): add(o, a0 + q * wide + r.normal(0, 8), long * (1 - .20 * abs(q)) * r.uniform(.84, 1.10), r.uniform(-.10, .12), r.uniform(-.1, .4), .010 * i)
    stalk(O - [0, .05, 0], np.array([0, top, 0]), .0125, 10)
    for y, g, a, l in alone: add(np.array([0, y, -.01]), g * (a + r.normal(0, 5)), l, r.uniform(-.1, .1), .1)
    for y, g, a, l, m, ll in sides: o = np.array([0, y, 0]); a = g * (a + r.normal(0, 4)); q = math.radians(a); e = o + np.array([math.sin(q), math.cos(q), r.uniform(-.05, .15)]) * l; stalk(o, e, .0075, 4); tuft(e, a * .72, m, ll, 88)
    e = np.array([0, top, 0]); tuft(e - [0, .02, 0], 0, n, long, 106); add(e - [0, .07, -.05], r.uniform(-25, 25), long * .66, .10, .1)
    c, a, raw = cell.done(500, .02); return (c, a, *frond.laid(cushions(put, raw, seed)))

def snug(cells):
    """il contorno stretto delle quattro celle, come kit.lines ma con le quote scelte da sole: un mazzetto è largo in cima, non a punta"""
    out = []
    for i in range(4):
        cell = lambda snow: cells[i // 2 * kit.CH:(i // 2 + 1) * kit.CH, (i % 2 + 2 * snow) * kit.CW:(i % 2 + 2 * snow + 1) * kit.CW, 3]; a = np.maximum(cell(0), (cell(1) > .12) * 1.0) > .5; ys, xs = np.nonzero(a); y = kit.Y1 - (ys + .5) / kit.CH * (kit.Y1 - kit.Y0); x = np.abs((xs + .5) / kit.CW * 2 * kit.X - kit.X); best = (9,)
        for c0 in (.16, .22, .28, .34):
            for c1 in (.70, .76, .82, .88):
                rows = [kit.Y0, c0, c1, float(y.max()) + .012]
                for w0 in np.arange(.14, .335, .02):
                    for w1 in np.arange(.14, .335, .02):
                        q = [.03, w0, w1, .015]; area = sum((q[j] + q[j + 1]) * (rows[j + 1] - rows[j]) for j in range(3))
                        if area < best[0] and (x > np.interp(y, rows, q)).mean() < .018: best = (area, rows, [float(w0), float(w1)])
        out.append((best[1], best[2], best[0], float(a.mean() * 2 * kit.X * (kit.Y1 - kit.Y0))))
    print("CONTORNO", [("carta", round(l[2], 3), "piena", round(l[3], 3)) for l in out]); return out

def cushions(put, raw, seed):
    """la neve sulle foglie: ognuna la sua cupola lungo la nervatura, gli orli restano scoperti e si vede la ruggine. Come frond.snow: colmi e pieghe, spessore"""
    CW, CH, X, Y0, Y1 = frond.CW, frond.CH, frond.X, frond.Y0, frond.Y1; r = np.random.default_rng(seed + 50); gx, gy = np.meshgrid(np.arange(CW) + .5, np.arange(CH) + .5); n = lambda s, q: frond.noise((CH, CW), s, seed + q)
    x = gx / CW * 2 * X - X + .010 * n(34, 0) + .006 * n(15, 1); y = Y1 - gy / CH * (Y1 - Y0) + .010 * n(34, 2) + .006 * n(15, 3); H = np.zeros((CH, CW))
    def lump(c, d, half, rho, amp):
        nonlocal H; d = unit(np.array(d[:2])); t = ((x - c[0]) * d[0] + (y - c[1]) * d[1]).clip(-half, half); e = np.hypot(x - c[0] - d[0] * t, y - c[1] - d[1] * t) / rho; q = (np.sqrt(np.clip(1 - e * e, 0, 1)) * .74 + .26 * np.exp(-1.7 * e * e)) * amp * (1 - .22 * np.abs(t / max(half, .01))); H = np.log(np.exp(17 * H) + np.exp(17 * q)) / 17
    for c, d, l in put: lump(c, d, l * r.uniform(.20, .30), l * r.uniform(.15, .21), r.uniform(1.10, 1.30) if r.random() < .34 else r.uniform(.55, .90))      # una foglia su tre si carica per prima, a chiazze: tutte uguali, la prima neve sarebbe a puntini
    q = .10
    while q < .72: lump((r.normal(0, .02), q), (r.normal(0, .2), 1), r.uniform(.03, .08), r.uniform(.055, .085), r.uniform(.6, 1.0)); q += r.uniform(.12, .18)
    H -= math.log(2) / 17; near = np.clip((frond.blur(raw, 9) - .34) / .30, 0, 1); near = near * near * (3 - 2 * near); A = ((H + .045 * n(14, 4) * np.clip(H * 3, 0, 1) + .03 * n(40, 5)) * near); A = ((A - .16) / .84).clip(0, 1)
    wide = np.clip((frond.blur(raw, 15) - .40) / .28, 0, 1); A = np.maximum(A, (.28 + .22 * n(34, 6)) * wide * wide * (3 - 2 * wide))      # e sotto uno strato largo e sottile, che esce a neve alta e unisce il mazzetto in un cuscino
    fold = np.clip(.62 + 1.9 * (frond.blur(A, 3) - frond.blur(A, 17)) + .34 * (A - .45), 0, 1); return frond.blur(fold, 2), frond.blur(A, 1.5)

# --- piede e corteccia ------------------------------------------------------------------------------------------------------
GIRTH = .36; W = GIRTH / .19; BARK_V = .37                         # raggio alla tacca; quanta texture passa in un metro di tronco
TOP = 1.78; S_ = lambda z: 1 - (TOP - z) * BARK_V                  # in cima alla texture il tronco sta aprendosi nei rami: da lì in su la corteccia si specchia
#         angolo  lungo  mezza larghezza (per W)  cresta  piega
ROOTS = [(-126, .76, .132, .360, -.17), (-71, .58, .118, .300, .12), (-14, .80, .136, .370, .20), (42, .56, .110, .270, -.10), (100, .68, .120, .310, .15), (170, .82, .136, .365, -.21)]
STEM = [(.42, .398, S_(.42)), (.56, .369, S_(.56)), (.68, .360, S_(.68)), (.80, .352, S_(.80)), (1.05, .342, S_(1.05)), (1.35, .338, S_(1.35)), (TOP, .345, 1.0)]
#        lungo la radice (1 = punta): mezza larghezza, cresta, fianco; la valle accanto: raggio, quota; dove cade nella texture; quanto segue il suolo
ALONG = [(1.0, .03, -.18, -.075, .52, -.060, .0, 1), (.87, .13, .055, -.010, .485, -.022, .10, 1), (.74, .27, .165, .003, .440, .004, .15, 1), (.60, .43, .285, .006, .385, .012, .20, 1), (.47, .58, .41, .013, .330, .026, .25, 1), (.34, .71, .56, .026, .283, .060, .30, .92), (.22, .82, .74, .048, .245, .115, .35, .80)]
#        radici minori: da quale radice, a che punto, da che lato, angolo, lunga, mezza larghezza
FORKS = [(0, .50, 1, 26, .66, .070), (2, .44, -1, 30, .74, .078), (3, .42, 1, 34, .50, .062), (5, .52, 1, 27, .68, .074)]
class Flare(Foot):
    """il piede comune, ingrandito per un tronco così grosso, mostrerebbe lati dritti: qui le radici hanno sette anelli, ondeggiano, si assottigliano
    fino a sparire e qualcuna si divide"""
    def way(s, k):
        _, L, w, h, b = s.roots[k]; a = math.radians(s.roots[k][0]); d = np.array([math.cos(a), math.sin(a)]); q = np.array([-d[1], d[0]]); at = lambda x: d * (.285 + (L - .285) * x) + q * (b * x * x + .030 * math.sin(3.0 * math.pi * x + k)); return at, lambda x: unit((at(x + .02) - at(x - .02)) @ np.array([[0, 1], [-1, 0]]))
    def net(s):
        NR = s.nr; A = [math.radians(r[0]) for r in s.roots]; after = lambda k: A[(k + 1) % NR] + (2 * math.pi if k == NR - 1 else 0); stem, rootness, at = super().net(); ring, g = [], []
        for t, wide, crest, flank, low, zz, *_ in ALONG:
            row = []
            for k, (_, L, w, h, b) in enumerate(s.roots):
                c, n = s.way(k)[0](t), s.way(k)[1](t); m = (A[k] + after(k)) / 2 + .06 * math.sin(5 * k); r = low * (1 + .10 * math.sin(3.7 * k + 3.5 * (1 - t))); row += [[*(c - n * w * wide), flank], [*c, h * crest], [*(c + n * w * wide), flank], [r * math.cos(m), r * math.sin(m), zz]]
            ring.append(row); g.append([.55, 1, .55, 0] * NR)
        return np.concatenate([np.array(ring) * [s.wide, s.wide, 1], stem[4:]]), np.concatenate([g, rootness[4:]]), np.concatenate([[q[6] for q in ALONG], [.42], at[5:]])
    def mesh(s, top=99.0, fine=99):
        """punti, normali, uv, peso del suolo, facce; l'anello più alto è l'ultimo"""
        ring, _, at = s.net(); n = 4 * s.nr; cu = s.cols(); m = len(ALONG); ring = ring[:m + 1 + sum(z <= top for z, _, _ in s.stem)]; hug = [q[7] for q in ALONG] + [.35] + [0] * len(s.stem); P, UV, G, F = [], [], [], []
        for k, t0, g, a, L, w in FORKS:                               # sta aperta sotto come le altre, e prende la texture della sua radice madre
            prof = lambda i: float(np.interp(t0, [q[0] for q in ALONG][::-1], [q[i] for q in ALONG][::-1])); n_ = s.way(k)[1](t0); o, d = (s.way(k)[0](t0) + n_ * g * .45 * s.roots[k][2] * prof(1)) * s.wide, -n_ @ np.array([[0, 1], [-1, 0]]); h = s.roots[k][3] * prof(2); a *= g; i0 = len(P)
            for j, (x, wide, crest, v) in enumerate(((0, .9, .72, .30), (.34, .74, .46, .24), (.64, .44, .24, .18), (.86, .18, .05, .11), (1.0, .03, -.40, .02))):
                f = math.radians(a * (.55 + 1.1 * x - .5 * x * x) + 9 * math.sin(4.4 * x + k)); y = np.array([d[0] * math.cos(f) - d[1] * math.sin(f), d[0] * math.sin(f) + d[1] * math.cos(f)]); q = np.array([-y[1], y[0]]); c = o + y * L * x
                for e, z, u in ((-1, .004 - .05 * x ** 4, 0), (0, h * crest, 1), (1, .004 - .05 * x ** 4, 2)): P.append([*(c + q * e * w * wide), z]); UV.append((cu[4 * k + u], 1 - v)); G.append(1)
                if j: a_, b_ = i0 + 3 * j - 3, i0 + 3 * j; F += [f_ for e in (0, 1) for f_ in ([a_ + e, b_ + e, b_ + e + 1], [a_ + e, b_ + e + 1, a_ + e + 1])]
        rows = []
        for i, line in enumerate(ring):
            rows.append(len(P))
            for j in list(range(n)) + [0]: P.append(line[j]); G.append(hug[i]); UV.append((cu[j] + (1 if len(P) - 1 == rows[-1] + n else 0), max(1 - at[i], .010)))
        for a, b in zip(rows[:-1], rows[1:]): F += [f for j in range(n) for f in ([a + j, a + j + 1, b + j + 1], [a + j, b + j + 1, b + j])]
        P = np.array(P); T = P[np.array(F)]; fn = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]); turn_ = fn[:, 2] < 0; low = T[:, :, 2].max(1) < .40; F = [f[::-1] if x and y else f for f, x, y in zip(F, turn_, low)]; fn[turn_ & low] *= -1; N = np.zeros_like(P)
        for f, k in zip(F, fn): N[f] += k
        for a in rows: N[a] = N[a + n] = N[a] + N[a + n]          # la cucitura non si vede
        N = unit(N); low = P[:, 2] < .02; N[low] = unit(N[low] * .35 + [0, 0, 1]); return P, N, UV, np.array(G, float), F
OAK = Flare(ROOTS, STEM, wide=W, ribs=.055, size=(512, 512))
ANG = lambda k: np.arctan2(k.P[..., 1], k.P[..., 0])
off = lambda a, b: (a - b + math.pi) % (2 * math.pi) - math.pi
A = [math.radians(q[0]) for q in ROOTS]; TURN = [q for k in range(6) for q in (A[k] - .22, A[k], A[k] + .22, (A[k] + (A[k + 1] if k < 5 else A[0] + 2 * math.pi)) / 2)]; TURN.append(TURN[0] + 2 * math.pi)      # l'angolo di ogni colonna della texture
COL = lambda a: float(np.interp((a - TURN[0]) % (2 * math.pi) + TURN[0], TURN, OAK.cols()))
MOSSY = math.radians(188); HOLE = (A[1], 1.38, .066, .135)        # da che lato il tronco è muschioso; la cavità: angolo, quota (dove c'è un punto della maglia), mezza larghezza, mezza altezza
POCKET, BARE = (.005, .110, .915, .993), (.125, .300, .915, .993)      # dove stanno nella texture la cavità e il legno nudo delle rotture: sotto la punta delle radici, dove c'è solo suolo

def furrows(k, tones=("5b4735", "836e56", "6f4e35", "33271c")):
    """corteccia di quercia vecchia: creste grosse e lunghe che si dividono e si ritrovano, solchi neri e profondi, spaccature di traverso"""
    N, r, H, W_ = k.N, k.r, k.H, k.W; warp = N(30, 1) * .075 + N(10, 2) * .030 + N(4, 9) * .008; up = k.ln[:, None] + N(18, 3) * .022
    e1, w1, n1 = plates(k.coat((.060, .30), warp, up), 15000, .78, r, (330, 90)); e2, w2, n2 = plates(k.coat((.034, .062), warp, up), 40000, .74, r, (80, 56))
    open_ = .42 + .50 * step(-.9, 1.0, N(24, 31) + .6 * N(8, 32)); edge = np.clip(e1 / open_, 0, 1); block = np.clip(e2 / .30, 0, 1); rise = r.random(n1)[w1]; chip = r.random(n2)[w2]
    grain = blur(np.repeat(r.normal(size=(H // 10 + 1, W_)), 10, 0)[:H], 1.1, (False, True)); grain /= grain.std(); rough = N(2.2, 7)
    top = edge ** .62; h = top * (.66 + .34 * rise) + (.13 * (chip - .5) + .11 * block) * top + .035 * grain * top + .035 * rough; lit = lamp(blur(h, 1.3, (False, True)), 6.5)
    low, pale, warm, dark = map(rgb, tones); tone, hue = r.random(n1)[w1], r.random(n1)[w1]; c = low + (pale - low) * (np.clip(.10 + .62 * top * tone + .42 * top ** 3, 0, 1))[..., None]; c = c * (.88 + .24 * chip)[..., None]
    c = np.where((hue > .74)[..., None], c * .68 + warm * .32, c) * (1 + .06 * grain)[..., None]; crack = 1 - (1 - np.clip(edge * 1.55, 0, 1)) * (.55 + .45 * step(-1.2, .4, N(26, 33))); crack = blur(crack * (.72 + .28 * block), .9, (False, True))[..., None]
    c = c * (.58 + .54 * lit)[..., None] * (.42 + .58 * crack) + dark * (1 - crack) * .60; return c, lit, edge, chip, crack

def years(k, c, lit, moss=.90):
    """il lato muschioso, che sui rami bassi è il dorso"""
    P, z = k.P, k.z; a = ANG(k); fuzz = fbm(P * 60, 31); d = np.abs(off(a, MOSSY)) / .80; m = step(.40, .78, 1.10 - d - .10 * step(.9, 1.5, z) + 1.15 * (fbm(P * [9, 9, 5], 91) - .5) + .30 * (fuzz - .5) + .16 * (lit - .7)) * step(.25, .50, z) * moss
    mc = rgb("32351f") * (1 - fuzz)[..., None] + rgb("686a3c") * fuzz[..., None]; mc = mc * (.70 + .46 * fbm(P * 22, 41, 2) + .16 * lit)[..., None]; return c * (1 - m)[..., None] + mc * m[..., None]

def spare(im, callus="604d3a", wood=("4a3a2c", "9c8468")):
    """nei due angoli liberi: la cavità vista di fronte (orlo rimarginato che gira attorno al buco, dentro buio) e il legno nudo, fibre in verticale"""
    p = np.asarray(im).copy(); H, W_ = p.shape[:2]; box = lambda b: (slice(int(b[2] * H), int(b[3] * H) + 1), slice(int(b[0] * W_), int(b[1] * W_) + 1)); put = lambda b, c: p.__setitem__((*box(b), slice(0, 3)), (c.clip(0, 1) * 255).round().astype(np.uint8)); r = np.random.default_rng(3)
    s = p[box(POCKET)].shape; y, x = np.mgrid[-1:1:s[0] * 1j, -1:1:s[1] * 1j]; w = np.arctan2(y, x); q = np.hypot(x, y) * 1.02; g = .5 + .5 * np.cos(q * 30 + 1.2 * np.sin(3 * w)); lip = rgb(callus) * (.62 + .20 * g + .30 * step(1.0, .6, q) + .10 * np.sin(9 * w))[..., None]; inside = step(.56, .47, q)
    put(POCKET, lip * (1 - inside)[..., None] + rgb("1c140e") * (.55 + .8 * step(.0, .5, q))[..., None] * inside[..., None])
    s = p[box(BARE)].shape; f = blur(r.normal(size=(1, s[1])), .8, (True, True)); f = np.repeat(f / f.std(), s[0], 0) + .4 * blur(r.normal(size=s[:2]), 1.2, (True, True)) / .25; lo, hi = map(rgb, wood); put(BARE, lo + (hi - lo) * np.clip(.52 + .26 * f, 0, 1)[..., None]); return Image.fromarray(p, "RGBA")

# --- crescita ---------------------------------------------------------------------------------------------------------------
turn = lambda v, ax, a: v * math.cos(a) + np.cross(ax, v) * math.sin(a) + ax * (ax @ v) * (1 - math.cos(a))
class Bough:
    """un ramo: passa per i suoi gomiti senza spigoli. `flex` = quanto è molle all'attacco e in punta"""
    def __init__(s, pts, rads, phase, flex):
        p = np.array(pts); k = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))]); s.L = k[-1]; s.k = k / k[-1]; q = np.linspace(0, 1, 161); s.tab, s.q, s.rads, s.phase, s.flex = cubic(p, s.k, q), q, np.array(rads, float), phase, flex
        w = .75 * s.rads.max() / s.L * 160; n = int(3 * w) + 1; g = np.exp(-(np.arange(-n, n + 1) / w) ** 2 / 2); g /= g.sum(); a, z = s.tab[:1], s.tab[-1:]; far = np.concatenate([2 * a - s.tab[1:n + 1][::-1], s.tab, 2 * z - s.tab[-n - 1:-1][::-1]]); s.tab = np.stack([np.convolve(far[:, i], g, "valid") for i in range(3)], 1)      # più è grosso, più i gomiti sono larghi
    def at(s, t): return np.array([np.interp(t, s.q, s.tab[:, i]) for i in range(3)]) + (s.tab[-1] - s.tab[-2]) * 160 * max(t - 1, 0)
    def go(s, t): return unit(s.at(min(t + .012, 1)) - s.at(max(t - .012, 0)))
    def rad(s, t): return float(np.interp(t, s.k, s.rads))
    def soft(s, t): return s.flex[0] + (s.flex[1] - s.flex[0]) * min(max(t, 0), 1)
    def steps(s, t0, n, t1=1.0, stiff=2.0):
        """dove mettere `n` anelli da `t0`: fitti nei gomiti, radi dove va dritto"""
        q = np.linspace(t0, t1, 90); d = np.array([s.go(t) for t in q]); m = np.concatenate([[0], np.cumsum(np.arccos(np.clip((d[1:] * d[:-1]).sum(1), -1, 1)) + stiff * s.L * np.diff(q))]); return list(np.interp(np.linspace(0, m[-1], n), m, q))

def zip_(a, b, i0, j0):
    """facce fra due anelli con quanti lati si vuole: `a`, `b` = dove sta ogni punto sul giro, 0-1"""
    i = j = 0; F = []
    while i < len(a) - 1 or j < len(b) - 1:
        if j == len(b) - 1 or (i < len(a) - 1 and a[i + 1] + a[i] <= b[j + 1] + b[j]): F.append([i0 + i, i0 + i + 1, j0 + j]); i += 1
        else: F.append([i0 + i, j0 + j + 1, j0 + j]); j += 1
    return F
SIDES = lambda r: 10 if r > .13 else 8 if r > .080 else 6 if r > .042 else 5 if r > .025 else 4 if r > .014 else 3

class Oak(snag.Snag):
    band = (.02, .50)                             # la corteccia del fusto, dalla cima alle radici: sui rami va su e giù
    def limb(s, b, ts, light, uc=.5, flip=1, first=None, stem=None, mouth=(), knobs=(), dry=0.0, sides=SIDES, rate=1.0, shut=True):
        """un ramo lungo `b`, un anello a ogni `ts`; se l'ultimo è prima di 1, là c'è la punta. `uc` = quale colonna della texture sta sul dorso; `first` = continua da un
        anello che c'è già (punti, normali, u, v); `mouth` = i primi anelli, dentro il legno da cui esce: verso, centro, largo, alto sopra, alto sotto, quanto prende la
        luce di quel legno, e da che parte guarda lì; `knobs` = gobbe (centro, raggio, quanto)"""
        r = s.r; ts = list(ts); r0 = b.rad(.2); span = flip * min(max(r0 / GIRTH, .13), .48); k0 = rate * (1 + .8 * max(1 - r0 / .17, 0)) * BARK_V; lo, hi = s.band; v0 = r.uniform(lo, hi) if first is None else 2 * lo - first[3]; P, C, F, UV, rows, out_ = [], [], [], [], [], []
        far = 0.0; prev = b.at(ts[0]); d = b.go(ts[0]); g = unit(UP - d * (UP @ d)) if abs(d[2]) < .96 else unit(np.cross(d, [1, 0, 0])); wave = lambda q: lo + (hi - lo) * abs((q + 1) % 2 - 1); N0 = None
        if first is not None: P0, N0, U0, V0 = first; P += [np.array(q) for q in P0]; UV += [(u, V0) for u in U0]; C += [[light(0), 0, b.soft(0), 1]] * len(P0); rows.append((0, list(U0))); out_ += [unit(q) for q in N0]; ts = ts[1:]
        for n, t in enumerate(ts):
            c, q, wide, hi_, lo_ = b.at(t), b.go(t), 1.0, 1.0, 1.0
            if n < len(mouth): q, c, wide, hi_, lo_ = mouth[n][:5]
            far += np.linalg.norm(c - prev); prev = c; g = unit(g - q * (g @ q)); up = UP - q * (UP @ q); m = np.linalg.norm(up); g = unit(g + up * .30) if m > .25 and stem is None else g; e = np.cross(g, q); R = b.rad(t); k = sides(R * wide); u = [j / k for j in range(k + 1)]; i0 = len(P); lit = light(t); dy = dry(t) if callable(dry) else dry; v = wave((v0 - lo + far * k0) / (hi - lo))
            for q_ in u:
                a = (stem(q_) if stem else (q_ - .25) * 2 * math.pi); o = e * math.cos(a) * wide + g * math.sin(a) * (hi_ if math.sin(a) > 0 else lo_); x = c + o * R; o = unit(o); x = x + o * sum(h * math.exp(-(((x - z) / w) ** 2).sum()) for z, w, h in knobs); P.append(x); out_.append(o); UV.append((q_ if stem else uc + (q_ - .5) * span, v)); C.append([lit, dy, b.soft(t), .2 + .8 * min(R / .032, 1)])
            rows.append((i0, u))
        for (i0, a), (j0, c) in zip(rows[:-1], rows[1:]): F += zip_(a, c, i0, j0)
        t = ts[-1]; end = [np.array(q) for q in P[rows[-1][0]:]]
        if shut: c = b.at(1) if t < .985 else b.at(t) + b.go(t) * b.rad(t) * 1.1; i0, u = rows[-1]; P.append(c); out_.append(b.go(t)); UV.append((uc, wave((v0 - lo + (far + .05) * k0) / (hi - lo)))); C.append([*C[-1][:2], b.soft(1), .2 + .8 * min((b.rad(t) if t >= .985 else .002) / .032, 1)]); F += [[i0 + j, i0 + j + 1, len(P) - 1] for j in range(len(u) - 1)]
        X, O = np.array(P), np.array(out_); T = X[np.array(F)]; fn = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]); fn[(fn * O[np.array(F)].sum(1)).sum(1) < 0] *= -1; N = np.zeros_like(X)
        for f, q in zip(F, fn): N[f] += q
        for i0, u in rows: j = i0 + len(u) - 1; N[i0] = N[j] = N[i0] + N[j]
        N = N / np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-12)
        if first is not None: N[:len(N0)] = N0
        for (i0, u), m in zip(rows, mouth):                              # l'attacco prende la luce del legno da cui esce: non si vede dove comincia
            for j in range(i0, i0 + len(u)) if m[5] else (): N[j] = unit(N[j] * (1 - m[5]) + m[6](P[j]) * m[5])
        for i, c in enumerate(C): C[i] = [c[0] * (.70 + .30 * max(N[i][2], -.3)), *c[1:]] if first is None or i >= len(N0) else c
        s.wood.add(P, list(N), UV, [(b.phase, 0)] * len(P), C, F); s.bones.extend((b.at(q), b.rad(q)) for q in np.linspace(ts[0], ts[-1], max(int(b.L / .012), 8))); return end

    def pocket(s, axis, thick, a, z, w, h):
        """la cavità: orlo gonfio che esce dalla corteccia, buco vero dietro; il tronco lì dietro è già incavato"""
        n = np.array([math.cos(a), math.sin(a), 0]); e = np.array([-n[1], n[0], 0]); T = thick(z) + .058; o = axis(z) + n * T; K = 11; P, N, UV, C = [], [], [], []; u, v = (POCKET[0] + POCKET[1]) / 2, (POCKET[2] + POCKET[3]) / 2; ru, rv = (POCKET[1] - POCKET[0]) / 2 * .96, (POCKET[3] - POCKET[2]) / 2 * .96
        for q, out, tilt, lit in ((2.05, -.036, .5, 1.0), (1.62, -.004, .4, 1.0), (1.22, .010, .0, .96), (.98, -.012, -1.2, .55), (.55, -.080, -.6, .10)):
            for j in range(K + 1):
                f = 2 * math.pi * j / K; k = q * (1 + .08 * math.sin(3 * f + 1) + .05 * math.sin(5 * f)); x, y = math.cos(f) * w * k * (1 - .20 * math.sin(f)), math.sin(f) * h * k; P.append(o + e * x + UP * y + n * (out - x * x / (2 * T) - .05 * (y / h / 2) ** 2)); N.append(n + (e * math.cos(f) + UP * math.sin(f)) * tilt); UV.append((u + math.cos(f) * ru * q / 2.05, v - math.sin(f) * rv * q / 2.05)); C.append([lit * (1 - (.45 * max(math.sin(f), 0) if tilt < 0 else 0)), 0, 0, 1])
        P.append(o - n * .12); N.append(n); UV.append((u, v)); C.append([0, 0, 0, 1]); F = [t for i in range(4) for j in range(K) for t in ([i * (K + 1) + j, i * (K + 1) + j + 1, (i + 1) * (K + 1) + j + 1], [i * (K + 1) + j, (i + 1) * (K + 1) + j + 1, (i + 1) * (K + 1) + j])] + [[4 * (K + 1) + j, 4 * (K + 1) + j + 1, len(P) - 1] for j in range(K)]; s.wood.add(P, N, UV, [(0, 0)] * len(P), C, F)
    def stub(s, axis, thick, a, z, L, R, el, n=7):
        """un ramo grosso spezzato da tanto: moncone con la rottura a schegge"""
        h = np.array([math.cos(a), math.sin(a), 0]); T = thick(z); d = unit(h * math.cos(el) + UP * math.sin(el)); o = axis(z) + h * (math.sqrt(max(T * T - (1.4 * R) ** 2, 0)) - .02); m = axis(z) + h * T * 1.04 + UP * .06; b = Bough([o, m, m + d * L * .6 + UP * .02, m + d * L], [R, R, R * .84, R * .80], 0, (0, 0)); out = lambda p: unit((p - axis(p[2])) * [1, 1, 0])
        rim = s.limb(b, [0, b.k[1], .72, 1.0], lambda t: .62 + .38 * min(t / .5, 1), uc=.5, mouth=[(h, o, 1.42, 1.25, 1.7, .85, out), (unit(h * .5 + d * .5), m, 1.16, 1.1, 1.26, .40, out)], shut=False); w, k = s.wood, len(rim); jag = s.r.uniform(-.35, .35, k - 1); jag = np.append(jag, jag[0]); rim = [p + d * q * R for p, q in zip(rim, jag)]; w.p[-k:] = rim; u0 = len(w.uv)
        s.snap(rim, d, R * 1.7, s.r.uniform(0, 6.28), n, warm=.2); w.uv[u0:] = [(BARE[0] + .012 + (BARE[1] - BARE[0] - .024) * (u % 1), BARE[2] + .008 + (BARE[3] - BARE[2] - .016) * min(v / .28, 1)) for u, v in w.uv[u0:]]; w.c[u0:] = [[c[0], .25, 0, 1] for c in w.c[u0:]]

# le forme: seme, chioma (centro, semiassi), di quanto pende la testa del tronco, il ramo di mezzo punto per punto, gli altri (angolo, quota, salita in gradi,
# dove arriva: metri in fuori e quota, raggio), il moncone. Verso la camera (-90) i rami salgono: sotto si deve vedere il tronco
SHAPE = {"a": dict(seed=5, crown=((.05, .14, 3.72), (1.62, 1.36, 1.64)), head=(.03, .05), lead=[(.16, .10, 2.44), (-.08, .24, 2.92), (.22, .22, 3.50), (.02, .42, 4.10), (.24, .40, 4.74)],
        limbs=[(6, 1.84, 22, 1.34, 2.95, .165), (172, 1.90, 34, 1.265, 3.35, .150), (62, 1.92, 34, 1.19, 3.45, .128), (-54, 1.92, 50, .856, 3.95, .122), (-136, 1.86, 44, 1.04, 3.75, .134)], stub=(math.radians(-24), 1.60, .30, .078, .75)),
    "b": dict(seed=23, crown=((-.08, .14, 3.42), (1.72, 1.42, 1.50)), head=(-.06, .05), lead=[(-.22, .12, 2.40), (-.48, .12, 2.86), (-.26, .32, 3.36), (-.52, .34, 3.86), (-.40, .42, 4.40)],
        limbs=[(-176, 1.78, 14, 1.44, 2.75, .162), (20, 1.86, 32, 1.34, 3.25, .162), (112, 1.90, 34, 1.14, 3.30, .130), (-46, 1.90, 52, .97, 3.90, .136), (-116, 1.90, 54, .88, 3.85, .115)], stub=(math.radians(-14), 1.58, .26, .085, .55))}
FLOOR = lambda p: p[2] - max(2.30, 1.75 + 1.30 * max(-p[1], 0))      # sotto questa quota niente chioma: la camera guarda da sud, dall'alto

def crooked(r, o, d, end, n, zig):
    """gomiti da `o` a `end`: a ogni passo svolta dall'altra parte, si alza o si abbassa un po'"""
    p, d, g, L = [np.array(o)], unit(d), r.choice([-1, 1]), np.linalg.norm(end - o) * 1.10 / n
    for k in range(n):
        w = turn(unit(end - p[-1]), unit(UP + r.normal(0, .25, 3)), g * zig * r.uniform(.5, 1.3)) + UP * r.normal(0, .20); g = -g if r.random() < .82 else g; d = unit(w + d * (1.5 if k == 0 else .22)); p.append(p[-1] + d * L * r.uniform(.78, 1.24))
    return p
def way(r, o, d, spread, L, keep, room, lean):
    """da che parte va un ramo che nasce in `o` da un ramo che va verso `d`: dove c'è più posto, dentro la chioma"""
    far = keep[np.linalg.norm(keep - o, axis=1) > .16]; best = None
    for _ in range(36):
        q = unit(np.cross(d, r.normal(size=3))); a = math.radians(r.uniform(*spread)); v = unit(d * math.cos(a) + q * math.sin(a)); e, m = o + v * L, o + v * L * .55
        s = min(np.linalg.norm(far - e, axis=1).min(), .62) + .6 * min(np.linalg.norm(far - m, axis=1).min(), .34) + .9 * min(room(e), 0) - .30 * abs(v[2] - lean)
        if best is None or s > best[0]: best = (s, v)
    return best[1]

def bones(name, wide=1.0):
    """`wide` = quanto si apre. Lo scheletro: tronco, rami grossi, secondi, terzi. Ogni secondo ramo, coi suoi terzi, si muove e si scrolla per conto suo"""
    S = SHAPE[name]; r = np.random.default_rng(S["seed"]); (c, a) = map(np.array, S["crown"]); a = a * [wide, wide, 1]; room = lambda p: min((1 - np.linalg.norm((p - c) / a)) * a.min(), FLOOR(p))
    x, y = S["head"]; stem = Bough([(0, 0, 1.05), (0, 0, 1.42), (x * .5, y * .5, 1.82), (x, y, 2.03), (x * 1.2, y * 1.2, 2.17)], [.342, .338, .352, .300, .165], 0, (0, 0)); limbs, keep = [], []
    zs = stem.tab[:, 2]; axis = lambda z: np.append([np.interp(z, zs, stem.tab[:, i]) for i in (0, 1)], z); thick = lambda z: stem.rad(float(np.interp(z, zs, stem.q)))
    for az, z, el, out_, top, rad in S["limbs"]:
        az, el, out_ = math.radians(az), math.radians(el), out_ * wide; h = np.array([math.cos(az), math.sin(az), 0]); T = thick(z); d = h * math.cos(el) + UP * math.sin(el); o = axis(z) + h * (math.sqrt(max(T * T - (1.4 * rad) ** 2, 0)) - .02); m = axis(z) + h * T * 1.06 + UP * (.10 + .16 * math.sin(el)); pts = crooked(r, m, d, h * out_ + UP * top, 4, .62)
        b = Bough([o] + pts, rad * np.array([1.0, 1.0, .80, .62, .44, .25]), r.random(), (0, .34)); b.az, b.z, b.h = az, z, h; limbs.append(b); keep += [b.at(q) for q in np.linspace(0, 1, 40)]
    b = Bough([axis(1.86), axis(2.12) + UP * .03] + S["lead"], [.158, .154, .150, .128, .100, .066, .032], r.random(), (0, .34)); b.az, b.z, b.h = 0, 9, UP; limbs.append(b); keep += [b.at(q) for q in np.linspace(0, 1, 60)]      # il ramo di mezzo esce dalla cima
    seconds, thirds = [], []
    for b, first in [(b, 4 if b.z > 5 else 2 if b.z < 1.88 else 3) for b in limbs]:
        n = len(b.k) - 1
        for k in range(first, n + 1):
            for j in range(2 if k == n else 1 + (r.random() < .16 and k > first)):
                t = min(b.k[k] + (0 if j == 0 or k == n else r.uniform(-.09, .09)), .985); o = b.at(t); d = b.go(t); L = r.uniform(.62, .98) * (1 - .22 * (k == first)); v = way(r, o, d, (32, 78) if k < n else (14, 52), L, np.array(keep), room, .34); q = r.random(); R = min(b.rad(t) * .62, .052) * r.uniform(.86, 1.08)
                f = b.soft(t); x = Bough(crooked(r, o, v * .8 + d * .4, o + v * L, 3, .60), R * np.array([1.0, .74, .50, .24]), q, (f, f + .30)); x.kids = []; x.lip = 1 if t < .92 else .62; seconds.append(x); keep += [x.at(q_) for q_ in np.linspace(.15, 1, 22)]      # `lip`: in punta, dove il ramo finisce, la bocca larga spunterebbe
    for x in seconds:
        for k in (1, 2):
            t = min(x.k[k] + r.uniform(-.06, .06), .95); o = x.at(t); d = x.go(t); L = r.uniform(.30, .50); v = way(r, o, d, (34, 76), L, np.array(keep), room, .30); f = x.soft(t); y = Bough(crooked(r, o, v * .8 + d * .4, o + v * L, 2, .50), max(x.rad(t) * .60, .011) * np.array([1.0, .66, .32]), x.phase, (f, f + .30)); x.kids.append(y); thirds.append(y); keep += [y.at(q_) for q_ in np.linspace(.2, 1, 10)]
    return S, r, stem, axis, thick, limbs, seconds, thirds, np.array(c)

LIGHT = lambda z: float(np.interp(z, [-.1, .0, .10, .40, 1.1], [1.0, .92, .76, .96, 1.0]))
def timber(T, sk):
    """il legno grosso, uguale per la viva e la spoglia: piede, tronco, rami grossi"""
    S, r, stem, axis, thick, limbs, *_ = sk; P, N, UV, G, F = OAK.mesh(top=1.06, fine=99); w = 25; T.wood.add(P, N, UV, [(0, g) for g in G], [[LIGHT(p[2]), 0, 0, 1] for p in P], F); T.bones += [(axis(z), .30) for z in np.arange(0, 1.05, .02)]
    h = lambda a, z, k=1.0: np.array([math.cos(a) * thick(z) * k, math.sin(a) * thick(z) * k, 0]) + axis(z); ah, zh, *_ = HOLE
    knobs = [(h(ah, zh), np.array([.17, .17, .20]), .060), (h(ah, zh), np.array([.075, .075, .120]), -.36)] + [(h(b.az, b.z - .32), np.array([.17, .17, .40]), .055) for b in limbs[:-1]] + [(h(math.radians(a), z), np.array([q, q, q * 1.2]), k) for a, z, q, k in S.get("burls", ((-22, 1.24, .15, .095), (-125, 1.52, .16, .085), (150, 1.30, .17, .07), (70, 1.45, .16, .07)))]
    L = stem.L; ts = [q / L for q in (0, .11, .22, .33, .45, .59, .73, .86, .98)] + [1]
    T.limb(stem, ts, lambda t: float(np.interp(t * L, [0, .65, .95], [1, .92, .66])), first=(P[-w:], N[-w:], [q[0] for q in UV[-w:]], UV[-1][1]), stem=lambda q: float(np.interp(q, OAK.cols(), TURN)), knobs=knobs, sides=lambda R: 16 if R > .31 else 12)
    outward = lambda p: unit((p - axis(p[2])) * [1, 1, 0]); T.pocket(axis, thick, *HOLE); T.stub(axis, thick, *S["stub"])
    for b in limbs:
        l = b.L; t1 = b.k[1]; low = b.z < 1.88; q1 = unit(b.h * .55 + b.go(t1) * .6); mouth = [(b.h, b.at(0), 1.42, 1.25, 1.75, .85, outward), (q1, b.at(t1), 1.16, 1.10, 1.28, .40, outward)]
        T.limb(b, [0, t1] + b.steps(t1 + .17 / l, 11 if b.z > 5 else 9), lambda t: float(np.interp((t - t1) * l, [-.1, 0, .16, .6], [.50, .68, .88, 1])), uc=COL(MOSSY) if low else r.uniform(.49, .51), flip=r.choice([-1, 1]), mouth=mouth, knobs=[(b.at(k) - UP * b.rad(k) * .3, np.full(3, b.rad(k) * 1.5), b.rad(k) * .20) for k in b.k[2:-1]])
def small(T, b, ts, dry=0.0):
    """un ramo che esce da un altro: l'attacco si allarga e resta in ombra"""
    l = b.L; R = b.rad(0); T.limb(b, [0, min(1.5 * R / l, .2)] + ts, lambda t: float(np.interp(t * l, [0, 1.5 * R, 5 * R], [.66, .84, 1])), uc=T.r.uniform(.33, .65), mouth=[(b.go(0), b.at(0), 1.5 * b.lip, 1.35 * b.lip, 1.6 * b.lip, .0, None), (b.go(.05), b.at(min(1.5 * R / l, .2)), 1.10, 1.06, 1.14, .0, None)], dry=dry)

# --- viva: i cuscini ---------------------------------------------------------------------------------------------------------
def pad(T, x):
    """il cuscino di un secondo ramo: un mazzetto che prolunga ogni punta, altri ai lati, aperti a ventaglio e a cupola"""
    r = T.r; twigs = [x] + x.kids; c = np.mean([b.at(t) for b in twigs for t in (.5, .8, 1.1)], axis=0) - UP * .22; theme = r.choice(3, p=[.62, .24, .14]); T.tone = float(np.clip(r.normal(.5, .22), 0, 1)); kinds = ([.42, .42, .12, .04], [.14, .20, .62, .04], [.10, .10, .22, .58])[theme]
    def put(line, L, f0, f1): kind = int(r.choice(4, p=kinds)); tilt = r.normal(0, .20, 3); T.card(line, lambda b: UP * .85 + unit(line(b) - c) * .75 + tilt, L, 1.0, f0, f1, x.phase, r.uniform(.10, .26), kind, .12)
    for b in twigs:
        t0 = .52 if b is x else .40; L = (1 - t0) * b.L + r.uniform(.27, .35); hang = r.uniform(.02, .10); put(lambda q, b=b, t0=t0, L=L, hang=hang: b.at(t0 + q * L / b.L) - UP * hang * max(q, 0) ** 2 * L, L, b.soft(t0), min(b.soft(1) + .12, 1))
        for t, g in (((.42, 1), (.74, -1)) if b is x else ((.50, 1), (.80, -1))):
            g *= r.choice([-1, 1]) if b is x else 1; o = b.at(t); d = b.go(t); side = unit(np.cross(UP, d)); a = math.radians(r.uniform(48, 72)); y = unit(d * math.cos(a) + side * g * math.sin(a) + UP * r.uniform(-.05, .30)); L = r.uniform(.44, .58); hang = r.uniform(.05, .22); put(lambda q, o=o, y=y, L=L, hang=hang: o + (y * q - UP * hang * max(q, 0) ** 2) * L, L, b.soft(t), min(b.soft(t) + .30, 1))
    return c

def alive(name):
    sk = bones(name); T = Oak(sk[1], LINES); timber(T, sk); mids = []
    for x in sk[6]: small(T, x, x.steps(.24, 3))
    for y in sk[7]: T.limb(y, [0, .5], lambda t: .8 + .2 * min(t * 3, 1), uc=T.r.uniform(.33, .65), sides=lambda R: 3)
    for x in sk[6]: n = len(T.leaf.p); c = pad(T, x); mids += [c] * (len(T.leaf.p) - n)
    leaf = T.leaf; P, N, M = np.array(leaf.p), np.array(leaf.n), np.array(mids); w = T.wood; Q = np.array(w.p); up = np.nonzero(Q[:, 2] > 1.3)[0]; dim = np.clip((kit.sky(leaf, Q[up], np.array(w.n)[up], rays=22) - .10) / .62, 0, 1)
    for i, q in zip(up, dim): w.c[i][0] *= .34 + .66 * q ** .8                                                     # sotto la chioma il legno è in ombra
    S = kit.sky(leaf, P, N); S = np.clip((S - .10) / .62, 0, 1); C = np.array(leaf.c); C[:, 0] = np.clip(.26 + .74 * S ** .8, 0, 1); leaf.c = C.tolist()
    leaf.n = [unit(n * .55 + unit(p - m) * .55 + UP * .18) for p, n, m in zip(P, N, M)]                                # metà della carta, metà del cuscino verso fuori
    look = np.array([0, -.643, .766]); leaf.f.sort(key=lambda t: -float(P[t].mean(0) @ look)); T.check(); return T      # davanti per prime

# --- spoglia: lo stesso scheletro, ma ogni ramo si divide fino ai rametti sottili ----------------------------------------------
def worn(k, c, lit): return snag.peel(.75, 3.0, SILVER)(k, years(k, c, lit, .45), lit)      # la corteccia se ne va a chiazze, sotto il legno è d'argento
SILVER = ("4f4437", "97866d", "745b3f"); ASH = ("5a4a38", "8a785c", "68513a", "31271c")
def bald(name):
    sk = bones(name, 1.2); r = sk[1]; T = Oak(r); timber(T, sk); lost = set(r.permutation(len(sk[6]))[:4].tolist())      # senza foglie copre poco suolo: si apre di più
    def cone(b, t, a, L, R, up=.0):                                      # un rametto: tre facce che finiscono a punta
        o, d = b.at(t), b.go(t); q = unit(np.cross(d, r.normal(size=3))); v = unit(d * math.cos(a) + q * math.sin(a) + UP * up); e = unit(np.cross(v, UP + [.01, 0, 0])); g = np.cross(e, v); f = b.soft(t); P = [o + (e * math.cos(w) + g * math.sin(w)) * R for w in (.5, 2.6, 4.7)] + [o + v * L * .5 + (e * math.cos(1.6) + g * math.sin(1.6)) * R * .9, o + v * L + UP * r.uniform(-.06, .10) * L]; N = [unit(p - o) for p in P[:3]] + [UP, v]
        u, w = r.uniform(.33, .65), r.uniform(.1, .4); T.wood.add(P[:3] + P[4:], N[:3] + N[4:], [(u + .02 * i, w) for i in range(3)] + [(u + .03, w + .05)], [(b.phase, 0)] * 4, [[.9, .55, f, .2 + .8 * R / .032]] * 3 + [[1, .8, min(f + .25, 1), .24]], [[0, 1, 3], [1, 2, 3], [2, 0, 3]])
    for i, x in enumerate(sk[6]):
        if i in lost: q = r.uniform(.34, .62); x = Bough([x.at(w * q) for w in (0, .33, .66, 1)], [x.rad(w * q) for w in (0, .33, .66, 1)], x.phase, (x.flex[0], x.soft(q))); x.lip = 1; small(T, x, [.5, 1.0], dry=lambda t: .2 + .7 * t); continue      # spezzato: resta il moncone
        small(T, x, x.steps(.24, 4), dry=lambda t: .25 * t)
        for y in x.kids:
            T.limb(y, [0, .5], lambda t: .8 + .2 * min(t * 3, 1), uc=r.uniform(.33, .65), sides=lambda R: 3, dry=lambda t: .3 + .3 * t)
            for t in (.42, .66, .90): cone(y, t + r.uniform(-.06, .06), math.radians(r.uniform(28, 62)), r.uniform(.14, .27), .0062, .12)
        for t in (.36, .55, .78, .93): cone(x, t + r.uniform(-.05, .05), math.radians(r.uniform(32, 66)), r.uniform(.16, .32), .0070, .12)
    for b in sk[5]:
        for t in np.linspace(.55, .97, 6): cone(b, t, math.radians(r.uniform(40, 75)), r.uniform(.18, .34), .0075, .15)
    return T

def crown(up):
    """la rottura di cut.py per un tronco così grosso: una scheggia su tre, larga più del doppio"""
    P = cut.top(GIRTH) if up > 0 else cut.butt(GIRTH); n0, one = 112 * 3, 36; chips = 16 * 6 if up > 0 else 0; m = (len(P.p) - n0 - chips) // one; keep = list(range(n0))
    for k in range(m):
        v = range(n0 + k * one, n0 + (k + 1) * one); q = np.array([P.p[i] for i in v]); zs = q[:, 2] * up; low, high = q[zs < zs.min() + 1e-6].mean(0), q[zs > zs.max() - 1e-6].mean(0)
        if k % 3: continue
        for i in v: c = low + (high - low) * (P.p[i][2] - low[2]) / (high[2] - low[2]); P.p[i] = np.array([*(c + (P.p[i] - c) * 2.4)[:2], P.p[i][2]])
        keep += v
    keep += range(n0 + m * one, len(P.p)); new = {i: j for j, i in enumerate(keep)}; P.f = [[new[i] for i in f] for f in P.f if f[0] in new]
    for key in ("p", "uv", "kind", "light", "soil", "n"): a = getattr(P, key); setattr(P, key, [a[i] for i in keep])
    return P

LEAF, TWIG = 6, 4                                 # Litter.Kind
OLD = dict(butt="oak_butt", tier=2, drop="res_wood_hard", girth=GIRTH, radius=.46, sway=.9, fx="oak")
WOODY = dict(cut="tree_oak_cut", height=5.4, bend=.012, extra={"girth": GIRTH, "bark_v": BARK_V})
GAME = {"oak": dict(folder="oak", node="TreeOak", fronds="tree_oak_fronds", wood_of={"": "tree_oak_wood", "bare": "tree_oak_bare_wood"},
    materials={"tree_oak_wood": WOODY, "tree_oak_bare_wood": dict(WOODY, ground=1), "tree_oak_fronds": dict(tex="tree_oak_leaves", albedo=(1.03, .97, .89), height=5.4, bend=.012, extra={"dust_at": .34})},
    scenes={"tree_oak": dict(OLD, looks=["oak_a", "oak_b"], stump="oak_stump", icon="tree_hard", lying=(3.0, 1.15, 5.3), sheds={LEAF: 28, TWIG: 8}, litter_far=3.2),
        "tree_oak_bare": dict(OLD, looks=["oak_bare_a", "oak_bare_b"], stump="oak_bare_stump", fx="wood", icon="tree_hard_bare", lying=(3.0, 1.15, 5.3), sheds={TWIG: 16}, litter=1, litter_far=2.0)})}

if __name__ == "__main__":
    only = next((a[7:].split(",") for a in sys.argv if a.startswith("--only=")), ["leaves", "bark", "stump", "live", "bare"]); size = lambda T: np.ptp(np.array(T.wood.p + T.leaf.p), axis=0).round(2)
    if "leaves" in only: frond.atlas([bunch(k) for k in range(4)], D); trunk.shrink(np.clip(np.load(D + "/cells.npy"), 0, 1), (1024, 512)).save(D + "/tree_oak_leaves.png")
    if "bark" in only:
        spare(trunk.paint(OAK, bark=furrows, over=years, moss=(1.15, "33361e", "64663b"), root="6b5846")).save(D + "/tree_oak_wood.png"); cut.paint_cut(("a9824f", "85592f", "4a2c19", "2a1d14")).save(D + "/tree_oak_cut.png")
        spare(trunk.paint(OAK, bark=lambda k: furrows(k, ASH), over=worn, moss=(.70, "31341f", "5d5e3a"), root="6d5f4d"), "5c4c3a", ("4c4238", "a0917a")).save(D + "/tree_oak_bare_wood.png")
    if "stump" in only:
        for name, m in (("stump", kit.piece(crown(1), OAK)), ("bare_stump", kit.piece(crown(1), OAK)), ("butt", kit.piece(crown(-1)))): kit.glb(f"{D}/tree_oak_{name}.glb", [("legno", m)], "TreeOak"); print(name.upper(), "tris", len(m.f))
    if "live" in only:
        LINES = snug(np.load(D + "/cells.npy"))
        for n in "ab": T = alive(n); kit.glb(f"{D}/tree_oak_{n}.glb", [("fronde", T.leaf), ("legno", T.wood)], "TreeOak"); print(f"QUERCIA {n}: tris {len(T.leaf.f)} + {len(T.wood.f)} = {len(T.leaf.f) + len(T.wood.f)}, carte {len(T.cards)}, misura", size(T))
    if "bare" in only:
        for n in "ab": T = bald(n); kit.glb(f"{D}/tree_oak_bare_{n}.glb", [("legno", T.wood)], "TreeOak"); print(f"SPOGLIA {n}: tris {len(T.wood.f)}, misura", np.ptp(np.array(T.wood.p), axis=0).round(2))
