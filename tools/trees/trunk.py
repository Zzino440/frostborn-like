"""Piede di un albero scolpito da script: tronco e radici una forma sola, che si assottiglia ed entra nel suolo.
Una rete di anelli (dal tronco alla punta delle radici) fa sia la maglia leggera sia la forma su cui si dipinge la texture, quindi
muschio, terra e corteccia cadono dove la forma lo dice. Texture: rgb = corteccia, a = dove c'è la lettiera (lì lo shader mette la
texture del terreno che c'è sotto l'albero).
  Foot: net() anelli · mesh() punti, normali, uv, peso del suolo, facce · paint(corteccia) texture. FIR = il piede dell'abete"""
import math
import numpy as np
from PIL import Image
unit = lambda v: v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)
rgb = lambda s: np.array([int(s[i:i + 2], 16) for i in (0, 2, 4)], float) / 255
step = lambda a, b, x: (lambda q: q * q * (3 - 2 * q))(np.clip((x - a) / (b - a), 0, 1))
#         angolo  lungo  mezza larghezza  cresta  piega   (camera a sud, -90 gradi: le due davanti si aprono a V)
ROOTS = [(-121, 1.06, .122, .185, -.20), (-60, .84, .100, .145, .13), (-7, 1.16, .125, .195, .24), (50, .70, .095, .130, -.08), (108, .84, .098, .150, .12), (171, 1.10, .120, .185, -.26)]
#        quota   raggio   s (dove cade nella texture): il fusto, dal basso in su; .56-.80 e' la fascia della tacca (il filo dell'accetta arriva a .66)
STEM = [(.42, .203, .47), (.56, .194, .535), (.68, .189, .59), (.80, .184, .645), (1.35, .169, .83), (1.95, .156, 1.0)]

def noise3(p, seed):
    """rumore nello spazio: non si stira dove la texture si allarga sulle radici"""
    q = np.random.default_rng(seed).random((48, 48, 48)); i = np.floor(p).astype(int); f = p - i; f = f * f * (3 - 2 * f); out = 0
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1): out = out + np.prod(np.where([dx, dy, dz], f, 1 - f), -1) * q[(i[..., 0] + dx) % 48, (i[..., 1] + dy) % 48, (i[..., 2] + dz) % 48]
    return out
fbm = lambda p, seed, n=3: sum(.5 ** k * noise3(p * 2 ** k, seed + k) for k in range(n)) / sum(.5 ** k for k in range(n))

def blur(a, s, wrap):
    """sfuma; wrap = (alto-basso, destra-sinistra) ripetuti"""
    r = int(3 * s) + 1; k = np.exp(-(np.arange(-r, r + 1) / s) ** 2 / 2); k /= k.sum()
    for ax in (0, 1): a = np.apply_along_axis(lambda x: np.convolve(np.pad(x, r, "wrap" if wrap[ax] else "edge"), k, "valid"), ax, a)
    return a

def plates(E, cell, gap, r, reach):
    """scaglie sparse a distanza minima: quanto un punto e' lontano dal bordo della sua (in misure di scaglia) e di quale e'.
    reach = (righe, colonne) entro cui una scaglia puo' contare"""
    H, W = E.shape[:2]; grid = {}; seeds = []; side = math.sqrt(gap); near = [(x, y, z) for x in (-1, 0, 1) for y in (-1, 0, 1) for z in (-1, 0, 1)]
    for i, j in zip(r.integers(H, size=cell), r.integers(W, size=cell)):
        e = E[i, j]; key = tuple(int(math.floor(q / side)) for q in e)
        if all(((grid[k] - e) ** 2).sum() > gap for k in ((key[0] + x, key[1] + y, key[2] + z) for x, y, z in near) if k in grid): grid[key] = e; seeds.append((i, j))
    d1 = np.full((H, W), 9e9); d2 = d1.copy(); who = np.zeros((H, W), int); ry, rx = reach
    for n, (i, j) in enumerate(seeds):
        ys = np.arange(max(i - ry, 0), min(i + ry + 1, H)); xs = np.arange(j - rx, j + rx + 1) % W; at = np.ix_(ys, xs); d = ((E[at] - E[i, j]) ** 2).sum(-1); p, q, w = d1[at], d2[at], who[at]; m = d < p
        d2[at] = np.where(m, p, np.minimum(q, d)); w[m] = n; who[at] = w; d1[at] = np.minimum(p, d)
    return np.sqrt(np.minimum(d2, 99)) - np.sqrt(np.minimum(d1, 99)), who, len(seeds)

