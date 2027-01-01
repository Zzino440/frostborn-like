extends SceneTree
## Prova headless dei colpi che prende il giocatore (docs/combat.md → «Il colpo preso»): numero rosso, scia sulla barra della vita,
## fermo immagine; un colpo annunciato a terra lo sposta e gli spezza la catena, uno normale no; cosa lo tiene in piedi (Muro di ferro,
## Pelle di pietra, una mossa), cosa si finisce lo stesso (una cura) e quanto tarda a tornare padrone di sé.
## timeout 170 Godot_Game_Engine_4.7.2_console.exe --headless --path . --fixed-fps 60 --script tools/godot/test_struck.gd
## Deve dare `STRUCK ok`.

const SAVE := "user://test_struck/character.json"
const SWORD := "res://data/items/weapons/weapon_sword_steel.tres"

var _fails := 0
var _main: Node
var _player: CharacterBody3D
var _start_at: Vector3
var _slowest := 1.0                    ## la velocità più bassa del gioco nell'ultima attesa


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
	_player.shield_time = 0.0
	_start_at = _player.global_position
	await _normal_blow()
	await _two_at_once()
	await _heavy_blow()
	await _from_behind()
	await _breaks_the_chain()
	await _back_on_his_feet()
	await _what_holds()
	await _cure()
	await _against_a_wall()
	await _really_from_them()
	await _trail_on_the_bar()
	print("STRUCK ok" if _fails == 0 else "STRUCK %d errori" % _fails)
	quit(0 if _fails == 0 else 1)


## Un colpo normale si vede e si sente, ma non lo sposta.
func _normal_blow() -> void:
	await _rest()
	var before := _player.global_position
	_hit(0.12, Vector3(0.0, 0.0, -1.2), false)
	var number := _number()
	_check(number != null and number.text == "−%d" % roundi(_player.health.max_health * 0.12), "il numero dice quanto ha tolto (%s)" % (number.text if number else "niente"))
	_check(number and number.modulate.r > 0.9 and number.modulate.g < 0.6, "è rosso")
	await _frames(20)
	_check(_slowest < 0.2, "il tempo si ferma un attimo")
	_check(_gone(before) < 0.05, "e resta dov'è (%.2f m)" % _gone(before))
	await _rest()
	_hit(0.02, Vector3(0.0, 0.0, -1.2), false)
	await _frames(6)
	_check(_slowest > 0.9, "un graffio non ferma il tempo")


## Due colpi nello stesso istante: il numero di prima fa posto, non si coprono.
func _two_at_once() -> void:
	await _rest()
	_hit(0.12, Vector3(0.0, 0.0, -1.2), true)
	var first := _number()
	_hit(0.1, Vector3(1.2, 0.0, 0.0), true)
	var second := _number()
	await _frames(15)
	_check(first != second and first.offset.y - second.offset.y >= second.font_size, "due colpi insieme: i numeri stanno uno sopra l'altro (%.0f e %.0f)" % [first.offset.y, second.offset.y])


## Uno pesante lo fa scivolare via da chi l'ha dato, con le gambe che frenano.
func _heavy_blow() -> void:
	for side: Vector3 in [Vector3(0.0, 0.0, -1.2), Vector3(1.2, 0.0, 0.0)]:
		await _rest()
		_player.visual.rotation.y = atan2(-side.x, -side.z)
		var before := _player.global_position
		_hit(0.12, side, true)
		await _frames(2)
		_check(_player.model._tree["parameters/reel/active"] and _clip() == &"body/reel", "preso da davanti: barcolla all'indietro")
		await _frames(30)
		var way := (_player.global_position - before) * Vector3(1.0, 0.0, 1.0)
		_check(way.length() > 0.85 and way.length() < 1.5 and way.normalized().dot(-side.normalized()) > 0.98, "e scivola via da lui di %.2f m" % way.length())
	await _rest()
	var from := _player.global_position
	_hit(0.4, Vector3(0.0, 0.0, -1.2), true)
	await _frames(32)
	_check(_gone(from) > 1.25 and _gone(from) < 1.55, "un colpo fortissimo lo sposta di più: %.2f m" % _gone(from))


