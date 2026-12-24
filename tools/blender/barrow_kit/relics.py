"""Quello che i morti delle scene hanno lasciato (docs/dungeon.md → «Le scene»): la nave, la tavola del banchetto, il fuoco spento, armi e
scudi per terra, il conto dei giorni graffiato nel muro."""
from .core import *
from .dead import DOWN, scorch, spear, supine
from .props import QUARTER, bone, candle, plank_box, skull, sword

PAINT = (("cloth", 0.9, "old_oak", 0.4), ("old_oak", 0.8, "bronze", 0.5), ("linen", 0.5, "old_oak", 0.2), ("bark", 0.4, "linen", 0.6))


def round_shield(p, m, r=0.45, paint=0, gone=(), light=1.0):
    """Scudo tondo, la faccia dipinta verso Z di `m`: spicchi di due colori, orlo e umbone di ferro. `gone` = spicchi (su 12) spezzati."""
    a_mat, a_tint, b_mat, b_tint = PAINT[paint]
    for i in range(12):
        a0, a1 = i / 12 * TAU, (i + 1) / 12 * TAU
        far = r * (rng.uniform(0.4, 0.65) if i in gone else 1.0)
        first = (i // 3) % 2 == 0
        tri = [Vector((math.cos(a) * d, math.sin(a) * d, z)) for a, d, z in ((a0, 0.09, 0.05), (a0, far, 0.02), (a1, far, 0.02), (a1, 0.09, 0.05))]
        p.grid([[m @ tri[1], m @ tri[2]], [m @ tri[0], m @ tri[3]]], plain(light, a_tint if first else b_tint), mat=a_mat if first else b_mat, fit=(0.14, 0.6), both=True)
        if i not in gone:
            p.ribbon([m @ Vector((math.cos(a) * r, math.sin(a) * r, 0.01)) for a in (a0, (a0 + a1) / 2, a1)], 0.055, 0.024, m.to_3x3() @ UP, plain(light, 0.8), mat="iron")
    p.lathe([(0.13, 0.045), (0.105, 0.07), (0.08, 0.12), (0.001, 0.14)], 8, plain(light, 1.0), mat="iron", matrix=m)


def ship(p, long=4.3, beam=0.7, low=0.46, deck=0.24):
    """Barca di fasciame, lungo Y, mezza sepolta: quattro corsi per fianco, le due ruote che si arricciano, un tavolato dentro."""
    half = long / 2

    def edge(t, y):
        """Punto del fianco: t = 0 chiglia … 1 bordo."""
        k = min(abs(y) / half, 1.0)
        wide = beam * (1 - k ** 2.6) ** 0.8
        top = low + 0.42 * k ** 2.4
        keel = -0.22 + 0.5 * k ** 5
        a = t * QUARTER
        return Vector((wide * math.sin(a) ** 0.85, y, keel + (top - keel) * (1 - math.cos(a)) ** 0.95))

    stations = [half * math.sin((i / 10 * 2 - 1) * QUARTER) * 0.985 for i in range(11)]
    for side in (-1, 1):
        for s in range(4):                         # ogni corso copre un poco quello sotto
            t0, t1 = 0.3 + s * 0.175, 0.3 + (s + 1) * 0.175
            for inner in (False, True):
                rows = []
                for t, out in ((t1, 0.0), (t0, 0.022)):
                    rows.append([])
                    for y in stations:
                        q = edge(t, y)
                        q.x += (out if not inner else -0.03) * (1 - (abs(y) / half) ** 4)
                        rows[-1].append(Vector((side * q.x, q.y, q.z)))
                p.grid(rows, plain(0.7 if inner else 1.0, (0.35, 0.8, 0.5, 0.95)[s]), mat="old_oak", fit=(1.0, 0.2), flip=(side > 0) == inner)
        rail = [Vector((side * edge(1.0, y).x, y, edge(1.0, y).z)) for y in stations]
        p.tube(rail, 0.035, 4, plain(1.0, 0.9), mat="oak", flat=0.8)
        for y in (-1.15, -0.4, 0.4, 1.15):         # ordinate
            q = [edge(t, y) for t in (0.35, 0.65, 0.97)]
            p.tube([Vector((side * (v.x - 0.045), y, v.z)) for v in q], 0.028, 4, plain(0.85, 0.3), mat="oak")
    for end in (-1, 1):                            # ruote di prua e di poppa
        top = edge(1.0, half * 0.985)
        path = [(0, end * (half - 0.32), -0.08), (0, end * (half - 0.03), 0.24), (0, end * (half + 0.06), top.z + 0.06), (0, end * (half + 0.03), top.z + 0.38), (0, end * (half - 0.12), top.z + 0.6),
                (0, end * (half - 0.3), top.z + 0.62), (0, end * (half - 0.36), top.z + 0.47), (0, end * (half - 0.25), top.z + 0.42)]
        p.tube(path, [0.075, 0.075, 0.07, 0.06, 0.05, 0.042, 0.036, 0.024], 5, plain(1.0, 0.8), mat="oak")
    # il tavolato: alto, o la foschia riempie la barca e copre chi ci riposa
    for x in (-0.5, -0.3, -0.1, 0.1, 0.3, 0.5):
        reach = half * (0.56 if abs(x) > 0.4 else 0.7 if abs(x) > 0.2 else 0.79)
        p.block((x, rng.uniform(-0.05, 0.05), deck + rng.uniform(-0.008, 0.008)), (0.19, reach * 2, 0.05), bevel=0.01, jitter=0.006, mat="oak", tint=rng.random(), light=0.85)


def cup(p, at, s=1.0, tipped=None, mat="bronze"):
    m = place(at, s=s) if tipped is None else place(at, rz=tipped, rx=QUARTER, s=s)
    p.lathe([(0.035, 0.0), (0.012, 0.012), (0.012, 0.05), (0.04, 0.07), (0.05, 0.125), (0.043, 0.122), (0.02, 0.08), (0.001, 0.075)], 7, plain(1.0, 0.8), mat=mat, matrix=m)


def horn(p, at, turn=0.0, s=1.0):
    m = place(at, rz=turn, s=s)
    p.tube([m @ Vector(v) for v in ((0.17, 0.0, 0.05), (0.06, 0.05, 0.045), (-0.06, 0.055, 0.035), (-0.16, 0.0, 0.025), (-0.21, -0.07, 0.02))], [0.045 * s, 0.038 * s, 0.028 * s, 0.017 * s, 0.004], 6, plain(1.0, 0.35), mat="bone")
    p.lathe([(0.047, 0.0), (0.05, 0.012), (0.046, 0.024), (0.03, 0.02)], 6, plain(1.0, 1.0), mat="bronze", matrix=m @ place((0.16, 0.004, 0.05), ry=QUARTER, rz=-0.1))


def axe_flat(p, m, long=0.85):
    """Ascia distesa: il manico lungo Y di `m`, la lama di piatto verso +X."""
    p.tube([m @ Vector((0, -long * 0.5, 0.02)), m @ Vector((0.012, 0, 0.022)), m @ Vector((0, long * 0.5, 0.03))], 0.017, 5, plain(1.0, 0.7), mat="old_oak")
    y = long * 0.42
    top = [Vector(v) for v in ((-0.03, y + 0.035, 0.05), (0.06, y + 0.045, 0.045), (0.16, y + 0.11, 0.03), (0.185, y - 0.02, 0.028), (0.13, y - 0.15, 0.03), (0.05, y - 0.045, 0.045), (-0.03, y - 0.035, 0.05))]
    rings = [[m @ Vector((v.x, v.y, 0.012)) for v in top], [m @ v for v in top], [m @ Vector((0.07, y, 0.05))] * 7]
    p.loft([r[::-1] for r in rings], plain(1.0, 0.9), mat="iron")


def build():
    p = Piece("ship", 0.5, atlas=True)                        # sepoltura con la nave: lui disteso, le mani sulla spada
    ship(p)
    up = 0.265                                                 # sopra il tavolato
    p.grid([[Vector((x, y, up + 0.012 + 0.02 * math.sin(x * 9 + y * 5) - (0.012 if abs(x) > 0.3 else 0))) for x in (-0.4, -0.14, 0.13, 0.41)] for y in (1.0, 0.4, -0.2, -0.75, -1.1)], plain(0.9, 0.3), mat="fur", flip=True, plan=(1.0, 2.1))
    supine(p, (((-0.05, -0.1, 0.3), (-1, 0, 0.1), (0.8, -0.5, 0), DOWN, 0.6), ((0.05, -0.17, 0.31), (1, 0, 0.1), (-0.8, 0.3, 0), DOWN, 0.6)), base=Matrix.Translation((0, 0.42, up)))
    sword(p, place((0.0, 0.44, up + 0.285), rx=-QUARTER + 0.12), 1.05)
    for side, rows in ((1, ((-1.05, 0, 0.35), (-0.36, 1, 0.36), (0.34, 0, 0.36), (1.02, 2, 0.35))), (-1, ((-0.7, 2, 0.35), (0.75, 0, 0.35)))):      # gli scudi appesi fuori bordo, la faccia dipinta in su
        for y, paint, r in rows:
            k = abs(y) / 2.15
            round_shield(p, place((side * (0.7 * (1 - k ** 2.6) ** 0.8 + 0.09), y, 0.34 + 0.42 * k ** 2.4), rz=0.0 if side > 0 else 2 * QUARTER, ry=0.0) @ place(ry=QUARTER - 0.62), r, paint, {3, 4} if y > 1 else ())
    for x, y, a in ((-0.42, -1.0, 0.1), (0.4, 1.1, 2.2)):
        horn(p, (x, y, up), a, 1.1)
    p.lathe([(0.07, 0.0), (0.13, 0.07), (0.15, 0.18), (0.09, 0.29), (0.1, 0.33), (0.07, 0.32), (0.05, 0.2)], 8, plain(1.0, 0.6), at=(0.02, -1.22, up), mat="clay")
    p.lathe([(0.05, 0.0), (0.09, 0.05), (0.1, 0.13), (0.06, 0.2), (0.07, 0.23), (0.04, 0.22)], 8, plain(1.0, 0.3), at=(-0.2, -1.28, up), mat="clay")
    for side in (-1, 1):                                       # due remi di traverso alla prua
        p.tube([(side * 0.2, -1.62, 0.5), (side * -0.58, 0.1, 0.56)], 0.02, 5, plain(1.0, 0.8), mat="oak")
    p.done(1.0)

    p = Piece("feast_table", 0.5, atlas=True)                 # tavola lunga: piatti, corni, una brocca rovesciata
    for i, y in enumerate((-0.27, -0.09, 0.09, 0.27)):
        plank_box(p, (rng.uniform(-0.03, 0.03), y, 0.785), (2.7, 0.175, 0.065), (0.8, 0.35, 0.95, 0.5)[i], mat="old_oak" if i == 1 else "oak")
    for x in (-0.95, 0.95):
        for side in (-1, 1):
            p.tube([(x, side * 0.3, 0.0), (x, side * -0.12, 0.76)], 0.036, 4, plain(1.0, 0.4), mat="oak")
    plank_box(p, (0, 0, 0.36), (1.95, 0.05, 0.09), 0.3)
    for x, y, r in ((-0.85, -0.2, 0.13), (0.2, -0.2, 0.13), (0.85, 0.2, 0.13), (-0.25, 0.21, 0.13)):
        p.lathe([(r * 0.55, 0.0), (r, 0.045), (r * 0.93, 0.047), (r * 0.5, 0.014), (0.001, 0.012)], 10, plain(1.0, 0.6), at=(x, y, 0.82), mat="clay")
        bone(p, (x + 0.01, y, 0.856), 0.13, rng.uniform(0, 3), 0.0, 0.012)
    p.rock((0.0, 0.02, 0.88), (0.34, 0.24, 0.13), cuts=1, rough=0.1, square=0.3, mat="bark", tint=0.2)      # quello che era l'arrosto
    for k in range(4):
        bone(p, (-0.1 + k * 0.07, 0.03, 0.95), 0.2, QUARTER + 0.1 * k, 0.5, 0.011)
    cup(p, (-0.55, -0.04, 0.82))
    cup(p, (0.55, -0.1, 0.82))
    cup(p, (0.5, 0.17, 0.86), tipped=0.6)
    horn(p, (-0.5, 0.17, 0.82), 0.4)
    horn(p, (1.1, -0.12, 0.82), 2.5)
    p.lathe([(0.06, 0.0), (0.1, 0.06), (0.1, 0.15), (0.055, 0.22), (0.065, 0.26), (0.04, 0.25)], 8, plain(1.0, 0.5), mat="clay", matrix=place((-1.12, 0.12, 0.92), rz=0.7, rx=QUARTER))
    candle(p, -0.02, -0.21, 0.82, 0.05, 0.045, False)
    candle(p, 0.72, 0.02, 0.82, 0.08, 0.035, False)
    p.done()

    p = Piece("dead_fire", 0.5, atlas=True)                   # fuoco morto: hanno bruciato anche gli scudi
    scorch(p, 0.98)
    for i in range(9):
        a = i / 9 * TAU + rng.uniform(-0.1, 0.1)
        s = rng.uniform(0.17, 0.25)
        p.rock((math.cos(a) * 0.62, math.sin(a) * 0.58, s * 0.28), (s * 1.25, s, s * 0.85), cuts=1, rough=0.12, square=0.35, rot=a, mat="slag", tint=0.5, light=0.75, keep=SEEN + (BACK,))
    for a, l, z in ((0.3, 0.8, 0.09), (1.5, 0.75, 0.14), (2.5, 0.7, 0.1)):
        d = Vector((math.cos(a), math.sin(a), 0.0))
        p.tube([Vector((0, 0, z)) - d * l * 0.5 + Vector((0, 0, -0.03)), Vector((0, 0, z + 0.03)), Vector((0, 0, z)) + d * l * 0.5 + Vector((0, 0, -0.05))], [0.05, 0.045, 0.035], 5, plain(0.4, 0.2), mat="bark")
    round_shield(p, place((0.12, 0.1, 0.17), rz=0.6, ry=-0.95), 0.4, 0, {0, 1, 2, 10, 11}, 0.5)
    round_shield(p, place((-0.2, -0.05, 0.13), rz=2.4, ry=-0.6), 0.4, 1, {0, 1, 7, 8, 9, 11}, 0.4)
    p.done()

    for i, gone in enumerate(((), {2, 3, 4})):                # scudi per terra
        p = Piece("shield_down_%d" % i, 0.5, atlas=True)
        round_shield(p, place((0, 0, 0.03), rx=0.05, ry=0.09 if i else -0.06), 0.45, i, gone)
        p.done()

    p = Piece("sword_down", 0.5, atlas=True)
    sword(p, place((0, 0.45, 0.035), rx=-QUARTER + 0.02) @ Matrix.Rotation(0.0, 4, "Z"), 0.98)
    p.done()

    p = Piece("axe_down", 0.5, atlas=True)
    axe_flat(p, place(s=1.25))
    p.done()

    p = Piece("spear_stuck", 0.5, atlas=True)                 # piantata di sbieco: si vede da lontano
    spear(p, (0.34, 0.16, 1.72), (0.0, 0.0, -0.18), 0.02, tuft=False)
    p.done()

    p = Piece("spear_broken", 0.5, atlas=True)
    spear(p, (0.1, -0.55, 0.03), (-0.05, 0.45, 0.03), 0.02)
    p.tube([(-0.2, -0.75, 0.025), (0.32, -0.62, 0.03)], [0.019, 0.017], 5, plain(1.0, 0.4), mat="old_oak")
    p.done()

    p = Piece("torch_spent", 0.5, atlas=True)                 # la torcia caduta di mano, finita
    p.tube([(-0.28, -0.05, 0.02), (0.1, 0.02, 0.025)], [0.017, 0.021], 5, plain(1.0, 0.6), mat="old_oak")
    p.tube([(0.08, 0.015, 0.03), (0.16, 0.03, 0.035), (0.26, 0.05, 0.03)], [0.03, 0.042, 0.02], 6, plain(0.35, 0.2), mat="bark")
    scorch(p, 0.24, (0.12, 0.02), 16)
    p.done()

    p = Piece("sack_open", 0.5, atlas=True)                   # il sacco di chi rubava, con quello che ne è uscito
    p.rock((0, 0.05, 0.14), (0.42, 0.46, 0.34), cuts=2, rough=0.14, square=0.25, mat="linen", tint=0.3, keep=SEEN + (BACK,))
    p.lathe([(0.12, 0.0), (0.15, 0.08), (0.17, 0.12), (0.12, 0.09), (0.05, 0.03)], 9, plain(0.8, 0.3), mat="linen", matrix=place((0.06, -0.16, 0.12), rz=0.3, rx=QUARTER - 0.25), wobble=0.12)
    cup(p, (0.12, -0.36, 0.045), 1.2, 0.9)
    cup(p, (-0.16, -0.42, 0.0), 1.2)
    p.lathe([(0.1, 0.0), (0.125, 0.012), (0.1, 0.024)], 10, plain(1.0, 0.9), at=(0.3, -0.42, 0.0), mat="bronze")
    p.tube([(-0.02, -0.52, 0.012), (0.1, -0.6, 0.014), (0.2, -0.56, 0.014), (0.24, -0.66, 0.012), (0.36, -0.68, 0.012)], 0.012, 4, plain(1.0, 1.0), mat="bronze")
    p.done()

    p = Piece("tally", 0.5, atlas=True)                       # i giorni contati nella polvere, a mazzi di cinque
    for row in range(3):
        for k in range(3 if row < 2 else 2):
            x, y = -0.42 + k * 0.34, 0.36 - row * 0.36
            for i in range(4):
                p.block((x + i * 0.058, y, 0.006), (0.021, 0.24 + rng.uniform(-0.03, 0.03), 0.012), rot=rng.uniform(-0.06, 0.06), bevel=0, jitter=0.003, mat="bone", tint=0.8, light=0.9, keep=(UP,))
            if not (row == 2 and k == 1):
                p.block((x + 0.087, y, 0.012), (0.021, 0.32, 0.012), rot=-1.05, bevel=0, jitter=0.003, mat="bone", tint=0.8, light=0.9, keep=(UP,))
    p.done(shade=0)

    p = Piece("blow_ring", 0.5)                               # lastre alzate tutt'intorno a dove ha battuto il martello
    many = 11
    for i in range(many):
        a0, a1 = (i + 0.04) / many * TAU, (i + 0.93) / many * TAU
        r0, r1 = rng.uniform(0.86, 1.0), rng.uniform(1.3, 1.55)
        up = rng.uniform(0.16, 0.34)
        c = (a0 + a1) / 2
        outline = [(math.cos(a) * r, math.sin(a) * r) for a, r in ((a0, r0), (c, r0 * 0.95), (a1, r0), (a1, r1 * rng.uniform(0.9, 1.0)), (c, r1), (a0, r1 * rng.uniform(0.9, 1.0)))]
        p.flag(outline[::-1], up * 0.55, light=0.95, tint=rng.random(), rim=0.2, tilt=(math.cos(c) * up / 0.55, math.sin(c) * up / 0.55))
    for i in range(14):
        a, r = rng.uniform(0, TAU), rng.uniform(1.0, 1.75)
        s = rng.uniform(0.08, 0.2)
        p.rock((math.cos(a) * r, math.sin(a) * r, s * 0.25), (s * 1.3, s, s * 0.8), cuts=1, rough=0.14, square=0.35, rot=rng.uniform(0, 3), keep=SEEN + (BACK,))
    p.done(sharp=0.7, shade=0.9, reach=0.4)
