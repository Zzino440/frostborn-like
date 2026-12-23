# Outfit cacciatore di pelle: stessa ossatura della base (sezioni di gen_hunter.py), capi ritagliati di nuovo.
# gen_hunter_leather.py <project> <body.json>; di solito lo chiama build.sh
import os,sys,math,re
from pieces import *
G=os.path.join(os.path.dirname(os.path.abspath(__file__)),"gen_hunter.py")
src=open(G,encoding="utf-8").read(); i0,i1=src.index("\n# ---- ACCESSORI"),src.index('\nopen(os.path.join(R,"mannequin.part.txt")')
exec(compile(src[:i0],G,"exec")); base=dict(c=list(c),s=list(s),t=list(t),b=list(b),g=list(g))      # capi base: liste e aiuti
exec(compile(src[i0:i1],G,"exec")); c,s,t,b,g=(base[k] for k in "cstbg")                            # accessori della base: aiuti (bp, STRAP, side)
Q=lambda k,v: float(os.environ.get(k,v))                                  # dettaglio dei singoli capi
ALL2="slab(rect(2200, 2200, center: [0, 900]), 900, on: xz, round: 0.5)"
SPLIT=-48                                                                 # y dove il davanti incontra il dietro
FR=lambda sh,r=.5:xz(sh,400,(0,SPLIT-198,0),r)                              # sagoma vista da davanti / da dietro, tagliata sul corpo
BK=lambda sh,r=.5:xz(sh,400,(0,SPLIT+198,0),r)
FBOTH=lambda sh:grp([FR(sh),BK(sh)])
_part=part
def part(fn,*a,**k):                                                       # ogni voce scritta prima di un pezzo è sua
    for q in LOW: q.setdefault("piece",fn)
    _part(fn,*a,**k)
NECKCUT="cut(limb([[0, -44, 1586], [0, -48, 1660]], d: [[150, 138, 30], [172, 156, 30]]), blend: 0)"

# ---- TORSO: stesse sezioni della casacca fino in vita, poi corto e poco svasato
TOR=[(868,0,-45,452,290),(905,0,-43,444,290),(960,0,-40,426,284),(1040,0,-49,394,272)]+[q for q in COAT if q[0]>=1120]
T2=limbZ(TOR)+")"; SH=[T2,c[1],c[2]]
HALF=[(214,1,1455,206,216),(236,8,1462,184,194),(262,19,1475,162,160),(290,26,1482,156,141),(320,22,1482,157,137),(346,16,1481,157,130)]   # mezza manica
HLIMB="limb(%s, d: %s, pair: true, blend: 12)"%(f([(x,cy,cz) for x,cy,cz,_,_ in HALF]),f([(18,w,h) for *_,w,h in HALF]))
CLOTH=let("cloth",SH+[HLIMB]); SHIRT=let("shirt",SH)

# ---- CORPETTO: cuoio spesso, davanti incrociato (il sinistro sopra), pettorale e spalle a due falde, falde corte sotto la cintura
VK=7
V=[(0,1372),(30,1455),(58,1540),(60,1650)]
ARM=[(262,1650),(262,1440),(214,1424),(206,1392),(202,1356),(200,1330),(203,1312),(212,1301),(262,1297),(262,1100)]
BODY_=V+ARM; FRONT=BODY_+[(-x,z) for x,z in BODY_[::-1]][:-1]
BACK=ARM+[(-x,z) for x,z in ARM[::-1]]
WRAP=[(60,1650),(58,1540),(30,1455),(0,1372),(-40,1290),(-74,1200),(-92,1117),(-96,1085)]            # bordo del davanti sinistro, dalla spalla al fianco destro
PLATE=[(60,1650),(58,1540),(30,1455),(0,1372),(-40,1290),(-60,1238),(-30,1222),(40,1222),(110,1236),(160,1262),(184,1296),(180,1340),(182,1400),(190,1440),(190,1650)]
UP=[(130,1700),(130,1500),(134,1440),(148,1414),(214,1412),(238,1436),(242,1470),(242,1700)]                     # spalla: falda alta e falda bassa
LO=[(200,1700),(204,1440),(222,1402),(256,1406),(276,1436),(280,1700)]
F1=[(-14,1130),(-26,944),(18,902),(94,908),(126,940),(114,1130)]; F2=[(-114,1130),(-126,940),(-94,908),(-34,912),(6,946),(6,1130)]   # falde davanti, la sinistra sopra
B1=[(-14,1130),(-22,936),(20,898),(92,904),(122,940),(108,1130)]; B2=mir(B1)
FL="limb([[150, -6, 1456], [200, -1, 1455], [240, 2, 1454], [280, 3, 1453]], d: [[20, 214, 222], [20, 226, 234], [20, 231, 239], [14, 228, 236]], pair: true, blend: 6)"
folds=[i.replace("by: 3.2","by: 3").replace("by: 3.6","by: 3.4") for i in c if "38.4" in i or "35.2" in i]
upper=SH+[FL]+folds+["raise(%s, by: %s, blend: 1)"%(ALL,f(VK)),
  R_(FR(pol(PLATE,4)),4.5),R_(FR(ring(pol(PLATE,4),10)+" - "+strip(WRAP,-20,46)),2),
  R_(FR(strip(WRAP,0,46)),3.2),R_(FR(strip(WRAP,0,9)+" + "+strip(WRAP,37,46)),1.9),                      # banda larga del davanti, dalla spalla sinistra al fianco destro
  R_(FBOTH(both(LO,8)),4),R_(FBOTH(ring(pol(LO,8),9)+" + "+ring(pol(mir(LO),8),9)),1.8),
  R_(FBOTH(both(UP,8)),8),R_(FBOTH(ring(pol(UP,8),9)+" + "+ring(pol(mir(UP),8),9)),1.8),
  R_(grp([FR(rim_(pol(FRONT),10)+" - "+strip(WRAP,-30,40)+" - "+pol(PLATE)+" - "+box(-300,300,1085,1140)),BK(rim_(pol(BACK),10)+" - "+box(-300,300,1085,1140))]),2.2)]
