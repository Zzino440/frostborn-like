# Outfit dell'esploratore: sezioni della base (gen_hunter.py) per torso, maniche, cosce, piede e mano; cappello, mantella, sbuffi, risvolti e polsini nuovi.
# gen_explorer.py <project> <body.json>; di solito lo chiama build.sh
import os,sys,math,re,json,random
from pieces import *
TOOLS=os.path.dirname(os.path.abspath(__file__)); G=os.path.join(TOOLS,"gen_hunter.py")
os.environ["D"]="3"                                                          # dettaglio dei capi presi dalla base: quello con cui la forma è stata approvata
src=open(G,encoding="utf-8").read(); i0,i1=src.index("\n# ---- ACCESSORI"),src.index('\nopen(os.path.join(R,"mannequin.part.txt")')
exec(compile(src[:i0],G,"exec")); base=dict(c=list(c),s=list(s),t=list(t),b=list(b),g=list(g))      # capi base: liste e aiuti
exec(compile(src[i0:i1],G,"exec")); c,s,t,b,g=(base[k] for k in "cstbg")                            # accessori della base: aiuti (bp, STRAP, side)
Q=lambda k,v: float(os.environ.get(k,v))                                  # dettaglio dei singoli capi
WINE,WINE2,LEA,LEAD,SLATE,CORD,FURC,BONE,GOLD,ROPE,STRIPE,RIB="#64303a","#7d4049","#65493a","#43362f","#5c6d7f","#4a5f78","#978c80","#ddd0b6","#ad8d42","#ab9066","#a9b8c5","#604e45"
_part=part; P=[]; LINES={}                                                  # P = pezzi nell'ordine di montaggio, LINES = linee del taglio in mm, per il colore
def part(fn,*a,**k):                                                       # ogni voce scritta prima di un pezzo è sua
    for q in LOW: q.setdefault("piece",fn)
    P.append(fn); _part(fn,*a,**k)
wool=lambda fn,t_,col,items,bl,det,*e: part(fn,t_,"Wool",350,col,"cut then sew",items,bl,det,*e)
hide=lambda fn,t_,col,items,bl,det,*e: part(fn,t_,"Leather",950,col,"cut then sew",items,bl,det,*e)
gold=lambda fn,t_,items,bl,det,*e: part(fn,t_,"Brass",8500,GOLD,"bought",items,bl,det,*e)
bone=lambda fn,t_,items,bl,det,*e: part(fn,t_,"Bone",1900,BONE,"bought",items,bl,det,*e)
ALL2="slab(rect(2200, 2200, center: [0, 900]), 900, on: xz, round: 0.5)"
NECKCUT="cut(limb([[0, -44, 1586], [0, -48, 1660]], d: [[150, 138, 30], [172, 156, 30]]), blend: 0)"
# ---- ricami: fili a mezzo affondati nella stoffa. under = nome della superficie (let), lines = linee di punti vicino alla superficie
def thread(under,lines,d=5,sink=0,pair=False):
    q="group([\n      %s\n    ], on_surface: %s, blend: 0.3)"%(",\n      ".join("limb(%s, d: %s%s)"%(f([list(p) for p in l]),f(d),", pair: true" if pair else "") for l in lines),f(-sink)); return ["%s()"%under,q,"cut(%s(), blend: 0)"%under]
def spiral(r,turns=2.1,start=0,hand=1,n=9,r0=.12):                          # spirale nel piano, dal centro in fuori; coda che esce
    m=round(turns*n); return [(hand*r*(r0+(1-r0)*(i/m))*math.cos(start+2*math.pi*turns*i/m),r*(r0+(1-r0)*(i/m))*math.sin(start+2*math.pi*turns*i/m)) for i in range(m+1)]
def scroll(T_,r,pitch,turns=1.35,n=8):                                      # onda di riccioli lungo un bordo lungo T_ mm: lista di linee (lungo, di traverso)
    k=max(1,round(T_/pitch)); p=T_/k; o=[]
    for i in range(k):
        x=p*(i+.5); q=[(x+a,b_) for a,b_ in spiral(r,turns,math.pi*.5,1,n)]; e=q[-1]; o.append(q+[(x+p*.36,-r*.95),(x+p*.62,-r*.35)])
    return o
def along(line):                                                           # linea fitta di (punto, fuori, di traverso) -> funzione (lungo, di traverso) -> punto; seconda uscita la lunghezza
    G_=[0.]
    for a,b_ in zip(line,line[1:]): G_.append(G_[-1]+math.dist(a[0],b_[0]))
    def at(u,v,k=0):
        u=max(0,min(G_[-1]-1e-6,u)); i=next(j for j in range(len(G_)-1) if G_[j]<=u<=G_[j+1]); q=(u-G_[i])/((G_[i+1]-G_[i]) or 1); a,b_=line[i],line[i+1]; return tuple(a[0][j]*(1-q)+b_[0][j]*q+v*(a[2][j]*(1-q)+b_[2][j]*q)+k*(a[1][j]*(1-q)+b_[1][j]*q) for j in range(3))
    return at,G_[-1]
# ---- cordone intrecciato: tre capi attorno a un percorso. line = [(punto, fuori, …)] fitto
def braid(line,w=13,pitch=30,strands=3,per=6,pair=False,low_n=None):
    at,T_=along([(p,n,_u(_x(n,_u(tuple(b_-a for a,b_ in zip(line[max(0,i-1)][0],line[min(len(line)-1,i+1)][0])))))) for i,(p,n,*_) in enumerate(line)]); closed=math.dist(line[0][0],line[-1][0])<1; k=max(1,round(T_/pitch)); m=k*per; o=[]
    for j in range(strands):
        q=[]
        for i in range(m+(0 if closed else 1)):
            a=2*math.pi*(i/per+j/strands); q.append(at(T_*i/m,w*.25*math.cos(a),w*.25*math.sin(a)))
        o.append("limb(%s, d: %s%s, blend: 0.6)"%(f([list(p) for p in q+(q[:1] if closed else [])]),f(w*.56),", pair: true" if pair else ""))
    e=low_n or max(4,round(T_/34)); LOW.append(dict(kind="cord",pts=[list(at(T_*i/e,0)) for i in range(e+1)],d=[w]*(e+1),up=None,ups=[list(_u(tuple(a-b_ for a,b_ in zip(at(T_*i/e,0,1),at(T_*i/e,0))))) for i in range(e+1)],closed=closed,pair=pair)); return o
# ---- metallo e osso, disegnati di fronte (xz, verso -Y), poi girati e messi a posto
def place_(items,at_,t_,pair=False,blend=.4,outer=None):                    # outer = (giro, posto) di un gruppo attorno: serve sul braccio (faceX)
    q="group([\n      %s\n    ], at: %s, %s, blend: %s"%(",\n      ".join(items),f(list(at_)),turn(*t_),f(blend)); pr=", pair: true" if pair else ""
    return q+pr+")" if not outer else "group([%s)], at: %s, %s%s, blend: %s)"%(q,f(list(outer[1])),turn(*outer[0]),pr,f(blend))
def faceZ(S_,z,deg,k=0,spin=0):                                             # posto e giro di un pezzo disegnato di fronte (xz, verso -Y) su un tronco verticale, k mm fuori
    cx,cy,w,d=sec(S_,z); a=math.radians(deg); N=_u((math.sin(a)/w,-math.cos(a)/d,0)); p0,p1=onZ(S_,z-10,deg),onZ(S_,z+10,deg); sl=math.degrees(math.atan2((p0[0]-p1[0])*N[0]+(p0[1]-p1[1])*N[1],20))
    return dict(at_=(cx+w/2*math.sin(a)+N[0]*k,cy-d/2*math.cos(a)+N[1]*k,z),t_=(-sl,0,math.degrees(math.atan2(N[0],-N[1]))))
def faceX(S_,x,deg,k=0):                                                    # lo stesso sul braccio: lungo x il pezzo segue la svasatura, attorno sta sulla normale (deg: 0 davanti, 90 sopra)
    cy,cz,w,h_=sec(S_,x); a=math.radians(deg); N=_u((0,-math.cos(a)/w,math.sin(a)/h_)); p0,p1=onX(S_,x-10,deg),onX(S_,x+10,deg); sl=math.degrees(math.atan2((p0[1]-p1[1])*N[1]+(p0[2]-p1[2])*N[2],20))
    return dict(at_=(0,0,0),t_=(0,0,sl),outer=((-math.degrees(math.atan2(N[2],-N[1])),0,0),(x,cy-w/2*math.cos(a)+N[1]*k,cz+h_/2*math.sin(a)+N[2]*k)))
def _low(outer,**q): LOW.append(dict(q,**({"at":[0,0,0],"turn":list(q["turn"]),"group":[list(outer[0]),list(outer[1])]} if outer else {})))
def plaque(w,h_,at_,t_,pair=False,th=5,outer=None):                                    # placca d'oro incisa: cornice, nodo a due anelli, quattro borchie
    a,b_=w/2-6.5,h_/2-6.5; e=[(-w/2,-h_/2),(w/2,-h_/2),(w/2,h_/2),(-w/2,h_/2)]; _low(outer,kind="plate",shape=e,on="xz",th=th,turn=list(t_),at=list(at_),pair=pair,rim=True); y=-th/2
    knot=[[(a*.78*math.sin(u),y-.2-1.1*math.cos(2*u+ph),b_*.92*math.sin(2*u+ph)*.5+s_*b_*.42) for u in (i*2*math.pi/14 for i in range(15))] for s_,ph in ((1,0),(-1,math.pi))]; knot=[[q for q in l[:-1]]+[l[0]] for l in knot]
    ov=[(a*.42*math.cos(u),y-.4,b_*.95*math.sin(u)) for u in (i*2*math.pi/12 for i in range(12))]; ov+=ov[:1]
    return place_([xz("rect(%s, %s, corner: 3)"%(f(w),f(h_)),th,(0,0,0),1.6),xz("rect(%s, %s, corner: 3) - rect(%s, %s, corner: 2)"%(f(w-1),f(h_-1),f(w-9),f(h_-9)),2.4,(0,y-.4,0),1.2)]+["limb(%s, d: 3.1)"%f([list(p) for p in l]) for l in knot+[ov]]+["ball(%s, d: 5.2)"%f([x*(w/2-4.4),y-1,z*(h_/2-4.4)]) for x in(1,-1) for z in(1,-1)],at_,t_,pair,outer=outer)
def disc(r,at_,t_,pair=False,th=8,outer=None):                                         # disco d'osso a cerchi e la sua ghiera d'oro: (voci osso, voci oro)
    _low(outer,kind="plate",shape=[(r*math.cos(i*math.pi/6),r*math.sin(i*math.pi/6)) for i in range(12)],on="xz",th=th,turn=list(t_),at=list(at_),pair=pair,rim=True,disc=True); y=-th/2
    ci=lambda q,y_,d_: "limb(%s, d: %s)"%(f([[q*math.cos(i*math.pi/6),y_,q*math.sin(i*math.pi/6)] for i in range(12)]+[[q,y_,0]]),f(d_))
    B=[xz("circle(d: %s)"%f(r*1.72),th,(0,0,0),3)]+[ci(r*k,y-.2,d_) for k,d_ in((.66,3.2),(.44,3),(.23,3))]+["ball(%s, d: %s)"%(f([0,y-.3,0]),f(r*.2))]
    Au=[xz("circle(d: %s) - circle(d: %s)"%(f(r*2),f(r*1.62)),th*.9,(0,0,0),2),ci(r*.92,y+.2,3.4)]+["ball(%s, d: 3.4)"%f([r*.92*math.cos(i*math.pi/8),y-1,r*.92*math.sin(i*math.pi/8)]) for i in range(16)]
    return place_(B,at_,t_,pair,outer=outer),place_(Au,at_,t_,pair,outer=outer)
def stud(s_,at_,t_,pair=False,th=4,outer=None):                             # placchetta quadrata d'oro: bordo, losanga e punta in mezzo
    e=[(-s_/2,-s_/2),(s_/2,-s_/2),(s_/2,s_/2),(-s_/2,s_/2)]; _low(outer,kind="plate",shape=e,on="xz",th=th,turn=list(t_),at=list(at_),pair=pair,rim=True,stud=True); y=-th/2; q=s_*.36
    return place_([xz("rect(%s, %s, corner: 1.6)"%(f(s_),f(s_)),th,(0,0,0),1.3),"limb(%s, d: 2.2)"%f([(q,y-.2,0),(0,y-.2,q),(-q,y-.2,0),(0,y-.2,-q),(q,y-.2,0)]),"ball(%s, d: %s)"%(f([0,y-.4,0]),f(s_*.34))],at_,t_,pair,.6,outer)
def button(r,at_,t_,pair=False,outer=None):                                 # bottone tondo bombato con orlo
    _low(outer,kind="plate",shape=[(r*math.cos(i*math.pi/4+math.pi/8),r*math.sin(i*math.pi/4+math.pi/8)) for i in range(8)],on="xz",th=5,turn=list(t_),at=list(at_),pair=pair,rim=True,button=True)
    return place_([xz("circle(d: %s)"%f(r*2),4,(0,0,0),1.5),"ball([0, -1.5, 0], d: [%s, 6, %s])"%(f(r*1.3),f(r*1.3))],at_,t_,pair,.6,outer)
