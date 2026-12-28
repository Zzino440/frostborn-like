"""Carne arrosto (spiedo) e carne affumicata (trancio legato con le sue fette): modelli da script solo per il render dell'icona, nel gioco
stanno nello zaino e non hanno un modello. Forme a volumi (sdf.py), colore dipinto sui vertici.
`python tools/sculpt/meats.py <cartella d'uscita> [passo] [roast|smoked]` (passo 0.006, un minuto circa; 0.012 per una prova veloce),
poi `render_icon.py <cartella>/<id>.glb <icona> --prop 0`: gli oggetti sono già in posa.
Assi: X a destra, Z in alto, la camera guarda da −Y. I colori sono scuri apposta: le luci dell'icona li schiariscono di circa due volte."""
import sys
from multiprocessing import Pool

import numpy as np

from sdf import F, V, both, box, cut, fbm, grid, join, limb, noise, ring, slope, smooth, turn


def lin(r, g, b):
    """Colore come si vuole vedere nell'icona (sRGB 0–255) → colore del materiale."""
    c = np.array([r, g, b]) / 255
    return np.where(c < .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4).astype(F) * .5


def mix(a, b, t):
    return a + (b - a) * np.clip(t, 0, 1)[:, None]


def flat(color, p):
    return np.tile(color, (len(p), 1)).astype(F)


# --- spiedo -----------------------------------------------------------------------------------------------------------------------------
# lungo X, poi girato in diagonale con la punta in alto a destra

CHUNKS = [((-.56, 0, .0), (.235, .27, .27), (1, .3, .2), 14, 1), ((-.03, .0, .01), (.25, .30, .29), (1, -.4, .3), -24, 2), ((.49, 0, .0), (.215, .25, .245), (1, .2, -.5), 33, 3)]


def chunk(k):
    at, half, axis, angle, seed = CHUNKS[k]
    m = turn(axis, angle)

    def local(p):
        return (p - V(*at)) @ np.asarray(m, F)

    def f(p, fine=True):
        q = local(p)
        q = q + (np.stack([noise(p, .34, seed + i) for i in (0, 20, 40)], 1) - .5) * .16       # tagliato a mano: nessuna faccia dritta
        d = box(q, (0, 0, 0), half, .085)
        d = d + .055 * np.exp(-(np.hypot(p[:, 1], p[:, 2]) / .11) ** 2)                            # la carne si stringe attorno al legno
        if fine:
            d = d - .034 * (fibre(q, seed) - .5) - .030 * (fbm(p, .075, seed + 5, 3) - .5)
            seam = np.abs(fbm(q * V(.45, 1, 1), .24, seed + 9, 2) - .5)                             # solchi fra un muscolo e l'altro
            d = d + .024 * np.exp(-(seam / .018) ** 2)
        return d
    return f, local


def fibre(q, seed):
    return noise(q * V(.16, 1, 1), .026, seed) * .6 + noise(q * V(.2, 1, 1), .055, seed + 3) * .4


def roast_paint(k):
    f, local = chunk(k)
    half, seed = CHUNKS[k][1], CHUNKS[k][4]

    def paint(p, n, edge, deep):
        q = local(p)
        c = mix(flat(lin(118, 56, 30), p), flat(lin(172, 92, 44), p), smooth(.35, .72, fbm(p, .16, seed + 2)))
        c = mix(c, flat(lin(92, 36, 22), p), smooth(.46, .68, fbm(p, .1, seed + 7)) * .85)
        c = c * (.55 + .9 * fibre(q, seed))[:, None]
        fat = smooth(.92, 1.12, q[:, 2] / half[2] + .5 * (fbm(p, .12, seed + 11) - .5))               # il grasso da una parte, dorato
        c = mix(c, flat(lin(226, 164, 92), p), fat * .8)
        c = mix(c, flat(lin(76, 26, 15), p), deep * .85)
        char = smooth(.30, .72, edge * .7 + 1.1 * (fbm(p, .085, seed + 13) - .33))                 # bruciacchiata sugli spigoli
        return mix(c, flat(lin(43, 25, 19), p), char * .88)
    return paint


