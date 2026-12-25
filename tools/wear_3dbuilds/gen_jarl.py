# Outfit da guerriero, epico (jarl, «dello jarl»): acciaio lucido e oro, due draghi intrecciati sul petto, teste di drago a tutto tondo sulle spalle (drago.py), collare e cintura a placche con granati, tunica avorio.
# gen_jarl.py <project> <body.json>; di solito lo chiama build.sh. Il metallo è scritto come mesh (steel.py, carve.py): esce già fatto, il costruttore fa solo stoffa e cuoio
import os,sys
TOOLS=os.environ.get("TOOLS") or os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,TOOLS); GR=os.path.join(TOOLS,"gen_raven.py"); rsrc=open(GR,encoding="utf-8").read()
exec(compile(rsrc[rsrc.index("import os,sys"):rsrc.index("# ---- TUTTO")],GR,"exec"))      # superfici e aiuti del corvo (dentro ci sono quelli del veterano, dell'esploratore e della base)
from carve import Carve
import drago
# ---- TINTE: acciaio lucido, lame interne e incisioni più scure, oro vecchio caldo; avorio, rosso dei granati, cuoio bruno
STEEL,STEEL2,GOLD,GOLD2,GOLD3="#8b9097","#686d73","#ab8f54","#846c3e","#96793f"
IVORY,RED,GARNET,TOOTH,FAUCI,PUPILLA="#cbc1aa","#5f1a20","#74101d","#d9cfb8","#5a1518","#160808"
BROWN,BROWN2="#4f3125","#3d231c"
MAT.update(Glass=2500)
# ---- I DUE DRAGHI DEL PETTO: bassorilievo disegnato di fronte in mm (centro 0,0), corpi intrecciati come nelle pietre di Urnes
def draghi(step=.45):
    r=st.Relief(-181.8,181.8,-116,130,step); mir=lambda L:[(-q[0],*q[1:]) for q in L]; sm=lambda L:st.even(st.cr(np.array(L,float),10),1.6)
    curl=lambda c,R_,a0,giri,w0,w1,n=13:[(c[0]+R_*(1-.78*q)*math.cos(a0+2*math.pi*giri*q),c[1]+R_*(1-.78*q)*math.sin(a0+2*math.pi*giri*q),w0+(w1-w0)*q) for q in np.linspace(0,1,n)]      # ricciolo in senso antiorario, da fuori a dentro
    B=[(92,97,10.5),(71,102,13.4),(51,89,15.4),(41,65,16.6),(51,37,18.2),(78,9,19.8),(101,-21,20.2),(98,-52,18.4),(71,-71,15.6),(36,-63,12.8),(4,-40,11),(-27,-15,9.4),(-50,14,8.),(-72,37,6.8)]+curl((-95,29),19,math.pi*.47,1.2,5.6,1.6)
    L1=[(54,88,5.2),(27,62,5.2),(0,36,5.2),(-26,8,5.2),(-54,-20,5.2),(-84,-34,4.6)]; L2=[(42,54,5.2),(23,32,5.2),(0,6,5.2),(-25,-22,5.2),(-46,-50,5.2),(-57,-74,5.2)]+curl((-40,-88),18.5,math.pi*.97,1.2,4.6,1.5)
    L3=[(92,-46,6.6),(112,-69,6.6)]+curl((140,-46),28,math.pi*1.4,1.35,6.4,1.8,17); C=[sm(q) for L in (B,L1,L2,L3) for q in (L,mir(L))]; Z=st.weave([q[:,:2] for q in C],False)
    for j,(a,b_) in {2:(1,1),3:(1,1),4:(1,0),5:(1,0),6:(1,0),7:(1,0)}.items():           # i capi che partono da sotto un corpo restano sotto
        n=len(Z[j]); f=np.zeros(n); f[:11]=np.linspace(1,0,11)*a; f[-11:]=np.maximum(f[-11:],np.linspace(0,1,11)*b_); Z[j]=np.where(f>0,np.minimum(Z[j],Z[j]*(1-f)-2.2*np.minimum(1,f*2.2)),Z[j])
    own,S,D,W=r.bands(C,Z,2.2,1.6,[.52]*2+[.72]*6); D=np.where(own%2==1,-D,D); big=(own>=0)&(own<2)
    # corpo: costole sul ventre, doppio contorno, grani sul dorso; nei fili un solco in mezzo
    fade=np.clip((W-4.2)/5,0,1); H=r.H; H[big]-=(.2*W*np.sqrt(np.maximum(0,1-D*D))*np.clip(1-(S-8)/42,0,1))[big]; H[big]+=(fade*(np.where(D>.02,1.3*np.abs(np.cos(np.pi*S/6.4))**.7-.65,0)-2.2*np.exp(-((D+.02)*W/1.3)**2)-1.6*np.exp(-((D+.72)*W/1.15)**2)))[big]
    u=((S/6.8)%1-.5)*6.8; v=(D+.36)*W; H[big]+=(fade*1.9*np.sqrt(np.maximum(0,1-(u*u+v*v)/2.3**2)))[big]; H[own>=2]-=(1.5*np.exp(-(D*W/1.05)**2))[own>=2]
    eyes=[]
    for s_ in (1,-1):
        c,sn=np.cos(np.radians(-9)),np.sin(np.radians(-9)); T=lambda P:(lambda P:np.stack([s_*(102+P[:,0]*c-P[:,1]*sn),92+P[:,0]*sn+P[:,1]*c],1))(np.atleast_2d(np.array(P,float))*1.06); cl=lambda P,n=6:T(st.cr(np.array(P,float),n,True)); op=lambda P,n=6:T(st.cr(np.array(P,float),n))
        def leaf(P,w,h=3.,up=.7,full=.4):                                   # ciocca a foglia per i punti P (già nel disegno), con la costa
            q=st.even(st.cr(np.array(P,float),8),1.2); u=np.linspace(0,1,len(q)); g=w*np.where(u<full,.45+.55*np.sin(u/full*np.pi/2),(1-((u-full)/(1-full)).clip(0)**1.7)); t=st.unit(np.gradient(q,axis=0)); m=np.stack([-t[:,1],t[:,0]],1); r.shape(np.r_[q+m*g[:,None],(q-m*g[:,None])[::-1][1:]],h,3,up,1.3,1.5,.35); r.line(q[1:-3],.9,-.9)
        # criniera: ciocche sul filo del collo, verso la schiena
        q=C[0 if s_>0 else 1]; t=st.unit(np.gradient(q[:,:2],axis=0)); n=np.stack([t[:,1],-t[:,0]],1)*s_
        for i in (62,52,42,32,22,12,3): a=q[i,:2]+n[i]*q[i,2]*.5; leaf([a,a+t[i]*9+n[i]*8,a+t[i]*22+n[i]*(13.5 if i>3 else 11)],4.6,5.6)
        for a,b_,d in (((4,-17),(-1,-28),(8,-38)),((15,-20),(12,-31),(22,-40)),((26,-21),(26,-30),(36,-36))): leaf(T([a,b_,d]),4.,5.)      # barba
        # lingua, mascella, cranio col muso all'insù
        q=st.even(op([(18,-8),(32,-6.5),(47,-6),(60,-1.5),(68,5),(64,9.5),(60,6)],8),1.2); u=np.linspace(0,1,len(q)); g=2.5-1.5*u; t=st.unit(np.gradient(q,axis=0)); m=np.stack([-t[:,1],t[:,0]],1); r.shape(np.r_[q+m*g[:,None],(q-m*g[:,None])[::-1][1:]],3.6,2,.4,1.,1.2)
        r.shape(cl([(12,-8),(23,-11.5),(34,-13.5),(44,-13.5),(51,-9.5),(56,-12.5),(52,-20),(41,-23.5),(27,-24),(12,-21),(0,-16)]),6.6,5,.9,1.6,1.8); r.line(op([(16,-15.5),(30,-18.2),(44,-18),(51,-14.5)]),1.1,-1.1)
        for x,y,L,k in ((50,-10.5,9,1),(42,-13.2,5.5,1),(34.5,-13,5,1),(27.5,-12,4.5,1),(53,2.8,-9.5,1),(45,2,-5.5,1),(37.5,1.2,-5,1),(30.5,-.8,-4.5,1)): r.shape(T([(x-2.4,y),(x+2.4,y),(x+.2,y+L)]),5.2,2,.5,.8,1.)
        r.shape(cl([(-17,9),(-7,18.5),(5,22.5),(16,20),(25,14),(35,12.4),(44,13.8),(52,18),(58.5,16.5),(61,9.5),(57.5,3.2),(48,2),(38,1),(28,-2),(20,-6.5),(12,-13),(0,-16.5),(-12,-13),(-18.5,-2)]),9.2,8,1.2,1.8,2.)
        r.line(op([(58,7.4),(48,6),(38,5),(28,2),(20,-2.5)]),1.1,-1.3)                                                                              # labbro
        for a in ([(41,7),(39,10),(40,12.6)],[(35.5,6),(33.5,9),(34.5,12)],[(30,4),(28,7.5),(29,11)]): r.line(op(a,4),.9,-1.)
        k=np.linspace(0,1,34); w=2*np.pi*(1.45*k+.1); r.line(T(np.c_[53+(6.2-5*k)*np.cos(w),11+(5.4-4.4*k)*np.sin(w)]),1.05,-1.7)                   # narice a ricciolo
        w=-2*np.pi*(1.6*k+.32); r.line(T(np.c_[-1+(9.2-7.4*k)*np.cos(w),-5+(8.6-7*k)*np.sin(w)]),1.15,-1.6)                                         # ricciolo della guancia
        E=cl([(4,9),(9.5,14.6),(16.5,14.4),(23,8.6),(16.5,5.2),(9,5)]); r.shape(E,9.6,2.4,.5,1.7,1.9); r.line(E,1.1,1.,True); eyes.append(T([(13.2,9.7)])[0])
        q=op([(29,14.5),(21,19),(10,21.5),(-1,18.5),(-9,11),(-9,4),(-4,3),(-3.5,7)],8); r.line(q,2.1,2.3)                                           # sopracciglio che gira dietro l'occhio
        leaf(T([(-8,13),(-20,24),(-36,27)]),5.4,8.6,1.2); leaf(T([(-14,4),(-27,12),(-42,11)]),5.,7.6,1.)                                             # orecchio e ciocca
    return r.ease(),np.array(eyes)
# ---- PANNELLI CON LA CORNICE, GIRALI, NODI, GRANATI: disegnati in piano (x a destra, y in alto, mm) e posati con on(x, y, alto) -> punti e normali
f1=lambda g:g if callable(g) else (lambda q,g=float(g):np.full(np.shape(q),g))
def pannello(on,xl,xr,lo,hi,prof,nx=13,ny=14,th=3.2):
    """lastra; xl, xr(t) = lati da sotto (0) a sopra (1); lo, hi(x) = orlo di sotto e di sopra; prof = [(mm dal bordo, altezza)…], l'ultima vale per tutto il campo"""
    xl,xr,lo,hi=map(f1,(xl,xr,lo,hi)); E,H=np.array(prof,float).T; m=len(E); T=np.r_[np.zeros(m),np.linspace(0,1,ny+2)[1:-1],np.ones(m)]; A,B=xl(T),xr(T); X=np.c_[A[:,None]+E,(A+E[-1])[:,None]+(B-A-2*E[-1])[:,None]*np.linspace(0,1,nx+2)[1:-1],B[:,None]-E[::-1]]
    s=lambda f_:np.sqrt(1+np.maximum(np.abs(f_(X+1)-f_(X)),np.abs(f_(X)-f_(X-1)))**2); L,U,sl,su=lo(X),hi(X),s(lo),s(hi); r=len(T); a,b=L+E[-1]*sl,U-E[-1]*su; Y=np.stack([L[i]+E[i]*sl[i] if i<m else U[i]-E[r-1-i]*su[i] if i>=r-m else a[i]+(b[i]-a[i])*(i-m+1)/(ny+1) for i in range(r)])
    I,J=np.indices(X.shape); k=np.minimum(np.minimum(np.minimum(I,r-1-I),np.minimum(J,X.shape[1]-1-J)),m-1); return st.plate(*on(X,Y,H[k]),th)
def giro(xl,xr,lo,hi,b=0.,step=5.,vx=(0.,)):                                 # contorno chiuso del pannello, b mm più in dentro; vx = dove l'orlo fa la punta
    xl,xr,lo,hi=map(f1,(xl,xr,lo,hi)); v=lambda f_,q:float(f_(np.array(float(q)))); lin=lambda p,q:np.linspace(p,q,max(2,int(round(abs(q-p)/step))+1)); s=lambda f_,x:np.sqrt(1+np.maximum(np.abs(f_(x+1)-f_(x)),np.abs(f_(x)-f_(x-1)))**2)
    a0,b0,a1,b1=v(xl,0)+b,v(xr,0)-b,v(xl,1)+b,v(xr,1)-b; x=np.unique(np.r_[lin(a0,b0),[q for q in vx if a0<q<b0]]); B=np.c_[x,lo(x)+b*s(lo,x)]; x=np.unique(np.r_[lin(a1,b1),[q for q in vx if a1<q<b1]])[::-1]; T=np.c_[x,hi(x)-b*s(hi,x)]
    side=lambda p,q,f_,b,u:(lambda t:np.c_[f_(t if u else 1-t)-b,p[1]+(q[1]-p[1])*t])(np.linspace(0,1,max(3,int(abs(q[1]-p[1])/step)))[1:-1]); return np.concatenate([B,side(B[-1],T[0],xr,b,True),T,side(T[-1],B[0],xl,-b,False)])
