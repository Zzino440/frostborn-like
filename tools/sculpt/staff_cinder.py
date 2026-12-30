"""Bastone del drago, l'epico del mago (`weapon_staff_cinder`), compagno della veste della brace: frassino bruciato che diventa un drago da prua di nave
lunga. Il collo a scaglie di carbone gira attorno alla brace, la zampa la artiglia e la testa le sta sopra, a fauci aperte. Il drago è una bestia vera, non un
ornamento (l'utente, 2026-12-30: il primo «sembra un giocattolo»): cranio a cuneo, arcate sugli occhi, corna e spine tutte diverse. Sull'asta lingue di fuoco orlate di bronzo che ardono di più verso l'alto (e quando il colpo si carica). Puntale, anelli e bronzo vengono da staff_seer.py; comandi: staves.py."""
import numpy as np
from scipy.interpolate import PchipInterpolator
from scipy.spatial import cKDTree

import staff_seer as S
import staves
from gown import RUNES, strokes
from paint import flat, mix, rgb
from sdf import F, V, cells, egg, fbm, join, limb, noise, ring, smooth
from staves import coal, cracks, embers, finish, grain, line, span, stick, strand, turning, wrapped

ALSO = (staves, S)
D = 1.0
GRIP, HANDLE = S.GRIP, S.HANDLE
FACING = 55                                                         # gradi: così in mano il drago guarda dove guarda il mago
R = line([(-.02, .0140), (.06, .0148), (.35, .0163), (.70, .0166), (.95, .0160), (1.23, .0160), (1.36, .0172)])
COAL, HOT = (0, -.004, 1.592), (.0430, .0420, .0500)
CHAR = rgb(92, 73, 60), rgb(63, 50, 42), rgb(36, 29, 25)           # legno e scaglie di carbone: caldi, se no la luce del gioco li fa blu
BLOOD, BLOOD_DARK, GOLD = rgb(134, 42, 28), rgb(86, 28, 22), rgb(206, 146, 66)
FIRE = rgb(214, 88, 24)


# --- asta ------------------------------------------------------------------------------------------------------------------------------------

SKIN = .0163
AROUND = 2 * np.pi * SKIN
INLAID = (.176, .906)                                               # dove l'asta è bruciata e ci sale il fuoco


def _flames():
    """Il fuoco che sale, davanti e dietro, sull'asta srotolata: punti (arco, quota) e mezza grossezza."""
    dots, half = [], []
    for side in (0, 1):
        base, sway = side * AROUND / 2, (1, -1)[side]
        x = lambda h: base + sway * .0080 * np.sin((h - .19) * 2 * np.pi / .176)
        z = np.linspace(INLAID[0] + .012, INLAID[1] - .012, 2600)
        dots.append(np.stack([x(z), z], 1))
        half.append(np.interp(z, (z[0], z[0] + .05, z[-1] - .06, z[-1]), (.0052, .0040, .0034, .0004)))
        for k, h in enumerate(np.arange(INLAID[0] + .020, INLAID[1] - .085, .044)):              # le lingue, che si piegano e scappano in su
            t = np.linspace(0, 1, 140)
            way = sway * (1 if k % 2 else -1)
            dots.append(np.stack([x(h) + way * (.0205 * np.sin(t * 2.35) ** 1.0 - .0030 * t), h + .066 * t ** 1.25], 1))
            half.append(.0046 * (1 - t) ** .8 * (.55 + 1.1 * t * (1 - t) * 2) + .0002)
    return np.concatenate(dots), np.concatenate(half).astype(F)


FLAME, FLAME_HALF = _flames()
FLAMES = cKDTree(np.concatenate([FLAME + (k * AROUND, 0) for k in (-1, 0, 1)]))


def licks(q):
    """Distanza dal fuoco intagliato (sotto zero = dentro)."""
    far, i = FLAMES.query(np.stack([turning(q)[0] * SKIN, q[:, 2]], 1), k=5)
    return (far - FLAME_HALF[i % len(FLAME)]).min(1).astype(F)


def burnt(z):
    return smooth(INLAID[0], INLAID[0] + .002, z) * smooth(INLAID[1], INLAID[1] - .002, z)


def shaft(p):
    a, far = turning(p)
    z = p[:, 2]
    r = R(z)[0] + .0003 * np.sin(a * 2 + z * 9)
    for at, high in ((.1700, .0024), (.9120, .0026), (.9455, .0024), (1.250, .0024)):
        r = r + high * np.exp(-((z - at) / .0036) ** 2)
    if D:
        zone, d = burnt(z), licks(p)
        in_, nail = S.tongue(p)
        out = smooth(.0010, .0022, d)
        r = r + .0006 * (grain(p) - .5) - zone * out * .0014 * smooth(.12, .02, cracks(p * V(1, 1, .34), .0125, 6))
        r = r + zone * (.0011 * smooth(.0016, .0008, d) * smooth(-.0008, .0, d) - .0012 * smooth(-.0002, -.0010, d))
        r = r + .0012 * in_ + .0010 * nail * in_ + S.wrap(z) * (.0008 + .0011 * np.abs(np.sin(np.pi * (z / .0026 - a / (2 * np.pi)))))
    return (far - r) * .95


# --- presa e manicotto -------------------------------------------------------------------------------------------------------------------------

PITCH = .0215


def coil(p):
    """Il cuoio rosso girato a elica, col filo di bronzo ritorto nella giunta: distanza, dove si è nella spira, quanto si è dal filo (metri)."""
    d, turn = wrapped(p, .0182, .962, 1.228, .0028, PITCH)
    return d, turn, np.minimum(turn, 1 - turn) * PITCH


def grip(p):
    d, turn, wire = coil(p)
    if D:
        d = d - .0021 * np.sqrt(np.maximum(1 - (wire / .0018) ** 2, 0)) * (.8 + .2 * np.sin(turning(p)[0] * 26)) - .0004 * noise(p, .004, 5)
    return d


SLEEVE = (1.254, 1.316)
SIGNS = ("kenaz", "naudiz", "ansuz", "perth")


def signs(q):
    """Le rune del manicotto, una ogni quarto di giro (0–1)."""
    a, z = turning(q)[0], q[:, 2]
    d = np.full(len(q), 9.0, F)
    for k, name in enumerate(SIGNS):
        arc = np.angle(np.exp(1j * (a - np.radians(20 + 90 * k)))) * .0215
        d = np.minimum(d, strokes(arc / .0120, (z - 1.285) / .0120, RUNES[name]) * .0120)
    return smooth(.0023, .0013, d)


