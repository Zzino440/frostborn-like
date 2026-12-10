# Passi sull'erba (docs/gameplay.md -> "Passi"): ritagli da "foley, forest footsteps, dirt, grass, leaves" di camdenavenue
# (CC0, freesound.org/s/869612), con un guadagno fisso: niente loudnorm, che su clip così corti schiaccia la dinamica.
# Uso: python tools/audio/build_footsteps_grass.py <869612__camdenavenue__foley-forest-footsteps-dirt-grass-leaves.wav> <cartella_uscita>
import subprocess, sys, re
src, out = sys.argv[1], sys.argv[2]
# NN della prova d'ascolto (passo_NN di export_steps.py) -> attacco in s. Tenuti i passi di camminata con un solo colpo,
# picco originale tra -31 e -26 dBFS e timbro medio; scartati doppi, troppo forti o deboli, troppo brillanti e la corsa (35-46).
# Tolti poi 7 e 48 (sentiti sfasati in gioco): il colpo vero arrivava a 0,2 e 0,3 s, dopo un fruscio iniziale.
PICKS = {6: 4.39, 8: 5.74, 27: 18.17, 29: 19.54, 31: 21.00, 32: 21.64, 33: 22.29, 51: 32.34}
DUR, TARGET, PEAK = 0.5, -20.0, -1.5  # s, LUFS, picco massimo

def measure(start, af):
    r = subprocess.run(['ffmpeg', '-ss', str(start), '-t', str(DUR), '-i', src, '-af', af + ',ebur128=peak=sample',
                        '-f', 'null', '-'], capture_output=True, text=True).stderr
    i = float(re.findall(r'I:\s+(-?[\d.]+) LUFS', r)[-1])
    p = float(re.findall(r'Peak:\s+(-?[\d.]+) dBFS', r)[-1])
    return i, p

for nn, onset in PICKS.items():
    start = onset - 0.02
    af = f'pan=mono|c0=0.5*c0+0.5*c1,afade=t=in:d=0.005,afade=t=out:st=0.3:d=0.2'
    i, p = measure(start, af)
    gain = min(TARGET - i, PEAK - p)
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-ss', f'{start:.3f}', '-t', str(DUR), '-i', src, '-af',
                    f'{af},volume={gain:.2f}dB,aresample=44100', '-c:a', 'libvorbis', '-q:a', '6',
                    f'{out}/footstep_grass_{nn:02d}.ogg'], check=True)
    print(f'{nn:02d}: I={i:.1f} picco={p:.1f} guadagno={gain:+.1f} dB')
