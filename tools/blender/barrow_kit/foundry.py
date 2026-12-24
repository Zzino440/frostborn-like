"""Il tumulo del Fabbro (docs/dungeon.md → «La fonderia», «La sala del Fabbro»): la fornace a testa di bestia, le sponde e i ponti del
canale, gli attrezzi di chi ci lavorava, i forni a torre della sala. Il metallo fuso non sta qui: lo versa BarrowMelt nelle bocche, nei
canali e negli stampi lasciati vuoti."""
from .core import *
from .shell import crest, masonry

QUARTER = math.pi / 2
ALL = SEEN + (BACK,)


def furnace():
    """Origine al centro della faccia del muro, a terra: larga 4 m, il muso sporge 1,1 m sopra il canale, che lì sotto è vuoto."""
    p = Piece("forge_mouth")
    for side in (-1, 1):
        x0, x1 = sorted((side * 2.0, side * 1.46))
        masonry(p, x0, x1, y=0.02)
        # il piede scende nel canale: la fornace ci sta dentro coi gomiti
        p.rock((side * 1.42, -0.3, -0.42), (1.12, 0.86, 1.2), cuts=2, rough=0.05, square=0.8, keep=SEEN, tint=0.2)
        for z, w, d, h, x in ((0.3, 0.74, 1.02, 0.62, 1.3), (0.86, 0.64, 0.92, 0.54, 1.34), (1.36, 0.72, 1.0, 0.52, 1.3)):
            p.rock((side * x, -0.34, z), (w, d, h), cuts=2, rough=0.045, square=0.86, keep=SEEN, tint=rng.uniform(0.35, 0.7))
        # tempia e zigomo
        p.rock((side * 1.34, -0.2, 2.16), (0.62, 0.86, 1.12), cuts=2, rough=0.05, square=0.8, keep=SEEN, tint=0.55)
        p.block((0, 0, 0), (0.86, 0.5, 0.2), matrix=place((side * 0.74, -0.68, 2.14), ry=side * 0.2, rx=-0.45), bevel=0.05, jitter=0.02, keep=ALL, tint=0.75)
        # orbita buia, poi l'arcata che ci pende sopra: storta verso il naso, è quella che dà lo sguardo
        p.block((0, 0, 0), (0.84, 0.1, 0.5), matrix=place((side * 0.74, -0.36, 2.42), rx=-0.5), bevel=0, jitter=0, light=0.05, tint=0.1)
        p.rock((0, 0, 0), (1.16, 0.66, 0.34), cuts=2, rough=0.05, square=0.82, matrix=place((side * 0.8, -0.5, 2.8), ry=-side * 0.3, rx=-0.25), keep=ALL, tint=0.85)
        # corno: esce dalla tempia, si apre e torna avanti
        path = [Vector((side * 1.2, 0.1, 2.85)), Vector((side * 1.62, 0.12, 3.16)), Vector((side * 1.98, 0.02, 3.62)), Vector((side * 2.06, -0.2, 4.1)), Vector((side * 1.86, -0.5, 4.5))]
        p.tube(path, [0.33, 0.28, 0.21, 0.13, 0.02], 7, plain(1.0, 0.95))
        for k, r in ((1, 0.27), (2, 0.19)):                      # a metà tratto: attorno a un vertice del corno lo farebbero nero
            m = Matrix.Translation(path[k].lerp(path[k + 1], 0.5)) @ (path[k + 1] - path[k]).to_track_quat("Z", "Y").to_matrix().to_4x4()
            p.lathe([(r - 0.02, -0.06), (r + 0.03, -0.02), (r + 0.03, 0.02), (r - 0.02, 0.06)], 8, plain(0.9, 0.3), matrix=m)
        # zanne: due grandi ai lati, le altre in fila
        for x, h, w in ((0.84, 0.62, 0.26), (0.5, 0.36, 0.2), (0.18, 0.28, 0.17)):
            p.block((0, 0, 0), (w, 0.2, h), matrix=place((side * x, -0.9, 1.52 - h / 2), rx=math.pi), bevel=0.03, jitter=0.01, taper=(0.18, 0.35), keep=None, tint=1.0)
        p.block((0, 0, 0), (0.2, 0.18, 0.5), matrix=place((side * 0.86, -1.12, 0.42), rz=side * 0.2), bevel=0.03, jitter=0.012, taper=(0.2, 0.4), tint=1.0)
        # sponda della colata
        p.block((side * 0.76, -0.24, 0.06), (0.3, 1.96, 0.46), bevel=0.05, jitter=0.03, keep=ALL, tint=0.3, light=0.9)
    p.rock((0, -0.5, 1.78), (2.86, 1.16, 0.6), cuts=3, rough=0.03, square=0.86, keep=ALL, tint=0.8)          # labbro
    for side in (-1, 1):
        p.block((0, 0, 0), (0.26, 0.1, 0.16), matrix=place((side * 0.3, -1.06, 1.88), ry=side * 0.4, rx=-0.3), bevel=0.03, jitter=0, light=0.05, tint=0.1)
    p.rock((0, -0.62, 2.24), (0.5, 0.78, 0.62), cuts=2, rough=0.04, square=0.8, matrix=place((0, -0.62, 2.26), rx=-0.55), keep=ALL, tint=0.9)       # naso
    p.rock((0, -0.12, 3.04), (2.2, 0.92, 0.56), cuts=2, rough=0.05, square=0.8, keep=ALL, tint=0.6)            # fronte
    p.rock((0, 0.36, 3.6), (1.62, 1.1, 0.8), cuts=2, rough=0.05, square=0.88, keep=ALL, tint=0.4)              # canna
    p.rock((0, 0.42, 4.2), (1.34, 0.94, 0.62), cuts=2, rough=0.06, square=0.9, keep=ALL, tint=0.5)
    p.block((0, 0.42, 4.5), (0.84, 0.5, 0.06), bevel=0, jitter=0, light=0.0, tint=0.0)
    p.block((0, -0.24, -0.16), (1.4, 1.96, 0.22), bevel=0.03, jitter=0.02, keep=ALL, tint=0.2, light=0.7)      # letto della colata
    p.rock((0, -0.62, -0.5), (1.3, 0.9, 0.56), cuts=2, rough=0.06, square=0.7, keep=SEEN, tint=0.3)            # mensola
    crest(p, -2, 2, y=0.1, cols=10, stones=False)
    p.done()

    # ferri: due staffe sul labbro, una cinta sulla canna
    p = Piece("forge_straps", ground=False)
    for side in (-1, 1):
        p.block((side * 1.02, -0.5, 1.79), (0.15, 1.24, 0.7), bevel=0.02, jitter=0.004, tint=0.5, keep=ALL)
        for y, z in ((-1.13, 1.64), (-1.13, 1.96), (-0.8, 2.15), (-0.4, 2.15)):
            m = place((side * 1.02, y, z), rx=QUARTER if y < -1 else 0.0)
            p.lathe([(0.042, 0.0), (0.03, 0.03), (0.001, 0.04)], 5, plain(1.0, 1.0), matrix=m)
    p.block((0, 0.36, 3.74), (1.74, 1.2, 0.13), bevel=0.02, jitter=0.004, tint=0.4, keep=ALL)
    for x in (-0.6, -0.2, 0.2, 0.6):
        p.lathe([(0.04, 0.0), (0.03, 0.03), (0.001, 0.04)], 5, plain(1.0, 1.0), matrix=place((x, -0.24, 3.74), rx=QUARTER))
    p.done(shade=0.8, reach=0.3)


