"""Outfit sopra una base, 6) materiali dell'outfit da guerriero in ferro: piastre scure battute, maglia ad anelli, cuoio nero, trapunta verde spenta, lana carbone.
Come paint_explorer.py: di chi è ogni pixel lo dice outfit_bake.py (`of`), orli e ombre vengono da `hem` e `halo`. In più il ferro battuto (`plate`), i ribattini (`rivets`) e la maglia (`mail`):
gli anelli non sono scolpiti, li disegna `rings` nelle coordinate del capo (`wrap`), così non hanno giunte e non si stirano.
Uso, dalla radice del progetto: python tools/wear_3dbuilds/paint_bulwark.py [--bozza] [capo …]   (--bozza: un quarto dei pixel, per provare i colori in un minuto; gli anelli si giudicano solo a pixel pieni)"""
from paint_explorer import *

WORK = "art/blender/items/wear/bulwark"
# la luce fredda del gioco carica il blu: il ferro si dipinge neutro, cuoio e lana caldi. Il nero non è mai pieno
TINT = dict(iron="#62615e", iron_lo="#292725", iron_hi="#c2c1bd", steel="#82817e", steel_lo="#2a2724", steel_hi="#cbcac7", ring="#504f4c", ring_lo="#12100f", ring_hi="#c4c3bf",
            rust="#6e4329", rust_lo="#3f2a1e", black="#1f1b1a", strap="#332b27", trimdark="#171413", glove="#1e1a19", pad="#2b2522", boot="#1e1a19", sole="#463c34",
            quilt="#474b39", hem="#2f2d2a", wool="#393632", waist="#302b27", tan="#6b5546", oil="#1a1513", dirt="#372f28", bone="#a39c88", thread="#8b866e")
C.update({k: np.array([int(v[i:i + 2], 16) for i in (1, 3, 5)], np.float32) / 255 for k, v in TINT.items()})
# sezioni della maglia, da gen_bulwark.py (MW, SM, AV): posto lungo l'asse, centro, larghezze, in mm. Gli anelli ci si avvolgono attorno
BODY = [(700, 0, -52, 606, 386), (760, 0, -51, 576, 368), (800, 0, -50, 552, 356), (860, 0, -50, 516, 340), (960, 0, -41, 464, 318), (1040, 0, -48, 420, 294), (1085, 0, -53, 390, 276), (1117, 0, -55, 374, 266), (1142, 0, -55, 386, 276),
        (1200, 0, -53, 400, 288), (1240, 0, -50, 402, 286), (1290, 0, -45, 418, 286), (1360, 0, -40, 460, 294), (1420, 0, -33, 454, 272), (1476, 0, -22, 430, 238), (1520, 0, -24, 348, 202), (1556, 0, -33, 238, 180), (1592, 0, -41, 180, 166)]
ARM = [(205, -2, 1453, 192, 196), (232, 6, 1459, 180, 182), (256, 15, 1468, 164, 162), (280, 22, 1477, 154, 145), (304, 24, 1481, 150, 134), (340, 18, 1480, 154, 126), (380, 9, 1478, 150, 118), (420, 3, 1480, 128, 114), (460, 4, 1479, 114, 118),
       (500, 10, 1475, 116, 120), (540, 14, 1472, 118, 118), (562, 15, 1471, 122, 120)]
NECK = [(1484, 0, -20, 372, 308), (1535, 0, -22, 348, 290), (1556, 0, -24, 326, 282), (1572, 0, -27, 294, 274), (1588, 0, -30, 260, 264), (1605, 0, -33, 234, 254), (1625, 0, -35, 220, 246), (1645, 0, -36, 212, 238), (1664, 0, -36, 204, 228)]


