"""Il Portachiusa, morto delle cripte (docs/dungeon.md → «Le figure delle cripte»): largo, ferro arrugginito, elmo a occhiali,
catene col lucchetto sul petto; al braccio la porta della sua tomba, in mano la sbarra che la chiudeva. Forme e colori; la mesh e le
texture le fa `build.py`. Misure in metri, corpo in posa a T alto 1,87 con l'elmo: in gioco lo ingrandisce CryptDead."""
import numpy as np

from bones import arm as arm_weights, hand, leg as leg_weights, ramp, spine, whole
from paint import flat, mix, rgb
from sdf import *

D = 1.0    # 1 = forma fine (texture), 0 = forma grossa (mesh)

JOINTS = {   # solo la sinistra: la destra è lo specchio
    "B-root": (0, 0, 0), "B-hips": (0, -.015, .90), "B-spine": (0, -.02, .98), "B-chest": (0, -.02, 1.16), "B-neck": (0, -.01, 1.47), "B-head": (0, -.035, 1.555),
    "B-jaw": (0, -.035, 1.555), "B-shoulder": (0, -.007, 1.405), "B-upperArm": (.265, .015, 1.405), "B-forearm": (.545, .012, 1.39), "B-hand": (.825, .008, 1.375),
    "B-thigh": (.125, -.012, .86), "B-shin": (.165, -.03, .475), "B-foot": (.17, .015, .09), "B-toe": (.175, -.15, .02),
}
HAND = 1.32    # le mani rispetto a quelle del corpo v10
FINGERS = hand(JOINTS["B-hand"], HAND)
JOINTS.update({f"B-{n}0{i + 1}": q[i] for n, q in FINGERS.items() for i in range(3)})


# quello che pende e oscilla per conto suo: perno, punta, chi lo porta (motion.py → `swing`)
HANGING = {"Beard": ((0, -.20, 1.47), (0, -.262, 1.30), "B-head"), "ClothF": ((0, -.24, .96), (0, -.31, .44), "B-hips"), "ClothB": ((0, .21, .96), (0, .29, .48), "B-hips")}


# --- busto ---------------------------------------------------------------------------------------------------------------------------

def trunk(p):
    d = join(egg(p, (0, .0, 1.27), (.265, .205, .235)), egg(p, (0, -.02, 1.05), (.235, .2, .2)), .08)
    q = p.copy()
    q[:, 0] = np.abs(q[:, 0])
    d = join(d, limb(q, (.04, .02, 1.44), (.235, .015, 1.4), .085, .095), .06)
    return join(d, limb(p, (0, -.01, 1.42), (0, -.03, 1.58), .078, .072), .03)


def lamellar(p):
    """File di piastrine di ferro cucite, qualcuna manca."""
    d = trunk(p) - .012
    th = around(p)
    row = p[:, 2] / .058
    r = np.floor(row)
    col = th * .235 / .05 + (r % 2) * .5
    c = np.floor(col)
    u, v = col - c, row - r
    h = np.sin(c * 91.7 + r * 47.3 + np.where(p[:, 1] > 0, 5, 0)) * 43758.5
    h = h - np.floor(h)
    plate = np.minimum(np.minimum(u, 1 - u) * .05, np.minimum(v + .1, 1.0 - v) * .058)
    up = smooth(.0, .006, plate) * (.0075 + .004 * (1 - v)) * np.where(h < .07, .12, 1) - .003 * (h - .5)
    holes = np.hypot((np.abs(u - .5) - .24) * .05, (v - .78) * .058)
    up = up - .004 * smooth(.0045, .0025, holes)
    d = d - D * up
    lim = np.maximum(p[:, 2] - 1.43, .955 - p[:, 2])
    return np.maximum(d, lim)


def under(p):
    d = trunk(p) - D * .002 * noise(p, .01)
    return np.maximum(d, np.maximum(p[:, 2] - 1.6, .93 - p[:, 2]))


def cone(p, top=1.0, low=.5, grow=0.0, fold=1.0):
    """Distanza (quasi) dalla campana di una gonna."""
    t = np.clip((top - p[:, 2]) / (top - low), 0, 1.15)
    th = around(p)
    waves = np.sin(th * 7 + 1.3) * .6 + np.sin(th * 13 + .4) * .4
    rx = .235 + .10 * t ** .8 + grow + waves * .014 * t * fold
    ry = .197 + .085 * t ** .8 + grow + waves * .014 * t * fold
    return (np.hypot(p[:, 0] / rx, p[:, 1] / ry) - 1) * np.minimum(rx, ry)


def rings(d, u, v, size=.0125, deep=.0032):
    """Maglia di ferro: anelli a file alterne sulla superficie di `d`."""
    r = np.floor(v / size)
    x = (u / size + (r % 2) * .5) % 1 - .5
    y = (v / size) % 1 - .5
    k = np.abs(np.hypot(x, y) - .36)
    return d - D * deep * smooth(.2, .02, k)


def mail(p):
    th = around(p)
    d = shell(cone(p), .017)
    d = rings(d, th * .28, p[:, 2])
    hem = .53 + .05 * noise(np.stack([th * .3, th * 0, th * 0], 1), .05, 3) + .03 * np.sin(th * 3)
    slit = np.abs(p[:, 0]) - np.clip((.8 - p[:, 2]) * .28, 0, 1)      # aperta davanti e dietro: si cammina
    d = np.maximum(d, np.maximum(hem - p[:, 2], p[:, 2] - .99))
    return np.maximum(d, -np.maximum(slit, p[:, 2] - .8))


