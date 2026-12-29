"""La base del mago: il corpo v10 con la veste lunga in misure, e gli attrezzi per la stoffa (pieghe, orli, cuciture, fasce tessute, treccia, pelle).
Ogni outfit del mago (seer.py, …) disegna qui sopra i suoi pezzi, come gli altri outfit fanno sulla base `hunter`. Metri, posa a T, assi di sdf.py.
Le sezioni sono in millimetri, come in tools/wear_3dbuilds/gen_hunter.py: posizione lungo l'asse, centro a, centro b, misura a, misura b (per il
busto e le gambe l'asse è Z e le misure sono X e Y; per le braccia l'asse è X e le misure sono Y e Z)."""
import numpy as np
from scipy.interpolate import PchipInterpolator
from scipy.spatial import cKDTree

from paint import flat, mix, rgb
from sdf import F, V, fbm, join, limb, noise, slope, smooth

D = 1.0                                                             # 0 = forma grossa (mesh), 1 = anche il rilievo fine (texture): lo cambia build.py

SECTIONS = dict(
    COAT=[(1000, 0, -46, 424, 292), (1040, 0, -49, 404, 280), (1120, 0, -57, 360, 254), (1200, 0, -53, 358, 254), (1280, 0, -47, 392, 262), (1360, 0, -41, 454, 280),
          (1420, 0, -32, 450, 258), (1476, 0, -20, 430, 226), (1520, 0, -19, 350, 184), (1556, 0, -26, 236, 156), (1600, 0, -30, 170, 140)],
    SLEEVE=[(120, -6, 1455, 190, 210), (190, -6, 1455, 184, 202), (210, -5, 1454, 182, 206), (230, 2, 1463, 167, 182), (250, 13, 1470, 154, 154), (280, 20, 1479, 142, 130),
            (380, 12, 1479, 144, 114), (430, 5, 1480, 124, 110), (470, 4, 1478, 112, 112), (540, 14, 1473, 108, 108), (580, 17, 1471, 98, 96), (620, 20, 1471, 84, 82),
            (700, 17, 1470, 70, 60), (720, 15, 1468, 66, 56)],
    LEG=[(965, 86, -38, 150, 196), (900, 98, -44, 200, 212), (800, 113, -53, 206, 206), (700, 127, -51, 186, 206), (600, 140, -41, 164, 172), (545, 150, -34, 164, 174),
         (505, 162, -16, 160, 170), (470, 168, 2, 146, 162), (400, 170, 15, 142, 164), (350, 170, 17, 138, 150), (250, 173, 14, 106, 116), (160, 173, 20, 76, 96), (98, 171, 24, 74, 92)],
    PEL=[(1106, 0, -57, 310, 209), (1040, 0, -49, 362, 246), (1000, 0, -42, 386, 252), (960, 0, -37, 398, 252), (900, 0, -42, 392, 220)],
    # quello che la base del cacciatore non ha: gonna lunga, tunica sotto, manica larga, cappuccio
    ROBE=[(1118, 0, -56, 372, 266), (1080, 0, -53, 396, 280), (1040, 0, -49, 426, 300), (960, 0, -42, 472, 332), (860, 0, -42, 530, 368), (700, 0, -36, 594, 414), (550, 0, -26, 636, 450),
          (400, 0, -16, 666, 478), (300, 0, -10, 682, 492)],
    TUNIC=[(1120, 0, -55, 350, 246), (1040, 0, -47, 398, 274), (960, 0, -42, 442, 304), (860, 0, -44, 490, 334), (700, 0, -40, 532, 364), (560, 0, -34, 558, 390), (450, 0, -30, 576, 398)],
    BELL=[(150, -6, 1458, 196, 214), (210, -5, 1458, 194, 214), (240, 4, 1466, 176, 186), (290, 16, 1476, 160, 150), (380, 12, 1474, 164, 146), (450, 6, 1466, 176, 176), (520, 10, 1454, 200, 212),
          (580, 14, 1444, 222, 244)],
    BOOT=[(500, 167, -2, 172, 186), (470, 168, 2, 168, 184), (400, 170, 15, 164, 186), (350, 170, 17, 160, 172), (250, 173, 14, 128, 138), (160, 173, 19, 102, 120), (110, 170, 21, 100, 128), (40, 168, 26, 100, 130)],
    GLOVE=[(560, 16, 1471, 122, 120), (600, 18, 1471, 110, 106), (640, 19, 1471, 100, 97), (690, 17, 1470, 92, 84), (735, 11, 1465, 86, 74), (760, 6, 1462, 84, 60)],
    HOOD=[(1465, 0, -16, 320, 262), (1500, 0, -22, 256, 252), (1535, 0, -32, 226, 244), (1575, 0, -38, 222, 230), (1610, 0, -37, 212, 226), (1650, 0, -32, 212, 246), (1700, 0, -30, 222, 258),
          (1750, 0, -28, 222, 262), (1800, 0, -26, 214, 258)])
