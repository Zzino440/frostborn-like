extends SceneTree
## Prova headless: nella Pietraia un lupo con il masso più grande tra lui e il PG deve aggirarlo e mordere
## (Enemy._start_detour; prima restava fermo contro il masso). Massi a caso a ogni ingresso: 3 giri.
## timeout 300 Godot_Game_Engine_4.7.2_console.exe --headless --path . --fixed-fps 60 --script tools/godot/test_enemy_detour.gd
## Esce con 0 se tutto passa (riga finale `DETOUR ok`), 1 altrimenti.

const ROUNDS := 3
const SECONDS := 10


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var save_game: Node = root.get_node("SaveGame")
	save_game.path = "user://test_enemy_detour/character.json"
	save_game.enabled = false
	change_scene_to_file("res://game/main/main.tscn")
	while current_scene == null:
		await process_frame
	var main := current_scene
	var player: CharacterBody3D = main.get_node("Player")
	while player.process_mode == Node.PROCESS_MODE_DISABLED:
		await process_frame
	var fails := 0
	for round in ROUNDS:
		main.map.queue_free()
		main._load_place(load("res://data/places/place_stone_field.tres"))
		for i in 30:
			await physics_frame
		player.health.reset()
		var map: Node = main.map
		var data = map.terrain.data
		# Un lupo solo: le zone hanno nemici misti (il primo del gruppo è un draugr, che vede a 9 m) e gli altri morderebbero al suo posto
		var enemies: Node = null
		for other in get_nodes_in_group(&"enemies").filter(func(e: Node) -> bool: return map.is_ancestor_of(e)):
			enemies = other.get_parent()
			other.free()
		var wolf: Node3D = load("res://game/world/enemies/wolf.tscn").instantiate()
		enemies.add_child(wolf)
		player.shield(0.0)   # niente scudo d'ingresso: i morsi contano da subito
		var props: Node = map.find_children("*", "", true, false).filter(func(n: Node) -> bool: return "_boulders" in n)[0]
		var edge: float = map.get_node("MapEdge").exit_at - 3.0   # vicino all'uscita si aprirebbe la mappa del mondo
		var k := -1
		for j in props._boulder_r.size():
			var c: Vector3 = props._boulders[j]
			var far: float = maxf(absf(c.x) + props._boulder_r[j] + 3.0, absf(c.z))
			if far < edge and (k < 0 or props._boulder_r[j] > props._boulder_r[k]):
				k = j
		var center: Vector3 = props._boulders[k]
		var radius: float = props._boulder_r[k]
		var prey: Vector3 = center + Vector3.RIGHT * (radius + 1.5)
		var start: Vector3 = center - Vector3.RIGHT * (radius + 3.0)
		player.global_position = Vector3(prey.x, data.get_height(prey) + 0.1, prey.z)
		player.velocity = Vector3.ZERO
		wolf.global_position = Vector3(start.x, data.get_height(start), start.z)
		wolf.home = wolf.global_position
		await physics_frame
		wolf.hunt()   # il più grande è un luogo largo più di 10 m: da dietro il lupo non vedrebbe il PG e resterebbe fermo lo stesso
		var hp: float = player.health.health
		var bitten := false
		for i in SECONDS * 60:
			await physics_frame
			player.global_position = Vector3(prey.x, player.global_position.y, prey.z)
			if player.health.health < hp:
				bitten = true
				break
		print("  %s  ostacolo raggio %.2f m: %s" % ["ok" if bitten else "FAIL", radius, "aggirato, morso" if bitten else "fermo dietro"])
		fails += 0 if bitten else 1
	print("DETOUR ok" if fails == 0 else "DETOUR FAIL (%d)" % fails)
	quit(0 if fails == 0 else 1)
