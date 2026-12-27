"""Dalle forme (gatekeeper.py) a mesh leggera e texture: `python tools/sculpt/build.py <cartella di lavoro> [lato texture]` (~40 s).
Scrive in <cartella> `mesh.npz` (vertici, UV, normali, pezzo) e `<atlante>_{color,normal,orm}.png`; il .glb lo fa `rig.py` (Blender).
Niente cottura: ogni punto della texture chiede alla forma fine dov'è la superficie, com'è girata, quanto è incassata e di cosa è fatta."""
import sys
import time
from multiprocessing import Pool

import numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt

import gatekeeper as g
from sdf import F, V, cells, fbm, mesh, noise, slope, smooth

GROW_TINT = {"ice": "ice", "roots": "root"}


def mix(a, b, t):
    return a + (b - a) * np.asarray(t)[:, None]


def rgb(*c):
    return np.array(c, F) / 255.0


def flat(c, n):
    return np.tile(c, (n, 1)).astype(F)


# --- materiali: (colore sRGB 0–1, ruvidità, metallo, quanto arde). `edge` spigoli consumati, `deep` incavi, `up` quanto guarda in su --------

def rust(p, edge, deep, up, base, bright, much=.5):
    n = len(p)
    big, small = fbm(p, .09, 1), fbm(p, .018, 5)
    red = smooth(.62 - .3 * much, .78 - .2 * much, big * .6 + small * .4 + deep * .25)
    c = mix(flat(base, n), flat(rgb(46, 43, 42), n), small * .8)
    c = mix(c, mix(flat(rgb(104, 56, 30), n), flat(rgb(142, 82, 42), n), noise(p, .007, 3)), red * .85)
    c = mix(c, flat(rgb(38, 27, 22), n), np.clip(deep * 1.2, 0, .8))
    worn = np.clip(edge * 1.5 - .15, 0, 1) * smooth(.25, .6, noise(p, .02, 8) + .15)
    c = mix(c, flat(bright, n), worn * .85)
    return c, np.clip(.62 + .28 * red - .22 * worn, .3, 1), np.clip(.75 - .75 * red, 0, 1), 0


def iron(p, *a):
    return rust(p, *a, rgb(84, 80, 78), rgb(168, 160, 150), .55)


def splint(p, *a):
    return rust(p, *a, rgb(76, 70, 66), rgb(156, 146, 134), .62)


def steel(p, *a):
    return rust(p, *a, rgb(104, 100, 98), rgb(184, 178, 170), .4)


def bronze(p, edge, deep, up):
    n = len(p)
    c = mix(flat(rgb(116, 88, 46), n), flat(rgb(88, 62, 36), n), fbm(p, .03, 2))
    c = mix(c, flat(rgb(84, 122, 102), n), smooth(.5, .72, fbm(p, .035, 7) + deep * .35) * .8)      # verderame
    c = mix(c, flat(rgb(36, 28, 20), n), np.clip(deep * 1.1, 0, .75))
    worn = np.clip(edge * 1.6 - .1, 0, 1)
    return mix(c, flat(rgb(204, 168, 100), n), worn * .8), np.clip(.5 - .15 * worn + .3 * deep, .3, 1), np.full(n, .7), 0


def mail(p, edge, deep, up):
    n = len(p)
    c = mix(flat(rgb(96, 90, 86), n), flat(rgb(112, 66, 40), n), smooth(.42, .7, fbm(p, .07, 4)) * .8)
    c = mix(c, flat(rgb(24, 20, 19), n), np.clip(deep * 1.9, 0, .92))
    return mix(c, flat(rgb(160, 150, 138), n), np.clip(edge * .8 - .1, 0, .6)), np.full(n, .6), np.full(n, .55), 0


def hide_of(a, b, light, rough=.85):
    def paint(p, edge, deep, up):
        n = len(p)
        c = mix(flat(a, n), flat(b, n), fbm(p, .04, 3))
        c = c * (.86 + .28 * noise(p, .006, 9))[:, None]
        c = mix(c, c * .3, np.clip(deep * 1.1, 0, .85))
        return mix(c, flat(light, n), np.clip(edge * 1.1 - .15, 0, .6)), np.full(n, rough), np.zeros(n), 0
    return paint


