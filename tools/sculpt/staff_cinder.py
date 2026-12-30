"""Bastone del drago, l'epico del mago (`weapon_staff_cinder`), compagno della veste della brace: frassino bruciato che diventa un drago da prua di nave
lunga. Il collo a scaglie di carbone gira attorno alla brace e la testa le sta sopra, a fauci aperte; sulla schiena le lame della corona, sull'asta lingue
di fuoco orlate di bronzo che ardono di più verso l'alto (e quando il colpo si carica). Puntale, anelli e bronzo vengono da staff_seer.py; comandi: staves.py."""
import numpy as np
from scipy.interpolate import PchipInterpolator
from scipy.spatial import cKDTree

import staff_seer as S
import staves
from gown import RUNES, strokes
from paint import flat, mix, rgb
from sdf import F, V, egg, fbm, join, limb, noise, ring, smooth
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
    dots = np.array([(0, 1.312), (0, 1.350), (.007, 1.392), (.036, 1.440), (.074, 1.490), (.099, 1.550), (.102, 1.616), (.081, 1.678), (.037, 1.717), (-.016, 1.722)])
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
BODY = line([(0, .0172), (.035, .0178), (.10, .0236), (.18, .0256), (.28, .0238), (.38, .0212), (LONG, .0205)])


def neck_at(p):
    """Dove si è sul collo: metri da sotto, metri in fuori (verso la schiena), di lato."""
    _, i = SPINES.query(p[:, 1:])
    r = p[:, 1:] - SPINE[i]
    t = ALONG[i]
    ds = (r * t).sum(1)
    return RUN[i] + ds, r[:, 0] * t[:, 1] - r[:, 1] * t[:, 0], p[:, 0]


def on_neck(s, out, x=0.0):
    i = int(np.searchsorted(RUN, s))
    t = ALONG[min(i, len(RUN) - 1)]
    c = SPINE[min(i, len(RUN) - 1)] + out * np.array([t[1], -t[0]])
    return x, float(c[0]), float(c[1])


def scales(s, a, n=10, tall=.0200):
    """Scaglie a punta, una fila sfalsata sull'altra, la punta verso la coda: quanto sporgono (0–1), dove si è nella scaglia (0 in mezzo, 1 sull'orlo), quale."""
    best, core, who = np.zeros(len(s), F), np.ones(len(s), F), np.zeros(len(s), F)
    for k in (0, 1):
        row = np.floor(s / tall + .5 * k) - .5 * k
        t = s / tall - row                                                               # 0 in punta, 1 alla radice
        turn = a / (2 * np.pi) * n + .5 * (row * 2 % 2)
        side = np.abs(turn % 1.0 - .5) / np.maximum(.55 * np.clip(t * 1.25 + .02, 0, 1) ** .72, .02)
        high = np.where(side < 1, 1.0 - .72 * t - .20 * side, 0)
        core, who, best = np.where(high > best, side, core), np.where(high > best, np.floor(turn) * 7.3 + row * 3.1, who), np.maximum(best, high)
    return best, core, who


def belly(a):
    """Dove il collo guarda la brace: lì ha le piastre larghe del ventre (0–1)."""
    return smooth(.78, .66, np.abs(a))


def neck(p):
    s, out, x = neck_at(p)
    far = np.hypot(out, x)
    r = BODY(np.clip(s, 0, LONG))[0]
    a = np.arctan2(x, -out)
    if D:
        high, core, _ = scales(s, a)
        low = belly(a)
        plate = (s / .0125) % 1.0
        r = r + (1 - low) * (.0046 * high - .0018 + .0006 * smooth(.25, .0, core) * (high > 0)) + low * (.0022 * plate - .0010)
        r = r - .0004 * smooth(.09, .02, cracks(p, .011, 5))
    return np.maximum(far - r, np.maximum(-s, s - LONG - .012)) * .72


#          lungo il collo, altezza, larghezza, quanto si piega verso la coda (gradi)
BLADES = [(.070, .026, .0200, 40), (.108, .036, .0250, 40), (.150, .047, .0300, 40), (.196, .057, .0340, 40), (.245, .064, .0360, 41), (.295, .066, .0360, 42), (.344, .060, .0330, 44), (.388, .049, .0280, 46), (.424, .036, .0220, 48)]
LEAF = ([-.35, 0, .20, .52, .80, 1.0], [1.0, .98, .80, .70, .36, .0])                                     # le punte della corona, col piede largo: strette lì sembravano foglie attaccate


