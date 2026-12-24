# Pelo che copre una superficie intera (mantello, cappuccio, stivale): si pettina un pezzo già costruito, partendo da una fila di punti, e ci si posano ciocche di ciuffi sottili.
# Le ciocche sono mesh scritte qui, non sculture: più fini e quasi istantanee. Solo numpy, misure in mm. I bordi soli (orli, polsini) si possono fare anche così, con poche righe di pettine.
#   S=Skin("mantle.stl"); C=comb(S,seeds,field,stop=fuori)          linee lungo cui il pelo scende
#   T=locks(C,L=78,W=20,…)                                          triangoli per tinta: {"": (n,3,3), "light": …}
#   cards(280)                                                      le stesse ciocche per il gioco: quelle che bastano a coprire, allargate, una carta ognuna (voci "fur" con "cards" di low.json)
#   rows(C,45)                                                      le linee di traverso, per le frange del gioco lungo un bordo (voci "fur" con "line")
import math,struct
import numpy as np
unit=lambda v:v/np.linalg.norm(v,axis=-1,keepdims=True).clip(1e-9)
class Skin:
    """superficie di un STL: punto e normale più vicini, lisciati sui vertici attorno"""
    def __init__(s,path,cell=14.):
        d=open(path,"rb").read(); n=int.from_bytes(d[80:84],"little"); T=np.frombuffer(d[84:],dtype=np.dtype([("n","<f4",3),("v","<f4",(3,3)),("a","<u2")]),count=n)["v"].astype(float)
        V,ix=np.unique(np.round(T.reshape(-1,3),3),axis=0,return_inverse=True); F=ix.reshape(-1,3); fn=np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0]); N=np.zeros_like(V)
        for k in range(3): np.add.at(N,F[:,k],fn)
        N=unit(N); fn=unit(fn); X,Y=[V],[N]; e=np.ceil(np.linalg.norm(T-np.roll(T,1,1),axis=2).max(1)/5).clip(1,16).astype(int)          # triangoli grandi: punti in più ogni 5 mm, sennò "il più vicino" è un vertice lontano
        for k in np.unique(e[e>1]):
            i=np.nonzero(e==k)[0]; W=np.array([(a,b,k-a-b) for a in range(k+1) for b in range(k+1-a) if max(a,b,k-a-b)<k])/k; m=(3*W.min(1))[None,:,None]; X.append(np.einsum("mc,tcj->tmj",W,T[i]).reshape(-1,3)); Y.append((np.einsum("mc,tcj->tmj",W,N[F[i]])*(1-m)+fn[i][:,None]*m).reshape(-1,3))
        V,N=np.concatenate(X),np.concatenate(Y); s.V,s.N,s.cell,s.g=V,unit(N),cell,{}
        for i,k in enumerate(map(tuple,np.floor(V/cell).astype(int))): s.g.setdefault(k,[]).append(i)
        s.g={k:np.array(v) for k,v in s.g.items()}
    def near(s,P,N=None,soft=5.):
        """N = da che parte si guarda: la faccia di dietro di un pezzo sottile non conta"""
        Q,M,D=np.empty_like(P),np.empty_like(P),np.empty(len(P)); c=s.cell
        for i,p in enumerate(P):
            k=np.floor(p/c).astype(int)
            for r in (1,2,4,8):
                j=[s.g[q] for q in ((k[0]+a,k[1]+b,k[2]+e) for a in range(-r,r+1) for b in range(-r,r+1) for e in range(-r,r+1)) if q in s.g]
                if not j: continue
                j=np.concatenate(j)
                if N is not None: j=j[s.N[j]@N[i]>.2]
                if len(j): break
            else: raise ValueError("nessuna superficie vicino a %s"%p)
            d=((s.V[j]-p)**2).sum(1); m=d.min(); w=np.exp(-(np.sqrt(d)-math.sqrt(m))**2/(2*soft*soft)); w/=w.sum(); n=unit((s.N[j]*w[:,None]).sum(0)); a=(s.V[j]*w[:,None]).sum(0); Q[i]=p-n*((p-a)@n); M[i]=n; D[i]=math.sqrt(m)
        return Q,M,D
