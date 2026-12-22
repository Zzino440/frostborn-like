"""Colori del Signore dell'inverno: tre aspetti dallo stesso modello, senza generare niente.

Da un solo modello (rig fatto da tools/rig_lord.py) e dalle mappe Meshy a 2048 ricava, texel per texel, posizione e
normale sul corpo e ci dipinge sopra: brina sulle parti rivolte in alto, pelliccia tinta, mantello strappato. La luce
(occhi, crepe, cristalli) è una mappa in scala di grigi: il colore lo dà il materiale.
  gelo  = l'aspetto del modello: pelliccia scura con brina, cristalli di ghiaccio, luce azzurra.
  neve  = pellicce bianche con la neve addosso, pelle più chiara, luce bianco-azzurra.
  vento = panni grigio-azzurri strappati in basso (trasparenza a soglia), luce pallida.

Uso: python tools/lord_looks.py <rig.glb> <cartella delle mappe 2048> <cartella d'uscita> [--tex 1024]
Mappe: tex_tex0_{base_color,metallic,roughness,normal}.png. Scrive il .glb finito e i .jpg/.png delle varianti.
"""
import io
import json
import os
import struct
import sys

import numpy as np
from PIL import Image, ImageFilter

args = sys.argv[1:]
src, maps, out_dir = args[:3]
SIZE = int(args[args.index("--tex") + 1]) if "--tex" in args else 1024
NAME = "creature_lord_base_model_v01"
EYES = np.array([[0.060, 2.450, 0.408], [-0.060, 2.450, 0.408]])
FROST = np.array([186, 208, 222.0])
KINDS = {5121: np.uint8, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
COUNTS = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def noise(p, seed=0):
    """Rumore liscio 3D, 0-1, dalla posizione: continuo anche dove la texture ha una giuntura."""
    i = np.floor(p).astype(np.int64)
    f = p - i
    f = f * f * (3 - 2 * f)
    total = np.zeros(p.shape[:-1])
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                n = (i[..., 0] + dx) * 374761393 + (i[..., 1] + dy) * 668265263 + (i[..., 2] + dz) * 2147483647 + seed * 974634777
                n = (n ^ (n >> 13)) * 1274126177 & 0xFFFFFFFF
                h = ((n ^ (n >> 16)) & 0xFFFF) / 65535.0
                total += h * np.where(dx, f[..., 0], 1 - f[..., 0]) * np.where(dy, f[..., 1], 1 - f[..., 1]) \
                    * np.where(dz, f[..., 2], 1 - f[..., 2])
    return total


def layered(p, seed=0):
    return (noise(p, seed) * 4 + noise(p * 2.1, seed + 1) * 2 + noise(p * 4.3, seed + 2)) / 7


data = open(src, "rb").read()
head = struct.unpack("<I", data[12:16])[0]
gltf, binary = json.loads(data[20:20 + head]), data[20 + head + 8:]


def read(index):
    acc = gltf["accessors"][index]
    n = COUNTS[acc["type"]]
    start = gltf["bufferViews"][acc["bufferView"]].get("byteOffset", 0) + acc.get("byteOffset", 0)
    return np.frombuffer(binary, KINDS[acc["componentType"]], acc["count"] * n, start).reshape(-1, n)


# --- posizione, normale e mesh di ogni texel
pos, nrm = np.zeros((SIZE, SIZE, 3)), np.zeros((SIZE, SIZE, 3))
part = np.full((SIZE, SIZE), -1)
for m, mesh in enumerate(gltf["meshes"]):
    prim = mesh["primitives"][0]
    P, N, T = (read(prim["attributes"][k]).astype(float) for k in ("POSITION", "NORMAL", "TEXCOORD_0"))
    for t in read(prim["indices"]).reshape(-1, 3).astype(int):
        u = T[t] * SIZE
        (x0, y0), (x1, y1) = np.maximum(np.floor(u.min(0) - 0.5), 0).astype(int), np.minimum(np.ceil(u.max(0) + 0.5), SIZE - 1).astype(int)
        area = (u[1, 1] - u[2, 1]) * (u[0, 0] - u[2, 0]) + (u[2, 0] - u[1, 0]) * (u[0, 1] - u[2, 1])
        if x1 < x0 or y1 < y0 or abs(area) < 1e-9:
            continue
        X, Y = np.meshgrid(np.arange(x0, x1 + 1) + 0.5, np.arange(y0, y1 + 1) + 0.5)
        a = ((u[1, 1] - u[2, 1]) * (X - u[2, 0]) + (u[2, 0] - u[1, 0]) * (Y - u[2, 1])) / area
        b = ((u[2, 1] - u[0, 1]) * (X - u[2, 0]) + (u[0, 0] - u[2, 0]) * (Y - u[2, 1])) / area
        inside = (a > -0.03) & (b > -0.03) & (a + b < 1.03)
        yy, xx = np.nonzero(inside)
        w = np.stack([a[inside], b[inside], 1 - a[inside] - b[inside]], 1)
        pos[yy + y0, xx + x0], nrm[yy + y0, xx + x0], part[yy + y0, xx + x0] = w @ P[t], w @ N[t], m
nrm /= np.maximum(np.linalg.norm(nrm, axis=2, keepdims=True), 1e-6)
on, ice = part >= 0, part == 1


def map_of(name, mode="RGB"):
    im = Image.open(os.path.join(maps, f"tex_tex0_{name}.png")).convert(mode).resize((SIZE, SIZE), Image.LANCZOS)
    return np.asarray(im).astype(float)


base = map_of("base_color")
lum = base.mean(2)
soft = np.asarray(Image.fromarray(lum.clip(0, 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(5))).astype(float)
strand = np.clip(1 + (lum - soft) / 45, 0.45, 1.5)            # filo del pelo: chiaro sulle punte, scuro sotto
r, g, b = base[..., 0], base[..., 1], base[..., 2]
sat = base.max(2) - base.min(2)
x, y, z = pos[..., 0], pos[..., 1], pos[..., 2]
cape = on & ~ice & (y < 1.95) & ((z < -0.24) | ((np.abs(x) > 0.50) & (z < -0.08)))
fur = on & ~ice & (sat < 26) & (lum < 125) & (soft > 46) & ((y > 1.72) | cape | (y < 0.80))   # i calzoni sono più scuri
fur_soft = np.asarray(Image.fromarray((fur * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.2))) / 255.0
cold = on & ~ice & (b - r > 14) & (lum > 55)                  # pelle e barba
plates = on & ~ice & ~fur & ~cold

# --- luce: occhi con l'alone, crepe sulle braccia, cristalli appena (nel materiale l'energia è 2,5)
far = np.min([np.linalg.norm(pos - e, axis=2) for e in EYES], axis=0)
eyes = np.maximum(step(0.040, 0.024, far), 0.34 * np.exp(-(far / 0.055) ** 2)) * on * ~ice
cracks = 0.55 * step(55, 105, np.minimum(g, b) - r) * step(130, 190, g) * cold * (np.abs(x) > 0.4)
crystal = ice * (0.05 + 0.20 * step(110, 245, lum))
glow = np.clip(np.maximum.reduce([eyes, cracks, crystal]), 0, 1)

# --- brina e neve: sulle facce rivolte in alto, a chiazze
patchy = layered(pos * 5.0)
up = nrm[..., 1]


def mix(a, color, k):
    return a + (np.asarray(color, float) - a) * k[..., None]


def tinted(color, low, high):
    """Un materiale rifatto dal suo chiaroscuro: `low` nelle ombre, `high` in luce."""
    k = np.clip((lum - 22) / 95, 0, 1) ** 0.8
    return np.asarray(low, float) + (np.asarray(high, float) - low) * k[..., None]


top = step(0.15, 0.80, up + (patchy - 0.5) * 0.9) * step(1.35, 2.05, y)   # spalle e alto della schiena
looks = {}

gelo = mix(base, base * 1.18, plates.astype(float))
gelo = mix(gelo, FROST * strand[..., None], 0.55 * top * fur_soft)
looks["base"] = gelo

neve = mix(base, tinted(base, (112, 119, 128), (222, 227, 232)) * (0.80 + 0.20 * strand[..., None]), fur_soft)
neve = mix(neve, tinted(base, (52, 60, 70), (196, 206, 214)), 0.55 * plates)
neve = mix(neve, np.clip(lum[..., None] * 1.25 + 22, 0, 255) * np.array([0.97, 1.0, 1.02]), 0.60 * cold)
snow = step(0.35, 0.80, up + (patchy - 0.5) * 0.8)
looks["snow"] = mix(neve, np.array([216, 224, 232.0]) * (0.90 + 0.16 * patchy[..., None]), 0.90 * snow * on)

vento = mix(base, tinted(base, (54, 66, 80), (150, 168, 184)), fur_soft)
vento = mix(vento, tinted(base, (44, 52, 62), (150, 160, 170)), 0.60 * plates)
vento = mix(vento, lum[..., None] * np.array([0.90, 1.0, 1.08]), 0.55 * cold)
# senza cristalli: dove entravano nella pelliccia resta pelo, non macchie di ghiaccio
stubs = cold & (y > 1.60) & ((np.abs(x) > 0.24) | (z < -0.05)) & (np.linalg.norm(pos - [0, 2.4, 0.3], axis=2) > 0.33)
stubs = np.asarray(Image.fromarray((stubs * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.GaussianBlur(1.5))) / 255.0
hair = noise(pos * np.array([90.0, 26.0, 90.0]), 3)[..., None]
vento = mix(vento, np.array([84, 100, 116.0]) * (0.72 + 0.56 * hair), stubs * (part == 0))
looks["wind"] = mix(vento, FROST * strand[..., None], 0.22 * top * fur_soft)


# orbite scure attorno agli occhi, più larghe che alte, e fronte in ombra: da lontano la luce degli occhi stacca dal viso pallido
wide = np.min([np.linalg.norm((pos - e) * [0.75, 1.25, 1.0], axis=2) for e in EYES], axis=0)
socket = step(0.105, 0.045, wide) * on * ~ice
brow = 0.35 * step(0.24, 0.10, wide) * cold * (y > 2.42)
for name in looks:
    looks[name] = mix(mix(looks[name], (58, 76, 92), brow), (16, 26, 38), 0.88 * socket)


def tatters(px, py):
    """Vero dove il panno resta, sul piano della schiena: lembi verticali sempre più radi verso il basso."""
    n = noise(np.stack([px * 9.0, py * 1.1, np.zeros_like(px)], -1), 5) * 0.7
    n += noise(np.stack([px * 23.0, py * 2.6, np.zeros_like(px)], -1), 9) * 0.3
    return n <= 0.42 + 0.45 * step(0.60, 1.55, py)


# lo stesso disegno per il mantello e il suo rovescio; si tiene solo quello che è attaccato in alto, niente briciole
grid_x, grid_y = np.meshgrid(np.arange(-1.1, 1.1, 0.005), np.arange(2.0, 0.4, -0.005))
cloth = tatters(grid_x, grid_y)
held = cloth & (grid_y > 1.5)
while True:
    grown = held.copy()
    for axis, shift in ((0, 1), (1, 1), (1, -1)):             # mai verso l'alto: un lembo pende
        grown |= np.roll(held, shift, axis)
    grown &= cloth
    if (grown == held).all():
        break
    held = grown
cut = cape & ~held[np.clip(((2.0 - y) / 0.005).astype(int), 0, held.shape[0] - 1), np.clip(((x + 1.1) / 0.005).astype(int), 0, held.shape[1] - 1)]


def bleed(color):
    """Fuori dalle isole il colore più vicino: niente bordi scuri nelle mipmap."""
    color, known = color.copy(), on.copy()
    for _ in range(12):
        total, count = np.zeros_like(color), np.zeros(known.shape)
        for axis, shift in ((0, 1), (0, -1), (1, 1), (1, -1)):
            k = np.roll(known, shift, axis)
            total += np.roll(color, shift, axis) * k[..., None]
            count += k
        new = ~known & (count > 0)
        color[new] = total[new] / count[new][:, None]
        known |= new
    return color


def picture(a):
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8))


def jpeg(im, quality=88):
    raw = io.BytesIO()
    im.save(raw, "JPEG", quality=quality)
    return raw.getvalue()


# --- modello: immagini col nome del loro ruolo e la mappa della luce
orm = np.stack([np.full((SIZE, SIZE), 255.0), map_of("roughness", "L"), map_of("metallic", "L")], 2)
orm[..., 1] = np.where(ice, np.minimum(orm[..., 1], 70), orm[..., 1])   # il ghiaccio riflette
images = [("color", jpeg(picture(bleed(looks["base"])))), ("orm", jpeg(picture(orm))),
          ("normal", jpeg(picture(map_of("normal")), 90)), ("glow", jpeg(picture(np.repeat(glow[..., None] * 255, 3, 2)), 90))]
used = {im["bufferView"] for im in gltf["images"]}
blob, views, moved = bytearray(), [], {}
for i, v in enumerate(gltf["bufferViews"]):
    if i in used:
        continue
    while len(blob) % 4:
        blob.append(0)
    moved[i] = len(views)
    raw = binary[v.get("byteOffset", 0):][:v["byteLength"]]
    views.append({**v, "byteOffset": len(blob)})
    blob += raw
for acc in gltf["accessors"]:
    acc["bufferView"] = moved[acc["bufferView"]]
gltf["images"], gltf["textures"] = [], []
for name, raw in images:
    while len(blob) % 4:
        blob.append(0)
    views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": len(raw)})
    blob += raw
    gltf["images"].append({"name": name, "mimeType": "image/jpeg", "bufferView": len(views) - 1})
    gltf["textures"].append({"sampler": 0, "source": len(gltf["images"]) - 1})
while len(blob) % 4:
    blob.append(0)
gltf["bufferViews"], gltf["buffers"] = views, [{"byteLength": len(blob)}]
gltf["materials"] = [{"name": "lord", "doubleSided": True, "normalTexture": {"index": 2},
                      "pbrMetallicRoughness": {"baseColorTexture": {"index": 0}, "metallicRoughnessTexture": {"index": 1}},
                      "emissiveTexture": {"index": 3}, "emissiveFactor": [0.22, 0.74, 1.0],
                      "extensions": {"KHR_materials_emissive_strength": {"emissiveStrength": 2.5}}}]
gltf["extensionsUsed"] = sorted({*gltf.get("extensionsUsed", []), "KHR_materials_emissive_strength"})
js = json.dumps(gltf, separators=(",", ":")).encode()
js += b" " * (-len(js) % 4)
model = os.path.join(out_dir, NAME + ".glb")
with open(model, "wb") as f:
    f.write(struct.pack("<4sII", b"glTF", 2, 12 + 8 + len(js) + 8 + len(blob)))
    f.write(struct.pack("<I4s", len(js), b"JSON") + js + struct.pack("<I4s", len(blob), b"BIN\x00") + blob)

# --- varianti
picture(bleed(looks["snow"])).save(os.path.join(out_dir, "creature_lord_snow_color_v01.jpg"), quality=88)
wind = bleed(np.dstack([looks["wind"], np.where(cut, 0, 255)]))      # anche la trasparenza oltre il bordo delle isole
picture(wind).save(os.path.join(out_dir, "creature_lord_wind_color_v01.png"), optimize=True)
print(f"STATS file_mb={os.path.getsize(model) / 1048576:.2f} luce={glow[on].mean():.3f} pelliccia={fur.mean():.2f} "
      f"strappi={cut.sum() / max(1, cape.sum()):.2f}")
