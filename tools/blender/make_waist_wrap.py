"""Panno alla vita del PG (quello che porta quando non ha braghe: BodyProfile.underwear), tutto da script attorno al corpo.

  blender.exe --background --factory-startup --python tools/blender/make_waist_wrap.py -- <corpo.blend> [--poses <pose.json>]
        [--out <file.glb>] [--blend <file.blend>] [--size 1024]

<corpo.blend> ha `Armature` e le parti `body_<regione>` (split_body.py). Rilanciato su un corpo cambiato, il panno si rifà
sulle sue misure. Pezzi: telo a tubo con l'orlo spesso, lembo davanti a punta (secondo strato), fascia di stoffa arrotolata,
due cinghie con fibbia. Pieghe grandi nella geometria, piccole nella normal map; colore, ORM e normal si dipingono qui.
La parte alta è in due mesh che i giacchi spengono: `wear_part_waist` (fascia e cinghie, fino a 0,935: hides "waist", tutti) e
`wear_part_hips` (fianchi, fino a 0,80: hides "hips", solo i giacchi lunghi). Sotto un corpetto corto i fianchi restano coperti.

Pesi: bacino sotto la fascia, poi le due cosce con passaggio morbido fra destra e sinistra. --poses (tools/godot/dump_skin_poses.gd)
sono le pose vere delle clip: dove una coscia buca il telo, il telo si allarga lì finché non la contiene (`clear_legs`).
"""
import json
import math
import os
import sys

import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree

