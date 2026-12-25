"""Capelli e barbe da script, calcolati sulla testa del corpo: un fondo sottile e scuro, sopra ciocche a punta (docs/character.md).

    blender.exe --background <corpo.blend> --python tools/blender/hair_styles.py -- <cartella> --only hair_short,beard_boxed --version v04
        [--full char_body_base_male_v10]                          su quale testa
        [--stubble <maschera.npy>]                                ombra dei peli nella pelle, per skin_body.py --stubble
        [--shot <foglio.png> --atlas <cartella della texture>]    solo un foglio di sei viste, senza esportare (~7 s)

Ogni pezzo è fatto di fogli (`Sheet`): una griglia di linee che seguono il pelo dalla radice alla punta e che cominciano e finiscono
proprio sul bordo (attaccatura, linea della guancia), quindi il bordo non è mai a scalini. Il fondo del foglio sfuma pelo per
pelo (alfa dei vertici × alfa della texture), le ciocche ci si appoggiano sopra, quelle davanti sopra le altre.
Una texture sola per tutti (tools/hair_atlas.py), tinta da CharacterAppearance.hair_color; la luce di ogni ciocca, il buio sotto e le
radici stanno nei colori dei vertici. Le misure sono scritte sulla testa v10 e si riportano da sole su una testa un po' diversa (`Head`).
Righe: HAIR …
"""
import argparse
import math
import os
import sys

import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree

SHELL_V, LOCK_V = (1.0, 1 - 204 / 512), (1 - 212 / 512, 0.0)       # radice e punta nella texture
LOCKS, TILE = 10, .190                                             # ciocche nella texture; metri coperti da un giro del fondo


def smooth(x, a, b):
    t = np.clip((np.asarray(x, float) - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def unit(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)


def keys(points):
    return np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(np.array(points, float), axis=0), axis=1))])


def curve(points, n, k=None):
    """n punti su una curva morbida che passa per i punti dati (Catmull-Rom sulla distanza, o sui passi k di un'altra curva)."""
    p = np.array(points, float)
    k = keys(p) if k is None else k
    t = np.linspace(0, k[-1], n)
    d = np.gradient(p, k, axis=0) if len(p) > 2 else np.repeat((p[1:] - p[:1]) / k[-1], 2, 0)
    i = np.clip(np.searchsorted(k, t, "right") - 1, 0, len(k) - 2)
    h = (k[i + 1] - k[i])[:, None]
    x = ((t - k[i]) / h[:, 0])[:, None]
    return ((2 * x ** 3 - 3 * x ** 2 + 1) * p[i] + (x ** 3 - 2 * x ** 2 + x) * h * d[i] + (3 * x ** 2 - 2 * x ** 3) * p[i + 1]
            + (x ** 3 - x ** 2) * h * d[i + 1])


class Head:
    """Testa del corpo: raggi sulla superficie e passaggio dalle misure della testa v10."""
    REF = dict(nose=-.1606, back=.0654, top=1.8426, side=.0742)

    def __init__(self, obj):
        mw = obj.matrix_world
        g = obj.vertex_groups["B-head"].index
        co = np.array([mw @ v.co for v in obj.data.vertices])
        h = co[np.array([any(e.group == g and e.weight > .5 for e in v.groups) for v in obj.data.vertices])]
        nose, top = h[np.argmin(h[:, 1])], h[:, 2].max()
        side = h[(h[:, 2] > top - .070) & (h[:, 2] < top - .055), 0].max()
        r = self.REF
        self.k = np.array([side / r["side"], (h[:, 1].max() - nose[1]) / (r["back"] - r["nose"])])
        self.nose, self.up = nose[1], top - r["top"]
        self.co = co
        self.tree = BVHTree.FromPolygons([Vector(c) for c in co], [tuple(p.vertices) for p in obj.data.polygons])
        print("HAIR testa: naso %.4f, dietro %.4f, cima %.4f, lato %.4f, scala %s" % (nose[1], h[:, 1].max(), top, side, np.round(self.k, 3)))

    def real(self, x, y, z):
        """Dalle misure v10 a questa testa: larghezza e profondità in scala, altezza spostata con la cima."""
        return np.array([x * self.k[0], self.nose + (y - self.REF["nose"]) * self.k[1], z + self.up])

    def ray(self, start, d, reach=.4):
        loc, nor, _, _ = self.tree.ray_cast(Vector(start), Vector(d), reach)
        return None if loc is None else np.array(loc)

    def side(self, y, z):
        """Punto della pelle visto di lato (y, z), dal fianco destro x > 0."""
        q = self.real(0, y, z)
        return self.ray((.3, q[1], q[2]), (-1, 0, 0))

    def front(self, x, z):
        q = self.real(x, 0, z)
        return self.ray((q[0], -.4, q[2]), (0, 1, 0))

    def below(self, x, y):
        q = self.real(x, y, 1.6)
        return self.ray((q[0], q[1], 1.555), (0, 0, 1))

    def out(self, center, d):
        """Dal centro della testa verso fuori: la prima pelle è il cranio, non l'orecchio."""
        return self.ray(center, d, .3)

    def skin(self, p):
        """Punti e normali della pelle più vicini a p (…, 3)."""
        flat = p.reshape(-1, 3)
        hits = [self.tree.find_nearest(Vector(q)) for q in flat]
        return np.array([h[0] for h in hits]).reshape(p.shape), np.array([h[1] for h in hits]).reshape(p.shape)


def soften(f, times, ends=True):
    """Media coi vicini lungo le due direzioni della griglia; i bordi restano se `ends`."""
    for _ in range(times):
        for ax in (0, 1):
            g = np.moveaxis(f, ax, 0).copy()
            g[1:-1] = .25 * g[:-2] + .5 * g[1:-1] + .25 * g[2:]
            if not ends:
                g[0], g[-1] = .5 * (g[0] + g[1]), .5 * (g[-1] + g[-2])
            f = np.moveaxis(g, 0, ax)
    return f


class Mesh:
    def __init__(self):
        self.v, self.n, self.uv, self.c, self.f = [], [], [], [], []
        self.hang = None                                           # (z in basso, z in alto, quanto resta della testa in basso)
        self.ring = 0                                              # facce dell'anello, le ultime: materiale loro

    def grid(self, p, n, uv, c, keep=None):
        """Griglia (i, j, …) di vertici in quadrati; `keep` (i, j) toglie quelli vuoti."""
        a, b = p.shape[:2]
        base = len(self.v)
        self.v += list(p.reshape(-1, 3))
        self.n += list(unit(n).reshape(-1, 3))
        self.uv += list(uv.reshape(-1, 2))
        self.c += list(c.reshape(-1, 4))
        for i in range(a - 1):
            for j in range(b - 1):
                if keep is None or keep[i, j]:
                    f = (base + i * b + j, base + (i + 1) * b + j, base + (i + 1) * b + j + 1, base + i * b + j + 1)
                    v = [self.v[k] for k in f]
                    m = np.cross(v[2] - v[0], v[3] - v[1])
                    self.f.append(f if m @ sum(self.n[k] for k in f) > 0 else f[::-1])

    def triangles(self):
        return sum(len(f) - 2 for f in self.f)


