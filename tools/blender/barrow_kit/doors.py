"""La porta fra due stanze: portale di massi con l'architrave intrecciato, due battenti di quercia ferrata, la sbarra."""
from .core import *


def braid(p, start, end, normal, amp, width, thick, turns, value, steps=9, phase=0.0, **kw):
    """Intreccio a due capi in rilievo fra due punti: agli incroci un capo passa sopra, l'altro sotto."""
    start, end, normal = Vector(start), Vector(end), Vector(normal)
    along = end - start
    side = along.normalized().cross(normal)
    count = int(turns * steps * 2)
    for k in (0, 1):
        path, lift = [], []
        for i in range(count + 1):
            t = i / count
            a = t * turns * TAU + phase + k * math.pi
            path.append(start + along * t + side * math.sin(a) * amp)
            lift.append(thick * (0.72 + 0.38 * math.cos(a)))
        p.ribbon(path, width, lift, normal, value, **kw)


def frame(name="door_frame", carved=True):
    p = Piece(name, 1.0)
    for side in (-1, 1):
        # due massi per stipite, su un piede più largo: mai uguali, il passaggio resta largo 2 m
        split = 1.02 if side < 0 else 1.26
        p.rock((side * 1.39, 0.08, 0.17), (0.74, 1.08, 0.42), cuts=2, rough=0.05, square=0.86, tint=0.35, light=0.9)
        p.rock((side * 1.35, 0.06, split / 2 + 0.15), (0.63, 0.86, split + 0.06), cuts=2, rough=0.045, square=0.9, tint=0.72)
        p.rock((side * 1.345, 0.07, (split + 2.34) / 2 + 0.08), (0.62, 0.82, 2.3 - split + 0.02), cuts=2, rough=0.045, square=0.9, tint=0.55)
        if carved:
            p.block((side * 1.33, -0.365, 1.27), (0.4, 0.12, 1.62), tint=0.9, bevel=0.035, jitter=0.008, keep=SEEN, light=0.75)
            braid(p, (side * 1.33, -0.42, 0.52), (side * 1.33, -0.42, 2.02), FRONT, 0.095, 0.085, 0.05, 2.5, plain(1.0, 0.95))
            for x in (-0.17, 0.17):
                p.ribbon([(side * 1.33 + x, -0.42, 0.47), (side * 1.33 + x, -0.42, 2.07)], 0.045, 0.035, FRONT, plain(1.0, 0.9))
    # architrave: un masso solo, più alto in mezzo
    over = 0.0
    before = len(p.bm.verts)
    p.rock((0, 0.05, 2.64), (3.62, 0.88, 0.66), cuts=4, rough=0.028, square=0.93, tint=0.78, cut=over)
    p.bm.verts.ensure_lookup_table()
    for v in list(p.bm.verts)[before:]:
        if v.co.z > 2.6:
            v.co.z += 0.2 * max(0.0, 1 - abs(v.co.x) / 1.5)
        v.co.z = max(v.co.z, 2.315)
    p.block((0, -0.37, 2.62), (3.1, 0.14, 0.46), tint=0.9, bevel=0.04, jitter=0.008, keep=SEEN, light=0.75, cut=over)
    if carved:
        for side in (-1, 1):
            braid(p, (side * 0.3, -0.435, 2.62), (side * 1.48, -0.435, 2.62), FRONT, 0.115, 0.095, 0.055, 2.0, plain(1.0, 0.98), cut=over)
        for z in (2.42, 2.82):
            p.ribbon([(-1.52, -0.435, z), (0, -0.435, z), (1.52, -0.435, z)], 0.05, 0.04, FRONT, plain(1.0, 0.92), cut=over)
        p.lathe([(0.3, 0.0), (0.29, 0.05), (0.24, 0.06)], 16, plain(0.75, 0.9), matrix=place((0, -0.43, 2.64), rx=math.radians(90)), cut=over)
        p.lathe([(0.24, 0.02), (0.001, 0.02)], 16, plain(0.4, 0.9), matrix=place((0, -0.43, 2.64), rx=math.radians(90)), cut=over)
        for k in (0, 1):                         # nodo chiuso a quattro lobi, due anelli allacciati
            knot, lift = [], []
            for i in range(25):
                a = i / 24 * TAU
                r = 0.125 + 0.06 * math.cos(4 * a + k * math.pi)
                knot.append((math.sin(a) * r, -0.45, 2.64 + math.cos(a) * r))
                lift.append(0.034 + 0.014 * math.sin(4 * a))
            p.ribbon(knot, 0.042, lift, FRONT, plain(1.0, 1.0), cut=over)
        p.lathe([(0.045, 0.0), (0.035, 0.04), (0.001, 0.05)], 8, plain(1.0, 1.0), matrix=place((0, -0.45, 2.64), rx=math.radians(90)), cut=over)
    # pietre che chiudono sopra e ai lati, contro il muro
    for x, y, z, s in ((-1.52, 0.18, 2.98, 0.52), (-0.98, 0.3, 3.06, 0.42), (1.02, 0.26, 3.04, 0.5), (1.55, 0.2, 2.96, 0.44), (0.42, 0.42, 3.1, 0.36), (-0.4, 0.44, 3.08, 0.4)):
        p.rock((x, y, z), (s, s * 0.85, s * 0.6), cuts=1, rough=0.1, rot=rng.uniform(0, 3), cut=over, light=0.9)
    return p.done(shade=0.9, reach=0.45)


