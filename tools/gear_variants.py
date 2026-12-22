"""Varianti di vestiti, armi e attrezzi da modelli già approvati: stessa forma e stesse normali, colori e materiali rifatti
(docs/progression.md → «Equipaggiamento»: un gradino si riconosce a colpo d'occhio). Senza Blender: tools/glb_paint.py.

  python3 tools/gear_variants.py <cartella di lavoro>        (tutte)
  python3 tools/gear_variants.py <cartella di lavoro> hunter weapon_sword_runekeeper   (solo quelle)

Scrive in assets/items/… le texture (e i .glb senza texture dei pezzi con la forma ritagliata: elmi, collo di pelliccia) e nella
cartella di lavoro i .glb interi per le icone (tools/blender/render_icon.py) e `variants.json`, che
`tools/godot/make_gear_variants.gd` trasforma nelle scene .tscn. Dopo: import, scene, import.
"""
import json
import os
import sys

import numpy as np
from PIL import Image

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from glb_paint import Glb, clip, islands, join, pick, texel_map  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ITEMS = os.path.join(ROOT, "assets/items")
ICE = (0.42, 0.86, 1.0)

# Lettere del futhark antico come tratti in un riquadro largo 0,6 e alto 1.
RUNES = {
    "f": [((0, 0), (0, 1)), ((0, .62), (.5, .95)), ((0, .32), (.5, .65))],
    "u": [((0, 0), (0, 1)), ((0, 1), (.5, .62)), ((.5, .62), (.5, 0))],
    "th": [((0, 0), (0, 1)), ((0, .78), (.45, .5)), ((.45, .5), (0, .24))],
    "r": [((0, 0), (0, 1)), ((0, 1), (.45, .74)), ((.45, .74), (0, .5)), ((0, .5), (.5, 0))],
    "k": [((.45, .95), (0, .5)), ((0, .5), (.45, .05))],
    "h": [((0, 0), (0, 1)), ((.5, 0), (.5, 1)), ((0, .64), (.5, .36))],
    "n": [((.25, 0), (.25, 1)), ((0, .64), (.5, .36))],
    "t": [((.25, 0), (.25, 1)), ((.25, 1), (0, .7)), ((.25, 1), (.5, .7))],
    "z": [((.25, 0), (.25, 1)), ((.25, .5), (0, .95)), ((.25, .5), (.5, .95))],
    "s": [((.45, 1), (.05, .68)), ((.05, .68), (.45, .36)), ((.45, .36), (.05, 0))],
    "o": [((.25, 1), (0, .66)), ((.25, 1), (.5, .66)), ((0, .66), (.5, 0)), ((.5, .66), (0, 0))],
    "l": [((0, 0), (0, 1)), ((0, 1), (.42, .68))],
}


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


# --- rune -----------------------------------------------------------------------

def strokes(u, v, letters, height, gap, width):
    """Quanto un punto (u lungo la scritta, v da 0 a `height`) sta su un tratto delle lettere: 1 dentro, 0 fuori."""
    out = np.zeros(u.shape, np.float32)
    for i, letter in enumerate(letters):
        left = i * (height * 0.6 + gap)
        for (x0, y0), (x1, y1) in RUNES[letter]:
            a = np.array([left + x0 * height, y0 * height])
            d = np.array([left + x1 * height, y1 * height]) - a
            t = np.clip(((u - a[0]) * d[0] + (v - a[1]) * d[1]) / (d @ d), 0, 1)
            far = np.hypot(u - a[0] - t * d[0], v - a[1] - t * d[1])
            out = np.maximum(out, 1 - soft(far, width * 0.5, width))
    return out


def length_of(letters, height, gap):
    return len(letters) * (height * 0.6 + gap) - gap


# --- vestiti --------------------------------------------------------------------

