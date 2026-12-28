"""Lo Scarno, morto delle cripte (docs/dungeon.md → «Le figure delle cripte»): morto di fame e murato vivo, pelle sulle ossa, vertebre
che la bucano, braccia troppo lunghe nere fino al gomito, artigli, un collare con la catena strappata. Va a quattro zampe. Chi salta ha i
capelli lunghi e il sudario di traverso (`Hair`); chi beve è calvo, con le vene accese sotto la pelle (texture `body_veins`). Forme e colori; la mesh e le
texture le fa `build.py`. Misure in metri, corpo in posa a T alto 1,80: in gioco lo ingrandisce CryptDead."""
from functools import lru_cache

import numpy as np
from scipy.spatial import cKDTree

from bones import arm as arm_weights, hand, leg as leg_weights, ramp, spine, whole
from paint import flat, mix, rgb
from sdf import *

D = 1.0    # 1 = forma fine (texture), 0 = forma grossa (mesh)

JOINTS = {   # solo la sinistra: la destra è lo specchio
    "B-root": (0, 0, 0), "B-hips": (0, .0, .94), "B-spine": (0, .02, 1.02), "B-chest": (0, .025, 1.18), "B-neck": (0, .005, 1.465), "B-head": (0, -.03, 1.575),
    "B-jaw": (0, -.03, 1.62), "B-shoulder": (.02, .02, 1.40), "B-upperArm": (.178, .022, 1.41), "B-forearm": (.508, .024, 1.40), "B-hand": (.878, .010, 1.392),
    "B-thigh": (.092, .0, .915), "B-shin": (.108, -.02, .485), "B-foot": (.113, .025, .075), "B-toe": (.118, -.125, .02),
}
HAND = 1.55    # le mani rispetto a quelle del corpo v10
FINGERS = hand(JOINTS["B-hand"], HAND)
JOINTS.update({f"B-{n}0{i + 1}": q[i] for n, q in FINGERS.items() for i in range(3)})
FIST = (.12, -.008, -.03)
PROPS, HELD = {}, {}

# quello che pende: perno, punta, chi lo porta, come (motion.py → SWINGS)
HANGING = {"HairL": ((.062, -.03, 1.68), (.095, -.045, 1.33), "B-head", "hair"), "HairR": ((-.062, -.03, 1.68), (-.095, -.045, 1.33), "B-head", "hair"), "HairB": ((0, .05, 1.68), (0, .10, 1.30), "B-head", "hair"),
           "ClothF": ((0, -.095, .985), (0, -.12, .56), "B-hips", "rag"), "ClothB": ((0, .10, .985), (0, .13, .55), "B-hips", "rag"),
           "Rag": ((.095, .13, 1.42), (.10, .175, 1.02), "B-chest", "rag"), "Chain": ((0, -.085, 1.455), (0, -.10, 1.225), "B-chest", "chain")}


def mirror(p):
    q = p.copy()
    q[:, 0] = np.abs(q[:, 0])
    return q


# --- busto ---------------------------------------------------------------------------------------------------------------------------

_BACK_Z, _BACK_Y = (.92, 1.0, 1.08, 1.18, 1.30, 1.40, 1.47, 1.53), (.088, .092, .094, .112, .136, .128, .084, .052)     # dove passa la spina, dal lato


def trunk(p):
    """Costole, vita scavata, bacino: senza dettagli."""
    q = mirror(p)
    d = join(egg(p, (0, .024, 1.285), (.142, .108, .205)), egg(q, (.085, .026, 1.395), (.088, .072, .070)), .05)
    waist = limb(p * V(.9, 1, 1), (0, .030, 1.14), (0, .020, .99), .070, .074)
    d = join(d, waist, .06)
    hip = join(egg(p, (0, .012, .955), (.118, .082, .078)), egg(q, (.092, -.026, 1.0), (.030, .046, .028)), .025)            # le creste del bacino sporgono
    d = join(d, hip, .035)
    d = cut(d, egg(p, (0, -.125, 1.095), (.095, .072, .105)), .05)                                                         # il ventre che non c'è più
    d = join(d, limb(p, (0, .012, 1.44), (0, -.028, 1.585), .047, .040), .04)
    return d


def ribs(p):
    """Quanto si è sulla cresta di una costola, 0–1: scendono dalla schiena verso il davanti."""
    s = p[:, 2] - .42 * (p[:, 1] - .024) - .10 * np.abs(p[:, 0])
    k = .5 + .5 * np.cos(2 * np.pi * s / .0385)
    where = smooth(1.085, 1.14, s) * smooth(1.455, 1.40, s) * smooth(.020, .045, np.abs(p[:, 0]))
    return k ** 1.4, where