def _blades():
    out = []
    for s, tall, wide, lean in BLADES:
        i = int(np.searchsorted(RUN, s))
        t, c = ALONG[i], SPINE[i]
        n = np.array([t[1], -t[0]])
        k = np.radians(lean)
        up = n * np.cos(k) - t * np.sin(k)                                               # verso la punta, piegata verso la coda
        out.append((c + n * (float(BODY(np.array([s]))[0][0]) - .003), up, np.array([up[1], -up[0]]), tall, wide))
    return out


CREST = _blades()


def crest_at(p):
    """La lama più vicina: distanza dal suo contorno (sotto zero = dentro) e quanto si è in alto (0–1)."""
    best, high = np.full(len(p), 9.0, F), np.zeros(len(p), F)
    for root, up, side, tall, wide in CREST:
        q = p[:, 1:] - root.astype(F)
        w, u = q @ up.astype(F) / tall, q @ side.astype(F)
        d = np.maximum(np.abs(u) - np.interp(w, *LEAF).astype(F) * wide * .62, (np.abs(w - .35) - .65) * tall)
        high, best = np.where(d < best, w, high), np.minimum(best, d)
    return best, high


def blades():
    """Le lame fatte a mano (28 triangoli l'una): così sottili la riduzione le perdeva. Le due facce non hanno punti in comune, per la luce."""
    v, t = [], []
    steps = (-.22, .20, .52, .80)
    for root, up, side, tall, wide in CREST:
        for face in (1, -1):
            b = len(v)
            for w in steps:
                half = np.interp(w, *LEAF) * wide * .62
                for u, x in ((-half, .0007), (0, .0046), (half, .0007)):
                    v.append((face * x, *(root + up * w * tall + side * u)))
            v.append((0, *(root + up * tall)))
            quads = [(b + 3 * i + k, b + 3 * i + k + 1, b + 3 * i + k + 4, b + 3 * i + k + 3) for i in range(len(steps) - 1) for k in (0, 1)]
            tris = [q for a, c, d, e in quads for q in ((a, c, d), (a, d, e))] + [(b + 9 + k, b + 10 + k, b + 12) for k in (0, 1)]
            t += [q if face > 0 else q[::-1] for q in tris]
    v, t = np.array(v, F), np.array(t, np.int32)
    out = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])[:, 0] * v[t].mean(1)[:, 0] < 0                                      # tutte rivolte in fuori
    t[out] = t[out][:, ::-1]
    return v, t


def crest(p):
    d, _ = crest_at(p)
    thick = .0010 + .0034 * smooth(.0, -.0085, d)
    if D:
        thick = thick + .0009 * smooth(.0, -.0006, d) * smooth(-.0030, -.0022, d) - .0007 * smooth(-.0034, -.0042, d)
    return np.maximum(d, np.abs(p[:, 0]) - thick) * .8


# --- la testa ----------------------------------------------------------------------------------------------------------------------------------
# Di profilo, stesa dritta: `s` va dalla nuca al naso, `h` è sopra la linea delle fauci, `x` di lato.

DOWN = np.radians(17)
NAPE = V(0, -.012, 1.722)
FORWARD, OVER = V(0, -np.cos(DOWN), -np.sin(DOWN)), V(0, -np.sin(DOWN), np.cos(DOWN))
#                     s,     sopra,  sotto, mezza larghezza
UPPER = np.array([(-.030, .0190, -.0210, .0200), (.000, .0250, -.0200, .0235), (.022, .0285, -.0150, .0255), (.040, .0245, -.0085, .0232), (.056, .0150, -.0060, .0178), (.080, .0100, -.0050, .0146),
                  (.104, .0118, -.0052, .0150), (.122, .0112, -.0062, .0140), (.134, .0050, -.0070, .0100), (.140, .0000, -.0060, .0060)])
HINGE, GAPE = (.012, -.0150), np.radians(30)
LOWER = np.array([(-.012, .0060, -.0120, .0170), (.015, .0040, -.0120, .0190), (.045, .0022, -.0100, .0160), (.075, .0022, -.0085, .0128), (.094, .0040, -.0080, .0108), (.106, .0040, -.0050, .0060)])
EYE_AT = (.0350, .0100)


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


