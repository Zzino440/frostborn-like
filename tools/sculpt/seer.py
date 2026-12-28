"""Vestiti del mago, non comune («del veggente», id `seer`), sulla base `gown.py`: cinque capi, un atlante ciascuno.
Tutto in un comando, dalla forma ai candidati nel viewer: `bash tools/wear_3dbuilds/outfit.sh seer`.
L'idea viene dalla veggente della saga di Erik il Rosso: veste azzurra, cappuccio foderato di pelle chiara, perle di vetro, cintura con la borsa dei
talismani. Assi e unità di gown.py; `D` = quanto rilievo fine c'è (0 nella mesh, 1 nella texture)."""
import numpy as np
from scipy.spatial import cKDTree

import gown
from gown import (RUNES, T, angle, back_of, cloth, fabric, face_on, folds, fuzz, groove, half, herring, leather, plait, ribs, sewn, spot, stave, strokes, tablet, thread, tube, weave, wool)
from paint import flat, mix, rgb
from sdf import F, V, ball, both, box, cells, egg, fbm, join, limb, noise, ring, slope, smooth

ALSO = (gown,)
SHADE = .32                                                            # quanto resta di luce in fondo alle pieghe: con meno, in gioco, sull'abbottonatura restava una tacca nera
D = 1.0

WOAD, WOAD_DARK = rgb(84, 93, 90), rgb(58, 66, 67)                      # lana tinta col guado: qui quasi grigia, perché la luce del gioco la porta verso il blu
NIGHT, NIGHT_DARK = rgb(57, 57, 61), rgb(41, 41, 46)                    # mantellina
OCHRE, OCHRE_DARK = rgb(160, 118, 64), rgb(102, 68, 40)
UMBER = rgb(62, 38, 28)
CREAM, PALE, PALE_DARK = rgb(214, 200, 166), rgb(184, 168, 136), rgb(138, 120, 94)
MADDER = rgb(108, 50, 38)


def band(c, along, across, wide):
    return tablet(c, along, across, wide, OCHRE, UMBER, CREAM)


# --- MANTELLINA a punte ---------------------------------------------------------------------------------------------------------------------

def cape_way(p):
    """Quanto si è lontani dal collo (1 = orlo) e in che direzione (0 = giù dritto, 90° = lungo la spalla)."""
    x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]
    drop = np.maximum(1.535 - z, 0)
    return np.hypot(x / .345, drop / (.222 + .040 * smooth(-.06, .02, y))), np.arctan2(x, drop * 1.15)


def cape_rim(p):
    """Distanza dall'orlo a punte, in frazioni della mantellina. Le punte sono foglie lunghe, come le penne del mantello di Freyja."""
    s, a = cape_way(p)
    n = a / (np.pi / 2) * 5.0 + .5
    u = np.abs((n % 1.0) - .5) * 2
    return 1.0 - (.250 + .03 * np.sin(n * 2.6)) * (.60 * u + .40 * u ** 3) - s


def cape_front(p):
    """Quanto si è lontani dall'apertura sotto la spilla (negativo dentro l'apertura)."""
    return np.where((p[:, 1] < -.03) & (p[:, 2] < 1.47), (np.abs(p[:, 0]) - (1.462 - p[:, 2]) * .52) * .89, 9.0)


def _cape_line(y):
    """L'orlo a punte visto di fronte (x, z), davanti (`y` < 0) o dietro."""
    a = np.linspace(0, np.pi / 2, 4000)
    way = np.stack([np.sin(a), np.full_like(a, y), 1.535 - np.cos(a) / 1.15], 1).astype(F)                        # a distanza 1 dal collo in ogni direzione
    one, _ = cape_way(way)
    k = (cape_rim(way) + one) / one                                                                               # cape_rim = orlo - s
    return cKDTree(np.stack([way[:, 0] * k, 1.535 - (1.535 - way[:, 2]) * k], 1))


def cape_far(p):
    """Metri dall'orlo più vicino: il bordo tessuto è largo uguale sulle punte e nelle valli."""
    q = np.stack([np.abs(p[:, 0]), np.minimum(p[:, 2], 1.535)], 1)
    back = p[:, 1] > -.02
    far = np.where(back, CAPE_LINES[1].query(q)[0], CAPE_LINES[0].query(q)[0]).astype(F)
    return np.minimum(np.where(cape_rim(p) > 0, far, -far), cape_front(p))


CAPE_LINES = [_cape_line(-.1), _cape_line(.1)]


def cape_core(p):
    """Le spalle con la stoffa sopra: qui si appoggiano mantellina e base del cappuccio."""
    q = np.stack([np.abs(p[:, 0]), p[:, 1], p[:, 2]], 1)
    return join(tube(p, "COAT", .019), tube(q, "SLEEVE", .027, axis=0) + .5 * np.maximum(.12 - q[:, 0], 0), .06)


def cape_outer(p):
    s, a = cape_way(p)
    y = p[:, 1]
    d = cape_core(p) - folds(a * 2.0 + np.where(y < 0, 0, 2.0), 7, 11) * .008 * smooth(.35, .95, s) - fuzz(p)
    if not gown.D:
        return d
    far = cape_far(p)
    return d - smooth(.0135, .0115, far) * .0030 - .0012 * smooth(.0022, .0010, np.abs(far - .0205)) - .0012 * smooth(.0042, .0026, back_sign(p))


def back_sign(p):
    """Il segno ricamato sulla schiena."""
    return np.where(p[:, 1] > .02, stave(p[:, 0], p[:, 2] - 1.409, .054), 9.0)


def cape_edge(p):
    neck = egg(p, (0, -.045, 1.62), (.092, .094, .078))
    return np.maximum.reduce([-cape_rim(p) * .22, -neck, p[:, 2] - 1.60, -cape_front(p)])


def cape_paint(p, edge, deep, up):
    n = len(p)
    far = cape_far(p)
    c = wool(p, NIGHT, NIGHT_DARK, .08)
    c = mix(c, flat(OCHRE, n), smooth(.0132, .0120, far))
    c = mix(c, flat(OCHRE_DARK, n), smooth(.0016, .0008, np.abs(far - .0125)))
    c = mix(c, flat(CREAM, n), smooth(.0018, .0010, np.abs(far - .0205)) * .85)
    c = mix(c, flat(CREAM * .96, n), smooth(.0032, .0020, back_sign(p)) * .95)
    return fabric(c, edge, deep, p)


# --- VESTE incrociata ------------------------------------------------------------------------------------------------------------------------
GLASS = np.stack([rgb(176, 112, 48), rgb(70, 92, 108), rgb(190, 176, 146), rgb(122, 58, 42), rgb(92, 104, 84)])


def wrap_line(z):
    """Dove passa l'orlo del davanti sinistro, che chiude sopra il destro."""
    return np.interp(z, [1.06, 1.16, 1.30, 1.42, 1.52, 1.58], [-.098, -.085, -.048, .006, .052, .078]).astype(F)