def shrink(q, out):
    """rimpicciolisce i quattro canali uno per uno: PIL su un RGBA cancella il colore dove l'alfa e' zero"""
    return Image.merge("RGBA", [Image.fromarray((q[..., k] * 255).round().astype(np.uint8)).resize(out, Image.BOX) for k in range(4)])

def cubic(y, x, at, loop=False):
    """passa per i punti senza spigoli (Catmull-Rom); y [n, ...], x crescente"""
    if loop: per = x[-1] - x[0]; y = np.concatenate([y[-3:-1], y, y[1:3]]); x = np.concatenate([x[-3:-1] - per, x, x[1:3] + per])
    else: y = np.concatenate([[2 * y[0] - y[1]], y, [2 * y[-1] - y[-2]]]); x = np.concatenate([[2 * x[0] - x[1]], x, [2 * x[-1] - x[-2]]])
    i = np.clip(np.searchsorted(x, at, "right") - 1, 1, len(x) - 3); f = lambda v: v.reshape(-1, *([1] * (y.ndim - 1))); x0, x1, x2, x3 = (f(x[i + k]) for k in (-1, 0, 1, 2)); y0, y1, y2, y3 = (y[i + k] for k in (-1, 0, 1, 2)); h = x2 - x1; t = (f(at) - x1) / h
    m1 = .5 * ((y2 - y1) / h + (y1 - y0) / (x1 - x0)); m2 = .5 * ((y3 - y2) / (x3 - x2) + (y2 - y1) / h)
    return (2 * t ** 3 - 3 * t ** 2 + 1) * y1 + (t ** 3 - 2 * t ** 2 + t) * h * m1 + (-2 * t ** 3 + 3 * t ** 2) * y2 + (t ** 3 - t ** 2) * h * m2