def slab(x, s, h, table, power=2.6):
    """Un muso fatto di sezioni: sopra, sotto e largo lungo `s`."""
    top, low, wide = (np.interp(s, table[:, 0], table[:, k]).astype(F) for k in (1, 2, 3))
    tall, mid = (top - low) / 2, (top + low) / 2
    t = (h - mid) / tall
    wide = wide * (1 - .28 * np.clip(t, 0, 1.2) ** 2)
    f = ((x / wide) ** power + np.abs(t) ** power) ** (1 / power)
    return np.maximum((f - 1) * np.minimum(wide, tall) * .8, np.maximum(table[0, 0] - s, s - table[-1, 0]))


def almond(s, h):
    """L'occhio, cattivo: scende verso il naso. Sotto 1 = dentro."""
    u = (s - EYE_AT[0]) / .0092
    v = (h - EYE_AT[1] + .42 * (s - EYE_AT[0])) / .0050
    return np.abs(v) + np.minimum(u * u, 4)


def _fangs(low):
    """Le zanne di una metà: quattro grandi davanti e i denti dietro. Radice, punta, grossezza."""
    on = on_jaw if low else on_skull
    way = 1 if low else -1
    rows = ((.088, .0092, .0185, .0032), (.070, .0110, .0105, .0026), (.054, .0126, .0095, .0025)) if low else ((.124, .0102, .0205, .0034), (.106, .0120, .0110, .0027), (.090, .0118, .0120, .0027), (.074, .0126, .0105, .0026))
    base = -.001 if low else -.0025
    return [(on(x, s, base), on(x * .96, s - .0035, base + way * long), big) for s, x, long, big in rows]


FANGS = _fangs(False) + _fangs(True)


def spikes(sides=4):
    """Le zanne fatte a mano: una punta a quattro facce l'una."""
    v, t = [], []
    for mirror in (1, -1):
        for a, b, big in FANGS:
            a, b = np.array(a, float), np.array(b, float)
            way = (b - a) / np.linalg.norm(b - a)
            u = np.cross(way, (1, 0, 0))
            u /= np.linalg.norm(u)
            w = np.cross(way, u)
            k = len(v)
            for i in range(sides):
                c = i * 2 * np.pi / sides
                v.append((a + (u * np.cos(c) + w * np.sin(c)) * big * 1.15) * (mirror, 1, 1))
            v.append(b * (mirror, 1, 1))
            t += [(k + i, k + (i + 1) % sides, k + sides)[::mirror] for i in range(sides)]
    return np.array(v, F), np.array(t, np.int32)


def head(p):
    q = np.stack([np.abs(p[:, 0]), p[:, 1], p[:, 2]], 1)
    x, s, h = skull(p)
    js, jh = jaw(s, h)
    d = slab(x, s, h, UPPER)
    d = join(d, limb(q, on_skull(.0170, .0120, .0190), on_skull(.0168, .0500, .0135), .0072, .0042), .005)                               # l'arcata, che ombreggia l'occhio
    d = join(d, limb(q, on_skull(.0090, .1060, .0090), on_skull(.0092, .1220, .0095), .0062, .0066), .004)                               # le narici, gonfie
    d = join(d, limb(p, on_skull(0, .1200, .0100), on_skull(0, .1330, .0230), .0062, .0040), .005)                                       # il ricciolo sul naso, da prua
    d = join(d, limb(p, on_skull(0, .1330, .0230), on_skull(0, .1260, .0345), .0040, .0010), .002)
    d = join(d, limb(q, on_skull(.0205, .0060, -.0120), on_skull(.0290, -.0230, -.0080), .0105, .0030), .006)                            # la guancia, che finisce a punta
    low = slab(x, js, jh, LOWER)
    low = join(low, limb(p, on_jaw(0, .090, -.0050), on_jaw(0, .078, -.0300), .0056, .0008), .004)                                       # la barba, tre punte
    low = join(low, limb(q, on_jaw(.0090, .050, -.0060), on_jaw(.0110, .030, -.0270), .0052, .0008), .004)
    d = join(d, low, .003)
    if D:
        side = smooth(.009, .013, x)
        eye = almond(s, h)
        d = d + side * (.0024 * smooth(1.5, 1.05, eye) - .0030 * np.sqrt(np.clip(1 - eye, 0, 1)))
        d = d + .0034 * smooth(1.0, .4, np.hypot((s - .1190) / .0046, (h - .0100) / .0030)) * smooth(.005, .009, x)                       # il buco del naso
        high, core, _ = scales(s * -1 + .4, np.arctan2(p[:, 0], h), 11, .0150)
        back = smooth(.030, .008, s) * (js < .016)
        d = d - back * (.0030 * high - .0012)
        d = d + .0011 * smooth(.0011, .0004, np.abs(lip(s, h, js, jh))) * side
        d = d + .0012 * smooth(.0012, .0004, np.abs((s * 1.0 + h * .5) % .0125 - .00625)) * smooth(.052, .060, s) * smooth(.112, .104, s) * smooth(.0040, .0075, h)      # le rughe del muso
        d = d + .0005 * (grain(p) - .5)
    return d * .72


