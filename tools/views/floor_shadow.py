"""Toglie l'ombra a terra che Klein disegna sotto i piedi (grigio chiaro poco saturo, righe dei piedi) -> fondo.
uso: floor_shadow.py in.png out.png [riga_da=840]"""
import sys
import numpy as np
from PIL import Image
src, out = sys.argv[1:3]; r0 = int(sys.argv[3]) if len(sys.argv) > 3 else 840
a = np.array(Image.open(src).convert("RGB")).astype(np.float32)
bg = a[5:20, 5:20].reshape(-1, 3).mean(0)
z = a[r0:]; L = z.mean(-1); sat = z.max(-1) - z.min(-1)
sh = (sat < 12) & (L > 150) & (L < bg.mean() + 3)
z[sh] = bg; a[r0:] = z
print("ombra tolta px:", int(sh.sum()))
Image.fromarray(a.astype(np.uint8)).save(out)