class Foot:
    """`roots` e `stem` come qui sopra; raggi veri. `wide` = quanto la rete e' piu' larga di quella dell'abete (raggio alla tacca / .19), `ribs` = quanto le radici
    fanno costola sul fusto, `size` = pixel della texture. Lo `s` piu' alto di `stem` puo' superare 1: il fusto continua oltre, la texture si divide in proporzione"""
    def __init__(s, roots, stem, wide=1.0, ribs=.055, size=(384, 512)): s.roots, s.stem, s.wide, s.ribs, s.size = roots, stem, wide, ribs, size; s.nr = len(roots); s.top = stem[-1][0]
    def net(s):
        """anelli dall'esterno in su: colonne per radice = fianco, dorso, fianco, valle. Torna punti [anello][colonna], quanto e' radice, dove cade nella texture"""
        NR = s.nr; A = [math.radians(r[0]) for r in s.roots]; ring = []; rootness = []; after = lambda k: A[(k + 1) % NR] + (2 * math.pi if k == NR - 1 else 0)
        ts = (1.0, .74, .47, .22); crest = (-.075, .30, .55, .82); wide = (.10, .40, .62, .82); foot = (-.085, .004, .012, .045); low = ((.60, -.075), (.43, .010), (.315, .036), (.245, .115))
        for i, t in enumerate(ts):
            row, g = [], []
            for k, (_, L, w, h, b) in enumerate(s.roots):
                d = np.array([math.cos(A[k]), math.sin(A[k])]); q = np.array([-d[1], d[0]]); at = lambda x: d * (.285 + (L - .285) * x) + q * (b * x * x + .030 * math.sin(3.0 * math.pi * x + k))
                c = at(t); n = at(t + .02) - at(t - .02); n = np.array([-n[1], n[0]]) / np.linalg.norm(n); z = crest[i] if i == 0 else h * crest[i] ** 1.55; e = w * wide[i]
                row += [[*(c - n * e), foot[i]], [*c, z], [*(c + n * e), foot[i]]]
                m = (A[k] + after(k)) / 2 + .06 * math.sin(5 * k); r, zz = low[i]; r *= 1 + .10 * math.sin(3.7 * k + i); row.append([r * math.cos(m), r * math.sin(m), zz]); g += [.55, 1, .55, 0]
            ring.append(row); rootness.append(g)
        row, g = [], []                                         # dove le radici escono dal tronco
        for k, (_, L, w, h, b) in enumerate(s.roots):
            for a, r, z, q in ((A[k] - .20, .238, .235, .5), (A[k], .262 * (.8 + 1.6 * w * 2), .285, .9), (A[k] + .20, .238, .235, .5), ((A[k] + after(k)) / 2, .208, .260, 0)): row.append([r * math.cos(a), r * math.sin(a), z]); g.append(q)
        ring.append(row); rootness.append(g)
        for z, r, _ in s.stem:
            row = []
            for k in range(NR):
                for a, q in ((A[k] - .22, .3), (A[k], 1), (A[k] + .22, .3), ((A[k] + after(k)) / 2, -.6)): f = 1 + s.ribs * q * max(1 - (z - .42) / .9, .20); row.append([r * f * math.cos(a) / s.wide, r * f * math.sin(a) / s.wide, z])
            ring.append(row); rootness.append([.25 if z < .5 else 0] * (4 * NR))
        at = np.array([0, .10, .20, .30, .40] + [q for _, _, q in s.stem]); return np.array(ring) * [s.wide, s.wide, 1], np.array(rootness, float), at / max(at[-1], 1)
    def cols(s):
        """dove cade ogni colonna nella texture, 0-1 (piu' spazio alle radici che alle valli)"""
        return np.array([(k + q) / s.nr for k in range(s.nr) for q in (.0, .24, .48, .74)] + [1.0])
    def smooth(s, W, H):
        """la stessa forma alla finezza della texture: P[H, W, 3], g[H, W]; riga 0 = in alto"""
        ring, g, at = s.net(); u = (np.arange(W) + .5) / W; v = 1 - (np.arange(H) + .5) / H; Q = np.concatenate([ring, g[..., None]], -1); Q = np.concatenate([Q, Q[:, :1]], 1)
        Q = np.stack([cubic(row, s.cols(), u, True) for row in Q]); Q = cubic(Q, at, v); return Q[..., :3], np.clip(Q[..., 3], 0, 1)
    def mesh(s, yaw=0.0, mirror=False, top=99.0, fine=5):
        """la maglia: 24 colonne fino a mezzo metro, 12 piu' su. Torna punti, normali, uv, peso del suolo (1 = segue il terreno), facce"""
        ring, _, at = s.net(); nr = 4 * s.nr; cu = s.cols(); P, UV, G, row = [], [], [], []; ring = ring[:5 + sum(z <= top for z, _, _ in s.stem)] if top < 9 else ring
        for i, line in enumerate(ring):
            keep = list(range(nr)) if i <= fine else list(range(1, nr, 2)); row.append((len(P), len(keep)))
            for j in keep + [keep[0]]: P.append(line[j]); G.append(0 if i >= 5 else [1, 1, 1, .85, .35][i]); UV.append((cu[j] + (1 if len(P) - 1 == row[-1][0] + len(keep) else 0), max(1 - at[i], .010)))      # mai proprio sul bordo: li' la texture ricomincia da capo
        F = []
        for i in range(len(ring) - 1):
            (a, n), (b, m) = row[i], row[i + 1]
            if n == m: F += [t for j in range(n) for t in ([a + j, a + j + 1, b + j + 1], [a + j, b + j + 1, b + j])]
            else:                                                   # da 24 a 12: ogni colonna di sopra ne raccoglie due
                for j in range(m): x = a + 2 * j + 1; F += [[x, x + 1, b + j], [x + 1, x + 2 if j < m - 1 else x + 2, b + j + 1], [x + 1, b + j + 1, b + j]] if j < m - 1 else [[x, a + n, b + j], [a, a + 1, b], [a + n, b + j + 1, b + j]]
        P = np.array(P); T = P[np.array(F)]; fn = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]); N = np.zeros_like(P)
        for f, k in zip(F, fn): N[f] += k
        for a, n in row: N[a] = N[a + n] = N[a] + N[a + n]          # la cucitura non si vede
        N = unit(N); G = np.array(G, float); low = P[:, 2] < .02; N[low] = unit(N[low] * .35 + [0, 0, 1])     # dove tocca il suolo prende la sua luce
        if mirror: P[:, 0] *= -1; N[:, 0] *= -1; F = [t[::-1] for t in F]
        c, q = math.cos(yaw), math.sin(yaw); M = np.array([[c, -q, 0], [q, c, 0], [0, 0, 1.0]]); return P @ M.T, N @ M.T, UV, G, F

