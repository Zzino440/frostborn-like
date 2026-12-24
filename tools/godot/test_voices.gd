extends SceneTree
## Prova headless delle voci dei nemici (docs/gameplay.md → «Le voci dei nemici»): un branco che ti vede ringhia una volta; un fendente
## che ne prende tre è un lamento e un colpo; lo stesso non si lamenta a ogni colpo, tranne che al colpo d'oro; chi attacca non lascia il
## ringhio a metà per un lamento, ma dopo l'impatto sì; chi muore o viene fermato smette; il secondo che attacca insieme è più piano.
## timeout 120 Godot_Game_Engine_4.7.2_console.exe --headless --path . --fixed-fps 60 --script tools/godot/test_voices.gd
## Esce con 0 se tutto passa (riga finale `VOICES ok`), 1 altrimenti.

const SAVE := "user://test_voices/character.json"
const DRAUGR := "res://game/world/enemies/draugr.tscn"
const BLOW := "res://game/systems/combat/sounds/heavy_hit.tres"

var _fails := 0
var _player: CharacterBody3D
var _enemies: Node3D
var _spot: Vector3
var _heard: Array[AudioStreamPlayer3D] = []
var _streams: Array[AudioStream] = []      ## tutto quello che si è sentito, anche finito


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(SAVE.get_base_dir())
	for f in [SAVE, SAVE + ".bak"]:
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
	_enemies = current_scene.map.get_node("Enemies")
	current_scene.map.get_node("FirstWolves").bring_back()
	_spot = _enemies.get_node("Wolf1").global_position
	_player.health.max_health = 1.0e6
	_player.health.reset()
	_enemies.child_entered_tree.connect(func(n: Node) -> void:
		if n is AudioStreamPlayer3D:
			_heard.append(n)
			_streams.append(n.stream))

	await _pack_sees_you()
	await _one_swing()
	await _same_one()
	await _growl_and_groan()
	await _stopped_and_dead()
	await _two_attack()
	print("VOICES ok" if _fails == 0 else "VOICES %d errori" % _fails)
	quit(0 if _fails == 0 else 1)


## Tre draugr attorno a `_spot`, col PG a `far` metri; `truce` = non lo cercano.
func _three(far: float, truce := true) -> Array:
	for n in _enemies.get_children():
		n.free()
	_place(_spot + Vector3(far, 0.0, 0.0))
	var out := []
	for i in 3:
		var foe: Node3D = load(DRAUGR).instantiate()
		foe.truce = truce
		foe.wander_radius = 0.0
		_enemies.add_child(foe)
		foe.global_position = _spot + Vector3(0.0, 0.0, 1.4 * (i - 1))
		foe.home = foe.global_position
		foe._call_in = 1000.0
		out.append(foe)
	load("res://game/world/enemies/enemy_voice.gd")._next.clear()
	load("res://game/world/enemies/enemy_voice.gd")._choir.clear()
	await _frames(3)
	_heard.clear()
	_streams.clear()
	return out


func _pack_sees_you() -> void:
	var pack: Array = await _three(30.0, false)
	_place(_spot + Vector3(6.0, 0.0, 0.0))
	await _frames(20)
	_check(pack.all(func(foe: Node3D) -> bool: return foe.is_fighting()), "tutti e tre ti hanno visto")
	_check(_count(pack[0].data.alert_sound) == 1, "ringhia uno solo (%d)" % _count(pack[0].data.alert_sound))


func _one_swing() -> void:
	var pack: Array = await _three(5.0)
	for foe: Node3D in pack:
		foe.health.damage(1.0, _player.global_position, _player)
	_check(_count(pack[0].data.hit_sound) == 1, "un fendente su tre: un lamento (%d)" % _count(pack[0].data.hit_sound))
	_check(_count(load(BLOW)) == 1, "e un colpo per gli altri due (%d)" % _count(load(BLOW)))


func _same_one() -> void:
	var foe: Node3D = (await _three(5.0))[0]
	var numbers: Object = load("res://game/systems/combat/damage_number.gd")
	foe.health.damage(1.0, _player.global_position, _player)
	await _frames(60)
	foe.health.damage(1.0, _player.global_position, _player)
	_check(_count(foe.data.hit_sound) == 1 and _count(load(BLOW)) == 1, "dopo 1 s lo stesso non si lamenta di nuovo, il colpo si sente")
	numbers.strong = true
	foe.health.damage(1.0, _player.global_position, _player)
	numbers.strong = false
	_check(_count(foe.data.hit_sound) == 2 and _count(load(BLOW)) == 1, "il colpo d'oro lo fa lamentare sempre")
	await _frames(100)
	foe.health.damage(1.0, _player.global_position, _player)
	_check(_count(foe.data.hit_sound) == 3, "e dopo 1,6 s si lamenta ancora")


## Due pugni, a 0,6 e 2,07 s: il lamento aspetta il secondo.
func _growl_and_groan() -> void:
	var foe: Node3D = (await _three(1.2))[1]
	foe._player = _player
	foe._bite()
	await _frames(30)
	foe.health.damage(1.0, _player.global_position, _player)
	_check(_count(foe.data.attack_sound) == 1 and _count(foe.data.hit_sound) == 0 and _count(load(BLOW)) == 1, "colpito fra i due pugni: il ringhio va avanti")
	await _frames(100)
	foe.health.damage(1.0, _player.global_position, _player)
	_check(_count(foe.data.hit_sound) == 1, "dopo l'ultimo impatto si lamenta")


func _stopped_and_dead() -> void:
	var pack: Array = await _three(5.0)
	var foe: Node3D = pack[0]
	foe.growl(foe.data.attack_sound, 1.86)
	var growl: AudioStreamPlayer3D = _heard.back()
	foe.hold(0.3)
	await _frames(10)
	_check(not is_instance_valid(growl), "fermato: il ringhio del colpo annullato si spegne")
	foe = pack[1]
	foe.growl(foe.data.attack_sound, 1.86)
	growl = _heard.back()
	foe.health.damage(1.0e6, _player.global_position, _player)
	await _frames(10)
	_check(not is_instance_valid(growl) and _count(foe.data.death_sound) == 1, "ucciso: si spegne il ringhio e si sente la morte")


func _two_attack() -> void:
	var pack: Array = await _three(5.0)
	for i in 2:
		pack[i].growl(pack[i].data.attack_sound, 1.86)
	_check(_heard.size() == 2 and _heard[0].volume_db - _heard[1].volume_db > 5.0, "il secondo che attacca insieme è più piano (%.0f dB)" % (_heard[1].volume_db - _heard[0].volume_db))
	pack[2].health.damage(1.0, _player.global_position, _player)
	_check(_count(pack[2].data.hit_sound) == 0, "con due voci il terzo tace")


func _count(stream: AudioStream) -> int:
	return _streams.count(stream)


func _place(at: Vector3) -> void:
	at.y = current_scene.map.terrain.data.get_height(at) + 0.05
	_player.global_position = at
	_player.velocity = Vector3.ZERO
	_player.reset_physics_interpolation()


func _frames(count: int) -> void:
	for i in count:
		await physics_frame


func _check(ok: bool, what: String) -> void:
	print(("  ok  " if ok else "  NO  ") + what)
	if not ok:
		_fails += 1
