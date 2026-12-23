"""5) materiali del cacciatore dipinti sulle mappe della scultura (maps_<capo>.npz di bake.py): cuoio, lana, toppe, orli e cuciture.
Escono in WORK/tex/ colore, ORM e normal map di ogni capo. Outfit nuovo: copia questo file e cambia TINT e le zone.
Le misure delle zone sono in mm sulla scultura in T-pose: x di lato, y in avanti verso il meno, z altezza da terra.
Uso, dalla radice del progetto: python tools/wear_3dbuilds/paint_hunter.py [--bozza] [capo …]   (--bozza: un quarto dei pixel, per provare i colori in un minuto)"""
import os, sys
from multiprocessing import Process
import numpy as np
from PIL import Image

WORK = "art/blender/items/wear/hunter"
SIZE = {"coat": 1024, "trousers": 512, "boots": 512, "bracers": 512}
TINT = dict(coat="#8a6845", yoke="#74543c", trim="#4f3a2a", sleeve="#686044", trousers="#766148", patch="#5a4331", boots="#614733",
            fold="#7f6448", sole="#2f2620", gloves="#694a34", palm="#533b2a", thread="#b89c74", tan="#b8946a", dirt="#4d4236", oil="#4a3324")
C = {k: np.array([int(v[i:i + 2], 16) for i in (1, 3, 5)], np.float32) / 255 for k, v in TINT.items()}

rng = np.random.default_rng(11)
GRAD = rng.normal(size=(512, 3)).astype(np.float32)
GRAD /= np.linalg.norm(GRAD, axis=1, keepdims=True)
PERM = rng.permutation(512)
JIT = rng.random((512, 3)).astype(np.float32)


def hashed(i, a, b, c):
    return PERM[(PERM[(PERM[(i[:, 0] + a) & 511] + i[:, 1] + b) & 511] + i[:, 2] + c) & 511]


def noise(p, scale, seed=0):
    """macchie morbide senza cuciture: si leggono dalla posizione nello spazio (mm), circa -1..1"""
    q = p / scale + seed * 17.31
    i = np.floor(q).astype(np.int32)
    f = (q - i).astype(np.float32)
    u = f * f * f * (f * (f * 6 - 15) + 10)
    out = np.zeros(len(p), np.float32)
    for a in (0, 1):
        for b in (0, 1):
            for c in (0, 1):
                w = (u[:, 0] if a else 1 - u[:, 0]) * (u[:, 1] if b else 1 - u[:, 1]) * (u[:, 2] if c else 1 - u[:, 2])
                out += w * (GRAD[hashed(i, a, b, c)] * (f - np.array((a, b, c), np.float32))).sum(1)
    return out * 1.7


def fbm(p, scale, octaves=3, seed=0):
    return sum(noise(p, scale / 2 ** o, seed + o) * .5 ** o for o in range(octaves)) / 1.5


def cells(p, scale):
    """grana del cuoio: 0 sui solchi tra una cella e l'altra, 1 al centro"""
    q = p / scale
    i = np.floor(q).astype(np.int32)
    f = (q - i).astype(np.float32)
    d1 = np.full(len(p), 9., np.float32)
    d2 = d1.copy()
    for a in (-1, 0, 1):
        for b in (-1, 0, 1):
            for c in (-1, 0, 1):
                d = np.linalg.norm(np.array((a, b, c), np.float32) + JIT[hashed(i, a, b, c)] - f, axis=1)
                d2 = np.minimum(np.maximum(d, d1), d2)
                d1 = np.minimum(d, d1)
    return np.clip((d2 - d1) / .35, 0, 1)


def step(x, a, b):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def mix(a, b, m):
    return a + (b - a) * m[:, None]


DRAFT = "--bozza" in sys.argv


