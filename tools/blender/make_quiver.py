"""Faretre e frecce degli archi, da script e senza crediti: stessi materiali dell'arco a cui vanno (make_bow.py).

Uso (Blender headless), poi slim_model.py --tex 512 (faretra) o 256 (freccia) per la versione da gioco:
  blender --background --factory-startup --python tools/blender/make_quiver.py -- <out.glb> base|horn|raven [--arrow] [--px 1024]

base = cuoio grezzo, corda e doga di tasso; horn = cuoio rosso, bronzo e corno; raven = cuoio vinaccia, bronzo e quercia nera sotto un'ala
chiusa di penne d'acciaio. --arrow = la freccia da sola.
Faretra in piedi lungo Z con sette frecce, fuori verso +Y e schiena verso -Y; il punto Back va sull'osso Chest del PG.
Freccia lungo +Y con la cocca nell'origine: in Godot punta verso -Z. Metri. Concept: weapon_quiver_<variante>_concept_v01.
Ogni pezzo si disegna steso, in (n, b, s): n fuori dalla schiena, b verso la destra del PG, s in su (freccia: dalla cocca alla punta).
"""
import math
import random
import sys
from pathlib import Path

import bpy
import numpy as np
from mathutils import Matrix
from mathutils.geometry import convex_hull_2d

sys.path.insert(0, str(Path(__file__).parent))
from atlas_paint import noise, smoothstep
from long_piece import LongPiece, braid, mix, path, plume, plume_arc, plume_half, ring, rope, swatch

args = sys.argv[sys.argv.index("--") + 1:]
out, kind = args[:2]
alone = "--arrow" in args
px = int(args[args.index("--px") + 1]) if "--px" in args else 1024
base, raven = kind == "base", kind == "raven"
random.seed(11)

HIDE, CAP, INSIDE, WOOD, ROPE, BRONZE, HORN, BONE, SHAFT, THREAD, NOCK, VANE, WORN, PROUD, HEAD, TANG, STEEL, GEM = range(18)
NAMES = ("cuoio", "fondo e orlo", "interno", "doga", "corda", "bronzo", "corno", "osso", "aste", "fili", "cocche", "penne", "penne rotte", "penne chiare", "punta", "codolo", "penne d'acciaio", "granato")
CREASE = {**dict.fromkeys(range(18), 50), HIDE: 80, HORN: 80, ROPE: 80, BRONZE: 34, BONE: 80, SHAFT: 100, THREAD: 80, HEAD: 12, WOOD: 30, STEEL: 20, GEM: 180}
ROPE_DARK, ROPE_LIGHT = (0.300, 0.212, 0.140), (0.680, 0.545, 0.395)
piece = LongPiece()

# --- freccia: s dalla cocca alla punta ----------------------------------------------------------
LENGTH = 0.958                                              # ad arco teso (0,86 pugno-corda) la punta esce appena dal pugno
SHAFT_R = 0.0074
FEATHER = (0.034, 0.205)                                    # penne: da, a
RISE = ((0.205, 0.0070), (0.176, 0.0165), (0.142, 0.0248), (0.104, 0.0302), (0.066, 0.0312), (0.046, 0.0272))      # contorno: s, altezza dall'asta
LEAN = 0.80                                                 # le barbe vanno indietro: metri di s per metro di altezza
SPLIT = 0.118                                               # dove si apre la penna rotta


def vane(part: int, torn: bool = False) -> range:
    """Una penna nel piano dell'asta (n = 0), dal davanti alla cocca; `torn` = con uno spacco."""
    cols = [(s, h) for s, h in RISE]
    if torn:
        cols = [(s, h) for s, h in cols if s > 0.13 or s < 0.10] + [(SPLIT + 0.012, 0.0272), (SPLIT, 0.0135), (SPLIT - 0.003, 0.0292)]
        cols.sort(reverse=True)
    piece.islands += 1
    ids = [[piece.vert(0.0, h0, s0) for h0, s0 in ((0.0040, s + LEAN * h), (h, s))] for s, h in cols]
    ids.append([piece.vert(0.0, 0.0040, FEATHER[0]), piece.vert(0.0, 0.0085, FEATHER[0] - 0.001)])
    first = len(piece.faces)
    for (a, b), (c, d) in zip(ids, ids[1:]):
        piece.faces.append((a, b, d, c))
        piece.parts.append(part)
        piece.corners.append([(piece.islands * 9 + piece.verts[v][2], piece.verts[v][1]) for v in (a, b, d, c)])
    return range(first, len(piece.faces))


def arrow(top: float, sides: int) -> tuple:
    """Asta fino a `top`, fili e cocca; poi le tre penne modello: intera, rotta, chiara."""
    r = SHAFT_R
    stops = np.linspace(0.020, top, max(2, round(top / 0.30) + 1))
    first = len(piece.faces)
    piece.sweep([ring(s, r, r, sides) for s in stops], SHAFT, chop=tuple(range(1, len(stops) - 1)))
    for s0, s1 in ((FEATHER[1] - 0.004, FEATHER[1] + 0.020), (0.022, FEATHER[0] + 0.010)):
        rows = ((s0, r + 0.0022), (s1, r + 0.0022)) if not alone else ((s0, r - 0.001), (s0 + 0.002, r + 0.0024), (s1 - 0.002, r + 0.0024), (s1, r - 0.001))
        piece.sweep([ring(s, q, q, sides) for s, q in rows], THREAD)
    piece.sweep([ring(s, q, q, sides) for s, q in ((0.0, r + 0.0010), (0.024, r + 0.0014))], NOCK, foot=(0.0, 0.0, -0.004))
    return range(first, len(piece.faces)), vane(VANE), vane(WORN, torn=True), vane(PROUD)


def scatter(made: range, moves: list) -> None:
    """Le facce `made` in tutti i posti di `moves`, con la stessa texture."""
    for move in moves[1:]:
        piece.copy(made, move)
    for v in {v for i in made for v in piece.faces[i]}:
        piece.verts[v] = moves[0](*piece.verts[v])


def rolled(turn: float, move=lambda n, b, s: (n, b, s)):
    c, d = math.cos(turn), math.sin(turn)
    return lambda n, b, s: move(n * c - b * d, n * d + b * c, s)


