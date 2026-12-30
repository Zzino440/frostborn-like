"""Tronchi a terra: pezzi di fusto spezzati, con muschio, funghi e lettiera ammucchiata ai lati, e alberi interi sradicati con la zolla.
  python logs.py <cartella> <specie>      specie: fir, birch, bent (i carbonizzati: char.py)
Scrive tree_<specie>_log_a/b/c.glb, tree_<specie>_fallen_a/b.glb e la loro texture. Il tronco sta steso lungo x, rigido; la lettiera ai lati segue il
suolo un vertice alla volta (UV2.x = .5: niente colletto di neve tondo, UV2.y = peso del suolo)."""
import math, sys
import kit, trunk, snag
import numpy as np
from kit import UP, unit
from trunk import rgb, step, blur, fbm, plates, lamp

# --- la texture: 512x768 --------------------------------------------------------------------------------------------------
SIZE = (512, 768)
BARE = .30                                        # sopra: legno nudo, fibre in verticale (rotture, schegge, rami), dove se lo aspetta snag.py
ROWS = [(.310, .470), (.475, .635), (.640, .800)]            # tre fusti srotolati, il lungo in orizzontale; in mezzo il dorso
EARTH = (.0, .72, .812, .955); LITTER = (.86, .885)          # terra della zolla; un punto dove c'e' solo lettiera (alfa piena)
ROUND = 1.35                                      # la striscia copre 360/ROUND gradi attorno al dorso: sotto non si vede

class Strip:
    """la tela di un fusto steso: righe = lungo il tronco, colonne = attorno (0 = sotto, pi = dorso)"""
    def __init__(s, long, rad, seed, W=512, H=1024, full=False):
        s.W, s.H, s.around, s.r = W, H, rad, np.random.default_rng(seed); s.seed = seed; s.u = (np.arange(W) + .5) / W * 2 * math.pi if full else math.pi + ((np.arange(W) + .5) / W - .5) * 2 * math.pi / ROUND
        s.ln = (1 - (np.arange(H) + .5) / H) * long; u, l = np.meshgrid(s.u, s.ln); s.up = -np.cos(u); s.z = rad * (1 + s.up); s.P = np.dstack([l + 7.3 * seed, rad * np.sin(u), s.z])
    def N(s, sigma, seed, w=(False, True)): q = blur(np.random.default_rng(seed + 100 * s.seed).normal(size=(s.H, s.W)), sigma, w); return q / q.std()
    def coat(s, cell, warp, up): return np.dstack([s.around * np.cos(s.u + warp) / cell[0], s.around * np.sin(s.u + warp) / cell[0], up / cell[1]])

MOSS = ("272b1b", "50543a", "5d5636")          # feltro in ombra, in luce, dove e' secco
def skin(k, bare, moss, bark=trunk.scales, tints=snag.GREY, colors=MOSS, litter=1.0):
    """`bare` = quanta corteccia se n'e' andata, `moss` = quanto muschio, 0-1"""
    c, lit, edge, chip, crack = bark(k); P = k.P; wood, _ = snag.silver(k, tints); fuzz = fbm(P * 60, 31)
    f = bare * 1.7 - 1.05 + .30 * k.up + 1.55 * (fbm(P * [2.1, 8, 8], 71) - .5) + .34 * (fbm(P * [11, 30, 30], 72, 2) - .5); off = step(.0, .035, f)[..., None]; under = step(.075, .02, f)[..., None] * off; lip = (step(-.075, -.01, f) * (1 - off[..., 0]))[..., None]
    c = c * (1 - .55 * lip) + rgb("7a4a2e") * (.55 + .5 * lit)[..., None] * .55 * lip; c = c * (1 - off) + wood * (1 - .50 * under) * off
    c = c * (.62 + .38 * step(.02, .20, k.z))[..., None]                                                                    # umido e scuro verso terra
    m = step(.44, .74, moss * 1.55 - .55 + .52 * k.up + 1.25 * (fbm(P * [5, 9, 9], 21) - .5) + .30 * (fuzz - .5) + .16 * (1 - edge) * (1 - off[..., 0])); mc = rgb(colors[0]) * (1 - fuzz)[..., None] + rgb(colors[1]) * fuzz[..., None]; dry = step(.48, .66, fbm(P * [3.1, 7, 7], 25, 2))[..., None] * .75; mc = mc * (1 - dry) + rgb(colors[2]) * (.55 + .65 * fuzz)[..., None] * dry; mc = mc * (.80 + .45 * fbm(P * [2, 5, 5], 27, 2))[..., None]
    relief = lamp(blur(.8 * fbm(P * 24, 41, 2) + .5 * fuzz, 1.0, (False, True)), 4.0); mc = mc * (.52 + .60 * relief)[..., None]; rim = step(.02, .30, m) * step(.75, .35, m); c = c * (1 - .28 * rim)[..., None]; c = c * (1 - .92 * m)[..., None] + mc * (.92 * m)[..., None]
    lic = step(.66, .75, fbm(P * [10, 15, 15], 51)) * (1 - m) * step(.1, .5, k.up); c = c * (1 - .30 * lic)[..., None] + rgb("958c70") * (.60 + .4 * lit)[..., None] * (.30 * lic)[..., None]
    # lettiera: sale dai fianchi col bordo mosso, e si ferma a mucchietti sul dorso
    soil = step(.060, .012, k.z - .075 * (fbm(P * 13, 81) - .42) - .02 * (fuzz - .5)); top = step(.60, .70, fbm(P * [6, 13, 13], 91) + .10 * (fuzz - .5)) * step(.70, .95, k.up) * litter
    return np.dstack([c, np.maximum(soil, top)]).clip(0, 1)

