"""Corpo v10: forma muscolosa, muscoli scolpiti e mappe di superficie (docs/character.md → "Corpo v10").

    blender.exe --background art/blender/characters/char_body_base_male_v09.blend --python tools/blender/body_v10.py -- [v10]
    blender.exe --background art/blender/characters/char_body_base_male_v10.blend --python tools/blender/skin_body.py --
        v10 v10 --maps art/blender/characters/char_body_base_male_v10_maps.npz [--stubble …] [--tex 2048]

1. forma: scheletro v09 con le giunture di petto, testa e spalle spostate (proportions), MPFB v09 con MACROS e i target
   TARGETS adattato a quello, spalle modellate a braccia giù (relax_shoulders), poi i muscoli larghi di body_muscles.py;
2. copia da gioco: build() di body_to_game.py (triangoli, materiali);
3. scultura densa `char_body_base_male_v10_high`: suddivisione ×2 e tutti i tratti, anche quelli fini, solo per le mappe;
4. bake scultura → gioco: normale tangente, occlusione, rilievo fine e largo, rossori, vene, sporco → …_v10_maps.npz.
"""
import math
import os
import sys

import bpy
import numpy as np
from mathutils import Vector

PROJECT = os.environ.get("FROSTBORN_ROOT", r"Z:\Zzino\Projects\My Projects\frostborn-like")   # un worktree si indica qui
VERSION = (sys.argv[sys.argv.index("--") + 1:] or ["v10"])[0] if "--" in sys.argv else "v10"
CHAR = os.path.join(PROJECT, "art", "blender", "characters")
TEX = 2048          # lato del bake; la normale esce a metà
HIGH_GAIN = 1.1     # tratti un po' più decisi nella scultura che nella mesh da gioco
LOW_RADIUS = 1.35   # cm: sotto, il tratto sta solo nella normal map
SKELETON_TOLERANCE = 0.0005


def both(name, value):
    return {"l-" + name: value, "r-" + name: value}


TARGETS = {
    "addominali": 0, "stomach-tone-incr": 0.2,
    "torso-muscle-dorsi-incr": 0.2, "torso-muscle-pectoral-incr": 0.2, "torso-vshape-incr": 0.1,
    "measure-shoulder-dist-decr": 0, "measure-neck-circ-decr": 0, "neck-scale-horiz-incr": 0.35, "neck-scale-depth-incr": 0.2,
    **both("upperarm-shoulder-muscle-decr", 0), **both("upperarm-shoulder-muscle-incr", 0.1),
    **both("upperarm-muscle-incr", 0.5), **both("lowerarm-muscle-incr", 0.35),
    **both("upperleg-muscle-incr", 0.4), **both("lowerleg-muscle-incr", 0.4),
    # viso calmo e presente: bocca larga e distesa, palpebra che copre un filo d'iride, arcata non calata; cranio come il v09 (capelli e elmi restano)
    **both("cheek-bones-incr", 0.4), **both("cheek-volume-decr", 0.15), "chin-width-incr": 0.25, "chin-bones-incr": 0.3,
    "chin-prominent-incr": 0.25, "eyebrows-trans-forward": 0.1, "eyebrows-trans-down": 0, "eyebrows-trans-up": 0.1,
    "mouth-angles-up": 0.4, "mouth-scale-vert-decr": 0.3, "mouth-scale-horiz-decr": 0, "mouth-lowerlip-volume-decr": 0.35, "mouth-trans-up": 0.1,
    **both("eye-height2-decr", 0.5), **both("eye-bag-decr", 0.4), **both("eye-corner2-up", 0.2),
    "nose-hump-incr": 0.15, "head-square": 0.1, "asym-brown-1-l": 0.1, "asym-jaw-1-r": 0.2, "asym-nose-1-l": 0.2,
}
MACROS = {"muscle": 0.9, "weight": 0.55}
# posa del fermo in cui si modellano le spalle: clavicola avanti e giù (gradi), direzione del braccio sinistro, torsione
RELAXED = {"forward": 6, "down": 3, "arm": (.20, .05, -.98), "twist": 15}