def bordo_(on,O,prof,k=0.,closed=True): X,N=on(O[:,0],O[:,1],k); return st.sweep(X,N,prof,closed)
def girali(n,R_,s0=1,turns=1.6,fine=.15,m=34):                                # n volute una sull'altra lungo y, che partono una dall'altra; [(x, y, spessore 0..1)…]
    o=[]
    for i in range(n):
        s=s0*(-1)**i; q=np.linspace(0,1,m); r=R_*(1-(1-fine)*((q-.3)/.7).clip(0)**.85); a=-np.pi/2+s*q*turns*2*np.pi; o.append(np.c_[r*np.cos(a),(2*i+1)*R_+r*np.sin(a),1-.5*q])
        for d in (-s,s): y=(2*i+(2 if d<0 else 0)*1.)*R_ if n>1 else (0 if d>0 else 2*R_); o.append(np.c_[-d*s*0+d*R_*np.array([.12,.55,.98]),y+(R_*np.array([0,.06,.34]))*(1 if d*s<0 else 1),[.8,1.1,.15]])
    return o
def stendi(on,L,r=1.7,h=2.2,k=0.):                                          # tralci stesi: filo tondo che si assottiglia
    o=[]
    for q in L: q=np.asarray(q,float); q=st.cr(q,5) if len(q)<8 else q; X,N=on(q[:,0],q[:,1],k); o.append(st.sweep(X,N,st.bead(2*r,h,1.2),False,q[:,2],.45+.55*q[:,2].clip(0,1)))
    return np.concatenate(o)
TT=np.linspace(0,2*np.pi,900,endpoint=False); anello=lambda r,c=(0,0),step=1.6:st.even(np.stack([c[0]+r*np.cos(TT),c[1]+r*np.sin(TT)],1),step,True)
def nodo4(s,q=.72,rot=45,step=1.6):                                          # quattro occhielli attorno a un quadrato: il nodo di San Giovanni delle pietre di Gotland
    a=s/(1+q); b=a*q; c,d=np.cos(np.radians(rot)),np.sin(np.radians(rot)); x,y=a*np.cos(TT)+b*np.cos(3*TT),a*np.sin(TT)-b*np.sin(3*TT); return st.even(np.stack([x*c-y*d,x*d+y*c],1),step,True)
def granato(o,g,P,N,r,w,pair=True,grani=0,alto=None):                        # pietra a cabochon nel suo castone, coi grani attorno; nelle pietre piccole il castone si assottiglia e la pietra si alza
    alto=alto or float(np.interp(r,[4,8],[.86,.62])); W1,H1=min(4.4,1.5+.42*r),min(4.2,.7+r*alto*.72); r1=r-1+W1/2; r2=r-1+W1+2.
    N=st.unit(np.asarray(N,float)); T=st.unit(np.cross((0,0,1.) if abs(N[2])<.9 else (0,1.,0),N)); B=np.cross(N,T); a=np.arange(0,360,15.)*np.pi/180; c=lambda q,a:np.asarray(P)+(T*np.cos(a)[:,None]+B*np.sin(a)[:,None])*q
    o.add(st.sweep(c(r1,a),np.tile(N,(24,1)),st.bead(W1,H1,H1*.62),True),w,pair); g.add(st.ball(P,r,18,(1,1,alto),np.stack([T,B,N])),w,pair)
    if grani: n=int(2*np.pi*r2/4.6); [o.add(st.ball(q+N*.8,1.9,7),w,pair) for q in c(r2,np.arange(n)*2*np.pi/n)]
def losanga(o,g,on,x,y,a,b,w,pair=True,k=0.,h=7.):                           # granato a losanga sfaccettato
    q=np.array([(a,0),(0,b),(-a,0),(0,-b)],float); X,N=on(np.array(float(x)),np.array(float(y)),k); g.add(put3(st.tile(q,[(0,h),(.5,h),(1,h*.3)]),X,N),w,pair); O=np.concatenate([st.even(np.array([p,e]),3.)[:-1] for p,e in zip(q,np.roll(q,-1,0))])*(1+2/min(a,b)); P_,N_=on(x+O[:,0],y+O[:,1],k); o.add(st.sweep(P_,N_,st.bead(4.4,h*.62,2.4),True),w,pair)
CORN=st.frame(14,6.8,3.4,3.2)                                                # cornice d'oro delle lastre d'acciaio
def tieni(nome,a,b,fare,piu=""):                                            # risultato lento tenuto da parte finché non cambia il codice fra i segni a e b
    t=open(os.path.join(TOOLS,"gen_jarl.py"),encoding="utf-8").read(); f_=os.path.join(R,"..","%s_%s.npz"%(nome,hashlib.md5((t[t.index(a):t.index(b)]+piu).encode()).hexdigest()[:8]))
    if os.path.exists(f_): return dict(np.load(f_))
    o=fare(); np.savez_compressed(f_,**o); return o
# ---- PER IL GIOCO: come nel corvo, i pezzi piccoli e le lastre escono anche già in pochi triangoli (low.json); qui le facce guardano sempre dove dice N
def bassa(fn,V,F,U,N,w=None,pair=True,set=0,**k):
    V,F,N=np.asarray(V,float),np.asarray(F),np.asarray(N,float); m=(np.cross(V[F[:,1]]-V[F[:,0]],V[F[:,2]]-V[F[:,0]])*N[F].sum(1)).sum(1)<0; lowmesh(fn,V,np.where(m[:,None],F[:,::-1],F),U,w,pair,set,**k)
def bassa_griglia(fn,X,N,U,w=None,pair=True,set=0,**k): bassa(fn,X.reshape(-1,3),st._quads(np.arange(X.shape[0]*X.shape[1]).reshape(X.shape[:2])),np.asarray(U,float).reshape(-1,2),N.reshape(-1,3),w,pair,set,**k)
def corte(X):                                                               # triangoli di una griglia, ogni quadrato tagliato lungo la diagonale più corta: dove le colonne vanno di sbieco l'altra lo piega in dentro
    P=X.reshape(-1,3); I=st._quads(np.arange(len(P)).reshape(X.shape[:2])); n=len(I)//2; p=np.c_[I[:n],I[n:,2]]; l=lambda a,b:np.linalg.norm(P[p[:,a]]-P[p[:,b]],axis=1); k=(l(1,3)<l(0,2))[:,None]
    return np.concatenate([np.where(k,p[:,[1,2,3]],p[:,[0,1,2]]),np.where(k,p[:,[1,3,0]],p[:,[0,2,3]])])
steso=lambda X:(lambda l:np.stack([np.tile(l(X,1).mean(0),(X.shape[0],1)),np.tile(l(X,0).mean(1)[:,None],(1,X.shape[1]))],-1))(lambda A,i:np.cumsum(np.linalg.norm(np.diff(A,axis=i,prepend=np.take(A,[0],i)),axis=-1),i))      # griglia aperta in piano per lunghezze
def ventaglio(X):                                                            # griglia (righe dall'alto, colonne attorno al collo) aperta a ventaglio: in cima il giro è più corto che in fondo
    l=np.linalg.norm(np.diff(X,axis=1),axis=-1); h=np.r_[0,np.cumsum(np.linalg.norm(np.diff(X,axis=0),axis=-1).mean(1))]; t=max(.2,(l[-1].sum()-l[0].sum())/h[-1]); r=l[0].sum()/t+h[:,None]; a=np.r_[0,np.cumsum(l.mean(0))]/l.mean(0).sum()*t-t/2; return np.stack([r*np.sin(a),-r*np.cos(a)],-1)
def steso_bene(V,F,U,giri=200):                                              # maglia aperta in piano tenendo misure e angoli il più possibile, a partire da una stesura qualsiasi (ARAP: ogni triangolo gira, poi si riuniscono)
    F,U=np.asarray(F),np.asarray(U,float).copy(); a,b,c=np.asarray(V,float)[F].transpose(1,0,2); kr=lambda p,q:p[...,0]*q[...,1]-p[...,1]*q[...,0]; x=st.unit(b-a); T=np.stack([np.zeros((len(F),2)),np.c_[np.linalg.norm(b-a,axis=1),np.zeros(len(F))],np.c_[((c-a)*x).sum(1),np.linalg.norm(np.cross(x,c-a),axis=1)*np.sign(kr(U[F[:,1]]-U[F[:,0]],U[F[:,2]]-U[F[:,0]]).sum())]],1)
    L=np.zeros((len(U),)*2); E=[]
    for k in range(3):
        i,j=(k+1)%3,(k+2)%3; p,q=T[:,i]-T[:,k],T[:,j]-T[:,k]; w=((p*q).sum(1)/np.abs(kr(p,q)).clip(1e-6)).clip(.02,50)/2; E.append((i,j,w))
        for r,s,v in ((i,i,w),(j,j,w),(i,j,-w),(j,i,-w)): np.add.at(L,(F[:,r],F[:,s]),v)
    M=np.linalg.pinv(L)
    for _ in range(giri):
        A=sum(w[:,None,None]*(U[F[:,i]]-U[F[:,j]])[:,:,None]*(T[:,i]-T[:,j])[:,None,:] for i,j,w in E); u,_,v=np.linalg.svd(A); u[:,:,1]*=np.sign(np.linalg.det(u@v))[:,None]; R=u@v; S=np.zeros_like(U)
        for i,j,w in E: d=w[:,None]*(R@(T[:,i]-T[:,j])[:,:,None])[:,:,0]; np.add.at(S,F[:,i],d); np.add.at(S,F[:,j],-d)
        U=M@S
    return U
def bassa_specchio(fn,X,N,U,w,set=0):                                        # mezza griglia con la prima e l'ultima colonna in mezzo: l'altra metà è lo specchio, saldata, e usa la stessa texture
    r,c=X.shape[:2]; X=X.copy(); X[:,[0,-1],0]=0; I=np.arange(r*c).reshape(r,c); J=I+r*c; J[:,[0,-1]]=I[:,[0,-1]]; q=st._quads(I); F=np.r_[q,J.reshape(-1)[q]]; m=lambda A:np.r_[A.reshape(-1,3),(A*(-1,1,1)).reshape(-1,3)]; u=np.asarray(U,float).reshape(-1,2); k,F=np.unique(F,return_inverse=True); bassa(fn,m(X)[k],F.reshape(-1,3),np.r_[u,u][k],m(N)[k],w,False,set)
# ---- CORAZZA d'acciaio lucido: petto appena modellato con lo spigolo in mezzo, giro delle maniche in cuoio bruno, cerchio d'oro in vita
def chest(x,z): return 6.5*np.exp(-((np.abs(x)-84)/66)**2-((z-1394)/50)**2)+2.8*np.exp(-(np.abs(x)/9)**1.3)*S01(z,1120,1180)*(1-S01(z,1430,1480))
FB=st.Form([CT,PT],30)
def dorso(z,deg,k=0):                                                        # la schiena: in basso il tronco, sopra le scapole il tronco fuso con la spalla
    z,deg=np.broadcast_arrays(np.asarray(z,float),np.asarray(deg,float)); P,N=CT.at(z,deg); s=S01(z,1322,1352)[...,None]; m=np.where(P[...,:1]<0,-1.,1.)*(1,0,0)+(0,1,1); Q,M=FB.hit(np.stack([np.abs(P[...,0]),0*z-40,z],-1),np.array([0,1.,0])); Q,M=Q*m,M*m; P,N=P*(1-s)+Q*s,st.unit(N*(1-s)+M*s); return P+N*np.asarray(k,float)[...,None],N
def corazza():
    zs=np.unique(np.r_[np.arange(1090,1272,6.),np.arange(1272,1300,2.5),np.arange(1300,1512,5.),1512]); u=np.linspace(-1,1,91); lim=lambda A:np.where(zs<1272,91.5,np.interp(zs,A[::-1,1],A[::-1,0])); p=Mesh("cuirass","Corazza lucida","Steel",STEEL)
    X,N=cuirass(zs[:,None],u[None]*lim(ARMF)[:,None]); p.add(st.plate(X,st.normals(X,N),3.),BODYZ,False); d=180+u[None]*np.minimum(lim(ARMB),88.5)[:,None]; X,N=dorso(zs[:,None],d,-3.+2.2*np.exp(-(((d-180)/2.2)**2))*S01(zs,1100,1160)[:,None]); p.add(st.plate(X,st.normals(X,N),3.),BODYZ,False); p.done()
    r=Mesh("cuirass_piping","Cuoio del giro maniche","Leather",BROWN); a=st.even(np.r_[ARMF*(2.6,1),(ARMB[::-1]*(-1,1)+(180,0))[1:]*(2.6,1)],3.)/(2.6,1); a=a[(a[:,1]<1506)]; f_=a[:,0]<=90; c=cuirass(a[:,1],np.minimum(a[:,0],90)); d=dorso(a[:,1],a[:,0],-2.); r.add(st.sweep(np.where(f_[:,None],c[0],d[0]),np.where(f_[:,None],c[1],d[1]),st.bead(16,6.5,3)),BODYZ); r.done()
    g=Mesh("cuirass_gold","Cerchio, filo e borchie d'oro della corazza","Brass",GOLD); b=st.even(np.r_[(ARMF-(5.2,3))*(3.6,1),((ARMB[::-1]-(5.2,3))*(-1,1)+(180,0))[1:]*(3.6,1)],3.)/(3.6,1); b=b[b[:,1]<1511]; f_=b[:,0]<=88; c=cuirass(b[:,1],np.minimum(b[:,0],88),.6); d=dorso(b[:,1],np.maximum(b[:,0],90),-2.4); g.add(st.sweep(np.where(f_[:,None],c[0],d[0]),np.where(f_[:,None],c[1],d[1]),st.bead(4.6,2.6,2.4)),BODYZ); a=np.arange(0,360,3.); f_=np.cos(np.radians(a))>0; X,N=np.where(f_[:,None],cuirass(1163+0*a,np.where(f_,a,0))[0],CT.at(1163+0*a,a,-1.)[0]),CT.at(1163+0*a,a)[1]; g.add(st.sweep(X,N,st.frame(15,7,3.4,4),True),BODYZ,False)
    for d,z in ((180-44,1424),(180-41,1318),(180-66,1262)): X,N=dorso(float(z),float(d),-2.5); g.add(st.stud(X,N,7.5,6,14),BODYZ)
    for d,z in ((36,1448),(58,1330),(66,1268)): X,N=cuirass(float(z),float(d)); g.add(st.stud(X,N,6.5,5.5,14),BODYZ)
    g.done()
