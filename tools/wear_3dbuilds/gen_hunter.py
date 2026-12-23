# Scrive i capi del cacciatore nel linguaggio di 3D Builds: <cartella project> <body.json>, dettaglio nella variabile D (2.8). Outfit nuovo: copia questo file
import math,os,sys,json
R=sys.argv[1]
from pieces import *
# --- sezioni: (posizione lungo l'asse, centro a, centro b, misura a, misura b)
COAT=[(738,0,-51,552,338),(860,0,-50,492,320),(960,0,-39,446,304),(1040,0,-49,404,280),(1120,0,-57,360,254),(1200,0,-53,358,254),(1280,0,-47,392,262),(1360,0,-41,454,280),(1420,0,-32,450,258),(1476,0,-20,430,226),(1520,0,-19,350,184),(1556,0,-26,236,156)]
SLEEVE=[(190,-6,1455,184,202),(210,-5,1454,182,206),(230,2,1463,167,182),(250,13,1470,154,154),(280,26,1481,142,127),(300,25,1483,142,122),(380,10,1479,144,112),(430,3,1480,122,108),(470,4,1478,108,112),(540,14,1473,106,108),(580,17,1471,96,94),(620,20,1471,82,80),(700,17,1470,68,58),(716,15,1468,66,56)]
LEG=[(965,86,-38,150,196),(900,98,-44,200,212),(800,113,-53,206,206),(700,127,-51,186,206),(600,140,-41,158,166),(545,150,-34,160,170),(505,162,-16,158,168),(470,168,2,146,162),(400,170,15,142,164),(350,170,17,138,150),(250,173,14,106,116),(160,173,20,76,96),(98,171,24,74,92)]
PEL=[(1106,0,-57,310,209),(1040,0,-49,362,246),(1000,0,-42,386,252),(960,0,-37,398,252),(900,0,-42,392,220)]
def part(fn,title,mat,dens,color,made,items,blend,detail,extra="",note=""):
    s='partdown 2\npart "%s" {\n  material "%s" (density: %d kg/m3)\n  color "%s"\n  %s\n\n%s  // Forma del capo, modellata sulle sezioni del corpo\n  form = sculpt([\n    %s\n  ], blend: %s, detail: %s)\n%s}\n'%(title,mat,dens,color,made if made=="bought" else "made by %s\n  or made by sew"%made,note,",\n    ".join(items),f(blend),f(detail),extra)
    open(os.path.join(R,fn+".part.txt"),"w",encoding="utf-8",newline="\n").write(s)
BODY='  // Il vuoto per il corpo del gioco (v10)\n  worn = cut(import: "body.stl")\n'
D=float(os.environ.get("D","3"))

# ---- CASACCA
edge=[(24,1572),(-22,1500),(-62,1410),(-78,1300),(-74,1200),(-68,1120),(-74,1040),(-88,900),(-104,742)]
def front(x,z,S=COAT):
    cx,cy,w,d=sec(S,z); return (x,cy-d/2*math.sqrt(max(0,1-(2*x/w)**2)),z)
E1=[front(x,z) for x,z in edge]
c=[limbZ(COAT)+")",
   "limb([[90, -14, 1486], [165, -6, 1452], [222, 2, 1453]], d: [[60, 176, 144], [60, 216, 224], [24, 218, 226]], pair: true, blend: 40)",
   "limb([[0, -38, 1570], [0, -42, 1594]], d: [[198, 178, 26], [182, 168, 12]], blend: 26)"]
for deg,h,w,by in [(18,960,44,8),(52,1000,50,10),(84,1010,46,9),(118,1000,50,10),(150,980,46,9),(-52,1000,50,10),(-84,1010,46,9),(-118,1000,50,10),(-150,980,46,9)]:
    q=[onZ(COAT,h+60,deg*.93,.86),onZ(COAT,h-40,deg*.96),onZ(COAT,850,deg),onZ(COAT,734,deg*1.03)]
    c.append("raise(limb(%s, d: %s), by: %s, blend: 30)"%(f(q),f([4,w*.35,w*.75,w]),f(by)))
