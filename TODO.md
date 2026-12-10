# TODO

Idee e lavori rimandati. Lo stato del lavoro corrente sta in `CLAUDE.md` → "Stato del lavoro".

## Verso il giocabile (roadmap)

Giro di gioco completo con segnaposto prima di nuovi asset. Ogni passo aggiunge un anello: raccogli → costruisci → resisti → esplori → raccogli meglio.

1. [x] **Inventario minimo + HUD** (2026-12-09): zaino 6×5 con quantità, oggetti in `data/items/`, Impugna/Riponi, 5 slot rapidi, Attacco solo con armi (`docs/ui.md`, `docs/gameplay.md`). Restano: assegnare gli slot rapidi a mano.
2. [x] **Raccolta** (2026-12-09): pulsante contestuale con l'icona dell'attrezzo, compare vicino a pini e rocce se l'attrezzo è nello zaino; il PG si mette alla distanza del colpo, legno/pietra entrano nello zaino all'impatto, il nodo sparisce all'ultimo colpo (`docs/gameplay.md`). Restano: scritta «+2 Legno», ceppo basso vero al posto del pino spezzato (caduta fatta; niente ricrescita: i nodi tornano solo rientrando in una mappa che si azzera), oggetti a terra se lo zaino è pieno, controllare a occhio il contatto attrezzo-tronco sui pini veri, moncone delle rocce dopo l'ultimo colpo (fatto su branch `roccia-frantumata`, provato con F5), icone dei minerali di ferro e rame (giacimenti fatti il 2026-12-09).
3. [x] **Raccolta a mano** (2026-12-09): rami e sassi di calcare sparsi nella base (120), si raccolgono senza attrezzo con il pulsante contestuale (icona della mano) e finiscono nello zaino come Legno e Pietra (`docs/gameplay.md` → "Raccolta a mano"). Icone di Legno (tronchetto tagliato) e Pietra (sasso) fatte. Gesto di raccolta fatto (si china e tocca terra, da `HUMAN PACK`). Restano: altre forme di ramo e sasso, dimensione degli stack.
4. [ ] **Un motivo per raccogliere** ← prossimo: prima ricetta/costruzione nella base (fuoco da campo o cassa).
5. [ ] **Pressione**: una statistica di sopravvivenza (freddo o fame) o un primo mostro (lupo) con la lancia; vita e morte del PG. Prima decidere in `docs/gameplay.md` → "Da decidere" (statistiche, comandi di combattimento su mobile, cosa si perde alla morte).
6. [ ] **Uscire e tornare**: dalla nebbia a una zona generata semplice che si azzera, poi ritorno alla base (mappa del mondo 3D dopo).
7. [ ] **Salvataggio minimo**: inventario e stato della base.
8. [ ] **Telefono vero, in parallelo e presto** (vedi "Prove e test"): comandi touch per raccogliere e combattere.

## Prossimi lavori

- [ ] **Personaggio nostro sullo scheletro dei pacchetti Human** (corpo in Blender dal vivo, agganci, clip di lavoro e combattimento dai pacchetti) → `docs/character.md` → "Piano" e "Cosa prendere dai pacchetti Human".

