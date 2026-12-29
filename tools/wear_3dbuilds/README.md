# Vestiti da 3D Builds al gioco: comandi e script

Forma disegnata nell'artefatto «3D Builds» di Claude (niente crediti Tripo o Meshy), poi ridotta, dipinta, pesata e provata
in locale. Qui i comandi e che cosa fa ogni script. Quando usarli, che cosa chiedere all'utente, pezzi da riusare e problemi
noti: skill `asset-outfit` → `references/3dbuilds.md`. Fatti così, tutti in `art/wear_bases/hunter/`: la base del cacciatore, l'outfit
di pelle (`hunter_leather`) e quello dell'esploratore (`explorer`) il 2026-12-23, quelli del signore dei lupi (`wolf`), del veterano
(`bulwark`) e del corvo (`raven`) il 2026-12-24, quello dello jarl (`jarl`) il 2026-12-25, il cacciatore povero (`trapper`, in gioco `hunter`) il 2026-12-26.
Le vesti lunghe (il veggente, `seer`, 2026-12-28) hanno la forma da un'altra parte, `tools/sculpt/`, e qui solo pesi, prove ed export: sezione 3, «Outfit scolpito da script».

Comandi da Bash, dalla radice del progetto; `<B>` = Blender, `<G>` = Godot console (percorsi in `CLAUDE.md`).

## 1. Forma

1. **Misure del corpo** (millimetri, T-pose). Per il corpo v10 ci sono già in `art/wear_bases/hunter/sculpt/`; per un altro:
   `<B> --background --factory-startup --python tools/wear_3dbuilds/export_body.py -- <corpo.glb> <cartella> tools/blender/wear_rules.py`
   scrive `body.stl` e `body.json`. `python tools/wear_3dbuilds/sec.py <body.stl> <body.json>` stampa le misure fetta per
   fetta: da lì le tabelle in testa a `gen_hunter.py`.
2. **Artefatto**, uno nuovo per ogni outfit: `create_from_type` col tipo «3D Builds» (`list_types`; istruzioni in `describe_type`). Il
   costruttore sta nei file dell'artefatto, `artifact-type/` (`read_file`): si copia in una cartella di lavoro fuori dal progetto.
   Vuole Node. Accanto si scrive `cad.sum`, una riga: `<somma sha256>  artifact-type/cli.mjs`, con la somma che dà `describe_type`;
   se non torna `build.sh` si ferma, e il programma si riprende da lì, mai da altrove. Dal 2026-12-23 il costruttore è in più file:
   oltre a `cli.mjs` servono `check.mjs`, `kernel/partdown.md`, `physics/mujoco.txt` e la cartella `v3/` (`v2/` fino al 2026-12-24:
   `editor`, `server`, `wasm`, `kernel/{cad,worker,convert}.mjs`, `kernel/piece-1…5.txt`, `kernel/whole/whole.mjs`), un file da 4 MB per
   lettura. `cli-files.txt` ha somma, byte e percorso dei più grossi: `tr -d '\r' < artifact-type/cli-files.txt | awk 'NF==3{print $1"  "$3}' >
   somme.txt`, poi `sha256sum -c` sulle righe dei file scaricati. Può cambiare anche a lavoro aperto (2026-12-24, 2026-12-25): stessa strada,
   file dall'artefatto e somma di oggi; i pezzi scritti prima si costruiscono uguali.
3. **Capi**: li scrive un generatore. Base: `gen_hunter.py` (sezioni del corpo più il margine, poi pieghe, bordi e tagli).
   Outfit: `gen_hunter_leather.py`, `gen_explorer.py`, `gen_wolf.py`, `gen_bulwark.py` (sezioni dalla base, capi ridisegnati) e
   `gen_raven.py`, `gen_jarl.py`: stoffa e cuoio col costruttore, partendo dal veterano; il metallo fine (piume, piastre, trecce, nodi, bassorilievo) lo
   scrive `steel.py` come mesh chiuse, un milione di triangoli in ~4 s con gli spigoli netti sotto il millimetro.