# Pelliccia scolpita a ciocche: un rotolo morbido e file di ciocche appuntite che si coprono come tegole. line = [(punto, fuori, verso del pelo)] fitto lungo il bordo
import random
def _u(v): l=math.sqrt(sum(a*a for a in v)) or 1; return tuple(a/l for a in v)
def _x(a,b): return (a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0])
def _m(*q): return tuple(sum(k*v[i] for k,v in q) for i in range(3))
def ringZ(S_,z,k=0,down=(0,0,-1),n=120,a0=0,a1=360):                        # giro attorno a un tronco verticale; z anche funzione dell'angolo, k = mm fuori dalla sezione
    o=[]
    for i in range(n+1):
        deg=a0+(a1-a0)*i/n; zz=z(deg) if callable(z) else z; kk=k(deg) if callable(k) else k; cx,cy,w,d=sec(S_,zz); a=math.radians(deg); N=_u((math.sin(a)/w,-math.cos(a)/d,0)); o.append(((cx+w/2*math.sin(a)+N[0]*kk,cy-d/2*math.cos(a)+N[1]*kk,zz),N,down))
    return o
def ringX(S_,x,k=0,to=(1,0,0),n=96):                                        # giro attorno al braccio
    o=[]
    for i in range(n+1):
        a=2*math.pi*i/n; xx=x(math.degrees(a)) if callable(x) else x; cy,cz,w,h=sec(S_,xx); N=_u((0,-math.cos(a)/w,math.sin(a)/h)); o.append(((xx,cy-w/2*math.cos(a)+N[1]*k,cz+h/2*math.sin(a)+N[2]*k),N,to))
    return o
def fur(line,L=38,w=11,rows=3,roll=20,lift=.45,seed=1,pair=False,step=.74,amp=1,piece=None,k=None):
    """voci per sculpt: rotolo + ciocche. L lunghezza, w spessore di una ciocca, lift quanto si aprono in fuori, k(i) = quanto lunghe in quel punto (0..1)"""
    rnd=random.Random(seed); G=[0.]
    for a,b in zip(line,line[1:]): G.append(G[-1]+math.dist(a[0],b[0]))
    T=G[-1]; closed=math.dist(line[0][0],line[-1][0])<1
    def at(u):
        u=u%T if closed else max(0,min(T-1e-6,u)); i=next(j for j in range(len(G)-1) if G[j]<=u<=G[j+1]); q=(u-G[i])/((G[i+1]-G[i]) or 1); a,b=line[i],line[i+1]; m=lambda e:_m((1-q,a[e]),(q,b[e])); return m(0),_u(m(1)),_u(m(2))
    pr=", pair: true" if pair else ""; o=[]
    q=[at(T*i/max(8,round(T/26)))[0:3] for i in range(max(8,round(T/26))+(0 if closed else 1))]; pts=[_m((1,P),(roll*.18,N),(roll*.3,D)) for P,N,D in q]; pts+=pts[:1] if closed else []
    o.append("limb(%s, d: %s%s, blend: 3)"%(f(pts),f(roll),pr))
    for r in range(rows):                                                   # dalla fila più bassa alla più alta, che copre le radici
        n=max(6,round(T/(w*step))); h=(rows-1-r)/max(1,rows-1)
        for i in range(n):
            P,N,D=at(T*(i+.5*(r%2)+rnd.uniform(-.28,.28))/n); X=_u(_x(N,D)); s=(k(P) if k else 1); l=L*s*rnd.uniform(.72,1.12)*(1-.12*r); d=w*rnd.uniform(.78,1.18)*(.55+.45*s); sw=rnd.uniform(-.34,.34)*amp; up=lift*(.55+.45*(r+1)/rows)+rnd.uniform(-.1,.12); c=rnd.uniform(-.10,.16)
            A=_m((1,P),(roll*(.05+.42*h),D),(roll*(.12+.10*r),N)); F=_u(_m((1,D),(up,N),(sw,X)))
            p=[A,_m((1,A),(l*.36,F),(l*.10,N)),_m((1,A),(l*.70,F),(l*.05,N),(sw*l*.10,X)),_m((1,A),(l,F),(-l*c,N),(sw*l*.22,X))]
            o.append("limb(%s, d: %s%s)"%(f(p),f([d*.8,d,d*.66,1.4]),pr))
    if piece is not None or True: LOW.append(dict(kind="fur",line=[[list(map(float,v)) for v in at(T*i/max(8,round(T/12)))] for i in range(max(8,round(T/12))+(0 if closed else 1))],closed=closed,pair=pair,L=L,roll=roll,lift=lift,**({"piece":piece} if piece else {})))
    return o
# ---- SEZIONI COMUNI dei capi nuovi: (posizione, centro a, centro b, misura a, misura b). Chi sta sopra toglie chi sta sotto con le superfici di let(...)
COATX=[(738,0,-51,566,354),(800,0,-50,528,338),(860,0,-50,496,324),(960,0,-39,446,304),(1040,0,-49,404,280)]+[q for q in COAT if q[0]>=1120]
COATS=[limbZ(COATX)+")",c[1],c[2]]                                        # superficie esterna della giacca, senza pieghe
HALFX=[(196,-5,1455,214,224),(214,1,1455,214,224),(236,8,1462,198,208),(262,19,1475,180,178),(290,26,1482,174,159),(320,22,1482,176,156),(348,16,1481,182,156)]   # mezza manica
LEG2=[(965,86,-38,152,198),(900,99,-45,206,218),(800,115,-53,216,216),(700,129,-50,206,218),(620,141,-42,186,196),(585,147,-38,186,194),(550,152,-32,196,204),(522,157,-24,200,208),(502,161,-14,188,198),(485,165,-5,164,178)]+[q for q in LEG if q[0]<=470]
CUX=[(330,171,17.5,222,242),(352,171,17,215,235),(372,171,16.5,208,228),(400,171,15,199,218),(430,170,8.5,189,209),(456,169.5,4.5,184,202),(480,169.3,3.2,181,198)]          # risvolto degli stivali
CUZ=lambda deg:352+42*math.sin(math.radians(deg)/2)**2                      # orlo del risvolto: punta davanti
GAU=[(572,17,1471,162,160),(590,17,1471,156,153),(620,18,1471,139,135),(650,19,1471,122,118),(680,18,1470,108,102),(706,15,1468,98,92),(718,14,1467,95,88)]                  # polsino svasato dei guanti
MANT=[(1420,0,-32,476,290),(1476,0,-20,454,258),(1520,0,-20,374,218),(1556,0,-28,266,196),(1576,0,-34,214,190),(1594,0,-40,190,178)]                                   # mantella, fuori
HAT=[(1536,0,-34,276,272),(1580,0,-36,258,256),(1640,0,-37,236,246),(1700,0,-39,226,250),(1760,0,-39,226,256),(1810,0,-35,210,240),(1846,0,-28,174,200),(1868,0,-20,126,146),(1880,0,-16,70,84)]     # cappello
HEMZ=lambda deg:1546+34*math.sin(math.radians(deg))**2                      # orlo del cappello: più alto sopra le spalle
OPEN=[(0,1782),(30,1772),(56,1744),(72,1700),(76,1650),(74,1600),(70,1540),(68,1480)]                                                                                  # apertura sul viso, mezza, da davanti
FR=lambda sh,y=-48,r=.5:xz(sh,400,(0,y-198,0),r); BK=lambda sh,y=-48,r=.5:xz(sh,400,(0,y+198,0),r)   # sagoma vista da davanti, da dietro
# ---- PELO: ciocche scolpite lungo un bordo, e la voce "fur" da cui il gioco lo rifà a frange (fur_cards.py)
def fur(line,L=38,w=11,rows=3,roll=20,lift=.45,seed=1,pair=False,step=.74,amp=1,piece=None,k=None):
    """voci per sculpt: rotolo morbido sotto e file di ciocche appuntite che si coprono dall'alto in basso e si chiudono a ciuffi di 2-4, fino a nascondere il rotolo. L lunghezza, w spessore di una ciocca, lift quanto si aprono in fuori, k(punto) = quanto lunghe lì (1 = intere)"""
    rnd=random.Random(seed); G=[0.]
    for a,b in zip(line,line[1:]): G.append(G[-1]+math.dist(a[0],b[0]))
    T=G[-1]; closed=math.dist(line[0][0],line[-1][0])<1
    def at(u):
        u=u%T if closed else max(0,min(T-1e-6,u)); i=next(j for j in range(len(G)-1) if G[j]<=u<=G[j+1]); q=(u-G[i])/((G[i+1]-G[i]) or 1); a,b=line[i],line[i+1]; m=lambda e:_m((1-q,a[e]),(q,b[e])); return m(0),_u(m(1)),_u(m(2))
    pr=", pair: true" if pair else ""; o=[]; m=max(8,round(T/26))
    e0=0 if closed else min(9,T*.05); pts=[_m((1,P),(roll*.02,N),(roll*.12,D)) for P,N,D in (at(e0+(T-2*e0)*i/m) for i in range(m+(0 if closed else 1)))]; pts+=pts[:1] if closed else []; o.append("limb(%s, d: %s%s, blend: 3)"%(f(pts),f(roll*.86) if closed else f([roll*.45]+[roll*.86]*(len(pts)-2)+[roll*.45]),pr))
    for r in range(rows+1):                                                 # dalla fila più bassa a quella in cima; l'ultimo giro sono ciuffetti sottili sparsi
        thin=r==rows; n=max(6,round(T/(w*step)*(.45 if thin else 1))); left=0
        for i in range(n):
            if not left: left=size=rnd.choice((2,3,3,4)); mid=T*(i+(size-1)/2+.5*(r%2))/n
            left-=1; u=T*(i+.5*(r%2)+rnd.uniform(-.25,.25))/n; P,N,D=at(u); X=_u(_x(N,D)); tg=_m((1,at(u+2)[0]),(-1,at(u-2)[0])); X=X if sum(a*b for a,b in zip(X,tg))>0 else _m((-1,X))
            q=rnd.random() if thin else max(0,min(1,r/max(1,rows-1)+rnd.uniform(-.2,.2))); s=k(P) if k else 1; l=L*s*rnd.uniform(.74,1.1)*(1-.16*q)*(1.06 if thin else 1); d=w*rnd.uniform(.72,1.12)*(.6+.4*s)*(.55 if thin else 1)
            sw=((mid-u)/l*rnd.uniform(.5,.95)+rnd.uniform(-.14,.14))*amp; up=lift*(.5+.75*q)+rnd.uniform(-.1,.14); c=rnd.uniform(-.06,.2)
            A=_m((1,P),(roll*(.42-.86*q),D),(roll*(.12-.10*q),N)); F0=_u(_m((1,D),(up+.55,N),(sw*.3,X))); F1=_u(_m((1,D),(up,N),(sw,X)))
            p=[A,_m((1,A),(l*.36,F0)),_m((1,A),(l*.2,F0),(l*.48,F1)),_m((1,A),(l*.2,F0),(l*.82,F1),(-l*c,N),(sw*l*.12,X))]
            o.append("limb(%s, d: %s%s)"%(f(p),f([d*.34,d,d*.66,1.2]),pr))
    LOW.append(dict(kind="fur",line=[[list(map(float,v)) for v in at(T*i/max(8,round(T/12)))] for i in range(max(8,round(T/12))+(0 if closed else 1))],closed=closed,pair=pair,L=L,roll=roll,lift=lift,**({"piece":piece} if piece else {})))
    return o
# ---- GIACCA: cuoio scuro fino a metà coscia, gonna a pieghe morbide, spacco davanti e dietro
FOLD=[(25,11,44),(47,14,50),(70,10,44),(93,14,50),(118,10,44),(142,14,50),(165,9,40),(-27,13,46),(-50,10,46),(-73,14,50),(-97,10,44),(-121,14,50),(-145,10,44),(-167,11,42)]      # angolo, mm in fuori, larghezza
folds=[]
for i,(deg,by,w) in enumerate(FOLD):
    h_=958+24*(i%3); folds.append("raise(limb(%s, d: %s), by: %s, blend: 30)"%(f([onZ(COATX,h_+56,deg*.95,.9),onZ(COATX,h_-40,deg*.97),onZ(COATX,850,deg),onZ(COATX,730,deg*1.01)]),f([6,w*.4,w*.8,w]),f(by)))
for s_ in (1,-1):                                                          # pieghe sopra la cintura, tirate verso i fianchi
    for z0,z1,a0,a1 in ((1212,1168,22,96),(1240,1196,60,140),(1206,1172,120,172)): folds.append(ridge([onZ(COATX,z0,s_*a0),onZ(COATX,(z0+z1)/2,s_*(a0+a1)/2),onZ(COATX,z1,s_*a1)],24,3.8,22))
CTX=COATS+folds; COAT_=let("coat",CTX)
SLIT=[(-5,1080),(5,1080),(31,690),(-31,690)]; VENT=[(0,908),(-17,690),(17,690)]
SK=[(700,0,-51,540,326)]+[(z,a,b_,w-29,d-31) for z,a,b_,w,d in COATX if z<=860]+[(940,0,-42,396,246),(985,0,-42,330,200),(1010,0,-44,260,140)]
hide("coat","Giacca",LEAD,CTX+["cut("+limbZ(SK)+"), blend: 3)","cut("+limbZ(TRO)+"), blend: 3)","cut("+limbZ(LEG2[:3],4)+", pair: true), blend: 3)",NECKCUT,"cut(%s)"%FR(pol(SLIT)),"cut(%s)"%BK(pol(VENT)),
  "cut("+limbX([(158,-8,1458,166,180)]+SLEEVE[:5],3)+", pair: true), blend: 1)","cut(%s)"%xz(box(-450,450,538,738),900)],14,Q("DC",3),BODY)