def _strands():
    """Due fili di perle sul petto: la linea di ognuno, un punto al millimetro (mezza larghezza, quota dei capi, quanto scende)."""
    lines, runs, which = [], [], []
    for k, (wide, top, sag) in enumerate(((.122, 1.372, .112), (.132, 1.380, .158))):
        x = np.linspace(-wide, wide, 500)
        z = top - sag * (1 - (x / wide) ** 2)
        _, cb, w, d = T["COAT"](z)
        off = .0205 - .012 * smooth(1.335, 1.365, z)                                             # i capi passano sotto la mantellina
        line = np.stack([x, cb - (d / 2 + off) * np.sqrt(1 - (x / (w / 2 + off)) ** 2), z], 1)
        run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))])
        at = np.arange(0, run[-1], .001)
        lines.append(np.stack([np.interp(at, run, line[:, i]) for i in range(3)], 1))
        runs.append(at)
        which.append(np.full(len(at), k))
    return cKDTree(np.concatenate(lines)), np.concatenate(runs).astype(F), np.concatenate(which)


BEADS, BEAD_RUN, BEAD_ROW = _strands()


def beads_at(p):
    """Distanza dalla perla più vicina, quale vetro."""
    far, i = BEADS.query(p)
    n = np.round(BEAD_RUN[i] / .0165).astype(int)
    size = np.where(n % 4 == 2, .0100, .0080)
    return np.minimum(np.hypot(far, BEAD_RUN[i] - n * .0165) - size, far - .0018), (n * 7 + BEAD_ROW[i] * 3) % 5, far


def beads(p):
    d, _, far = beads_at(p)
    return d if gown.D else far - .0070


def beads_paint(p, edge, deep, up):
    d, glass, far = beads_at(p)
    n = len(p)
    c = GLASS[glass] * (.80 + .45 * noise(p, .006, 3))[:, None]
    line = smooth(.0045, .0030, far)
    return mix(mix(c, c * .25, np.clip(deep * 1.1, 0, .8)), flat(UMBER * .7, n), line), np.where(line > .5, .9, .24), np.zeros(n), 0


def robe_outer(p):
    x, y, z = p.T
    a, r = angle(p, "COAT")
    pull = .0035 * folds(a + z * 9, 9, 3) * smooth(1.30, 1.18, z)                           # la stoffa stretta in vita
    drape = .004 * folds(z * 22 + np.abs(x) * 7, 1, 5) * smooth(1.18, 1.26, z) * smooth(.02, .09, np.abs(x))
    w = x - wrap_line(z)
    front = y < -.02
    # il lembo sopra è più spesso solo davanti: finiva di netto sotto il braccio, e quel gradino in gioco era una macchia nera a braccio alzato
    over = smooth(-.004, .004, w) * .006 * smooth(-.035, -.105, y) + np.where(front, smooth(.0225, .0205, np.abs(w - .022)) * (.0030 + ribs(z)), 0)
    tucked = .010 * smooth(1.112, 1.092, z) * smooth(-.06, -.01, y)                          # dietro il corpino scende dentro la gonna: chinandosi il cinturone si alza, e lì si vedeva il vuoto
    return tube(p, "COAT", .009, bump=pull + drape + over - tucked + fuzz(p) - groove(np.where(front, 9.0, x)))


def robe_edge(p):
    x, y, z = p.T
    q = np.stack([np.abs(x), y, z], 1)
    arm = np.where(q[:, 0] > .172, -tube(q, "SLEEVE", -.012, axis=0) - .024 * smooth(-.03, .03, y), -1.0)      # il giro della manica: lì sotto c'è già la manica; dietro entra di più, col braccio in avanti la schiena si apre
    hid = (cape_rim(p) - .26) * .22                                                        # sotto la mantellina non si vede mai
    hid = np.where(y < 0, np.minimum(hid, np.abs(x) - (1.462 - z) * .52 - .034), hid)
    return np.maximum.reduce([z - 1.50, 1.085 - .050 * smooth(-.06, -.01, y) - z, arm, hid])


def robe_paint(p, edge, deep, up):
    x, y, z = p.T
    n = len(p)
    c = wool(p, WOAD, WOAD_DARK)
    w = x - wrap_line(z) - .022
    c = np.where(((y < -.02) & (np.abs(w) < .0215))[:, None], band(c, z * 1.15, w, .042), c)
    return fabric(c, edge * .8, np.minimum(deep, .30), p)


def shirt(p):
    """Il collo di lino: si vede nello scollo e quando il cappuccio non c'è."""
    x, y, z = p.T
    d = tube(p, "COAT", .003 + .010 * smooth(1.50, 1.57, z), bump=weave(p, .0026, .0005) + gown.D * .0012 * np.sin(np.arctan2(x, -y - .03) * 34) * smooth(1.52, 1.56, z))
    low = np.where(y < -.02, 1.40 + np.maximum(np.abs(x) - .045, 0) * 1.5, 1.50)
    return np.maximum.reduce([d, -d - .008, np.minimum(low, 1.50) - z, z - 1.592])


# --- GONNA lunga, aperta davanti e dietro -------------------------------------------------------------------------------------------------------
HEM = .335
SEAMS = (1.02, 2.10)                                                     # cuciture dei teli: angolo dal davanti


def gap(z):
    """Mezza larghezza dell'apertura davanti."""
    return np.interp(z, [.30, .60, .85, 1.02, 1.10], [.185, .145, .098, .058, .046]).astype(F)


def hem_line(p):
    """L'orlo: dietro un po' più lungo, mai dritto."""
    return HEM + .020 * np.cos(np.arctan2(p[:, 0], -p[:, 1])) + .008 * noise(p * V(1, 1, 0), .11, 4)


def skirt_lines(p):
    """Riga dell'orlo, riga dell'apertura davanti, cucitura più vicina, e quanto si è avanti lungo la gonna."""
    x, y, z = p.T
    a, r = angle(p, "ROBE")
    seam = np.where(np.abs(a) < 1.56, np.abs(a) - SEAMS[0], np.abs(a) - SEAMS[1]) * r
    return z - hem_line(p), np.where(y < -.03, np.abs(x) - gap(z), 9.0), seam, np.abs(a) * r


def skirt_outer(p):
    z = p[:, 2]
    a, r = angle(p, "ROBE")
    low = smooth(1.08, .45, z)
    f = folds(a, 11, 2) * (.003 + .021 * low) + folds(a, 23, 9) * .004 * low + folds(a, 52, 6) * .0035 * smooth(.97, 1.06, z)     # raccolta sotto la cintura
    up, side, seam, along = skirt_lines(p)
    trim = np.maximum(smooth(.049, .046, up), smooth(.043, .040, side)) * .0030
    fine = ribs(np.where(side < .043, z, along)) * (trim > .0015) - groove(seam) + gown.D * .0011 * np.maximum(herring(seam, z), herring(up - .062, along))
    room = .007 * smooth(.0, .08, p[:, 1]) * smooth(1.01, .92, z) * smooth(.50, .60, z)                              # dietro un po' più larga: accucciandosi il sedere e la coscia la bucavano
    return tube(p, "ROBE", .002, bump=f - .010 * low + trim + room + fuzz(p) + fine)


def skirt_edge(p):
    x, y, z = p.T
    slit = np.where((y > .02) & (z < .86), (.86 - z) * .10 - np.abs(x), -1.0)
    return np.maximum.reduce([hem_line(p) - z, z - 1.112, np.where(y < -.03, gap(z) - np.abs(x), -1.0), slit])


