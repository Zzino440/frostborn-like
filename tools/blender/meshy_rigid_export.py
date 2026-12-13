"""Esporta un pezzo rigido da Meshy dopo il ritocco a mano (seguito di meshy_rigid_place.py).

Dal .blend del ritocco: applica la trasformazione, UV a isole, tutto il pezzo con peso 1 su un osso solo, modificatore
Armature, materiale con un'immagine grigia del colore (poi UltraTex) ed export .glb con l'armatura.

  blender.exe --background <fit.blend> --python tools/blender/meshy_rigid_export.py -- <nome> <out.glb> --bone B-head
"""
import math
import os
import sys

import bpy

args = sys.argv[sys.argv.index("--") + 1:]
name, out = args[0], os.path.abspath(args[1])
bone = args[args.index("--bone") + 1] if "--bone" in args else "B-head"

arm = bpy.data.objects["Armature"]
arm.data.pose_position = "REST"
obj = bpy.data.objects[name]
bpy.ops.object.select_all(action="DESELECT")
obj.select_set(True); bpy.context.view_layer.objects.active = obj
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
bpy.ops.mesh.normals_make_consistent(inside=False); bpy.ops.mesh.faces_shade_smooth()
bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=0.0, correct_aspect=True)
bpy.ops.uv.average_islands_scale(); bpy.ops.uv.pack_islands(rotate=True, margin=0.006)
bpy.ops.object.mode_set(mode="OBJECT")

obj.vertex_groups.clear()
vg = obj.vertex_groups.new(name=bone)
vg.add(range(len(obj.data.vertices)), 1.0, "REPLACE")
print("RIGID %d vertici, tutti su %s con peso 1" % (len(obj.data.vertices), bone))

img = bpy.data.images.new(name + "_color", 1024, 1024); img.pixels[:] = [0.5, 0.5, 0.5, 1.0] * (1024 * 1024)
img.filepath_raw = out[:-4] + "_color.png"; img.file_format = "PNG"; img.save()
mat = bpy.data.materials.new(name); mat.use_nodes = True
nt = mat.node_tree; bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
tex = nt.nodes.new("ShaderNodeTexImage"); tex.image = img
nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
obj.data.materials.clear(); obj.data.materials.append(mat)

obj.parent = arm; obj.matrix_parent_inverse = arm.matrix_world.inverted()
obj.modifiers.new("Armature", "ARMATURE").object = arm
print("RIGID %s: %d triangoli" % (name, sum(len(p.vertices) - 2 for p in obj.data.polygons)))
bpy.ops.object.select_all(action="DESELECT")
arm.select_set(True); obj.select_set(True); bpy.context.view_layer.objects.active = arm
os.makedirs(os.path.dirname(out), exist_ok=True)
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", use_selection=True, export_animations=False,
                          export_skins=True, export_yup=True)
bpy.ops.wm.save_as_mainfile(filepath=out[:-4] + ".blend", copy=True)
print("RIGID ->", out)