# pieghe che tirano verso la chiusura in vita
for a,b,cc in [((120,1235),(50,1180),(-40,1140)),((110,1165),(40,1135),(-40,1122))]:
    c.append(ridge([front(*a),front(*b),front(*cc)],24,3.2,24))
for s_ in(1,-1):
    for z0,z1 in((1235,1175),(1190,1140),(1075,1105)):
        c.append(ridge([onZ(COAT,z0,s_*75),onZ(COAT,(z0+z1)/2,s_*110),onZ(COAT,z1,s_*150)],24,3.6,22))
# sprone doppio sulle spalle
yk=[onZ(COAT,1420,a) for a in(105,130,155,180,205,230,255)]
c.append("raise(slab(polygon([[-262, 1452], [-120, 1436], [0, 1424], [120, 1436], [262, 1452], [262, 1660], [-262, 1660]], corner: 12), 420, on: xz, round: 0.5), by: 5, blend: 3)")
c.append(band(E1,34,4.5))                       # bordo della sovrapposizione
c.append(band([onZ(COAT,748,a) for a in range(0,361,24)],22,3))   # orlo
c.append(band([(0,-126,1588),(66,-102,1589),(92,-42,1590),(66,22,1590),(0,42,1590),(-66,22,1590),(-92,-42,1590),(-66,-102,1589),(0,-126,1588)],16,3))
# aperture: collo, spacco davanti e dietro, vuoto della gonna, giro manica
skirt=[(700,0,-51,538,322)]+[(z,a,b,w-29,d-31) for z,a,b,w,d in COAT if z<=860]+[(940,0,-42,390,240),(985,0,-42,330,200),(1010,0,-44,260,140)]; TRO=[(1116,0,-57,323,222)]+[(z,a,b,w+13,d+(13 if z>1020 else 15)) for z,a,b,w,d in PEL]
c+=["cut("+limbZ(skirt)+"))","cut("+limbZ(TRO)+"))","cut("+limbZ(LEG[:3],4)+", pair: true))",
    "cut(limb([[0, -44, 1586], [0, -48, 1660]], d: [[150, 138, 30], [172, 156, 30]]))",
    "cut(slab(polygon([[-112, 893], [-104, 893], [-100, 690], [-140, 690]]), 200, on: xz, round: 0.5, at: [0, -150, 0]))",
    "cut(slab(polygon([[0, 930], [-22, 690], [22, 690]]), 160, on: xz, round: 0.5, at: [0, 90, 0]))",
    "cut("+limbX([(158,-8,1458,166,180)]+SLEEVE[:5],3)+", pair: true))"]
c.append("cut(slab(rect(900, 100, center: [0, -50]), 900, on: xz, round: 0.5))".replace("rect(900, 100, center: [0, -50])","rect(900, 200, center: [0, 638])"))
part("coat","Casacca","Leather",950,"#8f6844","cut then sew",c,14,D,BODY)

# ---- MANICHE
s=[limbX(SLEEVE)+", pair: true)"]
def sp(x0,x1,a0,a1,w=15,by=4.5): 
    s.append(ridge([onX(SLEEVE,x0+(x1-x0)*i/4,a0+(a1-a0)*i/4) for i in range(5)],w,by,w*.75,True))
for a in [(262,300,-60,70,20,5),(300,345,20,150,20,5),(330,372,150,290,20,5),(372,410,-80,60,17,5),(410,436,-70,75,15,5.5),(432,452,-85,60,14,6),(462,468,-80,80,14,6.5),(492,478,-90,62,14,6),(520,500,-70,75,15,5.5),(420,400,110,230,16,4.5),(500,530,95,230,16,4.5),(552,540,-60,120,13,4)]: sp(*a)
s.append("cut(slab(rect(190, 900, center: [95, 1450]), 900, on: xz, round: 0.5))".replace("rect(190, 900, center: [95, 1450])","rect(380, 900, center: [0, 1450])"))
s.append("cut(slab(rect(60, 300, center: [748, 1450]) + rect(60, 300, center: [-748, 1450]), 900, on: xz, round: 0.5))")
part("sleeves","Maniche della camicia","Wool",350,"#77806a","cut then sew",s,10,D,BODY)

