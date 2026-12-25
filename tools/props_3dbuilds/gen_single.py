"""Oggetti di pochi pezzi, ognuno con la sua texture: il ceppo della quercia abbattuta e l'incudine sul ceppo cerchiato.
  python tools/props_3dbuilds/gen_single.py <cartella di lavoro> <oak_stump|anvil>
Scrive <cartella>/project/ (un file per pezzo e main.asm.txt) e kit.json: posto nell'atlante, triangoli e segni di ogni pezzo, per kit.py e paint_single.py.
mm, z in su; il davanti (verso la camera) è -y.
"""
import json, math, os, sys
import numpy as np

OUT, WHAT = sys.argv[1], sys.argv[2]
P = os.path.join(OUT, "project"); os.makedirs(P, exist_ok=True)
mm = lambda v: "%.1f mm" % v
pt = lambda p: "[" + ", ".join(mm(v) for v in p) + "]"
pts = lambda l: "[" + ", ".join(pt(p) for p in l) + "]"
ds = lambda l: "[" + ", ".join(mm(v) if np.isscalar(v) else pt(v) for v in l) + "]"
marks, pieces = {}, {}


def part(name, title, note, lines, blend, detail, color, material, made, **cells):
    open(os.path.join(P, name + ".part.txt"), "w", encoding="utf-8", newline="\n").write(
        'partdown 3\npart "%s" {\n  material %s\n  color "%s"\n  made by %s\n  // %s\n  body = sculpt([\n    %s\n  ], blend: %s, detail: %s)\n  frame seat = place(origin: [0, 0, 0], z: [0, 0, 1], x: [1, 0, 0])\n}\n'
        % (title, material, color, made, note, ",\n    ".join(lines), mm(blend), mm(detail)))
    for k, q in cells.items(): pieces[k] = {"cell": q}


def plane(at, tilt, turn, size, deep, blend):
    """Un colpo d'ascia: toglie tutto quello che sta sopra un piano inclinato."""
    a, e = math.radians(turn), math.radians(tilt); n = np.array([math.sin(e) * math.cos(a), math.sin(e) * math.sin(a), math.cos(e)])
    return "slab(rect(%s, %s), %s, on: xy, turn: [0, %.1f deg, %.1f deg], at: %s)" % (mm(size), mm(size), mm(deep), tilt, turn, pt(np.array(at) + n * deep / 2))


under = lambda z: "cut(slab(rect(3000 mm, 3000 mm), 1000 mm, on: xy, at: [0, 0, %s]))" % mm(z - 500)      # il sotto, che sta nella terra


