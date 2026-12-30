"""Alberi senza chioma: secchi, spezzati, tronchi a terra. Solo legno (un materiale), rami veri: niente carte ritagliate.
  python snag.py <cartella> <specie>      specie: fir
Scrive tree_<specie>_dead_a/b/c.glb, tree_<specie>_broken_a/b/c.glb, il loro ceppo, il fondo del tronco e la texture dead.png."""
import math, sys
import kit, trunk, cut
import numpy as np
from PIL import Image
from kit import UP, unit
from trunk import rgb, step, blur, fbm, lamp, Foot
D, KIND = sys.argv[1], sys.argv[2] if len(sys.argv) > 2 else "fir"

# --- la pelle: la corteccia si stacca a lingue e sotto resta legno d'argento ---------------------------------------------
GREY = ("4e4338", "8d806e", "86603c")           # con la luce azzurra del cielo coperto un grigio vero sembra ghiaccio
def silver(k, tints=GREY, twist=.38):
    """legno nudo: fibre lunghe che girano appena, fessure nere, macchie calde dove la corteccia e' caduta da poco"""
    a = k.u + twist * k.ln[:, None]; at = lambda f, g, s=0: np.dstack([np.cos(a) * k.around * f + s, np.sin(a) * k.around * f + s, np.broadcast_to(k.ln[:, None] * g, a.shape)])
    fib = fbm(at(150, 5), 61); vein = fbm(at(46, 1.6), 62); blot = fbm(at(9, 2.2), 63, 2); ridge = 1 - np.abs(2 * fbm(at(34, .95, 7), 64, 2) - 1); gap = step(.955, .988, ridge) * step(.36, .56, fbm(at(12, 1.7, 3), 65, 2)); hair = step(.90, .97, 1 - np.abs(2 * fbm(at(95, 2.6, 5), 66, 2) - 1))
    dark, pale, warm = map(rgb, tints); t = np.clip(.50 + 1.5 * (fib - .5) + 1.7 * (vein - .5), 0, 1); c = dark + (pale - dark) * t[..., None]; w = step(.50, .72, blot)[..., None]; c = c * (1 - .55 * w) + warm * (.72 + .5 * t[..., None]) * .55 * w
    lit = lamp(blur(.5 * fib + .8 * vein - 1.3 * gap - .25 * hair, 1.0, (False, True))); return c * (.56 + .62 * lit)[..., None] * (1 - .80 * gap - .22 * hair)[..., None], lit

def peel(low, high, tints=GREY):
    """da `low` metri in su la corteccia se ne va a lingue, a `high` non ce n'e' piu'"""
    def over(k, c, lit):
        wood, _ = silver(k, tints); P = k.P; f = (k.z - (low + high) / 2) / (high - low) + 1.55 * (fbm(P * [8, 8, 2.1], 71) - .5) + .34 * (fbm(P * [30, 30, 11], 72, 2) - .5); f = np.where(k.z < .30, -1, f)
        bare = step(.0, .035, f)[..., None]; under = step(.075, .02, f)[..., None] * bare; lip = (step(-.075, -.01, f) * (1 - bare[..., 0]))[..., None]       # sotto l'orlo ombra, sull'orlo il libro rossiccio
        c = c * (1 - .55 * lip) + rgb("7a4a2e") * (.55 + .5 * lit)[..., None] * .55 * lip; return c * (1 - bare) + wood * (1 - .50 * under) * bare
    return over

SHELF = (0.0, .30, .966, .998)                    # dove stanno le mensole nella texture: fra le punte delle radici, dove c'e' solo suolo
def shelves(im, colors=("2a231e", "46382d", "6e4a34", "a99a80")):
    """la striscia del fungo a mensola, dal tronco all'orlo: crosta scura, fascia arancio, bordo chiaro"""
    W, H = im.size; x0, x1, y0, y1 = int(SHELF[0] * W), int(SHELF[1] * W), int(SHELF[2] * H), H; r = np.random.default_rng(8); q = np.linspace(0, 1, x1 - x0)[None] + .05 * blur(r.normal(size=(y1 - y0, x1 - x0)), 1.2, (True, False)); a, b, c, d = map(rgb, colors)
    v = a + (b - a) * step(.0, .45, q)[..., None]; v = v + (c - v) * step(.50, .72, q)[..., None]; v = v + (d - v) * step(.80, .93, q)[..., None]; v = v * (1 - .22 * (.5 + .5 * np.cos(q * 40)))[..., None]
    p = np.asarray(im).copy(); p[y0:y1, x0:x1, :3] = (v.clip(0, 1) * 255).round(); return Image.fromarray(p, "RGBA")