# ---- BRAGHE
t=[limbZ(PEL)+")",limbZ(LEG)+", pair: true, blend: 20)"]
def lz(z0,z1,a0,a1,w=16,by=5):
    t.append(ridge([onZ(LEG,z0+(z1-z0)*i/4,a0+(a1-a0)*i/4) for i in range(5)],w,by,w*.75,True))
for a in [(860,800,-70,60,22,5),(800,760,-20,110,20,4.5),(720,690,60,200,20,4.5),(640,612,-80,40,18,5),(600,592,95,250,15,6),(575,570,110,255,14,6.5),(548,556,100,240,14,6),(500,492,-80,85,15,7),(478,484,-20,130,14,7),(488,478,120,260,14,7),(515,506,40,170,14,5)]: lz(*a)
# toppa doppia sul ginocchio
t.append("raise(slab(polygon([[106, 690], [176, 690], [212, 640], [208, 540], [192, 512], [122, 512], [102, 540], [96, 640]], corner: 14), 110, on: xz, round: 0.5, at: [0, -110, 0], pair: true), by: 3.2, blend: 2)")
t.append(band([onZ(PEL,1098,a) for a in range(0,361,24)],20,3))
t+=["cut(slab(rect(900, 100, center: [0, 1164]), 900, on: xz, round: 0.5))","cut(slab(rect(900, 100, center: [0, 41]), 900, on: xz, round: 0.5))"]
part("trousers","Braghe","Wool",350,"#6f6a5c","cut then sew",t,12,D,BODY)

# ---- STIVALI
BT=[(470,168,2,166,182),(400,170,15,162,184),(350,170,17,158,170),(250,173,14,124,134),(160,173,19,98,116),(110,170,21,98,126),(80,168,25,100,134),(54,168,27,100,134)]
b=[limbZ(BT)+", pair: true)",
   "limb([[167, 42, 30], [167, -24, 30], [171, -92, 20], [174, -146, 13], [174, -170, 12]], d: [[98, 88, 116], [100, 90, 122], [114, 90, 94], [112, 80, 80], [98, 66, 72]], pair: true, blend: 24)"]
def bz(z0,z1,a0,a1,w=14,by=4.5): b.append(ridge([onZ(BT,z0+(z1-z0)*i/4,a0+(a1-a0)*i/4) for i in range(5)],w,by,w*.75,True))
for a in [(150,132,-85,60,14,5),(126,118,-70,80,13,5),(178,160,30,170,14,4.5),(205,190,-60,70,15,4),(150,140,120,250,13,4.5),(250,226,100,230,16,4),(300,285,-70,50,18,3.5)]: bz(*a)
b.append(band([onZ(BT,z,180) for z in(400,300,200,110,60)],11,2.5,2,True))
b.append(band([(214,20,46),(219,-30,40),(225,-90,34),(214,-140,44),(177,-152,52),(138,-140,44),(116,-90,34),(118,-30,40),(120,20,46)],9,2.2,2,True))
# risvolto morbido con punta davanti
b.append("raise(slab(polygon([[60, 480], [60, 412], [130, 408], [166, 384], [204, 408], [280, 412], [280, 480]], corner: 5), 300, on: xz, round: 0.5, pair: true), by: 7, blend: 3)")
b.append("cut(slab(rect(900, 900), 100, on: xy, round: 0.5, at: [0, 0, -55]))")
b.append("slab(spline([[168, 78], [206, 62], [218, 10], [222, -40], [233, -100], [226, -160], [186, -210], [140, -186], [112, -110], [116, -40], [118, 10], [130, 62]]), 15, on: xy, round: 5, at: [0, 0, -5], pair: true, blend: 1)")
b+=["cut("+limbZ([(520,168,-4,156,172)]+[(z,x,y,w+3,d+3) for z,x,y,w,d in LEG if 98<=z<=470])+", pair: true))",
    "cut(slab(rect(900, 100, center: [0, 515]), 900, on: xz, round: 0.5))","cut(slab(rect(900, 100, center: [0, -61]), 900, on: xz, round: 0.5))"]
