class_name Mending
## Riparare a casa vestiti, armi e attrezzi (docs/balance.md → «Riparare»): ogni oggetto chiede un materiale solo
## (`ItemData.mend_with`), tanto quanto è consumato, preso da zaino e bauli come ogni altra spesa (Supplies). Si può da quando c'è
## il banco delle riparazioni nella base (`unlocked`): prima, quello che si rompe si rifà. Il conto si arrotonda sul totale di ogni
## materiale e non pezzo per pezzo, così «Ripara tutto» rimette davvero tutto a nuovo e nessun pezzo spreca. Solo funzioni
## statiche, come Supplies.

const ICON := preload("res://assets/third_party/game_icons/anvil_impact.svg")
const LEAST := 0.5                      ## unità di un materiale sotto cui «Ripara tutto» aspetta: i pezzi sono quasi nuovi
const URGENT := 0.5                     ## quota di vita sotto cui un pezzo si fa notare (is_urgent)
const BENCH := &"mending_bench"

## Un pezzo consumato: in una casella dello zaino (`cell`), altrimenti addosso o in mano.
class Piece extends RefCounted:
	var item: ItemData
	var wear: float
	var cell: Inventory.Slot

	func _init(what: ItemData, used: float, where: Inventory.Slot = null) -> void:
		item = what
		wear = used
		cell = where

	func condition() -> float:
		return 1.0 - wear / item.durability

	## Quanto materiale serve per rimetterlo a nuovo, con la virgola.
	func units() -> float:
		return wear / item.durability * item.mend_count


static func can_mend(item: ItemData) -> bool:
	return item != null and item.wears_out() and item.mend_with != null


## Il banco delle riparazioni sta nella base.
static func unlocked() -> bool:
	return Hearth.has_station(BENCH)


static func bench() -> BuildPieceData:
	return Catalog.station(BENCH)


## Dove si ripara, detto a chi ha roba consumata: «a casa», o il banco che manca.
static func where() -> String:
	return "a casa" if unlocked() else "al banco delle riparazioni (focolare %d)" % bench().unlock_tier


## La ricetta del banco, se tornando a casa vale una riga (Homecoming): un pezzo in uso è sceso sotto URGENT e il banco si può già
## fare ma non c'è. null = non è il momento.
static func bench_to_make(player: Node) -> RecipeData:
	var recipe := RecipeBook.making(bench().cost.keys()[0])[0]
	var due_now := not unlocked() and Hearth.allows(bench()) and recipe.level <= Progress.level and Supplies.count(recipe.result, player) == 0
	return recipe if due_now and in_use(player).any(func(piece: Piece) -> bool: return piece.condition() < URGENT) else null


## I pezzi consumati che il giocatore usa, dal più malridotto: vestiti addosso, armi forti come la migliore che ha, l'attrezzo
## migliore di ogni famiglia. Un'arma vecchia messa da parte non si mangia i lingotti.
static func in_use(player: Node) -> Array[Piece]:
	var gear: Array[Piece] = []
	if player.held:
		gear.append(Piece.new(player.held, player.held_wear))
	for cell: Inventory.Slot in player.inventory.slots:
		if cell.item and cell.item.wears_out() and not cell.item.can_wear():
			gear.append(Piece.new(cell.item, cell.wear, cell))
	var out: Array[Piece] = []
	for slot: ItemData.Slot in player.equipment.worn:
		out.append(Piece.new(player.equipment.worn[slot], player.equipment.wear[slot]))
	out.append_array(gear.filter(func(piece: Piece) -> bool: return gear.all(func(other: Piece) -> bool:
		return other.item.tool_family != piece.item.tool_family or _rank(other.item) <= _rank(piece.item))))
	out.assign(out.filter(func(piece: Piece) -> bool: return can_mend(piece.item) and piece.wear > 0.0))
	out.sort_custom(func(a: Piece, b: Piece) -> bool: return a.condition() < b.condition())
	return out


