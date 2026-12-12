"""Taglia un capo alla linea dove un altro capo lo copre e mette la parte coperta in una mesh a sé, `wear_part_<zona>`:
in gioco CharacterModel.set_wear la spegne quando un capo indossato ha la zona in `hides` (docs/character.md →
"Regole dei capi"). Così la parte coperta non si disegna e non può uscire dal capo sopra, qualunque sia lo spessore.

    blender.exe --background --factory-startup --python tools/blender/split_wear.py -- <in.glb> <out.glb> --slot chest|legs

Zone: chest → `sleeve_end` (manica oltre SLEEVE_CUT, sotto i guanti), legs → `leg_end` (braghe sotto LEG_CUT, negli
stivali). Taglio netto con un piano; pesi, UV e materiali restano. Le linee si leggono dallo scheletro del capo.
"""
import sys

import bmesh
import bpy
from mathutils import Vector

FOREARM = 0.42      # gomito → polso: linea dei guanti (corpo v07: 0,550)
SLEEVE_CUT = 0.015  # la manica si taglia 1,5 cm oltre la linea (0,565): il guanto parte entro i 2 cm prima
LEG_CUT = 0.83      # caviglia → ginocchio: taglio delle braghe (0,435); lo stivale arriva entro 2 cm sopra
ZONE = {"chest": "sleeve_end", "legs": "leg_end"}

args = sys.argv[sys.argv.index("--") + 1:]
src, out, slot = args[0], args[1], args[args.index("--slot") + 1]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
h = lambda n: arm.matrix_world @ arm.data.bones[n].head_local
if slot == "chest":
    elbow, wrist = h("B-forearm.L").x, h("B-hand.L").x
    cut = elbow + (wrist - elbow) * FOREARM + SLEEVE_CUT
    planes = [(Vector((cut, 0, 0)), Vector((1, 0, 0))), (Vector((-cut, 0, 0)), Vector((-1, 0, 0)))]
else:
    ankle, knee = h("B-foot.L").z, h("B-shin.L").z
    cut = ankle + (knee - ankle) * LEG_CUT
    planes = [(Vector((0, 0, cut)), Vector((0, 0, -1)))]

# senza gruppi di vertici è la forma d'osso (Icosfera) dell'export, non il capo
wear = [o for o in bpy.data.objects if o.type == "MESH" and o.vertex_groups]
parts = 0
for obj in wear:
    mw, inv = obj.matrix_world, obj.matrix_world.inverted()
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    for co, no in planes:
        local_no = (mw.to_3x3().transposed() @ no).normalized()
        bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=inv @ co, plane_no=local_no)
    covered = [f for f in bm.faces if any((mw @ f.calc_center_median() - co).dot(no) > 0 for co, no in planes)]
    for f in bm.faces:
        f.select = f in covered
    bm.to_mesh(obj.data)
    bm.free()
    if not covered:
        continue
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.separate(type="SELECTED")
    bpy.ops.object.mode_set(mode="OBJECT")
    part = next(o for o in bpy.context.selected_objects if o != obj)
    part.name = part.data.name = "wear_part_" + ZONE[slot]
    parts += len(covered)
print("SPLIT %s: taglio a %.3f, %d facce in wear_part_%s" % (src.replace("\\", "/").split("/")[-1], cut, parts, ZONE[slot]))
bpy.ops.object.select_all(action="SELECT")
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", use_selection=True, export_animations=False,
                          export_skins=True, export_yup=True, export_extras=True, export_image_format="AUTO")
