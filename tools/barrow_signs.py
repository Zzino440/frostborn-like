"""Segni dei tumuli (docs/dungeon.md → «I segni»): lupo, corvo, serpente, la fascia a catena d'anelli e il cerchio
intrecciato della sala del re (il Fabbro ha il suo: lo stampo di una spada). Disegnati qui a tratti, bianchi su trasparente: lo stesso file serve da incisione nella
pietra (lo shader legge l'alfa) e da icona nei pannelli.
In fondo i segni delle porte (`barrow_door_sign_*`): dicono, ma non tutto, cosa aspetta dall'altra parte.
Uso: python3 -I tools/barrow_signs.py <cartella> [porte]      («porte» = solo quelli)
"""
import math
import os
import sys

from PIL import Image, ImageChops, ImageDraw, ImageFilter

out = sys.argv[1]
SIZE, SCALE = 256, 5
N = SIZE * SCALE


def curve(points, steps=26):
    """Catmull-Rom per i punti dati (x, y, larghezza)."""
    pts = [points[0]] + list(points) + [points[-1]]
    path = []
    for i in range(1, len(pts) - 2):
        p0, p1, p2, p3 = pts[i - 1], pts[i], pts[i + 1], pts[i + 2]
        for s in range(steps):
            t = s / steps
            path.append(tuple(0.5 * ((2 * b) + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3)
                              for a, b, c, d in zip(p0, p1, p2, p3)))
    path.append(pts[-2])
    return path


def stroke(draw, points, fill=255, grow=0.0, steps=26):
    for x, y, w in curve(points, steps * 3):
        r = max(w / 2 + grow, 0.001) * N
        draw.ellipse((x * N - r, y * N - r, x * N + r, y * N + r), fill=fill)


def shape(draw, points, fill=255):
    draw.polygon([(x * N, y * N) for x, y, _ in curve([(x, y, 0) for x, y in points + [points[0]]])], fill=fill)


def corners(draw, points, fill=255):
    draw.polygon([(x * N, y * N) for x, y in points], fill=fill)


def spiral(draw, cx, cy, r0, r1, turns, start, w0, w1, fill):
    steps = int(90 * turns)
    for i in range(steps + 1):
        t = i / steps
        a, r = start + turns * math.tau * t, r0 + (r1 - r0) * t
        w = (w0 + (w1 - w0) * t) / 2 * N
        x, y = (cx + math.cos(a) * r) * N, (cy + math.sin(a) * r) * N
        draw.ellipse((x - w, y - w, x + w, y + w), fill=fill)


def save(mask, name, size=(SIZE, SIZE)):
    mask = mask.resize(size, Image.LANCZOS)
    image = Image.new("RGBA", size, (255, 255, 255, 0))
    image.putalpha(mask)
    image.save(f"{out}/{name}.png")


def new():
    mask = Image.new("L", (N, N), 0)
    return mask, ImageDraw.Draw(mask)


# --- segni delle porte: ognuno dentro un cerchio inciso, tagliato in due dai battenti ----------------------------------------------
def disc(draw, x, y, r, fill=255):
    draw.ellipse([(x - r) * N, (y - r) * N, (x + r) * N, (y + r) * N], fill=fill)


def door_sign(name, draw_it):
    mask, d = new()
    for r, w in ((0.48, 0.02), (0.435, 0.008)):
        d.ellipse([(0.5 - r) * N, (0.5 - r) * N, (0.5 + r) * N, (0.5 + r) * N], outline=255, width=int(w * N))
    draw_it(d)
    save(mask, f"barrow_door_sign_{name}_v01")


