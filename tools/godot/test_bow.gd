extends SceneTree
## L'arco del PG (docs/combat.md → «L'arco»): si impugna nella sinistra con la faretra addosso, la freccia prende da lontano, un
## tronco in mezzo la ferma e il PG cerca la visuale, una schivata annulla il tiro, un colpo a segno consuma l'arco, con un
## attrezzo in mano la faretra resta e con la lancia sparisce. Le due mosse: Ventaglio e Balzo indietro.
## timeout 120 Godot_Game_Engine_4.7.2_console.exe --headless --path . --fixed-fps 60 --script tools/godot/test_bow.gd
## Deve dare `BOW ok`.

const SAVE := "user://test_bow/character.json"
const BOWS := ["weapon_bow_base", "weapon_bow_horn", "weapon_bow_raven"]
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
	await _volley()
	await _leap_back()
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


## Tre frecce a tre nemici, una a testa; con uno solo le altre due vanno a vuoto. Il pulsante è quello del Giro, con la sua ricarica.
func _volley() -> void:
	var wolf := await _wolf(BOWS[0], 6.0)
	root.get_node("Seasons").days = 2
	_player.moves.refill()
	var spin: Control = _main.get_node("Hud").get_node(^"%SpinButton")
	var move: WeaponMoveData = _player.moves.now(spin.move)
	_check(move != spin.move and spin.button.tooltip_text.begins_with("Ventaglio"), "sul pulsante del Giro c'è il Ventaglio (%s)" % spin.button.tooltip_text)
	var others: Array[Node3D] = [_more(Vector3(5.0, 0, -2.0)), _more(Vector3(5.0, 0, 2.2)), _more(Vector3(4.0, 0, 4.5))]
	var took := {}
	for foe: Node3D in others + [wolf]:
		foe.health.damaged.connect(func(amount: float, _f: Vector3) -> void: took.get_or_add(foe, []).append(snappedf(amount / _player.held.attack.damage, 0.01)))
	await _frames(20)
	_player.set_enemy_target(wolf.health, true)
	_player.use_move(spin.move)
	await _frames(35)
	_check(_player.model.held_model()._others[0].visible, "tre frecce sulla corda")
	await _frames(85)
	_check(str(took.get(wolf)) == "[1.4]" and str(took.get(others[0])) == "[0.84]" and str(took.get(others[1])) == "[0.84]" and not took.has(others[2]), "una a testa ai tre più vicini alla mira (%s)" % [took.values()])
	_check(_player.moves.left(spin.move) > 8.0, "la ricarica è quella del Giro (%.1f s)" % _player.moves.left(spin.move))
	for foe in others:
		foe.free()
	took.clear()
	await _until_free()
	_player.moves.refill()
	_player.global_position = _ground(wolf.global_position + Vector3.LEFT * 1.6)
	await _frames(5)
	_player.use_move(spin.move)
	await _frames(120)
	_check(str(took.get(wolf)) == "[1.4]", "uno solo, addosso: una freccia sola lo prende (%s)" % [took.values()])
	await _until_free()
	wolf.free()


## Dal lupo addosso salta via e tira atterrando; con un muro dietro salta di lato; se il lupo cade a mezz'aria finisce il salto.
func _leap_back() -> void:
	var leap: Control = _main.get_node("Hud").get_node(^"%LeapButton")
	var wolf := await _wolf(BOWS[0], 1.6)
	_player.moves.refill()
	_check(leap.button.tooltip_text.begins_with("Balzo indietro"), "sul pulsante del Balzo c'è il Balzo indietro")
	var from := _player.global_position
	_hits = 0
	_player.set_enemy_target(wolf.health, true)
	_player.use_move(leap.move)
	await _frames(22)
	_player.dodge()
	_check(_player._dodge_left <= 0.0, "in volo non si schiva")
	await _frames(9)
	var landed := _player.global_position
	_check(landed.distance_to(from) > 4.0 and _hits == 0, "salta via di %.1f m, prima di tirare" % landed.distance_to(from))
	await _frames(35)
	_check(_hits == 1 and is_equal_approx(snappedf(_hurt / _player.held.attack.damage, 0.01), 1.5) and wolf._held > 0.5, "poi la freccia: danno %.0f, stordito %.1f s" % [_hurt, wolf._held])
	_check(_player.moves.left(leap.move) > 12.0, "la ricarica è quella del Balzo")
	await _until_free()
	await _frames(70)
	wolf.free()
	wolf = await _wolf(BOWS[0], 1.6)
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(0.4, 3.0, 2.4)
	wall.add_child(shape)
	_main.map.add_child(wall)
	wall.global_position = _player.global_position + Vector3(-1.4, 1.0, 0)
	_player.moves.refill()
	await _frames(3)
	from = _player.global_position
	_player.set_enemy_target(wolf.health, true)
	_player.use_move(leap.move)
	await _frames(31)
	_check(_player.global_position.distance_to(from) > 3.0, "con un muro dietro salta di lato: %.1f m" % _player.global_position.distance_to(from))
	await _until_free()
	await _frames(30)
	wall.free()
	wolf.free()
	wolf = await _wolf(BOWS[0], 1.6)
	_player.moves.refill()
	_player.set_enemy_target(wolf.health, true)
	_player.use_move(leap.move)
	await _frames(12)
	from = _player.global_position
	wolf.health.damage(1.0e7, Vector3.ZERO)
	await _frames(60)
	_check(_player.global_position.distance_to(from) > 3.0 and _player.moves.left(leap.move) == 0.0, "caduto lui in volo: finisce il salto e la mossa non si consuma")
	await _until_free()
	wolf.free()


## Un altro lupo fermo, a `offset` dal posto del PG.
func _more(offset: Vector3) -> Node3D:
	var wolf: Node3D = load("res://game/world/enemies/wolf.tscn").instantiate()
	_main.map.add_child(wolf)
	wolf.set_physics_process(false)
	wolf.global_position = _ground(PLACE + offset)
	wolf.home = wolf.global_position
	wolf.health.max_health = 1.0e6
	wolf.health.health = 1.0e6
	return wolf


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