part("boots","Stivali","Leather",950,"#6b4a34","cut then sew",b,12,D*.85,BODY)

# ---- GUANTI
J=json.load(open(sys.argv[2]))["joints"]
GL=[(570,17,1471,118,116),(600,18,1471,108,104),(640,19,1471,98,95),(690,17,1470,92,84),(735,11,1465,86,74)]
g=[limbX(GL)+", pair: true)","limb([[738, 8, 1464], [776, -4, 1453], [812, 1, 1451], [856, 2, 1454]], d: [[44, 80, 64], [44, 102, 76], [44, 112, 68], [34, 104, 52]], pair: true, blend: 12)"]
for n,w in [("indexFinger",27),("middleFinger",29),("ringFinger",27),("pinky",25),("thumb",33)]:
    q=[[J["B-%s0%d.L"%(n,i)][k]-(3 if k==2 and n!='thumb' else 0) for k in range(3)] for i in(1,2,3)]; e=[q[2][k]+(q[2][k]-q[1][k])*.85 for k in range(3)]
    g.append("limb(%s, d: %s, pair: true, blend: %s)"%(f(q+[e]),f([w+6,w+4,w+3,w]),"4" if n!="thumb" else "10"))
def gx(x0,x1,a0,a1,w=12,by=4): g.append(ridge([onX(GL,x0+(x1-x0)*i/4,a0+(a1-a0)*i/4) for i in range(5)],w,by,w*.75,True))
for a in [(716,704,-60,90,12,4.5),(700,690,-20,150,11,4),(726,716,80,220,12,4),(672,662,-70,60,12,3.5),(660,650,90,220,12,3.5)]: gx(*a)
g.append(band([onX(GL,579,a) for a in range(0,361,24)],20,3.5,2,True))
g.append(band([onX(GL,x,30) for x in(585,640,690,735)]+[(790,-6,1489),(832,-6,1481)],10,2.2,2,True))
g+=["cut("+limbX([(540,17,1471,109,111)]+[(x,a,c_,w+3,h+3) for x,a,c_,w,h in SLEEVE if x>=580])+", pair: true))",
    "cut(slab(rect(60, 300, center: [538, 1450]) + rect(60, 300, center: [-538, 1450]), 900, on: xz, round: 0.5))"]
part("gloves","Guanti","Leather",950,"#7a5437","cut then sew",g,8,D*.7,BODY)

# ---- ACCESSORI: pezzi separati sopra la base. Al torso cintura, borse, tracolla e fibbie; alla testa cappuccio e fermaglio
# I tagli con la casacca vogliono blend 0: con la sfumatura spariscono gli spessori sotto i 6 mm
under=[i for i in c if not i.startswith("cut(")]    # casacca piena: toglie quello che resterebbe sotto
UNDER='  // La casacca che ci sta sotto\n  let coat = formula(is: group([\n    %s\n  ], blend: 14))\n\n'%",\n    ".join(under)
CUT="cut(coat(), blend: 0)"

