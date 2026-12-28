"""Pelliccia da gioco lungo un bordo: due frange sovrapposte con le ciocche dell'atlante (make_fur_atlas.py) e ciuffi staccati; col rotolo sotto dove il bordo si vede da dietro.

    m=fur_mesh(voce)               voce "fur" di low.json: line=[[punto, fuori, verso del pelo],…] in mm, closed, pair, L (lunghezza), roll (spessore), lift (alzata), every (mm fra un ciuffo staccato e l'altro, se non 48), loose (solo ciuffi, senza frange: dove il bordo si vede da vicino le frange fanno un nastro), lining (falso = il rotolo senza la fodera verso il viso)
    m=fur_mesh(voce con "cards")   superfici intere: una carta per ciocca (pelt.cards), tinta per vertice in "c"
    m=fur_mesh(voce,roll=True)     bordi col pelo in avanti (cappello attorno al viso): sotto le frange anche il rotolo
    o=fur_object("nome",m,mat)     in Blender: mesh in metri con UV, normali proprie e l'attributo "anchor" (punto del bordo da cui prendere i pesi)

m: v (n,3) m · f quadrilateri · uv per angolo di faccia · n normali del rotolo (non della carta: niente scaglie scure) · a ancora per vertice, m.
Solo numpy, tranne fur_object e fur_material. Triangoli: circa 270 al metro di bordo, 390 col rotolo."""
import math
import numpy as np
BANDS=dict(A=(0,150),B=(310,204),D=(310,378),C=(378,490)); TW,TH=1024,512; CLUMPS=8      # fasce di make_fur_atlas.py, ma ogni ciocca finisce dove finiscono le punte: il vuoto oltre, visto di taglio o da lontano, faceva puntini staccati
unit=lambda v:v/np.linalg.norm(v,axis=-1,keepdims=True).clip(1e-9)
STEP=32                                                                       # mm fra una colonna e l'altra delle frange
ROLL=((.02,-.16),(.50,.20),(.06,.85),(-1.15,-.45))                            # sezione del rotolo in quote di roll: (fuori, verso del pelo); l'ultimo punto rientra verso il viso e fa da fodera di pelo
ROWS=(dict(band="B",at=((.42,.22),),l=.70,up=.32),                            # frange da sotto a sopra: fascia dell'atlante, radice (e pancia), lunghezza in quote di L, alzata
      dict(band="A",at=((-.10,-.26),(.60,.14)),l=.89,up=.42))                 # quella sopra nasce dentro il bordo: la radice non si vede
TUFTS=dict(every=48,w=34,at=(.10,-.06),l=.83,up=.85)                          # ciuffi staccati, uno ogni 48 mm, larghi 34: rompono la fila
class Line:
    """il bordo come curva: P punto, N fuori, D verso del pelo, a ogni distanza s"""
    def __init__(s,e):
        a=np.array(e["line"],float); s.closed=bool(e["closed"]); a=np.concatenate([a,a[:1]]) if s.closed else a; s.k=np.r_[0,np.cumsum(np.linalg.norm(np.diff(a[:,0],axis=0),axis=1))]; s.a=a; s.len=s.k[-1]
    def __call__(s,t):
        t=np.asarray(t,float); t=t%s.len if s.closed else np.clip(t,0,s.len); g=np.stack([np.stack([np.interp(t,s.k,s.a[:,i,j]) for j in range(3)],-1) for i in range(3)],-2); D=unit(g[...,2,:]); N=unit(g[...,1,:]-(g[...,1,:]*D).sum(-1,keepdims=True)*D); return g[...,0,:],N,D,unit(np.cross(D,N))