def oak_stump():
    r = np.random.default_rng(12); top = 500; lines = ["limb([[0, 0, -120 mm], [14 mm, -8 mm, 200 mm], [0, 0, 640 mm]], d: %s)" % ds([[930, 900, 900], [850, 820, 850], [830, 800, 830]])]
    roots, grooves = [], []
    for k in range(9):                              # le radici: contrafforti che partono alti dal fusto, si schiacciano, girano e s'infilano nella terra
        big = 1.0 if k % 2 == 0 else r.uniform(.62, .8); a = k * 2 * math.pi / 9 + r.uniform(-.13, .13); b = a + r.uniform(-.22, .22); go = r.uniform(.84, 1.1) * (.55 + .45 * big); u = lambda w, d, z: [d * math.cos(w), d * math.sin(w), z]
        q = [u(a, 330, 400 * big), u(a, 400 + 30 * big, 215 * big), u((a * 2 + b) / 3, 430 + 150 * go, 72 * big), u((a + 2 * b) / 3, 430 + 300 * go, 2), u(b, 430 + 450 * go, -88)]; w = 190 * big
        roots.append(q); lines.append("limb(%s, d: %s, blend: 120 mm)" % (pts(q), ds([[w * .8, w * .8, w * 1.5], [w, w, w * 1.45], [w * .92, w * .92, w * .95], [w * .66, w * .66, w * .55], [w * .3, w * .3, w * .3]])))
        for o in (-.34, .02, .36) if big == 1 else (-.2, .22):      # i solchi scendono dal fusto lungo la radice
            side = np.array([-math.sin(a), math.cos(a), 0]) * w * o; g = [np.array(u(a + o * .35, 440, r.uniform(420, 560)))] + [np.array(p) + side * f + np.array([0, 0, up]) for p, f, up in ((q[1], 1., w * .55), (q[2], .95, w * .45), (q[3], .7, w * .25))]
            d = r.uniform(15, 25); grooves.append("limb(%s, d: %s)" % (pts(g), ds([d * .6, d * 1.2, d, d * .4])))
    lines.append("raise(ball([0, 0, 200 mm], d: [2400 mm, 2400 mm, 1500 mm]), by: 11 mm, rough: 170 mm)")
    for k in range(26):                             # la corteccia della quercia: solchi fondi che si aprono e si chiudono
        a = 2 * math.pi * k / 26 + r.uniform(-.06, .06); z1, z0 = r.uniform(430, 560), r.uniform(130, 300); q = []
        for t in np.linspace(0, 1, 5): z = z1 + (z0 - z1) * t; w = a + .06 * math.sin(t * 6 + k * 1.7); rr = 430 + 60 * max(0, 1 - z / 330) ** 1.6; q.append([rr * math.cos(w), rr * math.sin(w), z])
        d = r.uniform(15, 27); grooves.append("limb(%s, d: %s)" % (pts(q), ds([d * .5, d, d * 1.15, d, d * .5])))
    lines.append("cut([%s], on_surface: 0, blend: 9 mm)" % ", ".join(grooves))
    turn = 35.                                      # la tacca dalla parte della caduta, il taglio dietro più alto, in mezzo la cerniera che si è strappata
    c, s = math.cos(math.radians(turn)), math.sin(math.radians(turn))
    lines.append("cut(%s, blend: 6 mm)" % plane([70 * c, 70 * s, top - 45], 21, turn, 2200, 900, 6))
    lines.append("cut(%s, blend: 6 mm)" % plane([-60 * c, -60 * s, top + 42], 7, turn + 180, 2200, 900, 6))
    chips = []
    for k in range(13):                             # le schegge della cerniera
        o = (k - 6) * 54 + r.uniform(-24, 24); h = 8 + 125 * r.uniform(0, 1) ** 2.2 * (1 - abs(k - 6) / 11); w = r.uniform(26, 62); x, y = 6 * c - o * s + r.uniform(-14, 14), 6 * s + o * c + r.uniform(-14, 14)
        q = [[x, y, top - 70], [x + r.uniform(-7, 7), y + r.uniform(-7, 7), top + 20 + h * .5], [x + r.uniform(-16, 16), y + r.uniform(-16, 16), top + 40 + h]]; chips.append(q[0] + q[2] + [w]); lines.append("limb(%s, d: %s, blend: 5 mm)" % (pts(q), ds([w, w * .6, 7])))
    lines.append(under(-130))
    marks["oak_stump"] = {"turn": turn, "top": top, "roots": np.round(roots, 1).tolist(), "chips": np.round(chips, 1).tolist()}
    part("oak_stump", "Ceppo di quercia", "Il fusto con le radici, i solchi della corteccia, la tacca e il taglio dietro, la cerniera strappata.", lines, 40, 8, "#5b4a3a", '"Oak" (density: 700 kg/m3)', '"felling"', oak_stump=(0, 0, 512, 288), oak_cut=(0, 288, 224, 224), oak_chip=(224, 288, 64, 64))
    return [("oak_stump", (0, 0, 0))]


