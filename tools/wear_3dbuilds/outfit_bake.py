# Outfit sopra una base, 5) dalla scultura alla texture: come bake.py, ma ogni pezzo legge la sua scultura e prende ombra da tutte quelle del capo. I pezzi piccoli tengono la loro
# faccia liscia e portano il posto sul pezzo (`loc`, mm) e il numero dell'elemento (`isl`): il rilievo glielo dà il colore, o la loro scultura se hanno `relief`. Le sculture sottili
# appoggiate su un pezzo (`over`: ricami, righe, fasce) finiscono nella sua texture: `src` dice di chi è ogni pixel (indice in `srcs`). maps_<capo>.npz, al doppio del lato. -- <outfit> [capo…]
import sys,os,time,importlib; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from common import *
import bake as Bk
from pits import rings
def fine(co,f,L):
    """divide i lati più lunghi di L: ombra e normali si calcolano ai vertici, e su una lastra liscia (triangoli lunghi) uscivano a spicchi"""
    while True:
        e,k=np.unique(np.sort(f[:,[0,1,1,2,2,0]].reshape(-1,2),1),axis=0,return_inverse=True); k=k.reshape(-1,3); cut=np.linalg.norm(co[e[:,0]]-co[e[:,1]],axis=1)>L
        if not cut.any(): return co,f
        m=np.where(cut,np.cumsum(cut)-1+len(co),-1)[k]; co=np.concatenate([co,co[e[cut]].mean(1)]); n=(m>=0).sum(1); r=np.where(n==1,(m>=0).argmax(1),np.where(n==2,((m<0).argmax(1)+1)%3,0)); j=(np.arange(3)+r[:,None])%3; (a,b,c),(p,q,s)=np.take_along_axis(f,j,1).T,np.take_along_axis(m,j,1).T; T=lambda w,*x:np.stack(x,1)[w]
        f=np.concatenate([f[n==0],T(n==1,a,p,c),T(n==1,p,b,c),T(n==2,p,b,q),T(n==2,a,p,q),T(n==2,a,q,c),T(n==3,a,p,s),T(n==3,p,b,q),T(n==3,s,q,c),T(n==3,p,q,s)])