IN=["cut("+limbX([(208,1,1454,214,222),(240,2,1454,216,224),(300,3,1453,214,222)])+", pair: true), blend: 0)"]
def tail(P,by,S_=FR,corner=10): return grp([T2,R_(ALL,4,1),R_(xz(box(-400,400,700,1084),900),by-4,7),R_(S_(rim_(pol(P,corner),9)+" - "+box(-300,300,1086,1200)),2.2),"keep(%s, blend: 0)"%S_(pol(P,corner))],", blend: 0")   # stretta sotto la cintura, poi staccata
vest=[grp(upper+["keep(%s, blend: 0)"%grp([S_(pol(P_,2)+" + "+" + ".join(inn(pol(q,8),3.2) for q in(UP,mir(UP),LO,mir(LO)))) for S_,P_ in((FR,FRONT),(BK,BACK))])],", blend: 10"),"cut(shirt(), blend: 0)"]+IN+[NECKCUT]
tails=[tail(F2,11),tail(F1,15.5),tail(B2,11,BK),tail(B1,15.5,BK),"cut(shirt(), blend: 0)"]
part("vest","Corpetto","Leather",950,"#76594a","cut then sew",vest,0.5,Q("DV",2.4),"",SHIRT)
part("tails","Falde","Leather",950,"#76594a","cut then sew",tails,0.5,Q("DV",2.4),"",SHIRT)
TORSO=let("vest",SH+[R_(ALL,VK,1)])                                          # corpetto senza rilievi, per quello che sta in vita e al collo
VEST=let("vest",SH+[R_(ALL,VK,1),R_(FR(pol(PLATE,4)),4.5),R_(FR(strip(WRAP,0,46)),4),R_(FBOTH(both(UP,8)),8)])       # corpetto pieno: quello che sta sotto cintura, tracolla e cappuccio

# ---- MAGLIA: stoffa scura sotto il corpetto; sopra, scaglie di ferro solo dove si vedono (scollo, mezze maniche, fianchi)
YAW=3.5                                                                    # ogni scaglia monta un filo sulla vicina
hip,hipW,hipL,E=[],44,52,{}
HEM=lambda deg:936-62*math.sin(math.radians(deg))**2                        # orlo: più basso sul lato
for r in range(8):
    z=1080-30*r; to,fro=arcs(TOR,z)
    for i in range(-9,10):
        u0=(i+(.5 if r%2 else 0))*hipW; a=to(u0)
        if not 29<=a<=151 or z-hipL/2<HEM(a)-9: continue
        hip.append((z,a))
        for deg in range(12,169):
            q=low(fro(deg)-u0,hipW*1.12,hipL)
            if q is not None: E[deg]=min(E.get(deg,9999),z+q)
def hemcut(up):                                                            # tutto quello che sta sotto l'orlo a punte, più up
    p=[(sec(TOR,E[d])[1]-sec(TOR,E[d])[3]/2*math.cos(math.radians(d)),E[d]+up) for d in sorted(E)]
    return "cut(slab(%s, 900, on: yz, round: 0.5), blend: 0)"%pol([(-400,975)]+[(p[0][0]-6,975)]+p+[(p[-1][0]+6,975),(300,975),(300,600),(-400,600)])