def sleeve(p):
    """Un manicotto di bronzo: due orli a cordone e fra i due le rune che ardono."""
    a, far = turning(p)
    z = p[:, 2]
    r = .0208 + .0034 * np.exp(-((z - SLEEVE[0] - .005) / .0040) ** 2) + .0040 * np.exp(-((z - SLEEVE[1] + .005) / .0042) ** 2)
    if D:
        cord = np.maximum(np.exp(-((z - SLEEVE[0] - .005) / .0040) ** 2), np.exp(-((z - SLEEVE[1] + .005) / .0042) ** 2))
        r = r - .0014 * cord * smooth(.30, .0, np.abs((a * 9 / np.pi + z * 130) % 1.0 - .5)) - .0015 * signs(p) + .0003 * noise(p, .003, 4)
        r = r - .0010 * smooth(.0012, .0005, np.minimum(np.abs(z - 1.2685), np.abs(z - 1.3015)))
    return np.maximum(far - r, span(z, *SLEEVE)) * .9


# --- il collo: una curva che gira attorno alla brace ---------------------------------------------------------------------------------------------

def _spine():
    dots = np.array([(0, 1.312), (0, 1.350), (.007, 1.392), (.036, 1.440), (.076, 1.490), (.104, 1.550), (.108, 1.618), (.088, 1.684), (.044, 1.728), (-.012, 1.738)])
    way = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(dots, axis=0), axis=1))])
    fine = np.linspace(0, way[-1], 1400)
    c = PchipInterpolator(way, dots)(fine)
    for _ in range(60):                                                                   # liscia gli spigoli dei punti
        c[1:-1] = (c[:-2] + c[1:-1] * 2 + c[2:]) / 4
    t = np.gradient(c, axis=0)
    for _ in range(200):
        t[1:-1] = (t[:-2] + t[1:-1] * 2 + t[2:]) / 4
    t /= np.linalg.norm(t, axis=1, keepdims=True)
    run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(c, axis=0), axis=1))])
    return c.astype(F), t.astype(F), run.astype(F)


SPINE, ALONG, RUN = _spine()
SPINES = cKDTree(SPINE)
LONG = float(RUN[-1])
BODY = line([(0, .0172), (.035, .0190), (.10, .0246), (.17, .0264), (.26, .0238), (.34, .0214), (.40, .0220), (LONG, .0250)])        # petto pieno, gola più stretta, e di nuovo grosso alla nuca


def neck_at(p):
    """Dove si è sul collo: metri da sotto, metri in fuori (verso la schiena), di lato."""
    _, i = SPINES.query(p[:, 1:])
    r = p[:, 1:] - SPINE[i]
    t = ALONG[i]
    ds = (r * t).sum(1)
    return RUN[i] + ds, r[:, 0] * t[:, 1] - r[:, 1] * t[:, 0], p[:, 0]


def scales(s, a, n=12, tall=.0170):
    """Scaglie a punta, una fila sfalsata sull'altra, la punta verso la coda: quanto sporgono (0–1), dove si è nella scaglia (0 in mezzo, 1 sull'orlo), quale."""
    best, core, who = np.zeros(len(s), F), np.ones(len(s), F), np.zeros(len(s), F)
    for k in (0, 1):
        row = np.floor(s / tall + .5 * k) - .5 * k
        t = s / tall - row                                                               # 0 in punta, 1 alla radice
        turn = a / (2 * np.pi) * n + .5 * (row * 2 % 2)
        side = np.abs(turn % 1.0 - .5) / np.maximum(.55 * np.clip(t * 1.25 + .02, 0, 1) ** .72, .02)
        high = np.where(side < 1, 1.0 - .72 * t - .34 * side, 0)
        core, who, best = np.where(high > best, side, core), np.where(high > best, np.floor(turn) * 7.3 + row * 3.1, who), np.maximum(best, high)
    return best, core, who


def belly(a):
    """Dove il collo guarda la brace: lì ha le piastre larghe del ventre (0–1)."""
    return smooth(.84, .72, np.abs(a))


def plates(s, a):
    """Le piastre del ventre, storte e una sull'altra: dove si è in quella (0 in basso, 1 in cima)."""
    return (s / .0140 + .55 * a * a + .16 * np.sin(s * 210)) % 1.0


def neck(p):
    s, out, x = neck_at(p)
    x, out = x * 1.10, out * .94                                                          # più alto che largo, come un collo di bestia
    far = np.hypot(out, x)
    a = np.arctan2(x, -out)
    r = BODY(np.clip(s, 0, LONG))[0] * (1 + .05 * np.sin(s * 34 + 1) * smooth(.8, 2.0, np.abs(a)))
    if D:
        high, core, who = scales(s, a)
        low = belly(a)
        big = .75 + .5 * (np.sin(who * 12.9) * .5 + .5)
        keel = smooth(.20, .0, core) * (high > 0)
        r = r + (1 - low) * (.0042 * high * big - .0016 + .0011 * keel) + low * (.0030 * (1 - plates(s, a)) - .0012)
        r = r - .0005 * smooth(.09, .02, cracks(p, .009, 5)) + .0005 * (noise(p, .004, 3) - .5)
    return np.maximum(far - r, np.maximum(-s, s - LONG - .012)) * .70


#          lungo il collo, altezza, larghezza al piede: spine d'osso, una grande e una piccola
THORNS = [(0.052, 0.014, 0.013), (0.078, 0.025, 0.016), (0.102, 0.017, 0.013), (0.130, 0.042, 0.020), (0.156, 0.020, 0.015), (0.186, 0.052, 0.024), (0.214, 0.025, 0.016), (0.246, 0.061, 0.026), (0.276, 0.029, 0.018), (0.308, 0.064, 0.027), (0.338, 0.030, 0.018), (0.369, 0.058, 0.025), (0.397, 0.026, 0.016), (0.424, 0.045, 0.021)]


def _thorns():
    """Di ogni spina i tre pezzi della curva: centro, direzione del dorso, mezza larghezza."""
    out = []
    for k, (s, tall, wide) in enumerate(THORNS):
        i = int(np.searchsorted(RUN, s))
        t, c = ALONG[i].astype(float), SPINE[i].astype(float)
        n = np.array([t[1], -t[0]])
        lean = np.radians(26 + 5 * np.sin(k * 2.3))
        root = c + n * (float(BODY(np.array([s]))[0][0]) / .94 - .004)
        dots = []
        for w in (0, .36, .72, 1.0):                                                      # si piega sempre di più verso la coda
            b = lean + w * .55
            dots.append(root + (n * np.cos(b) - t * np.sin(b)) * tall * w)
        out.append((np.array(dots), t, wide / 2 * np.array([1.0, .62, .32, .0])))
    return out


CREST = _thorns()


