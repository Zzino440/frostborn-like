# Outfit da guerriero, raro (raven, «del corvo»): corazza brunita col corvo di bronzo in rilievo, piume d'acciaio su spalle, schiena, gonna e nuca, tunica prugna con la treccia d'osso.
# gen_raven.py <project> <body.json>; di solito lo chiama build.sh. Il metallo è scritto come mesh (steel.py): esce già fatto, il costruttore fa solo stoffa e cuoio
import os,sys,math,json,random,base64,hashlib
import numpy as np
TOOLS=os.environ.get("TOOLS") or os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,TOOLS); GB=os.path.join(TOOLS,"gen_bulwark.py"); bsrc=open(GB,encoding="utf-8").read()
exec(compile(bsrc[:bsrc.index("def torso():")],GB,"exec"))                    # sezioni e aiuti del veterano (dentro ci sono quelli dell'esploratore e della base)
import steel as st
SCULPT=os.path.join(TOOLS,"../../art/wear_bases/hunter/raven/sculpt")
# ---- TINTE: acciaio brunito blu grigio, filo chiaro delle piume, corazza più calda, bronzo; prugna, osso, cuoio nero mai pieno
BLUE,EDGE,DARK,BRONZE="#4c5965","#b0b2ab","#585450","#8c6440"
PLUM,PLUM2,HORN="#522537","#3f2a34","#d2cab7"
LEA,LEA2,WOOL="#2d2b2c","#3a3537","#3b3338"
ONLY=None; _bp=part                                                         # pezzi presi dalle funzioni del veterano: gli altri si saltano
def part(fn,*a,**k):
    if ONLY is not None and fn not in ONLY: LOW[:]=[q for q in LOW if "piece" in q]; return
    _bp(fn,*a,**k)
# ---- PEZZI SCRITTI COME MESH. w = chi lo muove, per l'anteprima in posa (posa.py) e per la ricetta: None pelle, {osso: peso} rigido, {"z": [[quota, {osso: peso}], …]} per quota, {"skirt": 1} bacino e poi le due cosce
RIG={}; swap=lambda w:None if w is None else {"z":[[z,swap(q)] for z,q in w["z"]]} if "z" in w else w if "skirt" in w else {"anchor":[-w["anchor"][0],*w["anchor"][1:]]} if "anchor" in w else {(k[:-1]+"LR"["RL".index(k[-1])] if k[-2:] in(".L",".R") else k):v for k,v in w.items()}
MAT={"Iron":7870,"Steel":7850,"Brass":8500,"Leather":950,"Wool":350,"Bone":1900}
class Mesh:
    def __init__(s,fn,title,mat,col): s.fn,s.title,s.mat,s.col,s.T,s.n,s.w=fn,title,mat,col,[],[],[]
    def add(s,T,w=None,pair=True):
        for t,q in ((T,w),(st.mirror(T),swap(w)))[:2 if pair else 1]: s.T.append(t); s.n.append(len(t)); s.w.append(q)
        return s
    def done(s,note=""):
        d=st.stl(np.concatenate(s.T)); open(os.path.join(R,"..",s.fn+".stl"),"wb").write(d); open(os.path.join(R,s.fn+".stl.txt"),"w",newline="").write(base64.b64encode(d).decode()); P.append(s.fn); RIG[s.fn]=dict(tri=s.n,w=s.w)
        open(os.path.join(R,s.fn+".part.txt"),"w",encoding="utf-8",newline="\n").write('partdown 2\npart "%s" {\n  material "%s" (density: %d kg/m3)\n  color "%s"\n  %s\n\n  // %s\n  body = import("%s.stl")\n}\n'%(s.title,s.mat,MAT[s.mat],s.col,"made by cut then sew" if s.mat in("Wool","Leather") else "bought",note or "mesh scritta da steel.py",s.fn))
CH={"B-chest":1}; BODYZ={"z":[[1085,{"B-spine":.75,"B-hips":.25}],[1150,{"B-spine":1}],[1290,{"B-chest":1}]]}      # corazza: segue la vita in basso, il petto in alto
arm=lambda a,c=.3:{"B-upperArm.L":a,"B-shoulder.L":(1-a)*c,"B-chest":(1-a)*(1-c)}
S01=lambda x,a,b_:(lambda t:t*t*(3-2*t))(np.clip((np.asarray(x,float)-a)/(b_-a),0,1))
def put3(T,c,N,up=(0,0,1)):                                                  # mesh disegnata di fronte (x a destra, y in alto, z in fuori) -> al suo posto
    N=st.unit(np.asarray(N,float)); U=np.asarray(up,float); U=st.unit(U-N*(U@N)); X=np.cross(U,N); return np.asarray(c,float)+T@np.stack([X,U,N])
# ---- PER IL GIOCO: voci di low.json, che outfit_low.py rifà pulite. mesh = lastra già in triangoli col suo posto in piano (uv, mm); set = quale disegno: chi ha lo stesso numero usa la stessa texture; w = chi la muove, tutta d'un pezzo; rows = quali punti si muovono insieme (la gonna: ognuno da sé, così segue la tunica che ha sotto)
r2=lambda A:np.asarray(A,float).round(2).tolist()
def lowmesh(fn,v,f,uv,w=None,pair=True,set=0,**k): LOW.append(dict(piece=fn,kind="mesh",pair=pair,v=r2(v),f=np.asarray(f).tolist(),uv=r2(uv),set=set,w=w,**k))
def lowplume(fn,f_,w,pair=True,set=0,bend=False): q=f_["low"]; lowmesh(fn,q["v"],q["f"],q["loc"],None if bend else w,pair,set,**(dict(rows=list(range(len(q["v"])))) if bend else {}))
def lowcord(fn,X,N,d,w,pair=True,closed=False): i=[*range(len(X))]+[0]*closed; LOW.append(dict(piece=fn,kind="cord",pair=pair,closed=closed,pts=r2(X[i]),ups=r2(N[i]),d=[d]*len(i),w=w))
def lowgrid(fn,X,w,pair=True,set=0):                                         # griglia (righe, colonne, 3), aperta in piano per lunghezze
    l=lambda A,i:np.cumsum(np.linalg.norm(np.diff(A,axis=i,prepend=np.take(A,[0],i)),axis=-1),i); I=np.arange(X.shape[0]*X.shape[1]).reshape(X.shape[:2]); lowmesh(fn,X.reshape(-1,3),st._quads(I),np.stack([l(X,1).mean(0)[None]*np.ones(X.shape[:2]),l(X,0).mean(1)[:,None]*np.ones(X.shape[:2])],-1).reshape(-1,2),w,pair,set)
def lowball(fn,c,N,r,w,pair=True,set=0,sides=6):                            # mezza sfera che guarda in fuori, col posto in piano a raggiera
    M=st.unit(np.asarray(N,float)); T=st.unit(np.cross((0,0,1.) if abs(M[2])<.9 else (0,1.,0),M)); B=np.cross(M,T); a=np.arange(sides)*2*np.pi/sides; e=np.stack([np.cos(a),np.sin(a)],1); k=np.arange(sides); n=np.roll(k,-1); s=sides; v=np.r_[e*r,e*r*.72,[[0,0]]]; h=np.r_[0*a-.15*r,0*a+.69*r,[r]]
    lowmesh(fn,np.asarray(c,float)+v[:,:1]*T+v[:,1:]*B+h[:,None]*M,np.r_[np.c_[k,n,n+s],np.c_[k,n+s,k+s],np.c_[k+s,n+s,0*k+2*s]],np.r_[e*r*1.5,e*r*.8,[[0,0]]],w,pair,set)
def lowslab(fn,at,xs,ys,h,w,pair=False,set=0,sink=2.):                       # piastrina appoggiata: faccia a griglia e fianchi; at(x, y, alto) = punto
    g=np.stack(np.meshgrid(np.array(xs,float),np.array(ys,float)),-1); r,c=g.shape[:2]; I=np.arange(r*c).reshape(r,c); o=np.r_[I[0],I[1:,-1],I[-1,-2::-1],I[-2:0:-1,0]]; g=g.reshape(-1,2); e=g[o]; k=len(g)+np.arange(len(o)); n=np.roll(o,-1),np.roll(k,-1)
    e2=e+np.sign(e-g.mean(0))*(np.abs(np.abs(e-g.mean(0))-np.ptp(g,axis=0)/2)<1e-6)*(h+sink); lowmesh(fn,np.r_[at(g[:,0],g[:,1],h),at(e[:,0],e[:,1],-sink)],np.r_[st._quads(I),np.c_[o,k,n[1]],np.c_[o,n[1],n[0]]],np.r_[g,e2],w,pair,set)