NW=lambda x,z:math.degrees(math.asin(max(-1,min(1,2*x/sec(COAT,z)[2]))))
neck=[(1500-26*r,NW((i+(.5 if r%2 else 0))*36,1500-26*r)) for r in range(4) for i in range(-3,4) if abs((i+(.5 if r%2 else 0))*36)<18+(1500-26*r-1372)*.42+16]
arm=[]
for r in range(4):
    x=238+27*r; cy,cz,w,h_=sec(HALF,x); n=12
    for i in range(n):
        deg=360/n*(i+(.5 if r%2 else 0))+4
        if r<2 and 232<deg<308: continue                                   # sotto l'ascella niente scaglie: il braccio si abbassa
        a=math.radians(deg); py,pz=cy-w/2*math.cos(a),cz+h_/2*math.sin(a); ny,nz=-math.cos(a)/w,math.sin(a)/h_; l=math.hypot(ny,nz); ny,nz=ny/l,nz/l
        W=math.pi*(w+h_)/2/n*1.2; slope=math.degrees(math.atan2((sec(HALF,x-10)[2]-sec(HALF,x+10)[2])/2,20))
        LOW.append(dict(piece="scale_sleeves",kind="plate",shape=scale(W,45,"x",SCALE_LOW,True),on="xy",th=3.4,turn=[YAW,slope-9,0],at=[0,0,0],group=[[math.degrees(math.atan2(-ny,nz)),0,0],[x+10,py+ny*3.6,pz+nz*3.6]],pair=True))
        arm.append("group([slab(%s, 3.4, on: xy, round: 1.1, turn: [%s deg, %s deg, 0])], at: %s, turn: [%s deg, 0, 0], pair: true, blend: 0.8)"%(scale(W,45,"x"),f(YAW),f(slope-9),f((x+10,py+ny*3.6,pz+nz*3.6)),f(math.degrees(math.atan2(-ny,nz)))))
INS=["cut("+limbZ([(700,0,-45,428,264),(868,0,-45,428,264),(905,0,-43,420,264),(945,0,-42,384,236),(985,0,-42,330,200),(1010,0,-44,260,140)])+"), blend: 0)","cut("+limbZ(TRO)+"), blend: 0)",NECKCUT,
     "cut("+limbX(SLEEVE[:8],5)+", pair: true), blend: 0)","cut("+limbX([(150,-8,1458,150,170),(190,-6,1455,184,202)],2)+", pair: true), blend: 0)"]
part("shirt","Maglia","Wool",350,"#6f665a","cut then sew",[grp(SH+[HLIMB]),hemcut(9)]+INS+["cut(%s, blend: 0)"%xz(box(341,600,1300,1660)+" + "+box(-600,-341,1300,1660),900)],10,Q("DS",3))
part("scales","Scaglie di ferro","Iron",7870,"#8a8d92","bought",plates(TOR,hip,hipW*1.1,hipL)+plates(COAT,neck,40,44,2.8,7,3.4,False)+["cut(shirt(), blend: 0)"],0.3,Q("DC",1.8),"",SHIRT)
part("scale_sleeves","Mezze maniche a scaglie","Iron",7870,"#8a8d92","bought",arm+["cut(cloth(), blend: 0)"],0.3,Q("DC",1.8),"",CLOTH)

# ---- MANICHE: stesse sezioni, stoffa imbottita a coste (la base ha la manica liscia); gomitiera di cuoio con due cinghie
yzr=lambda x,w,r=.5,tail=", pair: true":"slab(rect(300, 300, center: [10, 1478]), %s, on: yz, round: %s, at: %s%s)"%(f(w),f(r),f((x,0,0)),tail)
s2=[s[0],R_("group([%s])"%", ".join(yzr(352+22*i,14) for i in range(10)),2.6,7)]+s[6:9]+[i for i in s if i.startswith("cut(")]
part("sleeves","Maniche imbottite","Wool",350,"#6f665a","cut then sew",s2,10,D,BODY)
EL=[(424,1481),(438,1511),(469,1524),(500,1511),(514,1481),(500,1451),(469,1438),(438,1451)]; EC=[(438,1481),(448,1503),(469,1511),(490,1503),(500,1481),(490,1459),(469,1451),(448,1459)]
ef=lambda sh:xz(sh,130,(0,95,0)); ARM1=[limbX([q for q in SLEEVE if 380<=q[0]<=580])+")"]
elb=[grp(ARM1+["raise(ball([469, 60, 1481], d: [96, 60, 92]), by: 6, blend: 30)",R_(ALL2,5,1),R_(ef(rim_(pol(EL),7)),1.8,2),R_(ef(pol(EC)),4,2),
     "keep(group([%s, %s, %s]), blend: 0)"%(ef(pol(EL)),yzr(414,15,1.5,""),yzr(524,15,1.5,""))],", pair: true"),"cut(arm(), blend: 0)"]
for x in (414,524): LOW.append(dict(kind="band",half=7.5,closed=True,pair=True,rays=[[[x,10+150*math.sin(a),1478+150*math.cos(a)],[0,-math.sin(a),-math.cos(a)],[1,0,0]] for a in (i*2*math.pi/12 for i in range(12))]))
part("elbows","Gomitiere","Leather",950,"#76594a","cut then sew",elb,0.5,1.8,"",twin("arm",ARM1))

