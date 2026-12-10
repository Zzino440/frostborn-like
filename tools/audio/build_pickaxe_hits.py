# docs/gameplay.md -> "Suono del colpo". Serve ffmpeg nel PATH.
# Colpi scelti dall'utente + coda di detriti (pietra che si rompe e cade) presa dai colpi 11 e 8.
# Uso: python tools/audio/build_pickaxe_hits.py <registrazione.wav> <cartella_uscita>
import subprocess, sys, os, tempfile, numpy as np
f,out=sys.argv[1],sys.argv[2]; sr=48000
def cut(t,d):
    return np.frombuffer(subprocess.run(['ffmpeg','-v','error','-ss',f'{t:.3f}','-t',f'{d:.3f}','-i',f,'-ac','1','-ar',str(sr),'-f','f32le','-'],capture_output=True).stdout,np.float32).copy()
PICKS={1:0.44,3:4.26,5:8.30,7:11.99,8:13.59,11:18.16,14:23.81,15:24.94,16:26.32,17:28.98,18:30.41,22:38.23}  # numero = colpo_NN dell'ascolto
DEBRIS={11:(18.16+0.15,0.55,1.0),8:(13.59+0.25,0.5,18.0)}   # inizio, durata, guadagno dB in più   # dalla fine dell'impatto: detriti, rispetto al picco del loro colpo
deb={}
GAIN={}
for k,(t,d,g) in DEBRIS.items():
    GAIN[k]=g
    pk=np.abs(cut(PICKS[k]-0.01,0.1)).max(); y=cut(t,d)/pk
    n=int(0.01*sr); y[:n]*=np.linspace(0,1,n); y[-int(0.1*sr):]*=np.linspace(1,0,int(0.1*sr)); deb[k]=y
L=int(0.72*sr); rng=np.random.default_rng(7); i=0
for num,t in PICKS.items():
    x=cut(t-0.01,0.72); x=np.pad(x,(0,max(0,L-len(x))))[:L]; x/=np.abs(x).max()
    if num not in DEBRIS:
        which=11 if i%2==0 else 8; src=deb[which]; i+=1
        start=int((0.14+rng.uniform(0,0.05))*sr); seg=src[:L-start]
        x[start:start+len(seg)]+=seg*10**(GAIN[which]/20)
    x[:int(0.003*sr)]*=np.linspace(0,1,int(0.003*sr)); fo=int(0.15*sr); x[-fo:]*=np.linspace(1,0,fo)
    wav=os.path.join(tempfile.gettempdir(),'hit_tmp.f32')
    (x/np.abs(x).max()*0.9).astype(np.float32).tofile(wav)
    subprocess.run(['ffmpeg','-v','error','-y','-f','f32le','-ar',str(sr),'-ac','1','-i',wav,'-af','loudnorm=I=-16:TP=-1.5:LRA=7,aresample=44100','-ar','44100','-c:a','libvorbis','-q:a','6',f'{out}/hit_pickaxe_stone_rec_{num:02d}.ogg'],check=True)
    print(num, end=' ')