def cloth(p):
    """Le strisce di stoffa davanti e dietro, strappate."""
    th = around(p)
    front = np.abs(th) < np.pi / 2
    a = np.where(front, th, np.pi - np.abs(th))
    w = .40 + .05 * np.sin(p[:, 2] * 22) - np.clip(.6 - p[:, 2], 0, 1) * .5
    d = shell(cone(p, grow=.017 + D * .003 * np.sin(a * 38 + 3 * noise(p, .1, 4)), fold=1.2), .011)
    hem = np.where(front, .40, .45) + .10 * noise(np.stack([a * .3 + 3 * front, a * 0, a * 0], 1), .035, 9)
    d = np.maximum(d, np.maximum(hem - p[:, 2], p[:, 2] - .985))
    d = np.maximum(d, (np.abs(a) - w) * .28)
    hole = ball(p, (.05, -.29, .62), .028)
    return np.maximum(d, -hole)


def belt(p):
    d = np.maximum(cone(p, grow=.022, fold=0), np.abs(p[:, 2] - .985) - .042)
    d = np.maximum(d, -cone(p, grow=-.02, fold=0))
    return d - D * .002 * smooth(.036, .03, np.abs(p[:, 2] - .985))


def buckle(p):
    y = -.226
    plate = box(p, (0, y, .985), (.06, .012, .055), .008)
    plate = np.maximum(plate, -box(p, (0, y - .012, .985), (.034, .012, .03), .004))
    d = join(plate, box(p, (.0, y - .008, .985), (.05, .006, .007), .003))
    for x in (-.17, -.12, .12, .17):
        yy = -np.sqrt(max(0, 1 - (x / .262) ** 2)) * .222
        d = join(d, egg(p, (x, yy, .985), (.014, .01, .014)))
    return d


CROSS = 1.215
def _chain(p, side):
    """Una catena in diagonale attorno al busto; anelli uno di piatto e uno di taglio."""
    n = V(.7071 * side, 0, -.7071)
    away = (p - V(0, 0, CROSS)) @ n                                  # fuori dal piano della catena
    h = trunk(p) - .026                                              # sopra le piastrine
    s = p @ V(.7071 * side, 0, .7071) * np.where(p[:, 1] < 0, 1, -1)
    if D == 0:
        return np.hypot(away, h) - .0175
    step = .031
    k = np.floor(s / step)
    u = (s / step - k - .5) * step
    flat = np.hypot(np.maximum(np.abs(u) - .009, 0), away) - .0135
    a = np.hypot(flat, h) - .0062
    b = np.hypot(np.hypot(np.maximum(np.abs(u) - .009, 0), h) - .0115, away) - .0062
    return np.where(k % 2 == 0, a, b)


def chains(p):
    d = np.minimum(_chain(p, 1), _chain(p, -1))
    return np.maximum(d, np.maximum(p[:, 2] - 1.47, .985 - p[:, 2]))


def lock(p):
    c = (0, -.268, CROSS - .02)
    d = box(p, c, (.062, .032, .056), .014)
    d = d - D * .003 * smooth(.02, .014, np.abs(np.abs(p[:, 0]) - .045))
    d = np.minimum(d, box(p, (0, -.302, CROSS - .02), (.03, .006, .036), .004))
    hole = np.minimum(np.hypot(p[:, 0], p[:, 2] - CROSS + .008) - .0095, np.maximum(np.abs(p[:, 0]) - .005 + (p[:, 2] - CROSS + .02) * .12, np.abs(p[:, 2] - CROSS + .028) - .02))
    d = np.maximum(d, -np.maximum(hole, p[:, 1] + .285))
    return np.minimum(d, np.maximum(ring(p, (0, -.262, CROSS + .036), (0, 1, 0), .036, .0115), CROSS + .02 - p[:, 2]))


def pelt(p):
    """Pelliccia marcia sulle spalle, più lunga dietro."""
    q = p.copy()
    q[:, 0] = np.abs(q[:, 0])
    d = join(limb(q, (.0, .085, 1.475), (.21, .03, 1.455), .085, .088), limb(q, (.12, -.09, 1.43), (.2, .01, 1.455), .05, .075), .05)
    back = egg(p, (0, .15, 1.3), (.215, .075, .24))
    d = join(d, back, .06)
    d = np.maximum(d, -egg(p, (0, -.06, 1.66), (.115, .125, .22)))
    s = np.stack([p[:, 0], p[:, 1], p[:, 2] * .3], 1)
    tuft = noise(s, .02, 2) * .6 + noise(s, .009, 5) * .4
    big = noise(s, .045, 8)
    return d - (.02 * big - .008) - D * .017 * (tuft - .4)


# --- testa ---------------------------------------------------------------------------------------------------------------------------

HC = (0, -.052, 1.692)
EYES = [(.043, -.166, 1.688), (-.043, -.166, 1.688)]


def dome(p):
    d = egg(p, HC, (.122, .14, .152)) - .006
    dent = ball(p, (-.1, -.09, 1.82), .05)
    d = cut(d, dent, .03)
    d = np.maximum(d, 1.655 + .052 * smooth(-.06, -.10, p[:, 1]) - p[:, 2])                      # davanti si ferma agli occhiali
    seam = np.minimum(np.abs(p[:, 0]), np.abs(p[:, 1] + .052))
    d = d - D * .0035 * smooth(.017, .013, seam)
    return d + D * .0022 * (fbm(p, .03, 3) - .5)


def trim(p):
    """Fascia, cresta, occhiali e nasale."""
    d = np.maximum(egg(p, HC, (.122, .14, .152)) - .015, np.abs(p[:, 2] - 1.715) - .017)
    comb = np.maximum(np.abs(p[:, 0]) - .011, egg(p, (0, -.045, 1.70), (.2, .158, .172)))
    comb = np.maximum(comb, 1.72 - p[:, 2])
    comb = comb + D * .003 * (np.abs(((p[:, 1] * 38) % 1) - .5) < .12)
    d = np.minimum(d, comb)
    for x, y, z in EYES:
        d = join(d, ring(p, (x, y - .004, z), (x * 2.2, -1, .12), .034, .0105), .006)
    nose = limb(p, (0, -.186, 1.715), (0, -.205, 1.632), .013, .017)
    d = join(d, nose, .008)
    q = p.copy()
    q[:, 0] = np.abs(q[:, 0])
    cheek = np.maximum(shell(egg(q, (0, -.055, 1.66), (.119, .135, .16)), .013), np.maximum(q[:, 2] - 1.69, 1.585 + (q[:, 1] + .1) * .4 - q[:, 2]))
    cheek = np.maximum(cheek, np.maximum(.052 - q[:, 0], q[:, 1] + .025))
    return np.minimum(d, cheek)


