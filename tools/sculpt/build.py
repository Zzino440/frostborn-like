"""Dalle forme di una figura (gatekeeper.py, …) a mesh leggera e texture: `python tools/sculpt/build.py <figura> <cartella di lavoro> [lato texture]` (~2 min).
Scrive in <cartella> `mesh.npz` (vertici, UV, normali, pezzo) e `<atlante>_{color,normal,orm}.png`; il .glb lo fa `rig.py` (Blender).
Niente cottura: ogni punto della texture chiede alla forma fine dov'è la superficie, com'è girata, quanto è incassata e di cosa è fatta."""
import importlib
import json
import sys
import time
from multiprocessing import Pool

import numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt

import paint
from sdf import F, flip, mesh, slits, slope

g = importlib.import_module(sys.argv[1] if len(sys.argv) > 1 else "gatekeeper")      # la figura (anche per look.py: è sempre il primo argomento)
PAINT = {**{k: f for k, f in vars(paint).items() if callable(f)}, **g.PAINT}


# --- pezzi ---------------------------------------------------------------------------------------------------------------------------------

def detail(x):
    """0 = forma grossa, 1 = anche il rilievo fine: nella figura e nella base da cui prende gli attrezzi (`ALSO`, es. gown.py)."""
    for m in (g, *getattr(g, "ALSO", ())):
        m.D = x


def of(*shapes):
    return lambda p: np.minimum.reduce([s(p) for s in shapes])


def make(name):
    shapes, low, high, step, tris, atlas = g.PARTS[name]
    detail(0.0)
    f = of(*[s for s, _ in shapes])
    ready = getattr(g, "MADE", {}).get(name)                             # un pezzo già fatto a triangoli (staves.stick): vertici e facce
    v, t = ready if ready else mesh(f, low, high, step, tris, getattr(g, "UNSEEN", {}).get(name))
    for i in slits(v, t) if name in getattr(g, "UNSEEN", {}) else ():
        print("  ! %s: buco o fessura a (%.2f %.2f %.2f)" % (name, *v[i]), flush=True)
    if name in getattr(g, "HALVED", ()):                                 # metà che si specchia: il taglio resta sul piano di mezzo
        v[np.abs(v[:, 0]) < .003, 0] = 0
    whole = getattr(g, "WHOLE", {}).get(name, f)                         # un pezzo tagliato da uno più lungo: le normali vengono dalla forma intera, o il taglio schiarisce
    n = slope(whole, v, .004 if name in g.THIN else .006).astype(F)
    if name in getattr(g, "HALVED", ()):
        n[v[:, 0] == 0, 0] = 0
        n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
    return name, atlas, v, t, n


def around_it(name):
    """La forma grossa di tutto quello che gli fa ombra (braccia e gambe sono due)."""
    fs = []
    for other in g.NEAR.get(name, [name]):
        f = of(*[s for s, _ in g.PARTS[other][0]])
        fs.append(f)
        if other in g.MIRRORED:
            fs.append(lambda p, f=f: f(flip(p)))
    return of(*fs)


