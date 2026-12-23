"""Luoghi memorabili delle terre (docs/world.md → «Luoghi memorabili»): forme grandi fatte da modelli già approvati ingranditi e tagliati
(statua dei tumuli, teschio delle rovine) e da pezzi disegnati qui (tronco, costole, nave). Niente texture nel .glb: i materiali si chiamano
come i .tres che usano (wood_log, wood_plank, soil, bones, stone, sail) e li collega l'import.

Uso (Blender headless):
  blender --background --factory-startup --python tools/blender/make_landmarks.py -- <colossus|bones|pine|ship>

Il davanti guarda -Y in Blender (+Z in Godot), l'origine è a terra al centro.
"""
import math
import os
import random
import sys

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector, noise

OUT = "assets/environment/landmarks/{0}/landmark_{0}_model_v01.glb"
STATUE = "assets/environment/barrow/barrow_statue_base_model_v01.glb"
BONES = "assets/environment/ruins/bones/ruin_bones_base_model_v01.glb"
kind = sys.argv[sys.argv.index("--") + 1]
dice = random.Random({"colossus": 7, "bones": 11, "pine": 5, "ship": 21}[kind])
bpy.ops.wm.read_factory_settings(use_empty=True)


def lerp(a, b, k):
    return a + (b - a) * k


def smooth(a, b, x):
    k = min(max((x - a) / (b - a), 0.0), 1.0)
    return k * k * (3 - 2 * k)


class Shape:
    """Vertici, facce, UV e colori accumulati a mano; un materiale per faccia."""

    def __init__(self, name, mats):
        self.name, self.mats = name, mats
        self.co, self.faces, self.uv, self.col, self.mat = [], [], [], [], []

    def v(self, p):
        self.co.append(Vector(p))
        return len(self.co) - 1

    def face(self, ids, uvs, cols, mat):
        self.faces.append(tuple(ids))
        self.uv.append(uvs)
        self.col.append(cols)
        self.mat.append(self.mats.index(mat))

    def build(self, angle=42.0):
        me = bpy.data.meshes.new(self.name)
        me.from_pydata(self.co, [], self.faces)
        uv = me.uv_layers.new(name="UVMap")
        col = me.color_attributes.new("Color", "FLOAT_COLOR", "CORNER")
        for p in me.polygons:
            p.material_index = self.mat[p.index]
            p.use_smooth = True
            for k, li in enumerate(p.loop_indices):
                uv.data[li].uv = self.uv[p.index][k]
                col.data[li].color = (*self.col[p.index][k], 1.0)
        for m in self.mats:
            me.materials.append(bpy.data.materials.get(m) or bpy.data.materials.new(m))
        me.set_sharp_from_angle(angle=math.radians(angle))
        o = bpy.data.objects.new(self.name, me)
        bpy.context.scene.collection.objects.link(o)
        return o


def tube(s, pts, radii, sides, mat, u=(0.0, 1.0), v=(0.0, 1.0), mirror=False, tint=None, flat=1.0, bump=None, tip=False, seat=False,
         up=(0, 0, 1)):
    """Tubo lungo `pts`. u lungo, v attorno (mirror = va e torna, senza giunta). tint(p, n, k) → colore; bump(p, ang, k) → raggio in più."""
    pts = [Vector(p) for p in pts]
    n = len(pts)
    tangent = [(pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)]).normalized() for i in range(n)]
    side = tangent[0].cross(Vector(up))
    if side.length < 0.05:
        side = tangent[0].cross(Vector((1, 0, 0)))
    side.normalize()
    rings, normals = [], []
    for i in range(n):
        if i:
            side = tangent[i - 1].rotation_difference(tangent[i]) @ side
        other = side.cross(tangent[i]).normalized()
        ring, ns = [], []
        for j in range(sides):
            a = math.tau * j / sides
            d = side * math.cos(a) + other * math.sin(a) * flat
            r = radii[i] + (bump(pts[i], a, i / (n - 1)) if bump else 0.0)
            ring.append(s.v(pts[i] + d * r))
            ns.append(d.normalized())
        rings.append(ring)
        normals.append(ns)

    def paint(i, j):
        return tint(s.co[rings[i][j % sides]], normals[i][j % sides], i / (n - 1)) if tint else (1.0, 1.0, 1.0)

    def around(j):
        k = j / sides
        return lerp(v[0], v[1], 1 - abs(2 * k - 1) if mirror else k)

    for i in range(n - 1):
        for j in range(sides):
            a, b = rings[i][j], rings[i][(j + 1) % sides]
            c, d = rings[i + 1][(j + 1) % sides], rings[i + 1][j]
            u0, u1 = lerp(u[0], u[1], i / (n - 1)), lerp(u[0], u[1], (i + 1) / (n - 1))
            s.face((d, c, b, a), ((u1, around(j)), (u1, around(j + 1)), (u0, around(j + 1)), (u0, around(j))),
                   (paint(i + 1, j), paint(i + 1, j + 1), paint(i, j + 1), paint(i, j)), mat)
    for end, on in ((0, seat), (n - 1, tip)):
        if on:
            c = s.v(pts[end] + tangent[end] * (0.0 if end == 0 else radii[end] * 0.6))
            for j in range(sides):
                a, b = rings[end][j], rings[end][(j + 1) % sides]
                uu = lerp(u[0], u[1], end / (n - 1))
                s.face((a, b, c) if end == 0 else (b, a, c), ((uu, around(j)), (uu, around(j + 1)), (uu, around(j))), (paint(end, j),) * 3, mat)
    return rings