# ---- CINTURA: tesa sulle pieghe, un filo più bassa davanti, coda annodata che pende
WAIST=[134,135,138,146,158,170,182,188,182,171,157,145,134,128,127,128,134,145,157,171,182,188,182,170,158,149,143,136]  # giro vita della casacca costruita, 28 direzioni dal davanti verso +X
BZ,TILT=1117,2.5
def wr(deg,k): u=deg/360*28%28; i=int(u); r=WAIST[i]+(u-i)*(WAIST[(i+1)%28]-WAIST[i])+k; a=math.radians(deg); return r*math.sin(a),-r*math.cos(a)
def bp(deg,k=6,dz=0): # punto a k mm dalla casacca, sull'altezza della cintura, e giro attorno a z della sua normale
    (x,y),(x0,y0),(x1,y1)=(wr(deg+e,k) for e in(0,-6,6)); r=math.radians(TILT)
    return (x,-55+y*math.cos(r)-dz*math.sin(r),BZ+y*math.sin(r)+dz*math.cos(r)),math.degrees(math.atan2(y1-y0,x1-x0))
RING="slab(spline(%s), 44, on: xy, round: 5, at: [0, -55, %s], turn: [%s deg, 0, 0]%%s)"%(f([wr(i*360/28,6) for i in range(28)]),f(BZ),f(TILT))
p0,a0=bp(30,7)
l=[RING%"",
   "raise(%s, by: 3.5, blend: 1.5)"%xz("rect(74, 70, center: [67, 1112])",200,(0,-160,0)),
   "raise(%s, by: 3.5, blend: 1.5)"%xz("rect(12, 70, center: [46, 1112])",200,(0,-160,0)),
   "slab(polygon([[-17, 27], [17, 27], [18, -118], [4, -146], [-15, -122]], corner: 4), 16, on: xz, round: 3, at: %s, %s, blend: 1.5)"%(f(p0),turn(-1.5,0,a0))]
r=math.radians(a0); l+=["cut(ball(%s, d: 7))"%f((p0[0]+x_+8*math.sin(r),p0[1]-8*math.cos(r)-(1117-z)*.026,z)) for x_,z in((3,1064),(4,1040),(5,1016))]
part("belt","Cintura","Leather",950,"#5f4130","cut then sew",l+[CUT],2,1.8,"",UNDER)

# ---- BORSE: scarsella sul fianco destro (più avanti la gonna la copre in corsa, più indietro la toccano le braccia), sacca della tracolla dietro il sinistro. Patta = la superficie della borsa alzata
(px,py,pz),pa=bp(-67); (sx,sy,sz),sa=bp(131,12)
part("bags","Borse","Leather",950,"#7a5236","cut then sew",
     [pouch(78,92,34,(px,py,1141),(-4,0,pa)),pouch(136,120,44,(sx,sy,1114),(-10,0,sa)),CUT,"cut(%s)"%RING%", blend: 0"],2,1.8,"",UNDER)

# ---- TRACOLLA: dalla spalla destra al fianco sinistro, sopra la cintura e dietro la sacca. Punti presi sulla casacca costruita
STRAP=[(-100,-130,1476),(-77,-145,1450),(-53,-161,1424),(-24,-170,1397),(0,-179,1370),(26,-181,1343),(53,-176,1315),(82,-166,1287),(110,-155,1259),(137,-137,1231),(158,-112,1204),(178,-82,1178),(185,-48,1155),(181,-14,1134),(164,20,1116),(134,47,1104),(97,64,1100),(62,72,1106),(37,73,1128),(18,72,1168),(0,76,1222),(-23,84,1287),(-51,94,1350),(-81,92,1412),(-118,98,1476),(-129,82,1518),(-137,50,1553),(-141,-5,1573),(-140,-52,1566),(-137,-90,1541),(-124,-114,1510),(-100,-130,1476)]
ALL=xz("rect(900, 900, center: [0, 1300])",900)
yoke=next(i for i in c if "[-262, 1452]" in i)
part("strap","Tracolla","Leather",950,"#5f4130","cut then sew",[
    c[0],c[1],c[2],yoke.replace("blend: 3)","blend: 24)"),band(E1,60,5.5,16),
    "raise(%s, by: 11, blend: 30)"%xz("rect(900, 50, center: [0, 1116])",900),"raise(%s, by: 6, blend: 1)"%ALL,
    "raise(limb(%s, d: 40), by: 3.5, blend: 1.5)"%f(STRAP[7:9]),                # capo libero dopo la fibbia
    "keep(limb(%s, d: 38))"%f(STRAP),CUT,"cut(%s)"%RING%", blend: 0"],2,1.8,"",UNDER)

