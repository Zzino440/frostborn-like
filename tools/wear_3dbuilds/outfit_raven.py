# Outfit da guerriero, raro (raven, «del corvo»), sulle sezioni della base `hunter`: quali pezzi fanno ogni capo, quanti triangoli, da chi prendono i pesi. Lo leggono gli script outfit_*.py;
# le chiavi dei pezzi sono spiegate in outfit_hunter_leather.py, outfit_explorer.py e outfit_bulwark.py. In più qui:
#   sheet = il foglio della texture deciso qui (posto in metri -> mm), senza tagliare: serve alla tunica, che sotto le piume non si vede e lì prende pochi pixel
#   whole = destra e sinistra non condividono la texture: il corvo sul petto guarda da una parte sola
#   kind="mesh" = piume d'acciaio, sfere e piastrine già scritte in triangoli dal generatore (gen_raven.py), col rilievo della loro scultura; il peso ce l'hanno già in low.json, la gonna invece segue la tunica, punto per punto
import numpy as np
from reduce import ramp,bump
from outfit_bulwark import X,mid,stiff,sunk,wrist,shin
ID="raven"                                                                  # nome nel viewer: wear_<capo>_<ID>
SCULPT="art/wear_bases/hunter/raven/sculpt"; BODY="art/wear_bases/hunter/sculpt"; WORK="art/blender/items/wear/raven"
TIGHT=True
LINING=1.1                                                                  # niente fodera oltre il bordo: nel gioco si vede il rovescio del davanti
# ---- CAPI
ITEMS={
"coat":dict(slot="chest",name="cotta",hides="torso,upperarm,forearm,waist,hips",guide=5000,pieces=("tunic","sleeves","cuirass","gorget","gorget_rim","torc","torc_heads","shoulder_lining","shoulder_plumes","shoulder_caps","shoulder_bars","bar_ends","back_plumes","back_clasp","belt","belt_bronze","faulds","skirt_plumes")),
"trousers":dict(slot="legs",name="braghe",hides="pelvis,thigh,shin",guide=3000,pieces=("trousers","knee_guards","knee_straps")),
"boots":dict(slot="feet",name="stivali",hides="feet,leg_end",guide=2500,pieces=("boots","shin_guards","shin_rings","shin_plumes","shoe_blades")),
"gloves":dict(slot="hands",name="guanti",hides="hands,sleeve_end",guide=2500,pieces=("gloves","vambraces")),
"cap":dict(slot="head",name="elmo",hides="hair",guide=2500,pieces=("helmet","helmet_plumes","crest")),
}
def share(c):
    """gonna: da una gamba all'altra in 26 cm, così davanti e dietro piega larga e le piume restano fuori"""
    return ramp(c[:,0],-.13,.13)
def bodice(c,W,bones):
    """corazza: rigida di traverso, per il lungo passa dai fianchi alla vita al petto (z 1,085 - 1,15 - 1,29); stessi pesi del generatore"""
    a,b=ramp(c[:,2],1.085,1.15)[:,None],ramp(c[:,2],1.15,1.29)[:,None]; return stiff(spine=.75,hips=.25)(c,W,bones)*(1-a)+(stiff(spine=1)(c,W,bones)*(1-b)+stiff(chest=1)(c,W,bones)*b)*a
def hung(c,W,bones):
    """piastre appese: seguono la gonna che hanno sotto, ma di traverso non si piegano; un gruppo per fianco e il grembiulino davanti"""
    out=W.copy(); mid_=X(c)<.112
    for m in (mid_&(c[:,1]<0),~mid_&(c[:,0]>0),~mid_&(c[:,0]<0)):
        if m.any(): z=c[m,2]; K=np.exp(-((z[:,None]-z[None])/.035)**2); out[m]=K@W[m]/K.sum(1,keepdims=True)
    return out
HEM=(lambda t:(t,np.r_[0,np.cumsum(np.hypot(np.diff(.314*np.sin(t)),np.diff(.196*np.cos(t))))]))(np.linspace(0,np.pi,181))
def skirt_sheet(c):
    """gonna della tunica stesa: il giro dell'orlo in largo, la quota in alto; sopra 0,78 m sta sotto le piume e si schiaccia a un quarto"""
    return 1000*np.c_[np.interp(np.arctan2(X(c)/.314,-(c[:,1]+.053)/.196),*HEM),np.interp(c[:,2],[.64,.78,1.10],[0,.14,.22])]
def belted(c,W,bones):
    """in cima, sotto il cinturone, la gonna va col cinturone: chinandosi non si scopre l'attacco"""
    t=ramp(c[:,2],.99,1.055)[:,None]; return W*(1-t)+stiff(hips=.5,spine=.5)(c,W,bones)*t
GIRO=((.65,.72,.80,.88,.96,1.04),(1,.89,.815,.78,.69,.645))                  # quanto è larga la gonna a ogni quota
def short(c):
    """orlo alla linea sopra le ginocchia (0,674): la gonna sale di 2,4 cm lungo la sua superficie, a poco a poco da z 1,0 in giù, tunica e piume insieme"""
    z=c[:,2]+.0245*ramp(-c[:,2],-1.,-.66); k=np.interp(z,*GIRO)/np.interp(c[:,2],*GIRO); return np.c_[c[:,0]*k,(c[:,1]+.053)*k-.053,z]
