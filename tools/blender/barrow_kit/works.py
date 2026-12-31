"""Le cose che servono al gioco: porta ad anelli, grata, fuochi, urne, trappole, stele e pilastro da girare. Misure e origini
sono quelle della prima versione (il codice ci appoggia segni, fiamme e collisioni)."""
from .core import *
from .shell import masonry, foot, crest

R = 1.32         # raggio della porta ad anelli


def ring(name, r0, r1, thick, tint):
    q = Piece(name)
    seg, b = 36, 0.025
    prof = ((r0, 0.0), (r0, -thick + b), (r0 + b, -thick), (r1 - b, -thick), (r1, -thick + b), (r1, 0.0))
    tmp = bmesh.new()
    rows = [[tmp.verts.new((math.cos(i / seg * TAU) * r, y, math.sin(i / seg * TAU) * r)) for i in range(seg)] for r, y in prof]
    for a, bb in zip(rows, rows[1:]):
        for i in range(seg):
            j = (i + 1) % seg
            tmp.faces.new([a[i], a[j], bb[j], bb[i]])
    tmp.verts.index_update()
    bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces)
    tmp.normal_update()
    if sum(f.normal.dot(FRONT) for f in tmp.faces) < 0:
        bmesh.ops.reverse_faces(tmp, faces=tmp.faces)
        tmp.normal_update()
    q._add(tmp, lambda c, n: (1.0 if c.y < -thick + 0.03 else 0.3, tint, 0.0))
    tmp.free()
    for i in range(6):                       # tacche che dividono l'anello in sei
        a = i / 6 * TAU + TAU / 12
        m = Matrix.Rotation(-a, 4, "Y") @ Matrix.Translation(((r0 + r1) / 2, -thick - 0.004, 0))
        q.block((0, 0, 0), (r1 - r0 - 0.05, 0.03, 0.035), matrix=m, tint=0.1, bevel=0, jitter=0.0, light=0.35)
    return q.done(shade=0)


def ring_door():
    p = Piece("ringdoor_frame")
    stones = 13
    for i in range(stones):
        a = math.pi * (i + 0.5) / stones
        m = Matrix.Translation((math.cos(a) * (R + 0.25), 0.0, R + 0.02 + math.sin(a) * (R + 0.25))) @ Matrix.Rotation(-a, 4, "Y")
        p.block((0, 0, 0), (0.46, 0.66 + 0.1 * (i % 2), math.pi * (R + 0.26) / stones - 0.012), matrix=m, tint=0.65 + 0.35 * (i % 2), bevel=0.05, jitter=0.018)
    for side in (-1, 1):
        p.chunk((side * (R + 0.28), 0.02, 0.66), (0.56, 0.78, 1.42), planes=9, bite=0.18, square=0.66, tint=0.85, flat=(Vector((-side, 0, 0)),), ground=-0.04)
        x0, x1 = sorted((side * 3, side * (R + 0.42)))
        masonry(p, x0, x1, 0, WALL_H + 0.45, y=0.1)
        foot(p, x0, x1, 0.1)
        for a, wide in ((22, 0.55), (45, 0.7), (67, 0.6)):         # fra l'arco tondo e il muro dritto
            a = math.radians(a)
            p.chunk((side * math.cos(a) * (R + 0.58), 0.26, R + math.sin(a) * (R + 0.58)), (wide * 1.05, 0.52, wide), planes=8, bite=0.2, square=0.55, rot=side * 0.2, tint=0.5, light=0.75, keep=SEEN)
    p.chunk((0, 0.12, 2 * R + 0.74), (3.5, 0.64, 0.5), planes=10, bite=0.2, square=0.6, worn=0.1, tint=0.9, keep=SEEN)
    crest(p, -3, 3, WALL_H + 0.45, 1.7, 0.1, cols=10)
    p.done()
    ring("ring_outer", 0.94, R - 0.01, 0.16, 0.75)
    ring("ring_middle", 0.56, 0.925, 0.21, 0.55)
    ring("ring_inner", 0.2, 0.545, 0.26, 0.85)
    p = Piece("ring_hub")
    p.lathe([(0.19, 0.0), (0.19, 0.27), (0.15, 0.31), (0.001, 0.33)], 14, plain(1.0, 0.95))
    p.done(shade=0).data.transform(Matrix.Rotation(math.radians(90), 4, "X"))
    p = Piece("ringdoor_back")
    p.grid([[Vector((-R + 2 * R * i, 0.02, 2 * R * j)) for i in (0, 1)] for j in (0, 1)], plain(0.0, 0.0))
    p.done(shade=0)