LOOKS = {
    # Pelle chiara e pelliccia, tutto opaco.
    "hunter": dict(cloth=(124, 84, 50), trim=(176, 146, 106), leather=(100, 68, 42), wool=(94, 80, 64), belt=(70, 44, 26),
                   metal=0.0, rough=0.93),
    # Cuoio rosso scuro con borchie e bordi di ferro.
    "studded": dict(cloth=(92, 43, 33), trim=(128, 131, 136), leather=(58, 38, 31), wool=(46, 40, 38), belt=(98, 52, 36),
                    metal=0.85, rough=0.72),
}
SOURCES = {
    "coat": "wear/warden/wear_coat_warden_male_model_v01.glb",
    "bracers": "wear/warden/wear_bracers_warden_male_model_v02.glb",
    "trousers": "wear/warden/wear_trousers_warden_male_model_v03.glb",
    "boots": "wear/warden/wear_boots_warden_male_model_v01.glb",
}
HELMET = "wear/runekeeper/wear_helmet_runekeeper_male_model_v01.glb"
FUR_COAT = "wear/runekeeper/wear_coat_runekeeper_male_model_v01.glb"
SIZES = {"coat": 1024, "bracers": 512, "trousers": 512, "boots": 512, "helmet": 512}


def paint_wear(glb, piece, look):
    size = SIZES[piece]
    rgb = load(glb.image(glb.image_of(0, "color")), size)
    bright, sat = rgb.max(-1), saturation(rgb)
    trim = soft(bright, 0.34, 0.46) * (1 - soft(sat, 0.22, 0.34))
    blue = soft(sat, 0.2, 0.3) * (rgb[..., 2] > rgb[..., 0]) * (1 - trim)
    warm = soft(sat, 0.35, 0.45) * (rgb[..., 0] > rgb[..., 2] * 1.4) * soft(bright, 0.16, 0.22)
    rest = np.clip(1 - trim - blue, 0, 1)
    out = rgb
    if piece == "coat":
        out = tint(out, np.clip(1 - trim, 0, 1), look["cloth"], 0.9)
    elif piece == "trousers":
        out = tint(out, np.clip(1 - trim - warm, 0, 1), look["wool"], 0.8, floor=0.8)
        out = tint(out, warm, look["belt"], 0.8)
    else:
        out = tint(out, blue, look["cloth"], 0.9)
        out = tint(out, rest, look["leather"], 0.7, floor=0.82)
    out = tint(out, trim, look["trim"], 0.6, 1.25)
    out *= (0.86 + 0.28 * noise(out.shape, 5, (14, 14)))[..., None]     # cuoio usato, non tinta unita
    metal, rough = trim * look["metal"], look["rough"] - trim * look["metal"] * 0.34
    if look["metal"] and piece in ("coat", "bracers"):
        shine = studs(glb, piece, size)
        out = out * (1 - shine[1][..., None] * 0.75) * (1 - shine[0][..., None]) + shine[0][..., None] * shine[2][..., None] * np.array([0.72, 0.73, 0.76])
        metal, rough = np.maximum(metal, shine[0] * 0.9), rough * (1 - shine[0]) + 0.42 * shine[0]
    return out, orm(out.shape[:2], rough, metal)


def tuck(under, over, room=0.012):
    """Spinge `under` (braghe) dentro `over` (casacca) finché resta `room` di aria, solo dove uno copre l'altro."""
    skin, normals = over["POSITION"], over["NORMAL"]
    for i, point in enumerate(under["POSITION"]):
        near = np.argmin(((skin - point) ** 2).sum(1))
        out = (point - skin[near]) @ normals[near]
        if np.linalg.norm(skin[near] - point) < 0.035 and out > -room:
            under["POSITION"][i] = point - normals[near] * (out + room)


