"""I Legati, i gemelli delle cripte (docs/dungeon.md → «Le figure delle cripte»): due condannati col sacco in testa legato dal cappio, i
ferri ai polsi, mezza runa a testa marchiata sul petto, e una catena sola che va dal polso dell'uno a quello dell'altro (GraveChain, nel
gioco). Un modello per tutti: i fratelli a petto nudo coi calzoni strappati (`Bare`), le sorelle in camicia da supplizio coi capelli
lunghi (`Shift`); il secondo dei due è lo stesso allo specchio. Forme e colori; la mesh e le texture le fa `build.py`. Misure in metri,
corpo in posa a T alto 1,82: in gioco lo ingrandisce CryptDead."""
import numpy as np

from bones import arm as arm_weights, hand, leg as leg_weights, ramp, spine, whole
from paint import flat, mix, rgb
from sdf import *

D = 1.0    # 1 = forma fine (texture), 0 = forma grossa (mesh)

JOINTS = {   # solo la sinistra: la destra è lo specchio
    "B-root": (0, 0, 0), "B-hips": (0, .0, .95), "B-spine": (0, .01, 1.03), "B-chest": (0, .018, 1.19), "B-neck": (0, .010, 1.475), "B-head": (0, -.020, 1.575),
    "B-jaw": (0, -.030, 1.625), "B-shoulder": (.025, .012, 1.415), "B-upperArm": (.208, .014, 1.425), "B-forearm": (.482, .016, 1.418), "B-hand": (.742, .008, 1.412),
    "B-thigh": (.100, .0, .925), "B-shin": (.113, -.015, .490), "B-foot": (.118, .025, .080), "B-toe": (.124, -.125, .02),
}
HAND = 1.14    # le mani rispetto a quelle del corpo v10
FINGERS = hand(JOINTS["B-hand"], HAND)
JOINTS.update({f"B-{n}0{i + 1}": q[i] for n, q in FINGERS.items() for i in range(3)})
FIST = (.092, -.006, -.024)
PROPS, HELD = {}, {}

# quello che pende: perno, punta, chi lo porta, come (motion.py → SWINGS)
HANGING = {"Rope": ((.070, .072, 1.500), (.092, .150, 1.12), "B-chest", "laid"), "Links": ((-.692, .010, 1.365), (-.692, .010, 1.205), "B-forearm.R", "chain"),
           "HairB": ((0, .115, 1.42), (0, .165, 1.05), "B-chest", "laid"), "HairF": ((-.080, -.060, 1.44), (-.080, -.130, 1.12), "B-chest", "laid"),
           "GownF": ((0, -.120, .965), (0, -.205, .54), "B-hips", "gown"), "GownB": ((0, .125, .965), (0, .205, .54), "B-hips", "gown"),
           "GownL": ((.158, .004, .965), (.232, .004, .54), "B-hips", "gown"), "GownR": ((-.158, .004, .965), (-.232, .004, .54), "B-hips", "gown")}


def mirror(p):
    q = p.copy()
    q[:, 0] = np.abs(q[:, 0])
    return q


# --- il marchio: metà dell'elmo del terrore, spezzato sullo sterno; l'altra metà ce l'ha il gemello -------------------------------------------

BRAND = (.006, 1.318, .112)      # x e altezza del centro, quanto sono lunghi i bracci


def _strokes():
    """I segni, (da, a) in x e altezza dal centro: bracci a raggiera, ognuno con una traversa e la punta a forcella."""
    out = []
    for deg in (90, 45, 0, -45, -90):
        way, side = np.array((np.cos(np.radians(deg)), np.sin(np.radians(deg)))), np.array((-np.sin(np.radians(deg)), np.cos(np.radians(deg))))
        long = BRAND[2] * (1 if deg % 90 == 0 else .92)
        out.append((way * .0, way * long))
        for at, wide, back in ((.56, .017, 0), (.80, .024, -.022)):                           # traversa dritta, poi le due corna
            a = way * long * at
            for s in (1, -1):
                tip = a + side * s * wide - way * back
                if tip[0] > -.004:
                    out.append((a, tip))
    return out


_STROKES = _strokes()


def brand(p, wide=.0070):
    """Quanto si è dentro il segno, 0–1: solo sul petto, dallo sterno alla sua sinistra."""
    q = np.stack([p[:, 0] - BRAND[0], p[:, 2] - BRAND[1]], 1)
    d = np.full(len(p), 9.0, F)
    for a, b in _STROKES:
        ab = b - a
        t = np.clip((q - a) @ ab / (ab @ ab), 0, 1)
        d = np.minimum(d, np.linalg.norm(q - a - t[:, None] * ab, axis=1))
    d = d + .0030 * (noise(p, .012, 5) - .5)
    return smooth(wide, wide * .35, d).astype(F) * (p[:, 1] < -.02)


# --- fratelli: petto nudo ----------------------------------------------------------------------------------------------------------------

def trunk(p):
    q = mirror(p)
    d = join(egg(p, (0, .018, 1.300), (.180, .118, .192)), egg(q, (.116, .022, 1.398), (.104, .082, .078)), .05)
    d = join(d, egg(p, (0, .016, 1.085), (.134, .092, .17)), .06)
    d = join(d, egg(p, (0, .010, .965), (.146, .104, .10)), .05)
    d = cut(d, egg(p, (0, -.150, 1.115), (.105, .068, .095)), .05)
    return join(d, limb(p, (0, .012, 1.44), (0, -.018, 1.60), .062, .056), .04)