# ---- BRAGHE DI CUOIO: stesse sezioni e pieghe; ginocchiera a due strati e cinghie come pezzi separati
t2=[i for i in t if "176, 690" not in i]; cutsT=[i for i in t2 if i.startswith("cut(")]; t2=[i for i in t2 if not i.startswith("cut(")]
part("trousers","Braghe di cuoio","Leather",950,"#6b574c","cut then sew",t2+cutsT,12,Q("DT",3),BODY)
def straps(name,title,color,cuts,items,detail=1.8,mat="Leather",dens=950): part(name,title,mat,dens,color,"cut then sew" if mat=="Leather" else "bought",items,0.5,detail,"",cuts)
KNEE=[(103,636),(114,674),(148,692),(180,674),(191,636),(191,572),(180,526),(150,500),(118,526),(105,572)]; CUP=[(99,626),(110,644),(148,652),(185,644),(196,626),(194,574),(183,558),(150,548),(114,558),(103,574)]
kf=lambda sh:xz(sh,130,(0,-117,0))
zs=lambda i:[float(q) for q in re.findall(r", (-?[\d.]+)\]",i.split("d: ")[0])]
near=lambda items,z0,z1:[i for i in items if min(zs(i))<z1 and max(zs(i))>z0]     # pieghe che passano tra due quote
folds1=one([i for i in t2 if "raise(limb" in i and "pair: true" in i])
LEG1=lambda z0,z1:[limbZ([q for q in LEG if z0-90<=q[0]<=z1+110])+", blend: 20)"]+near(folds1,z0,z1)
knee=[grp(LEG1(500,694)+["raise(ball([149, -124, 594], d: [104, 96, 150]), by: 9, blend: 46)",R_(ALL2,5.5,1),R_(kf(rim_(pol(KNEE,12),8)),1.8,2),R_(kf(pol(CUP,9)),5,2),R_(kf(ring(pol(CUP,9),8)),1.8,2),
     "keep(%s, blend: 0)"%kf("%s + %s"%(pol(KNEE,12),inn(pol(CUP,9))))],", pair: true"),"cut(legs(), blend: 0)"]
straps("knees","Ginocchiere","#76594a",twin("legs",LEG1(500,694)),knee)
TH=[((113,-53,803),26,(3,-6)),((143,-38,658),15,(4,0),(220,260)),((151,-30,532),15,(-3,0),(220,260))]
for q,n in zip(TH,(14,12,12)): lowring(q[0],q[1],(*q[2],0),n,140)
thigh=[grp(LEG1(505,830)+[R_(ALL2,5,1),"keep(group([%s]), blend: 0)"%", ".join(ringat(*q) for q in TH)],", pair: true"),"cut(legs(), blend: 0)"]
straps("thigh_straps","Cinghie di cosce e ginocchia","#5a4539",twin("legs",LEG1(505,830)),thigh)

# ---- STIVALI: stesso piede e gambale; risvolto largo doppio, lingua davanti, punta di ferro, due cinturini
b2=[i.replace("[186, -210]","[186, -203]").replace("[226, -160]","[225, -158]") for i in b if "166, 384" not in i]; ci=next(i for i,x in enumerate(b2) if x.startswith("cut(")); head,rest=b2[:ci],b2[ci:]
CU=[(352,170,17,202,224),(372,170,16,198,220),(400,170,14.5,191,211),(430,169,8,183,203),(456,168.5,4,179,197),(480,168.3,3,177,195)]
CUT_CU=[(-300,362),(-110,364),(20,376),(140,394),(300,398),(300,250),(-300,250)]
TON=[(138,400),(148,250),(143,150),(134,78),(212,78),(203,150),(198,250),(204,400)]
fr2=lambda sh:xz(sh,240,(0,-116,0))
head+=["raise(%s, by: 3.6, blend: 1.3)"%fr2(both(TON,6)),"raise(%s, by: 1.8, blend: 1.2)"%fr2(ring(pol(TON,6),8)+" + "+ring(pol(mir(TON),6),8))]
cuff=grp([limbZ(CU,0,8)+")","raise(slab(%s, 600, on: yz, round: 0.5), by: 3, blend: 1.5)"%pol([(-300,437),(-60,439),(30,448),(90,456),(300,460),(300,600),(-300,600)]),"raise(slab(%s, 600, on: yz, round: 0.5), by: 2.2, blend: 1.4)"%pol([(y,z+q) for q in(0,13) for y,z in (CUT_CU[:5] if q==0 else CUT_CU[:5][::-1])]),"cut(slab(%s, 600, on: yz, round: 0.5), blend: 1)"%pol(CUT_CU),"cut(slab(%s, 600, on: yz, round: 0.5), blend: 1.5)"%pol([(-300,455),(-60,457),(30,466),(90,474),(300,478),(300,600),(-300,600)])],", pair: true, blend: 1.5")
part("boots","Stivali","Leather",950,"#6a5243","cut then sew",head+[cuff]+rest,12,Q("DB",2.8),BODY)
hd=one(head); BB=[limbZ([q for q in BT if q[0]<=330])+")",hd[1]]                   # gambale basso e piede
SHAFT=BB+near([i for i in hd if "raise(limb" in i and "blend: 2)" not in i],80,262)+[i for i in hd if "raise(limb" not in i and "raise(" in i]
BS=[((171,14,120),20,(-17,0),(260,400)),((171,14,222),20,(5,3))]
for q in BS: lowring(q[0],q[1],(*q[2],0),12,140)
bs=[grp(SHAFT+[R_(ALL2,4.6,1),"keep(group([%s]), blend: 0)"%", ".join(ringat(*q) for q in BS)],", pair: true, blend: 12"),"cut(boot(), blend: 0)"]
straps("boot_straps","Cinturini degli stivali","#5a4539",twin("boot",SHAFT),bs)
TOE=[(70,-126),(120,-118),(150,-106),(176,-101),(202,-107),(228,-120),(270,-130),(270,-280),(70,-280)]
tp=lambda sh:"slab(%s, 74, on: xy, round: 0.5, at: [0, 0, 39.6])"%sh
bootsc=[]
for r,k in enumerate((8,7,6,4,2)):
    z=370-24*r; to,_=arcs(BT,z,104+3*r); bootsc+=[(z,to((i-(k-1)/2)*27)) for i in range(k)]
