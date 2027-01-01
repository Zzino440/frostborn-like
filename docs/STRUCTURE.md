# Struttura del progetto — dove cerco cosa

Ogni cosa del gioco risponde a tre domande, ognuna con la sua cartella:

| Domanda | Cartella | Esempio (piccone di ferro) |
|---|---|---|
| **Che aspetto ha?** | `assets/` | `assets/items/tools/pickaxe/tool_pickaxe_iron_model_v01.glb`, `…_icon_v01.png` |
| **Cos'è?** (statistiche, ricette, peso, durata) | `data/` | `data/items/tools/tool_pickaxe_iron.tres` |
| **Come si comporta?** (scene e script) | `game/` | `game/items/`, `game/systems/inventory/` |

L'**id** (`<categoria>_<oggetto>` + variante, es. `tool_pickaxe` + `iron`) è lo stesso in catalogo, asset e dati: cercando `tool_pickaxe` si trova tutto.
Il `.tres` in `data/` è il collegamento: punta a modello e icona in `assets/` e contiene le statistiche.

## Mappa

```
frostborn-like/              radice del progetto Godot (res://)
├─ art/                      sorgenti di lavoro, invisibili a Godot (.gdignore), es. wear_bases/ (forme dei capi senza colore da riusare), ui/ (SVG di icone, segni della mappa e pezzi dell'HUD) — vedi art/README.md
├─ comfy/                    workflow e output ComfyUI (.gdignore)
├─ assets/                   ASPETTO: solo file finali approvati
│  ├─ items/ characters/ creatures/ environment/ ui/ audio/ fonts/
│  └─ third_party/           asset di terzi provvisori (es. quaternius/: solo scheletro e clip vecchie per alcuni script di cottura, es. bake_spear_thrust.gd; human_pack/: clip ricavate dai pacchetti in HUMAN PACK/; kenney/ e freesound/: effetti sonori CC0; darkworld/: suoni di zaino, baule, raccolta e colpi), con licenza; si tolgono quando arrivano i nostri
├─ data/                     DEFINIZIONI (Resource .tres): places/ (luoghi della mappa del mondo) world/light/ (atmosfere: ora e tempo, `AtmosphereData`) items/ (anche build/: arredi da zaino, stesso id del pezzo) actions/ (gesti del personaggio: clip, tempi e misure, puntati dagli oggetti) moves/ (mosse dell'arma: Giro e Balzo, `WeaponMoveData`) deposits/ (tipi di giacimento) recipes/ build/ (pezzi da costruire nella base) plants/ (piante dell'orto) enemies/ (nemici, `EnemyData`) map_icons/ (sagome della minimappa) runes/ ways/ galdr/ gifts/ feats/ (progressione e imprese) notches/ omens/ (tacche delle terre e presagi) oaths/ (giuramenti) hearth/ (gradini del focolare) barrows/ crypts/ (tumuli e cripte) raids/ (assalti) folk/ (gente al focolare) saga/ chapters/ requests/ stones/ (storia). Quello che si toglie dal gioco si cancella: resta nella storia di git, niente cartelle di archivio
├─ game/                     COMPORTAMENTO: scene + script, per funzione
│  ├─ main/                  main.tscn (la scena di gioco), title/ (schermata del titolo, scena di avvio)
│  ├─ player/                personaggio, controlli, camera isometrica
│  ├─ world/                 mappe (game_map.gd, base/, zones/ con zone_props.gd e una cartella per zona), world_map/ (mappa del mondo: plastico, luoghi, camera, viaggio, PlaceData), terrain/ (texture del terreno, comuni a gioco e playground), ambience/ (luce, cielo, vento: shader `wind_sway` per le piante, `tree_fronds` e `tree_wood` per gli alberi, particelle, ombre di nuvole), map_edge/ (nebbia e uscita), fire/ (il fuoco di tutto il gioco: `Fire`, `Blaze`), barrow/ e crypt/ (tumuli e cripte: docs/dungeon.md), nodi risorsa (alberi, una cartella per specie coi loro ceppi e tronchi a terra: tree_fir/, tree_scots/, tree_birch/, tree_char/, tree_oak/; rock/), rovine e oggetti bassi delle zone (ruins/, plants/), bauli delle terre (zones/chests/), oggetti da raccogliere a mano (pickup/), gente al focolare (folk/), viandanti (wanderers/), aspetto di orto e catasta (homestead/), manichino di prova (dummy/)
│  ├─ items/                 scene e logica comuni degli oggetti
│  ├─ systems/               inventory/ harvest/ combat/ (vita, colpi in mischia, scia delle armi) audio/ (musica, suoni d'ambiente, SoundKeeper: meno scambi di volume col filo dell'audio) crafting/ building/ save/ progress/ (Fama, rune, vie) saga/ (storia, obiettivi, imprese) hearth/ raid/ folk/ homestead/ (orto e taglialegna) galdr/ death/ (sacco) seasons/ hunt/ (la caccia del branco) stats/ …
│  └─ ui/                    HUD, inventario, menu, debug/ (pannello FPS, F3)
├─ tools/                    script di supporto fuori dal gioco (.gdignore): blender/preview_model.py (anteprima 6 viste di un .glb), blender/finish_model.py (scala reale e origine), blender/split_deposit.py (giacimenti: punti Ore lungo la crepa), blender/slim_model.py (texture JPEG e più piccole, meno tris), blender/preview_deposit_ore.py (anteprima giacimento con grumi finti), blender/make_ore_lump.py (grumi di minerale dei giacimenti), blender/link_materials.py (collega i materiali di un .glb fatto da script ai .tres del progetto), blender/barrow_kit/ (forme di tumuli, cripte, ingressi e tumuli della mappa, coi loro `make_*.py` accanto: docs/dungeon.md), blender/fbx_anim_to_glb.py (animazione .fbx dei pacchetti HUMAN PACK → .glb da importare col retarget), godot/bake_pickup.gd (gesto di raccolta da terra), godot/bake_clip.gd (clip dei pacchetti così com'è: colpo subito, morte), animations.json + godot/bake_all.gd (ricette delle animazioni cotte del personaggio e comando unico che le rifà), gltf_to_glb.py (.gltf+.bin+png → .glb unico, texture ≤1024), ui/bake_ui_atlas.gd (atlante unico di icone, segni della mappa e pezzi dell'HUD, da art/ui/ → assets/ui/kit/ui_icons_atlas.png e un .tres per icona), ui/abilities/ (icone delle mosse col PG in posa: figure in Godot, luce e composizione in Python), story_signs.py (segni della storia → assets/ui/story/), crack_tex.py (la trama delle crepe degli avvisi a terra → assets/environment/ground/), rune_strokes.py (tratti delle rune dai disegni → data/runes/), godot/export_android.sh (APK Android di debug in `../frostborn-like-builds/android/`: esporta tutto tranne playground e modelli/suoni/icone di assets/ che nessun file del gioco cita, esclusioni ricalcolate a ogni export; serve il preset "Android" in `export_presets.cfg`, fuori da git), godot/probe_android.sh (misura sul telefono collegato con la sonda game/systems/debug/perf_probe.gd: skill prestazioni-telefono), views/*.py (viste degli outfit per Tripo/Meshy: contorno del corpo, testa e spalle a misura, avambracci tolti, fondo pulito, ombra a terra: skill asset-outfit), flame/sim_torch_flame.py (fuoco simulato in 3D → atlante delle fiamme dei tumuli: docs/dungeon.md), audio/ (taglio e montaggio dei suoni: skill asset-sfx e asset-ambience), meshy/meshy_api.py (REST di Meshy per quello che l'MCP non ha), wiki/frostborn_wiki.py (copia locale del Frostborn wiki in docs/research/frostborn-wiki/, fuori da git: docs/research/frostborn-wiki.md), wear_3dbuilds/ (vestiti disegnati in 3D Builds → capi pesati e provati in tutti i gesti: README), props_3dbuilds/ (costruzioni e oggetti del mondo da 3D Builds: README), sculpt/ (creature intere da script, forme, scheletro e animazioni: README), plants_3dbuilds/ (cespugli: crescita, texture, modello e foto di confronto in gioco: skill asset-plant), trees/ (alberi interi da script: fronde, crescita, piede, ceppo, caduta, foto e filmati in gioco: README)
├─ addons/                   plugin di Godot
├─ HUMAN PACK/               pacchetti di animazioni comprati (zip, 6 pacchetti "Human …"): fuori da git e da Godot (.gdignore), visibili alla ricerca tramite `.ignore`; si estrae solo la clip che serve (tools/blender/fbx_anim_to_glb.py)
├─ playground/               scene di prova (asset, prestazioni): mai referenziate dal gioco, escluse dall'export — vedi playground/README.md
└─ docs/                     game design e decisioni di progetto; research/ ricerche e note di approfondimento
```