# --- pezzi -----------------------------------------------------------------------------------------------------------------
class Snag(kit.Tree):
    bare = (.02, .30, .26)                        # la fascia di legno nudo della texture
    def shelf(s, o, d, w, m=7):
        """fungo a mensola: mezzo disco spesso che sporge dal tronco verso `d`, con `m` punti sull'orlo; l'orlo guarda in fuori: la neve ci sta sopra e non lo copre"""
        d = unit(d * [1, 1, 0]); e = np.array([-d[1], d[0], 0]); A = np.linspace(-1.45, 1.45, m); rim = [o + (d * math.cos(a) * w * .92 + e * math.sin(a) * w) - UP * w * .06 for a in A]; p = [o - d * .03 + UP * w * .42] + rim + [o - d * .03 - UP * w * .34] + rim; u = lambda q: SHELF[0] + .02 + (SHELF[1] - SHELF[0] - .04) * q; v = (SHELF[2] + SHELF[3]) / 2
        n = [UP + d * .2] + [UP * .40 + d * math.cos(a) + e * math.sin(a) for a in A] + [d - UP * .6] + [-UP + d * .4 * math.cos(a) for a in A]; s.wood.add(p, n, [(u(.05), v)] + [(u(.88), v)] * m + [(u(.93), v)] + [(u(.97), v)] * m, [(0, 0)] * (2 * m + 2), [[1, 0, 0, 1]] + [[1, 0, 0, 1]] * m + [[.5, 0, 0, 1]] + [[.72, 0, 0, 1]] * m, [[0, 1 + i, 2 + i] for i in range(m - 1)] + [[m + 1, m + 3 + i, m + 2 + i] for i in range(m - 1)])
    def blade(s, o, up, e, w, th, h, tilt, light=1.0, warm=.35):
        """scheggia: lama lungo la fibra `up`, larga verso `e`, con la punta di sbieco"""
        d = unit(np.cross(up, e)); r = s.r; g = r.choice([-1, 1]); base = [o + e * w, o + d * th, o - e * w, o - d * th]; m = o + tilt * .5 + up * h * r.uniform(.45, .70); mid = [m + (b - o) * q + up * z for b, q, z in zip(base, (.90, .80, .72, .80), (g * .03, 0, -g * .03, 0))]; tip = o + tilt + up * h + e * w * g * r.uniform(.2, .7)
        p = base + [base[0]] + mid + [mid[0]] + [tip]; n = [unit(b - o) + up * .15 for b in base]; n = n + [n[0]] + n + [n[0]] + [up + unit(tilt + e * .01)]; u0, v0 = r.uniform(0, .8), r.uniform(.03, .10); uv = [(u0 + i * w * .7, v0 + .18) for i in range(5)] + [(u0 + i * w * .7, v0 + .08) for i in range(5)] + [(u0 + w, v0)]
        s.wood.add(p, n, uv, [(0, 0)] * 11, [[light * .62, 0, 0, 1 - warm]] * 5 + [[light * .96, 0, 0, 1 - warm]] * 5 + [[light, 0, 0, 1 - warm]], [t for i in range(4) for t in ([i, i + 1, i + 6], [i, i + 6, i + 5])] + [[5 + i, 6 + i, 10] for i in range(4)])
    def snap(s, rim, up, tall, side, n, warm=.35):
        """la rottura in cima a un tronco: `rim` = ultimo anello della corteccia (chiuso), `side` = angolo da cui il legno ha tirato e restano le schegge alte"""
        r = s.r; R = np.array(rim); c = R[:-1].mean(0); m = len(rim); low = min((q - c) @ up for q in rim); rad = np.linalg.norm(R - c - ((R - c) @ up)[:, None] * up, axis=1).mean(); flat = R - ((R - c) @ up)[:, None] * up - c
        inner = [c + q * .62 + up * (((p - c) @ up) * .45 + low * .55 - .03 + r.uniform(-.03, .03)) for q, p in zip(flat, R)]; inner[-1] = inner[0]; mid = c + up * (low - .07); wall = [unit(-q) + up * .5 for q in flat]; u = [i / (m - 1) for i in range(m)]
        s.wood.add(list(rim) + inner, wall + [up] * m, [(q, .06) for q in u] + [(q, .17) for q in u], [(0, 0)] * 2 * m, [[.92, 0, 0, 1 - warm]] * m + [[.60, 0, 0, 1 - warm * .8]] * m, [t for i in range(m - 1) for t in ([i, i + 1, m + i + 1], [i, m + i + 1, m + i])])
        s.wood.add(inner + [mid], [up] * (m + 1), [(q, .10) for q in u] + [(.5, .20)], [(0, 0)] * (m + 1), [[.60, 0, 0, 1 - warm * .8]] * m + [[.38, 0, 0, 1 - warm * .6]], [[i, i + 1, m] for i in range(m - 1)])
        ex = unit(np.cross(UP + [.3, .1, 0], up)); ey = np.cross(up, ex)
        for i in range(n):
            q = math.sqrt((i + .5) / n) * .90; a = i * 2.399 + r.normal(0, .25); o = c + (ex * math.cos(a) + ey * math.sin(a)) * rad * q; near = .5 + .5 * math.cos(a - side); rimz = float(np.interp(a % (2 * math.pi), np.linspace(0, 2 * math.pi, m), [(p - c) @ up for p in rim])); h = tall * (.22 + .78 * near ** 2 * q) * r.uniform(.45, 1.1)
            o = o + up * (low - .06 + (rimz - low) * .5 * q); e = unit(-ex * math.sin(a) + ey * math.cos(a) + (ex * math.cos(a) + ey * math.sin(a)) * r.normal(0, .3)); s.blade(o, up, e, r.uniform(.012, .030), r.uniform(.006, .011), h, (ex * math.cos(a) + ey * math.sin(a)) * h * r.uniform(-.05, .22) + e * h * r.uniform(-.1, .1), warm=warm)
    def bough(s, o, d, L, rad, e0, droop, lift, twigs, broken=False, light=1.0):
        """ramo secco d'abete: esce dal suo colletto, scende ad arco e rialza la punta; rametti ai due lati che pendono in avanti"""
        r = s.r; side = unit(np.cross(UP, d)); bend = r.normal(0, .10); path = lambda t: o + d * L * t + side * L * bend * t * t + UP * L * (e0 * t - droop * t * t + lift * t ** 3); go = lambda t: unit(path(t + .02) - path(t - .02)); ks = [min(.05 / L, .12), .30, .62, .84 if broken else 1.0] if L > .4 else [.2, .9]; end = ks[-1]
        rr = lambda t: rad * (1.0 - .80 * t); pts, rads = [o - d * .05 - UP * rad * .8] + [path(t) for t in ks], [rad * 2.1 + .004] + [rr(t) for t in ks[:-1]] + [rr(end) * .85 if broken else .003]
        if broken: pts.append(path(end) + go(end) * rad * 2.0 + side * rad * r.uniform(-.7, .7)); rads.append(.002)       # spezzato di sbieco
        n = len(pts); s.tube(pts, rads, 5 if rad > .017 else 4, [.62 * light, .84 * light] + [light] * (n - 2), tall=[1.5, 1.12] + [1] * (n - 2), mouth=unit(d * [1, 1, 0]), point=True, band=s.bare)
        for k in range(twigs):
            t = (.24 + .70 * (k + r.uniform(.1, .9)) / twigs) * end; g = 1 if k % 2 else -1; y = go(t); l = L * (.46 - .26 * t) * r.uniform(.55, 1.15) + .04; y0 = unit(y * r.uniform(.55, .95) + side * g * r.uniform(.6, 1.0) - UP * r.uniform(.05, .45)); c = path(t); m = c + y0 * l * .5; e = m + unit(y0 + y * .35 + UP * r.uniform(-.25, .45)) * l * .5; w = max(rr(t) * .62, .0055)
            s.tube([c, m, e], [w, w * .62, .002], 3, [.88 * light, light, light], point=True, band=s.bare)
            if l > .24 and r.random() < .7: z = unit(y0 * .8 - side * g * r.uniform(.2, .9) + UP * r.uniform(-.3, .3)); s.tube([m, m + z * l * .42], [w * .55, .002], 3, [light, light], point=True, band=s.bare)

