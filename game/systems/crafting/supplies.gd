class_name Supplies
## Il magazzino della base (docs/gameplay.md → «Il magazzino della base»): quello che il giocatore ha sotto mano è lo zaino e, da
## casa, tutti i suoi bauli insieme. Unica porta per chi spende, conta, deposita o riprende: Crafting, Costruzione, stazioni,
## focolare, mercante, schermata Magazzino. Si spende prima dallo zaino, poi dai bauli; si deposita prima sulle pile già
## iniziate, poi dove c'è posto. Fuori casa i bauli non esistono: conta quello che si ha addosso.
## Solo funzioni statiche: si chiede ogni volta al giocatore (Player), niente da tenere aggiornato.

## Tipi di oggetto della schermata Magazzino, nell'ordine in cui si vedono.
enum Type { RAW, WORKED, FOOD, GEAR, WEAR, FURNITURE }

const TYPE_NAMES := {
	Type.RAW: "Risorse", Type.WORKED: "Lavorati", Type.FOOD: "Cibo e cure", Type.GEAR: "Attrezzi e armi",
	Type.WEAR: "Vestiti e zaini", Type.FURNITURE: "Arredi",
}
## Metri oltre il recinto che valgono ancora come casa: una stazione sul bordo si usa anche stando un passo fuori.
const DOORSTEP := 2.0
const ICON := preload("res://assets/ui/icons/ui_chest_base_icon_v01.svg")


## Il giocatore è a casa: dentro il recinto, o un passo fuori.
static func at_home(player: Node) -> bool:
	var plot: Node = player.get_tree().get_first_node_in_group(&"base_plot")   # BasePlot: per nome no, porta con sé gli autoload (prove)
	if not plot:
		return false
	var side: float = plot.cells * plot.CELL
	var corner: Vector3 = plot.corner()
	return Rect2(corner.x, corner.z, side, side).grow(DOORSTEP).has_point(Vector2(player.global_position.x, player.global_position.z))


## I bauli della base a portata: tutti, ma solo da casa. Le stazioni e i bauli delle zone non contano; nemmeno quello che si sta
## smantellando, che c'è fino alla fine del fotogramma.
static func chests(player: Node) -> Array[LootContainer]:
	var none: Array[LootContainer] = []
	return house_chests(player.get_tree()) if at_home(player) else none


## Gli stessi bauli anche col giocatore lontano dal recinto: per chi in casa ci vive (il taglialegna che si serve di carne).
static func house_chests(tree: SceneTree) -> Array[LootContainer]:
	var out: Array[LootContainer] = []
	for body in tree.get_nodes_in_group(LootContainer.GROUP):
		var loot := LootContainer.of(body)
		if loot and loot.keep and not body is CraftingStation and not body.is_queued_for_deletion():
			out.append(loot)
	return out


## Le stazioni della base a portata, orto e capanno compresi.
static func stations(player: Node) -> Array[CraftingStation]:
	var out: Array[CraftingStation] = []
	if at_home(player):
		for body in player.get_tree().get_nodes_in_group(LootContainer.GROUP):
			if body is CraftingStation and not body.is_queued_for_deletion():
				out.append(body)
	return out


## Oggetto → quanti ce ne sono nei bauli a portata.
static func stored(player: Node) -> Dictionary[ItemData, int]:
	var out: Dictionary[ItemData, int] = {}
	for loot in chests(player):
		for slot in loot.inventory.slots:
			if slot.item:
				out[slot.item] = out.get(slot.item, 0) + slot.quantity
	return out


static func count(item: ItemData, player: Node) -> int:
	return player.inventory.get_item_count(item) + int(stored(player).get(item, 0))


## Caselle dei bauli: x piene, y in tutto.
static func room(player: Node) -> Vector2i:
	var out := Vector2i.ZERO
	for loot in chests(player):
		out.y += loot.inventory.slots.size()
		for slot in loot.inventory.slots:
			out.x += int(not slot.is_empty())
	return out


