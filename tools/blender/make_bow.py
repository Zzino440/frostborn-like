"""Archi del Cacciatore fatti da script, senza crediti: forma, UV, colore PBR e corda che si tende.

Uso (Blender headless), poi slim_model.py --tex 512 per la versione da gioco:
  blender --background --factory-startup --python tools/blender/make_bow.py -- <out.glb> base|horn|raven [--fine] [--px 1024]

base = arco di tasso (comune); horn = arco di corno (non comune); raven = arco del corvo (raro). --fine = più lati, per l'icona; --px = lato della texture.
Assi di Blender: arco in piedi lungo Z, bersaglio verso +X, corda verso -X. Metri. Concept: weapon_bow_<variante>_concept_v01.
Ogni pezzo si disegna su un arco steso dritto, in (n, b, s): n verso il bersaglio, b di lato, s lungo l'arco dall'impugnatura.
Piegarlo a riposo o teso è la stessa funzione: la chiave di forma `draw` (0 = riposo, 1 = tesa) flette i bracci finché la
corda, lunga sempre uguale, arriva a DRAWN dal pugno. Punti Grip, Nock (metà corda a riposo) e NockFull (corda tesa).
I due bracci sono uno solo specchiato, con la stessa texture (non nel base). Penne e teste del corvo sono pezzi rigidi: seguono il
braccio dal punto in cui sono attaccati (`anchor`) senza piegarsi. Stampa "STATS".
"""
import math
import random
import sys
from pathlib import Path

import bpy
import numpy as np

sys.path.insert(0, str(Path(__file__).parent))
from atlas_paint import noise, smoothstep
from long_piece import LongPiece, braid, mix, path, plume, plume_arc, plume_half, ring, rope, swatch

args = sys.argv[sys.argv.index("--") + 1:]
out, kind = args[:2]
fine = "--fine" in args
px = int(args[args.index("--px") + 1]) if "--px" in args else 1024
random.seed(7)

GIVE = {"base": 1.0, "horn": 1.10, "raven": 1.08}          # di quanto cede la corda tesa: a lunghezza uguale i bracci si chiudevano a ferro di cavallo (48-52 gradi)
DRAWN = 0.86                                                # pugno-corda ad arco teso: la corda sta nelle dita del PG nel gesto BowShot01 dei pacchetti
HANDLE = 0.045                                              # più stretta dei 5 cm degli attrezzi: nel pugno delle clip dell'arciere 5 cm bucano i guanti
WOOD, ROPE, LEATHER, HORN, BRONZE, BONE, CORD, SERVING, TWINE, OAK, STEEL, RAVEN, BEAK, GEM = range(14)
CREASE = {WOOD: 34, ROPE: 75, LEATHER: 48, HORN: 75, BRONZE: 34, BONE: 75, CORD: 180, SERVING: 180, TWINE: 180, OAK: 50, STEEL: 20, RAVEN: 180, BEAK: 60, GEM: 180}      # gradi oltre i quali lo spigolo è vivo

if kind == "base":
    # linea dell'arco (x, z) dal basso in alto: appena storta, come il ramo da cui viene
    LINE = ((-0.284, -0.742), (-0.257, -0.700), (-0.196, -0.630), (-0.134, -0.530), (-0.079, -0.430), (-0.043, -0.320), (-0.011, -0.210), (0.002, -0.100), (0.0, 0.0),
            (0.003, 0.100), (-0.014, 0.210), (-0.036, 0.320), (-0.084, 0.430), (-0.127, 0.530), (-0.197, 0.630), (-0.262, 0.700), (-0.287, 0.742))
    MIDDLE, STRING_AT, LIMBER = 8, 0.785, (0.10, 0.26, 0.58, 0.76)
    BODY = ((0.00, 0.0164, 0.0162), (0.10, 0.0198, 0.0198), (0.17, 0.0244, 0.0268), (0.30, 0.0250, 0.0286), (0.45, 0.0238, 0.0264), (0.60, 0.0212, 0.0226), (0.72, 0.0180, 0.0184), (0.785, 0.0144, 0.0144), (0.82, 0.0132, 0.0132))
    WRAPS = ((-0.184, -0.130, 5), (0.130, 0.184, 5), (0.452, 0.512, 6), (-0.7955, -0.7765, 2), (0.7765, 0.7955, 2))       # legature di corda: da, a, giri; le ultime due sono i cappi della corda
    CUFF = (0.024, 0.088)                                    # polsini di cuoio ai lati del pugno
    KNOTS = ((0.345, 1.25, 1.0), (0.285, -1.75, 0.7), (0.640, -1.05, 0.8), (-0.300, 1.55, 0.75), (-0.500, 1.05, 1.1), (-0.420, -1.45, 0.9), (-0.660, -1.8, 0.7))      # s, angolo, misura
    CUTS = (((0.330, 0.020), (0.352, 0.014), (0.372, 0.022), (0.398, 0.015)), ((0.372, 0.022), (0.384, 0.031)), ((0.352, 0.014), (0.349, 0.003)), ((0.585, 0.012), (0.603, 0.020), (0.622, 0.014)), ((0.603, 0.020), (0.606, 0.030)),
            ((-0.235, 0.010), (-0.262, 0.021), (-0.290, 0.014), (-0.318, 0.024)), ((-0.290, 0.014), (-0.300, 0.004)), ((-0.505, 0.024), (-0.535, 0.012), (-0.560, 0.018)), ((-0.535, 0.012), (-0.528, 0.002)),
            ((0.300, -0.030), (0.334, -0.018), (0.366, -0.026), (0.392, -0.020)), ((0.334, -0.018), (0.326, -0.008)), ((-0.545, -0.022), (-0.580, -0.012), (-0.606, -0.021)), ((-0.580, -0.012), (-0.592, -0.003)),
            ((-0.355, -0.016), (-0.382, -0.026), (-0.412, -0.018)), ((-0.700, 0.012), (-0.722, 0.020)), ((0.690, -0.010), (0.715, -0.016)))    # crepe: (s, metri attorno all'arco)
    CHIPS = ((0.379, 0.026, 0.0110), (-0.541, 0.017, 0.0100), (0.345, -0.023, 0.0090), (-0.394, -0.024, 0.0105), (0.609, 0.022, 0.0075))      # schegge saltate: (s, attorno, raggio)
elif kind == "horn":
    half = ((0.003, 0.048), (0.012, 0.096), (0.043, 0.172), (0.040, 0.282), (-0.020, 0.402), (-0.130, 0.514), (-0.220, 0.598), (-0.258, 0.676), (-0.226, 0.752), (-0.138, 0.793))
    LINE = tuple((x, -z) for x, z in half[::-1]) + ((0.0, 0.0),) + half
    MIDDLE, STRING_AT, LIMBER = 10, 0.745, (0.15, 0.30, 0.52, 0.70)
    HORN_FROM, HORN_TO = 0.128, 0.790                        # corno: dal collare dell'impugnatura al puntale
    BODY = ((0.00, 0.0215, 0.0215), (0.10, 0.0220, 0.0220), (0.128, 0.0325, 0.0312), (0.22, 0.0340, 0.0322), (0.35, 0.0318, 0.0300), (0.50, 0.0272, 0.0258), (0.64, 0.0228, 0.0218), (0.76, 0.0196, 0.0190), (0.83, 0.0180, 0.0174))
    COLLARS = ((0.088, 0.1475, 0.0405, 0.0388), (0.756, 0.808, 0.0268, 0.0250))       # da, a, raggio dell'orlo dal lato del pugno e dall'altro
    WRAPS = ((0.7375, 0.7535, 2),)                           # cappio della corda sotto il puntale
    GRIP_HALF, WIRE = 0.094, 0.0212                          # impugnatura e passo del filo di bronzo che la stringe
