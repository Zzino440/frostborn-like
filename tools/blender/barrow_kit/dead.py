"""I morti delle scene (docs/dungeon.md → «Le scene»): scheletri in posa, coi gomiti e le ginocchia dove li mette il corpo.
Una posa è fatta di tre matrici (bacino, petto, testa: Z verso la testa, −Y il davanti) e di dove stanno polsi e caviglie."""
from .core import *
from .props import QUARTER, antler, coffin, skull, spike, sword

ARM, FORE, THIGH, SHIN = 0.31, 0.27, 0.45, 0.42
DOWN = Vector((0, 0, -1))
HALF = math.pi


# --- ossa --------------------------------------------------------------------------------------------------------------------

def joint(a, c, l1, l2, pole):
    """Gomito o ginocchio fra `a` e `c`, verso `pole`; se `c` è troppo lontano ci si ferma dove si arriva."""
    a, d, pole = Vector(a), Vector(c) - Vector(a), Vector(pole)
    far = max(min(d.length, (l1 + l2) * 0.995), abs(l1 - l2) + 0.02)
    d.normalize()
    x = (l1 * l1 - l2 * l2 + far * far) / (2 * far)
    side = (pole - d * pole.dot(d)).normalized()
    return a + d * x + side * math.sqrt(max(l1 * l1 - x * x, 0.0)), a + d * far


def shaft(p, a, b, r, light=1.0):
    """Osso lungo: canna sottile appena curva, capi grossi."""
    a, b = Vector(a), Vector(b)
    d = b - a
    bow = d.cross(rand_dir()).normalized() * d.length * 0.025
    p.tube([a + d * t + bow * math.sin(math.pi * t) for t in (0.0, 0.08, 0.2, 0.8, 0.92, 1.0)], [r * k for k in (1.15, 1.6, 0.98, 0.92, 1.55, 1.1)], 5,
           plain(light, rng.uniform(0.45, 1.0)), mat="bone")


def cage(p, m, gone=(), light=1.0):
    """Gabbia toracica: cinque coste per lato, sterno, clavicole, scapole. `gone` = (costa, lato) spezzate."""
    for i, (w, d, z, drop, end) in enumerate(((0.09, 0.08, 0.16, 0.03, 1.0), (0.13, 0.105, 0.1, 0.055, 1.0), (0.155, 0.12, 0.035, 0.08, 1.0), (0.16, 0.12, -0.035, 0.09, 0.93), (0.14, 0.105, -0.1, 0.08, 0.7))):
        for side in (-1, 1):
            reach = 0.45 if (i, side) in gone else end
            path = []
            for k in range(6):
                q = k / 5 * reach
                a = math.radians(90 - 170 * q)
                path.append(m @ Vector((side * w * math.cos(a), d * math.sin(a), z - drop * q ** 1.3)))
            p.tube(path, [0.012, 0.015, 0.0155, 0.015, 0.014, 0.012], 3, plain(light, rng.uniform(0.6, 1.0)), mat="bone")
    p.block((0, 0, 0), (0.045, 0.02, 0.2), matrix=m @ place((0, -0.112, 0.04), rx=-0.12), bevel=0, jitter=0.004, mat="bone", tint=0.7, light=light)
    for side in (-1, 1):
        p.tube([m @ Vector((side * 0.02, -0.085, 0.165)), m @ Vector((side * 0.1, -0.075, 0.185)), m @ Vector((side * 0.18, 0.0, 0.17))], [0.013, 0.011, 0.014], 3, plain(light, 0.8), mat="bone")
        p.grid([[m @ Vector((side * 0.075, 0.115, 0.14)), m @ Vector((side * 0.19, 0.045, 0.165))], [m @ Vector((side * 0.095, 0.125, -0.01)), m @ Vector((side * 0.12, 0.112, 0.0))]], plain(light, 0.7), mat="bone", both=True, fit=(0.4, 0.4))


def hips(p, m, light=1.0):
    """Bacino: osso sacro, ali larghe, l'arco sotto."""
    p.block((0, 0, 0), (0.09, 0.045, 0.12), matrix=m @ place((0, 0.06, 0.0), rx=0.2), bevel=0, jitter=0.006, taper=(1.3, 1.0), mat="bone", tint=0.6, light=light)
    for side in (-1, 1):
        p.grid([[m @ Vector((side * x, y, z)) for x, y, z in row] for row in (((0.03, 0.065, 0.05), (0.09, 0.06, 0.115), (0.155, 0.0, 0.105), (0.16, -0.06, 0.05)),
                ((0.03, 0.055, -0.03), (0.06, 0.035, 0.0), (0.09, 0.0, -0.015), (0.105, -0.035, -0.03)))], plain(light, 0.85), mat="bone", both=True, fit=(0.7, 0.4))
        p.tube([m @ Vector((side * 0.1, -0.01, -0.05)), m @ Vector((side * 0.075, 0.02, -0.12)), m @ Vector((side * 0.035, -0.04, -0.1)), m @ Vector((0, -0.075, -0.055))], [0.03, 0.02, 0.015, 0.018], 4, plain(light, 0.7), mat="bone")