# ---- SUPERFICI: corazza, gorgiera, guscio della spalla, gonna
CW=[(1085,0,-53,388,280),(1117,0,-55,380,274),(1142,0,-55,390,282),(1168,0,-54,404,292),(1200,0,-53,412,298),(1240,0,-50,422,303),(1290,0,-45,440,306),(1360,0,-40,472,311),(1420,0,-34,462,290),(1476,0,-23,438,256),(1520,0,-24,360,220),(1556,0,-33,262,204)]
GT=[(1592,0,-40.5,190,174),(1576,0,-37.5,214,180),(1560,0,-34,262,190),(1545,0,-31,320,202),(1530,0,-30,376,212),(1500,0,-30,432,238),(1470,0,-32,452,262),(1440,0,-34.5,460,281)]
PX=[(96,-16,1450,200,210),(130,-9,1449,216,226),(165,-6,1451,222,230),(200,-1,1454,216,226),(240,8,1459,202,212),(280,19,1466,178,190),(315,20,1470,168,174),(346,17,1472,166,166),(400,10,1476,160,160),(470,8,1477,150,150)]
SKT=[(660,0,-53,634,398),(690,0,-52,614,386),(738,0,-51,586,370),(800,0,-50,550,352),(860,0,-50,516,338),(960,0,-41,464,316),(1040,0,-48,420,292),(1085,0,-53,392,276),(1110,0,-55,382,272)]
CT,GTT,PT,SK=st.Tube(CW),st.Tube(GT),st.Tube(PX,"x"),st.Tube(SKT); BUST=st.Form([CT,PT,st.Tube([q for q in GT if q[0]<=1560])],34); REAR=st.Form([CT,PT,st.Tube(GT+[(1625,0,-41,190,174)])],30)
def chest(x,z):                                                              # petto modellato: pettorali morbidi e solco in mezzo
    k=7.5*np.exp(-((np.abs(x)-84)/64)**2-((z-1394)/47)**2)-3.4*np.exp(-(x/14)**2)*S01(z,1325,1365)*(1-S01(z,1420,1470))
    return k
def cuirass(z,deg,k=0):                                                      # punto e normale vera della corazza davanti, col petto
    z,deg=np.broadcast_arrays(np.asarray(z,float),np.asarray(deg,float)); at=lambda z,deg:CT.at(z,deg,(lambda p:chest(p[...,0],p[...,2]))(CT.at(z,deg)[0]))
    p,n=at(z,deg); N=st.unit(np.cross(at(z,deg+.6)[0]-at(z,deg-.6)[0],at(z+2,deg)[0]-at(z-2,deg)[0])); N=np.where((N*n).sum(-1,keepdims=True)<0,-N,N); return p+N*np.asarray(k,float)[...,None],N
ARMF=st.cr([(46,1512),(43.5,1490),(44.5,1450),(48,1410),(54,1372),(62,1335),(70,1306),(78,1285),(84,1275.5),(90,1272)],10); ARMB=st.cr([(52,1512),(50,1470),(51,1430),(54,1390),(60,1350),(68,1315),(76,1290),(84,1276),(90,1272)],10)      # giro della manica, davanti e dietro: (gradi, quota)
def corazza():
    zs=np.unique(np.r_[np.arange(1090,1272,6.),np.arange(1272,1300,2.5),np.arange(1300,1512,5.),1512]); u=np.linspace(-1,1,77)
    lim=lambda A:np.where(zs<1272,91.5,np.interp(zs,A[::-1,1],A[::-1,0]))
    p=Mesh("cuirass","Corazza","Iron",DARK)
    X,N=cuirass(zs[:,None],u[None]*lim(ARMF)[:,None]); p.add(st.plate(X,st.normals(X,N),3.),BODYZ,False)
    d=180+u[None]*np.minimum(lim(ARMB),88.5)[:,None]; X,N=CT.at(zs[:,None],d,-3.); p.add(st.plate(X,st.normals(X,N),3.),BODYZ,False); p.done()
    # giro delle maniche di bronzo, dal davanti a dietro passando sotto il braccio
    r=Mesh("cuirass_rims","Bordi di bronzo della corazza","Brass",BRONZE); a=st.even(np.r_[ARMF*(2.6,1),(ARMB[::-1]*(-1,1)+(180,0))[1:]*(2.6,1)],3.)/(2.6,1); a=a[(a[:,1]<1506)]
    f_=a[:,0]<=90; X,N=np.where(f_[:,None],cuirass(a[:,1],np.minimum(a[:,0],90))[0],CT.at(a[:,1],a[:,0])[0]),np.where(f_[:,None],cuirass(a[:,1],np.minimum(a[:,0],90))[1],CT.at(a[:,1],a[:,0])[1]); r.add(st.sweep(X,N,st.bead(13,5.5,3)),BODYZ); r.done()
# ---- IL CORVO: bassorilievo di bronzo in mezzo al petto, disegnato di fronte in mm (x a destra di chi guarda, centro 0,0)
def corvo(step=.8):
    R=st.Relief(-150,150,-116,106,step); C=lambda P,n=8:st.cr(P,n,True); V=lambda *p:np.array(p,float)
    def quill(a,b,w,bend=0,h=2.4,up=.9,full=.55,root=.55,barbs=True,tip=2.2):      # una penna: da a (radice) a b (punta)
        a,b=V(*a),V(*b); d=b-a; L=math.hypot(*d); d/=L; n=V(-d[1],d[0]); u=np.linspace(0,1,22); c=a+(b-a)*u[:,None]+n*(bend*np.sin(np.pi*u))[:,None]; g=np.where(u<full,root+(1-root)*np.sin(u/full*np.pi/2),1-np.clip((u-full)/(1-full),0,1)**tip)*w/2; t=st.unit(np.gradient(c,axis=0)); m=np.stack([-t[:,1],t[:,0]],1); O=np.r_[c+m*g[:,None],(c-m*g[:,None])[::-1][1:]]
        R.shape(O,h,3.2,up,1.4,1.5,.35); R.line(c[1:-3],1.15,.9)
        if barbs:
            k=max(3,int(L/13))
            for i in range(1,k):
                q=i/k*.93; j=int(q*21); f=q*21-j; p=c[j]*(1-f)+c[j+1]*f; e=g[min(21,j+3)]
                for s_ in (1,-1): R.line([p,p+t[j]*e*1.25+m[j]*s_*e],.8,-.55,only=O)
        return O
    # ala lontana, alzata dietro la testa
    for a,b,w,bd in (((4,20),(-84,20),26,-5),((2,24),(-106,38),27,-6),((0,28),(-124,57),27,-6),((0,34),(-137,78),26,-5),((2,42),(-142,97),21,-3)): quill(a,b,w,bd,2.2,full=.66,tip=2.6)
    ARM=C([(24,38),(8,54),(-22,70),(-58,85),(-96,97),(-104,92),(-70,74),(-38,54),(-10,34),(10,26)]); R.shape(ARM,3.4,4,.9)
    for i in range(6): p=V(6-i*17,50+i*8.2-(i>4)*2); R.line(st.cr([p+(-1,6),p+(-9,-1),p+(-6,-13)],6),1.1,-1.1,only=ARM)
    # coda a ventaglio, in basso a sinistra
    for b,bd in (((-104,-78),-3),((-46,-111),3),((-94,-92),-2),((-60,-110),2),((-78,-103),0)): quill((-22,-38),b,20,bd,2.4,full=.72,tip=3.4,root=.4)
    # penna stretta negli artigli, in basso a destra
    quill((2,-54),(134,-100),30,7,2.6,full=.5,root=.12,tip=2.4)
    # zampe
    for x,y in ((28,-59),(50,-65)):
        R.shape(C([(x-16,y+32),(x+9,y+36),(x+5.5,y+10),(x-4.5,y+7)]),4.4,3.6,1)
        for k in (0,1): R.line(st.cr([(x-9+k*3,y+21-k*8),(x-3+k*1,y+16-k*7),(x+4+k*.5,y+22-k*8)],4),1,-1)
        for dx,dy,k in ((-13,-9,3),(-3,-14,0),(9,-12,-3)):
            q=st.cr([(x,y+9),(x+dx*.55+k,y+dy*.25+4),(x+dx,y+dy)],7); g=np.linspace(3.3,1.1,len(q)); t=st.unit(np.gradient(q,axis=0)); m=np.stack([-t[:,1],t[:,0]],1); R.shape(np.r_[q+m*g[:,None],(q-m*g[:,None])[::-1]],5,2.4,.9,1.2)
    # barba di penne sotto la gola, che esce dal profilo
    for (x,y),(dx,dy) in (((76,12),(13,-13)),((78,21),(14,-11)),((79,30),(13,-9)),((79,39),(11,-6))): quill((x-9,y+5),(x+dx*.75,y+dy),10,-1.5,4.6,barbs=False,root=.8)
    # corpo, collo e testa
    BODY=C([(26,48),(37,64),(52,73.5),(67,74),(80,69),(84,58),(82,46),(76,36),(77,22),(73,3),(60,-17),(38,-33),(12,-42),(-16,-41),(-38,-32),(-33,-14),(-12,8),(9,30)]); R.shape(BODY,7.2,22,1.2,1.8,2)
    a=math.radians(-34); e1,e2=V(math.cos(a),math.sin(a)),V(-math.sin(a),math.cos(a)); SHD=C([(47,31),(39,44),(18,43),(-10,29),(-38,9),(-58,-10),(-48,-22),(-20,-18),(12,-6),(38,12)])
    for j in range(-8,9):                                                    # penne del petto e del fianco, a scaglie verso la coda
        for i in range(-8,8):
            c=V(26,-8)+e1*(i*12.6+(j%2)*6.3)+e2*j*8.4
            if c@e2<48 and not(c[0]<56 and c[1]>24): R.line(st.cr([c+e1*x+e2*y for x,y in ((-6.1,4.8),(-4.4,-1.8),(0,-4.8),(4.4,-1.8),(6.1,4.8))],4),1.1,-1.15,only=BODY)
    for p,q in (((82,40),(70,29)),((80,46),(63,35)),((75,50),(55,41)),((68,54),(46,47))): R.line(st.cr([p,((p[0]+q[0])/2+3,(p[1]+q[1])/2-3.5),q],5),1.15,-1.4,only=BODY)
    # becco da corvo: lungo quanto la testa, robusto, piega solo in punta
    R.shape(C([(79,55),(92,53.5),(106,51),(115,48.5),(105,45.5),(92,44.5),(80,46.5)],6),5,4.5,1,1.4); R.shape(C([(75,70),(86,70),(99,67.8),(111,62.8),(121,55.5),(127.5,46.5),(124.5,45.5),(116,50.5),(104,54),(90,56),(77,57)],6),6.6,6,1.1,1.6)
    R.line([(83,64.5),(92,63)],1.5,-1.5)
    for y in (66,62,58): R.line([(74,y+1),(82,y-.6)],.9,-1.1)                # setole alla radice del becco
    # occhio fiero, col sopracciglio
    E=st.cr([(57,60),(61.5,65),(67,65),(72.5,60.5),(67,57.6),(61,57.2)],6,True); R.shape(E,7.6,2,.6,1.7,1.9); R.line(E,1.1,.9,True); R.shape(st.circ(2.5,14)+(65,61.2),8.8,2,1,1.3,1.8); R.line(st.cr([(53,64),(60,68.6),(68,68.4),(76,63.5)],6),1.7,1.3)
    # ala vicina: remiganti all'indietro, poi lo scudo col nodo
    for a,b,w,bd in (((-6,-4),(-86,-60),26,5),((-8,0),(-107,-49),27,5),((-10,4),(-125,-34),27,5),((-12,8),(-138,-16),26,4),((-12,12),(-144,4),22,3)): quill(a,b,w,bd,5.2,full=.66,tip=2.6)
    SH=C([(47,31),(39,44),(18,43),(-10,29),(-38,9),(-58,-10),(-48,-22),(-20,-18),(12,-6),(38,12)]); R.shape(SH,8.4,6,1.2,1.8,2.2,.45); R.line(SH,2.2,1.,True)
    a=math.atan2(46,96); t=np.linspace(0,2*np.pi,600,endpoint=False); M2=np.array([[math.cos(a),math.sin(a)],[-math.sin(a),math.cos(a)]]); k=[st.even(q@M2+(-4.5,11.5),1.1,True) for q in [np.stack([x+10*np.cos(t),10*np.sin(t)],1) for x in (-28,-9.5,9.5,28)]+[np.stack([45*np.cos(t),11.6*np.sin(5*t)*np.sqrt(np.maximum(.05,1-np.abs(np.cos(t))**3))],1)]]
    w=R.win(SH,2); m=np.zeros_like(R.M); m[w]=R.inside(SH,w)&(R.dist(SH,True,w=w)>4.2); R.cord(k,1.7,1.6,.9,True,-1.6,m)
    return R
