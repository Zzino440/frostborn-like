# Outfit sopra una base, 5) dalla scultura alla texture: come bake.py, ma ogni pezzo legge la sua scultura e prende ombra da tutte quelle del capo. I pezzi piccoli tengono la loro
# faccia liscia e portano il posto sul pezzo (`loc`, mm) e il numero dell'elemento (`isl`): il rilievo glielo dà il colore. maps_<capo>.npz, al doppio del lato. -- <outfit> [capo…]
import sys,os,time,importlib; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from common import *
import bake as Bk
from pits import rings
A=sys.argv[sys.argv.index("--")+1:]; O=importlib.import_module("outfit_"+A[0]); SRC,OUT=os.path.abspath(O.SCULPT),os.path.abspath(O.WORK); n=getattr(O,"SIZE",1024)*2
bpy.ops.wm.open_mainfile(filepath=os.path.join(OUT,"low.blend"))
for item in A[1:] or O.ITEMS:
    t0=time.time(); names=O.ITEMS[item]["pieces"]; SC={k:arrays(import_stl(os.path.join(SRC,k+".stl"),"sculpt_"+k).data) for k in dict.fromkeys(O.PIECES[p]["from"] for p in names)}; V,F,k=[],[],0
    for co,f in SC.values(): V.append(co); F.append(f+k); k+=len(co)
    ALL=BVHTree.FromPolygons(np.concatenate(V).tolist(),np.concatenate(F).tolist()); R=[]; mm=[]
    for i,p in enumerate(names):
        me=bpy.data.objects[p+"_low"].data; q,no,ta,si,uv=Bk.corners(me); o=np.argsort(~(q[:,:,0]>-1e-6).all(1),kind="stable")      # prima la metà sinistra: destra e sinistra stanno sugli stessi pixel
        get=lambda a,d,t:(lambda b:(me.attributes[a].data.foreach_get({3:"vector",1:"value"}[d],b),b)[1])(np.empty(len(me.attributes[a].data)*d,t)); small="kind" in O.PIECES[p]
        loc=get("loc",3,np.float32).reshape(-1,3,3) if small else q*0; isl=get("isl",1,np.int32) if small else np.zeros(len(q),int); R.append([x[o] for x in (q,no,ta,si,uv,loc,isl,np.full(len(q),i))]); mm.append(Bk.pixel(q,uv,n))
    P,Q,G,S,U,L,E,who=(np.concatenate(x) for x in zip(*R)); I,t,w=Bk.raster(U,n); mix=lambda a:(a[t]*w[:,:,None]).sum(1); pos,nor,tan,L=mix(P),mix(Q),mix(G),mix(L); nor/=np.linalg.norm(nor,axis=1,keepdims=True)
    who,E=who[t],E[t]; ts=np.tile((0.,0.,1.),(len(I),1)); dn=nor.copy(); ao=np.ones(len(I)); cu=np.zeros((len(I),2)); note=[]
    for i,p in enumerate(names):
        q=O.PIECES[p]; j=np.nonzero(who==i)[0]
        if "stack" in q or not len(j): continue                             # elementi tutti uguali: la loro ombra si dipinge
        co,f=SC[q["from"]]; T=BVHTree.FromPolygons(co.tolist(),f.tolist()); e,_=edges_of(f); nn=vnormals(co,f)
        if "kind" in q:
            h=[T.find_nearest(Vector(a),.02) for a in pos[j]]; hit=np.array([x[2] if x[0] is not None and x[1].dot(Vector(m))>.2 else -1 for x,m in zip(h,nor[j])]); loc=np.array([x[0] if x[0] is not None else a for x,a in zip(h,pos[j])])
        else: hit,loc=Bk.onto(pos[j],nor[j],T)
        ok=hit>=0; h=f[hit]; z=Bk.inside(co,h,loc); take=lambda x:(x[h]*z.reshape(z.shape+(1,)*(x.ndim-1))).sum(1); near=np.zeros(len(co),bool); near[h[ok].ravel()]=True
        a=take(smooth(Bk.occlusion(co,nn,ALL,rings(e,len(co),near,3)),e,2)); a[~ok]=np.median(a[ok]) if ok.any() else 1; ao[j]=a; note.append("%s %.2f%%"%(p,100-ok.mean()*100) if ok.mean()<.99 else "")
        if "kind" in q: continue
        d=take(nn); d[~ok]=nor[j][~ok]; d/=np.linalg.norm(d,axis=1,keepdims=True); dn[j]=d; ts[j]=Bk.tangent(d,nor[j],tan[j],S[t[j]]); c=np.column_stack([take(Bk.curve(co,f,e,nn,4)),take(Bk.curve(co,f,e,nn,60))]); c[~ok]=0; cu[j]=c; pos[j]=loc
    np.savez(os.path.join(OUT,"maps_%s.npz"%item),n=n,mm=np.array(mm),names=np.array(names),idx=I,part=who.astype(np.uint8),isl=E.astype(np.uint8),loc=L.astype(np.float32),pos=(pos*1000).astype(np.float32),nor=dn.astype(np.float32),low=nor.astype(np.float32),ts=ts.astype(np.float32),ao=ao.astype(np.float32),cur=cu.astype(np.float32))
    print("BAKE %s: %d pixel, luce %.2f, inclinazione media %.1f gradi, senza scultura: %s, %d s"%(item,len(I),ao.mean(),np.degrees(np.arccos(ts[:,2].clip(-1,1))).mean(),", ".join(x for x in note if x) or "niente",time.time()-t0))
