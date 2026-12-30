"""Abeti: crescita, carte strette sul contorno, luce del cielo cotta nei vertici, corteccia dipinta. Scrive un .glb per seme (solo forma:
le texture sono tre .png in comune, i materiali quelli del gioco), il ceppo e il fondo del tronco.
  python fir.py <cartella> [specie] --seeds 1,2,3 --shapes (solo le forme)
Specie: fir (Bosco di pini) · fir_old (Bosco cupo: vecchio, i rami spioventi, barbe di lichene, il piede nel muschio) · fir_snow (Picchi di ferro:
stretto, sempre incrostato di neve, con gli spezzati; texture dell'abete)."""
import math, sys
from types import SimpleNamespace as Habit
import kit, trunk, cut, frond, snag
import numpy as np
from kit import UP, unit, ray
from trunk import rgb, step, fbm
D, KIND = sys.argv[1], sys.argv[2] if len(sys.argv) > 2 and not sys.argv[2].startswith("--") else "fir"
def arg(n, d): return type(d)(sys.argv[sys.argv.index(n) + 1]) if n in sys.argv else d
SEEDS = [int(q) for q in arg("--seeds", "1,2,3").split(",")]

# --- come cresce una specie: numeri dal basso alla cima della chioma ---
#   shape = seme: alto, largo, dove comincia la chioma · cones = pigne · base = raggio a terra · stubs, stub = rami secchi sotto la chioma, quanti e lunghi
#   gap = metri fra un palco e l'altro, in basso e quanto si stringono · count = rami per palco · rise, sag, hook = il ramo sale, scende, rialza la punta
#   hang = quanto pendono i rametti di lato · tent = quanto la fronda e' a tetto · beards = barbe di lichene · bald = seme: metri di cima secca
FIR = Habit(shape={1: (5.35, 2.22, 1.72), 2: (6.0, 1.92, 1.95), 3: (4.55, 2.15, 1.42), 4: (5.0, 2.4, 1.85)}, cones={1: 7, 2: 6}, foot=trunk.FIR, base=.19, stubs=(6, 9), stub=.62, gap=(.60, .30), count=(7, 6, 4), taper=.86,
    rise=(.02, .12, .42, .75), sag=(.50, .42, .22), hook=(.20, .06), hang=(.30, .52), tent=0, beards=0, bald={})
OLD_FOOT = trunk.Foot([(a, L * k, w * 1.12, h * 1.22, b) for (a, L, w, h, b), k in zip(trunk.ROOTS, (.98, 1.12, .92, 1.10, .95, .92))], [(z, q * 1.37, s) for z, q, s in trunk.STEM], wide=1.37, ribs=.085)
OLD = Habit(shape={1: (6.5, 2.25, 2.25), 2: (6.9, 2.0, 2.55), 3: (6.1, 2.35, 2.05)}, cones={2: 8}, foot=OLD_FOOT, base=.27, stubs=(9, 12), stub=1.05, gap=(.68, .36), count=(6, 6, 4), taper=.74,
    rise=(.10, .14, .36, .70), sag=(.95, .80, .28), hook=(.36, .06), hang=(.62, 1.05), tent=.10, beards=32, bald={3: 1.05})
SNOW = Habit(shape={1: (4.5, 1.18, 1.10), 2: (3.75, 1.05, .98), 3: (5.0, 1.28, 1.25)}, cones={}, foot=trunk.FIR, base=.19, stubs=(2, 4), stub=.35, gap=(.44, .20), count=(6, 5, 4), taper=.70,
    rise=(-.05, .02, .22, .55), sag=(.80, .72, .34), hook=(.20, .06), hang=(.55, .95), tent=.16, beards=0, bald={})

