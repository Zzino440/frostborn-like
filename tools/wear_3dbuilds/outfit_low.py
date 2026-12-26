# Outfit sopra una base, 1) dalle sculture ai pezzi da gioco: di ogni pezzo grande resta la superficie che si vede, ridotta; scaglie, cinghie, lacci
# e fibbie si rifanno puliti da low.json. blender --background --factory-startup --python outfit_low.py -- <outfit> [pezzo,pezzo… | <capo> +capo | unisci]
# con un capo solo esce low_<capo>.blend; «unisci» li mette insieme in low.blend, così outfit.sh fa tutti i capi nello stesso momento
import sys,os,json,time,importlib; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from common import *
import reduce as Rd
from pits import rings,pits,heal
from mathutils.kdtree import KDTree
A=sys.argv[sys.argv.index("--")+1:]; O=importlib.import_module("outfit_"+A[0]); CAPO=A[1] if "+capo" in A else None; ONLY=O.ITEMS[CAPO]["pieces"] if CAPO else A[1].split(",") if len(A)>1 else None
SRC,OUT=os.path.abspath(O.SCULPT),os.path.abspath(O.WORK); os.makedirs(OUT,exist_ok=True)

def dirs(n=72):
    """direzioni sparse sulla sfera, senza quelle dal basso: lì la camera non va, e il dietro dei capi non serve"""
    i=np.arange(n)+.5; z=1-2*i/n; r=np.sqrt(1-z*z); a=np.pi*(1+5**.5)*i; d=np.stack([r*np.cos(a),r*np.sin(a),z],1); return d[d[:,2]>-.35]
DIRS=dirs()
one=lambda f:f if isinstance(f,str) else "+".join(f)                        # nome di una scultura, o di più sculture da prendere insieme
def source(name,fine):
    """la scultura; se sono più d'una, o c'è `voxel` (fine = passo in m), fuse in una superficie sola: spariscono anche i pezzi che si infilano uno nell'altro"""
    N=name.split("+"); o=import_stl(os.path.join(os.path.abspath(O.BODY) if name=="body" else SRC,N[0]+".stl"),"sculpt_"+name)
    if len(N)>1 or fine:
        P=[arrays(x.data) for x in [o]+[import_stl(os.path.join(SRC,n+".stl"),"x") for n in N[1:]]]; k=np.cumsum([0]+[len(c) for c,_ in P]); me=bpy.data.meshes.new(name); me.from_pydata(np.concatenate([c for c,_ in P]).tolist(),[],np.concatenate([f+k[i] for i,(_,f) in enumerate(P)]).tolist()); o.data=me
        m=o.modifiers.new("r","REMESH"); m.mode="VOXEL"; m.voxel_size=fine or .0012; o.data=bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get())); o.modifiers.clear()
    return o
def soup(names):
    V,F,k=[],[],0
    for n in names:
        co,f=arrays(SC[n].data); V.append(co); F.append(f+k); k+=len(co)
    return BVHTree.FromPolygons(np.concatenate(V).tolist(),np.concatenate(F).tolist())
