"""Kit dell'interno dei tumuli (docs/dungeon.md → «Il kit»): porta a due battenti, muri di massi e di roccia, terra e lastre vecchie,
colonne, arredi dei quattro tumuli, sala del re, trappole. Tutto fatto qui, senza modelli generati; i pezzi stanno in
tools/blender/barrow_kit/: `core` gli attrezzi, `doors` la porta, `shell` i muri a secco, `bedrock` la roccia, le lastre e i pilastri,
`works` ciò che serve al gioco, `props` gli arredi.
La pietra non ha UV: la trama la proietta lo shader (game/world/barrow/barrow_lit.gdshaderinc). Gli arredi hanno le UV
sull'atlante dipinto da tools/barrow_props_atlas.py: è da quello che il gioco capisce che materiale dare (BarrowKit.material_for).
Colori dei vertici:
  R = luce che arriva lì: giunti, angoli, sotto le cose (l'ombra d'angolo è cotta a raggi, 0 in fondo e 1 in faccia); quello che guarda in su
      resta chiaro (`Piece._crown`), tranne le cime dei muri, che si perdono nel buio ·
  G = tinta del blocco (uguale per tutta la superficie: nella pietra sposta anche la trama) ·
  B = quanto è terra; negli arredi, quanto è brace e fa luce da sé ·
  A = cosa fa quando sta fra la camera e il PG: 1 si abbassa (muri), 0,5 resta com'è (cose basse), 0,4 anche (sassi soli per terra: niente piede scuro), 0 sparisce (architravi).
Uso: blender --background --factory-startup --python tools/blender/make_barrow_kit.py -- <uscita.glb>
Assi di Blender: la faccia dei muri guarda -Y, cioè +Z in Godot; origine a terra, al centro della faccia. Stampa "STATS": nome,
triangoli, materiale, misure (x, y, z).
"""
import os
import sys

import bpy

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sys.dont_write_bytecode = True
from barrow_kit import bedrock, core, doors, props, shell, works

out = sys.argv[sys.argv.index("--") + 1]
bpy.ops.wm.read_factory_settings(use_empty=True)
core.LIGHT_TOPS = True
for part in (doors, shell, bedrock, works, props):
    part.build()
for name, tris, atlas, size in core.STATS:
    print("STATS", name, tris, "arredo" if atlas else "pietra", *size)
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_apply=True, export_materials="NONE", export_yup=True,
                          export_vertex_color="ACTIVE", export_all_vertex_colors=True, export_animations=False)
print("STATS totale", sum(s[1] for s in core.STATS), "pezzi", len(core.STATS))
