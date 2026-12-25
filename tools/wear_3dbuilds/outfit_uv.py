# Outfit sopra una base, 2) UV: una texture sola per capo, con tutti i suoi pezzi. I grandi si aprono dove li cucirebbe un sarto (`cut` nel file dell'outfit), i piccoli
# hanno già la loro forma in piano da outfit_low.py; destra e sinistra, e le scaglie tutte uguali, usano la stessa zona (whole=True: no, il pezzo ha uno stemma da un lato solo). -- <outfit>
import sys,os,importlib; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from common import *
import uv as Uv
O=importlib.import_module("outfit_"+sys.argv[sys.argv.index("--")+1]); OUT=os.path.abspath(O.WORK); SIZE=getattr(O,"SIZE",1024)
def cut(kind,co,f):
    """spigoli da aprire di un pezzo tutto attaccato"""
    L=[l for l in Uv.loops(f,len(co)) if len(l)>(3 if kind in ("tube","arm") else 8)]; mid=[co[l].mean(0) for l in L]
    if not L or kind=="sleeves" and len(L)!=2: return []                      # ritaglio già aperto
    if kind=="vest":                                                        # fianchi e spalle
        hem,neck=(k(range(len(L)),key=lambda i:mid[i][2]) for k in (min,max)); out=[]
        for s in (1,-1):
            arm=L[max(range(len(L)),key=lambda i:s*mid[i][0])]; wrong=lambda p:0 if s*p[0]>0 else 50
            out+=Uv.path(co,f,[v for v in arm if co[v,2]<1.42],L[hem],lambda p:abs(p[1]-Uv.at(p[2],Uv.SIDE))/.012+wrong(p)); out+=Uv.path(co,f,L[neck],[v for v in arm if co[v,2]>1.42],lambda p:abs(p[1]+.008)/.012+wrong(p))
        return out
    if kind=="hood":                                                        # in mezzo: sopra la testa e dietro, poi sotto il mento
        lo,hi=sorted(range(len(L)),key=lambda i:mid[i][2]); return sum([Uv.path(co,f,L[hi],L[lo],lambda p:abs(p[0])/.006+(50 if w(p) else 0)) for w in (lambda p:p[1]<0 and p[2]<1.75,lambda p:p[1]>-.05 or p[2]>1.60)],[])
    if kind=="shirt":                                                       # metà cotta con la manica attaccata, in tre teli: sotto la manica e giù per il fianco, attorno alla manica (sta sotto lo spallaccio), in cima alla spalla
        B=np.concatenate(L); a,b=B[(co[B,0]>.50)],B[(co[B,2]<1.20)&(co[B,0]>.12)]; V=np.unique(f); close=lambda v,p:[v[np.linalg.norm(co[v]-p,axis=1).argmin()]]
        if not len(a) or not len(b): return []
        low=Uv.path(co,f,a,b,lambda p:Uv.around(p,0,Uv.ARM,(0,-1)) if p[0]>.25 else abs(p[1]-Uv.at(p[2],Uv.SIDE))/.012); top=close(V,(.243,.01,1.56))
        return low+sum([Uv.path(co,f,top,close(np.unique(low),(.243,.01,1.38)),lambda p:abs(p[0]-.243)/.012+(50 if s*(p[1]-.012)>0 else 0)) for s in (1,-1)],[])+Uv.path(co,f,top,B[co[B,2]>1.58],lambda p:abs(p[1]-np.interp(p[0],[.09,.24],[-.04,0]))/.012)
    if kind=="side":                                                        # metà giacca: sul fianco, da sotto l'ascella all'orlo, e in cima alla spalla
        B=np.concatenate(L); p=B[(co[B,2]>1.22)&(co[B,2]<1.42)&(co[B,0]>.10)]; arm=[v for v in min(L,key=lambda l:-co[l][:,0].mean()) if co[v,2]>1.45]; neck=[v for v in max(L,key=len) if co[v,2]>1.45]
        return Uv.path(co,f,[p[np.linalg.norm(co[p]-(.19,-.05,1.36),axis=1).argmin()]],B[co[B,2]<.78],lambda p:abs(p[1]-Uv.at(p[2],Uv.SIDE))/.012)+Uv.path(co,f,arm,neck,lambda p:abs(p[1]+.008)/.012)
    if kind=="mantle":                                                      # mantella: davanti e dietro, divisi in cima alle spalle
        lo,hi=min(range(len(L)),key=lambda i:-len(L[i])),max(range(len(L)),key=lambda i:mid[i][2]); return sum([Uv.path(co,f,L[hi],L[lo],lambda p:abs(p[1]+.005)/.012+(0 if s*p[0]>0 else 50)) for s in (1,-1)],[])
    if kind=="hat":                                                         # metà cappello: la calotta staccata sotto il cinturino
        B=np.concatenate(L); m=B[(co[B,0]<1e-5)&(co[B,2]>1.70)]; z=lambda p:abs(p[2]-1.814-.009*(-(p[1]+.04)/.13))/.004; return [] if not (co[m,1]<-.05).any() or not (co[m,1]>.0).any() else Uv.path(co,f,[min(m[co[m,1]<-.05],key=lambda i:z(co[i]))],[min(m[co[m,1]>.0],key=lambda i:z(co[i]))],z)
    if kind=="leg":                                                         # una gamba larga: solo l'interno
        leg=min(range(len(L)),key=lambda i:mid[i][2]); m=[v for v in np.unique(f) if co[v,0]<1e-5]; return Uv.path(co,f,[min(m,key=lambda i:co[i,2])],L[leg],lambda p:Uv.around(p,2,Uv.LEG,(-1,0)))
    if kind=="ring": return Uv.path(co,f,L[0],L[1],lambda p:0) if len(L)==2 else []      # piastra con un'apertura in mezzo: il cammino più corto fra i due bordi
    if kind in ("tube","arm") and len(L)<2: return []
    if kind=="arm": a,*_,b=sorted(range(len(L)),key=lambda i:mid[i][0]); return Uv.path(co,f,L[a],L[b],lambda p:Uv.around(p,0,Uv.ARM,(.35,-.94)))      # maniche e polsini: sotto il braccio
    if kind=="tube":                                                        # fasce e risvolti: dietro
        a,*_,b=sorted(range(len(L)),key=lambda i:mid[i][2]); return Uv.path(co,f,L[a],L[b],lambda p:Uv.around(p,2,Uv.BOOT,(0,1)))
    return Uv.seams(kind,co,f)