def banks():
    """Orli e ponti del canale. Le sponde guardano il canale (−Y) e stanno tutte dalla parte di terra."""
    for k in range(3):
        p = Piece(f"bank_{k}", 0.5, ground=False)
        x = -1.0
        while x < 0.98:
            w = rng.uniform(0.34, 0.66)
            if 1.0 - x - w < 0.3:
                w = 1.0 - x
            h = rng.uniform(0.13, 0.2)
            p.block((x + w / 2, 0.2 + rng.uniform(-0.02, 0.03), h / 2 - 0.15), (w - 0.015, 0.42, h + 0.3), bevel=0.045, jitter=0.022, tint=rng.uniform(0.1, 0.6), keep=ALL,
                    tilt=rng.uniform(-0.04, 0.04))
            x += w
        p.done(shade=0.8, reach=0.25)
    p = Piece("bank_post", 0.5)                      # cippo: chiude gli angoli e segna l'imbocco dei ponti
    p.rock((0, 0, 0.02), (0.62, 0.62, 0.5), cuts=1, rough=0.05, square=0.85, tint=0.3, keep=ALL)
    p.block((0, 0, 0.48), (0.44, 0.44, 0.56), bevel=0.05, jitter=0.02, taper=(0.82, 0.82), tint=0.7, keep=ALL)
    p.rock((0, 0, 0.82), (0.44, 0.44, 0.2), cuts=1, rough=0.05, square=0.6, tint=0.95, keep=ALL)
    p.done()
    p = Piece("bridge_grate", 0.5, ground=False)     # grata di ferro: quello che passa sotto si vede fra le sbarre
    for i in range(7):
        p.block((0, -0.86 + 1.72 * i / 6, -0.02), (1.98, 0.085, 0.09), bevel=0, jitter=0.004, tint=rng.uniform(0.3, 0.6), keep=SEEN)
    for x in (-0.95, -0.32, 0.32, 0.95):
        p.block((x, 0, 0.0), (0.13 if abs(x) > 0.9 else 0.07, 2.02, 0.11), bevel=0.012 if abs(x) > 0.9 else 0, jitter=0.003, tint=0.75, keep=SEEN)
    p.done(shade=0)


