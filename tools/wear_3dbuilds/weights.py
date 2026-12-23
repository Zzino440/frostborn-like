# 6) pesi dalla pelle del corpo v10, gonna divisa tra le cosce; pose e compenetrazioni
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from common import *
from mathutils.kdtree import KDTree
V10=os.path.abspath("art/blender/characters/char_body_base_male_v10.blend")
SB={"__name__":"split_body"}; exec(open("tools/blender/split_body.py",encoding="utf-8").read(),SB)
def ramp(x,a,b): t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
def load(src=os.path.join(WORK,"low.blend"),names=PIECES):
    bpy.ops.wm.open_mainfile(filepath=V10)
    with bpy.data.libraries.load(src) as (a,b): b.objects=[n+"_low" for n in names]
    for o in b.objects: bpy.context.scene.collection.objects.link(o)
    for o in bpy.data.objects:
        if o.type=="MESH" and not o.name.endswith("_low"): o.hide_render=True; o.hide_set(True)
    arm=bpy.data.objects["Armature"]; arm.hide_set(False); arm.data.pose_position="POSE"
    rest(arm); return arm
def rest(arm):
    if arm.animation_data: arm.animation_data.action=None
    for pb in arm.pose.bones: pb.matrix_basis.identity()
    bpy.context.view_layer.update()
def pose(arm,act,fr):
    if act is None: rest(arm); return
    arm.animation_data_create(); a=bpy.data.actions[act]; arm.animation_data.action=a
    try: arm.animation_data.action_slot=a.slots[0]
    except Exception: pass
    bpy.context.scene.frame_set(int(fr),subframe=fr-int(fr))
def posed(o):
    ev=o.evaluated_get(bpy.context.evaluated_depsgraph_get()); me=ev.to_mesh(); mw=np.array(ev.matrix_world); c,f=arrays(me); ev.to_mesh_clear()
    c=c@mw[:3,:3].T+mw[:3,3]; return c,f
class Skin:
    def __init__(s,body,bones):
        s.co,s.f=posed(body); s.tree=BVHTree.FromPolygons(s.co.tolist(),s.f.tolist()); s.n=vnormals(s.co,s.f)
        s.w=np.zeros((len(s.co),len(bones))); ix={g.index:bones.index(g.name) for g in body.vertex_groups if g.name in bones}
        for v in body.data.vertices:
            for g in v.groups:
                if g.group in ix: s.w[v.index,ix[g.group]]=g.weight
        s.w/=s.w.sum(1,keepdims=True).clip(1e-9)
    def bary(s,p,i):
        a,b,c=(s.co[s.f[i,k]] for k in range(3)); n=np.cross(b-a,c-a); ar=(n*n).sum().clip(1e-18)
        u=np.dot(np.cross(c-b,p-b),n)/ar; v=np.dot(np.cross(a-c,p-c),n)/ar; w=np.clip([u,v,1-u-v],0,1); return w/w.sum()
    def take(s,co,nn):
        """pelle sotto ogni vertice: prima lungo la normale (non salta sul dito vicino), poi il punto più vicino"""
        out=np.zeros((len(co),s.w.shape[1]))
        for i,(p,m) in enumerate(zip(co,nn)):
            h=s.tree.find_nearest(Vector(p)); r=s.tree.ray_cast(Vector(p),Vector(-m),.06)
            if r[0] is not None and r[1].dot(Vector(m))>.3 and r[3]<h[3]*1.6+.002: h=r
            j=h[2]; out[i]=s.bary(np.array(h[0]),j)@s.w[s.f[j]]
        return out
def welded(co,f):
    _,i,inv=np.unique(co.round(5),axis=0,return_index=True,return_inverse=True); return i,inv.ravel()
def give(o,W,bones):
    o.vertex_groups.clear(); W=W.copy()
    o4=np.argsort(-W,1)[:,4:]; np.put_along_axis(W,o4,0,1); W[W<.01]=0; W/=W.sum(1,keepdims=True)      # al più 4 ossa per vertice, come nel gioco
    for k,b in enumerate(bones):
        i=np.nonzero(W[:,k])[0]
        if len(i):
            g=o.vertex_groups.new(name=b)
            for j in i: g.add([int(j)],float(W[j,k]),"REPLACE")
