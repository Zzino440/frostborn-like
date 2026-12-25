# Testa di drago a tutto tondo, da posare su spalle, elmi e fibbie: cranio dalle sezioni, mandibola aperta quanto si vuole, squame, corna, creste, denti e lingua come forme nette a parte. Solo numpy, mm. La usa gen_jarl.py
#   pezzi(passo,apre,corna)     dizionario nome -> triangoli: testa, squame, corna, spine, denti, bocca, occhi, pupille. Muso verso +X, alto +Z, nuca a X 0, punta del naso a 207; CERN = cerniera della mascella
#   leggera(apre,corna,fine)    la stessa testa per il gioco, 521 triangoli (fine=False: 194), con la mezza faccia già stesa in piano
#   squama(on,u,v,L,W,verso)    una squama a foglia con la costa, posata su una superficie on(u, v, mm in fuori) -> punti, normali
#   spina, corno, dente         punte a costola, corna con gli anelli, denti ricurvi
import numpy as np
import steel as st
from carve import Carve
S01=lambda x,a,b_:(lambda t:t*t*(3-2*t))(np.clip((np.asarray(x,float)-a)/(b_-a),0,1))
# ---- FORMA: linee del cranio dalla cima al palato, lette alle stazioni CX: (mezza larghezza, altezza); DZ = quanto ondeggia il labbro
CX=[0,20,42,60,76,92,108,128,150,170,186,197,203,205.5]
CR=[[(0,50),(0,60),(0,66),(0,67),(0,63),(0,53),(0,44.5),(0,40),(0,37.5),(0,38.5),(0,42),(0,33.5),(0,21.5),(0,9)],
    [(12,49),(14,59),(15,65),(16,67),(17,64),(14,54),(10,45),(8.5,40.5),(8,38),(8.5,39.5),(9.5,43),(7,34),(4.4,21.5),(1.6,9)],
    [(26,45),(30,55),(33,62),(35,65),(35,63),(28.5,54),(19,43.5),(15,37.5),(14,35),(14.5,36.5),(16.5,39.5),(10.8,31),(6.8,19.6),(2.4,8.4)],
    [(34,38),(37,46),(38,51),(36,53),(33.5,53),(27.5,47),(21,39),(17.5,33),(16.5,30),(17,31),(19.5,32),(12.6,24.6),(8,16),(2.7,7.6)],
    [(39,28),(41,34),(40,39),(35.5,41),(33,41),(28.5,37),(22.5,31.5),(19.5,25.5),(18.5,22.5),(19,23),(20.5,24),(13.4,18.6),(8.6,12),(2.9,6.6)],
    [(42,16),(44,21),(44,26),(42,28.5),(38.5,28.5),(32.5,26),(25.5,22),(21.5,17.5),(20.5,15),(21,15),(21.5,16),(14.2,12.4),(9.2,8),(3,5.2)],
    [(43,4),(46,8),(47,13),(45,15.5),(41.5,16),(36,14),(30,11.5),(26.5,9),(25.5,7.5),(25,7.5),(23.5,8),(14.8,6.5),(9.2,5),(3.2,4)],
    [(41,-10),(44,-8),(44,-3),(42,1),(39.5,2.4),(36,2.8),(32,2.4),(28.5,1.4),(27,.4),(26,.2),(23.8,-.6),(15,-2.6),(9.2,-3.8),(3.2,0)],
    [(34,-16),(38,-13),(39.5,-6),(38.5,-2.5),(36.5,-1.2),(33,-.8),(29,-1.2),(25.5,-2.2),(24,-3.2),(23,-3.4),(21,-4.2),(13,-6.4),(7.6,-7.4),(2.7,-2)],
    [(24,-16),(30,-10),(33,-1),(32,3),(30,4.4),(27,4.8),(23,4.4),(20,3.6),(18.5,3),(17.5,2.6),(16,1.6),(9.8,-1.4),(5.8,-4.4),(1.9,-1)],
    [(0,-16),(0,-8),(0,3),(0,8),(0,10),(0,10),(0,9.5),(0,9),(0,8),(0,7),(0,4.6),(0,.6),(0,-3.6),(0,0)]]
DZ=[0,0,3.5,5.5,5,3,.4,-3,-3.4,.8,2.4,-1.5,-4.5,-4.5]
CR=[[(y,z+f*d) for (y,z),d in zip(L,DZ)] for L,f in zip(CR,(0,0,0,0,.1,.3,.7,1,1,.8,.5))]
# mandibola nel suo riferimento: cerniera a 0, mento a 166, gengiva a quota 0
MX=[-14,0,20,45,75,105,130,148,159,165,167]
MB=[[(0,-4),(0,-4),(0,-5),(0,-6),(0,-7),(0,-7),(0,-6),(0,-4),(0,-2),(0,-2),(0,-5)],
    [(24,-2),(28,-1),(28,-2),(25,-2.6),(21.5,-3),(18.5,-3),(16,-2.4),(12,-.6),(7.5,.8),(3.6,.6),(1.5,-4.4)],
    [(32,0),(35,1),(34.5,.8),(31.5,.4),(27.6,.2),(24.4,.6),(21.4,1.6),(16.6,3.4),(10.8,4.6),(5.4,3.8),(2,-4)],
    [(36,-6),(38.6,-5),(37.8,-5),(34.6,-5),(30.4,-5),(27,-4.6),(24,-4),(18.8,-2.6),(12.6,-1.6),(6.6,-1.8),(2.4,-5.4)],
    [(37,-15),(39,-14),(37.8,-12.6),(34.2,-11.4),(29.8,-10.8),(26.4,-10.6),(23.6,-10.6),(18.8,-10.4),(12.8,-9.6),(6.8,-8.6),(2.4,-7.6)],
    [(32,-25),(33,-25),(31.6,-22.5),(28,-18.6),(24,-15.4),(20.8,-14.8),(18.6,-16.8),(15,-20),(10.2,-19.6),(5.4,-15.6),(2,-9.6)],
    [(0,-26),(0,-26),(0,-23),(0,-18.4),(0,-15),(0,-14.4),(0,-16.8),(0,-21),(0,-21),(0,-16.4),(0,-10)]]