def face(p):
    d = join(egg(p, (0, -.06, 1.66), (.1, .115, .13)), egg(p, (0, -.095, 1.6), (.068, .078, .058)), .03)
    for x, y, z in EYES:
        d = cut(d, ball(p, (x, y - .012, z), .034), .008)
    cheek = np.minimum(ball(p, (.07, -.135, 1.632), .022), ball(p, (-.07, -.135, 1.632), .022))
    d = join(d, cheek, .02)
    d = cut(d, egg(p, (0, -.178, 1.592), (.034, .014, .009)), .004)
    return d - D * .003 * noise(p * V(1, 1, .4), .012, 6)


def eyes(p):
    return np.minimum(ball(p, (.043, -.147, 1.686), .021), ball(p, (-.043, -.147, 1.686), .021))


def beard(p):
    s = np.stack([p[:, 0] * 1.0, p[:, 1], p[:, 2] * .12 + np.abs(p[:, 0]) * .2], 1)
    d = join(limb(p, (0, -.135, 1.585), (0, -.235, 1.40), .062, .03), limb(p, (0, -.235, 1.40), (.012, -.262, 1.30), .03, .008), .02)
    q = p.copy()
    q[:, 0] = np.abs(q[:, 0])
    d = join(d, limb(q, (.055, -.10, 1.60), (.04, -.205, 1.42), .032, .01), .02)
    return d - .012 * (noise(s, .028, 4) - .4) - D * .011 * (noise(s, .008, 7) - .4)


def curtain(p):
    """Cotta di maglia appesa all'elmo, dietro e di lato."""
    th = around(p, 0, -.045)
    t = np.clip((1.69 - p[:, 2]) / .2, 0, 1)
    rx, ry = .121 + .045 * t, .137 + .03 * t
    w = 1 + .035 * np.sin(th * 9) * t
    d = shell((np.hypot(p[:, 0] / rx, (p[:, 1] + .045) / ry) - w) * .12, .013)
    d = rings(d, th * .14, p[:, 2])
    d = np.maximum(d, np.maximum(p[:, 2] - 1.70, 1.50 + .02 * np.sin(th * 5) - p[:, 2]))
    return np.maximum(d, (.95 - np.abs(th)) * .12)


# --- braccia (sinistra) --------------------------------------------------------------------------------------------------------------

SH, EL, WR = JOINTS["B-upperArm"], JOINTS["B-forearm"], JOINTS["B-hand"]


def _spin(p, c):
    return np.arctan2(p[:, 1] - c[1], p[:, 2] - c[2])


def sleeve(p):
    d = join(limb(p, (.2, .015, 1.405), EL, .098, .08), egg(p, (.35, .0, 1.41), (.12, .092, .092)), .04)
    a = _spin(p, SH)
    d = d - .006 * np.sin(p[:, 0] * 75 + 2 * np.sin(a)) * smooth(.36, .5, p[:, 0])
    d = rings(d, a * .085, p[:, 0])
    end = .535 + .022 * np.sin(a * 3 + 1) + .02 * noise(np.stack([a * .08, a * 0, a * 0], 1), .03, 2)
    return np.maximum(d, np.maximum(p[:, 0] - end, .17 - p[:, 0]))


def arm(p):
    d = join(limb(p, (.5, .012, 1.392), WR, .062, .042), egg(p, (.635, .012, 1.387), (.11, .062, .058)), .03)
    palm = box(p, (WR[0] + .083, .008, 1.376), (.072, .056, .021), .02)
    d = join(d, palm, .035)
    d = join(d, egg(p, (WR[0] + .045, -.035, 1.366), (.055, .034, .024)), .02)
    a = _spin(p, EL)
    d = d - D * .0045 * smooth(.3, 1, np.sin(a * 7 + p[:, 0] * 5)) * smooth(.95, .8, p[:, 0])        # tendini
    for name, q in FINGERS.items():
        big = 1.2 if name == "thumb" else .9 if name == "pinky" else 1
        f = limb(p, q[0], q[1], .0185 * big, .0168 * big)
        f = join(f, limb(p, q[1], q[2], .0168 * big, .0148 * big), .004)
        tip = np.array(q[2]) + (np.array(q[3]) - np.array(q[2])) * 1.15
        f = join(f, limb(p, q[2], tip, .0148 * big, .0085 * big), .004)
        for k in (0, 1, 2):
            f = join(f, ball(p, (q[k][0], q[k][1], q[k][2] + .004), .0185 * big), .006)              # nocche
        d = join(d, f, .008)
    return d - D * .002 * fbm(p * V(.5, 1, 1), .012, 3)


def bracer(p):
    """Stecche di ferro su cuoio, tre cinghie."""
    x0, x1 = .585, .812
    t = np.clip((p[:, 0] - x0) / (x1 - x0), 0, 1)
    r = np.hypot((p[:, 1] - .011), (p[:, 2] - 1.387 + .012 * t)) - (.0755 - .024 * t)
    a = _spin(p, (0, .011, 1.387))
    k = np.abs(((a / (2 * np.pi) * 7) % 1) - .5)
    d = r - D * .008 * smooth(.42, .34, k)
    strap = np.minimum(np.minimum(np.abs(p[:, 0] - .615), np.abs(p[:, 0] - .7)), np.abs(p[:, 0] - .785))
    d = np.minimum(d, np.maximum(r - .0125, strap - .011))
    return np.maximum(d, np.maximum(x0 - p[:, 0], p[:, 0] - x1))