PROJECT = os.environ.get("FROSTBORN_ROOT", os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
NAME = "char_underwear_wrap"

# Misure in metri, corpo in T-pose alto 1,85 (z = altezza, -y = davanti, +x = la sua sinistra).
CENTER_Y = -0.035
BELT = (0.985, 1.095)          # fascia: sotto e sopra
HEM = 0.575                    # orlo: appena sopra il ginocchio (0,53)
TIP = 0.475                    # punta del lembo
COLUMNS = 54
ROWS = [1.0, 0.935, 0.87, 0.80, 0.725, 0.65, HEM]
WAIST_ROW = 1                  # riga (0,935) dove finisce `wear_part_waist`: il corpetto più corto arriva a 0,875
SPLIT_ROW = 3                  # riga (0,80) dove finisce `wear_part_hips`: i giacchi lunghi arrivano a 0,72
GAP = 0.012                    # telo – pelle
SIDE_GAP = 0.007               # sui fianchi, più aderente: lì pendono le mani
LIP = 0.007                    # spessore dell'orlo
PANEL = (-0.62, 0.72)          # lembo: da qui a qui in radianti (0 = davanti, + = la sua sinistra)
PANEL_TIP = 0.05
PANEL_OFF = 0.011
BUCKLE = -0.62                 # le fibbie: davanti, verso la sua destra
SIDE_BLEND = 0.085             # mezza larghezza del passaggio coscia destra → sinistra
BACK_FOLLOW = 0.90             # dietro il telo segue un po' meno la coscia che va avanti
MAX_EXTRA = 0.015              # allargamento massimo chiesto dalle pose
RNG = np.random.default_rng(11)


def smooth(a, b, x):
    t = np.clip((np.asarray(x, float) - a) / (b - a), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def zone_of(row):
    """Zona della stoffa che finisce alla riga `row` di ROWS: vita, fianchi, o fondo ("")."""
    return "waist" if row <= WAIST_ROW else "hips" if row <= SPLIT_ROW else ""


# ---- corpo ---------------------------------------------------------------------------------------------------------

def body_mesh():
    """Vertici, triangoli (con la regione) e pesi {osso: array} delle parti del corpo che stanno sotto o vicino al panno."""
    verts, tris, weights = [], [], {}
    for region in ("torso", "pelvis", "thigh", "shin"):
        obj = bpy.data.objects["body_" + region]
        base = len(verts)
        names = {g.index: g.name for g in obj.vertex_groups}
        for v in obj.data.vertices:
            verts.append(tuple(obj.matrix_world @ v.co))
            for g in v.groups:
                weights.setdefault(names[g.group], {})[base + v.index] = g.weight
        obj.data.calc_loop_triangles()
        for t in obj.data.loop_triangles:
            tris.append([base + i for i in t.vertices] + [region])
    points = np.array(verts)
    table = {}
    for bone, some in weights.items():
        table[bone] = np.zeros(len(points))
        table[bone][list(some)] = list(some.values())
    total = sum(table.values())
    for bone in table:
        table[bone] /= np.maximum(total, 1e-6)
    return points, tris, table


def hull_radius(points, edges, z, angles):
    """Raggio dell'involucro convesso della sezione del corpo ad altezza z, visto da (0, CENTER_Y), per ogni angolo."""
    p, q = points[edges[:, 0]], points[edges[:, 1]]
    hit = (p[:, 2] - z) * (q[:, 2] - z) < 0
    p, q = p[hit], q[hit]
    at = p + (q - p) * ((z - p[:, 2]) / (q[:, 2] - p[:, 2]))[:, None]
    at = at[np.abs(at[:, 0]) < 0.32][:, :2] - [0, CENTER_Y]
    normals = np.linspace(-math.pi, math.pi, 360, endpoint=False)
    support = np.max(at @ np.stack([np.sin(normals), -np.cos(normals)]), axis=0)
    cosine = np.cos(angles[:, None] - normals[None, :])
    return np.min(np.where(cosine > 0.05, support[None, :] / np.maximum(cosine, 0.05), 9.0), axis=1)


class Shape:
    """Superficie liscia del telo: raggio in funzione di angolo e altezza. Scende dritto dal punto più largo, senza infilarsi sotto."""

    def __init__(self, points, tris):
        edges = np.array([(t[i], t[(i + 1) % 3]) for t in tris for i in range(3)])
        self.angles = np.linspace(-math.pi, math.pi, 145)
        self.z = np.arange(1.13, 0.43, -0.01)
        skin = np.array([hull_radius(points, edges, z, self.angles) for z in self.z])
        for _ in range(3):      # via i gradini delle sezioni
            skin[1:-1] = (skin[:-2] + skin[1:-1] * 2 + skin[2:]) / 4
        self.skin = skin
        side = np.abs(np.sin(self.angles)) ** 4
        cloth = skin + GAP + (SIDE_GAP - GAP) * side
        for i in range(1, len(self.z)):
            if self.z[i] < 0.98:
                cloth[i] = np.maximum(cloth[i], cloth[i - 1] - 0.0008)
        front = np.abs(np.cos(self.angles)) ** 1.5
        for i, z in enumerate(self.z):   # svasatura: niente ai fianchi, di più davanti e dietro dove la gamba va e viene
            cloth[i] += smooth(0.95, HEM, z) * (0.008 * (1 - side) + 0.022 * front)
        self.cloth = cloth

    def _at(self, table, angle, z):
        angle = np.clip(np.asarray(angle, float), -math.pi, math.pi)
        fa = (angle + math.pi) / (2 * math.pi) * (len(self.angles) - 1)
        fz = np.clip((self.z[0] - np.asarray(z, float)) / 0.01, 0, len(self.z) - 1.001)
        a0, z0 = np.floor(fa).astype(int).clip(0, len(self.angles) - 2), np.floor(fz).astype(int)
        ta, tz = fa - a0, fz - z0
        return ((table[z0, a0] * (1 - ta) + table[z0, a0 + 1] * ta) * (1 - tz)
                + (table[z0 + 1, a0] * (1 - ta) + table[z0 + 1, a0 + 1] * ta) * tz)

    def radius(self, angle, z):
        return self._at(self.cloth, angle, z)

    def body(self, angle, z):
        return self._at(self.skin, angle, z)


def place(angle, radius, z):
    return np.stack([np.sin(angle) * radius, CENTER_Y - np.cos(angle) * radius, np.broadcast_to(z, np.shape(angle))], axis=-1)


def outward(points):
    """Verso orizzontale dal centro del bacino, per spingere in dentro o in fuori."""
    v = np.asarray(points) - [0, CENTER_Y, 0]
    v[..., 2] = 0
    return v / np.linalg.norm(v, axis=-1, keepdims=True)


# ---- pieghe --------------------------------------------------------------------------------------------------------

class Folds:
    """Pieghe come creste sparse: ognuna ha un posto lungo il giro, una pendenza, un inizio e una fine in altezza."""

    def __init__(self, count, width, height, length, slope=0.12):
        self.at = (np.arange(count) + RNG.uniform(-0.32, 0.32, count)) / count * length
        self.slope = RNG.normal(0, slope, count)
        self.width = width * RNG.uniform(0.7, 1.4, count)
        self.height = height * RNG.uniform(0.45, 1.25, count)
        self.start = np.where(RNG.random(count) < 0.65, 0.0, RNG.uniform(0.05, 0.22, count))
        self.end = np.where(RNG.random(count) < 0.6, 0.8, RNG.uniform(0.2, 0.36, count))
        self.bend = RNG.uniform(-0.02, 0.02, count)
        self.phase = RNG.uniform(0, 6.28, count)
        self.length = length

    def __call__(self, s, d):
        s, d = np.asarray(s, float), np.asarray(d, float)
        out = np.zeros(np.broadcast(s, d).shape)
        for i in range(len(self.at)):
            x = s - (self.at[i] + self.slope[i] * d + self.bend[i] * np.sin(d * 11 + self.phase[i]))
            x = (x + self.length / 2) % self.length - self.length / 2
            w = self.width[i] * (0.75 + 1.3 * np.clip(d, 0, 1))
            x = np.where(x > 0, x * 1.5, x * 0.8)      # un fianco ripido e uno dolce, come la stoffa che ricade
            live = smooth(self.start[i], self.start[i] + 0.09, d) * (1 - smooth(self.end[i] - 0.12, self.end[i], d))
            out += self.height[i] * live * np.exp(-(x / w) ** 2)
        return out


def noise(shape, cell, octaves=4, seed=0):
    """Rumore morbido 0-1 su una griglia (h, w), celle di `cell` = (cy, cx) pixel, ripetuto in orizzontale."""
    rng = np.random.default_rng(seed)
    out, amp, total = np.zeros(shape), 1.0, 0.0
    for o in range(octaves):
        cy, cx = max(cell[0] / 2 ** o, 1.0), max(cell[1] / 2 ** o, 1.0)
        ny, nx = int(shape[0] / cy) + 3, max(int(round(shape[1] / cx)), 1)
        grid = rng.random((ny, nx))
        y, x = np.arange(shape[0]) / cy, np.arange(shape[1]) / shape[1] * nx
        y0, x0 = y.astype(int), x.astype(int) % nx
        ty, tx = smooth(0, 1, y - y0)[:, None], smooth(0, 1, x - np.floor(x))[None, :]
        x1 = (x0 + 1) % nx
        out += amp * ((grid[y0][:, x0] * (1 - tx) + grid[y0][:, x1] * tx) * (1 - ty)
                      + (grid[y0 + 1][:, x0] * (1 - tx) + grid[y0 + 1][:, x1] * tx) * ty)
        total += amp
        amp *= 0.5
    return out / total


def blur(a, n):
    for axis in (0, 1):
        for _ in range(2):
            pad = [(0, 0), (0, 0)]
            pad[axis] = (n, n + 1)
            c = np.cumsum(np.pad(a, pad, mode="wrap" if axis else "edge"), axis=axis)
            a = (np.take(c, range(2 * n, 2 * n + a.shape[axis]), axis=axis) - np.take(c, range(a.shape[axis]), axis=axis)) / (2 * n)
    return a


# ---- mesh ----------------------------------------------------------------------------------------------------------

class Piece:
    """Un pezzo: vertici, facce, UV per vertice (0-1 nell'atlante), pesi. Le normali si mediano fra vertici nello stesso posto."""

    def __init__(self):
        self.co, self.uv, self.faces, self.zone, self.weights = [], [], [], [], []
        self.hard = set()      # vertici a spigolo vivo (fibbie): normale della loro faccia

    def grid(self, points, uvs, zones=None):
        """points[riga][colonna] dall'alto; zones[r] = zona della fascia fra r e r+1 (`zone_of`)."""
        rows, cols = points.shape[:2]
        base = len(self.co)
        self.co += [tuple(p) for p in points.reshape(-1, 3)]
        self.uv += [tuple(p) for p in uvs.reshape(-1, 2)]
        for r in range(rows - 1):
            for c in range(cols - 1):
                a, b = base + r * cols + c, base + r * cols + c + 1
                self.faces.append([a, a + cols, b + cols, b])
                self.zone.append(zones[r] if zones else "waist")

    def normals(self):
        co = np.array(self.co)
        key = {}
        weld = np.array([key.setdefault(i if i in self.hard else tuple(np.round(p, 5)), len(key)) for i, p in enumerate(co)])
        total = np.zeros((len(key), 3))
        for f in self.faces:
            p = co[f]
            n = np.cross(p[2] - p[0], p[3] - p[1])
            for i in f:
                total[weld[i]] += n
        n = total[weld]
        return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)


def leg_weights(co):
    """Pesi del telo in un punto: dal bacino alle cosce appena sotto la fascia, come la pelle (più in basso, seduto la
    coscia buca il telo all'inguine; più in alto, in corsa il telo scavalca la fascia); sinistra/destra con passaggio morbido."""
    x, y, z = co
    back = float(smooth(-0.04, 0.08, y - CENTER_Y))        # dietro il passaggio è lungo: la stoffa si tende e non si stacca dalla fascia
    down = float(1 - smooth(0.86 - 0.08 * back, 1.01 - 0.01 * back, z)) * (1 - back * (1 - BACK_FOLLOW))
    left = float(smooth(-SIDE_BLEND, SIDE_BLEND, x))
    return {"B-hips": 1 - down, "B-thigh.L": down * left, "B-thigh.R": down * (1 - left)}


# ---- costruzione ---------------------------------------------------------------------------------------------------

# Atlante, in frazioni (u0, v0, u1, v1): telo, lembo (steso di lato), fascia, cinghie, metallo.
SKIRT_UV = (0.0, 0.005, 1.0, 0.485)
PANEL_UV = (0.005, 0.505, 0.60, 0.80)
BELT_UV = (0.0, 0.815, 1.0, 0.995)
STRAP_UV = (0.62, 0.70, 0.995, 0.75)
STRAP2_UV = (0.62, 0.76, 0.995, 0.805)
METAL_UV = (0.64, 0.52, 0.80, 0.68)
INSIDE = 0.035                 # telo: metri di rovescio sotto l'orlo, nell'atlante
PANEL_LONG = ROWS[0] - TIP + 0.01


def span(rect, u, v):
    return np.stack(np.broadcast_arrays(rect[0] + (rect[2] - rect[0]) * np.asarray(u, float),
                                        rect[1] + (rect[3] - rect[1]) * np.asarray(v, float)), axis=-1)


class Wrap:
    def __init__(self, shape):
        self.shape = shape
        ring = place(shape.angles, shape.radius(shape.angles, 0.8), 0.8)
        self.run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(ring, axis=0), axis=1))])
        self.loop = self.run[-1]
        # la cucitura delle UV sta dietro; colonne a passo uguale lungo il giro
        self.angle = np.interp(np.linspace(0, self.loop, COLUMNS + 1), self.run, shape.angles)
        self.big = Folds(13, 0.021, 0.013, self.loop)
        self.fine = Folds(38, 0.011, 0.0045, self.loop, 0.25)
        self.extra = np.zeros((len(ROWS), COLUMNS + 1))      # allargamenti chiesti dalle pose (clear_legs)
        self.jag = RNG.uniform(-0.009, 0.007, COLUMNS + 1)    # orlo consumato, non a filo
        self.jag[-1] = self.jag[0]
        inside = [j for j in range(COLUMNS + 1) if PANEL[0] <= self.angle[j] <= PANEL[1]]
        self.panel_cols = np.arange(inside[0], inside[-1] + 1)
        self.panel_s = (self.s(self.angle[inside[0]]), self.s(self.angle[inside[-1]]))

    def s(self, angle):
        return np.interp(angle, self.shape.angles, self.run)

    def skirt_points(self):
        z = np.repeat(np.array(ROWS)[:, None], COLUMNS + 1, axis=1)
        z[-1] += self.jag
        angle = np.broadcast_to(self.angle, z.shape)
        radius = self.shape.radius(angle, z) + self.big(self.s(angle), ROWS[0] - z) + self.extra
        radius[:, -1] = radius[:, 0]
        return place(angle, radius, z)

    def panel_bottom(self, angle):
        """Altezza del fondo del lembo: a punta."""
        k = np.where(angle < PANEL_TIP, (PANEL_TIP - angle) / (PANEL_TIP - PANEL[0]), (angle - PANEL_TIP) / (PANEL[1] - PANEL_TIP))
        return TIP + (HEM + 0.028 - TIP) * np.clip(k, 0, 1) ** 0.85

    def build(self):
        out = {"skirt": self.skirt(), "panel": self.panel(), "belt": self.belt()}
        # cinghie: sopra i due giri della fascia; ai capi rientrano nella stoffa
        for name, rect, t, a0, a1 in (("strap1", STRAP_UV, 0.29, -1.75, 0.75), ("strap2", STRAP2_UV, 0.72, -1.6, 1.0)):
            strap = Piece()
            ang = np.linspace(a0, a1, 12)
            base = 0.0255 - 0.018 * (1 - np.minimum(smooth(0, 0.35, ang - a0), smooth(0, 0.35, a1 - ang)))
            rows = []
            for dz, down in ((0.0115, 0.006), (0.0115, 0.0), (-0.0115, 0.0), (-0.0115, 0.006)):
                rows.append(self.belt_point(ang, t, base - down) + [0, 0, dz])
            strap.grid(np.array(rows), span(rect, np.linspace(0, 1, len(ang))[None, :], np.array([1, 0.88, 0.12, 0])[:, None]))
            self.buckle(strap, BUCKLE - (0.05 if name == "strap1" else -0.02), t)
            if name == "strap1":
                self.tail(strap, BUCKLE + 0.13, t, rect)
            out[name] = strap
        return out

    def skirt(self):
        """Telo: righe, più l'orlo spesso che torna in su dal rovescio."""
        skirt = Piece()
        points = self.skirt_points()
        low = HEM - INSIDE
        u = np.linspace(0, 1, COLUMNS + 1)[None, :]
        v = (points[..., 2] - low) / (ROWS[0] - low)
        skirt.grid(points, span(SKIRT_UV, u, v), [zone_of(r + 1) for r in range(len(ROWS) - 1)])
        last, away = points[-1], outward(points[-1])
        lip = np.stack([last, last - away * LIP + [0, 0, -0.001], last - away * LIP * 0.8 + [0, 0, 0.03]])
        skirt.grid(lip, span(SKIRT_UV, u, np.stack([v[-1], np.full(COLUMNS + 1, 0.045), np.full(COLUMNS + 1, 0.005)])), ["", ""])
        return skirt

    def panel(self):
        """Lembo: stesse colonne e righe del telo, un dito più fuori, così in ogni posa gli resta davanti."""
        panel = Piece()
        cols = self.panel_cols
        angle = self.angle[cols]
        bottom = self.panel_bottom(angle)
        rows = [np.maximum(z, bottom + 0.012 * (len(ROWS) - i)) for i, z in enumerate(ROWS[:-1])]
        rows += [bottom + (rows[-1] - bottom) * 0.45, bottom + RNG.uniform(-0.004, 0.004, len(cols))]
        z = np.array(rows)
        ang = np.broadcast_to(angle, z.shape)
        s = self.s(ang)
        wide = np.array([np.interp(-z[:, i], [-r for r in ROWS], self.extra[:, c]) for i, c in enumerate(cols)]).T
        radius = self.shape.radius(ang, z) + self.big(s, ROWS[0] - z) + wide + PANEL_OFF
        points = place(ang, radius, z)
        uv = span(PANEL_UV, (ROWS[0] - z) / PANEL_LONG, (s - s[0, 0]) / (s[0, -1] - s[0, 0]) * 0.9 + 0.05)
        panel.grid(points, uv, [zone_of(r + 1) for r in range(len(rows) - 1)])
        end, side = len(rows) - 1, len(cols) - 1
        rim = [(r, 0) for r in range(end)] + [(end, c) for c in range(side + 1)] + [(r, side) for r in range(end - 1, -1, -1)]
        outer = np.array([points[i] for i in rim])
        base = len(panel.co)
        panel.co += [tuple(p) for p in outer] + [tuple(p) for p in outer - outward(outer) * (PANEL_OFF - 0.003)]
        panel.uv += [tuple(uv[i]) for i in rim] * 2
        for i in range(len(rim) - 1):
            panel.faces.append([base + i, base + len(rim) + i, base + len(rim) + i + 1, base + i + 1])
            panel.zone.append(zone_of(max(rim[i][0], rim[i + 1][0])))
        return panel

    def belt(self):
        """Fascia: stoffa avvolta due volte, i giri ondeggiano salendo e scendendo."""
        belt = Piece()
        ang = np.linspace(-math.pi, math.pi, 31)
        profile = [(1.0, -0.006), (0.92, 0.014), (0.72, 0.020), (0.50, 0.011), (0.30, 0.022), (0.10, 0.017), (0.00, -0.004)]
        grid = np.array([self.belt_point(ang, t, off) for t, off in profile])
        belt.grid(grid, span(BELT_UV, np.linspace(0, 1, 31)[None, :], np.array([t for t, _ in profile])[:, None]))
        return belt

    def belt_point(self, ang, t, off):
        """Punto della fascia: t = 0 sotto … 1 sopra, off = quanto fuori dalla pelle."""
        ang, off = np.asarray(ang, float), np.asarray(off, float)
        z = BELT[0] + (BELT[1] - BELT[0]) * t + 0.006 * np.sin(ang + 0.6) + 0.004 * np.sin(2 * ang + 2.0) * (t - 0.5)
        base = self.shape.body(ang, z)
        if t < 0.4:            # il giro basso copre l'attacco del telo e del lembo
            base = np.where(off > 0, np.maximum(base, self.shape.radius(ang, ROWS[0]) - 0.002), base)
        return place(ang, base + off * np.where(off > 0, (1 + 0.14 * np.sin(3 * ang + 5 * t)) * (0.88 + 0.12 * np.cos(ang)), 1.0), z)

    def frame(self, angle, t, off):
        """Base ortonormale appoggiata alla fascia: origine, (lungo il giro, in su, in fuori)."""
        o, near = self.belt_point(np.array([angle, angle + 0.05]), t, off)
        side = (near - o) * [1, 1, 0]
        side /= np.linalg.norm(side)
        up = np.array([0.0, 0, 1])
        return o, np.array([side, up, np.cross(side, up)])

    def box(self, piece, o, axes, lo, hi, rect):
        """Barretta senza il fondo (è appoggiata): 5 facce a spigolo vivo."""
        c = np.array([[x, y, z] for z in (lo[2], hi[2]) for y in (lo[1], hi[1]) for x in (lo[0], hi[0])])
        world = o + c @ axes
        for quad, (i, j) in (([4, 5, 7, 6], (0, 1)), ([0, 1, 5, 4], (0, 2)), ([3, 2, 6, 7], (0, 2)), ([1, 3, 7, 5], (1, 2)), ([2, 0, 4, 6], (1, 2))):
            base = len(piece.co)
            piece.co += [tuple(world[k]) for k in quad]
            uv = np.clip(np.array([[c[k][i], c[k][j]] for k in quad]) / 0.045 + 0.5, 0.02, 0.98)
            piece.uv += [tuple(p) for p in span(rect, uv[:, 0], uv[:, 1])]
            piece.hard.update(range(base, base + 4))
            piece.faces.append([base, base + 1, base + 2, base + 3])
            piece.zone.append("waist")

    def buckle(self, piece, angle, t):
        o, axes = self.frame(angle, t, 0.0245)
        w, h, b, d = 0.021, 0.0195, 0.005, 0.0075
        for lo, hi in (((-w, h - b, 0), (w, h, d)), ((-w, -h, 0), (w, -h + b, d)), ((-w, -h + b, 0), (-w + b, h - b, d)),
                       ((w - b, -h + b, 0), (w, h - b, d)), ((-w, -0.002, d * 0.6), (w + 0.001, 0.002, d + 0.0015))):
            self.box(piece, o, axes, lo, hi, METAL_UV)

    def tail(self, piece, angle, t, rect):
        """Capo della cinghia che pende sopra il lembo."""
        o, (side, _, out) = self.frame(angle, t, 0.031)
        pts, uvs = [], []
        for i, (down, away) in enumerate(((0.012, 0.0), (0.05, 0.004), (0.10, 0.0), (0.135, -0.002))):
            c = o + side * (0.012 * i) + np.array([0, 0, -down]) + out * away
            half = 0.010 if i < 3 else 0.005
            pts.append([c - side * half, c + side * half])
            uvs.append(span(rect, 0.3 + i * 0.09, np.array([0.12, 0.88])))
        piece.grid(np.array(pts), np.array(uvs))


