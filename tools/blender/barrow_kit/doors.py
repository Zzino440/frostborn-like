"""La porta fra due stanze: portale di massi con l'architrave intrecciato, due battenti di quercia ferrata, la sbarra."""
from .core import *


def braid(p, start, end, normal, amp, width, thick, turns, value, steps=6, phase=0.0, **kw):
    """Intreccio a due capi in rilievo fra due punti: agli incroci un capo passa sopra, l'altro sotto. Largo e a schiena d'asino: da
    12 metri un capo sottile a tre facce non si vedeva meglio, sfarfallava e costava il doppio."""
    start, end, normal = Vector(start), Vector(end), Vector(normal)
    along = end - start
    side = along.normalized().cross(normal)
    count = max(4, round(turns * steps))
    for k in (0, 1):
        path, lift = [], []
        for i in range(count + 1):
            t = i / count
            a = t * turns * TAU + phase + k * math.pi
            path.append(start + along * t + side * math.sin(a) * amp)
            lift.append(thick * (0.72 + 0.38 * math.cos(a)))
        p.ribbon(path, width, lift, normal, value, ridge=True, **kw)


def frame(name="door_frame", carved=True):
    p = Piece(name, 1.0)
    sill = 2.315                                 # sotto l'architrave si passa
    for side in (-1, 1):
        into = Vector((-side, 0, 0))             # la faccia verso il passaggio resta piana: ci battono i battenti
        # stipiti di massi posati uno sull'altro, mai uguali, su un piede più largo; il passaggio resta largo 2 m
        p.chunk((side * 1.42, 0.06, 0.15), (0.8, 1.12, 0.5), planes=8, bite=0.2, square=0.6, tint=0.35, light=0.9, ground=-0.04)
        z = 0.3
        for h in (0.82, 1.24) if side < 0 else (1.1, 0.5, 0.46):
            wide = rng.uniform(0.6, 0.7)
            p.chunk((side * (1.03 + wide / 2), 0.07 + rng.uniform(-0.03, 0.03), z + h / 2), (wide, rng.uniform(0.74, 0.84), h + 0.05), planes=8, bite=0.17, square=0.66, worn=0.08, tint=rng.uniform(0.45, 0.8),
                    flat=(into, FRONT), keep=SEEN)
            z += h
        if carved:
            p.block((side * 1.33, -0.35, 1.27), (0.42, 0.13, 1.64), tint=0.9, bevel=0.035, jitter=0.012, keep=SEEN, light=0.62)
            braid(p, (side * 1.33, -0.41, 0.5), (side * 1.33, -0.41, 2.04), FRONT, 0.105, 0.095, 0.06, 2.5, plain(1.0, 0.95), phase=0.4)
            for x in (-0.18, 0.18):
                p.ribbon([(side * 1.33 + x, -0.405, 0.47), (side * 1.33 + x, -0.405, 2.07)], 0.055, 0.045, FRONT, plain(1.0, 0.9), ridge=True)
    # architrave: un masso solo, più alto in mezzo, consumato ai capi
    over = 0.0
    before = len(p.bm.verts)
    p.chunk((0, 0.05, 2.66), (3.66, 0.9, 0.72), planes=10, bite=0.2, square=0.62, worn=0.1, tint=0.78, cut=over, flat=(FRONT,), ground=sill, cuts=(((-0.24, 0, 1), 1.02), ((0.3, 0, 1), 1.04)))
    p.bm.verts.ensure_lookup_table()
    p.block((0, -0.37, 2.62), (3.04, 0.14, 0.48), tint=0.9, bevel=0.04, jitter=0.014, keep=SEEN, light=0.62, cut=over)
    if carved:
        for side in (-1, 1):
            braid(p, (side * 0.32, -0.435, 2.62), (side * 1.45, -0.435, 2.62), FRONT, 0.115, 0.1, 0.06, 1.75, plain(1.0, 0.98), cut=over)
        for z in (2.42, 2.82):
            p.ribbon([(-1.48, -0.43, z), (1.48, -0.43, z)], 0.06, 0.05, FRONT, plain(1.0, 0.92), cut=over, ridge=True)
        disc = place((0, -0.43, 2.62), rx=math.radians(90))
        p.lathe([(0.31, 0.0), (0.29, 0.055), (0.24, 0.02), (0.001, 0.02)], 12, lambda c, n: (0.45 if math.hypot(c.x, c.z - 2.62) < 0.26 and c.y > -0.47 else 0.85, 0.9, 0.0), matrix=disc, cut=over)
        for k in (0, 1):                         # nodo chiuso a quattro lobi, due anelli allacciati
            knot, lift = [], []
            for i in range(25):
                a = i / 24 * TAU
                r = 0.135 + 0.065 * math.cos(4 * a + k * math.pi)
                knot.append((math.sin(a) * r, -0.45, 2.62 + math.cos(a) * r))
                lift.append(0.038 + 0.014 * math.sin(4 * a))
            p.ribbon(knot, 0.05, lift, FRONT, plain(1.0, 1.0), cut=over, ridge=True)
    # pietre che chiudono sopra e ai lati, contro il muro: una fila storta, qualcuna manca
    for x, y, z, s in ((-1.5, 0.2, 2.98, 0.6), (-0.86, 0.32, 3.08, 0.5), (0.98, 0.28, 3.04, 0.62), (1.6, 0.2, 2.94, 0.46), (0.3, 0.42, 3.12, 0.44)):
        p.chunk((x, y, z), (s * 1.15, s * 0.85, s * 0.62), planes=7, rot=rng.uniform(-0.4, 0.4), lean=(rng.uniform(-0.15, 0.15), rng.uniform(-0.2, 0.2)), cut=over, light=0.95)
    return p.done(sharp=0.75, shade=0.9, reach=0.45)


def scroll(p, start, direction, curl, size, value, y, out):
    """Ricciolo di ferro battuto: la bandella si apre e si arrotola."""
    path, widths = [], []
    a = direction
    x, z = start
    step_ = size * 0.56
    for i in range(8):
        t = i / 7
        path.append((x, y, z))
        widths.append(0.075 * (1 - 0.5 * t))
        x += math.cos(a) * step_
        z += math.sin(a) * step_
        a += curl * (0.16 + 0.97 * t)
        step_ *= 0.91
    p.ribbon(path, widths, 0.028, out, value, mat="iron", ridge=True)
    p.lathe([(0.045, 0.0), (0.001, 0.036)], 5, value, mat="iron",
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
                    p.lathe([(0.044, 0.016), (0.001, 0.058)], 4, plain(1.0, 1.0), mat="iron",
                            matrix=place((side * x, y, z), rx=math.radians(90)))
    # anello su una rosetta, verso il centro
    hub = Vector((side * 0.74, -0.06, 1.1))
    p.lathe([(0.15, 0.0), (0.13, 0.035), (0.06, 0.075), (0.001, 0.085)], 9, plain(1.0, 0.8), mat="bronze",
            matrix=place(hub, rx=math.radians(90)))
    ring = [(hub.x + math.sin(i / 10 * TAU) * 0.13, hub.y - 0.075 + 0.01 * (1 + math.cos(i / 10 * TAU)), hub.z - 0.1 + math.cos(i / 10 * TAU) * 0.13) for i in range(11)]
    p.tube(ring, 0.024, 4, plain(1.0, 1.0), mat="bronze", cap=False)
    # il ferro del cardine
    for z in (0.42, 1.78):
        p.lathe([(0.045, z - 0.09), (0.045, z + 0.09), (0.001, z + 0.1)], 6, plain(0.9, 0.6), mat="iron", at=(side * 0.0, -0.03, 0))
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
