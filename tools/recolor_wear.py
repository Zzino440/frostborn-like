"""Recolour a wear albedo: cloth hue -> new hue, neutral parts (silver trim, black leather) optional tint. Same UV, same mesh.
python3 recolor_wear.py <in.jpg|png> <out.png> --hue 0.98 [--sat 1.1] [--val 1.0] [--min-sat 0.18] [--neutral R,G,B]
--hue: target hue 0-1 for every pixel whose saturation is above --min-sat; --neutral multiplies the grey pixels."""
import sys, numpy as np
from PIL import Image
a = sys.argv
def arg(n, d): return a[a.index(n) + 1] if n in a else d
src = Image.open(a[1])
alpha = src.getchannel("A") if "A" in src.getbands() else None   # icons
im = np.asarray(src.convert("RGB")).astype(np.float32) / 255
hsv = np.asarray(Image.fromarray((im * 255).astype(np.uint8)).convert("HSV")).astype(np.float32) / 255
mask = np.clip((hsv[..., 1] - float(arg("--min-sat", "0.18"))) / 0.1, 0, 1)[..., None]
new = hsv.copy()
new[..., 0] = float(arg("--hue", "0.98")) % 1.0
new[..., 1] = np.clip(hsv[..., 1] * float(arg("--sat", "1.0")), 0, 1)
new[..., 2] = np.clip(hsv[..., 2] * float(arg("--val", "1.0")), 0, 1)
col = np.asarray(Image.fromarray((new * 255).astype(np.uint8), "HSV").convert("RGB")).astype(np.float32) / 255
grey = im * np.array([float(x) for x in arg("--neutral", "1,1,1").split(",")], np.float32)
out = np.clip(col * mask + grey * (1 - mask), 0, 1)
res = Image.fromarray((out * 255).astype(np.uint8))
if alpha:
    res.putalpha(alpha)
res.save(a[2])
print("masked %.0f%%" % (mask.mean() * 100))
