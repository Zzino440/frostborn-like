"""Mette le texture dentro un .glb (per l'icona): -- <glb> <albedo> <normal> <orm|-> <out.glb>"""
import bpy, sys
a = sys.argv[sys.argv.index("--") + 1:]
for o in list(bpy.data.objects): bpy.data.objects.remove(o)
bpy.ops.import_scene.gltf(filepath=a[0]); ob = next(o for o in bpy.data.objects if o.type == "MESH"); m = bpy.data.materials.new("m"); m.use_nodes = True; nt = m.node_tree; p = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
def tex(f, data): t = nt.nodes.new("ShaderNodeTexImage"); t.image = bpy.data.images.load(f); t.image.colorspace_settings.name = "Non-Color" if data else "sRGB"; return t
nt.links.new(tex(a[1], 0).outputs[0], p.inputs["Base Color"]); n = nt.nodes.new("ShaderNodeNormalMap"); nt.links.new(tex(a[2], 1).outputs[0], n.inputs["Color"]); nt.links.new(n.outputs[0], p.inputs["Normal"])
if a[3] != "-": s = nt.nodes.new("ShaderNodeSeparateColor"); nt.links.new(tex(a[3], 1).outputs[0], s.inputs[0]); nt.links.new(s.outputs[1], p.inputs["Roughness"]); nt.links.new(s.outputs[2], p.inputs["Metallic"])
else: p.inputs["Roughness"].default_value = .92
ob.data.materials.clear(); ob.data.materials.append(m); ob.select_set(True)
for c in list(ob.data.color_attributes): ob.data.color_attributes.remove(c)
bpy.ops.export_scene.gltf(filepath=a[4], export_format="GLB", use_selection=True)
