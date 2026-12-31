"""Foto affiancate col titolo, in un foglio solo da mandare all'utente:
  python tools/trees/shots/sheet.py <uscita.jpg> "asciutto=<foto>" "neve=<foto>" + "ceppo=<foto>@.2,.1,.8,.9"
`+` comincia una riga nuova; @x0,y0,x1,y1 = ritaglio, in frazioni della foto."""
import sys
from PIL import Image, ImageDraw, ImageFont
WIDE, GAP, BAR, DARK = 1800, 6, 40, (16, 16, 16); FONT = ImageFont.truetype("C:/Windows/Fonts/segoeuib.ttf", 26)

def cell(arg, w):
    title, _, path = arg.partition("="); path, _, box = path.partition("@"); im = Image.open(path).convert("RGB")
    if box: im = im.crop([round(float(b) * s) for b, s in zip(box.split(","), im.size * 2)])
    im = im.resize((w, round(im.height * w / im.width)), Image.LANCZOS); c = Image.new("RGB", (w, BAR + im.height), DARK)
    ImageDraw.Draw(c).text((10, 3), title, fill=(238, 228, 206), font=FONT); c.paste(im, (0, BAR)); return c

def side(ims, down):
    """in fila, o una sotto l'altra"""
    long = sum(i.size[down] for i in ims) + GAP * (len(ims) - 1); wide = max(i.size[1 - down] for i in ims); out = Image.new("RGB", (wide, long) if down else (long, wide), DARK); at = 0
    for i in ims: out.paste(i, (0, at) if down else (at, 0)); at += i.size[down] + GAP
    return out

rows = [[]]
for a in sys.argv[2:]: rows.append([]) if a == "+" else rows[-1].append(a)
out = side([side([cell(a, (WIDE - GAP * (len(r) - 1)) // len(r)) for a in r], 0) for r in rows], 1)
out.save(sys.argv[1], quality=88); print(sys.argv[1], out.size)
