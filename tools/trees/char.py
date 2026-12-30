"""Alberi carbonizzati della Foresta morta, di un incendio di anni fa: crosta di carbone a blocchi con la cenere sugli spigoli, lingue dove e' caduta e si vede il
legno, rami consumati a punta, base scavata dal fuoco dal lato da cui e' passato. In piedi, spezzati, ceppo, tronchi a terra e sradicati.
  python char.py <cartella> char   [--shapes = senza rifare le texture] [--only=wood|log = una texture sola, niente forme]
Scrive tree_char_a/b/c, tree_char_broken_a/b/c, tree_char_stump, tree_char_butt, tree_char_log_a/b/c, tree_char_fallen_a/b (.glb) e le loro texture."""
import math, sys
import kit, trunk, snag, logs, cut
import numpy as np
from PIL import Image
from kit import UP, unit
from trunk import rgb, step, blur, fbm, plates, lamp, Foot

# --- la pelle ----------------------------------------------------------------------------------------------------------------------
WOOD = ("40352b", "9c8c75", "80593a")          # legno rimasto scoperto: bruno-argento, piu' caldo dove la crosta e' caduta da poco
ASH = "a59a86"
def coals(k):
    """crosta di carbone «a coccodrillo»: blocchi divisi da spacchi, dentro ognuno spacchi piu' fini, cenere sugli spigoli. Torna quello che torna trunk.scales"""
    N, r, H, W = k.N, k.r, k.H, k.W; warp = N(16, 1) * .050 + N(5, 2) * .020; up = k.ln[:, None] + N(14, 3) * .020 + N(4, 19) * .007
    e1, w1, n1 = plates(k.coat((.050, .084), warp, up), 26000, .80, r, (120, 90)); e2, w2, n2 = plates(k.coat((.019, .026), warp, up), 90000, .74, r, (40, 40))
    wide = .16 + .34 * step(-.9, 1.0, N(20, 31) + .5 * N(7, 32)); edge = np.clip(e1 / wide, 0, 1); fine = np.clip(e2 / .34, 0, 1); rise = r.random(n1)[w1]; chip = r.random(n2)[w2]
    h = edge ** .6 * (.62 + .38 * rise) + .26 * fine * edge + .16 * (chip - .5) * edge + .05 * N(2.5, 7) * edge; lit = lamp(blur(h, 1.0, (False, True)))
    tone, hue = r.random(n1)[w1], r.random(n1)[w1]; c = rgb("1e1814") * (1 - tone)[..., None] + rgb("382f27") * tone[..., None]; c = np.where((hue > .90)[..., None], c * .70 + rgb("4a3427") * .30, c); c = c * (.80 + .40 * chip)[..., None]
    crack = blur(edge * (.55 + .45 * fine), .7, (False, True))[..., None]; c = c * (.40 + .95 * lit)[..., None] * (.35 + .65 * crack)
    rim = np.clip(edge * 2.2, 0, 1) * step(.98, .42, edge * fine); ash = np.clip((lit - .62) * 2.6, 0, 1) * (.35 + .65 * rim) * step(.30, .62, fbm(k.P * 8, 57) + .10 * N(5, 58)); c = c + (rgb(ASH) - c) * (.62 * ash)[..., None]        # la cenere resta dove il blocco guarda in su
    return c, lit, edge, chip, crack

def stripped(k, c, lit, f, tints=WOOD):
    """`f` > 0 = crosta caduta: legno con le fibre, fuliggine verso l'orlo e a strisce, sotto l'orlo ombra"""
    wood, _ = snag.silver(k, tints); P = k.P; bare = step(.0, .030, f)[..., None]; near = step(.42, .02, f); turn = k.u[None] + .30 * k.ln[:, None]; run = np.dstack([np.cos(turn) * k.around * 60, np.sin(turn) * k.around * 60, np.broadcast_to(k.ln[:, None] * 1.3, f.shape)])
    soot = np.clip(.62 * near + .75 * step(.50, .72, fbm(run, 77)) + .35 * step(.55, .7, fbm(P * 21, 78, 2)), 0, .92)[..., None]; wood = wood * (1 - soot) + rgb("231d19") * (.6 + .6 * lit)[..., None] * soot
    under = step(.065, .015, f)[..., None] * bare; lip = (step(-.10, -.015, f) * (1 - bare[..., 0]))[..., None]; c = c * (1 - .35 * lip) + rgb(ASH) * (.35 + .55 * lit)[..., None] * .22 * lip; return c * (1 - bare) + wood * (1 - .55 * under) * bare