def bassa_stemma(q,surf,gx=33.,gy=29.,K=.95):                                # lastra bassa sotto i due draghi: la figura allargata di qualche mm e senza buchi, su una maglia larga e simmetrica; l'orlo scende sulla corazza
    k=np.exp(-.5*(np.arange(-14,15)*q.step/5.)**2); k/=k.sum(); F=np.apply_along_axis(np.convolve,0,np.apply_along_axis(np.convolve,1,q.A.astype(float),k,"same"),k,"same")-.24; o=np.zeros(F.shape,bool); o[[0,-1]]=o[:,[0,-1]]=True
    while True:
        n=o.copy(); n[1:]|=o[:-1]; n[:-1]|=o[1:]; n[:,1:]|=o[:,:-1]; n[:,:-1]|=o[:,1:]; n&=(F<0)|o
        if (n==o).all(): break
        o=n
    F[(F<0)&~o]=.3; x0,y0=q.X[0,0],q.Y[0,0]; f=lambda p:(lambda i,j:F[min(max(int(round(i)),0),F.shape[0]-1),min(max(int(round(j)),0),F.shape[1]-1)])((p[1]-y0)/q.step,(abs(p[0])-x0)/q.step); V,H,ix,T=[],[],{},[]
    def v(p,h):
        c=(round(p[0],1),round(p[1],1))
        if c not in ix: ix[c]=len(V); V.append(p); H.append(h)
        return ix[c]
    def orlo_(a,b):                                                          # dove il contorno taglia il lato fra a (dentro) e b (fuori)
        for _ in range(12): m=((a[0]+b[0])/2,(a[1]+b[1])/2); a,b=(m,b) if f(m)>0 else (a,m)
        return a
    for i in range(-6,6):
        for j in range(9):
            c=[(gx*(i+a),y0-6+gy*(j+b)) for a,b in ((0,0),(1,0),(1,1),(0,1))]; c=c if i>=0 else [c[1],c[0],c[3],c[2]]; s=[f(p)>0 for p in c]; L=[]
            for a in range(4):
                p,r=c[a],c[(a+1)%4]
                if s[a]: L.append(v(p,4.8))
                if s[a]!=s[(a+1)%4]: L.append(v(orlo_(p,r) if s[a] else orlo_(r,p),1.8))
            L=[a for n,a in enumerate(L) if a!=L[n-1]]
            if len(L)>2: P=np.array([V[a] for a in L]); kr=lambda p,q:p[0]*q[1]-p[1]*q[0]; w=lambda a:min(abs(kr(P[(a+n)%len(L)]-P[a],P[(a+n+1)%len(L)]-P[a]))/max(1e-9,np.linalg.norm(P[(a+n+1)%len(L)]-P[(a+n)%len(L)])**2+np.linalg.norm(P[(a+n)%len(L)]-P[a])**2) for n in range(1,len(L)-1)); a=max(range(len(L)),key=w); T+=[(L[a],L[(a+n)%len(L)],L[(a+n+1)%len(L)]) for n in range(1,len(L)-1)]
    V=np.array(V); T=np.array(T); T=T[np.argsort([V[t][:,0].min()<-1e-6 for t in T],kind="stable")]; X,N=surf(V[:,0],V[:,1]); bassa("cuirass",X+N*np.array(H)[:,None],T,V*K,N,None,False,rows=list(range(len(V)))); print("lastra dei draghi:",len(T),"triangoli")
def stemma():
    fare=lambda:(lambda r,e:dict(step=r.step,X=r.X,Y=r.Y,H=r.H,M=r.M,A=r.A,E=e))(*(lambda q:(q[0].pool(),q[1]))(draghi(Q("DRV",.9)/2))); z=tieni("draghi","def draghi(","# ---- PANNELLI",fare,str(Q("DRV",.9))); q=st.Relief(0,1,0,1,1); q.step=float(z["step"]); q.X,q.Y,q.H,q.M,q.A=(z[k] for k in "XYHMA"); K,Z0=.95,1283; q.H=q.H*.84
    surf=lambda x,y:(lambda x,z:cuirass(z,CT.deg(z,x)))(x*K,Z0+y*K); r=Mesh("dragons","I due draghi","Brass",GOLD); r.add(q.mesh(surf),BODYZ,False); r.done(); bassa_stemma(q,surf)
    g=Mesh("dragons_eyes","Occhi dei due draghi","Glass",GARNET); [g.add(st.ball((lambda P,N,h=q.H[np.abs(q.Y[:,0]-y).argmin(),np.abs(q.X[0]-x).argmin()]:P+N*(h-.5))(*surf(x,y)),3.5,12),{"B-chest":1},False) for x,y in z["E"]]; g.done()
# ---- COLLARE: cuoio bruno alto attorno al collo e placche d'oro coi granati, pendente quadrato davanti
CF=st.Form([CT,PT,st.Tube(GT+[(1625,0,-41,190,174)])],24); C0_=np.array([0,-38,1470.]); EL=np.array([(0,-11),(11.5,-6),(23,4),(36,15),(50,23),(65,28.5),(90,31.5),(115,29.5),(135,25),(150,20),(165,15),(180,13)],float); a_=lambda a:np.abs(((np.asarray(a,float)+180)%360)-180); elow=lambda a:np.interp(a_(a),EL[:,0],EL[:,1]); ecuo=lambda a:np.minimum(elow(a),np.interp(a_(a),[0,11.5,23,36,50,65,78,90,102,115,135,150,165,180],[-11,-6,2,7,11,15,23,31.5,25,18,11,8,8,9]))
def gola(a,e,k=0):                                                           # punto del collare: giro a (0 davanti), alzata e vista dal centro del collo
    a,e=np.broadcast_arrays(((np.asarray(a,float)+180)%360)-180,np.radians(np.asarray(e,float))); m=np.where(a<0,-1.,1.)[...,None]*(1,0,0)+(0,1,1); a=np.radians(np.abs(a)); k=np.asarray(k,float)+2.2*np.exp(-((np.degrees(a)-96)/22)**2); P,N=CF.hit(np.broadcast_to(C0_,a.shape+(3,)),np.stack([np.cos(e)*np.sin(a),-np.cos(e)*np.cos(a),np.sin(e)],-1),k,260.); return P*m,N*m
etop=lambda a,z:np.degrees(np.arctan2(z-1470,1/np.hypot(np.sin(np.radians(a))/(GTT.sec(z)[2]/2),np.cos(np.radians(a))/(GTT.sec(z)[3]/2))))
def collare():
    a=np.arange(-180,180,3.); v=np.linspace(0,1,28)[:,None]; et=etop(a,1592.); X,N=gola(a[None],et[None]+(ecuo(a)-et)[None]*v,1.2); m=Mesh("collar","Collare di cuoio","Leather",BROWN); m.add(st.plate(X,st.normals(X,N,True),3.,True),CH,False); m.done()
    o=Mesh("collar_gold","Placche d'oro del collare","Brass",GOLD); g=Mesh("collar_gems","Granati del collare","Glass",GARNET); X,N=gola(a,etop(a,1590.),1.2); o.add(st.sweep(X,N,st.bead(8,5,4),True),CH,False); lowcord("collar_gold",X[::6],N[::6],9.,CH,False,True)
    for i,(d0,d1) in enumerate(((13,51.5),(53,89),(90.5,127),(128.5,163.5),(165,195))):
        dc,m_=(d0+d1)/2,(d1-d0)/2; e0,e1=float(elow(dc))+2.5,float(etop(dc,1567.)); ec=(e0+e1)/2; q=lambda a,e:gola(np.array([a]),np.array([e]))[0][0]; ma,me=np.linalg.norm(q(dc+1,ec)-q(dc-1,ec))/2,np.linalg.norm(q(dc,ec+1)-q(dc,ec-1))/2; pr=i<4
        on=lambda x,y,h,dc=dc,ec=ec,ma=ma,me=me:gola(dc+np.asarray(x,float)/ma,ec+np.asarray(y,float)/me,1.2+np.asarray(h,float)); lo_=lambda x,dc=dc,ec=ec,ma=ma,me=me:(elow(dc+x/ma)+2.5-ec)*me; hi_=lambda x,dc=dc,ec=ec,ma=ma,me=me:(etop(dc+x/ma,1567.)-ec)*me; W_h=m_*ma-1.4
        o.add(pannello(on,-W_h,W_h,lo_,hi_,[(0,2.6),(.8,6.4),(4.2,6.4),(5.4,3.2)],15,12,3.4),CH,pr); y0=float(lo_(np.array(0.))+hi_(np.array(0.)))/2; hh=float(hi_(np.array(0.))-lo_(np.array(0.)))/2-7
        P,N=on(np.array(0.),np.array(y0),3.4); granato(o,g,P,N,min(11.5,hh*.5) if hh>14 else hh*.74,CH,pr,int(hh>14)); x1=W_h*.6 if pr else W_h*.66; r1=min(14.5,W_h-x1-8,hh*.72)
        for s in (1,-1): y1=float(lo_(np.array(s*x1))+hi_(np.array(s*x1)))/2; o.add(intreccio([st.even(nodo4(r1,.72,45),min(1.5,r1*.13),True)],lambda x,y,h,on=on,s=s,x1=x1,y1=y1:on(np.asarray(x)+s*x1,np.asarray(y)+y1,h),min(4.2,r1*.3),min(2.4,r1*.19),min(1.1,r1*.085),3.2),CH,pr)
    # pendente: placca grossa appoggiata al cuoio, losanga di granato dentro un nodo
    q=lambda z:gola(np.array([0.]),np.array([math.degrees(math.atan2(z-1470,135))]),1.2)[0][0]; T_=st.unit(q(1534.)-q(1446.)); N=np.cross(T_,[1.,0,0]); N=N*np.sign(-N[1]); c=(q(1534.)+q(1446.))/2; c=c+N*7.5; on=lambda x,y,h:(lambda P:(P[...,:3],np.broadcast_to(N,P[...,:3].shape)))(put3(np.stack(np.broadcast_arrays(np.asarray(x,float),np.asarray(y,float),np.asarray(h,float)-.0016*np.asarray(x,float)**2),-1),c,N))
    o.add(pannello(on,-43,43,-43,43,[(0,2),(1.2,8.5),(6.5,8.5),(8,4.2)],9,9,10.),CH,False); o.add(intreccio([nodo4(32,.74,45),anello(18.5)],on,5.4,3.,1.4,4.),CH,False); losanga(o,g,on,0.,0.,8.,10.5,CH,False,5.4,7.)
    for x in (-29,29):
        for y in (-29,29): P,N_=on(np.array(x),np.array(y),4.); granato(o,g,P,N_,3.8,CH,False)
    P,N_=cuirass(np.array(1408.),np.array(0.),1.); granato(o,g,P,N_,15.5,CH,False,1); o.done(); g.done(); lowslab("collar",lambda x,y,h:on(x,y,h)[0],(-43,43),(-43,43),8.,CH,False,1,7.)
    a=np.array([0,12,24,37,50,65,78,90,104,118,135,152,166,180.]); X,N=gola(a[None],np.stack([etop(a,1590.),(etop(a,1567.)+elow(a))/2,elow(a)+2.5,ecuo(a)]),np.array([1.5,4.5,4.5,.8])[:,None]); bassa_specchio("collar",X,N,ventaglio(X),CH)
    # fondo: nel gioco la pelle sotto il collare è spenta e dietro, dove la testa finisce più in alto dell'orlo, si vedrebbe il vuoto. Un risvolto scuro entra nel collo: alto dietro, basso davanti e ai lati, dove la pelle arriva già sotto l'orlo
    a=np.array([0,35,65,95,125,152,180.]); s,c=np.sin(np.radians(a)),np.cos(np.radians(a)); giro=lambda A,B,z:np.stack([A*s,-31-B*c,np.array(z,float)],1); X=np.stack([gola(a,etop(a,1588.),-1.5)[0],giro(84,48,[1576,1576,1576,1576,1580,1612,1616]),giro(45,24,[1560,1560,1560,1562,1570,1616,1624])])
    bassa_specchio("collar",X,np.broadcast_to(np.stack([.3*s,-.3*c,.95+0*s],1),X.shape),.35*steso(X),CH,2)
    # risvolto: in cima alla spalla il cuoio sta un dito sopra la tunica; con le braccia giù la calotta lo scopre e sotto si vedrebbe il vuoto. Dal bordo scende una striscia che entra nella manica
    a=np.array([48,60,72,82,92,102,113,125,138.]); g=np.interp(a,[48,66,120,138],[6,27,27,6]); X=np.stack([gola(a,ecuo(a)+.4,.4)[0],gola(a,ecuo(a)+2.5,.4-g)[0]]); bassa_griglia("collar",X,np.broadcast_to(st.unit(X[0]-gola(a,ecuo(a)+7,.4)[0]),X.shape),.4*steso(X),CH,True,3)
