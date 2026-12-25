"""Kit di legno grezzo per 3D Builds: tronco, palo, piolo, assi, legatura di corda, graticcio, telo di pelli, sassi, cesto.
  python tools/props_3dbuilds/gen_timber.py <cartella di lavoro> <lookout|shelter>
Scrive <cartella>/project/*.part.txt (un pezzo per file, in mm, Z in su), main.asm.txt (la cosa montata), design.json, e kit.json:
dove sono corteccia, nodi e cuciture (le usa paint.py) e dove va ogni pezzo (le usa kit.py, che monta la stessa cosa in Blender).
Le cose da montare stanno in fondo (LOOKOUT, SHELTER): pezzo, posto, da che parte guarda, giro su sé stesso, scala. Metri, assi di Blender
(x destra, y lontano dalla camera, z su): una scena di Godot diventa (x, -z, y).
"""
import json, math, os, sys
import numpy as np

OUT, WHAT = sys.argv[1], sys.argv[2]
P = os.path.join(OUT, "project"); os.makedirs(P, exist_ok=True)
marks = {}
by = ["", "", "", ""]                               # come si allungano x, y, z e gli spessori del pezzo che si sta scrivendo ("* long", "* thick")


def mm(v): return "%.1f mm" % v
def pt(p): return "[" + ", ".join(mm(v) + k for v, k in zip(p, by)) + "]"
def pts(l): return "[" + ", ".join(pt(p) for p in l) + "]"
def ds(l): return "[" + ", ".join(mm(v) + by[3] if np.isscalar(v) else pt(v) for v in l) + "]"


def part(name, title, body, color, material='"Pine" (density: 500 kg/m3)', made="saw then carve"):
    size = "".join('  param %s: ratio = 1 in 0.3..1.6 "%s"\n' % (k, t) for k, t in (("long", "Length"), ("thick", "Thickness")) if any(k in b for b in by))
    open(os.path.join(P, name + ".part.txt"), "w", encoding="utf-8", newline="\n").write(
        'partdown 3\npart "%s" {\n  material %s\n  color "%s"\n  made by %s\n%s%s\n  frame seat = place(origin: [0, 0, 0], z: [0, 0, 1], x: [1, 0, 0])\n}\n' % (title, material, color, made, size, body))


def log(name, title, length, d0, d1, bow, knots, seed, detail, color, cracks=3, bark=0, stub=(25, 70), tilt=0.35):
    """Un fusto scortecciato: un po' storto, coi monconi dei rami, le spaccature del legno secco, resti di corteccia in basso e la cima tagliata d'ascia."""
    r = np.random.default_rng(seed); n = 5
    zs = np.linspace(0, length, n); axis = np.stack([r.normal(0, bow, n), r.normal(0, bow, n), zs], 1); axis[0, :2] = axis[-1, :2] = 0
    diam = np.linspace(d0, d1, n) * (1 + r.normal(0, .02, n))
    at = lambda z: np.array([np.interp(z, zs, axis[:, k]) for k in (0, 1)] + [z]); wide = lambda z: np.interp(z, zs, diam) / 2
    lines = ["limb(%s, d: %s)" % (pts(axis), ds([[d, d * (1 + e), d] for d, e in zip(diam, r.normal(0, .035, n))]))]
    spots, stubs = [], []
    turn = r.uniform(0, 2 * math.pi)
    for k in range(knots):                          # i nodi girano attorno al fusto, come i rami di un pino
        z = length * (k + .6 + r.uniform(-.25, .25)) / knots; a = turn + k * 2.4 + r.uniform(-.3, .3); w = wide(z); c = at(z)
        out = np.array([math.cos(a), math.sin(a), r.uniform(.15, .55)]); long = r.uniform(*stub); big = w * r.uniform(.55, .8)
        lines.append("limb(%s, d: %s, blend: %s)" % (pts([c + out * w * .55, c + out * (w + long)]), ds([big * 1.25, big * .8]), mm(w * .45)))
        spots.append([*(c + out * w), big * .5]); stubs.append([*(c + out * w * .7), *(c + out * (w + long)), big * .62, big * .4])
    if bark:
        for _ in range(bark):
            z = length * r.uniform(.04, .5); a = r.uniform(0, 2 * math.pi); w = wide(z); c = at(z) + np.array([math.cos(a), math.sin(a), 0]) * w
            size = [w * r.uniform(1.1, 1.6)] * 2 + [length * r.uniform(.12, .26)]
            lines.append("raise(ball(%s, d: %s), by: %s, blend: %s)" % (pt(c), pt(size), mm(w * .07), mm(w * .12)))
            marks.setdefault(name, {}).setdefault("bark", []).append([*c, *[s / 2 for s in size]])
    lines.append("raise(ball(%s, d: %s), by: %s, rough: %s)" % (pt([0, 0, length / 2]), pt([d0 * 3, d0 * 3, length * 1.4]), mm(d0 * .018), mm(d0 * .55)))
    grooves = []
    for _ in range(cracks):
        z = length * r.uniform(.1, .6); a = r.uniform(0, 2 * math.pi); go = length * r.uniform(.18, .36); q = []
        for t in np.linspace(0, 1, 5): c = at(z + go * t); b = a + .12 * math.sin(t * 5 + seed); q.append(c + np.array([math.cos(b), math.sin(b), 0]) * wide(z + go * t))
        grooves.append("limb(%s, d: %s)" % (pts(q), ds([detail * .8, detail * 2.4, detail * 2.8, detail * 2.2, detail * .8])))
    if grooves: lines.append("cut([%s], on_surface: 0, blend: %s)" % (", ".join(grooves), mm(detail)))
    marks.setdefault(name, {}).update(knots=spots, stubs=stubs, axis=np.round(axis, 1).tolist(), diam=np.round(diam, 1).tolist(), length=length)
    c = math.degrees(r.uniform(0, 2 * math.pi))     # la cima, tagliata con due colpi d'ascia
    for turn, k, h in ((c, tilt, length - d1 * .1), (c + 150, tilt * 1.5, length + d1 * .16)):
        a, e = math.radians(turn), math.atan(k); n = np.array([math.sin(e) * math.cos(a), math.sin(e) * math.sin(a), math.cos(e)])
        lines.append("cut(slab(rect(%s, %s), %s, on: xy, turn: [0, %.1f deg, %.1f deg], at: %s), blend: %s)" % (mm(d1 * 5), mm(d1 * 5), mm(d1 * 2), math.degrees(e), turn, pt(np.array([0, 0, h]) + n * d1), mm(detail)))
    part(name, title, "  // Il fusto coi monconi dei rami, le spaccature del legno secco e la cima tagliata con due colpi d'ascia.\n  wood = sculpt([\n    %s\n  ], blend: %s, detail: %s)" % (",\n    ".join(lines), mm(d0 * .2), mm(detail)), color)


