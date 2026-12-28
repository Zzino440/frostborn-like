# Outfit del veggente (non comune, mago): forma e colore da tools/sculpt/seer.py, qui quali pezzi fanno ogni capo, da chi prendono i pesi e la prova nei gesti. Le chiavi dei pezzi
# sono spiegate in outfit_hunter_leather.py; "kind" qui vuol dire solo «rigido: tutto d'un pezzo, col peso della sua cima». Le vesti lunghe del mago partono da `long` e `share`.
import numpy as np
from reduce import ramp
from outfit_wolf import hooded
ID="seer"                                                                   # nome nel viewer: wear_<capo>_<ID>
WORK="art/blender/items/wear/seer"
SCULPT=WORK                                                                 # low.json (le linee del pelo) lo scrive tools/sculpt/build.py, insieme alla mesh
# ---- CAPI
ITEMS={
"coat":dict(slot="chest",name="veste",hides="torso,upperarm,forearm,waist,hips",guide=5000,pieces=("robe","skirt","tunic","shirt","under","bell","cape","belt","cord","cord_ends","buckle","stole","fringe","charms","beads","brooch")),
"trousers":dict(slot="legs",name="braghe",hides="pelvis,thigh,shin",guide=3000,pieces=("trousers",)),
"boots":dict(slot="feet",name="stivali",hides="feet,leg_end",guide=2500,pieces=("boots",)),
"bracers":dict(slot="hands",name="guanti",hides="hands,sleeve_end",guide=2500,pieces=("gloves","wraps")),
"helmet":dict(slot="head",name="cappuccio",hides="hair",guide=2500,pieces=("hood","tassel"),fur=("fur_back","fur_face","fur_inner")),
}
def share(c):
    """quanto un punto sotto la cintura va con la gamba sinistra: davanti la veste è aperta, ogni lembo segue la sua coscia; dietro si passa in mezzo, di più sopra lo spacco"""
    back=ramp(c[:,1],-.05,.03); b=.015+.055*ramp(c[:,2],.86,.96); return ramp(c[:,0],-.004,.004)*(1-back)+ramp(c[:,0]/b,-1,1)*back
def closed(c):
    """tunica e stola: un telo solo fra le gambe. In alto passa presto alla coscia, sennò correndo quella lo buca all'inguine; in basso i due bordi della stola vanno insieme (il segno meno compensa la tunica accanto, che segue la gamba), sennò si attorciglia"""
    x=np.abs(c[:,0]); g=-.1*np.clip(x/.055,0,1)+1.1*ramp(x,.055,.12); k=ramp(c[:,2],.50,.75); return (.5+.5*np.sign(c[:,0])*g)*(1-k)+ramp(c[:,0],-.13,.13)*k
def long(c,W,bones):
    """la veste passa dalla coscia allo stinco un po' alla volta: dietro (sta a 15 cm dalla gamba) da mezza coscia al polpaccio, sennò a ginocchio piegato si accavalla su se stessa e spunta sotto l'orlo; davanti pende, metà coscia e metà stinco"""
    a,b=([bones.index(n+s) for s in ("L","R")] for n in ("B-thigh.","B-shin.")); y=ramp(c[:,1],-.08,.06); hi=.75+.10*y; t=np.clip((hi-c[:,2])/(hi-.40),0,1)*(.50+.45*y); W=W.copy(); m=W[:,a]*t[:,None]; W[:,a]-=m; W[:,b]+=m; return W
def plank(c,W,bones):
    """stola: i bordi vanno con la tunica che hanno accanto, in mezzo (dove la tunica è tagliata) i pesi passano dritti da un bordo all'altro, così resta un nastro piatto e non si strappa"""
    def rim(s): i=np.nonzero(s*c[:,0]>.040)[0]; k=np.exp(-((c[:,None,2]-c[None,i,2])/.012)**2/2)+1e-9; return k@W[i]/k.sum(1,keepdims=True)
    t=np.clip((c[:,0]+.05)/.10,0,1)[:,None]; return rim(-1)*(1-t)+rim(1)*t
def beside(c):
    """spalle e nuca: lì la base del cappuccio resta con la mantellina più in alto che sul petto, o quando la testa si china la stoffa di sotto spunta"""
    return np.maximum(ramp(np.abs(c[:,0]),.108,.125),ramp(c[:,1],-.01,.04))
PIECES={
"trousers":dict(soft=2,color="#5b5148"),
"boots":dict(soft=1,color="#5e4632"),
"gloves":dict(soft=1,color="#584234"),
"wraps":dict(on=("gloves",),soft=2,color="#b8a888"),
"robe":dict(soft=3,color="#4a5a61"),
"skirt":dict(soft=3,skirt=True,fix=long,color="#4a5a61"),
"tunic":dict(soft=3,skirt=True,share=closed,like="skirt",near=(.03,.06),both=.02,color="#b8a888"),       # sotto i lembi va con loro, sennò negli affondi ne esce un angolo
"shirt":dict(soft=2,color="#b8a888"),
"under":dict(soft=2,color="#b8a888"),
"bell":dict(soft=2,color="#4a5a61"),
"cape":dict(soft=3,color="#383a42"),
"belt":dict(on=("robe",),soft=2,color="#5c3e2a"),
"cord":dict(on=("robe","skirt"),soft=2,color="#a07640"),
"cord_ends":dict(on=("skirt",),soft=2,color="#a07640"),
"buckle":dict(on=("belt",),kind="plate",color="#8a6a3a"),
"stole":dict(on=("tunic",),soft=1,fix=plank,color="#d6c8a6"),
"fringe":dict(on=("stole",),soft=1,color="#a07640"),
"charms":dict(on=("skirt",),soft=2,color="#805e3e"),
"beads":dict(on=("robe",),soft=2,color="#465c6c"),
"brooch":dict(on=("cape",),kind="plate",color="#8a6a3a"),
"hood":dict(soft=2,fix=hooded,like="cape",near=(.025,.05),free=lambda c:ramp(c[:,2],1.54+.045*beside(c),1.60+.045*beside(c)),both=.012,color="#4a5a61"),
"tassel":dict(on=("hood",),kind="plate",color="#a07640"),
}
# ---- PELO: le linee di furs() in tools/sculpt/seer.py -> frange e ciuffi (fur_cards.py), coi pesi del cappuccio
FUR={"fur_back":dict(on=("hood",)),"fur_face":dict(on=("hood",),roll=True),"fur_inner":dict(on=("hood",))}
# ---- PROVA NEI GESTI: nome, chi sta sotto, chi sta sopra, fin dove cerca il capo di sopra a riposo, quanto può sprofondare (m)
TEST=[("gambe fuori dalla veste",("trousers","boots"),("skirt",),.16,.06),("gambe fuori dalla tunica",("trousers",),("tunic","stole"),.12,.05),("tunica fuori dalla veste",("tunic",),("skirt",),.08,.04),("braghe fuori dagli stivali",("trousers",),("boots",),.06,.03),
      ("maniche fuori dalle campane",("under",),("bell",),.10,.03),("maniche fuori dalle fasce",("under",),("wraps",),.05,.03),("veste fuori dalla mantellina",("robe","bell"),("cape",),.06,.04),("mantellina fuori dal cappuccio",("cape",),("hood",),.05,.03),("veste fuori dal cinturone",("robe",),("belt",),.03,.03),("corpino fuori dalla gonna",("robe",),("skirt",),.04,.03)]