def stemma():
    r=Mesh("raven","Corvo di bronzo","Brass",BRONZE); K,C0=.98,(7,1309); t=open(os.path.join(TOOLS,"gen_raven.py"),encoding="utf-8").read(); f_=os.path.join(R,"..","corvo_%s.npz"%hashlib.md5((t[t.index("def corvo("):t.index("def stemma(")]+str(Q("DRV",.9))).encode()).hexdigest()[:8])      # il disegno costa qualche secondo: si tiene finché non cambia
    q=corvo(Q("DRV",.9)/2).pool() if not os.path.exists(f_) else st.Relief(0,1,0,1,1)
    if os.path.exists(f_): z=np.load(f_); q.step=float(z["step"]); q.X,q.Y,q.H,q.M,q.A=(z[k] for k in "XYHMA")
    else: np.savez_compressed(f_,step=q.step,X=q.X,Y=q.Y,H=q.H,M=q.M,A=q.A)
    q.H*=.8                                                                  # H in mm veri: l'altezza non si scala
    def surf(x,y): z=C0[1]+y*K; x=C0[0]+x*K; return cuirass(z,CT.deg(z,x))
    r.add(q.mesh(surf),{"B-chest":1},False); r.done()
ZLOW=st.cr([(0,1447),(11.5,1458),(23,1482),(36,1515),(60,1542),(90,1553),(120,1543),(145,1520),(165,1504),(180,1498)],8); zlow=lambda a:np.interp(np.abs(((np.asarray(a,float)+180)%360)-180),ZLOW[:,0],ZLOW[:,1])
def gorgiera():
    a=np.arange(-180,180,1.5); LB=[0,27,56,88,122,152,180]; q=np.abs(a); saw=np.zeros(len(a))                                        # lame a raggiera: quella più davanti copre l'altra
    for i,(b0,b1) in enumerate(zip(LB,LB[1:])): m=(q>=b0)&(q<b1); saw[m]=(3. if i==0 else .6+2.4*((q[m]-b0)/(b1-b0))**.8)
    v=np.linspace(0,1,34); zz=1592+(zlow(a)[None]-1592)*v[:,None]; X,N=GTT.at(zz,a[None],saw[None]-1.6*np.exp(-(a/1.6)**2)[None]); g=Mesh("gorget","Gorgiera a lame","Iron",BLUE); g.add(st.plate(X,st.normals(X,N,True),3.,True),CH,False); g.done()
    e=Mesh("gorget_edge","Fili chiari della gorgiera","Iron",EDGE)
    for b_ in LB[1:-1]: z=np.linspace(1588,zlow(b_)+2,24); X,N=GTT.at(z,b_-.55,2.6); e.add(st.sweep(X,N,st.bead(3.2,1.7,2)),CH)
    e.done()
    b=Mesh("gorget_rim","Bordo di bronzo della gorgiera","Brass",BRONZE); c=np.r_[-np.linspace(24,0,15)[:-1],np.linspace(0,24,15)]; X,N=GTT.at(zlow(c),c,1.5); b.add(st.sweep(X,N,st.frame(14,6.,3.)),CH,False)
    c=np.arange(0,360,3.); X,N=GTT.at(1590.5+0*c,c,0); b.add(st.rope(X,N,12,32,3,True),CH,False); b.done(); lowcord("gorget_rim",X[::6],N[::6],12,CH,False,True)
    t=Mesh("torc","Torque ritorto","Brass",BRONZE); c=np.linspace(20,86,40); X,N=GTT.at(zlow(c)+1,c,7.5); t.add(st.rope(X,N,17,44,3),CH); lowcord("torc",X[[0,5,11,17,23,29,34,39]],N[[0,5,11,17,23,29,34,39]],17,CH)
    for i in (0,-1): t.add(st.ball(X[i],11.5,14),CH)
    t.done()
AX=lambda x:np.stack([x,np.full_like(x,-8.),np.full_like(x,1452.)],-1); RAY=lambda deg:np.stack([0*deg,-np.cos(np.radians(deg)),np.sin(np.radians(deg))],-1)
def round_arm(x,deg,k): x,deg=np.broadcast_arrays(np.asarray(x,float),np.asarray(deg,float)); return BUST.hit(AX(x),RAY(deg),k)      # punto attorno alla spalla: 0 davanti, 90 sopra, 180 dietro
def round_bust(x,z,k=0,back=True): z=np.asarray(z,float); a=np.radians(CT.deg(np.minimum(z,1520),x,back)); return REAR.hit(np.stack([0*z,0*z-40,z],-1),np.stack([np.sin(a),-np.cos(a),0*a],-1),k)      # punto della schiena (o del petto) visto da dietro (o davanti)
def spalle():
    V,E=Mesh("shoulder_plumes","Piume delle spalle","Iron",BLUE),Mesh("shoulder_plumes_edge","Filo delle piume delle spalle","Iron",EDGE); u=np.linspace(0,1,8)
    for x0,L,W,n,a0,k0,k1,kt,w,ex in ((206,206,94,6,-9,2,30,20,.74,1.5),(178,222,102,5,12,8,47,27,.5,1.25),(158,222,110,5,-4,14,65,34,.26,1.08)):      # dalla fila di sotto a quella di sopra, sfalsate come tegole; kt = quanto si stacca la punta in cima alla spalla
        for i in range(n):
            a=a0+(42 if w!=.26 else 46)*i; t=math.exp(-((a-90)/40)**2); f=math.exp(-((a+6)/30)**2); ke=k1+(kt-k1)*t; x_=x0-(18*S01(a,20,75) if w<.3 else 0)-(16*f if w>.3 else 0); w_=w+(.5-w)*.62*(1-math.exp(-((a-90)/62)**2)); X,N=round_arm(x_+(L+x0-x_)*u,90+(a-90)*(1+.12*u),k0+(ke-k0)*u**ex)
            f_=st.feather(X,N,W*(1-.16*f),.7-.26*f,.45,2.2,skew=.14*math.cos(math.radians(a)),camber=.2,rib=(4.6,2.2),pitch=12.5,depth=.5,edge=5,fold=1.2); V.add(f_["vane"],arm(w_)); E.add(f_["edge"],arm(w_)); lowplume("shoulder_plumes",f_,arm(w_),set={.74:0,.5:1,.26:2}[w])
    V.done(); E.done(); lowgrid("shoulder_lining",round_arm(np.array([[152.],[205.],[258.]]),np.linspace(4,184,9)[None],1.6)[0].transpose(1,0,2),arm(.46)); x,a=np.linspace(150,262,15)[:,None],np.linspace(2,186,41)[None]; X,N=round_arm(x,a,1.6); m=Mesh("shoulder_lining","Lamina sotto le piume","Iron",DARK); m.add(st.plate(X,st.normals(X,N),2.),arm(.46)); m.done()
    # anelli a goccia: dalla borchia sul petto alla cima della spalla, dritti; dietro finiscono sotto la barretta ritorta
    g=np.linspace(-14,142,79); C,N=round_arm(146+13*S01(g,10,95),g,25.); w=np.exp(-np.linspace(-2.4,2.4,31)**2); w/=w.sum(); sm=lambda A:np.stack([np.convolve(np.r_[2*A[0,k]-A[15:0:-1,k],A[:,k],2*A[-1,k]-A[-2:-17:-1,k]],w,"valid") for k in range(3)],1); l=st.Line(sm(C),st.unit(sm(N)),False)
    r0,r1,s0=32.,22.,float(np.interp(3,g,l.l)); LG_=float(np.interp(126,g,l.l))-s0; hw=lambda s:np.where(s<0,np.sqrt(np.maximum(0,r0**2-s**2)),np.where(s>LG_-r1,np.sqrt(np.maximum(0,r1**2-(s-LG_+r1)**2)),r0+(r1-r0)*S01(s,0,120)))
    def pos(x,s,k=0): x,s=np.broadcast_arrays(np.asarray(x,float),np.asarray(s,float)); c,b_,_,m=l.at(s+s0); return c-b_*x[...,None]+m*(k-x*x/210)[...,None],m
    s=np.r_[-r0*np.cos(np.linspace(0,np.pi/2,12)),np.linspace(0,LG_-r1,44)[1:],LG_-r1+r1*np.sin(np.linspace(0,np.pi/2,9))[1:]]; q=np.linspace(-1,1,13); X,N=pos(q[None]*hw(s)[:,None],s[:,None]); p=Mesh("shoulder_caps","Piastre delle spalline","Iron",BLUE); p.add(st.plate(X,st.normals(X,N),6.),WL_); p.done()
    r=Mesh("shoulder_loops","Anelli di bronzo delle spalline","Brass",BRONZE); o=st.even(np.r_[np.c_[-hw(s),s],np.c_[hw(s),s][::-1]],3.5,True); X,N=pos(o[:,0],o[:,1]); r.add(st.sweep(X,N,st.bead(13.5,8,8),True),WL_); X,N=pos(0.,0.,.5); r.add(st.stud(X,N,15,13,20),WL_); r.done()
