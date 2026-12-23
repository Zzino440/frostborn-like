# 2) riduzione dei triangoli: metà specchiata per i capi simmetrici, casacca intera
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from common import *
from pits import pits,heal,rings
SMOOTH={"coat":12,"sleeves":6,"trousers":8,"boots":6,"gloves":4}
TARGET={"coat":3500,"sleeves":1500,"trousers":3000,"boots":2500,"gloves":2500}
def ramp(x,a,b): t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
def bump(x,c,w): return np.exp(-((x-c)/w)**2)
# dove servono più triangoli (0..1): giunture, aperture
def need(n,co,edge):
    x,z=np.abs(co[:,0]),co[:,2]
    if n=="coat": return np.maximum.reduce([bump(x,.20,.07)*ramp(z,1.25,1.35),.8*bump(co[:,0],-.02,.07)*ramp(-z,-.95,-.85)*(co[:,1]<0),ramp(z,1.53,1.57),.35*bump(z,1.02,.10),edge])
    if n=="sleeves": return np.maximum.reduce([.7*bump(x,.24,.05),.9*bump(x,.468,.06),edge*.6])
    if n=="trousers": return np.maximum.reduce([.9*bump(z,.50,.07),.5*bump(z,.93,.06),edge*.5])*(1-.8*ramp(-z,-.44,-.40))
    if n=="boots": return np.maximum.reduce([.7*bump(z,.10,.05),.5*ramp(-z,-.06,-.02),edge*.7])
    if n=="gloves": return np.maximum.reduce([.9*ramp(x,.80,.86),.5*bump(x,.735,.04),edge*.5])
def taubin(me,times):
    """toglie i dentini della griglia: superficie liscia, bordi lisciati lungo se stessi, volume invariato"""
    co,f=arrays(me); e,k=edges_of(f); b=e[k==1]; bd=np.zeros(len(co),bool); bd[b.ravel()]=True
    def lap(x,E):
        c=np.bincount(E.ravel(),minlength=len(x)).clip(1); t=np.zeros_like(x); np.add.at(t,E[:,0],x[E[:,1]]); np.add.at(t,E[:,1],x[E[:,0]]); return t/c[:,None]-x
    for _ in range(times):
        for a in (.5,-.53):
            d=lap(co,e); d[bd]=lap(co,b)[bd]; co=co+a*d
    me.vertices.foreach_set("co",co.astype(np.float32).ravel()); me.update()
def mirror(bm):
    for v in bm.verts:
        if abs(v.co.x)<1e-4: v.co.x=0
    r=bmesh.ops.duplicate(bm,geom=bm.verts[:]+bm.edges[:]+bm.faces[:]); vs=[x for x in r["geom"] if isinstance(x,bmesh.types.BMVert)]
    for v in vs: v.co.x*=-1
    bmesh.ops.reverse_faces(bm,faces=[x for x in r["geom"] if isinstance(x,bmesh.types.BMFace)])
    bmesh.ops.remove_doubles(bm,verts=[v for v in bm.verts if v.co.x==0],dist=1e-6)
def wrong(co,f,T,dn,df):
    """facce che guardano da un'altra parte rispetto alla scultura che hanno sotto (non quelle vicine ai bordi: lì ci sono due strati)"""
    e,k=edges_of(f); bd=np.zeros(len(co),bool); bd[e[k==1].ravel()]=True; near=rings(e,len(co),bd,3)
    n=np.cross(co[f[:,1]]-co[f[:,0]],co[f[:,2]]-co[f[:,0]]); n/=np.linalg.norm(n,axis=1,keepdims=True).clip(1e-15); out=[]
    for i,t in enumerate(f):
        if near[t].all(): continue
        if n[i]@dn[df[T.find_nearest(Vector(co[t].mean(0)))[2]]].mean(0)<.25: out.append(i)
    return out
def unfold(me,n,dense):
    """triangoli ripiegati dalla riduzione: si girano gli spigoli attorno; se non basta il vertice torna fra i vicini, sempre sulla scultura"""
    dc,df=dense; T=BVHTree.FromPolygons(dc.tolist(),df.tolist()); dn=vnormals(dc,df); start=None
    for turn in range(16):
        co,f=arrays(me); g=wrong(co,f,T,dn,df)
        if start is None: start=len(g)
        if not g: break
        bm=bmesh.new(); bm.from_mesh(me); bm.verts.ensure_lookup_table(); vs={bm.verts[i] for k in g for i in f[k]}
        fs={x for v in vs for x in v.link_faces}
        if turn%2==0:
            es=[x for x in {x for q in fs for x in q.edges} if not x.is_boundary and all(y in fs for y in x.link_faces)]
            bmesh.ops.beautify_fill(bm,faces=list(fs),edges=es,use_restrict_tag=False,method="ANGLE")
        else:
            for v in vs:
                if not v.is_boundary: m=sum((x.other_vert(v).co for x in v.link_edges),Vector())/len(v.link_edges); v.co=T.find_nearest(v.co.lerp(m,.5))[0]
        bm.to_mesh(me); bm.free(); me.update()
    co,f=arrays(me); print("UNFOLD %s: %d facce ripiegate -> %d in %d giri"%(n,start,len(wrong(co,f,T,dn,df)),turn))
def ends(me,n):
    """7 mm per stare nelle linee del gioco (wear_lengths.py): fondo delle braghe alla caviglia, polsino del guanto dopo i 0,575"""
    co,_=arrays(me)
    if n=="trousers": co[:,2]-=.007*(1-ramp(co[:,2],.093,.16))
    if n=="gloves": co[:,0]+=np.sign(co[:,0])*.007*(1-ramp(np.abs(co[:,0]),.569,.64))
    me.vertices.foreach_set("co",co.astype(np.float32).ravel()); me.update()
