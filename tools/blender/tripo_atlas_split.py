"""Un capo del set colorato da Tripo con la sua texture, quando Tripo ha dato una texture sola per tutto il set.

  blender.exe --background --factory-startup --python tools/blender/tripo_atlas_split.py -- <capo_col.glb> <out.glb> [--size 512]

`<capo_col.glb>` esce da tripo_uv_transfer.py (UV e materiale dell'atlante condiviso). Qui: UV del capo reimpacchettate
(pack_islands) nel quadrato intero e colore (solo albedo: PBR e normal si rifanno dopo) cotto dall'atlante in un'immagine
sua, a 2× la misura finale e poi ridotta. Un materiale per capo, `wear_<capo>_<outfit>`. Forma, pesi e scheletro invariati.
"""
import bpy, sys, os
args = sys.argv[sys.argv.index("--") + 1:]
src, out = args[:2]
SIZE = int(args[args.index("--size") + 1]) if "--size" in args else 512
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
g = next(o for o in bpy.data.objects if o.type == "MESH" and o.name.endswith("_chk"))
arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
me = g.data
mat = me.materials[0]
old = me.uv_layers[0]; old.name = "UVAtlas"
new = me.uv_layers.new(name="UVPack", do_init=True)
me.uv_layers.active = new
bpy.ops.object.select_all(action="DESELECT"); g.select_set(True); bpy.context.view_layer.objects.active = g
bpy.ops.object.mode_set(mode="EDIT")
bpy.ops.mesh.select_all(action="SELECT")
bpy.ops.uv.select_all(action="SELECT")
bpy.ops.uv.pack_islands(rotate=True, margin=0.004)
bpy.ops.object.mode_set(mode="OBJECT")
nt = mat.node_tree
bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
tex = next(n for n in nt.nodes if n.type == "TEX_IMAGE" and n.outputs["Color"].links and
           any(l.to_socket.name == "Base Color" for l in n.outputs["Color"].links))
uvn = nt.nodes.new("ShaderNodeUVMap"); uvn.uv_map = "UVAtlas"
nt.links.new(uvn.outputs["UV"], tex.inputs["Vector"])
big = SIZE * 2
tgt = bpy.data.images.new("bake", big, big)
tn = nt.nodes.new("ShaderNodeTexImage"); tn.image = tgt
for n in nt.nodes: n.select = False
tn.select = True; nt.nodes.active = tn
me.uv_layers.active = me.uv_layers["UVPack"]
for i, l in enumerate(me.uv_layers): l.active_render = (l.name == "UVPack")
sc = bpy.context.scene
sc.render.engine = "CYCLES"; sc.cycles.device = "CPU"; sc.cycles.samples = 1
sc.render.bake.use_pass_direct = False; sc.render.bake.use_pass_indirect = False; sc.render.bake.use_pass_color = True
sc.render.bake.margin = 8
bpy.ops.object.bake(type="DIFFUSE")
tgt.scale(SIZE, SIZE)
# materiale pulito: solo albedo
nt.nodes.remove(tn); nt.nodes.remove(uvn)
texname = tex.name
for n in list(nt.nodes):
    if n.type in ("TEX_IMAGE", "SEPARATE_COLOR", "NORMAL_MAP") and n.name != texname: nt.nodes.remove(n)
for l in list(bsdf.inputs["Normal"].links): nt.links.remove(l)
for l in list(bsdf.inputs["Roughness"].links): nt.links.remove(l)
for l in list(bsdf.inputs["Metallic"].links): nt.links.remove(l)
bsdf.inputs["Roughness"].default_value = 0.5; bsdf.inputs["Metallic"].default_value = 0.0
tex.image = tgt
base = os.path.basename(src).split(".")[0].replace("_col", "")  # wear_<capo>_<outfit>
tgt.name = base + "_albedo"; mat.name = base
tgt.pack()
me.uv_layers.remove(me.uv_layers["UVAtlas"]); me.uv_layers[0].name = "UVMap"
for im in list(bpy.data.images):
    if im.users == 0: bpy.data.images.remove(im)
bpy.ops.object.select_all(action="DESELECT"); arm.select_set(True); g.select_set(True)
bpy.context.view_layer.objects.active = g
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", use_selection=True, export_animations=False, export_image_format="JPEG")
print("OUT", out, "tex", SIZE)
