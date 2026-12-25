"""Dipinge gli oggetti di gen_single.py (ceppo della quercia, incudine) sulle mappe cotte da kit.py: tutto dalle posizioni della scultura, le isole non contano.
  python tools/props_3dbuilds/paint_single.py <cartella con maps.npz e kit.json> <uscita senza estensione>
Scrive _albedo_v01.png, _normal_v01.png e, per il ferro, _orm_v01.png (verde = ruvidità, blu = metallo).
"""
import math
from brush import *


def pick(a, u, v):
    """Il valore dell'immagine `a` in (u, v), che si ripete, sfumato fra i pixel vicini."""
    h, w = a.shape[:2]; x, y = (u % 1) * w, (v % 1) * h; i, j = np.floor(x).astype(int), np.floor(y).astype(int); fx, fy = x - i, y - j
    if a.ndim == 3: fx, fy = fx[..., None], fy[..., None]
    g = lambda q, k: a[q % h, k % w]; return (g(j, i) * (1 - fx) + g(j, i + 1) * fx) * (1 - fy) + (g(j + 1, i) * (1 - fx) + g(j + 1, i + 1) * fx) * fy


def tile(n, sy, sx, seed):
    """Rumore n x n senza giunta."""
    g = np.random.default_rng(seed).normal(size=(max(int(n / sy), 3), max(int(n / sx), 3))); g = np.tile(g, (3, 3)); a = np.array(Image.fromarray(g.astype(np.float32), "F").resize((n * 3, n * 3), Image.BICUBIC), float)[n:2 * n, n:2 * n]; return (a - a.mean()) / a.std()


FINE, MID = tile(512, 9, 9, 3) * .6 + tile(512, 4, 4, 5) * .4, tile(512, 60, 60, 7) * .7 + tile(512, 26, 26, 9) * .4
GRAIN = tile(512, 150, 5, 11) * .6 + tile(512, 60, 2.6, 13) * .4                       # la vena, in verticale
LOG = photo("build_wall_wood_log_albedo_v01.png").transpose(1, 0, 2); BARK = photo("../../trees/oak/tree_oak_base_model_v01_tree_oak_base_model_v01_bark.png")[::-1]
blob = lambda p, m, t: (pick(t, p[..., 0] / m + .3, p[..., 1] / m + p[..., 2] / m * .7) + pick(t, p[..., 2] / m, p[..., 0] / m - p[..., 1] / m * .8 + .4)) / 1.41      # rumore nello spazio, grande m metri


def end_grain(p, R, seed, lo, hi, sap):
    """Testa di un tronco: anelli irregolari, alburno chiaro fuori, spaccature dal cuore."""
    th = np.arctan2(p[..., 1] + .02, p[..., 0] - .015); r = np.hypot(p[..., 1] + .02, p[..., 0] - .015) * (1 + .05 * np.sin(2 * th + seed) + .03 * np.sin(5 * th)) / R; k = np.random.default_rng(seed)
    ring = np.sin(2 * np.pi * (r * 15 + .6 * blob(p, .5, MID))); c = mix(np.broadcast_to(rgb(lo), p.shape), rgb(hi), .45 + .20 * ring + .16 * blob(p, .16, FINE)); c = mix(c, rgb(sap), smooth(.74, .84, r) * .75)
    split = np.zeros(r.shape)
    for a in np.sort(k.uniform(0, 2 * np.pi, 7)): d = np.abs((th - a + .10 * np.sin(r * 9 + a * 3) + np.pi) % (2 * np.pi) - np.pi) * r * R; split = np.maximum(split, np.exp(-(d / (.0035 + .003 * r)) ** 2) * smooth(.12, .3, r) * smooth(k.uniform(.8, 1.1), .55, r))
    return mix(c, rgb("2c1e14"), split * .85), ring * .25 - split * 1.6