def studs(glb, piece, size):
    """Borchie di ferro a file sul corpo del capo: (borchia, ombra attorno, luce sopra)."""
    points, normals, covered = texel_map(glb.prim(0), size)
    x, y, z = points[..., 0], points[..., 1], points[..., 2] - 0.04
    if piece == "coat":
        around, up, step, radius = np.arctan2(x, z) * 0.17, y, 0.062, 0.0105
        zone = covered & (y > 0.86) & (y < 1.43) & (np.abs(x) < 0.215)
    else:
        around, up, step, radius = np.arctan2(y - 1.42, z) * 0.05, np.abs(x), 0.034, 0.0065
        zone = covered & (np.abs(x) > 0.46) & (np.abs(x) < 0.60)
    row = np.round(up / step)
    shift = (row % 2) * step * 0.5                                       # a quinconce, come una trapunta
    du = around - shift - np.round((around - shift) / step) * step
    dv = up - row * step
    far = np.hypot(du, dv)
    stud = (1 - soft(far, radius * 0.75, radius)) * zone
    shadow = (1 - soft(np.hypot(du, dv + radius * 0.5), radius, radius * 1.8)) * zone * (1 - stud)
    return stud, shadow, np.clip(0.72 + dv / radius * 0.4, 0.3, 1.1)


def helmet(outfit, work):
    """Dallo stesso elmo chiuso: berretto di cuoio col bordo di pelo, elmo di cuoio e ferro col nasale, elmo chiuso del guardiano."""
    glb = Glb(os.path.join(ITEMS, HELMET))
    whole = glb.prim(0)
    size = SIZES["helmet"]
    rgb = load(glb.image(glb.image_of(0, "color")), size)
    trim = soft(lum(rgb), 0.4, 0.55)
    if outfit == "warden":
        shape = whole
        out = tint(rgb, 1 - trim, (74, 80, 92), 0.45)
        out = tint(out, trim, (184, 138, 74), 0.4, 1.25)
        maps = orm(out.shape[:2], 0.42 - trim * 0.06, 0.85)
    else:
        dome = clip(whole, 1, 1.757, True)
        points, _, covered = texel_map(whole, size)
        band = soft(points[..., 1], 1.752, 1.758) * (1 - soft(points[..., 1], 1.795, 1.8)) * covered
        if outfit == "studded":
            nose = clip(clip(clip(clip(whole, 1, 1.757, False), 0, -0.013, True), 0, 0.013, False), 1, 1.688, True)
            shape = join([dome, clip(nose, 2, 0.12, True)])
            nasal = (np.abs(points[..., 0]) < 0.016) & (points[..., 2] > 0.12) & (points[..., 1] < 1.76)
            iron = np.maximum(np.maximum(trim, band), nasal)
            out = tint(rgb, 1 - iron, (84, 42, 33), 0.5)
            out = tint(out, iron, (134, 138, 144), 0.25, 1.2)
            maps = orm(out.shape[:2], 0.72 - iron * 0.3, iron * 0.9)
        else:
            shape = dome
            rim = shape["POSITION"][:, 1] < 1.798
            out_of = shape["POSITION"] - np.array([0, 0, 0.045], np.float32)
            out_of[:, 1] = 0
            shape["POSITION"][rim] += (out_of / np.linalg.norm(out_of, axis=1, keepdims=True))[rim] * 0.009
            out = tint(rgb, 1 - trim, (112, 74, 44), 0.5)
            out = tint(out, trim, (72, 47, 29), 0.3)
            hair = noise(out.shape, 9, (170, 24)) * 0.5 + noise(out.shape, 10, (60, 90)) * 0.5
            fur = np.array([0.46, 0.38, 0.29], np.float32) * (0.45 + 1.1 * hair[..., None])
            out = out * (1 - band[..., None]) + fur * band[..., None]
            maps = orm(out.shape[:2], 0.94, 0.0)
    name = "wear_helmet_%s" % outfit
    folder = "wear/%s" % outfit
    entry = dict(glb="res://assets/items/%s/%s_male_v01.glb" % (folder, name) if shape is not whole else "res://assets/items/" + HELMET,
                 out="res://assets/items/%s/%s_male_v01.tscn" % (folder, name), root=name,
                 materials=[material(folder, name, out, maps, normal_from=("res://assets/items/" + HELMET, 0))])
    if shape is not whole:
        bare(glb, {(0, 0): shape}, os.path.join(ITEMS, folder, name + "_male_v01.glb"))
        glb.prims[0, 0] = shape
    for_icon(glb, 0, out, maps, work, name, emission=False)
    return entry


