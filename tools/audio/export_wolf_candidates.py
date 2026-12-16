# Candidati numerati per i versi del lupo, da scegliere a orecchio (skill asset-sfx).
# Fonti: anteprime HQ CC0 di Freesound in Downloads/Game Dev/free sounds/wolf (LICENSE.txt lì accanto).
# Ogni registrazione è divisa in eventi (inviluppo RMS a 10 ms sopra il fondo), uniti se la pausa è corta,
# esportati a pari RMS in prova_lupo/<famiglia>/<nome>_NN.ogg con _sorgenti.txt (file, inizio, durata).
import subprocess, os, glob, numpy as np
G = "C:/Users/Zzino/Downloads/Game Dev"
SRC = G + "/free sounds/wolf"
OUT = G + "/prova_lupo"
SR = 44100
HOP = int(0.01 * SR)

# famiglia: (sorgenti, pausa che unisce s, durata minima s, durata massima s, coda s)
FAMILIES = {
    "a_ringhio": (["401820", "122183", "829986"], 0.30, 0.25, 2.0, 0.15),
    "b_morso": (["830093", "527489"], 0.06, 0.03, 0.5, 0.08),
    "c_guaito": (["160478", "827539"], 0.10, 0.10, 1.0, 0.12),
    "d_morte": (["210440", "752093", "827539"], 0.35, 0.50, 2.5, 0.30),
    "e_ululato": (["500646", "369589", "399186"], 0.60, 1.00, 7.0, 0.50),
}
MAX_PER_FILE = 12

def load(f):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", f, "-ac", "1", "-ar", str(SR), "-f", "f32le", "-"],
                         capture_output=True).stdout
    return np.frombuffer(raw, np.float32).copy()

def events(x, gap, min_len, max_len):
    n = len(x) // HOP
    db = 20 * np.log10(np.sqrt(np.mean(x[:n * HOP].reshape(n, HOP) ** 2, 1)) + 1e-9)
    thr = max(np.percentile(db, 15) + 12, db.max() - 35)
    on = db > thr
    ev = []; i = 0
    while i < n:
        if not on[i]: i += 1; continue
        j = i
        while j < n and (on[j] or (j + 1 < n and on[j:j + int(gap / 0.01) + 1].any())): j += 1
        if (j - i) * 0.01 >= min_len:
            peak = db[i:j].max()
            ev.append((i * HOP, min(j - i, int(max_len / 0.01)) * HOP, peak))
        i = j + 1
    ev.sort(key=lambda e: -e[2])
    return sorted(ev[:MAX_PER_FILE])

def rms(x): return np.sqrt(np.mean(x ** 2)) + 1e-9

def write(seg, path, tail):
    fi = int(0.005 * SR); fo = min(int(tail * SR), len(seg) // 2)
    seg[:fi] *= np.linspace(0, 1, fi); seg[-fo:] *= np.linspace(1, 0, fo)
    seg = seg * (10 ** (-20 / 20) / rms(seg))
    pk = np.abs(seg).max()
    if pk > 0.89: seg = seg * (0.89 / pk)
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-",
                    "-c:a", "libvorbis", "-q:a", "6", path], input=seg.astype(np.float32).tobytes(), check=True)

for fam, (ids, gap, min_len, max_len, tail) in FAMILIES.items():
    os.makedirs(f"{OUT}/{fam}", exist_ok=True)
    for old in glob.glob(f"{OUT}/{fam}/*.ogg"): os.remove(old)
    lines = []; k = 0
    for sid in ids:
        f = glob.glob(f"{SRC}/{sid}__*.ogg")[0]; x = load(f)
        for s, length, _ in events(x, gap, min_len, max_len):
            s = max(0, s - int(0.01 * SR)); e = min(len(x), s + length + int(tail * SR))
            k += 1
            write(x[s:e].copy(), f"{OUT}/{fam}/{fam[2:]}_{k:02d}.ogg", tail)
            lines.append(f"{k:02d}\t{os.path.basename(f)}\t{s / SR:.3f}\t{(e - s) / SR:.2f}")
    open(f"{OUT}/{fam}/_sorgenti.txt", "w").write("\n".join(lines) + "\n")
    print(fam, k)