def plank(name, title, length, width, thick, seed, detail, color, broken=False):
    """Un'asse spaccata a cunei: bordi che ondeggiano, teste storte, solchi lungo la vena; una è rotta."""
    r = np.random.default_rng(seed); n = 9; xs = np.linspace(-length / 2, length / 2, n)
    lo = -width / 2 + r.normal(0, width * .035, n); hi = width / 2 + r.normal(0, width * .035, n)
    e = r.uniform(-1, 1, 4) * width * .16
    ring = [[x + (e[0] if i == 0 else e[1] if i == n - 1 else 0), y] for i, (x, y) in enumerate(zip(xs, lo))]
    if broken: ring[-1][0] -= width * .9; ring += [[xs[-1] - width * .25, -width * .22], [xs[-1] - width * 1.15, -width * .05], [xs[-1] - width * .1, width * .14], [xs[-1] - width * .8, width * .26]]
    ring += [[x + (e[2] if i == 0 else e[3] if i == n - 1 else 0) - (width * .45 if broken and i == n - 1 else 0), y] for i, (x, y) in reversed(list(enumerate(zip(xs, hi))))]
    lines = ["slab(polygon(%s, corner: %s), %s, on: xy, round: %s)" % (pts(ring), mm(6), mm(thick), mm(thick * .28)),
        "raise(ball([0, 0, 0], d: %s), by: %s, rough: %s)" % (pt([length * 1.4, width * 2, thick * 6]), mm(thick * .07), mm(width * .5))]
    grooves = []
    for side in (1, -1):
        for k in range(5):
            y = width * (-.38 + .19 * k + r.uniform(-.05, .05)); x0, x1 = sorted(r.uniform(-.46, .46, 2) * length)
            if x1 - x0 < length * .2: x1 = min(x0 + length * .35, length * .46)
            q = [[x0 + (x1 - x0) * t, y + width * .03 * math.sin(6 * t + k), side * thick / 2] for t in np.linspace(0, 1, 5)]
            grooves.append("limb(%s, d: %s)" % (pts(q), ds([detail * .7, detail * 2, detail * 2.4, detail * 1.8, detail * .7])))
    lines.append("cut([%s], blend: %s)" % (", ".join(grooves), mm(detail)))
    pegs = [[s * length * .43, width * .2 * k, thick / 2] for s in (1, -1) for k in (1, -1)]
    if broken: pegs = [p for p in pegs if p[0] < 0]
    lines.append("ball(%s, d: %s, blend: 2 mm)" % (pts(pegs), pt([34, 34, 16])))
    marks[name] = {"pegs": pegs, "size": [length, width, thick], "ring": np.round(ring, 1).tolist()}
    part(name, title, "  // L'asse, coi solchi lungo la vena e i cavicchi alle teste.\n  wood = sculpt([\n    %s\n  ], blend: 3 mm, detail: %s)" % (",\n    ".join(lines), mm(detail)), color)