def spine(p, low, high, chest, light=1.0):
    """Dal bacino al collo, dietro la gabbia: vertebre che si contano."""
    pins = [low @ Vector((0, 0.06, 0.05)), chest @ Vector((0, 0.095, -0.13)), chest @ Vector((0, 0.12, 0.02)), chest @ Vector((0, 0.09, 0.17)), high @ Vector((0, 0.03, 0.03))]
    path = []
    for i in range(4):
        many = 3 if i in (1, 2) else 4
        for k in range(many):
            t = k / many
            q = [pins[max(i - 1, 0)], pins[i], pins[i + 1], pins[min(i + 2, 4)]]
            path.append(0.5 * (2 * q[1] + (q[2] - q[0]) * t + (2 * q[0] - 5 * q[1] + 4 * q[2] - q[3]) * t * t + (3 * q[1] - q[0] - 3 * q[2] + q[3]) * t ** 3))
    path.append(pins[-1])
    p.tube(path, [0.021 if k % 2 else 0.029 for k in range(len(path))], 5, plain(light, 0.75), mat="bone")


def hand(p, at, way, palm, curl=0.35, light=1.0):
    """Mano: `way` = verso delle dita, `palm` = da che parte guarda il palmo."""
    at, way, palm = Vector(at), Vector(way).normalized(), Vector(palm)
    palm = (palm - way * palm.dot(way)).normalized()
    across = way.cross(palm)
    frame = Matrix((across, -palm, way)).transposed().to_4x4()
    p.block((0, 0, 0), (0.075, 0.02, 0.085), matrix=Matrix.Translation(at + way * 0.045) @ frame, bevel=0, jitter=0.004, taper=(1.15, 0.9), mat="bone", tint=0.6, light=light)
    for i in range(5):
        thumb = i == 4
        base = at + (way * 0.03 + across * 0.04 if thumb else way * 0.085 + across * (i - 1.5) * 0.022)
        d = (way * 0.75 + across * 0.7).normalized() if thumb else (way + across * (i - 1.5) * 0.14).normalized()
        long = 0.036 if thumb else (0.036, 0.043, 0.042, 0.033)[i]
        c = curl * rng.uniform(0.7, 1.3)
        mid = base + (d * math.cos(c) + palm * math.sin(c)) * long
        p.tube([base, mid, mid + (d * math.cos(c * 2.2) + palm * math.sin(c * 2.2)) * long], [0.011, 0.0095, 0.006], 3, plain(light, rng.uniform(0.5, 1.0)), mat="bone")


def boot(p, knee, ankle, toe, up=UP, light=1.0):
    """Stivale floscio sull'osso: gambale largo, piede verso `toe`, collo del piede verso `up`."""
    knee, ankle, toe = Vector(knee), Vector(ankle), Vector(toe).normalized()
    leg = (knee - ankle).normalized()
    top = ankle + leg * 0.21
    p.tube([top + leg * 0.015, top, ankle + leg * 0.09, ankle + leg * 0.01], [0.064, 0.074, 0.052, 0.05], 6, plain(light, rng.uniform(0.3, 0.8)), mat="bark")
    sole = Vector(up) - toe * Vector(up).dot(toe)
    sole.normalize()
    side = toe.cross(sole)
    rings = []
    for d, w, h, z in ((-0.065, 0.03, 0.03, 0.0), (-0.045, 0.042, 0.048, 0.01), (0.04, 0.045, 0.045, 0.0), (0.12, 0.052, 0.034, -0.012), (0.175, 0.04, 0.022, -0.02), (0.195, 0.015, 0.012, -0.022)):
        rings.append([ankle + toe * d + sole * (z - 0.012 + math.sin(k / 6 * TAU) * h) + side * math.cos(k / 6 * TAU) * w for k in range(6)])
    p.loft(rings, plain(light, 0.5), mat="bark")


def dead(p, low, chest, high, arms=(None, None), legs=(None, None), base=None, gone=(), light=1.0, head=0.98):
    """Uno scheletro. `arms` = per lato (−1 la sua destra, che sta a −X, poi +1): polso, verso del gomito, verso delle dita, palmo, dita chiuse;
    `legs` = caviglia, verso del ginocchio, verso della punta, collo del piede. None = quella parte non c'è; `base` muove la posa intera."""
    base = base or Matrix()
    turn = base.to_3x3()
    chest = base @ chest
    if low:
        low = base @ low
        hips(p, low, light)
        spine(p, low, base @ high, chest, light)
    cage(p, chest, gone, light)
    if head:
        skull(p, None, tint=0.9, matrix=base @ high @ place((0, 0.02, 0.02), s=head), light=light)
    for side, arm in zip((-1, 1), arms):
        if arm is None:
            continue
        wrist, pole, way, palm, curl = arm
        root = chest @ Vector((side * 0.19, 0.03, 0.155))
        elbow, wrist = joint(root, base @ Vector(wrist), ARM, FORE, turn @ Vector(pole))
        shaft(p, root, elbow, 0.0185, light)
        shaft(p, elbow, wrist, 0.0165, light)
        hand(p, wrist, turn @ Vector(way), turn @ Vector(palm), curl, light)
    if low:
        walk(p, low, legs, base, light)


def walk(p, low, legs, base=None, light=1.0):
    """Le gambe da un bacino già al suo posto, con gli stivali."""
    base = base or Matrix()
    turn = base.to_3x3()
    for side, leg in zip((-1, 1), legs):
        if leg is None:
            continue
        ankle, pole, toe, up = leg if len(leg) == 4 else (*leg, UP)
        root = low @ Vector((side * 0.1, -0.015, -0.04))
        knee, ankle = joint(root, base @ Vector(ankle), THIGH, SHIN, turn @ Vector(pole))
        shaft(p, root, knee, 0.024, light)
        shaft(p, knee, ankle, 0.02, light)
        boot(p, knee, ankle, turn @ Vector(toe), turn @ Vector(up), light)


