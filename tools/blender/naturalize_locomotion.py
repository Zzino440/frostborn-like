"""Rende più naturale una clip di camminata o corsa dei pacchetti "Human …" sullo scheletro del manichino (ossa B-…).

Scelte dell'utente (2026-12-09) sulla corsa Run01: le braccia «volavano» avanti e indietro, i gomiti erano troppo larghi
e le gambe troppo leggere. La clip originale non si tocca: si lavora su una copia `<nome>_naturale`.

Dentro Blender, con lo scheletro `Armature` e l'azione originale già caricata:

    exec(open("tools/blender/naturalize_locomotion.py").read()); naturalize("Run01", **RUN)

- swing: quanto resta dell'oscillazione (1 = originale) di braccia, mani e busto attorno alla loro posa media;
- elbows_in_deg: gradi di cui il braccio ruota verso il fianco (gomiti più chiusi);
- hips_drop, hips_bob: bacino più basso (m) e quanto resta del suo rimbalzo; le gambe si ricalcolano con l'IK sugli
  stessi appoggi dei piedi, quindi il passo non scivola e le ginocchia si piegano di più;
- stride: lunghezza della falcata (1 = originale). Con la velocità di riproduzione di tools/godot/bake_locomotion.gd
  (PLAYBACK) decide a che velocità la clip non scivola: la corsa deve dare la velocità del PG (player.gd `speed`),
  così in gioco si vede la corsa pura e non un misto con la camminata (2026-12-12).

Senza aprire Blender (rifà l'azione, la salva nel .blend e la esporta dove la legge bake_locomotion.gd):

    blender.exe --background art/blender/characters/<corpo>.blend --python tools/blender/naturalize_locomotion.py -- run
"""
import sys

import math

import bpy
from bpy_extras import anim_utils
from mathutils import Matrix

RUN = dict(swing={"B-shoulder": 0.6, "B-upperArm": 0.55, "B-forearm": 0.6, "B-hand": 0.7, "B-chest": 1.0, "B-spine": 1.0},
           elbows_in_deg=13, hips_drop=0.035, hips_bob=0.85, stride=0.874)  # v07: 0,915; v09 (gambe più lunghe): 0,874 per 3,2 m/s
WALK = dict(swing={"B-shoulder": 0.7, "B-upperArm": 0.7, "B-forearm": 0.7, "B-hand": 0.8, "B-chest": 0.85, "B-spine": 0.9},
            elbows_in_deg=8, hips_drop=0.02, hips_bob=0.8)
LEGS = ("B-thigh.L", "B-shin.L", "B-foot.L", "B-thigh.R", "B-shin.R", "B-foot.R")


