"""Torce, cesti, brace, lampade e candele dei tumuli e delle cripte, a misura d'uomo (docs/dungeon.md → «Come è fatta la luce»).
Stesse regole del kit comune (make_barrow_kit.py: colori dei vertici, assi, origini) in un file suo. Sono tutti arredi: UV sull'atlante
(tools/barrow_props_atlas.py), B = brace. Quelli da muro hanno l'origine a terra sul filo del muro e guardano −Y.
Dove sta ogni fiammella lo dice il codice (BarrowRoom.SCONCES e WICKS): qui le righe `STOPPINO` danno i punti da ricopiare in WICKS.
Uso: blender --background --factory-startup --python tools/blender/make_barrow_lights.py -- assets/environment/barrow/barrow_lights_kit_model_v01.glb
"""
import math
import os
import sys

import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sys.dont_write_bytecode = True
from barrow_kit import core
from barrow_kit.core import BACK, FRONT, SEEN, TAU, UP, Piece, lump, plain, rng

QUARTER = math.radians(90)
WICKS = []


# --- ferro battuto ---------------------------------------------------------------------------------------------------------

def bar(p, path, radii, sides=4, tint=0.7, light=1.0):
    """Tondino o quadro tirato a mano: niente tappi, le punte stanno nel muro o sotto un altro pezzo."""
    p.tube(path, radii, sides, plain(light, tint), mat="iron", cap=False)


def band(p, at, lean, r, tall, thick, sides, tint=0.8, light=1.0, wobble=0.03):
    """Cerchio di ferro piatto: si vede da fuori e da sopra, dentro no."""
    m = Matrix.Translation(at) @ Matrix.Rotation(lean, 4, "X")
    p.lathe([(r, -tall / 2), (r * 1.02, tall / 2), (r - thick, tall / 2 - 0.002)], sides, plain(light, tint), mat="iron", matrix=m, wobble=wobble)


# --- torcia di resina ------------------------------------------------------------------------------------------------------

LEAN = math.atan2(0.17, 0.62)
ALONG = Vector((0.0, -math.sin(LEAN), math.cos(LEAN)))       # il manico, dal piede alla testa
OUT = Vector((0.0, -math.cos(LEAN), -math.sin(LEAN)))
SIDE = Vector((1.0, 0.0, 0.0))
BUTT = Vector((0.0, -0.13, 1.40))


def around(s, r, sides, twist=0.0, rough=0.08):
    """Un anello del manico o della testa a `s` metri dal piede: il ramo non è dritto e non è tondo."""
    c = BUTT + ALONG * s + Vector((0.008 * math.sin(s * 8.0 + 0.4), 0.0, 0.0))
    return [c + (SIDE * math.cos(a) + OUT * math.sin(a)) * r * (1 + rough * lump((math.cos(a) * 3, math.sin(a) * 3, s * 34), 7.0))
            for a in (k / sides * TAU + twist for k in range(sides))]


