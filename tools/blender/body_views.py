"""Render del corpo del PG a riposo (T) da davanti, dietro e di lato, per disegnarci sopra un capo (skill
asset-outfit → references/outfit-intero.md, passo 1). Corpo intero nell'inquadratura: con i piedi tagliati Klein reinquadra e
allunga la figura. Grigio Workbench, fondo chiaro, ortografica: 1 px = misura nota, scritta in body_views.txt.

  blender.exe --background art/blender/characters/char_body_base_male_v09.blend --python tools/blender/body_views.py -- <cartella> [--no-arms]

--legs: inquadratura ravvicinata delle gambe (stivali: 0,7 m invece di 2,2), solo stinchi e piedi (taglio poco sopra la cima degli stivali: con la coscia Klein allunga gli stivali o aggiunge ginocchiere); scrive body_*_legs.png e
        body_views.txt con la sua scala (polsi px 0 1024: niente mani da togliere in clean_views.py).
--head: solo la testa (copricapi: 0,42 m, centro a 1,6225 m come l'elmo huscarl), scrive head_*.png e head_views.txt.
--no-arms: senza braccia e mani (vista di lato: con la posa a T Klein gira il braccio verso la camera in un braccio
           teso in avanti). Esce come body_side_noarms.png (e _front/_back, che non servono).
Scrive body_front.png, body_back.png, body_side.png e body_views.txt (scala, centro, polsi in pixel).
"""
import os
import sys

import bmesh
import bpy
from mathutils import Vector

PROJECT = os.environ.get("FROSTBORN_ROOT", r"Z:\Zzino\Projects\My Projects\frostborn-like")   # un worktree si indica qui
BODY = "char_body_base_male_v09_game"
# Taratura sulle figure di Klein (corpo v09, 2026-12-16): con questa inquadratura Klein disegna il PG alla sua misura
# (testa e spalle sotto i capi). Testa e gambe seguono lo scheletro (B-head, linea leg_cut di wear_rules.py).
RES, ORTHO, CENTER_Z = 1024, 2.111, 0.960

args = sys.argv[sys.argv.index("--") + 1:]
out_dir = os.path.abspath(args[0])
legs = "--legs" in args
no_arms = "--no-arms" in args or legs
head_only = "--head" in args
os.makedirs(out_dir, exist_ok=True)
sc = bpy.context.scene
arm = bpy.data.objects["Armature"]
arm.data.pose_position = "REST"
RULES = {"__name__": "wear_rules"}
exec(open(os.path.join(PROJECT, "tools", "blender", "wear_rules.py"), encoding="utf-8").read(), RULES)
if legs:  # gambe tagliate 3,5 cm sopra il taglio delle braghe (v07: 0,47 su 0,435)
    LEGS_TOP = RULES["lines"]()["leg_cut"] + 0.035
    ORTHO, CENTER_Z = 0.7, LEGS_TOP - 0.18
body = bpy.data.objects[BODY]
if head_only:  # centro 12,75 cm sotto la cima del cranio (v07: 1,6225 con il cranio a 1,750)
    ORTHO, CENTER_Z = 0.42, max((body.matrix_world @ v.co).z for v in body.data.vertices) - 0.1275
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
    if legs:  # solo stinchi e piedi: un corpo tagliato dal bordo fa reinquadrare Klein
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.calc_center_median().z > LEGS_TOP], context="FACES")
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
suffix = "_legs" if legs else "_noarms" if no_arms else ""
for name, (dx, dy) in {"front": (0, -1), "back": (0, 1), "side": (1, 0), "side_r": (-1, 0)}.items():
    d = Vector((dx, dy, 0))
    cam.location = center + d * 3.0
    cam.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
    sc.render.filepath = os.path.join(out_dir, f"head_{name}.png" if head_only else f"body_{name}{suffix}.png")
    bpy.ops.render.render(write_still=True)
mpp = ORTHO / RES
wrist = abs((arm.matrix_world @ arm.data.bones["B-hand.L"].head_local).x)
if legs or head_only:
    wrist = None
if not no_arms or legs:
    with open(os.path.join(out_dir, "head_views.txt" if head_only else "body_views.txt"), "w", encoding="utf-8") as f:
        f.write(f"render del corpo {BODY} a riposo, Workbench, ortografica (tools/blender/body_views.py)\n")
        f.write(f"risoluzione {RES} px, larghezza inquadrata {ORTHO} m -> {mpp * 1000:.3f} mm/px\n")
        f.write(f"centro inquadratura (m, Blender z-up): {tuple(round(c, 4) for c in center)}\n")
        f.write(f"polsi px: 0 {RES}\n" if wrist is None else f"polsi px: {round(RES / 2 - wrist / mpp)} {round(RES / 2 + wrist / mpp)}\n")
        f.write("viste: front (da -y), side (da +x, lato sinistro del PG; immagine x = +y), side_r (da -x, lato destro; immagine x = -y), back (da +y)\n")
print("BODY_VIEWS ->", out_dir)