def grow(seed, h, lines):
    TALL, WIDE, LOW = h.shape[seed]
    r = np.random.default_rng(seed); H = TALL * r.uniform(.95, 1.05); ph = r.uniform(0, 6.28, 2); lean = r.normal(0, .014, 2); T = kit.Tree(r, lines); TOP = h.foot.top; high = h.foot.stem[-1][1]
    axis = lambda z: (lambda k: np.array([lean[0] * k + .07 * math.sin(2.6 * k / H * math.pi / 2 + ph[0]) * k / H, lean[1] * k + .07 * math.sin(2.2 * k / H * math.pi / 2 + ph[1]) * k / H, z]))(max(z - 1.0, 0))      # dritto fin sopra la tacca: un ceppo solo va bene per tutti
    thick = lambda z: float(np.interp(z, [0, TOP], [h.base, high])) if z < TOP else high * max(1 - (z - TOP) / (H - TOP), 0) ** 1.15
    r.uniform(); T.trunk(h.foot, axis, thick, H, kit.FOOT_LIGHT, lambda z: np.interp(z, [TOP, 2.6, H], [.70, .46, .62]))
    dry, live = [], []; k = r.integers(*h.stubs); a0 = r.uniform(0, 6.28)
    for j in range(k):                                             # sotto la chioma: monconi e rami secchi, più lunghi salendo
        q = j / (k - 1); z = np.interp(q, [0, 1], [1.18, LOW + .14]) + r.uniform(-.07, .07); a = a0 + j * 2.399 + r.normal(0, .3); d = unit(np.array([math.cos(a), math.sin(a), r.uniform(-.12, .20)]))
        n0 = len(T.bones); T.dead(axis(z) + d * thick(z) * .94, d, r.uniform(.12, .22) + h.stub * q * r.uniform(.5, 1.0), .018 + .010 * q, int(round(3.4 * q * r.uniform(.5, 1.1)))); dry.append((n0 + 60, len(T.bones), d))
    # palchi: i rami scendono, si allargano e rialzano appena la punta
    bald = h.bald.get(seed, 0); lo, hi = LOW, H - .42 - bald; z, k = lo, 0; tiers = []
    while z < hi: tiers.append(z); z += (h.gap[0] - h.gap[1] * (z - lo) / (hi - lo)) * r.uniform(.92, 1.08)
    rprof = lambda z: WIDE * max(1 - (z - lo) / (H + .10 - lo), .06) ** h.taper * (1 if z > lo + .1 else .90)
    rot = r.uniform(0, 6.28); wind = r.uniform(0, 6.28); fruit = []
    for i, z in enumerate(tiers):
        R = rprof(z); u = (z - lo) / (hi - lo); n = int(round(np.interp(u, [0, .5, 1], h.count))); rot += 2.4 + r.normal(0, .2)
        for j in range(n):
            a = rot + 2 * math.pi * j / n + r.normal(0, .17); lost = i < len(tiers) - 3 and r.random() < .09; T.tone = float(np.clip(r.normal(.5, .24), 0, 1)); zz = z + r.normal(0, .07); d = np.array([math.cos(a), math.sin(a), 0]); south = max(-d[1], 0) ** 1.5 * (1 - u)
            if i == 0 and south > .55: continue
            len_ = R * r.uniform(.74, 1.16) * (1 - .36 * south) * (1 - .15 * max(math.cos(a - wind), 0)); zz += .16 * south; o = axis(zz) + d * thick(zz) * .82; ph_ = r.random(); kind = int(r.choice(4, p=[.36, .34, .18, .12] if u > .12 else [.28, .26, .14, .32])); kind = min(kind, 2) if h.beards else kind
            if lost: T.dead(o, unit(d + UP * r.uniform(-.1, .25)), len_ * r.uniform(.30, .55), .020, 3); continue
            e0 = np.interp(u, [0, .5, .85, 1], h.rise) + r.normal(0, .05); g = np.interp(u, [0, .5, 1], h.sag); c = np.interp(u, [0, 1], h.hook)
            rise = .050; path = lambda s: o + d * len_ * s + UP * len_ * (e0 * s - g * s ** 2 + c * s ** 3 + rise * (1 - math.exp(-s / .075))); tan = lambda s: unit(d + UP * (e0 - 2 * g * s + 3 * c * s ** 2 + rise / .075 * math.exp(-s / .075)))
            side = np.cross(UP, d); s0 = .24 if len_ > .7 else .0; back = d[1] > .38; long = len_ > .95
            rb = .012 + .011 * min(len_, 1.8); s_ = min(.055 / len_, .14); rad = lambda s: float(np.interp(s, [0, .30, .50, .70], [rb * 1.08, rb * .80, rb * .46, .003]))
            knots = [s_, .16 if back and long else .24, .42, .70] if long else [s_, .24, .68]; at = lambda s: np.array([np.interp(s, [0] + knots, [path(q)[i] for q in [0] + knots]) for i in range(3)]) if len_ > .30 else path(s)        # il legno vero e' spezzato: i rametti nascono da questo
            wood0 = len(T.bones)
            if len_ > .30: T.tube([path(0) - d * thick(zz) * .22 - UP * rb * .7] + [path(q) for q in knots], [rb * 2.0 + .008] + [rad(q) for q in knots], 5 if len_ > 1.2 and not back else 4, [.50, .62, .64, .64, .62, .60][:len(knots) + 1], 0, [0] + knots, ph_, tall=[1.45, 1.12, 1, 1, 1, 1][:len(knots) + 1], point=True, mouth=d)
            def along(sa, sb, over=0.0):                           # sull'asse del ramo: prima il legno la attraversa, poi affonda fra gli aghi
                s = lambda b: sa + (sb - sa) * b; hide = lambda q: float(np.interp(q, [.36, .56], [0, 1])) * (rad(q) + .012); L = sum(np.linalg.norm(path(s((k + 1) / 8)) - path(s(k / 8))) for k in range(8))
                real = lambda q: path(q) + (at(q) - path(q)) * float(np.interp(q, [sa + .08, sa + .24], [1, 0])); return (lambda b: real(s(b)) + UP * (hide(s(b)) + over * min(max(b, 0) / .25, 1))), (lambda b: UP - tan(s(b)) * tan(s(b))[2]), L
            def beside(s1, sg, L):                                 # rametto di lato: esce largo dal legno, poi si piega in avanti e pende
                t = tan(s1); y0 = unit(t * math.cos(1.06) + side * sg * math.sin(1.06)); y1 = unit(t * math.cos(.70) + side * sg * math.sin(.70) - UP * r.uniform(*h.hang)); p0 = at(s1); p1 = p0 + y0 * L * .46; p2 = p1 + y1 * L * .56
                return (lambda b: p0 * (1 - b) ** 2 + p1 * 2 * b * (1 - b) + p2 * b * b), (lambda b: UP + side * sg * .30), L
            wide_ = int(r.integers(2))
            if long and back: T.card(*along(.16, 1.04), .96, .16, 1.0, ph_, .40 + h.tent, wide_)
            elif long: T.card(*along(s0, .86), .92, s0, .86, ph_, .36 + h.tent, wide_); T.card(*along(.44, 1.04, .018), 1.0, .44, 1.0, ph_, .36 + h.tent, 1 - wide_)
            else: T.card(*along(s0, 1.02), 1.0, s0, 1.0, ph_, .34, int(r.integers(3 if h.beards else 4)))
            live.append((wood0, len(T.bones), ph_, u, d, len_, o)); m = (3 if back else 6) if long else 3 if len_ > .5 and not back else 0
            for q in range(m):
                s1 = (.20 + .095 * q if m == 6 else .30 + .15 * q) + r.uniform(-.02, .02); T.card(*beside(s1, 1 if (q + j) % 2 else -1, len_ * (.62 - .46 * s1) * r.uniform(.84, 1.14)), .94, s1, min(s1 + .5, 1), ph_, .34 + h.tent, 2 if r.random() < .6 or h.beards else 3)
            if .42 < u < .93 and d[1] < .35 and len_ > .4: fruit.append((path(.86) + side * r.choice([-1, 1]) * len_ * .10, ph_))
    any_ = lambda: int(r.integers(3 if h.beards else 4))
    for z in np.arange(lo + .46 * (hi - lo), H - .5 - bald, .20):
        a = -math.pi / 2 + r.uniform(-.95, .95); d = np.array([math.cos(a), math.sin(a), 0]); L = rprof(z) * r.uniform(.42, .60) + .10; T.tone = float(np.clip(r.normal(.42, .2), 0, 1)); y = unit(d + UP * r.uniform(-.05, .30)); T.card(*ray(axis(z) + d * .015, y, UP - y * y[2], L, .16), .90, .1, .7, r.random(), .34, any_())
    T.tone = .7
    if bald: top_dry(T, axis, thick, H, bald, r)
    for zt, nt, up, lt in () if bald else ((H - .62, 5, .45, .44), (H - .40, 5, .85, .34), (H - .22, 4, 1.7, .25)):    # tre corone sempre più dritte e il getto
        for j in range(nt):
            a = rot + zt * 9 + j * 2 * math.pi / nt + r.normal(0, .15); d = np.array([math.cos(a), math.sin(a), 0]); T.card(*ray(axis(zt) + d * .012, d + UP * up, UP - d * up, lt * r.uniform(.82, 1.18), .06), 1.0, .2, .5, .3, .28, any_(), .45)
    for k in range(0 if bald else 2): a = rot + k * math.pi / 2; T.card(*ray(axis(H - .16), UP + np.array([.04, -.10, 0]), np.array([math.cos(a), math.sin(a), .3]), .30, .0), 1.0, .3, .5, .3, .10, 2, .75)
    for k in r.permutation(len(fruit))[:h.cones.get(seed, 0)]:         # pigne appese alle punte dei rami alti
        p, ph_ = fruit[k]
        for q in range(r.integers(1, 4)): c = p + np.append(r.normal(0, .05, 2), 0); l = r.uniform(.11, .15); T.tube([c, c - UP * l * .24, c - UP * l * .62, c - UP * l], [.007, .021, .019, .002], 4, [.8, 1.0, 1.0, .9], 0, [.8] * 4, ph_, 1.0, point=True)
    if h.beards: beards(T, h.beards, dry, live, seed)
    kit.cones(T.wood)
    look = np.array([0, -.643, .766]); P = np.array(T.leaf.p); T.leaf.f.sort(key=lambda t: -float(P[t].mean(0) @ look))      # davanti per prime
    T.check(); return T, axis, tiers, H