class Comb:
    """P, N: (passi, linee, 3); end[linea] = ultimo passo sulla superficie, da lì in poi la linea va dritta (il pelo che sporge)"""
    def __init__(s,P,N,end,step,closed): s.P,s.N,s.end,s.step,s.closed=P,N,end,step,closed
def comb(skin,seeds,field,stop=None,step=6.,n=60,over=20,closed=False,drop=.25):
    """field(P,N) = verso del pelo, portato sulla superficie; stop(P,N) = vero dove la linea finisce; drop = quanto cade il pelo che sporge"""
    P,N,_=skin.near(np.asarray(seeds,float)); L,M=[P],[N]; m=len(P); end=np.full(m,n); live=np.ones(m,bool); D=np.zeros_like(P)
    for j in range(n):
        f=np.asarray(field(P,N),float); f=unit(f-(f*N).sum(1,keepdims=True)*N); D=np.where(live[:,None],f,D); Q=P+D*step; R=N.copy(); i=np.nonzero(live)[0]
        if len(i):
            q,r,d=skin.near(Q[i],N[i]); out=np.linalg.norm(q-Q[i],axis=1)>step*.5; out|=(d>step*1.6)|((r*N[i]).sum(1)<.86)            # finita la superficie (una soglia più larga fa scivolare le linee lungo un orlo obliquo), o girato lo spigolo
            if stop is not None: out|=np.asarray(stop(q,r),bool)
            Q[i]=np.where(out[:,None],Q[i],q); R[i]=np.where(out[:,None],N[i],r); end[i[out]]=j; live[i[out]]=False
        P,N=Q,R; L.append(P); M.append(N)
        if not live.any(): break
    L,M=np.array(L),np.array(M); k=len(L)
    for i in range(m):                                                        # oltre la fine: dritte, un poco verso il basso
        e=min(end[i],k-1); d=unit(L[e,i]-L[max(0,e-1),i]) if e else unit(np.array([0,0,-1.])); d=unit(d+np.array([0,0,-drop])); a=np.arange(1,k-e)[:,None]; L[e+1:,i]=L[e,i]+d*a*step; M[e+1:,i]=M[e,i]
    d=unit(L[-1]-L[-2]); a=np.arange(1,over+1)[:,None,None]; return Comb(np.concatenate([L,L[-1]+d*a*step]),np.concatenate([M,np.repeat(M[-1:],over,0)]),np.minimum(end,k-1),step,closed)
def brim(line,step=6.,n=26,back=2,closed=False,drop=0.):
    """pettine dritto lungo un bordo: line = [(punto, fuori, verso del pelo)] fitta; back = quanti passi prima del bordo nascono le ciocche. Copre orli, polsini, spigoli"""
    a=np.array([[list(map(float,v)) for v in q[:3]] for q in line]); a=a[:-1] if closed and np.linalg.norm(a[0,0]-a[-1,0])<1 else a; D=unit(a[:,2]); N=unit(a[:,1]-(a[:,1]*D).sum(1,keepdims=True)*D); k=np.arange(n+back)[:,None,None]-back; g=np.maximum(k,0)*step
    return Comb(a[:,0]+D*k*step+np.array([0,0,-1.])*drop*g*g/(n*step),np.repeat(N[None],n+back,0),np.full(len(a),back),step,closed)
def _at(C,s,u):
    """punto e normale a s mm lungo la linea u (con la virgola)"""
    m=C.P.shape[1]; a=np.clip(s/C.step,0,len(C.P)-1.001); j=a.astype(int); a=(a-j)[...,None]; u=u%m if C.closed else np.clip(u,0,m-1.001); i=np.floor(u).astype(int); b=(u-i)[...,None]; i2=(i+1)%m
    f=lambda A:(A[j,i]*(1-a)+A[j+1,i]*a)*(1-b)+(A[j,i2]*(1-a)+A[j+1,i2]*a)*b; return f(C.P),f(C.N)
def _ring(C,j):
    """la fila di traverso al passo j: lunghezza lungo la fila, linee vive"""
    P=C.P[j]; Q=np.concatenate([P,P[:1]]) if C.closed else P; live=C.end>=j; l=np.linalg.norm(np.diff(Q,axis=0),axis=1); ok=live[:-1]&live[1:] if not C.closed else live&np.roll(live,-1); return l,ok&(l<45)            # oltre 45 mm due linee non sono più vicine: lì in mezzo non nasce niente