func _from_behind() -> void:
	await _rest()
	_player.visual.rotation.y = 0.0        # guarda −Z
	var before := _player.global_position
	_hit(0.12, Vector3(0.0, 0.0, 1.2), true)
	await _frames(2)
	_check(_clip() == &"body/reel_on", "preso da dietro: inciampa in avanti")
	await _frames(30)
	_check(_player.global_position.z < before.z - 0.8, "e va avanti")


## A metà della catena: il colpo in corso si perde e si riparte dal primo. Un colpo normale non la tocca.
func _breaks_the_chain() -> void:
	for heavy: bool in [false, true]:
		await _rest()
		var dummy := await _dummy()
		var foe: Node = dummy.get_node("Health")
		foe.max_health = 100000.0
		foe.reset()
		_player.hold_item(load(SWORD))
		_player.set_enemy_target(foe, true)
		_player.attacking = true
		for i in 200:                      # un colpo a segno, e il secondo è partito
			await physics_frame
			if foe.health < foe.max_health:
				break
		await _frames(26)
		var had: float = foe.health
		_check(_player.runes.streak == 1 and _player._busy, "in mezzo alla catena")
		_player.attacking = false
		_hit(0.12, Vector3(0.0, 0.0, -1.2), heavy)
		await _frames(4)
		_check(_player.runes.streak == (0 if heavy else 1), "colpo %s: la catena %s" % (["pesante", "riparte da capo"] if heavy else ["normale", "continua"]))
		await _frames(50)
		_check((foe.health == had) == heavy, "il suo colpo %s" % ("non arriva più" if heavy else "arriva lo stesso"))
		_player.hold_item(null)
		dummy.queue_free()
		await _frames(5)


## Quanto tarda a tornare padrone di sé: la schivata quasi subito, il resto appena finito di scivolare.
func _back_on_his_feet() -> void:
	await _rest()
	_hit(0.12, Vector3(0.0, 0.0, -1.2), true)
	await _frames(2)
	_player.dodge()                        # chiesta troppo presto: parte appena può
	var waited := 2
	while _player._dodge_left <= 0.0 and waited < 60:
		await physics_frame
		waited += 1
	_check(waited < 24, "la schivata lo rimette in piedi dopo %.2f s" % (waited / 60.0))
	await _rest()
	_hit(0.12, Vector3(0.0, 0.0, -1.2), true)
	waited = 0
	while not _player.is_free() and waited < 90:
		await physics_frame
		waited += 1
	_check(waited > 10 and waited < 30, "e può fare tutto dopo %.2f s" % (waited / 60.0))
	Input.action_press(&"move_right")
	var at := _player.global_position
	await _frames(12)
	Input.action_release(&"move_right")
	_check(_player.global_position.x > at.x + 0.2 and not _player.model._reeling, "se cammina il barcollo si lascia a metà")


## Cosa lo tiene in piedi.
func _what_holds() -> void:
	await _rest()
	_player.stats.add_buff(&"galdr_stoneskin", "Pelle di pietra", null, [] as Array[StatModifier], 20.0)
	var before := _player.global_position
	_hit(0.12, Vector3(0.0, 0.0, -1.2), true)
	await _frames(25)
	_check(_gone(before) < 0.05, "dentro Pelle di pietra non si sposta")
	_player.stats.remove_buff(&"galdr_stoneskin")

	await _rest()
	var dummy := await _dummy()
	var foe: Node = dummy.get_node("Health")
	foe.max_health = 100000.0
	foe.reset()
	_player.hold_item(load(SWORD))
	_player.set_enemy_target(foe, true)
	var spin: Resource = load("res://data/moves/move_spin.tres")
	_player.use_move(spin)
	for i in 60:
		await physics_frame
		if _player._move and _player._busy:
			break
	await _frames(4)
	_check(_player._move == spin, "è a metà del Giro")
	before = _player.global_position
	_hit(0.12, Vector3(0.0, 0.0, -1.2), true)
	await _frames(40)
	_check(foe.health < foe.max_health, "un colpo pesante non gli spezza una mossa")
	_player.hold_item(null)
	dummy.queue_free()
	await _frames(5)