def wear(outfit, piece, work):
    look = LOOKS[outfit]
    glb = Glb(os.path.join(ITEMS, SOURCES[piece]))
    out, maps = paint_wear(glb, piece, look)
    name = "wear_%s_%s" % (piece, outfit)
    folder = "wear/%s" % outfit
    materials = [material(folder, name, out, maps, normal_from=("res://assets/items/" + SOURCES[piece], 0))]
    source = "res://assets/items/" + SOURCES[piece]
    icon = glb
    if piece == "trousers":                        # chiare sotto la casacca: dove sfioravano il tessuto si vedevano a macchie
        source = "res://assets/items/%s/%s_male_v01.glb" % (folder, name)
        tuck(glb.prim(0), Glb(os.path.join(ITEMS, SOURCES["coat"])).prim(0))
        bare(glb, {(0, 0): glb.prim(0)}, os.path.join(ITEMS, folder, name + "_male_v01.glb"))
    if outfit == "hunter" and piece == "coat":     # il collo di pelliccia del custode, qui di lupo: cambia la sagoma
        icon = Glb(os.path.join(ITEMS, FUR_COAT))
        icon.prims[0, 0] = glb.prim(0)            # sotto le piastre il giaco del custode ha un buco: qui serve intero
        plates = icon.prim(0, 1)
        pieces = islands(plates)
        fur = pick(plates, pieces == min(np.unique(pieces), key=lambda i: (pieces == i).sum()))
        icon.prims[0, 1] = fur
        color = load(icon.image(icon.image_of(1, "color")), 512)
        shade = np.clip(lum(color) / 0.72, 0.3, 1.25) ** 1.6
        color = np.array([0.43, 0.35, 0.27], np.float32) * shade[..., None] * (0.7 + 0.6 * noise(color.shape, 3, (90, 90)))[..., None]
        rough = orm(color.shape[:2], 0.96, 0.0)
        source = "res://assets/items/%s/%s_male_v01.glb" % (folder, name)
        bare(icon, {(0, 0): glb.prim(0), (0, 1): fur}, os.path.join(ITEMS, folder, name + "_male_v01.glb"))
        materials.append(material(folder, name + "_fur", color, rough, normal_from=("res://assets/items/" + FUR_COAT, 1), size=512))
        icon.images[icon.image_of(1, "color")] = to_image(color)
        icon.images[icon.image_of(1, "orm")] = to_image(rough)
        icon.json["materials"][1].pop("emissiveTexture", None)
        icon.json["materials"][1]["emissiveFactor"] = [0, 0, 0]
    if piece == "bracers":                         # nell'icona il polsino che sta sotto la manica non serve
        for side in (True, False):
            pass
    for_icon(icon, 0, out, maps, work, name, emission=False)
    return dict(glb=source, out="res://assets/items/%s/%s_male_v01.tscn" % (folder, name), root=name, materials=materials)


# --- armi e attrezzi --------------------------------------------------------------

SWORD, AXE = "weapons/sword/weapon_sword_steel_model_v01.glb", "weapons/axe/weapon_axe_war_model_v01.glb"
SPEAR = "weapons/spear/weapon_spear_base_model_v01.glb"
TOOL_AXE, PICKAXE = "tools/axe/tool_axe_iron_model_v02.glb", "tools/pickaxe/tool_pickaxe_iron_model_v02.glb"
SCRIPT = ["t", "z", "f", "r", "u", "n", "s", "th", "o", "l", "h", "k"]


def held(name, source, folder, paint, work):
    glb = Glb(os.path.join(ITEMS, source))
    size = 512
    rgb = load(glb.image(glb.image_of(0, "color")), size)
    old = load(glb.image(glb.image_of(0, "orm")), size)
    points, normals, covered = texel_map(glb.prim(0), size)
    points, normals = spread(points, covered), spread(normals, covered)
    out, rough, metal, glow = paint(rgb, old, points, normals)
    maps = orm(out.shape[:2], rough, metal)
    entry = dict(glb="res://assets/items/" + source, out="res://assets/items/%s/%s.tscn" % (folder, name), root=name,
                 materials=[material(folder, name, out, maps, normal_from=("res://assets/items/" + source, 0), glow=glow)])
    for_icon(glb, 0, out, maps, work, name, emission=glow)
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