def wrap(t, a, b, S, ref, P=15.):
    """posto di un punto sul tronco fatto dalle sezioni S: u = giro da davanti (o da sotto), con un numero intero di anelli larghi P mm alla quota ref; v = mm lungo la superficie, da ref in su"""
    S = np.array(S, np.float32)
    at = lambda x: [np.interp(x, S[:, 0], S[:, k]) for k in (1, 2, 3, 4)]
    ca, cb, wa, wb = at(t)
    ang = np.arctan2((a - ca) / wa, -(b - cb) / wb)
    g = np.linspace(0, np.pi, 181)
    _, _, ra, rb = at(ref)
    arc = np.r_[0, np.cumsum(np.hypot(np.diff(ra / 2 * np.sin(g)), np.diff(rb / 2 * np.cos(g))))]
    u = np.sign(ang) * np.interp(np.abs(ang), g, arc / arc[-1] * max(1, round(2 * arc[-1] / P)) * P / 2)
    T, G = np.arange(S[0, 0], S[-1, 0] + 4, 4.), np.linspace(0, np.pi, 19)
    ca, cb, wa, wb = (x[:, None] for x in at(T))
    way = np.stack([T[:, None] + G * 0, ca + wa / 2 * np.sin(G), cb - wb / 2 * np.cos(G)], 2)
    L = np.concatenate([np.zeros((1, len(G))), np.cumsum(np.linalg.norm(np.diff(way, axis=0), axis=2), 0)])
    L -= np.array([np.interp(ref, T, L[:, k]) for k in range(len(G))])
    i, j = np.clip((t - T[0]) / 4, 0, len(T) - 1.001), np.clip(np.abs(ang) / (np.pi / 18), 0, 17.999)
    i0, j0 = i.astype(int), j.astype(int)
    i, j = i - i0, j - j0
    return u.astype(np.float32), ((L[i0, j0] * (1 - i) + L[i0 + 1, j0] * i) * (1 - j) + (L[i0, j0 + 1] * (1 - i) + L[i0 + 1, j0 + 1] * i) * j).astype(np.float32)


def rings(u, v, P=15., Q=8.6, r=7.3, w=1.55, A=1.5):
    """maglia di ferro, ogni anello preso in quattro: altezza (mm), quanto il filo è tondo (0..1, -1 = buco), ombra degli anelli sopra (0..1), numero dell'anello"""
    n, k0, near = len(u), np.floor(v / Q).astype(int), []
    best, wire, who = np.full(n, -9., np.float32), np.full(n, -1., np.float32), np.zeros(n, np.int64)
    for dk in (-1, 0, 1, 2):
        k = k0 + dk
        odd = k & 1
        i0 = np.floor(u / P - .5 * odd).astype(int)
        for di in (0, 1):
            i = i0 + di
            du = u - (i + .5 * odd) * P
            e = np.abs(np.hypot(du, v - k * Q) - r) / w
            tilt = A * (1 - 2 * odd) * du / r                                   # una fila pende da una parte, la dopo dall'altra: così si passano dentro
            h = w * np.sqrt(np.clip(1 - e * e, 0, 1)) + tilt
            m = (e < 1) & (h > best)
            best[m], wire[m] = h[m], np.sqrt(1 - e[m] ** 2)
            who[m] = ((i.astype(np.int64) * 73856093 ^ k.astype(np.int64) * 19349663) & 0x7fffffff)[m]
            near.append((e, tilt))
    shade, mine = np.ones(n, np.float32), np.where(wire >= 0, best - w * wire.clip(0), -9)
    for e, tilt in near:
        shade = np.minimum(shade, np.where(tilt > mine + .35, 1 - .75 * np.exp(-np.clip((e - 1) * w, 0, None) / .9), 1))
    return best, wire, shade, who


def blows(p, scale):
    """colpi di martello: conche che salgono verso il filo tra un colpo e l'altro (0 = in fondo alla conca), e tre numeri a caso per ogni colpo"""
    q = p / scale
    i = np.floor(q).astype(np.int32)
    f = (q - i).astype(np.float32)
    d1, who = np.full(len(p), 9., np.float32), np.zeros(len(p), np.int32)
    for a in (-1, 0, 1):
        for b in (-1, 0, 1):
            for c in (-1, 0, 1):
                k = hashed(i, a, b, c)
                d = np.linalg.norm(np.array((a, b, c), np.float32) + JIT[k] - f, axis=1)
                who = np.where(d < d1, k, who)
                d1 = np.minimum(d, d1)
    return d1 * d1, JIT[who]


