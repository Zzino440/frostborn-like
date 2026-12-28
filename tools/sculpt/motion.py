"""Animazioni da script per le figure di tools/sculpt: pose a chiavi di bacino, busto, testa, piedi e oggetti in mano; le mani e i
piedi ci arrivano con la cinematica inversa. Le clip entrano nel .glb senza passare da Blender: Godot le adatta all'import.
Assi di Blender, metri: +X la sua sinistra, −Y davanti, +Z su. Angoli in gradi (gira a sinistra, piega in avanti, pende a sinistra)."""
import json
import struct

import numpy as np

from bones import MIDDLE, PARENT

FPS = 30.0


def rot(axis, deg):
    a = np.asarray(axis, float)
    x, y, z = a / np.linalg.norm(a)
    c, s = np.cos(np.radians(deg)), np.sin(np.radians(deg))
    C = 1 - c
    return np.array([[c + x * x * C, x * y * C - z * s, x * z * C + y * s], [y * x * C + z * s, c + y * y * C, y * z * C - x * s], [z * x * C - y * s, z * y * C + x * s, c + z * z * C]])


def ypr(a):
    return rot((0, 0, 1), a[0]) @ rot((1, 0, 0), a[1]) @ rot((0, 1, 0), a[2])


def unit(v):
    return v / max(np.linalg.norm(v), 1e-9)


def frame(way, side):
    """Assi: `way`, `side` reso perpendicolare, e il terzo."""
    x = unit(way)
    y = unit(side - x * (side @ x))
    return np.stack([x, y, np.cross(x, y)], 1)


def quat(m):
    w = np.sqrt(max(0, 1 + m[0, 0] + m[1, 1] + m[2, 2])) / 2
    x = np.sqrt(max(0, 1 + m[0, 0] - m[1, 1] - m[2, 2])) / 2
    y = np.sqrt(max(0, 1 - m[0, 0] + m[1, 1] - m[2, 2])) / 2
    z = np.sqrt(max(0, 1 - m[0, 0] - m[1, 1] + m[2, 2])) / 2
    q = np.array([np.copysign(x, m[2, 1] - m[1, 2]), np.copysign(y, m[0, 2] - m[2, 0]), np.copysign(z, m[1, 0] - m[0, 1]), w])
    return q / np.linalg.norm(q)


def mat(q):
    x, y, z, w = q
    return np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)], [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)], [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])


def slerp(a, b, t):
    p, q = quat(a), quat(b)
    d = p @ q
    if d < 0:
        q, d = -q, -d
    if d > .9995:
        r = p + (q - p) * t
    else:
        o = np.arccos(d)
        r = (np.sin((1 - t) * o) * p + np.sin(t * o) * q) / np.sin(o)
    return mat(r / np.linalg.norm(r))


def curve(keys, t):
    """Curva morbida che non supera mai le sue chiavi: dove due sono uguali sta ferma."""
    ts = [k[0] for k in keys]
    vs = [np.atleast_1d(np.asarray(k[1], float)) for k in keys]
    if t <= ts[0]:
        return vs[0]
    if t >= ts[-1]:
        return vs[-1]
    i = int(np.searchsorted(ts, t, "right")) - 1

    def slope(j):
        if j == 0 or j == len(ts) - 1:
            return np.zeros_like(vs[j])
        a, b = ts[j] - ts[j - 1], ts[j + 1] - ts[j]
        d0, d1 = (vs[j] - vs[j - 1]) / a, (vs[j + 1] - vs[j]) / b
        w0, w1 = 2 * b + a, b + 2 * a
        with np.errstate(divide="ignore", invalid="ignore"):
            m = (w0 + w1) / (w0 / d0 + w1 / d1)
        return np.where(d0 * d1 > 0, np.nan_to_num(m), 0)
    h = ts[i + 1] - ts[i]
    x = (t - ts[i]) / h
    return vs[i] * (2 * x ** 3 - 3 * x * x + 1) + slope(i) * h * (x ** 3 - 2 * x * x + x) + vs[i + 1] * (3 * x * x - 2 * x ** 3) + slope(i + 1) * h * (x ** 3 - x * x)


