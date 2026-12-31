"""Quello che un draugr si è portato nella tomba (docs/dungeon.md → «Draugr diversi l'uno dall'altro»), da mettere sul corpo di
assets/creatures/draugr: il lenzuolo funebre col cappuccio; l'elmo ammaccato, la maglia e mezzo scudo sulla schiena, con le frecce che
l'hanno ammazzato; le radici, il muschio e i funghi. Qui le forme e i colori; mesh e texture le fa `build.py`, i pesi `draugr_guises.py`:
    python3 tools/sculpt/build.py draugr_kin <cartella> 512 && python3 tools/sculpt/draugr_guises.py draugr_kin <cartella>
    godot --headless --path . --script tools/godot/bake_guises.gd -- <cartella>
Misure in metri, nella posa di riposo del modello (braccia a mezz'aria); `body` è la distanza dal suo corpo, calcolata la prima volta e
tenuta nella cartella di lavoro."""
import os
import sys

import numpy as np
from scipy import ndimage

from paint import flat, mix, rgb
from sdf import *

D = 1.0    # 1 = forma fine (texture), 0 = forma grossa (mesh)
SCALE = 1.9                            # il .glb è alto 1, in gioco 1,90 (`root_scale` del suo .import)
GLB = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../assets/creatures/draugr/creature_draugr_base_model_v01.glb")
WORK = sys.argv[2] if len(sys.argv) > 2 else "."
STEP = .01


# --- il corpo che c'è già ----------------------------------------------------------------------------------------------------------------

def read_body():
    """Vertici, triangoli, UV per angolo e pesi del modello, dal .glb (una volta sola, poi dalla cartella di lavoro)."""
    path = WORK + "/draugr.npz"
    if not os.path.exists(path):
        import bpy
        bpy.ops.wm.read_factory_settings(use_empty=True)
        bpy.ops.import_scene.gltf(filepath=GLB)
        thing = next(o for o in bpy.data.objects if o.type == "MESH" and len(o.data.polygons) > 1000)
        m = thing.data
        m.calc_loop_triangles()
        w = np.zeros((len(m.vertices), len(thing.vertex_groups)), F)
        for i, x in enumerate(m.vertices):
            for g in x.groups:
                w[i, g.group] = g.weight
        np.savez(path, v=np.array([x.co[:] for x in m.vertices]), n=np.array([x.normal[:] for x in m.vertices]), w=w, names=np.array([g.name for g in thing.vertex_groups]),
                 t=np.array([x.vertices[:] for x in m.loop_triangles]), tl=np.array([x.loops[:] for x in m.loop_triangles]), uv=np.array([x.uv[:] for x in m.uv_layers.active.data]))
    return np.load(path, allow_pickle=True)


def field():
    """Distanza dal corpo su una griglia: il modello è fatto di isole aperte, dentro e fuori si decidono riempiendo i vuoti."""
    path = WORK + "/body_sdf.npz"
    if not os.path.exists(path):
        from scipy.spatial import cKDTree
        d = read_body()
        v, t = d["v"] * SCALE, d["t"]
        low, high = np.array([-.62, -.34, -.06]), np.array([.62, .36, 2.10])
        n = np.ceil((high - low) / STEP).astype(int) + 1
        rng = np.random.default_rng(1)
        a, b, c = v[t[:, 0]], v[t[:, 1]], v[t[:, 2]]
        area = np.linalg.norm(np.cross(b - a, c - a), axis=1)
        k = rng.choice(len(t), 400000, p=area / area.sum())
        s, u = np.sqrt(rng.random((len(k), 1))), rng.random((len(k), 1))
        p = a[k] * (1 - s) + b[k] * s * (1 - u) + c[k] * s * u
        wall = np.zeros(n, bool)
        i = np.round((p - low) / STEP).astype(int)
        wall[i[:, 0], i[:, 1], i[:, 2]] = True
        closed = ndimage.binary_closing(wall, iterations=2)
        air, _ = ndimage.label(~closed)
        inside = (air != air[0, 0, 0]) & ~closed
        g = np.stack(np.meshgrid(*[low[j] + np.arange(n[j]) * STEP for j in range(3)], indexing="ij"), -1).reshape(-1, 3)
        far = np.minimum(cKDTree(p).query(g, workers=2, distance_upper_bound=.30)[0], .30).reshape(n)
        np.savez_compressed(path, val=(np.where(inside, -far, far) - .002).astype(F), low=low, step=STEP)
    return np.load(path)


