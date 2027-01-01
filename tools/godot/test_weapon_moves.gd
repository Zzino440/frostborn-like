extends SceneTree
## Prova headless di Giro e Balzo (docs/combat.md → «Giro e Balzo»): quando si imparano, danno, bersagli e ricarica, il posto nella
## catena, schivata e altri comandi a metà mossa, i re, e l'arma che non le fa.
## timeout 170 Godot_Game_Engine_4.7.2_console.exe --headless --path . --fixed-fps 60 --script tools/godot/test_weapon_moves.gd
## Deve dare `MOVES ok`.

const SAVE := "user://test_weapon_moves/character.json"
const PLACE := Vector3(-6, 0, -14)
const LEAP: WeaponMoveData = preload("res://data/moves/move_leap.tres")
const SPIN: WeaponMoveData = preload("res://data/moves/move_spin.tres")

var _leap_hit: float = LEAP.action.power
var _spin_hit: float = SPIN.action.power
var _fails := 0
var _main: Node
var _player: CharacterBody3D
var _weapon: ItemData
var _told: Array[String] = []          ## annunci e avvisi usciti
var _hits: Array = []                  ## [chi, danno rispetto all'arma, fotogramma]
var _frame := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(SAVE.get_base_dir())
	for f in [SAVE, SAVE + ".bak", SAVE + ".day.bak"]:
		DirAccess.remove_absolute(f)
	var save_game: Node = root.get_node("SaveGame")
	save_game.path = SAVE
	save_game.enabled = true
	physics_frame.connect(func() -> void: _frame += 1)
	change_scene_to_file("res://game/main/main.tscn")
	while current_scene == null:
		await process_frame
	_main = current_scene
	_player = _main.get_node("Player")
	while _player.process_mode == Node.PROCESS_MODE_DISABLED:
		await process_frame
	_main.map.get_node("FirstWolves").free()   # con un'arma in mano i lupi della base verrebbero a cercarlo a metà prova
	get_first_node_in_group(&"base_plot").decor.clear()      # i manichini sono arredi della base
	for body in get_nodes_in_group(&"targets"):
		body.free()
	for node: Node in _main.map.find_children("*", "StaticBody3D", true, false):   # niente alberi e massi sulla strada
		if &"drop_per_hit" in node:
			node.free()
	GameEvents.announced_with.connect(func(title: String, _text: String, _icons: Array) -> void: _told.append(title))
	GameEvents.notice.connect(func(_icon: Texture2D, _title: String, text: String) -> void: _told.append(text))
	_weapon = load("res://data/items/weapons/weapon_sword_steel.tres").duplicate()
	_player.restore({}, _weapon)
	_player.shield(0.0)
	_place()
	await _frames(45)
	await _learn()
	await _leap()
	await _spin()
	await _in_the_chain()
	await _interrupted()
	await _in_flight()
	await _broken()
	await _kings()
	await _helped()
	await _refused()
	print("MOVES ok" if _fails == 0 else "MOVES %d errori" % _fails)
	quit(0 if _fails == 0 else 1)


## Il Balzo dopo la prima uscita, il Giro dopo la seconda: si dicono una volta sola e il pulsante compare.
func _learn() -> void:
	var seasons: Node = root.get_node("Seasons")
	var spin: Control = _main.get_node("Hud").get_node(^"%SpinButton")
	var leap: Control = _main.get_node("Hud").get_node(^"%LeapButton")
	_check(not spin.visible and not leap.visible, "all'inizio nessuna mossa")
	seasons.days = 1
	GameEvents.place_entered.emit(_main.place)
	_check(leap.visible and not spin.visible and str(_told) == '["Nuova mossa · Balzo"]', "dopo la prima uscita: il Balzo (%s)" % [_told])
	seasons.days = 2
	GameEvents.player_respawned.emit()     # la seconda è finita male: si rinasce nella base
	GameEvents.place_entered.emit(_main.place)
	_check(spin.visible and _told.size() == 2, "dopo la seconda: il Giro, detto una volta sola, anche se si è morti (%s)" % [_told])


