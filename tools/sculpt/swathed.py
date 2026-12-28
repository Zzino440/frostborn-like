"""Il Veglio, morto delle cripte (docs/dungeon.md → «Le figure delle cripte»): alto e stretto, avvolto nelle bende da capo a piedi, una veste
di strisce che striscia per terra, due monete sugli occhi con la luce che filtra attorno. Chi chiama i morti ha il cappuccio (`Hood`) e la
verga di ferro coi sonagli (`Staff`); chi ha le braci è bruciato (colore `body_burnt`, luce `body_embers`). A metà vita le bende del petto
(`Wraps`) si strappano e le monete (`Coins`) cadono. Forme e colori; la mesh e le texture le fa `build.py`. Misure in metri, corpo in posa a
T alto 2,00: in gioco lo ingrandisce CryptDead."""
import numpy as np

from bones import arm as arm_weights, hand, leg as leg_weights, ramp, spine, whole
from paint import flat, iron, mix, rgb
from sdf import *

D = 1.0    # 1 = forma fine (texture), 0 = forma grossa (mesh)

JOINTS = {   # solo la sinistra: la destra è lo specchio
    "B-root": (0, 0, 0), "B-hips": (0, .0, 1.06), "B-spine": (0, .02, 1.16), "B-chest": (0, .025, 1.34), "B-neck": (0, .005, 1.655), "B-head": (0, -.03, 1.770),
    "B-jaw": (0, -.03, 1.815), "B-shoulder": (.02, .02, 1.575), "B-upperArm": (.162, .022, 1.582), "B-forearm": (.500, .024, 1.574), "B-hand": (.856, .010, 1.566),
    "B-thigh": (.085, .0, 1.03), "B-shin": (.098, -.015, .555), "B-foot": (.103, .025, .080), "B-toe": (.108, -.120, .02),
}
HAND = 1.38    # le mani rispetto a quelle del corpo v10
FINGERS = hand(JOINTS["B-hand"], HAND)
JOINTS.update({f"B-{n}0{i + 1}": q[i] for n, q in FINGERS.items() for i in range(3)})
FIST = (.112, -.010, -.034)

# quello che tiene: la verga nel pugno destro, dritta in avanti come vuole la posa a T
ROD = "Rod"
_w = JOINTS["B-hand"]
PROPS = {"Rod": ((-_w[0] - FIST[0], _w[1] + FIST[1], _w[2] + FIST[2]), np.array([(1, 0, 0), (0, 0, -1), (0, 1, 0)]), "B-hand.R")}
HELD = {"staff": "Rod"}

# quello che pende: perno, punta, chi lo porta, come (motion.py → SWINGS). La veste ha due ossa per lato, dietro una terza che striscia per terra
def _R(z):
    """La veste a quell'altezza: larga, profonda, dov'è il suo centro. Stretta fino alle ginocchia, poi si apre."""
    at = (0, .25, .50, .80, 1.12)
    return np.interp(z, at, (.250, .196, .160, .142, .127)), np.interp(z, at, (.240, .182, .142, .114, .094)), np.interp(z, at, (.042, .032, .024, .016, .010))



def _gown(way, z0, z1):
    out = []
    for z in (z0, z1):
        x, y, c = _R(z)
        out.append((way[0] * x, c + way[1] * y, z))
    return tuple(out)


HANGING = {}
for _n, _way in (("F", (0, -1)), ("L", (1, 0)), ("R", (-1, 0)), ("B", (0, 1))):
    HANGING[f"Gown{_n}1"] = (*_gown(_way, 1.05, .55), "B-hips", "gown")
    HANGING[f"Gown{_n}2"] = (*_gown(_way, .55, .05), f"Gown{_n}1", "gown")
HANGING["Train"] = ((0, .235, .045), (0, .66, .012), "GownB2", "train")
HANGING["Scarf1"] = ((0, .105, 1.62), (0, .165, 1.24), "B-chest", "rag")
HANGING["Scarf2"] = ((0, .165, 1.24), (0, .215, .86), "Scarf1", "rag")
for _side, _s in ((".L", 1), (".R", -1)):
    HANGING["Cuff" + _side] = ((_s * .74, .018, 1.548), (_s * .74, .018, 1.17), "B-forearm" + _side, "rag")


def mirror(p):
    q = p.copy()
    q[:, 0] = np.abs(q[:, 0])
    return q


# --- le bende ------------------------------------------------------------------------------------------------------------------------

def _dice(k, seed):
    h = np.sin(k * 12.9898 + seed * 78.233) * 43758.5453
    return (h - np.floor(h)).astype(F)


# giri di benda, parte per parte: (verso, passo, larghezza, seme)
ON_TORSO = [((.06, .12, 1), .062, .064, 1), ((.60, .05, 1), .125, .060, 2), ((-.55, -.10, 1), .140, .056, 3)]
ON_ARM = [((1, .22, .15), .042, .046, 4), ((1, -.55, .40), .090, .046, 5)]
ON_LEG = [((.12, .10, 1), .050, .054, 6), ((-.45, .25, 1), .105, .055, 7)]
ON_HEAD = [((.12, .20, 1), .031, .035, 8), ((.78, -.22, .70), .060, .036, 9), ((-.60, .45, .72), .066, .034, 10)]
ON_GOWN = [((.13, .10, 1), .064, .070, 14), ((-.36, .06, 1), .130, .064, 19), ((.30, -.12, 1), .170, .050, 20)]
ON_CHEST = [((.75, .0, .72), .072, .066, 11), ((-.75, .0, .72), .078, .064, 12), ((0, .06, 1), .105, .060, 13)]


def bands(p, sets):
    """Le bende che lo avvolgono: ogni giro sta in un piano di traverso al suo verso, largo e spesso a modo suo; dove due si incrociano si
    vede quello più in alto. → (quanto sporge, che giro è, quanto è lontano dal suo orlo)"""
    n = len(p)
    high, who, hem = np.zeros(n, F), np.zeros(n, F), np.zeros(n, F)
    wave = .016 * (noise(p, .08, 3) - .5) + .005 * (noise(p, .012, 5) - .5)
    for i, (way, step, wide, seed) in enumerate(sets):
        u = p @ (V(*way) / np.linalg.norm(way)).astype(F) + wave
        k = np.round(u / step)
        h, g = _dice(k, seed), _dice(k, seed + 31)
        inside = wide * (.40 + .16 * h) - np.abs(u - k * step - (g - .5) * step * .45)
        tall = np.where(g > .10, (.0020 + .0052 * _dice(k, seed + 57) + .0011 * smooth(.007, .001, inside)) * smooth(0, .0014, inside), 0)
        up = tall > high
        high, who, hem = np.where(up, tall, high), np.where(up, k + 1000 * (i + 1), who), np.where(up, inside, hem)
    return high.astype(F), who, hem


