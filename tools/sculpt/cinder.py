"""Vestiti del mago, epico («della brace viva», id `cinder`), sulla base `gown.py`: cinque capi, un atlante ciascuno. Tutto in un comando: `bash tools/wear_3dbuilds/outfit.sh cinder`.
L'idea: il mago che si porta addosso il focolare. Lana nera che agli orli è bruciata e nelle crepe arde ancora, scaglie di carbone sulle spalle con la brace sotto, corona di
ferro a lingue di fiamma, stola con le rune accese, un bracierino appeso alla cintura, bronzo e granati. Quello che arde è il quarto valore di ogni materiale (0–1, quanto è
calda la brace): diventa la texture di emissione del capo (outfit_sculpt.py). Le parti che non si distinguono hanno la forma di seer.py e stag.py.
Assi e unità di gown.py; `D` = quanto rilievo fine c'è (0 nella mesh, 1 nella texture)."""
import numpy as np
from scipy.spatial import cKDTree

import gown
import seer as S
import stag as G
from gown import (RUNES, T, Opening, angle, back_of, cloth, fabric, face_on, folds, fuzz, groove, half, herring, leather, plait, ribs, sewn, spot, strokes, thread, tube, weave, wool)
from paint import flat, mix, rgb
from sdf import F, V, ball, cells, egg, fbm, join, limb, noise, slope, smooth
from stag import AROUND, bronze, disc, hide_at, medal, onto, outline, soft

ALSO = (gown, S, G)
SHADE = .36
D = 1.0

COAL, COAL_DARK = rgb(68, 57, 50), rgb(48, 41, 37)                      # lana nera: calda e non troppo scura, sennò la luce del gioco la chiude in un blu notte
BLOOD, BLOOD_DARK = rgb(120, 40, 28), rgb(78, 27, 22)                   # lana rossa sotto
GOLD, GOLD_DARK = rgb(188, 134, 66), rgb(128, 84, 40)                   # filo di bronzo
SOOT = rgb(34, 29, 27)
ASH = rgb(150, 140, 130)


# --- BRACE -----------------------------------------------------------------------------------------------------------------------------------

def hot(t):
    """Il colore della brace da spenta (0) a viva (1)."""
    t = np.clip(t, 0, 1)
    return np.stack([np.interp(t, [0, .35, .7, 1], c) for c in ((.16, .62, .92, 1.0), (.07, .16, .40, .72), (.05, .05, .09, .30))], 1).astype(F)


def lit(c, r, m, heat):
    """Un materiale con sopra la brace."""
    k = np.clip(heat * 2.2, 0, 1)
    return mix(c, hot(heat) * .55, k), r, m * (1 - k), heat


def cracks(p, size, seed=0, wide=.10):
    """Crepe: 1 sul fondo, 0 fuori."""
    q = p + (np.stack([noise(p, size * .8, seed + i) for i in (3, 5, 8)], 1) - .5) * size * .5
    a, b = cells(q, size, seed)
    return smooth(wide, wide * .18, b - a)


def patchy(p, size, seed, low=.42, high=.66):
    """Dove la brace è viva: a chiazze."""
    return smooth(low, high, fbm(p, size, seed, 3))


def burnt(c, r, m, p, much, edge_far, seed=2):
    """Stoffa bruciata: `much` = quanto (0–1), `edge_far` = metri dall'orlo. Diventa carbone screpolato, con la brace nelle crepe e sul filo dell'orlo."""
    n = len(p)
    k = cracks(p, .028, seed, .085)
    char = mix(flat(SOOT, n), flat(rgb(74, 66, 62), n), smooth(.45, .85, noise(p, .010, 6)) * .7)
    c = mix(c, char * (1 - .55 * k)[:, None], smooth(.18, .55, much))
    c = mix(c, flat(ASH, n), smooth(.55, .8, noise(p, .012, 11)) * smooth(.75, 1, much) * .35)            # cenere
    heat = k * smooth(.50, .95, much) * patchy(p, .055, 4, .44, .68) * .80
    heat = np.maximum(heat, smooth(.0075, .0015, edge_far) * patchy(p, .05, 9, .36, .60) * .85)
    return lit(c, r, m, heat)


# --- FIAMME: il disegno di tutto l'outfit ------------------------------------------------------------------------------------------------------
FLAME = soft([(0, -1), (.42, -.92), (.70, -.55), (.66, -.12), (.92, .42), (.52, .16), (.40, .02), (.36, .42), (.10, 1.0), (.02, .55), (-.14, .22), (-.30, .10), (-.50, .30), (-.78, .72), (-.74, .20), (-.86, -.22), (-.66, -.70), (-.40, -.94)], 2)
HEART = soft([(0, -.80), (.30, -.62), (.32, -.30), (.12, .02), (.06, .34), (-.12, .0), (-.34, -.28), (-.28, -.64)], 2)


def flame(u, w, tall):
    """Una fiamma a tre lingue alta `tall`, col cuore vuoto: negativo dentro."""
    k = tall / 2
    return np.maximum(outline(u / k, w / k, FLAME), -outline(u / k, w / k, HEART)) * k


def fire(c, r, m, p, edge, deep, k, up, seed=3):
    """La fiamma incisa: contorno di bronzo a rilievo, dentro la brace screpolata, viva in basso e quasi spenta nelle punte (`up` da 0 a 1)."""
    b, br, bm = bronze(p, edge + .25, deep)
    t = smooth(.0036, .0030, k) * smooth(-.0004, .0002, k)
    c, r, m = mix(c, b, t), r + (br - r) * t, m + (bm - m) * t
    inside = smooth(.0002, -.0006, k)
    c, r, m = mix(c, flat(SOOT * .7, len(p)), inside), r + (.8 - r) * inside, m * (1 - inside)
    v = cracks(p, .013, seed, .16)
    return lit(c, r, m, inside * np.clip(.62 - .55 * up + .42 * v * (1 - .5 * up), 0, 1) * (.65 + .5 * noise(p, .02, 5)) * .85)


def fire_lift(k):
    return .0018 * smooth(.0040, .0028, k) * smooth(-.0008, .0004, k) - .0010 * smooth(.0, -.0010, k)


def waves(along, w, wide, pitch):
    """Fregio di lingue che si inseguono in una fascia (w da -1 a 1): positivo nel bronzo, circa metri."""
    u, d = (along / pitch) % 1.0, np.full(len(along), -9.0, F)
    v = np.clip((w + .95) / 1.80, 0, 1.2)
    for at, tall, wide_ in ((.44, 1.0, .40), (.90, .58, .24), (-.10, .58, .24)):                                  # una lingua alta e una bassa, piegate dalla stessa parte
        k = v / tall
        mid = at + .20 * k ** 1.6 - .13 * np.sin(np.clip(k, 0, 1) * np.pi)
        d = np.maximum(d, np.minimum(wide_ * np.clip(1 - k, 0, 1) ** .72 - np.abs(u - mid), 1 - k))
    heart = np.abs(u - .44 - .20 * v ** 1.6 + .13 * np.sin(np.clip(v, 0, 1) * np.pi)) - .13 * np.clip(1 - v / .55, 0, 1) ** .8
    return np.minimum(d, heart + .02 * (v < .55)) * pitch * .8


def forge(c, along, across, wide):
    """Fascia tessuta: lingue di bronzo su rosso cupo, fra due cordoni."""
    n = len(along)
    w = across / (wide / 2)
    c = mix(c, flat(GOLD, n), smooth(1.03, .99, np.abs(w)))
    c = mix(c, flat(SOOT, n), smooth(.92, .88, np.abs(w)))
    c = mix(c, flat(GOLD * .92, n), smooth(.82, .79, np.abs(w)))
    c = mix(c, flat(BLOOD * .82, n), smooth(.72, .69, np.abs(w)))
    c = mix(c, flat(GOLD * 1.06, n), smooth(-.0003, .0005, waves(along, w, wide * .72, wide * .95)) * (np.abs(w) < .70))
    return c * (.90 + .16 * (np.sin(along * 2100) > 0))[:, None]


def forge_lift(along, across, wide):
    w = across / (wide / 2)
    return .0010 * smooth(-.0003, .0006, waves(along, w, wide * .72, wide * .95)) * (np.abs(w) < .70)


# --- GONNA: orlo bruciato a lingue ---------------------------------------------------------------------------------------------------------------
HEM = .350


def tongues(s, seed=0.0):
    """Quanto un orlo bruciato rientra (0 in punta, 1 nella valle): lingue larghe diverse. `s` in lingue."""
    n = s + .22 * np.sin(s * 2.1 + seed) + .12 * np.sin(s * 5.3 + seed * 2)
    u = np.abs(n % 1.0 - .5) * 2
    return (.62 + .38 * np.sin(np.floor(n) * 2.4 + 1 + seed)) * (.55 * u ** 1.25 + .45 * u ** 3)


def hem_line(p):
    a, _ = angle(p, "ROBE")
    return HEM + .016 * np.cos(a) + .085 * tongues(np.abs(a) * 3.1 + .35) + .006 * (noise(p * V(1, 1, 0), .012, 4) - .5) * gown.D