4. **Costruzione**: `bash tools/wear_3dbuilds/build.sh <cartella di lavoro> [gen_<outfit>.py] [pezzo…]` (senza secondo argomento la
   base; ~50 s, l'esploratore ~4 min; poi rifà solo i pezzi cambiati) → un STL per pezzo, punti del corpo scoperti, bordi
   aperti e facce girate al contrario (tutti a 0), foto `look.png`. Un outfit scrive anche `low.json` (pezzi piccoli, bordi di pelo) e `lines.json` (linee del
   taglio, in mm). Ribattini e fibbie si posano sul pezzo già costruito: cambiato quello, si lancia due volte. Da vicino: `<B> --background --factory-startup --python tools/wear_3dbuilds/shot.py -- <body.stl> <out.png>
   "<cartella>[:pezzo+pezzo]" "giro,altezza,x,y,z,campo;…"` (~10 s).
5. **Approvazione**: i file di `project/` nell'artefatto (`publish_files`), l'utente guarda lì. Se il disegno intero supera il tetto
   dei passi (`too many steps`), si pubblica una copia di `project/` coi pezzi pesanti già costruiti: `<B> --background
   --factory-startup --python tools/wear_3dbuilds/lite.py -- <cartella di lavoro> <copia>/project <pezzo>:<triangoli>,…` (esploratore:
   pelo, ricami, trecce e cuciture; solo pezzi lisci: sugli spigoli vivi di un pezzo importato il visore disegna righe nere, ma non nello stile Realistic). Un invio porta al massimo 64 MB: il corvo (55) in due. Approvata la forma, gli STL vanno in `art/wear_bases/<base>/sculpt/`; quelli di un outfit, coi
   due `.json` e senza il pelo dei bordi, in `<base>/<outfit>/sculpt/`.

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
  → colore, ORM (alla metà del lato), normal e, per un capo che arde, l'emissione (`_glow`) in `tex/`;
- `weights`: pesi dalla pelle del corpo v10, gonna dalle braghe che ha sotto;
- `export`: i 4 `.glb`, il taglio alle giunture, `WEAR` sul corpo v10 e i candidati nel viewer (outfit `hunterbase`).

Sugli stessi STL ridà gli stessi file, byte per byte; quelli archiviati sono di prima che `uv.py` scegliesse tra tre aperture, quindi
oggi cambiano le UV e le texture, non la forma (`WEAR ok`, 2026-12-23). I capi interi (`glb/`) sono quelli da tenere in `art/wear_bases/<base>/`.

## 3. Outfit sopra una base: dagli STL ai capi

Tre file, copiati da quelli dell'outfit più vicino (`<outfit>` = `hunter_leather`, `explorer`, `wolf`, `bulwark`, `raven` o `jarl`), con lo stesso nome in fondo:

| File | Cosa contiene |
|---|---|
| `gen_<outfit>.py` | la forma (sezione 1): un blocco per capo, i pezzi piccoli (`LOW`), le linee del taglio |
| `outfit_<outfit>.py` | la ricetta: `ID` (nome nel viewer), cartelle `SCULPT`, `BODY`, `WORK`; `ITEMS` = capi (slot, `hides`, guida dei triangoli, pezzi); `PIECES` = pezzi (triangoli, come si aprono, chi li copre, da chi prendono i pesi; ogni chiave è spiegata lì); `FUR` = bordi di pelo e da quale pezzo nascono; `TEST` = chi non deve bucare chi |
| `paint_<outfit>.py` | il colore: `WORK`, `SCULPT`, `ITEMS`, tinte `TINT`, una funzione per capo |

`bash tools/wear_3dbuilds/outfit.sh <outfit> [low|uv|weights|test|bake|paint|export]`, dal passo indicato in poi (~6,4 min in tutto, da `paint` ~2,5 min, in background). I
passi divisi per capo ne fanno tre insieme: di più la memoria (32 GB) non li regge. La prova nei gesti viene prima del colore: si
guarda subito `prova.png` e, se un capo si buca, ci si ferma lì, perché cambiata la forma rilievo e colore sono da rifare. Escono in
`WORK` (`art/blender/items/wear/<outfit>/`, solo in locale; tempi dell'esploratore):

- `low` (~55 s) → `low.blend`: i pezzi grandi ridotti, i piccoli rifatti da `low.json`, i bordi di pelo a frange (`fur_cards.py`);
- `uv` (~30 s) → `uv.png` e le UV in `low.blend`: una texture per capo con tutti i suoi pezzi;
- `weights` (~3 s) → `work.blend`;
- `test` (~7 s) → `prova.png`: quattro gesti (corsa, piccone, capriola, seduto), il momento peggiore di ognuno; righe `SKIN`: ogni capo da solo, dove la pelle accesa lo buca;
- `bake` (~2,4 min) → `maps_<capo>.npz`;
- `paint` (~1,8 min, un processo per capo) → `tex/<capo>_color.jpg`, `_orm.jpg`, `_normal.png`;
- `export` (~45 s) → `glb/` (capi interi), `glb/cut/` (tagliati come in gioco), `WEAR` sul corpo v10, candidati nel viewer.

Un pezzo, un capo o un gesto solo:
- `<B> --background --factory-startup --python tools/wear_3dbuilds/outfit_low.py -- <outfit> <pezzo>,<pezzo>`, poi `outfit.sh <outfit> uv`;
  un capo intero: `outfit_low.py -- <outfit> <capo> +capo`, poi `outfit_low.py -- <outfit> unisci`;
- `<B> --background --factory-startup --python tools/wear_3dbuilds/outfit_piece.py -- <outfit> <capo> <pezzo>,<pezzo> <out.png>` (~25 s, dopo `uv`):
  cuoce solo quei pezzi, a mezza risoluzione, e ne salva la mappa. Da fare dopo aver cambiato una mesh leggera, prima di `bake`;
- `python tools/wear_3dbuilds/paint_<outfit>.py [--bozza] <capo> …`, poi `outfit.sh <outfit> export`. Con `--bozza` un quarto dei
  pixel, circa un minuto, per provare le tinte: scrive sugli stessi file di `tex/`, quindi alla fine si rifà senza;
- `<B> --background --factory-startup --python tools/wear_3dbuilds/outfit_test.py -- <outfit> <gesto>,<gesto>`;
- `<B> --background --factory-startup --python tools/wear_3dbuilds/outfit_skin.py -- <outfit> <capo> …` (~2 s).

**Outfit scolpito da script** (c'è `tools/sculpt/<outfit>.py`, come `seer`): forma, UV e colore escono insieme, quindi i passi sono `sculpt` (~50 s:
`tools/sculpt/build.py`, poi `outfit_sculpt.py` che ne fa `low.blend` e `tex/`), `weights`, `test`, `export` (~25 s in tutto). Nella ricetta la chiave `both` dà
gli stessi pesi alle due facce di una stoffa. Metodo e problemi: skill `asset-outfit` → `references/scolpito.md`.

**Fuori dal PC** (sessione cloud, Linux; provato il 2026-12-28): Python 3.13 con `pip install bpy==5.3.1 numpy scipy scikit-image xatlas pillow`, poi
`BLENDER=tools/blender/bpy_run.py GODOT=<eseguibile di Godot> bash tools/wear_3dbuilds/outfit.sh <outfit>`: `bpy_run.py` prende gli stessi argomenti di
`blender`. I file di Git LFS che servono si scaricano prima (`git lfs pull --include=…`): coi segnaposto l'import di Godot fallisce e li tocca.

Vincoli di `outfit.sh`:
- legge i capi dal testo: in `ITEMS` ognuno sta su una riga che comincia con `"nome":dict(slot`;
- torso e gambe si chiamano `coat` e `trousers` (sono i due che taglia `split_wear.py`), e tra i pezzi ci dev'essere `trousers`
  (la gonna ne prende i pesi);
- `test` vuole le pose del gioco, solo in locale: si rifanno una volta con `poses.gd` (sezione 4).

Rilanciato da zero sugli stessi STL ridà gli stessi file (esploratore, 2026-12-23). Fanno eccezione i guanti nel gioco: stessa forma e
stesse toppe, solo incastrate in modo diverso nella texture, perché erano stati ridotti prima dell'ultima modifica a `outfit_low.py`
(12 triangoli girati bastano a cambiare l'incastro).

## 4. Prove

- **Compenetrazioni in tutti i gesti** (base): `<G> --headless --path . --script tools/wear_3dbuilds/poses.gd -- art/blender/items/wear/hunter/poses`,
  poi `<B> --background --factory-startup --python tools/wear_3dbuilds/posetest.py`. Un outfit usa le stesse pose nel passo `test`.
- **Viewer**: `playground/character_viewer/character_viewer.tscn` (F6), outfit `hunterbase` o l'`ID` dell'outfit; screenshot da riga di
  comando nella skill, passo 7.
- **Da vicino, in un punto preciso di un gesto**: `pose_shots.gd` (stessa luce del gioco, inquadrature a scelta, ~15 s per sei foto; argomenti in testa al file). Se c'è una
  macchia, `<B> --background --factory-startup --python tools/wear_3dbuilds/outfit_ray.py -- <outfit> <gesto>@<frazione> <inquadratura> <px>,<py>` dice quale pezzo si vede in
  quel pixel, e se è il suo rovescio.
- **Video**: `tools/godot/godot_bg.sh --path . --script tools/wear_3dbuilds/film.gd -- <cartella esistente> <ID> res://playground/model_review/candidate_wear [gesto,gesto…]`
  (un PNG per fotogramma; coi gesti si divide fra più processi, ognuno con la sua cartella), poi `ffmpeg -framerate 24 -i <cartella>/f%04d.png -c:v libx264 -pix_fmt yuv420p prova.mp4`.

## 5. Gli script, e cosa si cambia

| File | Cosa fa | Base nuova | Outfit nuovo |
|---|---|---|---|
| `export_body.py`, `sec.py` | misure del corpo | solo per un corpo nuovo | — |
| `gen_hunter.py` | forma della base | copia | lo legge |
| `gen_hunter_leather.py`, `gen_explorer.py`, `gen_wolf.py`, `gen_bulwark.py`, `gen_raven.py`, `gen_jarl.py`, `gen_trapper.py` | forma degli outfit | — | copia del più vicino; su un'altra base, riga `G=` in testa |
| `pieces.py` | sezioni, sagome, rilievi e pezzi ripetuti (borsa, fibbia, cinghia, scaglie) dei generatori | — | un pezzo che torna uguale in due outfit va qui |
| `steel.py` | metallo scritto come mesh chiuse (solo numpy): lastre da una griglia, profili trascinati, piume con la versione da gioco, cordoni, trecce, nodi che si incrociano, borchie, bassorilievi | — | niente: lo richiama il generatore (`gen_raven.py`, `gen_jarl.py`) |
| `carve.py` | figure a tutto tondo: forme sfumate una nell'altra (uova, tubi, denti, solchi) chiuse in una mesh sola (solo numpy) | — | niente: lo richiama chi scolpisce (`drago.py`) |
| `drago.py` | testa di drago pronta (`pezzi(passo, apre, corna)`: testa, squame, corna, spine, denti, bocca, occhi, pupille), da posare a ogni misura su spalle, elmi, fibbie | — | si cambiano corna, apertura e scala; un altro animale si scrive accanto, stesso schema |
| `build.sh`, `mesh.py`, `cover.py`, `shot.py` | costruzione, bordi aperti e facce girate, corpo scoperto, foto | cartella `SCULPT` in `build.sh` | — |
| `lite.py` | pezzi pesanti già costruiti, per l'artefatto | — | — |
| `common.py` | funzioni comuni e, per la base, cartelle, pezzi, `ATLAS` (pezzi nella stessa texture e lato) | cartelle, pezzi, `ATLAS` | — |
| `run.sh`, `shell.py`, `pits.py`, `reduce.py`, `bake.py`, `export.py` | i passi della sezione 2 | nomi e `hides` in `run.sh`; `TARGET`, `need`, `ends` in `reduce.py` | — |
| `uv.py` | cuciture di casacca, maniche, braghe, stivali, guanti | misure in testa (fianchi, sprone, gambe, stivali) | le usa per i pezzi con `cut` `sleeves`, `trousers`, `boots`, `gloves` |
| `paint_hunter.py` | materiali (cuoio, lana, cuciture, sporco) e colore della base | copia: tinte e zone. Stesso taglio e altri colori: basta questo | ne usa i materiali |
| `weights.py` | pesi dalla pelle e della gonna | `share` (dove destra e sinistra si passano), `skirt` | `share` nella ricetta |
| `outfit.sh`, `outfit_low.py`, `outfit_uv.py`, `outfit_bake.py`, `outfit_weights.py`, `outfit_test.py`, `outfit_skin.py`, `outfit_export.py`, `outfit_piece.py` | i passi della sezione 3, e la cottura di prova di un pezzo | — | niente: leggono la ricetta |
| `outfit_hunter_leather.py`, `paint_hunter_leather.py`, `outfit_explorer.py`, `paint_explorer.py`, `outfit_wolf.py`, `paint_wolf.py`, `outfit_bulwark.py`, `paint_bulwark.py`, `outfit_raven.py`, `paint_raven.py`, `outfit_jarl.py`, `paint_jarl.py`, `outfit_trapper.py`, `paint_trapper.py` | ricetta e colore degli outfit | — | copie |
| `pelt.py` | pelo che copre un capo intero: pettina la superficie, posa le ciocche, sceglie i ciuffi per il gioco (`cards`) | — | niente: lo richiama il generatore (`furs` in `gen_wolf.py`) |
| `make_fur_atlas.py`, `fur_cards.py`, `fur_godot.py` | pelo: atlante (comune, o uno dell'outfit in `art/wear_bases/fur/<ID>_fur_color.png`), frange lungo i bordi e ciuffi, materiale in Godot | — | niente: linee e ciuffi in `low.json`, tinta in `<ID>_fur.tres` |
| `outfit_sculpt.py` | dalla mesh e dalle texture di `tools/sculpt/build.py` a `low.blend` e `tex/` | — | niente: solo per gli outfit scolpiti |
| `outfit_ray.py`, `pose_shots.gd` | quale pezzo si vede in un pixel, foto da vicino a metà gesto | — | — |
| `to_godot.py` | candidati nel viewer (`playground/model_review/candidate_wear/`, fuori da git) | nomi e `hides` | niente |
| `poses.gd`, `posetest.py`, `film.gd` | pose del gioco, compenetrazioni, video | — | — |

Gli script `outfit_*.py` usano quelli della base (`reduce.py`, `uv.py`, `bake.py`, `weights.py`, `export.py`, `posetest.py`): se ne
cambi uno, rilancia anche `run.sh` e guarda che la base dia ancora `WEAR ok`.