def wound(p):
    """Dove la pelle si è aperta: 1 dentro lo strappo. Uno sulla schiena (si vede dall'alto), uno sul fianco."""
    jag = (fbm(p, .035, 13) - .5) * .06
    a = np.linalg.norm((p - V(-.072, .125, 1.235)) * V(1, .8, .72), axis=1) - .052 + jag
    b = np.linalg.norm((p - V(.128, -.02, 1.20)) * V(.8, 1, .8), axis=1) - .046 + jag
    return smooth(.006, -.006, np.minimum(a, b))


def skin(p):
    q = mirror(p)
    d = trunk(p)
    k, where = ribs(p)
    d = d - (.0042 + D * .0060) * (k - .55) * where
    blade = egg(q, (.088, .112, 1.355), (.046, .020, .082))                                                                  # scapole
    blade = join(blade, limb(q, (.040, .138, 1.392), (.158, .070, 1.436), .010, .014), .018)
    d = join(d, blade, .014)
    d = join(d, limb(q, (.014, -.070, 1.425), (.165, .000, 1.442), .0105, .012), .014)                                       # clavicole
    d = join(d, limb(q, (.040, -.030, 1.44), (.028, -.052, 1.59), .011, .009), .012)                                         # corde del collo
    d = join(d, limb(q, (.10, .024, 1.41), (.160, .022, 1.41), .049, .034), .03)                                             # attacco della spalla: il resto è del braccio
    d = join(d, limb(p, (0, .100, .96), (0, .118, 1.20), .020, .024), .02)
    pull = np.sin(p[:, 2] * 160 + 6 * np.abs(p[:, 0]) * 10) * smooth(1.14, 1.08, p[:, 2]) * smooth(.98, 1.02, p[:, 2])       # la pelle tirata fra costole e bacino
    d = d - D * (.0016 * pull + .0022 * fbm(p * V(1, 1, .6), .016, 3)) + D * .013 * wound(p)
    return d


def backbone(p):
    """Le vertebre che hanno bucato la pelle, ognuna con la sua punta."""
    out = np.full(len(p), 9.0, F)
    for k in range(14):
        z = .935 + .0425 * k
        y = float(np.interp(z, _BACK_Z, _BACK_Y)) + .004
        big = 1.12 + .33 * np.sin(np.pi * min(1, max(0, (z - 1.05) / .42)))                                                # più grosse fra le scapole
        v = join(egg(p, (0, y, z), (.0165 * big, .015, .0145)), limb(p, (0, y + .006, z + .002), (.004 * np.sin(k * 2.3), y + .030 * big, z - .014), .0085 * big, .0028), .006)
        out = np.minimum(out, v)
    return out - D * .0016 * noise(p, .007, 2)


def bared(p):
    """Le costole nude dentro gli strappi."""
    k, _ = ribs(p)
    return np.maximum(trunk(p) + .004 - .0085 * (k - .35), .5 - wound(p) * 1.0) if D else np.full(len(p), 9.0, F)


def flesh(p):
    """Il buio fra una costola nuda e l'altra."""
    return np.maximum(trunk(p) + .0105, .5 - wound(p)) if D else np.full(len(p), 9.0, F)


# --- ferro, corda, stracci -----------------------------------------------------------------------------------------------------------------

def collar(p):
    q = (p - V(0, -.004, 1.478)) @ np.asarray(turn((1, 0, 0), 14), F)
    r = np.hypot(q[:, 0], q[:, 1] * 1.05)
    d = np.maximum(np.abs(r - .068) - .0065, np.abs(q[:, 2]) - .0175)
    d = np.minimum(d, box(q, (0, -.074, 0), (.017, .012, .023), .004))
    d = np.minimum(d, box(q, (.074, .0, 0), (.009, .02, .022), .004))
    return d + D * .0022 * (fbm(p, .018, 4) - .5)


def links(p):
    """La catena strappata che gli pende dal collare."""
    d = np.full(len(p), 9.0, F)
    for k in range(7):
        z, y = 1.446 - .033 * k, -.088 - .0025 * k
        q = p - V(.002 * (-1) ** k, y, z)
        a, b = (q[:, 0], q[:, 1]) if k % 2 else (q[:, 1], q[:, 0])
        long = np.maximum(np.abs(q[:, 2]) - .011, 0)
        d = np.minimum(d, np.hypot(np.hypot(long, a) - .0125, b) - .0052)
    return d


def waist_rope(p):
    d = np.hypot(p[:, 0] / .134, (p[:, 1] - .008) / .098)
    h = p[:, 2] - .992 + .012 * np.sin(np.arctan2(p[:, 0], -p[:, 1]) * 2 + .6)
    out = np.full(len(p), 9.0, F)
    for k in (-.013, .012):
        r = np.hypot((d - 1) * .112, h - k)
        twist = np.sin(np.arctan2(p[:, 0], -p[:, 1]) * 34 + h * 300 + k * 90)
        out = np.minimum(out, r - .0125 - D * .0022 * twist)
    knot = join(ball(p, (.052, -.092, .990), .021), limb(p, (.055, -.098, .985), (.066, -.112, .885), .010, .007), .008)
    return np.minimum(out, knot - D * .002 * np.sin(p[:, 2] * 500))


