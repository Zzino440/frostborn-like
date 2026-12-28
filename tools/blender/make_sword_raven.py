"""Spada del corvo, arma rara a una mano: modello da gioco fatto da script, senza crediti. Sorella dell'arco e dell'outfit del corvo.

Uso (Blender headless), poi slim_model.py --tex 512 per la versione da gioco:
  blender --background --factory-startup --python tools/blender/make_sword_raven.py -- <out.glb> [--fine] [--px 1024]

--fine = più lati, per l'icona; --px = lato della texture.
La lama è una penna: acciaio brunito, costa e barbe incise nello sguscio, fili chiari; in basso treccia di bronzo. Guardia = due ali
chiuse di penne d'acciaio, pomo a tre lobi con un granato. Niente teste di corvo (sull'arco stonavano).
Assi di Blender: pomo in basso e punta in alto (Z), piatto della lama lungo X. Metri. Punto Grip a GRIP_Z. I pezzi stanno su un asse
dritto, in (n, b, s) di long_piece.py: qui n = X, b = Y, s = Z. Stampa "STATS".
"""
import math
import sys
from pathlib import Path

import bpy
import numpy as np

sys.path.insert(0, str(Path(__file__).parent))
from atlas_paint import noise, smoothstep
from long_piece import LongPiece, braid, bronze, inside, mix, plume, plume_arc, plume_half, ring, swatch

args = sys.argv[sys.argv.index("--") + 1:]
out, fine = args[0], "--fine" in args
px = int(args[args.index("--px") + 1]) if "--px" in args else 1024

BLADE, FEATHER, LEATHER, BRONZE, WALL, GEM = range(6)
CREASE = {BLADE: 12, FEATHER: 20, LEATHER: 60, BRONZE: 28, WALL: 28, GEM: 180}      # gradi oltre i quali lo spigolo è vivo
GRIP_Z, HANDLE = 0.100, 0.050
# lama: quota, mezza larghezza, mezzo spessore al bordo dello sguscio
START, TIP = 0.180, 0.940
SECTIONS = ((START, 0.0300, 0.0064), (0.300, 0.0288, 0.0061), (0.420, 0.0278, 0.0058), (0.550, 0.0268, 0.0054), (0.690, 0.0256, 0.0049),
            (0.800, 0.0236, 0.0043), (0.860, 0.0190, 0.0036), (0.900, 0.0118, 0.0026))
FULLER, FULLER_END = 0.0096, 0.800                           # mezza larghezza dello sguscio e dove si chiude
HONED = 0.0092                                              # larghezza della molatura
BRAID = (0.232, 0.462)                                      # treccia di bronzo nello sguscio: da, a
HANDLE_ROWS = ((0.0500, 0.0215, 0.0190), (0.0640, 0.0240, 0.0212), (0.1000, 0.0256, 0.0226), (0.1420, 0.0240, 0.0212), (0.1600, 0.0225, 0.0198))
# bronzi: metà destra del contorno (x, quota), dal basso; l'altra metà è specchiata
GUARD = ((0.0000, 0.1540), (0.0260, 0.1540), (0.0390, 0.1565), (0.0490, 0.1630), (0.0560, 0.1730), (0.0585, 0.1840), (0.0510, 0.1820), (0.0420, 0.1800),
         (0.0320, 0.1810), (0.0215, 0.1880), (0.0125, 0.2010), (0.0000, 0.2240))
POMMEL = ((0.0000, 0.0000), (0.0085, 0.0015), (0.0148, 0.0070), (0.0175, 0.0125), (0.0235, 0.0095), (0.0315, 0.0120), (0.0365, 0.0190), (0.0360, 0.0280),
          (0.0395, 0.0350), (0.0395, 0.0450), (0.0340, 0.0510), (0.0000, 0.0525))
# penne della guardia, dalla più lunga (sotto) alla più corta (sopra): radice x, quota, gradi dall'orizzontale, lunghezza, mezza larghezza, mezzo spessore al bordo
WINGS = ((0.0300, 0.1690, 13, 0.0860, 0.0128, 0.0016), (0.0290, 0.1760, 22, 0.0800, 0.0124, 0.0036), (0.0270, 0.1820, 32, 0.0680, 0.0114, 0.0056),
         (0.0230, 0.1870, 44, 0.0530, 0.0098, 0.0074))