_LASHES = [(40, .015, 2.2), (-36, -.060, -1.6), (27, .115, 1.4), (-48, .060, 2.0), (52, -.110, -2.4), (-22, .150, 1.0), (33, -.175, 1.8)]     # inclinazione, dove, quanto curva


def lashes(p):
    """Le frustate: 1 dentro la ferita, col bordo che si rialza (secondo valore). Quasi tutte sulla schiena."""
    cut_, lip = np.zeros(len(p), F), np.zeros(len(p), F)
    x, z = p[:, 0], p[:, 2] - 1.27
    back = smooth(.01, .06, p[:, 1])
    for k, (a, off, bend) in enumerate(_LASHES):
        c, s = np.cos(np.radians(a)), np.sin(np.radians(a))
        along, away = x * c + z * s, -x * s + z * c - off
        away = away + bend * along * along + .012 * (noise(p, .035, k) - .5)
        torn = smooth(.30, .50, noise(p, .030, 20 + k)) * (back if k != 2 else np.maximum(back, smooth(-.02, -.06, p[:, 1])))
        thick = .0060 + .0035 * noise(p, .05, 30 + k)
        cut_ = np.maximum(cut_, smooth(thick, thick * .4, np.abs(away)) * torn)
        lip = np.maximum(lip, smooth(thick * 2.4, thick, np.abs(away)) * torn)
    return cut_, lip


def skin(p):
    q = mirror(p)
    d = trunk(p)
    d = join(d, egg(q, (.088, -.064, 1.366), (.092, .040, .056)), .030)                                                     # pettorali
    d = join(d, egg(q, (.146, .050, 1.275), (.050, .074, .125)), .03)                                                       # dorsali
    d = join(d, limb(q, (.020, .040, 1.510), (.170, .022, 1.450), .042, .046), .03)                                          # trapezi
    d = join(d, egg(q, (.086, .102, 1.360), (.058, .026, .078)), .02)                                                       # scapole
    d = join(d, limb(q, (.014, -.072, 1.440), (.168, -.002, 1.456), .0115, .0130), .012)                                     # clavicole
    d = join(d, limb(q, (.13, .014, 1.420), (.194, .013, 1.424), .066, .058), .025)                                          # attacco della spalla
    d = cut(d, limb(p, (0, .146, 1.43), (0, .118, 1.00), .013, .015), .022)                                                  # il solco della schiena
    d = cut(d, limb(p, (0, -.128, 1.40), (0, -.108, 1.10), .008, .010), .020)
    ribs = .5 + .5 * np.cos(2 * np.pi * (p[:, 2] - .40 * (p[:, 1] - .02) - .12 * np.abs(p[:, 0])) / .040)
    d = d - .0050 * (ribs - .5) * smooth(1.09, 1.14, p[:, 2]) * smooth(1.32, 1.24, p[:, 2]) * smooth(.055, .10, np.abs(p[:, 0]))
    belly = np.sin((p[:, 2] - 1.02) * 76) * smooth(.99, 1.03, p[:, 2]) * smooth(1.20, 1.15, p[:, 2]) * smooth(-.04, -.08, p[:, 1]) * smooth(.085, .05, np.abs(p[:, 0]))
    d = d - .0030 * belly
    d = cut(d, ball(p, (0, -.098, 1.055), .010), .006)
    if D:
        wound, lip = lashes(p)
        burnt = brand(p)
        d = d + .0055 * wound - .0040 * lip * (1 - wound) + .0050 * burnt - .0030 * brand(p, .018) * (1 - burnt) - .0020 * fbm(p, .014, 3)
    return d


# --- fratelli: calzoni -------------------------------------------------------------------------------------------------------------------

def trousers(p):
    q = mirror(p)
    left = p[:, 0] > 0
    d = join(limb(q, (.082, .010, .955), (.113, -.010, .500), .096, .071), limb(q, (.113, -.010, .500), (.117, .012, .22), .070, .066), .03)
    d = join(d, egg(p, (0, .010, .960), (.160, .117, .085)), .04)
    a = np.arctan2(q[:, 0] - .105, -(p[:, 1] - .0))
    bags = np.sin(p[:, 2] * 62 + 2.2 * np.sin(a) + 3 * noise(p, .09, 4)) * (.35 + .65 * np.exp(-((p[:, 2] - .47) / .10) ** 2))              # le grinze al ginocchio
    d = d - .0042 * bags - .006 * np.sin(a * 4 + p[:, 2] * 9) * smooth(.9, .6, p[:, 2]) - D * .0022 * fbm(p * V(1, 1, .5), .020, 6)
    jag = noise(np.stack([a * .05 + 2 * left, a * 0, a * 0], 1), .016, 3)
    hem = np.where(left, .255, .430) + .115 * (jag - .3)                                                                      # una gamba strappata al ginocchio
    d = np.maximum(d, hem - p[:, 2])
    d = np.maximum(d, p[:, 2] - 1.012)
    rip = egg(p, (.128, -.090, .520), (.030, .045, .038)) + .016 * (noise(p, .018, 8) - .5)
    return np.maximum(d, -rip)


def waist_rope(p):
    d = np.hypot(p[:, 0] / .158, (p[:, 1] - .010) / .115)
    h = p[:, 2] - .992 + .008 * np.sin(np.arctan2(p[:, 0], -p[:, 1]) * 2 + .6)
    r = np.hypot((d - 1) * .132, h)
    twist = np.sin(np.arctan2(p[:, 0], -p[:, 1]) * 36 + h * 300)
    out = r - .0140 - D * .0022 * twist
    knot = join(ball(p, (-.045, -.112, .990), .022), limb(p, (-.048, -.120, .985), (-.062, -.138, .870), .0105, .0075), .008)
    return np.minimum(out, knot - D * .002 * np.sin(p[:, 2] * 500))