def lip(s, h, js, jh):
    """Il labbro: una riga incisa lungo le fauci."""
    up = np.where((s > .030) & (s < .132), h + .0006, 9.0)
    low = np.where((js > .020) & (js < .098), jh + .0030, 9.0)
    return np.where(np.abs(up) < np.abs(low), up, low)


def teeth(p):
    q = np.stack([np.abs(p[:, 0]), p[:, 1], p[:, 2]], 1)
    d = np.full(len(q), 9.0, F)
    for a, b, big in FANGS:
        d = np.minimum(d, limb(q, a, b, big, .0005))
    return d


def tongue(p):
    """La lingua: una lingua di fuoco che esce dalla gola."""
    dots = [(on_skull(0, .010, -.0150), .0085), (on_skull(0, .045, -.0270), .0080), (on_skull(0, .078, -.0350), .0068), (on_skull(0, .106, -.0330), .0052), (on_skull(0, .130, -.0210), .0024)]
    q = p * V(.80, 1, 1)
    d = np.full(len(p), 9.0, F)
    for (a, ra), (b, rb) in zip(dots, dots[1:]):
        d = join(d, limb(q, a, b, ra, rb), .003)
    return d


HORN = [(.0150, -.004, 1.7430, .0098), (.0320, .022, 1.7600, .0094), (.0560, .052, 1.7720, .0082), (.0790, .086, 1.7840, .0066), (.0900, .124, 1.8040, .0046), (.0860, .158, 1.8350, .0010)]
SPUR = [(.0200, -.006, 1.7180, .0072), (.0400, .014, 1.7170, .0060), (.0600, .038, 1.7250, .0038), (.0700, .062, 1.7420, .0008)]
POINTS = (("TipL", HORN[-1][:3]), ("TipR", (-HORN[-1][0], *HORN[-1][1:3])))                                                              # dove arde quando parte il colpo forte (Staff)
RINGS = ((1, .10), (2, .55))                                       # gli anelli di bronzo sul corno: tratto, dove


def horns(p):
    q = np.stack([np.abs(p[:, 0]), p[:, 1], p[:, 2]], 1)
    d = np.full(len(p), 9.0, F)
    for line_ in (HORN, SPUR):
        for a, b in zip(line_, line_[1:]):
            d = join(d, limb(q, a[:3], b[:3], a[3], b[3]), .003)
    if D:
        rib = np.sin(np.linalg.norm(q - V(*HORN[0][:3]), axis=1) * 1050)
        d = d - .0007 * rib - .0008 * (noise(p * V(1, .5, 1), .006, 4) - .5)
    return d


def horn_rings(p):
    q = np.stack([np.abs(p[:, 0]), p[:, 1], p[:, 2]], 1)
    d = np.full(len(p), 9.0, F)
    for i, t in RINGS:
        a, b = np.array(HORN[i]), np.array(HORN[i + 1])
        c = a + (b - a) * t
        way = (b - a)[:3] / np.linalg.norm((b - a)[:3])
        h = (q - V(*c[:3])) @ V(*way)
        far = np.linalg.norm(q - V(*c[:3]) - h[:, None] * V(*way), axis=1)
        prof = c[3] + .0014 + .0018 * np.sqrt(np.maximum(1 - (h / .0052) ** 2, 0)) - D * .0010 * smooth(.0010, .0004, np.abs(h))
        d = np.minimum(d, np.maximum(far - prof, np.abs(h) - .0052))
    return d * .9