_field = field()
_low = _field["low"].astype(F)
_body = _field["val"]
_soft = ndimage.gaussian_filter(_body, 2.4)            # la stoffa non segue ogni piega: fa ponte


def _sample(values, p):
    return ndimage.map_coordinates(values, ((p - _low) / STEP).T, order=1, mode="nearest")


def body(p):
    return _sample(_body, p)


def soft(p):
    return _sample(_soft, p)


def bent(p):
    """Quanto spazio in più lascia la stoffa in alto sulla schiena, dove il corpo si piega e i capelli la bucherebbero."""
    return smooth(1.24, 1.42, p[:, 2]) * smooth(1.68, 1.56, p[:, 2]) * smooth(.02, .10, p[:, 1])


def crease(a, b, r):
    """Il cordone lungo la linea dove due superfici si incontrano: orli, corde, cinghie."""
    return np.sqrt(a * a + b * b) - r


# --- 1. il lenzuolo ----------------------------------------------------------------------------------------------------------------------

FACE = (-.004, -.250, 1.742)


def _opening(p):
    return egg(p, FACE, (.078, .150, .118))


def _draped(p):
    """La stoffa stesa: testa, spalle e braccia fino al gomito; dietro scende in uno strascico."""
    d = soft(p) - .030 - .030 * bent(p)
    d = join(d, egg(p, (-.004, -.058, 1.790), (.138, .176, .152)), .05)                                                     # cappuccio, più avanti del viso
    d = join(d, limb(p, (-.004, .02, 1.94), (-.004, .10, 1.90), .020, .012), .07)                                            # la punta che ricade
    d = join(d, egg(p, (0, .025, 1.47), (.275, .165, .150)), .06)
    wide = .235 - .10 * smooth(1.05, .55, p[:, 2])
    back = box(p, (0, .165, 1.02), (.21, .032, .50), .03) + np.maximum(np.abs(p[:, 0]) - wide, 0) * .4
    d = join(d, back, .05)
    a = around(p)
    low = smooth(1.62, 1.35, p[:, 2])
    folds = np.sin(a * 9 + 5 * noise(p * V(1, 1, .25), .16, 3)) * .5 + np.sin(p[:, 0] * 48 + 4 * noise(p * V(1, 1, .2), .2, 6)) * smooth(.05, .14, p[:, 1])
    d = d - .011 * low * folds
    return d - .006 * np.sin(p[:, 2] * 44 + 3 * np.abs(p[:, 0]) * 20 + 4 * noise(p, .12, 9)) * smooth(1.50, 1.60, p[:, 2]) * smooth(1.76, 1.66, p[:, 2])     # le grinze al collo


def _hem(p):
    """Fin dove scende, a brandelli: davanti al petto, ai lati sopra il gomito, dietro al ginocchio."""
    a = np.abs(around(p, 0, .03))
    back = smooth(1.9, 2.5, a) * smooth(.27, .20, np.abs(p[:, 0]))
    low = 1.175 - .10 * smooth(.9, .2, a) * smooth(.12, .02, np.abs(p[:, 0] - .03)) + .05 * np.cos(a * 2) - .56 * back
    teeth = np.abs(((p[:, 0] * 11 + p[:, 1] * 9 + 2.4 * noise(p * V(1, 1, 0), .11, 5)) % 1) - .5) * 2
    return low + (.075 + .09 * back) * teeth * (.45 + .9 * noise(p * V(1, 1, 0), .07, 12))


def shroud(p):
    d = _draped(p)
    d = cut(d, _opening(p), .012)
    d = join(d, crease(_draped(p) + .004, _opening(p), .0105), .010)                                                        # l'orlo rimboccato attorno al viso
    if D:
        weave = np.sin(p[:, 0] * 900) * np.sin(p[:, 2] * 900 + p[:, 1] * 700)
        d = d - .0016 * fbm(p * V(1, 1, .4), .018, 4) - .0003 * weave
        d = d + .006 * smooth(.66, .74, noise(p, .045, 21))                                                                  # dove è consunto
    return d


def shroud_unseen(v, n):
    """Restano il fuori e l'orlo: via quello che sta sotto l'orlo, dentro il cappuccio e contro il corpo."""
    hole = (np.abs(_opening(v)) < .006) & (_draped(v) < -.012)
    return (v[:, 2] < _hem(v)) | hole | (_draped(v) < -.030)


