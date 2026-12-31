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
    # macerie: tre o quattro lastre grosse venute giù una sull'altra, e intorno quello che si è sbriciolato
    p = Piece("rubble", 0.5)
    for x, y, z, size, rot, lean in ((-0.24, 0.1, 0.1, (0.78, 0.56, 0.34), 0.4, (0.16, -0.3)), (0.32, 0.12, 0.08, (0.62, 0.5, 0.4), 1.9, (-0.14, 0.2)), (0.04, -0.26, 0.16, (0.6, 0.36, 0.22), -0.3, (0.42, 0.12)),
                                     (-0.1, 0.34, 0.06, (0.44, 0.34, 0.3), 0.9, (-0.3, 0.1))):
        p.chunk((x, y, z), size, rot=rot, lean=lean, planes=8, bite=0.26, ground=-0.04)
    for i in range(7):
        a, r = i * 2.4 + 0.6, 0.56 + 0.05 * i
        s = rng.uniform(0.12, 0.22)
        p.rock((math.cos(a) * r, math.sin(a) * r * 0.78, s * 0.16), (s * 1.4, s, s * 0.7), cuts=0, rough=0.16, rot=rng.uniform(0, 3), keep=SEEN + (BACK,))
    p.berm(around(0.52, oval=(1.0, 0.72)), 0.24, 0.1)
    p.done(sharp=0.62, shade=0.8, reach=0.35)

    # frana contro il muro: la terra è scesa a ventaglio e si è portata dietro i massi, i più grossi in fondo
    p = Piece("rubble_slope", 0.5, wall=True)
    rows = []
    for j, (y, z) in enumerate(((-1.25, -0.045), (-0.9, 0.12), (-0.45, 0.46), (0.05, 1.0))):
        rows.append([Vector(((i / 5 * 2 - 1) * (1.05 - 0.09 * j), y + (0.25 - 0.09 * j) * abs(i / 5 * 2 - 1) ** 2 + rng.uniform(-0.08, 0.08), max(-0.045, z * (1 - 0.75 * abs(i / 5 * 2 - 1) ** 2.2) - 0.03 + rng.uniform(-0.04, 0.05)))) for i in range(6)])
    p.grid(rows, plain(1.0, 0.4, 0.95))
    for x, t, s in ((-0.42, 0.62, 0.62), (0.36, 0.78, 0.7), (0.05, 0.36, 0.5), (-0.6, 0.2, 0.4), (0.62, 0.28, 0.44)):
        z = (1 - t) * 0.72 * (1 - 0.75 * abs(x) ** 2.2)
        p.chunk((x, -0.12 - t * 0.95, z + s * 0.1), (s * 1.2, s * 0.9, s * 0.66), rot=rng.uniform(0, 3), lean=(rng.uniform(-0.1, 0.4), rng.uniform(-0.25, 0.25)), planes=8, ground=-0.04)
    for i in range(9):
        x, t = rng.uniform(-0.85, 0.85), rng.uniform(0.3, 1.15)
        s = rng.uniform(0.11, 0.2)
        p.rock((x, -0.12 - t, max(1 - t, 0.0) * 0.72 * (1 - 0.75 * abs(x) ** 2.2) + s * 0.16), (s * 1.3, s, s * 0.75), cuts=0, rough=0.15, rot=rng.uniform(0, 3), keep=SEEN + (BACK,))
    p.done(sharp=0.62, shade=0.8, reach=0.35)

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

    # pietra ritta: un lastrone con la spalla rotta, l'intreccio scolpito e i sassi che la rincalzano
    p = Piece("standing_stone", 1.0)
    p.chunk((0, 0, 0.98), (0.84, 0.4, 2.12), planes=11, bite=0.2, square=0.6, tint=0.8, earth=0.15, flat=(FRONT,), ground=-0.04, cuts=(((0.5, 0, 0.86), 1.0), ((-0.9, 0, 0.5), 1.16)))
    braid(p, (0, -0.2, 0.42), (0, -0.2, 1.5), FRONT, 0.16, 0.115, 0.06, 1.5, plain(1.0, 1.0))
    for a, s in ((-2.3, 0.36), (-1.3, 0.24), (-0.6, 0.4), (0.7, 0.3), (2.5, 0.34)):
        p.chunk((math.cos(a) * 0.46, math.sin(a) * 0.3, s * 0.2), (s * 1.3, s, s * 0.8), rot=a, lean=(rng.uniform(-0.3, 0.3), rng.uniform(-0.3, 0.3)), planes=6, ground=-0.04)
    p.berm(around(0.42, oval=(1.0, 0.72)), 0.2, 0.17)
    p.done(sharp=0.7)
    # caduta: spezzata in due nel cadere
    p = Piece("standing_stone_fallen", 0.5)
    for x, y, long, rot, ry in ((0.28, 0.14, 1.36, 0.5, 0.1), (-0.72, -0.44, 0.7, 0.68, -0.12)):
        p.chunk((0, 0, 0), (long, 0.78, 0.42), matrix=place((x, y, 0.16), rz=rot, rx=rng.uniform(-0.08, 0.08), ry=ry), planes=9, bite=0.24, square=0.55, tint=0.75, ground=-0.04)
    for a in range(5):
        s = rng.uniform(0.12, 0.26)
        p.rock((rng.uniform(-1.0, 1.0), rng.uniform(-0.7, 0.7), s * 0.2), (s * 1.3, s, s * 0.7), cuts=0, rough=0.15, rot=a, keep=SEEN + (BACK,))
    p.berm([(-1.05, -0.62), (-0.5, -0.72), (0.4, -0.24), (0.98, 0.1), (0.96, 0.62), (0.3, 0.5), (-0.5, 0.06), (-1.1, -0.2)], 0.2, 0.07)
    p.done(sharp=0.62)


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
    p.disc([(0.275, 0.598), (0.225, 0.606), (0.14, 0.61), (0.05, 0.612)], 11, skin, "slag", wobble=0.0)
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


