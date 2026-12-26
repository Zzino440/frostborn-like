# Outfit comune del cacciatore (in gioco `hunter`): tunica di lana grezza, gilè di pelle col pelo solo ai bordi, corda e osso, berretto col bordo di lupo; niente metallo. Sezioni della base (gen_hunter.py), aiuti di gen_explorer.py e gen_bulwark.py.
# gen_trapper.py <project> <body.json>; di solito lo chiama build.sh. Punti, alamari e lacci si posano sui capi già costruiti: cambiato un capo si lancia due volte
import os,sys,math,json,random,textwrap
import numpy as np
TOOLS=os.environ.get("TOOLS") or os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,TOOLS); __file__=GX=os.path.join(TOOLS,"gen_explorer.py"); xsrc=open(GX,encoding="utf-8").read()
GB=os.path.join(TOOLS,"gen_bulwark.py"); bsrc=open(GB,encoding="utf-8").read()
grab=lambda a,b:compile(textwrap.dedent(bsrc[bsrc.index(a):bsrc.index(b)]),GB,"exec")
for a_,b_ in (("# Outfit dell'esploratore","# ---- GIACCA"),("# ---- RICAMI appoggiati","hemr=[]"),("# ---- TESTA E MANI","# ---- CAPPELLO")): exec(compile(xsrc[xsrc.index(a_):xsrc.index(b_)],GX,"exec"))      # sezioni, corda, pelo, proiezioni
SCULPT=os.path.join(TOOLS,"../../art/wear_bases/hunter/trapper/sculpt")
exec(grab("sh=lambda S_,k:","# ---- maglia di ferro")); exec(grab("def where(name):","# ---- AIUTI"))
# ---- TINTE: calde, la lana neutra in ombra vira al celeste
HIDE,HIDE2,LEAB,LEAG="#8f6946","#6b4a32","#59402e","#73523a"                 # pelle del gilè, sprone e toppe, fascia e scarpe, guanti
OAT,MOSS,GREEN,WRAP="#b3a486","#66674f","#5f6f4c","#94866b"                  # tunica, braghe, bordo tessuto, fasce delle gambe
FURC="#85776a"; ROPE="#b0935f"; YARN="#d3c29c"; ZAX=("z",0,-50)
under=lambda n,k=2.5:"cut(%s, blend: 0)"%grp([n+"()",R_(ALL2,-k,1)])         # il pezzo sotto si toglie k mm più in dentro
rope=lambda fn,t_,items,det=1.2: part(fn,t_,"Rope",900,ROPE,"bought",items,.5,det)
def dense(P_,step=3.):                                                      # spezzata fitta: (punto, verso)
    o=[]
    for a,b_ in zip(P_,P_[1:]): l=math.dist(a,b_); n=max(1,round(l/step)); o+=[(tuple(p+(q-p)*k/n for p,q in zip(a,b_)),tuple((q-p)/l for p,q in zip(a,b_))) for k in range(n)]
    return o
def every(P_,step): q=dense(P_,1.5); return q[::max(1,round(step/1.5))]
def saddle(name,line,side=-1,step=19,l=11,k=1.):                            # filza grossa lungo una linea (x, z)
    return [seen_from(name,side,[(x-u*l/2,z-w*l/2),(x,z),(x+u*l/2,z+w*l/2)],k) for (x,z),(u,w) in every(line,step)]
def whip(inn_,out,line,side=-1,step=17,l=9,sl=.35,k=1.2):                   # sopraggitto: punti di traverso sul bordo di una toppa (il dentro è a sinistra della linea)
    o=[]
    for (x,z),(u,w) in every(line,step): a=(-w+u*sl,u+w*sl); p=seen_from(inn_,side,[(x+a[0]*l,z+a[1]*l),(x+a[0]*2,z+a[1]*2)],k); o.append(p+seen_from(out,side,[(x-a[0]*(l-1),z-a[1]*(l-1))],k))
    return o
# ---- TORSO
TW=[(690,0,-52,604,376),(738,0,-51,574,358),(800,0,-50,536,340),(860,0,-50,500,324),(960,0,-41,448,302),(1040,0,-48,404,278),(1085,0,-53,372,258),(1108,0,-55,360,250)]      # tunica, fuori
JK=[(740,0,-51,600,384),(800,0,-50,556,360),(860,0,-50,520,344),(960,0,-41,468,322),(1040,0,-48,422,296),(1085,0,-53,388,276),(1117,0,-55,374,266),(1150,0,-55,384,274),(1200,0,-53,394,284),(1240,0,-50,402,286),(1290,0,-45,418,286),(1360,0,-40,460,294),(1420,0,-33,456,274),(1476,0,-22,432,242),(1520,0,-24,350,206),(1556,0,-33,240,184)]      # gilè, fuori
SL=[(190,-6,1455,184,202),(210,-5,1454,182,206),(232,3,1462,172,186),(256,14,1470,162,162),(284,25,1479,156,146),(320,24,1481,156,136),(360,14,1478,154,132),(410,5,1478,142,130),(460,5,1476,136,136),(500,10,1473,136,138),(532,14,1471,132,132),(556,16,1471,116,114),(574,17,1471,101,98),(620,20,1471,84,82),(700,17,1470,68,58),(716,15,1468,66,56)]      # manica larga, che si raccoglie nel polsino
AH=[(150,-6,1452,214,214),(205,0,1454,212,216),(224,3,1455,208,214),(240,5,1457,202,208)]                                                # giro della spalla
NK=[(1540,0,-32,276,196),(1566,0,-36,206,184),(1596,0,-41,184,170)]
JSH=[limbZ(JK)+")","limb([[90, -14, 1482], [165, -6, 1452], [232, 3, 1455]], d: [[60, 174, 148], [60, 214, 214], [28, 206, 212]], pair: true, blend: 40)","limb([[0, -36, 1566], [0, -41, 1592]], d: [[204, 182, 26], [182, 168, 12]], blend: 24)",
     "limb([[94, 10, 1545], [81, 4, 1565], [64, -3, 1592]], d: [[62, 62, 30], [56, 56, 30], [50, 50, 12]], pair: true, blend: 14)"]