## Regole

- **Script accanto alla sua scena**: `player.tscn` e `player.gd` nella stessa cartella.
- **Cartelle per funzione, non per tipo di file**: niente `scripts/`, `scenes/`, `textures/` generici in `game/`.
- **Nomi** (convenzione Godot): file e cartelle `snake_case`; `class_name` e nomi dei nodi `PascalCase`.
- **`assets/` segue la gerarchia di `art/concept/`**: `<macro>/<categoria>/<oggetto>/` (es. `items/tools/pickaxe/`). **`data/`** si ferma alla categoria, un `.tres` per oggetto + variante: `data/items/tools/tool_pickaxe_base.tres`.
- **`assets/` contiene solo file finali approvati**; tutto il lavoro intermedio resta in `art/` o `comfy/output/`.
- **Le cartelle si creano quando serve il primo file**, non in anticipo.
- Codice riusabile tra più funzioni (utility, componenti generici) → `game/common/` solo quando serve davvero.

## Dove cerco…

| Cerco | Dove |
|---|---|
| L'immagine/modello/icona di un oggetto | `assets/<macro>/<categoria>/<oggetto>/` |
| Statistiche o ricetta di un oggetto | `data/items/…`, `data/recipes/…` |
| Come funziona l'inventario / il crafting / il salvataggio | `game/systems/<sistema>/` |
| Il personaggio e la camera | `game/player/` |
| Come è fatto il personaggio (corpi, aspetto, vestiti, nomi) | `docs/character.md` |
| Una schermata o il HUD | `game/ui/` |
| La scena che parte all'avvio | `game/main/title/title_screen.tscn` (titolo), che apre `game/main/main.tscn` (PG, camera, HUD; carica la mappa) |
| Lanciare Godot per uno screenshot senza coprire lo schermo | `tools/godot/godot_bg.sh` (secondo schermo, in fondo, senza focus; pezzi in `tools/godot/background/`) |
| Sapere se il PC ha posto per un altro lavoro pesante | `tools/godot/pc_room.sh` (CPU e RAM libera; `--wait` aspetta); `run_tests.sh` lo usa prima di ogni prova |
| La base | `game/world/base/` (terreno in `terrain_data/`, bozza da `tools/godot/bake_base_draft.gd`) |
| Stato di un asset (concept, modello, icona) | `art/catalog.md` |
| Stile visivo e frasi di prompt | `art/style-guide.md` |
| Convenzioni di nomi e cartelle degli asset | `art/README.md` |
| Com'è fatto il gioco (flusso, mappe, sistemi) e perché abbiamo deciso qualcosa | `docs/ARCHITECTURE.md` (indice degli altri documenti in `docs/`) |
| Una scena per provare un asset, il personaggio o le prestazioni | `playground/` (il personaggio in movimento: `playground/sandbox/`) |
