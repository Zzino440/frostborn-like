# Outfit da guerriero, epico (jarl, «dello jarl»), sulle sezioni della base `hunter`: quali pezzi fanno ogni capo, quanti triangoli, da chi prendono i pesi. Lo leggono gli script outfit_*.py;
# le chiavi dei pezzi sono spiegate in outfit_hunter_leather.py, outfit_explorer.py, outfit_bulwark.py e outfit_raven.py. In più qui:
#   teste di drago, lame, lastre della gonna, disco e placche arrivano già in triangoli dal generatore (gen_jarl.py, drago.py): mezza testa sta nella texture e l'altra metà la usa allo specchio
#   over con lo stesso nome di from = la scultura ha più solidi uno sull'altro (nodi su un disco, scaglie): in ogni punto vince quello più in fuori
import numpy as np
from reduce import ramp,bump
from mathutils import Vector
from outfit_bulwark import X,mid,stiff,sunk,wrist,shin
from outfit_raven import share,bodice,belted,begun,HEM
ID="jarl"                                                                   # nome nel viewer: wear_<capo>_<ID>
SCULPT="art/wear_bases/hunter/jarl/sculpt"; BODY="art/wear_bases/hunter/sculpt"; WORK="art/blender/items/wear/jarl"
TIGHT=True
LINING=1.1                                                                  # niente fodera oltre il bordo: nel gioco si vede il rovescio del davanti
FINE=.008                                                                     # cottura: lati delle sculture divisi sotto gli 8 mm, sennò sulle lastre lisce l'ombra esce a spicchi
# ---- CAPI
ITEMS={
"coat":dict(slot="chest",name="cotta",hides="torso,upperarm,forearm,waist,hips",guide=5000,pieces=("tunic","sleeves","cuirass","emblem","collar","collar_rim","shoulder_cloth","lames","shoulder_cap","dragon_heads","dragon_horns","dragon_teeth","dragon_tongue","back_disc","belt","belt_gold","skirt_plates","skirt_gold")),
"trousers":dict(slot="legs",name="braghe",hides="pelvis,thigh,shin",guide=3000,pieces=("trousers","knee_guards","knee_straps")),
"boots":dict(slot="feet",name="stivali",hides="feet,leg_end",guide=2500,pieces=("boots","shin_guards","shin_cuff","boot_plates")),
"gloves":dict(slot="hands",name="guanti",hides="hands,sleeve_end",guide=2500,pieces=("gloves","vambraces")),
"cap":dict(slot="head",name="elmo",hides="hair",guide=2500,pieces=("helmet","crest")),
}
def skirt_sheet(c):
    """gonna della tunica stesa: il giro dell'orlo in largo, la quota in alto; sopra 0,78 m si vede solo a strisce fra le lastre e si schiaccia a meno di metà"""
    return 1000*np.c_[np.interp(np.arctan2(X(c)/.314,-(c[:,1]+.053)/.196),*HEM)*.9,np.interp(c[:,2],[.64,.78,1.10],[0,.14,.27])]
def behind(c,mm=.014):
    """corazza nascosta dietro la lastra dei draghi, tranne 14 mm lungo il bordo: chinandosi la bucherebbe. Il contorno è quello della lastra in low.json"""
    import json,os; q=next(q for q in json.load(open(os.path.join(SCULPT,"low.json"))) if q["piece"]=="cuirass"); f=np.array(q["f"]); e,n=np.unique(np.sort(np.concatenate([f[:,[0,1]],f[:,[1,2]],f[:,[2,0]]]),1),axis=0,return_counts=True); S=np.array(q["v"])[e[n==1]][:,:,[0,2]]/1000
    out=np.zeros(len(c),bool); i=np.nonzero((c[:,1]<0)&(X(c)<S[:,:,0].max())&(c[:,2]>S[:,:,1].min())&(c[:,2]<S[:,:,1].max()))[0]; p=c[i][:,[0,2]]; near=np.full(len(p),9.); odd=np.zeros(len(p),bool)
    for a,b in S: v=b-a; t=((p-a)@v/(v@v)).clip(0,1); near=np.minimum(near,np.linalg.norm(p-a-t[:,None]*v,axis=1)); odd^=((a[1]>p[:,1])!=(b[1]>p[:,1]))&(p[:,0]<v[0]*(p[:,1]-a[1])/(v[1] or 1)+a[0])
    out[i]=odd&(near>mm); return out
