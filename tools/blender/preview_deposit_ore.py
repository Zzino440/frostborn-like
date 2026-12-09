"""Anteprima di un giacimento con grumi finti di minerale e alone dipinto nella texture (per giudicare gli incastri).

Uso: blender.exe --background --factory-startup --python tools/blender/preview_deposit_ore.py -- <giacimento.glb> <out.glb> <colore_grumo r,g,b> <colore_alone r,g,b> [raggio_alone_m]
poi preview_model.py su <out.glb>. Ferro provato: 0.30,0.15,0.07 0.55,0.32,0.20 0.34. Solo anteprima: i grumi veri sono modelli a parte e l alone lo fa lo shader.
"""
import bpy, sys, random
import numpy as np
from mathutils import Vector
a=sys.argv[sys.argv.index("--")+1:]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=a[0])
ore=tuple(float(x) for x in a[2].split(",")); halo=np.array([float(x) for x in a[3].split(",")])
R=float(a[4]) if len(a)>4 else 0.30
rock=bpy.data.objects["Boulder"]; me=rock.data
pts=[rock.matrix_world.inverted()@o.matrix_world.translation for o in bpy.context.scene.objects if o.name.startswith("Ore_")]
pb=next(n for n in rock.active_material.node_tree.nodes if n.type=="BSDF_PRINCIPLED")
img=pb.inputs["Base Color"].links[0].from_node.image
W,H=img.size; px=np.array(img.pixels[:]).reshape(H,W,4)
np.random.seed(1)
w_v=np.array([max(0.0,1-min((v.co-q).length for q in pts)/R) for v in me.vertices])**1.4
uv=me.uv_layers.active.data
me.calc_loop_triangles()
for t in me.loop_triangles:
    ws=w_v[list(t.vertices)]
    if ws.max()<=0: continue
    P=np.array([[uv[l].uv[0]*W, uv[l].uv[1]*H] for l in t.loops])
    x0,y0=np.floor(P.min(0)).astype(int); x1,y1=np.ceil(P.max(0)).astype(int)
    xs,ys=np.meshgrid(np.arange(max(x0,0),min(x1+1,W)),np.arange(max(y0,0),min(y1+1,H)))
    if xs.size==0: continue
    q=np.stack([xs+0.5,ys+0.5],-1)
    v0,v1=P[1]-P[0],P[2]-P[0]; d=v0[0]*v1[1]-v0[1]*v1[0]
    if abs(d)<1e-9: continue
    r=q-P[0]; b1=(r[...,0]*v1[1]-r[...,1]*v1[0])/d; b2=(v0[0]*r[...,1]-v0[1]*r[...,0])/d; b0=1-b1-b2
    ins=(b0>=-0.02)&(b1>=-0.02)&(b2>=-0.02)
    w=(b0*ws[0]+b1*ws[1]+b2*ws[2]).clip(0,1)[ins]
    sel=px[ys[ins],xs[ins],:3]
    col=sel*(1-w[:,None])+sel*halo*w[:,None]
    fl=(np.random.rand(len(w))<0.10*w) & (w>0.35)
    col[fl]=np.array(ore)*1.3
    px[ys[ins],xs[ins],:3]=col
img.pixels[:]=px.ravel(); img.pack()
m=bpy.data.materials.new("ore"); m.use_nodes=True
bs=next(n for n in m.node_tree.nodes if n.type=="BSDF_PRINCIPLED")
bs.inputs["Base Color"].default_value=(*ore,1); bs.inputs["Metallic"].default_value=0.75; bs.inputs["Roughness"].default_value=0.35
random.seed(5)
ores=sorted([o for o in bpy.context.scene.objects if o.name.startswith("Ore_")], key=lambda o:o.name)
def chunk(mw, r, stretch):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=r)
    g=bpy.context.active_object
    for v in g.data.vertices: v.co*=random.uniform(0.8,1.2)
    g.matrix_world=mw
    g.scale=stretch
    g.data.materials.append(m)
    return g
# grumi incastonati: lenti piatte che riempiono la cavità, cima appena sopra la superficie, bordo coperto dalla roccia
for o in ores:
    mw=o.matrix_world.copy()
    chunk(mw, 0.13, (1.15,0.85,0.45))
    g=chunk(mw.copy(), 0.06, (1.2,1,0.7)); g.location=mw@Vector((random.uniform(-0.05,0.05),random.uniform(-0.04,0.04),0.03))
for a_,b_ in zip(ores,ores[1:]):                                          # minerale che riempie il solco
    pa,pb_=a_.matrix_world.translation,b_.matrix_world.translation
    n=max(1,int((pb_-pa).length/0.07))
    for k in range(1,n):
        g=chunk(a_.matrix_world.copy(), 0.045, (1.4,0.9,0.6)); g.location=pa.lerp(pb_,k/n)
bpy.ops.export_scene.gltf(filepath=a[1], export_format="GLB", export_yup=True, export_apply=True)
