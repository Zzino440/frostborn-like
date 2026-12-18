extends SceneTree
## Prova headless delle caselle a posto libero (docs/ui.md → «Caselle a posto libero»): riordinare dentro un contenitore,
## prendere e depositare su una casella precisa (vuota, stessa pila, scambio), salvataggio casella per casella
## e salvataggi vecchi (lista compatta) che si leggono ancora.
## timeout 60 Godot_Game_Engine_4.7.2_console.exe --headless --path . --script tools/godot/test_free_slots.gd
## Esce con 0 se tutto passa (riga finale `SLOTS ok`), 1 altrimenti.

const INVENTORY := preload("res://game/systems/inventory/inventory.gd")
const LOOT := preload("res://game/systems/inventory/loot_container.gd")
const WOOD: ItemData = preload("res://data/items/resources/res_wood_base.tres")
const STONE: ItemData = preload("res://data/items/resources/res_stone_base.tres")


class FakePlayer extends Node:
	signal gathered(item: ItemData, quantity: int)
	var inventory: Node


var _fails := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var player := FakePlayer.new()
	player.inventory = INVENTORY.new()
	player.add_child(player.inventory)
	root.add_child(player)
	var loot: Node = LOOT.new()
	loot.keep = true
	root.add_child(loot)
	var bag: Node = player.inventory
	var box: Node = loot.inventory

	# 1. Riordinare dentro il contenitore
	loot.fill({WOOD: 3})
	loot.arrange(0, 7)
	_check(box.slots[0].is_empty() and box.slots[7].item == WOOD and box.slots[7].quantity == 3, "contenitore: 0 → 7")

	# 2. Prendere su una casella precisa dello zaino (vuota)
	var got := []
	player.gathered.connect(func(i: ItemData, q: int): got.append([i, q]))
	_check(loot.take_to(7, player, 12) == 3 and bag.slots[12].item == WOOD and box.slots[7].is_empty(), "preso nella casella 12")
	_check(got == [[WOOD, 3]], "notifica Raccolto (%s)" % [got])

	# 3. Depositare su una casella precisa del baule, poi sulla stessa pila
	bag.slots[4].item = STONE
	bag.slots[4].quantity = 2
	_check(loot.put_to(4, player, 10) == 2 and box.slots[10].item == STONE and bag.slots[4].is_empty(), "depositato nella casella 10")
	bag.slots[5].item = STONE
	bag.slots[5].quantity = 1
	_check(loot.put_to(5, player, 10) == 1 and box.slots[10].quantity == 3, "unito alla pila della casella 10")

	# 4. Scambio tra zaino e baule
	_check(loot.put_to(12, player, 10) == 3 and box.slots[10].item == WOOD and bag.slots[12].item == STONE, "scambio legna ↔ pietra")

	# 5. Riordinare lo zaino
	bag.move(12, 0)
	_check(bag.slots[0].item == STONE and bag.slots[12].is_empty(), "zaino: 12 → 0")

	# 6. Salvataggio casella per casella
	var saved: Array = loot.to_save()
	_check(saved.size() == 12 and saved[10] == [WOOD.resource_path, 3] and saved[0] == null, "salvato con le posizioni")
	var again: Node = LOOT.new()
	again.keep = true
	root.add_child(again)
	again.load_saved(saved)
	_check(again.inventory.slots[10].item == WOOD and again.inventory.slots[0].is_empty(), "riletto nella casella 10")

	# 7. Salvataggio vecchio (lista compatta): si riempie dall'inizio
	var old: Node = LOOT.new()
	root.add_child(old)
	old.load_saved([[STONE.resource_path, 4], [WOOD.resource_path, 2]])
	_check(old.inventory.slots[0].item == STONE and old.inventory.slots[1].quantity == 2, "salvataggio vecchio letto")

	print("SLOTS ok" if _fails == 0 else "SLOTS FAILED (%d)" % _fails)
	quit(1 if _fails else 0)


func _check(ok: bool, what: String) -> void:
	print(("  ok  " if ok else "  NO  ") + what)
	if not ok:
		_fails += 1
