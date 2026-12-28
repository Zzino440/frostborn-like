# Quale pezzo si vede in un pixel di una foto di pose_shots.gd: un raggio dalla camera sull'outfit pesato, nella stessa posa. Da usare prima di correggere un difetto visto in
# movimento: spesso il colpevole non è il pezzo che sembra (il rovescio di una stoffa, il capo di sotto). ~12 s, dopo il passo weights.
# blender --background --factory-startup --python outfit_ray.py -- <outfit> <gesto>@<frazione> <inquadratura, come in cams= di pose_shots.gd> <px>,<py> [<px>,<py> …] [lato=800]
# Per ogni pixel, dal più vicino alla camera: distanza, pezzo, faccia davanti o dietro (il rovescio), triangolo, dove sta quel triangolo a riposo (x y z, metri).
# Solo i pezzi di stoffa e i rigidi di PIECES: pelle e pelo no. Le pose sono quelle di poses.gd, una ogni tanto: la più vicina alla frazione chiesta.
import sys,os,importlib; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from posetest import *
A=sys.argv[sys.argv.index("--")+1:]; SIDE=int(next((a[5:] for a in A if a.startswith("lato=")),800)); NAME,WHEN,CAM,*PX=[a for a in A if not a.startswith("lato=")]; O=importlib.import_module("outfit_"+NAME)
bpy.ops.wm.open_mainfile(filepath=os.path.join(os.path.abspath(O.WORK),"work.blend")); P={n:wear_part(bpy.data.objects[n+"_low"]) for n in O.PIECES}
clip,frac=WHEN.split("@"); ks=[k for k,(n,_) in enumerate(POSES) if n==clip]; ts=[POSES[k][1] for k in ks]; T=max(ts)+(ts[1]-ts[0] if clip.startswith("locomotion") else 0); k=ks[int(np.argmin([abs(t-float(frac)*T) for t in ts]))]
turn=lambda v:np.array([-v[0],v[1],-v[2]],float); q=[float(x) for x in CAM.split(":")[-1].split("/")]; at=turn(q[:3]); d=turn(q[3:6])
if CAM.startswith("chest"): a=bpy.data.objects["Armature"]; i=[n[0] for n in info["names"]].index("Chest"); m=D[k,i]; at=at+to_gl(np.array(a.matrix_world@a.data.bones[BONES[i]].head_local)[None])[0]@m[:3]+m[3]      # segue il petto, come la foto
d/=np.linalg.norm(d); eye=at+d*q[6]      # il PG nel gioco guarda verso -Z, nelle pose verso +Z
f=-d; r=np.cross(f,[0,1,0]); r/=np.linalg.norm(r); u=np.cross(r,f); h=np.tan(np.radians(13)); Tr={n:tree(p.at(k),p.f) for n,p in P.items()}; print("RAY %s, posa a %.2f s"%(clip,POSES[k][1]))
for s in PX:
    x,y=(float(v) for v in s.split(",")); v=f+r*h*(2*x/SIDE-1)+u*h*(1-2*y/SIDE); v/=np.linalg.norm(v); hits=[]
    for n,p in P.items():
        o=Vector(eye)
        for _ in range(6):
            z=Tr[n].ray_cast(o,Vector(v),3)
            if z[0] is None: break
            hits.append(((np.array(z[0])-eye)@v,n,"dietro" if z[1].dot(Vector(v))>0 else "davanti",z[2],*to_bl(P[n].co[p.f[z[2]]]).mean(0))); o=Vector(np.array(z[0])+v*1e-4)
    print("RAY pixel",s); [print("RAY   %.4f %-10s %-8s tri %4d  riposo %.3f %.3f %.3f"%i) for i in sorted(hits)[:7]]