# --- spendere --------------------------------------------------------------------------------------------------

## Toglie fino a `quantity` pezzi: prima lo zaino, poi i bauli. Di attrezzi e armi va via il più consumato.
static func take(item: ItemData, quantity: int, player: Node) -> void:
	var left := quantity
	while left > 0 and item.wears_out() and player.inventory.take_worn(item) >= 0.0:
		left -= 1
	var in_bag := mini(left, player.inventory.get_item_count(item))
	player.inventory.remove_item(item, in_bag)
	take_stored(item, left - in_bag, player)


## Toglie fino a `quantity` pezzi dai soli bauli (la stazione caricata dal magazzino).
static func take_stored(item: ItemData, quantity: int, player: Node) -> void:
	var left := quantity
	var from := chests(player).filter(func(loot: LootContainer) -> bool: return loot.inventory.has_item(item))
	if item.wears_out():   # il più consumato di tutti i bauli, non del primo che capita
		for i in mini(left, from.reduce(func(n: int, loot: LootContainer) -> int: return n + loot.inventory.get_item_count(item), 0)):
			var worst: LootContainer
			for loot: LootContainer in from:
				var slot := loot.inventory.most_worn(item)
				if slot and (worst == null or slot.wear > worst.inventory.most_worn(item).wear):
					worst = loot
			worst.inventory.take_worn(item)
			worst.changed.emit()
		return
	for loot: LootContainer in from:
		var here := mini(left, loot.inventory.get_item_count(item))
		if here <= 0:
			break
		loot.inventory.remove_item(item, here)
		loot.changed.emit()   # la base si salva
		left -= here


## Toglie un pezzo dai bauli di casa solo se dopo ne restano almeno `leave`. Vero se l'ha preso.
static func take_spare(item: ItemData, leave: int, tree: SceneTree) -> bool:
	var from := house_chests(tree).filter(func(loot: LootContainer) -> bool: return loot.inventory.has_item(item))
	if from.reduce(func(n: int, loot: LootContainer) -> int: return n + loot.inventory.get_item_count(item), 0) <= leave:
		return false
	from[0].inventory.remove_item(item, 1)
	from[0].changed.emit()
	return true


# --- depositare ------------------------------------------------------------------------------------------------

## Mette nei bauli fino a `quantity` pezzi nuovi: prima le pile già iniziate di tutti i bauli, poi le caselle vuote, cominciando
## dal baule che quell'oggetto lo tiene già. Restituisce quanti non ci stanno.
static func store(item: ItemData, quantity: int, player: Node) -> int:
	var left := quantity
	var here := chests(player)
	var with_it := here.filter(func(loot: LootContainer) -> bool: return loot.inventory.has_item(item))
	for loot: LootContainer in with_it:
		for slot in loot.inventory.slots:
			if slot.item == item and slot.wear <= 0.0 and left > 0 and slot.quantity < item.max_stack:
				var moved := mini(left, item.max_stack - slot.quantity)
				slot.quantity += moved
				left -= moved
				loot.changed.emit()
	for loot: LootContainer in with_it + here.filter(func(loot: LootContainer) -> bool: return not loot in with_it):
		if left <= 0:
			break
		var rest := loot.inventory.add_item(item, left)
		if rest != left:
			left = rest
			loot.changed.emit()
	return left


## Risorse e materiali: quello che «Deposita» manda ai bauli. Attrezzi, armi, vestiti, cibo, cure e arredi restano addosso.
## Senza guardare le ricette (type_of): l'HUD lo chiede a ogni cambio dello zaino.
static func is_supply(item: ItemData) -> bool:
	return item != null and item.kind == ItemData.Kind.RESOURCE and not item.can_wear() and item.bag_size == 0 \
			and not item.can_use() and not item.is_furniture()


