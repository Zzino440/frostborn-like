# Outfit comune del cacciatore (in gioco `hunter`), sulle sezioni della base `hunter`: quali pezzi fanno ogni capo, quanti triangoli, da chi prendono i pesi. Lo leggono gli script outfit_*.py;
# le chiavi dei pezzi sono spiegate in outfit_hunter_leather.py e outfit_explorer.py. Toppe, sprone, cuciture e lacci sottili stanno nella texture (over); corda, alamari e pelo sono geometria
import numpy as np
from reduce import ramp,bump
from outfit_explorer import slim
ID="trapper"                                                                # nome nel viewer: wear_<capo>_<ID>
SCULPT="art/wear_bases/hunter/trapper/sculpt"; BODY="art/wear_bases/hunter/sculpt"; WORK="art/blender/items/wear/trapper"
MAT="wear_trapper"                                                          # nome dei materiali: la gente (folk_model.gd) tinge solo quelli che cominciano per "wear"
LINING=1.1                                                                  # niente fodera oltre il bordo: nel gioco si vede il rovescio del davanti
TIGHT=True                                                                  # margine in metri: la fodera del gilè è tagliata sulla pelle, coi triangoli lunghi, e contata in giri unirebbe collo e giromanica
X=lambda c:np.abs(c[:,0])
mid=lambda c:1.*(X(c)<.002)                                                  # la linea di mezzo resta dritta
# ---- CAPI
ITEMS={
"coat":dict(slot="chest",name="casacca",hides="torso,upperarm,forearm,waist,hips",guide=5000,pieces=("jerkin","sleeves","tunic","sash","rope","rope_ends","bag","bag_toggle","toggles","loops"),fur=("fur_neck","fur_arms","fur_edge")),
"trousers":dict(slot="legs",name="braghe",hides="pelvis,thigh,shin",guide=3000,pieces=("trousers",)),
"boots":dict(slot="feet",name="stivali",hides="feet,leg_end",guide=2500,pieces=("boots","cuffs","boot_ropes"),fur=("fur_cuff",)),
"gloves":dict(slot="hands",name="guanti",hides="hands,sleeve_end",guide=2500,pieces=("gloves","gauntlets")),
"cap":dict(slot="head",name="berretto",hides="hair",guide=2500,pieces=("cap",),fur=("fur_cap",)),
}
wrist=lambda c,nn:c+np.c_[np.sign(c[:,0])*.021*ramp(X(c),.63,.712),c[:,1:]*0]      # manica, polsino e braghe arrivano alle linee delle giunture (wear_rules.py); la texture resta quella cotta prima
cuff=lambda c,nn:c+np.c_[np.sign(c[:,0])*.003*ramp(-X(c),-.62,-.58),c[:,1:]*0]
shin=lambda c,nn:slim(c,nn)-np.c_[c[:,:2]*0,.022*ramp(-c[:,2],-.17,-.095)]
def share(c):
    """quanto un punto sotto la cintura va con la gamba sinistra: gilè e tunica sono chiusi davanti e dietro, si passa piano in mezzo"""
    return ramp(c[:,0]/(.05+.03*ramp(c[:,2],.80,.98)),-1,1)
def head(c,W,bones):
    """berretto: tutto con la testa"""
    H=np.zeros_like(W); H[:,bones.index("B-head")]=1; return H