def spines():
    """Le spine fatte a mano (20 triangoli l'una): lama davanti, dorso largo dietro."""
    v, t = [], []
    for dots, way, half in CREST:
        b = len(v)
        for c, h in zip(dots[:3], half):
            v += [(0, *(c + way * h)), (h * .52, *(c - way * h * .25)), (0, *(c - way * h)), (-h * .52, *(c - way * h * .25))]
        v.append((0, *dots[3]))
        for i in range(2):
            for k in range(4):
                a, c, d, e = b + 4 * i + k, b + 4 * i + (k + 1) % 4, b + 4 * i + 4 + (k + 1) % 4, b + 4 * i + 4 + k
                t += [(a, c, d), (a, d, e)]
        t += [(b + 8 + k, b + 8 + (k + 1) % 4, b + 12) for k in range(4)]
    return outward(np.array(v, F), np.array(t, np.int32), [np.concatenate([np.zeros((4, 1)), d], 1) for d, _, _ in CREST])


def outward(v, t, axes):
    """Le facce tutte rivolte in fuori, dalla linea di mezzo più vicina."""
    a = np.concatenate([x[:-1] + (x[1:] - x[:-1]) * k for x in axes for k in (0, .5, 1)])
    mid = v[t].mean(1)
    near = a[cKDTree(a).query(mid)[1]]
    out = (np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]]) * (mid - near)).sum(1) < 0
    t[out] = t[out][:, ::-1]
    return v, t


def crest_at(p):
    """La spina più vicina: distanza e quanto si è in alto (0–1)."""
    best, high = np.full(len(p), 9.0, F), np.zeros(len(p), F)
    q = p * V(1.7, 1, 1)
    for dots, _, half in CREST:
        for i in range(3):
            a, b = (0, *dots[i]), (0, *dots[i + 1])
            d = limb(q, a, b, max(half[i], .0005) * .92, max(half[i + 1], .0005) * .92)
            ab = V(*b) - V(*a)
            w = (i + np.clip((q - V(*a)) @ ab / (ab @ ab), 0, 1)) / 3
            high, best = np.where(d < best, w, high), np.minimum(best, d)
    return best, high


def crest(p):
    d, w = crest_at(p)
    return (d - D * .0006 * (noise(p, .0035, 3) - .5)) * .6


# --- la testa ----------------------------------------------------------------------------------------------------------------------------------
# Di profilo, stesa dritta: `s` va dalla nuca al naso, `h` è sopra la linea delle fauci, `x` di lato. Un cuneo: largo agli zigomi, stretto al muso.

DOWN = np.radians(20)
NAPE = V(0, -.010, 1.736)
FORWARD, OVER = V(0, -np.cos(DOWN), -np.sin(DOWN)), V(0, -np.sin(DOWN), np.cos(DOWN))
#                     s,     sopra,  sotto, mezza larghezza
UPPER = np.array([(-.040, .0210, -.0280, .0215), (-.006, .0300, -.0290, .0290), (.024, .0325, -.0230, .0325), (.046, .0265, -.0130, .0295), (.064, .0190, -.0085, .0240), (.090, .0148, -.0070, .0204),
                  (.120, .0126, -.0070, .0174), (.144, .0110, -.0080, .0148), (.160, .0068, -.0112, .0110), (.170, .0000, -.0128, .0054)])
HINGE, GAPE = (.006, -.0210), np.radians(25)
LOWER = np.array([(-.018, .0080, -.0170, .0220), (.014, .0045, -.0180, .0258), (.048, .0010, -.0135, .0200), (.082, .0008, -.0110, .0156), (.108, .0035, -.0115, .0140), (.124, .0075, -.0080, .0085)])
EYE_AT = (.0470, .0095)


def skull(p):
    r = p - NAPE
    return np.abs(p[:, 0]), r @ FORWARD, r @ OVER


def jaw(s, h):
    """Le stesse misure, ma lungo la mandibola aperta."""
    u, v = s - HINGE[0], h - HINGE[1]
    return u * np.cos(GAPE) - v * np.sin(GAPE), u * np.sin(GAPE) + v * np.cos(GAPE)


def on_skull(x, s, h):
    return V(x, 0, 0) + NAPE + FORWARD * s + OVER * h


def on_jaw(x, s, h):
    c, n = np.cos(GAPE), np.sin(GAPE)
    return on_skull(x, HINGE[0] + s * c + h * n, HINGE[1] - s * n + h * c)


def slab(x, s, h, table, power=2.3, roof=.45):
    """Un muso fatto di sezioni: sopra, sotto e largo lungo `s`; in cima si stringe di `roof`."""
    top, low, wide = (np.interp(s, table[:, 0], table[:, k]).astype(F) for k in (1, 2, 3))
    tall, mid = (top - low) / 2, (top + low) / 2
    t = (h - mid) / tall
    wide = wide * (1 - roof * np.clip(t + .25, 0, 1.3) ** 1.6 / 1.43)
    f = ((x / wide) ** power + np.abs(t) ** power) ** (1 / power)
    return np.maximum((f - 1) * np.minimum(wide, tall) * .8, np.maximum(table[0, 0] - s, s - table[-1, 0]))


def almond(s, h):
    """L'occhio, piccolo e infossato: scende verso il naso. Sotto 1 = dentro."""
    u = (s - EYE_AT[0]) / .0086
    v = (h - EYE_AT[1] + .45 * (s - EYE_AT[0])) / .0046
    return np.abs(v) + np.minimum(u * u, 4)


def path(q, dots, on, k=.003):
    d = np.full(len(q), 9.0, F)
    for (*a, ra), (*b, rb) in zip(dots, dots[1:]):
        d = join(d, limb(q, on(*a), on(*b), ra, rb), k)
    return d


BROW = [(.0110, .0720, .0125, .0044), (.0215, .0520, .0200, .0062), (.0275, .0290, .0255, .0066), (.0320, .0060, .0350, .0010)]        # l'arcata, che finisce in una punta
CHEEK = [(.0195, .0700, -.0020, .0050), (.0290, .0420, -.0030, .0078), (.0330, .0140, -.0080, .0092), (.0345, -.0140, -.0100, .0070)]
RIDGE = ((.018, .0300, .0110), (.040, .0265, .0100), (.060, .0195, .0095), (.080, .0160, .0080), (.099, .0135, .0066))                  # le punte in fila sul naso: dove, quota, altezza


