"""Tre calci del PG costruiti a chiavi: volante, girato in aria, di sfondamento. Qui le pose, build_kicks.py le mette sullo scheletro.

Mondo: -y = davanti (verso il bersaglio), z = su, x = sinistra del PG; metri, secondi, gradi. Le direzioni di busto, cosce e
ginocchia sono nel riquadro girato di 'yaw'. Per ogni colpo in K:
  T durata, imp istante dell'impatto, air (stacco, atterraggio, altezza del bacino ai due capi, altezza del salto)
  yaw giro del corpo; pel e che inclinazione di bacino e torace (di lato, indietro); twist torsione delle spalle; head, headyaw testa
  xy e z posizione del bacino; arms braccia (pose qui sotto)
  L e R gambe: w 0 = piede piantato, 1 = gamba libera; plant (x, y, rotazione, tallone alzato, altezza);
               thigh direzione della coscia, flex ginocchio, cap verso della rotula, ank caviglia (+ = punta)
Solo numpy e mathutils: gira col Python di Blender.
"""
import numpy as np
from mathutils import Matrix

A=np.array
def n(v): v=A(v,float); return v/np.linalg.norm(v,axis=-1,keepdims=True)
def fr(a,b):
    """Terna con a, b reso perpendicolare ad a, a x b."""
    a=n(a);b=n(b-a*np.dot(a,b));return np.stack([a,b,np.cross(a,b)],1)
def rot(ax,deg):
    ax=n(ax);t=np.radians(deg);K=A([[0,-ax[2],ax[1]],[ax[2],0,-ax[0]],[-ax[1],ax[0],0]]);return np.eye(3)+np.sin(t)*K+(1-np.cos(t))*K@K
def tilt(tx,ty,yaw):
    """Giro 'yaw' attorno alla verticale, poi inclinazione verso (tx, ty)."""
    m=np.hypot(tx,ty);R=rot([0,0,1],yaw)
    return R if m<1e-6 else rot(np.cross([0,0,1],[tx,ty,0]),m)@R
def slerp(R0,R1,w): return A(Matrix(R0.tolist()).to_quaternion().slerp(Matrix(R1.tolist()).to_quaternion(),w).to_matrix())
def rotvec(R):
    q=Matrix(R.tolist()).to_quaternion();q=-q if q.w<0 else q;ax,an=q.to_axis_angle();return A(ax)*an
def from_rotvec(v):
    m=np.linalg.norm(v);return np.eye(3) if m<1e-9 else rot(v/m,np.degrees(m))
def pchip(x,y,q):
    """Interpolazione monotona (Fritsch-Carlson): passa per le chiavi senza superarle."""
    h=np.diff(x);d=np.diff(y,axis=0)/h[:,None];m=np.zeros_like(y)
    if len(x)==2:m[:]=d[0]
    else:
        w1=(2*h[1:]+h[:-1])[:,None];w2=(h[1:]+2*h[:-1])[:,None];a,b=d[:-1],d[1:];ok=a*b>0
        m[1:-1]=np.where(ok,(w1+w2)/(w1/np.where(ok,a,1)+w2/np.where(ok,b,1)),0)
        def end(h0,h1,d0,d1):
            e=((2*h0+h1)*d0-h0*d1)/(h0+h1);e=np.where(np.sign(e)!=np.sign(d0),0,e)
            return np.where((np.sign(d0)!=np.sign(d1))&(abs(e)>3*abs(d0)),3*d0,e)
        m[0]=end(h[0],h[1],d[0],d[1]);m[-1]=end(h[-1],h[-2],d[-1],d[-2])
    k=np.clip(np.searchsorted(x,q,side='right')-1,0,len(h)-1);H=h[k][:,None];t=((q-x[k])/h[k])[:,None]
    return (1+2*t)*(1-t)**2*y[k]+t*(1-t)**2*H*m[k]+t*t*(3-2*t)*y[k+1]+t*t*(t-1)*H*m[k+1]
