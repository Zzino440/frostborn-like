# Outfit da guerriero, non comune (bulwark): cotta di maglia su una trapunta verde, ferro grezzo e cuoio nero. Sezioni della base (gen_hunter.py), aiuti dell'esploratore (gen_explorer.py).
# gen_bulwark.py <project> <body.json>; di solito lo chiama build.sh. Ribattini, fibbie e strisce si posano sui pezzi già costruiti: cambiato un pezzo si lancia due volte
import os,sys,math,json,random
import numpy as np
TOOLS=os.environ.get("TOOLS") or os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,TOOLS); __file__=GX=os.path.join(TOOLS,"gen_explorer.py"); xsrc=open(GX,encoding="utf-8").read()
for a_,b_ in (("# Outfit dell'esploratore","# ---- GIACCA"),("# ---- RICAMI appoggiati","hemr=[]"),("# ---- TESTA E MANI","# ---- CAPPELLO")): exec(compile(xsrc[xsrc.index(a_):xsrc.index(b_)],GX,"exec"))      # sezioni, borchie, fibbie, proiezioni
SCULPT=os.path.join(TOOLS,"../../art/wear_bases/hunter/bulwark/sculpt")
# ---- TINTE: ferro grezzo scuro, bordi un filo più chiari; il cuoio non è mai nero pieno, sennò dalla camera di gioco i pezzi si impastano
IRON,IRON2,RIVET,MAIL="#74777c","#84878c","#9b9ea3","#54575c"                # piastre, bordi arrotolati, ribattini, maglia
LEA,LEA2="#2d2b2b","#3b3735"                                                # cuoio nero: cintura e stivali, pezzi sopra
WOOL,QUILT,QUILT2="#4a4c50","#4c5642","#3d3e41"                             # lana antracite, trapunta verde grigia, suo orlo di lana
iron=lambda fn,t_,items,bl,det,*e,col=IRON: part(fn,t_,"Iron",7870,col,"bought",items,bl,det,*e)
# ---- capi già costruiti: accanto a project/, sennò quelli approvati in SCULPT. Se manca, il pezzo che ci si appoggia aspetta il secondo giro
def where(name):
    for p in (os.path.join(R,"..",name+".stl"),os.path.join(SCULPT,name+".stl")):
        if os.path.exists(p): return p
WAIT=[]
def ready(*names):
    m=[n for n in names if not where(n)]; WAIT.extend(m); return not m
# ---- AIUTI
sh=lambda S_,k:[(z,a,b_,w+2*k,d+2*k) for z,a,b_,w,d in S_]                   # sezioni k mm più in fuori
flip=lambda P_:P_+[(-x,z) for x,z in P_[::-1] if x]                          # mezza sagoma, dal centro in fuori -> intera
xy=lambda sh_,z=1470,th=700:"slab(%s, %s, on: xy, round: 0.5, at: [0, 0, %s])"%(sh_,f(th),f(z))      # sagoma vista dall'alto
zed=lambda z0,z1,x=460:xz(box(-x,x,z0,z1),900)                               # tutto quello che sta tra due quote
def cr(P_,n=5):                                                             # curva morbida per i punti dati
    o=[]
    for i in range(len(P_)-1):
        q=[P_[max(0,i-1)],P_[i],P_[i+1],P_[min(len(P_)-1,i+2)]]; o+=[tuple(.5*(2*b_+(c_-a)*u+(2*a-5*b_+4*c_-d)*u*u+(3*b_-a-3*c_+d)*u**3) for a,b_,c_,d in zip(*q)) for u in (k/n for k in range(n))]
    return o+[P_[-1]]
def soft(P_,r,n=3):                                                         # spigoli smussati a mano: "corner:" pesa sul tetto di passi dell'artefatto
    o=[]
    for i,p in enumerate(P_):
        a,b_=P_[i-1],P_[(i+1)%len(P_)]; q=[tuple(p[k]+(e[k]-p[k])*min(.45,r/math.dist(p,e)) for k in (0,1)) for e in (a,b_)]; o+=[tuple((1-u)**2*q[0][k]+2*u*(1-u)*p[k]+u*u*q[1][k] for k in (0,1)) for u in (j/n for j in range(n+1))]
    return o
def crease(pts,by,bl,d=3.5,ax=(0,-50),ends=(1,1),pair=False):                # piega: filo sottile e sfumatura larga; i capi affondano verso l'asse, così nasce e muore piano (ends: quale capo)
    n=len(pts)-1; o=[]
    for i,p in enumerate(pts):
        k=bl*max((1.05 if i==0 else .4 if i==1 and n>2 else 0)*ends[0],(1.05 if i==n else .4 if i==n-1 and n>2 else 0)*ends[1]); v=_u((ax[0]-p[0],ax[1]-p[1],0)); o.append((p[0]+v[0]*k,p[1]+v[1]*k,p[2]))
    return "raise(limb(%s, d: %s%s), by: %s, blend: %s)"%(f(o),f(d),", pair: true" if pair else "",f(by),f(bl))
def side_(S_,z,deg,D=260):                                                  # vista di fronte a un punto di un tronco: (punto -> (u, z)), (sagoma (u, z) -> voce), che prende solo quel lato
    _,_,w,d=sec(S_,z); a=math.radians(deg); ph=math.atan2(math.sin(a)/w,math.cos(a)/d); c_,s_=math.cos(ph),math.sin(ph)
    return (lambda p:(p[0]*c_+p[1]*s_,p[2])),(lambda sh_:"slab(%s, 300, on: xz, round: 0.5, at: %s, %s)"%(sh_,f([s_*D,-c_*D,0]),turn(0,0,math.degrees(ph))))
# ---- maglia di ferro: i buchi degli anelli, a file sfalsate, e tra loro resta una rete di fili a rombi. L'incrocio tra file e colonne va sfumato (KR): con blend 0 i buchi sono rettangoli e la rete sembra un muro di mattoni, come con le barrette in rilievo. RINGS=0 la lascia liscia: la trama si può fare anche solo col colore
KR=10
RINGS=Q("RINGS",1)
def _rays(S_,t,p):                                                          # piani per l'asse, a passo p lungo il giro della sezione, ognuno taglia due file di anelli opposte: angolo del piano, da x (y per il braccio)
    deg,_=arcs(S_,t,0); _,_,w,d=sec(S_,t); h_=sum(math.hypot(w/2*math.cos(a),d/2*math.sin(a))*math.pi/360 for a in (i*math.pi/360 for i in range(360))); n=max(3,round(h_/p)); return [[(lambda a:math.degrees(math.atan2(-d/2*math.cos(a),w/2*math.sin(a))))(math.radians(deg((i+o)*h_/n))) for i in range(n)] for o in (0,.5)]
def _front(S_,z,cy,a):                                                      # x dove il piano a gradi, per l'asse (0, cy), esce davanti alla sezione a quota z
    _,b_,w,d=sec(S_,z); c_,s_=math.cos(math.radians(a)),math.sin(math.radians(a)); A,B,C=4*c_*c_/w/w+4*s_*s_/d/d,8*(cy-b_)*s_/d/d,4*(cy-b_)**2/d/d-1; return min(((-B+k*math.sqrt(B*B-4*A*C))/2/A for k in (1,-1)),key=lambda t:t*s_)*c_
def links(S_,zr,z0,z1,only=None,flat=0,p=15,q=8.6,t=3.,w=5.,by=-3.4,bl=6.4):        # attorno a un tronco: zr = quota dove il passo è giusto, only = dove, flat = petto e schiena piatti: le colonne salgono dritte da z0, in fila con la raggiera di sotto fino a quella mezza larghezza, poi a passo p. Due trame non si dividono mai una fila: la sfumatura passa oltre "only" e i buchi si sommano
    if not RINGS: return []
    cy=sec(S_,zr)[1]; xs=lambda A_:(lambda X:X+[s_*(max(X)+i*p) for i in range(1,6) for s_ in (1,-1)])([x for x in (_front(S_,z0-4,cy,a) for a in A_) if abs(x)<=flat]); col=lambda o,A_:"slab(rect(1200, 4000), %s, on: yz, round: 0.4, at: %s)"%(f(w),f([[x,0,0] for x in xs(A_)])) if flat else grp(["slab(rect(1200, 4000), %s, on: xz, round: 0.4, turn: [0, 0, %s deg])"%(f(w),f(a)) for a in A_],", at: [0, %s, 0]"%f(cy))
    return ["raise(%s, by: %s, blend: %s)"%(grp(["slab(rect(900, 900), %s, on: xy, round: 0.4, at: %s)"%(f(t),f([[0,0,z0+(2*i+o)*q] for i in range(int((z1-z0)/q/2))])),"keep(%s, blend: %s)"%(col(o,A_),f(KR))]+(["keep(%s, blend: 0)"%only] if only else [])),f(by),f(bl)) for o,A_ in enumerate(_rays(S_,zr,p))]