def head(p):
    q = np.stack([np.abs(p[:, 0]), p[:, 1], p[:, 2]], 1)
    x, s, h = skull(p)
    js, jh = jaw(s, h)
    d = slab(x, s, h, UPPER)
    d = join(d, path(q, CHEEK, on_skull), .007)
    d = -join(-d, egg(q, on_skull(.0315, *EYE_AT), (.0085, .0125, .0085)), .004)                                                      # l'orbita
    d = join(d, egg(q, on_skull(.0225, *EYE_AT), (.0050, .0078, .0060)), .002)
    d = join(d, path(q, BROW, on_skull), .004)
    d = join(d, limb(q, on_skull(.0088, .1120, .0095), on_skull(.0094, .1440, .0092), .0046, .0056), .005)                             # le narici, gonfie
    d = join(d, limb(q, on_skull(.0145, .1400, -.0060), on_skull(.0135, .1500, -.0080), .0050, .0050), .005)                           # il labbro sopra le zanne
    for at, high, tall in RIDGE:
        d = join(d, limb(p, on_skull(0, at, high - .003), on_skull(0, at - tall * .9, high + tall * .8), tall * .52, .0008), .004)
    low = slab(x, js, jh, LOWER, 2.4, -.12)
    low = join(low, egg(q, on_jaw(.0185, .0060, -.0040), (.0120, .0260, .0170)), .008)                                                 # il muscolo della mascella
    for at, big in ((.108, .0060), (.084, .0048), (.058, .0044)):                                                                      # le punte sotto il mento
        low = join(low, limb(p, on_jaw(0, at, -.0070), on_jaw(0, at - .020, -.0125 - big * 2.6), big, .0008), .004)
    d = join(d, low, .005)
    if D:
        side = smooth(.009, .014, x)
        eye = almond(s, h)
        d = d + side * (.0014 * smooth(1.55, 1.10, eye) - .0016 * np.sqrt(np.clip(1 - eye, 0, 1)))
        d = d + .0040 * smooth(1.0, .3, np.hypot((s - .1500 + .3 * (h - .0095)) / .0048, (h - .0100) / .0024)) * smooth(.006, .010, x)     # il buco del naso
        edge, who, lips = hided(p, x, s, h, js, jh)
        d = d - .0017 * smooth(.02, .30, edge) * (.6 + .8 * who) + .0010
        d = d - .0012 * lips
        d = d + .0008 * smooth(.0010, .0003, np.abs(lip(s, h, js, jh))) * side
        d = d + .0005 * (noise(p, .0030, 4) - .5)
    return d * .66


def hided(p, x, s, h, js, jh):
    """Le placche della testa, irregolari: larghe sulla fronte e piccole sulle guance. Distanza dalla fessura, un numero per placca (0–1), le squame in fila sulle labbra (0–1)."""
    q = p + (np.stack([noise(p, .012, 3), noise(p, .012, 5), noise(p, .012, 8)], 1) - .5) * .005
    big = smooth(.006, .020, h) * smooth(.090, .060, s) * smooth(.022, .014, x)
    a1, a2 = cells(q * V(1, .78, 1), .0070, 4)
    b1, b2 = cells(q * V(1, .70, 1), .0125, 7)
    edge = (a2 - a1) * (1 - big) + (b2 - b1) * big
    who = noise(p, .0065, 11)
    up = smooth(.0062, .0046, np.abs(h + .0025)) * (s > .055) * (s < .162) * (jh > .0)
    low = smooth(.0050, .0036, np.abs(jh + .0035)) * (js > .030) * (js < .118)
    beads = np.sqrt(np.abs(np.sin(np.where(up > low, s, js) * np.pi / .0088)))
    return edge, who, np.maximum(up, low) * beads


def lip(s, h, js, jh):
    """L'orlo delle labbra: una riga incisa lungo le fauci."""
    up = np.where((s > .030) & (s < .164), h + .0072, 9.0)
    low = np.where((js > .020) & (js < .120), jh - .0002, 9.0)
    return np.where(np.abs(up) < np.abs(low), up, low)


def _fangs():
    """Le zanne di una metà, tutte diverse e piegate indietro. Radice, mezzo, punta, grossezza."""
    out = []
    for low, on, table, rows in ((False, on_skull, UPPER, ((.160, .0100, .0026), (.146, .0230, .0040), (.130, .0095, .0026), (.115, .0135, .0030), (.100, .0085, .0025), (.086, .0110, .0027), (.072, .0070, .0023))),
                                 (True, on_jaw, LOWER, ((.116, .0205, .0037), (.101, .0085, .0025), (.087, .0120, .0028), (.073, .0075, .0024), (.060, .0085, .0024)))):
        way = 1 if low else -1
        for s, tall, big in rows:
            x = float(np.interp(s, table[:, 0], table[:, 3])) * (.80 if low else .84) - .0012
            base = float(np.interp(s, table[:, 0], table[:, 1 if low else 2])) - way * .0022
            out.append((on(x, s, base), on(x * 1.02, s - tall * .06, base + way * tall * .55), on(x * .96, s - tall * .32, base + way * tall), big))
    return out


FANGS = _fangs()


def spikes(sides=4):
    """Le zanne fatte a mano: una punta a quattro facce, piegata se è grande."""
    v, t, axes = [], [], []
    for mirror in (1, -1):
        for a, m, b, big in FANGS:
            a, m, b = (np.array(k, float) * (mirror, 1, 1) for k in (a, m, b))
            way = (b - a) / np.linalg.norm(b - a)
            u = np.cross(way, (1, 0, 0))
            u /= np.linalg.norm(u)
            w = np.cross(way, u)
            rings = ((a, 1.15), (m, .72)) if big > .0028 else ((a, 1.15),)
            for i, (c, k) in enumerate(rings):
                v += [c + (u * np.cos(j * 2 * np.pi / sides) + w * np.sin(j * 2 * np.pi / sides)) * big * k for j in range(sides)]
            v.append(b)
            end = len(v) - 1
            first = end - sides * len(rings)
            for j in range(sides):
                n = (j + 1) % sides
                if len(rings) > 1:
                    t += [(first + j, first + n, first + sides + n), (first + j, first + sides + n, first + sides + j)]
                t.append((end - sides + j, end - sides + n, end))
            axes.append(np.stack([a, m, b]))
    return outward(np.array(v, F), np.array(t, np.int32), axes)


def teeth(p):
    q = np.stack([np.abs(p[:, 0]), p[:, 1], p[:, 2]], 1)
    d = np.full(len(q), 9.0, F)
    for a, m, b, big in FANGS:
        d = np.minimum(d, join(limb(q, a, m, big, big * .66), limb(q, m, b, big * .66, .0004), .001))
    return d


def tongue(p):
    """La lingua, bassa nella mandibola, con la punta che si alza."""
    dots = [(0, .000, .0080, .0095), (0, .035, .0085, .0088), (0, .068, .0070, .0072), (0, .094, .0100, .0052), (0, .113, .0175, .0014)]
    q = p.copy()
    q[:, 0] *= .95
    d = path(q, dots, on_jaw)
    if D:
        d = d + .0010 * smooth(.0012, .0003, np.abs(p[:, 0]))
    return d