def cloak(p, at, size, turn=0.0, mat="fur", tint=0.4, light=0.8, over=None):
    """Mantello steso sotto (o sopra: `over(x, y)` = quanto è alto lì) il corpo: orlo sbrindellato."""
    m = place(at, rz=turn)
    rows = []
    for j in range(6):
        t = j / 5
        wide = size[0] * (0.62 + 0.38 * math.sin(t * 2.2)) * rng.uniform(0.82, 1.08)
        slip = size[0] * rng.uniform(-0.07, 0.07)
        rows.append([])
        for i in range(5):
            x, y = (i / 4 - 0.5) * wide + slip, (0.5 - t) * size[1] + (rng.uniform(-0.09, 0.09) if j in (0, 5) else 0.0)
            q = m @ Vector((x, y, 0))
            edge = i in (0, 4) or j in (0, 5)
            q.z = (over(q.x, q.y) if over else 0.0) + (0.006 if edge else 0.022 + 0.012 * lump(q, 3.0, 4.0))
            rows[-1].append(q)
    p.grid(rows, plain(light, tint), mat=mat, flip=True, plan=(size[0] * 1.3, size[1] * 1.3))


# --- pose --------------------------------------------------------------------------------------------------------------------

def prone(p, **kw):
    """A faccia in giù, la testa a nord: un braccio teso in avanti, l'altro sotto, un ginocchio tirato su."""
    dead(p, place((0.02, -0.4, 0.115), rz=HALF - 0.08, rx=QUARTER), place((0.0, 0.02, 0.135), rz=HALF + 0.06, rx=QUARTER - 0.05), place((0.05, 0.3, 0.13), rz=HALF + 0.5, rx=QUARTER - 0.35),
         (((0.3, 0.74, 0.03), (1, 0.1, 0.4), (0.15, 1, 0), DOWN, 0.55), ((-0.44, 0.3, 0.03), (-1, -0.6, 0.2), (0.35, 1, 0), DOWN, 0.4)),
         (((0.17, -1.2, 0.07), (0.6, 0, 0.5), (0.35, -1, -0.1)), ((-0.33, -0.95, 0.06), (-1, 0.5, 0.05), (-0.75, -0.7, 0))), **kw)


def seated(p, **kw):
    """Seduto contro qualcosa (y = 0), testa caduta sul petto, una gamba tesa e una piegata, una mano aperta per terra."""
    dead(p, place((0, -0.19, 0.13), rx=-0.45), place((0.03, -0.16, 0.5), rx=0.02, ry=0.1), place((0.07, -0.2, 0.735), rx=0.62, ry=0.28, rz=0.12),
         (((-0.4, -0.36, 0.04), (-0.8, 0.5, 0.1), (-0.4, -1, 0), UP, 0.7), ((0.26, -0.5, 0.34), (1, 0.2, 0.0), (-0.3, -1, -0.5), DOWN, 0.5)),
         (((-0.24, -0.98, 0.07), (-0.3, 0, 1), (-0.45, -0.3, 1)), ((0.2, -0.62, 0.07), (0.25, 0, 1), (0.25, -1, 0.05))), **kw)


FOLDED = (((-0.05, -0.12, 0.29), (-1, 0, 0.1), (0.9, -0.35, 0), DOWN, 0.35), ((0.06, -0.2, 0.3), (1, 0, 0.1), (-0.9, 0.25, 0), DOWN, 0.35))
STRAIGHT = (((-0.1, -1.29, 0.08), (0, 0, 1), (-0.25, -0.25, 1)), ((0.1, -1.29, 0.08), (0, 0, 1), (0.25, -0.25, 1)))


def supine(p, arms=FOLDED, legs=STRAIGHT, **kw):
    """Sul dorso, la testa a nord; di suo composto, con le mani giunte sul petto."""
    dead(p, place((0, -0.42, 0.1), rx=-QUARTER), place((0, 0.0, 0.13), rx=-QUARTER + 0.06), place((0, 0.27, 0.15), rx=-QUARTER + 0.25, ry=0.12), arms, legs, **kw)


def kneeling(p, grip=0.93, **kw):
    """In ginocchio seduto sui talloni, la testa china, le mani una sull'altra in cima a quello che tiene piantato davanti (y = −0,42)."""
    dead(p, place((0, 0.1, 0.35), rx=0.05), place((0, 0.0, 0.74), rx=0.28), place((0, -0.1, 0.96), rx=0.8),
         (((-0.055, -0.36, grip - 0.02), (-1, 0.25, -0.6), (0.5, -0.8, -0.35), DOWN, 0.95), ((0.055, -0.36, grip + 0.03), (1, 0.25, -0.6), (-0.5, -0.8, -0.35), DOWN, 0.95)),
         (((-0.13, 0.16, 0.08), (-0.3, -1, -0.1), (0, 1, -0.1), DOWN), ((0.13, 0.16, 0.08), (0.3, -1, -0.1), (0, 1, -0.1), DOWN)), **kw)


