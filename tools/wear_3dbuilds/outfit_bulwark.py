# Outfit da guerriero, non comune (bulwark), sulle sezioni della base `hunter`: quali pezzi fanno ogni capo, quanti triangoli, da chi prendono i pesi. Lo leggono gli script outfit_*.py;
# le chiavi dei pezzi sono spiegate in outfit_hunter_leather.py e outfit_explorer.py. In più qui:
#   fix=stiff(osso=quanto…) = piastra tutta d'un pezzo; like = anche più pezzi, near = distanze (m) entro cui ne prende i pesi: tutti, per niente
#   free = dove invece il pezzo tiene i suoi; ease = (giri, dove) in cui i pesi si distendono, sennò accanto alla piastra la maglia si stira; worn=sunk(chi copre, quanto) = dove è coperto rientra, così muovendosi non lo buca; TIGHT = margine dei ritagli in metri veri
#   la maglia si cuoce dalla versione liscia (*_plain.stl, gen_bulwark.py con RINGS=0): gli anelli li fa il colore. I ribattini restano nella texture (over)
import numpy as np
from reduce import ramp,bump
from outfit_explorer import slim
ID="bulwark"                                                                # nome nel viewer: wear_<capo>_<ID>
SCULPT="art/wear_bases/hunter/bulwark/sculpt"; BODY="art/wear_bases/hunter/sculpt"; WORK="art/blender/items/wear/bulwark"
TIGHT=True
LINING=1.1                                                                  # niente fodera oltre il bordo: nel gioco si vede il rovescio del davanti
X=lambda c:np.abs(c[:,0])
mid=lambda c:1.*(X(c)<.002)                                                  # la linea di mezzo resta dritta
# ---- CAPI
ITEMS={
"coat":dict(slot="chest",name="cotta",hides="torso,upperarm,forearm,waist,hips",guide=5000,pieces=("sleeves","coat","gambeson","gorget","backplate","pauldrons","tassets","tasset_straps","belt","buckle")),
"trousers":dict(slot="legs",name="braghe",hides="pelvis,thigh,shin",guide=3000,pieces=("trousers","knees","knee_straps")),
"boots":dict(slot="feet",name="stivali",hides="feet,leg_end",guide=2500,pieces=("boots","greaves")),
"gloves":dict(slot="hands",name="guanti",hides="hands,sleeve_end",guide=2500,pieces=("gloves","bracers","bracer_leather")),
"cap":dict(slot="head",name="elmo",hides="hair",guide=2500,pieces=("helmet","aventail")),
}
def share(c):
    """grembiule e trapunta: un telo solo davanti e uno dietro, si passa da una gamba all'altra in 14 cm"""
    return ramp(c[:,0],-.07,.07)
def stiff(**who):
    """piastra tutta d'un pezzo: stesso peso in ogni punto, sulle ossa del suo lato (thigh=.8 -> B-thigh.L a sinistra, B-thigh.R a destra)"""
    def fix(c,W,bones):
        H=np.zeros_like(W)
        for b,k in who.items():
            for s,m in ((".L",c[:,0]>0),(".R",c[:,0]<=0)): n="B-"+b; H[m,bones.index(n+s if n+s in bones else n)]+=k
        return H
    return fix
def cup(c,W,bones):
    """spallaccio: l'orlo interno resta sul collare, il resto va col braccio; da davanti a dietro non si piega. Rampa scelta su 44 pose: più in fuori lo bucano, più in dentro si stacca dal collare"""
    t=.9*ramp(X(c),.11,.20)[:,None]; return stiff(chest=1)(c,W,bones)*(1-t)+stiff(upperArm=1)(c,W,bones)*t
def sunk(*cover):
    """rientro (m) dove il pezzo è coperto, in 3 cm oltre il bordo di chi lo copre: ((pezzi), quanto)"""
    def fn(c,nn):
        import bpy; from common import arrays,edges_of; from mathutils import Vector; from mathutils.bvhtree import BVHTree; from mathutils.kdtree import KDTree
        for names,deep in cover:
            C=[arrays(bpy.data.objects[n+"_low"].data) for n in names]; k=np.cumsum([0]+[len(x) for x,_ in C]); co=np.concatenate([x for x,_ in C]); f=np.concatenate([g+k[i] for i,(_,g) in enumerate(C)]); T=BVHTree.FromPolygons(co.tolist(),f.tolist())
            e,n_=edges_of(f); rim=np.unique(e[n_==1]); K=KDTree(len(rim)); [K.insert(co[i],i) for i in rim]; K.balance()
            on=np.array([T.ray_cast(Vector(p-m*.004),Vector(m),.045)[0] is not None for p,m in zip(c,nn)]); c=c-nn*(deep*on*ramp(np.array([K.find(p)[2] for p in c]),.006,.03))[:,None]
        return c
    return fn