#            di lato, lungo il cranio, sopra, grossezza
HORN = [(.0180, .0020, .0240, .0125), (.0270, -.0260, .0370, .0122), (.0380, -.0580, .0470, .0104), (.0480, -.0920, .0500, .0082), (.0530, -.1240, .0540, .0058), (.0510, -.1500, .0680, .0032), (.0460, -.1640, .0850, .0006)]
SIDE = [(.0270, .0000, .0080, .0088), (.0400, -.0280, .0130, .0076), (.0520, -.0580, .0130, .0052), (.0580, -.0840, .0200, .0006)]
SPURS = ([(.0300, -.0060, -.0090, .0076), (.0420, -.0300, -.0090, .0052), (.0480, -.0530, -.0030, .0006)], [(.0260, -.0060, -.0240, .0066), (.0350, -.0280, -.0290, .0042), (.0390, -.0480, -.0270, .0006)],
         [(.0100, -.0140, .0290, .0066), (.0125, -.0380, .0450, .0044), (.0120, -.0560, .0620, .0006)])
_TIP = on_skull(*HORN[-1][:3])
POINTS = (("TipL", tuple(float(i) for i in _TIP)), ("TipR", (-float(_TIP[0]), float(_TIP[1]), float(_TIP[2]))))                          # dove arde quando parte il colpo forte (Staff)


def horn_at(p):
    """Distanza dal corno più vicino e quanto si è verso la punta (0–1)."""
    q = np.stack([np.abs(p[:, 0]), p[:, 1], p[:, 2]], 1)
    best, high = np.full(len(p), 9.0, F), np.zeros(len(p), F)
    for dots in (HORN, SIDE, *SPURS):
        d = path(q, dots, on_skull, .004)
        a, b = on_skull(*dots[0][:3]), on_skull(*dots[-1][:3])
        w = np.clip((q - a) @ (b - a) / ((b - a) @ (b - a)), 0, 1)
        high, best = np.where(d < best, w, high), np.minimum(best, d)
    return best, high


def horns(p):
    d, w = horn_at(p)
    if D:
        ring = np.abs(np.sin(w * 46 * (1 - .35 * w) + 2 * noise(p, .010, 6)))
        d = d - .0012 * (ring ** .6 - .5) * smooth(1.0, .55, w) - .0009 * (noise(p * V(1, .4, 1), .004, 4) - .5)
    return d * .85


# --- la zampa che artiglia la brace ---------------------------------------------------------------------------------------------------------------

TOES = [np.radians(a) for a in (38, 142, -38, -142)]
#      quota, lontananza dall'asse, grossezza: le nocche sporgono
TOE = [(1.524, .008, .0092), (1.531, .028, .0074), (1.543, .0440, .0086), (1.566, .0545, .0064), (1.590, .0550, .0072), (1.600, .0535, .0058)]
NAIL = [(1.598, .0540, .0058), (1.616, .0500, .0046), (1.632, .0400, .0026), (1.640, .0290, .0005)]


def toe(p, dots, k=.003):
    d = np.full(len(p), 9.0, F)
    for a in TOES:
        at = [(np.sin(a) * r, COAL[1] - np.cos(a) * r, z) for z, r, _ in dots]
        for i in range(len(dots) - 1):
            d = join(d, limb(p, at[i], at[i + 1], dots[i][2], dots[i + 1][2]), k)
    return d


def leg(p):
    """La zampa del drago: esce dal petto, il polso, le dita con le nocche."""
    d = join(limb(p, (0, .016, 1.402), (0, -.012, 1.446), .0165, .0128), limb(p, (0, -.012, 1.446), (0, -.005, 1.500), .0128, .0092), .008)
    d = join(d, egg(p, (0, -.004, 1.522), (.0165, .0165, .0120)), .007)
    d = join(d, toe(p, TOE), .004)
    if D:
        edge = np.subtract(*cells(p * V(1, 1, .8), .0068, 9)[::-1])
        d = d - .0015 * smooth(.02, .30, edge) + .0008
        wrinkle = np.abs((np.linalg.norm(p - V(*COAL), axis=1) - .046) % .0050 - .0025)
        d = d + .0005 * smooth(.0010, .0003, wrinkle) * (p[:, 2] > 1.530)
    return d * .75


def nails(p):
    return toe(p, NAIL, .002) - D * .0005 * (noise(p * V(1, 1, .4), .003, 4) - .5)


def shackle(p):
    """Il bracciale di bronzo al polso."""
    q = p - V(0, -.0068, 1.4790)
    r, z = np.hypot(q[:, 0], q[:, 1]), np.abs(q[:, 2])
    prof = .0128 + .0022 * np.sqrt(np.maximum(1 - (z / .0068) ** 2, 0))
    if D:
        prof = prof - .0011 * smooth(.0011, .0004, np.abs(z - .0036))
    return np.maximum(r - prof, z - .0068) * .9


def ember(p):
    return coal(p, COAL, HOT, 9) - D * .0010 * (noise(p, .006, 2) - .5)


# --- quello che porta ---------------------------------------------------------------------------------------------------------------------------

TIE, WIDE, LOW = 1.3310, .0300, 1.110
TAIL = line([(1.340, .0225, -52), (1.314, .0305, -54), (1.270, .0385, -60), (1.215, .0400, -56), (1.160, .0450, -61), (1.100, .0470, -59)])


def tail_at(p):
    far, side = TAIL(p[:, 2])
    s, b = np.radians(side), np.radians(side + 14 * np.sin((p[:, 2] - 1.10) * 26))
    x, y = p[:, 0] - np.sin(s) * far, p[:, 1] + np.cos(s) * far
    return x * np.cos(b) + y * np.sin(b), x * np.sin(b) - y * np.cos(b), p[:, 2] - LOW


def hem(u, low):
    """Metri dall'orlo bruciato, a tre lingue."""
    n = u / WIDE * 2.6 + .35
    k = np.abs(n % 1.0 - .5) * 2
    return low - .034 * (.6 * k ** 1.3 + .4 * k ** 3) * (.75 + .25 * np.sin(np.floor(n) * 2.4 + 1))


def stole(p):
    """La stola: un giro alla base del collo e un capo lungo, bruciato in fondo."""
    _, far = turning(p)
    z = p[:, 2]
    d = np.maximum(np.abs(far - .0195) - .0034, np.abs(z - TIE) - .0125)
    d = join(d, egg(p, S.at(TIE, -50, .0240), (.0100, .0090, .0130)), .003)
    u, h, low = tail_at(p)
    cup = h + 5.0 * u * u
    return np.minimum(d, np.maximum.reduce([np.abs(u) - WIDE / 2, np.abs(cup) - .0016, -hem(u, low) * .55, z - 1.340])) * .85