LIGHT = lambda z: np.interp(z, [-.1, .0, .10, .40, 1.1], [1.0, .92, .76, .96, 1.0])
def foot_to(T, foot, top, axis, rim=None):
    """il piede fino all'anello `top`; con `rim(angolo)` l'ultimo anello e' una rottura a quella quota. Torna l'ultimo anello"""
    P, N, UV, G, F = foot.mesh(top=top, fine=99 if rim else 5); at = foot.net()[2]; quota = [z for z, _, _ in foot.stem]; P = P.tolist(); last = 4 * foot.nr + 1 if rim else 2 * foot.nr + 1; tex = lambda z: 1 - float(np.interp(z, quota, at[5:]))
    if rim:
        for i in range(len(P) - last, len(P)): p = P[i]; z = rim(math.atan2(p[1], p[0])); UV[i] = (UV[i][0], tex(z)); P[i] = [p[0], p[1], z]
    P = [[*(np.array(p[:2]) + axis(max(p[2], 0))[:2]), p[2]] for p in P]; T.wood.add(P, N, UV, [(0, g) for g in G], [[LIGHT(p[2]), 0, 0, 1] for p in P], F); T.bones += [(axis(z), .15) for z in np.arange(0, top, .01)]; return [np.array(p) for p in P[-last:]]

