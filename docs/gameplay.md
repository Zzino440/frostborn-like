# Gameplay — loot, mostri, sopravvivenza

Panoramica in [ARCHITECTURE.md](ARCHITECTURE.md). Mappe e reset delle zone in [world.md](world.md). Equipaggiamento visibile sul PG in [character.md](character.md).

## In breve

Si raccolgono risorse e loot nelle zone, si combattono i mostri, si torna alla base. Il loot è sparso per la mappa e concentrato nei dungeon, come in Frostborn (solo la meccanica).

## Decisioni

- **Loot sparso nelle zone + dungeon**: casse e oggetti a terra in giro per la zona, dungeon dentro alcune zone con loot migliore. Tutto si azzera quando la zona si rigenera.
- **Mostri per zona**: tipo e forza dipendono dal tipo e dalla difficoltà della zona ([world.md](world.md)). Nella base solo al primo ingresso.
- **Oggetti come dati**: ogni oggetto (attrezzi, armi, vestiti) è un `.tres` in `data/items/`; i vestiti sono anche l'aspetto del PG ([character.md](character.md)).
- **Tipo di oggetto** (`ItemData.kind`): risorsa, attrezzo o arma. Solo le armi vanno sul pulsante Attacco; gli attrezzi agiscono dal pulsante contestuale vicino al bersaglio ([ui.md](ui.md)) e basta averli nello zaino: non si impugnano a mano (`ItemData.can_equip()` vale solo per le armi).
- **Zaino** (`game/systems/inventory/inventory.gd`): 30 slot fissi, pile fino a `max_stack` (attrezzi e armi 1), `add_item` restituisce quanti non ci stanno. Oggetto in mano: `Player.held` / `hold_item()`.
- **Raccolta** (2026-12-09): pini e rocce sono `ResourceNode` (`game/systems/harvest/resource_node.gd`, script sulla radice di `tree_pine*.tscn` e `rock.tscn`): attrezzo richiesto, materiale, quantità per colpo, colpi. Pino 4 colpi, secco 3, spezzato 2, roccia 4; 2 unità a colpo. All'ultimo colpo il nodo sparisce (niente ricrescita sul posto: i nodi tornano solo rientrando in una mappa che si azzera, quando ci saranno le altre mappe; nella base non ricrescono). Il pino cade lontano da chi colpisce e sprofonda nel terreno (tween, `falls`), lasciando un ceppo (`tree_pine_stump.tscn`, per ora il modello del pino spezzato); il pino secco cade senza ceppo. Il PG cerca il nodo più vicino entro 1,2 m con una query fisica (non un `Area3D`: con Jolt le aree non vedono i corpi statici), si gira e si mette alla distanza su cui il colpo è cotto (`ItemData.target_offset`), il materiale entra nello zaino all'impatto (`ItemData.impact_time`). Tenendo premuto i colpi si susseguono senza pause e senza tornare in spalla: dopo l'impatto la clip riparte da metà (presa a due mani) sfumando 0,2 s (`ItemData.chain_from`/`chain_at`, `character_model.gd` → `chain_strike`). Accetta: da 0,25 a 1,15 s, un colpo ogni 0,9 s; piccone: da 0,30 a 1,50 s, ogni 1,2 s. Punti scelti cercando dove le pose di mani e testa si somigliano di più; nessuna animazione nuova. L'arma in mano non cambia. Per ora l'attrezzo richiesto è l'oggetto esatto: con le varianti (accetta di ferro…) servirà un tipo di attrezzo.
- **Tabelle di loot come dati**: cosa può uscire e con che probabilità sta in `data/`, legato al tipo di zona e al contenitore. Bilanciare = cambiare dati.

## Da decidere

- Statistiche di sopravvivenza: fame, sete, freddo, stamina? Quali e quanto pesano?
- Combattimento: a contatto, a distanza, schivata? Comandi su mobile (joystick + pulsanti)?
- Cosa si perde alla morte (inventario, parte del loot, niente)?
- Dungeon: mappe separate dentro la zona o aree della zona stessa? Generati anche loro?
- Crafting e costruzioni nella base: cosa si costruisce, con quali risorse?
- Progressione del PG: livelli, abilità, solo equipaggiamento?

## Piano (ordine proposto)

1. ~~Raccolta di risorse da nodi nella mappa (alberi, rocce) con piccone e accetta~~ (2026-12-09).
2. ~~Inventario base~~ (2026-12-09: zaino, oggetti in `data/items/`, impugnare le armi dallo zaino o dagli slot rapidi).
3. Primo mostro e combattimento minimo.
4. Loot sparso e tabelle di loot di una zona.
5. Primo dungeon.
