"""Incisioni dipinte -> maschera di luce: le rune di un modello diventano accendibili dal codice.

Nel concept le incisioni si colorano di un blu che nel resto della pietra non c'è: resta riconoscibile fino alla texture
del modello. Qui quel blu diventa la maschera dell'emissione (bianco = incisione) e nella texture del colore torna pietra
scura, così da spenta la runa è solo scolpita. Il materiale che usa la maschera è game/world/ambience/snow_glow.gdshader.

Uso (Blender headless), dopo finish_model.py e split_parts.py, prima di slim_model.py:
  blender --background --factory-startup --python tools/blender/carve_glow.py -- <in.glb> <out.glb> <maschera.png>
    [--size 1024]                  lato della maschera
    [--strong u0,v0,u1,v1]...      rettangoli dell'atlante a luce piena (es. la colonna delle rune; v da in basso)
    [--rest 1.0]                   luce delle incisioni fuori da quei rettangoli (es. 0.5 per la fascia decorativa)
    [--paint 0.6]                  quanto resta chiaro il fondo delle incisioni da spente (1 = come il blu di partenza)
Stampa "GLOW" con la parte di texture accesa e "STATS".
"""
import os
import sys

import bpy
import numpy as np

EDGE = (75.0, 115.0)     # differenza blu - rosso (0-255) tra il contorno scuro e la vernice
NEUTRAL = (6.0, 30.0)    # da qui in su il colore torna grigio pietra
STONE_TINT = (0.92, 1.0, 1.06)

args = sys.argv[sys.argv.index("--") + 1:]
src, out, mask_path = args[:3]


def option(flag: str, default: float) -> float:
    return float(args[args.index(flag) + 1]) if flag in args else default


def smoothstep(edges: tuple, x: np.ndarray) -> np.ndarray:
    t = np.clip((x - edges[0]) / (edges[1] - edges[0]), 0, 1)
    return t * t * (3 - 2 * t)


size = int(option("--size", 1024))
rest = option("--rest", 1.0)
paint = option("--paint", 0.6)
strong = [tuple(float(v) for v in args[i + 1].split(",")) for i, a in enumerate(args) if a == "--strong"]

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
shader = next(n for m in bpy.data.materials if m.use_nodes for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
image = shader.inputs["Base Color"].links[0].from_node.image
width, height = image.size
pixels = np.empty(width * height * 4, dtype=np.float32)
image.pixels.foreach_get(pixels)
pixels = pixels.reshape(height, width, 4)   # la riga 0 è in basso, come v

blue = (pixels[..., 2] - pixels[..., 0]) * 255.0
glow = smoothstep(EDGE, blue)
level = np.full((height, width), rest, dtype=np.float32) if strong else np.ones((height, width), dtype=np.float32)
for u0, v0, u1, v1 in strong:
    level[int(v0 * height):int(v1 * height), int(u0 * width):int(u1 * width)] = 1.0

grey = pixels[..., :3] @ np.array((0.30, 0.59, 0.11), dtype=np.float32)
stone = grey[..., None] * np.array(STONE_TINT, dtype=np.float32) * (1.0 - (1.0 - paint) * glow)[..., None]
weight = smoothstep(NEUTRAL, blue)[..., None]
pixels[..., :3] = np.clip(pixels[..., :3] * (1 - weight) + stone * weight, 0, 1)
image.pixels.foreach_set(pixels.ravel())
image.update()
image.pack()  # senza update + pack l'export riscrive i byte originali

mask = glow * level
step = height // size
mask = mask[:size * step, :size * step].reshape(size, step, size, step).mean((1, 3))
picture = bpy.data.images.new("glow", size, size, alpha=False)
picture.colorspace_settings.name = "Non-Color"
picture.pixels.foreach_set(np.dstack([mask, mask, mask, np.ones_like(mask)]).astype(np.float32).ravel())
picture.filepath_raw = mask_path
picture.file_format = "PNG"
picture.save()
bpy.data.images.remove(picture)

bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", use_selection=False, export_yup=True,
                          export_apply=True, export_extras=True, export_image_format="AUTO")
print(f"GLOW {mask_path}: {size} px, acceso {100 * (mask > 0.5).mean():.1f}% della texture")
print(f"STATS file_mb={os.path.getsize(out) / 1048576:.2f}")
