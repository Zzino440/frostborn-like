# Figure a tutto tondo (teste, musi, riccioli spessi): forme sfumate una nell'altra su una griglia di distanze, poi chiuse in una mesh sola. Solo numpy, mm. Lo usa gen_jarl.py
#   c=Carve(min,max,passo)      la griglia; negativo = dentro
#   c.add(forma,k)              unisce sfumando k mm; c.cut(forma,k) scava; c.shell(f,t) parte da una superficie f(punti) gonfiata di t mm (numero o funzione dei punti)
#   c.ball(c,r,assi)            uovo; c.limb(P,W,H,N) = nastro o tubo per i punti P, mezza larghezza W di traverso e H verso N; c.spike = dente
#   c.line(P,r,by)              cordone (by>0) o solco (by<0) che segue la superficie già fatta
#   c.mesh()                    triangoli: chiusa, nessuno spigolo con più di due facce
import numpy as np
import steel as st
def smin(a,b,k):
    if k<=0: return np.minimum(a,b)
    h=np.clip(.5+.5*(b-a)/k,0,1); return b*(1-h)+a*h-k*h*(1-h)
class Carve:
    def __init__(s,lo,hi,step=1.5):
        s.lo=np.array(lo,float); s.h=float(step); s.n=np.ceil((np.array(hi,float)-s.lo)/step).astype(int)+1; s.F=np.full(s.n,60.,np.float32); s.ax=[(s.lo[i]+np.arange(s.n[i])*step).astype(np.float32) for i in range(3)]
    def win(s,a,b):
        i=np.clip(np.floor((np.asarray(a)-s.lo)/s.h).astype(int),0,s.n); j=np.clip(np.ceil((np.asarray(b)-s.lo)/s.h).astype(int)+1,0,s.n); return tuple(slice(p,q) for p,q in zip(i,j))
    def pts(s,w): return np.meshgrid(*(a[q] for a,q in zip(s.ax,w)),indexing="ij",sparse=True)
    def field(s,f,step=5.):                                                  # funzione lenta: si misura su una griglia larga e si interpola
        q=[np.linspace(a[0],a[-1],max(2,int(np.ceil((a[-1]-a[0])/step))+1)) for a in s.ax]; G=f(np.stack(np.meshgrid(*q,indexing="ij"),-1)).astype(np.float32)
        for k in range(3):
            t=(s.ax[k]-q[k][0])/(q[k][1]-q[k][0]); i=np.clip(t.astype(int),0,len(q[k])-2); u=(t-i).reshape([-1 if j==k else 1 for j in range(3)]).astype(np.float32); G=np.take(G,i,k)*(1-u)+np.take(G,i+1,k)*u
        return G
    # ---- forme: (riquadro, distanza)
    def ball(s,c,r,axes=None,pad=20.):
        c=np.asarray(c,float); r=np.broadcast_to(np.asarray(r,float),(3,)); A=np.eye(3) if axes is None else np.asarray(axes,float); e=r.max()+pad; w=s.win(c-e,c+e); X,Y,Z=s.pts(w); d=[X-c[0],Y-c[1],Z-c[2]]; q=[(d[0]*A[i,0]+d[1]*A[i,1]+d[2]*A[i,2]) for i in range(3)]
        k0=np.sqrt(sum((u/v)**2 for u,v in zip(q,r))); k1=np.sqrt(sum((u/v**2)**2 for u,v in zip(q,r)))+1e-6; return w,(k0*(k0-1)/k1).astype(np.float32)
    def limb(s,P,W,H=None,N=None,p=2.,n=None,pad=16.,curve=True):
        """tubo (o nastro, con H e N) per i punti P; W e H un numero o uno per punto; p = quanto è squadrato"""
        P=np.asarray(P,float); m=len(P); W=np.broadcast_to(np.asarray(W,float),(m,)); H=W if H is None else np.broadcast_to(np.asarray(H,float),(m,)); N=np.tile([0,0,1.],(m,1)) if N is None else np.broadcast_to(np.asarray(N,float),(m,3)); A=np.c_[P,W,H,N]
        if curve and m>2: A=st.cr(A,n or max(3,int(np.ceil(np.linalg.norm(np.diff(P,axis=0),axis=1).max()/4.))))
        P,W,H,N=A[:,:3],A[:,3].clip(.3),A[:,4].clip(.3),A[:,5:]; e=np.maximum(W,H).max()+pad; w=s.win(P.min(0)-e,P.max(0)+e); D=np.full(tuple(q.stop-q.start for q in w),60.,np.float32)
        for i in range(len(P)-1):
            a,b=P[i],P[i+1]; v=b-a; L=np.linalg.norm(v)
            if L<1e-6: continue
            T=v/L; M=N[i]+N[i+1]; M=M-T*(M@T); M/=max(1e-9,np.linalg.norm(M)); S=np.cross(T,M); e=max(W[i],W[i+1],H[i],H[i+1])+pad; q=s.win(np.minimum(a,b)-e,np.maximum(a,b)+e); X,Y,Z=s.pts(q); X,Y,Z=X-a[0],Y-a[1],Z-a[2]
            l=X*T[0]+Y*T[1]+Z*T[2]; t=np.clip(l/L,0,1); ww=W[i]+(W[i+1]-W[i])*t; hh=H[i]+(H[i+1]-H[i])*t; u=np.abs((X*S[0]+Y*S[1]+Z*S[2])/ww); k=np.abs((X*M[0]+Y*M[1]+Z*M[2])/hh); mi=np.minimum(ww,hh); z=(l-t*L)/mi
            r=np.sqrt((u*u+k*k if p==2 else (u**p+k**p)**(2/p))+z*z); d=(r-1)*mi; d=np.where(r>1,np.sqrt((X*S[0]+Y*S[1]+Z*S[2])**2+(X*M[0]+Y*M[1]+Z*M[2])**2+(l-t*L)**2)*(1-1/np.maximum(r,1e-6)),d); o=tuple(slice(x.start-y.start,x.stop-y.start) for x,y in zip(q,w)); np.minimum(D[o],d,out=D[o])
        return w,D
    def spike(s,a,b,r,tip=.5,pad=8.): return s.limb([a,b],[r,tip],pad=pad,curve=False)
    # ---- operazioni
    def add(s,f,k=0.): w,D=f; s.F[w]=smin(s.F[w],D,k); return s
    def cut(s,f,k=0.): w,D=f; s.F[w]=-smin(-s.F[w],D,k); return s
    def keep(s,D,k=0.): s.F=-smin(-s.F,-D,k); return s
    def line(s,P,r,by,curve=True):
        w,D=s.limb(P,1.,pad=r+3,curve=curve); d=(D+1.).clip(0)/r; s.F[w]-=np.where(d<1,by*(1-d*d)**2,0).astype(np.float32); return s
    def mesh(s):
        F=s.F.copy(); F[[0,-1]]=60; F[:,[0,-1]]=60; F[:,:,[0,-1]]=60; F[np.abs(F)<1e-5]=1e-5; full=slice(None); sl=lambda k,q:tuple(q[j] if j in q else full for j in range(3))
        for _ in range(20):                                                  # quattro angoli a scacchiera su una faccia: darebbero uno spigolo con quattro facce
            I=F<0; bad=False
            for k in range(3):
                a,b=[j for j in range(3) if j!=k]; lo,hi=slice(None,-1),slice(1,None); c=[sl(k,{a:x,b:y}) for x,y in ((lo,lo),(hi,lo),(hi,hi),(lo,hi))]; v=[I[q] for q in c]; q=(v[0]==v[2])&(v[1]==v[3])&(v[0]!=v[1])
                if q.any():
                    bad=True
                    for j in (0,1): m=q&~v[j]; G=F[c[j]]; G[m]=-1e-4
            if not bad: break
        I=F<0; nc=np.array(F.shape)-1; ids=np.arange(nc.prod()).reshape(nc); V=np.zeros((nc.prod(),3)); C=np.zeros(nc.prod(),int); Q=[]
        for k in range(3):
            a,b=(k+1)%3,(k+2)%3; lo,hi=slice(None,-1),slice(1,None); f0,f1=F[sl(k,{k:lo})],F[sl(k,{k:hi})]; e=(f0<0)!=(f1<0); e[sl(k,{a:slice(0,1)})]=False; e[sl(k,{b:slice(0,1)})]=False; g=np.stack(np.nonzero(e),1); t=f0[e]/(f0[e]-f1[e]); p=g.astype(float); p[:,k]+=t; q=[]
            for da,db in ((-1,-1),(0,-1),(0,0),(-1,0)): j=g.copy(); j[:,a]+=da; j[:,b]+=db; j=ids[tuple(j.T)]; q.append(j); np.add.at(V,j,p); np.add.at(C,j,1)
            q=np.stack(q,1); m=f0[e]>=0; q[m]=q[m][:,::-1]; Q.append(q)
        Q=np.concatenate(Q); V=s.lo+V/np.maximum(1,C)[:,None]*s.h; a,b,c,d=(V[Q[:,i]] for i in range(4)); m=np.linalg.norm(a-c,axis=1)<=np.linalg.norm(b-d,axis=1); T=np.where(m[:,None,None],np.stack([a,b,c],1),np.stack([a,b,d],1)); U=np.where(m[:,None,None],np.stack([a,c,d],1),np.stack([b,c,d],1)); return st.outward(st.clean(np.concatenate([T,U])))