def creases(p, who, sets):
    """Le pieghe della stoffa tirata: lunghe nel verso della benda, mai due giri uguali."""
    way = (V(*sets[0][0]) / np.linalg.norm(sets[0][0])).astype(F)
    q = p * F(.22) + (p @ way)[:, None] * way * F(.78) + (who % 17)[:, None] * F(.013)
    return .0024 * (noise(q, .0062, 6) - .5) + .0018 * (noise(p, .024, 9) - .5)


def wrapped(base, sets):
    """`base` con le bende sopra (solo dove ci sono: nei vuoti si vede la pelle)."""
    def f(p):
        d = base(p)
        if not D:
            return d - .004
        high, who, _ = bands(p, sets)
        return np.where(high > 0, d - high - creases(p, who, sets), d + .004)
    return f


def bare(base):
    """La pelle sotto: secca, tirata."""
    return lambda p: base(p) + D * (.0010 + .0022 * fbm(p * V(1, 1, .6), .014, 3))


# --- busto ---------------------------------------------------------------------------------------------------------------------------

def body(p):
    """Petto stretto, spalle che cadono, vita lunga: senza dettagli, intero."""
    q = mirror(p)
    d = join(egg(p, (0, .024, 1.470), (.134, .102, .195)), egg(q, (.082, .026, 1.570), (.080, .064, .058)), .05)
    d = join(d, limb(p, (0, .028, 1.33), (0, .016, 1.14), .084, .086), .06)
    d = join(d, egg(p, (0, .010, 1.085), (.116, .084, .085)), .04)
    d = join(d, limb(p, (0, .012, 1.62), (0, -.026, 1.775), .049, .042), .04)
    d = join(d, limb(q, (.07, .024, 1.584), (.158, .022, 1.582), .050, .042), .03)
    return join(d, limb(p, (0, .092, 1.18), (0, .112, 1.40), .018, .022), .02)


HOLE = ((0, -.118, 1.462), (.084, .078, .140))      # il petto aperto


def torso(p):
    return cut(body(p), egg(p, *HOLE), .018)


def _open(p):
    """1 dentro il buco del petto, con l'orlo strappato."""
    d = egg(p, HOLE[0], (HOLE[1][0] * 1.03, HOLE[1][1] * 1.05, HOLE[1][2] * 1.03)) + (fbm(p, .035, 13) - .5) * .030
    return smooth(.004, -.004, d)


def ribs(p):
    """Quanto si è sulla cresta di una costola, 0–1: scendono dallo sterno verso i fianchi."""
    s = p[:, 2] + .55 * np.abs(p[:, 0]) + .15 * p[:, 1]
    return (.5 + .5 * np.cos(2 * np.pi * s / .044)) ** 1.6


def sternum(p):
    return smooth(.013, .007, np.abs(p[:, 0]) + .10 * np.maximum(p[:, 2] - 1.50, 0) * 0)


def cage(p):
    """Le costole nude nel buco."""
    if not D:
        return np.full(len(p), 9.0, F)
    k = np.maximum(ribs(p), sternum(p))
    return np.maximum(torso(p) - .012 * k + .004, .5 - _open(p))


def heart(p):
    """Quello che arde fra una costola e l'altra."""
    return np.maximum(torso(p) + .002, .5 - _open(p)) if D else np.full(len(p), 9.0, F)


def trunk_bands(p):
    d = wrapped(torso, ON_TORSO)(p)
    return np.maximum(d, _open(p) * .02 - .008) if D else d


def wraps(p):
    """Le bende incrociate sul petto, un pezzo a parte: a metà vita si strappano."""
    d = body(p)
    high = 0.0
    if D:
        high, who, _ = bands(p, ON_CHEST)
        high = high * 1.35 + creases(p, who, ON_CHEST)
    q = np.abs(d - .0125) - .0075 - high
    top, low = 1.600 + .028 * np.cos(np.arctan2(p[:, 0], -p[:, 1])), 1.292 + .020 * (noise(p, .03, 4) - .5)
    q = np.maximum(q, np.maximum(p[:, 2] - top, low - p[:, 2]))
    return np.maximum(q, np.abs(p[:, 0]) - .150)


# --- veste ---------------------------------------------------------------------------------------------------------------------------

LOOSE = 13      # le strisce sciolte, dalle ginocchia in giù


def _strip(k):
    h, g, j = (float(_dice(np.array([k * 1.0]), s)[0]) for s in (21, 22, 23))
    return h, g, j, -np.pi + 2 * np.pi * (k + .5 + .40 * (h - .5)) / LOOSE


def _wound(p):
    """Dai fianchi alle ginocchia: le gambe legate insieme, un giro di benda sull'altro, con gli strappi."""
    z = p[:, 2]
    rx, ry, cy = _R(z)
    th = np.arctan2(p[:, 0] / rx, -(p[:, 1] - cy) / ry)
    away = (np.hypot(p[:, 0] / rx, (p[:, 1] - cy) / ry) - 1) * (rx + ry) * .5
    t = np.clip((1.12 - z) / .6, 0, 1)
    high = 0
    if D:
        high, who, _ = bands(p, ON_GOWN)
        high = high * 1.3 + creases(p, who, ON_GOWN)
    d = np.abs(away - .006 * t * np.sin(th * 5 + 1) + .004 * t * np.sin(th * 9 + z * 9)) - .0056 - high
    end = .50 + .13 * noise(np.stack([th * .3, th * 0, th * 0], 1), .020, 9) + .05 * np.sin(th * 3 + 1)
    d = np.maximum(d, np.maximum(end - z, z - 1.092))
    for at, top, wide in ((.55, .86, .17), (-1.25, .78, .15), (2.35, .82, .16), (-2.6, .72, .13)):                         # strappi che salgono dal basso
        a = np.arctan2(np.sin(th - at), np.cos(th - at))
        d = np.maximum(d, (wide * np.clip((top - z) / .30, 0, 1) - np.abs(a + .10 * np.sin(z * 30))) * (rx + ry) * .5)
    return d