def huddled(p, **kw):
    """Seduto per terra che si stringe le ginocchia, la fronte sulle braccia."""
    dead(p, place((0, 0.12, 0.12), rx=-0.15), place((0, 0.02, 0.48), rx=0.5), place((0, -0.13, 0.67), rx=1.05, rz=0.15),
         (((-0.05, -0.4, 0.3), (-1, 0.1, -0.2), (1, -0.25, -0.1), BACK, 0.5), ((0.05, -0.42, 0.25), (1, 0.1, -0.2), (-1, -0.2, 0.1), BACK, 0.5)),
         (((-0.1, -0.4, 0.08), (-0.25, 0, 1), (-0.15, -1, 0)), ((0.1, -0.38, 0.08), (0.25, 0, 1), (0.15, -1, 0))), **kw)


def crawling(p, light=1.0):
    """Mezzo corpo che si trascina verso nord: petto e braccia, la testa alzata, qualche vertebra lasciata indietro."""
    dead(p, None, place((0, 0.0, 0.14), rz=HALF, rx=QUARTER - 0.12), place((0.02, 0.27, 0.19), rz=HALF + 0.15, rx=QUARTER - 0.75),
         (((0.2, 0.74, 0.03), (1, -0.1, 0.5), (0.05, 1, 0), DOWN, 0.75), ((-0.43, 0.4, 0.03), (-1, -0.4, 0.5), (0.3, 1, 0), DOWN, 0.6)), gone={(4, 1)}, light=light)
    path = [Vector((0, y, z)) for y, z in ((0.3, 0.2), (0.17, 0.235), (0.02, 0.26), (-0.13, 0.22), (-0.24, 0.13), (-0.31, 0.05))]
    p.tube(path, [0.022, 0.028, 0.022, 0.028, 0.023, 0.018], 5, plain(light, 0.75), mat="bone")
    for x, y in ((0.03, -0.4), (-0.02, -0.52), (0.05, -0.66)):
        p.rock((x, y, 0.025), (0.06, 0.05, 0.05), cuts=0, rough=0.1, rot=rng.uniform(0, 3), mat="bone", tint=0.6, light=light)


def over_edge(p):
    """Mezzo fuori da una bara: il petto a cavallo del bordo (l'origine, alto 0,46 m, y = 0), testa e mani verso nord, a terra."""
    dead(p, place((0, -0.32, 0.36), rz=HALF, rx=QUARTER - 0.35), place((0, 0.1, 0.53), rz=HALF, rx=QUARTER + 0.45), place((0.04, 0.33, 0.37), rz=HALF + 0.2, rx=QUARTER + 0.1),
         (((0.27, 0.66, 0.03), (1, 0, 0.6), (0.1, 1, 0), DOWN, 0.7), ((-0.24, 0.52, 0.03), (-1, 0, 0.6), (-0.15, 1, 0), DOWN, 0.7)),
         (((0.12, -1.05, 0.2), (0.3, 0, -1), (0, -1, -0.2), DOWN), ((-0.12, -1.0, 0.2), (-0.3, 0, -1), (0, -1, -0.2), DOWN)))


def slumped(p, **kw):
    """Seduto sulla panca (y = 0, alta 0,46 m) e crollato sulla tavola (bordo a y = −0,34, alta 0,82 m), la guancia sul legno."""
    dead(p, place((0, 0.0, 0.58), rx=0.15), place((0, -0.19, 0.885), rx=0.95), place((0.03, -0.4, 0.915), rx=1.35, rz=0.4),
         (((-0.26, -0.72, 0.845), (-1, 0.3, 0.2), (-0.1, -1, 0), DOWN, 0.6), ((0.36, -0.52, 0.845), (1, 0.4, 0.1), (-0.5, -1, 0), DOWN, 0.4)),
         (((-0.13, -0.38, 0.08), (0, -1, 0.7), (-0.15, -1, 0)), ((0.15, -0.3, 0.08), (0, -1, 0.7), (0.2, -1, 0))), **kw)


def sworn(p, base):
    """Uno dei due che si sono uccisi con lo stesso colpo: in ginocchio, la spada nel petto dell'altro, la mano sulla sua spalla."""
    dead(p, place((0, 0.42, 0.5), rx=0.05), place((0, 0.3, 0.9), rx=0.3), place((-0.09, 0.16, 1.12), rx=0.55, ry=-0.15),
         (((-0.19, 0.06, 0.87), (-1, 0.4, -0.2), (0.2, -1, -0.1), DOWN, 1.0), ((0.22, -0.18, 1.08), (1, 0.2, -0.3), (0, -1, -0.15), DOWN, 0.6)),
         (((-0.12, 0.78, 0.08), (0, -1, -0.2), (0, 1, -0.1), DOWN), ((0.12, 0.78, 0.08), (0, -1, -0.2), (0, 1, -0.1), DOWN)), base=base)
    sword(p, base @ place((-0.2, 0.13, 0.86), rz=0.21, rx=-QUARTER), 0.98)


def reaching_in(p):
    """In ginocchio addosso a un'urna (centro a y = −0,2, alta 0,68 m), un braccio dentro fino alla spalla."""
    dead(p, place((0, 0.34, 0.46), rx=0.35), place((0, 0.08, 0.77), rx=0.85), place((0.09, -0.12, 0.86), rx=1.15, rz=0.5),
         (((-0.06, -0.2, 0.32), (-0.3, 0.4, 0), (0, 0, -1), (1, 0, 0), 0.4), ((0.3, -0.34, 0.46), (1, 0.3, 0), (-0.6, -0.8, -0.3), (-1, 0, 0), 0.4)),
         (((-0.13, 0.7, 0.08), (0, -1, -0.2), (0, 1, -0.1), DOWN), ((0.13, 0.7, 0.08), (0, -1, -0.2), (0, 1, -0.1), DOWN)))