def stick(p):
    q = p + np.stack([np.zeros(len(p), F), .018 * np.sin(p[:, 0] * 3.1 + 1), .016 * np.sin(p[:, 0] * 4.3)], 1)
    d = limb(q, (-1.12, 0, 0), (.92, 0, 0), .050, .040)
    d = join(d, limb(q, (.92, 0, 0), (1.13, 0, 0), .040, .004), .01)
    d = join(d, limb(q, (-.93, -.01, .02), (-.90, -.035, .085), .028, .017), .03)                   # il rametto tagliato
    return d - .006 * noise(p * V(.12, 1, 1), .02, 4)


def stick_paint(p, n, edge, deep):
    grain = noise(p * V(.08, 1, 1), .016, 6)
    bark = mix(flat(lin(98, 66, 42), p), flat(lin(138, 98, 62), p), grain)
    wood = mix(flat(lin(196, 152, 98), p), flat(lin(228, 190, 134), p), grain)
    c = mix(bark, wood, smooth(.80, .83, p[:, 0] + .05 * (noise(p, .05, 3) - .5)))                   # punta scortecciata
    c = mix(c, flat(lin(40, 28, 22), p), smooth(1.0, 1.12, p[:, 0]) * .75)
    c = mix(c, flat(lin(214, 172, 116), p), smooth(-1.135, -1.15, p[:, 0]))
    return mix(c, flat(lin(44, 28, 20), p), deep * .6)


# --- trancio affumicato -------------------------------------------------------------------------------------------------------------------
# lungo X, taglio a +X verso chi guarda

CUT = .46
LOOPS = (-.44, -.12, .20)
HALF = (.30, .27)


def section(p):
    """Il pezzo visto dal taglio (piano YZ): un po' storto, la schiena di grasso in alto."""
    y, z = p[:, 1], p[:, 2]
    q = np.stack([y + .05 * np.sin(z * 5 + 1), z + .045 * np.sin(y * 6 + .5)], 1)
    q = np.abs(q) - (V(*HALF) - .15)
    return np.linalg.norm(np.maximum(q, 0), axis=1) + np.minimum(q.max(axis=1), 0) - .15


def slab(p, fine=True):
    x = p[:, 0]
    d = section(p) + .10 * smooth(-.35, -.85, x) + .03 * (fbm(p, .3, 2, 2) - .5)
    back = -(x + .74) + .06 * (noise(p, .2, 8) - .5)
    d = both(d, back, .16)
    for at in LOOPS:                                                                                # lo spago stringe la carne
        d = d + .042 * np.exp(-((x - at) / .055) ** 2)
    if fine:
        d = d - .020 * (fbm(p * V(.6, 1, 1), .07, 5, 3) - .5) - .012 * noise(p, .018, 9)
        d = d + .020 * np.exp(-(np.abs(fbm(p * V(.5, 1, 1), .2, 14, 2) - .5) / .02) ** 2)
    face = x - CUT - .012 * (noise(p, .12, 3) - .5) - (.004 * noise(p, .02, 6) if fine else 0)
    return both(d, face, .012)


def meat_inside(p, seed=0):
    """La carne nel taglio: rosso cupo, più scura verso la crosta, vene e una fascia di grasso."""
    y, z = p[:, 1], p[:, 2]
    d = -section(p)
    c = mix(flat(lin(164, 50, 44), p), flat(lin(116, 28, 32), p), smooth(.3, .7, fbm(p * V(.2, 1, 1), .16, 3 + seed)))
    c = c * (.86 + .28 * noise(p * V(.2, 1, 1), .022, 8))[:, None]
    c = mix(c, flat(lin(88, 24, 22), p), smooth(.075, .012, d))
    way = z + .10 * np.sin(y * 7 + 1.2 + seed * .4) + .07 * (fbm(p * V(.2, 1, 1), .13, 21) - .5)
    fat = smooth(.034, .020, np.abs(way - .035)) * smooth(-.30, -.12, y + .12 * z)
    fat = np.maximum(fat, .9 * smooth(.022, .012, np.abs(way + .115 + .16 * y)) * smooth(.16, .02, y))
    vein = np.abs(fbm(p * V(.2, 1, 1), .15, 31, 2) - .5)
    fat = np.maximum(fat, .75 * smooth(.016, .006, vein))
    rind = smooth(.115, .125, z + .10 * np.cos(y * 5)) * smooth(.105, .09, d + .02 * noise(p, .08, 4))
    fat = np.maximum(fat, rind * smooth(.012, .024, d))
    c = mix(c, mix(flat(lin(240, 208, 176), p), flat(lin(222, 164, 128), p), noise(p, .05, 12)), fat)
    return mix(c, flat(lin(58, 27, 18), p), smooth(.022, .008, d))


