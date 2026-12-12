# Candidati numerati per i suoni dello Zaino, da scegliere a orecchio (poi build_inventory_sounds.py).
# Fonti: Kenney Impact Sounds (CC0) e Darkworld Audio Survival Effects (uso commerciale senza attribuzione), in Downloads.
import subprocess, sys, os, numpy as np
G = "C:/Users/Zzino/Downloads/Game Dev"
K = G + "/kenney_impact-sounds/Audio"
D = G + "/free sounds/Darkworld Audio - Survival Effects [Free]"
OUT = G + "/prova_inventario"
SR = 48000

def k(name, idx): return [f"{K}/{name}_{i:03d}.ogg" for i in idx]

FAMILIES = {
    "a_materiali": (0.45, k("impactSoft_medium", range(5)) + k("impactWood_light", range(5))
                    + [D + "/Footsteps/FootstepsDryBeachTwigs1.wav", D + "/Footsteps/FootstepsWetGravelStones1.wav"]),
    "b_attrezzi": (0.5, k("impactWood_medium", range(5)) + k("impactPlank_medium", range(3))
                   + [D + f"/Tools/Hammer{i}.wav" for i in (1, 2, 3)] + [D + "/Tools/WoodMovement1.wav"]
                   + k("impactMetal_light", range(3))),
    "c_vestiti": (0.6, [D + f"/Clothing/ClothesSyntheticfabric{i}.wav" for i in (1, 2, 3)]
                  + [D + f"/Clothing/ClothesRubberMovement{i}.wav" for i in (1, 2, 3)]
                  + [D + f"/Equipment/LargeBagHandling{i}.wav" for i in (1, 2, 3)]),
    "d_armatura": (0.7, [D + f"/Environment/GateWoodChain{i}.wav" for i in (1, 2, 3)] + [D + "/Environment/MetalCabinet1.wav"]
                   + k("impactMetal_light", range(3, 5)) + k("impactPlate_light", range(3))),
    "e_rifiuto": (0.35, k("impactSoft_heavy", range(5)) + k("impactPunch_medium", range(3)) + k("impactGeneric_light", range(3))),
}
MAX_PER_FILE = 3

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
