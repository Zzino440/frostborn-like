# 3) UV: cuciture dove stanno in un vestito vero (fianchi, sprone, colletto, sotto la manica, interno gamba, dietro lo stivale);
#    i capi simmetrici usano la stessa metà di texture per destra e sinistra, quindi il doppio del dettaglio
import sys,os,heapq; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from common import *
at=lambda x,t: np.interp(x,[a for a,_ in t],[b for _,b in t])
SIDE=[(.738,-.051),(.96,-.039),(1.20,-.053),(1.36,-.041),(1.46,-.008)]          # y del fianco della casacca
YOKE=[(0,1.424),(.12,1.436),(.262,1.452)]; CLOSE=[(1.40,-.064),(1.50,-.022),(1.572,.024)]; COLLAR=1.553; BOOT_TOP=.447   # sprone: z per |x|; chiusura: x per z; base del colletto; bordo degli stivali
ARM=[(.19,-.006,1.455),(.25,.013,1.470),(.30,.025,1.483),(.43,.003,1.480),(.54,.014,1.473),(.716,.015,1.468)]   # x, centro y, centro z
LEG=[(.098,.171,.024),(.25,.173,.014),(.47,.168,.002),(.60,.140,-.041),(.80,.113,-.053),(.965,.086,-.038)]      # z, centro x, centro y
BOOT=[(.0,.168,.02),(.11,.170,.021),(.25,.173,.014),(.47,.168,.002)]
GLOVE=[(.57,1.471),(.69,1.470),(.735,1.465)]
def around(p,ax,t,want):
    """0 dalla parte voluta dell'arto, cresce girandoci attorno"""
    c=np.array([at(p[ax],[(r[0],r[i]) for r in t]) for i in (1,2)]); q=p[[i for i in range(3) if i!=ax]]-c; return (1-q@np.array(want)/max(np.linalg.norm(q)*np.linalg.norm(want),1e-9))*8
def loops(f,nv):
    e,k=edges_of(f); adj={}
    for a,b in e[k==1]: adj.setdefault(a,[]).append(b); adj.setdefault(b,[]).append(a)
    seen=set(); out=[]
    for s in adj:
        if s in seen: continue
        st=[s]; seen.add(s); L=[]
        while st:
            v=st.pop(); L.append(v)
            for w in adj[v]:
                if w not in seen: seen.add(w); st.append(w)
        out.append(L)
    return out
def path(co,f,src,dst,pen):
    """spigoli del cammino più corto da un gruppo di vertici a un altro, pagando chi si allontana dalla linea voluta"""
    e,_=edges_of(f); adj={}
    for a,b in e:
        w=np.linalg.norm(co[a]-co[b])*(1+pen((co[a]+co[b])/2)**2); adj.setdefault(a,[]).append((b,w)); adj.setdefault(b,[]).append((a,w))
    dist={v:pen(co[v])*.01 for v in src}; prev={}; q=[(d,v) for v,d in dist.items()]; heapq.heapify(q); dst=set(dst)
    while q:
        d,v=heapq.heappop(q)
        if d>dist[v]: continue
        if v in dst: break
        for w,c in adj.get(v,()):
            if d+c<dist.get(w,1e9): dist[w]=d+c; prev[w]=v; heapq.heappush(q,(d+c,w))
    out=[]
    while v in prev: out.append((min(v,prev[v]),max(v,prev[v]))); v=prev[v]
    return out
def border(f,lab): 
    """spigoli tra facce con etichetta diversa, dopo aver tolto le isolette"""
    adj={}
    for i,t in enumerate(f):
        for a,b in ((t[0],t[1]),(t[1],t[2]),(t[2],t[0])): adj.setdefault((min(a,b),max(a,b)),[]).append(i)
    nb=[[] for _ in f]
    for e,t in adj.items():
        if len(t)==2: nb[t[0]].append(t[1]); nb[t[1]].append(t[0])
    for _ in range(12): lab=np.array([sum(lab[j] for j in nb[i])+lab[i]*1.01>(len(nb[i])+1.01)/2 for i in range(len(f))])
    for want in (True,False):
        seen=np.zeros(len(f),bool); cs=[]
        for s in range(len(f)):
            if seen[s] or lab[s]!=want: continue
            st=[s]; seen[s]=True; c=[]
            while st:
                k=st.pop(); c.append(k)
                for j in nb[k]:
                    if not seen[j] and lab[j]==want: seen[j]=True; st.append(j)
            cs.append(c)
        for c in sorted(cs,key=len)[:-1]: lab[c]=not want
    return [e for e,t in adj.items() if len(t)==2 and lab[t[0]]!=lab[t[1]]],lab