def _loose(p):
    """Dalle ginocchia in giù: capi di benda sciolti, sfilacciati; dietro arrivano a terra."""
    z = p[:, 2]
    rx, ry, cy = _R(z)
    th = np.arctan2(p[:, 0] / rx, -(p[:, 1] - cy) / ry)
    size = (rx + ry) * .5
    away = (np.hypot(p[:, 0] / rx, (p[:, 1] - cy) / ry) - 1) * size
    t = np.clip((.70 - z) / .70, 0, 1)
    jag = noise(np.stack([th * .30, th * 0, z * .15], 1), .010, 9)
    out = np.full(len(p), 9.0, F)
    for k in range(LOOSE):
        h, g, j, mid = _strip(k)
        lean = mid + .30 * (j - .5) * t + (.05 + .07 * t) * np.sin(z * (9 + 4 * h) + 6 * g)                                # serpeggia
        a = np.arctan2(np.sin(th - lean), np.cos(th - lean))
        back = np.cos(mid) < -.55
        wide = (.036 + .020 * g) * (1 - .30 * t) + .006 * np.sin(z * 17 + 5 * h)                                          # metri: mezza benda
        hem = (.012 if back else .030 + .26 * g ** 1.5) + .10 * np.abs(jag - .45)
        lift = (.012, -.009)[k % 2] * (1 - .3 * t) + .016 * t * np.sin(z * (11 + 3 * j) + 5 * h) + .030 * smooth(.14, .0, z - hem) * h
        fold = (.004 + .010 * t) * np.sin(a * (7 + 4 * j) + 6 * h + 4 * z) + D * .0016 * np.sin(a * 40 + 5 * noise(p, .09, k))
        d = np.maximum(np.abs(away - lift - fold) - .0046, np.abs(a) * size - wide)
        out = np.minimum(out, np.maximum(d, np.maximum(hem - z, z - .60 - .10 * g)))
    return out


def belt(p):
    """Le bende girate strette sui fianchi, da cui pende la veste."""
    rx, ry, cy = _R(p[:, 2])
    away = (np.hypot(p[:, 0] / rx, (p[:, 1] - cy) / ry) - 1) * (rx + ry) * .5
    q = p[:, 2] - 1.098 - .012 * np.sin(np.arctan2(p[:, 0], -p[:, 1]) * 2 + .8)
    high = bands(p, [((.18, .1, 1), .026, .030, 15), ((-.25, .1, 1), .050, .026, 16)])[0] if D else 0
    return cut(away - .021 - high, -(np.abs(q) - .040), .010)


TRAILS = [(.150, .48), (.198, .22), (.226, .085), (.262, .028), (.34, .012), (1.2, .010)]      # da sotto la veste, giù, e steso per terra: (y, z)


def train(p):
    """Lo strascico: tre strisce che scendono da sotto la veste e si stendono per terra dietro di lui."""
    q = p[:, 1:]
    near, s, at = np.full(len(p), 9.0, F), np.zeros(len(p), F), 0.0
    for a, b in zip(TRAILS, TRAILS[1:]):
        a, b = np.array(a, F), np.array(b, F)
        long = np.linalg.norm(b - a)
        t = np.clip((q - a) @ (b - a) / long ** 2, 0, 1)
        d = np.linalg.norm(q - a - t[:, None] * (b - a), axis=1)
        s, near, at = np.where(d < near, at + t * long, s), np.minimum(near, d), at + long
    out = np.full(len(p), 9.0, F)
    for k, (x0, bend, far, wide) in enumerate(((-.085, -.05, .80, .040), (.010, .03, .94, .046), (.092, .06, .72, .036))):
        x = p[:, 0] - x0 - bend * np.clip((s - .42) / .5, 0, 1.2) - .012 * np.sin(s * 23 + k)
        w = wide * (1 - .35 * np.clip((s - .42) / .5, 0, 1.2)) + .008 * np.sin(s * 31 + 3 * k)
        fold = .006 * np.maximum(np.sin(s * 26 + 2 * k), 0) + .004 * np.sin(x * 95 + k)
        end = far - .07 * noise(p * V(1, 0, 0), .010, 4 + k)
        out = np.minimum(out, np.maximum(np.maximum(np.abs(near - fold) * .8 - .0046, np.abs(x) - w), np.maximum(.004 - s, s - end)))
    return out - (D * .0012 * noise(p, .010, 4))


def scarf(p):
    """Due capi di benda che gli scendono dalla nuca lungo la schiena."""
    out = np.full(len(p), 9.0, F)
    for k, (x0, bend, low, wide) in enumerate(((-.048, -.020, .92, .034), (.040, .030, 1.03, .040))):
        t = np.clip((1.63 - p[:, 2]) / .75, 0, 1.1)
        x = p[:, 0] - x0 - bend * t - .012 * np.sin(p[:, 2] * 13 + k * 2)
        y = .108 + .100 * t ** .9 + (.005 + .006 * t) * np.sin(x * 88 + 2.4 * t + k)
        w = wide * (1 - .25 * t) + .006 * np.sin(p[:, 2] * 27 + k)
        d = np.maximum(np.abs(p[:, 1] - y - .006 * k) - .0050, np.abs(x) - w)
        out = np.minimum(out, np.maximum(d, np.maximum(p[:, 2] - 1.645, low + .10 * np.abs(noise(p * V(1, 0, 0), .013, 8 + k) - .4) - p[:, 2])))
    return out - D * .0012 * noise(p, .010, 4)


# --- testa ---------------------------------------------------------------------------------------------------------------------------

EYE = (.0315, -.1165, 1.850)