def linksX(S_,xr,x0,x1,p=15,q=8.6,t=3.,w=5.,by=-3.4,bl=6.4):                 # attorno alle due braccia
    if not RINGS: return []
    cy,cz,_,_=sec(S_,xr); return ["raise(%s, by: %s, blend: %s)"%(grp(["slab(rect(400, 400), %s, on: yz, round: 0.4, at: %s)"%(f(t),f([[x0+(2*i+o)*q,cy,cz] for i in range(int((x1-x0)/q/2))])),"keep(%s, blend: %s)"%(grp(["slab(rect(1400, 400), %s, on: xy, round: 0.4, turn: [%s deg, 0, 0])"%(f(w),f(90-a)) for a in A_],", at: %s"%f([400,cy,cz])),f(KR))],", pair: true"),f(by),f(bl)) for o,A_ in enumerate(_rays([(x,a,b_,h_,w_) for x,a,b_,w_,h_ in S_],xr,p))]
def rivet(pts,r=7,pair=True):                                               # ribattino bombato: pts = [(punto, normale)], come li danno seen_from e nearest
    o=[]
    for p,n in pts:
        t_=facing(n); LOW.append(dict(kind="plate",shape=[(r*math.cos(i*math.pi/4+math.pi/8),r*math.sin(i*math.pi/4+math.pi/8)) for i in range(8)],on="xz",th=4.5,turn=list(t_),at=list(p),pair=pair,rim=True,button=True))
        o.append("group([%s, ball([0, 0, 0], d: %s)], at: %s, %s%s, blend: 0.8)"%(xz("circle(d: %s)"%f(2.3*r),2.4,(0,0,0),1.1),f([1.9*r,1.35*r,1.9*r]),f(list(p)),turn(*t_),", pair: true" if pair else ""))
    return o
# ---- TORSO: trapunta verde, cotta di maglia col grembiule davanti e dietro, collare e piastra di schiena, spallacci, quattro piastre appese alla cintura
MW=[(700,0,-52,606,386),(760,0,-51,576,368),(800,0,-50,552,356),(860,0,-50,516,340),(960,0,-41,464,318),(1040,0,-48,420,294),(1085,0,-53,390,276),(1117,0,-55,374,266),(1142,0,-55,386,276),(1168,0,-54,400,288),(1200,0,-53,400,288),(1240,0,-50,402,286),(1290,0,-45,418,286),(1360,0,-40,460,294),(1420,0,-33,454,272),(1476,0,-22,430,238),(1520,0,-24,348,202),(1556,0,-33,238,180)]      # maglia, fuori
GW=[(690,0,-52,604,376),(738,0,-51,574,358),(800,0,-50,536,340),(860,0,-50,500,324),(960,0,-41,448,302),(1040,0,-48,404,278),(1085,0,-53,372,258),(1108,0,-55,360,250)]      # trapunta, fuori
SM=[(205,-2,1453,192,196),(232,6,1459,180,182),(256,15,1468,164,162),(280,22,1477,154,145),(304,24,1481,150,134),(340,18,1480,154,126),(380,9,1478,150,118),(420,3,1480,128,114),(460,4,1479,114,118),(500,10,1475,116,120),(540,14,1472,118,118),(562,15,1471,122,120)]      # manica di maglia
MS=[limbZ(MW)+")","limb([[90, -14, 1482], [165, -6, 1450], [225, 2, 1455]], d: [[60, 172, 146], [60, 208, 204], [30, 196, 196]], pair: true, blend: 40)",limbX(SM)+", pair: true, blend: 34)","limb([[0, -36, 1566], [0, -41, 1592]], d: [[202, 180, 26], [180, 166, 12]], blend: 24)"]      # maglia liscia: ci si appoggiano le piastre
NAPE=["limb([[94, 10, 1545], [81, 4, 1565], [64, -3, 1592]], d: [[62, 62, 30], [56, 56, 30], [50, 50, 12]], pair: true, blend: 14)"]      # il colletto passa sopra il muscolo del collo: con la sola ellisse la pelle gli usciva davanti e ai lati restava aperto 3 cm (2026-12-24)
MAIL_=let("mail",MS); ZAX=("z",0,-50); under=lambda n,k=2.5:"cut(%s, blend: 0)"%grp([n+"()",R_(ALL2,-k,1)]); CM=under("mail",3)      # quello che sta sotto si toglie k mm più in dentro: i pezzi si compenetrano e il bordo che si vede resta pulito
def torso():
    rnd=random.Random(5)
    # ---- maglia: pieghe morbide e pesanti, sbuffo sopra la cintura, grembiule davanti e dietro con l'orlo ad anelli; ai fianchi si apre sulla trapunta
    F_=[crease([onZ(MW,z,deg*k) for z,k in ((h_,.94),((h_+850)/2,.97),(850,1),(740,1.01))],by,24,8,ends=(1,0)) for deg,by,h_ in ((0,4.4,1010),(11,3,930),(-12,3.4,950),(180,4.6,1020),(169,3.2,940),(192,3.4,960))]
    for s_ in (1,-1):
        for a,da,h_,by in ((14,6,1206,3.2),(33,-7,1232,3.8),(52,9,1252,4.2),(72,-8,1262,4),(92,8,1256,4.2),(112,-8,1246,4),(133,8,1236,3.8),(155,-7,1214,3.2)): e=rnd.uniform(-2,3); F_.append(crease([onZ(MW,z,s_*(a+da*u+e*u*u)) for z,u in ((1140,0),(1168,.3),((1168+h_)/2,.65),(h_,1))],by,20,3))
        for q,by in (([(1196,34),(1240,54),(1292,74),(1350,92)],4.4),([(1216,68),(1262,86),(1312,98),(1366,102)],4),([(1392,70),(1356,52),(1326,36),(1304,24)],3.4),([(1204,146),(1252,130),(1304,116),(1356,106)],4.2),([(1398,112),(1352,126),(1306,142),(1280,154)],3.6)): F_.append(crease([onZ(MW,z,s_*a) for z,a in q],by,20,3))
    slv=lambda x0,x1,a0,a1,w,by: ridge([onX(SM,x0+(x1-x0)*i/4,a0+(a1-a0)*i/4) for i in range(5)],w,by,w*.9,True)
    F_+=[slv(*q) for q in ((262,300,-60,20,22,4.4),(300,352,-24,60,22,3.4),(326,372,160,284,22,4.4),(384,420,-78,58,19,4.4),(424,446,-70,72,17,4.8),(448,470,-84,64,16,5),(476,490,-80,78,16,5),(500,484,-88,66,16,4.6),(520,508,-66,76,16,4.4),(424,404,112,232,17,4),(506,530,98,232,17,4),(540,528,-150,-40,15,3.6))]
    wob=lambda x,p,a:a*(1-abs(math.sin(math.pi*x/p)))                        # orlo a festoni: gli anelli dell'ultima fila
    ap=lambda z0,xs:[(x,z0+wob(x,15,5)+1.6*math.sin(x/31)) for x in np.arange(0,xs,2.5)]
    TOP_=[(x,1006+wob(x,15,4.5)) for x in np.arange(160,300,2.5)]+[(420,1008),(420,560)]
    AF=ap(785,176)+[(186,796),(193,812),(178,900),(158,1006)]+TOP_; AB=ap(787,170)+[(180,798),(187,814),(173,900),(156,1006)]+TOP_
    LINES.update(apron=AF,apron_back=AB)
    QS=[(488,10,1475,98,102),(520,13,1473.5,100,100),(548,15,1472,101,100),(562,16,1471,104,103),(576,17,1471,105,104),(590,17.5,1471,99,97),(606,18,1471,92,90),(640,18.5,1470.5,80,78),(690,17,1470,72,64),(722,14.5,1468,68,58)]      # manica trapuntata, dentro
    gam=[limbZ(GW)+")"]; GAM_=let("gamb",gam)
    ends="cut(%s, blend: 1)"%xz(box(557,900,1200,1800)+" + "+box(-900,-557,1200,1800),900)      # il taglio passa in mezzo a una fila di buchi: orlo a dentelli
    part("coat","Cotta di maglia","Iron",7870,MAIL,"bought",MS+NAPE+F_+links(MW,1200,778,1380.5,xz(box(-246,246,700,1390),900))+links(MW,1200,1380,1505,xz("(%s - %s)"%(box(-246,246,1370,1501),box(-107.5,107.5,1479,1700)),900),181)+links([(1470,0,-31,250,186),(1566,0,-36,202,180),(1592,0,-41,180,166)],1560,1483.2,1605,xz(box(-100.5,100.5,1479,1700)+" + "+box(-150,150,1504,1700),900))+linksX(SM,400,256,566,p=18)+[under("gamb"),"cut("+limbZ(sh(TRO,-1.5))+"), blend: 1)",NECKCUT,"cut(%s, blend: 1)"%FR(pol(flip(AF))),"cut(%s, blend: 1)"%BK(pol(flip(AB))),ends,"cut("+limbX(QS)+", pair: true), blend: 0)"],14,Q("DC",2.6),BODY,GAM_)
    # ---- trapunta: rombi imbottiti con la cucitura sottile, spacco davanti e dietro, orlo antracite
    gf=[crease([onZ(GW,z,deg*k) for z,k in ((h_,.95),((h_+820)/2,.98),(820,1),(700,1.01))],by,30,9,ends=(1,0)) for deg,by,h_ in ((26,4,900),(77,5,985),(101,5,1000),(150,4,900),(-28,4,900),(-80,5,990),(-103,5,1005),(-152,4,900))]
    qz=[727+i*32.3 for i in range(11)]; QL=let("seams",["limb(%s, d: 1.8)"%f([onZ(GW,z,i*15+s_*(z-727)*15/84,1.004) for z in qz]) for i in range(24) for s_ in (1,-1)]); quilt=["raise(seams(), by: -3.2, blend: 17)","raise(seams(), by: -3.4, blend: 4.6)"]
    SLF=flip([(1.6,896),(5,850),(17,700)]); void=["cut("+limbZ([(z,a,b_,w-26,d-26) for z,a,b_,w,d in GW if z<=960]+[(1000,0,-44,392,262)])+"), blend: 1)","cut("+limbZ(TRO)+"), blend: 1)","cut("+limbZ(LEG2[:3],4)+", pair: true), blend: 1)"]
    trim=["cut(%s, blend: 1)"%q for q in (FR(pol(SLF)),BK(pol(SLF)),zed(560,740),zed(1100,1300))]
    wool("gambeson","Trapunta",QUILT,gam+gf+quilt+void+trim,14,Q("DG",2.4),"",QL)
    wool("gambeson_hem","Orlo della trapunta",QUILT2,[grp(gam+gf+[R_(ALL2,2.8,1),"keep(%s, blend: 0)"%zed(737,756),"cut(gambf(), blend: 0)"],", blend: 14"),"cut(%s, blend: 1)"%FR(pol(SLF)),"cut(%s, blend: 1)"%BK(pol(SLF))],.4,Q("DGH",1.7),"",let("gambf",gam+gf))
    # maniche trapuntate: canali lunghi sull'avambraccio e un rotolo che spunta tra maglia e bracciale
    ch=["limb(%s, d: 3.4, pair: true)"%f([onX(QS,x,a,1.03) for x in range(584,722,12)]) for a in range(10,370,30)]
    wool("sleeves","Maniche trapuntate",QUILT,[limbX(QS)+", pair: true)","raise(%s, by: 5.5, blend: 7)"%grp(["limb(%s, d: 9, pair: true)"%f([list(p) for p,_,_ in ringX(QS,570,-1,n=20)])]),"raise(%s, by: -3, blend: 8)"%grp(ch),"raise(%s, by: -2.4, blend: 5)"%grp(["limb(%s, d: 2.6, pair: true)"%f([onX(QS,x,a,1.02) for x in (555,563,571,579,586)]) for a in range(0,360,18)]),"cut(%s, blend: 1)"%xz(box(-502,502,1200,1800),900),"cut(%s, blend: 1)"%xz(box(716,900,1200,1800)+" + "+box(-900,-716,1200,1800),900)],8,Q("DS",1.9),BODY)
