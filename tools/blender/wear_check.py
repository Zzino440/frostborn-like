"""Controllo unico di un capo prima dell'approvazione (skill asset-outfit): una riga finale `WEAR ok <capo>` oppure
`WEAR <capo>: N problemi`. Numeri e soglie: tools/blender/wear_rules.py.

    blender.exe --background art/blender/characters/char_body_base_male_v09.blend --python tools/blender/wear_check.py -- <capo.glb> --slot head|chest|hands|legs|feet|back [--hides a,b]
    blender.exe --background art/blender/characters/char_body_base_male_v09.blend --python tools/blender/wear_check.py -- --all

Cosa guarda:
  ✗ lunghezze alle giunture e parte coperta in `wear_part_<zona>` (le regole di wear_lengths.py);
  ✗ pelle fuori dal capo, a riposo e in due fotogrammi di corsa: pelle che resta visibile (regioni non in `hides`),
    che a riposo sta sotto il capo e che ha il capo subito sotto di sé, cioè lo buca (la pelle oltre il bordo del capo,
    come le dita di un guanto senza dita chiuse a pugno, non conta);
  ✗ metallo medio della ORM sopra METAL_MAX (in gioco il capo esce «slavato»);
  ! triangoli sopra la guida dello slot (avviso: è una guida, lo sforo si dice all'utente col numero);
  ! texture più grandi del lato della rarità (TEX_COMMON; TEX_RARE da RARE in su). La rarità si legge da
    data/items/wear/<id>.tres, con <id> = inizio del nome del file (wear_<capo>_<outfit>); senza .tres non si controlla.
--all: i capi collegati in data/items/wear/*.tres (wear_male, slot, hides e rarità dal .tres).
Non guarda: aspetto, colpi con gli attrezzi, capi indossati insieme (viewer del personaggio) e nomi `body_<regione>` /
`hides` obbligatori (tools/godot/check_character.gd).
"""
import os, re, sys

import bpy
import numpy as np
from mathutils import Matrix
from mathutils.bvhtree import BVHTree

P = os.environ.get("FROSTBORN_ROOT", r"Z:\Zzino\Projects\My Projects\frostborn-like")
NS = {"__name__": "wear_lengths"}   # porta con sé wear_rules: linee, guida dei triangoli, soglie
exec(open(os.path.join(P, "tools", "blender", "wear_lengths.py"), encoding="utf-8").read(), NS)
SB = {"__name__": "split_body"}
exec(open(os.path.join(P, "tools", "blender", "split_body.py"), encoding="utf-8").read(), SB)
BODY = next(n for n in ("char_body_base_male_v10_game", "char_body_base_male_v09_game") if n in bpy.data.objects)   # del .blend aperto
POSES = (("riposo", None, 0), ("corsa 5", "Run01_naturale", 5), ("corsa 14", "Run01_naturale", 14))
REACH = 0.012  # quanto sotto la pelle si cerca il capo: più in là è un'altra parte del corpo (un dito chiuso sul palmo)
COVER = 0.05   # a riposo il capo copre la pelle se le sta sopra entro questa distanza


def set_pose(action, frame):
    arm = bpy.data.objects["Armature"]
    if action:
        arm.animation_data_create()
        a = bpy.data.actions[action]
        arm.animation_data.action = a
        try:
            arm.animation_data.action_slot = a.slots[0]
        except Exception:
            pass
    else:
        if arm.animation_data:
            arm.animation_data.action = None
        for pb in arm.pose.bones:
            pb.matrix_basis.identity()
    bpy.context.scene.frame_set(frame)


def import_wear(path):
    """Mesh del capo legate allo scheletro del corpo (per metterle in posa) e tutto ciò che l'import ha creato."""
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=path)
    new = [o for o in bpy.data.objects if o not in before]
    wear = [o for o in new if o.type == "MESH" and o.vertex_groups]   # senza gruppi è la forma d'osso dell'export
    for o in wear:
        mw = o.matrix_world.copy()
        o.parent = None
        o.modifiers.clear()
        o.data.transform(mw)
        o.matrix_world = Matrix()
        o.modifiers.new("Armature", "ARMATURE").object = bpy.data.objects["Armature"]
    return wear, new


def posed(obj):
    """Vertici nel mondo, normali e facce dell'oggetto nella posa corrente."""
    ev = obj.evaluated_get(bpy.context.evaluated_depsgraph_get())
    me = ev.to_mesh()
    mw, rot = ev.matrix_world, ev.matrix_world.to_3x3()
    out = ([mw @ v.co for v in me.vertices], [(rot @ v.normal).normalized() for v in me.vertices],
           [(tuple(p.vertices), p.material_index) for p in me.polygons])
    ev.to_mesh_clear()
    return out