STONE = (0.0205, 0.0074)                                    # granato sul pomo: quota, raggio

sword = LongPiece()


def sheet(rows: list, part: int, chop: tuple = (), tip: tuple = None) -> range:
    """Faccia aperta fra profili (n, b, s) da -n a +n, vista da -b, con la texture stesa in piano."""
    first = len(sword.faces)
    ids = [[sword.vert(*q) for q in row] for row in rows]
    stops = [0, *chop, len(rows) - 1]
    for low, high in zip(stops, stops[1:]):
        sword.islands += 1
        flat = lambda q: (sword.islands * 9 + q[2], q[0])
        for i in range(low, high):
            for k in range(len(rows[0]) - 1):
                around = ((i, k), (i, k + 1), (i + 1, k + 1), (i + 1, k))
                sword.faces.append(tuple(ids[r][c] for r, c in around))
                sword.corners.append([flat(rows[r][c]) for r, c in around])
    if tip:
        end = sword.vert(*tip)
        for k in range(len(rows[0]) - 1):
            sword.faces.append((ids[-1][k], ids[-1][k + 1], end))
            sword.corners.append([flat(rows[-1][k]), flat(rows[-1][k + 1]), flat(tip)])
    sword.parts += [part] * (len(sword.faces) - first)
    return range(first, len(sword.faces))


def both_sides(made: range) -> None:
    sword.copy(made, lambda n, b, s: (-n, -b, s))            # mezzo giro: davanti e dietro uguali


def mirrored(half: tuple) -> list:
    return list(half) + [(-x, z) for x, z in half[-2:0:-1]]


def slab(half: tuple, thick, bevel: float) -> None:
    """Pezzo di bronzo dal contorno, mezzo spessore `thick(x, z)`, spigoli smussati: faccia davanti, la stessa dietro, fianchi."""
    outline = mirrored(half)
    count = len(outline)
    inner = []
    for i in range(count):
        (ax, az), (bx, bz), (cx, cz) = outline[i - 1], outline[i], outline[(i + 1) % count]
        one, two = math.hypot(bx - ax, bz - az), math.hypot(cx - bx, cz - bz)
        nx, nz = -(bz - az) / one - (cz - bz) / two, (bx - ax) / one + (cx - bx) / two      # verso l'interno (contorno antiorario)
        length = math.hypot(nx, nz)
        reach = min(bevel * 2 / length, bevel * 1.8)
        inner.append((bx + nx / length * reach, bz + nz / length * reach))
    rim = [(x, -(thick(x, z) - bevel), z) for x, z in outline]
    top = [(x, -thick(x, z), z) for x, z in inner]
    first = len(sword.faces)
    sword.islands += 1
    flat = lambda q: (sword.islands * 9 + q[2], q[0])
    out_ids, in_ids = [sword.vert(*q) for q in rim], [sword.vert(*q) for q in top]
    for i in range(count):
        n = (i + 1) % count
        sword.faces.append((out_ids[i], out_ids[n], in_ids[n], in_ids[i]))
        sword.corners.append([flat(q) for q in (rim[i], rim[n], top[n], top[i])])
    # la faccia larga a strisce fra le due metà, così lo spessore che cambia non la torce
    middle = len(half) - 1
    for i in range(middle):
        a, b, c, d = i, i + 1, (count - i - 1) % count, (count - i) % count
        corners = [a, b, c, d] if i else [a, b, c]
        corners = [a, b, d] if i == middle - 1 else corners
        sword.faces.append(tuple(in_ids[j] for j in corners))
        sword.corners.append([flat(top[j]) for j in corners])
    sword.parts += [BRONZE] * (len(sword.faces) - first)
    made = range(first, len(sword.faces))
    sword.copy(made, lambda n, b, s: (-n, -b, s))
    # fianchi: metà contorno dipinta, l'altra uguale; s = strada lungo il contorno, più 5 per riconoscerli
    first, run = len(sword.faces), 0.0
    sword.islands += 1
    for i in range(middle):
        step = math.dist(outline[i], outline[i + 1])
        ids, uv = [], []
        for (x, z), along in ((outline[i], run), (outline[i + 1], run + step)):
            t = thick(x, z) - bevel
            for b in (-t, t):
                ids.append(sword.vert(x, b, z))
                uv.append((sword.islands * 9 + along, b))
        order = (1, 3, 2, 0)
        sword.faces.append(tuple(ids[j] for j in order))
        sword.corners.append([uv[j] for j in order])
        sword.parts.append(WALL)
        run += step
    sword.copy(range(first, len(sword.faces)), lambda n, b, s: (-n, -b, s))