## «Deposita»: tutte le risorse dello zaino nei bauli. Restituisce x pezzi messi via, y pezzi che non ci stavano.
static func stash(player: Node) -> Vector2i:
	var out := Vector2i.ZERO
	var gone: Dictionary[int, int] = {}
	var slots: Array = player.inventory.slots
	for i in slots.size():
		if is_supply(slots[i].item):
			var left := store(slots[i].item, slots[i].quantity, player)
			if left < slots[i].quantity:
				gone[i] = slots[i].quantity - left
				out.x += gone[i]
			out.y += left
	player.inventory.remove_at(gone)
	return out


## «Deposita» col suo avviso («42 pezzi messi via», e quanti non ci stavano): restituisce i pezzi messi via.
static func stash_and_tell(player: Node) -> int:
	var done := stash(player)
	var left := "%d non %s" % [done.y, "ci stava" if done.y == 1 else "ci stavano"]
	if done.x > 0:
		var put := "%d %s nel magazzino" % [done.x, "pezzo" if done.x == 1 else "pezzi"]
		GameEvents.notice.emit(ICON, "Depositato" if done.y == 0 else "Magazzino pieno", put if done.y == 0 else "%s, %s" % [put, left])
	elif done.y > 0:
		GameEvents.notice.emit(ICON, "Magazzino pieno", "Serve un altro baule, o un po' di posto")
	return done.x


## Quanti pezzi manderebbe ai bauli «Deposita», se ci stanno.
static func to_stash(player: Node) -> int:
	return player.inventory.slots.reduce(func(n: int, slot: Inventory.Slot) -> int:
		return n + (slot.quantity if is_supply(slot.item) else 0), 0)


## Dà al giocatore dei pezzi nuovi (rimborso di un pezzo smantellato): nello zaino, il resto nei bauli. Restituisce quanti non ci stanno.
static func give(item: ItemData, quantity: int, player: Node) -> int:
	var left: int = player.inventory.add_item(item, quantity)
	return store(item, left, player) if left > 0 else 0


## Zaino e bauli insieme hanno posto per tutto (oggetto → quantità). `without` = il baule che sta per essere tolto.
static func has_room(items: Dictionary, player: Node, without: Node = null) -> bool:
	var all := Inventory.new()   # uno zaino finto con le caselle di tutti: stessi conti, niente si sposta
	all.slots.append_array(player.inventory.slots)
	for loot in chests(player):
		if loot.get_parent() != without:
			all.slots.append_array(loot.inventory.slots)
	var fits := all.can_add_all(items)
	all.free()
	return fits


# --- riprendere ------------------------------------------------------------------------------------------------

## Dai bauli allo zaino, fino a `quantity` pezzi: prima le pile più piccole (si liberano caselle), degli attrezzi il più intero.
## Restituisce quanti pezzi sono passati.
static func fetch(item: ItemData, quantity: int, player: Node) -> int:
	var piles := []   # [contenitore, indice]
	for loot in chests(player):
		for i in loot.inventory.slots.size():
			if loot.inventory.slots[i].item == item:
				piles.append([loot, i])
	piles.sort_custom(func(a: Array, b: Array) -> bool:
		var x: Inventory.Slot = a[0].inventory.slots[a[1]]
		var y: Inventory.Slot = b[0].inventory.slots[b[1]]
		return x.wear < y.wear if x.wear != y.wear else x.quantity < y.quantity)
	var left := quantity
	for pile in piles:
		var slot: Inventory.Slot = pile[0].inventory.slots[pile[1]]
		var moved := 0
		if left <= 0:
			break
		if slot.wear > 0.0:
			moved = int(player.inventory.add_worn(item, slot.wear))
		else:
			var want := mini(left, slot.quantity)
			moved = want - player.inventory.add_item(item, want)
		if moved == 0:
			break   # zaino pieno
		pile[0].inventory.remove_from(pile[1], moved)
		pile[0].changed.emit()
		left -= moved
	if left < quantity:
		player.gathered.emit(item, quantity - left)
	return quantity - left


