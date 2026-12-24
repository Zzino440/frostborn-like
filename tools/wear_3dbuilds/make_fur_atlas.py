"""Atlante della pelliccia per le frange e i ciuffi dei capi (skill asset-outfit → references/3dbuilds.md → «Pelliccia»).

    python make_fur_atlas.py <cartella> [--size 1024] [--tone r,g,b] [--seed n] [--vary k] [--root k] [--tips k] [--point]

--vary: quanto cambia la tinta da una ciocca all'altra (1 = pelo del progetto); --root: quanto resta della luce alla radice (1 = com'è, 0,4 = radici scure); --tips: quanti ciuffetti hanno la punta nera, come nel lupo (0 = nessuno); --point: ciuffi a fiamma, pieni e chiusi in punta, per coprire superfici intere (carte di pelt.py).
Esce fur_color.png (RGBA, 2:1) e fur_normal.png, più fur_sheet.png per guardarlo. Quattro fasce (BANDS: riga della radice, riga della punta), ripetibili in orizzontale:
  A frangia lunga, davanti · B frangia più corta e scura, sotto · C 8 ciuffi staccati, uno per casella · D pelo pieno del guscio
Ogni ciocca è fatta di peli veri: larga a metà e stretta in punta, radice in ombra, punta chiara; le ciocche vicine piegano dalla stessa parte.
"""
import argparse, math, os, random
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
W,H,SS=1024,512,3
R=1                                                                           # pixel per unità: 2 con --size 2048, peli più nitidi da vicino
BANDS=dict(A=(0,176),B=(310,176),D=(310,378),C=(378,512))                      # righe in pixel su 512: le punte di una fascia toccano le punte dell'altra, così da lontano non ci finisce una radice (puntini staccati)
RAMP=[(0,(.060,.045,.033)),(.18,(.115,.088,.066)),(.45,(.215,.175,.135)),(.75,(.335,.282,.224)),(1,(.450,.390,.318))]    # lineare: radice → punta (#b3a799), provato nella luce del gioco
VARY,ROOT,TIPS=1.,1.,0.
def vary(k): return 1+(k-1)*VARY
def ramp(t): return ramp_(t)*(ROOT+(1-ROOT)*min(1,t/.62)**1.3)
def ramp_(t):
    for (a,x),(b,y) in zip(RAMP,RAMP[1:]):
        if t<=b: u=(t-a)/(b-a); return np.array(x)*(1-u)+np.array(y)*u
    return np.array(RAMP[-1][1])
srgb=lambda c:np.where(c<=.0031308,c*12.92,1.055*np.clip(c,1e-9,None)**(1/2.4)-.055)
def flow(rnd,ks=(2,3,5,7)):
    """rumore liscio che si ripete sulla larghezza, circa −1..1: le ciocche vicine si somigliano"""
    w=[(k,rnd.uniform(.5,1)/len(ks)*1.7,rnd.uniform(0,6.283)) for k in ks]; return lambda x:sum(a*math.sin(6.283185*k*x/W+p) for k,a,p in w)