def wrap(name, title, seed, inner, rope, turns, detail):
    """Legatura: giri di corda attorno al fusto, tre giri di traverso che stringono il palo, il nodo e i due capi che pendono."""
    r = np.random.default_rng(seed); k = 12; lines = []
    for t in range(turns):                          # ogni giro è un anello suo, un po' storto: una vera elica qui non si distingue
        h = (t - (turns - 1) / 2) * rope * 1.02; a0 = r.uniform(0, 6.3)
        q = [[(inner / 2 + rope * .42) * math.cos(a), (inner / 2 + rope * .42) * math.sin(a), h + rope * .22 * math.sin(a + a0)] for a in np.linspace(0, 2 * math.pi, k + 1)]
        lines.append("limb(%s, d: %s, blend: 3 mm)" % (pts(q), mm(rope * r.uniform(.94, 1.06))))
    for t in range(3):                              # di traverso, sul davanti (-y), dove passa l'altro palo
        o = (t - 1) * rope * .96; R = inner / 2 + rope * 1.25
        q = [[R * math.cos(a) * .98 + o * .7, -R * .12 + R * 1.06 * math.sin(a), 1.05 * R * .62 * math.cos(a) + o * .7] for a in np.linspace(0, 2 * math.pi, k + 1)]
        lines.append("limb(%s, d: %s, blend: 3 mm)" % (pts(q), mm(rope)))
    y = -(inner / 2 + rope * 1.7)
    lines.append("ball(%s, d: %s, blend: 6 mm)" % (pt([rope, y, -rope * .4]), pt([rope * 2.1, rope * 1.7, rope * 1.8])))
    for s in (-1, 1):
        lines.append("limb(%s, d: %s, blend: 4 mm)" % (pts([[rope + s * rope * .4, y, -rope], [rope + s * rope * 1.1, y - rope * .5, -rope * 3.2], [rope + s * rope * .8, y - rope * .1, -rope * (5.6 + s)]]), ds([rope * .9, rope * .85, rope * 1.1])))
    marks[name] = {"rope": rope, "inner": inner, "turns": turns}
    part(name, title, "  // I giri attorno al fusto, quelli che stringono il palo, il nodo coi capi.\n  rope = sculpt([\n    %s\n  ], blend: 3 mm, detail: %s)" % (",\n    ".join(lines), mm(detail)), "#a58a5c", '"Hemp rope" (density: 900 kg/m3)', '"twisting" then "lashing"')


def hurdle(name, title, wide, tall, stakes, rows, seed, detail):
    """Graticcio: paletti e vimini intrecciati, coi paletti che spuntano sopra e le punte dei vimini che escono di lato."""
    r = np.random.default_rng(seed); lines = []; xs = np.linspace(-wide / 2 + 70, wide / 2 - 70, stakes)
    for x in xs:
        up = tall + r.uniform(30, 130)
        lines.append("limb(%s, d: %s)" % (pts([[x + r.uniform(-8, 8), 0, -60], [x, r.uniform(-5, 5), tall / 2], [x + r.uniform(-14, 14), 0, up]]), ds([46, 42, 36])))
    for k in range(rows):
        z = 40 + (tall - 70) * k / (rows - 1); s = 1 if k % 2 else -1; q = []
        ends = [-wide / 2 - r.uniform(0, 50)] + [v for a, b in zip(xs, np.append(xs[1:], None)) for v in ((a,) if b is None else (a, (a + b) / 2))] + [wide / 2 + r.uniform(0, 50)]
        for i, x in enumerate(ends):
            j = (i - 1) // 2; on = i % 2 == 1; y = 0 if not on else s * (1 if j % 2 else -1) * 33
            q.append([x, y, z + r.uniform(-6, 6)])
        d = r.uniform(27, 36); lines.append("limb(%s, d: %s)" % (pts(q), ds([d * .8] + [d] * (len(q) - 2) + [d * .6])))
    marks[name] = {"stakes": xs.tolist(), "size": [wide, tall]}
    part(name, title, "  // Paletti piantati e vimini passati uno davanti e uno dietro.\n  wicker = sculpt([\n    %s\n  ], blend: 3 mm, detail: %s)" % (",\n    ".join(lines), mm(detail)), "#8a7350", '"Willow" (density: 450 kg/m3)', '"weaving"')


def stone(name, title, size, seed, detail):
    r = np.random.default_rng(seed); w, d, h = size
    lines = ["ball([0, 0, %s], d: %s)" % (mm(h * .42), pt([w, d, h])), "ball(%s, d: %s, blend: %s)" % (pt([w * .16, -d * .1, h * .5]), pt([w * .72, d * .8, h * .84]), mm(w * .12))]
    for _ in range(7):                              # spigoli: fette tagliate via, come una pietra spaccata
        a, e = r.uniform(0, 6.3), r.uniform(-.1, 1.1); n = np.array([math.cos(a) * math.cos(e), math.sin(a) * math.cos(e), math.sin(e)]); c = np.array([0, 0, h * .45]) + n * np.array([w, d, h]) * r.uniform(.42, .47)
        lines.append("cut(slab(rect(%s, %s), %s, on: xy, turn: [0, %.1f deg, %.1f deg], at: %s), blend: %s)" % (mm(w * 2), mm(w * 2), mm(w), 90 - math.degrees(e), math.degrees(a), pt(c + n * w / 2), mm(w * .05)))
    lines.append("raise(ball([0, 0, %s], d: %s), by: %s, rough: %s)" % (mm(h / 2), pt([w * 2, d * 2, h * 3]), mm(w * .02), mm(w * .16)))
    part(name, title, "  // Una pietra di campo, con le facce spaccate.\n  rock = sculpt([\n    %s\n  ], blend: %s, detail: %s)" % (",\n    ".join(lines), mm(w * .05), mm(detail)), "#767a7a", '"Stone" (density: 2600 kg/m3)', '"splitting"')


