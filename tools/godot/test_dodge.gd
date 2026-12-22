extends SceneTree
## Prova headless della schivata (docs/combat.md → «Schivata»): verso dove e di quanto si sposta, i decimi senza danni, la
## ricarica, il colpo d'arma interrotto prima dell'impatto, il muro che la ferma, i comandi che tornano, pulsante e tasto.
## timeout 170 Godot_Game_Engine_4.7.2_console.exe --headless --path . --fixed-fps 60 --script tools/godot/test_dodge.gd
## Deve dare `DODGE ok`.

const SAVE := "user://test_dodge/character.json"

var _fails := 0
var _main: Node
var _player: CharacterBody3D
var _start_at: Vector3


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(SAVE.get_base_dir())
	for f in [SAVE, SAVE + ".bak", SAVE + ".day.bak"]:   # senza il file si ripartirebbe da una copia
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
	await _frames(10)
	_start_at = _player.global_position
	await _way_and_length()
	await _training_dummy()
	await _from_target()
	await _breaks_a_blow()
	await _wall()
	await _against_a_bite()
	await _button()
	print("DODGE ok" if _fails == 0 else "DODGE %d errori" % _fails)
	quit(0 if _fails == 0 else 1)


## Col joystick a destra va a destra, 3–3,6 m; i primi 0,35 s i colpi non arrivano, dopo sì; una seconda subito dopo no.
func _way_and_length() -> void:
	var health: Node = _player.health
	Input.action_press(&"move_right")
	_player.dodge()
	Input.action_release(&"move_right")
	await _frames(6)
	health.damage(20.0, _player.global_position + Vector3.RIGHT)
	_check(health.health == health.max_health, "mentre rotola il colpo non arriva")
	_check(_player.dodge_left() > 1.0, "la ricarica corre (%.2f s)" % _player.dodge_left())
	await _frames(18)
	health.damage(20.0, _player.global_position + Vector3.RIGHT)
	_check(health.health < health.max_health, "dopo 0,4 s il colpo arriva")
	health.reset()
	await _frames(20)
	var gone := _player.global_position - _start_at
	_check(gone.x > 2.9 and gone.x < 3.7 and absf(gone.z) < 0.2, "va dove dice il joystick, %.2f m" % gone.x)
	var there := _player.global_position
	_player.dodge()
	await _frames(12)
	_check(there.distance_to(_player.global_position) < 0.1, "prima che torni non riparte")
	await _frames(30)
	_check(_player.dodge_left() == 0.0 and _player.is_free(), "dopo 1,2 s è pronta e il PG è libero")


## Il manichino della base non ruba il posto a nessuno: a mani nude non si aggancia da solo, con l'arma sì, e appena c'è un
## nemico vero, anche più lontano, si passa a lui.
func _training_dummy() -> void:
	_player.hold_item(null)
	var dummy := await _dummy(Vector3(0.0, 0.0, -2.0))
	await _frames(10)
	_check(_player.enemy_target == null, "a mani nude il manichino non si aggancia")
	_player.hold_item(load("res://data/items/weapons/weapon_spear_base.tres"))
	await _frames(10)
	_check(_player.enemy_target == dummy.get_node("Health"), "con la lancia sì")
	var wolf: Node3D = load("res://game/world/enemies/wolf.tscn").instantiate()
	wolf.process_mode = Node.PROCESS_MODE_DISABLED   # basta che ci sia
	_main.map.add_child(wolf)
	wolf.global_position = _player.global_position + Vector3(0.0, 0.0, 4.5)
	await _frames(10)
	_check(_player.enemy_target == wolf.get_node("Health"), "col lupo più lontano si passa al lupo")
	wolf.free()
	dummy.queue_free()
	_player.hold_item(null)
	await _frames(5)


## Senza joystick: via dal nemico agganciato.
func _from_target() -> void:
	var dummy := await _dummy(Vector3(0.0, 0.0, -2.0))
	_player.set_enemy_target(dummy.get_node("Health"), true)
	var before := _flat(dummy.global_position - _player.global_position).length()
	_player.dodge()
	await _frames(45)
	var after := _flat(dummy.global_position - _player.global_position).length()
	_check(after - before > 2.8, "col joystick fermo si allontana dal bersaglio (%.2f → %.2f m)" % [before, after])
	dummy.queue_free()
	await _frames(40)