def crust(p, n, edge, deep):
    c = mix(flat(lin(66, 31, 21), p), flat(lin(104, 48, 27), p), smooth(.35, .7, fbm(p, .14, 2)))
    c = mix(c, flat(lin(140, 78, 38), p), smooth(.2, .9, n[:, 2] + .9 * (fbm(p, .12, 17) - .5)) * .55)       # grasso di sopra, ambrato dal fumo
    c = mix(c, flat(lin(41, 23, 18), p), smooth(.5, .68, fbm(p, .09, 23)) * .75)
    c = c * (.76 + .48 * noise(p, .016, 9))[:, None]
    c = mix(c, flat(lin(28, 16, 13), p), deep * .85)
    return mix(c, flat(lin(178, 112, 62), p), edge * .3)


def slab_paint(p, n, edge, deep):
    return np.where((p[:, 0] > CUT - .022)[:, None] & (n[:, :1] > .45), meat_inside(p), crust(p, n, edge, deep))


def string(p):
    """Tre giri di spago, uno per il lungo e il cappio per appenderlo: seguono la superficie del trancio."""
    s = slab(p, False) - .006
    d = np.full(len(p), 9., F)
    a = np.arctan2(p[:, 2], p[:, 1])
    for i, at in enumerate(LOOPS):
        x = p[:, 0] - at - .02 * np.sin(a * 2 + i * 2)
        d = np.minimum(d, twist(s, x, a * .3 + i))
    along = twist(s, p[:, 1] + .05 - .02 * np.sin(p[:, 0] * 5), p[:, 0])
    d = np.minimum(d, np.maximum(along, p[:, 0] - LOOPS[-1]))
    top = V(LOOPS[1], -.05, HALF[1] - .005)
    q = p - top
    d = join(d, np.linalg.norm(q * V(.8, 1, 1.1), axis=1) - .052, .015)                              # nodo
    m = np.asarray(turn((0, 0, 1), 38), F)
    r = q @ m
    lift = ring(r * V(1.45, 1, 1), (0, 0, .19), (0, 1, 0), .165, .023) * .8
    d = np.minimum(d, lift - .003 * np.sin(60 * np.arctan2(r[:, 2] - .19, r[:, 0]) / 4 + 90 * r[:, 1]))
    for to in ((.13, -.13, -.03), (-.10, -.16, -.05)):
        d = join(d, limb(q, (0, 0, .01), to, .019, .016), .01)
    return d


def twist(s, across, along):
    angle = np.arctan2(s, across)
    return np.hypot(s, across) - .023 - .0045 * np.sin(2 * angle + along * 95)


def string_paint(p, n, edge, deep):
    c = mix(flat(lin(206, 176, 126), p), flat(lin(168, 134, 88), p), noise(p, .03, 3))
    return mix(c, flat(lin(74, 50, 32), p), np.clip(deep * 1.3, 0, .85))


def slice_of(at, matrix, thick, seed):
    m = np.asarray(matrix, F)

    def local(p):
        return (p - V(*at)) @ m

    def f(p, fine=True):
        q = local(p)
        bend = q[:, 0] - .10 * (q[:, 1] ** 2) + .05 * q[:, 2] ** 2
        d = both(section(q) + .012 + .012 * (noise(p, .06, seed) - .5), np.abs(bend) - thick / 2, .014)
        return d - (.004 * noise(p, .025, seed + 2) if fine else 0)

    def paint(p, n, edge, deep):
        q = local(p) * V(0, 1, 1) + V(CUT + .1 * seed, 0, 0)
        return mix(meat_inside(q, seed) * V(.62, .60, .56), flat(lin(60, 20, 18), p), deep * .45)      # stese prendono più luce del taglio
    return f, paint


# --- pezzi ----------------------------------------------------------------------------------------------------------------------------------

