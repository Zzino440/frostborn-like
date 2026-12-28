# Outfit sopra una base, 3) pesi: i pezzi grandi dalla pelle del corpo, come nella base (weights.py); quelli appoggiati sopra dalla superficie che hanno sotto;
# scaglie, cinghie, fibbie e borse tutte d'un pezzo; le frange di pelo (FUR) dal bordo da cui nascono. blender --background --factory-startup --python outfit_weights.py -- <outfit>
import sys,os,json,importlib; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from weights import *
import fur_cards as Fc
O=importlib.import_module("outfit_"+sys.argv[sys.argv.index("--")+1]); OUT=os.path.abspath(O.WORK)
names=lambda v:(v,) if isinstance(v,str) else v                                # like: un pezzo solo o più d'uno
def under(done,names):
    """superfici su cui sta appoggiato un pezzo, coi loro pesi"""
    k=np.cumsum([0]+[len(done[n][0]) for n in names]); co=np.concatenate([done[n][0] for n in names]); f=np.concatenate([done[n][1]+k[i] for i,n in enumerate(names)]); W=np.concatenate([done[n][2] for n in names])
    return co,f,W,BVHTree.FromPolygons(co.tolist(),f.tolist())
def above(e,s,hs=(-.001,.011,.017)):
    """i ciuffi (voce "cards") sono stesi sulla scultura: qui salgono sopra il guscio ridotto, che a tratti sta più in fuori e li coprirebbe; hs = quanto almeno, alla radice, a metà e in punta (meno dove la superficie è tonda, come in pelt.cards: in cima alla testa le punte alte da dietro mostrerebbero la pancia)"""
    for c in e["cards"]:
        P=[Vector(p)*.001 for p in c[0]]; k=1-.8*min(1,max(0,(P[2]-P[0]).normalized().dot(Vector(c[1][2])-Vector(c[1][0]))))
        for i,(p,h) in enumerate(zip(P,hs)):
            h=h*k if h>0 else h; q,n,_,_=s[3].find_nearest(p); v=p-q; d=v.dot(n)
            if d<h and (v-n*d).length<.004: c[0][i]=list((p+n*(h-d))*1000)
def weigh(n,q,o,sk,bones,done):
    co,f=arrays(o.data); e,_=edges_of(f); nn=vnormals(co,f)
    if "kind" in q:                                                         # ogni elemento prende un peso solo: scaglie dal loro centro, il resto dal punto d'attacco
        u=np.empty(len(co),np.int32); o.data.attributes["unit"].data.foreach_get("value",u); P=np.empty(len(co)*3,np.float32); o.data.attributes["anchor"].data.foreach_get("vector",P); P=P.reshape(-1,3).astype(float)
        P=np.array([(co if q["kind"]=="plate" else P)[u==i].mean(0) for i in range(u.max()+1)]); W=np.zeros((len(P),len(bones)))
        if "on" in q: s=under(done,q["on"]); W=np.array([on(*s,p) for p in P])
        if q.get("skirt"): W=skirt(P,W,np.zeros((0,2),int),bones,done["trousers"],O.share)
        W=W[u]; H=np.zeros_like(W)
        for a in o.data.attributes:                                         # pesi già decisi dal generatore (w in low.json)
            if a.name.startswith("w:"): x=np.empty(len(co),np.float32); a.data.foreach_get("value",x); H[:,bones.index(a.name[2:])]=x
        W=np.where(H.sum(1,keepdims=True)>0,H,W)
    elif "on" in q:
        s=under(done,q["on"]); W=smooth(np.array([on(*s,p) for p in co]),e,q["soft"])
        if "fix" in q: W=q["fix"](co,W,bones)
    else:
        W,_=lining(co,f,nn,sk.take(co,nn),sk); W=smooth(W,e,q["soft"])
        if q.get("skirt"): W=skirt(co,W,e,bones,done["trousers"],q.get("share",O.share))
        if "fix" in q: W=q["fix"](co,W,bones)
        W,_=lining(co,f,nn,W,sk)
    if "like" in q:                                                         # dove passa sotto un pezzo largo ne prende i pesi: così piegandosi non lo buca
        s=under(done,names(q["like"])); a,b=q.get("near",(.03,.055)); t=np.array([ramp(-s[3].find_nearest(Vector(p))[3],-b,-a) for p in co]); t=t*(1-q["free"](co)) if "free" in q else t; W=W*(1-t[:,None])+np.array([on(*s,p) for p in co])*t[:,None]; W=smooth(W,e,1)
        if "ease" in q:                                                     # ease=(giri, dove(co)): oltre il bordo di quel pezzo i pesi cambiano in pochi cm e il capo si stira; qui si distendono
            for _ in range(q["ease"][0]): W=W+(smooth(W,e,1)-W)*q["ease"][1](co)[:,None]
    if "both" in q:                                                         # both=metri: stoffa a due facce scolpite (cappuccio): dentro e fuori, nello stesso punto, prendono gli stessi pesi; sennò piegandosi la faccia di dentro buca quella di fuori
        W=np.concatenate([(lambda k:k@W/k.sum(1,keepdims=True))(np.exp(-((co[i:i+256,None]-co[None])**2).sum(2)/(2*q["both"]**2))) for i in range(0,len(co),256)])
    if "worn" in q: co=q["worn"](co,nn); o.data.vertices.foreach_set("co",co.astype(np.float32).ravel()); o.data.update()      # ritocco di forma addosso: la texture resta quella cotta prima
    return co,f,W/W.sum(1,keepdims=True)
