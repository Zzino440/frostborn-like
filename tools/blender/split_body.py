"""Divide il corpo da gioco in parti (una mesh per regione) ed esporta il .glb: i vestiti nascondono le parti che coprono.

Dentro Blender (dal vivo o in background) con il file del corpo aperto (scena con `Armature` e il corpo da gioco legato):

    exec(open(r"tools/blender/split_body.py").read())
    export_split(bpy.data.objects["char_body_base_male_v04_game"], r"…/char_body_base_male_model_v05.glb")

Da terminale:

    blender.exe --background art/blender/characters/char_body_base_male_v01.blend --python tools/blender/split_body.py -- char_body_base_male_v04_game v05

Ogni faccia va alla regione dell'osso con più peso sui suoi vertici (REGIONS), così i tagli cadono sulle articolazioni;
le mutande (materiale `char_underwear`) stanno tutte nel bacino. Prima di dividere le normali del corpo intero diventano
normali personalizzate: sui bordi tra le parti il corpo nudo resta senza cuciture. Le parti si chiamano `body_<regione>`
(destra e sinistra nello stesso oggetto); il gioco le cerca con questi nomi (docs/character.md → "Parti del corpo").
"""
import os
import sys

import bpy

PROJECT = os.environ.get("FROSTBORN_ROOT", r"Z:\Zzino\Projects\My Projects\frostborn-like")   # un worktree si indica qui

# regione → ossa (senza .L/.R) i cui vertici le appartengono
REGIONS = {
    "head": ("B-head", "B-jaw", "B-neck"),
    "torso": ("B-chest", "B-spine", "B-shoulder"),
    "pelvis": ("B-hips",),
    "upperarm": ("B-upperArm",),
    "forearm": ("B-forearm",),
    "hands": ("B-hand", "B-handProp", "B-thumb", "B-index", "B-middle", "B-ring", "B-pinky"),
    "thigh": ("B-thigh",),
    "shin": ("B-shin",),
    "feet": ("B-foot", "B-toe"),
}


def _region_of_bone(name):
    base = name.rsplit(".", 1)[0] if name.endswith((".L", ".R")) else name
    for region, prefixes in REGIONS.items():
        if any(base.startswith(p) for p in prefixes):
            return region
    raise ValueError("osso senza regione: " + name)


def face_regions(body):
    """Regione di ogni faccia: osso con più peso sommato sui vertici; mutande sempre nel bacino."""
    groups = {g.index: _region_of_bone(g.name) for g in body.vertex_groups}
    underwear = next((i for i, m in enumerate(body.data.materials) if m and m.name.startswith("char_underwear")), -1)
    result = []
    for poly in body.data.polygons:
        if poly.material_index == underwear:
            result.append("pelvis")
            continue
        weight = {}
        for vi in poly.vertices:
            for g in body.data.vertices[vi].groups:
                region = groups[g.group]
                weight[region] = weight.get(region, 0.0) + g.weight
        result.append(max(weight, key=weight.get))
    return result


def split(body):
    """Copie di `body` una per regione, con le normali del corpo intero. Restituisce gli oggetti nuovi."""
    from mathutils.kdtree import KDTree
    regions = face_regions(body)
    mesh = body.data
    tree = KDTree(len(mesh.vertices))
    for v in mesh.vertices:
        tree.insert(v.co, v.index)
    tree.balance()
    normals = [v.normal.copy() for v in mesh.vertices]
    parts = []
    for region in REGIONS:
        # le parti di un export precedente rimaste nel file prenderebbero il nome: le nuove uscivano `body_feet.001`
        # e il gioco, che le cerca come `body_<regione>`, non nascondeva più nulla sotto i vestiti (corpo v08)
        old = bpy.data.objects.get("body_" + region)
        if old is not None:
            old_mesh = old.data
            bpy.data.objects.remove(old)
            if old_mesh.users == 0:
                bpy.data.meshes.remove(old_mesh)
        part = body.copy()
        part.data = mesh.copy()
        part.name = part.data.name = "body_" + region
        assert part.name == "body_" + region, "nome occupato: %s" % part.name
        for collection in body.users_collection:
            collection.objects.link(part)
        import bmesh
        bm = bmesh.new()
        bm.from_mesh(part.data)
        bm.faces.ensure_lookup_table()
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if regions[f.index] != region], context="FACES")
        bm.to_mesh(part.data)
        bm.free()
        # le normali dei vertici di bordo vengono dal corpo intero, non dalla sola parte
        part.data.normals_split_custom_set_from_vertices([normals[tree.find(v.co)[1]] for v in part.data.vertices])
        # materiali non usati via (le mutande restano solo nel bacino)
        used = {p.material_index for p in part.data.polygons}
        for i in reversed(range(len(part.data.materials))):
            if i not in used:
                part.data.materials.pop(index=i)
        parts.append(part)
        print("PART %s: %d triangoli" % (part.name, sum(len(p.vertices) - 2 for p in part.data.polygons)))
    return parts


def export_split(body, out_path):
    """Divide `body` ed esporta `Armature` + parti in un .glb senza animazioni; le parti restano nella scena."""
    parts = split(body)
    body.hide_set(True)
    armature = bpy.data.objects["Armature"]
    bpy.ops.object.select_all(action="DESELECT")
    armature.select_set(True)
    for part in parts:
        part.select_set(True)
    bpy.context.view_layer.objects.active = armature
    bpy.ops.export_scene.gltf(filepath=out_path, export_format="GLB", use_selection=True, export_animations=False,
                              export_skins=True, export_yup=True)
    bpy.ops.object.select_all(action="DESELECT")
    print("BODY diviso in %d parti → %s" % (len(parts), out_path))
    return parts


if __name__ == "__main__" and "--" in sys.argv:
    source, version = sys.argv[sys.argv.index("--") + 1:][:2]
    export_split(bpy.data.objects[source], os.path.join(PROJECT, "assets", "characters", "human", "body",
                                                        "char_body_base_male_model_%s.glb" % version))
