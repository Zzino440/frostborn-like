# Oggetti d'ambiente da 3D Builds

Costruzioni e oggetti del mondo scolpiti in 3D Builds, senza crediti. Provato il 2026-12-25 in due modi:
- **costruzioni**, fatte di pezzi riusati: vedetta e riparo dei predoni (15 pezzi, un atlante, una mesh per luogo), passi qui sotto;
- **oggetti singoli**, con la texture tutta loro: incudine e ceppo della quercia → «Oggetti singoli».

**Mai armi**, nemmeno finte o stilizzate: 3D Builds non le fa. Per quelle ci sono `asset-3d` (TRELLIS.2) o Meshy.

`S` = cartella di lavoro fuori dal progetto, `B` = Blender `--background --factory-startup --python`. Artefatto, costruttore `cad` e somma da controllare: `tools/wear_3dbuilds/README.md`, sezione 1, punto 2.

1. **Pezzi e montaggio**: `python tools/props_3dbuilds/gen_timber.py S/<cosa> <lookout|shelter>` scrive `project/*.part.txt`, `main.asm.txt` e `kit.json`. Una cosa nuova = una funzione come `lookout()` in fondo al file, coi pezzi che ci sono già.
2. **Artefatto**: `cad S/<cosa>/project --picture look.png` (~20 s), poi `publish_files`. Un artefatto nuovo per ogni cosa.
3. **Sculture**: `cad S/parti/project --manifest new --only <pezzo>.part.txt --stl S/<pezzo>.stl`, con in `S/parti/project` **solo** i pezzi, senza `main.asm.txt`. `kit.json` di ogni cosa va in `S` come `kit_<cosa>.json`.
4. **Pezzi leggeri e cottura**: `B kit.py -- low S` (55 s).
5. **Texture**: `python tools/props_3dbuilds/paint.py S <uscita senza estensione>` (9 s).
6. **Modello**: `B kit.py -- mount S S/kit_<cosa>.json <out.glb> <nome del materiale>`.
7. **In Godot**: due import, poi nel `.glb.import` il materiale esterno (`_subresources/materials/<nome>/use_external`), un `StandardMaterial3D` solo per tutte le cose del kit con `vertex_color_use_as_albedo`; texture compresse con le mipmap. La neve ci si posa da sola (`SnowSkin`).
8. **Foto in gioco** a coperto, tramonto, notte e neve: `tools/godot/style_shot.gd -- --place= --atmosphere= --at=<nodo> --seed=`.

## Oggetti singoli
Stessi passi, tre file diversi (incudine 550 tris, ceppo 509, texture 512; il ceppo in gioco dal 2026-12-31 è quello di `tools/trees/oak.py`):
1. `gen_single.py S/<cosa> <cosa>` al posto di `gen_timber.py`: i pezzi e in `kit.json` le celle dell'atlante (`pieces`), i segni che servono alla mesh e alla pittura (`marks`) e i pezzi da cuocere sopra un altro senza farne geometria (`over`: i cerchi di ferro del ceppo).
2. Le sculture escono dalla stessa cartella (`--only`), poi `B kit.py -- low S/<cosa>`: `kit.json` con `pieces` prende le mesh da `low_single.py`, **fatte a mano ad anelli** appoggiati alla scultura coi raggi. Per Blender vanno copiati **tutti e due** (`kit.py` e `low_single.py`).
3. `paint_single.py S/<cosa> <uscita>` dipinge dalla posizione nella scultura, coi pennelli di `brush.py` (gli stessi di `paint.py`); con del ferro scrive anche `_orm`.
4. `mount`, poi in Godot come sopra. Icona: `B textured.py -- <glb> <albedo> <normal> <orm o -> <out.glb>` mette le texture nel modello, poi `render_icon.py --prop`.

## Problemi noti
- Riduzione e UV automatiche su un oggetto piccolo: isole minuscole, metà texture sprecata, bordi molli. Una mesh ad anelli costa mezz'ora e meno triangoli.
- Buchi neri nella cottura sui rilievi alti (cerchi, ribattini): raggio troppo corto, `REACH` in `kit.py`.
- **Colori**: col cielo coperto la luce d'ambiente è azzurra. Un legno con rosso/blu 1,1 esce blu, 1,4 esce grigio, 1,7–1,9 esce bruno: si dipinge più caldo e più scuro di come sembra in Blender (`GRADE` in `paint.py`). Per un modello già fatto basta un materiale esterno con la tinta (`ruin_palisade_base_material.tres`).
- `--only` su un pezzo che il montaggio allunga dà «The assembly resizes or mirrors that part»: per questo le sculture escono da una cartella senza montaggio.
- Blender non apre uno script in un percorso con spazi: copiarlo nella cartella di lavoro. `python` è un `.bat`: niente argomenti con spazi, percorsi relativi al progetto.
- Una superficie non taglia una scultura: per i tagli `cut(slab(...))` dentro `sculpt`.