# --- gambe (sinistra) ----------------------------------------------------------------------------------------------------------------

HI, KN, AN, TO = JOINTS["B-thigh"], JOINTS["B-shin"], JOINTS["B-foot"], JOINTS["B-toe"]


def trousers(p):
    d = join(limb(p, (.12, -.01, .90), KN, .112, .08), limb(p, KN, (.168, .0, .33), .08, .078), .03)
    fold = np.sin(p[:, 2] * 70 + 2 * np.sin(around(p, KN[0], KN[1]) * 2)) * smooth(.62, .42, p[:, 2])
    d = d - .005 * fold - D * .003 * (fbm(p, .025, 5) - .5)
    return np.maximum(d, np.maximum(.3 - p[:, 2], p[:, 2] - .93))


def boot(p):
    d = join(limb(p, (.168, .0, .39), (.17, .015, .12), .08, .06), egg(p, (.17, .022, .3), (.076, .078, .12)), .03)
    foot = join(egg(p, (.172, -.06, .058), (.062, .15, .062)), egg(p, (.176, -.145, .042), (.064, .085, .046)), .04)
    foot = join(foot, egg(p, (.17, .045, .055), (.053, .058, .06)), .03)
    d = join(d, foot, .05)
    a = around(p, .169, .01)
    w = ((p[:, 2] + .02 * a / np.pi) / .043)                                                    # fasce di pelle avvolte
    d = d - D * .0075 * (1 - (w % 1)) * smooth(.095, .13, p[:, 2]) - D * .002 * noise(p, .008, 4)
    top = .405 + .012 * np.sin(a * 5)
    return np.maximum(d, np.maximum(p[:, 2] - top, .004 - p[:, 2]))


def sole(p):
    d = np.maximum(join(egg(p, (.176, -.115, .02), (.07, .13, .05)), egg(p, (.17, .035, .02), (.06, .08, .05)), .05), p[:, 2] - .022)
    return np.maximum(d, .0 - p[:, 2])


def greave(p):
    """Schiniere: una piastra col filo in mezzo, legata da due cinghie."""
    a = around(p, .169, .008)
    r = np.hypot(p[:, 0] - .169, p[:, 1] - .004)
    t = np.clip((p[:, 2] - .12) / .32, 0, 1)
    body = .088 + .022 * t + .012 * np.exp(-(a / .22) ** 2)
    d = np.maximum(shell(r - body, .012), (np.abs(a) - 1.15 + .25 * (1 - t)) * .09)
    knee = np.maximum(shell(egg(p, (.166, -.045, .485), (.09, .088, .082)), .013), p[:, 1] + .055)
    d = np.maximum(d, np.maximum(.125 - p[:, 2], p[:, 2] - .44))
    d = d + D * .002 * (fbm(p, .03, 9) - .5)
    strap = np.maximum(r - .092, np.minimum(np.abs(p[:, 2] - .19), np.abs(p[:, 2] - .345)) - .011)
    return np.minimum(d, knee), np.maximum(strap, -(r - .06))


# --- spallacci -----------------------------------------------------------------------------------------------------------------------

def big_shoulder(p):
    """Destro (specchiato in x positiva): quattro lame una sull'altra, bordo rialzato."""
    q = flip(p)
    out = np.full(len(p), 9.0, F)
    for i, (x, z, rx, ry, rz) in enumerate([(.262, 1.415, .125, .155, .135), (.315, 1.402, .115, .148, .128), (.368, 1.39, .105, .138, .118), (.42, 1.38, .095, .126, .106)]):
        d = shell(egg(q, (x, .012, z), (rx, ry, rz)), .013)
        d = np.maximum(d, np.maximum(z - .045 - .02 * i * 0 - q[:, 2], x - .02 - q[:, 0] if i else .17 - q[:, 0]))
        edge = np.abs(q[:, 2] - (z - .037))
        d = d - D * .004 * smooth(.01, .005, edge)
        out = np.minimum(out, d)
    for y in (-.1, -.035, .035, .1):
        zz = 1.415 + .135 * np.sqrt(max(0, 1 - ((y - .012) / .155) ** 2))
        out = np.minimum(out, egg(q, (.275, y, zz + .004), (.012, .012, .009)))
    crest = np.maximum(np.abs(q[:, 0] - .225) - .008, egg(q, (.24, .012, 1.42), (.2, .165, .185)))     # guardacollo
    crest = np.maximum(crest, np.maximum(1.47 - q[:, 2], -(egg(q, (.24, .012, 1.41), (.3, .13, .13)))))
    return np.minimum(out, crest)


def small_shoulder(p):
    d = shell(egg(p, (.285, .012, 1.41), (.135, .142, .125)), .013)
    d = np.maximum(d, np.maximum(1.38 - p[:, 2], .175 - p[:, 0]))
    d = d - D * .004 * smooth(.012, .006, np.abs(p[:, 2] - 1.39))
    bite = cells(p, .06, 3)
    d = np.maximum(d, -ball(p, (.40, -.10, 1.41), .05))
    boss = egg(p, (.30, .012, 1.535), (.035, .035, .016))
    return np.minimum(d, boss)


# --- la porta: x = larghezza, z = altezza, −y = fuori. Origine al centro. ----------------------------------------------------------------

DOOR = (.46, .035, .77)
PLANKS = [(-.368, .72, .012), (-.184, .765, -.006), (0, .775, .0), (.184, .75, .008), (.368, .665, -.004)]


