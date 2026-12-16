"""Vista di lato vestita da Klein sul manichino gonfiato: toglie la maschera SAM3 (viso, collo) e la riporta alla misura
del manichino. Scala e altezza: cima della figura (calotta) e pianta dei piedi; avanti-dietro: centro delle cosce
(le braghe seguono il manichino). Il naso non serve: la visiera della calotta lo copre.
uso: fat_fit.py dress.png mask.png mannequin.png out.png"""
import sys
import numpy as np
from PIL import Image, ImageFilter
src, msk, body, out = sys.argv[1:5]
a = np.array(Image.open(src).convert("RGB")).astype(np.float32)
b = np.array(Image.open(body).convert("RGB")).astype(np.float32)
m = np.array(Image.open(msk).convert("L").filter(ImageFilter.MaxFilter(5))) > 127
def fig(x):
    bg = x[5:20, 5:20].reshape(-1, 3).mean(0)
    return np.abs(x - bg).sum(-1) > 40
def refs(x):
    f = fig(x); rows = np.where(f.any(1))[0]; top, sole = rows.min(), rows.max()
    band = f[int(top + 0.58 * (sole - top)):int(top + 0.66 * (sole - top))]
    cols = np.where(band.any(0))[0]
    return top, sole, (cols.min() + cols.max()) / 2
bt, bs, bc = refs(b); dt, ds, dc = refs(a)
k = (bs - bt) / (ds - dt)
bg = a[5:20, 5:20].reshape(-1, 3).mean(0)
a[m] = bg
im = Image.fromarray(a.astype(np.uint8)).resize((round(1024 * k), round(1024 * k)), Image.LANCZOS)
canvas = Image.new("RGB", (1024, 1024), tuple(int(v) for v in bg))
ox, oy = round(bc - dc * k), round(bs - ds * k)
canvas.paste(im, (ox, oy)); canvas.save(out)
print(f"manichino cima {bt} pianta {bs} cosce {bc:.0f} | vestito cima {dt} pianta {ds} cosce {dc:.0f} | scala {k:.3f} spostamento {ox} {oy}")