A=sys.argv[sys.argv.index("--")+1:]; O=importlib.import_module("outfit_"+A[0]); SRC,OUT=os.path.abspath(O.SCULPT),os.path.abspath(O.WORK); n=getattr(O,"SIZE",1024)*2
bpy.ops.wm.open_mainfile(filepath=os.path.join(OUT,"low.blend"))
for item in A[1:] or O.ITEMS:
    t0=time.time(); names=O.ITEMS[item]["pieces"]; parts=lambda q:((q["from"],),q.get("over",())) if isinstance(q["from"],str) else (q["from"][:1],(*q["from"][1:],*q.get("over",()))); SC={k:arrays(import_stl(os.path.join(SRC,k+".stl"),"sculpt_"+k).data) for k in dict.fromkeys(k for p in names for x in parts(O.PIECES[p]) for k in x) if os.path.exists(os.path.join(SRC,k+".stl"))}; SC={k:fine(*x,O.FINE) for k,x in SC.items()} if hasattr(O,"FINE") else SC; SRCS=list(SC); V,F,k=[],[],0
    for co,f in SC.values(): V.append(co); F.append(f+k); k+=len(co)
    ALL=BVHTree.FromPolygons(np.concatenate(V).tolist(),np.concatenate(F).tolist()); R=[]; mm=[]
    for i,p in enumerate(names):
        me=bpy.data.objects[p+"_low"].data; q,no,ta,si,uv=Bk.corners(me); o=np.argsort(~(q[:,:,0]>-1e-6).all(1),kind="stable")      # prima la metà sinistra: destra e sinistra stanno sugli stessi pixel
        get=lambda a,d,t:(lambda b:(me.attributes[a].data.foreach_get({3:"vector",1:"value"}[d],b),b)[1])(np.empty(len(me.attributes[a].data)*d,t)); small="kind" in O.PIECES[p]
        loc=get("loc",3,np.float32).reshape(-1,3,3) if small else q*0; isl=get("isl",1,np.int32) if small else np.zeros(len(q),int); R.append([x[o] for x in (q,no,ta,si,uv,loc,isl,np.full(len(q),i))]); mm.append(Bk.pixel(q,uv,n))
    P,Q,G,S,U,L,E,who=(np.concatenate(x) for x in zip(*R)); I,t,w=Bk.raster(U,n); mix=lambda a:(a[t]*w[:,:,None]).sum(1); pos,nor,tan,L=mix(P),mix(Q),mix(G),mix(L); nor/=np.linalg.norm(nor,axis=1,keepdims=True); ray=nor.copy()
    who,E=who[t],E[t]; ts=np.tile((0.,0.,1.),(len(I),1)); dn=nor.copy(); ao=np.ones(len(I)); cu=np.zeros((len(I),2)); note=[]; src=np.zeros(len(I),np.uint8)
    for i,p in enumerate(names):
        q=O.PIECES[p]; j=np.nonzero(who==i)[0]; base,over=parts(q); flat="kind" in q and not q.get("relief")
        if "stack" in q and flat and not q.get("shade") or not len(j) or base[0] not in SC: continue  # elementi tutti uguali: la loro ombra si dipinge
        W=[SC[k] for k in (*base,*over)]; k=np.cumsum([0]+[len(c) for c,_ in W]); co=np.concatenate([c for c,_ in W]); f=np.concatenate([g+k[n_] for n_,(_,g) in enumerate(W)]); nb=sum(len(g) for _,g in W[:len(base)]); own=np.repeat([SRCS.index(k) for k in (*base,*over)],[len(g) for _,g in W])
        T=BVHTree.FromPolygons(co.tolist(),f[:nb].tolist()); e,_=edges_of(f); nn=vnormals(co,f)
        if flat:
            h=[T.find_nearest(Vector(a),.02) for a in pos[j]]; hit=np.array([x[2] if x[0] is not None and x[1].dot(Vector(m))>.2 else -1 for x,m in zip(h,nor[j])]); loc=np.array([x[0] if x[0] is not None else a for x,a in zip(h,pos[j])])
        else:
            if "square" in q: a=P[t[j]]; a=np.cross(a[:,1]-a[:,0],a[:,2]-a[:,0]); a/=np.linalg.norm(a,axis=1,keepdims=True).clip(1e-15); a=a*q["square"]+nor[j]*(1-q["square"]); ray[j]=a/np.linalg.norm(a,axis=1,keepdims=True)      # raggi dritti sulla faccia: dove i rilievi stanno solo nella texture, quelli sfumati agli spigoli li storcono
            hit,loc=Bk.onto(pos[j],ray[j],T)
        if over:                                                            # in ogni punto vince la faccia più in fuori tra quelle appoggiate sopra
            To=BVHTree.FromPolygons(co.tolist(),f[nb:].tolist()); far,deep=q.get("reach",.009),q.get("down",.006)      # reach: quanto può sporgere sopra il pixel; down: quanto può starci sotto
            for a in range(len(j)):
                m=Vector(ray[j[a]]); o_=Vector(pos[j[a]]); d_=Vector(loc[a])-o_; go=[(Vector(loc[a]),.0015 if hit[a]>=0 else deep)]
                if hit[a]>=0 and (d_-m*d_.dot(m)).length>1e-4: go.insert(0,(o_,deep))      # la base c'è solo di lato: prima si guarda dritto sopra il pixel, sennò il bordo esce spalmato
                for at,u in go:
                    at=at+m*far; u+=far; got=False
                    while u>0 and not got:
                        h=To.ray_cast(at,-m,u)
                        if h[0] is None: break
                        if h[1].dot(m)>0: hit[a]=nb+h[2]; loc[a]=h[0]; got=True
                        at=h[0]-m*1e-5; u-=h[3]+1e-5
                    if got: break
        ok=hit>=0; h=f[hit]; z=Bk.inside(co,h,loc); take=lambda x:(x[h]*z.reshape(z.shape+(1,)*(x.ndim-1))).sum(1); near=np.zeros(len(co),bool); near[h[ok].ravel()]=True
        a=take(smooth(Bk.occlusion(co,nn,ALL,rings(e,len(co),near,3)),e,2)); a[~ok]=np.median(a[ok]) if ok.any() else 1; ao[j]=a; note.append("%s %.2f%%"%(p,100-ok.mean()*100) if ok.mean()<.99 else "")
        src[j]=np.where(ok,own[hit],SRCS.index(base[0]))
        if flat: continue
        d=take(nn); d[~ok]=nor[j][~ok]; d/=np.linalg.norm(d,axis=1,keepdims=True); dn[j]=d; ts[j]=Bk.tangent(d,nor[j],tan[j],S[t[j]]); c=np.column_stack([take(Bk.curve(co,f,e,nn,4)),take(Bk.curve(co,f,e,nn,60))]); c[~ok]=0; cu[j]=c; pos[j]=loc if "kind" not in q else pos[j]
    np.savez(os.path.join(OUT,"maps_%s.npz"%item),n=n,mm=np.array(mm),names=np.array(names),srcs=np.array(SRCS),src=src,idx=I,part=who.astype(np.uint8),isl=E.astype(np.uint8),loc=L.astype(np.float32),pos=(pos*1000).astype(np.float32),nor=dn.astype(np.float32),low=nor.astype(np.float32),ts=ts.astype(np.float32),ao=ao.astype(np.float32),cur=cu.astype(np.float32))
    print("BAKE %s: %d pixel, luce %.2f, inclinazione media %.1f gradi, senza scultura: %s, %d s"%(item,len(I),ao.mean(),np.degrees(np.arccos(ts[:,2].clip(-1,1))).mean(),", ".join(x for x in note if x) or "niente",time.time()-t0))