EDG=cr([(34,1612),(14,1540),(-14,1470),(-42,1390),(-62,1300),(-72,1200),(-76,1117),(-82,1000),(-94,900),(-110,760)],4)       # bordo del lembo che passa sopra, da sinistra a destra del PG
def hemline(z0,amp,seed,x1=330): r=random.Random(seed); return cr([(x,z0+r.uniform(-amp,amp)+9*math.sin(x/70+seed)) for x in range(-x1,x1+1,30)],3)      # orlo di pelle grezza, mai dritto
HF_,HB_=hemline(806,8,3),hemline(792,8,8)
KNF=[(84,934),(142,926),(150,866),(134,850),(88,858)]; PTB=[(38,1330),(96,1340),(112,1296),(104,1240),(52,1232),(34,1270)]            # toppe: davanti in basso a destra, dietro sulla schiena
YF=cr([(58,1640),(54,1566),(66,1502),(98,1462),(136,1448),(172,1424),(206,1432),(262,1420)],4)+[(330,1420),(330,1700),(58,1700)]
YBH=cr([(0,1372),(34,1392),(72,1392),(112,1420),(158,1410),(204,1430),(262,1420)],4)+[(330,1420),(330,1700)]; YB=flip(YBH)
def torso():
    rnd=random.Random(4)
    # ---- tunica: si vede dal gilè in giù e ai fianchi, pieghe morbide, orlo tessuto
    tf=[crease([onZ(TW,z,deg*k) for z,k in ((h_,.95),((h_+820)/2,.98),(820,1),(690,1.01))],by,30,9,ends=(1,0)) for deg,by,h_ in ((14,4.6,930),(38,5.2,965),(64,5,985),(90,5.6,1000),(117,5,985),(143,5.2,950),(168,4.4,930),(-12,4.4,940),(-36,5.2,960),(-62,5,990),(-91,5.6,1000),(-118,5,980),(-146,5.2,955),(-170,4.4,930))]
    tun=[limbZ(TW)+")"]+tf; TUN=let("tunic",tun)
    void=["cut("+limbZ([(z,a,b_,w-24,d-24) for z,a,b_,w,d in TW if z<=960]+[(1000,0,-44,392,262)])+"), blend: 1)","cut("+limbZ(TRO)+"), blend: 1)","cut("+limbZ(LEG2[:3],4)+", pair: true), blend: 1)"]
    TS=flip([(1.6,820),(4,790),(13,690)]); ends_=["cut(%s, blend: 1)"%zed(560,720),"cut(%s, blend: 1)"%zed(1100,1300),"cut(%s, blend: 1)"%BK(pol(TS))]
    wool("tunic","Tunica di lana",OAT,tun+void+ends_,14,Q("DT",2.6),BODY)
    wool("hem_band","Bordo tessuto della tunica",GREEN,[grp(tun+[R_(ALL2,2.6,1),R_(grp([zed(723,728),zed(753,758)]),1.6,1.6),"keep(%s, blend: 0)"%zed(722,759)],", blend: 14"),"cut(tunic(), blend: 0)","cut(%s, blend: 1)"%BK(pol(TS))],.4,Q("DH",1.8),"",TUN)
    if ready("hem_band"):
        zz=[]
        rg=[onZ(TW,740.5,i/4) for i in range(1441)]; ln=[0]
        for a,b_ in zip(rg,rg[1:]): ln.append(ln[-1]+math.dist(a,b_))
        for i in range(104): zz.append(onZ(TW,732 if i%2 else 749,float(np.interp(i*ln[-1]/104,ln,[k/4 for k in range(1441)]))))
        zz=nearest("hem_band",[p for a,b_ in zip(zz,zz[1:]+zz[:1]) for p in (a,tuple((u+v)/2 for u,v in zip(a,b_)))],.3,axis=ZAX); wool("emb_hem","Zigzag del bordo",YARN,threads([zz+zz[:1]],4.6)+["cut(%s, blend: 1)"%BK(pol(TS))],.4,1.2)
    # ---- maniche larghe: pieghe attorno al gomito, stoffa raccolta sopra il polsino
    slv=lambda x0,x1,a0,a1,w,by: ridge([onX(SL,x0+(x1-x0)*i/4,a0+(a1-a0)*i/4) for i in range(5)],w,by,w*.9,True)
    SF_=[slv(*q) for q in ((258,300,-60,30,24,5),(300,356,-24,66,24,4),(328,378,160,284,24,5),(384,424,-78,58,21,5),(424,448,-70,76,19,5.6),(450,474,-88,60,18,5.8),(480,496,-80,82,18,6),(506,494,-92,66,18,5.6),(528,516,-66,80,17,5.6),(424,404,112,232,19,4.6),(470,492,104,240,18,5),(512,534,98,232,18,5.2),(546,536,-150,-20,15,4.6),(544,550,30,170,15,4.6))]
    wool("sleeves","Maniche di lana",OAT,[limbX([(150,-8,1456,150,166)]+SL)+", pair: true)"]+SF_+["cut(%s, blend: 1)"%xz(box(-156,156,1200,1800),900),"cut(%s, blend: 1)"%xz(box(716,900,1200,1800)+" + "+box(-900,-716,1200,1800),900)],10,Q("DS",2.4),BODY)
    # ---- gilè di pelle: lembo incrociato, falde, orlo irregolare
    F_=[crease([onZ(JK,z,deg*k) for z,k in ((h_,.94),((h_+860)/2,.97),(850,1),(740,1.01))],by,26,8,ends=(1,0)) for deg,by,h_ in ((30,4.6,960),(62,4,990),(-46,4.4,960),(-68,4,990),(118,4,990),(150,4.6,960),(180,4,980),(-118,4,990),(-150,4.6,960))]
    for s_ in (1,-1):
        for a,da,h_,by in ((26,-6,1222,3.6),(50,9,1250,4.6),(74,-8,1262,4.4),(98,8,1258,4.6),(124,-8,1240,4.2),(152,7,1220,3.4)): F_.append(crease([onZ(JK,z,s_*(a+da*u)) for z,u in ((1146,0),(1172,.3),((1172+h_)/2,.65),(h_,1))],by,20,3))
        for q,by in (([(1216,66),(1262,84),(1312,98),(1366,104)],4.4),([(1204,146),(1252,130),(1304,116),(1356,108)],4.4),([(1398,112),(1352,126),(1306,142),(1280,154)],3.8)): F_.append(crease([onZ(JK,z,s_*a) for z,a in q],by,20,3))
    lap=R_(FR(pol(EDG+[(330,760),(330,1612)])),6,3.6); top_=R_(xz(box(150,300,1500,1700)+" + "+box(-300,-150,1500,1700),900),9,60)      # sulla spalla passa sopra la manica: alla stessa quota il giro manica la mangiava e a braccio giù restava un buco
    jer=JSH+F_+[lap,top_]; JER=let("jerkin",jer)
    gap=pol([(-78,960),(-82,960),(-150,700),(-104,700)])                                                                                    # sotto la fascia i due lembi si aprono
    jcut=["cut("+limbZ(sh(TW,.6))+"), blend: 0)","cut("+limbZ(TRO)+"), blend: 1)",NECKCUT,"cut(%s, blend: 1.5)"%FR(pol([(-330,650)]+HF_+[(330,650)])),"cut(%s, blend: 1.5)"%BK(pol([(-330,650)]+HB_+[(330,650)])),"cut(%s, blend: 1.5)"%FR(gap),
          "cut("+limbX([(158,-8,1458,166,180)]+SL[:5],3)+", pair: true), blend: 1)","cut(%s, blend: 1)"%xz(box(226,500,1200,1700)+" + "+box(-500,-226,1200,1700),900)]
    hide("jerkin","Gilè di pelle",HIDE,jer+jcut,14,Q("DJ",2.6),BODY)
    lay_=lambda k,keep,extra=():[grp(jer+[R_(ALL2,k,1)]+list(extra)+["keep(%s, blend: 1)"%keep],", blend: 14"),under("jerkin",1.5)]+jcut[2:3]+jcut[-1:]
    hide("yoke","Sprone sulle spalle",HIDE2,lay_(5,grp([FR(both(YF)),BK(pol(YB))])),.6,Q("DY",2.2),"",JER)
    hide("patches","Toppe",HIDE2,lay_(4,grp([FR(pol(soft(KNF,12))),BK(pol(soft(PTB,12)))])),.6,Q("DP",1.8),"",JER)
    LINES.update(edge=EDG,yoke_front=YF,yoke_back=YB,patch_front=KNF,patch_back=PTB,hem_front=HF_,hem_back=HB_,gap=[(-80,960),(-127,700)])
    # ---- fascia di cuoio morbido e tre giri di corda, col nodo piatto davanti
    WAIST[:]=[math.hypot(*(lambda a:(190*math.sin(a),2+136*math.cos(a)))(math.atan2(math.sin(math.radians(i*360/28))/190,math.cos(math.radians(i*360/28))/136)))+2 for i in range(28)]
    slabz=lambda k,h_,rd=4,dz=0:"slab(spline(%s), %s, on: xy, round: %s, at: %s, turn: [%s deg, 0, 0])"%(f([wr(i*360/28,k) for i in range(28)]),f(h_),f(rd),f((0,-55-dz*math.sin(math.radians(TILT)),BZ+dz*math.cos(math.radians(TILT)))),f(TILT))
    lowring((0,-55,BZ),82,(TILT,0,0),24,300,False)
    hide("sash","Fascia di cuoio",LEAB,[slabz(7,82,6),"raise(%s, by: 2, blend: 3)"%grp([slabz(40,9,2,36),slabz(40,9,2,-36)])]+[crease([bp(a+k,7,z)[0] for k,z in ((-9,z0),(0,z0*.4+z1*.6),(9,z1))],2.6,8,3) for a,z0,z1 in ((40,-24,20),(75,18,-22),(112,-20,24),(150,22,-14),(205,-24,18),(248,20,-20),(290,-18,22),(325,20,-20))]+["cut(jerkin(), blend: 0)"],1.6,Q("DSA",1.8),"",JER)
    cord_=lambda dz,k:[(lambda p:(p,_u((p[0],p[1]+55,0))))(bp(i*360/80,k,dz+1.6*math.sin(i*math.pi/10+dz))[0]) for i in range(80)]
    turns=[cord_(dz,13) for dz in (17,0,-17)]; rp=[]
    for l in turns: rp+=braid(l+l[:1],15,34,low_n=22)
    c0=bp(-10,24)[0]; kn=lambda P_:[((c0[0]+x,c0[1]+y,c0[2]+z),(0,-1,0)) for x,y,z in dense3(P_)]
    rp+=braid(kn([(-46,10,2),(-30,0,12),(-4,-8,14),(16,-10,2),(4,-10,-13),(-16,-4,-12),(-44,8,-10)]),14,30)+braid(kn([(46,10,-2),(30,0,-12),(4,2,-14),(-16,-2,0),(-2,-3,14),(18,-3,12),(44,8,10)]),14,30)
    def tail(x0,x1,l,k):
        P_=[(x0+(x1-x0)*u+5*math.sin(5*u),BZ-6-l*u) for u in (i/14 for i in range(15))]; q=[]
        for i,(x,z) in enumerate(P_): y=front(x,z,JK)[1]; q.append(((x,min(c0[1]+6,y-k) if i<2 else y-k-9*(1-i/14),z),(0,-1,0)))
        return q
    for t_ in (tail(-22,-40,196,17),tail(4,18,158,17)):
        rp+=braid(t_,13,30); e=t_[-1][0]; hook=[t_[7][0][0],t_[7][0][1]+8,1025]; LOW[-1]["anchor"]=hook;      # capo e nappa si muovono insieme, col gilè poco sotto la fascia
        rp.append("ball(%s, d: [21, 19, 19])"%f([e[0],e[1],e[2]+4]))
        for i in range(9): a=i*2*math.pi/9; rp.append("limb(%s, d: [6, 5, 2.4])"%f([(e[0]+5*math.cos(a),e[1]+5*math.sin(a),e[2]),(e[0]+8*math.cos(a),e[1]+6*math.sin(a),e[2]-18),(e[0]+10*math.cos(a+.3),e[1]+7*math.sin(a),e[2]-36-rnd.uniform(0,9))]))
        LOW.append(dict(kind="cord",pts=[[e[0],e[1],e[2]+12],[e[0],e[1],e[2]-6],[e[0],e[1],e[2]-38]],d=[16,20,13],up=[0,-1,0],anchor=hook,closed=False,pair=False))
    rope("rope","Corda in vita",rp,1.3)
    # ---- scarsella sul fianco destro, chiusa da un alamaro d'osso
    (px,py,pz),pa=bp(-62,9); PW,PH,PD=84,100,36; LOW.append(dict(kind="pouch",w=PW,h=PH,d=PD,at=[px,py,1098],turn=[-9,0,pa],anchor=[px+(PD+10)*math.sin(math.radians(pa)),py-(PD+10)*math.cos(math.radians(pa)),1098-PH*.62],pair=False))
    hide("bag","Scarsella",LEAG,[pouch(PW,PH,PD,(px,py,1098),(-9,0,pa)),"cut(jerkin(), blend: 0)"],2,Q("DB",1.7),"",JER)
    # ---- alamari d'osso, cappi di corda
    if ready("jerkin"):
        bo,lo_=[],[]
        def toggle(at,n,u,l=54,d_=14):                                       # fuso d'osso con due solchi in mezzo; il corpo segue u
            q=[_m((1,at),(l*t_,u),(-3.4*(2*t_)**2,n)) for t_ in (-.5,-.3,-.12,-.07,0,.07,.12,.3,.5)]; bo.append("limb(%s, d: %s, blend: 0.6)"%(f(q),f([d_*k for k in (.5,.82,1.04,.72,.98,.72,1.04,.82,.5)]))); LOW.append(dict(kind="cord",piece="toggles",pts=[list(q[i]) for i in (0,1,4,7,8)],d=[d_*k for k in (.5,.85,1.05,.85,.5)],up=list(n),closed=False,pair=False))
        for z in (1478,1398,1318,1238):
            x=np.interp(z,[p[1] for p in EDG[::-1]],[p[0] for p in EDG[::-1]]); p,n=seen_from("jerkin",-1,[(x+22,z)],10,True)[0]; n=_u(n); toggle(p,n,_u(_x(n,(.42,0,1))))
            for sg in (1,-1):                                                # cappio: due fili che passano sul bordo e finiscono sotto un nodo
                P2=[(x+24,z+sg*3),(x+6,z+sg*9),(x-20,z+sg*8),(x-44,z+sg*3),(x-58,z+sg*7)]; q=[(a,n_) for (a,n_),k in zip(seen_from("jerkin",-1,P2,0,True),(6,14,13,5,4)) for a in [_m((1,a),(k,n_))]]; q=[(tuple(a),tuple(n_)) for a,n_ in q]
                lo_.append("limb(%s, d: 7.4)"%f([list(a) for a,_ in q])); LOW.append(dict(kind="cord",piece="loops",pts=[list(a) for a,_ in q],d=[7.4]*5,up=None,ups=[list(n_) for _,n_ in q],closed=False,pair=False))
            a,n_=seen_from("jerkin",-1,[(x-46,z)],5,True)[0]; lo_.append("ball(%s, d: 15)"%f(a))
        r=math.radians(pa); at=(px+(PD+13)*math.sin(r),py-(PD+13)*math.cos(r),1098-PH*.62); toggle(at,(math.sin(r),-math.cos(r),0),(math.cos(r),math.sin(r),0),40,11)
        bone("toggles","Alamari d'osso",bo,.6,Q("DTO",1)); rope("loops","Cappi degli alamari",lo_,1.1)
    # ---- filze grosse e sopraggitto delle toppe
    if ready("jerkin","yoke","patches"):
        st=[]; inn2=lambda P_,d:[p for p in off(P_,d)]
        st+=saddle("jerkin",[p for p in off(EDG,24) if 800<p[1]<1066 or 1172<p[1]<1560])
        yl=[p for p in YF[:-3] if p[1]<1560 and p[0]<214]; yb=[p for p in YBH if p[0]<214 and p[1]<1500]; yb=[(-x,z) for x,z in yb[:0:-1]]+yb
        for s_ in (1,-1): st+=saddle("yoke",[(s_*x,z) for x,z in off(yl,9)],k=1)
        st+=saddle("yoke",off(yb,9),1)
        st+=saddle("jerkin",[(0,1365),(2,1300),(-1,1230),(0,1166)],1)
        for P_,sd in ((soft(KNF,12),-1),(soft(PTB,12),1)): P_=P_+P_[:1]; ar=sum(a[0]*b_[1]-b_[0]*a[1] for a,b_ in zip(P_,P_[1:])); st+=whip("patches","jerkin",P_ if ar>0 else P_[::-1],sd)
        hide("stitches","Cuciture a mano",YARN,threads(st,4.6),.4,1.3)
    # ---- pelo: collo, lungo il bordo del lembo, giro delle braccia
    wool("fur_neck","Pelo del collo",FURC,fur(ringZ(NK,lambda d:1590-7*math.cos(math.radians(d)),-3,n=100),L=44,w=10,rows=4,roll=30,lift=.75,seed=1),1.2,2)
    wool("fur_arms","Pelo dei giri manica",FURC,fur(ringX(AH,223,-4),L=40,w=10,rows=3,roll=23,lift=.5,seed=2,pair=True),1.2,2)
    if ready("jerkin"):
        fe=[]
        for z0,z1,sd in ((1558,1166,3),(1064,812,4)):
            E_=[p for p in EDG if z1<=p[1]<=z0]; q=dense(E_,6); pn=seen_from("jerkin",-1,[(x+5,z) for (x,z),_ in q],-1,True); fe+=fur([(tuple(a),tuple(n),_u((-1,-.12,-.55))) for (a,n),(_,(u,w)) in zip(pn,q)],L=27,w=8.5,rows=2,roll=16,lift=.4,seed=sd)
        wool("fur_edge","Pelo del lembo",FURC,fe,1.2,1.9)
