"""Capelli e barba v03 del PG: guscio sottile + ciocche a carte, tutto calcolato sulla testa del corpo (niente scultura).

    blender.exe --background <corpo.blend> --python tools/blender/hair_cards.py -- <cartella uscita>
        [--full char_body_base_male_v10] [--version v03] [--tex 512]

Le misure (attaccatura, linea della guancia, bocca, spessori) sono scritte sulla testa v10 e si riportano da sole su una
testa un po' diversa (`Head`: cima, naso, nuca, larghezza): se il corpo cambia basta rilanciare il comando.
1. guscio: griglia di raggi attorno alla testa, un verso segue il pelo (capelli: fronte → nuca; barba: guancia → collo),
   quindi nella texture i peli sono dritti; spessore a zero verso il bordo;
2. ciocche: strisce appoggiate al guscio, radice dentro e punta fuori, normali prese dalla testa (luce morbida);
3. texture dipinta qui: peli in grigio chiaro da tingere (`CharacterAppearance.hair_color`), bordo del guscio e punte
   sfrangiati nell'alpha (tagliato a soglia, niente trasparenza), normali dai peli. Sopra 0,42 il guscio, sotto le ciocche;
4. export con `Armature`, tutto il peso su B-head. La sfumatura nella pelle è quella già dipinta da skin_body.py.
Righe: CARDS …
"""
import argparse
import math
import os
import sys

import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

SPLIT = 0.42    # parte bassa della texture: ciocche
STRIPS = 8      # ciocche diverse nella texture
# Contorni di profilo (y, z) sulla testa v10: y negativa = davanti.
HAIR_LINE = [(-.170, 1.787), (-.137, 1.787), (-.127, 1.794), (-.112, 1.801), (-.098, 1.800), (-.087, 1.786),
             (-.080, 1.770), (-.078, 1.732), (-.052, 1.732), (-.048, 1.763), (-.030, 1.768), (-.008, 1.760), (.003, 1.735),
             (.014, 1.708), (.028, 1.694), (.120, 1.686), (.120, 1.900), (-.170, 1.900)]
BEARD_LINE = [(-.170, 1.6835), (-.128, 1.6815), (-.114, 1.676), (-.098, 1.683), (-.086, 1.697), (-.082, 1.716),
              (-.082, 1.762), (-.050, 1.762), (-.048, 1.700), (-.041, 1.678), (-.036, 1.650), (-.058, 1.630),
              (-.078, 1.606), (-.170, 1.560)]
MOUTH = (0.0, 1.6640, 0.0240, 0.0072)    # centro x, z e mezzi assi della zona senza peli


def smooth(x, a, b):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def polygon_distance(p, q, line):
    """Distanza con segno dal contorno (positiva dentro)."""
    pts = np.array(line)
    best = np.full(p.shape, 1e9)
    inside = np.zeros(p.shape, bool)
    for (ax, ay), (bx, by) in zip(pts, np.roll(pts, -1, 0)):
        ex, ey = bx - ax, by - ay
        t = np.clip(((p - ax) * ex + (q - ay) * ey) / (ex * ex + ey * ey), 0, 1)
        best = np.minimum(best, np.hypot(p - ax - t * ex, q - ay - t * ey))
        if ay != by:
            inside ^= ((ay > q) != (by > q)) & (p < ex * (q - ay) / ey + ax)
    return np.where(inside, best, -best)