def chained(p):
    """In ginocchio, appeso per i polsi alle catene del muro (y = 0), la testa caduta."""
    wrists = ((-0.42, -0.2, 1.42), (0.44, -0.18, 1.36))
    dead(p, place((0, -0.3, 0.42), rx=0.1), place((0, -0.36, 0.83), rx=0.35), place((0.02, -0.47, 1.05), rx=0.95, ry=0.15),
         ((wrists[0], (-1, 0.1, -0.5), (0.1, -0.7, 0.45), (1, 0, 0), 0.7), (wrists[1], (1, 0.1, -0.5), (-0.1, -0.7, 0.4), (-1, 0, 0), 0.7)),
         (((-0.14, -0.12, 0.08), (-0.2, -1, -0.3), (0, 1, -0.1), DOWN), ((0.34, -0.94, 0.07), (0.3, 0, 1), (0.5, -0.5, 1))), gone={(1, 1), (2, 1)})
    for (x, y, z), end in zip(wrists, ((-0.6, -0.02, 1.98), (0.6, -0.02, 1.94))):
        p.lathe([(0.034, -0.03), (0.04, -0.03), (0.04, 0.03), (0.034, 0.03)], 7, plain(1.0, 0.8), mat="iron", matrix=place((x, y, z), rx=0.3))
        links(p, (x, y + 0.035, z), end)
        p.lathe([(0.055, 0.0), (0.05, 0.03), (0.001, 0.035)], 6, plain(1.0, 0.7), mat="iron", matrix=place(end, rx=QUARTER))


def links(p, a, b, step=0.075, r=0.013):
    """Catena tesa: maglie piatte, una di taglio e una di faccia."""
    a, b = Vector(a), Vector(b)
    d = (b - a).normalized()
    many = max(int((b - a).length / step), 1)
    q = d.to_track_quat("Z", "Y").to_matrix().to_4x4()
    for i in range(many):
        c = a + (b - a) * ((i + 0.5) / many)
        m = Matrix.Translation(c) @ q @ Matrix.Rotation(QUARTER * (i % 2), 4, "Z")
        p.tube([m @ Vector(v) for v in ((0.022, 0, -0.045), (0.022, 0, 0.045), (-0.022, 0, 0.045), (-0.022, 0, -0.045), (0.022, 0, -0.045))], r, 3, plain(1.0, 0.7), mat="iron", cap=False)


def hound(p, matrix, gone=()):
    """Cane disteso su un fianco, in corsa: dall'alto se ne vede il profilo. `u` lungo il corpo verso il muso, `v` in su, `w` di traverso."""
    def at(u, v, w=0.0):
        return matrix @ Vector((v, u, w + 0.1))
    back = [at(*q) for q in ((-1.02, 0.4), (-0.86, 0.52), (-0.66, 0.62), (-0.46, 0.65), (-0.28, 0.67), (-0.1, 0.69), (0.08, 0.7), (0.24, 0.7), (0.37, 0.76), (0.48, 0.85), (0.56, 0.91))]
    p.tube(back, [0.006, 0.012, 0.018, 0.03, 0.022, 0.029, 0.022, 0.029, 0.024, 0.028, 0.022], 5, plain(1.0, 0.75), mat="bone")
    for i in range(6):                         # costato alto e stretto
        u = 0.27 - i * 0.075
        deep = 0.36 - 0.022 * i - (0.06 if i > 3 else 0.0)
        for w in (-0.085, 0.085):
            if (i, w > 0) not in gone:
                p.tube([at(u, 0.68, 0.0), at(u - 0.01, 0.62, w * 0.8), at(u - 0.005, 0.68 - deep * 0.55, w), at(u + 0.03, 0.68 - deep * 0.92, w * 0.5), at(u + 0.05, 0.68 - deep, 0.0)], [0.011, 0.0135, 0.0135, 0.0125, 0.01], 3, plain(1.0, rng.uniform(0.6, 1.0)), mat="bone")
    p.tube([at(0.31, 0.34), at(0.1, 0.31), at(-0.06, 0.35)], 0.016, 4, plain(1.0, 0.6), mat="bone")
    for w in (-0.06, 0.06):
        p.grid([[at(0.2, 0.72, w), at(0.32, 0.7, w)], [at(0.24, 0.47, w * 1.35), at(0.31, 0.45, w * 1.35)]], plain(1.0, 0.8), mat="bone", both=True, fit=(0.4, 0.5))
        p.grid([[at(-0.52, 0.66, w), at(-0.36, 0.68, w)], [at(-0.52, 0.5, w), at(-0.44, 0.52, w)]], plain(1.0, 0.8), mat="bone", both=True, fit=(0.5, 0.4))
    for w, front, hind in ((0.07, ((0.28, 0.47), (0.27, 0.25), (0.5, 0.13), (0.63, 0.04)), ((-0.45, 0.56), (-0.36, 0.32), (-0.66, 0.2), (-0.84, 0.03))),
                           (-0.07, ((0.28, 0.47), (0.36, 0.26), (0.62, 0.24), (0.77, 0.19)), ((-0.45, 0.56), (-0.5, 0.31), (-0.8, 0.26), (-1.0, 0.13)))):
        for path in (front, hind):
            for k in range(3):
                shaft(p, at(*path[k], w), at(*path[k + 1], w), 0.0165 - 0.003 * k)
            end, last = Vector(path[3]), Vector(path[2])
            d = (end - last).normalized()
            for f in (-1, 0, 1):
                tip = end + d * 0.075 + Vector((-d.y, d.x)) * f * 0.03
                p.tube([at(end.x, end.y, w), at(tip.x, tip.y, w)], [0.012, 0.005], 3, plain(1.0, 0.7), mat="bone")
    rings = []                                 # testa: cranio basso, muso lungo
    for u, v, ry, rz in ((0.53, 0.94, 0.02, 0.02), (0.58, 0.95, 0.072, 0.068), (0.69, 0.945, 0.08, 0.075), (0.79, 0.905, 0.054, 0.05), (0.94, 0.85, 0.04, 0.036), (1.02, 0.82, 0.026, 0.02)):
        rings.append([at(u + 0.35 * math.sin(k / 7 * TAU) * ry, v + math.sin(k / 7 * TAU) * ry, math.cos(k / 7 * TAU) * rz) for k in range(7)])
    p.loft(rings, plain(1.0, 0.9), mat="bone")
    p.tube([at(0.62, 0.87), at(0.75, 0.805), at(0.96, 0.755)], [0.022, 0.025, 0.014], 4, plain(1.0, 0.7), mat="bone")
    m = Matrix.Translation(at(0.73, 0.935, 0.066)) @ matrix.to_3x3().to_4x4()
    p.lathe([(0.026, 0.0), (0.001, 0.004)], 5, plain(0.0, 0.0), mat="slag", matrix=m)