# proporzioni umane (1,85 m): metri di quanto si spostano le giunture rispetto al v09. Petto, collo e spalle più su e testa più
# giù (collo corto), spalle più larghe. La testa cresce nel gioco con la scala dell'osso (BodyProfile.head_scale), così capelli,
# barba ed elmi crescono con lei: qui resta la misura del v09.
CHEST_UP, HEAD_DOWN, SHOULDERS_OUT, HEAD_SCALE = .015, .008, .012, 1.05

MUSCLES = {"__name__": "body_muscles"}
exec(open(os.path.join(PROJECT, "tools", "blender", "body_muscles.py"), encoding="utf-8").read(), MUSCLES)


def world_arrays(obj):
    n = len(obj.data.vertices)
    co, no = np.empty(n * 3), np.empty(n * 3)
    obj.data.vertices.foreach_get("co", co)
    obj.data.vertices.foreach_get("normal", no)
    m = np.array(obj.matrix_world)
    r, t = m[:3, :3], m[:3, 3]
    no = no.reshape(-1, 3) @ np.linalg.inv(r)
    return co.reshape(-1, 3) @ r.T + t, no / np.linalg.norm(no, axis=1)[:, None], np.linalg.inv(r), t


def proportions(arm):
    """Sposta le giunture (CHEST_UP, HEAD_DOWN, SHOULDERS_OUT); direzioni e lunghezze di braccia e gambe restano."""
    inv = arm.matrix_world.inverted().to_3x3()
    bpy.context.view_layer.objects.active = arm
    arm.hide_set(False)
    bpy.ops.object.mode_set(mode="EDIT")
    bones = arm.data.edit_bones

    def shift(top, x, z):
        for e in [bones[top], *bones[top].children_recursive]:
            e.head, e.tail = e.head + inv @ Vector((x, 0, z)), e.tail + inv @ Vector((x, 0, z))

    shift("B-chest", 0, CHEST_UP)
    shift("B-head", 0, -CHEST_UP - HEAD_DOWN)
    shift("B-upperArm.L", SHOULDERS_OUT, 0)
    shift("B-upperArm.R", -SHOULDERS_OUT, 0)
    bones["B-neck"].tail = bones["B-head"].head
    bpy.ops.object.mode_set(mode="OBJECT")


def on_v09(p):
    """I punti riportati dove stavano con le giunture del v09: lì sono misurati tratti, vene e rossori."""
    s = MUSCLES["smooth"]
    x, z = np.abs(p[:, 0]), p[:, 2]
    q = p.copy()
    q[:, 2] -= CHEST_UP * s((z - 1.02) / .28) - (CHEST_UP + HEAD_DOWN) * s((z - 1.56) / .06) * (x < .15)
    q[:, 0] -= np.sign(p[:, 0]) * SHOULDERS_OUT * s((x - .13) / .10) * (z > 1.2)
    return q


def sculpt(obj, min_radius=LOW_RADIUS, gain=1.0, extra=None):
    p, n, inv, t = world_arrays(obj)
    q = on_v09(p)
    move = MUSCLES["field"](q, n, min_radius) + MUSCLES["field"](p, n, min_radius, MUSCLES["NECK_STROKES"])
    p = p + n * (move * gain + (extra(q, n) if extra else 0.0))[:, None]
    obj.data.vertices.foreach_set("co", ((p - t) @ inv.T).ravel())
    obj.data.update()


def keep_waist(obj, reference="char_body_base_male_v09"):
    """Vita com'era nel v09 dove passa la cintura delle braghe: la pancia più piena la bucava."""
    p, n, inv, t = world_arrays(obj)
    q = world_arrays(bpy.data.objects[reference])[0]
    s = MUSCLES["smooth"]
    w = s((p[:, 2] - 1.00) / .03) * (1 - s((p[:, 2] - 1.105) / .045)) * (np.abs(p[:, 0]) < .3)
    p += (q - p) * w[:, None]
    obj.data.vertices.foreach_set("co", ((p - t) @ inv.T).ravel())
    obj.data.update()


