# TODO

Idee e lavori rimandati. Lo stato del lavoro corrente sta in `CLAUDE.md` → "Stato del lavoro".

## Urgente

Meshy (abbonamento dell'utente dal 2026-12-13; server MCP remoto `meshy` in `.mcp.json`, login con `/mcp` → Authenticate). **Crediti: ogni generazione conta.** Prima di lanciarne una: input controllato (viste, sfondo, niente ombre), parametri scritti e mostrati all'utente con il costo; mai rigenerare senza aver capito cosa è andato storto e senza l'ok dell'utente. Preferire le operazioni gratuite in locale (Klein, Blender) per preparare gli input. **Piano e risultati delle prove: `docs/meshy.md`.**

- [ ] **Meshy nel flusso dei capi, prova sull'outfit `huscarl`**: capire cosa ci fa risparmiare lavoro e cosa alza la qualità: multi-vista (2–4 viste del capo) al posto di TRELLIS, geometria 2k/4k per le normali, pezzi rigidi (piastre, elmo) usati direttamente come mesh invece delle ricette da script, texture PBR di Meshy contro UltraTex, `texture_model` sulle nostre UV, `remesh_model` nel budget. Esito → skill `asset-outfit` e `docs/character.md` → «Standard dei capi».
  - Prova 1 (2026-12-13, 25 crediti, task `01a27119-c35f-77dc-9b21-cd8fb3f5f2d3`): torso `huscarl` da `wear_mail_huscarl_concept_v01.png`, `image_to_3d` meshy-7.5, geometria 4k, senza texture (`comfy/output/meshy/huscarl_mail_meshy75_4k_shape.glb`, confronto `huscarl_mail_compare.png`). Molto meglio di TRELLIS seed 100: niente buchi, maglia ad anelli leggibile, nodi incisi, rivetti, retro inventato in modo credibile. Mesh: un pezzo solo, chiuso e **pieno** (3,7 M tris, 0 bordi aperti; TRELLIS: 1.431 pezzi a doppia parete bucata) → come scultura per il bake è ottima; come mesh da gioco i pezzi sono fusi, da tagliare. Pettorale con forme un po' femminili. Prossimo (gratis): bake delle normali sullo strato del torso e confronto con la v03.
- [ ] **Basi degli slot con Meshy**: controllare se Meshy dà mesh di base migliori di quelle da script (`gauntlet_base.py`; piedi, testa, torso ancora mancanti) → `docs/character.md` → «Standard dei capi».
- [ ] **Rig migliore del PG con Meshy** (più avanti): valutare `check_rigging` / `rig_model` / animazioni di Meshy rispetto allo scheletro MPFB e ai pacchetti Human (`docs/character.md` → «Locomozione dal pacchetto Human»).

## Verso il giocabile (roadmap)

Giro di gioco completo con segnaposto prima di nuovi asset. Ogni passo aggiunge un anello: raccogli → costruisci → resisti → esplori → raccogli meglio.

1. [x] **Inventario minimo + HUD** (2026-12-09): zaino 6×5 con quantità, oggetti in `data/items/`, Impugna/Riponi, 5 slot rapidi, Attacco solo con armi (`docs/ui.md`, `docs/gameplay.md`). Restano: assegnare gli slot rapidi a mano.
2. [x] **Raccolta** (2026-12-09): pulsante contestuale con l'icona dell'attrezzo, compare vicino a pini e rocce se l'attrezzo è nello zaino; il PG si mette alla distanza del colpo, legno/pietra entrano nello zaino all'impatto, il nodo sparisce all'ultimo colpo (`docs/gameplay.md`). Restano: ceppo basso vero al posto del pino spezzato (caduta fatta; niente ricrescita: i nodi tornano solo rientrando in una mappa che si azzera), oggetti a terra se lo zaino è pieno, controllare a occhio il contatto attrezzo-tronco sui pini veri, moncone delle rocce dopo l'ultimo colpo (fatto su branch `roccia-frantumata`, provato con F5), icone dei minerali di ferro e rame (giacimenti fatti il 2026-12-09).
3. [x] **Raccolta a mano** (2026-12-09): rami e sassi di calcare sparsi nella base (120), si raccolgono senza attrezzo con il pulsante contestuale (icona della mano) e finiscono nello zaino come Legno e Pietra (`docs/gameplay.md` → "Raccolta a mano"). Icone di Legno (tronchetto tagliato) e Pietra (sasso) fatte. Gesto di raccolta fatto (si china e tocca terra, da `HUMAN PACK`). Restano: altre forme di ramo e sasso, dimensione degli stack.
4. [ ] **Un motivo per raccogliere** ← prossimo: prima ricetta/costruzione nella base (fuoco da campo o cassa). Fatto (2026-12-12): crafting minimo di piccone, accetta e lancia da Legno e Pietra (`docs/gameplay.md` → "Crafting", `docs/ui.md`). Provati con F5 il 2026-12-12: barra e suoni (`docs/ui.md` → "Crafting: barra e suoni"), notifica «Creato» e «Raccolto +N» (`docs/ui.md` → "Notifica di creazione"), suoni dello Zaino (`docs/ui.md` → "Suoni dello Zaino"). Restano: strato «fantasy» del suono di fine (lo cerca l'utente), borsa di cuoio provvisoria (licenza Pixabay, non CC0), gesto del crafting, costi e tempi da tarare. Prima costruzione fatta (2026-12-14, da provare con F5): recinto 12×12 con pavimenti e muri in legno segnaposto, smantella con rimborso, casetta iniziale (`docs/gameplay.md` → "Base: costruzione e salvataggio", `docs/ui.md` → "Costruzione"). Prossimo qui: bauli.
5. [ ] **Pressione**: prima il lupo (decisioni prese il 2026-12-14 → `docs/gameplay.md` → «Primo mostro: lupo e pressione»: sistema di nemici a dati, 2 lupi nella base solo la prima volta, zaino perso alla morte, rigenerazione + carne, pelle e carne come bottino, segnaposto poi Meshy); freddo o fame dopo. Prossimo: progetto (scene, segnali, macchina a stati del PG e del lupo) con `godot-brainstorming`.
6. [ ] **Uscire e tornare**: dalla nebbia a una zona generata semplice che si azzera, poi ritorno alla base (mappa del mondo 3D dopo).
7. [x] **Salvataggio minimo** (2026-12-14, da provare con F5): un solo personaggio, zaino, vestiti, arma in mano, posizione e base in `user://save/character.json` (`docs/gameplay.md` → "Base: costruzione e salvataggio"). Chiudere con la X della finestra: Stop (F8) perde gli ultimi 2 s.
8. [ ] **Telefono vero, in parallelo e presto** (vedi "Prove e test"): comandi touch per raccogliere e combattere.

## Prossimi lavori

- [ ] **Ombre delle nuvole anche su alberi e PG** (rinuncia del 2026-12-14 per le prestazioni: oggi scuriscono solo il terreno): da riprovare quando il gioco ha margine sul telefono (dopo alpha-to-coverage, aghi e il resto della strada verso i 60 FPS). Strade e versione Decal (commit `7ba017f`) in `docs/optimization.md` → «Da decidere».

- [ ] **Zaino e Crafting a tutto schermo velato** (come le Impostazioni, 2026-12-14): prima sul canvas (InventarioD, CraftingD), poi in Godot con le misure nel tema (`docs/ui.md` → «Menu a tutto schermo velato»).

- [ ] **Mappa del mondo, seguito** (2026-12-14, branch `feature/world-map`; fatto il giro base → mappa del mondo → zona → ritorno con plastico segnaposto, base a 64 m, zona bosco di pini 48 m → `docs/world.md` → «Mappa del mondo: com'è fatta»): provarla con F5 (uscire nella nebbia, Torna, viaggio, modale, Entra, zona diversa a ogni ingresso, ritorno in base con i tagli rimasti; trascinare e pinch sul telefono); concept e modello del plastico e modellini dei luoghi (`asset-concept`, poi 3D); anteprime delle zone nella modale; icone dei minerali (mancano anche qui); musica che sfuma tra le mappe (autoload); felci e terreno generato nelle zone; teletrasporto del menu cheat verso le zone; scheda «Mappa del mondo» nel canvas UI da rivedere col gioco.

- [ ] **Base persistente e menu cheat** (2026-12-14; fatto, prove headless passate → `docs/gameplay.md` → «Base persistente», «Costruire sopra», `docs/ui.md` → «Menu cheat»): provare con F5 (tagliare un pino nel recinto, costruirci sopra, chiudere e riaprire, F1); ceppo vero `tree_pine_stump` v01 fatto e in gioco (2026-12-14; da guardare con F5: altezza ~0,45 m, anelli del taglio poco leggibili); teletrasporto verso le altre mappe quando esistono.
- [ ] **Costruzione, seguito** (2026-12-14; fatta la prima versione → `docs/gameplay.md` → "Base: costruzione e salvataggio"): provarla con F5 (camera, trascinare il fantasma, smantellare, chiudere e riaprire il gioco); bauli con capacità e limite, poi stazioni; muri che sfumano quando coprono il PG (il muro sud lo copre in parte); porte apribili; modelli veri e icone (`asset-3d`, `asset-icon`), suoni di costruzione e passi sul legno (`asset-sfx`); gesto di costruzione del PG; livello della base e assalti dell'IA (da decidere). Salvataggio: copia di riserva se il file si rovina?

- [ ] **Vento, seguito** (2026-12-11; fatto: pini, aghi e pulviscolo, nebbia → `docs/world.md` → "Vento visibile"): provato con F5 il 2026-12-12; restano: misura sul telefono, vento su vestiti, capelli e barba del PG; erba, cespugli e felci con `tools/godot/import_vegetation.gd` quando arrivano; forza e direzione del vento nei futuri `LightPreset` (es. coperto = più vento).
- [ ] **Correzione colore per luce**: fatta ma spenta di default (`ambience.gd`, `_grade_on`); rivalutarla più avanti con F5 → tasto G, eventualmente ritarando i toni (C forse troppo caldo).
- [ ] **Erba alta da rivalutare** (2026-12-11): texture approvata (`art/concept/environment/plants/grass/plant_grass_tuft_texture_v01.png`), ciuffo a cards provato (`tools/blender/make_plant_cards.py --kind grass`, 30 tris, 0,57 m) ma nella base si confondeva con la texture del terreno. Da rivedere con l'utente: più alta e fitta, punte più chiare, o niente erba 3D. Poi mesh 2 in `terrain_assets.tres` e regole in `_place_ferns` di `bake_base_draft.gd`.
- [ ] **Atmosfera, altre idee** (2026-12-11; dopo ombre di nuvole e contatto a terra; tutte leggere per mobile):
  - ~~felci col vento~~ (fatte: instancer di Terrain3D, `-- --plants` → `docs/world.md` → "Felci a gruppetti"); cespugli bassi allo stesso modo;
  - uccelli/corvi che ogni tanto attraversano il cielo, legati ai canti che già si sentono;
  - foschia bassa a terra solo nella luce B (coperto): pochi piani trasparenti come la nebbia ai bordi, sottile (le trasparenze sovrapposte pesano sul telefono).
  - da evitare su mobile: raggi di luce volumetrici, SSAO, nebbia volumetrica; misurare sul telefono vento, nuvole e particelle.
- [ ] **Luce dinamica per mappa** (2026-12-11; per ora fissa la A per i test, le altre restano in `ambience.gd`). Rendere la luce modulare e scalabile:
  - ogni versione diventa una risorsa `LightPreset` (`data/world/light/*.tres`: sole, cielo, ambiente, tonemap, nebbia), così se ne aggiungono senza toccare il codice;
  - ogni mappa (`GameMap`) ha la sua lista di versioni ammesse con un peso; `Ambience` ne sceglie una a caso a ogni ingresso (zone: nuova a ogni ingresso, coerente col reset; base: da decidere se salvarla);
  - lo stesso formato servirà poi per giorno/notte (passaggio graduale tra due versioni) e meteo (versione + effetti);
  - prima di chiuderla: controllare asset e vestiti sotto tutte le versioni, costo del glow e della nebbia su mobile → `docs/world.md` → "Luce di base".

- [ ] PG consolidato, seguito (2026-12-11; fatti gesti in `data/actions/`, clip di base nel `BodyProfile`, ingressi unici `equip` / `set_wear` → `docs/character.md` → "Dati"): `check_character.gd` controlli anche oggetti e gesti (gesto senza clip, `impact_time` o `chain_at` oltre la durata della clip, attrezzo senza gesto); `docs/character.md` diviso in specifica attuale e storico; misure dei gesti per corpo quando arriva il femminile; **raccolta per tipo di attrezzo**: `ResourceNode.tool` chiede l'oggetto esatto (`player.gd` → `_owns`), quindi un piccone di ferro oggi ha modello e gesto con un solo `.tres` ma non scava ancora la roccia.

- [ ] **Gesti del PG oltre ai colpi** (dalla revisione del PG del 2026-12-11). **Deciso dall'utente il 2026-12-11: colpo subito e morte**, fatti (strato `hit` + `life` nell'albero, `docs/character.md` → "Colpo subito e morte"; provati nel sandbox con H e K il 2026-12-12). Gli altri gesti qui sotto restano fuori finché non servono; la voce resta come promemoria delle considerazioni.
  - **Da decidere**: quali di questi gesti entrano e in che ordine: colpo subito, morte, schivata/rotolata, mangiare e bere, sedersi/dormire, portare carichi, sfoderare/riporre, parata con lo scudo, lancio. Le clip ci sono già tutte nei pacchetti Human (`docs/character.md` → "Cosa prendere dai pacchetti Human").
  - **Perché va deciso adesso**: oggi ogni gesto passa da un solo `OneShot` `strike` in `character_model.gd` (colpi d'attrezzo, affondo, raccolta). Regge un gesto alla volta che si sovrappone alla locomozione; non regge un gesto che ne interrompe un altro (colpo subito a metà picconata), uno stato che resta (morto, seduto), né uno con spostamento (schivata). Serve uno strato in più, e la sua forma dipende da quali gesti vogliamo.
  - **Considerazioni fatte**:
    - Fondamenta da non toccare: retarget sul profilo umanoide, `BodyProfile`, ricette di cottura (`tools/animations.json` + `bake_all.gd`), vestiti con `hides`.
    - Fatto il 2026-12-11 (punti 1–3 della revisione): risorsa «gesto» `ActionData` in `data/actions/` (clip, impatto, ripresa dei colpi di fila, distanza dal bersaglio, dissolvenze; non ancora le mani usate) solo puntata dagli oggetti, con le misure ancora messe a mano (tarate sul bersaglio, la cottura stampa solo il punto d'impatto); clip di base (fermo, camminata, corsa, variazioni) nel `BodyProfile`; un solo ingresso «equipaggia» in `CharacterModel`. I gesti nuovi devono essere altri `ActionData`, senza codice per gesto.
    - Scartato per i colpi: riscrivere l'`AnimationTree` come macchina a stati per tipo d'arma (sposta la complessità nel grafo senza togliere le copie a mano). Per colpo subito/morte/schivata la macchina a stati del PG (gameplay, non animazione) resta invece la candidata: è già prevista col primo mostro (voce Combattimento qui sotto).
    - Per ogni gesto dire: priorità (chi interrompe chi), se blocca il movimento, se è a corpo intero o solo busto, se sposta il PG (root motion o spinta da codice), se è uno stato che resta.
    - Limiti noti: corpo con proporzioni diverse = ricottura (un comando); tipo di gesto davvero nuovo (arco, scudo) = una ricetta di cottura nuova, una volta.
    - Combo e più attacchi per arma: oggi impossibili (`AttackData` non ha clip né tempi); con `ActionData` diventano un elenco di gesti per arma. Decidere se servono.
  - **Uscita attesa**: elenco dei gesti scelti con le risposte sopra in `docs/character.md` (o `docs/gameplay.md` per il combattimento) → Decisioni, e la forma dello strato (skill `godot-prompter:state-machine` / `animation-system` prima di costruirlo).

- [ ] **Personaggio nostro sullo scheletro dei pacchetti Human** (corpo in Blender dal vivo, agganci, clip di lavoro e combattimento dai pacchetti) → `docs/character.md` → "Piano" e "Cosa prendere dai pacchetti Human".

- [ ] Combattimento, dopo le basi (`docs/gameplay.md` → "Combattimento: basi"): particelle del colpo sul manichino (e sui mostri; suono fatto e approvato a orecchio con F5 il 2026-12-14); barra del nemico agganciato in alto al centro (`docs/ui.md`); macchina a stati del PG col primo mostro (colpo subito, schivata, morte); rivedere lampo e oscillazione del manichino.
- [ ] Outfit: rifinitura per realismo e coesione (fatti ombre di contatto, passata di colore e materiali stoffa/cuoio; prossimi pezzi che cambiano la sagoma, ossa a molla) → `docs/character.md` → Piano → "Outfit: rifinitura".
- [ ] **Standard dei capi, seguito** (2026-12-13 → `docs/character.md` → «Standard dei capi»):
  - prima prova dello standard su un capo a pezzi rigidi nuovo (riuscita = passa `WEAR ok` e il viewer senza ritocchi a mano): gli stivali `huscarl` sono stati fatti col metodo Meshy (`--slot feet`, 2026-12-14, in prova), quindi la base dei piedi (gambale = anello del polsino in un modulo comune, poi `SAME ok` sui bracciali v03) resta da costruire col primo stivale a piastre fatto con lo standard;
  - `ARMOR_CLEAR` deve muovere tutta l'armatura: oggi solo gli anelli (polsino e pezzi sopra); campana, piastre delle dita e i pezzi di `armor_plates.py` hanno scostamenti propri. Nelle basi nuove ogni scostamento = `ARMOR_CLEAR` + di più; per i bracciali approvati sarebbe una versione nuova (mesh diversa), da decidere; tenere l'orlo nella finestra dei guanti anche allargando;
  - comando per i capi misti (pezzi di una base sopra uno strato morbido), con la base del torso o delle gambe: da dove si misura la distanza dei pezzi, come entra in `bake_wear.py`, quando cade l'ok sul grigio → skill `asset-outfit` → `references/pezzi-rigidi.md` → «Capo misto»;
  - ombre di contatto tra capi negli outfit colorati da UltraTex: la passata finale (`shade_outfit.py`) ricolora, serve un modo solo-AO; da decidere al primo outfit nuovo completo;
  - spessore dei bordi dello strato morbido (orli, polsini, scollo: tipo B del passo 1b): oggi dalla normal map, manca lo strumento;
  - provare il «concept sopra la base» (render grigio della base come partenza di `asset-edit`) e confermare o togliere la nota al passo 0 della skill;
  - basi mancanti, una per volta quando serve il capo: elmo (prima la linea del collo), pezzi del torso (pettorale, falde, cintura; spallacci da rifare su un osso), ginocchiere, mantello;
  - `wear_check.py`: aggiungere una posa di colpo se un capo passa il controllo ma buca nei colpi; oggi riposo e due fotogrammi di corsa;
  - più avanti: un capo morbido senza TRELLIS (sagoma da script, pieghe dal colore) per decidere se togliere il passo.
- [ ] Outfit `base`: ricontrollare in gioco stivali e fasce/guanti v01 (approvati "per ora" il 2026-12-11): resa dalla camera di gioco, colpi di piccone e accetta, gambale nello sbuffo delle braghe in corsa; guanti: cinghia rossastra, punta vicino al pollice → `docs/character.md` → Vestiti.
- [ ] Icone delle varianti di ogni modello 3D (`asset-icon`).
- [ ] Rarità degli oggetti, per tutti gli oggetti (più avanti): livelli, aspetto nello Zaino, effetto su statistiche e materiali, campo nei dati → `docs/gameplay.md` → "Da decidere". Per i vestiti: bonus dell'outfit completo e `.tres` dell'outfit → `docs/character.md` → "Da decidere".
- [ ] Pino: variante `tall` con `tools/blender/make_pine_boughs.py`; concept `tall`/`dead`/`broken` da riallineare allo stile rado. (Vento sugli alberi fatto il 2026-12-11 → `docs/world.md` → "Vento visibile".)
- [ ] Oggetti bassi per riempire la base (in ordine di resa; felci fatte, erba da rivalutare): ciuffi d'erba alta (anche come mesh del terreno in Terrain3D), cespugli, ceppi, tronchi a terra, fiori; poi in `tools/godot/bake_base_draft.gd` (`docs/world.md`).
- [ ] Texture del sentiero per la prima mappa (`asset-texture`): forse superata, la base ora non ha sentieri disegnati.
- [ ] Modello 3D dell'accetta (`asset-3d`); varianti di materiale.
- [ ] Skill per kit modulari d'ambiente (catacombe…).
- [ ] Personaggio vero con scheletro e animazioni (piano in `docs/character.md`); animazioni da fermo/camminata con un attrezzo in mano; mano sinistra sul manico nelle animazioni d'azione a due mani.
- [ ] Interfaccia: `Theme` in Godot (`docs/ui.md`).
- [x] Schermata Impostazioni: Audio (Generale, Musica, Effetti, Ambiente con slider e muto, salvati in `user://settings.cfg`), ingranaggio in alto a destra ed Esc (2026-12-12) → `docs/ui.md` → "Impostazioni in Godot". Da provare con F5; cosa aggiungere dopo: `docs/ui.md` → Da decidere.
- [x] (provato con F5 il 2026-12-12) Ricontrollare il ritmo dei colpi di fila: accetta ogni 0,9 s (prima 1,33), piccone ogni 1,2 s (prima 1,63). Se è troppo veloce, abbassare `chain_from` (o alzare `chain_at`) in `data/actions/*.tres` per ripartire più indietro nella carica (`docs/gameplay.md` → Raccolta).
- [ ] Rifinitura leggera dei giacimenti di ferro e rame (accettati così il 2026-12-09, da rivedere più avanti): dalla camera di gioco (12 m) il minerale si legge ma è piccolo, valutare alone più largo o cristalli più grandi (`halo_radius`, `socket_radius` nei materiali in `assets/environment/rocks/ore/`, misure in `tools/blender/make_ore_lump.py`); sul fianco ripido della roccia qualche blocchetto sporge dal bordo della cavità (`docs/gameplay.md` → "Rocce = giacimenti").
- [x] (provato con F5 il 2026-12-12) Verificare con F5 la reazione ai colpi (schegge, polvere, oscillazione del pino) e regolarla a occhio: quantità, misure e colori in `game/systems/harvest/hit_fx_*.tscn`, punto d'uscita e oscillazione nelle scene di pini e rocce (`hit_height`, `hit_radius`, `sway_deg`). Sentire con F5 i suoni delle rocce (colpo, detriti, rottura: volume del bus `SFX`, sincronia con l'impatto e con i pezzi) e dei pini (colpo d'accetta, schegge: `debris_volume_db`; caduta da 2,4 s, sincronia già regolata a orecchio: resta `fall_volume_db`) → `docs/gameplay.md` → "Suono del colpo".
- [ ] Rifinitura della caduta del pino (facoltativa, più avanti): qualche particella di aghi/polvere quando tocca terra, con un `GPUParticles3D` senza asset nuovi (`game/systems/harvest/resource_node.gd` → `_fall`).

- [ ] `tools/godot/bake_base_draft.gd`, rifacimento completo (`--force`): salva la scena dopo che i `_ready` di alberi e giacimenti sono già passati (rotazione casuale del modello, dati copiati dal `DepositData`), che finirebbero scritti in ogni istanza di `base.tscn`. Prima di rilanciarlo, scrivere i nodi nel testo della scena come fa `_write_pickups`.

## Pipeline asset

- [ ] **Valutare Pixal3D come motore image→3D alternativo a TRELLIS.2.**
  Il template ComfyUI `3d_pixal3d_trellis2_image_to_model` supporta entrambi; abbiamo tenuto solo TRELLIS.2.
  Quando può servire: se TRELLIS.2 dà forme poco fedeli al concept (Pixal3D stima la camera con MoGe e allinea meglio la geometria all'immagine).
  Per provarlo: scaricare `pixal3d_int8_convrot.safetensors` (5,2 GB, `models/diffusion_models`, da huggingface.co/Comfy-Org/Pixal3D) e `moge_2_vitl_normal_fp16.safetensors` (631 MB, `models/geometry_estimation`, da huggingface.co/Comfy-Org/MoGe); riscaricare il template e confrontare sullo stesso concept.

- [ ] **Rivedere il budget complessivo del gioco** quando sapremo quanti modelli e asset ci saranno (oggetti × varianti di materiale, ambiente, personaggi).
  Oggi: budget per singolo modello in `art/style-guide.md` → "Budget modelli 3D" (piccone 0,22 MB). APK Android di debug 99 MB il 2026-12-14 (`tools/godot/export_android.sh`; 143 MB con tutte le risorse): circa metà sono texture ETC2 1024² da 1,4 MB l'una, soprattutto normal map dei capi; prima leva: normal map a 512 sul mobile. Da stimare: VRAM per scena.
  Leve se si sfora: atlas di texture condivise tra oggetti simili, varianti di materiale che riusano la mesh e cambiano solo il colore, `size_limit` delle texture nell'import di Godot, LOD sugli oggetti grandi.

- [ ] **Passi**: sentire con F5 i passi sull'erba (volume `volume_db` di `Footsteps` in `player.tscn`, a tempo coi piedi); sentire anche il sottobosco (7 passi a strati: erba + scricchiolio) e decidere la terra (per ora usa l'erba) → `docs/gameplay.md` → "Passi".
- [ ] **Provare almeno una volta gli effetti sonori generati in locale** (Stable Audio Open 1.0 in ComfyUI, già supportato di serie; alternativa MMAudio per i suoni di contatto).
  Perché: oggi gli impatti (piccone, accetta) usano campioni CC0 registrati con variazione in Godot (`AudioStreamRandomizer`); ACE-Step, che usiamo per la musica, non va bene per gli effetti (fa solo musica).
  Test: generare ~8 colpi di piccone su roccia, tenere i 3 migliori, ripulirli (taglio, dissolvenza di 2–5 ms) e confrontarli in gioco con F5 contro i campioni CC0. Se non si sente la differenza, usare la generazione anche per ambienti e loop (vento, fuoco, acqua), dove rende meglio.
  Licenza: Stability AI Community License (gratuita sotto 1 M$ di ricavi annui).

## Addon da valutare

Regola in `CLAUDE.md` → "Addon Godot: segnalali sempre".

- [ ] **Terrain3D** (github.com/TokisanGames/Terrain3D) — *installato e abilitato (v1.1.0, 2026-12-08), provato in `playground/terrain_test`, su git con le librerie in LFS*.
  Perché: serve per il terreno della prima mappa (texture erba/terra/sottobosco/sentiero).
  Come aiuta: si dipingono i materiali a pennello nell'editor, si fondono in base alla height, LOD e scultura del terreno inclusi.
  Costo: GDExtension in C++, supporta il renderer Mobile, licenza MIT. Alternativa: mesh piana con shader di splatmap a 4 texture.

## Prove e test

- [ ] **Dettaglio per materiale sui vestiti** (provato e messo da parte il 2026-12-12): texturine da 256 px ripetute (maglia, piastra, cuoio, tessuto) in una `Texture2DArray`, scelte da una maschera dei materiali e mescolate soprattutto nelle normali; una sola draw call, ~200 KB per tutti i capi. Pronti: shader `game/player/wear_detail.gdshader` (scrive anche lo stencil della sagoma) e `tools/wear_detail_tiles.py` (texturine procedurali). Sul torso huscarl il guadagno era minimo (UltraTex dipinge già la maglia; alla camera di gioco il PG è ~60 px e non si vede nulla): riprovarlo sui capi piatti di tessuto e cuoio (braghe, tunica) e per le viste da vicino (inventario col PG in 3D). Ammorbidire il colore sotto la maglia sfocava anche fibbia e cintura: non farlo.
- [ ] **Prova su telefono vero** (su PC, RTX 5070, `terrain_test` fa ~120 FPS col renderer Mobile): preset di export Android (SDK, template, keystore di debug) + deploy con un clic dall'editor; nel preset escludere `playground/*` ma fare un preset "playground" che parte da `sandbox/sandbox.tscn` (terreno + personaggio col joystick virtuale) per misurare gli FPS e provare i controlli touch sul dispositivo.