def dress(job):
    """Colore, normale e ORM di un gruppo di punti (posizione e normale sulla mesh leggera)."""
    name, p, n = job
    shapes = g.PARTS[name][0]
    fine = of(*[s for s, _ in shapes])
    detail(1.0)
    q = p.copy()
    for _ in range(4):
        q = q - np.clip(fine(q), -.012, .012)[:, None] * n * .9
    q = p + np.clip(((q - p) * n).sum(1), -.03, .03)[:, None] * n
    e = .0009 if name in g.FINE else .0012
    normal = slope(fine, q, e)
    facing = (normal * n).sum(1, keepdims=True)                                                 # in fondo a una piega la forma fine guarda di lato: si raddrizza quel tanto che basta (di netto, restavano puntini piatti)
    least = .8 if name in getattr(g, "SHEETS", ()) else .06
    lean = least / np.sqrt(1 - least ** 2) * np.sqrt(np.maximum(1 - facing ** 2, 0)) - facing
    normal = np.where(facing < -.3, n, normal + n * np.maximum(lean, 0))
    normal = normal / np.maximum(np.linalg.norm(normal, axis=1, keepdims=True), 1e-9)
    h = .006
    edge = np.clip((h + fine(q - normal * h)) / h, 0, 1)
    deep = np.clip((h - fine(q + normal * h)) / h, 0, 1)
    deep = np.maximum(deep, .8 * np.clip((.016 - fine(q + normal * .016)) / .016, 0, 1))
    detail(0.0)
    shade = around_it(name)
    ao = np.zeros(len(q), F)
    for far, weight in ((.03, .3), (.07, .3), (.15, .25), (.28, .15)):
        ao += weight * np.clip((far - shade(q + n * far)) / far, 0, 1)
    detail(1.0)
    what = np.argmin(np.stack([s(q) for s, _ in shapes]), axis=0)
    color, rough, metal, glow = np.zeros((len(q), 3), F), np.ones(len(q), F), np.zeros(len(q), F), np.zeros(len(q), F)
    for i, (_, stuff) in enumerate(shapes):
        k = what == i
        if k.any():
            color[k], rough[k], metal[k], glow[k] = PAINT[stuff](q[k], edge[k], deep[k], normal[k, 2])
    if hasattr(g, "lights"):
        glow = np.maximum(glow, g.lights(name, q, n))
    more = [np.maximum(glow, f(name, q, n) * (.4 + .6 * (1 - deep))) for _, f in getattr(g, "EXTRA", {}).values()]
    ao = np.clip(1 - 1.25 * ao, getattr(g, "SHADE", .12), 1) * (1 - .45 * deep)              # SHADE: il fondo delle pieghe non scende sotto (stoffe chiare: 0,12 è nero)
    dark = (.42 + .58 * ao)[:, None]                                                            # un po' d'ombra anche nel colore: dall'alto si legge
    more += [np.clip(f(name, q, color, edge, deep) * dark, 0, 1) for _, f in getattr(g, "SKINS", {}).values()]
    return np.clip(color * dark, 0, 1), normal, np.clip(ao, 0, 1), rough, metal, glow, more


def straight(v, tris):
    """Normali di una lamina sottile (`SHEETS`: penna, nastro), un lato per volta: dritte fino all'orlo. Quelle della forma lì guardano di lato, e l'orlo prende il sole anche in ombra."""
    n = np.zeros_like(v)
    a, b, c = v[tris[:, 0]], v[tris[:, 1]], v[tris[:, 2]]
    for i in range(3):
        np.add.at(n, tris[:, i], np.cross(b - a, c - a))
    return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)