def top_dry(T, axis, thick, H, bald, r):
    """cima morta: il fusto si spella e diventa legno d'argento, con qualche ramo secco"""
    for p, c in zip(T.wood.p, T.wood.c): c[1] = max(c[1], float(step(H - bald - .55, H - bald + .1, p[2])))
    for j in range(9): z = H - bald * (1.12 - 1.02 * j / 8) + r.normal(0, .03); a = j * 2.399 + r.normal(0, .3); d = unit(np.array([math.cos(a), math.sin(a), r.uniform(.05, .5)])); T.dead(axis(z) + d * thick(z) * .8, d, r.uniform(.14, .52) * (1.1 - .6 * j / 8), .012, int(r.integers(0, 3)))

def beards(T, n, dry, live, seed):
    """barbe di lichene: pendono dai rami secchi sotto la chioma e da quelli vivi che guardano la camera; all'attacco si muovono col ramo, in punta di piu'"""
    r = np.random.default_rng(seed + 900); T.tone = .5
    def hang(o, L, flex, phase, way):                        # stesa lungo il ramo, finche' la camera la vede di faccia
        L *= .55 + .45 * abs(way[0]); a = math.atan2(way[1], way[0]); a = (a + math.pi / 2) % math.pi - math.pi / 2; a = min(max(a, -.6), .6) + r.normal(0, .15); south = unit(np.array([math.sin(a), -math.cos(a), .22])); side = np.array([south[1], -south[0], 0]) * r.normal(0, .06)
        T.card(lambda b: o - UP * b * L + (side + south * .05) * math.sin(math.pi * min(max(b, 0), 1)) * L, lambda b: south, L, r.uniform(.48, .66), flex, min(flex + .55, 1), phase, .05, 3, .35)
    spots = [(T.bones[i][0], d) for a, b, d in dry if d[1] < .55 for i in range(a + 10, b, 34) if math.hypot(*T.bones[i][0][:2]) > .46]
    for i in r.permutation(len(spots))[:int(n * .42)]: o, d = spots[i]; hang(o + UP * .004, r.uniform(.42, .92) * min(1, (o[2] - .75) / .5), 0, 0, d)
    tips = [q for q in live if q[4][1] < .45 and q[3] < .72 and q[5] > .7]
    for i in range(n - int(n * .42)):
        a, b, ph, u, d, len_, o = tips[int(r.integers(len(tips)))]; far = lambda p: float(np.linalg.norm((p - o)[:2]) / len_); p = min((T.bones[j][0] for j in r.integers(a, b, 9)), key=lambda p, s=r.uniform(.25, .82): abs(far(p) - s)); hang(p - UP * .004, r.uniform(.34, .78) * (1.15 - .5 * u), min(far(p), 1), ph, d)