class Sheet:
    """Foglio di pelo: p (nu, ns, 3) la pelle, n le normali morbide, high lo spessore. u 0…1 di traverso, s 0…1 lungo il pelo."""

    def __init__(self, p, n, high):
        self.skin, self.n = p, unit(n)
        self.p = p + self.n * high[..., None]
        d = np.linalg.norm(np.diff(self.p, axis=0), axis=2).mean(1).sum()
        self.wide = d                                              # larghezza media in metri
        self.long = np.linalg.norm(np.diff(self.p, axis=1), axis=2).sum(1).mean()

    def at(self, f, u, s):
        """Valore di f in (u, s); oltre le punte (s > 1) continua dritto."""
        over = max(0., s - 1)
        i, j = np.clip(u, 0, 1) * (f.shape[0] - 1.001), np.clip(s, 0, 1) * (f.shape[1] - 1.001)
        a, b = int(i), int(j)
        x, y = i - a, j - b
        v = f[a, b] * (1 - x) * (1 - y) + f[a + 1, b] * x * (1 - y) + f[a, b + 1] * (1 - x) * y + f[a + 1, b + 1] * x * y
        if over and f is self.p:
            v = v + (f[a, -1] - f[a, -4]) / 3 * (f.shape[1] - 1) * over
        return v

    def shell(self, m, us, ss, alpha, tone, sink=.0, turns=None):
        """Il fondo: alpha(u, s) e tone(u, s) per vertice; `turns` quanti giri di texture di traverso."""
        us, ss = np.array(us, float), np.array(ss, float)
        pick = lambda f: np.array([[self.at(f, u, s) for s in ss] for u in us])
        U, V = np.meshgrid(us, ss, indexing="ij")
        n = pick(self.n)
        turns = turns or self.wide / TILE
        uv = np.stack([U * turns, SHELL_V[0] + (SHELL_V[1] - SHELL_V[0]) * (.01 + .98 * V)], -1)
        al = np.vectorize(alpha)(U, V)
        c = np.concatenate([np.repeat(np.vectorize(tone)(U, V)[..., None], 3, -1), al[..., None]], -1)
        full = np.maximum(np.maximum(al[:-1, :-1], al[1:, :-1]), np.maximum(al[:-1, 1:], al[1:, 1:]))
        m.grid(pick(self.p) - unit(n) * sink, n, uv, c, full > .505)

    def lock(self, m, rng, u, s0, s1, width, lift, kind=None, du=0., tone=1., turn=0., drop=0., wave=0., segs=4, root=.62, arch=0.):
        """Ciocca appoggiata: parte da (u, s0), arriva a s1; `lift` = altezze sopra il foglio (radice, mezzo, punta)."""
        t = np.linspace(0, 1, segs + 1)
        ph = rng.uniform(0, 6.28)
        path, nor = [], []
        for x in t:
            uu = u + du * x + wave / self.wide * math.sin(ph + 4.2 * x) * x
            n = unit(self.at(self.n, uu, s0 + (s1 - s0) * x))
            path.append(self.at(self.p, uu, s0 + (s1 - s0) * x) + n * np.interp(x, [0, .45, 1], lift) - np.array([0, 0, drop * x * x]))
            nor.append(n)
        strip(m, rng, np.array(path), np.array(nor), width, kind, tone, turn, root, arch)


def strip(m, rng, path, nor, width, kind=None, tone=1., turn=0., root=.62, arch=0., long=False):
    """Striscia lungo `path` con una ciocca della texture; `turn` la gira attorno al suo asse, `arch` la incurva di traverso."""
    kind = int(rng.integers(LOCKS - 1)) if kind is None else kind
    flip = rng.random() < .5
    t = np.linspace(0, 1, len(path))
    tang = unit(np.gradient(path, axis=0))
    n = unit(nor - (nor * tang).sum(1, keepdims=True) * tang)
    side = np.cross(tang, n)
    w = side * math.cos(turn) + n * math.sin(turn)
    xs = (-1, 0, 1) if arch else (-1, 1)
    p = np.stack([path + w * (x * width / 2) + n * (arch * width * (1 - x * x)) for x in xs], 0)
    nn = np.stack([nor + side * x * .45 for x in xs], 0)
    u = np.array([(kind + .5 + (-x if flip else x) * .485) / LOCKS for x in xs])
    v = np.interp(t, [0, .10, .72, 1], [.04, .12, .46, 1]) if long else t   # lunghe: si assottigliano solo in fondo
    uv = np.stack([np.repeat(u[:, None], len(t), 1), np.repeat((LOCK_V[0] + (LOCK_V[1] - LOCK_V[0]) * v)[None], len(xs), 0)], -1)
    light = tone * np.interp(t, [0, .30, 1], [root, 1, 1.04])
    warm = rng.uniform(-.03, .05)
    c = np.stack([light * (1 + warm), light, light * (1 - warm), np.ones_like(t)], -1)
    m.grid(p, nn, uv, np.repeat(np.clip(c, 0, 1)[None], len(xs), 0))


# --- capelli --------------------------------------------------------------------------------------------------------

def skull(head, a, b, off=0.):
    """Punto del cranio in direzione (a di lato, b dal davanti alla nuca), in radianti; `off` metri più fuori."""
    c = head.real(0, -.030, 1.690)
    d = np.array([math.sin(a), -math.cos(a) * math.cos(b), math.cos(a) * math.sin(b)])
    hit = head.out(c, d)
    return (c + d * .08 if hit is None else hit) + d * off


# Angoli attorno al centro della testa: b nel piano di mezzo (0 davanti, 90 in alto, 180 dietro), a verso il lato. Attaccatura e nuca
# danno b lungo la fronte (u = 0 in mezzo, 1 alla tempia), SIDE dà a del bordo sopra l'orecchio andando indietro.
FRONT = lambda u: np.interp(u, [0, .16, .34, .48, .60, .76, .90, 1], [46.5, 47.5, 52.5, 57.5, 57.5, 50.5, 44, 40])
BACK = lambda u: np.interp(u, [0, .5, 1], [216, 214, 206])
SIDE = lambda s: np.interp(s, [0, .12, .20, .32, .45, .60, .72, .86, 1], [53, 53, 54, 57.5, 61, 63.5, 63, 56, 44])


def scalp(head, high):
    """Foglio dei capelli corti, dall'attaccatura alla nuca."""
    U, V = np.linspace(-1, 1, 65), np.linspace(0, 1, 61)
    p = np.array([[skull(head, math.radians(u * SIDE(s)), math.radians(FRONT(abs(u)) * (1 - s) + BACK(abs(u)) * s)) for s in V] for u in U])
    p = soften(p, 2, False)
    n = soften(head.skin(p)[1], 14, False)
    return Sheet(p, n, np.array([[high(u, s) for s in V] for u in U]))


def edge(u, s, sheet, front=1., back=1., side=1.):
    """Distanza in metri dal bordo del foglio (u −1…1)."""
    return min(s * sheet.long * front, (1 - s) * sheet.long * back, (1 - abs(u)) * sheet.wide / 2 * side)


def scalp_shell(sheet, m, fade=.012, steps=19, ends=(1., 1., 1.), ss=None):
    d = lambda u, s: edge(u * 2 - 1, s, sheet, *ends) + .0014 * math.sin(u * 41 + 1) + .0010 * math.sin(u * 97 + s * 30)
    sheet.shell(m, np.linspace(0, 1, steps), ss or [0, .035, .08, .16, .26, .37, .48, .59, .70, .80, .89, .95, 1],
                lambda u, s: np.clip(.56 + d(u, s) / fade * .30, .3, 1), lambda u, s: 1 - .38 * smooth(d(u, s), .004, .022))