## Un colpo a metà si lascia: l'impatto non arriva più e subito dopo si attacca di nuovo.
func _breaks_a_blow() -> void:
	var dummy := await _dummy(Vector3(0.0, 0.0, -1.2))
	var foe: Node = dummy.get_node("Health")
	_player.hold_item(load("res://data/items/weapons/weapon_sword_steel.tres"))
	_player.set_enemy_target(foe, true)
	_player.attacking = true
	await _frames(12)
	_check(_player.model.is_striking(), "il colpo è partito")
	_player.attacking = false
	_player.dodge()
	await _frames(50)
	_check(foe.health == foe.max_health, "schivando prima dell'impatto il colpo non arriva")
	_check(_player.is_free(), "finita la schivata è libero")
	await _frames(30)
	_player.attacking = true
	await _frames(6)
	_player.attacking = false
	for i in 150:
		await physics_frame
		if foe.health < foe.max_health:
			break
	_check(foe.health < foe.max_health, "e può colpire di nuovo")
	await _until_free()
	_player.hold_item(null)
	dummy.queue_free()
	await _frames(5)


func _wall() -> void:
	_to_start()
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(0.4, 4.0, 6.0)
	wall.add_child(shape)
	_main.map.add_child(wall)
	wall.global_position = _player.global_position + Vector3.RIGHT * 1.4
	await _frames(3)
	Input.action_press(&"move_right")
	_player.dodge()
	Input.action_release(&"move_right")
	await _frames(45)
	_check(_player.global_position.x < wall.global_position.x, "un muro la ferma")
	wall.queue_free()
	await _frames(40)


## Il morso vero di un lupo: schivato quando parte, non prende.
func _against_a_bite() -> void:
	_to_start()
	var wolf: Node3D = load("res://game/world/enemies/wolf.tscn").instantiate()
	_main.map.add_child(wolf)
	wolf.global_position = _player.global_position + Vector3(0.0, 0.0, -4.0)
	wolf.home = wolf.global_position
	_player.health.reset()
	for i in 240:
		await physics_frame
		if wolf.state == 2:            # Enemy.State.ATTACK
			break
	_check(wolf.state == 2, "il lupo morde")
	_player.dodge()
	await _frames(36)
	_check(_player.health.health == _player.health.max_health, "schivato in tempo il morso va a vuoto")
	wolf.queue_free()
	await _frames(40)


## Pulsante e tasto dell'HUD: grandi abbastanza e collegati.
func _button() -> void:
	_to_start()
	await _frames(30)
	var holder: Control = _main.get_node("Hud").get_node("%DodgeButton") if _main.get_node("Hud").has_node("%DodgeButton") else null
	_check(holder != null and holder.size.x >= 72.0 and holder.is_visible_in_tree(), "pulsante della schivata grande almeno 72 px")
	var times := [0]
	_player.dodged.connect(func(_wait: float) -> void: times[0] += 1)
	(holder.get_child(0) as Button).pressed.emit()
	_check(times[0] == 1, "toccato: rotola")
	await _frames(90)
	var key := InputEventKey.new()
	key.keycode = KEY_SHIFT
	key.pressed = true
	Input.parse_input_event(key)
	await _frames(3)
	_check(times[0] == 2, "Maiusc: rotola")
	await _frames(60)
	_player.health.damage(10000.0)
	_player.dodge()
	_check(times[0] == 2, "da morto no")


func _dummy(offset: Vector3) -> Node3D:
	_to_start()
	var dummy: Node3D = load("res://game/world/dummy/training_dummy.tscn").instantiate()
	_main.map.add_child(dummy)
	dummy.global_position = _player.global_position + offset
	await _frames(4)
	return dummy


func _to_start() -> void:
	_player.global_position = _start_at
	_player.velocity = Vector3.ZERO


func _until_free() -> void:
	for i in 240:
		if _player.is_free():
			return
		await physics_frame


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _check(ok: bool, what: String) -> void:
	print(("  ok  " if ok else "  NO  ") + what)
	if not ok:
		_fails += 1
