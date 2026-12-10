# Schegge che cadono a ogni colpo d'accetta sui pini (docs/gameplay.md -> "Suono del colpo").
# Ritagli da "Wood chips falling" di Throndronis (CC0, freesound.org/s/799519), con un guadagno fisso:
# niente loudnorm, che su clip così corti e secchi schiaccia la dinamica.
# Uso: python tools/audio/build_wood_chips.py <799519__throndronis__wood-chips-falling.wav> <cartella_uscita>
import subprocess, sys, re
src, out = sys.argv[1], sys.argv[2]
# NN della prova d'ascolto (schegge_NN) -> (inizio s, durata s); tenute le raffiche di tic sparsi,
# scartate quelle con un solo tic forte (sembrano un secondo colpo)
PICKS = {6: (6.11, 1.14), 7: (7.39, 1.11), 10: (10.87, 1.13), 12: (13.69, 0.76), 13: (14.48, 1.115), 14: (15.74, 0.96)}
TARGET, PEAK = -31.0, -1.5  # LUFS e picco massimo

def measure(start, dur, af):
    r = subprocess.run(['ffmpeg', '-ss', str(start), '-t', str(dur), '-i', src, '-af', af + ',ebur128=peak=sample',
                        '-f', 'null', '-'], capture_output=True, text=True).stderr
    i = float(re.findall(r'I:\s+(-?[\d.]+) LUFS', r)[-1])
    p = float(re.findall(r'Peak:\s+(-?[\d.]+) dBFS', r)[-1])
    return i, p

for nn, (start, dur) in PICKS.items():
    af = f'pan=mono|c0=0.5*c0+0.5*c1,afade=t=in:d=0.005,afade=t=out:st={dur - 0.25:.3f}:d=0.25'
    i, p = measure(start, dur, af)
    gain = min(TARGET - i, PEAK - p)
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-ss', str(start), '-t', str(dur), '-i', src, '-af',
                    f'{af},volume={gain:.2f}dB,aresample=44100', '-c:a', 'libvorbis', '-q:a', '6',
                    f'{out}/debris_wood_{nn:02d}.ogg'], check=True)
    print(f'{nn:02d}: I={i:.1f} picco={p:.1f} guadagno={gain:+.1f} dB')