FINGERS = [[(847, -34, 1459), (876, -38, 1457), (902, -42, 1452), (922, -45, 1447)], [(849, -10, 1465), (888, -13, 1464), (918, -16, 1458), (941, -18, 1452)],
           [(848, 12, 1462), (882, 12, 1461), (910, 10, 1457), (931, 9, 1452)], [(842, 35, 1459), (866, 35, 1459), (884, 35, 1456), (902, 35, 1452)],
           [(774, -31, 1448), (801, -49, 1435), (834, -68, 1420), (858, -82, 1410)]]                      # indice, medio, anulare, mignolo, pollice


def _table(rows):
    a = np.array(sorted(rows), float) / 1000.0
    line = PchipInterpolator(a[:, 0], a[:, 1:], extrapolate=False)
    fine = np.linspace(a[0, 0], a[-1, 0], 400)
    val = line(fine)
    return lambda t: [np.interp(t, fine, val[:, i]).astype(F) for i in range(4)]


T = {k: _table(v) for k, v in SECTIONS.items()}


# --- forma ---------------------------------------------------------------------------------------------------------------------------

def tube(p, name, g=0.0, axis=2, bump=None):
    """Distanza da un pezzo di `SECTIONS` allargato di `g`. `bump` = di quanto sporge in più, punto per punto."""
    a, b = ((0, 1) if axis == 2 else (1, 2))
    ca, cb, w, d = T[name](p[:, axis])
    u, v = p[:, a] - ca, p[:, b] - cb
    r = np.hypot(u, v)
    k = np.hypot(u / (w / 2 + g), v / (d / 2 + g))
    return (r - r / np.maximum(k, 1e-4) - (0 if bump is None else bump)) * .93


def angle(p, name, axis=2):
    """Angolo attorno al pezzo (0 davanti, + verso la sua sinistra; sulle braccia 0 davanti, + in su) e raggio medio lì."""
    a, b = ((0, 1) if axis == 2 else (1, 2))
    ca, cb, w, d = T[name](p[:, axis])
    u, v = p[:, a] - ca, p[:, b] - cb
    return (np.arctan2(u, -v) if axis == 2 else np.arctan2(v, -u)), (w + d) / 4


def spot(name, degrees, z, g):
    """Il punto fuori di `g` metri dal pezzo, a `degrees` dal davanti e alla quota `z`."""
    ca, cb, w, d = [float(i[0]) for i in T[name](np.array([z]))]
    r = np.radians(degrees)
    return ca + (w / 2 + g) * np.sin(r), cb - (d / 2 + g) * np.cos(r), z


def face_on(name, degrees, z, g):
    """Lì appeso un oggetto: il punto e i suoi assi (di traverso, fuori, su) in colonna."""
    r = np.radians(degrees)
    out = np.array([np.sin(r), -np.cos(r), .12])
    out /= np.linalg.norm(out)
    across = np.cross((0, 0, 1.0), out)
    across /= np.linalg.norm(across)
    return np.array(spot(name, degrees, z, g)), np.stack([across, out, np.cross(out, across)], 1)


def half(f):
    """Un pezzo uguale a destra e a sinistra: si scolpisce e si dipinge solo la metà sinistra (texture due volte più fitta), l'altra si specchia."""
    return lambda p, *more: f(np.stack([np.abs(p[:, 0]), p[:, 1], p[:, 2]], 1), *more)


def cloth(outer, edge, thick):
    """Una stoffa spessa `thick` (metri, o una funzione: dove è quasi in piano, sulla testa, ne serve di più o si buca): la buccia di `outer` dove `edge` è negativo."""
    def f(p):
        d, e = outer(p), edge(p)
        t = thick(p) if callable(thick) else thick
        return np.maximum.reduce([d, -d - t, e])
    return f