# bordi vinaccia: striscia coi bottoni sopra la cintura, i due bordi dello spacco e la fascia sopra il pelo dell'orlo
SU=[(-23,1160),(23,1160),(23,1330),(-23,1330)]; SL_=[(6,1078),(42,1078),(68,738),(33,738)]; HB=(757,793)
def trimmed(k): return [R_(ALL2,k,1)]
front_=pol(SU)+" + "+both(SL_); hb="%s - %s"%(box(-450,450,*HB),pol([(-60,900),(60,900),(60,700),(-60,700)]))
hbb="%s - %s"%(box(-450,450,*HB),pol([(-18,900),(18,900),(18,700),(-18,700)]))
regs=lambda g_:grp([FR(g_(front_)),FR(g_(hb)),BK(g_(hbb))],", blend: 0")
wool("trim","Bordi",WINE,[grp(CTX+[R_(ALL2,3.4,1),R_(grp([FR(ring(pol(SU),5)+" + "+ring(pol(SL_),5)+" + "+ring(pol(mir(SL_)),5)),xz(box(-450,450,HB[0],HB[0]+5)+" + "+box(-450,450,HB[1]-5,HB[1]),900)]),1.6,2),"keep(%s, blend: 0)"%regs(lambda q:q)],", blend: 14"),"cut(coat(), blend: 0)","cut(%s, blend: 0)"%FR(pol(SLIT)),"cut(%s, blend: 0)"%BK(pol(VENT))],.5,2,"",COAT_)
def look(under,lines,side=-1,d=4.4):                                       # ricamo disegnato di fronte (x, z): si posa sulla superficie guardando da davanti (-1) o da dietro (1)
    return ["group([\n      %s\n    ], on_surface: 0, toward: [0, %d, 0], blend: 0.4)"%(",\n      ".join("limb(%s, d: %s)"%(f([(x,side*400,z) for x,z in l]),f(d)) for l in lines),-side)]
def scroll2(line,r,pitch,turns=1.35,n=8,flip=1):                           # onda di riccioli lungo una linea (x, z)
    at,T_=along([((x,0,z),(0,-1,0),None) if False else ((x,0,z),(0,-1,0),(0,0,1)) for x,z in line]); G_=[0.]
    for a,b_ in zip(line,line[1:]): G_.append(G_[-1]+math.dist(a,b_))
    def P2(u,v):
        u=max(0,min(G_[-1]-1e-6,u)); i=next(j for j in range(len(G_)-1) if G_[j]<=u<=G_[j+1]); a,b_=line[i],line[i+1]; l=G_[i+1]-G_[i]; q=(u-G_[i])/l; tx,tz=(b_[0]-a[0])/l,(b_[1]-a[1])/l; return (a[0]+(b_[0]-a[0])*q-tz*v,a[1]+(b_[1]-a[1])*q+tx*v)
    return [[P2(u,v*flip) for u,v in l] for l in scroll(G_[-1],r,pitch,turns,n)]
TRIMS=let("trim",CTX+[R_(ALL2,3.4,1)])
em=scroll2([(24.5,1058),(51,744+56)],9,33)+scroll2([(-24.5,1058),(-51,744+56)],9,33,flip=-1)+[[(x,1166),(x,1240),(x,1326)] for x in (-15,15)]
def hemk(deg): return sum(by*(lambda u:u*u*(3-2*u))(max(0,min(1,1-(abs((deg-a*1.01+180)%360-180)*4-w/2)/30))) for a,by,w in FOLD)
fur_=lambda fn,t_,it,det=2.2: wool(fn,t_,FURC,it,1.2,det)
hemf=lambda a0,a1,sd:fur(ringZ(COATX,744,lambda d:hemk(d)-3,n=80,a0=a0,a1=a1),L=54,w=11,rows=3,roll=25,seed=sd)
fur_("fur_hem","Pelo dell'orlo",hemf(6.5,176.6,1)+hemf(183.4,353.5,2),2)

# ---- MANICHE: trapunta a rombi ardesia fino al gomito, fascia vinaccia, avambraccio di cuoio
quilt=[]
for j in range(6):
    for q in (1,-1): quilt.append("limb(%s, d: 7, pair: true)"%f([onX(SLEEVE,x,30+j*60+q*60*(x-340)/46,1.06) for x in range(340,493,16)]))
wool("sleeves","Maniche trapuntate",SLATE,[s[0],"raise(%s, by: 5, blend: 6)"%xz(box(334,482,1300,1660)+" + "+box(-482,-334,1300,1660),900),"cut([\n      %s\n    ], on_surface: 0, blend: 4)"%",\n      ".join(quilt)]+[i for i in s if i.startswith("cut(")],8,Q("DS",2.4),BODY)
ARMS=let("sleeve",[s[0],"raise(%s, by: 5, blend: 6)"%xz(box(334,482,1300,1660)+" + "+box(-482,-334,1300,1660),900)],8)
two=lambda a,b_:box(a,b_,1300,1660)+" + "+box(-b_,-a,1300,1660)
arm=lambda k,regs_,ribs=():grp([s[0],R_(ALL2,k,1)]+([R_(xz(" + ".join(two(a,b_) for a,b_ in ribs),900),1.7,1.6)] if ribs else [])+["keep(%s, blend: 0)"%xz(" + ".join(two(a,b_) for a,b_ in regs_),900)],", blend: 8")
hide("forearm","Avambracci",LEA,[arm(3.4,[(505,717)],[(505,511),(552,558),(600,606),(660,666),(711,717)]),"cut(sleeve(), blend: 0)"],.5,1.8,"",ARMS)
# ---- MEZZE MANICHE: cuoio, due fasce tessute, pelo sul bordo
HS="limb(%s, d: %s, pair: true)"%(f([(x,a,b_) for x,a,b_,_,_ in HALFX]),f([(18,w,h_) for *_,w,h_ in HALFX])); HALF_=let("half",[HS])
AH=[onX(HALFX,226,g*10,.985) for g in range(37)]                             # cucitura in rilievo dove la mezza manica entra nella giacca
hide("half","Mezze maniche",LEA,[HS,"cut("+limbX(SLEEVE[:9],2)+", pair: true), blend: 0)","cut(%s, blend: 0)"%xz(two(100,226)+" + "+two(349,600),900),"limb(%s, d: 11, pair: true, blend: 3)"%f([list(p) for p in AH])],1.5,2)
hb_=lambda k,a,b_,ribs:grp([HS,R_(ALL2,k,1),R_(xz(" + ".join(two(*q) for q in ribs),900),1.5,1.5),"keep(%s, blend: 0)"%xz(two(a,b_),900)],", blend: 0")
wool("bands_wine","Fasce vinaccia",WINE,[hb_(2.8,298,326,[(298,303),(310,314),(321,326)]),arm(4.6,[(482,503)],[(482,486),(490.5,494.5),(499,503)]),"cut(half(), blend: 0)","cut(sleeve(), blend: 0)"],.4,1.6,"",HALF_+ARMS)
wool("bands_slate","Fasce ardesia",SLATE,[hb_(2.8,266,292,[(266,271),(287,292)]),"cut(half(), blend: 0)","cut(coat(), blend: 0)"],.4,1.6,"",HALF_+COAT_)
fur_("fur_half","Pelo delle mezze maniche",fur(ringX(HALFX,344,-3),L=42,w=9.5,rows=3,roll=21,seed=2,pair=True),1.8)

# ---- MANTELLA: lana di sbieco, appuntata sulla spalla sinistra; punta sul petto a destra, punta lunga dietro
EF=[(-272,1560),(-266,1494),(-246,1434),(-212,1380),(-150,1320),(-88,1268),(-64,1254),(-38,1264),(10,1298),(84,1356),(140,1402),(184,1446),(210,1500),(216,1560)]
EB=[(-272,1560),(-266,1494),(-244,1428),(-202,1358),(-120,1236),(-38,1106),(-16,1084),(8,1104),(86,1232),(158,1352),(196,1430),(212,1500),(216,1560)]
MF,MB=([q[0]]+q+[(q[-1][0],1700),(q[0][0],1700)] for q in (EF,EB))
fz=lambda *q:[(x,-400,z) for x,z in q]
drape=lambda pts,w,by,side=-1:"group([limb(%s, d: %s)], on_surface: %s, toward: [0, %d, 0], blend: %s)"%(f([(x,side*400,z) for x,z in pts]),f([4]+[w]*(len(pts)-2)+[4]),f(-w/2+by),-side,f(w*.9))
MANTS_=COATS+["limb([[150, -6, 1456], [200, -1, 1455], [240, 2, 1454], [276, 3, 1453]], d: [[20, 214, 222], [20, 226, 234], [20, 232, 240], [14, 228, 236]], pair: true, blend: 8)","raise(%s, by: 10, blend: 1)"%ALL2,limbZ(MANT[3:])+", blend: 16)"]
PIN=(112,1462)
DF=[([PIN,(40,1458),(-60,1452),(-150,1470),(-222,1500)],26,8),([PIN,(30,1428),(-70,1404),(-160,1408),(-232,1440)],28,9),([PIN,(30,1398),(-50,1358),(-130,1346),(-196,1380)],28,9),([PIN,(48,1384),(-14,1332),(-76,1302),(-128,1318)],24,7),([PIN,(140,1484),(176,1512)],20,6),([PIN,(152,1462),(186,1476)],18,5)]
DB=[([(-226,1490),(-120,1420),(-4,1392),(110,1424),(200,1486)],26,7),([(-214,1430),(-110,1330),(-10,1284),(90,1330),(186,1424)],28,9),([(-150,1310),(-74,1222),(-14,1180),(44,1218),(118,1306)],26,8)]
cowl=lambda rx,ry,z,dz,d,ph=0:"limb(%s, d: %s, blend: 10)"%(f([(rx*math.sin(a),-35-ry*math.cos(a),z-dz*math.cos(a)+3*math.sin(2*a+ph)) for a in (i*2*math.pi/14 for i in range(15))]),f([d*(1+.12*math.sin(3*i+ph)) for i in range(14)]+[d*(1+.12*math.sin(ph))]))
MBODY=MANTS_+[drape(*q) for q in DF]+[drape(*q,1) for q in DB]+[cowl(98,86,1550,9,34,1),cowl(82,74,1572,8,30,2.2),"raise(%s, by: 15, blend: 44)"%BK(box(-130,110,1030,1172))]
edges_=lambda w0,w1:grp([S_("offset(%s, %s) - offset(%s, %s)"%(pol(M_),f(-w0),pol(M_),f(-w1))) for S_,M_ in ((FR,MF),(BK,MB))])
wool("mantle","Mantella",WINE,[grp(MBODY+[R_(edges_(-4,36),2,2.6),R_(grp([edges_(-5,5),edges_(30,37)]),1.7,2.4),"keep(%s, blend: 0)"%grp([FR(pol(MF)),BK(pol(MB))])],", blend: 10"),"cut(coat(), blend: 0)","cut(half(), blend: 0)",NECKCUT],.5,Q("DM",2.4),"",COAT_+HALF_)
MANTL=let("mantle",MBODY+[R_(edges_(-30,36),2,1.4)],10)
def inner(E_,x0,x1,d=18):                                                # linea a d mm dal bordo, senza i cappi che farebbe nelle punte
    q=[]
    for a,b_ in zip(E_,E_[1:]): n=max(1,round(math.dist(a,b_)/6)); q+=[(a[0]+(b_[0]-a[0])*k/n,a[1]+(b_[1]-a[1])*k/n) for k in range(n)]
    o=[p for p in off(q,d) if x0<=p[0]<=x1 and min(math.dist(p,e) for e in q)>d-.6]; r=[o[0]]
    for p in o[1:]:
        if math.dist(p,r[-1])>5: r.append(p)
    return r
def fringe(E_,side,x0,x1,L=20,step=8.5):                                   # sfilacciatura dell'orlo: fili corti che escono dal bordo
    rnd=random.Random(7); G_=[0.]; o=[]
    for a,b_ in zip(E_,E_[1:]): G_.append(G_[-1]+math.dist(a,b_))
    for i in range(int(G_[-1]/step)):
        u=(i+.5)*step; j=next(k for k in range(len(G_)-1) if G_[k]<=u<=G_[k+1]); a,b_=E_[j],E_[j+1]; l=G_[j+1]-G_[j]; q=(u-G_[j])/l; x,z=a[0]+(b_[0]-a[0])*q,a[1]+(b_[1]-a[1])*q; nx,nz=(b_[1]-a[1])/l,-(b_[0]-a[0])/l; k=rnd.uniform(.7,1.15)*L; sw=rnd.uniform(-3,3)
        if x0<=x<=x1: o.append([(x-nx*4,z-nz*4),(x+nx*k*.5+sw*.3,z+nz*k*.5),(x+nx*k+sw,z+nz*k-2)])
    return ["group([\n      %s\n    ], on_surface: -1, toward: [0, %d, 0], blend: 0.5)"%(",\n      ".join("limb(%s, d: [5.5, 5.5, 3])"%f([(x,side*400,z) for x,z in l]) for l in o),-side)]

# ---- CINTURONE alto tra due cordoni intrecciati, placche d'oro, allacciatura davanti
WAIST[:]=[math.hypot(*(lambda a:(180.5*math.sin(a),2+127.3*math.cos(a)))(math.atan2(math.sin(math.radians(i*360/28))/180.5,math.cos(math.radians(i*360/28))/127.3)))+3 for i in range(28)]
BH=66; plane=lambda k,h_,dz=0,rd=3:"slab(spline(%s), %s, on: xy, round: %s, at: %s, turn: [%s deg, 0, 0])"%(f([wr(i*360/28,k) for i in range(28)]),f(h_),f(rd),f((0,-55-dz*math.sin(math.radians(TILT)),BZ+dz*math.cos(math.radians(TILT)))),f(TILT))
lowring((0,-55,BZ),BH,(TILT,0,0),24,300,False)
hide("belt","Cinturone",LEA,[plane(7,BH,0,4),"raise(%s, by: 2, blend: 1.2)"%plane(40,8,BH/2-6,.5),"raise(%s, by: 2, blend: 1.2)"%plane(40,8,-BH/2+6,.5),"cut(coat(), blend: 0)"],2,1.8,"",COAT_)
cordl=lambda dz,k:[(lambda p:(p,_u((p[0],p[1]+55,0))))(bp(i*360/80,k,dz)[0]) for i in range(81)]
wool("cords","Cordoni",CORD,braid(cordl(BH/2+5,7),16,32)+braid(cordl(-BH/2-5,8),16,32)+
  ["limb(%s, d: 5.4)"%f([bp(a,12.5,z)[0] for a,z in q]) for q in ([(-7,24),(7,8)],[(7,24),(-7,8)],[(-7,8),(7,-8)],[(7,8),(-7,-8)],[(-7,-8),(7,-24)],[(7,-8),(-7,-24)])],.5,1.3)
