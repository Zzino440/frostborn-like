"""Cristalli di minerale dei giacimenti: un gruppetto (spunta dalla cavità di un punto `Ore`) e una scheggia (spunta dal solco della vena).

Uso: blender.exe --background --factory-startup --python tools/blender/make_ore_lump.py -- <cartella_out>
Scrive rock_ore_lump_base_model_vNN.obj e rock_ore_vein_base_model_vNN.obj (Y in alto, unità del modello della roccia,
senza materiale né UV: colore e patina li dà ore_crystal.gdshader in Godot, la patina sale dalla base, y < 0).
Origine = punto `Ore` (a metà cavità: fondo a -3,6 cm, bordo a +3,6 cm). Blocchi tozzi (cubi deformati e ruotati a caso) appoggiati
sul fondo della cavità, cime all'altezza del bordo o poco sotto. Asse X lungo la vena. Faccette piatte.
v01 (lente liscia + gobba) superata: sembrava appoggiata sopra la roccia; prismi a punta scartati: sembravano spine.
"""
import bpy, sys, random, os, math
from mathutils import Vector, Matrix

out = sys.argv[sys.argv.index("--") + 1:][0]
VER = "v02"
bpy.ops.wm.read_factory_settings(use_empty=True)
random.seed(7)


def block(center, size, squash):
    """Cristallo tozzo: cubo deformato e ruotato a caso (pepita / cristallo cubico), centro nel sistema Z in alto."""
    bpy.ops.mesh.primitive_cube_add(size=size)
    g = bpy.context.active_object
    for v in g.data.vertices:
        v.co *= random.uniform(0.85, 1.15)
    g.scale = squash
    g.rotation_euler = (random.uniform(0, math.tau), random.uniform(0, math.tau), random.uniform(0, math.tau))
    g.location = center
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    return g


def export(objs, name):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    o = bpy.context.active_object
    for p in o.data.polygons:
        p.use_smooth = False
    path = os.path.join(out, f"rock_ore_{name}_base_model_{VER}.obj")
    bpy.ops.wm.obj_export(filepath=path, export_selected_objects=True, export_materials=False,
                          export_uv=False, export_normals=True, forward_axis="NEGATIVE_Z", up_axis="Y")
    print("OBJ", path, "tris", sum(len(p.vertices) - 2 for p in o.data.polygons))
    bpy.data.objects.remove(o)


# gruppetto: un blocco grande, altri più piccoli attorno, appoggiati sul fondo della cavità (-3,6 cm),
# le cime all'altezza del bordo o poco sotto; allungato lungo la vena (X)
lump = [block(Vector((0.0, 0.0, -0.012)), 0.065, (1.2, 1.0, 0.85))]
for k in range(7):
    a = k / 7 * math.tau + random.uniform(-0.35, 0.35)
    r = random.uniform(0.03, 0.062)
    sz = random.uniform(0.028, 0.048)
    lump.append(block(Vector((math.cos(a) * r * 1.2, math.sin(a) * r * 0.85, -0.036 + sz * random.uniform(0.25, 0.55))),
                      sz, (1.0, random.uniform(0.7, 1.0), random.uniform(0.6, 1.0))))
export(lump, "lump")
# scheggia del solco: due blocchetti bassi lungo la vena
vein = [block(Vector((-0.018, 0.0, -0.022)), 0.03, (1.3, 0.8, 0.7)), block(Vector((0.02, 0.004, -0.024)), 0.024, (1.2, 0.9, 0.7))]
export(vein, "vein")
