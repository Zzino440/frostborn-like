"""Pezzi delle scene nelle stanze dei tumuli e delle cripte (docs/dungeon.md → «Le scene»): morti in posa e quello che hanno lasciato.
Stesse regole del kit comune (make_barrow_kit.py: colori dei vertici, assi, origini), in un file suo.
Uso: blender --background --factory-startup --python tools/blender/make_tale_kit.py -- <uscita.glb>
"""
import os
import sys

import bpy

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sys.dont_write_bytecode = True
from barrow_kit import core, dead, relics

out = sys.argv[sys.argv.index("--") + 1]
bpy.ops.wm.read_factory_settings(use_empty=True)
dead.build()
relics.build()
for name, tris, atlas, size in core.STATS:
    print("STATS", name, tris, "arredo" if atlas else "pietra", *size)
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_apply=True, export_materials="NONE", export_yup=True,
                          export_vertex_color="ACTIVE", export_all_vertex_colors=True, export_animations=False)
print("STATS totale", sum(s[1] for s in core.STATS), "pezzi", len(core.STATS))
