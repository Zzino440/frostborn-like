# 4) dalla scultura alla texture: per ogni pixel posizione sul capo, normale, ombre di contatto, curvatura e distanza dal bordo della scultura densa (maps_<capo>.npz, al doppio del lato)
import sys,os,time,heapq; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from common import *
from pits import rings
rng=np.random.default_rng(5); RAYS=48; FAR=.12
def curve(co,f,e,nn,times):
    """quanto la superficie sporge (+) o rientra (-) rispetto alla sua media, in mm"""
    k=edges_of(f)[1]; bd=np.zeros(len(co),bool); bd[e[k==1].ravel()]=True; d=((co-smooth(co,e,times))*nn).sum(1)*1000; d[rings(e,len(co),bd,2)]=0; return d
def occlusion(co,nn,T,do):
    """parte di cielo libera attorno a ogni vertice, solo contro il capo stesso"""
    u,v=(np.arange(RAYS)+.5)/RAYS,(np.arange(RAYS)*.61803398875)%1; r=np.sqrt(u); d=np.stack([r*np.cos(2*np.pi*v),r*np.sin(2*np.pi*v),np.sqrt(1-u)],1); out=np.ones(len(co))
    for i in np.nonzero(do)[0]:
        n=nn[i]; t=np.cross(n,(1,0,0) if abs(n[0])<.8 else (0,1,0)); t/=np.linalg.norm(t); b=np.cross(n,t); a=rng.random()*2*np.pi; c,s=np.cos(a),np.sin(a); w=d@np.stack([c*t+s*b,-s*t+c*b,n]); p=Vector(co[i]+n*.0015); k=0
        for x in w:
            h=T.ray_cast(p,Vector(x),FAR)
            if h[0] is not None: k+=1-h[3]/FAR
        out[i]=1-k/RAYS
    return out
def rim(co,f,e):
    """per ogni vertice: distanza sul panno dal bordo più vicino e punto del giro del bordo, in mm (servono a orli e cuciture)"""
    k=edges_of(f)[1]; adj={}; nb=[[] for _ in co]; L=np.linalg.norm(co[e[:,0]]-co[e[:,1]],axis=1)*1000
    for (a,b),l in zip(e,L): nb[a].append((b,l)); nb[b].append((a,l))
    for a,b in e[k==1]: adj.setdefault(a,[]).append(b); adj.setdefault(b,[]).append(a)
    D=np.full(len(co),200.); arc=np.zeros(len(co)); left=set(adj); q=[]
    while left:
        v=left.pop(); run=[v]; go=0.; g={v:0.}
        while (w:=next((x for x in adj[v] if x in left),None)) is not None: go+=np.linalg.norm(co[v]-co[w])*1000; left.discard(w); g[w]=go; run.append(w); v=w
        if go>120: 
            for v in run: D[v]=0; arc[v]=g[v]; q.append((0.,v))
    heapq.heapify(q)
    while q:
        d,v=heapq.heappop(q)
        if d>D[v] or d>90: continue
        for w,l in nb[v]:
            if d+l<D[w]: D[w]=d+l; arc[w]=arc[v]; heapq.heappush(q,(d+l,w))
    return np.stack([smooth(D,e,2),arc],1)
def raster(uv,n):
    """pixel coperti da ogni triangolo e pesi dei tre vertici"""
    I=[];T=[];W=[]
    for k,t in enumerate(uv*n):
        x0,y0=np.floor(t.min(0)-.5).astype(int).clip(0,n-1); x1,y1=np.ceil(t.max(0)+.5).astype(int).clip(0,n-1); X,Y=np.meshgrid(np.arange(x0,x1+1),np.arange(y0,y1+1)); x,y=X.ravel()+.5,Y.ravel()+.5
        a,b,c=t; D=(b[1]-c[1])*(a[0]-c[0])+(c[0]-b[0])*(a[1]-c[1])
        if abs(D)<1e-12: continue
        u=((b[1]-c[1])*(x-c[0])+(c[0]-b[0])*(y-c[1]))/D; v=((c[1]-a[1])*(x-c[0])+(a[0]-c[0])*(y-c[1]))/D; w=np.stack([u,v,1-u-v],1); m=(w>-1e-4).all(1); I.append((Y.ravel()*n+X.ravel())[m]); T.append(np.full(m.sum(),k)); W.append(w[m])
    I,T,W=np.concatenate(I),np.concatenate(T),np.concatenate(W); _,j=np.unique(I,return_index=True); return I[j],T[j],W[j]
def corners(me):
    """angoli di ogni faccia: punto, normale, tangente, verso e UV"""
    me.calc_tangents(uvmap="UVMap"); m=len(me.loops); g=lambda a,d:(lambda x:(me.loops.foreach_get(a,x),x.reshape(-1,3,d).astype(np.float64))[1])(np.empty(m*d,np.float32))
    co,_=arrays(me); lv=np.empty(m,np.int32); me.loops.foreach_get("vertex_index",lv); uv=np.empty(m*2,np.float32); me.uv_layers["UVMap"].data.foreach_get("uv",uv); return co[lv].reshape(-1,3,3),g("normal",3),g("tangent",3),g("bitangent_sign",1)[:,0,0],uv.reshape(-1,3,2).astype(np.float64)
