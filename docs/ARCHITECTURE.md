# Architettura del gioco — da qui si parte

Visione d'insieme del gioco e indice dei documenti di dettaglio. Si aggiorna quando cambia lo stato di un'area o una decisione di questa pagina.

## Il gioco in breve

- Survival fantasy nordico (vichingo) per mobile, camera isometrica dall'alto, Godot 4.7 (renderer Mobile).
- Si crea il personaggio, si parte da una **base** che si rende propria, si esce a esplorare **zone** generate ogni volta diverse per raccogliere risorse, loot e affrontare mostri, si torna alla base.
- Single player (per ora).
- **Aggancio: farsi un nome** (dal 2026-12-22: la spina è la progressione, non l'inverno) → [progression.md](progression.md), accanto alla promessa «gratuito, niente grind, niente pay-to-win» (acquisti solo estetici) → `TODO.md` → «Aggancio del gioco».
- Ispirazione: la **struttura di gioco** di Frostborn (base persistente, zone che si azzerano, loot sparso e dungeon). Solo le meccaniche: nomi, personaggi, grafica e musica sono nostri.

## Flusso di gioco

```
Creazione PG ──► Base (prima mappa)
                  │  esci nella nebbia ai bordi
                  ▼
               Mappa del mondo (3D, in miniatura)
                  │  scegli un luogo
                  ▼
               Zona (generata) ──► nebbia ai bordi ──► Mappa del mondo ──► Base o altra zona
                  │  chi porta il sigillo
                  ▼
               Tumulo (tre ali a caso, il re in fondo) ──► una terra nuova sulla mappa
```

## Cosa resta e cosa si azzera

La decisione che regge il resto: da qui dipendono salvataggio, generazione e caricamento delle scene.

| | Base | Zone |
|---|---|---|
| Mappa | sempre la stessa | generata da un seed + elementi fissi |
| Mostri | solo la prima volta; uccisi, non tornano | ricompaiono a ogni ingresso |
| Loot e risorse | restano come lasciati | si azzerano a ogni ingresso |
| Costruzioni del giocatore | salvate | — |
| Nel salvataggio | stato completo della mappa | niente (al massimo "zona già scoperta") |

Sempre salvati: personaggio (aspetto, equipaggiamento, inventario, statistiche) e stato della base.

## Sistemi

| Sistema | Documento | Codice | Stato |
|---|---|---|---|
| Personaggio (corpo, aspetto, vestiti) | [character.md](character.md) | `game/player/` | corpo nostro v09 sullo scheletro dei pacchetti Human, picconata a due mani, colpi d'arma in catena ([combat.md](combat.md)) e taglio laterale con accetta a due mani nel sandbox; armi a due mani portate davanti al petto (dal 2026-12-25), attrezzi in spalla; slot arma unico con seconda mano (scudo) pronta nel codice, senza scudo; vestiti nel codice (`Equipment`, `CharacterModel.set_wear` che nasconde le parti `body_<regione>`); corpo v09 dal 2026-12-16 e v10 dal 2026-12-22, vestiti in quattro gradi e due linee (cacciatore, guerriero) più il non comune del mago (veggente, 2026-12-28), che ha un suo modo di portare il bastone |
| Movimento e camera | — | `game/player/` | funzionante nella base e nel sandbox |
| Mappe: base, zone, nebbia, viaggio | [world.md](world.md) | `game/world/` | base 64×64 m disegnata a mano (bozza da ritoccare), zone «bosco di pini» e «Pietraia» (calcare e ferro, dal 2026-12-18) 48×48 m col contenuto a caso a ogni ingresso, mappa del mondo con plastico segnaposto e viaggio animato (prova headless passata, prova F5 fatta dall'utente (2026-12-16)) |
| Terreno | [world.md](world.md) | Terrain3D | texture erba, terra, sottobosco approvate |
| Mondo che reagisce (orme, erba in volume, neve addosso, morti dei nemici, luoghi memorabili) | [world.md](world.md) → «Il mondo che reagisce e l'ambientazione» | `game/world/marks/`, `game/world/terrain/`, `game/player/weathering.gd`, `game/world/enemies/passing.gd` | fatto e approvato il 2026-12-23, prova headless `test_living_world.gd` passata; da misurare sul telefono |
| Loot, dungeon, mostri, sopravvivenza, crafting | [gameplay.md](gameplay.md) | `game/systems/` | zaino, oggetti come dati (`data/items/`) e raccolta da pini e rocce e raccolta a mano di rami e sassi (`game/world/pickup/`) fatti, giacimenti di calcare, ferro e rame (`data/deposits/`), basi del combattimento (`game/systems/combat/`: vita, colpo a ventaglio, auto-mira, bersaglio agganciato per vicinanza o tocco con barra sopra la testa e anello a terra; manichino di prova); vita del PG con difesa e riduzione danni dai vestiti (`StatModifier`, tasto H di prova); crafting minimo (piccone, accetta, lancia: `RecipeData` in `data/recipes/`, `game/systems/crafting/`); stazioni banco e fucina nel recinto (`CraftingStation` a caselle: assi, cuoio e lingotti a tempo; piccone, accetta e spada di ferro nel Crafting con la fucina costruita) e livelli dei picconi (pietra: calcare e ferro, ferro: anche rame), ferro solo nella Pietraia (`gameplay.md` → «Stazioni e metallo»); materiali stratificati fase A (fibre, fune, ossa, tessuto, chiodi, materiali solo dai bauli delle rovine, telaio, unguento e bende: `gameplay.md` → «Materiali stratificati, fase A»); costruzioni nella base (recinto 12×12, pavimenti e muri a livelli (1 graticcio e paglia, 2 tronchi e assi) con Potenzia, smantella con rimborso di tutti i livelli, casetta iniziale al livello 1: `game/systems/building/`, `data/build/`, `gameplay.md` → "Base: costruzione e salvataggio"); mostri: riga «Nemici» |
| Nemici | [gameplay.md](gameplay.md) → «Primo mostro: lupo e pressione» | `game/world/enemies/`, `game/systems/combat/enemy_data.gd`, `game/systems/inventory/loot_container.gd` | lupo (modello Meshy, `EnemyData`, stati a enum, inseguimento diretto), 2 nella base solo la prima volta (stato in `world.base.enemies`), cadavere-contenitore con pelle e carne, carne che cura, rigenerazione, morte del PG con zaino perso e rinascita alla base; prova headless `test_wolf.gd` passata, pannello Bottino (`game/ui/loot/`); prova F5 fatta dall'utente (2026-12-16); draugr nella Pietraia (2026-12-21: modello senza clip con le clip dei pacchetti, `HunchModifier`, vaga, due pugni; `test_draugr.gd` passata) → `gameplay.md` → «Secondo nemico: draugr» |
| Interfaccia (HUD, inventario, creazione PG) | [ui.md](ui.md) | `game/ui/` | aspetto «Intaglio» per tutto dal 2026-12-30 (`ui.md` → «Interfaccia «Intaglio»»); HUD (Zaino, Attacco, slot rapidi, vita, effetti attivi) e schermata Zaino in Godot (arma e 5 slot dei vestiti, pillole Difesa/Riduzione, fondo degli slot per rarità, distruggere oggetti col cestino o in selezione multipla con conferma: `ui.md` → «Distruggere oggetti nello Zaino»); schermata Crafting (tasto C); pannello Bottino dei contenitori (`ui.md` → "Bottino") e del Baule (`ui.md` → "Baule", zaino toccabile, Deposita tutto); modalità Costruzione (tasto B, `ui.md` → "Costruzione"); minimappa con segnalini per categoria e base in pianta (`ui.md` → "Minimappa"), toccandola si allarga |
| Musica | [world.md](world.md) → Decisioni | `game/systems/audio/` | due brani nella base con dissolvenza incrociata, bus `Music` a volume di sottofondo; effetti sonori: colpo del piccone sulle rocce (bus `SFX`, `docs/gameplay.md` → "Suono del colpo"), schermata Crafting (apertura, lavoro, fine: `docs/ui.md` → "Crafting: barra e suoni"), Zaino (spostare, equipaggiare, rifiuto per famiglia di oggetto: `docs/ui.md` → "Suoni dello Zaino"), raccolta a mano a strati (materiale, terreno, corpo, borsa: `gameplay.md` → "Raccolta a mano"), il resto da fare; suoni d'ambiente a strati nella base (vento, raffiche, uccelli; bus `Ambience`, `world.md` → Decisioni); volumi per bus con muto nelle Impostazioni (`ui.md` → "Impostazioni in Godot"); passaggio tra mappe da fare |
| Salvataggio | [gameplay.md](gameplay.md) → "Base: costruzione e salvataggio" | `game/systems/save/` | un file per partita (più partite in prova dal 2026-12-30): zaino, vestiti, arma in mano, posizione, base (compresi i bauli: contenuto e verso in `base.pieces[].data`) e stato di alberi/rocce/raccoglibili della base (`world`, base persistente) in `user://save/character.json` (JSON v2 dal 2026-12-28, quelli di prima si convertono; autoload `SaveGame`); menu cheat di debug (F1); provato con F5 (2026-12-16); bauli prova F5 fatta dall'utente (2026-12-16) |
| Progressione: Fama, livelli, rune, vie, imprese, Forza | [progression.md](progression.md) | `game/systems/progress/`, `game/systems/saga/` | fatta il 2026-12-22 in autonomia, da giocare e confermare; dal 2026-12-27 il finale non si salta (tutte e due le terre rosse, focolare 6) |
| Focolare, riposo, comodità | [gameplay.md](gameplay.md) → «Focolare nella base» | `game/systems/hearth/` | sette gradini, fatto |
| Usura e riparazione (vestiti, armi, attrezzi) | [balance.md](balance.md) → «Quanto durano le cose», «Riparare», [gameplay.md](gameplay.md) → «Usura e riparazione» | `game/systems/crafting/mending.gd`, `mending_bench.gd`, `game/player/equipment.gd` | fatte il 2026-12-25; dal 2026-12-28 le cose reggono meno e serve il banco delle riparazioni (focolare 3); da provare con F5 |
| Economia (costi, tempi, vene, bottino, livelli) | [balance.md](balance.md) → «Economia severa» | `data/`, `tools/godot/balance_report.gd` | severa dal 2026-12-28: circa 60 uscite e 12 ore fino in fondo (erano 40 e 8), poche vene di pregio, stazioni al passo del giro (a ogni ritorno un pezzo pronto), due di ogni stazione dal focolare 3; da provare con F5 |
| Giuramenti (una regola più dura per un viaggio, più Fama) | [progression.md](progression.md) → «I giuramenti» | `game/systems/hearth/oaths.gd`, `data/oaths/`, `game/ui/hearth/oaths_tab.gd` | fatti il 2026-12-24, da provare con F5 |
| Storia: pietre, sussurri, racconti della gente, i cinquanta | [progression.md](progression.md) → «La storia» | `game/systems/saga/` (`whispers.gd`, `fifty.gd`), `game/ui/saga/`, `data/stones/`, `data/folk/` | riscritta il 2026-12-25 da Claude, da confermare |
| Terre conosciute (otto tacche per terra) e presagi (una terra cambiata per una visita) | [progression.md](progression.md) → «Le terre conosciute», «I presagi» | `game/systems/saga/notches.gd`, `data/notches/`, `game/systems/seasons/omens.gd`, `data/omens/` | fatti il 2026-12-25, da provare con F5 |
| Tumuli e cripte | [dungeon.md](dungeon.md) | `game/world/barrow/`, `game/world/crypt/` | quattro re, tumulo senza fondo, cripte con dodici morti, porte fra le stanze e camerette: fatti; aspetto rifatto, fonderia e sala del Fabbro come pilota (approvati il 2026-12-24), una scena per stanza e il re che si avvicina (approvati il 2026-12-25); ingressi, uscite, zone nere, suoni propri e tumuli sulla mappa rifatti (2026-12-27, da approvare); armi del custode da Skarde e dal Senza Nome, pezzi pronti nelle cripte rosse (2026-12-27); un gesto per ogni mossa dei re e quattro figure nuove per i morti delle cripte (2026-12-28, da approvare); tumuli dei re con la sala di mezzo e tre ali al posto delle stanze in fila (2026-12-28, da approvare); luce, torce, pietra e detriti rifatti per i 60 FPS, sette stanze nuove, contenitori propri, sale dei re che reagiscono, una tomba per ogni figura delle cripte (2026-12-31, da approvare e misurare sul telefono) |
| La caccia del branco (fretta nelle terre) | [gameplay.md](gameplay.md) → «La caccia del branco» | `game/systems/hunt/`, `game/ui/hud/hunt_clock.gd` | fatta il 2026-12-24, da provare con F5 |
| Viandanti (altri che girano le terre e fanno le cose del PG) | [gameplay.md](gameplay.md) → «Viandanti» | `game/world/wanderers/` | fatti il 2026-12-25, da provare con F5 |
| Assalto alla casa | [gameplay.md](gameplay.md) → «Assalto» | `game/systems/raid/` | sette livelli fatti, da tarare |
| Gente al focolare e scambi | [folk.md](folk.md) | `game/systems/folk/`, `game/world/folk/` | cinque persone fatte |
| La casa che lavora (orto, taglialegna) | [gameplay.md](gameplay.md) | `game/systems/homestead/`, `game/world/homestead/`, `game/ui/homestead/` | tappa 1 fatta: regole, quattro pezzi, Bersi e schermate; prove headless passate, da provare con F5 |
| Combattimento: catena di colpi, Giro e Balzo, schivata col vigore, urli | [combat.md](combat.md) | `game/systems/combat/`, `data/moves/`, `data/actions/` | fatto, da provare con F5 e sul telefono; dal 2026-12-27 vestiti che si sentono, nemici e re più duri e meno a memoria ([balance.md](balance.md) → «Quanto costa uno scontro»); terza classe, il Veggente (mago), nel gioco dal 2026-12-28: bastone col fuoco (`Staff`, `Firebolt`), Passo di cenere e Cerchio di braci, da provare con F5; dal 2026-12-31 nemici che attaccano anche da media distanza e barcollano se schivati, colpi annunciati a terra che spostano il PG, avvisi che sono crepe accese (da provare con F5 e misurare sul telefono) |
| Schermata iniziale | [ui.md](ui.md) | `game/main/title/` | scena principale, titolo provvisorio |
| Asset (concept, modelli, texture) | `art/README.md`, `art/style-guide.md`, `art/catalog.md` | `assets/` | pipeline attiva |

## Documenti

| Documento | Di cosa parla |
|---|---|
| [progression.md](progression.md) | **la spina**: aggancio, livelli, equipaggiamento e Forza, focolare, terre, rune, urli, obiettivi, storia |
| [dungeon.md](dungeon.md) | i tumuli dei re e le cripte: giro, stanze, re, ricompense, tumulo senza fondo |
| [combat.md](combat.md) | catena di colpi, Giro e Balzo, schivata, urli, mosse dei nemici |
| [folk.md](folk.md) | le persone che vivono al focolare e gli scambi con Yrsa |
| [world.md](world.md) | base, zone, generazione, reset, nebbia, mappa del mondo |
| [gameplay.md](gameplay.md) | loot, dungeon, mostri, sopravvivenza, crafting, progressione |
| [balance.md](balance.md) | economia: prezzi delle risorse, costi, tempi delle stazioni, durabilità, traguardi del ritmo |
| [character.md](character.md) | corpo, aspetto, creazione PG, equipaggiamento visibile |
| [ui.md](ui.md) | HUD, inventario, crafting, schermata di creazione, interfaccia della mappa del mondo |
| [optimization.md](optimization.md) | prestazioni sul telefono: misure, cause, decisioni, come si misura |
| [meshy.md](meshy.md) | prove di Meshy e Tripo per capi, armi e oggetti: crediti, esiti, quando usarli |
| [idee.md](idee.md) | idee di gioco per dopo, non decise |
| [research/](research/) | ricerche e note di approfondimento (es. outfit modulari) |
| [STRUCTURE.md](STRUCTURE.md) | dove sta cosa nelle cartelle del progetto |

## Regole per i documenti

- Un documento per area. Si divide quando supera ~150 righe (es. loot e dungeon usciranno da `gameplay.md`).
- Ogni documento d'area ha: **In breve**, **Decisioni** (con il perché), **Da decidere**, **Piano**.
- Quando si lavora su un'area si aggiorna il suo documento nella stessa sessione, e la tabella **Sistemi** qui sopra se cambia lo stato.
- Un documento non ancora scritto compare solo nell'indice, senza file vuoti.
