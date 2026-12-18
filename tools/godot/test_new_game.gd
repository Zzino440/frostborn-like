extends SceneTree
## Prova headless di «Nuova partita» del menu cheat (SaveGame.new_game, docs/ui.md → «Menu cheat»): con zaino,
## base e mappa cambiati e salvati, dopo il reset c'è lo zaino iniziale, la base com'è all'inizio, nessun albero
## tagliato, e la copia del vecchio file. Salvataggio in un file temporaneo (user://test_new_game/).
## timeout 180 Godot_Game_Engine_4.7.2_console.exe --headless --path . --fixed-fps 60 --script tools/godot/test_new_game.gd
## Esce con 0 se tutto passa (riga finale `NEW GAME ok`), 1 altrimenti.

const DIR := "user://test_new_game/"
const SAVE := DIR + "character.json"
const WOOD: ItemData = preload("res://data/items/resources/res_wood_base.tres")

var _fails := 0
var _main: Node
var _player: CharacterBody3D


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	for f in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(DIR + f))
	var save_game: Node = root.get_node("SaveGame")
	save_game.path = SAVE
	save_game.enabled = true
	await _start()
	var wood_start: int = _player.inventory.get_item_count(WOOD)
	var pieces_start: int = _main.map.get_node("BasePlot").to_dict().get("pieces", []).size()

	# Partita cambiata e salvata: legno in più, base vuota, uno stato della mappa
	_player.inventory.add_item(WOOD, 30)
	save_game.save()
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	saved.world = {"base": {"0,0": "gone"}}
	saved.base.pieces = []
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	f.store_string(JSON.stringify(saved))
	f.close()
	_main.queue_free()
	await process_frame
	await _start()
	_check(_player.inventory.get_item_count(WOOD) == wood_start + 30, "partita cambiata riletta (legno +30)")
	_check(_main.map.get_node("BasePlot").to_dict().pieces.is_empty(), "partita cambiata riletta (base vuota)")

	# Nuova partita
	save_game.new_game()
	await process_frame
	await _wait_new_scene()
	_check(_player.inventory.get_item_count(WOOD) == wood_start, "zaino iniziale (legno %d)" % _player.inventory.get_item_count(WOOD))
	_check(_main.map.get_node("BasePlot").to_dict().pieces.size() == pieces_start, "base come all'inizio")
	_check(FileAccess.file_exists(SAVE), "file nuovo scritto")
	var fresh: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	_check(not fresh.get("world", {}).get("base", {}).has("0,0"), "stato della mappa azzerato")
	var copies := Array(DirAccess.get_files_at(DIR)).filter(func(n: String) -> bool: return n.begins_with("character.2"))
	_check(copies.size() == 1, "copia del vecchio file tenuta")
	print("NEW GAME ok" if _fails == 0 else "NEW GAME: %d errori" % _fails)
	quit(1 if _fails else 0)


func _start() -> void:
	change_scene_to_file("res://game/main/main.tscn")
	await _wait_new_scene()


func _wait_new_scene() -> void:
	while current_scene == null or current_scene == _main or not is_instance_valid(current_scene):
		await process_frame
	_main = current_scene
	_player = _main.get_node("Player")
	while _player.process_mode == Node.PROCESS_MODE_DISABLED:
		await process_frame
	for i in 10:
		await physics_frame


func _check(ok: bool, what: String) -> void:
	print(("  ok  " if ok else "  NO  ") + what)
	if not ok:
		_fails += 1
