"""I due zaini, ognuno con quello che chiede la sua ricetta (il comune: tela, corda e cuoio; il raro: stoffa spessa, cuoio, cinghie e anelli
di ferro), tessuto spesso e anelli di ferro. Modelli da script solo per il render dell'icona, come la carne (meats.py); attrezzi comuni in still.py.
`python tools/sculpt/bags.py <cartella d'uscita> [passo] [base|travel|cloth|ring]` (passo 0.006; 0.012 per una prova veloce), poi
`render_icon.py -- <cartella>/<id>.glb <icona> --prop 0`: gli oggetti sono già in posa."""
import numpy as np

from sdf import F, V, both, box, cut, fbm, join, limb, noise, ring, smooth, turn
from still import flat, lin, mix, run

OAT, OAT_DARK = lin(178, 156, 120), lin(128, 106, 76)
HIDE, HIDE_LIGHT, HIDE_DARK = lin(88, 47, 30), lin(122, 70, 43), lin(43, 24, 17)
THREAD = lin(214, 190, 146)
IRON, IRON_LIGHT = lin(136, 138, 142), lin(226, 226, 226)


# --- materiali ----------------------------------------------------------------------------------------------------------------------------

def weave(u, v, size):
    """Spina di pesce grossa: 0 fra un filo e l'altro, 1 in cima al filo."""
    lane = u / (size * 5)
    lean = np.abs((lane % 1) - .5) * 5
    return .5 + .5 * np.cos(2 * np.pi * (v / size + lean))


def cloth_color(p, u, v, size, edge, deep, seed=0):
    c = mix(flat(OAT, p), flat(OAT_DARK, p), smooth(.35, .75, fbm(p, .35, 3 + seed)) * .55)
    c = c * (.62 + .50 * weave(u, v, size) * (.7 + .6 * noise(p, .03, 5)))[:, None]
    c = mix(c, flat(lin(212, 194, 160), p), edge * .45)
    return mix(c, flat(lin(66, 50, 36), p), deep * .8)


def hide_color(p, edge, deep, seed=0):
    c = mix(flat(HIDE, p), flat(HIDE_LIGHT, p), smooth(.42, .72, fbm(p, .28, 11 + seed)) * .7)
    c = c * (.80 + .36 * noise(p, .018, 6 + seed))[:, None]
    c = mix(c, flat(HIDE_DARK, p), smooth(.5, .7, fbm(p, .13, 31 + seed)) * .45)
    c = mix(c, flat(lin(168, 108, 68), p), edge * .6)
    return mix(c, flat(lin(26, 14, 10), p), deep * .9)


def iron_color(p, edge, deep, seed=0):
    c = mix(flat(IRON, p), flat(lin(92, 94, 100), p), smooth(.35, .7, fbm(p, .09, 41 + seed)))
    c = mix(c, flat(IRON_LIGHT, p), edge * .8)
    c = mix(c, flat(lin(112, 62, 34), p), smooth(.62, .74, fbm(p, .11, 47 + seed)) * .4)
    return mix(c, flat(lin(24, 22, 22), p), deep * .7)


def dashes(near, along, wide=.011, pace=.062):
    """Cucitura: tratti lungo una riga, `near` = distanza dalla riga."""
    return smooth(wide, wide * .5, np.abs(near)) * smooth(.30, .22, np.abs((along / pace) % 1 - .5))


# --- zaino --------------------------------------------------------------------------------------------------------------------------------
# davanti = −Y, base a z 0; due cinghie a x = ±BELT

BELT, BELT_WIDE = .33, .062
RING_Z, RING_BIG, RING_THIN = .69, .122, .030
TOP = 1.32


def bulk(p):
    """Il sacco pieno, liscio: largo in basso, le spalle che cadono."""
    x, y, z = p[:, 0], p[:, 1], p[:, 2]
    t = np.clip(z / TOP, 0, 1)
    wide = 1.06 - .22 * t ** 2.2 + .05 * np.sin(np.pi * t)
    q = np.stack([x / wide, (y + .04 * np.sin(np.pi * t)) / wide, z], 1)
    d = box(q, (0, 0, TOP / 2), (.60, .37, TOP / 2), .25)
    return d - .05 * (fbm(p, .55, 2, 2) - .5)


def sack(p, fine=True):
    d = bulk(p)
    if fine:
        x, z = p[:, 0], p[:, 2]
        folds = np.sin(x * 15 + 3 * z + 5 * noise(p, .5, 4)) * smooth(.45, .60, z) * smooth(1.2, .9, z)
        d = d - .012 * folds - .007 * weave(p[:, 0] + p[:, 1], z, .034)
    return d


