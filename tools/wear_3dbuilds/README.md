# Vestiti da 3D Builds al gioco: comandi e script

Forma disegnata nell'artefatto «3D Builds» di Claude (niente crediti Tripo o Meshy), poi ridotta, dipinta, pesata e provata
in locale. Qui i comandi e che cosa fa ogni script. Quando usarli, che cosa chiedere all'utente, pezzi da riusare e problemi
noti: skill `asset-outfit` → `references/3dbuilds.md`. Primo lavoro: il cacciatore (`art/wear_bases/hunter/`, 2026-12-23).

Comandi da Bash, dalla radice del progetto; `<B>` = Blender, `<G>` = Godot console (percorsi in `CLAUDE.md`).

## 1. Forma

1. **Misure del corpo** (millimetri, T-pose). Per il corpo v10 ci sono già in `art/wear_bases/hunter/sculpt/`; per un altro:
   `<B> --background --factory-startup --python tools/wear_3dbuilds/export_body.py -- <corpo.glb> <cartella> tools/blender/wear_rules.py`
   scrive `body.stl` e `body.json`. `python tools/wear_3dbuilds/sec.py <body.stl> <body.json>` stampa le misure fetta per
   fetta: da lì le tabelle in testa a `gen_hunter.py`.
2. **Artefatto**: `create_from_type` col tipo «3D Builds» (`list_types`; istruzioni in `describe_type`). Il costruttore sta
   nei file dell'artefatto, `artifact-type/` (`read_file`): si copia in una cartella di lavoro fuori dal progetto. Vuole Node.
3. **Capi**: li scrive un generatore. Base: `gen_hunter.py` (sezioni del corpo più il margine, poi pieghe, bordi e tagli).
   Outfit: `gen_hunter_leather.py` (sezioni dalla base, capi ridisegnati).
4. **Costruzione**: `bash tools/wear_3dbuilds/build.sh <cartella di lavoro> [gen_<outfit>.py]` (~2 min; senza secondo argomento la
   base) → foto `look.png`, punti del corpo scoperti e bordi aperti (tutti a 0), un STL per pezzo. Un outfit scrive anche
   `low.json` (pezzi piccoli) e `lines.json` (linee del taglio, in mm).
5. **Approvazione**: i file di `project/` nell'artefatto (`publish_files`), l'utente guarda lì. Approvata la forma, gli STL
   vanno in `art/wear_bases/<base>/sculpt/`; quelli di un outfit, coi due `.json`, in `<base>/<outfit>/sculpt/`.

## 2. Base: dagli STL ai capi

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

## 3. Outfit sopra una base: dagli STL ai capi

Tre file, copiati da quelli di pelle (`<outfit>` = `hunter_leather`), con lo stesso nome in fondo:

| File | Cosa contiene |
|---|---|
| `gen_<outfit>.py` | la forma (sezione 1): un blocco per capo, i pezzi piccoli (`LOW`), le linee del taglio |
| `outfit_<outfit>.py` | la ricetta: `ID` (nome nel viewer), cartelle `SCULPT`, `BODY`, `WORK`; `ITEMS` = capi (slot, `hides`, guida dei triangoli, pezzi); `PIECES` = pezzi (triangoli, come si aprono, chi li copre, da chi prendono i pesi; ogni chiave è spiegata lì); `TEST` = chi non deve bucare chi |
| `paint_<outfit>.py` | il colore: `WORK`, `SCULPT`, `ITEMS`, tinte `TINT`, una funzione per capo |

`bash tools/wear_3dbuilds/outfit.sh <outfit> [low|uv|weights|test|bake|paint|export]`, dal passo indicato in poi (~10 min in
tutto, in background; da `paint` ~5). La prova nei gesti viene prima del colore: si guarda subito `prova.png` e, se un capo si
buca, ci si ferma lì, perché cambiata la forma rilievo e colore sono da rifare. Escono in `WORK`
(`art/blender/items/wear/<outfit>/`, solo in locale):

- `low` (~70 s) → `low.blend`: i pezzi grandi ridotti, i piccoli rifatti da `low.json`;
- `uv` (~40 s) → `uv.png` e le UV in `low.blend`: una texture per capo con tutti i suoi pezzi;
- `weights` (~6 s) → `work.blend`;
- `test` (~20 s) → `prova.png`: 10 gesti, il momento peggiore di ognuno;
- `bake` (~2 min, un processo per capo) → `maps_<capo>.npz`;
- `paint` (~3,5 min, un processo per capo) → `tex/<capo>_color.jpg`, `_orm.jpg`, `_normal.png`;
- `export` (~70 s) → `glb/` (capi interi), `glb/cut/` (tagliati come in gioco), `WEAR` sul corpo v10, candidati nel viewer.