LICHEN = ("4d4a34", "9a9468", "cfc698")          # barbe e croste: in ombra, in luce, le punte secche
def beard(seed):
    """la cella della barba: ciuffi di fili mossi, fitti all'attacco, che finiscono a punte di lunghezza diversa"""
    cell = frond.Cell(); r = np.random.default_rng(seed); dark, mid, pale = map(rgb, LICHEN)
    for k in range(19):
        x0 = r.uniform(-.17, .17); L = (.30 + .70 * r.random() ** 1.6) * (1 - 1.5 * abs(x0)); w = r.uniform(.012, .034); tone = r.uniform(.70, 1.12); z0 = r.uniform(0, .07); drift = r.normal(0, .035)
        for i in range(int(1100 * w)):
            x = r.normal(0, w); l = L * r.uniform(.30, 1.0) * (1 - .20 * min(abs(x) / w, 2)); ph, f = r.uniform(0, 6.28), r.uniform(8, 17); z = z0 + r.uniform(0, .03); m = max(int(l / .045), 2); shine = r.random(); y0 = -.03 + .34 * min(abs(x0 + x), .24); curl = r.uniform(.006, .017)            # sotto il ramo fa arco: gli angoli della carta restano vuoti
            at = lambda t: np.array([x0 + x * (1 + .5 * t - 1.1 * t * t) + drift * t * t + curl * math.sin(f * t + ph), y0 + (l - y0) * t, z - .02 * t])
            for j in range(m):
                c = lambda t: ((dark + (mid - dark) * min(.20 + 1.4 * t * l + .5 * shine, 1)) * (1 - .55 * shine * t) + pale * (.55 * shine * t)) * tone
                for q in frond.spindle(at(j / m - .02), at((j + 1) / m + .02), .0056 * (1 - .45 * j / m)): cell.tri(q, [c(j / m)] * 3)
    C, a, raw = cell.done(120, 0); return C, a, np.zeros_like(C), np.zeros_like(a)

