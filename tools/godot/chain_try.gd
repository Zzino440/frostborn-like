extends SceneTree
## Prova a mano lo scontro: le armi con la loro catena, Giro, Balzo e un urlo, nel gioco vero alla base e con una partita di prova
## (il salvataggio vero non si tocca):
##   "<Godot>.exe" --path <questo progetto> --script tools/godot/chain_try.gd
## F5 spada, F6 ascia, F7 lancia. F8 = arriva un draugr, F9 = un branco di tre.
## Attacco = spazio, Giro = R, Balzo = F, urlo = Q (tenendo premuto tre parole: come con due re abbattuti).

const SAVE := "user://chain_try/character.json"
const WEAPONS := {
	KEY_F5: preload("res://data/items/weapons/weapon_sword_steel.tres"),
	KEY_F6: preload("res://data/items/weapons/weapon_axe_war.tres"),
	KEY_F7: preload("res://data/items/weapons/weapon_spear_base.tres"),
}


class Keys extends Node:
	var pressed: Callable

	func _input(event: InputEvent) -> void:
		if event is InputEventKey and event.pressed and not event.echo:
			pressed.call(event.keycode)


var _player: CharacterBody3D
var _map: Node3D
var _label := Label.new()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(SAVE.get_base_dir())
	for f in [SAVE, SAVE + ".bak", SAVE + ".day.bak"]:
		DirAccess.remove_absolute(f)
	var save_game: Node = root.get_node("SaveGame")
	save_game.path = SAVE
	save_game.enabled = true
	change_scene_to_file("res://game/main/main.tscn")
	while current_scene == null:
		await process_frame
	_player = current_scene.get_node("Player")
	while _player.process_mode == Node.PROCESS_MODE_DISABLED:
		await process_frame
	Engine.max_fps = 60
	_map = current_scene.map
	root.get_node("Seasons").days = 2        # Giro e Balzo già imparati
	_player.moves.refill()                   # e i loro pulsanti si mostrano
	var progress := root.get_node("Progress")
	progress.kings.assign([&"enemy_king_hunter", &"enemy_king_smith"])
	progress.learn(&"galdr_flame")
	for wolf in get_nodes_in_group(&"targets"):
		wolf.queue_free()
	_map.get_node(^"FirstWolves").free()     # e i due che arrivano con la prima arma
	for at in [Vector3(3.8, 0, -3.4), Vector3(5.4, 0, -2.9), Vector3(4.4, 0, -1.7)]:
		var dummy: Node3D = load("res://game/world/dummy/training_dummy.tscn").instantiate()
		_map.add_child(dummy)
		dummy.global_position = _ground(_player.global_position + at)
		Health.of(dummy).max_health = 2000.0
		Health.of(dummy).health = 2000.0
	for key: int in WEAPONS:
		_player.inventory.add_item(WEAPONS[key])
	_label.text = "F5 spada · F6 ascia · F7 lancia\nF8 un draugr · F9 tre · spazio attacca\nR Giro · F Balzo · Q urlo (tieni premuto)"
	_label.position = Vector2(262, 545)      # fra il joystick e gli slot, dove non copre niente
	_label.add_theme_font_size_override(&"font_size", 17)
	_label.add_theme_constant_override(&"outline_size", 8)
	_label.add_theme_color_override(&"font_outline_color", Color(0, 0, 0, 0.8))
	var layer := CanvasLayer.new()
	layer.layer = 0                          # sotto l'HUD: i pannelli e la schermata della morte la coprono
	layer.add_child(_label)
	root.add_child(layer)
	var keys := Keys.new()
	keys.pressed = _on_key
	root.add_child(keys)
	_on_key(KEY_F5)


func _on_key(key: int) -> void:
	if key == KEY_F8 or key == KEY_F9:
		var from := _player.global_position + Vector3(6, 0, 0).rotated(Vector3.UP, randf() * TAU)
		for i in 1 if key == KEY_F8 else 3:
			var foe: Node3D = load("res://game/world/enemies/draugr.tscn").instantiate()
			_map.add_child(foe)
			foe.global_position = _ground(from + Vector3(1.4, 0, 0).rotated(Vector3.UP, TAU * i / 3.0))
			foe.home = foe.global_position
			foe.hunt()
	if not WEAPONS.has(key):
		return
	while not _player.is_free() and not _player.break_off(null):   # il colpo in corso si lascia: con lo spazio tenuto la serie non finisce mai
		await process_frame
	_player.hold_item(WEAPONS[key])


func _ground(at: Vector3) -> Vector3:
	var query := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 20.0, at + Vector3.DOWN * 20.0, 1, [_player.get_rid()])
	var hit := _player.get_world_3d().direct_space_state.intersect_ray(query)
	return hit.position if hit else at