def oak_stump():
    m = marks["oak_stump"]; t = math.radians(m["turn"]); c, k = math.cos(t), math.sin(t); top = m["top"] / 1000
    for name in ("oak_stump", "oak_cut"):
        s = box(name); p, a, v = pos[s], np.where(baked[s], ao[s], 1), cavity(name)
        def over(at, tilt, turn): e = math.radians(tilt); n = np.array([math.sin(e) * math.cos(turn), math.sin(e) * math.sin(turn), math.cos(e)]); return (p - np.array(at)) @ n
        d1, d2 = over((.07 * c, .07 * k, top - .045), 21, t), over((-.06 * c, -.06 * k, top + .042), 7, t + math.pi); d = np.maximum(d1, d2); cut = smooth(-.013, -.006, d); chip = smooth(.004, .014, d); th = np.arctan2(p[..., 1], p[..., 0]); r = np.hypot(p[..., 0], p[..., 1])
        wood, hw = end_grain(p, .43, 5, "80593a", "ad8559", "c4a175"); along = p[..., 0] * c + p[..., 1] * k; bite = (along / .085 + .25 * np.sin(13 * (p[..., 0] * -k + p[..., 1] * c)) + .15 * blob(p, .3, MID)) % 1      # i morsi dell'ascia
        wood = wood * (.86 + .24 * bite * (d1 > d2) + .14 * (d2 >= d1))[..., None]; wood = mix(wood, rgb("5a4636"), smooth(.35, 1.6, blob(p, .34, MID)) * .40); wood = mix(wood, rgb("d9b684"), chip * .8)
        bark = pick(BARK, th / np.pi, (p[..., 2] - .5 * np.maximum(r - .46, 0)) / 1.3); plate = (bark.mean(2) - .2) * 5; bark = bark * np.array([1.95, 1.75, 1.45]) * (1 + .22 * np.clip(v, 0, 1) + .10 * blob(p, .3, MID))[..., None]; bark = mix(bark, rgb("1d1611"), smooth(.12, .7, -v) * .6)      # la corteccia è quella della quercia in piedi
        moss = smooth(.95, 1.7, blob(p, .42, MID) + .9 * smooth(-.1, .5, p[..., 1]) - 1.2 * smooth(.16, .46, p[..., 2]) + .2 * blob(p, .05, FINE)) * (1 - np.clip(-v, 0, 1)); bark = mix(bark, mix(np.broadcast_to(rgb("4a5226"), p.shape), rgb("7f8a45"), .5 + .3 * blob(p, .06, FINE)), moss * .85)
        rim = np.exp(-((d + .006) / .012) ** 2) * (r > .36); out = mix(bark, wood, cut); out = mix(out, rgb("33261b"), rim * .55 * (1 - chip)); out = out * (.42 + .58 * a)[..., None]
        height = (hw * 1.1 + 1.2 * bite * (d1 > d2)) * cut + (plate * .5 + .6 * moss) * (1 - cut); put(name, out, blur(height, .8), 1.0)
    h, w = col[box("oak_chip")].shape[:2]; put("oak_chip", mix(np.broadcast_to(rgb("d8b684"), (h, w, 3)), rgb("8f6a42"), np.arange(h)[:, None] / h * .8 + .12 * noise(h, w, 30, 3, 6)))
    save(["oak_stump", "oak_cut"], lambda n: (.98, .88, .74), "4a3a2c")