def tufts(cell, seed):
    """ciuffetti di lichene sul dorso del ramo, dove non ha quasi piu' aghi"""
    r = np.random.default_rng(seed + 5); dark, mid, pale = map(rgb, LICHEN)
    for k in range(7):
        o = np.array([r.normal(0, .016), r.uniform(.02, .50), .040]); long = r.uniform(.02, .055)
        for i in range(70):
            p = o + [r.normal(0, .012), r.normal(0, long), r.uniform(0, .012)]; a = r.uniform(0, 6.28); e = np.array([math.cos(a), math.sin(a), r.uniform(-.4, .5)]) * r.uniform(.010, .030); c = (dark + (mid - dark) * r.uniform(.3, 1.0)) * r.uniform(.75, 1.0)
            for q in frond.spindle(p, p + e, .0042): cell.tri(q, [c * .8, c, c])

def old_cells():
    tones = ("19271f", "394e38", "5a7048", "7f8c5c"); return [frond.paint(3, tones=tones, over=lambda c: tufts(c, 3)), frond.paint(11, tones=tones, over=lambda c: tufts(c, 11)), frond.paint(23, tones=tones), beard(41)]
def crusts(k, c, lit):
    """il fusto vecchio: piu' grigio, con le croste di lichene"""
    c = c * .72 + (c @ [.4, .5, .1])[..., None] * rgb("a79c8a") * 1.62 * .28; m = step(.55, .68, fbm(k.P * [10, 10, 7], 91) + .30 * (fbm(k.P * 44, 92, 2) - .5)) * step(.35, .9, k.z); return c * (1 - .55 * m)[..., None] + rgb("958a63") * (.45 + .50 * lit)[..., None] * (.55 * m)[..., None]
