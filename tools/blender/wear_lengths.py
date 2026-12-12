"""Lunghezze dei capi (docs/character.md → "Regole dei capi"): dove un capo inizia e finisce rispetto alle linee del
corpo, a riposo, con margini di qualche cm, e che la parte coperta da un altro capo sia nella mesh `wear_part_<zona>`
(tools/blender/split_wear.py): in gioco il capo sopra la spegne, così non può uscire. Niente strati né pose.

    blender.exe --background art/blender/characters/char_body_base_male_v07.blend --python tools/blender/wear_lengths.py -- <capo.glb> --slot head|chest|hands|legs|feet [--hides a,b]
    blender.exe --background art/blender/characters/char_body_base_male_v07.blend --python tools/blender/wear_lengths.py -- --all

Per capo l'ultima riga è `LENGTHS ok <capo>` oppure `LENGTHS <capo>: N problemi` (uno per riga, con quanto manca).
--all: i capi collegati in data/items/wear/*.tres (wear_male, slot e hides dal .tres). Quote in metri sul corpo
aperto (braccia in T); le linee sono punti lungo l'osso, quindi seguono il corpo.
"""
import glob, os, re, sys

import bpy

P = r"Z:\Zzino\Projects\My Projects\frostborn-like"
SLOTS = ("head", "chest", "hands", "legs", "feet", "back")  # ItemData.Slot

# Linee: frazioni lungo l'osso tra due giunture (corpo v07 tra parentesi).
FOREARM = 0.42        # gomito → polso: inizio dei guanti (0,55)
WAIST = 0.134         # B-spine → B-chest: cima delle braghe (1,09)
HEM = 0.33            # ginocchio → anca: orlo più basso del torso (0,65)
SLEEVE_CUT = 0.015    # taglio della manica 1,5 cm oltre la linea dei guanti (0,565): il guanto parte nei 2 cm prima
LEG_CUT = 0.83        # caviglia → ginocchio: taglio delle braghe (0,435): lo stivale arriva nei 2 cm sopra
CM = 0.01


def lines():
    arm = bpy.data.objects["Armature"]
    h = lambda n: arm.matrix_world @ arm.data.bones[n].head_local
    lerp = lambda a, b, t: a + (b - a) * t
    elbow, wrist, ankle, knee = h("B-forearm.L").x, h("B-hand.L").x, h("B-foot.L").z, h("B-shin.L").z
    return {"shoulder": h("B-upperArm.L").x, "elbow": elbow, "wrist": wrist, "ankle": ankle,
            "forearm": lerp(elbow, wrist, FOREARM), "waist": lerp(h("B-spine").z, h("B-chest").z, WAIST),
            "hem": lerp(knee, h("B-thigh.L").z, HEM),
            "sleeve_cut": lerp(elbow, wrist, FOREARM) + SLEEVE_CUT, "leg_cut": lerp(ankle, knee, LEG_CUT)}


def vertices(path):
    """Vertici del capo a riposo, in metri nel mondo, e quelli delle parti `wear_part_<zona>`; toglie poi quello che ha
    importato."""
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=path)
    new = [o for o in bpy.data.objects if o not in before]
    # senza gruppi di vertici è la forma d'osso (Icosfera) dell'export, non il capo
    wear = [o for o in new if o.type == "MESH" and o.vertex_groups]
    verts = [o.matrix_world @ v.co for o in wear for v in o.data.vertices]
    parts = {}
    for o in wear:
        if o.name.startswith("wear_part_"):
            parts[o.name[len("wear_part_"):].split(".")[0]] = [o.matrix_world @ v.co for v in o.data.vertices]
    for o in new:
        bpy.data.objects.remove(o, do_unlink=True)
    return verts, parts


