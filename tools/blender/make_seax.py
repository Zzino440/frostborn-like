"""Seax nordico, arma non comune a una mano: modello da gioco fatto da script, senza crediti. Forma, UV e colore PBR qui dentro.

Uso (Blender headless), poi slim_model.py --tex 256 per la versione da gioco:
  blender --background --factory-startup --python tools/blender/make_seax.py -- <out.glb> [--sides 16] [--px 1024] [--gold]

--sides = lati del manico (16 in gioco, 32 per l'icona); --px = lato della texture; --gold = intreccio di bronzo invece che d'acciaio.
Assi di Blender: pomo in basso e punta in alto (Z), filo verso +X come la testa dell'accetta, piatto della lama lungo X. Metri.
Punto Grip a GRIP_Z col diametro del manico. Le due facce usano la stessa texture. Stampa "STATS".
"""
import math
import random
import sys
from pathlib import Path

import bmesh
import bpy
import numpy as np

sys.path.insert(0, str(Path(__file__).parent))
from atlas_paint import noise, smoothstep, store, texels

args = sys.argv[sys.argv.index("--") + 1:]
out = args[0]
sides = int(args[args.index("--sides") + 1]) if "--sides" in args else 16
px = int(args[args.index("--px") + 1]) if "--px" in args else 1024
gold = "--gold" in args
random.seed(7)

GRIP_Z, HANDLE = 0.100, 0.050
# lama: quota, dorso, filo, larghezza della molatura, spessore al dorso, spessore dove comincia la molatura
BLADE = ((0.170, -0.0300, 0.0290, 0.0030, 0.0150, 0.0108), (0.204, -0.0310, 0.0300, 0.0030, 0.0150, 0.0108),
         (0.212, -0.0312, 0.0425, 0.0150, 0.0150, 0.0090), (0.262, -0.0325, 0.0368, 0.0150, 0.0148, 0.0088),   # tallone, vita
         (0.340, -0.0352, 0.0375, 0.0158, 0.0144, 0.0086), (0.350, -0.0305, 0.0377, 0.0159, 0.0136, 0.0084),   # gradino nel dorso
         (0.430, -0.0360, 0.0420, 0.0172, 0.0132, 0.0080), (0.500, -0.0410, 0.0468, 0.0182, 0.0126, 0.0076),   # il dorso si spezza
         (0.560, -0.0197, 0.0452, 0.0168, 0.0082, 0.0064), (0.615, -0.0002, 0.0405, 0.0135, 0.0062, 0.0050),
         (0.660, 0.0158, 0.0352, 0.0085, 0.0042, 0.0036))
TIP = (0.700, 0.0300)
CREASES = (4, 5, 7)                                         # sezioni dove il dorso cambia direzione di netto
GRIP = ((0.0430, 0.0225, 0.0200), (0.0600, 0.0243, 0.0216), (0.1000, 0.0256, 0.0226), (0.1350, 0.0243, 0.0216), (0.1540, 0.0232, 0.0205))
# fornimenti: contorno (x, quota) visto di piatto, mezzo spessore, smusso
BOLSTER = ((-0.0240, 0.1500), (0.0240, 0.1500), (0.0470, 0.1535), (0.0680, 0.1700), (0.0755, 0.1970), (0.0615, 0.1840), (0.0480, 0.1800),
           (0.0330, 0.1850), (0.0150, 0.1870), (0.0000, 0.2130), (-0.0150, 0.1870), (-0.0330, 0.1850), (-0.0470, 0.1810), (-0.0560, 0.1720),
           (-0.0500, 0.1590), (-0.0400, 0.1525))
POMMEL = ((-0.0215, 0.0470), (-0.0330, 0.0330), (-0.0310, 0.0120), (-0.0130, 0.0000), (0.0170, 0.0000), (0.0480, 0.0070), (0.0410, 0.0240),
          (0.0290, 0.0350), (0.0215, 0.0470))
