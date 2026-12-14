import sys
from PIL import Image, ImageFilter, ImageEnhance
src, out = sys.argv[1], sys.argv[2]
im = Image.open(src).convert('RGB'); w, h = im.size
W = int(h * 2.25)  # 1728 su 768: telefoni fino a 2,25:1 senza tagliare testa e piedi
k = W / w
bg = im.resize((W, int(h * k)), Image.LANCZOS)
top = (bg.height - h) // 2
bg = bg.crop((0, top, W, top + h)).filter(ImageFilter.GaussianBlur(28))
bg = ImageEnhance.Brightness(bg).enhance(0.8)
x0 = (W - w) // 2
feather = 90
mask = Image.new('L', (w, h), 255)
px = mask.load()
for x in range(feather):
    a = int(255 * x / feather)
    for y in range(h):
        px[x, y] = a; px[w - 1 - x, y] = a
bg.paste(im, (x0, 0), mask)
bg.save(out)
print(bg.size)