def scroll(p, start, direction, curl, size, value, y, out):
    """Ricciolo di ferro battuto: la bandella si apre e si arrotola."""
    path, widths = [], []
    a = direction
    x, z = start
    step_ = size * 0.36
    for i in range(12):
        t = i / 11
        path.append((x, y, z))
        widths.append(0.075 * (1 - 0.5 * t))
        x += math.cos(a) * step_
        z += math.sin(a) * step_
        a += curl * (0.1 + 0.62 * t)
        step_ *= 0.94
    p.ribbon(path, widths, 0.022, out, value, mat="iron")
    p.lathe([(0.042, 0.0), (0.03, 0.03), (0.001, 0.036)], 6, value, mat="iron",
            matrix=place(path[-1], rx=math.radians(90 if out.y < 0 else -90)))


def leaf(name, side):
    """Battente: cardine nell'origine, si stende verso x = `side`. Ferri davanti e dietro."""
    p = Piece(name, 1.0, atlas=True)
    n = 4
    w = 0.99 / n
    for i in range(n):
        x = side * (0.005 + w * (i + 0.5))
        top = 2.27 - rng.uniform(0.0, 0.03)
        p.block((x, rng.uniform(-0.008, 0.008), top / 2 + 0.012), (w - 0.008, 0.1, top - 0.02), bevel=0.018, jitter=0.004, mat="oak",
                grain=2, tint=rng.uniform(0.25, 0.95), light=1.0)
    lit = plain(1.0, 0.85)
    for face, detail in ((FRONT, True), (BACK, False)):
        y = face.y * 0.05
        for z in (0.42, 1.78):
            # bandella che si assottiglia, con due riccioli all'inizio e la coda a giglio
            p.ribbon([(side * 0.01, y, z), (side * 0.3, y, z), (side * 0.6, y, z), (side * 0.9, y, z)], [0.15, 0.125, 0.105, 0.085], 0.026,
                     face * 1.0, lit, mat="iron")
            if detail:
                for up in (-1, 1):
                    scroll(p, (side * 0.16, z + up * 0.04), math.radians(90 - side * 62) if up > 0 else math.radians(-90 + side * 62),
                           -side * up * -0.62, 0.17, lit, y, face)
        p.ribbon([(side * 0.02, y, 1.1), (side * 0.985, y, 1.1)], 0.1, 0.024, face, lit, mat="iron")
        # bordo ferrato dove i battenti si toccano, piede e testa
        p.ribbon([(side * 0.945, y, 0.02), (side * 0.945, y, 2.26)], 0.085, 0.02, face, lit, mat="iron")
        p.ribbon([(side * 0.01, y, 0.075), (side * 0.985, y, 0.075)], 0.13, 0.02, face, plain(0.9, 0.3), mat="iron")
        p.ribbon([(side * 0.01, y, 2.2), (side * 0.985, y, 2.2)], 0.09, 0.02, face, lit, mat="iron")
        if detail:                                # chiodi a testa larga
            for z in (0.075, 0.42, 1.1, 1.78, 2.2):
                for x in (0.13, 0.38, 0.62, 0.945):
                    p.lathe([(0.034, 0.018), (0.026, 0.045), (0.001, 0.056)], 5, plain(1.0, 1.0), mat="iron",
                            matrix=place((side * x, y, z), rx=math.radians(90)))
    # anello su una rosetta, verso il centro
    hub = Vector((side * 0.74, -0.06, 1.1))
    p.lathe([(0.15, 0.0), (0.14, 0.03), (0.09, 0.045), (0.06, 0.075), (0.001, 0.085)], 10, plain(1.0, 0.8), mat="bronze",
            matrix=place(hub, rx=math.radians(90)))
    ring = [(hub.x + math.sin(i / 12 * TAU) * 0.125, hub.y - 0.075 - 0.02 * (1 + math.cos(i / 12 * TAU)) * -0.5, hub.z - 0.1 + math.cos(i / 12 * TAU) * 0.125) for i in range(13)]
    p.tube(ring, 0.02, 5, plain(1.0, 1.0), mat="bronze", cap=False)
    # il ferro del cardine
    for z in (0.42, 1.78):
        p.lathe([(0.045, z - 0.09), (0.045, z + 0.09), (0.001, z + 0.1)], 7, plain(0.9, 0.6), mat="iron", at=(side * 0.0, -0.03, 0))
    return p.done(shade=0.7, reach=0.12)       # le tavole hanno solo gli spigoli: un'ombra larga le annerirebbe tutte


def build():
    frame()
    leaf("door_left", 1)
    leaf("door_right", -1)
    p = Piece("door_bar", 1.0, atlas=True, ground=False)
    p.block((0, 0, 0), (1.9, 0.13, 0.17), bevel=0.03, jitter=0.008, mat="old_oak", tint=0.55)
    for x in (-0.82, -0.28, 0.28, 0.82):
        p.block((x, 0, 0), (0.09, 0.16, 0.2), bevel=0.015, jitter=0.002, mat="iron", tint=0.9)
        p.lathe([(0.03, 0.0), (0.022, 0.025), (0.001, 0.033)], 5, plain(1.0, 1.0), mat="iron", matrix=place((x, -0.08, 0), rx=math.radians(90)))
    p.done()
