"""Pietra e terra dei tumuli (docs/dungeon.md → «Come i tumuli stanno col resto del gioco»), dalle stesse texture delle terre: la pietra è
la roccia dipinta del terreno (`ground_rock_base`) sbiancata in un calcare neutro, con le macchie larghe della vecchia pietra del kit
(512 px); la terra è quella battuta di una tomba (1024 px): `ground_dirt_base` senza le crepe da siccità, e sopra briciole, sassolini mezzi
sepolti e passi appena segnati. Escono quattro file: pietra e terra (altezza nell'alfa) e le loro normali.
Uso: python3 -I tools/barrow_ground_tex.py <assets/environment> <cartella>"""
import sys

import numpy as np
from PIL import Image

src, out = sys.argv[1:3]
N = 512
SOIL = 1024                       # lato della terra: una ripetizione misura 4,76 m (ground_tile 0,21), quindi un sasso di 10 px è di 5 cm
MEAN = (0.132, 0.104, 0.072)      # luce media (lineare) della terra: su questa sono tarate le tinte dei tumuli, non si cambia


def load(path, n=N):
    # un canale alla volta: rimpicciolito tutto insieme, dove l'altezza è zero il colore si perde
    bands = Image.open(f"{src}/{path}").convert("RGBA").split()
    return np.dstack([np.asarray(b.resize((n, n), Image.BOX)) for b in bands]).astype(float) / 255


def blur(a, sigma):
    """Sfocatura che si ripete ai bordi."""
    f = np.fft.fftfreq(a.shape[0])
    k = np.exp(-2 * (np.pi * sigma) ** 2 * (f[:, None] ** 2 + f[None, :] ** 2))
    if a.ndim == 2:
        return np.real(np.fft.ifft2(np.fft.fft2(a) * k))
    return np.stack([blur(a[..., i], sigma) for i in range(a.shape[2])], -1)


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def cloud(seed, sigma, n=N):
    """Nuvole che si ripetono, media 0 e scarto 1."""
    a = blur(np.random.default_rng(seed).standard_normal((n, n)), sigma)
    return (a - a.mean()) / a.std()


def save(a, name, mode):
    Image.fromarray((np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8), mode).save(f"{out}/{name}")


