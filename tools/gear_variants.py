"""Varianti di armi e attrezzi da modelli già approvati: stessa forma e stesse normali, colori e materiali rifatti
(docs/progression.md → «Equipaggiamento»: un gradino si riconosce a colpo d'occhio). Senza Blender: tools/glb_paint.py.
I vestiti non si fanno più così (skill asset-outfit): la loro parte, coi capi e le armi del guardiano e del custode, è stata tolta il
2026-12-28 e sta nella storia di git.

  python3 tools/gear_variants.py <cartella di lavoro>        (tutte)
  python3 tools/gear_variants.py <cartella di lavoro> weapon_spear_bone   (solo quelle)

Scrive in assets/items/… le texture e nella cartella di lavoro i .glb interi per le icone (tools/blender/render_icon.py) e `variants.json`, che
`tools/godot/make_gear_variants.gd` trasforma nelle scene .tscn. Dopo: import, scene, import.
"""
import json
import os
import sys

import numpy as np
from PIL import Image

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from glb_paint import Glb, texel_map  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ITEMS = os.path.join(ROOT, "assets/items")
# --- colori ---------------------------------------------------------------------

def load(image, size=None):
    image = image.convert("RGB")
    if size and image.size[0] != size:
        image = image.resize((size, size), Image.LANCZOS)
    return np.asarray(image).astype(np.float32) / 255


def lum(rgb):
    return rgb @ np.array([0.299, 0.587, 0.114], np.float32)


def saturation(rgb):
    top = rgb.max(-1)
    return (top - rgb.min(-1)) / np.maximum(top, 1e-4)


def soft(value, low, high):
    return np.clip((value - low) / (high - low), 0, 1)


def tint(rgb, mask, color, detail=1.0, top=1.6, floor=0.25):
    """Il materiale prende `color` (0–255) e tiene i chiaroscuri di prima: `detail` quanto si vedono, `floor` quanto può
    scurirsi (alto = spariscono i tratti neri che sul cuoio nero non si vedevano)."""
    light = lum(rgb)
    middle = np.median(light[mask > 0.5]) if (mask > 0.5).any() else light.mean()
    shade = np.clip((light + 0.02) / (middle + 0.02), floor, 2.6) ** detail
    painted = np.array(color, np.float32) / 255 * np.minimum(shade, top)[..., None]
    return rgb * (1 - mask[..., None]) + np.clip(painted, 0, 1) * mask[..., None]


def noise(shape, seed, cells):
    """Macchie morbide 0–1 (usura, pelo)."""
    small = np.random.default_rng(seed).random((cells[1], cells[0])).astype(np.float32)
    return np.asarray(Image.fromarray((small * 255).astype(np.uint8)).resize((shape[1], shape[0]), Image.BICUBIC)).astype(np.float32) / 255


def orm(shape, rough, metal, occlusion=None):
    return np.stack([np.ones(shape, np.float32) if occlusion is None else occlusion,
                     np.broadcast_to(rough, shape), np.broadcast_to(metal, shape)], -1)


def save(rgb, path):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    image = Image.fromarray((np.clip(rgb, 0, 1) * 255 + 0.5).astype(np.uint8))
    image.save(path, **({"quality": 90} if path.endswith("jpg") else {}))
    return image


# --- armi e attrezzi --------------------------------------------------------------

SPEAR = "weapons/spear/weapon_spear_base_model_v01.glb"
TOOL_AXE, PICKAXE = "tools/axe/tool_axe_iron_model_v02.glb", "tools/pickaxe/tool_pickaxe_iron_model_v02.glb"
def held(name, source, folder, paint, work):
    glb = Glb(os.path.join(ITEMS, source))
    size = 512
    rgb = load(glb.image(glb.image_of(0, "color")), size)
    old = load(glb.image(glb.image_of(0, "orm")), size)
    points, normals, covered = texel_map(glb.prim(0), size)
    points, normals = spread(points, covered), spread(normals, covered)
    out, rough, metal = paint(rgb, old, points, normals)
    maps = orm(out.shape[:2], rough, metal)
    entry = dict(glb="res://assets/items/" + source, out="res://assets/items/%s/%s.tscn" % (folder, name), root=name,
                 materials=[material(folder, name, out, maps, normal_from=("res://assets/items/" + source, 0))])
    for_icon(glb, 0, out, maps, work, name)
    return entry


def spread(values, covered, steps=6):
    """Allarga i valori oltre il bordo delle isole, così la pittura non lascia righe sulle cuciture."""
    values, covered = values.copy(), covered.copy()
    for _ in range(steps):
        for axis, move in ((0, 1), (0, -1), (1, 1), (1, -1)):
            near, has = np.roll(values, move, axis), np.roll(covered, move, axis)
            fill = has & ~covered
            values[fill] = near[fill]
            covered |= fill
    return values