def relaxed_matrices(arm, obj):
    """Per ogni vertice la matrice (mondo) che lo porta dalla posa a T a quella di RELAXED, coi pesi del corpo."""
    from mathutils import Matrix, Vector
    w = arm.matrix_world
    for pb in arm.pose.bones:
        pb.matrix_basis.identity()
    bpy.context.view_layer.update()
    for side, sign in ((".L", 1), (".R", -1)):
        turns = {"B-shoulder": Matrix.Rotation(math.radians(-sign * RELAXED["forward"]), 3, "Z") @
                 Matrix.Rotation(math.radians(sign * RELAXED["down"]), 3, "Y"),
                 "B-upperArm": Vector((sign, 0, 0)).rotation_difference(Vector(RELAXED["arm"]) * Vector((sign, 1, 1))).to_matrix() @
                 Matrix.Rotation(math.radians(RELAXED["twist"]), 3, "X")}
        for name, turn in turns.items():
            pb = arm.pose.bones[name + side]
            basis = (turn @ (w @ arm.data.bones[name + side].matrix_local).to_3x3()).to_4x4()
            basis.translation = (w @ pb.matrix).translation
            pb.matrix = w.inverted() @ basis
            bpy.context.view_layer.update()
    moves = {g.index: np.array(w @ arm.pose.bones[g.name].matrix @ (w @ arm.data.bones[g.name].matrix_local).inverted())
             for g in obj.vertex_groups if g.name in arm.pose.bones}
    for pb in arm.pose.bones:
        pb.matrix_basis.identity()
    bpy.context.view_layer.update()
    out = np.zeros((len(obj.data.vertices), 4, 4))
    for v in obj.data.vertices:
        total = sum(g.weight for g in v.groups if g.group in moves)
        for g in v.groups:
            if g.group in moves:
                out[v.index] += moves[g.group] * (g.weight / total)
    return out


def set_world(obj, p):
    _, _, inv, t = world_arrays(obj)
    obj.data.vertices.foreach_set("co", ((p - t) @ inv.T).ravel())
    obj.data.update()


def relax_shoulders(arm, obj):
    """Spalle modellate a braccia giù e riportate nella posa a T coi pesi al contrario: modellate a T, i pesi le piegavano in
    una gruccia (piatte e alte, il deltoide staccato). Prima si levigano le pieghe dei pesi, poi il profilo SLOPE dal collo
    all'acromion, poi i volumi di RELAXED_STROKES."""
    s = MUSCLES["smooth"]
    move = relaxed_matrices(arm, obj)
    p0 = world_arrays(obj)[0]
    p = np.einsum("nij,nj->ni", move[:, :3, :3], p0) + move[:, :3, 3]
    # 1. pieghe dei pesi
    edges = np.array([e.vertices[:] for e in obj.data.edges])
    a, b = edges[:, 0], edges[:, 1]
    count = np.bincount(a, minlength=len(p)) + np.bincount(b, minlength=len(p))
    x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]
    near = 1 - s((np.linalg.norm((np.stack([x, y, z], 1) - [.217, .02, 1.445]), axis=1) - .07) / .07)
    for _ in range(6):
        q = np.stack([(np.bincount(a, p[b, k], len(p)) + np.bincount(b, p[a, k], len(p))) / count for k in range(3)], 1)
        p += (q - p) * (.5 * near)[:, None]
    # 2. profilo: ogni punto segue i tratti di SLOPE vicini, sempre meno verso l'interno del corpo; il trapezio cresce solo dietro
    x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]
    now, goal = np.array(MUSCLES["SLOPE"]).transpose(1, 0, 2)
    far = np.linalg.norm(np.stack([x, z], 1)[:, None] - now, axis=2)
    pull = np.exp(-(far / .013) ** 2 / 2) + 1e-9
    shift = (pull / pull.sum(1)[:, None]) @ (goal - now)
    w = (1 - s((far.min(1) - .01) / .08)) * (z > 1.20)
    w *= np.where(shift[:, 1] > 0, s((y + .040) / .05), 1)
    p[:, 0] += np.sign(p[:, 0]) * shift[:, 0] * w * s(x / .04)
    p[:, 2] += shift[:, 1] * w * s(x / .04)
    # 3. volumi, con le normali della posa
    set_world(obj, p)
    _, n, _, _ = world_arrays(obj)
    p = p + n * MUSCLES["field"](p, n, 0.0, MUSCLES["RELAXED_STROKES"])[:, None]
    back = np.linalg.inv(move)
    p = np.einsum("nij,nj->ni", back[:, :3, :3], p) + back[:, :3, 3]
    still = near + w < 1e-3
    p[still] = p0[still]
    set_world(obj, p)


