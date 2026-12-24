"""Outfit sopra una base, 6) materiali dell'outfit dell'esploratore: lana vinaccia e ardesia, cuoi bruni consumati, ricami d'osso, oro vecchio, avorio, corda.
Qui le zone non si misurano: outfit_bake.py dice di quale scultura è ogni pixel (`of`), e `hem` ricava dal foglio la distanza dal bordo di una zona, per orli e cuciture.
Il resto (cuoio, lana, cinghie, borchie, sporco) è di paint_hunter.py e paint_hunter_leather.py. Il pelo ha il suo atlante (make_fur_atlas.py).
Uso, dalla radice del progetto: python tools/wear_3dbuilds/paint_explorer.py [--bozza] [capo …]   (--bozza: un quarto dei pixel, per provare i colori in un minuto)"""
from paint_hunter_leather import *

WORK = "art/blender/items/wear/explorer"
ITEMS = ("coat", "trousers", "boots", "gloves", "cap")
# la luce fredda del gioco carica il blu e schiarisce il cuoio scuro: l'ardesia si dipinge grigia, le scarpe più scure
TINT = dict(wine="#4b2027", wine2="#5e272e", wineskin="#451f25", slate="#585956", slate2="#666763", stripe="#b3ab9b", cord="#4b4e4f", coat="#372921", piping="#6a4633", brown="#573a2a",
            boot="#3a2419", dark="#2c2622", trimdark="#241e1b", rib="#574639", wrap="#4b3f35", bone="#cdbd9b", bone_lo="#75614a", gold="#c0954a", gold_hi="#ecd189", gold_lo="#46311a",
            ivory="#d3c4a2", ivory_lo="#6f583e", rope="#97805a", gem="#74b2c6", gem_lo="#1d465d", sole="#28211d", glove="#3f2e24", palm="#30261f",
            tan="#a07c5c", oil="#2a1f19", dirt="#40362d", thread="#a08d6e", lining="#241d1a")
C.update({k: np.array([int(v[i:i + 2], 16) for i in (1, 3, 5)], np.float32) / 255 for k, v in TINT.items()})
SLITS = [(s * x, z, w) for x, z, w in ((49, 11, 56), (51, -9, 52)) for s in (1, -1)]             # feritoie degli occhiali sul piano della lastra: centro e larghezza, mm
SLEEVE = [(300, 25, 1483), (380, 10, 1479), (430, 3, 1480), (470, 4, 1478), (540, 14, 1473)]      # asse della manica: x, y, z