def planks(p):
    out = np.full(len(p), 9.0, F)
    for i, (x, top, tilt) in enumerate(PLANKS):
        q = p.copy()
        q[:, 0] = q[:, 0] - x - tilt * q[:, 2]
        jag = .035 * noise(np.stack([q[:, 0], q[:, 0] * 0, q[:, 0] * 0], 1), .022, 20 + i)
        half = (top + .765) / 2
        d = box(q, (0, .004 * (i % 2) * D, (top - .765) / 2), (.0895 if D else .094, .031, half), .009)
        if D:
            s = np.stack([q[:, 0], q[:, 1], q[:, 2] * .06], 1)
            d = d + .0055 * (fbm(s, .022, 30 + i, 3) - .4) + .012 * smooth(.62, .8, noise(s, .03, 40 + i))
        d = np.maximum(d, q[:, 2] - top + jag + .03 * (q[:, 0] > .03) * (i == 4))
        out = np.minimum(out, d)
    corner = p @ (V(.62, 0, -.78)) - .69 - .05 * noise(p * V(1, .2, 1), .06, 3)                  # l'angolo in basso è rotto
    out = np.maximum(out, corner)
    chip = ball(p, (-.47, 0, .18), .07) + .03 * noise(p, .03, 2)
    out = np.maximum(out, -chip)
    if D:
        for a, b, w in SLASHES:                                                                  # colpi d'ascia
            out = np.maximum(out, -(limb(p, a, b, w, w * .3)))
    return np.maximum(out, -carve(p))


SLASHES = [((-.3, -.036, .5), (-.12, -.036, .36), .008), ((.12, -.036, -.38), (.33, -.036, -.24), .009), ((-.38, -.036, -.12), (-.27, -.036, -.3), .007), ((.2, -.036, .6), (.27, -.036, .46), .007)]


def carve(p):
    """Il segno di chi chiude: un'asta che attraversa un anello chiuso. Arde finché la porta regge."""
    if D == 0:
        return np.full(len(p), 9.0, F)
    q = p.copy()
    q[:, 0] = np.abs(q[:, 0])
    flat = q * V(1, 0, 1)
    d = limb(flat, (0, 0, .16), (0, 0, .67), .0125, .0125)
    d = np.minimum(d, np.abs(np.hypot(q[:, 0], q[:, 2] - .43) - .125) - .012)
    one = p * V(1, 0, 1)
    d = np.minimum(d, limb(one, (-.082, 0, .50), (.082, 0, .36), .0115, .0115))
    d = np.minimum(d, limb(flat, (.0, 0, .235), (.055, 0, .205), .0105, .009))
    return np.maximum(d, p[:, 1] + .016)


def irons(p):
    """Cardini, borchie, fasce ai bordi, anello."""
    q = p.copy()
    out = np.full(len(p), 9.0, F)
    for z in (.44, -.02, -.52):
        if z == -.02:
            continue
        lift = .022 * np.sin((p[:, 0] + .46) * 3.2)
        t = np.clip((p[:, 0] + .48) / .86, 0, 1)
        w = .046 - .016 * t + .02 * np.exp(-((t - .5) / .06) ** 2)
        strap = np.maximum(np.maximum(np.abs(p[:, 2] - z) - w, np.abs(p[:, 0] + .05) - .43), np.abs(p[:, 1]) - .047)
        out = np.minimum(out, strap)
        for s in (1, -1) if D else ():                                                           # le code a ricciolo
            curl = ring(p, (.385, -.040, z + s * .042), (0, 1, 0), .036, .0115)
            out = np.minimum(out, np.maximum(curl, .36 - p[:, 0] - 0.02))
        for x in (-.41, -.25, -.05, .16, .30):
            out = np.minimum(out, egg(p, (x, -.049, z), (.017, .013, .017)))
    edge = np.maximum(np.abs(p[:, 0] + .455) - .022, np.maximum(np.abs(p[:, 2] + .0) - .70, np.abs(p[:, 1]) - .043))
    edge = np.maximum(edge, -box(p, (-.47, 0, .18), (.08, .1, .09)))
    out = np.minimum(out, edge)
    boss = np.maximum(np.hypot(p[:, 0], p[:, 2] - .02) - .088, np.maximum(-.075 - p[:, 1], p[:, 1] - .01))
    boss = np.maximum(boss, egg(p, (0, -.01, .02), (.11, .068, .11)))
    out = np.minimum(out, boss)
    out = np.minimum(out, limb(p, (0, -.07, .05), (0, -.095, .045), .016, .014))
    return out + .002 * (fbm(p, .03, 5) - .5) if D else out


def knocker(p):
    return ring(p, (0, -.093, -.055), (0, 1, .13), .098, .0155)


def back(p):
    """Dietro: due traverse e le cinghie del braccio."""
    d = np.minimum(box(p, (0, .05, .3), (.43, .022, .05), .006), box(p, (0, .05, -.36), (.40, .022, .05), .006))
    return d + .004 * (fbm(p * V(.08, 1, 1), .02, 6) - .5) if D else d


DOOR_GRIP = (-.109, .088, .126)     # (nella porta rimpicciolita) dove si chiude il pugno (la maniglia è verticale), e il braccio passa nel cappio

def grips(p):
    handle = limb(p, (-.13, .105, .05), (-.13, .105, .25), .015, .015)
    for z in (.05, .25):
        handle = np.minimum(handle, limb(p, (-.13, .105, z), (-.13, .03, z), .015, .018))
    loop = np.maximum(np.abs(np.hypot(p[:, 1] - .05, p[:, 2] - .15) - .085) - .007, np.abs(p[:, 0] - .12) - .03)
    return np.minimum(handle, np.maximum(loop, .03 - p[:, 1]))


# --- la sbarra: lunga lungo z, impugnata in (0, 0, 0) --------------------------------------------------------------------------------------