# ---- CAPPUCCIO: cuoio, punta morbida dietro, orlo appoggiato attorno al colletto, cucito in mezzo dalla fronte alla nuca
HOOD=[(1500,0,-19,190,250),(1540,0,-30,214,234),(1575,0,-39,222,216),(1610,0,-39,202,206),(1650,0,-34,200,224),(1700,0,-32,210,234),(1740,0,-31,212,240),(1780,0,-28,200,238),(1815,0,-20,172,220),(1840,0,-6,132,180),(1855,0,6,92,124)]
h=["group([\n      %s\n    ], blend: 14)"%",\n      ".join([c[0],c[1],c[2],"raise(%s, by: 11, blend: 1)"%ALL,"keep(%s)"%xz("rect(260, 400, center: [0, 1650])",900)]),
   limbZ(HOOD)+", blend: 40)",
   "limb([[0, -124, 1803], [0, -94, 1825], [0, -44, 1845], [0, 14, 1854], [0, 56, 1848], [0, 82, 1820], [0, 86, 1770]], d: [8, 16, 26, 34, 36, 26, 8], blend: 60)"]
hz=lambda *q:[onZ(HOOD,z,a) for z,a in q]
for q,w,by in[([(1690,62),(1652,92),(1626,130),(1616,176),(1624,226),(1650,266),(1690,298)],28,7),
              ([(1650,66),(1612,98),(1586,140),(1578,184),(1586,226),(1612,262),(1652,294)],24,6.5),
              ([(1748,84),(1708,112),(1678,148),(1668,190),(1690,226)],26,4.5),
              ([(1612,48),(1588,74),(1562,104)],22,5.5),([(1606,-50),(1578,-78),(1556,-108)],22,5.5),
              ([(1762,-88),(1726,-116),(1704,-146)],24,4),([(1790,60),(1766,96),(1752,128)],24,3)]: h.append(ridge(hz(*q),w,by,w*.8))
FACE=[(0,1800),(42,1785),(69,1747),(78,1695),(71,1638),(49,1588),(0,1562),(-49,1588),(-71,1638),(-78,1695),(-69,1747),(-42,1785),(0,1800)]
h.append(band([front(x,z,HOOD) for x,z in FACE],26,3.5,2))                                                  # orlo doppio attorno al viso
h.append("raise(%s, by: 3, blend: 1.5)"%xz("polygon([[-15, 1562], [-13, 1470], [17, 1470], [15, 1562]])",120,(0,-130,0)))   # abbottonatura sotto il mento
h.append("raise(slab(polygon([[-160, 1960], [160, 1960], [160, 1440], [40, 1440], [40, 1700], [-80, 1780], [-160, 1797]]), 13, on: yz, round: 0.5), by: 2.4, blend: 1.5)")   # cucitura in mezzo
hem=lambda b:[(-119,1562)]+[(-x,z) for x,z in b[::-1]]+b[1:]+[(119,1562)]                                    # orlo in basso, davanti e dietro
HF,HB=hem([(0,1488),(44,1496),(84,1516),(108,1540)]),hem([(0,1480),(44,1488),(84,1508),(108,1534)])
side=lambda b: "spline(%s)"%f(b+[(150,1590),(300,1600),(330,1450),(300,1300),(0,1290),(-300,1300),(-330,1450),(-300,1600),(-150,1590)])
h+=["cut("+limbZ([(z,x,y,w-17,d-17) for z,x,y,w,d in HOOD if z>=1575])+"))","cut(%s)"%xz("spline(%s)"%f(FACE[:-1]),160,(0,-150,0)),
    "cut(%s)"%xz(side(HF),260,(0,-135,0)),"cut(%s)"%xz(side(HB),220,(0,104,0)),"cut(%s)"%xz("rect(200, 200, center: [219, 1540]) + rect(200, 200, center: [-219, 1540])",900),CUT]