STEEL,GOLD,IVORY,RED,LEATHER,DARK="#8a929c","#9a7434","#b4a88f","#5a1a20","#46301f","#2d2b2c"
def relief(c):
    """elmo: nodi delle guance, rete della nuca e losanghe della fascia restano alla normal map; gli orli tengono i loro triangoli"""
    side=ramp(c[:,2],1.615,1.635)*np.maximum(ramp(-c[:,2],-1.738,-1.722)*ramp(X(c),.085,.095)*ramp(c[:,1],-.108,-.098),ramp(-c[:,2],-1.786,-1.780)*ramp(c[:,1],0,.02)); return .9*np.maximum(side,ramp(c[:,2],1.750,1.756)*ramp(-c[:,2],-1.786,-1.780))
def tree(name):
    import bpy; from common import arrays; from mathutils.bvhtree import BVHTree; return BVHTree.FromPolygons(*(a.tolist() for a in arrays(bpy.data.objects[name].data)))
def far(c,name):
    """distanza (m) di ogni punto da un pezzo già ridotto"""
    T=tree(name); return np.array([T.find_nearest(Vector(p))[3] for p in c])
def shoulders(c,W,bones):
    """maniche: sotto il collare stanno ferme col petto, come lui; da lì alla spalla si allungano e chiudono lo spicchio che si apre a braccia abbassate. Sotto le lame, che seguono il
    braccio solo in parte (55% e 74%), restano indietro come loro, e tornano col braccio prima del gomito: sennò a ogni gesto le bucano"""
    x=X(c); l=np.interp(x,(.25,.30,.392,.47),(.45,.45,.26,0)); t=(ramp(x,.215,.265)*(1-ramp(x,.43,.47)))[:,None]; W=W*(1-t)+t*(stiff(upperArm=1)(c,W,bones)*(1-l)[:,None]+stiff(chest=.69,shoulder=.31)(c,W,bones)*l[:,None])
    k=ramp(far(c,"collar_low"),.030,.066)[:,None]; return stiff(chest=1)(c,W,bones)*(1-k)+W*k
def off_skin(c,up=.003):
    T=tree("char_body_base_male_v10_game"); c=c.copy()
    for i in np.nonzero((X(c)<.15)&(c[:,2]>1.48))[0]: q,m,_,_=T.find_nearest(Vector(c[i])); c[i]+=np.array(m)*max(0,up-(Vector(c[i])-q).dot(m))
    return c
def under_lames(c,nn,deep=.030):
    """rientro sotto calotta e lame prese insieme: conta la distanza dal solo bordo libero. Con `sunk` contano anche i bordi coperti dalla lama accanto, e sotto lame larghe 9 cm il rientro si azzera"""
    from common import arrays,edges_of; from mathutils.bvhtree import BVHTree; from mathutils.kdtree import KDTree
    import bpy; (a,fa),(b,fb)=(arrays(bpy.data.objects[n+"_low"].data) for n in ("lames","shoulder_cap")); co,i=np.unique(np.concatenate([a,b]).round(5),axis=0,return_inverse=True); f=i.ravel()[np.concatenate([fa,fb+len(a)])]; T=BVHTree.FromPolygons(co.tolist(),f.tolist()); e,n=edges_of(f)
    out=lambda p:Vector((0,p[1]-.0015,p[2]-1.4925+.07*(abs(p[0])-.208))).normalized()      # in fuori dall'asse del braccio
    rim=[p for p in co[np.unique(e[n==1])] if T.ray_cast(Vector(p)+out(p)*.005,out(p),.05)[0] is None and T.ray_cast(Vector(p)-out(p)*.005,-out(p),.03)[0] is None]; K=KDTree(len(rim)); [K.insert(p,k) for k,p in enumerate(rim)]; K.balance()
    on=np.array([T.ray_cast(Vector(p-m*.004),Vector(m),.045)[0] is not None for p,m in zip(c,nn)]); return c-nn*(deep*on*ramp(np.array([K.find(p)[2] for p in c]),.004,.030))[:,None]
def tucked(c,nn):
    """maniche: rientrano fino a 3 cm sotto calotta e lame, che si muovono col braccio, e di 18 mm sotto il panno; sotto il collare, che sta fermo con loro, bastano 6, ma restano 3 mm sopra la pelle del collo, che lì è accesa"""
    k=ramp(far(c,"collar_low"),.006,.022)[:,None]; a,b=sunk((("shoulder_cap","lames","shoulder_cloth"),.018))(c,nn)-c,under_lames(c,nn)-c; d=np.where(np.linalg.norm(b,axis=1,keepdims=True)>np.linalg.norm(a,axis=1,keepdims=True),b,a); return wrist(c+d*k+off_skin(sunk((("collar",),.006))(c,nn))-c,nn)
