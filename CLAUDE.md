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
- `playground/` — scene di prova da aprire con F6: `model_review` (modello 3D candidato), `terrain_test` (texture del terreno), `sandbox` (personaggio che si muove, oggetto in mano), `character_viewer` (PG da vicino: vestiti, oggetti in mano e animazioni a richiesta; anche screenshot da riga di comando per Claude). Comandi e regole: `playground/README.md`. Il codice che resterà nel gioco (personaggio, camera, sistemi) si scrive in `game/` anche se nasce per una prova; il playground lo usa e basta.
- `.mcp.json` — server MCP del progetto: comfy-mcp, godot (`@coding-solo/godot-mcp`, via `cmd /c npx`), blender (`uvx mcp-for-blender`, richiede l'addon `addon.py` attivo in Blender e Blender aperto), meshy (remoto `https://mcp.meshy.ai/mcp`, login con `/mcp`; quello che non ha, es. Auto Split, via REST con `tools/meshy/meshy_api.py` e la chiave in `MESHY_API_KEY` dell'utente; crediti dell'abbonamento: regole in `TODO.md` → "Urgente", prove in `docs/meshy.md`), tripo (remoto `https://msapi.tripo3d.ai/mcp`, Tripo Studio ufficiale, login OAuth con `/mcp`, crediti dell'abbonamento Tripo: costi in `https://github.com/Tripo-Developer/Tripo-Studio-MCP` → `credit-rules.md`, ok dell'utente prima di ogni operazione a pagamento; prova in `docs/meshy.md` → «Prova Tripo P2.0 quad»).
- Git: repo privata `github.com/Zzino440/frostborn-like`, branch `main`. Binari (png, glb, audio…) in Git LFS (`.gitattributes`), solo versioni approvate. Fuori da git, solo in locale: `art/blender/` e ogni `.blend`, `comfy/output/` (anche output TRELLIS), `.godot/` (dettagli in `art/README.md` → "Cosa va su git"). Commit e push solo su richiesta dell'utente.

## Editor Godot aperto: non farti sovrascrivere i file

L'editor tiene in memoria `.tres` e `.tscn` e, salvando, li riscrive con la sua copia: se nel frattempo li hai cambiati da fuori, le tue modifiche spariscono senza errori (successo il 2026-12-11: `hides` dei capi, profilo del corpo tornato al v04, misure dei colpi, stili del tema).
- Dopo aver scritto `.tres`/`.tscn` da fuori, di' all'utente di ricaricare il progetto (*Progetto → Ricarica progetto corrente*) prima di salvare o premere F5 nell'editor.
- Prima di ogni commit guarda `git diff`: righe tolte o valori tornati indietro in file che non hai toccato sono un risalvataggio dell'editor. Non metterli nel commit: ripristinali o chiedi.
- **Il corpo non deve vedersi sotto i vestiti.** Dopo aver toccato un corpo, un capo o i loro `.tres`, e prima di ogni commit che li contiene, lancia `timeout 60 Godot_Game_Engine_4.7.2_console.exe --headless --path . --script tools/godot/check_character.gd` (da Bash; senza limite, se lo script ha un errore resta appeso): deve dare `CHECK ok` (controlla i nomi `body_<regione>` di ogni corpo e `hides` di ogni capo). In gioco `CharacterModel.set_wear` segnala lo stesso errore nel debugger.

## Asset: usa sempre le skill

| Cosa | Skill |
|---|---|
| Nuovo concept da zero (es. "fammi un'accetta") | `asset-concept` |
| Modificare un'immagine esistente senza rigenerarla | `asset-edit` |
| Texture tileabile del terreno (erba, terra, sottobosco…) fino al test in Godot | `asset-texture` |
| Modello 3D da gioco mobile partendo dal concept approvato (TRELLIS.2 → Blender → prova in Godot) | `asset-3d` |
| Concept di un capo singolo (regole per il 3D) e modello 3D di un capo d'abbigliamento del PG dal concept approvato (prima chiede il metodo con saldo e costo dei crediti: Meshy, o TRELLIS + basi da script gratis; poi colore da UltraTex, finitura con `tools/finish_wear.py` che dà `WEAR ok` e `CHECK ok`, prova nel viewer; passi 1–8 uguali per i due metodi) | `asset-outfit` |
| Capelli e barba del PG (concept su testa-manichino → TRELLIS.2 → gusci dalla testa + bake, sfumatura nella pelle, colore dal materiale → viewer) | `asset-hair` |
| Icona inventario dal modello 3D approvato (render in Blender, set fisso) | `asset-icon` |
| Creare o rifinire un'animazione del personaggio con attrezzi o equipaggiamento e verificarla nel sandbox | `animazione-personaggio` |
| Musica di sottofondo di una mappa (stile e reference chiesti sempre, resa umana, OGG nella scaletta della mappa) | `asset-music` |
| Effetti sonori di un'azione (colpi, detriti, rotture, cadute) da registrazioni CC0 tagliate e scelte a orecchio, montate a tempo con l'animazione | `asset-sfx` |
| Suoni d'ambiente di una mappa (vento in loop, raffiche, uccelli e altri versi a caso) da registrazioni CC0, fino al nodo `AmbientSound` della mappa | `asset-ambience` |
| Approvare un candidato e archiviarlo | `asset-approve` |
| Pulire output generati non più usati (anteprima + conferma, nel Cestino) | `pulizia` |
| APK Android, prova sul telefono collegato e misura delle prestazioni (sonda `PerfProbe`, una cosa spenta alla volta, screenshot dal telefono) | `prestazioni-telefono` |

Regole comuni:
- Prima di generare: `server_info` di comfy-mcp; ComfyUI deve essere avviato da Comfy Desktop (porta 8188). Se è spento, chiedi all'utente di avviarlo, non lanciarlo tu.
- Non usare `set_workflow_slot` sui workflow Klein: sfasa i subgraph. Usa `comfy/tools/prep.py`, poi `validate_workflow` e `run_workflow`.
- Stile e frasi di prompt vengono **solo** da `art/style-guide.md`. Mai nomi di giochi esistenti nei prompt di immagini e 3D (nei prompt musicali sì, come riferimento di stile).
- Mostra sempre i risultati all'utente (immagini inline) e non approvare nulla senza il suo ok esplicito.

## Stato del lavoro

Fonte di verità per riprendere in una nuova chat: aggiornala a fine sessione con soli rimandi (cosa è in corso, cosa è in sospeso). I dettagli stanno nei documenti d'area, in `art/catalog.md` e in `TODO.md`.

- Base di gioco (F5, `main.tscn`): bozza da ritoccare a mano in Terrain3D, ridotta a 64×64 m il 2026-12-14 → `docs/world.md`.
- Mappa del mondo (branch `feature/world-map`, 2026-12-14): decisioni dal grill, giro base → plastico → zona «bosco di pini» (48 m, contenuto a caso a ogni ingresso) → ritorno fatto con plastico segnaposto; prova headless passata, da provare con F5; asset del plastico dopo. Dal 2026-12-15 (branch `feature/world-map-zones`): 6 zone (verdi, arancioni e rosse, ognuna boscosa e rocciosa) ad anelli su un plastico 80×64, solo il bosco di pini aperto, scheda «Viaggia», musica e ambiente che continuano; terreno dipinto (bozza delle zone ridipinta con Klein Edit, v02 senza sentieri) con pini e rocce 3D letti dall'immagine; prova headless passata, da provare con F5 → `docs/world.md` → «Mappa del mondo» e «Zone per difficoltà e tipo», `TODO.md` → «Mappa del mondo, seguito».
- Corpo del personaggio: nel gioco il corpo nostro in forma v04, massiccia con spalle meno larghe e tricipiti ridotti, proporzioni umane (v07: scheletro con le lunghezze MPFB, vestiti portati sopra), e variazioni da fermo (MPFB2 sullo scheletro dei pacchetti Human, senza texture né capelli) con fermo, camminata e corsa «naturali», dita e colpi a due mani dai pacchetti (picconata `Mining01` che si ferma sul masso, taglio laterale `TreeChopping02`, attrezzo sull'osso `B-handProp.R`; rocce della base riportate a misura omogenea). Provati con F5 e nel sandbox (2026-12-12), compresi ritmo dei colpi e corsa rifatta (corsa pura a 3,2 m/s) → `docs/character.md` → "Locomozione dal pacchetto Human". Lancia: resta a una mano (affondo cotto sul corpo vecchio), si rivede alle rifiniture. Pelle e occhi v08 approvati; capelli e barba v01 approvati (branch `feature/character-finish`), colori regolabili, i capelli spariscono sotto la cuffia → `docs/character.md` → "Colpi a due mani dai pacchetti Human" e "Piano" (punto 6).
- Vestiti (branch `feature/outfit-base`): corpo diviso in parti, equipaggiamento, vita e slot dello Zaino fatti; outfit `base` completo: tunica, braghe, stivali, fasce/guanti e cuffia v01 approvati (metodo `asset-outfit`; stivali e guanti da ricontrollare in gioco, `TODO.md`); modelli v03 (tinte comuni, ombre di contatto e ruvidità per materiale, `shade_outfit.py`), icone v02 collegate ai `.tres`; collo di pelliccia approvato dentro la tunica v05 (icona v04); tunica v06 e stivali v04 (punta rifatta) col colore dipinto da UltraTex (approvati, icone da rifare; braghe, guanti e cuffia da provare) → `docs/character.md` → Piano → "Outfit: rifinitura". Outfit raro `huscarl` (armatura pesante): concept approvato, torso `wear_mail_huscarl` v01 approvato (spallacci rigidi, UltraTex, icona v01, rarità rara con fondo blu negli slot, nello zaino iniziale del main per provarlo); braghe `wear_trousers_huscarl` v03 approvate (Meshy capo intero, ginocchiere, senza schinieri; icona v02); bracciali `wear_bracers_huscarl` v03 approvati (prima «mesh di base» da script con lame, orlo, campana e rivetti, `gauntlet_base.py`; branch `feature/bracers-huscarl`; icona v01); mancano statistiche e gli altri capi → `docs/character.md` → "Torso `wear_mail_huscarl` v01" e "Braghe `wear_trousers_huscarl` v01".
- Regole dei capi (branch `feature/outfit-rules`): lunghezze fisse alle giunture, frasi `WEAR_LIMITS` nei concept, controllo `tools/blender/wear_lengths.py`; la parte coperta da un altro capo non si disegna (`split_wear.py` → `wear_part_<zona>`, spenta da `hides` dei guanti e degli stivali): torso `huscarl` v03, tunica v07, braghe `base` v04 e `huscarl` v02 tagliati, 7/7 capi nelle regole; schinieri tolti dalle braghe `huscarl` (v03) → `docs/character.md` → «Regole dei capi».
- Standard dei capi (branch `feature/wear-standard`, 2026-12-13): un metodo solo, numeri in `tools/blender/wear_rules.py`, mesh di base per slot + ricetta del capo (`tools/blender/wear_recipes/`), controllo unico `tools/blender/wear_check.py` (`WEAR ok`, 8/8 capi), skill `asset-outfit` riscritta; basi dei pezzi rigidi: mani fatta, le altre mancanti; prossimo: stivali `huscarl` come prima prova → `docs/character.md` → «Standard dei capi».
- Meshy al posto di TRELLIS (urgente, 2026-12-13): prove sul torso `huscarl` (sagoma del PG → multi-vista → Auto Split → `tools/blender/meshy_wear.py`, pezzi rigidi sulle ossa + strato dal corpo); torso da Meshy provato fino al viewer, peggio della v03 (diagnosi in `docs/meshy.md`); elmo `huscarl` v02 e icona v01 approvati (Meshy smart topology, posa automatica, peso su `B-head`; 5 crediti), metodo nella skill `asset-outfit` → `docs/meshy.md` (prova 3), `docs/character.md` → «Elmo `wear_helmet_huscarl` v02», `TODO.md` → "Urgente". Metodo «concept bloccato sul corpo» (torso `huscarl` v04 approvato il 2026-12-13, poi **v05** il 2026-12-14 con `remesh_model` di Meshy, AO cotta e materiali per zona, nel `.tres`; icona v03; prova di capi «costruiti» in Blender scartata, peggio della v05 → `docs/meshy.md`; braghe `huscarl` v03 approvate il 2026-12-14 con `meshy_fit_simple.py --slot legs` → `docs/character.md` → «Braghe `wear_trousers_huscarl` v03»; stivali `huscarl` v01 e icona v01 approvati il 2026-12-14 con `--slot feet` → «Stivali `wear_boots_huscarl` v01»): `docs/meshy.md` in cima; metodo Meshy (capo intero e pezzo rigido) nella skill `asset-outfit` → `references/meshy.md`. Torso `huscarl` **v07** da Tripo P2.0 quad con texture e PBR di Tripo (MCP `tripo`), messo sul corpo senza deformarlo, spallacci rigidi per pezzo e manica in asse ritoccati in Blender via MCP, approvato il 2026-12-15, icona v04 → `docs/meshy.md` → «Prova Tripo P2.0 quad», `docs/character.md` → «Torso `wear_mail_huscarl` v07».
- Outfit epico `seidr` (veggente, 2026-12-14): concept dell'outfit v01; tunica `wear_tunic_seidr` v01 e icona v01 approvate (Meshy + remesh, polsini rifatti con `--cuff-tube`); braghe `wear_trousers_seidr` v01 e icona v01 approvate (Meshy `--slot legs`); stivali `wear_boots_seidr` v01 approvati il 2026-12-15 (Meshy `--slot feet`, colore a zone; icona v01); mancano cappuccio e bracciali → `docs/character.md` → «Tunica `wear_tunic_seidr` v01», «Braghe `wear_trousers_seidr` v01» e «Stivali `wear_boots_seidr` v01», `art/catalog.md`.
- Outfit epico `berserker` (2026-12-14): idea e capi decisi; cappuccio `wear_hood_berserker` v01 e icona v01 approvati (Meshy multi-vista), mancano gli altri capi → `docs/character.md` → «Rarità che si vede» e «Cappuccio `wear_hood_berserker` v01», `art/catalog.md`.
- Prima arma non comune: spada d'acciaio `weapon_sword_steel` (2026-12-14): concept, modello (lama ritoccata con l'MCP di Blender) e icona v01 approvati; fendente `Attack1H04` del pacchetto con `bake_attack_clip.gd`, gesto e dati fatti, nel sandbox (4) e nello zaino iniziale; approvato a vista con F5 il 2026-12-14 → `docs/character.md` → «Spada a una mano», `docs/gameplay.md` → «Spada d'acciaio».
- Pini approvati: base `tree_pine_base_model_v02` (rado, 6 m), `dead` e `broken` v01, tutti e tre nella base (rifatta piena e casuale). Da fare: oggetti bassi per riempire la base, variante `tall` → `docs/world.md`, `TODO.md`.
- Pino `young`: candidati scartati (2026-12-09), da rifare da zero coerente col base se serve. I concept degli alberi hanno l'ombra a terra da togliere con `asset-edit` prima del 3D.
- Giacimenti (rocce): calcare, ferro e rame fatti (varianti, shader con alone, grumi), nella base (64 m) 3 di ferro e 2 di rame. Provati con F5 (2026-12-12); da fare: moncone dopo l'ultimo colpo, icone dei minerali, rifinitura leggera (`TODO.md`) → `docs/gameplay.md` → "Rocce = giacimenti".
- Raccolta a mano (rami = Legno, sassi = Pietra): fatta, 60 oggetti nella base, provata con F5 (2026-12-12); icone e gesto di raccolta fatti (animazione dai pacchetti in `HUMAN PACK/`, fuori da git) → `docs/gameplay.md` → "Raccolta a mano".
- Musica: due brani nella base con dissolvenza (fatto, sentita con F5; volume di sottofondo sul bus `Music`). Workflow (formato API): `comfy/workflows/acestep15xl_t2m.json` (testo → musica) e `acestep15xl_a2a.json` (ritocco "più umano" di un brano, denoise 0,55) → `docs/world.md` → Decisioni.
- Suoni d'ambiente: nella base vento in loop, raffiche e uccelli a caso attorno alla camera (bus `Ambience`). Approvati a orecchio (bus a -20 dB); mancano picchio e corvo → `docs/world.md` → Decisioni.
- Stato degli asset: `art/catalog.md`. Stato dei sistemi: `docs/ARCHITECTURE.md` → Sistemi. Ambiente installato: `art/README.md` → "Ambiente installato".
- Struttura del PG consolidata (2026-12-11): gesti in `data/actions/` (`ActionData`), clip di base nel `BodyProfile`, ingressi unici `CharacterModel.equip` / `set_wear`; colpo subito e morte (sandbox: H, K), provati il 2026-12-12; seguito in `TODO.md` → "Prossimi lavori" → `docs/character.md` → "Dati".
- Vento visibile (pini, aghi e pulviscolo, nebbia), ombre di nuvole e contatto a terra: provati con F5 (2026-12-12), resta la misura sul telefono → `docs/world.md` → "Vento visibile", `TODO.md`.
- Felci a gruppetti nella base (instancer di Terrain3D, si scostano al passaggio del PG; branch `feature/plants`): provate con F5 (2026-12-12); erba alta da rivalutare → `docs/world.md` → "Felci a gruppetti", `TODO.md`.
- Luce di base: fissa la A per i test, altre 3 versioni tenute (tasto L); da rendere dinamica per mappa → `docs/world.md` → "Luce di base", `TODO.md`.
- Combattimento: basi fatte (tenere premuto, auto-mira con passo, joystick che interrompe, danni a ventaglio, fermo immagine; manichini nella base), provate con F5 (2026-12-12) → `docs/gameplay.md` → "Combattimento: basi"; resto in "Da decidere" e `TODO.md`.
- Bersaglio agganciato (2026-12-14): il più vicino o quello toccato/cliccato, barra della vita col nome sopra la testa e anello ambra a terra (manichino: vita 0 da piegato, si riempie quando si rialza); provato con F5; regola unica «si attacca sempre il bersaglio agganciato», con avvicinamento se è fuori portata (provata in headless, da provare con F5) → `docs/gameplay.md` → "Bersaglio agganciato".
- Verso il giocabile: roadmap in `TODO.md` → "Verso il giocabile" (fatto: zaino + HUD, raccolta, raccolta a mano di rami e sassi, crafting minimo di piccone/accetta/lancia con barra, suoni e notifiche, provato con F5 (2026-12-12), tasto C → `docs/gameplay.md` → "Crafting"; prossimo: prima costruzione nella base).
- Costruzione della base e salvataggio (branch `feature/building`, 2026-12-14): recinto spianato attorno allo spawn, pavimenti e muri in legno segnaposto, smantella con rimborso, casetta iniziale, modalità Costruisci (tasto B); un solo personaggio salvato in JSON. Prove headless passate, da provare con F5 → `docs/gameplay.md` → "Base: costruzione e salvataggio", `docs/ui.md` → "Costruzione", `TODO.md` → "Costruzione, seguito".
- Base persistente (2026-12-14, branch `feature/persistent-base`): alberi, rocce e raccoglibili della base non tornano (stato in `world.base` del salvataggio), secco e spezzato lasciano il ceppo, nel recinto 7 pini e 3 rocce su cui costruire (il ceppo sotto il pezzo sparisce), menu cheat F1 solo in debug; prove headless passate, da provare con F5; ceppo `tree_pine_stump` v01 (concept, modello TRELLIS) approvato e in `tree_pine_stump.tscn` → `docs/gameplay.md` → «Base persistente», `docs/ui.md` → «Menu cheat», `TODO.md`.
- Prestazioni sul telefono (2026-12-14): APK di debug snello (`tools/godot/export_android.sh`), primo APK a 8–9 FPS per lo shader del terreno; shader leggero nostro `terrain_light.gdshader` e risoluzione 3D a 1440 px (da 22 a 40 FPS sul telefono di prova), su PC e telefono; nelle Impostazioni qualità Bassa/Media/Alta, risoluzione 3D, limite FPS (30 di base) e antialiasing, scheda Grafica nel menu Cheat (da provare); schermata di caricamento con artwork, consigli e barra che riscalda gli shader (niente calo al primo colpo); prossimo: alpha-to-coverage sugli aghi → `docs/optimization.md`, skill `prestazioni-telefono`.
- Da fare: `TODO.md` → "Prossimi lavori".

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
- **Si parla di UI o HUD** (proposte, cosa manca, nuove schermate, revisioni) → parti sempre dal canvas `https://claude.ai/artifact/VDis2HfnVbG8ZcedQuNrYr` (leggilo con `read_artifact`) e confronta con il gioco: è il riferimento del design.
- **Si cambia l'aspetto della UI** (colori, bordi, pulsanti, icone, layout dell'HUD o dei pannelli) → oltre al tema Godot e ad `art/style-guide.md` → "Interfaccia", aggiorna anche il design system, cioè il canvas `https://claude.ai/artifact/VDis2HfnVbG8ZcedQuNrYr` (schede del kit D: `KitD-Moderna`, `Esplorazione`, `InventarioD`, `CraftingD`), così gioco e canvas restano uguali.
- **Si decide o si cambia qualcosa del gioco** (mappe, loot, personaggio, UI…) → aggiorna il documento dell'area in `docs/` (Decisioni / Da decidere / Piano) e, se cambia lo stato, la tabella "Sistemi" di `docs/ARCHITECTURE.md`. Qui in "Stato del lavoro" lascia solo il rimando.
- Dopo ogni modifica di questo tipo, dillo all'utente in una riga: cosa è cambiato e in quale file.
Non lasciare la correzione solo nella conversazione: la prossima sessione non la vedrebbe.

## Nuove skill per i flussi ripetibili

Quando facciamo per la prima volta un processo che si ripeterà (es. il primo modello 3D con TRELLIS.2, il ritocco in Blender, l'import in Godot, un'icona, una texture tileabile):
- Appena il flusso ha funzionato end-to-end, **proponi** all'utente di farne una skill: nome, quando si attiva, passi. Creala in `.claude/skills/<nome>/SKILL.md` **solo dopo il suo ok** (stesso formato delle skill esistenti: frontmatter `name`/`description` con frasi di attivazione, passi numerati, sezione "Problemi noti").
- Nella skill metti i passi che hanno funzionato davvero (comandi, percorsi, parametri), non quelli provati e scartati.
- Aggiungila alla tabella "Asset: usa sempre le skill" qui sopra.
- Le volte successive usa la skill; se trovi errori o miglioramenti, aggiornala subito (regola di auto-aggiornamento).