yzs_=lambda sh_,x,th:"slab(%s, %s, on: yz, round: 0.5, at: [%s, 0, 0])"%(sh_,f(th),f(x))
def dense3(P_,n=5):                                                         # curva morbida nello spazio
    o=[]
    for i in range(len(P_)-1): q=[P_[max(0,i-1)],P_[i],P_[i+1],P_[min(len(P_)-1,i+2)]]; o+=[tuple(.5*(2*b_+(c_-a)*u+(2*a-5*b_+4*c_-d)*u*u+(3*b_-a-3*c_+d)*u**3) for a,b_,c_,d in zip(*q)) for u in (k/n for k in range(n))]
    return o+[P_[-1]]
torso()
# ---- TESTA: berretto di lana infeltrita a quattro spicchi, un po' floscio dietro, e bordo di lupo rovesciato: alto sulla fronte, basso sulla nuca
CP=[(1640,0,-38,190,230),(1690,0,-39,192,232),(1735,0,-39,192,232),(1765,0,-38,187,229),(1795,0,-35,176,218),(1820,0,-30,156,194),(1838,0,-23,128,160),(1851,0,-15,94,118),(1858,0,-10,48,58)]      # aderente: 1–2 cm dal cranio (largo 172 alle orecchie, 150 sopra); a 4 cm sembrava un secchio
zb=lambda y:1778-(y+155)*.31                                                # quota del bordo, vista di fianco
def zring(a,k=0):
    z=1740
    for _ in range(8): z=zb(onZ(CP,z,a)[1])+k
    return z