# --- sorelle: la camicia dei condannati ----------------------------------------------------------------------------------------------------

def slim(p):
    q = mirror(p)
    d = join(egg(p, (0, .018, 1.290), (.142, .104, .185)), egg(q, (.098, .020, 1.400), (.082, .070, .066)), .05)
    d = join(d, egg(q, (.058, -.066, 1.305), (.058, .050, .060)), .035)
    d = join(d, egg(p, (0, .012, 1.090), (.112, .086, .15)), .06)
    d = join(d, egg(p, (0, .010, .955), (.150, .112, .105)), .05)
    return join(d, limb(p, (0, .012, 1.44), (0, -.018, 1.60), .052, .048), .04)


def bosom(p):
    """La pelle che si vede dalla scollatura."""
    q = mirror(p)
    d = join(slim(p), limb(q, (.014, -.062, 1.436), (.165, -.002, 1.452), .0105, .0115), .012)
    d = join(d, limb(q, (.11, .014, 1.420), (.194, .013, 1.424), .054, .050), .025)
    return np.maximum(d - D * .0018 * fbm(p, .014, 3), 1.36 - p[:, 2])


def _skirt(p):
    """Quanto si è scesi lungo la gonna (0 alla vita, 1 all'orlo) e quanto si dista dalla sua campana, con le pieghe."""
    th = around(p, 0, .004)
    t = np.clip((1.02 - p[:, 2]) / .475, 0, 1.3)
    fold = (np.sin(th * 8 + 1.1) * .60 + np.sin(th * 13 + .4) * .40) * .016 * t + .006 * np.sin(th * 3 + 2) * t
    rx, ry = .152 + .086 * t ** 1.1 + fold, .115 + .094 * t ** 1.1 + fold
    return th, t, (np.hypot(p[:, 0] / rx, (p[:, 1] - .004) / ry) - 1) * np.minimum(rx, ry)


def shift(p):
    q = mirror(p)
    body = join(slim(p), limb(q, (.12, .014, 1.420), (.275, .013, 1.424), .062, .066), .030)                                  # le maniche, corte
    pull = np.sin(np.abs(p[:, 0]) * 70 + p[:, 2] * 46 + 2 * noise(p, .07, 2)) * smooth(1.05, 1.12, p[:, 2])
    top = body - .0125 - .0026 * pull * D
    th, t, bell = _skirt(p)
    down = smooth(1.040, .900, p[:, 2])
    d = top * (1 - down) + bell * down
    d = d - D * (.0022 * np.sin(th * 41 + 3 * noise(p, .08, 4)) * t + .0016 * fbm(p, .018, 7))
    d = np.abs(d + .006) - .006                                                                                               # stoffa sottile: vuota dentro
    hem = .515 + .135 * (noise(np.stack([th * .20, th * 0, th * 0], 1), .030, 9) - .4) + .05 * np.sin(th + 2.2)
    d = np.maximum(d, hem - p[:, 2])
    neck = p[:, 2] - (1.432 + .9 * np.maximum(np.abs(p[:, 0]) - .085, 0) - .035 * smooth(.02, -.06, p[:, 1])) + .012 * (noise(p, .025, 3) - .5)      # scollo largo, più basso davanti
    d = np.maximum(d, np.where(np.abs(p[:, 0]) < .165, neck, -9.0))
    cuff = np.abs(p[:, 0]) - .258 - .030 * (noise(p * V(0, 1, 1), .022, 6) - .5)
    d = np.maximum(d, cuff)
    rip = egg(p, (.150, -.070, .640), (.055, .070, .110)) + .03 * (noise(p, .03, 8) - .5)
    d = np.maximum(d, -rip)
    return np.maximum(d, -(egg(p, (-.070, .110, 1.250), (.040, .040, .055)) + .02 * (noise(p, .02, 4) - .5)))


def cord(p):
    d = np.hypot(p[:, 0] / .1290, (p[:, 1] - .012) / .1020)
    h = p[:, 2] - 1.055 + .010 * np.sin(np.arctan2(p[:, 0], -p[:, 1]) + .4)
    r = np.hypot((d - 1) * .115, h) - .0085
    knot = join(ball(p, (.035, -.106, 1.054), .015), limb(p, (.038, -.112, 1.050), (.052, -.135, .930), .0070, .0055), .006)
    return np.minimum(r - D * .0016 * np.sin(np.arctan2(p[:, 0], -p[:, 1]) * 48 + h * 300), knot)


def _strands(p):
    """Il verso dei capelli, con le ciocche che si incrociano un poco."""
    wave = .010 * np.sin(p[:, 2] * 21 + 9 * p[:, 0])
    return np.stack([p[:, 0] + wave, p[:, 1], p[:, 2] * .07], 1).astype(F)