else:
    half = ((0.003, 0.048), (0.012, 0.096), (0.040, 0.180), (0.036, 0.300), (-0.018, 0.430), (-0.105, 0.555), (-0.178, 0.650), (-0.236, 0.722), (-0.275, 0.770))
    LINE = tuple((x, -z) for x, z in half[::-1]) + ((0.0, 0.0),) + half
    MIDDLE, STRING_AT, LIMBER = 9, 0.790, (0.13, 0.26, 0.60, 0.76)
    BODY = ((0.00, 0.0215, 0.0215), (0.10, 0.0220, 0.0220), (0.14, 0.0200, 0.0178), (0.30, 0.0204, 0.0178), (0.50, 0.0190, 0.0168), (0.70, 0.0178, 0.0160), (0.85, 0.0170, 0.0155))
    COLLARS = ((0.088, 0.1400, 0.0385, 0.0365), (0.385, 0.425, 0.0262, 0.0256), (0.798, 0.824, 0.0232, 0.0236))
    WRAPS = ((0.7820, 0.7970, 2),)
    GRIP_HALF, WIRE = 0.094, 0.0212
    HEAD_AT, HEAD = 0.806, 1.26                                          # da qui il braccio diventa il collo del corvo; grandezza della testa
    PANELS = ((0.150, 0.375), (0.435, 0.774))                # tratti di braccio con l'intreccio di bronzo


# --- linea dell'arco: a riposo e teso ----------------------------------------------------------
def spline(points: tuple, count: int) -> tuple:
    p = np.array(points, np.float64)
    t = np.linspace(0, len(p) - 1, count)
    i = np.clip(t.astype(int), 0, len(p) - 2)
    f = (t - i)[:, None]
    q = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]])
    a, b, c, d = q[i], q[i + 1], q[i + 2], q[i + 3]
    return t, 0.5 * (2 * b + (c - a) * f + (2 * a - 5 * b + 4 * c - d) * f ** 2 + (3 * b - a - 3 * c + d) * f ** 3)


t, line = spline(LINE, 4001)
S = np.append(0, np.cumsum(np.hypot(*np.diff(line, axis=0).T)))
S -= np.interp(MIDDLE, t, S)
even = np.linspace(S[0], S[-1], 2401)
line = np.stack([np.interp(even, S, line[:, k]) for k in (0, 1)], axis=1)
S = even
slope = np.unwrap(np.arctan2(*np.gradient(line, axis=0).T))      # angolo della linea dalla verticale, verso il bersaglio
REST = (line[:, 0], line[:, 1], slope)
half_deep = lambda s: np.interp(np.abs(s), [r[0] for r in BODY], [r[1] for r in BODY])
half_wide = lambda s: np.interp(np.abs(s), [r[0] for r in BODY], [r[2] for r in BODY])


def bent(up: float, down: float) -> tuple:
    """La linea con i due bracci flessi di `up` e `down` radianti: la curva si aggiunge solo dove il legno lavora."""
    a, b, c, d = LIMBER
    work = smoothstep(a, b, np.abs(S)) * (1 - smoothstep(c, d, np.abs(S)))
    step = S[1] - S[0]
    zero = np.argmin(np.abs(S))
    turned = np.cumsum(work) * step
    turned = turned - turned[zero]
    angle = slope - np.where(S > 0, up * turned / turned[-1], -down * turned / turned[0])
    x, z = (np.cumsum(f(angle)) * step for f in (np.sin, np.cos))
    return x - x[zero] + line[zero, 0], z - z[zero] + line[zero, 1], angle


def at(shape: tuple, n, b, s, held=None) -> np.ndarray:
    """Punti dell'arco piegato; `held` = s a cui un pezzo rigido è attaccato."""
    held = s if held is None else held
    x, z, a = (np.interp(held, S, c) for c in shape)
    return np.stack([x + n * np.cos(a) + (s - held) * np.sin(a), np.broadcast_to(b, np.shape(s)), z - n * np.sin(a) + (s - held) * np.cos(a)], axis=-1)


TIED = -0.8 * half_deep(STRING_AT)                         # dove la corda entra nel cappio, sul ventre
TIES = [at(REST, TIED, 0.0, way * STRING_AT) for way in (1, -1)]
MID_REST = np.array([(TIES[0][0] + TIES[1][0]) / 2, 0.0, 0.0])
MID_FULL = np.array([-DRAWN, 0.0, 0.0])
bends = []
for way, tie in zip((1, -1), TIES):
    long = np.linalg.norm(tie - MID_REST)
    low, high = 0.0, 2.0
    for _ in range(40):                                     # quanto si flette il braccio perché la corda ci arrivi
        turn = (low + high) / 2
        shape = bent(turn, turn)
        reach = np.linalg.norm(at(shape, TIED, 0.0, way * STRING_AT) - MID_FULL)
        low, high = (turn, high) if reach > long * GIVE[kind] else (low, turn)
    bends.append(turn)
FULL = bent(*bends)

# --- pezzi, sull'arco steso --------------------------------------------------------------------
bow = LongPiece()
sweep = bow.sweep
anchor = {}                                                 # vertice -> s a cui è attaccato il suo pezzo rigido
on_cord = {}                                                # vertice -> metà di corda a cui appartiene


def swollen(s: float, a: float) -> float:
    """Quanto il legno si gonfia attorno a un nodo."""
    return sum(0.0052 * size * math.exp(-((s - ks) / (0.024 * size)) ** 2 - ((math.remainder(a - ka, math.tau)) / 0.75) ** 2) for ks, ka, size in KNOTS)


def lashing(s0: float, s1: float, turns: int, lift: float, thick: float, twin: bool = False) -> None:
    """Giri di corda stretti attorno all'arco: un dosso per giro, appena storti."""
    rows, pitch, sides = [], (s1 - s0) / turns, 16 if fine else 9
    steps = 4 if fine else 2
    for i in range(turns * steps + 1):
        s, last = s0 + i * pitch / steps, i in (0, turns * steps)
        up = -0.0012 if last else lift + thick * abs(math.sin(math.pi * i / steps))
        rows.append([(n, b, s + (0.0 if last else 0.0021 * math.sin(math.atan2(b, n) + s0 * 40)), s) for n, b, _ in ring(s, half_deep(s) + up, half_wide(s) + up, sides)])
    sweep(rows, ROPE, twin=twin)


def fittings() -> None:
    """Collari di bronzo e impugnatura di cuoio degli archi di corno e del corvo."""
    sides = 24 if fine else 12
    for s0, s1, near, far in COLLARS:
        big = near > 0.03
        lip = 0.0030 if big else 0.0022
        r = lambda s, more: ring(s, near + (far - near) * (s - s0) / (s1 - s0) + more, near + (far - near) * (s - s0) / (s1 - s0) + more, sides if big or fine else 9)
        inner = [(s0, -0.0205 if big else -0.0085), (s0, lip - 0.0010), (s0 + 0.0020, lip), (s0 + 0.0062, lip), (s0 + 0.0072, 0.0), (s1 - 0.0072, 0.0), (s1 - 0.0062, lip), (s1 - 0.0020, lip), (s1, lip - 0.0010), (s1, -0.0075)]
        if not fine:
            inner = [inner[0], inner[2], inner[3], inner[4], inner[5], inner[6], inner[7], inner[9]]
        sweep([r(s, more) for s, more in inner], BRONZE, twin=True, dense=1.35)
    # impugnatura: cuoio rosso, tonda, con la pancia al centro del palmo
    sides = 20 if fine else 10
    sweep([ring(s, HANDLE / 2 - 0.0012 + 0.0018 * math.cos(s / GRIP_HALF * 1.35), HANDLE / 2 - 0.0022 + 0.0018 * math.cos(s / GRIP_HALF * 1.35), sides) for s in np.linspace(-GRIP_HALF, GRIP_HALF, 13 if fine else 7)], LEATHER)


CROSSED = [(way * math.pi / 2, turn) for way in (1, -1) for turn in (1, -1)]      # cordoni incrociati fra i due polsini: angolo a s = 0, verso
REACH = 0.034
crossing = lambda s, middle, turn: middle + turn * math.pi / 2 * s / REACH