def skirt_lines(p):
    x, y, z = p.T
    a, r = angle(p, "ROBE")
    seam = np.where(np.abs(a) < 1.56, np.abs(a) - S.SEAMS[0], np.abs(a) - S.SEAMS[1]) * r
    return z - hem_line(p), np.where(y < -.03, np.abs(x) - S.gap(z), 9.0), seam, np.abs(a) * r


def skirt_burn(p, up):
    """Quanto è bruciata: tutta all'orlo, niente un palmo e mezzo più su."""
    return np.clip(1.05 - (up + .13 * (fbm(p, .09, 7) - .5)) / .19, 0, 1)


def skirt_outer(p):
    z = p[:, 2]
    a, r = angle(p, "ROBE")
    low = smooth(1.08, .45, z)
    f = folds(a, 11, 2) * (.003 + .021 * low) + folds(a, 23, 9) * .004 * low + folds(a, 52, 6) * .0035 * smooth(.97, 1.06, z)
    up, side, seam, along = skirt_lines(p)
    trim = smooth(.052, .049, side)
    fine = 0
    if gown.D:
        burn = skirt_burn(p, up)
        fine = trim * (ribs(z) + forge_lift(z, side - .025, .048)) * (burn < .5) - groove(seam) + .0011 * herring(seam, z) - .0024 * cracks(p, .028, 2, .085) * smooth(.35, .7, burn) + .0016 * noise(p, .006, 5) * smooth(.4, .9, burn)
    room = .007 * smooth(.0, .08, p[:, 1]) * smooth(1.01, .92, z) * smooth(.50, .60, z)
    hid = .017 * smooth(-.004, -.030, outline(*hide_at(p), PANELS)) * smooth(-.05, .02, z - .62)
    return tube(p, "ROBE", .002, bump=f - .010 * low + trim * .0030 + room - hid + fuzz(p) + fine)


def skirt_edge(p):
    x, y, z = p.T
    slit = np.where((y > .02) & (z < .86), (.86 - z) * .035 - np.abs(x), -1.0)
    return np.maximum.reduce([(hem_line(p) - z) * .72, z - 1.112, np.where(y < -.03, S.gap(z) - np.abs(x), -1.0), slit])


def skirt_paint(p, edge, deep, up_):
    z = p[:, 2]
    up, side, seam, along = skirt_lines(p)
    c = wool(p, COAL, COAL_DARK, .13)
    c = mix(c, flat(GOLD_DARK, len(p)), herring(seam, z) * .9)
    c = np.where((side < .0495)[:, None], forge(c, z, side - .025, .048), c)
    c, r, m, _ = fabric(c, edge, deep, p)
    return burnt(c, r, m, p, skirt_burn(p, up), up * .7)


def skirt_unseen(p, n):
    return back_of(skirt_outer, skirt_edge, .006)(p, n) | ((outline(*hide_at(p), PANELS) < -.030) & (p[:, 2] < 1.075))


# --- LEMBI a scaglie sui fianchi: cuoio nero, orlo di bronzo -----------------------------------------------------------------------------------
_panels = [(34, 1.115), (36, 1.0), (40, .88), (49, .765), (55, .690), (60, .775), (67, .865), (74, .905), (80, .84), (88, .745), (95, .665), (101, .755), (108, .85), (117, .895), (126, .82), (138, .70), (148, .615), (155, .72), (163, .86), (172, .97), (181, 1.05), (184, 1.115)]
PANELS = soft([(np.radians(a) * AROUND, z) for a, z in _panels])


def scales(u, w, wide, tall):
    """Scaglie a punta in file sovrapposte: quanto è alta la superficie (0–1), distanza dal bordo della scaglia (0 fuori, metri), quale scaglia."""
    row = np.floor(w / tall)
    height, rim, who = np.zeros(len(u), F), np.zeros(len(u), F), np.zeros(len(u), F)
    done = np.zeros(len(u), bool)
    for j in (row + 1, row, row - 1):
        s = u / wide + .5 * (j % 2)
        x = np.abs(s % 1.0 - .5) * wide
        v = ((j + 1) * tall - w) / (tall * 1.9)                             # 0 in cima, 1 in punta
        half_ = wide * .54 * np.clip((1 - v) * 1.9, 0, 1) ** .75
        far = np.minimum(half_ - x, (1 - v) * tall * 1.2)
        ok = (far > 0) & (v > 0) & (v < 1) & ~done
        height[ok], rim[ok], who[ok] = (.45 + .55 * v - .30 * x / wide)[ok], far[ok], (np.floor(s) * 7.3 + j * 3.1)[ok]
        done |= ok
    return height, rim, who


def hide_outer(p):
    a, _ = angle(p, "ROBE")
    z = p[:, 2]
    lift = .012 + .025 * smooth(1.08, .45, z) + .004 * np.sin(np.abs(a) * 9 + z * 7) * smooth(1.05, .8, z)
    fine = 0
    if gown.D:
        u, w = hide_at(p)
        rim = -outline(u, w, PANELS)
        h, far, _ = scales(u, w, .034, .030)
        inner = smooth(.013, .015, rim)
        fine = inner * (.0100 * h + .0008 * smooth(.0008, .0022, far) - .0026) + (1 - inner) * (.0030 + .0010 * np.sin(rim * 900))
    return tube(p, "ROBE", 0, bump=lift + fine)


def hide_edge(p):
    return np.maximum(outline(*hide_at(p), PANELS), p[:, 2] - 1.10)


def hide_paint(p, edge, deep, up):
    n = len(p)
    u, z = hide_at(p)
    rim = -outline(u, z, PANELS)
    h, far, who = scales(u, z, .034, .030)
    tone = np.sin(who * 12.9) * .5 + .5
    c, r, m, _ = leather(rgb(40, 31, 26), rgb(27, 21, 19), rgb(112, 92, 76), .80)(p, edge, deep, up)
    c = c * (.86 + .28 * tone)[:, None]
    c = mix(c, flat(rgb(132, 112, 96), n), smooth(.0030, .0008, far) * .55 * (far > 0))
    b, br, bm = bronze(p, edge, deep)
    t = smooth(.0135, .0125, rim)
    return mix(c, b, t), r + (br - r) * t, m + bm * t, 0


# --- MANTELLINA rossa e SCAGLIE DI CARBONE sulle spalle ----------------------------------------------------------------------------------------

def mantle_rim(p):
    """Distanza dall'orlo, in frazioni: davanti e sulle spalle finisce poco sotto le scaglie, dietro scende a punte."""
    s, a = S.cape_way(p)
    back = smooth(-.06, .02, p[:, 1])
    low = np.maximum(np.cos(a), 0) ** 1.5
    n = a / (np.pi / 2) * 4.0 + .5
    u = np.abs(n % 1.0 - .5) * 2
    return .96 + low * (.10 + .30 * back) - (.17 + .06 * back) * (.55 * u ** 1.2 + .45 * u ** 3) - s


def mantle_open(z):
    return .034 + np.maximum(1.50 - z, 0) * .42


def mantle_front(p):
    return np.where((p[:, 1] < -.03) & (p[:, 2] < 1.53), (np.abs(p[:, 0]) - mantle_open(p[:, 2])) * .92, 9.0)


def mantle_far(p):
    return np.minimum(mantle_rim(p) * .20, mantle_front(p))


def mantle_base(p):
    return S.cape_core(p) - .003


def mantle_outer(p):
    s, a = S.cape_way(p)
    d = mantle_base(p) - .006 * smooth(.55, 1.0, s) * folds(a * 2.0 + np.where(p[:, 1] < 0, 0, 2.0), 7, 11)
    if not gown.D:
        return d
    far = mantle_far(p)
    return d - fuzz(p) - smooth(.0165, .0150, far) * .0028 - .0020 * noise(p, .008, 5) * smooth(.75, .6, s)


def mantle_edge(p):
    neck = egg(p, (0, -.045, 1.62), (.092, .094, .078))
    return np.maximum.reduce([-mantle_rim(p) * .22, -neck, p[:, 2] - 1.60, -mantle_front(p)])


def mantle_paint(p, edge, deep, up):
    """Rossa e bordata di bronzo dove si vede; sotto le scaglie è un letto di brace."""
    n = len(p)
    s, _ = S.cape_way(p)
    far = mantle_far(p)
    c = wool(p, BLOOD, BLOOD_DARK, .08)
    c, r, m, _ = fabric(c, edge, deep, p)
    b, br, bm = bronze(p, edge, deep)
    t = smooth(.0160, .0150, far)
    c, r, m = mix(c, b, t), r + (br - r) * t, m + bm * t
    bed = smooth(.30, .42, s) * smooth(.80, .66, s + .10 * smooth(-.04, .02, p[:, 1])) * smooth(.018, .030, far)
    c = mix(c, flat(SOOT, n), bed)
    coal = .30 + .70 * smooth(.35, .75, fbm(p, .030, 5, 3))
    return lit(c, r, m, bed * coal * .50)


mantle = half(cloth(mantle_outer, mantle_edge, .009))