def reduce(o,n,target,half):
    me=o.data.copy(); co,f=arrays(me); e,c=pits(co,f); h=heal(co,e,c); me.vertices.foreach_set("co",h.astype(np.float32).ravel()); me.update()
    print("HEAL %s: %d puntini chiusi, spostamento massimo %.1f mm"%(n,len(c),np.linalg.norm(h-co,axis=1).max()*1000)); taubin(me,SMOOTH[n]); d=bpy.data.objects.new(n+"_low",me); bpy.context.scene.collection.objects.link(d); d.color=COL[n]
    h=bpy.data.objects.new(n+"_dense",me.copy()); bpy.context.scene.collection.objects.link(h); h.hide_render=True; ends(h.data,n)      # da qui bake.py copia il rilievo
    whole=False
    if half:
        bm=bmesh.new(); bm.from_mesh(me)
        bmesh.ops.bisect_plane(bm,geom=bm.verts[:]+bm.edges[:]+bm.faces[:],plane_co=(0,0,0),plane_no=(1,0,0),clear_inner=True,dist=1e-5)
        if whole: mirror(bm)
        else: target//=2
        bm.to_mesh(me); bm.free()
    co,f=arrays(me); dense=(co,f); e,k=edges_of(f); rim=np.zeros(len(co)); b=e[k==1]; b=b[(np.abs(co[b][:,:,0])>1e-4).any(1)]; w=need(n,co,rim)*.9
    if n=="trousers": w[(np.abs(co[:,0])<3e-3)&(co[:,2]>1.095)]=1; w=np.maximum(w,.9*(np.abs(co[:,0])<2e-3))   # la cucitura in mezzo resta dritta
    g=d.vertex_groups.new(name="need")
    for i,v in enumerate(w): g.add([i],float(1-v),"REPLACE")     # il gruppo pesa quanto si può togliere
    bpy.context.view_layer.objects.active=d
    m=d.modifiers.new("dec","DECIMATE"); m.decimate_type="COLLAPSE"; m.use_collapse_triangulate=True
    if whole: m.use_symmetry=True; m.symmetry_axis="X"
    m.vertex_group="need"; m.vertex_group_factor=2e-4; m.ratio=target/len(f)
    # col gruppo il conto finale non è quello chiesto: si cerca il rapporto giusto
    lo,hi=0.0,min(1,8*target/len(f))
    for _ in range(14):
        m.ratio=(lo+hi)/2; bpy.context.view_layer.update(); ev=d.evaluated_get(bpy.context.evaluated_depsgraph_get()); c=len(ev.data.polygons)
        if c>target: hi=m.ratio
        else: lo=m.ratio
    m.ratio=lo
    with bpy.context.temp_override(object=d,active_object=d,selected_objects=[d]): bpy.ops.object.modifier_apply(modifier="dec")
    d.vertex_groups.clear(); unfold(d.data,n,dense)
    if half and not whole:
        bm=bmesh.new(); bm.from_mesh(d.data); mirror(bm); bm.to_mesh(d.data); bm.free()
    ends(d.data,n); d.data.shade_smooth(); return d
if __name__=="__main__":
    bpy.ops.wm.open_mainfile(filepath=os.path.join(WORK,"shell.blend"))
    for n in PIECES:
        s=bpy.data.objects[n+"_shell"]; d=reduce(s,n,TARGET[n],n!="coat")
        hc,hf=arrays(s.data); lc,lf=arrays(d.data); A=BVHTree.FromPolygons(hc.tolist(),hf.tolist()); B=BVHTree.FromPolygons(lc.tolist(),lf.tolist())
        h2l=np.array([B.find_nearest(Vector(p))[3] for p in hc[::3]])*1000; l2h=np.array([A.find_nearest(Vector(p))[3] for p in lc])*1000
        e,k=edges_of(lf); ang=[]
        t=lc[lf]; q=np.stack([np.linalg.norm(t[:,i]-t[:,(i+1)%3],axis=1) for i in range(3)],1); area=np.linalg.norm(np.cross(t[:,1]-t[:,0],t[:,2]-t[:,0]),axis=1)/2
        print("LOW %s: %d triangoli (da %d), scarto medio %.2f mm, 99%% %.1f, max %.1f; bordi %d, >2 facce %d, triangoli a lama %d"%(n,len(lf),len(hf),h2l.mean(),np.percentile(h2l,99),max(h2l.max(),l2h.max()),(k==1).sum(),(k>2).sum(),(area/(q.max(1)**2)<.05).sum()))
        s.hide_render=True
        j=int(np.argmax([B.find_nearest(Vector(p))[3] for p in hc])); print("   scarto massimo a",(hc[j]*1000).round())
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(WORK,"low.blend"))
    A=[((0,-1,.05),(0,0,.92),2.0),((.9,-1,.5),(0,0,.95),2.0),((0,1,.05),(0,0,.92),2.0),((.3,-.6,-1),(0,0,.95),2.0)]
    views(os.path.join(WORK,"low.png"),A,size=(900,900),cols=2)
    for n in PIECES:
        o=bpy.data.objects[n+"_low"]; w=o.copy(); w.data=o.data; w.name=n+"_w"; bpy.context.scene.collection.objects.link(w); w.color=(0,0,0,1); m=w.modifiers.new("w","WIREFRAME"); m.thickness=.0012; m.use_boundary=True; m.use_even_offset=False
    views(os.path.join(WORK,"low_wire.png"),A,size=(900,900),cols=2)