def back_of(outer, edge, lip=.03):
    """Il rovescio di una stoffa, tranne il risvolto vicino agli orli: in gioco lì si vede il rovescio del davanti, i triangoli servono altrove. Si riconosce da come guarda e
    insieme da quanto sta sotto il dritto (le stoffe sono spesse almeno 7 mm): su un gradino o in fondo a una piega una delle due inganna, e restavano buchi nel dritto.
    `lip` = quanto rovescio resta all'orlo: 3 cm dove la stoffa sta ferma, 6 mm dove si piega (gonne, tuniche, maniche larghe), sennò piegandosi passa davanti al dritto."""
    def f(p, n):
        e = .006
        g = np.stack([outer(p + V(*i)) - outer(p - V(*i)) for i in ((e, 0, 0), (0, e, 0), (0, 0, e))], 1)
        return ((g * n).sum(1) < 0) & (outer(p) < -.0030) & (edge(p) < -lip)
    return f


def folds(a, n, seed, sharp=1.6):
    """Pieghe attorno a un capo, 0–1: creste tonde, valli strette, passo e fase mai uguali."""
    q = np.stack([np.cos(a) * 1.3 + seed, np.sin(a) * 1.3, np.zeros_like(a)], 1).astype(F)
    return (.5 + .5 * np.cos(a * n + 5.0 * noise(q, .7, seed))) ** (1 / sharp)


# --- rilievo fine (solo nella texture: tutto per D) ----------------------------------------------------------------------------------------

def weave(p, size=.0021, much=.0002):
    return D * much * (np.sin(p[:, 0] / size * 3.1 + p[:, 1] / size * 2.1) * np.sin(p[:, 2] / size * 3.1))


def fuzz(p, much=.0007):
    """La peluria della lana follata. I fili di `weave` vanno solo su teli stesi: dove la stoffa gira fanno righe come le vene del legno."""
    return D * much * (noise(p, .0026, 6) + .6 * noise(p, .0055, 2) - .8)


def groove(d, wide=.0016, deep=.0014):
    """Il solco di una cucitura lungo `d` = 0 (da togliere al rilievo)."""
    return D * deep * np.exp(-(d / wide) ** 2)


def thread(off, along, pitch=.0125, long=.62, thick=.0016):
    """Filza: 1 sul filo. `off` = distanza dalla riga, `along` = posizione lungo la riga (metri)."""
    t = np.abs((along / pitch) % 1.0 - .5) * pitch
    return smooth(thick + .0006, thick - .0006, np.hypot(np.maximum(t - pitch * long / 2, 0), off))


def herring(off, along, wide=.013, pitch=.017, thick=.0014):
    """Punto a spina, quello delle vesti vichinghe: un filo a zigzag a cavallo della cucitura. 1 sul filo."""
    d = np.abs(off - wide / 2 * (np.abs((along / pitch) % 1.0 - .5) * 4 - 1)) * .55
    return smooth(thick + .0006, thick - .0006, d) * (np.abs(off) < wide * .6)


def sewn(off, along, pitch=.0125):
    """Rilievo di una filza: la stoffa si infossa lungo la riga, il filo sta sopra."""
    return D * (.0013 * thread(off, along, pitch) - .0011 * np.exp(-(off / .0042) ** 2))


def plait(s, w, wide, pitch):
    """Treccia a tre capi impressa nel cuoio, lunga `s`, larga `wide`: altezza 0–1."""
    best = np.zeros(len(s), F)
    for k in range(3):
        a = 2 * np.pi * (s / pitch + k / 3)
        way = (w - wide * .33 * np.sin(a)) / (wide * .185)
        best = np.maximum(best, np.sqrt(np.maximum(1 - way * way, 0)) * (.72 + .28 * np.cos(2 * a)))
    return best


def strokes(u, w, segments):
    """Distanza dalle righe di un segno, `segments` = [((u, w), (u, w)), …]."""
    out = np.full(len(u), 9.0, F)
    for a, b in segments:
        ab = (b[0] - a[0], b[1] - a[1])
        t = np.clip(((u - a[0]) * ab[0] + (w - a[1]) * ab[1]) / (ab[0] ** 2 + ab[1] ** 2), 0, 1)
        out = np.minimum(out, np.hypot(u - a[0] - t * ab[0], w - a[1] - t * ab[1]))
    return out