leather = hide_of(rgb(74, 52, 36), rgb(52, 36, 26), rgb(130, 98, 66))
strap = hide_of(rgb(96, 62, 38), rgb(64, 42, 28), rgb(158, 116, 74), .75)
hide = hide_of(rgb(112, 86, 60), rgb(78, 58, 42), rgb(164, 134, 98))
wool = hide_of(rgb(78, 70, 62), rgb(58, 50, 46), rgb(112, 100, 88), .95)


def cloth(p, edge, deep, up):
    n = len(p)
    c = mix(flat(rgb(112, 44, 34), n), flat(rgb(78, 34, 30), n), fbm(p, .08, 3))
    c = mix(c, flat(rgb(120, 92, 66), n), smooth(.52, .75, fbm(p, .05, 9)) * .55)                   # stinta
    c = mix(c, flat(rgb(48, 34, 28), n), smooth(.62, .42, p[:, 2]) * .65)                           # terra in fondo
    weave = .9 + .2 * (np.sin(p[:, 2] * 1400) * np.sin(p[:, 0] * 1400) > 0)
    a = np.abs(np.abs(np.arctan2(p[:, 0], -p[:, 1])) % np.pi)
    a = np.minimum(a, np.pi - a)
    line = smooth(.008, .004, np.abs(np.abs(a - .31) * .28 - .0)) * (noise(p, .03, 2) > .3)          # bordo tessuto
    c = mix(c * weave[:, None], flat(rgb(168, 132, 74), n), line * .7)
    return mix(c, c * .35, np.clip(deep, 0, .8)), np.full(n, .95), np.zeros(n), 0


def fur(p, edge, deep, up):
    n = len(p)
    s = np.stack([p[:, 0], p[:, 1], p[:, 2] * .25], 1)
    strand = noise(s, .007, 5) * .6 + noise(s, .016, 2) * .4
    c = mix(flat(rgb(66, 54, 46), n), flat(rgb(146, 126, 104), n), smooth(.3, .8, strand))
    c = mix(c, flat(rgb(92, 70, 50), n), smooth(.45, .7, fbm(p, .09, 6)) * .6)
    return mix(c, flat(rgb(30, 24, 21), n), np.clip(deep * 1.3, 0, .85)), np.full(n, 1.0), np.zeros(n), 0


def beard(p, edge, deep, up):
    n = len(p)
    s = np.stack([p[:, 0] + .2 * np.abs(p[:, 0]), p[:, 1], p[:, 2] * .12], 1)
    c = mix(flat(rgb(118, 114, 106), n), flat(rgb(206, 202, 192), n), smooth(.3, .75, noise(s, .006, 7)))
    c = mix(c, flat(rgb(110, 90, 66), n), smooth(1.42, 1.28, p[:, 2]) * .45)
    return mix(c, flat(rgb(44, 40, 38), n), np.clip(deep * 1.4, 0, .85)), np.full(n, .95), np.zeros(n), 0


def skin(p, edge, deep, up):
    n = len(p)
    c = mix(flat(rgb(140, 146, 132), n), flat(rgb(104, 112, 106), n), fbm(p, .05, 3))
    c = mix(c, flat(rgb(96, 84, 92), n), smooth(.52, .72, fbm(p, .035, 11)) * .6)                   # livido
    c = mix(c, flat(rgb(62, 58, 60), n), smooth(.98, 1.09, p[:, 0]) * .75)                          # dita nere di gelo
    c = mix(c, flat(rgb(44, 40, 42), n), np.clip(deep * 1.3, 0, .85))
    socket = np.minimum(np.linalg.norm(p - V(.043, -.15, 1.688), axis=1), np.linalg.norm(p - V(-.043, -.15, 1.688), axis=1))
    c = mix(c, flat(rgb(16, 14, 16), n), smooth(.05, .036, socket))
    return mix(c, flat(rgb(186, 188, 170), n), np.clip(edge * .8 - .1, 0, .5)), np.full(n, .7), np.zeros(n), 0