class Body:
    """Lo scheletro della figura: dalle maniglie (`pose`) alle ossa."""
    CHAIN = ("B-shoulder", "B-upperArm", "B-forearm", "B-hand")

    def __init__(self, g):
        """`g` = il file della figura (JOINTS, FINGERS, FIST, PROPS, HANGING)."""
        joints, parents, fingers, fist, props, hanging = g.JOINTS, PARENT, g.FINGERS, g.FIST, g.PROPS, g.HANGING
        self.rest = {}
        self.up = {}
        for name, at in joints.items():
            if name in MIDDLE:
                self.rest[name] = np.array(at, float)
                self.up[name] = parents.get(name)
            else:
                for side, s in ((".L", 1), (".R", -1)):
                    self.rest[name + side] = np.array(at, float) * [s, 1, 1]
                    up = parents[name]
                    self.up[name + side] = up if up in joints and up in ("B-chest", "B-hips") else up + side
        for name, (at, _, up) in props.items():
            self.rest[name] = np.array(at, float)
            self.up[name] = up
        self.fingers = fingers
        self.props = tuple(props)
        self.rod = getattr(g, "ROD", "Bar")                                       # quello che si impugna: la sbarra, la verga
        self.hanging = {k: (np.array(a, float), np.array(b, float), up, kind[0] if kind else "cloth" if k.startswith("Cloth") else "beard") for k, (a, b, up, *kind) in hanging.items()}
        for k, (a, _, up, _) in self.hanging.items():
            self.rest[k], self.up[k] = a, up
        self.handle = np.array(getattr(g, "DOOR_GRIP", (0, 0, 0)), float)       # la maniglia della porta, dal suo centro
        self.fist = {".L": np.array(fist, float), ".R": np.array(fist, float) * [-1, 1, 1]}      # dal polso al centro del pugno
        self.miss = {}
        self.low = 9.0

    def pose(self, c):
        """`c` maniglie, scarti dalla posa a T e angoli nel mondo:
        p pr bacino (dove, girato) · c petto sul bacino · h testa · jaw bocca · kn ginocchia in fuori · fl fr piedi (x y z, gira, alza il
        tallone) · lf rf mani (dove sta il polso) · lp rp (dita, dorso) · lc rc pugno 0–1 · le re da che parte guarda il gomito, sul petto ·
        bl scapole che spingono in fuori dalla schiena (sinistra, destra) · lie 0–1 sdraiato: ginocchia e punte dei piedi seguono il corpo,
        non il mondo. Chi ha una sbarra e una porta: vedi gatekeeper_clips.py."""
        Q, P, R = {}, {}, self.rest
        Q["B-root"], P["B-root"] = np.eye(3), R["B-root"]
        hips = ypr(c["pr"])
        Q["B-hips"], P["B-hips"] = hips, R["B-hips"] + c["p"]
        chest = ypr(c["pr"] + c["c"])
        look = ypr(c["h"])

        def put(name, q):
            up = self.up[name]
            Q[name], P[name] = q, P[up] + Q[up] @ (R[name] - R[up])
        put("B-spine", slerp(hips, chest, .45))
        put("B-chest", chest)
        put("B-neck", slerp(chest, look, .45))
        put("B-head", look)
        put("B-jaw", look @ rot((1, 0, 0), float(c["jaw"][0])))
        # gambe
        lie = float(c["lie"][0]) if "lie" in c else 0.0
        for side, s, foot in ((".L", 1, c["fl"]), (".R", -1, c["fr"])):
            thigh, shin, ankle, toe = ("B-thigh" + side, "B-shin" + side, "B-foot" + side, "B-toe" + side)
            put(thigh, hips)
            turn, tip = rot((0, 0, 1), foot[3]), rot((1, 0, 0), foot[4])
            ground = R[ankle] * [1, 1, 0]
            pivot = R[toe] * [1, 1, 0] if foot[4] > 0 else ground + [0, .09, 0]                  # alza il tallone sulla punta, o la punta sul tallone
            at = ground + foot[:3] + turn @ (pivot - ground) + turn @ tip @ (R[ankle] - pivot)
            knee = np.array([.18 * s + float(c["kn"][0]) * s, -1, .1])
            self._two(Q, P, thigh, shin, ankle, at, turn @ knee * (1 - lie) + hips @ knee * lie, np.array([0, -1, 0.0]))
            put(ankle, turn @ tip)
            put(toe, slerp(turn, turn @ tip, lie) if foot[4] > 0 else turn @ tip)
        # oggetti e mani
        door = ypr(c["dr"]) if "Door" in R else None
        for side, s in ((".R", -1), (".L", 1)):
            free = c["rf"] if s < 0 else c["lf"]
            points = c["rp"] if s < 0 else c["lp"]
            weights = (0, 0) if self.rod not in R else (0, c["rw"][0]) if s < 0 else c["lw"]
            pole = c["re"] if s < 0 else c["le"]
            arm = [n + side for n in self.CHAIN]
            put(arm[0], chest)
            reach = free
            for step in range(4):
                fore = unit(points[:3]) if step == 0 else unit(P[arm[3]] - P[arm[2]])
                palm = frame(unit(points[:3]), points[3:])                                       # dita, dorso
                hand = palm @ frame(np.array([s, 0, 0.0]), np.array([0, 0, 1.0])).T
                at = np.array(free, float)
                if weights[1] > 0:                                                               # sulla sbarra
                    slide = 0.0 if s < 0 else float(c["ls"][0])
                    thumb = unit(c["bd"]) * (1 if float(c["flip"][0]) < .5 or s < 0 else -1)
                    grip = frame(thumb, fore) @ frame(np.array([0, -1.0, 0]), np.array([s, 0, 0.0])).T
                    spot = np.array(c["b"]) + unit(c["bd"]) * slide - grip @ self.fist[side]
                    hand, at = slerp(hand, grip, weights[1]), at + (spot - at) * weights[1]
                if weights[0] > 0:                                                               # sulla maniglia della porta, verticale
                    grip = frame(door @ np.array([0, 0, 1.0]), door @ np.array([-1.0, .15, 0])) @ frame(np.array([0, -1.0, 0]), np.array([s, 0, 0.0])).T
                    spot = np.array(c["d"]) + door @ self.handle - grip @ self.fist[side]
                    hand, at = slerp(hand, grip, weights[0]), at + (spot - at) * weights[0]
                reach = at
                # la spalla segue il braccio
                base = P[arm[0]]
                straight = chest @ (R[arm[1]] - R[arm[0]])
                want = at - base
                lift = frame(straight, chest @ np.array([0, 0, 1.0]))
                toward = unit(unit(straight) + .32 * unit(want) + chest @ np.array([0, float(c["bl"][int(s < 0)]) if "bl" in c else 0, 0.0]))
                Q[arm[0]] = frame(toward, chest @ np.array([0, 0, 1.0])) @ lift.T @ chest
                put(arm[1], chest)
                self._two(Q, P, arm[1], arm[2], arm[3], at, chest @ np.asarray(pole, float) * [1, 1, 1], np.array([0, 1.0, 0]))
                put(arm[3], hand)
            self.miss[side] = max(self.miss.get(side, 0), float(np.linalg.norm(P[arm[3]] - reach)))
            # l'avambraccio prende metà del giro del polso
            way = unit(P[arm[3]] - P[arm[2]])
            twist = Q[arm[2]].T @ hand
            q = quat(twist)
            axis = np.array([s, 0, 0.0])
            roll = 2 * np.degrees(np.arctan2(q[:3] @ axis, q[3]))
            roll = (roll + 180) % 360 - 180
            Q[arm[2]] = rot(way, roll * .5) @ Q[arm[2]]
            curl = float((c["rc"] if s < 0 else c["lc"])[0])
            for name in self.fingers:
                q = hand
                for i, bend in enumerate(((21, 54, 50) if name == "thumb" else (78, 88, 48))):
                    # il pollice si chiude di traverso sulle altre dita: la prima falange lo porta sotto il palmo, le altre due lo piegano
                    axis = np.array((.47, .12 * s, .87 * s) if i else (.62, .71 * s, .32 * s)) if name == "thumb" else np.array([0, s, 0.0])
                    q = q @ rot(axis, bend * curl)
                    put(f"B-{name}0{i + 1}{side}", q)
        if self.rod in R:
            Q[self.rod] = frame(c["bd"], np.array([1, 0, 0.0])) @ frame(np.array([0, -1.0, 0]), np.array([1, 0, 0.0])).T @ rot((0, 1, 0), float(c["br"][0]))
            P[self.rod] = P["B-hand.R"] + Q["B-hand.R"] @ self.fist[".R"] if c["rw"][0] > .99 else np.array(c["b"], float)
        if door is None:
            self.low = min(self.low, *(P[n + side][2] for n in ("B-hand", "B-foot", "B-toe", "B-middleFinger03") for side in (".L", ".R")))
        else:
            Q["Door"] = door
            P["Door"] = P["B-hand.L"] + Q["B-hand.L"] @ self.fist[".L"] - door @ self.handle if c["lw"][0] > .99 else np.array(c["d"], float)
            self.low = min(self.low, P["Door"][2] - .643 * abs(door[2, 2]) - .386 * abs(door[2, 0]))
        return Q, P

    def _two(self, Q, P, a, b, c, at, pole, rest_pole):
        R = self.rest
        la, lb = np.linalg.norm(R[b] - R[a]), np.linalg.norm(R[c] - R[b])
        to = at - P[a]
        far = np.clip(np.linalg.norm(to), abs(la - lb) + .01, (la + lb) * .9985)
        way = unit(to)
        cos = (la * la + far * far - lb * lb) / (2 * la * far)
        side = unit(pole - way * (pole @ way))
        joint = P[a] + way * la * cos + side * la * np.sqrt(max(0, 1 - cos * cos))
        end = P[a] + way * far
        hinge = np.cross(way, side)
        rest_way = unit(R[c] - R[a])
        rest_hinge = np.cross(rest_way, unit(rest_pole - rest_way * (rest_pole @ rest_way)))
        Q[a] = frame(joint - P[a], hinge) @ frame(R[b] - R[a], rest_hinge).T
        P[b] = joint
        Q[b] = frame(end - joint, hinge) @ frame(R[c] - R[b], rest_hinge).T
        P[c] = end


