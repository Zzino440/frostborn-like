"""Pioggia e tuoni (2026-12-25, docs/world.md → «Pioggia»): un letto in cerchio e tre tuoni lontani.

Sorgenti: solo il pacchetto Darkworld Audio "Survival Effects [Free]" già scaricato (cascata, tubo che trabocca, tonfo d'acqua,
pietre che cadono) e il fuoco del focolare già nel progetto; nessuna registrazione di pioggia o di tuono vera. Da ascoltare:
montati con le misure (spettro, livello, cresta), non ancora a orecchio.
  letto = scroscio lontano (cascata rialzata) + acqua vicina (tubo rialzato) + gocce sparse sulle foglie, una per una
  tuono = pietre che cadono abbassate di un'ottava e mezza, a ondate, dentro una valle (coda di rumore che si scurisce)
Uso: python tools/audio/build_rain_sounds.py [rain] [thunder]
"""
import sys

import numpy as np

from sound_kit import ROOT, SR, curve, fade, fx, gain, loop, own, save, save_loop, warm

D = "C:/Users/Zzino/Downloads/Game Dev/free sounds/Darkworld Audio - Survival Effects [Free]/Environment/"
OUT = ROOT / "assets/third_party/darkworld/rain"
LONG = 44.0                                    # secondi di letto: due giri della cascata non cadono mai uguali
dice = np.random.default_rng(12)


def rms(x):
    return float(np.sqrt(np.mean(x ** 2)))


def level_to(x, db):
    return x * gain(db) / (rms(x) + 1e-9)


def sheet(path, starts, st, af, total):
    """Un velo continuo: più punti della stessa registrazione uno sopra l'altro, così non si riconosce nessun gorgoglio."""
    out = np.zeros(int(total * SR), np.float32)
    for start in starts:
        x = own(path, st=st, af=af)
        x = np.roll(x, -int(start * SR))
        out += np.resize(x, len(out))
    return out / np.sqrt(len(starts))


def drops(total, rate, bank_):
    """Gocce sulle foglie: scatti cortissimi, ognuno con altezza, forza e lato suoi. Stereo."""
    out = np.zeros((int(total * SR) + SR, 2), np.float32)
    for at in np.sort(dice.uniform(0, total, int(total * rate))):
        bit = bank_[dice.integers(len(bank_))]
        ratio = 2 ** (dice.uniform(-5, 7) / 12)
        n = int(len(bit) / ratio)
        bit = np.interp(np.arange(n) * ratio, np.arange(len(bit)), bit).astype(np.float32)
        loud = gain(-dice.exponential(7.0))    # poche forti, tante appena
        side = dice.uniform(0.15, 0.85)
        i = int(at * SR)
        out[i:i + n, 0] += bit * loud * np.cos(side * np.pi / 2)
        out[i:i + n, 1] += bit * loud * np.sin(side * np.pi / 2)
    return out[:int(total * SR)]