def skull(p):
    """Un teschio lungo sotto le bende: arcata, zigomi, guance scavate."""
    q = mirror(p)
    d = join(egg(p, (0, -.028, 1.888), (.071, .092, .092)), egg(p, (0, -.082, 1.822), (.048, .055, .066)), .03)
    d = join(d, limb(q, (.0, -.120, 1.878), (.056, -.094, 1.882), .0125, .012), .012)
    d = join(d, egg(q, (.051, -.090, 1.826), (.016, .029, .013)), .012)
    d = cut(d, egg(q, (.032, -.132, 1.850), (.024, .026, .021)), .010)                                                      # orbite
    d = cut(d, egg(q, (.060, -.094, 1.786), (.023, .036, .028)), .014)                                                      # guance
    d = join(d, limb(p, (0, -.128, 1.846), (0, -.139, 1.818), .0075, .0095), .008)                                          # il naso, sotto la benda
    d = join(d, egg(p, (0, -.108, 1.792), (.036, .032, .017)), .010)
    d = cut(d, egg(p, (0, -.080, 1.762), (.034, .050, .017)), .004)                                                         # il palato
    return join(d, limb(p, (0, .000, 1.695), (0, -.030, 1.825), .037, .042), .02)


def eclipse(p):
    """La luce che filtra attorno alla moneta."""
    q = mirror(p)
    return egg(q, EYE, (.0275, .012, .0265))


def coin(p):
    """La moneta sull'occhio: d'argento annerito, con l'orlo e una croce."""
    q = mirror(p)
    way = V(.20, -1, .06) / np.linalg.norm((.20, -1, .06))
    at = V(EYE[0] + .001, EYE[1] - .0125, EYE[2])
    h = (q - at) @ way
    r = np.linalg.norm(q - at - h[:, None] * way, axis=1)
    d = np.maximum(r - .0205, np.abs(h) - .0030)
    if D:
        u, v = q[:, 0] - at[0], q[:, 2] - at[2]
        relief = np.maximum(smooth(.0028, .0014, np.abs(r - .0180)), smooth(.0024, .0012, np.minimum(np.abs(u), np.abs(v))) * (r < .0150))
        d = d - .0012 * relief
    return d


def throat(p):
    return egg(p, (0, -.058, 1.773), (.027, .037, .013))


def jaw(p):
    q = mirror(p)
    d = join(limb(q, (.052, -.032, 1.817), (.045, -.054, 1.755), .0125, .013), limb(q, (.045, -.054, 1.755), (.017, -.130, 1.735), .013, .0125), .010)
    d = join(d, egg(p, (0, -.137, 1.731), (.021, .014, .016)), .010)
    return join(d, egg(p, (0, -.088, 1.736), (.036, .046, .0085)), .008)


def strands(p):
    """Le bende sulla bocca, strappate: quando la spalanca restano tese da una mascella all'altra."""
    out = np.full(len(p), 9.0, F)
    for k, (x, lean, r) in enumerate(((-.026, .004, .0034), (-.009, -.006, .0046), (.007, .003, .0030), (.022, -.004, .0042))):
        y = -.137 + 3.6 * x * x * 3
        out = np.minimum(out, limb(p, (x, y, 1.797), (x + lean, y - .002, 1.739), r, r * .8))
    return out


def hood(p):
    """Il cappuccio di chi chiama: stretto attorno al viso, a punta molle dietro, cade sulle spalle con l'orlo strappato."""
    th = np.arctan2(p[:, 0], -(p[:, 1] - .02))
    q = mirror(p)
    head = egg(p, (0, -.012, 1.892), (.094, .116, .118))
    head = join(head, limb(p, (0, .050, 1.960), (0, .165, 1.905), .062, .020), .05)
    cape = egg(p, (0, .022, 1.560), (.262, .158, .178))
    cape = join(cape, limb(p, (0, .010, 1.60), (0, -.005, 1.80), .108, .092), .05)
    d = join(head, cape, .045)
    drop = np.clip((1.80 - p[:, 2]) / .30, 0, 1)
    fold = (.002 + .013 * drop) * np.sin(th * 9 + 3 * noise(p, .16, 2)) * smooth(.01, .07, np.hypot(p[:, 0], p[:, 1] - .02)) + .010 * (noise(p, .09, 6) - .5)
    if D:
        fold = fold + .0030 * np.sin(th * 31 + 5 * noise(p, .08, 4)) * drop + .0022 * noise(p, .012, 5)
    d = np.abs(d - fold) - .0062
    d = np.maximum(d, -egg(q, (0, -.150, 1.842), (.064, .098, .112)))                                                      # il viso
    d = np.maximum(d, -egg(p, (0, -.185, 1.640), (.050, .100, .140)))                                                      # aperto sul collo
    return np.maximum(d, 1.462 + .060 * np.abs(noise(np.stack([th * .3, th * 0, th * 0], 1), .012, 9) - .4) * 2 - .030 * np.cos(th) - p[:, 2])


# --- braccia (sinistra) --------------------------------------------------------------------------------------------------------------

SH, EL, WR = JOINTS["B-upperArm"], JOINTS["B-forearm"], JOINTS["B-hand"]


def _arm(p):
    d = join(limb(p, (.115, .024, 1.581), SH, .036, .044), limb(p, SH, EL, .039, .027), .02)
    d = join(d, egg(p, EL, (.032, .032, .032)), .010)
    d = join(d, limb(p, EL, WR, .027, .0195), .014)
    return join(d, egg(p, (WR[0] - .235, .014, WR[2] + .002), (.090, .028, .030)), .02)


def _hand(p):
    palm = egg(p, (WR[0] + .088, .004, WR[2] - .012), (.076, .046, .0125))
    for name, q in FINGERS.items():
        if name != "thumb":
            palm = join(palm, limb(p, (WR[0] + .010, .006 + q[0][1] * .35, WR[2] - .003), (q[0][0], q[0][1], q[0][2] - .002), .0125, .0115), .008)
    palm = join(palm, egg(p, (WR[0] + .052, -.033, WR[2] - .015), (.042, .022, .016)), .014)
    d = join(palm, limb(p, (WR[0] - .04, .010, WR[2]), (WR[0] + .02, .008, WR[2] - .004), .019, .018), .018)
    for name, q in FINGERS.items():
        big = 1.12 if name == "thumb" else .88 if name == "pinky" else 1
        f = limb(p, q[0], q[1], .0118 * big, .0100 * big)
        f = join(f, limb(p, q[1], q[2], .0100 * big, .0088 * big), .003)
        f = join(f, limb(p, q[2], q[3], .0088 * big, .0066 * big), .003)
        for k in (0, 1, 2):
            f = join(f, ball(p, (q[k][0], q[k][1], q[k][2] + .002), .0132 * big), .005)
        d = join(d, f, .007)
    return d


