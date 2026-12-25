"""Mesh leggere di gen_single.py, per kit.py: anelli di punti appoggiati alla scultura con dei raggi, UV srotolate a strisce.
Ogni funzione riceve gli attrezzi di kit.py (Low, ray, at), il nome, la scultura (BVH) e i segni scritti dal generatore, in mm.
"""
import math
import numpy as np


def snap(ray, T, p, axis, reach=.05):
    """Il punto della scultura più in fuori sulla retta che va da `axis` a p; p stesso se non c'è niente vicino."""
    p, axis = np.array(p, float), np.array(axis, float); d = p - axis; L = np.linalg.norm(d); d /= L; h = ray(T, axis + d * (L + reach), -d, reach * 2.2); return p if h is None else h


def grid(low, at, rows, us, vs, cell, close=True, bake=True):
    """Striscia di quadrati fra gli anelli `rows` (dal basso in alto, in senso antiorario da sopra); us ha un valore in più se l'anello si chiude."""
    n = len(rows[0]); V = lambda j, i: vs[j][i % n] if isinstance(vs[j], (list, np.ndarray)) else vs[j]
    for j in range(len(rows) - 1):
        for i in range(n if close else n - 1): k = (i + 1) % n; low.face((rows[j][i], rows[j][k], rows[j + 1][k], rows[j + 1][i]), [at(cell, us[i], V(j, i)), at(cell, us[i + 1], V(j, k)), at(cell, us[i + 1], V(j + 1, k)), at(cell, us[i], V(j + 1, i))], bake)


def rod(low, at, path, radius, cell, box, sides=3, bake=False, up=(0, 0, 1)):
    """Barretta lungo `path` (m); `box` = (u0, v0, u1, v1) dentro la cella: la lunghezza va lungo u."""
    path = [np.array(q, float) for q in path]; rad = radius if isinstance(radius, (list, tuple)) else [radius] * len(path); rows = []; run = np.r_[0, np.cumsum([np.linalg.norm(b - a) for a, b in zip(path, path[1:])])]; run /= run[-1]
    for i, (q, r) in enumerate(zip(path, rad)):
        t = path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]; t /= np.linalg.norm(t); x = np.cross(t, up); x = x / np.linalg.norm(x) if np.linalg.norm(x) > .1 else np.array([1., 0, 0]); y = np.cross(t, x); rows.append([low.p(q + r * (x * math.cos(2 * math.pi * k / sides) + y * math.sin(2 * math.pi * k / sides))) for k in range(sides)])
    u0, v0, u1, v1 = box; U = lambda j, k: at(cell, u0 + (u1 - u0) * run[j], v0 + (v1 - v0) * k / sides)
    for j in range(len(rows) - 1):
        for k in range(sides): n = (k + 1) % sides; low.face((rows[j][k], rows[j][n], rows[j + 1][n], rows[j + 1][k]), [U(j, k), U(j, k + 1), U(j + 1, k + 1), U(j + 1, k)], bake)
    for r, turn, j in ((rows[0], -1, 0), (rows[-1], 1, len(rows) - 1)):
        if rad[j] > .004: low.face(r[::turn], [U(j, k) for k in range(sides)][::turn], bake)