# ---- SPALLE; W(posto sul braccio, gradi: 0 davanti 90 sopra, mm fuori)
W=lambda x,d,k=0.:REAR.hit(*(lambda x,d:(AX(x),RAY(d)))(*np.broadcast_arrays(np.asarray(x,float),np.asarray(d,float))),k)
LARGO=1.18
def largo(T,s=LARGO,x0=146.):                                                # spalla ingrandita: posto, gradi e distanza dal braccio si leggono sulla superficie e si riscrivono più in fuori
    V,i=np.unique(np.round(np.asarray(T,float).reshape(-1,3),3),axis=0,return_inverse=True); e=np.eye(3)*2; k=REAR.f(V); N=st.unit(np.stack([REAR.f(V+e[j])-REAR.f(V-e[j]) for j in range(3)],-1)); B=V-N*k[:,None]; d=np.degrees(np.arctan2(B[:,2]-1452,-(B[:,1]+8))); P,M=REAR.hit(AX(x0+(B[:,0]-x0)*s),RAY(d),k*s); return P[i.reshape(-1)].reshape(-1,3,3)
largop=lambda X:largo(np.repeat(np.asarray(X,float).reshape(-1,1,3),3,1))[:,0].reshape(np.shape(X))      # come largo, per una griglia di punti
class Larga(Mesh):
    def add(s,T,w,pair=True): return Mesh.add(s,largo(T),w,pair)
GRADI=np.linspace(-37,217,10)                                                # dove stanno le colonne delle lame leggere attorno al braccio
dmin_=lambda x:np.interp(x,[142,152,166,186,210,262],[18,0,-15,-26,-32,-33])
def calotta():                                                               # giro del bordo della calotta, un punto ogni 4 mm: (posto, gradi*2,1)
    x=np.array([262,232,210,186,166,152,143.5]); H=np.r_[np.c_[x,dmin_(x)],np.c_[np.full(6,141.),np.linspace(35,90,6)]]; return st.even(st.cr(np.r_[H,(H[::-1]*(1,-1)+(0,180))[1:]],6)*(1,2.1),4.)
# testa di drago a tutto tondo (drago.py) che esce da un collo di scaglie; le scaglie scendono a raggiera sulla calotta fino al bordo intrecciato
DOVE,SCALA,GIRO,SU=np.array([232.,-8.,1602.]),(1.06,.98),10.,20.             # dove va la cerniera della mascella; ingrandita nel piano x-z e di traverso (a braccio giù la spalla si schiaccia di un quinto in x-z); gradi verso il davanti e in su
def testa_T(T):
    P=(np.asarray(T,float)-np.array(drago.CERN))*(SCALA[0],SCALA[1],SCALA[0]); a,b=np.radians(SU),np.radians(GIRO); X,Z=P[...,0]*np.cos(a)-P[...,2]*np.sin(a),P[...,0]*np.sin(a)+P[...,2]*np.cos(a); return np.stack([X*np.cos(b)+P[...,1]*np.sin(b),-X*np.sin(b)+P[...,1]*np.cos(b),Z],-1)+DOVE
class Collo(st.Form):                                                        # la calotta, 12,5 mm sopra la spalla, fusa col collo
    def f(s,P): a=REAR.f(P)-12.5; b=st.Form.f(s,P); h=np.clip(.5+.5*(b-a)/34.,0,1); return b*(1-h)+a*h-34.*h*(1-h)
def scaglie():
    F=Collo([st.Tube([(1470,206,-8,168,168),(1545,202,-8,140,142),(1590,198,-8,114,116),(1630,193,-8,92,96),(1660,189,-8,70,76)])]); ph=np.arange(0,360,3.); th=np.radians(np.arange(8,140,1.5))[None]; a=np.radians(ph)[:,None]; P,N=F.hit((205.,-8.,1490.),np.stack([np.sin(th)*np.sin(a),-np.sin(th)*np.cos(a),np.cos(th)+0*a],-1),0.,260.); s=np.concatenate([0*a,np.cumsum(np.linalg.norm(np.diff(P,axis=1),axis=-1),1)],1); q=np.arange(0,232,3.); G=lambda A:np.stack([np.stack([np.interp(q,s[i],A[i,:,k]) for k in range(3)],-1) for i in range(len(ph))]); PP,NN=G(P),G(N); giro=np.linalg.norm(np.diff(np.concatenate([PP,PP[:1]]),axis=0),axis=-1).sum(0); B=calotta()
    def su(u,f,k):                                                           # u = mm dal colmo, f = gradi attorno al collo, k = mm in fuori
        i=np.mod(f,360)/3.; j=np.clip(u/3.,0,len(q)-1.001); i0=np.floor(i).astype(int)%len(ph); i1=(i0+1)%len(ph); j0=j.astype(int); fi,fj=(i-np.floor(i))[...,None],(j-j0)[...,None]; g=lambda A:(A[i0,j0]*(1-fi)+A[i1,j0]*fi)*(1-fj)+(A[i0,j0+1]*(1-fi)+A[i1,j0+1]*fi)*fj; M=st.unit(g(NN)); return g(PP)+M*np.asarray(k)[...,None],M
    def dentro(P):                                                           # la punta sta almeno 3 mm dentro il bordo, e prima della lama del braccio
        x=146+(P[0]-146)/LARGO; d=np.degrees(np.arctan2(P[2]-1452,-(P[1]+8))); p=np.array([x,(d+360 if d<-90 else d)*2.1]); A,C=B,np.roll(B,-1,0); m=(A[:,1]>p[1])!=(C[:,1]>p[1]); y=(C[m,0]-A[m,0])*(p[1]-A[m,1])/(C[m,1]-A[m,1])+A[m,0]; return x<=247 and (p[0]<y).sum()%2==1 and np.linalg.norm(B-p,axis=1).min()>=3
    o=[]; u=30.; j=0
    while u<200:
        w=np.interp(u,[30,150],[21,27]); L=w*1.34; n=max(8,round(np.interp(u+L*.5,q,giro)/w/.96)); j+=1
        for i in range(n):
            f=(i+.5*(j%2))*360/n
            if dentro(su(np.array(u+L),np.array(f),0.)[0]): o.append(drago.squama(lambda a,b,k:su(a,f+b/np.interp(a,q,giro)*360,k),u,0.,L,w*1.04,(1.,0.),(.2,4.6),1.9,2.2,9,9,.66))
        u+=w*.80
    # per il gioco: colonne dal collo al bordo. Dove c'è il bordo intrecciato, dodici punti scelti sul suo giro: ci salgono sopra e ripiegano in dentro. Dal lato del braccio la piastra
    # finisce ad arco sopra la prima lama: lì le colonne stanno agli stessi gradi di quelle delle lame, e dalle scaglie scendono sulla piastra
    t=np.gradient(B,axis=0); t/=np.linalg.norm(t,axis=1,keepdims=True); m=np.stack([t[:,1],-t[:,0]],1); m*=np.sign(((B-B.mean(0))*m).sum()); E_=(B+m*9)/(1,2.1); lift=4.+6*(1-S01(E_[:,0],142,168)); C_,NC=W(E_[:,0],E_[:,1],lift+7.4); D_,_=W(E_[:,0],E_[:,1],lift-3.); IB=(B-m*9)/(1,2.1); I_,NI=W(IB[:,0],IB[:,1],lift+7.4); C_,D_,I_=largop(C_),largop(D_),largop(I_); f_=np.degrees(np.arctan2(C_[:,0]-205,-(C_[:,1]+8))); f_=np.where(f_<-90,f_+360,f_)
    J=[0,len(C_)-1]
    while len(J)<12:                                                         # sempre il punto più lontano dal giro già scelto
        J.sort(); far=(0,0)
        for a,b in zip(J,J[1:]): r=np.arange(a,b+1); v=C_[b]-C_[a]; s_=np.clip(((C_[r]-C_[a])@v)/max(1e-9,v@v),0,1); e=np.linalg.norm(C_[r]-C_[a]-s_[:,None]*v,axis=1); far=max(far,(float(e.max()),int(r[e.argmax()])))
        J.append(far[1])
    J.sort(); s0=int(np.argmin(f_[J])); O_=np.array([205.,-8.,1490.]); alto=lambda a:su(np.array(38.),np.array(float(a)),3.6); tra=lambda p,q_,k:F.hit(O_,p+(q_-p)*k-O_,3.6,260.); K=[]
    w_=lambda x,d,k:(lambda P,N:(largop(P),N))(*W(np.array(float(x)),np.array(float(d)),k)); punta=lambda d:(lambda T_:[su(np.array(float(BR[d][2])),np.array(float(BR[d][1])),3.6),tra(T_,T_,0.)])(w_(243,d,12.5)[0])      # dove finiscono le scaglie verso il braccio, ad arco
    # per ognuna di queste dieci colonne: gradi attorno al collo in cima, poi gradi e mm dal colmo del punto di mezzo, che sta sempre fuori dall'arco: dentro, i triangoli si girano (cercati a macchina: nessun triangolo girato, 98% delle scaglie entro 12 mm)
    BR=dict(zip((-22.,*GRADI[1:-1],202.),((17,12,187),(33,21,175),(37,27,141),(55,58,102),(77,79,77),(105,106,65),(131,143,93),(136,154,141),(144,174,178),(162,180,186))))
    def orlata(i,giro=0.):
        a=f_[i]+giro; an,dn={J[0]:(BR[-22.][0],-22.),J[-1]:(BR[202.][0],202.)}.get(i,(a,None)); p0=alto(an); ub=q[np.linalg.norm(su(q,0*q+a,3.6+0*q)[0]-I_[i],axis=1).argmin()]; K.append((an,[p0,*(punta(dn) if dn else [su(np.array(38+(ub-38)*k),np.array(a),3.6) for k in (.36,.70)]),(I_[i],NI[i]),(C_[i],NC[i]),(D_[i],NC[i])]))
    def arcuata(d):
        an=BR[d][0]; p0=alto(an); giu=lambda p:(p[0],st.unit(p[1]+(1.5,0,0))); K.append((an,[p0,*punta(d),w_(251,d,4.2),giu(w_(262,d,4.2)),giu(w_(262,d,.2))]))
    [orlata(i) for i in J[s0::-1]]; [arcuata(d) for d in GRADI[1:-1]]; [orlata(i) for i in J[:s0:-1]]; orlata(J[s0],360.)
    X_,N_=(np.array([[r[k] for r in c] for _,c in K]).transpose(1,0,2) for k in (0,1)); ang=np.radians(np.array([a for a,_ in K])*.72); ang-=ang.mean(); r_=38+np.cumsum(np.linalg.norm(np.diff(X_,axis=0,prepend=X_[:1]),axis=-1),0); I=corte(X_); bassa("dragon_scales",X_.reshape(-1,3),I,steso_bene(X_.reshape(-1,3),I,np.stack([r_*np.sin(ang),-r_*np.cos(ang)],-1).reshape(-1,2)),N_.reshape(-1,3),arm(.4))
    # imbottitura: a braccia abbassate l'orlo verso il collo si alza di due dita e sotto si vedrebbe il vuoto. Una striscia di panno, in tinta con quello sotto le lame, scende da lì in dentro fino alla manica
    j=np.array([i for i in J if E_[i,0]<208]); giu=lift[j]-3-30*(1-S01(E_[j,0],160,212)); X_=np.stack([D_[j]*.8+C_[j]*.2,largop(W(IB[j,0],IB[j,1],giu)[0])]); bassa_griglia("shoulder_cloth",X_,np.broadcast_to(st.unit(C_[j]-I_[j]),X_.shape),.5*steso(X_),arm(.4),True,3)
    print("calotta leggera:",len(I),"triangoli")
    return np.concatenate(o)