def cords(p):
    """La corda che lo teneva chiuso: due giri al collo, i capi che pendono, uno al petto."""
    s = _draped(p) - .004
    wob = .010 * (noise(p, .10, 7) - .5)
    d = crease(s, p[:, 2] - 1.560 - .20 * (p[:, 1] - .0) + wob, .0125)
    d = join(d, crease(s, p[:, 2] - 1.532 - .28 * p[:, 1] - .06 * p[:, 0] + wob, .0115), .004)
    k = around(p)
    d = join(d, limb(p, (.030, -.170, 1.510), (.052, -.196, 1.360), .011, .009), .008)
    d = join(d, limb(p, (.012, -.168, 1.510), (-.004, -.200, 1.300), .011, .008), .008)
    d = join(d, egg(p, (.022, -.172, 1.522), (.026, .020, .022)), .008)
    turn_ = np.sin(k * 60 + p[:, 2] * 420)
    return d - .0022 * D * turn_


def linen(p, edge, deep, up):
    n = len(p)
    c = mix(flat(rgb(150, 138, 114), n), flat(rgb(118, 106, 86), n), smooth(.3, .7, fbm(p, .10, 3)))
    c = mix(c, flat(rgb(92, 74, 54), n), smooth(.52, .74, fbm(p, .055, 14)) * .75)                                          # macchie
    c = mix(c, flat(rgb(74, 60, 46), n), smooth(1.05, .62, p[:, 2]) * .65 * smooth(.25, .6, fbm(p, .05, 5) + .1))              # la terra in fondo
    c = c * (.88 + .24 * noise(p * V(1, 1, .3), .005, 9))[:, None]
    c = mix(c, flat(rgb(36, 29, 23), n), np.clip(deep * 1.15, 0, .82))
    return mix(c, flat(rgb(176, 164, 138), n), np.clip(edge * .9 - .1, 0, .55)), np.full(n, .95), np.zeros(n), 0


def hemp(p, edge, deep, up):
    n = len(p)
    c = mix(flat(rgb(92, 72, 46), n), flat(rgb(66, 50, 34), n), noise(p, .012, 3))
    c = mix(c, flat(rgb(26, 20, 15), n), np.clip(deep * 1.4, 0, .85))
    return mix(c, flat(rgb(140, 116, 78), n), np.clip(edge * 1.2 - .1, 0, .6)), np.full(n, .95), np.zeros(n), 0


# --- 2. l'elmo e il mezzo scudo ----------------------------------------------------------------------------------------------------------

HEAD = (-.006, -.064, 1.772)


def _dome(p):
    d = egg(p, (HEAD[0], HEAD[1], 1.775), (.134, .160, .172))
    return join(d, limb(p, (HEAD[0], HEAD[1] + .012, 1.92), (HEAD[0], HEAD[1] + .022, 1.985), .030, .008), .05)


def _brow(p):
    """Quanto si è sotto il bordo dell'elmo: più basso dietro."""
    return p[:, 2] - 1.762 + .10 * (p[:, 1] + .06)


def helm(p):
    dome = _dome(p)
    dome = dome + .030 * np.exp(-(ball(p, (-.108, -.125, 1.895), 0) / .050) ** 2)                                             # l'ammaccatura
    d = np.maximum(dome, -_brow(p))
    band = np.maximum(np.abs(_dome(p) - .004) - .009, np.abs(_brow(p) - .016) - .018)
    cross = np.maximum(np.abs(_dome(p) - .003) - .008, np.minimum(np.abs(p[:, 0] - HEAD[0]) - .015, np.abs(p[:, 1] - HEAD[1] - .01) - .015))
    d = np.minimum(d, np.minimum(band, np.maximum(cross, -_brow(p))))
    d = join(d, box(p, (HEAD[0], -.226, 1.712), (.0145, .0085, .062), .004, turn((1, 0, 0), -8)), .006)                        # nasale
    cheek = np.maximum(np.abs(_dome(p) - .002) - .008, box(p, (.105, -.105, 1.692), (.05, .058, .066), .02))                    # una guancera sola: l'altra manca
    d = np.minimum(d, cheek)
    d = cut(d, egg(p, (-.120, .02, 1.800), (.040, .030, .022)), .004)                                                        # uno squarcio
    if D:
        rivet = np.minimum(np.abs((around(p, HEAD[0], HEAD[1]) * 6) % 1 - .5) * .13, 9)
        d = d - .004 * smooth(.016, .009, np.hypot(rivet, _brow(p) - .016)) - .0012 * fbm(p, .016, 4)
    return d