if alone:
    stem, whole, torn, proud = arrow(LENGTH - 0.098, 7)
    scatter(whole, [rolled(math.pi / 2)])
    scatter(torn, [rolled(math.pi / 2 + math.tau / 3)])
    scatter(proud, [rolled(math.pi / 2 - math.tau / 3)])
    # punta: (s del filo, larghezza, s della costola, spessore); metà, poi girata dall'altra parte
    if base:
        BLADE = ((0.860, 0.0085, 0.852, 0.0080), (0.832, 0.0300, 0.858, 0.0080), (0.868, 0.0285, 0.876, 0.0072), (0.906, 0.0200, 0.906, 0.0056), (0.936, 0.0100, 0.936, 0.0034), (LENGTH, 0.0003, LENGTH, 0.0003))
        rows = [ring(s, q, q, 7) for s, q in [(0.812, SHAFT_R - 0.001)] + [(0.813 + 0.0050 * i, SHAFT_R + (0.0046 if i % 2 else 0.0020)) for i in range(9)] + [(0.856, 0.0050)]]
        piece.sweep(rows, TANG)
    elif raven:                                             # lama a foglia con le alette, gorbia di bronzo
        BLADE = ((0.858, 0.0088, 0.850, 0.0104), (0.828, 0.0300, 0.862, 0.0100), (0.866, 0.0262, 0.876, 0.0086), (0.908, 0.0205, 0.908, 0.0064), (0.938, 0.0100, 0.938, 0.0036), (LENGTH, 0.0003, LENGTH, 0.0003))
        piece.sweep([ring(s, q, q, 8) for s, q in ((0.800, 0.0070), (0.801, 0.0132), (0.812, 0.0138), (0.814, 0.0106), (0.850, 0.0112), (0.856, 0.0080))], TANG)
    else:
        BLADE = ((0.856, 0.0110, 0.856, 0.0110), (0.882, 0.0262, 0.882, 0.0160), (0.925, 0.0140, 0.925, 0.0094), (LENGTH, 0.0003, LENGTH, 0.0003))
        piece.sweep([ring(s, q, q, 8) for s, q in ((0.806, 0.0070), (0.807, 0.0142), (0.819, 0.0148), (0.821, 0.0108), (0.854, 0.0124), (0.858, 0.0095))], TANG)
    piece.islands += 1
    first = len(piece.faces)
    ids = [[piece.vert(0.0, -w, s), piece.vert(t, 0.0, sr), piece.vert(0.0, w, s)] for s, w, sr, t in BLADE]
    for low, high in zip(ids, ids[1:]):
        for k in (0, 1):
            f = (low[k], low[k + 1], high[k + 1], high[k])
            piece.faces.append(f)
            piece.parts.append(HEAD)
            piece.corners.append([(piece.islands * 9 + piece.verts[v][2], piece.verts[v][1]) for v in f])
    piece.copy(range(first, len(piece.faces)), rolled(math.pi))
