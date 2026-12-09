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
- **Tabelle di loot come dati**: cosa può uscire e con che probabilità sta in `data/`, legato al tipo di zona e al contenitore. Bilanciare = cambiare dati.

## Da decidere

- Statistiche di sopravvivenza: fame, sete, freddo, stamina? Quali e quanto pesano?
- Combattimento: a contatto, a distanza, schivata? Comandi su mobile (joystick + pulsanti)?
- Cosa si perde alla morte (inventario, parte del loot, niente)?
- Dungeon: mappe separate dentro la zona o aree della zona stessa? Generati anche loro?
- Crafting e costruzioni nella base: cosa si costruisce, con quali risorse?
- Progressione del PG: livelli, abilità, solo equipaggiamento?

## Piano (ordine proposto)

1. Raccolta di risorse da nodi nella mappa (alberi, rocce) con piccone e accetta.
2. ~~Inventario base~~ (2026-12-09: zaino, oggetti in `data/items/`, impugnare dallo zaino o dagli slot rapidi).
3. Primo mostro e combattimento minimo.
4. Loot sparso e tabelle di loot di una zona.
5. Primo dungeon.
