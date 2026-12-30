"""Pini: silvestre (scots) e piegato dal vento (bent, con il secco e lo spezzato), con gli stessi aghi. Chioma a nuvole: ogni ramo grosso porta
uno o piu' cuscini di ciuffi, ogni cuscino nasce dai suoi rametti; il secco e' la stessa crescita senza aghi.
  python tuft.py <cartella>                         gli aghi: cells.npy
  python pine.py <cartella> scots|bent [a|b|c|base|dead_a|broken_a...]    tutto, o una cosa sola (base = texture, ceppo, fondo del tronco)
Un albero e' una riga di LOOKS: dove stanno le nuvole e da che punto del tronco parte il loro ramo."""
import math, sys
import kit, trunk, cut, snag, tuft
import numpy as np
from kit import UP, unit
from trunk import rgb, step, blur, fbm, lamp, plates, Foot
D, KIND = sys.argv[1], sys.argv[2] if len(sys.argv) > 2 else "scots"
VIEW, LEE = np.array([0, -.643, .766]), np.array([1.0, 0, 0])      # verso la camera di gioco; sottovento: a destra sullo schermo

# --- corteccia: placche grosse grigie in basso, scagliette arancio che si sfogliano in alto ---------------------------------------------
def bark(low, high):
    """il passaggio va da `low` a `high` metri: l'arancio comincia nelle fessure, le ultime placche restano isolate"""
    def paint(k):
        N, r, H, W = k.N, k.r, k.H, k.W; per = H / (k.ln[0] - k.ln[-1]), W / (2 * math.pi * k.around); reach = lambda c: (int(3.4 * c[1] * per[0]), int(3.2 * c[0] * per[1]))
        warp = N(18, 1) * .060 + N(6, 2) * .024; up = k.ln[:, None] + N(14, 3) * .030 + N(4, 19) * .010
        big, chip, thin = (.060, .30), (.026, .060), (.075, .115); e1, w1, n1 = plates(k.coat(big, warp, up), 9000, .80, r, reach(big)); e2, w2, n2 = plates(k.coat(chip, warp, up), 40000, .74, r, reach(chip)); e3, w3, n3 = plates(k.coat(thin, warp * 1.3, up), 16000, .66, r, reach(thin))
        grain = blur(np.repeat(r.normal(size=(H // 12 + 1, W)), 12, 0)[:H], 1.0, (False, True)); grain /= grain.std(); open_ = .24 + .56 * step(-.9, 1.0, N(22, 31) + .6 * N(7, 32)); edge = np.clip(e1 / open_, 0, 1); fine = np.clip(e2 / .45, 0, 1); deep = step(-1.5, .3, N(26, 33) + .5 * N(9, 34)); rise = r.random(n1)[w1]; bit = r.random(n2)[w2]
        h = edge ** .65 * (.68 + .32 * rise) + .24 * (bit - .5) * edge + .11 * fine * edge + .035 * grain; lit = lamp(blur(h, 1.15, (False, True)), 5.5); tone, hue = r.random(n1)[w1], r.random(n2)[w2]
        base = rgb("4d3d31") * (1 - tone)[..., None] + rgb("786654") * tone[..., None]; base = base * (.86 + .28 * bit)[..., None]; base = np.where((hue > .80)[..., None], base * .70 + rgb("7a4c34") * .30, base); base = np.where((hue < .20)[..., None], base * .70 + rgb("908270") * .30, base) * (1 + .05 * grain)[..., None]
        crack = 1 - (1 - np.clip(edge * 1.8, 0, 1)) * (.40 + .60 * deep); crack = blur(crack, .8, (False, True))[..., None]; gray = base * (.48 + .72 * lit)[..., None] * (.44 + .56 * crack) + rgb("1d140e") * (1 - crack) * .5
        # in alto: pelle sottile e tesa a scaglie larghe, con l'orlo chiaro dove si staccano, e chiazze ancora grigie
        flake, thinner = r.random(n3)[w3], r.random(n3)[w3]; lip = np.exp(-((e3 - .09) / .06) ** 2) * step(.45, .8, flake); seam = step(.06, .0, e3) * step(-.4, .9, N(9, 33)); cloud = fbm(k.P * [7, 7, 3], 95, 2); h3 = .26 * flake + .20 * np.clip(e3 / .3, 0, 1) + .06 * grain + .10 * (bit - .5); lit3 = lamp(blur(h3, 1.1, (False, True)), 5.0)
        skin = rgb("7a4f38") * (1 - flake)[..., None] + rgb("a8734f") * flake[..., None]; skin = np.where((thinner > .82)[..., None], skin * .62 + rgb("b28a69") * .38, skin); skin = np.where((thinner < .20)[..., None], skin * .55 + rgb("6a5648") * .45, skin); skin = skin * (1 - .30 * step(.50, .68, cloud))[..., None] + rgb("6e5b4c") * (.30 * step(.50, .68, cloud))[..., None]
        skin = skin * (.58 + .54 * lit3)[..., None] * (1 + .045 * grain - .42 * seam)[..., None] + rgb("c6a383") * (.13 * lip)[..., None]
        m = step(low, high, k.z + .55 * (fbm(k.P * [4.5, 4.5, 1.5], 91) - .5) * 2 + .30 * (1 - np.clip(e1 / .8, 0, 1)) + .22 * (tone - .5)); m = blur(m, 1.0, (False, True)); s = m[..., None]
        shade = step(.0, .5, m) * step(1.0, .5, m) * step(.30, .05, e1); c = (gray * (1 - s) + skin * s) * (1 - .30 * shade)[..., None]; return c, lit * (1 - m) + lit3 * m, edge * (1 - m) + m, bit * (1 - m) + flake * m, crack * (1 - s) + s
    return paint

def worn(k, c, lit):
    """sopravvento la corteccia non c'e' piu': una striscia di legno nudo che si allarga salendo, con l'orlo mangiato"""
    wood, _ = snag.silver(k); P = k.P; away = np.abs(np.abs(np.arctan2(P[..., 1], P[..., 0])) - math.pi); f = (np.interp(k.z, [.30, .75, 1.4, 2.4], [-.45, .22, .62, .80]) - away) / .62 + 1.10 * (fbm(P * [8, 8, 1.9], 71) - .5) + .30 * (fbm(P * [30, 30, 11], 72, 2) - .5)
    bare = step(.0, .045, f)[..., None]; under = step(.10, .02, f)[..., None] * bare; lip = (step(-.09, -.01, f) * (1 - bare[..., 0]))[..., None]; c = c * (1 - .55 * lip) + rgb("7a4a2e") * (.55 + .5 * lit)[..., None] * .55 * lip; return c * (1 - bare) + wood * (1 - .50 * under) * bare

# --- tronco e rami ------------------------------------------------------------------------------------------------------------------------
class Axis:
    """la linea del tronco: `at(s)` punto a `s` metri dal piede lungo il legno, `frame(s)` i suoi due assi di traverso (non si torcono)"""
    def __init__(s, way, H, n=240):
        s.s = np.linspace(0, H, n + 1); s.p = np.array([way(q) for q in s.s]); d = np.gradient(s.p, axis=0); s.t = d / np.linalg.norm(d, axis=1, keepdims=True); e = np.array([1.0, 0, 0]); s.e = []
        for t in s.t: e = unit(e - t * (e @ t)); s.e.append(e)
        s.e = np.array(s.e); s.H = H
    def _(s, v, q): return np.array([np.interp(q, s.s, v[:, k]) for k in range(3)])
    def at(s, q): return s._(s.p, q)
    def go(s, q): return unit(s._(s.t, q))
    def frame(s, q): e = unit(s._(s.e, q)); return e, np.cross(s.go(q), e)
    def put(s, p):
        """un punto del piede dritto (x, y, quota) portato sul tronco com'e'"""
        q = max(p[2], 0); e, f = s.frame(q); return s.at(q) + e * p[0] + f * p[1] + UP * min(p[2], 0)
    def turn(s, n, q): e, f = s.frame(max(q, 0)); return e * n[0] + f * n[1] + s.go(max(q, 0)) * n[2]

def bow(H, turns, side, ph):
    """tronco piegato, lungo `H` metri: `turns` = (metri, gradi dalla verticale) lungo il legno, `side` = quanto ondeggia di fianco. Dritto fino a un metro: il ceppo e' uno solo"""
    q = np.linspace(0, H, 401); d = H / 400; far = int(.20 / d); a = np.interp(q, *zip(*turns)); a = np.convolve(np.pad(a, far, "edge"), np.ones(2 * far + 1) / (2 * far + 1), "valid") * np.clip((q - 1.0) / .3, 0, 1); a = np.radians(a); w = side * np.sin(np.clip(q - 1, 0, 9) * 2.6 + ph) * np.clip(q - 1, 0, 1)
    v = np.column_stack([np.sin(a), w, np.cos(a)]); v /= np.linalg.norm(v, axis=1, keepdims=True); p = np.concatenate([[[0, 0, 0]], np.cumsum((v[1:] + v[:-1]) / 2 * d, axis=0)]); return Axis(lambda s: np.array([np.interp(s, q, p[:, k]) for k in range(3)]), H)

class Pine(kit.Tree):
    band = (.012, .19, .36)                       # la fascia della texture per fusto alto e rami, e quanta ne passa in un metro
    wind, root, limp = 0.0, 0.0, 1.0              # quanto la chioma e' pettinata sottovento; flessione dell'attacco dei rami, la stessa del tronco; quanto i rami cedono
    def fold(s, q): b = s.band; w = b[1] - b[0]; q = q % (2 * w); return b[0] + (q if q < w else 2 * w - q)      # su e giu': niente salto
    def bole(s, foot, axis, thick, light, gap=.42):
        """piede e fusto: gli anelli stanno di traverso al tronco anche dove pende. Dove e' piegato flette un niente (`root`): cosi' abbattuto si posa a terra
        (settle), e la fase dice quale lato resta sopra"""
        flex = lambda q: s.root if q > 1.0 else 0.0; over = lambda p, q: .165 * (.5 - .5 * p[0] / max(math.hypot(p[0], p[1]), 1e-6)) if flex(q) else 0.0
        s.bones += [(axis.at(q), max(thick(q), .010)) for q in np.arange(0, axis.H, .01)]; P, N, UV, G, F = foot.mesh(); w = 2 * foot.nr + 1; last = P[-w:]; top = foot.top; ang = [math.atan2(p[1], p[0]) for p in last]; rad = [math.hypot(p[0], p[1]) / thick(top) for p in last]
        s.wood.add([axis.put(p) for p in P], [axis.turn(n, p[2]) for n, p in zip(N, P)], UV, [(over(p, p[2]), g) for p, g in zip(P, G)], [[light(p[2]), 0, flex(p[2]), 1] for p in P], F)
        n = max(int(round((axis.H - top) / gap)), 1); zs = [top + (axis.H - top) * i / n for i in range(n + 1)]; P, NN, V, C, U2 = [], [], [], [], []
        for i, z in enumerate(zs):
            for j in range(w):
                k = rad[j] + (1 - rad[j]) * min((z - top) / .8, 1); d = np.array([math.cos(ang[j]) * k, math.sin(ang[j]) * k, 0]); P.append(axis.put(np.array([*(d * thick(z))[:2], z]))); NN.append(axis.turn(N[-w:][j] if i == 0 else d, z)); V.append((UV[-w:][j][0], s.fold((z - top) * s.band[2]))); C.append([light(z), 0, flex(z), 1]); U2.append((over(d, z), 0))
        s.wood.add(P, NN, V, U2, C, [t for i in range(n) for j in range(w - 1) for t in ([i * w + j, i * w + j + 1, (i + 1) * w + j + 1], [i * w + j, (i + 1) * w + j + 1, (i + 1) * w + j])])
    def limb(s, pts, rads, k, light, flex, phase, tall=None, mouth=None, point=False, dry=0.0):
        """un ramo con la pelle della fascia `band`"""
        b = len(s.wood.uv); flex = [max(q * s.limp, s.root) for q in flex]; s.tube(pts, rads, k, light, dry, flex, phase, tall=tall, mouth=mouth, point=point); L = s.r.uniform(0, .5)
        for i in range(len(pts)):
            L += np.linalg.norm(pts[i] - pts[i - 1]) if i else 0
            for j in range(k + 1): s.wood.uv[b + i * (k + 1) + j] = (s.wood.uv[b + i * (k + 1) + j][0], s.fold(L * s.band[2]))
    def tuft(s, o, y, n, L, light, f0, f1, ph, kind, heart, curl=.10, tent=.16):
        """un ciuffo: carta che parte dal legno in `o` verso `y` e si piega un po' in su; la luce e' quella della nuvola (`heart` = il suo centro)"""
        y = unit(y); n = unit(n - y * (n @ y)); line = lambda b: o + (y * b + n * curl * (b * b - .25 * b)) * L; m = len(s.leaf.n); s.card(line, lambda b: n, L, light, f0, f1, ph, tent, kind)
        for i in range(m, len(s.leaf.n)): p = s.leaf.p[i]; s.leaf.n[i] = unit(s.leaf.n[i] * .16 + unit(p - heart) * .58 + UP * .50); s.leaf.c[i][0] *= float(np.interp(p[2] - heart[2], [.25 * s.deep, .95 * s.deep], [.74, 1.0]))
    def cloud(s, wood, C, R, ph, f, light=1.0, more=0):
        """una nuvola: i rametti nascono uno dopo l'altro lungo l'ultimo pezzo del ramo (`wood(t)`, 1 = la sua fine), ognuno col suo getto in punta, due di lato e una stella; `C` centro, `R` raggio"""
        r = s.r; R = R * 1.13; n = int(round(3.3 + 2.3 * R)) + more; a0 = r.uniform(0, 6.28); heart = C - UP * R * .62; s.deep = R; E = wood(1); from_ = r.permutation(np.concatenate([[1, 1], np.linspace(.94, .30, n - 2)]))
        for j in range(n):
            a = a0 + 2 * math.pi * j / n + r.normal(0, .22); d = np.array([math.cos(a), math.sin(a), 0]); far = R * r.uniform(.86, 1.16); T = C + d * far * .40 + LEE * R * .14 * s.wind + UP * R * r.uniform(-.10, .12); e0 = wood(from_[j]); l = T - e0; m = e0 + l * .5 + UP * .05 * R + np.cross(UP, d) * R * r.normal(0, .05); w = .0085 + .004 * R
            s.limb([e0, m, T], [w * 1.15, w * .85, w * .60], 3, [light * .55, light * .62, light * .66], [f, f + .05, f + .10], ph); L = far * r.uniform(.78, .92); hang = r.uniform(-.22, .06)
            d = unit(d + LEE * s.wind); s.tuft(T, d + UP * (.10 + hang), UP + d * .25, L, light, f + .10, min(f + .42, 1), ph, int(r.integers(2)), heart, .16)
            for g in (-1, 1):
                q = r.uniform(.35, .85); o = m + (T - m) * q; b = a + g * r.uniform(.75, 1.15); e = unit(np.array([math.cos(b), math.sin(b), 0]) + LEE * s.wind); s.tuft(o, e + UP * r.uniform(-.05, .30), UP + e * .20, L * r.uniform(.72, .95), light, f + .05 + .05 * q, min(f + .36, 1), ph, int(r.integers(2)), heart, .14)
            q = r.uniform(.05, .75); b = a + r.uniform(.4, .8); e = unit(np.array([math.cos(b), math.sin(b), 0]) + LEE * s.wind); v = unit(VIEW + UP * r.uniform(.0, .35) + e * r.uniform(.0, .25)); y = e - v * (e @ v) + UP * r.uniform(.05, .22); s.tuft(m + (T - m) * q, y, v, L * r.uniform(.72, .92), light, f + .05 + .05 * q, min(f + .34, 1), ph, 2 + int(r.integers(2)), heart, .06, .05)      # stelle: girate come le vede la camera
        s.tuft(E, UP * (1 - .4 * s.wind) + LEE * s.wind + np.append(r.normal(0, .25, 2), 0), VIEW, R * .95, light, f, min(f + .34, 1), ph, 2 + int(r.integers(2)), heart, .05, .05)

    def limbs(s, axis, thick, rows, local=False):
        """i rami grossi con le loro nuvole: `rows` come in LOOKS; `local` = nuvole misurate da dove il ramo parte, non dal piede dell'albero"""
        r, H = s.r, axis.H; six = [1.35, 1.1] + [1] * 5
        for z0, *pads in rows:
            here = axis.at(z0 or H) if local else np.zeros(3); at = lambda pad: here + np.array(pad[:3]) + r.normal(0, .04, 3); ph = r.random(); s.tone = float(np.clip(r.normal(.5, .20), 0, 1)); C = at(pads[0]); R = pads[0][3]
            if z0 == 0: s.cloud(lambda t: axis.at(H - .01 - .62 * (1 - t)), C, R, ph, .10, 1.0, 1); continue
            E = C - UP * R * .24; o0 = axis.at(z0); d = unit((E - o0) * [1, 1, 0]); steep = float(np.clip((E - o0)[2] / np.linalg.norm((E - o0)[:2]) + .30, .15, 1.3)); o = o0 + d * thick(z0) * .55; f, pts = path(o, d + UP * steep, E, .055, r); L = sum(np.linalg.norm(pts[i + 1] - pts[i]) for i in range(len(pts) - 1)); rb = .016 + .020 * L
            ks = np.linspace(0, 1, len(pts)); rads = [rb * 1.30, rb * 1.02] + [rb * (1 - .62 * t) for t in ks[2:]]; flex = [.42 * t ** 1.2 for t in ks]; s.limb(pts, rads, 5, [.62, .74, .78, .74, .70, .64, .58], flex, ph, tall=six, mouth=d); s.cloud(along(pts, .52), C, R, ph, .42)
            for pad in pads[1:]:
                C2 = at(pad); E2 = C2 - UP * pad[3] * .24; t = r.uniform(.40, .52); q = np.array([np.interp(t, ks, [p[k] for p in pts]) for k in range(3)]); f0 = float(np.interp(t, ks, flex)); go = unit(f(t + .02) - f(t - .02)); _, p2 = path(q, go * .8 + unit(E2 - q) * .6, E2, .06, r, 5); rb2 = float(np.interp(t, ks, rads)) * .72
                s.limb(p2, [rb2, rb2 * .85, rb2 * .70, rb2 * .58, rb2 * .46], 4, [.70, .72, .70, .64, .58], [f0 + (.42 - f0) * k / 4 for k in range(5)], ph); s.cloud(along(p2, .50), C2, pad[3], ph, .42)
    def stub(s, axis, thick, q, a, l, up=.2):
        """ramo secco corto, dal tronco a `q` metri verso l'angolo `a` (gradi)"""
        e, f = axis.frame(q); a = math.radians(a); d = e * math.cos(a) + f * math.sin(a); s.dead(axis.at(q) + d * thick(q) * .92, unit(d + UP * up), l, .019, 0 if l < .2 else 1)

class Bare(Pine, snag.Snag):
    """senza aghi: ogni nuvola e' rimasta il suo ventaglio di rametti d'argento"""
    band, bare, limp = (.010, .165, .30), (.02, .16, .30), .5
    def cloud(s, wood, C, R, ph, f, light=1.0, more=0):
        r = s.r; n = int(r.integers(3, 5)); a0 = r.uniform(0, 6.28); from_ = r.permutation(np.linspace(1, .35, n))
        for j in range(n):
            a = a0 + 2 * math.pi * j / n + r.normal(0, .3); d = unit(np.array([math.cos(a), math.sin(a), 0]) + LEE * s.wind); o = wood(from_[j]); T = C + d * R * r.uniform(.45, .95) + UP * R * r.uniform(-.15, .30); l = T - o; side = unit(np.cross(UP, l)); w = .0095; k = r.choice([-1, 1]) * R * r.uniform(.06, .16); a1 = o + l * .36 + side * k; a2 = o + l * .70 - side * k * .5 + UP * R * r.uniform(-.06, .10)
            s.limb([o, a1, a2, T], [w * 1.2, w, w * .72, .003], 3, [.86, .94, 1.0, 1.0], [f, f + .05, f + .15, f + .30], ph, point=True)
            for q0, q1, g in ((a1, a2, -1), (a2, T, 1)): c = q0 + (q1 - q0) * r.uniform(.0, .5); y = unit(unit(l) * .8 + side * g * r.uniform(.5, 1.0) + UP * r.uniform(-.25, .45)); e = R * r.uniform(.28, .55); m = c + y * e * .5; s.limb([c, m, m + unit(y + side * r.normal(0, .4) + UP * r.uniform(-.2, .4)) * e * .5], [w * .66, w * .46, .002], 3, [.94, 1.0, 1.0], [f + .08, f + .2, f + .35], ph, point=True)

def path(o, d0, E, wave, r, n=7):
    """dal tronco `o` (verso `d0`) alla nuvola `E`: sinuoso, sale verso la fine"""
    L = np.linalg.norm(E - o); p1 = o + unit(d0) * L * .42; p2 = E - unit((E - o) * [1, 1, .25]) * L * .30 - UP * L * .10; side = unit(np.cross(UP, E - o)); a, b = r.uniform(0, 6.28, 2); k = r.uniform(.9, 1.35)
    f = lambda t: o * (1 - t) ** 3 + p1 * 3 * t * (1 - t) ** 2 + p2 * 3 * t * t * (1 - t) + E * t ** 3 + (side * math.sin(6.283 * k * t + a) + UP * .6 * math.sin(6.283 * k * t + b)) * wave * L * 4 * t * (1 - t)
    return f, [f(t) + (r.normal(0, .011, 3) * L if 0 < i < n - 1 else 0) for i, t in enumerate(np.linspace(0, 1, n))]
def along(pts, last):
    """l'ultimo pezzo di un ramo gia' fatto: 0 = dove comincia, 1 = la fine"""
    ks = np.linspace(0, 1, len(pts)); return lambda t: np.array([np.interp(1 - last * (1 - t), ks, [p[k] for p in pts]) for k in range(3)])

# --- le forme -------------------------------------------------------------------------------------------------------------------------------
#  da che punto del tronco, poi le nuvole di quel ramo: destra, lontano dalla camera, quota, raggio (il piegato: da dove parte il ramo).
#  L'ultima riga (0) e' la cima: il tronco finisce li'
LOOKS = {"scots": [
    dict(seed=1, sway=(.27, .14, .3, 1.2), limbs=[(3.45, (1.50, -.05, 4.05, .66), (1.20, .90, 4.20, .54)), (3.70, (-1.42, .20, 4.35, .66), (-.85, 1.05, 4.40, .52)), (4.15, (.15, 1.10, 5.00, .60)), (4.30, (-.20, -.85, 4.80, .54)), (4.55, (.95, .10, 5.22, .60)), (4.80, (-.80, -.05, 5.35, .56)), (0, (.10, .05, 5.95, .62))]),
    dict(seed=2, sway=(-.24, .16, 1.0, .2), limbs=[(3.15, (-1.32, -.10, 3.90, .60)), (3.85, (1.38, .10, 4.55, .62), (.95, 1.00, 4.65, .48)), (4.40, (-.98, .60, 5.05, .58), (-1.36, -.30, 4.90, .42)), (4.75, (.28, -.80, 5.32, .52)), (5.00, (.80, .35, 5.78, .56)), (5.25, (-.55, .10, 5.98, .54)), (0, (.12, .10, 6.48, .56))]),
    dict(seed=3, sway=(.30, -.16, .7, 2.0), limbs=[(2.95, (1.58, .10, 3.58, .64), (1.20, -.70, 3.62, .44)), (3.20, (-1.52, -.05, 3.80, .66), (-1.15, .98, 3.95, .54)), (3.55, (.55, 1.15, 4.40, .60)), (3.80, (.98, -.42, 4.55, .52)), (4.00, (-.72, -.58, 4.70, .54)), (4.15, (-.55, .55, 5.00, .56)), (0, (.30, .05, 5.30, .64))]),
], "bent": [
    dict(seed=4, H=3.90, turns=((1.0, 0), (1.6, 22), (2.4, 48), (3.2, 62), (3.9, 50)), side=.10, ph=.4, dry=((1.40, 172, .26), (1.85, 205, .44), (2.30, 152, .38), (2.75, 192, .30), (3.15, 165, .20)),
        limbs=[(1.90, (.98, -.62, .40, .46)), (2.25, (.95, .78, .42, .52)), (2.70, (1.05, -.50, .30, .54)), (3.05, (.95, .50, .36, .54), (.50, 1.05, .45, .40)), (3.40, (.10, -.62, .42, .46)), (0, (.25, .05, .28, .60))]),
    dict(seed=5, H=4.10, turns=((1.0, 0), (1.5, 26), (2.3, 56), (3.2, 70), (4.1, 58)), side=-.12, ph=1.6, dry=((1.35, 200, .34), (1.75, 160, .22), (2.15, 182, .46), (2.70, 150, .32), (3.10, 205, .24)),
        limbs=[(1.75, (.90, .70, .50, .48)), (2.20, (1.00, -.60, .38, .50)), (2.70, (.95, .62, .34, .54)), (3.10, (.85, -.62, .30, .50)), (3.45, (.55, .75, .42, .48)), (3.70, (.75, -.40, .30, .44)), (0, (.30, .10, .26, .58))]),
    dict(seed=6, H=4.30, turns=((1.0, 0), (1.5, 34), (2.2, 52), (3.0, 38), (3.7, 20), (4.3, 34)), side=.14, ph=3.0, dry=((1.55, 165, .30), (2.00, 196, .50), (2.45, 210, .24), (2.90, 158, .40), (3.40, 185, .22)),
        limbs=[(1.75, (.85, -.66, .32, .44)), (2.10, (.95, .72, .45, .52)), (2.60, (1.10, -.38, .34, .56)), (3.10, (1.00, .60, .34, .54)), (3.50, (.55, -.70, .34, .48)), (3.80, (-.42, .30, .42, .40)), (0, (.25, .00, .26, .60))])],
    "dead": [
    dict(seed=7, H=3.60, top=.045, turns=((1.0, 0), (1.6, 24), (2.4, 52), (3.1, 66), (3.6, 60)), side=.12, ph=.9, dry=((1.30, 165, .20), (1.70, 200, .40), (2.15, 150, .30), (2.55, 185, .24)),
        limbs=[(1.80, (.90, -.58, .42, .48)), (2.10, (.95, .74, .55, .56)), (2.60, (1.05, -.42, .30, .52)), (2.95, (.85, .60, .45, .56), (.40, 1.05, .50, .40)), (3.35, (.70, -.30, .45, .50))]),
    dict(seed=8, H=4.05, top=0, turns=((1.0, 0), (1.5, 30), (2.2, 50), (3.0, 36), (3.6, 24), (4.05, 44)), side=-.14, ph=2.2, dry=((1.45, 190, .44), (1.95, 155, .26), (2.40, 205, .34), (2.95, 170, .20)),
        limbs=[(1.65, (.80, .66, .45, .46)), (2.05, (1.05, -.55, .40, .54)), (2.55, (1.00, .45, .42, .56)), (3.05, (.75, -.62, .42, .46)), (3.35, (.45, .70, .42, .46)), (0, (.35, .00, .25, .46))]),
    dict(seed=12, H=3.75, top=.034, turns=((1.0, 0), (1.5, 36), (2.1, 64), (2.9, 84), (3.75, 72)), side=.16, ph=4.1, dry=((1.35, 178, .34), (1.80, 148, .18), (2.25, 200, .42), (2.80, 160, .26)),
        limbs=[(1.70, (.62, .72, .62, .50)), (2.15, (.85, -.66, .46, .52)), (2.70, (.70, .66, .50, .46)), (3.05, (.95, -.36, .42, .54)), (3.45, (.72, .34, .40, .44))])],
    "broken": [
    dict(seed=9, h=1.86, tall=.34, turns=((1.0, 0), (1.5, 20), (2.4, 40)), side=.10, ph=.4, hang=(1.0, 19), limbs=[], stubs=((1.36, 165, .30, .026), (1.62, 205, .16, .020), (1.55, -62, .24, .022))),
    dict(seed=10, h=1.42, tall=.30, turns=((1.0, 0), (1.5, 26), (2.4, 50)), side=-.12, ph=2.0, limbs=[(1.12, (.78, -.30, .72, .50))], stubs=((1.22, 150, .22, .024),)),
    dict(seed=11, h=2.35, tall=.24, turns=((1.0, 0), (1.6, 24), (2.6, 46)), side=.12, ph=1.2, limbs=[(1.62, (.72, .55, .50, .42))], stubs=((1.40, -48, .34, .030), (1.78, 190, .40, .024), (2.02, -70, .20, .026), (2.16, 172, .14, .018)))]}
#          angolo  lungo  mezza larghezza  cresta  piega
SCOTS = Foot([(-130, .84, .112, .135, .14), (-68, .94, .104, .118, -.20), (-16, .74, .108, .132, .08), (44, .68, .090, .105, -.10), (104, .80, .096, .120, .14), (164, .96, .110, .135, .20)],
    [(.42, .216, .47), (.56, .205, .535), (.68, .200, .59), (.80, .195, .645), (1.35, .172, .83), (1.95, .150, 1.0), (2.80, .127, 1.25)], wide=.200 / .19, ribs=.045, size=(384, 512))
#          sopravvento (a sinistra) le radici sono lunghe: tengono l'albero; gli anelli sono fitti perche' il tronco li' si piega
BENT = Foot([(-158, 1.20, .112, .160, -.16), (-104, .92, .100, .135, .18), (-50, .64, .090, .110, -.12), (10, .56, .084, .095, .08), (74, .68, .088, .105, -.10), (140, 1.10, .108, .148, .20)],
    [(.42, .184, .47), (.56, .1745, .535), (.68, .170, .59), (.80, .166, .645), (1.05, .158, .735), (1.30, .149, .815), (1.55, .141, .89), (1.80, .133, .96), (2.05, .125, 1.03), (2.30, .118, 1.10), (2.55, .111, 1.17)], wide=.170 / .19, ribs=.055, size=(384, 512))
def taper(foot, H, end, bow_=.95):
    """raggio del tronco: quello del piede, poi si assottiglia fino a `end`"""
    quota, girth = [z for z, _, _ in foot.stem], [q for _, q, _ in foot.stem]; T0 = foot.top; return lambda z: float(np.interp(z, quota, girth)) if z < T0 else end + (girth[-1] - end) * max(1 - (z - T0) / (H - T0), 0) ** bow_

def scots(look):
    r = np.random.default_rng(look["seed"]); T = Pine(r, LINES); ax, ay, p0, p1 = look["sway"]; crown = look["limbs"][-1][1]; H = crown[2] - .30; end = np.array(crown[:2])
    way = lambda z: (lambda k: np.array([ax * math.sin(3.6 * k + p0) - ax * math.sin(p0) - ax * 3.6 * math.cos(p0) * k, ay * math.sin(3.1 * k + p1) - ay * math.sin(p1) - ay * 3.1 * math.cos(p1) * k, 0]) * k)(max(z - 1.0, 0) / (H - 1.0)); fix = end - way(H)[:2]
    axis = Axis(lambda z: way(z) + np.append(fix * (max(z - 1.0, 0) / (H - 1.0)) ** 2, z), H); thick = taper(SCOTS, H, .020); T.bole(SCOTS, axis, thick, LIGHT); T.limbs(axis, thick, look["limbs"])
    for q, a in ((2.05, 200), (2.62, -35), (3.05, 120)): T.stub(axis, thick, q, a + r.normal(0, 20), r.uniform(.10, .30))
    return T

def bent(look):
    r = np.random.default_rng(look["seed"]); T = Pine(r, LINES); T.wind, T.root = .55, .002; axis = bow(look["H"], look["turns"], look["side"], look["ph"]); thick = taper(BENT, axis.H, .022); T.bole(BENT, axis, thick, LIGHT, .28); T.limbs(axis, thick, look["limbs"], True)
    for q, a, l in look["dry"]: T.stub(axis, thick, q, a, l, r.uniform(-.1, .4))
    return T

def dead(look):
    r = np.random.default_rng(look["seed"]); T = Bare(r); T.wind, T.root = .55, .002; axis = bow(look["H"], look["turns"], look["side"], look["ph"]); thick = taper(BENT, axis.H, look["top"] or .012); T.bole(BENT, axis, thick, snag.LIGHT, .28)
    if look["top"]:                                              # la cima si e' spezzata
        up = axis.go(axis.H); jag = r.uniform(-.05, .08, 12); rim = [p + up * q for p, q in zip(T.wood.p[-13:], [*jag, jag[0]])]; T.wood.p[-13:] = rim; T.snap(rim, up, .26, math.pi, 7)
    T.limbs(axis, thick, look["limbs"], True)
    for q, a, l in look["dry"]: T.stub(axis, thick, q, a, l, r.uniform(-.1, .4))
    return T

def broken(look):
    """spezzato: orlo frastagliato, schegge alte sopravvento, dove il legno ha tirato; la cima puo' pendere ancora sottovento"""
    r = np.random.default_rng(look["seed"]); T = Bare(r); T.wind, T.root = .55, .002; h = look["h"]; axis = bow(h + .4, look["turns"], look["side"], look["ph"]); thick = taper(BENT, 9, .1); quota = [z for z, _, _ in BENT.stem]; near = max(z for z in quota if z < h + .05); P, N, UV, G, F = BENT.mesh(top=near, fine=99); w = 4 * BENT.nr + 1; ph = r.uniform(0, 6.28, 3); W = T.wood
    tall = lambda a: h + .07 * math.sin(3 * a + ph[0]) + .05 * math.sin(7 * a + ph[1]) + .035 * math.sin(12 * a + ph[2]) + look["tall"] * .5 * max(-math.cos(a), 0) ** 3
    for i in range(len(P) - w, len(P)): z = tall(math.atan2(P[i][1], P[i][0])); k = thick(z) / thick(near); P[i] = [P[i][0] * k, P[i][1] * k, z]; UV[i] = (UV[i][0], 1 - float(np.interp(z, quota, BENT.net()[2][5:])))
    W.add([axis.put(p) for p in P], [axis.turn(n, p[2]) for n, p in zip(N, P)], UV, [(0, g) for g in G], [[snag.LIGHT(p[2]), 0, T.root if p[2] > 1 else 0, 1] for p in P], F); T.bones += [(axis.at(q), thick(q)) for q in np.arange(0, h, .01)]
    def snap(rim, up, high, n): ex = unit(np.cross(UP + [.3, .1, 0], up)); T.snap(rim, up, high, math.atan2(-np.cross(up, ex) @ LEE, -ex @ LEE), n)      # le schegge alte sopravvento
    snap(W.p[-w:], axis.go(h), look["tall"], 14)
    if "hang" in look:
        L, a = look["hang"]; a = math.radians(a); d = unit([math.sin(a), r.normal(0, .12), -math.cos(a)]); o = axis.at(h - .02) + LEE * thick(h) * .95 + UP * .02; side = unit(np.cross(d, UP)); rt = thick(h) * .74; ks = (0, .14, .45, .78, 1); pts = [o + d * L * k + side * .05 * math.sin(3 * k) + LEE * .08 * k * k for k in ks]; first = len(W.p)
        T.limb(pts, [rt, rt * .96, rt * .82, rt * .62, rt * .44], 8, [.80, .95, 1.0, 1.0, .9], [.002] * 5, 0); W.p[first:first + 9] = rim = [q - d * z for q, z in zip(W.p[first:first + 9], (lambda j: [*j, j[0]])(r.uniform(-.07, .13, 8)))]; snap(rim, -d, .20, 8); T.snap(W.p[first + 36:first + 45], unit(pts[-1] - pts[-2]), .12, 0, 5)
        for k, g, l, q in ((.34, -1, .30, .020), (.55, 1, .44, .020), (.72, -1, .50, .020), (.90, 1, .34, .014)): c = pts[0] + (pts[-1] - pts[0]) * k; e = unit(LEE * .7 + side * g * .8 + UP * r.uniform(-.1, .4)); T.bough(c + e * rt * .6, e, l, q, .1, .2, .3, 2, broken=k < .5)
    T.limbs(axis, thick, look["limbs"], True)
    for q, a, L, rad in look["stubs"]:
        e, f = axis.frame(q); a = math.radians(a); d = unit((e * math.cos(a) + f * math.sin(a)) * [1, 1, .3]); T.bough(axis.at(q) + d * thick(q) * .86, d, L, rad, r.uniform(.15, .5), .2, .3, 1 if L > .25 else 0, broken=True)
    return T

LIGHT = lambda z: float(np.interp(z, [-.1, .0, .10, .40, 1.1, 3.2, 4.2], [1.0, .92, .76, .96, .98, .92, .80]))
def finish(T, name):
    """luce del cielo cotta: chioma, e anche tronco e rami sotto di lei"""
    leaf, wood = T.leaf, T.wood; W = np.array(wood.p); bad = [z for z, (a, _) in zip(W[:, 2], wood.uv2) if .553 < z < .807 and a < .5 and not any(abs(z - q) < .004 for q in (.56, .68, .80))]; assert not bad, f"vertici nella fascia della tacca: {bad[:4]}"
    if leaf.f:
        P = np.array(leaf.p); S = np.clip((kit.sky(leaf, P, np.array(leaf.n), shut=.42) - .10) / .62, 0, 1); C = np.array(leaf.c); C[:, 0] = np.clip(C[:, 0] * (.26 + .74 * S ** .9), 0, 1); leaf.c = C.tolist(); leaf.f.sort(key=lambda t: -float(P[t].mean(0) @ VIEW))
        up = W[:, 2] > 1.5; S2 = np.ones(len(W)); S2[up] = np.clip((kit.sky(leaf, W[up], np.array(wood.n)[up], shut=.60) - .10) / .60, 0, 1); C2 = np.array(wood.c); C2[:, 0] *= .50 + .50 * S2 ** .8; wood.c = C2.tolist(); T.check(); W = np.concatenate([P, W])
    kit.glb(f"{D}/{name}.glb", ([("fronde", leaf)] if leaf.f else []) + [("legno", wood)], GAME[KIND]["node"]); print(f"{name}: tris {len(leaf.f)} + {len(wood.f)} = {len(leaf.f) + len(wood.f)}, ciuffi {len(T.cards)}, misura {np.ptp(W, axis=0).round(2)}, alto {W[:, 2].max():.2f}")

at = lambda foot, z: float(np.interp(z, [q for q, _, _ in foot.stem], foot.net()[2][5:]))
bark_v = lambda foot: round((at(foot, .80) - at(foot, .56)) / .24, 3)
TINT, CUT, DRY = (1.06, 1.05, .98), "tree_scots_cut", dict(snag.DRY, node=None, mirrors=False, girth=.17, stump="bent_dead_stump", butt="bent_butt", radius=.28, litter=1)      # nella gola: terra, non aghi
GAME = {"scots": dict(folder="scots", node="TreeScots", fronds="tree_scots_fronds", wood_of={"": "tree_scots_wood"},
    materials={"tree_scots_wood": dict(cut=CUT, height=6.2, bend=.034, extra={"girth": .2, "bark_v": bark_v(SCOTS)}), "tree_scots_fronds": dict(height=6.2, bend=.034, albedo=TINT, extra={"dust_at": .17})},
    scenes={"tree_scots": dict(looks=["scots_a", "scots_b", "scots_c"], butt="scots_butt", stump="scots_stump", girth=.2, lying=(4.2, .42, 5.2), sway=1.3)}),
"bent": dict(folder="scots", node="TreeBent", fronds="tree_bent_fronds", wood_of={"": "tree_bent_wood", "dead": "tree_bent_dead_wood", "broken": "tree_bent_dead_wood"},
    materials={"tree_bent_wood": dict(cut=CUT, height=3.8, bend=.022, ground=1, extra={"girth": .17, "bark_v": bark_v(BENT)}), "tree_bent_fronds": dict(tex="tree_scots_fronds", height=3.8, bend=.022, albedo=TINT, extra={"dust_at": .17}), "tree_bent_dead_wood": dict(cut=CUT, height=3.6, bend=.012, ground=1, extra={"girth": .17, "bark_v": bark_v(BENT)})},
    scenes={"tree_bent": dict(looks=["bent_a", "bent_b", "bent_c"], butt="bent_butt", stump="bent_stump", girth=.17, radius=.28, mirrors=False, lying=(3.0, .30, 3.6), sway=1.1, sheds={0: 18, 1: 6}, litter=1, litter_far=1.9),
        "tree_bent_dead": dict(DRY, looks=["bent_dead_a", "bent_dead_b", "bent_dead_c"], hits=3, sway=1.0, icon="tree_dead", lying=(2.7, .24, 3.3)),
        "tree_bent_broken": dict(DRY, looks=["bent_broken_a", "bent_broken_b", "bent_broken_c"], keep_stump=True, hits=2, sway=.6, icon="tree_broken", lying=(1.0, .17, 1.6), sheds={snag.TWIG: 6})})}

if __name__ == "__main__":
    only = sys.argv[3] if len(sys.argv) > 3 else ""; name = f"{D}/tree_{KIND}"; base = only in ("", "base"); cells = np.load(D + "/cells.npy"); LINES = tuft.lines(cells); foot = {"scots": SCOTS, "bent": BENT}[KIND]; g = foot.stem[2][1]
    if base:
        if KIND == "scots": trunk.shrink(np.clip(cells, 0, 1), (1024, 512)).save(name + "_fronds.png"); trunk.paint(foot, bark=bark(1.45, 2.05), moss=(.60, "2f321f", "585838"), root="594a3e").save(name + "_wood.png"); cut.paint_cut(("c79a67", "a86f49", "6b4129", "2c1e15")).save(name + "_cut.png")
        else: trunk.paint(foot, bark=bark(.95, 1.55), over=worn, moss=(.45, "2f321f", "585838"), root="594a3e").save(name + "_wood.png"); trunk.paint(foot, bark=bark(1.1, 1.8), over=snag.peel(.62, 1.42), moss=(.45, "2d2f1f", "54543a"), root="5e5247").save(name + "_dead_wood.png")
        for n, m in [("stump", kit.piece(cut.top(girth=g), foot)), ("butt", kit.piece(cut.butt(girth=g)))] + ([("dead_stump", kit.piece(cut.top(girth=g), foot))] if KIND == "bent" else []): kit.glb(f"{name}_{n}.glb", [("legno", m)], GAME[KIND]["node"]); print(n.upper(), "tris", len(m.f))
    for group, grow, mark in ((KIND, {"scots": scots, "bent": bent}[KIND], ""), *((("dead", dead, "dead_"), ("broken", broken, "broken_")) if KIND == "bent" else ())):
        for i, look in enumerate(LOOKS[group]):
            if not only or only == mark + "abc"[i]: finish(grow(look), f"tree_{KIND}_{mark}" + "abc"[i])
