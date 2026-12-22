"""Pelle senza l'ombra della barba, per chi non la porta (persone del focolare, docs/folk.md): ridipinge mascella, baffi e collo
della texture del corpo v09 col colore della pelle attorno. Uso: python tools/smooth_skin.py"""
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

DIR = "assets/characters/human/body/"
SRC = DIR + "char_body_base_male_model_v09_char_body_base_male_v09_skin.png"
OUT = DIR + "char_skin_smooth_v01.png"
SHADED = [  # zone della texture (1024 px) con la barba dipinta
    [(905, 362), (975, 362), (1023, 420), (1023, 660), (975, 708), (905, 704), (915, 650), (935, 620), (938, 590), (935, 560), (950, 528), (935, 500), (938, 470), (930, 440), (915, 410)],
    [(836, 381), (915, 370), (940, 430), (930, 470), (905, 425), (850, 414)],
    [(836, 682), (915, 696), (940, 626), (930, 585), (905, 635), (850, 643)],
    [(340, 40), (440, 40), (440, 84), (340, 84)],
]


def blur(x, radius):
    """Sfocatura per numeri con la virgola: tre medie mobili per verso."""
    k = np.ones(2 * radius + 1, np.float32) / (2 * radius + 1)
    for axis in (0, 1):
        for _ in range(3):
            x = np.apply_along_axis(lambda v: np.convolve(np.pad(v, radius, "edge"), k, "valid"), axis, x)
    return x


skin = np.asarray(Image.open(SRC).convert("RGB")).astype(np.float32)
paint = Image.new("L", (1024, 1024), 0)
draw = ImageDraw.Draw(paint)
for zone in SHADED:
    draw.polygon(zone, fill=255)
draw.ellipse([888, 452, 962, 606], fill=255)   # baffi e pizzetto
draw.polygon([(880, 485), (906, 500), (906, 556), (880, 571)], fill=0)   # il naso
draw.ellipse([919, 505, 943, 553], fill=0)      # le labbra restano
mask = np.asarray(paint.filter(ImageFilter.GaussianBlur(3))).astype(np.float32) / 255
y, x = np.mgrid[0:1024, 0:1024]
clean = (mask < 0.02) & (skin.mean(2) > 165) & (skin[..., 0] - skin[..., 2] > 25)
clean &= ((x > 860) & (y > 300) & (y < 760)) | ((x > 330) & (x < 450) & (y < 140))
clean = clean.astype(np.float32)
tone = np.full_like(skin, (206, 173, 147))
missing = np.ones(clean.shape, bool)
for radius in (8, 18, 45, 90):                  # il colore più vicino vince
    weight = blur(clean, radius)
    near = missing & (weight > 0.02)
    for c in range(3):
        tone[..., c][near] = (blur(skin[..., c] * clean, radius)[near] / weight[near])
    missing &= ~near
grain = np.random.default_rng(3).normal(0, 2.0, clean.shape).astype(np.float32)
for c in range(3):
    tone[..., c] = blur(tone[..., c], 5) + grain
out = skin * (1 - mask[..., None]) + tone * mask[..., None]
Image.fromarray(np.clip(out, 0, 255).astype(np.uint8)).save(OUT)
