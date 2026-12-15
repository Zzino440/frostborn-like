"""Vista senza corpo: svuota l'avambraccio nudo tra manica e polsino (Klein non lo toglie e, se ripulisce, lo rimette).
Colonne px: full = tutto fondo; part = pixel grigio pelle e righe sottili rimaste (sotto le frange della manica).
Il fondo di ogni colonna si prende dalla riga 450 (sotto le braccia, fuori dal corpo).
uso: erase_forearm.py in.png out.png full0:full1 part0:part1 [full0:full1 part0:part1 ...] [--rect=r0,r1,c0,c1 ...] [--neck]"""
import sys
import numpy as np
from PIL import Image
src, out = sys.argv[1:3]
spans = [tuple(map(int, s.split(":"))) for s in sys.argv[3:] if ":" in s and not s.startswith("--")]
mpp, half = 0.002148, 512
a = np.array(Image.open(src).convert("RGB")).astype(np.float32)
arm = lambda x: np.interp(x, [0.1912, 0.4421, 0.6994], [1.429, 1.4112, 1.3946])
skin = lambda A: (A.max(-1) - A.min(-1) < 25) & (A.mean(-1) > 85)
def band(c):
    x = abs(c - half) * mpp
    return int(round(half - (arm(x) + 0.08 - 1) / mpp)), int(round(half - (arm(x) - 0.08 - 1) / mpp))
part = []
for i in range(0, len(spans), 2):
    for c in range(spans[i][0], spans[i][1] + 1):
        r0, r1 = band(c); a[r0:r1, c] = a[450, c]
    for c in range(spans[i + 1][0], spans[i + 1][1] + 1):
        r0, r1 = band(c); A = a[r0:r1, c]; A[skin(A)] = a[450, c]; a[r0:r1, c] = A
        part += [(r, c) for r in range(r0, r1)]
for _ in range(3):  # righe sottili: pixel con fondo quasi tutto attorno
    isbg = np.abs(a - a[450][None]).sum(-1) < 30
    for r, c in part:
        if not isbg[r, c] and isbg[r - 3:r + 4, c - 3:c + 4].mean() > 0.6:
            a[r, c] = a[450, c]
for s in sys.argv[3:]:  # --rect=r0,r1,c0,c1: monconi del braccio rimasti sotto la manica, a fondo
    if s.startswith("--rect="):
        r0, r1, c0, c1 = map(int, s[7:].split(",")); a[r0:r1, c0:c1] = a[450, c0:c1][None] if r0 > 250 else a[r0:r1, 420].mean(0)
if "--neck" in sys.argv:
    box = a[165:215, 450:575]; box[skin(box)] = a[165:215, 420].mean(0)  # sotto la calotta, fondo accanto alla testa
Image.fromarray(a.astype(np.uint8)).save(out)
