# Outfit sopra una base, 7) i capi in .glb sullo scheletro del v10, un materiale per capo con le sue texture (tinte piatte se non sono ancora dipinte), e items.json per
# to_godot.py. blender --background --factory-startup --python outfit_export.py -- <outfit>
import sys,os,json,importlib; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from common import *
import export as Ex
O=importlib.import_module("outfit_"+sys.argv[sys.argv.index("--")+1]); WORK=os.path.abspath(O.WORK); OUT=os.path.join(WORK,"glb"); os.makedirs(os.path.join(OUT,"cut"),exist_ok=True)
bpy.ops.wm.open_mainfile(filepath=os.path.join(WORK,"work.blend")); arm=bpy.data.objects["Armature"]; arm.hide_set(False); arm.data.pose_position="REST"
def flat(n):
    m=bpy.data.materials.new(n); m.use_nodes=True; m.use_backface_culling=False; b=next(x for x in m.node_tree.nodes if x.type=="BSDF_PRINCIPLED"); b.inputs["Base Color"].default_value=bpy.data.objects[n+"_low"].color; b.inputs["Roughness"].default_value=.8; return m
def named(n):
    """solo il nome, e il colore dei vertici da scrivere nel .glb se il pelo ce l'ha"""
    m=bpy.data.materials.new(n); m.use_nodes=True; t=m.node_tree; b=next(x for x in t.nodes if x.type=="BSDF_PRINCIPLED")
    if any("Color" in m.color_attributes for m in FU): v=t.nodes.new("ShaderNodeVertexColor"); v.layer_name="Color"; t.links.new(v.outputs["Color"],b.inputs["Base Color"])
    return m
FU=[bpy.data.objects[n+"_low"].data for x in O.ITEMS.values() for n in x.get("fur",())]
if any("Color" in m.color_attributes for m in FU):               # le frange senza tinta: bianche, sennò unite alle carte tinte verrebbero nere
    for m in FU:
        if "Color" not in m.color_attributes: m.color_attributes.new("Color","FLOAT_COLOR","POINT").data.foreach_set("color",[1.]*4*len(m.vertices))
fur=named(O.ID+"_fur") if hasattr(O,"FUR") else None      # solo il nome: in Godot il materiale vero è <ID>_fur.tres, uno per tutti i capi (to_godot.py)
for item,x in O.ITEMS.items():
    painted=os.path.exists(os.path.join(WORK,"tex",item+"_color.jpg")); one=Ex.mat(WORK,item,getattr(O,"MAT",O.ID)) if painted else None
    Ex.write(arm,[bpy.data.objects[n+"_low"] for n in (*x["pieces"],*x.get("fur",()))],[one or flat(n) for n in x["pieces"]]+[fur]*len(x.get("fur",())),"wear_%s_%s"%(item,O.ID),OUT)
json.dump({k:dict(slot=x["slot"],hides=x["hides"],name=x["name"],fur=bool(x.get("fur"))) for k,x in O.ITEMS.items()},open(os.path.join(OUT,"cut","items.json"),"w"))