def torch():
    """Un ramo di pino con la testa di tela impeciata, infilato in un anello battuto nel muro. 0,70 m in tutto, la testa 11 cm."""
    p = Piece("torch", 0.0, atlas=True, ground=False, wall=True)
    ring = BUTT + ALONG * 0.23
    # il chiodo piantato fra le pietre, che esce, risale e fa l'anello; sotto gli hanno saldato il gancio dove poggia il piede
    bar(p, [(0.004, 0.05, 1.598), (0.0, -0.085, 1.59), (0.002, ring.y + 0.036, ring.z - 0.012)], [0.019, 0.0155, 0.0125])
    bar(p, [(0.0, -0.05, 1.588), (0.004, -0.085, 1.48), (-0.002, -0.122, 1.381), (-0.006, -0.158, 1.386), (-0.007, -0.171, 1.415)], [0.013, 0.0095, 0.0105, 0.0095, 0.006], 3, 0.6)
    band(p, ring, LEAN, 0.041, 0.034, 0.012, 7)
    # manico: sotto la testa è nero di fumo e di pece colata
    p.loft([around(0.0, 0.0165, 5), around(0.022, 0.0215, 5), around(0.20, 0.0215, 5), around(0.33, 0.026, 5), around(0.46, 0.0225, 5)],
           lambda c, n: (min(1.0, max(0.28, (0.47 - (c - BUTT).dot(ALONG)) * 5.5)), 0.95, 0.0), mat="oak")
    # testa: tela avvolta e impeciata, legata in due punti; in cima è carbone che cova
    rags = ((0.436, 0.030), (0.468, 0.0385), (0.498, 0.054), (0.520, 0.0475), (0.545, 0.0565), (0.572, 0.0555))
    p.loft([around(s, r, 7, 0.16 * k) for k, (s, r) in enumerate(rags)], lambda c, n: (0.72 if n.dot(ALONG) > 0.0 else 0.42, 0.0, 0.0), mat="linen")
    burnt = [around(s, r, 7, 0.16 * (5 + k), 0.08 + 0.09 * k) for k, (s, r) in enumerate(((0.572, 0.0555), (0.598, 0.0525), (0.619, 0.036)))]
    p.loft(burnt + [[BUTT + ALONG * 0.612] * 7], lambda c, n: (0.8, 0.2, min(1.0, max(0.0, ((c - BUTT).dot(ALONG) - 0.568) / 0.05))), mat="slag")
    tie(p, 0.4705, 0.0415, 0.0075, 0.006)
    p.grid([[BUTT + ALONG * s + SIDE * x + OUT * o for x, o in ends] for s, ends in ((0.505, ((0.050, 0.012), (0.036, 0.040))), (0.452, ((0.062, 0.018), (0.050, 0.044))), (0.402, ((0.056, 0.012), (0.053, 0.030))))],
           plain(0.6, 0.1), mat="linen", fit=(0.12, 0.3), both=True)          # un lembo che si è sciolto
    p.done(sharp=0.8, shade=1.0, reach=0.16, rays=36)


def tie(p, s, r, thick, slant, sides=7):
    """Un giro di corda attorno alla testa, storto: due facce, quella di dentro non si vede."""
    c = BUTT + ALONG * s
    rings = []
    for k in range(sides + 1):
        a = k / sides * TAU
        way = SIDE * math.cos(a) + OUT * math.sin(a)
        at = c + way * r + ALONG * slant * math.sin(a + 0.7)
        rings.append([at + ALONG * thick - way * thick * 0.4, at + way * thick * 0.8, at - ALONG * thick - way * thick * 0.4])
    p.loft(rings, plain(0.85, 0.35), mat="linen", closed=False)


# --- cesta di ferro ---------------------------------------------------------------------------------------------------------

