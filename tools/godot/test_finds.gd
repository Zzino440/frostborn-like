extends SceneTree
## Prova headless degli imprevisti e del gelo (docs/world.md → «Imprevisti», «Il gelo»). Ai Picchi di ferro: il vecchio
## fuoco c'è sempre, il gelo sale da scoperti e non coi vestiti caldi, il fuoco riacceso lo scioglie e fa riposare, partendo
## sparisce. Dalle quattro terre nuove si esce fermandosi nella nebbia. Poi ogni imprevisto in una terra: trova posto, ha
## roba dentro, le sue bestie o il suo draugr con l'argento.
## timeout 170 Godot_Game_Engine_4.7.2_console.exe --headless --path . --fixed-fps 60 --script tools/godot/test_finds.gd
## Esce con 0 se tutto passa (riga finale `FINDS ok`), 1 altrimenti.

const WARMTH := 6                ## StatModifier.Stat.WARMTH: qui i nomi degli autoload e chi li usa non ci sono ancora
const DIR := "res://game/world/zones/finds/"

var _fails := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var save_game: Node = root.get_node("SaveGame")
	save_game.path = "user://test_finds/character.json"
	save_game.enabled = false
	change_scene_to_file("res://game/main/main.tscn")
	while current_scene == null:
		await process_frame
	var main := current_scene
	var player: CharacterBody3D = main.get_node("Player")
	while player.process_mode == Node.PROCESS_MODE_DISABLED:
		await process_frame

	_go(main, "iron_peaks")
	await _cold(main, player)
	_go(main, "stone_field")
	_check(player.health.frost == 0.0, "lasciati i Picchi il gelo sparisce")

	for id: String in ["dark_wood", "rock_gorge", "dead_forest", "iron_peaks"]:
		_go(main, id)
		await _check_exit(main, player, id)

	_check_pick()
	for id: String in ["pine_forest", "dark_wood", "dead_forest"]:
		for file: String in ["find_traveller", "find_carcass", "find_cache", "find_miser", "find_fire"]:
			await _check_find(id, file)
	print("FINDS ok" if _fails == 0 else "FINDS %d errori" % _fails)
	quit(0 if _fails == 0 else 1)


## Come viaggiarci, ma senza nemici: qui contano il freddo e il fuoco.
func _go(main: Node, id: String) -> void:
	main.map.free()
	main._load_place(load("res://data/places/place_%s.tres" % id))
	for enemy in main.map.get_node(^"Props/Enemies").get_children():
		enemy.free()


func _cold(main: Node, player: CharacterBody3D) -> void:
	var health: Node = player.health
	var marks: Array = main.map.get_node(^"Props/Landmarks").get_children()
	var fires := marks.filter(func(n: Node) -> bool: return n.scene_file_path == DIR + "find_fire.tscn")
	_check(fires.size() == 1, "ai Picchi c'è sempre un vecchio fuoco")
	_check(marks.size() >= 4 and marks.size() <= 5, "la conca di ghiaccio, la nave, il fuoco e uno o due imprevisti: %d" % marks.size())
	if fires.is_empty():
		return
	await _seconds(4.0)
	_check(health.frost == 0.0, "con lo scudo d'ingresso il freddo non morde")
	await _seconds(11.0)
	_check(health.frost > 0.012 and health.frost < 0.025, "allo scoperto il gelo sale piano: %.4f in 10 s" % health.frost)
	var drawn := [0]
	main.find_child("Vitals", true, false).draw.connect(func() -> void: drawn[0] += 1)
	health.frost = 0.3
	_check(is_equal_approx(health.health, health.max_health * 0.7), "il gelo toglie la vita che ci sta sopra: %.1f" % health.health)
	health.heal(1000.0)
	_check(is_equal_approx(health.health, health.max_health * 0.7), "curarsi non passa il gelo")
	await process_frame
	await process_frame
	_check(drawn[0] > 0, "la linea della vita si ridisegna col ghiaccio")
	var modifier: Script = load("res://game/items/stat_modifier.gd")
	var warm: Array[StatModifier] = [modifier.make(WARMTH, 25.0)]
	player.stats.add_buff(&"test_warm", "Prova", null, warm, 600.0)
	var before: float = health.frost
	await _seconds(10.0)
	_check(health.frost - before > 0.005 and health.frost - before < 0.011, "metà dei vestiti caldi, metà del gelo: +%.4f" % (health.frost - before))
	warm = [modifier.make(WARMTH, 50.0)]
	player.stats.add_buff(&"test_warm", "Prova", null, warm, 600.0)
	before = health.frost
	await _seconds(5.0)
	_check(is_equal_approx(health.frost, before), "vestiti pesanti: il gelo non sale più")

	var fire: Node3D = fires[0]
	var use: Node = fire.get_node(^"Loot")
	var wood: Resource = load("res://data/items/resources/res_wood_base.tres")
	player.inventory.remove_item(wood, player.inventory.get_item_count(wood))
	player.global_position = fire.global_position + fire.global_basis.z * 1.5 + Vector3(0, 0.2, 0)
	player.choose_container(use)   # toccato: vince su una roccia vicina
	await _seconds(0.5)
	_check(player.container == use, "arrivati al fuoco il pulsante offre di riaccenderlo")
	use.used.emit(player)
	_check(use.active and not fire.get_node(^"Fire/Light").visible, "senza legna il fuoco resta spento")
	player.inventory.add_item(wood, 3)
	use.used.emit(player)
	_check(not use.active and fire.get_node(^"Fire/Light").visible, "con la legna si riaccende")
	_check(player.inventory.get_item_count(wood) == 1, "costa due pezzi di legna")
	player.global_position = fire.global_position + Vector3(0, 0.2, 1.6)
	before = health.frost
	await _seconds(2.0)
	_check(health.frost < before - 0.05, "accanto al fuoco il gelo si scioglie: %.3f → %.3f" % [before, health.frost])
	await _seconds(6.0)
	_check(health.frost == 0.0, "e poi sparisce")
	_check(player.stats.has_buff(&"rested"), "fermi accanto al fuoco ci si riposa")
	player.stats.remove_buff(&"test_warm")
	health.frost = 0.2


