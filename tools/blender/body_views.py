"""Render del corpo del PG a riposo (T) da davanti, dietro e di lato, per disegnarci sopra un capo (metodo Meshy,
skill asset-outfit → references/meshy.md). Corpo intero nell'inquadratura: con i piedi tagliati Klein reinquadra e
allunga la figura. Grigio Workbench, fondo chiaro, ortografica: 1 px = misura nota, scritta in body_views.txt.

  blender.exe --background art/blender/characters/char_body_base_male_v07.blend --python tools/blender/body_views.py -- <cartella> [--no-arms]

--no-arms: senza braccia e mani (vista di lato: con la posa a T Klein gira il braccio verso la camera in un braccio
           teso in avanti). Esce come body_side_noarms.png (e _front/_back, che non servono).
Scrive body_front.png, body_back.png, body_side.png e body_views.txt (scala, centro, polsi in pixel).
"""
import os
import sys

import bmesh
import bpy
from mathutils import Vector

PROJECT = r"Z:\Zzino\Projects\My Projects\frostborn-like"
BODY = "char_body_base_male_v07_game"
RES, ORTHO, CENTER_Z = 1024, 2.2, 1.0

args = sys.argv[sys.argv.index("--") + 1:]
out_dir = os.path.abspath(args[0])
no_arms = "--no-arms" in args
os.makedirs(out_dir, exist_ok=True)
sc = bpy.context.scene
arm = bpy.data.objects["Armature"]
arm.data.pose_position = "REST"
body = bpy.data.objects[BODY]
for o in sc.objects:  # il .blend tiene tutte le versioni del corpo: si vede solo quello del gioco
    if o.type == "MESH":
        o.hide_render = o is not body
if no_arms:
    ns = {"__name__": "split_body"}
    exec(open(os.path.join(PROJECT, "tools", "blender", "split_body.py"), encoding="utf-8").read(), ns)
    regs = ns["face_regions"](body)
    bm = bmesh.new()
    bm.from_mesh(body.data)
    bm.faces.ensure_lookup_table()
    bmesh.ops.delete(bm, geom=[bm.faces[i] for i, r in enumerate(regs) if r in ("upperarm", "forearm", "hands")],
                     context="FACES")
    bm.to_mesh(body.data)
    bm.free()
head = arm.matrix_world @ arm.data.bones["B-head"].head_local
center = Vector((0.0, head.y, CENTER_Z))
sc.render.engine = "BLENDER_WORKBENCH"
sh = sc.display.shading
sh.light = "STUDIO"; sh.color_type = "SINGLE"; sh.single_color = (0.62, 0.62, 0.62)
sh.show_cavity = True; sh.cavity_type = "BOTH"; sh.show_shadows = False
sh.background_type = "VIEWPORT"; sh.background_color = (0.86, 0.86, 0.86)
sc.render.resolution_x = sc.render.resolution_y = RES
sc.view_settings.view_transform = "Standard"
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
sc.collection.objects.link(cam)
sc.camera = cam
cam.data.type = "ORTHO"
cam.data.ortho_scale = ORTHO
suffix = "_noarms" if no_arms else ""
for name, (dx, dy) in {"front": (0, -1), "back": (0, 1), "side": (1, 0)}.items():
    d = Vector((dx, dy, 0))
    cam.location = center + d * 3.0
    cam.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
    sc.render.filepath = os.path.join(out_dir, f"body_{name}{suffix}.png")
    bpy.ops.render.render(write_still=True)
mpp = ORTHO / RES
wrist = abs((arm.matrix_world @ arm.data.bones["B-hand.L"].head_local).x)
if not no_arms:
    with open(os.path.join(out_dir, "body_views.txt"), "w", encoding="utf-8") as f:
        f.write(f"render del corpo {BODY} a riposo, Workbench, ortografica (tools/blender/body_views.py)\n")
        f.write(f"risoluzione {RES} px, larghezza inquadrata {ORTHO} m -> {mpp * 1000:.3f} mm/px\n")
        f.write(f"centro inquadratura (m, Blender z-up): {tuple(round(c, 4) for c in center)}\n")
        f.write(f"polsi px: {round(RES / 2 - wrist / mpp)} {round(RES / 2 + wrist / mpp)}\n")
        f.write("viste: front (da -y), side (da +x, lato sinistro del PG; immagine x = +y), back (da +y)\n")
print("BODY_VIEWS ->", out_dir)