def sign_dead(d):            # un teschio senza mandibola: chi non riposa
    shape(d, [(0.50, 0.20), (0.66, 0.24), (0.75, 0.38), (0.72, 0.53), (0.63, 0.60), (0.63, 0.71), (0.50, 0.73), (0.37, 0.71), (0.37, 0.60), (0.28, 0.53), (0.25, 0.38), (0.34, 0.24)])
    for s in (-1, 1):
        shape(d, [(0.5 + s * 0.055, 0.45), (0.5 + s * 0.12, 0.40), (0.5 + s * 0.185, 0.44), (0.5 + s * 0.16, 0.53), (0.5 + s * 0.08, 0.53)], 0)
        stroke(d, [(0.5 + s * 0.065, 0.65, 0.014), (0.5 + s * 0.065, 0.74, 0.014)], fill=0)
    corners(d, [(0.50, 0.52), (0.535, 0.60), (0.465, 0.60)], 0)
    stroke(d, [(0.5, 0.65, 0.014), (0.5, 0.75, 0.014)], fill=0)
    stroke(d, [(0.56, 0.20, 0.012), (0.545, 0.27, 0.014), (0.59, 0.31, 0.012), (0.57, 0.365, 0.007)], fill=0)


def sign_blade(d):           # la lama che pende e tre gocce: il pavimento e i muri non sono fermi
    stroke(d, [(0.50, 0.13, 0.035), (0.50, 0.40, 0.03)])
    disc(d, 0.50, 0.145, 0.042)
    disc(d, 0.50, 0.145, 0.018, 0)
    shape(d, [(0.17, 0.44), (0.27, 0.45), (0.40, 0.40), (0.50, 0.385), (0.60, 0.40), (0.73, 0.45), (0.83, 0.44), (0.74, 0.58), (0.60, 0.665), (0.50, 0.68), (0.40, 0.665), (0.26, 0.58)])
    stroke(d, [(0.29, 0.51, 0.012), (0.40, 0.58, 0.014), (0.50, 0.60, 0.014), (0.60, 0.58, 0.014), (0.71, 0.51, 0.012)], fill=0)
    for x, y in ((0.36, 0.75), (0.50, 0.79), (0.64, 0.75)):
        disc(d, x, y, 0.024)
        corners(d, [(x - 0.021, y - 0.01), (x + 0.021, y - 0.01), (x, y - 0.065)])


def sign_flame(d):           # tre lingue da una fessura
    shape(d, [(0.50, 0.15), (0.57, 0.30), (0.67, 0.42), (0.66, 0.60), (0.57, 0.70), (0.43, 0.70), (0.34, 0.60), (0.35, 0.45), (0.45, 0.33)])
    shape(d, [(0.51, 0.38), (0.565, 0.50), (0.56, 0.60), (0.50, 0.655), (0.44, 0.60), (0.445, 0.51)], 0)
    for s in (-1, 1):
        shape(d, [(0.5 + s * 0.255, 0.36), (0.5 + s * 0.29, 0.52), (0.5 + s * 0.245, 0.66), (0.5 + s * 0.18, 0.66), (0.5 + s * 0.205, 0.52)])
    stroke(d, [(0.22, 0.76, 0.02), (0.50, 0.785, 0.035), (0.78, 0.76, 0.02)])


def sign_eye(d):             # un occhio aperto: qui si guarda, prima di toccare
    shape(d, [(0.13, 0.50), (0.28, 0.36), (0.50, 0.29), (0.72, 0.36), (0.87, 0.50), (0.72, 0.64), (0.50, 0.71), (0.28, 0.64)])
    shape(d, [(0.20, 0.50), (0.32, 0.405), (0.50, 0.35), (0.68, 0.405), (0.80, 0.50), (0.68, 0.595), (0.50, 0.65), (0.32, 0.595)], 0)
    spiral(d, 0.5, 0.5, 0.0, 0.115, 1.8, 0.3, 0.03, 0.032, 255)
    for x, y, dx, dy in ((0.50, 0.24, 0.0, -0.09), (0.30, 0.29, -0.05, -0.075), (0.70, 0.29, 0.05, -0.075)):
        stroke(d, [(x, y, 0.03), (x + dx, y + dy, 0.012)])
    for x, y, dx in ((0.50, 0.77, 0.0), (0.37, 0.745, -0.02), (0.63, 0.745, 0.02)):
        stroke(d, [(x, y, 0.026), (x + dx, y + 0.055, 0.012)])


