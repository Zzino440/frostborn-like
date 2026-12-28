extends SceneTree
## Prova headless della catena di tre colpi (docs/combat.md → «Catena di tre colpi»): una spada che fa fendente, schiacciata e
## affondo, messi in fila qui coi gesti del gioco, così non dipende dalle catene scelte per le armi vere. Ordine, danno, clip e
## ventaglio di ogni colpo; dove riprende dopo una pausa, una camminata, una schivata, un nemico nuovo; il tocco in ritardo.
## Per prima cosa, che le armi vere abbiano la loro.
## timeout 170 Godot_Game_Engine_4.7.2_console.exe --headless --path . --fixed-fps 60 --script tools/godot/test_chain.gd
## Deve dare `CHAIN ok`.

const SAVE := "user://test_chain/character.json"
const PLACE := Vector3(-6, 0, -14)

var _fails := 0
var _main: Node
var _player: CharacterBody3D
var _weapon: ItemData
var _blows: Array[int] = []            ## che colpo della catena era ogni colpo andato a segno
var _dealt: Array[float] = []          ## e quanto ha fatto, rispetto al danno dell'arma


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(SAVE.get_base_dir())
	for f in [SAVE, SAVE + ".bak", SAVE + ".day.bak"]:
		DirAccess.remove_absolute(f)
	_real_weapons()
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
	_weapon = load("res://data/items/weapons/weapon_sword_steel.tres").duplicate()
	_weapon.attack = _weapon.attack.duplicate()
	_weapon.action = _step("sword_slash", 0.8)
	_weapon.action.then = [_step("axe_war", 0.9), _step("spear_thrust", 1.3, 400.0)] as Array[ActionData]
	_player.global_position = _ground(PLACE) + Vector3.UP * 0.05
	_player.restore({}, _weapon)
	await _frames(45)
	await _order()
	await _where_it_resumes()
	await _late_tap()
	print("CHAIN ok" if _fails == 0 else "CHAIN %d errori" % _fails)
	quit(0 if _fails == 0 else 1)


## Ogni arma del gioco ha tre gesti diversi coi tempi in ordine, il terzo d'oro e più forte, e le due mosse. L'editor, risalvando la
## sua copia vecchia dei .tres, li toglierebbe senza dire niente.
func _real_weapons() -> void:
	for file in DirAccess.get_files_at("res://data/items/weapons"):
		var item: ItemData = load("res://data/items/weapons/" + file)
		if item.from_afar():                       # un tiro solo e mosse sue (test_bow.gd)
			continue
		var steps := item.action.links()
		var fine := steps.size() == 3 and item.action.moves.size() == 2 and item.attack.stop_distance > 0.9
		for i in steps.size():
			var step := steps[i]
			fine = fine and step.golden == (i == 2) and step.power <= steps[-1].power and steps.all(func(other: ActionData) -> bool: return other == step or other.clip != step.clip)
			fine = fine and step.chain_from < step.impact_time and step.impact_time < step.chain_at and step.chain_at <= step.clip.length - step.fade_out
		_check(fine, "%s: tre colpi diversi, l'ultimo d'oro, e le due mosse" % item.id)


## Tenendo premuto: i tre colpi in fila e poi da capo, ognuno con la sua clip, il suo danno e il suo ventaglio.
func _order() -> void:
	var foe := await _wolf(Vector3.FORWARD * 1.3)
	var behind := await _wolf(Vector3.BACK * 1.3)
	var hurt_behind: Array[int] = []
	behind.health.damaged.connect(func(_a: float, _f: Vector3) -> void: hurt_behind.append(_player.runes.streak))
	_player.set_enemy_target(foe.health)
	var clips: Array[StringName] = []
	_player.attacking = true
	while _blows.size() < 7:
		await physics_frame
		var clip: StringName = _player.model._strike_clip(_player.model._chain_input).animation
		if clip not in clips:
			clips.append(clip)
	_player.attacking = false
	_check(str(_blows) == "[0, 1, 2, 0, 1, 2, 0]", "tenendo premuto i colpi vanno in fila e ricominciano (%s)" % [_blows])
	_check(str(_dealt.slice(0, 3)) == "[0.8, 0.9, 1.3]", "ognuno col suo danno (%s)" % [_dealt.slice(0, 3)])
	_check(clips.size() == 3, "tre gesti diversi (%d)" % clips.size())
	_check(str(hurt_behind) == "[2, 2]", "solo il terzo, a tutto giro, prende chi sta dietro (%s)" % [hurt_behind])
	var spent := 0.0
	for step in _weapon.action.links():
		spent += step.cycle()
	_check(is_equal_approx(_weapon.action.blows_per_second(), 3.0 / spent), "danno al secondo: la media dei tre colpi")
	await _until_free()
	behind.free()
	foe.free()


