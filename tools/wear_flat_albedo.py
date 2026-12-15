# albedo UltraTex -> zone piatte (cuoio, risvolto rosso, disco di bronzo) + variazione larga + AO, 1024
# le cinghie restano solo dal rilievo (normal map): niente cinghie dipinte fuori posto
import sys, colorsys
import numpy as np
from PIL import Image, ImageFilter
src, ao_p, out = sys.argv[1:4]
im = Image.open(src).convert('RGB').resize((1024, 1024), Image.LANCZOS)
hsv = np.array(im.convert('HSV')).astype(float) / 255
h, s, v = hsv[..., 0], hsv[..., 1], hsv[..., 2]
lab = np.zeros(h.shape, np.uint8)                       # 0 cuoio
lab[((h > 0.90) | (h < 0.02)) & (s > 0.45)] = 1          # 1 rosso
lab[(h >= 0.07) & (h < 0.17) & (v > 0.5) & (s > 0.35)] = 2  # 2 bronzo
lab = np.array(Image.fromarray(lab * 100).filter(ImageFilter.ModeFilter(7))) // 100
cols = {0: (0.075, 0.54, 0.27), 1: (0.97, 0.72, 0.37), 2: (0.11, 0.55, 0.55)}
lum = np.array(im.convert('L').filter(ImageFilter.GaussianBlur(14))).astype(float) / 255
outa = np.zeros(h.shape + (3,))
for k, (hh, ss, vv) in cols.items():
    m = lab == k
    if not m.any():
        continue
    var = 1 + 0.35 * (lum[m] / lum[m].mean() - 1)
    outa[m] = np.array(colorsys.hsv_to_rgb(hh, ss, vv)) * var[:, None]
    print('zona', k, 'quota %.3f' % m.mean())
ao = np.array(Image.open(ao_p).convert('L').resize((1024, 1024), Image.LANCZOS)).astype(float) / 255
outa *= (1 - 0.6 * (1 - ao))[..., None]
Image.fromarray((outa * 255).clip(0, 255).astype(np.uint8)).save(out, quality=85)