def sign_hoard(d):           # un bracciale ritorto aperto e tre pezzi d'argento
    for i in range(70):
        a = math.radians(115 + 310 * i / 69)
        r = 0.225 + 0.012 * math.sin(i * 0.9)
        disc(d, 0.5 + math.cos(a) * r, 0.43 + math.sin(a) * r, 0.036)
    for i in range(3, 68, 5):
        a = math.radians(115 + 310 * i / 69)
        stroke(d, [(0.5 + math.cos(a) * 0.187, 0.43 + math.sin(a) * 0.187, 0.012), (0.5 + math.cos(a + 0.13) * 0.268, 0.43 + math.sin(a + 0.13) * 0.268, 0.012)], fill=0)
    for a in (115, 65):
        disc(d, 0.5 + math.cos(math.radians(a)) * 0.225, 0.43 + math.sin(math.radians(a)) * 0.225, 0.055)
    for x, y in ((0.36, 0.79), (0.50, 0.83), (0.64, 0.79)):
        disc(d, x, y, 0.045)
        disc(d, x, y, 0.017, 0)


def sign_axe(d):             # un'ascia barbuta: qualcuno la porta ancora
    stroke(d, [(0.37, 0.86, 0.045), (0.42, 0.62, 0.04), (0.46, 0.38, 0.04), (0.48, 0.15, 0.042)])
    shape(d, [(0.45, 0.235), (0.58, 0.245), (0.73, 0.17), (0.80, 0.30), (0.79, 0.46), (0.70, 0.60), (0.65, 0.50), (0.56, 0.41), (0.44, 0.39)])
    corners(d, [(0.465, 0.24), (0.34, 0.255), (0.33, 0.365), (0.445, 0.385)])
    stroke(d, [(0.70, 0.235, 0.012), (0.745, 0.32, 0.014), (0.735, 0.44, 0.014), (0.69, 0.535, 0.01)], fill=0)
    spiral(d, 0.59, 0.325, 0.0, 0.045, 1.2, 0.5, 0.014, 0.014, 0)
    for y in (0.66, 0.71, 0.76):
        stroke(d, [(0.355, y, 0.012), (0.455, y + 0.02, 0.012)], fill=0)


def sign_crown(d):           # una corona a tre punte sopra due occhi chiusi: chi comanda qui sotto
    corners(d, [(0.22, 0.27), (0.36, 0.41), (0.50, 0.17), (0.64, 0.41), (0.78, 0.27), (0.74, 0.54), (0.26, 0.54)])
    for x, y in ((0.22, 0.25), (0.50, 0.15), (0.78, 0.25)):
        disc(d, x, y, 0.034)
    stroke(d, [(0.29, 0.475, 0.016), (0.50, 0.49, 0.016), (0.71, 0.475, 0.016)], fill=0)
    for s in (-1, 1):
        stroke(d, [(0.5 + s * 0.06, 0.65, 0.018), (0.5 + s * 0.13, 0.70, 0.028), (0.5 + s * 0.21, 0.65, 0.016)])
        for k in range(3):
            stroke(d, [(0.5 + s * (0.085 + 0.045 * k), 0.70, 0.016), (0.5 + s * (0.08 + 0.055 * k), 0.755, 0.008)])


def sign_hand(d):            # una mano aperta con la spirale nel palmo: qui non si combatte
    shape(d, [(0.36, 0.50), (0.64, 0.50), (0.665, 0.66), (0.60, 0.80), (0.42, 0.81), (0.35, 0.68)])
    for x, y, x1, y1 in ((0.395, 0.54, 0.345, 0.27), (0.475, 0.52, 0.455, 0.19), (0.555, 0.52, 0.565, 0.20), (0.625, 0.55, 0.665, 0.29)):
        stroke(d, [(x, y, 0.066), ((x + x1) / 2, (y + y1) / 2, 0.066), (x1, y1, 0.05)])
    stroke(d, [(0.39, 0.72, 0.07), (0.29, 0.60, 0.066), (0.23, 0.47, 0.05)])
    spiral(d, 0.505, 0.655, 0.0, 0.082, 1.6, 0.2, 0.02, 0.022, 0)