def arm(p):
    return join(_arm(p), _hand(p), .010)


def arm_bands(p):
    d = wrapped(arm, ON_ARM)(p)
    return np.maximum(d, (p[:, 0] - WR[0] - .105) * .5 - .01 * noise(p, .02, 3)) if D else d                                # le dita restano nude


def nails(p):
    out = np.full(len(p), 9.0, F)
    for name, q in FINGERS.items():
        a, b = np.array(q[2]), np.array(q[3])
        way = (b - a) / np.linalg.norm(b - a)
        out = np.minimum(out, limb(p, b - way * .006, b + way * .017 + np.array((0, 0, -.003)), .0062, .0020))
    return out


def cuffs(p):
    """Le strisce che gli pendono dall'avambraccio: con le braccia aperte sono un'ala stracciata."""
    out = np.full(len(p), 9.0, F)
    for k, (x0, low, wide) in enumerate(((.655, 1.33, .028), (.735, 1.20, .034), (.812, 1.27, .026))):
        t = np.clip((1.56 - p[:, 2]) / .36, 0, 1.1)
        x = p[:, 0] - x0 - .018 * np.sin(p[:, 2] * 15 + 2 * k) * t
        y = .016 + .007 * (k - 1) + (.003 + .007 * t) * np.sin(x * 96 + 3 * t + k)
        w = wide * (1 - .30 * t) + .005 * np.sin(p[:, 2] * 34 + k)
        d = np.maximum(np.abs(p[:, 1] - y) - .0046, np.abs(x) - w)
        out = np.minimum(out, np.maximum(d, np.maximum(p[:, 2] - 1.560, low + .08 * np.abs(noise(p * V(1, 0, 0), .011, 5 + k) - .4) - p[:, 2])))
    return out - D * .0012 * noise(p, .010, 4)


# --- gambe (sinistra) ----------------------------------------------------------------------------------------------------------------

HI, KN, AN, TO = JOINTS["B-thigh"], JOINTS["B-shin"], JOINTS["B-foot"], JOINTS["B-toe"]


def leg(p):
    d = limb(p, (.074, .010, 1.05), KN, .062, .038)
    d = join(d, egg(p, (KN[0], KN[1] - .006, KN[2]), (.041, .044, .048)), .012)
    d = join(d, limb(p, KN, AN, .036, .026), .015)
    d = join(d, egg(p, (.100, .024, .41), (.034, .040, .110)), .02)
    d = join(d, join(ball(p, (.104, .048, .040), .032), egg(p, (.103, .018, .082), (.034, .032, .032)), .015), .012)
    d = join(d, limb(p, (.104, .024, .050), (.109, -.115, .027), .031, .027), .015)
    return join(d, egg(p, (.110, -.150, .021), (.040, .036, .020)), .012)


# --- la verga (dritta lungo z, il pugno in 0) -------------------------------------------------------------------------------------------------

def staff(p):
    """Ferro ritorto, una gabbia intrecciata come quella delle indovine, in cima un anello coi sonagli."""
    a = p[:, 2] * 9.0
    u, v = p[:, 0] * np.cos(a) + p[:, 1] * np.sin(a), -p[:, 0] * np.sin(a) + p[:, 1] * np.cos(a)
    square = np.maximum(np.abs(u), np.abs(v)) * .5 + np.hypot(u, v) * .5
    long = np.maximum(-.96 - p[:, 2], p[:, 2] - .46)
    d = np.maximum(square - .0118, long)
    d = np.minimum(d, limb(p, (0, 0, -.95), (0, 0, -1.045), .0135, .003))                                                   # il puntale
    for z, r in ((-.93, .019), (.30, .017), (.455, .024), (.735, .024)):
        d = np.minimum(d, egg(p, (0, 0, z), (r, r, r * .62)))
    t = np.clip((p[:, 2] - .455) / .28, 0, 1)
    wide = .046 * np.maximum(np.sin(np.pi * t), 0) ** .75
    for k in range(4):                                                                                                       # la gabbia
        b = k * np.pi / 2 + 2.6 * t
        d = np.minimum(d, np.maximum(np.hypot(p[:, 0] - wide * np.cos(b), p[:, 1] - wide * np.sin(b)) * .82 - .0066, np.abs(p[:, 2] - .595) - .142))
    d = np.minimum(d, ring(p, (0, 0, .835), (0, 1, 0), .082, .0088))
    d = np.minimum(d, limb(p, (0, 0, .915), (0, 0, 1.005), .0095, .0030))
    for x, z, lean in ((-.050, .752, .3), (.052, .754, -.25), (-.081, .822, .5), (.083, .826, -.4)):                       # i sonagli
        d = np.minimum(d, ring(p, (x * 1.06, .004, z - .024), (lean, .35, .1), .0235, .0050))
    return d + D * .0014 * (fbm(p, .016, 4) - .5)


def soul(p):
    """Il lume nella gabbia."""
    return egg(p, (0, 0, .598), (.0195, .0195, .040))


def grip(p):
    """La benda girata dove la tiene."""
    d = np.maximum(np.hypot(p[:, 0], p[:, 1]) - .0165, np.abs(p[:, 2]) - .105)
    return d - (bands(p, [((.25, .1, 1), .020, .022, 17), ((-.35, .1, 1), .045, .018, 18)])[0] * .8 if D else 0)


# --- quello che cresce, per terra --------------------------------------------------------------------------------------------------------

ICE = [((-.10, .10, 1.57), (-.17, .23, 1.69), .030), ((.09, .12, 1.53), (.13, .27, 1.60), .032), ((.02, .13, 1.44), (.05, .27, 1.46), .026), ((-.05, .12, 1.36), (-.09, .25, 1.35), .024), ((-.16, .05, 1.60), (-.24, .13, 1.73), .024),
       ((.16, .05, 1.60), (.22, .15, 1.70), .026), ((.0, .11, 1.24), (.01, .22, 1.21), .020), ((-.03, .13, 1.50), (-.04, .24, 1.57), .018), ((-.13, .14, .30), (-.20, .25, .36), .022), ((.14, .12, .24), (.23, .21, .27), .024),
       ((.02, .20, .16), (.04, .33, .24), .026), ((.19, .0, .12), (.29, .01, .19), .020)]