gold("plaques","Placche",[plaque(44,60,bp(d,11)[0],(TILT,0,bp(d,11)[1])) for d in (32,-32,68,-68,142,-142)]+[button(4.2,bp(a,11)[0],(TILT,0,bp(a,11)[1])) if False else "ball(%s, d: 8)"%f(bp(a,10.5,z)[0]) for a in (-8.5,8.5) for z in (24,8,-8,-24)],.4,.8)
gold("buttons","Bottoni",[button(9,(0,front(0,z,COATX)[1]-5.5,z),(-3,0,0)) for z in (1180,1216,1252)],.4,.8)

# ---- MATASSA di corda sul fianco sinistro
fz_=faceZ(COATX,1022,51,17); tilt=(-13,0,fz_["t_"][2])
def loops():
    o=[]
    for i,(rx,rz,y,sx) in enumerate(((30,62,-2,0),(35,69,-10,3),(27,57,-17,-2))):
        l=[((sx+rx*math.sin(a)*(1-.18*math.cos(a)),y+3*math.sin(2*a+i),-6-rz*.98+rz*(1-math.cos(a)) if False else -rz*math.cos(a)+62-rz*0-4*i),(0,-1,0)) for a in (k*2*math.pi/40 for k in range(41))]
        n0=len(LOW); o+=braid(l,11,25); LOW[n0:]=[dict(q,at=list(fz_["at_"]),turn=list(tilt)) for q in LOW[n0:]]
    q=[(-9,-12,74),(-14,-21,30),(-10,-25,-20),(-15,-22,-58)]; l=[(_m(((1-u)**3,q[0]),(3*u*(1-u)**2,q[1]),(3*u*u*(1-u),q[2]),(u**3,q[3])),(0,-1,0)) for u in (k/18 for k in range(19))]
    n0=len(LOW); o+=braid(l,10,23); LOW[n0:]=[dict(q_,at=list(fz_["at_"]),turn=list(tilt)) for q_ in LOW[n0:]]
    for k in range(4): o.append("limb(%s, d: 8.5)"%f([(-17,-8,100-7*k),(-8,-24,102-7*k),(8,-24,102-7*k),(17,-8,100-7*k),(6,6,100-7*k),(-6,6,100-7*k),(-17,-8,100-7*k)]))   # giri che stringono i cappi
    return o
wool("rope","Matassa di corda",ROPE,[place_(loops()+["ball([-15, -22, -60], d: 14)","limb([[0, -14, 96], [1, -20, 112], [0, 2, 132], [0, 14, 118]], d: 8)"],blend=.6,at_=fz_["at_"],t_=tilt)],.5,1.4)
# ---- RICAMI appoggiati sui capi costruiti: i punti si proiettano sullo STL del pezzo che sta sotto (quello appena costruito accanto a project/, sennò quello approvato in SCULPT), così il filo non deve ricalcolare tutta la superficie
import numpy as np
_ST={}; _FA={}; SCULPT=os.path.join(TOOLS,"../../art/wear_bases/hunter/explorer/sculpt")
def built(name):                                                            # vertici, normali e griglia del pezzo costruito
    if name not in _ST:
        p=os.path.join(R,"..",name+".stl"); d=open(p if os.path.exists(p) else os.path.join(SCULPT,name+".stl"),"rb").read(); n=int.from_bytes(d[80:84],"little"); T=np.frombuffer(d[84:],dtype=np.dtype([("n","<f4",3),("v","<f4",(3,3)),("a","<u2")]),count=n)["v"].astype(float)
        V,ix=np.unique(np.round(T.reshape(-1,3),3),axis=0,return_inverse=True); F=ix.reshape(-1,3); fn=np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0]); N=np.zeros_like(V)
        for k in range(3): np.add.at(N,F[:,k],fn)
        _ST[name]=(V,N/np.linalg.norm(N,axis=1,keepdims=True).clip(1e-9),{}); _FA[name]=F
    return _ST[name]
def _grid(name,key,P,sel,c):                                                # celle di c mm -> indici
    G=built(name)[2]
    if key not in G:
        g={}
        for i,k in zip(sel,map(tuple,np.floor(P[sel]/c).astype(int))): g.setdefault(k,[]).append(i)
        G[key]=g
    return G[key]
def _near(g,p,c):
    from itertools import product
    k=[int(math.floor(v/c)) for v in p]
    for r in range(1,9):
        o=[i for q in product(range(-r,r+1),repeat=len(p)) for i in g.get(tuple(a+b_ for a,b_ in zip(k,q)),())]
        if o: return np.array(o)
    raise ValueError("nessuna superficie vicino a %s"%(p,))
def seen_from(name,side,pts,k=0,normal=False):                              # punti (x, z) visti da davanti (-1) o da dietro (1): punto esatto sulla faccia, k mm in fuori
    V,N,G=built(name)
    if "tri" not in G:
        F=_FA[name]; A=V[F]; fn=np.cross(A[:,1]-A[:,0],A[:,2]-A[:,0]); G["tri"]=(A,N[F],fn[:,1],A[:,:,0].min(1),A[:,:,0].max(1),A[:,:,2].min(1),A[:,:,2].max(1))
    A,NF,ny,x0,x1,z0,z1=G["tri"]; o=[]
    for x,z in pts:
        best=None
        for dx,dz in ((0,0),(.7,.3),(-.6,.5),(.4,-.8),(2,1),(-2,-1),(4,0),(-4,0),(0,4),(0,-4)):   # se cade in una fessura si guarda appena accanto
            m=np.nonzero((x0<=x+dx)&(x1>=x+dx)&(z0<=z+dz)&(z1>=z+dz)&(ny*side>0))[0]
            for i in m:
                a,b_,c_=A[i]; d=(b_[0]-a[0])*(c_[2]-a[2])-(c_[0]-a[0])*(b_[2]-a[2])
                if abs(d)<1e-9: continue
                u=((x+dx-a[0])*(c_[2]-a[2])-(c_[0]-a[0])*(z+dz-a[2]))/d; v=((b_[0]-a[0])*(z+dz-a[2])-(x+dx-a[0])*(b_[2]-a[2]))/d
                if u<-1e-6 or v<-1e-6 or u+v>1+1e-6: continue
                y=a[1]+u*(b_[1]-a[1])+v*(c_[1]-a[1])
                if best is None or y*side>best[0]*side: n=NF[i][0]*(1-u-v)+NF[i][1]*u+NF[i][2]*v; best=(y,n/np.linalg.norm(n))
            if best is not None: break
        if best is None: raise ValueError("%s: niente superficie a x %.0f z %.0f"%(name,x,z))
        y,n=best; p=[x+n[0]*k,y+n[1]*k,z+n[2]*k]; o.append((p,n.tolist()) if normal else p)
    return o
def nearest(name,pts,k=0,normal=False,axis=None):                           # punto più vicino della superficie; axis = (x, y) o (y, z) dell'asse verticale o del braccio: solo la faccia di fuori
    V,N,_=built(name); m=np.ones(len(V),bool)
    if axis: ij=[0,1] if axis[0]=="z" else [1,2]; r_=V[:,ij]-np.array(axis[1:3]); m=(r_*N[:,ij]).sum(1)>.25*np.linalg.norm(r_,axis=1)
    g=_grid(name,("3d",axis),V,np.nonzero(m)[0],7.); o=[]
    for p in pts:
        i=_near(g,p,7.); i=i[np.argmin(((V[i]-p)**2).sum(1))]; q=np.array(p)-np.dot(np.array(p)-V[i],N[i])*N[i]+N[i]*k; o.append((q.tolist(),N[i].tolist()) if normal else q.tolist())
    return o
def threads(lines,d=4.4,pair=False): return ["limb(%s, d: %s%s)"%(f([list(p) for p in l]),f(d),", pair: true" if pair else "") for l in lines]
def facing(n,spin=0): return (-math.degrees(math.asin(max(-1,min(1,n[2])))),0,math.degrees(math.atan2(n[0],-n[1])))    # giro di un pezzo disegnato di fronte perché guardi lungo n
fr_=lambda n,ls,side=-1,k=.4:[seen_from(n,side,l,k) for l in ls]
hemr=[]
for a0,a1 in ((14,175.4),(184.6,346)):
    at,T_=along(ringZ(COATX,sum(HB)/2,6,(0,0,1),n=80,a0=a0,a1=a1)); hemr+=[nearest("trim",[at(u,v) for u,v in l],.4,axis=("z",0,-50)) for l in scroll(T_,9,36)]
wool("emb_coat","Ricami della giacca",BONE,threads(fr_("trim",em)+hemr),.4,1.2)
ml=[fr_("mantle",scroll2(inner(EF,-205,176),9,34)),fr_("mantle",scroll2(inner(EB,-205,176),9,34),1)]
wool("emb_mantle","Ricami della mantella",BONE,threads(ml[0]+ml[1]),.4,1.2)
# cuciture della giacca: davanti e dietro, sopra e sotto il cinturone
def bez(q,n=28): return [tuple(sum(c_*p[i] for c_,p in zip(((1-u)**3,3*u*(1-u)**2,3*u*u*(1-u),u**3),q)) for i in (0,1)) for u in (k/n for k in range(n+1))]
SF=[[(158,1420),(150,1340),(120,1240),(117,1122)],[(92,1100),(106,980),(136,880),(150,792)]]; SB=[[(158,1400),(146,1320),(118,1230),(112,1122)],[(62,1100),(80,980),(98,880),(108,792)]]
hide("seams","Cuciture",LEA,threads(fr_("coat",[[(s_*x,z) for x,z in bez(q)] for q in SF for s_ in (1,-1)],-1,.5)+fr_("coat",[[(s_*x,z) for x,z in bez(q)] for q in SB for s_ in (1,-1)],1,.5),4.6),.4,1.4)
def fringe(E_,side,x0,x1,L=18,step=5.6):                                   # sfilacciatura: fili corti che escono dal bordo
    rnd=random.Random(7); q=[]; o=[]
    for a,b_ in zip(E_,E_[1:]): n=max(1,round(math.dist(a,b_)/2)); q+=[(a[0]+(b_[0]-a[0])*k/n,a[1]+(b_[1]-a[1])*k/n,(b_[0]-a[0])/math.dist(a,b_),(b_[1]-a[1])/math.dist(a,b_)) for k in range(n)]
    q=[p for p in q if x0<=p[0]<=x1]; run=0; last=q[0]; pick=[q[0]]
    for p in q[1:]:
        run+=math.dist(p[:2],last[:2]); last=p
        if run>=step: pick.append(p); run=0
    root=seen_from("mantle",side,[(x-tz*6,z+tx*6) for x,z,tx,tz in pick]); tips=[]
    for (x,z,tx,tz),r0 in zip(pick,root):
        k=rnd.uniform(.72,1.15)*L; sw=rnd.uniform(-3.5,3.5); o.append([r0,[x+tz*k*.45+sw*.3,r0[1]-side*1.5,z-tx*k*.45],[x+tz*k+sw,r0[1]-side*4,z-tx*k-2]]); tips.append(o[-1][2])
    LOW.append(dict(kind="teeth",piece="fringe",pair=False,out=[0,side,0],teeth=[[list(map(float,root[j])),list(map(float,root[j+2])),[float(sum(t[c] for t in tips[j:j+3])/3) for c in range(3)]] for j in range(0,len(root)-2,2)]))      # nel gioco: un dentino ogni due fili
    return ["limb(%s, d: [5, 4.4, 2])"%f(l) for l in o]
wool("fringe","Frangia della mantella",WINE2,fringe(EF,-1,-222,190)+fringe(EB,1,-222,190),.5,1.4)
# ---- SPILLA: disco d'oro con cristallo
pq=seen_from('mantle',-1,[(PIN[0]+a,PIN[1]+b_) for a,b_ in ((0,0),(16,0),(-16,0),(0,16),(0,-16))],0,True); pn=_u(tuple(sum(n[i] for _,n in pq) for i in range(3))); top=max(sum((a-b_)*c_ for a,b_,c_ in zip(p,pq[0][0],pn)) for p,_ in pq)
sp=dict(at_=tuple(a+(max(0,top)+3.5)*c_ for a,c_ in zip(pq[0][0],pn)),t_=facing(pn)); r_=26; _low(None,kind="plate",shape=[(r_*math.cos(i*math.pi/6),r_*math.sin(i*math.pi/6)) for i in range(12)],on="xz",th=8,turn=list(sp["t_"]),at=list(sp["at_"]),pair=False,rim=True,disc=True)
ci=lambda q,y_,d_: "limb(%s, d: %s)"%(f([[q*math.cos(i*math.pi/6),y_,q*math.sin(i*math.pi/6)] for i in range(12)]+[[q,y_,0]]),f(d_))
gold("brooch","Spilla",[place_([xz("circle(d: %s) - circle(d: 21)"%f(r_*2),8,(0,0,0),2.4),ci(23,-3.6,3.6),ci(12.5,-3.8,3.4)]+["limb(%s, d: 3.4)"%f([(15*math.cos(a),-4,15*math.sin(a)),(19*math.cos(a+.28),-4.8,19*math.sin(a+.28)),(20.5*math.cos(a+.62),-4,20.5*math.sin(a+.62))]) for a in (i*math.pi/4 for i in range(8))],blend=.5,**sp)],.4,.8)
part("gem","Cristallo","Glass",2500,"#b9d0e4","bought",[place_(["ball([0, -2, 0], d: [23, 14, 23])"],blend=0,**sp)],.4,1)
# ---- TESTA E MANI: aiuti
from bisect import bisect
_d=lambda a,b_:tuple(x-y for x,y in zip(a,b_))
def euler(*rs):                                                            # giri in fila (asse, gradi), il primo per primo -> un solo turn (x, poi y, poi z)
    M=[[1,0,0],[0,1,0],[0,0,1]]
    for ax,g_ in rs: c_,s_=math.cos(math.radians(g_)),math.sin(math.radians(g_)); A={"x":[[1,0,0],[0,c_,-s_],[0,s_,c_]],"y":[[c_,0,s_],[0,1,0],[-s_,0,c_]],"z":[[c_,-s_,0],[s_,c_,0],[0,0,1]]}[ax]; M=[[sum(A[i][k]*M[k][j] for k in range(3)) for j in range(3)] for i in range(3)]
    return tuple(math.degrees(v) for v in (math.atan2(M[2][1],M[2][2]),math.asin(max(-1,min(1,-M[2][0]))),math.atan2(M[1][0],M[0][0])))