def sign_worn(d):            # quello che c'era è stato grattato via
    for x0, y0, x1, y1, w in ((0.24, 0.30, 0.70, 0.78, 0.042), (0.33, 0.22, 0.79, 0.67, 0.036), (0.21, 0.47, 0.52, 0.80, 0.03), (0.50, 0.23, 0.80, 0.52, 0.028), (0.68, 0.25, 0.30, 0.70, 0.024)):
        stroke(d, [(x0, y0, w * 0.3), (x0 * 0.6 + x1 * 0.4 + 0.012, y0 * 0.6 + y1 * 0.4 - 0.012, w), (x1, y1, w * 0.2)])


for name, draw_it in (("dead", sign_dead), ("blade", sign_blade), ("flame", sign_flame), ("eye", sign_eye), ("hoard", sign_hoard), ("axe", sign_axe),
                      ("crown", sign_crown), ("hand", sign_hand), ("worn", sign_worn)):
    door_sign(name, draw_it)
if len(sys.argv) > 2 and sys.argv[2] == "porte":
    sys.exit()


# --- serpente: un nodo che si morde quasi la coda -------------------------------------------------------------------
mask, d = new()
body = [(0.17, 0.80, 0.02), (0.30, 0.88, 0.05), (0.47, 0.84, 0.075), (0.56, 0.70, 0.09), (0.46, 0.56, 0.1), (0.29, 0.50, 0.105),
        (0.20, 0.36, 0.105), (0.30, 0.22, 0.105), (0.48, 0.24, 0.105), (0.56, 0.40, 0.105), (0.60, 0.56, 0.105), (0.74, 0.64, 0.1),
        (0.84, 0.52, 0.095), (0.80, 0.36, 0.085), (0.72, 0.27, 0.08)]
stroke(d, body[:10])
stroke(d, body[8:], fill=0, grow=0.032)      # il secondo giro passa sopra il primo
stroke(d, body[7:])
shape(d, [(0.80, 0.33), (0.72, 0.13), (0.55, 0.075), (0.53, 0.14), (0.60, 0.19), (0.545, 0.225), (0.62, 0.30)])
d.ellipse([(0.665 - 0.019) * N, (0.17 - 0.019) * N, (0.665 + 0.019) * N, (0.17 + 0.019) * N], fill=0)
stroke(d, [(0.535, 0.185, 0.014), (0.46, 0.17, 0.014), (0.41, 0.125, 0.008)])
stroke(d, [(0.47, 0.172, 0.012), (0.42, 0.205, 0.007)])
for x, y, a in ((0.225, 0.40, 0.3), (0.33, 0.225, 1.2), (0.50, 0.27, 2.2), (0.57, 0.47, 2.9), (0.70, 0.63, 1.9), (0.835, 0.47, 0.2), (0.39, 0.53, 1.2), (0.545, 0.76, -0.4)):
    stroke(d, [(x - math.cos(a) * 0.03, y - math.sin(a) * 0.03, 0.012), (x + math.cos(a) * 0.03, y + math.sin(a) * 0.03, 0.012)], fill=0)
save(mask, "barrow_sign_serpent_v01")

# --- corvo: di profilo, ala a tre penne col ricciolo sulla spalla ----------------------------------------------------------
mask, d = new()
shape(d, [(0.33, 0.21), (0.44, 0.19), (0.53, 0.29), (0.68, 0.42), (0.80, 0.60), (0.74, 0.70), (0.58, 0.74), (0.42, 0.69), (0.32, 0.55), (0.29, 0.36)])
shape(d, [(0.42, 0.17), (0.33, 0.13), (0.24, 0.17), (0.215, 0.27), (0.27, 0.36), (0.38, 0.38), (0.47, 0.29)])
shape(d, [(0.26, 0.19), (0.13, 0.215), (0.045, 0.32), (0.10, 0.315), (0.16, 0.295), (0.255, 0.31)])
corners(d, [(0.70, 0.52), (0.955, 0.72), (0.90, 0.765), (0.93, 0.84), (0.845, 0.825), (0.84, 0.90), (0.755, 0.855), (0.60, 0.70)])
for x in (0.47, 0.585):
    stroke(d, [(x, 0.70, 0.035), (x - 0.015, 0.80, 0.03), (x - 0.02, 0.87, 0.028)])
    for dx, dy in ((-0.085, 0.045), (-0.02, 0.06), (0.05, 0.045)):
        stroke(d, [(x - 0.02, 0.865, 0.026), (x - 0.02 + dx, 0.865 + dy, 0.01)])
