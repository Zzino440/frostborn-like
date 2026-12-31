"""Il vecchio pino caduto, luogo memorabile del Bosco di pini: un pino enorme sradicato, coi pezzi dei tronchi a terra (logs.py) e una texture sua.
  python tools/trees/giant.py <cartella> [--shapes] [--game]
--shapes = solo la forma; --game = la mette in assets/environment/landmarks/old_pine (scena: game/world/zones/pine_forest/fallen_giant.tscn)."""
import math, shutil, sys
from pathlib import Path
import kit, logs, pine, snag
import numpy as np
from kit import UP, unit

# una striscia per il fusto, una per radici e rami; sotto, la zolla larga quattro metri
logs.SIZE = (1024, 1280); logs.ROWS = [(.305, .600), (.605, .700)]; logs.EARTH = (.0, .72, .705, .957); logs.LITTER = (.86, .83)
L, R0, R1, X0 = 8.1, .72, .47, -3.5               # lungo, raggio in basso e in alto, dove comincia
BIG = 1.7                                         # le scaglie di un pino vecchio sono piu' grandi: la pelle si dipinge in piccolo e si stira

def sheet():
    def bark(k):
        """grigia in basso, arancio in alto; `warp` e' in radianti: su un fusto cosi' grosso le scaglie si arriccerebbero"""
        z, coat = k.z, k.coat; k.z = np.repeat(k.ln[:, None], k.W, 1); k.coat = lambda cell, warp, up: coat(cell, warp * .38, up); out = pine.bark(5.2 / BIG, 7.6 / BIG)(k); k.z, k.coat = z, coat; return out
    k = logs.Strip(L / BIG, .60 / BIG, 1, W=768, H=2048); gone = np.interp(k.ln * BIG, [0, 1.5, 4.5, L], [.10, .24, .40, .66])[:, None]; green = np.interp(k.ln * BIG, [0, 3.5, L], [.66, .56, .30])[:, None]
    return logs.sheet([logs.skin(k, gone, green, bark, litter=0), logs.skin(logs.Strip(4.8, .11, 2, H=2048), .60, .10, pine.bark(-2, -1))], snag.silver(logs.Strip(.60, .19, 9, W=2048, H=768, full=True))[0],
        soil=("2a231d", "54483a", "6f6a60"), grass=("26291a", "55543a", "46382a"))

class Giant(logs.Log):
    long = 4.8; rows = (0, .18, .35, .51, .66, .79, .90, 1.0); knees = 6; girths = (.25, 1.30, 1.05, .70)
    def blade(s, o, up, e, w, th, h, tilt, light=1.0, warm=.35): super().blade(o, up, e, w * 2.4, th * 2.4, h, tilt, light, warm)
    def arm(s, o, d, l, rad, rise, twigs):
        """ramo grosso di pino vecchio: storto, cambia verso a ogni nodo, in cima e' spezzato; dai nodi escono i rami secchi"""
        r = s.r; side = unit(np.cross(UP, d)); n = 2 if l < .7 else 5; y = d; pts, go = [o - d * rad * .7, o + d * rad * .30, o + d * rad * 1.7], [d] * 3
        for i in range(n): y = unit(y + side * r.normal(0, .26) + UP * (rise * (i + 1) / n + r.normal(0, .14))); pts.append(pts[-1] + y * l / n * r.uniform(.8, 1.2)); go.append(y)
        w = [rad * 2.0, rad * 1.45, rad * 1.04] + [rad * (1 - .62 * (i + 1) / n) for i in range(n)]; s.limb(pts, w, 9, 1, [.40, .52, .82] + [1] * n, r.uniform(0, .3), [.3] * (n + 3)); b = len(s.wood.c); s.snap(s.wood.p[-10:][::-1], y, rad * r.uniform(1.6, 3.0), r.uniform(0, 6.28), 6, .0)
        for q in s.wood.c[b:]: q[0] *= .62         # una rottura di anni fa: scura
        for i in range(twigs):
            j = 3 + (i * 2 + int(r.integers(2))) % max(n - 1, 1); t = r.uniform(0, .9); q = pts[j] + (pts[min(j + 1, n + 2)] - pts[j]) * t; e = unit(go[j] * .7 + unit(np.cross(go[j], UP)) * (1 if i % 2 else -1) * r.uniform(.5, 1.1) + UP * r.uniform(-.3, .5)); m = l * r.uniform(.22, .46)
            s.bough(q + e * w[j] * .6, e, m, .012 + .016 * m, .10, .22, .12, int(3 + 5 * m), broken=r.random() < .4)