def make_high(full_form, name):
    """La forma senza muscoli suddivisa due volte, poi tutti i tratti (compresi i fini) e le vene in rilievo."""
    high = full_form
    high.name = high.data.name = name
    for mod in list(high.modifiers):
        high.modifiers.remove(mod)
    high.modifiers.new("sub", "SUBSURF").levels = 2
    bpy.ops.object.select_all(action="DESELECT")
    high.hide_set(False)
    high.select_set(True)
    bpy.context.view_layer.objects.active = high
    bpy.ops.object.modifier_apply(modifier="sub")
    for poly in high.data.polygons:
        poly.use_smooth = True
    sculpt(high, 0.0, HIGH_GAIN, lambda p, n: MUSCLES["veins"](p, n) * 0.0008)
    return high


def relief(p, n, edges, rounds):
    """Altezza del punto sulla superficie levigata `rounds` volte (m): creste > 0, solchi < 0."""
    a, b = edges[:, 0], edges[:, 1]
    count = np.bincount(a, minlength=len(p)) + np.bincount(b, minlength=len(p))
    q = p.copy()
    for _ in range(rounds):
        q = np.stack([(np.bincount(a, q[b, k], len(p)) + np.bincount(b, q[a, k], len(p))) / count for k in range(3)], 1)
    return ((p - q) * n).sum(1)


def paint_masks(high):
    p, n, _, _ = world_arrays(high)
    p = on_v09(p)
    edges = np.empty(len(high.data.edges) * 2, np.int32)
    high.data.edges.foreach_get("vertices", edges)
    edges = edges.reshape(-1, 2)
    fine, broad = relief(p, n, edges, 25), relief(p, n, edges, 220)
    x = np.abs(p[:, 0])
    grime = np.maximum(np.clip((.13 - p[:, 2]) / .10, 0, 1), .8 * np.clip((x - .70) / .10, 0, 1))
    grime = np.maximum(grime, .5 * np.exp(-((p[:, 2] - .54) / .05) ** 2) * (n[:, 1] < 0))
    s = MUSCLES["smooth"]   # pelle che prende il sole: viso e collo, avambracci e mani
    sun = np.maximum(s((p[:, 2] - 1.47) / .10) * (x < .16), s((x - .42) / .12))
    sets = {"mask_a": (.5 + fine / .012, .5 + broad / .060, MUSCLES["blush"](p)),
            "mask_b": (MUSCLES["veins"](p, n), grime, ((p[:, 2] > 1.62) | (p[:, 2] < .12) | (x > .74)) * 1.0),
            "mask_c": (sun, s(1 - np.abs(p[:, 2] - .54) / .13), (p[:, 2] > .20) * (p[:, 2] < .80) * (x < .3) * 1.0)}
    print("V10 rilievo fine %.1f..%.1f mm, largo %.1f..%.1f mm" % tuple(1000 * np.percentile(v, q) for v in (fine, broad) for q in (2, 98)))
    for name, channels in sets.items():
        attr = high.data.attributes.new(name, "FLOAT_COLOR", "POINT")
        attr.data.foreach_set("color", np.clip(np.stack([*channels, np.ones(len(p))], 1), 0, 1).astype(np.float32).ravel())