CERN=(30.,0.,-11.)                                                           # cerniera della mandibola nel cranio
def giu(P,apre):                                                             # punti della mandibola -> riferimento del cranio, bocca aperta di tanti gradi
    P=np.asarray(P,float); a=np.radians(apre); X,Z=P[...,0],P[...,2]; return np.stack([CERN[0]+X*np.cos(a)+Z*np.sin(a),P[...,1],CERN[2]-X*np.sin(a)+Z*np.cos(a)],-1)
class Mezza(Carve):
    """scultura simmetrica: si lavora solo sulla metà Y >= 0, la mesh esce intera"""
    def __init__(s,lo,hi,step): Carve.__init__(s,(lo[0],0,lo[2]),hi,step)
    def sezioni(s,X,L):                                                      # corpo dalle sezioni: L[linea][stazione] = (y, z); negativo dentro
        A=np.array(L,float); q=np.linspace(0,1,len(X)); D=st.cr(np.concatenate([np.array(X,float)[:,None],np.moveaxis(A,0,1).reshape(len(X),-1)],1),14); x=np.maximum.accumulate(D[:,0]); V=D[:,1:].reshape(len(D),-1,2); Y,Z=np.meshgrid(s.ax[1],s.ax[2],indexing="ij")
        for i,xx in enumerate(s.ax[0]):
            c=np.clip(xx,x[0],x[-1]); v=np.stack([[np.interp(c,x,V[:,j,k]) for k in (0,1)] for j in range(V.shape[1])]); O=st.cr(np.r_[v,(v[1:-1]*(-1,1))[::-1]],7,True); o=np.full(Y.shape,1e9); m=np.zeros(Y.shape,bool)
            for a,b in zip(O,np.roll(O,-1,0)):
                w=b-a; t=(((Y-a[0])*w[0]+(Z-a[1])*w[1])/max(1e-9,w@w)).clip(0,1); o=np.minimum(o,np.hypot(Y-a[0]-t*w[0],Z-a[1]-t*w[1]))
                if a[1]!=b[1]: m^=((a[1]>Z)!=(b[1]>Z))&(Y<(b[0]-a[0])*(Z-a[1])/(b[1]-a[1])+a[0])
            f=np.where(m,-o,o); e=abs(xx-c); s.F[i]=f if e==0 else np.hypot(np.maximum(f,0),e)
        return s.regola()
    def regola(s):                                                           # rimette la griglia in millimetri veri vicino alla superficie
        g=np.gradient(np.concatenate([s.F[:,2:0:-1],s.F],1),s.h); g=np.sqrt(sum(q[:,2:]**2 for q in g)); s.F=(s.F/np.clip(g,.45,3)).astype(np.float32); return s
    def due(s,f,op,k):                                                       # la stessa forma anche specchiata: conta solo vicino alla mezzeria
        for m in (1,-1): op(f(m),k)
        return s
    def tubo(s,P,w,h=None,k=5.,op=None,N=None,**o): P=np.array(P,float); o.setdefault('n',max(4,int(np.ceil(np.linalg.norm(np.diff(P,axis=0),axis=1).max()/1.5)))); N=None if N is None else np.array(N,float); return s.due(lambda m:s.limb(P*(1,m,1),w,h,None if N is None else N*(1,m,1),**o),op or s.add,k)
    def uovo(s,c,r,k=5.,op=None,assi=None): A=np.eye(3) if assi is None else np.array(assi,float); return s.due(lambda m:s.ball(np.array(c,float)*(1,m,1),r,A*(1,m,1)),op or s.add,k)
    def segno(s,P,r,by): return s.due(lambda m:(np.array(P,float)*(1,m,1),),lambda f,k:s.line(f[0],r,by),0)
    def intera(s):                                                           # la mesh dei due lati; la griglia resta a metà, così si può ancora misurare
        c=Carve.__new__(Carve); c.h=s.h; c.F=np.concatenate([s.F[:,:0:-1],s.F],1); c.lo=s.lo-np.array([0,(s.F.shape[1]-1)*s.h,0]); return c.mesh()