def basket(name, title, d, h, seed, detail):
    """Cesto di vimini basso, col bordo intrecciato e i due manici."""
    r = np.random.default_rng(seed); lines = []; n = 9
    shape = lambda t: d / 2 * (.72 + .30 * math.sin(math.pi * (.18 + .55 * t)))
    for k in range(n):
        t = k / (n - 1); R = shape(t); z = 16 + (h - 40) * t; w = 14
        q = [[(R + 5 * math.cos(w / 2 * a + (math.pi if k % 2 else 0))) * math.cos(a), (R + 5 * math.cos(w / 2 * a + (math.pi if k % 2 else 0))) * math.sin(a), z] for a in np.linspace(0, 2 * math.pi, w * 2 + 1)]
        lines.append("limb(%s, d: %s)" % (pts(q), mm(h / n * 1.02)))
    R = shape(1) + 4
    lines.append("limb(%s, d: 30 mm)" % pts([[R * math.cos(a), R * math.sin(a), h - 14 + 4 * math.sin(5 * a)] for a in np.linspace(0, 2 * math.pi, 21)]))
    for s in (1, -1): lines.append("limb(%s, d: 20 mm)" % pts([[s * R, -70, h - 14], [s * (R + 12), -45, h + 52], [s * (R + 12), 45, h + 52], [s * R, 70, h - 14]]))
    lines.append("ball([0, 0, %s], d: %s)" % (mm(h * .72), pt([shape(.8) * 1.9, shape(.8) * 1.9, h * .5])))      # la roba dentro
    marks[name] = {"size": [d, h], "fill": h * .72}
    part(name, title, "  // Giri di vimini, il bordo, i manici e la roba dentro.\n  wicker = sculpt([\n    %s\n  ], blend: 2 mm, detail: %s)" % (",\n    ".join(lines), mm(detail)), "#8a7350", '"Willow" (density: 450 kg/m3)', '"weaving"')


def hide(name, title, sag, wide, deep, seed, nu=15, nv=11, thick=14):
    """Telo di pelli cucite: appeso agli angoli, fa la pancia in mezzo e ha l'orlo irregolare. sag = quanto scende in mezzo."""
    r = np.random.default_rng(seed); edge = lambda n: np.convolve(r.normal(0, 1, n + 4), [.25, .5, .25], "same")[2:-2]
    a, b, c, e = edge(nv) * 45, edge(nv) * 45, edge(nu) * 55, edge(nu) * 55; rows = []
    fold = r.uniform(0, 6.3, 3)
    for j in range(nv):
        v = j / (nv - 1) * 2 - 1; row = []
        for i in range(nu):
            u = i / (nu - 1) * 2 - 1
            pull = 1 - .10 * (1 - v * v) * abs(u) ** 3                      # l'orlo rientra fra un angolo e l'altro, come una pelle tirata
            tuck = 1 - .12 * (1 - u * u) * abs(v) ** 3
            x = u * wide / 2 * pull + (a[j] * -min(u, 0) + b[j] * max(u, 0)) * abs(u) ** 2
            y = v * deep / 2 * tuck + (c[i] * -min(v, 0) + e[i] * max(v, 0)) * abs(v) ** 2
            z = -sag * (1 - u * u) * (1 - v * v) - sag * .30 * ((1 - u * u) + (1 - v * v)) + 16 * math.sin(3.1 * u + fold[0]) * math.cos(2.3 * v + fold[1]) + 10 * math.sin(7 * u * v + fold[2])
            row.append([x, y, z])
        rows.append(row)
    marks[name] = {"grid": np.round(rows, 1).tolist(), "thick": thick, "size": [wide, deep]}
    part(name, title, "  // Le pelli cucite insieme, appese agli angoli.\n  let folds = [\n    %s\n  ]\n  hides = skin(folds, thick: %s)" % (",\n    ".join(pts(x) for x in rows), mm(thick)), "#7a6048", '"Rawhide" (density: 900 kg/m3)', '"sewing"')


def cover(name, title, wide, seed, ribs, nu=21, nv=13, thick=14):
    """Pelli cucite stese sul riparo: pendono davanti dal colmo, scendono fino a terra e fanno la pancia fra un palo e l'altro (ribs, in mm)."""
    r = np.random.default_rng(seed); edge = lambda n: np.convolve(r.normal(0, 1, n + 4), [.25, .5, .25], "same")[2:-2]
    side = np.array([[-330, 1500], [-190, 1760], [-20, 1880], [190, 1720], [640, 1300], [1100, 850], [1560, 400], [1900, 90], [2120, 22]], float)     # profilo (y, z) dall'orlo davanti a quello dietro
    run = np.r_[0, np.cumsum(np.linalg.norm(np.diff(side, axis=0), axis=1))]; at = lambda s: np.array([np.interp(s, run, side[:, k]) for k in (0, 1)])
    a, b, c, e = edge(nv) * 50, edge(nv) * 50, edge(nu) * 70, edge(nu) * 80; rows = []
    for j in range(nv):
        v = j / (nv - 1); row = []
        for i in range(nu):
            u = i / (nu - 1) * 2 - 1; x = u * wide / 2 + a[j] * max(-u, 0) ** 3 + b[j] * max(u, 0) ** 3
            y, z = at(np.clip(v * run[-1] + (c[i] * (1 - v) ** 4 + e[i] * v ** 4), 0, run[-1]))
            near = min(abs(x - q) for q in ribs); sag = 62 * min(near / 260, 1) ** 1.4 * math.sin(math.pi * np.clip(v * 1.15 - .12, 0, 1)) ** .7
            drop = 150 * max(abs(u) - .86, 0) / .14 * (1 - v * .7)                        # ai lati ricade oltre l'ultimo palo
            row.append([x, y - sag * .55, max(z - sag * .8 - drop + 9 * math.sin(5 * u + 3 * v), 16)])
        rows.append(row)
    marks[name] = {"grid": np.round(rows, 1).tolist(), "thick": thick, "size": [wide, float(run[-1])]}
    part(name, title, "  // Le pelli stese sui pali: orlo davanti, colmo, falda fino a terra.\n  let folds = [\n    %s\n  ]\n  hides = skin(folds, thick: %s)" % (",\n    ".join(pts(x) for x in rows), mm(thick)), "#7a6048", '"Rawhide" (density: 900 kg/m3)', '"sewing"')