def eye(p, edge, deep, up):
    n = len(p)
    return flat(rgb(30, 28, 28), n), np.full(n, .4), np.zeros(n), 1


def oak(p, edge, deep, up):
    n = len(p)
    s = np.stack([p[:, 0], p[:, 1], p[:, 2] * .05], 1)
    c = mix(flat(rgb(72, 49, 32), n), flat(rgb(110, 79, 51), n), smooth(.3, .7, fbm(s, .012, 31, 3)))
    c = mix(c, flat(rgb(88, 75, 61), n), smooth(.45, .75, fbm(p, .16, 5)) * .5)                    # ingrigita
    c = mix(c, flat(rgb(56, 38, 26), n), smooth(.55, .75, fbm(s, .03, 12)) * .6)
    c = mix(c, flat(rgb(26, 18, 14), n), np.clip(deep * 1.4, 0, .9))
    c = mix(c, flat(rgb(160, 126, 84), n), np.clip(edge * 1.2 - .1, 0, .65))
    return c, np.full(n, .88), np.zeros(n), 0


def ice(p, edge, deep, up):
    n = len(p)
    c = mix(flat(rgb(98, 148, 178), n), flat(rgb(188, 220, 234), n), fbm(p, .03, 2))
    c = mix(c, flat(rgb(232, 244, 250), n), np.clip(edge * 1.5, 0, .9))
    return mix(c, flat(rgb(52, 92, 124), n), np.clip(deep, 0, .7)), np.full(n, .22), np.zeros(n), 0


def root(p, edge, deep, up):
    n = len(p)
    c = mix(flat(rgb(84, 62, 42), n), flat(rgb(58, 42, 30), n), fbm(p, .02, 2))
    c = mix(c, mix(flat(rgb(74, 92, 38), n), flat(rgb(120, 134, 62), n), noise(p, .008, 4)), smooth(-.1, .5, up + 1.2 * (fbm(p, .04, 6) - .5)))
    return mix(c, flat(rgb(26, 20, 15), n), np.clip(deep * 1.2, 0, .85)), np.full(n, .95), np.zeros(n), 0


PAINT = {k: globals()[k] for k in ("iron", "splint", "steel", "bronze", "mail", "leather", "strap", "hide", "wool", "cloth", "fur", "beard", "skin", "eye", "oak", "ice", "root")}


# --- pezzi ---------------------------------------------------------------------------------------------------------------------------------

def shapes_of(name):
    if name in g.PARTS:
        shapes, low, high, step, tris, atlas = g.PARTS[name]
        return shapes, low, high, step, tris, atlas
    f, low, high, step, tris = g.GROWTH[name]
    return [(f, GROW_TINT[name.split("_")[0]])], low, high, step, tris, "growth"


def make(name):
    shapes, low, high, step, tris, atlas = shapes_of(name)
    g.D = 0.0
    f = g.of(*[s for s, _ in shapes])
    v, t = mesh(f, low, high, step, tris)
    return name, atlas, v, t, slope(f, v, .006 if not name.startswith(("door", "bar")) else .004).astype(F)


NEAR = {"torso": ["torso", "pelt", "skirt", "head"], "skirt": ["skirt", "torso", "leg"], "pelt": ["pelt", "torso", "head", "shoulder_r", "shoulder_l"], "head": ["head", "pelt", "torso"], "arm": ["arm", "shoulder_l"],
        "leg": ["leg", "skirt"], "shoulder_r": ["shoulder_r", "pelt", "arm"], "shoulder_l": ["shoulder_l", "pelt", "arm"], "bar": ["bar"]}


def around_it(name):
    """La forma grossa di tutto quello che gli fa ombra (braccia e gambe sono due)."""
    fs = []
    for other in [f"door_{i}" for i in range(6)] if name.startswith("door_") else NEAR.get(name, [name]):
        f = g.of(*[s for s, _ in shapes_of(other)[0]])
        fs.append(f)
        if other in ("arm", "leg"):
            fs.append(lambda p, f=f: f(g.flip(p)))
    return g.of(*fs)


