"""Il segno dei palchi che il cervo di fuoco brucia a terra (`HornMark`): `python tools/sculpt/horn_mark.py <out.png>`. Campo di distanza, 128 px: il bordo sta a 0,5."""
import sys

import numpy as np
from PIL import Image

SIDE, SOFT = 128, .075
BEAM = [(.035, .10, .030), (.10, .20, .030), (.26, .32, .028), (.37, .50, .025), (.36, .70, .020), (.27, .88, .008)]
TINES = [[(.09, .18, .024), (.10, .36, .018), (.05, .50, .006)], [(.24, .31, .022), (.22, .50, .016), (.16, .62, .006)], [(.36, .47, .022), (.45, .58, .014), (.465, .70, .006)], [(.365, .66, .018), (.43, .80, .012), (.42, .92, .005)]]
u, w = np.meshgrid((np.arange(SIDE) + .5) / SIDE - .5, 1 - (np.arange(SIDE) + .5) / SIDE)
u = np.abs(u)
d = np.full(u.shape, 9.0)
for line in (BEAM, *TINES):
    for (ax, ay, ar), (bx, by, br) in zip(line, line[1:]):
        t = np.clip(((u - ax) * (bx - ax) + (w - ay) * (by - ay)) / ((bx - ax) ** 2 + (by - ay) ** 2), 0, 1)
        d = np.minimum(d, np.hypot(u - ax - t * (bx - ax), w - ay - t * (by - ay)) - ar - t * (br - ar))
head = np.maximum(np.abs(u) * 1.0 - .055 * np.clip((w - .0) / .10, .25, 1), np.maximum(w - .115, .01 - w))        # il muso, una goccia fra i due rami
d = np.minimum(d, head)
Image.fromarray((np.clip(.5 - d / SOFT, 0, 1) * 255).astype(np.uint8)).save(sys.argv[1])