## Ritira la casella `index` di una stazione: nello zaino, e quello che non ci sta nei bauli. Restituisce quanti pezzi sono usciti.
static func collect(output: LootContainer, index: int, player: Node) -> int:
	var moved := output.take(index, player)
	var slot := output.inventory.slots[index]
	if slot.is_empty() or slot.wear > 0.0:
		return moved
	var item := slot.item
	var kept := slot.quantity - store(item, slot.quantity, player)
	if kept > 0:
		output.inventory.remove_from(index, kept)
		output._taken(item, kept, player)
		output.changed.emit()
	return moved + kept


# --- in casa, un tocco per tutto --------------------------------------------------------------------------------

## Pezzi pronti in tutte le stazioni, nell'orto e sulla catasta: il numero su «Ritira tutto».
static func waiting(player: Node) -> int:
	var total := 0
	for station in stations(player):
		for slot in station.output.inventory.slots:
			total += slot.quantity
	return total


## «Ritira tutto»: i pezzi pronti nei bauli, poi nello zaino; quello che non ci sta resta dov'è. Restituisce oggetto → quanti.
## Niente avviso per ogni casella: ne fa uno solo `collect_all_and_tell`.
static func collect_all(player: Node) -> Dictionary[ItemData, int]:
	var out: Dictionary[ItemData, int] = {}
	for station in stations(player):
		station.update()
		var moved := false
		for i in station.output.inventory.slots.size():
			var slot := station.output.inventory.slots[i]
			if slot.is_empty():
				continue
			var item := slot.item
			var gone: int = slot.quantity - player.inventory.add_item(item, store(item, slot.quantity, player))
			if gone <= 0:
				continue
			station.output.inventory.remove_from(i, gone)
			out[item] = out.get(item, 0) + gone
			moved = true
			if station.counts_as_made:
				GameEvents.produced.emit(item, gone)
		if moved:
			station.output.changed.emit()
	return out


## «Ritira tutto» col suo avviso: «32 Legno, 16 Bacche, 6 Assi», e quanti aspettano ancora. Restituisce i pezzi ritirati.
static func collect_all_and_tell(player: Node) -> int:
	var got := collect_all(player)
	var items := got.keys()
	items.sort_custom(func(a: ItemData, b: ItemData) -> bool: return got[a] > got[b])
	var total := 0
	var words := PackedStringArray()
	for item: ItemData in items:
		total += got[item]
		if words.size() < 3:
			words.append("%d %s" % [got[item], item.display_name])
	if total > 0:
		GameEvents.notice.emit(ICON, "Ritirato", ", ".join(words) + (" e altri %d" % (items.size() - 3) if items.size() > 3 else ""))
	var left := waiting(player)
	if left > 0:
		GameEvents.notice.emit(ICON, "Magazzino pieno", "%d %s" % [left, "pezzo aspetta dov'è" if left == 1 else "pezzi aspettano dove sono"])
	return total


## Quante stazioni ferme possono riprendere l'ultima ricetta coi materiali dei bauli: «Rimetti al lavoro» si vede da due in su.
static func to_restart(player: Node) -> int:
	return _restart_plan(player).size()


## «Rimetti al lavoro»: ogni stazione ferma riprende l'ultima ricetta, riempita coi materiali dei bauli. Restituisce quante.
static func restart_all(player: Node) -> int:
	var plan := _restart_plan(player)
	for station in plan:
		var recipe := station.last
		for item in recipe.ingredients:
			var want := plan[station] * recipe.ingredients[item] - _inside(station, recipe, item).quantity
			if want > 0:
				take_stored(item, station.put(item, want), player)
	return plan.size()


