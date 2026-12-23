# Aiuti e pezzi ripetuti per scrivere capi nel linguaggio di 3D Builds, comuni ai generatori (gen_<outfit>.py). Misure in mm, angoli in gradi
import math
f=lambda v:("%.1f"%v).rstrip("0").rstrip(".") if isinstance(v,(int,float)) else "["+", ".join(f(a) for a in v)+"]"
# ---- sezioni di un capo: tabelle (posizione lungo l'asse, centro a, centro b, misura a, misura b)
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
def arcs(S,z,cx0=90):                                                      # giro di una sezione: angolo <-> mm lungo il bordo, 0 a cx0
    _,_,w,d=sec(S,z); A=[0.]; st=.5
    for i in range(720): a=math.radians(cx0-180+st*(i+.5)); A.append(A[-1]+math.hypot(w/2*math.cos(a),d/2*math.sin(a))*math.radians(st))
    m=A[360]; return (lambda u:next(cx0-180+st*(i+(u+m-A[i])/(A[i+1]-A[i])) for i in range(720) if A[i]<=u+m<=A[i+1])),(lambda deg:A[int((deg-cx0+180)/st)]-m)
# ---- forme: sagome, gruppi, rilievi (alzano la superficie che c'è già)
turn=lambda *a:"turn: [%s]"%", ".join(f(v)+" deg" for v in a)
xz=lambda sh,th,at=(0,0,0),r=.5,bl=None: "slab(%s, %s, on: xz, round: %s, at: %s%s)"%(sh,f(th),f(r),f(at),"" if bl is None else ", blend: "+f(bl))
pol=lambda pts,corner=None:"polygon(%s%s)"%(f([list(p) for p in pts]),"" if corner is None else ", corner: "+f(corner))
mir=lambda pts:[(-x,z) for x,z in pts][::-1]
box=lambda x0,x1,z0,z1:"rect(%s, %s, center: [%s, %s])"%(f(x1-x0),f(z1-z0),f((x0+x1)/2),f((z0+z1)/2))
grp=lambda items,tail="":"group([\n      %s\n    ]%s)"%(",\n      ".join(items),tail)
let=lambda name,items,blend=14:"  let %s = formula(is: group([\n    %s\n  ], blend: %s))\n\n"%(name,",\n    ".join(items),f(blend))
twin=lambda name,items:let(name,[grp(items,", pair: true, blend: 12")])          # la stessa superficie, a destra e a sinistra
R_=lambda sh,by,bl=3.4:"raise(%s, by: %s, blend: %s)"%(sh,f(by),f(bl))
def off(line,d):                                                          # linea spostata di d alla sua sinistra
    o=[]
    for i,p in enumerate(line):
        a,b_=line[max(0,i-1)],line[min(len(line)-1,i+1)]; l=math.hypot(b_[0]-a[0],b_[1]-a[1]); o.append((p[0]-(b_[1]-a[1])/l*d,p[1]+(b_[0]-a[0])/l*d))
    return o
strip=lambda line,w0,w1:pol(off(line,w0)+off(line,w1)[::-1])
ring=lambda sh,w:"(%s - offset(%s, %s))"%(sh,sh,f(-w))
rim_=lambda sh,w:"(offset(%s, 6) - offset(%s, %s))"%(sh,sh,f(-w))                # bordo rialzato che esce dal taglio: se finisce sul taglio lo spigolo viene seghettato
inn=lambda sh,k=1.2:"offset(%s, %s)"%(sh,f(-k))
both=lambda pts,corner=None:pol(pts,corner)+" + "+pol(mir(pts),corner)
one=lambda items:[i.replace(", pair: true","") for i in items]             # un lato solo, poi la coppia
def ridge(pts,w,by,blend=None,pair=False,ends=.35):
    n=len(pts); w*=1.15; d=[3]+[w*(.6 if i in(1,n-2) and n>3 else 1) for i in range(1,n-1)]+[3]
    return "raise(limb(%s, d: %s%s), by: %s, blend: %s)"%(f(pts),f(d),", pair: true" if pair else "",f(by),f((blend or w*.75)*1.6))
def band(pts,w,by=3.5,blend=2,pair=False):
    return "raise(limb(%s, d: %s%s), by: %s, blend: %s)"%(f(pts),f(w),", pair: true" if pair else "",f(by),f(blend))
# ---- pezzi: borsa, fibbia, cinghia, scaglie
# Pezzi piccoli e ripetuti: nel capo da gioco si rifanno da qui (low.json, letto da outfit_low.py), ridurre la scultura li impasterebbe
LOW=[]
def rot(v,t):                                                              # come turn: in Partdown, attorno a x, poi y, poi z (gradi)
    x,y,z=v; a,b_,c_=(math.radians(q) for q in t)
    y,z=y*math.cos(a)-z*math.sin(a),y*math.sin(a)+z*math.cos(a); x,z=x*math.cos(b_)+z*math.sin(b_),-x*math.sin(b_)+z*math.cos(b_); return (x*math.cos(c_)-y*math.sin(c_),x*math.sin(c_)+y*math.cos(c_),z)
