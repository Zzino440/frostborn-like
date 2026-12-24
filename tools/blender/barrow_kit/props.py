"""Gli arredi: poche facce, sagoma chiara dall'alto. Ogni tumulo ha i suoi (docs/dungeon.md → «Il kit»): il Cacciatore radici,
corna, pelli e ossa; il Fabbro ferro, scorie, catene e brace; il Gelido ghiaccio; il Senza Nome teschi, candele e acqua nera.
Quelli da muro hanno l'origine a terra sul filo del muro e guardano −Y; quelli d'angolo stanno nell'angolo di fondo a sinistra
(muro di fondo su +x, fianco su −y); gli altri al centro."""
from .core import *
from .doors import braid
from .shell import crest, masonry

QUARTER = math.radians(90)


# --- pezzi che tornano -----------------------------------------------------------------------------------------------------

def bone(p, at, length, turn, lean=0.0, r=0.03, lit=1.0):
    d = Vector((math.cos(turn) * math.cos(lean), math.sin(turn) * math.cos(lean), math.sin(lean)))
    a = Vector(at)
    p.tube([a - d * length / 2, a - d * length * 0.4, a + d * length * 0.4, a + d * length / 2], [r * 1.7, r * 0.85, r * 0.8, r * 1.8], 5,
           plain(lit, rng.uniform(0.35, 1.0)), mat="bone")


def skull(p, at, turn=0.0, s=1.0, nod=0.0, jaw=True, tint=0.8, matrix=None, light=1.0):
    """Teschio che guarda −Y: calotta, zigomi, orbite nere."""
    m = matrix or place(at, rz=turn, rx=nod, s=s)
    rings = []
    for y, rx, rz, z in ((0.13, 0.03, 0.03, 0.15), (0.10, 0.085, 0.08, 0.15), (0.02, 0.112, 0.105, 0.155), (-0.06, 0.1, 0.095, 0.15), (-0.105, 0.078, 0.075, 0.135), (-0.12, 0.03, 0.03, 0.13)):
        rings.append([Vector((math.cos(k / 7 * TAU) * rx, y, z + math.sin(k / 7 * TAU) * rz)) for k in range(7)])
    p.loft(rings, plain(light, tint), mat="bone", matrix=m)
    p.block((0, 0, 0), (0.115, 0.1, 0.09), matrix=m @ place((0, -0.085, 0.055)), bevel=0, jitter=0.004, mat="bone", tint=tint * 0.8, taper=(1.25, 1.0), light=light)
    for side in (-1, 1):
        p.lathe([(0.032, 0.0), (0.001, 0.004)], 5, plain(0.0, 0.0), mat="slag", matrix=m @ place((side * 0.042, -0.123, 0.135), rx=QUARTER + 0.12))
    p.block((0, 0, 0), (0.022, 0.012, 0.03), matrix=m @ place((0, -0.13, 0.092)), bevel=0, jitter=0, mat="slag", tint=0, light=0.0)


def ribs(p, at, turn=0.0, s=1.0, n=4):
    m = place(at, rz=turn, s=s)
    for i in range(n):
        y = i * 0.1 - 0.05 * n
        r = 0.17 - 0.012 * abs(i - 1) * i
        p.tube([m @ Vector((math.cos(a) * r, y + 0.03 * math.sin(a), 0.02 + math.sin(a) * r * 1.15)) for a in [k / 6 * math.pi for k in range(7)]],
               [0.008, 0.016, 0.018, 0.018, 0.018, 0.016, 0.008], 3, plain(1.0, 0.8), mat="bone")
    p.tube([m @ Vector((0, -0.05 * n - 0.06, 0.2)), m @ Vector((0, 0.05 * n, 0.21))], 0.026, 4, plain(1.0, 0.5), mat="bone")


def candle(p, x, y, z, h, r, lit=True):
    p.lathe([(r * 1.7, 0.0), (r, 0.04), (r * 0.95, h * 0.7), (r * 0.98, h), (0.001, h - 0.014)], 5,
            lambda c, n: (1.0, 0.8, (0.45 * max(0.0, (c.z - z) / h - 0.35) if lit else 0.0)), at=(x, y, z), mat="wax", wobble=0.08)
    p.block((x, y, z + h + 0.008), (0.012, 0.012, 0.035), bevel=0, jitter=0, mat="slag", tint=0.1, earth=0.7 if lit else 0.0)


def antler(p, root, side, s=1.0, sweep=0.0):
    """Un palco di cervo: l'asta e tre punte."""
    m = Matrix.Translation(root) @ Matrix.Diagonal((side * s, s, s, 1))
    stem = [Vector(v) for v in ((0, 0, 0), (0.14, -0.03, 0.1), (0.32, 0.0 + sweep, 0.26), (0.42, -0.06 + sweep, 0.5), (0.38, -0.14 + sweep, 0.74))]
    def limb(path, radii):
        pts = [m @ q for q in path]
        p.tube(pts, [r * s for r in radii], 5, plain(1.0, 0.6), mat="bone")
    limb(stem, [0.036, 0.032, 0.027, 0.02, 0.006])
    for at, d, l in ((1, Vector((0.06, -0.2, 0.16)), 1.0), (2, Vector((0.22, -0.06, 0.14)), 1.0), (3, Vector((0.2, 0.0, 0.16)), 0.9)):
        limb([stem[at], stem[at] + d * 0.55 * l + Vector((0, 0, -0.01)), stem[at] + d * l + Vector((0, 0, 0.05))], [0.024, 0.018, 0.005])


def plank_box(p, center, size, tint=0.5, mat="oak", **kw):
    p.block(center, size, bevel=kw.pop("bevel", 0.012), jitter=kw.pop("jitter", 0.006), mat=mat, tint=tint, **kw)


def sword(p, matrix, length=0.95, mat="iron"):
    """Spada con la punta in basso, origine sul pomo."""
    p.loft([[matrix @ Vector(v) for v in ((-w, 0, z), (0, -0.012, z), (w, 0, z), (0, 0.012, z))] for w, z in ((0.032, -0.2), (0.028, -0.2 - (length - 0.2) * 0.85), (0.002, -length))][::-1],
           plain(1.0, 1.0), mat=mat)
    p.block((0, 0, 0), (0.22, 0.03, 0.035), matrix=matrix @ place((0, 0, -0.19)), bevel=0.006, jitter=0, mat="bronze", tint=0.8)
    p.block((0, 0, 0), (0.03, 0.026, 0.15), matrix=matrix @ place((0, 0, -0.1)), bevel=0, jitter=0, mat="linen", tint=0.2)
    p.block((0, 0, 0), (0.06, 0.035, 0.045), matrix=matrix @ place((0, 0, -0.005)), bevel=0.01, jitter=0, mat="bronze", tint=0.8)


# --- tutti -----------------------------------------------------------------------------------------------------------------

