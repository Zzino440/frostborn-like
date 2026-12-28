"""I giacchi fatti sul corpo v09 rimessi sul corpo v10 (2026-12-22): spalle più basse e tonde, collo della stoffa attorno al
collo, orlo intero. Stesse mesh, UV, texture, materiali e ossa: nei .glb cambiano solo posizioni, normali, pesi e pose di bind.

    blender.exe --background --factory-startup --python tools/blender/refit_coats.py -- [cartella]

I giacchi v01 (warden, runekeeper, hunter) non sono più nel progetto dal 2026-12-28: per rilanciarlo si riprendono dalla storia di git
(assets/items/wear/warden/wear_coat_warden_male_model_v01.glb).

Legge le v01 di warden, runekeeper e hunter e scrive accanto le v02 (con [cartella]: lì, per provare). La forma si calcola una
volta sul giaco warden intero e gli altri la prendono per posizione; pezzi rigidi e pelliccia si spostano con la stoffa che hanno sotto.

Come: il giaco si porta sulle ossa del v10, poi ogni punto torna sopra la pelle alla distanza che aveva, ma accorciata (`gap`): sulle
spalle era a 5 cm, da lì le «maniche a sbuffo» a braccia giù. I pesi di spalle, maniche e collo si riprendono dalla pelle: il corpo
è scolpito a braccia giù, e la stoffa appoggiata con gli stessi pesi ne ripete la linea. Gonna: i pesi passano da una coscia
all'altra con continuità, prima cambiavano di colpo in mezzo e l'orlo si apriva a gradino.
"""
import json, os, struct, sys

import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree

P = os.environ.get("FROSTBORN_ROOT", r"Z:\Zzino\Projects\My Projects\frostborn-like")
BODY = "assets/characters/human/body/char_body_base_male_model_v10.glb"
WEAR = "assets/items/wear/"
WHOLE = "warden/wear_coat_warden_male_model_v01.glb"
COATS = {WHOLE: "warden/wear_coat_warden_male_model_v02.glb",
         "runekeeper/wear_coat_runekeeper_male_model_v01.glb": "runekeeper/wear_coat_runekeeper_male_model_v02.glb",
         "hunter/wear_coat_hunter_male_v01.glb": "hunter/wear_coat_hunter_male_v02.glb"}
GLOVES = ("warden/wear_bracers_warden_male_model_v02.glb",)
NEAR = 0.008            # distanza minima dalla pelle


class Glb:
    """Un .glb coi suoi numeri, riscrivibili sul posto (stesso numero di vertici)."""
    TYPES = {5121: np.uint8, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
    SIZE = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}

    def __init__(self, path):
        raw = open(os.path.join(P, path), "rb").read()
        n = struct.unpack("<I", raw[12:16])[0]
        self.json, self.bin = json.loads(raw[20:20 + n]), bytearray(raw[28 + n:])
        skin = self.json["skins"][0]
        self.joints = [self.json["nodes"][i]["name"] for i in skin["joints"]]
        self.binds = skin["inverseBindMatrices"]

    def _where(self, i):
        a = self.json["accessors"][i]
        v = self.json["bufferViews"][a["bufferView"]]
        return a, v.get("byteOffset", 0) + a.get("byteOffset", 0), self.SIZE[a["type"]], np.dtype(self.TYPES[a["componentType"]])

    def get(self, i):
        a, at, k, t = self._where(i)
        x = np.frombuffer(self.bin, t, a["count"] * k, at).reshape(-1, k)
        return x / np.iinfo(t).max if a.get("normalized") else x.astype(np.float64 if t == np.float32 else int)

    def put(self, i, x):
        a, at, k, t = self._where(i)
        if a.get("normalized"):
            x = np.round(x * np.iinfo(t).max)
        x = x.astype(t)
        assert x.size == a["count"] * k
        self.bin[at:at + x.nbytes] = x.tobytes()
        if "min" in a:
            a["min"], a["max"] = x.min(0).tolist(), x.max(0).tolist()

    def inverse_binds(self):
        return self.get(self.binds).reshape(-1, 4, 4).transpose(0, 2, 1)

    def prims(self):
        return [(n["name"], q) for n in self.json["nodes"] if "mesh" in n for q in self.json["meshes"][n["mesh"]]["primitives"]]

    def dense(self, q):
        """Pesi come matrice vertici × ossa."""
        j, w = self.get(q["attributes"]["JOINTS_0"]), self.get(q["attributes"]["WEIGHTS_0"])
        out = np.zeros((len(j), len(self.joints)))
        np.add.at(out, (np.arange(len(j))[:, None], j), w)
        return out / out.sum(1, keepdims=True)

    def save(self, path):
        text = json.dumps(self.json, separators=(",", ":"), ensure_ascii=False).encode()
        text += b" " * (-len(text) % 4)
        with open(path, "wb") as f:
            f.write(struct.pack("<III", 0x46546C67, 2, 28 + len(text) + len(self.bin)) + struct.pack("<II", len(text), 0x4E4F534A)
                    + text + struct.pack("<II", len(self.bin), 0x4E4942) + bytes(self.bin))