class Band:
    """una fascia larga W pixel che si ripete: colore, maschera e altezza (per la normal)"""
    def __init__(s,h,rnd,solid=False):
        s.h,s.r=h,rnd; s.im=[Image.new(m,(W*SS,h*SS),0) for m in("RGB","L","L","L")]; s.d=[ImageDraw.Draw(i) for i in s.im]; s.solid=solid
    def shade(s,pts,k):
        """ombra di una ciocca su quelle già disegnate"""
        for off in (-W,0,W):
            q=[((x+off)*SS,y*SS) for x,y in pts]; x0,x1=max(0,int(min(p[0] for p in q))),min(W*SS,int(max(p[0] for p in q))+1); y0,y1=max(0,int(min(p[1] for p in q))),min(s.h*SS,int(max(p[1] for p in q))+1)
            if x1<=x0 or y1<=y0: continue
            m=Image.new("L",(x1-x0,y1-y0),0); ImageDraw.Draw(m).polygon([(x-x0,y-y0) for x,y in q],fill=int(255*k)); s.im[0].paste((30,24,20),(x0,y0),m)
    def strand(s,x,y,w,col,z):
        n=len(x); L,R_=[],[]
        for i in range(n):
            a,b=max(0,i-1),min(n-1,i+1); tx,ty=x[b]-x[a],y[b]-y[a]; l=math.hypot(tx,ty) or 1; nx,ny=-ty/l,tx/l; L.append((x[i]+nx*w[i]/2,y[i]+ny*w[i]/2)); R_.append((x[i]-nx*w[i]/2,y[i]-ny*w[i]/2))
        for off in (-W,0,W):
            if max(x)+off<-20 or min(x)+off>W+20: continue
            for i in range(n-1):
                q=[((px+off)*SS,py*SS) for px,py in (L[i],L[i+1],R_[i+1],R_[i])]; c=tuple(int(255*v) for v in np.clip(srgb((col[i]+col[i+1])/2),0,1))
                s.d[0].polygon(q,fill=c); s.d[3 if i>.66*n else 1].polygon(q,fill=255); s.d[2].polygon(q,fill=int(255*min(1,z*(1-.3*i/n)))); s.d[0].line([q[0],q[1]],fill=tuple(int(v*.84) for v in c)); s.d[2].line([q[0],q[1]],fill=int(255*z*.70))
    def tuft(s,X0,Y0,l,w,m,sway,tone,z,n,th,root,start,warm,shade,at=0):
        """un ciuffetto di n peli che finisce in una punta sola: X0(t) l'asse, largo w a un terzo; at: quanto manca della radice (0..1)"""
        r=s.r; tip=TIPS and r.random()<TIPS; wide=lambda t:(root+(1-root)*min(1,t/.30)**.8)*(1-.96*max(0,(t-.28)/.72)**1.35)
        if shade: T=[at+(1-at)*i/8 for i in range(9)]; s.shade([(X0(t)-wide(t)*w*.55+1,Y0+l*t+2) for t in T]+[(X0(t)+wide(t)*w*.60+2.5,Y0+l*t+2) for t in T[::-1]],shade)
        for u in sorted(((i+.5)/n*2-1+r.uniform(-.07,.07) for i in range(n)),key=lambda u:-abs(u)+r.uniform(-.4,.4)):
            ll=l*(1-.20*abs(u)**1.6)*r.uniform(.86,1.03); k=vary(r.uniform(.76,1.16))*(1-.20*abs(u)**2); dx=r.uniform(-.10,.10)*w; t0=at+start*r.random(); X,Y,D,C=[],[],[],[]; black=.72*(r.random()<.8) if tip else 0.
            for j in range(m): t=t0+(1-t0)*j/(m-1); X.append(X0(t)+u*w/2*wide(t)+dx*t**2); Y.append(Y0+ll*t); D.append(th*(1-.68*t**1.6)); C.append(ramp(t)*k*tone*np.array([1+warm,1,1-warm])*((1+.22*tip*min(1,t/.5))*(1-black*min(1,max(0,t-.60)/.26))))
            s.strand(X,Y,D,C,z*(1-.35*u*u))
    def lock(s,x0,w,l,y0=0,sway=0,tone=1,z=.5,n=30,th=2.1,root=.85,start=0,warm=0,shade=.30,sub=5,curl=1):
        """una ciocca: sub ciuffetti affiancati, ognuno con la sua punta, che si stringono e piegano insieme; lunga l"""
        r=s.r; curl,ph=r.uniform(-.05,.05)*l*curl,r.uniform(0,6.3); us=[(i+.5)/sub*2-1+r.uniform(-.12,.12) for i in range(sub)]; r.shuffle(us); us.sort(key=lambda u:-abs(u)+r.uniform(-.5,.5))
        for u in us:
            c,sw,q=r.uniform(.45,.80),sway+r.uniform(-.045,.045),r.uniform(-.03,.03)*l; ax=lambda t,u=u,c=c,sw=sw,q=q:x0+u*w*.40*(1-c*t**1.5)+sw*l*t**1.6+curl*math.sin(ph+3.2*t)*t+q*math.sin(2.6*t+ph)
            s.tuft(ax,y0,l*(1-.24*abs(u)**1.4)*r.uniform(.80,1.03),w/sub*r.uniform(1.35,2.0),12,sw,tone*vary(r.uniform(.82,1.17))*(1-.12*abs(u)),z*(1-.3*abs(u)),max(4,round(n/sub)),th,root,start,warm+r.uniform(-.02,.02),shade)
    def done(s):
        rgb,a,z,tip=(np.asarray(i.resize((W*R,s.h*R),Image.LANCZOS),float)/255 for i in s.im); return rgb,(np.ones_like(a) if s.solid else np.maximum(a,.62*tip)),z      # le punte, sottili, a metà alfa: da vicino passano il ritaglio, da lontano svaniscono invece di restare puntini staccati