def testa():
    cp=[limbZ(CP)+", blend: 26)","limb([[0, 22, 1826], [7, 48, 1815], [11, 64, 1788]], d: [[108, 66, 46], [94, 58, 54], [64, 42, 40]], blend: 40)"]
    cp+=[crease([onZ(CP,z,a) for z,a in q],by,18,4,ax=(0,-30)) for q,by in (([(1800,40),(1812,68),(1806,98)],4.4),([(1838,20),(1846,-22),(1836,-58)],4),([(1790,-44),(1800,-78),(1788,-112)],4.4),([(1776,130),(1792,166),(1780,204)],5.4),([(1812,140),(1826,184),(1810,228)],5),([(1846,96),(1850,140),(1838,176)],3.6))]
    SE=[[onZ(CP,z,a) for z in np.linspace(zring(a,8),1855,12)] for a in (45,135,225,315)]
    cp+=[band(l,7,2.4,2.2) for l in SE]
    cut_="cut(%s, blend: 1)"%yzs_(pol([(-300,zb(-300)-16),(300,zb(300)-16),(300,1300),(-300,1300)]),0,700)
    wool("cap","Berretto di lana","#8d8069",cp+["cut("+limbZ([(z,x,y,w-16,d-16) for z,x,y,w,d in CP[:-1]])+"), blend: 0)",cut_],8,Q("DCA",2.2))
    LINES.update(cap_seam=[(45,0),(135,0)])
    if ready("cap"):
        st=[]
        for a in (45,135,225,315):
            for z in np.arange(zring(a,34),1840,13): st.append(nearest("cap",[onZ(CP,z+3,a-5.5*110/max(60,sec(CP,z)[2]/2)),onZ(CP,z,a),onZ(CP,z+3,a+5.5*110/max(60,sec(CP,z)[2]/2))],1,axis=("z",0,-30)))
        hide("cap_stitches","Cuciture del berretto",YARN,threads(st,4),.4,1.2)
    ln=[]
    for i in range(121):
        a=i*3; z=zring(a); cx,cy,w,d=sec(CP,z); r_=math.radians(a); N=_u((math.sin(r_)/w,-math.cos(r_)/d,0)); fr_c=(1+math.cos(r_))/2; ln.append((_m((1,onZ(CP,z,a)),(5,N)),N,_u((N[0]*.25,N[1]*.25,1.0 if fr_c>.35 else .25+fr_c*2.1))))
    wool("fur_cap","Bordo di lupo",FURC,ruff(ln,L=26,w=8,phis=(4,34,64,94,126,158,190),lens=(1,1.05,1.05,1,.9,.75,.55),roll=24,seed=6),1.2,2)
    LOW.pop()                                                                  # nel gioco il pelo del berretto scende a tre file, come ai gambali: in su restava una tesa piatta e in ombra
    for k,L_,o_ in ((27,28,2),(12,28,4),(-3,22,5)): LOW.append(dict(kind="fur",piece="fur_cap",line=[[_m((1,onZ(CP,zring(i*6)+k,i*6)),(o_,N)),N,_u((N[0]*.35,N[1]*.35,-1))] for i in range(60) for N in [_u((math.sin(math.radians(i*6))/sec(CP,1770)[2],-math.cos(math.radians(i*6))/sec(CP,1770)[3],0))]],closed=True,pair=False,L=L_,roll=13,lift=.24))