class Mesh:
    """Superfici unite e saldate per posizione: punti, facce, pesi, vicini."""

    def __init__(self, glb, keep=lambda name, q: True):
        self.prims = [(n, q) for n, q in glb.prims() if keep(n, q)]
        points = [glb.get(q["attributes"]["POSITION"]) for _, q in self.prims]
        sizes = np.cumsum([0] + [len(p) for p in points])
        points = np.concatenate(points)
        _, first, self.weld = np.unique(points.round(5), axis=0, return_index=True, return_inverse=True)
        self.weld = self.weld.ravel()
        self.raw = points
        self.points = points[first]
        self.weights = np.concatenate([glb.dense(q) for _, q in self.prims])[first]
        self.faces = self.weld[np.concatenate([glb.get(q["indices"]).reshape(-1, 3) + s for (_, q), s in zip(self.prims, sizes)])]
        self._edges()

    def _edges(self):
        edges = np.sort(np.concatenate([self.faces[:, [0, 1]], self.faces[:, [1, 2]], self.faces[:, [2, 0]]]), 1)
        edges, times = np.unique(edges, axis=0, return_counts=True)
        self.edges = edges[edges[:, 0] != edges[:, 1]]
        self.border = np.zeros(len(self.points), bool)
        self.border[edges[times == 1].ravel()] = True

    def sew(self, where, gap=0.008):
        """Cuce i bordi affacciati (la manica era solo appoggiata al busto): ogni vertice col suo gemello di fronte."""
        rim = np.nonzero(self.border & where)[0]
        near = {}
        for a, b in self.edges:
            near.setdefault(a, set()).add(b)
            near.setdefault(b, set()).add(a)
        def twin(i):
            far = np.linalg.norm(self.points[rim] - self.points[i], axis=1)
            for k in np.argsort(far)[1:]:
                if far[k] > gap:
                    return None
                if rim[k] not in near[i]:
                    return rim[k]
        pairs = [(i, twin(i)) for i in rim]
        into = np.arange(len(self.points))
        for i, j in pairs:
            if j is not None and i < j and twin(j) == i:
                into[j] = i
                self.points[i] = (self.points[i] + self.points[j]) / 2
        self.weld, self.faces = into[self.weld], into[self.faces]
        self.faces = self.faces[(self.faces[:, 0] != self.faces[:, 1]) & (self.faces[:, 1] != self.faces[:, 2]) & (self.faces[:, 0] != self.faces[:, 2])]
        self._edges()
        return (into != np.arange(len(into))).sum()

    def smooth(self, x, times, amount=0.5):
        a, b = self.edges.T
        count = np.bincount(self.edges.ravel(), minlength=len(x)).clip(1)
        amount = np.broadcast_to(amount, len(x)).reshape((-1,) + (1,) * (x.ndim - 1))
        for _ in range(times):
            total = np.zeros_like(x)
            np.add.at(total, a, x[b])
            np.add.at(total, b, x[a])
            x = x + (total / count.reshape((-1,) + (1,) * (x.ndim - 1)) - x) * amount
        return x


def normals(points, faces):
    out = np.zeros_like(points)
    side = np.cross(points[faces[:, 1]] - points[faces[:, 0]], points[faces[:, 2]] - points[faces[:, 0]])
    for i in range(3):
        np.add.at(out, faces[:, i], side)
    return out / np.linalg.norm(out, axis=1, keepdims=True).clip(1e-12)


