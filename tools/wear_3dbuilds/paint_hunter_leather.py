"""Outfit sopra una base, 6) materiali dell'outfit di pelle dipinti sulle mappe di outfit_bake.py: cuoi bruni freddi, orli rossicci, scaglie, fibbie e punte di ferro.
Bordi, falde e strati stanno dove li ha tagliati il disegno (lines.json, scritto da gen_hunter_leather.py). Outfit nuovo: copia questo file e cambia TINT e le funzioni dei capi;
le funzioni di Worn (pezza, borchie, scaglie, cinghia, fibbia, borsa, ferro) restano. Misure in mm sulla scultura in T-pose, come in paint_hunter.py.
Uso, dalla radice del progetto: python tools/wear_3dbuilds/paint_hunter_leather.py [--bozza] [capo …]   (--bozza: un quarto dei pixel, per provare i colori in un minuto)"""
import json
from paint_hunter import *

WORK = "art/blender/items/wear/hunter_leather"
SCULPT = "art/wear_bases/hunter/leather/sculpt"
ITEMS = ("coat", "trousers", "boots", "bracers", "helmet")
TINT = dict(coat="#503a30", yoke="#61473b", band="#633d30", trim="#3f2c23", rim="#694838", shirt="#4d4238", sleeve="#544a40", trousers="#4a3936", knee="#584137", cup="#64493d",
            boots="#584436", panel="#3a251c", fold="#7a5040", foldlow="#4a2f26", sole="#28211c", gloves="#41352e", back="#57443a", palm="#312823", bracer="#362b26", lame="#6a5041",
            belt="#3d2920", strap="#4e372a", bag="#5b4336", flap="#4c372c", hood="#735949", lining="#2c2320", lace="#85796a", horn="#b39b76",
            scale="#57544f", scale_hi="#807c75", scale_lo="#33322f", iron="#5d5c59", steel="#7e7c78", rust="#6a4a35", thread="#75685a", tan="#a58368", dirt="#463c32", oil="#2f221b")
C.update({k: np.array([int(v[i:i + 2], 16) for i in (1, 3, 5)], np.float32) / 255 for k, v in TINT.items()})
S = {k: [tuple(p) for p in v] for k, v in json.load(open(SCULPT + "/lines.json")).items()}
LOW = json.load(open(SCULPT + "/low.json"))


def lane(x, z, pts):
    """distanza con segno da una linea aperta (> 0 alla sua sinistra) e posto lungo la linea, in mm"""
    best, side, at, go = np.full(len(x), 1e9, np.float32), np.ones(len(x), np.float32), np.zeros(len(x), np.float32), 0.
    for (x0, z0), (x1, z1) in zip(pts, pts[1:]):
        l = np.hypot(x1 - x0, z1 - z0)
        t = np.clip(((x - x0) * (x1 - x0) + (z - z0) * (z1 - z0)) / l ** 2, 0, 1)
        d = np.hypot(x - x0 - t * (x1 - x0), z - z0 - t * (z1 - z0))
        m = d < best
        best[m], at[m] = d[m], (go + t * l)[m]
        side[m] = np.where((x1 - x0) * (z - z0) - (z1 - z0) * (x - x0) >= 0, 1, -1)[m]
        go += l
    return best * side, at


def along(p, pts):
    """distanza da una linea spezzata nello spazio e posto lungo la linea, in mm"""
    best, at, go = np.full(len(p), 1e9, np.float32), np.zeros(len(p), np.float32), 0.
    for a, b in zip(pts, pts[1:]):
        a, b = np.array(a, np.float32), np.array(b, np.float32)
        l = np.linalg.norm(b - a) + 1e-6
        t = np.clip(((p - a) @ (b - a)) / l ** 2, 0, 1)
        d = np.linalg.norm(p - a - t[:, None] * (b - a), axis=1)
        m = d < best
        best[m], at[m] = d[m], (go + t * l)[m]
        go += l
    return best, at


def box(a, r, axis):
    """media mobile su 2r+1 pixel"""
    c = np.cumsum(np.pad(a, [(r + 1, r) if k == axis else (0, 0) for k in (0, 1)]), axis, dtype=np.float64)
    n = a.shape[axis]
    return (np.take(c, np.arange(2 * r + 1, n + 2 * r + 1), axis) - np.take(c, np.arange(n), axis)).astype(np.float32)