def dead(seed, foot, H, lo, wide, top=.0, name="secco"):
    """intero: `lo` = primi rami, `wide` = i piu' lunghi, `top` = raggio a cui la cima si e' spezzata (0 = c'e' ancora)"""
    r = np.random.default_rng(seed); T = Snag(r); ph = r.uniform(0, 6.28, 2); lean = r.normal(0, .020, 2); quota, girth = [z for z, _, _ in foot.stem], [q for _, q, _ in foot.stem]; T0 = foot.top
    axis = lambda z: (lambda k: np.array([lean[0] * k + .10 * math.sin(2.4 * k / H * math.pi / 2 + ph[0]) * k / H, lean[1] * k + .10 * math.sin(2.0 * k / H * math.pi / 2 + ph[1]) * k / H, z]))(max(z - 1.0, 0))
    thick = lambda z: float(np.interp(z, quota, girth)) if z < T0 else top + (girth[-1] - top) * max(1 - (z - T0) / (H - T0), 0) ** (1.0 if top else 1.1); T.trunk(foot, axis, thick, H, LIGHT, lambda z: 1.0, band=(.010, .30))
    if top:
        ring = T.wood.p[-13:]; jag = r.uniform(-.06, .10, 12); jag = np.append(jag, jag[0]); rim = [p + UP * q for p, q in zip(ring, jag)]; T.wood.p[-13:] = rim; T.snap(rim, UP, .34, r.uniform(0, 6.28), 9)
    hi = H - (.10 if top else .16); z, rot = lo, r.uniform(0, 6.28); wind = r.uniform(0, 6.28); full = (lambda u: np.interp(u, [0, .12, .40, .75, 1], [.46, .84, 1.0, .74, .50])) if top else (lambda u: np.interp(u, [0, .12, .40, .75, 1], [.46, .84, 1.0, .58, .12]))
    while z < hi:
        u = (z - lo) / (hi - lo); rot += 2.4 + r.normal(0, .3); n = int(r.integers(2, 5))
        for j in range(n):
            a = rot + 2 * math.pi * j / n + r.normal(0, .30); d = np.array([math.cos(a), math.sin(a), 0]); south = max(-d[1], 0) ** 1.5 * (1 - u); zz = z + r.normal(0, .07); L = wide * full(u) * r.uniform(.66, 1.22) * (1 - .32 * south) * (1 - .18 * math.cos(a - wind)); o = axis(zz) + d * thick(zz) * .86; rad = .0085 + .0085 * min(L, 1.4) * (1 - .3 * u)
            if r.random() < np.interp(u, [0, .30, 1], [.55, .24, .10]): T.bough(o, unit(d + UP * r.uniform(-.1, .3)), r.uniform(.10, .26), rad * 1.1, .10, .1, 0, 0, broken=True); continue
            T.bough(o, d, L, rad, np.interp(u, [0, .5, 1], [.06, .16, .55]) + r.normal(0, .07), np.interp(u, [0, 1], [.74, .42]) * r.uniform(.75, 1.2), .30 * r.uniform(.5, 1.3), int(2 + 4.4 * L), broken=r.random() < .28)
        z += r.uniform(.25, .38)
    print(f"{name} {seed}: tris {len(T.wood.f)}, misura {np.ptp(np.array(T.wood.p), axis=0).round(2)}"); return T

