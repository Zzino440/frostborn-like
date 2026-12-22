"""Leggere un .glb senza Blender, sapere quale punto del modello sta sotto ogni pixel della texture e riscriverlo con
texture o triangoli diversi. È la base di tools/gear_variants.py (varianti di vestiti, armi e attrezzi).
Solo numpy e Pillow. Il file scritto tiene nodi, scheletro e pesi com'erano: si importa in Godot come l'originale.
"""
import io
import json
import struct

import numpy as np
from PIL import Image

COMPONENT = {5121: np.uint8, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
WIDTH = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}


class Glb:
    def __init__(self, path):
        raw = open(path, "rb").read()
        size = struct.unpack("<I", raw[12:16])[0]
        self.json = json.loads(raw[20:20 + size])
        self.bin = raw[28 + size:]
        self.images = {}      # indice → PIL.Image messa al posto di quella del file
        self.prims = {}       # (mesh, primitiva) → {attributo: array, "indices": array} riscritti

    def view(self, index):
        v = self.json["bufferViews"][index]
        start = v.get("byteOffset", 0)
        return self.bin[start:start + v["byteLength"]]

    def accessor(self, index):
        a = self.json["accessors"][index]
        kind, width = COMPONENT[a["componentType"]], WIDTH[a["type"]]
        data = np.frombuffer(self.view(a["bufferView"]), kind, a["count"] * width, a.get("byteOffset", 0))
        return data.reshape(-1, width) if width > 1 else data

    def prim(self, mesh, prim=0):
        """Attributi e indici di una primitiva, già riscritti se qualcuno l'ha cambiata."""
        if (mesh, prim) not in self.prims:
            p = self.json["meshes"][mesh]["primitives"][prim]
            out = {name: self.accessor(i).copy() for name, i in p["attributes"].items()}
            out["indices"] = self.accessor(p["indices"]).astype(np.uint32).reshape(-1, 3)
            self.prims[mesh, prim] = out
        return self.prims[mesh, prim]

    def image(self, index):
        return self.images.get(index) or Image.open(io.BytesIO(self.view(self.json["images"][index]["bufferView"])))

    def image_of(self, material, slot):
        """Indice dell'immagine di un materiale: "color", "orm", "normal", "emission" (None = non c'è)."""
        m = self.json["materials"][material]
        ref = {"color": m["pbrMetallicRoughness"].get("baseColorTexture"),
               "orm": m["pbrMetallicRoughness"].get("metallicRoughnessTexture"),
               "normal": m.get("normalTexture"), "emission": m.get("emissiveTexture")}[slot]
        return None if ref is None else self.json["textures"][ref["index"]]["source"]

    def set_emission(self, material, image, strength):
        """Aggiunge o cambia la texture che brilla."""
        index = self.image_of(material, "emission")
        if index is None:
            index = len(self.json["images"])
            self.json["images"].append({"mimeType": "image/png", "name": "emission"})
            self.json["textures"].append({"source": index})
            self.json["materials"][material]["emissiveTexture"] = {"index": len(self.json["textures"]) - 1}
        self.images[index] = image
        m = self.json["materials"][material]
        m["emissiveFactor"] = [1, 1, 1]
        m.setdefault("extensions", {})["KHR_materials_emissive_strength"] = {"emissiveStrength": strength}
        used = self.json.setdefault("extensionsUsed", [])
        if "KHR_materials_emissive_strength" not in used:
            used.append("KHR_materials_emissive_strength")

    def save(self, path):
        j = json.loads(json.dumps(self.json))
        for (mesh, prim), data in self.prims.items():
            p = j["meshes"][mesh]["primitives"][prim]
            for name, array in data.items():
                a = j["accessors"][p["indices"] if name == "indices" else p["attributes"][name]]
                a["count"] = array.size if name == "indices" else len(array)
                a["_data"] = (array.astype(np.uint32) if name == "indices" else array.astype(COMPONENT[a["componentType"]])).tobytes()
                if name == "indices":
                    a["componentType"] = 5125
                if name == "POSITION":
                    a["min"], a["max"] = array.min(0).tolist(), array.max(0).tolist()
        views, blob = [], bytearray()

        def add(data, target=None):
            while len(blob) % 4:
                blob.append(0)
            views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": len(data)} | ({"target": target} if target else {}))
            blob.extend(data)
            return len(views) - 1

        for a in j["accessors"]:
            data = a.pop("_data", None)
            if data is None:
                start = a.pop("byteOffset", 0)
                length = a["count"] * WIDTH[a["type"]] * np.dtype(COMPONENT[a["componentType"]]).itemsize
                data = self.view(a["bufferView"])[start:start + length]
            a.pop("byteOffset", None)
            a["bufferView"] = add(data)
        for i, image in enumerate(j["images"]):
            if i in self.images:
                buffer = io.BytesIO()
                jpeg = image.get("mimeType") == "image/jpeg"
                self.images[i].convert("RGB").save(buffer, "JPEG" if jpeg else "PNG", **({"quality": 90} if jpeg else {}))
                image["bufferView"] = add(buffer.getvalue())
            else:
                image["bufferView"] = add(self.view(image["bufferView"]))
        j["bufferViews"], j["buffers"] = views, [{"byteLength": len(blob)}]
        text = json.dumps(j, separators=(",", ":")).encode()
        text += b" " * (-len(text) % 4)
        blob.extend(b"\0" * (-len(blob) % 4))
        with open(path, "wb") as f:
            f.write(struct.pack("<4sII", b"glTF", 2, 28 + len(text) + len(blob)))
            f.write(struct.pack("<I4s", len(text), b"JSON") + text)
            f.write(struct.pack("<I4s", len(blob), b"BIN\0") + bytes(blob))