# labbri: (lungo il muso, mezza larghezza, altezza)
lab_su=[(206,3.6,-7.4),(200,11,-4.6),(190,19.4,.8),(172,25.2,3.2),(150,26.6,-1.4),(128,28.4,0),(108,32.2,4.2),(92,36.4,7.4),(76,40.2,8.6),(60,43.2,7.6),(47,45.2,3),(37,46,-4)]
lab_giu=[(164,4,4.2),(158,11,4.4),(147,17,3.2),(130,22,1.8),(105,25.2,.8),(75,28.6,.4),(45,32.6,.6),(22,35.4,.6),(4,36,.4)]
def cranio(step=1.1):
    c=Mezza((-10,0,-34),(214,60,86),step).sezioni(CX,CR); U,Z_=c.add,c.cut
    # arcata: cornice spessa e squadrata che sporge sull'occhio e scende verso il naso
    c.tubo([(114,15,43),(102,24,51.5),(88,32.5,59.5),(72,38,65),(55,40,67),(40,38.5,66)],[2.6,4.8,6.4,7.2,6.8,5],[3,4.4,5.4,6.2,6.2,5],4.,N=[(0,.5,1)]*6,p=2.7)
    # orbita, zigomo che scappa all'indietro, incavo sotto lo zigomo, muscolo della mascella
    c.uovo((78,41,46.5),(17,9.5,9),3.,Z_,assi=[(.94,-.12,-.30),(.1,1,0),(.3,0,.95)])
    c.tubo([(112,26,22),(96,34.5,25),(78,42,26.5),(60,46.5,25.5),(42,49.5,21.5),(24,49,15)],[2.4,4.4,5.8,6.4,6.4,4.6],[2.4,4.2,5.2,5.8,5.8,4.4],5.)
    c.tubo([(120,28,17),(102,36.5,16),(84,43,15.5),(66,47.5,14),(50,49.5,10)],[2,3.6,4.4,4.2,2.4],None,4.,Z_)
    c.uovo((22,35,-7),(28,12.5,20),12.,U,assi=[(.94,0,-.34),(0,1,0),(.34,0,.94)])
    # palpebre a mandorla: l'angolo davanti scende verso il naso
    c.tubo([(100,28.5,40),(92,34.5,49),(80,38.5,54),(68,40,53),(59,41,47)],[1.4,2.6,3,2.8,1.6],None,1.6); c.tubo([(100,28.5,40),(92,34.5,38.6),(80,39.5,38.4),(68,41.5,41.5),(59,41,47)],[1.4,2.4,2.8,2.6,1.6],None,1.6)
    # narice: rigonfio, buco a virgola, orlo che si arriccia indietro sul muso
    c.uovo((181,15.5,33.5),(15,7.6,8.8),6.,U); c.tubo([(194,16.5,30),(187,22,34),(178,23.4,34.4),(171,22,32)],[2.4,4.2,3.6,1.4],None,1.,Z_)
    c.tubo([(198,11.5,24.5),(192.5,17.6,25.6),(183,23,26.8),(171,23.4,29.6),(165.5,20.4,37),(172,16.5,43.4),(185,12.6,44)],[1.2,2.4,3,3,3,2.8,1.4],None,1.6)
    # labbro: cordone lungo il bordo, con un solco sopra; becco in punta che scende
    c.tubo(lab_su,[3,3.4,3.4,3.3,3.3,3.4,3.5,3.6,3.6,3.4,3,2],None,2.2); c.segno([(x,y-.4,z+5.8) for x,y,z in lab_su[2:10]],2.4,-1.6); c.tubo([(188,0,33),(199,0,19),(207,0,4),(207,0,-9)],[4.4,5,4.6,1.4],[4,4.6,4.4,1.4],5.)
    return c
def mandibola(step=1.1):
    c=Mezza((-22,0,-34),(174,48,14),step).sezioni(MX,MB)
    c.tubo(lab_giu,[2.4,3,3.1,3.,3.,3.1,3.2,3,2.4],None,2.); c.segno([(x,y+2.4,z-5.8) for x,y,z in lab_giu[1:8]],2.2,-1.4)
    c.tubo([(-2,34,-20),(20,32.4,-18.6),(45,28.8,-16),(75,24.6,-14),(105,21.4,-13.6),(132,18.8,-16),(150,14.4,-19),(161,7,-17)],[2.6,3,3,3,3,3.2,3.2,2.6],None,3.)      # spigolo sotto la mascella
    return c
def testa(step=1.1,apre=23.):                                                        # cranio e mandibola in una scultura sola, sfumati solo alla cerniera
    k=cranio(step); m=mandibola(step); c=Mezza((-26,0,-102),(214,60,86),step); a=np.radians(apre); X,Z=np.meshgrid(c.ax[0],c.ax[2],indexing="ij"); u,v=X-CERN[0],Z-CERN[2]
    def leggi(q,X,Z):                                                        # campo di un'altra griglia (stesse Y) in punti qualunque del piano X, Z
        i,j=(X-q.lo[0])/q.h,(Z-q.lo[2])/q.h; ok=(i>=0)&(j>=0)&(i<q.n[0]-1)&(j<q.n[2]-1); i0,j0=np.clip(i.astype(int),0,q.n[0]-2),np.clip(j.astype(int),0,q.n[2]-2); fi,fj=(i-i0)[:,None,:],(j-j0)[:,None,:]; F=np.moveaxis(q.F,1,2); G=lambda a,b:np.moveaxis(F[i0+a,j0+b],2,1)
        o=(G(0,0)*(1-fi)+G(1,0)*fi)*(1-fj)+(G(0,1)*(1-fi)+G(1,1)*fi)*fj; r=np.full(c.F.shape,60.,np.float32); n=min(o.shape[1],r.shape[1]); r[:,:n]=np.where(ok[:,None,:],o[:,:n],60.); return r
    A=leggi(k,X,Z); B=leggi(m,u*np.cos(a)-v*np.sin(a),u*np.sin(a)+v*np.cos(a)); q=(.6+11*(1-S01(c.ax[0],34,62)))[:,None,None]; h=np.clip(.5+.5*(B-A)/q,0,1); c.F=(B*(1-h)+A*h-q*h*(1-h)).astype(np.float32)
    P=[(56,42.5,3),(49,41,-8),(50,38.4,-19)]; c.tubo(P,[3.4,3,3.4],[5,5,5],5.,N=[(1,0,0)]*3)      # piega all'angolo della bocca
    return c
