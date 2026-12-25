extends SceneTree
## Prova headless delle braci del martello di Ketill (docs/combat.md → «Schianti»): solo dal terzo colpo, quanto bruciano, chi
## prendono, quando si spengono, e che chi ci cade conta per l'arma.
## timeout 90 Godot_Game_Engine_4.7.2_console.exe --headless --path . --fixed-fps 60 --script tools/godot/test_embers.gd
## Deve dare `EMBERS ok`.

const SAVE := "user://test_embers/character.json"

var _fails := 0
var _main: Node
var _player: CharacterBody3D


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
	get_first_node_in_group(&"base_plot").decor.clear()
	for body in get_nodes_in_group(&"targets"):
		body.free()
	var hammer: ItemData = load("res://data/items/weapons/weapon_hammer_smith.tres")
	_player.held = hammer
	var near := await _foe(1.2)
	var far := await _foe(6.0)
	var links: Array = hammer.action.links()
	for i in 2:
		_blow(hammer, links[i])
	await _frames(70)
	_check(_patches() == 0, "i primi due colpi non lasciano braci")
	var before: float = near.health.health
	_blow(hammer, links[2])
	var after: float = near.health.health
	_check(after < before and _patches() == 1, "il terzo sì")
	await _frames(200)
	var each: float = maxf(1.0, (hammer.attack.embers * _player.runes.weapon_factor() - near.health.defense) * (1.0 - near.health.damage_reduction))
	_check(is_equal_approx(after - near.health.health, each * EmberPatch.TICKS), "tre bruciature da %.1f (tolti %.1f)" % [each, after - near.health.health])
	_check(far.health.health == far.health.max_health, "chi è lontano no")
	_check(_player.health.health == _player.health.max_health, "e nemmeno il PG")
	_check(_patches() == 0, "poi si spengono")
	# Chi muore sulle braci l'ha abbattuto il martello, e vale per l'impresa dell'ascia.
	var saga: Node = root.get_node("Saga")
	var felled: int = saga.tally(&"felled", &"hammer")
	_blow(hammer, links[2])
	near.health.health = 1.0
	await _frames(70)
	_check(not near.health.is_alive() and saga.tally(&"felled", &"hammer") == felled + 1, "chi ci cade conta per il martello")
	print("EMBERS ok" if _fails == 0 else "EMBERS %d errori" % _fails)
	quit(0 if _fails == 0 else 1)


func _foe(ahead: float) -> Node3D:
	var foe: Node3D = load("res://game/world/enemies/draugr.tscn").instantiate()
	_main.map.add_child(foe)
	foe.global_position = _player.global_position - _player.visual.global_basis.z * ahead
	foe.set_physics_process(false)
	await _frames(2)
	foe.health.set_max(5000.0, true)
	return foe


func _blow(weapon: ItemData, step: ActionData) -> void:
	_player._blow = step
	_player._melee_hit(weapon)


func _patches() -> int:
	return _player.get_parent().get_children().filter(func(n: Node) -> bool: return n is EmberPatch).size()


func _frames(count: int) -> void:
	for i in count:
		await physics_frame


func _check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "NO   ") + what)
	_fails += 0 if ok else 1