def paint_sword(tier):
    def paint(rgb, old, points, normals):
        x, y, side = points[..., 0], points[..., 1], np.sign(normals[..., 2])
        steel = soft(y, 0.232, 0.238)
        guard = (1 - steel) * (soft(y, 0.182, 0.187) + (1 - soft(y, 0.052, 0.058)))
        grip = np.clip(1 - steel - guard, 0, 1)
        edge = soft(np.abs(x), 0.014, 0.021) * steel
        flat = soft(np.abs(normals[..., 2]), 0.55, 0.75) * steel
        if tier == 3:
            out = tint(rgb, steel, (92, 99, 112), 0.55, 1.5)
            out = tint(out, edge, (176, 184, 194), 0.3, 1.2)
            out = tint(out, guard, (190, 140, 74), 0.5, 1.3)
            out = tint(out, grip, (42, 56, 92), 0.6)
            line = braid(y - 0.26, x, 0.42, 0.0075) * flat
            out = out * (1 - line[..., None]) + np.array([0.8, 0.58, 0.28]) * line[..., None]
            return out, 0.36 + grip * 0.4 + line * 0.05, np.clip(steel + guard, 0, 1) * 0.9, None
        out = tint(rgb, steel, (42, 47, 58), 0.6, 1.6)
        out = tint(out, edge, (150, 162, 178), 0.3, 1.2)
        out = tint(out, guard, (168, 176, 186), 0.5, 1.25)
        out = tint(out, grip, (28, 32, 42), 0.6)
        letters = SCRIPT
        glow = strokes(y - 0.26, x * -side + 0.013, letters, 0.026, 0.018, 0.0032) * flat
        out = out * (1 - glow[..., None] * 0.8)
        return out, 0.34 + grip * 0.4, np.clip(steel + guard, 0, 1) * 0.9, glow
    return paint


def paint_spear(tier):
    def paint(rgb, old, points, normals):
        x, y, z = points[..., 0], points[..., 1], points[..., 2]
        head = soft(y, 1.375, 1.382)
        bind = soft(y, 1.12, 1.126) * (1 - head)
        butt = 1 - soft(y, 0.05, 0.056)
        wood = np.clip(1 - head - bind - butt, 0, 1)
        wide = np.hypot(x, z)
        if tier == 1:
            out = tint(rgb, wood, (96, 66, 42), 0.6)
            out = tint(out, head, (226, 212, 178), 0.35, 1.2)
            out = tint(out, bind, (196, 168, 124), 0.5)
            out = tint(out, butt, (214, 198, 164), 0.4)
            crack = soft(noise(out.shape, 21, (46, 70)), 0.66, 0.8) * (head + butt)
            out *= (1 - 0.38 * crack)[..., None]
            return out, 0.78 - (head + butt) * 0.18, 0.0, None
        steel = np.clip(head + butt, 0, 1)
        if tier == 3:
            out = tint(rgb, wood, (70, 52, 40), 0.6)
            out = tint(out, steel, (112, 120, 134), 0.4, 1.4)
            out = tint(out, bind, (190, 140, 74), 0.45, 1.3)
            rings = soft(np.abs(((y - 0.42) % 0.16) - 0.08), 0.068, 0.072) * wood * (y > 0.6)
            out = out * (1 - rings[..., None]) + np.array([0.72, 0.52, 0.27]) * rings[..., None]
            wrap = wood * soft(y, 0.26, 0.262) * (1 - soft(y, 0.5, 0.502))
            out = tint(out, wrap, (42, 56, 92), 0.6)
            return out, 0.72 - (steel + bind + rings) * 0.34, np.clip(steel + bind + rings, 0, 1) * 0.88, None
        out = tint(rgb, wood, (38, 38, 44), 0.6)
        out = tint(out, steel, (46, 52, 64), 0.4, 1.5)
        out = tint(out, bind, (170, 178, 188), 0.45, 1.25)
        wrap = wood * soft(y, 0.26, 0.262) * (1 - soft(y, 0.5, 0.502))
        out = tint(out, wrap, (30, 42, 70), 0.6)
        turn = np.arctan2(x, z) * 0.022
        glow = strokes(y - 0.62, np.abs(turn) - 0.004, ["t", "z", "f", "r", "u", "n", "s", "o", "l", "h"], 0.026, 0.028, 0.0034) * wood
        ring = (1 - soft(np.abs(y - 1.372), 0.004, 0.008)) + (1 - soft(np.abs(y - 0.585), 0.003, 0.006))
        vein = (1 - soft(np.abs(x), 0.0035, 0.007)) * soft(y, 1.42, 1.43) * (1 - soft(y, 1.6, 1.64)) * soft(np.abs(normals[..., 2]), 0.2, 0.5)
        glow = np.clip(np.maximum(np.maximum(glow, ring), vein), 0, 1)
        out = out * (1 - glow[..., None] * 0.8)
        return out, 0.6 - (steel + bind) * 0.24, np.clip(steel + bind, 0, 1) * 0.88, glow
    return paint


