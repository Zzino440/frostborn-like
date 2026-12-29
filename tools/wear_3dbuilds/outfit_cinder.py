# Outfit della brace viva (epico, mago): forma e colore da tools/sculpt/cinder.py, qui quali pezzi fanno ogni capo, da chi prendono i pesi e la prova nei gesti. Le chiavi dei pezzi sono spiegate
# in outfit_hunter_leather.py; "kind" qui vuol dire solo «rigido: tutto d'un pezzo, col peso della sua cima» (le scaglie delle spalle: ognuna per conto suo). Come pende la veste viene da outfit_seer.py.
from reduce import ramp
from outfit_wolf import hooded
from outfit_seer import share,closed,long,plank,beside
ID="cinder"                                                                 # nome nel viewer: wear_<capo>_<ID>
WORK="art/blender/items/wear/cinder"
SCULPT=WORK                                                                 # low.json (le linee del pelo) lo scrive tools/sculpt/build.py, insieme alla mesh
# ---- CAPI
ITEMS={
"coat":dict(slot="chest",name="veste",hides="torso,upperarm,forearm,waist,hips",guide=5000,pieces=("robe","skirt","hide","tunic","shirt","under","bell","mantle","shards","belt","buckle","clips","stole","fringe","charms","clasps","chain","core")),
"trousers":dict(slot="legs",name="braghe",hides="pelvis,thigh,shin",guide=3000,pieces=("trousers",)),
"boots":dict(slot="feet",name="stivali",hides="feet,leg_end",guide=2500,pieces=("boots",)),
"bracers":dict(slot="hands",name="guanti",hides="hands,sleeve_end",guide=2500,pieces=("gloves","vambrace")),
"helmet":dict(slot="head",name="cappuccio",hides="hair",guide=2500,pieces=("hood","crown","jewel"),fur=("fur_back","fur_face","fur_inner")),
}
PIECES={
"trousers":dict(soft=2,color="#463c37"),
"boots":dict(soft=1,color="#48382f"),
"gloves":dict(soft=1,color="#42352e"),
"vambrace":dict(on=("gloves",),soft=2,color="#504945"),
"robe":dict(soft=3,color="#423a36"),
"skirt":dict(soft=3,skirt=True,fix=long,color="#423a36"),
"hide":dict(soft=3,skirt=True,fix=long,color="#38302d"),
"tunic":dict(soft=3,skirt=True,share=closed,like="skirt",near=(.03,.06),both=.02,color="#78281c"),
"shirt":dict(soft=2,color="#4a1912"),
"under":dict(soft=2,color="#78281c"),
"bell":dict(soft=2,color="#423a36"),
"mantle":dict(soft=3,color="#78281c"),
"shards":dict(on=("mantle",),kind="plate",color="#2e2a28"),
"belt":dict(on=("robe",),soft=2,color="#42322a"),
"buckle":dict(on=("belt",),kind="plate",color="#92683a"),
"clips":dict(on=("robe",),soft=1,color="#92683a"),
"stole":dict(on=("tunic",),soft=1,fix=plank,color="#362e2b"),
"fringe":dict(on=("stole",),soft=1,color="#bc8642"),
"charms":dict(on=("skirt","hide"),soft=2,color="#92683a"),
"clasps":dict(on=("mantle",),kind="plate",color="#92683a"),
"chain":dict(on=("robe",),soft=2,color="#92683a"),
"core":dict(on=("robe",),kind="plate",color="#92683a"),
"hood":dict(soft=2,fix=hooded,like="mantle",near=(.025,.05),free=lambda c:ramp(c[:,2],1.54+.045*beside(c),1.60+.045*beside(c)),both=.012,color="#423a36"),
"crown":dict(on=("hood",),kind="plate",color="#4a4441"),
"jewel":dict(on=("hood",),kind="plate",color="#92683a"),
}
# ---- PELO: le linee di furs() in tools/sculpt/cinder.py, coi pesi del cappuccio
FUR={"fur_back":dict(on=("hood",)),"fur_face":dict(on=("hood",),roll=True),"fur_inner":dict(on=("hood",))}
# ---- PROVA NEI GESTI: nome, chi sta sotto, chi sta sopra, fin dove cerca il capo di sopra a riposo, quanto può sprofondare (m)
TEST=[("gambe fuori dalla veste",("trousers","boots"),("skirt","hide"),.16,.06),("gambe fuori dalla tunica",("trousers",),("tunic","stole"),.12,.05),("tunica fuori dalla veste",("tunic",),("skirt",),.08,.04),("veste fuori dalla pelle",("skirt",),("hide",),.04,.03),("braghe fuori dagli stivali",("trousers",),("boots",),.06,.03),
      ("maniche fuori dalle campane",("under",),("bell",),.10,.03),("maniche fuori dai bracciali",("under",),("vambrace",),.05,.03),("veste fuori dal mantello",("robe","bell"),("mantle",),.06,.04),("mantello fuori dal cappuccio",("mantle",),("hood",),.05,.03),("veste fuori dal cinturone",("robe",),("belt",),.03,.03),("corpino fuori dalla gonna",("robe",),("skirt",),.04,.03)]
