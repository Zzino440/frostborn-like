"""Mette i calci di kick_poses.py sullo scheletro del corpo v10 e li esporta.

blender.exe --background --factory-startup --python tools/blender/kicks/build_kicks.py -- [--viewer=<cartella>] [--wear=explorer]

Senza opzioni scrive art/animations/kicks/char_kicks_v01.glb: solo scheletro e tre clip a 60 fps, col movimento in avanti sul bacino.
--viewer scrive anche quello che serve per guardarli nel browser: PG vestito, manichino e pagina (vedi README.md).
Stampa piedi e bacino all'impatto, piu' basso punto dei piedi e scatto massimo fra i fotogrammi; esce con errore se un controllo non passa.
"""
import glob
import os
import shutil
import sys

import bpy
import numpy as np
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
sys.path.insert(0, HERE)
import kick_poses as kp

args = dict(a.lstrip("-").split("=", 1) for a in (sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []))
ASSETS = os.path.join(ROOT, "assets")
OUT = os.path.join(ROOT, "art", "animations", "kicks", "char_kicks_v01.glb")
WEAR = args.get("wear", "explorer")
MAX_JERK = 40.0     # gradi per fotogramma al quadrato: oltre e' un osso che si ribalta, non un colpo veloce
MIN_FOOT = 0.04     # m, altezza minima di caviglia e dita (a riposo 0,074 e 0,069)


def load(path, arm):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=path)
    new = set(bpy.data.objects) - before
    own = next(o for o in new if o.type == "ARMATURE")
    for o in list(new):
        if o.name.startswith("Icosphere"):
            bpy.data.objects.remove(o)
        elif o.type == "MESH" and arm:
            m = o.matrix_world.copy()
            o.parent = arm
            o.matrix_world = m
            for md in o.modifiers:
                if md.type == "ARMATURE":
                    md.object = arm
    if arm:
        bpy.data.objects.remove(own)
    return arm or own


def fist(name, rest):
    """Pugno chiuso: dita attorno alle nocche, pollice sopra."""
    s = 1 if name.endswith(".L") else -1
    if "thumb" not in name.lower():
        r = kp.rot([0, 1, 0], s * 72)
    elif "01" in name:
        r = kp.rot([0, 0, 1], s * 22) @ kp.rot([1, 0, 0], 50)
    else:
        r = kp.rot([0, 0, 1], s * 42)
    return Matrix((rest.T @ r @ rest).tolist()).to_quaternion()


bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.render.fps = kp.FPS
arm = load(os.path.join(ASSETS, "characters/human/body/char_body_base_male_model_v10.glb"), None)
MW = arm.matrix_world.copy()
RW = MW.to_quaternion().to_matrix()
bones = list(arm.data.bones)
REST = {b.name: np.array(RW @ b.matrix_local.to_3x3().normalized()) for b in bones}
J = {b.name: np.array(MW @ b.head_local) for b in bones}
fingers = [b.name for b in bones if "Prop" not in b.name and any(p.name.startswith("B-hand.") for p in b.parent_recursive)]
arm.animation_data_clear()
arm.animation_data_create()
for pb in arm.pose.bones:
    pb.rotation_mode = "QUATERNION"

