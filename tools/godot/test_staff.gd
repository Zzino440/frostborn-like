extends SceneTree
## Il bastone del mago (docs/combat.md → «Il Veggente»): il fuoco parte dalla brace e prende da lontano e da addosso, la catena va avanti
## mentre il dardo è in volo, chi è preso arde, chi gli sta accanto si scotta, il terzo colpo scoppia; una schivata lo annulla. Le due
## mosse: Passo di cenere (sparisce, niente lo prende, scoppia dov'era) e Cerchio di braci (chi entra arde e va piano).
## timeout 120 Godot_Game_Engine_4.7.2_console.exe --headless --path . --fixed-fps 60 --script tools/godot/test_staff.gd
## Deve dare `STAFF ok`.

const SAVE := "user://test_staff/character.json"
const STAVES := ["weapon_staff_base", "weapon_staff_seer", "weapon_staff_stag", "weapon_staff_cinder"]
const PLACE := Vector3(-6, 0, -14)

var _fails := 0
var _main: Node
var _player: CharacterBody3D
var _took := {}                        ## nemico → danni presi, in quote del danno dell'arma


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
	for node in _main.map.find_children("*", "StaticBody3D", true, false):
		if &"drop_per_hit" in node:
			node.free()
	root.get_node("Seasons").days = 2
	for id: String in STAVES:
		await _shots(id)
	await _beast()
	await _dodged()
	await _step()
	await _ring()
	print("STAFF ok" if _fails == 0 else "STAFF: %d NO" % _fails)
	quit(_fails)


## Tenendo premuto a varie distanze; poi la catena guardata colpo per colpo, con uno accanto e uno poco più in là.
func _shots(id: String) -> void:
	print(id)
	for away: float in [0.9, 4.0, 6.4]:
		var wolf := await _foe(id, away)
		var weapon: ItemData = _player.held
		_player.attacking = true
		await _frames(300)
		_player.attacking = false
		await _until_free()
		await _frames(150)
		var dealt := _sum(wolf) * weapon.attack.damage / 5.0
		var wanted := weapon.attack.damage * (weapon.action.blows_per_second() + weapon.staff.burn / weapon.staff.every)
		_check(absf(dealt / wanted - 1.0) < 0.2, "a %.1f m: %.0f danni al secondo (attesi %.0f)" % [away, dealt, wanted])
		wolf.free()
	var wolf := await _foe(id, 5.0)
	var model: Node = _player.model
	_check(model.held_model() is Staff and model._stance == "staff_", "bastone nella destra, col suo portamento")
	var near := _more(Vector3(5.0, 0, 1.6))
	var far := _more(Vector3(5.0, 0, 7.0))
	await _frames(5)
	var uses: float = _player.held_wear
	var clips := []
	_player.attacking = true
	while clips.size() < 3:
		await physics_frame
		if _player._aim and not _player._blow.clip in clips:
			clips.append(_player._blow.clip)
	_player.attacking = false
	await _frames(170)
	_check(clips.map(func(clip: Animation) -> String: return clip.resource_path.get_file().trim_suffix(".tres").right(1)) == ["a", "b", "c"], "i tre gesti della catena in fila")
	var hits: Array = _took[wolf]
	_check(hits.count(0.85) == 2 and hits.has(1.35) and hits.count(0.12) >= 3, "due dardi, uno scoppio, e arde: %s" % [hits])
	_check(_took.has(near) and _took[near].count(0.3) == 2 and _took[near].has(0.81) and not _took.has(far), "chi sta accanto si scotta e lo scoppio lo prende: %s; chi è lontano no" % [_took.get(near)])
	_check(_player.held_wear > uses, "i colpi consumano il bastone")
	for foe: Node3D in [wolf, near, far]:
		foe.free()


## Il terzo colpo dei bastoni del cervo e del drago: la bestia va fino a chi prende, resta il segno, poi non c'è più niente. Gli altri bastoni no.
func _beast() -> void:
	await _frames(240)                     # l'ultimo segno di _shots
	for id: String in STAVES:
		var wolf := await _foe(id, 6.0)
		var run := 0.0
		var marks := 0
		var strong := false
		_player.attacking = true
		for i in 260:
			await physics_frame
			for beast in _kin("FireStag"):
				run = maxf(run, beast.global_position.distance_to(_player.global_position))
			marks = maxi(marks, _kin("HornMark").size())
			strong = strong or (_player._aim and _player._blow.golden)
			if strong and not _player._aim:      # partito
				_player.attacking = false
		var its: bool = _player.held.staff.stag != null
		_check((run > 4.0 and marks == 1) if its else (run == 0.0 and marks == 0), "%s: %s" % [id, "la bestia va per %.1f m, segni a terra %d" % [run, marks] if its else "fuoco semplice"])
		await _frames(260)
		_check(_kin("FireStag").is_empty() and _kin("HornMark").is_empty(), "poi non resta niente")
		wolf.free()


