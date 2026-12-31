extends SceneTree
## Misura quanto è fluido il combattimento del PG (docs/combat.md → «Colpire senza sprechi»): ogni arma contro un lupo che dà la
## caccia, un draugr che gira attorno e un orso. Stampa la quota di colpi che vanno a segno, i secondi dalla pressione
## all'impatto, dal joystick al primo passo dopo l'impatto, e la quota di scontro passata piantati. Poi controlla che il PG non
## attraversi corpi e muri, che un muro fermi passo e tolleranza, che non prenda chi si è tolto, e che la schivata annulli ancora il colpo.
## timeout 170 Godot_Game_Engine_4.7.2_console.exe --headless --path . --fixed-fps 60 --script tools/godot/test_combat_flow.gd
## Deve dare `COMBAT FLOW ok`. Con `-- --measure` stampa solo i numeri. Scrive su un file di prova.

const SAVE := "user://test_combat_flow/character.json"
const WEAPONS := ["weapon_spear_base", "weapon_sword_steel", "weapon_seax_iron", "weapon_axe_war"]
const FIGHT := 10.0                      ## secondi di ogni scontro
const PLACE := Vector3(0, 0, -14)        ## punto aperto della base

var _fails := 0
var _main: Node
var _player: CharacterBody3D


var _only_measure := false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_only_measure = "--measure" in OS.get_cmdline_user_args()
	seed(4)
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
	_main.map.get_node("FirstWolves").free()   # con un'arma in mano i lupi della base verrebbero a cercarlo a metà prova
	get_first_node_in_group(&"base_plot").decor.clear()      # i manichini sono arredi della base
	for body in get_nodes_in_group(&"targets"):
		body.free()
	for node in _main.map.find_children("*", "StaticBody3D", true, false):
		if &"drop_per_hit" in node:
			node.free()
	await _fights()
	await _timings()
	if not _only_measure:
		await _walls()
		await _too_far()
		await _dodge()
		await _nobody()
	print("COMBAT FLOW ok" if _fails == 0 else "COMBAT FLOW %d errori" % _fails)
	quit(0 if _fails == 0 else 1)


# --- misure ---------------------------------------------------------------

func _fights() -> void:
	print("%-20s %-8s %8s %8s %9s %9s %8s" % ["arma", "nemico", "colpi", "a segno", "ogni (s)", "piantato", "vicino"])
	for id: String in WEAPONS:
		for foe: String in ["wolf", "draugr", "bear"]:
			await _fight(id, foe)
		await _fight(id, "draugr", "gira")
		await _fight(id, "wolf", "tocchi")
		await _fight(id, "draugr", "tocchi")
		await _fight(id, "wolf", "branco")


## FIGHT secondi contro un bersaglio che non muore mai, con Attacco tenuto. `how`: "gira" = il bersaglio gli corre attorno a 3 m/s,
## a 1,7–2,3 m; "tocchi" = come si gioca davvero, joystick che va verso di lui e gli gira attorno, un tocco su Attacco ogni 0,35 s;
## "branco" = lo stesso con tre lupi, puntandone uno diverso ogni secondo e mezzo.
func _fight(id: String, foe: String, how := "") -> void:
	await _ready_player(id)
	var enemy: Node3D = load("res://game/world/enemies/%s.tscn" % foe).instantiate()
	_main.map.add_child(enemy)
	enemy.global_position = _ground(PLACE + Vector3(0, 0, -6.0))
	enemy.home = enemy.global_position
	enemy.health.max_health = 1.0e7
	enemy.health.health = 1.0e7
	var fakes: Array[Node] = []
	if how == "gira":
		enemy.set_physics_process(false)
		enemy.global_position = _ground(PLACE + Vector3(0, 0, -2.0))
	elif foe == "draugr":                  # due altri stanno già colpendo: lui aspetta il suo turno e gira attorno (Enemy._circle)
		for i in 2:
			var other: Node3D = load("res://game/world/enemies/draugr.tscn").instantiate()
			other.process_mode = Node.PROCESS_MODE_DISABLED
			_main.map.add_child(other)
			other.global_position = _ground(PLACE + Vector3(22, 0, 14 + i * 2))
			other.state = 2                # Enemy.State.ATTACK
			enemy._striking[other.get_instance_id()] = true
			fakes.append(other)
	enemy.hunt()
	var thumbs := how in ["tocchi", "branco"]
	if not thumbs:
		_player.set_enemy_target(enemy.health, true)
	var pack: Array[Node3D] = [enemy]
	if how == "branco":
		for i in 2:
			var other: Node3D = load("res://game/world/enemies/wolf.tscn").instantiate()
			_main.map.add_child(other)
			other.global_position = _ground(PLACE + Vector3(-5.0 + i * 10.0, 0, 2.0))
			other.home = other.global_position
			other.health.max_health = 1.0e7
			other.health.health = 1.0e7
			other.hunt()
			pack.append(other)
			fakes.append(other)
	var hits := [0]
	var blows := [0]
	var listen := func(taken: int) -> void:
		blows[0] += 1
		hits[0] += int(taken > 0)
	_player.blow_done.connect(listen)
	_player.attacking = not thumbs
	var rooted := 0
	var frames := 0
	var nearest := INF
	var last := _player.global_position
	var touching := _radius(enemy) + 0.3
	for i in int(FIGHT * 60.0):
		if how == "gira":
			_run_around(enemy, i / 60.0)
		elif thumbs:
			pack.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.global_position.distance_to(_player.global_position) < b.global_position.distance_to(_player.global_position))
			_thumbs(pack[(i / 90) % pack.size()], i)
		await physics_frame
		_player.health.invulnerable = true
		frames += 1
		if _flat(_player.global_position - last).length() < 0.002:
			rooted += 1
		last = _player.global_position
		nearest = minf(nearest, _flat(enemy.global_position - last).length())
	var seen: int = blows[0]
	_player.attacking = false
	_stick(Vector3.ZERO)
	for i in 120:                          # l'ultimo colpo finisce
		if _player.is_free():
			break
		await physics_frame
	_player.blow_done.disconnect(listen)
	var share := float(hits[0]) / maxi(blows[0], 1)
	print("%-20s %-8s %8d %7.0f%% %9.2f %8.0f%% %8.2f" % [id.trim_prefix("weapon_"), how if how in ["gira", "branco"] else foe + ("*" if how else ""), blows[0], share * 100.0, FIGHT / maxi(seen, 1), 100.0 * rooted / frames, nearest])
	if not _only_measure:
		_check(share >= 0.95, "%s contro %s: almeno 95%% a segno (%d su %d)" % [id, foe + (" · " + how if how else ""), hits[0], blows[0]])
		_check(nearest > touching - 0.06, "  e non gli passa attraverso (%.2f m, si toccano a %.2f)" % [nearest, touching])
	enemy.free()
	for other in fakes:
		other.free()
	await _frames(5)