def roots(C,every,wide,seed=1,first=0.,last=0.,jit=.35):
    """radici sparse: (s, u). every = mm fra una fila e l'altra, wide = mm fra una ciocca e l'altra; last = quanto prima della fine si fermano"""
    rnd=np.random.default_rng(seed); S,U=[],[]; s=first; r=0; top=C.end.max()*C.step
    while s<=top:
        l,ok=_ring(C,min(int(round(s/C.step)),len(C.P)-1)); k=np.r_[0,np.cumsum(l*ok)]; n=int(round(k[-1]/wide))
        if n:
            q=(np.arange(n)+.5*(r%2)+rnd.uniform(-jit,jit,n)).clip(0,n-.001)*k[-1]/n; i=np.searchsorted(k,q,side="right")-1; i=i.clip(0,len(l)-1); u=i+((q-k[i])/l[i].clip(1e-6)).clip(0,1); S.append(s+rnd.uniform(-jit,jit,n)*every); U.append(u)
        s+=every; r+=1
    if not S: return np.empty(0),np.empty(0)
    S,U=np.concatenate(S).clip(0),np.concatenate(U); e=np.interp(U,np.arange(len(C.end)+1),np.r_[C.end,C.end[:1]]*C.step); m=S<=e-last; return S[m],U[m]