ROOTS = [[(-.13, .0, 1.62), (-.09, .13, 1.57), (.02, .165, 1.47), (.11, .12, 1.36), (.13, .0, 1.27), (.06, -.10, 1.18), (-.07, -.10, 1.10)], [(.02, .165, 1.47), (-.05, .15, 1.34), (-.10, .12, 1.20), (-.05, .15, 1.02), (.06, .20, .80), (.02, .23, .55)],
         [(.16, .02, 1.63), (.08, .13, 1.61), (-.01, .15, 1.58), (-.04, .08, 1.68), (.03, .05, 1.74)]]


# --- i pezzi --------------------------------------------------------------------------------------------------------------------------

PARTS = {   # nome: (forme e il loro materiale, scatola, passo della griglia, triangoli, di chi è la texture)
    "torso": ([(trunk_bands, "on_torso"), (bare(torso), "skin"), (cage, "bone"), (heart, "heart"), (belt, "on_belt")], (-.23, -.16, .98), (.23, .20, 1.82), .0054, 1250, "body"),
    "gown": ([(_wound, "on_gown"), (_loose, "linen")], (-.30, -.28, -.01), (.30, .33, 1.14), .0056, 2200, "body"),
    "train": ([(train, "linen")], (-.20, .12, -.01), (.26, .86, .50), .0048, 380, "body"),
    "scarf": ([(scarf, "linen")], (-.13, .06, .88), (.13, .26, 1.66), .0050, 260, "body"),
    "head": ([(wrapped(skull, ON_HEAD), "on_head"), (bare(skull), "skin"), (eclipse, "eye"), (throat, "maw")], (-.10, -.17, 1.68), (.10, .10, 2.0), .0034, 980, "body"),
    "jaw": ([(wrapped(jaw, ON_HEAD), "on_head"), (bare(jaw), "skin")], (-.08, -.17, 1.70), (.08, .0, 1.85), .0030, 260, "body"),
    "strands": ([(strands, "linen")], (-.04, -.16, 1.725), (.04, -.11, 1.81), .0022, 96, "body"),
    "coin": ([(coin, "silver")], (-.07, -.15, 1.81), (.07, -.10, 1.89), .0022, 150, "body"),
    "arm": ([(arm_bands, "on_arm"), (bare(arm), "skin"), (nails, "horn")], (.10, -.15, 1.44), (1.18, .1, 1.64), .0042, 1150, "body"),
    "cuffs": ([(cuffs, "linen")], (.60, -.03, 1.16), (.87, .07, 1.58), .0044, 190, "body"),
    "leg": ([(wrapped(leg, ON_LEG), "on_leg"), (bare(leg), "skin")], (.0, -.21, -.01), (.18, .11, 1.12), .0056, 330, "body"),
    "wraps": ([(wraps, "on_chest")], (-.18, -.14, 1.26), (.18, .19, 1.65), .0050, 560, "body"),
    "hood": ([(hood, "shroud")], (-.29, -.17, 1.40), (.29, .22, 2.04), .0056, 760, "body"),
    "staff": ([(staff, "iron"), (soul, "eye"), (grip, "on_grip")], (-.12, -.05, -1.06), (.12, .05, 1.02), .0042, 900, "body"),
    "ice": ([(crystals(ICE), "ice")], (-.32, -.05, .06), (.32, .38, 1.80), .0068, 250, "growth"),
    "roots": ([(vines(ROOTS, lambda: D, .015), "root")], (-.2, -.16, .50), (.24, .27, 1.80), .0062, 600, "growth"),
}
ATLASES = {"body": 1.0, "growth": .5}
DENSITY = {"head": 1.75, "jaw": 1.5, "coin": 1.6, "strands": .8, "torso": 1.05, "wraps": 1.1, "arm": 1.0, "leg": .55, "gown": .72, "train": .6, "scarf": .7, "cuffs": .7, "hood": .85, "staff": .8}
MIRRORED = ("arm", "leg", "cuffs")
FINE = ("head", "jaw", "coin", "strands", "arm")
THIN = ("gown", "train", "scarf", "cuffs", "wraps", "hood", "staff", "strands", "coin")
NEAR = {"torso": ["torso", "gown"], "gown": ["gown", "leg"], "train": ["train"], "scarf": ["scarf", "torso"], "head": ["head"], "jaw": ["jaw", "head"], "coin": ["coin", "head"], "strands": ["strands"], "leg": ["leg", "gown"], "wraps": ["wraps"], "hood": ["hood", "torso"]}
UNLIT = ("growth",)
OBJECTS = {"Body": ["torso", "gown", "train", "scarf", "head", "jaw", "strands", "arm", "cuffs", "leg"], "Coins": ["coin"], "Wraps": ["wraps"], "Hood": ["hood"], "Staff": ["staff"], "IceBody": ["ice"], "RootsBody": ["roots"]}


# --- colori suoi (gli altri in paint.py) ------------------------------------------------------------------------------------------------

def _soiled(p, c, edge, deep):
    """Terra, muffa e quello che c'era dentro: le macchie che ogni benda si porta dietro."""
    n = len(p)
    c = mix(c, flat(rgb(92, 70, 48), n), smooth(.50, .70, fbm(p, .060, 12)) * .72)
    c = mix(c, flat(rgb(70, 40, 32), n), smooth(.61, .74, fbm(p, .050, 21)) * .6)
    c = mix(c, flat(rgb(92, 98, 74), n), smooth(.58, .75, fbm(p, .080, 27)) * .4)
    c = c * (.91 + .15 * (np.sin((p[:, 0] + p[:, 1]) * 1300) * np.sin(p[:, 2] * 1300) > 0))[:, None]
    c = mix(c, flat(rgb(30, 23, 20), n), np.clip(deep * 1.5, 0, .9))
    return mix(c, flat(rgb(214, 200, 168), n), np.clip(edge * 1.0 - .15, 0, .6))