# il puntale sta in un gruppo dentro un gruppo con blend 0: sfumato con lo stivale, tolto lo stivale restava una pellicina
iron=plates(BT,bootsc,31,42,4.2,9)+[grp([grp(BB+[R_(ALL2,3.4,1),R_(tp(rim_(pol(TOE,4),10)),2.2,2),"keep(%s, blend: 0)"%tp(pol(TOE,4))],", blend: 12")],", pair: true, blend: 0"),"cut(boot(), blend: 0)"]
straps("boot_iron","Punte e scaglie degli stivali","#8a8d92",twin("boot",BB),iron,1.8,"Iron",7870)

# ---- GUANTI E BRACCIALI: stesso guanto con una placca sul dorso; bracciale svasato con tre strati a punta verso la mano
gc=next(i for i,x in enumerate(g) if x.startswith("cut(")); topx=lambda sh:"slab(%s, 80, on: xy, round: 0.5, at: [0, 0, 1500])"%sh
HP=[(752,-36),(806,-47),(834,-34),(839,12),(822,40),(764,32)]
g2=g[:gc]+["raise(%s, by: 3, blend: 1.4)"%topx(both(HP,8)),"raise(%s, by: 1.4, blend: 1.1)"%topx(ring(pol(HP,8),6)+" + "+ring(pol(mir(HP),8),6))]+g[gc:]
part("gloves","Guanti","Leather",950,"#59483f","cut then sew",g2,8,Q("DG",2),BODY)
BRS=[(552,16,1471,152,154),(580,17,1471,144,145),(612,18,1471,130,129),(650,19,1471,118,115),(690,17,1470,113,106),(718,14,1467,112,104)]
hw=lambda x,k=.8:sec(BRS,x)[2]/2*k
def lam(x1,k=.8):                                                               # strato di cuoio: largo quanto il dorso del braccio, a punta verso la mano
    x0,xk=540,x1-26; return [(x0,-hw(553)),(xk,-hw(xk)),(x1-3,-3),(x1-3,3),(xk,hw(xk)),(x0,hw(553))]
LA,LB,LC=lam(634),lam(672),lam(706); TA=24
out=lambda sh:"group([slab(%s, 100, on: xy, round: 0.5, at: [0, 0, 52])], at: [0, 17, 1471], turn: [%s deg, 0, 0])"%(sh,f(TA))
LX=lambda S,h=20:"limb(%s, d: %s"%(f([(x,c_,e) for x,c_,e,_,_ in S]),f([(h,w,d) for *_,w,d in S]))
br=[grp([LX(BRS)+")"]+[R_(out(pol(q,3)),3,2) for q in(LC,LB,LA)]+[R_(out(ring(pol(q,3),6)+(" - "+pol(p_,3) if p_ else "")),1.5,1.9) for q,p_ in((LA,None),(LB,LA),(LC,LB))]+
     ["raise(%s, by: 2.4, blend: 1.4)"%xz(box(540,586,1300,1660)+" + "+box(706,740,1300,1660),900),"keep(%s, blend: 0)"%xz(box(576,716,1300,1660),900)],", pair: true, blend: 2"),"cut(%s, blend: 0)"%g[0],"cut("+limbX([(540,17,1471,122,124),(566,17,1471,124,126),(600,18,1471,108,104)])+", pair: true), blend: 0)"]
# parte a 0,576: le linee del gioco vogliono i guanti tra 0,575 e 0,595 (wear_lengths.py)
part("bracers","Bracciali a strati","Leather",950,"#6f5546","cut then sew",br,0.5,Q("DR",1.8))

