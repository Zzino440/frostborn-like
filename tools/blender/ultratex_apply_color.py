"""Mette il colore di UltraTex su un capo da gioco: scheletro, pesi, UV, normal map, ORM e altri oggetti restano.

Uso (Blender headless):
  blender.exe --background --factory-startup --python tools/blender/ultratex_apply_color.py -- <capo.glb> <oggetto> <colore.jpg|png> <out.glb>

<colore> l'albedo UltraTex ridotta: 512 JPEG per il gioco, 1024 PNG per la versione alta (icone). Il formato del file
         resta nel .glb (export "AUTO"): i PNG con alpha degli altri materiali (ciuffi del collo) non diventano JPEG.
--orm <roughness.png> <metallic.png> [--metal-gain G] [--rough-floor F]: per i capi di metallo (armature), una texture ORM grande come il
         colore con R = 1 (nessuna occlusione), G = F + (1 - F) × ruvidità (default F 0) e B = metallo × G (default 1) di UltraTex, collegata come in
         shade_outfit._orm. Senza, ruvidità e metallo restano quelli del capo.
--normal-from-color S: normal map dal colore (luminosità come altezza, forza S, ~2), per i capi senza bake delle normali.
"""
import os, sys, tempfile

import bpy
import numpy as np

args = sys.argv[sys.argv.index("--") + 1:]
src, name, img_path, dst = args[:4]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)

obj = bpy.data.objects[name]
bsdf = next(n for n in obj.data.materials[0].node_tree.nodes if n.type == "BSDF_PRINCIPLED")
tex = bsdf.inputs["Base Color"].links[0].from_node
while tex.type != "TEX_IMAGE":
    tex = tex.inputs[0].links[0].from_node
print("OLD", tex.image.name, tuple(tex.image.size))
tex.image = bpy.data.images.load(img_path)
print("NEW", tex.image.name, tuple(tex.image.size), tex.image.file_format)
if "--orm" in args:
    i = args.index("--orm")
    gain = float(args[args.index("--metal-gain") + 1]) if "--metal-gain" in args else 1.0
    floor = float(args[args.index("--rough-floor") + 1]) if "--rough-floor" in args else 0.0
    w, h = tex.image.size
    chans = []
    for path in args[i + 1:i + 3]:
        m = bpy.data.images.load(path)
        m.scale(w, h)
        chans.append(np.array(m.pixels[:], np.float32).reshape(h, w, 4)[..., 0])
    orm = bpy.data.images.new(name + "_orm", w, h)
    orm.colorspace_settings.name = "Non-Color"
    px = np.ones((h, w, 4), np.float32)
    px[..., 1] = floor + (1 - floor) * chans[0]
    px[..., 2] = np.clip(chans[1] * gain, 0, 1)
    orm.pixels[:] = px.ravel()
    # in JPEG come le altre mappe: impacchettata finiva PNG nel .glb (1,2 MB a 1024 contro ~0,2)
    orm.filepath_raw = os.path.join(tempfile.gettempdir(), name + "_orm.jpg")
    orm.file_format = "JPEG"
    orm.save()
    orm = bpy.data.images.load(orm.filepath_raw)
    orm.colorspace_settings.name = "Non-Color"
    orm.name = name + "_orm"
    nt = obj.data.materials[0].node_tree
    t = nt.nodes.new("ShaderNodeTexImage")
    t.image = orm
    sep = nt.nodes.new("ShaderNodeSeparateColor")
    nt.links.new(t.outputs["Color"], sep.inputs["Color"])
    nt.links.new(sep.outputs["Green"], bsdf.inputs["Roughness"])
    nt.links.new(sep.outputs["Blue"], bsdf.inputs["Metallic"])
    group = bpy.data.node_groups.get("glTF Material Output")
    if group is None:
        group = bpy.data.node_groups.new("glTF Material Output", "ShaderNodeTree")
        group.interface.new_socket("Occlusion", in_out="INPUT", socket_type="NodeSocketFloat")
    node = nt.nodes.new("ShaderNodeGroup")
    node.node_tree = group
    nt.links.new(sep.outputs["Red"], node.inputs["Occlusion"])
    print("ORM ruvidità %.2f metallo %.2f (×%.1f)" % (px[..., 1].mean(), px[..., 2].mean(), gain))
if "--normal-from-color" in args:
    # rilievo fine (graffi, grana, incisioni) dalla luminosità del colore: più scuro = più basso
    strength = float(args[args.index("--normal-from-color") + 1])
    w, h = tex.image.size
    lum = np.array(tex.image.pixels[:], np.float32).reshape(h, w, 4)[..., :3] @ np.array([0.3, 0.59, 0.11], np.float32)
    for _ in range(2):   # sfocatura leggera: niente rumore che sfarfalla
        lum = (lum + np.roll(lum, 1, 0) + np.roll(lum, -1, 0) + np.roll(lum, 1, 1) + np.roll(lum, -1, 1)) / 5
    dy, dx = np.gradient(lum)
    n = np.dstack([-dx * strength * w / 256, -dy * strength * h / 256, np.ones_like(lum)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    nm = bpy.data.images.new(name + "_normal", w, h)
    nm.colorspace_settings.name = "Non-Color"
    px = np.ones((h, w, 4), np.float32); px[..., :3] = n * 0.5 + 0.5
    nm.pixels[:] = px.ravel()
    nm.filepath_raw = os.path.join(tempfile.gettempdir(), name + "_normal.jpg"); nm.file_format = "JPEG"; nm.save()
    nm = bpy.data.images.load(nm.filepath_raw); nm.colorspace_settings.name = "Non-Color"; nm.name = name + "_normal"
    nt = obj.data.materials[0].node_tree
    t = nt.nodes.new("ShaderNodeTexImage"); t.image = nm
    nmap = nt.nodes.new("ShaderNodeNormalMap")
    nt.links.new(t.outputs["Color"], nmap.inputs["Color"])
    nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])
    print("NORMAL dal colore, forza %.1f" % strength)
print("MODS", [m.type for m in obj.modifiers], len(obj.vertex_groups))
bpy.ops.export_scene.gltf(filepath=dst, export_format="GLB", export_image_format="AUTO")