func _run_around(enemy: Node3D, time: float) -> void:
	var to := _flat(enemy.global_position - _player.global_position)
	var side := to.normalized().cross(Vector3.UP) * (1.0 if fmod(time, 5.0) < 3.0 else -1.0)
	var wanted := 2.0 + 0.3 * sin(time * 2.0)
	var go := (side + to.normalized() * clampf(wanted - to.length(), -1.0, 1.0)).normalized() * 3.0
	enemy.global_position = _ground(enemy.global_position + go / 60.0 * Engine.time_scale)


## Due pollici: il joystick punta il nemico se è lontano, altrimenti gli gira attorno; ogni tanto si ferma. Tocchi di 0,07 s.
func _thumbs(enemy: Node3D, frame: int) -> void:
	var to := _flat(enemy.global_position - _player.global_position)
	var beat := frame % 150
	_stick(Vector3.ZERO if beat > 115 else (to.normalized() if to.length() > 2.6 else (to.normalized() * 0.3 + to.normalized().cross(Vector3.UP)).normalized()))
	_player.attacking = frame % 21 < 4


func _stick(dir: Vector3) -> void:
	for one: Array in [[&"move_right", dir.x], [&"move_left", -dir.x], [&"move_down", dir.z], [&"move_up", -dir.z]]:
		if one[1] > 0.05:
			Input.action_press(one[0], one[1])
		else:
			Input.action_release(one[0])


## Da vicino a un bersaglio fermo: pressione → impatto; poi joystick all'istante del colpo → primo movimento. Tempo reale (col fermo immagine).
func _timings() -> void:
	print("%-20s %18s %18s %18s" % ["arma", "tocco → impatto", "arrivo → impatto", "stick → passo"])
	for id: String in WEAPONS:
		await _ready_player(id)
		var dummy := await _dummy(Vector3(0, 0, -1.2))
		var hit := [false]
		dummy.get_node("Health").damaged.connect(func(_a: float, _f: Vector3) -> void: hit[0] = true)
		_player.attacking = true
		var touch := await _real(func() -> bool: return hit[0])
		_player.attacking = false
		Input.action_press(&"move_down")
		var at := _player.global_position
		var away := await _real(func() -> bool: return _flat(_player.global_position - at).length() > 0.03)
		Input.action_release(&"move_down")
		await _frames(60)
		dummy.free()
		await _ready_player(id)
		dummy = await _dummy(Vector3(0, 0, -5.0))
		hit[0] = false
		dummy.get_node("Health").damaged.connect(func(_a: float, _f: Vector3) -> void: hit[0] = true)
		_player.set_enemy_target(dummy.get_node("Health"), true)
		_player.attacking = true
		var arrive := 0.0
		await _real(func() -> bool: return _player._busy)
		arrive = await _real(func() -> bool: return hit[0])
		_player.attacking = false
		await _frames(80)
		dummy.free()
		print("%-20s %16.2f s %16.2f s %16.2f s" % [id.trim_prefix("weapon_"), touch, arrive, away])
		if not _only_measure:
			_check(away <= 0.12, "%s: il joystick dopo l'impatto muove subito (%.2f s)" % [id, away])