def fringe(h,seed,rows,tone,n=30):
    """rows: (quante ciocche, larghezza, lunghezza 0..1, tono), da dietro a davanti; in alto è piena"""
    rnd=random.Random(seed); b=Band(h,rnd); hh=h-20; lean,size,hue=flow(rnd),flow(rnd,(3,5,8,11)),flow(rnd,(3,4,7,9))
    for r,(c,w,l,k) in enumerate(rows):
        order=list(range(c)); rnd.shuffle(order)
        for i in order: x=W*(i+.5*(r%2)+rnd.uniform(-.38,.38))/c; b.lock(x,w*rnd.uniform(.65,1.35),hh*min(1,l*(.86+.12*size(x)+rnd.uniform(-.13,.13))),y0=-5,sway=.17*lean(x)+rnd.uniform(-.11,.11),tone=tone*k*vary(1+.10*hue(x)+rnd.uniform(-.12,.12)),z=.3+.65*r/max(1,len(rows)-1)*rnd.uniform(.8,1),n=n,warm=.03*hue(x)+rnd.uniform(-.03,.04),root=1.)
    return b.done()
def clumps(h,seed,tone):
    """8 ciuffi staccati: radice stretta e sfrangiata, 2–4 ciocche che si aprono"""
    rnd=random.Random(seed); b=Band(h,rnd); c=W/8
    for i in range(8):
        cx=c*(i+.5); m=(3,2,4,3,2,3,4,3)[i]; sw=rnd.uniform(-.13,.13)
        for f,k in ((.78,.74),(1,1)):
            js=list(range(m)); rnd.shuffle(js)
            for j in js: o=(j-(m-1)/2)/m; b.lock(cx+o*c*.46,c*.86/m*rnd.uniform(.9,1.4),(h-16)*f*rnd.uniform(.76,1.0)*(1-.20*abs(o*2)),y0=1+10*abs(o),sway=sw+o*.40+rnd.uniform(-.08,.08),tone=tone*k*rnd.uniform(.90,1.12),z=.3+.6*(f==1),n=26,th=2.0,warm=rnd.uniform(-.03,.05),root=.62,start=.16)
    return b.done()
def locks(h,seed,tone):
    """8 ciuffi folti per coprire una superficie: tre strati di ciocche sottili, radice ad arco e sfrangiata che si perde nel pelo sotto, punte lunghe e separate"""
    rnd=random.Random(seed); b=Band(h,rnd); c=W/8
    for i in range(8):
        cx=c*(i+.5); sw=rnd.uniform(-.09,.09); top=rnd.uniform(-.3,.3)
        for m,f,k in ((7,.70,.66),(6,.86,.84),(5,1.,1.)):
            js=list(range(m)); rnd.shuffle(js)
            for j in js: o=(j-(m-1)/2+rnd.uniform(-.3,.3))/m; y=h*(.50*abs(o)**1.4+rnd.uniform(0,.08)); b.lock(cx+o*c*.80,c*rnd.uniform(.17,.27),(h-10)*f*rnd.uniform(.74,1.03)*(1-.42*abs(o-top*.4)**1.2)-y,y0=y,sway=sw-o*.16+rnd.uniform(-.10,.10),tone=tone*k*vary(rnd.uniform(.86,1.14)),z=.25+.65*f,n=54,th=.78,warm=rnd.uniform(-.03,.03),root=.62,start=.24,sub=4,curl=2.6)
    return b.done()
def solid(h,seed,tone):
    """pelo pieno per il guscio: ciocche corte che si coprono come tegole, niente radici in vista"""
    global VARY,TIPS; keep=VARY,TIPS; VARY,TIPS=min(VARY,1),0; rnd=random.Random(seed); b=Band(h,rnd,True); b.d[0].rectangle([0,0,W*SS,h*SS],fill=tuple(int(255*v) for v in srgb(ramp(.35)*tone))); b.d[2].rectangle([0,0,W*SS,h*SS],fill=60); lean=flow(rnd)
    for y in sorted((rnd.uniform(-.55,.92)*h for _ in range(560)),reverse=True): x=rnd.uniform(0,W); b.lock(x,rnd.uniform(15,30),h*rnd.uniform(.42,.70),y0=y,sway=.22*lean(x)+rnd.uniform(-.14,.14),tone=tone*rnd.uniform(.80,1.10),z=rnd.uniform(.45,.9),n=12,th=2.4,root=.6,start=.18,shade=.20,sub=3)
    VARY,TIPS=keep; return b.done()