class Out:
    def __init__(s): s.v,s.f,s.uv,s.n,s.a=[],[],[],[],[]
    def grid(s,V,N,A,uv,wrap):
        """V (righe,colonne,3): quadrilateri fra righe e colonne vicine; uv (righe,colonne,2), con una colonna in più se si chiude"""
        r,c=V.shape[:2]; k=len(s.v); s.v+=V.reshape(-1,3).tolist(); s.n+=unit(N).reshape(-1,3).tolist(); s.a+=np.broadcast_to(A,V.shape).reshape(-1,3).tolist()
        for j in range(c if wrap else c-1):
            for i in range(r-1): q=(j+1)%c; s.f.append((k+i*c+j,k+(i+1)*c+j,k+(i+1)*c+q,k+i*c+q)); s.uv.append((uv[i,j],uv[i+1,j],uv[i+1,j+1],uv[i,j+1]))
    def done(s): return dict(v=np.array(s.v),f=np.array(s.f),uv=np.array(s.uv),n=np.array(s.n),a=np.array(s.a))
def wave(rnd,n,closed,amp,ks=(1,2,3)):
    """scarti lisci lungo il bordo, più un po' di caso"""
    t=np.arange(n)/(n if closed else max(1,n-1)); return amp*(sum(rnd.uniform(.3,1)*np.sin(6.2832*(k*t+rnd.random())) for k in ks)*.45+rnd.uniform(-.55,.55,n))
def scatter(K,seed=1):
    """una carta per ciocca, piegata a metà lungo la superficie: gira un poco sul suo asse e di lato. La luce è quella della superficie, appena tonda: con le normali della carta ogni ciuffo sarebbe una scaglia. I pesi li prende riga per riga da dove sta: rigido con la radice, dove la pelle si stira ci affondava"""
    rnd=np.random.default_rng(seed); o=Out(); C=[]
    for q,n,x,w,t in K:
        q,n,x=np.array(q),np.array(n),np.array(x); g,r=rnd.uniform(-.20,.20),rnd.uniform(-.30,.30); u=unit(n[0]); turn=lambda v:v*math.cos(g)+np.cross(u,v)*math.sin(g)+(v@u)[...,None]*u*(1-math.cos(g)); q=q[0]+turn(q-q[0]); x=turn(x)
        w*=rnd.uniform(.86,1.16); y=n[1]; x=unit(x-y*(x@y)); s=x*math.cos(r)+y*math.sin(r); d=unit(q[2]-q[0]); V=np.stack([[p-s*w*k/2,p+s*w*k/2] for p,k in zip(q,(.88,1.,.95))]); NN=np.stack([[unit(a+d*b-s*.15),unit(a+d*b+s*.15)] for a,b in zip(n,(-.12,.0,.10))])
        i=int(rnd.integers(CLUMPS)); x0,x1=(i+.02)/CLUMPS,(i+.98)/CLUMPS; x0,x1=(x1,x0) if rnd.random()<.5 else (x0,x1); y0,y1=BANDS["C"]; h=np.linalg.norm(q[1]-q[0]); h/=h+np.linalg.norm(q[2]-q[1]); vv=[1-(y0+2+k*(y1-y0-5))/TH for k in (0,h,1)]
        o.grid(V,NN,q[:,None],np.array([[(x0,v),(x1,v)] for v in vv]),False); k=t*rnd.uniform(.90,1.10); C+=[k*.76]*2+[k]*2+[k*1.07]*2
    return dict(o.done(),c=np.array(C))
