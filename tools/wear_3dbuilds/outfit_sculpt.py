# Outfit scolpito da script (tools/sculpt/<outfit>.py, volumi al posto di 3D Builds): dalla mesh e dalle texture di tools/sculpt/build.py a low.blend e tex/, cioè quello
# che per gli altri outfit fanno low, uv, bake e paint. Poi la catena è la stessa: pesi, prova nei gesti, export. Lo lancia outfit.sh (passo sculpt).
# blender --background --factory-startup --python outfit_sculpt.py -- <outfit>
import sys,os,importlib; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from common import *
O=importlib.import_module("outfit_"+sys.argv[sys.argv.index("--")+1]); OUT=os.path.abspath(O.WORK); os.makedirs(os.path.join(OUT,"tex"),exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True); D=np.load(os.path.join(OUT,"mesh.npz"),allow_pickle=True)
def islands(n,f):
    """a quale pezzo staccato appartiene ogni vertice"""
    k=np.arange(n)
    while True:
        m=k.copy(); np.minimum.at(m,f.ravel(),np.repeat(k[f].min(1),3)); m=m[m]
        if (m==k).all(): return np.unique(k,return_inverse=True)[1].ravel()
        k=m
def build(n):
    v,no,uv,t=(D[n+"/"+k] for k in ("v","n","uv","t")); v=v.astype(float); uv=np.c_[uv[:,0],1-uv[:,1]]
    if D[n+"/twin"]:                                                         # il gemello specchiato, coi triangoli girati; le metà di uno stesso pezzo si saldano sulla linea di mezzo
        m=np.array([-1,1,1]); t=np.concatenate([t,t[:,::-1]+len(v)]); v=np.concatenate([v,v*m]); no=np.concatenate([no,no*m]); uv=np.concatenate([uv,uv])
    _,i,inv=np.unique(v.round(5),axis=0,return_index=True,return_inverse=True); f=inv.ravel()[t]; ok=(f[:,0]!=f[:,1])&(f[:,1]!=f[:,2])&(f[:,2]!=f[:,0]); t,f=t[ok],f[ok]      # le UV aprono le cuciture, i pesi no
    _,k=np.unique(np.sort(f,1),axis=0,return_index=True); k.sort(); t,f=t[k],f[k]
    me=bpy.data.meshes.new(n+"_low"); me.from_pydata(v[i].tolist(),[],f.tolist()); me.uv_layers.new(name="UVMap").data.foreach_set("uv",uv[t.ravel()].astype(np.float32).ravel()); me.shade_smooth(); me.update()
    if len(me.polygons)!=len(f): raise SystemExit("VUOTO "+n)
    me.normals_split_custom_set(no[t.ravel()].tolist())
    if "kind" in O.PIECES[n]:                                                # pezzi rigidi: ognuno un peso solo, preso dalla cima
        u=islands(len(i),f); co=v[i]; A=np.array([co[u==j][co[u==j][:,2]>=np.quantile(co[u==j][:,2],.8)].mean(0) for j in range(u.max()+1)])[u]
        me.attributes.new("unit","INT","POINT").data.foreach_set("value",u.astype(np.int32)); me.attributes.new("anchor","FLOAT_VECTOR","POINT").data.foreach_set("vector",A.astype(np.float32).ravel())
    o=bpy.data.objects.new(n+"_low",me); bpy.context.scene.collection.objects.link(o); c=O.PIECES[n].get("color","#808080").lstrip("#"); o.color=[(int(c[j:j+2],16)/255)**2.2 for j in (0,2,4)]+[1]; return len(f)
T={n:build(n) for n in O.PIECES}
for k,x in O.ITEMS.items():
    s=sum(T[n] for n in x["pieces"]); print("LOW %s: %d triangoli (guida %d, %+d%%)  %s"%(k,s,x["guide"],round((s/x["guide"]-1)*100),"  ".join("%s %d"%(n,T[n]) for n in x["pieces"])))
    for what,ext in (("color","jpg"),("orm","jpg"),("normal","png")):
        im=bpy.data.images.load(os.path.join(OUT,"%s_%s.png"%(k,what))); p=os.path.join(OUT,"tex","%s_%s.%s"%(k,what,ext)); im.colorspace_settings.is_data=what!="color"
        if ext=="png": import shutil; shutil.copyfile(bpy.path.abspath(im.filepath),p)
        else: im.file_format="JPEG"; im.save(filepath=p,quality=93)
    im=bpy.data.images.load(os.path.join(OUT,"%s_glow.png"%k)); im.colorspace_settings.is_data=True; g=np.empty(len(im.pixels),np.float32); im.pixels.foreach_get(g); g=g.reshape(-1,4)[:,0]; p=os.path.join(OUT,"tex","%s_glow.jpg"%k)
    if os.path.exists(p): os.remove(p)
    if g.max()>.05:                                                          # quello che arde (quarto valore dei materiali di tools/sculpt): da brace spenta a viva, texture di emissione del capo
        e=bpy.data.images.new(k+"_glow",*im.size); c=np.ones((len(g),4),np.float32)
        for j,h in enumerate(((0,.42,.90,1.),(0,.05,.26,.58),(0,.008,.035,.17))): c[:,j]=np.interp(g,(0,.35,.7,1.),h)
        e.pixels.foreach_set(c.ravel()); e.file_format="JPEG"; e.save(filepath=p,quality=93)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT,"low.blend"))