SOFT={"coat":3,"sleeves":2,"trousers":2,"boots":1,"gloves":1}
def share(co):
    """quanto un punto della gonna va con la gamba sinistra: davanti si passa dopo il lembo dello spacco (x -0,13..-0,10), così resta col suo pannello; dietro al centro"""
    back=ramp(co[:,1],-.04,.04); return ramp(co[:,0],-.03,.07)*(1-back)+ramp(co[:,0],-.07,.07)*back
def on(co,f,W,tree,p):
    """pesi nel punto di una superficie più vicino a p"""
    h=tree.find_nearest(Vector(p)); a,b,c=(co[f[h[2],k]] for k in range(3)); q=np.array(h[0]); m=np.cross(b-a,c-a); ar=(m*m).sum().clip(1e-18)
    u=np.dot(np.cross(c-b,q-b),m)/ar; v=np.dot(np.cross(a-c,q-c),m)/ar; w=np.clip([u,v,1-u-v],0,1); return (w/w.sum())@W[f[h[2]]]
def skirt(co,W,e,bones,trousers,share=share):
    """gonna: pesa come le braghe che ha sotto, così la coscia non la buca; lo stinco conta come coscia, destra e sinistra si passano al centro"""
    ix=bones.index; tc,tf,tw=trousers; T=BVHTree.FromPolygons(tc.tolist(),tf.tolist()); N=np.array([on(tc,tf,tw,T,p) for p in co])
    N=smooth(N,e,2); N/=N.sum(1,keepdims=True); leg=N[:,[ix("B-thigh.L"),ix("B-thigh.R"),ix("B-shin.L"),ix("B-shin.R")]].sum(1); s=share(co)
    N[:,[ix("B-shin.L"),ix("B-shin.R")]]=0; N[:,ix("B-thigh.L")]=leg*s; N[:,ix("B-thigh.R")]=leg*(1-s)
    t=ramp(-co[:,2],-1.06,-.96)[:,None]; return W*(1-t)+N*t
def lining(co,f,nn,W,sk):
    """risvolto (guarda il corpo): stesso peso della superficie che ha davanti, così lo spessore non si strappa"""
    d=np.array([sk.tree.find_nearest(Vector(p))[0] for p in co])-co; inn=(d*nn).sum(1)>0; ff=f[~inn[f].any(1)]; T=BVHTree.FromPolygons(co.tolist(),ff.tolist())
    W=W.copy(); i=np.nonzero(inn)[0]
    if len(i): W[i]=np.array([on(co,ff,W,T,co[k]) for k in i])
    return W,len(i)
def weights(arm,body):
    bones=[b.name for b in arm.data.bones]; sk=Skin(body,bones); print("SKIN",body.name,len(sk.co),"altezza %.3f"%sk.co[:,2].max()); done={}
    for n in ("trousers","sleeves","coat","boots","gloves"):
        o=bpy.data.objects[n+"_low"]; co,f=arrays(o.data); e,_=edges_of(f); nn=vnormals(co,f)
        W=sk.take(co,nn); W,_=lining(co,f,nn,W,sk); W=smooth(W,e,SOFT[n])
        if n=="coat": W=skirt(co,W,e,bones,done["trousers"])
        W,k=lining(co,f,nn,W,sk)
        W/=W.sum(1,keepdims=True); done[n]=(co,f,W); give(o,W,bones); o.modifiers.clear(); o.modifiers.new("Armature","ARMATURE").object=arm
        print("WEIGHTS %s: %d vertici, %d di risvolto"%(n,len(co),k))
    return bones
if __name__=="__main__":
    arm=load(); body=bpy.data.objects["char_body_base_male_v10_game"]; weights(arm,body)
    body.hide_render=False; body.hide_set(False); body.color=COL["body"]
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(WORK,"work.blend"),copy=True)