def skirt_paint(p, edge, deep, up_):
    z = p[:, 2]
    n = len(p)
    up, side, seam, along = skirt_lines(p)
    mud = smooth(.54, .34, z + .10 * (fbm(p, .05, 7) - .5))
    dirt = rgb(78, 64, 48)
    c = mix(wool(p, WOAD, WOAD_DARK, .13), flat(dirt, n), mud * .50)
    c = mix(c, flat(OCHRE, n), np.maximum(herring(seam, z) * (up > .072), herring(up - .062, along) * (side > .043)) * .9)
    c = np.where((up < .047)[:, None], mix(band(c, along, up - .0245, .045), flat(dirt, n), mud * .40), c)
    c = np.where((side < .0415)[:, None], mix(band(c, z, side - .021, .041), flat(dirt, n), mud * .30), c)
    return fabric(c, edge, deep, p)


# --- TUNICA chiara sotto e STOLA con le rune ---------------------------------------------------------------------------------------------------
TUNIC_HEM = .555
STOLE_HALF, STOLE_TIP = .053, .500
SIGNS = [RUNES[k] for k in ("ansuz", "naudiz", "gebo", "kenaz", "perth")]


def ahead(p):
    """Tunica e stola stanno 5 mm più avanti sulle cosce (correndo la coscia che sale arriva fin lì), ma sotto i lembi della veste la tunica rientra, sennò li buca."""
    x, z = np.abs(p[:, 0]), p[:, 2]
    return .005 * smooth(.56, .66, z) * smooth(1.00, .92, z) * smooth(gap(z) + .012, gap(z) - .012, x) - .008 * smooth(gap(z) - .004, gap(z) + .030, x)


def tunic_outer(p):
    a, _ = angle(p, "TUNIC")
    low = smooth(1.08, .65, p[:, 2])
    rim = smooth(.046, .043, p[:, 2] - TUNIC_HEM) * .0022
    free = smooth(-.004, .024, stole_rim(p))                                                  # sotto la stola niente pieghe e un po' più in dentro, sennò camminando la bucano
    return tube(p, "TUNIC", 0, bump=folds(a, 17, 6) * .013 * low * free - .004 * low - .009 * (1 - free) + ahead(p) + rim * free + weave(p, .0026, .0005))


def tunic_edge(p):
    x, y, z = p.T
    return np.maximum.reduce([TUNIC_HEM - z, z - 1.10, np.abs(x) - gap(z) - .075, y + .06])


def tunic_unseen(p, n):
    """Il rovescio, e il pezzo coperto dalla stola: non si vede mai, e piegandosi sull'anca la tagliava."""
    return back_of(tunic_outer, tunic_edge, .006)(p, n) | (stole_rim(p) < -.012)


def tunic_paint(p, edge, deep, up):
    n = len(p)
    a, r = angle(p, "TUNIC")
    c = wool(p, PALE, PALE_DARK, .09)
    b = p[:, 2] - TUNIC_HEM
    red = np.maximum.reduce([smooth(.0042, .0032, np.abs(b - k)) for k in (.016, .040)])
    red = np.maximum(red, smooth(.0026, .0016, np.abs(b - .028 - .0065 * (np.abs((a * r / .020) % 2 - 1) * 2 - 1))))        # zigzag fra due righe
    c = mix(c, flat(MADDER, n), red)
    c = mix(c, flat(rgb(96, 80, 60), n), smooth(.66, .54, p[:, 2] + .06 * fbm(p, .05, 3)) * .35)
    return fabric(c, edge, deep, p, worn=.3)


def stole_rim(p):
    """Quanto manca al bordo della stola (negativo dentro)."""
    x, z = p[:, 0], p[:, 2]
    return np.maximum(np.abs(x) - STOLE_HALF - .010 * smooth(1.0, .55, z), STOLE_TIP - z + np.abs(x) * .75)


def stole_sign(p):
    x, z = p[:, 0], p[:, 2]
    return np.min([strokes(x / .032, (z - (.972 - .084 * k)) / .029, s) for k, s in enumerate(SIGNS)], axis=0) * .030


def stole_outer(p):
    rim, z = stole_rim(p), p[:, 2]
    d = tube(p, "TUNIC", 0, bump=.0175 + ahead(p) + .003 * np.sin(z * 17)) - gown.D * (.0018 * smooth(-.0125, -.0105, rim) + .0011 * smooth(.0062, .0045, stole_sign(p)))
    return d - weave(p, .0024, .0005) - sewn(rim + .0175, z)


def stole_edge(p):
    return np.maximum.reduce([stole_rim(p), p[:, 2] - 1.115, p[:, 1] + .05])


def stole_paint(p, edge, deep, up):
    n = len(p)
    rim = stole_rim(p)
    c = wool(p, CREAM * .90, PALE_DARK, .07, .55)
    c = mix(c, flat(MADDER, n), smooth(-.0125, -.0115, rim))
    c = mix(c, flat(OCHRE, n), thread(rim + .0062, p[:, 2], .010) * .9)
    c = mix(c, flat(MADDER, n), thread(rim + .0175, p[:, 2]) * .9)
    c = mix(c, flat(WOAD_DARK * .8, n), smooth(.0056, .0042, stole_sign(p)))
    return fabric(c, edge, deep, p, worn=.3)


def fringe(p):
    """Nappine in fondo alla stola."""
    out = np.full(len(p), 9.0, F)
    for x in (0, .024, .048):
        z = STOLE_TIP + x * .75 + .003
        ca, cb, w, d = [float(i[0]) for i in T["TUNIC"](np.array([z]))]
        y = cb - (d / 2 + .012) * np.sqrt(1 - (x / (w / 2)) ** 2)
        out = np.minimum(out, ball(p, (x, y, z - .003), .0088))
        out = np.minimum(out, limb(p, (x, y, z - .012), (x * 1.04, y, z - .052), .0062, .0105) + gown.D * .001 * np.sin(np.arctan2(p[:, 0] - x, p[:, 1] - y) * 8))
    return out


# --- MANICHE -----------------------------------------------------------------------------------------------------------------------------------

def under_outer(p):
    x = p[:, 0]
    a, _ = angle(p, "SLEEVE", 0)
    return tube(p, "SLEEVE", 0, axis=0, bump=.0055 * folds(x * 78 + .9 * np.sin(a + x * 20), 1, 8) * smooth(.36, .46, x) * smooth(.60, .56, x) + weave(p, .0026, .0005))


def under_edge(p):
    return np.maximum(.43 - p[:, 0], p[:, 0] - .738)


def bell_end(p):
    return .558 - .032 * smooth(1.40, 1.55, p[:, 2]) - p[:, 0]                               # sotto, verso la mano, un po' più lunga


def bell_outer(p):
    x = p[:, 0]
    a, r = angle(p, "BELL", 0)
    low, end = smooth(.24, .56, x), bell_end(p)
    f = folds(a, 7, 4) * .012 * low + .004 * folds(x * 34 + a * .8, 1, 7) * smooth(.21, .27, x) * smooth(.44, .36, x)
    rim = smooth(.0465, .0435, end)
    return tube(p, "BELL", .001, axis=0, bump=f - .005 * low + rim * (.0030 + ribs(a * r)) + fuzz(p) + gown.D * .0011 * herring(end - .058, a * r))


def bell_edge(p):
    return np.maximum(.165 - p[:, 0], -bell_end(p))