def _paths():
    """Dal collo in giù, camminando sulla mantellina: una riga per angolo, un punto ogni 4 mm (posizione e normale)."""
    f = half(mantle_base)
    t = np.radians(np.linspace(6, 176, 86))
    q = np.stack([.108 * np.sin(t), -.026 - .100 * np.cos(t), 1.545 - .014 * np.cos(t)], 1).astype(F)
    for _ in range(4):
        n = slope(f, q, .010)
        q = q - n * f(q)[:, None]
    P, N = [q], [n]
    for _ in range(72):
        x, front = q[:, 0], q[:, 1] < -.04
        way = np.stack([np.where(front, .12, .24) * np.minimum(x, .11) / .09 + np.where(front, 1.8, 2.2) * np.clip((x - .125) / .085, 0, 1), 0 * x, -np.ones_like(x)], 1)
        way = way - n * (way * n).sum(1, keepdims=True)
        q = (q + way / np.linalg.norm(way, axis=1, keepdims=True) * .004).astype(F)
        for _ in range(3):
            n = slope(f, q, .010)
            q = q - n * f(q)[:, None]
        P.append(q)
        N.append(n)
    return np.stack(P, 1).astype(float), np.stack(N, 1).astype(float)


# file di scaglie: da dove (m dal collo), lunghezza, passo fra una e l'altra, alzata in punta (gradi), sfalsamento, orlo di bronzo
ROWS = [(.140, .122, .058, 15, .0, True), (.092, .112, .054, 12, .5, False), (.046, .100, .046, 10, .0, False), (.004, .090, .036, 8, .5, False)]


def _plates():
    P, N = _paths()
    last = P.shape[1] - 1
    rnd = np.random.default_rng(11)
    out = []
    for row, (start, long, pitch, lift, shift, trim) in enumerate(ROWS):
        j = int(start / .004)
        mid = min(j + int(long * .5 / .004), last)
        run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P[:, mid], axis=0), axis=1))])                    # si contano dove la scaglia è larga: i raggi dal collo si aprono
        count = int(round(run[-1] / pitch))
        for k in np.interp((np.arange(count) + .5 + (shift - .25) * .5) / count * run[-1], run, np.arange(len(P))):
            i = int(np.clip(round(k), 1, len(P) - 2))
            root, n = P[i, j], N[i, mid]
            out_way = np.clip((root[0] - .10) / .07, 0, 1)                                                     # sulla spalla più grandi e più alzate: fanno la sagoma
            L = long * (1 + .22 * out_way + .12 * (rnd.random() - .5))
            e = P[i, min(j + int(L / .004), last)] - root
            e /= np.linalg.norm(e)
            n = n - e * (n @ e)
            n /= np.linalg.norm(n)
            a = np.radians(lift + 15 * out_way * (row < 2) + 5 * (rnd.random() - .5))
            e, n = e * np.cos(a) + n * np.sin(a), n * np.cos(a) - e * np.sin(a)
            wide = run[-1] / count * (1.42 + .16 * rnd.random())
            q = root + e * L * .5
            if root[1] < -.03 and abs(root[0]) < mantle_open(root[2]) + .012 or q[1] < -.05 and q[0] - wide * .30 < mantle_open(q[2]):
                continue                                                                                         # davanti l'apertura resta libera
            out.append(dict(at=root + n * (.004 + .0015 * (len(out) % 2)), ax=np.stack([np.cross(e, n), e, n], 1), L=L, W=wide, trim=trim, bend=(rnd.random() - .5) * .10))
    return out


PLATES = _plates()
HALF = ([-.02, .16, .42, .72, 1.0], [.30, .44, .50, .36, .0])                    # mezza larghezza lungo la scaglia, in larghezze
ARCH = .20                                                                    # quanto è a tetto, in larghezze


def plate_uv(p, o):
    q = (p - o["at"].astype(F)) @ o["ax"].astype(F)
    v = q[:, 1] / o["L"]
    u = q[:, 0] - o["bend"] * o["L"] * v * v
    return u, v, q[:, 2] - .010 * v * v * 0


def plate(p, o):
    u, v, h = plate_uv(p, o)
    hw = np.interp(v, *HALF).astype(F) * o["W"]
    top = ARCH * o["W"] * np.clip(hw / (.5 * o["W"]), 0, 1) * (1 - np.abs(u) / np.maximum(hw, 1e-4))
    if gown.D:
        q = np.stack([u, v * o["L"], np.full_like(u, o["L"] * 9)], 1).astype(F)
        top = top + .0020 * smooth(.30, .75, noise(q * V(1.5, .6, 1), .012, 3)) - .0030 * cracks(q, .030, 5, .09)
        if o["trim"]:
            top = top + .0016 * smooth(.0075, .0062, hw - np.abs(u))
    side = np.maximum.reduce([(np.abs(u) - hw) * .85, (v - 1) * o["L"], -(v + .02) * o["L"]])
    return np.maximum(side, np.maximum(h - top, -h - .004) * .93)


def _nearest(p):
    """Quale scaglia: quella dalla superficie più vicina."""
    q = np.stack([np.abs(p[:, 0]), p[:, 1], p[:, 2]], 1)
    much, gown.D = gown.D, 0.0
    d = np.stack([plate(q, o) for o in PLATES])
    gown.D = much
    if much:                                                                       # il rilievo fine costa: solo per le scaglie vicine
        near = d < d.min(0) + .010
        for i, o in enumerate(PLATES):
            if near[i].any():
                d[i, near[i]] = plate(q[near[i]], o)
    return q, d


def shards(p):
    return _nearest(p)[1].min(0)


def _shard_mesh():
    """Triangoli giusti e pochi: cinque stazioni, bordo sinistro, colmo, bordo destro."""
    V_, T_ = [], []
    for o in PLATES:
        base = len(V_)
        for v, w in zip(*HALF):
            hw = w * o["W"]
            c = o["bend"] * o["L"] * v * v
            pts = [(c, 0)] if w == 0 else [(c - hw, 0), (c, ARCH * o["W"] * hw / (.5 * o["W"])), (c + hw, 0)]
            V_ += [o["at"] + o["ax"] @ np.array([x, v * o["L"], h]) for x, h in pts]
        for i in range(3):
            a, b = base + 3 * i, base + 3 * i + 3
            T_ += [(a, a + 1, b + 1), (a, b + 1, b), (a + 1, a + 2, b + 2), (a + 1, b + 2, b + 1)]
        T_ += [(base + 9, base + 10, base + 12), (base + 10, base + 11, base + 12)]
    v, t = np.array(V_, F), np.array(T_, np.int32)
    o = PLATES[0]
    n = np.cross(v[t[0, 1]] - v[t[0, 0]], v[t[0, 2]] - v[t[0, 0]])
    return v, t if n @ o["ax"][:, 2] > 0 else t[:, ::-1].copy()


def shard_paint(p, edge, deep, up):
    """Carbone: faccette nere e lucide, bordi grigi di cenere, brace nelle crepe verso la radice."""
    n = len(p)
    q, d = _nearest(p)
    which = np.argmin(np.abs(d), 0)
    u, v, L, W, trim = (np.zeros(n, F) for _ in range(5))
    for i, o in enumerate(PLATES):
        k = which == i
        if k.any():
            a, b, _ = plate_uv(q[k], o)
            u[k], v[k], L[k], W[k], trim[k] = a, b, o["L"], o["W"], o["trim"]
    far = np.interp(v, *HALF).astype(F) * W - np.abs(u)
    s = np.stack([u, v * L, L * 9], 1).astype(F)
    c = mix(flat(rgb(46, 40, 37), n), flat(rgb(28, 24, 22), n), smooth(.3, .7, noise(s * V(1.5, .6, 1), .012, 3)))
    c = mix(c, flat(rgb(80, 71, 65), n), smooth(.62, .85, noise(s * V(1, .35, 1), .006, 8)) * .55)                 # la fibra del legno bruciato
    k = cracks(s, .030, 5, .09)
    c = mix(c, flat(rgb(20, 16, 15), n), k * .8)
    c = mix(c, flat(ASH, n), np.clip(edge * .7, 0, .4) + smooth(.004, .001, far) * .25)
    heat = k * smooth(.62, .12, v + .45 * (noise(s, .035, 4) - .5)) * (.35 + .50 * noise(s, .02, 9))
    t = trim * smooth(.0072, .0064, far)
    b, br, bm = bronze(p, edge, deep)
    return lit(mix(c, b, t), .50 + (br - .50) * t, bm * t, heat * (1 - t) * .95)


# --- VESTE ------------------------------------------------------------------------------------------------------------------------------------

def robe_outer(p):
    x, y, z = p.T
    a, r = angle(p, "COAT")
    pull = .0035 * folds(a + z * 9, 9, 3) * smooth(1.30, 1.18, z)
    drape = .004 * folds(z * 22 + np.abs(x) * 7, 1, 5) * smooth(1.18, 1.26, z) * smooth(.04, .10, np.abs(x))
    front = y < -.02
    placket = np.where(front, smooth(.0460, .0440, np.abs(x)) * .0034, 0)
    tucked = .010 * smooth(1.112, 1.092, z) * smooth(-.06, -.01, y)
    side = np.where(front, 9.0, np.abs(x) - .085 - .05 * smooth(1.2, 1.4, z))
    fine = 0
    if gown.D:
        w = np.abs(x) - .033
        fine = np.where(front & (np.abs(w) < .012), forge_lift(z, w, .024) + ribs(z), 0) + .0011 * herring(side, z) - .0014 * folds(x * 160, 1, 3) * front * (np.abs(x) < .020)
    return tube(p, "COAT", .009, bump=pull + drape + placket - tucked + fuzz(p) - groove(side) + fine)