def near(co,f,p): u=np.unique(f); return [u[np.linalg.norm(co[u]-p,axis=1).argmin()]]
def seams(n,co,f):
    L=loops(f,len(co)); mid=[co[l].mean(0) for l in L]; big=[i for i in range(len(L)) if len(L[i])>8]
    if n=="coat":
        hem=min(big,key=lambda i:mid[i][2]); neck=max(big,key=lambda i:mid[i][2]); arm={s:L[max(big,key=lambda i:s*mid[i][0])] for s in (1,-1)}; out=[]; ring=[]; yoke=[]
        for s in (1,-1): out+=path(co,f,[v for v in arm[s] if co[v,2]<1.42],L[hem],lambda p:abs(p[1]-at(p[2],SIDE))/.012+(0 if s*p[0]>0 else 50))
        for s in (1,-1):                      # s=1 davanti, -1 dietro
            off=lambda p,y0:50*max(0,s*(p[1]-y0))/.05
            yoke.append(path(co,f,arm[1],arm[-1],lambda p:abs(p[2]-at(abs(p[0]),YOKE))/.008+off(p,-.02)))
            ring.append(path(co,f,near(co,f,(-.1,-.03,COLLAR)),near(co,f,(.1,-.03,COLLAR)),lambda p:abs(p[2]-COLLAR)/.006+off(p,-.03)))
        v=lambda es:list({i for e in es for i in e}); back=v(ring[1])
        out+=path(co,f,L[neck],[max(back,key=lambda i:co[i,1])],lambda p:abs(p[0])/.01); out+=path(co,f,v(ring[0]),v(yoke[0]),lambda p:abs(p[0]-at(p[2],CLOSE))/.01+(50 if p[1]>-.03 else 0))
        return out+sum(ring+yoke,[])
    if n=="sleeves": a,b=sorted(big,key=lambda i:mid[i][0]); return path(co,f,L[a],L[b],lambda p:around(p,0,ARM,(.35,-.94)))
    if n=="trousers":
        leg=min(big,key=lambda i:mid[i][2]); mz=[v for v in np.unique(f) if co[v,0]<1e-5]; v=min(mz,key=lambda i:co[i,2]); inn=path(co,f,[v],L[leg],lambda p:around(p,2,LEG,(-1,0)))
        a=min({i for e in inn for i in e},key=lambda i:abs(co[i,2]-BOOT_TOP)); b=near(co,f,(.243,.0,BOOT_TOP)); return inn+sum([path(co,f,[a],b,lambda p:abs(p[2]-BOOT_TOP)/.006+50*max(0,s*(p[1]-.0))/.05) for s in (1,-1)],[])
    nn=np.cross(co[f[:,1]]-co[f[:,0]],co[f[:,2]]-co[f[:,0]]); nn/=np.linalg.norm(nn,axis=1,keepdims=True).clip(1e-12); c=co[f].mean(1)
    if n=="boots":
        e,lab=border(f,(nn[:,2]<-.5)&(c[:,2]<.02)); sole=np.unique(f[lab]); return e+path(co,f,L[max(big,key=lambda i:mid[i][2])],sole,lambda p:around(p,2,BOOT,(0,1)))
    if n=="gloves": return border(f,np.where(c[:,0]<.72,c[:,2]>at(c[:,0],GLOVE),nn[:,2]>0))[0]
