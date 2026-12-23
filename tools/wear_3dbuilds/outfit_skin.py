# Outfit sopra una base, 4) ogni capo indossato da solo: dove la pelle che resta visibile lo buca, in pochi gesti del gioco. Chi gioca può mettersi un pezzo per volta.
# blender --background --factory-startup --python outfit_skin.py -- <outfit> [capo…]
import sys,os,importlib; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from posetest import *
A=sys.argv[sys.argv.index("--")+1:]; O=importlib.import_module("outfit_"+A[0]); bpy.ops.wm.open_mainfile(filepath=os.path.abspath(O.WORK+"/work.blend")); BODY=body_parts()
SHOW=["locomotion_idle01","locomotion_walk01","locomotion_run01","strike_mining","axe_chop","strike_attack1h04","strike_polearm03","pickup_loot_right"]
K=[(g,k) for g in SHOW for ks in [[k for k,(n,_) in enumerate(POSES) if n==g]] for k in ks[::max(1,len(ks)//4)]]
for it in A[1:] or O.ITEMS:
    x=O.ITEMS[it]; hide=x["hides"].split(","); G=[wear_part(bpy.data.objects[n+"_low"]) for n in x["pieces"] if "kind" not in O.PIECES[n]]; F=np.concatenate([g.f+k for g,k in zip(G,np.cumsum([0]+[len(g.co) for g in G]))])
    cloth=lambda k=None:tree(np.concatenate([g.co if k is None else g.at(k) for g in G]),F); T=cloth(); S=[]
    for n,b in BODY.items():                                                 # pelle accesa che a riposo ha il capo davanti, o appena dietro
        if any(h in n for h in (*hide,"sleeve_end","leg_end")): continue
        m=vnormals(b.co,b.f); hit=lambda i,s,far:T.ray_cast(Vector(b.co[i]+m[i]*s*5e-4),Vector(m[i]*s),far)[0] is not None
        i=[i for i in range(len(b.co)) if hit(i,1,.05) or hit(i,-1,.012)]
        if i: S.append((n,b,i))
    bad={}
    for g,k in K:
        T=cloth(k)
        for n,b,i in S:
            c=b.at(k); m=vnormals(c,b.f)
            for j in i:
                h,q,_,d=T.ray_cast(Vector(c[j]-m[j]*5e-4),Vector(-m[j]),.012)
                if h is not None and q.dot(Vector(m[j]))>0: e=bad.setdefault((n,j),[0,g,0]); e[2]+=1; e[:2]=max(e[:2],[d*1000,g])
    print("SKIN %s da solo: pelle fuori in %d punti su %d"%(it,len(bad),sum(len(i) for *_,i in S)))
    for (n,j),(d,g,t) in sorted(bad.items(),key=lambda e:-e[1][2]*100-e[1][0])[:6]: print("SKIN    %s a %s: %.1f mm, in %d pose su %d, peggio %s"%(n,to_bl(BODY[n].co[j][None])[0].round(2),d,t,len(K),g))
