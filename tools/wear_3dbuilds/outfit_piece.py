# Outfit sopra una base, prova prima del passo 5): cuoce solo alcuni pezzi di un capo, a mezza risoluzione, e ne salva la mappa (un colore per scultura, col rilievo e l'ombra). Una mesh
# leggera sbagliata qui si vede in 20 secondi (strisce, disegno strappato), sennò solo dopo la cottura intera. Vuole `uv` già fatto; low.blend e le mappe vere non si toccano.
# -- <outfit> <capo> <pezzo>[,<pezzo>] <out.png>
import sys,os,shutil,tempfile,runpy,importlib,colorsys; H=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,H)
A=sys.argv[sys.argv.index("--")+1:]; O=importlib.import_module("outfit_"+A[0]); T=tempfile.mkdtemp(); shutil.copy(os.path.join(O.WORK,"low.blend"),T)
O.WORK,O.SIZE=T,getattr(O,"SIZE",1024)//2; O.ITEMS[A[1]]["pieces"]=tuple(A[2].split(",")); sys.argv=sys.argv[:sys.argv.index("--")+1]+A[:2]; runpy.run_path(os.path.join(H,"outfit_bake.py"),run_name="__main__")
import bpy,numpy as np
m=np.load(os.path.join(T,"maps_%s.npz"%A[1])); n=O.SIZE*2; C=np.array([colorsys.hsv_to_rgb(k*.618%1,.55,.85) for k in range(len(m["srcs"]))])[m["src"]]; l=np.clip(.35+.65*(m["ts"]@np.array((-.45,.45,.77))),0,1.2)*(.35+.65*np.clip(m["ao"],0,1))
P=np.full((n*n,4),(.1,.1,.1,1.),np.float32); P[m["idx"],:3]=np.clip(C*l[:,None],0,1); P=P.reshape(n,n,4); y,x=np.divmod(m["idx"],n); P=P[y.min():y.max()+1,x.min():x.max()+1].repeat(3,0).repeat(3,1)
i=bpy.data.images.new("mappa",P.shape[1],P.shape[0]); i.pixels.foreach_set(P.ravel()); i.filepath_raw=os.path.abspath(A[3]); i.file_format="PNG"; i.save(); m.close(); shutil.rmtree(T); print("PIECE",A[3],P.shape[1],"x",P.shape[0],"|",A[2])
