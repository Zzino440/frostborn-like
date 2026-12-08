# frostborn-like

Gioco mobile survival fantasy nordico (vichingo), camera isometrica dall'alto, in **Godot 4**.
Questa cartella è la radice del progetto Godot 4.7.2 (`res://`): renderer Mobile, landscape (sensor), viewport 1280×720 stretch `canvas_items`/`expand`, compressione texture ETC2/ASTC. Scena principale `game/main/main.tscn` (PG, camera, HUD; carica la base).
Godot: `Z:\Zzino\Programs\Game Dev\Godot_v4.7.2-stable_win64.exe\` (usa `Godot_Game_Engine_4.7.2_console.exe` per comandi da terminale/headless).
Blender 5.3.1: `Z:\Zzino\Programs\Game Dev\Blender\blender.exe` (script headless: `blender.exe --background --python <script>`; l'MCP serve solo per il ritocco interattivo).
Revisione modelli 3D (economica in token): 1) anteprima in chat con `blender.exe --background --factory-startup --python tools/blender/preview_model.py -- <in.glb> <out.png>` (6 viste + riga `STATS`, ~15 s); 2) l'utente approva in Godot con `playground/model_review/model_review.tscn` (F6) dopo che hai copiato il .glb in `playground/model_review/candidate.glb`.
Asset generati in locale: ComfyUI (immagini) → TRELLIS.2 (3D) → Blender (ritocco) → Godot.

## Dove sta cosa

**Mappa completa e regole: `docs/STRUCTURE.md`** — leggila prima di creare file nel progetto Godot. In breve: `assets/` = aspetto, `data/` = definizioni (.tres), `game/` = scene + script per funzione; lo stesso id (`tool_pickaxe` + variante) ovunque.

- `art/` — sorgenti di lavoro, ignorate da Godot (`.gdignore`). Convenzioni: `art/README.md`. Stile: `art/style-guide.md`.
- `assets/` — file finali usati dal gioco.
- `art/catalog.md` — stato di ogni oggetto+variante (concept, modello, icona). Ogni oggetto da inventario deve avere l'icona (render del modello 3D, non il concept).
- `comfy/workflows/` — workflow ComfyUI del progetto; `comfy/tools/prep.py` li prepara; `comfy/output/` output grezzi (`.gdignore`).
- `.claude/skills/` — skill di progetto per gli asset.
- `docs/ARCHITECTURE.md` — **visione del gioco**: flusso, cosa resta e cosa si azzera, sistemi e indice dei documenti per area (`world.md`, `gameplay.md`, `character.md`…). Leggila prima di lavorare su un sistema di gioco.
- `game/`, `data/`, `addons/`, `docs/` — vedi `docs/STRUCTURE.md`.
- `playground/` — scene di prova da aprire con F6: `model_review` (modello 3D candidato), `terrain_test` (texture del terreno), `sandbox` (personaggio che si muove, oggetto in mano). Comandi e regole: `playground/README.md`. Il codice che resterà nel gioco (personaggio, camera, sistemi) si scrive in `game/` anche se nasce per una prova; il playground lo usa e basta.
- `.mcp.json` — server MCP del progetto: comfy-mcp, godot (`@coding-solo/godot-mcp`, via `cmd /c npx`), blender (`uvx mcp-for-blender`, richiede l'addon `addon.py` attivo in Blender e Blender aperto).
- Git: repo privata `github.com/Zzino440/frostborn-like`, branch `main`. Binari (png, glb, audio…) in Git LFS (`.gitattributes`), solo versioni approvate. Fuori da git, solo in locale: `art/blender/` e ogni `.blend`, `comfy/output/` (anche output TRELLIS), `.godot/` (dettagli in `art/README.md` → "Cosa va su git"). Commit e push solo su richiesta dell'utente.

## Asset: usa sempre le skill

| Cosa | Skill |
|---|---|
| Nuovo concept da zero (es. "fammi un'accetta") | `asset-concept` |
| Modificare un'immagine esistente senza rigenerarla | `asset-edit` |
| Texture tileabile del terreno (erba, terra, sottobosco…) fino al test in Godot | `asset-texture` |
| Modello 3D da gioco mobile partendo dal concept approvato (TRELLIS.2 → Blender → prova in Godot) | `asset-3d` |
| Icona inventario dal modello 3D approvato (render in Blender, set fisso) | `asset-icon` |
| Creare o rifinire un'animazione del personaggio con attrezzi o equipaggiamento e verificarla nel sandbox | `animazione-personaggio` |
| Approvare un candidato e archiviarlo | `asset-approve` |
| Pulire output generati non più usati (anteprima + conferma, nel Cestino) | `pulizia` |

Regole comuni:
- Prima di generare: `server_info` di comfy-mcp; ComfyUI deve essere avviato da Comfy Desktop (porta 8188). Se è spento, chiedi all'utente di avviarlo, non lanciarlo tu.
- Non usare `set_workflow_slot` sui workflow Klein: sfasa i subgraph. Usa `comfy/tools/prep.py`, poi `validate_workflow` e `run_workflow`.
- Stile e frasi di prompt vengono **solo** da `art/style-guide.md`. Mai nomi di giochi esistenti nei prompt.
- Mostra sempre i risultati all'utente (immagini inline) e non approvare nulla senza il suo ok esplicito.

## Stato del lavoro

- Prima scena di gioco vera: **F5** avvia `main.tscn` con la base (`game/world/base/`): radura, sentiero a sud verso la nebbia, bosco e rocce segnaposto. Bozza generata, da ritoccare a mano in Terrain3D. Decisioni in `docs/world.md`.

- Affondo della lancia v01 a una mano nel sandbox: **2 → Spazio / Affonda**, da approvare visivamente. Sorgente e tempi in `docs/character.md` → «Lancia a una mano».

- Picconata pesante del corpo Quaternius con piccone v03: colpo obliquo a due mani, gomiti e traiettoria davanti al torace verificati sul modello. Prova nel sandbox (Spazio / Piccona); riferimento video e taratura in `docs/character.md` → «A due mani».

Fonte di verità per riprendere in una nuova chat: aggiornala alla fine di ogni sessione di lavoro (cosa è fatto, cosa è in sospeso, decisioni prese).

- Skill di progetto `animazione-personaggio`: flusso della picconata riutilizzabile per altre azioni, con controllo delle rotazioni e revisione visiva.

- Ambiente: ComfyUI Desktop v0.47.4 in `Z:\Zzino\Programs\Game Dev\Comfy UI\ComfyUI`, modelli FLUX.2 Klein 4B fp8 + qwen_3_4b + flux2-vae installati; comfy-mcp configurato in `.mcp.json`. Progetto Godot 4.7.2 creato, Godot MCP in `.mcp.json`. TRELLIS.2 installato (modelli in `Z:\Comfy-Desktop\ComfyUI-Shared\models`, workflow `comfy/workflows/trellis2_i2m.json` solo ramo TRELLIS.2); budget per categoria in `art/style-guide.md` → "Budget modelli 3D". Blender 5.3.1 installato, Blender MCP registrato in `.mcp.json` (addon da attivare). Plugin GodotPrompter attivo.
- Skill installate in `.claude/skills/` (asset-concept, asset-edit, asset-3d, asset-icon, asset-approve, asset-texture, pulizia).
- Concept approvati (forme master): `art/concept/items/tools/pickaxe/tool_pickaxe_base_concept_v01.png`, `art/concept/items/tools/axe/tool_axe_base_concept_v01.png`, `art/concept/items/weapons/spear/weapon_spear_base_concept_v01.png` (lancia tutta di legno, punta intagliata e indurita al fuoco), `art/concept/environment/trees/pine/tree_pine_base_concept_v01.png` (pino nordico, primo albero: forma master) con le varianti approvate `tall` (slanciato), `dead` (secco), `broken` (tronco spezzato spoglio) nella stessa cartella; variante `young` in revisione in `art/_inbox/tree_pine/` (aghi da rifare coerenti col base); tutte hanno l'ombra a terra da togliere con `asset-edit` prima del 3D. Texture terreno approvate (v01, sorgenti in `art/concept/environment/ground/<s>/`, impacchettate per Terrain3D in `assets/environment/ground/<s>/`, nel playground con id 0 = erba, 1 = terra, 2 = sottobosco): erba `ground_grass`, terra battuta `ground_dirt` (crepata e sassosa), sottobosco `ground_forest_floor` (aghi di pino, foglie secche, muschio). Modello 3D approvato: piccone `assets/items/tools/pickaxe/tool_pickaxe_base_model_v03.glb` (= v01 + punti di presa `Grip`/`Grip2`, a due mani, + manico stretto a 5 cm; 800 tris, texture 256, 0,22 MB; versione alta per le icone in `art/blender/...`); lancia `assets/items/weapons/spear/weapon_spear_base_model_v01.glb` (1,7 m, a una mano, `Grip` a 0,35 m sulla fascia di cuoio; 800 tris, texture 256, 0,18 MB) e la sua icona `weapon_spear_base_icon_v01.png` (prima icona: set fisso `tools/blender/render_icon.py`). Icona del piccone `tool_pickaxe_base_icon_v01.png` (dalla `v03_hires`). Inbox vuota.
- Godot: Terrain3D 1.1.0 abilitato; `playground/` con `terrain_test` (erba su terreno piatto, camera dall'alto, overlay FPS): ~120 FPS su PC (RTX 5070) col renderer Mobile, mai provato su un telefono vero. Personaggio di prova in `game/player/` (`player.tscn`: CharacterBody3D + manichino di forme base con punto `HandR`; `player_camera.gd`: camera separata, 55°, segue con ritardo); azioni `move_left/right/up/down` nell'Input Map (WASD/frecce + `VirtualJoystick` di Godot 4.7); provato in `playground/sandbox` con il piccone in mano.
- Personaggio modulare (branch `feature/personaggio-modulare`): decisioni e piano in `docs/character.md` (due corpi uomo/donna, teste predefinite + capelli/barba/colori, vestiti = aspetto dell'equipaggiamento, profilo umanoide di Godot all'import, base provvisoria Quaternius CC0, poi corpi MPFB2). Fatti i passi 1–3: corpo Quaternius con capelli, barba e animazioni (fermo/passo/corsa) nel sandbox, dettagli in `docs/character.md` → "Base provvisoria". Zip originali in `C:\Users\Zzino\Downloads\Game Dev\packs`. Oggetti in mano: punto `Grip` nel modello + manico 5 cm + punto di presa della mano + dita che si chiudono secondo lo spessore; a due mani se il modello ha anche `Grip2` (mentre si muove lo porta in spalla con la destra: posa cotta da `tools/godot/bake_carry_two_handed.gd`; la sinistra sul manico solo nelle animazioni d'azione, da fare) (`docs/character.md` → "Oggetti in mano"). Vestiti rimandati.
- Animazioni da testo con HY-Motion (solo prove, licenza esclusa in UE): workflow `comfy/workflows/hymotion_t2m.json`, conversione `tools/blender/hymotion_npz_to_glb.py`, confronto nel sandbox col tasto V (`docs/character.md` → "Animazioni generate con HY-Motion").
- Interfaccia: wireframe di HUD, inventario e crafting e decisioni in `docs/ui.md`; kit grafico scelto (D «Moderna, vetro scuro», `art/style-guide.md` → "Interfaccia"); font Barlow in `assets/fonts/barlow/`; prossimo: `Theme` in Godot.
- Da fare: per ogni modello 3D anche le icone delle sue varianti (`asset-icon`); altre superfici della prima mappa con `asset-texture` (sentiero); skill per kit modulari d'ambiente (catacombe…); varianti di materiale; modello 3D dell'accetta con `asset-3d`; personaggio vero con scheletro e animazioni (piano in `docs/character.md`); animazioni da fermo/camminata con un attrezzo in mano; rivedere il budget complessivo (`TODO.md`).

## GodotPrompter

Prima di costruire un **sistema Godot nuovo** (movimento, camera, input, inventario, UI, animazioni…) consulta la skill `godot-prompter:*` corrispondente (indice: skill `godot-prompter:using-godot-prompter`) e di' all'utente quale pattern hai scelto, quale hai scartato e perché. Non serve per modifiche dentro un sistema che il progetto ha già, per i bug fix semplici o per lavori senza contenuto Godot (doc, asset, tool).

## Addon Godot: segnalali sempre

Quando un addon (Godot Asset Library, GitHub) può aiutare in modo sostanzioso il lavoro in corso, segnalalo all'utente, anche se non l'ha chiesto. Solo addon leggeri, compatibili con Godot 4.7 e il renderer Mobile, che non peggiorano le performance su mobile.
- Ogni segnalazione dice: nome e link, **perché** lo segnali (quale problema del lavoro attuale risolve), **come ci aiuta** in concreto, il costo (peso, impatto sulle performance, licenza) e l'alternativa senza addon.
- Annotalo in `TODO.md` → "Addon da valutare" (stato: proposto / installato / scartato, con il motivo).
- Non installarlo senza l'ok dell'utente. Una volta installato va in `addons/`.

## Regola di auto-aggiornamento (importante)

Le skill e la documentazione devono restare allineate a come lavoriamo davvero. Nella stessa chat in cui succede:
- **L'utente cambia una regola o una preferenza** (stile, inquadratura, nomi, cartelle, flusso) → aggiorna `art/style-guide.md` o `art/README.md` (con una riga nello "Storico decisioni" della style guide) e le skill che ne dipendono.
- **Un workflow, un tool o un comando va in errore e trovi la soluzione** → correggi la skill o `prep.py` perché non ricapiti, e annota la causa nella sezione "Problemi noti" della skill.
- **Un workflow nuovo o cambiato funziona** → salvalo in `comfy/workflows/` e aggiorna skill e style guide.
- **Si decide o si cambia qualcosa del gioco** (mappe, loot, personaggio, UI…) → aggiorna il documento dell'area in `docs/` (Decisioni / Da decidere / Piano) e, se cambia lo stato, la tabella "Sistemi" di `docs/ARCHITECTURE.md`. Qui in "Stato del lavoro" lascia solo il rimando.
- Dopo ogni modifica di questo tipo, dillo all'utente in una riga: cosa è cambiato e in quale file.
Non lasciare la correzione solo nella conversazione: la prossima sessione non la vedrebbe.

## Nuove skill per i flussi ripetibili

Quando facciamo per la prima volta un processo che si ripeterà (es. il primo modello 3D con TRELLIS.2, il ritocco in Blender, l'import in Godot, un'icona, una texture tileabile):
- Appena il flusso ha funzionato end-to-end, **proponi** all'utente di farne una skill: nome, quando si attiva, passi. Creala in `.claude/skills/<nome>/SKILL.md` **solo dopo il suo ok** (stesso formato delle skill esistenti: frontmatter `name`/`description` con frasi di attivazione, passi numerati, sezione "Problemi noti").
- Nella skill metti i passi che hanno funzionato davvero (comandi, percorsi, parametri), non quelli provati e scartati.
- Aggiungila alla tabella "Asset: usa sempre le skill" qui sopra.
- Le volte successive usa la skill; se trovi errori o miglioramenti, aggiornala subito (regola di auto-aggiornamento).
