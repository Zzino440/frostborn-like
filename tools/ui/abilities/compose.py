"""Icone delle abilità (mosse, schivata, urli): il PG vero nella posa vera della mossa, in acciaio chiaro, con una luce sola del colore del potere.

Colori (art/style-guide.md → «Interfaccia»): oro = colpo forte, ghiaccio = movimento, voce e lupo, brace = fuoco, giallo pallido = fulmine,
muschio = radici, pietra = pelle di pietra. Le figure le scatta Godot (render_figures.gd, soggetti in figures.json); qui si compongono.

    python3 tools/ui/abilities/compose.py [nome …]      → art/ui/abilities/<nome>.png (528 px), poi tools/ui/bake_ui_atlas.gd
"""
import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

HERE=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','..','..','art','ui','abilities')
D=os.path.join(HERE,'figures','')
N=800; K=N/100.0
YY,XX=np.mgrid[0:N,0:N].astype(np.float32)/K
RAMPS=dict(
 gold=[(0,(140,58,8)),(.3,(238,138,36)),(.62,(255,204,104)),(1,(255,248,222))],
 ember=[(0,(120,18,6)),(.3,(236,70,24)),(.62,(255,158,60)),(1,(255,242,200))],
 ice=[(0,(14,58,92)),(.3,(70,166,216)),(.62,(156,222,250)),(1,(246,253,255))],
 volt=[(0,(70,62,20)),(.3,(232,190,64)),(.62,(255,236,140)),(1,(255,255,244))],
 moss=[(0,(14,52,18)),(.3,(86,156,60)),(.62,(172,220,108)),(1,(242,255,208))],
 mist=[(0,(30,44,86)),(.3,(100,130,200)),(.62,(172,202,246)),(1,(247,251,255))],
 roar=[(0,(44,56,70)),(.3,(142,172,196)),(.62,(206,226,240)),(1,(255,255,255))],
 stone=[(0,(66,48,30)),(.3,(170,130,86)),(.62,(226,194,146)),(1,(255,246,224))])
def zero(): return np.zeros((N,N),np.float32)
def box(a,r):
    r=max(int(r),1); w=2*r+1
    for ax in (0,1):
        p=np.pad(a,[(r+1,r) if i==ax else (0,0) for i in (0,1)],mode='constant')
        c=np.cumsum(p,axis=ax,dtype=np.float64)
        a=((np.take(c,range(w,c.shape[ax]),ax)-np.take(c,range(0,c.shape[ax]-w),ax))/w).astype(np.float32)
    return a
def blur(a,units):
    r=units*K*0.6
    for _ in range(3): a=box(a,r)
    return a
def poly(a,pts,v=1.0,mode='max'):
    im=Image.new('F',(N,N),0); ImageDraw.Draw(im).polygon([(x*K,y*K) for x,y in pts],fill=float(v))
    b=np.asarray(im); return np.maximum(a,b) if mode=='max' else a+b
RNG=np.random.RandomState(11).rand(64)
def strip(left,right,ints,edge=0.0,bands=22,a=None,hair=0.0):
    """nastro fra due bordi: left = bordo acceso, right = bordo che sfuma; ints = intensità lungo la scia"""
    a=zero() if a is None else a
    im=Image.new('F',(N,N),0); d=ImageDraw.Draw(im)
    n=len(left)
    for j in range(bands):
        f0,f1=j/bands,(j+1)/bands; v=((1-(j+.5)/bands)**1.35*(1-edge)+edge)*(1-hair*RNG[j%64])
        for i in range(n-1):
            q=[]
            for (k,f) in ((i,f0),(i+1,f0),(i+1,f1),(i,f1)):
                q.append(((left[k][0]+(right[k][0]-left[k][0])*f)*K,(left[k][1]+(right[k][1]-left[k][1])*f)*K))
            d.polygon(q,fill=float(v*(ints[i]+ints[i+1])/2))
    return np.maximum(a,np.asarray(im))
