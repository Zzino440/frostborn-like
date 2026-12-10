"""Suoni d'ambiente della base: letto di vento in loop, raffiche e canti singoli di uccelli.

Uso: python tools/audio/build_ambience_base.py
Sorgenti (Freesound, fuori dal progetto) in SRC; uscita in assets/third_party/freesound/ambience/.
"""
import subprocess
from pathlib import Path

import numpy as np

SRC = Path("C:/Users/Zzino/Downloads/Game Dev")
OUT = Path(__file__).resolve().parents[2] / "assets/third_party/freesound/ambience"
SR = 44100

BED = SRC / "wind/880224__newlocknew__winddsgn_pine-birch-forest-noisedelicateless-foliage.wav"
GUSTS = SRC / "folate/829004__brunoauzet__gusts-on-coniferous-tree-2.wav"
BIRDS = SRC / "uccelli/853112__hoshisato__birdsong-with-blackcap-nightingale-robin-chaffinch-and-woodland-birds-ambience.flac"

# Letto: tratto piatto della registrazione, chiuso in loop con dissolvenza incrociata.
BED_START, BED_LEN, BED_XFADE = 30.0, 96.0, 8.0
# Raffiche: (inizio, fine) in secondi; entrata 2,5 s, uscita 3,5 s.
GUST_CUTS = [(1.0, 17.0), (17.0, 28.5), (45.5, 58.0), (103.5, 119.5)]
# Uccelli: (inizio, fine) di ogni canto, dall'inviluppo sopra 1,5 kHz.
BIRD_CUTS = [
    (1.25, 3.30), (13.75, 17.70), (18.90, 21.25), (26.05, 29.60), (33.60, 37.75),
    (42.60, 49.60), (50.25, 52.65), (54.70, 60.45), (60.90, 63.05), (64.70, 69.65),
    (70.60, 73.60), (75.00, 77.35), (81.30, 85.15), (92.65, 96.95),
]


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


OUT.mkdir(parents=True, exist_ok=True)

# Letto: la coda entra sotto la testa (stessa potenza), così l'ultimo campione continua nel primo.
x = load(BED, BED_START, BED_LEN + BED_XFADE, 2, "highpass=f=70")
n, k = int(BED_LEN * SR), int(BED_XFADE * SR)
t = np.linspace(0, np.pi / 2, k)[:, None]
loop = x[:n].copy()
loop[:k] = x[:k] * np.sin(t) + x[n:n + k] * np.cos(t)
# Guadagno fisso (non loudnorm, che varia nel tempo e sporcherebbe la giunta): RMS a -26 dB.
save(loop, "amb_wind_pine_loop.ogg", "volume=%.1fdB" % (-26 - 10 * np.log10((loop ** 2).mean())))

for i, (a, b) in enumerate(GUST_CUTS, 1):
    g = fade(load(GUSTS, a, b - a, 2, "highpass=f=70"), 2.5, 3.5)
    save(g, "amb_gust_%02d.ogg" % i, "volume=%.1fdB" % (-6 - 20 * np.log10(np.abs(g).max())))

for i, (a, b) in enumerate(BIRD_CUTS, 1):
    v = fade(load(BIRDS, a - 0.15, b - a + 0.5, 1, "highpass=f=1500,highpass=f=1500"), 0.08, 0.3)
    save(v, "amb_bird_%02d.ogg" % i, "volume=%.1fdB" % (-3 - 20 * np.log10(np.abs(v).max())))