def bell_paint(p, edge, deep, up):
    a, r = angle(p, "BELL", 0)
    end = bell_end(p)
    c = mix(wool(p, WOAD, WOAD_DARK), flat(OCHRE, len(p)), herring(end - .058, a * r) * .9)
    return fabric(np.where((end < .045)[:, None], band(c, a * r, end - .0235, .043), c), edge, deep, p)


# --- CINTURONE e quello che ci pende -----------------------------------------------------------------------------------------------------------

def tilt(p, much):
    """Dietro sale un po'."""
    q = p.copy()
    q[:, 2] = p[:, 2] + much * (p[:, 1] + .05)
    return q


def belt_uv(p):
    q = tilt(p, .045)
    a, r = angle(q, "COAT")
    return q, a * (r + .02), q[:, 2] - 1.128


def belt(p):
    q, s, w = belt_uv(p)
    d = tube(q, "COAT", .021, bump=gown.D * (.0022 * plait(s, w, .036, .062) - .0016 * smooth(.0205, .0190, np.abs(w)) + .0014 * smooth(.0315, .0330, np.abs(w))) + sewn(np.abs(w) - .0265, s, .010))
    return np.maximum.reduce([d, -d - .010, np.abs(w) - .037]) - .0015


def belt_paint(p, edge, deep, up):
    _, s, w = belt_uv(p)
    n = len(p)
    c, r, m, g = leather(rgb(92, 62, 42), rgb(64, 43, 31), rgb(158, 116, 76), .68)(p, edge, deep, up)
    k = smooth(.0200, .0185, np.abs(w))
    c = mix(c, c * (.38 + .95 * plait(s, w, .036, .062))[:, None], k)                        # la treccia si legge anche senza luce radente
    return mix(c, flat(rgb(188, 160, 112), n), thread(np.abs(w) - .0265, s, .010) * .9), r, m, g


def rope_round(d, turn_):
    """Corda ritorta: raggio vero `d`, giro `turn_`."""
    return d - gown.D * .0017 * np.sin(turn_)


def cord(p):
    """Corda ritorta sotto il cinturone."""
    q = tilt(p, .10)
    a, r = angle(q, "COAT")
    z = q[:, 2] - 1.083
    d = tube(q, "COAT", .025)
    return rope_round(np.hypot(d, z) - .0085, a * r * 420 + np.arctan2(z, d) * 2)


def cord_ends(p):
    """I due capi con le nappe."""
    out = np.full(len(p), 9.0, F)
    out = np.minimum(out, egg(p, spot("ROBE", -30, 1.083, .016), (.018, .013, .016)))
    for deg, end in ((-34, .745), (-26, .795)):
        pts = [spot("ROBE", -30, 1.08, .016), spot("ROBE", deg, 1.03, .021), spot("ROBE", deg, .93, .025), spot("ROBE", deg, end, .027)]
        for i in range(3):
            out = join(out, rope_round(limb(p, pts[i], pts[i + 1], .0064, .0064), p[:, 2] * 620 + np.arctan2(p[:, 0] - pts[i][0], p[:, 1] - pts[i][1]) * 2), .003)
        x, y, z = pts[3]
        out = np.minimum(out, egg(p, (x, y, z - .004), (.0125, .0125, .015)))
        out = np.minimum(out, limb(p, (x, y, z - .012), (x, y, z - .064), .0082, .0155) + gown.D * .0016 * np.sin(np.arctan2(p[:, 0] - x, p[:, 1] - y) * 9))
    return out


def buckle(p):
    """Anello grande di bronzo con la linguetta."""
    y = -.057 - .127 - .027
    a = np.arctan2(p[:, 0], p[:, 2] - 1.134)
    d = ring(p, (0, y, 1.134), (0, 1, -.05), .037, .0072) - gown.D * .0012 * np.sin(a * 16)
    return np.minimum(d, limb(p, (-.037, y - .002, 1.134), (.035, y - .007, 1.134), .0056, .0038))


TAGS = [(-52, .955, 8), (-61, .905, -6), (-70, .965, 5)]               # targhette d'osso: gradi attorno ai fianchi, quota, storte di


def rune_line(u, w, tall, sign):
    return strokes(u / tall, w / tall, RUNES[sign]) * tall


def tags(p):
    out = np.full(len(p), 9.0, F)
    for (deg, z, twist), sign in zip(TAGS, ("kenaz", "gebo", "ansuz")):
        at, ax = face_on("ROBE", deg, z, .022)
        q = (p - at.astype(F)) @ ax.astype(F)
        t = np.radians(twist)
        u, w = q[:, 0] * np.cos(t) - q[:, 2] * np.sin(t), q[:, 0] * np.sin(t) + q[:, 2] * np.cos(t)
        wide = .0175 - .004 * smooth(.0, .03, w)
        d = np.maximum(np.hypot(np.maximum(np.abs(u) - wide + .006, 0), np.maximum(np.abs(w) - .033 + .006, 0)) - .006, np.abs(q[:, 1]) - .0042)
        d = np.maximum(d, -(np.hypot(u, w - .025) - .0035)) + gown.D * .0015 * smooth(.0030, .0016, rune_line(u, w + .004, .017, sign)) * (q[:, 1] > 0)
        out = np.minimum(out, d - .001)
    return out


def tag_paint(p, edge, deep, up):
    from paint import bone
    return bone(p, edge, np.maximum(deep, 0), up)


def strings(p):
    out = np.full(len(p), 9.0, F)
    for deg, z, _ in TAGS:
        out = np.minimum(out, limb(p, spot("ROBE", deg + 1, 1.085, .016), tuple(face_on("ROBE", deg, z + .028, .022)[0]), .0038, .0038))
    return out


def pouch(p):
    """La borsa dei talismani, chiusa dal laccio."""
    at, ax = face_on("ROBE", 63, .995, .034)
    q = (p - at.astype(F)) @ ax.astype(F)
    a = np.arctan2(q[:, 0], q[:, 1])
    d = join(egg(q, (0, 0, -.012), (.062, .038, .068)), egg(q, (0, 0, .048), (.038, .026, .021)), .020)
    d = d - .0025 * np.sin(a * 11) * smooth(-.02, .03, q[:, 2]) - gown.D * .0012 * fbm(q, .02, 3) - sewn(np.where(q[:, 1] > 0, np.abs(q[:, 0]) - .040 * np.sqrt(np.maximum(1 - (q[:, 2] / .066) ** 2, 0)), 9.0), q[:, 2])
    return d


def pouch_tie(p):
    at, ax = face_on("ROBE", 63, .995, .034)
    q = (p - at.astype(F)) @ ax.astype(F)
    d = np.hypot(np.hypot(q[:, 0] / 1.45, q[:, 1]) - .0225, q[:, 2] - .040) - .0062
    return np.minimum(d, limb(p, spot("ROBE", 63, 1.085, .016), tuple(at + ax @ np.array([0, 0, .058])), .0045, .0045))


def feathers(p):
    """Tre penne legate accanto alle targhette."""
    out = np.full(len(p), 9.0, F)
    for k, (deg, end, lean) in enumerate(((-80, .80, -5), (-86, .77, 3), (-91, .82, 11))):
        at, ax = face_on("ROBE", deg, 1.02, .018)
        q = (p - at.astype(F)) @ ax.astype(F)
        t = np.radians(lean)
        u, w = q[:, 0] * np.cos(t) - q[:, 2] * np.sin(t), q[:, 0] * np.sin(t) + q[:, 2] * np.cos(t)
        long = 1.02 - end
        s = np.clip(-w / long, 0, 1)
        wide = .0185 * np.sqrt(np.maximum(s - .16, 0) / .84) * np.sqrt(np.maximum(1.02 - s, 0)) * 1.75
        d = np.maximum.reduce([np.abs(u) - np.maximum(wide, .0022), np.abs(q[:, 1] - .012 * s * s - .003 * k) - .0026 + gown.D * .0010 * np.sin((w + np.abs(u) * 1.3) * 900), w - .035, -w - long])
        out = np.minimum(out, d * .8)
    return out