def helm_unseen(v, n):
    """Il rovescio della cupola non lo vede nessuno."""
    return (_brow(v) > .004) & ((n * (v - V(*HEAD))).sum(1) < 0) & (_dome(v) < -.004)


def _coat(p):
    """Il corpo coi vestiti lisci, per quello che ci sta sopra teso."""
    return soft(p) - .016


def mail_cape(p):
    """La maglia di ferro attorno al collo e sulle spalle, sfilacciata."""
    d = join(soft(p) - .026 - .022 * bent(p), egg(p, (-.004, -.02, 1.63), (.150, .172, .135)), .05)
    d = join(d, egg(p, (0, .02, 1.485), (.262, .150, .095)), .05)
    if D:
        row = p[:, 2] / .0105
        k = around(p) * 18 + (np.floor(row) % 2) * .5
        links = np.cos(2 * np.pi * row) * .5 + np.cos(2 * np.pi * k) * .5
        d = d - .0022 * links + .004 * smooth(.62, .74, fbm(p, .04, 8))
    return d


def mail_unseen(v, n):
    a = np.abs(around(v, 0, .0))
    teeth = np.abs(((v[:, 0] * 13 + v[:, 1] * 11 + 2 * noise(v, .09, 5)) % 1) - .5) * 2
    low = 1.415 - .04 * np.cos(a * 2) + .055 * teeth
    top = np.where(a < .95, 1.560 + .10 * smooth(.45, .95, a), 1.785)
    return (v[:, 2] < low) | (v[:, 2] > top)


SHIELD = np.array((.015, .262, 1.310))
FACES = turn((1, 0, 0), -90 + 9) @ turn((0, 0, 1), 14)            # colonne: larghezza, altezza, e fuori dalla schiena
if FACES[1, 2] < 0:
    FACES = FACES @ np.diag((1.0, -1.0, -1.0))
ROUND = .345


def _on_shield(p):
    return (p - V(*SHIELD)) @ FACES.astype(F)


def _split(q):
    """La spaccatura: via un terzo abbondante, a denti lungo la venatura."""
    line = q[:, 0] * .80 - q[:, 1] * .60 - .055
    planks = np.floor(q[:, 0] / .098)
    return line - .055 * np.sin(planks * 2.4 + .6) - .020 * (noise(q * V(1, 1, 0), .02, 3) - .5)


def boards(p):
    q = _on_shield(p)
    r = np.hypot(q[:, 0], q[:, 1])
    thick = np.abs(q[:, 2] + .10 * r * r) - .0105
    d = np.maximum(np.maximum(r - ROUND, thick), _split(q))
    if D:
        seam = np.abs((q[:, 0] / .098) % 1 - .5) * .098
        d = d + .006 * smooth(.0055, .001, np.abs(seam - .049)) - .0016 * fbm(q * V(1, .08, 1), .012, 4)
        d = d + .010 * smooth(.006, .001, np.abs(q[:, 1] * .8 + q[:, 0] * .3 - .09)) * smooth(.16, .10, np.abs(q[:, 0] + .11))        # un taglio d'ascia
    return d


def fittings(p):
    """Bordo e umbone di ferro."""
    q = _on_shield(p)
    r = np.hypot(q[:, 0], q[:, 1])
    lean = q[:, 2] + .10 * r * r
    d = np.maximum(np.maximum(np.abs(r - ROUND + .004) - .012, np.abs(lean) - .0165), _split(q) - .012)
    boss = np.maximum(egg(q, (0, 0, .004), (.078, .078, .062)), -lean)
    return np.minimum(d, np.minimum(boss, np.maximum(np.abs(r - .084) - .016, np.abs(lean - .010) - .007)))


def baldric(p):
    """La cinghia che lo tiene: dalla spalla destra al fianco sinistro."""
    slant = (p[:, 0] * .62 + (p[:, 2] - 1.335) * .78) + .02 * np.sin(p[:, 1] * 14)
    return np.maximum(np.abs(_coat(p) - .004) - .0075, np.abs(slant) - .026)


ARROWS = [((-.105, .120, 1.485), (-.215, .395, 1.690)), ((.120, .150, 1.36), (.235, .420, 1.445)), ((-.060, -.150, 1.330), (-.120, -.400, 1.420))]


