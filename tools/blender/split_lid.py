"""Divide un contenitore (baule) in cassa e coperchio per aprirlo in gioco.

blender.exe --background --factory-startup --python tools/blender/split_lid.py -- <in.glb> <out.glb> --cut 0.42

Taglia la mesh a quota `--cut` (m, dalla base): sotto = oggetto `Body`, sopra = oggetto `Lid`. I due tagli si chiudono
con il materiale `Interior` scuro: sulla cassa un vano profondo DEPTH con pareti di WALL, sul coperchio un tappo piatto. L'origine di `Lid` va sul bordo
posteriore del taglio (Blender +Y = dietro, glTF/Godot -Z): in Godot il coperchio si apre ruotando `Lid` attorno alla sua X.
Texture in JPEG come slim_model.py.
"""
import sys

import bmesh
import bpy
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:]
src, out = argv[0], argv[1]
cut = float(argv[argv.index("--cut") + 1]) if "--cut" in argv else 0.42
WALL = 0.09                            ## dal contorno del taglio (fasce e serratura sporgono ~5 cm dalle pareti)
DEPTH = 0.30                           ## profondità del vano sotto il taglio

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
body = [o for o in bpy.data.objects if o.type == "MESH"][0]
bpy.ops.object.select_all(action="DESELECT")
body.select_set(True)
bpy.context.view_layer.objects.active = body
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

interior = bpy.data.materials.new("Interior")
interior.use_nodes = True
bsdf = next(n for n in interior.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
bsdf.inputs["Base Color"].default_value = (0.018, 0.011, 0.007, 1.0)
bsdf.inputs["Roughness"].default_value = 0.95

lid = body.copy()
lid.data = body.data.copy()
bpy.context.collection.objects.link(lid)
body.name, lid.name = "Body", "Lid"


def split(ob: bpy.types.Object, keep_above: bool) -> int:
    ob.data.materials.append(interior)
    slot = len(ob.data.materials) - 1
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    geom = bm.verts[:] + bm.edges[:] + bm.faces[:]
    res = bmesh.ops.bisect_plane(bm, geom=geom, plane_co=(0, 0, cut), plane_no=(0, 0, 1),
                                 clear_inner=keep_above, clear_outer=not keep_above)
    # Tappo = inviluppo convesso dei punti sul taglio (la sezione del baule è quasi un rettangolo): gli anelli del
    # taglio delle mesh di TRELLIS non sono semplici e holes_fill, triangle_fill ed edgeloop_fill non li chiudevano.
    pts = sorted({(round(v.co.x, 5), round(v.co.y, 5)) for v in bm.verts if abs(v.co.z - cut) < 1e-4})
    def cross(o, a, b):
        return (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])
    hull = []
    for seq in (pts, pts[::-1]):
        part = []
        for p in seq:
            while len(part) >= 2 and cross(part[-2], part[-1], p) <= 0:
                part.pop()
            part.append(p)
        hull += part[:-1]
    cap = [bm.verts.new((x, y, cut)) for x, y in hull]       # antiorario visto dall'alto: normale +Z
    if keep_above:
        bm.faces.new(cap[::-1]).material_index = slot        # tappo del coperchio: guarda in basso
    else:
        # Cassa: bordo largo WALL sul taglio, poi un vano rettangolare profondo DEPTH (aperto non si vede un ripiano
        # piatto). Rettangolo dal riquadro del contorno: inset_region su questo tappo non rientrava.
        x0, x1 = min(p[0] for p in hull) + WALL, max(p[0] for p in hull) - WALL
        y0, y1 = min(p[1] for p in hull) + WALL, max(p[1] for p in hull) - WALL
        top = [bm.verts.new((x, y, cut)) for x, y in ((x0, y0), (x1, y0), (x1, y1), (x0, y1))]
        bot = [bm.verts.new((v.co.x, v.co.y, cut - DEPTH)) for v in top]
        ring = [bm.edges.new((cap[i], cap[(i + 1) % len(cap)])) for i in range(len(cap))]
        ring += [bm.edges.new((top[i], top[(i + 1) % 4])) for i in range(4)]
        bmesh.ops.triangle_fill(bm, use_beauty=True, use_dissolve=False, edges=ring)   # bordo con il buco
        for i in range(4):                                   # pareti del vano, rivolte verso l'interno
            bm.faces.new((top[i], top[(i + 1) % 4], bot[(i + 1) % 4], bot[i]))
        bm.faces.new(bot)                                    # fondo, verso l'alto
        for f in bm.faces:
            if all(abs(v.co.z - cut) < 1e-4 or abs(v.co.z - (cut - DEPTH)) < 1e-4 for v in f.verts) \
                    and any(v in set(cap) | set(top) | set(bot) for v in f.verts):
                f.material_index = slot
        for f in bm.faces:                                   # bordo: triangle_fill non garantisce il verso
            if f.material_index == slot and all(abs(v.co.z - cut) < 1e-4 for v in f.verts) and f.normal.z < 0:
                f.normal_flip()
    filled = bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if f.material_index == slot])["faces"]
    bm.to_mesh(ob.data)
    bm.free()
    return len(filled)


fb = split(body, keep_above=False)
fl = split(lid, keep_above=True)

# Perno del coperchio: bordo posteriore del taglio, al centro in larghezza.
back = max(v.co.y for v in lid.data.vertices if abs(v.co.z - cut) < 0.02)
pivot = Vector((0.0, back, cut))
lid.data.transform(__import__("mathutils").Matrix.Translation(-pivot))
lid.location = pivot

tris = sum(len(p.vertices) - 2 for o in (body, lid) for p in o.data.polygons)
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", use_selection=False, export_yup=True,
                          export_apply=True, export_extras=True, export_image_format="JPEG",
                          export_jpeg_quality=85)
print(f"LID cut={cut:.2f} pivot_y={back:.3f} fill_body={fb} fill_lid={fl} tris={tris}")