def clicks():
    """Attacchi secchi presi dal tonfo d'acqua e dallo scoppiettio: 8–26 ms, passa-alto."""
    bits = []
    for x, count in [(own(D + "WaterSplash1.wav", af="highpass=f=1500"), 14), (own(D + "WaterSplash2.wav", af="highpass=f=1500"), 14),
                     (own("third_party/freesound/hearth/hearth_fire_loop.ogg", 0, 20, af="highpass=f=1800"), 30)]:
        hop = 256
        e = np.sqrt(np.mean(x[:len(x) // hop * hop].reshape(-1, hop) ** 2, 1)) + 1e-9
        rise = np.log(e[1:] / e[:-1])
        for k in np.argsort(-rise * np.sqrt(e[1:] / e.max()))[:count]:
            n = int(dice.uniform(0.008, 0.026) * SR)
            bit = x[(k + 1) * hop - 64:(k + 1) * hop - 64 + n].copy()
            if len(bit) < n or np.abs(bit).max() < 1e-5:
                continue
            bit *= np.exp(-np.arange(n) / (n * 0.28)) * np.minimum(np.arange(n) / 24, 1)
            bits.append(bit / np.abs(bit).max())
    return bits


def rain():
    total = LONG + 6.0
    far = [sheet(D + "FastWaterfallStreamLoop.wav", s, 4, "highpass=f=420,highpass=f=420,lowpass=f=7000", total) for s in [(0, 9.3, 17.1), (4.7, 13.9, 21.6)]]
    near = [sheet(D + "OverflowingWaterPipeLoop.wav", s, 7, "highpass=f=1500,highpass=f=1500,lowpass=f=12000", total) for s in [(1.3, 12.2), (6.8, 18.4)]]
    bed = np.stack([level_to(far[i], -25) + level_to(near[i], -31) for i in (0, 1)], 1)
    leaves = level_to(drops(total, 46, clicks()), -33)
    x = bed + leaves
    beat = np.arange(0, total + 3, 3.0)
    slow = np.interp(np.arange(len(x)) / SR, beat, dice.uniform(-1.4, 1.4, len(beat)))
    x = x * gain(1.0) ** slow[:, None]         # uno scroscio che respira appena, a ondate di qualche secondo
    save_loop(loop(x.astype(np.float32), 6.0), OUT / "amb_rain_loop.ogg", rms=-25.0, q=4, note="letto di pioggia")


def valley(seconds, dark):
    """Coda di una valle: rumore che si spegne e si scurisce."""
    n = int(seconds * SR)
    noise = dice.standard_normal(n).astype(np.float32)
    out = np.zeros(n, np.float32)
    for low, high, life in [(30, 120, 1.0), (120, 300, 0.7), (300, 800, 0.38), (800, 2200, 0.16)]:
        band = fx(noise, f"highpass=f={low},lowpass=f={high}")[:n]
        out += level_to(band, -20) * np.exp(-np.arange(n) / SR / (seconds * life * 0.3)) * (high ** -dark) * 30
    out[-n // 6:] *= np.linspace(1, 0, len(out[-n // 6:])) ** 2
    out[:int(0.02 * SR)] *= np.linspace(0, 1, int(0.02 * SR))
    return out


def thunder(name, hits, rolls, seconds, dark, lufs):
    """`hits` = (secondo, pietre, semitoni, dB); `rolls` = come rotola: lo schianto, poi ondate sempre più basse (secondi, dB)."""
    x = np.zeros(int(seconds * SR), np.float32)
    for at, file, st, db in hits:
        s = own(D + file, st=st, af="highpass=f=28,lowpass=f=1400")
        s = fade(level_to(s, -20), 0.03, 0.4) * gain(db)
        i = int(at * SR)
        x[i:i + len(s)] += s[:len(x) - i]
    x = curve(x, rolls)
    room = valley(3.2, dark)
    n = len(x) + len(room)
    wet = np.fft.irfft(np.fft.rfft(x, n) * np.fft.rfft(room, n), n)[:len(x)].astype(np.float32)
    y = level_to(wet, -20) + level_to(x, -24)
    y = curve(warm(fx(y, "highpass=f=32"), 0.5, 140, 1400), [(0, 0), (seconds * 0.45, 0), (seconds, -20)])
    save(y, OUT / name, lufs=lufs, q=5, lead=None, tail=None, end=2.0, note="tuono lontano")


if __name__ == "__main__":
    which = sys.argv[1:] or ["rain", "thunder"]
    if "rain" in which:
        rain()
    if "thunder" in which:
        stones = [(0.0, "Rockfall3.wav", -17, 0), (0.3, "Rockfall1.wav", -19, -2), (2.2, "Rockfall2.wav", -19, -2), (4.4, "Rockfall3.wav", -22, -2)]
        thunder("amb_thunder_01.ogg", stones, [(0, -20), (0.35, -2), (0.6, 0), (1.3, -9), (1.9, -4), (2.9, -14), (3.5, -8), (5, -20), (5.8, -15), (8.5, -36)], 8.5, 0.5, -17)
        thunder("amb_thunder_02.ogg", stones[1:] + [(0.0, "Rockfall2.wav", -15, 0)], [(0, 0), (0.25, -1), (0.8, -11), (1.2, -5), (2.2, -16), (2.7, -11), (4.2, -24), (7, -40)], 7.0, 0.42, -16)
        thunder("amb_thunder_03.ogg", stones, [(0, -30), (1.2, -10), (1.7, -2), (2.3, -10), (2.9, 0), (4.1, -13), (4.8, -7), (6.4, -22), (7.1, -17), (9.5, -40)], 9.5, 0.6, -18)