def hair(p):
    """Una criniera che esce da sotto il sacco: giù per la schiena, sfrangiata, e una ciocca pesante davanti, dalla parte dove non c'è il marchio."""
    s = _strands(p)
    x = np.abs(p[:, 0])
    t = np.clip((1.50 - p[:, 2]) / .46, 0, 1.1)
    back = .062 + .098 * smooth(0, .30, t) - .020 * smooth(.4, 1.0, t) - 1.9 * x * x * (1 - .4 * t)                           # dove sta la pelle della schiena, più un dito
    wide = .058 + .075 * smooth(0, .35, t) - .030 * smooth(.5, 1.0, t)
    lump = (noise(s, .030, 4) - .5) * .022
    mane = np.maximum(np.abs(p[:, 1] - back - lump * .5) - .0155 * (1 - .45 * t), x - wide - lump)
    fringe = 1.055 + .20 * noise(np.stack([p[:, 0], p[:, 0] * 0, p[:, 0] * 0], 1), .024, 6) ** 1.5 + .5 * np.maximum(x - .07, 0)
    out = np.maximum(mane, np.maximum(p[:, 2] - 1.51, fringe - p[:, 2]))
    for j, low in enumerate((1.085, 1.165, 1.21)):
        line = [(-.050 + .012 * j, -.024, 1.500), (-.098 + .020 * j, -.070, 1.430), (-.104 + .032 * j, -.128, 1.310), (-.090 + .034 * j, -.128, low)]
        lock = np.full(len(p), 9.0, F)
        for i in range(3):
            r = ((.0160, .0200, .0180, .0030), (.0130, .0150, .0125, .0025), (.0100, .0110, .0090, .0025))[j][i:i + 2]
            lock = join(lock, limb(p + V(.012, 0, 0) * np.sin(p[:, 2:3] * 30 + j), line[i], line[i + 1], *r), .010)
        out = join(out, lock, .010)
    return out - D * .0075 * (noise(s, .0065, 7) - .45) - .0035 * (noise(s, .018, 4) - .5)


# --- testa: il sacco e il cappio -----------------------------------------------------------------------------------------------------------

EYES = [(.034, -.121, 1.678), (-.036, -.119, 1.672)]


def _around_neck(p):
    return np.arctan2(p[:, 0], -(p[:, 1] - .002))


def sack(p):
    a = _around_neck(p)
    d = egg(p, (0, -.020, 1.690), (.096, .108, .112))
    d = join(d, box(p, (0, -.010, 1.752), (.070, .060, .038), .030), .035)                                                   # il fondo cucito del sacco: squadrato
    d = join(d, limb(p, (.050, .000, 1.775), (.104, .012, 1.824), .032, .0105), .024)                                        # le due punte: una su, l'altra che ricade
    d = join(d, limb(p, (-.050, .002, 1.772), (-.122, .016, 1.772), .032, .0105), .024)
    d = join(d, limb(p, (0, .000, 1.520), (0, -.010, 1.640), .060, .072), .030)
    frill = np.clip((1.532 - p[:, 2]) / .085, 0, 1.2)                                                                         # sotto il cappio si riapre sulle spalle
    r = .062 + .085 * frill ** .8 + (.012 * np.sin(a * 9 + .7) + .006 * np.sin(a * 17)) * frill
    skirt = np.maximum(np.abs(np.hypot(p[:, 0], (p[:, 1] - .002) * 1.12) - r) - .0062, p[:, 2] - 1.535)
    skirt = np.maximum(skirt, 1.442 + .030 * noise(np.stack([a * .2, a * 0, a * 0], 1), .030, 5) - p[:, 2] + .10 * np.maximum(np.abs(p[:, 0]) - .1, 0))
    d = join(d, skirt, .008)
    pinch = np.sin(a * 11 + 2 * noise(p, .06, 3)) * smooth(1.66, 1.55, p[:, 2]) * smooth(1.50, 1.54, p[:, 2])                  # le pieghe che salgono dal cappio
    d = d - .0050 * pinch
    d = cut(d, egg(p, (0, -.140, 1.612), (.030, .030, .021)), .016)                                                           # la stoffa risucchiata in bocca
    d = join(d, egg(p, (0, -.122, 1.652), (.014, .014, .024)), .014)                                                         # il naso, sotto
    for x, y, z in EYES:
        big = 1.0 if x > 0 else .80
        d = cut(d, egg(p, (x, y - .010, z), (.0185 * big, .030, .0135 * big)) + .006 * (noise(p, .010, 6) - .5), .003)
    if D:
        weave = np.sin((p[:, 0] + p[:, 1]) * 620) * np.sin(p[:, 2] * 620)
        d = d - .0011 * weave - .0038 * (fbm(p, .045, 4) - .5) * 2
    return d


def eyes(p):
    return np.minimum(ball(p, (EYES[0][0], -.106, EYES[0][2]), .0165), ball(p, (EYES[1][0], -.104, EYES[1][2]), .0140))


def noose(p):
    a = _around_neck(p)
    r = np.hypot(p[:, 0], (p[:, 1] - .002) * 1.06)
    h = p[:, 2] - 1.533 + .010 * np.cos(a - 2.3)
    d = np.hypot(r - .0705, h) - .0135 - D * .0026 * np.sin(a * 24 + np.arctan2(h, r - .0705) * 2)
    way = unit_of((.35, .60, -.72))                                                                                           # il nodo del boia, a spire, dietro l'orecchio
    q = p - V(.058, .050, 1.530)
    s = q @ way
    off = np.linalg.norm(q - s[:, None] * way, axis=1)
    coils = np.maximum(off - .0235 - .0035 * np.sin(s * 2 * np.pi / .0135), np.abs(s - .030) - .036)
    return np.minimum(d, coils * .8)


def unit_of(v):
    return np.asarray(v, F) / np.linalg.norm(v)


def rope_end(p):
    d = np.full(len(p), 9.0, F)
    line = [(.078, .086, 1.490), (.096, .132, 1.400), (.092, .152, 1.260), (.094, .150, 1.145)]
    for i in range(3):
        d = join(d, limb(p, line[i], line[i + 1], .0125, .0125), .004)
    d = d - D * .0024 * np.sin(p[:, 2] * 330 + np.arctan2(p[:, 0] - .092, p[:, 1] - .145) * 2)
    for k in range(4):                                                                                                        # tagliata: si sfilaccia
        d = join(d, limb(p, (.094, .150, 1.150), (.094 + .020 * np.cos(k * 1.7), .150 + .020 * np.sin(k * 1.7), 1.085 + .012 * (k % 2)), .0070, .0024), .004)
    return d