def naturalize(action_name, swing, elbows_in_deg, hips_drop, hips_bob, stride=1.0, armature="Armature"):
    arm = bpy.data.objects[armature]
    scene = bpy.context.scene
    old = bpy.data.actions.get(action_name + "_naturale")
    if old:
        bpy.data.actions.remove(old)
    act = bpy.data.actions[action_name].copy()
    act.name = action_name + "_naturale"
    act.use_fake_user = True
    arm.animation_data.action = act
    arm.animation_data.action_slot = act.slots[0]
    f0, f1 = int(act.frame_range[0]), int(act.frame_range[1])
    frames = range(f0, f1 + 1)
    world, inv = arm.matrix_world, arm.matrix_world.inverted()

    # 1) Oscillazione di braccia e busto ridotta attorno alla posa media
    for fc in anim_utils.action_get_channelbag_for_slot(act, act.slots[0]).fcurves:
        if not fc.data_path.endswith("rotation_quaternion"):
            continue
        bone = fc.data_path.split('"')[1]
        keep = next((v for p, v in swing.items() if bone == p or bone.startswith(p + ".")), None)
        if keep is None:
            continue
        mean = sum(k.co[1] for k in fc.keyframe_points) / len(fc.keyframe_points)
        for k in fc.keyframe_points:
            delta = (mean + (k.co[1] - mean) * keep) - k.co[1]
            k.co[1] += delta
            k.handle_left[1] += delta
            k.handle_right[1] += delta
        fc.update()

    # 2) Gomiti verso i fianchi: il braccio ruota attorno all'asse avanti-dietro passante per la spalla
    for f in frames:
        scene.frame_set(f)
        for side, sign in ((".L", 1), (".R", -1)):
            pb = arm.pose.bones["B-upperArm" + side]
            m = world @ pb.matrix
            p = m.translation.copy()
            pb.matrix = inv @ (Matrix.Translation(p) @ Matrix.Rotation(sign * math.radians(elbows_in_deg), 4, "Y") @ Matrix.Translation(-p) @ m)
            pb.keyframe_insert("rotation_quaternion", frame=f)

    # 3) Bacino più basso e con meno rimbalzo, gambe ricalcolate sugli stessi appoggi
    rec = {}
    for f in frames:
        scene.frame_set(f)
        rec[f] = {n: (world @ arm.pose.bones[n].matrix).copy() for n in ("B-foot.L", "B-foot.R", "B-hips")}
    mean_z = sum(rec[f]["B-hips"].translation.z for f in frames) / len(frames)
    # Falcata: la distanza avanti-dietro dei piedi dal bacino (l'asse orizzontale su cui si muovono di più) × stride
    reach = [max(abs(rec[f][n].translation[a] - rec[f]["B-hips"].translation[a]) for f in frames for n in ("B-foot.L", "B-foot.R")) for a in (0, 1)]
    fwd = reach.index(max(reach))
    for f in frames:
        for n in ("B-foot.L", "B-foot.R"):
            rec[f][n].translation[fwd] = rec[f]["B-hips"].translation[fwd] + (rec[f][n].translation[fwd] - rec[f]["B-hips"].translation[fwd]) * stride
    targets = {}
    for n in ("B-foot.L", "B-foot.R"):
        empty = bpy.data.objects.new("IK_" + n, None)
        scene.collection.objects.link(empty)
        for f in frames:
            empty.matrix_world = rec[f][n]
            for path in ("location", "rotation_euler", "scale"):
                empty.keyframe_insert(path, frame=f)
        targets[n] = empty
    hips = arm.pose.bones["B-hips"]
    for f in frames:
        scene.frame_set(f)
        m = rec[f]["B-hips"].copy()
        m.translation.z = mean_z - hips_drop + (m.translation.z - mean_z) * hips_bob
        hips.matrix = inv @ m
        hips.keyframe_insert("location", frame=f)
        hips.keyframe_insert("rotation_quaternion", frame=f)
    for side in (".L", ".R"):
        ik = arm.pose.bones["B-shin" + side].constraints.new("IK")
        ik.target, ik.chain_count, ik.use_stretch = targets["B-foot" + side], 2, False
        arm.pose.bones["B-foot" + side].constraints.new("COPY_ROTATION").target = targets["B-foot" + side]
    slip = 0.0
    for f in frames:
        scene.frame_set(f)
        for n in ("B-foot.L", "B-foot.R"):
            slip = max(slip, ((world @ arm.pose.bones[n].matrix).translation - rec[f][n].translation).length)
    bpy.ops.object.select_all(action="DESELECT")
    arm.select_set(True)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="POSE")
    bpy.ops.pose.select_all(action="DESELECT")
    for n in LEGS:
        arm.pose.bones[n].select = True
    bpy.ops.nla.bake(frame_start=f0, frame_end=f1, only_selected=True, visual_keying=True, clear_constraints=True, use_current_action=True, bake_types={"POSE"})
    bpy.ops.object.mode_set(mode="OBJECT")
    for empty in targets.values():
        bpy.data.objects.remove(empty, do_unlink=True)
    print("NATURALE %s: fotogrammi %d-%d, scarto massimo dei piedi %.4f m" % (act.name, f0, f1, slip))
    return act


def load_action(fbx_path, name, armature="Armature"):
    """Carica l'animazione di un .fbx del pacchetto come azione `name` sullo scheletro della scena."""
    before = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=fbx_path)
    new = [o for o in bpy.data.objects if o not in before]
    act = next(o for o in new if o.type == "ARMATURE").animation_data.action
    act.name = name
    act.use_fake_user = True
    for o in new:
        bpy.data.objects.remove(o, do_unlink=True)
    arm = bpy.data.objects[armature]
    arm.animation_data.action = act
    arm.animation_data.action_slot = act.slots[0]
    return act


def export_action(action, out, mesh="char_body_base_male_game", armature="Armature"):
    """Esporta scheletro + azione in un .glb (con una mesh, perché il glTF abbia lo skin e Godot crei lo Skeleton3D)."""
    arm = bpy.data.objects[armature]
    arm.animation_data.action = action
    arm.animation_data.action_slot = action.slots[0]
    scene = bpy.context.scene
    scene.frame_start, scene.frame_end = int(action.frame_range[0]), int(action.frame_range[1])
    bpy.ops.object.select_all(action="DESELECT")
    for o in (arm, bpy.data.objects[mesh]):
        o.hide_set(False)
        o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", use_selection=True, export_animations=True, export_skins=True,
                              export_animation_mode="ACTIVE_ACTIONS", export_force_sampling=True, export_materials="NONE")
    print("ESPORTATA %s -> %s" % (action.name, out))


if "--" in sys.argv:
    for which in sys.argv[sys.argv.index("--") + 1:]:
        source, values = {"run": ("Run01", RUN), "walk": ("Walk01", WALK)}[which]
        export_action(naturalize(source, **values), "playground/sandbox/anim_candidates/locomotion/humanpack_%s.glb" % source.lower())
    bpy.ops.wm.save_mainfile()