bad = []
for name, k in kp.K.items():
    ts, D, pos = kp.solve(name, J)
    act = bpy.data.actions.new(name)
    act.use_fake_user = True
    arm.animation_data.action = act
    last, spins = {}, {}
    for i in range(len(ts)):
        for b in bones:
            if b.name not in D:
                continue
            p = b.parent
            while p and p.name not in D:
                p = p.parent
            up = D[p.name][i] if p else np.eye(3)
            r = REST[b.name]
            q = Matrix((r.T @ up.T @ D[b.name][i] @ r).tolist()).to_quaternion()
            if b.name in last:
                if last[b.name].dot(q) < 0:
                    q.negate()
                spins.setdefault(b.name, []).append(np.degrees(2 * np.arccos(min(1.0, abs(last[b.name].dot(q))))))
            last[b.name] = q
            pb = arm.pose.bones[b.name]
            pb.rotation_quaternion = q
            pb.keyframe_insert("rotation_quaternion", frame=i)
            if b.name == "B-hips":
                pb.location = (MW.to_3x3() @ b.matrix_local.to_3x3()).inverted() @ Vector(pos[i].tolist())
                pb.keyframe_insert("location", frame=i)
        if i == 0:
            for f in fingers:
                arm.pose.bones[f].rotation_quaternion = fist(f, REST[f])
                arm.pose.bones[f].keyframe_insert("rotation_quaternion", frame=0)
    low = 9.0
    at = lambda b: np.array(MW @ arm.pose.bones[b].head)
    for i in range(len(ts)):
        scene.frame_set(i)
        low = min(low, *(at("B-foot." + s)[2] for s in "LR"), *(at("B-toe." + s)[2] + .06 for s in "LR"))
        if i == round(k["imp"] * kp.FPS):
            print("KICKS", name, "impatto %.2f s" % k["imp"], "piede destro", at("B-foot.R").round(2), "bacino", at("B-hips").round(2))
    jerk, bone = max((np.abs(np.diff(v)).max(), b) for b, v in spins.items())
    print("KICKS", name, "%.2f s" % ts[-1], "piede piu' basso %.3f m" % low, "scatto %.1f (%s)" % (jerk, bone))
    if jerk > MAX_JERK or low < MIN_FOOT:
        bad.append(name)

arm.animation_data.action = bpy.data.actions[next(iter(kp.K))]
common = dict(export_animations=True, export_animation_mode="ACTIONS", export_force_sampling=True, export_optimize_animation_size=True)

if "viewer" in args:
    out = args["viewer"]
    os.makedirs(out, exist_ok=True)
    load(os.path.join(ASSETS, "characters/human/hair/char_hair_short_model_v04.glb"), arm)
    load(os.path.join(ASSETS, "characters/human/beard/char_beard_boxed_model_v04.glb"), arm)
    for g in sorted(glob.glob(os.path.join(ASSETS, "items/wear", WEAR, "*_male_model_v01.glb"))):
        if "helmet" not in g:
            load(g, arm)
    for o in list(bpy.data.objects):
        if o.name.startswith("body_") and o.name not in ("body_head", "body_hands"):
            bpy.data.objects.remove(o)
    for im in bpy.data.images:
        if max(im.size) > 1024:
            f = 1024 / max(im.size)
            im.scale(int(im.size[0] * f), int(im.size[1] * f))
    bpy.ops.export_scene.gltf(filepath=os.path.join(out, "pg.glb"), export_image_format="JPEG", export_jpeg_quality=82, **common)
    shutil.copy(os.path.join(ASSETS, "environment/props/training_dummy/prop_training_dummy_base_model_v01.glb"), os.path.join(out, "dummy.glb"))
    shutil.copy(os.path.join(HERE, "viewer", "index.html"), out)

# solo scheletro e clip: una mesh minuscola perche' il glTF abbia uno skin (senza, Godot non crea lo Skeleton3D)
for o in list(bpy.data.objects):
    if o.type == "MESH":
        bpy.data.objects.remove(o)
me = bpy.data.meshes.new("skin")
me.from_pydata([(0, 0, 0), (.001, 0, 0), (0, .001, 0)], [], [(0, 1, 2)])
ob = bpy.data.objects.new("skin", me)
scene.collection.objects.link(ob)
ob.parent = arm
ob.vertex_groups.new(name="B-hips").add([0, 1, 2], 1.0, "REPLACE")
ob.modifiers.new("arm", "ARMATURE").object = arm
os.makedirs(os.path.dirname(OUT), exist_ok=True)
bpy.ops.export_scene.gltf(filepath=OUT, **common)
print("KICKS", "ERRORE: " + ", ".join(bad) if bad else "ok", OUT)
sys.exit(1 if bad else 0)
