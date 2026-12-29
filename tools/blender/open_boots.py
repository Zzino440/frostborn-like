# Stivali per l'icona: via il tappo in cima, così si vede dentro come negli altri. blender --background --python open_boots.py -- <stivali.glb> <aperti.glb>, poi render_icon.py
import sys, bpy, bmesh
src,out=sys.argv[sys.argv.index("--")+1:][:2]
bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=src)
for o in [o for o in bpy.data.objects if o.type=="MESH" and len(o.data.polygons)>100]:
    bm=bmesh.new(); bm.from_mesh(o.data); top=max(v.co.z for v in bm.verts); ax=2
    zs=[v.co.z for v in bm.verts]; ys=[v.co.y for v in bm.verts]
    if max(ys)-min(ys)>max(zs)-min(zs): ax=1; top=max(ys)
    lid=[f for f in bm.faces if abs(f.normal[ax])>.75 and f.calc_center_median()[ax]>top-.03]
    print("LID",o.name,len(lid),"asse",ax,round(top,3)); bmesh.ops.delete(bm,geom=lid,context="FACES"); bm.to_mesh(o.data); bm.free()
bpy.ops.export_scene.gltf(filepath=out,export_format="GLB",export_vertex_color="NONE")