def bake(high, game):
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    prefs = bpy.context.preferences.addons["cycles"].preferences
    try:
        prefs.compute_device_type = "OPTIX"
        prefs.get_devices()
        for d in prefs.devices:
            d.use = d.type == "OPTIX"
        sc.cycles.device = "GPU"
    except TypeError:
        pass
    src = bpy.data.materials.new("bake_src")
    src.use_nodes = True
    nt = src.node_tree
    nt.nodes.clear()
    out, emit, attr = (nt.nodes.new("ShaderNode" + k) for k in ("OutputMaterial", "Emission", "Attribute"))
    nt.links.new(attr.outputs["Color"], emit.inputs["Color"])
    nt.links.new(emit.outputs[0], out.inputs[0])
    high.data.materials.clear()
    high.data.materials.append(src)
    # copia del bersaglio: i materiali del corpo da gioco non si toccano
    low = game.copy()
    low.data = game.data.copy()
    sc.collection.objects.link(low)
    low.modifiers.clear()
    dst = bpy.data.materials.new("bake_dst")
    dst.use_nodes = True
    node = dst.node_tree.nodes.new("ShaderNodeTexImage")
    dst.node_tree.nodes.active = node
    low.data.materials.clear()
    low.data.materials.append(dst)
    for poly in low.data.polygons:
        poly.material_index = 0
    for o in sc.objects:
        o.hide_render = o not in (high, low)
    bpy.ops.object.select_all(action="DESELECT")
    for o in (high, low):
        o.hide_set(False)
        o.select_set(True)
    bpy.context.view_layer.objects.active = low
    maps = {}
    for key, kind, samples in (("normal", "NORMAL", 8), ("ao", "AO", 128), ("mask_a", "EMIT", 4), ("mask_b", "EMIT", 4), ("mask_c", "EMIT", 4)):
        img = bpy.data.images.new("bake_" + key, TEX, TEX, float_buffer=True, is_data=True)
        node.image = img
        if kind == "EMIT":
            attr.attribute_name = key
        if kind == "AO":
            sc.world = sc.world or bpy.data.worlds.new("w")
            sc.world.light_settings.distance = 0.12
        sc.cycles.samples = samples
        shots = []   # gabbia larga per il corpo, stretta per dita e testa: con la larga un dito prendeva quello accanto
        for cage, ray in ((0.012, 0.03), (0.003, 0.008)):
            bpy.ops.object.bake(type=kind, use_selected_to_active=True, cage_extrusion=cage, max_ray_distance=ray, margin=12,
                                normal_space="TANGENT", use_clear=True)
            shots.append(np.array(img.pixels[:], np.float32).reshape(TEX, TEX, 4)[:, :, :3])
        maps[key] = shots
    bpy.data.objects.remove(low)
    small = maps["mask_b"][0][:, :, 2:3] > 0.5
    maps = {key: np.where(small, tight, wide) for key, (wide, tight) in maps.items()}
    print("V10 bake: %.1f%% della texture con la gabbia stretta" % (100 * small.mean()))
    return maps


def main():
    arm = bpy.data.objects["Armature"]
    limbs = lambda: {b.name: b.length for b in arm.data.bones if any(k in b.name for k in ("rm.", "hand", "thigh", "shin", "foot"))}
    before, names = limbs(), [b.name for b in arm.data.bones]
    proportions(arm)
    form = {}

    def shape(fitted):
        relax_shoulders(arm, fitted)
        form["obj"] = fitted.copy()
        form["obj"].data = fitted.data.copy()
        bpy.context.scene.collection.objects.link(form["obj"])
        sculpt(fitted)
        for body in (form["obj"], fitted):
            keep_waist(body)

    exec(open(os.path.join(PROJECT, "tools", "blender", "body_to_game.py"), encoding="utf-8").read(), globals())
    game = build("v09", VERSION, TARGETS, reference="char_body_base_male_v09_game", joint_detail=True,
                 macros=MACROS, sculpt=shape)
    scale = arm.matrix_world.to_scale().x
    drift = max(abs(length - before[name]) for name, length in limbs().items()) * scale
    assert drift < SKELETON_TOLERANCE and names == [b.name for b in arm.data.bones], "braccia o gambe cambiate: %.4f m" % drift
    print("V10 stesse %d ossa del v09, braccia e gambe lunghe uguali (scarto %.6f m)" % (len(names), drift))
    high = make_high(form["obj"], "char_body_base_male_%s_high" % VERSION)
    paint_masks(high)
    game.hide_set(False)
    maps = bake(high, game)
    np.savez_compressed(os.path.join(CHAR, "char_body_base_male_%s_maps.npz" % VERSION), **{k: v.astype(np.float16) for k, v in maps.items()})
    high.hide_set(True)
    for o in bpy.context.scene.objects:
        o.hide_render = False
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(CHAR, "char_body_base_male_%s.blend" % VERSION), copy=True)
    print("V10 forma e mappe salvate")


main()
