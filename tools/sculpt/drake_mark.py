"""Il drago acciambellato che il drago di fuoco brucia a terra (`HornMark`): `python tools/sculpt/drake_mark.py <out.png>`. Campo di distanza, 128 px: il bordo sta a 0,5."""
import sys

import numpy as np
from PIL import Image

SIDE, SOFT = 128, .075
u, w = np.meshgrid((np.arange(SIDE) + .5) / SIDE - .5, .5 - (np.arange(SIDE) + .5) / SIDE)
d = np.full(u.shape, 9.0)


def line(dots):
    global d
    for (ax, ay, ar), (bx, by, br) in zip(dots, dots[1:]):
        t = np.clip(((u - ax) * (bx - ax) + (w - ay) * (by - ay)) / ((bx - ax) ** 2 + (by - ay) ** 2), 0, 1)
        d = np.minimum(d, np.hypot(u - ax - t * (bx - ax), w - ay - t * (by - ay)) - ar - t * (br - ar))


ring = lambda a, r: (np.sin(a) * r, np.cos(a) * r)
turn = np.linspace(.30, 2 * np.pi + .62, 90)                                           # dal collo alla coda, che finisce dentro il cerchio
far = np.interp(turn, (.30, 4.6, 2 * np.pi + .62), (.335, .335, .185))
thick = np.interp(turn, (.30, 1.2, 3.6, 2 * np.pi + .62), (.036, .050, .040, .006))
line([(*ring(a, r), k) for a, r, k in zip(turn, far, thick)])
for a in np.arange(.75, 5.0, .46):                                                      # la cresta, in fuori
    tall = .11 * np.interp(a, (.7, 2.2, 5.4), (.75, 1.0, .55))
    line([(*ring(a, .355), .024), (*ring(a + .16, .355 + tall), .004)])
line([(*ring(.30, .335), .040), (*ring(.08, .345), .050), (*ring(-.10, .335), .040), (*ring(-.36, .345), .018)])     # la testa: muso, mandibola, corna
line([(*ring(-.02, .300), .028), (*ring(-.24, .262), .020), (*ring(-.36, .255), .008)])
line([(*ring(.10, .375), .020), (*ring(.34, .430), .014), (*ring(.56, .475), .004)])
eye = np.hypot(u - ring(-.02, .352)[0], w - ring(-.02, .352)[1]) - .014
d = np.maximum(d, -eye)
Image.fromarray((np.clip(.5 - d / SOFT, 0, 1) * 255).astype(np.uint8)).save(sys.argv[1])
