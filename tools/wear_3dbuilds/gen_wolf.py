# Outfit del signore dei lupi (epico): pelle di lupo, cuoio nero a strati, rosso scuro, argento e osso. Sezioni della base (gen_hunter.py), aiuti dell'esploratore (gen_explorer.py), pelo da pelt.py.
# gen_wolf.py <project> <body.json>; di solito lo chiama build.sh. Pelo, cuciture e pezzi appoggiati si posano sui capi già costruiti: cambiato un capo si lancia due volte
import os,sys,math,json,random,base64
import numpy as np
TOOLS=os.environ.get("TOOLS") or os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,TOOLS); __file__=GX=os.path.join(TOOLS,"gen_explorer.py"); xsrc=open(GX,encoding="utf-8").read()
for a_,b_ in (("# Outfit dell'esploratore","# ---- GIACCA"),("# ---- RICAMI appoggiati","hemr=[]"),("# ---- TESTA E MANI","# ---- CAPPELLO")): exec(compile(xsrc[xsrc.index(a_):xsrc.index(b_)],GX,"exec"))      # sezioni, ricami, cordoni, placche, fibbie, proiezioni
import pelt
SCULPT=os.path.join(TOOLS,"../../art/wear_bases/hunter/wolf/sculpt")
# ---- TINTE: scure e poco sature; il cuoio non è mai nero pieno, sennò dalla camera di gioco i pezzi si impastano
LEA,LEA2,LEAD,EDGE="#3f3b3a","#4d4643","#2e2b2b","#57504c"                    # cuoio: capi, pezzi sopra, guanti e suole, bordi e cuciture
WOOL,WOOL2="#3a3c41","#45474d"                                              # lana nera: maniche e braghe; coste e fodere
RED,RED2="#5a282d","#6d383a"                                                # rosso scuro spento; il suo bordo
BROWN,BROWN2="#54392c","#6a4a38"                                             # cinghie brune
FURD,FURM,FURL="#505257","#7d7f84","#aeb0b3"                                 # pelo: fondo (il guscio sotto), ciocche, punte chiare
SILVER,SILVD,IVORY="#b0b3b8","#8a8d93","#ddd0b6"
silver=lambda fn,t_,items,bl,det,*e: part(fn,t_,"Silver",10490,SILVER,"bought",items,bl,det,*e)
# ---- capi già costruiti: accanto a project/, sennò quelli approvati in SCULPT. Se manca, il pezzo che ci si appoggia aspetta il secondo giro
def where(name):
    for p in (os.path.join(R,"..",name+".stl"),os.path.join(SCULPT,name+".stl")):
        if os.path.exists(p): return p
WAIT=[]
def ready(*names):
    m=[n for n in names if not where(n)]; WAIT.extend(m); return not m
# ---- PELO che copre una superficie: pettine e ciocche di pelt.py
_SK={}
def skin_(name): _SK[name]=_SK.get(name) or pelt.Skin(where(name)); return _SK[name]
def inside(pts,x,z):                                                        # punti dentro una sagoma
    o=np.zeros(len(x),bool)
    for (x0,z0),(x1,z1) in zip(pts,pts[1:]+pts[:1]): m=(z0>z)!=(z1>z); o^=m&(x<(x1-x0)*(z-z0)/((z1-z0) or 1e-9)+x0)
    return o
ramp=lambda v,a,b: (lambda u:u*u*(3-2*u))(np.clip((v-a)/(b-a),0,1))          # 0 sotto a, 1 sopra b
def furs(fn,title,tris,cols,pair=False,**game):
    """ciocche già fatte -> un pezzo per tinta: fn, fn_light, …; pair = anche a specchio; game = count e wide delle carte per il gioco (pelt.cards), senza restano le frange già scritte in LOW"""
    if game: LOW.append(dict(kind="fur",cards=pelt.cards(**game),pair=pair)); print("CARTE",fn,len(LOW[-1]["cards"]),"(coppia)" if pair else "")
    pelt.AXES.clear()
    for q in LOW: q.setdefault("piece",fn)
    for k,T in tris.items():
        n=fn+("_"+k if k else ""); T=np.concatenate([T,(T*(-1,1,1))[:,::-1]]) if pair else T; d=pelt.stl(T); open(os.path.join(R,"..",n+".stl"),"wb").write(d); open(os.path.join(R,n+".stl.txt"),"w",newline="").write(base64.b64encode(d).decode())
        P.append(n); open(os.path.join(R,n+".part.txt"),"w",encoding="utf-8",newline="\n").write('partdown 2\npart "%s" {\n  material "Wool" (density: 350 kg/m3)\n  color "%s"\n  made by cut then sew\n\n  // Pelliccia a ciocche, pettinata lungo la superficie che copre\n  body = import("%s.stl")\n}\n'%(title+(", punte chiare" if k=="light" else ", fondo" if k=="dark" else ""),cols[k],n)); print("PELO",n,len(T),"triangoli")
def merge(*T):                                                              # più pettinate -> un pezzo solo, tinta per tinta
    return {k:np.concatenate([q[k] for q in T if k in q]) for k in dict.fromkeys(k for q in T for k in q)}
def rim_line(name,pts,inset=7,side=-1,out=(0,0,-1),mix=(.75,.75),n=90):      # bordo di un pezzo costruito, visto di fronte (x, z) -> linea per pelt.brim: punto sulla superficie, fuori, verso del pelo (mix: quanto oltre il bordo, quanto in giù)
    at,T_=along([((x,0,z),(0,-1,0),(0,0,1)) for x,z in pts]); q=np.array([at(T_*i/n,0) for i in range(n+1)]); t_=np.gradient(q,axis=0); t_/=np.linalg.norm(t_,axis=1)[:,None]; o=np.c_[t_[:,2],0*t_[:,0],-t_[:,0]]; o=o*np.where((o*np.array(out)).sum(1)<0,-1,1)[:,None]; i=q-o*inset
    Y=np.array([p[1] for p in seen_from(name,side,[(a,b_) for a,_,b_ in i])]); p,N,_=skin_(name).near(np.c_[i[:,0],Y,i[:,2]]); return [(a,b_,_m((mix[0],e),(mix[1],(0,0,-1)))) for a,b_,e in zip(p,N,o)]
def coat_(P):                                                               # quanto è chiaro il manto: una striscia scura continua dalla fronte alla nuca, alla schiena e alla coda, i fianchi appena più chiari, chiazze larghe
    x,y,z=np.asarray(P,float).T; back=1/(1+np.exp(-(y+95)/12)); return (1.06-.40*np.exp(-(x/(34+.05*np.clip(1850-z,0,700)))**2)*back)*(1+.05*np.sin(x/47+z/83)+.05*np.sin(z/61-x/71+y/53))
def lowfur(C,L,every=45.,pair=False,roll=10,lift=.4,**k):                     # righe di frange per il gioco
    for l,cl in pelt.rows(C,every,**k): LOW.append(dict(kind="fur",line=l,closed=cl,pair=pair,L=L,roll=roll,lift=lift))
# ---- MANTELLO di pelo: guscio aperto davanti, dal collo a metà braccio, a punta dietro; collo folto che sta su anche senza cappuccio
MFP=[(56,1700),(58,1600),(62,1560),(74,1490),(92,1446),(124,1406),(168,1386),(212,1392),(250,1404),(280,1430),(296,1470),(302,1520),(302,1700)]                       # davanti, metà destra di chi guarda
MBH=[(0,1284),(46,1300),(104,1338),(166,1374),(212,1392),(250,1404),(280,1430),(296,1470),(302,1520),(302,1700)]; MBP=MBH+[(-x,z) for x,z in MBH[:0:-1]]
def mantello():
    W_=[limbZ(COATX)+")",c[1],c[2],"limb([[150, -6, 1456], [200, -1, 1455], [240, 2, 1455], [285, 6, 1458], [324, 9, 1462]], d: [[20, 214, 222], [20, 226, 234], [20, 230, 238], [20, 226, 234], [14, 218, 226]], pair: true, blend: 8)","raise(%s, by: 10, blend: 1)"%ALL2,limbZ(MANT[3:])+", blend: 16)"]
    wool("mantle","Mantello, guscio",FURD,[grp(W_+["keep(%s, blend: 0)"%grp([FR(both(MFP)),BK(pol(MBP))])],", blend: 10"),"cut("+limbZ(COATX,4)+"), blend: 0)","cut("+limbX([(150,-6,1456,196,204),(224,2,1456,206,214),(262,4,1460,206,214),(340,10,1464,202,210)])+", pair: true), blend: 0)",NECKCUT],.5,Q("DM",2.6))
    if not ready("mantle"): return
    def fd(P_,N):                                                          # giù sul petto e sulla schiena, verso la mano sopra le braccia
        x=P_[:,0]; a=np.abs(x); fr=P_[:,1]<-48; return np.c_[np.sign(x)*(np.where(fr,.30,.26)*np.minimum(a,110)/90+np.where(fr,1.9,2.2)*ramp(a,135,225)),0*x,-1+0*x]
    def out(P_,N): x,z=P_[:,0],P_[:,2]-8; return np.where(P_[:,1]<-48,~(inside(MFP,x,z)|inside(MFP,-x,z)),~inside(MBP,x,z))          # 8 mm prima dell'orlo obliquo: sennò le linee girano sullo spessore e corrono lungo il bordo
    C=pelt.comb(skin_("mantle"),[onZ(MANT,1588,a,1.10) for a in np.linspace(36,324,150)],fd,out,step=6,n=70,over=22); K=dict(strands=4,lift=.16,tints=(("",.78),("light",.22)))
    T=[pelt.locks(C,L=88,W=24,every=29,seed=3,size=lambda s,u,P_:.62+.38*ramp(s,20,100),**K)]
    for s_ in (1,-1): T.append(pelt.locks(pelt.brim(rim_line("mantle",[(s_*x,z) for x,z in ((58,1601),(58.5,1590),(60,1578),(64,1545),(74,1490),(92,1446),(124,1406),(168,1386))],out=(-s_,0,-.6)),n=22,back=3,drop=.3),L=58,W=22,every=14,seed=5+s_,**K))      # davanti scavalca il bordo
    for s_ in (1,-1):                                                       # orlo sotto l'ascella e lungo il braccio, davanti e dietro: le punte vanno verso la mano e scavalcano il bordo
        for sg in (-1,1): T.append(pelt.locks(pelt.brim([(p,n,_m((.62,d),(.78,(s_,0,0)))) for p,n,d in rim_line("mantle",[(s_*x,z) for x,z in ((150,1387),(180,1388),(212,1393),(250,1405),(278,1430),(292,1462))],inset=9,side=sg,out=(0,0,-1),mix=(1,.1),n=60)],n=20,back=3,drop=.2),L=62,W=22,every=13,seed=31+s_+3*sg,**K))
    pelt.LONG=.85                                                           # nel gioco il collo sta dentro il cappuccio: ciuffi corti, sennò lo bucano
    for z,k,o_,u_,L_,sd in ((1586,3,.75,.75,50,9),(1597,-3,1.,.30,46,10),(1600,-13,.75,.75,38,11)):                                                # collo: tre giri, sale e ricade in fuori
        T.append(pelt.locks(pelt.brim([(p,n,_m((o_,n),(u_,(0,0,1)))) for p,n,_ in ringZ(MANT,z,k,a0=30,a1=330,n=116)],n=20,back=2,drop=1.15),L=L_,W=19,every=11,seed=sd,**K))
    furs("fur_mantle","Pelo del mantello",merge(*T),{"":FURM,"light":FURL},count=330,least=18,tone=coat_,need=lambda P_:1+2*np.exp(-((np.abs(P_[:,0])-145)/65)**2)*ramp(P_[:,2],1440,1500)); pelt.LONG=1.2