def under_cap(c,nn):
    """corazza: 14 mm più bassa sotto la calotta e nei 2 cm attorno al suo bordo, che a braccia abbassate ci affonderebbe dentro"""
    return c-nn*(.014*(1-ramp(far(c,"shoulder_cap_low"),.012,.035)))[:,None]
forged=dict(kind="mesh",relief=True,stack=1)                                # pezzi già in triangoli: quelli con lo stesso `set` nel generatore usano la stessa zona della texture
PIECES={
# ---- cotta: tunica d'avorio (gonna e maniche divise, in mezzo c'è la corazza), corazza coi due draghi, collare, spalle, disco, cinturone, lastre
"tunic":dict(**{"from":"coat"},over=("hem_band","extra_embroidery"),reach=.018,sheet=skirt_sheet,soft=3,skirt=True,fix=belted,worn=lambda c,nn:c-nn*(.016*ramp(c[:,2],.712,.76)*(1-ramp(c[:,2],.96,1.02)))[:,None],under=("belt",),clip=lambda c:c[:,2]>1.07,tris=440,half=True,smooth=6,margin=.002,color=IVORY,need=lambda c:np.maximum(mid(c),.4*ramp(-c[:,2],-.78,-.74))),
"sleeves":dict(**{"from":"coat"},over=("extra_bands","extra_embroidery"),cut="arm",soft=2,like=("cuirass",),near=(.008,.03),worn=tucked,fix=shoulders,under=("cuirass","dragon_scales","shoulder_plates","shoulder_cloth"),clip=lambda c:(c[:,2]<1.22)|(X(c)<.085),tris=820,half=True,smooth=4,margin=.030,color=IVORY,
    need=lambda c:.8*bump(X(c),.468,.06)),
"cuirass":dict(**{"from":("cuirass","cuirass_piping","cuirass_gold")},voxel=.0016,over=("collar_gold","collar_gems"),reach=.012,clip=behind,cut="ring",soft=0,fix=bodice,worn=under_cap,under=("back_disc","collar","belt","dragon_scales"),keep=lambda c:(c[:,1]>.04)&(c[:,2]<1.36),out=True,tris=560,half=True,smooth=2,margin=.030,color=STEEL,need=mid),
"emblem":dict(**{"from":"cuirass"},over=("cuirass_piping","cuirass_gold","dragons","dragons_eyes"),reach=.018,on=("cuirass",),dens=1.2,color=GOLD,**forged),
"collar":dict(**{"from":"collar"},over=("collar","collar_gold","collar_gems"),reach=.026,dens=1.15,color=GOLD,**forged),
"collar_rim":dict(**{"from":"collar_gold"},kind="cord",relief=True,color=GOLD),
"shoulder_cloth":dict(**{"from":"shoulder_cloth"},dens=.7,color=RED,**forged),
"lames":dict(**{"from":"shoulder_plates"},over=("shoulder_plates","shoulder_gold","extra_inlay","extra_inlay_gems"),reach=.016,color=STEEL,**forged),
"shoulder_cap":dict(**{"from":"dragon_scales"},over=("dragon_scales","shoulder_plates","shoulder_gold","shoulder_gems"),reach=.024,down=.022,color=GOLD,**forged),
"dragon_heads":dict(**{"from":"shoulder_dragons"},over=("shoulder_dragons","dragon_scales","dragon_eyes","dragon_pupils","dragon_mouth"),reach=.012,dens=1.35,color=GOLD,**forged),
"dragon_horns":dict(**{"from":"dragon_horns"},color="#6d5226",**forged),
"dragon_teeth":dict(**{"from":"dragon_teeth"},color="#cfc4ab",**forged),
"dragon_tongue":dict(**{"from":"dragon_mouth"},color="#5c1418",**forged),
"back_disc":dict(**{"from":"back_disc"},over=("back_disc","back_gems"),dens=1.3,color=GOLD,**forged),
"belt":dict(**{"from":"belt"},kind="band",relief=True,dens=.5,color=LEATHER),
"belt_gold":dict(**{"from":"belt_gold"},over=("belt_gold","belt_gems"),dens=1.2,color=GOLD,**forged),
"skirt_plates":dict(**{"from":"skirt_plates"},over=("skirt_plates","skirt_gold","skirt_scrolls","skirt_gems"),on=("tunic",),skirt=True,color=STEEL,**forged),
"skirt_gold":dict(**{"from":"skirt_gold"},over=("skirt_gold","skirt_gems"),on=("tunic",),skirt=True,color=GOLD,**forged),
# ---- braghe e ginocchiere
"trousers":dict(**{"from":"trousers"},over=("waist",),reach=.014,fill=.25,worn=shin,cut="leg",soft=2,under=(),tris=1900,half=True,smooth=6,color="#43241f",need=lambda c:np.maximum.reduce([mid(c),.5*bump(c[:,2],.50,.05),.4*bump(c[:,2],.93,.06)])),
"knee_guards":dict(**{"from":("knee_guards","knee_gold")},over=("knee_guards","knee_scrolls","knee_gems"),on=("trousers",),soft=0,fix=stiff(thigh=.8,shin=.2),under=("trousers",),tris=400,half=True,smooth=2,margin=.004,color=STEEL),
"knee_straps":dict(**{"from":"knee_straps"},on=("trousers",),kind="band",relief=True,color=LEATHER),
# ---- stivali, schinieri, lame sul piede
"boots":dict(**{"from":("boots","soles")},voxel=.0028,cut="boots",soft=1,like="shin_guards",near=(.012,.035),under=("shin_guards",),tris=1050,half=True,smooth=5,margin=.015,color=LEATHER,need=lambda c:np.maximum(.7*bump(c[:,2],.10,.05),.6*ramp(-c[:,2],-.05,-.015))),
"shin_guards":dict(**{"from":("shin_guards","shin_gold")},over=("shin_guards","extra_inlay","extra_inlay_gems"),soft=0,fix=stiff(shin=1),under=(),tris=460,half=True,smooth=2,margin=.004,color=STEEL),
"shin_cuff":dict(**{"from":"shin_cuff"},worn=lambda c,nn:c-np.array((0,0,.0015)),dens=.8,color=LEATHER,**forged),
"boot_plates":dict(**{"from":("boot_plates","boot_gold")},over=("boot_plates",),on=("boots",),soft=0,under=("boots",),tris=240,half=True,smooth=1,margin=.004,color=STEEL),
# ---- guanti e bracciali
"gloves":dict(**{"from":"gloves"},over=("glove_pads",),fill=.16,cut="gloves",soft=1,like="vambraces",near=(.012,.03),under=("vambraces",),tris=1400,half=True,smooth=3,color=DARK,need=lambda c:np.maximum(.9*ramp(X(c),.80,.86),.5*bump(X(c),.735,.04))),
"vambraces":dict(**{"from":("vambraces","vambraces_gold")},over=("vambraces","vambraces_scrolls","vambraces_gems","extra_inlay","extra_inlay_gems"),cut="arm",soft=0,fix=stiff(forearm=1),worn=begun,under=(),flat=lambda c:.9*bump(X(c),.719,.012),tris=700,half=True,smooth=2,margin=.004,color=STEEL),
# ---- elmo: calotta, fascia, sopraccigli, guance e nuca in un pezzo solo; testina di drago sulla fronte
"helmet":dict(**{"from":("helmet","helmet_plates","helmet_gold")},over=("helmet","helmet_gems","extra_dome","extra_dome_gems"),reach=.018,square=.8,cut="hat",soft=0,fix=stiff(head=1),under=(),flat=relief,tris=1400,half=True,smooth=2,margin=.008,color=STEEL,need=mid),
"crest":dict(**{"from":"extra_crest"},over=("extra_crest","extra_crest_eyes"),reach=.004,dens=1.3,color=GOLD,**forged),
}
# ---- PROVA NEI GESTI: nome, chi sta sotto, chi sta sopra, fin dove cerca il capo di sopra a riposo, quanto può sprofondare (m)
TEST=[("cosce fuori dalla gonna",("trousers",),("tunic","skirt_plates","skirt_gold"),.10,.06),("tunica fuori dalle lastre",("tunic",),("skirt_plates","skirt_gold"),.05,.03),("maniche fuori dalla corazza",("sleeves",),("cuirass",),.04,.03),
      ("maniche fuori dalle spalle",("sleeves",),("shoulder_cap","lames","shoulder_cloth"),.07,.05),("corazza fuori dalle spalle",("cuirass","collar"),("shoulder_cap",),.06,.04),("maniche fuori dai bracciali",("sleeves","gloves"),("vambraces",),.05,.03),
      ("braghe fuori dagli schinieri",("trousers",),("shin_guards","shin_cuff","boots"),.06,.03),("stivali fuori dagli schinieri",("boots",),("shin_guards",),.03,.02),("stivali fuori dalle lame",("boots",),("boot_plates",),.02,.02),("braghe fuori dalle ginocchiere",("trousers",),("knee_guards",),.05,.03)]