def sack_paint(p, n, edge, deep):
    return cloth_color(p, p[:, 0] + p[:, 1], p[:, 2], .034, edge, deep)


def base_line(p):
    return p[:, 2] - .27 - .05 * np.cos(p[:, 0] * 5.0) * smooth(.1, -.2, p[:, 1])


def base(p):
    d = both(bulk(p) - .034, base_line(p), .02)
    return d - .006 * (fbm(p, .09, 8, 3) - .5)


def base_paint(p, n, edge, deep):
    c = hide_color(p, edge, deep, 2)
    return mix(c, flat(THREAD, p), dashes(base_line(p) + .045, p[:, 0] + p[:, 1]) * .9)


def flap_line(p):
    """Distanza dentro la patta: scende davanti con una curva, corta di lato e dietro."""
    x, y, z = p[:, 0], p[:, 1], p[:, 2]
    front = .80 + .42 * np.abs(x / .62) ** 2.6
    low = front + (1.17 - front) * smooth(-.16, .04, y)
    return low - z


def flap(p):
    d = both(bulk(p) - .052, flap_line(p) * .85, .025)
    return d - .008 * (fbm(p, .10, 14, 3) - .5) - .012 * (noise(p, .4, 9) - .5)


def flap_paint(p, n, edge, deep):
    c = hide_color(p, edge, deep, 5)
    inside = -flap_line(p)
    c = mix(c, flat(THREAD, p), dashes(inside - .055, p[:, 0] * 1.15 + p[:, 1]) * .9)
    front = smooth(-.12, -.2, p[:, 1])                                                          # nodo impresso a fuoco: quattro anelli intrecciati
    q = np.stack([p[:, 0], p[:, 2] - 1.025], 1)
    d = np.minimum.reduce([np.abs(np.hypot(q[:, 0] - a, q[:, 1] - b) - .070) for a, b in ((.052, 0), (-.052, 0), (0, .052), (0, -.052))])
    return mix(c, flat(lin(30, 15, 10), p), smooth(.013, .006, d) * front * .9)


def on_front(p, extra):
    """Superficie davanti di tutto quello che c'è sotto le cinghie."""
    return np.minimum(np.minimum(bulk(p), base(p)), flap(p)) - extra


def belts(p):
    x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]
    side = np.abs(x - BELT) - BELT_WIDE - .004 * (noise(p, .06, 3) - .5)
    gap = .075 - np.abs(z - RING_Z)                                                              # si interrompono dove passa l'anello
    strip = both(np.abs(on_front(p, .012)) - .017, side, .012)
    strip = both(strip, y + .02, .01)
    strip = both(strip, .13 - z, .01)
    strip = both(strip, gap, .01)
    for sign in (1, -1):                                                                          # il risvolto attorno al ferro
        for end in (1, -1):
            q = p - V(sign * BELT, FRONT, RING_Z + end * RING_BIG)
            loop = np.hypot(q[:, 1], q[:, 2]) - .060
            strip = join(strip, both(loop, np.abs(q[:, 0]) - BELT_WIDE, .012), .02)
    return strip


def belts_paint(p, n, edge, deep):
    c = hide_color(p, edge, deep, 8) * .78
    side = np.abs(np.abs(p[:, 0]) - BELT) - BELT_WIDE
    return mix(c, flat(THREAD, p), dashes(side + .017, p[:, 2], .007, .05) * .75)


def tabs(p):
    """Linguette di cuoio che tengono gli anelli di lato."""
    d = np.full(len(p), 9., F)
    for sign in (1, -1):
        q = p - V(sign * (HIP + .030), -.02, EYE_Z)
        d = np.minimum(d, both(np.hypot(q[:, 0], q[:, 2]) - .056, np.abs(q[:, 1]) - .060, .015))
        d = np.minimum(d, both(both(np.abs(bulk(p) - .012) - .018, np.abs(q[:, 1]) - .060, .01), np.maximum(np.abs(q[:, 2] - .13) - .13, -sign * p[:, 0]), .01))
    return d