func _leap() -> void:
	var foe := await _wolf(Vector3.FORWARD * 6.0)
	var side := await _wolf(Vector3(1.2, 0, -5.6))
	var from := _player.global_position
	_player.set_enemy_target(foe.health, true)
	var start := _frame
	_player.use_move(LEAP)
	await _until_hit(120)
	_check(_hits.size() > 0 and _hits[0][2] - start <= 34, "Balzo da 6 m: a segno in %d fotogrammi" % [(_hits[0][2] - start) if _hits else -1])
	_check(_took(foe, [_leap_hit]), "il suo danno al bersaglio (%s)" % [_damage_to(foe)])
	_check(_took(side, [_leap_hit * LEAP.action.crowd]), "meno a chi gli sta vicino (%s)" % [_damage_to(side)])
	_check(from.distance_to(_player.global_position) > 4.0, "è saltato lì (%.1f m)" % from.distance_to(_player.global_position))
	var landed := _player.global_position
	_check(foe._held > 1.2 and side._held < 0.5, "il bersaglio è stordito (%.1f s), l'altro no (%.1f s)" % [foe._held, side._held])
	_check(_player.moves.left(LEAP) > LEAP.recharge - 1.0 and _player.moves.left(SPIN) == 0.0, "la sua ricarica è partita")
	await _frames(8)
	_check(landed.distance_to(_player.global_position) < 0.1, "atterra fermo (%.2f m)" % landed.distance_to(_player.global_position))
	await _until_free()
	_player.use_move(LEAP)
	await _frames(60)
	_check(_damage_to(foe).size() == 1, "finché non è tornata non riparte")
	foe.free()
	side.free()
	# Troppo lontano per un salto: prima ci cammina, poi salta.
	foe = await _wolf(Vector3.FORWARD * 9.0)
	_player.set_enemy_target(foe.health, true)
	_player.use_move(LEAP)
	await _until_hit(240)
	_check(_took(foe, [_leap_hit]), "da 9 m: gli va incontro e poi salta (%s)" % [_damage_to(foe)])
	foe.free()
	# Un nemico in mezzo non lo ferma.
	foe = await _wolf(Vector3.FORWARD * 6.0)
	var between := await _wolf(Vector3.FORWARD * 3.0)
	_player.set_enemy_target(foe.health, true)
	_player.use_move(LEAP)
	await _until_hit(120)
	_check(_took(foe, [_leap_hit]), "salta sopra chi sta in mezzo (%s)" % [_damage_to(foe)])
	await _frames(90)
	_check(_player.runes._crossed.is_empty(), "e poi i nemici tornano a fare da ostacolo")
	between.free()
	foe.free()


func _spin() -> void:
	var around: Array[Node3D] = []
	for at: Vector3 in [Vector3.FORWARD, Vector3.RIGHT, Vector3.BACK, Vector3.LEFT]:
		around.append(await _wolf(at * 1.7))
	var far := await _wolf(Vector3(3.4, 0, -3.4))
	_player.set_enemy_target(around[0].health, true)
	_player.use_move(SPIN)
	await _until_hit(60)
	await _frames(40)
	_check(str(_hits.map(func(hit: Array) -> int: return around.find(hit[0]))) == "[0, 1, 2, 3]", "Giro: ognuno una volta, in senso orario (%s)" % [_hits.map(func(hit: Array) -> int: return around.find(hit[0]))])
	_check(_hits.size() == 4 and _hits[3][2] - _hits[0][2] >= 8, "quando la lama gli arriva addosso")
	_check(_took(around[0], [_spin_hit]) and _took(around[2], [_spin_hit * SPIN.action.crowd]), "il suo danno al bersaglio, metà agli altri (%s)" % [_hits.map(func(hit: Array) -> float: return hit[1])])
	_check(_damage_to(far).is_empty(), "chi è lontano no")
	_check(_player.moves.left(SPIN) > SPIN.recharge - 1.5, "la sua ricarica è partita")
	await _until_free()
	for foe in around + [far]:
		foe.free()