# --- quello che tiene la brace ------------------------------------------------------------------------------------------------------------------

def leg(p):
    """La zampa del drago, a scaglie: esce dal petto e finisce nel polsino di bronzo."""
    d = join(limb(p, (0, .012, 1.402), (0, -.010, 1.452), .0140, .0100), limb(p, (0, -.010, 1.452), (0, -.005, 1.512), .0100, .0090), .012)
    if D:
        high, core, _ = scales(p[:, 2], np.arctan2(p[:, 0], -(p[:, 1] + .010)), 6, .0130)
        d = d - .0030 * high + .0012
    return d * .8


def claw(p):
    """Il polsino di bronzo e i quattro artigli che reggono la brace."""
    d = join(limb(p, (0, -.0065, 1.498), (0, -.0050, 1.520), .0118, .0135), egg(p, (0, -.004, 1.531), (.0235, .0235, .0085)), .004)
    for k in range(4):
        b = np.pi / 4 + k * np.pi / 2
        dots = [(np.sin(b) * r, COAL[1] - np.cos(b) * r, z) for z, r in ((1.531, .018), (1.545, .0395), (1.572, .0500), (1.603, .0468), (1.632, .0315))]
        for i, (m, n) in enumerate(zip(dots, dots[1:])):
            d = join(d, limb(p, m, n, .0064 - .0012 * i, .0052 - .0012 * i + (.0010 if i < 2 else 0)), .002)                               # le nocche
    if D:
        d = d + .0010 * smooth(.0011, .0004, np.minimum(np.abs(p[:, 2] - 1.500), np.abs(p[:, 2] - 1.512))) - .0004 * noise(p, .004, 3)
    return d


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


def scaly(p, high, core, who, close):
    """Scaglie di carbone, ognuna un po' diversa, orlo consumato, e la brace che passa sotto."""
    n = len(p)
    tone = .5 + .5 * np.sin(who * 12.9)
    c = mix(flat(rgb(112, 90, 74), n), flat(rgb(70, 55, 46), n), tone) * (.70 + .45 * high)[:, None] * (.84 + .3 * noise(p, .003, 6))[:, None]
    c = mix(c, flat(rgb(156, 136, 118), n), smooth(.70, .93, core) * smooth(1.01, .96, core) * (high > .1) * .50)
    gap = np.maximum(smooth(.90, 1.02, core), smooth(.16, .02, high))
    heat = gap * (.16 + .84 * close) * (.35 + .65 * smooth(.35, .62, fbm(p, .032, 8)))
    return mix(c, flat(FIRE * .7, n), np.clip(heat * 1.6, 0, 1)), heat


def neck_paint(p, edge, deep, up):
    n = len(p)
    s, out, x = neck_at(p)
    a = np.arctan2(x, -out)
    c, heat = scaly(p, *scales(s, a), nearness(p) * .8 + .1)
    low, plate = belly(a), (s / .0125) % 1.0
    under = mix(flat(rgb(122, 74, 44), n), flat(rgb(78, 46, 32), n), noise(p, .008, 4)) * (.60 + .55 * plate)[:, None]
    c = mix(c, under, low)
    heat = heat * (1 - low) + low * smooth(.20, .02, np.minimum(plate, 1 - plate)) * (.25 + .60 * nearness(p))
    c, rough, metal, _ = finish(c, edge * .5, deep * (1 - .7 * np.clip(heat * 2, 0, 1)), rgb(170, 146, 122), .60, .45)
    return c, rough, metal, np.clip(heat, 0, 1)


def leg_paint(p, edge, deep, up):
    c, heat = scaly(p, *scales(p[:, 2], np.arctan2(p[:, 0], -(p[:, 1] + .010)), 6, .0130), nearness(p) * .8)
    c, rough, metal, _ = finish(c, edge * .6, deep * .8, rgb(170, 146, 122), .60, .45)
    return c, rough, metal, heat