def common():
    p = Piece("rubble", 0.5)
    for i in range(12):
        a, r = i * 2.4 + rng.uniform(-0.3, 0.3), 0.85 * math.sqrt((i + 0.3) / 12)
        s = rng.uniform(0.16, 0.3) * (1.7 - r)
        p.rock((math.cos(a) * r, math.sin(a) * r * 0.75, s * 0.24), (s * 1.3, s, s * 0.85), cuts=1, rough=0.14, square=0.35, rot=rng.uniform(0, 3), keep=SEEN + (BACK,))
    p.done(sharp=1.2, shade=0.8, reach=0.35)

    p = Piece("rubble_slope", 0.5, wall=True)          # frana contro il muro
    rows = []
    for j, (y, z) in enumerate(((-1.25, -0.03), (-0.9, 0.14), (-0.5, 0.42), (-0.15, 0.78), (0.05, 1.0))):
        rows.append([Vector(((i / 5 * 2 - 1) * (1.05 - 0.09 * j), y + (0.25 - 0.09 * j) * abs(i / 5 * 2 - 1) ** 2 + rng.uniform(-0.05, 0.05), max(-0.04, z * (1 - 0.75 * abs(i / 5 * 2 - 1) ** 2.2) - 0.03 + rng.uniform(-0.04, 0.05)))) for i in range(6)])
    p.grid(rows, plain(1.0, 0.4, 0.95))
    for i in range(13):
        x, t = rng.uniform(-0.8, 0.8), rng.uniform(0.0, 1.0)
        s = rng.uniform(0.16, 0.44)
        z = (1 - t) * 0.72 * (1 - 0.75 * abs(x) ** 2.2)
        p.rock((x, -0.12 - t * 1.0, z + s * 0.12), (s * 1.25, s, s * 0.8), cuts=1, rough=0.13, square=0.35, rot=rng.uniform(0, 3), keep=SEEN + (BACK,))
    p.done(sharp=1.2, shade=0.8, reach=0.35)

    p = Piece("bench", 0.5, atlas=True)
    plank_box(p, (0, -0.09, 0.42), (1.5, 0.17, 0.07), 0.8)
    plank_box(p, (0, 0.09, 0.415), (1.5, 0.17, 0.07), 0.5)
    for x in (-0.55, 0.55):
        plank_box(p, (x, 0, 0.2), (0.08, 0.34, 0.4), 0.3, mat="carved", fit=True)
    plank_box(p, (0, 0, 0.18), (1.1, 0.05, 0.07), 0.3)
    p.done()

    # tavola delle offerte: lunga, col telo che pende e le ciotole
    p = Piece("offering_table", 0.5, atlas=True)
    for i, y in enumerate((-0.3, -0.1, 0.1, 0.3)):
        plank_box(p, (rng.uniform(-0.02, 0.02), y, 0.78), (2.1, 0.195, 0.08), (0.7, 0.4, 0.9, 0.55)[i])
    for x in (-0.78, 0.78):
        plank_box(p, (x, 0, 0.38), (0.12, 0.6, 0.74), 0.4, mat="carved", fit=True)
    plank_box(p, (0, 0, 0.3), (1.5, 0.07, 0.1), 0.3)
    drop = [(-0.44, 0.38), (-0.43, 0.6), (-0.41, 0.835), (0.0, 0.832), (0.41, 0.835)]
    p.grid([[Vector((-0.34 + 0.68 * i / 3 + (0.02 * math.sin(i * 4 + j)), y, z + (0.05 * math.sin(i * 2.6) if j == 0 else 0))) for i in range(4)] for j, (y, z) in enumerate(drop)], plain(1.0, 0.7), mat="cloth")
    for x, y, r in ((-0.75, -0.05, 0.13), (0.0, 0.0, 0.17), (0.68, 0.12, 0.12)):
        p.lathe([(r * 0.45, 0.0), (r * 0.5, 0.02), (r * 0.95, 0.09), (r, 0.12), (r * 0.86, 0.115), (r * 0.6, 0.06), (0.001, 0.05)], 9,
                lambda c, n: (0.45 if c.z < 0.905 and n.z > 0.5 else 1.0, 0.8, 0.0), at=(x, y, 0.82), mat="bronze")
    skull(p, (0.4, -0.12, 0.8), 0.3, 1.0)
    candle(p, -0.95, 0.24, 0.82, 0.2, 0.035)
    candle(p, 0.95, 0.22, 0.82, 0.14, 0.04)
    candle(p, 0.86, 0.28, 0.82, 0.24, 0.03)
    p.done()

    p = Piece("carved_post", 1.0, atlas=True)              # palo scolpito con una testa di bestia in cima
    for a in range(4):
        m = Matrix.Rotation(QUARTER * a, 4, "Z")
        p.block((0, 0, 0), (0.24, 0.05, 1.9), matrix=m @ place((0, -0.1, 0.95)), bevel=0.012, jitter=0.003, mat="carved", tint=0.75, fit=True, keep=(m @ FRONT, UP))
    p.lathe([(0.24, 0.0), (0.22, 0.12), (0.17, 0.16)], 4, plain(1.0, 0.3), mat="old_oak", matrix=place((0, 0, 0), rz=QUARTER / 2))
    for z in (0.62, 1.86):
        p.lathe([(0.185, z - 0.05), (0.19, z), (0.185, z + 0.05)], 4, plain(1.0, 0.9), mat="iron", matrix=place((0, 0, 0), rz=QUARTER / 2))
    neck = [Vector((0, 0.03, 1.86)), Vector((0, 0.06, 2.05)), Vector((0, -0.02, 2.24)), Vector((0, -0.18, 2.3)), Vector((0, -0.34, 2.22)), Vector((0, -0.44, 2.12))]
    p.tube(neck, [0.15, 0.13, 0.135, 0.125, 0.085, 0.05], 6, plain(1.0, 0.95), mat="old_oak")
    for side in (-1, 1):
        p.tube([(side * 0.07, 0.0, 2.34), (side * 0.13, 0.14, 2.44), (side * 0.12, 0.26, 2.42)], [0.045, 0.035, 0.006], 4, plain(1.0, 0.6), mat="old_oak")
        p.lathe([(0.03, 0.0), (0.001, 0.02)], 5, plain(1.0, 1.0), mat="bronze", matrix=place((side * 0.105, -0.17, 2.34), ry=side * QUARTER))
    p.done(shade=0.7, reach=0.15)

    for name, open_ in (("coffin_closed", False), ("coffin_open", True)):
        p = Piece(name, 0.5, atlas=True)
        coffin(p, open_)
        p.done()

    p = Piece("shield_broken", 0.5, atlas=True, wall=True)      # appoggiato al muro, col bordo sfondato
    m = place((0, -0.2, 0.47), rx=QUARTER - 0.32)
    gone = {2, 3}
    r = 0.48
    for i in range(12):
        a0, a1 = i / 12 * TAU + 0.03, (i + 1) / 12 * TAU + 0.0
        rr = r * (0.55 if i in gone else 0.78 if i == 1 else 1.0)
        for z, up in ((0.03, True), (-0.012, False)):
            tri = [Vector((math.cos(a0) * 0.1, math.sin(a0) * 0.1, z + 0.03)), Vector((math.cos(a0) * rr, math.sin(a0) * rr, z)), Vector((math.cos(a1) * rr, math.sin(a1) * rr, z)), Vector((math.cos(a1) * 0.1, math.sin(a1) * 0.1, z + 0.03))]
            if up:
                p.grid([[m @ tri[1], m @ tri[2]], [m @ tri[0], m @ tri[3]]], plain(1.0, 0.9 if (i // 3) % 2 else 0.35), mat="cloth" if (i // 3) % 2 else "old_oak", fit=(0.12, 0.6))
        if i not in gone and i != 1:
            p.ribbon([m @ Vector((math.cos(a) * r, math.sin(a) * r, 0.022)) for a in (a0 - 0.03, (a0 + a1) / 2, a1)], 0.06, 0.02, m.to_3x3() @ UP, plain(1.0, 0.9), mat="iron")
    p.lathe([(0.15, 0.05), (0.12, 0.075), (0.09, 0.13), (0.001, 0.155)], 9, plain(1.0, 1.0), mat="iron", matrix=m)
    p.done()

    p = Piece("weapon_rack", 1.0, atlas=True, wall=True)       # rastrelliera: lance, asce, una spada
    for x in (-0.72, 0.72):
        plank_box(p, (x, -0.16, 0.7), (0.11, 0.14, 1.4), 0.4)
        plank_box(p, (x, -0.24, 0.05), (0.14, 0.5, 0.1), 0.3)
    for z in (0.42, 1.24):
        plank_box(p, (0, -0.2, z), (1.7, 0.08, 0.1), 0.8)
    for x, kind in ((-0.52, 0), (-0.26, 1), (0.02, 0), (0.28, 2), (0.54, 1)):
        lean = rng.uniform(-0.04, 0.04)
        top = Vector((x + lean, -0.12, 1.95 if kind == 0 else 1.5))
        low = Vector((x, -0.36, 0.03))
        if kind == 2:
            sword(p, place((x, -0.27, 1.42), rx=-0.1), 1.05)
            continue
        p.tube([low, top], 0.021, 5, plain(1.0, 0.8), mat="old_oak")
        d = (top - low).normalized()
        if kind == 0:
            p.loft([[top + d * z + v for v in (Vector((-w, 0, 0)), Vector((0, -0.016, 0)), Vector((w, 0, 0)), Vector((0, 0.016, 0)))] for w, z in ((0.018, -0.02), (0.05, 0.08), (0.001, 0.3))], plain(1.0, 1.0), mat="iron")
        else:
            blade = [(-0.03, 0.03), (0.09, 0.05), (0.2, 0.13), (0.24, 0.0), (0.2, -0.15), (0.09, -0.06), (-0.03, -0.05)]
            at = top - d * 0.1
            c = Vector((0.08, 0, 0))
            for s in (-1, 1):
                tmp = bmesh.new()
                mid = tmp.verts.new(at + c + Vector((0, s * 0.022, 0)))
                vs = [tmp.verts.new(at + Vector((u, 0, v))) for u, v in blade]
                uvs = []
                for i in range(len(vs)):
                    q = [mid, vs[i], vs[(i + 1) % len(vs)]]
                    tmp.faces.new(q if s > 0 else q[::-1])
                    uvs.append([p.cell_uv("iron", (v.co.x - at.x + 0.05) * 1.5, (v.co.z - at.z + 0.2) * 1.5) for v in (q if s > 0 else q[::-1])])
                tmp.normal_update()
                p._add(tmp, plain(1.0, 1.0), None, uvs)
                tmp.free()
    p.done()

    p = Piece("banner", 1.0, atlas=True, ground=False, wall=True)       # stendardo strappato appeso a un'asta
    p.tube([(-0.56, -0.13, 2.3), (0.56, -0.13, 2.3)], 0.026, 5, plain(1.0, 0.7), mat="old_oak")
    for x in (-0.45, 0.45):
        p.block((x, -0.07, 2.3), (0.04, 0.14, 0.05), bevel=0, jitter=0, mat="iron", tint=0.8)
    rows = []
    hem = [0.0, 0.22, 0.05, 0.3, 0.1, 0.42, 0.62]
    for j in range(6):
        t = j / 5
        rows.append([Vector((-0.42 + 0.84 * i / 6, -0.13 - 0.045 * math.sin(i * 1.9 + j * 0.5) * t - 0.02, 2.28 - (1.55 - hem[i]) * t)) for i in range(7)])
    p.grid(rows[::-1], lambda c, n: (0.8 + 0.2 * math.sin(c.x * 16), 0.8, 0.0), mat="cloth")
    p.done(1.4, shade=0.5)

    p = Piece("cobweb", 0.0, atlas=True, ground=False)         # ragnatela nell'angolo in alto: fili veri, niente trasparenza
    corner = Vector((0, 0, 2.45))
    ends = [Vector((0.95, -0.02, 2.42)), Vector((0.75, -0.02, 1.75)), Vector((0.3, -0.1, 1.45)), Vector((0.02, -0.7, 1.7)), Vector((0.02, -0.95, 2.4))]
    look = Vector((0.6, -0.6, 0.55)).normalized()
    for e in ends:
        p.ribbon([corner, corner.lerp(e, 0.5), e], 0.014, 0.0, look, plain(0.75, 1.0), mat="linen")
    for t in (0.28, 0.48, 0.68, 0.86):
        for a, b in zip(ends, ends[1:]):
            u, v = corner.lerp(a, t), corner.lerp(b, t)
            sag = (u + v) / 2 + (corner - (u + v) / 2) * 0.13
            p.ribbon([u, sag, v], 0.011, 0.0, look, plain(0.6, 0.9), mat="linen")
    p.done(shade=0)

    p = Piece("urn_heap", 0.5, atlas=True)                      # vasi ammucchiati, uno rovesciato (coccio)
    pots = (((0.13, 0.0), (0.25, 0.2), (0.27, 0.34), (0.19, 0.47), (0.12, 0.54), (0.16, 0.61), (0.1, 0.61), (0.08, 0.48)),
            ((0.17, 0.0), (0.3, 0.16), (0.31, 0.24), (0.2, 0.37), (0.23, 0.42), (0.17, 0.42), (0.13, 0.3)))
    for k, m in ((0, place((-0.3, 0.12, 0))), (1, place((0.28, 0.2, 0))), (1, place((-0.02, -0.28, 0), s=0.8)), (0, place((0.5, -0.28, 0.22), rx=1.45, rz=0.9, s=0.85)), (0, place((-0.62, -0.2, 0), s=0.7))):
        top = pots[k][-3][1]
        p.lathe(pots[k], 10, plain(1.0, rng.uniform(0.3, 1.0)), mat="clay", matrix=m)
        p.lathe([(0.12, top * 0.8), (0.001, top * 0.8)], 10, plain(0.05, 0.0), mat="slag", matrix=m)
    p.done(1.2)

    p = Piece("standing_stone", 1.0)                # pietra ritta con un intreccio scolpito
    p.rock((0, 0, 0.98), (0.82, 0.4, 2.1), cuts=3, rough=0.05, square=0.78, tint=0.8, earth=0.15)
    p.block((0, -0.17, 1.02), (0.42, 0.08, 1.2), bevel=0.02, jitter=0.006, tint=0.9, light=0.72, keep=SEEN)
    braid(p, (0, -0.21, 0.48), (0, -0.21, 1.56), FRONT, 0.12, 0.09, 0.045, 2.0, plain(1.0, 1.0), steps=8)
    for a in range(5):
        s = rng.uniform(0.2, 0.34)
        p.rock((math.cos(a * 1.3) * 0.5, math.sin(a * 1.3) * 0.34, s * 0.2), (s * 1.3, s, s * 0.7), cuts=0, rough=0.15, rot=a, keep=SEEN + (BACK,))
    p.done()
    p = Piece("standing_stone_fallen", 0.5)
    m = place((0, 0, 0.24), rz=0.5, rx=0.04, ry=QUARTER - 0.08)
    p.rock((0, 0, 0), (0.42, 0.8, 1.9), cuts=3, rough=0.12, square=0.62, tint=0.75, matrix=m)
    p.rock((-0.95, -0.52, 0.16), (0.6, 0.62, 0.42), cuts=1, rough=0.12, rot=0.4, tint=0.7)
    for a in range(5):
        s = rng.uniform(0.12, 0.26)
        p.rock((rng.uniform(-1.0, 1.0), rng.uniform(-0.7, 0.7), s * 0.2), (s * 1.3, s, s * 0.7), cuts=0, rough=0.15, rot=a, keep=SEEN + (BACK,))
    p.done()


# --- il Cacciatore ------------------------------------------------------------------------------------------------------------

def hunter():
    p = Piece("bone_heap", 0.5, atlas=True)
    rows = [[Vector((math.cos(a) * r, math.sin(a) * r * 0.8, z)) for a in [k / 9 * TAU for k in range(9)]] for r, z in ((0.62, -0.02), (0.45, 0.1), (0.22, 0.2), (0.0, 0.22))]
    p.loft(rows, plain(0.9, 0.5), mat="slag")
    for i in range(13):
        a, r = i * 2.4, 0.62 * math.sqrt((i + 0.4) / 13)
        bone(p, (math.cos(a) * r, math.sin(a) * r * 0.8, 0.27 - r * 0.36), rng.uniform(0.3, 0.5), rng.uniform(0, 3), rng.uniform(-0.25, 0.25), rng.uniform(0.022, 0.032))
    ribs(p, (-0.22, 0.1, 0.16), 0.7, 1.15)
    skull(p, (0.24, -0.3, 0.1), 0.35, 1.05)
    skull(p, (0.02, 0.05, 0.25), -0.5, 1.0, -0.2)
    p.done()

    p = Piece("antlers", 1.0, atlas=True, ground=False, wall=True)       # trofeo a muro: assi, teschio di cervo, palco largo
    p.block((0, -0.05, 1.62), (0.34, 0.07, 0.5), bevel=0.02, jitter=0.006, mat="old_oak", tint=0.4)
    p.loft([[Vector((math.cos(k / 6 * TAU) * rx, y + math.sin(k / 6 * TAU) * 0.05 - 0.04, z)) for k in range(6)][::1] for rx, y, z in ((0.03, -0.12, 1.36), (0.045, -0.13, 1.4), (0.06, -0.11, 1.56), (0.1, -0.09, 1.7), (0.07, -0.08, 1.8), (0.01, -0.08, 1.82))], plain(1.0, 0.9), mat="bone")
    for side in (-1, 1):
        p.lathe([(0.026, 0.0), (0.001, 0.004)], 5, plain(0.0, 0.0), mat="slag", matrix=place((side * 0.055, -0.165, 1.66), rx=QUARTER, rz=side * 0.5))
        antler(p, (side * 0.05, -0.1, 1.8), side, 1.05)
    p.done(shade=0.8)
    p = Piece("antler_heap", 0.5, atlas=True)               # corna ammucchiate a terra
    for i in range(6):
        a = i / 6 * TAU + 0.3
        m = place((math.cos(a) * 0.16, math.sin(a) * 0.16, 0.04 + 0.05 * (i % 2)), rz=a - 0.4, rx=1.1)
        side = 1 if i % 2 else -1
        for path, radii in ((((0, 0, 0), (0.12, 0, 0.1), (0.26, 0.02, 0.28), (0.3, 0, 0.5), (0.22, 0, 0.7)), (0.036, 0.032, 0.028, 0.02, 0.006)), (((0.12, 0, 0.1), (0.28, 0.08, 0.14), (0.4, 0.12, 0.24)), (0.024, 0.018, 0.005)),
                            (((0.27, 0.02, 0.3), (0.42, 0.06, 0.36), (0.54, 0.04, 0.5)), (0.022, 0.016, 0.005))):
            p.tube([m @ Vector((x * side, y, z)) for x, y, z in path], list(radii), 5, plain(1.0, rng.uniform(0.4, 1)), mat="bone")
    skull(p, (0, 0, 0.12), 0.2, 1.0)
    p.done()

    p = Piece("pelt", 0.5, atlas=True)                      # pelle stesa a terra: corpo largo, zampe corte e tozze (se sporgono pare una stella), i due lati mai uguali, sopra le lastre
    half = [(-1.16, 0.12), (-1.08, 0.22), (-0.96, 0.27), (-0.88, 0.44), (-0.82, 0.7), (-0.7, 0.82), (-0.54, 0.84), (-0.4, 0.74), (-0.3, 0.64), (-0.1, 0.59), (0.12, 0.6), (0.34, 0.63), (0.5, 0.71), (0.62, 0.84), (0.78, 0.87), (0.9, 0.78), (0.98, 0.5), (1.04, 0.2), (1.16, 0.09), (1.3, 0.05)]
    rows = []
    for y, w in half:
        paw = 0.05 * max(w - 0.6, 0.0) / 0.25 * (1 if y > 0 else -1)
        row = []
        for i in range(7):
            t = i / 6 * 2 - 1
            reach = w * (1.0 + 0.06 * math.sin(y * 6.5 + (2.4 if t > 0 else 0.0)) + 0.03 * math.sin(y * 15 + (4 if t > 0 else -4)))
            row.append(Vector((reach * t, y + paw * abs(t) ** 3, 0.036 if i in (0, 6) else 0.06 + 0.02 * math.sin(y * 5 + i * 1.7))))
        rows.append(row)
    p.grid(rows, lambda c, n: (0.8 if c.z < 0.045 else 1.0, 0.9, 0.0), mat="fur", plan=(2.1, 4.2))
    p.done(1.2, shade=0.4)

    p = Piece("roots_floor", 0.5, atlas=True)               # radici che entrano dal muro (y = 0) e corrono sul pavimento
    for i in range(6):
        x = -0.8 + 1.6 * i / 5
        length, bend = rng.uniform(0.9, 1.75), rng.uniform(-0.9, 0.9)
        r0 = rng.uniform(0.05, 0.1)
        path, radii = [Vector((x, 0.1, 0.42 + 0.3 * (i % 2))), Vector((x + bend * 0.03, -0.1, 0.24))], [r0, r0]
        for j in range(5):
            t = (j + 1) / 5
            path.append(Vector((x + bend * t * t * 0.7 + math.sin(t * 7 + i) * 0.08, -0.14 - t * length, 0.05 + 0.05 * math.sin(t * 9 + i * 2) * (1 - t) - 0.06 * t)))
            radii.append(r0 * (1 - t * 0.72))
        p.tube(path, radii, 5, plain(1.0, rng.uniform(0.3, 0.9)), mat="bark", cap=False)
        fork = path[4]
        p.tube([fork, fork + Vector((0.16 * (1 if i % 2 else -1), -0.18, 0.02)), fork + Vector((0.42 * (1 if i % 2 else -1), -0.3, -0.03))], [r0 * 0.5, r0 * 0.36, r0 * 0.12], 4, plain(1.0, 0.6), mat="bark", cap=False)
    p.done(1.3)

    for k in range(2):                                    # radici che pendono dalla cima del muro
        p = Piece(f"roots_{k}", 0.0, atlas=True, ground=False, wall=True)
        for i in range(5 + k * 2):
            x = -0.85 + 1.7 * (i + rng.uniform(0.1, 0.9)) / (5 + k * 2)
            a, length, r0 = rng.uniform(-0.5, 0.5), rng.uniform(0.7, 1.8), rng.uniform(0.028, 0.06)
            path, radii = [], []
            for j in range(6):
                t = j / 5
                path.append(Vector((x + math.sin(t * 5 + i) * 0.1 + a * t * 0.6, -0.17 + 0.09 * t - 0.04 * math.sin(t * 5 + i), WALL_H + 0.12 - t * length)))
                radii.append(r0 * (1 - t * 0.8))
            p.tube(path, radii, 4, plain(1.0, rng.uniform(0.3, 0.9)), mat="bark", cap=False)
        p.done(1.5, shade=0.8, reach=0.3)

    p = Piece("toadstools", 0.5, atlas=True)
    for x, y, h, r in ((0, 0, 0.3, 0.17), (0.22, -0.1, 0.18, 0.12), (-0.19, -0.13, 0.22, 0.13), (0.1, -0.26, 0.11, 0.08), (-0.1, 0.17, 0.16, 0.1), (0.3, 0.12, 0.1, 0.07)):
        lean = place((x, y, 0), rx=rng.uniform(-0.15, 0.15), ry=rng.uniform(-0.15, 0.15))
        p.lathe([(r * 0.3, 0.0), (r * 0.2, h * 0.5), (r * 0.24, h)], 5, plain(0.9, 1.0), mat="linen", matrix=lean)
        p.lathe([(r * 0.24, h * 0.96), (r, h * 0.94), (r * 0.94, h + r * 0.2), (r * 0.55, h + r * 0.52), (0.001, h + r * 0.62)], 8, lambda c, n: (0.4 if n.z < -0.3 else 1.0, 0.9, 0.0), mat="cap", matrix=lean)
    p.done(1.2)


# --- il Fabbro ------------------------------------------------------------------------------------------------------------------

def smith():
    p = Piece("anvil", 0.5, atlas=True)                    # incudine sul ceppo cerchiato, col martello sopra
    p.lathe([(0.36, 0.0), (0.32, 0.1), (0.31, 0.44), (0.29, 0.48), (0.001, 0.48)], 9, plain(1.0, 0.5), mat="old_oak", wobble=0.05)
    p.lathe([(0.33, 0.28), (0.335, 0.32), (0.33, 0.36)], 9, plain(1.0, 0.8), mat="iron")
    p.block((0, 0, 0.53), (0.42, 0.26, 0.1), bevel=0.02, jitter=0.003, mat="iron", tint=0.5)
    p.block((0, 0, 0.62), (0.22, 0.16, 0.14), bevel=0.02, jitter=0.003, mat="iron", tint=0.4)
    p.block((0.04, 0, 0.75), (0.52, 0.22, 0.14), bevel=0.02, jitter=0.003, mat="iron", tint=0.95)
    p.tube([(-0.2, 0, 0.76), (-0.34, 0, 0.78), (-0.5, 0, 0.8)], [0.075, 0.055, 0.008], 6, plain(1.0, 0.9), mat="iron")
    p.tube([(0.02, 0.1, 0.85), (0.3, -0.22, 0.86)], 0.018, 5, plain(1.0, 0.8), mat="oak")
    p.block((0, 0, 0), (0.16, 0.08, 0.08), matrix=place((0.02, 0.1, 0.87), rz=0.72), bevel=0.012, jitter=0, mat="iron", tint=1.0)
    p.done()

    p = Piece("slag_heap", 0.5, atlas=True)                # scorie con la brace che ci cova ancora
    rows = [[Vector((math.cos(a) * r * (1 + 0.14 * math.sin(a * 3 + r * 5)), math.sin(a) * r * 0.85, z + rng.uniform(-0.03, 0.04) * (r > 0))) for a in [k / 11 * TAU for k in range(11)]]
            for r, z in ((0.85, -0.03), (0.6, 0.18), (0.3, 0.4), (0.0, 0.46))]
    p.loft(rows, lambda c, n: (1.0, 0.4, max(0.0, 0.7 - abs(math.hypot(c.x, c.y) - 0.35) * 2.6)), mat="slag")
    for i in range(14):
        a, r = i * 2.4, 0.95 * math.sqrt((i + 0.6) / 14)
        s = rng.uniform(0.12, 0.28)
        p.rock((math.cos(a) * r, math.sin(a) * r * 0.85, max(0.02, 0.44 - r * 0.52) + s * 0.1), (s * 1.2, s, s * 0.8), cuts=0, rough=0.2, rot=a, mat="slag", tint=rng.random(), earth=0.4 if i % 5 == 1 else 0.0, keep=SEEN + (BACK,), flat=True)
    p.done()

    p = Piece("crucible", 0.5, atlas=True)                 # crogiolo sul treppiede, metallo fuso dentro
    for i in range(3):
        a = i / 3 * TAU + 0.5
        d = Vector((math.cos(a), math.sin(a), 0))
        p.tube([d * 0.4, d * 0.3 + UP * 0.3, d * 0.27 + UP * 0.5], 0.024, 4, plain(1.0, 0.7), mat="iron")
    p.lathe([(0.001, 0.2), (0.17, 0.24), (0.28, 0.42), (0.3, 0.6), (0.34, 0.66), (0.3, 0.68), (0.26, 0.6)], 10, lambda c, n: (1.0, 0.4, 0.45 if c.z < 0.3 else 0.0), mat="iron", wobble=0.02)
    p.lathe([(0.27, 0.6), (0.001, 0.61)], 10, plain(1.0, 1.0, 1.0), mat="slag")
    for i in range(6):
        a = i * 1.1
        p.rock((math.cos(a) * 0.17, math.sin(a) * 0.17, 0.05), (0.18, 0.15, 0.13), cuts=0, rough=0.2, rot=a, mat="slag", earth=0.8 if i % 2 else 0.3, keep=SEEN + (BACK,), flat=True)
    p.done()

    p = Piece("chain_lamp", 0.0, atlas=True, ground=False)     # braciere appeso: tre catene e una coppa di brace a 1,9 m
    for i in range(3):
        a = i / 3 * TAU
        d = Vector((math.cos(a), math.sin(a), 0))
        for k in range(5):
            m = Matrix.Translation(d * (0.33 - 0.058 * k) + UP * (2.08 + 0.17 * k)) @ Matrix.Rotation(a + (QUARTER if k % 2 else 0), 4, "Z") @ Matrix.Rotation(0.33, 4, "Y")
            p.tube([m @ Vector((math.sin(q / 5 * TAU) * 0.04, 0, math.cos(q / 5 * TAU) * 0.1)) for q in range(6)], 0.014, 3, plain(1.0, 0.8), mat="iron", cap=False)
    p.lathe([(0.001, 1.78), (0.14, 1.8), (0.32, 1.92), (0.38, 2.02), (0.35, 2.03), (0.3, 1.97), (0.001, 1.95)], 11, plain(1.0, 0.7), mat="iron")
    p.lathe([(0.001, 2.84), (0.05, 2.88), (0.05, 2.94), (0.02, 2.98), (0.02, 3.2)], 5, plain(0.7, 0.4), mat="iron")
    for i in range(7):
        a = i * 2.4
        r = 0.09 * math.sqrt(i)
        p.rock((math.cos(a) * r, math.sin(a) * r, 2.0), (0.14, 0.12, 0.1), cuts=0, rough=0.2, rot=a, mat="slag", earth=0.9 if i % 3 else 0.4, keep=SEEN + (BACK,), flat=True)
    p.done(shade=0)

    p = Piece("ingots", 0.5, atlas=True)                   # lingotti impilati
    for i, (x, y, z, t) in enumerate(((-0.2, 0, 0.05, 0), (0.0, 0, 0.05, 0), (0.2, 0, 0.05, 0), (0, -0.12, 0.15, 1), (0, 0.1, 0.15, 1), (0.03, 0, 0.25, 0), (0.5, -0.24, 0.05, 0.5))):
        p.block((0, 0, 0), (0.17, 0.46, 0.1), matrix=place((x, y, z), rz=t * QUARTER + rng.uniform(-0.05, 0.05)), bevel=0.018, jitter=0.004, taper=(0.75, 0.9), mat="bronze" if i in (3, 5) else "iron", tint=0.9)
    p.done()


# --- il Gelido ------------------------------------------------------------------------------------------------------------------

def spike(p, base, tip, r, tint, mat="ice", sides=5):
    base, tip = Vector(base), Vector(tip)
    d = tip - base
    p.tube([base, base + d * 0.55 + rand_dir() * r * 0.2, tip], [r, r * 0.62, r * 0.04], sides, lambda c, n: (0.65 + 0.35 * min(max((c - base).dot(d) / d.length_squared, 0), 1), tint, 0.0), mat=mat, cap=False)


def frost():
    p = Piece("ice_spikes", 0.5, atlas=True)
    for i, (x, y, h, r) in enumerate(((0, 0.05, 1.15, 0.2), (0.3, 0.12, 0.75, 0.15), (-0.3, 0.1, 0.85, 0.16), (0.14, -0.24, 0.55, 0.13), (-0.2, -0.24, 0.42, 0.12), (0.5, -0.1, 0.4, 0.11), (-0.52, -0.08, 0.36, 0.1))):
        spike(p, (x, y, -0.04), (x * 1.7 + rng.uniform(-0.05, 0.05), y * 1.6 - 0.06, h), r, 0.5 + 0.5 * (i % 2))
    p.disc([(0.8, -0.02), (0.6, 0.05), (0.3, 0.08)], 10, plain(1.0, 0.6), "ice", 0.18)
    p.done(0.5)

    p = Piece("icicles", 0.0, atlas=True, ground=False, wall=True)        # ghiaccioli dalla cima del muro
    p.rock((0, 0.0, 2.58), (1.7, 0.42, 0.2), cuts=2, rough=0.08, square=0.7, keep=SEEN + (-UP,), mat="ice", tint=0.8)
    for i in range(10):
        x = -0.78 + 1.56 * i / 9 + rng.uniform(-0.05, 0.05)
        l = rng.uniform(0.3, 1.15) * (0.7 + 0.3 * math.sin(i * 2.1))
        spike(p, (x, -0.13 + rng.uniform(-0.04, 0.04), 2.56), (x, -0.13, 2.5 - l), rng.uniform(0.05, 0.085), rng.uniform(0.4, 1.0), sides=4)
    p.done(0.6, shade=0.5)

    p = Piece("ice_block", 0.5, atlas=True)                 # ghiaccio spaccato con una spada dentro
    p.rock((0, 0, 0.42), (1.1, 0.9, 1.2), cuts=2, rough=0.2, square=0.2, rot=0.4, mat="ice", tint=0.8, flat=True, keep=SEEN + (BACK,))
    spike(p, (-0.36, 0.12, -0.04), (-0.66, 0.16, 1.08), 0.27, 0.9)
    spike(p, (0.42, 0.12, -0.04), (0.7, 0.06, 0.84), 0.23, 0.6)
    p.rock((0.48, -0.34, 0.15), (0.5, 0.44, 0.4), cuts=0, rough=0.2, rot=0.5, mat="ice", tint=0.4, flat=True, keep=SEEN + (BACK,))
    p.rock((-0.44, -0.32, 0.1), (0.4, 0.36, 0.3), cuts=0, rough=0.2, rot=1.4, mat="ice", tint=0.6, flat=True, keep=SEEN + (BACK,))
    sword(p, place((-0.05, 0.02, 1.52), ry=0.2), 1.0)
    p.done(0.5)


# --- il Senza Nome --------------------------------------------------------------------------------------------------------------

def nameless():
    p = Piece("skull_pile", 0.5, atlas=True)
    spots = [(math.cos(i / 6 * TAU) * 0.3, math.sin(i / 6 * TAU) * 0.26, 0.0) for i in range(6)] + [(math.cos(i / 3 * TAU + 0.5) * 0.14, math.sin(i / 3 * TAU + 0.5) * 0.13, 0.19) for i in range(3)] + [(0, 0, 0.36)]
    for i, (x, y, z) in enumerate(spots):
        if i in (1, 2):                                # quelli dietro non si vedono: basta la calotta
            p.rock((x, y, z + 0.13), (0.22, 0.24, 0.22), cuts=0, rough=0.1, mat="bone", tint=0.5)
            continue
        skull(p, (x, y, z), rng.uniform(-0.5, 0.5) + (math.atan2(y, x) + QUARTER) * 0.35 * (i < 6), 1.08, rng.uniform(-0.15, 0.1), tint=rng.uniform(0.5, 1.0))
    p.done()

    p = Piece("candles", 0.5, atlas=True)                  # grappolo di candele colate; fiamme a (0, 0, 0,36), vedi docs
    p.disc([(0.32, -0.01), (0.26, 0.022)], 11, plain(0.8, 0.3), "wax", 0.35)
    for x, y, h, r in ((0, 0.02, 0.34, 0.05), (0.13, -0.05, 0.22, 0.045), (-0.12, -0.06, 0.26, 0.042), (0.05, -0.17, 0.12, 0.05), (-0.17, 0.09, 0.15, 0.04), (0.18, 0.1, 0.3, 0.036)):
        candle(p, x, y, 0.01, h, r)
    p.done(1.2, shade=0.7, reach=0.2)

    # guardiano: guerriero incappucciato, le mani sul pomo della spada
    p = Piece("statue", 1.0)
    p.rock((0, -0.04, 0.14), (1.3, 1.3, 0.36), cuts=1, rough=0.04, square=0.88, tint=0.35)
    p.block((0, -0.04, 0.36), (1.1, 1.1, 0.12), bevel=0.03, jitter=0.01, tint=0.6)
    n = 16
    def body(z, rx, ry, y=0.0, fold=0.0):
        return [Vector((math.cos(a) * rx * (1 + fold * math.cos(a * 8)), y + math.sin(a) * ry * (1 + fold * math.cos(a * 8)), z)) for a in [k / n * TAU for k in range(n)]]
    # mantello a pieghe, largo ai piedi
    p.loft([body(0.4, 0.5, 0.42, 0.06, 0.1), body(0.8, 0.43, 0.35, 0.05, 0.09), body(1.25, 0.37, 0.28, 0.04, 0.05), body(1.6, 0.4, 0.27, 0.03, 0.02), body(1.88, 0.47, 0.28, 0.03),
            body(2.04, 0.4, 0.26, 0.02), body(2.16, 0.2, 0.18, 0.0)], plain(1.0, 0.7))
    # cappuccio con la punta, e dentro il buio
    p.loft([body(2.02, 0.29, 0.26, 0.02), body(2.18, 0.25, 0.25, 0.0), body(2.4, 0.235, 0.25, 0.0), body(2.58, 0.15, 0.17, 0.05), body(2.72, 0.0, 0.0, 0.12)], plain(1.0, 0.85))
    oval = [Vector((math.sin(a) * 0.125, -0.262 + 0.07 * max(0, math.cos(a)), 2.3 + math.cos(a) * 0.17)) for a in [k / 10 * TAU for k in range(10)]]
    p.loft([oval[::-1], [Vector((0, -0.265, 2.3))] * 10], plain(0.02, 0.0))
    p.ribbon([(math.sin(a) * 0.15, -0.195 + 0.07 * max(0, math.cos(a)), 2.3 + math.cos(a) * 0.2) for a in [k / 12 * TAU for k in range(13)]], 0.1, 0.085, FRONT, plain(1.0, 1.0))
    p.block((0, -0.27, 2.03), (0.19, 0.13, 0.42), taper=(1.15, 1.0), bevel=0.045, jitter=0.015, tint=1.0)      # barba
    for side in (-1, 1):                                    # spalle e braccia verso il pomo
        p.rock((side * 0.42, 0.02, 1.86), (0.36, 0.46, 0.34), cuts=2, rough=0.03, square=0.2, tint=0.9)
        p.tube([(side * 0.45, -0.04, 1.8), (side * 0.43, -0.26, 1.5), (side * 0.2, -0.42, 1.47), (side * 0.07, -0.47, 1.52)], [0.13, 0.13, 0.12, 0.07], 7, plain(1.0, 0.75))
        p.rock((side * 0.06, -0.49, 1.54), (0.15, 0.17, 0.13), cuts=1, rough=0.02, square=0.4, tint=1.0)
    p.lathe([(0.001, 1.59), (0.07, 1.61), (0.085, 1.67), (0.06, 1.73), (0.001, 1.74)], 8, plain(1.0, 1.0), at=(0, -0.5, 0))
    p.block((0, -0.5, 1.36), (0.56, 0.1, 0.1), bevel=0.025, jitter=0.004, tint=1.0)
    p.block((0, -0.5, 0.88), (0.17, 0.06, 0.94), bevel=0.022, jitter=0.004, tint=1.0, taper=(1.2, 1.0))
    p.ribbon([(0, -0.53, 1.28), (0, -0.53, 0.55)], 0.05, 0.02, FRONT, plain(0.6, 0.3))
    p.done(0.8)


# --- la sala del re --------------------------------------------------------------------------------------------------------------

def king():
    p = Piece("sarcophagus", 0.5)
    W, L, H = 1.25, 2.5, 0.85
    p.rock((0, 0, 0.08), (W + 0.5, L + 0.5, 0.26), cuts=2, rough=0.03, square=0.92, tint=0.3)
    p.block((0, 0, 0.23), (W + 0.18, L + 0.18, 0.1), tint=0.5, bevel=0.03)
    for side in (-1, 1):
        p.block((side * (W / 2 - 0.09), 0, 0.2 + (H - 0.2) / 2), (0.18, L, H - 0.2), tint=0.8, bevel=0.03, jitter=0.008, light=0.85)
        p.block((0, side * (L / 2 - 0.09), 0.2 + (H - 0.2) / 2), (W - 0.36, 0.18, H - 0.2), tint=0.8, bevel=0.03, jitter=0.008, light=0.85)
        out = Vector((side, 0, 0))
        braid(p, (side * W / 2, -0.98, 0.54), (side * W / 2, 0.98, 0.54), out, 0.12, 0.085, 0.045, 3.5, plain(1.0, 1.0), steps=6)
        for z in (0.36, 0.74):
            p.ribbon([(side * W / 2, -1.02, z), (side * W / 2, 1.02, z)], 0.05, 0.035, out, plain(1.0, 0.9))
        for y in (-1, 1):
            p.rock((side * (W / 2 - 0.02), y * (L / 2 - 0.02), 0.52), (0.26, 0.26, 0.74), cuts=1, rough=0.03, square=0.85, tint=1.0)
    braid(p, (-0.46, -L / 2, 0.54), (0.46, -L / 2, 0.54), FRONT, 0.12, 0.085, 0.045, 1.5, plain(1.0, 1.0), steps=7)
    for z in (0.36, 0.74):
        p.ribbon([(-0.5, -L / 2, z), (0.5, -L / 2, z)], 0.05, 0.035, FRONT, plain(1.0, 0.9))
    p.grid([[Vector((-W / 2 + W * i / 2, -L / 2 + L * j / 2, 0.24)) for i in range(3)] for j in range(3)], plain(0.1, 0.2, 0.3))
    p.done()

    # coperchio: il re scolpito a mani giunte sulla spada, dentro una cornice (da chiuso la testa sta a nord)
    p = Piece("lid", 0.5)
    p.block((0, 0, 0.08), (W + 0.2, L + 0.2, 0.17), tint=0.9, bevel=0.05, jitter=0.016)
    p.block((0, 0, 0.17), (W - 0.02, L - 0.04, 0.06), tint=0.5, bevel=0.03, jitter=0.008, light=0.8)
    for side in (-1, 1):
        p.ribbon([(side * 0.54, -1.14, 0.19), (side * 0.54, 1.14, 0.19)], 0.09, 0.06, UP, plain(1.0, 1.0))
        p.ribbon([(-0.54, side * 1.14, 0.19), (0.54, side * 1.14, 0.19)], 0.09, 0.06, UP, plain(1.0, 1.0))
    def lying(y, rx, rz):
        return [Vector((math.cos(a) * rx, y, 0.18 + max(-0.02, math.sin(a) * rz))) for a in [k / 8 * TAU for k in range(8)]]
    p.loft([lying(-1.0, 0.16, 0.12), lying(-0.92, 0.2, 0.2), lying(-0.5, 0.2, 0.15), lying(0.1, 0.24, 0.17), lying(0.5, 0.31, 0.2), lying(0.62, 0.22, 0.15), lying(0.68, 0.1, 0.1)][::-1], plain(1.0, 0.75))
    p.rock((0, 0.82, 0.26), (0.26, 0.32, 0.26), cuts=1, rough=0.03, square=0.3, tint=0.95)
    crown = [Vector((math.cos(a) * 0.15, 0.84 + math.sin(a) * 0.17, 0.28)) for a in [k / 10 * TAU for k in range(11)]]
    p.ribbon(crown, 0.08, 0.05, UP, plain(1.0, 1.0))
    p.block((0, -0.22, 0.37), (0.1, 1.1, 0.05), bevel=0.02, jitter=0.004, tint=1.0)
    p.block((0, 0.28, 0.38), (0.36, 0.08, 0.06), bevel=0.02, jitter=0.004, tint=1.0)
    for side in (-1, 1):
        p.tube([(side * 0.3, 0.5, 0.26), (side * 0.27, 0.22, 0.32), (side * 0.03, 0.36, 0.4)], [0.08, 0.075, 0.06], 5, plain(1.0, 0.8))
    p.done()

    # testata della sala: prende il posto di un muro da 2 m (si abbassa con lui quando il re è caduto)
    p = Piece("king_headwall")
    masonry(p, -1, 1)
    p.rock((0, -0.03, 1.3), (1.5, 0.3, 2.6), cuts=3, rough=0.02, square=0.94, tint=0.85, keep=SEEN)
    p.block((0, -0.17, 1.28), (1.1, 0.08, 2.1), bevel=0.03, jitter=0.006, tint=0.9, light=0.72, keep=SEEN)
    for side in (-1, 1):
        braid(p, (side * 0.36, -0.215, 0.35), (side * 0.36, -0.215, 1.72), FRONT, 0.1, 0.075, 0.045, 3.0, plain(1.0, 1.0), steps=7)
        p.ribbon([(side * 0.52, -0.21, 0.28), (side * 0.52, -0.21, 2.26)], 0.07, 0.05, FRONT, plain(1.0, 0.95))
    p.ribbon([(0, -0.21, 0.32), (0, -0.21, 1.6)], [0.17, 0.12], 0.05, FRONT, plain(1.0, 1.0))        # spada rovesciata
    p.ribbon([(-0.2, -0.22, 1.6), (0.2, -0.22, 1.6)], 0.09, 0.055, FRONT, plain(1.0, 1.0))
    for i in range(7):                                       # corona di raggi
        a = math.radians(-66 + 22 * i)
        p.ribbon([(math.sin(a) * 0.17, -0.21, 1.93 + math.cos(a) * 0.14), (math.sin(a) * 0.42, -0.21, 1.93 + math.cos(a) * 0.34)], [0.05, 0.11], 0.045, FRONT, plain(1.0, 1.0))
    p.lathe([(0.15, 0.0), (0.12, 0.05), (0.001, 0.06)], 10, plain(1.0, 1.0), matrix=place((0, -0.21, 1.93), rx=QUARTER))
    crest(p, -1, 1)
    p.done()
    # sperone ai lati della testata: una zanna di pietra che si piega in avanti
    p = Piece("king_tusk")
    p.rock((0, -0.05, 0.2), (0.74, 0.8, 0.5), cuts=1, rough=0.05, square=0.85, tint=0.35)
    path = [Vector((0, 0.0, 0.2)), Vector((0, 0.03, 0.9)), Vector((0, 0.0, 1.7)), Vector((0, -0.16, 2.4)), Vector((0, -0.46, 2.95)), Vector((0, -0.72, 3.15))]
    p.tube(path, [0.36, 0.32, 0.29, 0.24, 0.15, 0.03], 7, plain(1.0, 0.85))
    for z, r in ((0.95, 0.33), (1.75, 0.3)):
        p.lathe([(r, z - 0.07), (r + 0.045, z - 0.03), (r + 0.045, z + 0.03), (r, z + 0.07)], 9, plain(1.0, 1.0), at=(0, 0.01, 0))
    p.done(0.7)


def coffin(p, open_=True, bones=True):
    """Bara di tavole, più stretta ai piedi (a −Y): lunga 2 m, alta 0,46; aperta ha il coperchio scivolato di fianco."""
    head, feet, long, h = 0.36, 0.25, 1.0, 0.46
    ring = [(-feet, -long), (feet, -long), (head + 0.03, long * 0.45), (head - 0.06, long), (-head + 0.06, long), (-head - 0.03, long * 0.45)]
    wall = [[Vector((x * w, y * (1 + (w - 1) * 0.4), z)) for x, y in ring] for w, z in ((0.92, 0.04), (1.04, h))]
    p.loft(wall, plain(1.0, 0.4), mat="oak")
    for x, y in ((0, -0.7), (0, 0.6)):
        plank_box(p, (x, y, 0.03), (0.8, 0.12, 0.08), 0.2)
    if open_:
        p.loft([[Vector((x * w, y * w, z)) for x, y in ring][::-1] for w, z in ((0.88, 0.1), (0.97, h))], plain(0.55, 0.3), mat="oak")
        p.loft([[Vector((x * w, y * w * 0.98, h)) for x, y in ring] for w in (1.04, 0.97)], plain(1.0, 0.8), mat="oak")
        p.grid([[Vector((-0.24 + 0.48 * i / 2, -0.85 + 1.7 * j / 3, 0.17 + 0.03 * math.sin(i * 2 + j * 3))) for i in range(3)] for j in range(4)], plain(0.8, 0.5), mat="linen")
        if bones:
            skull(p, (0.02, 0.62, 0.14), 0.4, 1.0, -0.5)
            ribs(p, (0, 0.18, 0.16), 0.0, 0.85, 4)
            for x, y, l, a in ((-0.09, -0.35, 0.42, 1.5), (0.1, -0.32, 0.44, 1.7), (0.17, 0.1, 0.36, 1.4)):
                bone(p, (x, y, 0.2), l, a, 0.0, 0.024)
        lid = place((0.62, 0.05, 0.27), rz=0.12, ry=math.radians(56))       # il coperchio scivolato di fianco
    else:
        lid = place((0, 0, h + 0.03))
    for i, x in enumerate((-0.25, 0, 0.25)):
        p.block((0, 0, 0), (0.24, 2.0 if i == 1 else 1.72, 0.06), matrix=lid @ place((x, -0.0 if i == 1 else 0.06, 0.03 if i == 1 else 0.0)), bevel=0.014, jitter=0.01, mat="old_oak", tint=(0.4, 0.9, 0.6)[i])
    for y in (-0.55, 0.5):
        p.block((0, 0, 0), (0.78, 0.09, 0.035), matrix=lid @ place((0, y, 0.065)), bevel=0.008, jitter=0.0, mat="iron", tint=0.9)


def build():
    common()
    hunter()
    smith()
    frost()
    nameless()
    king()