else:
    # --- faretra: s in su, 0 a metà del corpo ----------------------------------------------------
    MOUTH, FLOOR = 0.278, 0.198                             # bocca e fondo scuro da cui escono le frecce
    BODY = ((-0.29, 0.0465, 0.0590), (-0.10, 0.0505, 0.0655), (0.10, 0.0530, 0.0695), (0.28, 0.0565, 0.0740)) if base else ((-0.355, 0.0225, 0.0225), (-0.16, 0.0390, 0.0430), (0.05, 0.0500, 0.0600), (0.28, 0.0555, 0.0700)) if raven else ((-0.12, 0.0500, 0.0590), (0.02, 0.0510, 0.0620), (0.28, 0.0555, 0.0700))
    deep = lambda s: np.interp(s, [r[0] for r in BODY], [r[1] for r in BODY])
    wide = lambda s: np.interp(s, [r[0] for r in BODY], [r[2] for r in BODY])
    skin = lambda phi, s: 1 / np.sqrt((np.cos(phi) / deep(s)) ** 2 + (np.sin(phi) / wide(s)) ** 2)      # raggio del corpo a quell'angolo
    slant = lambda n, k=1.0: -0.022 * k * n / 0.055         # la bocca scende verso fuori
    SIDES = 12

    def tube(marks: tuple, part: int, sides: int = SIDES, dent: float = 0.0, tilt=lambda s: 0.0, **more) -> range:
        """Pelle attorno al corpo: (s, misura rispetto al corpo, millimetri in più)."""
        rows = []
        for s, k, up in marks:
            row = []
            for n, b, _ in ring(s, deep(s) * k + up / 1000, wide(s) * k + up / 1000, sides):
                grow = 1 + dent * (float(noise(np.array([[n * 14, b * 14, s * 9]]), 1.0, 3)[0]) - 0.5)
                row.append((n * grow, b * grow, s + slant(n, tilt(s)), s))
            rows.append(row)
        return piece.sweep(rows, part, **more)

    def hollow(part: int, **more) -> None:
        """Dentro la bocca: parete che scende nel buio e fondo nero da cui escono le aste."""
        tube(((MOUTH, 1.0, 4.5), (MOUTH - 0.002, 1.0, -1), (FLOOR, 0.92, 0)), part, tilt=lambda s: 1.0, **more)
        piece.islands += 1
        rim = [piece.vert(n, b, FLOOR + slant(n)) for n, b, _ in ring(FLOOR, deep(FLOOR) * 0.93, wide(FLOOR) * 0.93, SIDES)]
        middle = piece.vert(0.0, 0.0, FLOOR)
        for k in range(SIDES):
            f = (rim[k], rim[(k + 1) % SIDES], middle)
            piece.faces.append(f)
            piece.parts.append(INSIDE)
            piece.corners.append([(piece.islands * 9 + piece.verts[v][0] * 0.3, piece.verts[v][1] * 0.3) for v in f])

    if base:
        STAVE = (-math.radians(56), 0.0150, 0.0175)         # doga di tasso: angolo attorno alla faretra, spessore, larghezza
        STAVE_AT = lambda s: ((deep(s) + 0.0125) * math.cos(STAVE[0]), (wide(s) + 0.0125) * math.sin(STAVE[0]))
        STITCHES = [-0.128 + 0.0625 * i for i in range(5)]  # punti a croce che chiudono il cuoio
        BANDS = ((-0.206, -0.170, 3), (0.166, 0.204, 3))    # legature: da, a, giri
        tube(((-0.224, 1.0, 0), (-0.150, 1.0, 0), (-0.070, 1.0, 0), (0.020, 1.0, 0), (0.105, 1.0, 0), (0.214, 1.0, 0)), HIDE, dent=0.10)
        tube(((-0.292, 0.66, 0), (-0.284, 0.96, 1), (-0.262, 1.0, 4), (-0.216, 1.0, 4.5), (-0.213, 1.0, 0)), CAP, dent=0.05, foot=(0.0, 0.0, -0.293))
        tube(((0.207, 1.0, 0), (0.210, 1.0, 5), (MOUTH - 0.010, 1.0, 7), (MOUTH, 1.0, 4.5)), CAP, tilt=lambda s: smoothstep(0.200, 0.240, s))
        hollow(CAP)
        ends = (-0.306, -0.298, -0.150, 0.010, 0.170, 0.322, 0.330)
        rows = []
        for i, s in enumerate(ends):
            n0, b0 = STAVE_AT(s)
            size = 0.72 if i in (0, len(ends) - 1) else 1 + 0.12 * math.sin(i * 2.6)
            row = []
            for k in range(6):
                a = math.tau * (k + 0.5) / 6
                u, w = STAVE[1] * size * math.cos(a), STAVE[2] * size * math.sin(a)      # u = fuori dalla faretra
                c, d = math.cos(STAVE[0]), math.sin(STAVE[0])
                row.append((n0 + u * c - w * d, b0 + u * d + w * c, s, u, w, s))
            rows.append(row)
        n0, b0 = STAVE_AT(ends[0])
        n1, b1 = STAVE_AT(ends[-1])
        piece.sweep(rows, WOOD, foot=(n0, b0, ends[0] - 0.004), tip=(n1, b1, ends[-1] + 0.004))

        def girdle(s: float, up: float, count: int) -> list:
            """Anello di corda teso attorno a corpo e doga insieme, `up` metri fuori; si dipinge come un giro tondo."""
            sn, sb = STAVE_AT(s)
            spots = [(deep(s) * math.cos(a), wide(s) * math.sin(a)) for a in np.linspace(0, math.tau, 40, endpoint=False)]
            spots += [(sn + 0.0160 * math.cos(a), sb + 0.0160 * math.sin(a)) for a in np.linspace(0, math.tau, 10, endpoint=False)]
            hull = np.array([spots[i] for i in convex_hull_2d(spots)])
            hull += up * (hull - hull.mean(0)) / np.linalg.norm(hull - hull.mean(0), axis=1, keepdims=True)
            hull = np.roll(hull, -int(np.argmin(hull[:, 0])), axis=0)
            if hull[1, 1] > hull[0, 1]:                     # stesso verso di ring()
                hull = np.vstack([hull[:1], hull[:0:-1]])
            loop = np.vstack([hull, hull[:1]])
            far = np.append(0, np.cumsum(np.linalg.norm(np.diff(loop, axis=0), axis=1)))
            r = far[-1] / math.tau
            return [(float(np.interp(far[-1] * k / count, far, loop[:, 0])), float(np.interp(far[-1] * k / count, far, loop[:, 1])), s + 0.0022 * math.sin(math.tau * k / count + s * 40), -r * math.cos(math.tau * k / count), -r * math.sin(math.tau * k / count), s) for k in range(count)]

        for s0, s1, turns in BANDS:
            steps = turns * 2
            piece.sweep([girdle(s0 + (s1 - s0) * i / steps, 0.0 if i in (0, steps) else 0.0035 + 0.0050 * (i % 2), 13) for i in range(steps + 1)], ROPE)
    else:
        COLLARS = ((0.030, 0.092), (0.212, MOUTH)) if raven else ((-0.112, -0.040), (0.212, MOUTH))      # fasce di bronzo: da, a
        WIRES = (0.122, 0.152, 0.182) if raven else (0.026, 0.080, 0.134)      # giri di filo sul cuoio
        HORN_FROM, HORN_TO = -0.100, -0.372                 # corno: dalla fascia in giù
        tube(((0.085, 1.0, 0), (0.150, 1.0, 1), (0.220, 1.0, 0)) if raven else ((-0.050, 1.0, 0), (0.030, 1.0, 1), (0.120, 1.0, 1), (0.220, 1.0, 0)), HIDE, dent=0.03)
        for s0, s1 in COLLARS:
            top = s1 == MOUTH
            tilt = (lambda s: smoothstep(0.212, 0.245, s)) if top else (lambda s: 0.0)
            marks = ((s0, 1.0, -4), (s0 + 0.001, 1.0, 7.5), (s0 + 0.008, 1.0, 7.5), (s0 + 0.009, 1.0, 4.5), (s1 - 0.009, 1.0, 4.5), (s1 - 0.008, 1.0, 7.5), (s1 - 0.001, 1.0, 7.5), (s1, 1.0, 4.5 if top else -4))
            tube(marks, BRONZE, tilt=tilt, dense=1.35)
        hollow(BRONZE, dense=1.35)
        if raven:
            # quercia nera fino al puntale di bronzo, coperta da un'ala chiusa: tre file di penne d'acciaio che pendono dal collare
            tube(((-0.330, 1.0, 0), (-0.160, 1.0, 0), (0.036, 1.0, 0)), WOOD)
            piece.sweep([ring(s, q, q, 9) for s, q in ((-0.372, 0.0120), (-0.352, 0.0205), (-0.348, 0.0262), (-0.338, 0.0272), (-0.334, 0.0250), (-0.312, 0.0262), (-0.308, 0.0300), (-0.300, 0.0300), (-0.299, 0.0240))], BRONZE, dense=1.35, foot=(0.0, 0.0, -0.392))
            PLUMES = ((1.0, 0.145, 0.0225), (2.0, 0.185, 0.0240), (3.0, 0.262, 0.0250))                      # dove si disegna, lunghezza, mezza larghezza
            ROWS = ((0.037, (-80, -48, -16, 16, 48, 80), 0.0030, 0.12, 0.05), (-0.045, (-68, -34, 0, 34, 68), 0.0034, 0.08, 0.16), (-0.130, (-56, -28, 0, 28, 56), 0.0026, 0.05, 0.36))      # attacco, angoli, stacco dal legno, quanto si alza la punta, quanto si apre a coda

            def hung(start: float, root: float, angle: float, lift: float, rise: float, fan: float, odd: int):
                a = math.radians(angle)
                far = float(skin(np.float64(a), root)) + lift + 0.0022 * odd
                out = np.array((math.cos(a), math.sin(a)))
                side = np.array((-out[1], out[0]))

                def move(w, t, l):
                    l, open_ = (l - start) * (1 - 0.6 * fan * (angle / 60) ** 2), fan * angle / 60      # le laterali più corte: coda a cuneo
                    n, b = out * (far + t + (rise - 0.05) * l) + side * (w + open_ * l)
                    return n, b, root - l + open_ * w
                return move

            for (start, long, wide_), (root, angles, *how) in zip(PLUMES, ROWS):
                rows = []
                for u in (0.0, 0.22, 0.50, 0.78):
                    half, off = plume_half(u) * wide_, plume_arc(u) * long
                    rows.append([(off - half, 0.0, start + u * long), (off + half, 0.0, start + u * long), (off, 0.0050 * (1 - 0.7 * u), start + u * long)])
                made = piece.sweep(rows, STEEL, tip=(plume_arc(1.0) * long, 0.0, start + long))
                own = {v for i in made for v in piece.faces[i]}
                for i, angle in list(enumerate(angles))[1:]:
                    piece.copy(made, hung(start, root, angle, *how, i % 2))
                first = hung(start, root, angles[0], *how, 0)
                for v in own:
                    piece.verts[v] = first(*piece.verts[v])
            # granato in mezzo al collare, come gli occhi dei corvi
            GEM_AT = (deep(0.061) + 0.0045, 0.061)
            dome = [[(q * 0.0135 * k, w * 0.0155 * k, h) for q, w, _ in ring(h, 1.0, 1.0, 9)] for k, h in ((1.0, 5.0), (0.92, 5.0045), (0.55, 5.0082))]
            made = piece.sweep(dome, GEM, tip=(0.0, 0.0, 5.0095))
            for v in {v for i in made for v in piece.faces[i]}:
                y, z, h = piece.verts[v]
                piece.verts[v] = (GEM_AT[0] + h - 5.0, y, GEM_AT[1] + z)
        else:
            # corno: anelli di crescita, più fitti e bassi verso la punta
            size = lambda s: float(np.interp((HORN_FROM - s) / (HORN_FROM - HORN_TO), (0, 0.35, 0.75, 1), (0.0545, 0.0480, 0.0320, 0.0200)))
            RIDGES, s = [], HORN_FROM - 0.030
            while s > HORN_TO + 0.045:
                u = (HORN_FROM - s) / (HORN_FROM - HORN_TO)
                RIDGES.append((s, (0.0046 * (1 - u) + 0.0012) * random.choice((0.75, 0.9, 1.0, 1.3))))
                s -= (0.0105 * (1 - u) + 0.0225) * random.uniform(0.82, 1.2)
            marks = [(HORN_FROM, 0.0)]
            for (s, high), (after, _) in zip(RIDGES, RIDGES[1:] + [(HORN_TO + 0.028, 0.0)]):
                marks += [(s, high), ((s + after) / 2, -0.0008)]
            marks += [(HORN_TO + 0.028, 0.0), (HORN_TO, 0.0)]
            rows = []
            for s, high in marks[::-1]:
                rows.append([(n * (size(s) * 0.95 + high), b * (size(s) * 1.04 + high), s + (0.004 * n if high > 0 else 0.0), s) for n, b, _ in ring(s, 1.0, 1.0, 9)])
            piece.sweep(rows, HORN, chop=(len(rows) // 2 + 1,))
            r = lambda s, q: ring(s, q, q, 9)
            piece.sweep([r(s, q) for s, q in ((-0.392, 0.0150), (-0.391, 0.0222), (-0.386, 0.0232), (-0.370, 0.0246), (-0.365, 0.0240), (-0.364, 0.0170))], BRONZE, dense=1.35)
            piece.sweep([ring(s, q, q, 7) for s, q in ((-0.462, 0.0046), (-0.438, 0.0094), (-0.412, 0.0135), (-0.386, 0.0162))], BONE, foot=(0.0, 0.0, -0.482))

    # frecce: dove escono dalla bocca (n, b), dove arriva la cocca (n, b, metri sopra la bocca), giro attorno all'asta
    HELD = (((0.006, -0.044), (0.012, -0.104, 0.262), 0.3), ((0.026, -0.022), (0.054, -0.052, 0.308), 1.4), ((-0.014, -0.012), (0.000, -0.012, 0.338), 0.9), ((0.028, 0.018), (0.072, 0.034, 0.278), 2.1),
            ((-0.014, 0.026), (0.006, 0.058, 0.314), 0.1), ((0.010, 0.046), (0.030, 0.108, 0.286), 1.8), ((0.036, -0.002), (0.098, -0.010, 0.232), 0.6))
    PALE = (1, 5) if base else (0, 3)                       # frecce con le penne chiare (rosse nel corno, grigio acciaio nel corvo)

    def planted(mouth: tuple, nock: tuple, roll: float):
        at = np.array((nock[0], nock[1], MOUTH + nock[2]))
        s = np.array((*mouth, MOUTH - 0.02)) - at
        s /= np.linalg.norm(s)
        n = np.cross(s, (math.sin(roll), math.cos(roll), 0.0))
        n /= np.linalg.norm(n)
        b = np.cross(s, n)
        return lambda x, y, z: tuple(at + x * n + y * b + z * s)

    stem, whole, torn, proud = arrow(0.40, 5)
    moves = [planted(*spot) for spot in HELD]
    fan = {whole: [], torn: [], proud: []}
    for i, move in enumerate(moves):
        for k in range(3):
            fan[proud if i in PALE else torn if (i + k) % 3 == 0 else whole].append(rolled(math.tau * k / 3, move))
    scatter(stem, moves)
    for made, places in fan.items():
        scatter(made, places)

# --- texture: si dipinge il pezzo steso ----------------------------------------------------------
bpy.ops.wm.read_factory_settings(use_empty=True)
piece.unwrap(px, {BRONZE: 1.35})
color, height = np.zeros((px, px, 3), np.float32), np.zeros((px, px), np.float32)
rough, metal = np.full((px, px), 0.6, np.float32), np.zeros((px, px), np.float32)


def bronze(p: np.ndarray, arc: np.ndarray, s: np.ndarray) -> tuple:
    ratio, fleck = swatch("bronze", arc + 0.2, s, 0.16, 1.0)
    old = smoothstep(0.48, 0.76, noise(p, 38, 51, 4))
    c = mix(mix((0.310, 0.222, 0.112), (0.530, 0.400, 0.215), noise(p, 30, 52, 3)), (0.190, 0.135, 0.075), 0.60 * old) * ratio
    return c, 0.0007 * np.clip(fleck - 1, -0.7, 0.7), 0.44 + 0.22 * old, 0.42 - 0.20 * old


def cracked(c: np.ndarray, h: np.ndarray, p: np.ndarray, lip: tuple, dark: tuple) -> tuple:
    """Cuoio secco che si apre: crepe lungo una linea di livello del rumore, solo a chiazze."""
    line = np.abs(noise(p * np.array((1.0, 1.0, 0.62), np.float32), 30, 26, 4) - 0.5)
    where = smoothstep(0.52, 0.66, noise(p, 21, 27, 2))
    split = (1 - smoothstep(0.004, 0.016, line)) * where
    c = mix(c, lip, 0.40 * np.exp(-((line - 0.030) / 0.012) ** 2) * where)
    return mix(c, dark, 0.88 * split), h - 0.0016 * split


for one in sorted(set(piece.parts)):
    m = piece.part == one
    n, b, s = piece.spot[m].T
    p = np.stack([n, b, s], axis=1)
    phi, r = np.arctan2(b, n), np.hypot(n, b)
    arc = phi * r                                           # metri attorno al pezzo, 0 = fuori dalla schiena
    still = np.zeros(len(s), np.float32)
    streak = lambda scale, seed, long=0.03, octaves=3: noise(np.stack([n, b, s * long], axis=1), scale, seed, octaves)      # macchie tirate lungo s
    k = still
    if one in (HIDE, CAP):
        ratio, fleck = swatch("leather", arc + 0.31, s + 0.7, 0.16, 1.1)
        worn = noise(p, 26, 24, 3)
        scuff = smoothstep(0.62, 0.80, noise(p, 52, 25, 3))
        h, rr = 0.0009 * np.clip(fleck - 1, -0.6, 0.6), 0.66 - 0.14 * worn
        if one == HIDE and base:
            c = mix((0.330, 0.185, 0.118), (0.620, 0.400, 0.270), smoothstep(0.18, 0.85, worn)) * ratio ** 0.7
            c = mix(c, (0.660, 0.470, 0.335), 0.45 * scuff)
            fold = smoothstep(0.58, 0.75, noise(np.stack([n * 0.35, b * 0.35, s], axis=1), 75, 28, 2))                         # grinze di traverso
            c, h = c * (1 - 0.30 * fold)[:, None], h - 0.0012 * fold
            flap = arc - 0.0022 - 0.0024 * (noise(np.stack([s * 0, s * 0, s], axis=1), 60, 29, 2) - 0.5)                       # i due lembi si accavallano sotto i punti
            c = c * (1 - 0.85 * np.exp(-(flap / 0.0016) ** 2) - 0.35 * np.exp(-(np.maximum(flap, 0) / 0.0060) ** 2) * (flap > 0))[:, None]
            h = h + 0.0022 * smoothstep(0.0008, -0.0008, flap)
            c, h = cracked(c, h, p, (0.660, 0.470, 0.335), (0.080, 0.038, 0.026))
            for at in STITCHES:
                for way in (1, -1):
                    ends = ((at - 0.0175, -0.0170 * way), (at + 0.0175, 0.0170 * way))
                    d, u = path(ends, s, arc - 0.001)
                    side = ((s - at) * 0.0170 * way - (arc - 0.001) * 0.0175) / math.hypot(0.0170, 0.0175)
                    c = c * (1 - 0.60 * np.exp(-(np.maximum(d - 0.0030, 0) / 0.0030) ** 2))[:, None]
                    hole = np.minimum(np.hypot(s - ends[0][0], arc - 0.001 - ends[0][1]), np.hypot(s - ends[1][0], arc - 0.001 - ends[1][1]))
                    c = mix(c, (0.055, 0.028, 0.020), 1 - smoothstep(0.0036, 0.0052, hole))
                    cord, lift = rope(u * 0.0488, np.clip(side / 0.0074, -0.5, 0.5), p, still + at + way, ROPE_DARK, ROPE_LIGHT)
                    on = (1 - smoothstep(0.0032, 0.0038, np.abs(side))) * (1 - smoothstep(0.0, 0.0022, d - np.abs(side))) * smoothstep(0.0, 0.10, np.minimum(u, 1 - u) + 0.05)
                    c, h = mix(c, cord * 1.05, on), h * (1 - on) + (0.0022 + 1.3 * lift) * on
            touch = np.minimum(np.abs(s - BANDS[0][1]), np.abs(s - BANDS[1][0]))
            c = c * (1 - 0.60 * np.exp(-touch / 0.0075))[:, None]
            stave = np.abs(np.remainder(phi - STAVE[0] + math.pi, math.tau) - math.pi) * r
            c = c * (1 - 0.62 * np.exp(-(np.maximum(stave - 0.010, 0) / 0.0100) ** 2))[:, None]                                # ombra della doga
        elif one == HIDE:
            c = mix(*(((0.170, 0.030, 0.052), (0.390, 0.090, 0.130)) if raven else ((0.185, 0.034, 0.038), (0.410, 0.100, 0.094))), worn) * ratio
            c = mix(c, np.clip(c * 1.55 + 0.02, 0, 0.8), 0.55 * scuff)
            c, h = cracked(c, h, p, (0.560, 0.200, 0.170), (0.070, 0.018, 0.018))
            for at in WIRES:                                # filo di bronzo che stringe il cuoio
                off = np.abs(s - at - 0.0040 * np.sin(phi + at * 60))
                c = c * (1 - 0.70 * np.exp(-(np.maximum(off - 0.0026, 0) / 0.0040) ** 2))[:, None]
                thread = 1 - smoothstep(0.0024, 0.0030, off)
                c = mix(c, mix((0.340, 0.245, 0.130), (0.720, 0.570, 0.340), np.sqrt(np.clip(1 - (off / 0.0030) ** 2, 0, 1)) * (0.6 + 0.4 * noise(p, 160, 28, 2))), thread)
                h = h * (1 - thread) + 0.0036 * np.sqrt(np.clip(1 - (off / 0.0030) ** 2, 0, 1)) * thread
                rr, k = np.where(thread > 0.5, 0.42, rr), np.maximum(k, 0.45 * thread)
            touch = np.minimum(np.abs(s - COLLARS[0][1]), np.abs(s - COLLARS[1][0]))
            c = c * (1 - 0.68 * np.exp(-touch / 0.0075))[:, None]
        else:                                               # fondo e orlo: cuoio più scuro e spesso
            c = mix((0.135, 0.062, 0.044), (0.325, 0.165, 0.108), smoothstep(0.15, 0.85, worn)) * ratio
            c = mix(c, (0.480, 0.290, 0.195), 0.45 * scuff)
            lip = np.exp(-((s - MOUTH + 0.006) / 0.0065) ** 2) + np.exp(-((s + 0.282) / 0.0080) ** 2)
            c = mix(c, (0.560, 0.355, 0.240), 0.55 * np.clip(lip, 0, 1) * smoothstep(0.30, 0.70, noise(p, 70, 31, 3)))         # spigoli consumati
            for at in (-0.226, 0.222):                      # cucitura lungo il bordo
                along = np.abs((arc / 0.0135) % 1 - 0.5) * 2
                stitch = (1 - smoothstep(0.0011, 0.0019, np.abs(s - at))) * (1 - smoothstep(0.52, 0.66, along))
                c = c * (1 - 0.45 * np.exp(-((s - at) / 0.0034) ** 2))[:, None]
                c, h = mix(c, (0.600, 0.470, 0.330), 0.92 * stitch), h + 0.0014 * stitch - 0.0008 * np.exp(-((s - at) / 0.0030) ** 2)
            inner = (s > FLOOR - 0.001) & (r < skin(phi, s) + 0.0008)
            c = np.where(inner[:, None], c * (0.10 + 0.75 * smoothstep(FLOOR + 0.02, MOUTH, s))[:, None], c)
            c = c * (1 - 0.55 * np.exp(-np.abs(s - 0.210) / 0.0060) * (s > 0.2095))[:, None]
    elif one == INSIDE:
        c, h, rr = np.full((len(s), 3), (0.030, 0.020, 0.016), np.float32), still, still + 0.95
    elif one == WOOD and raven:                             # quercia nera, più buia sotto le penne
        fibre, cloud = streak(520, 81), noise(p, 34, 82, 3)
        c = mix((0.060, 0.050, 0.046), (0.200, 0.165, 0.145), np.clip(0.75 * fibre + 0.35 * cloud - 0.05, 0, 1)) * (0.55 + 0.45 * smoothstep(1.2, 1.7, np.abs(phi)))[:, None]
        c = c * (1 - 0.65 * np.exp(-np.minimum(np.abs(s - 0.030), np.abs(s + 0.300)) / 0.0060))[:, None]
        h, rr = 0.0009 * fibre, 0.62 - 0.12 * cloud
    elif one == STEEL:
        row = np.clip(np.floor(s + 0.002).astype(int) - 1, 0, 2)
        start, long_, wide_ = (np.array([q[i] for q in PLUMES])[row] for i in range(3))
        c, h, rr, k = plume(n, b, np.clip((s - start) / long_, 0, 1), long_, wide_, p, np.array((1.25, 1.08, 0.92))[row])
    elif one == GEM:
        c = mix((0.130, 0.010, 0.022), (0.420, 0.040, 0.065), smoothstep(0.30, 1.0, 1 - np.hypot(n, b) / 0.0150) * 0.8 + 0.2 * noise(p, 300, 95, 2))
        h, rr = still, still + 0.16
    elif one == WOOD:                                       # doga: alburno chiaro fuori, durame rosso verso il cuoio (n = fuori dalla faretra)
        vein, thin = streak(230, 3), streak(640, 4, octaves=2)
        lean = STAVE[0] - math.radians(8)                   # la linea fra i due legni guarda chi sta dietro: chiaro a sinistra, rosso verso il cuoio
        q = -(n * math.sin(lean) + b * math.cos(lean)) / STAVE[2] + 0.70 * (noise(np.stack([s * 0, s * 0, s], axis=1), 13, 6, 3) - 0.5) + 0.35 * (vein - 0.5)
        pale = smoothstep(-0.10, 0.02, q)
        sap = mix((0.505, 0.370, 0.255), (0.790, 0.625, 0.455), np.clip(0.50 * vein + 0.62 * thin + 0.02, 0, 1))
        heart = mix((0.225, 0.108, 0.066), (0.500, 0.275, 0.170), smoothstep(0.15, 0.85, 0.60 * vein + 0.45 * thin))
        c = mix(heart, sap, pale) * (0.86 + 0.28 * noise(p, 16, 8, 2))[:, None] * (1 - 0.45 * np.exp(-((q + 0.04) / 0.10) ** 2))[:, None]
        torn = smoothstep(0.66, 0.72, noise(p * np.array((1, 1, 0.45), np.float32), 48, 33, 3))                                # schegge saltate
        c = mix(c, heart * 1.15, 0.90 * torn)
        touch = still + 1
        for s0, s1, _ in BANDS:
            touch = np.minimum(np.maximum(np.maximum(s0 - s, s - s1), 0), touch)
        c = c * (1 - 0.60 * np.exp(-touch / 0.0065))[:, None]
        c = np.where((np.minimum(s + 0.306, 0.330 - s) < 0.0012)[:, None], c * 0.72, c)                                        # teste tagliate
        h, rr = 0.0008 * thin + 0.0007 * vein - 0.0012 * torn, 0.70 - 0.10 * vein
    elif one == ROPE:
        turn = still.copy()
        for s0, s1, turns in BANDS:
            turn = np.where((s > s0 - 0.002) & (s < s1 + 0.002), (s - s0) / (s1 - s0) * turns, turn)
        c, h = rope(arc + 0.031 * np.floor(turn), np.clip(turn, 0, None) % 1 - 0.5, p, np.floor(turn) * 0.7, ROPE_DARK, ROPE_LIGHT)
        rr = still + 0.86
    elif one == BRONZE:
        c, h, rr, k = bronze(p, arc, s)
        for s0, s1 in COLLARS:
            here = (s >= s0 - 1e-4) & (s <= s1 + 1e-4) & (r > skin(phi, s) + 0.0010)
            free, waves = (s1 - s0) / 2 - 0.0092, 4
            across, a, pace = s - (s0 + s1) / 2, phi * waves, waves / np.maximum(r, 0.02)
            thick = free * 0.21
            seen, middle = braid(across, a, pace, free * 0.64, thick, 0.0013)
            bead = still - 1
            for top, way in ((math.pi / 2 + math.pi / 3, 1), (math.pi / 2, -1)):     # borchiette nei vuoti lungo i bordi
                off = (np.remainder(a - top + math.pi / 3, math.tau / 3) - math.pi / 3) / pace
                bead = np.maximum(bead, free * 0.13 - np.hypot(off, across - way * free * 0.78))
            band = here & (np.abs(across) < free + 0.0004)
            relief = np.where(band, np.maximum(smoothstep(-0.0007, 0.0009, seen), smoothstep(-0.0006, 0.0006, bead)), 0)
            groove = np.where(seen > 0, np.exp(-((thick - middle) / 0.0008) ** 2), 0)
            c = np.where(band[:, None], mix(c * 0.20, c * 1.25, relief) * (1 - 0.45 * groove)[:, None], c)
            c = np.where(here[:, None], c * (1 - 0.65 * np.exp(-((np.abs(across) - free) / 0.0012) ** 2))[:, None], c)
            h = h + np.where(band, 0.0028 * relief - 0.0009 * groove, 0) + np.where(here & ~band, 0.0018, 0)
            rim = here & (np.abs(across) > free + 0.0012)
            c = np.where(rim[:, None], mix(c, (0.700, 0.545, 0.320), 0.55 * smoothstep(0.32, 0.68, noise(p, 70, 53, 2))), c)
        inner = (s > FLOOR - 0.001) & (r < skin(phi, s) + 0.0008)
        c = np.where(inner[:, None], c * (0.10 + 0.60 * smoothstep(FLOOR + 0.02, MOUTH, s))[:, None], c)
        if raven:                                           # castone attorno al granato
            off = np.hypot((s - GEM_AT[1]), arc) * (n > 0) + (n <= 0)
            seat = smoothstep(0.0205, 0.0192, off)
            c = mix(c, np.asarray((0.560, 0.430, 0.235)) * (0.75 + 0.5 * noise(p, 90, 96, 2))[:, None], seat)
            c = c * (1 - 0.70 * np.exp(-((off - 0.0212) / 0.0012) ** 2))[:, None] * (1 - 0.60 * smoothstep(0.0165, 0.0150, off))[:, None]
            h = h * (1 - seat) + 0.0032 * seat
        small = (s < HORN_TO + 0.02) & (not raven)          # anello sulla punta: due solchi
        c = np.where(small[:, None], c * (1 - 0.70 * np.exp(-((np.abs(s + 0.3785) - 0.0062) / 0.0013) ** 2))[:, None], c)
    elif one == HORN:
        u = (HORN_FROM - s) / (HORN_FROM - HORN_TO)
        tops = np.array([HORN_FROM] + [a for a, _ in RIDGES] + [HORN_TO], np.float32)
        level = s + 0.0060 * (noise(p, 45, 41, 2) - 0.5)
        j = np.clip(np.searchsorted(-tops, -level), 1, len(tops) - 1)
        gap = tops[j - 1] - tops[j]
        f = (tops[j - 1] - level) / gap                     # 0 = su un dosso, 1 = sul dosso dopo, verso la punta
        crest = np.exp(-(np.minimum(f, 1 - f) * gap / 0.0058) ** 2)
        hollow = smoothstep(0.24, 0.44, f) * (1 - smoothstep(0.60, 0.80, f))
        crack = np.exp(-(((1 - f) * gap - 0.0072) / 0.0026) ** 2)
        ringed = noise(np.stack([level, np.cos(phi) * 0.010, np.sin(phi) * 0.010], axis=1), 420, 43, 2)
        fibre = noise(np.stack([np.cos(phi) * 0.02, np.sin(phi) * 0.02, s * 0.12], axis=1), 420, 42, 3)
        c = mix((0.058, 0.047, 0.042), (0.185, 0.152, 0.130), np.clip(0.50 * fibre + 0.55 * noise(p, 24, 44, 3), 0, 1))
        c = mix(c, (0.390, 0.335, 0.285), 0.55 * crest * smoothstep(0.40, 0.70, noise(p, 48, 46, 2)))
        c = mix(c, mix((0.180, 0.108, 0.069), (0.415, 0.268, 0.172), ringed), 0.95 * hollow * smoothstep(0.30, 0.52, 0.65 * noise(p, 36, 45, 3) + 0.35 * ringed))
        c = c * (1 - 0.60 * crack)[:, None]
        near = u + 0.10 * (noise(p, 40, 47, 3) - 0.5) + 0.02 * np.cos(phi)
        shade = (0.72 + 0.56 * ringed) * (1 - 0.35 * crack)
        c = mix(c, np.asarray((0.430, 0.205, 0.105)) * shade[:, None], smoothstep(0.52, 0.68, near))                           # verso la punta il corno si fa ambra
        c = mix(c, mix((0.590, 0.335, 0.130), (0.840, 0.600, 0.290), 0.25 + 0.5 * ringed) * (0.90 + 0.20 * fibre)[:, None] * (1 - 0.30 * crack)[:, None], smoothstep(0.68, 0.88, near))
        c = c * (1 - 0.70 * np.exp(-np.minimum(np.abs(s - COLLARS[0][0]), np.abs(s + 0.364)) / 0.0070))[:, None]
        h, rr = 0.0014 * crest + 0.0006 * ringed - 0.0012 * crack, 0.50 - 0.14 * crest + 0.14 * hollow - 0.08 * smoothstep(0.55, 0.8, near)
    elif one == BONE:
        fibre = streak(420, 61, 0.05)
        c = mix((0.620, 0.505, 0.345), (0.870, 0.770, 0.590), np.clip(0.30 + 0.45 * fibre + 0.35 * noise(p, 40, 62, 3), 0, 1))
        c = c * (1 - 0.65 * np.exp(-np.maximum(-0.392 - s, 0) / 0.0085))[:, None]
        h, rr = 0.0005 * fibre, 0.46 + 0.12 * fibre
    elif one == SHAFT:
        fibre = streak(700, 71, 0.02)
        c = mix((0.480, 0.320, 0.190), (0.780, 0.585, 0.385), smoothstep(0.2, 0.8, fibre)) if base else mix((0.085, 0.050, 0.036), (0.255, 0.155, 0.104), smoothstep(0.2, 0.8, fibre))
        c = c * (0.82 + 0.36 * noise(np.stack([s * 0, s * 0, s], axis=1), 22, 72, 2))[:, None]
        if alone:
            c = c * (1 - 0.55 * np.exp(-np.abs(s - 0.808) / 0.0080))[:, None]
        else:                                               # giù nella bocca, al buio
            c = c * (1 - 0.80 * smoothstep(0.225, 0.345, s))[:, None]
        h, rr = 0.0003 * fibre, still + 0.72
    elif one == THREAD:
        wound = np.abs(2 * (((s + phi / math.tau * 0.0034) / 0.0034) % 1) - 1)
        dark, light = (ROPE_DARK, ROPE_LIGHT) if base else ((0.150, 0.026, 0.044), (0.420, 0.095, 0.135)) if raven else ((0.150, 0.030, 0.028), (0.420, 0.095, 0.080))
        c = mix(light, dark, smoothstep(0.30, 1.0, wound)) * (0.85 + 0.3 * noise(p, 200, 73, 2))[:, None]
        h, rr = 0.0009 * (1 - wound), still + 0.80
    elif one == NOCK:
        fibre = streak(500, 74, 0.05)
        c = mix((0.250, 0.142, 0.086), (0.470, 0.290, 0.185), fibre) if base else mix((0.620, 0.505, 0.345), (0.880, 0.780, 0.600), fibre)
        if raven:
            c, _, rr, k = bronze(p, arc, s)
        slot = (1 - smoothstep(0.0012, 0.0021, np.abs(b))) * (1 - smoothstep(0.0085, 0.0100, s))
        c, h, rr = mix(c, (0.040, 0.026, 0.020), 0.95 * slot), 0.0002 * fibre - 0.0016 * slot, rr if raven else still + 0.62
    elif one in (VANE, WORN, PROUD):                        # b = altezza dall'asta
        barb = s + LEAN * b                                 # uguale lungo una barba
        fine = noise(np.stack([barb, b * 0.02, still + one], axis=1), 900, 75 + one, 2)
        clump = noise(np.stack([barb, b * 0.05, still + one], axis=1), 170, 78 + one, 2)
        if base:
            dark, light = ((0.250, 0.180, 0.120), (0.640, 0.530, 0.385)) if one != PROUD else ((0.560, 0.450, 0.310), (0.880, 0.755, 0.560))
            bars = smoothstep(0.30, 0.70, 0.5 + 0.5 * np.sin(math.tau * (barb + 0.006 * clump) / 0.0205)) if one != PROUD else still + 0.75
            c = mix(dark, light, 0.25 + 0.65 * bars)
        else:
            dark, light = ((0.036, 0.036, 0.046), (0.135, 0.140, 0.165)) if one != PROUD else ((0.190, 0.030, 0.030), (0.450, 0.095, 0.082))
            if raven:                                       # tinte calde: all'ombra il cielo le tira già verso il blu
                dark, light = ((0.044, 0.037, 0.033), (0.158, 0.136, 0.120)) if one != PROUD else ((0.250, 0.212, 0.178), (0.590, 0.510, 0.430))
            c = mix(dark, light, clump)
        c = c * (0.62 + 0.50 * fine + 0.26 * clump)[:, None]
        for at in {VANE: (0.074, 0.151), WORN: (0.060, 0.150), PROUD: (0.090, 0.128)}[one]:                    # dove le barbe si staccano
            gap = np.abs(barb - at - 0.021) + 0.010 * smoothstep(0.019, 0.010, b)
            c = mix(c, (0.045, 0.034, 0.028), 0.85 * (1 - smoothstep(0.0004, 0.0014, gap)))
        c = c * (0.62 + 0.38 * smoothstep(0.0070, 0.0140, b))[:, None]
        quill = 1 - smoothstep(0.0084, 0.0094, b)
        c = mix(c, (0.560, 0.450, 0.320) if base else (0.200, 0.150, 0.120), quill)
        h, rr = 0.0007 * fine + 0.0012 * quill, still + (0.86 if base else 0.78)
    elif one == HEAD:
        ratio, fleck = swatch("bronze" if kind == "horn" else "iron", b + 0.3, s, 0.10, 1.1)
        width = np.interp(s, [r[0] for r in BLADE[kind != "horn":]], [r[1] for r in BLADE[kind != "horn":]])
        edge = np.clip(width - np.abs(b), 0, None)
        if kind != "horn":
            c = mix((0.150, 0.142, 0.138), (0.330, 0.315, 0.300), noise(p, 90, 81, 3)) * ratio
            c = mix(c, (0.640, 0.620, 0.590), 0.85 * np.exp(-(edge / 0.0024) ** 2) + 0.45 * np.exp(-(b / 0.0012) ** 2))
            rr, k = 0.42 + 0.18 * noise(p, 90, 82, 2), still + 0.45
            h = 0.0006 * np.clip(fleck - 1, -0.7, 0.7)
            if raven:                                       # stesse barbe incise delle penne
                barb = ((s + 1.15 * np.abs(b)) / 0.0070) % 1
                groove = np.exp(-(np.minimum(barb, 1 - barb) / 0.17) ** 2) * smoothstep(0.0030, 0.0050, edge) * smoothstep(0.0020, 0.0040, np.abs(b))
                c, h, k = c * np.array((1.06, 1.0, 0.94)) * (1 - 0.45 * groove)[:, None], h - 0.0008 * groove, still + 0.25
        else:
            c, h, rr, k = bronze(p, b, s)
            c = mix(c, (0.740, 0.580, 0.345), 0.80 * np.exp(-(edge / 0.0026) ** 2) + 0.55 * np.exp(-(b / 0.0013) ** 2))
        c = c * (1 - 0.55 * np.exp(-np.maximum(s - 0.852, 0) / 0.0070) * (np.abs(b) < 0.013))[:, None]
    elif base:                                              # codolo: corda, un giro ogni centimetro
        turn = (s - 0.8130) / 0.0100
        c, h = rope(arc + 0.013 * np.floor(turn), turn % 1 - 0.5, p, np.floor(turn), ROPE_DARK, ROPE_LIGHT)
        rr = still + 0.86
    else:                                                   # gorbia di bronzo
        c, h, rr, k = bronze(p, arc, s)
        c = c * (1 - 0.65 * np.exp(-((s - (0.8145 if raven else 0.8215)) / 0.0018) ** 2))[:, None]
        c = mix(c, (0.720, 0.560, 0.330), 0.50 * (s < 0.8195) * smoothstep(0.3, 0.7, noise(p, 90, 83, 2)))
    color[m], height[m], rough[m], metal[m] = c, h, rr, k

# --- modello -------------------------------------------------------------------------------------
where = np.array(piece.verts, np.float64)
if alone:
    where = where[:, (1, 2, 0)]                             # b di lato, s verso +Y, n in su
else:
    if kind == "horn":                                      # il corno si arriccia: di lato e in fuori, tornando su
        START, TURN, LAST = -0.125, math.radians(128), -0.482
        toward = np.array((math.sin(math.radians(28)), -math.cos(math.radians(28))))      # verso della curva, in (n, b)
        track = np.linspace(START, LAST, 400)
        angle = TURN * ((START - track) / (START - LAST)) ** 1.25
        step = track[0] - track[1]
        down, away = (np.append(0, np.cumsum((f[1:] + f[:-1]) / 2) * step) for f in (np.cos(angle), np.sin(angle)))
        low = where[:, 2] < START
        s = where[low, 2]
        a, d, w = (np.interp(-s, -track, f) for f in (angle, down, away))
        u, v = where[low, :2] @ toward, where[low, :2] @ np.array((-toward[1], toward[0]))
        side = w + u * np.cos(a)
        where[low, 2] = START - d + u * np.sin(a)
        where[low, :2] = side[:, None] * toward + v[:, None] * np.array((-toward[1], toward[0]))
    where = np.stack([-where[:, 1], where[:, 0], where[:, 2]], axis=1)
label = "arrow" if alone else "quiver"
obj = piece.build(Path(out).stem, label, where, color, height, rough, metal, CREASE, thin=True)
if not alone:
    # la faretra sulla schiena del PG a riposo (metri del corpo: destra del PG = -X, dietro = +Y): bocca verso la spalla destra
    CHEST, AT, TILT = (0.0, -0.024, 1.313), (-0.052, 0.157, 1.255), math.radians(20)
    back = bpy.data.objects.new("Back", None)
    back.matrix_world = (Matrix.Translation(AT) @ Matrix.Rotation(TILT, 4, (0, -1, 0))).inverted() @ Matrix.Translation(CHEST)
    bpy.context.scene.collection.objects.link(back)
bpy.context.view_layer.update()
print("TRIS", piece.tris(obj.data, NAMES))
print(f"STATS tris={len(obj.data.loop_triangles)} size_m={obj.dimensions.x:.3f}x{obj.dimensions.y:.3f}x{obj.dimensions.z:.3f} tex={px} pieno={(piece.owner >= 0).mean():.0%} punti_per_metro={np.median(piece.meter[piece.owner >= 0]):.0f}")
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_image_format="AUTO", export_yup=True, export_extras=True)
