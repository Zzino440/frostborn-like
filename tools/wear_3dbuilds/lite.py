# Pezzi pesanti (pelo, trecce, ricami) alleggeriti per l'artefatto: lì il disegno intero ha un tetto di passi, quindi al posto della loro costruzione si mette l'STL già fatto, ridotto e chiuso.
# blender --background --factory-startup --python lite.py -- <cartella con gli STL> <cartella project da pubblicare> nome:triangoli[,nome:triangoli…]
import bpy,bmesh,sys,os,re,base64,struct,numpy as np
A=sys.argv[sys.argv.index("--")+1:]; W,P=A[0],A[1]
def tufts(T):                                                              # pelo di pelt.py, 22 triangoli a ciuffo: ciuffi che si incrociano -> una mesh sola con gli stessi spigoli. Gruppi di ciuffi lontani tra loro, uniti uno dopo l'altro
    T=T.reshape(-1,22,3,3); lo,hi=T.min((1,2)),T.max((1,2)); sets=[]; col=bpy.data.collections.new("c"); ob=[]
    for i in range(len(T)):
        for s in sets:
            if not ((lo[s]<=hi[i]+.05)&(hi[s]>=lo[i]-.05)).all(1).any(): s.append(i); break
        else: sets.append([i])
    for s in sets: V,i=np.unique(np.round(T[s].reshape(-1,3),4),axis=0,return_inverse=True); me=bpy.data.meshes.new("g"); me.from_pydata(V.tolist(),[],i.reshape(-1,3).tolist()); ob.append(bpy.data.objects.new("g",me))
    bpy.context.scene.collection.objects.link(ob[0]); bpy.context.view_layer.objects.active=ob[0]; [col.objects.link(o) for o in ob[1:]]; m=ob[0].modifiers.new("b","BOOLEAN"); m.operation="UNION"; m.operand_type="COLLECTION"; m.collection=col; m.solver="MANIFOLD"; bpy.ops.object.modifier_apply(modifier="b"); ob[0].modifiers.new("t","TRIANGULATE"); bpy.ops.object.modifier_apply(modifier="t"); return ob[0]
for q in A[2].split(","):
    n,k=q.split(":"); k=int(k); bpy.ops.wm.read_factory_settings(use_empty=True)
    d=open(os.path.join(W,n+".stl"),"rb").read(); c=int.from_bytes(d[80:84],"little"); T=np.frombuffer(d[84:],dtype=np.dtype([("n","<f4",3),("v","<f4",(3,3)),("a","<u2")]),count=c)["v"].reshape(-1,3).astype(float)
    if n.startswith("fur_") and c%22==0: o=tufts(T)
    else:
        V,i=np.unique(np.round(T,3),axis=0,return_inverse=True); F=i.reshape(-1,3); F=F[(F[:,0]!=F[:,1])&(F[:,1]!=F[:,2])&(F[:,0]!=F[:,2])]; me=bpy.data.meshes.new(n); me.from_pydata(V.tolist(),[],F.tolist()); print('LITE pulite',c-len(F),'valida',me.validate(verbose=False),flush=True); o=bpy.data.objects.new(n,me); bpy.context.scene.collection.objects.link(o); bpy.context.view_layer.objects.active=o
    m=o.modifiers.new("d","DECIMATE"); m.ratio=min(1,k/len(o.data.polygons)); bpy.ops.object.modifier_apply(modifier="d")
    print('LITE decimata',len(o.data.polygons),flush=True); b=bmesh.new(); b.from_mesh(o.data); bmesh.ops.triangulate(b,faces=b.faces); bad=[e for e in b.edges if len(e.link_faces)!=2]; fix=bool(bad)
    for _ in range(4):                                                      # dove la decimazione lascia un orlo aperto o doppio si toglie e si richiude
        if not bad: break
        bmesh.ops.delete(b,geom=list({f for e in bad for f in e.link_faces}),context="FACES"); bmesh.ops.delete(b,geom=[v for v in b.verts if not v.link_faces],context="VERTS"); bmesh.ops.holes_fill(b,edges=[e for e in b.edges if len(e.link_faces)==1],sides=0); bmesh.ops.triangulate(b,faces=b.faces); bad=[e for e in b.edges if len(e.link_faces)!=2]
    if fix: bmesh.ops.recalc_face_normals(b,faces=b.faces)                  # solo dopo una toppa: su molte forme sovrapposte ne rovescia alcune
    F=[[v.co[:] for v in f.verts] for f in b.faces]; vol=b.calc_volume()
    out=bytearray(80)+struct.pack("<I",len(F))
    for t in F: out+=struct.pack("<12fH",0,0,0,*[x for v in t for x in v],0)
    open(os.path.join(P,n+".stl.txt"),"w",newline="").write(base64.b64encode(bytes(out)).decode())
    t=open(os.path.join(P,n+".part.txt"),encoding="utf-8").read(); h=t[:t.index("\n\n")]
    open(os.path.join(P,n+".part.txt"),"w",encoding="utf-8",newline="\n").write(h+'\n\n  // %s\n  body = import("%s.stl")\n  frame body_zero = place(origin: [0, 0, 0], z: [0, 0, 1], x: [1, 0, 0])\n}\n'%("Pelliccia già costruita a parte, ciocca per ciocca" if n.startswith("fur_") else "Trecce e fili già costruiti a parte",n))
    print("LITE",n,c,"->",len(F),"tri, orli aperti",len(bad),"volume %.0f mm3"%vol,"%.1f MB"%(len(out)*4/3/1048576))