def box(s, at, size, turn, mat, tile=1.6, tint=(1, 1, 1), grain=0):
    """Asse: venatura (u) lungo l'asse `grain` della misura."""
    m = Matrix.Translation(Vector(at)) @ Euler(turn).to_matrix().to_4x4()
    h = Vector(size) * 0.5
    shift = dice.random()
    for ax in range(3):
        b, c = (ax + 1) % 3, (ax + 2) % 3
        for sign in (-1, 1):
            corners = ((-1, -1), (1, -1), (1, 1), (-1, 1)) if sign > 0 else ((-1, 1), (1, 1), (1, -1), (-1, -1))
            ids, uvs = [], []
            for x, y in corners:
                p = Vector()
                p[ax], p[b], p[c] = sign * h[ax], x * h[b], y * h[c]
                ids.append(s.v(m @ p))
                long, wide = (p[c], p[b]) if c == grain else (p[b], p[c])
                uvs.append((long / tile + shift, wide / tile + shift * 3.7))
            s.face(ids, uvs, (tint,) * 4, mat)


def load(path):
    bpy.ops.import_scene.gltf(filepath=path)
    o = max((o for o in bpy.context.scene.objects if o.type == "MESH"), key=lambda o: len(o.data.polygons))
    m = o.matrix_world.copy()
    o.parent = None
    o.data.transform(m)
    o.matrix_world = Matrix()
    for x in list(bpy.context.scene.objects):
        if x != o:
            bpy.data.objects.remove(x)
    return o


def material(name):
    return bpy.data.materials.get(name) or bpy.data.materials.new(name)


def rubble(s, at, r, mat, tint=(1, 1, 1)):
    """Sasso spigoloso, mezzo nella terra."""
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=1, radius=1.0)
    turn, seed = Euler([dice.uniform(0, 6) for _ in range(3)]).to_matrix(), Vector([dice.uniform(0, 99) for _ in range(3)])
    stretch = Vector((dice.uniform(0.8, 1.25), dice.uniform(0.7, 1.1), dice.uniform(0.55, 0.85)))
    ids = {}
    for v in bm.verts:
        p = turn @ v.co * (1.0 + 0.35 * noise.noise(v.co * 1.7 + seed))
        ids[v] = s.v(Vector(at) + Vector((p.x * stretch.x, p.y * stretch.y, p.z * stretch.z)) * r)
    for f in bm.faces:
        s.face([ids[v] for v in f.verts], [(v.co.x, v.co.y) for v in f.verts], (tint,) * 3, mat)
    bm.free()


# --- colosso spezzato ----------------------------------------------------------------------------------------------------------------
def colossus():
    """La statua dei tumuli, alta sette metri, caduta sulla schiena: dal basamento restano i piedi, il corpo è spezzato in vita e la
    testa è rotolata poco più in là. Viso, spada e mani guardano in su, dove sta la camera."""
    size = 2.7
    src = load(STATUE)
    feet, waist, neck = (0.5, (0.12, -0.10)), (1.14, (-0.16, 0.05)), (2.12, (0.05, -0.45))   # quota del taglio e sua pendenza
    cuts = {"Plinth": (None, feet), "Legs": (feet, waist), "Torso": (waist, neck), "Head": (neck, None)}
    out = []
    for name, (low, high) in cuts.items():
        o = bpy.data.objects.new(name, src.data.copy())
        bpy.context.scene.collection.objects.link(o)
        bm = bmesh.new()
        bm.from_mesh(o.data)
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)
        layer = bm.loops.layers.float_color.get("Color") or bm.loops.layers.color.get("Color")
        for cut, up in ((low, -1), (high, 1)):
            if not cut:
                continue
            at = Vector((0, 0, cut[0]))
            normal = Vector((cut[1][0], cut[1][1], 1.0)).normalized() * up
            res = bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=at, plane_no=normal, clear_outer=True)
            rim = [e for e in res["geom_cut"] if isinstance(e, bmesh.types.BMEdge)]
            new = bmesh.ops.triangle_fill(bm, use_beauty=True, edges=rim)["geom"]
            inside = [e for e in new if isinstance(e, bmesh.types.BMEdge) and e not in rim]
            bmesh.ops.subdivide_edges(bm, edges=[e for e in inside if e.calc_length() > 0.12], cuts=1)
            on = {v for v in bm.verts if abs((v.co - at).dot(normal)) < 1e-3}
            bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 3 and all(v in on for v in f.verts)])
            for v in on:   # la rottura non è un taglio: cresta e scheggia
                v.co += normal * (0.075 * noise.noise(v.co * 6.0) + 0.03 * noise.noise(v.co * 17.0))
            for f in bm.faces:
                if all(v in on for v in f.verts):
                    f.normal_update()
                    if f.normal.dot(normal) < 0:
                        f.normal_flip()
                    f.smooth = False
                    if layer:
                        for loop in f.loops:
                            loop[layer] = (0.86, 0.75, 0.0, 0.5)
        bm.to_mesh(o.data)
        bm.free()
        out.append(o)
    bpy.data.objects.remove(src)
    # posa: dove va il punto (0, 0, metà del pezzo), girato come (sdraiato = -90 su X, poi rollio e direzione), a che quota
    def lying(roll, yaw):
        return Matrix.Rotation(math.radians(yaw), 4, "Z") @ Matrix.Rotation(math.radians(-90), 4, "X") @ Matrix.Rotation(math.radians(roll), 4, "Z")

    poses = {
        "Plinth": (Vector((-2.75, -2.35, 0.25)), Matrix.Rotation(math.radians(-38), 4, "Z") @ Matrix.Rotation(math.radians(5), 4, "X"), 0.25),
        "Legs": (Vector((-0.75, -0.35, 0.22)), lying(8, -47), 0.82),
        "Torso": (Vector((1.0, 1.05, 0.3)), lying(-9, -58), 1.6),
        "Head": (Vector((3.05, 2.35, 0.2)), lying(24, -28), 2.42),
    }
    for o in out:
        spot, turn, middle = poses[o.name]
        o.data.transform(Matrix.Translation(spot) @ turn @ Matrix.Scale(size, 4) @ Matrix.Translation((0, 0, -middle)))
        o.data.materials.clear()
        o.data.materials.append(material("stone"))
        bm = bmesh.new()   # quello che sta sotto terra si toglie
        bm.from_mesh(o.data)
        bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, -0.4), plane_no=(0, 0, -1), clear_outer=True)
        bm.to_mesh(o.data)
        bm.free()
    s = Shape("Rubble", ("stone",))
    for at, r in (((-1.95, -0.75), 0.42), ((-0.55, -1.95), 0.36), ((0.75, -0.75), 0.4), ((-0.35, 1.35), 0.3), ((2.75, 1.05), 0.44), ((1.6, 2.75), 0.34),
                  ((4.2, 1.35), 0.26), ((-3.6, -0.55), 0.28), ((2.2, -0.35), 0.24)):
        rubble(s, (at[0], at[1], r * 0.2), r, "stone")
    s.build(20)