def skin(c, n):
    """Metallo fuso che si raffredda: all'orlo una crosta scura, in mezzo si rompe a chiazze (tutto acceso, da lontano era un disco piatto)."""
    hot = min(max((0.29 - math.hypot(c.x, c.y)) / 0.09, 0.1), 1.0)
    return 1.0, 0.5, hot * min(max(0.62 + 0.75 * lump(c, 5.0, 11.0), 0.2), 1.0)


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

    guardian()


def guardian():
    """Statua: un re seduto, tozzo come i pezzi da scacchi d'avorio del Nord, cavato a metà da un masso ritto e mangiato dal tempo: una punta
    della corona non c'è più, della spada resta mezza lama. Dall'alto si leggono la corona, le spalle, il grembo e la spada; il dietro è roccia."""
    p = Piece("statue", 1.0)
    p.chunk((0, -0.02, 0.1), (1.24, 1.16, 0.36), planes=9, bite=0.2, square=0.55, worn=0.1, tint=0.35, ground=-0.04, earth=climbs)
    p.chunk((0.02, 0.32, 0.92), (1.12, 0.5, 1.9), planes=12, bite=0.24, square=0.55, tint=0.4, cuts=(((0.5, 0.1, 0.86), 1.04), ((-0.62, 0, 0.8), 1.14)))
    n = 14
    def ring(z, rx, ry, y=0.0, knees=0.0, folds=0.0):
        out = []
        for i in range(n):
            a = -math.pi / 2 + i / n * TAU                 # il primo punto guarda avanti
            front = max(0.0, -math.sin(a))
            k = 1 + folds * front * (1 if i % 2 else -1) + rng.uniform(-0.015, 0.015)
            out.append(Vector((math.cos(a) * rx * k, y + math.sin(a) * ry * k - knees * front * abs(math.cos(a)) * 2, z + rng.uniform(-0.012, 0.012))))
        return out
    # veste a pieghe, grembo piano, busto a tronco, spalle larghe
    p.loft([ring(0.2, 0.5, 0.46, -0.06, 0.02, 0.08), ring(0.6, 0.46, 0.42, -0.06, 0.05, 0.07), ring(0.92, 0.47, 0.42, -0.06, 0.08, 0.02), ring(1.03, 0.42, 0.36, -0.06, 0.07), ring(1.05, 0.33, 0.2, 0.09),
            ring(1.4, 0.4, 0.25, 0.08), ring(1.64, 0.5, 0.27, 0.09), ring(1.77, 0.41, 0.22, 0.09), ring(1.85, 0.17, 0.13, 0.07)], plain(1.0, 0.75))
    # testa grossa, appena china: corona bassa, a punte consumate
    head = place((0, 0.0, 1.78), rx=0.18)
    m, spikes = 10, (0.0, 0.1, 0.0, 0.115, 0.0, 0.105, 0.0, 0.02, 0.0, 0.11)
    def round_(z, r, deep=1.0, up=None):
        return [Vector((math.cos((k + 0.5) / m * TAU) * r, math.sin((k + 0.5) / m * TAU) * r * deep, z + (up[k] if up else 0.0))) for k in range(m)]
    p.loft([round_(0.0, 0.17), round_(0.12, 0.235), round_(0.38, 0.245), round_(0.385, 0.285), round_(0.5, 0.285, up=spikes), round_(0.5, 0.225, up=[u * 0.8 for u in spikes]), round_(0.46, 0.19), [Vector((0, 0.0, 0.53))] * m],
           plain(1.0, 1.0), matrix=head)
    p.loft([[head @ Vector(v) for v in ((-w, y0, z), (-w * 0.8, y1, z), (w * 0.8, y1, z), (w, y0, z))] for w, y0, y1, z in ((0.05, -0.14, -0.22, -0.36), (0.16, -0.12, -0.35, -0.16), (0.2, -0.1, -0.33, 0.04), (0.16, -0.12, -0.25, 0.12))], plain(1.0, 0.85))      # barba
    p.loft([[head @ Vector(v) for v in ((-w, -0.2, z), (0, -0.2 - d, z), (w, -0.2, z))] for w, d, z in ((0.06, 0.13, 0.13), (0.045, 0.075, 0.36))], plain(1.0, 1.0))                       # naso
    for side in (-1, 1):
        eye = head @ place((side * 0.1, -0.243, 0.25), rz=side * 0.42)
        p.grid([[eye @ Vector((x * w, 0, z)) for x in (-1, 1)] for w, z in ((0.03, -0.045), (0.05, 0.0), (0.035, 0.04))], plain(0.1, 0.0), raw=True)          # occhi: due buchi
        p.tube([(side * 0.42, 0.1, 1.62), (side * 0.47, 0.0, 1.28), (side * 0.24, -0.4, 1.17)], [0.17, 0.15, 0.12], 6, plain(1.0, 0.85))
        p.chunk((side * 0.21, -0.45, 1.17), (0.2, 0.2, 0.17), planes=5, bite=0.2, square=0.5, tint=0.95)
    # la spada sulle ginocchia: da una parte l'elsa, dall'altra la punta che manca
    blade = place((0.02, -0.46, 1.16), rz=-0.07, ry=0.03)
    p.loft([[blade @ Vector((x, y, z)) for y, z in ((-0.095, 0.0), (0.0, 0.055), (0.095, 0.0), (0.0, -0.04))][::-1] for x in (0.66, -0.36)], plain(1.0, 1.0))
    p.block((0, 0, 0), (0.1, 0.38, 0.12), matrix=blade @ place((-0.38, 0, 0.01)), bevel=0, jitter=0.01, tint=1.0)
    p.loft([[blade @ Vector((x, math.cos(k / 6 * TAU) * 0.06, 0.01 + math.sin(k / 6 * TAU) * 0.06)) for k in range(6)] for x in (-0.6, -0.4)],
           lambda q, nn: (0.6 + 0.4 * max(nn.z, 0.0), 0.9, 0.0), raw=True)            # chiusa fra guardia e pomo, l'ombra d'angolo la faceva nera
    p.chunk((0, 0, 0), (0.15, 0.18, 0.15), matrix=blade @ place((-0.62, 0, 0.0)), planes=5, bite=0.2, tint=1.0)
    p.berm(around(0.58, 12), 0.18, 0.14)
    for a, r, s in ((-0.7, 0.68, 0.24), (-2.4, 0.7, 0.18), (0.6, 0.68, 0.28)):
        p.chunk((math.cos(a) * r, math.sin(a) * r, s * 0.2), (s * 1.3, s, s * 0.7), rot=a, planes=6, ground=-0.04)
    p.done(sharp=0.8)


