# Outfit sopra una base, 4) prova leggera nei gesti: pochi gesti del gioco (poses.gd), dove un capo ne buca un altro, e una tavola col momento peggiore di ognuno.
# blender --background --factory-startup --python outfit_test.py -- <outfit> [gesto,gesto…]
import sys,os,importlib; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from posetest import *
import posetest as Pt
A=sys.argv[sys.argv.index("--")+1:]; O=importlib.import_module("outfit_"+A[0]); OUT=os.path.abspath(O.WORK)
SHOW=A[1].split(",") if len(A)>1 else ["locomotion_idle01","locomotion_walk01","locomotion_run01","strike_mining","axe_chop","strike_attack1h04","strike_polearm03","dodge_roll","pickup_loot_right","sit_idle"]
def merged(parts,names):
    names=[n for n in names if n in parts]; k=np.cumsum([0]+[len(parts[n].co) for n in names]); return Part("+".join(names),np.concatenate([parts[n].co for n in names]),np.concatenate([parts[n].f+k[i] for i,n in enumerate(names)]),np.concatenate([parts[n].W for n in names]))
bpy.ops.wm.open_mainfile(filepath=os.path.join(OUT,"work.blend"))
ALL=[*O.PIECES,*getattr(O,"FUR",{})]; P={n:wear_part(bpy.data.objects[n+"_low"]) for n in ALL}; col={n:tuple(bpy.data.objects[n+"_low"].color) for n in ALL}; body=body_parts(); P.update(body)
worst={g:(-1,None) for g in SHOW}; pairs=[(merged(P,i),merged(P,o),far,reach,name) for name,i,o,far,reach in O.TEST if any(n in P for n in i) and any(n in P for n in o)]; cov=[covered(i,o,far) for i,o,far,_,_ in pairs]
for g in SHOW:
    ks=[k for k,(n,_) in enumerate(POSES) if n==g]; ks=ks[::max(1,len(ks)//8)]; tot={}
    for k in ks:
        bad=[pokes(i,o,c,k,reach) for (i,o,_,reach,_),c in zip(pairs,cov)]; s=sum(map(len,bad))
        if s>worst[g][0]: worst[g]=(s,k); tot={p[4]:(len(b),max([x[1] for x in b],default=0)*1000,to_bl(np.mean([x[2] for x in b],0)[None])[0].round(2) if b else "") for p,b in zip(pairs,bad)}
    print("TEST %-20s t=%.2f  %s"%(g,POSES[worst[g][1]][1],"; ".join("%s %d punti fino a %.0f mm %s"%(n,*v) for n,v in tot.items() if v[0]) or "niente"))
print("TEST coperti:",", ".join("%s %d"%(p[4],len(c)) for p,c in zip(pairs,cov)))
bpy.ops.wm.read_factory_settings(use_empty=True); hide={x for it in O.ITEMS.values() for x in it["hides"].split(",")}
for j,g in enumerate(SHOW):
    k=worst[g][1]
    for n,p in P.items():
        if n in body and any(h in n for h in hide): continue
        c=to_bl(p.at(k)); c[:,0]+=j*1.5; me=bpy.data.meshes.new(n); me.from_pydata(c.tolist(),[],p.f.tolist()); me.shade_smooth() if n in body or "kind" not in O.PIECES.get(n,{}) else None; o=bpy.data.objects.new(n,me); bpy.context.scene.collection.objects.link(o); o.color=col.get(n,COL["body"])
w=(len(SHOW)-1)*1.5; row=lambda d,i:[(d,(j*1.5,0,.95),2.1) for j in range(len(SHOW))][i:i+5]
views(os.path.join(OUT,"prova.png"),[x for i in range(0,len(SHOW),5) for d in ((.55,-1,.25),(-.6,1,.25)) for x in row(d,i)],size=(520,640),cols=5)