PROFILO=lambda w,h:np.array([(-w,0),(-.44*w,.36*h),(0,h),(.44*w,.36*h),(w,0),(.4*w,-.34*h),(-.4*w,-.34*h)])
LAMA=lambda w,h:np.array([(-w,0),(-.42*w,.5*h),(0,h),(.42*w,.5*h),(w,0),(.42*w,-.5*h),(0,-h),(-.42*w,-.5*h)])
def spina(B,T,N,w,h,piega=(0,0,0),n=11,pancia=.12,prof=PROFILO):              # punta a costola: da B a T, larga 2w alla base, alta h; N = da che parte sta la costola; piega = quanto si incurva a metà
    B,T,N=(np.asarray(q,float) for q in (B,T,N)); u=np.linspace(0,1,n)[:,None]; M=(B+T)/2+np.asarray(piega,float)*2; P=(1-u)**2*B+2*u*(1-u)*M+u*u*T; k=((1-u[:,0])**.88+pancia*np.sin(np.pi*u[:,0])**1.5).clip(.035); return st.sweep(P,np.tile(N,(n,1)),prof(w,h),wide=k,high=k)
def corno(L,r,anelli=9,n=60,giro=14):                                        # corno per i punti L: si assottiglia, con gli anelli nella prima metà
    P=st.even(st.cr(np.array(L,float),16),1.); P=P[np.linspace(0,len(P)-1,n).round().astype(int)]; u=np.linspace(0,1,n); a=u*anelli*1.55; t=a-np.floor(a); k=((1-u)**.8*(1+.10*(1-t)*(1-S01(u,.5,.68)))+.0).clip(.03)*r; N=np.tile([0,0,1.],(n,1)); return st.sweep(P,N,st.circ(1.,giro),wide=k,high=k)
def dente(B,D,L,r,piega=(-.16,0,0),n=7):
    B,D=np.asarray(B,float),st.unit(np.asarray(D,float)); u=np.linspace(0,1,n)[:,None]; P=B-D*r*.8+(D*(L+r*.8))*u+np.asarray(piega,float)*L*u*u; k=((1-u[:,0])**.8).clip(.07); return st.sweep(P,np.tile([1.,0,0],(n,1)),st.circ(r,8),wide=k,high=k)
def riga(L,x): L=np.array(sorted(L),float); return np.array([np.interp(x,L[:,0],L[:,k]) for k in (1,2)])
class Campo(st.Form):                                                        # la testa già scolpita come superficie: hit(da dentro, verso, mm in fuori)
    def __init__(s,c): s.c=c
    def f(s,P):
        c=s.c; q=[(P[...,0]-c.lo[0])/c.h,np.abs(P[...,1])/c.h,(P[...,2]-c.lo[2])/c.h]; ok=np.all([(a>=0)&(a<n-1) for a,n in zip(q,c.n)],0); i=[np.clip(a.astype(int),0,n-2) for a,n in zip(q,c.n)]; u=[np.clip(a-b,0,1) for a,b in zip(q,i)]; o=0
        for a in (0,1):
            for b in (0,1):
                for d in (0,1): o=o+c.F[i[0]+a,i[1]+b,i[2]+d]*np.abs(1-a-u[0])*np.abs(1-b-u[1])*np.abs(1-d-u[2])
        return np.where(ok,o,60.)
    def lato(s,x,z,k=0.): x,z,k=np.broadcast_arrays(*(np.asarray(q,float) for q in (x,z,k))); return s.hit(np.stack([x,0*x,z],-1),(0,1.,0),k,70.,2.)
    def sopra(s,x,y,k=0.): x,y,k=np.broadcast_arrays(*(np.asarray(q,float) for q in (x,y,k))); return s.hit(np.stack([x,y,0*x+12.],-1),(0,0,1.),k,90.,2.)
def squama(on,u,v,L,W,verso=(-1.,0.),alza=(.2,3.2),costa=1.3,th=1.8,r=8,c=7,spalla=.62):
    """squama a foglia posata su on(u, v, mm in fuori): radice in u, v, lunga L verso la punta, larga W; la punta si alza, la costa sta in mezzo"""
    a=np.linspace(0,1,r)[:,None]; s=np.linspace(-1,1,c)[None]; w=(1-a**2.4).clip(.0016)**.72*(spalla+(1-spalla)*np.sin(np.minimum(1,a/.4)*np.pi/2)); d=np.array(verso,float)/np.hypot(*verso); x,y=L*a+0*s,W/2*w*s; k=alza[0]+alza[1]*a**1.2+costa*(1-np.abs(s))*np.sin(np.pi*np.clip(a*.86+.14,0,1))**.6-.5*s*s; X,N=on(u+d[0]*x-d[1]*y,v+d[1]*x+d[0]*y,k); return st.plate(X,st.normals(X,N),th)