def furs(name, title, seed, detail):
    """Giaciglio: fronde sotto, due pellicce buttate sopra e una arrotolata a cuscino, legata con due corde."""
    r = np.random.default_rng(seed); lines = ["slab(rect(1840 mm, 760 mm, corner: 120 mm), 90 mm, on: xy, round: 60 mm, at: [0, 0, 40 mm])"]
    for x, y, w, d, t in ((180, -30, 1260, 800, 4), (-250, 60, 900, 700, -9)):
        lines.append("slab(rect(%s, %s, corner: 150 mm), 70 mm, on: xy, round: 50 mm, turn: [0, 0, %d deg], at: [%s, %s, %s], blend: 14 mm)" % (mm(w), mm(d), t, mm(x), mm(y), mm(88 if x > 0 else 120)))
    lines.append("limb([[-800 mm, -330 mm, 170 mm], [-790 mm, 0, 178 mm], [-810 mm, 340 mm, 168 mm]], d: [205 mm, 225 mm, 200 mm], blend: 10 mm)")
    lines += ["limb(%s, d: 20 mm, blend: 3 mm)" % pts([[-800 + 116 * math.cos(q), y, 174 + 116 * math.sin(q)] for q in np.linspace(0, 2 * math.pi, 13)]) for y in (-170, 180)]
    for _ in range(9):                              # pieghe e bozze della pelliccia
        x, y = r.uniform(-500, 800), r.uniform(-300, 300); a = r.uniform(0, 3.1); q = [[x + t * math.cos(a) * 190, y + t * math.sin(a) * 190, 128 if x > -100 else 158] for t in (-1, 0, 1)]
        lines.append("raise(limb(%s, d: [60 mm, 130 mm, 60 mm]), by: %s, blend: 50 mm)" % (pts(q), mm(r.choice([-13, 15]))))
    lines.append("raise(ball([0, 0, 100 mm], d: [2400 mm, 1400 mm, 600 mm]), by: 5 mm, rough: 46 mm)")
    marks[name] = {"size": [1900, 860], "roll": [-800, 116]}
    part(name, title, "  // Fronde, due pellicce e quella arrotolata a cuscino.\n  bed = sculpt([\n    %s\n  ], blend: 20 mm, detail: %s)" % (",\n    ".join(lines), mm(detail)), "#6b5a49", '"Fur" (density: 200 kg/m3)', '"sewing"')


def skull(name, title, detail):
    """Teschio di caprone: i predoni lo appendono dove tutti lo vedono."""
    horn = []
    for t in np.linspace(0, 1, 9):
        a = -1.2 + 4.3 * t; R = 105 * (1 - .38 * t); horn.append([48 + 105 * t ** .9 + 18 * t, 62 + R * math.cos(a) * .9, 40 + R * math.sin(a)])
    ridges = ", ".join("ball(%s, d: %s, blend: 4 mm, pair: true)" % (pt(np.array(horn[i]) * (1 - f) + np.array(horn[i + 1]) * f), mm((64 - 46 * (i + f) / 8) * 1.13)) for i in range(0, 7) for f in (0., .5))
    lines = ["ball([0, 40 mm, 0], d: [118 mm, 150 mm, 104 mm])", "limb([[0, 0, 0], [0, -110 mm, -28 mm], [0, -215 mm, -50 mm]], d: [[104 mm, 90 mm, 88 mm], [72 mm, 60 mm, 58 mm], [44 mm, 40 mm, 30 mm]], blend: 26 mm)",
        "limb([[30 mm, -22 mm, 26 mm], [50 mm, 14 mm, 20 mm], [44 mm, 50 mm, 6 mm]], d: [22 mm, 26 mm, 20 mm], pair: true, blend: 12 mm)",
        "cut(ball([50 mm, -4 mm, 0], d: [46 mm, 50 mm, 44 mm], pair: true), blend: 5 mm)", "cut(limb([[9 mm, -168 mm, -24 mm], [10 mm, -222 mm, -40 mm]], d: [15 mm, 20 mm], pair: true), blend: 3 mm)",
        "limb(%s, d: %s, pair: true, blend: 10 mm)" % (pts(horn), ds(np.linspace(64, 16, 9))), ridges,
        "raise(ball([0, 0, 0], d: [500 mm, 700 mm, 500 mm]), by: 1.2 mm, rough: 18 mm)"]
    marks[name] = {"horn": np.round(horn, 1).tolist()}
    part(name, title, "  // Cranio, muso, orbite e corna ad anelli.\n  bone = sculpt([\n    %s\n  ], blend: 14 mm, detail: %s)" % (",\n    ".join(lines), mm(detail)), "#cfc6ad", '"Bone" (density: 1700 kg/m3)', '"cleaning"')


