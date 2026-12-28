extends SceneTree
## Prova headless dello Scarno (docs/dungeon.md → «Le figure delle cripte»): i due aspetti, ogni mossa all'impatto della sua clip, i
## tre salti di fila coi piedi a terra al momento giusto, lo scarto dalla parte in cui va, il tuffo che scivola, senza fiato quando si
## sfianca o lo si schiva, l'urlo a metà vita, chi beve. Uso: timeout 120 godot --headless --path . --fixed-fps 60
## --script tools/godot/test_gaunt.gd      Riga finale `GAUNT ok`.

const SCENE := "res://game/world/enemies/gaunt.tscn"
const DEAD := {leaps = "orm", drinks = "snorri"}
## Gli stessi di IMPACT e AGAIN in tools/sculpt/gaunt_clips.py: secondi dell'impatto nelle clip, e fra un colpo e l'altro.
const IMPACT := {rake = 0.42, bite = 0.56, leap = 1.05, leaps = 1.05, pounce = 0.95, inhale = 1.20, frenzy = 0.42}
const AGAIN := {rake = 0.38, frenzy = 0.30, leaps = 1.10}

var _bad := 0
var _player: CharacterBody3D
var _enemies: Node


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print("ok   " if ok else "NO   ", what)
	if not ok:
		_bad += 1


func _run() -> void:
	var save_game: Node = root.get_node("SaveGame")
	save_game.path = "user://test_gaunt/character.json"
	save_game.enabled = false
	change_scene_to_file("res://game/main/main.tscn")
	while current_scene == null:
		await process_frame
	_player = current_scene.get_node("Player")
	while _player.process_mode == Node.PROCESS_MODE_DISABLED:
		await process_frame
	_enemies = current_scene.map.get_node("Enemies")
	for enemy in _enemies.get_children():
		enemy.free()
	_player.shield(INF)
	await _looks()
	await _leaps()
	await _hop()
	await _pounce()
	await _spent()
	await _drinks()
	await _fury()
	await _falls()
	print("GAUNT ok" if _bad == 0 else "GAUNT NO: %d" % _bad)
	quit(1 if _bad else 0)


## Come lo prepara CryptDead, coi numeri di un anello.
func _spawn(way: String, look := 0, away := 4.0) -> Node3D:
	var maker = load("res://game/world/crypt/crypt_dead.gd").new()
	maker.who = load("res://data/crypts/dead/dead_%s.tres" % DEAD[way])
	maker.data = load("res://data/crypts/crypt_%s.tres" % ["easy", "medium", "hard"][look])
	var foe: Node3D = load(SCENE).instantiate()
	foe.data = maker._numbers(foe.data, 0)
	foe.look = maker.data.look
	foe.dress(maker.who)
	foe.get_node(^"Model").scale = Vector3.ONE * maker.SIZE * foe.size
	maker.free()
	_enemies.add_child(foe)
	foe.global_position = _player.global_position + Vector3(0.0, 0.0, -away)
	foe.home = foe.global_position
	await _frames(3)
	return foe


func _looks() -> void:
	for way: String in DEAD:
		for look in 3:
			var foe := await _spawn(way, look)
			var eyes: StandardMaterial3D = foe._lit.body
			var part := func(what: String) -> bool: return foe._model.find_child(what, true, false).visible
			_check(part.call("Hair") == (way == "leaps") and part.call("RootsBody") == (look == 0) and part.call("IceBody") == (look == 2), "%s, terra %d: capelli %s, radici %s, ghiaccio %s" % [way, look, part.call("Hair"), part.call("RootsBody"), part.call("IceBody")])
			_check((eyes.emission.r > eyes.emission.g * 5.0) == (way == "drinks") and (eyes.emission_texture == foe.VEINS) == (way == "drinks"), "  %s" % ("vene accese" if way == "drinks" else "occhi della terra"))
			if look == 0:
				for move in foe.data.moves:
					var id := String(move.id)
					if id == "hop":
						continue
					_check(absf(IMPACT[id] - move.windup) < 0.001 and foe._anim.has_animation(move.clip_name) and (move.count == 1 or absf(AGAIN[id] - move.every) < 0.001), "  %s: colpo a %.2f s%s" % [id, move.windup, ", poi ogni %.2f" % move.every if move.count > 1 else ""])
			foe.free()
	_sweep()