def torch_basket():
    """Cesta di ferro larga 26 cm con dentro ceppi di pino: la tengono un braccio piantato nel muro e la sua saetta. La fiamma sta a 1,98 m."""
    p = Piece("torch_basket", 0.0, atlas=True, ground=False, wall=True)
    c = Vector((0.0, -0.30, 0.0))
    bar(p, [(0.0, 0.05, 1.575), (0.0, -0.12, 1.56), (0.0, -0.25, 1.572), c + Vector((0, 0, 1.615))], [0.021, 0.017, 0.016, 0.02])
    bar(p, [(0.004, 0.05, 1.40), (0.0, -0.09, 1.47), (-0.002, -0.215, 1.566)], [0.014, 0.0115, 0.0125], 3, 0.6)
    ways = [k / 6 * TAU + 0.2 + 0.07 * math.sin(k * 2.7) for k in range(6)]
    for k, a in enumerate(ways):
        d, side = Vector((math.cos(a), math.sin(a), 0)), Vector((-math.sin(a), math.cos(a), 0))
        bent = 0.005 * math.sin(k * 3.1)
        top = 1.925 + 0.012 * math.sin(k * 1.9)
        flat = [(0.02, 1.612), (0.088, 1.640), (0.117 + bent, 1.735), (0.131, 1.86), (0.140 + bent, top), (0.163 + bent, top + 0.004)]
        rows = [[c + d * r + side * w + UP * z for w in (-0.0105, 0.0105)] for r, z in flat]
        p.grid([[q for q in row] for row in rows], plain(1.0, 0.75), mat="iron", fit=(0.05, 0.6), both=True)
    band(p, c + UP * 1.728, 0.0, 0.119, 0.022, 0.008, 9, wobble=0.02)
    band(p, c + UP * 1.878, 0.0, 0.137, 0.026, 0.009, 9, wobble=0.02)
    # la brace in fondo, e i ceppi in piedi: neri, accesi dove lavora il fuoco
    p.lathe([(0.108, 1.700), (0.001, 1.708)], 7, plain(0.7, 0.3, 0.42), at=c, mat="slag")
    for k in range(6):
        a = k / 6 * TAU + 0.5
        ember(p, c + Vector((math.cos(a) * 0.074, math.sin(a) * 0.074, 1.700)), rng.uniform(0.034, 0.046), 0.058, a, lambda t: (0.85, 0.3, 0.5 * (1 - t) ** 1.5 + 0.03))
    for k in range(7):
        a, r = k * 2.4 + 0.3, 0.078 * math.sqrt(k / 6)
        foot = c + Vector((math.cos(a) * r * 0.75, math.sin(a) * r * 0.75, 1.70))
        tall = rng.uniform(0.27, 0.41) - r * 1.1
        lean = Vector((math.cos(a + rng.uniform(-0.7, 0.7)) * rng.uniform(0.05, 0.16), math.sin(a) * rng.uniform(0.05, 0.16), 1.0)).normalized()
        w = rng.uniform(0.016, 0.026)
        side = lean.cross(Vector((math.cos(a * 1.7), math.sin(a * 1.7), 0))).normalized()
        out = lean.cross(side)
        split = [(1, rng.uniform(0.5, 1)), (-rng.uniform(0.5, 1), 1), (-1, -rng.uniform(0.3, 1)), (rng.uniform(0.3, 1), -1)]
        rings = [[foot + lean * tall * t + (side * x + out * y) * w for x, y in split] for t in (0.0, 0.42)]
        rings.append([foot + lean * (tall * rng.uniform(0.86, 1.04)) + (side * x + out * y) * w * rng.uniform(0.1, 0.8) for x, y in split])
        rings.append([sum(rings[-1], Vector()) / 4] * 4)
        p.loft(rings, lambda q, n: (0.75, 0.3, 0.4 * max(0.0, 1 - max(0.0, q.z - 1.70) / 0.13)), mat="slag" if k % 3 else "bark")
    p.done(sharp=0.7, shade=0.9, reach=0.2, rays=36)


# --- brace ------------------------------------------------------------------------------------------------------------------

def ember(p, at, r, tall, turn, value, sides=5):
    """Un pezzo di carbone spaccato: storto, più stretto in cima. `value(t)` = colori da sotto (0) a sopra (1): cova dove tocca gli altri."""
    tilt = Matrix.Rotation(rng.uniform(-0.45, 0.45), 3, Vector((math.cos(turn), math.sin(turn), 0)))
    rings = []
    for t, wide in ((0.0, 1.0), (1.0, rng.uniform(0.5, 0.72))):
        rings.append([at + tilt @ Vector((math.cos(k / sides * TAU + turn) * r * wide * rng.uniform(0.75, 1.2), math.sin(k / sides * TAU + turn) * r * wide * rng.uniform(0.75, 1.2), tall * t * rng.uniform(0.8, 1.15))) for k in range(sides)])
    top = sum(rings[1], Vector()) / sides + UP * tall * 0.08
    p.loft(rings + [[top] * sides], lambda q, n: value(min(1.0, max(0.0, (q.z - at.z) / tall))), mat="slag")