def shape():
    r = np.random.default_rng(12); T = Giant(r); rad = lambda t: R0 + (R1 - R0) * t ** .9 + .20 * math.exp(-t * L / .60); up = lambda t: rad(t) * .90 + .02 + .16 * max(1 - 1.6 * t, 0)
    axis = lambda t: np.array([X0 + t * L, .22 * math.sin(2.8 * t + .4) - .22 * math.sin(.4), up(t)]); around = lambda t, a: (lambda e: unit(UP * math.cos(a) + e * math.sin(a)))(unit(np.cross(UP, axis(min(t + .02, 1)) - axis(max(t - .02, 0)))))
    ARMS = [(.27, .55, .30, .09, 0, 0), (.38, .35, .42, .11, 0, 0), (.50, -.45, 1.15, .11, .25, 2), (.60, .80, 2.70, .13, .30, 6), (.70, -1.25, 1.90, .11, -.10, 5), (.78, 1.45, 2.30, .11, -.05, 5), (.87, .10, 1.50, .09, .35, 4)]      # dove, angolo dal dorso (+ = dietro), lungo, raggio, quanto risale, rametti
    first, last = T.stem(axis, rad, L, 0, 26, n=24, flat=.95, knots=[(t, math.pi - a, .16) for t, a, *_ in ARMS], jag=(.05, .26), lump=.016); T.ends(first, last, axis, (0, 1.05), 26, .30)
    c = axis(0) + [-.05, 0, .02]; T.plate(c, unit(np.array([-1.0, 0, .10])), 1.45, 12, 0, lambda q: (axis(.21) + q * rad(.21) * .84, axis(.07) + q * rad(.07) * .80), turf="grass", m=48, veins=14, hairs=34)
    for t, a, l, w, rise, twigs in ARMS: d = around(t, a); T.arm(axis(t) + d * rad(t) * .86, unit(d + [.42 if l > .6 else .15, 0, 0]), l, w, rise, twigs)
    for t, a, w in ((.264, -1.55, .10), (.276, -1.32, .125), (.290, -1.62, .085), (.300, -1.20, .07), (.395, -1.48, .115), (.407, -1.24, .08), (.604, -1.50, .10)): d = around(t, a); T.shelf(axis(t) + d * rad(t) * .97, d, w, 12)
    loop = logs.stadium(L * .97, R0 * .84, R1 * .86); T.heap(lambda q: (lambda p, o: (p + [X0 + L / 2, axis(p[0] / L + .5)[1]], o))(*loop(q)), .10, 51, .17, .30)
    T.heap(lambda q: (lambda a: (np.array([c[0] + .42 * math.cos(a), 1.36 * math.sin(a)]), unit(np.array([math.cos(a) * 1.4, math.sin(a) * .5]))))(2 * math.pi * q), .26, 52, .42, .62)
    P = np.array(T.wood.p); print(f"VECCHIO PINO tris {len(T.wood.f)}, da {P.min(0).round(2)} a {P.max(0).round(2)}"); return T

if __name__ == "__main__":
    D = Path(sys.argv[1]); kit.glb(D / "landmark_old_pine_model_v02.glb", [("legno", shape().wood)], "OldPine")
    if "--shapes" not in sys.argv: sheet().save(D / "landmark_old_pine_wood_v02.png")
    if "--game" in sys.argv:
        import into_game as g
        there = g.ROOT / "assets/environment/landmarks/old_pine"; base = "res://assets/environment/landmarks/old_pine/landmark_old_pine_wood"; touched = [there / n for n in ("landmark_old_pine_model_v02.glb", "landmark_old_pine_wood_v02.png")]
        for f in touched:
            shutil.copyfile(D / f.name, f); i = Path(str(f) + ".import")
            if not i.exists(): i.write_text(g.imports(f.stem, f.suffix[1:], base + "_material.tres", None), encoding="utf-8", newline="\n")
        cut = "assets/environment/trees/scots/tree_scots_cut_v01.png"; text = g.material("landmark_old_pine_wood", {**g.WOOD, "cut": "CUT", "height": 5, "bend": 0}, base.rsplit("/", 1)[0], "v02").replace(base.rsplit("/", 1)[0] + "/CUT_v02.png", "res://" + cut)
        (there / "landmark_old_pine_wood_material.tres").write_text(text, encoding="utf-8", newline="\n"); g.bring("old_pine", there, touched, [cut, "assets/environment/ground/" + g.GROUND[2][0]], "*_v01.*")