def fire():
    p = Piece("grate")
    for i in range(9):
        x = -1.0 + 0.25 * i
        p.block((x, 0, 1.08), (0.065, 0.065, 2.16), rot=math.radians(45), bevel=0, jitter=0.004, tint=0.4)
        p.lathe([(0.055, 2.12), (0.05, 2.2), (0.001, 2.32)], 4, plain(1.0, 0.8), at=(x, 0, 0))
    for z in (0.3, 1.1, 1.85):
        p.block((0, -0.045, z), (2.16, 0.035, 0.09), bevel=0.01, jitter=0.004, tint=0.6)
        for i in range(0, 9, 2):
            p.lathe([(0.03, 0.0), (0.001, 0.03)], 4, plain(1.0, 1.0), matrix=place((-1.0 + 0.25 * i, -0.06, z), rx=math.radians(90)))
    p.done(shade=0.8, reach=0.2)

    # braciere: un masso scavato a scodella sopra un altro che fa da piede. Bocca e altezza del fuoco sono quelle di sempre (0,83 dentro)
    p = Piece("brazier", 0.5)
    p.chunk((0.02, 0.0, 0.2), (0.86, 0.8, 0.5), planes=9, bite=0.24, square=0.5, tint=0.25, ground=-0.04)
    n = 10
    ways = [rng.uniform(0.93, 1.07) for _ in range(n)]
    worn = [rng.uniform(-0.045, 0.015) for _ in range(n)]
    def bowl(r, z, lip=0.0, even=0.0):
        return [Vector((math.cos(i / n * TAU) * r * (ways[i] + (1 - ways[i]) * even), math.sin(i / n * TAU) * r * (ways[i] + (1 - ways[i]) * even), z + worn[i] * lip)) for i in range(n)]
    p.loft([bowl(0.3, 0.38), bowl(0.42, 0.52), bowl(0.485, 0.72), bowl(0.47, 0.9, 0.6), bowl(0.42, 0.95, 1.0, 0.5), bowl(0.345, 0.93, 0.6, 1.0), bowl(0.3, 0.83, 0.0, 1.0), [Vector((0, 0, 0.82))] * n],
           lambda c, nn: (1.0 if math.hypot(c.x, c.y) > 0.36 or c.z < 0.8 else 0.3, 0.6, 0.0))
    for a, s in ((2.2, 0.22), (5.0, 0.17)):
        p.rock((math.cos(a) * 0.5, math.sin(a) * 0.5, s * 0.18), (s * 1.4, s, s * 0.8), cuts=0, rough=0.15, rot=a, keep=SEEN + (BACK,))
    p.berm(around(0.38), 0.16, 0.13)
    p.done(sharp=0.8)
    p = Piece("coals", 0.5, atlas=True, ground=False)
    for i in range(13):
        a, r = i * 2.4, 0.3 * math.sqrt((i + 0.5) / 13)
        s = rng.uniform(0.12, 0.17)
        p.rock((math.cos(a) * r, math.sin(a) * r, 0.91 - r * 0.12), (s, s * 0.85, s * 0.75), cuts=0, rough=0.2, rot=rng.uniform(0, 3), mat="slag",
               earth=rng.choice((0.35, 0.75, 1.0)), keep=SEEN + (BACK,), flat=True)
    p.done(shade=0)
    p = Piece("torch_iron", 0.0, wall=True, ground=False)
    p.block((0, -0.04, 1.55), (0.12, 0.05, 0.36), bevel=0.012, jitter=0.003, tint=0.4)
    p.block((0, -0.16, 1.5), (0.05, 0.22, 0.05), bevel=0, jitter=0.0, tint=0.5)
    p.lathe([(0.05, 1.5), (0.085, 1.58), (0.11, 1.72), (0.09, 1.72), (0.05, 1.62)], 7, plain(0.9, 0.5), at=(0, -0.27, 0))
    p.done(shade=0.8, reach=0.3)
    p = Piece("torch_wood", 0.0, atlas=True, ground=False)
    p.lathe([(0.03, 1.3), (0.045, 1.6), (0.05, 1.72), (0.075, 1.76)], 6, plain(0.9, 0.3), at=(0, -0.27, 0), mat="oak")
    p.lathe([(0.075, 1.76), (0.085, 1.92), (0.05, 1.98), (0.001, 1.98)], 6, lambda c, n: (1.0, 0.3, 0.6 if c.z > 1.9 else 0.15), at=(0, -0.27, 0), mat="slag")
    p.done(shade=0)

    for k, prof in enumerate((((0.001, 0.0), (0.13, 0.0), (0.15, 0.04), (0.25, 0.22), (0.27, 0.34), (0.2, 0.47), (0.12, 0.53), (0.12, 0.57), (0.16, 0.62), (0.12, 0.62), (0.09, 0.5)),
                              ((0.001, 0.0), (0.17, 0.0), (0.2, 0.05), (0.3, 0.16), (0.31, 0.24), (0.24, 0.34), (0.2, 0.37), (0.23, 0.42), (0.18, 0.42), (0.15, 0.32)),
                              ((0.001, 0.0), (0.1, 0.0), (0.12, 0.05), (0.17, 0.3), (0.18, 0.5), (0.13, 0.66), (0.09, 0.72), (0.13, 0.8), (0.09, 0.8), (0.06, 0.68)))):
        p = Piece(f"urn_{k}", 0.5)
        top = prof[-2][1]
        belly = max(r for r, z in prof)
        mouth, deep = prof[-1]                       # il fondo del collo è chiuso e buio: dentro non si vede il pavimento
        p.lathe((*prof[1:], (0.001, deep - 0.02)), 12, lambda c, n, t=top, m=mouth: ((0.12 if math.hypot(c.x, c.y) < m + 0.01 and c.z > t * 0.6 else 1.0),
                                                            0.6, 0.0))
        for a in (0.4, 0.4 + math.pi) if k != 1 else ():
            h = [Vector((math.cos(a) * r, math.sin(a) * r, z)) for r, z in ((belly * 0.62, top * 0.86), (belly * 1.02, top * 0.84), (belly * 1.05, top * 0.62))]
            p.tube(h, 0.018, 4, plain(1.0, 0.8), cap=False)
        p.done(1.2)
    p = Piece("shard", 0.5)
    rows = [[Vector((-0.09 + 0.18 * i / 2, -0.03 + 0.05 * abs(i - 1), -0.07 + 0.14 * j)) for i in range(3)] for j in range(2)]
    p.grid(rows, plain(0.9, 0.5), both=True)
    p.done(shade=0)


