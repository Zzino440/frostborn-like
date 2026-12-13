"""Pezzo rigido da Meshy (elmo, spallaccio, piastra) messo accanto al PG a riposo, per il ritocco a mano.

Pulisce il modello (normali fuori, niente colori dei vertici, vertici doppi), lo scala in modo UNIFORME dalla larghezza
misurata sul concept e lo posa sull'osso: centro in x, cima a una distanza nota sopra la parte del corpo, centro in y
come la parte. Salva un .blend col corpo del gioco e il pezzo (oggetto <nome>, trasformazione non applicata: la sistemi
a mano) e due render di controllo (davanti e di lato, corpo grigio, pezzo arancio semitrasparente).

  blender.exe --background art/blender/characters/char_body_base_male_v07.blend --python tools/blender/meshy_rigid_place.py --
      <in.glb> <out.blend> <nome> --bone B-head --width 0.210 --top 0.061

--width: larghezza del pezzo in metri (misura sul concept disegnato sui render del PG).
--top:   cima del pezzo sopra la cima della parte del corpo pesata su --bone (metri).
"""
import os
import sys

import bmesh
import bpy
from mathutils import Vector

BODY = "char_body_base_male_v07_game"
args = sys.argv[sys.argv.index("--") + 1:]
src, out_blend, name = (os.path.abspath(args[0]), os.path.abspath(args[1]), args[2])
opt = {args[i]: args[i + 1] for i in range(3, len(args) - 1, 2)}
bone, width, top = opt.get("--bone", "B-head"), float(opt["--width"]), float(opt["--top"])

sc = bpy.context.scene
arm = bpy.data.objects["Armature"]
arm.data.pose_position = "REST"
body = bpy.data.objects[BODY]
for o in list(sc.objects):  # nel file restano solo armatura e corpo del gioco
    if o.type == "MESH" and o is not body:
        bpy.data.objects.remove(o)
body.hide_set(False); body.hide_render = False

# parte del corpo: vertici pesati più di metà sull'osso
g = body.vertex_groups[bone].index
pts = [body.matrix_world @ v.co for v in body.data.vertices
       if any(e.group == g and e.weight > 0.5 for e in v.groups)]
lo = Vector([min(p[i] for p in pts) for i in range(3)])
hi = Vector([max(p[i] for p in pts) for i in range(3)])

bpy.ops.import_scene.gltf(filepath=src)
parts = [o for o in bpy.context.selected_objects if o.type == "MESH"]
for o in bpy.context.selected_objects:
    if o.type != "MESH":
        o.select_set(False)
bpy.context.view_layer.objects.active = parts[0]
if len(parts) > 1:
    bpy.ops.object.join()
piece = bpy.context.view_layer.objects.active
bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
for o in [o for o in sc.objects if o.type == "EMPTY"]:
    bpy.data.objects.remove(o)
piece.name = piece.data.name = name
me = piece.data
for a in list(me.color_attributes):
    me.color_attributes.remove(a)
bm = bmesh.new(); bm.from_mesh(me)
merged = len(bm.verts)
bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
merged -= len(bm.verts)
bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
bm.to_mesh(me); bm.free()

# scala uniforme e posa
vs = [v.co for v in me.vertices]
plo = Vector([min(v[i] for v in vs) for i in range(3)])
phi = Vector([max(v[i] for v in vs) for i in range(3)])
s = width / (phi.x - plo.x)
piece.scale = (s, s, s)
c = (plo + phi) / 2
piece.location = Vector(((lo.x + hi.x) / 2 - c.x * s, (lo.y + hi.y) / 2 - c.y * s, hi.z + top - phi.z * s))
dims = (phi - plo) * s
print(f"PLACE scala={s:.4f} pezzo={dims.x*1000:.0f}x{dims.y*1000:.0f}x{dims.z*1000:.0f} mm (l x p x a) "
      f"parte={ (hi.x-lo.x)*1000:.0f}x{(hi.y-lo.y)*1000:.0f}x{(hi.z-lo.z)*1000:.0f} mm tris="
      f"{sum(len(p.vertices)-2 for p in me.polygons)} doppi_tolti={merged}")

mat = bpy.data.materials.new(name)
mat.diffuse_color = (0.9, 0.45, 0.1, 0.55)
me.materials.clear(); me.materials.append(mat)

bpy.ops.wm.save_as_mainfile(filepath=out_blend)

# render di controllo
sc.render.engine = "BLENDER_WORKBENCH"
sh = sc.display.shading
sh.light = "STUDIO"; sh.color_type = "MATERIAL"; sh.show_xray = True; sh.xray_alpha = 0.6
sh.background_type = "VIEWPORT"; sh.background_color = (0.86, 0.86, 0.86)
body.data.materials.clear()
bm_ = bpy.data.materials.new("body"); bm_.diffuse_color = (0.55, 0.55, 0.55, 1); body.data.materials.append(bm_)
sc.render.resolution_x = sc.render.resolution_y = 768
sc.view_settings.view_transform = "Standard"
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); sc.collection.objects.link(cam); sc.camera = cam
cam.data.type = "ORTHO"; cam.data.ortho_scale = max(dims) * 1.6
mid = piece.matrix_world @ c
for view, d in {"front": Vector((0, -1, 0)), "side": Vector((1, 0, 0))}.items():
    cam.location = mid + d * 2
    cam.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
    sc.render.filepath = os.path.splitext(out_blend)[0] + f"_{view}.png"
    bpy.ops.render.render(write_still=True)