def spalle():
    w=arm(.4); P=drago.pezzi(Q("DDR",1.1))
    for fn,tit,mat,col,k in (("shoulder_dragons","Teste di drago","Brass",GOLD,("testa",)),("dragon_scales","Scaglie dei draghi","Brass",GOLD3,("squame",)),("dragon_horns","Corna e creste dei draghi","Brass",GOLD2,("corna","spine")),("dragon_teeth","Denti dei draghi","Bone",TOOTH,("denti",)),("dragon_mouth","Bocca e lingua dei draghi","Leather",FAUCI,("bocca",)),("dragon_eyes","Occhi di granato","Glass",GARNET,("occhi",)),("dragon_pupils","Pupille dei draghi","Leather",PUPILLA,("pupille",))):
        m=Mesh(fn,tit,mat,col); m.add(testa_T(np.concatenate([P[q] for q in k])),w)
        if fn=="dragon_scales": m.add(scaglie(),w)
        m.done(); print(fn,sum(m.n))
    L=drago.leggera()                                                        # le stesse forme in 521 triangoli
    for fn,V in (("shoulder_dragons",[(q,i) for i,q in enumerate(L["testa"])]),("dragon_horns",[(q,i) for i,k in enumerate(("corna","spine","creste")) for q in L[k]]),("dragon_teeth",[(q,0) for q in L["denti"]]),("dragon_mouth",[(q,0) for q in L["lingua"]])): [lowmesh(fn,testa_T(v),f,np.asarray(u)*SCALA[0],w,True,i) for (v,f,u),i in V]
# sotto i draghi: piastra col bordo intrecciato, due lame col filo d'oro, un lembo di panno rosso. Ogni lama parte ben sotto quella di sopra: a braccio giù si allontanano
LAME=((226,262,318,(-1.,.5,14.),.55),(262,300,358,(1.2,4.,17.),.74))          # (da, dove esce, orlo, mm fuori nei tre punti, peso del braccio)
orlo=lambda x1,d:x1+26*np.abs((d-90)/127)**3
def lama(i,x,d,k=0.):                                                        # punti sulla lama i a posto x (le lame seguono il loro orlo)
    xa,x0,x1,K_,_=LAME[i]; return W(x,d,np.interp((x-xa)/(orlo(x1,d)-xa),[0,(x0-xa)/(x1-xa),1],K_)+k)
def spallacci():
    w=arm(.4); lift=lambda x:4.+6*(1-S01(x,142,168)); u=np.linspace(0,1,71); x=np.linspace(142,262,22); d0=dmin_(x)[:,None]; X,N=W(x[:,None],d0+(180-2*d0)*u[None],lift(x)[:,None]); p=Larga("shoulder_plates","Piastre e lame delle spalle","Steel",STEEL2); p.add(st.plate(X,st.normals(X,N),3.),w); o=Larga("shoulder_gold","Bordi d'oro delle spalle","Brass",GOLD); g=Larga("shoulder_gems","Granati delle spalle","Glass",GARNET)
    O=calotta()/(1,2.1); X,N=W(O[:,0],O[:,1],lift(O[:,0])); o.add(st.sweep(X,N,st.frame(20,7.6,3.6,4.)),w); o.add(st.plait(X,N,11,24,2,3.4,1.2,False,.95,None,5.4),w)
    for d in (-8.5,188.5): P,N=W(158.,d,10.); granato(o,g,P,N,11,w,True,1)
    for d in (-33.5,213.5): P,N=W(np.array(263.),np.array(d),6.); o.add(st.stud(P,N,10.5,8.5,18),w)      # borchia dove finisce il bordo
    for i,(xa,x0,x1,K_,q) in enumerate(LAME):
        d=np.linspace(-37,217,86); e=orlo(x1,d); v=np.linspace(0,1,21)[:,None]; X,N=lama(i,xa+(e[None]-xa)*v,d[None]+0*v); p.add(st.plate(X,st.normals(X,N),3.),arm(q)); a=np.linspace(max(x0+8,266),e[0]-3,14)[:-1]; c=np.r_[np.c_[a,0*a-36.],np.c_[e-3,d*.992+.7],np.c_[a[::-1],0*a+216.]]
        X,N=lama(i,c[:,0],c[:,1]); o.add(st.sweep(X,N,st.frame(14,6.4,3.4,3.4)),arm(q))
        for d in (-26,206): P,N=W(x1-6.,float(d),K_[2]); o.add(st.stud(P,N,6.4,5.4,14),arm(q))
        d=GRADI; e=orlo(x1,d); X,N=(np.stack(k) for k in zip(*(lama(i,x_,d,k_) for x_,k_ in ((xa+8+0*d,0.),*(((x0+0*d,0.),) if i==0 else ()),(e-13,1.5),(e+4,6.),(e+4,-2.))))); X=largop(X); bassa_griglia("shoulder_plates",X,N,steso(X),arm(q),True,i)
    p.done(); o.done(); g.done(); d=np.linspace(-34,214,150); e=369+18*np.abs((d-90)/124)**3; v=np.linspace(0,1,14)[:,None]; a=np.clip((v-.42)/.58,0,1); X,N=W(312+(e[None]-312)*v,d[None],2.+(4.5+2.4*np.sin(np.radians(d*13)))*a+7.*np.exp(-((d-14)/30)**2)*(.35+.65*a)*np.clip(v/.3,0,1)); m=Larga("shoulder_cloth","Panno rosso sotto le lame","Wool",RED); m.add(st.plate(X,st.normals(X,N),2.2),arm(.86)); m.done(); d=np.linspace(-34,214,10); X,N=(np.stack(k) for k in zip(W(326.+0*d,d,2.),W(369+18*np.abs((d-90)/124)**3,d,7.))); X=largop(X); bassa_griglia("shoulder_cloth",X,N,steso(X),arm(.74))      # coi pesi della lama che lo copre: seguendo di più il braccio la bucava
# ---- DISCO d'oro sulla schiena: nodo a quattro occhielli attraversato da un anello
DOPPIO=np.array([(-1,-.8),(-1,.45),(-.72,.95),(-.38,1),(0,.55),(.38,1),(.72,.95),(1,.45),(1,-.8)])      # filo con un solco in mezzo
def intreccio(C,on,w,h,dz,k=0.,closed=True,prof=DOPPIO):
    o=[]
    for L,z in zip(C,st.weave(C,closed)): X,N=on(L[:,0],L[:,1],k+dz*(1+z)); o.append(st.sweep(X,N,prof*(w/2,h),closed))
    return np.concatenate(o)
def foglia(on,P_,w,h,k=0.): q=st.even(st.cr(np.array(P_,float),8),1.6); u=np.linspace(0,1,len(q)); X,N=on(q[:,0],q[:,1],k); return st.sweep(X,N,np.array([(-.5,-.6),(-.5,.35),(-.16,.85),(0,.6),(.16,.85),(.5,.35),(.5,-.6)])*(w,h),False,np.where(u<.4,.3+.7*np.sin(u/.4*np.pi/2),(1-((u-.4)/.6).clip(0)**1.8).clip(.04)))
def bassa_tonda(fn,on,rh,w,set=0,quarto=False):                              # disco a dodici lati: (raggio, altezza) dal centro all'orlo; quarto = i quattro spicchi usano la stessa texture
    a=np.arange(4)*np.pi/6; r,h=np.array(rh,float).T; Q=np.r_[[(0,0,h[0])],[(q*math.cos(b),q*math.sin(b),k) for q,k in zip(r[1:],h[1:]) for b in a]]; F=[(0,1+i,2+i) for i in range(3)]+[t for j in range(len(r)-2) for i in range(3) for t in ((1+4*j+i,5+4*j+i,6+4*j+i),(1+4*j+i,6+4*j+i,2+4*j+i))]; F=np.array(F); V,I=np.unique(np.concatenate([Q*(x,y,1) for x,y in ((1,1),(1,-1),(-1,1),(-1,-1))]).round(6),axis=0,return_inverse=True); I=I.reshape(4,-1); F=np.concatenate([I[k][F] for k in range(4)]); X,N=on(V[:,0],V[:,1],V[:,2]); bassa(fn,X,F,np.abs(V[:,:2]) if quarto else V[:,:2],N,w,False,set)
def disco():
    zc=1386; on=lambda x,y,h:dorso(zc+np.asarray(y,float),CT.deg(zc+np.asarray(y,float),x,True),np.asarray(h,float)-2.6); r=np.array([0,16,32,48,64,80,94,96,100,101.5,104,119,122.5,125]); h=np.r_[6.5+3.*(1-(r[:7]/94)**2),4.8,4.8,10,11.4,11.4,9.6,3.]; a=np.arange(0,360,4.)*np.pi/180
    o=Mesh("back_disc","Disco d'oro della schiena","Brass",GOLD); g=Mesh("back_gems","Granati del disco","Glass",GARNET); X,N=on(r[:,None]*np.cos(a),r[:,None]*np.sin(a),h[:,None]); o.add(st.plate(X,st.normals(X,N,True),6.,True),CH,False); b=np.arange(60)*2*np.pi/60; X,N=on(111.5*np.cos(b),111.5*np.sin(b),11.2); [o.add(st.ball(q,3.3,8),CH,False) for q in X]
    o.add(intreccio([nodo4(86,.74,0),anello(49)],on,9.6,4.4,2.2,7.),CH,False)
    for i in range(4):
        q=np.pi/4+i*np.pi/2; c,s=math.cos(q),math.sin(q); M=lambda P_:[(x*c-y*s,x*s+y*c) for x,y in P_]; o.add(foglia(on,M([(56,0),(74,0),(91,0)]),15,4.2,6.8),CH,False); [o.add(foglia(on,M([(58,k*3),(70,k*10),(76,k*21)]),8.5,3.4,6.8),CH,False) for k in (1,-1)]
        X,N=on(np.array(66*math.cos(q-np.pi/4)),np.array(66*math.sin(q-np.pi/4)),7.6); granato(o,g,X,N,6.2,CH,False)
    X,N=on(np.array(0.),np.array(0.),9.6); granato(o,g,X,N,11.5,CH,False,1); o.done(); g.done(); bassa_tonda("back_disc",on,((0,9.6),(92,7.),(110,12.4),(125,.5)),CH,quarto=True)
# ---- CINTURA: placche d'oro tutto attorno, anche davanti; fibbia tonda
def cintura():
    a=np.arange(0,360,3.); X,N=BL.at(zb(a),a,0); p=np.array([(-33,-8),(-34,-5),(-33,-1.5),(-30,0),(30,0),(33,-1.5),(34,-5),(33,-8)],float); b=Mesh("belt","Cinturone","Leather",BROWN); b.add(st.sweep(X,N,p,True),HP,False); b.done()
    t=np.linspace(0,2*np.pi,1441); q=BL.at(zb(0.)+0*t,np.degrees(t))[0]; s=np.r_[0,np.cumsum(np.linalg.norm(np.diff(q,axis=0),axis=1))]; at=lambda s0:lambda x,y,h:(lambda a:BL.at(zb(a)+y,a,h))(np.degrees(np.interp((s0+np.asarray(x,float))%s[-1],s,t)))
    o=Mesh("belt_gold","Placche e fibbia d'oro del cinturone","Brass",GOLD); g=Mesh("belt_gems","Granati del cinturone","Glass",GARNET); step=(s[-1]/2-60)/6.5
    k=60+step*np.arange(7); X,N=at(0.)(np.r_[k,(s[-1]-k)[::-1]],0.,60.); LOW.append(dict(piece="belt",kind="band",half=33.5,closed=True,pair=False,rays=[r2([x,-n,(0,0,1)]) for x,n in zip(X,N)],w=HP))      # gli spigoli del nastro cadono fra una placca e l'altra
    for i in range(7):
        on=at(60+step*(i+.5)); HP_=i<6; o.add(pannello(on,-step/2+3.6,step/2-3.6,-31.5,31.5,[(0,2.4),(.9,6.),(4.4,6.),(5.6,3.2)],7,7,4.),HP,HP_); lowslab("belt_gold",lambda x,y,h,on=on:on(x,y,h)[0],(-step/2+3.6,step/2-3.6),(-31.5,31.5),6.2,HP,HP_,i%2,1.)
        if i%2: q=nodo4(17.5,.72,45); X,N=on(np.array(0.),np.array(0.),4.); o.add(intreccio([st.even(q*(1.2,1.2),1.6,True)],on,4.8,2.8,1.2,3.4),HP,HP_); granato(o,g,X,N,4.8,HP,HP_)
        else:
            X,N=on(np.array(0.),np.array(0.),3.4); granato(o,g,X,N,12,HP,HP_,1)
            for x in (-1,1):
                for y in (-1,1): o.add(foglia(on,[(x*25.5,y*7),(x*24,y*17.5),(x*11,y*23)],7,2.8,3.2),HP,HP_)
    on=at(0.); r=np.array([0,11,22,33,41,42.2,43.4,44.8,50,52,53]); h=np.r_[8.6+1.6*(1-(r[:5]/41)**2),7.4,7.4,12.6,12.6,11,2.]; a=np.arange(0,360,6.)*np.pi/180; X,N=on(r[:,None]*np.cos(a),r[:,None]*np.sin(a)*1.,h[:,None]); o.add(st.plate(X,st.normals(X,N,True),8.,True),HP,False); b=np.arange(36)*np.pi/18; X,N=on(47.4*np.cos(b),47.4*np.sin(b),12.4); [o.add(st.ball(q,2.,7),HP,False) for q in X]
    o.add(intreccio([nodo4(37.5,.74,45),anello(21.5)],on,7.2,3.8,1.7,8.2),HP,False); X,N=on(np.array(0.),np.array(0.),10.); granato(o,g,X,N,7.4,HP,False); o.done(); g.done(); bassa_tonda("belt_gold",on,((0,11.),(43,8.2),(47.5,13.),(53,1.)),HP,2)
