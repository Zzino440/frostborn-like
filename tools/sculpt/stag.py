"""Vestiti del mago, raro («del cervo», id `stag`), sulla base `gown.py`: cinque capi, un atlante ciascuno. Tutto in un comando: `bash tools/wear_3dbuilds/outfit.sh stag`.
L'idea: chi veglia il fuoco nel bosco. Cappuccio con la corona di cuoio e i palchi veri, mantello di pelo sulle spalle, veste verde bosco con una pelle di cervo pomellata
appesa alla cintura, ricami a palco, osso e ambra, il corno con l'esca. Le parti che non si distinguono (camicia, tunica, braghe, guanto liscio) hanno la forma di seer.py.
Assi e unità di gown.py; `D` = quanto rilievo fine c'è (0 nella mesh, 1 nella texture)."""
import os
import sys

import numpy as np
from scipy.spatial import cKDTree

import gown
import seer as S
from gown import (RUNES, T, Opening, angle, back_of, cloth, fabric, face_on, folds, fuzz, groove, half, herring, leather, plait, ribs, sewn, spot, strokes, thread, tube, weave, wool)
from paint import flat, mix, rgb
from sdf import F, V, ball, both, box, cells, egg, fbm, join, limb, noise, ring, slope, smooth

ALSO = (gown, S)
SHADE = .32
D = 1.0

MOSS, MOSS_DARK = rgb(97, 90, 52), rgb(68, 65, 40)                      # lana verde: poco blu, sennò la luce del gioco la porta al petrolio
BARK, BARK_DARK = rgb(94, 68, 48), rgb(66, 48, 36)                      # lana bruna sotto
GOLD, GOLD_DARK = rgb(172, 120, 52), rgb(120, 76, 34)                   # la stola e i bordi: il fuoco
UMBER, CREAM = rgb(54, 35, 26), rgb(214, 198, 160)
DEER, DEER_DARK = rgb(142, 92, 54), rgb(92, 58, 36)


# --- SEGNI -----------------------------------------------------------------------------------------------------------------------------------
HEAD = [((0, -.02), (0, -.12), .205), ((0, -.12), (0, -.72), .150), ((-.16, .02), (-.46, .12), .070), ((.16, .02), (.46, .12), .070)]                 # testa, muso, orecchie
for _s in (-1, 1):
    HEAD += [((.10 * _s, .06), (.28 * _s, .34), .062), ((.28 * _s, .34), (.60 * _s, .54), .056), ((.60 * _s, .54), (.70 * _s, .98), .046),               # stanga
             ((.24 * _s, .26), (.12 * _s, .62), .042), ((.46 * _s, .46), (.38 * _s, .92), .042), ((.65 * _s, .74), (.94 * _s, .98), .040)]               # punte


def stag_head(u, w):
    """Testa di cervo vista di fronte, alta 2 (da -1 a 1): negativo dentro."""
    out = np.full(len(u), 9.0, F)
    for a, b, r in HEAD:
        out = np.minimum(out, strokes(u, w, [(a, b)]) - r)
    return out


def antler_row(along, w, pitch=.105, tall=.052):
    """Ricamo: piccoli palchi in fila sopra un bordo. Distanza dal filo, metri."""
    u = ((along / pitch) % 1.0 - .5) * pitch / tall
    v = w / tall
    q = np.abs(u)
    return strokes(q, v, [((0, 0), (0, .30)), ((0, .30), (.42, .52)), ((.42, .52), (.50, 1.0)), ((.20, .41), (.16, .84)), ((.46, .72), (.78, .92)), ((0, .62), (0, .70))]) * tall


def branch(u, w, start, end, step=.062):
    """Ricamo: un palco che sale come un ramo, da `start` a `end`. Distanza dal filo, metri."""
    m = .010 * np.sin((w - start) * 2 * np.pi / (step * 2))
    d = np.maximum(np.abs(u - m) * .9, np.maximum(start - w, w - end))
    k = np.floor((w - start) / step)
    for j in (k - 1, k):
        z0 = start + j * step
        side = np.where(j % 2 == 0, 1.0, -1.0)
        ok = (j >= 0) & (z0 + step * .9 < end)
        d = np.minimum(d, np.where(ok, strokes((u - 0) * side, w - z0, [((.0, .006), (.022, .024)), ((.022, .024), (.026, .058)), ((.015, .018), (.012, .040))]), 9.0))
    return d


def knot(c, along, across, wide):
    """Fascia tessuta a nodo: tre capi oro e crema intrecciati su fondo scuro, fra due righe."""
    n = len(along)
    w = np.abs(across) / (wide / 2)
    h = plait(along, across, wide * .72, wide * 1.55)
    c = mix(c, flat(GOLD, n), smooth(1.03, .99, w))
    c = mix(c, flat(UMBER, n), smooth(.90, .85, w))
    c = mix(c, flat(GOLD_DARK, n), smooth(.05, .30, h) * (w < .82))
    c = mix(c, flat(GOLD * 1.12, n), smooth(.45, .62, h) * (w < .82))
    c = mix(c, flat(CREAM, n), smooth(.80, .92, h) * (w < .82) * .9)
    return c * (.90 + .16 * (np.sin(along * 2100) > 0))[:, None]


# --- MANTELLO di pelo ------------------------------------------------------------------------------------------------------------------------

def mantle_rim(p):
    """Distanza dall'orlo, in frazioni (come cape_rim di seer.py): dietro scende di più, sulle spalle si ferma prima del braccio."""
    s, a = S.cape_way(p)
    low = np.maximum(np.cos(a), 0) ** 1.5
    back = smooth(-.06, .02, p[:, 1])
    return .87 + low * (.17 + .12 * back) + .02 * np.sin(a * 9) - s


def mantle_open(z):
    """Mezza apertura davanti."""
    return .030 + np.maximum(1.50 - z, 0) * .40


def mantle_front(p):
    return np.where((p[:, 1] < -.03) & (p[:, 2] < 1.53), (np.abs(p[:, 0]) - mantle_open(p[:, 2])) * .92, 9.0)


def mantle_lie(p):
    """Per il pelo dipinto: di traverso e lungo il pelo."""
    s, a = S.cape_way(p)
    return np.stack([a * 2.2 + np.where(p[:, 1] < 0, 0, 5.0), s * .16, np.zeros_like(s)], 1).astype(F)


def mantle_outer(p):
    d = S.cape_core(p) - .004
    if not gown.D:
        return d
    q = mantle_lie(p)
    return d - .0045 * noise(q * V(1, 1.4, 1), .045, 3) - .0022 * noise(q * V(3.5, 1, 1), .04, 7)


def mantle_edge(p):
    neck = egg(p, (0, -.045, 1.62), (.092, .094, .078))
    return np.maximum.reduce([-mantle_rim(p) * .22, -neck, p[:, 2] - 1.60, -mantle_front(p)])


def mantle_paint(p, edge, deep, up):
    """Il sottopelo fra un ciuffo e l'altro: gli stessi colori, in ombra."""
    n = len(p)
    q = mantle_lie(p)
    k = noise(q * V(3.5, 1, 1), .04, 7) * .5 + noise(q * V(1, 1.4, 1), .045, 3) * .5
    c = mix(flat(rgb(50, 36, 26), n), flat(rgb(120, 92, 64), n), smooth(.25, .80, k))
    return mix(c, c * .4, np.clip(deep, 0, .8)), np.ones(n), np.zeros(n), 0


def onto(f, x, z, back=False):
    """Il punto di una superficie davanti (o dietro) a (x, z), e come guarda lì."""
    y = np.linspace(.35, -.05, 1601) if back else np.linspace(-.35, 0, 1401)
    p = np.stack([np.full_like(y, x), y, np.full_like(y, z)], 1).astype(F)
    i = int(np.argmax(f(p) < 0))
    q = p[i:i + 1]
    return q[0].astype(float), slope(f, q, .006)[0].astype(float)


# --- VESTE chiusa davanti dagli alamari ------------------------------------------------------------------------------------------------------