def bleed(rgb,a):
    """il colore dei peli si allarga sotto il trasparente: niente aloni scuri nelle versioni rimpicciolite"""
    out,k=rgb*a[...,None],a.copy(); acc,w=out.copy(),k.copy()
    for s_ in (1,2,4,8,16,32):
        q=lambda x:sum(np.roll(x,(dy*s_,dx*s_),(0,1)) for dy in(-1,0,1) for dx in(-1,0,1)); o2,k2=q(out),q(k); m=w<1e-3; acc[m]=o2[m]; w[m]=k2[m]; out,k=o2,k2
    return acc/np.clip(w,1e-6,None)[...,None]
def build(tone=(1,1,1),seed=5,point=False):
    t=np.array(tone); h={k:abs(b-a) for k,(a,b) in BANDS.items()}
    parts=dict(A=fringe(h["A"],seed,[(46,40,.64,.66),(38,40,.86,.86),(29,42,1.03,1.03)],t,32),B=fringe(h["B"],seed+7,[(42,42,.76,.62),(34,42,1.02,.82)],t,30),C=(locks if point else clumps)(h["C"],seed+3,t),D=solid(h["D"],seed+4,t*.92)); rgb,a,z=(np.concatenate([parts[k][i][::-1] if BANDS[k][0]>BANDS[k][1] else parts[k][i] for k in sorted(BANDS,key=lambda k:min(BANDS[k]))],0) for i in range(3))
    for k,(y0,y1) in BANDS.items():                                             # tra una fascia e l'altra il trasparente resta pulito
        if k in "ABC": g=3 if y1>y0 else -3; a[min(y1-g,y1)*R:max(y1-g,y1)*R]=0
    a=np.clip(a*1.1-.03,0,1); zz=np.asarray(Image.fromarray((z*255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(.8)),float)/255
    gx,gy=(np.roll(zz,-1,1)-np.roll(zz,1,1))*2.2,(np.roll(zz,-1,0)-np.roll(zz,1,0))*1.0; n=np.stack([-gx,gy,np.ones_like(gx)],-1); n/=np.linalg.norm(n,axis=-1,keepdims=True); n[a<.05]=(0,0,1)
    return bleed(rgb,a),a,n
if __name__=="__main__":
    p=argparse.ArgumentParser(); p.add_argument("out"); p.add_argument("--size",type=int,default=1024); p.add_argument("--tone",default="1,1,1"); p.add_argument("--seed",type=int,default=5); p.add_argument("--vary",type=float,default=1); p.add_argument("--root",type=float,default=1); p.add_argument("--tips",type=float,default=0); p.add_argument("--point",action="store_true"); A=p.parse_args(); VARY,ROOT,TIPS=A.vary,A.root,A.tips; R=max(1,A.size//1024); SS=2*R if R>1 else SS; os.makedirs(A.out,exist_ok=True)
    rgb,a,n=build([float(v) for v in A.tone.split(",")],A.seed,A.point); im=Image.fromarray((np.clip(np.dstack([rgb,a]),0,1)*255).round().astype(np.uint8),"RGBA"); nm=Image.fromarray(((n*.5+.5)*255).round().astype(np.uint8),"RGB")
    if A.size<1024: im,nm=(i.resize((A.size,A.size//2),Image.LANCZOS) for i in (im,nm))
    im.save(os.path.join(A.out,"fur_color.png")); nm.save(os.path.join(A.out,"fur_normal.png"))
    bg=(98,62,68); q=np.asarray(im); hard=np.where((q[...,3]>=102)[...,None],q[...,:3],np.array(bg)).astype(np.uint8); small=[]
    for k in (4,8,16):                                                          # come lo vede la camera da lontano: versioni rimpicciolite, ritagliate alla stessa soglia
        s=np.asarray(im.resize((im.width//k,im.height//k),Image.BOX)); s=np.where((s[...,3]>=102)[...,None],s[...,:3],np.array(bg)).astype(np.uint8); small.append(np.asarray(Image.fromarray(s).resize((im.width//4,im.height//4),Image.NEAREST)))
    small.append(np.full_like(small[0],60)); Image.fromarray(np.concatenate([hard,np.concatenate(small,1)],0)).save(os.path.join(A.out,"fur_sheet.png")); print("ATLAS",im.size)