def seen(co,f,tree,every):
    """quanta parte delle direzioni davanti a ogni vertice è libera (0..1)"""
    t=co[f]; n=np.cross(t[:,1]-t[:,0],t[:,2]-t[:,0]); n/=np.linalg.norm(n,axis=1,keepdims=True).clip(1e-15); c=t.mean(1)
    num,den=np.zeros(len(co)),np.zeros(len(co))
    for i in np.random.default_rng(1).permutation(len(f))[:max(1,len(f)//every)]:
        p=Vector(c[i]+n[i]*6e-4); u=DIRS@n[i]; k=np.nonzero(u>.12)[0]; free=sum(tree.ray_cast(p,Vector(DIRS[j]),.8)[0] is None for j in k)
        num[f[i]]+=free/len(k); den[f[i]]+=1
    e,_=edges_of(f)
    for _ in range(5): num,den=smooth(num,e,1),smooth(den,e,1)
    return num/den.clip(1e-9)
def pieces_of(f,nv,mask):
    """isole di facce con mask vera, vicine per spigolo"""
    lab=np.where(mask,np.arange(len(f)),-1); s=np.sort(np.concatenate([f[:,[0,1]],f[:,[1,2]],f[:,[2,0]]]),1); key=s[:,0]*nv+s[:,1]; o=np.argsort(key,kind="stable"); fi=np.tile(np.arange(len(f)),3)[o]; same=key[o][1:]==key[o][:-1]
    p=np.stack([fi[:-1][same],fi[1:][same]],1); p=p[mask[p].all(1)]
    while True:
        lo=np.minimum(lab[p[:,0]],lab[p[:,1]]); new=lab.copy(); np.minimum.at(new,p[:,0],lo); np.minimum.at(new,p[:,1],lo); m=new>=0; new[m]=new[new[m]]
        if (new==lab).all(): return lab
        lab=new
def inside(co,f):
    """facce che guardano il corpo: la fodera serve solo sul bordo, più dentro si vede il rovescio del davanti"""
    t=co[f]; n=np.cross(t[:,1]-t[:,0],t[:,2]-t[:,0]); c=t.mean(1); b,g=arrays(SC["body"].data); T=BVHTree.FromPolygons(b.tolist(),g.tolist()); return np.array([(T.find_nearest(Vector(p))[0]-Vector(p)).dot(Vector(m))>0 for p,m in zip(c,n)])
def shell(name,q):
    """la parte del pezzo che si vede col corpo dentro e gli altri addosso, più un margine oltre il bordo"""
    co,f=arrays(SC[one(q["from"])].data); lab=pieces_of(f,len(co),np.ones(len(f),bool)); keep=np.ones(len(f),bool)
    if "only" in q:                                                         # solo alcuni pezzi staccati della scultura
        for l in np.unique(lab): m=lab==l; p=co[f[m]].reshape(-1,3); keep[m]=q["only"](p.min(0),p.max(0))
        f=f[keep]
    e,_=edges_of(f); s=seen(co,f,soup([one(q["from"]),"body",*q["under"]]),q.get("every",4))
    if q.get("both"):                                                       # metà specchiata sotto un capo storto: conta il lato dove si vede di più
        K=KDTree(len(co)); [K.insert(p,i) for i,p in enumerate(co)]; K.balance(); s=np.maximum(s,s[[K.find((-x,y,z))[1] for x,y,z in co]])
    vis=(s[f].mean(1)>np.where(inside(co,f),q.get("lining",getattr(O,"LINING",.25)),.05)); size=np.linalg.norm(co[e[:,0]]-co[e[:,1]],axis=1).mean()
    t=co[f]; ar=np.linalg.norm(np.cross(t[:,1]-t[:,0],t[:,2]-t[:,0]),axis=1)/2
    for want in (True,False):                                               # via le isolette, tappati i buchini
        l=pieces_of(f,len(co),vis==want); w=np.bincount(l[l>=0],ar[l>=0],minlength=len(f)); vis[(l>=0)&(w[l.clip(0)]<(2e-4 if want else 4e-4))]=not want
    if "keep" in q: k=q["keep"](t.mean(1)); vis|=k&~inside(co,f) if q.get("out") else k      # parti coperte che si vedono solo in movimento; `out`: solo il lato di fuori, sennò la fodera di una lastra sottile buca il davanti
    v=np.zeros(len(co),bool); v[f[vis].ravel()]=True; at=np.nonzero(v)[0]; v=rings(e,len(co),v,round(q.get("margin",.008)/size)); kf=v[f].all(1)
    if getattr(O,"TIGHT",False):                                            # margine in metri veri: dove la faccia interna ha triangoli lunghi, contato in giri se la porterebbe dietro tutta
        K=KDTree(len(at)); [K.insert(co[i],i) for i in at]; K.balance(); kf&=vis|np.array([k and K.find(p)[2]<q.get("margin",.008)*1.25 for k,p in zip(kf,t.mean(1))])
    if "clip" in q: kf&=~q["clip"](t.mean(1))                               # parti da togliere comunque
    l=pieces_of(f,len(co),kf); w=np.bincount(l[l>=0],ar[l>=0],minlength=len(f)); kf&=~((l>=0)&(w[l.clip(0)]<(w.max()*.6 if q.get("one") else 2e-4))); f=f[kf]; u,g=np.unique(f,return_inverse=True)
    me=bpy.data.meshes.new(name); me.from_pydata(co[u].tolist(),[],g.reshape(-1,3).tolist()); me.update(); bm=bmesh.new(); bm.from_mesh(me)
    for x in [x for x in bm.verts if not x.is_manifold and len([y for y in x.link_edges if y.is_boundary])>2]: bmesh.utils.vert_separate(x,[y for y in x.link_edges if y.is_boundary][:2])
    left={x for x in bm.edges if x.is_boundary}
    while left:                                                             # forellini rimasti
        st=[left.pop()]; L=[st[0]]
        while st:
            for x in st.pop().verts:
                for y in x.link_edges:
                    if y in left: left.discard(y); L.append(y); st.append(y)
        if sum(y.calc_length() for y in L)<q.get("fill",.05): r=bmesh.ops.holes_fill(bm,edges=[y for y in L if y.is_valid],sides=0); bmesh.ops.triangulate(bm,faces=r["faces"])
    bm.to_mesh(me); bm.free(); o=bpy.data.objects.new(name+"_shell",me); bpy.context.scene.collection.objects.link(o); print("SEEN %s: %d facce, tenute %d"%(name,len(kf),len(me.polygons))); return o

# ---- PEZZI PICCOLI: poligoni nel posto esatto in cui li mette il generatore. Ogni funzione dà vertici, facce, `unit` (vertici che si muovono insieme), `anchor`
#      (punto da cui prendono i pesi) e, per ogni angolo di faccia: `loc` = posto sul pezzo in mm, per dipingerlo; `flat` = posto sulla texture in mm (None: lo apre
#      Blender, tagliando tra un gruppo di facce e l'altro); infine il gruppo di ogni faccia
def turn(p,t):
    a,b,c=np.radians(t); X=np.array([[1,0,0],[0,math.cos(a),-math.sin(a)],[0,math.sin(a),math.cos(a)]]); Y=np.array([[math.cos(b),0,math.sin(b)],[0,1,0],[-math.sin(b),0,math.cos(b)]]); Z=np.array([[math.cos(c),-math.sin(c),0],[math.sin(c),math.cos(c),0],[0,0,1]]); return np.asarray(p,float)@(Z@Y@X).T
def plate(q):
    s=np.array(q["shape"],float); h=q["th"]/2; xz=q["on"]=="xz"; at3=lambda p,k:np.stack([p[:,0],np.full(len(p),-k),p[:,1]],1) if xz else np.stack([p[:,0],p[:,1],np.full(len(p),k)],1)
    def put(p):
        p=turn(p,q["turn"])+q["at"]; return turn(p,q["group"][0])+q["group"][1] if "group" in q else p
    n=len(s); V=put(at3(s,h)); a=s[:,0]*np.roll(s[:,1],-1)-np.roll(s[:,0],-1)*s[:,1]; o=list(range(n)); o=o if (a.sum()>0) else o[::-1]
    j=int(np.argmax([V[i][2] for i in o])); o=o[j:]+o[:j]; F=[(o[0],o[i],o[i+1]) for i in range(1,n-1)]
    if q.get("rim"): V=np.concatenate([V,put(at3(s*1.02,-h*.6))]); F+=[t for i in range(n) for a_,b_ in [(o[i],o[(i+1)%n])] for t in ((a_,a_+n,b_+n),(a_,b_+n,b_))]
    if q.get("button"): m=len(V); V=np.concatenate([V,put(np.array([[0,-h*1.7,0]]))]); F=[(m,o[i],o[(i+1)%n]) for i in range(n)]+F[n-2:]      # bombato: un punto in mezzo, più in fuori
    r=np.array(q.get("like",q["shape"]),float); u=r if xz else np.stack([r[:,1],-r[:,0]],1); k=u[:,1]>u[:,1].max()-1; anchor=V[:n][k].mean(0) if not q.get("rim") else V[:n].mean(0); w=u-u.mean(0); w=u+w/np.linalg.norm(w,axis=1,keepdims=True)*h*1.6; F=np.array(F)      # u: larghezza e altezza, punta in basso
    return V,F,np.zeros(len(V),int),[anchor],np.concatenate([np.c_[u,np.zeros(n)],np.c_[u,np.ones(n)],[[0,0,0]]])[F],np.concatenate([u,w,[[0,0]]])[F],np.zeros(len(F),int)
def cuts(q,co):
    """percorso libero (la tracolla): si ricampiona dove curva e in ogni punto si taglia la scultura di traverso; larghezza e faccia esterna vengono dal taglio"""
    R=np.array(q["rays"],float); D=R[:,1]/np.linalg.norm(R[:,1],axis=1,keepdims=True); P=R[:,0]+D*60; n=len(P); T=np.arange(n*40)/40; i=T.astype(int); u=(T-i)[:,None]
    cat=lambda A:.5*(2*A[i]+(A[(i+1)%n]-A[i-1])*u+(2*A[i-1]-5*A[i]+4*A[(i+1)%n]-A[(i+2)%n])*u**2+(3*A[i]-A[i-1]-3*A[(i+1)%n]+A[(i+2)%n])*u**3); C,N=cat(P),-cat(D); t=np.roll(C,-1,0)-C; l=np.linalg.norm(t,axis=1); t/=l[:,None]
    at=[0]; run=0
    for k in range(1,len(C)):
        run+=l[k-1]
        if run>28 and (run>75 or t[k]@t[at[-1]]<math.cos(math.radians(16))): at.append(k); run=0
    out=[]; side=None
    for k in at:
        v=co*1000-C[k]; m=(np.abs(v@t[k])<4)&(np.linalg.norm(v,axis=1)<q["half"]*2); x=v[m]-np.outer(v[m]@t[k],t[k]); s=np.linalg.svd(x-x.mean(0),full_matrices=False)[2][0]; d=np.cross(t[k],s); d*=np.sign(d@N[k])
        s*=np.sign(s@side) if side is not None else 1; side=s; a,h=x@s,x@d; ha,hb,hc=(h[z].max() for z in (a>a.max()-5,a<a.min()+5,np.abs(a-(a.max()+a.min())/2)<5)); up=1.5+.6*max(0,hc-(ha+hb)/2)
        out.append((C[k]+s*(a.max()-1)+d*(ha+up),C[k]+s*(a.min()+1)+d*(hb+up),-d))
    return out
def band(q,tree,co):
    """nastro sulla faccia esterna della cinghia scolpita: faccia davanti e due fianchi"""
    V,F,U,C=[],[],[],[]; h=q["half"]; S=cuts(q,co) if q.get("snap") else []
    for o,d,s in [] if S else np.array(q["rays"],float):
        o,d=(o/1000,d/np.linalg.norm(d)); hit=[x for x in (tree.ray_cast(Vector(o+s*k*(h-1.5)/1000),Vector(d),.4)[0] for k in np.linspace(1,-1,15)) if x is not None]
        if len(hit)<6: print("   RAGGIO A VUOTO",q["piece"],(o*1000).round()); continue
        a,b=(np.array(x)*1000 for x in (hit[0],hit[-1])); S.append((a+s*1.5,b-s*1.5,d))
    for i,(a,b,d) in enumerate(S): V+=[a,b,a+d*8,b+d*8]; U+=[i]*4; C.append((a+b)/2+d*5)
    n=len(C); K=np.array(C); d=S[0][2]
    for i in range(n):                                                      # tra una sezione e l'altra la corda taglia dentro la curva: si alza di quanto basta
        if not q.get("snap") and (q["closed"] or 0<i<n-1): up=K[i]-(K[i-1]+K[(i+1)%n])/2; V[i*4:i*4+2]=[v+up*.3 for v in V[i*4:i*4+2]]
    g=np.array(V[4])-V[0]; flip=np.dot(np.cross(np.array(V[1])-V[0],g),-d)<0; go=np.r_[0,np.cumsum(np.linalg.norm(np.roll(K,-1,0)-K,axis=1))]; seg=np.ceil(go[-1]/420); Y=np.array([[h,h,0],[-h,-h,0],[h,h+8,1],[-h,-h-8,1]]); L,P,G=[],[],[]
    for i in range(n if q["closed"] else n-1):                              # lungo la cinghia, di traverso; ogni 42 cm si taglia
        a,b=i*4,((i+1)%n)*4
        for x,y in ((0,1),(2,0),(1,3)):
            for t in ([(0,x),(0,y),(1,y)],[(0,x),(1,y),(1,x)]): t=t[::-1] if flip else t; F.append([(a,b)[e]+k for e,k in t]); L.append([(go[i+e],Y[k,0],Y[k,2]) for e,k in t]); P.append([(go[i+e],Y[k,1]) for e,k in t]); G.append(int(go[i]/go[-1]*seg))
    return np.array(V),F,np.array(U),C,np.array(L),np.array(P),np.array(G)
def cord(q):
    """cordone: tre facce tonde lungo il percorso; `up` da che parte sta il fuori, o `ups` punto per punto. Un giro chiuso attorno al corpo si piega con quello che ha sotto, il resto è tutto d'un pezzo"""
    P,d=np.array(q["pts"],float),np.array(q["d"],float)/2; N=np.array(q.get("ups") or [q["up"]]*len(P),float); ring=bool(q.get("closed")); n_=len(P); V=[];F=[]
    if "at" in q: P,N=turn(P,q["turn"])+q["at"],turn(N,q["turn"])
    for i in range(n_):
        t=P[1]-P[-2] if ring and i in (0,n_-1) else P[min(i+1,n_-1)]-P[max(i-1,0)]; t/=np.linalg.norm(t); s=np.cross(t,N[i]); s/=np.linalg.norm(s); n=np.cross(s,t); V+=[P[i]-s*d[i]*1.05-n*d[i]*.5,P[i]+n*d[i],P[i]+s*d[i]*1.05-n*d[i]*.5]
    for i in range(n_-1):
        a,b=i*3,i*3+3; F+=[(a,a+1,b+1),(a,b+1,b),(a+1,a+2,b+2),(a+1,b+2,b+1)]
    V=np.array(V); c=V[list(F[0])]; F=np.array(F if np.dot(np.cross(c[1]-c[0],c[2]-c[0]),N[0])>0 else [t[::-1] for t in F]); go=np.r_[0,np.cumsum(np.linalg.norm(np.diff(P,axis=0),axis=1))]; w=np.array([(go[i],k*d[i]*1.4,0) for i in range(n_) for k in (-1,0,1)])
    soft=ring and "at" not in q; seg=math.ceil(go[-1]/420); g=(np.repeat(go[:-1],4)/go[-1]*seg).astype(int)      # come le cinghie: ogni 42 cm si taglia
    return V,F,np.repeat(np.arange(n_),3) if soft else np.zeros(len(V),int),P if soft else [q.get("anchor",P.mean(0))],w[F],w[F][:,:,:2],g
def teeth(q,kinds=6):
    """frangia: un dentino per ciuffo di fili, in sei disegni che si alternano; ognuno si muove col bordo che ha sopra"""
    T=np.array(q["teeth"],float); n=len(T); V=T.reshape(-1,3); F=np.arange(n*3).reshape(-1,3); c=T[0]; F=F if np.dot(np.cross(c[1]-c[0],c[2]-c[0]),q["out"])>0 else F[:,::-1]; w=np.tile(np.array([(-6,0),(6,0),(0,-20)],float),(n,1)); return V,F,np.repeat(np.arange(n),3),T[:,:2].mean(1),np.pad(w,((0,0),(0,1)))[F],w[F],np.arange(n)%kinds
def frame(q):
    w,h,b,t=q["w"]/2,q["h"]/2,q["bar"],q["th"]/2+(2 if q["pair"] else 4.5); k=b*.45; put=lambda p:turn(p,q["turn"])+q["at"]      # più in fuori: il nastro sotto è alzato
    out=[(-w+k,-h),(w-k,-h),(w,-h+k),(w,h-k),(w-k,h),(-w+k,h),(-w,h-k),(-w,-h+k)]; sm=q["pair"]; out=[(-w,-h),(w,-h),(w,h),(-w,h)] if sm else out; m=len(out); inn=[(-w+b,-h+b),(w-b,-h+b),(w-b,h-b),(-w+b,h-b)]
    V=[(x,-t,z) for x,z in out]+[(x,-t,z) for x,z in inn]+[(x,t,z) for x,z in out]+[(x,t,z) for x,z in inn]; F=[]; q4=lambda a,b_,c,d:F.extend([(a,b_,c),(a,c,d)])
    if sm: [q4(i,(i+1)%4,m+(i+1)%4,m+i) for i in range(4)]
    else:
        for i in range(4): a=2*i; q4(a,a+1,m+(i+1)%4,m+i); F.append((a+1,(a+2)%8,m+(i+1)%4))
    for i in range(m): q4((i+1)%m,i,m+4+i,m+4+(i+1)%m)
    if not sm:
        for i in range(4): q4(m+i,m+(i+1)%4,2*m+4+(i+1)%4,2*m+4+i)
    n=len(V); V+=[(-w+b/2,-t*1.1,2.6),(-w+b/2,-t*1.1,-2.6),(w-b*.3,-t*1.5,-2),(w-b*.3,-t*1.5,2)]; q4(n,n+1,n+2,n+3); L=np.array(V)[:,[0,2,1]]; w=L[:,:2].copy(); w[m+4:n]+=np.sign(w[m+4:n])*np.repeat([[2*t],[-min(2*t,b*.8)]],[m,4],0)      # i fianchi si aprono attorno alla faccia davanti
    return put(V),F,np.zeros(len(V),int),[np.array(q["at"],float)],L[F],w[F],np.zeros(len(F),int)
def pouch(q):
    """borsa con patta: quattro giri della sagoma, gli spigoli davanti tondi; la patta è lo stesso giro 4,5 mm più in fuori"""
    w,h,d=q["w"]/2,q["h"],q["d"]; r=d*.42; up=4.5; B=np.array([(x*w,z*h) for x,z in ((-.72,0),(.72,0),(.94,-.10),(.99,-.34),(1.04,-.62),(.93,-.87),(.6,-.985),(-.6,-.985),(-.93,-.87),(-1.04,-.62),(-.99,-.34),(-.94,-.10))])
    n=np.roll(B,-1,0)-np.roll(B,1,0); n=np.stack([-n[:,1],n[:,0]],1); n/=np.linalg.norm(n,axis=1,keepdims=True); LAY=((r*.3,r*.3),(0,d-r),(r*.3,d-r*.3),(r,d)); V,F=[],[]
    def rings_(ix,up):
        k=len(V)
        for a,y in LAY: V.extend((B[i,0]+n[i,0]*(up-a),-y-(up if y==d else 0),B[i,1]+n[i,1]*(up-a)) for i in ix)
        m=len(ix)
        for j in range(3):
            for i in range(m-1): a=k+j*m+i; F.extend([(a,a+m,a+m+1),(a,a+m+1,a+1)])
        return [[k+j*m+i for i in range(m)] for j in range(4)]
    b=rings_(range(3,11),0); F.extend((b[3][0],b[3][i+1],b[3][i]) for i in range(1,7)); body=len(F); t=(10,11,0,1,2,3); f=rings_(t,up); k=len(V); V.extend((x*w,-d-up,z*h) for x,z in ((.66,-.45),(.36,-.535),(0,-.57),(-.36,-.535),(-.66,-.45)))
    face=[*f[3],*range(k,k+5)]; F.extend((k+2,face[(i+1)%11],face[i]) for i in range(11) if k+2 not in (face[i],face[(i+1)%11]))
    rim=[x[5] for x in f]+list(range(k,k+5))+[x[0] for x in f[::-1]]; under=[x[0] for x in b]; m=len(V); V.extend((V[i][0],-d,V[i][2]) for i in range(k,k+5)); under+=list(range(m,m+5))+[x[7] for x in b[::-1]]
    for i in range(len(rim)-1): F.extend([(rim[i],under[i+1],under[i]),(rim[i],rim[i+1],under[i+1])])
    back=[*b[0],*(x for x in f[0][1:5])]; e=len(F); F.extend((back[0],back[i],back[i+1]) for i in range(1,len(back)-1)); G=np.r_[np.zeros(body,int),np.ones(e-body,int),np.full(len(F)-e,2)]; L=np.array(V)*(1,-1,1)      # sacca, patta, dietro
    return turn(np.array(V),q["turn"])+q["at"],F,np.zeros(len(V),int),[q["anchor"]],L[:,[0,2,1]][F],None,G
def mask(q,tree,co,step=11.5,edge=4.5,wall=9):
    """lastra curva (occhiali): la sagoma, in mm sul piano della lastra, appoggiata da davanti sulla scultura; bordo smussato e fianco fino al cappello. Le feritoie restano nella texture"""
    from mathutils.geometry import delaunay_2d_cdt
    P=np.array(q["shape"],float); n=len(P); i=np.repeat(np.arange(n),24); u=np.tile(np.arange(24)/24,n)[:,None]; C=.5*(2*P[i]+(P[(i+1)%n]-P[i-1])*u+(2*P[i-1]-5*P[i]+4*P[(i+1)%n]-P[(i+2)%n])*u**2+(3*P[i]-P[i-1]-3*P[(i+1)%n]+P[(i+2)%n])*u**3)
    l=np.r_[0,np.cumsum(np.linalg.norm(np.roll(C,-1,0)-C,axis=1))]; m=2*round(l[-1]/step/2); R=np.stack([np.interp(np.arange(m)*l[-1]/m,l,np.r_[C[:,k],C[0,k]]) for k in (0,1)],1)
    N=np.roll(R,-1,0)-np.roll(R,1,0); N=np.stack([N[:,1],-N[:,0]],1); N/=np.linalg.norm(N,axis=1,keepdims=True); N*=np.sign((N*(R-R.mean(0))).sum()); d=turn([[0,1,0]],q["turn"])[0]
    def lay(p):
        o=(turn(np.c_[p[:,0],p[:,0]*0,p[:,1]],q["turn"])+q["at"]-d*90)/1000; return np.array([np.array(tree.ray_cast(Vector(a),Vector(d),.2)[0])*1000 for a in o])
    I=np.array([(x,z) for x in range(-85,86,17) for z in (1,) if np.linalg.norm(R-(x,z),axis=1).min()>edge+3],float); A,B=R-N*.8,R-N*edge; a=lay(A); V=np.concatenate([a+d*wall,a,lay(B),lay(I)]); r=np.arange(m); s=(r+1)%m
    T=delaunay_2d_cdt([Vector(x) for x in np.r_[B,I]],[],[r.tolist()],1,1e-6)[2]; F=[(k*m+x,k*m+y,k*m+m+y) for k in (0,1) for x,y in zip(r,s)]+[(k*m+x,k*m+m+y,k*m+m+x) for k in (0,1) for x,y in zip(r,s)]+[tuple(2*m+x for x in t) for t in T]; F=np.array(F)
    c=V[F]; g=np.cross(c[:,1]-c[:,0],c[:,2]-c[:,0]); out=np.concatenate([turn(np.c_[N[:,0],N[:,0]*0,N[:,1]],q["turn"])]*2+[np.tile(-d,(m+len(I),1))])[F].mean(1); flip=(g*out).sum(1)<0; F[flip]=F[flip][:,::-1]
    p=np.concatenate([A,A,B,I]); w=np.c_[np.arctan2(V[:,0],-40-V[:,1])*122,p[:,1]]; w[:m]=w[m:2*m]+N*wall; return V,F,np.zeros(len(V),int),[V[2*m:].mean(0)],np.c_[p,np.repeat([1,0],[m,len(p)-m])][F],w[F],np.zeros(len(F),int)
def mesh(q):
    """lastra già in triangoli (piume d'acciaio, piastrine: le scrive il generatore, steel.py): uv = posto in piano, mm; rows = quali punti si muovono insieme, senza è tutta d'un pezzo"""
    V,F,u=np.array(q["v"],float),np.array(q["f"]),np.array(q.get("like",q["uv"]),float); U=np.array(q.get("rows") or [0]*len(V)); return V,F,U,[V[U==i].mean(0) for i in range(U.max()+1)],np.c_[u,np.full(len(u),float(q["set"]))][F],u[F],np.zeros(len(F),int)
KIND=dict(pouch=pouch,plate=plate,band=band,cord=cord,frame=frame,teeth=teeth,mask=mask,mesh=mesh)
def small(name,q,LOW):
    V,F,U,C,A,P,I,H=[],[],[],[],[],[],[],[]; other=lambda w:{b[:-1]+"LR"["RL".index(b[-1])] if b[-2:] in (".L",".R") else b:k for b,k in w.items()}; L=[x for x in LOW if x["piece"]==one(q["from"]).split("+")[0] and x["kind"]==q["kind"] and q.get("where",lambda x:True)(x)]; nv=nu=ni=0
    if q["kind"] in ("band","mask"):
        co,f=arrays(SC[q["from"]].data); T={p:(BVHTree.FromPolygons(co.tolist(),(f[co[f][:,:,0].min(1)>0] if p else f).tolist()),co) for p in {x["pair"] for x in L}}
    for e,x in enumerate(L):
        if "stack" in q and "shape" in x: x=dict(x,like=next(y["shape"] for y in L if len(y["shape"])==len(x["shape"])))      # taglie diverse, stesso disegno
        if "stack" in q and "uv" in x: x=dict(x,like=next(y["uv"] for y in L if y["set"]==x["set"]))
        v,g,u,c,a,p,s=KIND[x["kind"]](x,*T[x["pair"]]) if x["kind"] in ("band","mask") else KIND[x["kind"]](x); v=np.asarray(v,float); g=np.asarray(g); c=np.asarray(c,float).reshape(-1,3); p=np.full((len(g),3,2),np.nan) if p is None else p
        for m in ((1,-1) if x["pair"] else (1,)):                          # la copia a specchio usa la stessa texture; dove gli elementi sono tanti e uguali (stack) se ne dipingono pochi e si alternano
            k=(e*7+(m<0)*3)%q["stack"]*100+s+1000*(x["set"] if "uv" in x else len(x.get("shape",()))) if "stack" in q else ni+s
            F.append((g if m>0 else g[:,::-1])+nv); A.append(a if m>0 else a[:,::-1]); P.append(p if m>0 else p[:,::-1]); I.append(k); U.append(u+nu); V.append(v*(m,1,1)); C.append(c*(m,1,1)); H+=[(x["w"] if m>0 else other(x["w"])) if isinstance(x.get("w"),dict) else {}]*len(c); nv+=len(v); nu+=len(c)
        ni+=s.max()+1
    V,U,C=np.concatenate(V)/1000,np.concatenate(U),np.concatenate(C)/1000; F,A,P,I=(np.concatenate(x) for x in (F,A,P,I)); I=np.unique(I,return_inverse=True)[1]
    if "under" in q:                                                        # elementi in parte coperti da un altro pezzo: la parte coperta si accorcia fin sotto il suo bordo, così muovendosi non buca; via quelli che restano briciole
        T=soup(q["under"]); m=np.zeros((len(C),3)); np.add.at(m,U[F[:,0]],np.cross(V[F[:,1]]-V[F[:,0]],V[F[:,2]]-V[F[:,0]])); m/=np.linalg.norm(m,axis=1,keepdims=True)
        size=lambda:np.bincount(U[F[:,0]],np.linalg.norm(np.cross(V[F[:,1]]-V[F[:,0]],V[F[:,2]]-V[F[:,0]]),axis=1),len(C)); hid=lambda p,u:T.ray_cast(Vector(p-m[u]*.004),Vector(m[u]),.05)[0] is not None; h=np.array([hid(v,u) for v,u in zip(V,U)]); a=size()
        for i in np.nonzero(h)[0]:
            k=(U==U[i])&~h
            if k.any():
                d=V[k].mean(0)-V[i]; lo,hi=0,1
                for _ in range(7): t=(lo+hi)/2; lo,hi=(t,hi) if hid(V[i]+d*t,U[i]) else (lo,t)
                V[i]+=d*max(0,lo-.006/np.linalg.norm(d))
        gone=(np.bincount(U,h)==np.bincount(U))|(size()<a*.3); ok=~gone[U]; k=ok[F[:,0]]; F=(np.cumsum(ok)-1)[F[k]]; A,P,I=A[k],P[k],I[k]; V,U=V[ok],(np.cumsum(~gone)-1)[U[ok]]; C=C[~gone]; H=[h for h,g in zip(H,gone) if not g]
    me=bpy.data.meshes.new(name+"_low"); me.from_pydata(V.tolist(),[],F.tolist()); me.update(); put=lambda n,t,d,x,a:me.attributes.new(n,t,d).data.foreach_set(x,a.ravel())
    put("unit","INT","POINT","value",U.astype(np.int32)); put("anchor","FLOAT_VECTOR","POINT","vector",C[U].astype(np.float32)); put("loc","FLOAT_VECTOR","CORNER","vector",A.astype(np.float32)); put("flat","FLOAT_VECTOR","CORNER","vector",np.pad(P,((0,0),(0,0),(0,1))).astype(np.float32)); put("isl","INT","FACE","value",I.astype(np.int32))
    for b in sorted({b for h in H for b in h}): put("w:"+b,"FLOAT","POINT","value",np.array([h.get(b,0) for h in H],np.float32)[U])      # pesi già decisi dal generatore
    o=bpy.data.objects.new(name+"_low",me); bpy.context.scene.collection.objects.link(o); print("LOW %s: %d triangoli, %d elementi"%(name,len(F),len(C))); return o

if __name__=="__main__":
    t0=time.time(); path=os.path.join(OUT,"low%s.blend"%("_"+CAPO if CAPO else ""))
    guide=lambda items:[print("ITEM %s: %d triangoli (guida %d)"%(it,sum(len(arrays(bpy.data.objects[n+"_low"].data)[1]) for n in O.ITEMS[it]["pieces"]),O.ITEMS[it]["guide"])) for it in items if all(n+"_low" in bpy.data.objects for n in O.ITEMS[it]["pieces"])]
    if A[1:]==["unisci"]:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        for it in O.ITEMS:
            with bpy.data.libraries.load(os.path.join(OUT,"low_%s.blend"%it)) as (a,b): b.objects=a.objects
            for o in b.objects: bpy.context.scene.collection.objects.link(o)
        guide(O.ITEMS); bpy.ops.wm.save_as_mainfile(filepath=path); sys.exit()
    LOW=json.load(open(os.path.join(SRC,"low.json"))); PZ={n:q for n,q in O.PIECES.items() if not ONLY or n in ONLY}
    if ONLY and not CAPO and os.path.exists(path):                                       # solo alcuni pezzi: gli altri restano come sono
        bpy.ops.wm.open_mainfile(filepath=path)
        for n in PZ:
            for s in ("_low","_shell","_dense"):
                if n+s in bpy.data.objects: bpy.data.objects.remove(bpy.data.objects[n+s])
    else: bpy.ops.wm.read_factory_settings(use_empty=True)
    SC={}
    for n in {"body"}|{x for q in PZ.values() if q.get("kind") in (None,"band","plate","mask") for x in (*((one(q["from"]),) if q.get("kind")!="plate" else ()),*q.get("under",()))}: SC[n]=source(n,next((q["voxel"] for q in PZ.values() if "voxel" in q and one(q["from"])==n),None))
    def ends(me,n):
        fn=O.PIECES[n].get("ends")
        if fn: co,_=arrays(me); me.vertices.foreach_set("co",fn(co).astype(np.float32).ravel()); me.update()
    def shallow(co,f):
        """puntini affondati: solo quelli che, chiusi, spostano poco la superficie; bordi e rilievi veri restano"""
        e,c=pits(co,f); d=np.linalg.norm(heal(co,e,c)-co,axis=1); return e,[k for k in c if d[k].max()<.004]
    unfold=Rd.unfold
    def careful(me,n,dense):
        """i ritocchi ai triangoli ripiegati si tengono solo se servono: sui pezzi piccoli e chiusi possono peggiorare"""
        T=BVHTree.FromPolygons(dense[0].tolist(),dense[1].tolist()); dn=vnormals(*dense); count=lambda:len(Rd.wrong(*arrays(me),T,dn,dense[1])); c=me.copy(); a=count(); unfold(me,n,dense)
        if count()>a: bm=bmesh.new(); bm.from_mesh(c); bm.to_mesh(me); bm.free(); me.update(); print("   ritocchi scartati, restano %d"%a)
    Rd.unfold=careful; Rd.pits=shallow; Rd.ends=ends; Rd.need=lambda n,co,edge:O.PIECES[n].get("need",lambda c:np.zeros(len(c)))(co)      # la riduzione è quella della base (reduce.py), con le regole di questo outfit
    for n,q in PZ.items():
        c=[int(q["color"][i:i+2],16)/255 for i in (1,3,5)]; Rd.COL[n]=(*[x**2.2 for x in c],1)
        if "kind" in q: small(n,q,LOW).color=Rd.COL[n]; continue
        s=shell(n,q)
        if "flat" in q:                                                     # rilievi bassi da lasciare alla normal map: qui si spianano prima di ridurre
            co,f=arrays(s.data); t=s.data.copy(); Rd.taubin(t,80); c2,_=arrays(t); s.data.vertices.foreach_set("co",(co+(c2-co)*q["flat"](co)[:,None]).astype(np.float32).ravel()); s.data.update()
        Rd.SMOOTH[n]=q.get("smooth",6); Rd.reduce(s,n,q["tris"],q.get("half",False)); bpy.data.objects.remove(s)
        me=bpy.data.objects[n+"_low"].data; bm=bmesh.new(); bm.from_mesh(me)
        if q.get("half"):                                                   # le due metà si saldano in mezzo: dove un bordo finisce lì restava una fessura
            m=[v for v in bm.verts if abs(v.co.x)<.0015]
            for v in m: v.co.x=0
            bmesh.ops.remove_doubles(bm,verts=m,dist=.0006)
        bmesh.ops.delete(bm,geom=[x for x in bm.faces if all(abs(v.co.x)<1e-6 for v in x.verts)],context="FACES")      # doppioni sul piano di mezzo
        bmesh.ops.delete(bm,geom=[v for v in bm.verts if sum(x.calc_area() for x in v.link_faces)<1e-9],context="VERTS"); bm.to_mesh(me); bm.free()      # schegge staccate di area nulla: stese diventano triangoli giganti
        co,f=arrays(me); e,k=edges_of(f); t=co[f]; l=np.stack([np.linalg.norm(t[:,i]-t[:,(i+1)%3],axis=1) for i in range(3)],1); ar=np.linalg.norm(np.cross(t[:,1]-t[:,0],t[:,2]-t[:,0]),axis=1)/2
        print("LOW %s: %d triangoli, bordi %d, >2 facce %d, a lama %d, %.0f s"%(n,len(f),(k==1).sum(),(k>2).sum(),(ar/(l.max(1)**2)<.05).sum(),time.time()-t0))
    for o in SC.values(): bpy.data.objects.remove(o)
    for n in PZ:                                                            # spigoli vivi solo sui pezzi piccoli: i grandi sono morbidi, il rilievo glielo dà la normal map
        o=bpy.data.objects[n+"_low"]; bpy.ops.object.select_all(action="DESELECT"); o.select_set(True); bpy.context.view_layer.objects.active=o; bpy.ops.object.shade_smooth_by_angle(angle=math.radians(50)) if "kind" in PZ[n] else o.data.shade_smooth()
    guide(O.ITEMS)
    bpy.ops.wm.save_as_mainfile(filepath=path); print("OUTFIT %.0f s"%(time.time()-t0))
