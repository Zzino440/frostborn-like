"""Accorcia un pezzo rigido posato (meshy_rigid_place.py) tagliando tutto sotto una quota e arrotonda le punte del
taglio: lisciatura dei vertici a meno di --round metri sopra la quota. Salva il .blend; poi meshy_rigid_export.py.

  blender.exe --background <fit.blend> --python tools/blender/rigid_trim.py -- wear_<capo>_<outfit> --cut <z m> [--round 0.03]

Quote in metri sul corpo v07 a riposo (world z). Cappuccio `berserker`: falde a 1,53 (prima 1,505: in corsa toccavano
il petto nudo).
"""
import sys

import bmesh
import bpy
from mathutils import Vector

args = sys.argv[sys.argv.index("--") + 1:]
name = args[0]
cut = float(args[args.index("--cut") + 1])
rnd = float(args[args.index("--round") + 1]) if "--round" in args else 0.03
ob = bpy.data.objects[name]
mw, inv = ob.matrix_world, ob.matrix_world.inverted()
bm = bmesh.new()
bm.from_mesh(ob.data)
before = len(bm.faces)
bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=inv @ Vector((0, 0, cut)),
                       plane_no=(inv.to_3x3() @ Vector((0, 0, 1))).normalized(), clear_inner=True)
near = [v for v in bm.verts if (mw @ v.co).z < cut + rnd]
for _ in range(6):  # punte e spigoli del taglio arrotondati; il bordo resta alla quota
    bmesh.ops.smooth_vert(bm, verts=near, factor=0.5, use_axis_x=True, use_axis_y=True, use_axis_z=False)
bm.to_mesh(ob.data)
bm.free()
tris = sum(len(p.vertices) - 2 for p in ob.data.polygons)
print("TRIM", name, "taglio a", cut, "facce", before, "->", len(ob.data.polygons), "triangoli", tris,
      "fondo", round(min((mw @ v.co).z for v in ob.data.vertices), 3))
bpy.ops.wm.save_mainfile()