## Dalle terre nuove si esce fermandosi nella nebbia, come dalle altre, e non appena arrivati.
func _check_exit(main: Node, player: CharacterBody3D, id: String) -> void:
	var left := [0]
	main.map.exit_reached.disconnect(main._on_exit_reached)   # niente plastico qui: conta il segnale
	main.map.exit_reached.connect(func() -> void: left[0] += 1)
	await _seconds(1.0)
	_check(left[0] == 0, id + ": appena arrivati non si esce")
	var p := player.global_position
	player.global_position += Vector3(signf(p.x), 0, 0) * 5.5 if absf(p.x) > absf(p.z) else Vector3(0, 0, signf(p.z)) * 5.5
	await _seconds(1.2)
	_check(left[0] > 0, id + ": fermandosi nella nebbia si esce")


## Mai lo stesso imprevisto due uscite di fila, e in una terra fredda il fuoco c'è sempre.
func _check_pick() -> void:
	var finds: Script = load(DIR + "zone_finds.gd")
	var last: Array = finds.pick(false)
	for i in 40:
		var now: Array = finds.pick(false)
		_check(now.size() in [1, 2], "imprevisti per visita: %d" % now.size())
		for path: String in now:
			_check(not path in last and now.count(path) == 1, "imprevisto ripetuto: " + path)
		last = now
	_check(DIR + "find_fire.tscn" in finds.pick(true), "dove fa freddo il fuoco c'è")


func _check_find(id: String, file: String) -> void:
	var where := "%s in %s" % [file, id]
	var place: Resource = load("res://data/places/place_%s.tres" % id)
	var map: Node3D = place.map_scene.instantiate()
	var props: Node3D = map.get_node(^"Props")
	props.place = place
	var before: int = props.landmarks.size()
	props.landmarks = props.landmarks + ([load(DIR + file + ".tscn")] as Array[PackedScene])
	root.add_child(map)
	var found := props.get_node(^"Landmarks").get_children().filter(func(n: Node) -> bool: return n.scene_file_path.get_file() == file + ".tscn")
	_check(found.size() == 1 and props.get_node(^"Landmarks").get_child_count() == before + 1, where + ": trova posto")
	if found.is_empty():
		map.free()
		return
	var at: Vector3 = found[0].global_position
	var foes := props.get_node(^"Enemies").get_children().filter(func(n: Node) -> bool: return n is CharacterBody3D)
	_check(foes.size() <= 15, "%s: %d nemici in tutto" % [where, foes.size()])
	var near := foes.filter(func(n: Node3D) -> bool: return n.position.distance_to(at) < 3.5)
	match file:
		"find_traveller", "find_cache", "find_carcass":
			_check(not found[0].get_node(^"Loot").is_empty(), where + ": c'è della roba dentro")
			if file == "find_carcass":
				_check(near.size() >= 2, "%s: %d bestie attorno" % [where, near.size()])
		"find_miser":
			_check(near.size() == 1, where + ": il draugr è al suo posto")
			if near.size() == 1:
				var plain: Resource = load(near[0].scene_file_path).instantiate().data
				var silver: Resource = load("res://data/items/resources/res_silver_barrow.tres")
				_check(near[0].data.max_health > plain.max_health * 1.5 and near[0].data.drops.get(silver, 0) >= 1, where + ": più duro, con l'argento")
				_check(not plain.drops.has(silver), where + ": gli altri draugr restano come prima")
	await process_frame
	map.free()


func _seconds(time: float) -> void:
	for i in roundi(time * 60.0):
		await physics_frame


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
		printerr("FALLITO: " + what)
