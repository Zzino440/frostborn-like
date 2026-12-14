"""Riduce un .glb di Meshy multi-vista (milioni di triangoli, ciocche di pelo scolpite) a un numero di triangoli da gioco,
prima di meshy_rigid_place.py. Collassa in un passo (Decimate) e salva un .glb. Con ~8 milioni di triangoli: minuti.

  blender.exe --background --factory-startup --python tools/blender/meshy_decimate.py -- <in.glb> <out.glb> --tris 2500 [--voxel 0.012] [--smooth 4]
--voxel: prima rifà la superficie a voxel (lato = frazione della misura più grande) e la liscia: le ciocche di pelo
         scolpite da Meshy, ridotte direttamente, diventano schegge.
"""
import sys

import bpy

args = sys.argv[sys.argv.index("--") + 1:]
src, dst = args[0], args[1]
target = int(args[args.index("--tris") + 1]) if "--tris" in args else 2500
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
bpy.ops.object.select_all(action="DESELECT")
for o in meshes:
    o.select_set(True)
bpy.context.view_layer.objects.active = meshes[0]
if len(meshes) > 1:
    bpy.ops.object.join()
ob = bpy.context.view_layer.objects.active


def tris():
    return sum(len(p.vertices) - 2 for p in ob.data.polygons)


# un passo solo: con milioni di triangoli unire i doppi o dimezzare a scalini supera i 10 minuti
print("DECIMATE da", tris(), flush=True)
if "--voxel" in args:  # ciocche scolpite: ridotte diventano schegge; prima si fondono in una superficie liscia
    voxel = float(args[args.index("--voxel") + 1]) * max(ob.dimensions)  # frazione della misura più grande
    mod = ob.modifiers.new("pre", "DECIMATE")
    mod.ratio = min(1.0, 300000 / tris())
    bpy.ops.object.modifier_apply(modifier=mod.name)
    mod = ob.modifiers.new("vox", "REMESH")
    mod.mode, mod.voxel_size = "VOXEL", voxel
    bpy.ops.object.modifier_apply(modifier=mod.name)
    mod = ob.modifiers.new("smooth", "SMOOTH")
    mod.iterations = int(args[args.index("--smooth") + 1]) if "--smooth" in args else 4
    bpy.ops.object.modifier_apply(modifier=mod.name)
    print("DECIMATE voxel", round(voxel, 4), "->", tris(), flush=True)
while tris() > target * 1.05:
    mod = ob.modifiers.new("dec", "DECIMATE")
    mod.ratio = target / tris()
    bpy.ops.object.modifier_apply(modifier=mod.name)
    print("DECIMATE", tris(), flush=True)
bpy.ops.export_scene.gltf(filepath=dst, export_format="GLB", use_selection=False)
print("DECIMATE fatto", tris(), "->", dst)