#         gradi, lontananza, quota in cima, misura
HUNG = ((50, .0335, 1.268, 1.0), (78, .0350, 1.232, .85), (106, .0330, 1.276, .75))


def drops(p):
    """Tre gocce di granato appese alle catenelle."""
    d = np.full(len(p), 9.0, F)
    for side, far, top, k in HUNG:
        d = np.minimum(d, join(egg(p, S.at(top - .024 * k, side, far), (.0080 * k, .0080 * k, .0098 * k)), limb(p, S.at(top - .020 * k, side, far), S.at(top - .004 * k, side, far), .0062 * k, .0016 * k), .003))
    return d


def chains(p):
    d = ring(p, (0, 0, TIE), (0, 0, 1), .0195, .0033)                                     # un anello nascosto sotto la stola: staccati, `solid` li toglieva come briciole
    for side, far, top, k in HUNG:
        d = np.minimum(d, egg(p, S.at(top - .006 * k, side, far), (.0058 * k, .0058 * k, .0068 * k)))
        d = np.minimum(d, limb(p, S.at(top - .033 * k, side, far), S.at(top - .041 * k, side, far), .0034 * k, .0008))
        d = np.minimum(d, strand([S.at(1.338, side, .0215), S.at((1.338 + top) / 2 + .006, side, (.0215 + far) / 2 + .003), S.at(top, side, far)], .0021)(p))
    return d - D * .0006 * np.sin(p[:, 2] * 1500)


# --- colori -------------------------------------------------------------------------------------------------------------------------------------

def climbs(z):
    """Il fuoco dell'asta: piano in basso, vivo verso il drago."""
    return .30 + .55 * smooth(.20, .90, z)


def charred(p, scale=.0125, seed=6):
    """Legno di carbone: scuro e screpolato, con la cenere sulle coste. Colore e crepe (0–1)."""
    n = len(p)
    c = mix(flat(CHAR[0], n), flat(CHAR[1], n), smooth(.30, .72, grain(p))) * (.84 + .3 * noise(p, .004, 6))[:, None]
    crack = smooth(.13, .02, cracks(p * V(1, 1, .34), scale, seed))
    c = mix(c, flat(rgb(128, 116, 106), n), smooth(.60, .80, noise(p * V(1, 1, .4), .008, 12)) * .30)
    return mix(c, flat(CHAR[2] * .8, n), crack * .85), crack


def ash(p, edge, deep, up):
    n, z = len(p), p[:, 2]
    zone, d = burnt(z), licks(p)
    in_, _ = S.tongue(p)
    c, crack = charred(p)
    inside, rim = smooth(-.0001, -.0009, d) * zone, smooth(.0017, .0011, d) * zone
    c, rough, metal, _ = finish(c, edge * .6, deep, rgb(148, 128, 110), .66, .45)
    b, b_rough, b_metal, _ = S.bright(p, edge * .6, deep * .4, up)
    vein = .5 + .5 * np.sin(z * 210 + 5 * noise(p, .012, 3))
    heat = inside * climbs(z) * (.55 + .45 * vein) * (.75 + .5 * noise(p, .007, 5))
    heat = np.maximum(heat, crack * zone * (1 - rim) * smooth(.45, .92, z) * smooth(.45, .70, fbm(p, .045, 8)) * .40)
    shine = np.maximum.reduce([in_, S.wrap(z), rim * (1 - inside)])
    c = mix(c, flat(FIRE, n), inside)
    return mix(c, b, shine), rough + (b_rough - rough) * shine, metal + (b_metal - metal) * shine, np.clip(heat, 0, 1)


def runed(p, edge, deep, up):
    c, rough, metal, _ = S.bright(p, edge, deep, up)
    on = signs(p)
    return mix(c, flat(rgb(60, 26, 14), len(p)), on), rough, metal * (1 - on), on * .72


def hide(p, edge, deep, up):
    n = len(p)
    _, turn, wire = coil(p)
    c = mix(flat(BLOOD, n), flat(BLOOD_DARK, n), smooth(.3, .75, fbm(p, .035, 3))) * (.84 + .30 * noise(p, .0035, 9))[:, None]
    c = c * (.62 + .38 * smooth(.0018, .0050, wire))[:, None]
    c, rough, metal, _ = finish(c, edge * .45, deep * .6, rgb(186, 84, 56), .58, .4)
    on = smooth(.0019, .0014, wire)
    b, b_rough, b_metal, _ = S.bright(p, edge * .7, deep * .5, up)
    return mix(c, b, on), rough + (b_rough - rough) * on, metal + (b_metal - metal) * on, 0


def nearness(p):
    """Quanto si è vicini alla brace (0–1)."""
    return smooth(.150, .050, np.linalg.norm(p - V(*COAL), axis=1))


def hide_of(p, tone, high):
    """Pelle di drago: carbone caldo, ogni placca un po' diversa, cenere dove sporge."""
    n = len(p)
    c = mix(flat(rgb(104, 82, 66), n), flat(rgb(62, 49, 42), n), tone)
    c = mix(c, flat(rgb(112, 58, 38), n), smooth(.52, .74, fbm(p, .045, 9)) * .45)                                                       # chiazze di ruggine
    c = c * (.62 + .50 * high)[:, None] * (.84 + .3 * noise(p, .0028, 6))[:, None]
    return mix(c, flat(rgb(170, 152, 132), n), smooth(.60, .82, noise(p, .010, 12)) * high * .30)


def neck_paint(p, edge, deep, up):
    n = len(p)
    s, out, x = neck_at(p)
    x, out = x * 1.10, out * .94
    a = np.arctan2(x, -out)
    high, core, who = scales(s, a)
    close, alive = nearness(p), smooth(.42, .66, fbm(p, .036, 8))
    c = hide_of(p, .5 + .5 * np.sin(who * 12.9), high)
    c = mix(c, flat(rgb(168, 146, 122), n), smooth(.72, .93, core) * smooth(1.01, .96, core) * (high > .1) * .38)
    heat = np.maximum(smooth(.92, 1.02, core), smooth(.12, .02, high)) * alive * (.10 + .75 * close)
    low, plate = belly(a), plates(s, a)
    under = mix(flat(rgb(132, 96, 68), n), flat(rgb(88, 58, 42), n), noise(p, .008, 4)) * (1.10 - .60 * plate)[:, None]
    c = mix(c, under, low)
    heat = heat * (1 - low) + low * smooth(.88, .98, plate) * (.12 + .60 * close) * (.25 + .75 * alive)
    c, rough, metal, _ = finish(c, edge * .5, deep * (1 - .7 * np.clip(heat * 2, 0, 1)), rgb(180, 156, 130), .60, .42)
    return mix(c, flat(FIRE * .8, n), np.clip(heat, 0, 1)), rough, metal, np.clip(heat, 0, 1)