def robe_edge(p):
    x, y, z = p.T
    q = np.stack([np.abs(x), y, z], 1)
    arm = np.where(q[:, 0] > .172, -tube(q, "SLEEVE", -.012, axis=0) - .024 * smooth(-.03, .03, y), -1.0)
    hid = (mantle_rim(p) - .26) * .22
    hid = np.where(y < 0, np.minimum(hid, np.abs(x) - mantle_open(z) - .036), hid)
    return np.maximum.reduce([z - 1.50, 1.085 - .050 * smooth(-.06, -.01, y) - z, arm, hid])


def robe_paint(p, edge, deep, up):
    x, y, z = p.T
    n = len(p)
    front = y < -.02
    c = wool(p, COAL, COAL_DARK)
    side = np.where(front, 9.0, np.abs(x) - .085 - .05 * smooth(1.2, 1.4, z))
    c = mix(c, flat(GOLD_DARK, n), herring(side, z) * .9)
    c = np.where((front & (np.abs(x) < .021))[:, None], wool(p, BLOOD, BLOOD_DARK, .05), c)
    c = np.where((front & (np.abs(np.abs(x) - .033) < .0122))[:, None], forge(c, z, np.abs(x) - .033, .024), c)
    return fabric(c, edge * .8, np.minimum(deep, .30), p)


robe = half(cloth(robe_outer, robe_edge, .008))
CLIPS = (1.272, 1.227, 1.182)
CLIP_AT = [onto(robe, .004, z) for z in CLIPS]


def clips(p):
    """Tre fermagli di bronzo a barra, col granato in mezzo."""
    out = np.full(len(p), 9.0, F)
    x = np.abs(p[:, 0])
    for at, n in CLIP_AT:
        h = (p[:, 1] - at[1]) * -1
        w = p[:, 2] - at[2]
        half_ = .0100 - .0038 * smooth(.012, .040, x) + .0055 * smooth(.040, .047, x)                       # si stringe e finisce a coda
        bar = np.maximum.reduce([np.abs(w) - half_, x - .050, np.abs(h - .004 + 3.2 * x * x) - .0050])
        out = np.minimum(out, bar - .0008)
        out = np.minimum(out, np.maximum(np.hypot(x, w) - .0145, np.abs(h - .008) - .0050) - .0008)
    return out


def clip_gems(p):
    out = np.full(len(p), 9.0, F)
    for at, n in CLIP_AT:
        out = np.minimum(out, egg(p, (0, at[1] - .0125, at[2]), (.0095, .0062, .0095)))
    return out


def garnet(p, edge, deep, up):
    """Granato: rosso cupo e lucido, con una scintilla dentro."""
    n = len(p)
    k = smooth(.45, .75, fbm(p, .008, 3))
    c = mix(flat(rgb(96, 10, 14), n), flat(rgb(190, 34, 24), n), k)
    return c, np.full(n, .12), np.zeros(n), .05 + .14 * k


# --- MANICHE larghe, bruciate in fondo ---------------------------------------------------------------------------------------------------------

def bell_end(p):
    a, _ = angle(p, "BELL", 0)
    return S.bell_end(p) - .040 * tongues(np.abs(a) * 1.65 + .2, 1.7)


def bell_burn(p, end):
    return np.clip(1.05 - (end + .08 * (fbm(p, .07, 3) - .5)) / .105, 0, 1)


def bell_outer(p):
    x = p[:, 0]
    a, r = angle(p, "BELL", 0)
    low, end = smooth(.24, .56, x), bell_end(p)
    f = folds(a, 7, 4) * .012 * low + .004 * folds(x * 34 + a * .8, 1, 7) * smooth(.21, .27, x) * smooth(.44, .36, x)
    fine = 0
    if gown.D:
        burn = bell_burn(p, end)
        band = np.abs(x - .425) < .019
        fine = band * (.0022 + ribs(a * r) + forge_lift(a * r, x - .425, .037)) - .0022 * cracks(p, .028, 2, .085) * smooth(.35, .7, burn) + .0014 * noise(p, .006, 5) * smooth(.4, .9, burn)
    return tube(p, "BELL", .001, axis=0, bump=f - .005 * low + fuzz(p) + fine)


def bell_edge(p):
    return np.maximum(.165 - p[:, 0], -bell_end(p) * .8)


def bell_paint(p, edge, deep, up):
    a, r = angle(p, "BELL", 0)
    x, end = p[:, 0], bell_end(p)
    c = wool(p, COAL, COAL_DARK)
    c = np.where((np.abs(x - .425) < .0188)[:, None], forge(c, a * r, x - .425, .037), c)
    c, ro, m, _ = fabric(c, edge, deep, p)
    return burnt(c, ro, m, p, bell_burn(p, end), end)


def under_paint(p, edge, deep, up):
    c = wool(p, BLOOD, BLOOD_DARK, .07)
    x = p[:, 0]
    c = mix(c, flat(GOLD_DARK, len(p)), thread(np.abs(((x - .44) / .05) % 1 - .5) * .05, angle(p, "SLEEVE", 0)[0] * .04, .010) * .8)
    return fabric(c, edge, deep, p, worn=.3)


# --- TUNICA rossa e STOLA nera con le rune accese -------------------------------------------------------------------------------------------------

def tunic_paint(p, edge, deep, up):
    n = len(p)
    a, r = angle(p, "TUNIC")
    c = wool(p, BLOOD, BLOOD_DARK, .09)
    b = p[:, 2] - S.TUNIC_HEM - .024
    c = np.where((np.abs(b) < .0215)[:, None], forge(c, a * r, b, .042), c)
    return fabric(c, edge, deep, p, worn=.3)


def stole_sign(p):
    """Tre rune e in fondo la fiamma: negativo dentro."""
    x, z = p[:, 0], p[:, 2]
    runes = np.min([strokes(x / .031, (z - (.985 - .080 * k)) / .029, RUNES[s]) for k, s in enumerate(("kenaz", "naudiz", "ansuz"))], axis=0) * .030 - .0036
    return runes, flame(x, z - .650, .150)


def stole_outer(p):
    rim, z = S.stole_rim(p), p[:, 2]
    d = tube(p, "TUNIC", 0, bump=.0175 + S.ahead(p) + .003 * np.sin(z * 17))
    if gown.D:
        d = d - .0022 * smooth(-.0135, -.0120, rim) + .0016 * smooth(.0010, -.0008, stole_sign(p)[0]) - fire_lift(stole_sign(p)[1])
    return d - weave(p, .0024, .0005)


def stole_paint(p, edge, deep, up):
    n = len(p)
    rim, (sign, k) = S.stole_rim(p), stole_sign(p)
    c, r, m, _ = leather(rgb(36, 28, 24), rgb(26, 21, 19), rgb(100, 82, 68), .85)(p, edge, deep, up)
    b, br, bm = bronze(p, edge + .15 * (np.sin(p[:, 2] * 700 + p[:, 0] * 700) > 0), deep)
    t = smooth(-.0130, -.0120, rim)
    c, r, m = mix(c, b, t), r + (br - r) * t, m + bm * t
    c = mix(c, flat(GOLD_DARK, n), thread(rim + .0185, p[:, 2]) * .9)
    c = mix(c, flat(SOOT * .7, n), smooth(.0030, .0006, sign))
    fc, fr, fm, heat = fire(c, r, m, p, edge, deep, k, (p[:, 2] - .575) / .150)
    c, r, m, runes = lit(fc, fr, fm, smooth(.0008, -.0012, sign) * (.62 + .30 * noise(p, .018, 5)))
    return c, r, m, np.maximum(heat, runes)


# --- CINTURONE, fibbia, BRACIERINO e quello che pende -----------------------------------------------------------------------------------------------
PLATE = .086


def belt_plate(s, w):
    """Placche di bronzo: distanza dal bordo, e dal centro (dove sta il granato)."""
    u = s - (np.floor(s / PLATE) + .5) * PLATE
    d = np.maximum(np.abs(u) + .35 * np.maximum(np.abs(w) - .012, 0) - .029, np.abs(w) - .029)
    return d, np.hypot(u, w), u


def belt(p):
    q, s, w = G.belt_uv(p)
    d, mid, u = belt_plate(s, w)
    fine = 0
    if gown.D:
        fine = .0036 * smooth(.0008, -.0008, d) + .0014 * smooth(-.0055, -.0035, d) * (d < 0) + .0052 * np.sqrt(np.maximum(1 - (mid / .0115) ** 2, 0)) - .0012 * smooth(.0024, .0010, np.abs(mid - .0150)) + .0016 * smooth(.0375, .0390, np.abs(w)) + sewn(np.abs(w) - .0335, s, .010) * (d > .002)
    out = tube(q, "COAT", .021, bump=fine)
    return np.maximum.reduce([out, -out - .010, np.abs(w) - .043]) - .0015