def hung(c,W,bones):
    """piastre appese: seguono la gonna che hanno sotto, ma di traverso non si piegano e per il lungo solo in cima, dove stanno le cinghiette"""
    out=W.copy()
    for m in (((c[:,0]>0)==a)&((c[:,1]>-.05)==b) for a in (0,1) for b in (0,1)):
        z=c[m,2]; K=np.exp(-((z[:,None]-z[None])/.035)**2); out[m]=K@W[m]/K.sum(1,keepdims=True)
    return out
def curtain(c,W,bones):
    """camaglio: in cima, dentro l'orlo dell'elmo, tutto con la testa; l'orlo di sotto posa su collare e schiena e sta quasi tutto col petto (con più testa lo bucavano; col raccordo più in alto si scopriva la nuca)"""
    t=ramp(-c[:,2],-1.645,-1.555)[:,None]; return stiff(head=1)(c,W,bones)*(1-t)+stiff(neck=.1,chest=.9)(c,W,bones)*t
blade=lambda c:ramp(X(c),.13,.18)*ramp(-X(c),-.34,-.28)*ramp(c[:,2],1.26,1.34)     # spalle e scapole: 10 giri portano lo stiramento nei colpi da 4,6 a 2,4 volte, quanto la pelle
wrist=lambda c,nn:c+np.c_[np.sign(c[:,0])*.020*ramp(X(c),.63,.717),c[:,1:]*0]      # misure ai bordi (wear_rules.py), a cottura fatta: maniche fino al polso, braghe fino alla caviglia
shin=lambda c,nn:slim(c,nn)-np.c_[c[:,:2]*0,.022*ramp(-c[:,2],-.17,-.095)]
PIECES={
# ---- cotta: maniche trapuntate che spuntano sotto la maglia, maglia col grembiule, trapunta coi rombi, ferro
"sleeves":dict(**{"from":"sleeves"},worn=wrist,cut="arm",soft=2,like="bracers",near=(.02,.04),under=("coat_plain",),clip=lambda c:np.hypot(c[:,1]-.0166,c[:,2]-1.471)<np.interp(X(c),[.50,.565,.595,.64,.70,.716],[.043,.045,.041,.0335,.0262,.024]),tris=300,half=True,smooth=4,margin=.03,color="#4c5642",need=lambda c:.6*bump(X(c),.60,.03)),
"coat":dict(**{"from":"coat_plain"},cut="shirt",soft=3,skirt=True,like=("gorget","backplate"),near=(.012,.035),free=lambda c:ramp(c[:,2],1.545,1.565)*ramp(-np.hypot(c[:,0],c[:,1]+.033),-.128,-.108),ease=(10,blade),worn=sunk((("pauldrons",),.020),(("gorget","backplate"),.008)),under=("gorget","backplate"),tris=1900,half=True,smooth=6,margin=.022,color="#54575c",
    need=lambda c:np.maximum.reduce([mid(c),.8*bump(X(c),.21,.05)*ramp(c[:,2],1.25,1.32),.8*bump(X(c),.468,.06),.35*ramp(-c[:,2],-.84,-.80)*(X(c)<.3)])),
"gambeson":dict(**{"from":"gambeson"},over=("gambeson_hem",),cut="tube",soft=3,skirt=True,like="coat",near=(.015,.035),worn=sunk((("coat",),.008)),under=("coat_plain","belt"),tris=460,half=True,smooth=5,margin=.03,color="#4c5642",need=lambda c:.4*ramp(-c[:,2],-.80,-.76)),
"gorget":dict(**{"from":"gorget"},over=("rivets",),worn=sunk((("pauldrons",),.008)),soft=0,fix=stiff(chest=1),under=(),tris=300,half=True,smooth=2,margin=.004,color="#74777c",need=mid),
"backplate":dict(**{"from":"backplate"},over=("rivets",),worn=sunk((("pauldrons",),.008)),soft=0,fix=stiff(chest=1),under=("gorget",),tris=300,half=True,smooth=2,margin=.004,color="#74777c",need=mid),
"pauldrons":dict(**{"from":"pauldrons"},over=("rivets",),soft=0,fix=cup,under=(),tris=620,half=True,smooth=2,margin=.004,color="#74777c",need=lambda c:.4*ramp(X(c),.27,.32)),
"tassets":dict(**{"from":"tassets"},over=("rivets","tasset_straps"),reach=.012,on=("coat","gambeson"),soft=2,fix=hung,under=(),tris=480,half=True,smooth=2,margin=.004,color="#74777c"),
"tasset_straps":dict(**{"from":"tasset_straps"},over=("rivets",),on=("tassets","belt"),kind="band",relief=True,color="#3b3735"),
"belt":dict(**{"from":"belt"},over=("rivets",),on=("coat",),kind="band",relief=True,color="#2d2b2b"),
"buckle":dict(**{"from":"buckle"},on=("belt",),kind="plate",relief=True,dens=2.0,color="#84878c"),
# ---- braghe e ginocchiere
"trousers":dict(**{"from":"trousers"},over=("waist",),reach=.014,fill=.25,worn=shin,cut="leg",soft=2,under=(),tris=1900,half=True,smooth=6,color="#4a4c50",need=lambda c:np.maximum.reduce([mid(c),.5*bump(c[:,2],.50,.05),.4*bump(c[:,2],.93,.06)])),
"knees":dict(**{"from":"knees"},over=("knee_rivets",),on=("trousers",),soft=0,fix=stiff(thigh=.8,shin=.2),under=("trousers",),tris=360,half=True,smooth=2,margin=.004,color="#74777c"),
"knee_straps":dict(**{"from":"knee_straps"},over=("knee_rivets",),on=("trousers",),kind="band",relief=True,color="#3b3735"),
# ---- stivali e schinieri
"boots":dict(**{"from":("boots","soles")},voxel=.0028,cut="boots",soft=1,like="greaves",near=(.012,.035),under=("greaves",),tris=1150,half=True,smooth=5,margin=.015,color="#2d2b2b",need=lambda c:np.maximum(.7*bump(c[:,2],.10,.05),.6*ramp(-c[:,2],-.05,-.015))),
"greaves":dict(**{"from":"greaves"},over=("greave_rivets",),cut="tube",soft=0,fix=stiff(shin=1),under=(),tris=1000,half=True,smooth=2,margin=.004,color="#74777c"),
# ---- guanti e bracciali
"gloves":dict(**{"from":"gloves"},over=("glove_pads",),fill=.16,cut="gloves",soft=1,like="bracers",near=(.012,.03),under=("bracers",),tris=1400,half=True,smooth=3,color="#2d2b2b",need=lambda c:np.maximum(.9*ramp(X(c),.80,.86),.5*bump(X(c),.735,.04))),
"bracers":dict(**{"from":"bracers"},over=("bracer_rivets","bracer_leather"),soft=0,fix=stiff(forearm=1),under=(),tris=640,half=True,smooth=2,margin=.004,color="#74777c"),
"bracer_leather":dict(**{"from":"bracer_leather"},only=lambda lo,hi:hi[0]-lo[0]>.1,over=("bracer_rivets",),reach=.016,soft=0,fix=stiff(forearm=1),under=("bracers",),tris=80,half=True,smooth=3,margin=.008,color="#2d2b2b"),      # la fodera che si vede nell'apertura; le cinghiette che la scavalcano restano nella texture
# ---- elmo e camaglio
"helmet":dict(**{"from":"helmet"},over=("helmet_rivets",),cut="hat",soft=0,fix=stiff(head=1),under=(),tris=1650,half=True,smooth=2,margin=.004,color="#74777c",need=lambda c:np.maximum(mid(c),.4*bump(c[:,1],-.15,.04)*ramp(-c[:,2],-1.76,-1.74))),
"aventail":dict(**{"from":"aventail_plain"},soft=0,fix=curtain,under=("helmet",),tris=560,half=True,smooth=5,margin=.012,color="#54575c",need=lambda c:np.maximum(mid(c),.4*ramp(-c[:,2],-1.60,-1.55))),
}
# ---- PROVA NEI GESTI: nome, chi sta sotto, chi sta sopra, fin dove cerca il capo di sopra a riposo, quanto può sprofondare (m)
TEST=[("cosce fuori dalla gonna",("trousers",),("coat","gambeson"),.10,.06),("trapunta fuori dalla maglia",("gambeson",),("coat",),.04,.03),("gonna fuori dalle piastre appese",("coat","gambeson"),("tassets",),.05,.04),("maglia fuori da collare e schiena",("coat",),("gorget","backplate"),.03,.03),
      ("maglia fuori dagli spallacci",("coat","gorget","backplate"),("pauldrons",),.06,.04),("maniche fuori dalla maglia",("sleeves",),("coat",),.04,.03),("maniche fuori dai bracciali",("sleeves","gloves"),("bracers",),.05,.03),("collare fuori dal camaglio",("gorget","backplate","coat"),("aventail",),.06,.04),
      ("braghe fuori dagli schinieri",("trousers",),("greaves","boots"),.06,.03),("stivali fuori dagli schinieri",("boots",),("greaves",),.03,.02),("braghe fuori dalle ginocchiere",("trousers",),("knees",),.05,.03)]