## Il colpo dopo è il seguente anche camminando, schivando o cambiando nemico; dopo 3 s senza colpire si ricomincia.
func _where_it_resumes() -> void:
	var foe := await _wolf(Vector3.FORWARD * 1.3)
	await _frames(200)
	await _tap()
	_check(str(_blows) == "[0]", "dopo una pausa lunga si parte dal primo")
	Input.action_press(&"move_right")
	await _frames(30)
	Input.action_release(&"move_right")
	await _tap()
	_check(str(_blows) == "[0, 1]", "camminare fra un colpo e l'altro non fa ricominciare (%s)" % [_blows])
	_player.attacking = true
	await _frames(5)
	_player.attacking = false
	_player.dodge()
	await _frames(60)
	_check(_blows.size() == 2 and _player.runes.streak == 2, "un colpo annullato dalla schivata non conta")
	foe.free()
	foe = await _wolf(Vector3.FORWARD * 1.3)
	await _tap()
	_check(str(_blows) == "[2]", "un altro nemico: si va avanti da dov'era (%s)" % [_blows])
	foe.free()
	await _tap()
	foe = await _wolf(Vector3.FORWARD * 1.3)
	await _tap()
	_check(str(_blows) == "[1]", "anche un colpo all'aria manda avanti (%s)" % [_blows])
	await _frames(200)
	await _tap()
	_check(str(_blows) == "[1, 0]", "3 s senza colpire: da capo (%s)" % [_blows])
	foe.free()


## Un tocco arrivato quando il gesto sta già finendo continua da lì: stessa serie, il braccio non torna prima in posa.
func _late_tap() -> void:
	var foe := await _wolf(Vector3.FORWARD * 1.3)
	await _frames(200)
	for i in 3:
		_player.attacking = true
		await _frames(2)
		_player.attacking = false
		while _blows.size() == i:
			await physics_frame
		var step: ActionData = _player._blow
		await _frames(roundi(step.seconds(step.impact_time, lerpf(step.chain_at, step.clip.length - step.fade_out, 0.5)) * 60.0))
		var swing: int = _player._swing
		var hand := _hand()
		_player.attacking = true
		await _frames(1)
		_player.attacking = false
		var jump := 0.0
		for j in 6:
			await _frames(1)
			jump = maxf(jump, _hand().distance_to(hand))
			hand = _hand()
		_check(_player._swing == swing and _player.model.is_striking(), "tocco nella coda del colpo %d: la serie continua" % [i + 1])
		_check(jump < 0.3, "  e la mano non scatta (al massimo %.0f cm a fotogramma)" % [jump * 100.0])
		while _blows.size() == i + 1:
			await physics_frame
		await _until_free()
		await _frames(200)
		_blows.resize(i + 1)
		_player.runes.streak = (i + 1) % 3
	foe.free()


# --- aiuti ----------------------------------------------------------------

func _step(id: String, power: float, arc := 0.0) -> ActionData:
	var step: ActionData = load("res://data/actions/action_%s.tres" % id).duplicate()
	step.power = power
	step.arc_deg = arc
	return step


## Un tocco solo, fino a gesto finito.
func _tap() -> void:
	_player.attacking = true
	await _frames(4)
	_player.attacking = false
	await _until_free()


func _hand() -> Vector3:
	var skeleton: Skeleton3D = _player.model.skeleton
	return skeleton.get_bone_global_pose(skeleton.find_bone("RightHand")).origin


## Un lupo che non fa niente e non muore, a `offset` dal PG, che lo guarda. Da qui si contano i colpi.
func _wolf(offset: Vector3) -> Node3D:
	await _until_free()
	_player.global_position = _ground(PLACE) + Vector3.UP * 0.05
	_player.velocity = Vector3.ZERO
	_player.visual.rotation.y = 0.0
	var wolf: Node3D = load("res://game/world/enemies/wolf.tscn").instantiate()
	_main.map.add_child(wolf)
	wolf.set_physics_process(false)
	wolf.global_position = _ground(PLACE + offset)
	wolf.home = wolf.global_position
	wolf.health.max_health = 1.0e6
	wolf.health.health = 1.0e6
	if offset.z < 0.0:
		_blows.clear()
		_dealt.clear()
		wolf.health.damaged.connect(func(amount: float, _f: Vector3) -> void:
			_blows.append(_weapon.action.links().find(_player._blow))
			_dealt.append(snappedf(amount / _weapon.attack.damage, 0.01)))
	await _frames(3)
	return wolf


func _until_free() -> void:
	for i in 300:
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