low=lambda q:min(p[2] for p in q["pts"])
PIECES={
# like: l'attacco della manica si muove col gilè, sennò col braccio in avanti il giro manica resta aperto sul buio
"sleeves":dict(**{"from":"sleeves"},like="jerkin",near=(.006,.045),worn=wrist,cut="arm",soft=2,under=("jerkin",),keep=lambda c:X(c)<.27,tris=880,half=True,smooth=5,margin=.02,color="#a39478",need=lambda c:np.maximum(.9*bump(X(c),.468,.06),.3*ramp(X(c),.68,.71))),
# il gilè resta intero anche sotto la fascia: bucato lì il foglio non si apre e la corda, appoggiata al vuoto, va a zigzag
"jerkin":dict(**{"from":"jerkin"},over=("yoke","patches","stitches"),reach=.013,cut="vest",soft=3,skirt=True,under=("sash",),keep=lambda c:(c[:,2]>1.04)&(c[:,2]<1.20)&((c[:,0]/.19)**2+((c[:,1]+.055)/.138)**2>.80),one=True,tris=2000,smooth=7,margin=.012,color="#7d5b3c",need=lambda c:np.maximum.reduce([.6*bump(X(c),.20,.05)*ramp(c[:,2],1.22,1.30),.5*bump(c[:,2],1.05,.05),.3*ramp(-c[:,2],-.86,-.81)])),
"tunic":dict(**{"from":"tunic"},over=("hem_band","emb_hem"),reach=.012,soft=3,skirt=True,like="jerkin",under=("jerkin","sash"),tris=420,half=True,smooth=6,margin=.03,color="#a39478",need=mid),
"sash":dict(**{"from":"sash"},on=("jerkin",),kind="band",relief=True,color="#59402e"),
"rope":dict(**{"from":"rope"},on=("sash",),kind="cord",relief=True,where=lambda q:low(q)>1060,color="#a08455"),
"rope_ends":dict(**{"from":"rope"},on=("jerkin",),kind="cord",relief=True,where=lambda q:low(q)<=1060,color="#a08455"),
"bag":dict(**{"from":"bag"},on=("sash",),kind="pouch",color="#73523a"),
"bag_toggle":dict(**{"from":"toggles"},on=("bag",),kind="cord",relief=True,dens=1.6,where=lambda q:low(q)<1150,color="#cdbd9b"),
"toggles":dict(**{"from":"toggles"},on=("jerkin",),kind="cord",relief=True,dens=1.8,where=lambda q:low(q)>1150,color="#cdbd9b"),
"loops":dict(**{"from":"loops"},on=("jerkin",),kind="cord",relief=True,color="#a08455"),
"trousers":dict(**{"from":"trousers"},over=("knees","knee_stitches","waist"),reach=.013,fill=.25,worn=shin,cut="leg",soft=2,under=(),tris=2300,half=True,smooth=5,color="#66674f",need=lambda c:np.maximum.reduce([mid(c),.5*bump(c[:,2],.50,.05),.4*bump(c[:,2],.93,.06)])),
"boots":dict(**{"from":("boots","shaft","soles")},over=("boot_ropes",),reach=.013,voxel=.0028,cut="boots",soft=1,under=("cuffs",),tris=1160,half=True,smooth=4,color="#59402e",need=lambda c:np.maximum(.7*bump(c[:,2],.10,.05),.6*ramp(-c[:,2],-.05,-.015))),
"cuffs":dict(**{"from":"cuffs"},on=("boots",),cut="tube",soft=2,under=("boots",),tris=200,half=True,smooth=4,color="#6b5f54"),
"boot_ropes":dict(**{"from":"boot_ropes"},on=("boots",),kind="cord",relief=True,color="#a08455"),
"gloves":dict(**{"from":"gloves"},fill=.16,cut="gloves",soft=1,under=("gauntlets",),tris=1340,half=True,smooth=3,color="#73523a",need=lambda c:np.maximum(.9*ramp(X(c),.80,.86),.5*bump(X(c),.735,.04))),
"gauntlets":dict(**{"from":"gauntlets"},over=("glove_lace",),reach=.013,worn=cuff,cut="arm",on=("gloves",),soft=3,under=("gloves",),tris=440,half=True,smooth=4,color="#7d5b3c"),
"cap":dict(**{"from":"cap"},over=("cap_stitches",),reach=.010,soft=0,fix=head,under=(),tris=860,half=True,smooth=5,margin=.012,color="#7d705a",need=mid),
}
# ---- PELO: bordo di low.json -> frange (fur_cards.py), coi pesi del pezzo da cui nascono
FUR={"fur_neck":dict(on=("jerkin",)),"fur_arms":dict(on=("jerkin",)),"fur_edge":dict(on=("jerkin",)),"fur_cuff":dict(on=("cuffs",)),"fur_cap":dict(on=("cap",))}
# ---- PROVA NEI GESTI: nome, chi sta sotto, chi sta sopra, fin dove cerca il capo di sopra a riposo, quanto può sprofondare (m)
TEST=[("cosce fuori dalla tunica",("trousers",),("tunic","jerkin"),.10,.06),("braghe fuori dagli stivali",("trousers",),("boots","cuffs"),.06,.03),("maniche fuori dai polsini",("sleeves",),("gauntlets",),.05,.03),
      ("tunica fuori dal gilè",("tunic",),("jerkin",),.03,.03),("gilè fuori dalla fascia",("jerkin",),("sash",),.03,.03)]