# ---------------------------------------------------------------- le cose montate: (pezzo, da, a) per pali e tronchi, oppure (pezzo, posto, (giro x, y, z) in gradi, scala)
def beam(piece, a, b, roll=0., thick=1.):
    """Un palo da a verso b (metri): si allunga da solo, lo spessore resta quello del pezzo per `thick`."""
    return {"piece": piece, "a": list(a), "b": list(b), "roll": roll, "thick": thick}


def put(piece, at, turn=(0, 0, 0), scale=1.):
    return {"piece": piece, "at": list(at), "turn": list(turn), "scale": [scale] * 3 if np.isscalar(scale) else list(scale)}


def lookout():
    """La vedetta: quattro fusti storti, più alti dietro e a sinistra, dove reggono il telo; impalcato di assi spaccate, graticci, scala a pioli.
    Le gambe stanno dove sono le collisioni della scena di Godot: x ±1,25, y 0,3 e 2,4, impalcato a 2,3 m, scala davanti a destra."""
    t = []
    fl, fr, bl, br = (-1.32, .22), (1.30, .24), (-1.30, 2.44), (1.28, 2.46)
    t += [beam("trunk", (*fl, -.18), (-1.17, .34, 4.05), 20, 1.0), beam("trunk", (*fr, -.18), (1.19, .33, 3.22), 200, .94), beam("trunk", (*bl, -.18), (-1.18, 2.34, 4.30), 110, 1.0), beam("trunk", (*br, -.18), (1.20, 2.36, 3.42), 300, .96)]
    leg = {"fl": (np.array([-1.32, .22, -.18]), np.array([-1.17, .34, 4.05])), "fr": (np.array([1.30, .24, -.18]), np.array([1.19, .33, 3.22])), "bl": (np.array([-1.30, 2.44, -.18]), np.array([-1.18, 2.34, 4.30])), "br": (np.array([1.28, 2.46, -.18]), np.array([1.20, 2.36, 3.42]))}
    on = lambda k, z: leg[k][0] + (leg[k][1] - leg[k][0]) * (z - leg[k][0][2]) / (leg[k][1][2] - leg[k][0][2])
    # travi sotto l'impalcato, davanti e dietro, che sporgono; poi due travetti
    t += [beam("pole", (-1.72, .16, 2.13), (1.66, .20, 2.19), 0, 1.25), beam("pole", (1.70, 2.52, 2.16), (-1.60, 2.50, 2.20), 90, 1.25)]
    t += [beam("pole", (-.62, -.02, 2.24), (-.58, 2.72, 2.25), 40, .9), beam("pole", (.60, 2.74, 2.24), (.64, .0, 2.25), 160, .9)]
    # impalcato: nove assi lungo x, una rotta
    y = .02; row = [("plank_a", 0, 1.0, 1.02, .5), ("plank_b", 180, .98, 1.0, -1.2), ("plank_c", 0, 1.0, 1.0, .8), ("plank_a", 180, 1.02, .92, 0), ("plank_b", 0, 1.0, 1.05, 1.0), ("plank_a", 0, .97, 1.0, -.6), ("plank_c", 180, 1.0, .96, .6), ("plank_b", 0, 1.03, .98, -.8), ("plank_a", 180, 1.0, 1.0, .4)]
    for i, (k, turn, long, wide, skew) in enumerate(row):
        t.append(put(k, ((-1) ** i * .035 + (.03 if i % 3 else -.05), y + .14, 2.335 + (.010 if i % 2 else 0) + (.012 if i == 4 else 0)), (0, (.4 if i % 2 else -.3), turn + skew), (long, wide, 1))); y += .287
    # controventi: una croce a sinistra, un puntone per lato
    t += [beam("pole", on("fl", .42) + (-.13, 0, 0), on("bl", 1.92) + (-.13, 0, 0), 30, .82), beam("pole", on("bl", .45) + (-.20, 0, 0), on("fl", 1.90) + (-.20, 0, 0), 80, .78)]
    t += [beam("pole", on("br", .40) + (.13, 0, 0), on("fr", 1.95) + (.13, 0, 0), 120, .82)]
    t += [beam("pole", on("bl", .62) + (0, .14, 0), on("br", 2.02) + (0, .14, 0), 10, .82)]
    # parapetto: correnti e graticci dietro, a sinistra e mezzo davanti
    t += [beam("pole", on("bl", 3.17) + (-.32, .13, 0), on("br", 3.13) + (.30, .13, 0), 70, .72), beam("pole", on("fl", 3.13) + (-.12, -.30, 0), on("bl", 3.20) + (-.12, .28, 0), 15, .72)]
    t += [put("hurdle", (-.62, 2.36, 2.42), (2, 0, 178), (.90, 1, .92)), put("hurdle", (.60, 2.38, 2.40), (-1, 0, 2), (.90, 1, .88)), put("hurdle", (-1.17, 1.36, 2.41), (0, 1, 91), (1.42, 1, .90))]
    # il telo: mezzo tetto, sulla parte sinistra, legato alla trave alta e ai due fusti
    t += [beam("pole", on("bl", 4.12) + (-.36, .12, 0), (.62, 2.42, 3.98), 55, .78), beam("pole", on("fl", 3.90) + (-.36, -.12, 0), (.58, .12, 3.66), 5, .78), beam("pole", (.46, 2.36, 2.36), (.50, 2.36, 4.12), 20, .80), beam("pole", (.44, .30, 2.36), (.48, .22, 3.80), 75, .80)]
    t += [put("hide", (-.42, 1.27, 4.02), (-7.5, 3.5, 0), (1, 1, 1))]
    # scala: due montanti che spuntano sopra l'impalcato e sette pioli
    l0, l1, r0, r1 = np.array([.30, -.80, -.05]), np.array([.42, .10, 3.18]), np.array([.93, -.78, -.05]), np.array([.88, .12, 3.02])
    t += [beam("pole", l0, l1, 140, .78), beam("pole", r0, r1, 250, .78)]
    for i in range(7):
        h = (.40 + .345 * i + .05 + (.02 if i % 2 else 0)) / 3.23; a, b = l0 + (l1 - l0) * h, r0 + (r1 - r0) * h; d = (b - a) / np.linalg.norm(b - a)
        t.append(beam("rung", a - d * .10 + (0, -.05, 0), b + d * .09 + (0, -.05, .012), 40 * i, 1.))
    # legature: dove i pali si incrociano coi fusti
    for k, z, turn, s in (("fl", 2.15, 0, 1.04), ("fr", 2.17, 0, .98), ("bl", 2.18, 180, 1.04), ("br", 2.18, 180, 1.0), ("fl", 3.90, 0, .84), ("bl", 4.12, 180, .84), ("fl", 1.90, 270, 1.05), ("bl", 1.92, 270, 1.05), ("fr", 1.95, 90, 1.0), ("br", 3.13, 180, .86), ("bl", 3.18, 215, .92), ("fl", 3.13, 300, .92)):
        c = on(k, z); d = leg[k][1] - leg[k][0]; d /= np.linalg.norm(d); t.append(put("wrap", c, (math.degrees(-math.asin(d[1])), math.degrees(math.asin(d[0])), turn), s))
    # ai piedi: sassi incastrati; attorno: cesto sull'impalcato, teschio davanti
    r = np.random.default_rng(5)
    for k in ("fl", "fr", "bl", "br"):
        for j in range(4):
            a = j * 1.57 + r.uniform(-.3, .3); c = leg[k][0]; q = r.uniform(.20, .25); t.append(put("stone_a" if j % 2 else "stone_b", (c[0] + math.cos(a) * q, c[1] + math.sin(a) * q, -.05), (0, 0, r.uniform(0, 360)), r.uniform(.72, 1.05)))
    t += [put("basket", (.86, 1.92, 2.37), (0, 0, 25), 1.), put("skull", (0.0, .02, 2.10), (-14, 0, 3), 1.15)]
    return t