def tools():
    p = Piece("cast_bed", 0.5)                       # letto di sabbia nera con gli stampi: una spada e tre lingotti (li riempie BarrowMelt)
    for x0, x1, y in ((-1.3, 1.3, -0.72), (-1.3, 1.3, 0.72)):
        x = x0
        while x < x1 - 0.02:
            w = rng.uniform(0.4, 0.7)
            if x1 - x - w < 0.3:
                w = x1 - x
            p.block((x + w / 2, y, 0.13), (w - 0.012, 0.24, 0.34), bevel=0.04, jitter=0.018, tint=rng.uniform(0.2, 0.7), keep=ALL)
            x += w
    for side in (-1, 1):
        for y in (-0.31, 0.31):
            p.block((side * 1.2, y, 0.13), (0.24, 0.6, 0.33), bevel=0.04, jitter=0.018, tint=rng.uniform(0.2, 0.7), keep=ALL)
    p.grid([[Vector((-1.12 + 2.24 * i / 8, -0.62 + 1.24 * j / 5, 0.2 + rng.uniform(-0.012, 0.016))) for i in range(9)] for j in range(6)], plain(0.42, 0.2, 1.0))
    sand = plain(0.55, 0.3, 1.0)
    edge = [(-0.98, 0.3), (-0.74, 0.3), (-0.74, 0.17), (-0.62, 0.17), (-0.62, 0.27), (0.3, 0.25), (0.62, 0.36), (0.3, 0.47), (-0.62, 0.45), (-0.62, 0.55), (-0.74, 0.55), (-0.74, 0.42), (-0.98, 0.42), (-0.98, 0.3)]
    p.ribbon([(x, y, 0.2) for x, y in edge], 0.07, 0.045, UP, sand)
    for k in range(3):
        x = -0.72 + 0.62 * k
        p.ribbon([(x - 0.24, -0.4, 0.2), (x + 0.24, -0.4, 0.2), (x + 0.24, -0.1, 0.2), (x - 0.24, -0.1, 0.2), (x - 0.24, -0.4, 0.2)], 0.07, 0.045, UP, sand)
    p.done(shade=0.8, reach=0.3)

    # mantice: cavalletto e tavola di sotto fermi; pelle e tavola di sopra a parte, che respirano (origine alla tavola ferma)
    def leaf(z, grow_=1.0):
        out = [(0.0, 0.1), (0.35, 0.3), (0.8, 0.46), (1.2, 0.42), (1.42, 0.22)]
        pts = [(y, x * grow_) for y, x in out]
        ring_ = [Vector((x, y, z)) for y, x in pts] + [Vector((-x, y, z)) for y, x in reversed(pts)]
        return ring_
    p = Piece("bellows", 0.5, atlas=True)
    for y in (0.35, 1.2):
        for side in (-1, 1):
            p.block((side * 0.3, y, 0.2), (0.11, 0.11, 0.44), bevel=0.012, jitter=0.006, mat="oak", tint=0.4)
        p.block((0, y, 0.4), (0.82, 0.12, 0.1), bevel=0.012, jitter=0.006, mat="oak", tint=0.5)
    p.loft([leaf(0.44), leaf(0.5)], plain(0.9, 0.5), mat="oak")
    p.tube([(0, 0.06, 0.52), (0, -0.3, 0.46), (0, -0.62, 0.36)], [0.11, 0.07, 0.05], 7, plain(1.0, 0.6), mat="iron")
    p.done()
    p = Piece("bellows_lung", 0.5, atlas=True, ground=False)
    folds = []
    for k in range(7):
        z = 0.1 * k
        folds.append([Vector((v.x, v.y, z * (0.18 + 0.82 * v.y / 1.42))) for v in leaf(0, 0.98 if k % 2 == 0 else 0.86)])
    p.loft(folds, lambda c, n: (0.75, 0.4, 0.0), mat="bark")
    top = [Vector((v.x * 1.04, v.y * 1.02, 0.6 * (0.18 + 0.82 * v.y / 1.42) + 0.01)) for v in leaf(0)]
    lid = [v + UP * 0.06 for v in top]
    p.loft([top, lid], plain(1.0, 0.6), mat="oak")
    cap = [[lid[i], lid[9 - i]] for i in range(5)]
    p.grid([[row[1].lerp(row[0], t / 2) for t in range(3)] for row in cap], plain(1.0, 0.6), mat="oak", fit=(1.0, 1.0))
    p.tube([(0, 1.3, 0.62), (0, 1.62, 0.72), (0, 1.9, 0.74)], 0.035, 5, plain(1.0, 0.7), mat="iron")
    p.done(shade=0)

    p = Piece("ladle", 0.0, atlas=True, ground=False)     # siviera appesa sopra il canale: la catena si perde nel buio
    p.lathe([(0.001, 1.5), (0.26, 1.53), (0.4, 1.68), (0.44, 2.0), (0.48, 2.1), (0.44, 2.12), (0.38, 2.04), (0.36, 1.98)], 12, plain(1.0, 0.5), mat="iron", wobble=0.015)
    p.lathe([(0.43, 1.74), (0.47, 1.78), (0.47, 1.84), (0.44, 1.88)], 12, plain(1.0, 0.9), mat="iron")
    p.tube([(math.cos(a) * 0.47, 0, 2.04 + math.sin(a) * 0.62) for a in [math.pi * k / 8 for k in range(9)]], 0.032, 5, plain(1.0, 0.8), mat="iron")
    p.tube([(0.44, 0, 1.92), (0.9, 0, 1.98), (1.3, 0, 1.9)], [0.035, 0.03, 0.03], 5, plain(1.0, 0.7), mat="iron")
    for k in range(24):                                   # sei metri e mezzo: la cima resta sempre fuori dallo schermo
        m = Matrix.Translation((0, 0, 2.76 + 0.165 * k)) @ Matrix.Rotation(QUARTER if k % 2 else 0, 4, "Z")
        p.tube([m @ Vector((math.sin(q / 6 * TAU) * 0.055, 0, math.cos(q / 6 * TAU) * 0.11)) for q in range(7)], 0.02, 3, lambda c, n: (max(0.0, 1.0 - (c.z - 3.2) / 3.2), 0.8, 0.0), mat="iron", cap=False)
    p.done(shade=0)

    p = Piece("chain_hook", 0.0, atlas=True, ground=False)    # catena col gancio, davanti alla camera
    for k in range(28):
        m = Matrix.Translation((0, 0, 2.0 + 0.165 * k)) @ Matrix.Rotation(QUARTER if k % 2 else 0, 4, "Z")
        p.tube([m @ Vector((math.sin(q / 6 * TAU) * 0.055, 0, math.cos(q / 6 * TAU) * 0.11)) for q in range(7)], 0.022, 3, plain(0.8, 0.5), mat="iron", cap=False)
    p.tube([(0, 0, 1.94), (0, 0, 1.78), (0.13, 0, 1.66), (0.2, 0, 1.76), (0.17, 0, 1.86)], [0.035, 0.04, 0.045, 0.035, 0.01], 6, plain(1.0, 0.8), mat="iron")
    p.done(shade=0)

    # scorie: massi neri accatastati, la brace si vede solo dove non si toccano
    p = Piece("slag_heap", 0.5, atlas=True)
    heart = [[Vector((math.cos(a) * r * (1 + 0.1 * math.sin(a * 3)), math.sin(a) * r * 0.82, z)) for a in [k / 11 * TAU for k in range(11)]] for r, z in ((0.62, -0.03), (0.46, 0.13), (0.22, 0.27), (0.0, 0.31))]
    p.loft(heart, lambda c, n: (1.0, 0.4, 0.8 if math.hypot(c.x, c.y) < 0.5 else 0.1), mat="slag")
    for i in range(30):
        a, r = i * 2.39996, 0.92 * math.sqrt((i + 0.4) / 30)
        s = rng.uniform(0.28, 0.4) * (1.1 - 0.35 * r)
        p.rock((math.cos(a) * r, math.sin(a) * r * 0.84, max(0.02, 0.36 - r * 0.42)), (s * rng.uniform(1.0, 1.4), s, s * rng.uniform(0.7, 1.0)), cuts=0, rough=0.22, rot=rng.uniform(0, 3), mat="slag",
               tint=rng.random(), keep=ALL, flat=True)
    p.done(shade=1.0, reach=0.2)