# ---- GONNA: due file di lastre; davanti e dietro acciaio con la punta, ai lati del centro oro coi granati, sui fianchi acciaio
SA=np.linspace(0,180,361); SS=np.r_[0,np.cumsum(np.linalg.norm(np.diff(SK.at(850.,SA)[0][:,:2],axis=0),axis=1))]; _w=lambda z:SK.sec(z)[2]+SK.sec(z)[3]; SW=float(_w(850.))
def gonna():
    S_=Mesh("skirt_plates","Lastre d'acciaio della gonna","Steel",STEEL); G_=Mesh("skirt_gold","Lastre e cornici d'oro della gonna","Brass",GOLD); V_=Mesh("skirt_scrolls","Tralci in rilievo della gonna","Steel",STEEL2); K_=Mesh("skirt_gems","Granati della gonna","Glass",GARNET); w={"skirt":1}
    def col(c1,c0,z1,z0,k0,k1,back=False,sotto=0.):                                   # colonna: mm dal davanti (o dal dietro) in alto e in basso, quanto si stacca
        def on(x,y,h): x,y=np.broadcast_arrays(np.asarray(x,float),np.asarray(y,float)); s=c0+(c1-c0)*np.clip((y-z0)/(z1-z0),0,1.1)+x; d=np.sign(s)*np.interp(np.abs(s)*SW/_w(y),SS,SA); d=180-d if back else d; return SK.at(y,d,out(y,k0,k1)*(1-.42*np.sin(np.radians(d))**2*S01(-y,-1040,-960))+h-sotto*S01(y,846,880))
        on.back=back; return on
    NUM={}                                                                   # quali lastre hanno lo stesso disegno, e quindi la stessa texture
    def lastra(on,w1,w0,z1,lo,oro=False,nx=13,vx=(0.,),pair=True):
        xl,xr=lambda t:-(w0+(w1-w0)*t)/2,lambda t:(w0+(w1-w0)*t)/2; (G_ if oro else S_).add(pannello(on,xl,xr,lo,z1,[(0,3.),(1,7.4),(8.6,7.4),(10.2,3.)] if oro else [(0,.4),(1.2,1.2)],nx,18),w,pair); O=giro(xl,xr,lo,z1,5.5,6.,vx)
        G_.add(bordo_(on,O,st.bead(4.2,2.2,2) if oro else st.frame(13.5,7.2,3.4,3.),7. if oro else 0.),w,pair)
        t=np.linspace(0,1,(4 if z1>1000 else 3)+1)[:,None]; m=vx[0]/w0; x=np.array([-.5,m,.5])[None]*(w0+(w1-w0)*t); l_=lo(x[0]); y=l_+(z1-l_)*t; h=np.array([8.,5.2,8.] if oro else [6.6,2.8 if pair or on.back else 8.6,6.6])[None]+0*t; k=np.r_[0,range(len(t))]; X,N=on(x[k],y[k],np.r_[h[:1]-9,h]); y=np.r_[y[:1]-8,y];
        F=np.array([q for s in (1,-1) for i in range(len(t)) for q in ((i*3+1,i*3+1+s,i*3+4+s),(i*3+1,i*3+4+s,i*3+4))]); bassa("skirt_gold" if oro else "skirt_plates",X.reshape(-1,3),F,np.stack([np.abs(x[k]) if not pair else x[k],y],-1).reshape(-1,2),N.reshape(-1,3),None,pair,NUM.setdefault((oro,w1,w0),len([q for q in NUM if q[0]==oro])),rows=list(range(X.shape[0]*3)))
    v_=lambda tip,cor,hw:lambda x:tip+(cor-tip)*np.abs(x)/hw
    # fila di sotto
    A2=col(0,0,905,690,-9,8.5,False,13.); lastra(A2,146,148,905,v_(685,714,74),pair=False); E2=col(0,0,905,690,-9,8.5,True,13.); lastra(E2,172,176,905,v_(685,718,88),pair=False)
    B2=col(187,206,905,745,-9,5.,False,10.); lb=lambda t0,x0,a,b:lambda x:t0+np.where(x<x0,(x0-x)*a,(x-x0)*b); lastra(B2,114,126,905,lb(740,-26,.3,.2),True,15,(-26.,))
    T_=[col(c*.86,c,905,745,-9,4.,False,9.) for c in (317,414,511,608)]
    for on in T_: lastra(on,80,91,905,v_(738,757,45.5),nx=9)
    # fila di sopra
    A1=col(0,0,1092,850,-5,12.5); lastra(A1,132,158,1092,v_(838,866,79),pair=False); E1=col(0,0,1092,850,-5,12.5,True); lastra(E1,194,208,1092,v_(838,870,104),pair=False)
    B1=col(157,190,1092,850,-5,12.5); lastra(B1,115,127,1092,lb(846,-28,.32,.2),True,15,(-28.,)); C1=col(270,331,1092,860,-5,11.); lastra(C1,103,148,1092,v_(860,872,74),nx=15)
    D1=col(377,489,1092,860,-5,12.); lastra(D1,103,157,1092,v_(856,872,78.5),nx=15)
    # costa d'oro in mezzo alle lastre davanti; tralci d'acciaio ai lati
    for on,z0,z1 in ((A1,856,1086),(A2,703,860)): z=np.linspace(z0,z1,24); G_.add(bordo_(on,np.c_[0*z,z],np.array([(-8,-2),(-8,2.6),(-4,4.2),(0,9),(4,4.2),(8,2.6),(8,-2)],float),1.,False),w,False)
    mirx=lambda L:[q*(-1,1,1) for q in L]; sp=lambda L,x,y,a=0.:[np.c_[q[:,0]*math.cos(a)-q[:,1]*math.sin(a)+x,q[:,0]*math.sin(a)+q[:,1]*math.cos(a)+y,q[:,2]] for q in L]
    for on,L in ((A1,sp(girali(5,19.,1),33,873)),(A2,sp(girali(2,22,1),36,734))): V_.add(stendi(on,L+mirx(L),2.8,3.3,1.),w,False)
    V_.add(stendi(C1,sp(girali(3,30,1),0,888),3.2,3.6,1.),w); [V_.add(stendi(on,sp(girali(2,21.5,1 if i%2 else -1),0,757),2.6,3.1,1.),w) for i,on in enumerate(T_)]
    o_=lambda on,x0,y0:lambda x,y,h:on(np.asarray(x)+x0,np.asarray(y)+y0,h)
    # placche d'oro: quattro riquadri con nodi e granati, sotto un nodo grande; nella fila bassa due volute
    for (x,y),gem in (((-26,1042),0),((26,1042),1),((-26,986),1),((26,986),0)):
        G_.add(bordo_(B1,st.even(np.array([(-24,-26),(24,-26),(24,26),(-24,26)],float),6.,True)*1.+(x,y),st.bead(3.4,2.4,1.5),3.),w); X,N=B1(np.array(x*1.),np.array(y*1.),3.6)
        if gem: granato(G_,K_,X,N,11.5,w,True,1)
        else: G_.add(intreccio([st.even(nodo4(16.5,.72,45)*(1.08,1.2),1.6,True)],o_(B1,x,y),4.4,2.6,1.2,3.4),w)
    G_.add(intreccio([st.even(nodo4(29,.74,0)*(1.3,1.),1.6,True),anello(16.5,step=1.6)*(1.3,1.)],o_(B1,0,908),4.8,2.8,1.4,3.4),w); X,N=B1(np.array(0.),np.array(908.),5.); granato(G_,K_,X,N,6.,w)
    L=sp(girali(2,23,1),46,800,math.pi/2); G_.add(stendi(B2,L,2.9,3.4,3.2),w)
    # emblemi: nodo d'oro sui fianchi di dietro, volute e palmetta sulla lastra di dietro, nodo a X sotto
    G_.add(intreccio([nodo4(39,.74,45),anello(22)],o_(D1,0,945),5.6,3.2,1.6,1.6),w); X,N=D1(np.array(0.),np.array(945.),3.); granato(G_,K_,X,N,6.4,w); V_.add(stendi(D1,sp(girali(1,17,1),-50,902)+sp(girali(1,17,-1),50,902)+sp(girali(1,15,-1),-37,985)+sp(girali(1,15,1),37,985),2.6,3.2,1.),w)
    L=sp(girali(3,27.5,1),57,884); V_.add(stendi(E1,L+mirx(L),2.9,3.4,1.),w,False)
    for s in (1,-1): G_.add(foglia(E1,[(3*s,880),(15*s,900),(17*s,930)],10,3.8,1.),w,False); G_.add(foglia(E1,[(2*s,934),(12*s,948),(15*s,970)],8,3.4,1.),w,False)
    G_.add(foglia(E1,[(0,872),(0,910),(0,962)],14,4.6,1.6),w,False); X,N=E1(np.array(0.),np.array(980.),1.6); granato(G_,K_,X,N,8.5,w,False,1); G_.add(intreccio([nodo4(24,.74,45)],o_(E1,0,1026),5.2,3.,1.4,1.4),w,False)
    G_.add(intreccio([nodo4(37,.74,45)],o_(E2,0,776),6.4,3.4,1.6,1.4),w,False); X,N=E2(np.array(0.),np.array(776.),3.); granato(G_,K_,X,N,6.8,w,False); G_.add(foglia(E2,[(0,742),(0,724),(0,704)],13,4.,1.2),w,False)
    V_.add(stendi(E2,sp(girali(1,15,1),-55,762)+sp(girali(1,15,-1),55,762)+sp(girali(1,15,-1),-55,800)+sp(girali(1,15,1),55,800),2.6,3.2,1.),w,False); S_.done(); G_.done(); V_.done(); K_.done()
# ---- TUNICA d'avorio: la scultura di stoffa del corvo, più corta; la fascia rossa si posa sulle pieghe vere (secondo giro)
TW=[(706,0,-51.7,596,372)]+[q for q in TW if q[0]>=738]
exec(compile(rsrc[rsrc.index("def tunica():"):rsrc.index("# ---- ELMO")].replace('"Tunica prugna",PLUM','"Tunica d\'avorio",IVORY'),GR,"exec"))
def fascia():
    T=fili("coat"); HT=st.Tube(TW); z0=TW[0][0]; K=fuori(T,HT,z0+2,z0+34,4.,3.) if T is not None else lambda t,d:0*np.asarray(d,float)+6; a=np.arange(0,360,1.6)[None]; z=np.linspace(z0+27,z0+9,7)[:,None]; X,N=HT.at(z+0*a,a,K(z,a)+1.2-1.4*np.abs((z-z0-18)/9)**4); m=Mesh("hem_band","Fascia rossa dell'orlo","Wool",RED); m.add(st.plate(X,st.normals(X,N,True),2.6,True),{"skirt":1},False); m.done()