def arrows(p):
    d = np.full(len(p), 9.0, F)
    for i, (a, b) in enumerate(ARROWS):
        a, b = np.array(a), np.array(b)
        way = (b - a) / np.linalg.norm(b - a)
        d = np.minimum(d, rod(p, a, b, .0085))
        if i == 1:
            continue                                                                                                        # questa è spezzata, senza penne
        side = np.cross(way, (0, 0, 1.0))
        side /= np.linalg.norm(side)
        up = np.cross(side, way)
        for k in range(3):
            out = side * np.cos(k * 2.09 + .4) + up * np.sin(k * 2.09 + .4)
            m = np.stack([way, out, np.cross(way, out)], 1)
            d = np.minimum(d, box(p, b - way * .050 + out * .018, (.044, .017, .0042), .001, m))
    return d


def old_paint(p, edge, deep, up):
    """Assi dipinte: tornava verde e nero, ne resta poco."""
    n = len(p)
    q = _on_shield(p)
    a = np.arctan2(q[:, 1], q[:, 0])
    s = np.stack([q[:, 0], q[:, 1] * .06, q[:, 2]], 1)
    c = mix(flat(rgb(96, 82, 66), n), flat(rgb(66, 54, 42), n), smooth(.3, .7, fbm(s, .012, 31, 3)))
    sector = np.where(((a + .7 * np.hypot(q[:, 0], q[:, 1]) * 6) % (np.pi / 2)) < np.pi / 4, 1.0, 0.0)
    coat = np.where(sector[:, None] > 0, rgb(40, 74, 72), rgb(128, 116, 92))
    c = mix(c, coat, smooth(.60, .42, fbm(p, .045, 17)) * .85)
    c = mix(c, flat(rgb(24, 18, 14), n), np.clip(deep * 1.4, 0, .9))
    return mix(c, flat(rgb(140, 118, 88), n), np.clip(edge * 1.2 - .1, 0, .6)), np.full(n, .9), np.zeros(n), 0


def shaft(p, edge, deep, up):
    n = len(p)
    far = np.min(np.stack([np.linalg.norm(p - V(*b), axis=1) for i, (_, b) in enumerate(ARROWS) if i != 1]), 0)
    c = mix(flat(rgb(104, 82, 56), n), flat(rgb(132, 124, 112), n), (far < .10) * 1.0)
    return mix(c, flat(rgb(40, 32, 26), n), np.clip(deep, 0, .7) + .3 * noise(p, .01, 3)), np.full(n, .9), np.zeros(n), 0


# --- 3. le radici ------------------------------------------------------------------------------------------------------------------------

_ROOTS = [[(.150, -.120, 1.00), (.060, -.176, 1.13), (-.050, -.176, 1.26), (-.150, -.130, 1.40), (-.205, -.030, 1.50), (-.160, .110, 1.520), (-.020, .215, 1.46), (.110, .205, 1.36)],
          [(.080, .200, 1.44), (.190, .080, 1.53), (.262, -.050, 1.42), (.330, -.030, 1.25), (.395, -.090, 1.12), (.430, -.030, 1.03)],
          [(-.080, -.176, 1.24), (-.020, -.186, 1.36), (.050, -.170, 1.45), (.140, -.110, 1.52)]]
_TWIGS = [[(-.160, .070, 1.50), (-.215, .120, 1.62), (-.200, .175, 1.74), (-.245, .190, 1.85)], [(-.210, .132, 1.65), (-.285, .125, 1.74)],
          [(.150, .080, 1.51), (.225, .150, 1.61), (.275, .165, 1.735)], [(.245, .155, 1.66), (.235, .205, 1.77)]]
CAPS = [((-.215, -.040, 1.560), .044), ((-.172, .035, 1.578), .030), ((.060, .222, 1.430), .036), ((.245, .010, 1.505), .026)]


def creepers(p):
    d = vines(_ROOTS, lambda: D, .021)(p)
    return join(d, vines(_TWIGS, lambda: D, .016)(p), .008)


def moss(p):
    """Cuscini di muschio e funghi sulle spalle."""
    s = soft(p) - .010
    d = np.full(len(p), 9.0, F)
    for (x, y, z), r in (((-.170, .020, 1.530), .105), ((.150, .110, 1.500), .090), ((.02, .200, 1.35), .080)):
        d = np.minimum(d, np.maximum(s - .024 * smooth(r, r * .3, ball(p, (x, y, z), 0)), ball(p, (x, y, z), r)))
    return d - .010 * (noise(p, .022, 4) - .3) * smooth(.02, .0, d) - .004 * D * noise(p, .006, 7)