d.ellipse([(0.295 - 0.021) * N, (0.225 - 0.021) * N, (0.295 + 0.021) * N, (0.225 + 0.021) * N], fill=0)
stroke(d, [(0.075, 0.313, 0.012), (0.17, 0.262, 0.013), (0.262, 0.262, 0.013)], fill=0)
spiral(d, 0.475, 0.425, 0.0, 0.085, 1.35, 0.4, 0.02, 0.02, 0)
stroke(d, [(0.555, 0.40, 0.02), (0.68, 0.50, 0.02), (0.80, 0.64, 0.018), (0.895, 0.755, 0.014)], fill=0)
stroke(d, [(0.50, 0.51, 0.02), (0.62, 0.58, 0.02), (0.74, 0.70, 0.018), (0.83, 0.815, 0.014)], fill=0)
stroke(d, [(0.41, 0.50, 0.02), (0.48, 0.605, 0.02), (0.60, 0.665, 0.018)], fill=0)
save(mask, "barrow_sign_raven_v01")

# --- lupo: testa di profilo a fauci aperte -----------------------------------------------------------------------------------------
mask, d = new()
shape(d, [(0.06, 0.36), (0.09, 0.29), (0.25, 0.27), (0.38, 0.19), (0.52, 0.19), (0.68, 0.30), (0.80, 0.48), (0.86, 0.70), (0.85, 0.90), (0.66, 0.90),
          (0.47, 0.88), (0.43, 0.76), (0.37, 0.70), (0.42, 0.60), (0.34, 0.50), (0.22, 0.45), (0.10, 0.44)])
corners(d, [(0.46, 0.24), (0.50, 0.035), (0.60, 0.13), (0.665, 0.30)])
corners(d, [(0.60, 0.25), (0.73, 0.09), (0.755, 0.24), (0.745, 0.42)])
shape(d, [(0.45, 0.66), (0.33, 0.69), (0.20, 0.665), (0.115, 0.62), (0.115, 0.68), (0.18, 0.755), (0.31, 0.81), (0.46, 0.82)])   # mascella
for x, y, dx, h in ((0.115, 0.43, 0.022, 0.105), (0.215, 0.445, 0.02, 0.075), (0.30, 0.485, 0.02, 0.07)):
    corners(d, [(x - dx, y - 0.01), (x + dx, y - 0.01), (x + 0.004, y + h)])
for x, y, dx, h in ((0.15, 0.665, 0.018, 0.085), (0.235, 0.69, 0.016, 0.06), (0.31, 0.70, 0.015, 0.05)):
    corners(d, [(x - dx, y), (x + dx, y), (x - 0.004, y - h)])
corners(d, [(0.80, 0.50), (0.95, 0.60), (0.85, 0.66), (0.96, 0.77), (0.85, 0.80), (0.93, 0.93), (0.80, 0.90)])
corners(d, [(0.315, 0.325), (0.42, 0.285), (0.445, 0.325), (0.39, 0.36)], fill=0)
stroke(d, [(0.10, 0.335, 0.016), (0.135, 0.355, 0.012)], fill=0)
stroke(d, [(0.17, 0.39, 0.014), (0.29, 0.42, 0.016), (0.39, 0.485, 0.018), (0.455, 0.57, 0.018)], fill=0)
spiral(d, 0.60, 0.585, 0.0, 0.10, 1.5, 2.6, 0.021, 0.021, 0)
stroke(d, [(0.70, 0.565, 0.02), (0.73, 0.70, 0.021), (0.70, 0.86, 0.018)], fill=0)
stroke(d, [(0.55, 0.705, 0.018), (0.585, 0.78, 0.02), (0.57, 0.88, 0.016)], fill=0)
stroke(d, [(0.52, 0.10, 0.013), (0.555, 0.18, 0.015), (0.60, 0.26, 0.012)], fill=0)
save(mask, "barrow_sign_wolf_v01")