def make_short(head, rng):
    """Corti all'indietro: più lunghi sopra, accorciati ai lati e sulla nuca."""
    m = Mesh()
    top = lambda s: np.interp(s, [0, .04, .12, .26, .45, .65, .85, 1], [.001, .006, .0125, .0145, .012, .009, .005, .002])
    sheet = scalp(head, lambda u, s: top(s) * np.interp(abs(u), [0, .35, .62, .82, 1], [1, .95, .62, .36, .12]) + .0008)
    scalp_shell(sheet, m)
    rows = [(.80, 11, .23), (.69, 12, .25), (.57, 12, .27), (.45, 12, .29), (.33, 12, .30), (.22, 12, .31), (.12, 12, .31), (.045, 13, .31), (.0, 13, .27)]
    for r, (s0, count, length) in enumerate(rows):
        for i in range(count):
            u = (i + .5 + .5 * (r % 2) - .25 + rng.uniform(-.28, .28)) / count
            x = abs(u * 2 - 1)
            if not .015 < u < .985:
                continue
            flat = smooth(x, .45, .85)
            s = max(0., s0 + rng.uniform(-.025, .025))
            end = min(1.05 + .03 * rng.random(), s + length * rng.uniform(.85, 1.2) * (1 - .25 * flat))
            up = (.0027 - .0014 * flat) * rng.uniform(.7, 1.35)
            sheet.lock(m, rng, u, s, end, rng.uniform(.0165, .0235) * (1 - .25 * flat), (-.0012 if s > .02 else .0002, up, up * rng.uniform(-.1, .35)),
                       du=rng.uniform(-.030, .030), tone=rng.uniform(.80, 1.0), turn=rng.uniform(-.10, .10) * (1 - flat),
                       wave=.0035 * (1 - flat), segs=4 if s0 < .6 else 3, root=.60 if s0 > .02 else .85)
    return m, [sheet]


# --- barba ----------------------------------------------------------------------------------------------------------

def beard_sheet(head, lines, high, down=None, nu=81, ns=41):
    """Foglio della barba da linee di pelo date per il lato destro (x > 0), dal mento all'orecchio; il sinistro è lo specchio."""
    right = [curve(l, 9) for l in lines]
    left = [l * np.array([-1, 1, 1]) for l in right[:0:-1]]
    ctrl = np.array(left + right)                                  # (linee, 9, 3) da orecchio a orecchio
    p = np.stack([curve(ctrl[:, k], nu) for k in range(9)], 1)
    p = np.stack([curve(p[i], ns) for i in range(nu)], 0)
    hit, _ = head.skin(p)
    p = soften(hit, 2)
    n = soften(head.skin(p)[1], 10, False)
    U, V = np.linspace(-1, 1, nu), np.linspace(0, 1, ns)
    s = Sheet(p, n, np.array([[high(abs(u), v) for v in V] for u in U]))
    if down:
        s.p = s.p + np.array([[down(abs(u), v) for v in V] for u in U])
    return s


def jaw_lines(head):
    f, s, b = head.front, head.side, head.below
    return [
        [f(0, 1.6365), f(0, 1.617), b(0, -.126), b(0, -.107)],
        [f(.014, 1.6375), f(.014, 1.616), b(.013, -.123), b(.015, -.105)],
        [f(.029, 1.655), f(.030, 1.627), b(.028, -.114), b(.031, -.099)],
        [s(-.106, 1.668), s(-.105, 1.640), s(-.097, 1.612), b(.042, -.091)],
        [s(-.090, 1.681), s(-.088, 1.650), s(-.081, 1.620), s(-.071, 1.606)],
        [s(-.079, 1.700), s(-.075, 1.664), s(-.066, 1.634), s(-.059, 1.619)],
        [s(-.074, 1.742), s(-.068, 1.695), s(-.059, 1.656), s(-.053, 1.638)],
        [s(-.054, 1.748), s(-.053, 1.702), s(-.052, 1.672), s(-.047, 1.652)]]


def beard_shell(sheet, m, us=None, fade=.009, ss=None, soft=1.):
    d = lambda u, s: min(s * sheet.long, (1 - s) * sheet.long * 1.3, (1 - abs(u * 2 - 1)) * .16 + .0045) + .0012 * math.sin(u * 60 + 2) + .0008 * math.sin(u * 131)
    us = us or [0, .012, .04, .075, .115, .16, *np.linspace(.21, .79, 13), .84, .885, .925, .96, .988, 1]
    sheet.shell(m, us, ss or [0, .06, .14, .28, .45, .62, .80, .92, 1], lambda u, s: np.clip(.56 + d(u, s) / fade * .30, .3, soft),
                lambda u, s: (1 - .36 * smooth(d(u, s), .004, .016)) * (1 - .25 * smooth(s, .75, 1)))


def make_boxed(head, rng):
    """Barba piena e curata, corta sulle guance e più lunga sul mento, coi baffi."""
    m = Mesh()
    chin = lambda u: 1 - smooth(u, .10, .55)
    high = lambda u, s: (.0022 + (.0030 + .0062 * chin(u)) * smooth(s, .04, .42)) * (1 - .75 * smooth(s, .80, 1)) * smooth(s, -.06, .10)
    down = lambda u, s: np.array([0, .001, -.0085]) * chin(u) * smooth(s, .25, .60) * (1 - .55 * smooth(s, .85, 1.0))
    sheet = beard_sheet(head, jaw_lines(head), high, down)
    beard_shell(sheet, m)
    rows = [(.60, 17, .44), (.44, 19, .44), (.28, 19, .44), (.13, 18, .42), (.015, 17, .40)]
    for r, (s0, count, length) in enumerate(rows):
        for i in range(count):
            u = (i + .5 + .5 * (r % 2) - .25 + rng.uniform(-.25, .25)) / count
            if not .02 < u < .98:
                continue
            c = chin(abs(u * 2 - 1))
            s = max(0., s0 + rng.uniform(-.03, .03))
            end = s + length * rng.uniform(.85, 1.15)
            end = min(end, .97 + .10 * c)
            up = (.0016 + .0014 * c) * rng.uniform(.7, 1.3)
            sheet.lock(m, rng, u, s, end, rng.uniform(.0115, .0160), (-.0010 if s > .03 else .0002, up, up * rng.uniform(.5, 1.3) + .0015 * c),
                       du=(.5 - u) * rng.uniform(.0, .06), tone=rng.uniform(.78, 1.0), turn=rng.uniform(-.2, .2), wave=.002, segs=3,
                       drop=.004 * c * rng.random() * (r < 2), root=.62 if s0 > .03 else .85)
    return m, [sheet] + moustache(head, m, rng)


