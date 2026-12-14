# Colpo sul manichino di prova (2026-12-14): pugno + legno a strati, con un filo di paglia.
# Scelti a orecchio dall'utente in prova_manichino (export_dummy_candidates.py): pugno 11-14, legno 11-15.
# La paglia l'ha lasciata a me: un filo sotto, perché il manichino è un sacco di paglia su un palo
# (il pugno da solo è «carne», che resta per i mostri).
import subprocess, os, numpy as np
G = "C:/Users/Zzino/Downloads/Game Dev"
K = G + "/kenney_impact-sounds/Audio"
D = G + "/free sounds/Darkworld Audio - Survival Effects [Free]"
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = ROOT + "/assets/third_party/darkworld/combat"
SR = 48000
WIN = 0.45
PUNCH = [D + f"/Combat/DesignedPunch{i}.wav" for i in (1, 2, 3, 4)]  # pugno 11-14
PLANK = [f"{K}/impactPlank_medium_{i:03d}.ogg" for i in range(5)]   # legno 11-15
STRAW = [D + "/Environment/GrassRip1.wav", D + "/Environment/GrassRip2.wav"]
PLANK_DB = -4    # legno sotto il pugno (RMS relativo)
STRAW_DB = -14   # paglia appena sotto, accorciata
STRAW_LEN = 0.22
VARIANTS = 8     # coppie pugno/legno tutte diverse: pugno n%4, legno n%5
PEAK_DB = -1.5   # come i colpi d'accetta e piccone già in gioco

def load(f):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", f, "-ac", "1", "-ar", str(SR), "-f", "f32le", "-"], capture_output=True).stdout
    return np.frombuffer(raw, np.float32)

def cut(x, length=WIN):
    hop = 240; n = len(x) // hop
    db = 20 * np.log10(np.sqrt(np.mean(x[:n * hop].reshape(n, hop) ** 2, 1)) + 1e-9)
    s = max(0, int(np.argmax(db > db.max() - 25)) * hop - int(0.01 * SR))
    seg = np.zeros(int(length * SR), np.float32); part = x[s:s + len(seg)]; seg[:len(part)] = part
    return seg

def fade(seg, out_s):
    fi = int(0.005 * SR); fo = int(out_s * SR)
    seg[:fi] *= np.linspace(0, 1, fi); seg[-fo:] *= np.linspace(1, 0, fo)
    return seg

def rms(x): return np.sqrt(np.mean(x ** 2)) + 1e-9

punches = [cut(load(f)) for f in PUNCH]
planks = [cut(load(f)) for f in PLANK]
straws = []
for f in STRAW:
    s = fade(cut(load(f), STRAW_LEN), 0.12)
    st = np.zeros(int(WIN * SR), np.float32); st[:len(s)] = s; straws.append(st)

os.makedirs(OUT, exist_ok=True)
for n in range(VARIANTS):
    p, w, s = punches[n % 4], planks[n % 5], straws[n % 2]
    mix = p + w * (rms(p) / rms(w) * 10 ** (PLANK_DB / 20)) + s * (rms(p) / rms(s) * 10 ** (STRAW_DB / 20))
    mix = fade(mix, 0.15)
    mix *= 10 ** (PEAK_DB / 20) / np.abs(mix).max()
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-",
                    "-ar", "44100", "-c:a", "libvorbis", "-q:a", "6", f"{OUT}/hit_dummy_{n + 1:02d}.ogg"],
                   input=mix.astype(np.float32).tobytes(), check=True)
    print(f"hit_dummy_{n + 1:02d}: {os.path.basename(PUNCH[n % 4])} + {os.path.basename(PLANK[n % 5])} + {os.path.basename(STRAW[n % 2])}")
