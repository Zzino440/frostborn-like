# Outfit del cervo (raro, mago): forma e colore da tools/sculpt/stag.py, qui quali pezzi fanno ogni capo, da chi prendono i pesi e la prova nei gesti. Le chiavi dei pezzi sono spiegate
# in outfit_hunter_leather.py; "kind" qui vuol dire solo «rigido: tutto d'un pezzo, col peso della sua cima». Come pende la veste (share, closed, long, plank) viene da outfit_seer.py.
from reduce import ramp
from outfit_wolf import hooded
from outfit_seer import share,closed,long,plank,beside
ID="stag"                                                                   # nome nel viewer: wear_<capo>_<ID>
WORK="art/blender/items/wear/stag"
SCULPT=WORK                                                                 # low.json (le linee e i ciuffi del pelo) lo scrive tools/sculpt/build.py, insieme alla mesh
# ---- CAPI
ITEMS={
"coat":dict(slot="chest",name="veste",hides="torso,upperarm,forearm,waist,hips",guide=5000,pieces=("robe","skirt","hide","tunic","shirt","under","bell","mantle","belt","buckle","toggles","stole","fringe","charms","clasps","chain"),fur=("fur_mantle",)),
"trousers":dict(slot="legs",name="braghe",hides="pelvis,thigh,shin",guide=3000,pieces=("trousers",)),
"boots":dict(slot="feet",name="stivali",hides="feet,leg_end",guide=2500,pieces=("boots",),fur=("fur_boot",)),
"bracers":dict(slot="hands",name="guanti",hides="hands,sleeve_end",guide=2500,pieces=("gloves","vambrace"),fur=("fur_arm",)),
"helmet":dict(slot="head",name="cappuccio",hides="hair",guide=2500,pieces=("hood","crown","jewel","antlers"),fur=("fur_back","fur_face","fur_inner")),
}
PIECES={
"trousers":dict(soft=2,color="#54463a"),
"boots":dict(soft=1,color="#5e4632"),
"gloves":dict(soft=1,color="#584234"),
"vambrace":dict(on=("gloves",),soft=2,color="#704a2e"),
"robe":dict(soft=3,color="#58562f"),
"skirt":dict(soft=3,skirt=True,fix=long,color="#58562f"),
"hide":dict(soft=3,skirt=True,fix=long,color="#8e5c36"),
"tunic":dict(soft=3,skirt=True,share=closed,like="skirt",near=(.03,.06),both=.02,color="#5e4430"),
"shirt":dict(soft=2,color="#a8926c"),
"under":dict(soft=2,color="#a8926c"),
"bell":dict(soft=2,color="#58562f"),
"mantle":dict(soft=3,color="#4a3626"),
"belt":dict(on=("robe",),soft=2,color="#54372a"),
"buckle":dict(on=("belt",),kind="plate",color="#92683a"),
"toggles":dict(on=("robe",),soft=1,color="#d6c4a0"),
"stole":dict(on=("tunic",),soft=1,fix=plank,color="#ac7834"),
"fringe":dict(on=("stole",),soft=1,color="#bc965c"),
"charms":dict(on=("skirt","hide"),soft=2,color="#805e3e"),
"clasps":dict(on=("mantle",),kind="plate",color="#92683a"),
"chain":dict(on=("robe",),soft=2,color="#a85416"),
"hood":dict(soft=2,fix=hooded,like="mantle",near=(.025,.05),free=lambda c:ramp(c[:,2],1.54+.045*beside(c),1.60+.045*beside(c)),both=.012,color="#58562f"),
"crown":dict(on=("hood",),soft=1,color="#5c3c28"),
"jewel":dict(on=("hood",),kind="plate",color="#92683a"),
"antlers":dict(on=("hood",),kind="plate",color="#8a6a48"),
}
# ---- PELO: ciuffi e linee di furs() in tools/sculpt/stag.py, coi pesi del pezzo da cui nascono
FUR={"fur_mantle":dict(on=("mantle",)),"fur_boot":dict(on=("boots",)),"fur_arm":dict(on=("gloves",)),"fur_back":dict(on=("hood",)),"fur_face":dict(on=("hood",),roll=True),"fur_inner":dict(on=("hood",))}
# ---- PROVA NEI GESTI: nome, chi sta sotto, chi sta sopra, fin dove cerca il capo di sopra a riposo, quanto può sprofondare (m)
TEST=[("gambe fuori dalla veste",("trousers","boots"),("skirt","hide"),.16,.06),("gambe fuori dalla tunica",("trousers",),("tunic","stole"),.12,.05),("tunica fuori dalla veste",("tunic",),("skirt",),.08,.04),("veste fuori dalla pelle",("skirt",),("hide",),.04,.03),("braghe fuori dagli stivali",("trousers",),("boots",),.06,.03),
      ("maniche fuori dalle campane",("under",),("bell",),.10,.03),("maniche fuori dai bracciali",("under",),("vambrace",),.05,.03),("veste fuori dal mantello",("robe","bell"),("mantle",),.06,.04),("mantello fuori dal cappuccio",("mantle",),("hood",),.05,.03),("veste fuori dal cinturone",("robe",),("belt",),.03,.03),("corpino fuori dalla gonna",("robe",),("skirt",),.04,.03)]