def putZ(S_,z,deg,k=0,spin=0): q=faceZ(S_,z,deg,k); return dict(at_=q["at_"],t_=euler(("y",spin),("x",q["t_"][0]),("z",q["t_"][2])))        # come faceZ, girato di spin nel suo piano
def putX(S_,x,deg,k=0,spin=0): q=faceX(S_,x,deg,k); return dict(at_=q["outer"][1],t_=euler(("y",spin),("z",q["t_"][2]),("x",q["outer"][0][0])))   # come faceX, con un giro solo
def skin(S_,z,deg):                                                        # punto, normale vera, verso l'alto lungo la superficie
    P_=onZ(S_,z,deg); s_=_u(_d(onZ(S_,z+5,deg),onZ(S_,z-5,deg))); t_=_u(_d(onZ(S_,z,deg+3),onZ(S_,z,deg-3))); return P_,_u(_x(t_,s_)),s_
def lowstrip(S_,pts,half,**k): LOW.append(dict(kind="band",half=half,closed=False,pair=False,rays=[[list(_m((1,p),(60,n))),[-v for v in n],list(s_)] for p,n,s_ in (skin(S_,z,a) for z,a in pts)],**k))    # nastro aperto: raggi dalla normale
def ruff(line,L=34,w=8.4,phis=(8,38,68,98,130,160),roll=24,seed=1,pair=False,step=.86,amp=1,lens=(1.05,1.05,1,.92,.8,.62),k=None):
    """bordo di pelo folto e compatto: un rotolo e ciocche curve che partono tutto attorno (phi: 0 = verso il pelo, 90 = in fuori) e si piegano verso D"""
    rnd=random.Random(seed); G_=[0.]
    for a,b_ in zip(line,line[1:]): G_.append(G_[-1]+math.dist(a[0],b_[0]))
    T_=G_[-1]; closed=math.dist(line[0][0],line[-1][0])<1
    def at(u):
        u=u%T_ if closed else max(0,min(T_-1e-6,u)); i=next(j for j in range(len(G_)-1) if G_[j]<=u<=G_[j+1]); q=(u-G_[i])/((G_[i+1]-G_[i]) or 1); m=lambda e:_m((1-q,line[i][e]),(q,line[i+1][e])); return m(0),_u(m(1)),_u(m(2))
    pr=", pair: true" if pair else ""; n=max(8,round(T_/22)); q=[at(T_*i/n) for i in range(n+(0 if closed else 1))]; pts=[_m((1,P_),(roll*.14,N)) for P_,N,_ in q]; o=["limb(%s, d: %s%s, blend: 3)"%(f(pts+pts[:1] if closed else pts),f(roll),pr)]
    for r,phi in enumerate(phis):
        n=max(6,round(T_/(w*step)))
        for i in range(n):
            u=T_*(i+.5*(r%2)+rnd.uniform(-.3,.3))/n; P_,N,D=at(u); X=_u(_x(N,D)); a=math.radians(phi+rnd.uniform(-10,10)); s_=(k(u/T_) if k else 1); l=L*lens[r%len(lens)]*rnd.uniform(.76,1.14)*s_; d_=w*rnd.uniform(.8,1.16); sw=rnd.uniform(-.34,.34)*amp
            E=_m((math.cos(a),D),(math.sin(a),N)); A=_m((1,P_),(roll*.14,N),(roll*.36,E)); B=_u(_m((math.cos(a*.55)+.15,D),(math.sin(a*.55)*.8,N),(sw,X))); F=_u(_m((1,D),(math.sin(a*.3)*.5-.12,N),(sw*1.5,X)))
            p1=_m((1,A),(l*.30,_u(_m((1,E),(.25,D),(sw*.5,X))))); p2=_m((1,p1),(l*.36,B)); p3=_m((1,p2),(l*.36,F)); o.append("limb(%s, d: %s%s)"%(f([A,p1,p2,p3]),f([d_*.75,d_,d_*.66,2.1]),pr))
    if not closed:                                                          # le due estremità si chiudono con un ciuffo che scende
        for e,(P_,N,D) in ((-1,line[0]),(1,line[-1])):
            V_=_u(_d(line[0][0],line[2][0]) if e<0 else _d(line[-1][0],line[-3][0])); P_=_m((1,P_),(roll*.14,N)); X=_u(_x(N,D))
            for i in range(26):
                a=2*math.pi*i/26*2.4; q=.12+.34*(i/26); R=_u(_m((math.cos(a),D),(math.sin(a),N))); A=_m((1,P_),(roll*q,R)); l=L*rnd.uniform(.7,1.0)*(1.05-.35*i/26); B=_u(_m((1,V_),(.15+.75*q,R),(.25,D))); C=_u(_m((1,V_),(.3,D),(rnd.uniform(-.25,.25),N))); p1=_m((1,A),(l*.35,B)); p2=_m((1,p1),(l*.35,C)); d_=w*rnd.uniform(.85,1.15); o.append("limb(%s, d: %s)"%(f([A,p1,p2,_m((1,p2),(l*.32,_u(_m((1,V_),(.45,D)))))]),f([d_*.8,d_,d_*.66,2.1])))
    LOW.append(dict(kind="fur",line=[[list(map(float,v)) for v in at(T_*i/max(8,round(T_/12)))] for i in range(max(8,round(T_/12))+(0 if closed else 1))],closed=closed,pair=pair,L=L,roll=roll,lift=.5,ruff=True,phis=list(phis))); return o

# ---- CAPPELLO: calotta alta, lati dritti che si aprono a campana, angolo davanti a punta
HATS=[(1524,0,-38,322,300),(1556,0,-37,296,284),(1590,0,-37,269,266),(1625,0,-38,248,255),(1665,0,-39,236,250),(1710,0,-40,231,252),(1760,0,-40,229,256),(1805,0,-38,219,247),(1836,0,-34,197,227),(1862,0,-27,157,186),(1880,0,-20,101,124)]
HTM=HATS+[(1887,0,-19,66,82),(1891.5,0,-18,12,14)]                          # fino in cima, per posare i ricami
_rz=lambda z:sum(sec(HTM,z)[2:])/4
mz=[HTM[0][0]+i*(HTM[-1][0]-HTM[0][0])/400 for i in range(401)]; ms=[0.]
for a_,b_ in zip(mz,mz[1:]): ms.append(ms[-1]+math.hypot(b_-a_,_rz(b_)-_rz(a_)))
def _li(X_,Y_,x): i=max(1,min(len(X_)-1,bisect(X_,x))); return Y_[i-1]+(x-X_[i-1])/(X_[i]-X_[i-1])*(Y_[i]-Y_[i-1])
def onH(deg,z,u=0,v=0): zz=_li(ms,mz,_li(mz,ms,z)+v); return onZ(HTM,zz,deg+math.degrees(u/max(22,_rz(zz))))      # u mm lungo il giro, v mm lungo il profilo
OPE=[(0,1770),(31,1761),(60,1738),(77,1704),(82,1655),(83,1600),(86,1550),(90,1490)]; OPH=[(-x,z) for x,z in OPE[:0:-1]]+OPE      # apertura: portale con la punta bassa in alto
opening=xz("spline(%s)"%f(OPE+[(-x,z) for x,z in OPE[:0:-1]]),190,(0,-165,0))
HEMY=[(-240,1520),(-165,1523),(-142,1530),(-114,1550),(-86,1574),(-56,1588),(-22,1595),(10,1595),(44,1585),(78,1569),(112,1557),(240,1552)]          # orlo visto di fianco: punta davanti, 12 mm sopra le spalle della mantella (che arrivano a 1582)
def smooth(P_,n=4):                                                        # curva morbida per i punti dati (Catmull-Rom), così orlo e fascia non sono spezzati
    o=[]
    for i in range(len(P_)-1):
        a,b_,c_,d_=P_[max(0,i-1)],P_[i],P_[i+1],P_[min(len(P_)-1,i+2)]
        for k_ in range(n): u=k_/n; o.append(tuple(.5*(2*q+(r_-p_)*u+(2*p_-5*q+4*r_-s_)*u*u+(3*q-p_-3*r_+s_)*u**3) for p_,q,r_,s_ in zip(a,b_,c_,d_)))
    return o+[P_[-1]]
HEMY=smooth(HEMY)
hemz=lambda y:_li([p[0] for p in HEMY],[p[1] for p in HEMY],y)
yz=lambda sh,th=700:"slab(%s, %s, on: yz, round: 0.5)"%(sh,f(th))
under_hem=lambda k=0:yz(pol([(y,z+k) for y,z in HEMY]+[(240,1400),(-240,1400)]))
SEAMS=[62,102,141,180,219,258,298]; TOPS=[60,120,180,240,300]
def z_hem(a,k=0):                                                          # quota dell'orlo (+k) all'angolo a
    z=1590
    for _ in range(6): z=hemz(onZ(HTM,z,a)[1])+k
    return z
felt=[limbZ(HATS)+", blend: 30)"]+[band([onZ(HTM,z,a) for z in (z_hem(a,24),1622,1660,1710,1760,1812)],8.5,2.3,1.8) for a in SEAMS]+[band([onZ(HTM,z,a) for z in (1812,1836,1862,1880,1888,1891.2)],8.5,2.3,1.8) for a in TOPS]+[band([onZ(HTM,z,0) for z in (1780,1805,1836,1862,1880,1888,1891.2)],8.5,2.3,1.8)]
felt+=[ridge([onZ(HTM,z,a) for z,a in q],w_,by,w_*.9) for q,w_,by in (([(1648,128),(1634,152),(1629,180),(1636,206),(1650,230)],24,2.8),([(1700,70),(1668,74),(1636,84)],22,2.6),([(1700,-70),(1668,-74),(1636,-84)],22,2.6),([(1652,104),(1640,122),(1637,140)],20,2.2),([(1652,-104),(1640,-122),(1637,-140)],20,2.2))]; HATL=let("hat",felt,6)
wool("hat","Cappello",WINE,felt+["cut("+limbZ([(z,x,y,w-17,d-17) for z,x,y,w,d in HATS[:-1]])+"))","cut(%s, blend: 1)"%opening,"cut(%s, blend: 1)"%under_hem()],6,Q("DHAT",2.4))
# spirali: a coppie legate da una S lungo i lati e dietro, singole in cima
def bez(a,b_,c_,d_,n=7): return [tuple((1-t_)**3*a[i]+3*(1-t_)**2*t_*b_[i]+3*(1-t_)*t_*t_*c_[i]+t_**3*d_[i] for i in range(2)) for t_ in (i/n for i in range(1,n))]
def ess(r,gap,h=1,turns=2.05):                                             # due spirali una sopra l'altra, unite: dal centro di quella alta al centro di quella bassa
    a=[(x*h,y+gap/2) for x,y in spiral(r,turns,math.pi*(1-2*turns),1,10,.13)]; b_=[(-x,-y) for x,y in a]; return a+bez(a[-1],(a[-1][0],a[-1][1]-gap*.42),(b_[-1][0],b_[-1][1]+gap*.42),b_[-1])+b_[::-1]
lines=[]
for a,z,h in ((82.5,1719,1),(121.5,1717,-1),(160.5,1709,1)):
    for s_ in (1,-1): lines.append([onH(s_*a,z,s_*u,v) for u,v in ess(31,75,h)])
for a,z,h,st in ((31,1868,1,.9),(90,1860,1,.9),(150,1860,1,.9),(-150,1860,-1,.9),(-90,1860,-1,.9),(-31,1868,-1,.9)):
    q=spiral(25,1.9,math.pi*(-.5-2*1.9+.35*0),1,10,.14); e=q[-1]; q=[(h*x,y) for x,y in q]; q+=[(h*(e[0]+12),e[1]-1),(h*(e[0]+23),e[1]+4),(h*(e[0]+28),e[1]+13)]; lines.append([onH(a,z,u,v) for u,v in q])
