"""Converte un'animazione .fbx senza mesh (pacchetti "Human …" in HUMAN PACK/) in un .glb con scheletro e clip,
da importare in Godot come AnimationLibrary con il retarget sul profilo umanoide
(BoneMap: assets/characters/human/animations/humanpack_bone_map.tres).

blender.exe --background --factory-startup --python tools/blender/fbx_anim_to_glb.py -- <in.fbx> <out.glb> <nome_clip>

Sotto le ossa c'è una mesh minuscola solo perché il glTF abbia uno skin (senza, Godot non crea lo Skeleton3D).
"""
import sys

import bpy
from mathutils import Vector

src, out, clip = sys.argv[sys.argv.index("--") + 1:][:3]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=src)
scene = bpy.context.scene
arm = next(o for o in scene.objects if o.type == "ARMATURE")
action = arm.animation_data.action
action.name = clip
scene.frame_start, scene.frame_end = int(action.frame_range[0]), int(action.frame_range[1])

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