## Una cura si finisce sempre: la spinta lo porta via con la benda in mano.
func _cure() -> void:
	await _rest()
	var done := [false]
	_player.play_action(_player.EAT, func() -> void: done[0] = true, false, true)
	await _frames(10)
	var before := _player.global_position
	_hit(0.12, Vector3(0.0, 0.0, -1.2), true)
	await _frames(30)
	_check(_gone(before) > 0.8, "mentre si cura lo sposta (%.2f m)" % _gone(before))
	await _frames(90)
	_check(done[0], "ma la cura arriva lo stesso")


func _against_a_wall() -> void:
	await _rest()
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(0.4, 4.0, 6.0)
	wall.add_child(shape)
	_main.map.add_child(wall)
	wall.global_position = _player.global_position + Vector3.RIGHT * 1.0
	await _frames(3)
	_hit(0.4, Vector3(-1.2, 0.0, 0.0), true)
	await _frames(40)
	_check(_player.global_position.x < wall.global_position.x, "contro un muro si ferma")
	_check(_player.is_free(), "e torna libero lo stesso")
	wall.queue_free()
	await _frames(5)


## Dai nemici veri: il tuffo del lupo lo sposta, il morso no; la freccia non lo sposta anche se è annunciata.
func _really_from_them() -> void:
	for one: Array in [["wolf", 3.8, &"leap", true], ["wolf", 1.2, &"bite", false], ["archer", 6.0, &"shot", false], ["bear", 1.6, &"slam", true]]:
		await _rest()
		var foe := await _foe(one[0], one[1], one[2])
		var before := _player.global_position
		var health: float = _player.health.health
		for i in 200:
			await physics_frame
			if _player.health.health < health:
				break
		_check(_player.health.health < health, "%s, %s: lo prende" % [one[0], one[2]])
		_check(_player.health.heavy == one[3], "%s: colpo %s" % [one[2], "pesante" if one[3] else "normale"])
		foe.hold(5.0)
		await _frames(25)
		_check((_gone(before) > 0.6) == one[3], "%s: %.2f m" % [one[2], _gone(before)])
		foe.free()
	await _rest()                          # anche quello che lascia chi muore: il cerchio di brina
	var frost := await _foe("draugr_frost", 1.4, &"punches")
	frost.hold(5.0)
	var stood := _player.global_position
	var whole: float = _player.health.health
	frost.health.damage(99999.0, stood)
	for i in 120:
		await physics_frame
		if _player.health.health < whole:
			break
	await _frames(25)
	_check(_player.health.heavy and _gone(stood) > 0.6, "scoppio di brina: %.2f m" % _gone(stood))
	frost.free()


## Sulla barra della vita quella persa resta un attimo e poi rincorre la punta; due colpi di fila fanno una scia sola.
func _trail_on_the_bar() -> void:
	await _rest()
	var bar: Control = _main.find_children("*", "Control", true, false).filter(func(c: Node) -> bool: return c.get_script() and String(c.get_script().resource_path).ends_with("hud/vitals.gd"))[0]
	_hit(0.2, Vector3(0.0, 0.0, -1.2), false)
	await _frames(10)
	_hit(0.1, Vector3(0.0, 0.0, -1.2), false)
	await _frames(6)
	_check(is_equal_approx(bar._ghost, 1.0) and absf(bar._now - 0.7) < 0.02, "la parte persa resta accesa (%.2f, vita %.2f)" % [bar._ghost, bar._now])
	await _frames(80)
	_check(is_equal_approx(bar._ghost, bar._now), "poi raggiunge la vita")
	_player.health.reset()
	await _frames(2)
	_check(is_equal_approx(bar._ghost, 1.0), "una cura non lascia scie")
	var most: float = _player.health.max_health
	_player.health.max_health = most * 1.3
	_player.health.health_changed.emit(_player.health.health, _player.health.max_health)
	_check(bar._now < 0.8 and is_equal_approx(bar._ghost, bar._now), "nemmeno un vestito che alza il massimo")
	_player.health.max_health = most
	_player.health.reset()