# --- ossa del gigante ----------------------------------------------------------------------------------------------------------------
def bones():
    """Una bestia dei tempi antichi: teschio con le corna, schiena sepolta e due file di costole fra cui si cammina."""
    size = 4.4
    src = load(BONES)
    bm = bmesh.new()
    bm.from_mesh(src.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)
    seen, gone = set(), []
    for v in bm.verts:   # resta il teschio con le corna: vertebre e ossa lunghe stanno a destra e in basso
        if v in seen:
            continue
        isle, stack = [], [v]
        seen.add(v)
        while stack:
            a = stack.pop()
            isle.append(a)
            for e in a.link_edges:
                b = e.other_vert(a)
                if b not in seen:
                    seen.add(b)
                    stack.append(b)
        mid = sum((a.co for a in isle), Vector()) / len(isle)
        if mid.x > 0.0 and mid.z < 0.2:
            gone += isle
    bmesh.ops.delete(bm, geom=gone, context="VERTS")
    bm.to_mesh(src.data)
    bm.free()
    src.name = "Skull"
    turn = Euler((math.radians(7), math.radians(-6), math.radians(-13))).to_matrix().to_4x4()
    src.data.transform(Matrix.Translation((0.35, -3.35, -0.42)) @ turn @ Matrix.Scale(size, 4) @ Matrix.Translation((0.08, 0.2, -0.02)))
    col = src.data.color_attributes.new("Color", "FLOAT_COLOR", "CORNER")
    for d in col.data:
        d.color = (1, 1, 1, 1)
    src.data.materials.clear()
    src.data.materials.append(material("bones"))

    s = Shape("Ribs", ("bones",))
    strip, knob = (0.138, 0.2), (0.86, 0.95)

    def soil(p, n, k):   # più scure e verdi verso terra
        g = smooth(-0.1, 1.1, p.z)
        return lerp(0.42, 1.0, g), lerp(0.44, 0.98, g), lerp(0.36, 0.94, g)

    spine = []
    for i in range(15):
        t = i / 14.0
        spine.append(Vector((0.5 * math.sin(t * 3.4 - 0.3), -1.75 + 8.3 * t,
                             0.14 - 0.94 * smooth(0.0, 0.2, t) + 0.98 * smooth(0.58, 0.76, t) - 0.4 * smooth(0.85, 1.0, t))))
    for i, p in enumerate(spine[:-1]):   # vertebre: corpo e spina; collo e coda, in mezzo sono sotto terra
        along = spine[i + 1] - p
        r = lerp(0.3, 0.13, smooth(0.35, 1.0, i / 13.0))
        if p.z + r < -0.05 and spine[i + 1].z + r < -0.05:
            continue
        tube(s, [p + along * 0.06, p + along * 0.28, p + along * 0.6, p + along * 0.84], [r * 1.12, r * 0.8, r * 0.8, r * 1.08], 8, "bones",
             u=(0.73, 0.88), v=knob, mirror=True, tint=soil, tip=True, seat=True)
        lean, mid = along.normalized() * 0.35, p + along * 0.45
        tube(s, [mid + Vector((0, 0, r * 0.5)), mid + lean * 0.4 + Vector((0, 0, r * 1.4)), mid + lean + Vector((0, 0, r * 2.0))],
             [r * 0.42, r * 0.3, r * 0.12], 5, "bones", u=(0.05, 0.3), v=strip, mirror=True, tint=soil, tip=True, flat=0.5)
    for i in range(6):   # costole a coppie, larghe in mezzo; due rotte
        base = spine[1].lerp(spine[9], i / 5.0)
        near = min(spine, key=lambda q: (q - base).length)
        grow = (0.8, 1.0, 1.08, 1.02, 0.86, 0.66)[i]
        for side in (-1, 1):
            broken = (i, side) in ((1, 1), (4, -1))
            lean = 0.22 * (i - 2) + dice.uniform(-0.12, 0.12)
            pts, radii = [], []
            for k in range(11):
                a = k / 10.0
                if broken and a > 0.45:
                    break
                ang = lerp(0.62, 2.75, a)      # quello che sta sotto terra non si fa
                pts.append(Vector((near.x + side * (0.2 + 1.75 * grow * math.sin(ang) * (1.0 - 0.1 * a)), base.y + lean * a * a,
                                   -0.8 * grow + grow * 1.82 * (1.0 - math.cos(ang)))))
                radii.append(lerp(0.17, 0.055, a ** 1.4) * (0.85 + 0.15 * grow))
            tube(s, pts, radii, 7, "bones", u=(0.02, 0.57), v=strip, mirror=True, tint=soil, tip=True, flat=1.35)
    for at, yaw in (((3.0, 0.2), 0.5), ((-2.75, 3.7), 2.4)):   # le due spezzate stanno a terra
        pts = []
        for k in range(8):
            a = k / 7.0
            pts.append(Vector((at[0], at[1], 0.05)) + Matrix.Rotation(yaw, 3, "Z") @ Vector((1.35 * (a - 0.5), 0.42 * math.sin(a * math.pi), 0.0)))
        tube(s, pts, [lerp(0.11, 0.045, k / 7.0) for k in range(8)], 7, "bones", u=(0.05, 0.4), v=strip, mirror=True,
             tint=lambda p, n, k: (0.8, 0.8, 0.72), tip=True, seat=True)
    s.build(50)