def unwrap(parts):
    """un oggetto solo con le facce che servono, aperto e impacchettato; ridà le UV per faccia"""
    V=[];F=[];S=[];k=0
    for n in parts:
        co,f=arrays(bpy.data.objects[n+"_low"].data)
        if n!="coat": f=f[(co[f][:,:,0]>-1e-6).all(1)]
        s=seams(n,co,f); print("CUCITURE %s: %d spigoli, %.2f m"%(n,len(s),sum(np.linalg.norm(co[a]-co[b]) for a,b in s))); V.append(co); F.append(f+k); S+=[(a+k,b+k) for a,b in s]; k+=len(co)
    lo,q,uv,ids=flatten(np.concatenate(V),np.concatenate(F),S); return lo,q,pack(uv,ids)
def flatten(co,f,S):
    """apre le facce lungo le cuciture S: facce, punti, UV (non ancora impacchettate) e isola di ogni faccia"""
    use,g=np.unique(f,return_inverse=True); g=g.reshape(-1,3); ix={v:i for i,v in enumerate(use)}
    me=bpy.data.meshes.new("uv"); me.from_pydata(co[use].tolist(),[],g.tolist()); me.update(); o=bpy.data.objects.new("uv",me); bpy.context.scene.collection.objects.link(o)
    S={(min(ix[a],ix[b]),max(ix[a],ix[b])) for a,b in S}
    for e in me.edges: e.use_seam=tuple(sorted(e.vertices)) in S
    bpy.ops.object.select_all(action="DESELECT"); o.select_set(True); bpy.context.view_layer.objects.active=o; me.uv_layers.new(name="UVMap")
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
    lo=np.array([p.vertices[:] for p in me.polygons]); q=co[use][lo]; ids=islands(lo,S); best=np.zeros((len(lo),3,2)); cost=np.full(ids.max()+1,1e9)
    for i in range(3):                                                      # ad angoli, poi col minimo stiramento da lì e da capo: per ogni isola resta l'apertura che stira meno
        if i==2: bpy.ops.uv.reset()
        bpy.ops.uv.unwrap(method="ANGLE_BASED",margin=0) if i==0 else bpy.ops.uv.unwrap(method="MINIMUM_STRETCH",margin=0,no_flip=True,iterations=300)
        bpy.ops.uv.select_all(action="SELECT"); bpy.ops.uv.average_islands_scale(); bpy.ops.object.mode_set(mode="OBJECT"); uv=np.empty(len(me.loops)*2,np.float32); me.uv_layers[0].data.foreach_get("uv",uv); uv=uv.reshape(-1,3,2).astype(np.float64); bpy.ops.object.mode_set(mode="EDIT")
        for k in range(len(cost)):
            m=ids==k; c=strain(q[m],uv[m])
            if c<cost[k]: cost[k]=c; best[m]=uv[m]
    bpy.ops.object.mode_set(mode="OBJECT"); bpy.data.objects.remove(o); return lo,q,best,ids
def strain(q,uv):
    """quanto un'isola è stirata in media (1 = niente); le facce rovesciate costano molto"""
    a3=np.linalg.norm(np.cross(q[:,1]-q[:,0],q[:,2]-q[:,0]),axis=1)/2; d1=uv[:,1]-uv[:,0]; d2=uv[:,2]-uv[:,0]; a2=(d1[:,0]*d2[:,1]-d1[:,1]*d2[:,0])/2; a2*=np.sign(a2.sum()) or 1; e1=q[:,1]-q[:,0]; l=np.linalg.norm(e1,axis=1).clip(1e-9); x=e1/l[:,None]; e2=q[:,2]-q[:,0]; u=(e2*x).sum(1); v=np.linalg.norm(e2-u[:,None]*x,axis=1).clip(1e-9)
    s=np.linalg.svd(np.stack([np.stack([d1[:,0]/l,(d2[:,0]-d1[:,0]*u/l)/v],1),np.stack([d1[:,1]/l,(d2[:,1]-d1[:,1]*u/l)/v],1)],1),compute_uv=False)/np.sqrt(abs(a2).sum()/a3.sum()); return ((s[:,0]+1/s[:,1].clip(.02))/2*(1+9*(a2<=0))*a3).sum()/a3.sum()
