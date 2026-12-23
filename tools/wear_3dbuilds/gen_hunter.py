# Scrive i capi del cacciatore nel linguaggio di 3D Builds: <cartella project> <body.json>, dettaglio nella variabile D (2.8). Outfit nuovo: copia questo file
import math,os,sys,json
R=sys.argv[1]
f=lambda v:("%.1f"%v).rstrip("0").rstrip(".") if isinstance(v,(int,float)) else "["+", ".join(f(a) for a in v)+"]"
# --- sezioni: (posizione lungo l'asse, centro a, centro b, misura a, misura b)
COAT=[(738,0,-51,552,338),(860,0,-50,492,320),(960,0,-39,446,304),(1040,0,-49,404,280),(1120,0,-57,360,254),(1200,0,-53,358,254),(1280,0,-47,392,262),(1360,0,-41,454,280),(1420,0,-32,450,258),(1476,0,-20,430,226),(1520,0,-19,350,184),(1556,0,-26,236,156)]
SLEEVE=[(190,-6,1455,184,202),(210,-5,1454,182,206),(230,2,1463,167,182),(250,13,1470,154,154),(280,26,1481,142,127),(300,25,1483,142,122),(380,10,1479,144,112),(430,3,1480,122,108),(470,4,1478,108,112),(540,14,1473,106,108),(580,17,1471,96,94),(620,20,1471,82,80),(700,17,1470,68,58),(716,15,1468,66,56)]
LEG=[(965,86,-38,150,196),(900,98,-44,200,212),(800,113,-53,206,206),(700,127,-51,186,206),(600,140,-41,158,166),(545,150,-34,160,170),(505,162,-16,158,168),(470,168,2,146,162),(400,170,15,142,164),(350,170,17,138,150),(250,173,14,106,116),(160,173,20,76,96),(98,171,24,74,92)]
PEL=[(1106,0,-57,310,209),(1040,0,-49,362,246),(1000,0,-42,386,252),(960,0,-37,398,252),(900,0,-42,392,220)]
def sec(S,t):
    for a,b in zip(S,S[1:]):
        lo,hi=sorted((a[0],b[0]))
        if lo<=t<=hi:
            u=(t-a[0])/(b[0]-a[0]); return [a[i]+u*(b[i]-a[i]) for i in range(1,5)]
    return list((S[0] if abs(t-S[0][0])<abs(t-S[-1][0]) else S[-1])[1:])
def onZ(S,z,deg,k=1): # 0 = davanti (-Y), 90 = +X
    cx,cy,w,d=sec(S,z); a=math.radians(deg); return (cx+k*w/2*math.sin(a),cy-k*d/2*math.cos(a),z)
def onX(S,x,deg,k=1): # 0 = davanti, 90 = sopra
    cy,cz,w,h=sec(S,x); a=math.radians(deg); return (x,cy-k*w/2*math.cos(a),cz+k*h/2*math.sin(a))
def limbZ(S,g=0,h=24): return "limb(%s, d: %s"%(f([(c,e,z) for z,c,e,_,_ in S]),f([(w+g,d+g,h) for *_,w,d in S]))
def limbX(S,g=0,h=20): return "limb(%s, d: %s"%(f([(x,c,e) for x,c,e,_,_ in S]),f([(h,w+g,d+g) for *_,w,d in S]))
def ridge(pts,w,by,blend=None,pair=False,ends=.35):
    n=len(pts); w*=1.15; d=[3]+[w*(.6 if i in(1,n-2) and n>3 else 1) for i in range(1,n-1)]+[3]
    return "raise(limb(%s, d: %s%s), by: %s, blend: %s)"%(f(pts),f(d),", pair: true" if pair else "",f(by),f((blend or w*.75)*1.6))
def band(pts,w,by=3.5,blend=2,pair=False):
    return "raise(limb(%s, d: %s%s), by: %s, blend: %s)"%(f(pts),f(w),", pair: true" if pair else "",f(by),f(blend))
def part(fn,title,mat,dens,color,made,items,blend,detail,extra="",note=""):
    s='partdown 2\npart "%s" {\n  material "%s" (density: %d kg/m3)\n  color "%s"\n  made by %s\n  or made by sew\n\n%s  // Forma del capo, modellata sulle sezioni del corpo\n  form = sculpt([\n    %s\n  ], blend: %s, detail: %s)\n%s}\n'%(title,mat,dens,color,made,note,",\n    ".join(items),f(blend),f(detail),extra)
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
P=["mannequin","trousers","sleeves","coat","boots","gloves"]
a='partdown 2\nassembly "Outfit cacciatore, base" {\n  frame origin = place(origin: [0, 0, 0], z: [0, 0, 1], x: [1, 0, 0])\n'
for p in P: a+='  use %s = part("%s.part")\n  joint %s_on = fixed(origin, %s.body_zero, same_way: true)\n'%(p,p,p,p)
open(os.path.join(R,"main.asm.txt"),"w",newline="\n").write(a+"}\n")
for p in P:
    q=os.path.join(R,p+".part.txt"); s_=open(q,encoding="utf-8").read().rstrip()[:-1]+"  frame body_zero = place(origin: [0, 0, 0], z: [0, 0, 1], x: [1, 0, 0])\n}\n"; open(q,"w",encoding="utf-8",newline="\n").write(s_)
json.dump({"v":1,"createdOnFiles":{"v":1,"at":"2026-12-23T10:00:00Z"},"title":"Outfit cacciatore, base","units":"metric","couldInjure":False,"hideNote":True,"suggest":[{"title":"Try it","about":"Vedere l'outfit girare in un bosco"},{"title":"Compare hoods","about":"Quale cappuccio sta meglio"}]},open(os.path.join(R,"design.json"),"w",encoding="utf-8"),ensure_ascii=False)