# ---- CINTURONE: alto, bordi rialzati, capo a punta infilato nel passante
WA=[math.hypot(*(lambda a:(180.5*math.sin(a),2+127.3*math.cos(a)))(math.atan2(math.sin(math.radians(i*360/28))/180.5,math.cos(math.radians(i*360/28))/127.3))) for i in range(28)]
WAIST[:]=[r+VK+2.5 for r in WA]                                              # giro vita sul corpetto nuovo (bp e wr leggono da qui)
BH=60; disc=lambda k,h_,dz=0,rd=3:"slab(spline(%s), %s, on: xy, round: %s, at: %s, turn: [%s deg, 0, 0])"%(f([wr(i*360/28,k) for i in range(28)]),f(h_),f(rd),f((0,-55-dz*math.sin(math.radians(TILT)),BZ+dz*math.cos(math.radians(TILT)))),f(TILT))
RING=disc(6,BH,0,4)
belt=[RING,"raise(%s, by: 2, blend: 1.2)"%disc(40,9,BH/2-6,.5),"raise(%s, by: 2, blend: 1.2)"%disc(40,9,-BH/2+6,.5),
   R_(xz(pol([(28,1138),(112,1138),(130,1117),(112,1096),(28,1096)],3),200,(0,-160,0)),3.4,1.3),            # capo a punta
   R_(xz(box(66,80,1080,1156),200,(0,-160,0)),3.2,1.3)]                                                     # passante
lowring((0,-55,BZ),BH,(TILT,0,0),24,300,False)
part("belt","Cinturone","Leather",950,"#5a4539","cut then sew",belt+["cut(vest(), blend: 0)"],2,1.8,"",TORSO)

# ---- BORSE: scarsella sul fianco destro, taschina davanti a destra, sacca della tracolla dietro il sinistro
(px,py,pz),pa=bp(-70,3); (qx,qy,qz),qa=bp(-37,4); (sx,sy,sz),sa=bp(131,10)
for w,h_,d,at,t_ in ((80,94,36,(px,py,1144),(-7,0,pa)),(54,62,26,(qx,qy,1140),(-3,0,qa)),(136,122,46,(sx,sy,1112),(-9,0,sa))):      # borsa e alamaro della patta: si muovono insieme
    hook=[a_+b_ for a_,b_ in zip(rot((0,0,-h_*.12),t_),at)]; LOW.append(dict(kind="pouch",w=w,h=h_,d=d,at=list(at),turn=list(t_),anchor=hook,pair=False))
    LOW.append(dict(kind="cord",anchor=hook,pts=[[a_+b_ for a_,b_ in zip(rot(p,t_),at)] for p in ((-w*.125,-d-2.5,-h_*.67),(0,-d-4,-h_*.67),(w*.125,-d-2.5,-h_*.67))],d=[5,10,5],up=rot((0,-1,0),t_),pair=False))
part("bags","Borse","Leather",950,"#7a5f4e","cut then sew",
     [pouch(80,94,36,(px,py,1144),(-7,0,pa)),pouch(54,62,26,(qx,qy,1140),(-3,0,qa)),pouch(136,122,46,(sx,sy,1112),(-9,0,sa)),"cut(vest(), blend: 0)","cut(%s, blend: 0)"%RING],2,1.8,"",TORSO)

# ---- TRACOLLA: dalla spalla destra al fianco sinistro, sopra corpetto e cintura
def push(p,k): x,y,z=p; w=max(0,min(1,(z-1500)/60)); a=math.atan2(y+45,x); q=1-w; return (x+k*q*math.cos(a),y+k*q*math.sin(a),z+k*w)
ST=[push(p,9) for p in STRAP]
for i,p in enumerate(ST[:-1]):                                             # tracolla: i raggi seguono il percorso, la normale è quella di push
    q=push(p,1); n=[a-b_ for a,b_ in zip(q,p)]; a,b_=ST[i-1 if i else -2],ST[i+1]; t_=[v-u for u,v in zip(a,b_)]; s_=[t_[1]*n[2]-t_[2]*n[1],t_[2]*n[0]-t_[0]*n[2],t_[0]*n[1]-t_[1]*n[0]]; l=math.hypot(*s_)
    if not i: LOW.append(dict(kind="band",half=18.5,closed=True,pair=False,snap=True,rays=[]))
    LOW[-1]["rays"].append([[u+v*60 for u,v in zip(p,n)],[-v for v in n],[v/l for v in s_]])
part("strap","Tracolla","Leather",950,"#5a4539","cut then sew",SH+[R_(ALL,VK,1),R_(FR(pol(PLATE,4)),5,10),R_(FR(strip(WRAP,-3,49)),5,8),R_(FBOTH(both(UP,8)),9.5,10),R_(xz(box(-450,450,1082,1152),900),9.5,24),R_(ALL,5.5,1),
    R_("limb(%s, d: 40)"%f(ST[7:9]),3.5,1.5),"keep(limb(%s, d: 40))"%f(ST),"cut(vest(), blend: 0)","cut(%s, blend: 0)"%RING],2,1.8,"",VEST)

