"""Controllo delle misure di una vista davanti dell'outfit, prima di spendere crediti (skill asset-outfit →
references/outfit-intero.md, passo 1). La vista è disegnata sul render del corpo (body_views.py), quindi 1 px = misura nota:
disegna sopra le linee delle «Regole dei capi» e misura sulle braccia dove finisce la manica e dove parte il guanto.

  blender.exe --background art/blender/characters/char_body_base_male_v07.blend --python tools/blender/view_check.py -- \
      <vista.png> <body_views.txt> <out.png> [--body <body_front.png>]

--body: la vista ha ancora il corpo (concept, dress_front): capo = pixel diversi dal render del corpo. Senza: vista
        «ghost» (corpo tolto), capo = pixel diversi dal fondo.
Righe ARM (per lato) con OK / FUORI; il resto (vita, orlo, fondo delle braghe, cima degli stivali) si guarda
sull'immagine. Colori delle linee: blu vita e orlo più basso del torso; verde fine della manica corta (0,50);
arancio finestra d'inizio del guanto (0,545–0,565) e della cima dello stivale (0,435–0,455); grigio gomito, polso,
caviglia. Segni sulle braccia: rosso fine della manica misurata, ciano inizio del guanto misurato.
Con --body, la pelle ritoccata o copiata a specchio (luce diversa dal render) può contare come capo: il guanto risulta
partire qualche cm prima. Guarda il segno ciano sull'immagine.
"""
import re
import sys

import bpy
import numpy as np

NS = {"__name__": "wear_rules"}
exec(open(r"Z:/Zzino/Projects/My Projects/frostborn-like/tools/blender/wear_rules.py", encoding="utf-8").read(), NS)

BLUE, GREEN, ORANGE, GREY = (0.2, 0.4, 1), (0.1, 0.8, 0.2), (1, 0.55, 0), (0.45, 0.45, 0.45)
RED, CYAN = (1, 0.1, 0.1), (0, 0.9, 0.9)


def load(path):
    im = bpy.data.images.load(path)
    w, h = im.size
    return np.array(im.pixels[:], np.float32).reshape(h, w, 4)[::-1].copy()  # riga 0 = in alto


def main(view, views_txt, out, body_png=None):
    txt = open(views_txt, encoding="utf-8").read()
    mpp = float(re.search(r"([\d.]+) mm/px", txt).group(1)) / 1000
    cx, _, cz = [float(v) for v in re.search(r"centro inquadratura[^:]*: \(([^)]*)\)", txt).group(1).split(",")]
    img = load(view)
    h, w = img.shape[:2]
    col = lambda x: int(round(w / 2 + (x - cx) / mpp))
    row = lambda z: int(round(h / 2 - (z - cz) / mpp))
    ref = load(body_png)[:, :, :3] if body_png else img[5:20, 5:20, :3].reshape(-1, 3).mean(0)
    mask = np.abs(img[:, :, :3] - ref).sum(2) * 255 > 45

    arm = bpy.data.objects["Armature"]
    arm.data.pose_position = "REST"
    hd = lambda n: arm.matrix_world @ arm.data.bones[n].head_local
    L = NS["lines"]()
    ax = [hd(n) for n in ("B-upperArm.L", "B-forearm.L", "B-hand.L")]
    arm_z = lambda x: float(np.interp(x, [p.x for p in ax], [p.z for p in ax]))

    def vline(x, c, z0, z1):
        for s in (1, -1):
            img[max(row(z1), 0):row(z0), max(min(col(s * x), w - 1), 0), :3] = c

    def hline(z, c):
        img[row(z), :, :3] = c

    win = (L["sleeve_cut"] - 0.02, L["sleeve_cut"])
    print(f"LINES gomito {L['elbow']:.3f} manica_corta<= {L['short_sleeve']:.3f} guanto {win[0]:.3f}-{win[1]:.3f} "
          f"polso {L['wrist']:.3f} | vita {L['waist']:.3f} orlo>= {L['hem']:.3f} stivale {L['leg_cut']:.3f}-"
          f"{L['leg_cut'] + 0.02:.3f} caviglia {L['ankle']:.3f}")
    for side, s in (("L", 1), ("R", -1)):
        xs = np.arange(L["shoulder"] + 0.06, L["wrist"] + 0.06, mpp)
        cov = []
        for x in xs:
            r0, r1 = row(arm_z(x) + 0.03), row(arm_z(x) - 0.03)
            cov.append(mask[r0:r1, col(s * x)].mean() > 0.5)
        segs, start = [], None
        for x, c in zip(list(xs) + [xs[-1] + mpp], cov + [False]):  # False in fondo chiude il guanto sulla mano
            if c and start is None: start = x
            if not c and start is not None:
                if x - start > 0.01: segs.append((start, x))
                start = None
        if not segs:
            print(f"ARM {side} nessun capo sul braccio"); continue
        sl = segs[0][1] if segs[0][0] < L["shoulder"] + 0.1 else None  # manica = segmento che parte dalla spalla
        gl = next((g for g in segs if sl is None or g[0] > sl + 0.005), None)
        msg = []
        if sl is not None:
            ok = sl <= L["short_sleeve"] or sl >= win[0]
            msg.append(f"manica fino a {sl:.3f} {'OK' if ok else 'FUORI (tra corta e guanto: anello di pelle)'}")
            img[row(arm_z(sl) + 0.08):row(arm_z(sl) - 0.08), col(s * sl), :3] = RED
        if gl is not None:
            ok0 = win[0] - 0.005 <= gl[0] <= win[1] + 0.005
            ok1 = gl[1] >= L["wrist"]
            msg.append(f"guanto {gl[0]:.3f}-{gl[1]:.3f} inizio {'OK' if ok0 else 'FUORI'} polso "
                       f"{'coperto' if ok1 else 'SCOPERTO'}")
            img[row(arm_z(gl[0]) + 0.08):row(arm_z(gl[0]) - 0.08), col(s * gl[0]), :3] = CYAN
        if sl is not None and gl is None:
            msg = [f"manica e guanto senza stacco fino a {sl:.3f} (o guanto assente): l'inizio del guanto si guarda "
                   "sull'immagine, linee arancio"]
        print(f"ARM {side} " + "; ".join(msg))

    z_arm = arm_z(L["elbow"])
    for x, c in ((L["elbow"], GREY), (L["short_sleeve"], GREEN), (win[0], ORANGE), (win[1], ORANGE), (L["wrist"], GREY)):
        vline(x, c, z_arm - 0.12, z_arm + 0.12)
    for z, c in ((L["waist"], BLUE), (L["hem"], BLUE), (L["leg_cut"], ORANGE), (L["leg_cut"] + 0.02, ORANGE),
                 (L["ankle"], GREY)):
        hline(z, c)
    res = bpy.data.images.new("view_check", w, h)
    res.pixels.foreach_set(img[::-1].ravel())
    res.filepath_raw = out
    res.file_format = "PNG"
    res.save()
    print("VIEWCHECK ->", out)


if "--" in sys.argv:
    a = sys.argv[sys.argv.index("--") + 1:]
    main(a[0], a[1], a[2], a[a.index("--body") + 1] if "--body" in a else None)