# --- braccia (sinistra) --------------------------------------------------------------------------------------------------------------

SH, EL, WR = JOINTS["B-upperArm"], JOINTS["B-forearm"], JOINTS["B-hand"]
IRON = .692      # dove il ferro stringe il polso


def arm(p):
    d = join(limb(p, (.150, .014, 1.420), SH, .046, .062), limb(p, SH, EL, .052, .038), .02)
    d = join(d, egg(p, (.236, .010, 1.430), (.066, .062, .062)), .02)                                                         # la spalla
    d = join(d, egg(p, (.345, -.014, 1.424), (.098, .040, .044)), .018)
    d = join(d, egg(p, (.368, .036, 1.418), (.088, .034, .040)), .018)
    d = join(d, limb(p, (.472, .032, 1.420), (.490, .050, 1.419), .021, .014), .012)
    d = join(d, limb(p, EL, (.728, .008, 1.413), .040, .0255), .016)
    d = join(d, egg(p, (.560, .006, 1.418), (.088, .042, .046)), .020)
    palm = egg(p, (WR[0] + .078, .004, 1.402), (.066, .044, .0155))
    palm = join(palm, egg(p, (WR[0] + .046, -.030, 1.398), (.038, .022, .017)), .014)
    d = join(d, palm, .018)
    for name, q in FINGERS.items():
        big = 1.18 if name == "thumb" else .88 if name == "pinky" else 1
        f = limb(p, q[0], q[1], .0118 * big, .0108 * big)
        f = join(f, limb(p, q[1], q[2], .0108 * big, .0098 * big), .003)
        f = join(f, limb(p, q[2], q[3], .0098 * big, .0086 * big), .003)
        f = join(f, ball(p, (q[0][0], q[0][1], q[0][2] + .004), .0125 * big), .004)
        d = join(d, f, .007)
    a = np.arctan2(p[:, 1] - EL[1], p[:, 2] - EL[2])
    sinew = smooth(.3, 1, np.sin(a * 5 + p[:, 0] * 10))
    raw = smooth(.030, .0, np.abs(p[:, 0] - IRON) - .020)                                                                     # la carne consumata dal ferro
    return d - D * (.0018 * sinew * smooth(.88, .74, p[:, 0]) + .0016 * fbm(p * V(.5, 1, 1), .013, 3)) + D * .0030 * raw * noise(p, .010, 5)


def nails(p):
    out = np.full(len(p), 9.0, F)
    for name, q in FINGERS.items():
        a, b = np.array(q[2]), np.array(q[3])
        way = (b - a) / np.linalg.norm(b - a)
        out = np.minimum(out, limb(p, b - way * .004 + (0, 0, .004), b + way * .012 + (0, 0, -.001), .0074, .0030))
    return out


def shackle(p):
    """Il ferro al polso: due mezzi anelli ribattuti e l'occhiello a cui è attaccata la catena."""
    r = np.hypot(p[:, 1] - .009, p[:, 2] - 1.413)
    d = np.maximum(np.abs(r - .0385) - .0068, np.abs(p[:, 0] - IRON) - .0225)
    d = np.minimum(d, box(p, (IRON, -.036, 1.413), (.0225, .011, .012), .004))                                                # la cerniera e il chiodo ribattuto
    d = np.minimum(d, ball(p, (IRON, .054, 1.413), .0095))
    d = np.minimum(d, ring(p, (IRON, .009, 1.363), (1, 0, 0), .0125, .0052))
    return d + D * .0022 * (fbm(p, .015, 4) - .5)


def stub(p):
    """Cinque anelli rimasti all'altro polso: di là la catena si è rotta."""
    d = np.full(len(p), 9.0, F)
    for k in range(5):
        q = p - V(-IRON, .010, 1.343 - .0315 * k)
        a, b = (q[:, 0], q[:, 1]) if k % 2 else (q[:, 1], q[:, 0])
        d = np.minimum(d, np.hypot(np.hypot(np.maximum(np.abs(q[:, 2]) - .0105, 0), a) - .0125, b) - .0052)
    return d


# --- gambe (sinistra) ----------------------------------------------------------------------------------------------------------------

HI, KN, AN, TO = JOINTS["B-thigh"], JOINTS["B-shin"], JOINTS["B-foot"], JOINTS["B-toe"]


def leg(p):
    d = join(limb(p, (.086, .010, .945), KN, .078, .048), egg(p, (.106, .006, .740), (.054, .056, .150)), .03)
    d = join(d, egg(p, (KN[0], KN[1] - .012, KN[2] + .004), (.042, .044, .048)), .014)
    d = join(d, limb(p, KN, AN, .043, .029), .015)
    d = join(d, egg(p, (.114, .030, .360), (.042, .044, .105)), .018)                                                          # il polpaccio
    d = join(d, limb(p, (.112, -.044, .455), (.118, -.002, .14), .014, .012), .010)
    d = join(d, join(ball(p, (.119, .050, .040), .034), egg(p, (.118, .018, .082), (.035, .034, .032)), .015), .012)
    d = join(d, limb(p, (.119, .024, .054), (.124, -.112, .027), .033, .027), .015)
    for k in range(5):
        x = .124 + (k - 2) * .0185
        d = join(d, limb(p, (x, -.112 + .004 * abs(k - 1), .022), (x + (k - 2) * .002, -.172 + .010 * abs(k - 1), .013), .0125, .0100), .005)
    a = np.arctan2(p[:, 0] - .11, -(p[:, 1] - .0))
    return d - D * (.0018 * smooth(.3, 1, np.sin(a * 5 + p[:, 2] * 12)) * smooth(.12, .2, p[:, 2]) + .0018 * fbm(p * V(1, 1, .5), .014, 3))