def save_normal(height, steep, name):
    """Normale per Godot (verde in su) dall'altezza; `steep` = pendenza media."""
    dx, dy = np.roll(height, -1, 1) - np.roll(height, 1, 1), np.roll(height, 1, 0) - np.roll(height, -1, 0)
    k = steep / np.hypot(dx.std(), dy.std())
    n = np.dstack([-dx * k, -dy * k, np.ones_like(height)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    save(n * 0.5 + 0.5, name, "RGB")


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
save_normal(blur(height, 1.2), 0.15, "barrow_stone_base_normal_v02.png")          # piano come nelle terre: 0,157


# --- terra battuta: calma da lontano, perché si ripete tante volte in una stanza, e granosa da vicino ---
def quiet(path):
    """La terra dipinta senza crepe, ciuffi e sassi: in ogni punto, fra tante copie girate e spostate, quella dove non c'è niente."""
    c = load(path, SOIL)[..., :3]
    y = c.mean(2)
    busy = blur((y - blur(y, 6)) ** 2, 7)
    c = c - blur(c, 28)
    rng = np.random.default_rng(12)
    copies, how = [], []
    for k in range(14):
        by = tuple(rng.integers(0, SOIL, 2))
        for a, kept in ((c, copies), (busy, how)):
            kept.append(np.roll(np.rot90(a[:, ::-1] if k % 2 else a, k % 4), by, (0, 1)))
    w = np.exp((np.min(how, 0) - how) / 2.2e-5)
    w /= w.sum(0)
    bare = sum(w[k][..., None] * copies[k] for k in range(len(copies)))
    return bare - blur(bare, 16)


def cells(cell):
    """Griglia che si ripete: per ognuna delle nove caselle attorno a un pixel, chi è e a che distanza sta dal suo angolo."""
    y, x = np.mgrid[0:SOIL, 0:SOIL] + 0.5
    cy, cx = (y // cell).astype(int), (x // cell).astype(int)
    for oy in (-1, 0, 1):
        for ox in (-1, 0, 1):
            yield (cy + oy) % (SOIL // cell), (cx + ox) % (SOIL // cell), x - (cx + ox) * cell, y - (cy + oy) * cell


def stones(seed, cell, odds, small, big, sides, edge):
    """Sassi spigolosi, al più uno per casella di `cell` pixel: quanto sporgono (0 l'orlo, 1 il dorso) e un numero a caso per sasso."""
    m = SOIL // cell
    r = np.random.default_rng(seed)
    at = r.uniform(0.12, 0.88, (m, m, 2)) * cell
    size = small * (big / small) ** (r.random((m, m)) ** 2.4)            # i piccoli sono molti di più
    size[r.random((m, m)) > odds] = 0.0
    turn, slim, own = r.uniform(0, np.pi, (m, m)), np.sqrt(r.uniform(1.0, 1.5, (m, m))), r.random((m, m))
    ways = r.uniform(-0.35, 0.35, (m, m, sides)) + np.arange(sides) / sides * 2 * np.pi
    far = r.uniform(0.78, 1.0, (m, m, sides))
    lean = r.uniform(-0.35, 0.35, (m, m, 2))
    best, whose = np.zeros((SOIL, SOIL)), np.zeros((SOIL, SOIL))
    for j, i, x, y in cells(cell):
        dx, dy, s = x - at[j, i, 0], y - at[j, i, 1], size[j, i]
        near = (s > 0) & (np.hypot(dx, dy) < s * 1.8)
        dx, dy, j, i, s = dx[near], dy[near], j[near], i[near], s[near]
        a, b = np.cos(turn[j, i]), np.sin(turn[j, i])
        u, v = (dx * a + dy * b) / s / slim[j, i], (dy * a - dx * b) / s * slim[j, i]
        q = np.max([(u * np.cos(ways[j, i, k]) + v * np.sin(ways[j, i, k])) / far[j, i, k] for k in range(sides)], 0)
        up = np.clip((1 - q) * edge, 0, 1) * (0.85 + u * lean[j, i, 0] + v * lean[j, i, 1])
        whose[near] = np.where(up > best[near], own[j, i], whose[near])
        best[near] = np.maximum(best[near], up)
    return best, whose


def treads(seed, cell, odds):
    """Passi appena segnati: conche allungate con un po' d'orlo, quasi tutte nel verso in cui si cammina (nord-sud)."""
    m = SOIL // cell
    r = np.random.default_rng(seed)
    at, turn = r.uniform(0.2, 0.8, (m, m, 2)) * cell, r.normal(0, 0.45, (m, m))
    deep = np.where(r.random((m, m)) < odds, r.uniform(0.4, 1.0, (m, m)), 0)
    total = np.zeros((SOIL, SOIL))
    for j, i, x, y in cells(cell):
        dx, dy = x - at[j, i, 0], y - at[j, i, 1]
        a, b = np.cos(turn[j, i]), np.sin(turn[j, i])
        u, v = dx * a + dy * b, dy * a - dx * b
        q = np.hypot(u / (8.5 - 2.0 * np.tanh(v / 9.0)), v / 25.0)                   # la pianta è più larga del tacco
        total += deep[j, i] * (step(0.55, 1.0, q) - 1 + 0.45 * np.exp(-((q - 1.1) / 0.12) ** 2))
    return total


def soil_cloud(seed, sigma):
    return cloud(seed, sigma, SOIL)


crumble = step(-1.2, 1.2, soil_cloud(21, 30) + 0.6 * soil_cloud(22, 10))              # dove si cammina è liscia; altrove si sbriciola
walked = treads(51, 128, 0.42)
rough = (0.45 + 0.55 * crumble) * (1 + 0.8 * np.clip(walked, -1, 0))
(crumbs, one), (clods, two) = stones(31, 8, 0.7, 1.5, 4.0, 5, 1.7), stones(32, 16, 0.62, 2.8, 7.0, 6, 1.6)
h = 0.05 * soil_cloud(23, 30) + 0.05 * soil_cloud(24, 11) + 0.045 * soil_cloud(25, 4.5) + 0.035 * soil_cloud(26, 1.7)
h += (crumbs * 0.17 + clods * 0.24) * rough + walked * 0.13
(grit, few), (rocks, own) = stones(33, 32, 0.5, 3.6, 8.5, 6, 2.0), stones(34, 128, 0.85, 7.5, 14.0, 7, 2.2)
grit = grit * 0.55 - 0.10 - 0.17 * (1 + np.tanh(soil_cloud(35, 9)))                    # quanto sono sepolti: uno più, uno meno
rocks = rocks * 0.95 - 0.22 - 0.18 * (1 + np.tanh(soil_cloud(36, 12)))
own = np.where(rocks > grit, own, few)
level = blur(h, 5)
out_by = np.maximum(rocks, grit) - (h - level) * 0.9                                   # quanto il sasso esce dalla terra
bare = step(-0.03, 0.07, out_by)
h = h * (1 - bare) + (level + np.maximum(rocks, grit).clip(0) + 0.02) * bare

# il colore: la forma si legge da quanto un punto sporge, non da una luce dipinta
light = np.tanh(((h - blur(h, 1.6)) * 0.45 + (h - blur(h, 4)) * 0.5 + (h - blur(h, 10)) * 0.25) * 2.6)[..., None] * 0.15
earth = (0.40 + quiet("ground/dirt/ground_dirt_base_albedo_height_v01.png") * 1.35) * np.array((1.10, 0.995, 0.85))
earth += soil_cloud(41, 16)[..., None] * np.array((0.006, 0.001, -0.005)) + (0.007 * soil_cloud(42, 40) + 0.010 * soil_cloud(43, 14))[..., None]
earth += light * np.array((1.0, 0.98, 0.94)) + walked[..., None] * 0.022
earth += (((crumbs > 0.3) * (one - 0.45) + (clods > 0.25) * (two - 0.45)) * 0.10 * rough)[..., None]         # una briciola più chiara dell'altra
grey = np.array((0.457, 0.445, 0.425)) + (own[..., None] - 0.5) * 0.10 + (own[..., None] * 7 % 1 - 0.5) * np.array((0.05, 0.0, -0.05))
grey += light * 0.7 + 0.018 * soil_cloud(44, 1.4)[..., None]
dust = 0.35 * step(0.0, 1.0, soil_cloud(45, 5))[..., None]                             # polvere rimasta sul dorso
earth = earth * (1 - bare[..., None]) + (grey * (1 - dust) + earth * dust) * bare[..., None]
earth *= 1 - 0.24 * np.exp(-(out_by[..., None] / 0.06) ** 2) * (np.maximum(rocks, grit) > -0.4)[..., None]   # terra scura attorno al sasso
linear = np.clip(earth, 0, 1) ** 2.2
earth = (linear * np.array(MEAN) / linear.mean((0, 1))) ** (1 / 2.2)
save(np.dstack([earth, np.clip(0.5 + (h - h.mean()) / h.std() * 0.13, 0.02, 1)]), "barrow_ground_base_albedo_height_v03.png", "RGBA")
save_normal(blur(h, 0.8), 0.17, "barrow_ground_base_normal_v03.png")
for name, a in (("pietra", stone.mean(2)), ("terra", earth.mean(2))):
    print("STATS", name, "contrasto", round(a.std() / a.mean(), 3), "fine", round((a - blur(a, 3)).std() / a.mean(), 3), "a macchie", round(blur(a, 20).std() / a.mean(), 3))