def clear_legs(wrap, body, poses, rounds=7):
    """Allarga il telo dove, nelle pose vere, la gamba lo buca. Lavora sul raggio a riposo di ogni vertice del telo."""
    points, tris, table = body
    to_gltf = np.array([[1, 0, 0], [0, 0, 1], [0, -1, 0]])     # Blender (z su) → glTF (y su)
    bones = {"Hips": "B-hips", "LeftUpperLeg": "B-thigh.L", "RightUpperLeg": "B-thigh.R", "LeftLowerLeg": "B-shin.L",
             "RightLowerLeg": "B-shin.R", "Spine": "B-spine"}
    index = [(poses["bones"].index(g), b) for g, b in bones.items()]
    leg = np.array(sorted({i for t in tris if t[3] == "thigh" for i in t[:3]}))
    leg = leg[points[leg][:, 2] > 0.44]
    leg_w = np.array([table.get(b, np.zeros(len(points)))[leg] for _, b in index])
    leg_w /= leg_w.sum(0)
    leg_g = np.c_[points[leg] @ to_gltf.T, np.ones(len(leg))]
    mats = [np.array(p["m"])[[i for i, _ in index]].reshape(-1, 3, 4) for p in poses["poses"]]
    legs = [np.einsum("bv,bij,vj->vi", leg_w, m, leg_g) for m in mats]
    rows, cols = len(ROWS), COLUMNS + 1
    quads = [(r * cols + c, (r + 1) * cols + c, (r + 1) * cols + c + 1, r * cols + c + 1) for r in range(rows - 1) for c in range(COLUMNS)]
    faces = [q[:3] for q in quads] + [(q[0], q[2], q[3]) for q in quads]
    report = {}
    for step in range(rounds + 1):
        rest = wrap.skirt_points().reshape(-1, 3)
        w = [leg_weights(p) for p in rest]
        w = np.array([[x.get(b, 0) for x in w] for _, b in index])
        cloth_g = np.c_[rest @ to_gltf.T, np.ones(len(rest))]
        push, worst, count = np.zeros(len(rest)), {}, 0
        for pose, m, body_at in zip(poses["poses"], mats, legs):
            cloth = np.einsum("bv,bij,vj->vi", w, m, cloth_g)
            tree = BVHTree.FromPolygons([Vector(p) for p in cloth], faces)
            low = cloth[-cols:]
            along = low[1:] - low[:-1]
            for p in body_at:
                at, normal, face, dist = tree.find_nearest(Vector(p), 0.08)
                if at is None:
                    continue
                out = (Vector(p) - at).dot(normal) + (0.003 if step < rounds else 0)
                if out <= 0:
                    continue
                k = np.clip(np.einsum("ij,ij->i", np.array(at) - low[:-1], along) / np.einsum("ij,ij->i", along, along), 0, 1)
                if np.linalg.norm(low[:-1] + along * k[:, None] - np.array(at), axis=1).min() < 0.002:
                    continue                              # il punto più vicino è l'orlo: la gamba è già sotto il telo
                count += 1
                worst[pose["clip"]] = max(worst.get(pose["clip"], 0), out)
                if out < 0.045:                           # di più è una coscia passata dall'altra parte: allargare non serve
                    for i in faces[face]:
                        push[i] = max(push[i], out)
        report = {k: round(v * 1000) for k, v in sorted(worst.items(), key=lambda kv: -kv[1])}
        print("GAMBE giro %d: %d punti fuori, mm per clip %s" % (step, count, report))
        if step == rounds:
            break
        push = push.reshape(rows, cols)
        push[:, 0] = np.maximum(push[:, 0], push[:, -1])
        ring = push[:, :-1]
        spread = np.maximum(ring, 0.7 * np.maximum(np.roll(ring, 1, 1), np.roll(ring, -1, 1)))     # non un bozzo: anche i vicini
        spread[1:] = np.maximum(spread[1:], 0.6 * spread[:-1])
        extra = wrap.extra[:, :-1] + spread * 0.7
        extra = extra * 0.7 + 0.15 * (np.roll(extra, 1, 1) + np.roll(extra, -1, 1))
        extra[0] = 0
        wrap.extra[:, :-1] = np.minimum(extra, MAX_EXTRA)
        wrap.extra[:, -1] = wrap.extra[:, 0]
    print("GAMBE allargamento massimo per riga (mm):", (wrap.extra.max(1) * 1000).round().tolist())
    return report


