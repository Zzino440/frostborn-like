# Esporta tutti i colpi utilizzabili di una registrazione con più colpi in sequenza, numerati e senza ritocchi,
# per sceglierli a orecchio (docs/gameplay.md -> "Suono del colpo"). Uso: python tools/audio/export_hits.py <registrazione.wav> <cartella_uscita>
import subprocess, sys, numpy as np
f,out=sys.argv[1],sys.argv[2]; sr=48000
x=np.frombuffer(subprocess.run(['ffmpeg','-v','error','-i',f,'-ac','1','-ar',str(sr),'-f','f32le','-'],capture_output=True).stdout,np.float32)
hop=240; n=len(x)//hop
db=20*np.log10(np.sqrt(np.mean(x[:n*hop].reshape(n,hop)**2,1))+1e-9); thr=db.max()-30
hits=[];last=-1e9
for i in range(1,n):
    if db[i]>thr and db[i]-db[i-1]>8 and (i-last)*hop/sr>0.35: hits.append(i); last=i
k=0
for i in hits:
    s=i*hop; seg=x[s:s+int(0.6*sr)]; pk=20*np.log10(np.abs(seg).max()); tail=np.nonzero(np.abs(seg)>np.abs(seg).max()*0.03)[0].max()/sr
    if pk<=-10 or tail>=0.2: continue
    k+=1
    subprocess.run(['ffmpeg','-v','error','-y','-ss',f'{max(0,s/sr-0.01):.3f}','-t','0.34','-i',f,'-ac','1','-ar','44100','-af','afade=t=in:d=0.003,afade=t=out:st=0.2:d=0.14,loudnorm=I=-16:TP=-1.5:LRA=7,aresample=44100','-c:a','libvorbis','-q:a','6',f'{out}/colpo_{k:02d}.ogg'],check=True)
    print(f"{k:02d}={s/sr:.2f}s", end="  ")