# --- il vecchio pino -----------------------------------------------------------------------------------------------------------------
def pine():
    """Un pino di mille anni sradicato: tronco cavo largo due metri, radici per aria, muschio sul dorso."""
    s = Shape("OldPine", ("wood_log", "soil"))
    start, length, rings = Vector((-3.3, 0.35, 0.92)), 8.6, 17
    seed = Vector((3.1, 7.7, 1.3))

    def bark(p, ang, k):
        ridge = 0.055 * math.sin(ang * 9 + 1.5 * noise.noise(p * 0.8 + seed)) + 0.03 * math.sin(ang * 17 + p.x * 0.7)
        return ridge + 0.16 * noise.noise(Vector((p.x * 0.55, math.cos(ang) * 1.3, math.sin(ang) * 1.3)) + seed) * lerp(1.0, 0.6, k)

    def moss(p, n, k):
        m = smooth(0.25, 0.85, n.z + 0.75 * noise.noise(p * 1.4 + seed)) * smooth(0.95, 0.7, k)
        dark = lerp(0.42, 1.0, smooth(0.05, 0.9, p.z))
        return lerp(0.8, 0.5, m) * dark, lerp(0.74, 0.74, m) * dark, lerp(0.66, 0.3, m) * dark

    pts, radii = [], []
    for i in range(rings):
        k = i / (rings - 1)
        flare = smooth(0.17, 0.0, k)
        pts.append(start + Vector((length * k, 0.34 * math.sin(k * 2.6 + 0.4) - 0.1, lerp(0.0, -0.34, k) + 0.1 * flare)))
        radii.append(lerp(0.98, 0.62, k) + 0.42 * flare)
    around = 4.0
    shell = tube(s, pts, radii, 20, "wood_log", u=(0.0, length / 1.9), v=(0.0, around), tint=moss, bump=bark)
    # punta rotta: schegge fuori, cavo scuro dentro
    last, end = shell[-1], pts[-1]
    axis = (pts[-1] - pts[-2]).normalized()
    hollow = []
    for j, vi in enumerate(last):
        out = s.co[vi] + axis * (dice.uniform(-0.45, 0.2) + (0.75 if j % 4 == 0 else 0.0) + 0.3 * noise.noise(s.co[vi] * 3.0))
        s.co[vi] = out
        spoke = out - end
        hollow.append(s.v(end + (spoke - axis * spoke.dot(axis)) * 0.74 - axis * 0.12))
    deep = [s.v(end - axis * 1.7 + (s.co[h] - end) * 0.62) for h in hollow]
    core = s.v(end - axis * 1.8)
    pale, dim, black = (1.25, 0.98, 0.7), (0.3, 0.22, 0.16), (0.03, 0.025, 0.02)
    n = len(last)
    for j in range(n):
        q = (j + 1) % n
        v0, v1 = j / n * around, (j + 1) / n * around
        s.face((hollow[j], hollow[q], last[q], last[j]), ((0.16, v0), (0.16, v1), (0, v1), (0, v0)), (dim, dim, pale, pale), "wood_log")
        s.face((deep[j], deep[q], hollow[q], hollow[j]), ((0.9, v0), (0.9, v1), (0.16, v1), (0.16, v0)), (black, black, dim, dim), "wood_log")
        s.face((core, deep[q], deep[j]), ((0.2, v0), (0, v1), (0, v0)), (black,) * 3, "wood_log")
    # zolla: la terra venuta su con le radici
    plate = pts[0] + Vector((-0.1, 0, 0.05))
    rows = [shell[0]]
    for r, back in ((1.5, -0.12), (1.12, -0.42), (0.55, -0.55)):
        row = []
        for vi in shell[0]:
            a = s.co[vi] - pts[0]
            d = Vector((0, a.y, a.z)).normalized()
            row.append(s.v(plate + d * r * (1.0 + 0.22 * noise.noise(d * 2.3 + Vector((back * 9, 0, 0)))) + Vector((back + 0.1 * noise.noise(d * 4.0), 0, 0))))
        rows.append(row)
    centre = s.v(plate + Vector((-0.58, 0, 0)))

    def dirt(vi):
        g = lerp(0.35, 0.85, smooth(-0.1, 1.6, s.co[vi].z))
        return g * 0.55, g * 0.56, g * 0.6

    def clod(ids):
        s.face(ids, [(s.co[i].y * 0.45, s.co[i].z * 0.45) for i in ids], [dirt(i) for i in ids], "soil")

    for a, b in zip(rows, rows[1:]):
        for j in range(n):
            q = (j + 1) % n
            clod((a[j], a[q], b[q], b[j]))
    for j in range(n):
        clod((rows[-1][j], rows[-1][(j + 1) % n], centre))

    def root_tint(p, n, k):
        g = lerp(0.45, 0.95, smooth(0.0, 1.2, p.z)) * lerp(0.75, 1.0, k)
        return 0.78 * g, 0.66 * g, 0.55 * g

    for i in range(13):
        a = math.tau * i / 13.0 + dice.uniform(-0.16, 0.16)
        d = Vector((0, math.cos(a), math.sin(a)))
        reach = dice.uniform(1.5, 2.5) if d.z > -0.35 else 0.9
        r0 = dice.uniform(0.22, 0.36)
        bend = Vector((dice.uniform(-1.3, 0.2), dice.uniform(-0.9, 0.9), dice.uniform(-1.1, 0.1)))
        path = [plate + d * 0.75 + Vector((0.12, 0, 0))]
        for k in range(1, 7):
            t = k / 6.0
            wobble = Vector((noise.noise(d * 5 + Vector((t * 4, 0, 0))), noise.noise(d * 7 + Vector((0, t * 4, 0))), 0)) * 0.55 * t
            path.append(plate + d * (0.75 + reach * t) + bend * t * t + Vector((-0.18 * t, 0, 0)) + wobble)
        tube(s, path, [lerp(r0, 0.03, (k / 6.0) ** 0.7) for k in range(7)], 7, "wood_log", u=(0, reach / 1.4), v=(0, 0.6), tint=root_tint, tip=True)
        if i % 2 == 0:
            fork = path[3]
            way = (path[4] - fork).normalized() * 0.8 + Vector((dice.uniform(-0.8, 0.1), dice.uniform(-0.9, 0.9), dice.uniform(-0.5, 0.8)))
            tube(s, [fork, fork + way * 0.4, fork + way * 0.75 + Vector((0, 0, -0.05)), fork + way * 1.05], [r0 * 0.5, r0 * 0.38, r0 * 0.22, 0.015], 5,
                 "wood_log", u=(0, 0.6), v=(0, 0.4), tint=root_tint, tip=True)
    # monconi dei rami
    for k, a, l, r in ((0.3, 1.2, 0.8, 0.16), (0.42, 2.3, 1.25, 0.19), (0.55, 0.75, 0.6, 0.13), (0.66, 1.75, 1.5, 0.17), (0.78, 2.6, 0.75, 0.12), (0.86, 1.05, 0.9, 0.11)):
        i = k * (rings - 1)
        d = Vector((0.45, -math.cos(a), math.sin(a))).normalized()
        base = pts[int(i)].lerp(pts[int(i) + 1], i % 1) + d * radii[int(i)] * 0.75
        tube(s, [base, base + d * l * 0.45, base + d * l + Vector((0.1, 0, 0.06))], [r, r * 0.78, r * 0.5], 7, "wood_log", u=(0, l / 1.6), v=(0, 0.7), tint=moss, tip=True)
    s.build(38)


