# Foto dei pezzi costruiti (STL, colore dal .part.txt) da angoli a scelta, in una tavola sola: il costruttore non regge la foto di un outfit intero.
# blender --background --factory-startup --python shot.py -- <body.stl> <out.png> "<cartella>[:pezzo+pezzo|:-pezzo+pezzo],…" "giro,altezza,x,y,z,campo;…" [lato]
# giro e altezza in gradi (0,0 = davanti), x y z = punto guardato e campo in mm; :-pezzi = tutti tranne quelli
import bpy,sys,os,re,math,numpy as np
from mathutils import Vector
A=sys.argv[sys.argv.index("--")+1:]; BODY,OUT,DIRS,VIEWS=A[:4]; W=int(A[4]) if len(A)>4 else 760; E=os.getcwd(); OUT=os.path.abspath(OUT)
bpy.ops.wm.read_factory_settings(use_empty=True); sc=bpy.context.scene
def load(p):
    d=open(p,"rb").read(); n=int.from_bytes(d[80:84],"little"); T=np.frombuffer(d[84:],dtype=np.dtype([("n","<f4",3),("v","<f4",(3,3)),("a","<u2")]),count=n)["v"].reshape(-1,3).astype(float); V,i=np.unique(np.round(T,3),axis=0,return_inverse=True); F=i.reshape(-1,3); return V/1000,F[(F[:,0]!=F[:,1])&(F[:,1]!=F[:,2])&(F[:,0]!=F[:,2])]      # senza triangoli degeneri: le normali pesate fanno cadere Blender
seen=set()
for q in DIRS.split(","):
    d,_,w=q.partition(":"); names=[f[:-4] for f in os.listdir(os.path.join(E,d)) if f.endswith(".stl") and os.path.exists(os.path.join(E,d,"project",f[:-4]+".part.txt"))]; pick=set(w.lstrip("-").split("+")) if w else None
    for n in names:
        if n in seen or n=="mannequin" or (pick and ((n in pick)==w.startswith("-"))): continue
        seen.add(n); c=re.search(r'color "#(\w{6})"',open(os.path.join(E,d,"project",n+".part.txt"),encoding="utf-8").read()).group(1); V,F=load(os.path.join(E,d,n+".stl")); me=bpy.data.meshes.new(n); me.from_pydata(V.tolist(),[],F.tolist()); me.update(); o=bpy.data.objects.new(n,me); sc.collection.objects.link(o); m=bpy.data.materials.new(n); m.diffuse_color=(*[(int(c[i:i+2],16)/255)**2.2 for i in(0,2,4)],1); m.metallic=.6 if re.search(r'material "(Brass|Silver)"',open(os.path.join(E,d,"project",n+".part.txt"),encoding="utf-8").read()) else 0; m.roughness=.45; me.materials.append(m); me.shade_smooth()
        if not n.startswith("fur"): me.set_sharp_from_angle(angle=.7); k=o.modifiers.new("w","WEIGHTED_NORMAL"); k.keep_sharp=True      # niente striature dove il costruttore lascia triangoli lunghi
V,F=load(BODY); me=bpy.data.meshes.new("body"); me.from_pydata(V.tolist(),[],F.tolist()); o=bpy.data.objects.new("body",me); sc.collection.objects.link(o); m=bpy.data.materials.new("body"); m.diffuse_color=(.58,.42,.33,1); me.materials.append(m); me.shade_smooth()
sc.render.engine="BLENDER_WORKBENCH"; s=sc.display.shading; s.light="STUDIO"; s.color_type="MATERIAL"; s.show_cavity=True; s.cavity_type="BOTH"; s.cavity_ridge_factor=.6; s.cavity_valley_factor=1.2; s.show_shadows=True; s.shadow_intensity=.35; s.show_specular_highlight=True; sc.display.render_aa="8"; sc.world=bpy.data.worlds.new("w"); sc.world.color=(.32,.34,.37); sc.render.film_transparent=False; sc.view_settings.view_transform="Standard"
cam=bpy.data.objects.new("cam",bpy.data.cameras.new("cam")); sc.collection.objects.link(cam); sc.camera=cam; cam.data.type="ORTHO"; cam.data.clip_end=20; sc.render.resolution_x=sc.render.resolution_y=W; im=[]
for v in VIEWS.split(";"):
    az,el,x,y,z,h=(float(k) for k in v.split(",")); a,e=math.radians(az),math.radians(el); d=Vector((math.sin(a)*math.cos(e),-math.cos(a)*math.cos(e),math.sin(e))); t=Vector((x,y,z))/1000; cam.location=t+d*6; cam.rotation_euler=(-d).to_track_quat("-Z","Y").to_euler(); cam.data.ortho_scale=h/1000; p=OUT[:-4]+"_t.png"; sc.render.filepath=p; bpy.ops.render.render(write_still=True); i=bpy.data.images.load(p); q=np.empty(W*W*4,np.float32); i.pixels.foreach_get(q); im.append(q.reshape(W,W,4)); bpy.data.images.remove(i); os.remove(p)
c=min(len(im),3) if len(im)!=4 else 2; r=math.ceil(len(im)/c); im+=[np.ones_like(im[0])]*(c*r-len(im)); T=np.concatenate([np.concatenate(im[k*c:k*c+c],1) for k in range(r)][::-1],0); o=bpy.data.images.new("o",T.shape[1],T.shape[0]); o.pixels.foreach_set(T.ravel()); o.filepath_raw=OUT; o.file_format="PNG"; o.save()
