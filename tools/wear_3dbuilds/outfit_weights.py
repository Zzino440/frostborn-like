# Outfit sopra una base, 3) pesi: i pezzi grandi dalla pelle del corpo, come nella base (weights.py); quelli appoggiati sopra dalla superficie che hanno sotto;
# scaglie, cinghie, fibbie e borse tutte d'un pezzo. blender --background --factory-startup --python outfit_weights.py -- <outfit>
import sys,os,importlib; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from weights import *
O=importlib.import_module("outfit_"+sys.argv[sys.argv.index("--")+1]); OUT=os.path.abspath(O.WORK)
def under(done,names):
    """superfici su cui sta appoggiato un pezzo, coi loro pesi"""
    k=np.cumsum([0]+[len(done[n][0]) for n in names]); co=np.concatenate([done[n][0] for n in names]); f=np.concatenate([done[n][1]+k[i] for i,n in enumerate(names)]); W=np.concatenate([done[n][2] for n in names])
    return co,f,W,BVHTree.FromPolygons(co.tolist(),f.tolist())
def weigh(n,q,o,sk,bones,done):
    co,f=arrays(o.data); e,_=edges_of(f); nn=vnormals(co,f)
    if "kind" in q:                                                         # ogni elemento prende un peso solo: scaglie dal loro centro, il resto dal punto d'attacco
        u=np.empty(len(co),np.int32); o.data.attributes["unit"].data.foreach_get("value",u); P=np.empty(len(co)*3,np.float32); o.data.attributes["anchor"].data.foreach_get("vector",P); P=P.reshape(-1,3).astype(float)
        P=np.array([(co if q["kind"]=="plate" else P)[u==i].mean(0) for i in range(u.max()+1)]); s=under(done,q["on"]); W=np.array([on(*s,p) for p in P])
        if q.get("skirt"): W=skirt(P,W,np.zeros((0,2),int),bones,done["trousers"],O.share)
        W=W[u]
    elif "on" in q: s=under(done,q["on"]); W=smooth(np.array([on(*s,p) for p in co]),e,q["soft"])
    else:
        W,_=lining(co,f,nn,sk.take(co,nn),sk); W=smooth(W,e,q["soft"])
        if q.get("skirt"): W=skirt(co,W,e,bones,done["trousers"],O.share)
        if "fix" in q: W=q["fix"](co,W,bones)
        W,_=lining(co,f,nn,W,sk)
    return co,f,W/W.sum(1,keepdims=True)
if __name__=="__main__":
    arm=load(os.path.join(OUT,"low.blend"),O.PIECES); body=bpy.data.objects["char_body_base_male_v10_game"]; bones=[b.name for b in arm.data.bones]; sk=Skin(body,bones); done={}; todo=["trousers"]+[n for n in O.PIECES if n!="trousers"]
    while todo:                                                             # prima chi sta sotto
        n=next(n for n in todo if all(x in done for x in O.PIECES[n].get("on",()))); todo.remove(n); o=bpy.data.objects[n+"_low"]; done[n]=weigh(n,O.PIECES[n],o,sk,bones,done); give(o,done[n][2],bones)
        o.modifiers.clear(); o.modifiers.new("Armature","ARMATURE").object=arm; w=done[n][2]; print("WEIGHTS %s: %d vertici, ossa %s"%(n,len(w),", ".join("%s %.0f%%"%(bones[i][2:],100*w[:,i].mean()) for i in np.argsort(-w.mean(0))[:5] if w[:,i].mean()>.01)))
    body.hide_render=False; body.hide_set(False); body.color=COL["body"]; bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT,"work.blend"),copy=True)