def traps():
    p = Piece("plate", 0.5, ground=False)            # la lastra che cede: si riconosce, è l'unica squadrata e scolpita
    p.block((0, 0, 0.0), (1.3, 1.3, 0.12), tint=1.0, bevel=0.05, jitter=0.012, front=UP, deep=0.22)
    for a in range(4):
        m = Matrix.Rotation(math.radians(90 * a), 4, "Z")
        p.ribbon([m @ Vector((-0.5, -0.5, 0.055)), m @ Vector((0, -0.5, 0.055)), m @ Vector((0.5, -0.5, 0.055))], 0.05, 0.022, UP, plain(1.0, 1.0))
    p.done(shade=0.8, reach=0.12)
    p = Piece("vent", 0.5, ground=False)
    for i in range(5):
        p.block((-0.56 + 0.28 * i, 0, -0.02), (0.09, 1.3, 0.09), bevel=0.012, jitter=0.004, tint=0.4, keep=SEEN)
    for side in (-1, 1):
        p.block((0, side * 0.66, -0.02), (1.4, 0.14, 0.14), bevel=0.025, jitter=0.01, tint=0.6)
        p.block((side * 0.68, 0, -0.02), (0.14, 1.3, 0.14), bevel=0.025, jitter=0.01, tint=0.6)
    for a in range(4):                               # la buca: quattro pareti scure che scendono fino ai carboni (`vent_coals`, make_barrow_lights.py)
        m = Matrix.Rotation(math.radians(90 * a), 4, "Z")
        p.grid([[m @ Vector((x, 0.62, -0.05)), m @ Vector((x * 0.96, 0.60, -0.26))] for x in (0.64, 0.2, -0.22, -0.64)], lambda c, n: (0.12 + 0.5 * max(0.0, 1 + c.z / 0.2), 0.3, 0.2))
    p.done(shade=0.8, reach=0.15)

    p = Piece("dart_face", ground=False)             # testa di bestia che sputa dardi: muso, arcate, bocca nera
    p.block((0, 0.05, 1.05), (0.72, 0.3, 0.86), tint=0.9, bevel=0.1, jitter=0.02)
    p.block((0, -0.14, 0.98), (0.34, 0.24, 0.5), tint=1.0, bevel=0.07, jitter=0.012)
    for side in (-1, 1):
        p.block((side * 0.2, -0.14, 1.27), (0.24, 0.12, 0.1), tint=1.0, bevel=0.03, jitter=0.008, matrix=place((side * 0.2, -0.14, 1.27), ry=side * -0.45))
        p.block((side * 0.33, -0.02, 1.52), (0.14, 0.16, 0.26), tint=0.8, bevel=0.05, jitter=0.01, matrix=place((side * 0.33, -0.02, 1.52), ry=side * 0.4))
        p.block((side * 0.1, -0.27, 0.86), (0.05, 0.05, 0.13), tint=1.0, bevel=0.015, jitter=0.0)
    p.block((0, -0.25, 0.87), (0.24, 0.05, 0.16), tint=0.0, bevel=0.03, jitter=0.0, light=0.0)
    p.done()

    p = Piece("axe_shaft", 0.5, ground=False)        # origine al perno, in alto
    p.block((0, 0, -0.95), (0.09, 0.09, 1.9), bevel=0.02, jitter=0.004, tint=0.4)
    p.block((0, 0, 0), (0.5, 0.2, 0.2), bevel=0.05, jitter=0.01, tint=0.7)
    p.done(shade=0)
    p = Piece("axe_blade", 0.5, ground=False)
    tmp = bmesh.new()
    outline = [(0.0, -1.62), (0.2, -1.66), (0.42, -1.45), (0.66, -1.36), (0.78, -1.74), (0.74, -2.05), (0.5, -2.3), (0.22, -2.4), (0.0, -2.42)]
    outline += [(-x, z) for x, z in reversed(outline[1:-1])]
    center = tmp.verts.new((0, -0.075, -1.98)), tmp.verts.new((0, 0.075, -1.98))
    inner = [[tmp.verts.new((x * 0.72, s * 0.06, -1.98 + (z + 1.98) * 0.72)) for x, z in outline] for s in (-1, 1)]
    rim = [tmp.verts.new((x, 0, z)) for x, z in outline]
    n = len(outline)
    for i in range(n):
        j = (i + 1) % n
        tmp.faces.new([center[0], inner[0][i], inner[0][j]])
        tmp.faces.new([center[1], inner[1][j], inner[1][i]])
        tmp.faces.new([inner[0][i], rim[i], rim[j], inner[0][j]])
        tmp.faces.new([inner[1][i], inner[1][j], rim[j], rim[i]])
    tmp.verts.index_update()
    bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces)
    tmp.normal_update()
    p._add(tmp, lambda c, nn: (1.0, 1.0 if abs(c.y) < 0.02 else 0.35, 0.0))
    tmp.free()
    p.done(0.4, shade=0)