# ---- ELMO: calotta lucida con la costa d'oro, fascia a losanghe coi granati, sopraccigli e nasale d'oro, guance e nuca d'acciaio
MF=st.Tube([(1762,0,-38,224,248),(1700,0,-37,224,250),(1660,0,-36,221,250),(1600,0,-35,216,250)])
def apri(t): i=int(np.argmax(np.linalg.norm(np.roll(t,-1,0)-t,axis=1))); return np.roll(t,-(i+1),0)      # contorno chiuso con un pezzo tolto: riparte da dopo il buco
def elmo():
    h=Mesh("helmet","Elmo dello jarl","Steel",STEEL); n=Mesh("helmet_plates","Guance e nuca dell'elmo","Steel",STEEL2); b=Mesh("helmet_gold","Oro dell'elmo","Brass",GOLD); g=Mesh("helmet_gems","Granati dell'elmo","Glass",GARNET)
    X,N=dome(np.linspace(0,90,44)[:,None],np.arange(0,360,5.)[None]); h.add(st.plate(X,N,3.,True),HE_,False); h.done()
    q=np.linspace(12,165,70); X,N=dome(q,0*q); b.add(st.sweep(X,N,np.array([(-13,-3),(-13,4.6),(-11.6,7),(-8.6,7),(-7,4.4),(-3.4,5),(0,9),(3.4,5),(7,4.4),(8.6,7),(11.6,7),(13,4.6),(13,-3)],float)),HE_,False); X,N=dome(np.array(94.),np.array(0.),4.); b.add(put3(st.tile(st.soft([(-17,-21),(17,-21),(17,21),(-17,21)],4),[(0,14),(.55,12.5),(.72,9.5),(.76,11.5),(.94,11.5),(1,8)]),X,N,(0,-1,0)),HE_,False)
    # fascia davanti: due orli, losanghe intrecciate, granati nelle losanghe; al centro il granato grande
    a=np.linspace(-105,105,85); X,N=HB.at(1768+0*a,a,1); b.add(st.sweep(X,N,np.array([(-26,-5),(-26,4.6),(-24.6,7.4),(-20.6,7.4),(-19,4.8),(-18,3),(18,3),(19,4.8),(20.6,7.4),(24.6,7.4),(26,4.6),(26,-5)],float)),HE_,False)
    m=1.99; on=lambda x,y,k:HB.at(1768+np.asarray(y,float),np.asarray(x,float)/m,k); x=np.linspace(20,204,200); L=46.; z=np.cos(np.pi*(x-20)/L)
    for s in (1,-1): X,N=on(x,s*14.5*(2/np.pi*np.arcsin(.985*np.sin(np.pi*(x-20)/L))),4.4+s*1.2*z); b.add(st.sweep(X,N,DOPPIO*(2.4,2.4)),HE_)
    for i in range(4): P,N=on(np.array(20+L*(i+.5)),np.array(0.),4.); granato(b,g,P,N,5.6 if i%2==0 else 4.2,HE_)
    losanga(b,g,on,0.,0.,17.,14.5,HE_,False,4.,8.)
    # sopraccigli e nasale
    y=st.cr(np.array([(0,1708),(5,1711),(8.5,1725),(13,1735.5),(20,1741),(29,1739.5),(37,1732),(43,1721),(47.5,1709)],float),10); lo=lambda x:np.interp(np.abs(x)/1.95,y[:,0],y[:,1]); fc=lambda x,z,k:MF.at(z,np.asarray(x,float)/1.95,k); fd=lambda x,z,k:fc(x,z,np.asarray(k,float)-3.4*S01(np.abs(x)/1.95,34,41)); P=pannello(fd,-41.5*1.95,41.5*1.95,lo,1750,[(0,2.),(.8,5.),(3.6,5.),(4.6,3.)],71,6,3.); b.add(P,HE_,False)
    P=st.cr(np.array([(0,-163.5,1756),(0,-164.5,1738),(0,-169,1713),(0,-175.5,1690),(0,-178.5,1672),(0,-178,1660)],float),7); t=st.unit(np.gradient(P,axis=0)); N=np.cross(t,np.tile([1.,0,0],(len(P),1))); N*=np.sign(-N[:,1:2]); u=np.linspace(0,1,len(P)); b.add(st.sweep(P,N,np.array([(-.5,-3),(-.5,3.2),(-.43,5.6),(-.33,5.6),(-.27,3.8),(-.11,3.8),(0,9.8),(.11,3.8),(.27,3.8),(.33,5.6),(.43,5.6),(.5,3.2),(.5,-3)])*(1,1),False,np.interp(u,[0,.25,.5,.8,1],[27,24,27,33,35])),HE_,False)
    # zigomi d'oro, guance d'acciaio svasate con l'orlo d'oro
    def piastra(M_,G,m,c,k,col,th=3.,r=4,rows=16): O=st.even(st.soft(np.array(G,float)*(m,1),r,3),3.,True); D_=st.disk(O,np.array(c,float)*(m,1),rows=rows); X,N=M_.at(D_[...,1],D_[...,0]/m,k(D_[...,0]/m,D_[...,1])); col.add(st.plate(X,st.normals(X,N,True),th,True),HE_); return O
    G=[(42,1707),(34,1696),(27,1689.5),(19.5,1688.5),(13,1692.5),(7,1701),(4.6,1690),(5,1674),(11,1665.5),(19.5,1656.5),(30,1648.5),(42,1645)]; k=lambda a,z:(6+2.6*np.exp(-((a-29)/9)**2))*S01(a,6,21)+np.interp(z,[1660,1672,1690,1703],[16,15.5,12,8.5])*(1-S01(a,6,21)); O=piastra(MF,G,1.95,(27,1674),k,b); O=apri(O[O[:,0]>6.4*1.95]); X,N=MF.at(O[:,1],O[:,0]/1.95,k(O[:,0]/1.95,O[:,1])); b.add(st.sweep(X,N,st.bead(5,3.4,2.6)),HE_)
    G=[(40,1750),(39,1727),(37.5,1704),(36.5,1668),(35,1634),(39,1608),(60,1599),(82,1604),(103,1624),(107,1664),(106,1748)]; k=lambda a,z:2.6+2*np.exp(-((a-58)/12)**2)+13*S01(-np.asarray(z,float),-1668,-1600)**1.3-3.4*S01(a,86,98)*S01(z,1640,1690); O=piastra(MF,G,1.95,(72,1680),k,n,rows=18); t=apri(O[(O[:,1]<1744)&~((O[:,0]>101*1.95)&(O[:,1]>1634))])
    X,N=MF.at(t[:,1],t[:,0]/1.95,k(t[:,0]/1.95,t[:,1])); b.add(st.sweep(X,N,st.bead(8.5,4.6,3.6)),HE_)
    G=st.soft(np.array([(53,1728),(47.5,1700),(46,1664),(45,1636),(48,1621),(61,1613.5),(80,1618),(94,1634),(95,1662),(94,1728)],float)*(1.95,1),[4,8,8,8,6,8,8,8,8,4],3); G=st.even(G,3.,True); X,N=MF.at(G[:,1],G[:,0]/1.95,k(G[:,0]/1.95,G[:,1])); n.add(st.sweep(X,N,st.bead(3.4,2.2,1.6),True),HE_); on=lambda x,y,h:(lambda a,z:MF.at(z,a,k(a,z)+h))(71+np.asarray(x,float)/1.95,1672+np.asarray(y,float)); n.add(intreccio([nodo4(25,.74,45),anello(14)],on,4.6,2.6,1.2,.4),HE_); X,N=on(np.array(0.),np.array(0.),3.8); granato(b,g,X,N,5.6,HE_)
    for a,z in ((44.5,1690),(44.5,1652)): X,N=MF.at(float(z),float(a),k(a,z)); b.add(st.stud(X,N,4.6,4,12),HE_)
    z=np.linspace(1797,1703,18); X,N=HB.at(z,100+0*z,np.interp(z,[1702,1740,1799],[8.,6.4,6.])); b.add(st.sweep(X,N,np.array([(-11,-9),(-11,3.6),(-9.4,5.4),(-7,5.4),(-5.6,3.2),(5.6,3.2),(7,5.4),(9.4,5.4),(11,3.6),(11,-9)],float)),HE_)
    for i,r in ((2,3.6),(8,6.4),(14,3.6)): granato(b,g,X[i]+N[i]*2.6,N[i],r,HE_)
    # nuca: filo d'oro sotto la calotta, fascia incisa a rete coi granati, lama svasata con l'orlo largo
    a=np.linspace(100,260,64); X,N=HB.at(1780+0*a,a,1.); b.add(st.sweep(X,N,st.bead(13,7,4)),HE_,False); z=np.linspace(1780,1698,14)[:,None]; X,N=NF.at(z,a[None],1.8); n.add(st.plate(X,st.normals(X,N),3.),HE_,False); on=lambda x,y,k:NF.at(1738+np.asarray(y,float),180+np.asarray(x,float)/2.05,1.8+k)
    for s in (1,-1):
        for i in range(-7,8): q=np.linspace(-1,1,16); x=i*25.+s*q*33; f_=np.abs(x)<158; [n.add(st.sweep(*on(x[f_],q[f_]*33,0.),st.bead(3.,1.9,1.4)),HE_,False) for _ in (0,) if f_.sum()>3]
    for x in (62.5,-62.5): P,N=on(np.array(x),np.array(0.),1.); granato(b,g,P,N,6.4,HE_,False)
    P,N=on(np.array(0.),np.array(0.),1.); granato(b,g,P,N,8.4,HE_,False,1); a=np.linspace(96,264,68); v=np.linspace(0,1,16)[:,None]; zl=1628+10*((a-180)/84)**2; z=1712+(zl[None]-1712)*v; X,N=NF.at(z,a[None],3.4+2.6*v); n.add(st.plate(X,st.normals(X,N),3.),HE_,False); X,N=NF.at(zl+2,a,5.5); b.add(st.sweep(X,N,st.frame(20,8,4.4,4.)),HE_,False); b.add(st.plait(X,N,9.6,22,2,3.,1.1,False,.95,None,5.2),HE_,False)
    z=np.linspace(1709,1632,16); X,N=NF.at(z,97.2+0*z,3.6+2.6*(1712-z)/74); b.add(st.sweep(X,N,st.bead(8.5,5.6,4)),HE_); X,N=NF.at(np.array(1639.5),np.array(98.4),6.); b.add(st.stud(X,N,11.6,8.5,20),HE_)
    X,N=NF.at(1708+0*a,a,4.2); b.add(st.sweep(X,N,st.bead(6.5,3.6,2.5)),HE_,False); n.done(); b.done(); g.done()
# ---- BRACCIALI: tronco d'acciaio con l'orlo a punta verso il gomito, volute incise, fascia d'oro intrecciata al polso
def bracciali():
    bump=lambda d:np.clip(1-np.abs(((np.asarray(d,float)-90+180)%360)-180)/100,0,1)**1.3; xs=lambda g,d:np.asarray(g,float)-13*bump(d)*np.interp(g,[592,640,700,738],[1,.8,.3,0]); a=np.arange(0,360,5.); x=np.linspace(592,738,28)[:,None]; X,N=VB.at(xs(x,a[None]),a[None],3.); p=Mesh("vambraces","Bracciali","Steel",STEEL); p.add(st.plate(X,st.normals(X,N,True),3.,True),FO)
    b=Mesh("vambraces_gold","Oro dei bracciali","Brass",GOLD); v=Mesh("vambraces_scrolls","Volute dei bracciali","Steel",STEEL2); g=Mesh("vambraces_gems","Granati dei bracciali","Glass",GARNET); a=np.arange(0,360,4.); X,N=VB.at(xs(594.,a),a,2.6); b.add(st.sweep(X,N,st.frame(15,7.4,3.6,4.),True),FO); X,N=VB.at(719.+0*a,a,2.4); b.add(st.sweep(X,N,np.array([(-19,-4),(-19,4.6),(-17.6,7),(-14,7),(-12.6,4.8),(-12,3.4),(12,3.4),(12.6,4.8),(14,7),(17.6,7),(19,4.6),(19,-4)],float),True),FO); X,N=VB.at(719.+0*a,a,2.4); b.add(st.plait(X,N,22,36,3,4.2,1.3,True,.9,None,5.),FO)
    m=.98; on=lambda x,y,k:(lambda d:VB.at(xs(624+np.asarray(x,float),d),d,3.+k))(90+np.asarray(y,float)/m); L=[q-(0,84,0) for q in girali(6,14.,1)]; v.add(stendi(on,L,1.6,2.4,0.),FO); X,N=on(np.array(38.),np.array(0.),0.); b.add(intreccio([st.even(nodo4(17,.74,0)*(1.,1.25),1.5,True)],lambda x,y,k:on(np.asarray(x)+44,y,k),4.2,2.6,1.2,0.),FO); X,N=on(np.array(44.),np.array(0.),1.); granato(b,g,X,N,5.4,FO)
    x=np.linspace(600,700,14); X,N=VB.at(x,270+0*x,2.8); v.add(st.sweep(X,N,st.bead(7,3.6,3)),FO)
    for q in (626,668): X,N=VB.at(float(q),270.,5.); b.add(put3(st.tile(st.soft([(-11,-6),(11,-6),(11,6),(-11,6)],3),[(0,4.6),(.55,4.6),(.66,3),(.76,5),(1,2.4)]),X,N,(0,-1,0)),FO)
    p.done(); b.done(); v.done(); g.done()
# ---- GINOCCHIERE a scudo con le due punte e lo spigolo; schinieri chiusi, lama a V sotto il ginocchio, anello alla caviglia
def ginocchia():
    zc,m=550,1.62; O=np.array([(0,644),(36,622),(60,594),(63,556),(50,516),(25,486),(0,460),(-25,486),(-50,516),(-63,556),(-60,594),(-36,622)],float); kf=lambda d,z:8+11*np.maximum(0,1-np.abs(d)/60)**1.1+4*np.maximum(0,1-np.abs(d)/5)+9*np.exp(-((z-562)/50)**2); at=lambda x,z,k=0.:LK.at(z,np.asarray(x,float)/m,kf(np.asarray(x,float)/m,np.asarray(z,float))+k)
    o=st.even(st.soft(O*(m*.8,1),[4,6,9,12,12,10,4,10,12,12,9,6],4),3.,True); D_=st.disk(o,np.array([0,zc]),rows=18); X,N=at(D_[...,0],D_[...,1]); p=Mesh("knee_guards","Ginocchiere","Steel",STEEL); p.add(st.plate(X,st.normals(X,N,True),3.4,True),KN); p.done(); r=Mesh("knee_gold","Bordi d'oro delle ginocchiere","Brass",GOLD); X,N=at(o[:,0],o[:,1],-1); r.add(st.sweep(X,N,st.frame(13,7,3.4,4),True),KN); v=Mesh("knee_scrolls","Volute delle ginocchiere","Steel",STEEL2)
    i=st.even(st.soft(O*(m*.8*.78,.78)+(0,zc*.22),[3,5,7,9,9,7,3,7,9,9,7,5],4),3.,True); X,N=at(i[:,0],i[:,1]); v.add(st.sweep(X,N,st.bead(3.4,2.,1.6),True),KN)
    for s in (1,-1): v.add(stendi(lambda x,y,k:at(x,y,k),[np.c_[(q[:,0]*math.cos(.22*s)-(q[:,1]-22)*math.sin(.22*s)*1.+s*31),q[:,0]*math.sin(.22*s)+(q[:,1]-22)*math.cos(.22*s)+574,q[:,2]] for q in girali(2,13.5,s)],1.7,2.3,0.),KN)
    g=Mesh("knee_gems","Granati delle ginocchiere","Glass",GARNET); X,N=at(np.array(0.),np.array(548.),0.); granato(r,g,X,N,7.,KN,True,1); v.done(); g.done()
    T=fili("trousers"); K=fuori(T[(T[:,:,0]>0).all(1)],LK,536,588,4.,5.,24.) if T is not None else lambda t,d:0*np.asarray(d,float)+8; d=np.arange(28,333,4.); z=562-5*np.cos(np.radians(d)); X,N=LK.at(z,d,np.maximum(K(z-8,d),np.maximum(K(z,d),K(z+8,d)))+.6); s=Mesh("knee_straps","Cinturini delle ginocchiere","Leather",BROWN2); s.add(st.sweep(X,N,np.array([(-10,-2.4),(-10,2.4),(-8.8,3.6),(8.8,3.6),(10,2.4),(10,-2.4)],float)),KN); s.done(); B,M=(q[3:-3:6] for q in LK.at(z,d,np.maximum(K(z-8,d),np.maximum(K(z,d),K(z+8,d)))+60)); LOW.append(dict(piece="knee_straps",kind="band",half=10,closed=False,pair=True,rays=[r2([x,-n,(0,0,1)]) for x,n in zip(B,M)]))
    for q in (62,298): i=int(np.argmin(np.abs(d-q))); r.add(st.stud(X[i]+N[i]*3,N[i],6.4,5,14),KN)
    r.done()
