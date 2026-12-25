"""Toglie un'immagine da un .glb e la fa leggere da un file accanto, così più modelli usano la stessa texture invece di portarsene
una copia l'uno (gli occhi della gente: skill asset-hair). Il resto rimane byte per byte.

Uso: python tools/glb_share_image.py <file.glb> <inizio del nome dell'immagine> <file nella stessa cartella>
Poi via il .png estratto da Godot per quel modello (col suo .import) e un --import.
"""
import json
import struct
import sys
from pathlib import Path

glb, name, shared = Path(sys.argv[1]), sys.argv[2], sys.argv[3]
if not (glb.parent / shared).exists():
    sys.exit(f"SHARE errore: {shared} non è accanto a {glb.name}")
data = glb.read_bytes()
json_len = struct.unpack("<I", data[12:16])[0]
gltf = json.loads(data[20:20 + json_len])
binary = data[28 + json_len:]
found = [im for im in gltf["images"] if im.get("name", "").startswith(name) and "bufferView" in im]
if len(found) != 1:
    sys.exit(f"SHARE errore: {len(found)} immagini «{name}…» dentro {glb.name}")
gone = found[0].pop("bufferView")
found[0].pop("mimeType", None)
found[0]["uri"] = shared

new_bin = bytearray()
for v, view in enumerate(gltf["bufferViews"]):   # la vista tolta resta, vuota: gli indici delle altre non cambiano
    chunk = b"\0" * 4 if v == gone else binary[view.get("byteOffset", 0):view.get("byteOffset", 0) + view["byteLength"]]
    new_bin += b"\0" * (-len(new_bin) % 4)
    view["byteOffset"], view["byteLength"] = len(new_bin), len(chunk)
    new_bin += chunk
new_bin += b"\0" * (-len(new_bin) % 4)
gltf["buffers"][0]["byteLength"] = len(new_bin)

js = json.dumps(gltf, separators=(",", ":")).encode()
js += b" " * (-len(js) % 4)
glb.write_bytes(struct.pack("<4sII", b"glTF", 2, 28 + len(js) + len(new_bin)) + struct.pack("<I4s", len(js), b"JSON") + js
                + struct.pack("<I4s", len(new_bin), b"BIN\0") + new_bin)
print(f"SHARE ok {glb.name}: {len(data) / 1e6:.2f} → {glb.stat().st_size / 1e6:.2f} MB, legge {shared}")
