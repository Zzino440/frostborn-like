"""Porta i vestiti già fatti da un corpo a un altro con la stessa mesh MPFB (stessi vertici, forma o proporzioni diverse),
senza rifarli: ogni capo segue la pelle (Surface Deform dal corpo vecchio al nuovo) e si lega allo scheletro del
file aperto. UV, texture, ombre e pesi restano quelli del capo: cambia solo la forma, il tanto che cambia il corpo.

    blender.exe --background art/blender/characters/char_body_base_male_v07.blend --python tools/blender/refit_wear.py -- \
        <blend del corpo vecchio> <corpo vecchio> <corpo nuovo> <capo.glb> <uscita.glb> [<capo.glb> <uscita.glb> …] [--png]

<corpo vecchio> / <corpo nuovo> = le mesh intere (13.380 vertici) legate allo scheletro, es. char_body_base_male_v04
(in char_body_base_male_v01.blend) e char_body_base_male_v07 (nel file aperto). L'uscita ha lo scheletro `Armature` del
file aperto; immagini JPEG 85 come slim_model.py (con --png come sono, per le versioni alte).
"""
import os
import sys

import bmesh
import bpy
from mathutils import Vector

args = sys.argv[sys.argv.index("--") + 1:]
png = "--png" in args
args = [a for a in args if a != "--png"]
PROJECT = r"Z:\Zzino\Projects\My Projects\frostborn-like"   # i percorsi relativi partono da qui
path = lambda p: os.path.join(PROJECT, p)
old_blend, old_name, new_name, pairs = path(args[0]), args[1], args[2], [path(p) for p in args[3:]]

new_body = bpy.data.objects[new_name]
armature = bpy.data.objects["Armature"]
armature.data.pose_position = "REST"
with bpy.data.libraries.load(old_blend, link=False) as (_, dst):
    dst.objects = [old_name]
old_body = dst.objects[0]
assert len(old_body.data.vertices) == len(new_body.data.vertices), "i due corpi non hanno la stessa mesh"

# Corpo vecchio come bersaglio del Surface Deform, con la forma nuova in una shape key (stessi indici dei vertici)
bm = bmesh.new()
bm.from_mesh(old_body.data)
bmesh.ops.triangulate(bm, faces=bm.faces)
proxy_mesh = bpy.data.meshes.new("refit_proxy")
bm.to_mesh(proxy_mesh)
bm.free()
proxy = bpy.data.objects.new("refit_proxy", proxy_mesh)
bpy.context.scene.collection.objects.link(proxy)
old_w, new_w = old_body.matrix_world, new_body.matrix_world
for v, o in zip(proxy_mesh.vertices, old_body.data.vertices):
    v.co = old_w @ o.co
proxy.shape_key_add(name="old")
key = proxy.shape_key_add(name="new")
for i, v in enumerate(new_body.data.vertices):
    key.data[i].co = new_w @ v.co
moved = max((key.data[i].co - proxy_mesh.vertices[i].co).length for i in range(len(proxy_mesh.vertices)))
print("REFIT corpo %s → %s: spostamento massimo della pelle %.3f m" % (old_name, new_name, moved))

for src, out in zip(pairs[0::2], pairs[1::2]):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=src)
    imported = [o for o in bpy.data.objects if o not in before]
    for wear in [o for o in imported if o.type == "MESH" and o.vertex_groups]:
        world = wear.matrix_world.copy()
        for m in list(wear.modifiers):
            wear.modifiers.remove(m)
        wear.parent = None
        wear.matrix_world = world
        key.value = 0.0
        mod = wear.modifiers.new("refit", "SURFACE_DEFORM")
        mod.target = proxy
        bpy.context.view_layer.objects.active = wear
        bpy.ops.object.select_all(action="DESELECT")
        wear.select_set(True)
        bpy.ops.object.surfacedeform_bind(modifier="refit")
        key.value = 1.0
        bpy.context.view_layer.update()
        bpy.ops.object.modifier_apply(modifier="refit")
        key.value = 0.0
        # niente sotto il pavimento (come in bake_wear): la suola degli stivali è schiacciata a 4 mm dentro la pianta del
        # piede vecchio e il piede nuovo, più basso e corto, la portava fino a 5 cm sotto terra
        mw, inv, low = wear.matrix_world, wear.matrix_world.inverted(), 0
        for v in wear.data.vertices:
            w = mw @ v.co
            if w.z < 0.004:
                v.co = inv @ Vector((w.x, w.y, 0.004))
                low += 1
        if low:
            print("REFIT %s: %d vertici riportati sul pavimento" % (wear.name, low))
        wear.parent = armature
        wear.matrix_parent_inverse = armature.matrix_world.inverted()
        wear.modifiers.new("Armature", "ARMATURE").object = armature
        print("REFIT %s: %d vertici" % (wear.name, len(wear.data.vertices)))
        legs = {"__name__": "separate_legs"}
        exec(open(path("tools/blender/separate_legs.py"), encoding="utf-8").read(), legs)
        if legs["separate_legs"](wear, fix=False)[0]:
            print("REFIT %s: gambe incrociate → lancia tools/blender/separate_legs.py sul glb d'uscita" % wear.name)
    bpy.ops.object.select_all(action="DESELECT")
    armature.select_set(True)
    for wear in [o for o in imported if o.type == "MESH" and o.vertex_groups]:
        wear.select_set(True)
    bpy.context.view_layer.objects.active = armature
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", use_selection=True, export_animations=False,
                              export_skins=True, export_yup=True, export_extras=True,
                              export_image_format="AUTO" if png else "JPEG", export_jpeg_quality=85)
    for o in imported:
        bpy.data.objects.remove(o, do_unlink=True)
    print("REFIT → %s" % out)
