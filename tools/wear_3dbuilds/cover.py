# Corpo scoperto: da ogni faccia del corpo un raggio in fuori deve incontrare un pezzo entro 120 mm; per zona, quanti non lo trovano (devono essere 0).
# blender --background --factory-startup --python cover.py -- <body.stl> <pezzo>… (STL nella cartella corrente; il pelo non conta)
import bpy,sys,os,numpy as np,collections
from mathutils import Vector
from mathutils.bvhtree import BVHTree
A=sys.argv[sys.argv.index("--")+1:]
def tri(p):
    d=open(p,"rb").read(); k=int.from_bytes(d[80:84],"little"); return np.frombuffer(d[84:],dtype=np.dtype([("n","<f4",3),("v","<f4",(3,3)),("a","<u2")]),count=k)["v"].astype(float)
B=[]
for n in A[1:]:
    if n.startswith("fur_"): continue
    T=tri(n+".stl"); B.append((n,T.reshape(-1,3).min(0)-1,T.reshape(-1,3).max(0)+1,BVHTree.FromPolygons(T.reshape(-1,3).tolist(),np.arange(len(T)*3).reshape(-1,3).tolist())))
T=tri(A[0]); N=np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0]); a=np.linalg.norm(N,axis=1); T,N=T[a>1e-6],N[a>1e-6]/a[a>1e-6,None]
W=[(1/3,1/3,1/3),(.8,.1,.1),(.1,.8,.1),(.1,.1,.8)]; P=np.vstack([np.einsum("j,ijk->ik",np.array(w),T) for w in W]); N=np.vstack([N]*4); m=P[:,2]<1545; P,N=P[m],N[m]
z=lambda p:"guanti" if abs(p[0])>590 else "maniche" if abs(p[0])>230 else "stivali" if p[2]<450 else "braghe" if p[2]<1000 else "casacca"
o=collections.defaultdict(list); tot=collections.Counter()
for p,n in zip(P,N):
    v,d=Vector(p-n*.5),Vector(n); tot[z(p)]+=1
    if not any(b.ray_cast(v,d,120)[0] is not None for _,_,_,b in B): o[z(p)].append(tuple(int(c) for c in p))
for k in tot: print("COPRE",k,tot[k],"scoperti",len(o[k]),o[k][::max(1,len(o[k])//12)])