# rune (aste e rami in un riquadro alto 2, largo ±.6): ansuz, gebo, naudiz, kenaz, perth
RUNES = dict(ansuz=[((-.3, -1), (-.3, 1)), ((-.3, 1), (.5, .4)), ((-.3, .3), (.5, -.3))], gebo=[((-.55, -.9), (.55, .9)), ((-.55, .9), (.55, -.9))],
             naudiz=[((0, -1), (0, 1)), ((-.45, .35), (.45, -.25))], kenaz=[((.4, .85), (-.35, 0)), ((-.35, 0), (.4, -.85))],
             perth=[((-.45, -1), (-.45, 1)), ((-.45, 1), (0, .5)), ((0, .5), (.45, 1)), ((-.45, -1), (0, -.5)), ((0, -.5), (.45, -1))])


def stave(u, w, big):
    """Segno a otto bracci, come nei libri di magia islandesi: distanza dalle sue righe; `big` = raggio."""
    r, a = np.hypot(u, w), np.arctan2(u, w)
    a = a - np.round(a / (np.pi / 4)) * (np.pi / 4)
    s, c = r * np.cos(a) / big, np.abs(r * np.sin(a)) / big
    d = strokes(s, c, [((.0, 0), (1, 0)), ((.36, 0), (.36, .11)), ((.52, 0), (.52, .11)), ((.70, 0), (.70, .17)), ((.70, .17), (.97, .20))])          # tridenti e traverse, non rami a V: quelli fanno un fiocco di neve
    return d * big


# --- pezzi lisci, da vestire --------------------------------------------------------------------------------------------------------------

def trousers(p):
    """Braghe intere (si usa con `half`): gamba e bacino, con le pieghe al ginocchio e all'inguine."""
    x, y, z = p.T
    a, _ = angle(p, "LEG")
    ruck = .0045 * folds(z * 60 + .8 * np.sin(a + z * 14), 1, 3) * np.maximum(smooth(.70, .60, z), smooth(.84, .92, z) * .7)
    leg = np.where(z < .985, tube(p, "LEG", 0, bump=ruck), 9.0)
    hip = np.where(z > .88, tube(p, "PEL"), 9.0)
    return join(leg, hip, .035)


def boot(p):
    """Stivale sinistro: gambale con le grinze alla caviglia, piede con la punta appena rialzata."""
    x, y, z = p.T
    a, _ = angle(p, "BOOT")
    crease = .005 * folds(z * 95 + 1.2 * np.cos(a), 1, 4) * smooth(.06, .10, z) * smooth(.24, .15, z) + .003 * folds(z * 40 + np.sin(a), 1, 9) * smooth(.18, .26, z) * smooth(.42, .34, z)
    shaft = np.maximum(tube(p, "BOOT", 0, bump=crease), .035 - z)
    s = p * V(1, 1, 1.18)
    foot = limb(s, (.167, .040, .048), (.169, -.040, .056), .052, .052)
    foot = join(foot, limb(s, (.169, -.040, .054), (.174, -.128, .034), .051, .040), .02)
    foot = join(foot, limb(s, (.174, -.128, .034), (.175, -.192, .036), .040, .021), .02)
    return join(shaft, foot, .03)


def glove(p):
    """Guanto sinistro a cinque dita."""
    x, y, z = p.T
    a, _ = angle(p, "GLOVE", 0)
    d = tube(p, "GLOVE", 0, axis=0) + .05 * smooth(.742, .800, x)                         # rientra piano nel palmo: tagliato di netto lasciava una fessura sul polso
    s = (p - V(0, 0, 1.455)) * V(1, 1, 1.45) + V(0, 0, 1.455)
    palm = join(limb(s, (.760, -.014, 1.462), (.838, -.020, 1.462), .042, .036), limb(s, (.760, .016, 1.462), (.834, .026, 1.462), .042, .035), .015)
    d = join(d, palm, .018)
    for i, f in enumerate(FINGERS):
        f = np.array(f) / 1000.0
        r = (.0142, .0150, .0142, .0128, .0172)[i]
        g = np.full(len(p), 9.0, F)
        for k in range(3):
            g = join(g, limb(p, f[k], f[k + 1], r - .0006 * k, r - .0006 * (k + 1)), .003)
        if i == 4:
            g = join(g, limb(p, (.752, -.012, 1.458), f[0], .022, .0195), .012)
        d = join(d, g, .012 if i == 4 else .007)
    return d - .0028 * folds(x * 150 + np.sin(a), 1, 3) * smooth(.69, .715, x) * smooth(.762, .74, x)