def loin(p):
    """Il sudario attorno ai fianchi: due strisce che pendono, strappate."""
    th = around(p)
    front = np.abs(th) < np.pi / 2
    a = np.where(front, th, np.pi - np.abs(th)) * np.where(front, 1, np.sign(th))
    t = np.clip((.985 - p[:, 2]) / .45, 0, 1.2)
    fold = np.sin(a * 9 + 1) * .010 * (.4 + t) + D * .0035 * np.sin(a * 41 + 4 * noise(p, .08, 4))
    d = shell((np.hypot(p[:, 0] / (.136 + .035 * t), (p[:, 1] - .005) / (.100 + .040 * t)) - 1) * .115 - fold, .010)
    hem = np.where(front, .60, .52) + .13 * noise(np.stack([a * .25 + 3 * front, a * 0, a * 0], 1), .030, 9)
    wide = .66 - .42 * t + .05 * np.sin(p[:, 2] * 30 + 2 * front)
    d = np.maximum(d, np.maximum(hem - p[:, 2], p[:, 2] - 1.0))
    d = np.maximum(d, (np.abs(a) - wide) * .12)
    return np.maximum(d, -ball(p, (.035, -.125, .74), .020))


def shroud(p):
    """Una fascia del sudario di traverso sulla schiena, dalla spalla sinistra al fianco destro, e il capo che pende."""
    n = V(-.62, 0, .785)
    away = (p - V(0, 0, 1.225)) @ n                                                                  # il piano della fascia: alta a sinistra, bassa a destra
    away = away + .018 * np.sin(p[:, 0] * 26)
    h = trunk(p)
    q = mirror(p)
    h = join(h, limb(q, (.10, .024, 1.41), (.185, .022, 1.41), .050, .044), .03)
    fold = D * .0035 * np.sin(away * 210 + 3 * noise(p, .05, 3)) + D * .002 * noise(p, .012, 5)
    d = np.maximum(np.abs(h - .0165) - .0060 - fold, np.abs(away) - .062 + .02 * noise(p, .03, 7))
    d = np.maximum(d, .955 - p[:, 2])
    t = np.clip((1.43 - p[:, 2]) / .42, 0, 1.1)                                                       # il capo che pende: a pieghe, si stringe a metà e si sfilaccia
    x = p[:, 0] - .098 + .016 * np.sin(p[:, 2] * 17)
    y = .140 + .050 * t + (.010 + .010 * t) * np.sin(x * 105 + 2.2 * t) + D * .0035 * np.sin(x * 330 + 5 * noise(p, .07, 2))
    wide = .064 - .040 * t * (1 - .5 * t) + .016 * (noise(p * V(0, 0, 1), .045, 6) - .5)
    hang = np.maximum(np.abs(p[:, 1] - y) - .0062, np.abs(x) - wide)
    hang = np.maximum(hang, np.maximum(p[:, 2] - 1.445, 1.00 + .17 * np.abs(noise(p * V(1, 0, 0), .020, 8) - .35) - p[:, 2]))
    return join(d, hang, .010)


# --- testa ---------------------------------------------------------------------------------------------------------------------------

EYES = [(.031, -.112, 1.655), (-.031, -.112, 1.655)]


def skull(p):
    q = mirror(p)
    d = join(egg(p, (0, -.030, 1.690), (.070, .092, .080)), egg(p, (0, -.082, 1.628), (.050, .056, .064)), .03)
    d = join(d, limb(q, (.0, -.120, 1.680), (.056, -.094, 1.684), .0125, .012), .010)                                     # arcata
    d = join(d, egg(q, (.052, -.090, 1.630), (.017, .030, .013)), .012)                                                     # zigomi
    d = cut(d, ball(q, (.031, -.126, 1.655), .0235), .008)                                                                  # orbite
    d = cut(d, egg(q, (.060, -.094, 1.592), (.024, .036, .026)), .012)                                                      # guance scavate
    d = cut(d, egg(p, (0, -.142, 1.622), (.0115, .022, .017)), .004)                                                        # il naso non c'è più
    d = join(d, egg(p, (0, -.108, 1.597), (.037, .032, .018)), .010)
    d = join(d, egg(q, (.072, -.020, 1.645), (.007, .017, .025)), .006)                                                     # orecchie mangiate
    d = cut(d, egg(p, (0, -.080, 1.568), (.034, .050, .016)), .004)                                                         # il palato
    d = join(d, limb(p, (0, .000, 1.50), (0, -.030, 1.63), .036, .042), .02)
    f1, f2 = cells(p + (np.stack([noise(p, .02, 3), noise(p, .02, 5), noise(p, .02, 8)], 1) - .5) * .022, .085, 4)
    d = d + D * .0018 * np.abs(fbm(p, .020, 4) - .5) * 2 + D * .0024 * smooth(.05, .0, f2 - f1) * smooth(1.68, 1.71, p[:, 2]) * smooth(.42, .56, noise(p, .05, 9))      # il cranio crepato sotto la pelle
    return d