wool("emb_hat","Spirali del cappello",BONE,thread("hat",lines,5.4,0),.6,Q("DEH",1.3),"",HATL)
# fascia lungo l'orlo e placchette
HB_=let("hat",[limbZ(HATS)+", blend: 30)"],6)
strip_=yz(pol([(y,z+9) for y,z in HEMY]+[(y,z+45) for y,z in HEMY[::-1]]))
wool("hat_band","Fascia del cappello",SLATE,[grp([limbZ(HATS)+", blend: 30)",R_(ALL2,4,1),R_(yz(pol([(y,z+9) for y,z in HEMY]+[(y,z+16) for y,z in HEMY[::-1]])+" + "+pol([(y,z+38) for y,z in HEMY]+[(y,z+45) for y,z in HEMY[::-1]])),2.1,1.6),"keep(%s, blend: 0)"%strip_]),"cut(%s, blend: 0)"%opening,"cut(hat(), blend: 0)"],.5,Q("DHB",1.6),"",HB_)
au=[]; run,last=0,None
for i in range(0,1801):                                                    # una placchetta ogni 41 mm, dall'apertura al dietro
    a=180-i*.1; z=1590
    for _ in range(6): z=hemz(onZ(HATS,z,a)[1])+27
    p=onZ(HATS,z,a); run+=math.dist(p,last) if last else 0; last=p
    if abs(p[0])<104 and p[1]<-40: break
    if i==0 or run>=41:
        run=0; q0,q1=onZ(HATS,z,a-3),onZ(HATS,z,a+3); sl=math.degrees(math.atan2(hemz(q1[1])-hemz(q0[1]),math.dist(q0[:2],q1[:2]))); au+=[stud(20,th=4.4,**putZ(HATS,z,s_*a,5.4,-s_*sl)) for s_ in ((1,) if i==0 else (1,-1))]
for q_ in LOW: q_.setdefault("piece","hat_gold")                              # le placchette della fascia stanno nello stesso pezzo delle fibbie
# occhiali da neve: guscio d'osso a sé, appoggiato al feltro in alto e ai lati, staccato in basso per il pelo; ritagliato di fronte
GS=[(1770,0,-42,239,298),(1786,0,-42,236,292),(1800,0,-41,231,283),(1822,0,-38.5,220,260),(1840,0,-34.5,206,237),(1852,0,-31.5,195,222),(1870,0,-25,172,196)]
GT=(-20,0,0); GP=(0,-155,1823); gslab=lambda sh,th=170:"slab(%s, %s, on: xz, round: 0.5, %s, at: %s)"%(sh,f(th),turn(*GT),f(GP))
GOG=[(0,28),(28,30),(58,29),(82,21),(93,7),(93,-8),(84,-23),(64,-32),(40,-32),(22,-25),(10,-13),(0,-9)]; GO="spline(%s)"%f(GOG+[(-x,z) for x,z in GOG[-2:0:-1]])
SLIT=" + ".join("rect(%s, 5.6, corner: 2.7, center: [%s, %s])"%(f(w_),f(s_*x),f(z)) for x,z,w_ in ((49,11,56),(51,-9,52)) for s_ in (1,-1))
LOW.append(dict(kind="mask",shape=[list(x) for x in GOG+[(-x,z) for x,z in GOG[-2:0:-1]]],turn=list(GT),at=list(GP),pair=False)); bone("goggles","Occhiali da neve",[limbZ(GS)+")",R_(gslab(ring(GO,6.5)),2.2,1.9),"cut("+limbZ([(z,a,b_,w-15,d-15) for z,a,b_,w,d in GS])+"), blend: 0)","keep(%s, blend: 2.4)"%gslab(GO),"cut(%s, blend: 1.2)"%gslab(SLIT),"cut(hat(), blend: 0)"],.5,Q("DGO",1.4),"",HB_)
SZ=lambda a:1813+9*math.cos(math.radians(a))                                 # cinturino: un filo più basso dietro
hide("hat_strap","Cinturino degli occhiali",LEAD,[grp([limbZ(HATS)+", blend: 30)",R_(ALL2,4.4,1),"keep(slab(rect(420, 420), 20, on: xy, round: 0.5, at: [0, -38, 1813], turn: [-4.4 deg, 0, 0]), blend: 1)","cut(%s, blend: 0)"%gslab("rect(166, 90)",150)]),"cut(hat(), blend: 0)"],.5,Q("DHS",1.8),"",HB_)
lowstrip(HATS,[(SZ(a),a) for a in range(54,307,14)],10,piece="hat_strap")
gold("hat_gold","Oro del cappello",au+[frame(25,30,4.6,5,**{k_[:-1] if k_!="t_" else "t":v for k_,v in putZ(HATS,SZ(104),104,7).items()},pair=True)[0][:-1]+", pair: true)",button(14,(0,-18,1893.5),(-90,0,0))],.5,Q("DAU",.95))
# pelo attorno all'apertura: dal basso a destra, sopra la fronte, giù a sinistra
op=[]; FLOW=1.05                                                           # ai lati il pelo scende, sopra la fronte va in su
for (x0,z0),(x1,z1) in zip(OPH,OPH[1:]):
    for k_ in range(6):
        x,z=x0+(x1-x0)*k_/6,z0+(z1-z0)*k_/6; l=math.hypot(x1-x0,z1-z0); nx,nz=-(z1-z0)/l,(x1-x0)/l; x+=nx*7; z+=nz*7      # 7 mm fuori dal taglio
        if z<1541: continue
        w=sec(HATS,z)[2]; P_,N,s_=skin(HATS,z,math.degrees(math.asin(max(-.98,min(.98,2*x/w))))); D=_m((nx+.55*math.tanh(x/16)*(1-abs(nx))**.7,(1,0,0)),(nz-FLOW*abs(nx)**1.5,(0,0,1))); D=_u(_m((1,D),(-sum(a*b_ for a,b_ in zip(D,N)),N))); op.append((P_,N,D))
wool("fur_hat","Pelo del cappello",FURC,ruff(op,L=38,w=7.6,step=.92,phis=(4,32,60,90,122,156,194,232),lens=(1,1.05,1.05,1,.88,.7,.52,.42),roll=24,seed=6,k=lambda q:.72+.28*min(1,abs(q-.5)/.16))+["cut(%s, blend: 0)"%grp([gslab(inn(GO,-1.5)),"cut("+limbZ([(z,a,b_,w-16,d-16) for z,a,b_,w,d in GS])+"), blend: 0)"])],1,Q("DFH",1.9))

# ---- GUANTI: la mano della base coi suoi cinque diti; polsino svasato, fascia tra due cordoni, disco, cinghietta e pelo
gi=next(i for i,x in enumerate(g) if x.startswith("cut(")); hand=[i for i in g[:gi-2] if "raise(limb" not in i]
topx=lambda sh:"slab(%s, 80, on: xy, round: 0.5, at: [0, 0, 1502])"%sh
HPA=[(746,-22),(753,-40),(780,-49),(814,-49),(838,-36),(845,-8),(842,24),(826,40),(794,44),(762,38),(748,18)]
patch=["raise(%s, by: 3, blend: 1.4)"%topx(both(HPA,7)),"raise(%s, by: 1.5, blend: 1.2)"%topx(ring(pol(HPA,7),4)+" + "+ring(pol(mir(HPA),7),4))]
HAND=let("hand",hand+patch,8)
hide("gloves","Guanti",LEAD,hand+patch+["cut(%s, blend: 0)"%xz(box(-664,664,1300,1660),900)]+[i for i in g[gi:] if "538, 1450" not in i],8,Q("DG",2),BODY)
PAL=[(738,8,1464,80,64),(776,-4,1453,102,76),(812,1,1451,112,68),(856,2,1454,104,52)]
def onhand(x,y): cy,cz,w,h_=sec(PAL,x); return (x,y,cz+h_/2*math.sqrt(max(.05,1-((y-cy)/(w/2))**2))+3)
st=[]; oh=off(HPA+HPA[:1],6.5)[:-1]; oh+=oh[:1]; run=0
pts_=[]
for a,b_ in zip(oh,oh[1:]):
    n=max(1,round(math.dist(a,b_)/1.5)); pts_+=[(a[0]+(b_[0]-a[0])*k_/n,a[1]+(b_[1]-a[1])*k_/n) for k_ in range(n)]
for i in range(0,len(pts_)-5,7): st.append([onhand(*pts_[i]),onhand(*pts_[i+2]),onhand(*pts_[i+4])])
wool("emb_glove","Ricamo dei guanti",BONE,thread("hand",[[onhand(797+u,-3+v) for u,v in spiral(19,2.35,.4,1,10,.12)]],4.4,0,True)[:2]+[thread("hand",st,2.8,0,True)[1],"cut(hand(), blend: 0)"],.5,Q("DEG",1),"",HAND)
GAU2=[(572,17,1471,168,165),(592,17,1471,158,155),(620,18,1471,142,138),(650,19,1471,125,121),(676,18.5,1470.5,112,107),(692,17.5,1470,106,100)]
LX_=lambda S_,h=10:"limb(%s, d: %s"%(f([(x,a,b_) for x,a,b_,_,_ in S_]),f([(h,w,h_) for *_,w,h_ in S_]))
cone=[LX_(GAU2)+", pair: true)"]; CONE=let("cone",cone,2)
ringx=lambda x,w_:"slab(rect(300, 300, center: [17, 1471]), %s, on: yz, round: 0.5, at: [%s, 0, 0], pair: true)"%(f(w_),f(x))
hide("gauntlets","Polsini",LEA,cone+[R_(ringx(604,7),2.2,1.6),R_(ringx(679,8),1.8,1.6)]+["cut(hand(), blend: 0)","cut("+limbX([(560,17,1471,158,155)]+[(x,a,b_,w-10,h_-10) for x,a,b_,w,h_ in GAU2 if x<=650])+", pair: true), blend: 0)","cut(%s, blend: 0)"%xz(box(500,576,1300,1660)+" + "+box(-576,-500,1300,1660),900)],1,Q("DGA",2),"",HAND)
WB=[(684,17.4,1470,107,100),(705,15,1468.6,104,94),(732,9.6,1465.2,103,88)]
wool("wrist_band","Fascia del polso",WINE,[LX_(WB,8)+", pair: true)","cut(hand(), blend: 0)","cut(cone(), blend: 0)"],1,Q("DWB",1.7),"",HAND+CONE)
wool("glove_cords","Cordoni dei guanti",CORD,braid(ringX(WB,686,3.5),w=11.5,pitch=27,pair=True,low_n=10)+braid(ringX(WB,729,3.5),w=11,pitch=27,pair=True,low_n=10),.4,Q("DCO",1.15))
WL=let("wrist",[LX_(WB,8)+", pair: true)"],1); ws=[]
for a in range(0,360,72): ws.append([(lambda p:p)(onX(WB,707.5+v*.95,a+36+math.degrees(u/48))) for u,v in spiral(9.5,1.7,.2,1,9,.14)])
wool("emb_wrist","Ricamo dei polsi",BONE,thread("wrist",ws,3.2,0,True),.4,Q("DEW",.95),"",WL)
hide("glove_strap","Cinghietta dei guanti",LEAD,[grp([LX_(GAU2)+")",R_(ALL2,4,1),"keep(%s, blend: 0.8)"%ringx(627,13).replace(", pair: true","")],", pair: true"),"cut(cone(), blend: 0)"],.5,Q("DGS",1.6),"",CONE)
o_,a_=disc(18,pair=True,th=7,**putX(GAU2,655,82,3.4)); bone("glove_disc","Dischi dei guanti",[o_],.4,.75)
fr=lambda w_,h_,b_,th,q: frame(w_,h_,b_,th,q["at_"],q["t_"],True)[0][:-1]+", pair: true)"
gold("glove_gold","Oro dei guanti",[a_]+[stud(13.5,pair=True,**putX(GAU2,655,a,2)) for a in (30,134,184,-22,-74)]+[stud(12.5,pair=True,**putX(WB,707.5,a,2)) for a in range(0,360,72)]+[fr(20,22,4,4.5,putX(GAU2,627,48,6,90))],.4,Q("DGG",.8))
wool("fur_glove","Pelo dei guanti",FURC,ruff(ringX(GAU2,583,-4,(-1,0,0)),L=33,w=9,step=.92,roll=25,seed=3,pair=True),1,Q("DFG",2.15))
# ---- PANTALONI: bacino della base, gambe a sbuffo che si posano sul risvolto; righe a coppie, banda laterale ricamata, ginocchiere, fasce avvolte sotto il ginocchio
LEG3=[q for q in LEG2 if q[0]>=522]+[(503,161,-14,202,214),(487,164,-7,196,208),(474,167,-1,166,182)]+[q for q in LEG if 400<=q[0]<=470]
PELV=PEL+[(868,0,-44,300,184),(838,0,-46,190,130)]                          # il cavallo scende morbido tra le gambe
RIM=[(-300,455),(-96,456),(0,462),(104,471),(300,471)]; rimz=lambda y:next(a[1]+(y-a[0])/(b_[0]-a[0])*(b_[1]-a[1]) for a,b_ in zip(RIM,RIM[1:]) if a[0]<=y<=b_[0])   # bordo alto del risvolto, di fianco
yzs=lambda sh,x,th,r=.5:"slab(%s, %s, on: yz, round: %s, at: [%s, 0, 0])"%(sh,f(th),f(r),f(x))
def inlay(under,lines,w,by=2,base=0,pair=False,reach=13,clean=True):       # filo posato: ogni linea è (asse che la attraversa, punti); il nastro passa la stoffa e se ne tiene lo strato tra base e base+by. thread() su una superficie grande finisce la memoria
    def rib_(e,l):                                                         # e = "x", "y" o l'angolo (0 davanti, 90 +X) da cui il nastro attraversa la stoffa
        if isinstance(e,str): return "limb(%s, d: %s%s, blend: 0.3)"%(f([list(p) for p in l]),f([dict(x=[reach*2,w,w],y=[w,reach*2,w])[e]]),", pair: true" if pair else "")
        return "group([limb(%s, d: %s)], %s%s, blend: 0.3)"%(f([list(rot(p,(0,0,-e))) for p in l]),f([[w,reach*2,w]]),turn(0,0,e),", pair: true" if pair else "")
    sh=lambda k:grp(["%s()"%under,R_(ALL2,k,.5)]) if k else "%s()"%under
    return [rib_(e,l) for e,l in lines]+["keep(%s, blend: 0)"%sh(base+by)]+(["cut(%s, blend: 0)"%sh(base)] if clean else [])