def signs():
    p = Piece("stele", 0.5)
    p.rock((0, 0, 0.09), (1.12, 0.7, 0.26), cuts=1, rough=0.06, square=0.85, tint=0.4)
    p.block((0, 0, 0.95), (0.86, 0.26, 1.62), tint=0.95, bevel=0.06, jitter=0.03, taper=(0.86, 0.9))
    p.done()
    p = Piece("turnstone", 0.5)      # pilastro a tre facce: ogni 120° un segno
    p.lathe([(0.56, 0.0), (0.56, 0.16), (0.5, 0.2)], 18, plain(0.8, 0.5))
    tmp = bmesh.new()
    rows = []
    for r, z in ((0.40, 0.2), (0.46, 0.26), (0.46, 1.42), (0.40, 1.5), (0.001, 1.56)):
        rows.append([])
        for i in range(3):
            for d in (-0.92, 0.92):     # tre facce larghe con gli spigoli smussati
                a = math.radians(-90 + 120 * i) + d * 0.86
                rows[-1].append(tmp.verts.new((math.cos(a) * r * 1.18, math.sin(a) * r * 1.18, z)))
    for a, b in zip(rows, rows[1:]):
        for i in range(6):
            j = (i + 1) % 6
            tmp.faces.new([a[i], a[j], b[j], b[i]])
    tmp.verts.index_update()
    bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces)
    tmp.normal_update()
    p._add(tmp, plain(1.0, 0.9))
    tmp.free()
    p.done(0.35)

    p = Piece("chain", 0.0, ground=False)            # catena che pende dal muro, con un gancio
    for i in range(9):
        z = 2.2 - i * 0.115
        m = Matrix.Translation((0, -0.14, z)) @ Matrix.Rotation(0 if i % 2 else math.radians(90), 4, "Z")
        link = [m @ Vector((math.sin(k / 6 * TAU) * 0.045, 0, math.cos(k / 6 * TAU) * 0.075)) for k in range(7)]
        p.tube(link, 0.015, 3, plain(1.0, 0.6), cap=False)
    p.lathe([(0.001, 1.02), (0.07, 1.04), (0.09, 1.1), (0.05, 1.16), (0.001, 1.17)], 7, plain(0.9, 0.8), at=(0, -0.14, 0))
    p.done(shade=0)


def build():
    ring_door()
    fire()
    traps()
    signs()
