extends SceneTree
## L'arco del PG (docs/combat.md → «L'arco»): si impugna nella sinistra con la faretra addosso, la freccia prende da lontano, un
## tronco in mezzo la ferma e il PG cerca la visuale, una schivata annulla il tiro, un colpo a segno consuma l'arco, con un
## attrezzo in mano la faretra resta e con la lancia sparisce.
## timeout 120 Godot_Game_Engine_4.7.2_console.exe --headless --path . --fixed-fps 60 --script tools/godot/test_bow.gd
## Deve dare `BOW ok`.

const SAVE := "user://test_bow/character.json"
const BOWS := ["weapon_bow_base", "weapon_bow_horn"]
const PLACE := Vector3(-6, 0, -14)

var _fails := 0
var _main: Node
var _player: CharacterBody3D
var _hits := 0
var _hurt := 0.0
var _from := 0.0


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
	_main = current_scene
	_player = _main.get_node("Player")
	while _player.process_mode == Node.PROCESS_MODE_DISABLED:
		await process_frame
	get_first_node_in_group(&"base_plot").decor.clear()      # i manichini sono arredi della base
	for body in get_nodes_in_group(&"targets"):
		body.free()
	for node in _main.map.find_children("*", "StaticBody3D", true, false):
		if &"drop_per_hit" in node:
			node.free()
	for id: String in BOWS:
		await _shots(id)
	await _tree_between()
	await _dodged()
	await _tools()
	print("BOW ok" if _fails == 0 else "BOW: %d NO" % _fails)
	quit(_fails)


## Tenendo premuto a varie distanze: prende da lì, col danno dell'arma e il ritmo del gesto.
func _shots(id: String) -> void:
	print(id)
	var wolf := await _wolf(id, 8.0)
	var weapon: Resource = _player.held
	var model: Node = _player.model
	_check(model.held_model() is Bow and model.back.get_child_count() == 1, "arco nella sinistra e faretra addosso")
	wolf.free()
	for away: float in [2.0, 5.0, 7.0, 8.5]:
		wolf = await _wolf(id, away)
		_hits = 0
		_player.attacking = true
		var most := 0.0
		var first := 0
		for i in 300:
			await physics_frame
			most = maxf(most, model.held_model()._pull)
			if _hits > 0 and first == 0:
				first = i
		_player.attacking = false
		_check(_hits >= 2 and absf(_from - minf(away, _from)) < 0.1 and _from > minf(away, weapon.attack.reach) - 1.2, "lupo a %.0f m: %d frecce a segno in 5 s, la prima dopo %.2f s, da %.1f m, corda tesa %.2f" % [away, _hits, first / 60.0, _from, most])
		_check(most > 0.85, "  la corda segue le dita fino in fondo")
		await _until_free()
		await _frames(30)
		_check(model.held_model()._pull == 0.0 and not model.held_model()._arrow.visible, "  poi torna a posto, senza freccia")
		wolf.free()
	wolf = await _wolf(id, 7.0)
	wolf.set_physics_process(false)
	_hits = 0
	var uses: float = _player.held_wear
	_player.attacking = true
	for i in 400:                          # il lupo passa di lato: la freccia lo segue
		await physics_frame
		wolf.velocity = Vector3(0, 0, 2.5 if i % 160 < 80 else -2.5)
		wolf.global_position = _ground(wolf.global_position + wolf.velocity / 60.0)
	_player.attacking = false
	_check(_hits >= 3, "lupo che passa di lato: %d frecce a segno in 6,7 s" % _hits)
	_check(_player.held_wear > uses, "i colpi consumano l'arco")
	_check(_hurt >= weapon.attack.damage * 0.99, "danno %.0f (arma %.0f)" % [_hurt, weapon.attack.damage])
	await _until_free()
	wolf.free()


## Un tronco sulla linea: niente frecce nel legno, il PG si sposta finché non vede il lupo.
func _tree_between() -> void:
	var wolf := await _wolf(BOWS[0], 6.0)
	var trunk := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = CylinderShape3D.new()
	shape.shape.radius = 0.35
	shape.shape.height = 4.0
	trunk.add_child(shape)
	_main.map.add_child(trunk)
	trunk.global_position = _player.global_position + Vector3(3.0, 1.0, 0)
	await _frames(3)
	_check(not Bow.clear(_player, wolf), "col tronco in mezzo la linea non è libera")
	_hits = 0
	_player.attacking = true
	await _frames(420)
	_player.attacking = false
	_check(_hits >= 1, "ci arriva lo stesso: %d a segno, da %.1f m" % [_hits, _from])
	await _until_free()
	trunk.free()
	wolf.free()


func _dodged() -> void:
	var wolf := await _wolf(BOWS[0], 6.0)
	_hits = 0
	_player.attacking = true
	await _frames(20)
	_player.attacking = false
	_player.dodge()
	await _frames(100)
	_check(_hits == 0, "schivando a corda tesa la freccia non parte")
	wolf.free()


func _tools() -> void:
	var wolf := await _wolf(BOWS[0], 6.0)
	wolf.free()
	var model: Node = _player.model
	model.equip(load("res://data/items/tools/tool_axe_base.tres"))
	_check(model.back.get_child_count() == 1 and not model.held_model() is Bow, "con l'accetta in mano la faretra resta")
	_player.restore({}, load("res://data/items/weapons/weapon_spear_base.tres"))
	await _frames(2)
	_check(model.back.get_child_count() == 0, "con la lancia sparisce")


# --- aiuti ----------------------------------------------------------------

func _wolf(id: String, away: float) -> Node3D:
	_player.release_buttons()
	await _until_free()
	_player.set_enemy_target(null)
	_player.global_position = _ground(PLACE) + Vector3.UP * 0.05
	_player.velocity = Vector3.ZERO
	_player.visual.rotation.y = 0.0
	_player.restore({}, load("res://data/items/weapons/%s.tres" % id))
	_main.get_node(^"Camera").snap()
	await _frames(45)
	var wolf: Node3D = load("res://game/world/enemies/wolf.tscn").instantiate()
	_main.map.add_child(wolf)
	wolf.set_physics_process(false)
	wolf.global_position = _ground(PLACE + _way(away) * away)
	wolf.home = wolf.global_position
	wolf.health.max_health = 1.0e6
	wolf.health.health = 1.0e6
	wolf.health.damaged.connect(func(amount: float, _f: Vector3) -> void:
		_hits += 1
		_hurt = amount
		_from = _player.global_position.distance_to(wolf.global_position))
	await _frames(3)
	return wolf


## I lontani stanno in su: di lato, a 8,5 m, un 16:9 non li inquadra.
static func _way(away: float) -> Vector3:
	return Vector3.RIGHT if away < 7.0 else Vector3.FORWARD


func _stick(dir: Vector3) -> void:
	for one: Array in [[&"move_right", dir.x], [&"move_left", -dir.x], [&"move_down", dir.z], [&"move_up", -dir.z]]:
		if one[1] > 0.05:
			Input.action_press(one[0], one[1])
		else:
			Input.action_release(one[0])


func _until_free() -> void:
	for i in 240:
		if _player.is_free():
			return
		await physics_frame


func _ground(at: Vector3) -> Vector3:
	return Vector3(at.x, _main.map.terrain.data.get_height(at), at.z)


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _check(ok: bool, what: String) -> void:
	print(("  ok  " if ok else "  NO  ") + what)
	if not ok:
		_fails += 1