def texel_map(prim, size):
    """Per ogni pixel della texture il punto e la normale del modello che ci stanno sotto: (punti, normali, coperto)."""
    points = np.zeros((size, size, 3), np.float32)
    normals = np.zeros((size, size, 3), np.float32)
    covered = np.zeros((size, size), bool)
    uv = prim["TEXCOORD_0"] * size - 0.5
    for tri in prim["indices"]:
        a, b, c = uv[tri]
        low = np.maximum(np.floor(np.minimum(np.minimum(a, b), c)).astype(int) - 1, 0)
        high = np.minimum(np.ceil(np.maximum(np.maximum(a, b), c)).astype(int) + 2, size)
        area = (b[0] - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (b[1] - a[1])
        if abs(area) < 1e-9 or (high <= low).any():
            continue
        x, y = np.meshgrid(np.arange(low[0], high[0]), np.arange(low[1], high[1]))
        w1 = ((x - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (y - a[1])) / area
        w2 = ((b[0] - a[0]) * (y - a[1]) - (x - a[0]) * (b[1] - a[1])) / area
        w0 = 1 - w1 - w2
        inside = (w0 > -0.02) & (w1 > -0.02) & (w2 > -0.02)
        weights = np.stack([w0, w1, w2], -1)[inside]
        rows, cols = y[inside], x[inside]
        points[rows, cols] = weights @ prim["POSITION"][tri]
        normals[rows, cols] = weights @ prim["NORMAL"][tri]
        covered[rows, cols] = True
    return points, normals, covered


def clip(prim, axis, value, above):
    """Taglia una primitiva con un piano (`axis` 0 = X, 1 = Y, 2 = Z): resta il lato sopra `value` (o sotto), coi triangoli a
    cavallo divisi sul piano."""
    data = {k: v for k, v in prim.items() if k != "indices"}
    tris = prim["indices"]
    level = data["POSITION"][:, axis]
    side = (level[tris] >= value) == above
    extra = {k: [] for k in data}
    count = len(level)
    fresh = []
    cut = side.any(1) & ~side.all(1)
    for tri, inside in zip(tris[cut], side[cut]):
        ring = []
        for i in range(3):
            p, q = tri[i], tri[(i + 1) % 3]
            if inside[i]:
                ring.append(p)
            if inside[i] != inside[(i + 1) % 3]:
                t = (value - level[p]) / (level[q] - level[p])
                for k, v in data.items():
                    near = v[p] if t < 0.5 else v[q]
                    extra[k].append(near if k in ("JOINTS_0", "WEIGHTS_0") else v[p] * (1 - t) + v[q] * t)
                ring.append(count)
                count += 1
        fresh += [[ring[0], ring[i], ring[i + 1]] for i in range(1, len(ring) - 1)]
    out = {k: np.concatenate([v, np.array(extra[k], v.dtype).reshape(-1, *v.shape[1:])]) for k, v in data.items()}
    out["indices"] = np.concatenate([tris[side.all(1)], np.array(fresh, np.uint32).reshape(-1, 3)]).astype(np.uint32)
    return compact(out)


def join(prims):
    """Più pezzi in una primitiva sola."""
    starts = np.cumsum([0] + [len(p["POSITION"]) for p in prims[:-1]])
    out = {k: np.concatenate([p[k] for p in prims]) for k in prims[0] if k != "indices"}
    out["indices"] = np.concatenate([p["indices"] + s for p, s in zip(prims, starts)]).astype(np.uint32)
    return out


def pick(prim, triangles):
    """Solo i triangoli scelti (maschera)."""
    return compact(dict(prim, indices=prim["indices"][triangles]))


def compact(prim):
    """Toglie i vertici che nessun triangolo usa più."""
    used, inverse = np.unique(prim["indices"], return_inverse=True)
    out = {k: v[used] for k, v in prim.items() if k != "indices"}
    out["indices"] = inverse.reshape(-1, 3).astype(np.uint32)
    return out


def islands(prim):
    """Numero del pezzo staccato a cui appartiene ogni triangolo (vertici uniti per posizione)."""
    _, welded = np.unique(np.round(prim["POSITION"], 5), axis=0, return_inverse=True)
    welded = welded.reshape(-1)
    tris = welded[prim["indices"]]
    label = np.arange(welded.max() + 1)
    while True:
        low = label[tris].min(1)
        before = label.copy()
        for i in range(3):
            np.minimum.at(label, tris[:, i], low)
        label = label[label]
        if (label == before).all():
            return label[tris[:, 0]]
