"""Sovrappone le maschere SAM3 a colori sulla vista: uso mask_overlay.py vista.png out.png maschera1.png [maschera2.png ...]"""
import sys
import numpy as np
from PIL import Image
src, out, masks = sys.argv[1], sys.argv[2], sys.argv[3:]
a = np.array(Image.open(src).convert("RGB")).astype(np.float32)
cols = [(255, 60, 60), (60, 200, 255), (80, 255, 80), (255, 220, 0), (200, 80, 255), (255, 140, 0), (255, 255, 255)]
for i, m in enumerate(masks):
    k = np.array(Image.open(m).convert("L")) > 127
    a[k] = a[k] * 0.45 + np.array(cols[i % len(cols)]) * 0.55
Image.fromarray(a.astype(np.uint8)).save(out)