def burnt(k, c, lit):
    """quello che il fuoco ha fatto al fusto: crosta intera in basso, a lingue piu' su; la base scavata e' nera, coi labbri di legno"""
    P = k.P; f = (k.z - 1.80) / 2.5 + 1.75 * (fbm(P * [6.5, 6.5, 1.5], 71) - .5) + .30 * (fbm(P * [28, 28, 10], 72, 2) - .5); f = np.where(k.z < .95, f - step(.95, .80, k.z) * 1.5, f); c = stripped(k, c, lit, f)
    into = np.linalg.norm(PLAIN.smooth(k.W, k.H)[0] - P, axis=2) * (1 + 1.1 * (fbm(P * 26, 95) - .5)); lips = step(.002, .009, into) * step(.026, .013, into); hole = step(.011, .030, into)
    mid = (3.60 + step(.28, .60, k.z) * (1.15 * (k.z - .28) + 3.2 * (fbm(np.dstack([k.z * 3.1, 0 * k.z, 0 * k.z]), 96, 3) - .5))) / 24 * 2 * math.pi; off = np.abs(k.u[None] - mid) * k.around; half = np.interp(k.z, [.30, .50, .95, 1.45, 1.75], [.046, .024, .015, .010, .0]) * np.clip(2.6 * fbm(P * [4, 4, 11], 97, 2) - .45, 0, 2); hole = np.maximum(hole, step(1.05, .75, off / np.maximum(half, 1e-4)) * step(.22, .34, k.z)); lips = np.maximum(lips, step(1.9, 1.15, off / np.maximum(half, 1e-4)) * step(.26, .40, k.z) * .8) * (1 - hole)
    wood, _ = snag.silver(k, WOOD); c = c * (1 - .72 * lips)[..., None] + wood * .80 * (.72 * lips)[..., None]; c = c * (1 - .93 * hole)[..., None] + rgb("0d0b0a") * hole[..., None] * (.6 + .5 * lit)[..., None]
    grey = step(.20, .02, k.z) * step(.36, .60, fbm(P * 13, 91) + .12 * (fbm(P * 50, 92, 2) - .5)); return c * (1 - .55 * grey)[..., None] + rgb("57514a") * (.55 + .55 * lit)[..., None] * (.55 * grey)[..., None]          # cenere ai piedi

# --- il piede: tutti uguali e scavati dalla stessa parte, quella da cui e' passato il fuoco --------------------------------------------
TOP = .14                                         # in cima alla texture: legno nudo, chiaro sopra e bruciato sotto (rotture e rami)
ROOTS = [(-125, .94, .116, .185, .17), (-50, 1.04, .118, .200, -.18), (8, .72, .094, .145, .10), (60, .98, .108, .165, -.22), (114, .68, .092, .140, .08), (177, 1.06, .120, .195, .20)]
STEM = [(z, r * .20 / .19, s) for z, r, s in trunk.STEM] + [(2.60, .150, 1.25), (3.25, .134, 1.5)]
class Burnt(Foot):
    def __init__(s, hollow): super().__init__(ROOTS, STEM, wide=.20 / .19, size=(384, 768 - round(TOP * 768))); s.hollow = hollow
    def net(s):
        ring, g, at = super().net()
        if s.hollow:                              # la valle fra le due radici davanti: (anello, raggio, quota, quanto si aprono i fianchi)
            for i, r, z, out in ((2, .285, .030, 1.0), (3, .165, .050, 1.0), (4, .078, .240, .985), (5, .105, None, .97)):
                v = ring[i][3]; d = v[:2] / np.linalg.norm(v[:2]); ring[i][3] = [*(d * r), v[2] if z is None else z]
                for j in (2, 4): ring[i][j][:2] *= out
        return ring, g, at
    def mesh(s, **k): P, N, UV, G, F = super().mesh(**k); return P, N, [(u, TOP + (1 - TOP) * v) for u, v in UV], G, F
PLAIN, FOOT = Burnt(False), Burnt(True)

