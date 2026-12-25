"""Modelli .glb con un canale metallico alto: TRELLIS e Meshy a volte lo danno anche a pietra e legno, che in gioco escono quasi neri
e lucidi (docs: .claude/skills/asset-3d/SKILL.md, «Problemi noti»). Per ognuno: media del metallo, percentili 10/50/90, file, materiale.

    python tools/glb_metal.py                       tutti i modelli in assets/
    python tools/glb_metal.py <a.glb> …             solo questi
    python tools/glb_metal.py --zero <a.glb> …      metallicFactor a 0 nei materiali di questi (forma e texture restano identiche)
"""
import glob, io, json, struct, sys

import numpy as np
from PIL import Image

LIMIT = 0.12


def read(path):
    data = open(path, "rb").read()
    size = struct.unpack("<I", data[12:16])[0]
    return json.loads(data[20:20 + size]), data[20 + size:]


def scan(path):
    doc, rest = read(path)
    for mat in doc.get("materials", []):
        pbr = mat.get("pbrMetallicRoughness", {})
        factor = pbr.get("metallicFactor", 1)
        if factor == 0:
            continue
        if "metallicRoughnessTexture" not in pbr:
            if factor > LIMIT:
                print("fattore %.2f  %s [%s]" % (factor, path, mat.get("name")))
            continue
        image = doc["images"][doc["textures"][pbr["metallicRoughnessTexture"]["index"]]["source"]]
        if "bufferView" not in image:
            print("texture fuori dal file: %s" % path)
            continue
        view = doc["bufferViews"][image["bufferView"]]
        at = 8 + view.get("byteOffset", 0)          # 8 = testata del blocco binario
        metal = np.asarray(Image.open(io.BytesIO(rest[at:at + view["byteLength"]])).convert("RGB"))[..., 2] / 255.0 * factor
        if metal.mean() > LIMIT:
            print("%.2f  p10 %.2f p50 %.2f p90 %.2f  %s [%s]" % (metal.mean(), *np.percentile(metal, [10, 50, 90]), path, mat.get("name")))


def zero(path):
    doc, rest = read(path)
    for mat in doc.get("materials", []):
        mat.setdefault("pbrMetallicRoughness", {})["metallicFactor"] = 0
    text = json.dumps(doc, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    with open(path, "wb") as f:
        f.write(struct.pack("<4sII", b"glTF", 2, 20 + len(text) + len(rest)) + struct.pack("<I4s", len(text), b"JSON") + text + rest)
    print("metallo a 0: %s" % path)


names = [a for a in sys.argv[1:] if a != "--zero"]
for name in names or sorted(glob.glob("assets/**/*.glb", recursive=True)):
    (zero if "--zero" in sys.argv else scan)(name.replace("\\", "/"))
