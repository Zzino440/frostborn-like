"""python strip.py <cartella coi fotogrammi f0000.jpg> <uscita.png> <x0,y0,x1,y1> <colonne> <larghezza> f1,f2,...: fotogrammi affiancati col numero"""
import sys
from PIL import Image, ImageDraw, ImageFont
n, out, box, cols, w = sys.argv[1], sys.argv[2], tuple(int(q) for q in sys.argv[3].split(",")), int(sys.argv[4]), int(sys.argv[5])
fr = []
for q in sys.argv[6].split(","): fr += list(range(int(q.split(":")[0]), int(q.split(":")[1]), int(q.split(":")[2]))) if ":" in q else [int(q)]
h = round(w * (box[3] - box[1]) / (box[2] - box[0])); F = ImageFont.truetype("C:/Windows/Fonts/segoeuib.ttf", 18); W = Image.new("RGB", (cols * (w + 4), -(-len(fr) // cols) * (h + 4)), (20, 20, 20)); d = ImageDraw.Draw(W)
for i, f in enumerate(fr): W.paste(Image.open(f"{n}/f{f:04d}.jpg").crop(box).resize((w, h), Image.LANCZOS), (i % cols * (w + 4), i // cols * (h + 4))); d.text((i % cols * (w + 4) + 6, i // cols * (h + 4) + 2), str(f), font=F, fill=(255, 240, 200))
W.save(out)