# --- controlli ------------------------------------------------------------

## Un muro sottile fra lui e il bersaglio, che sta appena oltre la portata: passo e tolleranza non lo scavalcano, e il PG nemmeno.
func _walls() -> void:
	for id: String in WEAPONS:
		await _ready_player(id)
		var dummy := await _dummy(Vector3(0, 0, -_player.held.attack.reach - 0.3 - 0.15))   # 0,3 = raggio del manichino
		var wall := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		shape.shape.size = Vector3(6.0, 4.0, 0.2)
		wall.add_child(shape)
		_main.map.add_child(wall)
		wall.global_position = _player.global_position + Vector3(0, 0, -0.45)
		await _frames(3)
		_player.set_enemy_target(dummy.get_node("Health"), true)
		_player.attacking = true
		await _frames(180)
		_player.attacking = false
		await _until_free()
		var foe: Node = dummy.get_node("Health")
		_check(foe.health == foe.max_health, "%s: attraverso un muro non arriva più lontano" % id)
		_check(_player.global_position.z > wall.global_position.z, "%s: e il PG resta dalla sua parte" % id)
		wall.free()
		dummy.free()


## Il bersaglio si toglie davvero a colpo partito: non lo prende.
func _too_far() -> void:
	for id: String in WEAPONS:
		await _ready_player(id)
		var dummy := await _dummy(Vector3(0, 0, -1.3))
		var foe: Node = dummy.get_node("Health")
		_player.set_enemy_target(foe, true)
		_player.attacking = true
		await _frames(3)
		_player.attacking = false
		await _frames(roundi(_lead() * 60.0) - 8)
		dummy.global_position += Vector3(0, 0, -2.6)
		await _until_free()
		_check(foe.health == foe.max_health, "%s: chi è già a 2,6 m più in là non viene preso" % id)
		dummy.free()


func _dodge() -> void:
	for id: String in WEAPONS:
		await _ready_player(id)
		var dummy := await _dummy(Vector3(0, 0, -1.2))
		var foe: Node = dummy.get_node("Health")
		_player.attacking = true
		await _frames(roundi(_lead() * 60.0) - 5)
		_player.attacking = false
		_player.dodge()
		await _frames(60)
		_check(foe.health == foe.max_health and _player.is_free(), "%s: la schivata annulla il colpo fino all'ultimo" % id)
		dummy.free()
		await _frames(30)


## Con nessuno vicino un tocco dà un colpo solo, dove guarda.
func _nobody() -> void:
	await _ready_player(WEAPONS[1])
	_player.attacking = true
	await _frames(2)
	_player.attacking = false
	await _frames(3)
	_check(_player.model.is_striking(), "nessuno vicino: il colpo parte lo stesso")
	await _until_free()


# --- aiuti ----------------------------------------------------------------

func _ready_player(id: String) -> void:
	_player.release_buttons()
	await _until_free()
	_player.set_enemy_target(null)
	_player.global_position = _ground(PLACE) + Vector3.UP * 0.05
	_player.velocity = Vector3.ZERO
	_player.visual.rotation.y = 0.0
	_player.restore({}, load("res://data/items/weapons/%s.tres" % id))
	_player.runes.streak = 0                 # si misura dal primo colpo della catena
	await _frames(20)


func _dummy(offset: Vector3) -> Node3D:
	var dummy: Node3D = load("res://game/world/dummy/training_dummy.tscn").instantiate()
	_main.map.add_child(dummy)
	dummy.global_position = _ground(_player.global_position + offset)
	await _frames(4)
	return dummy


## Secondi dalla partenza del primo colpo all'impatto.
func _lead() -> float:
	var links: Array = _player.held.action.links()
	var action: Resource = links[_player.runes.streak % links.size()]   # il colpo della catena che sta per partire
	return action.seconds(action.chain_from, action.impact_time)


## Fotogrammi veri (col fermo immagine) finché `done`, in secondi.
func _real(done: Callable) -> float:
	for i in 400:
		if done.call():
			return i / 60.0
		await process_frame
	return -1.0


func _radius(body: Node3D) -> float:
	for child in body.get_children():
		if child is CollisionShape3D and child.shape is CapsuleShape3D:
			return child.shape.radius
	return 0.3


func _until_free() -> void:
	for i in 240:
		if _player.is_free():
			return
		await physics_frame


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


func _ground(at: Vector3) -> Vector3:
	return Vector3(at.x, _main.map.terrain.data.get_height(at), at.z)


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _check(ok: bool, what: String) -> void:
	print(("  ok  " if ok else "  NO  ") + what)
	if not ok:
		_fails += 1
