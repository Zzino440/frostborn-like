# Corpo del gioco → body.stl e body.json (millimetri, T-pose, giunture e linee dei capi) per disegnarci sopra: -- <corpo.glb> <cartella> tools/blender/wear_rules.py
import bpy,sys,json,bmesh
from mathutils import Vector
src,out,rules=sys.argv[sys.argv.index("--")+1:]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
ms=[o for o in bpy.data.objects if o.type=="MESH"]
arm=next(o for o in bpy.data.objects if o.type=="ARMATURE"); arm.name="Armature"
for o in ms: print("MESH",o.name,len(o.data.polygons),[round(v,3) for v in o.dimensions])
arm.data.pose_position="REST"; bpy.context.view_layer.update()
NS={"__name__":"wear_rules"}; exec(open(rules,encoding="utf-8").read(),NS); L=NS["lines"]()
J={b.name:[round(v*1000,1) for v in arm.matrix_world@b.head_local] for b in arm.data.bones}
bm=bmesh.new(); dg=bpy.context.evaluated_depsgraph_get()
for o in ms:
    if not o.name.startswith("body") : print("skip",o.name); continue
    me=o.evaluated_get(dg).to_mesh(); me.transform(o.matrix_world); bm.from_mesh(me)
bmesh.ops.remove_doubles(bm,verts=bm.verts,dist=1e-4)
bmesh.ops.holes_fill(bm,edges=[e for e in bm.edges if e.is_boundary],sides=0)
bmesh.ops.triangulate(bm,faces=bm.faces)
bmesh.ops.recalc_face_normals(bm,faces=bm.faces)
print("BOUNDARY",sum(e.is_boundary for e in bm.edges),"TRIS",len(bm.faces))
me=bpy.data.meshes.new("body"); 
for v in bm.verts: v.co*=1000
bm.to_mesh(me); ob=bpy.data.objects.new("bodyout",me); bpy.context.scene.collection.objects.link(ob)
bpy.ops.object.select_all(action="DESELECT"); ob.select_set(True); bpy.context.view_layer.objects.active=ob
bpy.ops.wm.stl_export(filepath=out+"/body.stl",export_selected_objects=True)
json.dump({"lines":{k:v*1000 for k,v in L.items()},"joints":J},open(out+"/body.json","w"),indent=0)
print(json.dumps({k:round(v*1000) for k,v in L.items()})); print({k:v for k,v in J.items() if k.endswith((".L","spine","chest","neck","head","hips","upperChest")) and not any(s in k for s in("index","middle","ring","pinky","thumb","f_"))})