def dress(job):
    """Colore, normale e ORM di un gruppo di punti (posizione e normale sulla mesh leggera)."""
    name, p, n = job
    shapes = shapes_of(name)[0]
    fine = g.of(*[s for s, _ in shapes])
    g.D = 1.0
    q = p.copy()
    for _ in range(4):
        q = q - np.clip(fine(q), -.012, .012)[:, None] * n * .9
    q = p + np.clip(((q - p) * n).sum(1), -.03, .03)[:, None] * n
    e = .0009 if name in ("head", "arm") else .0012
    normal = slope(fine, q, e)
    normal = np.where((normal * n).sum(1, keepdims=True) < .05, n, normal)
    h = .006
    edge = np.clip((h + fine(q - normal * h)) / h, 0, 1)
    deep = np.clip((h - fine(q + normal * h)) / h, 0, 1)
    deep = np.maximum(deep, .8 * np.clip((.016 - fine(q + normal * .016)) / .016, 0, 1))
    g.D = 0.0
    shade = around_it(name)
    ao = np.zeros(len(q), F)
    for far, weight in ((.03, .3), (.07, .3), (.15, .25), (.28, .15)):
        ao += weight * np.clip((far - shade(q + n * far)) / far, 0, 1)
    g.D = 1.0
    what = np.argmin(np.stack([s(q) for s, _ in shapes]), axis=0)
    color, rough, metal, glow = np.zeros((len(q), 3), F), np.ones(len(q), F), np.zeros(len(q), F), np.zeros(len(q), F)
    for i, (_, stuff) in enumerate(shapes):
        k = what == i
        if k.any():
            color[k], rough[k], metal[k], glow[k] = PAINT[stuff](q[k], edge[k], deep[k], normal[k, 2])
    if name.startswith("door_"):
        lit = smooth(.004, -.004, g.carve(q / g.DOOR_SIZE * V(1, 0, 1) + V(0, -.03, 0)))
        glow = np.maximum(glow, lit * (n[:, 1] < -.5))
    ao = np.clip(1 - 1.25 * ao, .12, 1) * (1 - .45 * deep)
    dark = .42 + .58 * ao                                                                       # un po' d'ombra anche nel colore: dall'alto si legge
    return np.clip(color * dark[:, None], 0, 1), normal, np.clip(ao, 0, 1), rough, metal, glow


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
    work, size = sys.argv[1], int(sys.argv[2]) if len(sys.argv) > 2 else 1024
    start = time.time()
    save = {}
    with Pool(4) as pool:
        made = pool.map(make, list(g.PARTS) + list(g.GROWTH), chunksize=1)
        for atlas_name, side in (("body", size), ("door", size), ("growth", size // 2)):
            parts = [m for m in made if m[1] == atlas_name]
            atlas = xatlas.Atlas()
            for name, _, v, t, n in parts:
                scale = {"head": 1.45, "arm": 1.05, "leg": .85, "skirt": .85}.get(name, 1.0)       # la testa vale più texture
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
                pieces.append((name, v[back], n[back], uv.astype(F), tri.astype(np.int32)))
                base += len(tri)
            color = np.zeros((side, side, 3), F)
            normal = np.zeros((side, side, 3), F)
            orm = np.zeros((side, side, 3), F)
            glow = np.zeros((side, side), F)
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
            for (y, x, nn, tt, sign), (c, nor, ao, rough, metal, lit) in zip(spots, pool.map(dress, jobs, chunksize=1)):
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
            print(atlas_name, "tris", base, "pieno %.0f%%" % (done.mean() * 100), "%.0f s" % (time.time() - start), flush=True)
    np.savez(work + "/mesh.npz", **save)
    print("PEZZI", {n: len(t) for n, _, _, t, _ in made})


if __name__ == "__main__":
    main()
