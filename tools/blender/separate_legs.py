"""Sistema il cavallo di un capo con le gambe (braghe, calze, gambali): ogni gamba resta dalla sua parte e il centro
(cavallo, sedere, patta) viene levigato. Gonfiando e premendo il capo sulla scultura, l'interno coscia di una gamba
sconfina nell'altra (misurato sulle braghe `base`: 201 vertici, fino a 10,5 cm) e il solco tra i glutei resta nella
stoffa: al centro si vedono schegge incrociate e, in movimento, un pezzo che segue la gamba sbagliata.

    blender.exe --background --factory-startup --python tools/blender/separate_legs.py -- <capo.glb> [<uscita.glb>] [--check]

Senza <uscita.glb> riscrive il file. `--check` misura soltanto (riga `LEGS`: deve dare 0 vertici oltre la mezzeria).
Le immagini restano quelle del file. Le normali si ricalcolano (lisce).
"""
import sys

import bmesh
import bpy
from mathutils import Vector

GAP = 0.006          # distanza minima dalla mezzeria dell'interno di una gamba (m)
ROUND = 0.04         # l'interno gamba più vicino di così alla mezzeria viene compresso tenendo la curva (m)
BAND = 0.07          # mezza larghezza della fascia centrale levigata sopra il cavallo (m)
SMOOTH = 8           # passate di levigatura
LEG = ("thigh", "shin", "foot")


def _lean(obj, v, layer):
    """Quanto il vertice è della gamba sinistra (+) o destra (−): differenza dei pesi sulle ossa `.L` e `.R` della gamba."""
    lean = 0.0
    for group, weight in v[layer].items():
        name = obj.vertex_groups[group].name
        if any(part in name for part in LEG):
            lean += weight if name.endswith(".L") else -weight if name.endswith(".R") else 0.0
    return lean


def _step(a, b, x):
    t = min(1.0, max(0.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


def separate_legs(obj, fix=True):
    """Ritorna (vertici oltre la mezzeria, sconfinamento massimo in m) misurati prima della correzione."""
    world, inv = obj.matrix_world, obj.matrix_world.inverted()
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    layer = bm.verts.layers.deform.verify()
    lean = {v: _lean(obj, v, layer) for v in bm.verts}
    pos = {v: world @ v.co for v in bm.verts}
    xs = [pos[v].x for v in bm.verts if lean[v] > 0.9]
    left = 1.0 if not xs or sum(xs) > 0 else -1.0          # da che parte sta la gamba .L
    side = {v: (left if lean[v] > 0 else -left) for v in bm.verts}
    strength = {v: _step(0.05, 0.5, abs(lean[v])) for v in bm.verts}

    crossing = [v for v in bm.verts if strength[v] > 0 and pos[v].x * side[v] < 0]
    worst = max((-pos[v].x * side[v] for v in crossing), default=0.0)
    print("LEGS %s: %d vertici oltre la mezzeria, max %.1f mm" % (obj.name, len(crossing), worst * 1000))
    if not fix or not crossing:  # già a posto: rilanciarlo non deve levigare di nuovo
        bm.free()
        return len(crossing), worst

    # 1. ogni gamba dalla sua parte: la fascia [-worst, ROUND] si comprime in [GAP, ROUND] senza cambiare l'ordine dei
    #    vertici, così l'interno gamba resta curvo invece di schiacciarsi su un piano
    moved = set()
    for v in bm.verts:
        d = pos[v].x * side[v]
        if strength[v] > 0 and d < ROUND:
            u = (d + worst) / (ROUND + worst)
            target = GAP + (ROUND - GAP) * u ** 1.5
            pos[v].x = side[v] * (d + (target - d) * strength[v])
            moved.add(v)

    # 2. levigatura: i vertici spostati e la fascia centrale dal cavallo alla vita (solco dei glutei, patta)
    crotch = min((pos[v].z for v in bm.verts if strength[v] < 0.2 and abs(pos[v].x) < 0.03), default=0.0)
    top = max(p.z for p in pos.values())
    region = {v for v in bm.verts if not v.is_boundary and (
        v in moved or (abs(pos[v].x) < BAND and crotch - 0.05 < pos[v].z < top - 0.03))}
    for _ in range(SMOOTH):
        new = {}
        for v in region:
            around = [pos[e.other_vert(v)] for e in v.link_edges]
            mean = sum(around, Vector()) / len(around)
            fade = 1.0 if v in moved else _step(BAND, BAND * 0.4, abs(pos[v].x))
            new[v] = pos[v].lerp(mean, 0.5 * fade)
        for v, p in new.items():
            if strength[v] > 0 and p.x * side[v] < GAP * strength[v]:
                p.x = side[v] * GAP * strength[v]
            pos[v] = p

    for v in bm.verts:
        v.co = inv @ pos[v]
    for f in bm.faces:
        f.smooth = True
    bm.to_mesh(obj.data)
    bm.free()
    obj.data.update()
    print("LEGS %s: corretti %d vertici, levigati %d (cavallo a %.2f m)" % (obj.name, len(moved), len(region), crotch))
    return len(crossing), worst


if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--") + 1:]
    check = "--check" in args
    args = [a for a in args if a != "--check"]
    src, out = args[0], args[-1]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    # vertici uniti (il glb li divide sulle cuciture UV) e normali ricalcolate: sennò la levigatura apre le cuciture
    bpy.ops.import_scene.gltf(filepath=src, merge_vertices=True, import_shading="SMOOTH")
    wears = [o for o in bpy.data.objects if o.type == "MESH" and o.vertex_groups]
    for obj in wears:
        separate_legs(obj, fix=not check)
    if not check:
        armature = next(o for o in bpy.data.objects if o.type == "ARMATURE")
        bpy.ops.object.select_all(action="DESELECT")
        armature.select_set(True)
        for obj in wears:
            obj.select_set(True)
        bpy.context.view_layer.objects.active = armature
        bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", use_selection=True, export_animations=False,
                                  export_skins=True, export_yup=True, export_extras=True, export_image_format="AUTO")
        print("LEGS → %s" % out)