def dorso():
    V,E=Mesh("back_plumes","Ali della schiena","Iron",BLUE),Mesh("back_plumes_edge","Filo delle ali","Iron",EDGE); u=np.linspace(0,1,9)
    for (x0,z0),(x1,z1),W,k0,k1,bow,w in (((34,1440),(54,1126),118,7,10,0,CH),((92,1446),(156,1184),124,10,16,9,CH),((146,1440),(222,1262),108,13,20,9,CH),      # remiganti
            ((62,1508),(104,1312),114,17,23,6,CH),((114,1532),(188,1364),104,19,29,8,CH),((24,1512),(34,1300),92,15,20,0,CH),                                        # secondarie
            ((21,1586),(38,1420),94,20,28,0,CH),((58,1584),(104,1442),94,21,33,5,CH),((98,1572),(168,1478),92,27,38,5,WL_)):                                       # copritrici
        x=x0+(x1-x0)*u**1.15+bow*np.sin(np.pi*u); z=z0+(z1-z0)*u; X,N=round_bust(x,z,k0+(k1-k0)*u**1.5); f_=st.feather(X,N,W,.72 if z0<1525 else .34,.46,2.3,skew=.12,camber=.18,rib=(4.6,2.2),pitch=12.5,depth=.5,edge=5,fold=1.2); V.add(f_["vane"],w); E.add(f_["edge"],w); lowplume("back_plumes",f_,w,set=0 if z0<1450 and x0<140 else 1 if z0<1550 else 2)
    V.done(); E.done()
    b=Mesh("back_clasp","Penna di bronzo della schiena","Brass",BRONZE); z=np.linspace(1492,1206,9); X,N=round_bust(0*z,z,np.linspace(35,25,9)); f_=st.feather(X,N,76,.34,.42,2.0,camber=.2,rib=(6,3),pitch=11,depth=.9,th=4,edge=5); b.add(f_["vane"],CH,False); lowplume("back_clasp",f_,CH,False)      # penna grande, con le pennette alla base e la sfera
    for z0,z1,x1,W,k in ((1470,1388,28,32,38),(1484,1422,25,30,40),(1494,1452,20,28,42)): u=np.linspace(0,1,5); X,N=round_bust(4+(x1-4)*u**.8,z0+(z1-z0)*u,k); f_=st.feather(X,N,W,.7,.5,2.2,rib=(3,1.6),pitch=9,depth=.6,th=3); b.add(f_["vane"],CH); lowplume("back_clasp",f_,CH,set=1)
    X,N=round_bust(np.array(0.),np.array(1508.),41); b.add(st.ball(X,17,20),CH,False); lowball("back_clasp",X,N,17.5,CH,False,2,7); X,N=round_bust(np.array(0.),np.array(1491.),40); b.add(st.ball(X,11,16,(1.25,1.25,.7)),CH,False); b.done()
    t=Mesh("shoulder_bars","Barrette ritorte delle spalle","Brass",BRONZE); u=np.linspace(0,1,24); X,N=round_arm(139+54*u,152-54*u,33+7*np.sin(np.pi*u)); t.add(st.rope(X,N,24,46,3),WL_); [t.add(st.ball(X[i],14,14),WL_) for i in (0,-1)]; t.done(); lowcord("shoulder_bars",X[[0,5,11,17,23]],N[[0,5,11,17,23]],24,WL_); [lowball("shoulder_bars",X[i],N[i]+s_*st.unit(X[-1]-X[0]),15,WL_) for i,s_ in ((0,-.8),(-1,.8))]
WL_={"B-chest":.62,"B-shoulder.L":.26,"B-upperArm.L":.12}
# ---- CINTURA E GONNA
BL=st.Tube([(1040,0,-55,402,294),(1190,0,-55,402,294)]); zb=lambda deg:BZ+(BL.at(BZ,deg)[0][...,1]+55)*math.tan(math.radians(TILT)); HP={"B-hips":.5,"B-spine":.5}
def on_belt(x,y,k,deg=0): a=np.asarray(deg,float)+np.degrees(np.asarray(x,float)/176); return BL.at(zb(a)+y,a,k)      # x mm lungo la cintura da deg, y in alto
def cintura():
    a=np.arange(0,360,3.); X,N=BL.at(zb(a),a,0); p=np.array([(-33,-8),(-34,-5),(-33,-1.5),(-30,0),(30,0),(33,-1.5),(34,-5),(33,-8)],float)
    b=Mesh("belt","Cinturone","Leather",LEA); b.add(st.sweep(X,N,p,True),HP,False); b.done(); g=np.arange(0,360,18.); X,N=BL.at(zb(g),g,60); LOW.append(dict(piece="belt",kind="band",half=33.5,closed=True,pair=False,rays=[r2([x,-n,(0,0,1)]) for x,n in zip(X,N)],w=HP))
    r=Mesh("belt_bronze","Fibbia e placche del cinturone","Brass",BRONZE)
    for y in (-29.5,29.5): X,N=BL.at(zb(a)+y,a,0); r.add(st.sweep(X,N,st.bead(7,3.6),True),HP,False)
    pyr=st.tile(np.array([(-20,-24),(-20,24),(20,24),(20,-24)],float),[(0,10),(.02,9.8),(.68,3.6),(.72,2.2),(.8,2.2),(.84,4.4),(.95,4.4),(1,3)])
    for d in (26,45.5,65,84.5,104,123.5,143): X,N=on_belt(0,0,0,d); r.add(put3(pyr,X,N),HP)
    # fibbia: cornice, quattro occhielli intrecciati a un anello
    e=st.soft([(-36,-40),(36,-40),(36,40),(-36,40)],7); X,N=on_belt(0,0,1); r.add(put3(st.tile(e,[(0,3.6),(.74,3.6),(.77,3),(.8,7.6),(.95,7.6),(1,5)]),X,N),HP,False)
    t=np.linspace(0,2*np.pi,700,endpoint=False); q=np.pi/4; x,y=12.2*np.cos(t)+11.4*np.cos(3*t),12.2*np.sin(t)-11.4*np.sin(3*t); kn=[st.even(np.stack([(x*math.cos(q)-y*math.sin(q))*1.,(x*math.sin(q)+y*math.cos(q))*1.12],1),1.6,True),st.even(np.stack([14*np.cos(t),15.5*np.sin(t)],1),1.6,True)]
    r.add(st.lace(kn,lambda x,y,h:on_belt(x,y,5+h),2.3,1.6,1.4),HP,False); X0,N0=on_belt(0,0,1); lowslab("belt_bronze",lambda x,y,h:put3(np.stack([x,y,0*x+h],-1),X0,N0),(-36,36),(-40,40),7.4,HP)
    # dietro: piastra lunga con la catena di anelli
    e=st.soft([(-80,-27),(80,-27),(80,27),(-80,27)],8); g=st.disk(st.even(e,4.,True),rows=14); rr=np.linspace(0,1,15)[:,None]*np.ones(g.shape[1]); inn=np.minimum(80-np.abs(g[...,0]),27-np.abs(g[...,1])); X,N=on_belt(g[...,0],g[...,1],np.where(inn<5.5,7.,4.),180); r.add(st.plate(X,N,6.,True),HP,False); r.add(st.lace(st.chain(7,18.5,11.2),lambda x,y,h:on_belt(x,y,4.+h,180),2.1,1.4,1.2),HP,False); r.done(); lowslab("belt_bronze",lambda x,y,h:on_belt(x,y,h,180)[0],(-80,-40,0,40,80),(-27,27),6.8,HP,set=1)