## Prepara solo questa mossa.
func _only(foe: Node3D, id: StringName) -> void:
	for move in foe._moves._moves:
		foe._moves._ready_at[move] = 0.0 if move.id == id else INF


## Gliela fa fare; vero quando è partita.
func _make(foe: Node3D, id: StringName) -> bool:
	for i in 60 * 6:
		_only(foe, id)
		foe._cooldown = 0.0
		await physics_frame
		if foe._moves.current and foe._moves.current.id == id:
			return true
	return false


func _leaps() -> void:
	for id: StringName in [&"leap", &"leaps"]:
		var foe := await _spawn("leaps", 0, 7.0)
		if id == &"leaps":
			foe._moves.phase = 2
		foe.wake(true)
		_check(await _make(foe, id), "%s: parte" % id)
		var landed := []
		var up := 0.0
		var worst := 0.0
		var before: bool = false
		while foe._moves.current and foe._moves.current.id == id and landed.size() < 4:
			await physics_frame
			up = maxf(up, foe._model.position.y)
			if before and not foe._aloft:
				landed.append(foe._anim.current_animation_position)
				worst = maxf(worst, absf(foe._anim.current_animation_position - 1.05 - 1.1 * (landed.size() - 1)))
				_player.global_position = foe.global_position + Vector3(0.0, 0.1, 5.0)
			before = foe._aloft
		_check(landed.size() == (3 if id == &"leaps" else 1) and up > 1.5, "  %d atterraggi, alto %.1f m" % [landed.size(), up])
		_check(worst < 0.07, "  tocca terra col corpo che cade (al più %.0f ms)" % (worst * 1000.0))
		foe.free()
		_sweep()


func _hop() -> void:
	for turned in 6:
		var foe := await _spawn("leaps", 1, 2.0)
		foe.wake(true)
		var hop: Resource = foe.data.moves.filter(func(m: Resource) -> bool: return m.id == &"hop")[0]
		await _frames(10)
		foe._moves.start(hop)
		foe._set_state(foe.State.ATTACK)
		var from: Vector3 = foe.global_position
		for i in 40:
			await physics_frame
			if foe._moves._dash_left > 0.0:
				break
		var clip := String(foe._anim.current_animation)
		await _frames(24)
		var way: float = foe.global_basis.x.dot(foe.global_position - from)
		if turned == 0:
			_check(absf(way) > 1.6, "scarto: di %.1f m" % absf(way))
		if clip.trim_prefix("twins/") != ("hop_l" if way > 0.0 else "hop_r"):
			_check(false, "  va da una parte (%.1f) e salta dall'altra (%s)" % [way, clip])
		foe.free()
	_sweep()


func _pounce() -> void:
	var foe := await _spawn("drinks", 0, 6.0)
	foe.wake(true)
	_check(await _make(foe, &"pounce"), "tuffo: parte")
	while foe._moves._dash_left <= 0.0:
		await physics_frame
	var from: Vector3 = foe.global_position
	_player.global_position += foe.global_basis.x * 4.0       # si è tolto dalla strada
	_check(foe._anim.current_animation == &"pounce_run", "  si lancia")
	while foe._moves._dash_left > 0.0:
		await physics_frame
	var ran := _flat(foe.global_position - from)
	await physics_frame
	_check(foe._anim.current_animation == &"skid" and ran > 4.0, "  corre %.1f m, poi pianta le mani" % ran)
	var stopped: Vector3 = foe.global_position
	await _frames(30)
	_check(_flat(foe.global_position - stopped) > 0.1, "  e scivola ancora %.2f m" % _flat(foe.global_position - stopped))
	foe.free()
	_sweep()


