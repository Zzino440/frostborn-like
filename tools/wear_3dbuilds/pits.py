# Puntini affondati della scultura e triangoli ripiegati dopo la riduzione
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from common import *
def rings(e,n,seed,times):
    m=seed.copy()
    for _ in range(times): t=m[e].any(1); m=m.copy(); m[e[t].ravel()]=True
    return m
def components(e,mask):
    lab=np.full(len(mask),-1); par=np.arange(len(mask))
    ee=e[mask[e].all(1)]
    while True:                                   # etichetta minima che si propaga lungo gli spigoli
        lo=np.minimum(par[ee[:,0]],par[ee[:,1]]); new=par.copy(); np.minimum.at(new,ee[:,0],lo); np.minimum.at(new,ee[:,1],lo); new=new[new]
        if (new==par).all(): break
        par=new
    ids=np.unique(par[mask]); return [np.nonzero(mask&(par==i))[0] for i in ids]
def pits(co,f,angle=28,size=.016,skip=6):
    e,k=edges_of(f); bd=np.zeros(len(co),bool); bd[e[k==1].ravel()]=True; near=rings(e,len(co),bd,skip)
    n=vnormals(co,f); s=smooth(n,e,12); s/=np.linalg.norm(s,axis=1,keepdims=True).clip(1e-9)
    bad=((n*s).sum(1)<math.cos(math.radians(angle)))&~near
    out=[c for c in components(e,bad) if np.ptp(co[c],axis=0).max()<size and len(c)>=1]
    return e,out
def heal(co,e,comps,grow=2,times=300):
    """il puntino e il suo bordo si ritendono tra i vicini, come una pezza"""
    if not comps: return co
    m=np.zeros(len(co),bool); m[np.concatenate(comps)]=True; m=rings(e,len(co),m,grow)
    ee=e[m[e].any(1)]; cnt=np.bincount(ee.ravel(),minlength=len(co)).clip(1); co=co.copy()
    for _ in range(times):
        t=np.zeros_like(co); np.add.at(t,ee[:,0],co[ee[:,1]]); np.add.at(t,ee[:,1],co[ee[:,0]]); co[m]=(t/cnt[:,None])[m]
    return co
def folds(co,f,lim=0.0,skip=3):
    e,k=edges_of(f); bd=np.zeros(len(co),bool); bd[e[k==1].ravel()]=True; near=rings(e,len(co),bd,skip)
    fn=np.cross(co[f[:,1]]-co[f[:,0]],co[f[:,2]]-co[f[:,0]]); fn/=np.linalg.norm(fn,axis=1,keepdims=True).clip(1e-15)
    d={}
    for i,t in enumerate(f):
        for a,b in ((0,1),(1,2),(2,0)): d.setdefault((min(t[a],t[b]),max(t[a],t[b])),[]).append(i)
    return [(a,b,float(fn[q[0]]@fn[q[1]]),bool(near[a]and near[b])) for (a,b),q in d.items() if len(q)==2 and fn[q[0]]@fn[q[1]]<lim]
if __name__=="__main__":
    bpy.ops.wm.open_mainfile(filepath=os.path.join(WORK,"low.blend"))
    for n in PIECES:
        co,f=arrays(bpy.data.objects[n+"_shell"].data); e,c=pits(co,f)
        print("PITS %s: %d puntini, vertici %d; es. %s"%(n,len(c),sum(map(len,c)),[tuple((co[q].mean(0)*1000).round().astype(int)) for q in sorted(c,key=len)[::-1][:8]]))
        lc,lf=arrays(bpy.data.objects[n+"_low"].data); g=folds(lc,lf)
        print("FOLDS %s: %d spigoli oltre 90°, lontani dai bordi %d: %s"%(n,len(g),sum(not x[3] for x in g),[(tuple((lc[a]*1000).round().astype(int)),round(d,2)) for a,b,d,r in g if not r][:10]))