def robe_outer(p):
    x, y, z = p.T
    a, r = angle(p, "COAT")
    pull = .0035 * folds(a + z * 9, 9, 3) * smooth(1.30, 1.18, z)
    drape = .004 * folds(z * 22 + np.abs(x) * 7, 1, 5) * smooth(1.18, 1.26, z) * smooth(.03, .09, np.abs(x))
    placket = np.where(y < -.02, smooth(.0285, .0265, np.abs(x)) * (.0034 + ribs(z)), 0)
    tucked = .010 * smooth(1.112, 1.092, z) * smooth(-.06, -.01, y)
    side = np.where(y < -.02, 9.0, np.abs(x) - .085 - .05 * smooth(1.2, 1.4, z))                # due cuciture sulla schiena
    return tube(p, "COAT", .009, bump=pull + drape + placket - tucked + fuzz(p) - groove(side) + gown.D * .0011 * herring(side, z))


def robe_edge(p):
    x, y, z = p.T
    q = np.stack([np.abs(x), y, z], 1)
    arm = np.where(q[:, 0] > .172, -tube(q, "SLEEVE", -.012, axis=0) - .024 * smooth(-.03, .03, y), -1.0)
    hid = (mantle_rim(p) - .26) * .22                                                      # sotto il mantello non si vede mai
    hid = np.where(y < 0, np.minimum(hid, np.abs(x) - mantle_open(z) - .036), hid)
    return np.maximum.reduce([z - 1.50, 1.085 - .050 * smooth(-.06, -.01, y) - z, arm, hid])


def robe_paint(p, edge, deep, up):
    x, y, z = p.T
    n = len(p)
    c = wool(p, MOSS, MOSS_DARK)
    side = np.where(y < -.02, 9.0, np.abs(x) - .085 - .05 * smooth(1.2, 1.4, z))
    c = mix(c, flat(GOLD, n), herring(side, z) * .9)
    c = np.where(((y < -.02) & (np.abs(x) < .0270))[:, None], knot(c, z, x, .052), c)
    return fabric(c, edge * .8, np.minimum(deep, .30), p)


robe = half(cloth(robe_outer, robe_edge, .008))
TOGGLES = (1.302, 1.238, 1.180)


def _toggles():
    out = []
    for i, z in enumerate(TOGGLES):
        (_, y, _), _ = onto(robe, .004, z)
        out.append((y, z, (-1) ** i))
    return out


TOGGLE_AT = _toggles()


def toggles(p):
    """Alamari: una punta di palco per bottone."""
    out = np.full(len(p), 9.0, F)
    for y, z, s in TOGGLE_AT:
        a, b, c = (-.034 * s, y - .009, z + .004), (.004 * s, y - .0125, z - .002), (.040 * s, y - .009, z + .007)
        out = np.minimum(out, join(limb(p, a, b, .0088, .0080), limb(p, b, c, .0080, .0036), .004))
    return out - gown.D * .0006 * np.sin(p[:, 2] * 2600)


def loops(p):
    """I cappi di corda dei due lati."""
    out = np.full(len(p), 9.0, F)
    for y, z, _ in TOGGLE_AT:
        for s in (-1, 1):
            for w in (-.0055, .0055):
                (_, y2, _), _ = onto_cached(z)
                out = np.minimum(out, limb(p, (.006 * s, y - .0125, z + w * .6), (.052 * s, y2 - .003, z + w), .0036, .0036))
            out = np.minimum(out, ball(p, (.054 * s, onto_cached(z)[0][1] - .004, z), .0085))
    return out


_CACHE = {}


def onto_cached(z):
    if z not in _CACHE:
        _CACHE[z] = onto(robe, .054, z)
    return _CACHE[z]


for _z in TOGGLES:
    onto_cached(_z)


# --- GONNA: la forma del veggente, ricami suoi -----------------------------------------------------------------------------------------------

def skirt_sign(p):
    """I ricami: un palco che sale accanto all'apertura, e palchi in fila sopra l'orlo."""
    z = p[:, 2]
    up, side, seam, along = S.skirt_lines(p)
    tree = np.where(p[:, 1] < -.03, branch(side - .078, z, .425, .80), 9.0)
    row = np.where((side > .125) & (up > .05) & (up < .13), antler_row(along, up - .062), 9.0)
    return np.minimum(tree, row)


def skirt_outer(p):
    z = p[:, 2]
    a, r = angle(p, "ROBE")
    low = smooth(1.08, .45, z)
    f = folds(a, 11, 2) * (.003 + .021 * low) + folds(a, 23, 9) * .004 * low + folds(a, 52, 6) * .0035 * smooth(.97, 1.06, z)
    up, side, seam, along = S.skirt_lines(p)
    trim = np.maximum(smooth(.049, .046, up), smooth(.043, .040, side)) * .0030
    fine = ribs(np.where(side < .043, z, along)) * (trim > .0015)
    if gown.D:
        fine = fine - groove(seam) + gown.D * .0011 * np.maximum(herring(seam, z), smooth(.0028, .0016, skirt_sign(p)))
    room = .007 * smooth(.0, .08, p[:, 1]) * smooth(1.01, .92, z) * smooth(.50, .60, z)
    hid = .011 * smooth(-.004, -.030, outline(*hide_at(p), HIDE)) * smooth(-.05, .02, z - .62)           # sotto la pelle appesa la veste rientra, sennò la buca
    return tube(p, "ROBE", .002, bump=f - .010 * low + trim + room - hid + fuzz(p) + fine)


def skirt_paint(p, edge, deep, up_):
    z = p[:, 2]
    n = len(p)
    up, side, seam, along = S.skirt_lines(p)
    mud = smooth(.54, .34, z + .10 * (fbm(p, .05, 7) - .5))
    dirt = rgb(74, 60, 44)
    c = mix(wool(p, MOSS, MOSS_DARK, .13), flat(dirt, n), mud * .45)
    c = mix(c, flat(GOLD, n), herring(seam, z) * (up > .14) * .85)
    c = mix(c, flat(mix(CREAM[None], GOLD[None], np.array([.35]))[0], n), smooth(.0026, .0016, skirt_sign(p)) * .95)
    c = np.where((up < .047)[:, None], mix(knot(c, along, up - .0245, .045), flat(dirt, n), mud * .38), c)
    c = np.where((side < .0415)[:, None], mix(knot(c, z, side - .021, .041), flat(dirt, n), mud * .28), c)
    return fabric(c, edge, deep, p)


def skirt_unseen(p, n):
    """Il rovescio, e quello che la pelle appesa copre: piegandosi la bucava."""
    return back_of(skirt_outer, S.skirt_edge, .006)(p, n) | ((outline(*hide_at(p), HIDE) < -.030) & (p[:, 2] < 1.075))


# --- PELLE DI CERVO appesa alla cintura ------------------------------------------------------------------------------------------------------
AROUND = .27                                                           # metri per radiante, circa: le forme sulla gonna si disegnano stese
_hide = [(41, 1.115), (47, 1.0), (53, .90), (58, .80), (66, .655), (74, .73), (86, .845), (104, .885), (122, .85), (136, .76), (147, .640), (156, .73), (164, .85), (171, .95), (177, 1.02), (183, 1.05), (186, 1.115)]


def soft(points, times=2, closed=True):
    """Spezzata ammorbidita (Chaikin)."""
    q = np.array(points, float)
    for _ in range(times):
        n = np.roll(q, -1, 0) if closed else q[1:]
        a = q if closed else q[:-1]
        q = np.stack([a * .75 + n * .25, a * .25 + n * .75], 1).reshape(-1, 2) if closed else np.concatenate([q[:1], np.stack([a * .75 + n * .25, a * .25 + n * .75], 1).reshape(-1, 2), q[-1:]])
    return q


HIDE = soft([(np.radians(a) * AROUND, z) for a, z in _hide])


def outline(u, w, poly):
    """Distanza dal contorno di una sagoma: negativa dentro."""
    n = np.roll(poly, -1, 0)
    inside = np.zeros(len(u), bool)
    for (x0, y0), (x1, y1) in zip(poly, n):
        if y0 != y1:
            inside ^= ((y0 > w) != (y1 > w)) & (u < (x1 - x0) * (w - y0) / (y1 - y0) + x0)
    d = strokes(u, w, list(zip(poly, n)))
    return np.where(inside, -d, d).astype(F)


def hide_at(p):
    a, _ = angle(p, "ROBE")
    return np.abs(a) * AROUND, p[:, 2]


def hide_lift(a, z):
    low = smooth(1.08, .45, z)
    return .007 + .022 * low + .004 * np.sin(np.abs(a) * 9 + z * 7) * smooth(1.05, .8, z)


def hide_outer(p):
    a, _ = angle(p, "ROBE")
    z = p[:, 2]
    d = tube(p, "ROBE", 0, bump=hide_lift(a, z))
    if gown.D:
        d = d - .0011 * noise(p * V(1, 1, .22), .0045, 5) + .0006
    return d


