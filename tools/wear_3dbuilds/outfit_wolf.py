# Outfit del signore dei lupi (epico), sulle sezioni della base `hunter`: quali pezzi fanno ogni capo, quanti triangoli, da chi prendono i pesi. Lo leggono gli script outfit_*.py;
# le chiavi dei pezzi sono spiegate in outfit_hunter_leather.py e outfit_explorer.py. In più qui:
#   lining = quanto si deve vedere una faccia che guarda il corpo per tenerla (la fodera del cappuccio, aperto davanti)
#   share = divisione tra le cosce solo di quel pezzo
#   mantello, cappuccio, pelle di lupo e gambali sono gusci che portano cotte le ciocche scolpite (fur_* in over); sopra, file di frange (FUR)
import os
import numpy as np
from reduce import ramp,bump
from outfit_explorer import collar,slim
ID="wolf"                                                                   # nome nel viewer: wear_<capo>_<ID>
SCULPT="art/wear_bases/hunter/wolf/sculpt"; BODY="art/wear_bases/hunter/sculpt"; WORK="art/blender/items/wear/wolf"
LINING=1.1                                                                  # niente fodera oltre il bordo: nel gioco si vede il rovescio del davanti
X=lambda c:np.abs(c[:,0])
mid=lambda c:1.*(X(c)<.002)                                                  # la linea di mezzo resta dritta
# ---- CAPI
ITEMS={
"coat":dict(slot="chest",name="giacca",hides="torso,upperarm,forearm,waist",guide=5000,pieces=("sleeves","coat","tunic","tails","pauldrons","mantle","pelt","belt","buckle","belt_frame","strap","strap_frame","bag","tabs","tabs_red","clasps","chains","necklace","teeth"),fur=("fur_mantle","fur_pelt")),
"trousers":dict(slot="legs",name="braghe",hides="pelvis,thigh,shin",guide=3000,pieces=("trousers","knees","knee_straps","knee_frames")),
"boots":dict(slot="feet",name="stivali",hides="feet,leg_end",guide=2500,pieces=("boots","shaft","boot_straps","boot_frames"),fur=("fur_boot","fur_ankle","fur_cuff")),
"gloves":dict(slot="hands",name="guanti",hides="hands,sleeve_end",guide=2500,pieces=("gloves","bracers","hand_plate"),fur=("fur_bracer",)),
"cap":dict(slot="head",name="cappuccio",hides="hair",guide=2500,pieces=("hood","hood_lining","ears"),fur=("fur_hood","fur_face")),
}
def share(c):
    """quanto un punto sotto la cintura va con la gamba sinistra: davanti la giacca è aperta e la tunica ha lo spacco (in cima, dove è ancora chiusa, si passa piano), dietro le falde si passano in mezzo"""
    back=ramp(c[:,1],-.05,.03); w=.004+.030*ramp(c[:,2],.95,1.02); b=.015+.055*ramp(c[:,2],.86,.96); return ramp(c[:,0]/w,-1,1)*(1-back)+ramp(c[:,0]/b,-1,1)*back
def drape(c):
    """pelle di lupo: un telo solo appoggiato sulle due falde, si passa da una gamba all'altra in 18 cm"""
    return ramp(c[:,0],-.09,.09)
def hooded(c,W,bones):
    """cappuccio: con la testa fin sotto il mento, poi i lembi davanti e la nuca restano appoggiati al mantello"""
    t=ramp(c[:,2],1.50,1.61)[:,None]; H=np.zeros_like(W); H[:,bones.index("B-head")]=1; return W*(1-t)+H*t