def nicks(p, scale, wide, seed=0):
    """graffi dritti, uno per cella: il taglio di un piano a caso, lungo fino a una cella; 1 sul graffio"""
    q = p / scale + seed * 9.7
    i = np.floor(q).astype(np.int32)
    f = (q - i).astype(np.float32)
    out = np.zeros(len(p), np.float32)
    for a in (-1, 0, 1):
        for b in (-1, 0, 1):
            for c in (-1, 0, 1):
                k = hashed(i, a, b, c)
                d = f - np.array((a, b, c), np.float32) - JIT[k]
                long = .30 + .55 * JIT[(k * 7 + 5) & 511][:, 0]
                far = np.linalg.norm(d, axis=1) / long
                off = np.abs((d * GRAD[(k * 13 + 3) & 511]).sum(1)) * scale
                out = np.maximum(out, step(off, wide, wide * .35) * step(far, 1, .55))
    return out


class War(Rare):
    work, size, shade = WORK, dict.fromkeys(ITEMS, 1024), (.55, .45, 1.2)

    def plate(self, m, bright=1., rust=1., tint="iron"):
        """ferro battuto e usato: colpi di martello, annerito a chiazze e negli incavi, spigoli lucidi, graffi, un po' di ruggine"""
        i = np.nonzero(m > .004)[0]
        p, low = self.p[i], self.low_(i)
        side = step(np.abs(self.x[i]), 14, 74)                                    # destra e sinistra hanno gli stessi pixel: sulla linea di mezzo le macchie farebbero un disegno allo specchio
        bowl, rnd = blows(p + noise(p, 26, 300)[:, None] * 6, 19)
        big, mid = fbm(p, 80, 3, 301), fbm(p, 24, 3, 302)
        c = C[tint] * (bright * (1 + .15 * big + .09 * mid + .05 * (rnd[:, 0] - .5)))[:, None]
        c = mix(c, C["iron_lo"], np.clip(.32 * (.3 + .7 * side) * step(fbm(p, 46, 3, 303), .08, .75) + .75 * step(low, .14, .85), 0, 1))
        grain = noise(p, 2.6, 305) + .7 * noise(p, 5.5, 311)
        eat = fbm(p, 30, 3, 304) + .30 * low + .16 * grain - .30 * step(fbm(p, 120, 2, 309), .12, -.18)      # solo in alcune zone, il resto è pulito
        spot = np.clip(rust * side * step(eat, .37, .49), 0, 1)                    # ruggine: chiazze piccole dal bordo netto e sgranato, con un alone scuro attorno
        c = c * (1 - .30 * np.clip(rust * side * step(eat, .22, .38), 0, 1))[:, None]
        c = mix(c, mix(np.tile(C["rust_lo"], (len(i), 1)), C["rust"], np.clip(.55 + .7 * grain, 0, 1)), .88 * spot)
        worn = np.clip(self.edge[i] * (.85 + .8 * mid), 0, 1)
        scratch = np.maximum(nicks(p, 46, .75), .6 * nicks(p, 27, .5, 1)) * step(noise(p, 60, 308), -.25, .3) * side
        c = mix(c, C[tint + "_hi"], np.clip(.92 * worn + .50 * scratch, 0, 1))
        self.put(i, m[i], c, .46 + .08 * big + .22 * low + .30 * spot - .10 * worn - .08 * scratch, .75 * bowl + .30 * noise(p, 21, 310) - .14 * scratch + .12 * spot)
        self.metal[i] += (.66 - .30 * low - .58 * spot - self.metal[i]) * m[i]

    def rivets(self, *where):
        """teste di ribattini e fibbiette scolpite: acciaio più chiaro, sporco e ruggine attorno"""
        for piece, src in where:
            k = self.of(piece, src)
            if k.any():
                self.col = mix(self.col, C["rust_lo"], 1.1 * np.clip(self.soft(k, 4.) - k, 0, .5) * self[piece])
                self.gold(k, 1., "steel")

    def mail(self, m, u, v, bright=1.):
        """maglia di ferro: fili chiari in cima, fondo scuro nei buchi, qualche anello arrugginito"""
        i = np.nonzero(m > .004)[0]
        p = self.p[i]
        h, wire, shade, who = rings(u[i], v[i])
        rnd, hole = JIT[(who * 37 + 11) & 511], wire < 0
        c = C["ring"] * (bright * (.44 + .58 * wire.clip(0) + .26 * (rnd[:, 0] - .5)) * (1 + .18 * fbm(p, 95, 3, 320)))[:, None]
        c = mix(c, C["rust"], .60 * step(fbm(p, 46, 3, 321), .20, .6) * (.3 + .7 * rnd[:, 1]))
        c = mix(c, C["ring_hi"], np.clip(wire, 0, 1) ** 5 * (.22 + .34 * rnd[:, 2] + .35 * np.clip(self.edge[i], 0, 1)))
        c = np.where(hole[:, None], C["ring_lo"], c * shade[:, None])
        self.put(i, m[i], c, np.where(hole, .95, .42 + .14 * rnd[:, 2]), np.where(hole, -2.2, h))
        self.metal[i] += (np.where(hole, 0, .62) - self.metal[i]) * m[i]

    def quilt(self, m):
        """trapunta: lana verde spenta, più scura nelle cuciture dei rombi, più chiara in cima all'imbottitura"""
        self.cloth(m, "quilt", 5., .09)
        self.tone(m, 1 - .42 * np.clip(self.deep, 0, 1) + .10 * np.clip(self.edge, 0, 1))