def belt_paint(p, edge, deep, up):
    _, s, w = G.belt_uv(p)
    n = len(p)
    d, mid, _ = belt_plate(s, w)
    c, r, m, g = leather(rgb(66, 50, 42), rgb(46, 35, 31), rgb(140, 112, 88), .62)(p, edge, deep, up)
    c = mix(c, flat(GOLD_DARK, n), thread(np.abs(w) - .0335, s, .010) * .9)
    b, br, bm = bronze(p, np.maximum(edge, smooth(-.0050, -.0022, d) * .6), np.maximum(deep, smooth(.0024, .0010, np.abs(mid - .0150))))
    t = smooth(.0006, -.0006, d)
    c, r, m = mix(c, b, t), r + (br - r) * t, m + (bm - m) * t
    jc, jr, jm, jg = garnet(p, edge, deep, up)
    j = smooth(.0122, .0114, mid)
    return mix(c, jc, j), r + (jr - r) * j, m * (1 - j), jg * j


BUCKLE = ((0, -.057 - .127 - .0265, 1.127), (0, -1.0, .06))


def buckle(p):
    """La fibbia: una ruota di bronzo a lingue di fuoco attorno a una pietra che arde."""
    u, w, h = medal(p, *BUCKLE, .05)
    r, a = np.hypot(u, w), np.arctan2(u, w)
    d = disc(u, w, h, .058, .0055)
    d = np.minimum(d, np.hypot(r - .0270, h - .0055) - .0042)
    if gown.D:
        d = d - .0026 * sun(r, a) * (h > 0)
    return d


def sun(r, a):
    """Otto lingue ricurve fra l'anello di dentro e il bordo: 1 dentro."""
    t = np.clip((r - .030) / .022, 0, 1)
    u = np.abs(((a / (2 * np.pi) * 8 + .55 * t ** 1.3) % 1.0) - .5) * 2
    return smooth(.06, -.06, u - .78 * (1 - t) ** .8) * (r > .030) * (r < .0520) + smooth(.0525, .0540, r)


def buckle_paint(p, edge, deep, up):
    u, w, h = medal(p, *BUCKLE, .05)
    r, a = np.hypot(u, w), np.arctan2(u, w)
    c, ro, m = bronze(p, edge, deep)
    field = (1 - sun(r, a)) * (r > .031) * (r < .0535)
    c = mix(c, c * .34, field)
    return lit(c, ro, m, field * smooth(.050, .032, r) * .30)


def ember_stone(p):
    u, w, h = medal(p, *BUCKLE, .05)
    return (np.sqrt((u / .0245) ** 2 + (w / .0245) ** 2 + ((h - .0050) / .0130) ** 2) - 1) * .013


def glowing(p, edge, deep, up):
    """Brace viva: crosta nera con le crepe d'oro."""
    n = len(p)
    k = cracks(p, .013, 4, .22)
    heat = np.clip(.42 + .58 * k + .25 * (noise(p, .008, 2) - .5), 0, 1)
    return hot(heat) * .9, np.full(n, .7), np.zeros(n), heat


def drop(p, edge, deep, up):
    """Brace chiusa in una pietra: chiara in mezzo, cupa ai bordi."""
    n = len(p)
    heat = np.clip(.88 - .55 * np.clip(edge, 0, 1) - .30 * noise(p, .009, 7) + .12 * cracks(p, .007, 9, .2), .25, 1)
    return hot(heat) * .6, np.full(n, .2), np.zeros(n), heat


LAMP_AT, LAMP_AX = [i.astype(F) for i in face_on("ROBE", -50, .900, .062)]


def _lamp(p):
    q = (p - LAMP_AT) @ LAMP_AX
    return q, np.hypot(q[:, 0], q[:, 1]), np.arctan2(q[:, 0], q[:, 1])


def lamp(p):
    """Il bracierino: gabbia di ferro con la brace dentro, tetto a cono, appeso a una catena."""
    q, r, a = _lamp(p)
    z = q[:, 2]
    prof = np.interp(z, [-.050, -.046, -.036, -.030, .028, .034, .038, .060, .066, .074], [.012, .024, .036, .0335, .0335, .041, .040, .013, .010, .010]).astype(F)
    d = np.maximum((r - prof) * .85, np.maximum(-.050 - z, z - .074))
    d = join(d, ball(q, (0, 0, -.054), .0085), .004)
    if gown.D:
        d = d + .0050 * lamp_window(z, a, r) - .0012 * (np.sin(a * 12) > 0) * smooth(.036, .040, z) * smooth(.062, .056, z)
    ring_ = np.hypot(np.hypot(q[:, 0], z - .084) - .0095, q[:, 1]) - .0030
    return np.minimum(d, ring_)


def lamp_window(z, a, r):
    """Le finestre fra le sbarre: 1 dentro."""
    u = np.abs((a / (2 * np.pi) * 7) % 1.0 - .5) * 2
    tall = .024 - .013 * u ** 2.2                                            # ad arco
    return smooth(.80, .72, u) * smooth(-.0015, .0015, tall - (z + .002)) * smooth(-.0275, -.0245, z)


def lamp_paint(p, edge, deep, up):
    q, r, a = _lamp(p)
    n = len(p)
    c, ro, m = bronze(p, edge, deep)
    k = lamp_window(q[:, 2], a, r) * (r > .018)
    gc, _, _, heat = glowing(p, edge, deep, up)
    heat = np.clip(heat + .25 * smooth(.02, -.02, q[:, 2]), 0, 1)
    return mix(c, gc, k), ro, m * (1 - k), heat * k


def lamp_chain(p):
    out = np.full(len(p), 9.0, F)
    a, b = np.array(spot("ROBE", -46, 1.090, .018)), LAMP_AT + LAMP_AX @ V(0, 0, .090)
    way = b - a
    long = np.linalg.norm(way)
    h = (p - a.astype(F)) @ (way / long).astype(F)
    r = np.linalg.norm(p - a.astype(F) - h[:, None] * (way / long).astype(F), axis=1)
    link = .0050 - gown.D * .0022 * np.abs(np.sin(h * np.pi / .0095))
    return np.maximum(r - link, np.maximum(-h, h - long))


PENDANTS = [(33.5, .955), (40, .915), (46.5, .965)]                             # gocce di granato e bronzo dall'altra parte


def pendants(p):
    out = np.full(len(p), 9.0, F)
    for deg, z in PENDANTS:
        at, ax = [i.astype(F) for i in face_on("ROBE", deg, z, .046)]
        q = (p - at) @ ax
        r = np.hypot(q[:, 0], q[:, 1])
        out = np.minimum(out, np.maximum(r - np.interp(q[:, 2], [-.010, .0, .016, .024], [.0135, .0140, .0075, .0045]).astype(F), np.maximum(-.010 - q[:, 2], q[:, 2] - .024)) * .85)
        out = np.minimum(out, limb(p, spot("ROBE", deg, 1.088, .018), tuple(at + ax @ V(0, 0, .022)), .0032, .0032) + gown.D * .0012 * np.abs(np.sin(p[:, 2] * np.pi / .008)))
    return out


def pendant_gems(p):
    out = np.full(len(p), 9.0, F)
    for deg, z in PENDANTS:
        at, ax = [i.astype(F) for i in face_on("ROBE", deg, z, .046)]
        out = np.minimum(out, egg((p - at) @ ax, (0, 0, -.020), (.0118, .0118, .0185)))
    return out


# --- FERMAGLI, catena e il cuore di brace sul petto ----------------------------------------------------------------------------------------------
CLASP_Z = 1.405
CLASP, CLASP_N = onto(mantle, float(mantle_open(CLASP_Z)) + .026, CLASP_Z)
CLASP = CLASP + CLASP_N * .017


def clasp(p):
    u, w, h = medal(p, CLASP, CLASP_N, .03)
    r, a = np.hypot(u, w), np.arctan2(u, w)
    d = disc(u, w, h, .031, .0050)
    d = np.minimum(d, np.hypot(r - .0165, h - .0050) - .0030)
    return d - gown.D * .0016 * smooth(-.3, .3, np.sin(a * 9 + r * 260)) * smooth(.0185, .0205, r) * smooth(.0290, .0270, r)


def clasp_gem(p):
    u, w, h = medal(p, CLASP, CLASP_N, .03)
    return (np.sqrt((u / .0140) ** 2 + (w / .0140) ** 2 + ((h - .0045) / .0100) ** 2) - 1) * .010


def _chain():
    lines, runs = [], []
    for sag in (.016, .038):
        x = np.linspace(0, CLASP[0], 60)
        z = CLASP[2] - .010 - sag * (1 - (x / CLASP[0]) ** 2)
        y = np.array([onto(robe, float(i), float(j))[0][1] for i, j in zip(x, z)]) - .0110
        t = smooth(.6, 1.0, x / CLASP[0])
        line = np.stack([x, y * (1 - t) + (CLASP[1] - .002) * t, z], 1)
        run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))])
        at = np.arange(0, run[-1], .001)
        lines.append(np.stack([np.interp(at, run, line[:, i]) for i in range(3)], 1))
        runs.append(at)
    return cKDTree(np.concatenate(lines)), np.concatenate(runs).astype(F), lines