- [ ] Icone delle varianti di ogni modello 3D (`asset-icon`).
- [ ] Pino: variante `tall` con `tools/blender/make_pine_boughs.py`; concept `tall`/`dead`/`broken` da riallineare allo stile rado; vento sugli alberi in Godot.
- [ ] Oggetti bassi per riempire la base (in ordine di resa): ciuffi d'erba alta (anche come mesh del terreno in Terrain3D), cespugli, felci, ceppi, tronchi a terra, fiori; poi in `tools/godot/bake_base_draft.gd` (`docs/world.md`).
- [ ] Texture del sentiero per la prima mappa (`asset-texture`): forse superata, la base ora non ha sentieri disegnati.
- [ ] Modello 3D dell'accetta (`asset-3d`); varianti di materiale.
- [ ] Skill per kit modulari d'ambiente (catacombe…).
- [ ] Personaggio vero con scheletro e animazioni (piano in `docs/character.md`); animazioni da fermo/camminata con un attrezzo in mano; mano sinistra sul manico nelle animazioni d'azione a due mani.
- [ ] Interfaccia: `Theme` in Godot (`docs/ui.md`).
- [ ] Schermata Impostazioni (non esiste ancora) con slider del volume della musica, poi effetti e generale: agisce sul bus `Music` (`AudioServer.set_bus_volume_db` con `linear_to_db`, a zero muto), valore salvato e ricaricato all'avvio. Oggi il volume è fisso a -24 dB in `default_bus_layout.tres` (skill `godot-prompter:audio-system` → audio settings).
- [ ] Ricontrollare il ritmo dei colpi di fila: accetta ogni 0,9 s (prima 1,33), piccone ogni 1,2 s (prima 1,63). Se è troppo veloce, abbassare `chain_from` (o alzare `chain_at`) in `data/items/tools/*.tres` per ripartire più indietro nella carica (`docs/gameplay.md` → Raccolta).
- [ ] Rifinitura leggera dei giacimenti di ferro e rame (accettati così il 2026-12-09, da rivedere più avanti): dalla camera di gioco (12 m) il minerale si legge ma è piccolo, valutare alone più largo o cristalli più grandi (`halo_radius`, `socket_radius` nei materiali in `assets/environment/rocks/ore/`, misure in `tools/blender/make_ore_lump.py`); sul fianco ripido della roccia qualche blocchetto sporge dal bordo della cavità (`docs/gameplay.md` → "Rocce = giacimenti").
- [ ] Verificare con F5 la reazione ai colpi (schegge, polvere, oscillazione del pino) e regolarla a occhio: quantità, misure e colori in `game/systems/harvest/hit_fx_*.tscn`, punto d'uscita e oscillazione nelle scene di pini e rocce (`hit_height`, `hit_radius`, `sway_deg`). Sentire con F5 i suoni delle rocce (colpo, detriti, rottura: volume del bus `SFX`, sincronia con l'impatto e con i pezzi) → `docs/gameplay.md` → "Suono del colpo".
- [ ] **Suoni dell'accetta sui pini**, con lo stesso metodo usato per le rocce (`docs/gameplay.md` → "Suono del colpo"):
  1. Colpo: una registrazione CC0 di accetta su tronco con molti colpi in fila (Freesound, filtro CC0; la scarica l'utente in `C:\Users\Zzino\Downloads\Game Dev\free sounds\`), esportata con `tools/audio/export_hits.py`, colpi scelti a orecchio dall'utente → `hit_sound` dei pini (`AudioStreamRandomizer`, tono ±3 %).
  2. Schegge e aghi che cadono a ogni colpo, bassi e sfumati come i detriti delle rocce → `debris_sound` / `debris_volume_db`.
  3. Albero che cade: scricchiolio quando inizia a piegarsi e schianto quando tocca terra (~1,3 s, `_fall` in `resource_node.gd`), montati sui tempi dell'animazione come la rottura della roccia. Assorbe il suono di schianto della voce sotto.
  Ripiego se manca una registrazione: `impactWood_*` del pacchetto Kenney in `C:\Users\Zzino\Downloads\Game Dev\kenney_impact-sounds\`.
- [ ] Rifinitura della caduta del pino (facoltativa, più avanti): suono di schianto e qualche particella di aghi/polvere quando tocca terra, con un `GPUParticles3D` senza asset nuovi (`game/systems/harvest/resource_node.gd` → `_fall`).

- [ ] `tools/godot/bake_base_draft.gd`, rifacimento completo (`--force`): salva la scena dopo che i `_ready` di alberi e giacimenti sono già passati (rotazione casuale del modello, dati copiati dal `DepositData`), che finirebbero scritti in ogni istanza di `base.tscn`. Prima di rilanciarlo, scrivere i nodi nel testo della scena come fa `_write_pickups`.

## Pipeline asset

- [ ] **Valutare Pixal3D come motore image→3D alternativo a TRELLIS.2.**
  Il template ComfyUI `3d_pixal3d_trellis2_image_to_model` supporta entrambi; abbiamo tenuto solo TRELLIS.2.
  Quando può servire: se TRELLIS.2 dà forme poco fedeli al concept (Pixal3D stima la camera con MoGe e allinea meglio la geometria all'immagine).
  Per provarlo: scaricare `pixal3d_int8_convrot.safetensors` (5,2 GB, `models/diffusion_models`, da huggingface.co/Comfy-Org/Pixal3D) e `moge_2_vitl_normal_fp16.safetensors` (631 MB, `models/geometry_estimation`, da huggingface.co/Comfy-Org/MoGe); riscaricare il template e confrontare sullo stesso concept.

- [ ] **Rivedere il budget complessivo del gioco** quando sapremo quanti modelli e asset ci saranno (oggetti × varianti di materiale, ambiente, personaggi).
  Oggi: budget per singolo modello in `art/style-guide.md` → "Budget modelli 3D" (piccone 0,22 MB). Da stimare: peso dell'APK e VRAM per scena.
  Leve se si sfora: atlas di texture condivise tra oggetti simili, varianti di materiale che riusano la mesh e cambiano solo il colore, `size_limit` delle texture nell'import di Godot, LOD sugli oggetti grandi.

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

- [ ] **Prova su telefono vero** (su PC, RTX 5070, `terrain_test` fa ~120 FPS col renderer Mobile): preset di export Android (SDK, template, keystore di debug) + deploy con un clic dall'editor; nel preset escludere `playground/*` ma fare un preset "playground" che parte da `sandbox/sandbox.tscn` (terreno + personaggio col joystick virtuale) per misurare gli FPS e provare i controlli touch sul dispositivo.
