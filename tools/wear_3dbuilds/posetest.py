# Pose vere del gioco (poses.gd) applicate ai capi: dove un capo ne buca un altro, o la pelle buca un capo
import sys,os,json; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from common import *
G=WORK
info=json.load(open(os.path.join(G,"poses.json"))); BONES=[n[1] or n[0] for n in info["names"]]; POSES=info["poses"]
D=np.fromfile(os.path.join(G,"poses.bin"),np.float32).reshape(len(POSES),len(BONES),4,3).astype(np.float64)   # colonne x,y,z,origine
RC={"__name__":"refit_coats"}
_src=open("tools/blender/refit_coats.py",encoding="utf-8").read(); _src=_src[:_src.rindex("main()")]; exec(compile(_src,"refit_coats","exec"),RC)
to_gl=lambda c:np.stack([c[:,0],c[:,2],-c[:,1]],1)
to_bl=lambda c:np.stack([c[:,0],-c[:,2],c[:,1]],1)
class Part:
    def __init__(s,name,co,f,W): s.name,s.co,s.f,s.W=name,co,f,W/W.sum(1,keepdims=True); s.use=np.nonzero(s.W.sum(0))[0]
    def at(s,k):
        h=np.c_[s.co,np.ones(len(s.co))]; out=np.zeros_like(s.co)
        for b in s.use:
            w=s.W[:,b]; i=np.nonzero(w)[0]; m=D[k,b]; out[i]+=w[i,None]*(s.co[i]@m[:3]+m[3])
        return out
def body_parts():
    g=RC["Glb"](RC["BODY"]); out={}
    order=[BONES.index(j) for j in g.joints]
    for name,q in g.prims():
        if q.get("material")==1: continue
        at=q["attributes"]; W=np.zeros((g.json["accessors"][at["POSITION"]]["count"],len(BONES))); W[:,order]=g.dense(q)
        co=g.get(at["POSITION"]); f=g.get(q["indices"]).reshape(-1,3); _,i,inv=np.unique(co.round(5),axis=0,return_index=True,return_inverse=True); inv=inv.ravel()
        out[name]=Part(name,co[i],inv[f],W[i])
    return out
def wear_part(o,sel=None):
    co,f=arrays(o.data); W=np.zeros((len(co),len(BONES))); ix={g.index:BONES.index(g.name) for g in o.vertex_groups}
    for v in o.data.vertices:
        for g in v.groups: W[v.index,ix[g.group]]=g.weight
    return Part(o.name.split("_")[0],to_gl(co),f,W)
def tree(c,f): return BVHTree.FromPolygons(c.tolist(),f.tolist())
def samples(p,c):
    n=vnormals(c,p.f); fc=c[p.f].mean(1); s=np.cross(c[p.f[:,1]]-c[p.f[:,0]],c[p.f[:,2]]-c[p.f[:,0]]); fn=s/np.linalg.norm(s,axis=1,keepdims=True).clip(1e-15)
    return np.concatenate([c,fc]),np.concatenate([n,fn])
def covered(inner,outer,far):
    """chi, a riposo, ha il capo di sopra davanti a sé"""
    c,n=samples(inner,inner.at(0)); T=tree(outer.at(0),outer.f); out=[]
    for i,(p,m) in enumerate(zip(c,n)):
        h=T.ray_cast(Vector(p+m*2e-4),Vector(m),far)
        if h[0] is not None and h[1].dot(Vector(m))>0: out.append(i)
    return np.array(out,int)
def pokes(inner,outer,cov,k,reach,skin=.003):
    ci=inner.at(k); c,n=samples(inner,ci); T=tree(outer.at(k),outer.f); bad=[]
    for i in cov:
        p,m=c[i],n[i]; h=T.ray_cast(Vector(p-m*5e-4),Vector(-m),reach)
        if h[0] is not None and h[1].dot(Vector(m))>0 and h[3]>skin: bad.append((i,h[3],p))
    return bad
PAIRS=[("coat","trousers",.25,.06,lambda c:c[:,1]>.56),("coat","sleeves",.10,.03,None),("boots","trousers",.06,.02,lambda c:c[:,1]>.4518),("gloves","sleeves",.06,.02,lambda c:np.abs(c[:,0])<.5952)]
def report(parts,poses=None,pairs=PAIRS,quiet=False):
    poses=range(1,len(POSES)) if poses is None else poses; tot={}
    for a,b,far,reach,sel in pairs:
        inner,outer=parts[b],parts[a]; cov=covered(inner,outer,far)
        if sel is not None: c0,_=samples(inner,inner.at(0)); cov=cov[sel(c0[cov])]
        by={}; all_=0
        for k in poses:
            x=pokes(inner,outer,cov,k,reach); all_+=len(x)
            if len(x)>len(by.get(POSES[k][0],(0,[]))[1]): by[POSES[k][0]]=(k,x)
        tot[a,b]=(all_,by)
        if not quiet:
            print("PAIR %s bucato da %s: %d punti coperti, somma %d"%(a,b,len(cov),all_))
            for n,(k,x) in sorted(by.items(),key=lambda t:-len(t[1][1]))[:14]:
                m=np.mean([to_bl(np.array(q[2])[None])[0] for q in x],0); print("    %-24s t=%.2f  %3d punti, fino a %2.0f mm"%(n,POSES[k][1],len(x),max(q[1] for q in x)*1000))
    return tot
if __name__=="__main__":
    print("REST",np.abs(D[0]-np.array([[1,0,0],[0,1,0],[0,0,1],[0,0,0]])).max((1,2)).round(3).max(),[BONES[i] for i in np.nonzero(np.abs(D[0]-np.array([[1,0,0],[0,1,0],[0,0,1],[0,0,0]])).max((1,2))>1e-3)[0]])
    bpy.ops.wm.open_mainfile(filepath=os.path.join(G,"work.blend"))
    P={n:wear_part(bpy.data.objects[n+"_low"]) for n in PIECES}; report(P)