def pezzi(step=1.1,apre=23.,corna=((40,31,60),(25,42,81),(6,56,101),(-13,71,118),(-28,88,128))):
    c=testa(step,apre); K=Campo(c); A=[c.intera()]; O=[]; D=[]; C=[]; B=[]; Sq=[]; e=(1,-1); g_=lambda P:giu(P,apre)
    sp=lambda T:[T,(T*(1,-1,1))[:,::-1]]                                     # anche sul fianco destro
    # piastre a V dalla narice alla fronte, ognuna sopra quella dietro
    for i,x in enumerate(np.linspace(170,62,10)):
        b=np.interp(x,[56,66,78,92,108,128,180],[14,20,22,18.5,12.5,10,9.4]); L,V=11.,np.interp(x,[60,120,180],[9,7,5]); a=np.linspace(0,1,7)[:,None]; s=np.linspace(-1,1,15)[None]; X,N=K.sopra(x+4-a*(L+V*(1-np.abs(s)**1.25)),b*s*(1-.10*a),(.4+3.3*a**1.1+1.3*(1-np.abs(s))-.8*s**4)); Sq.append(st.plate(X,st.normals(X,N),2.))
    # squame dietro l'occhio, sulla guancia e sul muscolo della mascella
    for i,x in enumerate(np.arange(57,0,-9.)):
        for z in np.arange(-40+(i%2)*5.,64,10.):
            if z<(16 if x>50 else 9 if x>40 else -31) or z>np.interp(x,[0,30,57],[54,56,40]): continue
            q=squama(K.lato,x,z,14.5,11.6,(-1,.10*(z-14)/40),(.3,3.4)); Sq+=sp(q) if q[...,1].min()>3 else []      # dietro la nuca il fianco finisce
    for i,x in enumerate(np.arange(50,-6,-10.)):                              # nuca e fronte dietro le piastre
        for y in np.arange((i%2)*6.,30,12.): q=squama(K.sopra,x,y,15.5,13.,(-1,.1*y/20),(.3,3.4)); Sq+=[q] if y==0 else sp(q)
    # ricciolo norreno sul fianco del muso: parte dallo zigomo, corre sul labbro e si arrotola dietro la narice
    w=np.linspace(0,1,34); g=-1.75+w*1.55*2*np.pi; R=8.8*(1-.80*w); q=np.r_[st.cr(np.array([(104,20.5),(118,15.5),(134,11.5),(148,12.4)],float),8)[:-1],np.c_[152.5+R*np.cos(g),21.2+R*np.sin(g)]]; q=st.even(q,1.2); n=len(q); X,N=K.lato(q[:,0],q[:,1],.5); k=np.interp(np.linspace(0,1,n),[0,.12,.5,.9,1],[.25,.8,1,.8,.6]); A+=sp(st.sweep(X,N,st.circ(2.3,10),wide=k,high=k)); X,N=K.lato(np.array(152.5),np.array(21.2),.6); A+=sp(st.ball(X,2.7,12))
    for s in e:
        for x,L,r in ((201.4,8,2.3),(196.4,12,2.9),(187.5,27,4.8),(177.5,11,3),(168,13,3.2),(158,16,3.5),(147,18,3.8),(135.5,15,3.5),(124.5,12,3.1),(114,10,2.8),(104,9,2.6),(94,8,2.4),(84.5,7,2.2)): y,z=riga(lab_su,x); D.append(dente((x,s*(y-3.4),z-1.4),(.05,s*.10,-1),L,r))
        for x,L,r in ((160.5,10,2.5),(151.5,21,4.2),(141,9,2.7),(130.5,11,2.9),(119.5,13,3.2),(108,11,2.9),(97,9,2.6),(86.5,8,2.4),(76.5,7,2.2)): y,z=riga(lab_giu,x); q=dente((x,s*(y-3.2),z+1.4),(.05,s*.12,1),L,r); D.append(g_(q))
        C.append(corno([(x,s*y,z) for x,y,z in corna],13,9)); g=np.arange(0,360,20.)*np.pi/180; ax=st.unit(np.array([-18.,s*10,20.])); X_=st.unit(np.cross(ax,(0,1.,0))); Y_=np.cross(ax,X_)
        for m,(R,d) in enumerate(((14.6,5.4),(14.,4.2))): o=np.array([36.5-3.6*m,s*(33+2*m),64.4+4*m]); G=np.cos(g)[:,None]*X_+np.sin(g)[:,None]*Y_; C.append(st.sweep(o+R*G,G,st.circ(d/2,8),True))
        # sopracciglio che finisce in punta, frangia di spine dietro la guancia e sotto la mascella, su due file
        B+=[spina((47,s*40,66),(20,s*58,84),(0,s,.5),6.4,5,(2,0,2.5)),spina((26,s*45,40),(-16,s*66,52),(0,s,.2),9.5,6,(0,s*3,3)),spina((30,s*48,22),(-34,s*76,25),(0,s,0),11.5,7.4,(0,s*4,3)),spina((18,s*46,1),(-26,s*68,-8),(0,s,-.1),10.5,6.6,(0,s*4,2)),spina((18,s*41,-18),(-14,s*60,-36),(0,s,-.3),9,6,(0,s*3.4,0)),spina((34,s*36,-32),(6,s*50,-55),(0,s,-.4),7.4,5,(0,s*2.6,-1))]
        B+=[spina((32,s*47,11),(4,s*62,7),(0,s,0),6.4,4.6,(0,s*2,1)),spina((30,s*44,-9),(4,s*58,-20),(0,s,-.1),6.2,4.4,(0,s*2,0)),spina((28,s*46,33),(2,s*62,38),(0,s,.1),6.4,4.4,(0,s*2,1))]
        for x,L in ((132,17),(112,14),(92,12)): y,z=riga(lab_giu,x); q=spina((x,s*(y-5),-15),(x-L*.9,s*(y+1),-15-L),(0,s,-.3),4.6,3.4,(0,s*1.4,-1)); B.append(g_(q))
    # cresta dalla fronte alla nuca, cornetto sul naso, barbetta sul mento
    for x,z,L,w in ((62,64,26,9),(44,65,39,11),(25,61,46,12),(6,54,40,12),(-10,46,21,9.5)): a=np.radians(116+(48-x)*.34); B.append(spina((x,0,z-3),(x+L*np.cos(a),0,z-3+L*np.sin(a)),(0,1,0),w,5.2,(4.6,0,2.8),13,.10,LAMA))
    B.append(spina((178,0,38),(166,0,59),(0,1,0),8.5,5.4,(3,0,1.4),11,.1,LAMA)); B.append(g_(spina((150,0,-18),(130,0,-44),(0,1,0),8,5,(2,0,-3),11,.1,LAMA)))
    # dentro la bocca: palato, fondo, lingua biforcuta
    x=np.linspace(52,196,30); y=np.array([riga(lab_su,t)[0]-4.6 for t in x]); u=np.linspace(-1,1,13); z=np.interp(x,CX,[q[1] for q in CR[10]])[:,None]-1.4-4.4*np.abs(u[None])**3; X=np.stack([x[:,None]+0*u,y[:,None]*u,z],-1); O.append(st.plate(X,st.normals(X,(0,0,-1.)),2.6))
    x=np.linspace(14,156,28); y=np.array([riga(lab_giu,t)[0]-4.2 for t in x]); z=np.interp(x,MX,[q[1] for q in MB[0]])[:,None]+2.2+5.4*np.abs(u[None])**3; X=np.stack([x[:,None]+0*u,y[:,None]*u,z],-1); O.append(g_(st.plate(X,st.normals(X,(0,0,1.)),4.5)))
    P=st.cr(np.array([(18,0,0),(48,0,2),(80,0,5),(108,0,8),(128,0,9)],float),8); k=np.interp(P[:,0],[18,60,110,128],[1,1,.8,.62]); O.append(g_(st.sweep(P,np.tile([0,0,1.],(len(P),1)),np.array([(-10,-2.6),(-11,0),(-8,2.6),(-2,1.6),(0,.6),(2,1.6),(8,2.6),(11,0),(10,-2.6)]),wide=k,high=k)))
    for s in e: P=st.cr(np.array([(118,s*2.6,8.4),(134,s*4.6,10.6),(148,s*9,15),(158,s*14,22)],float),7); k=np.linspace(1,.16,len(P)); O.append(g_(st.sweep(P,np.tile([0,0,1.],(len(P),1)),np.array([(-4.6,-2),(-5,0),(-3,2.2),(3,2.2),(5,0),(4.6,-2)]),wide=k,high=k)))
    E=[st.ball((78.5,s*30.,46.),11.4,24) for s in e]; pup=[st.ball((80.4,s*38.6,46.4),1.,14,(1.7,3.2,7.6)) for s in e]
    return {n:np.concatenate(T) for n,T in dict(testa=A,squame=Sq,corna=C,spine=B,denti=D,bocca=O,occhi=E,pupille=pup).items()}