torso()
# ---- FERRO DEL TORSO. Le piastre sono la maglia liscia alzata, tagliata da una sagoma, col bordo arrotolato in rilievo: ognuna è un pezzo a sé, rigido
lxs=lambda S_,k=0,h_=14:"limb(%s, d: %s"%(f([(x,a,b_) for x,a,b_,_,_ in S_]),f([(h_,w+2*k,d+2*k) for *_,w,d in S_]))      # guscio attorno al braccio
PA=[(130,-9,1449,234,254),(165,-6,1452,238,254),(200,-1,1455,232,252),(240,8,1460,218,238),(280,19,1466,192,212),(315,20,1470,180,192),(346,17,1472,182,186)]      # spallaccio, fuori
def ferro():
    # ---- collare: scollo tondo, orlo in basso a punta; sulla spalla sale sopra la piastra di schiena, larga da una spalla all'altra con una costola in mezzo
    NK=cr([(0,1487),(36,1492),(70,1509),(96,1540),(110,1585)])+[(110,1720)]; GO=cr([(0,1384),(26,1398),(62,1420),(101,1452),(134,1490)])+[(150,1516),(170,1540),(192,1556),(192,1720)]
    BN=cr([(0,1546),(50,1551),(92,1566),(110,1585)])+[(110,1720)]; BO=cr([(0,1350),(34,1375),(80,1391),(130,1398),(170,1399)])+cr([(170,1399),(178,1440),(184,1490),(192,1540)])[1:]+[(192,1720)]
    go,bo=("(%s - %s)"%(pol(flip(a)),pol(flip(b_))) for a,b_ in ((GO,NK),(BO,BN))); LINES.update(gorget=GO,gorget_neck=NK,backplate=BO,backplate_neck=BN)
    seam=lambda y0,y1:xy("rect(700, %s, center: [0, %s])"%(f(y1-y0),f((y0+y1)/2)),1500)
    bk=["mail()",R_(ALL2,6.5,1),"raise(limb([[0, 104, 1400], [0, 104, 1450], [0, 84, 1520]], d: [40, 40, 24]), by: 5, blend: 74)",R_(BK(box(-1,1,1300,1580),-12),3.4,15),R_(BK(rim_(bo,6.5),-12),3,5),"keep(%s, blend: 2)"%BK(bo,-12)]
    gg=["mail()",R_(ALL2,6.5,1),"raise(limb([[-60, -166, 1450], [0, -178, 1425], [60, -166, 1450]], d: [24, 40, 24]), by: 5, blend: 64)",R_(FR(box(-1,1,1340,1487)),1.8,16),R_(seam(-22,60),5,8),"raise(%s, by: 3, blend: 5)"%grp([FR(rim_(go,6.5),14),"group([%s, keep(%s, blend: 0)])"%(seam(7,30),xz(box(110,192,1500,1700)+" + "+box(-192,-110,1500,1700),900))]),"keep(%s, blend: 2)"%FR(go,14)]
    iron("backplate","Piastra di schiena",[grp(bk,", blend: 1"),CM],.5,Q("DBK",1),"",MAIL_)
    iron("gorget","Collare",[grp(gg,", blend: 1"),under("back",1.5),CM],.5,Q("DGO",1),"",MAIL_+let("back",[grp(bk,", blend: 1")]))
    # ---- spallacci: una calotta sola con la punta in basso davanti e dietro, orlo arrotolato e un cordone parallelo; dentro sta sopra collare e schiena, così col braccio giù non si apre
    xe=lambda y:326+26*((y-11)/98)**2; zl=lambda x:1494-(x-150)*.39; ys=[-150+i*10 for i in range(33)]; X0=150
    st=lambda k0,k1:xy(pol([(xe(y)+k0,y) for y in ys]+[(xe(y)+k1,y) for y in ys[::-1]])); lo=lambda k0,k1:xz(pol([(100,zl(100)+k0),(420,zl(420)+k0),(420,zl(420)+k1),(100,zl(100)+k1)]),900)
    sp=[lxs(PA)+")","raise(ball([236, 8, 1580], d: [90, 120, 60]), by: 4, blend: 60)","raise(%s, by: 3.2, blend: 4.6)"%grp([st(-6,8),lo(6,-8),xz(box(X0-8,X0+6.5,1300,1720),900),st(-27.5,-24)]),
        "cut("+lxs([(PA[0][0]-20,*PA[0][1:])]+PA+[(PA[-1][0]+24,*PA[-1][1:])],-6)+"), blend: 0)","cut(%s, blend: 2)"%xy(pol([(xe(y),y) for y in ys]+[(620,ys[-1]),(620,ys[0])])),"cut(%s, blend: 2)"%xz(pol([(60,zl(60)),(620,zl(620)),(620,900),(60,900)]),900),"cut(%s, blend: 2)"%xz(box(60,X0,1100,1750),900)]
    iron("pauldrons","Spallacci",[grp(sp,", pair: true, blend: 1")],.5,Q("DP",1))
    # ---- quattro piastre appese alla cintura, bombate e staccate dalla maglia
    TP=[q for q in sh(MW,11.5) if 750<q[0]<1130]; TI=[q for q in sh(MW,5) if 750<q[0]<1130]; TA=[]; pl=[]; stp=[]; SS=[(z,sec(MW,z)[0],sec(MW,z)[1],sec(MW,z)[2]+2*k,sec(MW,z)[3]+2*k) for z,k in ((1000,18.8),(1046,18.8),(1059,17),(1074,8),(1085,4),(1112,3.6))]
    for a0,a1,b0,b1,zt,zb in ((21,63,20,67,1058,836),(119,159,115,160,1066,836)):
        pr,sl=side_(TP,950,(a0+a1+b0+b1)/4); at_=lambda u,v,a0=a0,a1=a1,b0=b0,b1=b1,zt=zt,zb=zb:onZ(TP,zt+(zb-zt)*v,(a0+(a1-a0)*u)*(1-v)+(b0+(b1-b0)*u)*v)      # u di traverso, v dall'alto in basso
        o_=soft([pr(at_(u,v)) for u,v in ((0,0),(1,0),(1,1),(0,1))],12); TA.append((at_,a0<90)); LINES["tasset_front" if a0<90 else "tasset_back"]=o_
        pl.append(grp([limbZ(TP)+")","raise(limb(%s, d: [40, 60, 40]), by: 5, blend: 66)"%f([at_(.5,v) for v in (.25,.55,.8)]),R_(sl(rim_(pol(o_),5.5)),2.8,4.8),"cut("+limbZ(TI)+"), blend: 0)","keep(%s, blend: 1.8)"%sl(pol(o_))],", pair: true, blend: 1"))
        for u in (.2,.8):
            c_=pr(at_(u,.06))[0]; stp.append(sl(pol([(c_-11,1108),(c_+11,1108),(c_+11,zt-20),(c_,zt-29),(c_-11,zt-20)])))
            LOW.append(dict(kind="band",piece="tasset_straps",half=11,closed=False,pair=True,rays=[[list(_m((1,p),(60,n))),[-v for v in n],list(_u((-n[1],n[0],0)))] for z in (zt-26,zt-8,zt+8,1092) for p,n,_e in (skin(SS,z,(a0+(a1-a0)*u)),)]))
    iron("tassets","Piastre appese",pl,.5,Q("DTA",1))
    hide("tasset_straps","Cinghiette delle piastre",LEA2,[grp([limbZ(SS)+")","keep(%s, blend: 1)"%grp(stp)],", pair: true, blend: 1"),under("plat",1.5),CM],.5,Q("DTS",1.5),"",MAIL_+let("plat",pl))
    # ---- cinturone nero e fibbia quadrata
    WAIST[:]=[math.hypot(*(lambda a:(192*math.sin(a),137.5*math.cos(a)))(math.atan2(math.sin(math.radians(i*360/28))/192,math.cos(math.radians(i*360/28))/137.5))) for i in range(28)]
    BH=74; tl=math.radians(TILT); plane=lambda k,h_,dz=0,rd=3:"slab(spline(%s), %s, on: xy, round: %s, at: %s, turn: [%s deg, 0, 0])"%(f([wr(i*360/28,k) for i in range(28)]),f(h_),f(rd),f((0,-55-dz*math.sin(tl),BZ+dz*math.cos(tl))),f(TILT))
    on=lambda deg,k,dz=0:dict(at_=bp(deg,k,dz)[0],t_=(TILT,0,bp(deg,k,dz)[1])); zb=BZ-6; HO=(19.5,26.5,33.5,47.5,54.5)
    end=pol([(20,zb-28),(158,zb-28),(178,zb),(158,zb+28),(20,zb+28)])           # il capo libero, a punta, passa sotto il passante
    lowring((0,-55,BZ),BH,(TILT,0,0),24,300,False)
    hide("belt","Cinturone",LEA,[plane(7.4,BH,0,4),"raise(%s, by: 1.8, blend: 4.4)"%grp([plane(40,8,s_*(BH/2-3),.5) for s_ in (1,-1)]),R_(FR(end),2.4,4),R_(FR(box(103,115,zb-46,zb+46)),2.6,4)]+["cut(ball(%s, d: 8.5), blend: 0.6)"%f(bp(a,11.5)[0]) for a in HO]+[CM],2,1.2,"",MAIL_)
    e=[(-39,-46),(39,-46),(39,46),(-39,46)]; _low(None,kind="plate",shape=e,on="xz",th=9,turn=[TILT,0,0],at=list(bp(0,13)[0]),pair=False,rim=True,buckle=True)
    iron("buckle","Fibbia",[place_([xz("%s - rect(56, 70)"%pol(soft(e,7)),10,(0,0,0),4),xz("rect(60, 74)",5,(0,2,0),1.5),R_(xz("rect(40, 54)",60,(0,-30,0)),2,7),"limb([[-30, -4, 0], [-8, -6.5, 0], [27, -6, 0]], d: [7, 7.5, 5], blend: 0.5)"],blend=.6,**on(0,14))],.5,1,col=IRON2)
    # ---- ribattini: si posano sulle piastre costruite
    if not ready("gorget","backplate","pauldrons","tassets","tasset_straps","belt"): return
    rv=rivet(seen_from("gorget",-1,[(117,1494)],1,True)+nearest("gorget",[(129,-3,1568)],1,True),7)+rivet(seen_from("backplate",1,[(152,1417),(161,1470)],1,True),7)
    for s_ in (-1,1): rv+=rivet(seen_from("pauldrons",s_,[(169,1512),(312,1454)],1,True),7)
    for at_,front in TA: rv+=rivet(nearest("tassets",[at_(u,v) for u,v in ((.11,.40),(.89,.40),(.11,.68),(.89,.68),(.10,.94),(.90,.94))],1,True,ZAX),6.4)+rivet(nearest("tasset_straps",[_m((1,at_(u,.055)),(4,_u((at_(u,.055)[0],at_(u,.055)[1]+50,0)))) for u in (.2,.8)],.6,True,ZAX),5.2)
    rv+=rivet(nearest("belt",[bp(s_*a,10)[0] for a,s_ in ((44,-1),(62.5,1),(120,1),(120,-1))],.6,True,ZAX),6.4,False)
    iron("rivets","Ribattini del torso",rv,.4,1,col=RIVET)
