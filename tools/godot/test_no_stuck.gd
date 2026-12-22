extends SceneTree
## Prova headless di «Mai bloccati nella base» (docs/gameplay.md): un pezzo non si costruisce sopra il PG («Ci sei
## sopra») né se lo lascerebbe senza via d'uscita dal recinto («Ti chiuderesti dentro»); la porta lascia passare.
## Casetta iniziale: pavimenti (5..6, 7..8), porta sul bordo sud di (5,8), muri sugli altri bordi.
## timeout 180 Godot_Game_Engine_4.7.2_console.exe --headless --path . --fixed-fps 60 --script tools/godot/test_no_stuck.gd
## Esce con 0 se tutto passa (riga finale `NOSTUCK ok`), 1 altrimenti.

const SAVE := "user://test_no_stuck/character.json"
const BENCH: Resource = preload("res://data/build/build_workbench.tres")
const CHEST: Resource = preload("res://data/build/build_chest_wood.tres")
const WALL: Resource = preload("res://data/build/build_wall_wood.tres")
const SPOT_CHEST := 2
const SPOT_STATION := 3
const EDGE_N := 0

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
	# La casa parte in rovina (BasePlot.starter_layout): qui serve intera
	plot.place(load("res://data/build/build_floor_wood.tres"), Vector2i(6, 8))
	for edge: Vector3i in [Vector3i(6, 9, 0), Vector3i(7, 7, 1), Vector3i(7, 8, 1)]:
		plot.place(load("res://data/build/build_wall_wood.tres"), edge)

	# PG nella casetta, casella (6,7)
	_place(plot.cell_transform(Vector2i(6, 7)).origin)
	_check(plot.check(BENCH, Vector3i(6, 7, SPOT_STATION)) == "Ci sei sopra", "banco sulla casella del PG: «Ci sei sopra»")
	_check(plot.check(BENCH, Vector3i(5, 8, SPOT_STATION)) == "Ti chiuderesti dentro",
			"banco davanti alla porta, PG dentro: «Ti chiuderesti dentro» (%s)" % plot.check(BENCH, Vector3i(5, 8, SPOT_STATION)))
	_check(plot.check(CHEST, Vector3i(5, 8, SPOT_CHEST)) == "Ti chiuderesti dentro", "baule davanti alla porta: idem")
	_check(plot.check(BENCH, Vector3i(6, 8, SPOT_STATION)) == "", "banco in (6,8): la porta resta raggiungibile")
	_check(plot.check(CHEST, Vector3i(5, 7, SPOT_CHEST)) == "", "baule in (5,7): si passa ancora")

	# PG fuori dalla casetta: non resta chiuso lui, il banco davanti alla porta si può mettere
	_place(plot.cell_transform(Vector2i(5, 10)).origin)
	_check(plot.check(BENCH, Vector3i(5, 8, SPOT_STATION)) == "", "PG fuori dalla casetta: banco davanti alla porta ok")

	# Muro in mezzo alla casetta che, col banco, chiude il PG
	_place(plot.cell_transform(Vector2i(6, 7)).origin)
	plot.place(BENCH, Vector3i(5, 7, SPOT_STATION))
	_check(plot.check(WALL, Vector3i(6, 8, EDGE_N)) == "Ti chiuderesti dentro",
			"banco in (5,7) e muro tra (6,7) e (6,8): PG in (6,7) chiuso → rifiutato")
	_check(plot.check(WALL, Vector3i(6, 9, EDGE_N)) == "Occupato", "bordo già murato: Occupato")

	# Collisioni ridotte (~25%)
	plot.place(CHEST, Vector3i(6, 8, SPOT_CHEST))
	await process_frame
	var box: BoxShape3D = plot.node_at(Vector3i(6, 8, SPOT_CHEST)).get_node("Shape0").shape
	_check(box.size.x <= 0.9 and box.size.z <= 0.7, "baule: collisione ridotta (%s)" % box.size)

	print("NOSTUCK ok" if _fails == 0 else "NOSTUCK %d errori" % _fails)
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


func _place(at: Vector3) -> void:
	_player.global_position = Vector3(at.x, at.y + 0.1, at.z)
	_player.velocity = Vector3.ZERO


func _check(ok: bool, what: String) -> void:
	print(("  ok  " if ok else "  NO  ") + what)
	if not ok:
		_fails += 1