# ---- TESTA DA GIOCO: pochi triangoli lungo le linee del muso (cima, sopracciglio, orbita, zigomo, labbro, palato), appoggiati sulla scultura. Mezza faccia sta nella texture, l'altra metà usa la stessa allo specchio
STZ=(197,182,165,147,128,110,94,78,62,46,28,6); STM=(158,146,126,100,70,38,8)      # stazioni del cranio e della mandibola, dalla punta indietro
LCR=[[(198,9,33),(181,14.5,43),(165,9.5,41),(150,8.5,37.5),(130,9,39.5),(114,15.5,43.5),(102,24,53),(88,32.5,62),(72,38,69),(55,41,71),(40,39,67),(20,30,57),(0,26,47)],      # filo del muso e sopracciglio
     [(198,13,21),(181,23,33),(165,21,30),(150,20,25),(130,21,25.5),(114,24.5,31),(102,28,38),(88,34,46),(72,40,48),(60,42,48),(45,44,45),(20,42,40),(0,36,32)],               # orbita
     [(198,14,9),(181,24,18),(165,25.5,14),(150,25,11),(130,27,13),(112,30.5,21),(96,38,25),(78,47,26.5),(60,51.5,25.5),(42,54,20),(24,51,12),(0,43,6)],                         # zigomo
     [(200,12,-6),(190,21,0),(172,27.5,0),(150,29.5,-4.5),(128,31,-3),(108,35,1),(92,39,4),(76,43,5),(62,46,4),(47,47,-3),(38,47,-13),(28,45,-23),(6,38,-25)]]                     # labbro