def beam(p):
    s = np.stack([p[:, 0], p[:, 1], p[:, 2] * .07], 1)
    t = smooth(-.30, .35, p[:, 2])
    half = .026 + .028 * t
    q = np.abs(p[:, :2]) - half[:, None]
    d = np.linalg.norm(np.maximum(q, 0), axis=1) + np.minimum(q.max(axis=1), 0) - .008
    d = d + D * (.004 * (fbm(s, .016, 3, 3) - .4))
    jag = .05 * noise(p * V(1, 1, 0), .02, 5)
    return np.maximum(d, np.maximum(p[:, 2] - 1.05 + jag, -.46 - p[:, 2]))


def bands(p):
    out = np.full(len(p), 9.0, F)
    for z, h in ((.42, .022), (.63, .03), (.84, .03), (-.43, .03)):
        g = .026 + .028 * float(smooth(-.30, .35, np.array(z))) + .013
        out = np.minimum(out, box(p, (0, 0, z), (g, g, h), .005))
        if z > .5:
            for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                out = np.minimum(out, limb(p, (a * g * .9, b * g * .9, z), (a * (g + .042), b * (g + .042), z), .019, .004))
    return out + D * .002 * (fbm(p, .02, 8) - .5)


def wrap(p):
    r = np.hypot(p[:, 0], p[:, 1]) - .041
    w = (p[:, 2] + .012 * np.arctan2(p[:, 1], p[:, 0]) / np.pi) / .024
    return np.maximum(r - D * .004 * (1 - np.abs((w % 1) * 2 - 1)), np.abs(p[:, 2]) - .15)


# --- quello che cresce, per terra -----------------------------------------------------------------------------------------------------------

ICE = {
    "torso": [((-.2, .02, 1.55), (-.27, .05, 1.71), .03), ((-.27, -.03, 1.54), (-.37, -.05, 1.66), .026), ((-.24, .08, 1.52), (-.31, .17, 1.67), .028), ((.22, .05, 1.52), (.29, .1, 1.63), .024),
              ((0, .2, 1.42), (.02, .33, 1.53), .03), ((.1, .2, 1.36), (.16, .3, 1.44), .022), ((-.1, .2, 1.34), (-.15, .31, 1.42), .024), ((.17, .02, 1.53), (.18, .03, 1.62), .02)],
    "head": [((.03, .02, 1.82), (.05, .07, 1.93), .02), ((-.04, .02, 1.81), (-.07, .08, 1.95), .023), ((0, .07, 1.77), (.0, .17, 1.86), .022), ((-.09, -.02, 1.76), (-.16, .0, 1.84), .018)],
    "door": [((-.36, -.01, .68), (-.4, -.02, .9), .034), ((-.27, -.02, .7), (-.25, -.05, .84), .026), ((.12, .0, .74), (.15, -.01, .89), .03), ((.2, -.02, .7), (.27, -.05, .83), .026), ((-.1, .0, .73), (-.08, .0, .84), .022),
             ((-.44, -.02, -.2), (-.55, -.05, -.1), .026), ((-.44, -.02, -.32), (-.53, -.04, -.4), .02), ((.40, -.04, .44), (.5, -.1, .52), .024), ((-.2, -.04, -.55), (-.22, -.13, -.63), .024), ((.05, -.04, -.6), (.07, -.12, -.7), .022)],
}


ROOTS = {
    "torso": [[(-.29, .07, 1.53), (-.25, -.12, 1.47), (-.13, -.235, 1.33), (-.05, -.262, 1.13), (-.10, -.27, .97), (-.07, -.305, .78)], [(-.25, .1, 1.5), (-.12, .23, 1.36), (.05, .25, 1.2), (.16, .2, 1.03), (.2, .235, .8)],
              [(.22, .1, 1.5), (.25, -.05, 1.5), (.21, -.165, 1.36), (.23, -.13, 1.15), (.26, -.12, .96)]],
    "head": [[(.09, .06, 1.70), (.10, -.04, 1.80), (.03, -.08, 1.855), (-.07, -.05, 1.83), (-.12, .0, 1.74), (-.13, .05, 1.6)]],
    "door": [[(-.44, -.04, -.74), (-.36, -.055, -.5), (-.42, -.055, -.2), (-.27, -.05, .05), (-.33, -.05, .3), (-.22, -.045, .55), (-.26, -.02, .76), (-.24, .06, .72)], [(.2, -.045, -.72), (.12, -.05, -.45), (.24, -.05, -.25), (.2, -.05, .0), (.36, -.045, .2), (.3, -.045, .42)],
             [(-.36, -.055, -.5), (-.2, -.055, -.35), (-.13, -.05, -.18)], [(.24, -.05, -.25), (.38, -.045, -.12), (.46, -.02, .02), (.45, .05, .06)]],
}


# --- i pezzi --------------------------------------------------------------------------------------------------------------------------

DOOR_SIZE = .84            # la porta è disegnata a grandezza vera e poi rimpicciolita: sopra il bordo si devono vedere gli occhi


def sized(f):
    return lambda p: f(p / DOOR_SIZE) * DOOR_SIZE


BREAKS = (-.092, .092)     # la porta si spacca qui, fra un'asse e l'altra: tre strisce, ognuna in due (sotto 0–2, sopra 3–5)


def shard(i, shape):
    """Il pezzo `i` della porta: insieme fanno la porta intera, uno alla volta volano via quando si rompe."""
    k, top = i % 3, i >= 3

    def f(p):
        teeth = np.abs(((p[:, 0] / .061 + k * .37) % 1) - .5) * .11 + .03 * np.sin(p[:, 0] * 31 + k)
        split = p[:, 2] - (.14, .22, .06)[k] - teeth
        d = np.maximum(shape(p), -split if top else split)
        if k > 0:
            d = np.maximum(d, BREAKS[k - 1] - p[:, 0])
        if k < 2:
            d = np.maximum(d, p[:, 0] - BREAKS[k])
        return d
    return f


DOOR_SHAPES = [(planks, "oak"), (irons, "iron"), (knocker, "bronze"), (back, "oak"), (grips, "strap")]