# --- aiuti ----------------------------------------------------------------

## Un colpo che toglie `share` della vita, da `side` (dal PG).
func _hit(share: float, side: Vector3, heavy: bool) -> void:
	var health: Node = _player.health
	_slowest = 1.0
	health.damage(health.defense + health.max_health * share / (1.0 - minf(health.damage_reduction, health.MAX_REDUCTION)), _player.global_position + side, null, heavy)


func _number() -> Label3D:
	var all := _player.get_children().filter(func(n: Node) -> bool: return n is DamageNumber and not n.is_queued_for_deletion())
	return all.back() if all else null


func _clip() -> StringName:
	return (_player.model._tree.tree_root as AnimationNodeBlendTree).get_node(&"reel_clip").animation


func _gone(from: Vector3) -> float:
	return ((_player.global_position - from) * Vector3(1.0, 0.0, 1.0)).length()


## Di nuovo al suo posto, in piedi, sano.
func _rest() -> void:
	for i in 300:
		if _player.is_free():
			break
		await physics_frame
	await _frames(45)
	_player.health.reset()
	for one: Node in _main.find_children("*", "CharacterBody3D", true, false):
		if one.has_method(&"overreach"):   # i lupi della base verrebbero a vedere, e uno dietro al PG ferma la spinta
			one.free()
	_player.global_position = _start_at
	_player.velocity = Vector3.ZERO
	_player._vigor = float(_player.VIGOR)
	_player._dodge_wait = 0.0
	_player.runes.streak = 0
	await _frames(5)


func _dummy() -> Node3D:
	var dummy: Node3D = load("res://game/world/dummy/training_dummy.tscn").instantiate()
	_main.map.add_child(dummy)
	dummy.global_position = _player.global_position + Vector3(0.0, 0.0, -1.2)
	await _frames(4)
	return dummy


## Un nemico solo davanti al PG a `away` metri, con quella mossa sola, all'inizio del suo colpo.
func _foe(id: String, away: float, move: StringName) -> Node3D:
	var foe: Node3D = load("res://game/world/enemies/%s.tscn" % id).instantiate()
	foe.data = foe.data.duplicate()
	foe.data.moves = foe.data.moves.duplicate()    # `duplicate()` lascia l'elenco in comune con gli altri nemici uguali
	foe.data.moves.assign(foe.data.moves.filter(func(m: Resource) -> bool: return m.id == move))
	_main.map.add_child(foe)
	for k in 16:                           # il focolare è lì accanto: da una parte senza niente in mezzo, né dietro al PG
		var way := Vector3(0.0, 0.0, 1.0).rotated(Vector3.UP, k * TAU / 16.0)
		foe.global_position = _player.global_position - way * away
		await physics_frame
		foe._player = _player
		if foe.sees_prey() and not foe.test_move(foe.global_transform, way * away * 0.7) and not _player.test_move(_player.global_transform, way * 1.6):
			break
	foe.home = foe.global_position
	foe.look_at(foe.global_position - (_player.global_position - foe.global_position) * Vector3(1.0, 0.0, 1.0))
	foe.hunt()
	foe._moves._ready_at.clear()           # la prima mossa pesante aspetterebbe un poco
	for i in 600:
		await physics_frame
		if foe.blow_left() < INF:
			break
	return foe


func _frames(n: int) -> void:
	for i in n:
		await physics_frame
		_slowest = minf(_slowest, Engine.time_scale)


func _check(ok: bool, what: String) -> void:
	print(("  ok  " if ok else "  NO  ") + what)
	if not ok:
		_fails += 1
