"""Capo da TRELLIS.2 adattato al corpo da gioco e legato al suo scheletro (docs/character.md → "Vestiti").

Il capo arriva vuoto, "indossato" da un manichino invisibile con le braccia più basse della posa di riposo del corpo
(braccia in T). Passi:
1. scala e posizione: altezza dalle spalle all'orlo (`--top`, `--hem`), centrato sul busto;
2. inclinazione delle maniche misurata sul capo; il corpo si mette nella stessa posa (braccia giù di quell'angolo);
3. pesi dal corpo in posa: media dei vertici più vicini; sotto la cintura (`--waist`) parte del peso va al bacino e i
   pesi si levigano lungo la mesh, sennò la gonna si strappa tra le gambe nella corsa;
4. "sposa" inversa (inverse skinning): ogni vertice torna dove starebbe col corpo a riposo, cioè braccia in T;
5. distanza minima dalla pelle (`--clearance`) sulle parti coperte, così la pelle non buca il capo;
6. riduzione a `--tris` (UV e texture restano) ed export come gli altri vestiti.

    blender.exe --background art/blender/characters/char_body_base_male_v01.blend --python tools/blender/fit_wear.py --
        <grezzo.glb> <uscita.glb> --top 1.56 --hem 0.72 --waist 1.02 --tris 2000
"""
import argparse
import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree

PROJECT = r"Z:\Zzino\Projects\My Projects\frostborn-like"
BODY = "char_body_base_male_v04_game"
COVERED = {"torso", "upperarm", "forearm", "pelvis", "thigh"}
# per capo: regioni del corpo sotto il capo, fascia di altezze per centro e profondità
ITEMS = {
    "tunic": dict(covered=COVERED, band=(1.2, 1.4)),
    # braghe: TRELLIS le fa con i piedi nudi, quindi --hem 0 = suola e --top = bordo della vita
    "trousers": dict(covered={"pelvis", "thigh", "shin"}, band=(0.85, 1.0), squeeze=True, legs="shear"),
    # stivali: un paio rigido, --hem 0 = suola e --top = bordo del gambale; ogni stivale si sposta intero sulla sua gamba
    "boots": dict(covered={"feet", "shin"}, band=(0.15, 0.35), legs="shift"),
}


def cloth_mask(rgb, item):
    """Pixel della stoffa: per la tunica quelli col verde dominante (la cintura di cuoio resta), sennò tutti i non neri."""
    if item == "tunic":
        return (rgb[:, 1] >= rgb[:, 0]) & (rgb[:, 1] >= rgb[:, 2])
    return rgb.sum(1) > 0.05


def parse():
    p = argparse.ArgumentParser()
    p.add_argument("src")
    p.add_argument("out")
    p.add_argument("--name", default="wear_tunic_base")
    p.add_argument("--item", default="tunic", choices=sorted(ITEMS))
    p.add_argument("--top", type=float, default=1.56, help="altezza del colmo delle spalle (m)")
    p.add_argument("--hem", type=float, default=0.72, help="altezza dell'orlo (m)")
    p.add_argument("--waist", type=float, default=1.02, help="sotto questa altezza la gonna (pesi levigati)")
    p.add_argument("--hips", type=float, default=0.3, help="quota di peso del bacino nella gonna, all'orlo")
    p.add_argument("--clearance", type=float, default=0.012)
    p.add_argument("--tris", type=int, default=2000)
    p.add_argument("--lift", type=float, default=1.0,
                   help="schiarisce la stoffa (pixel col verde dominante) del colore base, in sRGB; la cintura resta")
    return p.parse_args(sys.argv[sys.argv.index("--") + 1:])