# misure ai bordi (wear_rules.py), a cottura fatta: maniche fino al polso, braghe fino alla caviglia, cima degli stivali sotto il ginocchio
wrist=lambda c,nn:c+np.c_[np.sign(c[:,0])*.020*ramp(X(c),.63,.717),c[:,1:]*0]
shin=lambda c,nn:slim(c,nn)-np.c_[c[:,:2]*0,.022*ramp(-c[:,2],-.17,-.095)]
calf=lambda c,nn:c-np.c_[c[:,:2]*0,.015*ramp(c[:,2],.33,.46)]
FURS=lambda *n:tuple(q for x in n for q in (x+"_light",x,x+"_dark") if os.path.exists(os.path.join(SCULPT,q+".stl")))      # le tinte scolpite di un pelo
PIECES={
# ---- giacca
"sleeves":dict(**{"from":"sleeves"},over=("seams",),worn=wrist,cut="arm",soft=2,under=("coat","pauldrons","mantle"),tris=800,half=True,smooth=4,margin=.02,color="#3a3c41",need=lambda c:np.maximum(.9*bump(X(c),.468,.06),.3*ramp(X(c),.68,.71))),
"coat":dict(**{"from":"coat"},over=("lapels","loz_dark","loz_red","trim_bed","trim","strap","strap_silver","seams","red_edges","studs_coat"),reach=.012,cut="side",soft=3,skirt=True,like="mantle",under=("mantle","belt","pelt","pauldrons","strap"),both=True,one=True,tris=1340,half=True,smooth=8,margin=.02,color="#3f3b3a",need=lambda c:np.maximum.reduce([mid(c),.5*bump(c[:,2],1.05,.05),.35*ramp(-c[:,2],-.80,-.76)])),
"tunic":dict(**{"from":"tunic"},over=("lapels","trim_bed","trim","seams","red_edges","studs_coat"),reach=.012,soft=3,skirt=True,like="mantle",under=("coat","lapels","belt","mantle","strap","hood"),tris=420,half=True,smooth=5,margin=.02,color="#5a282d",need=lambda c:np.maximum(mid(c),.5*ramp(c[:,2],1.54,1.58))),
"tails":dict(**{"from":"tails"},over=("trim_bed","trim","seams","red_edges","studs_coat"),reach=.012,soft=3,skirt=True,under=("coat","pelt","belt"),tris=230,half=True,smooth=5,margin=.03,color="#4d4643"),
"pauldrons":dict(**{"from":"pauldrons"},over=("pauldron_rims","seams","studs_coat"),reach=.012,on=("sleeves",),like="mantle",soft=2,under=("mantle",),tris=420,half=True,smooth=2,margin=.015,color="#4d4643"),
"mantle":dict(**{"from":"mantle"},over=FURS("fur_mantle"),reach=.045,fix=collar,soft=3,under=("hood",),tris=640,half=True,smooth=6,margin=.03,color="#505257",need=lambda c:np.maximum(mid(c),.3*ramp(X(c),.15,.20))),
"pelt":dict(**{"from":"pelt"},over=FURS("fur_pelt"),reach=.045,soft=3,skirt=True,share=drape,under=("belt",),tris=150,half=True,smooth=6,color="#505257",need=mid),
"belt":dict(**{"from":"belt"},over=("belt_rims","belt_silver"),on=("coat",),kind="band",relief=True,color="#2e2b2b"),
"buckle":dict(**{"from":"buckle"},over=("wolf",),on=("belt",),kind="plate",relief=True,dens=2.2,color="#8a8d93"),
"belt_frame":dict(**{"from":"belt_silver"},on=("belt",),kind="frame",relief=True,dens=1.4,color="#b0b3b8"),
"strap":dict(**{"from":"strap"},over=("strap_silver",),on=("coat",),kind="band",relief=True,color="#54392c"),
"strap_frame":dict(**{"from":"strap_silver"},on=("strap",),kind="frame",relief=True,dens=1.4,color="#b0b3b8"),
"bag":dict(**{"from":"bag"},over=("bag_rim","strap_silver"),on=("belt",),soft=0,under=("belt",),tris=120,smooth=2,color="#4d4643"),
"tabs":dict(**{"from":"tabs"},over=("studs_coat",),on=("coat",),kind="plate",stack=2,relief=True,color="#4d4643"),
"tabs_red":dict(**{"from":"tabs_red"},over=("studs_coat",),on=("coat",),kind="plate",stack=2,relief=True,color="#5a282d"),
"clasps":dict(**{"from":"clasps"},on=("mantle",),kind="plate",relief=True,dens=2.2,color="#b0b3b8"),
"chains":dict(**{"from":"chains"},on=("tunic",),kind="cord",relief=True,dens=1.8,color="#b0b3b8"),
"necklace":dict(**{"from":"teeth"},on=("tunic",),kind="cord",where=lambda q:len(q["pts"])==12,color="#6a4a38"),
"teeth":dict(**{"from":"teeth"},over=("caps",),on=("tunic",),kind="cord",where=lambda q:len(q["pts"])==4,relief=True,dens=1.8,color="#ddd0b6"),
# ---- braghe
"trousers":dict(**{"from":"trousers"},over=("waist","thigh_panels","panel_rims","panel_red","leg_seams"),reach=.014,fill=.25,worn=shin,cut="leg",soft=2,under=(),tris=1900,half=True,smooth=6,color="#3a3c41",need=lambda c:np.maximum.reduce([mid(c),.5*bump(c[:,2],.50,.05),.4*bump(c[:,2],.93,.06)])),
"knees":dict(**{"from":("knees","knee_rims")},over=("knee_studs","leg_seams"),on=("trousers",),soft=0,under=("trousers",),tris=280,half=True,smooth=2,color="#4d4643"),
"knee_straps":dict(**{"from":"knee_straps"},on=("trousers",),kind="band",color="#54392c"),
"knee_frames":dict(**{"from":"knee_studs"},on=("knee_straps",),kind="frame",relief=True,dens=1.4,color="#b0b3b8"),
# ---- stivali: piede di cuoio, gambale di pelo col davanti di cuoio
"boots":dict(**{"from":("boots","soles","welts")},voxel=.0028,over=("boot_seams",),cut="boots",soft=1,under=("boot_pelt","boot_front"),tris=760,half=True,smooth=5,color="#2e2b2b",need=lambda c:np.maximum(.7*bump(c[:,2],.10,.05),.6*ramp(-c[:,2],-.05,-.015))),
"shaft":dict(**{"from":("boot_pelt","boot_front","boot_tongue")},voxel=.0028,over=("boot_seams","boot_silver",*FURS("fur_boot","fur_ankle","fur_cuff")),reach=.040,worn=calf,cut="tube",soft=2,under=("boots",),tris=560,half=True,smooth=5,color="#505257"),
"boot_straps":dict(**{"from":"boot_straps"},on=("shaft",),kind="band",color="#54392c"),
"boot_frames":dict(**{"from":"boot_silver"},on=("boot_straps",),kind="frame",relief=True,dens=1.4,color="#b0b3b8"),
# ---- guanti e bracciali
"gloves":dict(**{"from":"gloves"},over=("glove_pads","hand_lace"),fill=.16,cut="gloves",soft=1,under=("bracers",),tris=1300,half=True,smooth=3,color="#2e2b2b",need=lambda c:np.maximum(.9*ramp(X(c),.80,.86),.5*bump(X(c),.735,.04))),
"bracers":dict(**{"from":"bracers"},over=("bracer_rims","bracer_straps","bracer_silver"),reach=.014,cut="arm",on=("gloves",),soft=3,under=("gloves",),tris=460,half=True,smooth=3,color="#4d4643"),
"hand_plate":dict(**{"from":"hand_plate"},on=("gloves",),kind="plate",relief=True,dens=1.8,color="#b0b3b8"),
# ---- cappuccio
"hood":dict(**{"from":"hood"},over=(*FURS("fur_face"),*FURS("fur_hood")),reach=.045,fix=hooded,soft=2,under=("mantle",),tris=700,half=True,smooth=6,margin=.012,color="#505257",need=lambda c:np.maximum(mid(c),.3*ramp(c[:,2],1.78,1.86))),
"hood_lining":dict(**{"from":"hood_lining"},lining=.05,fix=hooded,soft=2,under=("hood","mantle"),tris=230,half=True,smooth=6,margin=.012,color="#3a1f22",need=mid),
"ears":dict(**{"from":"ears"},over=("ears_in",),on=("hood",),soft=0,under=("hood",),tris=150,half=True,smooth=2,color="#505257"),
}
# ---- PELO: ciuffi (pelt.cards) e frange (pelt.rows) di low.json -> carte (fur_cards.py), coi pesi del pezzo da cui nascono; roll = anche il rotolo sotto (bordi che si vedono da dietro); worn = lo stesso ritocco del pezzo
FUR={"fur_mantle":dict(on=("mantle",)),"fur_pelt":dict(on=("pelt",)),"fur_boot":dict(on=("shaft",),worn=calf),"fur_ankle":dict(on=("shaft",)),"fur_cuff":dict(on=("shaft",),worn=calf),"fur_bracer":dict(on=("bracers",)),"fur_hood":dict(on=("hood",)),"fur_face":dict(on=("hood",))}
# ---- PROVA NEI GESTI: nome, chi sta sotto, chi sta sopra, fin dove cerca il capo di sopra a riposo, quanto può sprofondare (m)
TEST=[("cosce fuori dalla giacca",("trousers",),("coat","tunic","tails"),.10,.06),("braghe fuori dagli stivali",("trousers",),("shaft",),.06,.03),("maniche fuori dai bracciali",("sleeves",),("bracers",),.05,.03),("giacca fuori dal mantello",("coat","pauldrons"),("mantle",),.06,.04),
      ("falde fuori dalla pelle",("coat","tails"),("pelt",),.06,.04),("tunica fuori dalla giacca",("tunic",),("coat",),.04,.03),("mantello fuori dal cappuccio",("mantle",),("hood",),.06,.04),("braghe fuori dalle ginocchiere",("trousers",),("knees",),.03,.02)]