def ankle(p):
    r = np.hypot(p[:, 0] - .118, p[:, 1] - .020)
    d = np.maximum(np.abs(r - .0465) - .0068, np.abs(p[:, 2] - .152) - .0210)
    d = np.minimum(d, ring(p, (.176, .022, .146), (0, 1, 0), .0130, .0055))
    q = p - V(.186, .022, .116)
    d = np.minimum(d, np.hypot(np.hypot(np.maximum(np.abs(q[:, 2]) - .010, 0), q[:, 1]) - .0125, q[:, 0]) - .0052)
    return d + D * .0022 * (fbm(p, .015, 9) - .5)


# --- quello che cresce, per terra --------------------------------------------------------------------------------------------------------

ICE = [((.13, .06, 1.45), (.19, .16, 1.60), .032), ((.17, .02, 1.45), (.27, .06, 1.57), .026), ((.07, .10, 1.42), (.09, .23, 1.52), .028), ((.10, .11, 1.32), (.17, .24, 1.36), .024), ((-.10, .09, 1.42), (-.14, .20, 1.50), .024),
       ((-.02, .12, 1.30), (-.02, .24, 1.33), .022), ((-.09, .11, 1.24), (-.13, .22, 1.23), .020), ((.05, .12, 1.18), (.06, .22, 1.15), .020)]
ROOTS = [[(.16, .0, 1.48), (.09, .13, 1.44), (-.03, .155, 1.34), (-.13, .12, 1.24), (-.16, .0, 1.16), (-.09, -.10, 1.08), (.04, -.12, 1.00)], [(-.03, .155, 1.34), (.05, .15, 1.22), (.11, .11, 1.10), (.06, .13, 1.0), (.10, .10, .86)]]


# --- i pezzi --------------------------------------------------------------------------------------------------------------------------

PARTS = {   # nome: (forme e il loro materiale, scatola, passo della griglia, triangoli, di chi è la texture)
    "torso": ([(skin, "skin")], (-.27, -.16, .972), (.27, .18, 1.62), .0055, 930, "body"),                                     # finisce sotto la corda: più giù bucherebbe i calzoni
    "trousers": ([(trousers, "homespun"), (waist_rope, "rope")], (-.24, -.17, .20), (.24, .17, 1.03), .0058, 820, "body"),
    "shift": ([(shift, "sheet"), (bosom, "skin"), (cord, "rope")], (-.29, -.26, .42), (.29, .26, 1.62), .0052, 1650, "body"),
    "hair": ([(hair, "hair")], (-.19, -.20, 1.02), (.19, .22, 1.54), .0048, 760, "body"),
    "head": ([(sack, "burlap"), (eyes, "eye"), (noose, "rope")], (-.17, -.17, 1.40), (.17, .17, 1.86), .0040, 1160, "body"),
    "rope": ([(rope_end, "rope")], (.05, .05, 1.05), (.13, .19, 1.53), .0036, 170, "body"),
    "arm": ([(arm, "skin"), (nails, "horn"), (shackle, "iron")], (.09, -.13, 1.32), (1.04, .1, 1.52), .0040, 1010, "body"),
    "stub": ([(stub, "steel")], (-.74, -.03, 1.17), (-.66, .05, 1.39), .0026, 180, "body"),
    "leg": ([(leg, "skin"), (ankle, "iron")], (.0, -.21, -.01), (.22, .12, 1.03), .0052, 640, "body"),
    "ice": ([(crystals(ICE), "ice")], (-.20, .0, 1.08), (.32, .30, 1.68), .006, 190, "growth"),
    "roots": ([(vines(ROOTS, lambda: D, .015), "root")], (-.22, -.18, .80), (.22, .21, 1.54), .006, 420, "growth"),
}
ATLASES = {"body": 1.0, "growth": .5}
DENSITY = {"head": 1.55, "torso": 1.1, "arm": 1.0, "leg": .72, "hair": .75, "trousers": .8, "shift": .85, "rope": .7, "stub": .7}
MIRRORED = ("arm", "leg")
FINE = ("head", "arm")
THIN = ("shift", "stub", "rope")
NEAR = {"torso": ["torso", "head", "trousers"], "trousers": ["trousers"], "shift": ["shift", "head"], "hair": ["hair", "shift"], "head": ["head"], "leg": ["leg"], "arm": ["arm"], "rope": ["rope", "torso"], "stub": ["stub"]}
UNLIT = ("growth",)
OBJECTS = {"Body": ["head", "rope", "arm", "stub", "leg"], "Bare": ["torso", "trousers"], "Shift": ["shift", "hair"], "IceBody": ["ice"], "RootsBody": ["roots"]}


# --- colori suoi (gli altri in paint.py) ------------------------------------------------------------------------------------------------