def hide_edge(p):
    return np.maximum(outline(*hide_at(p), HIDE), p[:, 2] - 1.10)


def hide_paint(p, edge, deep, up):
    """Pelo raso di daino: fulvo, con la riga scura sul dorso e i pomelli chiari in file."""
    n = len(p)
    u, z = hide_at(p)
    rim = -outline(u, z, HIDE)
    c = mix(flat(DEER, n), flat(DEER_DARK, n), smooth(.35, .75, fbm(p, .09, 4)) * .7)
    c = mix(c, flat(DEER_DARK * .75, n), smooth(.10, .02, np.abs(u - 2.0 * AROUND) - .02) * .55)
    q = np.stack([u, z + .02 * np.sin(u * 14), np.full_like(u, .5)], 1).astype(F)
    grid = np.stack([(q[:, 0] / .040 + .5 * (np.floor(q[:, 1] / .034) % 2)) % 1 - .5, (q[:, 1] / .034) % 1 - .5], 1) * V(.040, .034)
    wob = (noise(q, .02, 3) - .5) * .008
    spots = smooth(.0088, .0058, np.hypot(grid[:, 0] + wob, (grid[:, 1] - wob) * .8)) * smooth(.018, .030, rim) * (noise(q, .036, 9) > .28)
    c = mix(c, flat(rgb(222, 200, 160), n), spots * .85)
    c = mix(c, flat(rgb(196, 164, 118), n), smooth(.016, .002, rim) * .7)
    c = c * (.80 + .40 * noise(p * V(1, 1, .22), .0045, 5))[:, None]
    return mix(c, c * .35, np.clip(deep, 0, .8)), np.full(n, .95), np.zeros(n), 0


# --- TUNICA bruna e STOLA d'oro --------------------------------------------------------------------------------------------------------------

def tunic_paint(p, edge, deep, up):
    n = len(p)
    a, r = angle(p, "TUNIC")
    c = wool(p, BARK, BARK_DARK, .09)
    b = p[:, 2] - S.TUNIC_HEM
    c = mix(c, flat(GOLD, n), np.maximum.reduce([smooth(.0042, .0032, np.abs(b - k)) for k in (.014, .038)]) * .9)
    c = mix(c, flat(CREAM * .9, n), smooth(.0026, .0016, np.abs(b - .026 - .0060 * (np.abs((a * r / .020) % 2 - 1) * 2 - 1))) * .9)
    return fabric(c, edge, deep, p, worn=.3)


def linen_paint(p, edge, deep, up):
    return fabric(wool(p, rgb(168, 146, 108), rgb(126, 104, 76), .07), edge, deep, p, worn=.3)


def stole_sign(p):
    """Tre rune e, in fondo, la testa del cervo: negativo dentro il filo."""
    x, z = p[:, 0], p[:, 2]
    runes = np.min([strokes(x / .030, (z - (.985 - .078 * k)) / .027, RUNES[s]) for k, s in enumerate(("kenaz", "ansuz", "gebo"))], axis=0) * .028 - .0034
    return np.minimum(runes, stag_head(x / .052, (z - .665) / .072) * .056)


def stole_outer(p):
    rim, z = S.stole_rim(p), p[:, 2]
    d = tube(p, "TUNIC", 0, bump=.0175 + S.ahead(p) + .003 * np.sin(z * 17)) - gown.D * (.0018 * smooth(-.0125, -.0105, rim) + .0013 * smooth(.0010, -.0008, stole_sign(p)))
    return d - weave(p, .0024, .0005) - sewn(rim + .0175, z)


def stole_paint(p, edge, deep, up):
    n = len(p)
    rim = S.stole_rim(p)
    c = wool(p, GOLD, GOLD_DARK, .07, .6)
    c = mix(c, flat(UMBER, n), smooth(-.0125, -.0115, rim))
    c = mix(c, flat(CREAM, n), thread(rim + .0062, p[:, 2], .010) * .9)
    c = mix(c, flat(UMBER, n), thread(rim + .0175, p[:, 2]) * .9)
    c = mix(c, flat(UMBER * .85, n), smooth(.0008, -.0006, stole_sign(p)))
    return fabric(c, edge, deep, p, worn=.3)


# --- MANICHE larghe --------------------------------------------------------------------------------------------------------------------------

def bell_outer(p):
    x = p[:, 0]
    a, r = angle(p, "BELL", 0)
    low, end = smooth(.24, .56, x), S.bell_end(p)
    f = folds(a, 7, 4) * .012 * low + .004 * folds(x * 34 + a * .8, 1, 7) * smooth(.21, .27, x) * smooth(.44, .36, x)
    rim = smooth(.0465, .0435, end)
    return tube(p, "BELL", .001, axis=0, bump=f - .005 * low + rim * (.0030 + ribs(a * r)) + fuzz(p) + gown.D * .0011 * smooth(.0026, .0016, antler_row(a * r, end - .058, .088, .044)))


def bell_paint(p, edge, deep, up):
    a, r = angle(p, "BELL", 0)
    end = S.bell_end(p)
    n = len(p)
    c = mix(wool(p, MOSS, MOSS_DARK), flat(mix(CREAM[None], GOLD[None], np.array([.35]))[0], n), smooth(.0024, .0014, antler_row(a * r, end - .058, .088, .044)) * .95)
    return fabric(np.where((end < .045)[:, None], knot(c, a * r, end - .0235, .043), c), edge, deep, p)


# --- CINTURONE e quello che ci pende ---------------------------------------------------------------------------------------------------------
PLATE = .098                                                           # passo delle placche di bronzo
_SIGNS = ("kenaz", "ansuz", "gebo", "naudiz", "perth")


def belt_uv(p):
    q = S.tilt(p, .045)
    a, r = angle(q, "COAT")
    return q, np.abs(a) * (r + .02), q[:, 2] - 1.127


def belt_plate(s, w):
    """Placche col segno: distanza dal bordo (negativa dentro) e dalla runa."""
    k = np.floor(s / PLATE)
    u = s - (k + .5) * PLATE
    d = np.maximum(np.abs(u) - .021, np.abs(w) - .026)
    sign = np.full(len(s), 9.0, F)
    for i, name in enumerate(_SIGNS):
        j = k % 5 == i
        if j.any():
            sign[j] = strokes(u[j] / .017, w[j] / .017, RUNES[name]) * .017
    return d, sign


def belt(p):
    q, s, w = belt_uv(p)
    d, sign = belt_plate(s, w)
    fine = 0
    if gown.D:
        fine = .0030 * smooth(.0008, -.0008, d) - .0016 * smooth(.0024, .0012, sign) + .0014 * smooth(-.0050, -.0030, d) * (d < 0) + .0018 * plait(s, w, .032, .060) * smooth(.004, .008, d) + .0016 * smooth(.0375, .0390, np.abs(w))
    out = tube(q, "COAT", .021, bump=fine)
    return np.maximum.reduce([out, -out - .010, np.abs(w) - .042]) - .0015


def bronze(p, edge, deep, worn=1.0):
    n = len(p)
    c = mix(flat(rgb(146, 104, 52), n), flat(rgb(104, 72, 38), n), fbm(p, .02, 2))
    c = mix(c, c * .30, np.clip(deep * 1.3, 0, .85))
    return mix(c, flat(rgb(222, 180, 104), n), np.clip(edge * 1.5, 0, 1) * .8 * worn), np.full(n, .42), np.full(n, .60)


def belt_paint(p, edge, deep, up):
    _, s, w = belt_uv(p)
    d, sign = belt_plate(s, w)
    c, r, m, g = leather(rgb(84, 55, 37), rgb(58, 39, 28), rgb(152, 110, 72), .68)(p, edge, deep, up)
    k = smooth(.004, .008, d) * smooth(.0185, .0170, np.abs(w))
    c = mix(c, c * (.40 + .95 * plait(s, w, .032, .060))[:, None], k)
    b, br, bm = bronze(p, np.maximum(edge, smooth(-.0045, -.0020, d) * .6), np.maximum(deep, smooth(.0024, .0012, sign)))
    t = smooth(.0006, -.0006, d)
    return mix(c, b, t), r + (br - r) * t, m + (bm - m) * t, 0