def push(S_,x,y,z):                                                        # se il punto è dentro la sezione lo porta sul bordo
    cx,cy,w,d=sec(S_,z); k=math.hypot(2*(x-cx)/w,2*(y-cy)/d); return (x,y) if k>=1 or k<.05 else (cx+(x-cx)/k,cy+(y-cy)/k)
def P3(z,ph,th=None):                                                      # punto sui pantaloni lisci: ph angolo sulla gamba, th angolo sul bacino (sopra z 1000)
    x,y,_=onZ(LEG3,z,ph)
    if th is not None and z>850:
        u=min(1,(z-850)/150); u=u*u*(3-2*u); a,b_,_=onZ(PELV,z,th); x,y=x+(a-x)*u,y+(b_-y)*u
    if z<965: x,y=push(LEG3,x,y,z)
    if z>=838: x,y=push(PELV,x,y,z)
    return (x,y,z)
def skin(x,z,sg=-1):                                                       # punto davanti (-1) o dietro (1) a x dato
    q=[]
    for S_,ok in ((PELV,z>=838),(LEG3,z<=965)):
        cx,cy,w,d=sec(S_,z); u=2*(x-cx)/w
        if ok and abs(u)<1: q.append(cy+sg*d/2*math.sqrt(1-u*u))
    return (x,(min if sg<0 else max)(q),z)
fold=lambda pts,w,by,k=.45:ridge(pts,w,by,w*k,True)
sk=lambda pts,w,by,sg=-1:fold([skin(x,z,sg) for x,z in pts],w,by,.62)
def lf(z0,z1,a0,a1,w=22,by=7,n=3): return fold([P3(z0+(z1-z0)*i/n,a0+(a1-a0)*i/n) for i in range(n+1)],w,by)
R3=random.Random(7)
FOLD=[sk(*q) for q in (                                                    # raggiera dal cavallo, davanti e dietro: la quota finale sfuma
   ([(6,866),(30,922),(46,960),(58,1000)],18,5.5),([(8,850),(40,886),(74,918),(106,946)],21,6),([(10,834),(54,858),(104,880),(150,892),(184,898)],23,7.5),([(20,814),(58,816),(100,826),(136,838)],21,6.5),
   ([(8,862),(44,910),(80,952),(110,994)],21,6,1),([(10,842),(52,868),(98,892),(136,906)],24,6.5,1),([(24,814),(72,800),(120,804),(160,818)],23,7.5,1),([(28,780),(72,764),(112,764),(146,772)],19,6,1))]
FOLD+=[lf(*q) for q in ((1020,700,19,6,23,7,4),(905,690,-24,-14,20,7,3),(1020,684,52,48,25,6,4),(1016,560,75,71,19,5.5,4),(1016,566,112,109,23,5.5,4),(1016,590,146,142,25,4.5,4),(850,600,149,143,22,4),(890,560,-168,-164,23,7.5),(850,566,-124,-118,21,7.5),
   (640,598,-96,-56,17,6),(660,620,104,214,20,7.5,4),(618,592,120,250,18,7.5,4),(584,570,106,222,16,6,4))]                                                    # pieghe lunghe delle gambe, poi quelle di traverso dietro il ginocchio
RL=[]                                                                      # lo sbuffo si posa sul bordo del risvolto con un rotolo di stoffa
def roll_(a,out=0,dz=0):
    x,y,_=onZ(LEG3,495,a,.9); n=_u((math.sin(math.radians(a)),-math.cos(math.radians(a)),0)); return (x+n[0]*out,y+n[1]*out,rimz(y)+16+dz)
RL=[roll_(a) for a in range(0,360,30)]+[roll_(0)]
for i in range(22):                                                        # arricciatura fitta sul fondo, fin sotto il rotolo; davanti parte sotto la ginocchiera
    a=i*360/22+R3.uniform(-3,3); fr=abs((a+180)%360-180)<42; z=R3.uniform(514,522) if fr else R3.uniform(530,566); w=R3.uniform(13,16.5)
    FOLD.append("raise(limb(%s, d: %s, pair: true), by: %s, blend: %s)"%(f([onZ(LEG3,z,a+R3.uniform(-3,3)),onZ(LEG3,(z+500)/2,a,1.01),roll_(a+R3.uniform(-2,2),14),roll_(a,9,-12)]),f([3,w*.9,w,w*.8]),f(R3.uniform(5,7) if abs(a-91)>17 else 2.2),f(w*.6)))
for a in (32,62,96,130,163): FOLD.append(ridge([onZ(PELV,q,a+k) for q,k in ((1024,0),(978,R3.uniform(-2,2)),(R3.uniform(925,945),R3.uniform(-3,3)))],14,3.4,6,True))   # arricciatura sotto la fascia
FOLD.append("raise(limb(%s, d: 5), by: -1.6, blend: 2)"%f([skin(0,z) for z in (1006,960,910,868,840)]))      # cucitura davanti
TROS=[limbZ(PELV)+")",limbZ(LEG3)+", pair: true, blend: 20)","limb(%s, d: 31, pair: true, blend: 9)"%f(RL)]+FOLD+["cut(group([%s, cut(%s), blend: 0)]), blend: 1)"%(xz(box(-300,300,1008,1160),900),limbZ(PEL))]; TRL=let("tro",TROS,12)
LOWCUT="cut(%s, blend: 1)"%yzs(pol([(y,z-.5) for y,z in RIM]+[(300,-60),(-300,-60)]),0,900)
wool("trousers","Pantaloni a sbuffo",SLATE,TROS+["cut(%s)"%xz(box(-450,450,1102,1300),900),LOWCUT],12,Q("DT",3),BODY)
# fascia a maglia: coste verticali fitte, orlo che sporge sulle arricciature. Sta nel vuoto della giacca (PEL + 6,5 mm per lato)
WB=[(z,*sec(PEL,z)[:2],sec(PEL,z)[2]+k,sec(PEL,z)[3]+k) for z,k in ((1012,9),(1024,8),(1064,7),(1092,7),(1104,8))]
AL=[0.]
for i in range(720): AL.append(AL[-1]+math.dist(onZ(WB,1055,i/2),onZ(WB,1055,i/2+.5)))
def at_len(u): u%=AL[-1]; i=next(j for j in range(720) if AL[j]<=u<=AL[j+1]); return (i+(u-AL[i])/(AL[i+1]-AL[i]))/2
NR=76; gear=[]
for i in range(NR):
    a0,a1=(at_len((i+k)*AL[-1]/NR) for k in (.22,.78)); gear+=[onZ(WB,1055,a,k)[:2] for a,k in ((a0,.72),(a0,1.3),(a1,1.3),(a1,.72))]
wool("waist","Fascia a coste",RIB,[limbZ(WB,0,12)+")","raise(slab(%s, 130, on: xy, round: 0.5, at: [0, 0, 1060]), by: 2, blend: 2.6)"%pol(gear),"cut(%s), blend: 0)"%limbZ(PEL)],2,Q("DW",1.8))
# fasce avvolte: nastro a elica, polsino di cuoio in cima
LEGW=[(z,a,b_,w-4,d-4) for z,a,b_,w,d in LEG if 98<z<=470]+[(98,171,20.5,77,101)]      # in fondo più larghe davanti: copre il collo del piede
hel=[onZ(LEGW,z,(446-z)*360/34) for z in [446-i*34/8 for i in range(int(352/34*8))]]
wool("wraps","Fasce sotto il ginocchio",RIB,[grp([limbZ(LEGW,0,20)+")","raise(limb(%s, d: 27), by: 2.4, blend: 4)"%f(hel),R_(xz(box(60,280,448,490),500),2.6,1.5)],", pair: true, blend: 1"),
   "cut(%s)"%yzs(pol([(y,z+1) for y,z in RIM]+[(300,700),(-300,700)]),0,900),"cut(%s)"%xz(box(-450,450,-60,95),900)],1,2.8,BODY)
# banda laterale: segue le pieghe, bordo a cordoncino; esse e punti d'osso
CLS=[(sec(PEL,z)[1],z) for z in (1006.5,975)]+[(sec(LEG3,z)[1],z) for z in (900,850,800,750,700,660,620,585,550,522,503,487)]+[(-3,469)]
sb=lambda sh:grp([yzs(sh,235,180),yzs(sh,-235,180)])
wool("sideband","Bande laterali",WINE,[grp(["tro()",R_(ALL2,2.4,1),R_(sb(strip(CLS,-17,-12.5)+" + "+strip(CLS,12.5,17)),1.7,1.4),"keep(%s, blend: 0)"%sb(strip(CLS,-17,17))],", blend: 1"),"cut(tro(), blend: 0)",LOWCUT],.5,1.8,"",TRL)
ln=[]
for (y0,z0),(y1,z1) in zip(CLS,CLS[1:-1]):
    for i in range(4): z=z0+(z1-z0)*i/4; ln.append(((max(sec(S_,z)[0]+sec(S_,z)[2]/2 for S_ in ([PELV] if z>965 else [PELV,LEG3] if z>838 else [LEG3])),y0+(y1-y0)*i/4,z),(1,0,0),(0,1,0)))
at,T_=along(ln); n_=11; p_=(T_-26)/n_; ess=[]
def lobe(r,m=9,T=1.12):                                                    # mezza esse: dal ricciolo al centro, dove passa di traverso
    return [(r+r*(.3+.7*i/m)*math.sin(-math.pi/2-2*math.pi*T*(1-i/m)),r*(.3+.7*i/m)*math.cos(-math.pi/2-2*math.pi*T*(1-i/m))) for i in range(m+1)]
for i in range(n_):
    L_=lobe(7.6); s_=1 if i%2 else -1; q=[(u,v*s_) for u,v in L_]+[(-u,-v*s_) for u,v in L_[-2::-1]]; ess+=[[(p_*(i+.5)+u,v) for u,v in q],[(p_*(i+1)-2.4,0),(p_*(i+1),0),(p_*(i+1)+2.4,0)]]
wool("emb_side","Ricami delle bande",BONE,inlay("tro",[("x",[at(u,v) for u,v in l]) for l in ess],3.6,2,2.2,True,20),.4,1.1,"",TRL)
# ginocchiere di cuoio, orlo vinaccia, spirale con la coda
KN=[]
for i in range(32):
    a=i*math.pi/16; s_=math.sin(a); c_=math.cos(a); p_=lambda v,e:math.copysign(abs(v)**e,v); KN.append((145+66*p_(c_,.8),606+86*p_(s_,.92)) if s_>0 else (145+7*s_*s_+66*p_(c_,1-.55*s_),606+90*s_))      # scudo: tondo e largo in alto, punta in basso verso l'esterno
KS=pol(KN); kf=lambda sh:xz(sh,150,(0,-125,0)); LG4=[q for q in LEG3 if 474<q[0]<=800]
KB=[limbZ(LG4)+", blend: 20)","raise(ball([145, -130, 612], d: [120, 70, 160]), by: 6, blend: 60)"]
def kn(x,z,k): cx,cy,w,d=sec(LG4,z); return [x,cy-(d/2+k)*math.sqrt(1-((x-cx)/(w/2+k))**2),z]
CORDK="limb(%s, d: 12, pair: true)"%f([kn(x,z,5) for x,z in KN+KN[:1]])
hide("knees","Ginocchiere",LEA,[grp(KB+[R_(ALL2,5,1),R_(kf("offset(%s, -12.5) - offset(%s, -16)"%(KS,KS)),-1.5,.8),"keep(%s, blend: 0)"%kf("offset(%s, -3.5)"%KS)],", pair: true, blend: 1"),"cut(tro(), blend: 0)","cut(%s, blend: 0)"%CORDK],.5,1.7,"",TRL)
wool("knee_rims","Orli delle ginocchiere",WINE,[CORDK,"cut(tro(), blend: 0)"],.5,1.5,"",TRL)
r_=25; sp=[(141+x,611+z) for x,z in spiral(r_,2,-math.pi/3,1,10,.14)]; sp+=[(sp[-1][0]+dx,sp[-1][1]+dz) for dx,dz in ((13,10),(25,24),(34,41),(39,58))]
KSF=let("knee_s",[grp(KB+[R_(ALL2,5,1)],", pair: true, blend: 1")])
wool("emb_knee","Spirali delle ginocchiere",BONE,inlay("knee_s",[("y",[(x,skin(x,z)[1]-10,z) for x,z in sp])],4.2,2,0,True),.4,1.1,"",KSF)
# righe a coppie, una larga e una sottile: (angolo sulla gamba, angolo sul bacino)
STR=[[],[]]
def nrm(S_,z,a): cx,cy,w,d=sec(S_,z); return math.degrees(math.atan2(math.sin(math.radians(a))/w,math.cos(math.radians(a))/d))
for ph,th in ((-54,5),(-26,15),(2,28),(30,42),(58,64),(122,115),(148,135),(174,154),(202,172),(-84,None),(-120,None)):
    for k,o in ((0,-2),(1,3.4))[:1 if th is None else 2]:                  # nell'interno coscia solo la larga
        g=lambda e,zs:STR[k].append((round(e),[P3(z,ph+o,None if th is None else th+o*.55) for z in zs])); a_=nrm(LEG3,740,ph); a_=a_ if th is None else (a_+360*(ph>180))*.55+nrm(PELV,960,th)*.45
        g(a_,((1006,972,938,904,870,836,800) if th is not None else (840,800))+((750,700,650) if abs(ph)<48 else (750,700,640,590,540,514,492,476)))
        if abs(ph)<48: g(nrm(LEG3,520,ph),(566,536,512,492,474))               # sotto la ginocchiera niente
