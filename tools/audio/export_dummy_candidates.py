# Candidati numerati per il colpo sul manichino di prova, da scegliere a orecchio.
# Fonti: Kenney Impact Sounds (CC0) e Darkworld Audio Survival Effects (uso commerciale senza attribuzione), in Downloads.
# Famiglie: a_sacco (colpo sordo), b_pugno (colpo sul corpo), c_legno (palo), d_paglia (sacco o pugno + fruscio di paglia a strati).
import subprocess, os, numpy as np
G = "C:/Users/Zzino/Downloads/Game Dev"
K = G + "/kenney_impact-sounds/Audio"
D = G + "/free sounds/Darkworld Audio - Survival Effects [Free]"
OUT = G + "/prova_manichino"
SR = 48000
WIN = 0.45
STRAW_DB = -10  # fruscio di paglia sotto il colpo (RMS relativo)

def k(name, idx): return [f"{K}/{name}_{i:03d}.ogg" for i in idx]

FAMILIES = {
    "a_sacco": k("impactSoft_heavy", range(5)) + k("impactSoft_medium", range(5)),
    "b_pugno": k("impactPunch_heavy", range(5)) + k("impactPunch_medium", range(5))
               + [D + f"/Combat/DesignedPunch{i}.wav" for i in (1, 2, 3, 4)],
    "c_legno": k("impactWood_heavy", range(5)) + k("impactWood_medium", range(5)) + k("impactPlank_medium", range(5)),
}
LAYERED = k("impactSoft_heavy", range(5)) + k("impactPunch_heavy", range(5))
STRAW = [D + "/Environment/GrassRip1.wav", D + "/Environment/GrassRip2.wav"]

def load(f):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", f, "-ac", "1", "-ar", str(SR), "-f", "f32le", "-"], capture_output=True).stdout
    return np.frombuffer(raw, np.float32)

def onset(x):
    hop = 240; n = len(x) // hop
    db = 20 * np.log10(np.sqrt(np.mean(x[:n * hop].reshape(n, hop) ** 2, 1)) + 1e-9)
    return max(0, int(np.argmax(db > db.max() - 25)) * hop - int(0.01 * SR))

def cut(x):
    s = onset(x); seg = np.zeros(int(WIN * SR), np.float32)
    part = x[s:s + len(seg)]; seg[:len(part)] = part
    return s, seg

def fade(seg):
    fi = int(0.005 * SR); fo = int(0.15 * SR)
    seg[:fi] *= np.linspace(0, 1, fi); seg[-fo:] *= np.linspace(1, 0, fo)
    return seg

def rms(x): return np.sqrt(np.mean(x ** 2)) + 1e-9

def write(seg, path):
    seg = seg * (10 ** (-20 / 20) / rms(seg))
    pk = np.abs(seg).max()
    if pk > 0.89: seg = seg * (0.89 / pk)
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-",
                    "-ar", "44100", "-c:a", "libvorbis", "-q:a", "6", path], input=seg.astype(np.float32).tobytes(), check=True)

for fam, files in FAMILIES.items():
    os.makedirs(f"{OUT}/{fam}", exist_ok=True); lines = []
    for n, f in enumerate(files, 1):
        s, seg = cut(load(f))
        write(fade(seg), f"{OUT}/{fam}/{fam[2:]}_{n:02d}.ogg")
        lines.append(f"{n:02d}\t{os.path.basename(f)}\t{s / SR:.3f}")
    open(f"{OUT}/{fam}/_sorgenti.txt", "w").write("\n".join(lines) + "\n")
    print(fam, len(files))

straws = [cut(load(f))[1] for f in STRAW]
os.makedirs(f"{OUT}/d_paglia", exist_ok=True); lines = []
for n, f in enumerate(LAYERED, 1):
    s, hit = cut(load(f)); st = straws[n % 2]
    mix = hit + st * (rms(hit) / rms(st) * 10 ** (STRAW_DB / 20))
    write(fade(mix), f"{OUT}/d_paglia/paglia_{n:02d}.ogg")
    lines.append(f"{n:02d}\t{os.path.basename(f)}\t{s / SR:.3f}\t+ {os.path.basename(STRAW[n % 2])} {STRAW_DB} dB")
open(f"{OUT}/d_paglia/_sorgenti.txt", "w").write("\n".join(lines) + "\n")
print("d_paglia", len(LAYERED))