KNOT = (0.226, 0.488, 0.0126, 0.0748, 0.0043)               # intreccio: da, a, ampiezza, passo, mezzo spessore del nastro
# testa del serpente e cresta, in mm: asse del collo verso la punta, poi di traverso (positivo verso il filo)
HEAD = (((0, -4.4), (3, -9.0), (9, -11.2), (16, -9.8), (22, -7.4), (30, -7.6), (36, -9.6), (40, -6.2), (38.5, -2.4), (34.5, -1.6), (32.5, 2.4),
         (30.5, -1.4), (24, -1.0), (22.5, 2.2), (20.5, -0.4), (16, 0.8), (22, 4.8), (28, 6.6), (30, 3.4), (32, 7.0), (36, 6.8), (38, 10.0),
         (32, 12.0), (22, 10.6), (12, 8.4), (5, 6.2), (0, 4.4)),
        ((8, -9.6), (1, -13.2), (-8, -15.6), (-17, -13.6), (-19.5, -9.2), (-15, -10.8), (-8, -11.8), (-3, -8.4), (3, -5.0)))
EYE = (12.0, -5.0, 3.9, 2.3)
STEEL, SPINE, LEATHER, PLATE, WALL = range(5)
DENSITY = {STEEL: 1.84, SPINE: 1.84, LEATHER: 4.0, PLATE: 3.8, WALL: 2.0}       # punti dell'atlante per metro

verts, faces, uvs, parts, sharp = [], [], [], [], set()


def vert(x: float, y: float, z: float) -> int:
    verts.append((x, y, z))
    return len(verts) - 1


def face(corners: tuple, uv: tuple, part: int) -> None:
    faces.append(corners)
    uvs.append(uv)
    parts.append(part)


def blade() -> None:
    def flat(i: int) -> tuple:
        return 0.0125 + DENSITY[STEEL] * (verts[i][2] - BLADE[0][0]), 0.012 + DENSITY[STEEL] * (verts[i][0] + 0.0415)

    def strip(i: int, across: float) -> tuple:
        return 0.0125 + DENSITY[STEEL] * (verts[i][2] - BLADE[0][0]), 0.196 + DENSITY[STEEL] * across

    rings = []
    for z, back, edge, wide, thick, thin in BLADE:
        cut = min(0.0022, 0.25 * (edge - wide - back))
        rings.append([vert(x, y, z) for x, y in (
            (back, -thick * 0.26), (back + cut, -thick / 2), (edge - wide, -thin / 2), (edge, 0),
            (edge - wide, thin / 2), (back + cut, thick / 2), (back, thick * 0.26))])
    tip = vert(TIP[1], 0, TIP[0])
    unrolled = {5: (0.0, 0.0025), 6: (0.0025, 0.0085), 0: (0.0085, 0.0110)}     # i tre fili del dorso, stesi in una striscia
    for low, high in zip(rings, rings[1:] + [None]):
        for k in range(7):
            n = (k + 1) % 7
            corners = (low[k], low[n], high[n], high[k]) if high else (low[k], low[n], tip)
            if k in unrolled:
                a, b = unrolled[k]
                face(corners, tuple(strip(i, v) for i, v in zip(corners, (a, b, b, a) if high else (a, b, 0.0055))), SPINE)
            else:
                face(corners, tuple(flat(i) for i in corners), STEEL)
            sharp.add(frozenset((low[k], high[k] if high else tip)))
    for i in CREASES:
        for a, b in ((5, 6), (6, 0), (0, 1)):
            sharp.add(frozenset((rings[i][a], rings[i][b])))