def rings(p):
    d = np.full(len(p), 9., F)
    for sign in (1, -1):
        d = np.minimum(d, ring(p, (sign * BELT, FRONT - .012, RING_Z), (0, 1, .10), RING_BIG, RING_THIN))
        d = np.minimum(d, ring(p, (sign * (HIP + .035), -.02, EYE_Z - .10), (.9 * sign, .35, .35), .098, .026))        # quelli di lato, per appenderci le cose
    return d - .003 * noise(p, .04, 3)


def rings_paint(p, n, edge, deep):
    return iron_color(p, edge, deep)


def pocket_shape(p, half, at, face, depth=.12):
    """Tasca gonfia appoggiata al sacco: `face` = coordinata lungo la superficie."""
    q = np.stack([face - at[0], np.zeros(len(p), F), p[:, 2] - at[1]], 1)
    plan = np.abs(q[:, [0, 2]]) - (V(*half) - .07)
    outline = np.linalg.norm(np.maximum(plan, 0), axis=1) + np.minimum(plan.max(axis=1), 0) - .07
    puff = depth * np.sqrt(np.clip(-outline / .12, 0, 1))
    return both(np.maximum(bulk(p) - .03 - puff, -bulk(p) - .05) * .7, outline, .03)


def pockets(p):
    x, y = p[:, 0], p[:, 1]
    front = np.maximum(pocket_shape(p, (.215, .20), (0, .43), x, .10), y + .1)
    sides = [np.maximum(pocket_shape(p, (.20, .27), (-.02, .50), y, .13), .25 - s * x) for s in (1, -1)]
    return np.minimum(front, np.minimum(*sides)) - .006 * (fbm(p, .08, 19, 3) - .5)


def pockets_paint(p, n, edge, deep):
    return hide_color(p, edge, deep, 13)


def lids(p):
    x, y, z = p[:, 0], p[:, 1], p[:, 2]
    front = both(pockets(p) - .024, .44 + .06 * (np.abs(x) / .22) ** 2 - z, .015)
    front = np.maximum(front, np.maximum(y + .1, np.abs(x) - .25))
    lid = both(pockets(p) - .024, .62 - .05 * np.cos((y + .02) * 8) - z, .015)
    lid = np.maximum(lid, np.maximum(.40 - np.abs(x), np.abs(y + .02) - .24))
    return np.minimum(front, lid) - .005 * (fbm(p, .08, 23, 3) - .5)


def lids_paint(p, n, edge, deep):
    return hide_color(p, edge, deep, 17) * .85


def toggles(p):
    """Chiusure delle tasche: ossicini legati."""
    d = limb(p, (-.055, POCKET - .012, .475), (.055, POCKET - .012, .475), .020, .020)
    d = join(d, limb(p, (-.07, POCKET - .012, .475), (-.05, POCKET - .012, .475), .027, .022), .01)
    d = join(d, limb(p, (.05, POCKET - .012, .475), (.07, POCKET - .012, .475), .022, .027), .01)
    for s in (1, -1):
        d = np.minimum(d, limb(p, (s * (SIDE + .012), -.075, .60), (s * (SIDE + .012), .035, .60), .024, .024))
    return d


def toggles_paint(p, n, edge, deep):
    c = mix(flat(lin(222, 204, 168), p), flat(lin(170, 142, 98), p), noise(p, .05, 4))
    tie = smooth(.018, .012, np.abs(p[:, 0])) * (np.abs(p[:, 0]) < .2)
    return mix(mix(c, flat(HIDE_DARK, p), tie), flat(lin(74, 52, 34), p), deep * .7)


ROLL = (-.02, 1.505, .195, .72)                                                                    # y, z, raggio, mezza lunghezza


def roll(p, fine=True):
    x = p[:, 0]
    y, z = p[:, 1] - ROLL[0], p[:, 2] - ROLL[1] + .035 * np.cos(x * 2.2) - .02
    r = np.hypot(y, z * 1.06)
    a = np.arctan2(z, y)
    pinch = .022 * sum(np.exp(-((x - s * BELT) / .07) ** 2) for s in (1, -1))
    d = r - ROLL[2] + pinch - .012 * (noise(p, .3, 6) - .5)
    ends = np.abs(x) - ROLL[3] - .025 * np.sin(a + 1)
    turns = (r / .052 - a / (2 * np.pi)) % 1                                                      # le spire della coperta nelle teste
    ends = ends + .045 * smooth(.30, .10, np.minimum(turns, 1 - turns)) * smooth(ROLL[2], ROLL[2] - .03, r)
    d = both(d, ends, .02)
    step = np.where((a > 1.9) & (a < 2.4), .012 * (a - 1.9) / .5, 0)                                 # il lembo
    d = d - step
    if fine:
        d = d - .006 * weave(x, a * ROLL[2], .034)
    return d


