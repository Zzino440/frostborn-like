"""Ciuffo di foglie di quercia d'autunno, dipinto da script (texture delle fronde di tools/blender/make_oak.py).

Uso: python tools/paint_leaves.py <out.png> [--seed N]
512x512 RGBA, rametto in basso al centro, foglie lobate a ventaglio: contorno scuro, nervatura chiara, colori della
style guide (ruggine, bronzo, rosso spento). Il trasparente prende il colore medio: niente aloni nei mipmap.
"""
import math
import random
import sys

from PIL import Image, ImageDraw, ImageFilter

out = sys.argv[1]
random.seed(int(sys.argv[sys.argv.index("--seed") + 1]) if "--seed" in sys.argv else 7)
S = 2048
COLORS = [(150, 70, 38), (172, 92, 44), (126, 50, 34), (140, 84, 40), (112, 76, 40), (160, 62, 34)]
img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
draw = ImageDraw.Draw(img)


def leaf(x, y, angle, length, color):
    """Foglia lobata lungo `angle` (0 = su): sagoma scura sotto, faccia chiara sopra, nervatura."""
    ax, ay = math.sin(angle), -math.cos(angle)
    nx, ny = -ay, ax
    for grow, shade in ((1.0, 0.42), (0.86, 1.0)):
        left, right = [], []
        for i in range(25):
            t = i / 24
            w = math.sin(math.pi * min(t * 0.92 + 0.06, 1.0)) ** 0.75 * (1 + 0.3 * math.cos(t * math.pi * 7)) * 0.27 * length * grow
            px, py = x + ax * length * (t * grow + (1 - grow) * 0.5), y + ay * length * (t * grow + (1 - grow) * 0.5)
            left.append((px + nx * w, py + ny * w))
            right.append((px - nx * w, py - ny * w))
        c = tuple(int(v * shade) for v in color)
        draw.polygon(left + right[::-1], fill=c + (255,))
        if grow < 1.0:  # mezza foglia in luce
            mid = [(x + ax * length * t, y + ay * length * t) for t in (0.1, 0.9)]
            light = tuple(min(int(v * 1.28), 255) for v in color)
            draw.polygon(left[2:-2] + mid[::-1], fill=light + (255,))
    draw.line([(x, y), (x + ax * length * 0.85, y + ay * length * 0.85)], fill=tuple(int(v * 0.55) for v in color) + (255,), width=10)


def twig(x0, y0, x1, y1, w):
    draw.line([(x0, y0), (x1, y1)], fill=(58, 44, 36, 255), width=w)


base = (S / 2, S - 20)
tips = []
twig(base[0], base[1], S / 2, S * 0.4, 40)
for i in range(9):  # rametti a ventaglio
    a = math.radians(-78 + 156 * i / 8 + random.uniform(-6, 6))
    s = random.uniform(0.05, 0.45)
    x0, y0 = S / 2, base[1] - (base[1] - S * 0.4) * (0.25 + s)
    l = S * random.uniform(0.3, 0.42) * (1.0 - 0.15 * abs(math.sin(a)))
    x1, y1 = x0 + math.sin(a) * l, y0 - math.cos(a) * l
    twig(x0, y0, x1, y1, 18)
    for k in range(7):
        t = 0.25 + 0.75 * k / 6
        tips.append((x0 + (x1 - x0) * t, y0 + (y1 - y0) * t, a + random.uniform(-1.1, 1.1)))
tips.sort(key=lambda p: p[1])  # le più alte dietro
for x, y, a in tips:
    leaf(x, y, a, S * random.uniform(0.13, 0.19), random.choice(COLORS))
small = img.resize((512, 512), Image.LANCZOS)
r, g, b, alpha = small.split()
flat = Image.new("RGB", (512, 512), (118, 64, 36))
flat.paste(small.convert("RGB"), mask=alpha.point(lambda v: 255 if v > 200 else 0))
blur = flat.filter(ImageFilter.GaussianBlur(3))
blur.paste(flat, mask=alpha.point(lambda v: 255 if v > 200 else 0))
Image.merge("RGBA", (*blur.split(), alpha)).save(out)