LMB=[[(161,7,6),(152,15,7),(130,24,4.5),(105,27.5,3.5),(75,31,3),(45,35,3),(20,37.5,3),(0,38,2)],[(161,8,-19),(150,17,-21),(132,21.5,-18),(105,24,-16),(75,27.5,-16.5),(45,31.5,-18.5),(20,35,-21),(0,36.5,-22)]]      # gengiva e spigolo di sotto
def giri(K,X,L,zc,punta,stretto=.5,fondo=1.):
    """mezza forma ad anelli, chiusa in punta, più la sua metà specchiata: vertici, facce, posto in piano (mm); K = scultura, zc(X) = asse da cui si guarda in fuori; fondo = quanto si stringe di traverso l'ultimo anello, per infilarsi in un altro pezzo"""
    X=np.array(X,float); n=len(X); P=[]; at=lambda l:np.stack([np.interp(X,*np.array(sorted(l),float)[:,[0,k]].T) for k in (1,2)],1); o=np.stack([X,0*X,zc(X)],1)
    for l in (None,*L,0): d=np.tile([0,0,1. if l is None else -1.],(n,1)) if l is None or isinstance(l,int) else np.c_[0*X,at(l)]-o*(0,0,1); P.append(K.hit(o,d,0.,90.,2.)[0])
    P=np.stack(P,1); P[-1]=P[-1]*(1,fondo,1); m=P.shape[1]; V=np.r_[P.reshape(-1,3),(P*(1,-1,1)).reshape(-1,3),[punta]]; I=np.arange(n*m).reshape(n,m); J=np.where((np.arange(m)==0)|(np.arange(m)==m-1),I,I+n*m); t=len(V)-1; F=[]
    v=np.cumsum(np.linalg.norm(np.diff(P,axis=1,prepend=P[:,:1]),axis=-1)*np.where(np.arange(m)==m-1,stretto,1.),1); c=m//2; v=v-v[:,c:c+1]; u=np.r_[0,np.cumsum(np.linalg.norm(np.diff(P[:,c],axis=0),axis=-1))]; U=np.stack([np.tile(u[:,None],(1,m)),v],-1).reshape(-1,2); U=np.r_[U,U,[[-np.linalg.norm(P[0].mean(0)-punta),v[0].mean()]]]
    for A,s in ((J,-1),(I,1)):                                               # prima la metà davanti (Y negativa): è quella che si cuoce
        for j in range(m-1): F.append((t,A[0,j],A[0,j+1])[::s])
        for i in range(n-1):
            for j in range(m-1):
                a,b,c_,d=A[i,j],A[i,j+1],A[i+1,j+1],A[i+1,j]; q=((a,b,c_),(a,c_,d)) if np.linalg.norm(V[a]-V[c_])<=np.linalg.norm(V[b]-V[d]) else ((a,b,d),(b,c_,d)); F+=[k[::-s] for k in q]
    F=np.array(F); e=V[F]; w=np.cross(e[:,1]-e[:,0],e[:,2]-e[:,0]); g=e.mean(1); g=g-np.stack([g[:,0],0*g[:,0],zc(g[:,0])],1); return V,F[:,::-1] if (w*g).sum()<0 else F,U
def cono(B,T,r,N=None,lati=3,h=None):                                        # punta: base attorno a B, lati facce fino a T; N e h = da che parte sta la costola e quanto è alta; posto in piano a ventaglio
    B,T=np.asarray(B,float),np.asarray(T,float); D=st.unit(T-B); N=st.unit(np.cross(D,(0,1.,0) if abs(D[1])<.8 else (1.,0,0))) if N is None else st.unit(np.asarray(N,float)-D*(np.asarray(N,float)@D)); S=np.cross(D,N); a=np.linspace(0,2*np.pi,lati+1)+(np.pi/2 if h is None else np.pi/lati*(lati==3)); R=S*np.cos(a)[:,None]*r+N*np.sin(a)[:,None]*(r if h is None else h)
    L=np.linalg.norm(T-B); g=(np.arange(lati+1)-lati/2)*1.7*r/L; V=np.r_[B+R,[T]]; i=np.arange(lati); F=np.c_[i,i+1,0*i+lati+1]; e=V[F]; w=np.cross(e[:,1]-e[:,0],e[:,2]-e[:,0]); F=F if (w*(e.mean(1)-(B+T)/2)).sum()>0 else F[:,::-1]; return V,F,np.r_[np.c_[L*np.sin(g),L*np.cos(g)],[[0,0]]]
def tubetto(P,R,lati=5):                                                     # corno: tubo che finisce in punta
    P,R=np.asarray(P,float),np.asarray(R,float); n=len(P); t=st.unit(np.gradient(P,axis=0)); a=np.linspace(0,2*np.pi,lati+1); S=st.unit(np.cross(t,(0,0,1.))); N=np.cross(S,t); V=P[:-1,None]+(S[:-1,None]*np.cos(a)[None,:,None]+N[:-1,None]*np.sin(a)[None,:,None])*R[:-1,None,None]; k=lati+1; I=np.arange((n-1)*k).reshape(n-1,k); z=np.r_[0,np.cumsum(np.linalg.norm(np.diff(P,axis=0),axis=1))]
    U=np.r_[np.stack([(a-np.pi)[None]*R[:-1,None],z[:-1,None]+0*a[None]],-1).reshape(-1,2),[[0,z[-1]]]]; V=np.r_[V.reshape(-1,3),P[-1:]]; F=np.r_[st._quads(I),np.c_[I[-1,:-1],I[-1,1:],np.full(lati,len(V)-1)]]; e=V[F]; w=np.cross(e[:,1]-e[:,0],e[:,2]-e[:,0]); c=e.mean(1); d=c-P[np.linalg.norm(c[:,None]-P[None],axis=-1).argmin(1)]; m=(w*d).sum(1); q=len(F)-lati; F[:q]=F[:q] if m[:q].sum()>0 else F[:q,::-1]; F[q:]=F[q:] if m[q:].sum()>0 else F[q:,::-1]; return V,F,U