out=lambda z,k0,k1:k0+(k1-k0)*S01(-np.asarray(z,float),-1088,-1024)            # quanto un pezzo appeso si stacca appena sotto la cintura
FA=[(-39,1100),(-39,1046),(-25.5,998),(0,1038),(25.5,998),(39,1046),(39,1100)]
def fianchi():
    f_=Mesh("faulds","Piastre dei fianchi e grembiulino","Iron",BLUE); r=Mesh("fauld_rims","Bordi di bronzo dei fianchi","Brass",BRONZE); zl=lambda d:1044-204*np.sqrt(np.clip(1-(np.abs(d-91)/57)**2.2,0,1))
    d=91+57*np.sin(np.linspace(-np.pi/2,np.pi/2,61)); v=np.linspace(0,1,34)[:,None]; z=1096+(zl(d)[None]-1096)*v; kf=lambda z,d:out(z,1,17)+5*S01(-z,-1010,-850); rid=2.6*np.exp(-((d[None]-91)*3.6/15)**2)*S01(-z,-1070,-1030)
    X,N=SK.at(z,d[None],kf(z,d[None])+rid); f_.add(st.plate(X,st.normals(X,N),3.2),HP); c=st.even(np.r_[[(34,1092),(34,1062)],np.c_[d,zl(d)],[(148,1062),(148,1092)]]*(3.8,1),4.)/(3.8,1); X,N=SK.at(c[:,1],c[:,0],kf(c[:,1],c[:,0])-1); r.add(st.sweep(X,N,st.bead(13,6,3)),HP)
    for a,z in ((47,1050),(61,1056),(121,1056),(135,1050)): X,N=SK.at(z,a,kf(np.array(z*1.),a)); r.add(st.stud(X,N,6.6,5.5,12),HP)
    # grembiulino a zigzag sotto la fibbia
    fa=np.array(FA,float); d=np.linspace(-39,39,61); lo=np.interp(d,fa[1:-1,0],fa[1:-1,1]); z=1100+(lo[None]-1100)*np.linspace(0,1,18)[:,None]; ka=lambda z:out(z,-3,16); X,N=SK.at(z,d[None],ka(z)-1.4*np.exp(-(d/1.6)**2)[None]); f_.add(st.plate(X,st.normals(X,N),3.2),HP,False); f_.done()
    c=[]; [c.extend(st.even(np.array([a,b_])*(3.5,1),5.)[:-1]/(3.5,1)) for a,b_ in zip(fa[1:-1],fa[2:-1])]; c=np.array(c+[fa[-2]]); c=c[np.abs(c[:,0])<36.6]; X,N=SK.at(c[:,1],c[:,0],ka(c[:,1])-1); r.add(st.sweep(X,N,st.frame(13,6,3.)),HP,False); r.done()
def gonna():
    V,E=Mesh("skirt_plumes","Gonna di piume","Iron",BLUE),Mesh("skirt_plumes_edge","Filo della gonna di piume","Iron",EDGE); u=np.linspace(0,1,9)
    for over in (0,1):                                                       # più lunghe davanti e dietro, più corte e aderenti ai fianchi, dove passano le mani
        for i in range(12):
            a=i*30+(0 if over else 15); r=math.radians(a); m=abs(math.cos(r)); z1=(708-40*m**3) if over else (728-22*m**2); z=1096+(z1-1096)*u; k=(out(z,-9,1)+6*u if not over else out(z,-6,10)+7*u)*(1-.5*math.sin(r)**2*S01(u,.1,.4)); W=(98 if i%6==0 else 92) if over else 88
            X,N=SK.at(z,a,k); f_=st.feather(X,N,W,.62,.56,2.5,camber=.17,rib=(4.6,2.3),pitch=13,depth=.5,start=.2,beta=1.5,edge=4.6,fold=1.25); V.add(f_["vane"],{"skirt":1},False); E.add(f_["edge"],{"skirt":1},False); lowplume("skirt_plumes",f_,None,False,over,True)
    V.done(); E.done()
def fili(fn):                                                               # triangoli di un pezzo già costruito, None se manca
    q=os.path.join(R,"..",fn+".stl")
    if not os.path.exists(q): WAIT.append(fn); return None
    d=open(q,"rb").read(); return np.frombuffer(d[84:],dtype=np.dtype([("n","<f4",3),("v","<f4",(3,3)),("a","<u2")]),count=int.from_bytes(d[80:84],"little"))["v"].astype(float)
def fuori(T,Tb,t0,t1,dt,da,mx=99.):                                                 # quanto un pezzo costruito esce dal tubo Tb tra t0 e t1: griglia (posto, grado) -> funzione k(t, gradi)
    V=T.reshape(-1,3); i=2 if Tb.axis=="z" else 0; V=V[(V[:,i]>t0-dt)&(V[:,i]<t1+dt)&((V[:,0]>0)|(i==2))]; a,b,w,d=Tb.sec(V[:,i]); x,y=(V[:,0]-a)*2/w if i==2 else -(V[:,1]-a)*2/w,-(V[:,1]-b)*2/d if i==2 else (V[:,2]-b)*2/d
    q=np.hypot(x,y); o=(q-1)*(np.hypot(V[:,0]-a,V[:,1]-b) if i==2 else np.hypot(V[:,1]-a,V[:,2]-b))/q; g=np.degrees(np.arctan2(x,y) if i==2 else np.arctan2(y,x))%360; j=o<mx; o,g,V=o[j],g[j],V[j]; n,m=int(round((t1-t0)/dt))+1,int(360/da); K=np.full((n,m),-99.); u,v=np.clip(np.round((V[:,i]-t0)/dt).astype(int),0,n-1),np.round(g/da).astype(int)%m; np.maximum.at(K,(u,v),o)
    K=np.where(K<-50,np.median(K[K>-50]),K); K=np.maximum(K,np.maximum(np.roll(K,1,1),np.roll(K,-1,1))); K[1:-1]=np.maximum(K[1:-1],np.maximum(K[2:],K[:-2])); e=np.exp(-np.linspace(-1.6,1.6,5)**2); e/=e.sum(); K=sum(w_*np.roll(K,j,1) for j,w_ in zip(range(-2,3),e)); K=np.pad(K,((2,2),(0,0)),"edge"); K=sum(w_*K[2+j:2+j+n] for j,w_ in zip(range(-2,3),e))
    def k(t,deg): t,deg=np.broadcast_arrays(np.asarray(t,float),np.asarray(deg,float)); p=np.clip((t-t0)/dt,0,n-1.001); r=(deg%360)/da; i0,j0=p.astype(int),r.astype(int); fu,fv=p-i0,r-j0; return (K[i0,j0%m]*(1-fv)+K[i0,(j0+1)%m]*fv)*(1-fu)+(K[i0+1,j0%m]*(1-fv)+K[i0+1,(j0+1)%m]*fv)*fu
    return k
def orlo():                                                                  # treccia fra due cordoni, stesa sulle pieghe vere della tunica
    h=Mesh("hem_braid","Treccia d'osso dell'orlo","Bone",HORN); HT=st.Tube(TW); a=np.arange(0,360,1.6); z0=TW[0][0]; T=fili("coat"); K=fuori(T,HT,z0+4,z0+40,6.,3.) if T is not None else lambda t,d:0*np.asarray(d,float)+6
    def on(z): X=HT.at(z+0*a,a,K(z,a)+.4)[0]; t=st.unit(np.roll(X,-1,0)-np.roll(X,1,0)); return X,st.unit(np.cross(t,HT.at(z+4+0*a,a,K(z,a)+.4)[0]-X))
    X,N=on(z0+21); h.add(st.plait(X,N,25,42,4,6.6,1.9,True,.92,2.8,.6),{"skirt":1},False)
    for z in (4.5,37.5): X,N=on(z0+z); h.add(st.rope(X,N,6.6,18,2,True,6,4.),{"skirt":1},False)
    h.done()