testa()
# ---- MANI: guanto semplice a cinque dita, polsino svasato di pelle chiuso da un laccio incrociato
GA=[(572,17,1471,158,154),(590,17,1471,149,146),(620,18,1471,134,130),(650,19,1471,120,116),(680,18,1470.5,110,104),(700,17,1469.5,106,98),(712,15.5,1468.5,103,95)]
def mani():
    G_=globals(); G_["LX"]=lambda S_,h=10:"limb(%s, d: %s, pair: true)"%(f([(x,a,b_) for x,a,b_,_,_ in S_]),f([(h,w,h_) for *_,w,h_ in S_])); G_["_d"]=lambda a,b_:tuple(x-y for x,y in zip(a,b_))
    exec(grab("    # guanto: polso sottile","    hide(\"gloves\",\"Guanti\""),G_)
    hide("gloves","Guanti di pelle",LEAG,HN+det+["cut(%s, blend: 0)"%xz(box(-664,664,1300,1660),900),"cut("+limbX([(540,17,1471,109,111)]+[(x,a,c_,w+3,h+3) for x,a,c_,w,h in SLEEVE if x>=580])+", pair: true))"],8,1.6,BODY)
    yz2=lambda x0,x1:xz(box(x0,x1,1200,1800)+" + "+box(-x1,-x0,1200,1800),900); xe=lambda a:578+7*math.sin(math.radians(a*2+20))+4*math.sin(math.radians(a*5))
    folds_=[ridge([onX(GA,x0+(x1-x0)*i/4,a0+(a1-a0)*i/4) for i in range(5)],14,3,9,True) for x0,x1,a0,a1 in ((640,652,-70,40),(662,652,130,250),(688,680,-60,60),(686,694,120,240))]
    cu=[LX(GA)]+folds_+["raise(%s, by: 4, blend: 3)"%yz2(540,594),"raise(%s, by: 3, blend: 2.4)"%yz2(700,730)]; CU=let("cuffs",cu,2)
    hide("gauntlets","Polsini di pelle",HIDE,cu+["cut("+limbX([(556,17,1471,148,144)]+[(x,a,b_,w-9,h_-9) for x,a,b_,w,h_ in GA]+[(730,12,1466,94,86)])+", pair: true), blend: 0)","cut(%s, blend: 1)"%yz2(440,576),"cut(%s, blend: 1)"%yz2(713,860)],1.5,Q("DGA",1.8),"","")
    if not ready("gauntlets"): return
    ax=("x",17,1470); la=[]
    X_=[606,628,650,672,694]
    for sg in (1,-1):
        P_=[onX(GA,x,90+sg*(17 if i%2 else -17),1.02) for i,x in enumerate(X_)]; q=[]
        for a,b_ in zip(P_,P_[1:]): q+=[a,_m((.5,a),(.5,b_))]
        n_=nearest("gauntlets",q+[P_[-1]],2.4+(1.6 if sg>0 else 0),True,ax); la.append([p for p,_ in n_]); LOW.append(dict(kind="cord",piece="glove_lace",pts=[p for p,_ in n_],d=[6]*len(n_),up=None,ups=[n for _,n in n_],closed=False,pair=True))
    wrist=nearest("gauntlets",[onX(GA,706,a,1.03) for a in range(0,360,20)],2.4,True,ax); la.append([p for p,_ in wrist]+[wrist[0][0]]); LOW.append(dict(kind="cord",piece="glove_lace",pts=[p for p,_ in wrist[::2]]+[wrist[0][0]],d=[6.4]*10,up=None,ups=[n for _,n in wrist[::2]]+[wrist[0][1]],closed=True,pair=True))
    rope("glove_lace","Lacci dei polsini",threads(la,6,True),1)
