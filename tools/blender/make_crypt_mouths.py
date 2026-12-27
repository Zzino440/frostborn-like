"""Gli ingressi delle cripte, uno per terra (docs/dungeon.md → «Gli ingressi»): forme in tools/blender/barrow_kit/mouths.py, con gli attrezzi del
kit dei tumuli. Niente texture nel .glb: i materiali si chiamano come i .tres che usano (crypt_stone, crypt_props, crypt_wood) e li collega
l'import. Dove ardono i fuochi e cosa ferma chi cammina lo dicono dei nodi vuoti dentro il modello, `Fire…` e `Solid…` (scala = raggio e
altezza): li legge CryptEntrance. Stampa i triangoli.

Uso (Blender headless):
  blender --background --factory-startup --python tools/blender/make_crypt_mouths.py -- <terra|all> [cartella]

Il davanti guarda -Y in Blender (+Z in Godot), l'origine è a terra, a metà della scala.
"""
import os
import sys

import bpy

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sys.dont_write_bytecode = True
from barrow_kit import core, mouths

args = sys.argv[sys.argv.index("--") + 1:]
out = args[1] if len(args) > 1 else "assets/environment/crypt"
for land in mouths.LANDS if args[0] == "all" else args[0].split(","):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    core.STATS.clear()
    made = mouths.build(land)
    for obj in bpy.context.scene.objects:
        kind = "crypt_" + obj.name.split("_")[0]
        obj.data.materials.append(bpy.data.materials.get(kind) or bpy.data.materials.new(kind))
        obj.data.color_attributes.active_color_name = "Color"        # senza, coi materiali l'export mette un bianco al suo posto
        obj.name = kind.removeprefix("crypt_").capitalize()
    for i, at in enumerate(made.fires):
        spot = bpy.data.objects.new(f"Fire{i + 1}", None)
        spot.location = at
        bpy.context.scene.collection.objects.link(spot)
    for i, (x, y, r, h) in enumerate(made.solids):
        spot = bpy.data.objects.new(f"Solid{i + 1}", None)
        spot.location, spot.scale = (x, y, made.hill(x, y) + h / 2), (r, r, h)
        bpy.context.scene.collection.objects.link(spot)
    os.makedirs(f"{out}/{land}", exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=f"{out}/{land}/crypt_mouth_{land}_model_v01.glb", export_format="GLB", export_apply=True, export_yup=True,
                              export_vertex_color="NAME", export_vertex_color_name="Color", export_all_vertex_colors=False, export_animations=False)
    for name, tris, _, size in core.STATS:
        print("STATS", name, tris, *size)
    print("STATS", land, "totale", sum(s[1] for s in core.STATS))