# ---- CAPPUCCIO: più profondo, visiera in avanti sul viso, punta morbida dietro, bordo doppio, mantellina sulle spalle del corpetto
H2=[(1500,0,-19,196,256),(1540,0,-30,220,240),(1575,0,-39,226,220),(1610,0,-39,206,210),(1650,0,-35,202,228),(1700,0,-37,212,246),(1740,0,-40,214,262),(1780,0,-43,204,272),(1815,0,-40,178,264),(1840,0,-26,140,226),(1857,0,-8,98,168)]
h=["group([\n      %s\n    ], blend: 14)"%",\n      ".join(SH+[R_(ALL,VK+9,1),"keep(%s)"%xz("rect(268, 400, center: [0, 1650])",900)]),
   limbZ(H2)+", blend: 40)",
   "limb([[0, -178, 1789], [0, -150, 1815], [0, -118, 1836], [0, -60, 1851], [0, 10, 1859], [0, 60, 1853], [0, 92, 1826], [0, 100, 1776]], d: [5, 9, 15, 26, 36, 38, 28, 8], blend: 60)"]
hz=lambda *q:[onZ(H2,z,a) for z,a in q]
for q,w,by in[([(1690,62),(1652,92),(1626,130),(1616,176),(1624,226),(1650,266),(1690,298)],28,7),([(1650,66),(1612,98),(1586,140),(1578,184),(1586,226),(1612,262),(1652,294)],24,6.5),
              ([(1748,84),(1708,112),(1678,148),(1668,190),(1690,226)],26,4.5),([(1612,48),(1588,74),(1562,104)],22,5.5),([(1606,-50),(1578,-78),(1556,-108)],22,5.5),
              ([(1762,-88),(1726,-116),(1704,-146)],24,4),([(1790,60),(1766,96),(1752,128)],24,3)]: h.append(ridge(hz(*q),w,by,w*.8))
FACE=[(0,1779),(22,1788),(48,1777),(70,1742),(78,1692),(71,1638),(49,1588),(0,1562),(-49,1588),(-71,1638),(-78,1692),(-70,1742),(-48,1777),(-22,1788),(0,1779)]
fb=lambda k:[front(x*k,1680+(z-1680)*k,H2) for x,z in FACE]
h+=[band(fb(1.08),40,3,2),band(fb(1.0),16,2.4,1.6)]                          # bordo doppio attorno al viso
h.append("raise(slab(polygon([[-190, 1960], [160, 1960], [160, 1440], [40, 1440], [40, 1700], [-80, 1780], [-190, 1797]]), 15, on: yz, round: 0.5), by: 2.6, blend: 1.5)")   # cucitura in mezzo
hem=lambda b_:[(-122,1562)]+[(-x,z) for x,z in b_[::-1]]+b_[1:]+[(122,1562)]
HF,HB=hem([(0,1470),(44,1486),(84,1512),(112,1538)]),hem([(0,1462),(44,1478),(84,1504),(112,1532)])          # orlo a punta, davanti e dietro
rim=lambda b_:strip(b_,0,11)
h+=[R_(xz(rim(HF),260,(0,-135,0)),2.2,1.3),R_(xz(rim(HB),220,(0,104,0)),2.2,1.3),
    "cut("+limbZ([(z,x,y,w-17,d-17) for z,x,y,w,d in H2 if z>=1575])+"))","cut(%s)"%xz("spline(%s)"%f(FACE[:-1]),190,(0,-165,0)),
    "cut(%s)"%xz(side(HF),260,(0,-135,0)),"cut(%s)"%xz(side(HB),220,(0,104,0)),"cut(%s)"%xz("rect(200, 200, center: [222, 1540]) + rect(200, 200, center: [-222, 1540])",900),"cut(vest(), blend: 0)"]
HOODN=len(h)
part("hood","Cappuccio","Leather",950,"#7b6150","cut then sew",h,10,Q("DH",2.4),"",TORSO)

# lacci grossi sulla cucitura: profilo in mezzo misurato sul cappuccio costruito
PROF=[(-196,1795),(-185,1819),(-170,1835),(-153,1849),(-134,1860),(-115,1868),(-95,1875),(-75,1881),(-54,1884),(-34,1887),(-13,1890),(8,1891),(30,1891),(52,1888),(74,1883),(93,1871),(108,1853),(117,1831),(120,1807),(118,1783),(112,1760),(98,1738),(92,1722),(90,1698),(91,1686),(90,1674),(88,1651),(85,1638),(82,1626)]
lac=[]; run,step_=0,17; nxt=26
for a,b_ in zip(PROF,PROF[1:]):
    L_=math.dist(a,b_); ty,tz=(b_[0]-a[0])/L_,(b_[1]-a[1])/L_; ny,nz=-tz,ty
    while nxt<=run+L_:
        u=nxt-run; y,z=a[0]+ty*u,a[1]+tz*u; e=1 if len(lac)%2 else -1
        q=[(-14,y-e*ty*3-ny*2.6,z-e*tz*3-nz*2.6),(0,y+ny*1.8,z+nz*1.8),(14,y+e*ty*3-ny*2.6,z+e*tz*3-nz*2.6)]; lac.append("limb(%s, d: [5, 6.5, 5], blend: 0.5)"%f(q)); nxt+=step_
        LOW.append(dict(kind="cord",pts=q,d=[5,6.5,5],up=[0,ny,nz],pair=False))
    run+=L_