# --- la sala del re --------------------------------------------------------------------------------------------------------------

W, L, H = 1.25, 2.5, 0.85          # la vasca del re: chi si alza ci mette mani e piede (coffin_rise.gd)


def trough(p):
    """La vasca, scavata in un masso solo: angoli più grossi, orlo tondo dall'uso, una crepa vera sul davanti e uno spigolo perso. Dove il
    morto mette le mani (a metà dei lati lunghi) e il piede (il davanti) l'orlo è intero."""
    a, b = W / 2, L / 2
    sides = (((-a, -b), (1, 0), W), ((a, -b), (0, 1), L), ((a, b), (-1, 0), W), ((-a, b), (0, -1), L))
    line, broken = [], {}
    for k, (start, way, long) in enumerate(sides):
        out = Vector((way[1], -way[0]))
        mids = {0: (0.42, 0.72, 0.8, 0.88), 2: (0.62,)}.get(k, (0.8, 1.3, 1.8))
        for d, proud in [(0.07, 0.03), (0.22, 0.045), (0.27, 0.0)] + [(m, 0.0) for m in mids] + [(long - 0.27, 0.0), (long - 0.22, 0.045), (long - 0.07, 0.03)]:
            if k == 0 and d == 0.8:
                broken[len(line)] = 1.0                       # la crepa
            line.append((Vector(start) + Vector(way) * d, out, proud))
    n = len(line)
    hall = Vector((a - 0.17, b - 0.17))
    rings, lit = [], {}
    #  altezza, quanto sporge, quanto entra la crepa, di quanto si sposta di lato
    for j, (z, off, deep, slip) in enumerate(((0.16, 0.11, 0.0, 0.0), (0.33, 0.012, 0.02, 0.05), (0.58, 0.0, 0.06, -0.03), (0.79, 0.0, 0.1, 0.03), (H, -0.045, 0.1, 0.0), (H, -0.12, 0.03, 0.02), (0.76, -0.17, 0.0, 0.0), (0.24, -0.17, 0.0, 0.0))):
        ring = []
        for i, (at, out, proud) in enumerate(line):
            worn = rng.uniform(-0.012, 0.012) if j else 0.0
            q = at + out * (off + (proud if 0 < j < 5 else 0.0) + worn - deep * broken.get(i, 0.0))
            if i in broken:
                q += Vector((slip, 0.0))
            if j >= 5:                                        # dentro: un rettangolo solo, più grande del morto
                q = Vector((min(max(at.x, -hall.x), hall.x), min(max(at.y, -hall.y), hall.y))) - out * (0.0 if j > 5 else -0.05)
            chip = max(0.0, 1.0 - (at - Vector((-a, -b))).length / 0.3) if 2 < j < 6 else 0.0          # lo spigolo perso, davanti a sinistra
            up = z - 0.17 * chip + (rng.uniform(-0.012, 0.004) if j in (4, 5) else 0.0) - 0.07 * broken.get(i, 0.0) * (j in (4, 5))
            v = Vector((q.x, q.y, up))
            lit[tuple(round(c, 3) for c in v)] = 0.3 if i in broken and j else 0.16 + 0.5 * max(0.0, (z - 0.24) / 0.6) if j > 5 else 1.0
            ring.append(v)
        rings.append(ring)
    rings.append([Vector((0, 0, 0.24))] * n)
    p.loft(rings, lambda c, nn: (lit.get(tuple(round(x, 3) for x in c), 0.1), 0.8, 0.0))