def _bsdf(m):
    return next((n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None) if m and m.use_nodes else None


def cards(obj):
    """Indici dei materiali a ritaglio (carte di pelo, `<outfit>_fur`): stanno a due lati vicino alla pelle, non sono una parete."""
    return {i for i, m in enumerate(obj.data.materials) if m and (m.name.split(".")[0].endswith("_fur") or _bsdf(m) and _bsdf(m).inputs["Alpha"].links)}


def metal(wear):
    """Metallo medio della ORM (canale blu dell'immagine collegata a Metallic), o None se il capo non ne ha."""
    for o in wear:
        for m in o.data.materials:
            bsdf = _bsdf(m)
            node = bsdf.inputs["Metallic"].links[0].from_node if bsdf and bsdf.inputs["Metallic"].links else None
            while node and node.type != "TEX_IMAGE":
                node = next((i.links[0].from_node for i in node.inputs if i.links), None)
            if node and node.image:
                px = np.empty(node.image.size[0] * node.image.size[1] * 4, dtype=np.float32)
                node.image.pixels.foreach_get(px)
                return float(px[2::4].mean())
    return None


def check(path, slot, hides, L, rarity=None):
    name = os.path.basename(path)
    wear, new = import_wear(path)
    body = bpy.data.objects[BODY]
    regions = SB["face_regions"](body)
    seen = {v for f in body.data.polygons if regions[f.index] not in hides for v in f.vertices}   # pelle visibile
    set_pose(None, 0)
    rest = {o: posed(o)[0] for o in wear}
    parts = {o.name[len("wear_part_"):].split(".")[0]: rest[o] for o in wear if o.name.startswith("wear_part_")}
    fur = {o: cards(o) for o in wear}
    solid = {o: {i for p in o.data.polygons if p.material_index not in fur[o] for i in p.vertices} for o in wear}
    errs = NS["rules"](slot, [rest[o][i] for o in wear for i in solid[o]], parts, hides, L)      # le lunghezze senza il pelo, che sporge dal bordo
    notes = []
    depth, n_out = NS["SKIN_OUT"]
    worst = (0, 0.0, "")
    for pose, action, frame in POSES:
        set_pose(action, frame)
        verts, polys = [], []
        for o in wear:
            v, _, f = posed(o)
            polys += [tuple(i + len(verts) for i in face) for face, mat in f if mat not in fur[o]]
            verts += v
        bvh = BVHTree.FromPolygons(verts, polys)
        skin, normals, _ = posed(body)
        if action is None:   # a riposo: solo la pelle che il capo copre (o che già lo buca) può «uscire» nelle pose
            seen = {i for i in seen if bvh.ray_cast(skin[i] + normals[i] * 0.0005, normals[i], COVER)[0] is not None
                    or bvh.ray_cast(skin[i] - normals[i] * 0.0005, -normals[i], REACH)[0] is not None}
        out = []
        for i in seen:
            hit, normal, _, dist = bvh.ray_cast(skin[i] - normals[i] * 0.0005, -normals[i], REACH)
            # il capo subito sotto la pelle, visto dal suo lato esterno: lì la pelle lo buca
            if hit is not None and normal.dot(normals[i]) > 0 and dist > depth:
                out.append(dist)
        if len(out) > worst[0]:
            worst = (len(out), max(out), pose)
    set_pose(None, 0)
    if worst[0] >= n_out:
        errs.append("pelle fuori dal capo: %d vertici oltre %d mm (fino a %.0f mm, %s)" % (
            worst[0], depth * 1000, worst[1] * 1000, worst[2]))
    m = metal(wear)
    if m is not None and m > NS["METAL_MAX"]:
        errs.append("metallo medio %.2f, sopra %.2f: in gioco esce «slavato» (ultratex_apply_color.py --metal-gain)" % (
            m, NS["METAL_MAX"]))
    tris = sum(len(p.vertices) - 2 for o in wear for p in o.data.polygons)
    if slot in ("head", "back"):
        notes.append("slot %s: nessuna regola di lunghezza ancora (docs/character.md → «Regole dei capi»): guardala a mano" % slot)
    guide = NS["TRIS"].get(slot)
    if guide and tris > guide:
        notes.append("%d triangoli, guida %s %d (+%d%%%s)" % (tris, slot, guide, round((tris / guide - 1) * 100),
                     "" if tris <= guide * (1 + NS["TRIS_OVER"]) else ", oltre il margine: decidilo con l'utente"))
    tex = max((max(n.image.size) for o in wear for m in o.data.materials if m and m.use_nodes
               for n in m.node_tree.nodes if n.type == "TEX_IMAGE" and n.image), default=0)
    if rarity is None:
        tres = re.match(r"wear_[a-z0-9]+_[a-z0-9]+", name)
        tres = tres and os.path.join(P, "data", "items", "wear", tres.group(0) + ".tres")
        if tres and os.path.exists(tres):
            found = re.search(r"^rarity = (\d+)", open(tres, encoding="utf-8").read(), re.M)
            rarity = int(found.group(1)) if found else 0
    if rarity is None:
        notes.append("rarità non trovata (manca il .tres del capo): lato delle texture non controllato")
    else:
        side = NS["TEX_RARE"] if rarity >= 1 else NS["TEX_COMMON"]
        if tex > side:
            notes.append("texture %d, lato dei capi %s %d (slim_model.py --tex)" % (
                tex, "non comuni e oltre" if rarity >= 1 else "comuni", side))
    for o in new:
        bpy.data.objects.remove(o, do_unlink=True)
    for e in errs:
        print("  ✗ " + e)
    for n in notes:
        print("  ! " + n)
    facts = "%d triangoli, texture %d, metallo %s, pelle fuori %d" % (tris, tex, "—" if m is None else "%.2f" % m, worst[0])
    print("WEAR ok %s (%s)" % (name, facts) if not errs else "WEAR %s: %d problemi (%s)" % (name, len(errs), facts))
    return not errs


def main():
    args = sys.argv[sys.argv.index("--") + 1:]
    L = NS["lines"]()
    if args[0] == "--all":
        items = NS["wear_from_tres"]()
        ok = sum(check(path, slot, hides, L, rarity) for path, slot, hides, rarity in items)
        print("WEAR %d/%d capi a posto" % (ok, len(items)))
    else:
        opt = dict(zip(args[1::2], args[2::2]))
        check(args[0], opt["--slot"], opt["--hides"].split(",") if opt.get("--hides") else [], L)


if __name__ == "__main__":
    main()
