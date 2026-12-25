"""Un viso diverso sullo stesso corpo da gioco: sesso, età, peso e tratti dai comandi MPFB, solo dalla gola in su. Dal collo in giù
non cambia un vertice, quindi vestiti, pesi e gesti restano validi (gente del focolare: docs/folk.md).

    blender.exe --background <corpo>.blend --python tools/blender/face_variant.py --       (senza --factory-startup: serve MPFB)
        v09 char_body_folk_yrsa v01 --macros gender=0,age=.5 [--targets nose-point-up=.3,lr-eye-scale-incr=.3]

1. forma grezza MPFB del corpo di partenza (…_mpfb_grezzo.blend) coi valori di oggi e coi valori nuovi; la testa nuova si appoggia
   su quella vecchia (rotazione, scala e posto dai vertici del cranio: elmi e capelli restano della stessa misura);
2. la differenza, che si spegne lungo il collo (FADE), va sul corpo adattato allo scheletro e, dal punto di superficie più vicino,
   su quello da gioco;
3. salva <uscita>_<versione>.blend e <uscita>_<versione>_mpfb_grezzo.blend accanto agli altri: poi hair_styles.py per i capelli su
   questa testa e skin_body.py --prefix per la pelle, gli occhi e il .glb.
Righe: FACE …
"""
import argparse
import os
import sys

import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from mathutils.interpolate import poly_3d_calc

PROJECT = os.environ.get("FROSTBORN_ROOT", r"Z:\Zzino\Projects\My Projects\frostborn-like")   # un worktree si indica qui
CHAR = os.path.join(PROJECT, "art", "blender", "characters")
BASE = "char_body_base_male"
FADE = (1.535, 1.600)      # altezza sul corpo in piedi: sotto la prima niente cambia, dalla seconda in su tutto


def pairs(text):
    """nome=valore,…; `lr-` davanti a un tratto vale per i due lati (lr-eye-scale-incr)."""
    both = lambda name: ("l-" + name[3:], "r-" + name[3:]) if name.startswith("lr-") else (name,)
    return {n: float(v) for k, v in (p.split("=") for p in text.split(",") if p) for n in both(k)}


def parse():
    p = argparse.ArgumentParser()
    p.add_argument("body", help="versione del corpo di partenza (v09, v10)")
    p.add_argument("name")
    p.add_argument("version")
    p.add_argument("--macros", type=pairs, default={})
    p.add_argument("--targets", type=pairs, default={})
    return p.parse_args(sys.argv[sys.argv.index("--") + 1:])


def shape(obj):
    """Vertici con le shape key mescolate, spazio della mesh."""
    bpy.context.view_layer.update()
    ev = obj.evaluated_get(bpy.context.evaluated_depsgraph_get())
    me = ev.to_mesh()
    co = np.empty(len(me.vertices) * 3)
    me.vertices.foreach_get("co", co)
    ev.to_mesh_clear()
    return co.reshape(-1, 3)


def similarity(a, b):
    """Scala, rotazione e traslazione che portano i punti a sui b."""
    ca, cb = a.mean(0), b.mean(0)
    u, s, vt = np.linalg.svd((b - cb).T @ (a - ca))
    d = np.diag([1, 1, np.sign(np.linalg.det(u @ vt))])
    r = u @ d @ vt
    k = (s * np.diag(d)).sum() / ((a - ca) ** 2).sum()
    return lambda p: (p - ca) @ r.T * k + cb, k


def world(obj, co):
    m = np.array(obj.matrix_world)
    return co @ m[:3, :3].T + m[:3, 3]


def coords(obj):
    co = np.empty(len(obj.data.vertices) * 3)
    obj.data.vertices.foreach_get("co", co)
    return co.reshape(-1, 3)


def push(obj, d):
    """Sposta i vertici di d (metri del mondo)."""
    m = np.linalg.inv(np.array(obj.matrix_world)[:3, :3])
    obj.data.vertices.foreach_set("co", (coords(obj) + d @ m.T).ravel())
    obj.data.update()