def roll_paint(p, n, edge, deep):
    x = p[:, 0]
    a = np.arctan2(p[:, 2] - ROLL[1], p[:, 1] - ROLL[0])
    c = cloth_color(p, x, a * ROLL[2], .034, edge * .5, deep, 3) * V(.60, .66, .78)                      # grigia, lana di pecora scura
    return c


def lashes(p):
    """Le due cinghie che tengono la coperta: un giro intero, giù fino alla patta."""
    x = p[:, 0]
    side = np.abs(np.abs(x) - BELT) - .045
    d = both(np.abs(roll(p, False) - .010) - .016, side, .012)
    return d


def buckles(p):
    d = np.full(len(p), 9., F)
    for s in (1, -1):
        q = p - V(s * BELT, ROLL[0] - ROLL[2] * .80, ROLL[1] + ROLL[2] * .52)
        q = q @ np.asarray(turn((1, 0, 0), -33), F)
        frame = box(q, (0, 0, 0), (.072, .018, .058), .014)
        frame = cut(frame, box(q, (0, 0, 0), (.044, .06, .032), .01), .008)
        d = np.minimum(d, join(frame, limb(q, (0, -.012, -.05), (0, -.018, .05), .010, .008), .005))
    return d


def straps(p):
    """Spallacci dietro: spuntano di lato."""
    d = np.full(len(p), 9., F)
    for s in (1, -1):
        q = p - V(s * .40, .30, .72)
        bend = np.hypot(q[:, 1] / .34, q[:, 2] / .52)
        band = both(np.abs(bend - 1) * .36 - .028, np.abs(q[:, 0] - s * .05 * q[:, 1]) - .075, .015)
        d = np.minimum(d, np.maximum(band, -q[:, 1]))
    return d


def reach(f, x, z, y0=-1.0):
    """Quanto sta avanti la superficie in quel punto."""
    ys = np.linspace(y0, 0, 1000)
    p = np.stack([np.full(1000, x), ys, np.full(1000, z)], 1).astype(F)
    return float(ys[np.argmax(f(p) < 0)])


def reach_side(f, y, z):
    xs = np.linspace(-1, 0, 1000)
    p = np.stack([xs, np.full(1000, y), np.full(1000, z)], 1).astype(F)
    return float(xs[np.argmax(f(p) < 0)])


FRONT = reach(lambda p: np.minimum(bulk(p), flap(p)), BELT, RING_Z) - .035
POCKET = reach(lids, 0, .475)
SIDE = -reach_side(lids, -.02, .60)

EYE_Z = 1.00
HIP = -reach_side(bulk, -.02, EYE_Z)

BACKPACK = [
    (sack, sack_paint, .92, (-.80, -.62, -.05), (.80, .60, 1.45)),
    (base, base_paint, .62, (-.85, -.65, -.06), (.85, .62, .42)),
    (flap, flap_paint, .58, (-.85, -.65, .70), (.85, .62, 1.50)),
    (pockets, pockets_paint, .60, (-.98, -.70, .10), (.98, .40, .85)),
    (lids, lids_paint, .58, (-1.0, -.72, .38), (1.0, .42, .88)),
    (belts, belts_paint, .60, (-.48, -.72, .08), (.48, .05, 1.48)),
    (tabs, belts_paint, .60, (-.90, -.16, .88), (.90, .12, 1.32)),
    (rings, rings_paint, (.42, .75), (-.90, -.80, .50), (.90, .25, 1.10)),
    (toggles, toggles_paint, .55, (-1.05, -.80, .40), (1.05, .15, .70)),
    (roll, roll_paint, .95, (-.80, -.26, 1.24), (.80, .24, 1.76)),
    (lashes, belts_paint, .60, (-.42, -.28, 1.22), (.42, .26, 1.78)),
    (buckles, rings_paint, (.40, .75), (-.45, -.32, 1.46), (.45, -.02, 1.76)),
    (straps, belts_paint, .60, (-.60, .20, .10), (.60, .72, 1.32)),
]


# --- zaino comune -------------------------------------------------------------------------------------------------------------------------
# sacco di canapa stretto in cima da una corda, fondo di cuoio cucito a mano, una toppa: più piccolo e più povero del raro. Stessi assi.

