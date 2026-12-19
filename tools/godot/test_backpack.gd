extends SceneTree
## Prova headless del primo zaino (docs/gameplay.md → «Zaino: caselle e primo zaino»): Zaino da 15 caselle, ricetta
## a mano, «Usa» che lo porta a 20 e consuma lo zaino, secondo zaino che non serve, pannelli che crescono, salvataggio.
## timeout 180 Godot_Game_Engine_4.7.2_console.exe --headless --path . --fixed-fps 60 --script tools/godot/test_backpack.gd
## Esce con 0 se tutto passa (riga finale `BACKPACK ok`), 1 altrimenti.

const SAVE := "user://test_backpack/character.json"
const BAG: ItemData = preload("res://data/items/bags/bag_backpack_base.tres")
const RECIPE: RecipeData = preload("res://data/recipes/recipe_bag_backpack_base.tres")

var _fails := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var save_game: Node = root.get_node("SaveGame")
	save_game.path = SAVE
	save_game.enabled = false
	change_scene_to_file("res://game/main/main.tscn")
	while current_scene == null:
		await process_frame
	var main := current_scene
	var player: CharacterBody3D = main.get_node("Player")
	while player.process_mode == Node.PROCESS_MODE_DISABLED:
		await process_frame
	for i in 10:
		await physics_frame
	var inv: Inventory = player.inventory
	var hud: Node = main.get_node("Hud")
	var panel: Control = main.get_node("Hud/Root/InventoryPanel")

	_check(inv.slots.size() == 15, "zaino iniziale: %d caselle" % inv.slots.size())
	var crafting: Control = main.get_node("Hud/Root/CraftingPanel")
	_check(RECIPE in crafting.recipes and RECIPE.station == &"", "ricetta nel Crafting, a mano")

	# Crafting: con gli ingredienti esce lo zaino
	inv.clear()
	for item in RECIPE.ingredients:
		inv.add_item(item, RECIPE.ingredients[item])
	Crafting.craft(RECIPE, inv)
	_check(inv.get_item_count(BAG) == 1, "zaino creato")

	# Usa: 20 caselle, zaino consumato, pannello cresciuto
	hud._toggle(panel, true)
	await process_frame
	panel._select(0)
	_check(panel._action.text == "Usa" and not panel._action.disabled, "pulsante «%s»" % panel._action.text)
	panel._on_action()
	await process_frame
	_check(inv.slots.size() == 20 and inv.get_item_count(BAG) == 0, "usato: %d caselle, zaino consumato" % inv.slots.size())
	_check(panel._slots.size() == 20, "Zaino nel pannello: %d caselle" % panel._slots.size())

	# Un secondo zaino non allarga di più e non si consuma
	inv.add_item(BAG)
	player.use_item(BAG)
	_check(inv.slots.size() == 20 and inv.get_item_count(BAG) == 1, "secondo zaino: niente, resta nello zaino")

	# Salvataggio: la misura torna
	var data: Dictionary = save_game._data()
	_check(data.player.inventory_size == 20, "salvato: inventory_size %s" % data.player.inventory_size)
	inv.clear()
	inv.grow_to(15)                                   # mai più piccolo
	_check(inv.slots.size() == 20, "grow_to non rimpicciolisce")
	data.player.inventory[19] = [BAG.resource_path, 1]
	save_game.apply(player, data)
	var fresh := inv
	_check(fresh.slots.size() == 20, "ricaricato: %d caselle, l'ultima piena" % fresh.slots.size()) if fresh.slots[19].item == BAG else _check(false, "ultima casella vuota")

	print("BACKPACK ok" if _fails == 0 else "BACKPACK: %d errori" % _fails)
	quit(1 if _fails else 0)


func _check(ok: bool, what: String) -> void:
	print(("  ok  " if ok else "  NO  ") + what)
	if not ok:
		_fails += 1
