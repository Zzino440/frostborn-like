"""Icona da inventario direttamente dal concept, per gli oggetti che non hanno un modello 3D (solo nei contenitori:
pelle e carne del lupo, 2026-12-16). Concept su fondo grigio chiaro + maschera dello sfondo (BiRefNet in ComfyUI:
LoadBackgroundRemovalModel → RemoveBackground → MaskToImage → SaveImage) → PNG RGBA quadrato, oggetto centrato con lo
stesso margine delle icone renderizzate (~13 px su 256), più un foglio di controllo su fondo scuro a 256 e 64 px.

Uso: python tools/icon_from_concept.py <concept.png> <maschera.png> <out_icon.png> [--size 256] [--margin 0.05]
"""
import argparse
from PIL import Image

p = argparse.ArgumentParser()
p.add_argument("concept")
p.add_argument("mask")
p.add_argument("out")
p.add_argument("--size", type=int, default=256)
p.add_argument("--margin", type=float, default=0.05)   # frazione del lato lasciata vuota su ogni bordo
a = p.parse_args()

rgb = Image.open(a.concept).convert("RGB")
alpha = Image.open(a.mask).convert("L").resize(rgb.size, Image.LANCZOS)
im = rgb.copy()
im.putalpha(alpha)
box = alpha.point(lambda v: 255 if v > 8 else 0).getbbox()
im = im.crop(box)
side = round(max(im.size) / (1 - 2 * a.margin))
square = Image.new("RGBA", (side, side), (0, 0, 0, 0))
square.paste(im, ((side - im.width) // 2, (side - im.height) // 2))
icon = square.resize((a.size, a.size), Image.LANCZOS)
icon.save(a.out)

check = Image.new("RGBA", (a.size + 64 + 24, a.size + 16), (20, 26, 31, 255))
check.alpha_composite(icon, (8, 8))
check.alpha_composite(icon.resize((64, 64), Image.LANCZOS), (a.size + 16, 8))
check.convert("RGB").save(a.out.replace(".png", "_check.png"))
print("ICON", a.out, icon.size, "bbox concept", box)