def medal(p, at, n, big, up=(0, 0, 1.0)):
    """Assi di un tondo appoggiato in `at` che guarda verso `n`: di traverso, su, fuori."""
    n = np.asarray(n, float) / np.linalg.norm(n)
    side = np.cross(n, up)
    side /= -np.linalg.norm(side)
    top = np.cross(side, n) * -1
    top = top if top[2] > 0 else -top
    q = p - V(*at)
    return q @ V(*side), q @ V(*top), q @ V(*n)


def disc(u, w, h, big, thick=.0045):
    r = np.hypot(u, w)
    return np.minimum(np.maximum(r - big, np.abs(h) - thick), np.hypot(r - big + .003, h - thick * .8) - .0040)


BUCKLE = ((0, -.057 - .127 - .0255, 1.127), (0, -1.0, .06))


def buckle(p):
    """La fibbia: un tondo di bronzo con la testa di cervo a sbalzo."""
    u, w, h = medal(p, *BUCKLE, .05)
    d = disc(u, w, h, .056, .005)
    if gown.D:
        head = stag_head(u / .034, (w + .001) / .034) * .034
        d = d - .0030 * smooth(.0014, -.0016, head) * (h > 0) - .0010 * (np.sin(np.arctan2(u, w) * 28) > 0) * smooth(.0440, .0455, np.hypot(u, w)) * smooth(.0515, .0500, np.hypot(u, w))
    return d


def buckle_paint(p, edge, deep, up):
    u, w, h = medal(p, *BUCKLE, .05)
    head = stag_head(u / .034, (w + .001) / .034) * .034
    r = np.hypot(u, w)
    c, ro, m = bronze(p, edge, deep)
    field = smooth(.0445, .0430, r) * smooth(-.0004, .0012, head)
    c = mix(c, c * .36, field)                                                          # il fondo è annerito: la testa si legge da lontano
    c = mix(c, flat(rgb(226, 188, 116), len(p)), smooth(.0002, -.0012, head) * .55)
    return c, ro, m, 0


def _hang(deg, z, g):
    at, ax = face_on("ROBE", deg, z, g)
    return at.astype(F), ax.astype(F)


TINES = [(36, .955, .082, 8), (43, .905, .100, -7), (50, .960, .074, 10)]              # punte di palco appese: gradi, quota, lunghezza, storte di


def tines(p):
    out = np.full(len(p), 9.0, F)
    for deg, z, long, twist in TINES:
        at, ax = _hang(deg, z, .030)
        q = (p - at) @ ax
        t = np.sin(np.radians(twist))
        a, b, c = (0, 0, .012), (t * long * .5, .006, -long * .5), (t * long * 1.6, -.002, -long)
        out = np.minimum(out, join(limb(q, a, b, .0122, .0098), limb(q, b, c, .0098, .0026), .004) - gown.D * .0007 * np.sin(np.arctan2(q[:, 0], q[:, 1]) * 9))
    return out


def tine_ties(p):
    out = np.full(len(p), 9.0, F)
    for deg, z, _, _ in TINES:
        at, ax = _hang(deg, z, .030)
        out = np.minimum(out, limb(p, spot("ROBE", deg, 1.085, .018), tuple(at + ax @ V(0, 0, .010)), .0036, .0036))
        q = (p - at) @ ax
        out = np.minimum(out, np.maximum(np.hypot(q[:, 0], q[:, 1]) - .0125, np.abs(q[:, 2] - .008) - .0050))
    return out


HORN = [(-.052, .020, .066, .0075), (-.030, .030, .020, .0150), (.000, .034, -.012, .0215), (.040, .034, -.020, .0275), (.078, .030, -.004, .0320)]      # di traverso, fuori, su, raggio: la punta in alto davanti, la bocca dietro


def _horn(p):
    at, ax = _hang(-60, .960, .028)
    return (p - at) @ ax * V(-1, 1, 1)


def horn(p):
    """Il corno con l'esca accesa: chi veglia il fuoco se lo porta dietro."""
    q = _horn(p)
    out = np.full(len(p), 9.0, F)
    for a, b in zip(HORN[:-1], HORN[1:]):
        out = join(out, limb(q, a[:3], b[:3], a[3], b[3]), .008)
    mouth = (q - V(.078, .030, -.004)) @ V(.93, 0, .37)
    return np.maximum(out, mouth) - gown.D * .0009 * fbm(q * V(.4, 1, 1), .006, 3)


def horn_metal(p):
    q = _horn(p)
    way = V(.93, 0, .37)
    mouth = (q - V(.078, .030, -.004)) @ way
    r = np.linalg.norm(q - V(.078, .030, -.004) - mouth[:, None] * way, axis=1)
    out = np.maximum(r - .0355, np.abs(mouth + .006) - .0085)                              # il tappo
    out = np.minimum(out, np.maximum(r - .020, np.abs(mouth - .005) - .005))
    out = np.minimum(out, ball(q, (-.053, .020, .070), .0115))
    mid = (q - V(.008, .034, -.014)) @ V(.98, 0, -.2)
    r2 = np.linalg.norm(q - V(.008, .034, -.014) - mid[:, None] * V(.98, 0, -.2), axis=1)
    return np.minimum(out, np.maximum(r2 - .0265, np.abs(mid) - .0055))


def horn_strap(p):
    at, ax = _hang(-60, .960, .028)
    w = lambda x, y, z: tuple(at + ax @ V(-x, y, z))
    out = limb(p, spot("ROBE", -52, 1.09, .018), w(-.044, .026, .052), .0050, .0045)
    return np.minimum(out, limb(p, spot("ROBE", -68, 1.09, .018), w(.066, .030, .030), .0050, .0045))


def horn_paint(p, edge, deep, up):
    n = len(p)
    q = _horn(p)
    t = np.clip((q[:, 0] + .05) / .13, 0, 1)
    c = mix(flat(rgb(48, 38, 32), n), flat(rgb(170, 140, 96), n), smooth(.15, .85, t + .35 * (fbm(q * V(.35, 1, 1), .012, 4) - .5)))
    c = mix(c, c * .35, np.clip(deep, 0, .8))
    return mix(c, flat(rgb(214, 190, 146), n), np.clip(edge * .8, 0, .5)), np.full(n, .38), np.zeros(n), 0


_OUT = _hang(70, 1.0, .034)[1][:, 1]


def pouch(p):
    return S.pouch(p - _OUT * V(.016, .016, .016) - V(-.012, .040, 0))


def pouch_tie(p):
    return S.pouch_tie(p - _OUT * V(.016, .016, .016) - V(-.012, .040, 0))


# --- FERMAGLI del mantello e catena d'ambra --------------------------------------------------------------------------------------------------
mantle = half(cloth(mantle_outer, mantle_edge, .009))
CLASP_Z = 1.405
CLASP, CLASP_N = onto(mantle, float(mantle_open(CLASP_Z)) + .022, CLASP_Z)
CLASP = CLASP + CLASP_N * .024                                         # sopra il pelo, non dentro


def clasp(p):
    u, w, h = medal(p, CLASP, CLASP_N, .03)
    r, a = np.hypot(u, w), np.arctan2(u, w)
    d = disc(u, w, h, .030, .0045)
    d = np.minimum(d, np.hypot(r - .0150, h - .0045) - .0030)
    return d - gown.D * .0012 * (np.sin(a * 11) > 0) * smooth(.017, .019, r) * smooth(.027, .025, r)


def clasp_gem(p):
    u, w, h = medal(p, CLASP, CLASP_N, .03)
    return (np.sqrt((u / .0125) ** 2 + (w / .0125) ** 2 + ((h - .0040) / .0085) ** 2) - 1) * .009


def _chain():
    """Due giri di grani d'ambra fra i fermagli: la linea, a che punto si è, quale giro."""
    lines, runs, which = [], [], []
    for k, sag in enumerate((.040, .078)):
        x = np.linspace(0, CLASP[0], 60)
        z = CLASP[2] - .012 - sag * (1 - (x / CLASP[0]) ** 2)
        y = np.array([onto(robe, float(i), float(j))[0][1] for i, j in zip(x, z)]) - .0125
        t = smooth(.7, 1.0, x / CLASP[0])
        y = y * (1 - t) + (CLASP[1] - .002) * t
        line = np.stack([x, y, z], 1)
        run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))])
        at = np.arange(0, run[-1], .001)
        lines.append(np.stack([np.interp(at, run, line[:, i]) for i in range(3)], 1))
        runs.append(at)
        which.append(np.full(len(at), k))
    return cKDTree(np.concatenate(lines)), np.concatenate(runs).astype(F), np.concatenate(which)