def fur_mesh(e,roll=False,size=1.35,seed=1,scale=.001):
    """size: quanto il pelo del gioco è più grande di quello scolpito (a misura 1 dalla camera di gioco è una riga)"""
    if "cards" in e: return both(scatter(e["cards"],seed),e["pair"],scale)
    rnd=np.random.default_rng(seed); L,R,lift=e["L"]*size,e["roll"]*size,e["lift"]/.45; line=Line(e); o=Out(); n=max(4,round(line.len/STEP)); closed=line.closed; t=np.arange(n)*line.len/n if closed else np.linspace(0,line.len,n); P,N,D,T=line(t)
    end=np.ones(n)
    if not closed: end[[0,-1]]=.55                                            # ai capi aperti il pelo si abbassa
    up=lambda k:unit(N*(.95-.35*k)-D*(.15+.75*k))                              # normale del rotolo: k 1 in cima, 0 in basso
    def uvs(band,vs,l):
        y0,y1=BANDS[band]; g=1.5 if y1>y0 else -1.5; per=TW/(abs(y1-y0)/l) if band!="D" else 170.; rep=line.len/per; rep=max(1,round(rep)) if closed else rep; c=n+1 if closed else n; u=np.arange(c)/(n if closed else n-1)*rep; u=rnd.random()+u*rnd.choice((-1,1)); v=1-(y0+g+np.asarray(vs)*(y1-y0-2*g))/TH; return np.stack(np.broadcast_arrays(u[None],v[:,None]),-1)
    if roll:
        k=4 if e.get("lining",True) else 3; S=np.array(ROLL[:k]); V=np.stack([P+N*(R*a*end*(1+wave(rnd,n,closed,.10)))[:,None]+D*(R*b*end)[:,None] for a,b in S]); o.grid(V,np.stack([up(1),up(.42),up(-.15),unit(D*.9-N*.3)][:k]),P,uvs("D",np.array([.04,.5,.96,.06][:k]),R),closed)
    for r in () if e.get("loose") else ROWS:
        at=[P+N*(R*a*end)[:,None]+D*(R*b*end)[:,None] for a,b in r["at"]]; l=L*r["l"]*end*(1+wave(rnd,n,closed,.13)); a=r["up"]*lift*(1+wave(rnd,n,closed,.30)); F=unit(D+N*a[:,None]); tip=at[-1]+F*l[:,None]+T*wave(rnd,n,closed,5.)[:,None]
        V=np.stack(at+[tip]); d=np.r_[0,np.cumsum(np.linalg.norm(np.diff(V,axis=0),axis=-1).mean(1))]; w=d/d[-1]; o.grid(V,np.stack([up(1-.85*k) for k in w]),P,uvs(r["band"],w,d[-1]),closed)
    for c in (TUFTS,):
        m=max(3,round(line.len/e.get("every",c["every"]))); s=(np.arange(m)+rnd.uniform(-.28,.28,m)+rnd.random())*line.len/m if closed else np.clip((np.arange(m)+.5+rnd.uniform(-.28,.28,m))*line.len/m,c["w"]*.3,line.len-c["w"]*.3)
        for q in s:
            p,nn,dd,tt=line(q); z=rnd.uniform(.82,1.18); l=L*c["l"]*z; w=c["w"]*rnd.uniform(.85,1.18)/2; g=math.radians(rnd.uniform(-17,17)); a=c["up"]*lift*rnd.uniform(.75,1.25); root=p+nn*R*c["at"][0]+dd*R*(c["at"][1]+rnd.uniform(-.08,.08))
            F0=unit(dd+nn*a*1.35); F1=unit(dd+nn*a*.55); side=lambda F:unit(np.cross(F,nn))*-1; turn=lambda F:F*math.cos(g)+tt*math.sin(g); F0,F1=unit(turn(F0)),unit(turn(F1)); S_=unit(np.cross(nn,F0)); S_=S_ if S_@tt>0 else -S_
            C=[root,root+F0*l*.5,root+F0*l*.5+F1*l*.5]; V=np.stack([[x-S_*w*k,x+S_*w*k] for x,k in zip(C,(.92,1.,.92))]); h=c["at"][1]; U=lambda k:unit(nn*(.95-.35*k)-dd*(.15+.75*k)); NN=np.stack([[unit(U(k)-tt*.22),unit(U(k)+tt*.22)] for k in (.8-h,.45-h*.5,.12)])
            i=int(rnd.integers(CLUMPS)); x0,x1=(i+.06)/CLUMPS,(i+.94)/CLUMPS; x0,x1=(x1,x0) if rnd.random()<.5 else (x0,x1); y0,y1=BANDS["C"]; vv=[1-(y0+2+k*(y1-y0-5))/TH for k in (0,.5,1)]; o.grid(V,NN,p,np.array([[(x0,y),(x1,y)] for y in vv]),False)
    return both(o.done(),e["pair"],scale)