def paint_skin(p, edge, deep, up):
    """Pelle di impiccato: giallastra e livida, viola attorno ai ferri e al cappio, sporca di terra su piedi e mani; frustate e marchio."""
    n = len(p)
    c = mix(flat(rgb(176, 156, 130), n), flat(rgb(138, 128, 110), n), smooth(.3, .7, fbm(p, .08, 3)))
    c = mix(c, flat(rgb(108, 82, 94), n), smooth(.52, .74, fbm(p, .055, 11)) * .60)                                          # lividi
    c = mix(c, flat(rgb(98, 104, 82), n), smooth(.58, .76, fbm(p, .060, 17)) * .45)
    x = np.abs(p[:, 0])
    grip = np.maximum(smooth(.075, .022, np.abs(x - IRON)) * (x > .5), np.maximum(smooth(.095, .030, np.abs(p[:, 2] - .152)) * (p[:, 2] < .3), smooth(1.40, 1.47, p[:, 2]) * smooth(.135, .070, np.hypot(x, p[:, 1]))))
    c = mix(c, mix(flat(rgb(92, 38, 40), n), flat(rgb(60, 32, 46), n), noise(p, .016, 4)), np.clip(grip * (.55 + .6 * noise(p, .03, 6)), 0, .85))
    dirt = np.maximum(smooth(.30, .02, p[:, 2] + .12 * (fbm(p, .05, 6) - .5)), smooth(.80, 1.0, x + .10 * (fbm(p, .05, 5) - .5)))
    c = mix(c, mix(flat(rgb(58, 48, 40), n), flat(rgb(84, 70, 56), n), fbm(p, .025, 8)), dirt * .80)
    chest = (x < .26) & (p[:, 2] > .9)
    wound, lip = lashes(p)
    c = mix(c, flat(rgb(150, 92, 82), n), lip * .55 * chest)
    c = mix(c, mix(flat(rgb(86, 22, 20), n), flat(rgb(44, 16, 16), n), noise(p, .012, 2)), wound * .92 * chest)
    char, mark = brand(p, .024) * chest, brand(p) * chest
    c = mix(c, flat(rgb(40, 24, 22), n), char * .80)
    c = mix(c, flat(rgb(74, 48, 44), n), np.clip(deep * 1.0, 0, .75))
    dry = mix(c, flat(rgb(206, 190, 162), n), np.clip(edge * .8 - .1, 0, .45))
    return dry, np.clip(.62 + .2 * deep, .3, 1), np.zeros(n), mark * .95


def paint_burlap(p, edge, deep, up):
    """Iuta: trama grossa, unta dov'era la bocca, bruciata attorno ai fori degli occhi."""
    n = len(p)
    c = mix(flat(rgb(150, 122, 82), n), flat(rgb(112, 88, 58), n), smooth(.3, .7, fbm(p, .06, 2)))
    weave = np.sin((p[:, 0] + p[:, 1]) * 620) * np.sin(p[:, 2] * 620)
    c = c * (.86 + .20 * (weave > 0))[:, None]
    c = mix(c, flat(rgb(66, 48, 36), n), smooth(.55, .72, fbm(p, .045, 9)) * .65)
    run = np.hypot(p[:, 0] * 1.0, np.minimum(p[:, 2] - 1.612, 0) * .35 + np.maximum(p[:, 2] - 1.612, 0) * 1.3)                 # la bava, giù dalla bocca
    wet = smooth(.050, .020, run + .020 * (noise(p, .02, 3) - .5)) * (p[:, 1] < -.03)
    c = mix(c, mix(flat(rgb(70, 24, 20), n), flat(rgb(38, 20, 18), n), noise(p, .015, 4)), wet * .88)
    far = np.minimum(*(np.linalg.norm((p - V(*e)) * V(1, .7, 1.15), axis=1) for e in EYES)) + .010 * (noise(p, .010, 6) - .5)
    c = mix(c, flat(rgb(26, 18, 15), n), smooth(.042, .024, far))
    c = mix(c, flat(rgb(48, 34, 27), n), smooth(1.60, 1.53, p[:, 2]) * .45)
    c = mix(c, flat(rgb(34, 25, 20), n), np.clip(deep * 1.3, 0, .85))
    c = mix(c, flat(rgb(196, 168, 124), n), np.clip(edge * .9 - .15, 0, .5))
    return c, np.full(n, .95), np.zeros(n), smooth(.027, .017, far) * .45


def paint_homespun(p, edge, deep, up):
    """Lana grezza dei calzoni: una riga scura ogni tanto, fango in fondo."""
    n = len(p)
    c = mix(flat(rgb(92, 76, 62), n), flat(rgb(64, 54, 48), n), smooth(.3, .7, fbm(p, .07, 3)))
    a = np.arctan2(np.abs(p[:, 0]) - .105, -p[:, 1])
    c = mix(c, flat(rgb(44, 40, 42), n), smooth(.72, .90, np.sin(a * 9)) * .55)
    c = c * (.88 + .22 * noise(p, .005, 9))[:, None]
    c = mix(c, flat(rgb(70, 26, 22), n), smooth(.60, .74, fbm(p, .055, 21)) * .55)
    c = mix(c, flat(rgb(58, 46, 36), n), smooth(.55, .26, p[:, 2] + .12 * (fbm(p, .06, 5) - .5)) * .75)
    c = mix(c, flat(rgb(26, 21, 19), n), np.clip(deep * 1.2, 0, .85))
    return mix(c, flat(rgb(140, 118, 94), n), np.clip(edge * 1.0 - .15, 0, .5)), np.full(n, .95), np.zeros(n), 0