class Skin:
    """la tela, al doppio della texture finita: dove sta nello spazio ogni pixel, quanto e' radice, metri di fusto dal basso, giro del tronco"""
    def __init__(s, foot):
        s.W, s.H = 2 * foot.size[0], 2 * foot.size[1]; s.P, s.g = foot.smooth(s.W, s.H); s.z = s.P[..., 2]; s.u = (np.arange(s.W) + .5) / s.W * 2 * math.pi; s.r = np.random.default_rng(5); s.around = .205 * foot.wide
        mid = np.stack([np.linalg.norm(s.P[::-1, :, :2], axis=2).mean(1), s.P[::-1, :, 2].mean(1)], -1); s.ln = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(mid, axis=0), axis=1))])[::-1]
    def N(s, sigma, seed, w=(False, True)): q = blur(np.random.default_rng(seed).normal(size=(s.H, s.W)), sigma, w); return q / q.std()
    def coat(s, cell, warp, up): """coordinate sul tronco in misure di scaglia (larga, alta)"""; return np.dstack([s.around * np.cos(s.u + warp) / cell[0], s.around * np.sin(s.u + warp) / cell[0], up / cell[1]])

def lamp(h, k=5.0):
    """luce da in alto a sinistra sul rilievo `h`"""
    gy, gx = np.gradient(h); n = np.dstack([-gx * k, gy * k, np.ones_like(h)]); n /= np.linalg.norm(n, axis=2, keepdims=True); return (n @ np.array([-.42, .52, .74])).clip(0, 1.15)

