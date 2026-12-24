extends SceneTree
## Prova headless dei versi d'ambiente (docs/world.md → «Suoni d'ambiente a strati»): in ogni zona il PG sta fermo in mezzo per due
## minuti, senza che nessuno lo veda, e si contano i versi da fermo dei nemici e quelli dell'ambiente (uccelli, corvi, legni).
## timeout 170 Godot_Game_Engine_4.7.2_console.exe --headless --fixed-fps 60 --path . --script tools/godot/test_calls.gd [-- --place=stone_field]
## Esce con 0 se tutto passa (riga finale `CALLS ok`), 1 altrimenti.

const PLACES: Array[String] = ["pine_forest", "stone_field", "dark_wood", "dead_forest", "rock_gorge", "iron_peaks"]
const SECONDS := 120
const CLOSEST := 8.0                   ## secondi: due versi di nemici più vicini di così sono un coro
const MOST := 12                       ## versi di nemici in due minuti

var _fails := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.get_node("SaveGame").enabled = false
	seed(7)
	var only := ""
	for arg in OS.get_cmdline_user_args():
		only = arg.trim_prefix("--place=")
	for place in PLACES:
		if only in ["", place]:
			await _listen(place)
	print("CALLS ok" if _fails == 0 else "CALLS %d errori" % _fails)
	quit(0 if _fails == 0 else 1)


func _listen(id: String) -> void:
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	var player: Node3D = load("res://game/player/player.tscn").instantiate()
	world.add_child(player)
	var camera := Camera3D.new()
	world.add_child(camera)
	var place = load("res://data/places/place_%s.tres" % id)
	var map: Node3D = place.map_scene.instantiate()
	load("res://game/world/zones/zone_rules.gd").prepare(map, place)
	world.add_child(map)
	await physics_frame
	player.dead = true                    # nessuno lo vede: restano fermi o vagano
	player.set_physics_process(false)
	player.global_position = Vector3.ZERO
	camera.global_position = Vector3(0.0, 12.0, 8.0)
	var idle := {}
	var beasts := 0
	for enemy in map.find_child("Enemies", true, false).get_children():
		if enemy.data.idle_sound:
			idle[enemy.data.idle_sound] = true
			beasts += 1
	var tick := [0]
	var calls: Array[float] = []
	var heard := func(node: Node) -> void:
		if node is AudioStreamPlayer3D and node.stream in idle:
			calls.append(tick[0] / 60.0)
	node_added.connect(heard)
	var ambient := map.get_node("AmbientSound")
	var birds := 0
	var last_wait := 0.0
	for i in SECONDS * 60:
		tick[0] = i
		await physics_frame
		var left: float = ambient._bird_timer.time_left
		if left > last_wait + 0.1:
			birds += 1
		last_wait = left
	node_added.disconnect(heard)
	var closest := INF
	for i in range(1, calls.size()):
		closest = minf(closest, calls[i] - calls[i - 1])
	print("%s: %d nemici con la voce, in %d s %d versi (i più vicini a %.1f s), ambiente %d" % [id, beasts, SECONDS, calls.size(), closest, birds])
	_check(beasts > 0 and not calls.is_empty(), "%s: ogni tanto qualcuno si sente" % id)
	_check(calls.size() <= MOST and closest >= CLOSEST, "%s: uno alla volta, senza coro" % id)
	world.queue_free()
	await process_frame
	await process_frame


func _check(ok: bool, what: String) -> void:
	print(("  ok  " if ok else "  NO  ") + what)
	if not ok:
		_fails += 1