def coals():
    """Il letto dei bracieri, al posto di quello del kit (tredici cubi tutti dello stesso rosso): carboni spaccati e tre ceppi quasi finiti.
    Qui G non è tinta: è quanto cova (BarrowRoom._hot), tanto nelle fessure e poco sulle facce che guardano su."""
    p = Piece("coals", 0.5, atlas=True, ground=False)
    many = 17
    for i in range(many):
        a, r = i * 2.4 + 0.3, 0.27 * math.sqrt((i + 0.4) / many)
        s = rng.uniform(0.044, 0.068)
        ember(p, Vector((math.cos(a) * r, math.sin(a) * r, 0.835 + 0.055 * (1 - r / 0.3))), s, s * rng.uniform(1.0, 1.5), rng.uniform(0, TAU), lambda t: (1.0, 0.75 * (1 - t) ** 1.6, 0.0))
    for a, off, z, long, r in ((0.5, -0.09, 0.955, 0.50, 0.040), (2.35, 0.07, 0.985, 0.46, 0.034), (1.45, 0.02, 1.012, 0.36, 0.029)):
        way, side = Vector((math.cos(a), math.sin(a), 0)), Vector((-math.sin(a), math.cos(a), 0))
        path = [side * off + way * long * t + UP * (z - 0.05 * abs(t) + 0.02 * t) + side * 0.02 * math.sin(t * 7 + a) for t in (-0.5, -0.1, 0.5)]
        p.tube(path, [r * 0.8, r, r * 0.7], 5, lambda q, n: (1.0, max(0.0, 0.85 - 4.2 * math.hypot(q.x, q.y)) * (1.0 if n.z < 0.35 else 0.35), 0.0), mat="bark")
    p.done(sharp=0.35, shade=0)


def vent_coals():
    """Il letto di carboni in fondo agli sfiati, sotto le sbarre: pezzi neri e spaccati, e fra uno e l'altro la brace. Il piano che si arrossa
    prima della vampata (BarrowFire.BED) passa a metà della loro altezza: si accendono le fessure, non tutta la buca."""
    p = Piece("vent_coals", 0.5, atlas=True, ground=False)
    p.grid([[Vector((-0.62 + 1.24 * i / 3, -0.62 + 1.24 * j / 3, -0.215 + rng.uniform(-0.012, 0.012))) for i in range(4)] for j in range(4)], lambda q, n: (0.5, 0.2, 0.15), mat="slag")
    for j in range(6):
        for i in range(6):
            at = Vector((-0.53 + 0.212 * i + 0.05 * (j % 2) + rng.uniform(-0.045, 0.045), -0.53 + 0.212 * j + rng.uniform(-0.045, 0.045), -0.222))
            r = rng.uniform(0.078, 0.122)
            ember(p, at, r, rng.uniform(0.085, 0.155), rng.uniform(0, TAU), lambda t: (0.9, 0.25 + 0.5 * t, 0.17 * (1 - t) ** 1.4 + 0.008), 5 if (i + j) % 3 else 4)
    p.done(sharp=0.35, shade=0.7, reach=0.12)


# --- lampade a olio ---------------------------------------------------------------------------------------------------------

def dish(p, at, r, tall, sides, mat, tint=0.7, deep=0.55, wobble=0.03):
    """Ciotola col grasso dentro: fuori, labbro, e lo specchio dell'olio un po' sotto l'orlo."""
    p.lathe([(0.001, 0.0), (r * 0.55, tall * 0.1), (r * 0.9, tall * 0.55), (r, tall), (r * 0.88, tall * 0.97), (r * 0.8, tall * deep)], sides, plain(1.0, tint), at=at, mat=mat, wobble=wobble)
    p.lathe([(r * 0.82, tall * deep), (0.001, tall * deep + 0.001)], sides, plain(0.42, 0.2, 0.05), at=at, mat="bronze", wobble=0.0)


def wick(p, x, y, z, lean=(0.0, 0.0), tall=0.022):
    """Stoppino carbonizzato, storto. La fiammella nasce a metà."""
    base, tip = Vector((x, y, z)), Vector((x + lean[0], y + lean[1], z + tall))
    flame = base.lerp(tip, 0.5)
    WICKS.append((p.name, round(flame.x, 3), round(flame.z, 3), round(-flame.y, 3)))      # assi di Godot
    p.loft([[base + Vector((math.cos(k / 3 * TAU), math.sin(k / 3 * TAU), 0)) * 0.0055 for k in range(3)], [tip] * 3], plain(0.4, 0.0, 0.5), mat="slag")


