"""I tumuli dei re sulla mappa del mondo (docs/world.md → «Mappa del mondo» → *Tumuli dei re*): forme in tools/blender/barrow_kit/mounds.py, con
gli attrezzi del kit dei tumuli. Niente texture nel .glb: i materiali si chiamano come i .tres che usano (mound_stone, mound_props, mound_air)
e li collega l'import. Stampa i triangoli. Cambiata una forma vanno rifatte le ombre sul plastico: tools/world_map_bake.sh.

Uso (Blender headless):
  blender --background --factory-startup --python tools/blender/make_king_mounds.py -- <re[,re]|all> [cartella]
"""
import os
import sys

import bpy

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sys.dont_write_bytecode = True
from barrow_kit import core, mounds

args = sys.argv[sys.argv.index("--") + 1:]
out = args[1] if len(args) > 1 else "assets/environment/ruins/barrow"
for king in mounds.KINGS if args[0] == "all" else args[0].split(","):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    core.STATS.clear()
    for obj in mounds.build(king):
        kind = "mound_" + obj.name.split("_")[0]
        obj.data.materials.append(bpy.data.materials.new(kind))
        obj.data.color_attributes.active_color_name = "Color"        # senza, coi materiali l'export mette un bianco al suo posto
        obj.name = kind.removeprefix("mound_").capitalize()
    os.makedirs(out, exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=f"{out}/ruin_barrow_{king}_model_v01.glb", export_format="GLB", export_apply=True, export_yup=True,
                              export_vertex_color="NAME", export_vertex_color_name="Color", export_all_vertex_colors=False, export_animations=False)
    for name, tris, _, size in core.STATS:
        print("STATS", name, tris, *size)
    print("STATS", king, "totale", sum(s[1] for s in core.STATS))