ferro()
# ---- TESTA: elmo a campana d'un pezzo, costa dalla fronte alla nuca con la cresta, fascia e maschera a occhiali aperta sulla bocca, nasale; sotto, il camaglio che ricade sul collare
HE=[(1636,0,-36,243,267),(1650,0,-36,236,260),(1664,0,-36,232,256),(1680,0,-37,226,250),(1700,0,-38,222,246),(1730,0,-38.5,218,243),(1760,0,-38.5,213,239),(1785,0,-37.5,203,229),(1810,0,-35.5,185,211),(1832,0,-33,160,184),(1850,0,-30,128,149),(1863,0,-28,92,108),(1871,0,-27,50,60)]
AV=[(1664,0,-36,204,228),(1645,0,-36,212,238),(1625,0,-35,220,246),(1605,0,-33,234,254),(1588,0,-30,260,264),(1572,0,-27,294,274),(1556,0,-24,326,282),(1535,0,-22,348,290),(1484,0,-20,372,308)]
def testa():
    hi=[(1560,0,-36,234,258)]+[(z,a,b_,w-12,d-12) for z,a,b_,w,d in HE if z<=1850]+[(1859,0,-28,84,100)]
    EY=cr([(13,1722),(20,1734),(36,1739),(55,1737),(70,1729),(75,1716),(71,1702),(59,1691)])+cr([(59,1691),(50,1683),(47,1670),(50,1630)])[1:]+[(50,1560)]      # metà apertura: occhio, poi giù lungo la guancia
    OP=pol(EY+[(-x,z) for x,z in EY[::-1]]); LINES["face"]=EY; bow=lambda z0,k:[(x,z0-k*(x/113)**2) for x in range(-140,141,20)]; TB=bow(1741,9)+bow(1780,11)[::-1]
    nose=[(0,-161.5,1777),(0,-163,1748),(0,-168,1714),(0,-175,1683),(0,-179,1650)]
    shell=[limbZ(HE)+")",R_(FR(box(-140,140,1560,1752),-41),2,4.4),R_(grp([FR(pol(TB),-39),FR("offset(%s, 5) - offset(%s, -6)"%(OP,OP),-60)]),2.8,4.6),
        "raise(%s, by: 4.6, blend: 5.6)"%grp([xz(box(-10.2,10.2,1652,2000),900),"cut(%s, blend: 0)"%FR(box(-60,60,1400,1766),-38)]),"limb([[0, -72, 1868], [0, -52, 1886], [0, -27, 1895], [0, 3, 1882]], d: [[11, 14, 12], [14, 24, 26], [15, 26, 30], [12, 14, 12]], blend: 5)",
        "raise(%s, by: 3, blend: 4.6)"%zed(1600,1647.5,200),"cut("+limbZ(hi,0,16)+"), blend: 0)","cut(%s, blend: 1.6)"%FR(OP,-60),
        "group([limb(%s, d: %s, blend: 0.5), raise(%s, by: 1.8, blend: 7), cut(%s, blend: 1.6)], blend: 4)"%(f(nose),f([[25,13,12],[22,12,12],[26,11,12],[37,11,12],[48,11,12]]),xz(box(-.8,.8,1600,1800),300,(0,-200,0)),xz(pol([(-60,1600),(60,1600),(60,1668),(0,1657),(-60,1668)]),300,(0,-180,0))),
        "cut(%s, blend: 1.6)"%zed(1300,1639,300)]
    iron("helmet","Elmo",shell,.5,Q("DH",1.05))
    # camaglio: attaccato dentro l'orlo, aperto sul viso, ricade sopra il collare davanti e dietro
    wob=lambda x,p=15,a=5:a*(1-abs(math.sin(math.pi*x/p))); sc=lambda P_,z0:[(x,z+wob(x)) for x,z in cr(P_,10)]+[(270,1580),(270,z0),(0,z0)]
    FO=sc([(0,1497),(40,1495),(78,1494),(98,1506),(118,1534),(136,1561),(152,1573),(176,1578)],1300); BA=sc([(0,1531),(40,1534),(84,1545),(116,1560),(144,1571),(176,1578)],1300); OPN=flip(cr([(0,1475),(74,1478),(71,1530),(63,1590),(57,1640),(56,1690)],4)+[(0,1690)]); LINES.update(aventail_front=FO,aventail_back=BA)
    part("aventail","Camaglio","Iron",7870,MAIL,"bought",[limbZ(AV)+")"]+links(AV,1612,1476,1668,by=-3)+["cut("+limbZ([(1700,0,-36,186,210)]+[(z,a,b_,w-17,d-17) for z,a,b_,w,d in AV])+"), blend: 0)","cut(%s, blend: 1)"%zed(1657,1800,300),"cut(%s, blend: 1)"%FR(pol(flip(FO)),-30),"cut(%s, blend: 1)"%BK(pol(flip(BA)),-26),"cut(%s, blend: 1)"%FR(pol(OPN),-60)],1,Q("DAV",2))
    if not ready("helmet"): return
    hz=("z",0,-37); rv=[]
    rv+=rivet(nearest("helmet",[onZ(HE,z,a) for z,a in ((1757,34),(1757,62),(1660,64),(1700,70))],1,True,hz),4.6)+rivet(nearest("helmet",[onZ(HE,1757,90)],1.5,True,hz),7.4)+rivet(nearest("helmet",[onZ(HE,1652,a) for a in (118,148)],1,True,hz),4.6)
    rv+=rivet(seen_from("helmet",-1,[(0,1757)],1.2,True),6.6,False)
    iron("helmet_rivets","Ribattini dell'elmo",rv,.4,1,col=RIVET)
