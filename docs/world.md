# Mondo — base, zone, viaggio

Panoramica e flusso in [ARCHITECTURE.md](ARCHITECTURE.md). Loot, dungeon e mostri in [gameplay.md](gameplay.md).

## In breve

Il mondo è fatto di mappe separate. La **base** è la prima mappa, dove il PG nasce e torna. Le **zone** sono le altre mappe: ognuna ha un tipo (bosco fitto, terreno roccioso…), una difficoltà e i suoi mostri, ed è generata diversa a ogni ingresso. Si esce da una mappa entrando nella **nebbia** ai bordi e si sceglie dove andare sulla **mappa del mondo**, un plastico 3D in miniatura.

## Decisioni

- **Base disegnata a mano** (non generata): è il primo luogo che il giocatore vede, serve controllo totale e nessun sistema di generazione da scrivere adesso. La generazione serve dopo, per le zone. Terreno salvato in `game/world/base/terrain_data/`, alberi e rocce come nodi in `game/world/base/base.tscn`. La prima versione è una bozza generata una volta da `tools/godot/bake_base_draft.gd` (rifiuta di sovrascrivere senza `--force`), da ritoccare nell'editor.
- **Proporzioni dell'inquadratura** (2026-12-09, su uno screenshot di riferimento dell'utente): camera a 14,5 m (era 12), inclinazione 55°, fov 40; il PG è alto ~75 px su 720 (~1/9 dello schermo), una roccia larga ~1,3 volte l'altezza del PG a schermo, un albero ~3,5–4 volte. Misurato con uno script che avvia `main.tscn` a 1600×716 e proietta i bounding box. PG più lento: 3,2 m/s (era 3,9, la velocità della corsa; ora la locomozione fonde camminata e corsa).
- **Alberi radi, bassi, come nodi risorsa** (2026-12-09): niente foresta fitta. Un albero è alto circa 4,8 m (circa 2,7 volte il PG; 2026-12-09: abbassati da 6 m perché alcuni coprivano troppo mappa e PG: nelle scene `game/world/tree_pine/*.tscn` il `Model` ha scala Y 0,8, il tronco resta largo uguale così il taglio d'accetta non cambia; variazione casuale nella base ristretta da 0,8–1,2 a 0,9–1,1, anche in `bake_base_draft.gd`; da valutare: albero che si dirada quando copre il PG), con tronco visibile fino in cima, pochi palchi staccati e rami secchi che sporgono; sulla mappa stanno distanziati, messi dove servono come risorsa. Perché: dalla camera dall'alto una chioma fitta e alta copre il PG e il terreno. Modello: `tree_pine_base_model_v02`, fatto con `tools/blender/make_pine_boughs.py` (rami portanti in geometria + ciuffi di aghi a cards).
- **Base piena e casuale, niente radura né sentiero** (2026-12-09): terreno a chiazze di erba, terra e sottobosco amalgamate su tutta la mappa (sentieri non disegnati, solo terra che affiora); pochi elementi distribuiti bene: Poisson con distanza minima 5,5 m, gruppetti e spazi radi dal rumore, pini 60% verdi / 20% secchi / 20% spezzati, rocce spesso ai piedi degli alberi; uno di ogni pino sempre nell'inquadratura iniziale. Perché: la base serve anche da vetrina degli elementi mentre li sviluppiamo, e il riferimento di genere (survival isometrico nordico) ha terreno vario e oggetti ovunque, non un bosco ad anello. La pienezza verrà dagli oggetti bassi (ceppi, tronchi a terra, cespugli, felci, ciuffi d'erba), non da alberi più fitti.
- **Dimensione della base (provvisoria)**: 96×96 m giocabili; nebbia da 44 m dal centro, uscita a 50 m, muro invisibile a 54 m finché non c'è la mappa del mondo.
- **Il personaggio non sta nella mappa**: `game/main/main.tscn` tiene PG, camera e interfaccia e carica la mappa come figlia (`GameMap`: terreno, oggetti, `SpawnPoint`, segnale `exit_reached`). Così al cambio di mappa il PG resta lo stesso.
- **Nebbia ai bordi con strati trasparenti** (`game/world/map_edge/`): col renderer Mobile non ci sono nebbia volumetrica né FogVolume; in più nebbia di profondità leggera nell'`Environment` (`game/world/ambience/`).
- **Musica di ogni mappa nella sua scena** (2026-12-09): nodo `Music` (`MusicPlayer`, `game/systems/audio/music_player.gd`) con la scaletta della mappa; suona i brani in ordine, all'infinito, con dissolvenza incrociata di 8 s (entrata del primo 4 s). Volume di sottofondo sul bus `Music` a -24 dB (`default_bus_layout.tres`), brani normalizzati a -16 LUFS. Base: `music_base_a_v01` e `music_base_b_v01` (ACE-Step, orchestrale fantasy in stile Skyrim/Crimson Desert, `assets/audio/music/base/`). Scartati `AudioStreamPlaylist` (dissolvenza pensata per ~1 s) e un autoload (una sola mappa): con il cambio di mappa la musica passerà a un autoload che sfuma da una mappa all'altra.
- **Base persistente**: il PG si muove liberamente; i mostri ci sono solo al primo ingresso e, uccisi, non tornano più. Lo stato della base si salva.
- **Zone che si azzerano**: uscendo e rientrando si rigenera tutto, loot compreso. Perché: rigiocabilità e salvataggio leggero (la zona non si salva).
- **Generazione con punti fissi**: ogni zona ha un tipo che fissa alcune cose (es. bioma, presenza di un dungeon, punti di ingresso) e il resto viene da un seed nuovo a ogni ingresso.
- **Zone diverse per tipo e difficoltà**: terreno, vegetazione, mostri e loot dipendono dal tipo di zona e dal livello di difficoltà.
- **Uscita dalla nebbia**: ai bordi di ogni mappa c'è nebbia; entrandoci si esce dalla mappa e si apre la mappa del mondo.
- **Mappa del mondo 3D in miniatura**: ogni luogo è un piccolo modello che ne mostra il carattere (una zona boscosa è un boschetto, una rocciosa un gruppo di rocce).
- **Tipo di zona = una definizione in `data/`** (`data/biomes/…` o simile): terreno, vegetazione, mostri, tabelle di loot, difficoltà, modellino per la mappa del mondo. Aggiungere una zona nuova = aggiungere dati, non codice.
- **Suoni d'ambiente a strati, nella scena di ogni mappa** (2026-12-10): nodo `AmbientSound` (`AmbiencePlayer`, `game/systems/audio/ambience_player.gd`) con tre strati, ognuno facoltativo: **letto** in loop (vento, non posizionale, volume che sale e scende piano di ±2 dB), **raffiche** ogni 15–40 s a volume casuale, **uccelli** come canti singoli in un punto casuale a 6–24 m dalla camera (`AudioStreamPlayer3D`: più lontano = più piano e ovattato; 40% di probabilità che lo stesso uccello ricanti subito dallo stesso punto, intonazione ±4%). Bus `Ambience` a -20 dB (abbassato da -12 in due passi dopo i primi ascolti). Una mappa senza uccelli (dungeon, neve) lascia vuoto lo strato. Base: `amb_wind_pine_loop` (96 s), `amb_gust_01–04`, `amb_bird_01–14` in `assets/third_party/freesound/ambience/`, registrazioni CC0 di Freesound montate da `tools/audio/build_ambience_base.py`. Scartati: un solo file in loop con tutto dentro (si sente il giro che si ripete), la generazione (uccelli finti; resta da provare sul vento, `TODO.md`), riverbero sul bus (costo su mobile). Da aggiungere se servono: picchio e corvo (registrazioni a parte), suoni locali 3D (pini secchi, falò, acqua), variante notturna. Col cambio di mappa andrà in un autoload insieme alla musica.