CHAIN, CHAIN_RUN, _LINES = _chain()
CORE = _LINES[1][0] + np.array([0, -.004, -.020])                       # il cuore di brace, sotto il giro più lungo


def chain(p):
    far, i = CHAIN.query(np.stack([np.abs(p[:, 0]), p[:, 1], p[:, 2]], 1))
    if not gown.D:
        return far - .0052
    return far - .0058 + .0026 * np.abs(np.cos(CHAIN_RUN[i] * np.pi / .0105))


def core(p):
    q = p - CORE.astype(F)
    u, w, h = q[:, 0], q[:, 2], -q[:, 1]
    d = np.maximum(outline(u / .030, w / .030, SHIELD) * .030, np.abs(h) - .0045) - .0010
    return np.maximum(d, -np.maximum(outline(u / .021, w / .021, SHIELD) * .021, .001 - h)) if gown.D else d


SHIELD = soft([(0, 1.0), (.62, .55), (.72, 0), (.42, -.70), (0, -1.25), (-.42, -.70), (-.72, 0), (-.62, .55)], 1)


def core_gem(p):
    q = p - CORE.astype(F)
    u, w, h = q[:, 0], q[:, 2], -q[:, 1]
    k = outline(u / .0205, w / .0205, SHIELD) * .0205
    return np.maximum(k, np.abs(h) - .0045 - .28 * np.maximum(-k, 0)) * .95


# --- CAPPUCCIO nero e CORONA di ferro ------------------------------------------------------------------------------------------------------------
FACE_Z, FACE_W = S.FACE_Z, S.FACE_W


def hood_base(p):
    x, y, z = p.T
    a, _ = angle(p, "HOOD")
    back = smooth(.6, 2.2, np.abs(a))
    drape = .009 * folds((z - np.abs(x) * .3) * 24 + a * a * .20, 1, 21) * back * smooth(1.74, 1.66, z) * smooth(1.50, 1.56, z)
    cowl = (.017 - .012 * back) * folds(z * 50 + np.cos(a) * 1.8, 1, 5) * smooth(1.60, 1.572, z)
    d = -join(-tube(p, "HOOD", .004 - .030 * smooth(1.70, 1.80, z), bump=drape + cowl), 1.80 - z, .06)
    base = -join(-(S.cape_core(p) - .015 - cowl * .5 * smooth(1.49, 1.52, z)), 1.625 - z, .03)
    d = join(d, base, .05)
    d = join(d, egg(p, (0, -.027, 1.745), (.112, .134, .132)), .06)
    d = join(d, egg(p, (0, -.112, 1.725), (.100, .068, .118)), .05)
    return join(d, limb(p, (0, .030, 1.842), (0, .098, 1.800), .040, .022), .05)


BAND = .050
OPENING = Opening(hood_base, FACE_Z, FACE_W, BAND, .042)
rim, face = OPENING.rim, OPENING.hole


def hood_seam(p, far):
    return np.where((far > BAND + .025) & (p[:, 2] > 1.60), np.abs(p[:, 0]), 9.0)


def hood_outer(p):
    d = hood_base(p)
    far, run = rim(p)
    b = smooth(.0225, .0200, np.abs(far - BAND))
    if not gown.D:
        return d - b * .0030
    seam = hood_seam(p, far)
    return d - b * (.0030 + ribs(run) + forge_lift(run, far - BAND, .042)) - fuzz(p) + groove(seam) - .0011 * np.maximum(herring(seam * np.sign(p[:, 0] + 1e-6), S.crown(p)), S.hood_hem(p))


def hood_edge(p):
    return np.maximum(-face(p), -S.hood_low(p))


def hood_paint(p, edge, deep, up):
    n = len(p)
    far, run = rim(p)
    c = wool(p, COAL, COAL_DARK, .08)
    c = mix(c, flat(GOLD_DARK, n), np.maximum(herring(hood_seam(p, far), S.crown(p)), S.hood_hem(p)) * .9)
    c = np.where((np.abs(far - BAND) < .0215)[:, None], forge(c, run, far - BAND, .042), c)
    lining = wool(p, BLOOD * .9, BLOOD_DARK * .9, .05)
    return fabric(mix(c, lining, smooth(-.0008, -.0035, hood_base(p)) * smooth(.010, .025, S.hood_low(p)) * smooth(.17, .12, far)), edge, deep, p)


def crown_way(p):
    """Quota sopra il piano della corona, che dietro scende; quanto si è avanti attorno alla testa (0 = fronte), metri."""
    return p[:, 2] - 1.806 + .30 * (p[:, 1] + .03), np.arctan2(p[:, 0], -(p[:, 1] + .03)) * .125


def _crown_round():
    """Raggio del cappuccio sulla riga della corona, a ogni angolo."""
    th = np.linspace(0, np.pi, 91)
    r = np.linspace(.03, .22, 761)
    out = []
    for t in th:
        x, y = r * np.sin(t), -.03 - r * np.cos(t)
        z = 1.806 - .30 * (y + .03)
        d = hood_base(np.stack([x, y, z], 1).astype(F))
        out.append(r[np.argmax(d > 0)])
    out = np.array(out)
    pad = np.concatenate([out[6:0:-1], out, out[-2:-8:-1]])
    return th, np.convolve(pad, np.hanning(13)[1:-1] / np.hanning(13)[1:-1].sum(), "same")[6:-6]


CROWN_TH, CROWN_R = _crown_round()
# punte: ogni quanto (m, dieci in tutto il giro), altezza, mezza larghezza; fra una e l'altra una punta bassa con la pallina di bronzo
EACH = np.pi * .125 / 5
LEAF = ([-.3, 0, .16, .30, .52, .72, .90, 1.0], [1.0, .92, .60, .56, .80, .62, .26, .0])                       # foglia di lancia: piede largo, collo stretto, lama


def licks(s, w):
    """Le punte viste stese: negativo dentro, e a che altezza si è in quella punta (0–1). Dritte e regolari: curve, alte e rosse sembravano una cresta di gallo."""
    k = np.round(s / EACH)
    u = np.abs(s - k * EACH)
    tall = np.where(k == 0, .086, np.where(k % 2 == 0, .066, .058))
    t = (w - .010) / tall
    d = np.maximum.reduce([(u - .0172 * (1 + .10 * (k == 0)) * np.interp(t, *LEAF)) * .88, w - .010 - tall, .004 - w])
    v = EACH / 2 - u
    low = np.maximum.reduce([np.abs(v) - .0085 * np.clip(1 - (w - .010) / .022, 0, 1) ** .6, w - .030, .004 - w])
    low = np.minimum(low, np.hypot(v, w - .0315) - .0062)
    return np.minimum(d, low), np.where(d < low, np.clip(t, 0, 1), 0)


def crown_at(p):
    w, s = crown_way(p)
    s = np.abs(s)
    R = np.interp(s / .125, CROWN_TH, CROWN_R).astype(F)
    h = np.hypot(p[:, 0], p[:, 1] + .03) - R - .006 - .13 * np.maximum(w, 0)
    low = smooth(.0, .022, w)
    return w, s, (hood_base(p) - .0065) * (1 - low) + h * low


def crown_ball(s, w):
    """Le palline di bronzo sulle punte basse."""
    return np.hypot(EACH / 2 - np.abs(s - np.round(s / EACH) * EACH), w - .0315) - .0062


def crown_band(p):
    """La corona di ferro: una fascia ribattuta, dieci punte a foglia di lancia e fra loro dieci basse."""
    w, s, h = crown_at(p)
    k, up = licks(s, w)
    flat_ = np.minimum(np.abs(w) - .0165, k)
    ridge = .0050 * np.clip(-k / .010, 0, 1) * smooth(.012, .03, w)                         # ogni punta ha il colmo
    ridge = np.maximum(ridge, .0045 * smooth(.002, -.004, crown_ball(s, w)))
    if gown.D:
        ridge = ridge + .0012 * smooth(-.0030, -.0018, k) * smooth(.016, .020, w) + .0016 * smooth(.0115, .0130, np.abs(w)) * (np.abs(w) < .0165)
        ridge = ridge - .0016 * smooth(.0016, .0006, np.abs(crown_u(s))) * (up > .02) * (up < .62) * smooth(.016, .022, w)
        stud = np.hypot((s / .0245) % 1.0 * .0245 - .01225, w)
        ridge = ridge + .0030 * np.sqrt(np.maximum(1 - (stud / .0058) ** 2, 0)) + .0010 * (noise(p, .007, 5) - .3)
    return np.maximum(flat_ * .92, np.abs(h) - .0034 - ridge) - .0008


def crown_u(s):
    return s - np.round(s / EACH) * EACH