def smooth(v,s):
    r=int(4*s+.5)
    if r<1:return v
    k=np.exp(-.5*(np.arange(-r,r+1)/s)**2);k/=k.sum();p=np.pad(v,((r,r),(0,0)),mode='edge')
    return np.stack([np.convolve(p[:,i],k,'valid') for i in range(v.shape[1])],1)
FPS=60
# braccia, nello spazio del torace: braccio sin, avambraccio sin, destro, destro
GU=((.30,-.45,-.84),(-.30,-.62,.72),(-.34,-.18,-.92),(.30,-.72,.62))          # guardia
BK=((.45,.62,-.64),(.25,-.35,-.9),(-.45,.62,-.64),(-.25,-.35,-.9))            # braccia tirate indietro
UP=((.55,-.72,.2),(-.25,-.6,.75),(-.5,-.55,-.1),(.1,-.65,.75))                # slancio in alto
SK=((.55,-.35,-.75),(-.55,-.6,.58),(-.9,-.15,-.12),(-.72,-.45,-.5))            # laterale: destro lungo la gamba, sinistro in guardia
WD=((.88,.1,-.1),(.45,-.75,.35),(-.75,.35,-.35),(-.35,-.7,.3))                # aperte per l'equilibrio
WR=((.25,-.8,-.4),(-.85,-.35,.2),(-.2,-.75,-.5),(.8,-.45,.25))                # raccolte al petto (giro)
PL=((.62,.45,-.62),(.3,-.75,-.4),(-.62,.5,-.6),(-.3,-.7,-.5))                 # strappo indietro (sfondamento)
LD=((.72,-.35,-.5),(.0,-.95,.0),(-.72,-.1,-.62),(-.05,-.95,-.2))              # atterraggio
K={}
# piede fermo: x, y, rotazione, tallone alzato, altezza
K['calcio_volante']=dict(T=1.3,imp=.55,air=(.30,.80,.95,.98,.36),
 yaw={0:0,.14:-8,.26:12,.38:62,.48:90,.64:92,.8:70,.95:38,1.12:10,1.3:0},
 pel={0:(0,-4),.16:(0,-20),.28:(3,-8),.40:(16,-2),.5:(36,0),.56:(43,2),.66:(40,2),.8:(12,-8),.9:(2,-22),1.06:(0,-12),1.3:(0,-4)},
 che={0:(0,-5),.16:(-3,-34),.28:(5,-8),.40:(22,-4),.5:(40,0),.56:(48,2),.66:(46,0),.8:(16,-16),.92:(0,-38),1.08:(0,-18),1.3:(0,-5)},
 twist={0:0,.14:-16,.28:10,.42:-6,.55:-22,.66:-18,.85:0,1.3:0},
 head={0:(0,0,0),.2:(0,-6,0),.5:(12,-2,12),.7:(12,-4,12),.92:(0,-14,4),1.3:(0,0,0)},
 xy={0:(0,0),.16:(0,-.08),.30:(.0,-.34),.80:(.0,-1.42),.94:(0,-1.52),1.3:(0,-1.56)},
 z={0:.96,.1:.90,.18:.77,.24:.80,.9:.72,1.0:.76,1.14:.90,1.3:.96},
 arms={0:GU,.15:BK,.30:UP,.42:WR,.52:SK,.66:SK,.82:LD,.96:LD,1.2:GU,1.3:GU},
 L=dict(w={0:0,.29:0,.36:1,.70:1,.80:0},plant={0:(.1,-.16,8,0,0),.31:(.1,-.16,8,42,0),.40:(.06,-1.40,40,10,0),.80:(.06,-1.40,40,14,0),.86:(.06,-1.40,40,0,0),1.0:(.06,-1.42,36,0,0),1.12:(.09,-1.62,16,10,.05),1.24:(.1,-1.72,8,0,0),1.3:(.1,-1.72,8,0,0)},
  thigh={0:(.05,-.4,-.9),.32:(.1,.15,-1),.42:(-.1,-.5,-.85),.52:(-.5,-.62,-.6),.64:(-.46,-.6,-.65),.76:(.0,-.25,-.97)},flex={0:20,.32:14,.42:92,.52:128,.64:122,.78:14},cap={0:(0,-1,0),.42:(-.2,-.9,.3),.52:(-.62,-.55,.5),.64:(-.6,-.6,.5),.78:(.1,-1,0)},ank={0:0,.32:35,.52:20,.76:14}),
 R=dict(w={0:0,.12:0,.2:1,.90:1,1.0:0},plant={0:(-.12,.22,-28,0,0),.12:(-.12,.22,-28,30,0),.3:(-.12,-1.3,-28,0,0),1.0:(-.16,-1.22,-34,18,0),1.1:(-.14,-1.32,-28,0,0),1.3:(-.12,-1.34,-28,0,0)},
  thigh={0:(-.1,.1,-1),.2:(-.05,-.1,-1),.30:(-.1,-.88,.1),.42:(-.42,-.72,.52),.48:(-.72,-.4,.52),.55:(-.965,-.05,.2),.64:(-.96,-.08,.2),.74:(-.72,-.5,-.1),.86:(-.4,-.15,-.9),.95:(-.25,.1,-.95)},
  flex={0:15,.2:60,.30:112,.42:128,.48:112,.55:2,.64:6,.74:70,.86:55,.95:35},cap={0:(0,-1,0),.30:(-.1,-.3,1),.42:(.1,-.55,.8),.55:(.2,-.85,.45),.74:(0,-.7,.7),.95:(-.3,-.95,0)},ank={0:0,.2:30,.48:-8,.55:-12,.7:5,.95:20}))