CHAIN, CHAIN_RUN, CHAIN_ROW = _chain()


def chain_at(p):
    far, i = CHAIN.query(np.stack([np.abs(p[:, 0]), p[:, 1], p[:, 2]], 1))
    n = np.round(CHAIN_RUN[i] / .0170).astype(int)
    size = np.where((n == 0) & (CHAIN_ROW[i] == 1), .0125, .0076)
    return np.minimum(np.hypot(far, CHAIN_RUN[i] - n * .0170) - size, far - .0018), n + CHAIN_ROW[i], far


def chain(p):
    d, _, far = chain_at(p)
    return d if gown.D else far - .0066


def chain_paint(p, edge, deep, up):
    d, k, far = chain_at(p)
    n = len(p)
    a, ar, am, _ = S.amber(p, edge, deep, up)
    c = np.where((k % 3 == 2)[:, None], flat(rgb(196, 178, 138), n), a)
    c = mix(c, c * .25, np.clip(deep * 1.1, 0, .8))
    line = smooth(.0045, .0030, far)
    return mix(c, flat(UMBER * .7, n), line), np.where(line > .5, .9, .22), np.zeros(n), 0


# --- CAPPUCCIO, corona di cuoio e PALCHI -----------------------------------------------------------------------------------------------------
FACE_Z, FACE_W = S.FACE_Z, S.FACE_W


def hood_base(p):
    x, y, z = p.T
    a, _ = angle(p, "HOOD")
    back = smooth(.6, 2.2, np.abs(a))
    drape = .009 * folds((z - np.abs(x) * .3) * 24 + a * a * .20, 1, 21) * back * smooth(1.74, 1.66, z) * smooth(1.50, 1.56, z)
    cowl = (.017 - .012 * back) * folds(z * 50 + np.cos(a) * 1.8, 1, 5) * smooth(1.60, 1.572, z)
    d = both(tube(p, "HOOD", .004 - .030 * smooth(1.70, 1.80, z), bump=drape + cowl), z - 1.80, .06)
    d = join(d, both(S.cape_core(p) - .015 - cowl * .5 * smooth(1.49, 1.52, z), z - 1.625, .03), .05)
    d = join(d, egg(p, (0, -.027, 1.745), (.112, .134, .132)), .06)
    d = join(d, egg(p, (0, -.112, 1.725), (.100, .068, .118)), .05)
    return join(d, limb(p, (0, .030, 1.842), (0, .098, 1.800), .040, .022), .05)                               # una punta corta, che pende appena dietro


BAND = .056
OPENING = Opening(hood_base, FACE_Z, FACE_W, BAND, .042)
rim, face = OPENING.rim, OPENING.hole


def crown_way(p):
    """Quota sopra il piano della corona, che dietro scende, e quanto si è avanti attorno alla testa."""
    return p[:, 2] - 1.812 + .30 * (p[:, 1] + .03), np.arctan2(p[:, 0], -(p[:, 1] + .03)) * .125


def hood_seam(p, far):
    return np.where((far > BAND + .025) & (p[:, 2] > 1.60), np.abs(p[:, 0]), 9.0)


def hood_low(p):
    return S.hood_low(p)


def hood_outer(p):
    x, y, z = p.T
    d = hood_base(p)
    far, run = rim(p)
    b = smooth(.0225, .0200, np.abs(far - BAND))
    if not gown.D:
        return d - b * .0030
    seam = hood_seam(p, far)
    return d - b * (.0030 + ribs(run)) - fuzz(p) + groove(seam) - gown.D * .0011 * np.maximum(herring(seam * np.sign(x + 1e-6), S.crown(p)), S.hood_hem(p))


def hood_edge(p):
    return np.maximum(-face(p), -S.hood_low(p))


def hood_paint(p, edge, deep, up):
    x, y, z = p.T
    n = len(p)
    far, run = rim(p)
    c = wool(p, MOSS, MOSS_DARK, .08)
    c = mix(c, flat(GOLD, n), np.maximum(herring(hood_seam(p, far), S.crown(p)), S.hood_hem(p)) * .9)
    c = np.where((np.abs(far - BAND) < .0215)[:, None], knot(c, run, far - BAND, .042), c)
    lining = mix(flat(rgb(132, 98, 66), n), flat(rgb(90, 64, 44), n), noise(p, .0035, 8))
    return fabric(mix(c, lining, smooth(-.0008, -.0035, hood_base(p)) * smooth(.010, .025, S.hood_low(p)) * smooth(.17, .12, far)), edge, deep, p)


def crown_band(p):
    """La corona: una striscia di cuoio attorno al cappuccio, coi punti e le borchie."""
    w, s = crown_way(p)
    d = hood_base(p) - .0055
    out = np.maximum.reduce([d, -d - .009, np.abs(w) - .0165]) - .0010
    if gown.D:
        stud = np.hypot((s / .030) % 1.0 * .030 - .015, w)
        out = out - .0026 * np.sqrt(np.maximum(1 - (stud / .0062) ** 2, 0)) - sewn(np.abs(w) - .0125, s, .009)
    return out


def crown_paint(p, edge, deep, up):
    w, s = crown_way(p)
    c, r, m, g = leather(rgb(92, 60, 40), rgb(62, 42, 30), rgb(158, 114, 74), .68)(p, edge, deep, up)
    t = smooth(.0066, .0058, np.hypot((s / .030) % 1.0 * .030 - .015, w))
    b, br, bm = bronze(p, edge + .3, deep)
    c = mix(c, flat(rgb(176, 138, 88), len(p)), thread(np.abs(w) - .0125, s, .009) * .8)
    return mix(c, b, t), r + (br - r) * t, m + (bm - m) * t, 0


def _front():
    """In mezzo alla fascia, sulla fronte."""
    at = np.asarray(OPENING.line.data)[:1].astype(F)
    n = slope(hood_base, at, .006)[0].astype(float)
    return at[0] + n * .009, n


FRONT, FRONT_N = _front()


def jewel(p):
    """Il tondo sulla fronte."""
    u, w, h = medal(p, FRONT, FRONT_N, .03)
    r, a = np.hypot(u, w), np.arctan2(u, w)
    return disc(u, w, h, .0255, .0045) - gown.D * .0012 * (np.sin(a * 10) > 0) * smooth(.0155, .0170, r) * smooth(.0230, .0215, r)


def jewel_gem(p):
    u, w, h = medal(p, FRONT, FRONT_N, .03)
    return (np.sqrt((u / .0135) ** 2 + (w / .0135) ** 2 + ((h - .0045) / .0095) ** 2) - 1) * .010


BEAM = [(.078, -.050, 1.842, .0190), (.112, -.026, 1.905, .0172), (.176, .022, 1.968, .0160), (.232, .048, 2.040, .0146), (.250, .040, 2.118, .0124), (.240, .012, 2.186, .0090), (.222, -.018, 2.232, .0042)]
SPIKES = [[(.090, -.044, 1.866, .0138), (.104, -.118, 1.876, .0112), (.112, -.168, 1.918, .0078), (.112, -.184, 1.962, .0034)],                         # oculare
          [(.150, .004, 1.944, .0126), (.190, -.056, 1.956, .0100), (.208, -.092, 1.998, .0066), (.208, -.102, 2.034, .0034)],                          # ago
          [(.232, .048, 2.042, .0126), (.282, .006, 2.074, .0100), (.304, -.022, 2.120, .0064), (.306, -.030, 2.156, .0034)],                           # mediano
          [(.248, .034, 2.128, .0106), (.284, .040, 2.180, .0074), (.296, .032, 2.226, .0034)]]                                                          # corona
_K = .88                                                               # grandi abbastanza da leggersi dall'alto, non da coprire chi sta dietro
_small = lambda line: [(*(np.array(BEAM0) + (np.array(q[:3]) - BEAM0) * _K), q[3] * .96) for q in line]
BEAM0 = BEAM[0][:3]
BEAM, SPIKES = _small(BEAM), [_small(l) for l in SPIKES]
TIPS = np.array([BEAM[-1][:3]] + [s[-1][:3] for s in SPIKES], F)


