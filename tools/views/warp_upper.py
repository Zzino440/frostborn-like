"""Riporta testa, collo e spalle delle viste Klein sul corpo v07 (Klein li alza di ~10-18 cm).
Per ogni colonna una mappa verticale a tratti: testa rigida giù di D_HEAD fino a C, collo compresso fino alla linea
delle spalle S (giù di dS), poi compressione fino all'ascella A, sotto invariato. u = distanza dal centro in px;
oltre u=220 (avambracci, guanti) niente cambia. Misure prese con outline.py (contorno del corpo sulla vista).
Valori in P misurati sul `raider` (Klein, 2026-12-15): per un outfit nuovo rimisurali con outline.py e rulerzoom.
uso: warp_upper.py front|back in.png out.png"""
import sys
import numpy as np
from PIL import Image
view, src, out = sys.argv[1:4]
U = [0, 50, 90, 150, 185, 205, 220]
P = {  # vista: C (fine testa rigida), dTop, S (linea spalle disegnata), dS
    "front": dict(C=185, dTop=[84, 84, 57, 42, 38, 23, 0], S=[230, 230, 235, 250, 262, 285, 300], dS=[57, 57, 57, 42, 38, 23, 0]),
    "back": dict(C=175, dTop=[84, 84, 65, 57, 38, 18, 0], S=[220, 220, 222, 240, 262, 285, 300], dS=[65, 65, 65, 57, 38, 18, 0]),
}[view]
A, half = 352, 512
a = np.array(Image.open(src).convert("RGB")).astype(np.float32)
h, w, _ = a.shape
bg = a[5:20, 5:20].reshape(-1, 3).mean(0)
o = a.copy()
ys = np.arange(h, dtype=np.float32)
for x in range(w):
    u = abs(x - half)
    if u >= U[-1]:
        continue
    dT, S, dS = (np.interp(u, U, P[k]) for k in ("dTop", "S", "dS"))
    C = min(P["C"], S - 10)
    src_pts = [-1000, C, S, A, h]          # y disegnata
    dst_pts = [-1000 + dT, C + dT, S + dS, A, h]  # y sul corpo
    yin = np.interp(ys, dst_pts, src_pts)  # per ogni riga in uscita, da dove leggere
    col = np.empty((h, 3), np.float32)
    for k in range(3):
        col[:, k] = np.interp(yin, ys, a[:, x, k], left=bg[k])
    col[yin < 0] = bg
    o[:, x] = col
Image.fromarray(np.clip(o, 0, 255).astype(np.uint8)).save(out)