def oak_stump(Low, ray, at, name, T, m):
    low = Low(name); roots = np.array(m["roots"]) / 1000; an = []
    for k, q in enumerate(roots):                   # quattro colonne a radice: il dorso, i due fianchi e la valle
        a = math.atan2(q[1][1], q[1][0]); b = math.atan2(q[3][1], q[3][0]); n = roots[(k + 1) % len(roots)]; c = math.atan2(n[1][1], n[1][0]); c += 2 * math.pi if c < a else 0; an.append((a, b, .5 * (a + c)))
    zs = (-.075, -.015, .035, .10, .19, .31); cols = []
    for a, b, c in an:
        for w, f in ((-.21, .85), (0, 1), (.21, .85), (None, 0)): cols.append([(a if w is not None else c) + (w or 0) + ((b - a + math.pi) % (2 * math.pi) - math.pi) * f * (1 - min(max(z / .30, 0), 1)) for z in zs + (.44,)])
    t = math.radians(m["turn"]); cs, sn = math.cos(t), math.sin(t); top = m["top"] / 1000; e1, e2 = math.radians(21), math.radians(7)
    face = lambda x, y: min(top - .045 - math.tan(e1) * ((x - .07 * cs) * cs + (y - .07 * sn) * sn), top + .042 + math.tan(e2) * ((x + .06 * cs) * cs + (y + .06 * sn) * sn))      # la quota del taglio
    out = lambda w, z: (lambda h: h if h is not None else np.array([.45 * math.cos(w), .45 * math.sin(w), z]))(ray(T, (1.4 * math.cos(w), 1.4 * math.sin(w), z), (-math.cos(w), -math.sin(w), 0)))
    rows = [[out(c[j], z) for c in cols] for j, z in enumerate(zs)]; rim = []
    for c in cols:
        z = .5
        for _ in range(6): q = out(c[-1], z - .012); z = face(q[0], q[1])
        rim.append(np.array([q[0], q[1], z]))
    for i, (q, r) in enumerate(zip(rows[-1], rim)): rows[-1][i] = q if q[2] < r[2] - .05 else out(cols[i][-2], r[2] - .06)
    rows.append(rim); arc = np.cumsum([np.zeros(len(cols))] + [[np.linalg.norm(a - b) for a, b in zip(r, s)] for r, s in zip(rows, rows[1:])], axis=0); v = arc / arc[-1]
    us = np.unwrap([c[-1] for c in cols]); us = (np.append(us, us[0] + 2 * math.pi) - us[0]) / (2 * math.pi); ids = [[low.p(q) for q in r] for r in rows]; grid(low, at, ids, us, [list(r) for r in v], name)
    U = lambda q: at("oak_cut", .5 + q[0] / 1.04, .5 + q[1] / 1.04); side = [q[0] * cs + q[1] * sn for q in rim]; n = len(rim)                 # la testa: due piani che s'incontrano sulla cerniera
    edge = [i for i in range(n) if (side[i] > .012) != (side[(i + 1) % n] > .012)]; mid = []
    for i in edge: a, b = rim[i], rim[(i + 1) % n]; f = (.012 - side[i]) / (side[(i + 1) % n] - side[i]); q = a + (b - a) * f; q[2] = face(q[0], q[1]); mid.append(q)
    hinge = [low.p(mid[0] + (mid[1] - mid[0]) * f) for f in (0, .5, 1)]
    for a, b, h in ((edge[0], edge[1], hinge), (edge[1], edge[0], hinge[::-1])):
        run = [ids[-1][(a + 1 + k) % n] for k in range((b - a) % n)]; half = len(run) // 2; low.face([h[0]] + run[:half + 1] + [h[1]], [U(low.v[i]) for i in [h[0]] + run[:half + 1] + [h[1]]]); low.face([h[1]] + run[half:] + [h[2]], [U(low.v[i]) for i in [h[1]] + run[half:] + [h[2]]])
    for x, y, z, tx, ty, tz, w in np.array(m["chips"]) / 1000:              # le schegge, larghe lungo la cerniera; le più basse restano dipinte
        if tz < face(x, y) + .035: continue
        q = [low.p((x + a * -sn * w * .7 + b * cs * w * .35, y + a * cs * w * .7 + b * sn * w * .35, face(x, y) - .012)) for a, b in ((1, 0), (-.6, 1), (-.7, -1))]; t3 = low.p((tx, ty, tz)); u = lambda a, b: at("oak_chip", a, b)
        for k in range(3): low.face((q[k], q[(k + 1) % 3], t3), [u(.1 + .27 * k, .05), u(.37 + .27 * k, .05), u(.23 + .27 * k, .95)], False)
    return low