def rivets(p, points):
    for q in points:
        p.lathe([(0.045, 0.0), (0.032, 0.03), (0.001, 0.042)], 5, plain(1.0, 1.0), mat="iron" if p.atlas else None, matrix=place(q, rx=QUARTER))


def hall():
    # forno a torre, al posto dei pilastri: la bocca guarda la camera, fra le quattro pietre della gola si vede ardere, in cima il fuoco esce
    p = Piece("pillar_forge")
    p.rock((0, 0, 0.09), (1.24, 1.24, 0.34), cuts=2, rough=0.05, square=0.86, tint=0.4, light=0.95)
    for side in (-1, 1):
        p.rock((side * 0.37, -0.03, 0.62), (0.38, 1.0, 0.8), cuts=2, rough=0.05, square=0.85, tint=0.55)
    p.rock((0, 0.3, 0.62), (0.5, 0.42, 0.8), cuts=1, rough=0.05, square=0.85, tint=0.3)
    p.rock((0, 0, 1.14), (1.02, 1.02, 0.34), cuts=2, rough=0.045, square=0.86, tint=0.75)
    for x in (-1, 1):
        for y in (-1, 1):
            p.rock((x * 0.29, y * 0.29, 1.68), (0.4, 0.4, 0.86), cuts=1, rough=0.05, square=0.84, rot=rng.uniform(-0.06, 0.06), tint=rng.uniform(0.3, 0.8))
    p.rock((0, 0, 2.2), (0.94, 0.94, 0.3), cuts=2, rough=0.05, square=0.85, tint=0.7)
    for k in range(6):
        a = k / 6 * TAU + 0.3
        p.rock((math.cos(a) * 0.29, math.sin(a) * 0.29, 2.44), (0.26, 0.36, 0.34 + 0.1 * (k % 2)), cuts=1, rough=0.08, square=0.7, rot=a, tint=rng.uniform(0.4, 0.9))
    p.done()
    p = Piece("pillar_hoops", ground=False)              # due cinte di ferro
    for z, w in ((1.14, 1.1), (2.2, 1.02)):
        p.block((0, 0, z), (w, w, 0.12), bevel=0.02, jitter=0.004, tint=0.5, keep=ALL)
        for x in (-0.36, 0.0, 0.36):
            rivets(p, [(x, -w / 2, z)])
    p.done(shade=0.8, reach=0.3)

    # una parete con la testa che versa: il beccuccio è la mascella
    p = Piece("forge_spout")
    masonry(p, -1, 1)
    p.rock((0, 0.0, 1.84), (1.16, 0.52, 1.0), cuts=2, rough=0.05, square=0.78, keep=SEEN, tint=0.6)
    p.rock((0, -0.32, 1.8), (0.78, 0.66, 0.34), cuts=2, rough=0.04, square=0.82, keep=ALL, tint=0.85)          # muso
    p.rock((0, -0.58, 1.95), (0.36, 0.3, 0.32), cuts=1, rough=0.04, square=0.76, keep=ALL, tint=0.95)
    for side in (-1, 1):
        p.rock((side * 0.46, -0.12, 1.46), (0.3, 0.5, 0.62), cuts=2, rough=0.05, square=0.8, keep=SEEN, tint=0.5)
        p.block((0, 0, 0), (0.42, 0.08, 0.27), matrix=place((side * 0.33, -0.26, 2.1), rx=-0.5), bevel=0, jitter=0, light=0.05, tint=0.1)
        p.rock((0, 0, 0), (0.62, 0.4, 0.2), cuts=2, rough=0.05, square=0.82, matrix=place((side * 0.36, -0.32, 2.31), ry=-side * 0.32, rx=-0.25), keep=ALL, tint=0.9)
        p.block((0, 0, 0), (0.14, 0.12, 0.36), matrix=place((side * 0.26, -0.55, 1.52), rx=math.pi), bevel=0.02, jitter=0.008, taper=(0.18, 0.35), tint=1.0)
        path = [Vector((side * 0.5, 0.05, 2.3)), Vector((side * 0.82, 0.02, 2.46)), Vector((side * 1.02, -0.12, 2.76)), Vector((side * 0.98, -0.36, 3.06))]
        p.tube(path, [0.19, 0.16, 0.1, 0.015], 6, plain(1.0, 0.95))
        p.block((side * 0.27, -0.2, 1.34), (0.13, 0.66, 0.28), bevel=0.03, jitter=0.012, keep=ALL, tint=0.4)
    p.block((0, -0.2, 1.2), (0.62, 0.66, 0.15), bevel=0.03, jitter=0.012, keep=ALL, tint=0.35)
    p.rock((0, -0.08, 0.98), (0.6, 0.5, 0.42), cuts=1, rough=0.06, square=0.7, keep=ALL, tint=0.3)
    crest(p, -1, 1, stones=False)
    p.done()

    # in fondo: un portale di pietra che resta e la porta di ghisa che scende nel pavimento quando il re è caduto
    p = Piece("forge_gate")
    for side in (-1, 1):
        p.rock((side * 0.93, 0.14, 1.05), (0.4, 0.8, 2.24), cuts=2, rough=0.04, square=0.88, keep=SEEN, tint=0.6)
        p.rock((side * 0.95, 0.06, 0.16), (0.5, 0.96, 0.44), cuts=1, rough=0.06, square=0.84, keep=SEEN, tint=0.35)
    p.rock((0, 0.08, 2.36), (2.24, 0.84, 0.52), cuts=3, rough=0.035, square=0.9, keep=ALL, tint=0.85)
    crest(p, -1, 1, y=0.1)
    p.done()
    p = Piece("forge_door", atlas=True, ground=False)
    p.block((0, 0.1, 1.06), (1.62, 0.18, 2.14), bevel=0.02, jitter=0.004, mat="iron", tint=0.35, keep=ALL)
    for z in (0.14, 0.94, 2.0):
        p.block((0, -0.02, z), (1.6, 0.1, 0.17), bevel=0.02, jitter=0.004, mat="iron", tint=0.7, keep=ALL)
    for side in (-1, 1):
        p.block((side * 0.71, -0.01, 1.06), (0.16, 0.09, 2.1), bevel=0.02, jitter=0.004, mat="iron", tint=0.6, keep=ALL)
        rivets(p, [(side * 0.71, -0.06, z) for z in (0.36, 0.62, 1.2, 1.46, 1.74)] + [(side * 0.4, -0.075, z) for z in (0.14, 0.94, 2.0)] + [(0.0, -0.075, 0.14)])
    for k in range(5):                                    # sfiati: dietro arde
        p.block((-0.44 + 0.22 * k, 0.012, 0.54), (0.1, 0.02, 0.52), bevel=0, jitter=0, mat="slag", tint=0.6, earth=1.0, keep=(FRONT,))
    p.block((0, -0.03, 1.68), (0.66, 0.16, 0.27), bevel=0.035, jitter=0.004, mat="iron", tint=1.0, keep=ALL)       # il maglio in rilievo
    p.block((0, -0.02, 1.3), (0.13, 0.12, 0.56), bevel=0.025, jitter=0.003, mat="iron", tint=0.95, keep=ALL)
    p.done(shade=0.9, reach=0.2)

    # maglio da gigante, a testa in giù e col manico inclinato: due si incrociano dietro la testa del re
    p = Piece("great_hammer", atlas=True)
    m = place((0, 0, 0.15), ry=0.4)
    p.block((0, 0, 0), (0.98, 0.5, 0.52), matrix=m @ place((0, 0, 0.28)), bevel=0.07, jitter=0.012, mat="iron", tint=0.5, keep=None)
    for x in (-0.43, 0.43):
        p.block((0, 0, 0), (0.17, 0.57, 0.59), matrix=m @ place((x, 0, 0.28)), bevel=0.05, jitter=0.008, mat="iron", tint=0.85, keep=None)
    p.block((0, 0, 0), (0.3, 0.55, 0.62), matrix=m @ place((0, 0, 0.29)), bevel=0.04, jitter=0.006, mat="bronze", tint=0.7, keep=None)
    p.tube([(0, 0, 0.5), (0.012, 0, 1.2), (-0.01, 0, 2.0), (0, 0, 2.86)], [0.085, 0.078, 0.076, 0.088], 7, plain(1.0, 0.5), mat="oak", matrix=m)
    for k in range(6):                                    # cuoio attorno alla presa
        p.lathe([(0.082, -0.05), (0.1, -0.03), (0.1, 0.03), (0.082, 0.05)], 7, plain(1.0, 0.3 + 0.1 * (k % 2)), mat="bark", matrix=m @ place((0, 0, 1.96 + 0.13 * k)))
    p.lathe([(0.07, -0.06), (0.125, -0.03), (0.125, 0.04), (0.06, 0.09), (0.001, 0.1)], 8, plain(1.0, 0.9), mat="iron", matrix=m @ place((0, 0, 2.86)))
    p.done(shade=0.45, reach=0.25)


def build():
    furnace()
    banks()
    tools()
    hall()