def eyes(p):
    return np.minimum(ball(p, (.031, -.106, 1.654), .0142), ball(p, (-.031, -.106, 1.654), .0142))


def throat(p):
    return egg(p, (0, -.060, 1.578), (.026, .034, .012))


def _teeth(p, z, way, long, mouth, seed):
    out = np.full(len(p), 9.0, F)
    for k in range(9):
        a = (k - 4) * .30
        h = np.sin(k * 12.9 + seed) * 43758.5
        h = h - np.floor(h)
        size = long * (.65 + .6 * h) * (1.45 if abs(k - 4) == 2 else 1)
        x, y = .0335 * np.sin(a), mouth - .034 * np.cos(a) + .012
        out = np.minimum(out, limb(p, (x, y, z), (x * 1.04, y - .003, z + way * size), .0052, .0016))
    return out


def fangs(p):
    return _teeth(p, 1.588, -1, .017, -.106, 1)


def jaw(p):
    q = mirror(p)
    d = join(limb(q, (.053, -.032, 1.622), (.046, -.054, 1.560), .0125, .013), limb(q, (.046, -.054, 1.560), (.017, -.132, 1.540), .013, .0125), .010)
    d = join(d, egg(p, (0, -.139, 1.537), (.020, .013, .015)), .010)
    d = join(d, egg(p, (0, -.088, 1.541), (.036, .046, .0085)), .008)
    return d - D * .0015 * noise(p, .010, 3)


def low_teeth(p):
    return _teeth(p, 1.547, 1, .014, -.108, 7)


def _strands(p):
    """Il verso dei capelli: dal colmo della testa in giù."""
    th = np.arctan2(p[:, 0], -(p[:, 1] + .02))
    return np.stack([th * .085, np.hypot(p[:, 0], p[:, 1] + .02) * .06, p[:, 2] * .08], 1).astype(F)


def hair(p):
    """Ciocche bagnate, una diversa dall'altra, dal cranio in giù: ai lati e dietro, due sottili davanti agli occhi."""
    out = np.maximum(egg(p, (0, -.026, 1.692), (.0755, .0975, .0855)), -egg(p, (0, -.118, 1.650), (.066, .074, .064)))
    out = np.maximum(out, 1.668 - p[:, 2])
    out = np.maximum(out, .0 - out - .012)
    s = _strands(p)
    for k in range(23):
        h, g = (np.modf(abs(np.sin(k * j) * 43758.5))[0] for j in (78.2, 31.7))
        a = np.radians((30, 334)[k - 21] if k > 20 else 50 + 260 * (k + .7 * (h - .5)) / 20.0)
        x, y = np.sin(a), -np.cos(a)
        long = .13 + .34 * g if k < 21 else .24
        r = (.0105 + .0085 * h) if k < 21 else .0065
        top = (.046 * x, -.026 + .058 * y, 1.757)
        side = (.0725 * x, -.026 + .0935 * y, 1.680)
        low = ((.076 + .012 * h) * x, -.030 + (.096 + .012 * h) * y, 1.680 - long * .45)
        tip = ((.070 + .045 * h) * x + .022 * np.sin(k * 5), -.034 + (.086 + .045 * h) * y + .015 * np.cos(k * 7), 1.680 - long)
        lock = join(join(limb(p, top, side, r * .7, r), limb(p, side, low, r, r * .8), .01), limb(p, low, tip, r * .8, .0025), .01)
        out = join(out, lock, .004)
    return out - D * .0060 * (noise(s, .0065, 7) - .4) - .004 * (noise(s, .02, 4) - .5)


# --- braccia (sinistra) --------------------------------------------------------------------------------------------------------------

SH, EL, WR = JOINTS["B-upperArm"], JOINTS["B-forearm"], JOINTS["B-hand"]