def pouch(w,h,d,at,t): # origine in alto al centro del retro, davanti verso -Y
    W=w/2; body=[(-W*.86,-2),(0,2),(W*.86,-2),(W*.98,-h*.3),(W*1.04,-h*.62),(W*.8,-h*.93),(0,-h),(-W*.8,-h*.93),(-W*1.04,-h*.62),(-W*.98,-h*.3)]
    flap=[(-W*1.3,60),(W*1.3,60),(W*1.3,-h*.2),(W*.86,-h*.42),(W*.4,-h*.54),(0,-h*.57),(-W*.4,-h*.54),(-W*.86,-h*.42),(-W*1.3,-h*.2)]
    return "group([\n      %s\n    ], at: %s, %s)"%(",\n      ".join([
        xz("spline(%s)"%f(body),d,(0,-d/2,0),d*.42),
        xz("spline(%s)"%f([(x*1.045,z*1.02+1) for x,z in body]),5,(0,-d*.56,0),2,1),                                    # cordonetto della cucitura
        "raise(%s, by: 4.5, blend: 1.2)"%xz("polygon(%s, corner: %s)"%(f(flap),f(w*.07)),60,(0,-30-d*.16,0)),            # patta
        "raise(%s, by: 4, blend: 1)"%xz("rect(%s, %s, corner: 4, center: [0, %s])"%(f(w*.16),f(h*.44),f(-h*.6)),60,(0,-30-d*.5,0)),
        "limb(%s, d: [5, 10, 5], blend: 0.5)"%f([(-w*.125,-d-8,-h*.67),(0,-d-9.5,-h*.67),(w*.125,-d-8,-h*.67)])]),f(at),turn(*t))
def buckle(w,h,b,th,at,t): return ["group([%s, %s], at: %s, %s)"%(xz("rect(%s, %s, corner: %s) - rect(%s, %s, corner: %s)"%tuple(f(v) for v in(w,h,b*1.3,w-2*b,h-2*b,b*.6)),th,(0,0,0),3),
    "limb(%s, d: [6, 5.5, 4.5], blend: 0.5)"%f([(-w/2+b/2,-th*.45,0),(0,-th*.8,0),(w/2-b*.3,-th*.5,0)]),f(at),turn(*t))]
def frame(w,h_,b_,th,at,t,pair=False): LOW.append(dict(kind="frame",w=w,h=h_,bar=b_,th=th,at=list(at),turn=list(t),pair=pair)); return buckle(w,h_,b_,th,at,t)
def small(S_,z,deg,k,w,h_,tilt=0):                                         # fibbietta su una cinghia della gamba, a coppia
    cx,cy,w_,d_=sec(S_,z); a=math.radians(deg); nx,ny=math.sin(a)/w_,-math.cos(a)/d_; l=math.hypot(nx,ny); nx,ny=nx/l,ny/l
    q=frame(w,h_,4.5,5,(cx+w_/2*math.sin(a)+nx*k,cy-d_/2*math.cos(a)+ny*k,z),(tilt,0,math.degrees(math.atan2(nx,-ny))),True)[0]; return [q[:-1]+", pair: true)"]
ringat=lambda at,w,turn_,big=(260,300):"slab(rect(%s, %s), %s, on: xy, round: 1.5, at: %s, turn: [%s deg, %s deg, 0])"%(f(big[0]),f(big[1]),f(w),f(at),f(turn_[0]),f(turn_[1]))
def lowring(at,w,t,n,far,pair=True,start=0):                               # cinghia attorno a qualcosa: raggi dall'esterno verso il centro, la scultura dice dove sta il cuoio
    LOW.append(dict(kind="band",half=w/2,closed=True,pair=pair,rays=[[[a_+q*far for a_,q in zip(at,d)],[-q for q in d],rot((0,0,1),t)] for d in (rot((math.sin(i*2*math.pi/n+start),-math.cos(i*2*math.pi/n+start),0),t) for i in range(n))]))
SCALE=[(0,-.5),(.2,-.45),(.36,-.32),(.46,-.13),(.5,.12)]                    # mezza scaglia: fondo quasi tondo. Niente "corner": gli archi pesano sul tetto di punti del programma
def scale(W,L,axis="z",S_=SCALE,raw=False):                                # sagoma di una scaglia, punta in basso (z) o verso la mano (x), origine a metà
    p=[(x*W,z*L) for x,z in S_]+[(.44*W,.5*L)]; p=[(-x,z) for x,z in p[:0:-1]]+p; p=p if axis=="z" else [(-z,x) for x,z in p]
    return p if raw else pol(p)
SCALE_LOW=[(0,-.5),(.36,-.32),(.5,.12)]                                    # la stessa scaglia nel capo da gioco
def low(u,W,L):                                                            # profilo in basso di una scaglia a u mm dal suo asse
    u=abs(u)/W
    for (a,za),(b_,zb) in zip(SCALE,SCALE[1:]):
        if u<=b_: return (za+(u-a)/(b_-a)*(zb-za))*L
    return None
def plates(S_,pts,W,L,k=2.8,tilt=9,th=3.4,pair=True,yaw=3.5):              # pts: (quota, angolo). Ogni scaglia: sulla superficie, girata come lei, con la punta staccata
    o=[]
    for z,deg in pts:
        cx,cy,w,d=sec(S_,z); a=math.radians(deg); nx,ny=math.sin(a)/w,-math.cos(a)/d; l=math.hypot(nx,ny); nx,ny=nx/l,ny/l
        p0,p1=onZ(S_,z-12,deg),onZ(S_,z+12,deg); sl=math.degrees(math.atan2((p0[0]-p1[0])*nx+(p0[1]-p1[1])*ny,24))
        LOW.append(dict(kind="plate",shape=scale(W,L,"z",SCALE_LOW,True),on="xz",th=th,turn=[-sl-tilt,0,math.degrees(math.atan2(nx,-ny))+yaw],at=[cx+w/2*math.sin(a)+nx*k,cy-d/2*math.cos(a)+ny*k,z],pair=pair))
        o.append("slab(%s, %s, on: xz, round: 1.1, turn: [%s deg, 0, %s deg], at: %s%s)"%(scale(W,L),f(th),f(-sl-tilt),f(math.degrees(math.atan2(nx,-ny))+yaw),f((cx+w/2*math.sin(a)+nx*k,cy-d/2*math.cos(a)+ny*k,z)),", pair: true" if pair else ""))
    return o