def scales(k):
    """corteccia d'abete: scaglie lunghe che si fondono e si riaprono (il bordo e' largo qui e sparisce la'), sopra scagliette piccole. Torna colore, luce, bordo della
    scaglia, tono della scaglietta, fessure: gli ultimi quattro servono a chi ci dipinge sopra"""
    N, r, H, W = k.N, k.r, k.H, k.W; warp = N(18, 1) * .055 + N(6, 2) * .022; up = k.ln[:, None] + N(14, 3) * .026 + N(4, 19) * .009
    e1, w1, n1 = plates(k.coat((.046, .25), warp, up), 14000, .80, r, (330, 84)); e2, w2, n2 = plates(k.coat((.021, .062), warp, up), 60000, .74, r, (88, 40))
    open_ = .20 + .55 * step(-.9, 1.0, N(22, 31) + .6 * N(7, 32)); edge = np.clip(e1 / open_, 0, 1); fine = np.clip(e2 / .45, 0, 1); deep = step(-1.3, .5, N(26, 33) + .5 * N(9, 34))       # deep: dove la fessura e' solo un segno
    rise = r.random(n1)[w1]; chip = r.random(n2)[w2]; grain = blur(np.repeat(r.normal(size=(H // 12 + 1, W)), 12, 0)[:H], 1.0, (False, True)); grain /= grain.std()
    h = edge ** .75 * (.62 + .38 * rise) + .20 * (chip - .5) * edge + .09 * fine * edge + .035 * grain + .05 * N(3, 7) * edge; lit = lamp(blur(h, 1.15, (False, True)))
    tone, hue = r.random(n1)[w1], r.random(n1)[w1]; base = rgb("4e3a2c") * (1 - tone)[..., None] + rgb("6d5644") * tone[..., None]; base = base * (.90 + .22 * chip)[..., None]
    base = np.where((hue > .84)[..., None], base * .80 + rgb("774630") * .20, base); base = np.where((hue < .26)[..., None], base * .74 + rgb("857662") * .26, base); base = base * (1 + .05 * grain)[..., None]
    crack = 1 - (1 - np.clip(edge * 1.9, 0, 1)) * (.30 + .70 * deep); crack = blur(crack, .8, (False, True))[..., None]; c = base * (.50 + .70 * lit)[..., None] * (.50 + .50 * crack) + rgb("20160f") * (1 - crack) * .45
    return c, lit, edge, chip, crack

def paint(foot, bark=scales, over=None, moss=(1.0, "34361f", "6b6a3e"), root="71604f"):
    """texture del piede: corteccia, radici, terra, muschio e licheni. `over(tela, colore, luce)` = quello che la specie ha in piu', prima di terra e muschio;
    `moss` = quanto sale e i suoi due colori, `root` = il dorso liscio delle radici"""
    k = Skin(foot); P, g, z = k.P, k.g, k.z; c, lit, edge, chip, crack = bark(k)
    back = np.clip(g - .30, 0, 1) * step(.42, .20, z); c = c * (1 - .45 * back[..., None]) + rgb(root) * (.66 + .40 * lit)[..., None] * (.92 + .10 * chip)[..., None] * (.45 * back)[..., None]     # le radici sono piu' lisce e chiare sul dorso
    if over: c = over(k, c, lit)
    valley = np.clip(1 - g * 1.6, 0, 1) * np.exp(-np.clip(z, 0, 9) / .15); c = c * (1 - .30 * valley)[..., None]                       # ombra fra una radice e l'altra
    ang = np.arctan2(P[..., 1], P[..., 0]); fuzz = fbm(P * 60, 31)
    # lettiera: aghi e terra che risalgono il piede col bordo mosso. Qui solo dove (alfa): la disegna lo shader con la texture del terreno
    soil = step(.052, .006, z - .050 * valley - .055 * (fbm(P * 15, 81) - .5) - .020 * (fuzz - .5) - .012 * (1 - g))
    # muschio: feltro spento a chiazze, dove l'acqua si ferma, piu' su dal lato in ombra; fra una chiazza e l'altra si vede il legno
    side = .5 + .5 * np.cos(ang - math.radians(205)); reach_ = (.05 + .30 * side ** 2 + .10 * valley) * moss[0]; m = step(.46, .80, 1.0 - z / np.maximum(reach_, .02) * .70 + 1.05 * (fbm(P * 9, 21) - .54) + .30 * (fuzz - .5) + .18 * (1 - edge)) * (1 - soil)
    mc = rgb(moss[1]) * (1 - fuzz)[..., None] + rgb(moss[2]) * fuzz[..., None]; mc = mc * (.78 + .40 * fbm(P * 24, 41, 2))[..., None]; c = c * (1 - .88 * m)[..., None] + mc * (.88 * m)[..., None]
    lic = step(.64, .74, fbm(P * np.array([15, 15, 10]), 51)) * step(.32, .8, z) * crack[..., 0]; c = c * (1 - .30 * lic)[..., None] + rgb("958c70") * (.60 + .4 * lit)[..., None] * (.30 * lic)[..., None]
    return shrink(np.dstack([c, soil]).clip(0, 1), foot.size)

FIR = Foot(ROOTS, STEM)
if __name__ == "__main__":
    im = paint(FIR); im.save("bark_foot.png"); P, N, UV, G, F = FIR.mesh(); print("PIEDE tris", len(F), "misura", np.ptp(P, axis=0).round(2))
    a = np.asarray(im).astype(float) / 255; soil = np.array([.30, .24, .17]); v = a[..., :3] * (1 - a[..., 3:]) + soil * 2 * a[..., :3] * a[..., 3:]; Image.fromarray((v.clip(0, 1) * 255).astype(np.uint8)).resize((768, 1024), Image.LANCZOS).save("bark_view.png")