def ramp(x, low, high):
    t = np.clip((x - low) / (high - low), 0, 1)
    return t * t * (3 - 2 * t)


class Skin:
    """La pelle: punto più vicino con normale morbida e pesi interpolati."""

    def __init__(self, mesh):
        self.mesh, self.tree = mesh, BVHTree.FromPolygons(mesh.points.tolist(), mesh.faces.tolist())
        self.normals = mesh.smooth(normals(mesh.points, mesh.faces), 3)
        self.normals /= np.linalg.norm(self.normals, axis=1, keepdims=True)

    def nearest(self, points):
        hits = [self.tree.find_nearest(Vector(p)) for p in points]
        at, face = np.array([h[0] for h in hits]), self.mesh.faces[[h[2] for h in hits]]
        a, b, c = (self.mesh.points[face[:, i]] for i in range(3))
        n = np.cross(b - a, c - a)
        area = (n * n).sum(1).clip(1e-18)
        u = (np.cross(c - b, at - b) * n).sum(1) / area
        v = (np.cross(a - c, at - c) * n).sum(1) / area
        bary = np.stack([u, v, 1 - u - v], 1).clip(0, 1)
        bary /= bary.sum(1, keepdims=True)
        normal = np.einsum("ni,nij->nj", bary, self.normals[face])
        normal /= np.linalg.norm(normal, axis=1, keepdims=True)
        return at, normal, np.einsum("ni,nij->nj", bary, self.mesh.weights[face])


def refit(coat, skin, gloves, L):
    """Posizioni e pesi nuovi del giaco intero, già sulle ossa del v10."""
    points = coat.points
    side, up = np.abs(points[:, 0]), points[:, 1]
    arm = ramp(side, 0.20, 0.26) * ramp(up, 1.30, 1.36)
    cuff = ramp(side, 0.50, 0.57) * arm            # in fondo alla manica entra il guanto: lì non si appoggia alla pelle
    high = np.maximum(ramp(up, 1.26, 1.42), arm)   # da mezzo petto in su la stoffa segue la pelle
    # quanto può stare lontana dalla pelle la stoffa: poco su spalle e collo, di più al petto e verso i polsi
    top = np.interp(up, [1.26, 1.36, 1.44, 1.50], [0.040, 0.028, 0.018, 0.012]) * (1 - arm) \
        + np.interp(side, [0.22, 0.32, 0.44, 0.52], [0.012, 0.015, 0.021, 0.032]) * arm
    # il collo è chiuso da una conca che sta dentro il corpo: resta dentro, 1,3 cm sotto la pelle
    at, normal, _ = skin.nearest(points)
    faced = (normals(points, coat.faces) * normal).sum(1)
    bowl = (up > 1.46) & (side < 0.14) & ((faced < 0) | (((points - at) * normal).sum(1) < -0.006))
    deep = bowl & (((points - at) * normal).sum(1) < -0.02)
    # maniche e cima delle spalle erano piene di pieghe ripiegate, che schiacciate resterebbero ritte: lì si distendono i punti
    fold = np.maximum(ramp(side, 0.185, 0.22), ramp(up, 1.44, 1.49) * ramp(side, 0.085, 0.11)) * high * (1 - ramp(side, 0.46, 0.54))
    cap = fold * (1 - ramp(side, 0.27, 0.36))      # dove si spiana anche il rilievo; più giù restano le pieghe della manica
    out = points.copy()
    for turn in range(5):
        at, normal, _ = skin.nearest(out)
        far = ((out - at) * normal).sum(1)
        wide = coat.smooth(far, 25)                # la distanza larga, senza le losanghe della trapunta
        room = (top - NEAR).clip(1e-3)
        goal = NEAR + room * (1 - np.exp(-(wide - NEAR).clip(0) / room))
        goal = goal + np.clip((far - wide) * (0.8 if turn == 0 else 1), -0.004, 0.007)
        goal = np.where(bowl, np.minimum(far, -0.013), goal)
        step = (at + normal * goal[:, None] - out) * (high * (1 - cuff) * ~deep)[:, None]
        if turn == 0:
            step = coat.smooth(step, 6)
        elif turn < 4:
            step = coat.smooth(step, 2)
        out = out + step
        # di lato si spianano gli spostamenti, non i punti: le facce restano della loro misura e la texture non si stira
        normal = normals(out, coat.faces)
        slide = coat.smooth(out - points, 12) - (out - points)
        flat = coat.smooth(out, 5, 0.5 * fold) - out
        slide = slide * (1 - fold[:, None]) + flat * fold[:, None]
        slide *= 1 - cuff[:, None]
        out = out + slide - normal * (slide * normal).sum(1, keepdims=True) * (1 - cap[:, None])
    # l'orlo del collo, dove la stoffa gira dentro: senza denti
    rim = coat.smooth(bowl.astype(float), 2)
    out = coat.smooth(out, 5, 0.5 * ((rim > 0.05) & (rim < 0.95) & ~deep))
    # polsino: la forma di prima, un po' più stretta attorno all'osso
    middle = np.stack([np.interp(side, [0.468, 0.735], at) for at in ([1.478, 1.461], [-0.013, -0.008])], 1)   # gomito → polso
    out[:, 1:] += (points[:, 1:] - middle) * -0.10 * cuff[:, None]
    # il bordo della manica sta fuori dal braccio e dal guanto
    at, away, _ = skin.nearest(out)
    need = (NEAR - ((out - at) * away).sum(1)).clip(0) * high * ~bowl
    need = np.maximum(need, coat.smooth(need, 3))
    out += away * need[:, None] * np.stack([side < 0.5, side > 0, side > 0], 1)
    push = np.zeros(len(out))
    for i in np.nonzero(side > 0.53)[0]:
        hit = gloves.ray_cast(Vector(out[i]), Vector(normal[i]), 0.03)
        if hit[0] is not None:
            push[i] = hit[3] + 0.003
    out += normal * np.maximum(push, coat.smooth(push, 3))[:, None] * [[0, 1, 1]]
    # pesi: dalla pelle dove la stoffa la segue; gonna continua da una coscia all'altra
    _, _, near = skin.nearest(out)
    near = coat.smooth(near, 4)
    weights = coat.weights * (1 - high[:, None]) + near * high[:, None]
    left, right = [[L.index(b + s) for b in ("B-thigh", "B-shin")] for s in (".L", ".R")]
    skirt = 1 - ramp(up, 0.92, 1.02)
    soft = coat.smooth(coat.weights, 10)
    soft /= soft.sum(1, keepdims=True)
    share = ramp(points[:, 0], -0.10, 0.10)
    mixed = soft.copy()
    both = soft[:, left] + soft[:, right]
    mixed[:, left], mixed[:, right] = both * share[:, None], both * (1 - share[:, None])
    weights = weights * (1 - skirt[:, None]) + mixed * skirt[:, None]
    return out, weights


