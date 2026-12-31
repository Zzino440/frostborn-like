"""I corredi dei draugr pronti da mettere addosso: python3 tools/sculpt/draugr_guises.py draugr_kin <cartella>, dopo `build.py`.
Cuce i pezzi di ogni corredo (`GUISES`) in una mesh sola e a ogni vertice dà le ossa del corpo che ha sotto, lisciate perché la stoffa si
pieghi senza strappi; quello che è duro (`RIGID`) segue un osso solo. Scrive <cartella>/guises.json, già con gli assi di Godot, e mette le
texture in assets/: la mesh vera la fa `tools/godot/bake_guises.gd`, con lo stesso `Skin` del corpo (le ossa vanno per numero, nell'ordine
del .glb)."""
import json
import os
import shutil

import numpy as np
from scipy.sparse import coo_matrix, diags
from scipy.spatial import cKDTree

import draugr_kin as g

NEAR = 10                              # vertici del corpo da cui prende le ossa…
SOFTEN = 4                             # …e quante volte le media coi vicini


def follow(v, t, body, weights):
    far, near = cKDTree(body).query(v, k=NEAR)
    share = 1 / np.maximum(far, .01) ** 2
    w = (weights[near] * (share / share.sum(1, keepdims=True))[:, :, None]).sum(1)
    _, same = np.unique(np.round(v, 4), axis=0, return_inverse=True)       # lungo un taglio delle UV i vertici sono doppi: devono restare insieme
    same = same.reshape(-1)
    n = same.max() + 1
    points = coo_matrix((np.ones(len(v)), (same, np.arange(len(v)))), (n, len(v))).tocsr()
    w = diags(1 / np.asarray(points.sum(1)).ravel()) @ points @ w
    e = same[np.concatenate([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]])]
    e = np.concatenate([e, e[:, ::-1]])
    link = (coo_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), (n, n)).tocsr() > 0).astype(float)
    link = diags(1 / np.maximum(np.asarray(link.sum(1)).ravel(), 1)) @ link
    for _ in range(SOFTEN):
        w = .5 * w + .5 * (link @ w)
    return w[same]


def main():
    d, m = g.read_body(), np.load(g.WORK + "/mesh.npz")
    bones = [str(n) for n in d["names"]]
    out = {}
    for guise, parts in g.GUISES.items():
        one = {k: [] for k in ("v", "n", "uv", "t", "bones", "weights")}
        base = 0
        for name in parts:
            v, n, uv, t = (m[f"{name}/{k}"] for k in ("v", "n", "uv", "t"))
            if name in g.RIGID:
                w = np.zeros((len(v), len(bones)))
                w[:, bones.index(g.RIGID[name])] = 1
            else:
                w = follow(v, t, d["v"] * g.SCALE, d["w"])
            top = np.argsort(-w, axis=1)[:, :4]
            share = np.take_along_axis(w, top, 1)
            one["v"].append(np.stack([v[:, 0], v[:, 2], -v[:, 1]], 1))
            one["n"].append(np.stack([n[:, 0], n[:, 2], -n[:, 1]], 1))
            one["uv"].append(uv)
            one["t"].append(t[:, ::-1] + base)                             # in Godot il davanti gira al contrario
            one["bones"].append(top)
            one["weights"].append(share / share.sum(1, keepdims=True))
            base += len(v)
        out[guise] = {k: np.round(np.concatenate(a).astype(float), 5).ravel().tolist() for k, a in one.items()}
        print(guise, "%d vertici, %d triangoli" % (base, len(out[guise]["t"]) // 3))
    out["bones"] = len(bones)
    json.dump(out, open(g.WORK + "/guises.json", "w"))
    for made, name in (("color", "albedo"), ("normal", "normal"), ("orm", "orm")):
        shutil.copy(f"{g.WORK}/guise_{made}.png", os.path.join(os.path.dirname(g.GLB), f"creature_draugr_guise_{name}_v01.png"))


if __name__ == "__main__":
    main()