# --- fascia a catena d'anelli: si ripete in orizzontale ogni 256 px -------------------------------------------------------------------------
W, H = 256 * SCALE, 64 * SCALE
band = Image.new("L", (W, H), 0)
d = ImageDraw.Draw(band)
for y0, y1 in ((0.03, 0.09), (0.91, 0.97)):
    d.rectangle([0, y0 * H, W, y1 * H], fill=255)
layers = []
for phase in (0, 1):      # due nastri a onda, sopra e sotto a turno
    layer = Image.new("L", (W, H), 0)
    ld = ImageDraw.Draw(layer)
    for i in range(W * 2):
        t = i / (W * 2)
        x, y = t * W, H * (0.5 + 0.27 * math.sin(t * math.tau * 2 + phase * math.pi))
        r = 0.075 * H
        ld.ellipse((x - r, y - r, x + r, y + r), fill=255)
    layers.append(layer)
halo = layers[1].filter(ImageFilter.MaxFilter(int(0.05 * H) | 1))
first = ImageChops.multiply(layers[0], ImageChops.invert(halo))
over = Image.new("L", (W, H), 0)
od = ImageDraw.Draw(over)
for k in range(4):        # a ogni secondo incrocio passa sopra il primo nastro
    if k % 2:
        od.rectangle([(k - 0.5) / 4 * W, 0, (k + 0.5) / 4 * W, H], fill=255)
halo0 = layers[0].filter(ImageFilter.MaxFilter(int(0.05 * H) | 1))
a = ImageChops.lighter(first, layers[1])
b = ImageChops.lighter(layers[0], ImageChops.multiply(layers[1], ImageChops.invert(halo0)))
band.paste(ImageChops.lighter(band, Image.composite(b, a, over)))
d = ImageDraw.Draw(band)
for k in range(2):        # anelli attorno ai rombi
    cx = (k + 0.5) / 2 * W - W / 8 * 0
    for sx in (-W, 0, W):
        d.ellipse([cx + sx - 0.17 * H - W / 4 * 0, 0.33 * H, cx + sx + 0.17 * H, 0.67 * H], outline=255, width=int(0.055 * H))
save(band, "barrow_band_v01", (256, 64))

# --- cerchio della sala del re: due nastri intrecciati fra due cerchi ------------------------------------------------------------------------------
BIG = 512 * 3
c = BIG / 2
WAVES = 12


def ribbon(phase, a0, a1, grow, fill, target):
    steps = int(2600 * (a1 - a0) / math.tau) + 2
    for i in range(steps):
        a = a0 + (a1 - a0) * i / (steps - 1)
        r = 0.408 + 0.05 * math.sin(a * WAVES / 2 * 2 + phase)
        x, y = c + math.cos(a) * r * BIG, c + math.sin(a) * r * BIG
        w = (0.011 + grow) * BIG
        target.ellipse((x - w, y - w, x + w, y + w), fill=fill)


def braided():
    """La fascia intrecciata, uguale per tutti i re: in mezzo ognuno ha il suo disegno."""
    ring = Image.new("L", (BIG, BIG), 0)
    d = ImageDraw.Draw(ring)
    for r, w in ((0.485, 0.012), (0.33, 0.012), (0.30, 0.006)):
        d.ellipse([c - r * BIG, c - r * BIG, c + r * BIG, c + r * BIG], outline=255, width=int(w * BIG))
    ribbon(0, 0, math.tau, 0, 255, d)
    ribbon(math.pi, 0, math.tau, 0.008, 0, d)
    ribbon(math.pi, 0, math.tau, 0, 255, d)
    for k in range(WAVES):    # incroci pari: di nuovo sopra il primo nastro
        a = k * math.tau / WAVES
        ribbon(0, a - 0.085, a + 0.085, 0.008, 0, d)
        ribbon(0, a - 0.12, a + 0.12, 0, 255, d)
    return ring, d