def guard_half(x: float, z: float) -> float:
    return 0.0190 - 0.0085 * float(smoothstep(0.024, 0.066, np.float64(abs(x)))) - 0.0075 * float(smoothstep(0.196, 0.224, np.float64(z)))


def pommel_half(x: float, z: float) -> float:
    return 0.0205 - 0.0050 * float(smoothstep(0.016, 0.040, np.float64(abs(x)))) - 0.0040 * float(smoothstep(0.012, 0.0, np.float64(z)))


# --- forma --------------------------------------------------------------------------------------
def profile(z: float, wide: float, thick: float) -> list:
    """Sezione della faccia davanti: filo, molatura, bordo dello sguscio, fondo; lo sguscio si chiude verso la punta."""
    close = min(max((FULLER_END - z) / 0.10, 0.0), 1.0) ** 0.6
    groove = FULLER * (0.25 + 0.75 * close) * min(1.0, wide / 0.0236)
    hone = min(HONED, wide * 0.45)
    ridge = thick * 1.0
    return [(-wide, 0.0, z), (-wide + hone, -thick * 0.82, z), (-groove, -ridge, z), (0.0, -ridge + 0.0024 * close, z), (groove, -ridge, z),
            (wide - hone, -thick * 0.82, z), (wide, 0.0, z)]


both_sides(sheet([profile(*row) for row in SECTIONS], BLADE, chop=(3,), tip=(0.0, 0.0, TIP)))
sides = 24 if fine else 12
sword.sweep([ring(z, rx, ry, sides) for z, rx, ry in HANDLE_ROWS], LEATHER)
slab(GUARD, guard_half, 0.0030)
slab(POMMEL, pommel_half, 0.0040)

made = []
for index, (x0, z0, lean, long, wide, edge) in enumerate(WINGS):
    at, rows = 3.0 + index, []
    for u in (np.linspace(0, 0.94, 9) if fine else (0.0, 0.30, 0.62, 0.86)):
        half, off = float(plume_half(u)) * wide, float(plume_arc(u)) * long
        t = edge * (1 - 0.45 * u)
        crest = t + 0.0012 * (1 - 0.6 * u)
        rows.append([(off - half, -t, at + u * long), (off, -crest, at + u * long), (off + half, -t, at + u * long),
                     (off + half, t, at + u * long), (off, crest, at + u * long), (off - half, t, at + u * long)])
    start = len(sword.verts)
    faces = sword.sweep(rows, FEATHER, tip=(float(plume_arc(1.0)) * long, 0.0, at + long))
    made.append((range(start, len(sword.verts)), faces, at, x0, z0, math.radians(lean)))
dome_rows = [[(q * STONE[1] * r, w * STONE[1] * r, 8.0 + h) for q, w, _ in ring(h, 1.0, 1.0, 14 if fine else 8)] for r, h in ((1.0, 0.0), (0.82, 0.0022))]
gem_from = len(sword.verts)
gem = sword.sweep(dome_rows, GEM, tip=(0.0, 0.0, 8.0034))
gem_to = len(sword.verts)

where = [tuple(q) for q in sword.verts]
for spots, faces, at, x0, z0, lean in made:                  # le penne si disegnano dritte e poi si piantano nella guardia
    ca, sa = math.cos(lean), math.sin(lean)
    for i in spots:
        n, b, s = sword.verts[i]
        along = s - at
        where[i] = (x0 + along * ca + n * sa, b, z0 + along * sa - n * ca)
    before = len(sword.verts)
    sword.copy(faces, lambda n, b, s: (n, b, s))
    copied = list(dict.fromkeys(v for i in faces for v in sword.faces[i]))
    where += [(-where[v][0], -where[v][1], where[v][2]) for v in copied]      # mezzo giro: l'altra ala
