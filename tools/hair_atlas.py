"""Texture unica di capelli e barbe (tools/blender/hair_styles.py): grigio chiaro da tingere con CharacterAppearance.hair_color.

    python tools/hair_atlas.py <cartella>      → char_hair_color_v01.png (RGBA), char_hair_normal_v01.png; char_hair_sheet.png per guardarla

In alto il fondo pettinato (righe SHELL), ripetibile in orizzontale: radice in alto, punta in basso. Il suo alfa non è un ritaglio
ma quanto resiste ogni pelo: moltiplicato per l'alfa dei vertici (1 dentro, 0,5 sul bordo) il fondo finisce pelo per pelo.
In basso COUNT ciocche staccate (righe LOCKS), radice sfrangiata e punta sottile; l'ultima è rada, per i ciuffi al vento.
"""
import math
import random
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

W, H, SS = 1024, 512, 3
SHELL, LOCKS, COUNT = (0, 204), (212, 512), 10
RAMP = ((0, .40), (.10, .50), (.35, .66), (.70, .83), (1, .98))          # luce (lineare) dalla radice alla punta
srgb = lambda c: np.where(c <= .0031308, c * 12.92, 1.055 * np.clip(c, 1e-9, None) ** (1 / 2.4) - .055)
ramp = lambda t: np.interp(t, [r[0] for r in RAMP], [r[1] for r in RAMP])


class Paint:
    def __init__(self, h, base=0., alpha=0.):
        self.h = h
        self.im = [Image.new("RGB", (W * SS, h * SS), tuple([int(255 * srgb(np.array(base)))] * 3)),
                   Image.new("L", (W * SS, h * SS), int(255 * alpha)), Image.new("L", (W * SS, h * SS), int(60 * (alpha > 0)))]
        self.d = [ImageDraw.Draw(i) for i in self.im]

    def shadow(self, pts, k, wrap):
        """Ombra di una ciocca su quelle già dipinte."""
        for off in ((-W, 0, W) if wrap else (0,)):
            q = [((x + off) * SS, y * SS) for x, y in pts]
            x0, x1 = max(0, int(min(p[0] for p in q))), min(W * SS, int(max(p[0] for p in q)) + 1)
            y0, y1 = max(0, int(min(p[1] for p in q))), min(self.h * SS, int(max(p[1] for p in q)) + 1)
            if x1 > x0 and y1 > y0:
                m = Image.new("L", (x1 - x0, y1 - y0), 0)
                ImageDraw.Draw(m).polygon([(x - x0, y - y0) for x, y in q], fill=int(255 * k))
                self.im[0].paste((62, 58, 55), (x0, y0), m)

    def hair(self, x, y, w, light, warm, z, a, wrap):
        """Un pelo: linea x, y con spessore w e luce lungo il pelo, altezza z per il rilievo."""
        tx, ty = np.gradient(x), np.gradient(y)
        l = np.hypot(tx, ty) + 1e-6
        nx, ny = -ty / l * w / 2, tx / l * w / 2
        col = np.clip(srgb(np.clip(light, 0, 1)[:, None] * np.array([1 + warm, 1, 1 - warm])), 0, 1) * 255
        for off in ((-W, 0, W) if wrap else (0,)):
            if x.max() + off < -9 or x.min() + off > W + 9:
                continue
            X = x + off
            for i in range(len(x) - 1):
                q = [((X[i] + nx[i]) * SS, (y[i] + ny[i]) * SS), ((X[i + 1] + nx[i + 1]) * SS, (y[i + 1] + ny[i + 1]) * SS),
                     ((X[i + 1] - nx[i + 1]) * SS, (y[i + 1] - ny[i + 1]) * SS), ((X[i] - nx[i]) * SS, (y[i] - ny[i]) * SS)]
                c = tuple(int(v) for v in (col[i] + col[i + 1]) / 2)
                self.d[0].polygon(q, fill=c)
                self.d[0].line(q[:2], fill=tuple(int(v * .80) for v in c))
                self.d[1].polygon(q, fill=int(255 * a))
                self.d[2].polygon(q, fill=int(255 * min(1, z * (1 - .25 * i / len(x)))))
                self.d[2].line(q[:2], fill=int(255 * z * .55))

    def tuft(self, rnd, axis, y0, l, w, n, th, tone, z, alpha, wrap, root=.75, start=.0, point=.94, shade=.35, seg=11, calm=0.):
        """Un ciuffo di n peli che si stringono in una punta sola: axis(t) la linea di mezzo, largo w a un quarto."""
        wide = lambda t: (root + (1 - root) * np.minimum(1, t / .25) ** .8) * (1 - point * np.clip((t - .30) / .70, 0, 1) ** 1.25)
        t = np.linspace(0, 1, 10)
        if shade:
            self.shadow([(axis(v) - wide(v) * w * .56 + .8, y0 + l * v + 2) for v in t]
                        + [(axis(v) + wide(v) * w * .62 + 2, y0 + l * v + 2) for v in t[::-1]], shade, wrap)
        us = [(i + .5) / n * 2 - 1 + rnd.uniform(-.08, .08) for i in range(n)]
        us.sort(key=lambda u: -abs(u) + rnd.uniform(-.5, .5))             # prima i peli di fuori, sopra quelli di mezzo
        for u in us:
            t0 = start * rnd.random()
            t = np.linspace(t0, 1, seg)
            ll = l * (1 - .16 * abs(u) ** 1.5) * rnd.uniform(.88, 1.03)
            bend = rnd.uniform(-.09, .09) * w
            x = np.array([axis(v) for v in t]) + u * w / 2 * wide(t) + bend * t ** 2
            k = tone * rnd.uniform(.78, 1.20) * (1 - .16 * u * u)
            self.hair(x, y0 + ll * t, th * (1 - .62 * t ** 1.7) * rnd.uniform(.8, 1.2), (ramp(t) * (1 - calm) + (.54 + .20 * t) * calm) * k, .015 + .03 * rnd.random(),
                      z * (1 - .4 * u * u), alpha(rnd), wrap)

    def done(self):
        rgb, a, z = (np.asarray(i.resize((W, self.h), Image.LANCZOS), float) / 255 for i in self.im)
        return rgb, a, z


