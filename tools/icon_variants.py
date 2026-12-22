"""Icone dei materiali che sono la versione migliore di un altro (legno duro, asse dura, lingotti di rame e d'acciaio, pelliccia
d'orso): colore nuovo sull'icona approvata e sagoma cambiata, così due oggetti nello zaino non si confondono. Più la scheggia
runica: la pietra tagliata a facce, con un segno acceso.

  python tools/icon_variants.py        # riscrive le icone in assets/items/resources/

`ramp` = colori dal buio alla luce (0-1 della luminosità dell'originale). Dopo: import di Godot e un'occhiata a 256 e 64 px.
"""
from pathlib import Path

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter

RES = Path(__file__).resolve().parent.parent / "assets/items/resources"


def load(name):
    return Image.open(RES / f"{name}_base_icon_v01.png").convert("RGBA")


def tint(image, ramp, keep=0.0, gamma=1.0):
    """Luminosità dell'originale -> rampa di colori; `keep` = quota del colore di prima."""
    px = np.asarray(image).astype(np.float32) / 255.0
    light = (px[..., :3] @ np.array([0.30, 0.59, 0.11], np.float32)).clip(0, 1) ** gamma
    at = np.array([p[0] for p in ramp])
    out = np.stack([np.interp(light, at, [p[1][c] / 255.0 for p in ramp]) for c in range(3)], -1)
    px[..., :3] = out * (1.0 - keep) + px[..., :3] * keep
    return Image.fromarray((px * 255.0 + 0.5).astype(np.uint8), "RGBA")


def polish(image, bands=((-0.12, 0.10, 0.20), (0.34, 0.07, 0.14))):
    """Riflessi larghi in diagonale (posto, larghezza, forza): lo stesso lingotto diventa metallo lucido."""
    px = np.asarray(image).astype(np.float32) / 255.0
    y, x = np.mgrid[-0.5:0.5:px.shape[0] * 1j, -0.5:0.5:px.shape[1] * 1j]
    along = x * 0.8 + y * 0.6
    gain = 0.82 + sum(force * 4.0 * np.exp(-((along - at) / wide) ** 2) for at, wide, force in bands)
    px[..., :3] = (px[..., :3] * gain[..., None]).clip(0, 1)
    return Image.fromarray((px * 255.0 + 0.5).astype(np.uint8), "RGBA")


def place(image, scale=1.0, turn=0.0, at=(0, 0), flip=False):
    """Copia dell'icona scalata, ruotata e spostata dal centro, su un foglio vuoto della stessa misura."""
    if flip:
        image = image.transpose(Image.FLIP_LEFT_RIGHT)
    if turn:
        image = image.rotate(turn, Image.BICUBIC, expand=True)
    size = (round(image.width * scale), round(image.height * scale))
    image = image.resize(size, Image.LANCZOS)
    out = Image.new("RGBA", (256, 256))
    out.alpha_composite(image.crop(image.getbbox()), tuple(
        max(0, round(128 + at[i] - (image.getbbox()[i + 2] - image.getbbox()[i]) / 2)) for i in range(2)))
    return out


def shade(image, amount):
    """Più scura: quella che sta sotto."""
    px = np.asarray(image).astype(np.float32)
    px[..., :3] *= amount
    return Image.fromarray(px.astype(np.uint8), "RGBA")


def stack(*layers):
    out = Image.new("RGBA", (256, 256))
    for layer in layers:
        out.alpha_composite(layer)
    return out


