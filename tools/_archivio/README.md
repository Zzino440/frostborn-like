# Archivio degli script

Script dei capi non più usati dal flusso attuale (skill `asset-outfit`: outfit intero con Tripo, viste Klein, `wear_check.py`,
`finish_wear.py`). Spostati qui il 2026-12-16 col passaggio al corpo v09: erano dei metodi vecchi (guscio dal corpo con TRELLIS,
Meshy capo per capo, UltraTex, rifiniture del primo outfit `base`) o non li citava più nessuno. Sono tarati sul corpo v07.

Stessa struttura delle cartelle originali (`blender/`, `views/`, `meshy/`, radice di `tools/`). Non sono mantenuti: chi li
riprende li riporta al loro posto (i percorsi con cui si caricano a vicenda, es. `tools/blender/separate_legs.py`, sono quelli
vecchi) e li ritara sul corpo attuale. Come si usavano: `.claude/skills/asset-outfit/references/archivio/`.

Aggiunti il 2026-12-16 (pulizia generale):
- `blender/make_pine.py`: primo pino da script, superato da `make_pine_cards.py` e poi da `make_pine_boughs.py`.
- `blender/gauntlet_base.py`, `blender/armor_plates.py`, `blender/wear_recipes/`: metodo «mesh di base + ricetta» e pezzi
  rigidi del v07 (bracciali e spallacci `huscarl`). I pezzi rigidi del runekeeper sono stati fatti dal vivo in Blender, non con questi.
- `views/warp_upper.py`: schiacciava testa e spalle delle viste Klein fatte sul corpo v07; sul v09 non serve.
- `godot/shot_wear.gd`: screenshot dei capi del metodo vecchio, non lo citava più nessuno.