K['calcio_girato_in_aria']=dict(T=1.42,imp=.62,air=(.36,.88,.95,.98,.34),
 yaw={0:0,.18:22,.30:-20,.42:-110,.52:-190,.62:-268,.72:-312,.88:-348,1.02:-362,1.2:-360,1.42:-360},
 pel={0:(0,-4),.2:(3,-20),.34:(2,-6),.46:(14,2),.56:(30,3),.64:(36,3),.74:(30,0),.88:(8,-8),.98:(0,-22),1.16:(0,-12),1.42:(0,-4)},
 che={0:(0,-5),.2:(4,-34),.34:(3,-6),.46:(20,2),.56:(38,3),.64:(44,3),.74:(38,-2),.88:(12,-16),1.0:(0,-38),1.18:(0,-18),1.42:(0,-5)},
 twist={0:0,.2:28,.32:-22,.46:-34,.58:-12,.68:16,.88:8,1.42:0},
 headyaw={0:0,.2:0,.33:-38,.42:-150,.50:-262,.58:-338,.66:-354,.8:-360,1.42:-360},
 head={0:(0,0,0),.2:(0,-6,0),.45:(4,0,0),.64:(10,-2,0),1.0:(0,-14,0),1.42:(0,0,0)},
 xy={0:(0,0),.18:(0,.03),.36:(0,-.22),.88:(0,-.95),1.02:(0,-1.04),1.42:(0,-1.06)},
 z={0:.96,.12:.90,.23:.75,.3:.80,.98:.72,1.08:.76,1.24:.90,1.42:.96},
 arms={0:GU,.2:((-.35,-.85,-.35),(-.85,-.35,.2),(-.7,.6,-.35),(-.5,-.6,-.4)),.34:WD,.46:WR,.56:WR,.64:WD,.76:WD,.9:LD,1.04:LD,1.3:GU,1.42:GU},
 L=dict(w={0:0,.35:0,.42:1,.78:1,.88:0},plant={0:(.1,-.16,8,0,0),.22:(.1,-.16,8,0,0),.37:(.1,-.16,-46,42,0),.48:(.05,-.92,-20,10,0),.88:(.05,-.92,-20,14,0),.94:(.05,-.92,-10,0,0),1.08:(.05,-.94,0,0,0),1.22:(.09,-1.12,8,10,.05),1.34:(.1,-1.22,8,0,0),1.42:(.1,-1.22,8,0,0)},
  thigh={0:(.05,-.4,-.9),.38:(.12,.1,-1),.5:(.12,-.6,-.75),.62:(.08,-.72,-.66),.74:(.1,-.5,-.85),.86:(.08,-.18,-.98)},flex={0:20,.38:14,.5:84,.62:100,.74:70,.87:14},cap={0:(0,-1,0),.62:(.15,-.8,.55),.87:(.1,-1,0)},ank={0:0,.38:35,.62:22,.86:14}),
 R=dict(w={0:0,.24:0,.34:1,.98:1,1.08:0},plant={0:(-.12,.22,-28,0,0),.24:(-.12,.22,-20,34,0),.4:(-.14,-.8,-28,0,0),1.08:(-.18,-.70,-36,18,0),1.18:(-.14,-.82,-28,0,0),1.42:(-.12,-.84,-28,0,0)},
  thigh={0:(-.1,.1,-1),.32:(-.12,-.3,-.95),.42:(-.3,-.8,.1),.52:(-.68,-.62,.25),.58:(-.92,-.25,.28),.64:(-.96,.08,.24),.72:(-.93,.22,.05),.82:(-.7,-.1,-.65),.94:(-.4,.05,-.9),1.04:(-.25,.1,-.95)},
  flex={0:15,.32:55,.42:108,.52:104,.58:26,.62:4,.68:12,.76:58,.88:55,1.04:35},cap={0:(0,-1,0),.42:(-.1,-.4,.9),.52:(.1,-.75,.6),.62:(.25,-.95,.25),.76:(.1,-.95,.3),1.04:(-.3,-.95,0)},ank={0:0,.32:30,.55:0,.64:18,.8:8,1.04:20}))