def broken(seed, foot, h, tall, boughs, shelf, name="spezzato"):
    """spezzato a `h` metri: orlo frastagliato, schegge alte da un lato, qualche ramo e i funghi a mensola"""
    r = np.random.default_rng(seed); T = Snag(r); side = r.uniform(0, 6.28); ph = r.uniform(0, 6.28, 3); lean = r.normal(0, .03, 2); axis = lambda z: np.array([lean[0] * max(z - 1, 0), lean[1] * max(z - 1, 0), z]); quota, girth = [z for z, _, _ in foot.stem], [q for _, q, _ in foot.stem]; thick = lambda z: float(np.interp(z, quota, girth))
    rim = lambda a: h + .07 * math.sin(3 * a + ph[0]) + .05 * math.sin(7 * a + ph[1]) + .04 * math.sin(12 * a + ph[2]) + tall * .75 * max(math.cos(a - side), 0) ** 7
    T.snap(foot_to(T, foot, max(z for z in quota if z < h + .05), axis, rim), UP, tall, side, 18)
    for q in range(boughs):
        z = np.interp(q, [0, max(boughs - 1, 1)], [1.12, h - .16]) + r.normal(0, .05); a = side + 1.2 + q * 2.399; d = np.array([math.cos(a), math.sin(a), 0]); L = r.uniform(.40, 1.05) if r.random() < .62 else r.uniform(.10, .24); T.bough(axis(z) + d * thick(z) * .86, d, L, .011 + .008 * L, r.uniform(-.05, .25), r.uniform(.4, .8), r.uniform(.1, .35), int(4.2 * L) if L > .3 else 0, broken=L < .3 or r.random() < .5)
    for a, z, w in shelf: d = np.array([math.cos(math.radians(a)), math.sin(math.radians(a)), 0]); T.shelf(axis(z) + d * thick(z) * .97, d, w)
    print(f"{name} {seed}: tris {len(T.wood.f)}, misura {np.ptp(np.array(T.wood.p), axis=0).round(2)}"); return T

FIR = Foot([(a, L * .84, w * .90, h * .80, b) for a, L, w, h, b in trunk.ROOTS], trunk.STEM + [(2.60, .142, 1.25), (3.25, .128, 1.5)], size=(384, 768))
KINDS = {"fir": dict(node="TreeFir", foot=FIR, skin=lambda: shelves(trunk.paint(FIR, over=peel(1.0, 2.05), moss=(.72, "2d2f1f", "54543a"), root="64574a")),
    dead=[lambda: dead(3, FIR, 5.35, 1.45, 1.20), lambda: dead(12, FIR, 4.25, 1.35, 1.35, top=.070), lambda: dead(27, FIR, 4.85, 1.60, 1.05)],
    broken=[lambda: broken(5, FIR, 2.10, .62, 6, [(-72, 1.04, .12), (-58, 1.27, .085)]), lambda: broken(8, FIR, 1.62, .46, 4, [(-122, 1.10, .13)]), lambda: broken(14, FIR, 2.62, .55, 8, [(-92, 1.10, .11)])])}

TWIG = 4                                          # Litter.Kind
DRY = dict(fx="wood", sheds={TWIG: 14}, litter_far=1.9)
GAME = {"fir": dict(folder="fir", node="TreeFir", wood_of={"": "tree_fir_dead_wood"}, needs=["assets/environment/trees/fir/tree_fir_cut_v01.png"],
    materials={"tree_fir_dead_wood": dict(cut="tree_fir_cut", height=5.2, bend=.020, extra={"bark_v": .305})},
    scenes={"tree_fir_dead": dict(DRY, looks=["fir_dead_a", "fir_dead_b", "fir_dead_c"], butt="fir_butt", stump="fir_dead_stump", hits=3, sway=1.2, icon="tree_dead", lying=(3.4, .27, 4.3)),
        "tree_fir_broken": dict(DRY, looks=["fir_broken_a", "fir_broken_b", "fir_broken_c"], butt="fir_butt", stump="fir_dead_stump", keep_stump=True, hits=2, sway=.6, icon="tree_broken", lying=(1.0, .19, 1.6), sheds={TWIG: 6})})}

if __name__ == "__main__":
    k = KINDS[KIND]; k["skin"]().save(f"{D}/tree_{KIND}_dead_wood.png")
    for name in ("dead", "broken"):
        for i, make in enumerate(k[name]): kit.glb(f"{D}/tree_{KIND}_{name}_{chr(97 + i)}.glb", [("legno", make().wood)], k["node"])
    m = kit.piece(cut.top(), k["foot"]); kit.glb(f"{D}/tree_{KIND}_dead_stump.glb", [("legno", m)], k["node"]); print("CEPPO tris", len(m.f))