def coat():
    q = War("coat")
    ax = np.abs(q.x)
    # a braccia aperte gli spallacci coprono le punte di collare e schiena, che a braccia giù si scoprono: senza schiarirle resterebbero nere
    q.ao += (1 - q.ao) * .78 * step(ax, 112, 150) * (q["gorget"] + q["backplate"])
    q.ao = np.maximum(q.ao, .42 * q["coat"] + .40 * q["gambeson"])
    # maglia: gonna sotto la cintura, busto, collo e maniche hanno ognuno le sue colonne; i cambi stanno sotto cintura, collare e spallacci
    m = q["coat"]
    arm, skirt, neck = ax > 243, q.z < 1112, q.z > np.where(q.y < -30, 1486, 1545)
    u, v = wrap(q.z, q.x, q.y, BODY, 1240)
    for on, (a, b) in ((skirt, wrap(q.z, q.x, q.y, BODY, 880)), (neck, wrap(q.z, q.x, q.y, BODY, 1566)), (arm, wrap(ax, q.y, q.z, ARM, 400))):
        u, v = np.where(on, a, u), np.where(on, b, v)
    q.mail(m, u, v)
    q.tone(m, 1 + .10 * step(q.z, 1180, 1420) - .12 * step(q.z, 900, 780))
    # trapunta della gonna e delle maniche, col suo orlo
    for piece in ("gambeson", "sleeves"):
        q.quilt(q[piece])
    k = np.maximum(q.of("gambeson", "gambeson_hem"), q["gambeson"] * step(q.z, 758, 754))
    d, s = q.hem(k)
    q.cloth(k, "hem", 4.5)
    q.bordered(k, d, s, 0)
    # ferro
    for piece, a in (("gorget", 1.06), ("backplate", 1.), ("pauldrons", 1.06), ("tassets", .94)):
        q.plate(q[piece], a)
    q.rivets(("gorget", "rivets"), ("backplate", "rivets"), ("pauldrons", "rivets"), ("tassets", "rivets"))
    # cinghiette, cintura e fibbia
    k = q.of("tassets", "tasset_straps")
    q.leather(k, C["strap"], wear=1.6, rough=.66, grain=4.5)
    q.halo(k, .45, 3.)
    q.strap("tasset_straps", 11, "strap", "trimdark", 2.4, 2.2)
    q.strap("belt", 37, "black", "trimdark", 7., 4.)
    q.ao = np.maximum(q.ao, .45 * q["belt"])
    q.rivets(("tasset_straps", "rivets"), ("belt", "rivets"))
    q.gold(q["buckle"], .92, "steel")
    q.dirt(.30 * step(q.z, 880, 760) * (q["gambeson"] + .5 * m))
    q.finish()


