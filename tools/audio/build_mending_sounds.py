"""Suono della mola del banco delle riparazioni (docs/gameplay.md → «Usura e riparazione»).

Uso: AUDIO_SRC=<cartella delle sorgenti> python tools/audio/build_mending_sounds.py

Un suono solo, lungo come il gesto di mending_bench.gd: la ruota parte, tocca la lama a 0,7 e 1,6 s (SPARKS_AT), rallenta e si ferma a
3,4 s (WORK). Se là cambiano giri o tempi, qui si cambiano `speed` e `TOUCHES`.
Versione B di tre fatte ascoltare il 2026-12-28 («vedi tu», l'utente): il legno la lega al banco e la lama si riconosce subito.
Scartate: A, macina e coltello vero; C, macina e raschio continuo (la lattina di 559997).
"""
from sound_kit import *

SECONDS, TURNS, TOUCHES = 3.5, 1.1, (0.7, 1.6)
N = int(SECONDS * SR)
t = np.arange(N) / SR


def smooth(a, b):
    u = np.clip((t - a) / (b - a), 0, 1)
    return u * u * (3 - 2 * u)


speed = smooth(0.0, 0.4) * (1 - smooth(2.1, 3.4))
turn = np.cumsum(TURNS * speed) / SR


def even(x, slope=-4.0):
    """Energia per sesto d'ottava riportata a una discesa regolare (dB per ottava): via il rombo della registrazione."""
    F, f = np.fft.rfft(x), np.fft.rfftfreq(len(x), 1 / SR)
    edges = np.array([120 * 2 ** (i / 6) for i in range(35)])
    mid = np.sqrt(edges[:-1] * edges[1:])
    power = np.array([10 * np.log10((np.abs(F[(f >= a) & (f < b)]) ** 2).mean() + 1e-15) for a, b in zip(edges, edges[1:])])
    change = slope * np.log2(mid / mid[0]) - power
    change = np.clip(change - np.median(change), -40, 8)
    return np.fft.irfft(F * 10 ** (np.interp(np.log2(f + 1), np.log2(mid), change) / 20), len(x)).astype(np.float32)


def same(x):
    """Stesso livello medio per tutti gli strati: i dB di `place` valgono fra loro."""
    return x / (np.sqrt(np.mean(x[np.abs(x) > 1e-4] ** 2)) + 1e-9) * 0.1


def spin(x, wobble):
    """Segue la ruota: altezza e volume con la velocità, un respiro a ogni giro (la pietra non è mai tonda)."""
    x = bend(x, [(0, -6), (0.4, 0), (2.1, 0), (2.8, -3), (3.5, -9)])[:N]
    x = np.pad(x, (0, N - len(x)))
    return fade(x * speed ** 0.7 * 10 ** (-wobble * (0.5 + 0.5 * np.cos(2 * np.pi * turn)) / 20), 0.03, 0.15)


def blade(start, length, st, keep):
    x = same(head(rec(126488, start, length, st, af="highpass=f=220,lowpass=f=9000"), length, 18))
    return fade(x[:int(keep * SR)], 0.05, 0.22)


wood = same(rec(715478, 4, 6, af="highpass=f=130,lowpass=f=6000"))
stone = same(even(rec(430589, 40, 6, af="highpass=f=140,lowpass=f=6500")))
x = place([(spin(wood, 3), 0, -1), (spin(stone[SR:], 4), 0, -9),
           (blade(0.1, 0.85, -2, 0.75), TOUCHES[0], 1), (blade(4.25, 0.9, -3, 0.8), TOUCHES[1], 2)], SECONDS, 0.3)
save(room(x, "bosco", -17), FS / "mending/grindstone_turn.ogg", -19, "ruota di legno e macina che girano, la lama passata due volte sulla cote",
     lead=None, end=0.25)
licence(FS / "mending", "tools/audio/build_mending_sounds.py", when="2026-12-28")
