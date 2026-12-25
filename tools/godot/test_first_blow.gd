extends SceneTree
## Il primo colpo da lontano (docs/combat.md → «Colpire senza sprechi»): un tocco solo su Attacco col lupo a 3, 5, 6,5 e 8,5 m, a
## joystick fermo, spinto verso di lui o di lato, lupo fermo, che passa di lato o che dà la caccia. Il primo colpo deve andare a
## segno, mai uno all'aria. Poi: joystick girato via, l'avvicinamento smette subito; chi non si vede non si cerca.
## timeout 170 Godot_Game_Engine_4.7.2_console.exe --headless --path . --fixed-fps 60 --script tools/godot/test_first_blow.gd
## Deve dare `FIRST BLOW ok`. Con `-- --measure` stampa solo i numeri.

const SAVE := "user://test_first_blow/character.json"
const WEAPONS := ["weapon_spear_base", "weapon_sword_steel", "weapon_seax_iron", "weapon_axe_war"]
const PLACE := Vector3(-6, 0, -14)

var _fails := 0
var _main: Node
var _player: CharacterBody3D
var _swings := 0
var _hits := 0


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
	node_added.connect(func(node: Node) -> void:
		if node is AudioStreamPlayer3D and _player.held and _player.held.action.links().any(func(step: Resource) -> bool: return step.swing_sound == node.stream):
			_swings += 1)
	var measure := "--measure" in OS.get_cmdline_user_args()
	for stick: String in ["fermo", "verso", "di lato"]:
		var good := 0
		var air := 0
		var total := 0
		for id: String in WEAPONS:
			for away: float in [3.0, 5.0, 6.5, 8.5]:
				for foe: String in ["fermo", "passa", "caccia"]:
					var first := await _tap(id, away, stick, foe)
					total += 1
					good += int(first)
					air += _swings - _hits
					if not first and not measure:
						print("       mancato: %s, lupo %s a %.1f m, joystick %s (colpi %d, a segno %d)" % [id, foe, away, stick, _swings, _hits])
		print("joystick %-8s primo colpo a segno %2d su %d, all'aria %d" % [stick, good, total, air])
		if not measure:
			_check(good == total and air == 0, "joystick %s: il primo colpo va sempre a segno, mai uno all'aria" % stick)
	if not measure:
		await _walk_away()
		await _unseen()
	print("FIRST BLOW ok" if _fails == 0 else "FIRST BLOW %d errori" % _fails)
	quit(0 if _fails == 0 else 1)


## Un tocco solo; vero = il primo colpo partito ha preso il lupo.
func _tap(id: String, away: float, stick: String, foe: String) -> bool:
	var wolf := await _wolf(id, away)
	if foe == "caccia":
		wolf.set_physics_process(true)
		wolf.hunt()
	var to := _way(away)
	_stick({"fermo": Vector3.ZERO, "verso": to, "di lato": (to * 0.2 + to.cross(Vector3.UP)).normalized()}[stick])
	await _frames(4)                       # sta già correndo quando tocca
	_swings = 0
	_hits = 0
	_player.attacking = true
	for i in 260:
		await physics_frame
		_player.health.invulnerable = true
		if i == 4:
			_player.attacking = false
		if foe == "passa":
			wolf.global_position = _ground(wolf.global_position + to.cross(Vector3.UP) * 1.5 / 60.0 * (1.0 if i < 60 else -1.0))
		if _hits > 0 or _swings > 1:
			break
	_stick(Vector3.ZERO)
	var first := _hits == 1 and _swings == 1
	await _until_free()
	wolf.free()
	return first


## Tocca correndo verso il lupo, poi gira il joystick: comanda lui, subito, e il colpo non arriva più.
func _walk_away() -> void:
	for how: String in ["girato", "lasciato e rispinto via"]:
		var wolf := await _wolf(WEAPONS[1], 6.0)
		_stick(Vector3.RIGHT)
		await _frames(4)
		_swings = 0
		_player.attacking = true
		await _frames(4)
		_player.attacking = false
		await _frames(10)
		if how != "girato":
			_stick(Vector3.ZERO)
			await _frames(6)
		var x := _player.global_position.x
		_stick(Vector3.LEFT)
		await _frames(20)
		_check(_player.global_position.x < x - 0.4, "joystick %s: smette di avvicinarsi subito (%.2f m indietro in 0,33 s)" % [how, x - _player.global_position.x])
		await _frames(60)
		_stick(Vector3.ZERO)
		x = _player.global_position.x
		await _frames(40)
		_check(_swings == 0 and absf(_player.global_position.x - x) < 0.3, "  e il tocco è dimenticato")
		wolf.free()


## Oltre i 7 m si cerca solo chi si vede: non dietro un muro, non fuori dallo schermo, non chi dorme. Un colpo solo dove guarda.
func _unseen() -> void:
	for how: String in ["dietro un muro", "lontano 14 m", "addormentato"]:
		var wolf := await _wolf(WEAPONS[1], 14.0 if how == "lontano 14 m" else 8.5)
		wolf.asleep = how == "addormentato"
		var wall: StaticBody3D
		if how == "dietro un muro":
			wall = StaticBody3D.new()
			var shape := CollisionShape3D.new()
			shape.shape = BoxShape3D.new()
			shape.shape.size = Vector3(6.0, 4.0, 0.3)
			wall.add_child(shape)
			_main.map.add_child(wall)
			wall.global_position = _player.global_position + Vector3(0, 0, -5)
			await _frames(3)
		var at := _player.global_position
		_swings = 0
		_player.attacking = true
		await _frames(4)
		_player.attacking = false
		await _frames(70)
		_check(_swings == 1 and _player.global_position.distance_to(at) < 0.5, "%s: non ci va, un colpo dove guarda" % how)
		if wall:
			wall.free()
		wolf.free()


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
	wolf.health.damaged.connect(func(_a: float, _f: Vector3) -> void: _hits += 1)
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