class Head:
    """Testa del corpo: superficie da colpire coi raggi e passaggio alle misure della testa v10."""
    REF = np.array([[0.0743, 0, 0], [0, -.1600, .0650], [0, 1.6922, 1.8496]])   # larghezza; naso, nuca; naso, cima

    def __init__(self, obj):
        mw = obj.matrix_world
        g = obj.vertex_groups["B-head"].index
        co = np.array([mw @ v.co for v in obj.data.vertices])
        head = np.array([any(e.group == g and e.weight > 0.5 for e in v.groups) for v in obj.data.vertices])
        h = co[head]
        nose = h[np.argmin(h[:, 1])]
        top = h[:, 2].max()
        side = h[(h[:, 2] > top - 0.07) & (h[:, 2] < top - 0.055), 0].max()
        self.kx = side / self.REF[0, 0]
        self.ky = (h[:, 1].max() - nose[1]) / (self.REF[1, 2] - self.REF[1, 1])
        self.kz = (top - nose[2]) / (self.REF[2, 2] - self.REF[2, 1])
        self.scale = np.array([self.kx, self.ky, self.kz])
        self.base = np.array([0, nose[1] - self.ky * self.REF[1, 1], nose[2] - self.kz * self.REF[2, 1]])
        # sotto la mascella solo il collo: le spalle fermerebbero i raggi della barba
        near = {i for i in np.where((co[:, 2] > nose[2] - 0.2) & ((co[:, 2] > nose[2] - 0.06) | (np.abs(co[:, 0]) < 0.07)))[0]}
        polys = [tuple(p.vertices) for p in obj.data.polygons if all(i in near for i in p.vertices)]
        self.tree = BVHTree.FromPolygons([Vector(c) for c in co], polys)
        print("CARDS testa: naso y %.4f z %.4f, cima %.4f, scala %s" % (nose[1], nose[2], top, np.round(self.scale, 3)))

    def ref(self, p):
        q = (p - self.base) / self.scale
        nose = self.REF[2, 1]       # l'altezza naso – cima non cambia mento e bocca: sotto il naso la scala è 1
        q[..., 2] = np.where(q[..., 2] < nose, nose + (q[..., 2] - nose) * self.kz, q[..., 2])
        return q

    def real(self, p):
        """Dalle misure v10 a questa testa: l'inverso di `ref`."""
        p, nose = np.array(p, float), self.REF[2, 1]
        p[..., 2] = np.where(p[..., 2] < nose, nose + (p[..., 2] - nose) / self.kz, p[..., 2])
        return p * self.scale + self.base

    def hit(self, center, d):
        """Superficie esterna lungo la direzione d dal centro (misure v10), con la normale."""
        c = Vector(self.real(center))
        loc, nor, _, _ = self.tree.ray_cast(c + Vector(d) * 0.25, -Vector(d), 0.25)
        if loc is None:
            return None
        return np.array(loc), np.array(nor)


