# Outfit dell'esploratore (raro), sulle sezioni della base `hunter`: quali pezzi fanno ogni capo, quanti triangoli, da chi prendono i pesi. Lo leggono gli script outfit_*.py;
# le chiavi dei pezzi sono spiegate in outfit_hunter_leather.py. In più qui:
#   from = anche più sculture, fuse in una pelle sola (voxel = finezza, m); over = sculture sottili (ricami, righe, fasce, bordi) che restano nella texture del pezzo che le porta (reach = fin dove si cercano, m)
#   both = pezzo a metà specchiata sotto un capo che non è simmetrico (la mantella): si tiene quello che si vede da una parte o dall'altra; one = si tiene solo l'isola più grande; fill = si chiudono i buchi col bordo più corto di così (m)
#   like = dove passa sotto quel pezzo ne prende i pesi; worn = ritocco di forma dopo la cottura, perché addosso non buchi (la texture resta quella)
#   relief = pezzo piccolo che legge il rilievo dalla sua scultura; kind "mask" = foglio sagomato con fessure (occhiali), "teeth" = frangia; fur = bordi di pelo del capo (voci "fur" di low.json, fatte da fur_cards.py)
import numpy as np
from reduce import ramp,bump
ID="explorer"                                                               # nome nel viewer: wear_<capo>_<ID>
SCULPT="art/wear_bases/hunter/explorer/sculpt"; BODY="art/wear_bases/hunter/sculpt"; WORK="art/blender/items/wear/explorer"
LINING=1.1                                                                  # niente fodera oltre il bordo: nel gioco si vede il rovescio del davanti
X=lambda c:np.abs(c[:,0])
mid=lambda c:1.*(X(c)<.002)                                                  # la linea di mezzo resta dritta
# ---- CAPI
ITEMS={
"coat":dict(slot="chest",name="giacca",hides="torso,upperarm,forearm,waist",guide=5000,pieces=("sleeves","coat","half","mantle","fringe","belt","cords","plaques","buttons","rope","brooch"),fur=("fur_hem","fur_half")),
"trousers":dict(slot="legs",name="braghe",hides="pelvis,thigh,shin",guide=3000,pieces=("trousers","wraps","knees")),
"boots":dict(slot="feet",name="stivali",hides="feet,leg_end",guide=2500,pieces=("boots","cuffs","boot_straps","boot_buckles","boot_discs"),fur=("fur_cuff","fur_ankle")),
"gloves":dict(slot="hands",name="guanti",hides="hands,sleeve_end",guide=2500,pieces=("gloves","gauntlets","glove_cords","glove_disc","glove_studs","glove_buckles"),fur=("fur_glove",)),
"cap":dict(slot="head",name="cappello",hides="hair",guide=2500,pieces=("hat","goggles","hat_strap","hat_studs","hat_buckles"),fur=("fur_hat",)),
}
def share(c):
    """quanto un punto sotto la cintura va con la gamba sinistra: davanti la giacca è aperta, ogni lembo segue la sua coscia; dietro si passa in mezzo, di più dove comincia lo spacco"""
    back=ramp(c[:,1],-.05,.03); w=.015+.055*ramp(c[:,2],.86,.96); return ramp(c[:,0],-.004,.004)*(1-back)+ramp(c[:,0]/w,-1,1)*back
def head(c,W,bones):
    """cappello: tutto con la testa; paraorecchie e nuca, che poggiano sulle spalle, in parte col collo e il petto"""
    t=.6*ramp(-c[:,2],-1.66,-1.53); H=np.zeros_like(W); H[:,bones.index("B-head")]=1-t; H[:,bones.index("B-neck")]=t*.4; H[:,bones.index("B-chest")]=t*.6; return H
def collar(c,W,bones):
    """collo della mantella: sta dentro il cappello, quindi segue un poco la testa (di più la nuca lo buca, di meno esce dal cappello)"""
    t=(.2*ramp(c[:,2],1.52,1.60))[:,None]; H=np.zeros_like(W); H[:,bones.index("B-head")]=1; return W*(1-t)+H*t
def nape(c):
    """collo della mantella: dietro 7 mm più largo in cima, sennò correndo la nuca lo buca"""
    d=c[:,:2]-(0,-.045); return c+np.c_[d/np.linalg.norm(d,axis=1,keepdims=True),c[:,0]*0]*(.007*ramp(c[:,2],1.53,1.59)*ramp(c[:,1],-.03,.0))[:,None]