# ---- TUNICA prugna: scultura di stoffa, il resto dell'outfit ci sta sopra
TW=[(652,0,-53,628,392),(690,0,-52,606,378),(738,0,-51,576,360),(800,0,-50,538,342),(860,0,-50,502,326),(960,0,-41,450,304),(1040,0,-48,406,280),(1085,0,-53,374,260),(1117,0,-55,364,256),(1168,0,-54,384,272),(1240,0,-50,400,282),(1290,0,-45,416,286),(1360,0,-40,452,290),(1420,0,-33,442,266),(1476,0,-22,418,232),(1520,0,-24,340,198),(1556,0,-33,232,176)]
SL=[(205,-2,1453,190,194),(232,6,1459,178,180),(256,15,1468,164,162),(280,22,1477,156,148),(304,24,1481,152,138),(340,18,1480,156,132),(380,9,1478,154,126),(420,3,1480,140,124),(460,4,1479,130,130),(500,10,1475,134,136),(540,14,1472,140,138),(570,16,1471,128,126),(590,17,1471,112,110),(610,18,1471,96,94),(640,18,1470,85,83),(690,17,1470,74,66),(722,14.5,1468,69,59)]      # manica: sbuffa sopra il bracciale; sotto va fino al polso, per chi porta la cotta senza guanti
def tunica():
    T0=[(604,0,-54,652,410)]+TW; shp=[limbZ(T0)+")","limb([[90, -14, 1480], [165, -6, 1449], [225, 2, 1455]], d: [[60, 166, 138], [60, 200, 196], [30, 190, 190]], pair: true, blend: 40)",limbX(SL)+", pair: true, blend: 34)","limb([[0, -36, 1566], [0, -41, 1589]], d: [[190, 168, 26], [175, 160, 12]], blend: 24)","limb([[92, 9, 1545], [79, 3, 1565], [63, -4, 1588]], d: [[56, 56, 30], [50, 50, 30], [46, 46, 12]], pair: true, blend: 14)"]
    slv=lambda x0,x1,a0,a1,w,by: ridge([onX(SL,x0+(x1-x0)*i/4,a0+(a1-a0)*i/4) for i in range(5)],w,by*1.7,w*.5,True)
    F_=[slv(*q) for q in ((262,300,-60,20,22,4.4),(300,352,-24,60,22,3.6),(326,372,160,284,22,4.6),(384,420,-78,58,19,4.8),(424,446,-70,72,17,5.2),(448,470,-84,64,16,5.4),(476,490,-80,78,16,5.6),(500,484,-88,66,16,5.2),(524,512,-66,76,17,5.4),(548,534,-96,40,17,5.4),(566,556,-30,96,15,5),(424,404,112,232,17,4.4),(506,530,98,232,17,5),(546,532,110,250,17,5.2),(566,560,100,214,15,4.8))]
    F_+=[crease([onZ(T0,z,a*k) for z,k in ((h_,.95),((h_+700)/2,.98),(700,1),(612,1.01))],by,30,10,ends=(1,0)) for a,by,h_ in ((9,8,850),(31,9.5,900),(54,8.5,940),(78,9.5,980),(101,8.5,985),(126,9.5,940),(149,8.5,900),(171,8,860),(-13,8.5,860),(-35,9,900),(-57,9.5,940),(-81,8.5,985),(-104,9.5,980),(-128,8.5,940),(-151,9.5,900),(-173,8,860))]      # pieghe della gonna
    void=["cut("+limbZ([(560,0,-54,640,396)]+[(z,a,b_,w-26,d-26) for z,a,b_,w,d in T0 if z<=960]+[(1000,0,-44,392,262)])+"), blend: 1)","cut("+limbZ(TRO)+"), blend: 1)","cut("+limbZ(LEG2[:3],4)+", pair: true), blend: 1)"]
    wool("coat","Tunica prugna",PLUM,shp+F_+void+[NECKCUT,"cut(%s, blend: 3)"%zed(1569,1800,700),"cut(%s, blend: 1.5)"%zed(400,TW[0][0]),"cut(%s, blend: 1)"%xz(box(716,900,1200,1800)+" + "+box(-900,-716,1200,1800),900)],14,Q("DC",2.6),BODY)
# ---- ELMO: calotta con la cresta di bronzo, fascia intrecciata, ali di piume sui lati, guance col filo chiaro, piume sulla nuca
HB=st.Tube([(1700,0,-38,222,246),(1742,0,-38,220,245),(1766,0,-38,215,241),(1792,0,-37,204,231),(1812,0,-36,188,215)]); CK=st.Tube([(1752,0,-38,221,246),(1700,0,-37,221,248),(1660,0,-36,217,248),(1620,0,-35,210,248),(1580,0,-34,200,248)]); NF=st.Tube([(1762,0,-38,222,247),(1720,0,-38,227,252),(1690,0,-37,236,262),(1660,0,-35,249,276),(1630,0,-32,266,297),(1590,0,-28,286,324)]); HE_={"B-head":1}
def dome(el,az,k=0):                                                         # calotta: el 0 alla base, 90 in cima, oltre 90 scende dall'altra parte; az come nei tronchi
    el,az=np.broadcast_arrays(np.asarray(el,float),np.asarray(az,float)); e,a=np.radians(el),np.radians(az); c=np.sign(np.cos(e))*np.abs(np.cos(e))**.9; h=np.sin(e); x,y,z=109*c*np.sin(a),-121.5*c*np.cos(a),133*h
    N=st.unit(np.stack([x/109**2,y/121.5**2,z/133**2],-1)); return np.stack([x,-38+10*h*h+y,1742+z],-1)+N*np.asarray(k,float)[...,None],N
def elmo():
    h=Mesh("helmet","Elmo del corvo","Iron",BLUE); b=Mesh("helmet_bronze","Fascia e cresta di bronzo","Brass",BRONZE); g=Mesh("helmet_trim","Filo delle guance","Bone",HORN)
    X,N=dome(np.linspace(0,90,44)[:,None],np.arange(0,360,5.)[None]); h.add(st.plate(X,N,3.,True),HE_,False)
    q=np.linspace(16,101,40); X,N=dome(q,0*q); b.add(st.sweep(X,N,st.frame(23,8.5,3.6,3.),wide=.92+.2*np.sin(np.pi*np.linspace(0,1,40))),HE_,False); X,N=dome(np.array(101.),np.array(0.),1); b.add(st.stud(X,N,18,14,22,.26),HE_,False)      # cresta fino alla cima, poi di ferro fino alla nuca
    q=np.linspace(103,163,30); X,N=dome(q,0*q); h.add(st.sweep(X,N,st.bead(24,8,3)),HE_,False)
    # fascia: due cordoni e la treccia a quattro capi
    a=np.arange(0,360,3.); X,N=HB.at(1766+0*a,a,1); b.add(st.sweep(X,N,np.array([(-26,-4),(-26,4),(-24.6,6.6),(-20.4,6.6),(-19,4),(-18,2.4),(18,2.4),(19,4),(20.4,6.6),(24.6,6.6),(26,4),(26,-4)],float),True),HE_,False); X,N=HB.at(1766+0*a,a,0); b.add(st.plait(X,N,32,50,4,5.6,1.5,True,.86,2.2,4.7),HE_,False)
    pl=st.tile(st.soft([(-12,-35),(12,-35),(12,35),(-12,35)],5),[(0,4.5),(.6,4.5),(.68,3.6),(.76,6.4),(.93,6.4),(1,4)]); X,N=HB.at(1764,93.,4.5); b.add(put3(pl,X,N),HE_)
    for z in (1748,1780): X,N=HB.at(z,93.,8); b.add(st.stud(X,N,5.6,5,12),HE_)
    # ali ai lati della calotta: tre piume distese all'indietro, le punte un po' staccate
    V,E=Mesh("helmet_plumes","Piume dell'elmo","Iron",BLUE),Mesh("helmet_plumes_edge","Filo delle piume dell'elmo","Iron",EDGE)
    for P_,W,k0,k1 in (([(84,12),(106,25),(131,30),(158,27)],44,1.5,6),([(70,14),(92,34),(120,44),(150,43)],46,3.5,9),([(58,15),(74,38),(102,55),(136,60)],46,5.5,12)):
        q=st.cr(P_,3); u=np.linspace(0,1,len(q)); X,N=dome(q[:,1],q[:,0],k0+(k1-k0)*u**1.6); f_=st.feather(X,N,W,.62,.5,2.1,camber=.24,pitch=9,depth=.5,fold=1.3); V.add(f_["vane"],HE_); E.add(f_["edge"],HE_); lowplume("helmet_plumes",f_,HE_)
    # nuca: due file di piume lunghe e strette che si aprono in fuori
    u=np.r_[0,.09,.2,.35,.5,.65,.82,1]
    for A_,z1,k0,k1,W in ((np.linspace(112,248,7),1613,-2.,2,51),(np.linspace(88,272,9),1600,1.,9.5,51)):
        for i,a in enumerate(A_): z=1752+(z1+(5 if i%2 else 0)-1752)*u; X,N=NF.at(z,180+(a-180)*(1+.05*u),(4.6 if abs(a-180)>90 else k0)+(k1-(4.6 if abs(a-180)>90 else k0))*np.minimum(1,u*2.2)**.8); f_=st.feather(X,N,W,.8,.5,2.4,camber=.05 if abs(a-180)>90 else .2,pitch=9,depth=.5,fold=1.3); V.add(f_["vane"],HE_,False); E.add(f_["edge"],HE_,False); lowplume("helmet_plumes",f_,HE_,False,1)
    V.done(); E.done()
    # guance: dalla tempia a sotto l'occhio, dritte ai lati della bocca, poi su verso la mascella
    G_=np.array([(56,1746),(47,1727),(31.5,1711),(27.5,1699),(26,1662),(25.5,1617),(29,1610),(58,1622),(82,1637),(103,1650),(106,1746)],float); m=1.92; O=st.even(st.soft(G_*(m,1),[1,8,9,8,1,4,5,8,8,4,1],3),3.,True); D_=st.disk(O,np.array([68*m,1686]),rows=16)
    X,N=CK.at(D_[...,1],D_[...,0]/m,2.4+2.2*np.exp(-((D_[...,0]/m-44)/9)**2)); h.add(st.plate(X,N,3.,True),HE_); t=st.even(st.soft(G_*(m,1),[1,8,9,8,1,4,5,8,8,4,1],3)[4:-4],3.); X,N=CK.at(t[:,1],t[:,0]/m,2.4+2.2*np.exp(-((t[:,0]/m-44)/9)**2)); g.add(st.sweep(X,N,st.bead(8,3.6,3.4)),HE_)
    h.done(); b.done(); g.done()