def shell(rnd):
    """Fondo: ciocche che si coprono come tegole, quelle davanti (in alto) sopra."""
    h = SHELL[1] - SHELL[0]
    p = Paint(h, .28, .62)
    ks = [(k, rnd.uniform(.4, 1), rnd.uniform(0, 6.28)) for k in (1, 2, 3, 5)]
    sway = lambda x, y: sum(a * math.sin(2 * math.pi * k * x / W + f + y / h * 1.6) for k, a, f in ks) * 7
    for y in sorted((rnd.uniform(-.95, .90) * h for _ in range(560)), reverse=True):
        x0, l, bow = rnd.uniform(0, W), h * rnd.uniform(.80, 1.35), rnd.uniform(-9, 9)
        ax = lambda t, x0=x0, l=l, y=y, bow=bow: x0 + sway(x0, y + l * t) - sway(x0, y) + bow * math.sin(3.1 * t)
        p.tuft(rnd, ax, y, l, rnd.uniform(16, 34), rnd.randint(9, 15), rnd.uniform(2.0, 2.9), rnd.uniform(.80, 1.14),
               rnd.uniform(.45, 1), lambda r: .62 + .38 * r.random() ** 1.3, True, root=.6, start=.12, shade=.26, point=.80, calm=.75)
    return p.done()