def anvil():
    orm = np.ones((N, N, 3)); orm[..., 1] = .9; orm[..., 2] = 0; H = marks["anvil_log"]["height"] / 1000
    def iron(p, v, a, worn, seed):
        f, g = blob(p, .11, MID), blob(p, .035, FINE); c = mix(np.broadcast_to(rgb("3b3a39"), p.shape), rgb("6a6967"), .42 + .16 * f + .10 * g + .30 * np.clip(v, 0, 1)); rust = smooth(.75, 1.7, blob(p + seed, .15, MID) + .4 * g - 1.4 * worn); c = mix(c, rgb("7a4a2a"), rust * .60)
        c = mix(c, rgb("a8a49c") * (1 + .04 * pick(GRAIN, p[..., 1] * 3, p[..., 0] * 1.5))[..., None], worn); return c * (.40 + .60 * a)[..., None], np.clip(.62 - .30 * worn + .22 * rust + .05 * f, .2, 1), np.clip(.55 + .3 * worn - .5 * rust, 0, 1), .35 * g + .5 * f
    def metal(name, c, r, m, h, k): s = box(name); orm[s][..., 1] = r; orm[s][..., 2] = m; put(name, c, blur(h, .8), k)
    for name in ("anvil_log", "anvil_top"):
        s = box(name); p, a, v = pos[s], np.where(baked[s], ao[s], 1), cavity(name); th = np.arctan2(p[..., 1], p[..., 0]); r = np.hypot(p[..., 0], p[..., 1]); w = pick(LOG, th / (2 * np.pi) * 2, p[..., 2] / 1.1 + .1); g = w.mean(2, keepdims=True)
        w = (w * .35 + g * .65 * np.array([1.12, .98, .80])) * 1.22 * (1 + .10 * pick(GRAIN, th * 1.4, p[..., 2] * 1.1) + .14 * blob(p, .25, MID))[..., None]; w = mix(w, rgb("271b12"), np.clip(-v * 1.6, 0, 1) * .85) * (1 + .18 * np.clip(v, 0, 1))[..., None]
        face = smooth(H - .012, H - .004, p[..., 2]) * (r < .275); e, he = end_grain(p, .275, 8, "7e5834", "b08655", "c4a073"); w = mix(w, e, face); hot = smooth(.9, 1.9, blob(p, .09, MID) + .3 * blob(p, .03, FINE)) * face; w = mix(w, rgb("1f1712"), hot * .75) * (.42 + .58 * a)[..., None]       # bruciature di scorie
        zb = lambda z: np.abs(p[..., 2] - z - .003 * np.sin(3 * th)); on = np.maximum(smooth(.027, .021, zb(.446)), smooth(.027, .021, zb(.120))) * (r > .262); ic, ir, im, ih = iron(p, v, a, np.zeros(r.shape), .4); shade = np.maximum(np.exp(-((zb(.446) - .031) / .007) ** 2), np.exp(-((zb(.120) - .031) / .007) ** 2)) * (r > .262)
        metal(name, mix(w * (1 - .45 * shade)[..., None], ic * 1.05, on), .88 + (ir - .88) * on, im * on, pick(GRAIN, th * 1.4, p[..., 2] * 1.1) * .5 * (1 - on) + he * face, .8)
    for name in ("anvil_iron", "anvil_face", "anvil_horn"):
        s = box(name); p, a, v = pos[s], np.where(baked[s], ao[s], 1), cavity(name); z = p[..., 2] - H - .008; horn = p[..., 0] > .168; worn = np.maximum(smooth(.336, .343, z) * (~horn) * (.86 + .05 * blob(p, .07, MID)), smooth(.0, .03, z - .306 - .04 * smooth(.2, .44, p[..., 0])) * horn * .75)
        ic, ir, im, ih = iron(p, v, a, np.clip(np.maximum(worn, np.clip(v, 0, 1) * smooth(.2, .3, z) * .6), 0, 1), .0); metal(name, ic, ir, im, ih, .5)
    s = box("anvil_tongs"); h, w = col[s].shape[:2]; f = rough(h, w, 10, 40, 21); c = mix(np.broadcast_to(rgb("34322f"), (h, w, 3)), rgb("6b6864"), .4 + .2 * f + .25 * smooth(.62, 1., np.broadcast_to(np.arange(w) / w, (h, w)))); metal("anvil_tongs", c, .55, .5, f, .4)
    save([n for n in CELL if n != "anvil_tongs"], lambda n: (.92, .80, .66) if n in ("anvil_log", "anvil_top") else (1.0, .97, .93), "4a3a2c", orm)


{"oak_stump": oak_stump, "anvil": anvil}[kits[0]["what"]]()