def rough_rect(w, l, step=0.5, jag=0.035):
    """Contorno di una lastra rettangolare spaccata a mano, antiorario."""
    out = []
    corners = [Vector(c) for c in ((-w, -l), (w, -l), (w, l), (-w, l))]
    for c, d in zip(corners, corners[1:] + corners[:1]):
        way = (d - c).normalized()
        many = max(1, round((d - c).length / step))
        out.append(tuple(c + way * rng.uniform(0.06, 0.16)))
        for i in range(1, many):
            out.append(tuple(c.lerp(d, i / many) + Vector((way.y, -way.x)) * rng.uniform(-jag, jag * 0.4)))
        out.append(tuple(d - way * rng.uniform(0.05, 0.12)))
    return out


def snake(p, side):
    """Un serpe per fianco, la testa verso chi entra: un capo solo e largo, che si legge da lontano."""
    out = Vector((side, 0, 0))
    path = [Vector((side * W / 2, -0.94 + 1.86 * i / 15, 0.55 + 0.12 * math.sin(i / 15 * TAU * 2.25))) for i in range(16)]
    p.ribbon(path, [0.19, 0.18] + [0.13 - 0.007 * i for i in range(14)], [0.055, 0.065] + [0.05] * 14, out, plain(1.0, 1.0), ridge=True)