def maps(path):
    """mappe di un capo; in bozza un pixel ogni quattro"""
    m = np.load(path)
    if not DRAFT:
        return m
    n, idx = int(m["n"]), m["idx"]
    y, x = idx // n, idx % n
    keep = (y % 2 == 0) & (x % 2 == 0)
    d = {k: m[k][keep] if m[k].shape[:1] == idx.shape else m[k] for k in m.files}
    return d | dict(idx=(y[keep] // 2) * (n // 2) + x[keep] // 2, n=n // 2, mm=m["mm"] * 2)


class Piece:
    """un capo: mappe della scultura, colore (sRGB), rugosità, metallo e altezza in mm che i materiali riempiono"""
    work, size, shade = WORK, SIZE, (.45, .55, 1.3)   # shade: quanto l'ombra di contatto scurisce anche il colore

    def __init__(self, name):
        m = maps(f"{self.work}/maps_{name}.npz")
        self.name, self.n, self.idx, self.part = name, int(m["n"]), m["idx"], m["part"]
        self.mm = m["mm"][self.part].astype(np.float32) if m["mm"].ndim else float(m["mm"])   # in un outfit ogni pezzo ha la sua densità
        self.p, self.nor, self.ts, self.ao = m["pos"], m["nor"], m["ts"], m["ao"]
        self.fine, self.wide = m["cur"].T
        if "rim" in m:
            self.rim, self.arc = m["rim"].T
        self.x, self.y, self.z = self.p.T
        self.col = np.zeros((len(self.p), 3), np.float32)
        self.rough = np.full(len(self.p), .9, np.float32)
        self.h = np.zeros(len(self.p), np.float32)
        self.metal = np.zeros(len(self.p), np.float32)
        wide = self.wide - np.median(self.wide)
        self.edge = np.clip(self.fine - .30, 0, .6) / .6 * .7 + np.clip(wide - 1.2, 0, 4) / 4 * .5
        self.deep = np.clip(-self.fine - .08, 0, .5) / .5 * .7 + np.clip(-wide - .8, 0, 3) / 3 * .5

    def leather(self, m, tint, wear=1., rough=.74, grain=5.5):
        """cuoio: tono a macchie larghe, unto scuro, grana, spigoli consumati verso il chiaro, pieghe scure"""
        i = np.nonzero(m > .004)[0]
        p = self.p[i]
        big, mid, tiny = fbm(p, 130, 3, 1), fbm(p, 34, 3, 2), noise(p, 7, 3)
        g = cells(p + noise(p, 18, 4)[:, None] * 3, grain)
        crease = cells(p * np.array((1, 1, .6), np.float32) + noise(p, 30, 5)[:, None] * 9, grain * 4.2)   # rughe larghe del cuoio portato
        crease = 1 - (1 - crease) * step(fbm(p, 70, 2, 7), -.25, .35)
        c = tint * (1 + .13 * big + .08 * mid + .03 * tiny)[:, None]
        c = mix(c, C["oil"], .30 * step(fbm(p, 95, 3, 6), .15, .7))
        worn = np.clip(self.edge[i] * (.75 + .9 * mid) * wear, 0, 1)
        c = mix(c, C["tan"], .55 * worn)
        scratch = step(np.abs(noise(p * np.array((1, 1, .22), np.float32), 9, 8)), .035, 0) * step(noise(p, 46, 9), .15, .5)
        c = mix(c, C["tan"], .22 * scratch * wear)
        c *= (1 - .06 * (1 - g) - .13 * (1 - crease))[:, None]
        r = rough + .08 * big - .10 * worn + .06 * (1 - g)
        self.put(i, m[i], c, r, .13 * g + .28 * crease + .10 * mid - .10 * scratch)

    def wool(self, m, tint, s, t, period=6., rough=.95):
        """lana: spina diagonale larga, fili di tono diverso, pieghe morbide"""
        i = np.nonzero(m > .004)[0]
        p, a, b = self.p[i], s[i], t[i]
        big, mid = fbm(p, 120, 3, 21), fbm(p, 22, 3, 22)
        wob = noise(p, 40, 23) * 1.2
        twill = np.sin((a + b + wob) * 2 * np.pi / period)
        thread = noise(np.stack([a / 2.2, b / 14, a * 0], 1), 1, 24) * .6 + noise(np.stack([a / 14, b / 2.2, a * 0 + 5], 1), 1, 25) * .6
        c = tint * (1 + .10 * big + .08 * mid + .045 * twill + .10 * thread)[:, None]
        c = mix(c, c.mean(1, keepdims=True) * np.array((1.04, 1., .93), np.float32), .35 * step(fbm(p, 60, 2, 26), .1, .6))
        c = c * (1 + .16 * np.clip(self.edge[i], 0, 1))[:, None]
        self.put(i, m[i], c, rough, .16 * twill + .16 * thread + .12 * mid)

    def put(self, i, m, c, r, h):
        self.col[i] = mix(self.col[i], c, m)
        self.rough[i] += (r - self.rough[i]) * m
        self.h[i] += (h - self.h[i]) * m

    def stitch(self, d, s, on=1., dash=7., gap=4., wide=1.9):
        """cucitura dove d (mm) passa per zero: filo a tratti che sporge, solco nel panno"""
        a = np.abs(d)
        w = (a < 7) * on
        u = np.mod(s, dash + gap)
        run = step(u, 0, 1.2) * step(u, dash, dash - 1.2)
        thread = step(a, wide * .5 + .5, wide * .5 - .4) * run * w
        groove = np.exp(-(a / 2.6) ** 2) * w
        self.col *= (1 - .30 * groove * (1 - thread))[:, None]
        self.col = mix(self.col, C["thread"] * (.92 + .16 * noise(self.p, 5, 30))[:, None], .85 * thread)
        self.rough += (.9 - self.rough) * thread
        self.h += -.45 * groove + .75 * thread

    def seam(self, d, on=1., depth=.7, wide=1.6):
        """bordo di un pezzo sovrapposto: riga scura"""
        g = np.exp(-(d / wide) ** 2) * on
        self.col *= (1 - .45 * g)[:, None]
        self.h -= depth * g

    def dirt(self, m, tint="dirt"):
        k = np.clip(m * (.75 + .9 * fbm(self.p, 48, 3, 40)), 0, 1)
        self.col = mix(self.col, C[tint], k)
        self.rough += (.95 - self.rough) * k

    def finish(self):
        self.col *= (1 - .38 * np.clip(self.deep, 0, 1))[:, None]
        self.col *= (self.shade[0] + self.shade[1] * np.clip(self.ao, 0, 1) ** self.shade[2])[:, None]
        n, k, out = self.n, self.size[self.name], self.work + "/tex"

        def full(a):   # dai pixel del capo all'immagine intera
            f = np.zeros((n * n,) + a.shape[1:], np.float32)
            f[self.idx] = a
            return f.reshape((n, n) + a.shape[1:])

        ok = full(np.ones(len(self.p), np.float32))
        h = full(self.h)
        gx, gy = np.zeros_like(h), np.zeros_like(h)
        mx, my = ok[:, 2:] * ok[:, :-2], ok[2:] * ok[:-2]
        mm = full(self.mm).clip(.1) if np.ndim(self.mm) else np.full_like(h, self.mm)
        gx[:, 1:-1] = (h[:, 2:] - h[:, :-2]) * mx / (2 * mm[:, 1:-1])
        gy[1:-1] = (h[2:] - h[:-2]) * my / (2 * mm[1:-1])
        t = full(self.ts)
        nz = np.maximum(t[..., 2], .2)
        nrm = np.stack([t[..., 0] / nz - gx, t[..., 1] / nz - gy, np.ones_like(h)], 2)
        nrm /= np.linalg.norm(nrm, axis=2, keepdims=True)
        orm = np.stack([full(np.clip(self.ao, 0, 1)), full(np.clip(self.rough, .35, 1)), full(np.clip(self.metal, 0, 1))], 2)
        os.makedirs(out, exist_ok=True)
        for what, a in ("color", full(self.col)), ("orm", orm), ("normal", nrm):
            a = shrink(a * ok[..., None], ok, n // k * (2 if what == "orm" else 1))   # la ORM basta alla metà
            if what == "normal":
                a = a / np.linalg.norm(a, axis=2, keepdims=True).clip(1e-6) * .5 + .5
            im = Image.fromarray((np.clip(a, 0, 1)[::-1] * 255 + .5).astype(np.uint8))
            im.save(f"{out}/{self.name}_{what}.{'png' if what == 'normal' else 'jpg'}", quality=93)
        fg = self.col[self.ao > .6]
        print("PAINT %s: %d px, colore medio #%02x%02x%02x, rugosità %.2f" % (self.name, k, *(fg.mean(0) * 255).astype(int), self.rough.mean()))


def shrink(a, ok, f):
    """rimpicciolisce contando solo i pixel del capo, poi allarga il colore oltre il bordo delle isole (margine per le mipmap)"""
    n = len(a) // f
    a = a.reshape(n, f, n, f, -1).sum((1, 3))
    w = ok.reshape(n, f, n, f).sum((1, 3))
    known = w > 0
    a[known] /= w[known][:, None]
    for _ in range(24):
        acc, cnt = np.zeros_like(a), np.zeros(known.shape, np.float32)
        for ax, by in ((0, 1), (0, -1), (1, 1), (1, -1)):
            k = np.roll(known, by, ax)
            acc += np.roll(a, by, ax) * k[..., None]
            cnt += k
        new = ~known & (cnt > 0)
        a[new] = acc[new] / cnt[new][:, None]
        known |= new
    a[~known] = a[w > 0].mean(0)
    return a


def line(v, pts):
    return np.interp(v, [a for a, _ in pts], [b for _, b in pts])


def poly(x, z, pts):
    """distanza con segno dal bordo di un poligono (dentro > 0) e posizione lungo il giro, in mm"""
    best, at, inside, go = np.full(len(x), 1e9, np.float32), np.zeros(len(x), np.float32), np.zeros(len(x), bool), 0.
    for (x0, z0), (x1, z1) in zip(pts, pts[1:] + pts[:1]):
        l = np.hypot(x1 - x0, z1 - z0)
        t = np.clip(((x - x0) * (x1 - x0) + (z - z0) * (z1 - z0)) / l ** 2, 0, 1)
        d = np.hypot(x - x0 - t * (x1 - x0), z - z0 - t * (z1 - z0))
        m = d < best
        best[m], at[m] = d[m], (go + t * l)[m]
        inside ^= ((z0 > z) != (z1 > z)) & (x < (x1 - x0) * (z - z0) / (z1 - z0 + 1e-9) + x0)
        go += l
    return np.where(inside, best, -best), at


def coat():
    q = Piece("coat")
    body = (q.part == 0).astype(np.float32)
    front = step(q.y, -40, -60)
    yoke = q.z - line(np.abs(q.x), [(0, 1424), (120, 1436), (262, 1452)])
    close = q.x - line(q.z, [(742, -104), (900, -88), (1040, -74), (1120, -68), (1200, -74), (1300, -78), (1410, -62), (1500, -22), (1572, 24)])
    q.leather(body, C["coat"])
    q.leather(body * step(yoke, -.8, .8), C["yoke"], wear=1.15)
    q.seam(yoke + 1, body * step(q.rim, 6, 12))
    strap = front * step(np.abs(close), 17.6, 16) * step(q.z, 1580, 1572) * body
    q.leather(strap, C["trim"], wear=1.3)
    q.seam(np.abs(close) - 18, front * body * step(q.z, 1580, 1572))
    wide = np.where(q.z < 795, 29, 23)
    q.leather(body * step(q.rim, wide + .8, wide - .8), C["trim"], wear=1.3)
    q.seam(q.rim - wide - 1, body, .5)
    free = body * step(q.rim, wide + 2, wide + 5)
    for off in (8, 14):
        q.stitch(yoke - off, q.x, free * (1 - strap))
    for off in (-12.5, 12.5):
        q.stitch(close - off, q.z, front * free * step(q.z, 1575, 1565))
    q.stitch(q.rim - 19, q.arc, body)
    q.dirt(body * .5 * step(q.z, 900, 742))
    q.dirt(body * .30 * step(q.z, 1540, 1590), "oil")
    # maniche
    a = np.arctan2(q.z - line(q.x, [(190, 1455), (300, 1483), (430, 1480), (716, 1468)]), q.y - 12)
    q.wool(1 - body, C["sleeve"], q.x, a * 62, 6.5)
    q.finish()


def trousers():
    q = Piece("trousers")
    a = np.arctan2(q.y - line(q.z, [(98, 24), (470, 2), (600, -41), (965, -38)]), q.x - line(q.z, [(98, 171), (470, 168), (600, 140), (965, 86)]))
    q.wool(np.ones(len(q.p), np.float32), C["trousers"], q.z, a * 85, 9.)
    d, s = poly(q.x, q.z, [(106, 690), (176, 690), (212, 640), (208, 540), (192, 512), (122, 512), (102, 540), (96, 640)])
    front = step(q.y, line(q.z, [(500, -20), (690, -55)]) + 4, line(q.z, [(500, -20), (690, -55)]) - 4)
    q.leather(front * step(d, -1, 1), C["patch"], wear=1.4, rough=.8)
    q.seam(d + 1, front)
    q.stitch(d - 8, s, front, 9, 5, 2.6)
    belt = q.rim < 24
    q.col[belt] *= .82
    q.stitch(q.rim - 21, q.arc, 1., 9, 5, 2.4)
    q.dirt(.45 * step(q.z, 620, 470))
    q.finish()


def boots():
    q = Piece("boots")
    one = np.ones(len(q.p), np.float32)
    turn = np.arctan2(q.y - 12, q.x - 168) * 78
    q.leather(one, C["boots"], wear=1.2, rough=.72)
    fold = q.z - line(q.x, [(60, 412), (130, 408), (166, 384), (204, 408), (280, 412)])
    q.leather(step(fold, -.8, .8), C["fold"], wear=.8, rough=.88)
    q.seam(fold + 1, one)
    q.stitch(fold - 9, turn, step(q.rim, 14, 20))
    q.stitch(q.rim - 18, q.arc)
    back = np.abs(q.x - 171)
    q.stitch(back - 9, q.z, step(q.y, 40, 50) * step(q.z, 60, 75) * step(fold, -2, -6))
    q.dirt(.60 * step(q.z, 130, 25))
    q.leather(step(q.z, 5.5, 3.5), C["sole"], wear=.35, rough=.92)
    q.seam(q.z - 5.5, one)
    q.stitch(q.z - 12, np.arctan2(q.y + 60, (q.x - 170) * 2.4) * 95, step(q.nor[:, 2], .75, .55), 6, 4, 1.8)
    q.finish()


def bracers():
    q = Piece("bracers")
    q.leather(np.ones(len(q.p), np.float32), C["gloves"], wear=1.2, grain=4.2)
    q.leather(step(q.nor[:, 2], -.35, -.6) * step(q.x, 742, 752), C["palm"], wear=.8, grain=4.2)
    wide = 27
    q.leather(step(q.rim, wide + .8, wide - .8), C["trim"], wear=1.3)
    q.seam(q.rim - wide - 1, depth=.5)
    q.stitch(q.rim - 18, q.arc, 1., 6, 3.5, 1.6)
    q.dirt(.35 * step(q.x, 850, 950), "oil")
    q.finish()


if __name__ == "__main__":
    jobs = [Process(target=globals()[name]) for name in [a for a in sys.argv[1:] if a != "--bozza"] or SIZE]
    for job in jobs:
        job.start()
    for job in jobs:
        job.join()
    sys.exit(any(job.exitcode for job in jobs))