def islands(f,S):
    adj={}; out=np.full(len(f),-1); k=0
    for i,t in enumerate(f):
        for a,b in ((t[0],t[1]),(t[1],t[2]),(t[2],t[0])): adj.setdefault((min(a,b),max(a,b)),[]).append(i)
    for s in range(len(f)):
        if out[s]>=0: continue
        st=[s]; out[s]=k
        while st:
            t=f[st.pop()]
            for a,b in ((t[0],t[1]),(t[1],t[2]),(t[2],t[0])):
                e=(min(a,b),max(a,b))
                if e not in S: 
                    for j in adj[e]:
                        if out[j]<0: out[j]=k; st.append(j)
        k+=1
    return out
def pack(uv,ids,n=128,tries=900,area=None):
    """incastra le isole meglio di Blender: ordini e rotazioni a caso su una griglia, resta la scala più grande che entra tutta"""
    rng=np.random.default_rng(3); m=12; w=np.array([(i,j,m-i-j) for i in range(m+1) for j in range(m+1-i)])/m; k=ids.max()+1; d=uv[:,1:]-uv[:,:1]; area=area or abs(d[:,0,0]*d[:,1,1]-d[:,0,1]*d[:,1,0]).sum()/2
    s=np.sqrt(.40*n*n/area); P=[]
    for i in range(k): x=(w@uv[ids==i]).reshape(-1,2); P.append(np.unique((x*s*4).round(),axis=0)/(s*4))
    big=np.argsort([-len(x) for x in P]); best=None; F=2*n
    def place(order,ang,s,by):
        O=np.zeros((n,n)); out={}
        for i in order:
            c,z=np.cos(ang[i]),np.sin(ang[i]); R=np.array([[c,-z],[z,c]])*s; x=P[i]@R.T; o=x.min(0); g=np.floor(x-o).astype(int)+1; h=g.max(0)+2
            if (h>n).any(): return None
            M=np.zeros((h[1],h[0]))
            for a in (-1,0,1):
                for b in (-1,0,1): M[g[:,1]+a,g[:,0]+b]=1                          # un quadretto di margine attorno
            C=np.fft.irfft2(np.fft.rfft2(O,(F,F))*np.conj(np.fft.rfft2(M,(F,F))),(F,F))[:n-h[1]+1,:n-h[0]+1]; Y,X=np.nonzero(C<.5)
            if not len(Y): return None
            j=[Y*n+X,X*n+Y,(X+Y)*n+X,np.maximum(X+h[0],Y+h[1])*n+X+Y][by].argmin(); y,x0=Y[j],X[j]; O[y:y+h[1],x0:x0+h[0]]+=M*0+(M>0); O=np.minimum(O,1); out[i]=(R,np.array([x0,y])+1-o)
        return out
    base=[]                                                                       # rotazione che dà a ogni isola il riquadro più piccolo
    for x in P:
        a=np.linspace(0,np.pi/2,31)[:-1]; base.append(a[np.argmin([np.prod(np.ptp(x@np.array([[np.cos(t),np.sin(t)],[-np.sin(t),np.cos(t)]]),axis=0)) for t in a])])
    for t in range(tries):
        ang=[base[i]+rng.integers(4)*np.pi/2+(rng.normal()*.25 if rng.random()<.35 else 0) for i in range(k)]; order=list(big) if rng.random()<.5 else list(rng.permutation(k)); by=rng.integers(4)
        while (r:=place(order,ang,s*1.01,by)): s*=1.01; best=r
    out=np.empty_like(uv)
    for i in range(k): R,o=best[i]; out[ids==i]=(uv[ids==i]@R.T+o)/n
    return out
