# Outfit cacciatore di pelle, sopra la base `hunter`: quali pezzi fanno ogni capo, quanti triangoli, da chi prendono i pesi. Lo leggono gli script outfit_*.py
import numpy as np
from reduce import ramp,bump
ID="hunterleather"                                                          # nome nel viewer: wear_<capo>_<ID>
SCULPT="art/wear_bases/hunter/leather/sculpt"; BODY="art/wear_bases/hunter/sculpt"; WORK="art/blender/items/wear/hunter_leather"
X=lambda c:np.abs(c[:,0])
# ---- CAPI: slot, zone del corpo che nasconde, guida dei triangoli
ITEMS={
"coat":dict(slot="chest",name="corpetto",hides="torso,upperarm,waist",guide=5000,pieces=("sleeves","shirt","vest","tails","elbows","elbow_straps","scales","scale_sleeves","belt","bags","toggles","strap","buckles_coat")),
"trousers":dict(slot="legs",name="braghe",hides="pelvis,thigh,shin",guide=3000,pieces=("trousers","knees","thigh_straps","buckles_legs")),
"boots":dict(slot="feet",name="stivali",hides="feet,leg_end",guide=2500,pieces=("boots","toes","boot_scales","boot_straps","buckles_boots")),
"bracers":dict(slot="hands",name="bracciali",hides="hands,sleeve_end",guide=2500,pieces=("gloves","bracers")),
"helmet":dict(slot="head",name="cappuccio",hides="hair",guide=2500,pieces=("hood","laces","hood_iron","brooch")),
}
side=lambda c:np.sin(np.arctan2(c[:,0],-(c[:,1]+.043)))**2                    # 0 davanti e dietro, 1 sui fianchi
# ---- PEZZI. Grandi: from = scultura, under = pezzi che lo coprono, tris, half = metà specchiata, need = dove servono più triangoli, clip = cosa togliere, flat = dove i rilievi
#      bassi restano alla normal map, keep = parti coperte da tenere lo stesso, perché muovendosi si scoprono (sotto le ascelle), cut = come si apre per la texture (outfit_uv.py; senza: è già un foglio), dens = quanta texture prende rispetto agli altri.
#      Piccoli: kind = che cosa rifare da low.json; stack = se sono tanti e uguali, quanti dipingerne.
#      Pesi: soft = quanto lisciarli; dalla pelle del corpo, o dai pezzi in `on` su cui sta appoggiato (i piccoli si muovono tutti d'un pezzo); skirt = sotto la vita segue le cosce
def share(c):
    """quanto un punto sotto la cintura va con la gamba sinistra: davanti si passa dove finisce la falda di sopra (x -26 mm), dietro in mezzo"""
    back=ramp(c[:,1],-.04,.04); return ramp(c[:,0],-.045,-.015)*(1-back)+ramp(c[:,0],-.07,.07)*back
def hooded(c,W,bones):
    """cappuccio: sopra il collo sta con la testa, la mantellina resta sulle spalle"""
    t=ramp(c[:,2],1.535,1.615)[:,None]; H=np.zeros_like(W); H[:,bones.index("B-head")]=1; return W*(1-t)+H*t
