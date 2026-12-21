extends SceneTree
## Prova headless dello scudo d'ingresso (docs/gameplay.md → «Ingresso nelle zone»): entrando nella Pietraia il PG non
## prende danni per 5 s (guscio visibile), poi sì; nessun nemico entro 20 m dall'arrivo né a meno di 8 m dal bordo.
## timeout 120 Godot_Game_Engine_4.7.2_console.exe --headless --path . --fixed-fps 60 --script tools/godot/test_shield.gd
## Esce con 0 se tutto passa (riga finale `SHIELD ok`), 1 altrimenti.

var _fails := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var save_game: Node = root.get_node("SaveGame")
	save_game.path = "user://test_shield/character.json"
	save_game.enabled = false
	change_scene_to_file("res://game/main/main.tscn")
	while current_scene == null:
		await process_frame
	var main := current_scene
	var player: CharacterBody3D = main.get_node("Player")
	while player.process_mode == Node.PROCESS_MODE_DISABLED:
		await process_frame
	var health: Node = player.health
	_check(not health.invulnerable, "nella base niente scudo")

	main.map.queue_free()
	main._load_place(load("res://data/places/place_stone_field.tres"))
	var map: Node = main.map
	var spawn: Vector3 = map.spawn_point.position
	var edge: float = map.get_node("Props").half - 8.0
	for e in map.get_node("Props/Enemies").get_children():
		var d := Vector2(e.position.x - spawn.x, e.position.z - spawn.z).length()
		_check(d >= 20.0, "nemico a %.1f m dall'arrivo" % d)
		_check(maxf(absf(e.position.x), absf(e.position.z)) <= edge + 0.01, "nemico vicino al bordo: %s" % e.position)

	await physics_frame
	_check(health.invulnerable and player._shield.visible, "entrando: scudo acceso")
	var before: float = health.health
	health.damage(30.0, player.global_position)
	_check(health.health == before, "con lo scudo: vita %.0f → %.0f" % [before, health.health])
	for i in 4 * 60:
		await physics_frame
	_check(health.invulnerable, "a 4 s ancora scudo")
	for i in 70:
		await physics_frame
	_check(not health.invulnerable and not player._shield.visible, "dopo 5 s scudo spento")
	health.damage(30.0, player.global_position)
	_check(health.health < before, "senza scudo il colpo passa")

	print("SHIELD ok" if _fails == 0 else "SHIELD %d errori" % _fails)
	quit(0 if _fails == 0 else 1)


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
		printerr("FALLITO: " + what)
