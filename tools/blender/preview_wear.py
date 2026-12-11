"""Controllo di un vestito (skill asset-outfit): corpo senza le parti nascoste dal capo + capo, a riposo e in tre pose
delle clip (corsa ×2, fermo), da davanti, di lato e da dietro, in una griglia PNG.

    blender.exe --background <blend con corpo, Armature e capo wear_*> --python tools/blender/preview_wear.py -- <capo> <parti_nascoste_csv> <out.png>

Il blend giusto è quello che bake_wear.py salva accanto al .glb (<out>.blend). Riga finale: GRID <out.png>.
"""
import bpy, sys, math, os, bmesh
args = sys.argv[sys.argv.index("--")+1:]
item, hidden, out = args[0], set(args[1].split(",")) if args[1] else set(), args[2]
P = r"Z:\Zzino\Projects\My Projects\frostborn-like"
ns = {"__name__": "x"}; exec(open(os.path.join(P,"tools","blender","split_body.py")).read(), ns)
body = bpy.data.objects["char_body_base_male_v07_game"]
reg = ns["face_regions"](body)
bm = bmesh.new(); bm.from_mesh(body.data); bm.faces.ensure_lookup_table()
bmesh.ops.delete(bm, geom=[f for f in bm.faces if reg[f.index] in hidden], context="FACES")
bm.to_mesh(body.data); bm.free()
wear = [o for o in bpy.data.objects if o.name.startswith("wear_")]
for m in bpy.data.materials: m.use_backface_culling = True
keep = {body.name, "Armature"} | {o.name for o in wear}
for o in bpy.data.objects:
    o.hide_render = o.name not in keep
sc = bpy.context.scene
for e in ("BLENDER_EEVEE_NEXT","BLENDER_EEVEE"):
    try: sc.render.engine = e; break
    except TypeError: pass
sc.render.resolution_x, sc.render.resolution_y = 500, 700
w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes=True
next(n for n in w.node_tree.nodes if n.type=="BACKGROUND").inputs[0].default_value = (0.6,0.6,0.62,1)
next(n for n in w.node_tree.nodes if n.type=="BACKGROUND").inputs[1].default_value = 1.0
sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun","SUN")); sc.collection.objects.link(sun)
sun.rotation_euler=(math.radians(50),0,math.radians(30)); sun.data.energy=3
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); sc.collection.objects.link(cam)
cam.data.type="ORTHO"; cam.data.ortho_scale=2.1; sc.camera=cam
arm = bpy.data.objects["Armature"]
poses = [("rest", None, 0), ("run05", "Run01_naturale", 5), ("run14", "Run01_naturale", 14), ("idle", "Idle01", 40)]
views = [("front",0),("side",math.pi/2),("back",math.pi)]
files=[]
for pname, act, fr in poses:
    if act:
        arm.animation_data_create(); a = bpy.data.actions[act]; arm.animation_data.action = a
        try: arm.animation_data.action_slot = a.slots[0]
        except Exception: pass
        sc.frame_set(fr)
    else:
        if arm.animation_data: arm.animation_data.action = None
        for pb in arm.pose.bones: pb.matrix_basis.identity()
        sc.frame_set(0)
    for vname, ang in views:
        cam.location=(6*math.sin(ang), -6*math.cos(ang), 1.0); cam.rotation_euler=(math.pi/2,0,ang)
        f = os.path.join(os.path.dirname(out), "pr_%s_%s.png"%(pname,vname)); sc.render.filepath=f
        bpy.ops.render.render(write_still=True); files.append(f)
# griglia
import numpy as np
imgs=[]
for f in files:
    im=bpy.data.images.load(f); a=np.array(im.pixels[:]).reshape(im.size[1],im.size[0],4); imgs.append(a)
rows=[np.concatenate(imgs[i*3:(i+1)*3],axis=1) for i in range(len(poses))]
grid=np.concatenate(rows[::-1],axis=0)
img=bpy.data.images.new("grid",grid.shape[1],grid.shape[0]); img.pixels=grid.ravel(); img.filepath_raw=out; img.file_format="PNG"; img.save()
print("GRID", out)