def leg_paint(p, edge, deep, up):
    n = len(p)
    gap = np.subtract(*cells(p * V(1, 1, .8), .0068, 9)[::-1])
    c = hide_of(p, noise(p, .008, 11), smooth(.02, .30, gap))
    heat = smooth(.10, .02, gap) * nearness(p) * smooth(.45, .65, fbm(p, .020, 8)) * .55
    c, rough, metal, _ = finish(c, edge * .6, deep * .8, rgb(180, 156, 130), .60, .45)
    return mix(c, flat(FIRE * .8, n), heat), rough, metal, heat


def head_paint(p, edge, deep, up):
    n = len(p)
    x, s, h = skull(p)
    js, jh = jaw(s, h)
    side = smooth(.009, .014, x)
    gap, who, lips = hided(p, x, s, h, js, jh)
    c = hide_of(p, who, smooth(.02, .30, gap)) * 1.10
    c = mix(c, flat(rgb(150, 122, 94), n), lips * .45)
    alive = smooth(.46, .68, fbm(p, .034, 5))
    heat = smooth(.09, .02, gap) * alive * (.25 + .45 * smooth(.070, .0, s)) * smooth(.030, .010, h)                                    # la brace nelle fessure, verso la gola
    c, rough, metal, _ = finish(c, edge * .85, deep * .95, rgb(192, 168, 140), .58, .58)
    mouth = mouth_in(s, h, js, jh, x)
    throat = smooth(.075, .015, s)
    c = mix(c, mix(flat(rgb(112, 46, 34), n), flat(FIRE, n), throat) * (.75 + .4 * np.abs(np.sin(s * 520)))[:, None], mouth)
    heat = np.maximum(heat * (1 - mouth), mouth * (.06 + .85 * throat ** 1.5))
    nose = smooth(1.0, .3, np.hypot((s - .1500 + .3 * (h - .0095)) / .0048, (h - .0100) / .0024)) * smooth(.006, .010, x)
    c, heat = mix(c, flat(rgb(24, 14, 11), n), nose * .9), np.maximum(heat, nose * .28)
    eye = almond(s, h)
    lid = smooth(2.6, 1.4, eye) * side
    c = mix(c, flat(rgb(20, 14, 12), n), lid * .92)
    ball = smooth(1.05, .85, eye) * side
    slit = smooth(.0011, .0005, np.abs(s - EYE_AT[0]))
    iris = mix(flat(rgb(250, 132, 30), n), flat(rgb(190, 50, 12), n), smooth(.2, .8, eye))
    c = mix(c, mix(iris, flat(rgb(18, 8, 6), n), slit), ball)
    return c, rough - .35 * ball, metal, np.clip(np.maximum(heat * (1 - lid), ball * (.80 - .30 * smooth(.2, .9, eye)) * (1 - slit)), 0, 1)


def mouth_in(s, h, js, jh, x):
    """Dentro le fauci (0–1): il palato, il fondo e la mandibola di sopra."""
    roof = smooth(-.0050, -.0064, h) * (s > .020) * (jh > .003)
    floor = smooth(-.0004, .0010, jh) * (js > .004) * (h < -.004)
    return np.maximum(roof, floor) * smooth(.0190, .0150, x - .12 * np.clip(.06 - s, 0, 1))


def tooth(p, edge, deep, up):
    """Avorio vecchio: scuro alla radice."""
    n = len(p)
    q = np.stack([np.abs(p[:, 0]), p[:, 1], p[:, 2]], 1)
    w = np.min([np.linalg.norm(q - b, axis=1) / np.linalg.norm(b - a) for a, _, b, _ in FANGS], axis=0)
    c = mix(flat(rgb(214, 192, 150), n), flat(rgb(112, 76, 48), n), smooth(.35, 1.0, w))
    return finish(c * (.86 + .25 * noise(p * V(1, 1, .3), .002, 3))[:, None], edge * .3, deep * .4, rgb(232, 216, 180), .40)


def flaming(p, edge, deep, up):
    """La lingua: carne scura, che arde verso la gola."""
    n = len(p)
    _, s, h = skull(p)
    back = smooth(.085, .015, jaw(s, h)[0])
    return mix(flat(rgb(136, 48, 36), n), flat(rgb(236, 120, 36), n), back) * (.8 + .3 * noise(p, .003, 5))[:, None], np.full(n, .45, F), np.zeros(n, F), .08 + .70 * back


def bone(p, w, edge, deep):
    """Corno: bruno e rigato alla radice, più chiaro a metà, annerito in punta."""
    n = len(p)
    c = mix(flat(rgb(92, 70, 54), n), flat(rgb(168, 140, 108), n), smooth(.05, .55, w))
    c = mix(c, flat(rgb(54, 41, 35), n), smooth(.62, .95, w))
    c = c * (.74 + .45 * fbm(p * V(1, .4, 1), .007, 6))[:, None]
    return finish(c, edge * .7, deep, rgb(206, 182, 148), .50, .5)


def horn_paint(p, edge, deep, up):
    _, w = horn_at(p)
    c, rough, metal, _ = bone(p, w, edge, deep)
    heat = smooth(.12, .03, cracks(p, .0110, 3)) * smooth(.30, .02, w) * smooth(.45, .65, fbm(p, .025, 2)) * .45
    return mix(c, flat(FIRE, len(p)), heat), rough, metal, heat


def nail_paint(p, edge, deep, up):
    return bone(p, smooth(1.596, 1.642, p[:, 2]), edge, deep)


def thorn_paint(p, edge, deep, up):
    """Le spine: osso annerito, con la brace che scalda il piede."""
    _, w = crest_at(p)
    c, rough, metal, _ = bone(p, .15 + .85 * w, edge * .6, deep * .6)
    heat = smooth(.46, .04, w) * (.30 + .70 * smooth(.20, .03, cracks(p, .0085, 7))) * .75
    return mix(c, flat(FIRE, len(p)), np.clip(heat * 1.2, 0, 1)), rough, metal, heat


def garnet(p, edge, deep, up):
    n = len(p)
    return mix(flat(rgb(150, 16, 12), n), flat(rgb(214, 48, 24), n), smooth(.4, .7, fbm(p, .008, 3))), np.full(n, .12, F), np.zeros(n, F), np.full(n, .20, F)