PARTS = {   # nome: (forme e il loro materiale, scatola, passo della griglia, triangoli, di chi è la texture)
    "torso": ([(under, "leather"), (lamellar, "iron"), (chains, "steel"), (lock, "bronze"), (belt, "strap"), (buckle, "bronze")], (-.36, -.34, .9), (.36, .32, 1.62), .0065, 1300, "body"),
    "skirt": ([(mail, "mail"), (cloth, "cloth")], (-.4, -.36, .36), (.4, .36, 1.02), .0055, 1080, "body"),
    "pelt": ([(pelt, "fur")], (-.36, -.22, 1.0), (.36, .3, 1.62), .009, 540, "body"),
    "head": ([(dome, "iron"), (trim, "bronze"), (face, "skin"), (eyes, "eye"), (curtain, "mail"), (beard, "beard")], (-.2, -.32, 1.24), (.2, .16, 1.92), .0045, 1420, "body"),
    "arm": ([(sleeve, "mail"), (arm, "skin"), (bracer, "splint")], (.15, -.16, 1.24), (1.13, .15, 1.53), .005, 1000, "body"),
    "leg": ([(trousers, "wool"), (boot, "leather"), (sole, "strap"), (lambda p: greave(p)[0], "iron"), (lambda p: greave(p)[1], "strap")], (.02, -.27, -.01), (.33, .16, .96), .0055, 800, "body"),
    "shoulder_r": ([(big_shoulder, "iron")], (-.56, -.2, 1.3), (-.1, .22, 1.64), .0048, 600, "body"),
    "shoulder_l": ([(small_shoulder, "iron")], (.1, -.2, 1.32), (.46, .22, 1.58), .0055, 260, "body"),
    **{f"door_{i}": ([(sized(shard(i, s)), m) for s, m in DOOR_SHAPES], (-.48, -.13, -.7), (.48, .14, .7), .005, (400, 420, 330, 300, 260, 280)[i], "door") for i in range(6)},
    "bar": ([(beam, "oak"), (bands, "iron"), (wrap, "strap")], (-.13, -.13, -.5), (.13, .13, 1.08), .005, 420, "door"),
    "ice_torso": ([(crystals(ICE["torso"]), "ice")], (-.42, -.1, 1.28), (.34, .36, 1.75), .006, 190, "growth"), "ice_head": ([(crystals(ICE["head"]), "ice")], (-.2, -.06, 1.7), (.1, .2, 1.98), .005, 90, "growth"), "ice_door": ([(sized(crystals(ICE["door"])), "ice")], (-.52, -.14, -.64), (.48, .06, .8), .007, 230, "growth"),
    "roots_torso": ([(vines(ROOTS["torso"], lambda: D), "root")], (-.36, -.36, .72), (.34, .32, 1.6), .007, 560, "growth"), "roots_head": ([(vines(ROOTS["head"], lambda: D), "root")], (-.19, -.14, 1.54), (.16, .12, 1.92), .006, 170, "growth"), "roots_door": ([(sized(vines(ROOTS["door"], lambda: D)), "root")], (-.45, -.1, -.7), (.45, .12, .7), .007, 620, "growth"),
}
ATLASES = {"body": 1.0, "door": 1.0, "growth": .5}                              # texture, e quanto è grande rispetto alla misura chiesta
DENSITY = {"head": 1.45, "arm": 1.05, "leg": .85, "skirt": .85}                   # la testa vale più texture
MIRRORED = ("arm", "leg")
FINE = ("head", "arm")
THIN = tuple(n for n in PARTS if n.startswith(("door", "bar")))
NEAR = {"torso": ["torso", "pelt", "skirt", "head"], "skirt": ["skirt", "torso", "leg"], "pelt": ["pelt", "torso", "head", "shoulder_r", "shoulder_l"], "head": ["head", "pelt", "torso"], "arm": ["arm", "shoulder_l"],
        "leg": ["leg", "skirt"], "shoulder_r": ["shoulder_r", "pelt", "arm"], "shoulder_l": ["shoulder_l", "pelt", "arm"], **{f"door_{i}": [f"door_{k}" for k in range(6)] for i in range(6)}}


# --- colori suoi (gli altri in paint.py) ------------------------------------------------------------------------------------------------

def paint_cloth(p, edge, deep, up):
    n = len(p)
    c = mix(flat(rgb(112, 44, 34), n), flat(rgb(78, 34, 30), n), fbm(p, .08, 3))
    c = mix(c, flat(rgb(120, 92, 66), n), smooth(.52, .75, fbm(p, .05, 9)) * .55)                   # stinta
    c = mix(c, flat(rgb(48, 34, 28), n), smooth(.62, .42, p[:, 2]) * .65)                           # terra in fondo
    weave = .9 + .2 * (np.sin(p[:, 2] * 1400) * np.sin(p[:, 0] * 1400) > 0)
    a = np.abs(np.abs(np.arctan2(p[:, 0], -p[:, 1])) % np.pi)
    a = np.minimum(a, np.pi - a)
    line = smooth(.008, .004, np.abs(np.abs(a - .31) * .28 - .0)) * (noise(p, .03, 2) > .3)          # bordo tessuto
    c = mix(c * weave[:, None], flat(rgb(168, 132, 74), n), line * .7)
    return mix(c, c * .35, np.clip(deep, 0, .8)), np.full(n, .95), np.zeros(n), 0


def paint_beard(p, edge, deep, up):
    n = len(p)
    s = np.stack([p[:, 0] + .2 * np.abs(p[:, 0]), p[:, 1], p[:, 2] * .12], 1)
    c = mix(flat(rgb(118, 114, 106), n), flat(rgb(206, 202, 192), n), smooth(.3, .75, noise(s, .006, 7)))
    c = mix(c, flat(rgb(110, 90, 66), n), smooth(1.42, 1.28, p[:, 2]) * .45)
    return mix(c, flat(rgb(44, 40, 38), n), np.clip(deep * 1.4, 0, .85)), np.full(n, .95), np.zeros(n), 0


