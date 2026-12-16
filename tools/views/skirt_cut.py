"""Accorcia una gonna (o un orlo) su una vista e, se serve, alza la cima degli stivali, coi pixel: Klein non accorcia
(runekeeper sul v09, 2026-12-16: 3 prompt e 6 seed, orlo fermo o mantello aggiunto).

Toglie D righe dentro la gonna a partire dalla riga C (sopra la fascia dell'orlo), restringe la parte sotto il taglio
alla larghezza della riga sopra (la gonna si allarga verso il basso: senza, bordi e strisce fanno un gradino) e sfuma
2*F righe sul taglio. Sotto l'orlo stira i pantaloni fino a --boot-out e gli stivali dalla nuova cima alla suola
(la suola resta ferma). Righe in pixel dell'immagine 1024.

    python tools/views/skirt_cut.py in.png out.png --cut 588 --rows 64 --hem 690 --boot-in 778 --boot-out 760 [--sole N]

Scegli --cut e --rows guardando la vista ingrandita con le righe (il taglio va tutto sopra la fascia dell'orlo, anche
ai lati dove l'orlo curva più in alto); prova qualche valore di --rows vicino al voluto: col passo della trapuntatura i
rombi combaciano meglio. Controlla poi col contorno (outline.py) e a 3x sul taglio.
"""
import argparse, numpy as np
from PIL import Image

p = argparse.ArgumentParser()
p.add_argument("src"); p.add_argument("dst")
p.add_argument("--cut", type=int, required=True); p.add_argument("--rows", type=int, required=True)
p.add_argument("--hem", type=int, required=True, help="fondo dell'orlo prima del taglio")
p.add_argument("--boot-in", type=int, help="cima degli stivali prima"); p.add_argument("--boot-out", type=int, help="cima voluta")
p.add_argument("--sole", type=int, help="suola (default: fondo della figura)"); p.add_argument("--fade", type=int, default=4)
A = p.parse_args()
a = np.asarray(Image.open(A.src).convert("RGB")).astype(np.float32)
H, W, _ = a.shape
bg = a[5:20, 5:20].reshape(-1, 3).mean(0); fig = np.abs(a - bg).sum(-1) > 30
def span(y):
    xs = np.nonzero(fig[y, W // 4: 3 * W // 4])[0] + W // 4; return xs.min(), xs.max()
sole = A.sole or int(np.nonzero(fig.any(1))[0].max())
C, D, F = A.cut, A.rows, A.fade
hem_out = A.hem - D
boot_in = A.boot_in or A.hem + 1; boot_out = A.boot_out or boot_in - D   # senza stivali: tutto sotto l'orlo sale di D
l0, r0 = span(C - 1); l1, r1 = span(C + D); k = (r1 - l1) / (r0 - l0)
X = np.arange(W, dtype=np.float32); xm = (l1 + r1) / 2 + (X - (l0 + r0) / 2) * k
def samp(y, xmap=None):
    y0 = int(np.floor(y)); t = y - y0; y1 = min(y0 + 1, H - 1); row = a[y0] * (1 - t) + a[y1] * t
    if xmap is None: return row
    x0 = np.clip(np.floor(xmap).astype(int), 0, W - 1); x1 = np.clip(x0 + 1, 0, W - 1); u = (xmap - np.floor(xmap))[:, None]
    return row[x0] * (1 - u) + row[x1] * u
out = np.empty_like(a)
for y in range(H):
    if y < C - F: out[y] = a[y]
    elif y < C + F: w = (y - (C - F) + 0.5) / (2 * F); out[y] = (1 - w) * a[y] + w * samp(y + D, xm)
    elif y < hem_out: out[y] = samp(y + D, xm)
    elif y < boot_out: out[y] = samp(A.hem + (y - hem_out) * (boot_in - A.hem) / (boot_out - hem_out))
    elif y <= sole: out[y] = samp(boot_in + (y - boot_out) * (sole - boot_in) / (sole - boot_out))
    else: out[y] = a[y]
Image.fromarray(out.clip(0, 255).astype(np.uint8)).save(A.dst)
print(f"SKIRT_CUT orlo {A.hem} -> {hem_out}, stivali {boot_in} -> {boot_out}, restringimento {k:.3f}")