def head_paint(p, edge, deep, up):
    n = len(p)
    x, s, h = skull(p)
    js, jh = jaw(s, h)
    side = smooth(.009, .013, x)
    c, crack = charred(p, .0150, 3)
    c = c * 1.25
    high, core, who = scales(s * -1 + .4, np.arctan2(p[:, 0], h), 11, .0150)
    back = smooth(.030, .008, s) * (js < .016)
    k, k_heat = scaly(p, high, core, who, np.full(n, .35, F))
    c = mix(c, k, back)
    heat = k_heat * back + crack * (1 - back) * smooth(.50, .72, fbm(p, .030, 5)) * .42
    c, rough, metal, _ = finish(c, edge * .95, deep * .85, rgb(176, 150, 124), .56, .62)
    mouth = mouth_in(s, h, js, jh, x)
    c = mix(c, flat(rgb(92, 26, 14), n), mouth)
    heat = np.maximum(heat * (1 - mouth), mouth * (.30 + .50 * smooth(.070, .010, s)))
    on = smooth(.0016, .0009, np.abs(lip(s, h, js, jh) - .0002)) * side                                                                  # il labbro di bronzo
    eye = almond(s, h)
    brow = smooth(.0026, .0018, np.abs(h - EYE_AT[1] - .0086 + .30 * (s - EYE_AT[0]))) * smooth(.008, .014, s) * smooth(.056, .050, s) * smooth(.006, .010, x)       # e l'arcata
    on = np.maximum(on, brow)
    b, b_rough, b_metal, _ = S.bright(p, edge * .6, deep * .4, up)
    c, rough, metal = mix(c, b, on), rough + (b_rough - rough) * on, metal + (b_metal - metal) * on
    lid = smooth(2.2, 1.5, eye) * side
    c = mix(c, flat(rgb(22, 15, 13), n), lid * .95)
    ball = smooth(1.05, .85, eye) * side
    slit = smooth(.0014, .0006, np.abs(s - EYE_AT[0]))
    c = mix(c, mix(flat(rgb(255, 176, 70), n), flat(rgb(120, 28, 8), n), slit), ball)
    return c, rough, metal, np.clip(np.maximum(heat * (1 - lid) * (1 - on), ball * (.92 - .75 * slit)), 0, 1)


def mouth_in(s, h, js, jh, x):
    """Dentro le fauci (0–1): il palato, il fondo e la mandibola di sopra."""
    roof = smooth(-.0034, -.0046, h) * (s > .026) * (jh > .004)
    floor = smooth(.0010, .0022, jh) * (js > .010) * (h < -.004)
    return np.maximum(roof, floor) * smooth(.0165, .0125, x)


def tooth(p, edge, deep, up):
    n = len(p)
    return finish(mix(flat(rgb(226, 206, 168), n), flat(rgb(180, 148, 104), n), noise(p, .008, 3)), edge * .4, deep * .5, rgb(242, 228, 196), .42)


def flaming(p, edge, deep, up):
    """Fuoco pieno: la lingua."""
    n = len(p)
    tip = smooth(.030, .130, skull(p)[1])
    return mix(flat(rgb(236, 120, 36), n), flat(rgb(255, 196, 96), n), tip), np.full(n, .8, F), np.zeros(n, F), .60 + .38 * tip


def horn_paint(p, edge, deep, up):
    n = len(p)
    q = np.stack([np.abs(p[:, 0]), p[:, 1], p[:, 2]], 1)
    tip = np.minimum(np.linalg.norm(q - V(*HORN[-1][:3]), axis=1) / .085, np.linalg.norm(q - V(*SPUR[-1][:3]), axis=1) / .050)
    c = mix(flat(rgb(64, 52, 46), n), flat(rgb(104, 84, 68), n), smooth(.4, .7, fbm(p * V(1, .5, 1), .012, 6)))
    c = mix(c, flat(rgb(206, 96, 34), n), smooth(.55, .05, tip) * .8)
    c, rough, metal, _ = finish(c, edge * .8, deep, rgb(178, 150, 120), .48, .5)
    return c, rough, metal, smooth(.60, .0, tip) * .62