def raster(uv, tris, size):
    """Per ogni punto della texture: triangolo e coordinate baricentriche."""
    face = np.full((size, size), -1, np.int32)
    bary = np.zeros((size, size, 3), F)
    px = uv * size - .5
    for i, t in enumerate(tris):
        a, b, c = px[t]
        lo = np.maximum(np.floor(np.minimum(np.minimum(a, b), c)).astype(int) - 1, 0)
        hi = np.minimum(np.ceil(np.maximum(np.maximum(a, b), c)).astype(int) + 2, size)
        if (hi <= lo).any():
            continue
        x, y = np.meshgrid(np.arange(lo[0], hi[0]), np.arange(lo[1], hi[1]))
        area = (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
        if abs(area) < 1e-9:
            continue
        w1 = ((x - a[0]) * (c[1] - a[1]) - (y - a[1]) * (c[0] - a[0])) / area
        w2 = ((b[0] - a[0]) * (y - a[1]) - (b[1] - a[1]) * (x - a[0])) / area
        w0 = 1 - w1 - w2
        k = (w0 >= -.02) & (w1 >= -.02) & (w2 >= -.02)
        face[y[k], x[k]] = i
        bary[y[k], x[k]] = np.stack([w0[k], w1[k], w2[k]], 1)
    return face, bary


def raster_view(px, near, tris, depth):
    """Come `raster`, ma visto da una macchina fotografica (look.py): vince chi è più vicino. Aggiorna `depth`."""
    size = len(depth)
    face, bary = np.full((size, size), -1, np.int32), np.zeros((size, size, 3), F)
    a, b, c = px[tris[:, 0]], px[tris[:, 1]], px[tris[:, 2]]
    area = (b[:, 0] - a[:, 0]) * (c[:, 1] - a[:, 1]) - (b[:, 1] - a[:, 1]) * (c[:, 0] - a[:, 0])
    lo = np.clip(np.ceil(np.minimum(np.minimum(a, b), c) - .5), 0, size).astype(int)
    hi = np.clip(np.floor(np.maximum(np.maximum(a, b), c) - .5) + 1, 0, size).astype(int)
    for i in np.nonzero((area < -1e-9) & (hi > lo).all(1))[0]:
        x, y = np.arange(lo[i, 0], hi[i, 0]) + .5, (np.arange(lo[i, 1], hi[i, 1]) + .5)[:, None]
        w1 = ((x - a[i, 0]) * (c[i, 1] - a[i, 1]) - (y - a[i, 1]) * (c[i, 0] - a[i, 0])) / area[i]
        w2 = ((b[i, 0] - a[i, 0]) * (y - a[i, 1]) - (b[i, 1] - a[i, 1]) * (x - a[i, 0])) / area[i]
        w0 = 1 - w1 - w2
        z = w0 * near[tris[i, 0]] + w1 * near[tris[i, 1]] + w2 * near[tris[i, 2]]
        box = np.s_[lo[i, 1]:hi[i, 1], lo[i, 0]:hi[i, 0]]
        k = (w0 >= 0) & (w1 >= 0) & (w2 >= 0) & (z > depth[box])
        if k.any():
            depth[box][k], face[box][k] = z[k], i
            bary[box][k] = np.stack([w0[k], w1[k], w2[k]], 1)
    return face, bary


def tangents(v, n, uv, tris):
    e1, e2 = v[tris[:, 1]] - v[tris[:, 0]], v[tris[:, 2]] - v[tris[:, 0]]
    d1, d2 = uv[tris[:, 1]] - uv[tris[:, 0]], uv[tris[:, 2]] - uv[tris[:, 0]]
    det = d1[:, 0] * d2[:, 1] - d2[:, 0] * d1[:, 1]
    sign = np.sign(np.where(det == 0, 1, det))
    along = (e1 * d2[:, 1:2] - e2 * d1[:, 1:2]) * sign[:, None]
    along /= np.maximum(np.linalg.norm(along, axis=1, keepdims=True), 1e-12)
    t = np.zeros_like(v)
    s = np.zeros(len(v))
    for i in range(3):
        a, b, c = v[tris[:, i]], v[tris[:, (i + 1) % 3]], v[tris[:, (i + 2) % 3]]
        x, y = b - a, c - a
        angle = np.arccos(np.clip((x * y).sum(1) / np.maximum(np.linalg.norm(x, axis=1) * np.linalg.norm(y, axis=1), 1e-12), -1, 1))
        np.add.at(t, tris[:, i], along * angle[:, None])
        np.add.at(s, tris[:, i], sign)
    t = t - n * (t * n).sum(1, keepdims=True)
    t /= np.maximum(np.linalg.norm(t, axis=1, keepdims=True), 1e-9)
    return t.astype(F), np.where(s >= 0, 1.0, -1.0).astype(F)


def main():
    import xatlas
    work, size = sys.argv[2], int(sys.argv[3]) if len(sys.argv) > 3 else 1024
    start = time.time()
    save = {}
    skins = getattr(g, "SKINS", {})
    also = {**getattr(g, "EXTRA", {}), **skins}                       # mappe della luce e colori in più
    with Pool(4) as pool:
        made = pool.map(make, list(g.PARTS), chunksize=1)
        for atlas_name, side in ((a, int(size * k)) for a, k in g.ATLASES.items()):
            parts = [m for m in made if m[1] == atlas_name]
            atlas = xatlas.Atlas()
            for name, _, v, t, n in parts:
                scale = g.DENSITY.get(name, 1.0)
                atlas.add_mesh(v * scale, t.astype(np.uint32), n)
            chart, pack = xatlas.ChartOptions(), xatlas.PackOptions()
            chart.max_cost, chart.normal_deviation_weight, chart.max_iterations = 6.0, 1.2, 4
            pack.resolution, pack.padding, pack.bilinear = side, 3, True
            atlas.generate(chart, pack)
            fit = max(atlas.width, atlas.height)
            pieces, base = [], 0
            for i, (name, _, v, t, n) in enumerate(parts):
                back, tri, uv = atlas[i]
                uv = uv * np.array([atlas.width, atlas.height]) / fit
                n, side_n = n[back], straight(v[back], tri)
                if name in getattr(g, "SHEETS", ()):
                    n = side_n
                elif name in getattr(g, "UNSEEN", {}):                   # stoffe: sull'orlo la normale della forma guarda di lato e in gioco lì restava una macchia nera; vince la faccia grande
                    n = np.where((n * side_n).sum(1, keepdims=True) < .80, side_n, n)
                pieces.append((name, v[back], n, uv.astype(F), tri.astype(np.int32)))
                base += len(tri)
            color = np.zeros((side, side, 3), F)
            normal = np.zeros((side, side, 3), F)
            orm = np.zeros((side, side, 3), F)
            glow = np.zeros((side, side), F)
            extra = {k: np.zeros((side, side, 3) if k in skins else (side, side), F) for k, (a, _) in also.items() if a == atlas_name}
            done = np.zeros((side, side), bool)
            jobs, spots = [], []
            for name, v, n, uv, tri in pieces:
                face, bary = raster(uv, tri, side)
                y, x = np.nonzero(face >= 0)
                t, b = tri[face[y, x]], bary[y, x][:, :, None]
                tan, sign = tangents(v, n, uv, tri)
                p = (v[t] * b).sum(1)
                nn = (n[t] * b).sum(1)
                nn /= np.maximum(np.linalg.norm(nn, axis=1, keepdims=True), 1e-9)
                tt = (tan[t] * b).sum(1)
                for part in np.array_split(np.arange(len(p)), max(1, len(p) // 60000)):
                    jobs.append((name, p[part].astype(F), nn[part].astype(F)))
                    spots.append((y[part], x[part], (n[t[part]] * b[part]).sum(1), tt[part], sign[t[part, 0]]))
                save[f"{name}/v"], save[f"{name}/n"], save[f"{name}/uv"], save[f"{name}/t"], save[f"{name}/atlas"] = v, n, uv, tri, atlas_name
                save[f"{name}/twin"] = name in g.MIRRORED                       # va aggiunto anche il gemello specchiato
            for (y, x, nn, tt, sign), (c, nor, ao, rough, metal, lit, more) in zip(spots, pool.map(dress, jobs, chunksize=1)):
                for k, m in zip(also, more):
                    if k in extra:
                        extra[k][y, x] = m
                bit = np.cross(nn, tt) * sign[:, None]
                # V va in giù nel glTF: la bitangente dei rilievi (Y+) è quella opposta
                local = np.stack([(nor * tt).sum(1), -(nor * bit).sum(1), (nor * nn).sum(1)], 1)
                local /= np.maximum(np.linalg.norm(local, axis=1, keepdims=True), 1e-9)
                color[y, x], normal[y, x], orm[y, x], glow[y, x], done[y, x] = c, local, np.stack([ao, rough, metal], 1), lit, True
            near = distance_transform_edt(~done, return_distances=False, return_indices=True)
            color, normal, orm, glow = (m[near[0], near[1]] for m in (color, normal, orm, glow))
            out = f"{work}/{atlas_name}"
            Image.fromarray((color * 255 + .5).astype(np.uint8)).save(out + "_color.png")
            Image.fromarray(((normal * .5 + .5) * 255 + .5).astype(np.uint8)).save(out + "_normal.png")
            Image.fromarray((np.clip(orm, 0, 1) * 255 + .5).astype(np.uint8)).save(out + "_orm.png")
            Image.fromarray((glow * 255 + .5).astype(np.uint8)).save(out + "_glow.png")
            for k, m in extra.items():
                Image.fromarray((m[near[0], near[1]] * 255 + .5).astype(np.uint8)).save(f"{out}_{k}.png")
            print(atlas_name, "tris", base, "pieno %.0f%%" % (done.mean() * 100), "%.0f s" % (time.time() - start), flush=True)
    np.savez(work + "/mesh.npz", **save)
    if hasattr(g, "furs"):                                                    # i bordi di pelo dei vestiti: le frange le fa tools/wear_3dbuilds/fur_cards.py
        json.dump(g.furs(), open(work + "/low.json", "w"))
    print("PEZZI", {n: len(t) for n, _, _, t, _ in made})


if __name__ == "__main__":
    main()