def moustache(head, m, rng, long=1.):
    """Baffi: due falde dalla base del naso verso l'angolo della bocca, un filo sopra il labbro."""
    f = head.front
    top = [f(-.0035, 1.6655), f(.010, 1.6650), f(.021, 1.6600), f(.030, 1.6500), f(.0345, 1.6370)]
    low = [f(-.0035, 1.6528), f(.009, 1.6540), f(.018, 1.6510), f(.025, 1.6440), f(.029, 1.6320)]
    sheets = []
    for side in (1, -1):
        a, b = (curve(np.array(l) * np.array([side, 1, 1]), 33) for l in (top, low))
        p = np.stack([a + (b - a) * k for k in np.linspace(0, 1, 9)], 0)
        n = np.repeat(np.repeat(unit(np.array([side * .25, -1, .10]))[None, None], 9, 0), 33, 1).copy()
        n[..., 0] = side * np.linspace(.05, .75, 33)
        S, U = np.meshgrid(np.linspace(0, 1, 33), np.linspace(0, 1, 9))
        sheet = Sheet(p, n, (.0022 + .0032 * np.sin(np.pi * np.clip(U * .9 + .1, 0, 1))) * (1 - .5 * smooth(S, .6, 1)))
        d = lambda u, s: min(u * .010 + .0015, (1 - u) * .010 + .003, (1 - s) * .038)
        sheet.shell(m, [0, .3, .65, 1], [0, .2, .4, .6, .8, 1], lambda u, s: np.clip(.56 + d(u, s) / .006 * .30, .3, 1), lambda u, s: .72, turns=.10)
        for k in range(8):
            u, s = [.15, .42, .70, .92, .28, .58, .86, .10][k], [0, 0, 0, .02, .22, .26, .30, .34][k]
            sheet.lock(m, rng, u, s, min(1.06, s + rng.uniform(.62, .78) * long), rng.uniform(.0075, .0098), (.0004, .0018, .0010),
                       tone=rng.uniform(.74, .92), turn=rng.uniform(-.15, .15), segs=4, root=.75)
        sheets.append(sheet)
    return sheets


# --- pezzi per code e trecce ----------------------------------------------------------------------------------------

def frame(path, nor, n):
    """Percorso morbido con n punti e la sua terna: avanti, fuori, di lato."""
    c, o = curve(path, n), curve(nor, n, keys(path))
    t = unit(np.gradient(c, axis=0))
    o = unit(o - (o * t).sum(1, keepdims=True) * t)
    return c, t, o, np.cross(t, o)


def tube(m, c, o, b, r, sides, tone, v, wide=1., tall=1., turns=None, arc=(0, 2 * math.pi)):
    """Tubo a sezione ovale attorno ai punti c; tone(i, a) la luce, v(i) dove legge il pelo pettinato; arc = la parte che si vede."""
    a = np.linspace(*arc, sides + 1)
    d = np.cos(a)[:, None, None] * b[None] * wide + np.sin(a)[:, None, None] * o[None] * tall
    nn = np.cos(a)[:, None, None] * b[None] / wide + np.sin(a)[:, None, None] * o[None] / tall
    turns = turns or 2 * math.pi * float(np.mean(r)) / TILE
    uv = np.stack(np.broadcast_arrays((a / (2 * math.pi) * turns)[:, None], np.array([SHELL_V[0] + (SHELL_V[1] - SHELL_V[0]) * v(i) for i in range(len(c))])[None]), -1)
    col = np.array([[[tone(i, x)] * 3 + [1.] for i in range(len(c))] for x in a])
    m.grid(c[None] + d * np.asarray(r).reshape(1, -1, 1), nn, uv, np.clip(col, 0, 1))


def braid(m, path, nor, radius, turns, tone=1., end=.6, closed=False, around=False):
    """Treccia a tre capi: ogni capo è un tubo che passa sopra e sotto gli altri. radius = metà della larghezza; around: si vede
    da tutte le parti (barba), altrimenti resta aperta verso la testa o la schiena."""
    n = round(turns * 6) + 1                                       # sei per giro: cadono piatti sui due lati, il contorno resta tondo
    c, t, o, b = frame(path, nor, n)
    k = np.linspace(0, 1, n)
    size = radius * (np.ones(n) if closed else np.interp(k, [0, .06, .55, 1], [.75, 1, .95, end]))
    for strand in range(3):
        ph = 2 * math.pi * (strand / 3 + turns * k)
        x, y = np.sin(ph), np.sin(2 * ph)
        mid = c + b * (x * size * .52)[:, None] + o * (y * size * .30)[:, None]
        tang = unit(unit(np.gradient(mid, axis=0)) + t)            # a metà fra il capo e la treccia: niente spigoli sui fianchi
        out = unit(o - (o * tang).sum(1, keepdims=True) * tang)
        tube(m, mid, out, np.cross(tang, out), size * .60, 5 if around else 3,
             lambda i, a, y=y: tone * (.62 + .38 * smooth(y[i], -.9, .4)) * (.74 + .26 * smooth(math.sin(a), -.5, .7)),
             lambda i, s=strand: .08 + .84 * abs(((k[i] * turns * 1.0 + s / 3) % 1) * 2 - 1), 1., .82, .18, (0, 2 * math.pi) if around else (-.45, math.pi + .45))
    return c, t, o, b


def bundle(m, rng, path, nor, radius, count, width, segs=5, tone=(.78, 1.), root=.8, wave=0.):
    """Coda: ciocche tutt'attorno a un percorso. radius = [(t, metri), …]."""
    c, t, o, b = frame(path, nor, 21)
    k = np.linspace(0, 1, 21)
    for i in range(count):
        a = 2 * math.pi * (i + rng.uniform(-.3, .3)) / count
        ks = np.linspace(0, 1, segs + 1) ** 1.35 * (1 - rng.uniform(0, .26))
        ph = rng.uniform(0, 6.28)
        at = lambda f: np.stack([np.interp(ks, k, f[:, x]) for x in range(3)], 1)
        a2 = a + rng.uniform(-.35, .35) * ks
        d = at(b) * np.cos(a2)[:, None] + at(o) * np.sin(a2)[:, None]
        r = np.interp(ks, *zip(*radius))
        strip(m, rng, at(c) + d * r[:, None] + at(b) * (wave * np.sin(ph + 5 * ks) * ks)[:, None], d, width * rng.uniform(.85, 1.15), None, rng.uniform(*tone), rng.uniform(-.12, .12), root, .16, True)


def tie(m, at, along, out, radius, height, tone, metal=False):
    """Laccio o anello: fascia bombata attorno a `at`."""
    along = unit(np.array(along, float))
    o = unit(np.array(out, float) - (np.array(out, float) @ along) * along)
    ks = np.array([-.5, -.32, 0, .32, .5])
    c = at + along[None] * (ks * height)[:, None]
    first = len(m.f)
    tube(m, c, np.repeat(o[None], 5, 0), np.repeat(np.cross(along, o)[None], 5, 0), radius * np.array([.86, 1.06, 1.12, 1.06, .86]), 9,
         lambda i, a: tone, lambda i: .3 + .05 * i, turns=.3)
    if metal:
        m.ring += len(m.f) - first


def fill(sheet, m, rng, rows, width, lift, shape=None, tone=(.80, 1.), segs=4, du=.03, wave=.003, end=1.04, root=.60, turn=.10):
    """Righe di ciocche su un foglio, da sotto a sopra: rows = [(s di partenza, quante, lunghezza), …]; shape(u, s) scala larghezza e altezza."""
    for r, (s0, count, length) in enumerate(rows):
        for i in range(count):
            u = (i + .5 + .5 * (r % 2) - .25 + rng.uniform(-.26, .26)) / count
            if not .015 < u < .985:
                continue
            s = max(0., s0 + rng.uniform(-.025, .025))
            k = shape(u, s) if shape else 1.
            up = lift * k * rng.uniform(.7, 1.35)
            sheet.lock(m, rng, u, s, min(end + .03 * rng.random(), s + length * rng.uniform(.85, 1.18)), width * rng.uniform(.85, 1.18) * (.6 + .4 * k),
                       (-.0012 if s > .02 else .0002, up, up * rng.uniform(-.1, .4)), du=rng.uniform(-du, du), tone=rng.uniform(*tone),
                       turn=rng.uniform(-turn, turn), wave=wave, segs=segs, root=root if s0 > .02 else .85)


