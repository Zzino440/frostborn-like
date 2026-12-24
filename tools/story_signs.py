"""Segni dei cartelli della storia (docs/progression.md → «La storia»), nello stile di quelli delle porte dei tumuli
(tools/barrow_signs.py): bianchi su trasparente, dentro il doppio cerchio inciso. Gli altri cartelli usano proprio quelli.
Uso: python3 -I tools/story_signs.py assets/ui/story
"""
import math
import sys

from PIL import Image, ImageDraw

out = sys.argv[1]
SIZE, SCALE = 256, 5
N = SIZE * SCALE


def curve(points, steps=26):
    """Catmull-Rom per i punti dati (x, y, larghezza)."""
    pts = [points[0]] + list(points) + [points[-1]]
    path = []
    for i in range(1, len(pts) - 2):
        p0, p1, p2, p3 = pts[i - 1:i + 3]
        for s in range(steps):
            t = s / steps
            path.append(tuple(0.5 * ((2 * b) + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3)
                              for a, b, c, d in zip(p0, p1, p2, p3)))
    path.append(pts[-2])
    return path


def stroke(d, points, fill=255):
    for x, y, w in curve(points, 80):
        disc(d, x, y, max(w / 2, 0.001), fill)


def shape(d, points, fill=255):
    d.polygon([(x * N, y * N) for x, y, _ in curve([(x, y, 0) for x, y in points + [points[0]]])], fill=fill)


def corners(d, points, fill=255):
    d.polygon([(x * N, y * N) for x, y in points], fill=fill)


def disc(d, x, y, r, fill=255):
    d.ellipse([(x - r) * N, (y - r) * N, (x + r) * N, (y + r) * N], fill=fill)


def spiral(d, cx, cy, r0, r1, turns, start, w, fill):
    for i in range(int(90 * turns) + 1):
        t = i / int(90 * turns)
        a, r = start + turns * math.tau * t, r0 + (r1 - r0) * t
        disc(d, cx + math.cos(a) * r, cy + math.sin(a) * r, w / 2, fill)


def turned(points, angle, cx=0.5, cy=0.5):
    c, s = math.cos(angle), math.sin(angle)
    return [(cx + (p[0] - cx) * c - (p[1] - cy) * s, cy + (p[0] - cx) * s + (p[1] - cy) * c, *p[2:]) for p in points]


def helmet(d):               # un elmo a occhiale, vuoto: dagli occhi si vede solo il buio
    shape(d, [(0.50, 0.17), (0.62, 0.21), (0.71, 0.31), (0.745, 0.45), (0.745, 0.52), (0.62, 0.545), (0.5, 0.55), (0.38, 0.545), (0.255, 0.52), (0.255, 0.45), (0.29, 0.31), (0.38, 0.21)])
    for s in (-1, 1):
        disc(d, 0.5 + s * 0.125, 0.575, 0.105)
        disc(d, 0.5 + s * 0.125, 0.575, 0.066, 0)
        stroke(d, [(0.5 + s * 0.075, 0.20, 0.012), (0.5 + s * 0.12, 0.30, 0.013), (0.5 + s * 0.14, 0.415, 0.013)], 0)
        corners(d, [(0.5 + s * 0.255, 0.545), (0.5 + s * 0.205, 0.60), (0.5 + s * 0.19, 0.76), (0.5 + s * 0.235, 0.71)])      # guance
    corners(d, [(0.47, 0.50), (0.53, 0.50), (0.525, 0.72), (0.5, 0.765), (0.475, 0.72)])                                      # nasale
    stroke(d, [(0.262, 0.455, 0.016), (0.38, 0.474, 0.016), (0.5, 0.478, 0.016), (0.62, 0.474, 0.016), (0.738, 0.455, 0.016)], 0)
    spiral(d, 0.5, 0.345, 0.004, 0.038, 1.6, 0.5, 0.013, 0)