K['calcio_sfondamento']=dict(T=1.2,imp=.45,air=None,
 yaw={0:0,.16:-14,.30:-4,.45:24,.58:22,.75:6,1.2:0},
 pel={0:(0,-4),.16:(0,-12),.30:(3,10),.40:(4,18),.46:(4,20),.60:(4,16),.76:(0,-16),.88:(0,-18),1.2:(0,-4)},
 che={0:(0,-5),.16:(0,-20),.30:(3,4),.40:(5,24),.47:(5,30),.60:(4,22),.76:(0,-26),.90:(0,-28),1.2:(0,-5)},
 twist={0:0,.16:-14,.30:6,.45:-20,.6:-14,.8:6,1.2:0},
 head={0:(0,0,0),.2:(0,-6,0),.46:(0,4,0),.8:(0,-12,0),1.2:(0,0,0)},
 xy={0:(0,0),.16:(.02,-.06),.30:(.05,-.10),.46:(.06,-.27),.58:(.05,-.33),.74:(0,-.62),.9:(0,-.72),1.2:(0,-.74)},
 z={0:.96,.16:.86,.30:.93,.46:.955,.6:.93,.76:.80,.86:.77,1.02:.88,1.2:.96},
 arms={0:GU,.16:((.35,-.75,-.55),(-.4,-.7,.55),(-.5,.3,-.8),(-.1,-.9,-.1)),.30:UP,.45:PL,.58:PL,.76:LD,.9:LD,1.1:GU,1.2:GU},
 L=dict(w={0:0,1.2:0},plant={0:(.1,-.16,8,0,0),.28:(.1,-.16,18,0,0),.46:(.1,-.16,34,14,0),.60:(.1,-.16,30,16,0),.74:(.1,-.16,22,38,0),.80:(.1,-.2,20,40,.03),.96:(.1,-.82,10,8,.05),1.06:(.1,-.90,8,0,0),1.2:(.1,-.90,8,0,0)},thigh={0:(0,0,-1)},flex={0:5},cap={0:(0,-1,0)},ank={0:0}),
 R=dict(w={0:0,.13:0,.22:1,.62:1,.74:0},plant={0:(-.12,.22,-28,0,0),.13:(-.12,.22,-28,34,0),.3:(-.14,-.78,-10,0,0),.76:(-.14,-.78,-10,-6,0),.9:(-.14,-.76,-20,0,0),.98:(-.14,-.74,-24,16,0),1.08:(-.12,-.52,-28,0,0),1.2:(-.12,-.52,-28,0,0)},
  thigh={0:(-.1,.1,-1),.2:(-.1,-.45,-.9),.32:(-.12,-.86,.5),.39:(-.08,-.9,.44),.45:(-.05,-.97,.2),.56:(-.05,-.98,.16),.64:(-.08,-.9,-.25),.74:(-.1,-.75,-.65)},
  flex={0:15,.2:92,.32:126,.39:92,.45:3,.56:5,.64:28,.74:32},cap={0:(0,-1,0),.32:(-.1,-.4,.9),.45:(-.1,-.1,1),.74:(-.1,-.8,.5)},ank={0:0,.2:25,.36:-10,.45:-14,.58:-10,.74:0}))