def sheet():
    band = 768 - FOOT.size[1]; k = logs.Strip(.85, .19, 9, W=768, H=2 * band, full=True); wood, lit = snag.silver(k, ("5a4a38", "b09a78", "96693f")); y = (np.arange(k.H) + .5)[:, None] / k.H + .16 * (fbm(k.P * [3, 26, 26], 61) - .5)
    crust = coals(k)[0]; q = step(.50, .70, y)[..., None]; wood = wood * (1 - .45 * step(.30, .55, y))[..., None]; wood = wood * (1 - q) + crust * .95 * q
    top = trunk.shrink(np.dstack([wood, np.zeros(wood.shape[:2])]).clip(0, 1), (384, band)); low = trunk.paint(FOOT, bark=coals, over=burnt, moss=(0.0, "3a3833", "6b675c"), root="3a332d"); im = Image.new("RGBA", (384, 768)); im.paste(top, (0, 0)); im.paste(low, (0, band)); return im

# --- pezzi ---------------------------------------------------------------------------------------------------------------------------
class Char(snag.Snag):
    burnt = (.085, TOP - .006, .10); bare = (.010, TOP - .006, .13)          # rami tutti neri; rami chiari che finiscono neri
    squash = .46                                  # quanto e' alta la fascia del legno nudo rispetto a quella di snag.py
    def snap(s, *a, **k): n = len(s.wood.uv); super().snap(*a, **k); s.wood.uv[n:] = [(u, v * s.squash) for u, v in s.wood.uv[n:]]; s.wood.n[n:] = [unit(q * [1, 1, .45] + [1e-6, 0, 0]) for q in s.wood.n[n:]]
    def tube(s, *a, **k):
        """nei vertici il raggio e' scritto piu' grosso del vero: per tree_wood.gdshader i rametti sotto il pixel guardano in su, e con la neve un ramo nero sparirebbe nel bianco.
        Cosi' lo fanno solo le punte, il resto tiene il fianco nero"""
        n = len(s.wood.c); super().tube(*a, **k)
        for q in s.wood.c[n:]: q[3] = min(.2 + (q[3] - .2) * 1.7, 1)
    def spike(s, o, d, L, rad, rise=0.0):
        """ramo consumato dal fuoco: grosso all'attacco, si torce, finisce a punta"""
        r = s.r; side = unit(np.cross(UP, d)); b = r.normal(0, .13, 2); path = lambda t: o + d * L * t + side * L * (b[0] * t + b[1] * math.sin(3.6 * t)) * t + UP * L * (rise * t * t - .10 * t); ks = [min(.05 / L, .25), .42, 1.0] if L < .45 else [.05 / L, .30, .64, 1.0]
        n = len(ks) + 1; s.tube([o - d * .05 - UP * rad * .7] + [path(t) for t in ks], [rad * 1.9 + .004] + [rad * (1.06 - .62 * t) for t in ks[:-1]] + [.003], 5 if rad > .017 else 4, [.70, .88] + [1.0] * (n - 2), tall=[1.5, 1.15] + [1] * (n - 2), mouth=unit(d * [1, 1, 0]), point=True, band=s.burnt)
    def antler(s, o, d, L, rad, rise, bare):
        """ramo grosso consumato: cambia verso a ogni nodo, e da ogni nodo ne esce uno piu' piccolo"""
        r = s.r; side = unit(np.cross(UP, d)); n = 4; pts, go = [o + d * .05], [d]; y = d
        for i in range(n): y = unit(y + side * r.normal(0, .30) + UP * (rise * (i + 1) / n + r.normal(0, .20)) + d * .25); pts.append(pts[-1] + y * L / n * r.uniform(.8, 1.2)); go.append(y)
        w = [rad * q for q in (1.10, .92, .72, .48)] + [.003]; s.tube([o - d * .06 - UP * rad * .8] + pts, [rad * 2.0 + .004] + w, 5, [.66, .85, 1, 1, 1, 1], tall=[1.5, 1.2, 1, 1, 1, 1], mouth=unit(d * [1, 1, 0]), point=True, band=s.bare if bare else s.burnt); g = r.choice([-1, 1])
        for i in range(1, n):
            g = -g; e = unit(go[i] * .55 + np.cross(UP, go[i]) * g * r.uniform(.6, 1.0) + UP * r.uniform(-.30, .45)); l = L * r.uniform(.24, .42) * (1.15 - .2 * i); a = pts[i]; b = a + e * l * .5; c = b + unit(e + UP * r.uniform(-.2, .7) + go[i] * r.uniform(-.2, .5)) * l * .5; q = w[i] * .62; s.tube([a, b, c], [q, q * .66, .002], 4 if q > .010 else 3, [.9, 1, 1], point=True, band=s.burnt)
            if l > .26: s.tube([b, b + unit(e - go[i] * g * .5 + UP * r.uniform(-.4, .4)) * l * .36], [q * .55, .002], 3, [1, 1], point=True, band=s.burnt)

