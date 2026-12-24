extends SceneTree
## Filma la catena di un'arma dalla camera di gioco, sul manichino: per scegliere le mosse guardandole come si vedono giocando.
## Il PG attacca col suo codice vero (Player.attack), quindi tempi, passi, scia e fermo immagine sono quelli del gioco.
##   tools/godot/godot_bg.sh --path . --resolution 1920x1080 --fixed-fps 50 --script tools/godot/chain_preview.gd -- \
##       --out=C:/cartella --weapon=weapon_sword_steel [--action=res://…/chain_sword_1.tres] [--yaw=110] [--blows=6] [--foes=1]
##       [--width=760] [--height=660] [--stop=0.95]
## `--action` = un ActionData da provare al posto di quello dell'arma; `--stop` = a che distanza dal bersaglio si ferma il passo.
## `--yaw` = verso del colpo rispetto alla camera (0 = in su, 90 = a destra, 180 = verso chi guarda).
## Un JPG per fotogramma, ritagliato attorno ai due; poi si montano con ffmpeg.

const SAVE := "user://chain_preview/character.json"
const PLACE := Vector3(0, 0, -14)        ## punto aperto della base

var _args := {out = "user://chain_preview", weapon = "weapon_sword_steel", yaw = "110", blows = "6", foes = "1", width = "760", height = "660"}
var _shots := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		_args[arg.get_slice("=", 0).trim_prefix("--")] = arg.get_slice("=", 1)
	seed(4)
	DirAccess.make_dir_recursive_absolute(SAVE.get_base_dir())
	DirAccess.make_dir_recursive_absolute(_args.out)
	for f in [SAVE, SAVE + ".bak", SAVE + ".day.bak"]:
		DirAccess.remove_absolute(f)
	var save_game: Node = root.get_node("SaveGame")
	save_game.path = SAVE
	save_game.enabled = true
	var weapon: ItemData = load("res://data/items/weapons/%s.tres" % _args.weapon)
	if _args.has("action"):
		weapon.action = load(_args.action)
	if _args.has("stop"):
		weapon.attack.stop_distance = float(_args.stop)
	change_scene_to_file("res://game/main/main.tscn")
	while current_scene == null:
		await process_frame
	var main := current_scene
	var player: CharacterBody3D = main.get_node("Player")
	while player.process_mode == Node.PROCESS_MODE_DISABLED:
		await process_frame
	get_first_node_in_group(&"base_plot").decor.clear()      # i manichini sono arredi della base
	for body in get_nodes_in_group(&"targets"):
		body.free()
	for node in main.map.find_children("*", "StaticBody3D", true, false):
		if &"drop_per_hit" in node:
			node.free()
	main.get_node("Hud").hide()
	player.shield(0.0)
	player.global_position = _ground(player, PLACE)
	player.inventory.add_item(weapon)
	player.hold_item(weapon)
	var cam := root.get_viewport().get_camera_3d()
	var ahead := Vector3.FORWARD.rotated(Vector3.UP, cam.global_rotation.y - deg_to_rad(float(_args.yaw)))
	for i in int(_args.foes):
		var dummy: Node3D = load("res://game/world/dummy/training_dummy.tscn").instantiate()
		main.map.add_child(dummy)
		var side := 0.0 if i == 0 else (55.0 if i % 2 else -55.0)
		dummy.global_position = _ground(player, PLACE + ahead.rotated(Vector3.UP, deg_to_rad(side)) * 1.75)
		var health := Health.of(dummy)
		health.max_health = 1.0e6
		health.health = 1.0e6
		if i == 0:
			player.set_enemy_target(health, true)
	player.visual.rotation.y = atan2(-ahead.x, -ahead.z)
	for i in 90:                             # la camera arriva, il corpo si ferma
		await process_frame
	var size := Vector2i(int(_args.width), int(_args.height))
	var middle := cam.unproject_position(player.global_position + ahead * 0.7 + Vector3.UP * 1.0)
	middle *= float(root.size.x) / root.get_visible_rect().size.x
	var crop := Rect2i(Vector2i(middle) - size / 2, size)
	var landed := [0]
	player.blow_done.connect(func(_hits: int) -> void: landed[0] += 1)
	for i in 6:
		await _shoot(crop)
	player.attacking = true
	while landed[0] < int(_args.blows):
		await _shoot(crop)
	player.attacking = false
	for i in 40:
		await _shoot(crop)
	print("CHAIN %d fotogrammi, colpi %d" % [_shots, landed[0]])
	quit()


func _shoot(crop: Rect2i) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().get_region(crop).save_jpg("%s/f_%04d.jpg" % [_args.out, _shots], 0.94)
	_shots += 1
	await process_frame


func _ground(player: CharacterBody3D, at: Vector3) -> Vector3:
	var query := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 20.0, at + Vector3.DOWN * 20.0, 1, [player.get_rid()])
	var hit := player.get_world_3d().direct_space_state.intersect_ray(query)
	return hit.position if hit else at