def mushrooms(p):
    d = np.full(len(p), 9.0, F)
    for (x, y, z), r in CAPS:
        cap = np.maximum(egg(p, (x, y, z), (r, r, r * .62)), -(p[:, 2] - z + r * .10))
        d = np.minimum(d, join(cap, limb(p, (x * .94, y * .94, z - r * 1.3), (x, y, z), r * .24, r * .20), .004))
    return d


def cap_skin(p, edge, deep, up):
    n = len(p)
    c = mix(flat(rgb(120, 84, 52), n), flat(rgb(168, 140, 100), n), smooth(.2, .9, up) * noise(p, .02, 3))
    c = mix(c, flat(rgb(176, 160, 132), n), smooth(.1, -.4, up) * .8)
    return mix(c, flat(rgb(30, 22, 16), n), np.clip(deep * 1.1, 0, .8)), np.full(n, .7), np.zeros(n), 0


def moss_green(p, edge, deep, up):
    n = len(p)
    c = mix(flat(rgb(62, 78, 34), n), flat(rgb(104, 118, 54), n), noise(p, .010, 4) * .7 + .3 * smooth(0, 1, up))
    return mix(c, flat(rgb(22, 26, 14), n), np.clip(deep * 1.2, 0, .85)), np.full(n, 1.0), np.zeros(n), 0


# --- pezzi -------------------------------------------------------------------------------------------------------------------------------
# nome: ([(forma, materiale)], angolo basso, angolo alto, passo della griglia, triangoli, atlante)
PARTS = {
    "Shroud": ([(shroud, "linen")], (-.42, -.30, .50), (.42, .34, 2.02), .010, 900, "guise"),
    "Cords": ([(cords, "hemp")], (-.30, -.26, 1.28), (.30, .28, 1.64), .0065, 190, "guise"),
    "Helm": ([(helm, "splint")], (-.17, -.26, 1.60), (.17, .14, 2.02), .0055, 360, "guise"),
    "Mail": ([(mail_cape, "mail")], (-.32, -.24, 1.34), (.32, .28, 1.82), .009, 300, "guise"),
    "Boards": ([(boards, "old_paint")], (-.40, .16, .93), (.40, .40, 1.70), .0065, 130, "guise"),
    "Fittings": ([(fittings, "iron")], (-.40, .16, .93), (.40, .40, 1.70), .0055, 260, "guise"),
    "Baldric": ([(baldric, "strap")], (-.30, -.26, 1.00), (.30, .26, 1.62), .0065, 90, "guise"),
    "Arrows": ([(arrows, "shaft")], (-.28, -.44, 1.30), (.28, .46, 1.74), .0045, 110, "guise"),
    "Roots": ([(creepers, "root"), (moss, "moss_green"), (mushrooms, "cap_skin")], (-.34, -.24, .96), (.50, .28, 1.90), .0060, 560, "guise"),
}
## Corredo → i suoi pezzi, e chi sta fermo su un osso solo (gli altri si piegano col corpo che hanno sotto).
GUISES = {"shroud": ("Shroud", "Cords"), "warrior": ("Helm", "Mail", "Boards", "Fittings", "Baldric", "Arrows"), "roots": ("Roots",)}
RIGID = {"Helm": "mixamorig:Head", "Boards": "mixamorig:Spine1", "Fittings": "mixamorig:Spine1", "Arrows": "mixamorig:Spine1"}

PAINT = {"linen": linen, "hemp": hemp, "old_paint": old_paint, "shaft": shaft, "cap_skin": cap_skin, "moss_green": moss_green}
THIN = {"Shroud", "Cords", "Boards", "Fittings", "Arrows", "Baldric", "Mail"}
FINE = {"Mail", "Helm"}
MIRRORED = ()
ATLASES = {"guise": 1.0}
DENSITY = {"Shroud": .75, "Cords": .7, "Helm": 1.25, "Mail": .8, "Boards": .75, "Fittings": .8, "Baldric": .6, "Arrows": .6, "Roots": .7}
UNSEEN = {"Shroud": shroud_unseen, "Mail": mail_unseen, "Helm": helm_unseen}
NEAR = {"Helm": ["Helm", "Mail"], "Boards": ["Boards", "Fittings"], "Fittings": ["Boards", "Fittings"]}
SHADE = .25
