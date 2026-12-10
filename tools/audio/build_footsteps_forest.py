# Passi sul sottobosco a strati (docs/gameplay.md -> "Passi"): sotto un passo sull'erba (tonfo e tempo giusti,
# assets/third_party/freesound/footstep_grass_NN.ogg), sopra uno scricchiolio corto di foglie e rametti a -5 dB
# da "Walking on dry leaves and twigs" di gabytoledosci (CC0, freesound.org/s/398267).
# Perché: quella registrazione è uno scricchiolio quasi continuo senza passi separati (nessun ritmo di passo);
# tagliata da sola dava passi corti, sottili e con il picco in ritardo.
# Uso: python tools/audio/build_footsteps_forest.py <398267__gabytoledosci__walking-on-dry-leaves-and-twigs.wav> <cartella_freesound>
import subprocess, sys, re
src, out = sys.argv[1], sys.argv[2]
GRASS = [6, 8, 27, 31, 32, 33, 51]  # senza 29: il suo secondo colpo a 0,25 s, con lo scricchiolio sopra, sposta il picco in ritardo
# attacchi (s) degli scricchiolii compatti: colpo entro 0,1 s e coda breve (scartati quelli che crescono fino a 0,2-0,35 s)
CRUNCH = [8.24, 9.17, 15.65, 18.83]
TARGET, PEAK = -26.0, -1.5  # volume medio e picco finale, dB (volumedetect: i clip sono sotto 0,4 s per ebur128)


def mix(grass, crunch, extra=''):
    return ['ffmpeg', '-y', '-i', f'{out}/footstep_grass_{grass:02d}.ogg', '-ss', f'{crunch:.3f}', '-t', '0.5',
            '-i', src, '-filter_complex',
            '[1:a]pan=mono|c0=0.5*c0+0.5*c1,aresample=44100,afade=t=in:d=0.005,afade=t=out:st=0.3:d=0.2,'
            'loudnorm=I=-20:TP=-3,volume=-5dB,adelay=10[c];[0:a][c]amix=inputs=2:normalize=0,aresample=44100' + extra]


for k, grass in enumerate(GRASS):
    crunch = CRUNCH[k % len(CRUNCH)]
    r = subprocess.run(mix(grass, crunch, ',volumedetect') + ['-f', 'null', '-'], capture_output=True, text=True).stderr
    mean = float(re.findall(r'mean_volume: (-?[\d.]+)', r)[-1]); peak = float(re.findall(r'max_volume: (-?[\d.]+)', r)[-1])
    gain = min(TARGET - mean, PEAK - peak)
    subprocess.run(mix(grass, crunch, f',volume={gain:.2f}dB') + ['-v', 'error', '-c:a', 'libvorbis', '-q:a', '6',
                   f'{out}/footstep_forest_{grass:02d}.ogg'], check=True)
    print(f'{grass:02d} + scricchiolio {crunch}: media={mean:.1f} picco={peak:.1f} guadagno={gain:+.1f} dB')