def knot(sheet):
    """Dove finiscono i capelli raccolti: punto e direzione verso fuori."""
    return sheet.p[:, -1].mean(0), unit(sheet.n[:, -1].mean(0))


def dome(head, lines, high, nu=65, ns=61, soft=14):
    """Foglio sul cranio da linee di pelo date in angoli (a di lato, b dal davanti alla nuca) per il lato destro; il sinistro è lo specchio."""
    right = [curve(np.array(l, float), 9) for l in lines]
    left = [l * np.array([-1, 1]) for l in right[:0:-1]]
    ctrl = np.array(left + right)
    ab = np.stack([curve(ctrl[:, k], nu) for k in range(9)], 1)
    ab = np.radians(np.stack([curve(ab[i], ns) for i in range(nu)], 0))
    a, b = ab[..., 0], ab[..., 1]
    p = np.array([[skull(head, x, y) for x, y in zip(ra, rb)] for ra, rb in zip(a, b)])
    p = soften(p, 2, False)
    n = soften(head.skin(p)[1], soft, False)
    U, V = np.linspace(-1, 1, nu), np.linspace(0, 1, ns)
    return Sheet(p, n, np.array([[high(abs(u), s) for s in V] for u in U]))


def drape(head, lines, high, nu=49, ns=33, ctrl=9):
    """Foglio libero da linee di pelo nello spazio (capelli lunghi, barba lunga): vicino alla pelle ci si appoggia."""
    right = [curve(np.array(l, float), ctrl) for l in lines]
    both = np.array([l * np.array([-1, 1, 1]) for l in right[:0:-1]] + right)
    p = np.stack([curve(both[:, k], nu) for k in range(ctrl)], 1)
    p = np.stack([curve(p[i], ns) for i in range(nu)], 0)
    hit, nor = head.skin(p)
    away = np.linalg.norm(p - hit, axis=-1, keepdims=True)
    side = np.sign(((p - hit) * nor).sum(-1, keepdims=True))
    near = 1 - smooth(np.where(side < 0, 0, away), .006, .020)    # dentro la pelle o a filo: sulla pelle
    p = soften(p * (1 - near) + hit * near, 2)
    face = np.cross(np.gradient(p, axis=0), np.gradient(p, axis=1))
    face *= np.sign((face * (p - np.array([0, -.02, 0]) * 1.) * np.array([1, 1, 0])).sum(-1, keepdims=True) + 1e-12)
    n = soften(unit(unit(face) * (1 - near) + nor * near), 10, False)
    U, V = np.linspace(-1, 1, nu), np.linspace(0, 1, ns)
    return Sheet(p, n, np.array([[high(abs(u), s) for s in V] for u in U]))


# --- acconciature lunghe --------------------------------------------------------------------------------------------

def make_tail(head, rng):
    """Lati rasati e coda alta: una striscia di capelli lunghi in cima, tirata indietro e legata."""
    m = Mesh()
    top = lambda s: np.interp(s, [0, .05, .18, .45, .75, 1], [.001, .006, .011, .012, .012, .012])
    lines = [[(0, 46.5), (0, 80), (0, 115), (0, 149)], [(12, 48.5), (15, 80), (13, 115), (3, 149)], [(24, 54.5), (28, 82), (25, 116), (6, 150)],
             [(33, 62), (39, 86), (35, 118), (8.5, 151)], [(38, 70), (46, 92), (41, 121), (10, 152)]]
    sheet = dome(head, lines, lambda u, s: top(s) * np.interp(u, [0, .5, .85, 1], [1, .9, .55, .25]) + .0008)
    scalp_shell(sheet, m, .010, 15, (1., 99.), [0, .05, .12, .24, .38, .53, .68, .82, .93, 1])
    fill(sheet, m, rng, [(.62, 8, .42), (.45, 9, .44), (.30, 10, .44), (.16, 10, .44), (.05, 10, .42), (0., 9, .34)], .0195, .0026,
         lambda u, s: 1 - .5 * smooth(abs(u * 2 - 1), .6, 1), end=1.03, du=.02)
    e, out = knot(sheet)
    tie(m, e + out * .003, out, (0, -.5, .85), .0125, .013, .30)
    p = [e + out * -.004, e + out * .013, e + (0, .024, .001), e + (0, .031, -.018), e + (0, .032, -.055), e + (0, .026, -.105), e + (0, .020, -.160)]
    o = [np.array(q, float) for q in ((0, -.5, .85), (0, -.2, 1), (0, .5, .85), (0, 1, .3), (0, 1, 0), (0, 1, 0), (0, 1, 0))]
    bundle(m, rng, p, o, [(0, .0065), (.14, .0105), (.40, .0140), (.72, .0115), (1, .003)], 9, .031, 6, wave=.006)
    bundle(m, rng, p, o, [(0, .003), (.3, .007), (.7, .006), (1, .002)], 5, .028, tone=(.55, .7), wave=.004)
    m.hang = (1.60, 1.72, .80)
    return m, [sheet]


GATHER = lambda b: [[(0, 46.5), (0, 90), (0, 140), (0, b - 16), (0, b)], [(18, 52.5), (22, 90), (22, 140), (15, b - 15), (4, b + 1)],
                    [(32, 57.5), (40, 90), (40, 136), (26, b - 14), (6, b + 2)], [(40, 50.5), (52, 90), (52, 137), (35, b - 13), (7.5, b + 3)],
                    [(48, 44), (59, 88), (60, 138), (42, b - 12), (9, b + 5)], [(53, 40), (62, 80), (64.5, 132), (49, b - 11), (10, b + 8)]]


def gathered(head, m, rng, b, volume=1., rows=((.66, 9, .38), (.52, 11, .38), (.39, 12, .38), (.27, 13, .38), (.16, 13, .38), (.06, 13, .38), (0., 13, .30)), nape=False, low=3.):
    """Capelli lunghi tirati indietro dall'attaccatura e raccolti in un punto dietro (angolo b); `nape`: anche quelli della nuca, all'insù;
    `low`: di quanti gradi l'attaccatura scende sulla fronte rispetto a quella da uomo."""
    top = lambda s: np.interp(s, [0, .04, .14, .32, .55, .80, 1], [.001, .006, .012, .013, .012, .010, .010]) * volume
    sheets = []
    if nape:
        up = dome(head, [[(0, 216), (0, 196), (0, b + 6)], [(34, 212), (22, 192), (4, b + 6)], [(54, 196), (37, 184), (7, b + 5)], [(67, 172), (50, 166), (9, b + 1)], [(67, 146), (50, 142), (9, b - 8)]],
                   lambda u, s: .0010 + .008 * smooth(s, 0, .5))
        scalp_shell(up, m, .010, 15, (1., 99., 3.), [0, .10, .25, .45, .7, 1])
        fill(up, m, rng, [(.32, 9, .66), (.10, 12, .66), (0., 13, .62)], .0195, .0018, end=1.03, segs=3, du=.02)
        sheets = [up]
    lines = [[(l[0][0], l[0][1] - low * (1 - i / 5))] + l[1:] for i, l in enumerate(GATHER(b))]
    sheet = dome(head, lines, lambda u, s: top(s) * np.interp(u, [0, .4, .7, .9, 1], [1, .95, .75, .55, .35]) + .0008)
    scalp_shell(sheet, m, .011, 19, (1., 99.))
    fill(sheet, m, rng, rows, .0200, .0022, lambda u, s: 1 - .5 * smooth(abs(u * 2 - 1), .55, 1), end=1.02, du=.02)
    return [sheet] + sheets