mantello()
# ---- GIACCA: tunica rosso scuro sotto, giacca di cuoio coi risvolti e la gonna aperta, seconda falda dietro, bordi a treccia, losanghe imbottite sul dorso, spallacci a due lame, punte sotto l'orlo
def giacca():
    sh=lambda S_,k:[(z,a,b_,w+2*k,d+2*k) for z,a,b_,w,d in S_]                                    # sezioni k mm più in fuori
    flip=lambda P_:P_+[(-x,z) for x,z in P_[::-1]]; two=lambda a,b_:box(a,b_,1240,1700)+" + "+box(-b_,-a,1240,1700)
    back=lambda x,z,S_: (lambda c_,y,w,d:(x,y+d/2*math.sqrt(max(0,1-(2*(x-c_)/w)**2)),z))(*sec(S_,z))
    def cr(P_,n=5):                                                        # curva morbida per i punti dati
        o=[]
        for i in range(len(P_)-1):
            q=[P_[max(0,i-1)],P_[i],P_[i+1],P_[min(len(P_)-1,i+2)]]; o+=[tuple(.5*(2*b_+(c_-a)*u+(2*a-5*b_+4*c_-d)*u*u+(3*b_-a-3*c_+d)*u**3) for a,b_,c_,d in zip(*q)) for u in (k/n for k in range(n))]
        return o+[P_[-1]]
    def crease(pts,by,bl,d=3.5,ax=(0,-50),ends=(1,1)):                      # piega: filo sottile e sfumatura larga; i capi affondano verso l'asse, così la piega nasce e muore piano (ends: quale capo)
        n=len(pts)-1; o=[]
        for i,p in enumerate(pts):
            k=bl*max((1.05 if i==0 else .4 if i==1 and n>2 else 0)*ends[0],(1.05 if i==n else .4 if i==n-1 and n>2 else 0)*ends[1]); v=_u((ax[0]-p[0],ax[1]-p[1],0)); o.append((p[0]+v[0]*k,p[1]+v[1]*k,p[2]))
        return "raise(limb(%s, d: %s), by: %s, blend: %s)"%(f(o),f(d),f(by),f(bl))
    CW=[(690,0,-52,592,368)]+COATX; TU=[(z,a,b_,w+2*k,d+2*k) for z,a,b_,w,d in CW for k in (-8+3*float(ramp(z,960,1040)*(1-ramp(z,1120,1180))),)]
    TSOL=[limbZ(TU)+")","limb([[90, -14, 1486], [165, -6, 1452], [190, 0, 1453]], d: [[60, 160, 128], [60, 200, 208], [12, 202, 210]], pair: true, blend: 40)","limb([[0, -36, 1568], [0, -41, 1594]], d: [[206, 182, 26], [184, 170, 12]], blend: 22)"]     # quello che sta sotto la giacca: superficie della tunica
    TS_=let("under",TSOL); SV="cut("+limbX([(158,-8,1458,166,180)]+SLEEVE[:5],3)+", pair: true), blend: 1)"
    # sagome (x, z) viste di fronte e da dietro, metà destra di chi guarda
    V=cr([(0,1286),(8,1302),(26,1354),(42,1420),(55,1490),(62,1560),(65,1612),(66,1720)]); LO=cr([(0,1278),(34,1306),(70,1343),(101,1384),(122,1428),(132,1474),(131,1522),(118,1572),(98,1614),(66,1720)])      # scollo; bordo di fuori del risvolto
    FE=cr([(40,1096),(46,1060),(58,1000),(74,920),(92,830),(111,741)]); FH=[(111,741),(180,747),(250,752),(300,757)]           # apertura davanti e suo orlo
    OB=cr([(112,1096),(124,1040),(150,960),(182,870),(214,790),(238,731)]); OH=[(238,731),(262,746),(284,755),(300,757)]      # falda di fuori, dietro: bordo e orlo
    TE=cr([(0,998),(14,946),(44,852),(78,772),(104,717)]); TH_=[(104,717),(150,728),(200,737),(250,743),(300,745)]             # falda di sotto, a punta
    off_=[(420,757),(420,560)]; FC=flip(FE+FH[1:]+off_); BC=flip(OB+OH[1:]+off_); TC=flip(TE+TH_[1:]+[(420,745),(420,560)]); LINES.update(front=FE+FH[1:],backflap=OB+OH[1:],tail=TE+TH_[1:],neck=V)
    # ---- giacca
    folds=[]
    for deg,by,h_ in ((49,10,985),(66,7,930),(82,13,1020),(103,12,1035),(121,8,960),(-47,10,980),(-65,8,935),(-80,12,1015),(-101,13,1040),(-120,8,965)): folds.append(crease([onZ(CW,z,deg*k) for z,k in ((h_,.95),((h_+850)/2,.975),(840,1),(690,1.01))],by,32,9,ends=(1,0)))
    rnd=random.Random(4)
    for s_ in (1,-1):                                                      # arricciatura sopra il cinturone, e pieghe lunghe che tirano dal fianco verso l'ascella
        for a,da,h_,by in ((40,9,1222,3.2),(57,-7,1246,3.6),(75,11,1270,3.8),(94,-9,1240,3.4),(112,8,1262,3.4),(130,-6,1218,2.6)):
            e=rnd.uniform(-2,3); folds.append(crease([onZ(COATX,z,s_*(a+da*u+e*u*u)) for z,u in ((1148,0),(1174,.3),((1174+h_)/2,.65),(h_,1))],by,21,3))
        for q,by in (([(1180,38),(1226,58),(1280,78),(1344,94)],5),([(1190,72),(1240,90),(1300,101),(1360,104)],4.4),([(1402,68),(1366,52),(1334,38),(1310,28)],3.6),([(1398,116),(1346,128),(1300,132)],3.4)): folds.append(crease([onZ(COATX,z,s_*a) for z,a in q],by,20,3))
    CTX=[limbZ(CW)+")",c[1]]+folds; COAT_=let("coat",CTX); CO="cut(coat(), blend: 0)"
    hide("coat","Giacca di cuoio",LEA,CTX+["cut(under(), blend: 0)",SV]+["cut(%s, blend: 1.4)"%q for q in (FR(pol(flip(V))),FR(pol(FC)),BK(pol(BC)))],14,Q("DC",2.5),BODY,TS_)
    # ---- tunica: colletto, abbottonatura, pieghe morbide e spacco; dove la giacca la copre non c'è
    tf=[crease([front(x*k,z,TU) for k,z in ((.42,1125),(.5,1060),(.62,1000),(.8,890),(1.02,764))],by,13,6,ends=(1,0)) for x,by in ((-84,5),(-60,6.5),(-36,6),(-17,4),(17,4.5),(38,6),(62,6.5),(85,5))]
    tf+=[crease([front(*q,TU) for q in l],2.8,12) for l in ([(-46,1520),(-28,1440),(-12,1350)],[(48,1510),(34,1430),(16,1340)],[(-54,1470),(-38,1400),(-18,1322)],[(56,1450),(40,1385),(20,1312)])]
    PLK=["raise(%s, by: 2.2, blend: 1.6)"%xz(box(-300,300,1566,1720),900)]
    SP=[(1.6,1004),(4,930),(8,850),(14,740)]; BIB=[(120,1700),(120,1520),(88,1440),(80,1300),(92,1200),(140,1110),(262,1090),(300,740)]
    wool("tunic","Tunica",RED,TSOL+tf+PLK+["cut("+limbZ(TRO)+"), blend: 1)","cut("+limbZ(LEG2[:3],4)+", pair: true), blend: 1)",NECKCUT,"cut(%s, blend: 1.4)"%FR(pol(flip(SP))),"cut(%s, blend: 1.4)"%xz(box(-460,460,560,772),900),
      "cut(slab(rect(900, 1000, center: [0, 1040]), 400, on: xz, round: 0.5, at: [0, 172, 0]), blend: 1.4)","keep(%s, blend: 1.4)"%xz(pol(flip(BIB)),900)],14,Q("DTU",2.4),BODY)
    # ---- seconda falda dietro, a punta, sotto quella di fuori
    TIN=sh(TU,-6); TLS=[limbZ(TU)+")"]; TL_=let("tail",TLS)
    hide("tails","Falde di sotto",LEA2,TLS+["cut("+limbZ(TIN)+"), blend: 0)","cut(%s, blend: 1.4)"%BK(pol(TC)),"cut(slab(rect(900, 1600, center: [0, 1100]), 400, on: xz, round: 0.5, at: [0, -226, 0]), blend: 1.4)","cut(%s, blend: 0)"%xz(box(-460,460,1098,1800),900)],1,Q("DTL",2.2))
    # ---- risvolti: strato di cuoio che gira sullo scollo; sotto continua la striscia della chiusura, il sinistro sopra il destro
    WR=cr([(-1.5,1284),(-9,1258),(-17,1222),(-23,1180),(-25,1150)]); WO=cr([(34,1306),(23,1282),(15,1256),(10,1222),(6,1180),(5,1150)])                    # bordo della chiusura, e l'altro lato della striscia
    Vi=[(x-2.5,z) for x,z in V]; LR=Vi[::-1]+WR[1:]+WO[::-1]+[p for p in LO if p[1]>1307]; LL=[(-x,z) for x,z in Vi+LO[::-1]]; LINES.update(lapel=LR,lapel_left=LL)
    lay=lambda P_,k:grp([limbZ(CW)+")",c[1]]+folds[10:]+[R_(ALL2,k,1),R_(FR(both([(x-10,z) for x,z in V if z>1300]+[(x+6*float(ramp(z,1300,1390)),z) for x,z in V[::-1] if z>1300])),2.6,10),"keep(%s, blend: 0)"%FR(pol(P_))],", blend: 14")
    hide("lapels","Risvolti",LEA2,[lay(LL,3.4),lay(LR,5.2),CO,"cut(under(), blend: 0)"],.3,Q("DLP",1.7),"",COAT_+TS_)
    # ---- losanghe imbottite sul dorso, dal cinturone fin sotto il mantello; le rosse a V lungo l'orlo del pelo
    LW,LH=62,98; loz=([],[]); arc={}
    def X(u,z): arc[z]=arc.get(z) or arcs(COATX,z,180)[0]; return onZ(COATX,z,arc[z](u))[0]
    for j in range(-1,6):
        for i in range(-3,4):
            u=(i+(.5 if j%2 else 0))*LW; z=1178+j*LH/2; a=round(2*abs(u)/LW)
            if abs(u)<=172: loz[(a-j)%6==2].append([(-X(u+du,min(1500,max(1125,z+dz))),z+dz) for du,dz in ((0,-LH/2+3),(LW/2-1.9,0),(0,LH/2-3),(-LW/2+1.9,0))])
    PN=flip([(143,1165),(153,1210),(164,1262),(173,1320),(179,1372),(181,1432)]); LINES.update(loz_dark=[p for q in loz[0] for p in q],loz_red=[p for q in loz[1] for p in q],loz_panel=PN)
    tiles=lambda Z:[grp([limbZ(COATX)+")",c[1],R_(ALL2,2.4,1),R_(BK(" + ".join("offset(%s, -5)"%pol(q) for q in Z)),4,10),"keep(%s, blend: 0)"%BK(" + ".join(pol(q) for q in Z)),"keep(%s, blend: 0)"%BK(pol(PN))],", blend: 14"),CO]
    hide("loz_dark","Losanghe",LEA2,tiles(loz[0]),.5,Q("DLZ",1.7),"",COAT_); wool("loz_red","Losanghe rosse",RED,tiles(loz[1]),.5,Q("DLZ",1.7),"",COAT_)
    # ---- maniche: pieghe al gomito, riquadri imbottiti sopra e dietro, canali lunghi sull'avambraccio, polsino
    ch=["limb(%s, d: 5.5, pair: true)"%f([onX(SLEEVE,x,a,1.05) for x in range(552,684,12)]) for a in range(15,375,30)]
    wed=lambda a0,a1:pol([(8-r_*math.cos(math.radians(a)),1478+r_*math.sin(math.radians(a))) for r_,A__ in ((26,(a0+4,a1-4)),(125,(a1-2.6,(a0+a1)/2,a0+2.6))) for a in A__]); pads=" + ".join(wed(a,a+30) for a in range(45,285,30))
    pads=R_(grp(["slab(%s, 25, on: yz, round: 0.5, at: [%d, 0, 0])"%(pads,x) for x in (402,432,462,492,522)],", pair: true"),2.8,3.6)
    wool("sleeves","Maniche trapuntate",WOOL,[s[0],R_(xz(two(258,686),900),4,7),"cut([\n      %s\n    ], on_surface: 0, blend: 4)"%",\n      ".join(ch)]+s[5:10]+s[11:13]+[pads,R_(xz(two(690,740),900),3,1.6)]+[i for i in s if i.startswith("cut(")],8,Q("DS",2.1),BODY)
    # ---- spallacci: due lame aperte sotto, orlo arrotondato
    PA=[(262,6,1461,198,202),(302,9,1465,198,198),(330,11,1468,200,196),(366,11,1469,208,202)]; PB=[(314,12,1470,184,178),(350,12,1471,185,179),(384,11,1472,192,186),(422,10,1472,206,200)]
    lx=lambda S_,k=0,h_=14:"limb(%s, d: %s"%(f([(x,a,b_) for x,a,b_,_,_ in S_]),f([(h_,w+2*k,d+2*k) for *_,w,d in S_])); xy=lambda sh_:"slab(%s, 700, on: xy, round: 0.5, at: [0, 0, 1470])"%sh_; body_,rims_,PAUL=[],[],[]
    for S_,x0,x1,zc,dr in ((PA,264,360,1431,34),(PB,322,414,1437,36)):
        xe=lambda y,x1=x1,dr=dr:x1-dr*((y-11)/98)**2; ys=[-120+i*10 for i in range(27)]
        body_.append(grp([lx(S_)+")","cut("+lx([(S_[0][0]-20,*S_[0][1:])]+S_+[(S_[-1][0]+20,*S_[-1][1:])],-6)+"), blend: 0)","cut(%s, blend: 1.5)"%xy(pol([(xe(y),y) for y in ys]+[(560,ys[-1]),(560,ys[0])])),"cut(%s, blend: 1.5)"%xz(box(200,560,1200,zc),900),"cut(%s, blend: 0)"%xz(box(100,x0,1200,1700),900)],", pair: true, blend: 1"))
        def ed(deg,k=0,S_=S_,xe=xe,x1=x1):                                 # punto sull'orlo, k mm più indietro
            x=x1
            for _ in range(6): x=xe(onX(S_,x,deg)[1])-k
            return onX(S_,x,deg)
        tc=lambda x,S_=S_,zc=zc:math.degrees(math.asin((zc-sec(S_,x)[1])/(sec(S_,x)[3]/2))); a0=tc(x1-30)
        end=[ed(a0+(180-2*a0)*i/26) for i in range(27)]; lo_=[[onX(S_,x,tc(x) if k==0 else 180-tc(x)) for x in [x0+6+(end[0][0]-x0-6)*i/6 for i in range(7)]] for k in (0,1)]; PAUL.append((S_,ed,a0))
        for l in (end,*lo_):
            rims_.append("limb(%s, d: 7.6, pair: true, blend: 1)"%f([list(p) for p in l])); LOW.append(dict(kind="cord",pts=[list(p) for p in l],d=[7.6]*len(l),up=None,ups=[list(_u((0,p[1]-11,p[2]-1470))) for p in l],closed=False,pair=True,piece="pauldron_rims"))
    hide("pauldrons","Spallacci",LEA2,body_,.5,Q("DP",1.7)); hide("pauldron_rims","Orli degli spallacci",EDGE,rims_,.6,1.5)
    # ---- bordi della gonna: fondo scuro e, sopra, la treccia piatta tra due cordoncini
    TW=31; PF=FE+FH[1:]+[(330,757),(330,1160),(40,1160)]; PT=TE+TH_[1:]+[(330,745),(330,1160),(0,1160)]; HB_=[(238,731),(262,746),(284,755),(300,757),(330,757),(330,788),(300,788),(284,786),(254,775),(224,764)]
    LINES.update(trim_front=PF,trim_tail=PT); TB=[(12,772),(130,772),(130,797),(11,797)]
    hide("trim_bed","Bordi, fondo",LEAD,[grp([limbZ(CW)+")"]+folds[:10]+[R_(ALL2,2.4,1),"keep(%s, blend: 0)"%grp([FR(ring(pol(PF),TW)+" + "+ring(pol(mir(PF)),TW)),BK(both(HB_))]),"cut(%s, blend: 0)"%xz(box(-460,460,1088,1300),900),"cut(%s, blend: 0)"%FR(pol(FC)),"cut(%s, blend: 0)"%BK(pol(BC)),CO],", blend: 14"),
      grp([limbZ(TU)+")",R_(ALL2,2.2,1),"keep(%s, blend: 0)"%BK(ring(pol(PT),TW)+" + "+ring(pol(mir(PT)),TW)),"cut(%s, blend: 0)"%xz(box(-460,460,945,1300),900),"cut(%s, blend: 0)"%BK(pol(TC)),"cut(tail(), blend: 0)","cut(%s, blend: 0)"%BK(both(OB+[(238,700),(330,700),(330,1160),(112,1160)]))],", blend: 14"),
      grp([limbZ(TU)+")"]+tf[:8]+[R_(ALL2,2.2,1),"keep(%s, blend: 0)"%FR(both(TB)),"cut(%s, blend: 0)"%grp([limbZ(TU)+")"]+tf[:8],", blend: 14"),"cut(%s, blend: 0)"%FR(both(PF))],", blend: 14")],.4,Q("DTB",1.5),"",COAT_+TL_)
    def path(name,P_,k=0,step=5.,ax=("z",0,-50)):                           # linea vicina a un capo costruito -> (lungo, di traverso, in fuori) sulla sua faccia
        q=[_m((1-i/n,a),(i/n,b_)) for a,b_ in zip(P_,P_[1:]) for n in (max(1,round(math.dist(a,b_)/step)),) for i in range(n)]+[P_[-1]]; r=nearest(name,q,k,True,axis=ax); sm=lambda j,e:_m(*[(1/3,r[max(0,min(len(r)-1,j+d))][e]) for d in (-1,0,1)])
        p=[sm(j,0) if 0<j<len(r)-1 else r[j][0] for j in range(len(r))]; n_=[_u(sm(j,1)) for j in range(len(r))]; return along([(p[j],n_[j],_u(_x(n_[j],_u(_d(p[min(len(p)-1,j+1)],p[max(0,j-1)]))))) for j in range(len(p))])
    def plait(at,T_,w=1.,k0=0,d0=0,per=8):                                   # treccia piatta a tre capi e i due cordoncini; w = scala della larghezza
        A_,B_,d_,m=8.6*w,2.1*w,6.9*w,max(1,round((T_-2*d0)/(35*w)))*per
        return ["limb(%s, d: %s, blend: 0.5)"%(f([list(at(d0+(T_-2*d0)*i/m,A_*math.sin(q),k0+B_*math.sin(2*q))) for i in range(m+1) for q in (2*math.pi*(i/per+j/3),)]),f(d_)) for j in range(3)]+["limb(%s, d: %s, blend: 0.5)"%(f([list(at(T_*i/n,v*w,k0+.4)) for i in range(n+1)]),f(4.6*w)) for v in (14.2,-14.2) for n in (max(4,round(T_/9)),)]
    hz=lambda deg:float(np.interp(onZ(CW,750,deg)[0],*zip(*(FH if deg<=90 else OH))))
    fr3=lambda l,S_=CW:[front(x,z,S_) for x,z in l]; bk3=lambda l,S_=CW:[back(x,z,S_) for x,z in l]; m2=lambda l:[(-x,y,z) for x,y,z in l]
    if ready("coat","tails","tunic"):
        T_=[]; hem=[onZ(CW,hz(a)+15.5,a) for a in range(30,125,3)]; edge=fr3([p for p in off(FE,15.5) if p[1]<1084]); te=bk3([p for p in off(TE,15.5) if 728<p[1]<938],TU); th_=bk3([(x,float(np.interp(x,*zip(*TH_)))+15.5) for x in range(131,238,8)],TU)
        for n_,k,l in (("coat",2.4,edge),("coat",2.4,hem),("tails",2.2,te),("tails",2.2,th_)):
            for q in (l,m2(l)): T_+=plait(*path(n_,q,k))
        for s_ in (1,-1): T_+=plait(*path("tunic",fr3([(s_*x,784.5) for x in range(16,115,6)],TU),2.2),w=.72)
        hide("trim","Bordi a treccia",EDGE,T_,.4,Q("DTR",1.35))
    # ---- punte di cuoio sotto l'orlo, ai fianchi: cuoio e rosso alternati
    nail=[]
    for fn,ti,col,mk,Z in (("tabs","Punte sotto l'orlo",LEA2,hide,((44,0,-12),(74,12,-12),(106,2,-19))),("tabs_red","Punte rosse",RED,wool,((59,5,-12),(90,7,-12)))):
        o=[]
        for deg,l_,k in Z:
            T=[(-20,44),(20,44),(20.5,-22-l_*.6),(0,-58-l_),(-20.5,-22-l_*.6)]
            for s_ in (1,-1):
                q=faceZ(CW,750,s_*deg,k); _low(None,kind="plate",shape=T,on="xz",th=5,turn=list(q["t_"]),at=list(q["at_"]),pair=False,rim=True)
                o.append(place_([xz(pol(T),5,(0,0,0),1.2),"raise(%s, by: 1.2, blend: 1)"%xz(ring(pol(T),4.5),20)],blend=.6,**q)); nail.append(place_(["ball([0, -3.2, %s], d: [10, 5, 10])"%f(-31-l_*.8)],blend=0,**q))
        mk(fn,ti,col,o,.5,Q("DTA",1.5))
    def on(name,side,P_,k=0,step=6.):                                       # linea (x, z) vista da davanti (-1) o da dietro (1) -> (lungo, di traverso, in fuori) sulla faccia di un capo costruito
        q=[(a[0]+(b_[0]-a[0])*i/n,a[1]+(b_[1]-a[1])*i/n) for a,b_ in zip(P_,P_[1:]) for n in (max(1,round(math.dist(a,b_)/step)),) for i in range(n)]+[P_[-1]]; w=seen_from(name,side,q,k,True)
        return along([(p,tuple(n_),_u(_x(n_,_u(_d(w[min(len(w)-1,j+1)][0],w[max(0,j-1)][0]))))) for j,(p,n_) in enumerate(w)])
    def cord(at,T_,v=0,k=.4,d=4.4,step=7.,pair=False): n=max(3,round(T_/step)); return threads([[at(T_*i/n,v,k) for i in range(n+1)]],d,pair)
    dash=lambda at,T_,v=0,a=7,b_=11.5,d=2.5,k0=0,pair=False:threads([[at(b_*(i+.5)-a/2,v,k0-.5),at(b_*(i+.5),v,k0+1),at(b_*(i+.5)+a/2,v,k0-.5)] for i in range(int(T_/b_))],d,pair)
    ex=lambda at,u,w,h_,k,d=3.:threads([[at(u-h_/2,s_*w/2,k),at(u,0,k+(1.5 if s_>0 else .4)),at(u+h_/2,-s_*w/2,k)] for s_ in (1,-1)],d)
    SF=cr([(172,1384),(162,1346),(143,1290),(127,1226),(119,1160)]); SF2=cr([(108,1072),(121,990),(143,880),(166,790)]); PB_=[(x+5,z) for x,z in PN[:6]]; LINES.update(seam_front=SF,seam_skirt=SF2,seam_back=PB_)
    if ready("coat","tunic","lapels","tails"):
        C_=[]; Rd=[]
        for s_ in (1,-1):
            m_=lambda l:[(s_*x,z) for x,z in l]
            for side,l,vs in ((-1,SF,(6,-6)),(-1,SF2,(6,-6)),(1,PB_,(-6*s_,))): at,T_=on("coat",side,m_(l)); C_+=cord(at,T_)+[q for v in vs for q in dash(at,T_,v)]
            at,T_=on("lapels",-1,m_([(x-6.5,z) for x,z in LO if 1322<z<1560])); C_+=dash(at,T_)
            at,T_=on("coat",1,m_(off([p for p in OB if p[1]<1074],15))); C_+=dash(at,T_); at,T_=on("coat",1,m_(off([p for p in OB if p[1]<1074],4.5))); Rd+=cord(at,T_,0,.8,7)
            at,T_=on("tunic",-1,m_([(6,1002),(8.5,930),(12.5,850),(16,800)])); Rd+=cord(at,T_,0,.4,5.4)
        at,T_=on("lapels",-1,[((a[0]+b_[0])/2,(a[1]+b_[1])/2) for a,b_ in zip(WR,[(float(np.interp(-z,[-q[1] for q in WO],[q[0] for q in WO])),z) for _,z in WR])])
        for u in (30,45,60): C_+=ex(at,u,15,9,.4)
        at,T_=on("tunic",-1,[(-9.5,1560),(-9.5,1476),(-7,1462),(0,1455),(7,1462),(9.5,1476),(9.5,1560)],step=5.); Rd+=cord(at,T_,0,.4,4.8,5.)
        at,T_=on("tunic",-1,[(0,1562),(0,1440)],step=5.)
        for i in range(5): C_+=ex(at,14+i*17,21,13,3.4,3.4)
        z_=at(90,0,4); C_+=threads([[at(88,0,4),at(98,s_*9,4),at(116,s_*13,3),at(121,s_*11,2.6)] for s_ in (1,-1)],3.4)+["ball(%s, d: 7)"%f(list(z_))]
        for z,k,d in ((1588,.6,4.6),(1567,.2,4.2)):
            at,T_=path("tunic",[(96*math.sin(math.radians(i*6)),-41-88*math.cos(math.radians(i*6)),z) for i in range(61)],0,ax=("z",0,-41)); n=60; l=[at(T_*i/n,0,k) for i in range(n)]; Rd+=threads([l+l[:1]],d)
        for S_,ed,a0 in PAUL:
            at,T_=along([(p,_u((0,p[1]-11,p[2]-1470)),(1,0,0)) for p in (ed(a0+6+(168-2*a0)*i/40,11.5) for i in range(41))]); C_+=dash(at,T_,pair=True)
        hide("seams","Cuciture",EDGE,C_,.4,Q("DSE",1.1)); wool("red_edges","Filetti rossi",RED2,Rd,.4,Q("DRE",1.3))
        # ---- argento: bottoni della chiusura, borchie agli angoli dei bordi, chiodi su lame e punte
        A_=list(nail); fp=lambda name,side,x,z,k:(lambda q:dict(at_=q[0],t_=facing(q[1])))(seen_from(name,side,[(x,z)],k,True)[0])
        A_+=[button(11,**fp("lapels",-1,1,1279,3)),button(9,**fp("lapels",-1,-7.5,1186,1.6)),button(7,**fp("tunic",-1,0,1018,1.4))]      # il primo chiude la punta dello scollo
        for s_ in (1,-1):
            A_.append(stud(23,**fp("coat",-1,s_*127,757,8))); A_.append(stud(23,**fp("tails",1,s_*122,736,8)))
        for S_,ed,a0 in PAUL: A_+=[button(6.5,**putX(S_,ed(d_,22)[0],d_,1.4),pair=True) for d_ in (28,70,112,152)]
        silver("studs_coat","Borchie e bottoni",A_,.4,Q("DST",.95))