def cloth_of(sets, grey=0.0):
    """Le bende giro per giro: ognuna ha il suo colore, dal lino chiaro al marrone di chi le ha portate trecento inverni."""
    def paint(p, edge, deep, up):
        n = len(p)
        _, who, hem = bands(p, sets)
        h, g = _dice(who, 41), _dice(who, 43)
        c = mix(flat(rgb(190, 174, 140), n), flat(rgb(122, 102, 76), n), smooth(.1, 1.0, h))
        c = mix(c, flat(rgb(140, 136, 124), n), np.clip(g * .75 + grey, 0, .9))
        c = mix(c, c * .55, smooth(.0055, .0, hem) * .55)                                             # l'orlo sudicio
        return _soiled(p, c, edge, deep), np.full(n, .94), np.zeros(n), 0
    return paint


def paint_linen(p, edge, deep, up):
    """Strisce che pendono: più scure verso il fondo, dove hanno strisciato."""
    n = len(p)
    s = np.stack([p[:, 0], p[:, 1], p[:, 2] * .12], 1)
    c = mix(flat(rgb(172, 156, 124), n), flat(rgb(112, 94, 72), n), smooth(.30, .72, fbm(s, .055, 2)))
    c = mix(c, flat(rgb(132, 128, 118), n), smooth(.42, .70, fbm(s, .070, 33)) * .55)
    low = smooth(.62, .02, p[:, 2] + .16 * (fbm(p, .06, 15) - .5))
    c = mix(c, flat(rgb(66, 52, 40), n), low * .72)
    return _soiled(p, c, edge, deep), np.full(n, .95), np.zeros(n), 0


def paint_shroud(p, edge, deep, up):
    """Il cappuccio: lana scura da lutto, impolverata dove guarda in su."""
    n = len(p)
    c = mix(flat(rgb(70, 62, 60), n), flat(rgb(44, 38, 40), n), fbm(p, .05, 4))
    c = c * (.86 + .26 * noise(p, .005, 9))[:, None]
    c = mix(c, flat(rgb(126, 116, 102), n), smooth(.15, .9, up) * smooth(.35, .7, fbm(p, .045, 8)) * .55)
    c = mix(c, flat(rgb(18, 15, 16), n), np.clip(deep * 1.3, 0, .88))
    return mix(c, flat(rgb(142, 128, 110), n), np.clip(edge * 1.0 - .2, 0, .55)), np.full(n, .96), np.zeros(n), 0


def paint_skin(p, edge, deep, up):
    """Pelle di mummia: cuoio nero, lucida dove tira."""
    n = len(p)
    c = mix(flat(rgb(74, 56, 46), n), flat(rgb(44, 34, 31), n), fbm(p, .03, 3))
    c = mix(c, flat(rgb(20, 16, 16), n), np.clip(deep * 1.2, 0, .85))
    return mix(c, flat(rgb(134, 106, 82), n), np.clip(edge * 1.0 - .15, 0, .6)), np.full(n, .55), np.zeros(n), 0


def paint_silver(p, edge, deep, up):
    n = len(p)
    c = mix(flat(rgb(118, 116, 116), n), flat(rgb(70, 66, 70), n), fbm(p, .012, 3))
    c = mix(c, flat(rgb(26, 23, 24), n), np.clip(deep * 1.7, 0, .92))
    return mix(c, flat(rgb(214, 212, 204), n), np.clip(edge * 1.4 - .1, 0, .9)), np.full(n, .38), np.full(n, .85), 0


def paint_heart(p, edge, deep, up):
    """Fra le costole: buio ai bordi, acceso in fondo."""
    n = len(p)
    lit = smooth(.150, .030, np.linalg.norm((p - V(0, -.05, 1.462)) * V(1.15, .4, .82), axis=1)) * (.55 + .45 * noise(p, .02, 4))
    return mix(flat(rgb(26, 14, 12), n), flat(rgb(168, 96, 62), n), lit), np.full(n, .6), np.zeros(n), np.clip(lit * 1.05, 0, 1)


def paint_maw(p, edge, deep, up):
    n = len(p)
    return flat(rgb(120, 58, 44), n), np.full(n, .5), np.zeros(n), .8


def _mark(name, q):
    """Quanto è bruciato chi ha le braci, 0–1: mani e avambracci, l'orlo della veste, la bocca, chiazze ovunque."""
    p = q
    n = fbm(p, .055, 51)
    hands = smooth(.40, .66, np.abs(p[:, 0]) + .16 * (n - .5)) if name in ("arm", "cuffs") else 0
    hem = smooth(.70, .16, p[:, 2] + .36 * (n - .5)) if name in ("gown", "train", "leg") else 0
    mouth = smooth(.105, .050, np.linalg.norm((p - V(0, -.13, 1.765)) * V(1, .8, .9), axis=1) + .03 * (n - .5)) if name in ("head", "jaw", "strands") else 0
    chest = smooth(.20, .09, np.linalg.norm((p - V(0, -.12, 1.46)) * V(1, .8, .8), axis=1) + .30 * (n - .5)) if name in ("torso", "wraps") else 0
    rest = smooth(.54, .66, fbm(p, .085, 57)) * .9
    return np.clip(np.maximum.reduce([np.broadcast_to(np.asarray(x, F), (len(p),)) for x in (hands, hem, mouth, chest, rest)]), 0, 1)


def burnt(name, q, color, edge, deep):
    """Il colore di chi ha le braci: lino annerito, carbone crepato, cenere sugli orli."""
    if name in ("staff", "hood", "coin"):
        return color
    n = len(q)
    much = _mark(name, q)
    f1, f2 = cells(q, .020, 4)
    coal = mix(flat(rgb(30, 26, 26), n), flat(rgb(52, 45, 43), n), fbm(q, .018, 3))
    coal = mix(coal, flat(rgb(128, 122, 118), n), np.clip(edge * 1.1 - .2, 0, .6) + .35 * smooth(.62, .75, fbm(q, .03, 61)))         # cenere
    coal = coal * (.55 + .45 * smooth(.02, .14, f2 - f1))[:, None]
    toast = mix(color, color * V(.62, .47, .36), smooth(.05, .45, much))
    return mix(toast, coal, smooth(.42, .62, much))