def arc(cx,cy,rx,ry,a0,a1,w,taper=1.0,tilt=0,bands=22,edge=0.0,n=120,wtail=.15,i0=0.0,a=None,hair=.35,head=.04):
    """scia ad arco: testa in a1; bordo acceso fuori"""
    L,R,I=[],[],[]
    t=math.radians(tilt)
    for i in range(n+1):
        u=i/n; an=math.radians(a0+(a1-a0)*u)
        ww=w*(wtail+(1-wtail)*u**.8)
        x,y=math.cos(an),math.sin(an)
        ex,ey=rx*x,ry*y; k=1-ww/max(rx,1e-3); ix,iy=(rx-ww)*x,(ry-ww*ry/rx)*y
        L.append((cx+ex*math.cos(t)-ey*math.sin(t),cy+ex*math.sin(t)+ey*math.cos(t)))
        R.append((cx+ix*math.cos(t)-iy*math.sin(t),cy+ix*math.sin(t)+iy*math.cos(t)))
        I.append((i0+(1-i0)*u**taper)*min(1,(1-u)/max(head,1e-4)+.0) if head else i0+(1-i0)*u**taper)
    return strip(L,R,I,edge,bands,a,hair)
def bez(p,n=60):
    out=[]
    for i in range(n+1):
        t=i/n; m=1-t
        out.append((m**3*p[0][0]+3*m*m*t*p[1][0]+3*m*t*t*p[2][0]+t**3*p[3][0],m**3*p[0][1]+3*m*m*t*p[1][1]+3*m*t*t*p[2][1]+t**3*p[3][1]))
    return out
def ribbon(path,w0,w1,i0=0.0,i1=1.0,a=None,taper=1.0,soft=True):
    """scia lungo una curva: larga w0→w1, simmetrica, più accesa al centro"""
    n=len(path); C,A,B,I=[],[],[],[]
    for i,(x,y) in enumerate(path):
        x0,y0=path[max(i-1,0)]; x1,y1=path[min(i+1,n-1)]; l=math.hypot(x1-x0,y1-y0) or 1
        nx,ny=-(y1-y0)/l,(x1-x0)/l; u=i/(n-1); w=(w0+(w1-w0)*u)/2
        C.append((x,y)); A.append((x+nx*w,y+ny*w)); B.append((x-nx*w,y-ny*w)); I.append(i0+(i1-i0)*u**taper)
    a=strip(C,A,I,0 if soft else 1,10,a); return strip(C,B,I,0 if soft else 1,10,a)
def ramp(E,name):
    st=RAMPS[name]; e=np.clip(E,0,1); xs=[s[0] for s in st]
    return np.stack([np.interp(e,xs,[s[1][c] for s in st]) for c in range(3)],-1).astype(np.float32)
class Icon:
    def __init__(s): s.rgb=np.zeros((N,N,3),np.float32); s.a=zero()
    def over(s,rgb,a):
        a=np.clip(a,0,1); o=a+s.a*(1-a); d=np.maximum(o,1e-5)[...,None]
        s.rgb=(rgb*a[...,None]+s.rgb*(s.a*(1-a))[...,None])/d; s.a=o
    def light(s,E,name,gain=2.4,glow=0.0,gr=3.0,cap=1.0):
        """energia → colore caldo al centro, trasparente ai bordi"""
        if glow: E=E+blur(E,gr)*glow
        s.over(ramp(E,name),(1-np.exp(-gain*E))*cap)
    def back(s,name,cx=50,cy=50,r=46,a=.42,lvl=.3):
        d=np.hypot(XX-cx,YY-cy)/r; g=np.clip(1-d,0,1)**1.4
        s.over(ramp(np.full((N,N),lvl,np.float32),name),g*a)
    def shade(s,m,r=2.6,a=.8,col=(6,10,15)):
        s.over(np.broadcast_to(np.array(col,np.float32),(N,N,3)),np.clip(blur(m,r)*1.6,0,1)*a)
    def out(s,size,r=48.5):
        d=np.hypot(XX-50,YY-50); m=np.clip((r-d)/1.2,0,1)
        im=Image.fromarray(np.dstack([np.clip(s.rgb,0,255),np.clip(s.a*m,0,1)*255]).astype(np.uint8),'RGBA')
        # riduzione in premoltiplicato
        p=np.asarray(im).astype(np.float32); al=p[...,3:]/255; q=np.dstack([p[...,:3]*al,p[...,3:]])
        chans=[Image.fromarray(q[...,c]).resize((size,size),Image.LANCZOS) for c in range(4)]
        z=np.dstack([np.asarray(c) for c in chans]); z=np.clip(z,0,255); al=np.maximum(z[...,3:]/255,1e-4)
        return Image.fromarray(np.dstack([np.clip(z[...,:3]/al,0,255),z[...,3:]]).astype(np.uint8),'RGBA')