HEMP, HEMP_DARK = lin(172, 136, 98), lin(118, 88, 62)
CORD, CORD_DARK = lin(196, 166, 116), lin(112, 84, 52)
LACE = lin(206, 178, 132)
NECK, MOUTH = .93, 1.17


def bag_profile(z):
    """Mezza larghezza e mezza profondità a quell'altezza, e di quanto il collo pende verso la schiena."""
    belly = 1 + .07 * np.sin(np.pi * np.clip(z / .75, 0, 1)) - .10 * smooth(.15, 0, z)
    shut = smooth(.52, NECK - .02, z)
    flare = smooth(NECK + .01, MOUTH, z)
    return (.45 * belly * (1 - shut) + .155 * shut + .115 * flare, .31 * belly * (1 - shut) + .135 * shut + .085 * flare, .11 * shut)


def hemp_bulk(p, fine=True):
    z = p[:, 2]
    a, b, back = bag_profile(z)
    x, y = p[:, 0] + .02 * np.sin(z * 5), p[:, 1] - back
    angle = np.arctan2(y / b, x / a)
    gather = smooth(.50, .88, z)                                                                  # le grinze: poche in basso, fitte al collo e in cima
    folds = np.sin(angle * 9 + 1.5 * noise(p, .5, 3)) * (.020 * gather * (1 - .35 * smooth(NECK + .02, NECK + .10, z))) + np.sin(angle * 6 + 1) * .032 * smooth(NECK + .03, MOUTH, z)
    round_ = 2.0 + 1.1 * smooth(.75, .35, z)                                                        # squadrato in basso, tondo al collo
    r = (np.abs(x / a) ** round_ + np.abs(y / b) ** round_) ** (1 / round_)
    d = (r - 1) * np.minimum(a, b) * .85 - folds
    d = both(d, -z, .13)
    if fine:
        d = d - .022 * (fbm(p, .30, 5, 2) - .5)
    return d


def hemp(p):
    z = p[:, 2]
    rim = MOUTH + .022 * np.sin(p[:, 0] * 17 + 2) + .016 * np.sin(p[:, 1] * 21)
    d = both(hemp_bulk(p), z - rim, .02)
    a, b, back = bag_profile(z)
    hole = (np.hypot(p[:, 0] / a, (p[:, 1] - back) / b) - .72) * .12
    d = cut(d, np.maximum(hole, NECK + .05 - z), .02)                                               # la bocca, aperta sopra la corda
    u = p[:, 0] + p[:, 1]
    return d - .0022 * np.maximum(np.cos(2 * np.pi * u / .030), np.cos(2 * np.pi * z / .030))


def hemp_paint(p, n, edge, deep):
    u, z = p[:, 0] + p[:, 1], p[:, 2]
    deep = np.clip((.03 - hemp_bulk(p + n * .03)) / .03 * 1.6, 0, 1) * smooth(.5, .8, z)                  # solo fra le grinze: la trama qui faceva macchie nere
    edge = edge * .5
    c = mix(flat(HEMP, p), flat(HEMP_DARK, p), smooth(.38, .72, fbm(p, .32, 6)) * .7)
    over = .5 + .5 * np.cos(2 * np.pi * u / .030) * np.cos(2 * np.pi * z / .030)
    c = c * (.66 + .34 * over + .22 * (noise(p, .022, 4) - .5))[:, None]
    c = mix(c, flat(lin(196, 172, 134), p), edge * .45)
    c = mix(c, flat(HEMP_DARK, p), smooth(.45, .18, z) * .35)                                        # sporco verso il fondo
    a, b, back = bag_profile(z)
    inside = smooth(.92, .78, np.hypot(p[:, 0] / a, (p[:, 1] - back) / b)) * smooth(NECK + .02, NECK + .06, z)
    return mix(c, flat(lin(40, 30, 22), p), np.maximum(deep * .8, inside * .75))


def sole_line(p):
    x, y, z = p[:, 0], p[:, 1], p[:, 2]
    return z - .215 - .035 * np.sin(x * 6.0 + 1.2) - .02 * np.sin(y * 9)


def laces(along, across, pace=.105, half=.050):
    """Punti incrociati, grossi: × a cavallo di un orlo."""
    t = (along / pace) % 1 - .5
    v = across / half
    near = np.minimum(np.abs(t * 2.1 - v * .62), np.abs(t * 2.1 + v * .62))
    return smooth(.26, .15, near) * smooth(1.05, .9, np.abs(v))