def arm(p):
    d = join(limb(p, (.125, .024, 1.408), SH, .034, .0455), limb(p, SH, EL, .037, .024), .02)
    d = join(d, egg(p, (.335, .000, 1.405), (.115, .024, .027)), .015)
    d = join(d, limb(p, (.495, .036, 1.402), (.520, .058, 1.402), .019, .010), .012)                                       # il gomito a punta
    d = join(d, egg(p, EL, (.030, .031, .031)), .010)
    fore = join(limb(p, (.520, .020, 1.408), (.868, -.008, 1.398), .0195, .0135), limb(p, (.520, .026, 1.392), (.868, .024, 1.384), .0195, .0140), .010)      # radio e ulna, si vedono tutti e due
    d = join(d, join(fore, egg(p, (.610, .010, 1.400), (.085, .027, .030)), .02), .012)
    palm = egg(p, (WR[0] + .100, .004, 1.377), (.082, .050, .0125))
    for name, q in FINGERS.items():                                                                                          # le ossa del palmo, una per dito
        if name != "thumb":
            palm = join(palm, limb(p, (WR[0] + .012, .006 + q[0][1] * .35, 1.388), (q[0][0], q[0][1], q[0][2] - .002), .0135, .0120), .008)
    palm = join(palm, egg(p, (WR[0] + .060, -.036, 1.374), (.046, .024, .017)), .014)
    d = join(d, palm, .018)
    for name, q in FINGERS.items():
        big = 1.15 if name == "thumb" else .88 if name == "pinky" else 1
        f = limb(p, q[0], q[1], .0130 * big, .0112 * big)
        f = join(f, limb(p, q[1], q[2], .0112 * big, .0098 * big), .003)
        f = join(f, limb(p, q[2], q[3], .0098 * big, .0082 * big), .003)
        for k in (0, 1, 2):
            f = join(f, ball(p, (q[k][0], q[k][1], q[k][2] + .003), .0155 * big), .005)                                    # nocche
        d = join(d, f, .008)
    a = np.arctan2(p[:, 1] - EL[1], p[:, 2] - EL[2])
    return d - D * (.0022 * smooth(.3, 1, np.sin(a * 6 + p[:, 0] * 9)) * smooth(.95, .8, p[:, 0]) + .0016 * fbm(p * V(.5, 1, 1), .012, 3))


def claws(p):
    out = np.full(len(p), 9.0, F)
    for name, q in FINGERS.items():
        a, b = np.array(q[2]), np.array(q[3])
        way = (b - a) / np.linalg.norm(b - a)
        long = .052 if name != "thumb" else .040
        mid, tip = b + way * long * .55 + np.array((0, 0, -.003)), b + way * long + np.array((0, 0, -.016))
        out = np.minimum(out, join(limb(p, b - way * .010, mid, .0085, .0062), limb(p, mid, tip, .0062, .0012), .003))
    return out


def shackle(p):
    """Un ferro al polso, con due anelli rimasti."""
    x = .802
    r = np.hypot(p[:, 1] - .010, p[:, 2] - 1.393)
    d = np.maximum(np.abs(r - .036) - .0055, np.abs(p[:, 0] - x) - .0165)
    d = np.minimum(d, box(p, (x, .010, 1.352), (.013, .011, .009), .003))
    for k in range(2):
        q = p - V(x, .010, 1.330 - .029 * k)
        a, b = (q[:, 0], q[:, 1]) if k % 2 else (q[:, 1], q[:, 0])
        d = np.minimum(d, np.hypot(np.hypot(np.maximum(np.abs(q[:, 2]) - .009, 0), a) - .0115, b) - .0048)
    return d + D * .002 * (fbm(p, .015, 4) - .5)


# --- gambe (sinistra) ----------------------------------------------------------------------------------------------------------------

HI, KN, AN, TO = JOINTS["B-thigh"], JOINTS["B-shin"], JOINTS["B-foot"], JOINTS["B-toe"]


def leg(p):
    d = join(limb(p, (.078, .012, .945), KN, .058, .036), egg(p, (.098, .016, .74), (.040, .052, .150)), .03)
    d = join(d, egg(p, (KN[0], KN[1] - .006, KN[2]), (.040, .043, .047)), .012)                                              # la rotula
    d = join(d, limb(p, KN, AN, .031, .023), .015)
    d = join(d, limb(p, (.108, -.044, .455), (.114, -.002, .13), .013, .011), .010)                                         # la tibia a filo di pelle
    d = join(d, egg(p, (.110, .022, .355), (.027, .034, .100)), .014)
    d = join(d, join(ball(p, (.114, .048, .040), .031), egg(p, (.113, .018, .080), (.032, .030, .030)), .015), .012)
    d = join(d, limb(p, (.114, .024, .052), (.119, -.112, .026), .028, .023), .015)
    for k in range(5):
        x = .119 + (k - 2) * .0185
        a, b = (x, -.108 + .004 * abs(k - 1), .022), (x + (k - 2) * .003, -.178 + .012 * abs(k - 1), .012)
        f = join(limb(p, a, b, .0115, .0085), ball(p, ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2, .024), .0105), .004)
        d = join(d, f, .005)
    a = np.arctan2(p[:, 0] - .11, -(p[:, 1] - .0))
    return d - D * (.0024 * smooth(.3, 1, np.sin(a * 6 + p[:, 2] * 12)) * smooth(.12, .2, p[:, 2]) + .0018 * fbm(p * V(1, 1, .5), .014, 3))


def toe_claws(p):
    out = np.full(len(p), 9.0, F)
    for k in range(5):
        x = .119 + (k - 2) * .0215
        y = -.176 + .012 * abs(k - 1)
        out = np.minimum(out, limb(p, (x, y, .013), (x + (k - 2) * .003, y - .034, .004), .0075, .0014))
    return out