part("laces","Lacci del cappuccio","Wool",350,"#a49a8c","bought",lac,0.3,1.2)
LEAF=[(-21,24),(4,34),(24,20),(22,-10),(1,-42),(-19,-16)]                    # placchette: punto e giacitura misurati sul cappuccio costruito
gl=[((108.2,-64.9,1728),(3.9,-14,76.7)),((108.1,-60.9,1672),(-2.1,-6,81.9)),((109.1,-82.1,1618.8),(-16.9,7.7,64.2))]
for q,r_ in gl: LOW.append(dict(kind="plate",shape=LEAF,on="xz",th=4,turn=list(r_),at=list(q),pair=True,rim=True))
part("hood_iron","Placchette del cappuccio","Iron",7870,"#8a8d92","bought",["slab(%s, 4, on: xz, round: 1.4, turn: [%s deg, %s deg, %s deg], at: %s, pair: true, blend: 0.3)"%(pol(LEAF,3),*map(f,r_),f(q)) for q,r_ in gl],0.3,1.6)

# ---- METALLO: fibbia grande della cintura, fibbia della tracolla, fibbiette di cosce, stivali; fermaglio del cappuccio
bk=frame(62,74,10,8,bp(0,10.5)[0],(TILT,0,0)); n6=(.172,-.985); p6=ST[6]
bk+=frame(46,54,7,6,(p6[0]+n6[0]*3.5,p6[1]+n6[1]*3.5,p6[2]),(0,44,9.9))
bk+=small(LEG,808,38,9.5,28,36)+small(BT,221,42,8,24,29)+small(BT,120,78,12,24,29)
part("buckles","Fibbie","Iron",7870,"#8b8e91","bought",bk,1,1.2)
q=[(17*math.sin(math.radians(a)),-162,1524+17*math.cos(math.radians(a))) for a in range(-160,161,32)]
LOW+=[dict(kind="cord",pts=q,d=[8]+[5]*(len(q)-2)+[8],up=[0,-1,0],pair=False),dict(kind="cord",pts=[(-21,-164,1534),(0,-166,1525),(22,-163,1515)],d=[6,4,3],up=[0,-1,0],pair=False)]
part("brooch","Fermaglio","Iron",7870,"#8b8e91","bought",["limb(%s, d: %s)"%(f(q),f([8]+[5]*(len(q)-2)+[8])),"limb([[-21, -164, 1534], [0, -166, 1525], [22, -163, 1515]], d: [6, 4, 3], blend: 0.5)"],1,1)
P=["mannequin","trousers","thigh_straps","knees","sleeves","elbows","shirt","scales","scale_sleeves","vest","tails","boots","boot_straps","boot_iron","gloves","bracers","belt","bags","strap","buckles","hood","laces","hood_iron","brooch"]

# ---- INSIEME: manichino, montaggio e scheda dalla coda di gen_hunter.py, con i pezzi di questo outfit
end=src[i1:]; a_=end.index("\nP=["); b_=end.index("\n",a_+1)
exec(compile((end[:a_]+"\nP=%r"%P+end[b_:]).replace("Outfit cacciatore, base","Outfit cacciatore di pelle").replace('{"title":"Compare hoods","about":"Quale cappuccio sta meglio"}','{"title":"Compare hoods","about":"Quale cappuccio sta meglio"}'),G,"exec"))
for k in("coat",):
    q=os.path.join(R,k+".part.txt")
    if os.path.exists(q): os.remove(q)
import json; json.dump(LOW,open(os.path.join(R,"..","low.json"),"w"))                  # accanto agli STL
# linee del taglio in mm (sagome viste da davanti, da dietro o da sopra): il colore ci appoggia bordi e cuciture (paint_hunter_leather.py)
json.dump({k:[list(p) for p in v] for k,v in dict(V=V,ARM=ARM,WRAP=WRAP,PLATE=PLATE,UP=UP,LO=LO,F1=F1,F2=F2,B1=B1,B2=B2,TON=TON,TOE=TOE,KNEE=KNEE,CUP=CUP,EL=EL,EC=EC,HP=HP,LA=LA,LB=LB,LC=LC,FACE=FACE,HF=HF,HB=HB,CUT_CU=CUT_CU).items()},open(os.path.join(R,"..","lines.json"),"w"))