def fallen_bark(m, spots=((-2.6, .74, .075), (-1.95, .98, .055), (-1.15, .80, .085), (-.45, 1.10, .05), (.9, .95, .06), (2.4, .90, .07)), seed=31):
    r = np.random.default_rng(seed)
    for a0, q, w in spots:
        a = a0 + r.uniform(-.1, .1); c = np.array([math.cos(a) * q, math.sin(a) * q, .004]); a = r.uniform(0, 6.28); d, e = np.array([math.cos(a), math.sin(a), 0]), np.array([-math.sin(a), math.cos(a), 0]); l = w * r.uniform(1.1, 1.7); h = w * r.uniform(.30, .45); g = r.uniform(-.25, .25); u0, v0 = r.uniform(.1, .8), r.uniform(.60, .70)
        rim = [c + d * l * x + e * w * .6 * y + UP * (z * h + g * h * x) for x, y, z in ((-1, -.7, .75), (-.2, -1, .95), (.9, -.6, .70), (1, .5, .55), (.1, 1, .80), (-.9, .6, .60))]; low = [p * [1, 1, 0] + (p - c) * [.10, .10, 0] - UP * .012 for p in rim]; n = len(rim); mid = c + UP * h * 1.15
        P = [mid] + rim + low; N = [UP] + [unit(UP + (p - c) * [6, 6, 0]) for p in rim] + [unit((p - c) * [1, 1, 0] + UP * .02) for p in low]; UV = [(u0, v0)] + [(u0 + (p - c) @ e / 1.3, v0 + (p - c) @ d * .24) for p in rim] + [(u0 + (p - c) @ e / 1.3 * 1.2, v0 + (p - c) @ d * .30) for p in low]
        m.add(P, N, UV, [(0, 1.0)] * len(P), [[1, 0, 0, 1]] * (n + 1) + [[.55, 0, 0, 1]] * n, [t for i in range(n) for t in ([0, 1 + i, 1 + (i + 1) % n], [1 + i, 1 + n + i, 1 + n + (i + 1) % n], [1 + i, 1 + n + (i + 1) % n, 1 + (i + 1) % n])])

def gnaw(r, lo, hi, n):
    """dove il fuoco ha mangiato il legno: quanto resta del raggio all'angolo `a` e alla quota `z`"""
    bites = [(r.uniform(0, 6.28), r.uniform(lo, hi), r.uniform(.18, .50), r.uniform(.16, .42)) for _ in range(n)]; ph = r.uniform(0, 6.28, 4)
    def left(a, z): k = step(.86, 1.20, z); return 1 + k * (.085 * math.sin(2 * a + 1.9 * z + ph[0]) + .055 * math.sin(3 * a - 2.6 * z + ph[1]) + .050 * math.sin(4.3 * z + ph[2]) - sum(d * math.exp(-((z - q) / h) ** 2) * max(math.cos(a - b), 0) ** 2 for b, q, h, d in bites))
    return left

def shade(P, F):
    """normali dalla maglia"""
    A = np.array(P); N = np.zeros_like(A)
    for f in F: N[f] += np.cross(A[f[1]] - A[f[0]], A[f[2]] - A[f[0]])
    return N