# --- cappuccio: l'apertura del viso ----------------------------------------------------------------------------------------------------------

class Opening:
    """L'apertura del viso in un cappuccio `base` (la sua forma grossa): il buco (mezze larghezze `wide` alle quote `heights`), l'orlo come linea nello spazio, la fascia tessuta
    che gli gira attorno a `band` metri coi motivi tutti uguali (uno intero sulla fronte e uno sotto il mento), e i giri di pelo."""

    def __init__(self, base, heights, wide, band, tape):
        self.base, self.heights, self.wide = base, heights, wide
        z = heights[0] + (heights[-1] - heights[0]) * (.5 + .5 * np.cos(np.linspace(0, np.pi, 160)))
        x = np.interp(z, heights, wide)
        ys = np.linspace(-.27, .02, 291)
        p = np.stack([np.repeat(x, len(ys)), np.tile(ys, len(x)), np.repeat(z, len(ys))], 1).astype(F)
        y = ys[np.argmax(base(p).reshape(len(x), -1) < 0, axis=1)]
        y = np.convolve(np.pad(y, 4, mode="edge"), np.ones(9) / 9, "valid")
        self.edge, _ = self._even(np.stack([x, y, z], 1))
        line, run = self._even(self.walk(band))
        one = tape * .84                                                                                  # passo dei rombi di una fascia larga `tape`
        long = self._long
        self.tree, self.line, self.run = cKDTree(self.edge), cKDTree(line), (run * (one * round(long / one) / long) + one / 2).astype(F)

    def _even(self, line):
        """Un punto al millimetro, e quanto si è avanti."""
        run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))])
        self._long = run[-1]
        at = np.arange(0, run[-1], .001)
        return np.stack([np.interp(at, run, line[:, i]) for i in range(3)], 1), at

    def frame(self, p):
        """In ogni punto dell'orlo: fuori dalla stoffa, e via dal viso restando sulla stoffa."""
        along = np.gradient(p, axis=0)
        out = slope(self.base, p.astype(F), .006).astype(float)
        away = np.cross(along, out)
        away /= np.linalg.norm(away, axis=1, keepdims=True)
        return out, away * np.where(((p - V(0, -.10, 1.675)) * away).sum(1, keepdims=True) < 0, -1, 1)

    def walk(self, far):
        """La linea che gira attorno al viso a `far` metri dall'orlo, camminando sulla stoffa."""
        p = self.edge[::4].copy()
        for _ in range(max(1, round(far / .0065))):
            _, away = self.frame(p)
            p = p + away * far / max(1, round(far / .0065))
            p = p - slope(self.base, p.astype(F), .006) * self.base(p.astype(F))[:, None]
            p[0, 0] = p[-1, 0] = 0
            p[1:-1] = (p[:-2] + p[1:-1] * 2 + p[2:]) / 4
        return p

    def rim(self, p):
        """Distanza dall'orlo del viso, e quanto si è avanti lungo la fascia tessuta."""
        far, run = np.full(len(p), .3, F), np.zeros(len(p), F)
        k = p[:, 1] < .06
        if k.any():
            q = np.stack([np.abs(p[k, 0]), p[k, 1], p[k, 2]], 1)
            far[k], run[k] = self.tree.query(q)[0], self.run[self.line.query(q)[1]]
        return far, run

    def hole(self, p):
        """Il buco del viso: negativo dentro."""
        x, y, z = p.T
        w = np.interp(z, self.heights, self.wide).astype(F)
        return np.where(y < -.03, np.maximum(np.abs(x) - w, np.maximum(z - self.heights[-1], self.heights[0] - z)), .2)

    def fur(self, name, turn, start, hang, **how):
        """Un giro di pelo a frange e ciuffi veri (tools/wear_3dbuilds/fur_cards.py): la linea [punto, fuori, verso del pelo], in millimetri.
        `turn` = l'angolo attorno all'orlo: 0 coricato sulla stoffa, via dal viso; 90 dritto in fuori; 180 verso il viso. `start` = da dove nasce, `hang` = quanto pende."""
        edge = self.edge[::12]
        out, away = self.frame(edge)
        down = V(0, 0, -1) * (np.clip(edge[:, 0] / .088, 0, 1) ** 2)[:, None]                              # ai lati pende

        def around(v, soft):
            """Il giro intero, dalla fronte al mento e ritorno, lisciato."""
            v = np.concatenate([v, v[::-1] * V(-1, 1, 1)])
            for _ in range(soft):
                v = (np.roll(v, 1, 0) + 2 * v + np.roll(v, -1, 0)) / 4
            return v

        a, b = np.cos(np.radians(turn)), np.sin(np.radians(turn))
        d, n = away * a + out * b + down * hang, out * a - away * b
        n, d = (v / np.linalg.norm(v, axis=1, keepdims=True) for v in (around(n, 6), around(d, 6)))
        line = [[[round(float(x), 4) for x in v] for v in row] for row in zip(around(edge + away * start[0] + out * start[1], 1) * 1000, n, d)]
        return dict(kind="fur", piece=name, line=line, closed=True, pair=False, **how)


