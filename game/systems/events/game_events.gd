class_name GameEvents
## Fatti di gioco: chi fa una cosa la annuncia qui, chi vuole saperlo ascolta, senza conoscersi. Livelli, saga, stagioni,
## suoni e notifiche si agganciano qui e non al Player o alle mappe, così un sistema nuovo si aggiunge senza toccare quelli
## che ci sono (docs/progression.md → «Come è fatto»).
##   GameEvents.crafted.emit(item, 1)          GameEvents.enemy_killed.connect(_on_enemy_killed)
## Segnali statici e non un autoload: gli script di prova si compilano prima degli autoload, e una classe che ne nomina uno
## (LootContainer, Health…) lì non si potrebbe più usare. Chi ascolta e viene liberato si scollega da solo.

static var gathered := _signal(&"gathered", ["item", "quantity"])       ## ItemData, int: da un nodo risorsa o da terra, entrati nello zaino
static var looted := _signal(&"looted", ["item", "quantity"])           ## ItemData, int: presi da un cadavere o da un baule delle zone
static var crafted := _signal(&"crafted", ["item", "quantity"])         ## ItemData, int: creati a mano dal Crafting
static var produced := _signal(&"produced", ["item", "quantity"])       ## ItemData, int: ritirati dall'uscita di una stazione
static var used := _signal(&"used", ["item"])                           ## ItemData: mangiato, spalmato, aperto dallo Zaino
static var broken := _signal(&"broken", ["item"])                       ## ItemData: attrezzo o arma consumati del tutto
static var built := _signal(&"built", ["piece"])                        ## BuildPieceData: costruito dal giocatore (non i ripristini)
static var upgraded := _signal(&"upgraded", ["piece"])                  ## BuildPieceData: portato al livello `piece`
## CraftingStation, ItemData, int: nella base, la stazione ha finito e si è fermata; quanto c'è da ritirare
static var station_ready := _signal(&"station_ready", ["station", "item", "quantity"])
static var enemy_killed := _signal(&"enemy_killed", ["data", "enemy"])  ## EnemyData, Node3D: ucciso dal PG
static var chest_opened := _signal(&"chest_opened", ["body"])           ## Node3D: baule delle zone aperto la prima volta
static var place_entered := _signal(&"place_entered", ["place"])        ## PlaceData: mappa caricata col PG dentro (anche la base)
static var player_died := _signal(&"player_died", ["place"])            ## PlaceData dov'è successo
static var player_respawned := _signal(&"player_respawned", [])
static var boss_started := _signal(&"boss_started", ["enemy"])          ## Node3D (Enemy): comincia lo scontro con un re o un nemico col nome
static var boss_ended := _signal(&"boss_ended", ["enemy", "won"])       ## Node3D, bool: abbattuto, o il PG è morto o se n'è andato
## Un fatto senza un segnale suo: cosa (&"rune", &"galdr", &"hearth", &"stone", &"campfire"…) e quale (StringName, può essere
## vuoto). La saga lo conta da sola (`Saga.tally(cosa, quale)`).
static var happened := _signal(&"happened", ["what", "target"])

## Avviso piccolo nella colonna delle notifiche (come «Troppo duro»): Texture2D o null, titolo, testo.
static var notice := _signal(&"notice", ["icon", "title", "text"])
## Annuncio grande in alto al centro, uno alla volta (nuovo livello, arriva l'inverno, zona scoperta): titolo, testo.
static var announced := _signal(&"announced", ["title", "text"])
## Lo stesso, con una fila di caselle sotto: `icons` = Array di ItemData (coi colori della rarità) o Texture2D. Chi lo usa non
## emette anche `announced`.
static var announced_with := _signal(&"announced_with", ["title", "text", "icons"])


## Un segnale che sta sulla classe stessa (uno script è un Object).
static func _signal(id: StringName, args: Array) -> Signal:
	var me: Object = GameEvents
	me.add_user_signal(id, args.map(func(arg: String) -> Dictionary: return {"name": arg, "type": TYPE_NIL}))
	return Signal(me, id)
