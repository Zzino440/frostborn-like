---
name: asset-plant
description: Crea o rifà una pianta bassa del gioco (cespuglio, arbusto, pianta con bacche o frutti, ginepro, erica, rovo…) nello stile dei cespugli approvati, senza crediti - foglia o rametto scolpiti in 3D Builds, crescita della pianta da script, texture dipinta, modello leggero in Blender, foto di confronto dentro il gioco (asciutto, neve, vento, proporzioni) e, dopo l'ok, al posto di quella vecchia. Usala ogni volta che l'utente dice "fai un cespuglio", "nuova pianta", "rifai il cespuglio", "questa pianta è brutta", "un arbusto con i frutti", "come le bacche", "nello stile del ginepro", "riempiamo il bosco di piante", "la pianta è troppo grande/piccola", anche senza nominare la skill. Per gli alberi usa asset-tree; per rocce e oggetti asset-3d; per l'erba e la texture del terreno asset-texture.
---

# asset-plant

Nata dai due cespugli approvati il 2026-12-24: bacche (`plant_berry_bush` v02) e ginepro (`plant_bush` v03). Script in `tools/plants_3dbuilds/`, uso in testa a ogni file.
**Fin dove è provata**: quei due. Per una specie nuova si copia lo script più vicino e si cambiano foglia e sagoma; chi lo fa corregge questa pagina.

## 1. Prima di cominciare
- Riga della pianta in `art/catalog.md`, concept se c'è, e chi usa il modello: `grep -rn "<id>" game data`. Una pianta può stare in più posti (bacche: raccolta **e** orto).
- Quante ce ne sono per zona (`decor_counts`, `extra_pickup_counts` nelle scene di `game/world/zones/`): decide il tetto di triangoli.
- Misura finale, da `art/style-guide.md` → «Misure delle piante». Il modello nasce già a misura, in scena sta a scala 1.

| In gioco, largo × alto (m) | |
|---|---|
| felce | 1,04 × 0,47 |
| bacche | 1,12 × 0,65 (scala 0,85) |
| ginepro | 1,52–1,64 × 0,72 |
| fibre | 1,45 × 0,90 |
| PG / giacimento di ferro / abete | 1,85 / 1,04 / 5,5 alti |

## 2. Quale strada

| | Foglie larghe (bacche) | Aghi e fronde fini (ginepro) |
|---|---|---|
| Foglia | geometria vera, a nastro (4–8 triangoli) | carta piegata sul contorno del rametto (8 triangoli), ritaglio alfa |
| Shader | `wind_sway` opaco | `wind_sway_cutout` |
| Script | `grow.py`, `bake_leaf.py`, `paint.py`, `game_mesh.py` | `grow_juniper.py`, `juniper_mesh.py` |
| Triangoli | 3.857 (6–10 per zona) | 1.470 (35–45 per zona) |
| Colore dei vertici | alfa = quanta neve prende il punto | RGB = luce che arriva al punto; **alfa sempre 1**, lo shader la moltiplica al ritaglio |

**Senza foglie (funghi, radici, zucche…)**: niente 3D Builds e niente crescita. `tools/blender/make_mushrooms.py -- <base|red> <out.glb>` tornisce le forme da un profilo, dipinge la texture e scrive la neve nell'alfa dei vertici; con `--icon` fa i due pezzi per `render_icon.py --prop`. Per una specie nuova: un profilo in `LOOK`, un gruppo in `GROUP`, i colori della texture. Le piante che non si piegano vanno in `STIFF` di `import_vegetation.gd`.

**Erbe a ciuffo (fibre)**: anche qui niente 3D Builds. `tools/blender/make_fiber.py -- <out.glb>`: foglie a nastro opache in più fasci (`TUFTS`), fili chiari che si staccano dai bordi, texture a otto colonne (`FOOT`, `MID`, `TIP`), neve nell'alfa dei vertici. 1.540 triangoli (10–14 per zona).

**Neve sulle carte ritagliate** (`wind_sway_cutout`, dal 2026-12-30): si posa dove l'alfa della texture è piena, a cuscini in mezzo alla foglia, e lascia verdi le punte. Le carte vogliono quindi sagome piene al centro e punte sottili: su una carta quasi vuota la neve non si vede. Le stoffe (`foot` a 0) tengono il velo uguale su tutto.

Tutte e due: un materiale, una texture 512, foglie più grandi del vero (~11 cm), sennò dalla camera di gioco diventano una macchia scura.

## 3. Forma e texture
`S` = cartella di lavoro fuori dal progetto, `B` = Blender `--background --factory-startup --python`. Percorsi assoluti `Z:/…`.

**Foglie larghe**
1. Foglia e frutto si scolpiscono in 3D Builds (`leaf.part.txt`, `berry.part.txt` da copiare). Artefatto, costruttore `cad` e somma da controllare: `tools/wear_3dbuilds/README.md`, sezione 1, punto 2. STL, con i due file in `S/sk/project/`:
   `cad S/sk/project --manifest new --only leaf.part.txt --stl S/sk/leaf.stl --picture S/sk/leaf.png` (idem `berry`).