# ---- pittura -------------------------------------------------------------------------------------------------------

def rgb(*c):
    return np.array(c, float) / 255.0


WOOL, WOOL_DARK, WOOL_WORN = rgb(116, 99, 85), rgb(52, 42, 37), rgb(156, 138, 119)
BAND = rgb(98, 81, 70)
LEATHER, LEATHER_DARK, LEATHER_WORN = rgb(96, 63, 42), rgb(40, 26, 19), rgb(146, 108, 76)
THREAD = rgb(190, 165, 130)
IRON, IRON_DARK = rgb(186, 176, 160), rgb(92, 82, 72)


def mix(a, b, k):
    return a + (b - a) * np.clip(np.asarray(k), 0, 1)[..., None]


class Atlas:
    def __init__(self, size):
        self.size = size
        self.color = np.zeros((size, size, 3)) + WOOL
        self.normal = np.zeros((size, size, 3)) + [0.5, 0.5, 1.0]
        self.orm = np.zeros((size, size, 3)) + [1.0, 0.9, 0.0]

    def region(self, rect):
        x0, y0, x1, y1 = (int(round(k * self.size)) for k in rect)
        v, u = np.mgrid[y0:y1, x0:x1]
        return (slice(y0, y1), slice(x0, x1)), (u + 0.5 - x0) / (x1 - x0), (v + 0.5 - y0) / (y1 - y0)

    def put(self, at, color, height, size, ao, rough, metal=0.0):
        """height in metri; size = metri coperti dal riquadro (lungo u, lungo v)."""
        self.color[at] = np.clip(color, 0, 1)
        gx = np.gradient(height, axis=1) / (size[0] / height.shape[1])
        gy = np.gradient(height, axis=0) / (size[1] / height.shape[0])
        n = np.stack([-gx, -gy, np.ones_like(gx)], axis=-1)
        self.normal[at] = n / np.linalg.norm(n, axis=-1, keepdims=True) * 0.5 + 0.5
        self.orm[at] = np.stack(np.broadcast_arrays(np.clip(ao, 0, 1), np.clip(rough, 0, 1), metal), axis=-1)