def bole(T, axis, thick, left, H, zs):
    """il piede, poi il fusto anello per anello fino a `H`: stesse colonne, niente giunta. Torna l'ultimo anello"""
    P, N, UV, G, F = FOOT.mesh(); P = [np.array(p) for p in P.tolist()]; n0 = len(P); w = 13
    for i, p in enumerate(P):
        z = p[2]; q = left(math.atan2(p[1], p[0]), z); P[i] = np.array([*(p[:2] * q + axis(max(z, 0))[:2]), z])
    ring = [n0 - w + j for j in range(w)]; ang = [math.atan2(*(P[j] - axis(FOOT.top))[[1, 0]]) for j in ring]; u = [UV[j][0] for j in ring]; F = [list(f) for f in F]; N = [np.array(q) for q in N]; G = list(G); UV = list(UV)
    for z in zs:
        q = (z - FOOT.top) % 2; q = q if q < 1 else 2 - q; at = len(P); o = axis(z)
        for j in range(w): a = ang[j]; P.append(o + np.array([math.cos(a), math.sin(a), 0]) * max(thick(z) * left(a, z), .010)); UV.append((u[j], TOP + .012 + .20 * q)); G.append(0); N.append(np.zeros(3))
        F += [t for j in range(w - 1) for t in ([ring[j], ring[j + 1], at + j + 1], [ring[j], at + j + 1, at + j])]; ring = [at + j for j in range(w)]
    M = shade(P, F); high = [i for i, p in enumerate(P) if p[2] > .9]
    for i in high: N[i] = M[i]
    k = {}                                                           # la cucitura: stesso punto, stessa normale
    for i in high: k.setdefault(tuple(np.round(P[i], 4)), []).append(i)
    for same in k.values():
        s = unit(sum(M[i] for i in same))
        for i in same: N[i] = s
    T.wood.add(P, N, UV, [(0, g) for g in G], [[snag.LIGHT(p[2]), 0, 0, 1] for p in P], F); T.bones += [(axis(z), thick(z)) for z in np.arange(0, H, .01)]; return [P[i] for i in ring]

