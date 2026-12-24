extends SceneTree
## Prova headless dei bauli delle terre nel gioco intero (docs/world.md → «Bauli»): si entra in una terra, si lavora attorno a un
## baule con dentro qualcosa di raro (anello che si riempie; joystick o un colpo preso lo fanno lasciare) e la luce si vede prima
## che il pannello fermi il 3D; aperto conta una volta sola e la volta dopo si apre subito, un'arma consumata resta consumata nello
## zaino, il coperchio torna giù. Un sacco vuole meno lavoro, col suo nome e senza Fama.
## timeout 170 Godot_Game_Engine_4.7.2_console.exe --headless --path . --script tools/godot/test_land_chest.gd
## Con `-- --shots=<cartella>` (e uno schermo) salva anche le foto. Esce con 0 se tutto passa (`LAND CHEST ok`).

const SAVE := "user://test_land_chest/character.json"

var _fails := 0
var _shots := ""
var _main: Node
var _player: Node
var _hud: Node


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			_shots = arg.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(SAVE.get_base_dir())
	for file: String in [SAVE, SAVE + ".bak", SAVE + ".day.bak"]:
		DirAccess.remove_absolute(file)
	var save: Node = root.get_node(^"SaveGame")
	save.path = SAVE
	save.enabled = true
	root.get_node(^"Saga").plays_scenes = false
	change_scene_to_file("res://game/main/main.tscn")
	while current_scene == null:
		await process_frame
	_main = current_scene
	_player = _main.get_node(^"Player")
	_hud = _main.get_node(^"Hud")
	while _player.process_mode == Node.PROCESS_MODE_DISABLED or _main.get_node(^"LoadingScreen").visible:
		await process_frame
	var progress: Node = root.get_node(^"Progress")
	progress.level = 9
	var place: PlaceData = load("res://data/places/place_pine_forest.tres")
	root.get_node(^"Saga").tallies["place:%s" % place.id] = 5
	_main._show_world_map(false)
	await _frames(3)
	_main._on_place_entered(place)
	while _main.get_node(^"LoadingScreen").visible:
		await process_frame
	for enemy: Node in _main.map.get_node(^"Props/Enemies").get_children():
		enemy.queue_free()
	await _frames(3)

	var counts := {chest = 0}
	var chests: Array = _main.map.find_children("*", "StaticBody3D", true, false).filter(func(n: Node) -> bool: return n.has_method(&"dress") and n.announced and n.kind >= 0)
	_check(not chests.is_empty(), "un baule c'è")
	var sword: ItemData = load("res://data/items/weapons/weapon_sword_steel.tres")
	var silver: ItemData = load("res://data/items/resources/res_silver_barrow.tres")
	var chest: Node3D = load("res://game/world/ruins/ruin_chest.tscn").instantiate()   # uno uguale al posto suo, col contenuto della prova
	chests[0].add_sibling(chest)
	chest.transform = chests[0].transform
	chests[0].free()
	chest.dress(2)
	chest.fill({sword: 1, silver: 2}, {sword: 0.6})
	var loot: LootContainer = chest.get_node(^"Loot")
	var fame: Callable = func(_body: Node3D) -> void: counts.chest += 1
	load("res://game/systems/events/game_events.gd").chest_opened.connect(fame)

	await _stand_at(chest, 1.15)
	var ring: Control = _hud.get_node(^"Root/Play/WorkRing")
	await _press()
	await _physics(30)
	_check(ring.visible and not loot.opened and not _player.is_free(), "ci si lavora attorno, con l'anello")
	await _shot("work")
	Input.action_press("move_down")
	await _physics(10)
	Input.action_release("move_down")
	await _physics(40)
	_check(not ring.visible and not loot.opened and _player.is_free(), "il joystick lo fa lasciare")
	await _stand_at(chest, 1.15)
	await _press()
	await _physics(30)
	_player.shield(0.0)
	_player.health.damage(3.0, chest.global_position)
	await _physics(40)
	_check(not ring.visible and not loot.opened and _player.is_free(), "un colpo preso anche")
	await _press()
	_check(await _until(func() -> bool: return loot.opened, 600), "finito il lavoro si apre")
	_check(not _hud._loot.visible and not root.disable_3d and chest._lid_up, "roba rara: prima la si vede aprirsi")
	await _frames(_seen(20))
	await _shot("open")
	_check(not root.disable_3d, "la luce si vede: il 3D non è ancora fermo")
	_check(await _until(func() -> bool: return _hud._loot.visible, 120), "poi il pannello")
	await _frames(3)
	await _shot("panel")
	_check(_hud._loot.get_node("%LootTitle").text == "Baule", "si chiama Baule")
	_check(counts.chest == 1, "conta una volta")
	_hud.close_panels()
	await _until(func() -> bool: return _player.is_free(), 200)
	_check(loot.work_left() == 0.0 and not ring.visible, "la volta dopo si apre subito")
	await _press()
	_check(await _until(func() -> bool: return _hud._loot.visible, 120), "e il pannello torna")
	_hud._loot._take_all()
	await _frames(2)
	var got: Array = _player.inventory.slots.filter(func(s: Object) -> bool: return s.item == sword and s.wear > 0.0)
	_check(got.size() == 1 and absf(got[0].wear - sword.durability * 0.6) < 0.01, "l'arma trovata è già consumata")
	_check(not _hud._loot.visible and not chest._lid_up and not chest.is_in_group(&"containers"), "vuoto: pannello e coperchio giù")
	await _until(func() -> bool: return _player.is_free(), 120)

	var sack: Node3D = load("res://game/world/zones/chests/sack_lost.tscn").instantiate()
	_main.map.add_child(sack)
	sack.global_position = _main.map.get_node(^"SpawnPoint").global_position   # lì è sempre sgombro
	sack.fill({load("res://data/items/resources/res_fiber_base.tres"): 2})
	await _stand_at(sack, 0.8)
	await _press()
	_check(await _until(func() -> bool: return sack.get_node(^"Loot").opened, 300), "il sacco si apre")
	await _frames(3)
	_check(_hud._loot.visible and _hud._loot.get_node("%LootTitle").text == "Sacco", "e si chiama Sacco")
	await _shot("sack")
	_check(counts.chest == 1, "un sacco non è un baule")
	_hud.close_panels()
	await _frames(3)
	load("res://game/systems/events/game_events.gd").chest_opened.disconnect(fame)
	_check_woods()
	print("LAND CHEST ok" if _fails == 0 else "LAND CHEST %d errori" % _fails)
	quit(0 if _fails == 0 else 1)