# --- quello che cresce, per terra --------------------------------------------------------------------------------------------------------

ICE = [((-.10, .10, 1.40), (-.17, .23, 1.50), .030), ((.09, .12, 1.36), (.13, .27, 1.42), .032), ((.02, .13, 1.27), (.05, .27, 1.29), .026), ((-.05, .12, 1.21), (-.09, .25, 1.20), .024), ((-.16, .05, 1.42), (-.24, .13, 1.53), .022),
       ((.16, .05, 1.42), (.22, .15, 1.50), .024), ((.0, .11, 1.10), (.01, .22, 1.07), .020), ((.05, .12, 1.44), (.07, .22, 1.55), .020), ((-.03, .13, 1.33), (-.04, .24, 1.38), .018), ((.10, .08, 1.18), (.17, .17, 1.15), .018)]
ROOTS = [[(-.13, .0, 1.45), (-.09, .13, 1.40), (.02, .165, 1.31), (.11, .12, 1.22), (.12, .0, 1.14), (.05, -.08, 1.06), (-.06, -.08, .99)], [(.02, .165, 1.31), (-.05, .15, 1.20), (-.09, .10, 1.08), (-.02, .12, .98), (.06, .10, .90)],
         [(.16, .02, 1.455), (.08, .13, 1.44), (-.01, .15, 1.41), (-.03, .09, 1.50), (.03, .02, 1.55)]]


# --- i pezzi --------------------------------------------------------------------------------------------------------------------------

PARTS = {   # nome: (forme e il loro materiale, scatola, passo della griglia, triangoli, di chi è la texture)
    "torso": ([(skin, "skin"), (backbone, "bone"), (bared, "bone"), (flesh, "gore")], (-.23, -.16, .86), (.23, .20, 1.62), .0052, 1700, "body"),
    "collar": ([(collar, "iron")], (-.1, -.11, 1.43), (.1, .1, 1.53), .0032, 200, "body"),
    "links": ([(links, "steel")], (-.03, -.13, 1.21), (.03, -.06, 1.48), .0026, 280, "body"),
    "rags": ([(waist_rope, "rope"), (loin, "linen")], (-.2, -.17, .56), (.2, .18, 1.04), .0045, 700, "body"),
    "shroud": ([(shroud, "linen")], (-.22, -.16, .94), (.24, .24, 1.50), .0048, 620, "body"),
    "head": ([(skull, "skin"), (eyes, "eye"), (throat, "maw"), (fangs, "bone")], (-.09, -.17, 1.49), (.09, .08, 1.79), .0032, 1150, "body"),
    "jaw": ([(jaw, "skin"), (low_teeth, "bone")], (-.08, -.17, 1.51), (.08, .0, 1.65), .0030, 340, "body"),
    "hair": ([(hair, "hair")], (-.17, -.18, 1.28), (.17, .16, 1.80), .0045, 820, "body"),
    "arm": ([(arm, "skin"), (claws, "horn"), (shackle, "iron")], (.12, -.16, 1.22), (1.30, .1, 1.48), .0042, 1450, "body"),
    "leg": ([(leg, "skin"), (toe_claws, "horn")], (.02, -.24, -.01), (.2, .1, 1.0), .0050, 900, "body"),
    "ice": ([(crystals(ICE), "ice")], (-.29, .0, 1.02), (.27, .32, 1.60), .006, 210, "growth"),
    "roots": ([(vines(ROOTS, lambda: D, .015), "root")], (-.2, -.14, .84), (.2, .2, 1.60), .006, 560, "growth"),
}
ATLASES = {"body": 1.0, "growth": .5}
DENSITY = {"head": 1.7, "jaw": 1.5, "torso": 1.15, "arm": 1.0, "leg": .8, "hair": .8, "rags": .75, "shroud": .75}
MIRRORED = ("arm", "leg")
FINE = ("head", "jaw", "arm")
THIN = ("links", "shroud", "rags", "collar")
NEAR = {"torso": ["torso", "shroud", "rags", "collar"], "collar": ["collar", "torso"], "links": ["links"], "rags": ["rags", "torso", "leg"], "shroud": ["shroud", "torso"], "head": ["head"], "jaw": ["jaw", "head"], "hair": ["hair", "head"], "leg": ["leg", "rags"]}
UNLIT = ("growth",)
OBJECTS = {"Body": ["torso", "collar", "links", "rags", "head", "jaw", "arm", "leg"], "Hair": ["hair", "shroud"], "IceBody": ["ice"], "RootsBody": ["roots"]}


# --- colori suoi (gli altri in paint.py) ------------------------------------------------------------------------------------------------