def paint_skin(p, edge, deep, up):
    n = len(p)
    c = mix(flat(rgb(140, 146, 132), n), flat(rgb(104, 112, 106), n), fbm(p, .05, 3))
    c = mix(c, flat(rgb(96, 84, 92), n), smooth(.52, .72, fbm(p, .035, 11)) * .6)                   # livido
    c = mix(c, flat(rgb(62, 58, 60), n), smooth(.98, 1.09, p[:, 0]) * .75)                          # dita nere di gelo
    c = mix(c, flat(rgb(44, 40, 42), n), np.clip(deep * 1.3, 0, .85))
    socket = np.minimum(np.linalg.norm(p - V(.043, -.15, 1.688), axis=1), np.linalg.norm(p - V(-.043, -.15, 1.688), axis=1))
    c = mix(c, flat(rgb(16, 14, 16), n), smooth(.05, .036, socket))
    return mix(c, flat(rgb(186, 188, 170), n), np.clip(edge * .8 - .1, 0, .5)), np.full(n, .7), np.zeros(n), 0


PAINT = {"cloth": paint_cloth, "beard": paint_beard, "skin": paint_skin}


def lights(name, q, n):
    """Quello che arde oltre agli occhi: il segno inciso sulla porta."""
    if not name.startswith("door_"):
        return 0.0
    return smooth(.004, -.004, carve(q / DOOR_SIZE * V(1, 0, 1) + V(0, -.03, 0))) * (n[:, 1] < -.5)


# --- ossa e pesi (bones.py) ---------------------------------------------------------------------------------------------------------------

FIST = (.10, -.008, -.03)                                                       # dal polso al centro del pugno
_w = np.array(JOINTS["B-hand"])
PROPS = {   # cosa tiene, in posa a T: dove, come è girato (colonne: i suoi assi), chi lo porta. La porta davanti al polso sinistro, la sbarra nel pugno destro, in avanti
    "Door": ((_w[0] - .02, -.16, _w[2]), np.eye(3), "B-hand.L"), "Bar": ((-_w[0] - FIST[0], _w[1] + FIST[1], _w[2] + FIST[2]), np.array([(1, 0, 0), (0, 0, -1), (0, 1, 0)]), "B-hand.R")}
HELD = {n: "Door" if "door" in n else "Bar" for n in PARTS if "door" in n or n == "bar"}


def _torso(v):
    w = spine(v, (.93, 1.04), (1.08, 1.24), (1.46, 1.56))
    arm = ramp(.19, .30, np.abs(v[:, 0])) * ramp(1.24, 1.38, v[:, 2]) * .35
    w = {k: x * (1 - arm) for k, x in w.items()}
    w["B-shoulder.L"], w["B-shoulder.R"] = arm * (v[:, 0] > 0), arm * (v[:, 0] < 0)
    return w


def _skirt(v):
    down = ramp(.90, .55, v[:, 2])
    left = ramp(-.10, .10, v[:, 0])
    leg = down * .72
    knee = ramp(.60, .42, v[:, 2]) * .35
    a = np.arctan2(v[:, 0], -v[:, 1])
    strip = ramp(.62, .40, np.minimum(np.abs(a), np.pi - np.abs(a))) * ramp(.94, .74, v[:, 2])      # le strisce di stoffa
    front = v[:, 1] < 0
    leg = leg * (1 - strip)
    return {"ClothF": strip * front, "ClothB": strip * ~front, "B-hips": (1 - strip) - leg, "B-thigh.L": leg * left * (1 - knee), "B-thigh.R": leg * (1 - left) * (1 - knee), "B-shin.L": leg * left * knee, "B-shin.R": leg * (1 - left) * knee}


def _pelt(v):
    arm = ramp(.13, .26, np.abs(v[:, 0])) * ramp(1.2, 1.36, v[:, 2]) * .55
    return {"B-chest": 1 - arm, "B-shoulder.L": arm * (v[:, 0] > 0), "B-shoulder.R": arm * (v[:, 0] < 0)}


def _head(v):
    low = ramp(1.60, 1.50, v[:, 2]) * ramp(-.12, -.04, v[:, 1])       # il fondo della cotta resta sulle spalle
    tip = ramp(1.52, 1.36, v[:, 2]) * ramp(-.12, -.18, v[:, 1])
    chest = low * .6
    return {"B-head": 1 - chest - tip, "B-chest": chest, "Beard": tip}


def _shoulder(side):
    def f(v):
        w = .30 + .40 * ramp(.24, .42, np.abs(v[:, 0]))
        return {"B-shoulder." + side: 1 - w, "B-upperArm." + side: w}
    return f


WEIGHTS = {"torso": _torso, "skirt": _skirt, "pelt": _pelt, "head": _head, "arm": lambda v: arm_weights(v, FINGERS, (.20, .32), (.49, .60), (.79, .85), (.905, .008, 1.376), (.07, .055, .03)),
           "leg": lambda v: leg_weights(v, (.93, .82), (.54, .42), (.16, .08), (-.12, -.17)), "shoulder_r": _shoulder("R"), "shoulder_l": _shoulder("L"),
           "ice_torso": _pelt, "ice_head": whole("B-head"), "roots_torso": _torso, "roots_head": whole("B-head"), **{n: whole(p) for n, p in HELD.items()}}
OBJECTS = {"Body": ["torso", "skirt", "pelt", "head", "arm", "leg", "shoulder_r", "shoulder_l"], "Beam": ["bar"], **{f"Door{i}": [f"door_{i}"] for i in range(6)},
           "IceBody": ["ice_torso", "ice_head"], "IceDoor": ["ice_door"], "RootsBody": ["roots_torso", "roots_head"], "RootsDoor": ["roots_door"]}
UNLIT = ("growth",)                                                              # texture senza niente che arda