def tucked(c,nn):
    """gorgiera: la faccia interna rientra di 4 mm, sennò ridotta buca quella fuori"""
    y=c[:,1]+.033; k=-(nn[:,0]*c[:,0]+nn[:,1]*y)/np.hypot(c[:,0],y); return c+nn*(.004*ramp(k,.2,.7)*ramp(-c[:,2],-1.590,-1.585))[:,None]
def begun(c,nn):
    """bracciali: il giro del gomito parte da 0,575, come ogni guanto"""
    c=c.copy(); c[:,0]+=np.sign(c[:,0])*.0036*ramp(-X(c),-.60,-.572); return c
plume=dict(kind="mesh",relief=True,reach=.004,stack=2)
PIECES={
# ---- cotta: tunica di lana (gonna e maniche divise, in mezzo c'è la corazza), acciaio, bronzo, piume
"tunic":dict(**{"from":"coat"},over=("hem_braid",),reach=.018,sheet=skirt_sheet,soft=3,skirt=True,fix=belted,worn=lambda c,nn:short(c-nn*(.012*ramp(c[:,2],.64,.73))[:,None]),under=("belt",),clip=lambda c:c[:,2]>1.07,tris=440,half=True,smooth=6,margin=.002,color="#54283a",need=lambda c:np.maximum(mid(c),.4*ramp(-c[:,2],-.74,-.70))),
"sleeves":dict(**{"from":"coat"},over=("extra_embroidery",),cut="arm",soft=2,like=("cuirass",),near=(.008,.03),worn=lambda c,nn:wrist(sunk((("shoulder_lining",),.014),(("gorget",),.014))(c,nn),nn),under=("cuirass","shoulder_lining"),clip=lambda c:(c[:,2]<1.22)|(X(c)<np.where(c[:,2]>1.50,.06,.12)),tris=940,half=True,smooth=4,margin=.022,color="#54283a",
    need=lambda c:np.maximum.reduce([.8*bump(X(c),.21,.05)*ramp(c[:,2],1.25,1.32),.8*bump(X(c),.468,.06)])),
"cuirass":dict(**{"from":("cuirass","cuirass_rims")},voxel=.0016,over=("raven",),reach=.018,whole=True,dens=1.25,soft=0,fix=bodice,under=("back_plumes","gorget","belt","shoulder_lining"),keep=lambda c:(c[:,1]>.04)&(c[:,2]<1.36),tris=680,half=True,smooth=2,margin=.014,color="#5a564f",need=mid),
"gorget":dict(**{"from":"gorget"},over=("gorget_edge","gorget_rim"),soft=0,fix=stiff(chest=1),worn=tucked,under=("back_plumes",),keep=lambda c:c[:,2]>1.52,tris=320,half=True,smooth=2,margin=.010,color="#4c5965",need=mid),      # dietro resta il giro del collo: chinandosi ci si guarda dentro
"gorget_rim":dict(**{"from":"gorget_rim"},kind="cord",relief=True,color="#8c6440"),
"torc":dict(**{"from":"torc"},kind="cord",relief=True,color="#8c6440"),
"torc_heads":dict(**{"from":"extra_torc"},voxel=.0008,soft=0,fix=stiff(chest=1),under=("gorget",),tris=200,half=True,smooth=1,margin=.004,color="#8c6440"),
"shoulder_lining":dict(**{"from":"shoulder_lining"},kind="mesh",relief=True,color="#585450"),
"shoulder_plumes":dict(**{"from":"shoulder_plumes"},over=("shoulder_plumes_edge",),color="#4c5965",**plume),
"shoulder_caps":dict(**{"from":("shoulder_caps","shoulder_loops")},soft=0,fix=stiff(chest=.62,shoulder=.26,upperArm=.12),worn=lambda c,nn:c+nn*.0015,under=("shoulder_plumes",),tris=320,half=True,smooth=2,margin=.006,color="#8c6440"),
"shoulder_bars":dict(**{"from":"shoulder_bars"},kind="cord",relief=True,color="#8c6440"),
"bar_ends":dict(**{"from":"shoulder_bars"},kind="mesh",relief=True,stack=1,color="#8c6440"),
"back_plumes":dict(**{"from":"back_plumes"},over=("back_plumes_edge",),color="#4c5965",**plume),
"back_clasp":dict(**{"from":"back_clasp"},kind="mesh",relief=True,color="#8c6440"),
"belt":dict(**{"from":"belt"},over=("belt_bronze",),reach=.014,kind="band",relief=True,color="#3a3537"),
"belt_bronze":dict(**{"from":"belt_bronze"},kind="mesh",relief=True,dens=1.4,color="#8c6440"),
"faulds":dict(**{"from":("faulds","fauld_rims")},voxel=.0016,over=("extra_inlay",),on=("tunic",),soft=2,fix=hung,under=("belt",),tris=420,half=True,smooth=2,margin=.010,color="#4c5965",need=mid),
"skirt_plumes":dict(**{"from":"skirt_plumes"},over=("skirt_plumes_edge",),on=("tunic",),skirt=True,worn=lambda c,nn:short(c),color="#4c5965",**plume),
# ---- braghe e ginocchiere
"trousers":dict(**{"from":"trousers"},over=("waist",),reach=.014,fill=.25,worn=shin,cut="leg",soft=2,under=(),tris=1900,half=True,smooth=6,color="#3f3438",need=lambda c:np.maximum.reduce([mid(c),.5*bump(c[:,2],.50,.05),.4*bump(c[:,2],.93,.06)])),
"knee_guards":dict(**{"from":("knee_guards","knee_rims")},over=("extra_inlay",),on=("trousers",),soft=0,fix=stiff(thigh=.8,shin=.2),under=("trousers",),tris=400,half=True,smooth=2,margin=.004,color="#4c5965"),
"knee_straps":dict(**{"from":"knee_straps"},on=("trousers",),kind="band",relief=True,color="#3a3537"),
# ---- stivali, schinieri con le penne sul polpaccio, lame sul piede
"boots":dict(**{"from":("boots","soles")},voxel=.0028,cut="boots",soft=1,like="shin_guards",near=(.012,.035),under=("shin_guards","shin_plumes"),tris=1050,half=True,smooth=5,margin=.015,color="#2d2b2c",need=lambda c:np.maximum(.7*bump(c[:,2],.10,.05),.6*ramp(-c[:,2],-.05,-.015))),
"shin_guards":dict(**{"from":"shin_guards"},over=("shin_bronze","extra_inlay"),reach=.012,soft=0,fix=stiff(shin=1),under=(),tris=420,half=True,smooth=2,margin=.004,color="#4c5965"),
"shin_rings":dict(**{"from":"shin_bronze"},kind="cord",relief=True,color="#8c6440"),
"shin_plumes":dict(**{"from":"shin_plumes"},over=("shin_plumes_edge",),color="#4c5965",**plume),
"shoe_blades":dict(**{"from":("extra_shoes","extra_shoes_edge")},on=("boots",),soft=0,under=("boots",),tris=240,half=True,smooth=1,margin=.004,color="#4c5965"),
# ---- guanti e bracciali a penne
"gloves":dict(**{"from":"gloves"},over=("glove_pads",),fill=.16,cut="gloves",soft=1,like="vambraces",near=(.012,.03),under=("vambraces",),tris=1400,half=True,smooth=3,color="#2d2b2c",need=lambda c:np.maximum(.9*ramp(X(c),.80,.86),.5*bump(X(c),.735,.04))),
"vambraces":dict(**{"from":("vambraces","vambraces_in","vambraces_bronze")},over=("vambraces_edge",),cut="arm",soft=0,fix=stiff(forearm=1),worn=begun,under=(),tris=700,half=True,smooth=2,margin=.004,color="#4c5965"),
# ---- elmo: calotta, fascia e guance; piume; testa di corvo sulla fronte
"helmet":dict(**{"from":("helmet","helmet_bronze")},over=("helmet_trim",),cut="hat",soft=0,fix=stiff(head=1),under=("helmet_plumes",),tris=1300,half=True,smooth=2,margin=.008,color="#4c5965",need=mid),
"helmet_plumes":dict(**{"from":"helmet_plumes"},over=("helmet_plumes_edge",),color="#4c5965",**plume),
"crest":dict(**{"from":"extra_crest"},voxel=.0008,soft=0,fix=stiff(head=1),under=("helmet",),tris=260,half=True,smooth=1,margin=.004,color="#8c6440",need=mid),
}
# ---- PROVA NEI GESTI: nome, chi sta sotto, chi sta sopra, fin dove cerca il capo di sopra a riposo, quanto può sprofondare (m)
TEST=[("cosce fuori dalla gonna",("trousers",),("tunic","skirt_plumes"),.10,.06),("tunica fuori dalle piume della gonna",("tunic",),("skirt_plumes",),.05,.03),("piume fuori dai fianchi",("tunic","skirt_plumes"),("faulds",),.05,.04),("maniche fuori dalla corazza",("sleeves",),("cuirass",),.04,.03),
      ("maniche fuori dalle spalle",("sleeves",),("shoulder_lining","shoulder_plumes"),.07,.05),("corazza fuori dalle piume",("cuirass","gorget"),("shoulder_plumes","back_plumes","shoulder_caps"),.06,.04),("maniche fuori dai bracciali",("sleeves","gloves"),("vambraces",),.05,.03),("collare fuori dalle piume dell'elmo",("gorget","gorget_rim","back_plumes"),("helmet_plumes",),.08,.05),
      ("braghe fuori dagli schinieri",("trousers",),("shin_guards","shin_plumes","boots"),.06,.03),("stivali fuori dagli schinieri",("boots",),("shin_guards","shin_plumes"),.03,.02),("stivali fuori dalle lame",("boots",),("shoe_blades",),.02,.02),("braghe fuori dalle ginocchiere",("trousers",),("knee_guards",),.05,.03)]