def spit_pose():
    return turn((0, 1, 0), -43) @ turn((0, 0, 1), -10) @ turn((1, 0, 0), 20)                         # punta in alto a destra, un po' verso il fondo


def slab_pose():
    return turn((0, 0, 1), -44)


FLOOR = -HALF[1] - .01
SLICES = [slice_of((.70, .03, FLOOR + .16), turn((0, 0, 1), 6) @ turn((0, 1, 0), -60), .075, 1), slice_of((.93, -.13, FLOOR + .115), turn((0, 0, 1), -14) @ turn((0, 1, 0), -74), .07, 2)]
MODELS = {
    "con_meat_roast": (spit_pose, [(chunk(k)[0], roast_paint(k), .5, [a - .48 for a in CHUNKS[k][0]], [a + .48 for a in CHUNKS[k][0]]) for k in range(3)]
                       + [(stick, stick_paint, .75, (-1.25, -.15, -.15), (1.2, .15, .18))]),
    "con_smoked_meat": (slab_pose, [(slab, slab_paint, .55, (-1.0, -.42, -.40), (.56, .42, .40)), (string, string_paint, .85, (-1.05, -.46, -.42), (.40, .46, .72))]
                        + [(f, paint, .62, (.25, -.70, -.36), (1.45, .55, .32)) for f, paint in SLICES]),
}


def piece(job):
    """Un pezzo fitto di triangoli, col colore e l'ombra degli incavi in ogni vertice."""
    from skimage.measure import marching_cubes
    name, i, step = job
    parts = MODELS[name][1]
    f, paint, rough, low, high = parts[i]
    values, origin = grid(f, low, high, step)
    v, t, _, _ = marching_cubes(values, 0.0, spacing=(step,) * 3)
    v = (v + origin).astype(F)
    n = slope(f, v, .005)
    edge = np.clip((.03 + f(v - n * .03)) / .03 * 1.6, 0, 1)
    deep = np.clip((.03 - f(v + n * .03)) / .03 * 1.6, 0, 1)
    shade = np.zeros(len(v), F)
    for far, weight in ((.05, .4), (.12, .35), (.25, .25)):
        near = np.minimum.reduce([g[0](v + n * far) for g in parts])
        shade += weight * np.clip((far - near) / far, 0, 1)
    color = paint(v, n, edge, deep) * (1 - .72 * np.clip(shade * 1.15, 0, 1))[:, None]
    return name, i, v, t[:, ::-1], np.clip(color, 0, 1), rough


def save(name, made, out):
    import bpy
    bpy.ops.wm.read_factory_settings(use_empty=True)
    pose = np.asarray(MODELS[name][0]())
    for _, i, v, t, color, rough in made:
        me = bpy.data.meshes.new(f"{name}_{i}")
        me.from_pydata((v @ pose.T).tolist(), [], t.tolist())
        me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
        paint = me.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
        paint.data.foreach_set("color", np.hstack([color, np.ones((len(v), 1))]).astype(F).ravel())
        mat = bpy.data.materials.new(f"{name}_{i}")
        mat.use_nodes = True
        nodes = mat.node_tree.nodes
        bsdf = next(n for n in nodes if n.type == "BSDF_PRINCIPLED")
        bsdf.inputs["Roughness"].default_value = rough
        tone = nodes.new("ShaderNodeVertexColor")
        tone.layer_name = "Color"
        mat.node_tree.links.new(tone.outputs[0], bsdf.inputs["Base Color"])
        me.materials.append(mat)
        bpy.context.scene.collection.objects.link(bpy.data.objects.new(me.name, me))
    bpy.ops.export_scene.gltf(filepath=f"{out}/{name}.glb", export_format="GLB", export_vertex_color="MATERIAL")
    print(name, sum(len(m[3]) for m in made), "triangoli")


if __name__ == "__main__":
    step = float(sys.argv[2]) if len(sys.argv) > 2 else .006
    names = [n for n in MODELS if len(sys.argv) < 4 or sys.argv[3] in n]
    with Pool(4) as pool:
        made = pool.map(piece, [(n, i, step) for n in names for i in range(len(MODELS[n][1]))], chunksize=1)
    for n in names:
        save(n, [m for m in made if m[0] == n], sys.argv[1])