def seat(points, faces, under):
    """Il collo di pelliccia (il pezzo più in alto) scende finché si posa: a braccia giù galleggiava sopra le spalle. Un giro attorno al
    collo, a spicchi: quanto manca al punto più vicino di ogni spicchio, spianato."""
    _, weld = np.unique(points.round(5), axis=0, return_inverse=True)
    weld = weld.ravel()
    group = np.arange(weld.max() + 1)
    while True:
        low = group.copy()
        for i in range(3):
            np.minimum.at(low, weld[faces[:, i]], group[weld[faces]].min(1))
        if (low == group).all():
            break
        group = low
    group = group[weld]
    top = group == group[np.argmax(points[:, 1])]
    rest = [(points, faces[~top[faces[:, 0]]])] if not top.all() else []
    trees = [BVHTree.FromPolygons(v.tolist(), f.tolist()) for v, f in under + rest]
    around = np.arctan2(points[:, 0], points[:, 2])
    slices = [top & (np.abs((around - (k / 48 * 2 - 1) * np.pi + np.pi) % (2 * np.pi) - np.pi) < 0.12) for k in range(48)]
    drop = np.zeros(48)
    for _ in range(6):
        for k, part in enumerate(slices):
            far = [min(t.find_nearest(Vector(p))[3] for t in trees) for p in points[part] - [0, drop[k], 0]]
            drop[k] = min(drop[k] + (np.percentile(far, 5) if far else 0), 0.035)
    for _ in range(12):
        drop = (np.roll(drop, 1) + drop + np.roll(drop, -1)) / 3
    print("REFIT pelliccia giù di %.0f–%.0f mm" % (drop.min() * 1000, drop.max() * 1000))
    fall = np.interp(around, (np.arange(48) / 48 * 2 - 1) * np.pi, drop, period=2 * np.pi) + 0.006
    points = points.copy()
    points[top, 1] -= fall[top]
    return points, top