def fig(name,cx,cy,h=None,w=None,rot=0,flip=False,crop=None,kind='figure'):
    """(rgb lum, alpha) del soggetto messo col centro del suo ingombro in cx,cy, alto h unità"""
    im=Image.open(D+f'{name}_{kind}.png').convert('RGBA'); al=Image.open(D+f'{name}_figure.png').convert('RGBA').split()[3]
    if kind!='figure': im.putalpha(al)
    if crop: im=im.crop(tuple(int(c*768) for c in crop))
    if flip: im=im.transpose(Image.FLIP_LEFT_RIGHT)
    if rot: im=im.rotate(rot,Image.BICUBIC,expand=True)
    b=im.getbbox(); im=im.crop(b); s=(h*K/im.height) if h else (w*K/im.width)
    im=im.resize((max(int(im.width*s),1),max(int(im.height*s),1)),Image.LANCZOS)
    c=Image.new('RGBA',(N,N)); c.paste(im,(int(cx*K-im.width/2),int(cy*K-im.height/2))); 
    p=np.asarray(c).astype(np.float32); return p[...,:3],p[...,3]/255
def sparks(E,pts,seed=1):
    for x,y,r,v in pts:
        d=np.hypot(XX-x,YY-y); E=np.maximum(E,np.clip(1-d/r,0,1)**1.2*v)
    return E

def hot(m,r=2.0,lo=.28):
    """forma piena → cuore chiaro e bordi più scuri"""
    b=blur(m,r); return m*(lo+(1-lo)*np.clip((b-.35)/.65,0,1)**1.1)
def tongue(E,x,y,h,w,lean=0,v=1.0,up=0.0):
    """lingua di fuoco: base stretta, pancia, collo, punta piegata; up = gradi (0 = verso l'alto)"""
    P=[(-.20,0),(-.75,-.16),(-.50,-.42),(-.16,-.60),(.02,-.74),(.0,-.86),(-.06,-1.0),(.20,-.86),(.34,-.70),(.30,-.55),(.62,-.40),(.72,-.16),(.22,0)]
    A=bez([P[0],P[1],P[2],P[3]],14)+bez([P[3],P[4],P[5],P[6]],10)[1:]+bez([P[6],P[7],P[8],P[9]],10)[1:]+bez([P[9],P[10],P[11],P[12]],14)[1:]
    c,s=math.cos(math.radians(up)),math.sin(math.radians(up)); pts=[]
    for (px,py) in A:
        qx=px*w+lean*(-py)**1.6; qy=py*h; pts.append((x+qx*c-qy*s,y+qx*s+qy*c))
    return np.maximum(E,poly(zero(),pts)*v)
def noise(cells,seed,oct=2):
    o=zero(); t=0
    for k in range(oct):
        n=cells*2**k; im=Image.fromarray((np.random.RandomState(seed+k).rand(n,n)*255).astype(np.uint8)).resize((N,N),Image.BICUBIC)
        o+=np.asarray(im).astype(np.float32)/255/2**k; t+=1/2**k
    return o/t