mani()
# ---- GAMBE: braghe di lana verde muschio (pieghe del veterano), fascia in vita, una toppa di pelle cucita su ogni ginocchio
exec(grab("LG=[(965,86","def gambe():")); exec(grab("    PV=PEL+[(868","    KST=((150"))
KP=soft([(100,624),(150,636),(204,620),(212,560),(200,494),(150,484),(108,498),(96,560)],22,3)
def gambe():
    TR=[limbZ(PV)+")",limbZ(LG)+", pair: true, blend: 20)"]+F_+["raise(limb(%s, d: 5), by: -1.6, blend: 2)"%f([face(0,z) for z in (1006,960,910,868,840)])]; TRL=let("tro",TR,12)
    wool("trousers","Braghe di lana",MOSS,TR+["cut(%s)"%zed(1102,1300,450),"cut(%s)"%zed(-60,91,450)],12,Q("DTR",2.8),BODY)
    WB=[(z,*sec(PEL,z)[:2],sec(PEL,z)[2]+k,sec(PEL,z)[3]+k) for z,k in ((1012,9.4),(1026,9.4),(1064,9),(1092,9),(1104,9.4))]
    wool("waist","Fascia in vita",MOSS,[limbZ(WB,0,12)+")",R_(xz(" + ".join(box(-300,300,z,z+4) for z in (1018,1026,1092,1099)),900),1.3,1.2),"cut(%s), blend: 0)"%limbZ(PEL)],1.2,Q("DW",1.7))
    hide("knees","Toppe delle ginocchia",HIDE2,[grp(TR+[R_(ALL2,4.4,1),"keep(%s, blend: 1.2)"%xz(both(KP),190,(0,-150,0))],", blend: 12"),under("tro",1.5)],.6,Q("DK",1.7),"",TRL); LINES.update(knee=KP)
    if not ready("trousers","knees"): return
    P_=KP+KP[:1]; ar=sum(a[0]*b_[1]-b_[0]*a[1] for a,b_ in zip(P_,P_[1:])); hide("knee_stitches","Cuciture delle toppe",YARN,threads(whip("knees","trousers",P_ if ar>0 else P_[::-1],step=16),4.8,True),.4,1.3)