## A colpo in corso prende il posto del prossimo; la catena poi va avanti da dov'era.
func _in_the_chain() -> void:
	_weapon.action = _weapon.action.duplicate()
	_weapon.action.power = 1.0
	var second: ActionData = _weapon.action.duplicate()
	second.power = 0.9
	var third: ActionData = _weapon.action.duplicate()
	third.power = 1.2
	third.golden = true
	_weapon.action.then = [second, third] as Array[ActionData]
	_player.model.equip(_weapon)
	var foe := await _wolf(Vector3.FORWARD * 1.4)
	_player.set_enemy_target(foe.health, true)
	_player.attacking = true
	await _until_hit(90)
	_player.use_move(SPIN)
	while _hits.size() < 5:
		await physics_frame
	_player.attacking = false
	_check(_took(foe, [1.0, _spin_hit, 0.9, 1.2, 1.0]), "toccata dopo un colpo: subito, poi secondo e terzo (%s)" % [_damage_to(foe)])
	await _until_free()
	# Toccata a inizio colpo: lo taglia, dalla sua posa.
	_ready_again()
	await _frames(200)
	_hits.clear()
	_player.attacking = true
	await _frames(4)
	var hand := _hand()
	_player.use_move(LEAP)
	_player.attacking = false
	var jump := 0.0
	for i in 6:
		await _frames(1)
		jump = maxf(jump, _hand().distance_to(hand))
		hand = _hand()
	_check(jump < 0.3, "toccata a inizio colpo: la mano non scatta (al massimo %.0f cm a fotogramma)" % [jump * 100.0])
	await _until_hit(60)
	_check(_took(foe, [_leap_hit]) and _player.runes.streak == 0, "il colpo tagliato non arriva e non conta (%s)" % [_damage_to(foe)])
	# Una mossa dentro l'altra: finita la prima parte la seconda.
	await _until_free()
	_ready_again()
	_hits.clear()
	_player.use_move(LEAP)
	await _frames(10)
	_player.use_move(SPIN)
	await _until_hit(60)
	await _frames(45)
	_check(_took(foe, [_leap_hit, _spin_hit]), "Balzo e subito Giro (%s)" % [_damage_to(foe)])
	await _until_free()
	foe.free()


## In volo non si schiva: la schivata parte appena atterra. A metà del Giro sì, e chi mancava non è preso.
func _interrupted() -> void:
	var foe := await _wolf(Vector3.FORWARD * 6.0)
	_player.set_enemy_target(foe.health, true)
	_player.use_move(LEAP)
	await _frames(8)
	_player.dodge()
	_check(_player._dodge_left <= 0.0, "in volo la schivata aspetta")
	await _until_hit(60)
	await _frames(4)
	_check(_took(foe, [_leap_hit]) and _player._dodge_left > 0.0, "e parte appena atterra")
	await _until_free()
	foe.free()
	foe = await _wolf(Vector3.FORWARD * 1.7)
	var last := await _wolf(Vector3.LEFT * 1.7)
	_player.set_enemy_target(foe.health, true)
	while _player.dodge_left() > 0.0:
		await physics_frame
	_player.use_move(SPIN)
	await _until_hit(30)
	_player.dodge()
	await _frames(60)
	_check(_took(foe, [_spin_hit]) and _damage_to(last).is_empty() and _player.moves.left(SPIN) > 0.0,
			"una schivata lascia il Giro a metà (%s, %s, %.1f s)" % [_damage_to(foe), _damage_to(last), _player.moves.left(SPIN)])
	await _until_free()
	foe.free()
	last.free()
	# Morto in volo: niente colpo, e rialzandosi le mosse sono pronte.
	foe = await _wolf(Vector3.FORWARD * 6.0)
	_player.set_enemy_target(foe.health, true)
	_player.moves.spend(SPIN)
	_player.use_move(LEAP)
	await _frames(12)
	_player.health.damage(1.0e6, Vector3.ZERO)
	await GameEvents.player_respawned
	_check(_damage_to(foe).is_empty(), "caduto in volo il colpo non arriva")
	_check(_player.moves.left(SPIN) == 0.0, "rialzandosi le mosse sono pronte")
	_main.get_node("Hud").close_panels()
	_player.shield(0.0)
	await _until_free()
	foe.free()