# ---- MANI: guanti e rinforzi del veterano; bracciale a lame curve come penne, coste di bronzo davanti e dietro, orlo a punta verso il gomito
def slice_(a,b_): exec(compile(bsrc[bsrc.index(a):bsrc.index(b_)],GB,"exec"),globals())
slice_("# ---- MANI","\nmani()\n"); VB=st.Tube(BR,"x"); FO={"B-forearm.L":1}
def bracciali():
    bump=lambda d:np.clip(1-np.abs(((np.asarray(d,float)-90+180)%360)-180)/88,0,1)**1.3; X1=738; xs=lambda g,d:g-bump(d)*np.interp(g,[592,640,700,X1],[17,27,24,0]); C_=[592,622,649,676,703,X1]
    def shell(fn,title,col,d0,d1,C_,lift):
        g=np.concatenate([np.r_[np.linspace(a,b_,9)[:-1],b_-.25] for a,b_ in zip(C_,C_[1:])]+[[X1]]); k=np.concatenate([.6+lift*np.r_[np.linspace(0,1,9)[:-1],1]**.8 for _ in C_[1:]]+[[.6]]); d=np.linspace(d0,d1,57); X,N=VB.at(xs(g[:,None],d[None]),d[None],k[:,None]); m=Mesh(fn,title,"Iron",col); m.add(st.plate(X,st.normals(X,N),3.),FO); m.done()
    shell("vambraces","Bracciali a penne",BLUE,2,178,C_,3.4); shell("vambraces_in","Lame interne dei bracciali",DARK,182,358,[592,642,690,X1],2.6)
    e=Mesh("vambraces_edge","Fili chiari dei bracciali","Iron",EDGE); d=np.linspace(5,175,45)
    for c in C_[1:-1]: X,N=VB.at(xs(c-1.6,d),d,3.4); e.add(st.sweep(X,N,st.bead(4.2,1.9,2.4)),FO)
    e.done(); b=Mesh("vambraces_bronze","Coste e orli dei bracciali","Brass",BRONZE); a=np.arange(0,360,4.); X,N=VB.at(xs(592,a)+1,a,1); b.add(st.sweep(X,N,st.bead(12,6.4,3.4),True),FO); X,N=VB.at(X1-5+0*a,a,1); b.add(st.sweep(X,N,st.bead(13,6.6,3.4),True),FO)
    for a in (0,180): x=np.linspace(594,X1-6,24); X,N=VB.at(x,a+0*x,1); b.add(st.sweep(X,N,st.bead(12.5,7.6,3.4)),FO)
    for a in (-38,218): X,N=VB.at(X1-19,float(a),2.6); b.add(st.stud(X,N,5.6,5,12),FO)
    b.done()
# ---- GAMBE: braghe e fascia del veterano in prugna scuro; ginocchiera a cinque punte con la costa
slice_("# ---- GAMBE","\ngambe()\n"); LK=st.Tube([q for q in LG if 540<q[0]<=800]+[(530,155,-26,184,197),(495,161,-15,184,197),(440,166,-3,184,198)]); KN={"B-thigh.L":.5,"B-shin.L":.5}
def ginocchia():
    zc,m=548,1.62; O=np.array([(0,636),(33,616),(53,600),(60,556),(50,512),(0,462),(-50,512),(-60,556),(-53,600),(-33,616)],float); kf=lambda d,z:8+13*np.maximum(0,1-np.abs(d)/56)**1.1+9*np.exp(-((z-560)/50)**2)
    at=lambda P_,k=0:LK.at(P_[...,1],P_[...,0]/m,kf(P_[...,0]/m,P_[...,1])+k); o=st.even(st.soft(O*(m,1),[5,6,9,9,12,16,12,9,9,6],4),3.,True); D_=st.disk(o,np.array([0,zc]),rows=18); X,N=at(D_); p=Mesh("knee_guards","Ginocchiere","Iron",BLUE); p.add(st.plate(X,st.normals(X,N,True),3.4,True),KN); p.done()
    r=Mesh("knee_rims","Bordi delle ginocchiere","Brass",BRONZE); X,N=at(o,-1); r.add(st.sweep(X,N,st.bead(12,6,4),True),KN)
    for d,z in ((47,594),(-47,594)): X,N=at(np.array([d*m,z],float)); r.add(st.stud(X,N,5.6,5,12),KN)
    r.done()
# ---- PIEDI: stivali e suole del veterano; schiniere con la costa e l'orlo a V, penne d'acciaio sul polpaccio, anelli di bronzo
slice_("# ---- PIEDI","\npiedi()\n"); GVT=st.Tube([(474,168,1,184,201),(462,168.5,4,182,199),(440,169,8,178,196),(400,170,13.5,173,191),(350,170,15.5,165,180),(300,171.5,13.5,150,163),(250,173,12,134,147),(205,173,13.5,121,135),(165,173,15,115,133),(140,172.5,13,119,143),(112,172,10,130,162)]); SH={"B-shin.L":1}
def schinieri():
    zt=lambda d:463-42*np.clip(1-np.abs(d)/62,0,1); zl=lambda d:150-24*(np.abs(d)/60)**1.6; side=lambda z:np.interp(z,[120,170,280,400,463],[60,54,55,62,64]); kg=lambda d:3+9*np.maximum(0,1-np.abs(d)/30)**1.1
    g=Mesh("shin_guards","Schinieri","Iron",BLUE); u=np.linspace(-1,1,61); v=np.linspace(0,1,56)[:,None]; d=u[None]*64; z=zt(d)+(zl(d)-zt(d))*v; d=u[None]*side(z); z=zt(d)+(zl(d)-zt(d))*v; X,N=GVT.at(z,d,kg(d)); g.add(st.plate(X,st.normals(X,N),3.),SH); g.done()
    V,E=Mesh("shin_plumes","Penne del polpaccio","Iron",BLUE),Mesh("shin_plumes_edge","Filo delle penne del polpaccio","Iron",EDGE); u=np.linspace(0,1,8)
    for a,W,z1,k0,k1 in ((88,66,178,3,4),(272,66,178,3,4),(132,78,160,6,7),(228,78,160,6,7),(180,84,148,10,11)): z=452+(z1-452)*u; X,N=GVT.at(z,a+0*z,k0+(k1-k0)*u); f_=st.feather(X,N,W,.78,.4,2.4,camber=.2,rib=(4.4,2.1),pitch=12,depth=.5,edge=4.6,fold=1.25); V.add(f_["vane"],SH); E.add(f_["edge"],SH); lowplume("shin_plumes",f_,SH)
    V.done(); E.done(); b=Mesh("shin_bronze","Orli e anelli degli schinieri","Brass",BRONZE)
    a=np.r_[-np.linspace(64,0,17)[:-1],np.linspace(0,64,17),np.arange(70,292,6.)]; q=((a+180)%360)-180; X,N=GVT.at(np.where(np.abs(q)<=64,zt(q),463),a,np.where(np.abs(q)<=64,kg(q),5.5+5.5*S01(np.abs(q),70,130))); b.add(st.sweep(X,N,st.frame(14,5.6,3,5),True),SH); i=np.linspace(np.argmax(a>=58),len(a)-1,9).astype(int); lowcord("shin_bronze",X[i],N[i],13,SH)
    X,N=GVT.at(np.where(np.abs(q)<=60,zl(q),126-4*np.cos(np.radians(a))),a,np.where(np.abs(q)<=60,kg(q)*.8,2.4-6.4*S01(np.abs(q),62,115))); b.add(st.sweep(X,N,st.bead(13,6,5),True),SH); lowcord("shin_bronze",X[i],N[i],13,SH)
    for s_ in (1,-1): z=np.linspace(458,128,46); X,N=GVT.at(z,s_*side(z),2.4); b.add(st.sweep(X,N,st.bead(10.5,6,4)),SH)
    b.done()
# ---- DETTAGLI IN PIÙ, pezzi a parte (extra_…): si vedono con e senza
def testa(c,F,U,k,beads=True):                                               # testina di corvo: c = centro del cranio, F = verso del becco, U = in alto, k = scala (lunga 47 k)
    F,U=(np.asarray(v,float) for v in (F,U)); F=st.unit(F); U=st.unit(U-F*(U@F)); put=lambda T:np.asarray(c,float)+T*k@np.stack([F,U,np.cross(F,U)]); o=[]
    def loft(Q,n=14): Q=st.cr(np.array(Q,float),5); P=np.c_[Q[:,0],Q[:,1],0*Q[:,0]]; o.append(put(st.sweep(P,np.tile([0,1.,0],(len(P),1)),st.circ(1,n),False,Q[:,2],Q[:,3])))      # (avanti, alto, mezza larghezza, mezza altezza)
    loft([(-15,-2.2,8.2,7.6),(-9,-.6,9.4,9),(-2,.8,10,10),(5,1.6,8.8,9),(10,1.4,6.4,7),(13.5,.6,4.8,5.2)]); loft([(8,2.2,5,4.6),(14,2.6,4.6,4.2),(20,2.2,3.7,3.6),(26,.6,2.6,2.8),(30.5,-2.4,1.5,1.7),(32.2,-5,.5,.6)],10); loft([(9,-3.2,4,2.4),(15,-2.8,3.4,2),(21,-2.6,2.3,1.4),(25,-3,.8,.6)],8)
    for s_ in (1,-1):
        o.append(put(st.ball((4.4,3.6,s_*8),2.7,10))); q=st.cr(np.array([(-1,6.6,7),(4,7.6,7.4),(9,6.2,5.6),(12.5,4.4,4.2)],float)*(1,1,s_),4); o.append(put(st.sweep(q,st.unit(q-(2,0,0)),st.circ(1.15,6))))      # occhio e sopracciglio
    if beads:
        for x,r,y in ((-10.5,9.9,-1),(-14.5,9,-2.1)): a=np.linspace(0,2*np.pi,22,endpoint=False); q=np.stack([0*a+x,y+r*.96*np.cos(a),r*np.sin(a)],1); o.append(put(st.sweep(q,np.stack([0*a,np.cos(a),np.sin(a)],1),st.circ(1.5,6),True)))      # collarini
    return np.concatenate(o)