testa()
# ---- MANI: guanto chiuso a cinque dita, rinforzo di cuoio sul dorso; bracciale di ferro svasato con due cordoni in cima, costa lunga fuori e orlo al polso; sotto è aperto sul cuoio, con due cinghiette
BR=[(572,17,1471,164,162),(588,17.5,1471,152,150),(606,18,1471,141,138),(630,18.5,1471,129,125),(660,18.5,1470.5,117,112),(690,17.5,1470,108,101),(712,15.5,1468.5,105,96),(730,12,1466.5,106,95),(742,10,1465,110,99)]      # bracciale, fuori
def mani():
    LX=lambda S_,h=10:"limb(%s, d: %s, pair: true)"%(f([(x,a,b_) for x,a,b_,_,_ in S_]),f([(h,w,h_) for *_,w,h_ in S_])); front_=lambda *q:xz(" + ".join(both(p) for p in q),900)
    # guanto: polso sottile dentro il bracciale, palmo e dita sui giunti della mano (come quello del signore dei lupi)
    GW_=[(664,19,1470.5,96,90),(690,18,1470,88,81),(716,14.5,1468,82,72),(738,9.5,1465.5,79,66)]
    HN=[LX(GW_,20),"limb([[742, 8, 1463], [776, -4, 1453], [812, 1, 1451], [858, 2, 1453.5]], d: [[44, 78, 60], [44, 99, 71], [44, 110, 65], [36, 102, 51]], pair: true, blend: 12)","limb([[750, -10, 1447], [776, -29, 1443.5], [803, -47, 1436]], d: [[44, 46, 46], [46, 44, 48], [36, 34, 36]], pair: true, blend: 12)"]; TOP={}
    for n,w in (("indexFinger",22.6),("middleFinger",23),("ringFinger",22.4),("pinky",21),("thumb",26.5)):
        tb=n=="thumb"; q=[[J["B-%s0%d.L"%(n,i)][k]-(0 if tb or k!=2 else (4.4,3.8,3)[i-1]) for k in range(3)] for i in (1,2,3)]; e=[q[2][k]+(q[2][k]-q[1][k])*.88 for k in range(3)]; HN.append("limb(%s, d: %s, pair: true, blend: %s)"%(f(q+[e]),f([w+6,w+3,w+1.5,w-3] if tb else [[w+8,w+4,w+13],[w+5,w+1.2,w+9],[w+2,w-.4,w+4.5],[w-3,w-3,w-2.5]]),"10" if tb else "2.4"))
        q=[[J["B-%s0%d.L"%(n,i)][k]-(3 if k==2 and not tb else 0) for k in range(3)] for i in (1,2,3)]; e=[q[2][k]+(q[2][k]-q[1][k])*.88 for k in range(3)]; TOP[n]=(q,w); HN.append("limb(%s, d: %s, pair: true, blend: %s)"%(f(q+[e]),f([w+6,w+4,w+2.5,w-1.5]),"10" if tb else "2.6"))
    HAND=let("hand",HN,8); topx=lambda sh_:"slab(%s, 80, on: xy, round: 0.5, at: [0, 0, 1502])"%sh_; botx=lambda sh_:"slab(%s, 90, on: xy, round: 0.5, at: [0, 0, 1398])"%sh_; det=[]
    for n,(q,w) in TOP.items():                                             # pieghe sopra le giunture delle dita
        for i in (1,2):
            u=_u(_d(q[i],q[i-1])); o=(0,0,1) if n!="thumb" else (-.3,-.75,.6); o=_u(_d(o,_m((o[0]*u[0]+o[1]*u[1]+o[2]*u[2],u)))); s_=_x(u,o); ry,rz=(w+1)/2,(w+(1 if n=="thumb" else 7 if i==1 else 3.5))/2
            for a in (-3.6,3.6): det.append("raise(limb(%s, d: %s, pair: true), by: 1.1, blend: 2.6)"%(f([_m((1,q[i]),(a*(1-.3*abs(t_)),u),(math.cos(t_)*(rz-1),o),(math.sin(t_)*(ry-1),s_)) for t_ in (-1.2,-.6,0,.6,1.2)]),f([2.5,4.4,5.2,4.4,2.5])))
    det+=[ridge([(x0,-30,1452),(x0-3,-14,1480),(x0+2,8,1494),(x0-1,28,1488),(x0+3,42,1466)],9,2,7,True) for x0 in (752,763)]+[ridge([(x0,-26,1440),(x0+3,-6,1427),(x0,16,1424),(x0+2,36,1436)],9,2,7,True) for x0 in (751,762)]
    hide("gloves","Guanti",LEA,HN+det+["cut(%s, blend: 0)"%xz(box(-664,664,1300,1660),900),"cut("+limbX([(540,17,1471,109,111)]+[(x,a,c_,w+3,h+3) for x,a,c_,w,h in SLEEVE if x>=580])+", pair: true))"],8,1.6,BODY)
    # rinforzi: dorso di cuoio spesso a tre lame che si coprono, una toppa sul palmo
    ov2=lambda q:"spline(%s) + spline(%s)"%(f(q),f([(-x,y) for x,y in q[::-1]])); PM=[(764,30),(757,12),(760,-10),(776,-22),(798,-23),(818,-28),(840,-38),(850,-32),(853,6),(849,42),(832,47),(804,46),(780,41)]; ps=ov2(PM)
    DO=soft([(752,-21),(779,-33),(804,-37),(828,-38),(835,-24),(838,0),(835,24),(828,41),(804,40),(779,36),(752,28)],7,2); ds=both(DO); stp=lambda x0,x1:topx(" + ".join(box(a,b_,-90,90) for a,b_ in ((x0,x1),(-x1,-x0))))
    hide("glove_pads","Rinforzi dei guanti",LEA2,[grp(HN+[R_(ALL2,2.2,1),R_(stp(700,808),1.4,1.4),R_(stp(700,780),1.4,1.4),R_(topx("(%s) - offset((%s), -4.5)"%(ds,ds)),1.2,1.2),R_(botx(ring("(%s)"%ps,4)),1.1,.9),"keep(%s, blend: 1)"%grp([topx(ds),botx(ps)])],", blend: 8"),"cut(hand(), blend: 0)"],.5,1.3,"",HAND)
    # bracciale
    xe=lambda z:576+(1552-z)*.075; yz=lambda x0,x1:xz(box(x0,x1,1200,1800)+" + "+box(-x1,-x0,1200,1800),900); tilt=lambda k0,k1:front_([(xe(1300)+k0,1300),(xe(1300)+k1,1300),(xe(1640)+k1,1640),(xe(1640)+k0,1640)])
    ends=["cut(%s, blend: 1.6)"%front_([(440,1640),(440,1300),(xe(1300),1300),(xe(1640),1640)]),"cut(%s, blend: 1.6)"%yz(740,860)]; GAP=lambda w_:"slab(%s, 160, on: xy, round: 0.5, at: [0, 0, 1380])"%" + ".join("rect(400, %s, center: [%d, 17])"%(f(w_),s_*660) for s_ in (1,-1))
    LIN=[(x,a,b_,w-11,h_-11) for x,a,b_,w,h_ in BR]; cone=[LX(BR)]; INN=let("lin",[LX(LIN)],2)
    keel="raise(limb(%s, d: [3, 10, 12, 11, 9, 3], pair: true), by: 3.6, blend: 13)"%f([onX(BR,x,90,.99) for x in (622,640,664,690,712,730)])
    iron("bracers","Bracciali",cone+[keel,"raise(%s, by: 3, blend: 4.8)"%grp([tilt(-6,8),yz(735.5,752)]),R_(tilt(22,28),2.6,4.4),R_(front_([(600,1481),(760,1477),(760,1700),(600,1700)]),2.2,4.4)]+["raise(%s, by: 2.4, blend: 4)"%("group([%s, cut(%s)])"%(GAP(36),GAP(20))),"cut(lin(), blend: 0)","cut(%s, blend: 1.6)"%GAP(26)]+ends,1,Q("DBR",1),"",INN)
    # fodera di cuoio e cinghiette con la fibbietta, sotto
    SB=(640,696); bx=lambda x,w_:"slab(%s, 200, on: xy, round: 0.5, at: [0, 0, 1370])"%" + ".join("rect(%s, 76, center: [%s, 17])"%(f(2*w_),f(s_*x)) for s_ in (1,-1))
    inner="cut("+limbX([(556,17,1471,142,140)]+[(x,a,b_,w-9,h_-9) for x,a,b_,w,h_ in LIN]+[(756,9,1465,92,81)])+", pair: true), blend: 0)"
    hide("bracer_leather","Fodera e cinghiette dei bracciali",LEA2,[LX(LIN),inner,"cut(%s, blend: 1)"%front_([(440,1640),(440,1300),(xe(1300)+3,1300),(xe(1640)+3,1640)]),"cut(%s, blend: 1)"%yz(737,860),grp([LX(BR),R_(ALL2,4.4,1),"keep(%s, blend: 1)"%grp([bx(x,7.5) for x in SB]),"cut(cone(), blend: 0)"],", blend: 1")],.5,Q("DBL",1.4),"",let("cone",cone,2))
    fr=lambda w_,h_,b_,th,q: frame(w_,h_,b_,th,q["at_"],q["t_"],True)[0][:-1]+", pair: true)"
    fb=[fr(20,24,4,4.6,putX(BR,x,-90,4.6,90)) for x in SB]
    if not ready("bracers"): return
    ax=("x",17,1470); rv=rivet(nearest("bracers",[onX(BR,x,d_) for x,d_ in ((602,40),(602,140),(602,-34),(602,214),(628,14),(628,166),(724,14),(724,166))],1,True,ax),5)
    if ready("bracer_leather"): rv+=rivet(nearest("bracer_leather",[onX(BR,x,d_,1.05) for x in SB for d_ in (-62,-118)],.6,True,ax),4)
    iron("bracer_rivets","Ribattini e fibbie dei bracciali",rv+fb,.4,.9,col=RIVET)
