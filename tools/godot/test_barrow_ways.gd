extends SceneTree
## Prova headless delle due porte di un tumulo (docs/dungeon.md → «Entrare e uscire»), nel gioco vero: si entra camminando dalla luce di
## fuori, si esce nella luce che copre tutto e sotto si apre la mappa del mondo, «Torna» riporta un passo dentro, e a cose finite si esce
## anche dalla scala in fondo. In nessun momento il PG resta fermo o protetto per sempre.
## timeout 120 Godot_Game_Engine_4.7.2_console.exe --headless --path . --fixed-fps 60 --script tools/godot/test_barrow_ways.gd
## Esce con 0 se tutto passa (riga finale `WAYS ok`), 1 altrimenti.

var _fails := 0
var _main: Node
var _player: CharacterBody3D


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var save_game: Node = root.get_node("SaveGame")
	save_game.path = "user://test_barrow_ways/character.json"
	save_game.enabled = false
	change_scene_to_file("res://game/main/main.tscn")
	while current_scene == null:
		await process_frame
	_main = current_scene
	_player = _main.get_node("Player")
	await _uncovered()

	load("res://game/world/barrow/barrow.gd").next_seed = 5
	_main._show_world_map(false)
	_main._on_place_entered(load("res://data/places/place_barrow_hunter.tres"))
	await _uncovered()
	var map: Node3D = _main.map
	var spawn: Vector3 = map.spawn_point.global_position
	_check(_player.global_position.z > spawn.z + 1.2 and _player.frozen, "si comincia fuori, fra le pietre, e i comandi aspettano")
	await _seconds(0.5)
	_check(_player.global_position.z < spawn.z + 1.6 and _main._world_map == null, "cammina verso la scala senza uscire dalla porta che ha accanto")
	await _seconds(1.2)
	_check(_flat(_player.global_position, spawn) < 0.35 and not _player.frozen, "si ferma in cima alla scala e risponde")
	_check(absf(_player.global_position.y - spawn.y) < 0.3, "sul pianerottolo, non sotto")

	await _out_and_back(map, map._exits[0], Vector3.BACK, "la porta da cui si è scesi")

	map.hall.king.free()                   # il re non c'entra: conta la via che si apre
	_check(not map.hall.day.visible, "finché la via è chiusa in fondo non c'è luce")
	map.hall._open_back()
	await _seconds(2.6)
	_check(map.hall.day.visible, "aperta la via arriva il giorno")
	map.here = map.rooms.size() - 1
	map._show_rooms()
	await _out_and_back(map, map._exits[1], Vector3.FORWARD, "la scala in fondo")
	print("WAYS ok" if _fails == 0 else "WAYS %d errori" % _fails)
	quit(0 if _fails == 0 else 1)


## Da un passo dentro va verso `door`: cammina fuori, la luce copre, si apre la mappa del mondo; poi «Torna».
func _out_and_back(map: Node3D, door: Vector3, out: Vector3, what: String) -> void:
	_player.global_position = door - out * 0.7 + Vector3.UP * 0.1
	await _seconds(0.3)
	_check(_player.frozen and _player.health.invulnerable and _main._world_map == null, what + ": esce da solo, e intanto niente lo tocca")
	await _seconds(0.6)
	_check((_player.global_position - door).dot(out) > 0.3, what + ": passa la soglia (%.1f m)" % (_player.global_position - door).dot(out))
	_check(map.veil() != null and map.veil().visible, what + ": la luce copre lo schermo")
	await _seconds(0.8)
	_check(_main._world_map != null and not _player.frozen and not _player.health.invulnerable, what + ": si apre la mappa del mondo, e il PG è di nuovo libero e vulnerabile")
	await _seconds(1.2)
	_check(not map.veil().visible, what + ": la luce è passata oltre")
	_main._on_world_map_back()
	await _seconds(0.2)
	_check(_main._world_map == null and _player.visible, what + ": «Torna»")
	await _seconds(2.0)
	_check(_flat(_player.global_position, door - out * 1.4) < 0.35 and not _player.frozen and _main._world_map == null, what + ": è un passo dentro, e ci resta")
	_check(not map.veil().visible, what + ": la luce si è ritirata")


## Caricata la mappa e tolta la schermata di caricamento, nello stesso fotogramma.
func _uncovered() -> void:
	while _player.process_mode == Node.PROCESS_MODE_DISABLED or _main.get_node("LoadingScreen").visible:
		await process_frame


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _seconds(time: float) -> void:
	for n in int(time * 60.0):
		await physics_frame


func _check(ok: bool, what: String) -> void:
	print(("  ok   " if ok else "  NO   ") + what)
	if not ok:
		_fails += 1