def onto(pos,nor,T):
    """punto della scultura davanti o dietro a ogni pixel, che guardi dalla stessa parte: faccia (-1 = nessuna) e posto"""
    hit=np.full(len(pos),-1); loc=pos.copy()
    for j in range(len(pos)):
        va,vm=Vector(pos[j]),Vector(nor[j]); best=.012
        for s in (1,-1):
            h=T.ray_cast(va,vm*s,best)
            if h[0] is not None and h[1].dot(vm)<.2: h2=T.ray_cast(h[0]+vm*s*1e-5,vm*s,best-h[3]); h=(h2[0],h2[1],h2[2],h[3]+h2[3]) if h2[0] is not None and h2[1].dot(vm)>=.2 else (None,)
            if h[0] is not None: best=h[3]; hit[j]=h[2]; loc[j]=h[0]
        if hit[j]<0:
            h=T.find_nearest(va,.02)
            if h[0] is not None and h[1].dot(vm)>.2: hit[j]=h[2]; loc[j]=h[0]
    return hit,loc
def inside(C,h,loc):
    """pesi dei tre vertici h nel punto loc della faccia"""
    a,b,c=C[h[:,0]],C[h[:,1]],C[h[:,2]]; m=np.cross(b-a,c-a); ar=(m*m).sum(1).clip(1e-20); u=(np.cross(c-b,loc-b)*m).sum(1)/ar; v=(np.cross(a-c,loc-c)*m).sum(1)/ar; z=np.clip(np.stack([u,v,1-u-v],1),0,1); return z/z.sum(1,keepdims=True)
def tangent(dn,nor,tan,sign):
    """normale della scultura vista dal modello da gioco: quello che va nella normal map"""
    tan=tan-nor*(tan*nor).sum(1,keepdims=True); tan/=np.linalg.norm(tan,axis=1,keepdims=True).clip(1e-9); bit=np.cross(nor,tan)*sign[:,None]; ts=np.stack([(dn*tan).sum(1),(dn*bit).sum(1),(dn*nor).sum(1).clip(.05)],1); return ts/np.linalg.norm(ts,axis=1,keepdims=True)
def pixel(P,U,n):
    """mm di panno in un pixel"""
    e3=np.linalg.norm(np.cross(P[:,1]-P[:,0],P[:,2]-P[:,0]),axis=1).sum(); d=U[:,1:]-U[:,:1]; return 1000*np.sqrt(e3/abs(d[:,0,0]*d[:,1,1]-d[:,0,1]*d[:,1,0]).sum())/n
if __name__=="__main__":
    bpy.ops.wm.open_mainfile(filepath=os.path.join(WORK,"low.blend"))
    for name,(parts,size) in ATLAS.items():
        t0=time.time(); n=size*2; C=[];F=[];N=[];A=[];K=[];k=0
        for p in parts:
            co,f=arrays(bpy.data.objects[p+"_dense"].data); C.append(co); F.append(f+k); k+=len(co)
        T=BVHTree.FromPolygons(np.concatenate(C).tolist(),np.concatenate(F).tolist())
        for p,co,f in zip(parts,C,F):
            f=f-f.min(); e,_=edges_of(f); nn=vnormals(co,f); do=co[:,0]>-.004 if p!="coat" else np.ones(len(co),bool)
            N.append(nn); A.append(smooth(occlusion(co,nn,T,do),e,2)); K.append(np.column_stack([curve(co,f,e,nn,4),curve(co,f,e,nn,60),rim(co,f,e)]))
        C,F,N,A,K=(np.concatenate(x) for x in (C,F,N,A,K)); fn=np.cross(C[F[:,1]]-C[F[:,0]],C[F[:,2]]-C[F[:,0]]); fn/=np.linalg.norm(fn,axis=1,keepdims=True).clip(1e-15)
        P=[];Q=[];U=[];G=[];S=[];who=[]
        for i,p in enumerate(parts):
            q,no,ta,si,uv=corners(bpy.data.objects[p+"_low"].data); keep=(q[:,:,0]>-1e-6).all(1) if p!="coat" else np.ones(len(q),bool)
            for a,b in zip((P,Q,G,S,U,who),(q,no,ta,si,uv,np.full(len(q),i))): a.append(b[keep])
        P,Q,G,S,U,who=(np.concatenate(x) for x in (P,Q,G,S,U,who)); I,t,w=raster(U,n); mix=lambda a:(a[t]*w[:,:,None]).sum(1); pos,nor,tan=mix(P),mix(Q),mix(G); nor/=np.linalg.norm(nor,axis=1,keepdims=True)
        hit,loc=onto(pos,nor,T); ok=hit>=0; lost=(~ok).sum(); h=F[hit]; z=inside(C,h,loc)
        take=lambda x:(x[h]*z.reshape(z.shape+(1,)*(x.ndim-1))).sum(1); dn=take(N); dn[~ok]=nor[~ok]; dn/=np.linalg.norm(dn,axis=1,keepdims=True); ao=take(A); ao[~ok]=.4; cu=take(K); cu[~ok]=(0,0,200,0)
        ts=tangent(dn,nor,tan,S[t]); mm=pixel(P,U,n)
        np.savez(os.path.join(WORK,"maps_%s.npz"%name),n=n,mm=mm,idx=I,part=who[t].astype(np.uint8),pos=(pos*1000).astype(np.float32),nor=dn.astype(np.float32),low=nor.astype(np.float32),ts=ts.astype(np.float32),ao=ao.astype(np.float32),cur=cu[:,:2].astype(np.float32),rim=cu[:,2:].astype(np.float32))
        print("BAKE %s: %d pixel, senza scultura %.2f%%, distanza media %.2f mm, luce %.2f, inclinazione media %.1f gradi, %d s"%(name,len(I),lost/len(I)*100,np.linalg.norm(loc-pos,axis=1)[ok].mean()*1000,ao.mean(),np.degrees(np.arccos(ts[:,2].clip(-1,1))).mean(),time.time()-t0))
