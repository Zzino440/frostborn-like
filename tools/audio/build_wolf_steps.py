# Passi del lupo (Enemy.run_step_times / walk_step_times, EnemyData.step_sound): un suono per tutti i terreni.
# Sorgente: Freesound 628400 «Animal footsteps on dry leaves» (melle_teich, CC0), anteprima HQ, tagliata con
# export_steps.py in prova_lupo_passi/. L'utente ha lasciato scegliere (2026-12-16): colpo entro 30 ms, picco nella
# fascia media (-19/-14 dB), timbro vicino alla mediana (7,7 kHz), un solo appoggio netto (né scricchiolio lungo né
# clic) → passi 12, 14, 34, 37. Finestra 0,3 s (galoppo: un appoggio ogni ~0,3 s), stesso RMS (pezzi corti: niente
# loudnorm, ebur128 sotto 0,4 s non è affidabile).
# Uso: python tools/audio/build_wolf_steps.py
import subprocess, numpy as np
SRC = "C:/Users/Zzino/Downloads/Game Dev/free sounds/wolf/628400_animal_footsteps_dry_leaves-hq.ogg"
OUT = "assets/third_party/freesound/wolf/wolf_step_%02d.ogg"
SR = 44100
LEN = 0.3
RMS_DB = -29.0   # crest dei pezzi 24–27 dB: a -24 il picco andava oltre -1 dBFS e veniva tagliato
STARTS = {12: 12.06, 14: 13.46, 34: 39.35, 37: 41.40}   # inizio del passo (export_steps.py, già -20 ms)

for k, start in enumerate(STARTS.values(), 1):
    x = np.frombuffer(subprocess.run(["ffmpeg", "-v", "error", "-ss", f"{start:.3f}", "-t", f"{LEN}", "-i", SRC,
                                      "-ac", "1", "-ar", str(SR), "-f", "f32le", "-"], capture_output=True).stdout,
                      np.float32).copy()
    n = len(x)
    fade_in, fade_out = int(0.005 * SR), int(0.12 * SR)
    x[:fade_in] *= np.linspace(0, 1, fade_in)
    x[n - fade_out:] *= np.linspace(1, 0, fade_out)
    x *= 10 ** (RMS_DB / 20) / np.sqrt(np.mean(x ** 2))
    x = np.clip(x, -0.89, 0.89)   # tetto -1 dBFS
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-",
                    "-c:a", "libvorbis", "-q:a", "6", OUT % k], input=x.tobytes(), check=True)
    print(f"{OUT % k}: picco {20 * np.log10(np.abs(x).max()):.1f} dBFS")
