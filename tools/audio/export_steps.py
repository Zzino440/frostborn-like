# Esporta i passi di una registrazione di camminata, numerati, per sceglierli a orecchio (docs/gameplay.md -> "Passi").
# Uso: python tools/audio/export_steps.py <registrazione.wav> <cartella_uscita>
# Passo = salita di 6 dB in 30 ms sopra il fondo (mediana + 8 dB), almeno 0,3 s dal precedente; si scartano i deboli
# (picco sotto -42 dBFS) e la finestra finisce prima del passo dopo (max 0,5 s).
import subprocess, sys, numpy as np
f, out = sys.argv[1], sys.argv[2]
sr = 48000
x = np.frombuffer(subprocess.run(['ffmpeg', '-v', 'error', '-i', f, '-ac', '1', '-ar', str(sr), '-f', 'f32le', '-'],
                                 capture_output=True).stdout, np.float32)
hop = 480; n = len(x) // hop
db = 20 * np.log10(np.sqrt(np.mean(x[:n * hop].reshape(n, hop) ** 2, 1)) + 1e-9)
floor = np.median(db) + 8
on, last = [], -99
for i in range(3, n):
    if db[i] > floor and db[i] - db[i - 3] > 6 and (i - last) * hop / sr > 0.3:
        on.append(i); last = i
k = 0
for j, i in enumerate(on):
    if db[i:i + 20].max() < -42:
        continue
    start = i * hop / sr - 0.02
    end = min(on[j + 1] * hop / sr - 0.03 if j + 1 < len(on) else start + 0.5, start + 0.5)
    dur = end - start
    k += 1
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-ss', f'{start:.3f}', '-t', f'{dur:.3f}', '-i', f, '-ac', '1',
                    '-af', f'afade=t=in:d=0.005,afade=t=out:st={dur * 0.6:.3f}:d={dur * 0.4:.3f},'
                           'loudnorm=I=-18:TP=-1.5:LRA=7,aresample=44100',
                    '-c:a', 'libvorbis', '-q:a', '6', f'{out}/passo_{k:02d}.ogg'], check=True)
    print(f'{k:02d}={start:.2f}s/{dur:.2f}', end='  ')