# --- SPILLA -----------------------------------------------------------------------------------------------------------------------------------
BROOCH = (0, -.183, 1.431)


def brooch(p):
    q = p - V(*BROOCH)
    n = V(0, -.93, .37)
    h = q @ n
    r = np.linalg.norm(q - h[:, None] * n, axis=1)
    a = np.arctan2(q[:, 0], q[:, 2])
    d = np.maximum(r - .036, np.abs(h) - .005)
    d = np.minimum(d, np.hypot(r - .033, h - .004) - .0044)
    d = np.minimum(d, np.hypot(r - .0170, h - .005) - .0036)
    return d - gown.D * .0014 * (np.sin(a * 12) > 0) * smooth(.018, .020, r) * smooth(.031, .029, r)


def stone(p):
    return egg(p, (BROOCH[0], BROOCH[1] - .0045, BROOCH[2] + .0018), (.0150, .0100, .0150))


def amber(p, edge, deep, up):
    n = len(p)
    return mix(flat(rgb(168, 84, 22), n), flat(rgb(226, 156, 58), n), smooth(.40, .70, fbm(p, .010, 3))), np.full(n, .16), np.zeros(n), 0


# --- CAPPUCCIO foderato di pelle chiara, con la punta che ricade dietro --------------------------------------------------------------------------
FACE_Z, FACE_W = [1.545, 1.570, 1.61, 1.665, 1.72, 1.762, 1.790, 1.804], [.0, .044, .073, .087, .087, .072, .043, .0]


def hood_base(p):
    x, y, z = p.T
    a, _ = angle(p, "HOOD")
    back = smooth(.6, 2.2, np.abs(a))
    drape = .010 * folds((z - np.abs(x) * .3) * 26 + a * a * .20, 1, 12) * back * smooth(1.76, 1.68, z) * smooth(1.50, 1.56, z)
    cowl = (.017 - .012 * back) * folds(z * 50 + np.cos(a) * 1.8, 1, 5) * smooth(1.60, 1.572, z)                                 # la stoffa ammucchiata attorno al collo
    d = both(tube(p, "HOOD", .004 - .030 * smooth(1.70, 1.80, z), bump=drape + cowl), z - 1.80, .06)
    d = join(d, both(cape_core(p) - .013 - cowl * .5 * smooth(1.49, 1.52, z), z - 1.625, .03), .05)               # la base si appoggia sulla mantellina, anche dove la spalla sale al collo
    d = join(d, egg(p, (0, -.027, 1.745), (.112, .134, .132)), .06)
    d = join(d, egg(p, (0, -.112, 1.725), (.100, .068, .118)), .05)                                            # la visiera davanti alla fronte
    d = join(d, limb(p, (0, -.125, 1.838), (0, .02, 1.874), .012, .016), .045)                                 # la cresta in mezzo
    tail = join(limb(p, (0, .045, 1.822), (0, .106, 1.765), .060, .040), join(limb(p, (0, .106, 1.765), (0, .116, 1.690), .040, .027), limb(p, (0, .116, 1.690), (0, .103, 1.612), .027, .012), .02), .02)
    return join(d, tail - .004 * folds(z * 70 - y * 40, 1, 15) * smooth(1.60, 1.66, z), .04)


def _rim():
    """L'orlo del viso come linea nello spazio, dalla fronte al mento, un punto al millimetro; e quanto si è avanti lungo di essa."""
    z = FACE_Z[0] + (FACE_Z[-1] - FACE_Z[0]) * (.5 + .5 * np.cos(np.linspace(0, np.pi, 160)))
    x = np.interp(z, FACE_Z, FACE_W)
    ys = np.linspace(-.27, .02, 291)
    p = np.stack([np.repeat(x, len(ys)), np.tile(ys, len(x)), np.repeat(z, len(ys))], 1).astype(F)
    y = ys[np.argmax(hood_base(p).reshape(len(x), -1) < 0, axis=1)]
    y = np.convolve(np.pad(y, 4, mode="edge"), np.ones(9) / 9, "valid")
    line = np.stack([x, y, z], 1)
    run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))])
    at = np.arange(0, run[-1], .001)
    return cKDTree(np.stack([np.interp(at, run, line[:, i]) for i in range(3)], 1)), at.astype(F)


RIM, RIM_RUN = _rim()
BAND = .056                                                              # mezzo della fascia tessuta: metri dall'orlo del viso (prima c'è il pelo)


def _frame(p):
    """In ogni punto dell'orlo: fuori dalla stoffa, e via dal viso restando sulla stoffa."""
    along = np.gradient(p, axis=0)
    out = slope(hood_base, p.astype(F), .006).astype(float)
    away = np.cross(along, out)
    away /= np.linalg.norm(away, axis=1, keepdims=True)
    return out, away * np.where(((p - V(0, -.10, 1.675)) * away).sum(1, keepdims=True) < 0, -1, 1)


def _from_rim(far):
    """La linea che gira attorno al viso a `far` metri dall'orlo, camminando sulla stoffa."""
    p = np.asarray(RIM.data)[::4].copy()
    for _ in range(max(1, round(far / .0065))):
        _, away = _frame(p)
        p = p + away * far / max(1, round(far / .0065))
        p = p - slope(hood_base, p.astype(F), .006) * hood_base(p.astype(F))[:, None]
        p[0, 0] = p[-1, 0] = 0
        p[1:-1] = (p[:-2] + p[1:-1] * 2 + p[2:]) / 4
    return p


def _band():
    """La linea in mezzo alla fascia, coi rombi tutti uguali: uno intero sulla fronte e uno sotto il mento."""
    p = _from_rim(BAND)
    run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))])
    at = np.arange(0, run[-1], .001)
    one = .042 * .84                                                                                      # passo dei rombi di una fascia larga .042
    return cKDTree(np.stack([np.interp(at, run, p[:, i]) for i in range(3)], 1)), (at * (one * round(run[-1] / one) / run[-1]) + one / 2).astype(F)


BAND_LINE, BAND_RUN = _band()


def rim(p):
    """Distanza dall'orlo del viso, e quanto si è avanti lungo la fascia tessuta."""
    far, run = np.full(len(p), .3, F), np.zeros(len(p), F)
    k = p[:, 1] < .06
    if k.any():
        q = np.stack([np.abs(p[k, 0]), p[k, 1], p[k, 2]], 1)
        far[k], run[k] = RIM.query(q)[0], BAND_RUN[BAND_LINE.query(q)[1]]
    return far, run