def extra():
    # la cresta dell'elmo finisce in una testa di corvo che guarda avanti, come negli elmi vichinghi
    m=Mesh("extra_crest","In più: testa di corvo sulla fronte","Brass",BRONZE); (p,q),(n,_)=dome(np.array([25.,12.]),np.array([0.,0.]),np.array([8.,8.])); m.add(testa(p,q-p,n,1.5),HE_,False); m.done()
    m=Mesh("extra_torc","In più: teste di corvo sulla collana","Brass",BRONZE); X,N=GTT.at(np.array([zlow(20.)+1,zlow(12.)+2]),np.array([20.,12.]),np.array([8.5,9.5])); m.add(testa(X[0],X[1]-X[0],N[0],1.25),CH); m.done()
    # fili di bronzo intarsiati: catena di anelli sui fianchi, giro interno sulle ginocchiere, penne a V sugli schinieri
    m=Mesh("extra_inlay","In più: intarsi di bronzo","Brass",BRONZE); kf=lambda z,d:out(z,1,17)+5*S01(-z,-1010,-850)+2.6*np.exp(-((d-91)*3.6/15)**2)*S01(-z,-1070,-1030); rr=lambda z:SK.sec(z)[3]/2*math.pi/180
    def fianco(x,y,h): z=968+y; d=91+x/rr(z); return SK.at(z,d,kf(z,d)+h)
    b_=44.; t=np.linspace(np.pi/2,-np.pi/2,60)[:-1]; A3=[(a+np.pi,b_*np.stack([math.cos(a)/3**.5+np.cos(a+np.pi+t),math.sin(a)/3**.5+np.sin(a+np.pi+t)],1)) for a in np.radians([-90,-210,-330])]; tr=st.even(np.concatenate([q for _,q in A3]),1.6,True); tr=(np.roll(tr,2,0)+2*np.roll(tr,1,0)+3*tr+2*np.roll(tr,-1,0)+np.roll(tr,-2,0))/9; t=np.linspace(0,2*np.pi,400,endpoint=False)
    m.add(st.lace([tr,st.even(np.stack([32.*np.cos(t),32.*np.sin(t)],1),1.6,True)],lambda x,y,h:fianco(x,y-22,h),3.,1.5,1.3,True,8),HP)                 # nodo a tre punte attraversato da un anello
    zl=lambda d:1044-204*np.sqrt(np.clip(1-(np.abs(d-91)/57)**2.2,0,1)); d=91+45*np.sin(np.linspace(-np.pi/2,np.pi/2,61)); c=st.even(np.c_[d*3.8,np.maximum(zl(91+(d-91)*57/45)+16,858)],4.)/(3.8,1); X,N=SK.at(c[:,1],c[:,0],kf(c[:,1],c[:,0])); m.add(st.sweep(X,N,st.bead(4.4,1.8,1.5)),HP)
    kg_=lambda d,z:8+13*np.maximum(0,1-np.abs(d)/56)**1.1+9*np.exp(-((z-560)/50)**2); O=np.array([(0,614),(25,599),(37,586),(43,555),(35,526),(0,494),(-35,526),(-43,555),(-37,586),(-25,599)],float); q=st.even(st.soft(O*(1.62,1),[4,5,7,7,9,10,9,7,7,5],3),3.,True); X,N=LK.at(q[:,1],q[:,0]/1.62,kg_(q[:,0]/1.62,q[:,1])+.2); m.add(st.sweep(X,N,st.bead(4.2,1.7,1.5),True),KN)
    kg=lambda d:3+9*np.maximum(0,1-np.abs(d)/30)**1.1
    for i in range(4): w=42-i*7; d=np.linspace(-w,w,31); z=392-i*21-42*np.clip(1-np.abs(d)/62,0,1)+i*2; X,N=GVT.at(z,d,kg(d)+.2); m.add(st.sweep(X,N,st.bead(4.2,1.7,1.5)),SH)
    m.done()
    # scarpe a penne: tre lame a punta sul collo del piede, quella dietro copre quella davanti; il tubo corre lungo il piede (posto = -y, lati = x)
    FT=st.Tube([(50,169,25,114,138),(60,169,25,114,136),(88,170,25,116,120),(112,170,25,124,112),(136,170,25,124,96),(160,169.5,25,121,80),(172,169,25,116,71),(184,168,25,106,61),(196,167,25,94,50),(208,167,25,74,35),(216,167,25,50,24)],"x"); W3=lambda P:np.stack([P[...,1],-P[...,0],P[...,2]],-1); T=fili("boots"); K=fuori(T[(T[:,:,0]>0).all(1)][:,:,[1,0,2]]*(-1,1,1),FT,56,212,6.,5.,13.) if T is not None else lambda t,d:0*np.asarray(d,float)+6
    V,E=Mesh("extra_shoes","In più: lame a penna sugli stivali","Iron",BLUE),Mesh("extra_shoes_edge","In più: filo delle lame sugli stivali","Iron",EDGE); u=np.linspace(-1,1,41)
    for t0,t1,w,k0,k1,b_ in ((137,203,66,.6,1.6,{"B-toe.L":1}),(98,154,68,1.,4.2,{"B-foot.L":.55,"B-toe.L":.45}),(59,114,70,1.6,5.4,{"B-foot.L":1})):
        v=np.linspace(0,1,18)[:,None]; d=90+u[None]*w; tip=(t1-t0)*.46*(1-np.abs(u[None])**1.2); back=6*np.abs(u[None])**2; t=(t0+back)+((t1-(t1-t0)*.46+tip)-(t0+back))*v; k=k0+(k1-k0)*v+1.6*np.exp(-((d-90)/7)**2)
        X,N=FT.at(t,d,K(t,d)+k); X,N=W3(X),W3(N); V.add(st.plate(X,st.normals(X,N),2.6),b_); q=X[-1]; m=st.normals(X,N)[-1]; E.add(st.sweep(q,m,st.bead(4.4,2,2.6)),b_)
    V.done(); E.done()
    # ricamo d'osso sulla manica, sopra il bracciale: denti di lupo tra due fili doppi
    T=fili("coat"); m=Mesh("extra_embroidery","In più: ricamo sulle maniche","Bone",HORN); TS=st.Tube(SL,"x"); K=fuori(T,TS,470,572,3.,4.) if T is not None else lambda t,d:0*np.asarray(d,float)+4
    on=lambda x,d:TS.at(x,d,K(x,d)+.3); a=np.arange(0,360,3.)
    for x in (497,503,539,545): X,N=on(x+0*a,a); m.add(st.sweep(X,N,st.bead(2.6,1.3,1.4),True))
    n=18; a=np.arange(0,360,360/n/6); x=521-13*(np.abs(((a*n/360)%1)*2-1)*2-1); X,N=on(x,a); m.add(st.sweep(X,N,st.bead(3.,1.5,1.4),True))
    for i in range(n):
        for dx,o in ((9,0),(-9,.5)): X,N=on(521.+dx,(i+o)*360/n); m.add(st.stud(X,N,2.6,1.6,8))
    m.done()
# ---- TUTTO
corazza(); stemma(); gorgiera(); spalle(); dorso(); cintura(); fianchi(); gonna(); orlo(); elmo(); bracciali(); ginocchia(); schinieri(); tunica(); extra()
WOOL=PLUM2
for q,fn_ in ((("gloves","glove_pads"),mani),(("trousers","waist","knee_straps"),gambe),(("boots","soles"),piedi)): ONLY=q; fn_()
ONLY=None; WAIT[:]=[q for q in WAIT if q in P]; LOW[:]=[q for q in LOW if q.get("piece") in P]
# ---- montaggio: come nella base, coi pezzi di questo outfit
end=src[i1:]; a_=end.index("\nP=["); b_=end.index("\n",a_+1); PP=["mannequin"]+P
exec(compile((end[:a_]+"\nP=%r"%PP+end[b_:]).replace("Outfit cacciatore, base","Outfit del corvo, acciaio e bronzo").replace("Compare hoods","Confronta bordi").replace("2026-12-23T10:00:00Z","2026-12-24T15:39:23Z").replace("Quale cappuccio sta meglio","Bronzo o argento sui bordi"),G,"exec"))
for q in os.listdir(R):
    if q.endswith(".part.txt") and q[:-9] not in PP: os.remove(os.path.join(R,q))
json.dump(LOW,open(os.path.join(R,"..","low.json"),"w")); json.dump({k:[list(map(float,p)) for p in v] for k,v in LINES.items()},open(os.path.join(R,"..","lines.json"),"w")); json.dump(RIG,open(os.path.join(R,"..","rig.json"),"w"))
print("PEZZI",len(P),"triangoli scritti qui",sum(sum(v["tri"]) for v in RIG.values()),{k:sum(v["tri"]) for k,v in RIG.items()})
if WAIT: print("MANCANO",*sorted(set(WAIT)),"(costruirli e rilanciare)")