# --- pezzi -------------------------------------------------------------------------------------------------------------------

def spear(p, foot, tip, thick=0.02, iron=0.32, tuft=True):
    """Lancia da `foot` a `tip`: asta, ferro a foglia, un ciuffo sotto il ferro."""
    foot, tip = Vector(foot), Vector(tip)
    d = (tip - foot).normalized()
    neck = tip - d * iron
    p.tube([foot, foot.lerp(neck, 0.5) + rand_dir() * 0.008, neck], thick, 5, plain(1.0, 0.7), mat="old_oak")
    side = d.cross(UP if abs(d.z) < 0.9 else FRONT).normalized()
    other = d.cross(side)
    p.loft([[neck + d * z + side * w * a + other * 0.014 * b for a, b in ((-1, 0), (0, -1), (1, 0), (0, 1))] for w, z in ((0.02, -0.03), (0.022, 0.05), (0.05, 0.12), (0.034, 0.22), (0.002, iron))], plain(1.0, 1.0), mat="iron")
    if tuft:
        p.lathe([(0.001, -0.02), (0.03, 0.02), (0.045, 0.1), (0.02, 0.2), (0.001, 0.22)], 5, plain(0.9, 0.3), mat="fur", matrix=Matrix.Translation(neck) @ (-d).to_track_quat("Z", "Y").to_matrix().to_4x4(), wobble=0.2)


def dart(p, tip, way, long=0.5):
    """Dardo delle trappole, piantato in `tip` e venuto da `way`."""
    tip, way = Vector(tip), Vector(way).normalized()
    p.tube([tip - way * 0.06, tip + way * long], 0.0135, 4, plain(1.0, 0.7), mat="old_oak")
    side = way.cross(UP).normalized()
    for n in (side, way.cross(side)):
        a, b = tip + way * (long - 0.15), tip + way * (long + 0.01)
        p.grid([[a - n * 0.036, a + n * 0.036], [b - n * 0.045, b + n * 0.045]], plain(1.0, 0.8), mat="linen", both=True, fit=(0.3, 0.3))


def sworn_to(place_):
    """Chi si è inginocchiato davanti alla porta del suo re, uno per tumulo: cosa tiene in mano dice di chi era."""
    p = Piece("kneel_%s" % place_, 0.5, atlas=True)
    if place_ == "hunter":
        kneeling(p, 0.95)
        spear(p, (0.0, -0.42, -0.05), (0.03, -0.44, 2.05))
        crown = place((0, -0.1, 0.96), rx=0.8) @ place((0, 0.03, 0.2))
        for side in (-1, 1):
            antler(p, crown @ Vector((side * 0.05, 0, 0)), side, 0.62)
    elif place_ == "smith":
        kneeling(p, 0.86)
        p.tube([(0, -0.42, 0.08), (0, -0.42, 0.93)], 0.023, 5, plain(1.0, 0.6), mat="old_oak")
        p.block((0, -0.42, 0.1), (0.34, 0.17, 0.18), bevel=0.02, jitter=0.004, mat="iron", tint=0.7)
        for z in (0.03, 0.17):
            p.block((0, -0.42, z), (0.36, 0.05, 0.03), bevel=0, jitter=0, mat="bronze", tint=0.8)
        links(p, (0.0, -0.08, 0.98), (0.26, -0.5, 0.02))
    else:
        kneeling(p)
        sword(p, place((0, -0.42, 0.945)), 1.02)
    if place_ == "frost":
        for x, y, h, lean, r in ((-0.3, 0.02, 0.5, -0.1, 0.13), (0.28, -0.1, 0.42, 0.12, 0.12), (0.18, 0.3, 0.56, 0.08, 0.14), (-0.2, 0.34, 0.44, -0.08, 0.12), (-0.24, -0.34, 0.3, -0.06, 0.1), (0.16, -0.46, 0.34, 0.05, 0.09)):
            spike(p, (x, y, -0.04), (x + lean, y + lean * 0.4, h), r, rng.uniform(0.5, 1.0))
        p.rock((0, 0.12, 0.1), (0.72, 0.86, 0.34), cuts=2, rough=0.14, square=0.3, mat="ice", tint=0.7, flat=True, keep=SEEN + (BACK,))
        p.disc([(0.7, -0.02), (0.52, 0.02), (0.3, 0.04)], 12, plain(0.8, 0.3), "ice", 0.3)
    elif place_ != "smith":
        cloak(p, (0, 0.34, 0), (0.95, 0.75), 0.1, "fur", 0.3)
    p.done(1.0)


