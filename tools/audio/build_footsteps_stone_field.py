# Passi della Pietraia (docs/gameplay.md -> "Passi"): ghiaia e roccia dallo stesso autore e dagli stessi scarponi, così
# passando dalla ghiaia alla roccia cambia solo il materiale (scelta dell'utente del 2026-12-18, prove A + D).
#   ghiaia: "Footsteps_Mountain_Boots_Gravel_Mono" di Nox_Sound (CC0, freesound.org/s/556002)
#   roccia: "Footsteps_Mountain_Boots_Rock_Walk_Sequence_Mono" di Nox_Sound (CC0, freesound.org/s/558472)
# Anteprime -hq (mp3) scaricate con tools/audio/freesound.py preview. Stessa ricetta dell'erba (build_footsteps_grass.py):
# 0,5 s da 20 ms prima dell'attacco, sfumatura dagli 0,3 s, guadagno fisso a -20 LUFS con picco al massimo -1,5 dB.
# Uso: python tools/audio/build_footsteps_stone_field.py <556002...mp3> <558472...mp3> <cartella_uscita>
#
# Scelti da Claude (l'utente ha scelto le registrazioni, non i passi), NN = passo_NN di export_steps.py -> attacco in s.
# Criteri: un solo colpo (secondo colpo almeno 14 dB sotto), picco entro 0,07 s, timbro medio.
# Ghiaia: solo il tratto 38-52 s (prima la camminata è più leggera, con colpi doppi e picchi in ritardo); scartati
# 15, 16, 19, 21, troppo brillanti (centroide 6-7,5 kHz contro 3,5-5,3 degli altri).
# Roccia: scartati 01 (inizio del file), 03, 17 (doppi), 06, 13, 14 (coda con secondo colpo), 19 (sordo, 1,7 kHz); tolto poi 09: ebur128 lo misurava 14 dB sotto e il guadagno lo portava 6 dB sopra gli altri (media -18 dB).
import subprocess, sys, re
gravel_src, rock_src, out = sys.argv[1], sys.argv[2], sys.argv[3]
SETS = {
    'gravel': (gravel_src, {14: 38.73, 17: 42.45, 18: 43.51, 20: 45.98, 22: 48.50, 23: 49.62, 24: 50.73, 25: 51.75}),
    'rock': (rock_src, {2: 1.86, 4: 3.74, 5: 4.70, 7: 6.49, 8: 7.45, 11: 10.27, 12: 11.25, 15: 14.08, 16: 15.07}),
}
DUR, TARGET, PEAK = 0.5, -20.0, -1.5  # s, LUFS, picco massimo
AF = 'afade=t=in:d=0.005,afade=t=out:st=0.3:d=0.2'


def measure(src, start):
    r = subprocess.run(['ffmpeg', '-ss', str(start), '-t', str(DUR), '-i', src, '-ac', '1',
                        '-af', AF + ',ebur128=peak=sample', '-f', 'null', '-'], capture_output=True, text=True).stderr
    return float(re.findall(r'I:\s+(-?[\d.]+) LUFS', r)[-1]), float(re.findall(r'Peak:\s+(-?[\d.]+) dBFS', r)[-1])


for material, (src, picks) in SETS.items():
    for nn, onset in picks.items():
        start = onset - 0.02
        i, p = measure(src, start)
        gain = min(TARGET - i, PEAK - p)
        subprocess.run(['ffmpeg', '-v', 'error', '-y', '-ss', f'{start:.3f}', '-t', str(DUR), '-i', src, '-ac', '1',
                        '-af', f'{AF},volume={gain:.2f}dB,aresample=44100', '-c:a', 'libvorbis', '-q:a', '6',
                        f'{out}/footstep_{material}_{nn:02d}.ogg'], check=True)
        print(f'{material} {nn:02d}: I={i:.1f} picco={p:.1f} guadagno={gain:+.1f} dB')
