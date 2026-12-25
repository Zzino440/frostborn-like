---
name: asset-texture
description: Crea una texture tileabile del terreno (erba, terra, sottobosco, sentiero, fango, neve, pietra…) con ComfyUI/FLUX.2 Klein: genera i candidati, rende senza giunture quello scelto, ricava normal/roughness/height, la archivia e la impacchetta per Terrain3D, poi la prova nel playground di Godot. Usala quando l'utente dice "fammi la texture della terra", "nuovo terreno …", "texture del sottobosco", "materiale per il ground", "superficie tileabile", "aggiungi una texture al terreno", anche senza nominare la skill. Per oggetti singoli usa asset-concept.
---

# asset-texture

Flusso provato sull'erba (`ground_grass` base v01, 2026-12-08). Prefisso `ground`, cartella `environment/ground/<superficie>/`.

## 1. Capire cosa serve
**Superficie** (nome inglese minuscolo: `dirt`, `forest_floor`, `path`) e **variante** (default `base`).
Leggi `art/style-guide.md` → "Texture del terreno": se la superficie non è nella tabella, scrivi la frase (cosa c'è, colori, densità) e aggiungila alla tabella.
Se esistono già altre superfici approvate, tieni toni e scala coerenti (si fonderanno tra loro sul terreno).

## 2. Generare i candidati
1. `server_info` (comfy-mcp): `server.running` deve essere true; se no chiedi all'utente di avviare ComfyUI da Comfy Desktop e fermati.
2. Prompt = `TEXTURE_HEAD` + frase superficie + `STYLE_TEXTURE` (dalla style guide), in `art/_inbox/ground_<s>/prompt.txt`.
3. `python comfy/tools/prep.py t2i --prompt-file art/_inbox/ground_<s>/prompt.txt --prefix frostborn-like/ground_<s> --seed <nuovo> --batch 4`
4. `validate_workflow` su `comfy/workflows/klein4b_t2i.json` → `run_workflow` → `fetch_outputs(prompt_id, out_dir=comfy/output, inline_images=true)`.
5. Copia in inbox come `ground_<s>_<variante>_albedo_cand1..4.png`; aggiungi a `prompt.txt` seed, batch, workflow, prompt_id.
6. Anteprima ripetuta di tutti e 4 (2×2 ciascuno, in un'immagine) e mostrala (SendUserFile, render).
   Giudica sulla ripetizione: il candidato migliore è il più **uniforme**. Chiazze chiare o ciuffi grandi, ripetuti, diventano bande e motivi.
   Chiedi quale tenere.

## 3. Togliere le giunture
1. `python comfy/tools/tile.py make <candN> art/_inbox/ground_<s>/ground_<s>_<variante>_albedo_v01.png` (`--band 200` default).
2. `python comfy/tools/tile.py preview <..._albedo_v01.png> <_preview_tiling_3x3.png>` e controlla (anche un ritaglio a piena risoluzione sull'angolo tra 4 copie).

## 4. Mappe
`python comfy/tools/pbr.py <..._albedo_v01.png>` → `_height`, `_normal` (OpenGL/Y+), `_roughness` accanto all'albedo.
Default `--strength 3.0` (rilievo), `--rough 0.85` (opaco; superfici bagnate/pietra liscia: più basso).
Mostra albedo ripetuta 3×3 + le 4 mappe affiancate e chiedi l'approvazione. **Non approvare senza ok esplicito.**

## 5. Approvare
1. `art/concept/environment/ground/<s>/`: candidato scelto come `ground_<s>_<variante>_concept_vNN.png`, le 4 mappe `ground_<s>_<variante>_<mappa>_vNN.png`, e `ground_<s>_<variante>_concept_vNN.txt` con prompt.txt + `candidato scelto`, `file: comfy/output/<prompt_id 8>_<NNN>.png` (candN = `_00(N-1)`), comandi e parametri di tile/pbr.
2. `python comfy/tools/pbr.py art/concept/.../ground_<s>_<variante>_albedo_vNN.png --pack-dir assets/environment/ground/<s>` → in `assets/` `_albedo_height_vNN.png` e `_normal_roughness_vNN.png` (RGBA per Terrain3D).
3. Riga in `art/catalog.md`: `ground_<s> | environment/ground/<s> | <variante> | vNN | texture vNN (albedo/normal/roughness/height) | n/a | completo`.
4. Svuota l'inbox: `Get-ChildItem -LiteralPath <dir> -File | Remove-Item`, poi la cartella.

## 6. Godot
1. Fai creare i `.png.import`: `"<Godot console exe>" --headless --path . --import` (percorso in CLAUDE.md).
2. Nei due `.png.import` imposta `compress/mode=2`, `mipmaps/generate=true`, `compress/normal_map=2`, `detect_3d/compress_to=0`, poi rilancia `--import`.
3. Aggiungi un `Terrain3DTextureAsset` in `game/world/terrain/terrain_assets.tres` (`name`, `albedo_texture`, `normal_texture`, `uv_scale = 0.25` ≈ 4 m per ripetizione; stessa scala delle altre superfici).
4. Verifica con uno screenshot: script temporaneo `extends SceneTree` nella radice che fa `change_scene_to_file` della scena, attende ~240 frame, salva `get_root().get_texture().get_image()` nello scratchpad; lancialo con `--path . --resolution 1280x720 -s res://_shot_tmp.gd`, poi cancellalo (con il suo `.uid`). Fuori dalle regioni il terreno mostra solo la texture con id 0: per vedere la nuova **sopra l'erba** lo script, solo in memoria (non salva nulla), crea le 4 regioni attorno all'origine (`t.data.add_region_blankp(Vector3(±1, 0, ±1))`), dipinge un sentiero con `t.data.set_control_base_id(Vector3(x, 0, z), <id>)` su x da -30 a 30 e larghezza 5 m (ondulato con un seno) e chiama `t.data.update_maps()`; poi screenshot vicino (camera `distance` 14) e lontano (28). Stampa anche `Engine.get_frames_per_second()` dopo ~400 frame (~120 su PC). I bordi del sentiero escono a gradini perché lo script cambia solo l'id base: col pennello dell'editor la fusione è morbida.
5. Mostra lo screenshot e aggiorna "Stato del lavoro" in CLAUDE.md. Per giudicare scala e ripetizione all'altezza del personaggio, l'utente può camminarci sopra in `playground/sandbox/sandbox.tscn` (F6): usa lo stesso `game/world/terrain/terrain_assets.tres` e gli stessi dati, non serve aggiungere nulla.

## Superfici che non sono terreno (tumuli)
Metallo fuso, ghiaccio, acqua dei dungeon non passano da Terrain3D: sono negli shader di `game/world/barrow/`. Provato sul metallo (2026-12-24):
1. Passi 1–2 come sopra, prefisso `barrow_<s>`, con la testa di «Superfici dei tumuli» (`art/style-guide.md`). Prima guarda in gioco se quella che c'è basta: il ghiaccio generato non è servito.
2. Scarta i candidati con un disegno riconoscibile (stelle di vene, un centro): torna a ogni ripetizione. Vince quello con zolle di misure diverse.
3. Niente albedo e niente mappe PBR: allo shader servono **maschere** in un'immagine sola a 512 px, ripetibile. Per il metallo `python -I tools/barrow_melt_tex.py <cand> <uscita.png>` (R crosta, G nuvole, B scorie; cuce i bordi lungo il taglio dove si somigliano, meglio di `tile.py` quando ci sono pezzi grandi). I colori li dà lo shader.
4. Provala nella stanza vera: `tools/godot/barrow_shot.gd` (uso in testa al file, `--after=60`).

## Problemi noti
- **Neve** (2026-12-22): non è una texture della lista, è uno strato dello shader (`docs/world.md` → «Neve»). Da una texture di neve approvata, `comfy/tools/snow_maps.py` ricava cumuli (`ground_drift`) e grana (`ground_snow_base_detail`).
- **Texture sostituita o aggiunta**: aggiornare anche il suo colore medio **lineare** nella chiamata `lay(…)` di `terrain_light.gdshader` (per la terra è `DIRT_MEAN`) e in `GROUND_MEAN` di `ground_cover.gd`: lo shader ci attenua il contrasto, e un valore vecchio tinge il suolo.
- **Texture nuova che nel gioco non si vede** (nell'editor sì): in gioco il terreno usa `game/world/terrain/terrain_light.gdshader`, che legge solo le texture 0–4 (una chiamata `lay(…)` ciascuna nel fragment; i pesi li prepara `GroundMaps`, quattro canali più la roccia per differenza). Per una sesta servono un altro canale e un'altra chiamata, poi rimisurare sul telefono (skill `prestazioni-telefono`); regole in `docs/world.md` → «Shader del terreno nel gioco».
- Klein Edit **non** toglie le giunture (la linea resta e i colori si spostano a bande): usare `tile.py`.
- `tile.py` sfuma la croce centrale: va bene per superfici uniformi; con elementi grandi (pietre grosse, radici) può mostrare doppi contorni → scegliere un candidato più fine o rigenerare.
- Normal map importata con `compress/normal_map` attivo → Godot la comprime in RG e la roughness nell'alfa si perde: tenerlo a 2 (disattivato).
- Terrain3D: gli `assets` devono stare in un file `.tres` separato, non come sub_resource della scena, altrimenti non si caricano (terreno a scacchi grigi e warning `free_editor_textures requires Assets be saved to a file`).
- Terrain3D: regioni da 256 m. Se le regioni non coprono tutta l'area dipinta (es. solo (0,0) e (-1,-1)), il sentiero si interrompe dove finisce la regione e lì ricompare lo sfondo: creare tutte e 4 le regioni attorno all'origine.
- Terrain3D: nel `.tres` degli asset ogni texture dopo la prima ha `id = N` esplicito, nello stesso ordine della lista.
- Terrain3D: tutte le texture della lista devono avere stessa dimensione e stesso formato di import (1024², VRAM, mipmap).
- `PIL.ImageFilter.GaussianBlur` non accetta immagini float (mode F): `pbr.py` sfoca via FFT, che gira anche sui bordi.
- Bash: `python -c` su più righe va in errore nel wrapper; usare un heredoc `python - <<'EOF'`.
- `pbr.py --pack-dir` non crea la cartella: per una superficie nuova `mkdir -p assets/environment/ground/<s>` prima (2026-12-17).
- Klein fa le pietre grigie tendenti all'azzurro (ghiaia e roccia, 2026-12-18). Se l'utente le vuole più neutre: dopo `tile.py`, desaturare l'albedo verso la luminanza (×0,35 della crominanza) e moltiplicare per (1,04; 1,0; 0,93), poi rifare `pbr.py`; annotarlo nel `.txt` (esempio: `ground_rock_base_concept_v01.txt`).
- `Remove-Item` con wildcard nel path è bloccato: usa la forma con `Get-ChildItem -LiteralPath`.

Se qualcosa va in errore e trovi la soluzione, aggiorna questa sezione (vedi CLAUDE.md, regola di auto-aggiornamento).
