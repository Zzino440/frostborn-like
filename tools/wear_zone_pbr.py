# albedo di Tripo -> zone dal colore (stoffa, rosso, cuoio, medaglioni) -> colore col bronzo, ruvidita' e metallo per ultratex_apply_color.py --orm
# uso: python -I tools/wear_zone_pbr.py <albedo.png> <prefisso_uscita> [--base-leather] [--dark]  (stivali, bracciali; --dark: tinte scure e spente come il `raider`)
import sys, colorsys, numpy as np
from PIL import Image, ImageFilter
src, out = sys.argv[1:3]
base = 2 if '--base-leather' in sys.argv else 0                     # stivali, bracciali: tutto cuoio tranne rosso e blu
im = Image.open(src).convert('RGB'); rgb = np.array(im).astype(float) / 255
h, s, v = (np.array(im.convert('HSV')).astype(float) / 255).transpose(2, 0, 1)
lab = np.full(h.shape, base, np.uint8)                              # 0 stoffa (sfondo, interno scuro)
lab[(h > 0.5) & (h < 0.75) & (s > 0.15)] = 0                        # 0 stoffa blu
lab[((h > 0.90) | (h < 0.02)) & (s > 0.40) & (v > 0.2)] = 1         # 1 bordo rosso
lab[(h >= 0.02) & (h < 0.17) & (s >= 0.40) & (v > 0.12)] = 2        # 2 cuoio
lab[(h >= 0.04) & (h < 0.20) & (s < 0.48) & (v > 0.62)] = 3         # 3 medaglioni (crema)
if '--dark' in sys.argv:                                            # palette scura e poco satura (raider): cuoio s>0.17, ferro = grigio chiaro, lana ocra = stoffa
    lab[:] = base
    lab[(h > 0.5) & (h < 0.75) & (s > 0.10)] = 0
    lab[((h < 0.17) | (h > 0.90)) & (s >= 0.17) & (v > 0.08) & ~((v > 0.35) & (s > 0.35))] = 2
    lab[(s < 0.10) & (v > 0.40)] = 3
lab = np.array(Image.fromarray(lab * 60).filter(ImageFilter.ModeFilter(5))) // 60
names = ['stoffa', 'rosso', 'cuoio', 'bronzo']
fg = v > 0.03
for k, n in enumerate(names): print(n, 'quota %.3f' % ((lab == k) & fg).sum(), 'px')
ROUGH = {0: 0.86, 1: 0.82, 2: 0.62, 3: 0.38}; METAL = {3: 1.0}
lum = rgb @ [0.3, 0.59, 0.11]
rough = np.zeros(h.shape); metal = np.zeros(h.shape); col = rgb.copy()
for k, r in ROUGH.items():
    m = lab == k
    if m.any(): rough[m] = np.clip(r + 0.25 * (lum[m].mean() - lum[m]), 0.05, 1)  # piu' scuro (pieghe) = piu' ruvido
for k, mt in METAL.items(): metal[lab == k] = mt
m = lab == 3                                                        # crema -> bronzo, con la variazione dei pixel
if m.any() and '--dark' not in sys.argv:
    var = 1 + 0.6 * (lum[m] / lum[m].mean() - 1)
    col[m] = np.array(colorsys.hsv_to_rgb(0.085, 0.62, 0.72)) * var[:, None]
# sfuma i bordi delle zone di 1 px (niente scalini)
def soft(a): return np.array(Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(0.8)))
Image.fromarray((np.clip(col, 0, 1) * 255).astype(np.uint8)).save(out + '_color.png')
Image.fromarray(soft(rough)).save(out + '_roughness.png')
Image.fromarray(soft(metal)).save(out + '_metallic.png')
pal = np.array([[60, 90, 160], [200, 40, 60], [140, 80, 30], [240, 200, 60]], np.uint8)
Image.fromarray(pal[lab]).save(out + '_zone.png')