deep = pommel_half(0.0, STONE[0]) - 0.0004
for i in range(gem_from, gem_to):
    n, b, s = sword.verts[i]
    where[i] = (n, -deep - (s - 8.0), STONE[0] + b)
sword.copy(gem, lambda n, b, s: (n, b, s))
where += [(-where[v][0], -where[v][1], where[v][2]) for v in dict.fromkeys(v for i in gem for v in sword.faces[i])]

# --- colore: ogni punto della texture sa dove sta sul pezzo, le macchie si decidono in metri --------
bpy.ops.wm.read_factory_settings(use_empty=True)
sword.unwrap(px)
color, height = np.zeros((px, px, 3), np.float32), np.zeros((px, px), np.float32)
rough, metal = np.full((px, px), 0.6, np.float32), np.zeros((px, px), np.float32)
PALE = (0.760, 0.715, 0.660)                                # filo molato, come le penne

for one in sorted(set(sword.parts)):
    m = sword.part == one
    n, b, s = sword.spot[m].T
    p = np.stack([n, b, s], axis=1)
    still = np.zeros(len(s), np.float32)
    if one == BLADE:
        table = np.array(SECTIONS + ((TIP, 0.0, 0.0),)).T
        wide = np.interp(s, table[0], table[1])
        side, near = np.abs(n), wide - np.abs(n)
        cloud = noise(p * np.array((1, 1, 0.35), np.float32), 48, 1, 4)
        fine_grain = noise(p * np.array((1, 1, 0.05), np.float32), 900, 2, 2)
        c = mix((0.150, 0.140, 0.134), (0.330, 0.308, 0.290), np.clip(0.62 * cloud + 0.38 * fine_grain, 0, 1))
        h, rr, k = 0.0003 * cloud, 0.46 + 0.14 * cloud, still + 0.26
        # sguscio: fondo scuro, costa della penna e barbe incise verso i fili, che partono dalla treccia e muoiono in punta
        close = np.clip((FULLER_END - s) / 0.10, 0, 1) ** 0.6
        groove = FULLER * (0.25 + 0.75 * close) * np.minimum(1, wide / 0.0236)
        pit = 1 - smoothstep(-0.0008, 0.0006, side - groove)
        pit = pit * smoothstep(FULLER_END + 0.012, FULLER_END - 0.03, s)
        c = c * (1 - 0.52 * pit)[:, None]
        c = mix(c, (0.500, 0.465, 0.430), 0.60 * np.exp(-((side - groove - 0.0004) / 0.0006) ** 2) * (pit > 0.02))
        grown = smoothstep(BRAID[1] + 0.004, BRAID[1] + 0.040, s) * smoothstep(0.885, 0.830, s)
        spine = np.exp(-(side / (0.0013 * np.clip((0.90 - s) / 0.42, 0.45, 1))) ** 2) * smoothstep(BRAID[1] + 0.002, BRAID[1] + 0.010, s) * smoothstep(0.905, 0.880, s)
        barb = ((s - 1.35 * side) / 0.0115) % 1
        reach = np.minimum(wide - HONED - 0.0012, 0.0175) * (0.86 + 0.14 * np.sin(s * 210))
        cut = np.exp(-(np.minimum(barb, 1 - barb) / 0.13) ** 2) * smoothstep(0.0012, 0.0030, side) * smoothstep(reach, reach - 0.0035, side) * grown
        c = mix(c * (1 - 0.62 * cut)[:, None], (0.560, 0.520, 0.478), 0.85 * spine)
        h = h + 0.0010 * spine - 0.0009 * cut
        # treccia di bronzo a tre nastri, che si assottiglia nella costa della penna
        shrink = smoothstep(BRAID[0] - 0.004, BRAID[0] + 0.014, s) * (1 - 0.80 * smoothstep(BRAID[1] - 0.055, BRAID[1], s))
        turns = math.tau / 0.052
        seen, near_ribbon = braid(n / np.maximum(shrink, 0.05), s * turns, still + turns, 0.0056, 0.00165, 0.0008)
        room = (s > BRAID[0]) & (s < BRAID[1] + 0.003)
        on = np.where(room, smoothstep(-0.0003, 0.0003, seen), 0)
        dug = np.where(room, smoothstep(-0.0016, 0.0, near_ribbon), 0) * (1 - on)
        gold, gh, gr, gk = bronze(p, n, s)
        c = mix(c * (1 - 0.62 * dug)[:, None], gold * 1.45, on)
        h, rr, k = h * (1 - on) + 0.0012 * on - 0.0007 * dug, rr * (1 - on) + (gr - 0.04) * on, k * (1 - on) + gk * on
        # fili molati e qualche tacca
        hone = np.minimum(HONED, wide * 0.45) + 0.0009 * (noise(p, 60, 5, 2) - 0.5)
        ground = 1 - smoothstep(hone - 0.0007, hone + 0.0005, near)
        c = mix(c, mix((0.430, 0.405, 0.380), PALE, np.clip(1.05 * np.clip(1 - near / hone, 0, 1) ** 0.8 + 0.30 * (noise(p * np.array((0.2, 1, 6), np.float32), 160, 6, 2) - 0.5), 0, 1)), 0.94 * ground)
        c = mix(c, PALE, 0.55 * np.exp(-((near - hone) / 0.0006) ** 2))
        rr, k, h = rr * (1 - ground) + 0.36 * ground, k * (1 - ground) + 0.24 * ground, h * (1 - ground)
        c = c * (0.42 + 0.58 * smoothstep(0.0, 0.020, s - np.interp(np.abs(n), [q[0] for q in GUARD[-4:]][::-1], [q[1] for q in GUARD[-4:]][::-1])))[:, None]
    elif one == FEATHER:
        index = np.clip(np.floor(s - 2.999).astype(int), 0, len(WINGS) - 1)
        long_, wide_ = np.array([w[3] for w in WINGS])[index], np.array([w[4] for w in WINGS])[index]
        c, h, rr, k = plume(n, b, np.clip((s - 3.0 - index) / long_, 0, 1), long_, wide_, p, np.array((0.95, 1.05, 1.16, 1.28))[index])
    elif one == LEATHER:
        phi = np.arctan2(b, n)
        ratio, _ = swatch("leather", phi * 0.024 + 0.3, s + 0.7, 0.12, 1.0)
        turn = ((s - HANDLE_ROWS[0][0]) / 0.0125 + phi / math.tau) % 1            # striscia di cuoio nero a spirale, cordino prugna nel solco
        far = np.minimum(turn, 1 - turn) * 0.0125
        cord = 1 - smoothstep(0.0011, 0.0015, far)
        worn = noise(p, 60, 21, 3)
        c = mix((0.070, 0.056, 0.050), (0.170, 0.138, 0.120), 0.75 * worn + 0.25 * np.sin(math.pi * turn) ** 4) * ratio
        ply = np.abs(2 * ((phi * 0.024 / 0.0042 + far * 260) % 1) - 1)
        c = mix(c, mix((0.420, 0.085, 0.120), (0.215, 0.035, 0.060), ply), cord)
        c = c * (1 - 0.60 * np.exp(-((far - 0.0019) / 0.0006) ** 2))[:, None]
        c = c * (0.40 + 0.60 * smoothstep(0.0, 0.010, np.minimum(s - 0.0520, 0.1550 - s)))[:, None]
        h, rr, k = 0.0010 * np.sin(math.pi * turn) ** 0.6 + 0.0006 * cord, 0.58 + 0.14 * worn, still
    elif one == GEM:
        r = np.hypot(n, b)
        c = mix((0.130, 0.010, 0.022), (0.480, 0.045, 0.072), smoothstep(0.25, 1.0, 1 - r / STONE[1]) * 0.8 + 0.2 * noise(p, 300, 95, 2))
        h, rr, k = still, still + 0.16, still
    else:
        c, h, rr, k = bronze(p, n + b, s)
        if one == BRONZE:
            guard = s > 0.1
            near = np.where(guard, inside(tuple(mirrored(GUARD)), n, s), inside(tuple(mirrored(POMMEL)), n, s))
            line = np.exp(-((near - 0.0052) / 0.0005) ** 2)
            # guardia: treccia lungo le braccia, che le segue verso l'alto; pomo: treccia sulla sbarra, raggi di penna nei lobi
            middle = np.where(guard, np.interp(np.abs(n), (0.0, 0.026, 0.040, 0.054), (0.1680, 0.1680, 0.1700, 0.1770)), 0.0425)
            thick = np.where(guard, 0.00135, 0.00105)
            size = np.where(guard, np.interp(np.abs(n), (0.0, 0.028, 0.048), (1.0, 1.0, 0.60)), 0.72)
            pace = still + math.tau / 0.030
            seen, near_ribbon = braid((s - middle) / size, n * math.tau / 0.030, pace, 0.0050, 0.0015, 0.0008)
            room = np.where(guard, np.abs(n) < 0.047, (np.abs(n) < 0.031) & (s > 0.036)) & (near > 0.0042)
            on, dug = np.where(room, smoothstep(-0.0003, 0.0003, seen), 0), np.where(room, smoothstep(-0.0022, -0.0002, near_ribbon), 0)
            tall = guard & (s > 0.186)                      # la punta della guardia: una penna sola, costa e barbe
            barb = ((s - 1.2 * np.abs(n)) / 0.0052) % 1
            cut = np.exp(-(np.minimum(barb, 1 - barb) / 0.16) ** 2) * smoothstep(0.0010, 0.0022, np.abs(n)) * tall * smoothstep(0.0040, 0.0052, near)
            rays = np.arctan2(np.abs(n), np.abs(s - STONE[0]) + 1e-6)
            far = np.hypot(n, s - STONE[0])
            socket = np.where(guard, 0, np.exp(-((far - STONE[1] - 0.0012) / 0.0011) ** 2))
            bead = np.where(guard, 0, np.exp(-((far - STONE[1] - 0.0034) / 0.0009) ** 2))
            c = c * (1 - 0.72 * np.maximum(np.maximum(dug * (1 - on), 0.80 * line), np.maximum(cut, socket)))[:, None]
            c = mix(c, np.clip(c * 1.35 + 0.05, 0, 0.9), np.maximum(on, bead))
            h = h + 0.0011 * on - 0.0008 * dug * (1 - on) - 0.0008 * line - 0.0008 * cut + 0.0009 * bead - 0.0007 * socket
            rim = 1 - smoothstep(0.0004, 0.0032, near)
            c = mix(c, (0.780, 0.625, 0.375), rim * (0.20 + 0.65 * smoothstep(0.35, 0.65, noise(p, 120, 45, 2))))
            c = c * np.where(guard, 0.62 + 0.38 * smoothstep(0.0, 0.006, s - 0.1530), 0.62 + 0.38 * smoothstep(0.0, 0.006, 0.0535 - s))[:, None]
        else:
            c = c * (0.80 + 0.20 * noise(p, 40, 46, 2))[:, None]
    color[m], height[m], rough[m], metal[m] = c, h, rr, k

obj = sword.build(Path(out).stem, "sword", np.array(where), color, height, rough, metal, CREASE)
grip = bpy.data.objects.new("Grip", None)
grip.location = (0, 0, GRIP_Z)
grip["handle_diameter"] = HANDLE
bpy.context.scene.collection.objects.link(grip)
bpy.context.view_layer.update()
mesh = obj.data
print("TRIS", sword.tris(mesh, ("lama", "penne", "cuoio", "bronzo", "fianchi", "granato")))
print(f"STATS tris={len(mesh.loop_triangles)} size_m={obj.dimensions.x:.3f}x{obj.dimensions.y:.3f}x{obj.dimensions.z:.3f} tex={px} pieno={(sword.owner >= 0).mean():.0%} punti_per_metro={np.median(sword.meter[sword.owner >= 0]):.0f}")
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_image_format="AUTO", export_yup=True, export_extras=True)
