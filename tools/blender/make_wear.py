"""Vestiti aderenti ricavati dal corpo da gioco, legati allo stesso scheletro (docs/character.md → "Vestiti").

Da terminale, sul file del corpo (scena con `Armature` e il corpo da gioco legato):

    blender.exe --background art/blender/characters/char_body_base_male_v01.blend --python tools/blender/make_wear.py -- tunic

Tunica (`build_tunic`): busto e maniche = superficie del corpo (torso, braccio, avambraccio, bacino) decimata e gonfiata
di OFFSET, tagliata in orizzontale all'altezza della cintura; sotto, la gonna fino a metà coscia è un tubo di anelli che
seguono il contorno convesso di bacino e cosce (così copre le due gambe insieme), con un po' di svasatura. Pesi: busto
e maniche li tengono dal corpo; la gonna metà dall'osso più vicino del corpo e metà dal bacino (`B-hips`), per non
tirarsi tra le gambe nella corsa. Cintura = fascia separata col suo materiale, sul bacino.
Esce `assets/items/wear/<outfit>/wear_<capo>_<outfit>_male_model_v01.glb` (Armature + mesh, senza animazioni) e una copia del
file di lavoro in art/blender/items/wear/<outfit>/ (fuori da git).
"""
import math
import os
import sys

import bmesh
import bpy
from mathutils import Vector
from mathutils.kdtree import KDTree

PROJECT = r"Z:\Zzino\Projects\My Projects\frostborn-like"
BODY = "char_body_base_male_v04_game"
OUTFIT = "base"

TUNIC = {
    "regions": {"torso", "upperarm", "forearm", "pelvis", "thigh"},
    "tris": 1100,           # busto e maniche dopo la decimazione
    "offset": 0.015,        # stoffa staccata dalla pelle (m)
    "belt_z": 1.07,         # altezza della cintura e del taglio busto/gonna
    "hem_z": 0.74,          # orlo della gonna, metà coscia
    "neck_z": 1.56,         # scollo: altezza al centro (sopra il confine torso/testa, così la pelle del collo chiude l'apertura)…
    "neck_r": 0.12,         # …solo entro questo raggio dal collo (oltre c'è il trapezio)
    "neck_tilt": 0.30,      # …e quanto scende davanti
    "cuff_x": 0.60,         # polsini (la mano parte a 0,63)
    "rings": 5,             # anelli della gonna sotto la cintura
    "flare": 0.05,          # svasatura in più all'orlo (m)
    "skirt_hips": 0.25,     # quota di peso del bacino nella gonna
    "belt_height": 0.05,
    "color": (0.105, 0.16, 0.10),
    "belt_color": (0.25, 0.13, 0.06),
}


def _material(name, color):
    mat = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.9
    return mat


def _hull(points):
    """Contorno convesso 2D (monotone chain), in senso antiorario."""
    pts = sorted(set((round(p.x, 5), round(p.y, 5)) for p in points))
    if len(pts) < 3:
        return [Vector(p) for p in pts]
    def cross(o, a, b):
        return (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])
    lower, upper = [], []
    for p in pts:
        while len(lower) >= 2 and cross(lower[-2], lower[-1], p) <= 0:
            lower.pop()
        lower.append(p)
    for p in reversed(pts):
        while len(upper) >= 2 and cross(upper[-2], upper[-1], p) <= 0:
            upper.pop()
        upper.append(p)
    return [Vector(p) for p in lower[:-1] + upper[:-1]]


def _ray_hull(center, direction, hull):
    """Distanza dal centro al contorno lungo la direzione (2D)."""
    best = 0.0
    for i in range(len(hull)):
        a, b = hull[i] - center, hull[(i + 1) % len(hull)] - center
        e = b - a
        det = direction.x * (-e.y) - direction.y * (-e.x)
        if abs(det) < 1e-9:
            continue
        t = (a.x * (-e.y) - a.y * (-e.x)) / det
        s = (direction.x * a.y - direction.y * a.x) / det
        if t > 0 and -1e-6 <= s <= 1 + 1e-6:
            best = max(best, t)
    return best


def _face_outward(bm, faces, world, center):
    """Gira le facce di un tubo attorno al busto perché guardino fuori (in Godot il retro non si disegna)."""
    bm.normal_update()
    for f in faces:
        c = world @ f.calc_center_median()
        n = (world.to_3x3() @ f.normal)
        if n.to_2d().dot(c.to_2d() - center) < 0:
            f.normal_flip()