def trousers():
    q = War("trousers")
    m = q["trousers"]
    q.cloth(m, "wool", 5.5, .09)
    q.tone(m, 1 + .06 * step(q.z, 700, 950) - .12 * step(q.z, 620, 440))
    k = q.of("trousers", "waist")
    d, s = q.hem(k)
    q.leather(k, C["waist"], wear=1.2, rough=.76)
    q.bordered(k, d, s, 4.)
    q.plate(q["knees"], 1.05)
    q.strap("knee_straps", 10.5, "strap", "trimdark", 2.4, 2.2)
    q.rivets(("knees", "knee_rivets"), ("knee_straps", "knee_rivets"))
    q.dirt(.38 * step(q.z, 620, 470) * m)
    q.finish()


def boots():
    q = War("boots")
    m = q["boots"]
    q.leather(m, C["boot"], wear=1.5, rough=.64)
    under = m * step(-q.low[:, 2], .55, .75) * step(q.z, 16, 10)
    q.ao, q.deep, q.edge = q.ao + (1 - q.ao) * under, q.deep * (1 - under), q.edge * (1 - under)      # sotto, la cottura prende il fondo dello stivale, che sta dentro la suola ed è tutto in ombra
    q.ts = mix(q.ts, np.array((0, 0, 1), np.float32), under)
    q.leather(np.maximum(q.of("boots", "soles"), under), C["sole"], wear=.6, rough=.90)
    q.dirt(m * .30 * step(q.z, 110, 20))
    q.plate(q["greaves"], 1., 1.15)
    q.rivets(("greaves", "greave_rivets"))
    q.dirt(q["greaves"] * .30 * step(q.z, 190, 100))
    q.finish()


def gloves():
    q = War("gloves")
    ax = np.abs(q.x)
    m = q["gloves"]
    q.leather(m, C["glove"], wear=1.5, rough=.68, grain=4.2)
    k = q.of("gloves", "glove_pads")
    d, s = q.hem(k)
    q.leather(k, C["pad"], wear=1.7, rough=.64, grain=4.2)
    q.bordered(k, d, s, 3., 5., 3.5, 1.5)
    q.tone(m * step(ax, 850, 940), .92)
    q.leather(q["bracer_leather"], C["black"], wear=1., rough=.74, grain=4.2)
    q.plate(q["bracers"])
    k = q.of("bracers", "bracer_leather")
    q.halo(k, .45, 3.)
    q.leather(k, C["strap"], wear=1.6, rough=.64, grain=4.2)
    q.rivets(("bracers", "bracer_rivets"), ("bracer_leather", "bracer_rivets"))
    q.finish()


def cap():
    q = War("cap")
    m = q["helmet"]
    q.plate(m, 1.04)
    q.tone(m, 1 + .08 * step(q.z, 1760, 1900))
    q.rivets(("helmet", "helmet_rivets"))
    m = q["aventail"]
    q.mail(m, *wrap(q.z, q.x, q.y, NECK, 1590))
    q.ao = np.maximum(q.ao, .35 * m)
    q.finish()


if __name__ == "__main__":
    jobs = [Process(target=globals()[name]) for name in [a for a in sys.argv[1:] if a != "--bozza"] or ITEMS]
    for job in jobs:
        job.start()
    for job in jobs:
        job.join()
    sys.exit(any(job.exitcode for job in jobs))