def between(way, new):
    """La rotazione più corta che porta una direzione su un'altra."""
    axis = np.cross(way, new)
    if np.linalg.norm(axis) < 1e-6:
        return np.eye(3)
    return rot(axis, np.degrees(np.arctan2(np.linalg.norm(axis), way @ new)))


SWINGS = {"cloth": (70.0, 6.5, .7), "gown": (90.0, 7.5, .45), "train": (30.0, 7.0, .35), "beard": (150.0, 9.0, .35), "hair": (60.0, 5.5, .85), "rag": (55.0, 5.0, .85), "laid": (58.0, 5.2, .85), "chain": (110.0, 4.0, .95)}       # quanto tira la molla, quanto si smorza, quanto pesa verso terra
FLOOR = {"gown": .045}                                                                           # quanto resta alta da terra la punta (le altre 2 cm): l'orlo di una veste ha lo strascico sotto
SKIRTS = {"cloth": ((.11, .11), (.02, .10)), "gown": ((.070, .080), (.055, .075))}     # la stoffa che le gambe spingono in fuori: quanto sono grosse tibia e piede (davanti, altrove)


def swing(body, out, loop, pace=0.0):
    """Quello che pende (barba, capelli, stracci): una punta pesante tirata da dove l'ha messa il corpo, che arriva in ritardo, passa
    oltre e si calma. La stoffa (`cloth` davanti e dietro, `gown` tutto attorno) non entra nelle gambe, niente entra nel pavimento. Una
    veste e il suo strascico (`gown`, `train`) pendono verso terra anche se il corpo si piega. Quello che sta sulla schiena o sul petto
    (`laid`) se ne stacca ma non ci entra. `pace` = m/s di un passo sul posto: quello che pende resta indietro."""
    n = len(out["B-hips"][0])
    faces = [rot((0, 0, 1), np.degrees(np.arctan2(q[1, 0], q[0, 0]))) for q in out["B-hips"][0]]
    wind = np.array([0, .11 * pace, 0])
    for name, (pivot, tip, up, kind) in body.hanging.items():
        Q, P = out[up]
        long = np.linalg.norm(tip - pivot)
        (stiff, damp, down), low = SWINGS[kind], FLOOR.get(kind, .02)
        away = unit((pivot - body.rest["B-hips"]) * [1, 1, 0]) if kind == "gown" else np.array([0, -1.0 if name == "ClothF" else 1.0, 0])
        at = P + np.einsum("nij,j->ni", Q, pivot - body.rest[up])
        own = np.einsum("nij,j->ni", Q, unit(tip - pivot))
        hang = np.array([f @ unit(tip - pivot) for f in faces]) if kind in ("gown", "train") else own
        lies = unit(np.cross(unit(tip - pivot), [1.0, 0, 0]))                                      # il piano su cui poggia da fermo, che guarda fuori
        lies = lies * np.sign(lies[1] * (pivot[1] - body.rest[up][1]))
        x, v = at[0] + hang[0] * long, np.zeros(3)
        ways = np.zeros((n, 3))
        for turn in range(4 if loop else 1):
            for i in range(-12 if turn == 0 else (1 if loop else 0), n):
                k = max(i, 0)
                before = max(k - 1, 0)
                side = faces[k] @ away if kind == "gown" else away
                for sub in range(3):
                    mix = (sub + 1) / 3
                    a = at[before] + (at[k] - at[before]) * mix
                    goal = a + unit(hang[k] * (1 - down) + np.array([0, 0, -down]) + wind) * long
                    v += ((goal - x) * stiff - v * damp) / (FPS * 3)
                    x = x + v / (FPS * 3)
                    way = unit(x - a)
                    if kind in SKIRTS:
                        reach = -9.0
                        for leg in (".L", ".R"):
                            for joint, thick in zip(("B-shin", "B-foot"), SKIRTS[kind]):
                                q = out[joint + leg][1][k]
                                fall = a[2] - q[2]
                                if fall > .12:
                                    reach = max(reach, (side @ (q - a) + thick[int(away[1] > -.5)]) * min(1, long / fall) / min(fall, long))
                        reach = min(reach, 1.7)
                        if way[2] < -.05 and side @ way / -way[2] < reach:                      # la gamba la spinge fuori
                            way = unit(way + side * (reach * -way[2] - side @ way))
                    if kind == "laid" and way @ (Q[k] @ lies) < 0:                               # poggia sul corpo
                        way = unit(way - Q[k] @ lies * (way @ (Q[k] @ lies)))
                    if kind != "cloth" and a[2] + way[2] * long < low:                           # striscia sul pavimento
                        fall = max(-1.0, (low - a[2]) / long)
                        way = np.append(unit(way[:2] + 1e-6) * np.sqrt(max(0, 1 - fall * fall)), min(fall, 1.0))
                    y = a + way * long
                    v = (v + (y - x) * FPS * .8) if np.linalg.norm(y - x) > 1e-4 else v
                    v -= way * (v @ way)
                    x = y
                ways[k] = way
        turns = np.array([between(own[i], ways[i]) @ Q[i] for i in range(n)])
        out[name] = (turns, at)