OLD_BARK = lambda: trunk.paint(OLD_FOOT, over=crusts, moss=(1.9, "262c18", "4b4f2b"), root="5d5445")

BARE = dict(fx="wood", sheds={4: 6}, litter_far=1.9, looks=["fir_snow_broken_a", "fir_snow_broken_b", "fir_snow_broken_c"], butt="fir_butt", stump="fir_snow_dead_stump", hits=2, sway=.6, litter=3, icon="tree_broken", lying=(1.0, .19, 1.6))
CRUST = {"crust": .72}
GAME = {"fir": dict(folder="fir", node="TreeFir", fronds="tree_fir_fronds", wood_of={"": "tree_fir_wood"},
        materials={"tree_fir_wood": dict(cut="tree_fir_cut"), "tree_fir_fronds": {}}, scenes={"tree_fir": dict(looks=["fir_a", "fir_b", "fir_c"], butt="fir_butt", stump="fir_stump")}),
    "fir_old": dict(folder="fir", node="TreeFir", fronds="tree_fir_old_fronds", wood_of={"": "tree_fir_old_wood"}, needs=["assets/environment/trees/fir/tree_fir_cut_v01.png"],
        materials={"tree_fir_old_wood": dict(cut="tree_fir_cut", height=6.6, bend=.032, extra={"girth": .26}), "tree_fir_old_fronds": dict(height=6.6, bend=.032)},
        scenes={"tree_fir_old": dict(looks=["fir_old_a", "fir_old_b", "fir_old_c"], butt="fir_old_butt", stump="fir_old_stump", hits=5, girth=.26, radius=.38, icon="tree_old", sway=1.1, litter_far=3.0, lying=(4.0, .46, 5.6), sheds={0: 40, 1: 14})}),
    "fir_snow": dict(folder="fir", node="TreeFir", fronds="tree_fir_snow_fronds", wood_of={"": "tree_fir_snow_wood", "broken": "tree_fir_snow_dead_wood", "dead_stump": "tree_fir_snow_dead_wood"}, needs=[f"assets/environment/trees/fir/tree_fir_{q}_v01.png" for q in ("cut", "wood", "fronds", "dead_wood")],
        materials={"tree_fir_snow_wood": dict(tex="tree_fir_wood", cut="tree_fir_cut", ground=3, albedo=(.80, .82, .90), height=4.6, bend=.030, extra=CRUST), "tree_fir_snow_dead_wood": dict(tex="tree_fir_dead_wood", cut="tree_fir_cut", ground=3, albedo=(.84, .86, .94), height=4.6, bend=.02, extra={"bark_v": .305, **CRUST}), "tree_fir_snow_fronds": dict(tex="tree_fir_fronds", height=4.6, bend=.030, extra=CRUST)},
        scenes={"tree_fir_snow": dict(looks=["fir_snow_a", "fir_snow_b", "fir_snow_c"], butt="fir_butt", stump="fir_snow_stump", hits=3, litter=3, litter_far=1.7, lying=(2.7, .30, 3.6)), "tree_fir_snow_broken": BARE})}

