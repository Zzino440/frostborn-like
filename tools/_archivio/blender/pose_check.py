"""Controllo veloce di un capo nel suo .blend (corpo + armatura + capo): riposo e una posa di corsa/colpo, da davanti,
3/4, lato e dietro, pelle in colore pelle e capo in grigio (Workbench, ~15 s). Si usa prima della prova in Godot.

  blender.exe --background <capo>.blend --python tools/blender/pose_check.py -- <nome capo> <out.png> [hides_csv] [eevee]
hides_csv: regioni del corpo da spegnere come in gioco (es. torso,upperarm,forearm).
"""
import math
import os
import sys

import bpy
import numpy as np
from mathutils import Euler, Vector

a = sys.argv[sys.argv.index("--") + 1:]
name, out = a[0], a[1]
hides = set(a[2].split(",")) if len(a) > 2 and a[2] else set()
eevee = len(a) > 3 and a[3] == "eevee"  # materiali veri (normal map), più lento
PROJECT = r"Z:\Zzino\Projects\My Projects\frostborn-like"
BODY = "char_body_base_male_v09_game"
sc = bpy.context.scene
arm = bpy.data.objects["Armature"]
body = bpy.data.objects[BODY]
wear = bpy.data.objects[name]
for o in sc.objects:
    if o.type == "MESH":
        o.hide_render = o not in (body, wear)
if hides:  # parti del corpo nascoste dal capo: facce delle regioni via (solo per il render)
    ns = {"__name__": "split_body"}
    exec(open(os.path.join(PROJECT, "tools", "blender", "split_body.py"), encoding="utf-8").read(), ns)
    regs = ns["face_regions"](body)
    import bmesh
    bm = bmesh.new()
    bm.from_mesh(body.data)
    bm.faces.ensure_lookup_table()
    bmesh.ops.delete(bm, geom=[bm.faces[i] for i, r in enumerate(regs) if r in hides], context="FACES")
    bm.to_mesh(body.data)
    bm.free()
if not any(m.type == "ARMATURE" for m in body.modifiers):
    body.modifiers.new("Armature", "ARMATURE").object = arm
body.color = (0.85, 0.45, 0.35, 1)
wear.color = (0.62, 0.62, 0.65, 1)
if eevee:
    for eng in ("BLENDER_EEVEE_NEXT", "BLENDER_EEVEE"):
        try:
            sc.render.engine = eng
            break
        except TypeError:
            pass
    sc.view_settings.view_transform = "Standard"
    w = bpy.data.worlds.new("w")
    sc.world = w
    w.use_nodes = True
    bg = next(n for n in w.node_tree.nodes if n.type == "BACKGROUND")  # i nomi dei nodi sono tradotti
    bg.inputs["Color"].default_value = (0.2, 0.2, 0.22, 1)
    bg.inputs["Strength"].default_value = 0.7
    for rot, e in (((50, 0, 30), 3.0), ((60, 0, 200), 1.2)):
        L = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
        L.data.energy = e
        L.rotation_euler = [math.radians(r) for r in rot]
        sc.collection.objects.link(L)
    skin = bpy.data.materials.new("skin_check")
    skin.use_nodes = True
    next(n for n in skin.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"].default_value = (0.85, 0.45, 0.35, 1)
    body.data.materials.clear()
    body.data.materials.append(skin)
sc.render.engine = sc.render.engine if eevee else "BLENDER_WORKBENCH"
sh = sc.display.shading
sh.light = "STUDIO"
sh.color_type = "OBJECT"
sh.show_cavity = True
sh.cavity_type = "BOTH"
sh.background_type = "VIEWPORT"
sh.background_color = (0.2, 0.2, 0.22)
R = 480
sc.render.resolution_x = sc.render.resolution_y = R
cam = bpy.data.objects.new("c", bpy.data.cameras.new("c"))
sc.collection.objects.link(cam)
sc.camera = cam
cam.data.type = "ORTHO"
cam.data.ortho_scale = 2.0


def pose(kind):
    arm.data.pose_position = "POSE"
    for pb in arm.pose.bones:
        pb.rotation_mode = "XYZ"
        pb.rotation_euler = Euler((0, 0, 0))
    if kind == "rest":
        return
    # braccia giù di 60° e avanti, gamba sx avanti e dx indietro, busto ruotato: corsa con colpo
    rot = {"B-upperArm.L": (0.3, 0, -1.05), "B-upperArm.R": (-0.5, 0, 1.0), "B-forearm.R": (0, 0, 0.9),
           "B-thigh.L": (-0.7, 0, 0), "B-shin.L": (0.8, 0, 0), "B-thigh.R": (0.45, 0, 0),
           "B-spine": (0.12, 0.2, 0), "B-chest": (0.1, 0.15, 0)}
    for n, r in rot.items():
        if n in arm.pose.bones:
            arm.pose.bones[n].rotation_euler = Euler(r)


ims = []
for kind in ("rest", "pose"):
    pose(kind)
    bpy.context.view_layer.update()
    for ang in (0, 35, 90, 180):
        r = math.radians(ang)
        d = Vector((math.sin(r), -math.cos(r), 0))
        cam.location = Vector((0, 0, 1.1)) + d * 4
        cam.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
        f = out.replace(".png", "_%s_%d.png" % (kind, ang))
        sc.render.filepath = f
        bpy.ops.render.render(write_still=True)
        im = bpy.data.images.load(f)
        ims.append(np.array(im.pixels[:], dtype=np.float32).reshape(R, R, 4))
        bpy.data.images.remove(im)
        os.remove(f)
rows = [np.concatenate(ims[4:], axis=1), np.concatenate(ims[:4], axis=1)]
sheet = np.concatenate(rows, axis=0)
img = bpy.data.images.new("s", R * 4, R * 2)
img.pixels[:] = sheet.ravel()
img.filepath_raw = out
img.file_format = "PNG"
img.save()
print("POSE ->", out)