def fit(a):
    """Passi 1-5: il capo di TRELLIS nella posa di riposo del corpo, fuori dalla pelle, coi pesi (anche per bake_wear.py)."""
    body = bpy.data.objects[BODY]
    arm = bpy.data.objects["Armature"]
    split_body = {"__name__": "split_body"}
    exec(open(os.path.join(PROJECT, "tools", "blender", "split_body.py")).read(), split_body)
    regions = split_body["face_regions"](body)
    item = ITEMS[getattr(a, "item", "tunic")]
    covered = item["covered"]
    lo, hi = item["band"]

    # --- 1. import, un solo oggetto, scala e posizione ---------------------------------------------------------------
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=a.src)
    new = [o for o in bpy.data.objects if o not in before]
    meshes = [o for o in new if o.type == "MESH"]
    bpy.ops.object.select_all(action="DESELECT")
    for o in meshes:
        o.select_set(True)
    bpy.context.view_layer.objects.active = meshes[0]
    if len(meshes) > 1:
        bpy.ops.object.join()
    obj = bpy.context.view_layer.objects.active
    obj.parent = None
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    for o in new:
        if o != obj and o.name in bpy.data.objects:
            bpy.data.objects.remove(o)
    obj.name = obj.data.name = a.name
    me = obj.data
    # TRELLIS esporta i vertici divisi lungo le cuciture UV: senza saldarli, spingendo e pesando i pezzi si staccano
    # (crepe chiare su tutto il capo). Le UV stanno sugli angoli delle facce e restano.
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    bm.to_mesh(me)
    bm.free()
    # stoffa e cuoio: niente metallo (TRELLIS lo stima dalla texture e il capo usciva scuro e lucido)
    for mat in me.materials:
        bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
        for link in list(bsdf.inputs["Metallic"].links):
            mat.node_tree.links.remove(link)
        bsdf.inputs["Metallic"].default_value = 0.0
        # TRELLIS scurisce i colori del concept: la tunica verde dalla camera di gioco sembrava nera
        base = bsdf.inputs["Base Color"].links[0].from_node.image if a.lift != 1.0 else None
        if base is not None:
            import numpy as np
            px = np.array(base.pixels[:], dtype=np.float32).reshape(-1, 4)
            rgb = px[:, :3]
            cloth = cloth_mask(rgb, getattr(a, "item", "tunic"))
            rgb[cloth] = np.clip(rgb[cloth] * a.lift, 0.0, 1.0)
            base.pixels[:] = px.ravel()
            base.pack()
            print("FIT stoffa schiarita ×%.2f su %d%% dei pixel" % (a.lift, 100 * cloth.mean()))
    zs = [v.co.z for v in me.vertices]
    s = (a.top - a.hem) / (max(zs) - min(zs))
    torso = [v.co for v in me.vertices if abs(v.co.x) < 0.15 * (max(zs) - min(zs))]
    if lo < 1.0:  # braghe: centro sulla fascia dei fianchi (il cavallo è vuoto)
        torso = [v.co for v in me.vertices if lo < (v.co.z - min(zs)) * s + a.hem < hi]
    cx = sum(c.x for c in torso) / len(torso)
    cy = sum(c.y for c in torso) / len(torso)
    body_w = [body.matrix_world @ v.co for v in body.data.vertices]
    chest = [p for p in body_w if lo < p.z < hi and abs(p.x) < 0.2]
    by = sum(p.y for p in chest) / len(chest)
    for v in me.vertices:
        v.co = Vector(((v.co.x - cx) * s, (v.co.y - cy) * s + by, (v.co.z - min(zs)) * s + a.hem))
    # profondità: il manichino di TRELLIS è più piatto del nostro PG massiccio; si allarga avanti-dietro sul petto
    g_chest = [v.co.y for v in me.vertices if lo < v.co.z < hi and abs(v.co.x) < 0.15]
    b_chest = [p.y for p in chest]
    fy = (max(b_chest) - min(b_chest) + 2 * a.clearance) / max(1e-3, max(g_chest) - min(g_chest))
    if fy > 1 or item.get("squeeze"):
        for v in me.vertices:
            v.co.y = by + (v.co.y - by) * fy
    if item.get("squeeze"):
        # braghe: il manichino di TRELLIS le fa larghe una volta e mezza i nostri fianchi (sbuffo a 11 cm dalla pelle):
        # anche in larghezza si stringono sui fianchi del corpo
        g_hips = [v.co.x for v in me.vertices if lo < v.co.z < hi]
        b_hips = [p.x for p in body_w if lo < p.z < hi]
        fx = (max(b_hips) - min(b_hips) + 2 * a.clearance) / max(1e-3, max(g_hips) - min(g_hips))
        for v in me.vertices:
            v.co.x *= fx
        print("FIT larghezza ×%.2f" % fx)
    print("FIT profondità ×%.2f" % fy)

    # --- 2. inclinazione delle maniche -------------------------------------------------------------------------------
    angles = {}
    # braghe: niente maniche (le gambe si spostano sulle caviglie del corpo, sotto)
    for side, bone in (((1, "B-upperArm.L"), (-1, "B-upperArm.R")) if covered == COVERED else ()):
        sleeve = [v.co for v in me.vertices if v.co.x * side > 0.30]
        tip = max(sleeve, key=lambda c: c.x * side)
        tip_ring = [c for c in sleeve if c.x * side > tip.x * side - 0.06]
        tip_c = sum(tip_ring, Vector()) / len(tip_ring)
        # asse della manica: dal centro di un anello vicino alla spalla al centro dell'anello in punta. Conta anche
        # quanto va avanti: TRELLIS fa le maniche un po' in avanti e, correggendo solo l'angolo verso il basso,
        # il retro del braccio restava scoperto (bake_wear: fasce nere dietro ai polsini)
        root_ring = [c for c in sleeve if 0.32 < c.x * side < 0.38]
        root_c = sum(root_ring, Vector()) / len(root_ring)
        angles[bone] = (tip_c - root_c).normalized()
    if item.get("legs") == "shift":
        # stivali: ogni stivale si sposta intero (in pianta) finché il centro del gambale sta sul centro dello stinco
        for side in (1, -1):
            boot = [v for v in me.vertices if v.co.x * side > 0.0]
            g = [v.co for v in boot if lo < v.co.z < hi]
            b = [p for p in body_w if lo < p.z < hi and p.x * side > 0.0]
            if not g or not b:
                continue
            d = sum(b, Vector()) / len(b) - sum(g, Vector()) / len(g)
            d.z = 0.0
            for v in boot:
                v.co += d
            print("FIT stivale %s: spostato di x %+.3f y %+.3f" % ("sx" if side > 0 else "dx", d.x, d.y))
    if item.get("legs") == "shear":
        # gambe: TRELLIS le fa un po' più o meno aperte del corpo. Per lato, scorrimento orizzontale che cresce dal
        # cavallo (fermo) alla caviglia, dove il centro della gamba va sul centro della caviglia del corpo
        crotch = 0.80
        for side in (1, -1):
            leg = [v for v in me.vertices if v.co.x * side > 0.0 and v.co.z < crotch]
            ankle = [v.co for v in leg if 0.10 < v.co.z < 0.16]
            b_ankle = [p for p in body_w if 0.10 < p.z < 0.16 and p.x * side > 0.0]
            if not ankle or not b_ankle:
                continue
            d = sum(b_ankle, Vector()) / len(b_ankle) - sum(ankle, Vector()) / len(ankle)
            d.z = 0.0
            for v in leg:
                v.co += d * min(1.0, (crotch - v.co.z) / (crotch - 0.13))
            print("FIT gamba %s: caviglia spostata di x %+.3f y %+.3f" % ("sx" if side > 0 else "dx", d.x, d.y))
    print("FIT maniche: " + ", ".join("giù %.1f° avanti %.1f°" % (math.degrees(math.atan2(-d.z, abs(d.x))),
                                                                   math.degrees(math.atan2(-d.y, abs(d.x))))
                                      for d in angles.values()))

    # posa del corpo: braccia giù dello stesso angolo (rotazione attorno all'asse avanti, nello spazio dell'armatura)
    bpy.context.view_layer.objects.active = arm
    if arm.animation_data:
        arm.animation_data.action = None
    for pb in arm.pose.bones:
        pb.matrix_basis.identity()
    bpy.context.view_layer.update()
    a3 = arm.matrix_world.to_3x3().normalized()
    for bone, target in angles.items():
        pb = arm.pose.bones[bone]
        head = pb.head.copy()
        rest = (a3 @ (pb.tail - pb.head)).normalized()
        q = rest.rotation_difference(target).to_matrix()
        rot = Matrix.Translation(head) @ (a3.inverted() @ q @ a3).to_4x4() @ Matrix.Translation(-head)
        pb.matrix = rot @ pb.matrix
        bpy.context.view_layer.update()

    # --- 3. pesi dal corpo in posa -----------------------------------------------------------------------------------
    deps = bpy.context.evaluated_depsgraph_get()
    posed = body.evaluated_get(deps).to_mesh()
    posed_w = [body.matrix_world @ v.co for v in posed.vertices]
    body.evaluated_get(deps).to_mesh_clear()
    names = {g.index: g.name for g in body.vertex_groups}
    covered_verts = set()
    for poly, r in zip(body.data.polygons, regions):
        if r in covered:
            covered_verts.update(poly.vertices)
    tree = KDTree(len(posed_w))
    for i in covered_verts:
        tree.insert(posed_w[i], i)
    tree.balance()
    weights = []
    for v in me.vertices:
        acc = {}
        found = tree.find_n(v.co, 6)
        for _, i, dist in found:
            f = 1.0 / max(dist, 1e-4)
            for g in body.data.vertices[i].groups:
                acc[names[g.group]] = acc.get(names[g.group], 0.0) + g.weight * f
        tot = sum(acc.values()) or 1.0
        weights.append({k: w / tot for k, w in acc.items()})
    # gonna: quota del bacino che cresce verso l'orlo, poi levigatura sulla mesh
    for v, w in zip(me.vertices, weights):
        if v.co.z < a.waist:
            t = min(1.0, (a.waist - v.co.z) / max(a.waist - a.hem, 1e-3)) * a.hips
            for k in w:
                w[k] *= 1 - t
            w["B-hips"] = w.get("B-hips", 0.0) + t
    nbr = [[] for _ in me.vertices]
    for e in me.edges:
        i, j = e.vertices
        nbr[i].append(j)
        nbr[j].append(i)
    skirt = [v.index for v in me.vertices if v.co.z < a.waist + 0.03]
    for _ in range(8):
        new_w = {}
        for i in skirt:
            acc = {k: w * 0.5 for k, w in weights[i].items()}
            n = len(nbr[i]) or 1
            for j in nbr[i]:
                for k, w in weights[j].items():
                    acc[k] = acc.get(k, 0.0) + 0.5 * w / n
            new_w[i] = acc
        for i, w in new_w.items():
            weights[i] = w
    # al massimo 4 ossa per vertice (Godot), normalizzati
    for i, w in enumerate(weights):
        top = sorted(w.items(), key=lambda kv: -kv[1])[:4]
        tot = sum(x for _, x in top) or 1.0
        weights[i] = {k: x / tot for k, x in top}

    # --- 4. dalla posa del capo alla posa di riposo (inverse skinning) ------------------------------------------------
    aw = arm.matrix_world
    skin = {}
    for pb in arm.pose.bones:
        skin[pb.name] = aw @ pb.matrix @ pb.bone.matrix_local.inverted() @ aw.inverted()
    for v, w in zip(me.vertices, weights):
        m = Matrix(((0.0,) * 4,) * 4)
        for k, x in w.items():
            m = m + skin[k] * x
        v.co = m.inverted_safe() @ v.co
    for pb in arm.pose.bones:
        pb.matrix_basis.identity()
    bpy.context.view_layer.update()

    # --- 5. distanza minima dalla pelle (solo parti coperte) ---------------------------------------------------------
    polys = [p.vertices[:] for p, r in zip(body.data.polygons, regions) if r in covered or r == "head"]
    skin_tree = BVHTree.FromPolygons(body_w, polys)
    # spinta levigata sulla mesh (spingere solo i vertici dentro la pelle frastaglia orli e maniche), poi quella netta
    def pushes():
        out = []
        for v in me.vertices:
            hit, normal, _, _ = skin_tree.find_nearest(v.co)
            gap = (v.co - hit).dot(normal) if hit is not None else 1.0
            out.append(normal * (a.clearance - gap) if gap < a.clearance else Vector())
        return out
    d = pushes()
    for _ in range(6):
        d = [max([d[i]] + [d[j] for j in nbr[i]], key=lambda x: x.length) * 0.5 + d[i] * 0.5 for i in range(len(d))]
    for v, x in zip(me.vertices, d):
        v.co += x
    pushed = 0
    for v, x in zip(me.vertices, pushes()):
        if x.length:
            v.co += x
            pushed += 1
    print("FIT vertici spinti fuori dalla pelle: %d su %d" % (pushed, len(me.vertices)))

    return obj, weights