def anvil():
    r = np.random.default_rng(4); H = 520                 # il ceppo: tondo, scortecciato, un po' storto
    lines = ["limb([[0, 0, -40 mm], [-10 mm, 6 mm, 260 mm], [0, 0, 600 mm]], d: %s)" % ds([[640, 610, 620], [570, 560, 565], [560, 545, 555]]), "raise(ball([0, 0, 260 mm], d: [1100 mm, 1100 mm, 1100 mm]), by: 6 mm, rough: 140 mm)"]
    grooves = []
    for k in range(9):
        a = 2 * math.pi * k / 9 + r.uniform(-.25, .25); z = r.uniform(40, 330); go = r.uniform(120, 260); w = r.uniform(9, 17); q = [[288 * math.cos(a + .04 * math.sin(4 * t)), 288 * math.sin(a + .04 * math.sin(4 * t)), z + go * t] for t in np.linspace(0, 1, 5)]; grooves.append("limb(%s, d: %s)" % (pts(q), ds([w * .4, w, w * 1.2, w, w * .4])))
    lines += ["cut([%s], on_surface: 0, blend: 4 mm)" % ", ".join(grooves), "cut(%s, blend: 5 mm)" % plane([0, 0, H], 1.5, 40, 1400, 400, 5)]
    checks = ["limb(%s, d: %s)" % (pts([[40 * math.cos(a), 40 * math.sin(a), H], [150 * math.cos(a + .1), 150 * math.sin(a + .1), H], [262 * math.cos(a), 262 * math.sin(a), H]]), ds([5, 13, 20])) for a in (.5, 1.9, 3.0, 4.4, 5.6)]
    lines += ["cut([%s], blend: 3 mm)" % ", ".join(checks), under(-40)]
    part("anvil_log", "Ceppo dell'incudine", "Un tondo di quercia scortecciato, spaccato dal secco.", lines, 20, 6, "#7d6446", '"Oak" (density: 700 kg/m3)', '"sawing"', anvil_log=(0, 0, 320, 240), anvil_top=(320, 0, 192, 192))
    # due cerchi di ferro ribattuti: nel gioco non sono geometria, kit.py li cuoce sul ceppo ("over")
    ring = lambda z, R: "limb(%s, d: [[14 mm, 14 mm, 46 mm]], blend: 4 mm)" % pts([[R * math.cos(a), R * math.sin(a), z + 3 * math.sin(3 * a)] for a in np.linspace(0, 2 * math.pi, 25)])
    lines = [ring(446, 289), ring(120, 303)]
    part("anvil_bands", "Cerchi", "I due cerchi ribattuti attorno al ceppo.", lines, 3, 3.5, "#3a3d40", '"Wrought iron" (density: 7700 kg/m3)', '"forging"')
    pieces["anvil_log"]["over"] = ["anvil_bands"]
    # l'incudine: tavola consumata, corno, coda, vita stretta, piede
    z = H + 8
    lines = ["slab(rect(330 mm, 210 mm, corner: 26 mm), 70 mm, on: xy, round: 14 mm, at: [-8 mm, 0, %s])" % mm(z + 32), "slab(rect(250 mm, 150 mm, corner: 30 mm), 60 mm, on: xy, round: 20 mm, at: [-8 mm, 0, %s], blend: 34 mm)" % mm(z + 78),
        "slab(rect(176 mm, 112 mm, corner: 26 mm), 190 mm, on: xy, round: 14 mm, at: [-8 mm, 0, %s], blend: 40 mm)" % mm(z + 160), "slab(rect(300 mm, 128 mm, corner: 18 mm), 70 mm, on: xy, round: 16 mm, at: [-20 mm, 0, %s], blend: 42 mm)" % mm(z + 262),
        "slab(rect(430 mm, 142 mm, corner: 8 mm), 78 mm, on: xy, round: 7 mm, at: [-48 mm, 0, %s], blend: 10 mm)" % mm(z + 317),
        "limb(%s, d: %s, blend: 14 mm)" % (pts([[120, 0, z + 296], [250, 0, z + 306], [360, 0, z + 320], [440, 0, z + 331]]), ds([[116, 116, 100], [102, 102, 84], [66, 66, 52], [26, 26, 22]])),
        "raise(ball([0, 0, %s], d: [1200 mm, 700 mm, 800 mm]), by: 2.2 mm, rough: 42 mm)" % mm(z + 180),
        "raise(ball([40 mm, 0, %s], d: [260 mm, 220 mm, 60 mm]), by: -5 mm, blend: 40 mm)" % mm(z + 356),
        "cut(slab(rect(24 mm, 24 mm, corner: 3 mm), 120 mm, on: xy, at: [-226 mm, 0, %s]), blend: 2 mm)" % mm(z + 330)]
    lines.append("cut([%s], blend: 2.5 mm)" % ", ".join("ball(%s, d: %s)" % (pt([x, s * 73, z + 354]), mm(d)) for x, s, d in ((-190, -1, 24), (-96, -1, 17), (30, -1, 28), (110, 1, 22), (-150, 1, 26), (-30, 1, 16))))      # gli spigoli sbeccati
    staples = []
    for x, y in ((132, -118), (-150, -118), (132, 118), (-150, 118)):      # gli arpioni che la tengono al ceppo
        s = 1 if y > 0 else -1; staples.append([[x, y - s * 42, H + 58], [x, y + s * 2, H + 68], [x, y + s * 26, H + 36], [x, y + s * 28, H - 30]]); lines.append("limb(%s, d: [24 mm, 27 mm, 26 mm, 16 mm], blend: 6 mm)" % pts(staples[-1]))
    marks["anvil_iron"] = {"z": z, "staples": staples}; marks["anvil_log"] = {"height": H}
    part("anvil_iron", "Incudine", "Piede coi quattro arpioni, vita, tavola coi bordi sbeccati, il foro quadro e il corno.", lines, 12, 4, "#4b5054", '"Wrought iron" (density: 7700 kg/m3)', '"forging"', anvil_iron=(0, 240, 320, 272), anvil_face=(320, 192, 192, 68), anvil_horn=(320, 260, 192, 120))
    # le pinze, appese al cerchio davanti
    a = 4.21; o = np.array([math.cos(a), math.sin(a), 0]); t = np.array([-math.sin(a), math.cos(a), 0]); q = lambda side, up, out: (o * (296 + out) + t * side + np.array([0, 0, up])).tolist(); lines = []
    arms = [[q(-s * 36, 470, 22), q(-s * 26, 420, 18), q(0, 372, 16 + 5 * s), q(s * 26, 300, 14), q(s * 34, 190, 12), q(s * 30, 96, 14)] for s in (-1, 1)]; hook = [q(-44, 452, 8), q(-40, 462, 30), q(40, 462, 30), q(44, 452, 8)]
    lines = ["limb(%s, d: %s, blend: 3 mm)" % (pts(p), ds([15, 20, 24, 17, 15, 14])) for p in arms] + ["ball(%s, d: 34 mm, blend: 3 mm)" % pt(q(0, 372, 18)), "limb(%s, d: 13 mm, blend: 3 mm)" % pts(hook)]
    marks["anvil_tongs"] = {"arms": arms, "hook": hook, "pin": q(0, 372, 18), "out": o.tolist()}
    part("anvil_tongs", "Pinze da fabbro", "Le due branche incrociate sul perno, appese al cerchio.", lines, 2, 3, "#34373a", '"Wrought iron" (density: 7700 kg/m3)', '"forging"', anvil_tongs=(320, 380, 192, 64))
    return [(k, (0, 0, 0)) for k in ("anvil_log", "anvil_bands", "anvil_iron", "anvil_tongs")]


THINGS = {"oak_stump": (oak_stump, "Oak stump"), "anvil": (anvil, "Anvil on its block")}
if __name__ == "__main__":
    make, title = THINGS[WHAT]; items = make(); lines = []
    for k, at in items: lines += ['  use %s = part("%s.part")' % (k, k), "  frame %s_place = place(origin: %s, z: [0, 0, 1], x: [1, 0, 0])" % (k, pt(at)), "  joint %s_joint = fixed(%s_place, %s.seat, same_way: true)" % (k, k, k)]
    open(os.path.join(P, "main.asm.txt"), "w", encoding="utf-8", newline="\n").write('partdown 3\nassembly "%s" {\n%s\n}\n' % (title, "\n".join(lines)))
    M = lambda at: [[1, 0, 0, at[0] / 1000], [0, 1, 0, at[1] / 1000], [0, 0, 1, at[2] / 1000], [0, 0, 0, 1]]
    json.dump({"what": WHAT, "side": 512, "marks": marks, "pieces": pieces, "items": [{"piece": k, "matrix": M(at)} for k, at in items]}, open(os.path.join(OUT, "kit.json"), "w")); print("SINGLE", WHAT, list(pieces))