def wisp(head, m, rng, side, length):
    """Ciocca sfuggita alla tempia che scende davanti all'orecchio (side 1 o −1, length 1 = fino alla mascella)."""
    at = [skull(head, math.radians(43), math.radians(54), .004), skull(head, math.radians(50), math.radians(42), .009)]
    at += [head.side(y, z) + (off, 0, 0) for y, z, off in ((-.0885, 1.722, .008), (-.0905, 1.694, .010), (-.0880, 1.664, .011), (-.0930, 1.640, .009), (-.0980, 1.622, .010))]
    path = curve(np.array(at) * [side, 1, 1], 9)[:max(4, round(9 * length))]
    out = unit(path - head.real(0, -.030, 1.690))
    strip(m, rng, path, out, .0125, None, .92, .25 * side, .8, .12, True)
    strip(m, rng, path + (0, .004, 0), out, .0150, LOCKS - 1, .85, -.2 * side, .8, .10, True)


def make_braid(head, rng):
    """Capelli lunghi raccolti sulla nuca in una treccia che scende sulla schiena."""
    m = Mesh()
    sheets = gathered(head, m, rng, 188)
    e, out = knot(sheets[0])
    p = [e + (0, -.016, .010), e + (0, .002, -.006), e + (0, .010, -.040), e + (0, .012, -.095), e + (0, .020, -.165), e + (0, .036, -.235), e + (0, .040, -.305)]
    o = [np.array(q, float) for q in ((0, .8, .5), (0, .9, .4), (0, 1, .1), (0, 1, 0), (0, 1, .1), (0, 1, .1), (0, 1, 0))]
    c, t, n, b = braid(m, p, o, .0200, 4.5)
    tie(m, c[-1], t[-1], n[-1], .0095, .014, .34)
    bundle(m, rng, [c[-1], c[-1] + t[-1] * .025, c[-1] + t[-1] * .060], [n[-1]] * 3, [(0, .005), (.4, .009), (1, .002)], 6, .020, 3)
    wisp(head, m, rng, 1, 1.)
    wisp(head, m, rng, -1, .75)
    m.hang = (1.52, 1.665, .20)
    return m, sheets


def make_crown(head, rng):
    """Treccia girata attorno alla testa, sopra i capelli raccolti."""
    m = Mesh()
    sheets = gathered(head, m, rng, 172, .85, ((.50, 9, .46), (.32, 11, .46), (.16, 12, .46), (.05, 12, .42), (0., 13, .32)), True)
    half = curve([(0, 177), (22, 174), (42, 160), (57, 138), (60, 112), (50, 88), (28, 72), (0, 67)], 17)
    loop = np.radians(np.concatenate([half, (half * [-1, 1])[::-1][1:]]))
    path = np.array([skull(head, a, b, .0175) for a, b in loop])
    out = path - head.real(0, -.030, 1.690)
    braid(m, path, out, .0175, 9, closed=True)
    return m, sheets


def make_pony(head, rng):
    """Coda di cavallo lunga: tutti i capelli raccolti a metà della nuca e legati, la coda cade sulla schiena."""
    m = Mesh()
    sheets = gathered(head, m, rng, 164, nape=True)
    e, out = knot(sheets[0])
    tie(m, e + out * .004, out, (0, 0, 1), .0145, .014, .32)
    p = [e + out * -.004, e + out * .014, e + (0, .027, -.004), e + (0, .036, -.026), e + (0, .038, -.080), e + (0, .040, -.155), e + (0, .046, -.245)]
    o = [np.array(q, float) for q in ((0, 0, 1), (0, .2, 1), (0, .7, .7), (0, 1, .25), (0, 1, 0), (0, 1, .1), (0, 1, .1))]
    bundle(m, rng, p, o, [(0, .008), (.12, .014), (.38, .022), (.72, .018), (1, .004)], 11, .034, 7, wave=.009)
    bundle(m, rng, p, o, [(0, .004), (.3, .009), (.7, .009), (1, .002)], 5, .030, 6, tone=(.55, .7), wave=.006)
    wisp(head, m, rng, -1, 1.)
    wisp(head, m, rng, 1, .6)
    m.hang = (1.50, 1.68, .30)
    return m, sheets


def make_long(head, rng):
    """Sciolti fino alle spalle, buttati dietro le orecchie: un foglio solo dalla fronte alle punte."""
    m = Mesh()
    P = head.real
    on = lambda *q: [skull(head, math.radians(a), math.radians(b)) for a, b in q]
    lines = [on((0, 46.5), (0, 62), (0, 82), (0, 106), (0, 130), (0, 152)) + [P(0, .084, 1.710), P(0, .088, 1.655), P(0, .092, 1.60), P(0, .100, 1.545), P(0, .112, 1.490)],
             on((18, 52.5), (20, 66), (22, 85), (23, 108), (22, 131), (21, 152)) + [P(.040, .076, 1.710), P(.045, .078, 1.655), P(.048, .080, 1.60), P(.050, .087, 1.545), P(.050, .098, 1.493)],
             on((32, 57.5), (36, 69), (40, 87), (42, 110), (42, 132), (41, 152)) + [P(.066, .050, 1.710), P(.074, .050, 1.655), P(.078, .050, 1.60), P(.081, .054, 1.55), P(.083, .061, 1.500)],
             on((40, 50.5), (47, 64), (53, 84), (56, 109), (57, 133), (57, 152)) + [P(.081, .021, 1.710), P(.089, .018, 1.655), P(.094, .015, 1.605), P(.097, .013, 1.56), P(.099, .012, 1.515)],
             on((48, 44), (55, 59), (61, 81), (64, 109), (66, 134), (67, 153)) + [P(.083, .003, 1.712), P(.091, -.002, 1.66), P(.095, -.009, 1.612), P(.097, -.016, 1.57), P(.098, -.022, 1.528)],
             on((53, 40), (59, 56), (64, 80), (67, 108), (69, 134), (72, 153)) + [P(.082, -.004, 1.712), P(.089, -.012, 1.664), P(.092, -.020, 1.62), P(.094, -.028, 1.58), P(.095, -.034, 1.542)]]
    top = lambda s: np.interp(s, [0, .02, .08, .18, .35, .5, .8, 1], [.001, .007, .015, .018, .017, .013, .010, .004])
    sheet = drape(head, lines, lambda u, s: top(s) * np.interp(u, [0, .35, .62, .82, 1], [1, .97, .80, .55, .28]) + .0008, 65, 73, ctrl=17)
    d = lambda u, s: min(s * sheet.long, (1 - abs(u * 2 - 1)) * sheet.wide / 2 + .004 * s) + .0014 * math.sin(u * 41 + 1)
    ends = lambda u, s: 1.05 - .6 * smooth(s + .035 * math.sin(u * 37) + .03 * math.sin(u * 83), .84, 1.0)
    sheet.shell(m, np.linspace(0, 1, 19), [0, .02, .05, .10, .17, .25, .33, .41, .49, .57, .66, .75, .84, .92, 1],
                lambda u, s: min(np.clip(.56 + d(u, s) / .012 * .30, .3, 1), ends(u, s)), lambda u, s: 1 - .38 * smooth(d(u, s), .004, .022))
    fill(sheet, m, rng, [(.70, 13, .34), (.58, 13, .36), (.46, 14, .36), (.36, 14, .34), (.27, 13, .30), (.19, 13, .26), (.12, 13, .22), (.06, 13, .20), (.02, 13, .18), (0., 13, .15)], .0235, .0030,
         lambda u, s: 1 - .4 * smooth(abs(u * 2 - 1), .5, .9), end=1.02, wave=.005, du=.025)
    m.hang = (1.52, 1.68, .25)
    return m, [sheet]