def lamp_spike():
    """Lampada a olio con la punta: ferro attorcigliato e una ciotola in cima, 0,55 m. Fuori si pianta in terra, qui fra le lastre."""
    p = Piece("lamp_spike", 0.5, atlas=True)
    turn = [0.0, 0.0, 0.9, 1.9, 2.9, 3.4, 3.4]
    high = [-0.03, 0.10, 0.18, 0.27, 0.36, 0.43, 0.475]
    wide = [0.008, 0.0125, 0.0125, 0.0115, 0.0125, 0.011, 0.017]
    p.loft([[Vector((0.012 * math.sin(z * 5) + math.cos(k / 4 * TAU + t) * r, math.sin(k / 4 * TAU + t) * r, z)) for k in range(4)] for t, z, r in zip(turn, high, wide)], plain(1.0, 0.75), mat="iron")
    for k in range(3):                                      # tre ferri a zampa: sulle lastre la punta non entra
        d = Vector((math.cos(k / 3 * TAU + QUARTER), math.sin(k / 3 * TAU + QUARTER), 0))
        bar(p, [d * 0.004 + UP * 0.135, d * 0.062 + UP * 0.105, d * 0.105 + UP * -0.012], [0.009, 0.0085, 0.007], 3, 0.6)
    dish(p, (0.008, 0.0, 0.468), 0.088, 0.055, 9, "iron")
    wick(p, 0.008, -0.052, 0.497, (0.0, -0.012), 0.03)
    p.done(sharp=0.7, shade=0.9, reach=0.2)


def link(p, at, along, side, long, wide, light):
    """Un anello di catena visto di fianco: un rombo sottile, basta per la sagoma."""
    p.grid([[at - along * long / 2, at + side * wide / 2], [at - side * wide / 2, at + along * long / 2]], plain(light, 0.7), mat="iron", fit=(0.08, 0.08), both=True)


def chain(p, a, b, pitch, wide, light=lambda t: 1.0):
    a, b = Vector(a), Vector(b)
    along = (b - a).normalized()
    across = along.cross(FRONT if abs(along.y) < 0.8 else UP).normalized()
    many = max(2, round((b - a).length / pitch))
    for k in range(many):
        t = (k + 0.5) / many
        way = Matrix.Rotation(QUARTER * (k % 2) + 0.35, 3, along) @ across
        link(p, a.lerp(b, t), along, way, (b - a).length / many * 1.32, wide * (1 - 0.75 * max(0.0, t - 0.6) / 0.4 if light(t) < 0.9 else 1.0), light(t))


def chain_lamp():
    """Ciotola di ferro larga 26 cm appesa a tre catene, coi suoi tre stoppini, a 1,7 m. In alto la catena si perde nel buio: il soffitto non c'è.
    Si chiama come quella del kit (75 cm, con le braci dentro) e ne prende il posto: a pari nome vale l'ultimo modello (BarrowKit.MODELS)."""
    p = Piece("chain_lamp", 0.0, atlas=True, ground=False)
    dish(p, (0, 0, 1.69), 0.13, 0.085, 11, "iron", deep=0.68)
    for k in range(3):
        a = k / 3 * TAU + 0.35
        d = Vector((math.cos(a), math.sin(a), 0))
        chain(p, d * 0.128 + UP * 1.772, d * 0.022 + UP * 2.215, 0.062, 0.026)
        wick(p, *(Matrix.Rotation(TAU / 6, 3, "Z") @ d * 0.082 + UP * 1.746), tuple((Matrix.Rotation(TAU / 6, 3, "Z") @ d * 0.012).xy), 0.026)
    p.lathe([(0.03, 2.212), (0.034, 2.222), (0.012, 2.236), (0.001, 2.25)], 6, plain(1.0, 0.8), mat="iron")
    chain(p, (0, 0, 2.245), (0, 0, 3.05), 0.075, 0.03, lambda t: max(0.0, 0.85 - t * 1.1))
    p.done(sharp=0.7, shade=0)