def wool(full, fine, px, seed, base):
    """Colore della lana dal rilievo intero `full` (metri): solchi scuri, creste consumate, chiazze, fili."""
    shape = full.shape
    near = full - blur(full, max(int(0.006 / px), 1))
    far = full - blur(full, max(int(0.022 / px), 2))
    blotch = noise(shape, (90, 120), 4, seed)
    grain = noise(shape, (3, 7), 2, seed + 1) * 0.5 + noise(shape, (7, 3), 2, seed + 2) * 0.5
    color = mix(np.broadcast_to(base, shape + (3,)), WOOL_DARK, 0.55 * smooth(0.0, 0.005, -far) + 0.35 * smooth(0, 0.0014, -near))
    color = mix(color, WOOL_WORN, (0.42 * smooth(0.0008, 0.006, far) + 0.30 * smooth(0.0002, 0.0014, near)) * (0.5 + blotch))
    color = color * (0.80 + 0.42 * blotch)[..., None] * (0.80 + 0.40 * grain)[..., None]
    return color, 1 - 0.55 * smooth(0, 0.008, -far) - 0.25 * smooth(0, 0.002, -near), blotch, grain


def wrinkles(shape, cell, seed):
    return (noise(shape, cell, 4, seed) - 0.5) * 0.004 + (noise(shape, (4, 4), 2, seed + 1) - 0.5) * 0.0006