# --- barbe ----------------------------------------------------------------------------------------------------------

def make_short_beard(head, rng):
    """Barba corta, di qualche settimana: poco più di un'ombra, con qualche ciocca sul mento."""
    m = Mesh()
    chin = lambda u: 1 - smooth(u, .10, .50)
    sheet = beard_sheet(head, jaw_lines(head), lambda u, s: .0022 + (.0012 + .0026 * chin(u)) * smooth(s, .04, .4) * (1 - .7 * smooth(s, .8, 1)))
    beard_shell(sheet, m, [0, .02, .05, .09, .13, .18, *np.linspace(.23, .77, 11), .82, .87, .91, .95, .98, 1], .015, [0, .07, .18, .33, .5, .68, .85, 1], .86)
    fill(sheet, m, rng, [(.48, 11, .40), (.26, 13, .40), (.08, 12, .38)], .0115, .0012, lambda u, s: 1 - .4 * smooth(abs(u * 2 - 1), .3, .8), tone=(.75, .95), segs=2, end=.98, turn=.15)
    return m, [sheet] + moustache(head, m, rng, .85)


def hanging(head, tip):
    """Linee della barba lunga: dal mento in giù pende libera fino a `tip` (metri sotto il mento)."""
    P, f, s = head.real, head.front, head.side
    z = lambda k: 1.596 - tip * k
    j = jaw_lines(head)
    return [[f(0, 1.6365), f(0, 1.617), P(0, -.150, z(.0)), P(0, -.151, z(.42)), P(0, -.137, z(1))],
            [f(.014, 1.6375), f(.014, 1.616), P(.014, -.148, z(.0)), P(.014, -.148, z(.42)), P(.009, -.135, z(.99))],
            [f(.029, 1.655), f(.030, 1.627), P(.030, -.137, z(.0)), P(.028, -.138, z(.42)), P(.017, -.131, z(.93))],
            [s(-.106, 1.668), s(-.105, 1.640), P(.046, -.116, z(-.02)), P(.041, -.120, z(.36)), P(.025, -.125, z(.80))],
            [s(-.090, 1.681), s(-.088, 1.650), P(.056, -.094, z(-.08)), P(.049, -.101, z(.22)), P(.033, -.113, z(.58))],
            [s(-.079, 1.700), s(-.075, 1.664), s(-.066, 1.634), P(.054, -.078, z(-.03)), P(.042, -.092, z(.22))], j[6], j[7]]


def make_long_beard(head, rng):
    """Barba lunga sul petto, a punta larga."""
    m = Mesh()
    sheet = drape(head, hanging(head, .115), lambda u, s: (.0022 + .0050 * smooth(s, .04, .3) * (1 - smooth(u, .35, .75)) + .002 * smooth(s, .04, .4)) * smooth(s, -.06, .1), 81, 41)
    ragged = lambda u, s: s + .05 * math.sin(u * 44) + .04 * math.sin(u * 95 + 1)
    d = lambda u, s: min(s * sheet.long, (1 - abs(u * 2 - 1)) * .16 + .0045) + .0012 * math.sin(u * 60 + 2)
    sheet.shell(m, [0, .012, .04, .075, .115, .16, *np.linspace(.21, .79, 13), .84, .885, .925, .96, .988, 1], [0, .05, .12, .25, .42, .60, .78, .90, 1],
                lambda u, s: min(np.clip(.56 + d(u, s) / .009 * .30, .3, 1), 1.05 - .6 * smooth(ragged(u, s), .74, 1.02)),
                lambda u, s: (1 - .36 * smooth(d(u, s), .004, .016)) * (1 - .12 * smooth(s, .6, 1)))
    fill(sheet, m, rng, [(.58, 15, .46), (.44, 17, .48), (.30, 18, .48), (.16, 18, .46), (.04, 18, .42), (0., 17, .34)], .0165, .0024, None, tone=(.76, 1.), segs=4, end=1.06, wave=.004, turn=.2, root=.66)
    m.hang = (1.48, 1.585, .55)
    return m, [sheet] + moustache(head, m, rng, 1.18)


def make_braided(head, rng):
    """Barba piena raccolta sul mento in una treccia con un anello."""
    m, sheets = make_boxed(head, rng)
    P = head.real
    p = [P(0, -.140, 1.598), P(0, -.151, 1.580), P(0, -.158, 1.545), P(0, -.156, 1.505), P(0, -.148, 1.465)]
    o = [np.array(q, float) for q in ((0, -1, -.3), (0, -1, 0), (0, -1, .1), (0, -1, .1), (0, -1, .1))]
    c, t, n, b = braid(m, p, o, .0135, 2.5, around=True)
    bundle(m, rng, [c[-1] - t[-1] * .004, c[-1] + t[-1] * .018, c[-1] + t[-1] * .040], [n[-1]] * 3, [(0, .005), (.4, .008), (1, .002)], 6, .017, 3)
    tie(m, c[-1], t[-1], n[-1], .0095, .013, 1., True)
    m.hang = (1.46, 1.575, .60)
    return m, sheets


STYLES = {"hair_short": (make_short, 7), "hair_tail": (make_tail, 5), "hair_long": (make_long, 9), "hair_braid": (make_braid, 4),
          "hair_crown": (make_crown, 6), "hair_pony": (make_pony, 8), "beard_boxed": (make_boxed, 12), "beard_short": (make_short_beard, 3),
          "beard_long": (make_long_beard, 11), "beard_braided": (make_braided, 12)}   # seme: le stesse ciocche a ogni lancio


def stubble(head, sheets, reach):
    """Ombra dei peli corti nella pelle (skin_body.py --stubble): 1 sotto il pezzo, 0 a `reach` metri dal suo bordo."""
    if not sheets:
        return np.zeros(len(head.co))
    pts = np.concatenate([s.skin.reshape(-1, 3) for s in sheets])
    kd = KDTree(len(pts))
    for i, p in enumerate(pts):
        kd.insert(Vector(p), i)
    kd.balance()
    return np.array([1 - smooth(kd.find(Vector(c))[2], .002, .002 + reach) for c in head.co])


# --- uscita ---------------------------------------------------------------------------------------------------------

def build(m, name):
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(v) for v in m.v], [], m.f)
    uv = me.uv_layers.new(name="UVMap")
    for loop in me.loops:
        uv.data[loop.index].uv = m.uv[loop.vertex_index]
    col = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    col.data.foreach_set("color", np.array(m.c, np.float32).ravel())
    me.color_attributes.render_color_index = me.color_attributes.active_color_index = 0
    me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
    me.normals_split_custom_set_from_vertices([tuple(n) for n in m.n])
    obj = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(obj)
    z = np.array([v[2] for v in m.v])
    low, high, keep = m.hang or (0, 1, 1)
    w = keep + (1 - keep) * smooth(z, low, high)
    for bone, share in (("B-head", w), ("B-neck", (1 - w) * .55), ("B-chest", (1 - w) * .45)):
        g = obj.vertex_groups.new(name=bone)
        for i in np.nonzero(share > .001)[0]:
            g.add([int(i)], float(share[i]), "REPLACE")
    return obj