def report(name,q,uv,size):
    a3=np.linalg.norm(np.cross(q[:,1]-q[:,0],q[:,2]-q[:,0]),axis=1)/2; d1=uv[:,1]-uv[:,0]; d2=uv[:,2]-uv[:,0]; a2=(d1[:,0]*d2[:,1]-d1[:,1]*d2[:,0])/2
    # stiramento: valori singolari del passaggio dal panno alla texture, 1 = nessuno
    e1=q[:,1]-q[:,0]; l=np.linalg.norm(e1,axis=1).clip(1e-9); x=e1/l[:,None]; e2=q[:,2]-q[:,0]; u=(e2*x).sum(1); v=np.linalg.norm(e2-u[:,None]*x,axis=1).clip(1e-9)
    J=np.stack([np.stack([d1[:,0]/l,(d2[:,0]-d1[:,0]*u/l)/v],1),np.stack([d1[:,1]/l,(d2[:,1]-d1[:,1]*u/l)/v],1)],1); s=np.linalg.svd(J,compute_uv=False); k=np.sqrt(abs(a2).sum()/a3.sum())
    w=a3/a3.sum(); o=np.argsort(s[:,0]/k); hi=(s[:,0]/k)[o][np.searchsorted(np.cumsum(w[o]),.95)]; o=np.argsort(s[:,1]/k); lo=(s[:,1]/k)[o][np.searchsorted(np.cumsum(w[o]),.05)]
    n=512; c=np.zeros((n,n),int)
    for t in uv*n:
        x0,y0=np.floor(t.min(0)).astype(int).clip(0,n-1); x1,y1=np.ceil(t.max(0)).astype(int).clip(0,n-1); X,Y=np.meshgrid(np.arange(x0,x1+1)+.5,np.arange(y0,y1+1)+.5)
        E=[(t[(i+1)%3,0]-t[i,0])*(Y-t[i,1])-(t[(i+1)%3,1]-t[i,1])*(X-t[i,0]) for i in range(3)]; m=np.all([z>1e-6 for z in E],0)|np.all([z<-1e-6 for z in E],0); c[y0:y1+1,x0:x1+1]+=m
    print("UV %s: riempita %.0f%%, sovrapposte %.1f%%, rovesciate %d, stiramento %.2f..%.2f, %.2f mm per pixel a %d"%(name,(c>0).mean()*100,(c>1).sum()/(c>0).sum()*100,(a2<0).sum(),lo,hi,1000/(k*size),size))
    return c
key=lambda p:(round(abs(p[0]),5),round(p[1],5),round(p[2],5))
def spread(me,q,uv):
    """UV di ogni angolo del pezzo, anche nella metà specchiata, da quelle delle facce aperte (q: i loro punti); e quante facce restano senza"""
    T={frozenset(key(p) for p in tri):{key(p):x for p,x in zip(tri,w)} for tri,w in zip(q,uv)}; out=np.zeros((len(me.loops),2)); miss=0
    for p in me.polygons:
        ks=[key(me.vertices[v].co) for v in p.vertices]; t=T.get(frozenset(ks))
        if t is None: miss+=1; continue
        for l,k in zip(p.loop_indices,ks): out[l]=t[k]
    return out,miss
def write(me,uv):
    while me.uv_layers: me.uv_layers.remove(me.uv_layers[0])
    me.uv_layers.new(name="UVMap").data.foreach_set("uv",uv.astype(np.float32).ravel())
def picture(sheets,path):
    im=np.concatenate(sheets,1)[::-1]; im=np.stack([np.where(im>1,1,np.where(im>0,.35,.08)),np.where(im==1,.6,.08),np.where(im==1,.8,.08),np.ones_like(im,float)],2)[::-1]
    I=bpy.data.images.new("uvsheet",im.shape[1],im.shape[0]); I.pixels.foreach_set(im.astype(np.float32).ravel()); I.filepath_raw=path; I.file_format="PNG"; I.save()
if __name__=="__main__":
    bpy.ops.wm.open_mainfile(filepath=os.path.join(WORK,"low.blend"))
    sheets=[]
    for name,(parts,size) in ATLAS.items():
        lo,q,uv=unwrap(parts); sheets.append(report(name,q,uv,size))
        for n in parts: me=bpy.data.objects[n+"_low"].data; out,miss=spread(me,q,uv); write(me,out); print("   %s: %d facce senza UV"%(n,miss))
    picture(sheets,os.path.join(WORK,"uv.png")); bpy.ops.wm.save_as_mainfile(filepath=os.path.join(WORK,"low.blend"))