def stripes(fn,t_,k,w,det): wool(fn,t_,STRIPE,inlay("tro",STR[k],w,1.9,0,True,17,False)+["cut(%s), blend: 0)"%limbZ(PELV,-4),"cut(%s, pair: true), blend: 0)"%limbZ(LEG3,-4),"cut(%s, blend: 0)"%grp([kf("offset(%s, 4)"%KS)],", pair: true"),"cut(%s, blend: 0)"%xz(box(-300,300,1006,1100),900),LOWCUT],.3,det,"",TRL)
stripes("stripes","Righe larghe",0,5.2,Q("DR",1.6)); stripes("pinstripes","Righe sottili",1,2.8,Q("DR",1.35))

# ---- STIVALI: scarpa tonda, gambale a fasce, cinghie, risvolto svasato col disco
BTX=[(436,169.5,7.5,164,184),(400,170,15,164,186),(350,170,17,160,172),(300,171.5,15.5,146,156),(250,173,14,130,140),(205,173,16,117,128),(160,173,19,108,124),(110,170,21,105,131),(80,168,25,105,137),(54,168,27,105,137)]
FS=[((167,46,31),(102,98,120)),((167,-24,32),(104,92,126)),((171,-92,27),(120,92,108)),((175,-146,23),(124,84,98)),((176,-170,22),(112,70,86))]
FOOT="limb(%s, d: %s, blend: 24)"%(f([a for a,_ in FS]),f([b_ for _,b_ in FS]))
FN=[tuple(tuple(p+(q-p)*k/12 for p,q in zip(u,v)) for u,v in zip(a,b_)) for a,b_ in zip(FS,FS[1:]) for k in range(13)]
def foot(o,v):                                                             # dove il raggio da o verso v esce dalla scarpa
    lo,hi=0,260
    for _ in range(22):
        m=(lo+hi)/2; p=[a+b_*m for a,b_ in zip(o,v)]; lo,hi=(m,hi) if min(sum((2*(a-c_)/d)**2 for a,c_,d in zip(p,q,e)) for q,e in FN)<1 else (lo,m)
    return [a+b_*lo for a,b_ in zip(o,v)]
def sole(k,z=6): return [(p[0]+k*math.sin(a),p[1]-k*math.cos(a)) for a in (i*math.pi/12 for i in range(24)) for p in [foot((170,-60,z),(math.sin(a),-math.cos(a),0))]]      # giro della scarpa in basso, k mm più largo
def tomaia(y,deg): a=math.radians(deg); q=min(FN,key=lambda e:abs(e[0][1]-y))[0]; return foot((q[0],y,q[2]),(math.sin(a),0,math.cos(a)))
bz=lambda z0,z1,a0,a1,w=14,by=4.5:ridge([onZ(BTX,z0+(z1-z0)*i/4,a0+(a1-a0)*i/4) for i in range(5)],w,by,w*.75)
BS1=[limbZ(BTX)+")",FOOT]+[bz(*q) for q in ((276,268,-80,20,15,3.6),(262,254,-10,110,15,3.4),(270,262,120,240,16,3.6),(150,134,-85,55,13,4.5),(176,162,110,200,14,4),(214,204,-120,-30,15,3.4),(196,188,120,230,15,3.6),(336,326,30,150,16,3.4))]+\
    ["raise(limb([[126, -92, 58], [150, -98, 74], [176, -99, 80], [204, -96, 72], [224, -88, 54]], d: [3, 9, 11, 9, 3]), by: 2.6, blend: 10)",       # piega dove si piega il piede
     "raise(limb(%s, d: 7), by: 2.2, blend: 1.6)"%f([tomaia(y,a) for y,a in ((-30,70),(-66,66),(-102,60),(-134,51),(-157,38),(-170,20),(-174,0),(-170,-20),(-157,-38),(-134,-51),(-102,-60),(-66,-66),(-30,-70))]),   # cucitura della tomaia
     "cut(slab(rect(900, 900), 200, on: xy, round: 0.5, at: [0, 0, -100]), blend: 1)"]
BOOT=let("boot",[grp(BS1,", pair: true, blend: 12")])
VOID=["cut("+limbZ([(520,168,-4,156,172)]+[(z,x,y,w+3,d+3) for z,x,y,w,d in LEG if 98<=z<=470])+", pair: true), blend: 0)"]
hide("boots","Stivali",LEA,[grp(BS1,", pair: true, blend: 12")]+VOID,1,Q("DB",2.4),BODY)
DR=39; TH0=24                                                              # disco e punta del risvolto stanno sulla stessa linea, davanti e un po' in fuori
cuz=lambda deg:347+49*abs(math.sin(math.radians((deg-TH0)/2)))**1.05
CC=(171,16); HL=[]                                                         # orlo visto di fianco, nel piano che passa per la punta
for i in range(19):
    q=[onZ(CUX,cuz(TH0+s_*i*10),TH0+s_*i*10) for s_ in (1,-1)]; HL.append((sum(rot((x-CC[0],y-CC[1],0),(0,0,-TH0))[1] for x,y,_ in q)/2,q[0][2]))
HL=[(-300,HL[0][1])]+HL+[(300,HL[-1][1])]; hem=lambda a,b_:"slab(%s, 400, on: yz, round: 0.5, at: [%s, %s, 0], %s)"%(pol([(y,z+a) for y,z in HL]+[(y,z+b_) for y,z in HL[::-1]]),f(CC[0]),f(CC[1]),turn(0,0,TH0))
lay=lambda k,extra,keep:[grp(BS1+[R_(ALL2,k,1)]+extra+["keep(%s, blend: 0)"%keep],", pair: true, blend: 12"),"cut(boot(), blend: 0)"]
ZL,ZH=[(-300,226),(300,220)],[(-300,302),(300,308)]                        # fasce vinaccia: sotto la seconda cinghia e sotto il pelo del risvolto
hide("shaft","Fasce del gambale",WINE,lay(2.8,[R_(yzs(pol([(-300,205),(-300,212),(300,206),(300,199)]),170,300),1.5,1.4),R_(yzs(pol([(-300,302),(-300,309),(300,315),(300,308)]),170,300),1.5,1.4),
   "raise(limb(%s, d: 6), by: 1.8, blend: 1.4)"%f([onZ([(z_,p,q,w+6,d+6) for z_,p,q,w,d in BTX],z,a) for z,a in ((146,6),(172,4),(192,12),(200,32),(194,54),(172,66),(146,70))]),"cut(%s, blend: 0)"%hem(4,300)],
   yzs(pol([(-300,128),(300,138),(300,206),(-300,212)])+" + "+pol([(-300,302),(300,308),(300,420),(-300,420)]),170,300)),.5,1.8,"",BOOT)
BST=[((171.5,15,284),25,(4,3)),((173.5,15.5,226),25,(-3,-4))]
def zat(at_,t_,x,y): n=rot((0,0,1),(*t_,0)); return at_[2]-(n[0]*(x-at_[0])+n[1]*(y-at_[1]))/n[2]
def onstrap(q,deg,k=0): p=onZ(BTX,q[0][2],deg); return onZ([(z,a,b_,w+2*k,d+2*k) for z,a,b_,w,d in BTX],zat(q[0],q[2],p[0],p[1]),deg)
for q in BST: lowring(q[0],q[1],(*q[2],0),12,140)
ROSE=pol([(DR*k*math.sin(i*math.pi/8),DR*k*math.cos(i*math.pi/8)) for i in range(16) for k in [(.47,.145,.29,.145)[i%4]]])      # rosa dei venti: quattro punte lunghe, quattro corte
DA=faceZ(CUX,410,TH0,4.6); DA["t_"]=(-2,0,DA["t_"][2])
hide("boot_straps","Cinghie e rose dei venti",LEAD,lay(5.4,["raise(group([%s]), by: 0.9, blend: 1.6)"%", ".join(ringat(q[0],q[1]-7,q[2]) for q in BST)]+["raise(limb(%s, d: 20), by: 2.6, blend: 1.4)"%f([onstrap(q,d,4) for d in (58,72,86,100,112)]) for q in BST],
   "group([%s])"%", ".join(ringat(*q) for q in BST))+[place_([xz(ROSE,6,(0,-4.4,0),.5)],pair=True,**DA)],.4,1.4,"",BOOT)
bk=[]
for q in BST: F_=faceZ(BTX,onstrap(q,58)[2],58,10.8); bk.append(frame(31,38,6,6.5,F_["at_"],F_["t_"],True)[0][:-1]+", pair: true)")
gold("boot_gold","Fibbie, ghiere e filo della suola",bk+[place_([xz("circle(d: %s) - circle(d: %s)"%(f(DR*2),f(DR*1.56)),10,(0,0,0),2.4)]+
   ["limb(%s, d: %s)"%(f([[DR*k*math.cos(i*math.pi/8),y_,DR*k*math.sin(i*math.pi/8)] for i in range(16)]+[[DR*k,y_,0]]),f(d_)) for k,y_,d_ in ((.96,-4.4,4),(.80,-4.8,3.2))]+
   ["ball(%s, d: 3.6)"%f([DR*.88*math.cos(i*math.pi/12),-5,DR*.88*math.sin(i*math.pi/12)]) for i in range(24)],pair=True,**DA)],.4,Q("DGO",.9))
_low(None,kind="plate",shape=[(DR*math.cos(i*math.pi/7),DR*math.sin(i*math.pi/7)) for i in range(14)],on="xz",th=10,turn=list(DA["t_"]),at=list(DA["at_"]),pair=True,rim=True,disc=True)
bone("boot_discs","Dischi d'avorio",[place_([xz("circle(d: %s)"%f(DR*1.565),9,(0,0,0),2.5)]+["limb(%s, d: %s)"%(f([[DR*k*math.cos(i*math.pi/7),-4.6,DR*k*math.sin(i*math.pi/7)] for i in range(14)]+[[DR*k,-4.6,0]]),f(d_)) for k,d_ in ((.66,3),(.53,2.6))]+["cut(%s, blend: 0)"%xz(ROSE,6,(0,-4.4,0),.5)],pair=True,**DA)],.4,Q("DGO",.9))
# suola scura più larga della scarpa, tacco basso, filo d'oro nell'angolo
hide("soles","Suole",LEAD,[grp(["slab(spline(%s), 19, on: xy, round: 6.5, at: [0, 0, -3.5])"%f(sole(6)),"cut(slab(rect(300, 66, center: [170, -18]), 14, on: xy, round: 3, at: [0, 0, -13]), blend: 1.5)","cut(slab(rect(900, 900), 200, on: xy, round: 0.5, at: [0, 0, -111]), blend: 0)"],", pair: true"),"cut(boot(), blend: 0)"],.5,1.6,"",BOOT)
W_=sole(3,7); gold("welts","Filo d'oro delle suole",["limb(%s, d: 5.4, pair: true)"%f([(x,y,7.6) for x,y in W_+W_[:1]]),"cut(boot(), blend: 0)"],.4,1.2,"",BOOT)
# risvolto: piega spessa in alto, orlo doppio cucito che scende a punta sotto il disco e risale verso dietro
CF=[limbZ(CUX,0,8)+")","raise(%s, by: 3, blend: 5)"%yzs(pol([(y,z-15) for y,z in RIM]+[(300,600),(-300,600)]),170,400),R_(hem(0,16),2.8,1.8),R_(hem(19.5,23),1.4,1.4),R_(hem(6.5,9.5),-1.3,1)]+\
   [ridge([onZ(CUX,z,a) for z,a in q],20,by,14) for q,by in (([(448,-64),(420,-58),(390,-62)],3.4),([(446,96),(424,90),(404,94)],3.2),([(446,128),(420,121),(402,126)],3.4),([(446,182),(426,188),(410,184)],3),([(446,-128),(420,-120),(402,-124)],3.2))]+\
   ["cut(%s, blend: 1)"%hem(-200,0),"cut(%s, blend: 5)"%yzs(pol(RIM+[(300,700),(-300,700)]),170,400)]
hide("cuffs","Risvolti",WINE,[grp(CF,", pair: true, blend: 1.5")]+VOID+["cut(boot(), blend: 0)"],.5,Q("DU",2),"",BOOT)
def FL(P):                                                                 # ciocche più lunghe verso l'esterno e sulla punta, corte all'interno e dietro
    a=math.atan2(P[0]-171,-(P[1]-17)); return .84+.34*max(-.5,math.sin(a))+.20*math.exp(-((a-math.radians(TH0))/.5)**2)
wool("fur_cuff","Pelo dei risvolti",FURC,fur(ringZ(CUX,cuz,-6),L=47,w=10,rows=3,roll=21,lift=.36,seed=4,pair=True,k=FL),1.2,1.9)
wool("fur_ankle","Pelo delle caviglie",FURC,fur(ringZ(BTX,lambda d:141-10*math.cos(math.radians(d)),2),L=37,w=9.5,rows=3,roll=20,lift=.42,seed=5,pair=True),1.2,1.8)
# ---- INSIEME: manichino, montaggio e scheda dalla coda di gen_hunter.py, con i pezzi di questo outfit
end=src[i1:]; a_=end.index("\nP=["); b_=end.index("\n",a_+1); PP=["mannequin"]+P
exec(compile((end[:a_]+"\nP=%r"%PP+end[b_:]).replace("Outfit cacciatore, base","Outfit dell’esploratore").replace('{"title":"Try it","about":"Vedere l\'outfit girare in un bosco"}','{"title":"Try it","about":"Camminare nella neve di montagna"}').replace('{"title":"Compare hoods","about":"Quale cappuccio sta meglio"}','{"title":"Compare furs","about":"Pelo corto o folto sui bordi"}'),G,"exec"))
for q in os.listdir(R):                                                    # via i pezzi della base che questo outfit non usa
    if q.endswith(".part.txt") and q[:-9] not in PP: os.remove(os.path.join(R,q))
json.dump(LOW,open(os.path.join(R,"..","low.json"),"w")); json.dump({k:[list(p) for p in v] for k,v in LINES.items()},open(os.path.join(R,"..","lines.json"),"w"))
