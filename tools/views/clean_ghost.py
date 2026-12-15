"""Vista senza corpo: fondo uniforme e via le briciole (gruppi staccati di pixel non di fondo, sotto MIN px) rimaste dalle cancellazioni.
uso: clean_ghost.py in.png out.png [min_px=400]"""
import sys
from collections import deque
import numpy as np
from PIL import Image
src, out = sys.argv[1:3]; mn = int(sys.argv[3]) if len(sys.argv) > 3 else 400
a = np.array(Image.open(src).convert("RGB")).astype(np.float32)
bg = a[5:20, 5:20].reshape(-1, 3).mean(0)
fg = np.abs(a - bg).sum(-1) > 30
h, w = fg.shape; lab = np.zeros((h, w), np.int32); n = 0; small = []
for y0, x0 in zip(*np.where(fg)):
    if lab[y0, x0]: continue
    n += 1; q = deque([(y0, x0)]); lab[y0, x0] = n; pts = []
    while q:
        y, x = q.popleft(); pts.append((y, x))
        for yy, xx in ((y - 1, x), (y + 1, x), (y, x - 1), (y, x + 1)):
            if 0 <= yy < h and 0 <= xx < w and fg[yy, xx] and not lab[yy, xx]:
                lab[yy, xx] = n; q.append((yy, xx))
    if len(pts) < mn: small.append(pts)
a[~fg] = bg  # fondo tutto della stessa tinta (le cancellazioni lasciano toppe di grigio diverso)
for pts in small:
    ys, xs = zip(*pts); a[list(ys), list(xs)] = bg
print("briciole tolte:", len(small), "px:", sum(len(p) for p in small))
Image.fromarray(a.astype(np.uint8)).save(out)
