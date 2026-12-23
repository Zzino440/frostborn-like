# 1) superficie esterna di ogni capo + piccolo risvolto ai bordi
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from common import *
bpy.ops.wm.read_factory_settings(use_empty=True)
body=import_stl(os.path.join(SCULPT,"body.stl"),"body"); bc,bf=arrays(body.data); BT=BVHTree.FromPolygons(bc.tolist(),bf.tolist())
RINGS={"coat":3,"sleeves":0,"trousers":0,"boots":3,"gloves":3}
for n in PIECES:
    o=import_stl(os.path.join(SCULPT,n+".stl"),n); co,f=arrays(o.data); e,_=edges_of(f)
    vn=vnormals(co,f); vs=smooth(vn,e,3); vs/=np.linalg.norm(vs,axis=1,keepdims=True).clip(1e-9)
    T=BVHTree.FromPolygons(co.tolist(),f.tolist())
    dist=np.array([BT.find_nearest(Vector(p))[3] for p in co])
    # lato opposto del panno: chi dei due sta più lontano dal corpo è l'esterno
    score=np.zeros(len(co)); thick=np.zeros(len(co))
    for i,(p,m) in enumerate(zip(co,vs)):
        h=T.ray_cast(Vector(p-m*2e-4),Vector(-m),.12)
        if h[0] is None: continue
        q=BT.find_nearest(h[0])[3]; score[i]=np.clip((dist[i]-q)/.002,-1,1); thick[i]=h[3]
    score=smooth(score,e,6)
    lab=score[f].mean(1)>0
    # isole: solo i pezzi grandi di «esterno»
    bm=bmesh.new(); bm.from_mesh(o.data); bm.faces.ensure_lookup_table()
    def comps(want):
        seen=np.zeros(len(f),bool); out=[]
        for s in range(len(f)):
            if seen[s] or lab[s]!=want: continue
            st=[s]; seen[s]=True; c=[]
            while st:
                k=st.pop(); c.append(k)
                for ed in bm.faces[k].edges:
                    for g in ed.link_faces:
                        if not seen[g.index] and lab[g.index]==want: seen[g.index]=True; st.append(g.index)
            out.append(c)
        return sorted(out,key=len,reverse=True)
    for w in (True,False):
        for c in comps(w):
            if len(c)<400: lab[c]=not w
    cs=comps(True)
    ve=np.zeros(len(co),bool); ve[f[lab].ravel()]=True; fo=f[lab]; eo,ko=edges_of(fo); bd=np.zeros(len(co),bool); bd[eo[ko==1].ravel()]=True
    for turn in range(6):
        c=np.bincount(eo.ravel(),minlength=len(co)).clip(1); t=np.zeros_like(co); np.add.at(t,eo[:,0],co[eo[:,1]]); np.add.at(t,eo[:,1],co[eo[:,0]]); m=t/c[:,None]
        off=np.linalg.norm(co-m,axis=1)*(ve&~bd); bad=np.nonzero(off>.0045)[0]
        if not len(bad): break
        print("   AGO %s giro %d: %d vertici, il peggiore %.1f mm a %s"%(n,turn,len(bad),off.max()*1000,(co[off.argmax()]*1000).round()))
        co[bad]=m[bad]
    o.data.vertices.foreach_set("co",co.astype(np.float32).ravel()); o.data.update()
    bm.verts.ensure_lookup_table()
    for v,p in zip(bm.verts,co): v.co=p
    # bordi dell'esterno: quelli grandi sono le aperture, quelli piccoli forellini nello spessore, da chiudere
    bm.verts.ensure_lookup_table()
    be=[ed for ed in bm.edges if len({bool(lab[g.index]) for g in ed.link_faces})==2]; adj={}
    for ed in be:
        for v in ed.verts: adj.setdefault(v.index,[]).append(ed)
    left=set(be); loops=[]
    while left:
        st=[left.pop()]; L=[st[0]]
        while st:
            for v in st.pop().verts:
                for g in adj[v.index]:
                    if g in left: left.discard(g); L.append(g); st.append(g)
        loops.append(L)
    big=[L for L in loops if sum(g.calc_length() for g in L)>.12]; small=[L for L in loops if L not in big]
    for L in loops:
        c=np.mean([v.co[:] for g in L for v in g.verts],0)*1000; print("   %s %s: giro %.0f mm a %s"%("apertura" if L in big else "FORO",n,sum(g.calc_length() for g in L)*1000,c.round()))
    keep=lab.copy(); vk=np.zeros(len(co),bool)
    vk[[v.index for L in big for g in L for v in g.verts]]=True
    for _ in range(RINGS[n]):
        add=vk[f].any(1)&~lab; keep|=add; vk[f[add].ravel()]=True
    print("SHELL %s: %d facce, esterne %d, tenute %d; pezzi esterni %s"%(n,len(f),lab.sum(),keep.sum(),[len(c) for c in cs][:6]))
    bmesh.ops.delete(bm,geom=[bm.faces[i] for i in np.nonzero(~keep)[0]],context="FACES")
    ed=[g for L in small for g in L if g.is_valid and g.is_boundary]
    if ed:
        r=bmesh.ops.holes_fill(bm,edges=ed,sides=0); bmesh.ops.triangulate(bm,faces=r["faces"])
    me=bpy.data.meshes.new(n+"_shell"); bm.to_mesh(me); bm.free()
    s=bpy.data.objects.new(n+"_shell",me); bpy.context.scene.collection.objects.link(s); s.color=COL[n]
    me.shade_smooth(); o.color=COL[n]; o.hide_render=True; o.name=n+"_hi"; o.data.shade_smooth()
    c2,f2=arrays(me); e2,k2=edges_of(f2); print("   shell: %d triangoli, bordi aperti %d, spigoli con >2 facce %d"%(len(f2),(k2==1).sum(),(k2>2).sum()))
body.color=COL["body"]; body.hide_render=True
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(WORK,"shell.blend"))
F=(0,-1,0)
views(os.path.join(WORK,"shell.png"),[((0,-1,.05),(0,0,.92),2.0),((.9,-1,.5),(0,0,.95),2.0),((0,1,.05),(0,0,.92),2.0),((.3,-.6,-1),(0,0,.95),2.0)],size=(900,900),cols=2)
