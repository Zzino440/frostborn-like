"""Viste per Meshy dalle immagini «senza corpo» di Klein: mani tolte (oltre i polsi si riempie col fondo: Klein le
lascia spesso) e foglio di controllo con le tre viste affiancate. skill asset-outfit → references/meshy.md.

  python tools/meshy/clean_views.py <cartella> <body_views.txt>

Legge ghost_front.png, ghost_back.png, ghost_side.png; scrive meshy_front.png, meshy_back.png, meshy_side.png e
meshy_inputs_sheet.png. Stampa l'ingombro in pixel di ogni vista (deve tornare con le maniche del corpo).
"""
import os
import re
import sys

import numpy as np
from PIL import Image

CUFF = 10  # px: il polsino della manica supera il polso di ~2 cm
folder, views_txt = sys.argv[1:3]
xl, xr = (int(v) for v in re.search(r"polsi px: (\d+) (\d+)", open(views_txt, encoding="utf-8").read()).groups())
sheet = []
for v in ("front", "back", "side"):
    a = np.asarray(Image.open(os.path.join(folder, f"ghost_{v}.png")).convert("RGB")).copy()
    bg = np.median(a[5:40, 5:40].reshape(-1, 3), axis=0).astype(np.uint8)
    if v != "side" and xl > CUFF:  # polsi px 0 1024 (body_views.py --legs): niente mani da togliere
        a[:, :xl - CUFF] = bg
        a[:, xr + CUFF:] = bg
    m = np.abs(a.astype(int) - bg.astype(int)).sum(2) > 40
    ys, xs = np.where(m)
    print("VIEW %-5s x %d..%d  y %d..%d" % (v, xs.min(), xs.max(), ys.min(), ys.max()))
    Image.fromarray(a).save(os.path.join(folder, f"meshy_{v}.png"))
    sheet.append(Image.fromarray(a).resize((512, 512)))
s = Image.new("RGB", (1536, 512))
for i, im in enumerate(sheet):
    s.paste(im, (i * 512, 0))
s.save(os.path.join(folder, "meshy_inputs_sheet.png"))
print("CLEAN ->", folder)