def parts(rgb, old):
    """Ferro, bronzo e resto (legno e cuoio) dai colori e dal metallo della texture."""
    metal = soft(old[..., 2], 0.35, 0.6)
    warm = soft(saturation(rgb), 0.28, 0.4) * (rgb[..., 0] > rgb[..., 2])
    return metal * (1 - warm), metal * warm


def paint_bone_spear(rgb, old, points, normals):
    """Lancia d'osso: punta e puntale d'avorio con qualche crepa, legatura chiara, asta di legno."""
    y = points[..., 1]
    head = soft(y, 1.375, 1.382)
    bind = soft(y, 1.12, 1.126) * (1 - head)
    butt = 1 - soft(y, 0.05, 0.056)
    wood = np.clip(1 - head - bind - butt, 0, 1)
    out = tint(rgb, wood, (96, 66, 42), 0.6)
    out = tint(out, head, (226, 212, 178), 0.35, 1.2)
    out = tint(out, bind, (196, 168, 124), 0.5)
    out = tint(out, butt, (214, 198, 164), 0.4)
    crack = soft(noise(out.shape, 21, (46, 70)), 0.66, 0.8) * (head + butt)
    out *= (1 - 0.38 * crack)[..., None]
    return out, 0.78 - (head + butt) * 0.18, 0.0


def paint_tool(rgb, old, points, normals):
    """Attrezzi rinforzati: ferro scuro, fasce di rame, legno duro chiaro, fascia di cuoio blu notte."""
    iron, bronze = parts(rgb, old)
    red = soft(rgb[..., 0] - rgb[..., 1], 0.16, 0.24) * (1 - bronze) * (1 - iron) * (rgb[..., 1] < 0.25)
    wood = np.clip(1 - iron - bronze - red, 0, 1)
    out = tint(rgb, iron, (84, 92, 106), 0.7, 1.9)
    out = tint(out, bronze, (206, 112, 64), 0.4, 1.2)
    out = tint(out, wood, (152, 108, 64), 0.7)
    out = tint(out, red, (44, 60, 96), 0.5)
    y, x = points[..., 1], np.abs(points[..., 0])
    top = points[..., 1].max()
    inlay = (1 - soft(np.abs(x - 0.062), 0.004, 0.007)) * iron * (y > top - 0.22)
    out = out * (1 - inlay[..., None]) + np.array([0.84, 0.46, 0.26]) * inlay[..., None]
    return out, 0.74 - (iron + bronze) * 0.34, np.clip(iron + bronze, 0, 1) * 0.85


HELD = {
    "weapon_spear_bone": (SPEAR, "weapons/spear", paint_bone_spear),
    "tool_axe_hard": (TOOL_AXE, "tools/axe", paint_tool),
    "tool_pickaxe_hard": (PICKAXE, "tools/pickaxe", paint_tool),
}


# --- uscita ---------------------------------------------------------------------

def to_image(rgb):
    return Image.fromarray((np.clip(rgb, 0, 1) * 255 + 0.5).astype(np.uint8))


def material(folder, name, color, maps, normal_from, size=None):
    """Salva le texture e descrive il materiale per make_gear_variants.gd."""
    base = os.path.join(ITEMS, folder, name)
    small = 256 if folder.startswith(("weapons", "tools")) else size or color.shape[0]
    to_image(color).resize((small, small), Image.LANCZOS).save(fresh(base + "_color_v01.jpg"), quality=90)
    to_image(maps).resize((small // 2, small // 2), Image.LANCZOS).save(fresh(base + "_orm_v01.jpg"), quality=88)
    where = "res://assets/items/%s/%s" % (folder, name)
    out = dict(albedo=where + "_color_v01.jpg", orm=where + "_orm_v01.jpg", normal_from=list(normal_from))
    return out


def fresh(path):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    return path


def for_icon(glb, index, color, maps, work, name):
    glb.images[glb.image_of(index, "color")] = to_image(color)
    glb.images[glb.image_of(index, "orm")] = to_image(maps)
    glb.save(os.path.join(work, name + ".glb"))


def main():
    work, only = sys.argv[1], sys.argv[2:]
    os.makedirs(work, exist_ok=True)
    listing = os.path.join(work, "variants.json")
    entries = json.load(open(listing)) if os.path.exists(listing) else {}
    jobs = {}
    for name, (source, folder, paint) in HELD.items():
        jobs[name] = lambda n=name, s=source, f=folder, p=paint: held(n, s, f, p, work)
    for name, job in jobs.items():
        if only and not any(word in name for word in only):
            continue
        entries[name] = job()
        print(name)
    json.dump(entries, open(listing, "w"), indent=1)


if __name__ == "__main__":
    main()