def material(atlas=None, tint=(.33, .23, .17)):
    """Nel .glb solo il nome: in Godot il materiale è assets/characters/human/hair/char_hair_material.tres. Con `atlas` si vede anche qui."""
    mat = bpy.data.materials.new("char_hair")
    mat.use_nodes = True
    mat.use_backface_culling = False
    if atlas:
        nt = mat.node_tree
        new = lambda k: nt.nodes.new("ShaderNode" + k)
        bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
        bsdf.inputs["Roughness"].default_value = .75
        tex, nor, nmap, col, mul, tin, al, clip = (new(k) for k in ("TexImage", "TexImage", "NormalMap", "VertexColor", "Mix", "Mix", "Math", "Math"))
        tex.image = bpy.data.images.load(atlas + "/char_hair_color_v01.png")
        tex.image.alpha_mode = "CHANNEL_PACKED"
        nor.image = bpy.data.images.load(atlas + "/char_hair_normal_v01.png")
        nor.image.colorspace_settings.name = "Non-Color"
        col.layer_name = "Col"
        for x in (mul, tin):
            x.data_type, x.blend_type = "RGBA", "MULTIPLY"
            x.inputs[0].default_value = 1
        lin = lambda c: c / 12.92 if c <= .04045 else ((c + .055) / 1.055) ** 2.4
        tin.inputs[7].default_value = (*[lin(c) for c in tint], 1)
        nt.links.new(tex.outputs["Color"], mul.inputs[6])
        nt.links.new(col.outputs["Color"], mul.inputs[7])
        nt.links.new(mul.outputs[2], tin.inputs[6])
        nt.links.new(tin.outputs[2], bsdf.inputs["Base Color"])
        al.operation, clip.operation = "MULTIPLY", "GREATER_THAN"
        clip.inputs[1].default_value = .5
        nt.links.new(tex.outputs["Alpha"], al.inputs[0])
        nt.links.new(col.outputs["Alpha"], al.inputs[1])
        nt.links.new(al.outputs[0], clip.inputs[0])
        nt.links.new(clip.outputs[0], bsdf.inputs["Alpha"])
        nt.links.new(nor.outputs["Color"], nmap.inputs["Color"])
        nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def export(obj, path):
    arm = bpy.data.objects["Armature"]
    obj.parent = arm
    obj.matrix_parent_inverse = arm.matrix_world.inverted()
    obj.modifiers.new("Armature", "ARMATURE").object = arm
    bpy.ops.object.select_all(action="DESELECT")
    arm.select_set(True)
    obj.select_set(True)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_animations=False, export_skins=True,
                              export_yup=True, export_vertex_color="ACTIVE", export_image_format="NONE")


def shoot(path, body, views):
    """Quattro viste della testa in una striscia, luce da cielo coperto."""
    sc = bpy.context.scene
    for o in sc.objects:
        o.hide_render = o.name not in body
    for n in body:
        bpy.data.objects[n].hide_viewport = False
        bpy.data.objects[n].hide_set(False)
    sc.render.engine = "BLENDER_EEVEE"
    sc.eevee.taa_render_samples = 24
    sc.view_settings.view_transform = "Standard"
    world = bpy.data.worlds.new("cielo")
    world.use_nodes = True
    bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs[0].default_value, bg.inputs[1].default_value = (.52, .62, .74, 1), .75
    sc.world = world
    for energy, rot in ((2.2, (.75, .1, -.6)), (.5, (1.1, 0, 2.4))):
        sun = bpy.data.objects.new("sole", bpy.data.lights.new("sole", "SUN"))
        sun.data.energy, sun.rotation_euler, sun.data.color = energy, rot, (1, .95, .88)
        sc.collection.objects.link(sun)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    sc.collection.objects.link(cam)
    sc.camera = cam
    cam.data.angle = math.radians(26)
    sc.render.resolution_x, sc.render.resolution_y = 620, 700
    mid = Vector((0, -.03, 1.70))
    shots = []
    for k, (yaw, pitch, dist) in enumerate(views):
        a, b = math.radians(yaw), math.radians(pitch)
        d = Vector((math.sin(a) * math.cos(b), -math.cos(a) * math.cos(b), math.sin(b)))
        cam.location = mid + d * dist
        cam.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = os.path.join(bpy.app.tempdir, "v%d.png" % k)
        bpy.ops.render.render(write_still=True)
        im = bpy.data.images.load(sc.render.filepath)
        shots.append(np.array(im.pixels[:], np.float32).reshape(700, 620, 4))
    n = len(shots) // 2
    rows = [np.concatenate(shots[i:i + n], 1) for i in range(0, len(shots), n)]
    big = np.concatenate(rows[::-1], 0)
    im = bpy.data.images.new("foglio", big.shape[1], big.shape[0])
    im.pixels[:] = big.ravel()
    im.filepath_raw, im.file_format = path, "PNG"
    im.save()


def main():
    p = argparse.ArgumentParser()
    p.add_argument("out_dir")
    p.add_argument("--full", default="char_body_base_male_v10")
    p.add_argument("--body", default="char_body_base_male_v10_skin_game")
    p.add_argument("--version", default="v01")
    p.add_argument("--only", default=",".join(STYLES))
    p.add_argument("--shot", help="foglio di sei viste al posto dei .glb")
    p.add_argument("--stubble", help="ombra dei peli per la pelle (.npy: capelli, barba) dai pezzi di --only, al posto dei .glb")
    p.add_argument("--atlas", help="cartella della texture (tools/hair_atlas.py), per --shot")
    p.add_argument("--tint", default=".33,.23,.17")
    a = p.parse_args(sys.argv[sys.argv.index("--") + 1:])
    arm = bpy.data.objects["Armature"]
    if arm.animation_data:
        arm.animation_data.action = None
    for pb in arm.pose.bones:
        pb.matrix_basis.identity()
    bpy.context.view_layer.update()
    head = Head(bpy.data.objects[a.full])
    mat = material(a.atlas, [float(v) for v in a.tint.split(",")])
    ring = bpy.data.materials.new("beard_ring")
    ring.use_nodes = True
    bsdf = next(n for n in ring.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (.36, .27, .13, 1)
    bsdf.inputs["Metallic"].default_value, bsdf.inputs["Roughness"].default_value = .6, .5
    made, shade = [], {"hair": [], "beard": []}
    for style in a.only.split(","):
        make, seed = STYLES[style]
        m, sheets = make(head, np.random.default_rng(seed))
        obj = build(m, "char_" + style)
        obj.data.materials.append(mat)
        if m.ring:
            obj.data.materials.append(ring)
            for poly in obj.data.polygons[-m.ring:]:
                poly.material_index = 1
        made.append(obj.name)
        shade[style.split("_")[0]] += sheets
        print("HAIR %s: %d triangoli" % (obj.name, m.triangles()))
        if not (a.shot or a.stubble):
            export(obj, os.path.join(a.out_dir, "%s_model_%s.glb" % (obj.name, a.version)))
    if a.stubble:
        np.save(a.stubble, np.array([stubble(head, shade["hair"], .010), stubble(head, shade["beard"], .017)]))
    if a.shot:
        shoot(a.shot, made + [a.body], [(28, 6, .85), (90, 4, .85), (0, 4, .85), (150, 14, .85), (205, 48, .95), (35, 48, .95)])


main()
