"""Pietra e terra dei tumuli dalle stesse texture delle terre (docs/dungeon.md → «Come i tumuli stanno col resto del gioco»):
la pietra è la roccia dipinta del terreno (`ground_rock_base`) sbiancata in un calcare neutro, con le macchie larghe della vecchia
pietra del kit; la terra è `ground_dirt_base` con chiazze di `ground_gravel_base`. Escono tre file a 512 px: pietra (altezza
nell'alfa), le sue normali, terra. Uso: python3 -I tools/barrow_ground_tex.py <assets/environment> <cartella>"""
import sys

import numpy as np
from PIL import Image

src, out = sys.argv[1:3]
N = 512
MEAN = (0.132, 0.104, 0.072)      # luce media della terra dei tumuli


def load(path):
    # un canale alla volta: rimpicciolito tutto insieme, dove l'altezza è zero il colore si perde
    bands = Image.open(f"{src}/{path}").convert("RGBA").split()
    return np.dstack([np.asarray(b.resize((N, N), Image.BOX)) for b in bands]).astype(float) / 255


def blur(a, sigma):
    """Sfocatura che si ripete ai bordi."""
    f = np.fft.fftfreq(N)
    k = np.exp(-2 * (np.pi * sigma) ** 2 * (f[:, None] ** 2 + f[None, :] ** 2))
    if a.ndim == 2:
        return np.real(np.fft.ifft2(np.fft.fft2(a) * k))
    return np.stack([blur(a[..., i], sigma) for i in range(a.shape[2])], -1)


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def cloud(seed, sigma):
    """Nuvole che si ripetono, media 0 e scarto 1."""
    a = blur(np.random.default_rng(seed).standard_normal((N, N)), sigma)
    return (a - a.mean()) / a.std()


def save(a, name, mode):
    Image.fromarray((np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8), mode).save(f"{out}/{name}")


# --- pietra: il disegno è quello della roccia all'aperto, crepe comprese ma schiarite ---
rock = load("ground/rock/ground_rock_base_albedo_height_v01.png")
old = load("../../art/textures/barrow/barrow_stone_base_albedo_height_v01.png")
lum = rock[..., :3].mean(2)
detail = lum - blur(lum, 40)
detail = np.where(detail < 0, -0.115 * np.tanh(-detail / 0.115), detail)          # le crepe non arrivano al nero
broad = blur(old[..., :3], 5) - old[..., :3].mean((0, 1))
colour = blur(rock[..., :3] - lum[..., None], 2)
colour -= colour.mean((0, 1))
stone = 0.5 + detail[..., None] * 0.85 + broad * 0.62 + colour * 0.9
warm = step(0.6, 1.7, cloud(3, 26))[..., None] * np.array((0.035, 0.012, -0.03))    # macchie d'ocra larghe, come sui massi
pale = step(0.9, 1.8, cloud(8, 9))[..., None] * 0.035                                 # licheni chiari
stone = stone + warm + pale
stone += 0.5 - stone.mean((0, 1))
height = 0.5 + (blur(rock[..., 3], 0.8) - rock[..., 3].mean()) * 0.6 + (blur(old[..., 3], 3) - old[..., 3].mean()) * 0.7
save(np.dstack([stone, height]), "barrow_stone_base_albedo_height_v02.png", "RGBA")
h = blur(height, 1.2)
dx, dy = np.roll(h, -1, 1) - np.roll(h, 1, 1), np.roll(h, 1, 0) - np.roll(h, -1, 0)      # verde in su
k = 0.15 / np.hypot(dx.std(), dy.std())                                                   # piano come nelle terre: 0,157
n = np.dstack([-dx * k, -dy * k, np.ones_like(h)])
n /= np.linalg.norm(n, axis=2, keepdims=True)
save(n * 0.5 + 0.5, "barrow_stone_base_normal_v02.png", "RGB")

# --- terra: battuta, con la ghiaia a chiazze; i sassi più alti spuntano per primi, il bordo non è un taglio ---
dirt, gravel = load("ground/dirt/ground_dirt_base_albedo_height_v01.png"), load("ground/gravel/ground_gravel_base_albedo_height_v02.png")
where = step(-0.15, 0.15, cloud(5, 30) * 0.42 - 0.3 + (gravel[..., 3] - 0.45) * 0.5)
pebbles = gravel[..., :3] * np.array((0.74, 0.69, 0.62)) * 1.2                       # la stessa tinta del terreno (terrain_assets)
level = dirt[..., :3].mean()                                                         # poco più chiari della terra: da lontano un sasso chiaro è un pallino
light = pebbles.mean(2, keepdims=True)
pebbles *= (level + np.where(light > level, 0.4, 0.8) * (light - level)) / np.maximum(light, 1e-3)
earth = dirt[..., :3] * (1 - where[..., None]) + pebbles * where[..., None]
spots = earth - blur(earth, 6)                                                      # e i sassolini sparsi nella terra battuta
earth -= np.maximum(spots.mean(2, keepdims=True) - 0.03, 0) * 0.7
fine = earth - blur(earth, 3)
earth = blur(earth, 3) + fine * 0.95
# la stessa luce media (lineare) della v01, su cui sono tarate le tinte dei tumuli: là i sassi, tutti chiari, facevano i pallini
linear = np.clip(earth, 0, 1) ** 2.2
earth = (linear * np.array(MEAN) / linear.mean((0, 1))) ** (1 / 2.2)
save(earth, "barrow_ground_base_albedo_v02.png", "RGB")
y = stone.mean(2)
print("STATS pietra", round(y.std() / y.mean(), 3), "fine", round((y - blur(y, 3)).std() / y.mean(), 3), "terra", earth.mean((0, 1)).round(3), "ghiaia", round(where.mean(), 2))