## Mentre è in volo il bersaglio può cambiare o cadere: il salto finisce dov'era diretto, o scende dov'è; mai verso un altro.
func _in_flight() -> void:
	var foe := await _wolf(Vector3.FORWARD * 6.0)
	var other := await _wolf(Vector3(3.0, 0, -2.0))
	_player.set_enemy_target(foe.health, true)
	_player.use_move(LEAP)
	await _frames(12)
	_player.set_enemy_target(other.health, true)
	await _until_hit(60)
	_check(_took(foe, [_leap_hit]) and foe._held > 1.2, "toccato un altro in volo: il salto finisce sul primo (%s)" % [_damage_to(foe)])
	await _until_free()
	_place()
	_ready_again()
	_hits.clear()
	_player.set_enemy_target(foe.health, true)
	_player.use_move(LEAP)
	await _frames(16)
	foe.health.damage(1.0e7, Vector3.ZERO)
	_hits.clear()
	var from := _player.global_position
	await _frames(40)
	var moved := Vector2(_player.global_position.x - from.x, _player.global_position.z - from.z).length()
	_check(moved < 0.2 and _hits.is_empty() and _player.moves.left(LEAP) == 0.0, "caduto lui in volo: scende dov'è, e la mossa non si consuma (%.2f m)" % moved)
	foe.free()
	# È il colpo ad abbatterlo: chi resta lì attorno non tira a sé il PG.
	foe = await _wolf(Vector3.FORWARD * 6.0)
	foe.health.health = 1.0
	var still := [false]
	_player.blow_done.connect(func(_count: int) -> void:
		still[0] = _player._aim == null and Vector2(_player.velocity.x, _player.velocity.z) == Vector2.ZERO, CONNECT_ONE_SHOT)
	_player.set_enemy_target(foe.health, true)
	_player.use_move(LEAP)
	await _until_hit(60)
	from = _player.global_position
	await _frames(20)
	moved = Vector2(_player.global_position.x - from.x, _player.global_position.z - from.z).length()
	_check(still[0] and moved < 0.1, "abbattuto dal salto: il PG resta dov'è atterrato (%.2f m)" % moved)
	await _until_free()
	foe.free()
	other.free()


## L'arma si rompe sul primo preso dal Giro: la lama prende lo stesso gli altri, e chi cade si conta.
func _broken() -> void:
	var around: Array[Node3D] = []
	for at: Vector3 in [Vector3.FORWARD, Vector3.RIGHT, Vector3.BACK]:
		around.append(await _wolf(at * 1.7))
	for foe in around:
		foe.health.health = 1.0
	var felled := [0]
	var count := func(what: StringName, id: StringName) -> void:
		felled[0] += 1 if what == &"felled" and id == &"sword" else 0
	GameEvents.happened.connect(count)
	_player.held_wear = _weapon.durability - 0.1
	_player.set_enemy_target(around[0].health, true)
	_player.use_move(SPIN)
	await _frames(70)
	GameEvents.happened.disconnect(count)
	_check(_player.held == null and _hits.size() == 3 and felled[0] == 3, "arma rotta a metà del Giro: presi %d su 3, contati %d" % [_hits.size(), felled[0]])
	await _until_free()
	for foe in around:
		foe.free()
	_player.restore({}, _weapon)
	await _frames(10)


## Un re: fermo per metà tempo, mai mentre annuncia un colpo; se ha appena colpito resta scoperto di più. Gli altri, fermati lì,
## tengono la loro pausa.
func _kings() -> void:
	var king := await _wolf(Vector3.FORWARD * 3.0)
	king.data = king.data.duplicate()
	king.data.rank = EnemyData.Rank.BOSS
	_player.set_enemy_target(king.health, true)
	_player.use_move(LEAP)
	await _until_hit(60)
	_check(king._held > 0.5 and king._held < 0.75, "un re resta fermo la metà (%.2f s)" % king._held)
	await _until_free()
	king._held = 0.0
	king._moves = load("res://game/world/enemies/enemy_moves.gd").new(king)
	king._moves.current = EnemyMoveData.new()
	king.daze(1.4, Color.WHITE)
	_check(king._held == 0.0 and king._moves.current != null and not _marked(king), "ma non mentre annuncia un colpo")
	king._moves._hit_once = true
	king._moves._dash_left = 2.0
	king.daze(1.4, Color.WHITE)
	_check(not _marked(king), "né mentre corre alla carica")
	king._moves._dash_left = 0.0
	king._moves._open_until = 0.6
	king.daze(1.4, Color.WHITE)
	_check(is_equal_approx(king._moves._open_until - king._moves._time, 1.3) and _marked(king), "appena ha colpito resta scoperto di più (%.1f s)" % (king._moves._open_until - king._moves._time))
	king.data.rank = EnemyData.Rank.COMMON
	king._moves._total = 2                 # ne ha dato uno, il secondo doveva ancora arrivare
	king._cooldown = 0.0
	king.daze(1.4, Color.WHITE)
	_check(king._held > 1.3 and king._moves.current == null and king._cooldown > 0.8, "gli altri: fermi, e la pausa che avevano resta (%.1f s)" % king._cooldown)
	king._moves = null
	king.free()