giacca()
# ---- CINTURONE alto con fori e fibbie d'argento, seconda cintura bruna di sbieco, scarsella, pelle di lupo dietro, fermagli a nodo, catene e collana di denti
def cintura():
    WAIST[:]=[math.hypot(*(lambda a:(180.5*math.sin(a),2+127.3*math.cos(a)))(math.atan2(math.sin(math.radians(i*360/28))/180.5,math.cos(math.radians(i*360/28))/127.3)))+3 for i in range(28)]
    BH=76; COAT_=let("coat",COATS); CC="cut(coat(), blend: 0)"; tl=math.radians(TILT)
    plane=lambda k,h_,dz=0,rd=3:"slab(spline(%s), %s, on: xy, round: %s, at: %s, turn: [%s deg, 0, 0])"%(f([wr(i*360/28,k) for i in range(28)]),f(h_),f(rd),f((0,-55-dz*math.sin(tl),BZ+dz*math.cos(tl))),f(TILT))
    oval=lambda a,b_,n=20:"spline(%s)"%f([(a*math.cos(i*2*math.pi/n),b_*math.sin(i*2*math.pi/n)) for i in range(n)])
    loop=lambda a,b_,y,d_,n=16:"limb(%s, d: %s)"%(f([[a*math.cos(i*2*math.pi/n),y,b_*math.sin(i*2*math.pi/n)] for i in range(n)]+[[a,y,0]]),f(d_))
    on=lambda deg,k,dz=0:dict(at_=bp(deg,k,dz)[0],t_=(TILT,0,bp(deg,k,dz)[1]))
    HOLE=[s_*a for a in (30,39,48,57,66,75) for s_ in (1,-1) if not (s_<0 and a in (30,39))]
    # cinturone: corpo scuro col pannello in mezzo rialzato, fori davanti, intreccio in rilievo dietro
    lowring((0,-55,BZ),BH,(TILT,0,0),24,300,False)
    wave=[band([bp(a,8.6,17*math.sin(2*math.pi*(a-100)/26.7+ph))[0] for a in np.arange(100,260.1,2.6)],6.5,2,1) for ph in (0,math.pi)]
    hide("belt","Cinturone",LEAD,[plane(7,BH,0,4),"raise(%s, by: 1.7, blend: 1)"%plane(40,BH-22,0,.5)]+wave+["cut(ball(%s, d: 8))"%f(bp(a,9.5)[0]) for a in HOLE]+[CC],2,1.7,"",COAT_)
    hide("belt_rims","Bordi del cinturone",EDGE,[plane(9.6,9,BH/2-4.5,3.5),plane(9.6,9,-BH/2+4.5,3.5),CC]+[place_(["limb(%s, d: [5, 13, 13, 13, 5])"%f([(0,8,z) if abs(z)>40 else (0,-3,z) for z in (44,30,0,-30,-44)])],blend=1,**on(a,9)) for a in (-24.5,-51)],.6,1.8,"",COAT_)
    # argento: ovale col lupo, fibbia alta di lato, occhielli, borchie
    ow=[xz(oval(54,43),7,(0,0,0),2.6),xz(oval(53.2,42.2)+" - "+oval(45.5,34.5),3.6,(0,-4.6,0),1.5),loop(41.5,30.8,-3.8,2.6,20)]+["ball(%s, d: 4.6)"%f([49.4*math.cos(i*math.pi/14),-6.2,38.4*math.sin(i*math.pi/14)]) for i in range(28)]
    # testa di lupo che ulula, di profilo: sagome (x, z) viste di fronte; testa disegnata dritta (u verso il naso, v verso la fronte) e girata in su
    HD=lambda P_,th=math.radians(47):[(-1.5+1.32*(-u*math.cos(th)+v*math.sin(th)),2.5+1.32*(u*math.sin(th)+v*math.cos(th))) for u,v in P_]
    def bz(*Q_,n=4):                                                        # catena di archi: punto, controllo, punto, controllo, punto…
        return [tuple((1-t)**2*a[k]+2*t*(1-t)*b_[k]+t*t*c[k] for k in (0,1)) for i in range(0,len(Q_)-2,2) for a,b_,c in (Q_[i:i+3],) for t in (j/n for j in range(n))]+[Q_[-1]]
    SKULL=HD([(18.4,.6),(18.6,3.2),(16.8,5),(11.4,5.2),(7.2,5.8),(4.2,8.8),(.4,11.2),(-4.6,12),(-9.4,10),(-12.4,5),(-17.2,2.4),(-13.2,-.4),(-16.6,-5),(-11.2,-4.8),(-11.8,-10.6),(-6.4,-7.8),(-4.6,-12.8),(-1,-8.6),(3.2,-9),(8,-8.6),(12.4,-7.8),(14.2,-6.2),(13.4,-4.6),(9.4,-4.4),(5.4,-3.7),(5.2,-2.9),(9,-2.4),(13.6,-2.6),(17.2,-1.6)])
    EAR=HD([(-.6,11),(.2,16.2),(-2.6,21),(-8.4,25.4),(-10.6,19),(-11.4,13),(-9,8.4)]); EARIN=HD([(-3.4,13),(-3.2,16.6),(-5.2,19.8),(-7.8,21.8),(-8.8,17.4),(-8.8,13),(-7,11)])
    n0,n1=HD([(-11,9)])[0],HD([(-2,-7)])[0]
    NECK=[n0]+bz((20,7),(26,3.5),(33,-2),(27.5,-2),(25.5,-4),(29.5,-9),(33,-13.5),(26.5,-11.5),(23.5,-12.5),(25,-18),(27,-22.5),(21,-18.5),(18,-18.5),(17,-23),(16.5,-27.5),(12.5,-22.5),(9.5,-21),(6.5,-25.5),(3.5,-29),(3,-23),(2,-20.5),(-2.5,-23.5),(-7.5,-26.5),(-5.5,-20.5),(-5.5,-17.5),(-9.5,-18),(-15,-18.5),(-10,-13.5),(-8.5,-10),(-11,-9),(-15.5,-9.5),(-10.5,-4.5),(-7,-2))+[n1]
    EYE=HD([(6,3.9),(2.6,4.9),(-1.8,7.4),(-1.2,4.6),(2.2,3)]); NOSE=HD([(18.9,.4),(19.2,3.4),(16.6,5.4),(15,3.4),(15.6,1)]); T1=HD([(15.6,-2),(14.6,-4.8),(13,-2.4)]); T2=HD([(12.4,-5.4),(12,-2.8),(10.4,-4.6)]); BROW=HD([(6.6,5.6),(2.6,7),(-2.4,9.4)]); LIP=HD([(14.6,.2),(9,-.4),(4.4,-1.2),(1.2,-3.6),(-1.6,-4)])
    FUR=[[(23,3),(23.5,-3),(27,-8)],[(17.5,1.5),(17.5,-7),(21,-14)],[(12,-3),(10.5,-11),(13,-18)],[(5.5,-8.5),(4,-14),(5,-20)],[(-.5,-9.5),(-3,-13.5),(-3.5,-18)],[(-5,-5.5),(-7.5,-9),(-8.5,-13)]]
    NECK,SKULL,EAR,EARIN,EYE,NOSE,T1,T2,BROW,LIP,*FUR=[[(1.1*x-5,1.1*z+2.5) for x,z in l] for l in (NECK,SKULL,EAR,EARIN,EYE,NOSE,T1,T2,BROW,LIP,*FUR)]      # più grande e al centro dell'ovale
    gr=lambda l,y,d_,r=.35:"cut(limb(%s, d: %s), blend: %s)"%(f([(x,y,z) for x,z in l]),f(d_),f(r))
    wo=[xz(pol(NECK,.7),5,(0,-4.5,0),2),xz(pol(SKULL,.35),8,(0,-5.4,0),3),xz(pol(EAR,.7),6,(0,-7,0),2),xz(pol(NOSE,1),5,(0,-7.6,0),2),"limb(%s, d: [1.6, 3.4, 2], blend: 0.8)"%f([(x,-9.2,z) for x,z in BROW]),"limb(%s, d: [2, 6, 7, 5], blend: 3)"%f([(x,-7.4,z) for x,z in [(1.1*x-5,1.1*z+2.5) for x,z in HD([(-9,-3),(-5,-3.4),(-1,-3.6),(3,-5)])]])]+[xz(pol(T_,.3),4,(0,-5,0),1) for T_ in (T1,T2)]      # guancia piena
    wo+=["cut(%s, blend: 0.6)"%xz(pol(EARIN,.8),2.6,(0,-10,0),1),"cut(%s, blend: 0.4)"%xz(pol(EYE,.3),2.6,(0,-9.6,0),.6),gr(LIP,-9.3,[1,2,2,1.8,.8])]+[gr(bz(*l),-6.9,[1,2.4,2.8,2.4,1]) for l in FUR]
    _low(None,kind="plate",shape=[(54*math.cos(i*math.pi/8),43*math.sin(i*math.pi/8)) for i in range(16)],on="xz",th=8,turn=[TILT,0,0],at=list(bp(0,13)[0]),pair=False,rim=True,buckle=True)
    part("buckle","Fibbia, ovale","Silver",10490,"#73767c","bought",[place_(ow,blend=.5,**on(0,13))],.4,.8); part("wolf","Lupo della fibbia","Silver",10490,"#c6c9ce","bought",[place_(wo,blend=.5,**on(0,13))],.4,.55)
    eye=[place_([loop(5.4,5.4,0,2.6,10)],**on(a,8.6)) for a in HOLE]; q=on(-37.5,10.5)
    silver("belt_silver","Fibbia e occhielli",frame(30,BH+14,6.5,6.5,q["at_"],q["t_"])+eye+[button(6.5,*[on(a,9.6)[k] for k in ("at_","t_")]) for a in (92,-92,180)],.4,.95)
    # seconda cintura: scende dal fianco sinistro (sotto il cinturone) al destro, col capo libero che pende
    SL=13.3; zz=lambda x:1046+x*math.tan(math.radians(SL)); pl2=lambda h_:"slab(rect(900, 900), %s, on: xy, round: 0.5, at: [0, -45, 1046], turn: [0, %s deg, 0])"%(f(h_),f(-SL)); TL=[(-98,1036),(-128,1030),(-151,912),(-141,888),(-125,908)]
    k2=lambda: COATS+[R_(ALL2,5,1),"raise(%s, by: 7, blend: 12)"%plane(40,BH+4,0,1)]
    hide("strap","Cintura bruna",BROWN,[grp(k2()+[R_(FR(pol(TL)),4,8),R_(FR(pol([(-80,900),(88,900),(88,1120),(-80,1120)])),8,9),R_(pl2(18),1.4,2),"keep(%s, blend: 0)"%grp([pl2(28),FR(pol(TL,3))])],", blend: 8"),CC,"cut(ball([-140, %s, 928], d: 7))"%f(front(-140,928,COATX)[1]-9)],.8,.8,"",COAT_)
    LOW.append(dict(kind="band",piece="strap",half=14,closed=True,pair=False,rays=[[[300*math.sin(a),-45-300*math.cos(a),zz(300*math.sin(a))],[-math.sin(a),math.cos(a),-math.sin(a)*math.tan(math.radians(SL))],[0,0,1]] for a in (i*math.pi/12 for i in range(24))]))
    fs=faceZ(COATX,zz(-110),-36,10); t2=euler(("y",-SL),("x",fs["t_"][0]),("z",fs["t_"][2]))
    # scarsella sul fianco sinistro, sotto il cinturone; patta obliqua
    (px,py,pz),pa=bp(60,11); PC=[(-46,2),(46,2),(50,-34),(47,-86),(33,-104),(-33,-104),(-47,-86),(-50,-34)]; FL=[(-53,20),(53,20),(54,-30),(41,-66),(8,-76),(-54,-40)]
    bag=lambda it,**k:place_(it,(px,py,1098),(-5,0,pa),blend=k.get("bl",2)); hide("bag","Scarsella",LEA2,[bag([xz(pol(PC,9),30,(0,-13,0),9),xz(pol(PC,9)+" - offset(%s, -5)"%pol(PC,9),9,(0,-15,0),2),xz(pol(FL,7),7,(0,-29,0),2.4),"limb([[-30, -20, 14], [-30, -4, 30], [-30, 6, 6]], d: 15)","limb([[30, -20, 14], [30, -4, 30], [30, 6, 6]], d: 15)"]),CC],1,1.8,"",COAT_)
    hide("bag_rim","Bordo della scarsella",EDGE,[bag([xz("%s - offset(%s, -6)"%(pol(FL,7),pol(FL,7)),4,(0,-32.5,0),1.5)],bl=.5)],.5,1.6)
    bt=tuple(a+b_ for a,b_ in zip((px,py,1098),rot((6,-34,-60),(-5,0,pa)))); silver("strap_silver","Fibbia e borchie piccole",frame(36,40,5.5,6,fs["at_"],t2)+[button(9,bt,(-5,0,pa)),button(5.5,(-140,front(-140,928,COATX)[1]-10,928),(faceZ(COATX,928,-32)["t_"]))],.4,.95)
    # pelle di lupo: dal cinturone a sopra il ginocchio, a punta
    PX=[(590,0,-46,556,348),(660,0,-50,566,354)]+COATX; PS=[(0,1096),(70,1096),(116,1092),(126,1030),(139,940),(131,850),(100,770),(52,706),(0,672)]; PS=PS+[(-x,z) for x,z in PS[-2:0:-1]]
    BODY2=[limbZ(PX)+")",c[1],c[2]]; COAT2=let("coat",BODY2+[R_(ALL2,11,1)])
    wool("pelt","Pelle di lupo, fondo",FURD,[grp(BODY2+[R_(ALL2,21,1),"keep(%s, blend: 0)"%BK("spline(%s)"%f(PS))],", blend: 10"),CC],.5,Q("DP",2.6),"",COAT2)
    K=dict(strands=4,lift=.17,tints=(("",.62),("light",.2),("dark",.18)))
    if ready("pelt"):
        S=skin_("pelt"); IN=lambda k:[(x*k,884+(z-884)*k) for x,z in PS]
        def fd(P_,N): x,z=P_[:,0],P_[:,2]; return np.c_[x/140*(.42*ramp(z,820,960)-.62*(1-ramp(z,700,850))),0*x,-1+0*x]
        pk=lambda P_,z:np.where((np.abs(P_[:,0])<34-.02*(1096-P_[:,2]))&(z<.62),2,np.where(z>.8,1,0))
        C=pelt.comb(S,[onZ(PX,1088,a,1.32) for a in np.linspace(144.5,215.5,64)],fd,lambda P_,N:~inside(IN(.985),P_[:,0],P_[:,2]),step=6,n=78,over=24)
        T=[pelt.locks(C,L=86,W=23,every=28,seed=21,size=lambda s,u,P_:.7+.3*ramp(s,0,80),pick=pk,**K)]
        for s_ in (1,-1): T.append(pelt.locks(pelt.brim(rim_line("pelt",[(s_*x,z) for x,z in ((118,1080),(126,1030),(139,940),(131,850),(100,770),(52,706),(4,676))],side=1,out=(s_,0,-.4),mix=(.5,1.)),n=24,back=3,drop=.2),L=74,W=22,every=13,seed=23+s_,pick=pk,**K))
        T.append(pelt.locks(pelt.brim([(p,n,_m((.42,n),(1,(0,0,-1)))) for p,n,_ in ringZ(PX,1093,18,a0=145,a1=215,n=60)],n=16,back=1),L=54,W=20,every=9,seed=29,pick=pk,**K))      # ciuffi in cima, sotto il cinturone
        furs("fur_pelt","Pelo della pelle di lupo",merge(*T),{"":FURM,"light":FURL,"dark":FURD},count=110,tone=coat_)
    # fermagli, catene e collana: posati sul mantello e su quello che c'è sul petto
    if not ready("mantle"): return
    CH=[n for n in ("coat","tunic","lapels") if where(n)]
    def chest(x,z):                                                        # faccia più in fuori sul petto in quel punto
        o=[]
        for n in CH:
            try: o.append(seen_from(n,-1,[(x,z)])[0][1])
            except ValueError: pass
        return min(o) if o else front(x,z,COATX)[1]
    CLX,CLZ=93,1459; pc,nc=seen_from("mantle",-1,[(CLX-4,CLZ)],0,True)[0]; nc=_u(_m((1,nc),(1.1,(0,-1,0)))); C0=_m((1,pc),(27,nc)); tc=facing(nc)
    kn=lambda r,d_,a0=0:"limb(%s, d: %s)"%(f([(lambda x,z:[r/3*(x*math.cos(a0)-z*math.sin(a0)),-3.1*math.sin(3*t_),r/3*(x*math.sin(a0)+z*math.cos(a0))])(math.sin(t_)+2*math.sin(2*t_),math.cos(t_)-2*math.cos(2*t_)) for t_ in (i*2*math.pi/42 for i in range(43))]),f(d_))
    clasp=[kn(33,8,math.pi),xz("circle(d: 27)",4.5,(0,4.6,0),1.6),"ball([0, -2.5, 0], d: [12, 10, 12])",loop(9.4,9.4,1.6,2.4,14)]+["ball(%s, d: 7)"%f([19.5*math.sin(a),-.5,19.5*math.cos(a)]) for a in (math.pi/3,math.pi,-math.pi/3)]
    _low(None,kind="plate",shape=[(28*math.cos(i*math.pi/6),28*math.sin(i*math.pi/6)) for i in range(12)],on="xz",th=7,turn=list(tc),at=list(C0),pair=True,rim=True,clasp=True)
    silver("clasps","Fermagli a nodo",[place_(clasp,C0,tc,True)],.4,.75)
    def hang(x0,z0,sag,k,n=60):                                             # filo appeso tra i due fermagli, appoggiato sul petto
        q=[(x0*(2*i/n-1),z0-sag*(1-abs(2*i/n-1)**2.1)) for i in range(n+1)]; y=np.array([chest(x,z)-k for x,z in q]); y0=C0[1]-1
        w_=np.array([ramp(abs(x),x0*.62,x0*.98) for x,_ in q]); y=np.minimum(y,y*(1-w_)+y0*w_); y=np.convolve(np.r_[[y[0]]*4,y,[y[-1]]*4],np.ones(9)/9,"valid"); return [(x,float(v),z) for (x,z),v in zip(q,y)]
    def chain(P_,p_=9.6,a_=6.6,b_=4.1,d_=2.7):                              # maglie ovali, una di piatto e una di taglio
        at,T_=along([(p,(0,-1,0),(0,0,1)) for p in P_]); n=round(T_/p_); o=[]
        for i in range(n):
            m=at(T_*(i+.5)/n,0); t_=_u(tuple(x-y for x,y in zip(at(T_*(i+.8)/n,0),at(T_*(i+.2)/n,0)))); b0=_u(_x(t_,(0,-1,0))); n0=_u(_x(b0,t_)); s_=_u(_m((1,b0),(.35,n0))) if i%2 else _u(_m((-.35,b0),(1,n0)))
            o.append("limb(%s, d: %s)"%(f([list(_m((1,m),(a_*math.cos(a),t_),(b_*math.sin(a),s_))) for a in (j*2*math.pi/10 for j in range(11))]),f(d_)))
        e=max(8,round(T_/18)); LOW.append(dict(kind="cord",pts=[list(map(float,at(T_*i/e,0))) for i in range(e+1)],d=[7]*(e+1),up=None,ups=[[0,-1,0]]*(e+1),closed=False,pair=False,chain=True)); return o
    silver("chains","Catene",chain(hang(CLX-14,CLZ+4,34,7))+chain(hang(CLX-10,CLZ-14,62,8)),.3,.8)
    LC=hang(CLX-18,CLZ-6,112,6); hide("lace","Laccio della collana",BROWN2,["limb(%s, d: 4.2)"%f([list(p) for p in LC[::2]])],.4,1.1); e=11; LOW.append(dict(kind="cord",pts=[list(map(float,LC[round(i*60/e)])) for i in range(e+1)],d=[4.2]*(e+1),up=None,ups=[[0,-1,0]]*(e+1),closed=False,pair=False))
    at,T_=along([(p,(0,-1,0),(0,0,1)) for p in LC]); ivory=[]; caps=[]
    for i,(u,L_) in enumerate(((-34,35),(-17,43),(0,50),(17,43),(34,35))):   # denti e artigli come ciondoli, ognuno nella sua ghiera
        p=at(T_/2+u,0); s_=(u>0)-(u<0) or .35; r=[(0,-2.5,-7),(s_*.5,-4,-7-L_*.3),(s_*3,-5,-7-L_*.62),(s_*8.5,-3.5,-7-L_*.96)]; r=[tuple(a+b_ for a,b_ in zip(p,q)) for q in r]
        ivory.append("limb(%s, d: [9.6, 10.2, 7.4, 1.6])"%f([list(q) for q in r])); caps+=["limb(%s, d: [8, 11.6, 12.2])"%f([list(tuple(a+b_ for a,b_ in zip(p,q))) for q in ((0,-1.5,-2),(0,-2.4,-6),(s_*.2,-3,-12))]),place_([loop(4.4,4.4,0,2.3,10)],p,(0,0,90))]
        LOW.append(dict(kind="cord",pts=[list(map(float,q)) for q in r],d=[10,10,7,1.5],up=None,ups=[[0,-1,0]]*4,closed=False,pair=False,tooth=True))
    bone("teeth","Denti di lupo",ivory,.3,.8); silver("caps","Ghiere dei denti",caps,.3,.8)