def blade_paint(p, edge, deep, up):
    """Le lame della cresta come quelle della corona: orlo di bronzo, ferro nero, e dentro la brace che scalda dal piede."""
    n = len(p)
    d, w = crest_at(p)
    c = mix(flat(rgb(84, 74, 68), n), flat(rgb(54, 47, 44), n), noise(p, .006, 3))
    core = smooth(-.0036, -.0050, d)
    vein = smooth(.16, .03, cracks(p, .0100, 7))
    heat = core * np.clip(1.05 - 1.15 * w, 0, 1) * (.35 + .65 * vein)
    c = mix(c, flat(FIRE, n), np.clip(heat * 1.4, 0, 1))
    b, b_rough, b_metal, _ = S.bright(p, edge * .35, deep * .4, up)
    on = smooth(-.0034, -.0024, d)
    return mix(c, b, on), .52 + (b_rough - .52) * on, .30 + (b_metal - .30) * on, heat * (1 - on) * .85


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
    if name not in ("neck_up", "head", "claw", "horns", "leg"):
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
    "neck_up": ([(neck, "neck")], (-.036, -.036, 1.306), (.036, .140, 1.760), .0026, 360, "staff"),
    "crest": ([(crest, "blade")], None, None, 0, 0, "staff"),
    "head": ([(head, "head")], (-.036, -.170, 1.560), (.036, .030, 1.780), .0016, 780, "staff"),
    "teeth": ([(teeth, "tooth")], None, None, 0, 0, "staff"),
    "tongue": ([(tongue, "flaming")], (-.020, -.160, 1.620), (.020, -.004, 1.740), .0013, 60, "staff"),
    "horns": ([(horns, "horn"), (horn_rings, "bright")], (-.100, -.024, 1.700), (.100, .164, 1.842), .0020, 330, "staff"),
    "leg": ([(leg, "leg")], (-.022, -.034, 1.380), (.022, .032, 1.526), .0020, 70, "staff"),
    "claw": ([(claw, "bright")], (-.060, -.062, 1.480), (.060, .054, 1.642), .0019, 270, "staff"),
    "coal": ([(ember, "coal")], (-.050, -.050, 1.532), (.050, .042, 1.652), .0036, 88, "staff"),
    "stole": ([(stole, "stole")], (-.064, -.054, 1.100), (.030, .030, 1.356), .0016, 130, "staff"),
    "charms": ([(drops, "gem"), (chains, "bright")], (-.025, -.040, 1.176), (.050, .026, 1.352), .0014, 260, "staff"),
}
PAINT = {"ash": ash, "bright": S.bright, "runed": runed, "hide": hide, "neck": neck_paint, "blade": blade_paint, "head": head_paint, "tooth": tooth, "flaming": flaming, "leg": leg_paint, "horn": horn_paint, "coal": coal_paint, "stole": stole_paint, "gem": garnet}
MADE = dict(zip(("foot", "shin", "thigh", None, "neck"), stick(lambda z: float(R(np.array([z]))[0][0]), (.088, .360, .645, .956, 1.234, 1.345))))
MADE.update(crest=blades(), teeth=spikes())
UNSEEN = {"grip": lambda m, n: (np.abs(n[:, 2]) > .8) & ((m[:, 2] < .966) | (m[:, 2] > 1.224))}                                   # i tagli, coperti dagli anelli
WHOLE = {"grip": lambda p: turning(p)[1] - .0210}
ATLASES = {"staff": 1.0}
DENSITY = {"foot": .90, "coal": 1.3, "head": 1.45, "teeth": .9, "horns": .85, "neck_up": 1.15, "crest": 1.15, "sleeve": 1.2}
SHEETS = ("stole", "crest", "teeth")
MIRRORED, FINE, THIN = (), tuple(PARTS), ("stole", "charms", "collars", "sleeve", "claw", "ferrule", "horns", "head", "teeth", "crest")
NEAR = {"ferrule": ["ferrule", "foot"], "foot": ["foot", "ferrule"], "shin": ["shin"], "thigh": ["thigh", "collars"], "grip": ["grip", "collars"], "collars": ["grip", "collars"], "sleeve": ["sleeve", "stole"],
        "neck": ["neck", "stole", "sleeve"], "neck_up": ["neck_up", "crest", "head", "claw"], "crest": ["crest", "neck_up"], "head": ["head", "horns", "neck_up"], "teeth": ["teeth"], "tongue": ["tongue"], "leg": ["leg", "neck_up", "claw"], "horns": ["horns", "head"],
        "claw": ["claw", "coal", "neck_up"], "coal": ["claw"], "stole": ["stole", "neck"], "charms": ["charms", "neck"]}
