"""Scheletro e pesi del Signore dell'inverno: rifà la parte sbagliata del rig automatico di Meshy, senza Blender.

Il rig automatico (scheletro Mixamo con le dita) sul suo corpo largo salta i gomiti, aggiunge ossa in più per un braccio
e lega il mantello alle braccia. Qui restano buone le gambe e le dita; articolazioni e pesi di spalle, braccia, testa,
barba, mantello e gonna sono ricalcolati dalla posizione, uguali a destra e a sinistra. I cristalli di ghiaccio stanno
ognuno su ossa fisse (non si piegano) e diventano una mesh a parte, «Ice», che una variante può nascondere.

Uso: python tools/rig_lord.py <rig_meshy.glb> <out.glb>
Le immagini passano com'erano; colore, luce e varianti li fa tools/lord_looks.py.
"""
import json
import struct
import sys
from collections import Counter

import numpy as np

# Articolazioni (metri, glTF: Y su, Z avanti) misurate sulla mesh; la destra è lo specchio della sinistra
CENTER = {"Hips": (0, 1.36, 0.145), "Spine": (0, 1.56, 0.115), "Spine1": (0, 1.76, 0.095), "Spine2": (0, 1.95, 0.085),
          "Neck": (0, 2.17, 0.115), "Head": (0, 2.32, 0.165), "HeadTop_End": (0, 2.70, 0.225)}
LEFT = {"Shoulder": (0.10, 2.10, 0.075), "Arm": (0.46, 2.05, 0.065), "ForeArm": (0.70, 1.63, 0.065),
        "Hand": (0.845, 1.325, 0.195)}
PARENT = {"Spine": "Hips", "Spine1": "Spine", "Spine2": "Spine1", "Neck": "Spine2", "Head": "Neck", "HeadTop_End": "Head"}
LIMB = {"Shoulder": "Spine2", "Arm": "Shoulder", "ForeArm": "Arm", "Hand": "ForeArm", "UpLeg": "Hips", "Leg": "UpLeg",
        "Foot": "Leg", "ToeBase": "Foot", "Toe_End": "ToeBase"}
FINGERS = ["Thumb", "Index", "Middle", "Ring", "Pinky"]
COMPONENTS = {5121: np.uint8, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
COUNTS = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}
P = "mixamorig:"


def load(path):
    data = open(path, "rb").read()
    size = struct.unpack("<I", data[12:16])[0]
    return json.loads(data[20:20 + size]), data[20 + size + 8:]


def read(gltf, binary, index):
    acc = gltf["accessors"][index]
    view = gltf["bufferViews"][acc["bufferView"]]
    kind, n = COMPONENTS[acc["componentType"]], COUNTS[acc["type"]]
    return np.frombuffer(binary, kind, acc["count"] * n, view.get("byteOffset", 0) + acc.get("byteOffset", 0)).reshape(-1, n)