if kind == "base":
    sides = 16 if fine else 8
    for way in (-1, 1):
        stops = [0.0, 0.088, 0.115, 0.150, 0.195, 0.240, 0.285, 0.320, 0.345, 0.370, 0.410, 0.450, 0.510, 0.550, 0.590, 0.630, 0.665, 0.700, 0.735, 0.768]
        if way < 0:
            stops = [0.0, 0.088, 0.115, 0.150, 0.195, 0.235, 0.275, 0.300, 0.325, 0.370, 0.410, 0.445, 0.475, 0.500, 0.525, 0.565, 0.610, 0.655, 0.700, 0.735, 0.768]
        if fine:
            stops = sorted({*stops, *((a + b) / 2 for a, b in zip(stops, stops[1:]))})
        rows = []
        for s in stops:
            row = []
            for k, (n, b, _) in enumerate(ring(s, half_deep(s), half_wide(s), sides)):
                a = math.atan2(b, n)
                cut = 1 + 0.13 * smoothstep(0.02, 0.12, s) * (float(noise(np.array([[k // (sides // 8) * 3.7, s * way * 11, 0.0]]), 1.0, 5)[0]) - 0.5)       # facce tagliate a coltello: mai uguali
                grow = swollen(way * s, a) / math.hypot(n, b)
                row.append((n * (cut + grow), b * (cut + grow), way * s))
            rows.append(row)
        # punta: gola per il cappio, pomello e taglio arrotondato
        for s, k in ((0.779, 0.90), (0.793, 0.90), (0.800, 1.22), (0.814, 1.14)):
            rows.append([(n, b, way * s) for n, b, _ in ring(s, 0.0144 * k, 0.0144 * k, sides)])
        end = (0.0, 0.0, way * 0.8235)
        half_way = next(i for i, s in enumerate(stops) if s >= 0.47)
        if way > 0:
            sweep(rows, WOOD, chop=(half_way,), tip=end)
        else:
            sweep(rows[::-1], WOOD, chop=(len(rows) - 1 - half_way,), foot=end)
    for s0, s1, turns in WRAPS:
        lashing(s0, s1, turns, 0.0040, 0.0032) if turns > 2 else lashing(s0, s1, turns, 0.0020, 0.0034)
    # impugnatura: due polsini di cuoio tagliati a mano e, in mezzo, cordoni incrociati sul legno
    sides = 20 if fine else 10
    for way in (-1, 1):
        rows = []
        for s, r in ((CUFF[0], 0.0160), (CUFF[0] + 0.0008, 0.0218), (CUFF[0] + 0.0070, 0.0222), (CUFF[1] - 0.0080, 0.0244), (CUFF[1] - 0.0008, 0.0241), (CUFF[1], 0.0180)):
            wavy = [(n, b, way * (s + 0.0050 * (float(noise(np.array([[n, b, way * round(s * 25)]]), 38.0, 17)[0]) - 0.5)), way * s) for n, b, _ in ring(s, r, r - 0.0008, sides)]
            rows.append(wavy)
        sweep(rows[::way], LEATHER)
    for i, (middle, turn) in enumerate(CROSSED):
        track = []
        for s in np.linspace(-REACH, REACH, 17 if fine else 7):
            a, r = crossing(s, middle, turn), 0.0186 + (0.0032 if turn > 0 else 0.0) * math.exp(-(s / 0.011) ** 2)
            track.append((r * math.cos(a), r * math.sin(a), s))
        bow.strand(track, 0.0042, 3.0 + i, TWINE, 6 if fine else 3)
elif kind == "horn":
    # corno: un dosso per anello di crescita, più fitti e più bassi verso la punta, forti dal lato del bersaglio e quasi lisci sul ventre
    sides = 18 if fine else 8
    RIDGES, s = [], HORN_FROM + 0.034
    while s < HORN_TO - 0.045:
        u = (s - HORN_FROM) / (HORN_TO - HORN_FROM)
        RIDGES.append((s, (0.0040 * (1 - u) + 0.0014) * random.choice((0.7, 0.85, 1.0, 1.4))))
        s += (0.0150 * (1 - u) + 0.0215) * random.uniform(0.78, 1.22)
    marks = [(HORN_FROM, 0.0)]
    for (s, high), (after, _) in zip(RIDGES, RIDGES[1:] + [(HORN_TO - 0.030, 0.0)]):
        marks += [(s, high), (s + 0.50 * (after - s), -0.0008)]
    marks += [(HORN_TO - 0.030, 0.0), (HORN_TO, 0.0)]
    if fine:
        marks = sorted(marks + [((a[0] + b[0]) / 2, a[1] * 0.45 + b[1] * 0.45) for a, b in zip(marks, marks[1:])])
    rows = []
    for s, high in marks:
        u = (s - HORN_FROM) / (HORN_TO - HORN_FROM)
        free = smoothstep(HORN_FROM, HORN_FROM + 0.03, s) * (1 - smoothstep(HORN_TO - 0.05, HORN_TO, s))
        lean, swing = (free * random.uniform(*span) for span in ((-0.001, 0.009), (-0.0035, 0.0035)))
        row = []
        for n, b, _ in ring(s, 1.0, 1.0, sides, turn=0.0):
            front = max(n, 0.0)
            bump = high * (0.40 + 0.80 * front) * random.uniform(0.85, 1.15)
            keel = 0.0042 * (1 - u) * free * front ** 4
            row.append((n * (half_deep(s) + bump + keel), b * (half_wide(s) + bump * 0.8), s + float(lean * n + swing * b), s))
        rows.append(row)
    sweep(rows, HORN, chop=(len(rows) // 2 - 3,), twin=True)
    fittings()
    # puntale d'osso: dal collare alla punta, che torna verso il bersaglio
    end = S[-1]
    sides = 16 if fine else 8
    rows = []
    for u in np.linspace(0, 0.97, 16 if fine else 8):
        s = 0.796 + (end - 0.796) * u
        r = 0.0200 * (1 - u ** 1.7) + 0.0022
        rows.append(ring(s, r * 1.06, r * 0.94, sides))
    sweep(rows, BONE, twin=True, tip=(0.0, 0.0, end))
    lashing(*WRAPS[0], 0.0012, 0.0030, twin=True)
else:
    def place(made: range, moves: list) -> None:
        """Mette un pezzo rigido, disegnato per conto suo, in ogni posto di `moves`: (spostamento in (n, b, s), s a cui è attaccato, specchiato)."""
        own = {v for i in made for v in bow.faces[i]}
        for move, held, flip in moves[1:]:
            first = len(bow.verts)
            bow.copy(made, move, flip)
            anchor.update(dict.fromkeys(range(first, len(bow.verts)), held))
        for v in own:
            bow.verts[v] = moves[0][0](*bow.verts[v])
        anchor.update(dict.fromkeys(own, moves[0][1]))

    def both(moves: list) -> list:
        """Gli stessi posti anche sul braccio di sotto."""
        down = lambda move: lambda *q: (lambda n, b, s: (n, b, -s))(*move(*q))
        return moves + [(down(move), -held, not flip) for move, held, flip in moves]

    # braccio di quercia, coi fianchi piatti per l'intreccio
    sides = 20 if fine else 10
    flat_side = lambda v: math.copysign(abs(v) ** 0.72, v)
    stops = list(np.linspace(0.128, HEAD_AT + 0.004, 25 if fine else 10))
    rows = []
    for s in stops:
        deep, wide = half_deep(s), half_wide(s)
        rows.append([(deep * flat_side(n), wide * flat_side(b), s) for n, b, _ in ring(s, 1.0, 1.0, sides)])
    sweep(rows, OAK, chop=(len(rows) // 2,), twin=True)
    lashing(*WRAPS[0], 0.0024, 0.0030, twin=True)
    fittings()

    # penne: lama d'acciaio con la costa in mezzo, disegnata in (larghezza verso il bersaglio, spessore, lunghezza)
    def feather(kind_at: float, long: float, wide: float, thick: float) -> range:
        rows = []
        for u in (np.linspace(0, 0.95, 12) if fine else (0.0, 0.22, 0.50, 0.78)):
            half, off = plume_half(u) * wide, plume_arc(u) * long
            t = thick * (1 - 0.75 * u)
            rows.append([(off - half, 0.0, kind_at + u * long), (off, -t, kind_at + u * long), (off + half, 0.0, kind_at + u * long), (off, t, kind_at + u * long)])
        return sweep(rows, STEEL, tip=(plume_arc(1.0) * long, 0.0, kind_at + long))

    def leaning(kind_at: float, root: float, angle: float, size: float, splay: float = 0.0, aside: float = 0.0) -> tuple:
        """Una penna attaccata al dorso a s = `root`, inclinata di `angle` dal braccio e aperta di `splay` su un fianco."""
        ca, sa, cb, sb = math.cos(angle), math.sin(angle), math.cos(splay), math.sin(splay)
        rise = half_deep(root) - 0.008

        def move(w, t, l):
            l = l - kind_at
            along, b = l * cb - t * sb, l * sb + t * cb
            return rise + (along * sa + w * ca) * size, b * size + aside, root + (along * ca - w * sa) * size
        return move, root, False

    LONG, SHORT = (1.0, 0.190, 0.0230, 0.0044), (2.0, 0.120, 0.0195, 0.0038)
    place(feather(*LONG), both([leaning(1.0, root, math.radians(lean), size) for root, lean, size in
                                zip(np.linspace(0.158, 0.640, 6), (37, 32, 27, 25, 25, 24), (0.86, 0.98, 1.04, 1.0, 0.94, 0.84))]))
    place(feather(*SHORT), both([leaning(2.0, root, math.radians(lean), size, way * math.radians(7), way * 0.0085) for way in (1, -1) for root, lean, size in
                                 zip(np.linspace(0.176, 0.676, 5), (27, 23, 20, 18, 17), (0.92, 1.04, 1.04, 1.0, 0.92))]))

    # testa di corvo: il braccio diventa il collo, curva verso il bersaglio e finisce nel becco. Disegnata dritta in (u = verso il cranio, b, l = lungo il collo)
    ALONG = np.linspace(0, 0.20, 401)
    CURL = np.radians(np.interp(ALONG, (0.0, 0.010, 0.030, 0.056, 0.080, 0.118, 0.145, 0.175), (0, 4, 30, 68, 82, 84, 98, 138)))
    WAY = [np.append(0, np.cumsum(f(CURL))[:-1]) * ALONG[1] for f in (np.sin, np.cos)]

    def head(u, b, l):
        n, s, turn = (np.interp(max(l, 0.0), ALONG, c) for c in (*WAY, CURL))
        return (n - u * math.cos(turn)) * HEAD, b * HEAD, HEAD_AT + (s + u * math.sin(turn) + min(l, 0.0)) * HEAD

    def shell(rows: tuple, part: int, count: int, narrow: float = 0.0, skew: float = 0.0, **ends) -> range:
        """Pelle ad anelli (l, sopra, sotto, mezza larghezza); `narrow` stringe il sopra, `skew` tira indietro la base dalla parte del cranio."""
        if fine:
            f = np.linspace(0, len(rows) - 1, 3 * len(rows) - 2)
            col = [spline(tuple((row[0], row[k]) for row in rows), len(f))[1] for k in (1, 2, 3)]
            rows = [(col[0][i, 0], *(c[i, 1] for c in col)) for i in range(len(f))]
        made = []
        for l, up, low, wide in rows:
            made.append([((up if n < 0 else low) * -n, b * wide * (1 - narrow * max(-n, 0)), l + skew * n * (l < rows[0][0] + 0.003)) for n, b, _ in ring(l, 1.0, 1.0, count)])
        return sweep(made, part, **ends)

    BROW = lambda l: 0.0150 - 0.17 * (l - 0.0710)            # quota del sopracciglio, verso il cranio
    skull = ((0.004, 0.0138, 0.0138, 0.0128), (0.018, 0.0156, 0.0146, 0.0146), (0.032, 0.0205, 0.0160, 0.0182), (0.046, 0.0262, 0.0180, 0.0222), (0.062, 0.0300, 0.0206, 0.0250), (0.078, 0.0298, 0.0210, 0.0248), (0.092, 0.0240, 0.0190, 0.0208), (0.104, 0.0150, 0.0140, 0.0140))
    beak = ((0.0900, 0.0150, 0.0130, 0.0140), (0.0902, 0.0202, 0.0186, 0.0196), (0.108, 0.0186, 0.0156, 0.0160), (0.128, 0.0166, 0.0116, 0.0126), (0.146, 0.0132, 0.0066, 0.0086), (0.160, 0.0088, 0.0020, 0.0050))
    place(shell(skull, RAVEN, 24 if fine else 12), both([(head, HEAD_AT, False)]))
    place(shell(beak, BEAK, 18 if fine else 10, 0.40, 0.006, tip=(0.0010, 0.0, 0.1780)), both([(head, HEAD_AT, False)]))
    # occhio: goccia di granato in (l, u, sporgenza)
    EYE = (0.0710, 0.0060, 0.0232)
    # sopracciglio: una costola di bronzo che esce dalla fronte e scende fino al becco
    skin = lambda l, u: np.interp(l, [q[0] for q in skull], [q[3] for q in skull]) * math.sqrt(1 - (u / np.interp(l, [q[0] for q in skull], [q[1] for q in skull])) ** 2)
    brow = [[(BROW(l) + y * f, skin(l, BROW(l)) + (x * f if x > 0 else x), l) for y, x in ((-0.0024, -0.0025), (-0.0010, 0.0026), (0.0010, 0.0022), (0.0042, -0.0025))]
            for l, f in ((0.0500, 0.15), (0.0600, 0.8), (0.0710, 1.1), (0.0830, 1.0), (0.0950, 0.6))]
    place(sweep(brow, BRONZE), both([(head, HEAD_AT, False), (lambda u, b, l: head(u, -b, l), HEAD_AT, True)]))
    dome = [[(-q * r, w * r, h) for q, w, _ in ring(h, 1.0, 1.0, 14 if fine else 7)] for r, h in ((0.0062, 0.0), (0.0056, 0.0028), (0.0034, 0.0046))]
    eye = lambda way: (lambda x, y, h: head(EYE[1] + y, way * (EYE[2] + h), EYE[0] + x), HEAD_AT, way < 0)
    place(sweep(dome, GEM, tip=(0.0, 0.0, 0.0053)), both([eye(1), eye(-1)]))

# corda: due metà che partono dal centro; ogni tratto usa lo stesso pezzetto di texture. Al centro la fasciatura dove si incocca
CORD_R, PIECE = 0.0038, 0.095
lengths = [float(np.linalg.norm(tie - MID_REST)) for tie in TIES]
around = 6 if fine else 4
patch = {}
for way, long in zip((1, -1), lengths):
    marks = [0.0, 0.055] + list(np.linspace(0.055, long, max(2, round((long - 0.055) / PIECE)) + 1))[1:]
    if not fine:
        marks = [0.0, 0.055, 0.055 + (long - 0.055) / 2, long]
    ids = {}
    for i, u in enumerate(marks):
        for thick in ((CORD_R + 0.0016,) if i == 0 else (CORD_R + 0.0016, CORD_R) if i == 1 else (CORD_R,)):
            ids[i, thick] = [bow.vert(thick * math.cos(math.tau * (k + 0.5) / around), thick * math.sin(math.tau * (k + 0.5) / around), u) for k in range(around)]
            on_cord.update(dict.fromkeys(ids[i, thick], way))
    for i in range(len(marks) - 1):
        part, thick = (SERVING, CORD_R + 0.0016) if i == 0 else (CORD, CORD_R)
        for k in range(around):
            j = (k + 1) % around
            f = (ids[i, thick][k], ids[i, thick][j], ids[i + 1, thick][j], ids[i + 1, thick][k])
            f = f if way > 0 else f[::-1]
            if (part, k) in patch:
                bow.extra.append((f, part, patch[part, k], [0, 1, 2, 3] if way > 0 else [3, 2, 1, 0]))
                continue
            if k == 0:
                bow.islands += 1
            patch[part, k] = len(bow.faces)
            span = marks[i + 1] - marks[i] if part == SERVING or fine else PIECE
            bow.faces.append(f)
            bow.parts.append(part)
            bow.corners.append([(bow.islands * 9 + u, c / around * math.tau * thick) for u, c in ((0, k), (0, k + 1), (span, k + 1), (span, k))])

# --- texture: si dipinge l'arco steso ----------------------------------------------------------
bpy.ops.wm.read_factory_settings(use_empty=True)
bow.unwrap(px, {BRONZE: 1.35})
color, height = np.zeros((px, px, 3), np.float32), np.zeros((px, px), np.float32)
rough, metal = np.full((px, px), 0.6, np.float32), np.zeros((px, px), np.float32)

ROPE_DARK, ROPE_LIGHT = ((0.300, 0.212, 0.140), (0.680, 0.545, 0.395)) if kind == "base" else ((0.120, 0.074, 0.048), (0.360, 0.245, 0.160))
for one in sorted(set(bow.parts)):
    m = bow.part == one
    n, b, s = bow.spot[m].T
    p = np.stack([n, b, s], axis=1)
    phi, r = np.arctan2(b, n), np.hypot(n, b)
    arc = phi * r                                           # metri attorno all'arco, 0 = dorso (bersaglio)
    still = np.zeros(len(s), np.float32)
    grain = lambda scale, seed, long=0.035, octaves=3: noise(np.stack([n, b, s * long], axis=1), scale, seed, octaves)       # macchie tirate lungo l'arco
    under = np.ones(len(s), np.float32)                     # ombra dei cordoni incrociati su quello che c'è sotto
    if kind == "base" and one in (WOOD, LEATHER):
        for middle, turn in CROSSED:
            aside = np.abs(np.remainder(phi - middle - turn * math.pi / 2 * s / REACH + math.pi, math.tau) - math.pi) * r * 0.72
            under *= 1 - 0.75 * np.exp(-(np.maximum(aside - 0.0036, 0) / 0.0030) ** 2) * (np.abs(s) < REACH)
    if one == WOOD:
        q = n / half_deep(s)
        ringed, core, bow_out = still.copy(), still.copy(), still.copy()
        for ks, ka, big in KNOTS:                           # la venatura gira attorno ai nodi
            ds, da = s - ks, np.remainder(phi - ka + math.pi, math.tau) - math.pi
            near = np.hypot(ds * 0.62, da * r) / big
            bow_out += np.sign(da) * 0.0060 * big * np.exp(-(near / 0.013) ** 2)
            ringed = np.maximum(ringed, np.exp(-(near / 0.0085) ** 2) * (0.5 + 0.5 * np.sin(near * 2400)))
            core = np.maximum(core, 1 - smoothstep(0.0022, 0.0062, near + 0.0012 * (noise(p, 300, 31, 2) - 0.5)))
        side = np.stack([n + bow_out * np.sin(phi), b + bow_out * np.cos(phi), s * 0.030], axis=1)
        vein, thin = noise(side, 210, 3, 3), noise(side, 620, 4, 2)
        border = -0.12 + 0.50 * (noise(np.stack([s, s * 0, np.sign(b)], axis=1), 9, 6, 2) - 0.5) + 0.22 * (vein - 0.5)
        pale = smoothstep(border - 0.050, border + 0.050, q + 12 * bow_out)
        face = np.round(phi / (math.tau / 8))               # ogni faccia tagliata a coltello prende la luce a modo suo
        plane = noise(np.stack([face % 8 * 5.3, s * 0.7, s * 0], axis=1), 9, 9, 2)
        sap = mix((0.505, 0.370, 0.255), (0.790, 0.625, 0.455), np.clip(0.50 * vein + 0.62 * thin + 0.02, 0, 1)) * (0.80 + 0.40 * plane)[:, None]
        heart = mix((0.225, 0.108, 0.066), (0.500, 0.275, 0.170), smoothstep(0.15, 0.85, 0.60 * vein + 0.45 * thin)) * (0.86 + 0.28 * plane)[:, None]
        c = mix(heart, sap, pale) * (1 - 0.22 * np.exp(-((q + 12 * bow_out - border) / 0.09) ** 2))[:, None]
        c = c * (0.88 + 0.24 * noise(np.stack([s * 0, s * 0, s], axis=1), 14, 8, 2))[:, None]
        c = mix(c, (0.330, 0.185, 0.105), 0.55 * ringed)
        c = mix(c, (0.105, 0.055, 0.034), 0.92 * core)
        h = 0.0007 * thin + 0.0006 * vein + 0.0010 * ringed - 0.0010 * core
        for cs, ca, big in CHIPS:                           # schegge saltate: sotto si vede il legno rosso
            near = np.hypot((s - cs) * 0.60, arc - ca) + 0.0050 * (noise(p, 170, 33, 3) - 0.5)
            torn = 1 - smoothstep(big * 0.62, big * 0.78, near)
            c = mix(c, mix((0.300, 0.145, 0.088), (0.560, 0.330, 0.215), thin), 0.95 * torn)
            c = c * (1 - 0.65 * np.exp(-((near - big * 0.70) / 0.0011) ** 2))[:, None]
            h = h - 0.0018 * torn + 0.0009 * torn * thin
        for cut in CUTS:                                    # crepe lungo la vena, con qualche ramo
            d, u = path(cut, s + 0.004 * (noise(p, 60, 12, 2) - 0.5), arc + 0.0055 * (noise(p, 95, 13, 3) - 0.5))
            split = 1 - smoothstep(0.0002, 0.0004 + 0.0021 * np.sin(math.pi * np.clip(0.14 + 0.78 * u, 0, 1)), d)
            lip = np.exp(-((d - 0.0027) / 0.0010) ** 2)
            c, h = mix(mix(c, c * 1.28, 0.5 * lip), (0.055, 0.030, 0.020), 0.96 * split), h - 0.0022 * split
        for i in range(5):                                  # tacche sui due fianchi sopra l'impugnatura: una per ogni bestia presa
            mark = np.abs(s - (0.208 + 0.0118 * i) - 0.10 * (np.abs(arc) - 0.036)) + 0.036 * np.maximum(np.abs(np.abs(arc) - 0.036) / 0.0125 - 1, 0)
            nick = 1 - smoothstep(0.0009, 0.0022, mark)
            c, h = mix(c, (0.090, 0.050, 0.032), 0.88 * nick), h - 0.0020 * nick
        ridge = np.abs(((phi / (math.tau / 8)) % 1) - 0.5) * r * math.tau / 8                     # metri dallo spigolo fra due facce
        worn = np.exp(-(ridge / 0.0013) ** 2) * smoothstep(0.35, 0.65, noise(p, 45, 15, 2))
        c = mix(c, np.clip(c * 1.35 + 0.04, 0, 0.9), 0.60 * worn)
        touch = np.full(len(s), 1.0, np.float32)
        for s0, s1 in [w[:2] for w in WRAPS] + [CUFF, (-CUFF[1], -CUFF[0])]:
            touch = np.minimum(touch, np.maximum(np.maximum(s0 - s, s - s1), 0))
        c = c * (1 - 0.66 * np.exp(-touch / 0.0055))[:, None] * under[:, None]
        c = mix(c, heart * 0.85, 0.92 * smoothstep(0.770, 0.778, np.abs(s)))                      # punte: solo legno rosso, scurito dalle dita
        rr, k = 0.70 - 0.10 * vein, still
    elif one == ROPE:
        turn, pitch = still.copy(), still + 1
        for s0, s1, turns in WRAPS:
            inside = (s > s0 - 0.001) & (s < s1 + 0.001)
            turn, pitch = np.where(inside, (s - s0) / (s1 - s0) * turns, turn), np.where(inside, (s1 - s0) / turns, pitch)
        f = np.clip(turn, 0, None) % 1
        c, h = rope(arc + 0.031 * np.floor(turn), f - 0.5, p, np.floor(turn) * 0.7, ROPE_DARK, ROPE_LIGHT)
        rr, k = still + 0.86, still
    elif one == TWINE:
        c, h = rope(s, phi / math.tau * 0.9, p, still, ROPE_DARK, ROPE_LIGHT)
        c = c * (0.55 + 0.45 * smoothstep(0.0, 0.014, np.minimum(s % 1, 0.0995 - s % 1)))[:, None]
        rr, k = still + 0.86, still
    elif one == LEATHER:
        ratio, fleck = swatch("leather", arc + 0.31, s + 0.7, 0.12, 1.2)
        worn = noise(p, 55, 24, 3)
        if kind == "base":
            ends = np.minimum(np.abs(s) - CUFF[0], CUFF[1] - np.abs(s))
            c = mix((0.215, 0.104, 0.064), (0.480, 0.268, 0.170), smoothstep(0.2, 0.85, worn)) * ratio
            c = mix(c, (0.620, 0.410, 0.280), 0.50 * smoothstep(0.62, 0.80, noise(p, 90, 25, 3)))                  # spellature
            c = mix(c, np.clip(c * 1.5 + 0.03, 0, 0.8), 0.60 * np.exp(-((ends - 0.0030) / 0.0016) ** 2))             # orlo ripiegato
            fold = np.exp(-((ends - 0.0072) / 0.0012) ** 2)
            c, h = c * (1 - 0.50 * fold)[:, None], 0.0008 * np.clip(fleck - 1, -0.6, 0.6) - 0.0010 * fold
            for cut in (((0.040, 0.018), (0.052, 0.024), (0.058, 0.020), (0.070, 0.027)), ((-0.036, -0.020), (-0.050, -0.026), (-0.066, -0.021)), ((0.048, -0.034), (0.066, -0.028)), ((-0.044, 0.030), (-0.060, 0.022), (-0.074, 0.026))):
                d, u = path(cut, s + 0.004 * (noise(p, 90, 26, 2) - 0.5), arc + 0.006 * (noise(p, 110, 27, 3) - 0.5))                     # cuoio secco che si apre
                split = 1 - smoothstep(0.0002, 0.0004 + 0.0014 * np.sin(math.pi * np.clip(0.1 + 0.8 * u, 0, 1)), d)
                c, h = mix(mix(c, (0.640, 0.440, 0.310), 0.5 * np.exp(-((d - 0.0022) / 0.0010) ** 2)), (0.080, 0.036, 0.024), 0.92 * split), h - 0.0014 * split
            c = c * under[:, None]
            rr, k = 0.64 - 0.14 * worn, still
        else:
            c = mix(*(((0.180, 0.033, 0.038), (0.400, 0.098, 0.094)) if kind == "horn" else ((0.170, 0.030, 0.052), (0.390, 0.090, 0.130))), worn) * ratio
            lap = ((s + phi / math.tau * WIRE) / WIRE) % 1                          # striscia di cuoio a spirale, col filo di bronzo nella giunta
            wire = np.minimum(lap, 1 - lap) * WIRE
            c = mix(c, c * 1.6 + 0.02, 0.50 * np.exp(-((lap - 0.45) / 0.22) ** 2) * worn)
            thread = 1 - smoothstep(0.0010, 0.0016, wire)
            c = c * (1 - 0.72 * np.exp(-(np.maximum(wire - 0.0012, 0) / 0.0021) ** 2))[:, None]
            c = mix(c, mix((0.330, 0.240, 0.130), (0.700, 0.560, 0.340), noise(p, 260, 28, 2)), thread)
            h = 0.0012 * np.sin(math.pi * lap) + 0.0006 * np.clip(fleck - 1, -0.6, 0.6) + 0.0018 * thread * np.sqrt(np.clip(1 - (wire / 0.0016) ** 2, 0, 1))
            c = c * (0.40 + 0.60 * smoothstep(0.0, 0.010, COLLARS[0][0] - np.abs(s)))[:, None]
            rr, k = np.where(thread > 0.5, 0.42, 0.58 - 0.12 * worn), 0.45 * thread
    elif one == HORN:
        u = (s - HORN_FROM) / (HORN_TO - HORN_FROM)
        tops = np.array([HORN_FROM] + [a for a, _ in RIDGES] + [HORN_TO], np.float32)
        level = s + 0.0050 * (noise(p, 60, 41, 2) - 0.5)
        j = np.clip(np.searchsorted(tops, level), 1, len(tops) - 1)
        gap = tops[j] - tops[j - 1]
        f = (level - tops[j - 1]) / gap                     # 0 = su un dosso, 1 = sul dosso dopo
        crest = np.exp(-(np.minimum(f, 1 - f) * gap / 0.0050) ** 2)
        hollow = smoothstep(0.24, 0.44, f) * (1 - smoothstep(0.60, 0.80, f))
        crack = np.exp(-(((1 - f) * gap - 0.0062) / 0.0022) ** 2)                   # fessura sotto ogni dosso
        ringed = noise(np.stack([level, np.cos(phi) * 0.010, np.sin(phi) * 0.010], axis=1), 560, 43, 2)      # righe fitte attorno al corno
        fibre = noise(np.stack([np.cos(phi) * 0.02, np.sin(phi) * 0.02, s * 0.12], axis=1), 420, 42, 3)
        cloud = noise(p, 30, 44, 3)
        c = mix((0.058, 0.047, 0.042), (0.185, 0.152, 0.130), np.clip(0.50 * fibre + 0.55 * cloud, 0, 1))
        c = mix(c, (0.390, 0.335, 0.285), 0.55 * crest * smoothstep(0.40, 0.70, noise(p, 65, 46, 2)))        # dossi lucidati
        brown = mix((0.180, 0.108, 0.069), (0.415, 0.268, 0.172), ringed)
        c = mix(c, brown, 0.95 * hollow * smoothstep(0.30, 0.52, 0.65 * noise(p, 48, 45, 3) + 0.35 * ringed))
        c = mix(c, (0.620, 0.440, 0.280), 0.60 * smoothstep(0.72, 0.80, noise(p * np.array((1.0, 1.0, 1.8), np.float32), 130, 49, 2)) * smoothstep(0.1, 0.5, hollow + 0.3 * crest))      # scaglie chiare
        c = c * (1 - 0.60 * crack)[:, None]
        near = u + 0.10 * (noise(p * np.array((1, 1, 0.5), np.float32), 55, 47, 3) - 0.5) + 0.02 * np.cos(phi)
        shade = (0.72 + 0.56 * ringed) * (1 - 0.35 * crack)
        c = mix(c, np.asarray((0.430, 0.205, 0.105)) * shade[:, None], smoothstep(0.72, 0.82, near))        # verso la punta il corno si fa ambra
        c = mix(c, mix((0.560, 0.310, 0.115), (0.860, 0.630, 0.310), ringed) * (0.84 + 0.32 * fibre)[:, None] * (1 - 0.30 * crack)[:, None], smoothstep(0.82, 0.93, near))
        edge = np.minimum(np.minimum(s - COLLARS[0][1], COLLARS[1][0] - s), np.maximum(np.abs(s - sum(WRAPS[0][:2]) / 2) - 0.0080, 0))
        c = c * (1 - 0.70 * np.exp(-np.maximum(edge, 0) / 0.0050))[:, None]
        h = 0.0012 * crest + 0.0005 * ringed - 0.0010 * crack + 0.0003 * fibre
        rr, k = 0.50 - 0.14 * crest + 0.14 * hollow - 0.08 * smoothstep(0.74, 0.9, near), still
    elif one == BRONZE:
        ratio, fleck = swatch("bronze", arc + 0.2, s, 0.16, 1.0)
        old = smoothstep(0.48, 0.76, noise(p, 38, 51, 4))
        c = mix(mix((0.310, 0.222, 0.112), (0.530, 0.400, 0.215), noise(p, 30, 52, 3)), (0.190, 0.135, 0.075), 0.60 * old) * ratio
        h, rr, k = 0.0007 * np.clip(fleck - 1, -0.7, 0.7), 0.44 + 0.22 * old, 0.42 - 0.20 * old
        for s0, s1, near, far in COLLARS:
            here = (s >= s0 - 1e-4) & (s <= s1 + 1e-4)
            free = (s1 - s0) / 2 - 0.0082
            waves = 4 if near > 0.03 else 3
            across, a, pace = s - (s0 + s1) / 2, phi * waves, waves / np.maximum(r, 0.01)
            reach, thick = free * 0.64, free * 0.21
            seen, middle = braid(across, a, pace, reach, thick, 0.0011)
            bead = still - 1
            for top, way in ((math.pi / 2 + math.pi / 3, 1), (math.pi / 2, -1)):   # borchiette nei vuoti lungo i bordi
                off = (np.remainder(a - top + math.pi / 3, math.tau / 3) - math.pi / 3) / pace
                bead = np.maximum(bead, free * 0.13 - np.hypot(off, across - way * free * 0.78))
            band = here & (np.abs(across) < free + 0.0004)
            relief = np.where(band, np.maximum(smoothstep(-0.0006, 0.0007, seen), smoothstep(-0.0005, 0.0005, bead)), 0)
            groove = np.where(seen > 0, np.exp(-((thick - middle) / 0.0006) ** 2), 0)                         # solco nel mezzo di ogni nastro
            c = np.where(band[:, None], mix(c * 0.20, c * 1.25, relief) * (1 - 0.45 * groove)[:, None], c)
            seam = np.exp(-((np.abs(across) - free) / 0.0010) ** 2)
            c = np.where(here[:, None], c * (1 - 0.65 * seam)[:, None], c)
            h = h + np.where(band, 0.0024 * relief - 0.0008 * groove, 0) + np.where(here & ~band, 0.0018, 0)
            rim = here & (np.abs(across) > free + 0.0010)
            c = np.where(rim[:, None], mix(c, (0.700, 0.545, 0.320), 0.55 * smoothstep(0.32, 0.68, noise(p, 70, 53, 2))), c)
    elif one == OAK:
        fibre, cloud = grain(520, 81, 0.03), noise(p, 34, 82, 3)
        c = mix((0.060, 0.050, 0.046), (0.200, 0.165, 0.145), np.clip(0.75 * fibre + 0.35 * cloud - 0.05, 0, 1))
        split = smoothstep(0.66, 0.74, grain(300, 83, 0.02, 2))
        c, h, k, rr = c * (1 - 0.6 * split)[:, None], 0.0009 * fibre - 0.0008 * split, still.copy(), 0.62 - 0.12 * cloud
        back = np.maximum(n / half_deep(s) - 0.62, 0) / 0.38
        c = c * (1 - 0.45 * back)[:, None]                                          # sotto le penne è più buio
        for s0, s1 in PANELS:                               # intreccio di bronzo sui due fianchi, chiuso a punta
            inside = np.minimum(s - s0, s1 - s)
            taper = np.sqrt(np.clip(inside / 0.022, 0, 1))
            pace = math.tau * round((s1 - s0) / 0.066) / (s1 - s0)
            seen, middle = braid(n, (s - s0) * pace, still + pace, 0.0092, 0.0025, 0.0010)
            seen = np.where(inside > 0, np.minimum(seen, 0.0125 * taper - np.abs(n)), -1)
            on = smoothstep(-0.0004, 0.0005, seen)
            near = np.where(inside > 0, np.exp(-(np.maximum(-seen, 0) / 0.0020) ** 2), 0)
            c = c * (1 - 0.70 * near * (1 - on))[:, None]                           # incavo attorno al filo
            metal_c = mix((0.350, 0.262, 0.135), (0.700, 0.560, 0.330), np.clip(0.55 * smoothstep(0.0, 0.0024, seen) + 0.6 * noise(p, 90, 84, 2) - 0.05, 0, 1))
            c = mix(c, metal_c, on)
            h, k, rr = h * (1 - on) + 0.0030 * on * np.sqrt(np.clip(seen / 0.0025, 0, 1)) - 0.0010 * near * (1 - on), np.maximum(k, 0.42 * on), rr * (1 - on) + 0.42 * on
        edge = np.minimum(np.abs(s - COLLARS[0][1]), np.minimum(np.abs(s - COLLARS[1][0]), np.minimum(np.abs(s - COLLARS[1][1]), np.abs(s - COLLARS[2][0]))))
        c = c * (1 - 0.65 * np.exp(-edge / 0.0050))[:, None]
    elif one == STEEL:
        short = s > 1.9
        long_, wide_ = np.where(short, SHORT[1], LONG[1]), np.where(short, SHORT[2], LONG[2])
        u = np.clip((s - np.where(short, 2.0, 1.0)) / long_, 0, 1)
        c, h, rr, k = plume(n, b, u, long_, wide_, p, np.where(short, 1.22, 1.0))
    elif one in (RAVEN, BEAK):
        # qui n = verso il cranio, s = lungo il collo fino alla punta del becco
        ratio, fleck = swatch("bronze", n + 0.4, s + 0.1, 0.16, 1.0)
        old = smoothstep(0.48, 0.76, noise(p, 38, 91, 4))
        bronze = mix(mix((0.310, 0.222, 0.112), (0.560, 0.430, 0.235), noise(p, 30, 92, 3)), (0.190, 0.135, 0.075), 0.60 * old) * ratio
        bh, br, bk = 0.0005 * np.clip(fleck - 1, -0.7, 0.7), 0.44 + 0.20 * old, 0.42 - 0.18 * old
        if one == RAVEN:
            cloud = noise(p, 34, 93, 3)
            fibre = noise(np.stack([n, b, s * 0.06], axis=1), 520, 94, 3)
            c = mix((0.060, 0.050, 0.046), (0.200, 0.165, 0.145), np.clip(0.75 * fibre + 0.35 * cloud - 0.05, 0, 1))
            h, rr, k = 0.0007 * fibre, 0.60 - 0.12 * cloud, still
            # penne del collo: tre file di lingue a punta che scendono verso il braccio, ognuna con la costa e il bordo di bronzo
            turned = np.arctan2(np.abs(b), n)                                       # 0 = nuca, pi = gola
            across, down = turned * 0.0205, 0.0530 + 0.0060 * np.cos(turned) - s
            WIDE, LONG_ = math.pi * 0.0205 / 5, 0.0190
            best, spine_, edge_, depth = still - 1, still.copy(), still.copy(), still.copy()
            for line_ in range(3, -1, -1):                                          # la fila più vicina alla faccia sta sopra
                along = (down - line_ * 0.0150) / LONG_
                x = np.abs((across / WIDE + 0.5 * (line_ % 2)) % 1 - 0.5) * 2       # 0 = costa, 1 = fra una penna e l'altra
                room = np.sqrt(np.clip(1 - np.clip((along - 0.35) / 0.65, 0, 1) ** 1.6, 0, 1)) - x
                inside = (along > 0) & (along < 1) & (room > 0)
                far = np.minimum(room * WIDE / 2, np.where(along > 0.35, (1 - along) * LONG_, 1))
                best = np.where(inside, line_, best)
                spine_ = np.where(inside, np.exp(-(x * WIDE / 2 / 0.0009) ** 2) * smoothstep(0.0, 0.15, along) * smoothstep(1.0, 0.8, along), spine_)
                edge_ = np.where(inside, 1 - smoothstep(0.0004, 0.0015, far), edge_)
                depth = np.where(inside, along, depth)
            on = best >= 0
            c = np.where(on[:, None], c * (0.55 + 0.75 * depth)[:, None], c)
            h = h + np.where(on, 0.0012 * depth + 0.0008 * spine_, 0)
            c = mix(c, bronze * 1.15, 0.88 * edge_ * on)
            k = np.maximum(k, 0.40 * edge_ * on)
            h = h + 0.0009 * edge_ * on
            c = c * (1 - 0.55 * np.exp(-np.maximum(s - 0.017, 0) / 0.0040))[:, None]                                   # ombra del collare
            # occhio: anello di bronzo con una coda sul collo, come gli intagli delle polene
            x, y = s - EYE[0], n - EYE[1]
            ring_ = 0.0013 - np.abs(np.hypot(x, y) - 0.0096)
            tail = 0.0014 - np.abs(y + 0.0030 - 0.10 * x + 9.0 * x ** 2)            # coda che scende sul collo
            tail = np.where(x < -0.0075, np.minimum(tail, (x + 0.0360) * 0.10), -1)
            line_ = np.where(np.abs(b) > 0.006, np.maximum(ring_, tail), -1)
            on = smoothstep(-0.0004, 0.0004, line_)
            near = np.exp(-(np.maximum(-line_, 0) / 0.0016) ** 2)
            c = c * (1 - 0.70 * near * (1 - on))[:, None]
            c = mix(c, bronze * 1.30, on)
            h, rr, k = h * (1 - on) + 0.0022 * on - 0.0008 * near * (1 - on), rr * (1 - on) + 0.42 * on, np.maximum(k, 0.42 * on)
            c = c * (1 - 0.75 * np.exp(-np.maximum(np.hypot(x, y) - 0.0062, 0) / 0.0016) * (np.hypot(x, y) < 0.0085))[:, None]      # fondo dell'orbita
            c = c * (1 - 0.65 * np.exp(-np.maximum(0.0895 - 0.006 * n / 0.020 - s, 0) / 0.0022))[:, None]              # giunta col becco
        else:
            c, h, rr, k = bronze * 1.12, bh, br - 0.05, bk
            up = np.interp(s, [q[0] for q in beak[1:]] + [0.178], [q[1] for q in beak[1:]] + [0.0020])
            mouth = np.abs(n - np.interp(s, (0.084, 0.108, 0.140, 0.160), (-0.0070, -0.0050, -0.0036, -0.0010)))
            gap = np.exp(-(mouth / 0.0011) ** 2) * (s < 0.156)
            c, h = c * (1 - 0.88 * gap)[:, None], h - 0.0016 * gap
            lip = np.exp(-((mouth - 0.0036) / 0.0010) ** 2) * (n > -0.006) * (s < 0.152)
            c, h = c * (1 + 0.45 * lip)[:, None], h + 0.0009 * lip
            ridge = np.exp(-((n - up) / 0.0036) ** 2)
            c = mix(c, (0.780, 0.625, 0.375), 0.55 * ridge)                         # colmo lucidato
            band = np.abs(s + 0.006 * n / 0.020 - 0.0945)                           # cordoncino alla base del becco
            c, h = c * (1 - 0.60 * np.exp(-((band - 0.0042) / 0.0008) ** 2))[:, None], h + 0.0012 * smoothstep(0.0042, 0.0028, band)
            hole = np.hypot((s - 0.1060) / 2.2, n - 0.0075) - 0.0013                # narice
            c, h = mix(c, (0.080, 0.050, 0.032), 1 - smoothstep(-0.0003, 0.0006, hole)), h - 0.0012 * (1 - smoothstep(-0.0003, 0.0008, hole))
    elif one == GEM:
        c = mix((0.130, 0.010, 0.022), (0.420, 0.040, 0.065), smoothstep(0.35, 1.0, 1 - r / 0.0070) * 0.8 + 0.2 * noise(p, 300, 95, 2))
        h, rr, k = still, still + 0.16, still
    elif one == BONE:
        u = (s - 0.796) / (S[-1] - 0.796)
        fibre = grain(420, 61, 0.05)
        c = mix((0.620, 0.505, 0.345), (0.870, 0.770, 0.590), np.clip(0.30 + 0.45 * fibre + 0.35 * noise(p, 40, 62, 3), 0, 1))
        c = mix(c, (0.400, 0.275, 0.165), 0.55 * smoothstep(0.64, 0.86, noise(p * np.array((1, 1, 0.22), np.float32), 150, 63, 3)))      # vene scure
        c = c * (1 - 0.70 * np.exp(-np.maximum(s - COLLARS[1][1], 0) / 0.0075))[:, None]
        h, rr, k = 0.0005 * fibre, 0.46 + 0.12 * fibre, still
    else:
        twist = ((phi / math.tau) + s / (0.0125 if one == CORD else 0.0036)) % 1
        ply = np.abs(2 * twist - 1)
        light, dark = ((0.600, 0.480, 0.345), (0.290, 0.205, 0.135)) if kind == "base" else ((0.360, 0.255, 0.170), (0.135, 0.085, 0.055))
        if one == SERVING:                                  # fasciatura di filo dove si incocca
            light, dark = ((0.290, 0.150, 0.090), (0.105, 0.052, 0.034)) if kind == "base" else ((0.400, 0.090, 0.075), (0.150, 0.030, 0.028))
        c = mix(light, dark, smoothstep(0.35, 1.0, ply)) * (0.85 + 0.3 * noise(p, 200, 71, 2))[:, None]
        h, rr, k = 0.0008 * (1 - ply), still + 0.80, still
    color[m], height[m], rough[m], metal[m] = c, h, rr, k

# --- modello: lo stesso arco, piegato a riposo e teso ------------------------------------------
flat = np.array(bow.verts, np.float64)
fixed = np.array([anchor.get(i, q[2]) for i, q in enumerate(bow.verts)])
halves = np.array([on_cord.get(i, 0) for i in range(len(flat))])


def posed(shape: tuple, middle: np.ndarray) -> np.ndarray:
    where = at(shape, flat[:, 0], flat[:, 1], flat[:, 2], fixed)
    for way, long in zip((1, -1), lengths):                 # le due metà di corda: dal centro al braccio
        m = halves == way
        tie = at(shape, TIED, 0.0, way * STRING_AT)
        along = (tie - middle) / np.linalg.norm(tie - middle)
        out_way = np.cross((0, 1, 0), along * way)
        where[m] = middle + flat[m, 2:3] / long * (tie - middle) + flat[m, 0:1] * out_way + flat[m, 1:2] * np.array((0.0, 1.0, 0.0))
    return where


obj = bow.build(Path(out).stem, "bow", posed(REST, MID_REST), color, height, rough, metal, CREASE)
mesh = obj.data
obj.shape_key_add(name="Basis")
pulled = obj.shape_key_add(name="draw")
pulled.data.foreach_set("co", posed(FULL, MID_FULL).ravel().astype(np.float32))
pulled.value = 0.0
for label, where in (("Grip", (0, 0, 0)), ("Nock", MID_REST), ("NockFull", MID_FULL)):
    point = bpy.data.objects.new(label, None)
    point.location = where
    if label == "Grip":
        point["handle_diameter"] = HANDLE
    bpy.context.scene.collection.objects.link(point)
bpy.context.view_layer.update()
print("TRIS", bow.tris(mesh, ("legno", "legature", "cuoio", "corno", "bronzo", "osso", "corda", "fasciatura", "cordoni", "quercia", "penne", "testa", "becco", "occhi")))
print(f"TENSIONE riposo {-MID_REST[0]:.3f} m, tesa {DRAWN:.2f} m, bracci flessi di {math.degrees(bends[0]):.0f} e {math.degrees(bends[1]):.0f} gradi, corda {sum(lengths):.3f} m")
print(f"STATS tris={len(mesh.loop_triangles)} size_m={obj.dimensions.x:.3f}x{obj.dimensions.y:.3f}x{obj.dimensions.z:.3f} tex={px} pieno={(bow.owner >= 0).mean():.0%} punti_per_metro={np.median(bow.meter[bow.owner >= 0]):.0f}")
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_image_format="AUTO", export_yup=True, export_extras=True, export_morph=True, export_morph_normal=True)
