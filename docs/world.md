# Mondo — base, zone, viaggio

Panoramica e flusso in [ARCHITECTURE.md](ARCHITECTURE.md). Loot, dungeon e mostri in [gameplay.md](gameplay.md).

## In breve

Il mondo è fatto di mappe separate. La **base** è la prima mappa, dove il PG nasce e torna. Le **zone** sono le altre mappe: ognuna ha un tipo (bosco fitto, terreno roccioso…), una difficoltà e i suoi mostri, ed è generata diversa a ogni ingresso. Si esce da una mappa entrando nella **nebbia** ai bordi e si sceglie dove andare sulla **mappa del mondo**, un plastico 3D in miniatura.

## Decisioni

- **Base disegnata a mano** (non generata): è il primo luogo che il giocatore vede, serve controllo totale e nessun sistema di generazione da scrivere adesso. La generazione serve dopo, per le zone. Terreno salvato in `game/world/base/terrain_data/`, alberi e rocce come nodi in `game/world/base/base.tscn`. La prima versione è una bozza generata una volta da `tools/godot/bake_base_draft.gd` (rifiuta di sovrascrivere senza `--force`), da ritoccare nell'editor.
- **Dimensione della base (provvisoria)**: 96×96 m giocabili; nebbia da 44 m dal centro, uscita a 50 m, muro invisibile a 54 m finché non c'è la mappa del mondo.
- **Il personaggio non sta nella mappa**: `game/main/main.tscn` tiene PG, camera e interfaccia e carica la mappa come figlia (`GameMap`: terreno, oggetti, `SpawnPoint`, segnale `exit_reached`). Così al cambio di mappa il PG resta lo stesso.
- **Nebbia ai bordi con strati trasparenti** (`game/world/map_edge/`): col renderer Mobile non ci sono nebbia volumetrica né FogVolume; in più nebbia di profondità leggera nell'`Environment` (`game/world/ambience/`).
- **Base persistente**: il PG si muove liberamente; i mostri ci sono solo al primo ingresso e, uccisi, non tornano più. Lo stato della base si salva.
- **Zone che si azzerano**: uscendo e rientrando si rigenera tutto, loot compreso. Perché: rigiocabilità e salvataggio leggero (la zona non si salva).
- **Generazione con punti fissi**: ogni zona ha un tipo che fissa alcune cose (es. bioma, presenza di un dungeon, punti di ingresso) e il resto viene da un seed nuovo a ogni ingresso.
- **Zone diverse per tipo e difficoltà**: terreno, vegetazione, mostri e loot dipendono dal tipo di zona e dal livello di difficoltà.
- **Uscita dalla nebbia**: ai bordi di ogni mappa c'è nebbia; entrandoci si esce dalla mappa e si apre la mappa del mondo.
- **Mappa del mondo 3D in miniatura**: ogni luogo è un piccolo modello che ne mostra il carattere (una zona boscosa è un boschetto, una rocciosa un gruppo di rocce).
- **Tipo di zona = una definizione in `data/`** (`data/biomes/…` o simile): terreno, vegetazione, mostri, tabelle di loot, difficoltà, modellino per la mappa del mondo. Aggiungere una zona nuova = aggiungere dati, non codice.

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
2. ~~Base di prova: una mappa con nebbia ai bordi e uscita~~ (`game/world/base/`, avviata da `main.tscn`; alberi e rocce segnaposto, l'uscita per ora scrive solo un messaggio). Da fare: ritocco a mano del terreno e della disposizione, modelli veri di pino e rocce.
3. Cambio di mappa: base → mappa del mondo → zona → ritorno, con il PG che mantiene il suo stato.
4. Prima zona generata da seed (un tipo solo), che si rigenera a ogni ingresso.
5. Mappa del mondo 3D con i modellini dei luoghi.