def furs():
    """Il pelo bianco attorno al viso, a frange e ciuffi veri (tools/wear_3dbuilds/fur_cards.py): per ogni bordo la linea [punto, fuori, verso del pelo], in millimetri.
    Tre giri che insieme fanno un ciambellone, ognuno col suo angolo attorno all'orlo: 0 = coricato sulla stoffa, via dal viso; 90 = dritto in fuori; 180 = verso il viso."""
    edge = np.asarray(RIM.data)[::12]
    out, away = _frame(edge)
    down = V(0, 0, -1) * (np.clip(edge[:, 0] / .088, 0, 1) ** 2)[:, None]                                  # ai lati pende

    def around_(v, soft):
        """Il giro intero, dalla fronte al mento e ritorno, lisciato."""
        v = np.concatenate([v, v[::-1] * V(-1, 1, 1)])
        for _ in range(soft):
            v = (np.roll(v, 1, 0) + 2 * v + np.roll(v, -1, 0)) / 4
        return v

    def one(name, angle, start, hang, **how):
        a, b = np.cos(np.radians(angle)), np.sin(np.radians(angle))
        d, n = away * a + out * b + down * hang, out * a - away * b
        n, d = (v / np.linalg.norm(v, axis=1, keepdims=True) for v in (around_(n, 6), around_(d, 6)))
        line = [[[round(float(x), 4) for x in v] for v in row] for row in zip(around_(edge + away * start[0] + out * start[1], 1) * 1000, n, d)]
        return dict(kind="fur", piece=name, line=line, closed=True, pair=False, **how)

    return [one("fur_back", -22, (.003, .012), .35, L=31, roll=10, lift=.30, every=13, loose=True),
            one("fur_face", 34, (.003, .002), .45, L=30, roll=19, lift=.50, every=26, lining=False),
            one("fur_inner", 150, (.002, .004), .30, L=25, roll=10, lift=.40, every=15, loose=True)]


def crown(p):
    """Quanto si è avanti lungo la cucitura in mezzo, dalla fronte alla nuca."""
    return np.arctan2(p[:, 1] + .03, p[:, 2] - 1.70) * .15


def hood_outer(p):
    x, y, z = p.T
    d = hood_base(p)
    if not gown.D and not len(p):
        return d
    far, run = rim(p)
    b = smooth(.0225, .0200, np.abs(far - BAND))
    seam = np.where((far > BAND + .025) & (z > 1.60), np.abs(x), 9.0)
    return d - b * (.0030 + ribs(run)) - fuzz(p) + groove(seam) - gown.D * .0011 * np.maximum(herring(seam * np.sign(x + 1e-6), crown(p)), hood_hem(p))


def face(p):
    """Il buco del viso: negativo dentro."""
    x, y, z = p.T
    w = np.interp(z, FACE_Z, FACE_W).astype(F)
    return np.where(y < -.03, np.maximum(np.abs(x) - w, np.maximum(z - FACE_Z[-1], FACE_Z[0] - z)), .2)


def hood_low(p):
    """Distanza dall'orlo della base, che gira sulle spalle."""
    s, a = cape_way(p)
    return (.31 - .07 * smooth(-.04, .03, p[:, 1]) + .12 * np.sin(a) ** 2 - s) * .26


def hood_hem(p):
    """Il punto a spina lungo l'orlo della base. Solo sotto 1,565 m: sui fianchi `hood_low` non cresce salendo, e il filo si spalmava su tutto il cappuccio."""
    return herring(hood_low(p) - .014, np.abs(p[:, 0]) + p[:, 2] - np.abs(p[:, 1])) * smooth(1.566, 1.556, p[:, 2])


def hood_edge(p):
    return np.maximum(-face(p), -hood_low(p))


def hood_thick(p):
    return .009 + .03 * smooth(1.76, 1.80, p[:, 2]) + .03 * smooth(.03, .06, p[:, 1]) * smooth(1.66, 1.70, p[:, 2])


def hood_paint(p, edge, deep, up):
    x, y, z = p.T
    n = len(p)
    far, run = rim(p)
    seam = np.where((far > BAND + .025) & (z > 1.60), np.abs(x), 9.0)
    c = wool(p, WOAD, WOAD_DARK, .08)
    c = mix(c, flat(OCHRE, n), np.maximum(herring(seam, crown(p)), hood_hem(p)) * .9)
    c = np.where((np.abs(far - BAND) < .0215)[:, None], band(c, run, far - BAND, .042), c)
    fleece = mix(flat(rgb(190, 173, 146), n), flat(rgb(150, 133, 108), n), noise(p, .0035, 8))      # il risvolto dentro il cappuccio: agnello
    return fabric(mix(c, fleece, smooth(-.0008, -.0035, hood_base(p)) * smooth(.010, .025, hood_low(p)) * smooth(.17, .12, far)), edge, deep, p)


def tassel(p):
    """La nappa in fondo alla punta."""
    q = p - V(0, .106, 1.600)
    d = join(egg(q, (0, 0, 0), (.0125, .0125, .013)), limb(q, (0, 0, -.012), (0, .004, -.060), .0082, .0155), .003)
    return d + gown.D * .0016 * np.sin(np.arctan2(q[:, 0], q[:, 1]) * 9) * smooth(-.004, -.016, q[:, 2])


# --- BRAGHE ----------------------------------------------------------------------------------------------------------------------------------

def knee(p):
    """Toppa trapuntata sul ginocchio: negativo dentro; e le righe della trapunta."""
    u, w = p[:, 0] - .148, p[:, 2] - .575
    d = np.hypot(np.maximum(np.abs(u) - .044, 0), np.maximum(np.abs(w) - .070, 0)) - .018
    quilt = np.minimum(np.abs(((u + w) / .036 + .5) % 1 - .5), np.abs(((u - w) / .036 + .5) % 1 - .5)) * .036
    return np.where(p[:, 1] < -.05, d, .1), quilt


def puttee(p):
    """Fascia girata sul polpaccio, dentro lo stivale: dove si è nel giro (0–1), e quanto si è dentro la fascia."""
    a, _ = angle(p, "LEG")
    return ((p[:, 2] - .085) / .036 + a / (2 * np.pi)) % 1.0, smooth(.425, .415, p[:, 2])


def trousers(p):
    d, quilt = knee(p)
    fold, wound = puttee(p)
    a, _ = angle(p, "LEG")
    side = np.where(p[:, 2] < .90, np.abs(a - 1.45) * .08, 9.0)
    out = gown.trousers(p) - .0045 * smooth(.0015, -.0015, d) - weave(p, .0024, .0004) + groove(quilt, .003, .0026) * smooth(0, -.004, d) - sewn(d + .008, p[:, 0] + p[:, 2]) + groove(side) - sewn(side - .008, p[:, 2])
    slim = .007 * smooth(-.06, -.11, p[:, 1]) * smooth(.76, .84, p[:, 2]) * smooth(1.0, .93, p[:, 2])              # l'inguine, che correndo sporge sotto la tunica
    slim = slim + .008 * smooth(.015, .055, p[:, 1]) * smooth(.60, .68, p[:, 2]) * smooth(1.03, .97, p[:, 2])      # dietro, dove a gamba piegata la stoffa della veste arriva addosso
    return np.maximum.reduce([out + slim - wound * (.0015 + .0030 * (1 - fold)) - .0035 * smooth(.135, .105, p[:, 2]), p[:, 2] - 1.116, .070 - p[:, 2]])


def trousers_unseen(p, n):
    return (n[:, 2] > .8) & (p[:, 2] > 1.10) | (n[:, 2] < -.8) & (p[:, 2] < .08)


