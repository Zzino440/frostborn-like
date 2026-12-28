"""Lo scheletro delle figure scolpite: ossa coi nomi dei pacchetti Human (humanpack_bone_map.tres), chi porta chi, e i pesi presi dalla
posizione. Ogni figura ci mette le sue misure (`JOINTS`, `FINGERS`) e dice per ogni pezzo quali ossa lo muovono (`WEIGHTS`)."""
import numpy as np

MIDDLE = ("B-root", "B-hips", "B-spine", "B-chest", "B-neck", "B-head", "B-jaw")
FINGERS = ("indexFinger", "middleFinger", "ringFinger", "pinky", "thumb")
PARENT = {"B-hips": "B-root", "B-spine": "B-hips", "B-chest": "B-spine", "B-neck": "B-chest", "B-head": "B-neck", "B-jaw": "B-head", "B-shoulder": "B-chest", "B-upperArm": "B-shoulder", "B-forearm": "B-upperArm",
          "B-hand": "B-forearm", "B-thigh": "B-hips", "B-shin": "B-thigh", "B-foot": "B-shin", "B-toe": "B-foot", **{f"B-{n}0{i}": "B-hand" if i == 1 else f"B-{n}0{i - 1}" for n in FINGERS for i in (1, 2, 3)}}
NEXT = {"B-hips": "B-spine", "B-spine": "B-chest", "B-chest": "B-neck", "B-neck": "B-head", "B-shoulder": "B-upperArm", "B-upperArm": "B-forearm", "B-forearm": "B-hand", "B-thigh": "B-shin", "B-shin": "B-foot", "B-foot": "B-toe",
        **{f"B-{n}0{i}": f"B-{n}0{i + 1}" for n in FINGERS for i in (1, 2)}}


_HAND = np.array((.735, .008, 1.461))                                                       # polso e dita del corpo v10 (gli stessi del PG)
_V10 = {"indexFinger": [(.847, -.034, 1.459), (.876, -.038, 1.457), (.902, -.042, 1.452), (.928, -.045, 1.447)], "middleFinger": [(.849, -.01, 1.465), (.888, -.013, 1.464), (.918, -.016, 1.458), (.947, -.018, 1.452)],
        "ringFinger": [(.848, .012, 1.462), (.882, .012, 1.461), (.91, .01, 1.457), (.937, .009, 1.451)], "pinky": [(.842, .035, 1.459), (.866, .035, 1.459), (.884, .035, 1.456), (.905, .034, 1.452)],
        "thumb": [(.774, -.031, 1.448), (.801, -.049, 1.435), (.834, -.068, 1.42), (.862, -.085, 1.408)]}


def hand(at, size):
    """Le dita di una mano `size` volte quella del PG, col polso in `at`: {dito: nocca, due giunture, punta}."""
    return {n: [tuple((np.array(q) - _HAND) * size + np.array(at)) for q in points] for n, points in _V10.items()}


def ramp(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


# --- pesi: {osso: valori} per i vertici di un pezzo; gli arti si scrivono per la sinistra ----------------------------------------------------

def whole(bone):
    return lambda v: {bone: np.ones(len(v))}


def spine(v, belly, chest, neck):
    """La schiena: ogni coppia di altezze è un passaggio da un osso al successivo."""
    a, b, c = (ramp(*at, v[:, 2]) for at in (belly, chest, neck))
    return {"B-hips": 1 - a, "B-spine": a * (1 - b), "B-chest": b * (1 - c), "B-neck": c}


def arm(v, fingers, shoulder, elbow, wrist, palm, palm_size):
    """Il braccio lungo x, con le dita: ogni punto segue le falangi più vicine."""
    a, b, c = (ramp(*at, v[:, 0]) for at in (shoulder, elbow, wrist))
    w = {"B-shoulder.L": 1 - a, "B-upperArm.L": a * (1 - b), "B-forearm.L": b * (1 - c)}
    names, dist = [], []
    for finger, q in fingers.items():
        for i in range(3):
            p0, p1 = np.array(q[i]), np.array(q[i + 1])
            t = np.clip((v - p0) @ (p1 - p0) / ((p1 - p0) @ (p1 - p0)), 0, 1)
            names.append(f"B-{finger}0{i + 1}.L")
            dist.append(np.linalg.norm(v - p0 - t[:, None] * (p1 - p0), axis=1))
    inside = np.linalg.norm((v - np.array(palm)) / np.array(palm_size), axis=1) - 1
    near = np.stack(dist + [np.maximum(inside, 0) * .04 + .004], 1)
    pull = np.maximum(1.0 / np.maximum(near, .003) ** 4, 0)
    pull /= pull.sum(1, keepdims=True)
    for i, n in enumerate(names + ["B-hand.L"]):
        w[n] = c * pull[:, i]
    return w


def leg(v, hip, knee, ankle, toe):
    z = v[:, 2]
    a, b, c = ramp(*hip, z), ramp(*knee, z), ramp(*ankle, z)
    tip = ramp(*toe, v[:, 1]) * c
    return {"B-hips": 1 - a, "B-thigh.L": a * (1 - b), "B-shin.L": b * (1 - c), "B-foot.L": c - tip, "B-toe.L": tip}
