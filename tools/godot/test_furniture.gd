extends SceneTree
## Prova headless degli arredi dal Crafting (docs/gameplay.md → «Arredi dal Crafting»): il banco si crea col pannello C
## e finisce nello zaino, nella Costruzione compare solo nella linguetta Arredi (×1), piazzarlo lo toglie dallo zaino
## e lo fa sparire dalla colonna, smantellarlo lo rende. Salvataggio in un file temporaneo (user://test_furniture/).
## timeout 180 Godot_Game_Engine_4.7.2_console.exe --headless --path . --fixed-fps 60 --script tools/godot/test_furniture.gd
## Esce con 0 se tutto passa (riga finale `FURNITURE ok`), 1 altrimenti.

const SAVE := "user://test_furniture/character.json"
const WOOD: ItemData = preload("res://data/items/resources/res_wood_base.tres")
const STONE: ItemData = preload("res://data/items/resources/res_stone_base.tres")
const BENCH_ITEM: ItemData = preload("res://data/items/build/build_workbench.tres")
const BENCH: Resource = preload("res://data/build/build_workbench.tres")
const RECIPE: Resource = preload("res://data/recipes/recipe_build_workbench.tres")
const CRAFTING := preload("res://game/systems/crafting/crafting.gd")

var _fails := 0
var _main: Node
var _player: CharacterBody3D


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for f in [SAVE, SAVE + ".bak"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	var save_game: Node = root.get_node("SaveGame")
	save_game.path = SAVE
	save_game.enabled = true
	await _start()
	root.get_node("Hearth").level = 4   # focolare abbastanza alto per tutte le stazioni (Hearth.allows)
	var plot: Node3D = _main.map.get_node("BasePlot")
	var panel: Control = _main.find_child("BuildPanel", true, false)
	var crafting: Control = _main.find_child("CraftingPanel", true, false)

	# 1. Crafting: ricetta senza stazione (pannello C), il banco finisce nello zaino
	_check(RECIPE.station == &"" and RECIPE in crafting.recipes, "ricetta del banco nel pannello C")
	for item in RECIPE.ingredients:   # legna, pietra e fune (docs/gameplay.md → «Materiali stratificati, fase A»)
		_player.inventory.add_item(item, RECIPE.ingredients[item])
	var wood: int = _player.inventory.get_item_count(WOOD)
	_check(CRAFTING.craft(RECIPE, _player.inventory), "banco creato")
	_check(_player.inventory.get_item_count(BENCH_ITEM) == 1 and _player.inventory.get_item_count(WOOD) == wood - RECIPE.ingredients[WOOD],
			"nello zaino: 1 banco, legno speso")

	# 2. Costruzione: solo nella linguetta Arredi, con ×1
	panel.show()
	await process_frame
	var i: int = plot.pieces.find(BENCH)
	_check(not panel._tiles[i].visible, "Strutture: il banco non c'è")
	panel._on_tab(1)
	_check(panel._tiles[i].visible and panel._costs[i][BENCH_ITEM].text == "×1", "Arredi: banco ×1")
	_check(not panel._empty.visible, "Arredi: niente scritta «vuoto»")

	# 3. Piazzarlo lo toglie dallo zaino e dalla colonna
	panel._pick(i)
	_check(panel._reason == "", "fantasma su un posto libero (%s)" % panel._reason)
	panel._on_confirm()
	await process_frame
	_check(plot.stations.size() == 1 and _player.inventory.get_item_count(BENCH_ITEM) == 0, "piazzato: zaino senza banco")
	_check(panel._piece == null and not panel._tiles[i].visible and panel._empty.visible,
			"ultimo piazzato: casella sparita, scritta «crealo dal Crafting»")
	_check(not panel._why.visible, "posato l'ultimo: nessuna scritta rossa rimasta accanto")

	# 4. Smantellarlo lo rende
	var spot: Vector3i = plot.stations.keys()[0]
	panel._set_target(spot)
	panel._on_remove()
	await process_frame
	_check(plot.stations.is_empty() and _player.inventory.get_item_count(BENCH_ITEM) == 1, "smantellato: banco nello zaino")
	_check(panel._tiles[i].visible, "di nuovo negli Arredi")
	panel.hide()

	# 5. Recinto nuovo (ritorno da un viaggio): le caselle si rifanno senza quelle vecchie
	panel._plot = null
	panel.show()
	await process_frame
	_check(panel._tiles.size() == plot.pieces.size() and panel._tiles[i].visible, "riaperto su un recinto nuovo: caselle rifatte")
	panel.hide()

	print("FURNITURE ok" if _fails == 0 else "FURNITURE %d errori" % _fails)
	quit(0 if _fails == 0 else 1)


func _start() -> void:
	change_scene_to_file("res://game/main/main.tscn")
	while current_scene == null:
		await process_frame
	_main = current_scene
	_player = _main.get_node("Player")
	while _player.process_mode == Node.PROCESS_MODE_DISABLED:
		await process_frame
	for n in 10:
		await physics_frame


func _check(ok: bool, what: String) -> void:
	print(("  ok  " if ok else "  NO  ") + what)
	if not ok:
		_fails += 1