def paint_axe(tier):
    def paint(rgb, old, points, normals):
        x, y, side = points[..., 0], points[..., 1], np.sign(normals[..., 2])
        head = soft(old[..., 2], 0.4, 0.55) * soft(y, 1.2, 1.22)
        gold = soft(saturation(rgb), 0.42, 0.52) * soft(rgb.max(-1), 0.42, 0.52) * soft(y, 1.2, 1.22)
        steel = np.clip(head - gold, 0, 1)
        edge = steel * soft(lum(rgb), 0.42, 0.56)
        red = soft(rgb[..., 0] - rgb[..., 1], 0.07, 0.11) * (1 - soft(rgb.max(-1), 0.3, 0.4)) * (1 - steel) * (1 - gold)
        wood = np.clip(1 - steel - gold - red, 0, 1)
        flat = soft(np.abs(normals[..., 2]), 0.7, 0.85)
        if tier == 3:
            out = tint(rgb, steel, (72, 80, 95), 0.6, 1.9)
            out = tint(out, edge, (172, 180, 192), 0.4, 1.2)
            out = tint(out, wood, (82, 62, 48), 0.6)
            out = tint(out, red, (40, 54, 90), 0.6)
            out = tint(out, gold, (206, 152, 78), 0.3, 1.2)
            return out, 0.7 - head * 0.32, np.clip(head, 0, 1) * 0.88, None
        out = tint(rgb, steel, (36, 41, 52), 0.6, 1.9)
        out = tint(out, edge, (152, 164, 180), 0.4, 1.2)
        out = tint(out, wood, (40, 40, 46), 0.6)
        out = tint(out, red, (28, 38, 64), 0.6)
        out = tint(out, gold, (36, 41, 52), 0.3)
        reach = np.abs(x)
        right = strokes((reach - 0.095) * 1.0, (y - 1.455) * np.where(x * side > 0, 1, 1) + 0.03, ["t", "z"], 0.07, 0.022, 0.0065)
        shaft = strokes(y - 0.86, np.abs(x) + 0.012, ["f", "u", "r", "n", "o", "s"], 0.024, 0.026, 0.0034) * (1 - soft(y, 1.2, 1.21))
        glow = np.clip(right * flat * soft(y, 1.3, 1.32) + shaft * flat, 0, 1)
        out = out * (1 - glow[..., None] * 0.8)
        return out, 0.6 - head * 0.24, np.clip(head, 0, 1) * 0.88, glow
    return paint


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
    return out, 0.74 - (iron + bronze) * 0.34, np.clip(iron + bronze, 0, 1) * 0.85, None


def braid(along, across, length, height):
    """Treccia incisa: due onde che si incrociano dentro due righe."""
    inside = (along > 0) & (along < length)
    wave = np.sin(along * 2 * np.pi / 0.05) * height * 0.62
    lines = [np.abs(across - wave), np.abs(across + wave), np.abs(np.abs(across) - height * 1.2)]
    return np.clip(1 - soft(np.minimum(np.minimum(*lines[:2]), lines[2]), 0.0011, 0.0021), 0, 1) * inside