def crown_paint(p, edge, deep, up_):
    """Ferro battuto nero coi bordi di bronzo; la brace è solo un filo inciso al piede delle punte."""
    w, s, _ = crown_at(p)
    n = len(p)
    k, up = licks(s, w)
    c, r, m = iron(p, edge, deep)
    b, br, bm = bronze(p, edge, deep)
    t = np.where(np.abs(w) < .0170, smooth(.0110, .0122, np.abs(w)), smooth(-.0032, -.0022, k))
    t = np.maximum(t, smooth(.0010, -.0004, crown_ball(s, w)))
    c, r, m = mix(c, b, t), r + (br - r) * t, m + (bm - m) * t
    stud = smooth(.0062, .0054, np.hypot((s / .0245) % 1.0 * .0245 - .01225, w))
    jc, jr, _, jg = garnet(p, edge, deep, up_)
    c, r, m = mix(c, jc, stud), r + (jr - r) * stud, m * (1 - stud)
    vein = smooth(.0024, .0008, np.abs(crown_u(s))) * smooth(.020, .026, w) * (up > .02)
    c, r, m, heat = lit(c, r, m, vein * .80 * smooth(.66, .20, up))
    return c, r, m, np.maximum(heat, jg * stud)


def _front():
    at = np.asarray(OPENING.line.data)[:1].astype(F)
    n = slope(hood_base, at, .006)[0].astype(float)
    return at[0] + n * .009, n


FRONT, FRONT_N = _front()


def jewel(p):
    """Sulla fronte: un castone di bronzo a goccia."""
    u, w, h = medal(p, FRONT, FRONT_N, .03)
    k = outline(u / .0265, w / .0265, SHIELD) * .0265
    d = np.maximum(k, np.abs(h) - .0045) - .0010
    return np.minimum(d, np.hypot(k + .0055, h - .0045) - .0026)


def jewel_gem(p):
    u, w, h = medal(p, FRONT, FRONT_N, .03)
    k = outline(u / .0200, w / .0200, SHIELD) * .0200
    return np.maximum(k, np.abs(h) - .0045 - .45 * np.maximum(-k, 0)) * .9


# --- BRAGHE ----------------------------------------------------------------------------------------------------------------------------------

def trousers_paint(p, edge, deep, up):
    n = len(p)
    k, quilt = S.knee(p)
    a, _ = angle(p, "LEG")
    c = wool(p, rgb(70, 60, 55), rgb(50, 44, 41), .09)
    c = mix(c, flat(rgb(74, 54, 44), n), smooth(.001, -.001, k))
    c = mix(c, flat(GOLD_DARK, n), np.maximum(thread(k + .008, p[:, 0] + p[:, 2]), thread(np.where(p[:, 2] < .90, np.abs(a - 1.45) * .08, 9.0) - .008, p[:, 2]) * .7) * .9)
    fold, wound = S.puttee(p)
    c = mix(c, wool(p, BLOOD * .9, BLOOD_DARK, .05) * (.62 + .38 * smooth(0, .12, fold))[:, None], wound)
    return fabric(c, edge, deep, p, worn=.4)


# --- STIVALI (il sinistro): cuoio nero, schiniero di ferro con la fiamma ------------------------------------------------------------------------
GREAVE = soft([(0, .452), (.40, .440), (.66, .405), (.72, .33), (.60, .24), (.34, .165), (0, .128), (-.34, .165), (-.60, .24), (-.72, .33), (-.66, .405), (-.40, .440)], 2) * np.array([.085, 1])


def greave_uv(p):
    a, r = angle(p, "BOOT")
    return a * .085, p[:, 2], np.where(np.abs(a) < 1.6, outline(a * .085, p[:, 2], GREAVE), .1)


STRAPS = (.205, .345)


def boot(p):
    x, y, z = p.T
    a, r = angle(p, "BOOT")
    crease = .005 * folds(z * 95 + 1.2 * np.cos(a), 1, 4) * smooth(.07, .11, z) * smooth(.24, .15, z) + .003 * folds(z * 40 + np.sin(a), 1, 9) * smooth(.18, .26, z) * smooth(.42, .34, z)
    d = join(np.maximum(tube(p, "BOOT", 0, bump=crease), .060 - z), G.foot(p) - .0025 * folds(y * 130 + x * 14, 1, 5) * smooth(-.125, -.105, y) * smooth(-.045, -.070, y) * smooth(.035, .055, z), .035)
    u, w, g = greave_uv(p)
    plate_ = smooth(.0010, -.0010, g)
    d = d - .0045 * smooth(.040, .046, z - .390) * (1 - plate_) - plate_ * (.0068 + .0040 * smooth(.030, .0, np.abs(u)))
    strap = np.min([np.abs(z - q - .010 * np.sin(a)) for q in STRAPS], axis=0)
    d = d - .0034 * smooth(.0100, .0088, strap) * (1 - plate_)
    if gown.D:
        v = G.vamp(p)
        d = d - .0010 * fbm(p, .012, 6) * (1 - plate_) + groove(v, .0022, .0018) - sewn(z - .031, y + x) - sewn(strap - .0062, a * .07, .009) * (1 - plate_)
        d = d - .0016 * smooth(-.0110, -.0090, g) * plate_ - fire_lift(flame(u, w - .322, .125)) * plate_ + .0014 * smooth(.0016, .0006, np.abs(z - .197 - .4 * np.abs(u))) * plate_ + .0014 * smooth(.0016, .0006, np.abs(z - .219 - .4 * np.abs(u))) * plate_
    return np.maximum.reduce([d, z - .468, .012 - z])


def boot_paint(p, edge, deep, up):
    x, y, z = p.T
    n = len(p)
    a, _ = angle(p, "BOOT")
    c, r, m, _ = leather(rgb(72, 56, 47), rgb(50, 40, 35), rgb(142, 116, 94))(p, edge, deep, up)
    v = G.vamp(p)
    c = mix(c, c * .55, smooth(.0030, .0012, np.abs(v)))
    c = mix(c, flat(GOLD_DARK, n), np.maximum(thread(v - .0035, y + x, .010) * .7, thread(z - .031, y + x) * .85))
    c = mix(c, flat(rgb(76, 64, 52), n), smooth(.11, .02, z + .05 * fbm(p, .04, 2)) * .45)
    u, w, g = greave_uv(p)
    t = smooth(.0008, -.0008, g)
    ic, ir, im = iron(p, edge, deep)
    c, r, m = mix(c, ic, t), r + (ir - r) * t, m + (im - m) * t
    b, br, bm = bronze(p, edge, deep)
    q = t * smooth(-.0110, -.0095, g)
    q = np.maximum(q, smooth(.4448, .4465, z) * (1 - t))
    c, r, m = mix(c, b, q), r + (br - r) * q, m + (bm - m) * q
    return fire(c, r, m, p, edge, deep, np.where(np.abs(a) < 1.2, flame(u, w - .322, .125), .1), (z - .26) / .125)


def iron(p, edge, deep):
    """Ferro battuto nero coi bordi lucidi."""
    n = len(p)
    c = mix(flat(rgb(80, 73, 69), n), flat(rgb(54, 49, 47), n), fbm(p, .018, 5))
    c = mix(c, flat(rgb(20, 17, 16), n), np.clip(deep * 1.3, 0, .85))
    return mix(c, flat(rgb(170, 158, 146), n), np.clip(edge * 1.2, 0, .75)), np.full(n, .44), np.full(n, .50)


# --- GUANTI (il sinistro) e BRACCIALE ----------------------------------------------------------------------------------------------------------

def back_plate(p):
    """La placca sul dorso della mano: distanza dal bordo, e dal centro."""
    x, y, z = p.T
    u, w = (y - .003) / .027, (.803 - x) / .030
    return np.where(z > 1.462, outline(u, w, SHIELD) * .028, .1), np.hypot(y - .003, x - .800)


def glove(p):
    d = gown.glove(p) + gown.D * .0007 * fbm(p, .010, 6)
    k, mid = back_plate(p)
    top = p[:, 2] > 1.462
    d = d - .0030 * smooth(.0010, -.0010, k)
    if gown.D:
        d = d - .0012 * smooth(-.0050, -.0034, k) * (k < 0) - .0042 * np.sqrt(np.maximum(1 - (mid / .0090) ** 2, 0)) * top
    return np.maximum(d, .578 - p[:, 0])


def glove_paint(p, edge, deep, up):
    c, r, m, _ = leather(rgb(66, 53, 46), rgb(48, 39, 35), rgb(134, 112, 92))(p, edge, deep, up)
    k, mid = back_plate(p)
    b, br, bm = bronze(p, edge, deep)
    t = smooth(.0008, -.0008, k)
    c, r, m = mix(c, b, t), r + (br - r) * t, m + (bm - m) * t
    j = smooth(.0098, .0090, mid) * (p[:, 2] > 1.462)
    jc, jr, _, jg = garnet(p, edge, deep, up)
    return mix(c, jc, j), r + (jr - r) * j, m * (1 - j), jg * j


ARM = (.602, .710)


def arm_at(p):
    x = p[:, 0]
    a, r = angle(p, "GLOVE", 0)
    side = np.abs(a - np.pi / 2)
    side = np.minimum(side, 2 * np.pi - side)                                # 0 sul dorso
    return x, a, r, side