class Piece:
    """Guscio e ciocche di un pezzo. Le coordinate sono (a, s): a di traverso ai peli, s lungo i peli da 0 a 1."""

    def __init__(self, head, center, direction, angles, scan, mask, thickness, down, reach, flow=None):
        self.head, self.angles, self.n = head, angles, 61
        spans = []
        for a in angles:
            ok = []
            for b in scan:
                h = head.hit(center, direction(a, b))
                if h is not None and mask(head.ref(h[0]), True) > -0.004:
                    ok.append(b)
            spans.append((ok[0], ok[-1]) if ok else None)
        good = [i for i, s in enumerate(spans) if s]
        lo = np.interp(range(len(angles)), good, [spans[i][0] for i in good])
        hi = np.interp(range(len(angles)), good, [spans[i][1] for i in good])
        for _ in range(1):
            lo, hi = (np.convolve(np.pad(x, 1, "edge"), [.25, .5, .25], "valid") for x in (lo, hi))
        self.skin = np.zeros((len(angles), self.n, 3))
        self.nor = np.zeros_like(self.skin)
        c = head.real(center)
        for i, a in enumerate(angles):
            dirs = np.array([direction(a, lo[i] + s * (hi[i] - lo[i])) for s in np.linspace(0, 1, self.n)])
            hits = [head.hit(center, d) for d in dirs]
            r = np.array([np.linalg.norm(h[0] - c) if h else 0.0 for h in hits])
            for pick in (np.max, np.min):   # chiusura: la fessura della bocca non fa buche nel guscio
                w = np.pad(r, 3, "edge")
                r = np.array([pick(w[k:k + 7]) for k in range(self.n)])
            for side, grow in ((range(self.n // 2, self.n), 0.0025), (range(self.n // 2, -1, -1), 0.0050)):   # niente salti sul collo o sull'orecchio; in su la tempia sale in fretta
                for j, k in zip(side, side[1:]):
                    r[k] = np.clip(r[k], r[j] - 0.004, r[j] + grow)
            self.skin[i] = c + dirs * r[:, None]
            self.nor[i] = [h[1] if h else d for h, d in zip(hits, dirs)]
        for _ in range(12):     # normali morbide: la luce segue la massa, non le pieghe della pelle
            for ax in (0, 1):
                self.nor = 0.5 * self.nor + 0.25 * (np.roll(np.concatenate([self.nor.take([0], ax), self.nor, self.nor.take([-1], ax)], ax), 1, ax)
                                                    + np.roll(np.concatenate([self.nor.take([0], ax), self.nor, self.nor.take([-1], ax)], ax), -1, ax)).take(range(1, self.nor.shape[ax] + 1), ax)
        self.nor /= np.linalg.norm(self.nor, axis=2, keepdims=True)
        r = head.ref(self.skin)
        self.dist = mask(r, False)
        self.reach = reach(r)     # profondita' della sfrangiatura del bordo (mm)
        self.high = thickness(r) * smooth(self.dist, -0.004, 0.026) + 0.0012
        self.down = down(r)
        self.shell = self.skin + self.nor * self.high[..., None] + self.down * np.clip(self.dist / 0.014, 0, 1)[..., None]
        # verso dei peli: linee di `flow` costante (mm di traverso); senza, seguono la griglia
        self.flow = flow(r, angles[:, None]) if flow else np.repeat(np.linspace(0, 190, len(angles))[:, None], self.n, 1)
        self.flow = np.maximum.accumulate(self.flow, 0) + np.arange(len(angles))[:, None] * 1e-4
        self.verts, self.normals, self.uvs, self.faces = [], [], [], []

    def at(self, field, a, s):
        """Valore interpolato: a in gradi, s 0…1."""
        i = np.clip(np.interp(a, self.angles, range(len(self.angles))), 0, len(self.angles) - 1.001)
        j = np.clip(s, 0, 1) * (self.n - 1.001)
        i0, j0 = int(i), int(j)
        x, y = i - i0, j - j0
        f = field
        return (f[i0, j0] * (1 - x) * (1 - y) + f[i0 + 1, j0] * x * (1 - y) + f[i0, j0 + 1] * (1 - x) * y + f[i0 + 1, j0 + 1] * x * y)

    def follow(self, a, s0, s):
        """Angolo a cui arriva in s il pelo che parte da (a, s0)."""
        j = min(int(s * (self.n - 1)), self.n - 2)
        y = s * (self.n - 1) - j
        return np.interp(self.at(self.flow, a, s0), self.flow[:, j] * (1 - y) + self.flow[:, j + 1] * y, self.angles)

    def add_shell(self, columns, rows):
        cols = np.linspace(self.angles[0], self.angles[-1], columns + 1)
        ss = np.linspace(0, 1, rows + 1)
        base = len(self.verts)
        for a in cols:
            for s in ss:
                n = self.at(self.nor, a, s)
                self.verts.append(self.at(self.shell, a, s))
                self.normals.append(n / np.linalg.norm(n))
                self.uvs.append(((a - cols[0]) / (cols[-1] - cols[0]), SPLIT + 0.01 + s * (0.99 - SPLIT)))
        k = rows + 1
        for i in range(columns):
            for j in range(rows):
                sub = [self.at(self.dist, cols[i] + x * (cols[i + 1] - cols[i]), ss[j] + y / rows)
                       for x in (0, .33, .67, 1) for y in (0, .33, .67, 1)]
                if max(sub) > -0.002:
                    self.face((base + i * k + j, base + (i + 1) * k + j, base + (i + 1) * k + j + 1, base + i * k + j + 1))

    def face(self, f):
        v = [self.verts[i] for i in f]
        n = np.cross(v[2] - v[0], v[3] - v[1])
        self.faces.append(f if n @ sum(self.normals[i] for i in f) > 0 else f[::-1])

    def card(self, path, normals, width, strip, turn=0.0):
        """Striscia lungo `path` (punti), larga `width`, girata di `turn` radianti attorno al suo asse."""
        path, normals = np.array(path), np.array(normals)
        base, m = len(self.verts), len(path)
        tang = np.gradient(path, axis=0)
        for i in range(m):
            t = tang[i] / np.linalg.norm(tang[i])
            n = normals[i] - (normals[i] @ t) * t
            n /= np.linalg.norm(n)
            side = np.cross(t, n)
            w = side * math.cos(turn) + n * math.sin(turn)
            s = i / (m - 1)
            for x in (-1, 1):
                self.verts.append(path[i] + w * x * width * 0.5)
                nn = normals[i] + side * x * 0.35     # carta tonda per la luce
                self.normals.append(nn / np.linalg.norm(nn))
                self.uvs.append(((strip + 0.5 + x * 0.48) / STRIPS, 0.005 + s * (SPLIT - 0.02)))
        for i in range(m - 1):
            self.face((base + 2 * i, base + 2 * i + 1, base + 2 * i + 3, base + 2 * i + 2))

    def lay(self, a0, a1, s0, s1, width, lift, strip, segs, turn=0.0, drop=0.0):
        """Ciocca appoggiata al guscio: `lift` = altezze (radice, mezzo, punta) sopra il guscio, `drop` = punta in giù."""
        path, nor = [], []
        for t in np.linspace(0, 1, segs + 1):
            s = s0 + (s1 - s0) * t
            a = self.follow(a0, s0, s) + (a1 - a0) * t
            n = self.at(self.nor, a, s)
            n /= np.linalg.norm(n)
            h = np.interp(t, [0, .5, 1], lift)
            path.append(self.at(self.shell, a, s) + n * h + np.array([0, 0, -drop * t * t]))
            nor.append(n)
        self.card(path, nor, width, strip, turn)

    def build(self, name):
        me = bpy.data.meshes.new(name)
        me.from_pydata([tuple(v) for v in self.verts], [], self.faces)
        uv = me.uv_layers.new(name="UVMap")
        for loop in me.loops:
            uv.data[loop.index].uv = self.uvs[loop.vertex_index]
        me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
        me.normals_split_custom_set_from_vertices([tuple(n) for n in self.normals])
        obj = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(obj)
        return obj


# --- capelli --------------------------------------------------------------------------------------------------------

def hair_mask(r, _outline):
    x, y, z = r[..., 0], r[..., 1], r[..., 2]
    front = smooth(-y, .075, .105)      # attaccatura irregolare e non simmetrica
    wave = .0016 * np.sin(x * 210 + .8) + .0011 * np.sin(x * 480 + 2.1) + .0007 * np.sin(x * 1050)
    return polygon_distance(y, z + front * wave, HAIR_LINE)


def hair_flow(r, a):
    """Sopra i peli vanno dritti all'indietro; ai lati scendono all'indietro in un arco largo, non attorno all'orecchio."""
    x, y, z = r[..., 0], r[..., 1], r[..., 2]
    side = smooth(np.abs(a), 28, 62) * (1 - .6 * smooth(y, .015, .065))
    arc = 234 - 1000 * np.hypot(y + .060, z - 1.620)
    return (1 - side) * a * 1.19 + side * np.sign(a) * arc


def hair_thickness(r):
    y, z = r[..., 1], r[..., 2]
    top = smooth(z, 1.785, 1.828)
    length = np.interp(y, [-.14, -.10, -.05, .0, .035, .065], [.006, .012, .012, .008, .005, .003])
    length *= 1 - 0.85 * smooth(np.abs(r[..., 0]), .012, .062)   # tondo: senza, davanti e' un taglio a spazzola
    return 0.0018 + top * length


def make_hair(head, rng):
    def direction(a, b):
        a, b = math.radians(a), math.radians(b)
        return (math.sin(a), -math.cos(a) * math.cos(b), math.cos(a) * math.sin(b))
    p = Piece(head, (0, -.030, 1.737), direction, np.linspace(-80, 80, 65), np.arange(5, 226, 1.0), hair_mask, hair_thickness,
              lambda r: np.zeros_like(r),
              lambda r: (6 + 11 * smooth(r[..., 1], -.110, -.085)) * (1 - .75 * smooth(-r[..., 2], -1.768, -1.755) * smooth(-r[..., 1], .040, .050)),
              hair_flow)
    p.add_shell(20, 14)
    rows = [(0.0, 26, 60, .24), (.05, 22, 62, .26), (.14, 18, 62, .26), (.25, 17, 62, .25), (.37, 17, 62, .24),
            (.50, 16, 60, .22), (.63, 14, 56, .20)]
    for r, (s0, count, spread, length) in enumerate(rows):
        for i in range(count):
            a = -spread + 2 * spread * (i + 0.5 * (r % 2) + rng.uniform(-.3, .3)) / (count - 0.5)
            side = smooth(abs(a), 30, 58)
            s = max(0.0, s0 + rng.uniform(-.03, .04))
            end = min(0.985, s + length * rng.uniform(.75, 1.2))
            while end > s + .09 and p.at(p.dist, p.follow(a, s, end), end) < .003:     # non oltre il bordo rasato
                end -= .02
            if end <= s + .09:
                continue
            up = (1 - side) * np.interp(s0, [0, .3, .7], [.0009, .0014, .0011]) + side * 0.0009
            p.lay(a, a + rng.uniform(-6, 6) * (1 - .5 * side), s, end, rng.uniform(.007, .014) * (1 - .2 * side),
                  (-.0012, up * rng.uniform(.5, 1.2), up * rng.uniform(-.3, .9)), int(rng.integers(STRIPS)), 3,
                  rng.uniform(-.2, .2) * (1 - side))
    for side in (-1, 1):    # basette: scendono dalla tempia fin dentro la barba
        for k in range(8):
            y0, z0 = -.080 + .0036 * k + rng.uniform(-.001, .001), 1.777 + rng.uniform(-.006, .004)
            y1, z1 = y0 * .55 - .064 * .45, 1.711 + rng.uniform(-.005, .005)
            path, nor = [], []
            for t in np.linspace(0, 1, 5):
                q = head.real([side * .3, y0 + (y1 - y0) * t, z0 + (z1 - z0) * t])
                loc, n, _, _ = head.tree.ray_cast(Vector(q), Vector((-side, 0, 0)), 0.4)
                path.append(np.array(loc) + np.array([side, 0, 0]) * (.0016 + .0008 * (k % 3)))
                nor.append(np.array(n))
            p.card(path, nor, rng.uniform(.008, .011), int(rng.integers(STRIPS)))
    return p


# --- barba ----------------------------------------------------------------------------------------------------------

def beard_mask(r, outline):
    d = polygon_distance(r[..., 1], r[..., 2], BEARD_LINE)
    if outline:
        return d
    x, z, w, h = MOUTH
    e = np.hypot((r[..., 0] - x) / w, (r[..., 2] - z - 4.0 * (r[..., 0] - x) ** 2) / h)   # angoli un filo più su: bocca distesa
    lips = np.where(r[..., 1] < -.10, (e - 1) * h * np.where(e > 1, 1.6, 1.0), 1.0)
    return np.minimum(d, lips)


def beard_thickness(r):
    y, z = r[..., 1], r[..., 2]
    chin = smooth(-y, .085, .125) * smooth(-z, -1.655, -1.635)
    jaw = smooth(-z, -1.690, -1.650)
    tache = smooth(-y, .110, .130) * smooth(z, 1.667, 1.674)
    return 0.0018 + 0.0032 * jaw + 0.0050 * chin + 0.0025 * tache


def beard_down(r):
    """La barba pende: il mento scende e viene un po' avanti."""
    k = smooth(-r[..., 2], -1.650, -1.622) * smooth(-r[..., 1], .055, .110)
    return k[..., None] * np.array([0, 0, -0.003])


def beard_reach(r):
    """Bordo sfrangiato sulla guancia, quasi netto sulla basetta e sul labbro (strisce strette: si svuoterebbero)."""
    lip = smooth(-np.abs(r[..., 0]), -.034, -.022) * smooth(r[..., 2], 1.664, 1.669) * smooth(-r[..., 1], .105, .115)
    return (11 - 5 * smooth(r[..., 2], 1.705, 1.735)) * (1 - .8 * lip)


def make_beard(head, rng):
    def direction(a, b):
        a, b = math.radians(a), math.radians(b)
        return (math.sin(a) * math.cos(b), -math.cos(a) * math.cos(b), -math.sin(b))
    p = Piece(head, (0, -.070, 1.660), direction, np.linspace(-112, 112, 113), np.arange(-62, 80, 1.0), beard_mask,
              beard_thickness, beard_down, beard_reach)
    p.add_shell(24, 9)
    for s0, count, spread in ((.10, 6, 100), (.30, 12, 88), (.46, 15, 80), (.62, 13, 66)):
        for i in range(count):
            a = -spread + 2 * spread * (i + rng.uniform(.25, .75)) / count
            front = 1 - smooth(abs(a), 25, 75)
            if s0 < .4 and abs(a) < 30:
                continue
            s = s0 + rng.uniform(-.05, .05)
            p.lay(a, a * rng.uniform(.88, 1.0), s, min(.97, s + rng.uniform(.26, .36)), rng.uniform(.010, .015),
                  (-.001, .0012 + .001 * front, .0015 + .003 * front * rng.uniform(.3, 1)), int(rng.integers(STRIPS)), 3,
                  rng.uniform(-.25, .25), (.003 + .006 * front) * rng.uniform(.4, 1.2))
    # baffi: dalla base del naso in fuori e in giù, oltre l'angolo della bocca
    for side in (-1, 1):
        for k in range(8):
            x0 = [.001, .005, .009, .013, .003, .008, .017, -.003][k]
            z0 = [1.6765, 1.6785, 1.6790, 1.6770, 1.6735, 1.6740, 1.6740, 1.6770][k]
            x1 = min(.036, x0 + rng.uniform(.016, .022) * (.65 if k == 7 else 1))
            z1 = np.interp(x1, [.015, .025, .036], [1.6690, 1.6655, 1.6560]) + rng.uniform(-.001, .002)
            lift = [.0040, .0038, .0036, .0034, .0030, .0030, .0032, .0042][k]
            path, nor = [], []
            for t in np.linspace(0, 1, 5):
                x = side * (x0 + (x1 - x0) * t)
                z = z0 + (z1 - z0) * (0.45 * t + 0.55 * t * t)
                q = head.real([x, -.3, z])
                loc, n, _, _ = head.tree.ray_cast(Vector(q), Vector((0, 1, 0)), 0.4)
                n = np.array(n) + np.array([0, -1.2, 0.2])
                n /= np.linalg.norm(n)
                path.append(np.array(loc) + n * lift * (0.75 + 0.5 * math.sin(math.pi * min(1, t + .15))))
                nor.append(n)
            for _ in range(2):
                path[1:-1] = [(path[i - 1] + 2 * path[i] + path[i + 1]) / 4 for i in range(1, 4)]
            p.card(path, nor, rng.uniform(.0065, .0090), int(rng.integers(STRIPS)), rng.uniform(-.2, .2))
    return p


# --- texture ----------------------------------------------------------------------------------------------------------

def noise2(x, y, rng, px=256, py=64):
    v = rng.random((py, px))
    i, j = np.floor(x).astype(int), np.floor(y).astype(int)
    f, g = x - i, y - j
    f, g = f * f * (3 - 2 * f), g * g * (3 - 2 * g)
    at = lambda b, a: v[b % py, a % px]
    return (at(j, i) * (1 - f) + at(j, i + 1) * f) * (1 - g) + (at(j + 1, i) * (1 - f) + at(j + 1, i + 1) * f) * g


def strands(x, y, rng, clump, hair, length):
    """Altezza 0…1 dei peli: x di traverso e y lungo in mm; ciocche larghe `clump`, peli fini `hair`, lunghi `length`:
    ogni pelo dura poco, se corre per tutta la testa sembra legno."""
    x = x + clump * .8 * (noise2(x / clump / 2.5, y / length / 1.5, rng) - .5)
    big = noise2(x / clump, y / length / 1.6, rng)
    mid = noise2(x / clump * 2.9, y / length / 1.1, rng)
    fine = noise2(x / hair, y / length / .7, rng, 512)
    finer = noise2(x / hair * 1.8, y / length / .5, rng, 512)
    return big, mid, fine, finer


def paint(p, tex, rng, clump_mm, contrast):
    h = np.zeros((tex, tex))
    alpha = np.zeros((tex, tex))
    split = int(SPLIT * tex)
    # guscio
    rows = tex - split
    xs = (np.arange(tex) + .5) / tex
    ss = np.clip(((np.arange(rows) + .5 + split) / tex - SPLIT - 0.01) / (0.99 - SPLIT), 0, 1)
    X, Y = np.meshgrid(xs, ss)
    gi, gj = X * (len(p.angles) - 1.001), Y * (p.n - 1.001)
    i0, j0 = gi.astype(int), gj.astype(int)
    fx, fy = gi - i0, gj - j0
    d, reach, U = (f[i0, j0] * (1 - fx) * (1 - fy) + f[i0 + 1, j0] * fx * (1 - fy) + f[i0, j0 + 1] * (1 - fx) * fy
                   + f[i0 + 1, j0 + 1] * fx * fy for f in (p.dist, p.reach, p.flow))
    U = U + 200     # il rumore vuole valori positivi
    big, mid, fine, finer = strands(U, Y * 230 * (.6 if clump_mm < 7 else 1), rng, clump_mm, 1.1, 24)
    h[split:] = .14 * big + .20 * mid + .34 * fine + .32 * finer
    fringe = .55 * fine + .45 * finer + .25 * (mid - .5)
    fringe += .6 * (noise2(U / .9, Y * 30, rng, 512) - .5)   # peli corti sparsi: sfumatura
    alpha[split:] = np.clip(.5 + (d * 1000 + 2.0 - reach * fringe) * .35, 0, 1)
    # ciocche
    w = tex // STRIPS
    for k in range(STRIPS):
        x = (np.arange(w) + .5) / w * 2 - 1
        s = (np.arange(split) + .5) / split
        X, S = np.meshgrid(x, s)
        big, mid, fine, finer = strands((X + 1) * 7.5 + k * 40, S * 60, rng, 4.0, .8, 30)
        tone = .5 + .5 * ((k * 5) % STRIPS) / (STRIPS - 1)
        h[:split, k * w:(k + 1) * w] = (.08 * big + .18 * mid + .34 * fine + .32 * finer + .05 * tone + .06 * smooth(S, 0, .9)
                                       - .03 * X ** 2)
        half = np.interp(S, [0, .1, .5, .85, 1], [.70, .88, .85, .55, .25])
        side = (half - np.abs(X + .12 * np.sin(k * 2.1 + S * 3))) * 3.2 + .55 * (fine - .5) + .5 * (mid - .5)
        side = np.minimum(side, (.6 * mid + .4 * fine - .10 - .34 * smooth(S, .25, 1)) * 5)     # la ciocca si apre in fili
        tip = (1.02 - S - .42 * (.6 * mid + .4 * finer)) * 5
        root = (S - .20 * (.5 * mid + .5 * finer) * (.4 + X ** 2)) * 12
        alpha[:split, k * w:(k + 1) * w] = np.clip(.5 + np.minimum(np.minimum(side, tip), root), 0, 1)
    grey = np.clip(.76 + contrast * (h - np.median(h)), .16, 1)
    # rilievo: normali dalle altezze (verde in su, come vuole il glTF)
    gy, gx = np.gradient(h)
    n = np.stack([-gx * 2.2, -gy * 1.0, np.ones_like(h)], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    return grey, alpha, n * .5 + .5


def image(name, rgb, alpha, out, data):
    tex = rgb.shape[0]
    img = bpy.data.images.new(name, tex, tex, alpha=alpha is not None)
    if data:
        img.colorspace_settings.name = "Non-Color"
    px = np.ones((tex, tex, 4), np.float32)
    px[..., :3] = rgb
    if alpha is not None:
        px[..., 3] = alpha
        img.alpha_mode = "CHANNEL_PACKED"
    img.pixels[:] = px.ravel()
    img.filepath_raw = os.path.join(out, name + ".png")
    img.file_format = "PNG"
    img.save()
    img.pack()
    return img


def material(name, grey, alpha, normal, out):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    mat.use_backface_culling = False
    nt = mat.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Roughness"].default_value = 0.80
    color = nt.nodes.new("ShaderNodeTexImage")
    color.image = image(name + "_color", np.repeat(grey[..., None], 3, -1), alpha, out, False)
    clip = nt.nodes.new("ShaderNodeMath")     # l'export glTF lo legge come alphaMode MASK, soglia 0,5
    clip.operation = "GREATER_THAN"
    clip.inputs[1].default_value = 0.5
    nt.links.new(color.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(color.outputs["Alpha"], clip.inputs[0])
    nt.links.new(clip.outputs[0], bsdf.inputs["Alpha"])
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = image(name + "_normal", normal, None, out, True)
    nmap = nt.nodes.new("ShaderNodeNormalMap")
    nt.links.new(tex.outputs["Color"], nmap.inputs["Color"])
    nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def export(obj, path):
    arm = bpy.data.objects["Armature"]
    g = obj.vertex_groups.new(name="B-head")
    g.add(range(len(obj.data.vertices)), 1.0, "REPLACE")
    obj.parent = arm
    obj.matrix_parent_inverse = arm.matrix_world.inverted()
    obj.modifiers.new("Armature", "ARMATURE").object = arm
    bpy.ops.object.select_all(action="DESELECT")
    arm.select_set(True)
    obj.select_set(True)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_animations=False,
                              export_skins=True, export_yup=True)
    print("CARDS %s: %d triangoli → %s" % (obj.name, sum(len(p.vertices) - 2 for p in obj.data.polygons), path))


def main():
    p = argparse.ArgumentParser()
    p.add_argument("out_dir")
    p.add_argument("--full", default="char_body_base_male_v10")
    p.add_argument("--version", default="v03")
    p.add_argument("--tex", type=int, default=512)
    a = p.parse_args(sys.argv[sys.argv.index("--") + 1:])
    os.makedirs(a.out_dir, exist_ok=True)
    arm = bpy.data.objects["Armature"]
    if arm.animation_data:
        arm.animation_data.action = None
    for pb in arm.pose.bones:
        pb.matrix_basis.identity()
    bpy.context.view_layer.update()
    head = Head(bpy.data.objects[a.full])
    for name, make, seed, clump, contrast in (("char_hair_short", make_hair, 7, 7.0, 1.0),
                                              ("char_beard_boxed", make_beard, 12, 5.0, 1.0)):
        rng = np.random.default_rng(seed)
        piece = make(head, rng)
        obj = piece.build(name)
        obj.data.materials.append(material(name, *paint(piece, a.tex, rng, clump, contrast), a.out_dir))
        export(obj, os.path.join(a.out_dir, "%s_model_%s.glb" % (name, a.version)))


main()