## Gli effetti stanno accanto al PG, non dentro la mappa.
func _kin(kind: String) -> Array:
	return _player.get_parent().find_children("*", kind, true, false)


func _dodged() -> void:
	var wolf := await _foe(STAVES[0], 5.0)
	_player.attacking = true
	await _frames(14)
	_player.attacking = false
	_player.dodge()
	await _frames(100)
	_check(not _took.has(wolf), "schivando mentre si carica il fuoco non parte")
	wolf.free()


func _step() -> void:
	var leap: Control = _main.get_node("Hud").get_node(^"%LeapButton")
	var wolf := await _foe(STAVES[0], 1.4)
	_player.moves.refill()
	_check(leap.button.tooltip_text.begins_with("Passo di cenere"), "sul pulsante del Balzo c'è il Passo di cenere (%s)" % leap.button.tooltip_text)
	var from := _player.global_position
	_player.set_enemy_target(wolf.health, true)
	_player.use_move(leap.move)
	var gone := 0
	for i in 70:
		await physics_frame
		if not _player.visual.visible:
			gone += 1
			if gone == 3:
				var before: float = _player.health.health
				_player.health.damage(20.0, wolf.global_position, wolf)
				_check(_player.health.health == before, "sparito, niente lo prende")
	_check(gone >= 8 and _player.visual.visible and not _player.health.invulnerable, "sparisce per %.2f s e torna" % (gone / 60.0))
	_check(_player.global_position.distance_to(from) > 3.5, "ricompare %.1f m più in là" % _player.global_position.distance_to(from))
	await _frames(20)
	_check(_took.has(wolf) and _took[wolf][0] == 1.2, "dov'era scoppia il fuoco: %s" % [_took.get(wolf)])
	_check(_player.moves.left(leap.move) > 12.0, "si ricarica (%.0f s)" % _player.moves.left(leap.move))
	wolf.free()


func _ring() -> void:
	var spin: Control = _main.get_node("Hud").get_node(^"%SpinButton")
	var wolf := await _foe(STAVES[1], 2.0)
	var out := _more(Vector3(5.5, 0, 0))
	_player.moves.refill()
	_player.set_enemy_target(wolf.health, true)
	_player.use_move(spin.move)
	await _frames(60)
	_check(_took.has(wolf) and _took[wolf][0] == 0.8 and not _took.has(out), "il cerchio prende chi c'è dentro: %s" % [_took.get(wolf)])
	_check(wolf._slow_left > 0.0 and out._slow_left <= 0.0, "e lo rallenta")
	out.global_position = _ground(_player.global_position + Vector3(2.0, 0, 0))
	await _frames(90)
	_check(_took.has(out) and out._slow_left > 0.0, "chi entra dopo arde: %s" % [_took.get(out)])
	await _frames(330)                     # il cerchio, e poi chi ne è uscito ardendo
	_took.clear()
	await _frames(120)
	_check(_took.is_empty() and _kin("EmberRing").is_empty(), "poi si spegne")
	wolf.free()
	out.free()


# --- aiuti ----------------------------------------------------------------

func _foe(id: String, away: float) -> Node3D:
	_player.release_buttons()
	await _until_free()
	_player.set_enemy_target(null)
	_player.global_position = _ground(PLACE) + Vector3.UP * 0.05
	_player.velocity = Vector3.ZERO
	_player.visual.rotation.y = 0.0
	_player.restore({}, load("res://data/items/weapons/%s.tres" % id))
	_player.runes.streak = 0
	_main.get_node(^"Camera").snap()
	await _frames(30)
	_took.clear()
	return _more(Vector3.RIGHT * away)


## Un lupo fermo che non muore, a `offset` dal posto del PG.
func _more(offset: Vector3) -> Node3D:
	var wolf: Node3D = load("res://game/world/enemies/wolf.tscn").instantiate()
	_main.map.add_child(wolf)
	wolf.set_physics_process(false)
	wolf.global_position = _ground(PLACE + offset)
	wolf.home = wolf.global_position
	wolf.health.max_health = 1.0e6
	wolf.health.health = 1.0e6
	wolf.health.damaged.connect(func(amount: float, _f: Vector3) -> void:
		_took.get_or_add(wolf, []).append(snappedf(amount / _player.held.attack.damage, 0.01)))
	return wolf


func _sum(foe: Node3D) -> float:
	return _took.get(foe, []).reduce(func(all: float, one: float) -> float: return all + one, 0.0)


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