def onto(glb, body, points, weights):
    """I punti portati dalle ossa del v09 a quelle del v10 (cambiano solo le giunture, non i versi)."""
    move = np.linalg.inv(body.inverse_binds()) @ glb.inverse_binds()
    return np.einsum("nk,kij,nj->ni", weights, move, np.c_[points, np.ones(len(points))])[:, :3]


def main():
    out_dir = sys.argv[sys.argv.index("--") + 1] if sys.argv[-1] != "--" else None
    body = Glb(BODY)
    skin = Skin(Mesh(body, lambda name, q: q.get("material") != 1))       # senza gli occhi
    whole = Glb(WEAR + WHOLE)
    coat = Mesh(whole)
    print("REFIT %d vertici cuciti sul giro delle maniche" % coat.sew((np.abs(np.abs(coat.points[:, 0]) - 0.21) < 0.03) & (coat.points[:, 1] > 1.36)))
    coat.points = onto(whole, body, coat.points, coat.weights)
    gloves = []
    for path in GLOVES:
        glb = Glb(WEAR + path)
        mesh = Mesh(glb)
        gloves.append((onto(glb, body, mesh.points, mesh.weights), mesh.faces))
    gloves = BVHTree.FromPolygons(np.concatenate([g[0] for g in gloves]).tolist(), gloves[0][1].tolist())
    new, weights = refit(coat, skin, gloves, whole.joints)
    normal = normals(new, coat.faces)
    find = KDTree(len(coat.raw))
    for p, i in zip(coat.raw, coat.weld):
        find.insert(Vector(p), int(i))
    find.balance()
    calm = coat.smooth(new - coat.points, 25)                             # lo spostamento largo, per pezzi rigidi e pelliccia
    for source, target in COATS.items():
        glb = Glb(WEAR + source)
        under = [(new, coat.faces)]                                       # su cosa si posa la pelliccia
        lost = 0
        for name, q in glb.prims():
            at = q["attributes"]
            points, own = glb.get(at["POSITION"]), glb.dense(q)
            if name == "wear_part_sleeve_end" or q.get("material", 0) == 0:
                near = [find.find(Vector(p)) for p in points]
                lost += sum(d > 1e-4 for _, _, d in near)
                index = np.array([i for _, i, _ in near])
                # le cuciture UV e i tagli hanno lo stesso punto: stessa posizione, normale e pesi
                points, turn, own = new[index] + (points - np.array([n[0] for n in near])), normal[index], weights[index]
                glb.put(at["NORMAL"], turn)
            else:
                here = onto(glb, body, points, own)
                move, soft = np.zeros_like(here), np.zeros_like(own)
                for i, p in enumerate(points):
                    some = find.find_n(Vector(p), 24)
                    w = np.array([1 / (d + 0.02) ** 2 for _, _, d in some])
                    move[i] = (calm[[k for _, k, _ in some]] * w[:, None]).sum(0) / w.sum()
                    soft[i] = (weights[[k for _, k, _ in some]] * w[:, None]).sum(0) / w.sum()
                points = here + move
                points, fur = seat(points, glb.get(q["indices"]).reshape(-1, 3), under)
                # la pelliccia segue il collo quanto la stoffa sotto, e non entra nella pelle
                own = own * (1 - 0.5 * fur[:, None]) + soft * 0.5 * fur[:, None]
                skin_at, away, _ = skin.nearest(points)
                points += away * ((NEAR - ((points - skin_at) * away).sum(1)).clip(0) * fur)[:, None]
            order = np.argsort(-own, 1)[:, :4]
            four = np.take_along_axis(own, order, 1)
            glb.put(at["JOINTS_0"], order)
            glb.put(at["WEIGHTS_0"], four / four.sum(1, keepdims=True))
            glb.put(at["POSITION"], points)
        glb.put(glb.binds, body.get(body.binds))
        path = os.path.join(out_dir, os.path.basename(target)) if out_dir else os.path.join(P, WEAR, target)
        glb.save(path)
        print("REFIT %s: %d vertici senza abbinamento" % (os.path.basename(path), lost))


main()