class Worn(Piece):
    """un capo fatto di più pezzi: self["vest"] è la maschera del pezzo; u, v = posto sul pezzo piccolo (mm), isl = quale elemento"""
    work, size, shade = WORK, dict.fromkeys(ITEMS, 1024), (.55, .45, 1.2)

    def __init__(self, name):
        super().__init__(name)
        m = maps(f"{self.work}/maps_{name}.npz")
        self.names, self.isl = list(m["names"]), m["isl"].astype(int)
        self.srcs, self.src = list(m["srcs"]), m["src"]                          # sculture del capo, e di quale è ogni pixel
        self.u, self.v, self.w = m["loc"].T
        self.low = m["low"]                                                     # normale del modello da gioco, senza rilievi
        self.lip = np.zeros(len(self.p), np.float32)                            # bordi delle pezze: guardano anche verso il corpo, ma non sono fodera
        self.edge, self.deep = self.soft(self.edge), self.soft(self.deep)       # senza, i triangoli della scultura fanno i dentini lungo i solchi

    def __getitem__(self, name):
        return (self.part == self.names.index(name)).astype(np.float32)

    def soft(self, a, mm=3.):
        """media coi pixel vicini del foglio, fino a circa mm di distanza"""
        n, r = self.n, max(1, round(mm / float(np.median(self.mm))))
        f, k = np.zeros((2, n * n), np.float32)
        f[self.idx], k[self.idx] = a, 1
        for axis in (0, 1, 0, 1):
            f, k = (box(x.reshape(n, n), r, axis) for x in (f, k))
        return f.ravel()[self.idx] / k.ravel()[self.idx]

    def lined(self, m, r):
        """fodera scura dove il pezzo si vede da dentro (r = da che parte è il fuori)"""
        self.leather(m * step((self.low * r).sum(1), -8, -25) * step(self.low[:, 2], .6, .3) * (1 - self.lip), C["lining"], wear=.3, rough=.92)

    def panel(self, on, d, s, tint, trim="trim", rim=9., wear=1.2, stitch=4.5, studs=0, **k):
        """pezza di cuoio sagomata (d = distanza dal suo bordo, dentro > 0; s = posto lungo il bordo): orlo di un altro tono, cucitura o borchie, ombra attorno"""
        m = on * step(d, -.7, .7)
        self.lip = np.maximum(self.lip, on * step(np.abs(d), 7, 4))
        near = on * step(np.abs(d), 13, 7)                                      # gli spigoli della pezza li disegna la sua linea, non la scultura
        self.edge, self.deep = self.edge * (1 - .8 * near), self.deep * (1 - .8 * near)
        self.col *= (1 - .38 * on * (1 - m) * np.exp(-np.clip(-d, 0, 60) / 4.5))[:, None]     # ombra che la pezza fa su quello che ha sotto
        self.leather(m, C[tint], wear=wear, **k)
        self.col *= (1 - .26 * m * np.exp(-np.clip(d - rim, 0, 60) / 10))[:, None]      # brunito vicino all'orlo
        self.leather(m * step(d, rim + .7, rim - .7), C[trim], wear=wear + .3, **k)
        self.col = mix(self.col, C["tan"], .38 * m * np.exp(-((d - 1.4) / 1.3) ** 2) * (.7 + .6 * noise(self.p, 17, 31)))
        self.seam(d + 1.2, on, .6, 1.6)
        self.seam(d - rim, m, .4, 1.3)
        if stitch:
            self.stitch(d - rim - stitch, s, m, 8, 4.5, 2.2)
        if studs:
            self.studs(d - rim / 2, s, m, studs)

    def studs(self, d, s, on, every=26., r=2.8, tint="steel"):
        """borchiette in fila: d = distanza dalla linea, s = posto lungo la linea"""
        self.dome(np.hypot(d, np.mod(s, every) - every / 2), r, on, tint)

    def dome(self, q, r, on=1., tint="steel"):
        """testa tonda di ferro: q = distanza dal centro"""
        i = np.nonzero((q < r * 2.6) * on > .5)[0]
        a = q[i] / r
        k, m = np.sqrt(np.clip(1 - a * a, 0, 1)), step(a, 1.1, .9)
        self.col[i] *= (1 - .55 * np.exp(-((a - 1.3) / .4) ** 2))[:, None]
        self.col[i] = mix(self.col[i], C[tint] * (.6 + .6 * k)[:, None], m)
        self.rough[i] += (.45 - self.rough[i]) * m
        self.metal[i] += (.5 - self.metal[i]) * m
        self.h[i] += (1.7 * k - self.h[i]) * m

    def iron(self, m, tint="iron", metal=.4, rough=.55):
        """ferro battuto: macchie, colpi di martello, spigoli lucidi, un po' di ruggine nei punti bassi"""
        i = np.nonzero(m > .004)[0]
        p = self.p[i]
        big, dents = fbm(p, 28, 3, 70), noise(p, 9, 74)
        c = C[tint] * (1 + .20 * big + .07 * dents + .05 * noise(p, 3, 71))[:, None]
        c = mix(c, C["scale_lo"], .45 * step(fbm(p, 20, 2, 75), .15, .6))
        c = mix(c, C["rust"], .30 * step(fbm(p, 34, 3, 72), .2, .7))
        scratch = step(np.abs(noise(p * np.array((1, 1, .2), np.float32), 7, 76)), .04, 0) * step(noise(p, 30, 77), 0, .4)
        c = mix(c, C["scale_hi"], np.clip(.6 * np.clip(self.edge[i], 0, 1) + .35 * scratch, 0, 1))
        self.put(i, m[i], c, rough + .10 * big, .22 * dents - .10 * scratch)
        self.metal[i] += (metal - self.metal[i]) * m[i]

    def scales(self, name, shape, gap, pitch):
        """scaglie di ferro, una per una: bombate, col bordo lucido; le due della fila sopra (a mezzo passo) coprono la cima e ci fanno ombra"""
        i = np.nonzero(self[name])[0]
        u, v, k = self.u[i], self.v[i], self.isl[i]
        rnd, p = JIT[(k * 37 + 19) & 511], np.stack([u + k * 211., v, k * 97.], 1).astype(np.float32)
        d = poly(u, v, shape)[0]
        up = np.maximum(*(poly(u - s * gap / 2, v - pitch, shape)[0] for s in (1, -1)))
        half, low = max(a for a, _ in shape), min(b for _, b in shape)
        c = C["scale"] * (1 + .30 * (rnd[:, 0] - .5) + .16 * fbm(p, 15, 2, 60) + .05 * noise(p, 3.5, 61))[:, None]
        c = c * (1 + (rnd[:, 1:2] - .5) * np.array((.14, .03, -.10), np.float32))
        c *= (1.14 - .34 * step(v, low, low + pitch * 1.15))[:, None]
        c = mix(c, C["scale_lo"], .5 * step(noise(p, 11, 62), .15, .6))
        c = mix(c, C["rust"], .28 * step(fbm(p, 18, 2, 64), .25, .7))
        scratch = step(np.abs(noise(p * np.array((1, .3, 1), np.float32), 5, 65)), .06, 0) * step(noise(p, 16, 66), 0, .4)
        c = mix(c, C["scale_hi"], np.clip(step(d, 3.2, .8) * (.30 + .35 * rnd[:, 2]) * (.75 + .5 * noise(p, 6, 67)) + .30 * scratch + .22 * np.exp(-(u / 1.6) ** 2), 0, 1))
        c *= (1 - .72 * np.exp(-np.clip(-up, 0, 40) / 3.4))[:, None]
        self.col[i], self.rough[i], self.metal[i] = c, .54 + .12 * rnd[:, 0], .35
        self.h[i] = 2.2 * (1 - (u / half) ** 2) + .55 * np.exp(-(u / 1.8) ** 2) + .16 * noise(p, 6, 68) - 1. * step(d, 1.8, 0)

    def strap(self, name, half, tint="strap", trim="trim", rim=3.5, stitch=0, holes=()):
        """cinghia: bordi scuri e lucidati dall'uso, fianchi in ombra, fori a passo fisso (da, a, passo)"""
        m, a = self[name], np.abs(self.v)
        self.leather(m, C[tint], wear=1.5, rough=.66, grain=4.5)
        self.leather(m * step(a, half - rim - .6, half - rim + .6), C[trim], wear=1.8, rough=.62, grain=4.5)
        self.seam(a - half + rim, m, .35, 1.1)
        self.col *= (1 - .45 * m * step(a, half + .3, half + 3))[:, None]
        if stitch:
            self.stitch(a - half + rim + stitch, self.u, m, 6, 3.5, 1.7)
        for u0, u1, every in holes:
            q = np.hypot(np.mod(self.u - u0, every) - every / 2, self.v)
            k = m * (self.u > u0) * (self.u < u1)
            self.h -= 1.2 * k * step(q, 2.6, 1.8)
            self.col *= (1 - .75 * k * step(q, 2.8, 1.8))[:, None]
            self.col = mix(self.col, C["tan"], .30 * k * np.exp(-((q - 3.4) / .7) ** 2))

    def buckles(self, name, bars):
        """fibbie di ferro: barre tonde, ardiglione, spigoli lucidi"""
        for k, bar in enumerate(bars):
            i = np.nonzero(self[name] * (self.isl == k))[0]
            if not len(i):
                continue
            u, v = self.u[i], self.v[i]
            f = [q for q in LOW if q["kind"] == "frame" and q["bar"] == bar[0] and q["w"] == bar[1]][0]
            d = np.minimum(f["w"] / 2 - np.abs(u), f["h"] / 2 - np.abs(v))
            pin = (d > bar[0]).astype(np.float32)
            t = np.where(pin > 0, np.abs(v) / 2.8, np.abs(2 * d / bar[0] - 1))
            k_ = np.sqrt(np.clip(1 - t * t, 0, 1))
            c = C["steel"] * (.55 + .50 * k_ + .12 * fbm(self.p[i], 12, 2, 80))[:, None]
            self.col[i], self.rough[i], self.metal[i] = mix(c, C["rust"], .25 * step(noise(self.p[i], 9, 81), .1, .5)), .48, .6
            self.h[i] = 1.6 * k_ + .08 * noise(self.p[i], 5, 82)

    def bags(self, name, sizes):
        """borse: sacca con la cucitura attorno alla faccia, patta più scura con l'orlo, dietro in ombra"""
        m = self[name]
        self.leather(m, C["bag"], wear=1.6, rough=.70, grain=4.5)
        for k, (w, h, d) in enumerate(sizes):
            one, w = m * (self.isl // 3 == k), w / 2
            body = [(a * w, b * h) for a, b in ((-.72, 0), (.72, 0), (.94, -.10), (.99, -.34), (1.04, -.62), (.93, -.87), (.6, -.985), (-.6, -.985), (-.93, -.87), (-1.04, -.62), (-.99, -.34), (-.94, -.10))]
            flap = [(a * w, b * h) for a, b in ((-.72, .3), (.72, .3), (1.2, -.10), (1.2, -.34), (.99, -.36), (.66, -.45), (.36, -.535), (0, -.57), (-.36, -.535), (-.66, -.45), (-.99, -.36), (-1.2, -.34), (-1.2, -.10))]
            g, face = self.isl % 3, step(self.w, d * .8, d * .95)
            e, s = poly(self.u, self.v, body)
            self.stitch(e - 7, s, one * (g == 0) * face, 6, 3.5, 1.8)
            self.dirt(one * (g == 0) * .35 * step(self.v, -h * .6, -h))
            e, s = poly(self.u, self.v, flap)
            on = one * (g == 1)
            self.leather(on, C["flap"], wear=1.6, rough=.68, grain=4.5)
            self.leather(on * step(e, 6, 5), C["rim"], wear=1.4, rough=.66, grain=4.5)
            self.seam(e - 5.5, on, .4, 1.2)
            self.stitch(e - 9.5, s, on * step(self.w, d * .4, d * .7), 6, 3.5, 1.8)
            self.col *= (1 - .5 * one * (g == 2))[:, None]

    def tone(self, m, a):
        """schiarisce (> 1) o scurisce una zona, senza toccare il resto"""
        self.col *= (1 + (a - 1) * m)[:, None]


def scale_shape(piece):
    """sagoma della scaglia nel verso della texture: larghezza, altezza, punta in basso"""
    q = next(x for x in LOW if x["piece"] == piece and x["kind"] == "plate")
    return [(a, b) if q["on"] == "xz" else (b, -a) for a, b in q["shape"]]


def coat():
    q = Worn("coat")
    ax, one = np.abs(q.x), np.ones(len(q.p), np.float32)
    front, back = step(q.y, -40, -54), step(q.y, -56, -42)
    out = np.stack([q.x, q.y + 43, q.x * 0], 1)
    # corpetto
    m = q["vest"]
    q.leather(m, C["coat"], wear=1.2, rough=.72)
    q.tone(m, 1 + .10 * step(q.z, 1200, 1480) - .10 * step(q.z, 1220, 1100))
    for d, on in ((ax - line(q.z, [(1085, 62), (1250, 72), (1424, 92)]), back), (np.abs(q.x - line(q.z, [(1085, 92), (1250, 104)])), front * step(q.z, 1232, 1226))):   # pannelli cuciti dietro, ripresa davanti
        q.seam(d, m * on, .6)
        q.stitch(d - 6, q.z, m * on, 8, 4.5, 2.2)
    q.seam(q.x, m * back, .5)
    for shape, on in ((S["V"] + S["ARM"] + [(-x, z) for x, z in (S["V"] + S["ARM"])[::-1]][:-1], front), (S["ARM"] + [(-x, z) for x, z in S["ARM"][::-1]], back)):       # orlo dei giromanica
        d, s = poly(q.x, q.z, shape)
        arm = m * on * step(q.z, 1100, 1106) * step(ax, 150, 160)
        q.leather(arm * step(d, 10.7, 9.3), C["trim"], wear=1.4)
        q.seam(d - 10, arm, .4)
        q.stitch(d - 14, s, arm, 8, 4.5, 2.2)
    d, s = poly(q.x, q.z, S["PLATE"])
    q.panel(m * front, d, s, "yoke", "trim", 10)
    d, s = lane(q.x, q.z, S["WRAP"])
    strip = 23 - np.abs(d - 23)                                             # banda larga 46 mm che incrocia il petto
    q.panel(m * front * step(q.z, 1650, 1640), strip, s, "band", "rim", 9, 1.4)
    top = m * step(q.z, 1395, 1400)                                          # spalle: tre lame, ognuna sopra quella più esterna
    for k, tint, trim, studs in ((S["LO"], "coat", "trim", 0), (S["UP"], "yoke", "rim", 27)):
        d, s = poly(ax, q.z, k)
        on = step(d, -.7, .7)
        for a in (q.edge, q.deep):
            a *= 1 - .85 * top * on
        q.panel(top, d, s, tint, trim, 9, 1.5, 4.5, studs)
    e, s = lane(ax, q.z, [(200, 1700), (204, 1440), (217, 1412)])             # il gradino della falda bassa sotto quella alta
    q.col *= (1 - .38 * top * on * (e < 0) * np.exp(-np.abs(e) / 4.5))[:, None]
    q.lip = np.maximum(q.lip, top * on * step(np.abs(e), 7, 4))
    lame = top * on * step(d, 8, 9.5) * step(e, -.7, .7)
    q.leather(lame * step(e, 8.7, 7.3), C["trim"], wear=1.5)
    q.col = mix(q.col, C["tan"], .38 * lame * np.exp(-((e - 1.4) / 1.3) ** 2))
    q.seam(e + 1., top * on, .6, 1.6)
    q.seam(e - 8, lame, .4, 1.3)
    q.stitch(e - 12.5, s, lame, 8, 4.5, 2.2)
    q.tone(m * step(q.z, 1480, 1540), 1.08)
    q.lined(m, out)
    # falde
    m = q["tails"]
    q.leather(m, C["coat"], wear=1.2, rough=.74)
    for on, under, over in ((front, S["F2"], S["F1"]), (back, S["B2"], S["B1"])):
        for k in (under, over):
            d, s = poly(q.x, q.z, k)
            q.panel(m * on, d, s, "coat", "rim", 9, 1.4)
            q.studs(d - 4.5, s, m * on * step(q.z, 960, 952), 30)
    q.tone(m, 1 - .16 * step(q.z, 1010, 910))
    q.lined(m, out)
    # maglia, maniche imbottite, gomitiere
    a = np.arctan2(q.z - line(ax, [(190, 1455), (300, 1483), (430, 1480), (716, 1468)]), q.y - 12)
    q.wool(q["shirt"], C["shirt"], np.where(ax > 235, ax, q.x), np.where(ax > 235, a * 75, q.z), 7.)
    q.leather(q["shirt"] * step(q.z, 1100, 1085), C["knee"], wear=.6)        # sotto le scaglie dei fianchi
    q.ao = np.maximum(q.ao, .65 * q["shirt"] * step(q.z, 1200, 1240))        # sotto le ascelle si vede solo a braccia mosse: con l'ombra del corpetto sembrerebbe un buco
    m = q["sleeves"]
    q.wool(m, C["sleeve"], ax, a * 62, 6.)
    rib = np.abs(np.mod(ax - 363 + 11, 22) - 11)
    pad = m * step(ax, 346, 352) * step(ax, 562, 556)
    q.tone(pad, 1 + .12 * step(rib, 4, 9) - .22 * np.exp(-(rib / 2.6) ** 2))
    q.stitch(np.mod(ax - 363 + 11, 22) - 11, a * 62, pad, 7, 5, 2.)
    m = q["elbows"]
    d, s = poly(ax, q.z, S["EL"])
    q.panel(m, d, s, "knee", "trim", 7, 1.5, 0)
    d, s = poly(ax, q.z, S["EC"])
    q.panel(m, d, s, "cup", "rim", 5, 1.7, 3.5)
    q.strap("elbow_straps", 7.5, "strap", "trim", 2)
    # cinturone: treccia stampata tra due bordi, capo a punta con i fori
    q.strap("belt", 30, "belt", "rim", 9.5)
    m = q["belt"]
    q.stitch(np.abs(q.v) - 16.5, q.u, m * step(np.abs(q.u + 12), 44, 48), 6, 3.5, 1.8)
    for turn in (0, 1):                                                     # due trecce che si scavalcano a turno
        w = 2 * np.pi * q.u / 46
        up, dn = (np.abs(q.v - k * 7.5 * np.sin(w)) * np.cos(np.arctan(1.02 * np.cos(w))) for k in ((1, -1) if turn == 0 else (-1, 1)))
        on = m * step(np.abs(q.u - 40), 108, 112) * (np.cos(w) * (1 - 2 * turn) > 0)
        top, bot = step(up, 2.5, 1.7), step(dn, 2.5, 1.7) * step(up, 3.1, 3.9)
        cut = step(np.minimum(up, dn), 5.4, 3.0) * (1 - np.maximum(top, bot))
        q.h += on * (.6 * np.maximum(top, bot) - .5 * cut)
        q.col *= (1 - .42 * on * cut)[:, None]
        q.col = mix(q.col, C["tan"], .22 * on * np.maximum(top, bot))
    d, s = poly(q.u, q.v, [(28, 21), (112, 21), (132, 0), (112, -21), (28, -21)])
    q.panel(m, d, s, "belt", "trim", 3.5, 1.7, 3.5, rough=.64, grain=4.5)
    for u in (52, 98, 112):
        q.dome(np.hypot(q.u - u, q.v), 2.4, m, "lining")
    d = 7 - np.abs(q.u - 73)
    q.panel(m, d, q.v, "strap", "trim", 2.2, 1.6, 0, rough=.64, grain=4.5)   # passante
    q.strap("strap", 18.5, "strap", "rim", 4.5, 4)
    q.bags("bags", [(x["w"], x["h"], x["d"]) for x in LOW if x["kind"] == "pouch"])
    m = q["toggles"]
    q.col = mix(q.col, C["horn"] * (1 + .25 * noise(q.p, 5, 50) - .25 * step(np.abs(q.v), 1, 4))[:, None], m)
    q.rough += (.6 - q.rough) * m
    q.scales("scales", scale_shape("scales"), 44, 30)
    q.scales("scale_sleeves", scale_shape("scale_sleeves"), 43, 27)
    q.buckles("buckles_coat", [(10, 62), (7, 46)])
    q.dirt(one * .22 * step(q.z, 960, 900))
    q.finish()


def trousers():
    q = Worn("trousers")
    m = q["trousers"]
    cx, cy = line(q.z, [(98, 171), (470, 168), (600, 140), (965, 86)]), line(q.z, [(98, 24), (470, 2), (600, -41), (965, -38)])
    side = np.arctan2(q.y - cy, q.x - cx) * 85                              # 0 sul fianco, in mm attorno alla gamba
    q.leather(m, C["trousers"], wear=1.2, rough=.76, grain=6)
    q.tone(m, 1 + .08 * step(q.z, 760, 980) - .10 * step(q.z, 640, 420))
    thigh = m * step(q.z, 470, 490)
    q.seam(side, thigh, .7)
    for off in (-6, 6):
        q.stitch(side - off, q.z, thigh, 8, 4.5, 2.2)
    inner = np.abs(side) - 150                                              # toppa di cuoio più scuro all'interno coscia
    d = np.minimum(inner, np.minimum(q.z - 700, 1000 - q.z))
    q.leather(m * step(d, -.7, .7), C["back"], wear=1.4, rough=.82)
    q.seam(d + 1, m, .5)
    q.stitch(d - 5, q.z + side, m, 8, 4.5, 2.2)
    m = q["knees"]
    d, s = poly(q.x, q.z, S["KNEE"])
    q.panel(m, d, s, "knee", "trim", 8, 1.6)
    d, s = poly(q.x, q.z, S["CUP"])
    q.panel(m, d, s, "cup", "rim", 8, 1.8, 4)
    for x, z in ((106, 600), (189, 600)):
        q.dome(np.hypot(q.x - x, q.z - z), 3.4, m)
    q.strap("thigh_straps", 13, holes=())
    m = q["thigh_straps"] * step(np.abs(q.v), 14, 12.5)
    q.stitch(np.abs(q.v) - 8, q.u, m * (np.isin(q.isl, np.unique(q.isl[(q["thigh_straps"] > 0) & (np.abs(q.v) > 18)]))), 6, 3.5, 1.7)
    q.buckles("buckles_legs", [(4.5, 28)])
    q.dirt(.40 * step(q.z, 640, 470) * q["trousers"])
    q.finish()


def boots():
    q = Worn("boots")
    m = q["boots"]
    turn = np.arctan2(q.y - 14, q.x - 171) * 80
    q.leather(m, C["boots"], wear=1.3, rough=.72)
    low = q.z - line(q.y, S["CUT_CU"][:5])                                   # quota sopra l'orlo del risvolto
    shaft = m * step(low, -.5, -2)
    q.tone(shaft, 1 - .28 * step(low, -34, -2))                              # ombra del risvolto
    q.stitch(np.abs(q.x - 171) - 8, q.z, shaft * step(q.y, 60, 70) * step(q.z, 40, 52), 8, 4.5, 2.)
    q.seam(q.x - 171, shaft * step(q.y, 60, 70) * step(q.z, 40, 52), .6)
    d, s = poly(q.x, q.z, S["TON"])
    q.panel(shaft * step(q.y, 6, 2), d, s, "panel", "rim", 8, 1.4)
    vamp = q.z - line(q.y, [(-120, 70), (-60, 92), (0, 62), (60, 50), (110, 62)])      # cucitura tra tomaia e gambale
    q.seam(vamp, shaft * step(d, 0, -2), .7)
    q.stitch(vamp + 5, turn, shaft * step(d, 0, -2), 7, 4, 2.)
    cuff = m * step(low, -.8, .8)
    q.leather(cuff, C["fold"], wear=1.4, rough=.80)
    high = q.z - line(q.y, [(-300, 437), (-60, 439), (30, 448), (90, 456), (300, 460)])
    q.leather(cuff * step(low, 21, 23) * step(high, -3, -5), C["foldlow"], wear=1.2, rough=.84)      # fascia scura in mezzo al risvolto
    q.leather(cuff * step(low, 14, 12.6), C["rim"], wear=1.6)
    q.seam(low + 1, m, 1., 2.)
    q.seam(low - 13.3, cuff, .5, 1.3)
    q.seam(high, cuff, .7, 1.5)
    q.stitch(low - 18, turn, cuff, 8, 4.5, 2.2)
    q.stitch(high - 6, turn, cuff, 8, 4.5, 2.2)
    q.studs(low - 6.5, turn, cuff, 28, 2.8)
    q.dirt(m * .62 * step(q.z, 130, 20))
    q.leather(m * step(q.z, 6, 4), C["sole"], wear=.35, rough=.92)
    q.seam(q.z - 6, m, .8)
    q.stitch(q.z - 12, np.arctan2(q.y + 60, (q.x - 170) * 2.4) * 95, m * step(q.nor[:, 2], .75, .55), 6, 4, 1.8)
    # punta di ferro col bordo ribattuto
    m = q["toes"]
    q.iron(m)
    d, s = poly(q.x, q.y, S["TOE"])
    q.seam(d - 11, m, .5, 1.4)
    q.tone(m * step(d, 12, 10), 1.16)
    q.studs(d - 5.5, s, m, 24, 2.7)
    q.dirt(m * .40 * step(q.z, 40, 5))
    q.scales("boot_scales", scale_shape("boot_iron"), 27, 24)
    q.strap("boot_straps", 10, "strap", "trim", 2.5, holes=((20, 80, 14),))
    q.buckles("buckles_boots", [(4.5, 24), (4.5, 24)])
    q.finish()


def bracers():
    q = Worn("bracers")
    m = q["gloves"]
    q.leather(m, C["gloves"], wear=1.2, rough=.76, grain=4.2)
    q.leather(m * step(q.nor[:, 2], -.35, -.6) * step(q.x, 742, 752), C["palm"], wear=.8, grain=4.2)
    q.seam(q.nor[:, 2] * 9, m * step(q.x, 760, 775), .3, 1.)                  # cucitura sul fianco delle dita
    d, s = poly(q.x, q.y, S["HP"])
    q.panel(m * step(q.nor[:, 2], .1, .3), d, s, "back", "trim", 6, 1.7, 4, grain=4.2)
    for x, y in ((772, -26), (772, 22), (822, -26), (822, 22)):
        q.dome(np.hypot(q.x - x, q.y - y), 2.2, m * (q.nor[:, 2] > .2))
    q.tone(m * step(q.x, 850, 940), .90)
    # bracciale: fondo quasi nero, tre strati a punta girati verso l'esterno, allacciatura sotto
    m, t = q["bracers"], np.radians(24)
    y, z = q.y - 17, q.z - 1471
    v, w = y * np.cos(t) + z * np.sin(t), -y * np.sin(t) + z * np.cos(t)
    q.leather(m, C["bracer"], wear=1.1, rough=.72, grain=4.2)
    for on in (step(q.x, 586.7, 585.3), step(q.x, 705.3, 706.7)):
        q.leather(m * on, C["trim"], wear=1.6, grain=4.2)
    q.seam(np.abs(q.x - 646) - 60, m, .5, 1.3)
    out = m * step(w, 1, 3)
    for k, tint in ((S["LC"], "lame"), (S["LB"], "lame"), (S["LA"], "yoke")):
        d, s = poly(q.x, v, k)
        q.panel(out, d, s, tint, "rim", 6, 1.6, 4, grain=4.2)
        q.tone(out * step(d, 10, 14) * step(q.x, 560, 700), .94)
    under = m * step(w, -20, -24)
    zig = np.abs(np.mod(q.x, 22) - 11) / 11 * 18 - 9
    lace = np.minimum(np.abs(v - zig), np.abs(v + zig)) * .52
    q.col *= (1 - .7 * under * step(np.abs(v), 4, 2))[:, None]
    q.h -= .8 * under * step(np.abs(v), 4, 2)
    k = under * step(np.abs(v), 11, 10) * step(q.x, 592, 596) * step(q.x, 702, 698) * step(lace, 1.7, 1.1)
    q.col = mix(q.col, C["thread"], .9 * k)
    q.h += .9 * k
    q.dome(np.hypot(np.abs(v) - 11.5, np.mod(q.x, 11) - 5.5), 1.9, under * (np.abs(q.x - 647) < 50))
    q.lined(m, np.stack([q.x * 0, y, z], 1))
    q.finish()


def helmet():
    q = Worn("helmet")
    m = q["hood"]
    r = q.p - np.stack([q.x * 0, q.x * 0 - 35, np.minimum(q.z, 1690)], 1)
    out = m * step((q.low * r).sum(1), -25, -8)
    q.leather(m, C["hood"], wear=1.2, rough=.80, grain=6)
    q.tone(m, 1 + .10 * step(q.z, 1700, 1860) - .10 * step(q.z, 1620, 1500))
    # orlo doppio attorno al viso: la linea del disegno riportata sul cappuccio
    i = np.nonzero((out > .5) & (q.y < -60))[0]
    face = [q.p[i[np.argmin((q.x[i] - x) ** 2 + (q.z[i] - z) ** 2)]] for x, z in S["FACE"]]
    d, s = along(q.p, face)
    q.leather(m * step(d, 21, 19.5), C["trim"], wear=1.3, rough=.76)
    q.leather(m * step(d, 9.5, 8), C["rim"], wear=1.5, rough=.72)
    q.seam(d - 20.5, m, .6, 1.5)
    q.seam(d - 9, m, .4, 1.2)
    q.stitch(d - 15, s, out, 7, 4, 2.2)
    q.stitch(d - 25.5, s, out, 7, 4, 2.2)
    # orlo della mantellina, davanti e dietro
    for k, on in ((S["HF"], step(q.y, -30, -40)), (S["HB"], step(q.y, -40, -30))):
        d, s = lane(q.x, q.z, k)
        d = np.abs(d)
        q.leather(out * on * step(d, 12, 10.5), C["trim"], wear=1.5)
        q.seam(d - 11.5, out * on, .5, 1.3)
        q.stitch(d - 16, s, out * on, 8, 4.5, 2.2)
    d, s = poly(q.y, q.z, [(-190, 1960), (160, 1960), (160, 1440), (40, 1440), (40, 1700), (-80, 1780), (-190, 1797)])
    mid = out * step(d, -1, 1)
    q.leather(mid * step(np.abs(q.x), 8.4, 7), C["trim"], wear=1.5)
    q.seam(np.abs(q.x) - 8, mid, .6, 1.5)
    q.lined(m * step(along(q.p, face)[0], 12, 15), r)
    # lacci di canapa ritorta, placchette, fermaglio
    m = q["laces"]
    twist = np.sin((q.u + q.v * 1.4) * 2 * np.pi / 4.2)
    q.col = mix(q.col, C["lace"] * (1 + .16 * twist + .12 * noise(q.p, 4, 90))[:, None], m)
    q.h += m * .35 * twist
    q.rough += (.9 - q.rough) * m
    m = q["hood_iron"]
    q.iron(m)
    d = poly(q.u, q.v, next(x for x in LOW if x["piece"] == "hood_iron")["shape"])[0]
    q.col = mix(q.col, C["scale_hi"], m * .6 * step(d, 3, .8))
    q.tone(m * step(q.w, .3, .6), .55)
    q.h += m * (1.4 * step(d, 0, 9) + .25 * noise(q.p, 9, 91))
    q.dome(np.hypot(q.u - 3, q.v - 24), 3., m)
    m = q["brooch"]
    q.iron(m, "steel", .6, .48)
    q.h += m * 1.4 * np.sqrt(np.clip(1 - (q.v / 5) ** 2, 0, 1))
    q.finish()


if __name__ == "__main__":
    jobs = [Process(target=globals()[name]) for name in [a for a in sys.argv[1:] if a != "--bozza"] or ITEMS]
    for job in jobs:
        job.start()
    for job in jobs:
        job.join()
    sys.exit(any(job.exitcode for job in jobs))