def shelter():
    """Il riparo dei predoni: due capriate di pali legati, il colmo, cinque travetti fino a terra, le pelli stese sopra, un graticcio contro il vento e il giaciglio.
    Origine sotto il colmo; dentro la scena sta dove c'erano i due pali di prima (collisione da y 0,3 a 1,8)."""
    t = [beam("pole", (-1.30, -.46, -.10), (-1.12, .20, 2.10), 20, .92), beam("pole", (-1.24, .52, -.10), (-1.17, -.20, 2.04), 200, .86), beam("pole", (1.28, -.44, -.10), (1.10, .22, 2.02), 110, .88), beam("pole", (1.22, .54, -.10), (1.17, -.24, 2.08), 310, .92)]
    t += [beam("pole", (-1.62, .03, 1.74), (1.58, -.01, 1.78), 60, .95), beam("pole", (-1.42, 1.02, .82), (1.44, 1.10, .77), 10, .66)]
    for i, x in enumerate((-1.08, -.53, .02, .55, 1.09)): t.append(beam("pole", (x + (.03 if i % 2 else -.03), 1.86 + .03 * (i % 2), -.08), (x, -.08, 1.80 - .02 * (i % 2)), 70 * i, .62))
    for x, y, turn in ((-1.17, .0, 90), (1.15, .0, 270)): t.append(put("wrap", (x, y, 1.76), (0, 90, turn), .80))
    t += [put("wrap", (-1.42, .03, 1.745), (90, 0, 90), .62), put("cover", (0, 0, 0)), put("furs", (.10, .74, 0), (0, 0, 2)), put("hurdle", (-1.38, .56, .04), (0, 3, 92), (.62, 1, 1.0))]
    r = np.random.default_rng(9)
    for i, x in enumerate((-1.36, -.78, -.12, .46, 1.02, 1.42)): t.append(put("stone_a" if i % 2 else "stone_b", (x, 2.08 + r.uniform(-.07, .06), .0), (0, 0, r.uniform(0, 360)), r.uniform(.72, 1.1)))
    t += [put("basket", (1.52, .62, 0), (0, 0, 40), .92), put("skull", (-1.20, -.24, 1.93), (-30, 0, -14), .95)]
    return t