gambe()
# ---- PIEDI: scarpa morbida di pelle arricciata in punta, gamba fasciata di lana con la corda incrociata, polsino di lupo in cima
BT=[(474,168,.6,176,192),(440,169,7.6,172,190),(400,170,14.5,160,180),(350,170,16.5,154,168),(300,171.5,15,140,152),(250,173,13.5,125,137),(205,173,15.5,113,126),(160,173,19,103,120),(120,171,21,103,126),(80,168,25,103,133),(54,168,27,102,133)]
exec(grab("    FS=[((167,44","    # punta e collo"))
def piedi():
    BC=["cut(slab(rect(900, 900), 200, on: xy, round: 0.5, at: [0, 0, -100]), blend: 1)"]; VOID=["cut("+limbZ([(520,168,-4,156,172)]+[(z,x,y,w+3,d+3) for z,x,y,w,d in LEG if 98<=z<=470])+", pair: true), blend: 0)"]
    # gamba: fascia avvolta a spirale, ogni giro copre quello sotto
    hel=[onZ(BT,z,(446-z)*360/37) for z in [452-i*37/9 for i in range(int(330/37*9))]]
    wr_=[limbZ(BT)+")","raise(limb(%s, d: 30), by: 3.4, blend: 3.4)"%f(hel)]+[ridge([onZ(BT,z,a),onZ(BT,z+5,a+26),onZ(BT,z+2,a+52)],10,2.4,6) for z,a in ((210,200),(262,20),(300,150),(338,-60),(372,80),(240,-90))]
    WR=let("wraps",[grp(wr_,", pair: true, blend: 1")])
    # scarpa
    top=lambda y:172+.16*(y-20)+4*math.sin(y/17)
    sh_=[limbZ([q for q in BT if q[0]<=300],8)+")",FOOT]+["raise(limb([[126, -92, 58], [150, -98, 74], [172, -99, 80], [200, -96, 72], [220, -88, 54]], d: [3, 9, 11, 9, 3]), by: 2.8, blend: 9)"]
    def tomaia(y,deg): a=math.radians(deg); q=min(FN,key=lambda e:abs(e[0][1]-y))[0]; return foot((q[0],y,q[2]),(math.sin(a),0,math.cos(a)))
    TO=[tomaia(y,a) for y,a in ((10,78),(-30,72),(-66,66),(-102,58),(-134,48),(-154,30),(-160,0),(-154,-30),(-134,-48),(-102,-58),(-66,-66),(-30,-72),(10,-78))]; sh_.append("raise(limb(%s, d: 9), by: 3, blend: 2.4)"%f(TO))
    for i in range(3,11):                                                    # arricciature della punta, dalla cucitura verso la suola
        a=TO[i] if i<len(TO)-2 else TO[-1]; v=_u((a[0]-168,a[1]+90,-22)); b_=_m((1,a),(17,v)); sh_.append("raise(limb(%s, d: [8, 8, 3]), by: 2.6, blend: 5)"%f([a,_m((.5,a),(.5,b_)),foot((168,-90,12),_u(_d(b_,(168,-90,12))))]))
    ys=range(-160,161,10); lip="raise(%s, by: 4, blend: 3.4)"%yzs_(pol([(y,top(y)-13) for y in ys]+[(y,top(y)+12) for y in ys][::-1]),170,300); topcut="cut(%s, blend: 2)"%yzs_(pol([(y,top(y)) for y in ys]+[(160,900),(-160,900)]),170,300)
    shoe=[grp(sh_+[lip,topcut],PR)]+BC; BOOT=let("boot",shoe,1)
    wool("shaft","Fasce di lana delle gambe",WRAP,[grp(wr_,", pair: true, blend: 1"),"cut(%s, blend: 1)"%zed(462,700,450),"cut(%s, blend: 1)"%zed(-60,140,450),"cut(boot(), blend: 0)"]+VOID,1,Q("DSH",2),BODY,BOOT)
    hide("boots","Scarpe di pelle",LEAB,shoe+VOID,1,Q("DBO",2),BODY)
    s1=sole(6); hide("soles","Suole di cuoio","#46352a",[grp(["slab(spline(%s), 13, on: xy, round: 4.5, at: [0, 0, -2.5])"%f(s1)],", pair: true"),"cut(boot(), blend: 0)"],.8,Q("DSO",1.5),"",BOOT)
    # corda incrociata: davanti si incrocia tre volte, un giro alla caviglia e uno sotto il polsino
    C1=sh(BT,7.5); rp=[]
    def hx(sg): return [(lambda p,n:(tuple(p),n))(onZ(C1,z,sg*(z-198)*180/58),_u((math.sin(math.radians(sg*(z-198)*180/58)),-math.cos(math.radians(sg*(z-198)*180/58)),0))) for z in np.linspace(192,404,74)]
    rp+=braid(hx(1),10,25,pair=True,low_n=26)+braid([(_m((1,p),(2.5,n)),n) for p,n in hx(-1)],10,25,pair=True,low_n=26)
    for z,k in ((188,2),(196,2)): rp+=braid(ringZ(C1,z,k-1,n=48),10,25,pair=True,low_n=12)
    kc=onZ(C1,193,-4); rp+=["limb(%s, d: 9.5, pair: true)"%f([(kc[0]+x,kc[1]+y,kc[2]+z) for x,y,z in l]) for l in ([(-13,-2,5),(-4,-9,6),(7,-9,0),(12,-3,-7)],[(13,-2,6),(4,-7,4),(-6,-9,-3),(-13,-5,-14),(-20,-4,-38)],[(4,-8,-2),(10,-8,-16),(15,-5,-46)])]
    rope("boot_ropes","Corda delle gambe",rp,1.2)
    CU=[(404,170,13.5,176,196),(430,169.5,9,184,203),(456,169,4.6,188,206),(474,168,1,186,203)]
    hide("cuffs","Polsini di pelo",FURC,[grp([limbZ(CU,0,14)+")"],", pair: true"),"cut(%s, blend: 1.5)"%zed(466,700,450),"cut(%s, blend: 1)"%zed(200,410,450),"cut(wraps(), blend: 0)"]+VOID,1,2,"",WR)
    wool("fur_cuff","Pelo dei polsini",FURC,fur(ringZ(CU,456,-3),L=50,w=11,rows=4,roll=26,lift=.42,seed=4,pair=True)+fur(ringZ(CU,424,-2),L=42,w=10,rows=3,roll=22,lift=.4,seed=5,pair=True),1.2,2.1)
piedi()
# ---- montaggio: come nella base, coi pezzi di questo outfit
end=src[i1:]; a_=end.index("\nP=["); b_=end.index("\n",a_+1); PP=["mannequin"]+P
exec(compile((end[:a_]+"\nP=%r"%PP+end[b_:]).replace("Outfit cacciatore, base","Outfit comune del cacciatore").replace("Compare hoods","Compare furs").replace("Quale cappuccio sta meglio","Pelo corto o folto sui bordi"),G,"exec"))
for q in os.listdir(R):
    if q.endswith(".part.txt") and q[:-9] not in PP: os.remove(os.path.join(R,q))
json.dump(LOW,open(os.path.join(R,"..","low.json"),"w")); json.dump({k:[list(map(float,p)) for p in v] for k,v in LINES.items()},open(os.path.join(R,"..","lines.json"),"w"))
if WAIT: print("MANCANO",*sorted(set(WAIT)),"(costruirli e rilanciare)")