def lamp_clay():
    """Lume di coccio da terra, col becco per lo stoppino: 22 cm. Accanto ai bauli; più piccolo ai piedi di chi dorme."""
    p = Piece("lamp_clay", 0.5, atlas=True)
    sides = 11
    def ring(r, z, beak=0.0):
        out = []
        for k in range(sides):
            a = k / sides * TAU - QUARTER
            near = max(0.0, math.cos(a + QUARTER)) ** 6
            rr = r * (1 + 0.035 * lump((math.cos(a) * 3, math.sin(a) * 3, z * 20), 3.0)) * (1 - 0.10 * abs(math.sin(a + QUARTER)) * (beak > 0)) + beak * near
            out.append(Vector((math.cos(a) * rr, math.sin(a) * rr, z - 0.010 * near * (beak > 0))))
        return out
    p.loft([ring(0.062, 0.0), ring(0.098, 0.028), ring(0.108, 0.062, 0.016), ring(0.103, 0.086, 0.034), ring(0.088, 0.084, 0.03), ring(0.074, 0.062, 0.022)],
           lambda c, n: (1.0 if c.z < 0.083 or n.z < 0.4 else 0.85, 0.55, 0.0), mat="clay")
    p.loft([ring(0.078, 0.063, 0.022), [Vector((0, 0, 0.0635))] * sides], plain(0.42, 0.2, 0.05), mat="bronze")
    wick(p, 0.0, -0.088, 0.066, (0.0, -0.012), 0.03)
    p.done(sharp=0.7, shade=0.9, reach=0.2)


# --- candele ----------------------------------------------------------------------------------------------------------------

CANDLES = ((0.0, 0.035, 0.30, 0.031), (0.105, -0.028, 0.185, 0.028), (-0.098, -0.02, 0.235, 0.026), (0.035, -0.095, 0.095, 0.033), (-0.15, 0.062, 0.115, 0.027), (0.155, 0.07, 0.255, 0.022))


def candles():
    """Sei candele di sego colate su un'asse, tutte accese. Anche queste al posto di quelle del kit, stesso nome."""
    p = Piece("candles", 0.5, atlas=True)
    p.block((0.0, 0.01, 0.012), (0.44, 0.25, 0.028), rot=0.06, bevel=0.006, jitter=0.006, mat="old_oak", tint=0.7, keep=SEEN + (BACK,))
    for x, y, h, r in CANDLES:
        z = 0.024
        lean = (0.03 * math.sin(x * 40), 0.03 * math.sin(y * 50))
        def ring(f, up, rough):
            return [Vector((x + lean[0] * up + math.cos(a) * r * f * (1 + rough * lump((math.cos(a) * 4, math.sin(a) * 4, x * 60 + up * 9), 2.0)), y + lean[1] * up + math.sin(a) * r * f * (1 + rough * lump((math.cos(a) * 4, math.sin(a) * 4, x * 60 + up * 9), 2.0)), z + up))
                    for a in (k / 6 * TAU for k in range(6))]
        top = Vector((x + lean[0] * h, y + lean[1] * h, z + h))
        p.loft([ring(2.1, 0.0, 0.5), ring(1.25, 0.016, 0.35), ring(1.0, h * 0.55, 0.12), ring(1.08, h, 0.16), [top - UP * 0.009] * 6],
               lambda c, n: (1.0 if n.z < 0.9 else 0.85, 0.85, 0.16 * max(0.0, 1 - (z + h - c.z) / 0.06)), mat="wax")
        wick(p, top.x, top.y, top.z - 0.010, (0.003, -0.003), 0.022)
    p.done(1.0, shade=0.8, reach=0.12)


def build():
    torch()
    torch_basket()
    coals()
    vent_coals()
    lamp_spike()
    chain_lamp()
    lamp_clay()
    candles()


if __name__ == "__main__":
    out = sys.argv[sys.argv.index("--") + 1]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    build()
    for name, tris, atlas, size in core.STATS:
        print("STATS", name, tris, "arredo" if atlas else "pietra", *size)
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_apply=True, export_materials="NONE", export_yup=True,
                              export_vertex_color="ACTIVE", export_all_vertex_colors=True, export_animations=False)
    for spot in WICKS:
        print("STOPPINO", *spot)
    print("STATS totale", sum(s[1] for s in core.STATS), "pezzi", len(core.STATS))