def write(T, axis, name, path):
    """luce del cielo nei vertici, normali a meta' fra carta e chioma, e il .glb"""
    leaf, wood = T.leaf, T.wood; P = np.array(leaf.p); N = np.array(leaf.n)
    S = kit.sky(leaf, P, N); S = np.clip((S - .12) / .62, 0, 1); C = np.array(leaf.c); C[:, 0] = np.clip(C[:, 0] * (.30 + .70 * S ** .8), 0, 1); leaf.c = C.tolist()
    out_ = []
    for p, n in zip(P, N):
        o = axis(p[2]); d = p - o; d[2] = 0; out_.append(unit(n * .62 + unit(unit(d) * .8 + UP * .45) * .50 + UP * .10))
    leaf.n = out_; kit.glb(path, [("fronde", leaf), ("legno", wood)], "TreeFir"); A_ = np.concatenate([P, np.array(wood.p)])
    print(f"{name}: tris {len(leaf.f)} + {len(wood.f)} = {len(leaf.f) + len(wood.f)}, carte {len(T.cards)}, misura {np.ptp(A_, axis=0).round(2)}, luce {C[:, 0].min():.2f}-{C[:, 0].max():.2f}")

CUTS = [(.20, .50, .78)] * 2 + [(.30, .72)] * 2                          # le strette bastano con una riga in meno
if __name__ == "__main__":
    h = {"fir": FIR, "fir_old": OLD, "fir_snow": SNOW}[KIND]; new = "--shapes" not in sys.argv; name = f"{D}/tree_{KIND}"
    if KIND == "fir_old" and new and "--cells" not in sys.argv: frond.atlas(old_cells(), D)
    cells = np.load(arg("--cells", D + "/cells.npy")); lines = kit.lines(cells, CUTS[:3] + [(.06, .58)] if KIND == "fir_old" else CUTS)
    if new and KIND != "fir_snow":
        trunk.shrink(np.clip(cells, 0, 1), (1024, 512)).save(name + "_fronds.png"); (OLD_BARK() if KIND == "fir_old" else trunk.paint(trunk.FIR)).save(name + "_wood.png")      # quattro rametti a sinistra, la loro neve a destra (stessa cella, mezzo atlante più in là)
        if KIND == "fir": cut.paint_cut().save(name + "_cut.png")
    girth = h.foot.stem[2][1] if KIND == "fir_old" else cut.R
    for n, m in (("stump", kit.piece(cut.top(girth), h.foot, kit.cones)), ("butt", kit.piece(cut.butt(girth)))) if KIND != "fir_snow" else (): kit.glb(f"{name}_{n}.glb", [("legno", m)], "TreeFir"); print(n.upper(), "tris", len(m.f), "quota", round(min(p[2] for p in m.p), 2), round(max(p[2] for p in m.p), 2))
    for seed in SEEDS: T, axis, tiers, H = grow(seed, h, lines); write(T, axis, f"{KIND} {seed}", f"{name}_{chr(96 + seed)}.glb")
    if KIND == "fir_snow":
        for n, foot, litter in (("stump", trunk.FIR, kit.cones), ("dead_stump", snag.FIR, None)): kit.glb(f"{name}_{n}.glb", [("legno", kit.piece(cut.top(), foot, litter))], "TreeFir")
        for i, (seed, tall, spl, n) in enumerate(((31, 2.15, .55, 5), (38, 1.55, .46, 3), (45, 2.70, .50, 7))): kit.glb(f"{name}_broken_{chr(97 + i)}.glb", [("legno", snag.broken(seed, snag.FIR, tall, spl, n, []).wood)], "TreeFir")