## Schivato durante la raffica: i colpi che restano non partono, e non li mima.
func _spent() -> void:
	var foe := await _spawn("drinks", 0, 1.6)
	foe._moves.phase = 2
	foe.wake(true)
	_check(await _make(foe, &"frenzy"), "raffica: parte")
	while not foe._moves.has_hit():
		await physics_frame
	foe.overreach()
	await physics_frame
	_check(foe._anim.current_animation == &"frenzy" and foe._anim.current_animation_position >= foe.SPENT[&"frenzy"] and foe._moves._strikes.is_empty() and foe._open_left > 1.5, "  schivato: senza fiato da subito, scoperto %.1f s" % foe._open_left)
	foe.free()
	foe = await _spawn("leaps", 0, 1.6)
	foe._moves.phase = 2
	foe.wake(true)
	await _make(foe, &"frenzy")
	var hits := 0
	var last := 0.0
	while not foe._moves.is_open():
		var left: int = foe._moves._strikes.size()
		await physics_frame
		if foe._moves.current == null:
			break
		if foe._moves._strikes.size() < left or (left == 0 and foe._moves.has_hit() and hits == 0):
			hits += 1
			last = foe._anim.current_animation_position
	_check(absf(last - 1.32) < 0.08, "  da sola: l'ultimo colpo cade a %.2f s della clip" % last)
	_check(foe._moves._open_until - foe._moves._time > 1.4, "  poi resta scoperto %.1f s" % (foe._moves._open_until - foe._moves._time))
	foe.free()
	_sweep()


func _drinks() -> void:
	var foe := await _spawn("drinks", 0, 1.6)
	foe._lit.body.emission_energy_multiplier = foe.EYES
	foe.drank(_player.global_position)
	await process_frame
	_check(foe._lit.body.emission_energy_multiplier > foe.EYES + 1.0, "beve: le vene avvampano (%.1f)" % foe._lit.body.emission_energy_multiplier)
	foe.wake(true)
	_check(await _make(foe, &"inhale"), "aspira: parte")
	var cone := 0.0
	while foe._moves.current and not foe._moves.has_hit():
		await physics_frame
		cone += 1.0 / 60.0
	_check(cone > 0.9, "  dopo %.2f s di avviso" % cone)
	foe.free()
	_sweep()


func _fury() -> void:
	var foe := await _spawn("leaps", 2, 3.0)
	foe.wake(true)
	await _frames(20)
	foe.health.damage(foe.health.max_health * 0.55, _player.global_position)
	var screamed := false
	for i in 60 * 5:
		await physics_frame
		if foe._anim.current_animation == &"moves/fury":
			screamed = true
			break
	_check(screamed and foe._moves.phase == 2, "a metà vita urla")
	await _frames(170)
	_check(foe._lit.body.emission_energy_multiplier > foe.EYES + 1.0, "  e gli occhi restano più accesi (%.1f)" % foe._lit.body.emission_energy_multiplier)
	var seen := {}
	for i in 60 * 25:
		if i % 150 == 0 and not foe._moves.current:
			_player.global_position = foe.global_position + foe.global_basis.z * (2.0 if i % 300 == 0 else 6.0) + Vector3.UP * 0.1
		await physics_frame
		if foe._moves.current:
			seen[foe._moves.current.id] = true
	_check(seen.has(&"frenzy") and seen.has(&"leaps") and not seen.has(&"leap"), "  da lì si sfianca: %s" % ", ".join(seen.keys()))
	foe.free()
	_sweep()


func _falls() -> void:
	var foe := await _spawn("drinks", 1)
	foe.wake(true)
	await _frames(30)
	foe.health.damage(1.0e6, foe.global_position - foe.global_basis.z)
	await _frames(5)
	_check(foe._anim.current_animation == &"death", "cade")
	await _frames(260)
	_check(foe.has_node(^"Remains"), "e di lui resta il mucchietto")
	foe.free()


func _flat(v: Vector3) -> float:
	return Vector2(v.x, v.z).length()


func _sweep() -> void:
	for n in _enemies.get_children():
		n.free()


func _frames(count: int) -> void:
	for i in count:
		await physics_frame
