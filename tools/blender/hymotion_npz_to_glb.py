"""Converte un movimento di HY-Motion (.npz del nodo "HY-Motion Save NPZ") in un .glb con scheletro e animazione,
da importare in Godot come AnimationLibrary con il retarget sul profilo umanoide
(BoneMap: assets/characters/human/animations/hymotion_bone_map.tres).

blender.exe --background --factory-startup --python tools/blender/hymotion_npz_to_glb.py -- <in.npz> <out.glb> <nome_clip> [durata_s]

Lo scheletro è quello SMPL di HY-Motion (22 ossa, T-pose, metri): ogni osso ha in riposo la rotazione identità,
così le rotazioni locali del .npz si applicano così come sono. Sotto le ossa c'è una mesh minuscola solo perché
il glTF abbia uno skin (senza, Godot non crea lo Skeleton3D). Il bacino resta sul posto: si toglie lo spostamento
orizzontale del primo fotogramma, si tiene quello verticale.
Con durata_s il movimento si accelera (o rallenta) in modo uniforme fino a quella durata: stesse pose, tempi più corti.
"""
import sys

import bpy
import numpy as np
from mathutils import Matrix, Vector

# Nome, genitore, posizione di riposo (SMPL: +Y su, +Z avanti, +X sinistra del personaggio), da assets/dump_wooden.
JOINTS = [
    ("Pelvis", -1, (-0.002, -0.191, 0.028)),
    ("L_Hip", 0, (0.081, -0.281, 0.025)),
    ("R_Hip", 0, (-0.081, -0.281, 0.025)),
    ("Spine1", 0, (0.0, -0.097, 0.032)),
    ("L_Knee", 1, (0.100, -0.658, 0.015)),
    ("R_Knee", 2, (-0.098, -0.658, 0.015)),
    ("Spine2", 3, (0.0, 0.026, 0.029)),
    ("L_Ankle", 4, (0.101, -1.056, -0.037)),
    ("R_Ankle", 5, (-0.097, -1.056, -0.037)),
    ("Spine3", 6, (0.0, 0.106, 0.005)),
    ("L_Foot", 7, (0.114, -1.128, 0.105)),
    ("R_Foot", 8, (-0.109, -1.128, 0.105)),
    ("Neck", 9, (0.0, 0.302, -0.015)),
    ("L_Collar", 9, (0.055, 0.225, -0.020)),
    ("R_Collar", 9, (-0.055, 0.225, -0.020)),
    ("Head", 12, (0.0, 0.398, -0.016)),
    ("L_Shoulder", 13, (0.165, 0.237, -0.017)),
    ("R_Shoulder", 14, (-0.165, 0.237, -0.017)),
    ("L_Elbow", 16, (0.433, 0.249, -0.030)),
    ("R_Elbow", 17, (-0.433, 0.249, -0.030)),
    ("L_Wrist", 18, (0.702, 0.253, -0.043)),
    ("R_Wrist", 19, (-0.702, 0.253, -0.043)),
]
FPS = 30
GROUND = 1.128          # i piedi a riposo stanno a -1,128: si alza lo scheletro perché poggino a terra
C = np.array([[1, 0, 0], [0, 0, -1], [0, 1, 0]], dtype=np.float64)   # SMPL (Y su) → Blender (Z su)


def rot6d_to_matrix(x):
    """Come hymotion/utils/geometry.py: le due colonne ortonormalizzate, la terza è il loro prodotto vettoriale."""
    x = x.reshape(*x.shape[:-1], 3, 2)
    a1, a2 = x[..., 0], x[..., 1]
    b1 = a1 / np.linalg.norm(a1, axis=-1, keepdims=True)
    b2 = a2 - np.sum(b1 * a2, axis=-1, keepdims=True) * b1
    b2 /= np.linalg.norm(b2, axis=-1, keepdims=True)
    return np.stack((b1, b2, np.cross(b1, b2)), axis=-1)


def main(npz_path, glb_path, clip_name, length=None):
    data = np.load(npz_path)
    rots = rot6d_to_matrix(data["rot6d"].astype(np.float64))      # (frame, 22, 3, 3) locali al genitore
    transl = data["transl"].astype(np.float64)                    # (frame, 3)
    offset = transl - np.array([transl[0, 0], GROUND, transl[0, 2]])
    frames = rots.shape[0]
    step = 1.0 if length is None else length * FPS / (frames - 1)   # fotogrammi della scena per fotogramma del .npz
    last = round((frames - 1) * step)

    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.fps = FPS
    scene.frame_start, scene.frame_end = 0, last

    arm_data = bpy.data.armatures.new("Armature")
    arm = bpy.data.objects.new("Armature", arm_data)
    scene.collection.objects.link(arm)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT")
    heads = []
    for name, parent, pos in JOINTS:
        bone = arm_data.edit_bones.new(name)
        head = Vector(C @ (np.array(pos) + [0, GROUND, 0]))
        bone.head, bone.tail, bone.roll = head, head + Vector((0, 0.05, 0)), 0.0   # lungo +Y, roll 0 = riposo identità
        if parent >= 0:
            bone.parent = arm_data.edit_bones[JOINTS[parent][0]]
        heads.append(head)
    bpy.ops.object.mode_set(mode="OBJECT")

    # Mesh minima: un tetraedro di 1 cm per osso, legato a quell'osso.
    verts, faces = [], []
    for head in heads:
        base = len(verts)
        verts += [head + Vector(d) for d in ((0.01, 0, 0), (-0.01, 0, 0), (0, 0.01, 0), (0, 0, 0.01))]
        faces += [(base, base + 1, base + 2), (base, base + 1, base + 3), (base, base + 2, base + 3), (base + 1, base + 2, base + 3)]
    mesh = bpy.data.meshes.new("SkinProxy")
    mesh.from_pydata([tuple(v) for v in verts], [], faces)
    proxy = bpy.data.objects.new("SkinProxy", mesh)
    scene.collection.objects.link(proxy)
    proxy.parent = arm
    for i, (name, _, _) in enumerate(JOINTS):
        proxy.vertex_groups.new(name=name).add(list(range(i * 4, i * 4 + 4)), 1.0, "REPLACE")
    proxy.modifiers.new("Armature", "ARMATURE").object = arm

    action = bpy.data.actions.new(clip_name)
    arm.animation_data_create().action = action
    previous = {}
    for f in range(frames):
        for j, (name, _, _) in enumerate(JOINTS):
            pb = arm.pose.bones[name]
            pb.rotation_mode = "QUATERNION"
            q = Matrix((C @ rots[f, j] @ C.T).tolist()).to_quaternion()
            if name in previous and previous[name].dot(q) < 0:   # niente salti di segno tra un fotogramma e l'altro
                q.negate()
            previous[name] = q
            pb.rotation_quaternion = q
            pb.keyframe_insert("rotation_quaternion", frame=f * step)
            if j == 0:
                pb.location = Vector(C @ offset[f])
                pb.keyframe_insert("location", frame=f * step)

    bpy.ops.export_scene.gltf(filepath=glb_path, export_format="GLB", export_animations=True, export_skins=True,
                              export_force_sampling=True, export_materials="NONE")
    print(f"HYMOTION_GLB {glb_path} frames={last + 1} fps={FPS} length={last / FPS:.2f}s clip={clip_name}")


if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--") + 1:]
    main(args[0], args[1], args[2], float(args[3]) if len(args) > 3 else None)