# punti di laccio a cavallo della cucitura (profilo preso sul cappuccio costruito)
SEAM=[(-130,1834),(-104,1854),(-82,1865),(-58,1874),(-34,1881),(-8,1885),(19,1888),(47,1886),(74,1876),(96,1858),(110,1833),(112,1803),(111,1776),(105,1751),(96,1730),(89,1712),(90,1695),(91,1675),(89,1654),(84,1633)]; q=[SEAM[0]]
for a,b in zip(SEAM,SEAM[1:]): n=max(1,round(math.dist(a,b)/6)); q+=[(a[0]+(b[0]-a[0])*k/n,a[1]+(b[1]-a[1])*k/n) for k in range(1,n+1)]
q=q[2::3]; h.append("group([\n      %s\n    ], on_surface: 0, blend: 0.8)"%",\n      ".join("limb(%s, d: [3, 5, 3])"%f([(-10,*a),(0,(a[0]+b[0])/2,(a[1]+b[1])/2),(10,*b)]) for a,b in zip(q[:-1],q[1:])))
part("hood","Cappuccio","Leather",950,"#6d4d36","cut then sew",h,10,2.2,"",UNDER)

# ---- METALLO: fibbia della cintura e della tracolla; fermaglio ad anello del cappuccio
part("buckles","Fibbie","Iron",7870,"#8b8e91","bought",buckle(58,60,9,7,bp(0,9.6)[0],(TILT,0,0))+buckle(46,52,7,6,(53+.172*9.5,-176-.985*9.5,1315),(0,44,9.9)),1,1.2)
q=[(17*math.sin(math.radians(a)),-155,1526+17*math.cos(math.radians(a))) for a in range(-160,161,32)]
part("brooch","Fermaglio","Iron",7870,"#8b8e91","bought",["limb(%s, d: %s)"%(f(q),f([8]+[5]*(len(q)-2)+[8])),"limb([[-21, -157, 1536], [0, -159, 1527], [22, -156, 1517]], d: [6, 4, 3], blend: 0.5)"],1,1)

open(os.path.join(R,"mannequin.part.txt"),"w",newline="\n").write('''partdown 2
part "Testa del manichino" {
  material "Clay" (density: 1700 kg/m3)
  color "#c9b8a6"
  made by "reference only"

  // Il corpo del gioco, tenuto solo dove resta scoperto
  body = import("body.stl")
  bust = cut(below: xy(1540))
}
''')
P=["mannequin","trousers","sleeves","coat","boots","gloves","belt","bags","strap","buckles","hood","brooch"]
a='partdown 2\nassembly "Outfit cacciatore, base" {\n  frame origin = place(origin: [0, 0, 0], z: [0, 0, 1], x: [1, 0, 0])\n'
for p in P: a+='  use %s = part("%s.part")\n  joint %s_on = fixed(origin, %s.body_zero, same_way: true)\n'%(p,p,p,p)
open(os.path.join(R,"main.asm.txt"),"w",newline="\n").write(a+"}\n")
for p in P:
    q=os.path.join(R,p+".part.txt"); s_=open(q,encoding="utf-8").read().rstrip()[:-1]+"  frame body_zero = place(origin: [0, 0, 0], z: [0, 0, 1], x: [1, 0, 0])\n}\n"; open(q,"w",encoding="utf-8",newline="\n").write(s_)
json.dump({"v":1,"createdOnFiles":{"v":1,"at":"2026-12-23T10:00:00Z"},"title":"Outfit cacciatore, base","units":"metric","couldInjure":False,"hideNote":True,"suggest":[{"title":"Try it","about":"Vedere l'outfit girare in un bosco"},{"title":"Compare hoods","about":"Quale cappuccio sta meglio"}]},open(os.path.join(R,"design.json"),"w",encoding="utf-8"),ensure_ascii=False)