def sole(p):
    d = both(hemp_bulk(p, False) - .024, sole_line(p), .02)
    return d - .008 * (fbm(p, .10, 8, 3) - .5) - .005 * laces(p[:, 0] + p[:, 1], sole_line(p) + .02)


def sole_paint(p, n, edge, deep):
    c = hide_color(p, edge, deep, 2) * .95
    return mix(c, flat(LACE, p), laces(p[:, 0] + p[:, 1], sole_line(p) + .02) * .95)


PATCH = (.17, .53, 9)


def patch_at(p):
    a = np.radians(PATCH[2])
    x, z = p[:, 0] - PATCH[0], p[:, 2] - PATCH[1]
    return x * np.cos(a) + z * np.sin(a), z * np.cos(a) - x * np.sin(a)


def patch(p):
    """Toppa di cuoio davanti, storta, cucita a punti lunghi."""
    u, v = patch_at(p)
    out = np.maximum(np.abs(u) - .125 - .010 * np.sin(v * 25), np.abs(v) - .115 - .010 * np.sin(u * 30))
    d = both(hemp_bulk(p) - .022, out, .015)
    return np.maximum(d, p[:, 1]) - .006 * (fbm(p, .08, 14, 3) - .5)


def patch_paint(p, n, edge, deep):
    u, v = patch_at(p)
    c = hide_color(p, edge, deep, 9) * 1.15
    rim = np.maximum(np.abs(u) - .125, np.abs(v) - .115)
    along = np.where(np.abs(u) > np.abs(v), v, u)
    return mix(c, flat(LACE, p), dashes(rim + .026, along, .011, .055) * .95)


COIL = .036


def cord_twist(p, angle):
    return np.cos(angle * 13 + p[:, 2] * 95)


def cord(p):
    """Tre giri di corda al collo, il nodo davanti e i due capi che pendono."""
    d = np.full(len(p), 9., F)
    for k in range(3):
        z = NECK - .062 + k * .062
        a, b, back = bag_profile(np.full(1, z, F))
        y = p[:, 1] - back[0]
        angle = np.arctan2(y / b[0], p[:, 0] / a[0])
        flat_d = (np.hypot(p[:, 0] / a[0], y / b[0]) - 1) * min(a[0], b[0]) - .020
        one = np.hypot(flat_d, p[:, 2] - z - .012 * np.sin(angle + k * 2)) - COIL
        d = np.minimum(d, one - .005 * cord_twist(p, angle))
    knot = join(ball_at(p, (.030, KNOT_Y - .015, NECK - .01), .058), ball_at(p, (-.035, KNOT_Y - .010, NECK - .035), .050), .03)
    d = join(d, knot, .012)
    for path in ENDS:
        for i in range(len(path) - 1):
            d = join(d, limb(p, path[i], path[i + 1], .027, .027), .008)
        d = join(d, ball_at(p, path[-1], .040), .010)                                               # il nodo in fondo
        tip = np.array(path[-1])
        d = join(d, limb(p, tip, tip + (0, -.008, -.085), .022, .036), .008)                          # sfilacciato
    return d - .004 * np.cos((p[:, 2] * .8 + p[:, 0]) * 130)


def ball_at(p, c, r):
    return np.linalg.norm(p - V(*c), axis=1) - r


def cord_paint(p, n, edge, deep):
    c = mix(flat(CORD, p), flat(CORD_DARK, p), smooth(.35, .8, noise(p, .035, 7)) * .55)
    c = c * (.80 + .28 * np.cos((p[:, 2] * .8 + p[:, 0]) * 130))[:, None]
    return mix(c, flat(lin(58, 40, 25), p), deep * .8)


SLING = [(.10, .20, .93), (.17, .28, .88), (.24, .34, .80), (.30, .375, .70), (.33, .39, .58), (.345, .39, .46), (.35, .375, .35), (.35, .35, .24), (.34, .31, .14)]      # dal collo al fondo


def slings(p):
    """Spallacci dietro, solo nell'icona: due strisce morbide dalla corda al fondo di cuoio."""
    d = np.full(len(p), 9., F)
    for s in (1, -1):
        for a, b in zip(SLING, SLING[1:]):
            a, b = V(a[0] * s, *a[1:]), V(b[0] * s, *b[1:])
            way = (b - a) / np.linalg.norm(b - a)
            wide = np.cross(way, V(s * .5, 1, .3))
            wide = wide / np.linalg.norm(wide)
            q = p - a
            q = q - np.clip(q @ way, 0, np.linalg.norm(b - a))[:, None] * way
            across = q @ wide
            d = join(d, np.hypot(np.maximum(np.abs(across) - .050, 0), np.linalg.norm(q - across[:, None] * wide, axis=1)) - .017, .012)
    return d