LEADS = {"p": .055, "pr": .045, "c": .02, "h": -.035, "dr": -.02, "lf": -.03}     # secondi: il bacino parte prima, il petto lo segue, la testa e quello che è in mano arrivano dopo


def drift(t, seed, size):
    """Un tremolio lento e mai uguale: nessuno sta fermo come una statua."""
    a = seed * 1.7
    return size * (.5 * np.sin(t * 2.1 + a) + .3 * np.sin(t * 3.7 + 2.3 * a) + .2 * np.sin(t * 7.3 + 4.1 * a))


def play(base, keys, hits=(), tense=(), leads=LEADS):
    """`keys` [(tempo, {maniglia: valore})]; una maniglia non detta resta sull'ultima detta, e in fondo si torna alla posa di base.
    `hits` [(tempo, forza)]: il contraccolpo che risale il corpo. `tense` [(da, a)]: lo sforzo che lo fa tremare."""
    lanes = {k: [] for k in base}
    for t, change in keys:
        for k, v in change.items():
            lanes[k].append((t, np.array(v, float)))
    for k in lanes:
        if not lanes[k] or lanes[k][0][0] > 0:
            lanes[k].insert(0, (0.0, np.array(base[k], float)))
    end = max(k[0] for k in keys)

    def f(t):
        edge = min(1.0, t / .12, (end - t) / .12) if end > t > 0 else 0.0                       # all'inizio e in fondo combacia col fermo
        c = {k: np.array(curve(v, t + leads.get(k, 0) * edge)) for k, v in lanes.items()}
        c["c"] = c["c"] + np.array([drift(t, 1, 1.6), drift(t, 2, 1.3), drift(t, 3, 1.2)]) * edge
        c["h"] = c["h"] + np.array([drift(t, 4, 2.2), drift(t, 5, 1.8), drift(t, 6, 2.2)]) * edge
        if "bd" in c:
            c["bd"] = c["bd"] + np.array([drift(t, 7, .03), drift(t, 8, .03), 0]) * edge
        if "dr" in c:
            c["dr"] = c["dr"] + np.array([drift(t, 9, 1.2), drift(t, 10, .8), drift(t, 11, 1.0)]) * edge * min(1, max(0, (c["d"][2] - .70) / .05))
        for a, b in tense:
            k = min(1, max(0, (t - a) / .1)) * min(1, max(0, (b - t) / .06))
            shake = np.sin(t * 95) * k
            c["c"] = c["c"] + np.array([.5, .4, .6]) * shake
            if "bd" in c:
                c["bd"] = c["bd"] + np.array([.008, 0, .010]) * shake
        for at, hard in hits:
            u = t - at
            if u > 0:
                w = hard * np.exp(-u * 8.5) * np.sin(u * 30) * edge
                c["p"] = c["p"] + np.array([0, .010, -.020]) * w
                c["c"] = c["c"] + np.array([1.5, 4.0, 1.0]) * w
                late = hard * np.exp(-max(0, u - .05) * 7) * np.sin(max(0, u - .05) * 24) * edge
                c["h"] = c["h"] + np.array([1.0, 8.0, 2.5]) * late
        # il peso va sul piede che resta a terra
        c["p"] = c["p"] + np.array([.035 * (min(1, c["fr"][2] / .06) - min(1, c["fl"][2] / .06)), 0, 0])
        return c
    return f