SOIL = ("241e19", "463c32", "312c27")             # terra viva, in ombra e in luce, e i sassi
def earth(W, H, colors=SOIL, seed=3):
    """la faccia della zolla: terra scura, sassi, radichette"""
    r = np.random.default_rng(seed); y, x = np.mgrid[0:H, 0:W] / W; P = np.dstack([x, y, np.zeros_like(x)]); a, b, s = map(rgb, colors); n = .6 * fbm(P * 14, 5) + .4 * fbm(P * 44, 7); g = fbm(P * 120, 6); c = a + (b - a) * np.clip(1.6 * n - .4, 0, 1)[..., None]; h = .7 * n + .4 * g
    e, w, k = plates(np.dstack([x, y, 0 * x]) / .0062, 9000, 1.1, r, (14, 14)); st = r.random(k)[w] > .92; q = np.clip(e / .5, 0, 1) * st; h = h + .16 * q; c = np.where((q > .25)[..., None], s * (.60 + .40 * r.random(k)[w])[..., None], c); lit = lamp(blur(h, 1.0, (True, True)))
    c = c * (.45 + .75 * lit)[..., None]; line = np.zeros((H, W))
    for i in range(34):
        px, py, t = r.uniform(0, W), r.uniform(0, H), r.uniform(0, 6.28)
        for j in range(int(r.uniform(30, 90))): t += r.normal(0, .10); px += math.cos(t) * 2; py += math.sin(t) * 2; line[int(py) % H, int(px) % W] = 1
    line = (np.clip(blur(line, .7, (True, True)) * 3.4, 0, 1) * .75)[..., None]; return c * (1 - line) + rgb("5a4a3b") * (.55 + .4 * lit)[..., None] * line

def turf(W, H, colors):
    """il vecchio suolo, in piedi con la zolla: erba bassa e muschio pestati, terra dove manca"""
    y, x = np.mgrid[0:H, 0:W] / W; P = np.dstack([x, y, np.zeros_like(x)]); a, b, s = map(rgb, colors); r = np.random.default_rng(6); hair = blur(r.normal(size=(H, W)), .8, (True, True)); hair = hair / hair.std() * .5 + .5 * fbm(P * [150, 46, 1], 12) + .5 * fbm(P * [46, 150, 1], 13); n = fbm(P * 11, 15); bare = step(.58, .70, fbm(P * 8, 16) + .10 * (hair - .5))[..., None]
    lit = lamp(blur(hair, .8, (True, True)), 3.2); c = a + (b - a) * np.clip(.5 * hair + 1.3 * (n - .5) + .25, 0, 1)[..., None]; return (c * (1 - bare) + s * bare) * (.50 + .62 * lit)[..., None]

def sheet(strips, bare, soil=SOIL, shelf=("2a241f", "44392f", "5d4636", "9c8f78"), grass=None):
    """la texture intera: `strips` = le tre pelli gia' dipinte, `bare` = legno nudo, `grass` = colori del vecchio suolo (senza: la prima pelle col suo muschio)"""
    W, H = SIZE; S = np.zeros((2 * H, 2 * W, 4)); n = int(BARE * 2 * H); S[:n, :, :3] = bare[:n]
    for (v0, v1), q in zip(ROWS, strips): y0, y1 = round(v0 * 2 * H), round(v1 * 2 * H); q = q.transpose(1, 0, 2)[:, ::-1]; at = ((np.arange(y1 - y0) + .5) / (y1 - y0) * q.shape[0]).astype(int); S[y0:y1] = blur_rows(q, (y1 - y0) / q.shape[0])[at]
    for (a0, a1), (b0, b1) in zip(ROWS, [*ROWS[1:], (EARTH[2], 0)]): y0, y1 = round(a1 * 2 * H), round(b0 * 2 * H); S[y0:y1] = S[y0 - 1]
    y0 = round(ROWS[0][0] * 2 * H); S[n:y0] = S[y0]
    x0, x1, y0, y1 = int(EARTH[0] * 2 * W), int(EARTH[1] * 2 * W), int(EARTH[2] * 2 * H), int(EARTH[3] * 2 * H); S[y0:y1, x0:x1, :3] = earth(x1 - x0, y1 - y0, soil); xm = (x0 + x1) // 2; S[y0:y1, xm:x1, :3] = turf(x1 - xm, y1 - y0, grass) if grass else S[y0:y1, xm:x1, :3]; S[y0:y1, x1:, :3] = rgb(soil[1]); S[y0:y1, x1 + 24:, 3] = 1
    im = trunk.shrink(S.clip(0, 1), SIZE); return snag.shelves(im, shelf)