def paint_skin(p, edge, deep, up):
    """Pelle di morto: pallida sul dorso, livida nelle pieghe, nera di marcio dalle dita al gomito e dai piedi al polpaccio."""
    n = len(p)
    c = mix(flat(rgb(172, 170, 148), n), flat(rgb(134, 138, 122), n), smooth(.3, .7, fbm(p, .07, 3)))
    c = mix(c, flat(rgb(112, 92, 100), n), smooth(.50, .72, fbm(p, .045, 11)) * .55)                 # lividi
    c = mix(c, flat(rgb(96, 104, 84), n), smooth(.56, .74, fbm(p, .055, 17)) * .5)                   # muffa
    c = mix(c, flat(rgb(74, 48, 44), n), np.clip(deep * 1.05, 0, .8))
    rot = np.maximum(smooth(.50, .80, np.abs(p[:, 0]) + .10 * (fbm(p, .05, 5) - .5)), smooth(.40, .14, p[:, 2] + .10 * (fbm(p, .05, 6) - .5)))
    c = mix(c, mix(flat(rgb(44, 37, 38), n), flat(rgb(70, 56, 52), n), fbm(p, .025, 8)), rot * .93)
    streak = smooth(.55, .75, noise(p * V(.25, 1, 1), .012, 4)) * smooth(.42, .60, np.abs(p[:, 0])) * smooth(.80, .62, np.abs(p[:, 0]))
    c = mix(c, flat(rgb(52, 40, 42), n), streak * .8)                                                # il nero sale lungo le vene
    head = p[:, 2] > 1.56
    socket = np.minimum(np.linalg.norm(p - V(.031, -.122, 1.655), axis=1), np.linalg.norm(p - V(-.031, -.122, 1.655), axis=1))
    c = mix(c, flat(rgb(24, 18, 20), n), smooth(.036, .024, socket) * head)
    mouth = np.linalg.norm((p - V(0, -.10, 1.572)) * V(1, 1, 1.6), axis=1)
    c = mix(c, flat(rgb(58, 26, 26), n), smooth(.050, .034, mouth) * .8 * (np.abs(p[:, 0]) < .1))
    dry = mix(c, flat(rgb(208, 202, 176), n), np.clip(edge * .9 - .1, 0, .55) * (1 - rot * .8))
    return dry, np.clip(.62 + .2 * deep - .12 * rot, .3, 1), np.zeros(n), 0


def paint_hair(p, edge, deep, up):
    n = len(p)
    s = _strands(p)
    c = mix(flat(rgb(46, 41, 40), n), flat(rgb(104, 94, 84), n), smooth(.35, .75, noise(s, .006, 7)))
    c = mix(c, flat(rgb(132, 120, 104), n), smooth(1.50, 1.32, p[:, 2]) * .35 * noise(s, .01, 3))
    return mix(c, flat(rgb(18, 15, 16), n), np.clip(deep * 1.3, 0, .9)), np.full(n, .55), np.zeros(n), 0


def paint_gore(p, edge, deep, up):
    n = len(p)
    return mix(flat(rgb(52, 18, 18), n), flat(rgb(24, 12, 14), n), fbm(p, .02, 3)), np.full(n, .4), np.zeros(n), 0


def paint_maw(p, edge, deep, up):
    n = len(p)
    return flat(rgb(150, 60, 44), n), np.full(n, .4), np.zeros(n), .85


_VEINS = [   # raggio in partenza e punti, dal cuore in fuori; stanno sulla pelle comunque (`_channels`)
    (.0070, [(.0, .17, .95), (.010, .17, 1.12), (.006, .19, 1.30), (.030, .17, 1.42), (.045, .06, 1.50), (.040, -.02, 1.58), (.060, -.06, 1.68), (.030, -.06, 1.77)]),
    (.0055, [(.010, .17, 1.12), (.07, .15, 1.20), (.10, .13, 1.32), (.14, .09, 1.40), (.20, .06, 1.44), (.34, .03, 1.44), (.50, .05, 1.42), (.66, .0, 1.43), (.84, .01, 1.42), (1.0, .0, 1.40)]),
    (.0055, [(.006, .19, 1.30), (.06, .16, 1.37), (.12, .12, 1.42), (.17, .02, 1.46), (.28, -.01, 1.44), (.42, -.01, 1.42), (.58, .04, 1.42), (.74, .04, 1.41), (.86, .03, 1.41)]),
    (.0050, [(.07, .15, 1.20), (.12, .08, 1.15), (.13, -.02, 1.22), (.08, -.10, 1.32), (.03, -.09, 1.44), (.035, -.05, 1.55)]),
    (.0055, [(.045, .06, 1.50), (.02, .07, 1.62), (.03, .06, 1.72), (.0, .0, 1.78)]),
    (.0040, [(.06, .16, 1.37), (.05, .15, 1.28), (.085, .14, 1.22)]),
    (.0055, [(.12, .08, 1.15), (.09, .06, 1.02), (.10, .02, .90), (.10, .03, .72), (.11, -.03, .52), (.11, .02, .30)])]