def hammer(d):               # il martello del Fabbro sopra la barra che batte da sempre
    a = -0.62
    corners(d, [p[:2] for p in turned([(0.475, 0.30), (0.525, 0.30), (0.53, 0.76), (0.47, 0.76)], a, 0.5, 0.42)])
    corners(d, [p[:2] for p in turned([(0.33, 0.20), (0.64, 0.20), (0.70, 0.255), (0.70, 0.30), (0.64, 0.35), (0.33, 0.35)], a, 0.5, 0.42)])
    for y in (0.56, 0.60, 0.64):
        stroke(d, turned([(0.46, y, 0.011), (0.54, y + 0.012, 0.011)], a, 0.5, 0.42), 0)
    stroke(d, turned([(0.375, 0.21, 0.013), (0.375, 0.34, 0.013)], a, 0.5, 0.42), 0)
    x, y = turned([(0.515, 0.275)], a, 0.5, 0.42)[0][:2]
    spiral(d, x, y, 0.003, 0.036, 1.6, 0.0, 0.012, 0)
    corners(d, [(0.24, 0.755), (0.55, 0.755), (0.60, 0.785), (0.55, 0.815), (0.24, 0.815)])
    for sx, sy in ((0.27, 0.60), (0.20, 0.68), (0.33, 0.665)):                                                                 # scintille
        corners(d, [(sx, sy - 0.034), (sx + 0.013, sy), (sx, sy + 0.034), (sx - 0.013, sy)])


def frost(d):                # un cristallo di neve a sei punte
    for i in range(6):
        a = i * math.pi / 3
        for part in ([(0.5, 0.44, 0.03), (0.5, 0.18, 0.022)], [(0.5, 0.30, 0.018), (0.435, 0.235, 0.012)], [(0.5, 0.30, 0.018), (0.565, 0.235, 0.012)],
                     [(0.5, 0.385, 0.018), (0.455, 0.335, 0.012)], [(0.5, 0.385, 0.018), (0.545, 0.335, 0.012)]):
            stroke(d, turned(part, a))
        corners(d, [p[:2] for p in turned([(0.5, 0.13), (0.518, 0.17), (0.5, 0.205), (0.482, 0.17)], a)])
    disc(d, 0.5, 0.5, 0.066)
    spiral(d, 0.5, 0.5, 0.003, 0.042, 1.6, 0.0, 0.012, 0)


def bow(d):                  # l'arco teso del Cacciatore: non rincorre, prende la mira
    limb = [(0.40, 0.17, 0.016), (0.53, 0.22, 0.028), (0.63, 0.34, 0.034), (0.665, 0.5, 0.040), (0.63, 0.66, 0.034), (0.53, 0.78, 0.028), (0.40, 0.83, 0.016)]
    stroke(d, limb)
    for y0, y1 in ((0.17, 0.5), (0.83, 0.5)):
        stroke(d, [(0.405, y0, 0.010), (0.30, y1, 0.010)])
    stroke(d, [(0.665, 0.465, 0.010), (0.665, 0.535, 0.010)], 0)
    stroke(d, [(0.28, 0.5, 0.017), (0.74, 0.5, 0.017)])
    corners(d, [(0.72, 0.452), (0.82, 0.5), (0.72, 0.548), (0.745, 0.5)])
    for x in (0.245, 0.275, 0.305):
        for s in (-1, 1):
            stroke(d, [(x + 0.02, 0.5, 0.010), (x - 0.02, 0.5 + s * 0.042, 0.008)])


for draw_it in (helmet, hammer, frost, bow):
    mask = Image.new("L", (N, N), 0)
    d = ImageDraw.Draw(mask)
    for r, w in ((0.48, 0.02), (0.435, 0.008)):
        d.ellipse([(0.5 - r) * N, (0.5 - r) * N, (0.5 + r) * N, (0.5 + r) * N], outline=255, width=int(w * N))
    draw_it(d)
    image = Image.new("RGBA", (SIZE, SIZE), (255, 255, 255, 0))
    image.putalpha(mask.resize((SIZE, SIZE), Image.LANCZOS))
    image.save(f"{out}/story_sign_{draw_it.__name__}_v01.png")
