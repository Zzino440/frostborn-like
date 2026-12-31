"""Ceppo segato: un pezzo del piede dell'abete coi due tagli piani, corteccia caduta qua e là sull'orlo. È il ceppo da spaccare, lo sgabello
e i sedili della gente (game/world/tree_fir/tree_fir_block.tscn, scalato da chi lo usa). Corteccia e legno sono quelli dell'abete.
  python tools/trees/block.py <cartella>  ·  python tools/trees/into_game.py <cartella> block"""
import math, sys
from pathlib import Path
import numpy as np
import cut, kit
from trunk import unit
R, TOP, N, WOOD = .214, .686, 24, .950                                             # raggio, altezza, lati, raggio del legno sotto la corteccia (in R)
GONE = {4: .03, 5: .09, 6: .125, 7: .115, 8: .04, 16: .02, 17: .06, 18: .035}      # lato -> quanta corteccia manca dall'orlo
GAME = {"fir": dict(folder="fir", node="TreeFir", wood_of={"": "tree_fir_wood"}, needs=["assets/environment/ground/forest_floor/ground_forest_floor_base_albedo_height_v02.png"], materials={}, scenes={})}

def side(a, z):
    """raggio: tondo appena storto, e in fondo le costole da cui partivano le radici"""
    ribs = .5 + .5 * math.sin(5 * a + .7 * math.sin(2 * a)); return R * (1 + .030 * math.sin(2 * a + .6) + .022 * math.sin(3 * a + 2.1)) * (1 + .42 * math.exp(-z / .15) * (.30 + .70 * ribs))

def block():
    A = [2 * math.pi * i / N for i in range(N + 1)]; edge = [TOP - .004 - GONE.get(i % N, 0) for i in range(N + 1)]; P, UV, C = [], [], []; rows = (0, .06, .15, .30, .55, 1); w = N + 1
    for t in rows:
        for i, a in enumerate(A): z = edge[i] * t; r = side(a % (2 * math.pi), z); P.append([r * math.cos(a), r * math.sin(a), z]); UV.append((i / N, .32 - z * .42)); C.append([np.interp(z, [0, .10, .40], [.62, .82, .98]), 0, 0, 1])
    F = [t for k in range(len(rows) - 1) for i in range(N) for t in ([k * w + i, k * w + i + 1, (k + 1) * w + i + 1], [k * w + i, (k + 1) * w + i + 1, (k + 1) * w + i])]; P = np.array(P); n = np.zeros_like(P); T = P[np.array(F)]
    for f, q in zip(F, np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0])): n[f] += q
    for k in range(len(rows)): n[k * w] = n[k * w + N] = n[k * w] + n[k * w + N]
    m = kit.Mesh(); m.add(P, unit(n), UV, [(0, 0)] * len(P), C, F); part = cut.Part(); bark = P[-w:]; o = [unit(np.array([math.cos(a), math.sin(a), 0])) for a in A]; r = np.random.default_rng(3)
    wood = [np.array([q[0] * WOOD, q[1] * WOOD, TOP]) for q in bark]; low = [np.array([*q[:2], b[2] + .001]) for q, b in zip(wood, bark)]
    part.add([*bark, *low], [(.010, .010)] * (2 * w), 3, [1.0] * w + [.7] * w, cut.strip(range(w), range(w, 2 * w)), n=[unit(d + [0, 0, 1]) for d in o] + [np.array([0, 0, 1.0])] * w)      # lo spessore della corteccia
    part.add([*low, *wood], [(i * .037, .985 - (TOP - q[2]) * 1.6) for i, q in enumerate(low)] + [(i * .037, .985) for i in range(w)], 3, [.62] * w + [.95] * w, cut.strip(range(w), range(w, 2 * w)), n=o * 2)      # dove manca si vede il legno, con la vena in piedi
    top = wood[:-1]; mid = [q * [.5, .5, 1] + [0, 0, r.uniform(-.004, .002)] for q in top]; pts = top + mid + [np.array([.004, -.003, TOP - .003])]
    part.add(pts, [(.25 + q[0] / R * .226, .25 + q[1] / R * .226) for q in pts], 3, [.93] * N + [1.0] * (N + 1), [t for i in range(N) for t in ([i, (i + 1) % N, N + (i + 1) % N], [i, N + (i + 1) % N, N + i], [N + i, N + (i + 1) % N, 2 * N])], n=[unit(d * .35 + [0, 0, 1]) for d in o[:-1]] + [np.array([0, 0, 1.0])] * (N + 1))
    m.add(part.p, part.n, part.uv, [(k, q) for k, q in zip(part.kind, part.soil)], [[l, 0, 0, 1] for l in part.light], part.f); return m

if __name__ == "__main__":
    out = Path(sys.argv[1]); out.mkdir(parents=True, exist_ok=True); m = block(); kit.glb(str(out / "tree_fir_block.glb"), [("legno", m)], "TreeFir"); print("CEPPO", len(m.f), "triangoli")