def antler(p):
    out = np.full(len(p), 9.0, F)
    for line in (BEAM, *SPIKES):
        for a, b in zip(line[:-1], line[1:]):
            out = join(out, limb(p, a[:3], b[:3], a[3], b[3]), .006 if line is BEAM else .009)
    base = limb(p, (.074, -.053, 1.833), (.084, -.046, 1.853), .0265, .0255)                # la rosa, alla base
    if gown.D:
        base = base - .0030 * noise(p, .010, 2)
        out = out - .0024 * (noise(p * V(1, 1, .30), .0075, 4) - .5) - .0016 * (fbm(p, .018, 6) - .5)
    return join(out, base, .004)


def antler_paint(p, edge, deep, up):
    n = len(p)
    q = np.stack([np.abs(p[:, 0]), p[:, 1], p[:, 2]], 1)
    tip = np.min(np.linalg.norm(q[:, None] - TIPS[None], axis=2), axis=1)
    c = mix(flat(rgb(120, 90, 62), n), flat(rgb(84, 60, 42), n), smooth(.35, .7, fbm(p * V(1, 1, .4), .025, 6)))
    c = mix(c, flat(rgb(214, 196, 158), n), smooth(.105, .012, tip) * .92)
    c = mix(c, flat(rgb(178, 150, 112), n), np.clip(edge * 1.1, 0, .6))
    return mix(c, flat(rgb(40, 29, 22), n), np.clip(deep * 1.4, 0, .85)), np.full(n, .62), np.zeros(n), 0


def lash(p):
    """La legatura di cuoio che tiene il palco alla corona."""
    out = np.full(len(p), 9.0, F)
    a, b = V(*BEAM[0][:3]), V(*BEAM[1][:3])
    way = (b - a) / np.linalg.norm(b - a)
    h = (p - a) @ way
    r = np.linalg.norm(p - a - h[:, None] * way, axis=1)
    for k in (.026, .037, .048):
        out = np.minimum(out, np.hypot(r - .0190, h - k - .003 * np.sin(np.arctan2(p[:, 0] - a[0], p[:, 1] - a[1]))) - .0052)
    return out


# --- BRAGHE ----------------------------------------------------------------------------------------------------------------------------------

def trousers_paint(p, edge, deep, up):
    n = len(p)
    k, quilt = S.knee(p)
    a, _ = angle(p, "LEG")
    c = wool(p, rgb(84, 70, 54), rgb(60, 51, 41), .09)
    c = mix(c, flat(DEER * .82, n), smooth(.001, -.001, k))
    c = mix(c, flat(CREAM * .85, n), np.maximum(thread(k + .008, p[:, 0] + p[:, 2]), thread(np.where(p[:, 2] < .90, np.abs(a - 1.45) * .08, 9.0) - .008, p[:, 2]) * .7) * .9)
    c = mix(c, flat(GOLD_DARK, n), smooth(1.086, 1.090, p[:, 2]))
    fold, wound = S.puttee(p)
    c = mix(c, wool(p, rgb(150, 124, 86), rgb(112, 90, 62), .05) * (.62 + .38 * smooth(0, .12, fold))[:, None], wound)
    return fabric(c, edge, deep, p, worn=.4)


# --- STIVALI (il sinistro): pelle, corda incrociata, risvolto di pelo -------------------------------------------------------------------------

def lacing(p):
    """La corda incrociata sul gambale: distanza dal filo."""
    a, _ = angle(p, "BOOT")
    z = p[:, 2]
    t = (z - .13) / .088
    d = np.minimum.reduce([np.abs((a / np.pi - t + k + .5) % 2 - 1) for k in (0,)] + [np.abs((a / np.pi + t + .5) % 2 - 1)])
    d = d * .052
    ring_ = np.minimum(np.abs(z - .13), np.abs(z - .395))
    return np.where((z > .12) & (z < .405), np.minimum(np.where((z > .13) & (z < .395), d, 9.0), ring_), 9.0)


# pianta della scarpa (il sinistro, mm): avanzamento, centro, larghezza, altezza del collo. Larga come il piede vero, punta tonda e più lunga dal lato dell'alluce
FOOT = np.array([(-204, 157, 14, 30), (-200, 157, 42, 33), (-190, 160, 66, 38), (-172, 164, 86, 44), (-148, 168, 100, 51), (-118, 170, 104, 60), (-85, 171, 101, 74), (-50, 170, 91, 97), (-15, 168, 84, 122), (25, 167, 83, 140),
                 (60, 164, 78, 140), (80, 162, 62, 140), (90, 161, 36, 140), (93, 161, 10, 140)], float) / 1000
_way = np.linspace(FOOT[0, 0], FOOT[-1, 0], 70)
_plan = [np.interp(_way, FOOT[:, 0], FOOT[:, i]) for i in (1, 2)]
PLAN = soft(np.concatenate([np.stack([_plan[0] - _plan[1] / 2, _way], 1), np.stack([_plan[0] + _plan[1] / 2, _way], 1)[::-1]])[::2], 1)
_NEAR_PLAN = cKDTree(np.concatenate([np.linspace(a, b, 12, endpoint=False) for a, b in zip(PLAN, np.roll(PLAN, -1, 0))]))


def plan(p):
    """Distanza dal contorno della pianta: negativa dentro."""
    y = np.clip(p[:, 1], FOOT[0, 0], FOOT[-1, 0])
    inside = (np.abs(p[:, 0] - np.interp(y, _way, _plan[0])) < np.interp(y, _way, _plan[1]) / 2) & (y == p[:, 1])
    d = _NEAR_PLAN.query(p[:, :2])[0].astype(F)
    return np.where(inside, -d, d)


def foot(p, wider=0.0):
    x, y, z = p.T
    top = np.interp(y, FOOT[:, 0], FOOT[:, 3]).astype(F) - .10 * np.maximum(x - .168, 0)                                  # dal lato del mignolo più bassa
    d = plan(p) - wider
    k = np.interp(y, [-.20, -.12, -.04], [.024, .030, .040]).astype(F)
    u, w = d + k, z - top + k
    return np.hypot(np.maximum(u, 0), np.maximum(w, 0)) + np.minimum(np.maximum(u, w), 0) - k


def vamp(p):
    """La cucitura arricciata che gira sopra le dita: distanza dalla riga, solo davanti."""
    return np.where((p[:, 1] < -.055) & (p[:, 2] > .024) & (p[:, 2] < .105), plan(p) + .024, 9.0)


def boot(p):
    x, y, z = p.T
    a, r = angle(p, "BOOT")
    crease = .005 * folds(z * 95 + 1.2 * np.cos(a), 1, 4) * smooth(.07, .11, z) * smooth(.24, .15, z) + .003 * folds(z * 40 + np.sin(a), 1, 9) * smooth(.18, .26, z) * smooth(.42, .34, z)
    d = join(np.maximum(tube(p, "BOOT", 0, bump=crease), .060 - z), foot(p) - .0025 * folds(y * 130 + x * 14, 1, 5) * smooth(-.125, -.105, y) * smooth(-.045, -.070, y) * smooth(.035, .055, z), .035)
    d = d - .0055 * smooth(.040, .046, z - .385) - gown.D * .0010 * fbm(p, .012, 6)
    if gown.D:
        v = vamp(p)
        pleat = .0011 * (.5 + .5 * np.sin(np.arctan2(x - .167, -(y + .10)) * 58)) * smooth(-.002, .003, v) * smooth(.017, .008, v) * (v < 1)               # le grinze della pelle raccolta nella cucitura
        d = d - .0042 * np.sqrt(np.maximum(1 - (lacing(p) / .0062) ** 2, 0)) + .0014 * smooth(.016, .007, lacing(p)) + groove(v, .0022, .0018) - pleat - sewn(z - .031, y + x)
    return np.maximum.reduce([d, z - .468, .012 - z])


def sole(p):
    """Suola di cuoio col bordo cucito, più alta sotto il tallone e appena vuota nell'arco."""
    y, z = p[:, 1], p[:, 2]
    arch = .0055 * smooth(-.075, -.040, y) * smooth(.030, .018, y)
    d = np.maximum(plan(p) - .0045, np.maximum(arch - z, z - .019))
    return d - sewn(np.where(z > .015, plan(p) - .0005, 9.0), y + p[:, 0], .009)


