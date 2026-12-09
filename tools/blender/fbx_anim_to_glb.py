"""Converte un'animazione .fbx senza mesh (pacchetti "Human …" in HUMAN PACK/) in un .glb con scheletro e clip,
da importare in Godot come AnimationLibrary con il retarget sul profilo umanoide
(BoneMap: assets/characters/human/animations/humanpack_bone_map.tres).

blender.exe --background --factory-startup --python tools/blender/fbx_anim_to_glb.py -- <in.fbx> <out.glb> <nome_clip> [sinistra_max_m]

sinistra_max_m (clip a due mani: Mining, TreeChopping…): le clip sono fatte per manici lunghi, con la destra sul punto
B-handProp.R e la sinistra che scorre da 0,41 m a 0,035 m più su, verso la testa dell'attrezzo. Sui nostri manici, più
corti, la corsa della sinistra si accorcia a 0,035…sinistra_max_m e il braccio sinistro si ricalcola con l'IK.

Sotto le ossa c'è una mesh minuscola solo perché il glTF abbia uno skin (senza, Godot non crea lo Skeleton3D).
"""
import sys

import bpy
from mathutils import Vector

args = sys.argv[sys.argv.index("--") + 1:]
src, out, clip = args[:3]
left_max = float(args[3]) if len(args) > 3 else 0.0
LEFT_MIN, LEFT_TOP = 0.035, 0.411      # corsa della sinistra lungo il manico nelle clip del pacchetto (m dal punto della destra)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=src)
scene = bpy.context.scene
arm = next(o for o in scene.objects if o.type == "ARMATURE")
action = arm.animation_data.action
action.name = clip
# "Human Basic Motions" anima l'osso radice (B-root ruotato di -90° e scalato ×100, compensando la rotazione dell'oggetto):
# il retarget in Godot porterebbe quella traccia sul Root del corpo. Senza le sue chiavi e senza la rotazione dell'oggetto
# (anche lei animata) il B-root resta a riposo e il personaggio in piedi, come nei .fbx di "Human Crafting Animations".
root_bone = next(b.name for b in arm.data.bones if b.parent is None)
from bpy_extras import anim_utils
channelbag = anim_utils.action_get_channelbag_for_slot(action, arm.animation_data.action_slot)
root_curves = [fc for fc in channelbag.fcurves if fc.data_path.startswith(f'pose.bones["{root_bone}"]')]
if any(fc.data_path.endswith("scale") and fc.evaluate(0) > 10 for fc in root_curves):
    root_curves += [fc for fc in channelbag.fcurves if fc.data_path == "rotation_euler"]
    arm.rotation_euler = (0, 0, 0)
for fc in root_curves:
    channelbag.fcurves.remove(fc)
arm.pose.bones[root_bone].matrix_basis.identity()
scene.frame_start, scene.frame_end = int(action.frame_range[0]), int(action.frame_range[1])

if left_max:
    world, pb = arm.matrix_world, arm.pose.bones
    target = bpy.data.objects.new("IK_hand_L", None)
    scene.collection.objects.link(target)
    moved = 0.0
    for f in range(scene.frame_start, scene.frame_end + 1):
        scene.frame_set(f)
        prop_r, prop_l = world @ pb["B-handProp.R"].matrix, (world @ pb["B-handProp.L"].matrix).translation
        axis = prop_r.col[1].xyz.normalized()
        along = (prop_l - prop_r.translation).dot(axis)
        aside = (prop_l - prop_r.translation - axis * along).length
        grip = min(max((0.25 - aside) / 0.23, 0.0), 1.0)      # 1 con la mano sul manico, 0 quando è lontana (presa e rilascio)
        clamped = min(max(along, LEFT_MIN), LEFT_TOP)
        shift = (LEFT_MIN + (clamped - LEFT_MIN) * (left_max - LEFT_MIN) / (LEFT_TOP - LEFT_MIN) - clamped) * grip
        moved = max(moved, abs(shift))
        hand = world @ pb["B-hand.L"].matrix
        hand.translation += axis * shift
        target.matrix_world = hand
        for path in ("location", "rotation_euler", "scale"):
            target.keyframe_insert(path, frame=f)
    ik = pb["B-forearm.L"].constraints.new("IK")
    ik.target, ik.chain_count, ik.use_stretch = target, 2, False
    pb["B-hand.L"].constraints.new("COPY_ROTATION").target = target
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="POSE")
    bpy.ops.pose.select_all(action="DESELECT")
    for name in ("B-upperArm.L", "B-forearm.L", "B-hand.L"):
        pb[name].select = True
    bpy.ops.nla.bake(frame_start=scene.frame_start, frame_end=scene.frame_end, only_selected=True, visual_keying=True,
                     clear_constraints=True, use_current_action=True, bake_types={"POSE"})
    bpy.ops.object.mode_set(mode="OBJECT")
    worst = 0.0
    for f in range(scene.frame_start, scene.frame_end + 1):
        scene.frame_set(f)
        worst = max(worst, ((world @ pb["B-hand.L"].matrix).translation - target.matrix_world.translation).length)
    bpy.data.objects.remove(target, do_unlink=True)
    print(f"LEFT_HAND spostata fino a {moved:.3f} m lungo il manico, scarto dall'IK {worst:.4f} m")

verts, faces = [], []
for bone in arm.data.bones:
    base = len(verts)
    verts += [bone.head_local + Vector(d) for d in ((1, 0, 0), (-1, 0, 0), (0, 1, 0), (0, 0, 1))]
    faces += [(base, base + 1, base + 2), (base, base + 1, base + 3), (base, base + 2, base + 3), (base + 1, base + 2, base + 3)]
mesh = bpy.data.meshes.new("SkinProxy")
mesh.from_pydata([tuple(v) for v in verts], [], faces)
proxy = bpy.data.objects.new("SkinProxy", mesh)
scene.collection.objects.link(proxy)
proxy.parent = arm
for i, bone in enumerate(arm.data.bones):
    proxy.vertex_groups.new(name=bone.name).add(list(range(i * 4, i * 4 + 4)), 1.0, "REPLACE")
proxy.modifiers.new("Armature", "ARMATURE").object = arm

bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_animations=True, export_skins=True,
                          export_force_sampling=True, export_materials="NONE")
print(f"FBX_GLB {out} clip={clip} frames={scene.frame_end - scene.frame_start + 1} fps={scene.render.fps}")