LONG=1.2                                                                      # nel gioco la ciocca è un poco più lunga: nella carta le punte svaniscono prima del bordo
AXES=[]                                                                       # le ciocche fatte finora: asse, normali, lato, larghezza, tinta (le legge cards, poi si svuota)
def locks(C,L=70.,W=18.,every=24.,wide=None,strands=5,lift=.16,sway=.22,seed=1,first=0.,last=0.,size=None,tints=(("",1.),),pick=None,flick=.10):
    """ciocche: L lunghezza, W larghezza, lift = quanto si alzano (quota di L), size(s,u,P) = quanto grandi lì (1 = intere), tints = tinte e quanta parte ne prende ognuna, pick(P,caso) = tinta scelta a mano (indice)"""
    rnd=np.random.default_rng(seed+100); s,u=roots(C,every,wide or W*.72,seed,first,last); n=len(s); P0,_=_at(C,s,u); k=np.ones(n) if size is None else np.asarray(size(s,u,P0),float); m=k>.12; s,u,k,P0=s[m],u[m],k[m],P0[m]; n=len(s)
    l=L*k*rnd.uniform(.78,1.14,n); w=W*(.35+.65*k)*rnd.uniform(.78,1.2,n)
    t=np.array([0,.26,.52,.78,1.]); sw=rnd.uniform(-1,1,n)*sway*l; bend=rnd.uniform(-1,1,n)*sway*.6*l; hk=lift*l*rnd.uniform(.7,1.35,n); tip=rnd.uniform(.35,1.15,n)+flick*8*(rnd.random(n)<.16)
    M=C.P.shape[1]; S=s[:,None]+l[:,None]*t; lo=np.floor(u)[:,None]; g=np.linalg.norm(_at(C,S,lo+1)[0]-_at(C,S,lo)[0],axis=2); solo=g.max(1)>2.2*g[:,0]+10; u=np.where(solo,np.round(u)%M if C.closed else np.round(u).clip(0,M-1),u)            # dove due linee vicine si allontanano la ciocca ne segue una sola, sennò si stira
    t3=np.array([0,.5,1.])*LONG; q3,n3=_at(C,s[:,None]+l[:,None]*t3,np.repeat(u[:,None],3,1)); q3=q3+unit(np.cross(q3[:,2]-q3[:,0],n3[:,1]))[:,None]*(sw[:,None]*t3**1.4+bend[:,None]*np.sin(np.pi*t3/LONG))[...,None]      # la stessa ciocca per il gioco, stesa sulla superficie: la alza cards
    Q,N=_at(C,S,np.repeat(u[:,None],5,1)); Q=Q+unit(np.cross(np.gradient(Q,axis=1),N))*(sw[:,None]*t**1.4+bend[:,None]*np.sin(np.pi*t))[...,None]; rise=np.stack([-.22+0*tip,.62+0*tip,1+0*tip,.85+.15*tip,tip],1); Q=Q+N*(hk[:,None]*rise)[...,None]                     # asse di ogni ciocca
    T=unit(np.gradient(Q,axis=1)); X=unit(np.cross(T,N)); Y=unit(np.cross(X,T)); K=strands; o=np.linspace(-1,1,K)+rnd.uniform(-.22,.22,(n,K)); fan=np.array([.72,1.,.86,.5,.16]); wide_=np.array([.62,1.,.88,.56])
    lk=(1-.24*np.abs(o)**1.5+rnd.uniform(-.13,.09,(n,K))); a=t[None,None]*lk[...,None]; j=np.clip((a*4).astype(int),0,3); q=(a*4-j)[...,None]; I=np.arange(n)[:,None,None]; g=lambda A:A[I,j]*(1-q)+A[I,j+1]*q          # ogni ciuffo è lungo il suo
    c=g(Q)+g(X)*(o[...,None]*fan*w[:,None,None]/2+rnd.uniform(-.5,.5,(n,K,1))*t**2*w[:,None,None]*.35)[...,None]+g(Y)*((1-o[...,None]**2)*w[:,None,None]*.17*np.sin(np.pi*(.15+.7*t))+rnd.uniform(-.06,.10,(n,K,1))*w[:,None,None]*t)[...,None]
    d=(w[:,None]/K*1.75*rnd.uniform(.75,1.2,(n,K)))[...,None]*wide_; x,y=g(X),g(Y); r=c[:,:,:4]; e=d[...,None]; A=r-x[:,:,:4]*e*.5-y[:,:,:4]*e*.16; B=r+x[:,:,:4]*e*.5-y[:,:,:4]*e*.16; H=r+y[:,:,:4]*e*.46; z=c[:,:,4]                                     # sezione a triangolo: una costa in cima
    f=[]; R=[A,B,H]
    for i in range(3):
        for p,q_ in ((0,1),(1,2),(2,0)): f+=[(R[p][:,:,i],R[q_][:,:,i],R[q_][:,:,i+1]),(R[p][:,:,i],R[q_][:,:,i+1],R[p][:,:,i+1])]
    f+=[(R[p][:,:,3],R[q_][:,:,3],z) for p,q_ in ((0,1),(1,2),(2,0))]+[(A[:,:,0],H[:,:,0],B[:,:,0])]; F=np.stack([np.stack(v,-2) for v in f],2)          # (ciocche, ciuffi, facce, 3, 3)
    v=np.einsum("...i,...i->...",F[...,0,:],np.cross(F[...,1,:],F[...,2,:])).sum(-1); bad=v<0; F[bad]=F[bad][...,::-1,:]                               # facce in fuori
    h=np.cumsum([b for _,b in tints])/sum(b for _,b in tints); z=rnd.random(n); ti=np.searchsorted(h,z) if pick is None else np.asarray(pick(P0,z),int); AXES.append((q3,n3,X[:,2],w,l,ti)); return {a:F[ti==i].reshape(-1,3,3) for i,(a,_) in enumerate(tints)}
