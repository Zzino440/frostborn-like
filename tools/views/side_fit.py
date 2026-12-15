"""Vista di lato: toglie con la maschera SAM3 (braccio, viso) e riporta la figura alla misura del corpo.
Riferimenti: punta del naso e pianta dei piedi, nel render del corpo e nella vista vestita (prima di togliere il viso).
uso: side_fit.py dress_side.png mask.png body_side.png out.png"""
import sys
import numpy as np
from PIL import Image, ImageFilter
src, msk, body, out = sys.argv[1:5]
im = Image.open(src).convert("RGB"); a = np.array(im).astype(np.float32)
b = np.array(Image.open(body).convert("RGB")).astype(np.float32)
m = np.array(Image.open(msk).convert("L").filter(ImageFilter.MaxFilter(5))) > 127
def fig(x):
    bg = x[5:20, 5:20].reshape(-1, 3).mean(0)
    return np.abs(x - bg).sum(-1) > 40
def refs(x, head_rows):
    f = fig(x); rows = np.where(f.any(1))[0]; sole = rows.max()
    r0, r1 = head_rows; cols = [np.where(f[r])[0].min() if f[r].any() else 9999 for r in range(r0, r1)]
    nose_r = r0 + int(np.argmin(cols)); return sole, nose_r, min(cols)
bs, bn, bx = refs(b, (180, 260))
ds, dn, dx = refs(a, (90, 200))
print("corpo: pianta", bs, "naso", bn, bx, "| vestito: pianta", ds, "naso", dn, dx)
k = (bs - bn) / (ds - dn)
bg = a[5:20, 5:20].reshape(-1, 3).mean(0)
a[m] = bg
im2 = Image.fromarray(a.astype(np.uint8)).resize((round(1024 * k), round(1024 * k)), Image.LANCZOS)
canvas = Image.new("RGB", (1024, 1024), tuple(int(v) for v in bg))
ox, oy = round(bx - dx * k), round(bs - ds * k)
canvas.paste(im2, (ox, oy)); canvas.save(out)
print("scala", round(k, 3), "spostamento", ox, oy)