## I tre tipi di baule hanno il loro legno anche dopo che SnowSkin ha cambiato i materiali della mesh (dalla seconda terra in poi).
func _check_woods() -> void:
	var woods := []
	for kind in 3:
		var chest: Node3D = load("res://game/world/ruins/ruin_chest.tscn").instantiate()
		root.add_child(chest)
		SnowSkin.apply(chest)
		chest.dress(kind)
		var part := chest.get_node(^"Model").find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
		var wood := part.get_active_material(0) as ShaderMaterial
		_check(wood != null and not woods.has(wood.get_shader_parameter(&"albedo")), "baule di tipo %d con un legno suo sotto la neve" % kind)
		if wood:
			woods.append(wood.get_shader_parameter(&"albedo"))
		chest.queue_free()


## Con le foto i fotogrammi sono pochi al secondo.
func _seen(frames: int) -> int:
	return 2 if _shots else frames


func _stand_at(body: Node3D, away: float) -> void:
	_player.global_position = body.global_position + body.global_basis.z.normalized() * away + Vector3.UP * 0.15
	_player.velocity = Vector3.ZERO
	for node: Node3D in _main.map.find_children("*", "ResourceNode", true, false):   # un ramo capitato lì accanto si prenderebbe il pulsante
		if node.global_position.distance_to(body.global_position) < 3.0:
			node.queue_free()
	_main.get_node(^"Camera").snap()
	await _frames(6)


func _press() -> void:
	_player.gathering = true
	await _frames(2)
	_player.gathering = false


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _physics(count: int) -> void:
	for i in count:
		await physics_frame


func _until(done: Callable, frames: int) -> bool:
	for i in frames:
		if done.call():
			return true
		await process_frame
	return done.call()


func _shot(shot_name: String) -> void:
	if _shots:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s.png" % [_shots, shot_name])


func _check(ok: bool, what: String) -> void:
	print("  %s %s" % ["ok " if ok else "NO ", what])
	if not ok:
		_fails += 1
