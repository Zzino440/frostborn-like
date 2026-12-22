"""Unisce in un solo .glb le clip di più file con lo stesso scheletro, senza Blender.

Il rig di Meshy dà gratis camminata e corsa in due file a parte, le clip della libreria arrivano in un terzo, a volte con
l'armatura girata (Z in alto): qui la base resta byte per byte com'è (mesh, ossa, texture) e le clip degli altri file si
aggiungono per nome dell'osso, portando nel suo spazio i movimenti dell'osso radice.

Uso: python tools/glb_merge_clips.py <base.glb> <out.glb> [altro.glb …] [--name vecchio=nuovo …]
        [--soften clip=ampiezza:tempo:quota …] [--drop clip=metri:da:a …] [--tint r,g,b]
--name = nuovo nome di una clip (es. leopard_idle=bear_idle).
--soften (coi nomi nuovi) = la stessa clip con le oscillazioni attorno alla posa media ridotte ad `ampiezza`, `tempo` volte
più lunga e con l'osso radice spostato di `quota` m: da un galoppo da corridore a quello pesante di un orso.
--drop (coi nomi nuovi) = l'osso radice scende di `metri` tra gli istanti `da` e `a`: una morte che resta sospesa a mezz'aria.
--tint = tinta sopra il colore (0–1, come `albedo_color` in Godot): scalda o raffredda la texture senza rifarla.
Stampa le clip con la durata.
"""
import json
import math
import struct
import sys

TYPES = {"SCALAR": 1, "VEC3": 3, "VEC4": 4}


def load(path: str) -> tuple[dict, bytes]:
    data = open(path, "rb").read()
    size = struct.unpack("<I", data[12:16])[0]
    return json.loads(data[20:20 + size]), data[20 + size + 8:]


def floats(gltf: dict, binary: bytes, index: int) -> list[tuple]:
    acc = gltf["accessors"][index]
    view = gltf["bufferViews"][acc["bufferView"]]
    n = TYPES[acc["type"]]
    if acc["componentType"] != 5126 or view.get("byteStride", n * 4) != n * 4:
        sys.exit(f"chiavi non in float compatti nell'accessor {index}")
    start = view.get("byteOffset", 0) + acc.get("byteOffset", 0)
    flat = struct.unpack_from(f"<{acc['count'] * n}f", binary, start)
    return [flat[i * n:(i + 1) * n] for i in range(acc["count"])]


def qmul(a, b):
    ax, ay, az, aw = a
    bx, by, bz, bw = b
    return (aw * bx + ax * bw + ay * bz - az * by, aw * by - ax * bz + ay * bw + az * bx,
            aw * bz + ax * by - ay * bx + az * bw, aw * bw - ax * bx - ay * by - az * bz)


def rotate(q, v):
    x, y, z, _ = qmul(qmul(q, (*v, 0.0)), (-q[0], -q[1], -q[2], q[3]))
    return (x, y, z)


def rest(gltf: dict, index: int) -> tuple:
    node = gltf["nodes"][index]
    if "matrix" in node or max(abs(s - 1.0) for s in node.get("scale", [1, 1, 1])) > 1e-3:
        sys.exit(f"{node.get('name')}: riposo con matrice o scala, non previsto")
    return tuple(node.get("rotation", [0, 0, 0, 1])), tuple(node.get("translation", [0, 0, 0]))


def parents(gltf: dict) -> dict:
    return {c: i for i, n in enumerate(gltf["nodes"]) for c in n.get("children", [])}


def world(gltf: dict, index: int, up: dict) -> tuple:
    """Rotazione e posizione a riposo nello spazio del file."""
    q, t = rest(gltf, index)
    while index in up:
        index = up[index]
        pq, pt = rest(gltf, index)
        q, t = qmul(pq, q), tuple(a + b for a, b in zip(rotate(pq, t), pt))
    return q, t


def slerp(a, b, k):
    d = sum(x * y for x, y in zip(a, b))
    if d < 0:
        b, d = tuple(-x for x in b), -d
    if d > 0.9995:
        q = tuple(x + (y - x) * k for x, y in zip(a, b))
    else:
        angle = math.acos(d)
        q = tuple((x * math.sin((1 - k) * angle) + y * math.sin(k * angle)) / math.sin(angle) for x, y in zip(a, b))
    size = math.sqrt(sum(x * x for x in q))
    return tuple(x / size for x in q)


options: dict[str, list[str]] = {"": []}
word = ""
for a in sys.argv[1:]:
    if a.startswith("--"):
        word = a
        options[word] = []
    else:
        options[word].append(a)
files = options[""]
names = dict(a.split("=", 1) for a in options.get("--name", []))
base_path, out, others = files[0], files[1], files[2:]
base, binary = load(base_path)
new_bin = bytearray(binary[:base["buffers"][0]["byteLength"]])
up = parents(base)
by_name = {n.get("name"): i for i, n in enumerate(base["nodes"])}
base.setdefault("animations", [])


def add(values: list[tuple], kind: str) -> int:
    while len(new_bin) % 4:
        new_bin.append(0)
    base["bufferViews"].append({"buffer": 0, "byteOffset": len(new_bin), "byteLength": len(values) * TYPES[kind] * 4})
    new_bin.extend(struct.pack(f"<{len(values) * TYPES[kind]}f", *[x for v in values for x in v]))
    base["accessors"].append({"bufferView": len(base["bufferViews"]) - 1, "componentType": 5126, "count": len(values),
                              "type": kind, "min": [min(c) for c in zip(*values)], "max": [max(c) for c in zip(*values)]})
    return len(base["accessors"]) - 1


