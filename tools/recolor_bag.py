"""Icone degli zaini più grandi dalla stessa icona dello zaino di tela: tinta nuova del telo (il cordone e la cinghia tengono la
loro) e, dove serve, una fila di borchie. python3 recolor_bag.py <base.png> <cartella d'uscita>"""
import sys, colorsys, math
from PIL import Image, ImageDraw
src, out = sys.argv[1], sys.argv[2]
base = Image.open(src).convert("RGBA")
LOOKS = {
    # nome: (tinta del telo, contrasto, cordone, cinghia, borchie)
    "hide":       ((0.50, 0.33, 0.20), 1.10, (0.80, 0.66, 0.42), (0.24, 0.13, 0.08), None),
    "warden":     ((0.20, 0.26, 0.38), 1.15, (0.86, 0.66, 0.26), (0.30, 0.17, 0.10), (0.86, 0.66, 0.26)),
    "runekeeper": ((0.11, 0.12, 0.15), 1.25, (0.72, 0.76, 0.80), (0.16, 0.16, 0.19), (0.42, 0.82, 0.95)),
}
W, H = base.size
px = base.load()
def kind(r, g, b):
    h, s, v = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
    if s > 0.28 and 0.07 < h < 0.17 and v > 0.45: return "cord"
    if v < 0.42 and s > 0.16 and (h < 0.08 or h > 0.9): return "strap"
    return "cloth"
for name, (cloth, contrast, cord, strap, studs) in LOOKS.items():
    img = Image.new("RGBA", base.size)
    p = img.load()
    for y in range(H):
        for x in range(W):
            r, g, b, a = px[x, y]
            if a == 0: continue
            v = max(r, g, b) / 255
            k = kind(r, g, b)
            t = {"cord": cord, "strap": strap, "cloth": cloth}[k]
            mid = {"cord": 0.82, "strap": 0.30, "cloth": 0.62}[k]
            f = (v / mid) ** contrast
            p[x, y] = tuple(int(max(0, min(255, 255 * c * f))) for c in t) + (a,)
    d = ImageDraw.Draw(img)
    if studs:   # borchie in fila sul fianco
        for i in range(6):
            t = i / 5
            x = 96 + t * 104
            y = 196 - 10 * t + 12 * math.sin(t * math.pi)
            c = tuple(int(255 * v) for v in studs)
            dark = tuple(int(v * 0.45) for v in c)
            d.ellipse([x - 5, y - 5, x + 5, y + 5], fill=dark + (255,))
            d.ellipse([x - 4, y - 5, x + 3, y + 2], fill=c + (255,))
    img.save(f"{out}/bag_backpack_{name}_icon_v01.png")
print("fatto")
