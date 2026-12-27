"""Le due porte fra un tumulo e il mondo di fuori (docs/dungeon.md → «Entrare e uscire»): forme in tools/blender/barrow_kit/ways.py.
Stesse regole del kit comune (make_barrow_kit.py: colori dei vertici, assi, origini), in un file suo.
Uso: blender --background --factory-startup --python tools/blender/make_ways_kit.py -- assets/environment/barrow/barrow_ways_kit_model_v01.glb
"""
import os
import sys

import bpy

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sys.dont_write_bytecode = True
from barrow_kit import core, ways

out = sys.argv[sys.argv.index("--") + 1]
bpy.ops.wm.read_factory_settings(use_empty=True)
ways.build()
for name, tris, atlas, size in core.STATS:
    print("STATS", name, tris, "arredo" if atlas else "pietra", *size)
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_apply=True, export_materials="NONE", export_yup=True,
                          export_vertex_color="ACTIVE", export_all_vertex_colors=True, export_animations=False)
print("STATS totale", sum(s[1] for s in core.STATS), "pezzi", len(core.STATS))
