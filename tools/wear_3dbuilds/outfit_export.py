# Outfit sopra una base, 7) i capi in .glb sullo scheletro del v10, un materiale per capo con le sue texture (tinte piatte se non sono ancora dipinte), e items.json per
# to_godot.py. blender --background --factory-startup --python outfit_export.py -- <outfit>
import sys,os,json,importlib; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from common import *
import export as Ex
O=importlib.import_module("outfit_"+sys.argv[sys.argv.index("--")+1]); WORK=os.path.abspath(O.WORK); OUT=os.path.join(WORK,"glb"); os.makedirs(os.path.join(OUT,"cut"),exist_ok=True)
bpy.ops.wm.open_mainfile(filepath=os.path.join(WORK,"work.blend")); arm=bpy.data.objects["Armature"]; arm.hide_set(False); arm.data.pose_position="REST"
def flat(n):
    m=bpy.data.materials.new(n); m.use_nodes=True; m.use_backface_culling=False; b=next(x for x in m.node_tree.nodes if x.type=="BSDF_PRINCIPLED"); b.inputs["Base Color"].default_value=bpy.data.objects[n+"_low"].color; b.inputs["Roughness"].default_value=.8; return m
for item,x in O.ITEMS.items():
    painted=os.path.exists(os.path.join(WORK,"tex",item+"_color.jpg")); one=Ex.mat(WORK,item,O.ID) if painted else None
    Ex.write(arm,[bpy.data.objects[n+"_low"] for n in x["pieces"]],[one or flat(n) for n in x["pieces"]],"wear_%s_%s"%(item,O.ID),OUT)
json.dump({k:dict(slot=x["slot"],hides=x["hides"],name=x["name"]) for k,x in O.ITEMS.items()},open(os.path.join(OUT,"cut","items.json"),"w"))