def main():
    a = parse()
    obj, weights = fit(a)
    me = obj.data
    arm = bpy.data.objects["Armature"]
    aw = arm.matrix_world
    # --- 6. pesi nei gruppi, riduzione, armatura ----------------------------------------------------------------------
    for i, w in enumerate(weights):
        for k, x in w.items():
            g = obj.vertex_groups.get(k) or obj.vertex_groups.new(name=k)
            g.add([i], x, "REPLACE")
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    now = sum(len(p.vertices) - 2 for p in me.polygons)
    if now > a.tris:
        dec = obj.modifiers.new("Decimate", "DECIMATE")
        dec.ratio = a.tris / now
        bpy.ops.object.modifier_apply(modifier="Decimate")
    for p in me.polygons:
        p.use_smooth = True
    obj.parent = arm
    obj.matrix_parent_inverse = aw.inverted()
    mod = obj.modifiers.new("Armature", "ARMATURE")
    mod.object = arm
    print("FIT %s: %d triangoli" % (a.name, sum(len(p.vertices) - 2 for p in me.polygons)))

    bpy.ops.object.select_all(action="DESELECT")
    arm.select_set(True)
    obj.select_set(True)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.export_scene.gltf(filepath=a.out, export_format="GLB", use_selection=True, export_animations=False,
                              export_skins=True, export_yup=True)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.splitext(a.out)[0] + ".blend", copy=True)
    print("FIT →", a.out)


if __name__ == "__main__":
    main()
