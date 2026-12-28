"""Oggetti lunghi disegnati stesi dritti e dipinti in metri: archi, frecce, faretre (modulo, non si lancia da solo).

Ogni pezzo sta su un asse dritto, in (n, b, s): n davanti, b di lato, s lungo l'asse. `LongPiece` raccoglie facce e UV in
metri; `unwrap` impacchetta l'atlante e dice per ogni suo punto materiale e posizione sul pezzo steso; lo script dipinge;
`build` fa la mesh coi punti messi dove serve (piegati, inclinati). Grane vere: art/concept/items/weapons/hammer/materials/.
"""
import functools
import math
from pathlib import Path

import bpy
import numpy as np

from atlas_paint import noise, pixels_of, smoothstep, store, texels

SAMPLES = Path(__file__).parents[2] / "art/concept/items/weapons/hammer/materials"


def ring(s: float, deep: float, wide: float, count: int, turn: float = 0.5) -> list:
    """Anello di punti (n, b, s) attorno all'asse; comincia da -n, così la giunta della texture sta dietro."""
    return [(deep * math.cos(math.pi + math.tau * (k + turn) / count), wide * math.sin(math.pi + math.tau * (k + turn) / count), s) for k in range(count)]


class LongPiece:
    def __init__(self) -> None:
        self.verts, self.painted = [], []                       # (n, b, s) vero e con cui si dipinge
        self.faces, self.parts, self.corners = [], [], []       # facce dipinte: vertici, materiale, UV in metri
        self.extra = []                                         # facce in più con le UV di una dipinta: (vertici, materiale, faccia, angoli)
        self.islands = 0

    def vert(self, n: float, b: float, s: float, paint: tuple = None) -> int:
        self.verts.append((n, b, s))
        self.painted.append(paint or (n, b, s))
        return len(self.verts) - 1

    def sweep(self, rows: list, part: int, chop: tuple = (), twin: bool = False, tip: tuple = None, foot: tuple = None, dense: float = 1.0) -> range:
        """Pelle fra anelli messi per s crescente; un punto può avere in più la s, o tutto (n, b, s), con cui si dipinge. `chop` = righe dove la striscia di
        texture si taglia; `twin` = anche a -s, con la stessa texture; `tip` e `foot` = punto che chiude in cima e in fondo."""
        count = len(rows[0])
        ids = [[self.vert(*q[:3], paint=q[3:] if len(q) == 6 else (q[0], q[1], q[-1])) for q in row] for row in rows]
        around = lambda row: sum(math.dist(row[k][:2], row[(k + 1) % count][:2]) for k in range(count))
        stops = [0, *chop, len(rows) - 1]
        made = []
        for first, last in zip(stops, stops[1:]):
            self.islands += 1
            girth = max(around(row) for row in rows[first:last + 1])
            for i in range(first, last):
                for k in range(count):
                    j = (k + 1) % count
                    made.append((ids[i][k], ids[i][j], ids[i + 1][j], ids[i + 1][k]))
                    self.corners.append([((self.islands * 9 + rows[r][c % count][-1]) * dense, c / count * girth * dense) for r, c in ((i, k), (i, k + 1), (i + 1, k + 1), (i + 1, k))])
        for end, row, first in ((tip, -1, stops[-2]), (foot, 0, 0)):
            if end:
                point = self.vert(*end)
                offset = self.islands if row else self.islands - len(stops) + 2
                girth = max(around(r) for r in (rows[first:] if row else rows[:stops[1] + 1]))
                for k in range(count):
                    j = (k + 1) % count
                    a, b = ((offset * 9 + rows[row][c][-1]) * dense for c in (k, j))
                    three = [(ids[row][k], (a, k / count * girth * dense)), (ids[row][j], (b, (k + 1) / count * girth * dense)), (point, ((offset * 9 + end[2]) * dense, (k + 0.5) / count * girth * dense))]
                    made.append(tuple(v for v, _ in (three if row else three[::-1])))
                    self.corners.append([uv for _, uv in (three if row else three[::-1])])
        self.faces += made
        self.parts += [part] * len(made)
        made = range(len(self.faces) - len(made), len(self.faces))
        if twin:
            self.copy(made, lambda n, b, s: (n, b, -s), flip=True)
        return made

    def strand(self, track: list, thick: float, start: float, part: int, count: int) -> None:
        """Cordone lungo i punti `track`; si dipinge per conto suo, con s che parte da `start`."""
        track = np.array(track)
        along = np.append(0, np.cumsum(np.linalg.norm(np.diff(track, axis=0), axis=1)))
        ahead = np.gradient(track, axis=0)
        ahead /= np.linalg.norm(ahead, axis=1, keepdims=True)
        up = track * (1, 1, 0) / np.linalg.norm(track[:, :2], axis=1, keepdims=True)
        side = np.cross(ahead, up)
        turns = [(math.cos(math.tau * k / count), math.sin(math.tau * k / count)) for k in range(count)]
        ids = [[self.vert(*(q + thick * (c * u + d * w)), paint=(thick * c, thick * d, start + far)) for c, d in turns] for q, u, w, far in zip(track, up, side, along)]
        self.islands += 1
        for i in range(len(track) - 1):
            for k in range(count):
                j = (k + 1) % count
                self.faces.append((ids[i][k], ids[i][j], ids[i + 1][j], ids[i + 1][k]))
                self.parts.append(part)
                self.corners.append([(self.islands * 9 + along[r], c / count * math.tau * thick) for r, c in ((i, k), (i, k + 1), (i + 1, k + 1), (i + 1, k))])

    def copy(self, made: range, move, flip: bool = False) -> None:
        """Le facce `made` anche da un'altra parte, con la stessa texture: `move` sposta un punto (n, b, s), `flip` = specchiate."""
        other = {v: self.vert(*move(*self.verts[v])) for v in dict.fromkeys(v for i in made for v in self.faces[i])}
        for i in made:
            f, order = self.faces[i], list(range(len(self.faces[i])))
            self.extra.append((tuple(other[v] for v in (f[::-1] if flip else f)), self.parts[i], i, order[::-1] if flip else order))

    def unwrap(self, px: int, dense: dict = {}) -> None:
        """Atlante di lato `px`; `dense` = quanto più fitta è la texture di un materiale (come nelle UV che gli sono state date).
        Per ogni punto della texture: `part` = materiale (-1 = vuoto), `spot` = (n, b, s) dipinto, `meter` = punti per metro."""
        sheet = bpy.data.meshes.new("steso")
        sheet.from_pydata(self.painted, [], self.faces)
        layer = sheet.uv_layers.new(name="UVMap")
        flat_uv = np.array([uv for f in self.corners for uv in f], np.float32)
        layer.data.foreach_set("uv", flat_uv.ravel())
        board = bpy.data.objects.new("steso", sheet)
        bpy.context.scene.collection.objects.link(board)
        bpy.context.view_layer.objects.active = board
        board.select_set(True)
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.uv.select_all(action="SELECT")
        bpy.ops.uv.pack_islands(rotate=True, rotate_method="CARDINAL", scale=True, margin_method="FRACTION", margin=0.006, shape_method="CONCAVE")
        bpy.ops.object.mode_set(mode="OBJECT")
        uv = np.empty(len(sheet.loops) * 2, np.float32)
        sheet.uv_layers.active.data.foreach_get("uv", uv)
        self.uv = uv = uv.reshape(-1, 2)
        self.owner, self.spot = texels(sheet, px, margin=max(4, px // 128))
        self.part = np.where(self.owner >= 0, np.array(self.parts + [-1])[self.owner], -1)
        self.loops = [list(p.loop_indices) for p in sheet.polygons]
        size = lambda pts: abs(sum(pts[i][0] * pts[(i + 1) % len(pts)][1] - pts[(i + 1) % len(pts)][0] * pts[i][1] for i in range(len(pts)))) / 2
        spread = [size([uv[i] for i in ids]) / max(size([flat_uv[i] for i in ids]), 1e-12) for ids in self.loops]
        self.meter = px * np.sqrt(np.append(np.array(spread) * np.array([dense.get(p, 1.0) for p in self.parts]) ** 2, 1.0))[self.owner]
        bpy.data.objects.remove(board)

    def build(self, name: str, label: str, where: np.ndarray, color: np.ndarray, height: np.ndarray, rough: np.ndarray, metal: np.ndarray, crease: dict, thin: bool = False) -> bpy.types.Object:
        """Modello coi punti in `where`, texture `<label>_color`, `_orm`, `_normal` (dal rilievo `height`, in metri) e spigoli vivi oltre i
        gradi `crease` del materiale; `thin` = si vede anche il rovescio. `kinds` = materiale di ogni faccia."""
        px = color.shape[0]
        step = [(np.roll(height, -1, a) - np.roll(height, 1, a)) / 2 * self.meter for a in (1, 0)]
        same = np.logical_and.reduce([np.roll(self.owner, w, a) >= 0 for w in (1, -1) for a in (0, 1)])
        normal = np.dstack([-np.clip(step[0], -1.2, 1.2) * same, -np.clip(step[1], -1.2, 1.2) * same, np.ones((px, px))])
        normal = normal / np.linalg.norm(normal, axis=2, keepdims=True) * 0.5 + 0.5
        mat = bpy.data.materials.new(name)
        mat.use_nodes = True
        mat.use_backface_culling = not thin
        tree = mat.node_tree
        shader = next(n for n in tree.nodes if n.type == "BSDF_PRINCIPLED")

        def picture(kind: str, data: np.ndarray, space: str) -> bpy.types.Node:
            image = bpy.data.images.new(f"{label}_{kind}", px, px, alpha=False)
            image.colorspace_settings.name = space
            store(image, np.dstack([data, np.ones((px, px))]))
            node = tree.nodes.new("ShaderNodeTexImage")
            node.image = image
            return node

        tree.links.new(picture("color", color, "sRGB").outputs["Color"], shader.inputs["Base Color"])
        split = tree.nodes.new("ShaderNodeSeparateColor")
        tree.links.new(picture("orm", np.dstack([np.ones((px, px)), rough, metal]), "Non-Color").outputs["Color"], split.inputs[0])
        tree.links.new(split.outputs[1], shader.inputs["Roughness"])
        tree.links.new(split.outputs[2], shader.inputs["Metallic"])
        bump = tree.nodes.new("ShaderNodeNormalMap")
        tree.links.new(picture("normal", normal, "Non-Color").outputs["Color"], bump.inputs["Color"])
        tree.links.new(bump.outputs["Normal"], shader.inputs["Normal"])

        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata(np.asarray(where).tolist(), [], self.faces + [f for f, *_ in self.extra])
        mesh.materials.append(mat)
        layer = mesh.uv_layers.new(name="UVMap")
        self.kinds = self.parts + [p for _, p, *_ in self.extra]
        layer.data.foreach_set("uv", np.concatenate([self.uv[self.loops[i]] for i in range(len(self.faces))] + [self.uv[[self.loops[i][c] for c in order]] for _, _, i, order in self.extra]).ravel())
        for p in mesh.polygons:
            p.use_smooth = True
        by_edge = {}
        for p in mesh.polygons:
            for key in p.edge_keys:
                by_edge.setdefault(key, []).append(p.index)
        for e in mesh.edges:
            pair = by_edge.get(e.key, ())
            if len(pair) == 2:
                a, b = (mesh.polygons[i] for i in pair)
                e.use_edge_sharp = a.normal.angle(b.normal, 0.0) > math.radians(min(crease[self.kinds[a.index]], crease[self.kinds[b.index]]))
        obj = bpy.data.objects.new(name, mesh)
        bpy.context.scene.collection.objects.link(obj)
        mesh.calc_loop_triangles()
        return obj

    def tris(self, mesh: bpy.types.Mesh, names: tuple) -> dict:
        return {names[k]: sum(self.kinds[t.polygon_index] == k for t in mesh.loop_triangles) for k in sorted(set(self.kinds))}


# --- pittura -----------------------------------------------------------------------------------
def mix(a, b, k: np.ndarray) -> np.ndarray:
    return np.asarray(a, np.float32) * (1 - k[..., None]) + np.asarray(b, np.float32) * k[..., None]


@functools.cache
def _sample(name: str) -> np.ndarray:
    return pixels_of(bpy.data.images.load(str(SAMPLES / f"{name}.jpg")))[..., :3]


def swatch(name: str, u: np.ndarray, v: np.ndarray, span: float, power: float) -> tuple:
    """Grana vera del materiale (rapporto col suo colore medio); `span` = metri di un campione."""
    data = _sample(name)
    last = data.shape[0] - 1
    u, v = ((1 - np.abs((t / span) % 2 - 1)) * last for t in (u, v))
    i, j = np.clip(u.astype(int), 0, last - 1), np.clip(v.astype(int), 0, last - 1)
    fu, fv = (u - i)[:, None], (v - j)[:, None]
    got = (data[j, i] * (1 - fu) + data[j, i + 1] * fu) * (1 - fv) + (data[j + 1, i] * (1 - fu) + data[j + 1, i + 1] * fu) * fv
    ratio = np.clip(got / data.mean((0, 1)), 0.35, 1.55) ** power
    return ratio, ratio.mean(1)


def path(points: tuple, x: np.ndarray, y: np.ndarray) -> tuple:
    """(distanza dalla spezzata, 0-1 lungo di essa)."""
    near, along = np.full(len(x), 1e9, np.float32), np.zeros(len(x), np.float32)
    for i, ((x0, y0), (x1, y1)) in enumerate(zip(points, points[1:])):
        dx, dy = x1 - x0, y1 - y0
        u = np.clip(((x - x0) * dx + (y - y0) * dy) / (dx * dx + dy * dy), 0, 1)
        d = np.hypot(x - x0 - u * dx, y - y0 - u * dy)
        along, near = np.where(d < near, (i + u) / (len(points) - 1), along), np.minimum(near, d)
    return near, along


def rope(u: np.ndarray, v: np.ndarray, p: np.ndarray, dull: np.ndarray, dark: tuple, light: tuple) -> tuple:
    """Corda di canapa ritorta: `u` metri lungo la corda, `v` da -0,5 a 0,5 di traverso. Colore e rilievo."""
    ply = np.abs(2 * ((u / 0.0088 + 1.25 * v) % 1) - 1)
    hair = noise(np.stack([u, v * 0.004 + u * 0.5, dull], axis=1), 850, 21, 2)
    round_ = np.sqrt(np.clip(1 - (2 * v) ** 2, 0, 1))
    c = mix(dark, light, np.clip(0.10 + 0.50 * round_ + 0.75 * (hair - 0.30), 0, 1))
    c = c * (1 - 0.42 * smoothstep(0.55, 1.0, ply))[:, None] * (0.84 + 0.32 * noise(p, 60, 22, 2))[:, None]
    return mix(np.asarray(dark) * 0.30, c, smoothstep(0.05, 0.50, round_)), 0.0016 * round_ - 0.0010 * smoothstep(0.5, 1.0, ply) + 0.0004 * hair


def bronze(p: np.ndarray, arc: np.ndarray, s: np.ndarray) -> tuple:
    """Bronzo del corvo: colore, rilievo, ruvidità, metallo."""
    ratio, fleck = swatch("bronze", arc + 0.2, s, 0.16, 1.0)
    old = smoothstep(0.48, 0.76, noise(p, 38, 51, 4))
    c = mix(mix((0.310, 0.222, 0.112), (0.530, 0.400, 0.215), noise(p, 30, 52, 3)), (0.190, 0.135, 0.075), 0.60 * old) * ratio
    return c, 0.0007 * np.clip(fleck - 1, -0.7, 0.7), 0.44 + 0.22 * old, 0.42 - 0.20 * old


def inside(points: tuple, s: np.ndarray, t: np.ndarray) -> np.ndarray:
    """Distanza dal bordo di un poligono, positiva dentro."""
    near, hit = np.full(len(s), 1e9, np.float32), np.zeros(len(s), bool)
    for (s0, t0), (s1, t1) in zip(points, points[1:] + points[:1]):
        ds, dt = s1 - s0, t1 - t0
        u = np.clip(((s - s0) * ds + (t - t0) * dt) / (ds * ds + dt * dt), 0, 1)
        near = np.minimum(near, np.hypot(s - s0 - u * ds, t - t0 - u * dt))
        if dt:
            hit ^= ((t0 > t) != (t1 > t)) & (s < s0 + ds * (t - t0) / dt)
    return np.where(hit, near, -near)


def braid(across: np.ndarray, a: np.ndarray, pace: np.ndarray, reach: float, thick: float, gap: float) -> tuple:
    """Treccia di tre nastri che passano uno sopra l'altro: (rilievo con segno, quanto si è vicini al mezzo del nastro)."""
    signed, high = [], []
    for k in range(3):
        t = a + math.tau * k / 3
        signed.append(thick - np.abs(across - reach * np.sin(t)) / np.sqrt(1 + (reach * pace * np.cos(t)) ** 2))
        high.append(np.sin(2 * t))
    signed, order = np.stack(signed), np.argsort(-np.stack(high), axis=0)
    seen = cover = np.full(len(a), -1.0, np.float32)
    for k in order:
        one = np.take_along_axis(signed, k[None], 0)[0]
        seen, cover = np.maximum(seen, np.minimum(one, -(cover + gap))), np.maximum(cover, one)
    return seen, signed.max(0)


def plume_half(u):
    """Penna d'acciaio: mezza larghezza lungo la penna (0 = attacco, 1 = punta), con la pancia a metà."""
    return np.interp(u, (0.0, 0.22, 0.50, 0.78, 1.0), (0.42, 0.84, 1.0, 0.66, 0.0))


def plume_arc(u):
    """Quanto la costa della penna si scosta dalla retta, in lunghezze: è appena ad arco."""
    return 0.055 * np.sin(np.pi * np.asarray(u) * 0.9) - 0.05 * np.asarray(u) ** 2


def plume(across: np.ndarray, t: np.ndarray, u: np.ndarray, long: np.ndarray, wide: np.ndarray, p: np.ndarray, light: np.ndarray) -> tuple:
    """Penna d'acciaio brunito con costa, barbe incise e filo molato: colore, rilievo, ruvidità, metallo. `light` = quanto è chiara."""
    w = across - plume_arc(u) * long
    q = np.abs(w) / np.maximum(plume_half(u) * wide, 0.0015)
    rim = np.maximum(plume_half(u) * wide, 0) * (1 - q)                             # metri dal bordo
    cloud, fine = noise(p, 45, 85, 3), noise(np.stack([w, t, u * 0.004], axis=1), 900, 86, 2)
    barb = ((u * long - 1.15 * np.abs(w)) / 0.0062) % 1                             # barbe a spina di pesce
    groove = np.exp(-(np.minimum(barb, 1 - barb) / 0.17) ** 2) * smoothstep(0.0022, 0.0040, rim) * smoothstep(0.0022, 0.0038, np.abs(w))
    c = mix((0.176, 0.160, 0.146), (0.345, 0.318, 0.292), np.clip(0.55 * cloud + 0.35 * fine + 0.25 * u, 0, 1)) * light[:, None]
    c = c * (1 - 0.50 * groove)[:, None]
    spine = np.exp(-(w / 0.0019) ** 2)
    c = mix(c, (0.520, 0.484, 0.446), 0.75 * spine)
    ground = 1 - smoothstep(0.0008, 0.0024 + 0.0014 * noise(p, 120, 87, 2), rim)
    c = mix(c, (0.760, 0.715, 0.660), 0.72 * ground * smoothstep(0.10, 0.35, u))
    c = c * (0.34 + 0.66 * smoothstep(0.02, 0.36, u))[:, None]                      # la radice sta all'ombra delle altre
    return c, 0.0010 * spine - 0.0009 * groove - 0.0006 * ground, 0.50 + 0.14 * cloud - 0.12 * ground, np.full(len(u), 0.22, np.float32)      # poco metallo: in ombra rifletterebbe il blu del cielo