static func _rank(item: ItemData) -> int:
	return item.power if item.can_equip() else item.tool_tier


## Quello che «Ripara tutto» rimette a nuovo adesso: i pezzi in uso, tranne quelli di un materiale che servirebbe appena. Senza
## banco, niente.
static func due(player: Node) -> Array[Piece]:
	var pieces: Array[Piece] = []
	if unlocked():
		pieces = in_use(player)
	var units := _units(pieces)
	pieces.assign(pieces.filter(func(piece: Piece) -> bool: return units[piece.item.mend_with] >= LEAST))
	return pieces


## Tornando a casa vale una riga (Homecoming): un pezzo in uso è sceso sotto URGENT e un po' di quello che serve c'è.
static func is_urgent(player: Node) -> bool:
	return due(player).any(func(piece: Piece) -> bool:
		return piece.condition() < URGENT and Supplies.count(piece.item.mend_with, player) > 0)


static func _units(pieces: Array[Piece]) -> Dictionary[ItemData, float]:
	var out: Dictionary[ItemData, float] = {}
	for piece in pieces:
		out[piece.item.mend_with] = out.get(piece.item.mend_with, 0.0) + piece.units()
	return out


## Quanto costa rimetterli a nuovo tutti: materiale → quanti.
static func cost(pieces: Array[Piece]) -> Dictionary[ItemData, int]:
	var units := _units(pieces)
	var out: Dictionary[ItemData, int] = {}
	for item in units:
		out[item] = maxi(roundi(units[item]), 1)
	return out


## Li ripara coi materiali che ci sono, dal primo in poi: restituisce quello che ha speso (vuoto = niente). Se un materiale non
## basta per tutti si mette quello che c'è: l'ultimo che ne prende resta riparato in parte.
static func mend(pieces: Array[Piece], player: Node) -> Dictionary[ItemData, int]:
	var price := cost(pieces)
	var spent: Dictionary[ItemData, int] = {}
	for item in price:
		var paid := mini(price[item], Supplies.count(item, player))
		if paid == 0:
			continue
		var left := INF if paid == price[item] else float(paid)
		for piece in pieces:
			if piece.item.mend_with == item and left > 0.0:
				var done := minf(piece.units(), left)
				left -= done
				_mark(piece, piece.wear - done * piece.item.durability / piece.item.mend_count, player)
		Supplies.take(item, paid, player)
		spent[item] = paid
	return spent


static func _mark(piece: Piece, wear: float, player: Node) -> void:
	piece.wear = maxf(wear, 0.0)
	if piece.cell:
		piece.cell.wear = piece.wear
	elif piece.item.can_wear():
		player.equipment.set_item(piece.item.slot, piece.item, piece.wear)
	else:
		player.held_wear = piece.wear
	player.inventory.changed.emit()                       # pannelli e salvataggio
	player.wear_changed.emit(piece.item, piece.condition())   # archi dell'HUD


## «Ripara tutto» col suo avviso. Falso = non c'era niente da riparare, o mancano i materiali.
static func mend_all_and_tell(player: Node) -> bool:
	return mend_and_tell(due(player), player)


static func mend_and_tell(pieces: Array[Piece], player: Node) -> bool:
	if pieces.is_empty():
		return false
	var price := cost(pieces)
	var spent := mend(pieces, player)
	if spent.is_empty():
		GameEvents.notice.emit(ICON, "Non si ripara", "Ti serve: %s" % words(price))
		return false
	GameEvents.happened.emit(&"mended", &"")              # la mola del banco si mette a girare
	GameEvents.notice.emit(ICON, "Come nuovo" if spent == price else "Riparato in parte", words(spent))
	return true


## «3 Fune, 4 Legno».
static func words(price: Dictionary[ItemData, int]) -> String:
	return ", ".join(price.keys().map(func(item: ItemData) -> String: return "%d %s" % [price[item], item.display_name]))
