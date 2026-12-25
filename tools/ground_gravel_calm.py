"""Ghiaia v02 dalla v01, senza generarla di nuovo: nella v01 i sassi, tutti chiari uguali sulla terra scura, dall'alto fanno un disegno
a pallini. Qui ogni sasso prende un tono suo (grigio caldo, ardesia, terroso), una parte resta mezza interrata e la terra schiarisce un
poco. Stessa posizione dei sassi, quindi vale ancora la normale della v01, e si ripete senza giunture.
  python tools/ground_gravel_calm.py assets/environment/ground/gravel/ground_gravel_base_albedo_height_v01.png <uscita.png>
Stampa la media lineare: va nella chiamata lay(…) di terrain_light.gdshader e in GROUND_MEAN di ground_cover.gd."""
import sys
import numpy as np
from PIL import Image

rng = np.random.default_rng(5)


def lin(c):
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def srgb(c):
    return np.where(c <= 0.0031308, c * 12.92, 1.055 * np.clip(c, 0, 1) ** (1 / 2.4) - 0.055)


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def blur(x, cycles):
    """Sfocatura che si ripete: tiene le onde fino a circa `cycles` per lato."""
    f = np.fft.fftfreq(x.shape[0]) * x.shape[0]
    keep = np.exp(-(f[:, None] ** 2 + f[None, :] ** 2) / cycles ** 2)
    return np.fft.ifft2(np.fft.fft2(x) * keep).real


def cloud(cycles):
    n = blur(rng.standard_normal((side, side)), cycles)
    return (n - n.mean()) / n.std()


image = np.asarray(Image.open(sys.argv[1]).convert("RGBA")).astype(float) / 255
side = image.shape[0]
color, height = lin(image[..., :3]), image[..., 3]

# ogni sasso il suo numero: il più alto fra i punti che si toccano, anche oltre il bordo
stone = height > 0.5
label = np.where(stone, np.arange(1, side * side + 1).reshape(side, side), 0)
while True:
    spread = label
    for axis in (0, 1):
        for way in (1, -1):
            spread = np.maximum(spread, np.roll(spread, way, axis))
    spread = np.where(stone, spread, 0)
    if (spread == label).all():
        break
    label = spread
ids, which = np.unique(label, return_inverse=True)
which = which.reshape(side, side)
print("sassi:", len(ids) - 1)

# la terra senza i sassi: media di quella attorno
bare = height < 0.4
soft = blur(bare.astype(float), 26)
earth = np.stack([blur(color[..., i] * bare, 26) / np.maximum(soft, 1e-3) for i in range(3)], -1)
LIFT = np.array((1.14, 1.12, 1.08))
ground = np.where(stone[..., None], earth, color) * LIFT

tones = np.array([(0.72, 0.68, 0.62), (0.60, 0.59, 0.57), (0.42, 0.42, 0.43), (0.66, 0.58, 0.49), (0.52, 0.50, 0.45)])
tone = tones[rng.integers(0, len(tones), len(ids))] * rng.uniform(0.8, 1.15, (len(ids), 1))
patch = step(-0.9, 0.9, cloud(3))[..., None]                    # dove la terra ne copre di più
sunk = np.where(rng.random(len(ids)) < 0.45, rng.uniform(0.55, 0.9, len(ids)), rng.uniform(0.0, 0.25, len(ids)))
cover = np.clip(sunk[which][..., None] + (patch - 0.5) * 0.35, 0, 0.92)

edge = step(0.36, 0.56, height)[..., None]                      # sul bordo si passa dalla terra al sasso senza il cerchio nero
near = np.clip(blur(stone.astype(float), 90) * 1.6, 0, 1)[..., None]
ground += (earth * LIFT - ground) * near * 0.35
out = ground * (1 - edge) + (color * tone[which] * (1 - cover) + ground * cover) * edge
out *= (1 + 0.07 * cloud(7))[..., None]
high = height * (1 - edge[..., 0]) + (height * (1 - cover[..., 0]) + 0.3 * cover[..., 0]) * edge[..., 0]

print("media lineare:", np.round(out.reshape(-1, 3).mean(0), 3), "contrasto", round(float((out @ (.2126, .7152, .0722)).std()), 3))
Image.fromarray((np.dstack([srgb(out), high]) * 255 + 0.5).clip(0, 255).astype(np.uint8)).save(sys.argv[2])
