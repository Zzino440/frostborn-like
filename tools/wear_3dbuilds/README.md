# Vestiti da 3D Builds al gioco

Forma disegnata nell'artefatto «3D Builds» di Claude (niente crediti Tripo o Meshy), poi ridotta, dipinta, pesata e provata
in locale. Fatto la prima volta il 2026-12-23 sul cacciatore (`art/wear_bases/hunter/`); cosa abbiamo imparato in
`docs/character.md` → «Outfit cacciatore: base da 3D Builds».

Comandi da Bash, dalla radice del progetto; `<B>` = Blender, `<G>` = Godot console (percorsi in `CLAUDE.md`).

## 1. Forma

1. **Misure del corpo** (millimetri, T-pose). Per il corpo v10 ci sono già in `art/wear_bases/hunter/sculpt/`; per un altro:
   `<B> --background --factory-startup --python tools/wear_3dbuilds/export_body.py -- <corpo.glb> <cartella> tools/blender/wear_rules.py`
   scrive `body.stl` e `body.json`. `python tools/wear_3dbuilds/sec.py <body.stl> <body.json>` stampa le misure fetta per
   fetta: da lì le tabelle in testa a `gen_hunter.py`.
2. **Artefatto**: `create_from_type` col tipo «3D Builds» (`list_types`; istruzioni in `describe_type`). Il costruttore sta
   nei file dell'artefatto, `artifact-type/` (`read_file`): si copia in una cartella di lavoro fuori dal progetto. Vuole Node.
3. **Capi**: li scrive `gen_hunter.py` (sezioni del corpo più il margine, poi pieghe, bordi e tagli). Outfit nuovo: una copia
   con altro nome, richiamata da `build.sh`.
4. **Costruzione**: `bash tools/wear_3dbuilds/build.sh <cartella di lavoro>` (~2 min) → foto `look.png`, punti del corpo
   scoperti e bordi aperti (tutti a 0), un STL per pezzo.
5. **Approvazione**: i file di `project/` nell'artefatto (`publish_files`), l'utente guarda lì. Approvata la forma, gli STL
   vanno in `art/wear_bases/<base>/sculpt/`.

## 2. Capo da gioco

`bash tools/wear_3dbuilds/run.sh [shell|reduce|uv|bake|paint|weights|export]`, dal passo indicato in poi (~6 min in tutto;
cambiato solo un colore, `run.sh paint` ~2 min):

- `shell`: tiene la superficie esterna più un piccolo risvolto;
- `reduce`: chiude i puntini affondati, riduce, raddrizza i triangoli ripiegati; tiene da parte la scultura pulita per `bake`;
- `uv`: cuciture dei pezzi dove le avrebbe il capo vero (fianchi, sprone, chiusura, sotto manica, interno gamba, palmo e
  dorso), apertura e disposizione. Dove il capo è una metà specchiata, destra e sinistra usano la stessa texture;
- `bake`: dalla scultura al capo, a lato doppio: rilievo, ombre, spigoli e cavità, distanza dai bordi, posizione in mm
  (`maps_<capo>.npz`);
- `paint`: `paint_hunter.py` (Python di sistema, niente Blender) dipinge cuoio, lana, toppe, orli e cuciture su quelle mappe
  → colore, ORM (alla metà del lato) e normal in `tex/`;
- `weights`: pesi dalla pelle del corpo v10, gonna dalle braghe che ha sotto;
- `export`: i 4 `.glb`, il taglio alle giunture, `WEAR` sul corpo v10 e i candidati nel viewer (outfit `hunterbase`).

Sugli stessi STL ridà gli stessi file, byte per byte. I capi interi (`glb/`) sono quelli da tenere in `art/wear_bases/<base>/`.

## 3. Prove

- **Compenetrazioni in tutti i gesti**: `<G> --headless --path . --script tools/wear_3dbuilds/poses.gd -- art/blender/items/wear/hunter/poses`,
  poi `<B> --background --factory-startup --python tools/wear_3dbuilds/posetest.py`.
- **Viewer**: `playground/character_viewer/character_viewer.tscn` (F6), outfit `hunterbase`.
- **Video**: `tools/godot/godot_bg.sh --path . --script tools/wear_3dbuilds/film.gd -- <cartella esistente> hunterbase res://playground/model_review/candidate_wear`
  (un PNG per fotogramma), poi `ffmpeg -framerate 24 -i <cartella>/f%04d.png -c:v libx264 -pix_fmt yuv420p prova.mp4`.

## Cosa si cambia per un outfit nuovo

| File | Cosa |
|---|---|
| `common.py` | cartelle, elenco dei pezzi, `ATLAS` (pezzi nella stessa texture e lato) |
| `reduce.py` | triangoli per pezzo (`TARGET`), zone da tenere fitte (`need`), ritocchi per le linee del gioco (`ends`) |
| `uv.py` | dove passano le cuciture |
| `paint_hunter.py` | copia con altro nome: tinte (`TINT`) e zone, una funzione per capo. Stesso taglio e altri colori: basta questo |
| `weights.py` | gonna: `share` (dove destra e sinistra si passano) e `skirt`; senza gonna non servono |
| `build.sh`, `run.sh`, `export.py`, `to_godot.py` | nome dell'outfit, corpo, `hides` |