def slings_paint(p, n, edge, deep):
    return hide_color(p, edge, deep, 8) * .85


KNOT_Y = reach(lambda p: hemp_bulk(p, False) - .05, 0, NECK)
ENDS = []
for _s, _x, _long in ((1, .05, .40), (-1, -.055, .29)):
    _path = [(_x * .6, KNOT_Y - .03, NECK - .03)]
    for _i in range(1, 6):
        _z = NECK - .03 - _long * _i / 5
        _at = _x * (.6 + .32 * _i) + .012 * np.sin(_i * 1.7)
        _path.append((_at, min(reach(lambda p: hemp_bulk(p, False), _at, _z) - .030, KNOT_Y - .03), _z))
    ENDS.append(_path)

SATCHEL = [
    (hemp, hemp_paint, .95, (-.66, -.52, -.05), (.66, .52, 1.30)),
    (sole, sole_paint, .62, (-.70, -.55, -.07), (.70, .55, .36)),
    (patch, patch_paint, .60, (-.02, -.56, .36), (.36, .0, .70)),
    (cord, cord_paint, .90, (-.32, -.58, .40), (.32, .40, 1.10)),
    (slings, slings_paint, .60, (-.55, .10, .0), (.55, .62, 1.05)),
]


# --- tessuto spesso ------------------------------------------------------------------------------------------------------------------------
# una coperta di lana pesante piegata a fisarmonica (le pieghe corrono lungo Y), orlo cucito a mano

LAYER, LAYERS = .205, 3
HALF_X, HALF_Y = .74, .62
WOOL, WOOL_DARK, WOOL_LIGHT = lin(176, 156, 126), lin(120, 99, 74), lin(216, 200, 172)
YARN = lin(92, 58, 38)


def loose(p):
    """La lana non sta piatta: i fogli cedono verso i bordi e ondeggiano, di più in alto."""
    x, y, z = p[:, 0], p[:, 1], p[:, 2]
    lift = np.clip(z / (LAYER * LAYERS), 0, 1.3)
    sag = .085 * (np.abs(x / HALF_X) ** 3 + np.abs(y / HALF_Y) ** 3) * lift
    wave = (.030 * np.sin(x * 4.1 + y * 1.7) + .024 * np.sin(y * 5.3 - x * 2 + 1)) * lift
    q = p.copy()
    q[:, 2] = z + sag + wave
    q[:, 0] = x + .022 * np.sin(y * 4.5 + z * 9)
    q[:, 1] = y + .020 * np.sin(x * 5 + z * 13)
    return q


def sheet(p):
    """Per ogni punto: distanza dal foglio di mezzo, coordinate (u, v) sulla stoffa, distanza dall'orlo (negativa = fuori)."""
    q = loose(p)
    x, y, z = q[:, 0], q[:, 1], q[:, 2]
    best, u, v, hem = np.full(len(p), 9., F), np.zeros(len(p), F), y.copy(), np.zeros(len(p), F)

    def take(d, a, b, e):
        nonlocal best, u, v, hem
        near = d < best
        best, u, v, hem = np.where(near, d, best), np.where(near, a, u), np.where(near, b, v), np.where(near, e, hem)

    lefts, rights, deep = (-HALF_X, -HALF_X, -HALF_X + .06), (HALF_X - .03, HALF_X - .03, HALF_X), (.0, .025, .045)
    for i in range(LAYERS):
        high, last = LAYER * (i + .5), i == LAYERS - 1
        d = np.hypot(x - np.clip(x, lefts[i], rights[i]), z - high)
        side = HALF_Y - deep[i] - np.abs(y)
        if last:
            side = np.minimum(side, rights[i] + LAYER * .4 - x)
        take(d, x + i * 3.1, y, side)
        if not last:                                                                               # il dorso della piega: prima a destra, poi a sinistra
            end, way = (rights[i], 1) if i % 2 == 0 else (lefts[i + 1], -1)
            r = np.hypot(x - end, z - LAYER * (i + 1))
            take(np.where((x - end) * way > 0, np.abs(r - LAYER / 2), 9.), end + i * 3.1 + np.arctan2(z - LAYER * (i + 1), np.abs(x - end) + 1e-6) * LAYER / 2, y, side)
    return best, u, v, hem