def stitches(along, across, pitch, half):
    """Punti di filo lungo una linea: 0-1. along e across in metri."""
    k = (along / pitch) % 1.0
    return smooth(half, half * 0.4, np.abs(across)) * smooth(0.12, 0.22, k) * (1 - smooth(0.70, 0.80, k))


def paint(wrap, size):
    a = Atlas(size)
    s0, s1 = wrap.panel_s

    # telo
    at, u, v = a.region(SKIRT_UV)
    tall = ROWS[0] - HEM + INSIDE
    s, z = u * wrap.loop, HEM - INSIDE + v * tall
    d, edge = ROWS[0] - z, z - HEM
    fine = wrap.fine(s, d) + wrinkles(u.shape, (60, 26), 3)
    color, ao, blotch, grain = wool(wrap.big(s, d) + fine, fine, wrap.loop / size, 21, WOOL)
    color = mix(color, WOOL_DARK * 0.9, 0.55 * smooth(0.13, 0.0, edge) * (0.35 + blotch))       # sporco che sale dal fondo
    threads = noise(u.shape, (26, 2.2), 1, 9)
    ragged = edge - 0.006 * noise(u.shape, (30, 9), 3, 8)
    color = mix(color, WOOL_WORN * 1.08, smooth(0.016, 0.002, ragged) * smooth(0.35, 0.75, threads) * 0.85)
    seam = stitches(s, edge - 0.026, 0.011, 0.0022)
    color = mix(color, WOOL_WORN, seam * 0.7)
    fine = fine - 0.0012 * smooth(0.004, 0.0, np.abs(edge - 0.026)) + 0.0014 * seam + 0.0012 * threads * smooth(0.016, 0, edge)
    color = mix(color, WOOL_DARK * 0.75, smooth(0.0, -0.008, edge))                             # rovescio
    under = smooth(0.045, 0.0, d - 0.012)                      # ombra della fascia, poi quella del lembo
    shade = smooth(0.03, 0.0, np.maximum(s0 - s, s - s1)) * (edge > 0)
    color = color * ((1 - 0.45 * under) * (1 - 0.45 * shade))[..., None]
    a.put(at, color, fine, (wrap.loop, tall), ao * (1 - 0.5 * under) * (1 - 0.4 * shade), 0.86 + 0.1 * grain)

    # lembo: u = quanto sotto la fascia, v = lungo il giro
    at, u, v = a.region(PANEL_UV)
    d, wide = u * PANEL_LONG, (s1 - s0) / 0.9
    s = s0 + (v - 0.05) * wide
    # pieghe di tensione a ventaglio dal nodo (le fibbie), più quelle del telo sotto
    dx, dy = s - wrap.s(BUCKLE), d + 0.03
    fan, dist = np.arctan2(dx, dy), np.hypot(dx, dy)
    fine = 0.4 * wrap.fine(s, d) + wrinkles(u.shape, (26, 60), 13)
    for i in range(9):
        middle, w, h = -0.12 + i * 0.155 + RNG.uniform(-0.05, 0.05), RNG.uniform(0.028, 0.05), RNG.uniform(0.0025, 0.0055)
        reach = RNG.uniform(0.26, 0.5)
        x = fan - middle - 0.25 * dist * (0.4 + 0.2 * i / 9)
        x = np.where(x > 0, x * 1.5, x * 0.8)
        fine += h * np.exp(-(x / w) ** 2) * smooth(0.03, 0.10, dist) * (1 - smooth(reach - 0.15, reach, dist))
    color, ao, blotch, grain = wool(wrap.big(s, d) + fine, fine, PANEL_LONG / u.shape[1], 31, WOOL * 1.05)
    foot = ROWS[0] - d - wrap.panel_bottom(np.interp(s, wrap.run, wrap.shape.angles))          # metri sopra il fondo a punta
    side = np.minimum(s - s0, s1 - s)
    border = np.minimum(foot * 0.86, side)
    low = foot * 0.86 < side
    color = mix(color, WOOL_DARK * 0.9, 0.5 * smooth(0.14, 0.0, foot) * (0.35 + blotch))
    hem = smooth(0.021, 0.018, border)                         # bordo ribattuto e cucito
    color = mix(color, color * 0.86, hem)
    color = mix(color, WOOL_DARK, smooth(0.0035, 0.0, np.abs(border - 0.0205)) * 0.7)
    seam = stitches(np.where(low, s, d), border - 0.0145, 0.011, 0.0022)
    color = mix(color, WOOL_WORN * 1.05, seam * 0.8)
    threads = np.where(low, noise(u.shape, (2.2, 26), 1, 15), noise(u.shape, (26, 2.2), 1, 16))
    color = mix(color, WOOL_WORN * 1.12, smooth(0.009, 0.001, border) * (0.35 + 0.65 * smooth(0.35, 0.7, threads)) * 0.85)
    under = smooth(0.045, 0.0, d - 0.012)
    a.put(at, color * (1 - 0.45 * under)[..., None], fine + 0.0016 * hem + 0.0012 * seam, (PANEL_LONG, wide), ao * (1 - 0.5 * under), 0.86 + 0.1 * grain)

    # fascia: stoffa attorcigliata, pieghe quasi parallele al giro
    at, u, v = a.region(BELT_UV)
    fine = wrinkles(u.shape, (18, 60), 23)
    turn = 2 * math.pi * u
    for i in range(17):
        c, w, h, ph = RNG.uniform(-0.1, 1.1), RNG.uniform(0.018, 0.045), RNG.uniform(0.0012, 0.0036), RNG.uniform(0, 6.28)
        turns = RNG.integers(1, 4)
        x = v - (c + 0.10 * np.sin(turns * turn + ph) + 0.03 * np.sin((turns + 4) * turn + ph * 2))
        live = smooth(0.25, 0.6, 0.5 + 0.5 * np.sin(RNG.integers(1, 4) * turn + ph * 3))
        fine += h * live * np.exp(-(np.where(x > 0, x * 1.6, x * 0.8) / w) ** 2)
    bulge = 0.006 * (np.exp(-((v - 0.27) / 0.16) ** 2) + np.exp(-((v - 0.76) / 0.14) ** 2))
    color, ao, blotch, grain = wool(bulge + fine, fine, 0.17 / u.shape[0], 41, BAND)
    groove = np.clip(smooth(0.07, 0.0, np.abs(v - 0.51)) + smooth(0.10, 0.0, v) + 0.8 * smooth(0.90, 1.0, v), 0, 1)
    a.put(at, color * (1 - 0.5 * groove)[..., None], fine, (0.98, 0.17), ao * (1 - 0.6 * groove), 0.84 + 0.1 * grain)

    # cinghie
    for rect, seed in ((STRAP_UV, 51), (STRAP2_UV, 61)):
        at, u, v = a.region(rect)
        blotch, grain = noise(u.shape, (20, 60), 4, seed), noise(u.shape, (5, 5), 3, seed + 1)
        rim = np.minimum(v, 1 - v)
        color = mix(np.broadcast_to(LEATHER, u.shape + (3,)), LEATHER_DARK, 0.75 * smooth(0.55, 0.3, blotch))
        color = mix(color, LEATHER_WORN, smooth(0.20, 0.12, rim) * (0.35 + 0.65 * grain) + 0.35 * smooth(0.6, 0.8, blotch))
        seam = stitches(u * 0.45, (rim - 0.27) * 0.03, 0.009, 0.0016)
        color = mix(color * (0.8 + 0.4 * grain)[..., None], THREAD, seam * 0.55)
        a.put(at, color, 0.0016 * smooth(0.0, 0.2, rim) + 0.0008 * seam + (grain - 0.5) * 0.0012, (0.45, 0.03), 1.0, 0.62 + 0.2 * grain)

    # fibbie: ferro battuto
    at, u, v = a.region(METAL_UV)
    blotch, grain = noise(u.shape, (30, 30), 4, 71), noise(u.shape, (8, 8), 3, 72)
    color = mix(np.broadcast_to(IRON, u.shape + (3,)), IRON_DARK, smooth(0.62, 0.35, blotch)) * (0.8 + 0.4 * grain)[..., None]
    a.put(at, color, (grain - 0.5) * 0.0010, (0.045, 0.045), 1.0, 0.45 + 0.25 * blotch, 0.6)
    return a