def step(a, b, x):
    """Passaggio morbido da 0 (in a) a 1 (in b); a > b per scendere."""
    t = np.clip((np.asarray(x, float) - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def world_joints(gltf):
    out, up = {}, {c: i for i, n in enumerate(gltf["nodes"]) for c in n.get("children", [])}

    def local(n):
        x, y, z, w = n.get("rotation", [0, 0, 0, 1])
        m = np.eye(4)
        m[:3, :3] = [[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
                     [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                     [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]]
        m[:3, 3] = n.get("translation", [0, 0, 0])
        return m

    def walk(i, m):
        m = m @ local(gltf["nodes"][i])
        out[gltf["nodes"][i].get("name", "").replace(P, "")] = m[:3, 3]
        for c in gltf["nodes"][i].get("children", []):
            walk(c, m)
    for i in range(len(gltf["nodes"])):
        if i not in up:
            walk(i, np.eye(4))
    return out


src, dst = sys.argv[1:3]
gltf, binary = load(src)
prim = gltf["meshes"][0]["primitives"][0]
pos = read(gltf, binary, prim["attributes"]["POSITION"]).astype(float)
nrm = read(gltf, binary, prim["attributes"]["NORMAL"]).astype(float)
uv = read(gltf, binary, prim["attributes"]["TEXCOORD_0"]).astype(float)
tri = read(gltf, binary, prim["indices"]).reshape(-1, 3).astype(int)
old_joint = read(gltf, binary, prim["attributes"]["JOINTS_0"]).astype(int)
old_weight = read(gltf, binary, prim["attributes"]["WEIGHTS_0"]).astype(float)
skin = gltf["skins"][0]
old_name = [gltf["nodes"][j]["name"].replace(P, "") for j in skin["joints"]]

# --- scheletro: ossa di Mixamo, riposo senza rotazioni (gli assi li riscrive Godot col profilo umanoide)
auto = world_joints(gltf)
joints = {k: np.array(v, float) for k, v in CENTER.items()}
parent = dict(PARENT)
for part, up in LIMB.items():
    for side, sx in (("Left", 1), ("Right", -1)):
        if part in LEFT:
            p = np.array(LEFT[part])
        else:   # gambe del rig automatico, media dei due lati
            p = (auto["Left" + part] + auto["Right" + part] * [-1, 1, 1]) / 2
        joints[side + part] = p * [sx, 1, 1]
        parent[side + part] = side + up if up not in CENTER else up
for finger in FINGERS:
    for i in range(1, 5):
        for side, sx in (("Left", 1), ("Right", -1)):
            name = f"Hand{finger}{i}"
            joints[side + name] = (auto["Left" + name] + auto["Right" + name] * [-1, 1, 1]) / 2 * [sx, 1, 1]
            parent[side + name] = side + (f"Hand{finger}{i - 1}" if i > 1 else "Hand")
names = list(joints)
index = {n: i for i, n in enumerate(names)}

# --- vertici saldati per posizione, pezzi staccati, colore di ogni faccia
key, weld = np.unique(np.round(pos, 4), axis=0, return_inverse=True)
weld = weld.ravel()
faces = weld[tri]
root = np.arange(len(key))


def find(a):
    while root[a] != a:
        root[a] = root[root[a]]
        a = root[a]
    return a


for a, b, c in faces:
    ra, rb, rc = find(a), find(b), find(c)
    root[rb] = ra
    root[find(c)] = ra
piece = np.array([find(i) for i in range(len(key))])
size = Counter(piece[faces[:, 0]].tolist())
order = [k for k, _ in size.most_common()]
body, legs = order[0], order[1]   # corpo con mantello e armatura; gambe e stivali
small = order[2:]                 # cristalli, ghiaccioli, borchie

import io  # noqa: E402

from PIL import Image  # noqa: E402

tex = gltf["materials"][0]["pbrMetallicRoughness"]["baseColorTexture"]["index"]
view = gltf["bufferViews"][gltf["images"][gltf["textures"][tex]["source"]]["bufferView"]]
img = np.asarray(Image.open(io.BytesIO(binary[view.get("byteOffset", 0):][:view["byteLength"]])).convert("RGB")).astype(float)
mid = uv[tri].mean(1) % 1.0
color = img[(mid[:, 1] * img.shape[0]).astype(int), (mid[:, 0] * img.shape[1]).astype(int)]
blue = (color[:, 2] - color[:, 0] > 14) & (color.mean(1) > 55)   # pelle gelata e barba; pelliccia e ferro no
center = key[faces].mean(1)

edges = {}
for f, t in enumerate(faces):
    for a, b in ((0, 1), (1, 2), (2, 0)):
        edges.setdefault((min(t[a], t[b]), max(t[a], t[b])), []).append(f)
near = [[] for _ in faces]
for fs in edges.values():
    for f in fs:
        near[f] += [g for g in fs if g != f]


def flood(seed, allowed):
    done, stack = set(seed), list(seed)
    while stack:
        for g in near[stack.pop()]:
            if g not in done and allowed[g]:
                done.add(g)
                stack.append(g)
    return np.array(sorted(done), int)


on_body = piece[faces[:, 0]] == body
ax = np.abs(center[:, 0])
head_f = flood(np.flatnonzero(on_body & blue & (center[:, 1] > 2.40) & (ax < 0.2)),
               on_body & (blue | (center[:, 1] > 2.36)) & (ax < 0.27) & (center[:, 2] > -0.02))
arm_f = flood(np.flatnonzero(on_body & blue & (ax > 0.62) & (center[:, 1] < 1.85)),
              on_body & (blue | (center[:, 1] < 1.30)) & (ax > 0.40) & (center[:, 1] < 2.12))
is_head, is_arm = np.zeros(len(key), bool), np.zeros(len(key), bool)
is_head[faces[head_f].ravel()] = True
is_arm[faces[arm_f].ravel()] = True

# --- pesi
W = np.zeros((len(key), len(names)))
auto_w = np.zeros((len(key), len(names)))   # pesi del rig automatico sulle ossa buone, per posizione
FIX = {"Bone_030": "RightShoulder", "Bone_029": "RightArm", "Bone_028": "RightForeArm", "Bone_027": "RightHand",
       "Bone_026": "RightHand", "Bone_022": "LeftHand", "Bone_021": "LeftHand", "headfront": "Head"}
target = np.array([index[FIX.get(n, n)] for n in old_name])
for k in range(old_joint.shape[1]):
    np.add.at(auto_w, (weld, target[old_joint[:, k]]), old_weight[:, k])
auto_w /= np.maximum(auto_w.sum(1, keepdims=True), 1e-9)
flip = np.array([index[n.replace("Left", "#").replace("Right", "Left").replace("#", "Right")] for n in names])
mirror = np.array([np.argmin(((key - p * [-1, 1, 1]) ** 2).sum(1)) for p in key])
auto_w = (auto_w + auto_w[mirror][:, flip]) / 2   # uguale a destra e a sinistra

x, y, z = key.T
side = np.where(x >= 0, 0, 1)


def both(name):
    return np.where(side == 0, index["Left" + name], index["Right" + name])


def put(rows, bones, values):
    np.add.at(W, (rows, np.broadcast_to(bones, rows.shape) if np.ndim(bones) == 0 else bones[rows]),
              np.broadcast_to(values, (len(key),))[rows] if np.ndim(values) else np.full(len(rows), values))


def spine(rows, share):
    """Bacino e colonna secondo l'altezza."""
    levels = [("Hips", 1.40), ("Spine", 1.60), ("Spine1", 1.80), ("Spine2", 1.99)]
    left = np.ones(len(key))
    for (name, a), (_, b) in zip(levels, levels[1:]):
        go = step(a, b, y)
        put(rows, index[name], share * left * (1 - go))
        left = left * go
    put(rows, index["Spine2"], share * left)


# corpo: armatura, gonna, mantello e collo di pelo
rest = np.flatnonzero(np.isin(piece, [body]) & ~is_head & ~is_arm)
arm = 0.60 * step(0.28, 0.64, np.abs(x)) * step(-0.30, 0.02, z) * step(1.55, 1.85, y)
clav = 0.35 * step(0.10, 0.42, np.abs(x)) * step(1.70, 2.00, y) * step(-0.45, -0.05, z)
neck = 0.30 * step(0.32, 0.12, np.abs(x)) * step(2.16, 2.34, y)
skirt = 0.72 * step(1.30, 0.92, y) * step(-0.30, -0.16, z)   # la gonna segue le cosce, il mantello dietro no
to_left = step(-0.12, 0.12, x)


def cloth(rows):
    put(rows, both("Arm"), arm)
    put(rows, both("Shoulder"), clav)
    put(rows, index["Neck"], neck)
    put(rows, index["LeftUpLeg"], skirt * to_left)
    put(rows, index["RightUpLeg"], skirt * (1 - to_left))
    spine(rows, 1 - arm - clav - neck - skirt)


cloth(rest)

# testa e barba: la punta della barba resta mezza sul petto
rows = np.flatnonzero(is_head)
on_head = 0.5 + 0.5 * step(1.78, 2.22, y)
put(rows, index["Head"], on_head)
put(rows, index["Spine2"], 1 - on_head)

# braccia nude: gomito e polso piegati su un piano, dita del rig automatico
rows = np.flatnonzero(is_arm)
m = key * np.where(x[:, None] >= 0, 1, -1) ** np.array([1, 0, 0])   # tutto a sinistra
S_, E_, H_ = (np.array(LEFT[n]) for n in ("Arm", "ForeArm", "Hand"))
upper, lower = (E_ - S_) / np.linalg.norm(E_ - S_), (H_ - E_) / np.linalg.norm(H_ - E_)
bend = (upper + lower) / np.linalg.norm(upper + lower)
at_shoulder = step(-0.14, 0.10, (m - S_) @ upper)
past_elbow = step(-0.10, 0.10, (m - E_) @ bend)
past_wrist = step(-0.06, 0.05, (m - H_) @ lower)
put(rows, both("Shoulder"), (1 - at_shoulder))
put(rows, both("Arm"), at_shoulder * (1 - past_elbow))
put(rows, both("ForeArm"), at_shoulder * past_elbow * (1 - past_wrist))
hand = np.array([("Hand" in n) for n in names])
grip = auto_w * hand
total = grip.sum(1, keepdims=True)
grip = np.where(total > 0.05, grip / np.maximum(total, 1e-9), 0)
bare = np.flatnonzero(is_arm & (total.ravel() <= 0.05))
grip[bare, both("Hand")[bare]] = 1
W[rows] += grip[rows] * (at_shoulder * past_elbow * past_wrist)[rows, None]

# gambe e stivali: pesi del rig automatico, solo ossa delle gambe
rows = np.flatnonzero(piece == legs)
leg = np.array([n == "Hips" or any(p in n for p in ("UpLeg", "Leg", "Foot", "ToeBase")) for n in names])
w = auto_w[rows] * leg
W[rows] = w / np.maximum(w.sum(1, keepdims=True), 1e-9)

# vertici sul confine tra due zone: metà e metà
W /= np.maximum(W.sum(1, keepdims=True), 1e-9)

# pezzi piccoli: un peso solo per tutto il pezzo, preso nel suo centro
ice_pieces = []
for p in small:
    rows = np.flatnonzero(piece == p)
    c = key[rows].mean(0)
    W[rows] = 0
    fore = (np.array([abs(c[0]), c[1], c[2]]) - E_) @ lower
    if abs(c[0]) > 0.6 and c[1] < 1.95:           # avambraccio
        put(rows, index[("Left" if c[0] > 0 else "Right") + "ForeArm"], 1.0)
        ice_pieces.append(p)
    else:
        save = W.copy()
        cloth(rows)
        mean = W[rows].mean(0)
        W = save
        W[rows] = mean / mean.sum()
        if c[1] > 1.95 and abs(c[0]) > 0.3:       # spalle
            ice_pieces.append(p)

# --- al massimo 4 ossa per vertice
top = np.argsort(-W, axis=1)[:, :4]
val = np.take_along_axis(W, top, 1)
val[val < 0.01] = 0
val /= val.sum(1, keepdims=True)
top[val == 0] = 0
J, V = top[weld].astype(np.uint8), val[weld].astype(np.float32)

# --- file nuovo: due mesh con la stessa pelle
out = {"asset": {"version": "2.0", "generator": "tools/rig_lord.py"}, "scene": 0, "scenes": [{"nodes": [0]}],
       "nodes": [{"name": "Armature", "children": []}], "meshes": [], "skins": [], "accessors": [], "bufferViews": [],
       "materials": gltf["materials"], "textures": gltf["textures"], "samplers": gltf.get("samplers", [{}]), "images": [],
       "buffers": [{"byteLength": 0}]}
out["materials"][0]["name"] = "lord"
blob = bytearray()


def view_of(raw, target=None):
    while len(blob) % 4:
        blob.append(0)
    v = {"buffer": 0, "byteOffset": len(blob), "byteLength": len(raw)}
    if target:
        v["target"] = target
    out["bufferViews"].append(v)
    blob.extend(raw)
    return len(out["bufferViews"]) - 1


def accessor(a, kind, component, target=None, box=False):
    entry = {"bufferView": view_of(a.tobytes(), target), "componentType": component, "count": len(a), "type": kind}
    if box:
        entry["min"], entry["max"] = a.min(0).tolist(), a.max(0).tolist()
    out["accessors"].append(entry)
    return len(out["accessors"]) - 1


for im in gltf["images"]:
    v = gltf["bufferViews"][im["bufferView"]]
    out["images"].append({"mimeType": im["mimeType"],
                          "bufferView": view_of(binary[v.get("byteOffset", 0):][:v["byteLength"]])})
offset = len(out["nodes"])
for n in names:
    at = joints[n] - (joints[parent[n]] if n in parent else 0)
    out["nodes"].append({"name": P + n, "translation": [round(float(v), 6) for v in at]})
for n in names:
    up = 0 if n not in parent else offset + index[parent[n]]
    out["nodes"][up].setdefault("children", []).append(offset + index[n])
ibm = np.tile(np.eye(4, dtype=np.float32), (len(names), 1, 1))
for n in names:
    ibm[index[n], 3, :3] = -joints[n]   # per colonne, come vuole il glTF
out["skins"].append({"joints": [offset + i for i in range(len(names))], "skeleton": offset,
                     "inverseBindMatrices": accessor(ibm.reshape(-1, 16), "MAT4", 5126)})
is_ice = np.isin(piece[faces[:, 0]], ice_pieces)
for name, pick in (("Body", ~is_ice), ("Ice", is_ice)):
    used, local = np.unique(tri[pick].ravel(), return_inverse=True)
    out["meshes"].append({"name": name, "primitives": [{"material": 0, "indices": accessor(
        local.astype(np.uint16), "SCALAR", 5123, 34963), "attributes": {
            "POSITION": accessor(pos[used].astype(np.float32), "VEC3", 5126, 34962, True),
            "NORMAL": accessor(nrm[used].astype(np.float32), "VEC3", 5126, 34962),
            "TEXCOORD_0": accessor(uv[used].astype(np.float32), "VEC2", 5126, 34962),
            "JOINTS_0": accessor(J[used], "VEC4", 5121, 34962), "WEIGHTS_0": accessor(V[used], "VEC4", 5126, 34962)}}]})
    out["nodes"].append({"name": name, "mesh": len(out["meshes"]) - 1, "skin": 0})
    out["nodes"][0]["children"].append(len(out["nodes"]) - 1)
while len(blob) % 4:
    blob.append(0)
out["buffers"][0]["byteLength"] = len(blob)
js = json.dumps(out, separators=(",", ":")).encode()
js += b" " * (-len(js) % 4)
with open(dst, "wb") as f:
    f.write(struct.pack("<4sII", b"glTF", 2, 12 + 8 + len(js) + 8 + len(blob)))
    f.write(struct.pack("<I4s", len(js), b"JSON") + js + struct.pack("<I4s", len(blob), b"BIN\x00") + blob)
print(f"STATS tris={len(tri)} corpo={int((~is_ice).sum())} ghiaccio={int(is_ice.sum())} ({len(ice_pieces)} cristalli) "
      f"ossa={len(names)} testa={len(head_f)} facce, braccia={len(arm_f)} facce")