KIT = {
    "trunk": lambda: log("trunk", "Fusto", 3600, 236, 172, 26, 8, 3, 7, "#8d7a60", 4, 5),
    "pole": lambda: log("pole", "Palo", 3000, 118, 88, 22, 7, 12, 4.5, "#9a8768", 3, 3, (8, 34)),
    "rung": lambda: log("rung", "Piolo", 800, 58, 52, 5, 2, 21, 2.6, "#a8936f", 1, 0, (2, 8), .15),
    "plank_a": lambda: plank("plank_a", "Asse larga", 2920, 282, 54, 31, 5, "#85735a"),
    "plank_b": lambda: plank("plank_b", "Asse storta", 2860, 268, 50, 47, 5, "#7c6b54"),
    "plank_c": lambda: plank("plank_c", "Asse rotta", 2900, 276, 52, 58, 5, "#8a785e", True),
    "wrap": lambda: wrap("wrap", "Legatura", 4, 206, 26, 6, 3),
    "hurdle": lambda: hurdle("hurdle", "Graticcio", 1300, 760, 5, 15, 9, 4.5),
    "hide": lambda: hide("hide", "Telo di pelli", 150, 2080, 2560, 14),
    "cover": lambda: cover("cover", "Pelli stese", 2980, 23, (-1080, -530, 20, 550, 1090)),
    "furs": lambda: furs("furs", "Giaciglio di pellicce", 11, 7),
    "stone_a": lambda: stone("stone_a", "Pietra", (310, 250, 200), 6, 3),
    "stone_b": lambda: stone("stone_b", "Pietra tonda", (240, 270, 170), 17, 3),
    "basket": lambda: basket("basket", "Cesto", 460, 300, 8, 3),
    "skull": lambda: skull("skull", "Teschio di caprone", 2.6),
}
THINGS = {"lookout": (lookout, "Raider lookout"), "shelter": (shelter, "Raider shelter")}


def matrix(e, length):
    """Matrice 4x4 (metri) di un pezzo montato: quella che usano sia l'assembly sia Blender."""
    if "a" in e:
        a, b = np.array(e["a"], float), np.array(e["b"], float); z = b - a; L = np.linalg.norm(z); z /= L
        x = np.cross((0, 1, 0), z); x /= np.linalg.norm(x); y = np.cross(z, x); c, s = math.cos(math.radians(e["roll"])), math.sin(math.radians(e["roll"]))
        R = np.stack([c * x + s * y, -s * x + c * y, z], 1); S = np.array([e["thick"], e["thick"], L / length]); at = a
    else:
        rx, ry, rz = (math.radians(v) for v in e["turn"])
        X = np.array([[1, 0, 0], [0, math.cos(rx), -math.sin(rx)], [0, math.sin(rx), math.cos(rx)]]); Y = np.array([[math.cos(ry), 0, math.sin(ry)], [0, 1, 0], [-math.sin(ry), 0, math.cos(ry)]]); Z = np.array([[math.cos(rz), -math.sin(rz), 0], [math.sin(rz), math.cos(rz), 0], [0, 0, 1]])
        R = X @ Y @ Z; S = np.array(e["scale"], float); at = np.array(e["at"], float)
    M = np.eye(4); M[:3, :3] = R * S; M[:3, 3] = at; return M, R, S, at


if __name__ == "__main__":
    make, title = THINGS[WHAT]; items = make(); used = sorted({e["piece"] for e in items}, key=list(KIT).index)
    LENGTH = {"trunk": 3.6, "pole": 3.0, "rung": .8}
    for k in used:
        by[:] = [" * thick", " * thick", " * long", " * thick"] if k in LENGTH else [" * long", "", "", ""] if k == "hurdle" else [""] * 4
        KIT[k]()
    by[:] = [""] * 4
    lines, n = [], {}
    for e in items:
        M, R, S, at = matrix(e, LENGTH.get(e["piece"], 1.)); e["matrix"] = np.round(M, 5).tolist(); i = n[e["piece"]] = n.get(e["piece"], 0) + 1
        # nell'artefatto i pali e i graticci si allungano a passi di 5 cm su un metro (meno pezzi diversi da costruire); assi, sassi e legature restano della loro misura
        who = "%s_%d" % (e["piece"], i); f = lambda v: "[" + ", ".join("%.4f" % q for q in v) + "]"; step = lambda v: math.ceil(v * 20 - .3) / 20
        size = ", long: %.2f, thick: %.2f" % (step(S[2]), step(S[0])) if e["piece"] in LENGTH else ", long: %.2f" % step(S[0]) if e["piece"] == "hurdle" else ""
        lines += ['  use %s = part("%s.part"%s)' % (who, e["piece"], size), "  frame %s_place = place(origin: %s, z: %s, x: %s)" % (who, pt(at * 1000), f(R[:, 2]), f(R[:, 0])), "  joint %s_joint = fixed(%s_place, %s.seat, same_way: true)" % (who, who, who)]
    open(os.path.join(P, "main.asm.txt"), "w", encoding="utf-8", newline="\n").write('partdown 3\nassembly "%s" {\n%s\n}\n' % (title, "\n".join(lines)))
    json.dump({"what": WHAT, "marks": marks, "items": items}, open(os.path.join(OUT, "kit.json"), "w"))
    print("KIT", WHAT, len(items), "pezzi montati da", len(used), "pezzi diversi:", ", ".join("%s×%d" % (k, n[k]) for k in used))
