# Metallo scritto come mesh, non come scultura: lastre, piume d'acciaio, bordi, cordoni, trecce e bassorilievi. Linee nitide, niente dentini sui tagli, quasi istantaneo.
# Solo numpy, misure in mm. Tutto è chiuso (nessun bordo aperto): lo controlla mesh.py. Lo usa gen_raven.py
#   Tube(S)                 tronco o arto da una tabella di sezioni, curva morbida tra una e l'altra; at(t,gradi,k) = punti e normali, k mm in fuori
#   Form([tubi],k)          più tubi fusi in una superficie sola (busto e spalle): hit(da, verso, k) = dove esce un raggio
#   plate(P,N,th)           lastra da una griglia di punti; disk(sagoma) fa la griglia di una sagoma a stella attorno al centro
#   feather(C,N,W,…)        piuma: lama con costa e barbe incise ("vane"), filo chiaro ("edge"), la stessa per il gioco ("low")
#   sweep(P,N,profilo)      profilo trascinato lungo un percorso: bordi e cornici; rope = cordone ritorto, plait = treccia piatta
#   Relief                  bassorilievo disegnato di fronte, a strati, da posare su una superficie
import math,struct
import numpy as np
unit=lambda v:v/np.linalg.norm(v,axis=-1,keepdims=True).clip(1e-9)
mirror=lambda T:(T*(-1,1,1))[:,::-1]                                         # la copia dall'altra parte
both=lambda T:np.concatenate([T,mirror(T)])
def stl(T):
    T=np.asarray(T,"<f4"); n=unit(np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0])); o=np.zeros(len(T),dtype=np.dtype([("n","<f4",3),("v","<f4",(3,3)),("a","<u2")])); o["n"],o["v"]=n,T; return bytes(80)+struct.pack("<I",len(T))+o.tobytes()
def clean(T):                                                               # punti al millesimo e via i triangoli nulli (senza arrotondare, un pezzo girato dopo si riapre)
    q=np.round(T,3); return q[~((q[:,0]==q[:,1]).all(1)|(q[:,1]==q[:,2]).all(1)|(q[:,0]==q[:,2]).all(1))]
def volume(T): return float(np.einsum("ij,ij->",T[:,0],np.cross(T[:,1],T[:,2])))/6
def outward(T): return T if volume(T)>=0 else T[:,::-1]
def _quads(I):                                                              # indici (righe, colonne) -> triangoli, normale = colonne x righe
    a,b,c,d=I[:-1,:-1],I[:-1,1:],I[1:,1:],I[1:,:-1]; return np.concatenate([np.stack([a,b,c],-1).reshape(-1,3),np.stack([a,c,d],-1).reshape(-1,3)])
def cr(P,n=8,closed=False):                                                 # curva morbida per i punti dati, n tratti fra uno e l'altro
    P=np.asarray(P,float); m=len(P); k=m if closed else m-1; i=np.repeat(np.arange(k),n); u=np.tile(np.arange(n)/n,k).reshape((-1,)+(1,)*(P.ndim-1)); g=(lambda j:P[j%m]) if closed else (lambda j:P[np.clip(j,0,m-1)])
    a,b,c,d=g(i-1),g(i),g(i+1),g(i+2); o=.5*(2*b+(c-a)*u+(2*a-5*b+4*c-d)*u*u+(3*b-a-3*c+d)*u**3); return o if closed else np.concatenate([o,P[-1:]])
def even(P,step,closed=False):                                              # punti ogni step mm lungo la linea
    P=np.asarray(P,float); Q=np.concatenate([P,P[:1]]) if closed else P; l=np.r_[0,np.cumsum(np.linalg.norm(np.diff(Q,axis=0),axis=1))]; n=max(2,round(l[-1]/step)); s=np.linspace(0,l[-1],n+1); o=np.stack([np.interp(s,l,Q[:,k]) for k in range(Q.shape[1])],1); return o[:-1] if closed else o
class Line:
    """percorso per punti radi: at(s) = punto, di traverso, avanti, fuori a s mm dall'inizio"""
    def __init__(s,C,N,curve=True):
        C,N=np.asarray(C,float),np.asarray(N,float)
        if curve: k=max(4,math.ceil(160/len(C))); C,N=cr(C,k),cr(N,k)
        s.l=np.r_[0,np.cumsum(np.linalg.norm(np.diff(C,axis=0),axis=1))]; s.L=s.l[-1]; T=unit(np.gradient(C,s.l,axis=0)); s.C,s.T,s.N=C,T,unit(N-(N*T).sum(1,keepdims=True)*T)
    def at(s,q):
        f=lambda A:np.stack([np.interp(q,s.l,A[:,k]) for k in range(3)],-1); T=unit(f(s.T)); N=f(s.N); N=unit(N-(N*T).sum(-1,keepdims=True)*T); return f(s.C),np.cross(T,N),T,N
