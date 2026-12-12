# Candidati numerati per il suono della raccolta a mano (ramo, sasso), da scegliere a orecchio (poi build_pickup_sounds.py).
# Fonti: Darkworld Audio Survival Effects e i detriti già nel progetto.
import subprocess, sys, os, numpy as np
G = "C:/Users/Zzino/Downloads/Game Dev"
K = G + "/kenney_impact-sounds/Audio"
D = G + "/free sounds/Darkworld Audio - Survival Effects [Free]"
OUT = G + "/prova_raccolta"
SR = 48000

def k(name, idx): return [f"{K}/{name}_{i:03d}.ogg" for i in idx]

P = "Z:/Zzino/Projects/My Projects/frostborn-like/assets/third_party/freesound"
FAMILIES = {
    "a_ramo": (0.5, [D + f"/Environment/GrassRip{i}.wav" for i in (1, 2)]
               + [D + f"/Footsteps/FootstepsDryBeachTwigs{i}.wav" for i in (1, 2, 3, 4)]
               + [D + f"/Destruction/WoodSnap{i}.wav" for i in (1, 2, 3)] + [D + "/Tools/WoodMovement1.wav"]
               + [P + f"/debris_wood_{i}.ogg" for i in ("06", "10")]),
    "b_sasso": (0.5, [D + f"/Footsteps/FootstepsStoneDirt{i}.wav" for i in (1, 2, 3, 4)]
                + [D + f"/Footsteps/FootstepsWetGravelStones{i}.wav" for i in (1, 2)]
                + [D + f"/Environment/Gravelfall{i}.wav" for i in (1, 2)] + [D + f"/Environment/GrassRip{i}.wav" for i in (1,)]
                + [P + f"/debris_stone_{i}.ogg" for i in ("07", "10", "17")]),
}
MAX_PER_FILE = 2

def load(f):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", f, "-ac", "1", "-ar", str(SR), "-f", "f32le", "-"], capture_output=True).stdout
    return np.frombuffer(raw, np.float32)

def onsets(x):
    hop = 240; n = len(x) // hop
    db = 20 * np.log10(np.sqrt(np.mean(x[:n * hop].reshape(n, hop) ** 2, 1)) + 1e-9)
    thr = db.max() - 25; res = []; last = -1e9
    for i in range(1, n):
        if db[i] > thr and db[i] - db[i - 1] > 6 and (i - last) * hop / SR > 0.3:
            res.append(i * hop); last = i
    if not res:
        res = [int(np.argmax(db > thr)) * hop]
    return res

def write(seg, path):
    rms = np.sqrt(np.mean(seg ** 2)) + 1e-9
    seg = seg * (10 ** (-20 / 20) / rms)
    pk = np.abs(seg).max()
    if pk > 0.89: seg = seg * (0.89 / pk)
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-",
                    "-ar", "44100", "-c:a", "libvorbis", "-q:a", "6", path], input=seg.astype(np.float32).tobytes(), check=True)

for fam, (win, files) in FAMILIES.items():
    os.makedirs(f"{OUT}/{fam}", exist_ok=True)
    name = fam[2:]; n = 0; lines = []
    for f in files:
        x = load(f)
        for s in onsets(x)[:MAX_PER_FILE]:
            s = max(0, s - int(0.01 * SR)); seg = x[s:s + int(win * SR)].copy()
            if len(seg) < int(0.08 * SR): continue
            fi = int(0.005 * SR); fo = min(int(0.15 * SR), len(seg) // 2)
            seg[:fi] *= np.linspace(0, 1, fi); seg[-fo:] *= np.linspace(1, 0, fo)
            n += 1
            write(seg, f"{OUT}/{fam}/{name}_{n:02d}.ogg")
            lines.append(f"{n:02d}\t{os.path.basename(f)}\t{s / SR:.3f}\t{win}")
    open(f"{OUT}/{fam}/_sorgenti.txt", "w").write("\n".join(lines) + "\n")
    print(fam, n)