## Stazione → prodotti che farebbe ripartendo. Un prodotto a testa a giro: con poca legna lavorano tutte, non solo la prima.
static func _restart_plan(player: Node) -> Dictionary[CraftingStation, int]:
	var plan: Dictionary[CraftingStation, int] = {}
	var here := stored(player)
	var kept := {}
	var open := stations(player).filter(_can_restart)
	for station: CraftingStation in open:
		kept[station] = _kept_for_pin(player, station.last.result, here)
	while not open.is_empty():
		for station: CraftingStation in open.duplicate():
			var recipe := station.last
			var n: int = plan.get(station, 0)
			var from := {}   # quello che il prodotto in più toglie ai bauli
			var fits := true
			for item in recipe.ingredients:
				var each := recipe.ingredients[item]
				var had := _inside(station, recipe, item).quantity
				from[item] = maxi((n + 1) * each - maxi(had, n * each), 0)
				var free := mini(here.get(item, 0), here.get(item, 0) + player.inventory.get_item_count(item) - int(kept[station].get(item, 0)))
				fits = fits and (n + 1) * each <= station.cap() and from[item] <= maxi(free, 0)
			if not fits:
				open.erase(station)
				continue
			for item: ItemData in from:
				here[item] = here.get(item, 0) - from[item]
			plan[station] = n + 1
	return plan


## Ferma, sa cosa rifare, ha posto per il prodotto e dentro non c'è altro.
static func _can_restart(station: CraftingStation) -> bool:
	var recipe := station.last
	return recipe != null and not station.is_working() and station.is_open(recipe) \
			and station.output.inventory.can_add(recipe.result, recipe.result_quantity) \
			and recipe.ingredients.keys().all(func(item: ItemData) -> bool: return _inside(station, recipe, item).item in [null, item]) \
			and (station.below(recipe) != null or station.fuel_slot.is_empty())


## La casella della stazione dove va quell'ingrediente.
static func _inside(station: CraftingStation, recipe: RecipeData, item: ItemData) -> Inventory.Slot:
	return station.material if item == station.above(recipe) else station.fuel_slot


## Oggetto → quanti servono a quello che il giocatore ha segnato, contando anche ciò che serve a fare i pezzi che mancano (le
## fibre delle funi). Tranne `making`: la stazione che lo fa sta già lavorando per il pezzo segnato.
static func _kept_for_pin(player: Node, making: ItemData, here: Dictionary[ItemData, int]) -> Dictionary[ItemData, int]:
	var out: Dictionary[ItemData, int] = {}
	var pinned: Resource = player.get_node(^"/root/Saga").pinned
	var todo := []
	if pinned:
		var cost: Dictionary = pinned.ingredients if pinned is RecipeData else pinned.cost
		for item: ItemData in cost:
			todo.append([item, cost[item]])
	while not todo.is_empty():
		var next: Array = todo.pop_back()
		var item: ItemData = next[0]
		var have: int = here.get(item, 0) + player.inventory.get_item_count(item)
		var missing := mini(next[1], int(out.get(item, 0)) + int(next[1]) - have)
		out[item] = out.get(item, 0) + next[1]
		var ways := RecipeBook.making(item)
		if missing > 0 and item != making and not ways.is_empty():
			var runs := ceili(float(missing) / ways[0].result_quantity)
			for part in ways[0].ingredients:
				todo.append([part, runs * ways[0].ingredients[part]])
	return out


# --- per la schermata ------------------------------------------------------------------------------------------

static func type_of(item: ItemData) -> Type:
	if item.kind == ItemData.Kind.TOOL or item.kind == ItemData.Kind.WEAPON:
		return Type.GEAR
	if item.can_wear() or item.bag_size > 0:
		return Type.WEAR
	if item.can_use():
		return Type.FOOD
	if item.is_furniture():
		return Type.FURNITURE
	return Type.RAW if RecipeBook.making(item).is_empty() else Type.WORKED


## Quello che c'è nei bauli, diviso per tipo e in ordine di nome: tipo → [oggetti].
static func by_type(here: Dictionary[ItemData, int]) -> Dictionary:
	var out := {}
	for type: Type in TYPE_NAMES:
		out[type] = []
	for item in here:
		out[type_of(item)].append(item)
	for type: Type in out:
		out[type].sort_custom(func(a: ItemData, b: ItemData) -> bool:
			return [-a.rarity, a.display_name] < [-b.rarity, b.display_name] if type in [Type.GEAR, Type.WEAR] else a.display_name < b.display_name)
	return out