## Ingwaz accorcia le ricariche; la Falce ne toglie un secondo a ogni terzo colpo; Tiwaz e il conto della catena non sono delle mosse.
func _helped() -> void:
	var foe := await _wolf(Vector3.FORWARD * 1.7)
	_player.set_enemy_target(foe.health, true)
	_carve([&"rune_tiwaz"])
	_player.runes.streak = 2
	_player.use_move(SPIN)
	await _until_hit(60)
	_check(_took(foe, [_spin_hit]) and _player.runes.streak == 2, "Tiwaz resta al terzo colpo della catena (%s)" % [_damage_to(foe)])
	await _until_free()
	_ready_again()
	_hits.clear()
	_player.runes._since_swing = 2.9       # parte in tempo e arriva dopo i 3 secondi: è ancora il terzo
	_player.attacking = true
	await _until_hit(90)
	_player.attacking = false
	_check(_took(foe, [1.2 * 1.6]), "Tiwaz sul terzo colpo, anche partito all'ultimo (%s)" % [_damage_to(foe)])
	await _until_free()
	_carve([&"rune_laguz"])
	var near := await _wolf(Vector3.RIGHT * 1.7)
	_player.set_enemy_target(foe.health, true)
	_player.runes.dodged()
	_player.use_move(SPIN)
	await _until_hit(60)
	await _frames(40)
	_check(_took(foe, [_spin_hit * 1.6]) and _took(near, [_spin_hit * SPIN.action.crowd * 1.6]), "Laguz vale per tutto il Giro (%s, %s)" % [_damage_to(foe), _damage_to(near)])
	near.free()
	_carve([])
	_ready_again()
	_carve([&"rune_ingwaz"])
	_player.moves.spend(SPIN)
	_check(is_equal_approx(_player.moves.left(SPIN), SPIN.recharge * 0.75), "Ingwaz: il Giro torna in %.1f s" % _player.moves.left(SPIN))
	_carve([])
	var progress: Node = root.get_node("Progress")
	progress._steps[&"tyr_scythe"] = true
	_player.runes.streak = 2
	_hits.clear()
	var left: float = _player.moves.left(SPIN)
	_player.attacking = true
	var start := _frame
	await _until_hit(90)
	_player.attacking = false
	_check(absf(left - (_frame - start) / 60.0 - _player.moves.left(SPIN) - 1.0) < 0.15, "Falce: il terzo colpo toglie un secondo alle ricariche")
	progress._steps.erase(&"tyr_scythe")
	await _until_free()
	foe.free()