# --- colori -------------------------------------------------------------------------------------------------------------------------------

def wool(p, a, b, size=.10, much=.75):
    """Tinta a mano: due toni della stessa lana in macchie larghe."""
    n = len(p)
    return mix(flat(a, n), flat(b, n), smooth(.30, .80, fbm(p, size, 5)) * much)


def fabric(c, edge, deep, p, rough=.95, worn=.28):
    """Dal colore alla stoffa: peluria, polvere sugli spigoli, buio nelle pieghe."""
    n = len(p)
    c = c * (.88 + .24 * fbm(p, .16, 2))[:, None] * (.90 + .20 * noise(p, .0045, 9))[:, None]
    c = c * (.90 + .20 * noise(p, .0022, 4))[:, None]                                                       # lana follata: peluria, non trama (coi fili in diagonale sembrava un jeans)
    c = mix(c, c * .28, np.clip(deep * 1.1, 0, .85))
    return mix(c, c * 1.35 + .05, np.clip(edge * worn, 0, .6)), np.full(n, rough), np.zeros(n), 0


def leather(a, b, light, rough=.8):
    """Cuoio: chiazze, grana, spigoli consumati."""
    def f(p, edge, deep, up):
        n = len(p)
        c = mix(flat(a, n), flat(b, n), smooth(.25, .75, fbm(p, .05, 3))) * (.86 + .28 * noise(p, .005, 9))[:, None]
        c = mix(c, c * .3, np.clip(deep * 1.1, 0, .85))
        return mix(c, flat(light, n), np.clip(edge * 1.0 - .12, 0, .55)), np.full(n, rough), np.zeros(n), 0
    return f


def tablet(c, along, across, wide, ground, dark, light):
    """Fascia tessuta a tavolette larga `wide`: rombi chiari col cuore e mezzi rombi sui bordi, fra due fili scuri."""
    n = len(along)
    w = np.abs(across) / (wide / 2)
    u = np.abs((along / (wide * .84)) % 1.0 - .5) * 2                                         # 0 al centro del rombo, 1 fra due rombi
    rhomb = u + w * 1.25
    c = mix(c, flat(dark, n), smooth(1.03, .99, w))
    c = mix(c, flat(ground, n), smooth(.90, .85, w))
    inside = w < .80
    c = mix(c, flat(dark, n), smooth(1.03, .96, rhomb) * inside)
    c = mix(c, flat(light, n), smooth(.86, .79, rhomb) * inside)
    c = mix(c, flat(dark, n), smooth(.50, .43, rhomb) * inside)
    c = mix(c, flat(light, n), smooth(1.72, 1.79, rhomb) * inside)
    return c * (.90 + .16 * (np.sin(along * 2100) > 0))[:, None]


def ribs(along, much=.0005):
    """Il rilievo della fascia tessuta: coste fitte di traverso."""
    return D * much * np.sin(along * 2100)