# --- la nave ---------------------------------------------------------------------------------------------------------------------------
def ship():
    """Nave lunga portata fin quassù dal ghiaccio: prua a riccio, fasciame aperto, poppa strappata, albero e vela caduti sul fianco."""
    s = Shape("Hull", ("wood_plank", "wood_log"))
    half_len, beam, rows = 5.9, 1.42, 7
    heel = Matrix.Rotation(math.radians(13), 4, "Y") @ Matrix.Rotation(math.radians(-3.5), 4, "X")   # sbandata sul fianco, poppa più giù

    def place(p):
        return heel @ Vector(p) + Vector((0, 0, 0.12))

    def section(t, k):
        """t: -1 poppa … 1 prua; k: 0 chiglia … 1 bordo. Mezza larghezza e quota."""
        a = abs(t)
        b = beam * max(1.0 - a ** 2.5, 0.0) ** 0.78
        top = 0.98 + 1.25 * a ** 3.4
        keel = -0.42 + 1.25 * smooth(0.62, 1.06, a) * a
        return b * math.sin(k ** 0.82 * math.pi / 2) ** 0.92, lerp(keel, top, 0.3 * k + 0.7 * k ** 1.75)

    def hull(t, k, side, out=0.0):
        w, z = section(t, k)
        (w1, z1), (w2, z2) = section(t, max(k - 0.02, 0.0)), section(t, min(k + 0.02, 1.0))
        n = Vector((side * (z2 - z1), 0, w1 - w2))
        n = n.normalized() if n.length > 1e-9 else Vector((side, 0, 0))
        return Vector((side * w, -t * half_len, z)) + n * out

    cols = 23
    ts = [lerp(-0.7, 0.985, i / (cols - 1)) for i in range(cols)]
    holes = {(1, 3, 10), (1, 3, 11), (1, 4, 10), (1, 4, 11), (1, 4, 12), (1, 5, 11), (-1, 5, 6), (-1, 6, 5), (-1, 6, 6), (-1, 4, 15), (1, 6, 16)}
    for side in (-1, 1):
        for r in range(rows):
            k0, k1 = max(r / rows - 0.02, 0.0), (r + 1) / rows
            first = int(dice.uniform(0, 5)) + (2 if r > 3 else 0)
            shade, band = dice.uniform(0.72, 1.0), dice.randrange(8) / 8.0
            for c in range(first, cols - 1):
                if (side, r, c) in holes:
                    continue
                t0, t1 = ts[c], ts[c + 1]
                quad = [hull(t0, k0, side, 0.028), hull(t1, k0, side, 0.028), hull(t1, k1, side, 0.004), hull(t0, k1, side, 0.004)]
                inner = [hull(t0, k0, side, -0.03), hull(t1, k0, side, -0.03), hull(t1, k1, side, -0.035), hull(t0, k1, side, -0.035)]
                g = [lerp(0.5, 1.0, smooth(-0.3, 0.7, p.z)) * shade for p in quad]
                ids, ins = [s.v(place(p)) for p in quad], [s.v(place(p)) for p in inner]
                us = (t0 * half_len / 2.3, t1 * half_len / 2.3)
                uv = ((us[0], band), (us[1], band), (us[1], band + 0.12), (us[0], band + 0.12))
                paint = [(x, x * 0.96, x * 0.92) for x in g]
                dim = [(x * 0.62, x * 0.6, x * 0.58) for x in g]
                order = (3, 2, 1, 0) if side > 0 else (0, 1, 2, 3)      # il fuori guarda in fuori

                def add(four, uvs, tints):
                    turned = [four[q] for q in order], [uvs[q] for q in order], [tints[q] for q in order]
                    s.face(*turned, "wood_plank")

                add(ids, uv, paint)
                add([ins[3], ins[2], ins[1], ins[0]], [uv[3], uv[2], uv[1], uv[0]], [dim[3], dim[2], dim[1], dim[0]])
                add([ins[0], ins[1], ids[1], ids[0]], (uv[0], uv[1], uv[1], uv[0]), [(0.2, 0.19, 0.18)] * 4)
                broken, small = [(1.15, 0.95, 0.75)] * 4, ((0, 0), (0.03, 0), (0.03, 0.1), (0, 0.1))
                if c == first or (side, r, c - 1) in holes:      # teste rotte delle assi
                    add([ins[0], ids[0], ids[3], ins[3]], small, broken)
                if (side, r, c + 1) in holes:
                    add([ids[1], ins[1], ins[2], ids[2]], small, broken)
        rail = [place(hull(t, 1.0, side) + Vector((0, 0, 0.02))) for t in ts[4 if side > 0 else 7:]]
        tube(s, rail, [0.052] * len(rail), 5, "wood_log", u=(0, 4.5), v=(0, 0.2), tint=lambda p, n, k: (0.72, 0.66, 0.6), tip=True, seat=True)
    # ordinate: le costole della nave, scoperte a poppa
    for i, t in enumerate((-0.9, -0.74, -0.58, -0.42, -0.24, -0.06, 0.12, 0.3, 0.48, 0.66)):
        for side in (-1, 1):
            top = (0.55, 0.9, 0.78)[i] * dice.uniform(0.7, 1.05) if i < 3 else 1.0
            path = [place(hull(t, k * top, side, -0.075)) for k in (0.0, 0.16, 0.34, 0.52, 0.7, 0.86, 1.0)]
            tube(s, path, [0.062] * 7, 5, "wood_log", u=(0, 1.0), v=(0, 0.22), tint=lambda p, n, k: (0.6, 0.54, 0.48), tip=True)
    # chiglia e prua a riccio
    keel = [Vector((0, -t * half_len, section(t, 0.0)[1] - 0.05)) for t in (lerp(-0.98, 0.97, i / 11.0) for i in range(12))]
    y = -half_len
    neck = [Vector((0, y - 0.12, 1.35)), Vector((0, y - 0.42, 1.95)), Vector((0, y - 0.55, 2.5))]
    curl, centre = [], Vector((0, y - 0.13, 2.72))
    for i in range(13):
        ang, r = math.radians(180 + 445 * i / 12.0), lerp(0.42, 0.1, i / 12.0)     # sale davanti e si arrotola all'indietro
        curl.append(centre + Vector((0, math.cos(ang) * r, -math.sin(ang) * r)))
    tube(s, [place(p) for p in keel + neck + curl],
         [lerp(0.1, 0.115, i / 11.0) for i in range(12)] + [0.125, 0.12, 0.112] + [lerp(0.108, 0.035, i / 12.0) for i in range(13)], 7, "wood_log",
         u=(0, 8.0), v=(0, 0.5), tint=lambda p, n, k: (lerp(0.55, 0.95, k), lerp(0.5, 0.82, k), lerp(0.45, 0.7, k)), tip=True, seat=True, up=(1, 0, 0))
    # banchi dei rematori e pagliolo
    for t, whole in ((0.56, 1), (0.36, 1), (0.16, 0), (-0.14, 1), (-0.34, 0)):
        w, z = section(t, 0.62)
        box(s, place((0.0 if whole else -w * 0.45, -t * half_len, z)), (w * (1.96 if whole else 1.0), 0.3, 0.05),
            (0, math.radians(13 if whole else 30), dice.uniform(-0.05, 0.05)), "wood_plank", tint=(0.92, 0.86, 0.8))
    for i in range(6):
        t = lerp(-0.42, 0.52, i / 5.0)
        box(s, place((dice.uniform(-0.3, 0.3), -t * half_len, -0.2)), (0.34, 1.5, 0.04), (math.radians(-3.5), math.radians(13), dice.uniform(-0.2, 0.2)),
            "wood_plank", tint=(0.6, 0.57, 0.54), grain=1)
    # albero: il ceppo resta in piedi, il fusto è caduto di traverso

    def pole(p, n, k):
        return 0.82, 0.74, 0.66

    ring = tube(s, [place((0, 0.12, z)) for z in (-0.3, 0.5, 1.2, 1.85)], [0.17, 0.16, 0.15, 0.145], 9, "wood_log", u=(0, 1.3), v=(0, 0.5), tint=pole, tip=True)[-1]
    for j, vi in enumerate(ring):
        s.co[vi] = s.co[vi] + Vector((0, 0, (0.42 if j % 3 == 0 else 0.0) + dice.uniform(-0.12, 0.12)))
    tube(s, [(-0.25, 0.75, 1.42), (1.35, 1.15, 1.3), (3.0, 1.62, 0.72), (4.7, 2.1, 0.06)], [0.145, 0.135, 0.115, 0.085], 9, "wood_log", u=(0, 3.2), v=(0, 0.5),
         tint=pole, tip=True, seat=True)
    yard = [Vector((-1.12, -2.75, 1.62)), Vector((-1.22, -1.0, 1.55)), Vector((-1.2, 0.6, 1.5)), Vector((-1.1, 1.75, 1.46))]
    tube(s, yard, [0.05, 0.075, 0.075, 0.05], 7, "wood_log", u=(0, 3.4), v=(0, 0.3), tint=pole, tip=True, seat=True)
    # remi
    for a, b in (((-2.2, -2.5, 0.06), (-2.9, 1.2, 0.05)), ((-1.05, -1.3, 1.02), (-3.6, -0.2, 0.05)), ((2.7, -3.4, 0.05), (3.9, -0.6, 0.06))):
        a, b = Vector(a), Vector(b)
        tube(s, [a, a.lerp(b, 0.5), b], [0.036, 0.034, 0.032], 6, "wood_log", u=(0, 2.0), v=(0, 0.15), tint=lambda p, n, k: (0.95, 0.85, 0.74), tip=True, seat=True)
        way = (b - a).normalized()
        box(s, b + way * 0.32, (0.17, 0.72, 0.028), (0, 0, math.atan2(way.y, way.x) - math.pi / 2), "wood_plank", tint=(0.95, 0.86, 0.76), grain=1)
    # scudi: appesi fuori dal bordo a prua, uno a terra
    def shield(at, out, paint, r=0.44):
        out = Vector(out).normalized()
        side = out.cross(Vector((0, 0, 1)))
        side = side.normalized() if side.length > 0.2 else Vector((1, 0, 0))
        up, tilt = side.cross(out), dice.uniform(0, 1)
        at, n = Vector(at), 14
        rim = [at + (side * math.cos(math.tau * (k + tilt) / n) + up * math.sin(math.tau * (k + tilt) / n)) * r for k in range(n)]
        front, back = [s.v(q + out * 0.02) for q in rim], [s.v(q - out * 0.02) for q in rim]
        centre, behind = s.v(at + out * 0.055), s.v(at - out * 0.02)
        flat = [((q - at).dot(side) / 1.6 + tilt, (q - at).dot(up) / 1.6) for q in rim]
        mid = (tilt, 0.0)
        for k in range(n):
            j = (k + 1) % n
            tint = [tuple(x * (0.5 if (k * 4 // n) % 2 else 1.0) for x in paint)] * 3     # a quarti
            s.face((front[j], front[k], centre), (flat[j], flat[k], mid), tint, "wood_plank")
            s.face((back[k], back[j], behind), (flat[k], flat[j], mid), [(0.5, 0.46, 0.42)] * 3, "wood_plank")
            s.face((front[k], front[j], back[j], back[k]), (flat[k], flat[j], flat[j], flat[k]), [(0.35, 0.32, 0.3)] * 4, "wood_plank")
        boss = [at + (side * math.cos(math.tau * k / 8) + up * math.sin(math.tau * k / 8)) * 0.1 + out * 0.045 for k in range(8)]
        ids, top = [s.v(q) for q in boss], s.v(at + out * 0.12)
        for k in range(8):
            s.face((ids[(k + 1) % 8], ids[k], top), ((0, 0), (0.05, 0), (0.05, 0.05)), [(0.4, 0.43, 0.48)] * 3, "wood_plank")

    red, ochre, blue = (0.85, 0.2, 0.14), (1.0, 0.72, 0.32), (0.4, 0.55, 0.72)
    for side, paints in ((1, (red, ochre, blue)), (-1, (blue, red, ochre))):
        for t, paint in zip((0.66, 0.52, 0.38), paints):
            at, inner = place(hull(t, 0.93, side, 0.07)), place(hull(t, 0.93, side, 0.0))
            shield(at, at - inner, paint)
    shield((-2.35, -4.15, 0.1), (0.25, -0.1, 1.0), red)
    s.build(30)
    # la vela: dal pennone, sul bordo alto, attraversa lo scafo, scavalca il bordo basso e si allarga a terra; strisce rosse e chiare
    c = Shape("Sail", ("sail",))
    nu, nv, seed = 17, 15, Vector((4.0, 1.0, 9.0))
    fall = [Vector(q) for q in ((-1.2, 1.56), (-0.8, 1.2), (-0.3, 0.98), (0.3, 0.84), (0.85, 0.86), (1.2, 0.95), (1.42, 0.82), (1.55, 0.5), (1.75, 0.16),
                                (2.15, 0.06), (2.6, 0.05), (3.05, 0.05), (3.5, 0.05), (3.9, 0.05), (4.25, 0.05))]     # taglio: x e quota
    grid = []
    for j in range(nv):
        v, row = j / (nv - 1.0), []
        for i in range(nu):
            u = i / (nu - 1.0)
            fold = math.sin(u * 15 + 1.2 * math.sin(v * 3)) * 0.07 + 0.08 * noise.noise(Vector((u * 6, v * 5, 1)))
            lift = abs(fold) if v > 0.55 else fold * smooth(0.0, 0.2, v)
            p = Vector((fall[j].x + fold * (0.9 if 0.4 < v < 0.65 else 0.2), lerp(-2.45, 1.05, u) * (1.0 + 0.12 * v) + 0.5 * v * v, fall[j].y + lift))
            if j == nv - 1:
                p.x += dice.uniform(-0.6, 0.15)
            if i in (0, nu - 1):
                p.y += dice.uniform(-0.1, 0.22) * (1 if i == 0 else -1)
            row.append(c.v(p))
        grid.append(row)
    gone = {(11, 3), (12, 3), (12, 4), (13, 4), (13, 9), (13, 10), (3, 11), (4, 11), (3, 12), (13, 15), (12, 15), (13, 0), (12, 0)}
    red, pale = (0.2, 0.027, 0.022), (0.4, 0.35, 0.28)
    for j in range(nv - 1):
        for i in range(nu - 1):
            if (j, i) in gone:
                continue
            ids, tints = (grid[j][i], grid[j][i + 1], grid[j + 1][i + 1], grid[j + 1][i]), []
            for q in ids:
                p = c.co[q]
                d = lerp(0.72, 1.08, 0.5 + 0.9 * noise.noise(p * 2.1)) * lerp(0.8, 1.0, smooth(0.0, 0.5, p.z + 0.2))
                cloth = [x * d for x in (red if (i // 2) % 2 == 0 else pale)]
                frost = smooth(0.35, 0.8, 0.5 + noise.noise(p * Vector((1.3, 0.8, 1.3)) + seed)) * smooth(0.5, 0.1, p.z) * 0.9   # neve nelle pieghe
                tints.append(tuple(lerp(x, y, frost) for x, y in zip(cloth, (0.4, 0.46, 0.55))))
            c.face(ids, [(i / nu, j / nv), ((i + 1) / nu, j / nv), ((i + 1) / nu, (j + 1) / nv), (i / nu, (j + 1) / nv)], tints, "sail")
    c.build(80)


{"colossus": colossus, "bones": bones, "pine": pine, "ship": ship}[kind]()
for o in bpy.context.scene.objects:   # misura finale: ognuno sta in un cerchio di circa cinque metri
    o.data.transform(Matrix.Scale({"colossus": 1.0, "bones": 0.84, "pine": 0.92, "ship": 0.9}[kind], 4))


def footprint(points):
    """Il rettangolo più piccolo che li contiene, già in assi di Godot: centro x z, giro in gradi, lati."""
    best = None
    for deg in range(0, 90, 3):
        c, n = math.cos(math.radians(deg)), math.sin(math.radians(deg))
        a, b = [p.x * c + p.y * n for p in points], [-p.x * n + p.y * c for p in points]
        w, h = max(a) - min(a), max(b) - min(b)
        if best is None or w * h < best[0]:
            ma, mb = (max(a) + min(a)) / 2, (max(b) + min(b)) / 2
            best = (w * h, round(ma * c - mb * n, 2), round(-(ma * n + mb * c), 2), deg, round(w, 2), round(h, 2))
    return best[1:] if best else None


path = OUT.format({"colossus": "colossus", "bones": "giant_bones", "pine": "old_pine", "ship": "longship"}[kind])
os.makedirs(os.path.dirname(path), exist_ok=True)
tris, lo, hi = 0, Vector((9e9,) * 3), Vector((-9e9,) * 3)
for o in bpy.context.scene.objects:
    if o.type != "MESH":
        continue
    o.data.calc_loop_triangles()
    tris += len(o.data.loop_triangles)
    for v in o.data.vertices:
        for i in range(3):
            lo[i], hi[i] = min(lo[i], v.co[i]), max(hi[i], v.co[i])
    print("PEZZO", o.name, len(o.data.loop_triangles), "ingombro", footprint([v.co for v in o.data.vertices if 0.15 < v.co.z < 1.3]))
bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_apply=True, export_yup=True, export_image_format="NONE",
                          export_vertex_color="ACTIVE", export_all_vertex_colors=True)
print("STATS", kind, "tris", tris, "da", [round(x, 2) for x in lo], "a", [round(x, 2) for x in hi], "bytes", os.path.getsize(path))