def boot_paint(p, edge, deep, up):
    x, y, z = p.T
    n = len(p)
    c, r, m, g = leather(rgb(104, 73, 50), rgb(72, 51, 37), rgb(164, 126, 86))(p, edge, deep, up)
    v = vamp(p)
    c = mix(c, c * .55, smooth(.0030, .0012, np.abs(v)))
    c = mix(c, flat(rgb(196, 170, 124), n), thread(v - .0035, y + x, .010) * .7)
    cord = lacing(p)
    c = mix(c, flat(rgb(182, 150, 100), n) * (.70 + .5 * noise(p, .004, 3))[:, None], smooth(.0060, .0048, cord))
    c = mix(c, flat(rgb(196, 170, 124), n), thread(z - .031, y + x) * .85)
    c = mix(c, flat(rgb(60, 43, 31), n), smooth(.418, .430, z))                                # sotto il risvolto di pelo
    return mix(c, flat(rgb(80, 64, 46), n), smooth(.11, .02, z + .05 * fbm(p, .04, 2)) * .45), r, m, g


# --- GUANTI (il sinistro) e BRACCIALE --------------------------------------------------------------------------------------------------------

def patch(p):
    d, _ = S.patch(p)
    x, y, z = p.T
    return d, np.where(z > 1.462, stag_head((y - .003) / .019, (.806 - x) / .023) * .021, .1)


def glove(p):
    d = gown.glove(p) + gown.D * .0007 * fbm(p, .010, 6)
    if gown.D:
        k, sign = patch(p)
        d = d - .0016 * smooth(.0010, -.0010, k) - .0008 * smooth(.0008, -.0006, sign) - sewn(k + .0040, np.arctan2(p[:, 1] - .003, p[:, 0] - .803) * .03, .009)
    return np.maximum(d, .578 - p[:, 0])


def glove_paint(p, edge, deep, up):
    c, r, m, g = leather(rgb(92, 66, 47), rgb(66, 47, 36), rgb(150, 114, 80))(p, edge, deep, up)
    k, sign = patch(p)
    n = len(p)
    c = mix(c, c * V(.62, .60, .58), smooth(.0010, -.0010, k))
    c = mix(c, flat(rgb(190, 164, 120), n), thread(k + .0040, np.arctan2(p[:, 1] - .003, p[:, 0] - .803) * .03, .009) * .85)
    return mix(c, flat(rgb(214, 176, 104), n), smooth(.0006, -.0006, sign)), r, m, g


ARM = (.590, .704)


def vambrace(p):
    """Bracciale di cuoio con un palco sbalzato sul dorso, allacciato di sotto."""
    x = p[:, 0]
    a, r = angle(p, "GLOVE", 0)
    side = np.abs(a - np.pi / 2)                                                             # 0 sul dorso
    side = np.minimum(side, 2 * np.pi - side)
    fine = 0
    if gown.D:
        lace = np.abs(np.abs(((x - ARM[0]) / .024) % 1 - .5) * 2 - (np.pi - side) / .55) * .012
        fine = .0022 * smooth(.0034, .0016, branch((a - np.pi / 2) * r, x, .606, .694, .030)) + sewn(np.abs(side - 1.05) * r - .002, x, .009) + .0024 * np.where(np.pi - side < .55, smooth(.0034, .0018, lace), 0)
    rims = smooth(.0095, .0080, np.minimum(np.abs(x - ARM[0] - .008), np.abs(x - ARM[1] + .008)))
    d = tube(p, "GLOVE", .0085, axis=0, bump=.0026 * rims + fine)
    return np.maximum.reduce([d, ARM[0] - x, x - ARM[1]])


def vambrace_paint(p, edge, deep, up):
    x = p[:, 0]
    n = len(p)
    a, r = angle(p, "GLOVE", 0)
    side = np.abs(a - np.pi / 2)
    side = np.minimum(side, 2 * np.pi - side)
    c, ro, m, g = leather(rgb(112, 74, 46), rgb(76, 50, 34), rgb(172, 124, 78), .66)(p, edge, deep, up)
    c = mix(c, flat(rgb(206, 160, 90), n), smooth(.0030, .0018, branch((a - np.pi / 2) * r, x, .606, .694, .030)) * .8)
    lace = np.abs(np.abs(((x - ARM[0]) / .024) % 1 - .5) * 2 - (np.pi - side) / .55) * .012
    c = mix(c, flat(rgb(182, 150, 100), n), np.where(np.pi - side < .55, smooth(.0032, .0020, lace), 0) * .9)
    b, br, bm = bronze(p, edge, deep)
    t = smooth(.0092, .0084, np.minimum(np.abs(x - ARM[0] - .008), np.abs(x - ARM[1] + .008)))
    return mix(c, b, t), ro + (br - ro) * t, m + (bm - m) * t, 0


# --- PELO: ciuffi veri sul mantello, frange sui bordi (tools/wear_3dbuilds/pelt.py e fur_cards.py) -------------------------------------------

class Skin:
    """La superficie di una forma, per il pettine di pelt.py (millimetri)."""

    def __init__(self, f):
        self.f = f

    def near(self, points, normals=None, soft=5.):
        p = (np.asarray(points, float) / 1000).astype(F)
        q = p.copy()
        for _ in range(4):
            n = slope(self.f, q, .010)
            q = q - n * self.f(q)[:, None]
        return q.astype(float) * 1000, slope(self.f, q, .010).astype(float), np.linalg.norm(q - p, axis=1) * 1000


def furs():
    sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "wear_3dbuilds"))
    import pelt
    skin = Skin(half(mantle_outer))
    ramp = lambda x, a, b: np.clip((x - a) / (b - a), 0, 1)
    f32 = lambda P: (np.asarray(P) / 1000).astype(F)

    def way(P, N):
        x, front = P[:, 0], P[:, 1] < -40
        a = np.abs(x)
        return np.c_[np.sign(x) * (np.where(front, .10, .22) * np.minimum(a, 110) / 90 + np.where(front, 1.8, 2.2) * ramp(a, 135, 225)), 0 * x, -1 + 0 * x]

    stop = lambda P, N: (mantle_rim(f32(P)) < .035) | (mantle_front(f32(P)) < .004)
    t = np.radians(np.linspace(14, 180, 84))
    seeds = np.stack([112 * np.sin(t), -26 - 104 * np.cos(t), 1545 - 14 * np.cos(t)], 1)
    C = pelt.comb(skin, seeds, way, stop, step=6, n=70, over=22)
    clear = lambda P: np.where(np.hypot(P[:, 0] - CLASP[0] * 1000, P[:, 2] - CLASP[2] * 1000 - 8) < 34, 0, 1.)           # sul fermaglio niente ciuffi
    under = lambda s, u, P: np.where(S.hood_low(f32(P)) > .024, 0, .66 + .34 * ramp(s, 20, 100)) * np.where(P[:, 1] < -40, clear(P), 1)                # sotto il collo del cappuccio niente ciuffi: lo bucherebbero
    how = dict(strands=4, lift=.17, tints=(("", .70), ("light", .30)))
    pelt.AXES.clear()
    pelt.locks(C, L=84, W=24, every=25, seed=3, size=under, **how)
    z = np.linspace(1500, 1306, 70)                                                         # lungo l'apertura davanti il pelo scavalca il bordo
    edge = np.stack([(mantle_open(z / 1000) + .007) * 1000, np.full_like(z, -230), z], 1)
    edge = np.array([onto(half(mantle_outer), e[0] / 1000, e[2] / 1000)[0] * 1000 for e in edge])
    _, n, _ = skin.near(edge)
    line = [(p, m, V(-.62, 0, -.78)) for p, m in zip(edge, n)]
    pelt.locks(pelt.brim(line, n=22, back=3, drop=.3), L=56, W=22, every=15, seed=8, size=lambda s, u, P: np.where(S.hood_low(f32(P)) > .024, 0, clear(P)), **how)
    pale = lambda P: 1.0 + .34 * np.exp(-((P[:, 0] - 40) / 60) ** 2) * (P[:, 1] < -40)       # la gorgiera chiara del cervo, davanti
    out = [dict(kind="fur", piece="fur_mantle", pair=True, cards=pelt.cards(215, wide=2.5, least=18., tone=pale, need=lambda P: 1 + 2 * np.exp(-((P[:, 0] - 145) / 65) ** 2) * ramp(P[:, 2], 1440, 1500)))]

    def ring_line(name, at, g, n, axis, way, flare):
        """Un giro attorno a un braccio o a una gamba."""
        rows = []
        for a in np.linspace(0, 2 * np.pi, n, endpoint=False):
            ca, cb, w, d = [float(i[0]) for i in T[name](np.array([at]))]
            s, c = np.sin(a), np.cos(a)
            if axis == 2:
                q, o = (ca + (w / 2 + g) * s, cb - (d / 2 + g) * c, at), np.array([s, -c, 0])
                e = np.array([0, 0, way])
            else:
                q, o = (at, ca + (w / 2 + g) * s, cb + (d / 2 + g) * c), np.array([0, s, c])
                e = np.array([way, 0, 0])
            e = e + o * flare
            rows.append([[round(float(v), 4) for v in r] for r in (np.array(q) * 1000, o, e / np.linalg.norm(e))])
        return rows

    out.append(dict(kind="fur", piece="fur_boot", line=ring_line("BOOT", .456, .006, 26, 2, -1, .18), closed=True, pair=True, L=34, roll=12, lift=.42, every=36))
    out.append(dict(kind="fur", piece="fur_arm", line=ring_line("GLOVE", .606, .010, 24, 0, -1, .40), closed=True, pair=True, L=26, roll=9, lift=.45, every=34))
    one = OPENING.fur
    return out + [one("fur_back", -22, (.003, .012), .35, L=29, roll=10, lift=.30, every=14, loose=True),
                  one("fur_face", 34, (.003, .002), .45, L=28, roll=18, lift=.50, every=28, lining=False),
                  one("fur_inner", 150, (.002, .004), .30, L=23, roll=10, lift=.40, every=16, loose=True)]


