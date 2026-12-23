# Funzioni comuni: import STL, viste affiancate con Workbench
import bpy, bmesh, os, math, sys
import numpy as np
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree
SCULPT=os.path.abspath("art/wear_bases/hunter/sculpt")          # scultura di 3D Builds e corpo su cui è disegnata; si lancia dalla radice del progetto
WORK=os.path.abspath("art/blender/items/wear/hunter")           # .blend, .glb e pose di lavoro: solo in locale, si rifanno con run.sh
PIECES=("coat","sleeves","trousers","boots","gloves")
ATLAS={"coat":(("coat","sleeves"),1024),"trousers":(("trousers",),512),"boots":(("boots",),512),"bracers":(("gloves",),512)}   # capo: pezzi nella stessa texture, lato in pixel
COL={"coat":(.36,.21,.10,1),"sleeves":(.24,.29,.19,1),"trousers":(.20,.18,.13,1),"boots":(.20,.10,.055,1),"gloves":(.26,.14,.07,1),"body":(.62,.42,.33,1)}

def import_stl(path,name,scale=0.001):
    raw=open(path,"rb").read(); k=int.from_bytes(raw[80:84],"little")
    a=np.frombuffer(raw[84:],dtype=np.dtype([("n","<f4",3),("v","<f4",(3,3)),("a","<u2")]),count=k)
    v=a["v"].reshape(-1,3).astype(np.float64)
    u,inv=np.unique(v.round(3),axis=0,return_inverse=True); f=inv.reshape(-1,3)
    f=f[(f[:,0]!=f[:,1])&(f[:,1]!=f[:,2])&(f[:,2]!=f[:,0])]
    me=bpy.data.meshes.new(name); me.from_pydata((u*scale).tolist(),[],f.tolist()); me.update()
    o=bpy.data.objects.new(name,me); bpy.context.scene.collection.objects.link(o)
    return o

def arrays(me):
    n=len(me.vertices); co=np.empty(n*3,np.float32); me.vertices.foreach_get("co",co)
    me.calc_loop_triangles(); t=np.empty(len(me.loop_triangles)*3,np.int32); me.loop_triangles.foreach_get("vertices",t)
    return co.reshape(-1,3).astype(np.float64),t.reshape(-1,3)

def vnormals(co,f):
    s=np.cross(co[f[:,1]]-co[f[:,0]],co[f[:,2]]-co[f[:,0]]); out=np.zeros_like(co)
    for i in range(3): np.add.at(out,f[:,i],s)
    return out/np.linalg.norm(out,axis=1,keepdims=True).clip(1e-15)

def edges_of(f):
    e=np.sort(np.concatenate([f[:,[0,1]],f[:,[1,2]],f[:,[2,0]]]),1); e,c=np.unique(e,axis=0,return_counts=True); return e,c

def smooth(x,e,times,amount=.5):
    a,b=e.T; cnt=np.bincount(e.ravel(),minlength=len(x)).clip(1)
    sh=(-1,)+(1,)*(x.ndim-1)
    for _ in range(times):
        t=np.zeros_like(x); np.add.at(t,a,x[b]); np.add.at(t,b,x[a]); x=x+(t/cnt.reshape(sh)-x)*amount
    return x

def views(path,shots,size=(520,760),cols=4,wire=False,transparent=False):
    """shots: lista di (direzione da cui si guarda, centro, altezza inquadrata in m)."""
    sc=bpy.context.scene; r=sc.render; r.engine="BLENDER_WORKBENCH"
    sh=sc.display.shading; sh.light="STUDIO"; sh.color_type="OBJECT"; sh.show_cavity=True; sh.cavity_type="BOTH"; sh.show_shadows=False
    sh.show_backface_culling=False
    sc.display.render_aa="8"; r.resolution_x,r.resolution_y=size; r.resolution_percentage=100; r.film_transparent=False
    sc.world=sc.world or bpy.data.worlds.new("w"); sc.world.color=(.55,.55,.56); sh.background_type="WORLD"
    r.image_settings.file_format="PNG"
    cam=bpy.data.objects.get("cam_v") or bpy.data.objects.new("cam_v",bpy.data.cameras.new("cam_v"))
    if cam.name not in sc.collection.objects: sc.collection.objects.link(cam)
    cam.data.type="ORTHO"; cam.data.clip_end=50; sc.camera=cam; out=[]
    for i,(d,c,h) in enumerate(shots):
        d=Vector(d).normalized(); c=Vector(c); cam.location=c+d*8; cam.data.ortho_scale=h*max(1,size[0]/size[1]) if size[0]>size[1] else h
        cam.data.sensor_fit="VERTICAL" if size[1]>=size[0] else "HORIZONTAL"
        cam.rotation_euler=(-d).to_track_quat("-Z","Y").to_euler()
        p=path+".%02d.png"%i; r.filepath=p; bpy.ops.render.render(write_still=True); out.append(p)
    ims=[]
    for p in out:
        im=bpy.data.images.load(p); w,h_=im.size; a=np.empty(w*h_*4,np.float32); im.pixels.foreach_get(a); ims.append(a.reshape(h_,w,4)[::-1]); bpy.data.images.remove(im); os.remove(p)
    rows=[]
    for i in range(0,len(ims),cols):
        row=ims[i:i+cols]
        while len(row)<min(cols,len(ims)): row.append(np.ones_like(ims[0])*.55)
        rows.append(np.concatenate(row,1))
    a=np.concatenate(rows,0)[::-1]; im=bpy.data.images.new("sheet",a.shape[1],a.shape[0]); im.pixels.foreach_set(a.astype(np.float32).ravel()); im.filepath_raw=path; im.file_format="PNG"; im.save(); bpy.data.images.remove(im)
    print("SHEET",path)