for path in others:
    gltf, data = load(path)
    their_up = parents(gltf)
    for anim in gltf.get("animations", []):
        clip = {"name": anim.get("name", "clip"), "channels": [], "samplers": []}
        times: dict[int, int] = {}
        for channel in anim["channels"]:
            theirs = channel["target"]["node"]
            name = gltf["nodes"][theirs].get("name")
            if name not in by_name:
                sys.exit(f"{path}: l'osso {name} non c'è nella base")
            ours, part = by_name[name], channel["target"]["path"]
            sampler = anim["samplers"][channel["sampler"]]
            values = floats(gltf, data, sampler["output"])
            q, t = rest(gltf, theirs)
            oq, ot = rest(base, ours)
            same = max(abs(a - b) for a, b in zip(t, ot)) < 1e-3 and abs(abs(sum(a * b for a, b in zip(q, oq))) - 1) < 1e-5
            if not same:
                if their_up.get(theirs) in gltf["skins"][0]["joints"]:
                    sys.exit(f"{path}: riposo diverso per {name}, scheletri non uguali")
                pq, pt = world(gltf, their_up[theirs], their_up)
                bq, bt = world(base, up[ours], up)
                inv = (-bq[0], -bq[1], -bq[2], bq[3])
                turn = qmul(inv, pq)
                move = rotate(inv, tuple(a - b for a, b in zip(pt, bt)))
                if part == "rotation":
                    values = [qmul(turn, v) for v in values]
                elif part == "translation":
                    values = [tuple(a + b for a, b in zip(rotate(turn, v), move)) for v in values]
            if sampler["input"] not in times:
                times[sampler["input"]] = add(floats(gltf, data, sampler["input"]), "SCALAR")
            clip["samplers"].append({"input": times[sampler["input"]], "interpolation": sampler.get("interpolation", "LINEAR"),
                                     "output": add(values, "VEC4" if part == "rotation" else "VEC3")})
            clip["channels"].append({"sampler": len(clip["samplers"]) - 1, "target": {"node": ours, "path": part}})
        base["animations"].append(clip)

for anim in base["animations"]:
    anim["name"] = names.get(anim.get("name"), anim.get("name"))

def rewrite(index: int, values: list[tuple]) -> None:
    """Le stesse chiavi con altri valori, al loro posto."""
    acc = base["accessors"][index]
    start = base["bufferViews"][acc["bufferView"]].get("byteOffset", 0) + acc.get("byteOffset", 0)
    struct.pack_into(f"<{len(values) * len(values[0])}f", new_bin, start, *[x for v in values for x in v])
    acc["min"], acc["max"] = [min(c) for c in zip(*values)], [max(c) for c in zip(*values)]


for rule in options.get("--soften", []):
    name, numbers = rule.split("=", 1)
    amount, slow, lift = (float(x) for x in numbers.split(":"))
    anim = next(a for a in base["animations"] if a["name"] == name)
    for index in {s["input"] for s in anim["samplers"]}:
        rewrite(index, [(t[0] * slow,) for t in floats(base, new_bin, index)])
    for channel in anim["channels"]:
        index = anim["samplers"][channel["sampler"]]["output"]
        values = floats(base, new_bin, index)
        if channel["target"]["path"] == "rotation":
            same = [v if sum(a * b for a, b in zip(v, values[0])) >= 0 else tuple(-x for x in v) for v in values]
            size = math.sqrt(sum(sum(c) ** 2 for c in zip(*same)))
            middle = tuple(sum(c) / size for c in zip(*same))
            rewrite(index, [slerp(middle, v, amount) for v in same])
        elif channel["target"]["path"] == "translation":
            middle = [sum(c) / len(values) for c in zip(*values)]
            root = up.get(channel["target"]["node"]) not in base["skins"][0]["joints"]
            rewrite(index, [tuple(m + (x - m) * amount + (lift if root and i == 1 else 0.0)
                                  for i, (m, x) in enumerate(zip(middle, v))) for v in values])
for rule in options.get("--drop", []):
    name, numbers = rule.split("=", 1)
    metres, start, end = (float(x) for x in numbers.split(":"))
    anim = next(a for a in base["animations"] if a["name"] == name)
    for channel in anim["channels"]:
        if channel["target"]["path"] == "translation" and up.get(channel["target"]["node"]) not in base["skins"][0]["joints"]:
            sampler = anim["samplers"][channel["sampler"]]
            when = [min(max((t[0] - start) / (end - start), 0.0), 1.0) for t in floats(base, new_bin, sampler["input"])]
            values = floats(base, new_bin, sampler["output"])
            if len(when) != len(values):
                sys.exit(f"{name}: chiavi di posizione senza un istante ciascuna")
            rewrite(sampler["output"], [(x, y - metres * k * k * (3 - 2 * k), z) for (x, y, z), k in zip(values, when)])
if "--tint" in options:
    tint = [float(x) for x in options["--tint"][0].split(",")]
    linear = [x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in tint]
    for material in base["materials"]:
        material.setdefault("pbrMetallicRoughness", {})["baseColorFactor"] = [round(x, 4) for x in linear] + [1.0]
while len(new_bin) % 4:
    new_bin.append(0)
base["buffers"][0]["byteLength"] = len(new_bin)
js = json.dumps(base, separators=(",", ":")).encode()
js += b" " * (-len(js) % 4)
with open(out, "wb") as f:
    f.write(struct.pack("<4sII", b"glTF", 2, 12 + 8 + len(js) + 8 + len(new_bin)))
    f.write(struct.pack("<I4s", len(js), b"JSON") + js)
    f.write(struct.pack("<I4s", len(new_bin), b"BIN\x00") + new_bin)
clips = {a["name"]: round(max(base["accessors"][s["input"]]["max"][0] for s in a["samplers"]), 3) for a in base["animations"]}
print(f"STATS clip={clips}")