def paint_sheet(p, edge, deep, up):
    """La camicia dei condannati: lino chiaro, terra all'orlo, sangue sulla schiena, e il marchio che la brucia da sotto."""
    n = len(p)
    c = mix(flat(rgb(188, 176, 150), n), flat(rgb(152, 138, 114), n), smooth(.35, .7, fbm(p, .08, 2)))
    c = mix(c, flat(rgb(104, 84, 62), n), smooth(.54, .74, fbm(p, .055, 12)) * .60)
    c = mix(c, flat(rgb(74, 58, 44), n), smooth(.72, .50, p[:, 2] + .16 * (fbm(p, .06, 5) - .5)) * .82)
    wound, lip = lashes(p)
    c = mix(c, flat(rgb(96, 30, 26), n), np.clip(np.maximum(wound, .55 * lip) * (p[:, 1] > .0) * smooth(1.05, 1.12, p[:, 2]), 0, 1) * .75)
    c = mix(c, flat(rgb(92, 34, 28), n), smooth(.62, .74, fbm(p, .06, 23)) * .55)
    weave = .92 + .14 * (np.sin((p[:, 0] + p[:, 1]) * 1250) * np.sin(p[:, 2] * 1250) > 0)
    c = c * weave[:, None]
    char, mark = brand(p, .034), brand(p, .0095)
    c = mix(c, flat(rgb(44, 28, 22), n), char * .80)
    c = mix(c, flat(rgb(46, 36, 30), n), np.clip(deep * 1.3, 0, .82))
    return mix(c, flat(rgb(214, 204, 178), n), np.clip(edge * .9 - .15, 0, .5)), np.full(n, .95), np.zeros(n), mark * .95


def paint_hair(p, edge, deep, up):
    n = len(p)
    s = _strands(p)
    c = mix(flat(rgb(58, 42, 32), n), flat(rgb(134, 100, 66), n), smooth(.35, .75, noise(s, .0065, 7)))
    c = mix(c, flat(rgb(98, 82, 66), n), smooth(1.30, 1.10, p[:, 2]) * .45)
    return mix(c, flat(rgb(24, 16, 14), n), np.clip(deep * 1.3, 0, .9)), np.full(n, .60), np.zeros(n), 0


PAINT = {"skin": paint_skin, "burlap": paint_burlap, "homespun": paint_homespun, "sheet": paint_sheet, "hair": paint_hair}


# --- pesi -------------------------------------------------------------------------------------------------------------------------------

def _torso(v):
    w = spine(v, (.965, 1.075), (1.10, 1.25), (1.455, 1.545))
    x, z = np.abs(v[:, 0]), v[:, 2]
    side = ramp(.135, .230, x) * ramp(1.30, 1.39, z) * .85
    w = {k: k0 * (1 - side) for k, k0 in w.items()}
    head = ramp(1.545, 1.605, z)
    w["B-neck"], w["B-head"] = w["B-neck"] * (1 - head), w["B-neck"] * head
    w["B-shoulder.L"], w["B-shoulder.R"] = side * (v[:, 0] > 0), side * (v[:, 0] < 0)
    return w


def _legs(v, hips=(1.00, .86)):
    """Le due gambe insieme (i calzoni): la sinistra dove x > 0."""
    q = v.copy()
    q[:, 0] = np.abs(q[:, 0])
    side = ramp(-.018, .018, v[:, 0])
    w = {}
    for k, x in leg_weights(q, hips, (.55, .43), (.13, .07), (-.3, -.4)).items():
        if k.endswith(".L"):
            w[k], w[k[:-1] + "R"] = x * side, x * (1 - side)
        else:
            w[k] = x
    return w


def _shift(v):
    """Sopra come il busto, le maniche col braccio, la gonna alle quattro stecche, secondo da che parte guarda."""
    top = _torso(v)
    x = np.abs(v[:, 0])
    sleeve = ramp(.190, .255, x) * ramp(1.28, 1.34, v[:, 2])
    down = ramp(.975, .900, v[:, 2])
    w = {k: k0 * (1 - sleeve) * (1 - down) for k, k0 in top.items()}
    w["B-upperArm.L"], w["B-upperArm.R"] = sleeve * (v[:, 0] > 0), sleeve * (v[:, 0] < 0)
    a = np.arctan2(v[:, 0] / 1.25, -(v[:, 1] - .004))
    share = {"GownF": np.maximum(np.cos(a), 0) ** 1.5, "GownB": np.maximum(-np.cos(a), 0) ** 1.5, "GownL": np.maximum(np.sin(a), 0) ** 1.5, "GownR": np.maximum(-np.sin(a), 0) ** 1.5}
    total = sum(share.values())
    w.update({k: down * s / total for k, s in share.items()})
    return w


def _head(v):
    neck = ramp(1.600, 1.530, v[:, 2])
    frill = ramp(1.525, 1.460, v[:, 2])
    jaw = ramp(1.655, 1.615, v[:, 2]) * ramp(-.050, -.090, v[:, 1]) * (1 - neck) * .85
    return {"B-head": (1 - neck) * 1.0 - jaw, "B-jaw": jaw, "B-neck": neck * (1 - frill * .8), "B-chest": neck * frill * .8}


def _hair(v):
    down = ramp(1.455, 1.375, v[:, 2])
    back = v[:, 1] > .0
    return {"B-chest": 1 - down, "HairB": down * back, "HairF": down * ~back}


def _arm(v):
    return arm_weights(v, FINGERS, (.150, .240), (.440, .524), (.714, .766), (WR[0] + .078, .004, 1.402), (.068, .050, .024))


WEIGHTS = {"torso": _torso, "trousers": _legs, "shift": _shift, "hair": _hair, "head": _head, "rope": lambda v: {"B-neck": ramp(1.46, 1.50, v[:, 2]), "Rope": 1 - ramp(1.46, 1.50, v[:, 2])}, "arm": _arm,
           "stub": lambda v: {"B-forearm.R": ramp(1.335, 1.355, v[:, 2]), "Links": 1 - ramp(1.335, 1.355, v[:, 2])}, "leg": lambda v: leg_weights(v, (.99, .87), (.55, .43), (.13, .075), (-.095, -.135)), "ice": _torso, "roots": _torso}
