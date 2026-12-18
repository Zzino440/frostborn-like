"""Suoni d'ambiente della Pietraia: letto di vento aperto in loop, raffiche, corvi e sassi che rotolano (strato «versi»).

Uso: python tools/audio/build_ambience_stone_field.py
Sorgenti (Freesound, CC0, fuori dal progetto) in SRC: anteprime scaricate con tools/audio/freesound.py e scelte a orecchio
dall'utente il 2026-12-18 (letto A1, raffiche B2, corvi C1 e C5); sassi da due registrazioni già scaricate.
Uscita in assets/third_party/freesound/ambience/. Stampo: tools/audio/build_ambience_base.py.
"""
import subprocess
from pathlib import Path

import numpy as np

SRC = Path("C:/Users/Zzino/Downloads/Game Dev")
OUT = Path(__file__).resolve().parents[2] / "assets/third_party/freesound/ambience"
SR = 44100

BED = SRC / "pietraia/725630__nicotep__Larrun_Mountains_MedWind.mp3"
GUSTS = SRC / "pietraia/760238__jackstraton__Wind-Gusts-Cold-Big-2.mp3"
RAVENS = [SRC / "pietraia/519591__Nivatius__Common-Raven---Yellowstone-National-Park.mp3",
          SRC / "pietraia/790261__EcosuMaia__EcosuMaia---Corvo-Imperiale-09-09.mp3"]
PEBBLES = SRC / "free sounds/738786__cheatinsloth__rocks-skittering.wav"
SLIDE = SRC / "free sounds/655368__21100495__rock-slide.wav"

# Letto: il tratto più piatto della registrazione (±2 dB), chiuso in loop con dissolvenza incrociata.
BED_START, BED_LEN, BED_XFADE = 10.0, 96.0, 8.0
# Raffiche: da valle a valle dell'inviluppo (finestre di 0,25 s); entrata 2,5 s, uscita 3,5 s.
GUST_CUTS = [(1.2, 15.0), (15.0, 29.0), (29.0, 41.5), (47.8, 61.2), (64.0, 77.5)]
# Corvi: gruppi di gracchi dall'inviluppo sopra 300 Hz (sorgente, inizio, fine).
RAVEN_CUTS = [(0, 3.9, 6.0), (0, 6.6, 8.8), (0, 10.4, 12.0),
              (1, 0.7, 2.1), (1, 3.4, 3.7), (1, 6.6, 6.9), (1, 10.9, 12.4)]
# Sassi che rotolano: eventi brevi sopra 200 Hz; più una piccola frana.
PEBBLE_CUTS = [(2.75, 4.6), (5.2, 6.3), (7.1, 9.0), (14.95, 17.4), (36.45, 39.1), (49.95, 50.9), (58.45, 59.3)]
SLIDE_CUT = (1.9, 10.35)


def load(path: Path, start: float, dur: float, channels: int, af: str) -> np.ndarray:
    cmd = ["ffmpeg", "-v", "error", "-ss", str(start), "-t", str(dur), "-i", str(path),
           "-af", af, "-ac", str(channels), "-ar", str(SR), "-f", "f32le", "-"]
    raw = subprocess.run(cmd, capture_output=True, check=True).stdout
    return np.frombuffer(raw, dtype=np.float32).reshape(-1, channels).copy()


def save(x: np.ndarray, name: str, af: str) -> None:
    cmd = ["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", str(x.shape[1]),
           "-i", "-", "-af", af, "-ar", str(SR), "-c:a", "libvorbis", "-q:a", "5", str(OUT / name)]
    subprocess.run(cmd, input=x.astype(np.float32).tobytes(), check=True)
    print(name, "%.1f s" % (len(x) / SR))


def fade(x: np.ndarray, t_in: float, t_out: float) -> np.ndarray:
    a, b = int(t_in * SR), int(t_out * SR)
    x[:a] *= np.sin(np.linspace(0, np.pi / 2, a))[:, None] ** 2
    x[-b:] *= np.cos(np.linspace(0, np.pi / 2, b))[:, None] ** 2
    return x


def peak(x: np.ndarray, db: float) -> str:
    return "volume=%.1fdB" % (db - 20 * np.log10(np.abs(x).max()))


OUT.mkdir(parents=True, exist_ok=True)

# Letto: la coda entra sotto la testa (stessa potenza); guadagno fisso a RMS -26 dB (non loudnorm).
x = load(BED, BED_START, BED_LEN + BED_XFADE, 2, "highpass=f=70")
n, k = int(BED_LEN * SR), int(BED_XFADE * SR)
t = np.linspace(0, np.pi / 2, k)[:, None]
loop = x[:n].copy()
loop[:k] = x[:k] * np.sin(t) + x[n:n + k] * np.cos(t)
save(loop, "amb_wind_stone_loop.ogg", "volume=%.1fdB" % (-26 - 10 * np.log10((loop ** 2).mean())))

for i, (a, b) in enumerate(GUST_CUTS, 1):
    g = fade(load(GUSTS, a, b - a, 2, "highpass=f=70"), 2.5, 3.5)
    save(g, "amb_gust_stone_%02d.ogg" % i, peak(g, -6))

# Versi: mono (3D), 0,15 s prima e 0,35 s dopo, sfumati.
for i, (s, a, b) in enumerate(RAVEN_CUTS, 1):
    v = fade(load(RAVENS[s], a - 0.15, b - a + 0.5, 1, "highpass=f=300,highpass=f=300"), 0.05, 0.3)
    save(v, "amb_raven_%02d.ogg" % i, peak(v, -3))
for i, (a, b) in enumerate(PEBBLE_CUTS, 1):
    v = fade(load(PEBBLES, a - 0.15, b - a + 0.5, 1, "highpass=f=200"), 0.05, 0.3)
    save(v, "amb_pebbles_%02d.ogg" % i, peak(v, -3))
v = fade(load(SLIDE, SLIDE_CUT[0] - 0.15, SLIDE_CUT[1] - SLIDE_CUT[0] + 0.5, 1, "highpass=f=120"), 0.05, 0.8)
save(v, "amb_rockslide_01.ogg", peak(v, -3))