## Senza l'arma giusta, senza nemici, sotto altri gesti.
func _refused() -> void:
	var foe := await _wolf(Vector3.FORWARD * 1.7)
	_player.set_enemy_target(foe.health, true)
	var leap: Control = _main.get_node("Hud").get_node(^"%LeapButton")
	await _frames(20)
	_check(not leap.button.dimmed, "con la spada e un nemico il pulsante è acceso")
	var bow: ItemData = _weapon.duplicate()
	bow.action = _weapon.action.duplicate()
	bow.action.moves = [] as Array[WeaponMoveData]
	_player.held = bow
	_told.clear()
	_player.use_move(LEAP)
	await _frames(40)
	_check(_hits.is_empty() and _told.size() == 1 and _told[0].begins_with("Serve"), "un'arma che non la fa: niente mossa, si dice quale serve (%s)" % [_told])
	_check(leap.button.dimmed, "e il pulsante è spento")
	_player.moves.spend(LEAP)
	_player.process_mode = Node.PROCESS_MODE_DISABLED   # una schermata di caricamento
	await _frames(120)
	_player.process_mode = Node.PROCESS_MODE_INHERIT
	await _frames(2)
	_check(absf(leap.button._left - _player.moves.left(LEAP)) < 0.1, "dopo un viaggio il pulsante segna la ricarica vera (%.1f e %.1f s)" % [leap.button._left, _player.moves.left(LEAP)])
	_ready_again()
	_player.held = null
	_player.use_move(SPIN)
	await _frames(20)
	_check(_hits.is_empty() and _player.is_free(), "a mani vuote nemmeno")
	_player.held = _weapon
	foe.free()
	await _frames(20)
	_told.clear()
	_player.use_move(SPIN)
	await _frames(40)
	_check(str(_told) == '["Nessun nemico a tiro"]' and _player.is_free() and _player.moves.left(SPIN) == 0.0, "senza nemici non parte e non si consuma (%s)" % [_told])
	foe = await _wolf(Vector3.FORWARD * 1.7)
	_player.set_enemy_target(foe.health, true)
	_player.frozen = true
	_player.use_move(SPIN)
	await _frames(30)
	_player.frozen = false
	await _frames(30)
	_check(_hits.is_empty(), "coi comandi fermi non parte, né dopo")
	_player.dodge()
	await _frames(3)
	_player.use_move(SPIN)
	_player.set_enemy_target(foe.health, true)
	await _until_hit(150)
	_check(_took(foe, [_spin_hit]), "toccata mentre si rotola parte dopo la capriola (%s)" % [_damage_to(foe)])
	await _until_free()
	foe.free()


# --- aiuti ----------------------------------------------------------------

func _carve(ids: Array) -> void:
	var progress: Node = root.get_node("Progress")
	progress.carved.assign(ids)
	progress._recount()
	progress.changed.emit()


func _place() -> void:
	_player.global_position = _ground(PLACE) + Vector3.UP * 0.05
	_player.velocity = Vector3.ZERO
	_player.visual.rotation.y = 0.0


func _ready_again() -> void:
	_player.moves.refill()


## Un lupo che non fa niente e non muore, a `offset` dal PG, che torna al suo posto e lo guarda. Le mosse sono pronte.
func _wolf(offset: Vector3) -> Node3D:
	await _until_free()
	_place()
	_ready_again()
	_hits.clear()
	var wolf: Node3D = load("res://game/world/enemies/wolf.tscn").instantiate()
	_main.map.add_child(wolf)
	wolf.set_physics_process(false)
	wolf.global_position = _ground(PLACE + offset)
	wolf.home = wolf.global_position
	wolf.health.max_health = 1.0e6
	wolf.health.health = 1.0e6
	wolf.health.damaged.connect(func(amount: float, _f: Vector3) -> void:
		_hits.append([wolf, snappedf(amount / _weapon.attack.damage, 0.01), _frame]))
	await _frames(3)
	return wolf


## Quello che ha preso, colpo per colpo, è `blows` (in danni dell'arma).
func _took(foe: Node3D, blows: Array) -> bool:
	return str(_damage_to(foe)) == str(blows.map(func(blow: float) -> float: return snappedf(blow, 0.01)))


func _damage_to(foe: Node3D) -> Array:
	return _hits.filter(func(hit: Array) -> bool: return hit[0] == foe).map(func(hit: Array) -> float: return hit[1])


## Ha l'anello di chi è fermo ai piedi.
func _marked(foe: Node3D) -> bool:
	var mark: GDScript = load("res://game/systems/galdr/hold_mark.gd")
	return foe.get_children().any(func(n: Node) -> bool: return n.get_script() == mark and not n.is_queued_for_deletion())


func _hand() -> Vector3:
	var skeleton: Skeleton3D = _player.model.skeleton
	return skeleton.get_bone_global_pose(skeleton.find_bone("RightHand")).origin


func _until_hit(most: int) -> void:
	for i in most:
		if not _hits.is_empty():
			return
		await physics_frame


func _until_free() -> void:
	for i in 300:
		if _player.is_free():
			return
		await physics_frame
	_check(false, "il PG è rimasto bloccato")


func _ground(at: Vector3) -> Vector3:
	return Vector3(at.x, _main.map.terrain.data.get_height(at), at.z)


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _check(ok: bool, what: String) -> void:
	print(("  ok  " if ok else "  NO  ") + what)
	if not ok:
		_fails += 1