def stitches(u, v, hem):
    """Orlo cucito a mano: un punto ogni tanto, dal bordo verso l'interno."""
    along = np.where(np.abs(np.abs(v) - HALF_Y) < .13, u, v)
    tick = np.abs((along / .165) % 1 - .5) * .165
    return smooth(.017, .011, tick) * smooth(.112, .100, hem) * smooth(-.02, .0, hem)


def cloth(p, fine=True):
    mid, u, v, hem = sheet(p)
    d = both(mid - LAYER * .44, -hem, .075)
    d = d - .020 * (fbm(p, .28, 7, 2) - .5)
    if fine:
        flat_part = smooth(.0, .06, hem)
        d = d - .009 * weave(v, u, .052) * flat_part - .012 * (noise(p, .020, 5) - .5) - .008 * (noise(p, .045, 9) - .5)
        d = d + .012 * smooth(.034, .0, np.abs(hem - .125)) - .008 * stitches(u, v, hem)                                                          # il filo tira la lana
    return d


def cloth_paint(p, n, edge, deep):
    _, u, v, hem = sheet(p)
    c = mix(flat(WOOL, p), flat(WOOL_DARK, p), smooth(.40, .75, fbm(p, .30, 3)) * .45)
    c = mix(c, flat(WOOL_LIGHT, p), smooth(.55, .80, noise(p, .022, 12)) * .45)                       # lana mista: peli chiari e scuri
    c = mix(c, flat(WOOL_DARK, p), smooth(.62, .85, noise(p, .018, 21)) * .5)
    c = c * (1 - .42 * (1 - weave(v, u, .052)) * smooth(.0, .06, hem))[:, None]
    c = mix(c, flat(WOOL_LIGHT, p), edge * .35)
    c = mix(c, flat(YARN, p), stitches(u, v, hem) * .95)
    return mix(c, flat(lin(48, 36, 27), p), deep * .8)


CLOTH = [(cloth, cloth_paint, .97, (-1.0, -.80, -.16), (1.0, .80, .80))]


# --- anelli di ferro ------------------------------------------------------------------------------------------------------------------------
# due anelli da fucina, ognuno nella sua coppiglia: l'occhiello che gira attorno all'anello e due gambe a punta

def set_of(at, matrix, seed):
    m = np.asarray(matrix, F)

    def local(p):
        return (p - V(*at)) @ m

    def hoop(p):
        q = local(p)
        d = ring(q, (0, 0, 0), (0, 1, 0), .35, .074)
        return d - .010 * (fbm(p, .16, seed, 2) - .5)                                                 # ferro battuto, non tornito

    def pin(p):
        q = local(p) - V(0, 0, -.35)
        q = q @ np.asarray(turn((0, 0, 1), 8), F)
        flatten = V(1.0, 1.35, 1.0)
        eye = ring(q, (0, 0, -.03), (1, 0, 0), .145, .054)
        legs = [limb(q * flatten, (0, s * .050 * 1.35, -.14), (0, s * .036 * 1.35, -.60), .060, .046) for s in (1, -1)]
        tips = [limb(q * flatten, (0, s * .036 * 1.35, -.60), (0, s * .012, -.80), .046, .008) for s in (1, -1)]
        d = join(eye, join(np.minimum(*legs), np.minimum(*tips), .01), .03)
        collar = both(np.hypot(q[:, 0], q[:, 1]) - .135, np.abs(q[:, 2] + .22) - .045, .015)
        return join(d, collar, .008) - .008 * (fbm(p, .06, seed + 4, 2) - .5)
    return hoop, pin


SETS = [set_of((-.42, .16, .40), turn((0, 1, 0), -44) @ turn((0, 0, 1), 24), 3), set_of((.42, -.16, .36), turn((0, 1, 0), 44) @ turn((0, 0, 1), -24), 8)]
RINGS = [(f, rings_paint, (.40, .80), (-1.3, -.75, -.75), (1.3, .75, 1.05)) for one in SETS for f in one]


MODELS = {
    "bag_backpack_base": (lambda: turn((0, 0, 1), -32), SATCHEL),
    "bag_backpack_travel": (lambda: turn((0, 0, 1), -32), BACKPACK),
    "res_cloth_thick": (lambda: turn((0, 0, 1), -38), CLOTH),
    "res_ring_iron": (lambda: np.eye(3), RINGS),
}


if __name__ == "__main__":
    run(MODELS)