def _section(body_world, faces, z):
    """Punti dove i lati delle facce date attraversano il piano orizzontale z."""
    pts = []
    for verts in faces:
        for i in range(len(verts)):
            a, b = body_world[verts[i]], body_world[verts[(i + 1) % len(verts)]]
            if (a.z - z) * (b.z - z) < 0:
                t = (z - a.z) / (b.z - a.z)
                pts.append((a + (b - a) * t).to_2d())
    return pts


def build_tunic(cfg=TUNIC):
    split_body = {"__name__": "split_body"}
    exec(open(os.path.join(PROJECT, "tools", "blender", "split_body.py")).read(), split_body)
    face_regions = split_body["face_regions"]
    body = bpy.data.objects[BODY]
    regions = face_regions(body)
    world = body.matrix_world
    body_world = [world @ v.co for v in body.data.vertices]
    leg_faces = [p.vertices[:] for p, r in zip(body.data.polygons, regions) if r in ("pelvis", "thigh", "torso")]

    obj = body.copy()
    obj.data = body.data.copy()
    obj.name = obj.data.name = "wear_tunic_base"
    bpy.context.scene.collection.objects.link(obj)
    obj.modifiers.clear()

    # 1. solo le regioni coperte, più collo e polsi abbondanti: gli orli si tagliano dopo con piani netti
    # (i confini tra le regioni sono a zig-zag)
    wrist_x = cfg["cuff_x"] + 0.06
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bm.faces.ensure_lookup_table()
    def keep(f):
        c = world @ f.calc_center_median()
        if regions[f.index] in ("head", "hands"):
            if regions[f.index] == "head":  # solo il collo: niente mento
                return (c.z < cfg["neck_z"] + 0.04 and c.y > -0.07
                        and c.x ** 2 + (c.y + 0.006) ** 2 < cfg["neck_r"] ** 2)
            return abs(c.x) < wrist_x
        return regions[f.index] in cfg["regions"]
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if not keep(f)], context="FACES")
    bm.to_mesh(obj.data)
    bm.free()

    # 2. decimazione (i pesi restano)
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    dec = obj.modifiers.new("Decimate", "DECIMATE")
    dec.ratio = min(1.0, cfg["tris"] * 1.5 / sum(len(p.vertices) - 2 for p in obj.data.polygons))
    bpy.ops.object.modifier_apply(modifier="Decimate")

    # 3. gonfia e taglia alla cintura (si tiene la parte sopra)
    inv = world.inverted()
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bm.normal_update()
    for v in bm.verts:
        v.co += v.normal * cfg["offset"]
    rot = inv.to_3x3()
    def cut(point, normal, where):
        """Toglie ciò che sta dalla parte di `normal` del piano, solo tra le facce che soddisfano `where`."""
        faces = [f for f in bm.faces if where(world @ f.calc_center_median())]
        geom = list({e for f in faces for e in f.edges}) + list({v for f in faces for v in f.verts}) + faces
        bmesh.ops.bisect_plane(bm, geom=geom, plane_co=inv @ Vector(point), plane_no=(rot @ Vector(normal)).normalized(),
                               clear_outer=True)
    # scollo: piano inclinato, più basso davanti (−Y), solo vicino al collo
    cut((0, 0, cfg["neck_z"]), (0, -cfg["neck_tilt"], 1), lambda c: c.x ** 2 + (c.y + 0.006) ** 2 < cfg["neck_r"] ** 2 and c.z > 1.40)
    for side in (1, -1):  # polsini
        cut((side * cfg["cuff_x"], 0, 0), (side, 0, 0), lambda c, s=side: c.x * s > 0.4)
    belt_local = inv @ Vector((0, 0, cfg["belt_z"]))
    bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=belt_local,
                           plane_no=(inv.to_3x3() @ Vector((0, 0, 1))).normalized(), clear_inner=True)
    loop = [v for v in bm.verts if v.is_boundary and abs((world @ v.co).z - cfg["belt_z"]) < 1e-4]
    center = sum(((world @ v.co).to_2d() for v in loop), Vector((0, 0))) / len(loop)
    loop.sort(key=lambda v: math.atan2((world @ v.co).y - center.y, (world @ v.co).x - center.x))

    # 4. gonna: anelli sul contorno convesso di bacino e cosce
    deform = obj.data.vertices  # gruppi: si scrivono dopo to_mesh
    rings = [loop]
    new_rings = []
    for k in range(1, cfg["rings"] + 1):
        f = k / cfg["rings"]
        z = cfg["belt_z"] + (cfg["hem_z"] - cfg["belt_z"]) * f
        hull = _hull(_section(body_world, leg_faces, z))
        ring = []
        for v in loop:
            p = (world @ v.co).to_2d()
            d = (p - center).normalized()
            r = _ray_hull(center, d, hull) + cfg["offset"] + 0.01 + cfg["flare"] * f
            r = max(r, (p - center).length * (1.0 + 0.02 * f))
            q = center + d * r
            ring.append(bm.verts.new(inv @ Vector((q.x, q.y, z))))
        new_rings.append(ring)
        rings.append(ring)
    n = len(loop)
    skirt_faces = []
    for k in range(len(rings) - 1):
        a, b = rings[k], rings[k + 1]
        for i in range(n):
            j = (i + 1) % n
            skirt_faces.append(bm.faces.new((a[i], a[j], b[j], b[i])))
    bm.normal_update()
    _face_outward(bm, skirt_faces, world, center)
    bm.verts.index_update()

    # 5. cintura: fascia separata, poco fuori dal busto
    belt_verts = []
    for dz in (cfg["belt_height"] / 2, -cfg["belt_height"] / 2):
        row = []
        for v in loop:
            p = (world @ v.co).to_2d()
            q = center + (p - center) * 1.0 + (p - center).normalized() * 0.012
            row.append(bm.verts.new(inv @ Vector((q.x, q.y, cfg["belt_z"] + dz))))
        belt_verts.append(row)
    belt_faces = []
    for i in range(n):
        j = (i + 1) % n
        belt_faces.append(bm.faces.new((belt_verts[0][i], belt_verts[0][j], belt_verts[1][j], belt_verts[1][i])))
    _face_outward(bm, belt_faces, world, center)
    for face in bm.faces:
        face.smooth = True
        face.material_index = 1 if face in belt_faces else 0
    bm.verts.index_update()
    skirt_index = [[v.index for v in ring] for ring in new_rings]
    belt_index = [v.index for row in belt_verts for v in row]
    bm.to_mesh(obj.data)
    bm.free()

    belt_poly = [p.material_index == 1 for p in obj.data.polygons]
    obj.data.materials.clear()  # azzera anche material_index: si rimette dopo
    obj.data.materials.append(_material("wear_tunic_wool", cfg["color"]))
    obj.data.materials.append(_material("wear_belt_leather", cfg["belt_color"]))
    for poly, is_belt in zip(obj.data.polygons, belt_poly):
        poly.material_index = 1 if is_belt else 0

    # 6. pesi di gonna e cintura
    tree = KDTree(len(body.data.vertices))
    for i, v in enumerate(body_world):
        tree.insert(v, i)
    tree.balance()
    names = {g.index: g.name for g in body.vertex_groups}
    hips = obj.vertex_groups["B-hips"]
    for k, ring in enumerate(skirt_index):
        for vi in ring:
            src = body.data.vertices[tree.find(world @ obj.data.vertices[vi].co)[1]]
            share = cfg["skirt_hips"]
            hips.add([vi], share, "REPLACE")
            total = sum(g.weight for g in src.groups) or 1.0
            for g in src.groups:
                group = obj.vertex_groups[names[g.group]]
                w = (1 - share) * g.weight / total
                if group == hips:
                    hips.add([vi], share + w, "REPLACE")
                else:
                    group.add([vi], w, "REPLACE")
    for vi in belt_index:
        hips.add([vi], 0.6, "REPLACE")
        obj.vertex_groups["B-spine"].add([vi], 0.4, "REPLACE")

    mod = obj.modifiers.new("Armature", "ARMATURE")
    mod.object = bpy.data.objects["Armature"]
    obj.parent = body.parent
    obj.matrix_world = world
    tris = sum(len(p.vertices) - 2 for p in obj.data.polygons)
    print("WEAR tunic: %d triangoli, facce della cintura %d" % (tris, sum(p.material_index == 1 for p in obj.data.polygons)))
    return obj


def export(obj, item):
    folder = os.path.join(PROJECT, "assets", "items", "wear", OUTFIT)  # una cartella per outfit (docs/character.md)
    os.makedirs(folder, exist_ok=True)
    out = os.path.join(folder, "wear_%s_%s_male_model_v01.glb" % (item, OUTFIT))
    bpy.ops.object.select_all(action="DESELECT")
    armature = bpy.data.objects["Armature"]
    armature.select_set(True)
    obj.select_set(True)
    bpy.context.view_layer.objects.active = armature
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", use_selection=True, export_animations=False,
                              export_skins=True, export_yup=True)
    work = os.path.join(PROJECT, "art", "blender", "items", "wear", OUTFIT)
    os.makedirs(work, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(work, "wear_%s_base_v01.blend" % item), copy=True)
    print("WEAR %s → %s" % (item, out))


if __name__ == "__main__" and "--" in sys.argv:
    item = sys.argv[sys.argv.index("--") + 1]
    export({"tunic": build_tunic}[item](), item)