cintura()
# ---- TESTA: cappuccio profondo di pelle di lupo coi due lembi che scendono sul petto, fodera rossa, orecchie piccole piegate indietro; pelo pettinato dal viso alla nuca, folto attorno al viso
def testa():
    HS=[(1472,0,-38,332,324),(1492,0,-38,328,318),(1512,0,-39,322,314),(1552,0,-42,306,304),(1590,0,-45,288,290),(1630,0,-50,268,272),(1670,0,-51,253,262),(1712,0,-47.5,242,263),(1752,0,-42.5,232,260),(1790,0,-37,214,248),(1821,0,-31,187,220),(1845,0,-22,150,178),(1862,0,-13,108,130),(1873,0,-6,64,78)]      # fuori: campana che poggia sulle spalle, cima arretrata
    OPE=[(0,1773),(26,1765.5),(49,1747),(67,1717),(79,1683),(87,1649),(90.5,1615),(90,1584),(86,1554),(79.5,1526),(74.5,1503),(71.5,1480),(70,1440)]                                      # apertura sul viso, mezza: arco acuto in alto, più larga alla mascella, si richiude sui lembi
    HY=[(-262,1509),(-178,1509),(-160,1512),(-143,1522),(-123,1546),(-103,1568),(-80,1586),(-54,1597),(-22,1601),(12,1599),(45,1589),(76,1573),(108,1560),(240,1554)]                     # orlo visto di fianco
    yz_=lambda sh:"slab(%s, 700, on: yz, round: 0.5)"%sh; op=lambda k=0:xz("offset(spline(%s), %s)"%(f(OPE+[(-x,z) for x,z in OPE[:0:-1]]),f(k)),230,(0,-175,0)); hem=lambda k=0:yz_(pol([(y,z+k) for y,z in HY]+[(240,1380),(-262,1380)])); hz=lambda y:np.interp(y,*zip(*HY))
    TIP="limb([[0, -10, 1848], [0, 36, 1849], [0, 72, 1831]], d: [[100, 60, 26], [68, 48, 24], [36, 26, 20]], blend: 40)"
    FOLD=[ridge([onZ(HS,z,s_*a) for z,a in q],w_,by,w_*.9) for s_ in (1,-1) for q,w_,by in (([(1700,70),(1652,96),(1622,130),(1610,172)],36,5),([(1640,62),(1606,92),(1582,132)],30,4.5),([(1770,96),(1722,122),(1694,158)],32,3.5))]
    wool("hood","Cappuccio, guscio",FURD,[limbZ(HS)+", blend: 30)",TIP]+FOLD+["cut("+limbZ([(z,x,y,w-17,d-17) for z,x,y,w,d in HS[:-1]])+"))","cut(%s, blend: 2)"%op(),"cut(%s, blend: 3)"%hem()],6,2.4)
    wool("hood_lining","Fodera del cappuccio","#4f252b",[limbZ([(z,x,y,w-15,d-15) for z,x,y,w,d in HS[:-1]])+", blend: 30)","cut("+limbZ([(z,x,y,w-25,d-25) for z,x,y,w,d in HS[:-2]])+"), blend: 0)","cut(%s, blend: 1.5)"%op(1.5),"cut(%s, blend: 1.5)"%hem(5)],1.5,2.2)
    # orecchie: foglia di pelle a conca, disegnata dritta (punta in alto, conca verso -Y), poi girata: indietro 35, in fuori 25
    ET=euler(("z",24),("x",-33),("y",29)); EA=(80,-19,1848); ear=lambda it,bl=3:place_(it,EA,ET,True,bl); loc=lambda v,s_=1:(lambda p:np.array([s_*(p[0]+EA[0]),p[1]+EA[1],p[2]+EA[2]]))(rot(v,ET)); dirn=lambda v,s_=1:np.array(rot(v,ET))*(s_,1,1)
    CUP=lambda k,dy=0:"limb(%s, d: %s"%(f([(0,-8.5+dy,-8),(0,-9+dy,10),(1,-6+dy,28),(3.6,-.5+dy,48)]),f([(37-k,27-k,20-k),(39-k,25-k,20),(28-k,18-k,20),(10.5-k,8-k*.7,10)]))
    hide("ears","Orecchie",FURM,[ear(["limb([[0, 5, -30], [0, 3, -14], [0, 1, 6], [1, 2.5, 26], [3, 6, 45], [6, 11, 64]], d: [[34, 26, 20], [42, 29, 20], [48, 26, 22], [37, 19, 22], [20, 11, 18], [4.2, 4.2, 5]])","cut(%s), blend: 1.5)"%CUP(0)],1)],1,1.3)
    hide("ears_in","Orecchie, dentro","#39343a",[ear([CUP(-1.5)+")","cut(%s), blend: 0.5)"%CUP(1.5,-2)],.5),"cut("+limbZ([(z,x,y,w-10,d-10) for z,x,y,w,d in HS])+"), blend: 0)"],.5,1)
    if not ready("hood","ears"): return
    S=skin_("hood"); up_=np.array([0,0,1.]); U=lambda v:v/np.linalg.norm(v,axis=-1,keepdims=True).clip(1e-9)
    def cr(P_,n=8):                                                         # curva morbida per i punti dati
        P_=np.array(P_,float); Q_=np.r_[P_[:1],P_,P_[-1:]]; o=[]
        for i in range(1,len(Q_)-2): u=np.arange(n)[:,None]/n; a,b_,c_,d_=Q_[i-1:i+3]; o.append(.5*(2*b_+(c_-a)*u+(2*a-5*b_+4*c_-d_)*u*u+(3*b_-a-3*c_+d_)*u**3))
        return np.r_[np.concatenate(o),P_[-1:]]
    def face(q):                                                            # (x, z) davanti -> punto e normale sulla sezione
        r=[skin(HS,z,math.degrees(math.asin(max(-.98,min(.98,2*x/sec(HS,z)[2]))))) for x,z in q]; return np.array([a[0] for a in r]),np.array([a[1] for a in r])
    rr=cr(OPE[:-3]+[(76,1511)]); rr=np.r_[rr[:0:-1]*(-1,1),rr]; P0,N0=face(rr); T_=U(np.gradient(P0,axis=0)); O=np.cross(T_,N0); O=U(O*np.where((O[:,0]*rr[:,0]/90+O[:,2]*(rr[:,1]-1640)/130)<0,-1,1)[:,None]); z0=rr[:,1]
    dw=np.interp(z0,[1510,1545,1600,1690,1735,1766],[1.7,1.35,1.,.72,.38,0])[:,None]
    # --- pelo del cappuccio: dal bordo del viso indietro e in giù. La riga scura corre dalla fronte alla nuca
    fb=lambda z:-.35+.55*ramp(-z,-1785,-1745)+1.2*ramp(-z,-1750,-1610)+1.6*ramp(-z,-1600,-1520)
    def fd(P_,N): t_=ramp(P_[:,1],-60,20); return np.c_[.14*P_[:,0]/100*t_,1+0*t_,-(fb(P_[:,2])*(1-t_)+1.*t_)]
    base=np.array(EA); nohere=lambda P_:np.hypot(np.hypot(np.abs(P_[:,0])-base[0],P_[:,1]-base[1]),P_[:,2]-base[2])<25
    sd,_,_=S.near(P0+O*13,N0); ui=np.arange(len(P0),dtype=float)
    for _ in range(5):                                                      # sopra la fronte le linee si aprono a raggiera: dove due vicine si allontanano se ne mettono altre in mezzo
        C=pelt.comb(S,sd,fd,lambda q,r:q[:,2]<hz(q[:,1])+3,step=6,n=95,over=22); j=np.arange(C.end.max()+1)[:,None]; q=C.P[:len(j)]; g=(np.linalg.norm(q[:,1:]-q[:,:-1],axis=2)*((j<=C.end[1:])&(j<=C.end[:-1]))).max(0); k=np.ceil(g/17).clip(1,5).astype(int)
        if k.max()==1: break
        sd,ui=(np.concatenate([a[i]+(a[i+1]-a[i])*(np.arange(k[i])/k[i]).reshape((-1,)+(1,)*(a.ndim-1)) for i in range(len(k))]+[a[-1:]]) for a in (sd,ui))
    print("LINEE",len(sd),"distanza massima %.0f"%g.max())
    def pk(P_,z):                                                           # 2 scura (schiena del lupo), 1 chiara (verso l'orlo), 0 il resto
        x=P_[:,0]; d=.86*np.exp(-(x/(24+.05*np.clip(1850-P_[:,2],0,300)))**2)*ramp(P_[:,1],-150,-110)+.05; l=.10+.22*ramp(-P_[:,2],-1680,-1580); return np.where(z<d,2,np.where(z>1-l,1,0))
    K=dict(strands=4,lift=.17,tints=(("",.6),("light",.2),("dark",.2)))
    top=lambda P_,z=1784:P_[:,2]+14*np.sin(P_[:,0]/11)>z                          # in cima ciocche corte e fitte, più giù lunghe e rade
    low_=lambda P_,L_:np.where((P_[:,1]<-105)&(P_[:,2]<1600),np.clip((P_[:,2]-1489)/(L_*.95),.2,1),1)      # davanti le punte non scendono sotto z 1490
    T=[pelt.locks(C,L=57,W=21,every=25,seed=41,size=lambda s,u,P_:np.where(nohere(P_)|~top(P_)|(s<15),0,1),pick=pk,**K),pelt.locks(C,L=88,W=27,every=39,wide=23.5,seed=42,size=lambda s,u,P_:np.where(nohere(P_)|top(P_,1806)|(s<17),0,.72+.28*ramp(-P_[:,2],-1780,-1640))*low_(P_,88),pick=pk,**K)]
    # orlo: una fila che lo scavalca tutto attorno e ricade sul mantello
    hm=[]
    for a in np.linspace(33,327,150):
        z=1590.
        for _ in range(12): z=.5*z+.5*(float(hz(onZ(HS,z,a)[1]))+7)
        p,n,s_=skin(HS,z,a); hm.append((p,n,_m((-1,s_),(.22,n))))
    T.append(pelt.locks(pelt.brim(hm,n=22,back=1,drop=.35),L=64,W=24,every=10,seed=43,size=lambda s,u,P_:low_(P_,64),pick=pk,**K))
    hem_=[pelt.AXES.pop()]; axe=len(pelt.AXES)
    # orecchie: pelo corto dietro dalla base alla punta, ciuffi chiari dentro
    SE=skin_("ears"); KE=dict(strands=3,lift=.13,tints=K["tints"])
    for s_ in (1,-1):
        ax=dirn((0,.12,1),s_); q=[loc((23*math.sin(a),2+12*math.cos(a),5),s_) for a in np.linspace(-1.75,1.75,26)]
        T.append(pelt.locks(pelt.comb(SE,q,lambda P_,N:0*P_+ax,None,step=5,n=12,over=8,drop=0),L=17,W=10,every=9.5,last=14,seed=45+s_,pick=lambda P_,z:np.where(z>.9,1,np.where(z<.3,2,0)),**KE))
        for h_ in (-1,):
            e=[(h_*22,-10,-2),(h_*21,-9,12),(h_*17,-6,26),(h_*8,1,44)]; l=[(loc(a,s_),dirn((0,-1,0),s_),dirn((-h_*.75,-.05,1),s_)) for a in cr(e[:3],5)]; T.append(pelt.locks(pelt.brim(l,step=5,n=8,back=1),L=17,W=8,every=9,seed=47+s_*2+h_,pick=lambda P_,z:np.where(z>.35,1,0),**KE))
    ears_=pelt.AXES[axe:]; del pelt.AXES[axe:]
    # --- bordo folto attorno al viso e lungo i lembi: labbro che gira in dentro, poi due giri in fuori; un ciuffo chiude le punte
    ax_=pelt.AXES[:]
    F=[]; KF=dict(tints=(("",.62),("light",.38)),pick=lambda P_,z:np.where(z>.66-.18*ramp(-P_[:,2],-1640,-1540),1,0)); line=lambda P_,N,D:list(zip(P_,U(N),U(D)))
    ar=np.r_[0,np.cumsum(np.linalg.norm(np.diff(P0,axis=0),axis=1))]; ix=np.arange(len(P0)); su=np.interp(ui,ix,ar); mid=ar[len(P0)//2]; lean=34*ramp(-np.interp(ui,ix,P0[:,2]),-1752,-1672); rr_=np.random.default_rng(9)
    def ring_(j):                                                           # giro j del rotolo di raggio 8 attorno al taglio: ai lati nasce più in alto e scende di sbieco, sennò i ciuffi stanno in fila come una cerniera
        s=np.where(su<mid,np.minimum(su+lean*(5-j)/5,mid),np.maximum(su-lean*(5-j)/5,mid)); w=np.interp(s,ar,ix); at_=lambda A:np.stack([np.interp(w,ix,A[:,c_]) for c_ in range(3)],1); p,n,o=at_(P0),U(at_(N0)),U(at_(O)); ph=math.pi*j/5; nn=-n*math.cos(ph)-o*math.sin(ph); return p+o*7-n*6+nn*8,nn
    RO=[ring_(j) for j in range(6)]; RC=pelt.Comb(np.concatenate([[a for a,_ in RO],C.P]),np.concatenate([[b_ for _,b_ in RO],C.N]),C.end+6,6,False)      # poi le stesse linee del cappuccio
    F.append(pelt.locks(RC,L=56,W=17,every=15,first=10,strands=4,lift=.17,seed=51,size=lambda s,u,P_:np.where(s<46,rr_.uniform(.7,1.2,len(s))*(.72+.28*ramp(s,8,36))*(.74+.26*ramp(-P_[:,2],-1775,-1705))*low_(P_,50),0),**KF))
    F.append(pelt.locks(RC,L=64,W=21,every=60,first=52,strands=4,lift=.18,seed=53,size=lambda s,u,P_:np.where(s<72,(.74+.26*ramp(-P_[:,2],-1775,-1700))*low_(P_,64),0),**KF))
    for s_ in (1,-1):                                                       # punte dei lembi
        x=np.linspace(74,122,14); z=np.full(14,1511.)
        for _ in range(12): z=.5*z+.5*(hz(face(np.c_[x,z])[0][:,1])+3)
        a,n=face(np.c_[x,z]); a,n=a*(s_,1,1),n*(s_,1,1)
        for k,L_,sd in ((1.5,27,55),(-7,23,57)): F.append(pelt.locks(pelt.brim(line(a+n*k,n*(1 if k>0 else -1),0*a+(s_*.16,0,-1)+n*(.10 if k>0 else 0)),n=20,back=1),L=L_,W=15,every=10,strands=4,lift=.14,seed=sd+s_,**KF))
    fa_=pelt.AXES[len(ax_):]; pelt.AXES[:]=ax_+[fa_.pop(1)]                 # nel gioco il secondo giro sta col cappuccio: copre il guscio subito dietro il bordo
    # chiazze: dove dal guscio in fuori non si incontra pelo si pianta una ciocca in più, poi si riguarda
    key=lambda X:(np.floor(X/5).astype(np.int64)+4096)@np.array([1<<26,1<<13,1]); tri=np.array([(a,b_,5-a-b_) for a in range(6) for b_ in range(6-a)])/5; full=lambda Q_:np.unique(key(np.einsum("mc,tcj->tmj",tri,np.concatenate([t_ for q in Q_ for t_ in q.values()])).reshape(-1,3)))
    gs,gu=(a.ravel() for a in np.meshgrid(np.arange(6,C.end.max()*C.step,7.),np.arange(C.P.shape[1]-1)+.5,indexing="ij")); m=gs<C.end[gu.astype(int)]*C.step-4; gs,gu=gs[m],gu[m]; GP,GN=pelt._at(C,gs,gu); m=~nohere(GP); gs,gu,GP,GN=gs[m],gu[m],GP[m],GN[m]
    for go in range(6):
        fu=full(T+F); b=~np.isin(key((GP[:,None]+GN[:,None]*np.arange(4,30,2.5)[:,None]).reshape(-1,3)),fu).reshape(len(GP),-1).any(1); I=np.nonzero(b)[0]; got=[]
        for k in I:
            near_=np.linalg.norm(GP-GP[k],axis=1)<8.5
            if b[near_].mean()>.3 and all(np.linalg.norm(GP[k]-GP[j])>15 for j in got): got.append(k)
        print("CHIAZZE giro",go,len(got),"punti nudi",b.sum(),"su",len(GP))
        if not got: break
        old=pelt.roots; pelt.roots=lambda *a_,**k_:((gs[got]-20).clip(2),gu[got]); T.append(pelt.locks(C,L=62,W=25,seed=80+go,size=lambda s,u,P_:low_(P_,62),pick=pk,**K)); pelt.roots=old
    furs("fur_hood","Pelo del cappuccio",merge(*T),{"":FURM,"light":FURL,"dark":FURD},count=208,tone=coat_); pelt.AXES[:]=hem_; LOW.append(dict(kind="fur",piece="fur_hood",cards=pelt.cards(27,least=12,tone=coat_),pair=False)); pelt.AXES[:]=ears_; LOW.append(dict(kind="fur",piece="fur_hood",cards=pelt.cards(34,wide=2.,least=6,tone=lambda P_:0*P_[:,0]+1.05),pair=False)); n1=sum(len(t_) for q in T for t_ in q.values())//22
    pelt.AXES[:]=fa_                                                        # ciuffi anche qui: una frangia dritta, dove il cappuccio curva via, da dietro mostrava la pancia
    furs("fur_face","Pelo attorno al viso",merge(*F),{"":FURM,"light":FURL},count=72,least=12,up=(-.02,.12,.22),tone=lambda P_:1.06*np.maximum(coat_(P_),.92)); print("CIUFFI cappuccio",n1,"viso",sum(len(t_) for q in F for t_ in q.values())//22)
testa()
# ---- MANI: guanto a cinque dita, bracciale svasato di cuoio trapuntato a rombi col bordo cucito e tre borchie per lato, cinghiette sotto, pelo in cima, placca d'argento col nodo sul dorso
def mani():
    BR=[(576,17,1471,152,150),(592,17,1471,144,142),(620,18,1471,131,128),(650,19,1471,119,115),(680,18.5,1470.5,110,104),(706,16.5,1469,105,97),(728,12.5,1466.5,103,92),(742,9.5,1465,104,91)]                                  # bracciale, fuori
    LX=lambda S_,h=10:"limb(%s, d: %s, pair: true)"%(f([(x,a,b_) for x,a,b_,_,_ in S_]),f([(h,w,h_) for *_,w,h_ in S_])); front_=lambda *q:xz(" + ".join(both(p,k) for p,k in q),900)      # sagome viste da davanti, sulle due braccia
    xe=lambda z:576+(1546-z)*.08; surf=lambda x,deg,k=0:tuple(faceX(BR,x,deg,k)["outer"][1]); zc=lambda x,deg=10:onX(BR,x,deg)[2]
    ends=["cut(%s, blend: 0)"%front_(([(480,1640),(480,1300),(xe(1300),1300),(xe(1640),1640)],None),([(742,1640),(742,1300),(800,1300),(800,1640)],None))]
    # guanto: polso sottile dentro il bracciale, palmo e dita sui giunti della mano
    GW=[(664,19,1470.5,98,92),(690,18,1470,90,83),(716,14.5,1468,83,73),(738,9.5,1465.5,79,66)]
    HN=[LX(GW,20),"limb([[742, 8, 1463], [776, -4, 1453], [812, 1, 1451], [858, 2, 1453.5]], d: [[44, 78, 60], [44, 99, 71], [44, 110, 65], [36, 102, 51]], pair: true, blend: 12)","limb([[750, -10, 1447], [776, -29, 1443.5], [803, -47, 1436]], d: [[44, 46, 46], [46, 44, 48], [36, 34, 36]], pair: true, blend: 12)"]; TOP={}
    for n,w in (("indexFinger",22.6),("middleFinger",23),("ringFinger",22.4),("pinky",21),("thumb",26.5)):
        tb=n=="thumb"; q=[[J["B-%s0%d.L"%(n,i)][k]-(0 if tb or k!=2 else (4.4,3.8,3)[i-1]) for k in range(3)] for i in (1,2,3)]; e=[q[2][k]+(q[2][k]-q[1][k])*.88 for k in range(3)]; TOP[n]=(q,w); HN.append("limb(%s, d: %s, pair: true, blend: %s)"%(f(q+[e]),f([w+6,w+3,w+1.5,w-3] if tb else [[w+8,w+4,w+13],[w+5,w+1.2,w+9],[w+2,w-.4,w+4.5],[w-3,w-3,w-2.5]]),"10" if tb else "2.4"))
        q=[[J["B-%s0%d.L"%(n,i)][k]-(3 if k==2 and n!="thumb" else 0) for k in range(3)] for i in (1,2,3)]; e=[q[2][k]+(q[2][k]-q[1][k])*.88 for k in range(3)]; TOP[n]=(q,w); HN.append("limb(%s, d: %s, pair: true, blend: %s)"%(f(q+[e]),f([w+6,w+4,w+2.5,w-1.5]),"2.6" if n!="thumb" else "10"))
    HAND=let("hand",HN,8); topx=lambda sh:"slab(%s, 80, on: xy, round: 0.5, at: [0, 0, 1502])"%sh; botx=lambda sh:"slab(%s, 90, on: xy, round: 0.5, at: [0, 0, 1398])"%sh
    det=["raise(limb(%s, d: [[4, 3.6, 26]], pair: true), by: 1.6, blend: 1.6)"%f([(790,y1*1.25,1486),(806,y1*1.08,1484),(828,(y0+y1)/2,1482),(850,y0,1478)]) for y0,y1 in ((-22,-19),(1,0),(23.5,18))]      # tre impunture sul dorso
    for n,(q,w) in TOP.items():                                             # pieghe sopra le giunture delle dita
        for i in (1,2):
            u=_u(_d(q[i],q[i-1])); o=(0,0,1) if n!="thumb" else (-.3,-.75,.6); o=_u(_d(o,_m((o[0]*u[0]+o[1]*u[1]+o[2]*u[2],u)))); s_=_x(u,o); ry,rz=(w+1)/2,(w+(1 if n=="thumb" else 7 if i==1 else 3.5))/2
            for a in (-3.6,3.6): det.append("raise(limb(%s, d: %s, pair: true), by: 1.1, blend: 2.6)"%(f([_m((1,q[i]),(a*(1-.3*abs(t_)),u),(math.cos(t_)*(rz-1),o),(math.sin(t_)*(ry-1),s_)) for t_ in (-1.2,-.6,0,.6,1.2)]),f([2.5,4.4,5.2,4.4,2.5])))
    det+=[ridge([(x0,-30,1452),(x0-3,-14,1480),(x0+2,8,1494),(x0-1,28,1488),(x0+3,42,1466)],9,2,7,True) for x0 in (750,761)]+[ridge([(x0,-26,1440),(x0+3,-6,1427),(x0,16,1424),(x0+2,36,1436)],9,2,7,True) for x0 in (751,762)]
    hide("gloves","Guanti",LEAD,HN+det+["cut(%s, blend: 0)"%xz(box(-664,664,1300,1660),900),"cut("+limbX([(540,17,1471,109,111)]+[(x,a,c_,w+3,h+3) for x,a,c_,w,h in SLEEVE if x>=580])+", pair: true))"],8,1.6,BODY)
    # rinforzi: una toppa bombata su ogni nocca, una grande sul palmo
    KN=[[(J["B-%s01.L"%n][0]+1+14.2*abs(math.cos(a))**.8*(1 if math.cos(a)>0 else -1),J["B-%s01.L"%n][1]+9.8*abs(math.sin(a))**.8*(1 if math.sin(a)>0 else -1)) for a in (i*math.pi/8 for i in range(16))] for n in ("indexFinger","middleFinger","ringFinger","pinky")]; ov2=lambda q:"spline(%s) + spline(%s)"%(f(q),f([(-x,y) for x,y in q[::-1]])); mid=lambda q,k:[(cx+(x-cx)*k,cy+(y-cy)*k) for cx,cy in [(sum(a for a,_ in q)/len(q),sum(b_ for _,b_ in q)/len(q))] for x,y in q]
    PM=[(764,30),(757,12),(760,-10),(776,-22),(798,-23),(818,-28),(840,-38),(850,-32),(853,6),(849,42),(832,47),(804,46),(780,41)]; ks=" + ".join(ov2(q) for q in KN); ps=ov2(PM)
    hide("glove_pads","Rinforzi dei guanti",LEA2,[grp(HN+[R_(ALL2,2,1),R_(topx(" + ".join(ov2(mid(q,.62)) for q in KN)),1.9,5),R_(botx(ring("(%s)"%ps,4)),1.1,.9),"keep(%s, blend: 1)"%grp([topx(ks),botx(ps)])],", blend: 8"),"cut(hand(), blend: 0)"],.5,1.3,"",HAND)
    # bracciale: pannello alzato sopra, rombi imbottiti; sotto cuoio liscio con la cucitura
    PAN=[(560,1482.5),(620,zc(620)),(680,zc(680)),(760,zc(742)),(760,1620),(560,1620)]; rmb=[]
    for m_ in range(-5,6):
        for sg in (1,-1):
            q=[(x,(90-19*sg)+38*m_+sg*19/21.5*(x-603)) for x in np.arange(588,741,7.6)]; q=[surf(x,d_,4.7) for x,d_ in q if 9<=d_<=171]
            if len(q)>2: rmb.append("cut(limb(%s, d: 5, pair: true), blend: 2.6)"%f(q))
    cone=[LX(BR)]; CONE=let("cone",cone,2); inner="cut("+limbX([(556,17,1471,151,149)]+[(x,a,b_,w-11,h_-11) for x,a,b_,w,h_ in BR]+[(756,9,1465,96,84)])+", pair: true), blend: 0)"
    hide("bracers","Bracciali",LEA,cone+["raise(%s, by: 4, blend: 1.6)"%front_((PAN,None))]+rmb+["raise(limb(%s, d: 8, pair: true), by: 2, blend: 2.4)"%f([onX(BR,x,270) for x in (596,640,690,738)]),inner]+ends,1,1.5)
    # bordi: due strisce cucite ai lati del pannello, un giro in cima e uno al polso, arrotolato
    xs=[592+i*12.5 for i in range(13)]; ST=[(x,zc(x)-7.4) for x in xs]+[(x,zc(x)+7.4) for x in xs[::-1]]; EL=[(xe(1640)+14,1640),(xe(1300)+14,1300),(xe(1300)+23,1300),(xe(1640)+23,1640)]; WR=[(732.5,1640),(732.5,1300),(760,1300),(760,1640)]; SX=(611,664,719); dash=[]
    def run_(x0,x1,dz):                                                     # punti lungo la striscia, non sotto le borchie
        x=x0
        while x+6<x1:
            if min(abs(x+3-q) for q in SX)>8.5:
                for sd in (0,1): a=[math.degrees(math.asin(max(-1,min(1,(zc(u)+dz-sec(BR,u)[1])/(sec(BR,u)[3]/2))))) for u in (x,x+3,x+6)]; dash.append("limb(%s, d: [1.3, 2.3, 1.3], pair: true)"%f([surf(u,q if not sd else 180-q,5.75) for u,q in zip((x,x+3,x+6),a)]))
            x+=9.4
    run_(600,732,5); run_(600,732,-5)
    dash+=["limb(%s, d: [1.3, 2.3, 1.3], pair: true)"%f([surf(736.6,d_+k,5.75) for k in (0,3.6,7.2)]) for d_ in range(0,360,12)]
    hide("bracer_rims","Bordi dei bracciali",EDGE,[grp(cone+[R_(ALL2,5.6,1),"keep(%s, blend: 1)"%front_((ST,None),(EL,None),(WR,None))],", blend: 1"),"cut(cone(), blend: 0)"]+ends+dash+["limb(%s, d: 6.4, pair: true)"%f([list(p) for p,_,_ in ringX(BR,741,2.6,n=28)])],.6,1.2,"",CONE)
    # cinghiette: passano sotto, da una striscia all'altra; la punta esce dalla fibbia
    SB=(637.5,692); bx=lambda x,w_:[(x-w_,1300),(x+w_,1300),(x+w_,zc(x)-3),(x-w_,zc(x)-3)]; tg=lambda x:"limb(%s, d: [13, 13, 13, 13, 7], pair: true)"%f([surf(x,d_,6) for d_ in (-20,-32,-46,-60,-70)])
    hide("bracer_straps","Cinghiette dei bracciali",BROWN,[grp(cone+[R_(ALL2,4.2,1),"keep(%s, blend: 1)"%front_(*((bx(x,6.6),None) for x in SB))],", blend: 1"),grp(cone+[R_(ALL2,6.6,1),"keep(%s, blend: 1)"%grp([tg(x) for x in SB])],", blend: 0.6"),"cut(cone(), blend: 0)"]+["cut(ball(%s, d: 3.6, pair: true), blend: 0.3)"%f(surf(x,d_,7)) for x in SB for d_ in (-38,-50)],.5,1.3,"",CONE)
    fr=lambda w_,h_,b_,th,q: frame(w_,h_,b_,th,q["at_"],q["t_"],True)[0][:-1]+", pair: true)"
    silver("bracer_silver","Argento dei bracciali",[button(5.3,pair=True,**putX(BR,x,d_,6.6)) for x in SX for d_ in (10,170)]+[fr(19,23,3.8,4.6,putX(BR,x,-17,7.2,90)) for x in SB],.4,.8)
    # pelo in cima: due giri che scavalcano il bordo verso il gomito, uno che si apre in fuori, uno dentro che chiude il vuoto con la manica
    U_=lambda v:v/np.linalg.norm(v,axis=-1,keepdims=True); pf=np.array([(40,.2),(30,2.2),(17,7),(3,10.5),(-10,10.5),(-21,7),(-30,1.5)],float); k_=np.r_[0,np.cumsum(np.hypot(*np.diff(pf,axis=0).T))]; s_=np.arange(0,k_[-1],5.); dx,ro=(np.interp(s_,k_,pf[:,i]) for i in (0,1)); dx,ro=(np.convolve(np.r_[v[0]*2-v[1],v,v[-1]*2-v[-2]],(.25,.5,.25),"valid") for v in (dx,ro)); tx,tr=np.gradient(dx),np.gradient(ro); h=np.hypot(tx,tr); tx,tr=tx/h,tr/h; el=lambda a:xe(1471+72*math.sin(math.radians(a)))
    rg=lambda dx_,k,n=72:[(np.array([el(a)+dx_,*p[1:]]),np.array(N)) for a,(p,N,_) in zip(np.arange(n)*360/n,ringX(BR,lambda a:max(577.,el(a)+dx_),k,n=n))]
    PR=[]; NR=[]
    for a_,b_,c_,d_ in zip(dx,ro,tx,tr): q=rg(a_,b_); PR.append([p for p,_ in q]); NR.append([U_(N*(-c_)+np.array([d_,0,0])) for _,N in q])
    CU=pelt.Comb(np.array(PR),np.array(NR),np.full(72,len(PR)-1),5.,True); KB=dict(strands=4,tints=(("",.62),("light",.38)))
    B=[pelt.locks(CU,L=48,W=22,every=15,last=6,lift=.2,flick=.22,seed=61,**KB)]
    ins=[(p-N*5,-N*.25+np.array([-1,0,0]),U_(np.array([-1,0,0])-N*.75)) for p,N in rg(2,0)]; B.append(pelt.locks(pelt.brim([(p,U_(n),v) for p,n,v in ins],n=14,back=1,closed=True,drop=.12),L=38,W=22,every=10,strands=3,lift=.12,seed=64,tints=KB["tints"]))      # dentro: chiude il vuoto con la manica
    B=merge(*B); furs("fur_bracer","Pelo dei bracciali",B,{"":FURM,"light":FURL},pair=True,count=46,wide=1.8,least=12,up=(-.02,.10,.16),tone=lambda P_:0*P_[:,0]+1.05); print("CIUFFI guanto",sum(len(v) for v in B.values())//22)
    # placca sul dorso: foglia d'argento che segue la mano, orlo rialzato, nodo a tre anelli; un laccio la lega alle dita e al polso
    PL=[(750,0),(752,5.4),(757,7.4),(763,9.6),(770,16.5),(780,22.6),(791,23.4),(802,18.6),(810,11.4),(815,7.6),(820,6),(824,3.6),(825.5,0)]; PL=[(x,y-2) for x,y in PL+[(x,-y) for x,y in PL[-2:0:-1]]]; pl="spline(%s)"%f(PL); pm="spline(%s)"%f([(-x,y) for x,y in PL]); two="%s + %s"%(pl,pm)
    if not ready("gloves"): return
    SG=skin_("gloves")
    def top_(x,y,k=0,up=True):                                              # punto del dorso (o del palmo) sopra (x, y), k mm in fuori
        p=np.array([x,y,1486. if up else 1420.]); d_=np.array([[0,0,1. if up else -1.]])
        for _ in range(5): q,n,_e=SG.near(p[None],d_); p[2]+=float((q[0]-p)@n[0])/float(n[0][2])
        return (p+n[0]*k).tolist()
    kn=[top_(787-13/3*(math.cos(t_)-2*math.cos(2*t_)),-2+13/3*(math.sin(t_)+2*math.sin(2*t_)),5.6+1.1*math.sin(3*t_)) for t_ in (i*2*math.pi/36 for i in range(37))]; ov=[top_(787+17.5*math.cos(a),-2+17.5*math.sin(a),5) for a in (i*2*math.pi/24 for i in range(25))]
    silver("hand_plate","Placche dei guanti",[grp(HN+[R_(ALL2,4.6,1),"raise(%s, by: 1.9, blend: 1.4)"%topx("(%s - offset(%s, -3.6)) + (%s - offset(%s, -3.6))"%(pl,pl,pm,pm)),"keep(%s, blend: 1.4)"%topx(two)],", blend: 8"),"cut(hand(), blend: 0)","limb(%s, d: 3.4, pair: true)"%f(kn),"limb(%s, d: 2.2, pair: true)"%f(ov),"ball(%s, d: [7.4, 7.4, 6], pair: true)"%f(top_(787,-2,5.2))]+["ball(%s, d: [5.4, 5.4, 4.6], pair: true)"%f(top_(x,y,5.6)) for x,y in ((765,-2),(810,-2))],.5,.75,"",HAND)
    c0,c1=top_(768,-2,3),top_(808,-2,3); _low(None,kind="plate",piece="hand_plate",shape=[(x-788,y+2) for x,y in PL],on="xz",th=6,turn=[-90,math.degrees(math.atan2(c0[2]-c1[2],40)),0],at=top_(788,-2,3),pair=True,rim=True,clasp=True)
    LC=[[top_(820,-2,5),top_(830,-2+d_*6,2.4),top_(842,-10.5+d_*9.5,2),top_(856,-10.5+d_*11.4,1.6),[867,-10.5+d_*11.6,1466],[868,-10.5+d_*11.6,1452]] for d_ in (-1,1)]+[[top_(755,-2,5),top_(748,-2+d_*7,2.4),top_(739,-2+d_*15,2),top_(728,-2+d_*20,1)] for d_ in (-1,1)]
    hide("hand_lace","Lacci delle placche",BROWN2,["limb(%s, d: 4, pair: true)"%f(l) for l in LC]+["limb(%s, d: 3.4, pair: true)"%f([top_(x+3*math.cos(a),-2+7*math.sin(a),6.4) for a in (-1.7,-.85,0,.85,1.7)]) for x in (752,820)],.8,1)
    for l in LC: LOW.append(dict(kind="cord",piece="hand_lace",pts=[list(map(float,q)) for q in l],d=[4]*len(l),up=None,ups=[[0,0,1]]*len(l),closed=False,pair=True))
mani()
# ---- GAMBE: braghe di lana con le pieghe, fascia in vita allacciata, pannello di cuoio a losanghe sul fianco della coscia, ginocchiere a scudo con le cinghiette dietro
def gambe():
    LG=[(965,86,-38,150,196),(900,98,-44,200,212),(800,113,-53,206,206),(740,121.5,-52,197,206),(700,127,-51,187,205),(650,133.5,-46.5,176,188),(600,140,-41,166,174),(562,147,-36,167,176),(534,155,-27,174,186),(511,160.5,-17.5,173,185),(492,165,-9,160,176),(476,167.5,0,149,165)]+[q for q in LEG if q[0]<=470]
    PV=PEL+[(868,0,-44,300,184),(838,0,-46,190,130)]                        # il cavallo scende morbido tra le gambe
    rn=random.Random(11); side=lambda sh,x=240,w=190:grp(["slab(%s, %d, on: yz, round: 0.5, at: [%d, 0, 0])"%(sh,w,s_*x) for s_ in (1,-1)])      # sagoma (y, z) vista di fianco, solo la metà esterna di ogni gamba
    def push(S_,x,y,z): cx,cy,w,d=sec(S_,z); k=math.hypot(2*(x-cx)/w,2*(y-cy)/d); return (x,y) if k>=1 or k<.05 else (cx+(x-cx)/k,cy+(y-cy)/k)
    def P3(z,ph):                                                           # punto sulle braghe lisce: ph angolo attorno alla gamba (0 davanti, 90 fuori, 180 dietro)
        x,y,_=onZ(LG,z,ph)
        if z>=838: x,y=push(PV,x,y,z)
        return (x,y,z)
    def face(x,z,sg=-1):                                                    # punto davanti (-1) o dietro (1) a x dato
        q=[]
        for S_,ok in ((PV,z>=838),(LG,z<=965)):
            cx,cy,w,d=sec(S_,z); u=2*(x-cx)/w
            if ok and abs(u)<1: q.append(cy+sg*d/2*math.sqrt(1-u*u))
        return (x,(min if sg<0 else max)(q),z)
    taper=lambda pts,q,by,b_:"raise(limb(%s, d: %s, pair: true), by: %s, blend: %s)"%(f(pts),f([max(3,v) for v in q]),f(by),f(b_))
    fold=lambda pts,w,by,k=.7:taper(pts,[w*.42*math.sin(math.pi*i/(len(pts)-1)) for i in range(len(pts))],by,w*k)      # anima sottile e sfumatura larga: niente bordi netti
    gather=lambda z,h,a:taper([P3(z+h*u,a+rn.uniform(-5,5)*u) for u in (0,.45,1)],[13,9,3],3.6,6)
    sk_=lambda pts,w,by,sg=-1:fold([face(x,z,sg) for x,z in pts],w,by)
    lf=lambda z0,z1,a0,a1,w=20,by=6,n=4,arc=0:fold([P3(z0+(z1-z0)*i/n-arc*math.sin(math.pi*i/n),a0+(a1-a0)*i/n) for i in range(n+1)],w,by)
    KST=[((134,-46,662),19,(3,-4)),((152,-30,545),19,(-7,3))]                # cinghiette della ginocchiera: centro, altezza, inclinazione
    F_=[sk_(*q) for q in (([(6,866),(30,922),(46,960),(58,1000)],18,4.5),([(8,850),(40,886),(74,918),(106,946)],20,4.5),([(10,834),(54,858),(104,880),(150,892),(184,898)],22,4.5),([(20,814),(58,816),(100,826),(136,838)],20,4.5),      # raggiera dal cavallo, davanti e dietro
        ([(8,862),(44,910),(80,952),(110,994)],20,4.5,1),([(10,842),(52,868),(98,892),(136,906)],22,4.5,1),([(24,814),(72,800),(120,804),(160,818)],22,4.5,1),([(28,780),(72,764),(112,764),(146,772)],19,4.5,1))]
    F_+=[lf(*q) for q in ((1002,846,44,22,26,4.5),(900,764,-40,-6,26,4),(836,726,44,8,26,4),(1000,800,146,158,26,4.5),(870,744,-150,-176,25,4.5),(830,712,-118,-92,24,4),   # tese lungo la coscia
        (640,606,104,186,20,7,5),(630,596,-94,-178,18,7,5),(606,580,214,112,17,7,5),(590,566,98,196,16,6.5,5),(572,556,-88,-186,16,6.5,5),     # ventaglio dietro il ginocchio
        (530,522,-150,-40,18,6.5,5,5),(526,532,40,170,18,6.5,5,6),(508,502,-70,70,16,5.5,5,4),(506,512,90,214,17,6,5,5),(496,494,150,290,14,5,5,3))]                      # stoffa che si ammucchia sopra lo stivale
    F_+=[gather(701 if -30<a<42 else 674,rn.uniform(22,40) if -30<a<42 else rn.uniform(24,62),a+rn.uniform(-4,4)) for a in range(-78,276,15) if not 48<a<116]+[gather(652,-rn.uniform(14,32),a+rn.uniform(-4,4)) for a in range(122,268,17)]      # arricciature sopra la cinghietta di sopra e sotto
    for i in range(11):                                                      # arricciatura fine dove entra nello stivale
        a=i*360/11+17; F_.append("raise(limb(%s, d: [3, 10, 11, 8], pair: true), by: 3.4, blend: 9)"%f([onZ(LG,z,a+k,1.01) for z,k in ((520,-4),(504,0),(490,2),(474,3))]))
    press="raise(%s, by: -3.4, blend: 11)"%grp([ringat(*q)[:-1]+", pair: true)" for q in KST])      # le cinghiette stringono la stoffa
    TR=[limbZ(PV)+")",limbZ(LG)+", pair: true, blend: 20)"]+F_+["raise(limb(%s, d: 5), by: -1.6, blend: 2)"%f([face(0,z) for z in (1006,960,910,868,840)]),press]; TRL=let("tro",TR,12)
    wool("trousers","Braghe",WOOL,TR+["cut(%s)"%xz(box(-450,450,1102,1300),900),"cut(%s)"%xz(box(-450,450,-60,91),900)],12,Q("DT",2.8),BODY)
    # fascia in vita: due coste cucite, spacco davanti chiuso da un laccio incrociato. Sta nel vuoto della giacca
    WB=[(z,*sec(PEL,z)[:2],sec(PEL,z)[2]+k,sec(PEL,z)[3]+k) for z,k in ((1012,9.4),(1026,9.4),(1064,9),(1092,9),(1104,9.4))]; wy=lambda x,z,k:[x,sec(WB,z)[1]-sec(WB,z)[3]/2*math.sqrt(1-(2*x/sec(WB,z)[2])**2)-k,z]
    lace=["limb(%s, d: 4.4)"%f([wy(s_*x,z,k) for x,z,k in q]) for s_ in (1,-1) for q in [[(-13,z,-1),(-6,z+4,2.4),(6,z+10,2.6+.8*s_),(13,z+14,-1)] for z in (1030,1046,1062,1078)]]+["limb(%s, d: 4)"%f([wy(s_*x,z,k) for x,z,k in ((2,1092,3),(12,1088,5),(17,1070,3.4),(15,1050,3))]) for s_ in (1,-1)]
    wool("waist","Fascia in vita",WOOL2,[limbZ(WB,0,12)+")",R_(xz(" + ".join(box(-300,300,z,z+4) for z in (1018,1026,1092,1099)),900),1.3,1.2),"cut(%s, blend: 1.5)"%xz(box(-2.2,2.2,1026,1120),200,(0,-160,0)),"cut(%s), blend: 0)"%limbZ(PEL)]+lace,1.2,Q("DW",1.6))
    # pannello sul fianco della coscia: orlo liscio con la cucitura, losanghe bombate, una rossa; cordoncino rosso a sopraggitto tutto attorno
    Y0,A_,B_,ZT=-36,21,32,613; n_=A_*B_/math.hypot(A_,B_); dia=lambda i,j,k:pol([(Y0+A_*i+y*(1-k/n_),ZT+B_*(j+1)+z*(1-k/n_)) for y,z in ((0,-B_),(A_,0),(0,B_),(-A_,0))])
    HWP=2*A_+9; TIP=ZT-9*math.hypot(A_,B_)/A_; VZ=TIP+HWP*B_/A_; PN=[(Y0,TIP),(Y0+HWP,VZ),(Y0+HWP,930),(Y0-HWP,930),(Y0-HWP,VZ)]; IN_=[(Y0,ZT),(Y0+2*A_,ZT+2*B_),(Y0+2*A_,922),(Y0-2*A_,922),(Y0-2*A_,ZT+2*B_)]
    IJ=[(i,j) for j in range(0,9) for i in range(-2,3) if (i+j)%2==0 and (abs(i)<=j)]; RD=(0,2)      # la losanga rossa
    los=lambda k:"(%s) - (offset(%s, 60) - %s)"%(" + ".join(dia(i,j,k) for i,j in IJ),pol(IN_),pol(IN_))
    hide("thigh_panels","Pannelli di cuoio a losanghe",LEA,[grp(["tro()",R_(ALL2,3,1),R_(side(los(1.4)),1.8,1.3),R_(side(los(7.5)),1.5,9),"keep(%s, blend: 0)"%side(pol(PN))],", blend: 1"),"cut(tro(), blend: 0)","cut(%s, blend: 0)"%side(dia(*RD,.6))],.5,Q("DTP",1.75),"",TRL)
    hide("panel_red","Losanga rossa",RED,[grp(["tro()",R_(ALL2,5.8,1),R_(side(dia(*RD,7.5)),1.5,9),R_(side("%s - %s"%(dia(*RD,.6),dia(*RD,4.2))),1.3,1.1),"keep(%s, blend: 0)"%side(dia(*RD,1))],", blend: 1"),"cut(tro(), blend: 0)"],.5,Q("DTR",1.3),"",TRL)
    xs=lambda y,z:max(sec(S_,z)[0]+sec(S_,z)[2]/2*math.sqrt(max(.02,1-(2*(y-sec(S_,z)[1])/sec(S_,z)[3])**2)) for S_ in ([LG] if z<838 else [LG,PV]))
    def walk(P_,step,d=0,closed=True):                                       # passi regolari lungo una sagoma spostata di d mm in fuori: (punto, tangente)
        o=[]; q=P_+P_[:1] if closed else P_; s_=sum(a[0]*b_[1]-b_[0]*a[1] for a,b_ in zip(P_,P_[1:]+P_[:1])); s_=1 if s_>0 else -1
        for a,b_ in zip(q,q[1:]):
            l=math.dist(a,b_); t_=((b_[0]-a[0])/l,(b_[1]-a[1])/l); n=max(1,round(l/step))
            o+=[((a[0]+t_[0]*l*(i+.5)/n+t_[1]*d*s_,a[1]+t_[1]*l*(i+.5)/n-t_[0]*d*s_),t_) for i in range(n)]
        return o
    whip=grp(["limb(%s, d: [[22, 3, 3]])"%f([[xs(p[0],p[1])+4,p[0]+k*(t_[0]*.62-t_[1]*.78)*4.4,p[1]+k*(t_[1]*.62+t_[0]*.78)*4.4] for k in (-1,1)]) for p,t_ in walk(PN,8.6,2.7) if p[1]<926],", pair: true")
    hide("panel_rims","Cordoncino rosso dei pannelli",RED2,[grp(["tro()",R_(ALL2,.8,1),R_(side("offset(%s, 5.4) - offset(%s, 0.4)"%(pol(PN),pol(PN))),3.4,3.4),R_(whip,1.5,1.3),"keep(%s, blend: 0)"%side("offset(%s, 6.6) - offset(%s, -0.8)"%(pol(PN),pol(PN)))],", blend: 1"),"cut(tro(), blend: 0)"],.5,Q("DPR",1.4),"",TRL)
    # ginocchiere a scudo: bombate, costa in mezzo, punta in basso; bordo doppio, cinque borchie, due cinghiette dietro
    KC=lambda z:133.5+(696-z)*.13; HK=[(0,698),(27,692),(48,677),(61,656),(67,633),(69,610),(53,580),(38,552),(24,527),(12,507),(0,494)]; HK=HK+[(-u,z) for u,z in HK[-2:0:-1]]; KN=[]
    for i in range(len(HK)):                                                 # curva liscia fra i punti, spigolo vivo in cima, alle spalle e in punta
        p0,p1,p2,p3=(HK[(i+k)%len(HK)] for k in (-1,0,1,2)); p0=p0 if i not in (0,5,10,15) else p1; p3=p3 if (i+1)%len(HK) not in (0,5,10,15) else p2
        for u in (0,.33,.67): q=[.5*(2*p1[k]+(p2[k]-p0[k])*u+(2*p0[k]-5*p1[k]+4*p2[k]-p3[k])*u*u+(3*p1[k]-p0[k]-3*p2[k]+p3[k])*u**3) for k in (0,1)]; KN.append((KC(q[1])+q[0],q[1]))
    KS=pol(KN); kf=lambda sh:xz(sh,160,(0,-126,0)); ins=lambda a,b_:"(offset(%s, %s) - offset(%s, %s))"%(KS,f(-a),KS,f(-b_)); LK=[q for q in LG if 474<q[0]<=800]; kp=lambda u,z,k=0:[KC(z)+u,onZ(LK,z,math.degrees(math.asin(max(-1,min(1,2*(KC(z)+u-sec(LK,z)[0])/sec(LK,z)[2])))))[1]-k,z]
    KB=[limbZ(LK)+", blend: 20)","raise(ball(%s, d: [58, 150, 84]), by: 9, blend: 54)"%f(kp(0,610)),"raise(limb(%s, d: [8, 18, 24, 20, 8]), by: 3.6, blend: 20)"%f([kp(0,z,6) for z in (672,645,606,560,520)])]
    LZ=pol([(KC(604)+x,604+z) for x,z in ((0,-40),(22,0),(0,40),(-22,0))])                                                                    # losanga sbalzata sulla costa
    KE=[R_(ALL2,2.8,1),R_(kf("offset(%s, -9)"%KS),2.6,9)]                       # sottile al bordo, piena dentro
    KNF=let("knee",[grp(KB+KE+["keep(%s, blend: 0)"%kf(KS)],", pair: true, blend: 1")])
    hide("knees","Ginocchiere a scudo",LEA2,[grp(KB+KE+[R_(kf("%s - offset(%s, -4)"%(LZ,LZ)),1.9,1.3),R_(kf("offset(%s, -8)"%LZ),1.2,5),"keep(%s, blend: 0)"%kf("offset(%s, -7)"%KS)],", pair: true, blend: 1"),"cut(tro(), blend: 0)"],.5,Q("DK",1.5),"",TRL)
    hide("knee_rims","Bordi delle ginocchiere",EDGE,[grp(KB+KE+[R_(kf(ins(.6,6.4)),4.2,3.4),"keep(%s, blend: 0)"%kf(ins(0,7.4))],", pair: true, blend: 1"),"cut(tro(), blend: 0)",],.5,Q("DKR",1.3),"",TRL+KNF)
    hide("knee_straps","Cinghiette delle ginocchiere",BROWN,[grp([limbZ(LK)+", blend: 20)",R_(ALL2,5.6,1),R_(grp([ringat(a,w-9,t_) for a,w,t_ in KST]),1,1.4),"keep(%s, blend: 0)"%grp([ringat(*q) for q in KST])],", pair: true, blend: 1"),"cut(tro(), blend: 0)","cut(%s, blend: 0)"%grp([kf("offset(%s, -3)"%KS)],", pair: true"),"cut(knee(), blend: 0)"],.5,Q("DKS",1.6),"",TRL+KNF)
    zst=lambda q,deg:(lambda n,p:q[0][2]-(n[0]*(p[0]-q[0][0])+n[1]*(p[1]-q[0][1]))/n[2])(rot((0,0,1),(*q[2],0)),onZ(LK,q[0][2],deg))
    for q in KST: LOW.append(dict(kind="band",piece="knee_straps",half=q[1]/2,closed=False,pair=True,rays=[(lambda p:[[p[0]+n[0]*60,p[1]+n[1]*60,p[2]],[-v for v in n],[0,0,1]])(onZ(LK,zst(q,d_),d_)) for d_ in range(50,311,20) for n in [_u((math.sin(math.radians(d_))/sec(LK,q[0][2])[2],-math.cos(math.radians(d_))/sec(LK,q[0][2])[3],0))]]))
    if not ready("knees","thigh_panels"): return
    bs=[]                                                                    # argento: borchie dello scudo, fibbie delle cinghiette, bollini agli incroci delle losanghe
    for u,z in ((0,675),(46,641),(-46,641),(33,575),(-33,575)): p,n=seen_from("knees",-1,[(KC(z)+u,z)],1.6,True)[0]; bs.append(button(6.8,tuple(p),facing(n),True))
    for q in KST: z=zst(q,116); bs+=small(LK,z,116,8.2,21,27)
    for i,j in ((0,1),(0,3),(1,2),(-1,2),(1,0),(-1,0),(1,4),(-1,4)): y,z=Y0+A_*i,ZT+B_*(j+1); p,n=nearest("thigh_panels",[(xs(y,z)+5,y,z)],0,True)[0]; bs.append("ball(%s, d: 6.4, pair: true)"%f(p))
    silver("knee_studs","Borchie e fibbie delle gambe",bs,.4,.9)
    sm=[nearest("thigh_panels",[(xs(p[0]+k*t_[0]*3.2,p[1]+k*t_[1]*3.2)+5,p[0]+k*t_[0]*3.2,p[1]+k*t_[1]*3.2) for k in (-1,0,1)],.3) for p,t_ in walk(PN,10.5,-4.6) if p[1]<922]
    for p,t_ in walk(KN,10.5,-12.5):
        try: sm.append(seen_from("knees",-1,[(p[0]+k*t_[0]*3.2,p[1]+k*t_[1]*3.2) for k in (-1,0,1)],.3))
        except ValueError: pass
    hide("leg_seams","Cuciture di pannelli e ginocchiere",EDGE,threads(sm,2.8,True),.4,.9)
    LINES.update(WKNEE=KN,WPANEL=PN,WPANEL_IN=IN_)
gambe()
# ---- PIEDI: scarpa di cuoio nero col tacco e la mascherina, gambale tutto di pelo di lupo, cuoio liscio davanti con le pieghe alla caviglia e la linguetta, cinghie brune incrociate davanti e dietro, polsino folto
def piedi():
    BT=[(468,168,2.2,160,176),(440,169,8,161,181),(400,170,15,159,181),(350,170,17,154,168),(300,171.5,15.5,140,151),(250,173,14,122,133),(205,173,16,109,121),(160,173,19,99,115),(120,171,21,99,122),(80,168,25,99,130),(54,168,27,99,130)]
    FS=[((167,44,32),(95,94,118)),((167,-24,33),(97,92,122)),((169.5,-88,26),(109,92,99)),((170,-140,20),(110,80,78)),((167,-176,15),(86,62,58))]
    FOOT="limb(%s, d: %s, blend: 24)"%(f([a for a,_ in FS]),f([b_ for _,b_ in FS])); FN=[tuple(tuple(p+(q-p)*k/12 for p,q in zip(u,v)) for u,v in zip(a,b_)) for a,b_ in zip(FS,FS[1:]) for k in range(13)]
    yzs=lambda sh,x,th,r=.5:"slab(%s, %s, on: yz, round: %s, at: [%s, 0, 0])"%(sh,f(th),f(r),f(x)); PR=", pair: true, blend: 12"
    def foot(o,v):                                                          # dove il raggio da o verso v esce dalla scarpa
        lo,hi=0,260
        for _ in range(22):
            m=(lo+hi)/2; p=[a+b_*m for a,b_ in zip(o,v)]; lo,hi=(m,hi) if min(sum((2*(a-c_)/d)**2 for a,c_,d in zip(p,q,e)) for q,e in FN)<1 else (lo,m)
        return [a+b_*lo for a,b_ in zip(o,v)]
    sole=lambda k,z=6,n=26:[(p[0]+k*math.sin(a),p[1]-k*math.cos(a)) for a in (i*2*math.pi/n for i in range(n)) for p in [foot((168,-60,z),(math.sin(a),-math.cos(a),0))]]      # giro della scarpa in basso, k mm più largo
    def tomaia(y,deg): a=math.radians(deg); q=min(FN,key=lambda e:abs(e[0][1]-y))[0]; return foot((q[0],y,q[2]),(math.sin(a),0,math.cos(a)))
    def crv(P_,sharp=(),n=3):                                               # curva chiusa liscia per i punti; sharp = indici degli spigoli vivi
        o=[]; m=len(P_)
        for i in range(m):
            p0,p1,p2,p3=(P_[(i+k)%m] for k in (-1,0,1,2)); p0=p1 if i in sharp else p0; p3=p2 if (i+1)%m in sharp else p3
            o+=[tuple(.5*(2*p1[k]+(p2[k]-p0[k])*u+(2*p0[k]-5*p1[k]+4*p2[k]-p3[k])*u*u+(3*p1[k]-p0[k]-3*p2[k]+p3[k])*u**3) for k in (0,1)) for u in (j/n for j in range(n))]
        return o
    # scarpa: mascherina in punta, quartiere e contrafforte rialzati, pieghe dove si piega il piede
    CAP=[(96,-110),(122,-123),(146,-134),(169,-138),(192,-134),(216,-123),(242,-110)]; QUA=[(-66,112),(-58,86),(-47,62),(-34,38),(-24,16),(-16,-20)]; CON=[(8,-20),(14,12),(26,42),(42,62),(66,74),(130,78)]
    BS1=[limbZ(BT)+")",FOOT,R_("slab(%s, 300, on: xy, round: 0.5)"%pol(CAP+[(242,-280),(96,-280)]),1.8,1.2),R_(yzs(pol(QUA+[(150,-20),(150,112)]),168,220),1.5,1.2),R_(yzs(pol(CON+[(130,-20)]),168,220),1.6,1.2)]+\
        ["raise(limb(%s, d: %s), by: %s, blend: 12)"%(f([tomaia(y+abs(a)*k,a) for a in (-42,-21,0,21,42)]),f([3,w*.8,w,w*.8,3]),f(by)) for y,w,by,k in ((-109,8,2.2,.12),(-90,8,2,.05))]+\
        ["cut(slab(rect(900, 900), 200, on: xy, round: 0.5, at: [0, 0, -100]), blend: 1)","cut(%s, blend: 1.5)"%xz(box(-450,450,466,640),900)]
    BOOT=let("boot",[grp(BS1,PR)]); VOID=["cut("+limbZ([(520,168,-4,156,172)]+[(z,x,y,w+3,d+3) for z,x,y,w,d in LEG if 98<=z<=470])+", pair: true), blend: 0)"]
    hide("boots","Stivali",LEAD,[grp(BS1,PR)]+VOID,1,Q("DB",2.1),BODY)
    pel=lambda k:[limbZ(BT)+")",R_(ALL2,k,1)]; PELT=let("pelt",[grp(pel(3),PR)])
    ROLL="limb(%s, d: [[30, 30, 44]])"%f([p for p,_,_ in ringZ(BT,460,11,n=18)])
    wool("boot_pelt","Gambale di pelo, guscio",FURD,[grp([grp(pel(3)+["keep(%s, blend: 0)"%xz(box(60,290,100,464),500)]),ROLL],", pair: true, blend: 5"),"cut(boot(), blend: 0)"],.5,Q("DBP",2.4),"",BOOT)
    # cuoio davanti: segue il gambale, si allarga sul collo del piede, pieghe alla caviglia; bordo ribattuto. Sopra, la linguetta a triangolo
    cz=lambda z:sec(BT,z)[0]; FB=[q for q in BT if q[0]>=205]+[(160,173,18.5,103,119),(118,171.5,18,107,130)]
    FO=[ridge([onZ(FB,z0+(z1-z0)*i/4-a_*math.sin(math.pi*i/4),a0+(a1-a0)*i/4) for i in range(5)],w,by,w*.6) for z0,z1,a0,a1,w,by,a_ in ((276,246,-66,10,18,5.5,5),(262,226,66,-4,17,6,6),(236,206,-64,34,16,6.5,4),(222,184,66,-22,17,6.5,6),(190,176,-64,8,14,5.5,3),(192,158,64,4,14,5,4),(166,146,-60,30,13,5,3),(214,200,-12,30,11,-2.5,2),(300,276,-58,-30,14,3,0),(312,268,56,34,14,3,0))]
    HF=[(62,470),(61,430),(58,376),(53,316),(46,258),(42,214),(43,178),(47,148),(51,130),(43,121),(23,115),(0,112)]; FR_=[(cz(max(z,54))+u,z) for u,z in crv(HF+[(-u,z) for u,z in HF[-2::-1]],(0,2*len(HF)-2))]; FS_=pol(FR_); ff=lambda sh:xz(sh,190,(0,-78,0))
    fr0=[limbZ(FB)+")"]+FO+[R_(ALL2,7,1)]; FRONT=let("front",[grp(fr0+["keep(%s, blend: 0)"%ff(FS_)],PR)])
    hide("boot_front","Cuoio davanti",LEA,[grp(fr0+[R_(ff("%s - offset(%s, -5)"%(FS_,FS_)),1.7,1.3),"keep(%s, blend: 0)"%ff(FS_)],PR),"cut(pelt(), blend: 0)","cut(boot(), blend: 0)"],.5,Q("DBF",1.6),"",BOOT+PELT)
    TH=[(50,474),(45,432),(30,390),(0,343),(-30,390),(-45,432),(-50,474)]; TG=[(cz(z)+3+u,z) for u,z in crv(TH,(0,3,6))]; TS=pol(TG)
    hide("boot_tongue","Linguetta",LEA2,[grp(fr0+[R_(ALL2,3.8,1),R_(ff("%s - offset(%s, -4.6)"%(TS,TS)),1.6,1.2),"keep(%s, blend: 0)"%ff("%s & %s"%(TS,box(60,290,300,462)))],PR),"cut(front(), blend: 0)","cut(boot(), blend: 0)"],.5,Q("DBT",1.3),"",BOOT+FRONT)
    # suola: guardolo cucito, suola scura, tacco a strati
    s1,s2,sw=sole(6.6),sole(8),sole(5.4,7); HY=12
    hide("soles","Suole e tacchi","#241f1e",[grp(["slab(spline(%s), 14, on: xy, round: 4.5, at: [0, 0, -5])"%f(s1),"cut(slab(rect(300, 58, center: [168, %s]), 18, on: xy, round: 4, at: [0, 0, -14.5]), blend: 1)"%f(HY-29),
        "group([slab(spline(%s), 17, on: xy, round: 2.5, at: [0, 0, -4.5]), keep(slab(rect(300, 200, center: [168, %s]), 90, on: xy, round: 1.5), blend: 0)], blend: 0.8)"%(f(s2),f(HY+100)),
        R_("slab(rect(300, 200, center: [168, %s]), 1.6, on: xy, round: 0.4, at: [0, 0, -7.4])"%f(HY+102),-1.1,.8),R_("slab(rect(300, 200, center: [168, %s]), 1.6, on: xy, round: 0.4, at: [0, 0, -1.6])"%f(HY+102),-1.1,.8),"cut(slab(rect(900, 900), 200, on: xy, round: 0.5, at: [0, 0, -113]), blend: 0)"],", pair: true"),"cut(boot(), blend: 0)"],.8,Q("DSO",1.4),"",BOOT)
    LN=[0.]; WR=sole(3.6,7,90); WR+=WR[:1]
    for a,b_ in zip(WR,WR[1:]): LN.append(LN[-1]+math.dist(a,b_))
    def wat(u): i=next(j for j in range(len(LN)-1) if LN[j]<=u<=LN[j+1]+1e-6); q=(u-LN[i])/(LN[i+1]-LN[i]); return [WR[i][k]+(WR[i+1][k]-WR[i][k])*q for k in (0,1)]
    nd=round(LN[-1]/9.5); wd=["limb(%s, d: 3)"%f([[*wat(LN[-1]*(i+q)/nd),7.6] for q in (.2,.5,.8)]) for i in range(nd)]
    hide("welts","Guardoli cuciti",EDGE,[grp(["slab(spline(%s), 6, on: xy, round: 2, at: [0, 0, 4.4])"%f(sw)]+wd,", pair: true"),"cut(boot(), blend: 0)"],.5,Q("DWE",1.3),"",BOOT)
    # cinghie: due anelli inclinati che si incrociano davanti e dietro, sopra il pelo schiacciato; quella che scende in fuori sta sopra
    AT=(171.5,15.5,311); W=21; ST=[(AT,W,(-7,-29)),(AT,W,(-7,29))]; KA=(10.4,12.8)
    def zat(q,x,y): n=rot((0,0,1),(*q[2],0)); return q[0][2]-(n[0]*(x-q[0][0])+n[1]*(y-q[0][1]))/n[2]
    def on(q,deg,k):                                                        # punto sulla cinghia, normale e verso
        def pt(a):
            z=q[0][2]
            for _ in range(5): p=onZ([(z_,a_,b_,w+2*k,d+2*k) for z_,a_,b_,w,d in BT],z,a); z=zat(q,p[0],p[1])
            return onZ([(z_,a_,b_,w+2*k,d+2*k) for z_,a_,b_,w,d in BT],z,a)
        p=pt(deg); T_=_u(_d(pt(deg+3),pt(deg-3))); s_=_u(_d(onZ(BT,p[2]+8,deg),onZ(BT,p[2]-8,deg))); N=_u(_x(_u((T_[0],T_[1],0)),s_)); return p,N,_u(_m((1,T_),(-sum(a*b_ for a,b_ in zip(T_,N)),N)))
    UND=let("under",[grp(pel(5.8),PR)]); gro=lambda q:grp([ringat(q[0],W-5,q[2]),"cut(%s, blend: 0)"%ringat(q[0],W-9,q[2])])
    tail=["raise(limb(%s, d: 17), by: 2.6, blend: 1.2)"%f([on(q,a,k+1)[0] for a in (62,74,86,98)]) for q,k in zip(ST,KA)]
    loop=[]                                                                  # passante fermo dietro la fibbia
    for q,k in zip(ST,KA): p,N,T_=on(q,90,k+3); B_=_x(N,T_); loop.append("raise(limb(%s, d: [[14, 14, 8]]), by: 2.2, blend: 1)"%f([_m((1,p),(e,B_)) for e in (-12,0,12)]))
    hide("boot_straps","Cinghie incrociate",BROWN,[grp(pel(KA[0])+[R_(ringat(*ST[1]),KA[1]-KA[0],1)]+[R_(gro(q),-1.1,.8) for q in ST]+tail+loop+["keep(%s, blend: 0)"%grp([ringat(*q) for q in ST])],PR),"cut(under(), blend: 0)","cut(front(), blend: 0)"],.4,Q("DBS",1.2),"",UND+FRONT)
    for q in ST: lowring(q[0],q[1],(*q[2],0),14,150); LOW[-1]["piece"]="boot_straps"
    LINES.update(WFRONT=FR_,WTONGUE=TG,WCAP=CAP,WQUA=QUA,WCON=CON)
    if not ready("boot_pelt","boot_front","boot_tongue","boots"): return
    # argento: due fibbie per stivale sul lato esterno, borchia della linguetta, borchiette del cuoio davanti
    ag=[]
    def seen(n_,x,z):
        try: return seen_from(n_,-1,[(x,z)],1.4,True)
        except ValueError: return []
    for q,k in zip(ST,KA):
        p,N,T_=on(q,64,k+1.8); B_=_x(N,T_); t_=(math.degrees(math.atan2(-N[2],B_[2])),math.degrees(math.asin(max(-1,min(1,-T_[2])))),math.degrees(math.atan2(T_[1],T_[0]))); ag.append(frame(27,W+11,5.2,6,p,t_,True)[0][:-1]+", pair: true)")
    for n_,u,z,r in (("boot_tongue",3,377,8.2),("boot_front",40,136,5.2),("boot_front",-40,136,5.2)): ag+=[button(r,tuple(p),facing(n),True) for p,n in seen(n_,cz(z)+u,z)]
    silver("boot_silver","Fibbie e borchie degli stivali",ag,.4,.9)
    # cuciture a punti: bordo del cuoio davanti, linguetta, mascherina, quartiere, contrafforte
    def dash(name,line,pitch=10.5,l=3.2,side=None):
        G_=[0.]; o=[]
        for a,b_ in zip(line,line[1:]): G_.append(G_[-1]+math.dist(a,b_))
        m=max(1,round(G_[-1]/pitch))
        def P_(u): u=max(0,min(G_[-1]-1e-6,u)); i=next(j for j in range(len(G_)-1) if G_[j]<=u<=G_[j+1]); q=(u-G_[i])/((G_[i+1]-G_[i]) or 1); return [a+(b_-a)*q for a,b_ in zip(line[i],line[i+1])]
        for i in range(m):
            c_=G_[-1]*(i+.5)/m; q=[P_(c_+e) for e in (-l,0,l)]
            try: o.append(seen_from(name,side,q,.3) if side else nearest(name,q,.3))
            except ValueError: pass                                         # pezzo sotto ancora con la forma di prima: lo sistema il secondo giro
        return o
    st=[]
    for s_ in (1,-1): st+=dash("boot_front",[(cz(z)+s_*(np.interp(z,[q[1] for q in HF[8::-1]],[q[0] for q in HF[8::-1]])-8),z) for z in range(418,135,-12)],side=-1)
    st+=dash("boot_front",[(cz(120)+u,z) for u,z in ((-41,131),(-24,124.5),(0,120.5),(24,124.5),(41,131))],side=-1)
    for s_ in (1,-1): st+=dash("boot_tongue",[(cz(z)+3+s_*u,z) for u,z in ((36,432),(22.5,392),(4,358))],9.5,2.8,side=-1)
    top=lambda x,y:foot((x,y,12),(0,0,1)); st+=dash("boots",[top(x,y-6) for x,y in CAP[1:-1]])+dash("boots",[top(x,y-10.5) for x,y in CAP[1:-1]])
    for s_ in (1,-1):
        st+=dash("boots",[foot((168,y+5.5,z),(s_,0,0)) for y,z in QUA[1:5]])+dash("boots",[foot((168,y+5.5,z),(s_,0,0)) for y,z in CON[1:4]])
    hide("boot_seams","Cuciture degli stivali",EDGE,threads(st,2.7,True),.4,.9)
    # pelo: ciocche lunghe sul gambale, che si accorciano sopra le cinghie; ciuffi che escono di lato da sotto il cuoio; giro alla caviglia sotto l'orlo; polsino pettinato sul rotolo
    zz=[q[0] for q in BT[::-1]]; cX=lambda z:np.interp(z,zz,[q[1] for q in BT[::-1]]); cY=lambda z:np.interp(z,zz,[q[2] for q in BT[::-1]]); hz=[q[1] for q in HF[8::-1]]; hw=lambda z:np.interp(z,hz,[q[0] for q in HF[8::-1]]); K=dict(strands=4,tints=(("",.76),("light",.24))); SK=skin_("boot_pelt"); up=(0,0,1)
    def gap(q,P_): x,y,z=P_.T; n=rot((0,0,1),(*q[2],0)); return z-(q[0][2]-(n[0]*(x-q[0][0])+n[1]*(y-q[0][1]))/n[2])-W/2-2      # quanto sta sopra (o sotto) una cinghia
    BK=[on(q,64,k) for q,k in zip(ST,KA)]
    def tied(P_,L,k):                                                       # il pelo finisce sotto la cinghia che incontra, prima della fibbia; dove passa la cinghia niente
        for q,(p,N,T_) in zip(ST,BK): g=gap(q,P_); d=P_-np.array(p); fb=(np.abs(d@np.array(T_))<24)&(np.abs(d@np.array(N))<30); k=np.where((g>-21)&(g<-3),0,np.where(g>=-3,np.minimum(k,np.where(fb,np.clip((g-9)/L,0,1),np.clip((g+17)/L,.32,1))),k))
        return k
    behind=lambda P_:(P_[:,1]>cY(P_[:,2])+4)|(np.abs(P_[:,0]-cX(P_[:,2]))-hw(P_[:,2])>3)      # non sotto il cuoio davanti
    def fd(P_,N): x,y,z=P_.T; dx,dy=x-cX(z),y-cY(z); th=np.arctan2(dx,-dy); a=.17*np.sign(dx)*(1-ramp(np.abs(th),1.1,2.1))+.14*np.sin(3*th+z/55); return np.c_[a*np.cos(th),a*np.sin(th),-1+0*x]
    pelt.LONG=.95                                                           # le ciocche si fermano alle cinghie anche nel gioco
    C=pelt.comb(SK,[onZ(BT,424,a,1.05) for a in np.linspace(0,360,96,endpoint=False)],fd,lambda P_,N:P_[:,2]<128,step=6,n=66,over=16,closed=True); L=64
    t1=lambda P_:np.where(behind(P_),tied(P_,L,np.ones(len(P_))),0); low_=lambda P_:np.any([(gap(q,P_)>-36)&(gap(q,P_)<=-21) for q in ST],0)
    T=[pelt.locks(C,L=L,W=24,every=30,lift=.19,seed=31,size=lambda s,u,P_:(lambda t:np.where((t>.64)&~low_(P_),t,0))(t1(P_)),**K),      # lunghe
       pelt.locks(C,L=L,W=25,every=17,wide=14,lift=.24,seed=77,size=lambda s,u,P_:(lambda t:np.where(t<=.64,t,0))(t1(P_)),**K),         # fitte e corte appena sopra le cinghie
       pelt.locks(C,L=L,W=24,every=15,wide=15.5,lift=.19,seed=53,size=lambda s,u,P_:(lambda t:np.where((t>.64)&low_(P_),t,0))(t1(P_)),**K)]      # una fila appena sotto
    for s_ in (1,-1):
        ln=[]
        for z in np.linspace(428,130,60): _,_,w,d=sec(BT,z); a=math.asin(min(.97,(float(hw(z))-4)/(w/2+3)))*s_; n=_u((math.sin(a)/w,-math.cos(a)/d,0)); p=onZ([(z_,a_,b_,w_+6,d_+6) for z_,a_,b_,w_,d_ in BT],z,math.degrees(a)); ln.append((p,n,_m((.85*s_,(-n[1],n[0],0)),(-.75,up),(.12,n))))
        T.append(pelt.locks(pelt.brim(ln,n=18,back=1,drop=.2),L=40,W=20,every=11,wide=15.5,lift=.15,seed=36+s_,size=lambda s,u,P_:tied(P_,30,np.ones(len(P_))),**K))
    furs("fur_boot","Pelo dei gambali",merge(*T),{"":FURM,"light":FURL},True,count=84,least=18,up=(-.04,.08,.13),tone=coat_); pelt.LONG=1.2
    hem=lambda deg:(lambda a:134-12*math.cos(a*math.pi/104) if a<52 else 134+10*min(1,(a-52)/30))(abs((deg+180)%360-180)); ring_=lambda z,k,dr:[(p,n,_m((dr[0],n),(dr[1],up))) for p,n,_ in ringZ(BT,z,k,n=96)]
    A=[pelt.locks(pelt.brim(ring_(hem,3,(.62,-1)),n=18,back=1,closed=True,drop=.25),L=46,W=20,every=11,lift=.17,seed=33,**K),pelt.locks(pelt.brim(ring_(lambda d:hem(d)-12,2,(.8,-1)),n=18,back=1,closed=True,drop=.3),L=40,W=20,every=11,lift=.15,seed=34,**K)]
    LOW.append(dict(kind="fur",line=[[list(map(float,v)) for v in q] for q in ring_(hem,3,(.5,-1))[::3]],closed=True,pair=True,L=46,roll=14,lift=.42)); furs("fur_ankle","Pelo delle caviglie",merge(*A),{"":FURM,"light":FURL},True)
    rg=(lambda q:q[60:]+q[:60])(ringZ(BT,460,11,n=110)[:-1]); c=np.array([p for p,_,_ in rg],float); n_=np.array([n for _,n,_ in rg],float); z_=np.array([0,0,1.]); ph=np.radians(np.linspace(-55,118,240)); a_,b_=15.6,22.6      # polsino: linee scritte sull'ellisse del rotolo, da dentro scavalcano la cima e scendono fuori
    ar=np.r_[0,np.cumsum(np.hypot(np.diff(a_*np.sin(ph)),np.diff(b_*np.cos(ph))))]; ph=np.interp(np.arange(0,ar[-1],5.),ar,ph); e_=len(ph)-1; G=np.array([c+n_*a_*math.sin(h)+z_*b_*math.cos(h) for h in ph]); M=np.array([pelt.unit(n_*math.sin(h)/a_+z_*math.cos(h)/b_) for h in ph]); dn=pelt.unit(n_*.10-z_)
    U=pelt.Comb(np.concatenate([G]+[(G[-1]+dn*5*k)[None] for k in range(1,22)]),np.concatenate([M]+[n_[None]]*21),np.full(len(c),e_),5.,True)
    T=pelt.locks(U,L=56,W=23,every=17,wide=15.5,lift=.17,seed=41,**K); pelt.AXES.clear(); pelt.locks(U,L=58,W=25,every=20,first=26,last=22,wide=16,seed=47,**K)      # nel gioco un giro solo, che dalla cima scavalca in fuori
    furs("fur_cuff","Polsini di pelo",T,{"":FURM,"light":FURL},True,count=44,wide=1.8,least=18,up=(-.02,.08,.12),tone=lambda P_:0*P_[:,0]+1.05)
    for q in LOW:
        if "closed" in q: q["closed"]=bool(q["closed"])                      # pelt.rows dà un bool di numpy, che json non scrive
piedi()
# ---- INSIEME: manichino, montaggio e scheda dalla coda di gen_hunter.py, con i pezzi di questo outfit
end=src[i1:]; a_=end.index("\nP=["); b_=end.index("\n",a_+1); PP=["mannequin"]+P
exec(compile((end[:a_]+"\nP=%r"%PP+end[b_:]).replace("Outfit cacciatore, base","Outfit del signore dei lupi").replace('{"title":"Try it","about":"Vedere l\'outfit girare in un bosco"}','{"title":"Try it","about":"Camminare nella bufera, di notte"}').replace('{"title":"Compare hoods","about":"Quale cappuccio sta meglio"}','{"title":"Compare ears","about":"Orecchie dritte o piegate indietro"}'),G,"exec"))
for q in os.listdir(R):                                                    # via i pezzi della base che questo outfit non usa
    if q.endswith(".part.txt") and q[:-9] not in PP: os.remove(os.path.join(R,q))
json.dump(LOW,open(os.path.join(R,"..","low.json"),"w")); json.dump({k:[list(p) for p in v] for k,v in LINES.items()},open(os.path.join(R,"..","lines.json"),"w"))
if WAIT: print("MANCANO",*sorted(set(WAIT)),"(costruirli e rilanciare)")
