"""Cambi di sezione e tonalità di un brano, per scegliere i punti di partenza (MusicPlayer.start_points).

Uso: python -I tools/audio/music_sections.py <brano> [cartella_spezzoni]
Stampa, secondo per secondo, la novità (kernel di Foote su croma + bande di timbro, medie di 1 s, 0..1) e il volume
in dB, segna i picchi con «<== cambio», poi la tonalità stimata. Buoni punti: un picco di novità subito dopo una piccola
pausa di volume, non troppo vicino alla fine. Con cartella_spezzoni, ritaglia per ogni cambio uno spezzone di 17 s
(cambio al 5° secondo) da far sentire all'utente. Serve ffmpeg nel PATH e numpy (niente librosa: non è installato).
Usato per i brani della mappa del mondo (2026-12-17, docs/world.md).
"""
import os, subprocess, sys
import numpy as np

SR = 22050
NAMES = "A A# B C C# D D# E F F# G G#".split()  # classe 0 = La


def decode(path: str) -> np.ndarray:
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-ac", "1", "-ar", str(SR), "-f", "f32le", "-"],
                         capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.float32)


def chroma_of(S: np.ndarray, f: np.ndarray) -> np.ndarray:
    m = (f > 55) & (f < 2000)
    pc = np.round(12 * np.log2(f[m] / 440)).astype(int) % 12
    c = np.stack([(S[:, m][:, pc == k] ** 2).sum(1) for k in range(12)], 1)
    return c / (c.sum(1, keepdims=True) + 1e-12)


def pool(x: np.ndarray, w: int = 10) -> np.ndarray:  # medie su 1 s (passo 0,1 s)
    n = len(x) // w
    return x[: n * w].reshape(n, w, -1).mean(1)


def key_of(chroma: np.ndarray) -> list[str]:  # profili di Krumhansl
    c = chroma.mean(0)
    maj = np.array([6.35, 2.23, 3.48, 2.33, 4.38, 4.09, 2.52, 5.19, 2.39, 3.66, 2.29, 2.88])
    mi = np.array([6.33, 2.68, 3.52, 5.38, 2.60, 3.53, 2.54, 4.75, 3.98, 2.69, 3.34, 3.17])
    sc = sorted(((np.corrcoef(np.roll(p, k), c)[0, 1], f"{NAMES[k]} {name}")
                 for p, name in ((maj, "maggiore"), (mi, "minore")) for k in range(12)), reverse=True)
    return [f"{n} {v:.2f}" for v, n in sc[:3]]


def main() -> None:
    y = decode(sys.argv[1])
    N, H = 4096, 2205  # finestra, passo 0,1 s
    frames = np.lib.stride_tricks.sliding_window_view(y, N)[::H] * np.hanning(N)
    S = np.abs(np.fft.rfft(frames, axis=1))
    f = np.fft.rfftfreq(N, 1 / SR)
    chroma = chroma_of(S, f)
    edges = np.geomspace(40, 10000, 9)
    bands = np.stack([np.log((S[:, (f >= a) & (f < b)] ** 2).sum(1) + 1e-9)
                      for a, b in zip(edges[:-1], edges[1:])], 1)
    rms_db = 10 * np.log10((frames ** 2).mean(1) + 1e-12)

    F = np.hstack([pool(chroma) * 3, pool((bands - bands.mean(0)) / (bands.std(0) + 1e-9))])
    F = (F - F.mean(0)) / (F.std(0) + 1e-9)
    Fn = F / (np.linalg.norm(F, axis=1, keepdims=True) + 1e-9)
    ssm = Fn @ Fn.T
    L = 8  # kernel di 16 s
    sign = np.ones((2 * L, 2 * L)); sign[:L, L:] = sign[L:, :L] = -1
    kernel = np.outer(np.hanning(2 * L), np.hanning(2 * L)) * sign
    nov = np.zeros(len(F))
    for i in range(L, len(F) - L):
        nov[i] = (ssm[i - L:i + L, i - L:i + L] * kernel).sum()
    nov = np.maximum(nov, 0) / max(nov.max(), 1e-9)
    vol = pool(rms_db[:, None])[:, 0]

    cuts = []
    print("sec  novita  volume")
    for i in range(len(F)):
        peak = nov[i] > 0.25 and nov[i] == nov[max(0, i - 6):i + 7].max()
        if peak:
            cuts.append(i)
        print(f"{i:3d}  {nov[i]:.2f}  {vol[i]:6.1f}{'  <== cambio' if peak else ''}")
    print("cambi:", " ".join(map(str, cuts)))
    print("tonalità:", ", ".join(key_of(chroma)))

    if len(sys.argv) > 2:
        out = sys.argv[2]
        os.makedirs(out, exist_ok=True)
        for p in cuts:
            subprocess.run(["ffmpeg", "-v", "error", "-y", "-ss", str(max(p - 5, 0)), "-t", "17", "-i", sys.argv[1],
                            "-af", "afade=t=in:d=0.5,afade=t=out:st=15.5:d=1.5", "-c:a", "libvorbis", "-q:a", "5",
                            os.path.join(out, f"punto_{p:03d}s.ogg")], check=True)


if __name__ == "__main__":
    main()