def king():
    p = Piece("sarcophagus", 0.5)
    for y0, y1, top in ((-1.5, -0.32, 0.225), (-0.28, 1.5, 0.205)):          # lo zoccolo: due lastroni, nemmeno alti uguali
        p.flag([(x, (y0 + y1) / 2 + y) for x, y in rough_rect(0.875, (y1 - y0) / 2)], top, tint=0.3 if y0 < -1 else 0.55, bevel=0.035, rim=0.2, side=0.9)
    trough(p)
    for side in (-1, 1):
        snake(p, side)
    braid(p, (-0.36, -L / 2, 0.54), (0.36, -L / 2, 0.54), FRONT, 0.13, 0.095, 0.05, 1.0, plain(1.0, 1.0), steps=5)
    p.berm(rough_rect(0.86, 1.48, 0.7), 0.15, 0.1)
    p.done(sharp=0.8)

    # coperchio: il re disteso, consumato, le mani sull'elsa (da chiuso la testa sta a nord). Si è crepato da parte a parte, all'altezza
    # delle ginocchia: due pezzi, e in mezzo il buio di dentro
    p = Piece("lid", 0.5)
    hw, hl = W / 2 + 0.1, L / 2 + 0.1
    crack = [(-hw, -0.7), (-0.44, -0.54), (-0.2, -0.66), (0.1, -0.44), (0.38, -0.52), (hw, -0.3)]
    south = [(-hw + 0.05, -hl), (0.0, -hl + 0.02), (hw - 0.2, -hl), (hw - 0.05, -hl + 0.13), (hw, -0.9)] + crack[::-1]
    north = crack + [(hw - 0.01, 0.4), (hw, hl - 0.06), (hw - 0.07, hl), (-0.1, hl - 0.015), (-hw + 0.06, hl), (-hw, hl - 0.05), (-hw + 0.012, 0.3)]
    for poly, tint in ((south, 0.3), (north, 0.42)):
        c = Vector((sum(q[0] for q in poly) / len(poly), sum(q[1] for q in poly) / len(poly), 0))
        def ring(k, z):
            out = []
            for i, q in enumerate(poly):
                away = Vector((q[0], q[1], 0)) - c
                out.append(c + away * (1 - k / away.length) + UP * (z + (rng.uniform(-0.01, 0.01) if 0 < z < 0.16 else 0.0)))
            return out
        p.loft([[c] * len(poly), ring(0.05, 0.0), ring(0.012, 0.05), ring(0.012, 0.115), ring(0.065, 0.17), [c + UP * 0.18] * len(poly)], lambda q, n, t=tint: (0.75 if q.z < 0.02 else 1.0, t, 0.0))
    # la figura: dalla crepa in giù e dalla crepa in su. Attorno il solco, o dall'alto si perde nella lastra
    p.groove([(-0.26, -0.68), (-0.25, -0.98), (-0.19, -1.14), (0.19, -1.14), (0.25, -0.98), (0.26, -0.52)], 0.186, 0.075, 0.4)
    p.groove([(0.28, -0.36), (0.3, 0.1), (0.43, 0.32), (0.43, 0.6), (0.25, 0.71), (0.23, 0.92), (0.14, 1.07), (-0.14, 1.07), (-0.23, 0.92), (-0.25, 0.71), (-0.43, 0.6), (-0.43, 0.32), (-0.3, 0.1), (-0.28, -0.56)], 0.186, 0.075, 0.4)
    def lying(y, wide, high, skew=0.0):
        return [Vector((-math.cos(k / 6 * math.pi) * wide, y - skew * math.cos(k / 6 * math.pi) * wide, 0.165 + math.sin(k / 6 * math.pi) ** 0.8 * high)) for k in range(7)]
    robe, bright = plain(1.0, 0.85), plain(1.0, 1.0)
    p.loft([lying(-1.13, 0.17, 0.02), lying(-1.09, 0.21, 0.21), lying(-0.97, 0.23, 0.17), lying(-0.66, 0.24, 0.13, 0.35), lying(-0.6, 0.23, 0.02, 0.35)], robe, closed=False)
    p.loft([lying(-0.5, 0.24, 0.02, 0.35), lying(-0.46, 0.25, 0.14, 0.35), lying(-0.1, 0.27, 0.17), lying(0.2, 0.28, 0.17), lying(0.5, 0.4, 0.21), lying(0.62, 0.4, 0.17), lying(0.7, 0.2, 0.05)], robe, closed=False)
    # testa grossa, barba larga sul petto, la corona a cinque punte: è quello che si riconosce dall'alto
    p.loft([[Vector((math.cos(k / 8 * TAU) * r, 0.88 + math.sin(k / 8 * TAU) * r * 1.12, z)) for k in range(8)] for r, z in ((0.17, 0.16), (0.185, 0.3), (0.12, 0.42), (0.0, 0.45))], bright)
    p.ribbon([(0, 0.8, 0.4), (0, 0.64, 0.41), (0, 0.4, 0.385)], [0.24, 0.27, 0.04], [0.03, 0.05, 0.01], UP, bright, ridge=True)
    for a in (-1.3, -0.65, 0.0, 0.65, 1.3):
        d = Vector((math.sin(a), math.cos(a), 0))
        at, side = Vector((0, 0.9, 0.17)) + d * 0.16, Vector((d.y, -d.x, 0)) * 0.095
        p.loft([[at + side, at - side, at - side + UP * 0.17, at + side + UP * 0.17], [at + d * 0.25 + UP * 0.07] * 4], bright)
    p.ribbon([(0, 0.2, 0.33), (0, -0.4, 0.31)], [0.13, 0.12], 0.055, UP, bright, ridge=True)          # la spada, spezzata anche lei
    p.ribbon([(0.02, -0.68, 0.29), (0.02, -1.0, 0.31)], [0.12, 0.05], 0.05, UP, bright, ridge=True)
    p.block((0, 0.23, 0.37), (0.4, 0.1, 0.07), bevel=0, jitter=0.01, tint=1.0, keep=SEEN + (BACK,))
    for side in (-1, 1):
        p.tube([(side * 0.35, 0.54, 0.26), (side * 0.35, 0.14, 0.24), (side * 0.05, 0.3, 0.4)], [0.085, 0.08, 0.075], 5, plain(1.0, 0.8))
    p.done(sharp=0.8)

    # testata della sala: prende il posto di un muro da 2 m (si abbassa con lui quando il re è caduto)
    p = Piece("king_headwall")
    masonry(p, -1, 1)
    p.rock((0, -0.03, 1.3), (1.5, 0.3, 2.6), cuts=2, rough=0.03, square=0.92, tint=0.85, keep=SEEN)
    p.block((0, -0.17, 1.28), (1.1, 0.08, 2.1), bevel=0.03, jitter=0.012, tint=0.9, light=0.72, keep=SEEN)
    for side in (-1, 1):
        braid(p, (side * 0.35, -0.215, 0.35), (side * 0.35, -0.215, 1.72), FRONT, 0.115, 0.09, 0.05, 2.0, plain(1.0, 1.0))
        p.ribbon([(side * 0.52, -0.21, 0.28), (side * 0.52, -0.21, 2.26)], 0.07, 0.05, FRONT, plain(1.0, 0.95), ridge=True)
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