class Tube:
    """sezioni (posto lungo l'asse, centro a, centro b, misura a, misura b): axis "z" = tronco e gambe (0 gradi davanti, 90 verso +X), "x" = braccio (0 davanti, 90 sopra)"""
    def __init__(s,S,axis="z",k=0):
        S=np.array(sorted(S),float); S[:,3:]+=2*k; s.S=cr(S,12); s.axis=axis; s.t0,s.t1=S[0,0],S[-1,0]
    def sec(s,t): return [np.interp(t,s.S[:,0],s.S[:,j]) for j in range(1,5)]
    def _p(s,t,deg):
        t,deg=np.broadcast_arrays(np.asarray(t,float),np.asarray(deg,float)); a,b,w,d=s.sec(t); r=np.radians(deg)
        return np.stack([a+w/2*np.sin(r),b-d/2*np.cos(r),t],-1) if s.axis=="z" else np.stack([t,a-w/2*np.cos(r),b+d/2*np.sin(r)],-1)
    def at(s,t,deg,k=0):
        P=s._p(t,deg); e=1.5; dt=s._p(np.asarray(t)+e,deg)-s._p(np.asarray(t)-e,deg); dg=s._p(t,np.asarray(deg)+.5)-s._p(t,np.asarray(deg)-.5); N=unit(np.cross(dg,dt) if s.axis=="z" else np.cross(dt,dg)); a,b=s.sec(t)[:2]; c=np.stack(np.broadcast_arrays(a,b,np.asarray(t,float)) if s.axis=="z" else np.broadcast_arrays(np.asarray(t,float),a,b),-1); N=np.where(((P-c)*N).sum(-1,keepdims=True)<0,-N,N); return P+N*np.asarray(k,float)[...,None],N
    def deg(s,t,x,back=False):                                              # angolo del punto a larghezza x visto da davanti o da dietro (solo tronco)
        a,_,w,_=s.sec(t); q=np.degrees(np.arcsin(np.clip(2*(np.asarray(x,float)-a)/w,-1,1))); return 180-q if back else q
class Form:
    """tubi fusi con una sfumatura larga k mm: la superficie si trova sparando un raggio da dentro"""
    def __init__(s,tubes,k=36.): s.tubes,s.k=tubes,k
    def f(s,P):                                                             # distanza circa, negativa dentro
        o=None
        for T in s.tubes:
            q=P[...,2] if T.axis=="z" else P[...,0]; t=np.clip(q,T.t0,T.t1); a,b,w,d=T.sec(t); u,v=(P[...,0],P[...,1]) if T.axis=="z" else (P[...,1],P[...,2]); r=(np.hypot((u-a)*2/w,(v-b)*2/d)-1)*np.minimum(w,d)/2; e=np.abs(q-t); r=np.where(e>0,np.hypot(np.maximum(r,0),e)+np.minimum(r,0)*0,r)
            if o is None: o=r
            else: h=np.clip(.5+.5*(o-r)/s.k,0,1); o=o*(1-h)+r*h-s.k*h*(1-h)
        return o
    def hit(s,O,D,k=0,far=330.,step=5.):
        O,D=np.broadcast_arrays(np.asarray(O,float),np.asarray(D,float)); D=unit(D); n=O.shape[:-1]; b=np.full(n,far); a=np.zeros(n); go=np.ones(n,bool)
        for t in np.arange(far,0,-step):
            i=go&(s.f(O+D*t)<0); a[i]=t; b[i]=t+step; go&=~i
            if not go.any(): break
        for _ in range(12): m=(a+b)/2; i=s.f(O+D*m[...,None])<0; a=np.where(i,m,a); b=np.where(i,b,m)
        P=O+D*a[...,None]; e=np.eye(3)*2; N=unit(np.stack([s.f(P+e[j])-s.f(P-e[j]) for j in range(3)],-1)); return P+N*np.asarray(k,float)[...,None],N
# ---- lastre
def normals(P,ref=None,close=False):                                        # normali di una griglia (righe, colonne, 3); ref = da che parte sta il fuori
    Q=np.concatenate([P[:,-1:],P,P[:,:1]],1) if close else P; c=np.gradient(Q,axis=1); c=c[:,1:-1] if close else c; N=np.cross(c,np.gradient(P,axis=0)); z=np.linalg.norm(N,axis=-1)<1e-9
    if z.any(): N[z]=np.broadcast_to(N[~z].mean(0) if ref is None else np.asarray(ref,float),N.shape)[z]
    N=unit(N); return N if ref is None else np.where((N*ref).sum(-1,keepdims=True)<0,-N,N)
def plate(P,N,th=3.,close=False):
    """griglia (righe, colonne, 3) e normali -> lastra chiusa, th mm in dentro; close = le colonne fanno il giro"""
    r,c=P.shape[:2]; V=np.concatenate([P.reshape(-1,3),(P-N*(th[...,None] if isinstance(th,np.ndarray) else th)).reshape(-1,3)]); I=np.arange(r*c).reshape(r,c); I=np.c_[I,I[:,0]] if close else I; J=I+r*c; w=lambda a,b:_quads(np.stack([a,b]))
    F=[_quads(I),_quads(J)[:,::-1],w(J[0],I[0]),w(I[-1],J[-1])]+([] if close else [w(I[:,0],J[:,0]),w(J[:,-1],I[:,-1])]); return outward(clean(V[np.concatenate(F)]))