# --- MATERIALI -------------------------------------------------------------------------------------------------------------------------------
_metal = lambda p, e, d, u: (*bronze(p, e, d), 0)
PAINT = dict(robe=robe_paint, skirt=skirt_paint, hide=hide_paint, tunic=tunic_paint, linen=linen_paint, stole=stole_paint, bell=bell_paint, mantle=mantle_paint, belt=belt_paint, metal=_metal, buckle=buckle_paint,
             gem=S.amber, chain=chain_paint, horn=horn_paint, tine=lambda p, e, d, u: antler_paint(p * V(0, 0, 0) + V(.222, -.018, 2.19) + (p % .02), e, d, u), hood=hood_paint, crown=crown_paint, antler=antler_paint,
             trousers=trousers_paint, boot=boot_paint, glove=glove_paint, vambrace=vambrace_paint, purse=leather(rgb(122, 82, 52), rgb(86, 58, 38), rgb(176, 130, 84)),
             thong=leather(rgb(96, 66, 43), rgb(66, 45, 31), rgb(152, 112, 74)), sole=S.PAINT["sole"], twine=lambda p, e, d, u: fabric(wool(p, rgb(188, 150, 92), rgb(136, 100, 58), .03), e, d, p))

# --- PEZZI: forme e materiali, scatola, passo, triangoli, atlante ----------------------------------------------------------------------------
skirt, hide = half(cloth(skirt_outer, S.skirt_edge, .008)), half(cloth(hide_outer, hide_edge, .006))
stole, bell = cloth(stole_outer, S.stole_edge, .007), cloth(bell_outer, S.bell_edge, .008)
hood = half(cloth(hood_outer, hood_edge, S.hood_thick))
PARTS = {
    "robe": ([(robe, "robe")], (0, -.24, 1.02), (.26, .16, 1.52), .005, 230, "coat"),
    "skirt": ([(skirt, "skirt")], (0, -.32, .28), (.39, .30, 1.13), .005, 540, "coat"),
    "hide": ([(hide, "hide")], (0, -.34, .60), (.42, .33, 1.12), .0045, 330, "coat"),
    "tunic": ([(S.tunic, "tunic")], (0, -.27, .53), (.32, -.03, 1.11), .005, 120, "coat"),
    "shirt": ([(half(S.shirt), "linen")], (0, -.22, 1.38), (.15, .09, 1.60), .004, 60, "coat"),
    "under": ([(S.under, "linen")], (.41, -.09, 1.38), (.75, .12, 1.57), .004, 130, "coat"),
    "bell": ([(bell, "bell")], (.15, -.16, 1.28), (.58, .17, 1.60), .005, 380, "coat"),
    "mantle": ([(mantle, "mantle")], (0, -.25, 1.18), (.36, .18, 1.63), .0045, 330, "coat"),
    "belt": ([(half(belt), "belt")], (0, -.23, 1.05), (.23, .12, 1.20), .004, 110, "coat"),
    "buckle": ([(buckle, "buckle")], (-.07, -.24, 1.05), (.07, -.18, 1.20), .003, 130, "coat"),
    "toggles": ([(toggles, "tine"), (loops, "twine")], (-.075, -.24, 1.15), (.075, -.13, 1.33), .0025, 300, "coat"),
    "stole": ([(stole, "stole")], (-.09, -.28, .47), (.09, -.10, 1.13), .004, 170, "coat"),
    "fringe": ([(half(S.fringe), "twine")], (0, -.28, .42), (.08, -.17, .58), .003, 80, "coat"),
    "charms": ([(tines, "tine"), (tine_ties, "thong"), (horn, "horn"), (horn_metal, "metal"), (horn_strap, "thong"), (pouch, "purse"), (pouch_tie, "thong")], (-.40, -.32, .80), (.38, .12, 1.11), .0034, 620, "coat"),
    "clasps": ([(half(clasp), "metal"), (half(clasp_gem), "gem")], (0, -.27, 1.35), (.14, -.13, 1.46), .002, 110, "coat"),
    "chain": ([(chain, "chain")], (-.12, -.27, 1.29), (.12, -.12, 1.42), .0027, 200, "coat"),
    "hood": ([(hood, "hood")], (0, -.26, 1.44), (.24, .20, 1.93), .0045, 760, "helmet"),
    "crown": ([(half(crown_band), "crown")], (0, -.22, 1.74), (.16, .16, 1.90), .0035, 110, "helmet"),
    "jewel": ([(half(jewel), "metal"), (half(jewel_gem), "gem")], (0, -.24, 1.81), (.035, -.14, 1.90), .002, 60, "helmet"),
    "antlers": ([(antler, "antler"), (lash, "thong")], (.03, -.21, 1.79), (.33, .08, 2.26), .0032, 420, "helmet"),
    "gloves": ([(glove, "glove")], (.56, -.11, 1.38), (.96, .09, 1.55), .003, 850, "bracers"),
    "vambrace": ([(vambrace, "vambrace")], (.57, -.07, 1.39), (.72, .11, 1.56), .003, 150, "bracers"),
    "trousers": ([(S.trousers, "trousers")], (0, -.22, .05), (.28, .13, 1.13), .005, 1350, "trousers"),
    "boots": ([(boot, "boot"), (sole, "sole")], (.06, -.26, -.01), (.28, .14, .49), .004, 860, "boots"),
}
UNSEEN = {"under": back_of(S.under_outer, S.under_edge, .015), "robe": back_of(robe_outer, robe_edge), "skirt": skirt_unseen, "hide": back_of(hide_outer, hide_edge, .010), "tunic": S.tunic_unseen,
          "stole": back_of(stole_outer, S.stole_edge, .006), "bell": back_of(bell_outer, S.bell_edge, .006), "mantle": back_of(mantle_outer, mantle_edge, .02), "hood": back_of(hood_outer, hood_edge, .05),
          "trousers": S.trousers_unseen, "gloves": S.glove_unseen, "vambrace": S.wraps_unseen}
ATLASES = {"coat": 1.0, "helmet": 1.0, "bracers": 1.0, "trousers": 1.0, "boots": 1.0}
HALVED = ("robe", "skirt", "hide", "tunic", "shirt", "mantle", "belt", "fringe", "clasps", "hood", "crown", "jewel", "trousers")
MIRRORED = ("under", "bell", "antlers", "gloves", "vambrace", "boots", *HALVED)
DENSITY = {"clasps": 1.6, "chain": 1.4, "buckle": 1.8, "charms": 1.2, "stole": 1.6, "tunic": .55, "under": .6, "shirt": .5, "belt": 1.35, "mantle": .55, "toggles": 1.2, "jewel": 1.8, "crown": 1.3, "hide": .9}
THIN = ("clasps", "chain", "buckle", "charms", "fringe", "stole", "gloves", "vambrace", "shirt", "toggles", "jewel", "antlers", "crown")
FINE = ("clasps", "chain", "buckle", "charms", "stole", "belt", "gloves", "vambrace", "boots", "hood", "toggles", "jewel", "crown", "antlers")
_of = lambda item: [k for k, v in PARTS.items() if v[5] == item]
NEAR = {k: _of(v[5]) for k, v in PARTS.items()}