ring, d = braided()
for k in range(8):        # raggi dal centro
    a = k * math.tau / 8
    for r0, r1, w in ((0.06, 0.27, 0.0045),):
        d.line([c + math.cos(a) * r0 * BIG, c + math.sin(a) * r0 * BIG, c + math.cos(a) * r1 * BIG, c + math.sin(a) * r1 * BIG], fill=255, width=int(w * 2 * BIG))
    for s in (-1, 1):
        r = 0.2
        x, y = c + math.cos(a) * r * BIG, c + math.sin(a) * r * BIG
        d.line([x, y, x + math.cos(a + s * 0.7) * 0.055 * BIG, y + math.sin(a + s * 0.7) * 0.055 * BIG], fill=255, width=int(0.009 * BIG))
d.ellipse([c - 0.05 * BIG, c - 0.05 * BIG, c + 0.05 * BIG, c + 0.05 * BIG], outline=255, width=int(0.01 * BIG))
save(ring, "barrow_ring_v01", (512, 512))

# --- il cerchio del Fabbro: lo stampo di una spada enorme, l'elsa verso il sarcofago e la punta verso chi entra; il metallo ci arriva da due
# canali ai lati dell'elsa ----------------------------------------------------------------------------------------------------------------------
ring, d = braided()


def groove(points, w=0.011):
    for (x0, y0), (x1, y1) in zip(points, points[1:]):
        d.line([c + x0 * BIG, c + y0 * BIG, c + x1 * BIG, c + y1 * BIG], fill=255, width=int(w * BIG))
        for x, y in ((x0, y0), (x1, y1)):
            r = w / 2 * BIG
            d.ellipse([c + x * BIG - r, c + y * BIG - r, c + x * BIG + r, c + y * BIG + r], fill=255)


for s in (-1, 1):
    groove([(0, 0.27), (s * 0.034, 0.21), (s * 0.05, 0.1), (s * 0.058, -0.128)])                                           # filo della lama
    groove([(0, 0.2), (s * 0.017, 0.175), (s * 0.025, -0.118)], 0.005)                                                     # sgusciatura
    groove([(0, -0.128), (s * 0.1, -0.128), (s * 0.112, -0.146), (s * 0.1, -0.166), (0, -0.166)])                          # guardia
    groove([(s * 0.02, -0.166), (s * 0.018, -0.222)])                                                                      # impugnatura
    groove([(0, -0.222), (s * 0.05, -0.222), (s * 0.052, -0.24), (s * 0.03, -0.262), (0, -0.27)])                          # pomo
    groove([(s * 0.193, -0.23), (s * 0.15, -0.18), (s * 0.112, -0.146)], 0.009)                                            # canale di colata
    groove([(s * 0.011 * math.sin(i * 0.42), -0.112 + i * 0.0068) for i in range(40)], 0.0055)                             # i ferri ritorti nella lama
for y in (-0.18, -0.194, -0.208):
    groove([(-0.018, y - 0.004), (0.018, y + 0.004)], 0.005)
# il metallo nello stampo ha la crosta della colata, scritta nel colore (negli altri segni è bianco pieno): 4 m per ripetizione su un cerchio di 7,4
skin = Image.open(os.path.join(os.path.dirname(__file__), "../assets/environment/barrow/barrow_melt_v02.png")).split()[0].resize((277, 277), Image.LANCZOS)
crust = Image.new("L", (512, 512))
for x in range(0, 512, 277):
    for y in range(0, 512, 277):
        crust.paste(skin, (x, y))
crust = crust.point(lambda v: int(255 * min(max(1.5 - v / 255 * 1.9, 0.1), 1.0)))
Image.merge("RGBA", (crust, crust, crust, ring.resize((512, 512), Image.LANCZOS))).save(f"{out}/barrow_ring_smith_v01.png")
