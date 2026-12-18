extends SceneTree
## Prova headless della ripresa nella mappa dove si giocava (docs/world.md → «Ripresa») e del cheat «Torna alla base»:
## in una zona si salva il luogo, al riavvio si riparte dalla mappa del mondo ferma sulla zona con la modale aperta, ed
## «Entra» rimette nella zona dal suo punto di partenza; go_home riporta alla base;
## un luogo sconosciuto nel file fa partire dalla base. Salvataggio in un file temporaneo (user://test_resume/).
## timeout 180 Godot_Game_Engine_4.7.2_console.exe --headless --path . --fixed-fps 60 --script tools/godot/test_resume.gd
## Esce con 0 se tutto passa (riga finale `RESUME ok`), 1 altrimenti.

const SAVE := "user://test_resume/character.json"
var BASE: Resource   # load nel _run: un preload qui compila game_map.gd prima degli autoload
var PINE: Resource

var _fails := 0
var _main: Node
var _player: CharacterBody3D


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	BASE = load("res://data/places/place_base.tres")
	PINE = load("res://data/places/place_pine_forest.tres")
	for f in [SAVE, SAVE + ".bak"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	var save_game: Node = root.get_node("SaveGame")
	save_game.path = SAVE
	save_game.enabled = true
	await _start()
	_check(_main.place == BASE, "primo avvio: nella base")

	# 1. Nel bosco di pini e si chiude il gioco
	save_game.remember()
	_main.get_node("World").remove_child(_main.map)
	_main.map.queue_free()
	_main._load_place(PINE)
	await _frames(5)
	save_game.save()
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	_check(saved.player.place == PINE.resource_path and saved.player.pos == [], "salvato il bosco, senza posizione (%s)" % [saved.player])

	# 2. Riavvio: mappa del mondo sul bosco con «Entra» pronto, poi «Entra» → nel bosco, al suo punto di partenza
	await _restart()
	var wm: Node = _main._world_map
	_check(wm != null and wm.current == PINE, "riavvio: sulla mappa del mondo, sul bosco di pini")
	_check(wm != null and wm.get_node("%Modal").visible, "modale del bosco aperta («Entra»)")
	_check(not _player.visible and _player.process_mode == Node.PROCESS_MODE_DISABLED, "PG fermo e nascosto sotto la mappa")
	if wm:
		wm.get_node("%Enter").pressed.emit()
	while _player.process_mode == Node.PROCESS_MODE_DISABLED:
		await process_frame
	await _frames(10)
	_check(_main._world_map == null, "«Entra»: mappa del mondo chiusa")
	var spawn: Vector3 = _main.map.spawn_point.global_position
	var flat := Vector2(_player.global_position.x - spawn.x, _player.global_position.z - spawn.z)
	_check(_main.place == PINE, "riavvio: nel bosco di pini")
	_check(flat.length() < 3.0, "al punto di partenza del bosco (%.1f m)" % flat.length())

	# 3. Cheat «Torna alla base»
	_main.go_home()
	await _frames(10)
	_check(_main.place == BASE and _main.map.persistent, "cheat: di nuovo nella base")
	save_game.save()
	saved = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	_check(saved.player.place == BASE.resource_path, "salvata la base")

	# 4. Luogo sconosciuto nel file: si parte dalla base
	saved.player.place = "res://data/places/non_esiste.tres"
	FileAccess.open(SAVE, FileAccess.WRITE).store_string(JSON.stringify(saved))
	await _restart()
	_check(_main.place == BASE, "luogo sconosciuto: nella base")

	print("RESUME ok" if _fails == 0 else "RESUME FAILED (%d)" % _fails)
	quit(1 if _fails else 0)


func _start() -> void:
	change_scene_to_file("res://game/main/main.tscn")
	while current_scene == null:
		await process_frame
	_main = current_scene
	_player = _main.get_node("Player")
	while _player.process_mode == Node.PROCESS_MODE_DISABLED and not _main._world_map:   # caricamento: PG fuori dalla fisica
		await process_frame
	await _frames(10)


func _restart() -> void:
	_main.queue_free()
	await process_frame
	await _start()


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _check(ok: bool, what: String) -> void:
	print(("  ok  " if ok else "  NO  ") + what)
	if not ok:
		_fails += 1