def vambrace(p):
    """Bracciale di ferro con la fiamma sul dorso, orli di bronzo."""
    x, a, r, side = arm_at(p)
    end = ARM[0] - .023 * smooth(1.0, .1, side)                              # sul dorso sale a punta verso il gomito
    rims = smooth(.0100, .0085, np.minimum(np.abs(x - end - .008), np.abs(x - ARM[1] + .008)))
    fine = 0
    if gown.D:
        k = flame((a - np.pi / 2) * r, .650 - x, .098)
        fine = fire_lift(k) * (side < 1.2) + .0022 * np.sqrt(np.maximum(1 - (np.hypot((side - 1.35) * r, (x % .030) - .015) / .0050) ** 2, 0))
    d = tube(p, "GLOVE", .0090, axis=0, bump=.0030 * rims + .0030 * smooth(.9, .0, side) + fine)
    return np.maximum.reduce([d, end - x, x - ARM[1]])


def vambrace_paint(p, edge, deep, up):
    x, a, r, side = arm_at(p)
    n = len(p)
    end = ARM[0] - .023 * smooth(1.0, .1, side)
    c, ro, m = iron(p, edge, deep)
    b, br, bm = bronze(p, edge, deep)
    t = np.maximum(smooth(.0098, .0088, np.minimum(np.abs(x - end - .008), np.abs(x - ARM[1] + .008))), smooth(.0056, .0048, np.hypot((side - 1.35) * r, (x % .030) - .015)))
    c, ro, m = mix(c, b, t), ro + (br - ro) * t, m + (bm - m) * t
    k = flame((a - np.pi / 2) * r, .650 - x, .098)
    return fire(c, ro, m, p, edge, deep, np.where(side < 1.2, k, .1), (.699 - x) / .098)


def furs():
    """Solo il pelo nero attorno al viso: sulle spalle ci sono le scaglie."""
    one = OPENING.fur
    return [one("fur_back", -22, (.003, .010), .35, L=26, roll=9, lift=.30, every=13, loose=True),
            one("fur_face", 34, (.003, .002), .45, L=25, roll=16, lift=.50, every=26, lining=False),
            one("fur_inner", 150, (.002, .004), .30, L=22, roll=9, lift=.40, every=15, loose=True)]


# --- MATERIALI -------------------------------------------------------------------------------------------------------------------------------
_metal = lambda p, e, d, u: (*bronze(p, e, d), 0)
PAINT = dict(robe=robe_paint, skirt=skirt_paint, hide=hide_paint, tunic=tunic_paint, under=under_paint, shirt=lambda p, e, d, u: fabric(wool(p, BLOOD * .62, BLOOD_DARK * .7, .05), e, d, p), stole=stole_paint, bell=bell_paint, mantle=mantle_paint, shard=shard_paint, belt=belt_paint, metal=_metal, buckle=buckle_paint,
             gem=garnet, glow=glowing, drop=drop, lamp=lamp_paint, dark=lambda p, e, d, u: (*iron(p, e, d), 0), hood=hood_paint, crown=crown_paint, trousers=trousers_paint, boot=boot_paint, glove=glove_paint, vambrace=vambrace_paint,
             purse=leather(rgb(78, 58, 47), rgb(54, 41, 35), rgb(146, 116, 90)), thong=leather(rgb(84, 60, 44), rgb(58, 42, 33), rgb(146, 112, 80)), sole=S.PAINT["sole"], twine=lambda p, e, d, u: fabric(wool(p, GOLD, GOLD_DARK, .03), e, d, p))

# --- PEZZI: forme e materiali, scatola, passo, triangoli, atlante ----------------------------------------------------------------------------
skirt, hide = half(cloth(skirt_outer, skirt_edge, .008)), half(cloth(hide_outer, hide_edge, .007))
stole, bell = cloth(stole_outer, S.stole_edge, .007), cloth(bell_outer, bell_edge, .008)
hood = half(cloth(hood_outer, hood_edge, S.hood_thick))
PARTS = {
    "robe": ([(robe, "robe")], (0, -.24, 1.02), (.26, .16, 1.52), .005, 230, "coat"),
    "skirt": ([(skirt, "skirt")], (0, -.32, .28), (.39, .30, 1.13), .005, 620, "coat"),
    "hide": ([(hide, "hide")], (0, -.34, .58), (.42, .33, 1.12), .0045, 380, "coat"),
    "tunic": ([(S.tunic, "tunic")], (0, -.27, .53), (.32, -.03, 1.11), .005, 120, "coat"),
    "shirt": ([(half(S.shirt), "shirt")], (0, -.22, 1.38), (.15, .09, 1.60), .004, 60, "coat"),
    "under": ([(S.under, "under")], (.41, -.09, 1.38), (.75, .12, 1.57), .004, 130, "coat"),
    "bell": ([(bell, "bell")], (.15, -.16, 1.28), (.60, .17, 1.60), .005, 420, "coat"),
    "mantle": ([(mantle, "mantle")], (0, -.25, 1.10), (.38, .20, 1.63), .0045, 300, "coat"),
    "shards": ([(shards, "shard")], (0, 0, 0), (1, 1, 1), .004, 1, "coat"),
    "belt": ([(half(belt), "belt")], (0, -.23, 1.05), (.23, .12, 1.20), .004, 110, "coat"),
    "buckle": ([(buckle, "buckle"), (ember_stone, "glow")], (-.07, -.25, 1.05), (.07, -.18, 1.20), .003, 170, "coat"),
    "clips": ([(half(clips), "metal"), (half(clip_gems), "gem")], (0, -.24, 1.15), (.06, -.13, 1.33), .0022, 130, "coat"),
    "stole": ([(stole, "stole")], (-.09, -.28, .47), (.09, -.10, 1.13), .004, 170, "coat"),
    "fringe": ([(half(S.fringe), "twine")], (0, -.28, .42), (.08, -.17, .58), .003, 80, "coat"),
    "charms": ([(lamp, "lamp"), (lamp_chain, "dark"), (pendants, "metal"), (pendant_gems, "gem"), (G.pouch, "purse"), (G.pouch_tie, "thong")], (-.40, -.36, .80), (.40, .12, 1.11), .0032, 640, "coat"),
    "clasps": ([(half(clasp), "metal"), (half(clasp_gem), "gem")], (0, -.27, 1.35), (.14, -.13, 1.46), .002, 110, "coat"),
    "chain": ([(chain, "metal")], (-.12, -.27, 1.31), (.12, -.12, 1.42), .0024, 150, "coat"),
    "core": ([(core, "metal"), (core_gem, "drop")], (-.03, -.24, 1.26), (.03, -.13, 1.38), .0018, 90, "coat"),
    "hood": ([(hood, "hood")], (0, -.26, 1.44), (.24, .20, 1.93), .0045, 760, "helmet"),
    "crown": ([(half(crown_band), "crown")], (0, -.25, 1.74), (.20, .20, 1.95), .0022, 760, "helmet"),
    "jewel": ([(half(jewel), "metal"), (half(jewel_gem), "drop")], (0, -.24, 1.80), (.035, -.14, 1.90), .0018, 70, "helmet"),
    "gloves": ([(glove, "glove")], (.56, -.11, 1.38), (.96, .09, 1.56), .003, 870, "bracers"),
    "vambrace": ([(vambrace, "vambrace")], (.54, -.07, 1.38), (.72, .11, 1.57), .003, 170, "bracers"),
    "trousers": ([(S.trousers, "trousers")], (0, -.22, .05), (.28, .13, 1.13), .005, 1350, "trousers"),
    "boots": ([(boot, "boot"), (G.sole, "sole")], (.06, -.26, -.01), (.28, .14, .49), .004, 900, "boots"),
}
MADE = {"shards": _shard_mesh()}
UNSEEN = {"under": back_of(S.under_outer, S.under_edge, .015), "robe": back_of(robe_outer, robe_edge), "skirt": skirt_unseen, "hide": back_of(hide_outer, hide_edge, .010), "tunic": S.tunic_unseen,
          "stole": back_of(stole_outer, S.stole_edge, .006), "bell": back_of(bell_outer, bell_edge, .006), "mantle": back_of(mantle_outer, mantle_edge, .02), "hood": back_of(hood_outer, hood_edge, .05),
          "trousers": S.trousers_unseen, "gloves": S.glove_unseen, "vambrace": S.wraps_unseen}
ATLASES = {"coat": 1.0, "helmet": 1.0, "bracers": 1.0, "trousers": 1.0, "boots": 1.0}
HALVED = ("robe", "skirt", "hide", "tunic", "shirt", "mantle", "belt", "clips", "fringe", "clasps", "hood", "crown", "jewel", "trousers")
MIRRORED = ("under", "bell", "shards", "gloves", "vambrace", "boots", *HALVED)
DENSITY = {"clasps": 1.6, "chain": 1.0, "core": 1.8, "buckle": 1.8, "clips": 1.4, "charms": 1.2, "stole": 1.6, "tunic": .55, "under": .6, "shirt": .5, "belt": 1.35, "mantle": .55, "jewel": 1.8, "crown": 1.3, "shards": .85}
THIN = ("clasps", "chain", "core", "buckle", "clips", "charms", "fringe", "stole", "gloves", "vambrace", "shirt", "jewel", "crown", "shards")
FINE = ("clasps", "chain", "core", "buckle", "clips", "charms", "stole", "belt", "gloves", "vambrace", "boots", "hood", "jewel", "crown", "hide", "shards")
_of = lambda item: [k for k, v in PARTS.items() if v[5] == item]
NEAR = {k: _of(v[5]) for k, v in PARTS.items()}