def rune_shard(big=1024):
    """Scheggia di pietra a facce col segno acceso: grana dell'icona della pietra, luce da sopra a sinistra."""
    k = big / 256
    def pts(points):
        return [(x * k, y * k) for x, y in points]
    grain = load("stone/res_stone").resize((big, big), Image.LANCZOS)
    rock = Image.new("RGBA", (big, big), (128, 124, 120, 255))
    rock.alpha_composite(grain)
    rock = tint(rock, [(0.0, (14, 18, 24)), (0.4, (58, 70, 82)), (0.7, (104, 122, 138)), (1.0, (170, 190, 204))])
    rim = [(92, 14), (150, 24), (196, 84), (184, 128), (206, 186), (150, 240), (118, 226), (66, 196), (74, 132), (52, 72)]
    face = [(104, 38), (142, 44), (172, 92), (162, 130), (178, 180), (142, 212), (122, 204), (88, 180), (94, 128), (76, 76)]
    light = [1.45, 1.05, 0.72, 0.55, 0.62, 0.5, 0.6, 0.85, 1.0, 1.35]
    lit = Image.new("L", (big, big), 0)
    draw = ImageDraw.Draw(lit)
    for i in range(len(rim)):
        j = (i + 1) % len(rim)
        draw.polygon(pts([rim[i], rim[j], face[j], face[i]]), fill=round(light[i] * 128))
    draw.polygon(pts(face), fill=112)
    px = np.asarray(rock).astype(np.float32)
    px[..., :3] = (px[..., :3] * (np.asarray(lit).astype(np.float32) / 128.0)[..., None]).clip(0, 255)
    mask = Image.new("L", (big, big), 0)
    ImageDraw.Draw(mask).polygon(pts(rim), fill=255)
    px[..., 3] = np.asarray(mask)
    out = Image.fromarray(px.astype(np.uint8), "RGBA")
    sign = Image.new("L", (big, big), 0)
    draw = ImageDraw.Draw(sign)
    for line in ([(124, 186), (126, 62)], [(125, 122), (96, 84)], [(125, 122), (152, 88)]):
        draw.line(pts(line), fill=255, width=round(11 * k))
        for x, y in pts(line):
            draw.ellipse((x - 5.5 * k, y - 5.5 * k, x + 5.5 * k, y + 5.5 * k), fill=255)
    halo = ImageChops.multiply(sign.filter(ImageFilter.GaussianBlur(15 * k)).point(lambda v: min(255, round(v * 1.5))), mask)
    for color, alpha in (((70, 190, 255), halo), ((128, 226, 255), sign), ((236, 252, 255), sign.filter(ImageFilter.MinFilter(17)))):
        layer = Image.new("RGBA", (big, big), color + (0,))
        layer.putalpha(alpha)
        out.alpha_composite(layer)
    return out.resize((256, 256), Image.LANCZOS)


def save(name, image):
    path = RES / name.split("/")[0]
    path.mkdir(exist_ok=True)
    image.save(RES / f"{name}_icon_v01.png")


HARD = [(0.0, (22, 14, 14)), (0.2, (66, 40, 34)), (0.45, (128, 66, 44)), (0.75, (196, 112, 70)), (1.0, (240, 182, 128))]
COPPER = [(0.0, (26, 10, 8)), (0.14, (82, 34, 22)), (0.3, (168, 80, 48)), (0.5, (232, 142, 96)), (0.7, (252, 196, 152)), (1.0, (255, 238, 220))]
STEEL = [(0.0, (26, 36, 48)), (0.18, (92, 114, 134)), (0.38, (158, 182, 202)), (0.7, (214, 232, 244)), (1.0, (255, 255, 255))]
BEAR = [(0.0, (18, 11, 8)), (0.3, (62, 38, 24)), (0.55, (112, 72, 44)), (0.8, (166, 116, 74)), (1.0, (206, 160, 112))]

if __name__ == "__main__":
    log = tint(load("wood/res_wood"), HARD, 0.1)
    save("wood/res_wood_hard", stack(shade(place(log, 0.86, 0, (-4, -34), True), 0.72), place(log, 0.94, 0, (4, 30))))
    plank = tint(load("plank/res_plank"), HARD, 0.05, 1.35)
    save("plank/res_plank_hard", stack(shade(place(plank, 0.96, 0, (0, 34)), 0.66), shade(place(plank, 0.96, 0, (4, 6)), 0.84),
                                       place(plank, 0.96, 0, (0, -24))))
    ingot = load("ingot_iron/res_ingot_iron")
    copper = tint(polish(ingot), COPPER, 0.0, 0.9)
    save("ingot_copper/res_ingot_copper_base", copper)
    steel = tint(polish(ingot), STEEL)
    save("ingot_steel/res_ingot_steel_base", stack(shade(place(steel, 0.66, 0, (-40, -36), True), 0.7), place(steel, 0.78, 0, (22, 26), True)))
    save("fur_bear/res_fur_bear", place(tint(load("hide_wolf/res_hide_wolf"), BEAR), 1.08, 24, (0, 0), True))
    save("rune_shard/res_rune_shard", rune_shard())
