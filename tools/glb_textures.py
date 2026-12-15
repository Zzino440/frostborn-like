"""Riduce le texture dentro un .glb senza toccare il resto (mesh, scheletro, animazioni restano byte per byte).

Per i modelli con scheletro e animazioni (Meshy): passarli da Blender (slim_model.py) sposta la posizione a riposo
dell'osso radice ma non le chiavi delle clip, e in Godot il modello sprofonda.

Uso: python tools/glb_textures.py <in.glb> <out.glb> [--tex 1024] [--quality 85]
Ogni immagine più grande di --tex diventa --tex di lato, in JPEG (anche la normal map: in Godot si ricomprime in VRAM).
"""
import io
import json
import struct
import sys

from PIL import Image

args = sys.argv[1:]
src, out = args[:2]
tex = int(args[args.index("--tex") + 1]) if "--tex" in args else 1024
quality = int(args[args.index("--quality") + 1]) if "--quality" in args else 85

data = open(src, "rb").read()
json_len = struct.unpack("<I", data[12:16])[0]
gltf = json.loads(data[20:20 + json_len])
bin_start = 20 + json_len + 8
bin_len = struct.unpack("<I", data[20 + json_len:24 + json_len])[0]
binary = data[bin_start:bin_start + bin_len]

# Nuovo buffer: ogni bufferView copiato com'era, tranne quelli delle immagini, ricodificati
image_views = {im["bufferView"]: i for i, im in enumerate(gltf.get("images", [])) if "bufferView" in im}
new_bin = bytearray()
for v, view in enumerate(gltf["bufferViews"]):
    chunk = binary[view.get("byteOffset", 0):view.get("byteOffset", 0) + view["byteLength"]]
    if v in image_views:
        img = Image.open(io.BytesIO(chunk)).convert("RGB")
        if max(img.size) > tex:
            img = img.resize((tex, tex) if img.size[0] == img.size[1]
                             else (tex, round(img.size[1] * tex / img.size[0])), Image.LANCZOS)
        buf = io.BytesIO()
        img.save(buf, "JPEG", quality=quality)
        chunk = buf.getvalue()
        gltf["images"][image_views[v]]["mimeType"] = "image/jpeg"
    while len(new_bin) % 4:
        new_bin.append(0)
    view["byteOffset"] = len(new_bin)
    view["byteLength"] = len(chunk)
    new_bin += chunk
while len(new_bin) % 4:
    new_bin.append(0)
gltf["buffers"][0]["byteLength"] = len(new_bin)

js = json.dumps(gltf, separators=(",", ":")).encode()
js += b" " * (-len(js) % 4)
total = 12 + 8 + len(js) + 8 + len(new_bin)
with open(out, "wb") as f:
    f.write(struct.pack("<4sII", b"glTF", 2, total))
    f.write(struct.pack("<I4s", len(js), b"JSON") + js)
    f.write(struct.pack("<I4s", len(new_bin), b"BIN\x00") + new_bin)
sizes = [Image.open(io.BytesIO(new_bin[gltf["bufferViews"][v]["byteOffset"]:][:gltf["bufferViews"][v]["byteLength"]])).size
         for v in image_views]
print(f"STATS images={sizes} file_mb={total / 1048576:.2f}")