def image(name, pixels, size, color):
    k = pixels.shape[0] // size
    pixels = pixels.reshape(size, k, size, k, 3).mean((1, 3))
    img = bpy.data.images.new(name, size, size, alpha=False)
    img.colorspace_settings.name = "sRGB" if color else "Non-Color"
    img.pixels.foreach_set(np.dstack([pixels, np.ones((size, size))]).astype(np.float32).ravel())
    img.pack()
    return img


def material(atlas, size):
    mat = bpy.data.materials.new(NAME)
    mat.use_nodes = True
    mat.use_backface_culling = False
    tree = mat.node_tree
    shader = next(n for n in tree.nodes if n.type == "BSDF_PRINCIPLED")

    def texture(suffix, pixels, side, color):
        node = tree.nodes.new("ShaderNodeTexImage")
        node.image = image("%s_%s" % (NAME, suffix), pixels, side, color)
        return node
    tree.links.new(texture("color", atlas.color, size, True).outputs["Color"], shader.inputs["Base Color"])
    parts = tree.nodes.new("ShaderNodeSeparateColor")
    tree.links.new(texture("orm", atlas.orm, size // 2, False).outputs["Color"], parts.inputs["Color"])
    tree.links.new(parts.outputs["Green"], shader.inputs["Roughness"])
    tree.links.new(parts.outputs["Blue"], shader.inputs["Metallic"])
    group = bpy.data.node_groups.new("glTF Material Output", "ShaderNodeTree")   # l'occlusione nel glTF passa da qui
    group.interface.new_socket("Occlusion", socket_type="NodeSocketFloat")
    node = tree.nodes.new("ShaderNodeGroup")
    node.node_tree = group
    tree.links.new(parts.outputs["Red"], node.inputs["Occlusion"])
    bump = tree.nodes.new("ShaderNodeNormalMap")
    tree.links.new(texture("normal", atlas.normal, size, False).outputs["Color"], bump.inputs["Color"])
    tree.links.new(bump.outputs["Normal"], shader.inputs["Normal"])
    return mat


# ---- oggetti -------------------------------------------------------------------------------------------------------

def belt_weights(body):
    """Pesi della fascia: quelli della pelle lì vicino (bacino e schiena), mediati."""
    points, _, table = body
    tree = KDTree(len(points))
    for i, p in enumerate(points):
        tree.insert(p, i)
    tree.balance()

    def at(co):
        out = {"B-hips": 1e-6, "B-spine": 0.0, "B-thigh.L": 0.0, "B-thigh.R": 0.0}
        for _, i, dist in tree.find_n(co, 10):
            for bone in out:
                out[bone] += table[bone][i] / (dist + 0.01)
        total = sum(out.values())
        return {b: w / total for b, w in out.items()}
    return at


def make_object(name, pieces, zone, mat, armature):
    """Una mesh coi triangoli di una zona; normali calcolate sul pezzo intero, prima del taglio."""
    co, uv, faces, normals, weights = [], [], [], [], []
    for piece in pieces.values():
        smooth_normals = piece.normals()
        used = {}
        for f, own in zip(piece.faces, piece.zone):
            if own != zone:
                continue
            for i in f:
                if i not in used:
                    used[i] = len(co)
                    co.append(piece.co[i])
                    uv.append(piece.uv[i])
                    normals.append(smooth_normals[i])
                    weights.append(piece.weights[i])
            faces.append([used[i] for i in f])
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(co, [], faces)
    layer = mesh.uv_layers.new(name="UVMap")
    for loop in mesh.loops:
        layer.data[loop.index].uv = uv[loop.vertex_index]
    mesh.shade_smooth()
    mesh.normals_split_custom_set_from_vertices(normals)
    mesh.materials.append(mat)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    for bone in ("B-hips", "B-spine", "B-thigh.L", "B-thigh.R"):
        group = obj.vertex_groups.new(name=bone)
        for i, w in enumerate(weights):
            if w.get(bone, 0) > 0.001:
                group.add([i], w[bone], "REPLACE")
    obj.parent = armature
    obj.matrix_parent_inverse = armature.matrix_world.inverted()   # l'armatura è in centimetri
    obj.modifiers.new("Armature", "ARMATURE").object = armature
    tris = sum(len(f) - 2 for f in faces)
    print("STATS %s: %d triangoli, %d vertici" % (name, tris, len(co)))
    return obj, tris


def main():
    args = sys.argv[sys.argv.index("--") + 1:]
    option = lambda key, default=None: args[args.index(key) + 1] if key in args else default
    out = option("--out", os.path.join(PROJECT, "assets/characters/human/underwear/char_underwear_wrap_male_v01.glb"))
    size = int(option("--size", "1024"))
    bpy.ops.wm.open_mainfile(filepath=args[0])
    armature = bpy.data.objects["Armature"]
    if armature.animation_data:
        armature.animation_data.action = None
    for bone in armature.pose.bones:
        bone.matrix_basis = Matrix()
    bpy.context.view_layer.update()
    body = body_mesh()
    wrap = Wrap(Shape(body[0], body[1]))
    report = "non misurata"
    if option("--poses"):
        report = clear_legs(wrap, body, json.load(open(option("--poses"))))
    pieces = wrap.build()
    near_belt = belt_weights(body)
    for name, piece in pieces.items():
        piece.weights = [leg_weights(p) if name in ("skirt", "panel") else near_belt(p) for p in piece.co]
    mat = material(paint(wrap, 1024), size)      # l'atlante si dipinge sempre a 1024
    waist, a = make_object("wear_part_waist", pieces, "waist", mat, armature)
    hips, h = make_object("wear_part_hips", pieces, "hips", mat, armature)
    lower, b = make_object(NAME, pieces, "", mat, armature)
    bpy.ops.object.select_all(action="DESELECT")
    for obj in (armature, waist, hips, lower):
        obj.hide_set(False)
        obj.select_set(True)
    bpy.context.view_layer.objects.active = armature
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", use_selection=True, export_animations=False, export_skins=True,
                              export_yup=True)
    if option("--blend"):
        bpy.ops.wm.save_as_mainfile(filepath=option("--blend"), copy=True)
    print("WRAP ok: %d triangoli, giro %.2f m, pelle fuori (mm) %s → %s" % (a + h + b, wrap.loop, report, out))


main()