if __name__=="__main__":
    arm=load(os.path.join(OUT,"low.blend"),O.PIECES); body=bpy.data.objects["char_body_base_male_v10_game"]; bones=[b.name for b in arm.data.bones]; sk=Skin(body,bones); done={}; todo=["trousers"]+[n for n in O.PIECES if n!="trousers"]
    while todo:                                                             # prima chi sta sotto
        n=next(n for n in todo if all(x in done for x in (*O.PIECES[n].get("on",()),*names(O.PIECES[n].get("like",()))))); todo.remove(n); o=bpy.data.objects[n+"_low"]; done[n]=weigh(n,O.PIECES[n],o,sk,bones,done); give(o,done[n][2],bones)
        o.modifiers.clear(); o.modifiers.new("Armature","ARMATURE").object=arm; w=done[n][2]; print("WEIGHTS %s: %d vertici, ossa %s"%(n,len(w),", ".join("%s %.0f%%"%(bones[i][2:],100*w[:,i].mean()) for i in np.argsort(-w.mean(0))[:5] if w[:,i].mean()>.01)))
    for n,q in getattr(O,"FUR",{}).items():
        E=[e for e in json.load(open(os.path.join(os.path.abspath(O.SCULPT),"low.json"))) if e["kind"]=="fur" and e["piece"]==n]; s=under(done,q["on"])
        for e in E:
            if "cards" in e: above(e,s)
        m=Fc.fur_mesh(E[0],q.get("roll",False),seed=len(n)*7+3)
        for e in E[1:]: x=Fc.fur_mesh(e,q.get("roll",False),seed=len(n)*7+3); x["f"]=x["f"]+len(m["v"]); m={k:np.concatenate([m[k],x[k]]) for k in m}
        if "worn" in q: m["v"]=q["worn"](m["v"],m["n"])
        o=Fc.fur_object(n+"_low",m,None); u,i=np.unique(m["a"].round(5),axis=0,return_inverse=True); W=np.array([on(*s,p) for p in u])[i.ravel()]; give(o,W,bones); o.modifiers.new("Armature","ARMATURE").object=arm; o.color=(.36,.30,.25,1); print("WEIGHTS %s: %d triangoli di pelo"%(n,2*len(m["f"])))
    body.hide_render=False; body.hide_set(False); body.color=COL["body"]; bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT,"work.blend"),copy=True)
