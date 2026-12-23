# 5) i quattro capi in .glb sullo scheletro del v10: casacca + maniche insieme, un colore di prova per materiale (texture dopo)
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from common import *
OUT=sys.argv[sys.argv.index("--")+1]; os.makedirs(OUT,exist_ok=True)
bpy.ops.wm.open_mainfile(filepath=os.path.join(WORK,"work.blend"))
arm=bpy.data.objects["Armature"]; arm.hide_set(False); arm.data.pose_position="REST"
def mat(n):
    m=bpy.data.materials.new("hunter_"+n); m.use_nodes=True; b=next(x for x in m.node_tree.nodes if x.type=="BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value=[c**2.2 for c in COL[n][:3]]+[1]; b.inputs["Roughness"].default_value=.85; b.inputs["Metallic"].default_value=0; m.use_backface_culling=False; return m
for item,parts in {"coat":("coat","sleeves"),"trousers":("trousers",),"boots":("boots",),"bracers":("gloves",)}.items():
    obs=[]
    for n in parts:
        o=bpy.data.objects[n+"_low"]; d=o.copy(); d.data=o.data.copy(); bpy.context.scene.collection.objects.link(d); d.hide_set(False); d.data.materials.clear(); d.data.materials.append(mat(n)); obs.append(d)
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