def disk(O,c=None,step=5.,rows=None):                                        # sagoma chiusa (n, 2) -> griglia (righe, n, 2) dal centro al bordo
    O=np.asarray(O,float); c=O.mean(0) if c is None else np.asarray(c,float); m=rows or max(3,round(np.linalg.norm(O-c,axis=1).max()/step)); r=np.linspace(0,1,m+1); return c+(O-c)*r[:,None,None]
def soft(P,r,n=4):                                                          # spigoli di una sagoma chiusa arrotondati di r mm
    P=np.asarray(P,float); o=[]
    for i,p in enumerate(P):
        a,b=(p+(e-p)*min(.48,(r if np.isscalar(r) else r[i])/max(1e-6,np.linalg.norm(e-p))) for e in (P[i-1],P[(i+1)%len(P)])); u=np.linspace(0,1,n+1)[:,None]; o.append((1-u)**2*a+2*u*(1-u)*p+u*u*b)
    return np.concatenate(o)
# ---- piuma
def feather(C,N,W,root=.6,full=.5,tip=2.,skew=0.,camber=.17,rib=(3.6,1.7),pitch=7.,depth=.6,th=2.4,edge=4.,start=.12,beta=1.4,lows=(0,.32,.6,.83),curve=True,fold=1.6):
    """C = costa dalla radice alla punta, N = fuori, W = larghezza massima. root = quota di larghezza alla radice, full = dove è più larga, tip = quanto è piena la punta (1 dritta, 2 a mandorla),
    skew = costa fuori centro, camber = quanto scendono i lati (fold: 1 a tetto, 2 a coppo), rib = larghezza e altezza della costa, pitch e depth = barbe, edge = filo chiaro, start = da dove parte il filo, lows = file della piuma da gioco"""
    l=Line(C,N,curve); L=l.L; t_=lambda s:np.asarray(s,float)/L
    hw=lambda s:np.where(t_(s)<full,root+(1-root)*np.sin(np.clip(t_(s)/full,0,1)*np.pi/2),1-np.clip((t_(s)-full)/(1-full),0,1)**tip)*W/2; bow=lambda q,h:-camber*h*np.abs(q)**fold; env=lambda s:np.clip(1-(t_(s)/.93)**4,0,1)
    put=lambda s,x,z:(lambda P,B,T,M:P+B*x[...,None]+M*z[...,None])(*l.at(s))
    n=max(2,round(.92*L/pitch)); q=.92*L/n; S=np.array([q*(i+f) for i in range(n) for f in (0,.6,.74,.88)]+[.92*L,.955*L,.982*L,L]); G=np.r_[np.tile([0,0,1.,0],n),0,0,0,0]
    r1,r2=rib[0]/2,rib[0]/2+1.3; sg=np.array([-1]*6+[0]+[1]*6,float); f=np.array([1,.92,.66,.36,0,0,0,0,0,.36,.66,.92,1]); m=np.array([r2]*5+[r1,0,r1]+[r2]*5); up=np.array([0,0,0,0,0,.74,1,.74,0,0,0,0,0])*rib[1]; fade=np.array([.4,.8,1,1,.3,0,0,0,.3,1,1,.8,.4])
    s=S[:,None]+f**1.15*np.minimum(beta*W/2,.5*(L-S))[:,None]*np.minimum(1,S/(.12*L))[:,None]; h=hw(s)*(1+sg*skew); c=np.minimum(1,h/(r2*1.5)); x=sg*(m*c+f*np.maximum(0,h-m*c)); z=bow(x/h.clip(1e-6),h)+up*env(s)*c-depth*G[:,None]*fade*np.minimum(1,h/9)
    A=put(s,x,z); r,k=x.shape; e=[0,k//2,k-1]; zb=z[:,e]-th; zb[:,1]=-th; Bt=put(s[:,e],x[:,e],zb); V=np.concatenate([A.reshape(-1,3),Bt.reshape(-1,3)]); I=np.arange(r*k).reshape(r,k); J=np.arange(r*3).reshape(r,3)+r*k; w=lambda a,b:_quads(np.stack([a,b]))
    cap=[(J[0,1],I[0,j+1],I[0,j]) for j in range(k-1)]+[(J[0,1],I[0,0],J[0,0]),(J[0,1],J[0,2],I[0,k-1])]; vane=outward(clean(V[np.concatenate([_quads(I),_quads(J)[:,::-1],w(I[:,0],J[:,0]),w(J[:,2],I[:,-1]),np.array(cap)])]))
    # filo chiaro: un bordo per lato, che si richiude sulla punta
    rows=max(8,round(L/8)); a=np.linspace(0,1,rows+1); s=L*(start+(1-start)*(a*.35+.65*np.sin(a*np.pi/2))); E=[]
    for g in (-1,1):
        h=hw(s)*(1+g*skew); sl=np.gradient(h,s); e=edge*np.minimum(1,.35+6*a)*np.sqrt(1+sl**2); xi=np.maximum(0,h-e); q=np.minimum(1,h/6); zt=lambda x:bow(x/h.clip(1e-6),h)
        xi=np.maximum(.15,xi); X=np.stack([xi,xi+.9*q,h-1.1*q,h+.55*q,h-1.1*q,xi],1); Z=np.stack([zt(xi)-.7,zt(xi+.9*q)+.6*q,zt(h-1.1*q)+.8*q,zt(h)-th*.5,zt(h)-th-.5*q,zt(xi)-th*.7],1); Ss=np.repeat(s[:,None],6,1); X[-1]=.15; Z[-1]=-th*.45; Ss[-1]=L+.9
        V=put(np.minimum(Ss,L),g*X,Z); V[-1]=V[-1]+l.at(np.array(L))[2]*.9; I=np.arange(V.shape[0]*6).reshape(-1,6); I=np.c_[I,I[:,0]]; E.append(outward(clean(V.reshape(-1,3)[np.concatenate([_quads(I),[(0,j+1,j) for j in range(1,5)]])])))
    s=np.array(lows)*L; h=hw(s); X=np.stack([-h*(1-skew),h*0,h*(1+skew)],1); Z=np.stack([bow(1,h*(1-skew))+.7,rib[1]*.6*env(s)+.2,bow(1,h*(1+skew))+.7],1); v=np.concatenate([put(np.repeat(s[:,None],3,1),X,Z).reshape(-1,3),put(np.array([L]),np.zeros(1),np.zeros(1))]); I=np.arange(len(s)*3).reshape(-1,3); t=len(v)-1; F=np.concatenate([_quads(I),[(I[-1,0],I[-1,1],t),(I[-1,1],I[-1,2],t)]])
    return dict(vane=vane,edge=np.concatenate(E),low=dict(v=v,f=F,loc=np.r_[np.stack([X,np.repeat(s[:,None],3,1)],-1).reshape(-1,2),[[0,L]]],L=L,W=W,row=np.r_[np.repeat(np.arange(len(s)),3),len(s)]))
# ---- profili trascinati
circ=lambda r,n=8,a0=0.:np.stack([r*np.cos(np.arange(n)*2*np.pi/n+a0),r*np.sin(np.arange(n)*2*np.pi/n+a0)],1)
bead=lambda w,h,sink=2.:np.array([(-w/2,-sink),(-w/2,h*.42),(-w*.40,h*.80),(-w*.2,h),(w*.2,h),(w*.40,h*.80),(w/2,h*.42),(w/2,-sink)])          # bordo tondo
frame=lambda w,h,b=2.6,sink=2.:np.array([(-w/2,-sink),(-w/2,h*.7),(-w/2+.8,h),(-w/2+b-.6,h),(-w/2+b+.6,h*.55),(w/2-b-.6,h*.55),(w/2-b+.6,h),(w/2-.8,h),(w/2,h*.7),(w/2,-sink)])      # fascia con due fili ai lati
def sweep(P,N,prof,closed=False,wide=None,high=None):
    """profilo (di traverso, in fuori) lungo P; agli angoli il taglio è a 45 gradi. wide, high = quanto largo e alto in ogni punto (1 = intero)"""
    P,N=np.asarray(P,float),np.asarray(N,float); n,m=len(P),len(prof); d=unit(np.diff(np.concatenate([P,P[:1]]) if closed else P,axis=0)); a=np.concatenate([d[-1:],d]) if closed else np.concatenate([d[:1],d]); b=d if closed else np.concatenate([d,d[-1:]]); a=a[:n]; T=unit(a+b); N=unit(N-(N*T).sum(1,keepdims=True)*T); B=np.cross(T,N)
    c=(T*b).sum(1).clip(.5,1); q=np.abs(((b-a)*B).sum(1))/np.linalg.norm(b-a,axis=1).clip(1e-6); k=(1+(1/c-1)*q)*(1 if wide is None else np.asarray(wide,float)); hi=np.ones(n) if high is None else np.asarray(high,float)*np.ones(n); p=np.asarray(prof,float)
    V=P[:,None]+B[:,None]*(p[None,:,0]*k[:,None])[...,None]+N[:,None]*(p[None,:,1]*hi[:,None])[...,None]; I=np.arange(n*m).reshape(n,m); I=np.c_[I,I[:,0]]; I=np.concatenate([I,I[:1]]) if closed else I; F=[_quads(I)]; V=V.reshape(-1,3)
    if not closed:
        C=np.stack([V[:m].mean(0),V[-m:].mean(0)]); z=len(V); V=np.concatenate([V,C]); F+=[np.array([(z,(j+1)%m,j) for j in range(m)]),np.array([(z+1,(n-1)*m+j,(n-1)*m+(j+1)%m) for j in range(m)])]
    return outward(clean(V[np.concatenate(F)]))
def rope(P,N,d,pitch=None,strands=3,closed=False,sides=9,step=None,wide=None):
    """cordone ritorto spesso d: ogni capo gira attorno al percorso"""
    pitch=pitch or d*2.4; l=Line(np.concatenate([P,P[:1]]) if closed else P,np.concatenate([N,N[:1]]) if closed else N,False); k=max(1,round(l.L/pitch)) if closed else l.L/pitch; n=max(8,round(l.L/(step or pitch/14))); s=np.linspace(0,l.L,n+1); s=s[:-1] if closed else s; C,B,_,M=l.at(s); w=np.ones(len(s)) if wide is None else np.interp(s/l.L,np.linspace(0,1,len(wide)),wide); o=[]
    for j in range(strands): a=2*np.pi*(k*s/l.L+j/strands); u=B*np.cos(a)[:,None]+M*np.sin(a)[:,None]; o.append(sweep(C+u*(d*.25*w)[:,None],u,circ(d*.27,sides),closed,w,w))
    return np.concatenate(o)
def plait(P,N,w,pitch,n=4,t=3.2,h=1.6,closed=False,sharp=.9,step=None,lift=0.,flat=.75):
    """treccia piatta larga w: n capi che si passano sopra e sotto; t = larghezza di un capo, h = quanto si alzano agli incroci, sharp = quanto è a spigolo la piega ai lati"""
    l=Line(np.concatenate([P,P[:1]]) if closed else P,np.concatenate([N,N[:1]]) if closed else N,False); k=max(1,round(l.L/pitch)) if closed else l.L/pitch; m=max(8,round(l.L/(step or pitch/16))); s=np.linspace(0,l.L,m+1); s=s[:-1] if closed else s; C,B,_,M=l.at(s); A=(w-t)/2; o=[]
    for j in range(n):
        a=2*np.pi*(k*s/l.L+j/n); x=A*np.arcsin(sharp*np.sin(a))/math.asin(sharp); z=lift+h*(np.sin(2*a) if n==3 else np.cos((n-1)*a)); o.append(sweep(C+B*x[:,None]+M*z[:,None],M,circ(t/2,7)*(1,flat),closed))
    return np.concatenate(o)
def ball(c,r,n=10,sq=(1,1,1),frame_=None):                                  # sfera, o uovo con sq; frame_ = tre assi (di traverso, avanti, fuori)
    a=np.linspace(0,np.pi,n//2+2)[:,None]; b=np.arange(n)[None]*2*np.pi/n; P=np.stack([np.sin(a)*np.cos(b),np.sin(a)*np.sin(b),np.cos(a)*np.ones_like(b)],-1)*np.array(sq)*r; P=P if frame_ is None else P@np.asarray(frame_,float); V=P.reshape(-1,3)+np.asarray(c,float); I=np.arange(P.shape[0]*n).reshape(-1,n); return outward(clean(V[_quads(np.c_[I,I[:,0]])]))
def stud(c,N,r,h,n=14,rim=.22):                                             # borchia tonda: orlo piano e cupola
    N=unit(np.asarray(N,float)); B=unit(np.cross(N,[0,0,1.] if abs(N[2])<.9 else [0,1.,0])); T=np.cross(N,B); q=1-rim; pr=[(1,-2.),(1,h*.22),(.94,h*.34),(q+.03,h*.34),(q,h*.26)]+[(q*math.cos(a),h*.26+h*.74*math.sin(a)) for a in np.linspace(.12,np.pi/2,6)]; a=np.arange(n)*2*np.pi/n
    V=np.array([[np.asarray(c)+(B*math.cos(x)+T*math.sin(x))*r*k+N*z for x in a] for k,z in pr]); I=np.arange(len(pr)*n).reshape(-1,n); I=np.c_[I,I[:,0]]; V=np.concatenate([V.reshape(-1,3),[np.asarray(c)-N*2]]); z=len(V)-1; return outward(clean(V[np.concatenate([_quads(I),[(z,(j+1)%n,j) for j in range(n)]])]))
# ---- nodi: una linea chiusa che si incrocia passa sopra e sotto a turno
def weave(C,closed=True):
    """linee 2D fitte che si incrociano, anche con sé stesse: quota (-1 sotto … 1 sopra) in ogni punto; lungo ogni linea gli incroci si alternano"""
    C=[np.asarray(P,float) for P in C]; e=[len(P)-(0 if closed else 1) for P in C]; X=[]                                                      # X = (linea, dove, linea, dove)
    for i,P in enumerate(C):
        r=np.roll(P,-1,0)-P
        for k in range(i,len(C)):
            Q=C[k]; q=np.roll(Q,-1,0)-Q
            for a in range(e[i]):
                w=Q[:e[k]]-P[a]; n=q[:e[k]]; den=r[a,0]*n[:,1]-r[a,1]*n[:,0]
                with np.errstate(divide="ignore",invalid="ignore"): t=(w[:,0]*n[:,1]-w[:,1]*n[:,0])/den; u=(w[:,0]*r[a,1]-w[:,1]*r[a,0])/den
                for b in np.nonzero((t>=0)&(t<1)&(u>=0)&(u<1)&(np.abs(den)>1e-12))[0]:
                    if k>i or (b-a>1 and not (closed and a==0 and b==e[i]-1)): X.append((i,a+t[b],k,b+u[b]))
    pas=[sorted([(x[1],j,0) for j,x in enumerate(X) if x[0]==i]+[(x[3],j,1) for j,x in enumerate(X) if x[2]==i]) for i in range(len(C))]; sg=[{(j,h):1 if n%2==0 else -1 for n,(_,j,h) in enumerate(q)} for q in pas]; ok={0}
    while len(ok)<len(C):                                                    # ogni linea si gira perché agli incroci con le altre stia dalla parte opposta
        new=[(x[0],x[2],j) for j,x in enumerate(X) if (x[0] in ok)!=(x[2] in ok)]
        if not new: ok.add(next(i for i in range(len(C)) if i not in ok)); continue
        a,b,j=new[0]; 
        if a in ok:
            if sg[a][(j,0)]==sg[b][(j,1)]: sg[b]={k:-v for k,v in sg[b].items()}
            ok.add(b)
        else:
            if sg[a][(j,0)]==sg[b][(j,1)]: sg[a]={k:-v for k,v in sg[a].items()}
            ok.add(a)
    Z=[]
    for P,q,g in zip(C,pas,sg):
        n=len(P); o=np.array([a for a,_,_ in q]); s=np.array([g[(j,h)] for _,j,h in q],float)
        if len(o)<2: Z.append(np.zeros(n)); continue
        x=np.r_[o[-1]-n,o,o[0]+n] if closed else np.r_[-1,o,n]; y=np.r_[s[-1],s,s[0]] if closed else np.r_[0,s,0]; k=np.arange(n); j=np.clip(np.searchsorted(x,k,"right")-1,0,len(x)-2); u=(k-x[j])/(x[j+1]-x[j]).clip(1e-6); Z.append(y[j]+(y[j+1]-y[j])*(.5-.5*np.cos(np.pi*u)))
    return Z
def knot(a,b,n=3,m=4,ph=.25,step=1.2,oval=0.):
    """nodo a rete largo 2a e alto 2b (curva di Lissajous n:m); oval = quanto gli angoli rientrano in un ovale"""
    t=np.linspace(0,2*np.pi,2400,endpoint=False); x,y=np.sin(n*t),np.sin(m*t+ph*np.pi); k=1-oval*(1-np.sqrt(1-np.minimum(x*x,y*y)*.5)); return even(np.stack([a*x*k,b*y*k],1),step,True)
def lace(C,surf,r=1.8,h=1.2,dz=.9,closed=True,sides=6):
    """linee 2D intrecciate (weave) stese come fili tondi su surf(x, y, alto) -> punti e normali"""
    o=[]
    for L,z in zip(C,weave(C,closed)): L=np.asarray(L,float); X,N=surf(L[:,0],L[:,1],h+dz*z); o.append(sweep(X,N,circ(r,sides),closed))
    return np.concatenate(o)
def chain(n,pitch,r,wave=1.15,step=1.6,ends=True):
    """catena di anelli attraversata da un filo ondulato (nodo vichingo di Borre), lunga n anelli, centrata; ends = il filo si richiude ai capi"""
    t=np.linspace(0,2*np.pi,900,endpoint=False); x0=-(n-1)*pitch/2; o=[even(np.stack([x0+i*pitch+r*np.cos(t),r*np.sin(t)],1),step,True) for i in range(n)]; a=-x0+pitch*.92; u=np.cos(t); o.append(even(np.stack([a*u,r*wave*np.sin((n+1)*np.arccos(u)*np.sign(np.sin(t)))*np.sqrt(np.maximum(.04,1-np.abs(u)**(n*1.6)))],1),step,True)); return o
def tile(O,prof,c=None):
    """piastrina disegnata di fronte: sagoma O (n, 2), prof = [(quota di raggio, altezza)] dal centro al bordo -> mesh (x, y, alto) chiusa sotto a -3"""
    O=np.asarray(O,float); c=O.mean(0) if c is None else np.asarray(c,float); V=[np.r_[c+(p-c)*r,h] for r,h in prof for p in O]+[np.r_[p,-3.] for p in O]+[np.r_[c,-3.]]; m=len(O); n=len(prof)+1; I=np.arange(n*m).reshape(n,m); I=np.c_[I,I[:,0]]; z=n*m; return outward(clean(np.array(V)[np.concatenate([_quads(I),[(z,(n-1)*m+j,(n-1)*m+(j+1)%m) for j in range(m)]])]))
rect=lambda w,h,r=0,n=1:soft([(-w/2,-h/2),(w/2,-h/2),(w/2,h/2),(-w/2,h/2)],r,3) if r else np.array([(-w/2,-h/2),(w/2,-h/2),(w/2,h/2),(-w/2,h/2)],float)
# ---- bassorilievo: griglia vista di fronte; ogni forma sale sopra quelle già disegnate, con un solco scuro attorno
class Relief:
    def __init__(s,x0,x1,y0,y1,step=.8): s.x,s.y=np.arange(x0,x1+step/2,step),np.arange(y0,y1+step/2,step); s.X,s.Y=np.meshgrid(s.x,s.y); s.H=np.zeros_like(s.X); s.M=np.zeros(s.X.shape,bool); s.step=step
    def win(s,L,far):                                                        # riquadro della griglia attorno a una linea
        L=np.asarray(L,float); (x0,y0),(x1,y1)=L.min(0)-far,L.max(0)+far; return np.s_[np.searchsorted(s.y,y0):np.searchsorted(s.y,y1),np.searchsorted(s.x,x0):np.searchsorted(s.x,x1)]
    def dist(s,L,closed=False,far=16,w=None):                                # distanza da una linea spezzata, nel riquadro
        L=np.asarray(L,float); w=s.win(L,far) if w is None else w; x,y=s.X[w],s.Y[w]; o=np.full(x.shape,1e9)
        for a,b in zip(L if closed else L[:-1],np.roll(L,-1,0) if closed else L[1:]): v=b-a; t=(((x-a[0])*v[0]+(y-a[1])*v[1])/max(1e-9,v@v)).clip(0,1); o=np.minimum(o,np.hypot(x-a[0]-t*v[0],y-a[1]-t*v[1]))
        return o
    def inside(s,L,w=np.s_[:,:]):
        L=np.asarray(L,float); x,y=s.X[w],s.Y[w]; o=np.zeros(x.shape,bool)
        for a,b in zip(L,np.roll(L,-1,0)):
            if a[1]!=b[1]: o^=((a[1]>y)!=(b[1]>y))&(x<(b[0]-a[0])*(y-a[1])/(b[1]-a[1])+a[0])
        return o
    def shape(s,L,h,r=4.,up=1.,moat=1.5,deep=1.6,flat=.25):
        """sagoma piena alta h, spigolo tondo largo r; copre quello che c'è già di almeno up, e attorno lascia un solco largo moat"""
        w=s.win(L,moat+2); i=s.inside(L,w); d=s.dist(L,True,w=w); H,M=s.H[w],s.M[w]; u=(d/r).clip(0,1); p=flat+(1-flat)*np.sqrt(1-(1-u)**2); b=i&M; k=max(h,(np.percentile(H[b],80)+up) if b.any() else 0); out=~i&(d<moat)&M; H[out]=np.maximum(.4,H[out]-deep*(1-(d[out]/moat)**2)); H[i]=np.maximum(k*p[i],np.where(M[i],np.minimum(H[i]*.5,k*.5),0)); M|=i; return s
    def line(s,L,r,by,closed=False,only=None):                               # solco (by<0) o filo rialzato, largo r per parte
        w=s.win(L,r+1); d=s.dist(L,closed,w=w); m=(d<r)&s.M[w]; m=m if only is None else m&s.inside(only,w); s.H[w][m]+=by*(1-(d[m]/r)**2)**1.5; return s
    def cord(s,C,r,h=1.2,dz=.8,closed=True,floor=-1.2,mask=None):            # nodo in rilievo: le linee C passano sopra e sotto; il fondo tra i fili scende di floor
        C=[np.asarray(L,float) for L in C]; m=s.M if mask is None else s.M&mask; base=s.H.copy(); s.H[m]+=floor; o=np.full(s.H.shape,-1e9)
        for L,z in zip(C,weave(C,closed)):                                  # ogni tratto per conto suo: agli incroci vince il più alto
            for i in range(len(L)-(0 if closed else 1)):
                a,b=L[i],L[(i+1)%len(L)]; w=s.win([a,b],r); X,Y=s.X[w],s.Y[w]; v=b-a; t=(((X-a[0])*v[0]+(Y-a[1])*v[1])/max(1e-9,v@v)).clip(0,1); q=np.hypot(X-a[0]-t*v[0],Y-a[1]-t*v[1]); zz=z[i]+(z[(i+1)%len(L)]-z[i])*t; o[w]=np.maximum(o[w],np.where(q<r,h+dz*zz+r*.55*(np.sqrt(np.maximum(0,1-(q/r)**2))-1),-1e9))
        k=m&(o>-1e8); s.H[k]=np.maximum(s.H[k],base[k]+o[k]); return s
    def bands(s,C,Z=None,h=1.6,dz=1.3,full=.36,moat=1.7,low=.45):            # nastri larghi che si intrecciano: corpi, code, tralci
        """C = linee (n, 3): x, y, mezza larghezza. Agli incroci passa chi ha la quota Z più alta (di suo weave) e accanto gli resta un solco; full = quanto è tondo il corpo. Torna per ogni casella: di chi è (-1 nessuno), mm dall'inizio, di traverso -1..1 (sinistra positiva), mezza larghezza. full può essere uno per linea; chi passa sotto si abbassa"""
        C=[np.asarray(L,float) for L in C]; Z=weave([L[:,:2] for L in C],False) if Z is None else Z; sh=s.H.shape; own=np.full(sh,-1); top=np.full(sh,-9.); S,D,W,U=np.zeros(sh),np.zeros(sh),np.ones(sh),np.zeros(sh); A=[]; full=np.broadcast_to(full,len(C))
        for j,(L,z) in enumerate(zip(C,Z)):
            l=np.r_[0,np.cumsum(np.hypot(*np.diff(L[:,:2],axis=0).T))]; q=np.full((5,)+sh,1e3,np.float32)                                       # distanza, mm, di traverso, mezza larghezza, quota
            for i in range(len(L)-1):
                a,b=L[i],L[i+1]; w=s.win([a[:2],b[:2]],max(a[2],b[2])+moat+1); x,y=s.X[w]-a[0],s.Y[w]-a[1]; v=(b-a)[:2]; t=((x*v[0]+y*v[1])/max(1e-9,v@v)).clip(0,1); dx,dy=x-t*v[0],y-t*v[1]; d=np.hypot(dx,dy); m=d<q[(0,)+w]
                for n,f in enumerate((d,l[i]+(l[i+1]-l[i])*t,np.sign(v[0]*dy-v[1]*dx)*d,a[2]+(b[2]-a[2])*t,z[i]+(z[i+1]-z[i])*t)): q[(n,)+w]=np.where(m,f,q[(n,)+w])
            A.append(q); m=(q[0]<q[3])&(q[4]>top); own[m]=j; U[m]=full[j]; top[m],S[m],D[m],W[m]=q[4][m],q[1][m],(q[2]/q[3])[m],q[3][m]
        m=own>=0; t=top.clip(-1,1); k=h+dz*t+U*W*(1+.6*np.minimum(t,0))*np.sqrt(np.maximum(0,1-D*D)); s.H[m]=np.maximum(low,k[m]); s.M|=m
        for j,q in enumerate(A): o=m&(own!=j)&(q[0]<999)&(q[0]>=q[3])&(q[0]<q[3]+moat)&(q[4]>top+.12); s.H[o]=np.minimum(s.H[o],low)
        return own,S,D,W
    def ease(s,mm=.9,g0=1.2):
        """ammorbidisce solo i gradini ripidi (oltre g0) e gli orli: agli incroci e sui riccioli la griglia lascerebbe una sega"""
        k=np.exp(-.5*(np.arange(-6,7)*s.step/mm)**2); k/=k.sum(); f=lambda A:np.apply_along_axis(np.convolve,0,np.apply_along_axis(np.convolve,1,A,k,"same"),k,"same"); M=s.M*1.; w=f(((np.hypot(*np.gradient(s.H*M,s.step))-g0)/g0).clip(0,1)); w=(w*2).clip(0,1); s.H=np.where(s.M,s.H*(1-w)+f(s.H*M)/f(M).clip(1e-6)*w,s.H); return s
    def pool(s,n=2):
        """la stessa figura su una griglia n volte più larga, con le altezze mediate: disegnare fitto e poi stringere toglie le scalette"""
        r,c=(q//n*n for q in s.X.shape); f=lambda A:A[:r,:c].reshape(r//n,n,c//n,n).mean((1,3)); o=object.__new__(Relief); o.step=s.step*n; o.X,o.Y=f(s.X),f(s.Y); o.x,o.y=o.X[0],o.Y[:,0]; o.A=f(s.M*1.); o.H=f(s.H*s.M)/o.A.clip(1e-6); o.M=o.A>=.5; return o
    def mesh(s,surf,sink=1.2,lo=.3):
        """surf(x, y) -> punti e normali; solo dove c'è disegno, chiuso sotto a sink mm nella lastra"""
        c=s.M[:-1,:-1]&s.M[1:,:-1]&s.M[:-1,1:]&s.M[1:,1:]; a=np.zeros((c.shape[0]+2,c.shape[1]+2),bool); a[1:-1,1:-1]=c                  # via le caselle che si toccano solo di spigolo: lascerebbero spigoli con quattro facce
        while True:
            q=a[1:-1,1:-1]; e=(q&a[2:,2:]&~a[1:-1,2:]&~a[2:,1:-1])|(q&a[2:,:-2]&~a[1:-1,:-2]&~a[2:,1:-1])
            if not e.any(): break
            q[e]=False
        c=a[1:-1,1:-1]; u=np.zeros_like(s.M)
        for i in (0,1):
            for j in (0,1): u[i:u.shape[0]-1+i,j:u.shape[1]-1+j]|=c
        X,Y=s.X.copy(),s.Y.copy()
        if hasattr(s,"A"):                                                   # il contorno va sul bordo vero della figura, non sulla casella più vicina
            b=lambda A:(np.roll(A,1,0)+2*A+np.roll(A,-1,0))/4; F=b(b(s.A).T).T; g=np.stack(np.gradient(F),-1); l=np.linalg.norm(g,axis=-1).clip(1e-6); d=np.clip((F-.5)/l,-.9,.9)/l*s.step; k=np.zeros_like(s.M,int); [np.add.at(k,(np.nonzero(c)[0]+i,np.nonzero(c)[1]+j),1) for i in (0,1) for j in (0,1)]; e=u&(k<4); X[e]-=(g[...,1]*d)[e]; Y[e]-=(g[...,0]*d)[e]
        P,N=surf(X[u],Y[u]); n=len(P); ix=np.full(u.shape,-1); ix[u]=np.arange(n); V=np.concatenate([P+N*np.maximum(lo,s.H[u])[:,None],P-N*sink]); r,k=np.nonzero(c); a,b,e,d=ix[r,k],ix[r,k+1],ix[r+1,k+1],ix[r+1,k]; top=np.concatenate([np.stack([a,b,e],1),np.stack([a,e,d],1)]); F=[top,top[:,::-1]+n]
        E=np.concatenate([top[:,[0,1]],top[:,[1,2]],top[:,[2,0]]]); key=E[:,0]*n+E[:,1]; rev=E[:,1]*n+E[:,0]; rim=E[~np.isin(key,rev)]; F+=[np.stack([rim[:,1],rim[:,0],rim[:,0]+n],1),np.stack([rim[:,1],rim[:,0]+n,rim[:,1]+n],1)]; return outward(clean(V[np.concatenate(F)]))