def split(f):
    """pezzi staccati"""
    i=Uv.islands(f,set()); return [f[i==k] for k in range(i.max()+1)]
def area(uv): d=uv[:,1:]-uv[:,:1]; return abs(d[:,0,0]*d[:,1,1]-d[:,0,1]*d[:,1,0])/2
def pack(uv,ids,margin):
    """incastra le isole (mm, sovrapposte tra loro) in un quadrato: per ognuna spostamento, rotazione e scala, come matrice 3x2"""
    go=0.; W=[]
    for i in range(ids.max()+1): p=uv[ids==i].reshape(-1,2); W.append((go-p[:,0].min(),-p[:,1].min())); go+=np.ptp(p[:,0])+20
    p=uv+np.array(W)[ids][:,None]; u,f=np.unique(p.reshape(-1,2).round(3),axis=0,return_inverse=True); f=f.reshape(-1,3); k=(f[:,0]!=f[:,1])&(f[:,1]!=f[:,2])&(f[:,2]!=f[:,0]); _,j=np.unique(np.sort(f,1),axis=0,return_index=True); k&=np.isin(np.arange(len(f)),j)
    me=bpy.data.meshes.new("pack"); me.from_pydata(np.c_[u,u[:,0]*0].tolist(),[],f[k].tolist()); o=bpy.data.objects.new("pack",me); bpy.context.scene.collection.objects.link(o); me.uv_layers.new(name="UVMap").data.foreach_set("uv",(p[k]/go).astype(np.float32).ravel())
    bpy.ops.object.select_all(action="DESELECT"); o.select_set(True); bpy.context.view_layer.objects.active=o; bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.pack_islands(udim_source="CLOSEST_UDIM",rotate=True,rotate_method="ANY",scale=True,merge_overlap=True,margin_method="FRACTION",margin=margin,shape_method="CONCAVE"); bpy.ops.object.mode_set(mode="OBJECT")
    q=np.empty(len(me.loops)*2,np.float32); me.uv_layers[0].data.foreach_get("uv",q); q=q.reshape(-1,3,2).astype(np.float64); bpy.data.objects.remove(o)
    return np.array([np.linalg.lstsq(np.c_[uv[k][ids[k]==i].reshape(-1,2),np.ones((ids[k]==i).sum()*3)],q[ids[k]==i].reshape(-1,2),rcond=None)[0] for i in range(ids.max()+1)])