def stole_paint(p, edge, deep, up):
    n, z = len(p), p[:, 2]
    u, h, low = tail_at(p)
    on_tail = np.abs(h + 5.0 * u * u) + np.maximum(np.abs(u) - WIDE / 2, 0) < .0045
    c = mix(flat(BLOOD, n), flat(BLOOD_DARK, n), smooth(.35, .75, fbm(p, .03, 2)) * .7) * (.86 + .22 * (np.sin(u * 5200) * np.sin(z * 5200) * .5 + .5))[:, None]
    side = np.where(on_tail, WIDE / 2 - np.abs(u), .0125 - np.abs(z - TIE))
    c = mix(c, flat(GOLD, n), smooth(.0040, .0034, side))
    c = mix(c, flat(BLOOD_DARK * .7, n), smooth(.0008, .0003, np.abs(side - .0048)) * .8)
    d = np.full(n, 9.0, F)
    for k, name in enumerate(("kenaz", "naudiz", "ansuz", "perth")):
        d = np.minimum(d, strokes(u / .0078, (z - 1.196 - k * .0290) / .0088, RUNES[name]) * .0080)
    c = mix(c, flat(GOLD * 1.08, n), smooth(.0019, .0011, d) * on_tail)
    end = hem(u, low)
    much = smooth(.040, .012, end + .020 * (noise(p, .012, 4) - .5)) * on_tail
    c = mix(c, flat(rgb(40, 33, 30), n), much)
    heat = np.maximum(smooth(.0060, .0020, end), smooth(.10, .02, cracks(p, .0105, 4)) * much * .75) * on_tail * (.55 + .6 * noise(p, .010, 7))
    c = mix(c, flat(FIRE, n), np.clip(heat, 0, 1))
    c, rough, metal, _ = finish(c, edge * .2, deep * .8, rgb(196, 110, 70), .90)
    return c, rough, metal, np.clip(heat, 0, .9)


def coal_paint(p, edge, deep, up):
    c, glow = embers(p - V(*COAL), HOT[0])
    return c, np.full(len(p), .85, F), np.zeros(len(p), F), glow


def lights(name, q, n):
    """La luce della brace su quello che le sta attorno."""
    if name not in ("neck_up", "head", "horns", "leg"):
        return np.zeros(len(q), F)
    way = V(*COAL) - q
    far = np.linalg.norm(way, axis=1)
    face = np.clip((n * way).sum(1) / far, 0, 1)
    return np.clip(.34 * face * smooth(.140, .040, far), 0, 1).astype(F)


PARTS = {
    "ferrule": ([(S.ferrule, "bright")], (-.026, -.026, -.004), (.026, .026, .098), .0026, 66, "staff"),
    **{k: ([(shaft, "ash")], None, None, 0, 0, "staff") for k in ("foot", "shin", "thigh", "neck")},                                   # già fatti: MADE
    "grip": ([(grip, "hide")], (-.028, -.028, .954), (.028, .028, 1.236), .0032, 64, "staff"),
    "collars": ([(S.collars, "bright")], (-.030, -.030, .944), (.030, .030, 1.246), .0024, 100, "staff"),
    "sleeve": ([(sleeve, "runed")], (-.030, -.030, 1.250), (.030, .030, 1.320), .0020, 100, "staff"),
    "neck_up": ([(neck, "neck")], (-.036, -.036, 1.306), (.036, .144, 1.776), .0026, 440, "staff"),
    "crest": ([(crest, "thorn")], None, None, 0, 0, "staff"),
    "head": ([(head, "head")], (-.046, -.186, 1.540), (.046, .042, 1.800), .0015, 1250, "staff"),
    "teeth": ([(teeth, "tooth")], None, None, 0, 0, "staff"),
    "tongue": ([(tongue, "flaming")], (-.020, -.160, 1.600), (.020, .000, 1.740), .0015, 60, "staff"),
    "horns": ([(horns, "horn")], (-.070, -.024, 1.690), (.070, .176, 1.890), .0018, 620, "staff"),
    "leg": ([(leg, "leg"), (nails, "nail")], (-.066, -.072, 1.380), (.066, .064, 1.648), .0016, 560, "staff"),
    "shackle": ([(shackle, "bright")], (-.018, -.026, 1.468), (.018, .012, 1.490), .0012, 60, "staff"),
    "coal": ([(ember, "coal")], (-.050, -.050, 1.532), (.050, .042, 1.652), .0036, 88, "staff"),
    "stole": ([(stole, "stole")], (-.064, -.054, 1.100), (.030, .030, 1.356), .0016, 130, "staff"),
    "charms": ([(drops, "gem"), (chains, "bright")], (-.025, -.040, 1.176), (.050, .026, 1.352), .0014, 260, "staff"),
}
PAINT = {"ash": ash, "bright": S.bright, "runed": runed, "hide": hide, "neck": neck_paint, "thorn": thorn_paint, "nail": nail_paint, "head": head_paint, "tooth": tooth, "flaming": flaming, "leg": leg_paint, "horn": horn_paint, "coal": coal_paint, "stole": stole_paint, "gem": garnet}
MADE = dict(zip(("foot", "shin", "thigh", None, "neck"), stick(lambda z: float(R(np.array([z]))[0][0]), (.088, .360, .645, .956, 1.234, 1.345))))
MADE.update(crest=spines(), teeth=spikes())
UNSEEN = {"grip": lambda m, n: (np.abs(n[:, 2]) > .8) & ((m[:, 2] < .966) | (m[:, 2] > 1.224))}                                   # i tagli, coperti dagli anelli
WHOLE = {"grip": lambda p: turning(p)[1] - .0210}
ATLASES = {"staff": 1.0}
DENSITY = {"foot": .90, "coal": 1.3, "head": 1.45, "teeth": .9, "horns": .85, "neck_up": 1.10, "crest": .85, "leg": .95, "sleeve": 1.2}
SHEETS = ("stole",)
MIRRORED, FINE, THIN = (), tuple(PARTS), ("stole", "charms", "collars", "sleeve", "shackle", "leg", "ferrule", "horns", "head", "teeth", "crest")
NEAR = {"ferrule": ["ferrule", "foot"], "foot": ["foot", "ferrule"], "shin": ["shin"], "thigh": ["thigh", "collars"], "grip": ["grip", "collars"], "collars": ["grip", "collars"], "sleeve": ["sleeve", "stole"],
        "neck": ["neck", "stole", "sleeve"], "neck_up": ["neck_up", "crest", "head", "leg"], "crest": ["crest", "neck_up"], "head": ["head", "horns", "neck_up"], "teeth": ["teeth"], "tongue": ["tongue"], "leg": ["leg", "neck_up", "coal"], "shackle": ["shackle", "leg"], "horns": ["horns", "head"],
        "coal": ["leg"], "stole": ["stole", "neck"], "charms": ["charms", "neck"]}