def embers(name, q, n):
    """La luce di chi ha le braci: il fuoco che corre lungo l'orlo del bruciato e arde nelle crepe delle mani."""
    if name in ("staff", "hood", "coin"):
        return 0.0
    much = _mark(name, q)
    e = .004
    steep = np.linalg.norm(np.stack([_mark(name, q + V(*way) * e) - much for way in ((1, 0, 0), (0, 1, 0), (0, 0, 1))], 1), axis=1) / e
    front = smooth(.0065, .0015, np.abs(much - .50) / np.maximum(steep, 2.0)) * smooth(.42, .60, noise(q, .035, 71)) * .9            # la linea del fuoco, larga uguale ovunque
    f1, f2 = cells(q + (np.stack([noise(q, .02, 3), noise(q, .02, 5), noise(q, .02, 8)], 1) - .5) * .018, .030, 6)
    hot = smooth(.60, .90, np.abs(q[:, 0])) if name == "arm" else .55 * smooth(.58, .76, noise(q, .075, 73))
    cracks = smooth(.12, .02, f2 - f1) * smooth(.50, .80, much) * hot
    halo = .22 * smooth(.40, .10, f2 - f1) * smooth(.60, .90, much) * hot
    return np.clip(np.maximum(np.maximum(front, cracks), halo), 0, 1)


EXTRA = {"embers": ("body", embers)}                                              # altre mappe della luce: nome: (texture, funzione)
SKINS = {"burnt": ("body", burnt)}                                                # altri colori: nome: (texture, funzione dal colore di base)
PAINT = {"on_torso": cloth_of(ON_TORSO), "on_belt": cloth_of([((.18, .1, 1), .026, .030, 15), ((-.25, .1, 1), .050, .026, 16)]), "on_head": cloth_of(ON_HEAD), "on_arm": cloth_of(ON_ARM), "on_leg": cloth_of(ON_LEG), "on_gown": cloth_of(ON_GOWN, .1),
         "on_chest": cloth_of(ON_CHEST), "on_grip": cloth_of([((.25, .1, 1), .020, .022, 17), ((-.35, .1, 1), .045, .018, 18)]), "linen": paint_linen, "shroud": paint_shroud, "skin": paint_skin, "silver": paint_silver, "heart": paint_heart,
         "maw": paint_maw}


# --- pesi -------------------------------------------------------------------------------------------------------------------------------

def _torso(v):
    w = spine(v, (1.09, 1.22), (1.26, 1.42), (1.63, 1.72))
    x, z = np.abs(v[:, 0]), v[:, 2]
    arm = ramp(.105, .185, x) * ramp(1.47, 1.55, z) * .8
    w = {k: k0 * (1 - arm) for k, k0 in w.items()}
    head = ramp(1.735, 1.795, z)
    w["B-neck"], w["B-head"] = w["B-neck"] * (1 - head), w["B-neck"] * head
    w["B-shoulder.L"], w["B-shoulder.R"] = arm * (v[:, 0] > 0), arm * (v[:, 0] < 0)
    return w


def _head(v):
    neck = ramp(1.795, 1.735, v[:, 2]) * ramp(-.075, -.05, v[:, 1])
    return {"B-head": 1 - neck, "B-neck": neck}


def _skirt(v):
    """La veste: davanti, dietro e ai lati, sopra e sotto il ginocchio."""
    rx, ry, cy = _R(v[:, 2])
    th = np.arctan2(v[:, 0] / rx, -(v[:, 1] - cy) / ry)
    down, low = ramp(1.075, .93, v[:, 2]), ramp(.64, .46, v[:, 2])
    out = {"B-hips": 1 - down}
    for n, a in (("F", 0), ("L", np.pi / 2), ("R", -np.pi / 2), ("B", np.pi)):
        k = np.maximum(np.cos(th - a), 0) ** 2 * down
        out[f"Gown{n}1"], out[f"Gown{n}2"] = k * (1 - low), k * low
    return out


def _train(v):
    floor = ramp(.225, .30, v[:, 1])
    return {**{k: x * (1 - floor) for k, x in _skirt(v).items()}, "Train": floor}


def _hood(v):
    head, neck = ramp(1.715, 1.795, v[:, 2]), ramp(1.60, 1.70, v[:, 2])
    x = np.abs(v[:, 0])
    side = ramp(.11, .24, x) * .75 * (1 - neck)
    rest = (1 - neck) - side
    return {"B-head": head, "B-neck": neck * (1 - head), "B-chest": rest, "B-shoulder.L": side * .5 * (v[:, 0] > 0), "B-upperArm.L": side * .5 * (v[:, 0] > 0), "B-shoulder.R": side * .5 * (v[:, 0] < 0), "B-upperArm.R": side * .5 * (v[:, 0] < 0)}


def _back(v):
    """Ghiaccio e radici: addosso come il busto, e sulla veste sotto la vita."""
    low = ramp(1.12, 1.02, v[:, 2])
    out = {k: x * (1 - low) for k, x in _torso(v).items()}
    for k, x in _skirt(v).items():
        out[k] = out.get(k, 0) + x * low
    return out


WEIGHTS = {"torso": _torso, "wraps": _torso, "gown": _skirt, "train": _train,
           "scarf": lambda v: {"B-chest": ramp(1.52, 1.60, v[:, 2]), "Scarf1": (1 - ramp(1.52, 1.60, v[:, 2])) * ramp(1.16, 1.32, v[:, 2]), "Scarf2": 1 - ramp(1.16, 1.32, v[:, 2])},
           "head": _head, "coin": whole("B-head"), "jaw": whole("B-jaw"), "strands": lambda v: {"B-head": ramp(1.752, 1.782, v[:, 2]), "B-jaw": 1 - ramp(1.752, 1.782, v[:, 2])}, "hood": _hood, "staff": whole("Rod"),
           "arm": lambda v: arm_weights(v, FINGERS, (.115, .200), (.457, .545), (.815, .872), (WR[0] + .083, .006, WR[2] - .011), (.078, .054, .022)),
           "cuffs": lambda v: {"B-forearm.L": ramp(1.505, 1.545, v[:, 2]), "Cuff.L": 1 - ramp(1.505, 1.545, v[:, 2])},
           "leg": lambda v: leg_weights(v, (1.10, .97), (.615, .50), (.135, .080), (-.095, -.135)), "ice": _back, "roots": _back}
