"""Disegna in rosso il contorno del corpo (render) sopra una vista, per vedere se la figura è a misura."""
import sys
import numpy as np
from PIL import Image, ImageFilter
body, view, out = sys.argv[1:4]
b = np.array(Image.open(body).convert("RGB")).astype(np.float32)
bg = b[5:20, 5:20].reshape(-1, 3).mean(0); f = Image.fromarray(((np.abs(b - bg).sum(-1) > 40) * 255).astype(np.uint8))
edge = np.array(f.filter(ImageFilter.FIND_EDGES)) > 0
v = np.array(Image.open(view).convert("RGB")); v[edge] = (255, 0, 0)
Image.fromarray(v).save(out)