## Da decidere

- Quante zone all'inizio e con quali tipi (prima ipotesi: bosco fitto, terreno roccioso)?
- Come cresce la difficoltà: per zona fissa, per distanza dalla base, a scelta del giocatore?
- Cosa è fisso in ogni zona: forma della mappa, punti di ingresso, dungeon, luoghi speciali?
- La nebbia chiede conferma prima di uscire? Si può uscire con mostri vicini?
- Le zone si sbloccano (esplorazione, livello, oggetti) o sono tutte disponibili subito?
- Il viaggio costa qualcosa (tempo, fame, freddo)?
- Dimensione di una zona rispetto alle prestazioni su mobile (Terrain3D, densità di oggetti).

## Piano

1. ~~Terreno di prova con Terrain3D e texture erba, terra, sottobosco (`playground/terrain_test`).~~
2. ~~Base di prova: una mappa con nebbia ai bordi e uscita~~ (`game/world/base/`, avviata da `main.tscn`; pini col modello vero `tree_pine_base_model_v02` tramite `game/world/tree_pine/tree_pine.tscn`, rocce col giacimento `rock_limestone_base_model_v02` tramite `game/world/rock/rock.tscn` (dal 2026-12-09; prima segnaposto), una su dieci di ferro (`rock_iron.tscn`) e una su dieci di rame (`rock_copper.tscn`), scelte da `bake_base_draft.gd`, l'uscita per ora scrive solo un messaggio). Rifatta il 2026-12-09 piena e casuale (vedi Decisioni) con i pini `base`, `dead`, `broken` (`tree_pine.tscn`, `tree_pine_dead.tscn`, `tree_pine_broken.tscn`). Dal 2026-12-09 anche 120 rami e sassi da raccogliere a mano in `Props/Pickups` (`bake_base_draft.gd -- --pickups` li rifà senza toccare il resto). Da fare: oggetti bassi per riempire (ceppi, tronchi a terra, cespugli, felci, ciuffi d'erba), ritocco a mano.
3. Cambio di mappa: base → mappa del mondo → zona → ritorno, con il PG che mantiene il suo stato. La musica sfuma da una mappa all'altra (portare `MusicPlayer` in un autoload).
4. Prima zona generata da seed (un tipo solo), che si rigenera a ogni ingresso.
5. Mappa del mondo 3D con i modellini dei luoghi.