def mirror(pose):
    """La stessa posa dall'altra parte."""
    out = {}
    swap = {"fl": "fr", "fr": "fl", "lf": "rf", "rf": "lf", "lp": "rp", "rp": "lp", "lc": "rc", "rc": "lc", "le": "re", "re": "le"}
    for k, v in pose.items():
        v = np.array(v, float)
        if k in ("fl", "fr"):
            v = v * [-1, 1, 1, -1, 1]
        elif k in ("lf", "rf", "le", "re", "p"):
            v = v * [-1, 1, 1]
        elif k in ("lp", "rp"):
            v = v * [-1, 1, 1, -1, 1, 1]
        elif k in ("pr", "c", "h"):
            v = v * [-1, 1, -1]
        elif k == "bl":
            v = v[::-1]
        out[swap.get(k, k)] = v
    return out


def bake(body, clip):
    """{osso: (n×3×3, n×3)} fotogramma per fotogramma. `clip` = (secondi, funzione(t) → maniglie[, gira in tondo[, m/s del passo]])."""
    long, f = clip[:2]
    n = int(round(long * FPS)) + 1
    body.miss, body.low = {}, 9.0
    out = {}
    for i in range(n):
        Q, P = body.pose(f(long * i / (n - 1)))
        for name in Q:
            out.setdefault(name, ([], []))
            out[name][0].append(Q[name])
            out[name][1].append(P[name])
    out = {k: (np.array(a), np.array(b)) for k, (a, b) in out.items()}
    swing(body, out, len(clip) > 2 and clip[2], clip[3] if len(clip) > 3 else 0.0)
    return np.linspace(0, long, n), out