TINTS=(1.,1.25,.70)                                                            # tinte delle ciocche nel gioco: normale, chiara, scura
def cards(count,wide=2.4,least=30.,up=(-.04,.09,.20),tone=None,need=None):
    """`count` delle ciocche fatte dall'ultima volta, larghe `wide` volte: [tre punti, tre normali, lato, larghezza, tinta]. Si sceglie ogni volta quella che copre più pelle ancora nuda (due strati, il secondo vale meno), così non restano chiazze.
    up = alzata di radice, metà e punta (quota della lunghezza): sale sempre, a embrice, sennò la punta affonda nel ciuffo dopo e resta tagliata dritta. tone(P) = quanto chiaro è il pelo in quel punto; need(P) = quanto conta coprirlo (dove il capo si stira nei movimenti ci vuole uno strato in più)"""
    q,n,x,w,l,t=(np.concatenate([a[i] for a in AXES]) for i in range(6)); AXES.clear(); m=l>=least; q,n,x,w,l,t=(a[m] for a in (q,n,x,w,l,t)); c=np.array(TINTS)[t.astype(int)]*(1 if tone is None else tone(q[:,0]))
    g=max(4.,np.median(l)*.12); S=np.concatenate([q[:,0],q[:,1]]); M=np.concatenate([n[:,0],n[:,1]]); _,i=np.unique(np.floor(S/g).astype(int),axis=0,return_index=True); S,M=S[i],M[i]; need=np.ones(len(S)) if need is None else need(S); cover=np.zeros((len(q),len(S)),bool)      # punti da coprire: dove il pelo nasce e passa
    for a,b,lo in ((0,1,0.),(1,2,.5)):
        e=q[:,b]-q[:,a]; L=np.linalg.norm(e,axis=1); e=e/L[:,None]; y=unit(np.cross(n[:,a],e)); r=S[None]-q[:,a][:,None]; k=(r*e[:,None]).sum(2)/L[:,None]; z=lo+k*.5; cover|=(k>=0)&(k<1)&(z>.08)&(z<.78)&(np.abs((r*y[:,None]).sum(2))<(w*wide)[:,None]*(.40-.22*np.clip(z-.45,0,1)/.33))&(np.abs((r*n[:,a][:,None]).sum(2))<.35*L[:,None])&(M@n[:,a].T>.3).T
    got=np.zeros(len(S),int); ok=[]; free=np.ones(len(q),bool)
    for _ in range(min(count,len(q))): i=int(np.argmax((cover@(np.where(got==0,1.,np.where(got==1,.4,.05))*need))*free)); ok.append(i); free[i]=False; got+=cover[i]
    print("COPERTURA %d ciuffi su %d: nudo %.1f%%, uno strato %.0f%%"%(len(ok),len(q),100*(got==0).mean(),100*(got==1).mean()))
    d=q[:,2]-q[:,0]; bow=(unit(d)*(n[:,2]-n[:,0])).sum(1).clip(0,1)                    # dove la superficie è tonda (cima della testa, spalle) la punta si alza già da sé
    q=q+n*(np.array(up)*(l*LONG*(1-.8*bow)*np.random.default_rng(len(q)).uniform(.75,1.3,len(q)))[:,None])[...,None]
    return [[q[i].round(1).tolist(),n[i].round(3).tolist(),x[i].round(3).tolist(),round(float(w[i]*wide),1),round(float(c[i]),2)] for i in ok]
def rows(C,every=45.,first=0.,step=12.,last=0.):
    """linee di traverso per le frange del gioco: elenco di ([[punto, fuori, verso],…], chiusa)"""
    o=[]; s=first
    while s<=C.end.max()*C.step-last:
        j=min(int(round(s/C.step)),len(C.P)-2); live=C.end*C.step>=s+last; m=len(live); D=unit(C.P[j+1]-C.P[j]); full=C.closed and live.all(); runs=[]; run=[]
        for i in list(range(m))+([] if not C.closed or full else list(range(m))):
            if live[i]: run.append(i)
            elif run: runs.append(run); run=[]
        if run: runs.append(run)
        for r in ([list(range(m))] if full else [r for i,r in enumerate(runs) if len(r)>2 and not any(set(r)<=set(q) and (len(q)>len(r) or k<i) for k,q in enumerate(runs) if k!=i)]):
            P=C.P[j,r]; k=np.r_[0,np.cumsum(np.linalg.norm(np.diff(P,axis=0),axis=1))]; n=max(3,int(round(k[-1]/step)))
            if k[-1]<30: continue
            t=np.linspace(0,k[-1],n+1); g=lambda A:np.stack([np.interp(t,k,A[r][:,c]) for c in range(3)],1); o.append(([[p.tolist(),a.tolist(),b.tolist()] for p,a,b in zip(g(C.P[j]),unit(g(C.N[j])),unit(g(D)))],full))
        s+=every
    return o
def stl(T):
    T=np.asarray(T,dtype="<f4"); a=np.zeros(len(T),dtype=np.dtype([("n","<f4",3),("v","<f4",(3,3)),("a","<u2")])); a["v"]=T; return bytes(80)+struct.pack("<I",len(T))+a.tobytes()