def trousers_paint(p, edge, deep, up):
    n = len(p)
    k, quilt = knee(p)
    a, _ = angle(p, "LEG")
    c = wool(p, rgb(92, 82, 71), rgb(68, 60, 54), .09)
    c = mix(c, flat(rgb(98, 70, 49), n), smooth(.001, -.001, k))
    c = mix(c, flat(CREAM * .85, n), np.maximum(thread(k + .008, p[:, 0] + p[:, 2]), thread(np.where(p[:, 2] < .90, np.abs(a - 1.45) * .08, 9.0) - .008, p[:, 2]) * .7) * .9)
    c = mix(c, flat(OCHRE_DARK, n), smooth(1.086, 1.090, p[:, 2]))
    fold, wound = puttee(p)
    c = mix(c, wool(p, PALE, PALE_DARK, .05) * (.62 + .38 * smooth(0, .12, fold))[:, None], wound)
    return fabric(c, edge, deep, p, worn=.4)


# --- STIVALI (il sinistro) -------------------------------------------------------------------------------------------------------------------
TIES = (.185, .265, .345)


def lap(p):
    """Quanto si è dentro il lembo che gira davanti e si chiude di fuori."""
    a, _ = angle(p, "BOOT")
    return np.where(p[:, 2] > .13, (a - np.interp(p[:, 2], [.13, .30, .48], [.15, .75, 1.15])) * .07, 1.0)


def boot(p):
    z = p[:, 2]
    a, r = angle(p, "BOOT")
    cuff = smooth(.0225, .0205, np.abs(z - .444))
    d = gown.boot(p) - .0042 * smooth(.0012, -.0012, lap(p)) - cuff * (.0042 + ribs(a * r)) + groove(np.abs(lap(p) + .006), .001, .0009) - sewn(lap(p) + .010, z) - sewn(z - .030, p[:, 1]) * (z < .06) - gown.D * .0008 * fbm(p, .012, 6)
    return np.maximum.reduce([d, z - .468, .010 - z])


def boot_unseen(p, n):
    return (n[:, 2] > .8) & (p[:, 2] > .46)


def sole(p):
    return np.maximum(gown.boot(p) - .0045, np.abs(p[:, 2] - .010) - .010)


def boot_ties(p):
    """Tre cinghiette attorno al gambale."""
    a, _ = angle(p, "BOOT")
    out = np.full(len(p), 9.0, F)
    for z in TIES:
        w = p[:, 2] - z - .012 * np.sin(a)
        d = tube(p, "BOOT", .0125 if z < .2 else .0105) - sewn(np.abs(w) - .0055, a * .07, .009)
        out = np.minimum(out, np.maximum.reduce([d, -d - .008, np.abs(w) - .0092]))
    return out


def boot_buttons(p):
    """I bottoni d'osso che le chiudono."""
    out = np.full(len(p), 9.0, F)
    for z in TIES:
        ca, cb, w, d = [float(i[0]) for i in T["BOOT"](np.array([z]))]
        t = np.interp(z, [.13, .30, .48], [.15, .75, 1.15]) - .16
        c = np.array([ca + (w / 2 + .015) * np.sin(t), cb - (d / 2 + .015) * np.cos(t), z + .012 * np.sin(t)])
        n = np.array([-np.cos(t), -np.sin(t), .0]) * .014
        out = np.minimum(out, limb(p, tuple(c - n), tuple(c + n), .0068, .0054))
    return out


def boot_paint(p, edge, deep, up):
    z = p[:, 2]
    n = len(p)
    c, r, m, g = leather(rgb(94, 69, 50), rgb(68, 50, 39), rgb(152, 118, 84))(p, edge, deep, up)
    a, rad = angle(p, "BOOT")
    c = mix(c, flat(rgb(196, 170, 124), n), np.maximum(thread(lap(p) + .010, z), thread(z - .030, p[:, 1]) * (z < .06)) * .85)
    c = np.where((np.abs(z - .444) < .0215)[:, None], band(c, a * rad, z - .444, .042) * (1 - .5 * deep)[:, None], c)
    return mix(c, flat(rgb(84, 69, 52), n), smooth(.13, .02, z + .05 * fbm(p, .04, 2)) * .5), r, m, g


# --- GUANTI (il sinistro) --------------------------------------------------------------------------------------------------------------------

def patch(p):
    """Toppa cucita sul dorso (negativo dentro) e la runa del fuoco, kenaz, dipinta sopra."""
    x, y, z = p.T
    d = np.hypot(np.maximum(np.abs(x - .803) - .020, 0), np.maximum(np.abs(y - .003) - .017, 0)) - .011
    return np.where(z > 1.462, d, .1), np.where(z > 1.462, strokes((y - .003) / .017, (x - .803) / .017, RUNES["kenaz"]) * .017, .1)


def glove(p):
    d = gown.glove(p) + gown.D * .0007 * fbm(p, .010, 6)
    if gown.D:
        k, _ = patch(p)
        d = d - .0016 * smooth(.0010, -.0010, k) - sewn(k + .0050, np.arctan2(p[:, 1] - .003, p[:, 0] - .803) * .03, .009)
    return np.maximum(d, .578 - p[:, 0])


def glove_unseen(p, n):
    return (n[:, 0] < -.8) & (p[:, 0] < .585)


def glove_paint(p, edge, deep, up):
    c, r, m, g = leather(rgb(88, 66, 51), rgb(64, 48, 39), rgb(146, 114, 84))(p, edge, deep, up)
    k, sign = patch(p)
    n = len(p)
    c = mix(c, c * V(1.45, 1.32, 1.18), smooth(.0010, -.0010, k))
    c = mix(c, flat(rgb(190, 164, 120), n), thread(k + .0050, np.arctan2(p[:, 1] - .003, p[:, 0] - .803) * .03, .009) * .85)
    return mix(c, flat(CREAM * .9, n), smooth(.0032, .0020, sign)), r, m, g


def wraps(p):
    """Fascia di lana girata sull'avambraccio."""
    x = p[:, 0]
    a, _ = angle(p, "GLOVE", 0)
    fold = ((x - .592) / .0215 - a / (2 * np.pi)) % 1.0
    d = tube(p, "GLOVE", .0062, axis=0, bump=.0042 * fold - .0012 * smooth(.92, 1.0, fold) + weave(p, .0022, .0005))
    return np.maximum.reduce([d, .588 - x, x - .702])


def wraps_unseen(p, n):
    return (np.abs(n[:, 0]) > .85) & ((p[:, 0] < .592) | (p[:, 0] > .698)) & (np.hypot(p[:, 1] - .018, p[:, 2] - 1.471) < .036)


def plate(p):
    """Placca d'osso sul dorso dell'avambraccio, con tre rune."""
    u, w, h = (p - V(.645, .004, 1.5295)).T
    h = h + w * w * 9 + .10 * u
    d = np.maximum(np.hypot(np.maximum(np.abs(u) - .034, 0), np.maximum(np.abs(w) - .012 - .1 * (.034 - np.abs(u)) * .5, 0)) - .010, np.abs(h) - .0045)
    runes = np.min([rune_line(w, u - c, .0105, s) for c, s in ((-.027, "gebo"), (0, "ansuz"), (.027, "naudiz"))], axis=0)
    return d - .001 + gown.D * .0015 * smooth(.0028, .0014, runes) * (h > 0)