def warp(a,dx,dy):
    """sposta l'immagine di (dx,dy) unità, campi per pixel"""
    ix=np.clip((XX-dx)*K,0,N-1).astype(int); iy=np.clip((YY-dy)*K,0,N-1).astype(int); return a[iy,ix]

def _place(im,cx,cy,h,w,rot,flip,crop,resample=Image.LANCZOS,box=None):
    if crop: im=im.crop(tuple(int(c*768) for c in crop))
    if flip: im=im.transpose(Image.FLIP_LEFT_RIGHT)
    if rot: im=im.rotate(rot,Image.BICUBIC,expand=True)
    b=box or im.getbbox(); im=im.crop(b); s=(h*K/im.height) if h else (w*K/im.width)
    im=im.resize((max(int(im.width*s),1),max(int(im.height*s),1)),resample)
    c=Image.new(im.mode,(N,N)); c.paste(im,(int(cx*K-im.width/2),int(cy*K-im.height/2))); return c,b
def maxf(a,r):
    im=Image.fromarray(np.clip(a*255,0,255).astype(np.uint8)); return np.asarray(im.filter(ImageFilter.MaxFilter(2*int(r)+1))).astype(np.float32)/255
def soft_cuts(name,deep=2.0,a=.028,b=.085,step=3):
    z=np.asarray(Image.open(D+f'{name}_depth.png').convert('RGBA')).astype(np.float32); ok=z[...,3]>150; z=z[...,0]/255*deep; e=np.zeros_like(z)
    for dx,dy in ((step,0),(0,step),(step,step),(step,-step),(-step,0),(0,-step),(-step,-step),(-step,step)):
        zz=np.roll(z,(dy,dx),(0,1)); m=ok&np.roll(ok,(dy,dx),(0,1)); e=np.maximum(e,np.clip((z-zz-a)/(b-a),0,1)*m)   # buio sulla parte dietro
    return e
def figure(ic,name,cx,cy,h=None,w=None,rot=0,flip=False,crop=None,weapon=None,wgain=.6,fade=None,hi=(255,255,255),mid=(176,199,216),lo=(44,62,80),
           q=(6,55,95),cut=.85,halo=1.2,keep=1.0,dark=(8,13,19),lift=0.0):
    """figura vera in acciaio chiaro: volumi morbidi, luce del colore della mossa, separazioni scure dove una parte copre l'altra"""
    f=Image.open(D+f'{name}_figure.png').convert('RGBA'); pic,b=_place(f,cx,cy,h,w,rot,flip,crop); p=np.asarray(pic).astype(np.float32); A=p[...,3]/255; rgb=p[...,:3]
    mn=rgb.min(-1); sat=np.clip((rgb.max(-1)-mn)/np.maximum(rgb.max(-1),1)-.20,0,1)*1.9*keep; l=rgb@np.array([.3,.59,.11],np.float32)
    v=l[A>.8]; q0,q1,q2=[np.percentile(v,k) for k in q]; q1=max(q1,q0+4); q2=max(q2,q1+4)
    t=np.stack([np.interp(l,[q0,q1,q2],[lo[i],mid[i],hi[i]]) for i in range(3)],-1)
    k=np.clip(sat,0,1)[...,None]; vivid=np.clip((rgb-mn[...,None]*.55)*1.75,0,255); col=t*(1-k)+vivid*k
    if weapon:
        W,_=_place(Image.open(D+f'{name}_weapon.png').convert('RGBA'),cx,cy,h,w,rot,flip,crop,Image.LANCZOS,b); W=np.asarray(W).astype(np.float32); wm=np.clip(W[...,0]/255*1.5-.25,0,1)*(W[...,3]/255)
        st=RAMPS[weapon]; u=np.clip((l-q0)/(q2-q0),0,1)[...,None]; wc=np.array(st[1][1],np.float32)*(1-u)**2+np.array(st[2][1],np.float32)*2*u*(1-u)+np.array(st[3][1],np.float32)*u*u; col=col*(1-wm[...,None]*wgain)+wc*wm[...,None]*wgain
    E,_=_place(Image.fromarray((soft_cuts(name)*255).astype(np.uint8)),cx,cy,h,w,rot,flip,crop,Image.BILINEAR,b); E=np.asarray(E).astype(np.float32)/255; E=np.clip(blur(maxf(E,.25*K),.35)*1.25,0,1)
    F=A if fade is None else A*fade; dk=np.broadcast_to(np.array(dark,np.float32),(N,N,3))
    ic.shade(F,2.6,.8,dark); ic.over(dk,np.clip(blur(F,halo*.6)*2.6,0,1)*.92); ic.over(col.astype(np.float32),F); ic.over(dk,E*F*cut); return F