def crown(T, rim, axis, deep, side, tall):
    """la cima cava: il fuoco e' salito dentro come in un camino. Orlo sottile strappato, alto da una parte, dentro buio"""
    r = T.r; n = len(rim) - 1; c = np.mean(rim[:-1], axis=0); out = []
    for j in range(n): a = math.atan2(*(rim[j] - c)[[1, 0]]); out.append(rim[j] + UP * (tall * max(math.cos(a - side), 0) ** 1.6 + r.uniform(-.05, .09)) - (rim[j] - c) * .10 * max(math.cos(a - side), 0))
    out.append(out[0]); b = len(T.wood.p) - len(rim); T.wood.p[b:] = out; low = min(p[2] for p in out); cx = lambda z: axis(z) * [1, 1, 0]; rings = [out] + [[cx(z) + (p - cx(p[2])) * [1, 1, 0] * q + UP * z_ for p, z_ in zip(out, zz)] for q, z, zz in ((.72, low, [p[2] - .06 for p in out]), (.60, low - deep * .5, [low - deep * .5] * (n + 1)), (.30, low - deep, [low - deep] * (n + 1)))]
    P = [p for q in rings for p in q]; w = n + 1; T.wood.add(P, [unit(unit((cx(p[2]) - p) * [1, 1, 0]) + UP * .22) for p in P], [((k % w) / n * .9, (.078, .105, .120, .128)[k // w]) for k in range(len(P))], [(0, 0)] * len(P), [[(1.0, .62, .18, .0)[k // w], 0, 0, 1] for k in range(len(P))], [t for k in range(3) for j in range(n) for t in ([k * w + j, k * w + j + 1, (k + 1) * w + j + 1], [k * w + j, (k + 1) * w + j + 1, (k + 1) * w + j])])

# --- in piedi ------------------------------------------------------------------------------------------------------------------------
def standing(seed, H, tip, limbs, bites, kind="spear"):
    """`tip` = raggio in cima, `limbs` = quanti rami, `kind`: spear = a punta, flue = cima cava, fork = due punte"""
    r = np.random.default_rng(seed); T = Char(r); ph = r.uniform(0, 6.28, 2); lean = r.normal(0, .026, 2); T0 = FOOT.top; quota, girth = [z for z, _, _ in FOOT.stem], [q for _, q, _ in FOOT.stem]; left = gnaw(r, 1.3, H - .5, bites)
    axis = lambda z: (lambda k: np.array([lean[0] * k + .13 * math.sin(2.5 * k / H * math.pi / 2 + ph[0]) * k / H, lean[1] * k + .10 * math.sin(2.0 * k / H * math.pi / 2 + ph[1]) * k / H, z]))(max(z - 1.0, 0))
    thick = lambda z: float(np.interp(z, quota, girth)) if z < T0 else tip + (girth[-1] - tip) * max(1 - (z - T0) / (H - T0), 0) ** (.66 if kind != "flue" else 1.0)
    zs = [T0 + i / 3 for i in range(1, int((H - T0 - .12) * 3) + 1)] + [H]; rim = bole(T, axis, thick, left, H, zs)
    if kind == "flue": crown(T, rim, axis, .62, r.uniform(1.2, 2.2), .62)
    else: b = len(T.wood.p); T.wood.add(rim + [axis(H) + UP * .05 + [.02, .01, 0]], [unit(p - axis(H) + UP * .02) for p in rim] + [UP], [(j / 12 * .9, .115) for j in range(13)] + [(.4, .125)], [(0, 0)] * 14, [[1, 0, 0, 1]] * 14, [[j, j + 1, 13] for j in range(12)])
    if kind == "fork":                                              # la seconda punta: esce dal fusto e sale
        z = 2.30; a = r.uniform(-.4, .5); d = np.array([math.cos(a), math.sin(a), 0]); o = axis(z); R = thick(z); h = H - z - .50; p = [o + d * R * .25 - UP * .16, o + d * R * 1.05 + UP * .16, o + d * (R + .30) + UP * h * .40, o + d * (R + .40) + UP * h * .74 + [.02, .05, 0], o + d * (R + .60) + UP * h]; T.tube(p, [R * .74, R * .70, R * .56, R * .38, .006], 8, [.75, .92, 1, 1, 1], tall=[1.5, 1.25, 1, 1, 1], point=True, band=(TOP + .02, TOP + .30, .20))
        for t, l in ((.45, .34), (.62, .20), (.80, .22)): g = p[1] + (p[-1] - p[1]) * t; b_ = a + r.choice([-1, 1]) * r.uniform(.5, 1.6); T.spike(g, unit([math.cos(b_), math.sin(b_), .25]), l * r.uniform(.8, 1.3), .014)
    rot = r.uniform(0, 6.28); lee = r.uniform(-.6, 3.6); hi = H - (.30 if kind != "flue" else .20)      # da una parte i rami sono rimasti, dall'altra solo monconi
    for j in range(limbs):
        u = (j + r.uniform(.1, .9)) / limbs; z = 1.20 + (hi - 1.20) * u; a = rot + j * 2.399 + r.normal(0, .3); stay = .5 + .5 * math.cos(a - lee); d = unit([math.cos(a), math.sin(a), r.uniform(.05, .45) + .75 * u]); south = max(-math.sin(a), 0); o = axis(z) + d * [1, 1, 0] * thick(z) * left(a, z) * .84; L = (.45 + .95 * stay) * (1 - .42 * u) * (1 - .35 * south) * r.uniform(.75, 1.2)
        if u > .16 and r.random() < .20 + .60 * stay: T.antler(o, d, L, .018 + .017 * L, r.uniform(.15, .75), r.random() < .40)
        else: T.spike(o, d, r.uniform(.10, .36), r.uniform(.015, .027), rise=r.uniform(-.25, .45))
    fallen_bark(T.wood); print(f"{kind} {seed}: tris {len(T.wood.f)}, misura {np.ptp(np.array(T.wood.p), axis=0).round(2)}"); return T

def snapped(seed, h, tall, limbs, bites):
    """spezzato a `h` metri, dopo l'incendio: dentro il nero il legno e' chiaro"""
    r = np.random.default_rng(seed); T = Char(r); side = r.uniform(0, 6.28); ph = r.uniform(0, 6.28, 3); lean = r.normal(0, .035, 2); axis = lambda z: np.array([lean[0] * max(z - 1, 0), lean[1] * max(z - 1, 0), z]); quota, girth = [z for z, _, _ in FOOT.stem], [q for _, q, _ in FOOT.stem]; left = gnaw(r, 1.2, h - .1, bites); thick = lambda z: float(np.interp(z, quota, girth))
    rim = lambda a: h + .08 * math.sin(3 * a + ph[0]) + .06 * math.sin(7 * a + ph[1]) + .04 * math.sin(12 * a + ph[2]) + tall * .72 * max(math.cos(a - side), 0) ** 5
    P, N, UV, G, F = FOOT.mesh(top=max(z for z in quota if z < h + .05), fine=99); at = FOOT.net()[2]; tex = lambda z: TOP + (1 - TOP) * (1 - float(np.interp(z, quota, at[5:]))); P = [np.array(p) for p in P.tolist()]; w = 4 * FOOT.nr + 1
    for i in range(len(P) - w, len(P)): p = P[i]; z = rim(math.atan2(p[1], p[0])); UV[i] = (UV[i][0], tex(z)); P[i] = np.array([p[0], p[1], z])
    P = [np.array([*(p[:2] * left(math.atan2(p[1], p[0]), p[2]) + axis(max(p[2], 0))[:2]), p[2]]) for p in P]; T.wood.add(P, N, UV, [(0, g) for g in G], [[snag.LIGHT(p[2]), 0, 0, 1] for p in P], F); T.snap(P[-w:], UP, tall, side, 20)
    for q in range(limbs):
        z = np.interp(q, [0, max(limbs - 1, 1)], [1.15, h - .15]) + r.normal(0, .05); a = side + 1.0 + q * 2.399; d = unit([math.cos(a), math.sin(a), r.uniform(.1, .8)]); o = axis(z) + d * [1, 1, 0] * thick(z) * left(a, z) * .84
        if q % 2 == 0 and h > 1.8: T.antler(o, d, r.uniform(.45, .85), .025, r.uniform(.15, .7), r.random() < .45)
        else: T.spike(o, d, r.uniform(.09, .26), r.uniform(.013, .020), rise=r.uniform(-.2, .4))
    fallen_bark(T.wood); print(f"spezzato {seed}: tris {len(T.wood.f)}, misura {np.ptp(np.array(T.wood.p), axis=0).round(2)}"); return T

# --- a terra -------------------------------------------------------------------------------------------------------------------------
class Burned(Char, logs.Log):
    burnt, bare, squash = (.215, .296, .10), (.04, .296, .13), 1
    def stem(s, axis, rad, L, row, rings, u=(.02, .98), **k):
        """la pelle va e torna (l'anello 8 cade sulla piega): da un capo all'altro della striscia si vedrebbe il taglio. Riga negativa = la stessa pelle girata"""
        n = len(s.wood.uv); out = super().stem(axis, rad, L, row, rings, u=(.02, .02 + .96 * rings / 8) if u[1] > 1 else u, **k); fold = lambda q: q if q <= .98 else 1.96 - q; s.wood.uv[n:] = [(fold(a) if row >= 0 else 1 - fold(a), b) for a, b in s.wood.uv[n:]]; return out
    def bough(s, o, d, L, rad, *_, **__): s.antler(o, d, L, rad * 1.3, .30, s.r.random() < .35) if L > .32 else s.spike(o, d, L, rad)
logs.Log = Burned

def crust(k, bare):
    """la pelle di un fusto steso, come logs.skin: crosta e legno, cenere e terra ai fianchi, niente muschio"""
    c, lit, edge, chip, crack = coals(k); c = c * [.62, .63, .65]; P = k.P; fuzz = fbm(P * 60, 31); f = bare * 1.7 - 1.05 + .30 * k.up + 1.6 * (fbm(P * [1.7, 7, 7], 71) - .5) + .32 * (fbm(P * [10, 28, 28], 72, 2) - .5); c = stripped(k, c, lit, f); c = c * (.62 + .38 * step(.02, .20, k.z))[..., None]
    lic = step(.66, .75, fbm(P * [10, 15, 15], 51)) * step(.1, .5, k.up); c = c * (1 - .30 * lic)[..., None] + rgb("8d8874") * (.60 + .4 * lit)[..., None] * (.30 * lic)[..., None]
    soil = step(.060, .012, k.z - .075 * (fbm(P * 13, 81) - .42) - .02 * (fuzz - .5)); top = step(.68, .76, fbm(P * [6, 13, 13], 91) + .10 * (fuzz - .5)) * step(.70, .95, k.up); return np.dstack([c, np.maximum(soil, top)]).clip(0, 1)
def log_sheet():
    k = logs.Strip(.60, .19, 9, W=1024, H=480, full=True); wood, _ = snag.silver(k, ("5a4a38", "b09a78", "96693f")); y = (np.arange(k.H) + .5)[:, None] / (2 * logs.SIZE[1] * logs.BARE) + .16 * (fbm(k.P * [3, 26, 26], 61) - .5); q = step(.52, .72, y)[..., None]; wood = wood * (1 - .4 * step(.35, .6, y))[..., None] * (1 - q) + coals(k)[0] * q
    return logs.sheet([crust(logs.Strip(2.4, .20, 1), .26), crust(logs.Strip(2.4, .15, 2), .60), crust(logs.Strip(2.4, .18, 3), .42)], wood, soil=("291f18", "54452f", "574e43"))
LOGS = [lambda: logs.log(13, 2.10, .215, .185, 0, (.10, .30), stubs=[(.40, .6, .14), (.72, -.8, .40)], bow=.05, hollow=True), lambda: logs.log(17, 2.50, .170, .115, 1, (.32, .24), stubs=[(.20, -.7, .16), (.45, .9, .62), (.70, -.9, .50), (.88, .3, .18)], bow=.15), lambda: logs.log(23, 2.25, .190, .150, 2, (.26, .30), stubs=[(.35, -.8, .24), (.62, .5, .45), (.84, -.4, .16)], bow=.10)]
FALLEN = [lambda: logs.fallen(15, 4.6, .180, .052, 2, .60, 8, turf="earth", dim=.62), lambda: logs.fallen(26, 4.5, .185, .060, -2, .66, 8, turf="earth", dim=.62)]

LAND = dict(litter=1, litter_far=1.9, fx="wood", girth=.20, sway=.9)
GAME = {"char": dict(folder="char", node="TreeChar", wood_of={"": "tree_char_wood", "_log": "tree_char_log_wood", "_fallen": "tree_char_log_wood"},
    materials={"tree_char_wood": dict(cut="tree_char_cut", ground=1, height=5.2, bend=.016, extra={"girth": .2, "bark_v": round(.3055 * (1 - TOP), 4), "bark_deep": 10.0}),
        "tree_char_log_wood": dict(cut="tree_char_cut", ground=1, height=5, bend=0, extra={"bark_deep": 7.0})},
    scenes={"tree_char": dict(LAND, looks=["char_a", "char_b", "char_c"], butt="char_butt", stump="char_stump", hits=3, sheds={snag.TWIG: 9}, icon="tree_ash", lying=(3.3, .22, 4.3)),
        "tree_char_broken": dict(LAND, looks=["char_broken_a", "char_broken_b", "char_broken_c"], butt="char_butt", stump="char_stump", keep_stump=True, hits=2, sway=.5, sheds={snag.TWIG: 5}, icon="tree_ash_broken", lying=(1.0, .19, 1.6)),
        "tree_char_log": dict(looks=[f"char_log_{c}" for c in "abc"], log=logs.LOG), "tree_char_fallen": dict(looks=["char_fallen_a", "char_fallen_b"], log=logs.FALLEN, plate=(-2.15, .45, 1.05, 1.15), under=logs.UNDER)})}

UPRIGHT = [lambda: standing(4, 5.30, .020, 22, 7), lambda: standing(9, 4.05, .096, 18, 6, "flue"), lambda: standing(16, 4.95, .022, 18, 6, "fork")]
BROKEN = [lambda: snapped(6, 2.10, .70, 6, 4), lambda: snapped(11, 1.62, .55, 3, 3), lambda: snapped(19, 2.05, .62, 5, 4)]
if __name__ == "__main__":
    D = sys.argv[1]; save = lambda name, m: kit.glb(f"{D}/tree_char_{name}.glb", [("legno", m)], "TreeChar"); only = [a[7:] for a in sys.argv if a.startswith("--only=")]
    if "--shapes" not in sys.argv:
        if not only or "wood" in only: sheet().save(f"{D}/tree_char_wood.png")
        if not only or "log" in only: log_sheet().save(f"{D}/tree_char_log_wood.png")
        cut.paint_cut(("bf925e", "98683d", "5c3b24", "0f0c0a")).save(f"{D}/tree_char_cut.png")
        if only: sys.exit()
    for i, make in enumerate(UPRIGHT): save("abc"[i], make().wood)
    for i, make in enumerate(BROKEN): save("broken_" + "abc"[i], make().wood)
    m = kit.piece(cut.top(.20), FOOT, fallen_bark); save("stump", m); print("CEPPO tris", len(m.f)); save("butt", kit.piece(cut.butt(.20)))
    for name, forms in (("log", LOGS), ("fallen", FALLEN)):
        for i, make in enumerate(forms): save(f"{name}_{'abc'[i]}", make().wood)