mani()
# ---- GAMBE: braghe di lana antracite che sbuffano sopra il ginocchio e sopra lo stivale, fascia in vita, ginocchiere a coppa di ferro su una flangia, con la cinghia dietro
LG=[(965,86,-38,150,196),(900,98,-44,200,212),(800,113,-53,208,210),(740,121.5,-52,200,212),(700,127,-51,192,212),(650,133.5,-46.5,184,200),(600,140,-41,176,188),(562,147,-35,178,190),(534,154,-27,184,196),(511,160.5,-17.5,182,194),(492,165,-9,166,182),(476,167.5,0,149,165)]+[q for q in LEG if q[0]<=470]
def gambe():
    PV=PEL+[(868,0,-44,300,184),(838,0,-46,190,130)]                        # il cavallo scende morbido tra le gambe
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
    fold=lambda pts,w,by:crease(pts,by*1.15,w*.72,w*.3,sec(LG,min(960,max(480,pts[len(pts)//2][2])))[:2],(1,1),True)      # nasce e muore piano
    sk_=lambda pts,w,by,sg=-1:fold([face(x,z,sg) for x,z in pts],w,by)
    lf=lambda z0,z1,a0,a1,w=20,by=6,n=4,arc=0:fold([P3(z0+(z1-z0)*i/n-arc*math.sin(math.pi*i/n),a0+(a1-a0)*i/n) for i in range(n+1)],w,by)
    F_=[sk_(*q) for q in (([(6,866),(30,922),(46,960),(58,1000)],18,4.5),([(8,850),(40,886),(74,918),(106,946)],20,4.5),([(10,834),(54,858),(104,880),(150,892),(184,898)],22,4.5),([(20,814),(58,816),(100,826),(136,838)],20,4.5),      # raggiera dal cavallo, davanti e dietro
        ([(8,862),(44,910),(80,952),(110,994)],20,4.5,1),([(10,842),(52,868),(98,892),(136,906)],22,4.5,1),([(24,814),(72,800),(120,804),(160,818)],22,4.5,1),([(28,780),(72,764),(112,764),(146,772)],19,4.5,1))]
    F_+=[lf(*q) for q in ((1002,846,44,22,26,4.5),(900,764,-40,-6,26,4),(836,716,52,18,26,5),(1000,800,146,158,26,4.5),(870,744,-150,-176,25,4.5),(830,700,-118,-92,24,5),(760,664,12,-24,24,5),(752,670,120,96,24,5),(744,660,206,184,24,5),   # tese lungo la coscia, piene
        (676,650,-62,34,22,6.5,5,-6),(668,640,64,166,22,7,5,-5),(664,640,186,280,22,7,5,-4),                                                                                                       # sbuffo sopra la ginocchiera
        (640,606,104,186,20,7,5),(630,596,-94,-178,18,7,5),(606,580,214,112,18,7.5,5),(590,566,98,196,17,7,5),(572,556,-88,-186,17,7,5),                                                         # ventaglio dietro il ginocchio
        (532,520,-150,-40,19,7.5,5,6),(530,536,40,170,19,7.5,5,7),(508,500,-70,70,17,6.5,5,5),(508,514,90,214,18,7,5,6),(496,494,150,290,14,5,5,3))]                                          # stoffa che si ammucchia sopra lo stivale
    for i in range(11):                                                      # arricciatura fine dove entra nello stivale
        a=i*360/11+17; F_.append("raise(limb(%s, d: [3, 10, 11, 8], pair: true), by: 3.4, blend: 9)"%f([onZ(LG,z,a+k,1.01) for z,k in ((520,-4),(504,0),(490,2),(474,3))]))
    KST=((150,-34,552),21,(9,3))                                             # cinghia della ginocchiera: centro, altezza, inclinazione
    TR=[limbZ(PV)+")",limbZ(LG)+", pair: true, blend: 20)"]+F_+["raise(limb(%s, d: 5), by: -1.6, blend: 2)"%f([face(0,z) for z in (1006,960,910,868,840)]),"raise(%s, by: -7, blend: 13)"%(ringat(*KST)[:-1]+", pair: true)")]; TRL=let("tro",TR[:2],12)
    wool("trousers","Braghe",WOOL,TR+["cut(%s)"%zed(1102,1300,450),"cut(%s)"%zed(-60,91,450)],12,Q("DT",2.8),BODY)
    WB=[(z,*sec(PEL,z)[:2],sec(PEL,z)[2]+k,sec(PEL,z)[3]+k) for z,k in ((1012,9.4),(1026,9.4),(1064,9),(1092,9),(1104,9.4))]
    wool("waist","Fascia in vita",WOOL,[limbZ(WB,0,12)+")",R_(xz(" + ".join(box(-300,300,z,z+4) for z in (1018,1026,1092,1099)),900),1.3,1.2),"cut(%s), blend: 0)"%limbZ(PEL)],1.2,Q("DW",1.6))
    # ginocchiere: coppa piena, costa bassa in mezzo, flangia con l'orlo arrotolato
    KC=(160,-96,552); kt=lambda q:"group([%s], at: %s, turn: [14 deg, 0, 0]"%(q,f(KC)); kr=lambda k:kt("ball([0, -72, 0], d: %s)"%f([320,204+2*k,172+2*k])); LK=[q for q in LG if 440<q[0]<=800]      # la coppa pende in avanti come la coscia; di fianco il bordo gira a mezzaluna
    KB=[limbZ(LK)+", blend: 20)",R_(ALL2,4.6,1),kt("ball([0, 0, 0], d: [146, 134, 170])")+", blend: 4)","raise(%s, by: 2.6, blend: 4.8)"%grp([ALL2,"cut(%s, blend: 0)"%(kr(-3.5)+")")])]
    iron("knees","Ginocchiere",[grp(KB+["keep(%s), blend: 2)"%kr(0)],", pair: true, blend: 1"),under("tro")],.5,Q("DK",1),"",TRL)
    hide("knee_straps","Cinghie delle ginocchiere",LEA2,[grp([limbZ(LK)+", blend: 20)",R_(ALL2,5.6,1),"keep(%s, blend: 1)"%ringat(*KST),"cut(%s), blend: 0)"%kr(-4)],", pair: true, blend: 1"),under("tro",3)],.5,Q("DKS",1.4),"",TRL)
    zst=lambda q,deg:(lambda n,p:q[0][2]-(n[0]*(p[0]-q[0][0])+n[1]*(p[1]-q[0][1]))/n[2])(rot((0,0,1),(*q[2],0)),onZ(LK,q[0][2],deg)); q=KST
    LOW.append(dict(kind="band",piece="knee_straps",half=q[1]/2,closed=False,pair=True,rays=[(lambda p:[[p[0]+n[0]*60,p[1]+n[1]*60,p[2]],[-v for v in n],[0,0,1]])(onZ(LK,zst(q,d_),d_)) for d_ in range(58,303,20) for n in [_u((math.sin(math.radians(d_))/sec(LK,q[0][2])[2],-math.cos(math.radians(d_))/sec(LK,q[0][2])[3],0))]]))
    if not ready("knees","knee_straps"): return
    k_=nearest("knee_straps",[onZ(LK,zst(q,d_),d_,1.03) for d_ in (150,)],1.4,True)[0]; fb=frame(23,31,4.6,5,k_[0],facing(k_[1]),True)[0][:-1]+", pair: true)"
    rv=rivet(nearest("knees",[(KC[0]+s_*88,KC[1]-10,KC[2]-6) for s_ in (-1,1)],.8,True,("z",KC[0],KC[1]+10)),6.4)
    iron("knee_rivets","Ribattini e fibbie delle ginocchiere",rv+[fb],.4,1,col=RIVET)
gambe()
# ---- PIEDI: stivale di cuoio nero con la punta e il collo a lame, pieghe dietro; schiniere di ferro: bordo alto che gira attorno, piastra davanti con la costa, orlo ad arco sul collo del piede e fascia alla caviglia
def piedi():
    BT=[(468,168,1.4,179,195),(440,169,7.6,174,192),(428,169.3,10,163,181),(400,170,14.5,158,177),(350,170,16.5,151,165),(300,171.5,15,137,148),(250,173,13.5,121,132),(205,173,15.5,109,121),(160,173,19,99,115),(120,171,21,99,122),(80,168,25,99,130),(54,168,27,99,130)]
    GV=[(474,168,1,184,201),(462,168.5,4,182,199),(440,169,8,178,196),(400,170,13.5,173,191),(350,170,15.5,165,180),(300,171.5,13.5,150,163),(250,173,12,134,147),(205,173,13.5,121,135),(165,173,15,115,133),(140,172.5,13,119,143),(112,172,10,130,162)]      # schiniere, fuori
    FS=[((167,44,32),(95,94,118)),((167,-24,33),(97,92,122)),((169.5,-88,26),(105,92,99)),((170,-140,20),(106,80,78)),((167,-176,15),(84,62,58))]
    FOOT="limb(%s, d: %s, blend: 24)"%(f([a for a,_ in FS]),f([b_ for _,b_ in FS])); FN=[tuple(tuple(p_+(q-p_)*k/12 for p_,q in zip(u,v)) for u,v in zip(a,b_)) for a,b_ in zip(FS,FS[1:]) for k in range(13)]
    yzs=lambda sh_,x,th,r=.5:"slab(%s, %s, on: yz, round: %s, at: [%s, 0, 0])"%(sh_,f(th),f(r),f(x)); PR=", pair: true, blend: 12"
    def foot(o,v):                                                          # dove il raggio da o verso v esce dalla scarpa
        lo_,hi=0,260
        for _ in range(22):
            m=(lo_+hi)/2; p_=[a+b_*m for a,b_ in zip(o,v)]; lo_,hi=(m,hi) if min(sum((2*(a-c_)/d)**2 for a,c_,d in zip(p_,q,e)) for q,e in FN)<1 else (lo_,m)
        return [a+b_*lo_ for a,b_ in zip(o,v)]
    sole=lambda k,z=6,n=26:[(p_[0]+k*math.sin(a),p_[1]-k*math.cos(a)) for a in (i*2*math.pi/n for i in range(n)) for p_ in [foot((168,-60,z),(math.sin(a),-math.cos(a),0))]]      # giro della scarpa in basso, k mm più largo
    # punta e collo del piede: tre lame che si coprono, la punta sopra tutte; contrafforte dietro
    lam=lambda y0,b_:cr([(90,y0+b_),(122,y0+b_*.35),(148,y0+b_*.05),(170,y0),(192,y0+b_*.05),(218,y0+b_*.35),(250,y0+b_)],3); LM=[lam(-104,-10),lam(-66,-8)]; COL_=cr([(-8,-20),(-14,20),(-28,60),(-50,94),(-84,124)],3); CON=cr([(8,-20),(14,12),(26,42),(42,62),(66,74),(130,78)],4)
    BS1=[limbZ(BT)+")",FOOT]+[R_("slab(%s, 300, on: xy, round: 0.5)"%pol(L_+[(250,-280),(90,-280)]),by,4.6) for L_,by in zip(LM,(3.2,3))]+[R_(yzs(pol(COL_+[(-280,124),(-280,-20)]),168,220),2.8,4.6),R_(yzs(pol(CON+[(130,-20)]),168,220),2.4,5)]+\
        [ridge([onZ(BT,z+(a-180)*k,a) for a in (88,112,138,165,192,220,246,272)],w,by,w*.55) for z,w,by,k in ((424,13,4.2,.03),(406,12,4.4,-.05),(388,13,4.2,.05),(369,12,3.8,-.04),(348,12,3,.04),(180,13,3.4,-.05),(162,12,3,.05))]+\
        ["cut(slab(rect(900, 900), 200, on: xy, round: 0.5, at: [0, 0, -100]), blend: 1)","cut(%s, blend: 1.5)"%zed(466,640,450)]
    BOOT=let("boot",[grp(BS1,PR)]); VOID=["cut("+limbZ([(520,168,-4,156,172)]+[(z,x,y,w+3,d+3) for z,x,y,w,d in LEG if 98<=z<=470])+", pair: true), blend: 0)"]
    hide("boots","Stivali",LEA,[grp(BS1,PR)]+VOID,1,Q("DB",1.5),BODY)
    # schiniere
    cx=171.5; zb=lambda u:149-26*(abs(u)/66)**1.6; us=[-92+i*8 for i in range(24)]; band_=lambda k0,k1:xz(pol([(cx+u,zb(u)+k0) for u in us]+[(cx+u,zb(u)+k1) for u in us[::-1]]),440,(0,-180,0)); Y1=26
    gv=[limbZ(GV)+")","raise(%s, by: 4, blend: 26)"%xz(box(cx-1,cx+1,80,436),300,(0,-150,0)),"raise(%s, by: 2.8, blend: 4.8)"%grp([band_(-8,6),"slab(rect(300, 17, center: [170, %s]), 700, on: xy, round: 0.5, at: [0, 0, 250])"%f(Y1+2.5)]),
        "cut(%s, blend: 1.8)"%"slab(rect(300, 300, center: [170, %s]), 700, on: xy, round: 0.5, at: [0, 0, 250])"%f(Y1+150),"cut(%s, blend: 3.4)"%xz(pol([(cx+u,zb(u)) for u in us]+[(cx+92,-40),(cx-92,-40)]),440,(0,-180,0)),"cut(%s, blend: 0)"%zed(445,700,450)]
    cuff=[limbZ(GV)+")",R_(ALL2,3.4,1),"raise(%s, by: 2.8, blend: 4.6)"%grp([zed(424,436.5,450),zed(465.5,490,450)]),"keep(%s, blend: 1.6)"%zed(431,470,450),"cut(%s), blend: 0)"%limbZ([(454,168.4,5,176,192),(474,168,1,187,204)])]
    ank=grp([limbZ(BT)+")",R_(ALL2,5,1),"keep(%s, blend: 1.4)"%ringat((171.5,26,134.5),13,(8,0)),"cut(slab(rect(300, 300, center: [170, %s]), 400, on: xy, round: 0.5, at: [0, 0, 150]), blend: 1)"%f(Y1-164)],", blend: 1")      # fascia aderente allo stivale, da un angolo all'altro della piastra
    iron("greaves","Schinieri",[grp([grp(gv,", blend: 1"),grp(cuff,", blend: 1"),ank],", pair: true, blend: 1"),under("boot"),"cut("+limbZ([(520,168,-4,166,182)]+[(z,x,y,w+5,d+5) for z,x,y,w,d in LEG if 98<=z<=470])+", pair: true), blend: 0)"],.5,Q("DGV",1.1),"",BOOT)
    # suola spessa col solco del guardolo e il tacco
    s1,s2=sole(10),sole(11.5); HY=12
    hide("soles","Suole e tacchi","#232122",[grp(["slab(spline(%s), 15, on: xy, round: 4.5, at: [0, 0, -5])"%f(s1),R_("slab(rect(900, 900), 1.6, on: xy, round: 0.4, at: [0, 0, -2.4])",-1.6,2.2),"cut(slab(rect(300, 74, center: [168, %s]), 18, on: xy, round: 4, at: [0, 0, -17]), blend: 1)"%f(HY-37),
        "group([slab(spline(%s), 18, on: xy, round: 2.5, at: [0, 0, -4.5]), keep(slab(rect(300, 200, center: [168, %s]), 90, on: xy, round: 1.5), blend: 0)], blend: 0.8)"%(f(s2),f(HY+100)),"cut(slab(rect(900, 900), 200, on: xy, round: 0.5, at: [0, 0, -113]), blend: 0)"],", pair: true"),under("boot")],.8,Q("DSO",1.1),"",BOOT)
    if not ready("greaves"): return
    G1=[(z,a,b_,w+7,d+7) for z,a,b_,w,d in GV]; rv=rivet(nearest("greaves",[onZ(G1,451,a) for a in (62,118,242,298)],.8,True),5.4)+rivet(nearest("greaves",[onZ(GV,z,a) for z in (398,214) for a in (80,280)],.8,True),4.8)
    iron("greave_rivets","Ribattini degli schinieri",rv,.4,1,col=RIVET)
piedi()
# ---- montaggio: come nella base, coi pezzi di questo outfit
end=src[i1:]; a_=end.index("\nP=["); b_=end.index("\n",a_+1); PP=["mannequin"]+P
exec(compile((end[:a_]+"\nP=%r"%PP+end[b_:]).replace("Outfit cacciatore, base","Outfit da guerriero, ferro e maglia").replace("Compare hoods","Compare helmets").replace("Quale cappuccio sta meglio","Quale elmo sta meglio"),G,"exec"))
for q in os.listdir(R):
    if q.endswith(".part.txt") and q[:-9] not in PP: os.remove(os.path.join(R,q))
json.dump(LOW,open(os.path.join(R,"..","low.json"),"w")); json.dump({k:[list(map(float,p)) for p in v] for k,v in LINES.items()},open(os.path.join(R,"..","lines.json"),"w"))
if WAIT: print("MANCANO",*sorted(set(WAIT)),"(costruirli e rilanciare)")
