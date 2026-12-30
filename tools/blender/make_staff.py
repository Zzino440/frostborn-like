"""Bastone del mago: da `tools/sculpt/build.py staff_base|staff_seer|staff_stag|staff_cinder <cartella> 512` al .glb da gioco.

  blender --background --factory-startup --python tools/blender/make_staff.py -- <out.glb> staff_base|staff_seer <cartella> [--icon]

Una mesh e un materiale (colore, ORM, normali, e la brace che arde in una texture sua). Alto Z, puntale a 0. Punti: `Grip` (il pugno, col
diametro del manico), `Ember` (il centro della brace: da lì parte il colpo) e quelli in più del bastone (`POINTS`: `Tip*` = dove arde quando parte il colpo forte). Stampa "STATS".
`--icon` = la versione da fotografare per l'icona: asta sotto il pugno più corta e brace più accesa, se no a 64 px resta una riga."""
import importlib
import os
import sys

import bpy
import numpy as np

out, kind, src = sys.argv[sys.argv.index("--") + 1:][:3]
icon = "--icon" in sys.argv
SHORT = (.10, .95, .42)                                             # icona: fra queste quote l'asta si accorcia di tanto
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "sculpt"))
staff = importlib.import_module(kind)
HEAT = ((0, (0, 0, 0)), (.20, (54, 9, 1)), (.45, (150, 32, 3)), (.72, (222, 82, 10)), (1, (255, 168, 52)))        # dal buio al fuoco (sRGB), come le braci del martello
bpy.ops.wm.read_factory_settings(use_empty=True)
name = "weapon_" + kind


def load(path):
    image = bpy.data.images.load(path)
    px = np.empty(image.size[0] * image.size[1] * 4, np.float32)
    image.pixels.foreach_get(px)
    return px.reshape(image.size[1], image.size[0], 4)


def picture(tree, label, data, space):
    image = bpy.data.images.new(label, data.shape[1], data.shape[0], alpha=False)
    image.colorspace_settings.name = space
    image.pixels.foreach_set(data.astype(np.float32).ravel())
    image.pack()
    node = tree.nodes.new("ShaderNodeTexImage")
    node.image = image
    return node.outputs["Color"]


def material():
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    m.use_backface_culling = True
    tree = m.node_tree
    shade = next(n for n in tree.nodes if n.type == "BSDF_PRINCIPLED")
    maps = {k: load(f"{src}/staff_{k}.png") for k in ("color", "orm", "normal", "glow")}
    lit = maps["glow"][:, :, 0]
    fire = np.ones_like(maps["glow"])
    for c in range(3):
        fire[:, :, c] = np.interp(lit, [h for h, _ in HEAT], [v[c] / 255 for _, v in HEAT])
    tree.links.new(picture(tree, "staff_color", maps["color"], "sRGB"), shade.inputs["Base Color"])
    split = tree.nodes.new("ShaderNodeSeparateColor")
    tree.links.new(picture(tree, "staff_orm", maps["orm"], "Non-Color"), split.inputs[0])
    tree.links.new(split.outputs[1], shade.inputs["Roughness"])
    tree.links.new(split.outputs[2], shade.inputs["Metallic"])
    bump = tree.nodes.new("ShaderNodeNormalMap")
    tree.links.new(picture(tree, "staff_normal", maps["normal"], "Non-Color"), bump.inputs["Color"])
    tree.links.new(bump.outputs[0], shade.inputs["Normal"])
    tree.links.new(picture(tree, "staff_ember", fire, "sRGB"), shade.inputs["Emission Color"])
    shade.inputs["Emission Strength"].default_value = 5.0 if icon else 2.0
    return m


data = np.load(src + "/mesh.npz")
vs, ns, uvs, ts, base = [], [], [], [], 0
for part in dict.fromkeys(k.split("/")[0] for k in data.files):
    v = data[part + "/v"]
    vs.append(v), ns.append(data[part + "/n"]), uvs.append(data[part + "/uv"]), ts.append(data[part + "/t"] + base)
    base += len(v)
v, n, uv, t = (np.concatenate(a) for a in (vs, ns, uvs, ts))
yaw = 0 if icon else np.radians(getattr(staff, "FACING", 0))            # chi ha un davanti (una testa) si gira perché in mano guardi avanti
turn = np.array([[np.cos(yaw), np.sin(yaw), 0], [-np.sin(yaw), np.cos(yaw), 0], [0, 0, 1]])
v, n = v @ turn, n @ turn
if icon:
    low, high, share = SHORT
    v[:, 2] -= (np.clip(v[:, 2], low, high) - low) * (1 - share)
mesh = bpy.data.meshes.new(name)
mesh.from_pydata(v.tolist(), [], t.tolist())
mesh.validate()                                                          # via le facce doppie della riduzione, prima delle UV
corner = np.empty(len(mesh.loops), int)
mesh.loops.foreach_get("vertex_index", corner)
flat = uv[corner].copy()
flat[:, 1] = 1 - flat[:, 1]
mesh.uv_layers.new(name="UVMap").data.foreach_set("uv", flat.astype(np.float32).ravel())
mesh.shade_smooth()
mesh.normals_split_custom_set_from_vertices(n.tolist())
mesh.materials.append(material())
ob = bpy.data.objects.new(name, mesh)
bpy.context.scene.collection.objects.link(ob)
for label, at in (("Grip", (0, 0, staff.GRIP)), ("Ember", staff.COAL), *getattr(staff, "POINTS", ())):
    point = bpy.data.objects.new(label, None)
    point.location = np.array(at) @ turn
    if label == "Grip":
        point["handle_diameter"] = staff.HANDLE
    bpy.context.scene.collection.objects.link(point)
bpy.context.view_layer.update()
mesh.calc_loop_triangles()
print(f"STATS tris={len(mesh.loop_triangles)} size_m={ob.dimensions.x:.3f}x{ob.dimensions.y:.3f}x{ob.dimensions.z:.3f} grip={staff.GRIP} handle={staff.HANDLE}")
bpy.ops.export_scene.gltf(filepath=os.path.abspath(out), export_format="GLB", export_image_format="JPEG", export_image_quality=90, export_yup=True, export_extras=True)