def locks(rnd):
    h = LOCKS[1] - LOCKS[0]
    p = Paint(h)
    c = W / COUNT
    #        larghezza, punte, onda, lunghezze delle punte, peli
    kinds = [(.86, 4, .05, .80, 13), (.80, 3, -.09, .74, 15), (.88, 5, .03, .82, 11), (.70, 3, .13, .80, 13), (.62, 2, -.07, .86, 16),
             (.84, 4, -.13, .74, 12), (.66, 3, .09, .84, 13), (.52, 2, .16, .88, 14), (.90, 6, -.02, .78, 10), (.72, 6, .10, .80, 3)]
    for k, (wide, tips, wave, least, n) in enumerate(kinds):
        cx, ph, thin = c * (k + .5), rnd.uniform(0, 6.28), k == COUNT - 1
        spine = lambda t, wave=wave, ph=ph: wave * c * (math.sin(2.6 * t + .3) * t) + .022 * c * math.sin(5 * t + ph) * t
        layers = ((1.0, 1.),) if thin else ((.86, .66), (1.0, 1.))
        for part, light in layers:
            us = [(i + .5) / tips * 2 - 1 for i in range(tips)]
            us.sort(key=lambda u: -abs(u) + rnd.uniform(-.4, .4))
            for u in us:
                keep, q = rnd.uniform(.50, .74), rnd.uniform(-.03, .03) * c
                ax = lambda t, u=u, keep=keep, q=q: cx + spine(t) + u * wide * c * .33 * (1 - keep * t ** 1.4) + q * math.sin(3 * t)
                p.tuft(rnd, ax, 3 + 14 * u * u + rnd.uniform(0, 7), (h - 17) * part * rnd.uniform(least, 1.0) * (1 - .10 * abs(u)), wide * c / tips * rnd.uniform(1.25, 1.55) * (.6 if thin else 1),
                       n if part == 1. else n - 2, 2.6 if not thin else 1.9, light * rnd.uniform(.88, 1.12), .55 + .4 * light * (1 - .3 * abs(u)),
                       lambda r: 1., False, root=.50, start=.13 if not thin else .3, shade=0 if thin else .34, seg=15)
    return p.done()


def bleed(rgb, a):
    """Il colore dei peli si allarga sotto il trasparente: niente aloni nelle versioni rimpicciolite."""
    out, k = rgb * a[..., None], a.copy()
    acc, w = out.copy(), k.copy()
    for s in (1, 2, 4, 8, 16, 32):
        spread = lambda v: sum(np.roll(v, (dy * s, dx * s), (0, 1)) for dy in (-1, 0, 1) for dx in (-1, 0, 1))
        o2, k2 = spread(out), spread(k)
        m = w < 1e-3
        acc[m], w[m] = o2[m], k2[m]
        out, k = o2, k2
    return acc / np.clip(w, 1e-6, None)[..., None]


def main(out):
    rnd = random.Random(4)
    rgb, a, z = np.zeros((H, W, 3)), np.zeros((H, W)), np.zeros((H, W))
    for (y0, y1), (c, al, he) in ((SHELL, shell(rnd)), (LOCKS, locks(rnd))):
        rgb[y0:y1], a[y0:y1], z[y0:y1] = c, al, he
    rgb[SHELL[1]:LOCKS[0]] = rgb[SHELL[1] - 1]                             # tra le due fasce il fondo continua: niente riga scura nelle versioni piccole
    low = slice(LOCKS[0], H)
    a[low] = np.clip(a[low] * 1.15 - .04, 0, 1)
    rgb[low] = bleed(rgb[low], a[low])
    zz = np.asarray(Image.fromarray((np.clip(z, 0, 1) * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(.7)), float) / 255
    gx, gy = (np.roll(zz, -1, 1) - np.roll(zz, 1, 1)) * 1.7, (np.roll(zz, -1, 0) - np.roll(zz, 1, 0)) * .7
    n = np.stack([-gx, gy, np.ones_like(gx)], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    n[a < .05] = (0, 0, 1)
    im = Image.fromarray((np.clip(np.dstack([rgb, a]), 0, 1) * 255).round().astype(np.uint8), "RGBA")
    im.save(out + "/char_hair_color_v01.png")
    Image.fromarray(((n * .5 + .5) * 255).round().astype(np.uint8), "RGB").save(out + "/char_hair_normal_v01.png")
    q = np.asarray(im)
    bg = np.array((96, 120, 150))
    hard = np.where((q[..., 3] >= 128)[..., None], q[..., :3], bg).astype(np.uint8)
    small = []
    for k in (4, 8):
        s = np.asarray(im.resize((W // k, H // k), Image.BOX))
        s = np.where((s[..., 3] >= 128)[..., None], s[..., :3], bg).astype(np.uint8)
        small.append(np.asarray(Image.fromarray(s).resize((W // 2, H // 2), Image.NEAREST)))
    Image.fromarray(np.concatenate([hard, np.concatenate(small, 1)], 0)).save(out + "/char_hair_sheet.png")
    shown = q[:SHELL[1], :, :3].reshape(-1, 3)
    print("ATLAS mediana del fondo %s, delle ciocche %s" % (np.median(shown, 0), np.median(q[low][q[low][..., 3] > 200][:, :3], 0)))


main(sys.argv[1])