Un pezzo, un capo o un gesto solo:
- `<B> --background --factory-startup --python tools/wear_3dbuilds/outfit_low.py -- <outfit> <pezzo>,<pezzo>`, poi `outfit.sh <outfit> uv`;
- `python tools/wear_3dbuilds/paint_<outfit>.py [--bozza] <capo> …`, poi `outfit.sh <outfit> export`. Con `--bozza` un quarto dei
  pixel, circa un minuto, per provare le tinte: scrive sugli stessi file di `tex/`, quindi alla fine si rifà senza;
- `<B> --background --factory-startup --python tools/wear_3dbuilds/outfit_test.py -- <outfit> <gesto>,<gesto>`.

Vincoli di `outfit.sh`:
- legge i capi dal testo: in `ITEMS` ognuno sta su una riga che comincia con `"nome":dict(slot`;
- torso e gambe si chiamano `coat` e `trousers` (sono i due che taglia `split_wear.py`), e tra i pezzi ci dev'essere `trousers`
  (la gonna ne prende i pesi);
- `test` vuole le pose del gioco, solo in locale: si rifanno una volta con `poses.gd` (sezione 4).

## 4. Prove

- **Compenetrazioni in tutti i gesti** (base): `<G> --headless --path . --script tools/wear_3dbuilds/poses.gd -- art/blender/items/wear/hunter/poses`,
  poi `<B> --background --factory-startup --python tools/wear_3dbuilds/posetest.py`. Un outfit usa le stesse pose nel passo `test`.
- **Viewer**: `playground/character_viewer/character_viewer.tscn` (F6), outfit `hunterbase` o l'`ID` dell'outfit; screenshot da riga di
  comando nella skill, passo 7.
- **Video**: `tools/godot/godot_bg.sh --path . --script tools/wear_3dbuilds/film.gd -- <cartella esistente> <ID> res://playground/model_review/candidate_wear`
  (un PNG per fotogramma), poi `ffmpeg -framerate 24 -i <cartella>/f%04d.png -c:v libx264 -pix_fmt yuv420p prova.mp4`.

## 5. Gli script, e cosa si cambia

| File | Cosa fa | Base nuova | Outfit nuovo |
|---|---|---|---|
| `export_body.py`, `sec.py` | misure del corpo | solo per un corpo nuovo | — |
| `gen_hunter.py` | forma della base | copia | lo legge |
| `gen_hunter_leather.py` | forma dell'outfit di pelle | — | copia; su un'altra base, riga `G=` in testa |
| `pieces.py` | sezioni, sagome, rilievi e pezzi ripetuti (borsa, fibbia, cinghia, scaglie) dei generatori | — | un pezzo che torna uguale in due outfit va qui |
| `build.sh`, `ray.py`, `mesh.py` | costruzione, corpo scoperto, bordi aperti | cartella `SCULPT` in `build.sh` | — |
| `common.py` | funzioni comuni e, per la base, cartelle, pezzi, `ATLAS` (pezzi nella stessa texture e lato) | cartelle, pezzi, `ATLAS` | — |
| `run.sh`, `shell.py`, `pits.py`, `reduce.py`, `bake.py`, `export.py` | i passi della sezione 2 | nomi e `hides` in `run.sh`; `TARGET`, `need`, `ends` in `reduce.py` | — |
| `uv.py` | cuciture di casacca, maniche, braghe, stivali, guanti | misure in testa (fianchi, sprone, gambe, stivali) | le usa per i pezzi con `cut` `sleeves`, `trousers`, `boots`, `gloves` |
| `paint_hunter.py` | materiali (cuoio, lana, cuciture, sporco) e colore della base | copia: tinte e zone. Stesso taglio e altri colori: basta questo | ne usa i materiali |
| `weights.py` | pesi dalla pelle e della gonna | `share` (dove destra e sinistra si passano), `skirt` | `share` nella ricetta |
| `outfit.sh`, `outfit_low.py`, `outfit_uv.py`, `outfit_bake.py`, `outfit_weights.py`, `outfit_test.py`, `outfit_export.py` | i passi della sezione 3 | — | niente: leggono la ricetta |
| `outfit_hunter_leather.py`, `paint_hunter_leather.py` | ricetta e colore dell'outfit di pelle | — | copie |
| `to_godot.py` | candidati nel viewer (`playground/model_review/candidate_wear/`, fuori da git) | nomi e `hides` | niente |
| `poses.gd`, `posetest.py`, `film.gd` | pose del gioco, compenetrazioni, video | — | — |

Gli script `outfit_*.py` usano quelli della base (`reduce.py`, `uv.py`, `bake.py`, `weights.py`, `export.py`, `posetest.py`): se ne
cambi uno, rilancia anche `run.sh` e guarda che la base dia ancora `WEAR ok`.