def anvil_log(Low, ray, at, name, T, m, sides=12):
    low = Low(name); H = m["height"] / 1000; an = [2 * math.pi * i / sides for i in range(sides)]; q = lambda a, z: ray(T, (.6 * math.cos(a), .6 * math.sin(a), z), (-math.cos(a), -math.sin(a), 0)); zs = (-.03, .10, .30, H - .022); rows = [[q(a, z) for a in an] for z in zs]
    rows.append([np.array([.97 * p[0], .97 * p[1], ray(T, (.95 * p[0], .95 * p[1], 1), (0, 0, -1))[2]]) for p in rows[-1]]); ids = [[low.p(p) for p in r] for r in rows]; grid(low, at, ids, np.arange(sides + 1) / sides, [0, .24, .60, .985, 1], name)
    low.face(ids[-1], [at("anvil_top", .5 + low.v[i][0] / .60, .5 + low.v[i][1] / .60) for i in ids[-1]]); return low


def anvil_iron(Low, ray, at, name, T, m):
    """Piede, vita e tavola: anelli di otto punti srotolati; tavola di sopra, corno e arpioni a parte."""
    low = Low(name); z0 = m["z"] / 1000; rows = []
    for x0, x1, y, z, b in ((-.173, .157, .105, .0, .03), (-.173, .157, .105, .052, .03), (-.160, .144, .092, .067, .03), (-.128, .112, .072, .104, .03), (-.096, .080, .056, .150, .024), (-.096, .080, .056, .205, .024), (-.150, .116, .063, .246, .02), (-.262, .166, .070, .282, .008), (-.262, .166, .070, .350, .008), (-.257, .162, .065, .3555, .008)):
        ring = [(x1, -y + b), (x1, y - b), (x1 - b, y), (x0 + b, y), (x0, y - b), (x0, -y + b), (x0 + b, -y), (x1 - b, -y)]; rows.append([low.p(p if z > .35 else snap(ray, T, p, (min(max(p[0], x0 + .06), x1 - .06), 0, p[2]), .02)) for p in ((a, c, z + z0) for a, c in ring)])
    us = [0, .13, .16, .47, .50, .63, .66, .97, 1.0]; grid(low, at, rows, us, [0, .10, .13, .24, .36, .50, .63, .76, .97, 1], name)
    low.face(rows[-1], [at("anvil_face", (low.v[i][0] + .262) / .428, .5 + low.v[i][1] / .146) for i in rows[-1]])
    prof = ((.140, .298, .057, .050), (.250, .306, .051, .042), (.360, .320, .033, .026), (.436, .331, .013, .011)); s = 8; hr = [[low.p(snap(ray, T, (x, w * math.cos(k * math.pi / 4 + math.pi / 8), z0 + z + h * math.sin(k * math.pi / 4 + math.pi / 8)), (x, 0, z0 + z), .015)) for k in range(s)] for x, z, w, h in prof]
    grid(low, at, hr, np.arange(s + 1) / s, [0, .36, .72, 1], "anvil_horn"); low.face(hr[-1], [at("anvil_horn", .5, .99)] * s, False)
    for k, p in enumerate(np.array(m["staples"]) / 1000): rod(low, at, p, [.012, .014, .013, .009], name, (.02, .02, .10, .09), 4)
    return low


def anvil_tongs(Low, ray, at, name, T, m):
    low = Low(name)
    for k, p in enumerate(m["arms"]): rod(low, at, np.array(p) / 1000, [.0075, .010, .012, .009, .008, .0075], name, (.01, .05 + .45 * k, .99, .45 + .45 * k), 4, up=m["out"])
    o = np.array(m["out"]); c = np.array(m["pin"]) / 1000; rod(low, at, [c - o * .004, c + o * .017], .017, name, (.32, .1, .42, .4), 6); rod(low, at, np.array(m["hook"]) / 1000, .0065, name, (.02, .1, .2, .4), 3); return low


BUILD = {"oak_stump": oak_stump, "anvil_log": anvil_log, "anvil_iron": anvil_iron, "anvil_tongs": anvil_tongs}