def handle(origin: tuple) -> None:
    half = max(math.pi * math.sqrt((rx * rx + ry * ry) / 2) for _, rx, ry in GRIP)
    scale = DENSITY[LEATHER]
    rings = [[vert(rx * math.cos(math.tau * k / sides), ry * math.sin(math.tau * k / sides), z) for k in range(sides)] for z, rx, ry in GRIP]
    for i in range(len(rings) - 1):
        u0, u1 = (origin[0] + scale * (GRIP[j][0] - GRIP[0][0]) for j in (i, i + 1))
        for k in range(sides):
            n = (k + 1) % sides
            a, b = k / sides * 2, (k + 1) / sides * 2
            a, b = (1 - a, 1 - b) if a < 1 else (a - 1, b - 1)                  # 0 sul dorso, 1 dal lato del filo
            v0, v1 = origin[1] + scale * half * a, origin[1] + scale * half * b
            face((rings[i][k], rings[i][n], rings[i + 1][n], rings[i + 1][k]), ((u0, v0), (u0, v1), (u1, v1), (u1, v0)), LEATHER)


def slab(outline: tuple, half, bevel: float, origin: tuple, wall: tuple) -> None:
    """Pezzo squadrato: il contorno (x, quota) con spessore `half(x, z)` per parte e spigoli smussati."""
    count = len(outline)
    inner = []
    for i in range(count):
        (ax, az), (bx, bz), (cx, cz) = outline[i - 1], outline[i], outline[(i + 1) % count]
        one, two = math.hypot(bx - ax, bz - az), math.hypot(cx - bx, cz - bz)
        nx, nz = -(bz - az) / one - (cz - bz) / two, (bx - ax) / one + (cx - bx) / two      # verso l'interno (contorno antiorario)
        length = math.hypot(nx, nz)
        reach = min(bevel * 2 / length, bevel * 2.0)
        inner.append((bx + nx / length * reach, bz + nz / length * reach))
    rows = []
    for ring, inset in ((outline, bevel), (inner, 0.0)):
        for side in (-1, 1):
            rows.append([vert(x, side * (half(x, z) - inset), z) for x, z in ring])
    front, back, front_in, back_in = rows
    scale = DENSITY[PLATE]
    flat = lambda i: (origin[0] + scale * verts[i][0], origin[1] + scale * verts[i][2])
    run = 0.0
    for i in range(count):
        n = (i + 1) % count
        face((front[i], front[n], front_in[n], front_in[i]), tuple(flat(j) for j in (front[i], front[n], front_in[n], front_in[i])), PLATE)
        face((back[n], back[i], back_in[i], back_in[n]), tuple(flat(j) for j in (back[n], back[i], back_in[i], back_in[n])), PLATE)
        step = math.hypot(outline[n][0] - outline[i][0], outline[n][1] - outline[i][1])
        u0, u1 = wall[0] + DENSITY[WALL] * run, wall[0] + DENSITY[WALL] * (run + step)
        run += step
        face((back[i], back[n], front[n], front[i]), tuple((u, wall[1] + DENSITY[WALL] * (verts[j][1] + 0.02)) for j, u in
                                                          ((back[i], u0), (back[n], u1), (front[n], u1), (front[i], u0))), WALL)
    face(tuple(front_in), tuple(flat(i) for i in front_in), PLATE)
    face(tuple(back_in[::-1]), tuple(flat(i) for i in back_in[::-1]), PLATE)


def bolster_half(x: float, z: float) -> float:
    thin = 1 - 0.66 * min(max((abs(x) - 0.030) / 0.042, 0), 1)                  # i bracci si assottigliano verso le punte
    return 0.0195 * thin * (1 - 0.60 * min(max((z - 0.187) / 0.026, 0), 1) * (abs(x) < 0.02))


bpy.ops.wm.read_factory_settings(use_empty=True)
blade()
handle((0.0125, 0.235))
slab(BOLSTER, bolster_half, 0.0034, (0.480 + 3.8 * 0.057, 0.235 - 3.8 * 0.149), (0.0125, 0.900))
slab(POMMEL, lambda x, z: 0.0195 - 0.004 * min(max((x - 0.025) / 0.023, 0), 1), 0.0048, (0.480 + 3.8 * 0.034, 0.510), (0.0125, 0.800))