Z=lambda q:q["at"][2] if "at" in q else 0
PIECES={
"sleeves":dict(**{"from":"sleeves"},cut="sleeves",soft=2,under=("shirt","vest"),tris=1100,half=True,smooth=6,margin=.012,color="#6f665a",need=lambda c:np.maximum(.9*bump(X(c),.468,.06),.3*ramp(X(c),.68,.71))),
"shirt":dict(**{"from":"shirt"},cut="sleeves",dens=.6,soft=3,skirt=True,under=("vest","belt"),tris=540,half=True,smooth=12,margin=.010,color="#6f665a",keep=lambda c:(X(c)>.13)&(c[:,2]>1.235)&(c[:,2]<1.40),
    ends=lambda c:c-(c-(0,-.043,0))*(1,1,0)*(.07*ramp(-c[:,2],-1.30,-1.26)*ramp(c[:,2],1.15,1.20))[:,None],   # sotto le ascelle rientra di un centimetro: non buca il corpetto
   clip=lambda c:((c[:,2]<.958-.062*side(c))|((c[:,2]<1.04)&(X(c)<.09)))&(X(c)<.3),need=lambda c:.8*bump(X(c),.21,.05)*ramp(c[:,2],1.25,1.32)),
"vest":dict(**{"from":"vest"},cut="vest",soft=3,under=("belt","shirt"),tris=2200,smooth=6,flat=lambda c:ramp(-c[:,2],-1.40,-1.36)*(1-ramp(X(c),.165,.185)),color="#76594a",need=lambda c:np.maximum.reduce([.9*bump(X(c),.20,.07)*ramp(c[:,2],1.25,1.35),.6*ramp(c[:,2],1.50,1.56)])),
"tails":dict(**{"from":"tails"},soft=3,skirt=True,under=("belt","vest","shirt"),tris=320,smooth=6,color="#76594a"),
"elbows":dict(**{"from":"elbows"},on=("sleeves",),soft=0,under=("sleeves",),tris=200,half=True,smooth=3,color="#76594a",only=lambda a,b:(b-a)[0]>.05),
"bags":dict(**{"from":"bags"},on=("belt",),kind="pouch",color="#7a5f4e"),
"toggles":dict(**{"from":"bags"},on=("belt",),kind="cord",color="#5a4539"),
"trousers":dict(**{"from":"trousers"},cut="trousers",soft=2,under=(),tris=2000,half=True,smooth=8,color="#6b574c",need=lambda c:np.maximum(.9*bump(c[:,2],.50,.07),.5*bump(c[:,2],.93,.06))*(1-.8*ramp(-c[:,2],-.44,-.40)),
    ends=lambda c:c-np.outer(.007*(1-ramp(c[:,2],.093,.16)),(0,0,1))),       # il fondo arriva alla caviglia, come nella base
"knees":dict(**{"from":"knees"},on=("trousers",),soft=0,under=("trousers",),tris=260,half=True,smooth=3,color="#76594a"),
"boots":dict(**{"from":"boots"},cut="boots",soft=1,under=(),tris=1620,half=True,smooth=6,color="#6a5243",clip=lambda c:(c[:,1]<-.142)&(c[:,2]>.006),need=lambda c:np.maximum(.7*bump(c[:,2],.10,.05),.5*ramp(-c[:,2],-.06,-.02))),   # sotto il puntale lo stivale non serve
"toes":dict(**{"from":"boot_iron"},soft=3,under=("boots",),tris=200,half=True,smooth=3,color="#8a8d92",only=lambda a,b:b[2]<.1),
"gloves":dict(**{"from":"gloves"},cut="gloves",soft=1,under=("bracers",),tris=1740,half=True,smooth=4,color="#59483f",need=lambda c:np.maximum(.9*ramp(X(c),.80,.86),.5*bump(X(c),.735,.04)),
    ends=lambda c:c+np.outer(.007*(1-ramp(X(c),.569,.64))*np.sign(c[:,0]),(1,0,0))),
"bracers":dict(**{"from":"bracers"},cut="sleeves",on=("gloves",),soft=3,under=("gloves",),tris=520,half=True,smooth=4,color="#6f5546"),
"hood":dict(**{"from":"hood"},cut="hood",soft=2,fix=hooded,under=("vest",),tris=1200,smooth=6,margin=.012,color="#7b6150"),
"elbow_straps":dict(**{"from":"elbows"},on=("sleeves",),kind="band",color="#76594a"),
"thigh_straps":dict(**{"from":"thigh_straps"},on=("trousers",),kind="band",color="#5a4539"),
"boot_straps":dict(**{"from":"boot_straps"},on=("boots",),kind="band",color="#5a4539"),
"belt":dict(**{"from":"belt"},on=("vest",),kind="band",color="#5a4539"),
"strap":dict(**{"from":"strap"},on=("vest",),kind="band",color="#5a4539"),
"scales":dict(**{"from":"scales"},under=("tails","vest"),on=("shirt",),skirt=True,kind="plate",stack=10,color="#8a8d92"),
"scale_sleeves":dict(**{"from":"scale_sleeves"},on=("shirt",),kind="plate",stack=8,color="#8a8d92"),
"boot_scales":dict(**{"from":"boot_iron"},on=("boots",),kind="plate",stack=8,color="#8a8d92"),
"hood_iron":dict(**{"from":"hood_iron"},on=("hood",),kind="plate",color="#8a8d92"),
"laces":dict(**{"from":"laces"},on=("hood",),kind="cord",stack=5,color="#a49a8c"),
"brooch":dict(**{"from":"brooch"},on=("hood",),kind="cord",color="#8b8e91"),
"buckles_coat":dict(**{"from":"buckles"},on=("belt","strap"),kind="frame",color="#8b8e91",where=lambda q:Z(q)>1000),
"buckles_legs":dict(**{"from":"buckles"},on=("thigh_straps",),kind="frame",color="#8b8e91",where=lambda q:500<Z(q)<1000),
"buckles_boots":dict(**{"from":"buckles"},on=("boot_straps",),kind="frame",color="#8b8e91",where=lambda q:Z(q)<500),
}
# ---- PROVA NEI GESTI: nome, chi sta sotto, chi sta sopra, fin dove cerca il capo di sopra a riposo, quanto può sprofondare (m)
TEST=[("cosce fuori dalla gonna",("trousers",),("tails","scales"),.10,.06),("braghe fuori dagli stivali",("trousers",),("boots",),.06,.03),("maniche fuori dai bracciali",("sleeves","gloves"),("bracers",),.05,.03),
      ("camicia fuori dal corpetto",("shirt",),("vest",),.03,.03),("scaglie fuori dalle falde",("scales",),("tails","vest"),.03,.03),("maniche fuori dalle scaglie",("sleeves",),("scale_sleeves","shirt"),.05,.03),("corpetto fuori da cintura e tracolla",("vest",),("belt","strap"),.03,.03),("corpetto fuori dal cappuccio",("vest","strap"),("hood",),.05,.03)]