def rules(slot, verts, parts, hides, L):
    errs = []
    covered = lambda zone, out: [p for p in verts if out(p)] and not parts.get(zone) and errs.append(
        "va oltre il taglio della zona «%s» ma non ha la mesh wear_part_%s (tools/blender/split_wear.py)" % (zone, zone))
    stray = lambda zone, inside: any(inside(p) for p in parts.get(zone, [])) and errs.append(
        "wear_part_%s ha vertici prima del taglio" % zone)
    arm = [abs(p.x) for p in verts if abs(p.x) >= L["shoulder"] + 0.08 and p.z > L["waist"]]  # braccia in T
    rest = [p.z for p in verts if not (abs(p.x) >= L["shoulder"] + 0.08 and p.z > L["waist"])]
    if slot == "chest":
        if arm:
            end, short, glove = max(arm), L["sleeve_cut"] - 6.5 * CM, L["sleeve_cut"] - 2 * CM
            if short < end < glove or end > L["wrist"] + 3 * CM:  # oltre il taglio è libera: sotto i guanti si spegne
                errs.append("manica fino a %.3f: corta entro %.3f (avambraccio scoperto) o lunga da %.3f (dove può "
                            "partire il guanto) a 3 cm oltre il polso, %.3f" % (end, short, glove, L["wrist"] + 3 * CM))
            arm_out = lambda p: abs(p.x) > L["sleeve_cut"] + 0.002 and p.z > L["waist"]
            covered("sleeve_end", arm_out)
            stray("sleeve_end", lambda p: abs(p.x) < L["sleeve_cut"] - 0.002)
            if "upperarm" in hides and end < L["elbow"]:
                errs.append("nasconde upperarm ma la manica finisce a %.3f, prima del gomito %.3f" % (end, L["elbow"]))
            if "forearm" in hides and end < L["wrist"] - 1.5 * CM:
                errs.append("nasconde forearm ma la manica finisce a %.3f, prima del polso %.3f" % (end, L["wrist"]))
        if rest and min(rest) < L["hem"] - CM:
            errs.append("orlo a %.3f, sotto la linea %.3f (sopra le ginocchia)" % (min(rest), L["hem"]))
        if rest and min(rest) > L["waist"] - 5 * CM:
            errs.append("orlo a %.3f: non copre la vita delle braghe (%.3f)" % (min(rest), L["waist"]))
    elif slot == "legs":
        top, low = max(p.z for p in verts), min(p.z for p in verts)
        if top > L["waist"] + CM:
            errs.append("cima a %.3f, sopra la vita %.3f (esce dal torso)" % (top, L["waist"]))
        if low > L["leg_cut"]:
            errs.append("finisce a %.3f: non entra negli stivali (taglio %.3f)" % (low, L["leg_cut"]))
        covered("leg_end", lambda p: p.z < L["leg_cut"] - 0.002)
        stray("leg_end", lambda p: p.z > L["leg_cut"] + 0.002)
        if "shin" in hides and low > L["ankle"] + 1.5 * CM:
            errs.append("nasconde shin ma finisce a %.3f, sopra la caviglia %.3f" % (low, L["ankle"]))
    elif slot == "feet":
        top = max(p.z for p in verts)
        if not L["leg_cut"] <= top <= L["leg_cut"] + 2 * CM:
            errs.append("cima a %.3f, fuori da %.3f–%.3f (copre il taglio delle braghe, sotto il ginocchio)" % (
                top, L["leg_cut"], L["leg_cut"] + 2 * CM))
    elif slot == "hands" and arm:
        start = min(arm)
        if not L["sleeve_cut"] - 2 * CM <= start <= L["sleeve_cut"]:
            errs.append("parte a %.3f, fuori da %.3f–%.3f (copre il taglio della manica)" % (
                start, L["sleeve_cut"] - 2 * CM, L["sleeve_cut"]))
    return errs


def check(path, slot, hides, L):
    name = os.path.basename(path)
    errs = rules(slot, *vertices(path), hides, L)
    for e in errs:
        print("  ✗ " + e)
    print("LENGTHS ok %s" % name if not errs else "LENGTHS %s: %d problemi" % (name, len(errs)))
    return not errs


def wear_from_tres():
    out = []
    for tres in sorted(glob.glob(os.path.join(P, "data", "items", "wear", "*.tres"))):
        text = open(tres, encoding="utf-8").read()
        glb = re.search(r'path="res://([^"]+\.glb)"', text)
        if not glb:
            continue
        slot = re.search(r"^slot = (\d+)", text, re.M)
        hides = re.search(r'^hides = PackedStringArray\(([^)]*)\)', text, re.M)
        out.append((os.path.join(P, glb.group(1).replace("/", os.sep)), SLOTS[int(slot.group(1)) if slot else 1],
                    re.findall(r'"([^"]+)"', hides.group(1)) if hides else []))
    return out


def main():
    args = sys.argv[sys.argv.index("--") + 1:]
    L = lines()
    print("LINES " + ", ".join("%s %.3f" % kv for kv in L.items()))
    if args[0] == "--all":
        items = wear_from_tres()
        ok = sum(check(path, slot, hides, L) for path, slot, hides in items)
        print("LENGTHS %d/%d capi nelle regole" % (ok, len(items)))
    else:
        opt = dict(zip(args[1::2], args[2::2]))
        check(args[0], opt["--slot"], opt.get("--hides", "").split(",") if opt.get("--hides") else [], L)


main()