def streaks(E,cx,cy,r0,r1,angles,w,v=1):
    for an,l in angles:
        a=math.radians(an); c,s=math.cos(a),math.sin(a); p=(cx+r0*c,cy+r0*s); q=(cx+(r0+l)*c,cy+(r0+l)*s)
        E=poly(E,[(p[0]-w*s,p[1]+w*c),q,(p[0]+w*s,p[1]-w*c)],v)
    return E
def fire(E,seed=5,k=5,rise=0):
    """le fiamme tremano: bordo mosso dal rumore"""
    n1,n2=noise(9,seed),noise(9,seed+7); return warp(E,(n1-.5)*k,(n2-.5)*k*1.2)

def open_mouth():
    """La testa di Boato: la mandibola con la barba ruota attorno all'orecchio (nel modello la bocca non si apre). head_* → shoutface_*."""
    jaw_pts=[(452,338),(486,341),(540,352),(545,440),(430,450),(385,428),(340,372),(352,346),(400,352),(430,346)]
    cheek=[(340,350),(400,345),(436,342),(440,384),(400,392),(350,372)]; mouth=[(424,352),(446,336),(468,328),(484,331),(481,376),(458,396),(436,378)]
    def shape(size,pts,k): m=Image.new('L',(size[0]*k,size[1]*k),0); ImageDraw.Draw(m).polygon([(x*k,y*k) for x,y in pts],fill=255); return m.resize(size,Image.LANCZOS)
    for kind in ('figure','weapon'):
        im=Image.open(D+f'head_{kind}.png').convert('RGBA'); a=np.asarray(im.split()[3]).astype(int); j=np.asarray(shape(im.size,jaw_pts,2)).astype(int)
        part,rest=im.copy(),im.copy(); part.putalpha(Image.fromarray((a*j//255).astype(np.uint8))); rest.putalpha(Image.fromarray((a*(255-j)//255).astype(np.uint8)))
        cav=Image.new('RGBA',(im.width*2,im.height*2)); d=ImageDraw.Draw(cav)
        d.polygon([(x*2,y*2) for x,y in cheek],fill=(120,128,137,255)); d.polygon([(x*2,y*2) for x,y in mouth],fill=(18,24,32,255))
        out=Image.new('RGBA',im.size); out.alpha_composite(cav.resize(im.size,Image.LANCZOS)); out.alpha_composite(part.rotate(-22,Image.BICUBIC,center=(345,368))); out.alpha_composite(rest)
        out.save(D+f'shoutface_{kind}.png')
    a=np.asarray(Image.open(D+'head_depth.png').convert('RGBA')); J=np.asarray(shape((a.shape[1],a.shape[0]),jaw_pts,1))>128
    hole=[(340,350),(400,345),(436,342),(468,328),(484,331),(481,376),(458,396),(400,392),(350,372)]; part,rest=a.copy(),a.copy(); part[~J]=0; rest[J]=0
    turned=np.asarray(Image.fromarray(part).rotate(-22,Image.NEAREST,center=(345,368))); out=a*0; out[np.asarray(shape((a.shape[1],a.shape[0]),hole,1))>128]=(255,128,128,255)
    for x in (turned,rest): m=x[...,3]>0; out[m]=x[m]
    Image.fromarray(out).save(D+'shoutface_depth.png')

def leap():
    i=Icon(); i.back('gold',46,58,50,.6)
    i.light(ribbon(bez([(2,96),(0,48),(18,10),(66,12)]),1,34,.0,1.0,taper=.9),'gold',2.6,.35,3)
    B=streaks(zero(),76,93,4,0,((-174,26),(-152,20),(-128,16),(-98,12),(-68,12),(-42,16),(-18,20)),2.8); i.light(B,'gold',3.6,.7,3)
    figure(i,'leap',50,45,h=84,weapon='gold'); return i
def spin():
    i=Icon(); i.back('gold',50,60,50,.55)
    i.light(arc(50,63,47,20,-205,-6,15,taper=.6,i0=.15,head=0,hair=.15),'gold',2.6,.35,3)
    figure(i,'spin',50,47,h=74,weapon='gold')
    F=arc(50,63,47,20,-6,170,20,taper=.7,i0=.5,head=.02,hair=.2); i.shade(np.clip(F*1.4,0,1),1,.5); i.light(F,'gold',3.2,.4,2.6); return i
def back():
    i=Icon(); i.back('ice',46,56,50,.6)
    i.light(ribbon(bez([(100,94),(88,66),(66,62),(34,58)]),1,34,0,1.0,taper=.9),'ice',2.6,.4,4)
    figure(i,'back',37,46,h=84)
    A=ribbon([(53,35),(90,35)],2.2,3.4,.7,1,soft=False); A=poly(A,[(99,35),(83,26.5),(87,35),(83,43.5)]); i.shade(A,1.3,.8); i.light(A,'gold',6,.6,3); return i
def volley():
    i=Icon(); i.back('gold',66,44,50,.6)
    figure(i,'volley',33,58,h=100,weapon='gold',wgain=.35)
    A=zero(); G=zero()
    for an in (-26,0,26):
        a=math.radians(an); x0,y0=45,45; c,s=math.cos(a),math.sin(a); r=43 if an else 45; x1,y1=x0+r*c,y0+r*s
        G=ribbon([(x0+6*c,y0+6*s),(x1,y1)],1,10,0,.6,a=G); A=ribbon([(x0+9*c,y0+9*s),(x1,y1)],1.8,3.4,.6,1,a=A,soft=False)
        A=poly(A,[(x1+6*c,y1+6*s),(x1-9*c-7*s,y1-9*s+7*c),(x1-5.5*c,y1-5.5*s),(x1-9*c+7*s,y1-9*s-7*c)])
    i.light(G,'gold',2,.4,3); i.shade(A,1.3,.8); i.light(A,'gold',6,.6,2.6); return i
def dodge():
    i=Icon(); i.back('ice',52,56,50,.6); E=zero()
    for (x0,y0,x1,y1,w,v) in ((-4,96,60,56,22,1),(-2,64,58,38,9,.85),(20,101,84,68,12,.9)): E=np.maximum(E,ribbon([(x0+(x1-x0)*k/30,y0+(y1-y0)*k/30) for k in range(31)],.5,w,0,v,taper=1.1)*np.clip(((x1-XX)*(x1-x0)+(y1-YY)*(y1-y0))/math.hypot(x1-x0,y1-y0)/14,0,1))
    i.light(E,'ice',3.0,.4,3); figure(i,'dodge',53,47,w=93); return i
def ash():
    i=Icon(); i.back('ember',30,58,52,.7)
    rgb,al=fig('ash',26,52,h=80); g=hot(al,2.6,.25); n=noise(11,3); g=fire(g,8,6)*(.6+.62*n); F=zero()
    for x,h,w,l,v in ((8,34,13,-3,.9),(20,46,15,3,1),(33,38,14,6,.95),(44,24,10,4,.85)): F=tongue(F,x,99,h,w,l,v)
    F=hot(fire(F,2,3),2.2,.25); i.light(np.maximum(g*.92,F),'ember',2.9,.35,3)
    i.light(sparks(zero(),[(12,16,2.4,.9),(40,10,2,.8),(6,40,1.8,.8),(47,24,2,.8)]),'ember',4,.7,2)
    figure(i,'ash',67,50,h=86,weapon='ember',wgain=.45); return i
def ring():
    i=Icon(); i.back('ember',50,68,52,.7)
    def row(items,v):
        E=zero()
        for x,y,h,w,l in items: E=tongue(E,x,y,h,w,l)
        return hot(fire(E,4,2.4),1.9,.25)*v
    i.light(row([(9,74,26,11,-3),(23,67,24,11,2),(77,67,24,11,-2),(91,74,26,11,3)],.8),'ember',2.8,.35,2.6)
    figure(i,'ring',50,47,h=90,weapon='ember',wgain=.5)
    F=row([(5,86,30,13,-4),(19,93,34,15,3),(35,98,28,15,-3),(50,100,22,13,2),(65,98,28,15,3),(81,93,34,15,-3),(95,86,30,13,4)],1); i.shade(np.clip(F*1.6,0,1),1,.5); i.light(F,'ember',3.2,.35,2.4); return i
def flame():
    i=Icon(); i.back('ember',50,54,52,.8); E=zero()
    for an,h,w,l in ((-88,44,20,-7),(-60,52,22,6),(-32,56,23,-6),(-4,58,24,5),(24,56,23,-6),(52,54,22,6),(82,46,20,-7)): E=tongue(E,50+8*math.sin(math.radians(an)),72-8*math.cos(math.radians(an)),h,w,l,1,an)
    i.light(hot(fire(E,3,3),4.0,.22),'ember',2.8,.35,3)
    figure(i,'shout',50,60,h=78,crop=(0,0,1,.80)); return i
def bolt():
    i=Icon(); i.back('volt',52,50,52,.6); Z=[(60,1),(26,54),(46,54),(32,97),(78,40),(56,40),(76,1)]; M=poly(zero(),Z); T=zero()
    for pts,w in (([(36,38),(21,45),(25,56),(10,67)],3.4),([(64,54),(80,60),(76,71),(91,81)],3.4)): T=ribbon(pts,w,.7,.85,.55,a=T,soft=False)
    i.light(T,'volt',3.2,.7,3); i.shade(M,1.8,.85); i.light(blur(M,2.4)*.5,'volt',3,0); 
    g=np.clip((XX*.62+YY*.38-34)/34,0,1)[...,None]; i.over((np.array((255,255,246))*(1-g)+np.array((255,212,92))*g).astype(np.float32),M); return i
def roar():
    i=Icon(); i.back('ice',66,38,52,.55); W=zero(); an=np.degrees(np.arctan2(YY-46,XX-50))
    for r,w,v in ((23,5.0,1),(35.5,5.8,.95),(48.5,6.4,.88)):
        d=np.hypot(XX-50,YY-46); m=np.clip((w/2-np.abs(d-r))/.35+.5,0,1); u=np.clip((44-np.abs(an+18))/3.0,0,1); W=np.maximum(W,m*u*v)
    i.shade(W,1.3,.6); i.light(W*.95,'ice',5,.45,3); figure(i,'shoutface',31,57,h=90,crop=(.06,.17,1,.93)); return i
def stone():
    i=Icon(); i.back('stone',50,50,52,.6)
    def shard(cx,cy,r,s):
        rr=np.random.RandomState(s); return [(cx+r*rr.uniform(.74,1.1)*math.cos(s*1.3+k/6*2*math.pi)*.84,cy+r*rr.uniform(.74,1.1)*math.sin(s*1.3+k/6*2*math.pi)*1.12) for k in range(6)]
    def draw(items):
        for cx,cy,r,s in items:
            pts=shard(cx,cy,r,s); m=poly(zero(),pts); i.shade(m,1.6,.85); c0=(cx-r*.12,cy-r*.15)
            for k in range(6):
                a,b=pts[k],pts[(k+1)%6]; mx,my=(a[0]+b[0])/2-cx,(a[1]+b[1])/2-cy; v=np.clip(.5+.62*(-mx*.6-my*.8)/r,.08,1)
                i.over(np.broadcast_to((np.array((92,72,52))*(1-v)+np.array((255,232,194))*v).astype(np.float32),(N,N,3)),poly(zero(),[a,b,c0]))
    draw([(13,30,9,1),(87,27,9.5,2),(27,9,6,4),(75,8,6,5)])
    figure(i,'bust',50,51,h=94,hi=(255,250,240),mid=(196,184,168),lo=(60,52,46)); draw([(11,66,12,6),(89,64,12.5,7),(29,90,11.5,8),(71,91,12,9)]); return i
def wolf():
    i=Icon(); i.back('ice',56,40,54,.6)
    d=np.hypot(XX-46,YY-38); i.light(np.clip((30-d)/.5+.5,0,1)*.34,'ice',2.4,.6,4)
    fade=np.clip((101-YY)/20,0,1); figure(i,'howl',39,60,h=90,crop=(.0,.15,.80,.93),fade=fade,cut=.5); E=zero()
    for p,w0,w1 in ((bez([(-4,96),(24,76),(52,104),(104,84)]),6,16),(bez([(-4,86),(20,94),(40,88),(62,99)]),3,10)): E=np.maximum(E,ribbon(p,w0,w1,.45,.55))
    i.light(E,'ice',2.0,.4,4); return i
def roots():
    i=Icon(); i.back('moss',50,66,52,.7)
    def vine(path,w0,w1,every,big=1.0,side=1):
        E=ribbon(path,w0,w1,1,1,soft=False); n=len(path)
        for k in range(every//2,n-3,every):
            x,y=path[k]; x1,y1=path[k+1]; l=math.hypot(x1-x,y1-y) or 1; tx,ty=(x1-x)/l,(y1-y)/l; nx,ny=-ty*side,tx*side; w=(w0+(w1-w0)*k/n); q=w*.5+3.0*big
            E=poly(E,[(x-tx*1.9,y-ty*1.9),(x+nx*q+tx*1.4,y+ny*q+ty*1.4),(x+tx*1.9,y+ty*1.9)]); side=-side
        return E
    def half(cx,cy,rx,ry,front,tilt):
        a0,a1=(-6,186) if front else (180,360); t=math.radians(tilt)
        return [(cx+rx*math.cos(a)*math.cos(t)-ry*math.sin(a)*math.sin(t),cy+rx*math.cos(a)*math.sin(t)+ry*math.sin(a)*math.cos(t)) for a in [math.radians(a0+(a1-a0)*k/40) for k in range(41)]]
    loops=[(33,38,-14),(33,58,-14),(33,77,-14),(71,42,-14),(71,62,-14),(71,81,-14)]; B=zero()
    for cx,cy,t in loops: B=np.maximum(B,ribbon(half(cx,cy,15,5,False,t),4,4,1,1,soft=False)*.45)
    i.light(B,'moss',2.6,.3,3)
    figure(i,'boots',52,45,h=106,crop=(.10,.0,.66,1))
    F=zero()
    for cx,cy,t in loops: F=np.maximum(F,vine(half(cx,cy,15,5,True,t),5.0,5.0,11,.9))
    for p in (bez([(-2,99),(4,84),(8,84),(18,79)]),bez([(103,99),(98,86),(92,86),(86,79)]),bez([(52,101),(48,88),(54,80),(56,72)])): F=np.maximum(F,vine(p,6.5,3,14,.9))
    i.shade(F,1.5,.95); i.light(hot(F,.9,.44),'moss',5,.3,2.6); return i
ALL=dict(leap=leap,spin=spin,back=back,volley=volley,dodge=dodge,ash=ash,ring=ring,flame=flame,bolt=bolt,roots=roots,roar=roar,stone=stone,wolf=wolf)
if __name__=='__main__':
    open_mouth()
    for n,f in ALL.items():
        if sys.argv[1:] and n not in sys.argv[1:]: continue
        f().out(528).save(os.path.join(HERE,n+'.png')); print(n)
