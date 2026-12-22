"""Suoni dei tumuli fatti da zero (docs/dungeon.md → «Suoni»): letto cupo in loop, gocce, fischio dell'ascia, fuoco che si
accende, pietra che gira. Uso: python3 tools/audio/barrow_sounds.py <cartella>  (servono numpy e ffmpeg)
"""
import subprocess
import sys

import numpy as np

RATE = 44100
rng = np.random.default_rng(7)
out = sys.argv[1]


def band(noise, low, high):
    """Rumore filtrato fra due frequenze (via FFT, bordi morbidi)."""
    spectrum = np.fft.rfft(noise)
    f = np.fft.rfftfreq(len(noise), 1 / RATE)
    gain = 1 / (1 + (low / np.maximum(f, 1e-3)) ** 4) / (1 + (f / high) ** 4)
    return np.fft.irfft(spectrum * gain, len(noise))


def swept(seconds, centers, width=0.6):
    """Rumore la cui banda si sposta: `centers` = (tempo 0–1, Hz)."""
    n = int(seconds * RATE)
    t = np.linspace(0, 1, n)
    x = rng.standard_normal(n)
    freq = np.interp(t, *zip(*centers))
    low = high = 0.0
    y = np.empty(n)
    for i in range(n):      # filtro a stato variabile, banda passante che segue `freq`
        f = 2 * np.sin(np.pi * freq[i] / RATE)
        low += f * high
        band_out = x[i] - low - width * high
        high += f * band_out
        y[i] = high
    return y


def save(name, samples, peak=0.7, quality="3"):
    samples = samples / np.abs(samples).max() * peak
    raw = (samples * 32767).astype("<i2").tobytes()
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "s16le", "-ar", str(RATE), "-ac", "1", "-i", "-", "-c:a", "libvorbis", "-q:a", quality,
                    f"{out}/{name}.ogg"], input=raw, check=True)


def env(n, attack, release, power=2.0):
    t = np.arange(n) / RATE
    return np.minimum(t / attack, 1.0) * np.clip((n / RATE - t) / release, 0, 1) ** power


# fischio dell'ascia: sale e scende
w = swept(0.62, ((0, 180), (0.45, 720), (1, 160)), 0.5)
save("barrow_axe_whoosh", w * np.sin(np.linspace(0, np.pi, len(w))) ** 2.2, 0.75)

# fuoco che prende: soffio basso che si apre
w = swept(1.1, ((0, 120), (0.15, 900), (1, 260)), 0.9)
crackle = np.zeros(len(w))
for at in rng.uniform(0.12, 1.0, 26):
    i = int(at * RATE)
    k = min(180, len(w) - i)
    crackle[i:i + k] += rng.standard_normal(k) * np.exp(-np.arange(k) / 30) * rng.uniform(0.3, 1.2)
save("barrow_ignite", w * env(len(w), 0.03, 1.05, 2.4) + crackle * 0.5 * env(len(w), 0.1, 0.9), 0.75)

# pietra che striscia: rugginio basso con scatti
n = int(2.2 * RATE)
steps = np.interp(np.arange(n) / RATE, np.arange(0, 2.4, 0.045), rng.uniform(0.25, 1.0, len(np.arange(0, 2.4, 0.045))))
grit = band(rng.standard_normal(n), 60, 420) * 1.2 + band(rng.standard_normal(n), 900, 3200) * 0.22 * steps
save("barrow_stone_grind", grit * steps * env(n, 0.12, 0.5, 1.2), 0.8)

# tonfo di una lastra: colpo grave con la stanza dietro
n = int(1.8 * RATE)
t = np.arange(n) / RATE
thud = np.sin(2 * np.pi * (46 * t + 14 * (1 - np.exp(-t * 18)))) * np.exp(-t * 5.5)
hit = band(rng.standard_normal(n), 90, 1400) * np.exp(-t * 22) * 2.2
tail = band(rng.standard_normal(n), 50, 260) * np.exp(-t * 3.2) * 0.7
save("barrow_slab_fall", thud + hit + tail, 0.9)

# lastra che cede sotto il piede
n = int(0.28 * RATE)
t = np.arange(n) / RATE
save("barrow_plate_click", band(rng.standard_normal(n), 300, 2600) * (np.exp(-t * 90) + 0.6 * np.exp(-np.abs(t - 0.075) * 160)) + np.sin(2 * np.pi * 95 * t) * np.exp(-t * 30) * 0.5, 0.7)

# gocce, con l'eco della stanza
for k, (tone, gap) in enumerate(((920, 0.21), (1180, 0.27), (760, 0.24))):
    n = int(1.6 * RATE)
    t = np.arange(n) / RATE
    drop = np.sin(2 * np.pi * (tone * t + 260 * (1 - np.exp(-t * 26)) / 26 * 4)) * np.exp(-t * 34)
    wet = drop.copy()
    for e in range(1, 6):
        shift = int(gap * e * RATE * (1 + 0.07 * e))
        if shift < n:
            wet[shift:] += drop[:n - shift] * 0.42 ** e
    save(f"barrow_drip_{k + 1:02d}", wet, 0.4)

# corno lontano: il re che si alza
n = int(3.4 * RATE)
t = np.arange(n) / RATE
pitch = 87.3 * (1 + 0.012 * np.minimum(t / 0.5, 1)) + 0.7 * np.sin(2 * np.pi * 4.6 * t) * np.clip(t - 0.8, 0, 1)
phase = 2 * np.pi * np.cumsum(pitch) / RATE
horn = sum(np.sin(phase * h) * a for h, a in ((1, 1.0), (2, 0.75), (3, 0.5), (4, 0.3), (5, 0.2), (6, 0.1), (7, 0.07)))
swell = np.interp(t, (0, 0.35, 1.6, 2.4, 3.4), (0, 0.7, 1.0, 0.75, 0))
horn = np.tanh(horn * 0.6) * swell + band(rng.standard_normal(n), 200, 900) * swell * 0.12
echo = np.zeros(n)
for shift, gain in ((0.19, 0.35), (0.37, 0.24), (0.61, 0.15)):
    k = int(shift * RATE)
    echo[k:] += horn[:n - k] * gain
save("barrow_king_horn", horn + echo, 0.8)

# letto cupo, 16 s senza giunta: due note basse che battono e aria che si muove
n = 16 * RATE
t = np.arange(n) / RATE
hum = sum(np.sin(2 * np.pi * f * t + p) * a * (1 + 0.35 * np.sin(2 * np.pi * b * t + p))
          for f, a, p, b in ((55, 0.5, 0, 1 / 16), (55.0625 * 1.5, 0.24, 1.1, 2 / 16), (110.125, 0.14, 2.0, 3 / 16), (41.25, 0.4, 0.6, 1 / 8)))
air = band(rng.standard_normal(n), 110, 520) * (0.55 + 0.45 * np.sin(2 * np.pi * t / 8 + 0.7)) * 0.9
save("barrow_bed_loop", hum + air, 0.5)
