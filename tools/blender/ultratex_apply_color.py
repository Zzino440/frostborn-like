"""Mette il colore di UltraTex su un capo da gioco: scheletro, pesi, UV, normal map, ORM e altri oggetti restano.

Uso (Blender headless):
  blender.exe --background --factory-startup --python tools/blender/ultratex_apply_color.py -- <capo.glb> <oggetto> <colore.jpg|png> <out.glb>

<colore> l'albedo UltraTex ridotta: 512 JPEG per il gioco, 1024 PNG per la versione alta (icone). Il formato del file
         resta nel .glb (export "AUTO"): i PNG con alpha degli altri materiali (ciuffi del collo) non diventano JPEG.
"""
import bpy, sys

src, name, img_path, dst = sys.argv[sys.argv.index("--") + 1:][:4]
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
print("MODS", [m.type for m in obj.modifiers], len(obj.vertex_groups))
bpy.ops.export_scene.gltf(filepath=dst, export_format="GLB", export_image_format="AUTO")
