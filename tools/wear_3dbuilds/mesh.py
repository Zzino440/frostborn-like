# Controllo degli STL nella cartella corrente: bordi aperti, spigoli con più di due facce e facce girate al contrario rispetto alle vicine devono essere 0
import numpy as np,sys,collections
def load(p):
    d=open(p,"rb").read(); n=int.from_bytes(d[80:84],"little")
    return np.frombuffer(d[84:],dtype=np.dtype([('n','<f4',3),('v','<f4',(3,3)),('a','<u2')]),count=n)['v'].astype(float)
for b in sys.argv[1:] or ["coat","sleeves","trousers","boots","gloves"]:
    T=load(b+".stl"); k=np.round(T.reshape(-1,3),3); V,ix=np.unique(k,axis=0,return_inverse=True); F=ix.reshape(-1,3)
    F=F[(F[:,0]!=F[:,1])&(F[:,1]!=F[:,2])&(F[:,0]!=F[:,2])]
    D=np.vstack([F[:,[0,1]],F[:,[1,2]],F[:,[2,0]]]); E=np.sort(D,axis=1); u,c=np.unique(E,axis=0,return_counts=True)
    L=np.arange(len(V))
    while True:
        m=np.minimum(L[u[:,0]],L[u[:,1]]); O=L.copy(); np.minimum.at(L,u[:,0],m); np.minimum.at(L,u[:,1],m); L=L[L]
        if (O==L).all(): break
    print(b,"tris",len(F),"bordi aperti",(c==1).sum(),"non-manifold",(c>2).sum(),"girate",(np.unique(D,axis=0,return_counts=True)[1]>1).sum(),"chi",len(V)-len(u)+len(F))
    for l in np.unique(L[F[:,0]]):
        f=F[L[F[:,0]]==l]; P=V[f]; vol=np.einsum('ij,ij->i',P[:,0],np.cross(P[:,1],P[:,2])).sum()/6
        nv=len(np.unique(f)); ne=len(f)*3//2
        print("   pezzo: tri",len(f),"cm3 %.2f"%(vol/1000),"genere",(2-(nv-ne+len(f)))/2,"da",V[f].reshape(-1,3).min(0).round(),"a",V[f].reshape(-1,3).max(0).round())
