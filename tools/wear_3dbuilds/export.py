# 7) i quattro capi in .glb sullo scheletro del v10: casacca + maniche insieme, un materiale per capo con le texture di paint_hunter.py
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from common import *
OUT=sys.argv[sys.argv.index("--")+1]; os.makedirs(OUT,exist_ok=True)
bpy.ops.wm.open_mainfile(filepath=os.path.join(WORK,"work.blend"))
arm=bpy.data.objects["Armature"]; arm.hide_set(False); arm.data.pose_position="REST"
def mat(n):
    m=bpy.data.materials.new("hunter_"+n); m.use_nodes=True; t=m.node_tree; b=next(x for x in t.nodes if x.type=="BSDF_PRINCIPLED"); m.use_backface_culling=False
    def tex(what,kind):
        x=t.nodes.new("ShaderNodeTexImage"); x.image=bpy.data.images.load(os.path.join(WORK,"tex","%s_%s"%(n,what))); x.image.colorspace_settings.is_data=kind; x.image.name=os.path.splitext(what)[0]; return x
    t.links.new(tex("color.jpg",False).outputs["Color"],b.inputs["Base Color"])
    sep=t.nodes.new("ShaderNodeSeparateColor"); t.links.new(tex("orm.jpg",True).outputs["Color"],sep.inputs["Color"]); t.links.new(sep.outputs["Green"],b.inputs["Roughness"]); t.links.new(sep.outputs["Blue"],b.inputs["Metallic"])
    g=bpy.data.node_groups.get("glTF Material Output")                     # l'occlusione nel glTF passa da qui
    if g is None: g=bpy.data.node_groups.new("glTF Material Output","ShaderNodeTree"); g.interface.new_socket("Occlusion",socket_type="NodeSocketFloat")
    o=t.nodes.new("ShaderNodeGroup"); o.node_tree=g; t.links.new(sep.outputs["Red"],o.inputs["Occlusion"])
    k=t.nodes.new("ShaderNodeNormalMap"); t.links.new(tex("normal.png",True).outputs["Color"],k.inputs["Color"]); t.links.new(k.outputs["Normal"],b.inputs["Normal"]); return m
for item,(parts,_) in ATLAS.items():
    obs=[]; material=mat(item)
    for n in parts:
        o=bpy.data.objects[n+"_low"]; d=o.copy(); d.data=o.data.copy(); bpy.context.scene.collection.objects.link(d); d.hide_set(False); d.data.materials.clear(); d.data.materials.append(material); obs.append(d)
    bpy.ops.object.select_all(action="DESELECT")
    for d in obs: d.select_set(True)
    bpy.context.view_layer.objects.active=obs[0]
    if len(obs)>1: bpy.ops.object.join()
    o=bpy.context.view_layer.objects.active; o.name=o.data.name="wear_%s_hunter"%item
    mw=o.matrix_world.copy(); o.parent=arm; o.matrix_parent_inverse=arm.matrix_world.inverted(); o.matrix_world=mw
    bpy.ops.object.select_all(action="DESELECT"); arm.select_set(True); o.select_set(True); bpy.context.view_layer.objects.active=arm
    p=os.path.join(OUT,"wear_%s_hunter.glb"%item)
    bpy.ops.export_scene.gltf(filepath=p,export_format="GLB",use_selection=True,export_animations=False)
    print("EXPORT",os.path.basename(p),"%d triangoli, %d vertici, %d KB"%(len(arrays(o.data)[1]),len(o.data.vertices),os.path.getsize(p)//1024))