def ev(k,ts,sm=.010):
    x=A(sorted(k),float);y=A([np.ravel(k[a]) for a in sorted(k)],float)
    if len(x)==1:return np.repeat(y,len(ts),0)
    g=np.arange(ts[0]-.2,ts[-1]+.2,1/480);v=smooth(pchip(x,y,np.clip(g,x[0],x[-1])),sm*480)
    return np.stack([np.interp(ts,g,v[:,i]) for i in range(v.shape[1])],1)
def solve(name,J):
    k=K[name];ts=np.arange(0,k['T']+1e-6,1/FPS);N=len(ts)
    z=dict(k['z'])
    if k['air']:
        a,b,z0,z1,h=k['air']
        for s in np.linspace(0,1,13):z[a+(b-a)*s]=z0+(z1-z0)*s+4*h*s*(1-s)
    c={a:ev(k[a],ts) for a in('yaw','pel','twist','head','xy')};c['z']=ev(z,ts,.008)
    c['che']=ev(k['che'],ts-.012)       # il busto segue il bacino di un soffio
    hy=ev(k['headyaw'],ts)[:,0] if 'headyaw' in k else np.zeros(N)
    ar=ev(k['arms'],ts-.015,.014).reshape(N,4,3)
    leg={s:{a:ev(k[s][a],ts,.007) for a in('w','plant','thigh','flex','cap','ank')} for s in'LR'}
    L1=np.linalg.norm(J['B-shin.L']-J['B-thigh.L']);L2=np.linalg.norm(J['B-foot.L']-J['B-shin.L']);LL=L1+L2;R=LL*.978
    names=['B-hips','B-spine','B-chest','B-neck','B-head']+[b+s for b in('B-shoulder.','B-upperArm.','B-forearm.','B-hand.','B-thigh.','B-shin.','B-foot.','B-toe.')for s in'LR']
    D={b:np.zeros((N,3,3)) for b in names};pos=np.zeros((N,3));Y=A([0,-1.,0]);rz=lambda d:rot([0,0,1],d)
    ftoe=A([0,-.13,-.065])
    for i in range(N):
        yw=c['yaw'][i,0];tw=c['twist'][i,0];F=rz(yw)
        P=F@tilt(*c['pel'][i],0);C=F@tilt(*c['che'][i],0)@rz(tw);M=F@tilt(*(.5*(c['pel'][i]+c['che'][i])),0)@rz(tw/2)
        H=rz(hy[i])@tilt(0,c['head'][i,1],c['head'][i,2])
        # la testa guarda il bersaglio ma resta entro 72 gradi dal torace
        rv=rotvec(C.T@H);m=np.linalg.norm(rv);lim=np.radians(72)
        if m>lim*.8:rv=rv/m*(lim*.8+lim*.2*np.tanh((m-lim*.8)/(lim*.2)))
        H=C@from_rotvec(rv);Nk=C@from_rotvec(rv*.45)
        for b,m_ in zip(names,(P,M,C,Nk,H)):D[b][i]=m_
        q=A([*c['xy'][i],c['z'][i,0]])
        hip=lambda s:q+P@(J['B-thigh.'+s]-J['B-hips']);pl={}
        for s in'LR':
            x,y,ya,roll,lz=leg[s]['plant'][i];Rf=rz(ya)@rot([1,0,0],roll)
            ball=A([x,y,.009+lz])+rz(ya)@A([0,-.13,0])
            pl[s]=(ball-Rf@ftoe,Rf)
        for _ in range(3):
            for s in'LR':
                w=np.clip(leg[s]['w'][i,0],0,1);ww=1-min(w/.5,1);ww=ww*ww*(3-2*ww);t=pl[s][0];h=hip(s)
                dx=min(np.linalg.norm((h-t)[:2]),R*.98);mx=t[2]+np.sqrt(R*R-dx*dx)
                if h[2]>mx:q=q-A([0,0,(h[2]-mx)*ww])
        pos[i]=q-J['B-hips']
        for j,(s,sg) in enumerate((('L',1),('R',-1))):
            u0=n(ar[i,2*j]);f0=n(ar[i,2*j+1]);u=C@u0;f=C@f0
            fl=f-u*np.dot(f,u);back=C@A([0,-1,.3]);fl=n(fl+.15*(back-u*np.dot(back,u)))
            D['B-shoulder.'+s][i]=C@rot([0,1,0],-sg*np.clip((u0[2]+.5)*14,0,16))
            a0=n(J['B-forearm.'+s]-J['B-upperArm.'+s]);b0=n(J['B-hand.'+s]-J['B-forearm.'+s])
            Fu=fr(u,fl);D['B-upperArm.'+s][i]=Fu@fr(a0,Y).T;ax=Fu[:,2]
            ang=np.clip(np.arctan2(np.dot(f,Fu[:,1]),np.dot(f,u)),.08,2.4);f2=Fu[:,0]*np.cos(ang)+Fu[:,1]*np.sin(ang)
            D['B-forearm.'+s][i]=D['B-hand.'+s][i]=fr(f2,np.cross(ax,f2))@fr(b0,Y).T
            # gamba
            g=leg[s];w=float(np.clip(g['w'][i,0],0,1));h=hip(s);th=F@n(g['thigh'][i]);cap=F@g['cap'][i];fx=np.radians(g['flex'][i,0])
            G=fr(th,cap);sh=G[:,0]*np.cos(fx)-G[:,1]*np.sin(fx);tg=pl[s][0]*(1-w)+(h+th*L1+sh*L2)*w
            GG=fr(sh,G[:,0]*np.sin(fx)+G[:,1]*np.cos(fx));Kf=GG@fr(n(J['B-foot.'+s]-J['B-shin.'+s]),Y).T@rot([1,0,0],g['ank'][i,0])
            Of=slerp(pl[s][1],Kf,w)
            if w>0:
                low=min((Of@A(p))[2] for p in((0,-.13,-.065),(0,.06,-.07),(0,-.2,-.06 if w>.3 else 0)));tg[2]=max(tg[2],-low+.004)
            v=tg-h;dl=np.linalg.norm(v);dl=dl if dl<.97*LL else LL*(.97+.0295*(1-np.exp(-(dl/LL-.97)/.0295)));dl=max(dl,.32);v=n(v)
            pole=n(n(rz(g['plant'][i,2])@Y+.4*(F@Y))*(1-w)+G[:,1]*w)
            al=np.arccos(np.clip((L1*L1+dl*dl-L2*L2)/(2*L1*dl),-1,1));Fv=fr(v,pole);td=v*np.cos(al)+Fv[:,1]*np.sin(al);sd=n(v*dl-td*L1);axis=Fv[:,2]
            t0=n(J['B-shin.'+s]-J['B-thigh.'+s]);s0=n(J['B-foot.'+s]-J['B-shin.'+s])
            D['B-thigh.'+s][i]=fr(td,np.cross(axis,td))@fr(t0,Y).T
            Ds=fr(sd,np.cross(axis,sd))@fr(s0,Y).T;D['B-shin.'+s][i]=Ds
            D['B-foot.'+s][i]=slerp(pl[s][1],Ds@rot([1,0,0],g['ank'][i,0]),w)
            D['B-toe.'+s][i]=slerp(rz(g['plant'][i,2]) if g['plant'][i,3]>0 else pl[s][1],D['B-foot.'+s][i],w)
    return ts,D,pos