def blur_rows(q, k):
    """sfuma prima di rimpicciolire in altezza"""
    return np.dstack([blur(q[..., i], .45 / k, (False, False)) for i in range(4)]) if k < .9 else q

# --- la forma -------------------------------------------------------------------------------------------------------------
class Log(snag.Snag):
    long = 2.4                                    # metri di corteccia in una striscia
    rows = (0, .25, .48, .70, .88, 1.0)           # gli anelli della terra viva, dal centro all'orlo
    knees = 4                                     # in quanti pezzi si storce una radice libera
    girths = (1.5, 1.2, .92, .66)                 # quanto e' grossa una radice dal fusto all'orlo della zolla
    def heap(s, loop, ins, seed, high=.10, wide=.20):
        """lettiera ammucchiata lungo il bordo di quello che sta a terra: `loop(q)` = punto del bordo (xy) e verso in fuori, q 0-1; `ins` = quanto rientra sotto"""
        r = np.random.default_rng(seed); n = 26; ph = r.uniform(0, 6.28, 4); f = lambda q, k: .5 + .28 * math.sin(6.283 * q * 3 + ph[k]) + .22 * math.sin(6.283 * q * 7 + ph[k + 1]); P, N, C, F = [], [], [], []
        for i in range(n + 1):
            q = (i % n) / n; p, o = loop(q); h, w = high * (.35 + .9 * f(q, 0)), wide * (.55 + .75 * f(q, 1)); P += [[*(p - o * ins), h], [*(p + o * .03), h * .62], [*(p + o * (.03 + w * .5)), h * .22], [*(p + o * (.03 + w)), -.014]]
            N += [[*(o * .55), 1], [*(o * .75), 1], [*(o * .40), 1], [0, 0, 1]]; C += [[.40, 0, 0, 1], [.62, 0, 0, 1], [.86, 0, 0, 1], [.95, 0, 0, 1]]
        for i in range(n):
            for j in range(3): a, b = i * 4 + j, (i + 1) * 4 + j; F += [[a, a + 1, b + 1], [a, b + 1, b]]
        s.wood.add(P, N, [((LITTER[0] + .1 * (i % 7) / 7), LITTER[1]) for i in range(len(P))], [(.5, 1.0)] * len(P), C, F)
    def stem(s, axis, rad, L, row, rings, n=12, u=(.02, .98), flat=.93, knots=(), jag=(.07, .07), lump=.035):
        """il fusto: `axis(t)`, `rad(t)`; `jag` = di quanto sono frastagliati i due orli. Torna il primo e l'ultimo anello (dal basso, dietro, dorso, davanti)"""
        if u[1] > 1: u = (u[0], u[0] + .96 * rings / 8)            # piu' lungo della striscia: la pelle torna indietro, dall'anello 8. Da capo si vedrebbe il taglio
        fold = lambda q: q if q <= .98 else 1.96 - q; r = s.r; ph = r.uniform(0, 6.28, 6); v0, v1 = ROWS[row]; go = lambda t: unit(axis(min(t + .01, 1)) - axis(max(t - .01, 0))); P, N, UV, C = [], [], [], []
        def at(t, a):
            d = go(t); e = unit(np.cross(d, UP)); e = e if e[1] > 0 else -e; g = np.cross(d, e); g = g if g[2] > 0 else -g; q = 1 + .045 * math.sin(2 * a + ph[0] + 3 * t) + .035 * math.sin(3 * a + ph[1] - 7 * t) + .030 * math.sin(11 * t * L / 2 + ph[2] + a) + sum(h * math.exp(-((t - kt) * L / .10) ** 2) * max(math.cos(a - ka), 0) ** 3 for kt, ka, h in knots)
            return axis(t) + (e * math.sin(a) - g * math.cos(a) * flat) * rad(t) * q
        for i in range(rings + 1):
            t = i / rings
            for j in range(n + 1):
                a = 2 * math.pi * j / n; g = jag[0] if i == 0 else jag[1] if i == rings else 0; tear = g * (.50 * math.sin(2 * a + ph[3]) + .42 * math.sin(5 * a + ph[4]) + .38 * math.sin(9 * a + ph[5])); q = min(max(.5 + (a - math.pi) / (2 * math.pi) * ROUND, .012), .988)
                p = P[i * (n + 1)] if j == n else at(t, a); p = p if j == n else p + (p - axis(t)) * r.normal(0, lump) * (0 < i < rings) + go(t) * tear; P.append(p); UV.append((fold(u[0] + (u[1] - u[0]) * (t + tear / L)), v0 + (v1 - v0) * q)); C.append([.50 + .50 * step(-.55, .75, -math.cos(a)), 0, 0, 1])
        w = n + 1; F = [q for i in range(rings) for j in range(n) for q in ([i * w + j, i * w + j + 1, (i + 1) * w + j + 1], [i * w + j, (i + 1) * w + j + 1, (i + 1) * w + j])]; N = np.zeros((len(P), 3)); A = np.array(P)
        for f in F:
            k = np.cross(A[f[1]] - A[f[0]], A[f[2]] - A[f[0]]); N[f] += k
        N[::w] += N[n::w]; N[n::w] = N[::w]; N = [unit(m) * (1 if m @ (p - axis(i // w / rings)) > 0 else -1) for i, (m, p) in enumerate(zip(N, A))]; s.wood.add(P, N, UV, [(.5, .03)] * len(P), C, F); s.bones += [(axis(t), rad(t)) for t in np.linspace(0, 1, 200)]
        return P[:n], P[-w:-1]
    def limb(s, pts, rads, k, row, light, u0, dry=None):
        """radice grossa o ramo con la corteccia del fusto: la texture corre per il lungo, il dorso sta al centro della striscia. `dry` = quanto e' bruna e senza corteccia, punto per punto"""
        P, N, UV, C = [], [], [], []; v0, v1 = ROWS[row]; L = 0.0
        for i, q in enumerate(pts):
            d = unit(pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]); e = unit(np.cross(d, UP + [.02, .01, 0])); g = np.cross(e, d); g = g if g[2] >= 0 else -g; L += np.linalg.norm(q - pts[i - 1]) if i else 0
            for j in range(k + 1): a = 2 * math.pi * (j % k) / k; o = e * math.sin(a) - g * math.cos(a); P.append(q + o * rads[i]); N.append(unit(o + UP * .35)); UV.append((u0 + L / s.long, v0 + (v1 - v0) * (.5 + .42 * (j / k - .5)))); C.append([light[i] * (.55 + .45 * step(-.6, .7, -math.cos(a))), dry[i] if dry else 0, 0, 1])
        w = k + 1; s.wood.add(P, N, UV, [(.5, .0)] * len(P), C, [q for i in range(len(pts) - 1) for j in range(k) for q in ([i * w + j, i * w + j + 1, (i + 1) * w + j + 1], [i * w + j, (i + 1) * w + j + 1, (i + 1) * w + j])])
    def trail(s, o, v, L, rad, k=5, forks=0, sag=.35, wild=.30, light=1.0):
        """una radice libera, da `o` verso `v`: si storce, cede al suo peso, si assottiglia; ha addosso la terra della zolla"""
        r = s.r; n = s.knees if k > 3 else 2; pts, rads, go = [o - v * rad], [rad], [v]
        for i in range(n): v = unit(v + r.normal(0, wild, 3) - UP * sag * (i + 1) / n); o = o + v * L / n * r.uniform(.75, 1.25); pts.append(o); go.append(v); rads.append(rad * (1 - (i + 1) / n) ** .75 if i < n - 1 else .003)
        b = len(s.wood.uv); u0, v0 = EARTH[0] + r.uniform(.02, .20), EARTH[2] + r.uniform(.02, .06); s.tube(pts, rads, k, [light * .8] + [light] * n, dry=.35, point=True)
        s.wood.uv[b:] = [(u0 + .10 * (j % (k + 1)) / k, v0 + (EARTH[3] - v0 - .01) * (j // (k + 1)) / n) for j in range(len(s.wood.uv) - b)]
        for f in range(forks): j = 1 + f % (n - 2); s.trail(pts[j], unit(go[j] + unit(np.cross(go[j], r.normal(size=3))) * r.uniform(.6, 1.1)), L * r.uniform(.35, .60), rads[j] * .72, 4, 0, sag, wild, light)
    def plate(s, c, d, R, roots, row, collar, turf="skin", dim=1.0, brown=False, m=28, veins=8, hairs=18, half=0):
        """la zolla in piedi, centro `c`: verso `d` la terra viva, dall'altra il vecchio suolo (`turf`: skin = muschio della prima pelle, grass = turf(), earth = terra anche li'). L'orlo
        sta dove le radici tengono la terra e rientra fra l'una e l'altra, ondeggia, e le radici ne escono. `collar(q)` = due punti: dove una radice lascia il fusto e dove sta alla base"""
        r = s.r; e = np.array([0, 1.0, 0]); g = unit(np.cross(d, e)); g = g if g[2] > 0 else -g; way = lambda a: e * math.cos(a) + g * math.sin(a); ph = r.uniform(0, 6.28, 9)
        A = ph[0] + (np.arange(roots) + r.uniform(-.22, .22, roots)) * 2 * math.pi / roots; S = r.uniform(.45, 1.20, roots); rib = lambda a, w: float((S * np.exp(-(((a - A + math.pi) % (2 * math.pi) - math.pi) / w) ** 2)).max())
        edge = lambda a: R * (.74 + .32 * rib(a, .24) + .045 * math.sin(5 * a + ph[1]) + .040 * math.sin(9 * a + ph[2]) + .035 * math.sin(14 * a + ph[3])); wave = lambda a: R * (.12 * math.sin(2 * a + ph[4]) + .09 * math.sin(3 * a + ph[5]) + .05 * math.sin(7 * a + ph[6]))
        lump = lambda a, q: .5 * math.sin(4 * a + 6 * q + ph[7]) + .32 * math.sin(9 * a - 11 * q + ph[8]) + .30 * math.sin(15 * a + 5 * q + ph[1])
        face = lambda a, q: c + way(a) * edge(a) * q + d * (R * (.34 * (1 - q ** 2.2) + .070 * lump(a, q) * min(q * 4, 1) * (1.05 - q) ** .35 + .06 * rib(a, .15) * q) + wave(a) * q * q)
        back = lambda a, q: c + way(a) * edge(a) * q + d * (wave(a) * q * q - R * (.07 + .30 * (1 - q) + .025 * lump(a, q)))
        n = len(s.rows); rings = [(face, q, 1) for q in s.rows] + [(back, .97, 1)] + [(back, q, 0) for q in (.97, .80, .55, .26)]; w = m + 1; ew, eh = EARTH[1] - EARTH[0], EARTH[3] - EARTH[2]; v0, v1 = ROWS[0]; P, UV, C = [], [], []
        for k, (f, q, raw) in enumerate(rings):
            for j in range(w):
                a = 2 * math.pi * (j % m) / m; p = P[k * w] if j == m else f(a, q) + r.normal(0, .012 * R, 3) * (0 < q < .9); y, z = (p - c) @ e / R / 1.32, (p - c) @ g / R / 1.32; P.append(p); low = .70 + .30 * step(-.7, .3, math.sin(a))
                mid = .25 + .5 * (half if raw or turf == "earth" else 1); UV.append((EARTH[0] + ew * mid + .47 * eh * SIZE[1] / SIZE[0] * y * (1 if raw else -1), EARTH[2] + eh * (.5 + .47 * z)) if raw or turf != "skin" else (.5 + .30 * y, v0 + (v1 - v0) * (.5 + .44 * z)))
                C.append([min(max(.80 + .30 * lump(a, q) - .22 * (1 - min(rib(a, .30), 1)) * q, .40), 1.0) * low * dim if raw else np.interp(q, [.26, .97], [.62, 1.0]) * low, 0, 0, 1])
        F = [q for k in range(len(rings) - 1) if k != n for j in range(m) for q in ([k * w + j, k * w + j + 1, (k + 1) * w + j + 1], [k * w + j, (k + 1) * w + j + 1, (k + 1) * w + j])]; A_ = np.array(P); N = np.zeros((len(P), 3)); F = [f for f in F if A_[f, 2].min() > -.55 * max(R / .6, 1) and np.linalg.norm(np.cross(A_[f[1]] - A_[f[0]], A_[f[2]] - A_[f[0]])) > 1e-7]
        for f in F: k = np.cross(A_[f[1]] - A_[f[0]], A_[f[2]] - A_[f[0]]); N[f] += k * (1 if k @ (d * (1 if f[0] < n * w else -1) * R + A_[f].mean(0) - c) > 0 else -1)
        for k in range(len(rings)): N[k * w] += N[k * w + m]; N[k * w + m] = N[k * w]
        s.wood.add(P, [unit(unit(q + d * 1e-6) + UP * .25) for q in N], UV, [(.5, .0)] * len(P), C, F); tan = lambda q: np.cross(d, q)
        for a, k in zip(A, S):                                                   # le radici grosse: dal colletto lungo il vecchio suolo, poi libere oltre l'orlo
            if math.sin(a) < -.55: continue
            q = way(a); rr = R * r.uniform(.085, .115) * (.70 + .40 * k); o = back(a, .90) + d * rr * .4; pts = [*collar(q), back(a, .62) - d * rr * .25, o]
            s.limb(pts, [rr * g for g in s.girths], 6, row, [.70, .55, .50, .50] if brown else [.62, .74, .88, .95], r.uniform(0, .4), [.2, .9, 1, 1] if brown else [0, 0, .25, .5]); v = unit(o - pts[2])
            s.trail(o, unit(v + d * r.uniform(-.1, .45) + tan(q) * r.normal(0, .3)), R * r.uniform(.40, .85) * k, rr * .66, 5, 2 if k > .8 else 1)
        for i in range(veins):                                                   # quelle di sotto: corrono sulla terra viva, mezze dentro, e penzolano dall'orlo
            a = ph[2] + i * 2.399 + r.normal(0, .3); turn = r.normal(0, .30); q0 = r.uniform(.10, .35); rr = R * r.uniform(.030, .052)
            if math.sin(a) < -.35: continue
            on = [face(a + turn * t, q0 + (.93 - q0) * t) + d * rr * .2 for t in (0, .33, .66, 1.0)]; b = len(s.wood.uv); s.tube([on[0] - d * rr * 2] + on, [rr * 1.2, rr * 1.15, rr, rr * .85, rr * .7], 4, [.6, .8, .95, 1, 1], dry=.35)
            u0, v = EARTH[0] + r.uniform(.02, .20), EARTH[2] + .02; s.wood.uv[b:] = [(u0 + .08 * (j % 5) / 4, v + (eh - .04) * (j // 5) / 4) for j in range(len(s.wood.uv) - b)]; s.trail(on[-1], unit(on[-1] - on[-2]), R * r.uniform(.20, .55), rr * .7, 4, i % 2, .5)
        for i in range(hairs): a = r.uniform(-.45, math.pi + .45); q = r.uniform(.50, 1.0); o = (face if i % 4 else back)(a, q); s.trail(o, unit(way(a) * .8 + d * r.uniform(0, .7) * (1 if i % 4 else -1) + r.normal(0, .3, 3)), R * r.uniform(.16, .42), R * r.uniform(.012, .022), 3, 0, .8, .25)
    def cave(s, rim, back):
        """tronco cavo: orlo di legno marcio e un buio che entra nel verso `back`"""
        n = len(rim); R = np.array(rim + rim[:1]); c = R[:-1].mean(0); rings = [R] + [c + (R - c) * q + back * d + s.r.normal(0, .010, R.shape) * (q < .9) for q, d in ((.74, .03), (.62, .16), (.40, .48))]; P = [p for q in rings for p in q]; w = n + 1
        for k in range(1, 4): P[k * w + n] = P[k * w]
        s.wood.add(P, [unit(c - p - back * .6) if k // w else unit(p - c - back) for k, p in enumerate(P)], [((k % w) / n * .5, (.05, .12, .19, .27)[k // w]) for k in range(len(P))], [(.5, .03)] * len(P), [[(.80, .52, .16, .0)[k // w], 0, 0, 1] for k in range(len(P))], [q for k in range(3) for j in range(n) for q in ([k * w + j, k * w + j + 1, (k + 1) * w + j + 1], [k * w + j, (k + 1) * w + j + 1, (k + 1) * w + j])])
    def ends(s, first, last, axis, tall, blades=9, warm=.35):
        """le due rotture; `tall` = quanto sono lunghe le schegge in cima e in fondo (0 = niente)"""
        n = len(first)
        if tall[0]: q = [first[(3 * n // 4 - k) % n] for k in range(n)]; s.snap(q + [q[0]], unit(axis(0) - axis(.02)), tall[0], s.r.uniform(.4, 2.6), blades, warm)
        if tall[1]: q = [last[(k + n // 4) % n] for k in range(n)]; s.snap(q + [q[0]], unit(axis(1) - axis(.98)), tall[1], s.r.uniform(.4, 2.6), blades, warm)

def stadium(L, w0, w1, bend=lambda x: 0.0):
    """il contorno a terra di un tronco lungo L, largo w0 da una parte e w1 dall'altra: punto e verso in fuori"""
    def loop(q):
        c = 2 * math.pi * q; x = L / 2 * math.copysign(abs(math.cos(c)) ** .55, math.cos(c)); g = math.copysign(abs(math.sin(c)) ** .55, math.sin(c)); w = w0 + (w1 - w0) * (x / L + .5); o = np.array([math.copysign(max(abs(x) / (L / 2) - .86, 0) / .14, x), g * 1.0]); o /= max(np.linalg.norm(o), 1e-6); return np.array([x, g * w + bend(x)]), o
    return loop

def log(seed, L, r0, r1, row, tall, stubs=(), shelf=(), bow=.05, hollow=False, thin=False):
    """un pezzo di fusto. `stubs` = (dove, angolo dal dorso, lungo), `shelf` = (dove, angolo, largo); `thin` = fusto sottile: mucchi piu' bassi, o la lettiera lo coprirebbe"""
    r = np.random.default_rng(seed); T = Log(r); rad = lambda t: r0 + (r1 - r0) * t; bend = lambda x: bow * math.cos(math.pi * x / L); axis = lambda t: np.array([(t - .5) * L, bend((t - .5) * L), rad(t) * .90 + .02 + .012 * math.sin(5 * t + seed)])
    round_ = lambda t, a: (lambda d: (lambda e: unit(UP * math.cos(a) + e * math.sin(a)))(unit(np.cross(UP, d))))(unit(axis(min(t + .02, 1)) - axis(max(t - .02, 0))))
    first, last = T.stem(axis, rad, L, row, 13, knots=[(t, math.pi + a, .22) for t, a, _ in stubs], jag=(.05 if hollow else .09, .09)); T.ends(first, last, axis, (0 if hollow else tall[0], tall[1]), 11)
    if hollow: T.cave(first, unit(axis(.02) - axis(0)))
    for t, a, l in stubs: d = unit(round_(t, a) + np.array([.35, 0, 0])); T.bough(axis(t) + d * rad(t) * .80, d, l, .016 + .022 * l, .10, .30, .10, int(7 * l) if l > .3 else 0, broken=l < .45)
    for t, a, w in shelf: d = round_(t, a); T.shelf(axis(t) + d * rad(t) * .95, d, w)
    T.heap(stadium(L, r0 * .84, r1 * .84, bend), .04 if thin else .10, seed + 40, *((.075, .13) if thin else ())); print(f"tronco {seed}: tris {len(T.wood.f)}, misura {np.ptp(np.array(T.wood.p), axis=0).round(2)}"); return T

def fallen(seed, L, r0, r1, row, plate, boughs, warm=.35, lift=.44, thin=False, turf="skin", dim=1.0, brown=False):
    """albero intero sradicato: la zolla in piedi da una parte (`turf`, `dim`, `brown`: Log.plate), il fusto che scende fino a terra, i rami rimasti"""
    r = np.random.default_rng(seed); T = Log(r); x0 = -L / 2 + .10; rad = lambda t: r0 + (r1 - r0) * t ** .9 + .07 * math.exp(-t * L / .20); ph = r.uniform(0, 6.28, 6); low = lambda t: rad(t) * .88 + .03
    axis = lambda t: np.array([x0 + t * L, .16 * math.sin(2.6 * t + ph[0]) - .16 * math.sin(ph[0]), low(t) + (lift - low(0)) * max(1 - t * 1.25, 0) ** 1.15]); first, last = T.stem(axis, rad, L, row, 15, n=10, u=(.02, 1.96)); T.ends(first, last, axis, (0, .20), 6, warm)
    c = axis(0) + [-.02, 0, .02]; d = unit(np.array([-1.0, 0, .12])); T.plate(c, d, plate, 9, row, lambda q: (axis(.075) + q * rad(.075) * .55, c - d * .40 * plate + q * plate * .36), turf, dim, brown, half=seed % 2 if turf == "skin" else 0)
    for q in range(boughs):
        t = .30 + .66 * (q + r.uniform(.1, .9)) / boughs; a = (1 if q % 2 else -1) * r.uniform(.25, 1.62); fwd = unit(axis(min(t + .02, 1)) - axis(t - .02)); side = unit(np.cross(UP, fwd)); d_ = unit(UP * math.cos(a) + side * math.sin(a) + fwd * r.uniform(.45, 1.0)); l = (1.45 - .80 * t) * r.uniform(.55, 1.05) * (.62 if math.cos(a) > .75 else 1); short = r.random() < .30
        T.bough(axis(t) + d_ * rad(t) * .80, d_, r.uniform(.10, .24) if short else l, .011 + .010 * l, .04, .34, .16, 0 if short else int(3 + 4.0 * l), broken=short or r.random() < .30)
    loop = stadium(L * .98, (r0 + .02) * .84, r1 * .84); T.heap(lambda q: (lambda p, o: (p + [x0 + L / 2, 0], o))(*loop(q)), .03 if thin else .05, seed + 40, *((.055, .11) if thin else (.07, .16)))
    around = lambda q: (lambda a: (np.array([c[0] + .20 * math.cos(a), plate * .96 * math.sin(a)]), unit(np.array([math.cos(a) * plate, math.sin(a) * .5]))))(2 * math.pi * q); T.heap(around, .14, seed + 41, .22, .34)
    print(f"sradicato {seed}: tris {len(T.wood.f)}, misura {np.ptp(np.array(T.wood.p), axis=0).round(2)}, quota {np.array(T.wood.p)[:, 2].min():.2f}-{np.array(T.wood.p)[:, 2].max():.2f}"); return T

# --- le specie ------------------------------------------------------------------------------------------------------------
def fir_sheet():
    bare = snag.silver(Strip(.60, .19, 9, W=1024, H=480, full=True))[0]
    return sheet([skin(Strip(2.4, .20, 1), .22, .62), skin(Strip(2.4, .15, 2), .74, .20), skin(Strip(2.4, .18, 3), .46, .40)], bare)
FIR = dict(node="TreeFirLog", sheet=fir_sheet, log=[lambda: log(3, 2.05, .225, .190, 0, (.10, .30), stubs=[(.46, .5, .12), (.78, -.8, .22)], bow=.06, hollow=True), lambda: log(5, 2.55, .165, .112, 1, (.36, .26), stubs=[(.22, -.6, .16), (.42, 1.0, .78), (.58, -1.1, .62), (.74, .3, .20), (.90, -.4, .30)], bow=.17), lambda: log(8, 2.30, .195, .150, 2, (.28, .20), stubs=[(.40, -.9, .18), (.66, -.5, .55), (.86, .7, .15)], shelf=[(.20, 1.05, .12), (.29, .85, .085), (.37, 1.10, .10), (.52, .95, .07)], bow=.11)],
    fallen=[lambda: fallen(4, 4.7, .175, .050, 2, .62, 15), lambda: fallen(9, 4.5, .190, .062, 0, .68, 13)])
def birch_sheet():
    """corteccia bianca, che resta attorno al legno quando dentro e' gia' marcio; poco muschio, siamo fra i sassi"""
    import birch
    def pale(k): c, lit, rough = birch.white(k, 11 + k.seed, .86); return c, lit, 1 - rough, .5 + 0 * lit, 1 - rough
    coat = lambda seed, rad, bare, moss: skin(Strip(2.4, rad, seed), bare, moss, pale, ("4c3c2e", "8f7c66", "8f613c"))
    return sheet([coat(1, .14, .16, .34), coat(2, .11, .40, .16), coat(3, .13, .28, .22)], snag.silver(Strip(.60, .13, 9, W=1024, H=480, full=True), ("4c3c2e", "8f7c66", "8f613c"))[0], ("2b2620", "5b5145", "6d6a64"), grass=("38331f", "675e3d", "5c4a38"))
BIRCH = dict(node="TreeBirchLog", ground=0, sheet=birch_sheet, extra={"bark_deep": 2.2},
    log=[lambda: log(31, 1.95, .150, .128, 0, (.08, .20), stubs=[(.62, .7, .16)], shelf=[(.30, .95, .085), (.44, .75, .065)], bow=.05, hollow=True, thin=True), lambda: log(35, 2.50, .118, .078, 1, (.26, .20), stubs=[(.30, -.7, .14), (.52, .9, .66), (.68, -1.0, .52), (.84, .4, .34)], bow=.19, thin=True), lambda: log(38, 2.25, .138, .102, 2, (.22, .16), stubs=[(.36, .8, .20), (.70, -.6, .48)], shelf=[(.18, -.9, .08), (.52, .95, .075)], bow=.13, thin=True)],
    fallen=[lambda: fallen(44, 4.4, .138, .052, 2, .56, 13, thin=True, turf="grass", brown=True), lambda: fallen(47, 4.2, .146, .056, 0, .60, 12, thin=True, turf="grass", brown=True)])
def bent_sheet():
    """pino della gola: il vento l'ha scorticato, resta legno d'argento con qualche lingua di corteccia arancio"""
    import pine
    coat = lambda seed, rad, bare, moss: skin(Strip(2.4, rad, seed), bare, moss, pine.bark(-2, -1))
    return sheet([coat(1, .15, .62, .22), coat(2, .12, .92, .05), coat(3, .14, .78, .12)], snag.silver(Strip(.60, .15, 9, W=1024, H=480, full=True))[0])
BENT = dict(node="TreeBentLog", folder="scots", ground=1, sheet=bent_sheet, fallen=[],
    log=[lambda: log(61, 1.90, .165, .135, 0, (.08, .34), stubs=[(.35, .6, .20), (.70, -.7, .42)], bow=.12, hollow=True, thin=True), lambda: log(64, 2.45, .130, .080, 1, (.30, .24), stubs=[(.22, .8, .30), (.44, -.9, .74), (.60, .6, .56), (.80, -.4, .40)], bow=.26, thin=True), lambda: log(67, 2.15, .150, .105, 2, (.30, .30), stubs=[(.30, -.7, .16), (.56, .8, .60), (.82, .2, .28)], bow=.17, thin=True)])
KINDS = {"fir": FIR, "birch": BIRCH, "bent": BENT}

LOG = (2.2, .42, .40, 1.2); FALLEN = (4.4, .50, .42, 2.4); UNDER = (-2.2, 0, -1.95, .16, 1.3, 0, 2.2, 0)      # la zolla poggia, il fusto scende e tocca in fondo
home = lambda k: KINDS[k].get("folder", k)
GAME = {k: dict(folder=home(k), node=v["node"], wood_of={"": f"tree_{k}_log_wood"}, needs=[f"assets/environment/trees/{home(k)}/tree_{home(k)}_cut_v01.png"], materials={f"tree_{k}_log_wood": dict(cut=f"tree_{home(k)}_cut", ground=v.get("ground", 2), height=5, bend=0, extra=v.get("extra", {}))},
    scenes={f"tree_{k}_log": dict(looks=[f"{k}_log_{c}" for c in "abc"[:len(v["log"])]], log=LOG), **({f"tree_{k}_fallen": dict(looks=[f"{k}_fallen_{c}" for c in "ab"[:len(v["fallen"])]], log=FALLEN, plate=(-2.15, .45, 1.05, 1.15), under=UNDER)} if v["fallen"] else {})}) for k, v in KINDS.items()}

if __name__ == "__main__":
    D, KIND = sys.argv[1], sys.argv[2] if len(sys.argv) > 2 else "fir"; k = KINDS[KIND]
    if "--shapes" not in sys.argv: k["sheet"]().save(f"{D}/tree_{KIND}_log_wood.png")
    for name in ("log", "fallen"):
        for i, make in enumerate(k[name]): kit.glb(f"{D}/tree_{KIND}_{name}_{chr(97 + i)}.glb", [("legno", make().wood)], k["node"])