def write(glb, out, body, clips):
    """Aggiunge le clip a un .glb: di ogni osso la rotazione, e la posizione di chi si sposta."""
    raw = open(glb, "rb").read()
    n = struct.unpack("<I", raw[12:16])[0]
    doc = json.loads(raw[20:20 + n])
    blob = bytearray(raw[28 + n:28 + n + struct.unpack("<I", raw[20 + n:24 + n])[0]])
    C = np.array([[1, 0, 0], [0, 0, 1], [0, -1, 0]], float)                                     # Blender → glTF
    nodes = doc["nodes"]
    parent = {k: i for i, node in enumerate(nodes) for k in node.get("children", [])}
    rest = {}

    def world(i):
        if i in rest:
            return rest[i]
        node = nodes[i]
        m = np.eye(4)
        m[:3, :3] = mat(node.get("rotation", [0, 0, 0, 1])) * np.array(node.get("scale", [1, 1, 1]))
        m[:3, 3] = node.get("translation", [0, 0, 0])
        rest[i] = world(parent[i]) @ m if i in parent else m
        return rest[i]
    where = {node.get("name"): i for i, node in enumerate(nodes)}

    def add(array, kind):
        while len(blob) % 4:
            blob.append(0)
        doc["bufferViews"].append({"buffer": 0, "byteOffset": len(blob), "byteLength": array.nbytes})
        blob.extend(array.astype("<f4").tobytes())
        entry = {"bufferView": len(doc["bufferViews"]) - 1, "componentType": 5126, "count": len(array), "type": kind}
        if kind == "SCALAR":
            entry["min"], entry["max"] = [float(array.min())], [float(array.max())]
        doc["accessors"].append(entry)
        return len(doc["accessors"]) - 1
    doc["animations"] = []
    for name, clip in clips.items():
        times, bones = bake(body, clip)
        print("CLIP %-12s %.2f s  mano fuori presa: S %.3f D %.3f  il punto più basso %.3f" % (name, times[-1], body.miss.get(".L", 0), body.miss.get(".R", 0), body.low))
        clock = add(times.astype("<f4"), "SCALAR")
        channels, samplers = [], []
        full = {}
        for bone, (Q, P) in bones.items():
            i = where[bone]
            base = world(i)
            d = np.tile(np.eye(4), (len(times), 1, 1))
            q = C @ Q @ C.T
            d[:, :3, :3] = q
            d[:, :3, 3] = (P @ C.T) - np.einsum("nij,j->ni", q, C @ body.rest[bone])
            full[i] = d @ base
        for bone in bones:
            i = where[bone]
            up = full.get(parent.get(i), np.tile(world(parent[i]), (len(times), 1, 1)))
            local = np.linalg.inv(up) @ full[i]
            turns = np.array([quat(m[:3, :3] / np.linalg.norm(m[:3, :3], axis=0)) for m in local])
            for k in range(1, len(turns)):
                if turns[k] @ turns[k - 1] < 0:
                    turns[k] = -turns[k]
            samplers.append({"input": clock, "output": add(turns.astype("<f4"), "VEC4"), "interpolation": "LINEAR"})
            channels.append({"sampler": len(samplers) - 1, "target": {"node": i, "path": "rotation"}})
            if bone in ("B-hips", *body.props):
                samplers.append({"input": clock, "output": add(local[:, :3, 3].astype("<f4"), "VEC3"), "interpolation": "LINEAR"})
                channels.append({"sampler": len(samplers) - 1, "target": {"node": i, "path": "translation"}})
        doc["animations"].append({"name": name, "channels": channels, "samplers": samplers})
    while len(blob) % 4:
        blob.append(0)
    doc["buffers"][0]["byteLength"] = len(blob)
    text = json.dumps(doc, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    with open(out, "wb") as f:
        f.write(struct.pack("<III", 0x46546C67, 2, 28 + len(text) + len(blob)) + struct.pack("<II", len(text), 0x4E4F534A) + text + struct.pack("<II", len(blob), 0x004E4942) + bytes(blob))