bpy.ops.wm.open_mainfile(filepath=os.path.join(OUT,"low.blend")); sheets=[]
for item,x in O.ITEMS.items():
    P=[]; n=0
    for name in x["pieces"]:
        q=O.PIECES[name]; me=bpy.data.objects[name+"_low"].data; co,f=arrays(me)
        if "kind" in q:                                                     # piccoli: forma in piano già pronta, tranne le borse
            g=lambda k,d,t:(lambda b:(me.attributes[k].data.foreach_get({3:"vector",1:"value"}[d],b),b)[1])(np.empty(len(me.attributes[k].data)*d,t)); uv=g("flat",3,np.float32).reshape(-1,3,3)[:,:,:2].astype(np.float64); ids=g("isl",1,np.int32); t=np.isnan(uv).any((1,2))
            if t.any():
                e={}
                for i,y in enumerate(f):
                    for a,b in ((y[0],y[1]),(y[1],y[2]),(y[2],y[0])): e.setdefault((min(a,b),max(a,b)),set()).add(ids[i])
                _,w,z,_=Uv.flatten(co,f,[k for k,v in e.items() if len(v)>1]); uv=z*1000*np.sqrt(np.linalg.norm(np.cross(w[:,1]-w[:,0],w[:,2]-w[:,0]),axis=1).sum()/2/area(z).sum())
            half=np.ones(len(f),bool)
        else:
            half=np.ones(len(f),bool)
            if q.get("half") and not q.get("whole"): half=(co[f][:,:,0]>-1e-6).all(1); k=[frozenset(map(Uv.key,t)) for t in co[f]]; own={a for a,h in zip(k,half) if h}; half|=np.array([a not in own for a in k])      # una metà, più le facce a cavallo del mezzo
            if "sheet" in q: w=co[f[half]]; uv=q["sheet"](w.reshape(-1,3)).reshape(-1,3,2); ids=np.zeros(len(w),int)      # foglio deciso dall'outfit: (n, 3) in metri -> mm
            else: _,w,uv,ids=Uv.flatten(co,f[half],[s for y in split(f[half]) for s in cut(q["cut"],co,y)] if "cut" in q else [])
            uv=uv if "sheet" in q else uv*1000*np.sqrt(np.linalg.norm(np.cross(w[:,1]-w[:,0],w[:,2]-w[:,0]),axis=1).sum()/2/area(uv).sum())
        uv=uv*q.get("dens",1); P.append((name,me,co[f[half]],uv,ids+n)); n+=ids.max()+1
    T=pack(np.concatenate([p[3] for p in P]),np.concatenate([p[4] for p in P]),2.5/SIZE); Q,W=[],[]
    for name,me,w,uv,ids in P:
        uv=(np.concatenate([uv,np.ones(uv.shape[:2]+(1,))],2)[:,:,None]@T[ids][:,None])[:,:,0]
        if len(uv)==len(me.polygons): out,miss=uv,0
        else: out,miss=Uv.spread(me,w,uv)
        Uv.write(me,out); k=np.unique(np.c_[ids,uv.reshape(-1,6).round(5)],axis=0,return_index=True)[1]; Q.append(w[k]); W.append(uv[k])
        if miss: print("UV %s: %d facce senza"%(name,miss))
    sheets.append(Uv.report("%s, %d isole"%(item,n),np.concatenate(Q),np.concatenate(W),SIZE))
Uv.picture(sheets,os.path.join(OUT,"uv.png")); bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT,"low.blend"))