def schinieri():
    kg=lambda d:3.4+7.5*np.maximum(0,1-np.abs(d)/26)**1.15; q=lambda a:((np.asarray(a,float)+180)%360)-180; ft=lambda a:S01(np.abs(q(a)),74,104); zt=lambda a:463-17*ft(a); zl=lambda a:np.where(np.abs(q(a))<=60,150-24*(np.abs(q(a))/60)**1.6,126-4*np.cos(np.radians(a))); kk=lambda a,z:np.where(np.abs(q(a))<=60,kg(q(a)),3.4)+3.*S01(np.asarray(z,float),400,463)*ft(a)
    a=np.arange(0,360,4.); v=np.linspace(0,1,46)[:,None]; z=zt(a)[None]+(zl(a)-zt(a))[None]*v; X,N=GVT.at(z,a[None],kk(a[None],z)); g=Mesh("shin_guards","Schinieri","Steel",STEEL); g.add(st.plate(X,st.normals(X,N,True),3.,True),SH); b=Mesh("shin_gold","Oro degli schinieri","Brass",GOLD); d=np.linspace(-85,85,69); lo=436-34*np.clip(1-np.abs(d)/66,0,1); v=np.linspace(0,1,9)[:,None]; z=465+(lo[None]-465)*v; X,N=GVT.at(z,d[None],kg(d)[None]+3.4+1.4*v); g.add(st.plate(X,st.normals(X,N),3.),SH)
    X,N=GVT.at(lo,d,kg(d)+4.2); b.add(st.sweep(X,N,st.frame(13,6.4,3.2,3.6)),SH); X,N=GVT.at(464.+0*d,d,kg(d)+2.8); b.add(st.sweep(X,N,st.bead(8.5,5,4)),SH); a=np.arange(72,289,6.); X,N=GVT.at(zt(a)-2,a,kk(a,460.)); b.add(st.sweep(X,N,st.frame(14,6.4,3.4,4)),SH)
    a=np.arange(0,360,4.); X,N=GVT.at(zl(a)+4,a,np.where(np.abs(q(a))<=60,kg(q(a))*.8,3.)); b.add(st.sweep(X,N,st.frame(14,6.4,3.4,4.6),True),SH)
    for s in (90,270):
        z=np.linspace(440,140,24); X,N=GVT.at(z,s+0*z,2.6); g.add(st.sweep(X,N,st.bead(8,4,3)),SH)
        for z in (410,340,270,200): X,N=GVT.at(float(z),float(s),5.6); b.add(st.stud(X,N,4.6,4.2,12),SH)
    g.done(); b.done(); a=np.arange(78,283,5.); z=np.linspace(471,440,8)[:,None]; X,N=GVT.at(z+0*a[None],a[None],np.interp(z,[440,452,471],[-1.,1.6,4.6])); c=Mesh("shin_cuff","Risvolto di cuoio dietro il ginocchio","Leather",BROWN); c.add(st.plate(X,st.normals(X,N),4.),SH); c.done(); a=np.linspace(78,280,7); X,N=GVT.at(np.array([[472.],[439.]])+0*a,a[None]+np.zeros((2,1)),np.array([[5.2],[-.6]])); bassa_griglia("shin_cuff",X,N,steso(X),SH)
def piede():                                                                 # due lame d'acciaio sul collo del piede, posate sullo stivale vero (secondo giro)
    FT=st.Tube([(50,169,25,114,138),(60,169,25,114,136),(88,170,25,116,120),(112,170,25,124,112),(136,170,25,124,96),(160,169.5,25,121,80),(172,169,25,116,71),(184,168,25,106,61),(196,167,25,94,50),(208,167,25,74,35),(216,167,25,50,24)],"x"); W3=lambda P:np.stack([P[...,1],-P[...,0],P[...,2]],-1); T=fili("boots"); K=fuori(T[(T[:,:,0]>0).all(1)][:,:,[1,0,2]]*(-1,1,1),FT,56,212,6.,5.,13.) if T is not None else lambda t,d:0*np.asarray(d,float)+6
    V=Mesh("boot_plates","Lame sul collo del piede","Steel",STEEL); E=Mesh("boot_gold","Bordi d'oro degli stivali","Brass",GOLD); u=np.linspace(-1,1,41)
    for t0,t1,w,k0,k1,b_ in ((100,158,66,1.,3.4,{"B-foot.L":.55,"B-toe.L":.45}),(59,120,70,1.6,5.4,{"B-foot.L":1})):
        v=np.linspace(0,1,18)[:,None]; d=90+u[None]*w; tip=(t1-t0)*.4*(1-np.abs(u[None])**1.2); back=6*np.abs(u[None])**2; t=(t0+back)+((t1-(t1-t0)*.4+tip)-(t0+back))*v; k=k0+(k1-k0)*v+1.8*np.exp(-((d-90)/7)**2); X,N=FT.at(t,d,K(t,d)+k); X,N=W3(X),W3(N); V.add(st.plate(X,st.normals(X,N),2.6),b_); q=X[-1]; m=st.normals(X,N)[-1]; E.add(st.sweep(q,m,st.bead(7.5,3.6,3.2)),b_)
    V.done(); E.done()
# ---- DETTAGLI IN PIÙ, pezzi a parte (extra_…): si vedono con e senza
def extra():
    D_=drago.pezzi(Q("DTS",2.6),9.,((40,31,60),(22,40,79),(-2,49,97),(-30,56,109),(-60,58,113))); m=Mesh("extra_crest","In più: testa di drago sulla fronte dell'elmo","Brass",GOLD); g=Mesh("extra_crest_eyes","In più: occhi della testa di drago","Glass",GARNET); (p,q),(n,_)=dome(np.array([31.,17.]),np.array([0.,0.]),np.array([13.,15.])); F=st.unit(q-p); U=st.unit(n-F*(n@F)); M=np.stack([F,np.cross(U,F),U]); su=lambda T:p+(T-(95.,0,14.))*.36@M
    m.add(su(np.concatenate([D_[k] for k in ("testa","squame","corna","spine","denti")])),HE_,False); g.add(su(D_["occhi"]),HE_,False); m.done(); g.done(); L=drago.leggera(9.,((40,31,60),(22,40,79),(-2,49,97),(-30,56,109),(-60,58,113)),False); [lowmesh("extra_crest",su(v),f,np.asarray(u)*.36,HE_,False,i) for i,(v,f,u) in enumerate(L["testa"])]; [lowmesh("extra_crest",su(v),f,np.asarray(u)*.36,HE_,False,2+i) for i,k in enumerate(("corna","creste")) for v,f,u in L[k]]
    # nodo d'oro su ogni lato della calotta, dentro due fili che seguono la costa
    m=Mesh("extra_dome","In più: nodi d'oro sulla calotta","Brass",GOLD); g=Mesh("extra_dome_gems","In più: granati della calotta","Glass",GARNET); e0=46.; on=lambda x,y,k:(lambda d:dome(*(lambda q:(np.degrees(np.arcsin(q[...,2].clip(-1,1))),np.degrees(np.arctan2(q[...,0],-q[...,1]))))(d),np.asarray(k,float)))((lambda x,y:st.unit(np.stack([math.cos(math.radians(e0))-math.sin(math.radians(e0))*y,x,math.sin(math.radians(e0))+math.cos(math.radians(e0))*y],-1)))(np.asarray(x,float)/124,np.asarray(y,float)/124))
    m.add(intreccio([nodo4(40,.74,45),anello(22.5)],on,6.6,3.2,1.6,.2),HE_); X,N=on(np.array(0.),np.array(0.),1.4); granato(m,g,X,N,7.4,HE_,True,1)
    for q in (0,1,2,3): c,s=[(1,0),(0,1),(-1,0),(0,-1)][q]; m.add(foglia(on,[(c*27,s*27),(c*38,s*38),(c*50,s*50)],11,3.6,.2),HE_)
    m.done(); g.done()
    # intarsi d'oro: costa intrecciata sugli schinieri, anelli sui bracciali, grani sulle lame delle spalle
    m=Mesh("extra_inlay","In più: intarsi d'oro","Brass",GOLD); g=Mesh("extra_inlay_gems","In più: granati degli schinieri","Glass",GARNET); kg=lambda d:3.4+7.5*np.maximum(0,1-np.abs(d)/26)**1.15
    z=np.linspace(408,152,60); X,N=GVT.at(z,0*z,kg(0.)+.2); u=np.linspace(1,.68,60); m.add(st.sweep(X,N,np.array([(-12,-8),(-12,2.4),(-10.6,4.4),(-8.4,4.4),(-7.2,2.4),(7.2,2.4),(8.4,4.4),(10.6,4.4),(12,2.4),(12,-8)],float),False,u),SH); m.add(st.plait(X[2:-2],N[2:-2],11.5,25,2,3.8,1.3,False,.9,None,4.4),SH)
    for z,r in ((408,7.),(152,4.6)): X,N=GVT.at(float(z),0.,float(kg(0.))+3.4); granato(m,g,X,N,r,SH,True,int(r>5))
    g.done()
    for x in (664,686): a=np.arange(0,360,4.); X,N=VB.at(x+0*a,a,3.2); m.add(st.sweep(X,N,st.bead(4.6,2.2,1.8),True),FO)
    for i in (0,1):
        for d in np.linspace(-20,200,34): P_,N=lama(i,orlo(LAME[i][2],d)-13.,float(d),.5); m.add(largo(st.ball(P_,2.6,7)),arm(LAME[i][4]))
    m.done()
    # ricami: fascia rossa con la treccia d'oro sulle maniche, fili d'oro sull'orlo (posati sulla tunica vera, secondo giro)
    T=fili("coat"); r=Mesh("extra_bands","In più: fasce rosse delle maniche","Wool",RED); m=Mesh("extra_embroidery","In più: ricami d'oro","Brass",GOLD); TS=st.Tube(SL,"x"); K=fuori(T,TS,470,572,3.,4.) if T is not None else lambda t,d:0*np.asarray(d,float)+4; a=np.arange(0,360,3.); x=np.linspace(498,540,9)[:,None]
    X,N=TS.at(x+0*a[None],a[None],K(x,a[None])+1.4-1.6*np.abs((x-519)/21)**4); r.add(st.plate(X,st.normals(X,N,True),2.8,True),None); on=lambda x,d,k=1.6:TS.at(x,d,K(x,d)+k)
    for x in (500.,538.): X,N=on(x+0*a,a); m.add(st.rope(X,N,4.6,13,2,True,6,3.),None)
    X,N=on(519.+0*a,a,1.); m.add(st.plait(X,N,20,34,3,3.6,1.1,True,.9,2.4,.9),None); HT=st.Tube(TW); z0=TW[0][0]; K2=fuori(T,HT,z0+2,z0+34,4.,3.) if T is not None else lambda t,d:0*np.asarray(d,float)+6; a=np.arange(0,360,1.6)
    for z in (z0+7.5,z0+28.5): X,N=HT.at(z+0*a,a,K2(z,a)+2.); m.add(st.rope(X,N,4.6,13,2,True,6,3.4),{"skirt":1},False)
    r.done(); m.done()
# ---- TUTTO
corazza(); stemma(); collare(); spalle(); spallacci(); disco(); cintura(); gonna(); fascia(); elmo(); bracciali(); ginocchia(); schinieri(); piede(); tunica(); extra()
WOOL,LEA,LEA2="#43241f",BROWN2,BROWN
n_=len(LOW)
for q,fn_ in ((("trousers","waist"),gambe),): ONLY=q; fn_()
del LOW[n_:]                                                                  # il cinturino del corvo: qui sta altrove
LEA,LEA2="#5a3826","#432b1f"
for q,fn_ in ((("boots","soles"),piedi),): ONLY=q; fn_()
LEA,LEA2="#2b2a2c","#383638"
for q,fn_ in ((("gloves","glove_pads"),mani),): ONLY=q; fn_()
exec(compile(rsrc[rsrc.index("ONLY=None; WAIT"):].replace("Outfit del corvo, acciaio e bronzo","Outfit dello jarl, acciaio e oro").replace("Bronzo o argento sui bordi","Oro o argento sui bordi").replace("2026-12-24T15:39:23Z","2026-12-25T09:00:00Z"),GR,"exec"))