HELD = {
    "weapon_spear_bone": (SPEAR, "weapons/spear", paint_spear(1)),
    "weapon_spear_warden": (SPEAR, "weapons/spear", paint_spear(3)),
    "weapon_spear_runekeeper": (SPEAR, "weapons/spear", paint_spear(4)),
    "weapon_sword_warden": (SWORD, "weapons/sword", paint_sword(3)),
    "weapon_sword_runekeeper": (SWORD, "weapons/sword", paint_sword(4)),
    "weapon_axe_warden": (AXE, "weapons/axe", paint_axe(3)),
    "weapon_axe_runekeeper": (AXE, "weapons/axe", paint_axe(4)),
    "tool_axe_hard": (TOOL_AXE, "tools/axe", paint_tool),
    "tool_pickaxe_hard": (PICKAXE, "tools/pickaxe", paint_tool),
}


# --- uscita ---------------------------------------------------------------------

def to_image(rgb):
    return Image.fromarray((np.clip(rgb, 0, 1) * 255 + 0.5).astype(np.uint8))


def material(folder, name, color, maps, normal_from, glow=None, size=None):
    """Salva le texture e descrive il materiale per make_gear_variants.gd."""
    base = os.path.join(ITEMS, folder, name)
    small = 256 if folder.startswith(("weapons", "tools")) else size or color.shape[0]
    to_image(color).resize((small, small), Image.LANCZOS).save(fresh(base + "_color_v01.jpg"), quality=90)
    to_image(maps).resize((small // 2, small // 2), Image.LANCZOS).save(fresh(base + "_orm_v01.jpg"), quality=88)
    where = "res://assets/items/%s/%s" % (folder, name)
    out = dict(albedo=where + "_color_v01.jpg", orm=where + "_orm_v01.jpg", normal_from=list(normal_from))
    if glow is not None:
        to_image(glow[..., None] * np.array(ICE, np.float32)).save(fresh(base + "_glow_v01.png"))
        out["glow"] = where + "_glow_v01.png"
    return out


def fresh(path):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    return path


def bare(glb, prims, path):
    """Il .glb solo con forma e pesi: texture e materiali arrivano dalla scena, così normali e colori non si ripetono."""
    copy = Glb.__new__(Glb)
    copy.json, copy.bin, copy.images = json.loads(json.dumps(glb.json)), glb.bin, {}
    copy.prims = dict(prims)
    copy.json["materials"] = [{"name": m["name"], "doubleSided": True} for m in copy.json["materials"]]
    for key in ("images", "textures", "samplers", "extensionsUsed"):
        copy.json.pop(key, None)
    copy.json["images"] = []
    copy.save(fresh(path))


def for_icon(glb, index, color, maps, work, name, emission):
    glb.images[glb.image_of(index, "color")] = to_image(color)
    glb.images[glb.image_of(index, "orm")] = to_image(maps)
    if emission is False:
        glb.json["materials"][index].pop("emissiveTexture", None)
        glb.json["materials"][index]["emissiveFactor"] = [0, 0, 0]
    elif emission is not None:
        glb.set_emission(index, to_image(emission[..., None] * np.array(ICE, np.float32)), 4.0)
    glb.save(os.path.join(work, name + ".glb"))


def main():
    work, only = sys.argv[1], sys.argv[2:]
    os.makedirs(work, exist_ok=True)
    listing = os.path.join(work, "variants.json")
    entries = json.load(open(listing)) if os.path.exists(listing) else {}
    jobs = {}
    for outfit in LOOKS:
        for piece in SOURCES:
            jobs["wear_%s_%s" % (piece, outfit)] = lambda o=outfit, p=piece: wear(o, p, work)
    for outfit in (*LOOKS, "warden"):
        jobs["wear_helmet_%s" % outfit] = lambda o=outfit: helmet(o, work)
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