def ties(p):
    out = np.full(len(p), 9.0, F)
    a, _ = angle(p, "GLOVE", 0)
    for c in (.612, .678):
        d = tube(p, "GLOVE", .0135, axis=0) - sewn(np.abs(p[:, 0] - c) - .0042, a * .05, .009)
        out = np.minimum(out, np.maximum.reduce([d, -d - .007, np.abs(p[:, 0] - c) - .0070]))
    return out


# --- MATERIALI -------------------------------------------------------------------------------------------------------------------------------
PAINT = dict(robe=robe_paint, beads=beads_paint, skirt=skirt_paint, tunic=tunic_paint, bell=bell_paint, cape=cape_paint, hood=hood_paint, stole=stole_paint, boot=boot_paint, trousers=trousers_paint, glove=glove_paint,
             belt=belt_paint, gem=amber, tag=tag_paint, purse=leather(rgb(128, 94, 62), rgb(94, 67, 46), rgb(182, 144, 100)), thong=leather(rgb(100, 70, 46), rgb(70, 48, 33), rgb(154, 116, 78)),
             sole=leather(rgb(50, 40, 34), rgb(36, 30, 27), rgb(94, 78, 62), .9), wrap=lambda p, e, d, u: fabric(wool(p, PALE, PALE_DARK, .05), e, d, p, worn=.3),
             twine=lambda p, e, d, u: fabric(wool(p, OCHRE, OCHRE_DARK, .03), e, d, p),
             plume=lambda p, e, d, u: (mix(mix(flat(rgb(56, 52, 52), len(p)), flat(rgb(150, 138, 120), len(p)), smooth(.40, .60, noise(p * V(.3, .3, 1), .020, 5))), flat(rgb(26, 24, 26), len(p)), smooth(.84, .80, p[:, 2]) * .85), np.full(len(p), .8), np.zeros(len(p)), 0))

# --- PEZZI: forme e materiali, scatola, passo, triangoli, atlante ----------------------------------------------------------------------------
robe = cloth(robe_outer, robe_edge, .008)
skirt, tunic, cape = (half(cloth(*k)) for k in ((skirt_outer, skirt_edge, .008), (tunic_outer, tunic_edge, .007), (cape_outer, cape_edge, .009)))
stole = cloth(stole_outer, stole_edge, .007)
under, bell, hood = cloth(under_outer, under_edge, .007), cloth(bell_outer, bell_edge, .008), half(cloth(hood_outer, hood_edge, hood_thick))
PARTS = {
    "robe": ([(robe, "robe")], (-.26, -.24, 1.02), (.26, .16, 1.52), .005, 520, "coat"),
    "skirt": ([(skirt, "skirt")], (0, -.32, .28), (.39, .30, 1.13), .005, 640, "coat"),
    "tunic": ([(tunic, "tunic")], (0, -.27, .53), (.32, -.03, 1.11), .005, 120, "coat"),
    "shirt": ([(half(shirt), "tunic")], (0, -.22, 1.38), (.15, .09, 1.60), .004, 60, "coat"),
    "under": ([(under, "tunic")], (.41, -.09, 1.38), (.75, .12, 1.57), .004, 140, "coat"),
    "bell": ([(bell, "bell")], (.15, -.16, 1.28), (.58, .17, 1.60), .005, 380, "coat"),
    "cape": ([(cape, "cape")], (0, -.25, 1.22), (.40, .17, 1.63), .0045, 610, "coat"),
    "belt": ([(half(belt), "belt")], (0, -.23, 1.06), (.23, .12, 1.20), .004, 110, "coat"),
    "cord": ([(half(cord), "twine")], (0, -.25, 1.04), (.25, .15, 1.12), .004, 130, "coat"),
    "cord_ends": ([(cord_ends, "twine")], (-.25, -.28, .66), (-.05, -.15, 1.12), .0035, 220, "coat"),
    "buckle": ([(buckle, "bronze")], (-.06, -.25, 1.07), (.06, -.17, 1.20), .003, 140, "coat"),
    "stole": ([(stole, "stole")], (-.09, -.28, .47), (.09, -.10, 1.13), .004, 170, "coat"),
    "fringe": ([(half(fringe), "twine")], (0, -.28, .42), (.08, -.17, .58), .003, 80, "coat"),
    "charms": ([(tags, "tag"), (strings, "thong"), (pouch, "purse"), (pouch_tie, "thong"), (feathers, "plume")], (-.36, -.30, .74), (.36, .08, 1.11), .0032, 550, "coat"),
    "beads": ([(beads, "beads")], (-.15, -.26, 1.19), (.15, -.08, 1.40), .003, 280, "coat"),
    "brooch": ([(brooch, "bronze"), (stone, "gem")], (-.05, -.215, 1.39), (.05, -.145, 1.49), .002, 190, "coat"),
    "hood": ([(hood, "hood")], (0, -.26, 1.44), (.24, .20, 1.93), .0045, 960, "helmet"),
    "tassel": ([(tassel, "twine")], (-.03, .06, 1.51), (.03, .15, 1.63), .003, 90, "helmet"),
    "gloves": ([(glove, "glove")], (.56, -.11, 1.38), (.96, .09, 1.55), .003, 850, "bracers"),
    "wraps": ([(wraps, "wrap"), (ties, "thong"), (plate, "tag")], (.57, -.07, 1.39), (.72, .10, 1.56), .003, 400, "bracers"),
    "trousers": ([(trousers, "trousers")], (0, -.22, .05), (.28, .13, 1.13), .005, 1350, "trousers"),
    "boots": ([(boot, "boot"), (sole, "sole"), (boot_ties, "thong"), (boot_buttons, "bone")], (.06, -.26, -.01), (.28, .14, .49), .004, 1250, "boots"),
}
UNSEEN = {"under": back_of(under_outer, under_edge, .015), "robe": back_of(robe_outer, robe_edge), "skirt": back_of(skirt_outer, skirt_edge, .006), "tunic": tunic_unseen, "stole": back_of(stole_outer, stole_edge, .006), "bell": back_of(bell_outer, bell_edge, .006),
          "cape": back_of(cape_outer, cape_edge, .02), "hood": back_of(hood_outer, hood_edge, .05), "trousers": trousers_unseen, "gloves": glove_unseen, "wraps": wraps_unseen}
ATLASES = {"coat": 1.0, "helmet": 1.0, "bracers": 1.0, "trousers": 1.0, "boots": 1.0}
HALVED = ("skirt", "tunic", "shirt", "cape", "belt", "cord", "fringe", "hood", "trousers")                 # metà di mezzo, da specchiare
MIRRORED = ("under", "bell", "gloves", "wraps", "boots", *HALVED)                                                    # tutto quello che si specchia
DENSITY = {"brooch": 1.8, "beads": 1.5, "buckle": 1.4, "charms": 1.35, "stole": 1.5, "tunic": .55, "under": .8, "shirt": .7, "belt": 1.25}
THIN = ("brooch", "beads", "buckle", "charms", "fringe", "cord", "cord_ends", "stole", "gloves", "wraps", "shirt", "tassel")
FINE = ("brooch", "beads", "buckle", "charms", "stole", "belt", "gloves", "wraps", "boots", "hood")
_of = lambda item: [k for k, v in PARTS.items() if v[5] == item]
NEAR = {k: _of(v[5]) for k, v in PARTS.items()}