def scorch(p, r, at=(0.0, 0.0), rays=28):
    """La pietra annerita sotto chi è bruciato: una chiazza a lobi, più chiara all'orlo, e la fuliggine che si dirada attorno."""
    turn, lobes = rng.uniform(0, TAU), rng.uniform(0, TAU)
    edge = [(a, r * (0.62 + 0.13 * math.sin(2 * a + turn) + 0.09 * math.sin(5 * a + lobes) + rng.uniform(-0.08, 0.08))) for a in (i / rays * TAU for i in range(rays))]
    rows = [[Vector((at[0] + math.cos(a) * d * k, at[1] + math.sin(a) * d * k, z)) for a, d in edge] for k, z in ((0.05, 0.015), (0.62, 0.013), (1.0, 0.004))]
    p.grid([row + row[:1] for row in rows], lambda q, n: (0.2 + 0.4 * min(math.hypot(q.x - at[0], q.y - at[1]) / r, 1.0), 0.2, 0.0), mat="slag", flip=True, plan=(0.8, 0.8))
    for _ in range(int(r * 34)):
        a, d, spin = rng.uniform(0, TAU), r * (0.6 + 0.75 * rng.random() ** 1.6), rng.uniform(0, TAU)
        size = rng.uniform(0.03, 0.085) * (1.45 - 0.75 * d / r)
        middle = Vector((at[0] + math.cos(a) * d, at[1] + math.sin(a) * d, 0.006))
        flake = [middle + Vector((math.cos(spin + t) * size * w, math.sin(spin + t) * size * w, 0)) for t, w in ((0.0, rng.uniform(0.6, 1.5)), (1.4, rng.uniform(0.5, 1.0)), (4.6, rng.uniform(0.5, 1.0)), (3.1, rng.uniform(0.6, 1.4)))]
        p.grid([flake[:2], flake[2:]], plain(0.3 + 0.25 * d / r, 0.2), mat="slag", plan=(0.8, 0.8))