mesh = bpy.data.meshes.new("weapon_seax_iron")
mesh.from_pydata(verts, [], faces)
layer = mesh.uv_layers.new(name="UVMap")
layer.data.foreach_set("uv", np.array([c for uv in uvs for c in uv], dtype=np.float32).ravel())
bm = bmesh.new()
bm.from_mesh(mesh)
for f in bm.faces:
    f.smooth = True
for e in bm.edges:
    e.smooth = frozenset(v.index for v in e.verts) not in sharp and (len(e.link_faces) < 2 or e.calc_face_angle() < math.radians(30))
bm.to_mesh(mesh)
bm.free()

# --- Colore: ogni punto della texture sa dove sta sul modello, le macchie si decidono in metri -----------------------
owner, at = texels(mesh, px, margin=max(4, px // 128))
part = np.where(owner >= 0, np.array(parts + [-1])[owner], -1)
color, height = np.zeros((px, px, 3), np.float32), np.zeros((px, px), np.float32)
rough, metal = np.full((px, px), 0.6, np.float32), np.zeros((px, px), np.float32)
SOFT = 0.00028                                              # bordo sfumato dei disegni


def mix(a, b, k: np.ndarray) -> np.ndarray:
    return np.asarray(a, np.float32) * (1 - k[..., None]) + np.asarray(b, np.float32) * k[..., None]


def grain(p: np.ndarray, stretch: tuple, seed: int, octaves: int = 3) -> np.ndarray:
    return noise(p * np.array(stretch, np.float32), 1.0, seed, octaves)


def bronze(p: np.ndarray, seed: int) -> tuple:
    old = smoothstep(0.45, 0.80, noise(p, 130, seed + 1, 4)) * 0.45
    return mix(mix((0.36, 0.270, 0.145), (0.63, 0.495, 0.285), noise(p, 75, seed, 3)), (0.19, 0.155, 0.10), old), 0.40 + 0.28 * old, 0.72 - 0.25 * old


def shape(points: tuple, s: np.ndarray, t: np.ndarray) -> np.ndarray:
    """Distanza dal bordo di un poligono, positiva dentro."""
    near, inside = np.full(len(s), 1e9, np.float32), np.zeros(len(s), bool)
    for (s0, t0), (s1, t1) in zip(points, points[1:] + points[:1]):
        ds, dt = s1 - s0, t1 - t0
        u = np.clip(((s - s0) * ds + (t - t0) * dt) / (ds * ds + dt * dt), 0, 1)
        near = np.minimum(near, np.hypot(s - s0 - u * ds, t - t0 - u * dt))
        if dt:
            inside ^= ((t0 > t) != (t1 > t)) & (s < s0 + ds * (t - t0) / dt)
    return np.where(inside, near, -near)


def braid(q: np.ndarray, w: np.ndarray, reach, wave: float, thick, gap: float) -> tuple:
    """Due nastri che si intrecciano, uno sopra e uno sotto a turno: (nastro, solco attorno), distanze positive dentro."""
    phase = math.tau * q / wave
    slope = np.sqrt(1 + (reach * math.tau / wave * np.cos(phase)) ** 2)
    one, two = thick - np.abs(w - reach * np.sin(phase)) / slope, thick - np.abs(w + reach * np.sin(phase)) / slope
    first = np.round(phase / math.pi).astype(int) % 2 == 0
    over, under = np.where(first, one, two), np.where(first, two, one)
    return np.maximum(over, np.minimum(under, -(over + gap))), np.maximum(one, two)


def iron(p: np.ndarray, x: np.ndarray, y: np.ndarray, z: np.ndarray) -> tuple:
    slant = np.stack([0.80 * x + 0.60 * z, y, 0.80 * z - 0.60 * x], axis=1)      # a griglia dritta sembra stoffa a quadri
    dents = noise(slant, 70, 5, 3)
    c = mix((0.150, 0.158, 0.172), (0.285, 0.295, 0.312), noise(slant, 30, 1, 4) * 0.6 + grain(p, (700, 40, 9), 3) * 0.4)
    c = mix(c, (0.235, 0.185, 0.145), 0.38 * smoothstep(0.55, 0.80, noise(slant, 22, 8, 4)))                # ferro vecchio
    pits = smoothstep(0.72, 0.86, noise(slant, 330, 9, 2))
    c = mix(c, (0.105, 0.105, 0.110), 0.45 * pits) * (0.92 + 0.16 * dents)[:, None]
    return c, 0.00045 * dents - 0.00018 * pits, 0.50 + 0.18 * noise(slant, 55, 10, 2), np.full(len(p), 0.55, np.float32)


for one in range(5):
    m = part == one
    p = at[m].copy()
    p[:, 1] = np.abs(p[:, 1])
    x, y, z = p.T
    if one in (STEEL, SPINE):
        table = np.array(BLADE + ((TIP[0], TIP[1], TIP[1], 0.001, 0.001, 0.001),)).T
        back, edge, wide = (np.interp(z, table[0], table[i]) for i in (1, 2, 3))
        c, h, r, k = iron(p, x, y, z)
        worn = noise(p, 130, 4, 2)
        if one == SPINE:
            c = mix(c, (0.47, 0.48, 0.495), 0.40 * smoothstep(0.40, 0.72, worn))
            wrap = 1 - smoothstep(BLADE[7][0] - 0.006, BLADE[7][0] - 0.004, z)                  # dorso fasciato di bronzo: dalla camera di gioco si vede questo
            bright, br, bk = bronze(p, 31)
            cut = smoothstep(0.40, 0.46, np.abs((z / 0.014) % 1 - 0.5))                         # tacche
            c = mix(c, mix(bright * 1.20, (0.10, 0.080, 0.055), 0.85 * cut), wrap)
            r, k, h = r * (1 - wrap) + br * wrap, k * (1 - wrap) + bk * wrap, h * (1 - wrap) - 0.0007 * cut * wrap
        else:
            deep, near = x - back, edge - x
            wide = wide + 0.0010 * (noise(p, 48, 33, 2) - 0.5) * (wide > 0.006)                 # molata a mano: la linea ondeggia appena
            c = mix(c, (0.50, 0.51, 0.525), (1 - smoothstep(0.0006, 0.0024, deep)) * (0.30 + 0.70 * worn))
            for _ in range(22):                                                                 # graffi
                z0, x0, a, long = random.uniform(0.21, 0.64), random.uniform(-0.03, 0.03), random.gauss(0, 0.5), random.uniform(0.008, 0.028)
                s, t = (z - z0) * math.cos(a) + (x - x0) * math.sin(a), (x - x0) * math.cos(a) - (z - z0) * math.sin(a)
                c = mix(c, (0.42, 0.43, 0.445), 0.5 * (np.abs(s) < long / 2) * (1 - smoothstep(0.00015, 0.00045, np.abs(t))))
            # intreccio scolpito nel piatto della lama, che finisce in una testa di serpente
            start, neck, reach, wave, thick = KNOT
            middle = np.interp(z, table[0], (table[1] + table[2] - table[3]) / 2) + 0.0008
            ends = np.clip((z - start) / 0.050, 0, 1) ** 0.7 * (1 - 0.72 * smoothstep(neck - 0.045, neck, z))
            band = np.where((z > start) & (z < neck + 0.0005), 1.0, 0.0)
            ribbon, trench = braid(z - neck, x - middle, reach * ends, wave, thick * np.clip((z - start) / 0.10 + 0.30, 0, 1), 0.0011)
            ribbon, trench = np.where(band > 0, ribbon, -1), np.where(band > 0, trench, -1)
            s, t = (z - neck) * 1000 / 1.15, (x - middle) * 1000 / 1.15
            head = np.maximum(*(shape(points, s, t) for points in HEAD)) / 1000 * 1.15
            eye = 1 - np.hypot((s - EYE[0]) / EYE[2], (t - EYE[1]) / EYE[3])
            ribbon, trench = np.where(head > -0.0010, head, ribbon), np.maximum(trench, head)
            relief = smoothstep(-SOFT, SOFT, ribbon)
            dug = np.maximum(smoothstep(-SOFT, SOFT, trench + 0.0016), smoothstep(-0.0012, 0.0012, trench + 0.0036) * 0.30)
            groove = relief * np.exp(-((ribbon - 0.0016) / 0.00042) ** 2)                       # filo inciso lungo i bordi del nastro
            socket = smoothstep(-0.10, 0.10, eye)
            bright, br, bk = bronze(p, 31) if gold else (mix((0.42, 0.43, 0.445), (0.64, 0.65, 0.665), noise(p, 90, 31, 3)), 0.42, 0.6)
            c = mix(c, (0.060, 0.058, 0.060), dug)
            c = mix(c, bright * (1.45 if gold else 1.0), relief)
            c = mix(c, (0.11, 0.095, 0.075), 0.80 * groove)
            c = mix(mix(c, (0.045, 0.040, 0.040), socket), (0.74, 0.57, 0.30), smoothstep(0.50, 0.70, eye))
            r, k = (r * (1 - dug) + 0.75 * dug) * (1 - relief) + br * relief, (k * (1 - dug) + 0.3 * dug) * (1 - relief) + bk * relief
            h = h * (1 - dug) + 0.0014 * relief - 0.0010 * dug - 0.0006 * groove - 0.0009 * socket
            honed = (1 - smoothstep(wide - 0.0005, wide + 0.0005, near)) * smoothstep(0.2075, 0.2095, z)
            c = mix(c, mix((0.30, 0.31, 0.33), (0.58, 0.59, 0.605), 0.60 * (1 - near / wide) + 0.40 * grain(p, (90, 40, 800), 6)), honed)
            r, k, h = r * (1 - honed) + 0.34 * honed, k * (1 - honed) + 0.6 * honed, h * (1 - honed)
            c = mix(c, (0.62, 0.63, 0.645), 0.55 * np.exp(-((near - wide) / 0.0006) ** 2) * (z > 0.211))
        shade = 0.50 + 0.50 * smoothstep(0.183, 0.200, z)                                       # sporco dove la lama entra nel fornimento
    elif one == LEATHER:
        turn = ((z - GRIP[0][0]) / 0.0118 + np.arctan2(y, x) / math.pi * 0.42) % 1              # striscia di cuoio a spirale
        far = np.minimum(turn, 1 - turn) * 0.0118
        cord = 1 - smoothstep(0.0010, 0.0013, far)                                              # cordino rosso nel solco
        c = mix((0.130, 0.080, 0.052), (0.275, 0.178, 0.115), noise(p, 70, 20, 3))
        c = mix(c, (0.40, 0.285, 0.195), 0.50 * smoothstep(0.35, 0.65, noise(p, 150, 21, 2)) * np.sin(math.pi * turn) ** 6)
        c = mix(c, (0.33, 0.055, 0.050), cord) * (1 - 0.62 * np.exp(-((far - 0.0016) / 0.0005) ** 2))[:, None]
        h = 0.0009 * np.sin(math.pi * turn) ** 0.6 + 0.0002 * noise(p, 420, 22, 2) + 0.0005 * cord
        r, k = np.full(len(p), 0.64, np.float32), np.zeros(len(p), np.float32)
        shade = 0.45 + 0.55 * smoothstep(0.0, 0.010, np.minimum(z - POMMEL[0][1], BOLSTER[0][1] - z))
    else:
        c, r, k = bronze(p, 40)
        h, shade = 0.0004 * noise(p, 95, 44, 3), np.ones(len(p), np.float32)
        guard = z > 0.1
        near = np.where(guard, shape(BOLSTER, x, z), shape(POMMEL, x, z)) if one == PLATE else 0.0195 * np.ones(len(p)) - y
        if one == PLATE:
            line = np.exp(-((near - np.where(guard, 0.0052, 0.0068)) / 0.0005) ** 2)            # contorno inciso
            ribbon, trench = braid(x - 0.004, z - 0.1672, 0.0052, 0.0300, 0.0017, 0.0007)
            room = guard & (near > 0.0062)
            ribbon, trench = np.where(room, ribbon, -1), np.where(room, trench, -1)
            star = np.where(guard, -1, 0.0062 - np.hypot(x + 0.001, z - 0.0225))                # borchia sul pomo
            relief = np.maximum(smoothstep(-SOFT, SOFT, ribbon), smoothstep(-SOFT, SOFT, star))
            dug = np.maximum(smoothstep(-SOFT, SOFT, trench + 0.0011), smoothstep(-SOFT, SOFT, star + 0.0016))
            c = mix(mix(c, (0.055, 0.045, 0.035), np.maximum(dug, 0.85 * line)), (0.66, 0.525, 0.31), relief)
            h += 0.0011 * relief - 0.0009 * dug - 0.0008 * line + 0.0010 * np.clip(star / 0.0062, 0, 1)
        c = mix(c, (0.80, 0.665, 0.425), (1 - smoothstep(0.0004, 0.0030, near)) * (0.25 + 0.75 * smoothstep(0.30, 0.62, noise(p, 120, 45, 2))))
    color[m], height[m], rough[m], metal[m] = c * shade[:, None], h, r, k

meter = np.select([part == one for one in DENSITY], list(DENSITY.values()), 1.0) * px            # punti della texture per metro
slope = [(np.roll(height, -1, a) - np.roll(height, 1, a)) / 2 * meter for a in (1, 0)]
normal = np.dstack([-slope[0], -slope[1], np.ones((px, px))])
normal = normal / np.linalg.norm(normal, axis=2, keepdims=True) * 0.5 + 0.5
normal[part < 0] = (0.5, 0.5, 1.0)

mat = bpy.data.materials.new("weapon_seax")
mat.use_nodes = True
mat.use_backface_culling = True
tree = mat.node_tree
shader = next(n for n in tree.nodes if n.type == "BSDF_PRINCIPLED")


def picture(name: str, data: np.ndarray, space: str) -> bpy.types.Node:
    image = bpy.data.images.new(name, px, px, alpha=False)
    image.colorspace_settings.name = space
    store(image, np.dstack([data, np.ones((px, px))]))
    node = tree.nodes.new("ShaderNodeTexImage")
    node.image = image
    return node


tree.links.new(picture("seax_color", color, "sRGB").outputs["Color"], shader.inputs["Base Color"])
split = tree.nodes.new("ShaderNodeSeparateColor")
tree.links.new(picture("seax_orm", np.dstack([np.ones((px, px)), rough, metal]), "Non-Color").outputs["Color"], split.inputs[0])
tree.links.new(split.outputs[1], shader.inputs["Roughness"])
tree.links.new(split.outputs[2], shader.inputs["Metallic"])
bump = tree.nodes.new("ShaderNodeNormalMap")
tree.links.new(picture("seax_normal", normal, "Non-Color").outputs["Color"], bump.inputs["Color"])
tree.links.new(bump.outputs["Normal"], shader.inputs["Normal"])
mesh.materials.append(mat)

obj = bpy.data.objects.new(Path(out).stem, mesh)
grip = bpy.data.objects.new("Grip", None)
grip.location = (0, 0, GRIP_Z)
grip["handle_diameter"] = HANDLE
for o in (obj, grip):
    bpy.context.scene.collection.objects.link(o)
mesh.calc_loop_triangles()
print(f"STATS tris={len(mesh.loop_triangles)} size_m={obj.dimensions.x:.3f}x{obj.dimensions.y:.3f}x{obj.dimensions.z:.3f} tex={px}")
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_image_format="AUTO", export_yup=True, export_extras=True)