@lru_cache
def _channels():
    """Le vene punto per punto, portate sulla pelle: dentro la carne non si vedrebbero. Albero dei vicini e raggio di ognuno."""
    body = lambda q: np.minimum(np.minimum(skin(q), skull(q)), np.minimum(arm(q), leg(q)))
    spots, wide = [], []
    for start, line in _VEINS:
        line = np.array(line, F)
        steps = np.concatenate([np.linspace(0, 1, 60, endpoint=False) + i for i in range(len(line) - 1)])
        q = np.stack([np.interp(steps, np.arange(len(line)), line[:, c]) for c in range(3)], 1).astype(F)
        q += (np.stack([noise(q, .045, k) for k in (3, 5, 8)], 1) - .5) * .045                       # serpeggiano
        for _ in range(8):
            q -= body(q)[:, None] * slope(body, q, .004)
        spots.append(q)
        wide.append(np.linspace(start, start * .55, len(q)))
    return cKDTree(np.concatenate(spots)), np.concatenate(wide)


def veins(name, q, n):
    """La luce di chi beve: vene accese sotto la pelle, larghe quanto basta a vederle dalla camera di gioco, con l'alone attorno.
    Finisce in `body_veins`, oltre a quello che arde già."""
    if name not in ("torso", "arm", "leg", "head"):
        return 0.0
    tree, wide = _channels()
    p = mirror(q)
    far, who = tree.query(p + np.where(q[:, 0] < 0, 1.0, 0.0).astype(F)[:, None] * V(.0, .007, .010))      # a destra corrono un poco diverse
    core = smooth(wide[who] + .001, wide[who] - .003, far)
    f1, f2 = cells(q, .034, 6)                                                                       # i capillari
    thin = smooth(.07, .0, f2 - f1) * smooth(.036, .010, far)
    lit = np.maximum(np.maximum(core, .30 * thin), .24 * np.exp(-(far / .016) ** 1.3))
    return np.clip(lit * smooth(.0, .004, shackle(p)), 0, 1).astype(F)                               # il ferro no


EXTRA = {"veins": ("body", veins)}                                                # altre mappe della luce: nome: (texture, funzione)
PAINT = {"skin": paint_skin, "hair": paint_hair, "gore": paint_gore, "maw": paint_maw}


# --- pesi -------------------------------------------------------------------------------------------------------------------------------

def _torso(v):
    w = spine(v, (.955, 1.06), (1.09, 1.24), (1.45, 1.54))
    x, z = np.abs(v[:, 0]), v[:, 2]
    arm = np.maximum(ramp(.115, .20, x) * ramp(1.30, 1.38, z) * .8, ramp(.030, .055, x) * ramp(.075, .10, v[:, 1]) * ramp(1.26, 1.31, z) * ramp(1.47, 1.43, z) * .75)         # le scapole scorrono col braccio
    w = {k: k0 * (1 - arm) for k, k0 in w.items()}
    head = ramp(1.545, 1.605, z)
    w["B-neck"], w["B-head"] = w["B-neck"] * (1 - head), w["B-neck"] * head
    w["B-shoulder.L"], w["B-shoulder.R"] = arm * (v[:, 0] > 0), arm * (v[:, 0] < 0)
    return w


def _head(v):
    neck = ramp(1.60, 1.54, v[:, 2]) * ramp(-.075, -.05, v[:, 1])
    return {"B-head": 1 - neck, "B-neck": neck}


def _hair(v):
    down = ramp(1.70, 1.60, v[:, 2])
    back = ramp(-.01, .05, v[:, 1])
    left = ramp(-.03, .03, v[:, 0])
    return {"B-head": 1 - down, "HairB": down * back, "HairL": down * (1 - back) * left, "HairR": down * (1 - back) * (1 - left)}


def _rags(v):
    down = ramp(.975, .90, v[:, 2])
    front = v[:, 1] < 0
    return {"B-hips": 1 - down, "ClothF": down * front, "ClothB": down * ~front}


def _shroud(v):
    w = _torso(v)
    hang = ramp(1.40, 1.34, v[:, 2]) * ramp(.012, .030, v[:, 1] - np.interp(v[:, 2], _BACK_Z, _BACK_Y)) * (v[:, 0] > .03)
    return {**{k: x * (1 - hang) for k, x in w.items()}, "Rag": hang}


def _arm(v):
    return arm_weights(v, FINGERS, (.125, .215), (.465, .555), (.835, .895), (WR[0] + .095, .006, 1.380), (.085, .060, .024))


WEIGHTS = {"torso": _torso, "collar": whole("B-neck"), "links": lambda v: {"B-neck": ramp(1.40, 1.45, v[:, 2]), "Chain": 1 - ramp(1.40, 1.45, v[:, 2])}, "rags": _rags, "shroud": _shroud, "head": _head, "jaw": whole("B-jaw"),
           "hair": _hair, "arm": _arm, "leg": lambda v: leg_weights(v, (.98, .86), (.545, .43), (.13, .075), (-.095, -.135)), "ice": _torso, "roots": _torso}