def slim(c,nn):
    """braghe: sotto la giacca 15 mm più strette, sennò correndo e colpendo la coscia la buca"""
    n=nn*(1,1,0); return c-n/np.linalg.norm(n,axis=1,keepdims=True).clip(1e-6)*(.015*ramp(c[:,2],.70,.80)*ramp(-c[:,2],-1.0,-.94))[:,None]
def ankle(c,nn):
    """fasce: in fondo si allargano sul collo del piede e sul tallone, sennò senza stivali la pelle le buca; l'orlo, frastagliato dalla riduzione, torna un arco"""
    d=c[:,:2]-np.c_[.161*np.sign(c[:,0]),0*c[:,0]+.02]; d/=np.linalg.norm(d,axis=1,keepdims=True); k=ramp(-c[:,2],-.14,-.09)*(.008+.018*np.clip(-d[:,1],0,1)**2+.005*np.clip(d[:,1],0,1)**2); return np.c_[c[:,:2]+d*k[:,None],np.where(c[:,2]<.089,.070+.014*np.clip(-d[:,1],0,1)**2,c[:,2])]
PIECES={
"sleeves":dict(**{"from":"sleeves"},over=("forearm","bands_wine"),cut="arm",soft=2,under=("coat","half","mantle"),tris=800,half=True,smooth=5,margin=.02,clip=lambda c:(X(c)>.5)&(X(c)<.70)&(np.hypot(c[:,1]-.015,c[:,2]-1.469)<np.interp(X(c),[.54,.584,.654,.70],[.045,.036,.029,.024])),color="#5c6d7f",need=lambda c:np.maximum(.9*bump(X(c),.468,.06),.3*ramp(X(c),.68,.71))),
"coat":dict(**{"from":"coat"},over=("trim","seams","emb_coat"),cut="side",soft=3,skirt=True,like="mantle",under=("mantle","belt","half"),clip=lambda c:(X(c)<.09)&(c[:,2]>1.41),both=True,one=True,tris=1440,half=True,smooth=8,margin=.02,color="#43362f",need=lambda c:np.maximum.reduce([mid(c),.5*bump(c[:,2],1.05,.05),.35*ramp(-c[:,2],-.80,-.76)])),
"half":dict(**{"from":"half"},over=("bands_wine","bands_slate"),on=("sleeves",),like="mantle",cut="arm",soft=2,under=("mantle","coat"),both=True,tris=330,half=True,smooth=4,margin=.015,color="#65493a"),
"mantle":dict(**{"from":"mantle"},over=("emb_mantle",),fix=collar,ends=nape,cut="mantle",soft=3,under=(),tris=1000,smooth=6,color="#64303a",need=lambda c:np.maximum(.5*ramp(c[:,2],1.50,1.54),.2*ramp(X(c),.15,.20))),
"trousers":dict(**{"from":"trousers"},over=("stripes","pinstripes","sideband","emb_side","waist"),reach=.012,fill=.25,worn=slim,cut="leg",soft=2,under=(),tris=2000,half=True,smooth=6,color="#5c6d7f",need=lambda c:np.maximum.reduce([mid(c),.5*bump(c[:,2],.50,.05),.4*bump(c[:,2],.93,.06)])),
"wraps":dict(**{"from":"wraps"},ends=lambda c:c-np.c_[c[:,:2]*0,.024*ramp(-c[:,2],-.16,-.09)],worn=ankle,cut="tube",dens=.5,soft=2,under=("trousers",),tris=360,half=True,smooth=5,color="#604e45"),
"knees":dict(**{"from":("knees","knee_rims")},over=("emb_knee",),on=("trousers",),soft=0,under=("trousers",),tris=300,half=True,smooth=2,color="#65493a"),
"boots":dict(**{"from":("boots","shaft","soles","welts")},voxel=.0028,cut="boots",soft=1,under=("cuffs",),tris=1100,half=True,smooth=5,color="#65493a",need=lambda c:np.maximum(.7*bump(c[:,2],.10,.05),.6*ramp(-c[:,2],-.05,-.015))),
"cuffs":dict(**{"from":"cuffs"},on=("boots",),cut="tube",soft=2,under=("boots",),tris=380,half=True,smooth=4,color="#64303a"),
"gloves":dict(**{"from":("gloves","wrist_band")},voxel=.0018,fill=.16,over=("emb_wrist","emb_glove"),cut="gloves",soft=1,under=("gauntlets",),tris=1320,half=True,smooth=3,color="#43362f",need=lambda c:np.maximum(.9*ramp(X(c),.80,.86),.5*bump(X(c),.735,.04))),
"gauntlets":dict(**{"from":"gauntlets"},over=("glove_strap",),cut="arm",soft=2,under=("gloves",),tris=380,half=True,smooth=4,color="#65493a"),
"hat":dict(**{"from":"hat"},over=("hat_band","emb_hat"),cut="hat",soft=0,fix=head,under=("goggles",),tris=1620,half=True,smooth=5,margin=.012,color="#64303a",need=lambda c:np.maximum(mid(c),.35*ramp(c[:,2],1.80,1.86))),
"goggles":dict(**{"from":"goggles"},on=("hat",),kind="mask",relief=True,dens=1.3,color="#ddd0b6"),
"fringe":dict(**{"from":"fringe"},on=("mantle",),kind="teeth",color="#7d4049"),
"belt":dict(**{"from":"belt"},over=("cords","plaques"),on=("coat",),kind="band",relief=True,color="#65493a"),
"cords":dict(**{"from":"cords"},on=("belt",),kind="cord",stack=1,relief=True,color="#4a5f78"),
"plaques":dict(**{"from":"plaques"},on=("belt",),kind="plate",stack=2,relief=True,dens=1.8,color="#ad8d42"),
"buttons":dict(**{"from":"buttons"},on=("coat",),kind="plate",stack=1,relief=True,dens=1.8,color="#ad8d42"),
"rope":dict(**{"from":"rope"},on=("belt",),kind="cord",relief=True,color="#ab9066"),
"brooch":dict(**{"from":"brooch"},over=("gem",),on=("mantle",),kind="plate",relief=True,dens=2.4,color="#ad8d42"),
"glove_cords":dict(**{"from":"glove_cords"},on=("gloves",),kind="cord",stack=1,relief=True,color="#4a5f78"),
"glove_disc":dict(**{"from":"glove_disc"},over=("glove_gold",),on=("gauntlets",),kind="plate",relief=True,dens=2.2,color="#ddd0b6"),
"glove_studs":dict(**{"from":"glove_gold"},on=("gauntlets","gloves"),kind="plate",stack=2,relief=True,dens=1.8,color="#ad8d42"),
"glove_buckles":dict(**{"from":"glove_gold"},on=("gauntlets",),kind="frame",relief=True,dens=1.4,color="#ad8d42"),
"boot_straps":dict(**{"from":"boot_straps"},on=("boots",),kind="band",color="#43362f"),
"boot_buckles":dict(**{"from":"boot_gold"},on=("boot_straps",),kind="frame",relief=True,dens=1.4,color="#ad8d42"),
"boot_discs":dict(**{"from":"boot_discs"},over=("boot_gold","boot_straps"),on=("cuffs",),kind="plate",relief=True,dens=2.2,color="#ddd0b6"),
"hat_strap":dict(**{"from":"hat_strap"},on=("hat",),kind="band",color="#43362f"),
"hat_studs":dict(**{"from":"hat_gold"},on=("hat",),kind="plate",stack=2,relief=True,dens=1.6,color="#ad8d42"),
"hat_buckles":dict(**{"from":"hat_gold"},on=("hat",),kind="frame",relief=True,dens=1.4,color="#ad8d42"),
}
# ---- PELO: bordo di low.json -> frange (fur_cards.py), coi pesi del pezzo da cui nascono; roll = anche il rotolo sotto (bordi che si vedono da dietro)
FUR={"fur_hem":dict(on=("coat",)),"fur_half":dict(on=("half",)),"fur_cuff":dict(on=("cuffs",)),"fur_ankle":dict(on=("boots",)),"fur_glove":dict(on=("gauntlets",)),"fur_hat":dict(on=("hat",),roll=True)}
# ---- PROVA NEI GESTI: nome, chi sta sotto, chi sta sopra, fin dove cerca il capo di sopra a riposo, quanto può sprofondare (m)
TEST=[("cosce fuori dalla giacca",("trousers",),("coat",),.10,.06),("braghe fuori dagli stivali",("trousers","wraps"),("boots","cuffs"),.06,.03),("maniche fuori dai polsini",("sleeves",),("gauntlets",),.05,.03),("maniche fuori dalle mezze maniche",("sleeves",),("half",),.05,.03),
      ("giacca fuori dalla mantella",("coat","half"),("mantle",),.06,.04),("giacca fuori dal cinturone",("coat",),("belt",),.03,.03),("mantella fuori dal cappello",("mantle",),("hat",),.06,.04),("braghe fuori dalle ginocchiere",("trousers",),("knees",),.03,.02)]