def build():
    p = Piece("dead_prone", 0.5, atlas=True)                  # chi scappava verso la scala
    cloak(p, (-0.03, -0.32, 0), (0.95, 1.35), 0.12, "fur", 0.35)
    prone(p, gone={(2, 1)})
    p.done(1.0)

    p = Piece("dead_pierced", 0.5, atlas=True)                # i dardi venivano da est
    cloak(p, (0.02, -0.28, 0), (0.9, 1.2), -0.1, "fur", 0.6)
    prone(p, gone={(1, -1), (3, 1)})
    for tip, way in (((0.05, 0.08, 0.2), (0.75, -0.1, 0.55)), ((0.0, -0.1, 0.18), (0.6, 0.25, 0.75)), ((0.1, -0.36, 0.16), (0.8, 0.05, 0.42))):
        dart(p, tip, way)
    for x, y, a in ((-0.62, 0.7, 0.4), (0.5, -0.75, 2.6), (-0.55, -0.35, 1.2)):      # quelli che l'hanno mancato
        dart(p, (x, y, 0.02), (math.cos(a), math.sin(a), 0.02), 0.45)
    p.done(1.0)

    p = Piece("dead_seated", 0.5, atlas=True)
    seated(p, gone={(3, -1)})
    p.done(1.0)

    p = Piece("dead_torso", 0.5, atlas=True)                  # tagliato in due dalla lama: qui si trascina…
    crawling(p)
    p.done(1.0)
    p = Piece("dead_legs", 0.5, atlas=True)                   # … e qui è rimasto il resto
    low = place((0, 0.0, 0.115), rz=HALF + 0.1, rx=QUARTER)
    hips(p, low)
    walk(p, low, (((0.2, -0.83, 0.07), (0.6, 0, 0.5), (0.35, -1, -0.1)), ((-0.36, -0.62, 0.06), (-1, 0.4, 0.05), (-0.8, -0.6, 0))))
    p.done(1.0)

    p = Piece("dead_burnt_0", 0.5, atlas=True)                # carbonizzato mentre strisciava fuori dalle fiamme
    dead(p, place((0, -0.35, 0.3), rz=HALF, rx=QUARTER - 0.2), place((0, 0.04, 0.27), rz=HALF, rx=QUARTER + 0.12), place((0.03, 0.31, 0.2), rz=HALF + 0.3, rx=QUARTER + 0.25),
         (((0.17, 0.62, 0.04), (1, -0.2, -0.4), (0, 1, 0), DOWN, 0.9), ((-0.2, 0.47, 0.04), (-1, -0.2, -0.4), (0.1, 1, 0), DOWN, 0.9)),
         (((0.15, -0.5, 0.07), (0.3, 1, -0.4), (0.1, -1, 0), DOWN), ((-0.14, -0.78, 0.07), (-0.3, 0.6, -0.4), (-0.1, -1, 0), DOWN)), light=0.55, gone={(4, -1)})
    scorch(p, 0.92)
    p.done(1.0)
    p = Piece("dead_burnt_1", 0.5, atlas=True)                # raggomitolato sul fianco
    huddled(p, base=place((-0.4, 0.05, 0.2), ry=QUARTER, rx=0.12), light=0.55)
    scorch(p, 0.8, (-0.05, 0.1))
    p.done(1.0)

    p = Piece("dead_out", 0.5, atlas=True)                    # sepolto vivo: mezzo fuori dalla sua bara, dalla parte della testa
    coffin(p, bones=False)
    bmesh.ops.translate(p.bm, verts=p.bm.verts, vec=(0, -1.0, 0))
    over_edge(p)
    p.done(1.0)

    p = Piece("dead_slumped_0", 0.5, atlas=True)              # a tavola, crollato sul piatto
    slumped(p)
    p.done(1.0)
    p = Piece("dead_slumped_1", 0.5, atlas=True)              # a tavola, e la testa è rotolata via
    dead(p, place((0, 0.02, 0.58), rx=-0.05), place((0.02, -0.06, 0.96), rx=0.3, ry=0.14), place((0, 0, 1.2)),
         (((-0.3, -0.5, 0.85), (-1, 0.3, -0.2), (0.2, -1, 0), DOWN, 0.5), ((0.42, 0.12, 0.46), (1, 0.2, 0), (0.1, 0, -1), (-1, 0, 0), 0.4)),
         (((-0.16, -0.4, 0.08), (0, -1, 0.7), (-0.2, -1, 0)), ((0.12, -0.36, 0.08), (0, -1, 0.7), (0.1, -1, 0))), head=None)
    skull(p, (0.24, -0.6, 0.79), 0.9, 0.98, 0.25)
    p.done(1.0)

    p = Piece("dead_duel", 0.5, atlas=True)                   # il Senza Nome: lo stesso colpo, nello stesso istante
    sworn(p, Matrix())
    sworn(p, Matrix.Rotation(HALF, 4, "Z"))
    p.done(1.0)

    p = Piece("dead_thief", 0.5, atlas=True)                  # il ladro col braccio incastrato nell'urna
    reaching_in(p)
    p.done(1.0)

    p = Piece("dead_chained", 0.5, atlas=True, wall=True)     # lo schiavo del Fabbro
    chained(p)
    p.done(1.0)

    p = Piece("dead_huddled", 0.5, atlas=True)                # chi si è lasciato gelare
    cloak(p, (0, 0.1, 0), (0.8, 0.7), 0.2, "fur", 0.3)
    huddled(p)
    p.done(1.0)

    p = Piece("dead_speared", 0.5, atlas=True)                # il Cacciatore: inchiodato a terra da una carica dritta
    cloak(p, (0, -0.2, 0), (1.0, 1.3), 0.05, "fur", 0.4)
    supine(p, (((-0.055, -0.28, 0.53), (-1, 0.3, -0.2), (0.9, -0.1, 0.3), BACK, 1.0), ((0.05, -0.2, 0.42), (1, 0.3, -0.2), (-0.9, -0.1, 0.3), BACK, 1.0)),
           (((-0.14, -0.86, 0.07), (-0.35, 0, 1), (-0.2, -1, 0.05)), ((0.3, -1.22, 0.07), (0.3, 0, 1), (0.6, -0.4, 1))), gone={(1, 1), (1, -1)})
    spear(p, (0.12, -1.13, 1.75), (-0.02, 0.1, -0.12), 0.022)
    p.done(1.0)

    p = Piece("dead_crushed", 0.5, atlas=True)                # il Fabbro: chi non è uscito dal cerchio
    dead(p, place((0.02, -0.45, 0.1), rx=-QUARTER, ry=0.1), place((0, 0.0, 0.13), rx=-QUARTER), place((0.2, 0.4, 0.13), rx=-QUARTER + 0.2, ry=0.9),
         (((-0.68, 0.36, 0.05), (-0.4, 1, 0), (-1, 0.3, 0), UP, 0.5), ((0.62, -0.2, 0.05), (0.6, 1, 0), (0.8, -0.8, 0), UP, 0.5)),
         (((-0.6, -0.98, 0.09), (-1, 0.3, 0), (-0.6, -0.5, 0.9)), ((0.52, -1.08, 0.09), (1, 0.3, 0), (0.7, -0.4, 0.9))),
         base=Matrix.Diagonal((1.0, 1.0, 0.6, 1)), gone={(1, 1), (2, -1), (2, 1), (3, 1), (4, -1)})
    p.done(1.0)

    p = Piece("dead_hound", 0.5, atlas=True)                  # i cani di Vemund
    hound(p, place((-0.45, 0.0, 0.0)), gone={(2, True)})
    p.done(1.0)

    for name in ("hunter", "smith", "frost", "nameless"):
        sworn_to(name)
