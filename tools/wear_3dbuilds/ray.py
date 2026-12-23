# Punti del corpo scoperti: «w <body.stl>» scrive i raggi da provare (r.txt), il costruttore li misura (--probe → r.txt.out), «r» conta per zona quelli senza stoffa davanti
import numpy as np,sys,collections
if sys.argv[1]=="w":
    d=open(sys.argv[2],"rb").read(); c=int.from_bytes(d[80:84],"little"); T=np.frombuffer(d[84:],dtype=np.dtype([('n','<f4',3),('v','<f4',(3,3)),('a','<u2')]),count=c)['v'].astype(float); N=np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0]); a=np.linalg.norm(N,axis=1); m=a>1e-6; T,N=T[m],N[m]/a[m][:,None]
    W=[(1/3,1/3,1/3),(.8,.1,.1),(.1,.8,.1),(.1,.1,.8),(.45,.45,.1),(.1,.45,.45),(.45,.1,.45)]; p=np.vstack([np.einsum("j,ijk->ik",np.array(w),T) for w in W]); n=np.vstack([N]*7); k=p[:,2]<1545; p,n=p[k],n[k]; np.savetxt("r.txt",np.hstack([p-n*.5,n]),fmt="%.4f")
else:
    q=np.loadtxt("r.txt"); r=np.genfromtxt("r.txt.out"); r=r[:,0] if r.ndim>1 else r
    z=lambda P:"guanti" if abs(P[0])>590 else "maniche" if abs(P[0])>230 else "stivali" if P[2]<450 else "braghe" if P[2]<1000 else "casacca"
    o=collections.defaultdict(list)
    for a,P in zip(r,q): o[z(P)].append((not np.isfinite(a) or a>120,P))
    for k,v in o.items(): b=[tuple(int(c) for c in P[:3]) for f,P in v if f]; print(k,len(v),"scoperti",len(b),b[::max(1,len(b)//14)])