def leggera(apre=23.,corna=((40,31,60),(25,42,81),(6,56,101),(-13,71,118),(-28,88,128)),fine=True):
    """voci (vertici, facce, posto in piano) di: testa (cranio, mandibola), corna, spine, creste, denti, lingua; fine=False: la testina dell'elmo"""
    g_=lambda P:giu(P,apre); K,M,H=Campo(cranio(1.6)),Campo(mandibola(1.6)),Campo(testa(1.6,apre)); e=(1,-1); s_=(lambda a:a) if fine else (lambda a:a[::2] if len(a)%2 else (*a[:-1:2],a[-1]))
    class Doppia(st.Form):                                                   # davanti il cranio da solo, dietro la testa intera: lì la guancia copre la cerniera
        def __init__(s): pass
        def f(s,P): return np.where(P[...,0]>64,K.f(P),H.f(P))
    zc=lambda X:np.interp(X,[0,30,60,110,150,198],[22,24,28,22,17,16]); L=LCR if fine else [LCR[0],LCR[2],LCR[3]]; c=giri(Doppia(),s_(STZ),L,zc,(207.4,0,5)); m=giri(M,s_(STM),LMB,lambda X:np.interp(X,[0,60,110,160],[-13,-12,-11,-11.5]),(167.5,0,-7),.5,.8); m=(g_(m[0]),m[1],m[2])
    q=st.cr(np.array(corna,float),16); l=np.r_[0,np.cumsum(np.linalg.norm(np.diff(q,axis=0),axis=1))]; l/=l[-1]; u=np.array([0,.26,.52,.78,1] if fine else [0,.36,.7,1]); C=[tubetto(np.stack([np.interp(u,l,q[:,k])*(s if k==1 else 1) for k in range(3)],1),13.2*np.r_[1.04,(1-u[1:-1])**.8*1.04,0],5 if fine else 4) for s in e]
    B=[cono(b*np.array([1,s,1.]),t*np.array([1,s,1.]),w,(0,s*n[0],n[1]),3,h) for s in e for b,t,w,h,n in (((47,40,66),(20,58,84),6.8,5.4,(1,.5)),((26,45,40),(-16,66,52),10,6.4,(1,.2)),((30,48,22),(-34,76,25),12,7.8,(1,0)),((18,46,1),(-26,68,-8),11,7,(1,-.1)),((18,41,-18),(-14,60,-36),9.5,6.4,(1,-.3)),((34,36,-32),(6,50,-55),7.8,5.4,(1,-.4)))] if fine else []
    R=[]
    for x,z,l,w in ((62,64,26,9),(44,65,39,11),(25,61,46,12),(6,54,40,12),(-10,46,21,9.5)) if fine else ((44,65,39,14),(14,58,43,15)): a=np.radians(116+(48-x)*.34); R.append(cono((x,0,z-3),(x+l*np.cos(a),0,z-3+l*np.sin(a)),w*1.05,(0,1,0),4,5.4))
    if fine: R.append(cono((178,0,38),(166,0,59),8.8,(0,1,0),4,5.6)); R.append(tuple(g_(q) if i==0 else q for i,q in enumerate(cono((150,0,-18),(130,0,-44),8.4,(0,1,0),4,5.2))))
    D=[]; G=np.array([-.16,0,0])
    if fine:
        for s in e:
            for x,l,r in ((196.4,12,2.9),(187.5,27,4.8),(168,13,3.2),(158,16,3.5),(147,18,3.8),(135.5,15,3.5),(124.5,12,3.1)): y,z=riga(lab_su,x); b=np.array([x,s*(y-3.4),z-1.4]); d=st.unit(np.array([.05,s*.10,-1])); D.append(cono(b-d*2,b+(d+G)*l,r*1.15))
            for x,l,r in ((160.5,10,2.5),(151.5,21,4.2),(130.5,11,2.9),(119.5,13,3.2),(108,11,2.9)): y,z=riga(lab_giu,x); b=np.array([x,s*(y-3.2),z+1.4]); d=st.unit(np.array([.05,s*.12,1])); q=cono(b-d*2,b+(d+G)*l,r*1.15); D.append((g_(q[0]),q[1],q[2]))
    V=np.array([(40,-11,3.6),(40,11,3.6),(118,-8,10.4),(118,8,10.4),(118,0,9.),(140,-7,14),(140,7,14),(158,-14,22),(158,14,22)],float); lingua=[(g_(V),np.array([(0,2,4),(0,4,1),(1,4,3),(2,5,4),(4,6,3),(2,7,5),(3,6,8)]),V[:,:2]*1.)] if fine else []
    return dict(testa=[c,m],corna=C,spine=B,creste=R,denti=D,lingua=lingua)
