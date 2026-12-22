class_name Supplies
## Quello che il giocatore ha sotto mano per creare: lo zaino e, da dentro il recinto della base, i suoi bauli
## (docs/gameplay.md → «Creare coi materiali dei bauli»). Si prende sempre prima dallo zaino.
## Solo funzioni statiche: si chiede ogni volta al giocatore (Player), niente da tenere aggiornato.


## I bauli della base a portata: tutti, ma solo da dentro il recinto. Le stazioni e i bauli delle zone non contano.
static func chests(player: Node) -> Array[LootContainer]:
	var out: Array[LootContainer] = []
	var plot: Node = player.get_tree().get_first_node_in_group(&"base_plot")
	if plot and plot.in_plot(plot.cell_at(player.global_position)):
		for body in player.get_tree().get_nodes_in_group(LootContainer.GROUP):
			var loot := LootContainer.of(body)
			if loot and loot.keep and not body is CraftingStation:
				out.append(loot)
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


## Toglie fino a `quantity` pezzi: prima lo zaino, poi i bauli. Di attrezzi e armi va via il più consumato.
static func take(item: ItemData, quantity: int, player: Node) -> void:
	var left := quantity
	while left > 0 and item.wears_out() and player.inventory.take_worn(item) >= 0.0:
		left -= 1
	var in_bag := mini(left, player.inventory.get_item_count(item))
	player.inventory.remove_item(item, in_bag)
	left -= in_bag
	for loot in chests(player):
		if left <= 0:
			return
		var here := mini(left, loot.inventory.get_item_count(item))
		if here > 0:
			loot.inventory.remove_item(item, here)
			loot.changed.emit()   # la base si salva
			left -= here