2. `B bake_leaf.py -- leaf.stl berry.stl maps.npz`, poi `python paint.py maps.npz color.png 512`. Tinte in `paint.py`.
3. `python grow.py S/grow --seed 4 --step 0.142 --clusters 15 --leaf 0.132` (bacche). `--clusters 0` = senza frutti; `--tall`, `--wide` = sagoma; più `--step` = meno rosette.
4. `B game_mesh.py -- S/grow/plant.json color.png <out.glb> <id> 3860` (ultimo = tetto di triangoli: tiene le foglie più scoperte dall'alto).
   I frutti escono come mesh a parte, `berries`: nell'orto `garden_look.gd` nasconde le mesh con «berr» nel nome finché non sono mature. Il nome non si cambia.

**Aghi e fronde**
1. `python grow_juniper.py S/jun` (seed 5, step 0.108, leaf 0.29, tall 0.52, wide 0.55): fa crescita, texture `color.png` e pezzi dell'artefatto.
2. `B juniper_mesh.py -- S/jun/plant.json S/jun/color.png <out.glb> <id>`.

**Artefatto** (facoltativo: la pianta intera da girare in 3D): `python to_artifact.py S/grow <artefatto>/project "<titolo>"` (il ginepro scrive da solo `project/`), controllo con `cad <artefatto>/project --final`, poi `publish_files`. Un artefatto nuovo per ogni pianta. L'ok si chiede sulle foto in gioco, non lì.

Il nome del materiale deve contenere una parola che `import_vegetation.gd` riconosce (`leaf`, `foliage`, `twigs`, `branch`, `grass`, `fern`, `frond`), sennò la pianta non freme.

## 4. Prova in gioco e scelta
1. `preview_model.py` (riga `STATS`: triangoli e misure).
2. Foto con `tools/godot/godot_bg.sh --path . --resolution 1608x720 --script tools/plants_3dbuilds/compare.gd -- …`:
   - confronto: `--old=res://<scena di oggi>.tscn --new=<cand.glb assoluto> --tint=<r,g,b> --out=<foto>`, una volta così e una con `--atmosphere=snowfall --snow=1`; `--wind=1` per i fotogrammi del vento;
   - proporzioni: `--lineup=1 --new=<cand.glb> --out=<foto>` (abete, giacimento, fibre, bacche, fungo e PG; stampa le misure).
   `--tint` è quella che `TINTS` in `import_vegetation.gd` darà al nome del modello.
3. Guarda **da vicino, anche nella neve**: macchie nere tra le foglie, buchi in cima, verde menta, foglie staccate.
4. Candidati, foto e `params.txt` (comandi e seed) in `art/_inbox/<id>_3dbuilds/`. Mostra le foto con `SendUserFile`, di' i difetti che vedi, aspetta l'ok esplicito.

## 5. Nel gioco, dopo l'ok
1. `assets/environment/plants/<oggetto>/<id>_<variante>_model_vNN.glb` con accanto il `.txt` (origine, comandi, risultato, approvazione) e il `.import`, copiato dalla versione prima senza le righe `uid=`, `path=`, `dest_files=`. Poi `--headless --import`.
2. Percorso nuovo in **tutte** le scene e i `.tres` trovati al passo 1, scala a misura, `metadata/radius`, raggio e altezza della collisione in proporzione.
3. Varianti con materiale proprio (`plant_bush_shade_material.tres`): texture, `base_y`, `height` e tinta sono del modello vecchio, si rifanno. Anche il nome del nodo in `[editable path]` cambia col modello.
4. Rifai le foto con `--new=res://<scena>.tscn` (e `--place=dark_wood` per la variante scura): è il modello importato davvero, non quello caricato al volo.
5. `tools/godot/run_tests.sh ground green_lands atmosphere living first_minutes`, più `homestead materials` se si raccoglie o si coltiva.
6. `art/catalog.md`, misure in `art/style-guide.md`, `docs/gameplay.md` se si raccoglie. All'utente: ricaricare il progetto in Godot, F5, attraversare la pianta. FPS sul telefono: `prestazioni-telefono`. Commit solo se lo chiede.

## Problemi noti
- **Nero tra le foglie nella neve** (ginepro): l'interno scuro aveva le normali di lato e non si imbiancava. In alto devono guardare in su (`juniper_mesh.py`).
- **Frutti bianchi nella neve**: alfa bassa nel colore dei vertici delle bacche; `wind_sway.gdshader` la legge. Nei modelli senza colore per vertice vale 1.
- **Pianta raccoglibile che non si vede** (funghi v01, 0,35 m a misura vera): dalla camera di gioco era un puntino. Se si raccoglie, il gruppo è largo almeno 0,6 m, su una base che lo stacca dal suolo.
- **Alfa dei vertici che non arriva nel .glb** (funghi): l'esportatore prende il colore «di render», non quello attivo: `mesh.color_attributes.render_color_index`.
- **Frutti che non spariscono nell'orto**: foglie e bacche erano una mesh sola. Vanno separate, vedi passo 3.
- **Variante scura color menta**: la tinta era tarata sulla texture vecchia. Si confronta con una foto fatta **prima** del cambio, dalla stessa scena.
- **«the work budget ran out» nell'artefatto**: un `.stl.txt` di ~3 MB è troppo per il costruttore; `grow_juniper.py` divide quei pezzi in due (`_b`). `--final` si lancia sulla cartella pubblicata, non su una copia vecchia.
- **«Your copy has no manifest.txt»**: `--manifest new` al primo giro.
- **Fili neri verso la camera** (fibre): lo shader opaco ribalta le normali viste da dietro. Ogni foglia ha due facce staccate di 3 mm, tutte e due con la normale verso l'alto (`make_fiber.py`).
- **Pianta che ne ricorda un'altra** (fibre): spighe dorate = grano, fiocchi bianchi = bucaneve, steli aperti in cima = palmette. Si guarda dalla camera di gioco che cosa sembra, prima di mostrarla.
- **Strade scartate per i cespugli**: carte di fronde su una cupola (vuote, buco in cima), Meshy e Tripo (`asset-3d` → «Problemi noti»).

Se qualcosa va in errore e trovi la soluzione, aggiorna questa sezione (vedi CLAUDE.md).
