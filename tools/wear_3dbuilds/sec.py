# Misure del corpo fetta per fetta (<body.stl> <body.json>): da qui le tabelle in testa a gen_<outfit>.py
import numpy as np,sys,json
d=open(sys.argv[1],'rb').read(); n=int.from_bytes(d[80:84],'little')
T=np.frombuffer(d[84:],dtype=np.dtype([('n','<f4',3),('v','<f4',(3,3)),('a','<u2')]),count=n)['v'].astype(float)
def cut(ax,c,mask=None):
    v=T; s=v[:,:,ax]-c; P=[]
    for i,j in((0,1),(1,2),(2,0)):
        m=s[:,i]*s[:,j]<0; t=(s[m,i]/(s[m,i]-s[m,j]))[:,None]; P.append(v[m,i]+t*(v[m,j]-v[m,i]))
    p=np.concatenate(P); return p if mask is None else p[mask(p)]
print("bbox",T.min((0,1)),T.max((0,1)))
print("TORSO z: halfw, ymin, ymax")
for z in range(880,1660,40):
    p=cut(2,z,lambda p:abs(p[:,0])<(215 if z>1390 else 999)); print(z,*(round(x) for x in(p[:,0].max(),p[:,1].min(),p[:,1].max())))
print("LEG z: xmin xmax ymin ymax")
for z in [10,30,60,90,120,160,200,250,300,350,400,450,500,550,600,650,700,750,800,850,900]:
    p=cut(2,z,lambda p:(p[:,0]>3)); print(z,*(round(x) for x in(p[:,0].min(),p[:,0].max(),p[:,1].min(),p[:,1].max())))
print("ARM x: ymin ymax zmin zmax")
for x in [120,150,180,210,240,270,300,340,380,420,460,500,540,580,620,660,700,735,760,790]:
    p=cut(0,x,lambda p:p[:,2]>1250); print(x,*(round(a) for a in(p[:,1].min(),p[:,1].max(),p[:,2].min(),p[:,2].max())))
J=json.load(open(sys.argv[2]))["joints"]
print({k:v for k,v in J.items() if k.endswith(".L") and v[0]>740})