def main():
    a = parse()
    from bl_ext.user_default.mpfb.entities.objectproperties import HumanObjectProperties
    from bl_ext.user_default.mpfb.services.locationservice import LocationService
    from bl_ext.user_default.mpfb.services.targetservice import TargetService
    with bpy.data.libraries.load(os.path.join(CHAR, "%s_%s_mpfb_grezzo.blend" % (BASE, a.body)), link=False) as (_, dst):
        dst.objects = ["char_body_mpfb"]
    raw = dst.objects[0]
    bpy.context.scene.collection.objects.link(raw)
    raw.modifiers.clear()
    raw.parent = None
    old = shape(raw)
    for name, value in a.macros.items():
        HumanObjectProperties.set_value(name, value, entity_reference=raw)
    TargetService.reapply_macro_details(raw)
    files = {f.split(".")[0]: os.path.join(d, f) for d, _, fs in os.walk(LocationService.get_mpfb_data("targets")) for f in fs if ".target" in f}
    for name, weight in a.targets.items():
        TargetService.load_target(raw, files[name], weight=weight, name=name)
    new = shape(raw)

    fitted, game = (bpy.data.objects["%s_%s%s" % (BASE, a.body, s)] for s in ("", "_game"))
    n = len(fitted.data.vertices)
    g = fitted.vertex_groups["B-head"].index
    head = np.array([v.index for v in fitted.data.vertices if any(e.group == g and e.weight > .95 for e in v.groups)])
    stand = world(fitted, coords(fitted))
    onto, _ = similarity(old[head], stand[head])                      # grezzo → corpo in piedi
    skull = head[stand[head, 2] > np.percentile(stand[head, 2], 45)]
    settle, k = similarity(new[skull], old[skull])                    # testa nuova sopra la vecchia
    new = settle(new)
    a0, b0 = onto(old), onto(new)
    keep = np.clip((a0[:, 2] - FADE[0]) / (FADE[1] - FADE[0]), 0, 1)
    keep = keep * keep * (3 - 2 * keep)
    move = (b0 - a0) * keep[:, None]
    print("FACE testa nuova scalata di %.3f sulla vecchia; spostamento medio %.1f mm, massimo %.1f mm" % (
        k, 1000 * np.linalg.norm(move[head], axis=1).mean(), 1000 * np.linalg.norm(move[head], axis=1).max()))

    # corpo da gioco: spostamento interpolato dal punto più vicino del corpo pieno
    faces = [tuple(p.vertices) for p in fitted.data.polygons]
    points = [Vector(p) for p in stand]
    tree = BVHTree.FromPolygons(points, faces)
    at = world(game, coords(game))
    step = np.zeros_like(at)
    for i in np.nonzero(at[:, 2] > FADE[0])[0]:
        hit, _, f, _ = tree.find_nearest(Vector(at[i]))
        w = poly_3d_calc([points[j] for j in faces[f]], hit)
        step[i] = sum(move[j] * x for j, x in zip(faces[f], w))
    push(game, step)
    push(fitted, move[:n])
    print("FACE corpo da gioco: %d vertici mossi su %d" % ((np.linalg.norm(step, axis=1) > 1e-5).sum(), len(at)))

    # forma grezza nuova, senza comandi: skin_body.py ci adatta occhi, sopracciglia e ciglia
    raw.shape_key_clear()
    raw.data.vertices.foreach_set("co", (old + (new - old) * keep[:, None]).ravel())
    raw.data.update()
    out = os.path.join(CHAR, "%s_%s" % (a.name, a.version))
    raw.name = "char_body_mpfb"
    bpy.data.libraries.write(out + "_mpfb_grezzo.blend", {raw}, fake_user=True)
    bpy.data.objects.remove(raw)
    for obj, end in ((fitted, ""), (game, "_game")):
        obj.name = obj.data.name = "%s_%s%s" % (a.name, a.version, end)
    for obj in [o for o in bpy.data.objects if o.name.startswith(BASE)]:
        bpy.data.objects.remove(obj)
    bpy.ops.wm.save_as_mainfile(filepath=out + ".blend", copy=True)
    print("FACE → %s.blend" % out)


main()