def both(m,pair,scale):
    """in metri, facce in fuori, e l'altro lato a specchio"""
    m["v"]*=scale; m["a"]*=scale; m.setdefault("c",np.ones(len(m["v"]))); fn=np.cross(m["v"][m["f"][:,2]]-m["v"][m["f"][:,0]],m["v"][m["f"][:,3]]-m["v"][m["f"][:,1]]); bad=(fn*m["n"][m["f"]].mean(1)).sum(1)<0; m["f"][bad]=m["f"][bad][:,::-1]; m["uv"][bad]=m["uv"][bad][:,::-1]   # le facce guardano fuori
    if pair:                                                                   # l'altro lato, a specchio
        x=np.array([-1,1,1]); k=len(m["v"]); m=dict(v=np.r_[m["v"],m["v"]*x],f=np.r_[m["f"],m["f"][:,::-1]+k],uv=np.r_[m["uv"],m["uv"][:,::-1]],n=np.r_[m["n"],m["n"]*x],a=np.r_[m["a"],m["a"]*x],c=np.r_[m["c"],m["c"]])
    return m
def fur_material(color,normal=None,name="wear_fur",cutoff=.4):
    """due lati, ritaglio (alphaMode MASK) dal canale alfa dell'atlante"""
    import bpy
    m=bpy.data.materials.new(name); m.use_nodes=True; m.use_backface_culling=False; t=m.node_tree; b=next(x for x in t.nodes if x.type=="BSDF_PRINCIPLED"); b.inputs["Roughness"].default_value=.95; b.inputs["Metallic"].default_value=0
    x=t.nodes.new("ShaderNodeTexImage"); x.image=bpy.data.images.load(color); x.image.alpha_mode="STRAIGHT"; t.links.new(x.outputs["Color"],b.inputs["Base Color"])
    lt=t.nodes.new("ShaderNodeMath"); lt.operation="LESS_THAN"; lt.inputs[1].default_value=cutoff; t.links.new(x.outputs["Alpha"],lt.inputs[0]); inv=t.nodes.new("ShaderNodeMath"); inv.operation="SUBTRACT"; inv.inputs[0].default_value=1; t.links.new(lt.outputs[0],inv.inputs[1]); t.links.new(inv.outputs[0],b.inputs["Alpha"])   # 1-(a<soglia): l'export glTF lo legge come MASK con questa soglia
    if normal: y=t.nodes.new("ShaderNodeTexImage"); y.image=bpy.data.images.load(normal); y.image.colorspace_settings.is_data=True; k=t.nodes.new("ShaderNodeNormalMap"); t.links.new(y.outputs["Color"],k.inputs["Color"]); t.links.new(k.outputs["Normal"],b.inputs["Normal"])
    return m
def fur_object(name,m,mat):
    import bpy
    me=bpy.data.meshes.new(name); me.from_pydata(m["v"].tolist(),[],m["f"].tolist()); me.update(); me.materials.append(mat); u=me.uv_layers.new(name="UVMap"); lo=np.empty(len(me.loops),np.int32); me.loops.foreach_get("vertex_index",lo); assert (lo==m["f"].ravel()).all(); u.data.foreach_set("uv",m["uv"].ravel()); me.attributes.new("anchor","FLOAT_VECTOR","POINT").data.foreach_set("vector",m["a"].ravel()); me.shade_smooth(); me.normals_split_custom_set_from_vertices(m["n"].tolist())
    if (m["c"]!=1).any(): me.color_attributes.new("Color","FLOAT_COLOR","POINT").data.foreach_set("color",np.c_[np.repeat(m["c"][:,None],3,1),m["c"]*0+1].astype(np.float32).ravel())
    o=bpy.data.objects.new(name,me); bpy.context.scene.collection.objects.link(o); return o
if __name__=="__main__":
    import json,sys
    for e in json.load(open(sys.argv[1])):
        if e.get("kind")=="fur": print(e["piece"],"triangoli %d, col rotolo %d"%tuple(2*len(fur_mesh(e,r)["f"]) for r in (0,1)),"(coppia)" if e["pair"] else "")