class Rare(Worn):
    work, size, shade = WORK, dict.fromkeys(ITEMS, 1024), (.50, .50, 1.2)

    def __init__(self, name):
        super().__init__(name)
        self.s, self.t = (self.idx % self.n) * self.mm, (self.idx // self.n) * self.mm        # posto sul foglio in mm: verso dei fili

    def of(self, piece, *srcs, clean=0.):
        """pixel di un pezzo presi da certe sculture; clean = mm entro cui vince la maggioranza, dove due sculture quasi si toccano"""
        m = self[piece] * np.isin(self.src, [self.srcs.index(s) for s in srcs])
        return self[piece] * (self.soft(m, clean) > .5) if clean else m

    def hem(self, m, reach=16.):
        """distanza con segno dal bordo di una zona (dentro > 0) e posto lungo il bordo, in mm; il bordo del foglio non conta"""
        n, mm = self.n, float(np.median(self.mm[m > .5]))
        on, ok, at = np.zeros(n * n, bool), np.zeros(n * n, bool), np.zeros(n * n, np.int32)
        on[self.idx], ok[self.idx], at[self.idx] = m > .5, True, np.arange(len(self.idx))
        on, ok = on.reshape(n, n), ok.reshape(n, n)
        out = ok & ~on
        ys, xs = np.nonzero(on & (np.roll(out, 1, 0) | np.roll(out, -1, 0) | np.roll(out, 1, 1) | np.roll(out, -1, 1)))
        far = np.full(len(self.idx), 1e3, np.float32)
        if not len(ys):
            return far, far * 0
        go, left, near = np.zeros(len(ys), np.float32), {(y, x): i for i, (y, x) in enumerate(zip(ys.tolist(), xs.tolist()))}, sorted(((a, b) for a in range(-3, 4) for b in range(-3, 4) if a or b), key=lambda k: k[0] ** 2 + k[1] ** 2)
        while left:                                                             # cammino lungo il bordo, per il passo dei punti
            (y, x), i = left.popitem()
            run = 0.
            while True:
                step_ = next(((a, b) for a, b in near if (y + a, x + b) in left), None)
                if step_ is None:
                    break
                y, x, run = y + step_[0], x + step_[1], run + np.hypot(*step_) * mm
                go[left.pop((y, x))] = run
        r = int(reach / mm) + 2
        y0, x0, y1, x1 = max(ys.min() - r, 0), max(xs.min() - r, 0), min(ys.max() + r, n - 1) + 1, min(xs.max() + r, n - 1) + 1
        yy, xx = np.mgrid[y0:y1, x0:x1].astype(np.int32)
        seed, best, k = np.full(yy.shape, -1, np.int32), np.full(yy.shape, 1 << 30, np.int32), 1
        seed[ys - y0, xs - x0], best[ys - y0, xs - x0] = np.arange(len(ys)), 0
        while k < r:
            k *= 2
        cut = lambda d, w: (slice(max(d, 0), w + min(d, 0)), slice(max(-d, 0), w + min(-d, 0)))
        while k:                                                                # il pixel di bordo più vicino, a salti sempre più corti
            for dy in (-k, 0, k):
                for dx in (-k, 0, k):
                    if (dy or dx) and k < min(yy.shape):
                        (a, b), (c, d) = cut(dy, yy.shape[0]), cut(dx, yy.shape[1])
                        q = seed[b, d]
                        l = np.where(q >= 0, (yy[a, c] - ys[q]) ** 2 + (xx[a, c] - xs[q]) ** 2, 1 << 30)
                        w = l < best[a, c]
                        seed[a, c][w], best[a, c][w] = q[w], l[w]
            k //= 2
        y, x = self.idx // n - y0, self.idx % n - x0
        i = np.nonzero((y >= 0) & (x >= 0) & (y < yy.shape[0]) & (x < yy.shape[1]))[0]
        q, d = seed[y[i], x[i]], np.sqrt(best[y[i], x[i]].astype(np.float32)) * mm
        same = np.linalg.norm(self.p[i] - self.p[at[ys[q] * n + xs[q]]], axis=1) < 1.8 * d + 4        # non passa da un'isola a quella accanto sul foglio
        i, q, d = (a[(q >= 0) & same] for a in (i, q, d))
        s = far * 0
        far[i], s[i] = np.where(m[i] > .5, d + .5 * mm, -d + .5 * mm), go[q]
        return far, s

    def halo(self, m, a=.35, mm=4.):
        """ombra stretta attorno a una zona in rilievo"""
        self.col *= (1 - a * np.clip(self.soft(m, mm) - m, 0, .5) * 2)[:, None]

    def cloth(self, m, tint, period=5.5, fuzz=.10, fold=0., **k):
        """lana infeltrita: tessitura lungo il foglio (fold = larghezza delle colonne della spina di pesce, mm), tinta irregolare, peluria chiara sulle pieghe"""
        self.wool(m, C[tint], np.abs(np.mod(self.s, 2 * fold) - fold) if fold else self.s, self.t, period, **k)
        i = np.nonzero(m > .004)[0]
        p = self.p[i]
        dye = fbm(p, 85, 3, 140)
        self.col[i] *= (1 + m[i] * (.12 * dye - .10 * step(fbm(p, 30, 2, 141), .15, .6)))[:, None]
        lint = step(np.abs(noise(p * np.array((1, .35, 1), np.float32), 3.2, 142)), .06, 0) * step(noise(p, 13, 143), 0, .4)
        top = np.clip(.8 * self.edge[i] + .5 * lint, 0, 1)
        self.col[i] = mix(self.col[i], self.col[i] * .55 + .45 * C["bone"], fuzz * 2.2 * top * m[i])

    def thread_(self, m, tint="bone", run=2.3):
        """ricamo: punti fitti affiancati, scuri tra un filo e l'altro e un po' sporchi"""
        self.halo(m)
        i = np.nonzero(m > .004)[0]
        p = self.p[i]
        w = np.sin((self.s[i] * .75 + self.t[i] + 1.3 * noise(p, 11, 150)) * 2 * np.pi / run)
        c = C[tint] * (1 + .10 * fbm(p, 45, 2, 151) + .08 * w)[:, None]
        c = mix(c, C["bone_lo"], np.clip(.30 * step(fbm(p, 24, 3, 152), .05, .6) + .5 * np.clip(self.deep[i], 0, 1) + .35 * step(self.ao[i], .8, .4), 0, 1))
        self.put(i, m[i], c, .84, .22 * w)

    def low_(self, i):
        """quanto un punto sta in un incavo"""
        return np.clip(.9 * np.clip(self.deep[i], 0, 1) + 1.1 * (1 - self.ao[i]).clip(0, 1) - .12, 0, 1)

    def gold(self, m, bright=1., tint="gold"):
        """oro vecchio, o un altro metallo (tint, tint_lo, tint_hi): patina scura negli incavi, spigoli lucidi, colpetti e graffi"""
        i = np.nonzero(m > .004)[0]
        p, low = self.p[i], self.low_(i)
        big, dents = fbm(p, 14, 3, 160), noise(p, 4.6, 161)
        scratch = step(np.abs(noise(p * np.array((1, .25, 1), np.float32), 3.4, 162)), .05, 0) * step(noise(p, 11, 163), 0, .4)
        c = C[tint] * (bright * (1 + .16 * big + .07 * dents))[:, None]
        c = mix(c, C[tint + "_lo"], .88 * step(low, .12, .75))
        c = mix(c, C[tint + "_hi"], np.clip(.75 * np.clip(self.edge[i], 0, 1) + .30 * scratch, 0, 1))
        self.put(i, m[i], c, .42 + .10 * big + .28 * low, .10 * dents - .08 * scratch)
        self.metal[i] += (.78 - .40 * low - self.metal[i]) * m[i]

    def ivory(self, m):
        """avorio: venature lunghe, giallo negli incavi, crepe sottili"""
        i = np.nonzero(m > .004)[0]
        p, low = self.p[i], self.low_(i)
        vein = noise(p * np.array((1, 1, .18), np.float32), 2.6, 171)
        crack = step(np.abs(noise(p * np.array((1, 1, .3), np.float32), 13, 172)), .022, 0) * step(noise(p, 28, 173), .05, .4)
        c = C["ivory"] * (1 + .07 * fbm(p, 32, 3, 170) + .045 * vein)[:, None]
        c = mix(c, C["ivory_lo"], np.clip(.85 * step(low, .1, .8) + .45 * crack + .20 * step(fbm(p, 26, 2, 174), .1, .6), 0, 1))
        self.put(i, m[i], c, .55 + .10 * low, .05 * vein - .25 * crack)

    def twine(self, m, tint, fibre=.16):
        """cordone intrecciato: il giro dei fili lo dà la scultura, qui le fibre"""
        i = np.nonzero(m > .004)[0]
        p, low = self.p[i], self.low_(i)
        f = noise(np.stack([self.s[i] / 5 + self.t[i] / 1.4, self.t[i] / 5 - self.s[i] / 1.4, p[:, 2] * 0], 1), 1, 180)
        c = C[tint] * (1 + .12 * fbm(p, 24, 2, 181) + fibre * f + .10 * np.clip(self.edge[i], 0, 1))[:, None]
        self.put(i, m[i], c * (1 - .45 * low)[:, None], .93, .25 * f)

    def bordered(self, m, d, s, at=4.5, dash=6.5, gap=4., thread=1.7):
        """zona cucita sopra un'altra: riga scura sul bordo, ombra fuori, cucitura dentro"""
        self.col *= (1 - .30 * (d < 0) * np.exp(-np.clip(-d, 0, 60) / 4.))[:, None]
        self.seam(d, np.abs(d) < 8, .5, 1.3)
        if at:
            self.stitch(d - at, s, m, dash, gap, thread)


def coat():
    q = Rare("coat")
    # corpo: cuoio scuro, cordoncini delle cuciture con i punti ai lati, bordo vinaccia ricamato
    m = q["coat"]
    q.leather(m, C["coat"], wear=1.25, rough=.70)
    q.tone(m, 1 + .10 * step(q.z, 1160, 1420) - .12 * step(q.z, 900, 770))
    k = q.of("coat", "seams")
    q.leather(k, C["piping"], wear=1.5, rough=.66, grain=4.5)
    d, s = q.hem(k, 12)
    q.seam(d, m, .5, 1.4)
    q.stitch(d + 5, s, m * (1 - k), 7, 4.5, 2.)
    k = q.of("coat", "trim", "emb_coat")
    d, s = q.hem(k)
    q.cloth(k, "wine2")
    q.bordered(k, d, s, 3.6)
    q.dirt(m * .30 * step(q.z, 860, 760))
    q.thread_(q.of("coat", "emb_coat"))
    # mezze maniche: cuoio bruno, fascia ardesia, fascia vinaccia a coste
    m = q["half"]
    q.leather(m, C["brown"], wear=1.4, rough=.70)
    for src, tint in (("bands_slate", "slate2"), ("bands_wine", "wine2")):
        k = q.of("half", src)
        d, s = q.hem(k)
        q.cloth(k, tint, 5.)
        q.bordered(k, d, s, 3.8 if src == "bands_slate" else 0)
        q.stitch(d + 5.5, s, m * (1 - k) * q.of("half", "half"), 7, 4.5, 2.)
    # maniche: trapunta a rombi con la sua cucitura, avambraccio di cuoio
    m, ax = q.of("sleeves", "sleeves"), np.abs(q.x)
    q.cloth(m, "slate", 5.)
    a = np.degrees(np.arctan2(q.z - np.interp(ax, *np.array(SLEEVE, float)[:, [0, 2]].T), np.interp(ax, *np.array(SLEEVE, float)[:, :2].T) - q.y))
    pad = m * step(ax, 336, 344) * step(ax, 490, 484)
    for turn in (1, -1):
        off = np.mod(a - turn * 60 * (ax - 340) / 46, 60) - 30
        q.stitch(off * .60, ax * 1.66, pad * (np.abs(off) < 14), 6, 4.5, 1.9)
    k = q.of("sleeves", "bands_wine")
    d, s = q.hem(k)
    q.cloth(k, "wine2", 5.)
    q.bordered(k, d, s, 0)
    q.leather(q.of("sleeves", "forearm"), C["brown"], wear=1.2, rough=.74)
    # mantella: lana vinaccia, sfrangiatura, ricamo a onde
    m = q["mantle"]
    q.cloth(m, "wine", 6., .13, 15.)
    q.tone(m, 1 + .08 * step(q.z, 1400, 1520) - .10 * step(q.z, 1300, 1140))
    q.thread_(q.of("mantle", "emb_mantle"))
    m = q["fringe"]
    q.cloth(m, "wine2", 5.)
    q.tone(m, 1 + .16 * np.sin(q.s * 2 * np.pi / 3.2))
    # cinturone di cuoio con l'allacciatura, cordoni, placche, corda, spilla
    q.strap("belt", 33, "brown", "dark", 7.5, 4)
    q.ao = np.maximum(q.ao, .45 * q["belt"])
    q.gold(q.of("belt", "plaques"))
    k = q.of("belt", "cords")
    q.halo(k, .5, 6)
    q.twine(k, "cord")
    q.twine(q["cords"], "cord")
    q.twine(q["rope"], "rope", .24)
    q.gold(q["plaques"])
    q.gold(q["buttons"], 1.1)
    m, r = q["brooch"], np.hypot(q.u, q.v)
    q.gold(m)
    k = m * step(r, 9.8, 9.)
    q.col = mix(q.col, mix(np.tile(C["gem_lo"], (len(r), 1)), C["gem"], step(q.v * .8 - q.u * .5 + 2.5 * noise(q.p, 5, 190), -9, 8)), k)
    q.col = mix(q.col, C["bone"], k * .8 * step(np.hypot(q.u + 3., q.v - 3.6), 2.6, 1.2))
    q.col *= (1 - .55 * m * np.exp(-((r - 9.8) / 1.1) ** 2))[:, None]
    q.rough += (.18 - q.rough) * k
    q.metal *= 1 - k
    q.finish()


def trousers():
    q = Rare("trousers")
    m = q["trousers"]
    q.cloth(m, "slate", 5.5, fold=14.)
    q.tone(m, 1 + .06 * step(q.z, 700, 950) - .14 * step(q.z, 620, 440))
    for src, a in (("stripes", .95), ("pinstripes", .75)):                      # righe tessute: il filo chiaro si perde a tratti
        k = q.of("trousers", src)
        q.col = mix(q.col, C["stripe"] * (1 + .10 * noise(q.p, 9, 200) + .06 * np.sin(q.t * 2 * np.pi / 3.4))[:, None], k * a * (1 - .22 * step(fbm(q.p, 20, 2, 201), .05, .5)))
    k = q.of("trousers", "sideband", "emb_side")
    d, s = q.hem(k)
    q.cloth(k, "wine2", 5.)
    q.bordered(k, d, s, 3.2)
    q.thread_(q.of("trousers", "emb_side"))
    k = q.of("trousers", "waist")
    q.cloth(k, "rib", 4.)
    d, s = q.hem(k)
    q.bordered(k, d, s, 0)
    q.cloth(q["wraps"], "wrap", 5.)
    # ginocchiere: cuoio con l'orlo vinaccia e la spirale
    m = q.of("knees", "knees", "emb_knee", clean=5.)
    q.leather(q["knees"], C["brown"], wear=1.7, rough=.68)
    k = q["knees"] - m
    d, s = q.hem(m)
    q.leather(k, C["wine2"], wear=1.3, rough=.76, grain=4.5)
    q.seam(d, q["knees"], .5, 1.4)
    q.stitch(d - 5.5, s, m, 7, 4.5, 2.)
    q.thread_(q.of("knees", "emb_knee"))
    q.dirt(.42 * step(q.z, 620, 470) * (q["trousers"] + q["wraps"]))
    q.finish()


def boots():
    q = Rare("boots")
    m = q["boots"]
    q.leather(m, C["boot"], wear=1.3, rough=.68)
    k = q.of("boots", "shaft", clean=5.)
    d, s = q.hem(k)
    q.leather(k, C["wineskin"], wear=1.3, rough=.74)
    q.bordered(k, d, s, 5., 7, 4.5, 2.)
    q.dirt(m * .45 * step(q.z, 100, 20))
    k = q.of("boots", "soles")
    q.leather(k, C["sole"], wear=.6, rough=.90)
    q.gold(q.of("boots", "welts"), .9)
    # risvolto col disco d'avorio, cinghie e fibbie
    m = q["cuffs"]
    q.leather(m, C["wineskin"], wear=1.5, rough=.76)
    q.tone(m, 1.10)
    q.strap("boot_straps", 12.5, "dark", "trimdark", 3., 2.6)
    q.gold(q["boot_buckles"])
    q.ivory(q.of("boot_discs", "boot_discs"))
    q.gold(q.of("boot_discs", "boot_gold"))
    k = q.of("boot_discs", "boot_straps")
    q.col = mix(q.col, C["trimdark"], k)
    q.rough += (.7 - q.rough) * k
    q.finish()


def gloves():
    q = Rare("gloves")
    m = q["gloves"]
    q.leather(m, C["glove"], wear=1.4, rough=.72, grain=4.2)
    q.leather(m * step(q.low[:, 2], -.35, -.6) * step(np.abs(q.x), 742, 752), C["palm"], wear=.9, grain=4.2)
    q.tone(m * step(np.abs(q.x), 850, 940), .92)
    k = q.of("gloves", "wrist_band", "emb_wrist", clean=4.)
    q.cloth(k, "wine2", 4.5)
    d, s = q.hem(k)
    q.bordered(k, d, s, 0)
    q.thread_(q.of("gloves", "emb_wrist", "emb_glove"), run=2.)
    # polsino: cuoio bruno, cinghietta, disco d'avorio, borchie
    m = q["gauntlets"]
    q.leather(m, C["brown"], wear=1.6, rough=.68, grain=4.5)
    k = q.of("gauntlets", "glove_strap")
    d, s = q.hem(k)
    q.leather(k, C["dark"], wear=1.6, rough=.64, grain=4.2)
    q.bordered(k, d, s, 2.8, 4.5, 3., 1.3)
    q.stitch(d + 5, s, m * (1 - k), 5.5, 3.5, 1.6)
    q.twine(q["glove_cords"], "cord")
    q.gold(q["glove_studs"])
    q.gold(q["glove_buckles"])
    q.gold(q.of("glove_disc", "glove_gold"))
    q.ivory(q.of("glove_disc", "glove_disc"))
    q.finish()


def cap():
    q = Rare("cap")
    m = q["hat"]
    q.cloth(m, "wine", 5., .13)
    q.tone(m, 1 + .08 * step(q.z, 1760, 1900) - .08 * step(q.z, 1640, 1540))
    k = q.of("hat", "hat_band")
    d, s = q.hem(k)
    q.cloth(k, "slate2", 4.5)
    q.bordered(k, d, s, 3.4, 5.5, 3.5, 1.5)
    q.thread_(q.of("hat", "emb_hat"), run=2.6)
    m = q["goggles"]
    q.ivory(m)
    d = np.max([3.1 - np.hypot(np.clip(np.abs(q.u - x) - w / 2 + 3.1, 0, None), q.v - z) for x, z, w in SLITS], 0)
    near, slit = m * step(d, -5, -2), m * step(d, -.3, .5)                       # attorno alle feritoie si butta quello che la scultura ha nel buco
    q.ts = mix(q.ts, np.array((0, 0, 1.)), near)
    q.ao += (1 - q.ao) * near
    q.col = mix(q.col, C["ivory"], near)
    q.col = mix(q.col, C["ivory_lo"], .8 * m * np.exp(-np.clip(-d, 0, 60) / 1.2))
    q.col = mix(q.col, C["trimdark"] * .5, slit)
    q.h -= 2.6 * m * step(d, -.9, 1.1)
    q.rough += (.9 - q.rough) * slit
    q.strap("hat_strap", 10, "dark", "trimdark", 2.6, 2.4)
    q.gold(q["hat_studs"])
    q.gold(q["hat_buckles"])
    q.finish()


if __name__ == "__main__":
    jobs = [Process(target=globals()[name]) for name in [a for a in sys.argv[1:] if a != "--bozza"] or ITEMS]
    for job in jobs:
        job.start()
    for job in jobs:
        job.join()
    sys.exit(any(job.exitcode for job in jobs))
