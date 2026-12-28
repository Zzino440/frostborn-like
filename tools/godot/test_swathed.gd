extends SceneTree
## Prova headless del Veglio (docs/dungeon.md → «Le figure delle cripte»): i due aspetti, ogni mossa all'impatto della sua clip, la benda
## che parte prima del colpo e resta attorno alle gambe di chi prende, lo strattone dalla parte in cui va, la corsa col fuoco dietro, le
## bende che si strappano a metà vita, la verga posata accanto alla bara. Uso: timeout 120 godot --headless --path . --fixed-fps 60
## --script tools/godot/test_swathed.gd      Riga finale `SWATHED ok`.

const SCENE := "res://game/world/enemies/swathed.tscn"
const DEAD := {calls = "thordis", tolls = "hrolf", embers = "brand", ash = "asgerd"}
## Gli stessi di IMPACT e AGAIN in tools/sculpt/swathed_clips.py: secondi dell'impatto nelle clip, e fra un colpo e l'altro.
const IMPACT := {jab = 0.52, lash = 1.0, crack = 1.05, toll = 1.0, tolls = 1.0, call = 1.40, wail = 1.10, palms = 0.48, fling = 1.15, ash = 1.10, rush = 0.95, pyre = 1.0}
const AGAIN := {jab = 0.46, tolls = 0.75, palms = 0.42, fling = 0.55}

var _bad := 0
var _player: CharacterBody3D
var _enemies: Node
var _spot := Vector3.ZERO              ## dove sta il PG: ogni prova ricomincia da lì


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print("ok   " if ok else "NO   ", what)
	if not ok:
		_bad += 1


func _run() -> void:
	var save_game: Node = root.get_node("SaveGame")
	save_game.path = "user://test_swathed/character.json"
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
	_spot = _player.global_position + Vector3(0.0, 0.2, 7.0)       # ci si sveglia davanti alla porta di casa: qualche passo più in là
	_player.health.max_health = 1.0e6
	_player.health.reset()
	await _looks()
	await _band()
	await _drag()
	await _rush()
	await _tolls()
	await _fury()
	await _coffin()
	await _falls()
	print("SWATHED ok" if _bad == 0 else "SWATHED NO: %d" % _bad)
	quit(1 if _bad else 0)


## Come lo prepara CryptDead, coi numeri di un anello.
func _spawn(way: String, look := 0, away := 4.0) -> Node3D:
	_player.global_position = _spot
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
	for turn in 8:                                             # nella base ci sono il recinto e la casetta: da una parte con la strada libera
		var back := (Vector3.FORWARD * away).rotated(Vector3.UP, turn * TAU / 8.0)
		foe.global_position = foe.on_ground(_player.global_position + back)
		if foe.free_at(foe.global_position) and not foe.blocked(-back * 1.7):
			break
	foe.home = foe.global_position
	await _frames(3)
	return foe


func _looks() -> void:
	for way: String in DEAD:
		for look in 3:
			var foe := await _spawn(way, look)
			var burns := way in ["embers", "ash"]
			var part := func(what: String) -> bool: return foe._part(what).visible
			_check(part.call("Hood") != burns and part.call("Staff") != burns and part.call("RootsBody") == (look == 0 and not burns) and part.call("IceBody") == (look == 2 and not burns),
				"%s, terra %d: cappuccio %s, verga %s, radici %s, ghiaccio %s" % [way, look, part.call("Hood"), part.call("Staff"), part.call("RootsBody"), part.call("IceBody")])
			_check((foe._lit.body.emission_texture == foe.EMBERS) == burns and foe._fires.size() == (2 if burns else 0), "  %s" % ("le mani ardono" if burns else "niente fuoco"))
			_check(foe._anim.has_animation(foe.clip_idle) and foe._anim.has_animation(foe.clip_run) and foe._anim.has_animation(foe.clip_dead) and String(foe.clip_idle).begins_with("e_") == burns, "  si muove con le sue clip")
			if look == 0:
				for move in foe.data.moves:
					var id := String(move.id)
					if id == "drag":
						continue
					_check(absf(IMPACT[id] - move.windup) < 0.001 and foe._anim.has_animation(move.clip_name) and (move.count == 1 or id == "call" or absf(AGAIN[id] - move.every) < 0.001), "  %s: colpo a %.2f s%s" % [id, move.windup, ", poi ogni %.2f" % move.every if move.count > 1 and id != "call" else ""])
			foe.free()
	_sweep()


## Gliela fa fare; vero quando è partita.
func _make(foe: Node3D, id: StringName) -> bool:
	for i in 60 * 6:
		for move in foe._moves._moves:
			foe._moves._ready_at[move] = 0.0 if move.id == id else INF
		foe._cooldown = 0.0
		await physics_frame
		if foe._moves.current and foe._moves.current.id == id:
			return true
	return false


func _bands() -> Array:
	return current_scene.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n is MeshInstance3D and n.get_script() == load("res://game/world/enemies/linen_band.gd") and not n.is_queued_for_deletion())


func _band() -> void:
	for id: StringName in [&"lash", &"crack"]:
		var foe := await _spawn("calls" if id == &"lash" else "tolls", 0, 3.5)
		_player.shield(INF if id == &"crack" else 0.0)
		foe.wake(true)
		_check(await _make(foe, id), "%s: parte" % id)
		var before := _bands().size()
		var whole: float = _player.health.health
		var shown := -1.0
		while foe._moves.current and not foe._moves.has_hit():
			await physics_frame
			if shown < 0.0 and _bands().size() > before:
				shown = foe.blow_left()
		_check(shown > 0.2 and shown < 0.5, "  la benda esce %.2f s prima" % shown)
		if id == &"lash":
			await _frames(3)
			_check(_player.health.health < whole and _bands().size() == 2, "  prende il PG (%.0f) e gli resta addosso (%d bende)" % [_player.health.health - whole, _bands().size()])
			_player.health.reset()
			await _frames(60 * 4)
			_check(_bands().is_empty(), "  poi si scioglie")
		await _frames(40)
		foe.free()
		_sweep()
	_player.shield(INF)


func _drag() -> void:
	for way: String in ["calls", "embers"]:
		var went := []
		for turned in 5:
			var foe := await _spawn(way, 1, 2.0)
			foe.wake(true)
			var drag: Resource = foe.data.moves.filter(func(m: Resource) -> bool: return m.id == &"drag")[0]
			await _frames(10)
			foe._moves.start(drag)
			foe._set_state(foe.State.ATTACK)
			var from: Vector3 = foe.global_position
			for i in 40:
				await physics_frame
				if foe._moves._dash_left > 0.0:
					break
			var clip := String(foe._anim.current_animation).trim_prefix("twins/").trim_prefix("e_")
			await _frames(30)
			var side: float = foe.global_basis.x.dot(foe.global_position - from)
			went.append(side)
			if clip != ("drag_l" if side > 0.0 else "drag_r"):
				_check(false, "  va da una parte (%.1f) e si fa tirare dall'altra (%s)" % [side, clip])
			foe.free()
		_check(went.all(func(m: float) -> bool: return absf(m) > 2.4), "strattone di %s: %s m" % [DEAD[way], ", ".join(went.map(func(m: float) -> String: return "%.1f" % m))])
	_sweep()


func _rush() -> void:
	var foe := await _spawn("embers", 2, 6.0)
	foe.wake(true)
	_check(await _make(foe, &"rush"), "corsa: parte")
	while foe._moves._time < IMPACT.rush - 0.2:
		await physics_frame
	_player.global_position += foe.global_basis.x * 4.0       # si toglie dalla strada
	while foe._moves._dash_left <= 0.0:
		await physics_frame
	var from: Vector3 = foe.global_position
	var burnt := 0
	while foe._moves._dash_left > 0.0:
		await physics_frame
		burnt = maxi(burnt, _enemies.find_children("*", "Blaze", true, false).size())
	var ran := _flat(foe.global_position - from)
	await physics_frame
	_check(foe._anim.current_animation == &"e_skid" and ran > 4.0 and burnt > 2, "  corre %.1f m, %d fiamme dietro, poi finisce con le mani a terra" % [ran, burnt])
	foe.free()
	_sweep()


func _tolls() -> void:
	var foe := await _spawn("tolls", 0, 3.0)
	foe._moves.phase = 2
	foe.wake(true)
	_check(await _make(foe, &"tolls"), "tre rintocchi: parte")
	var hits := []
	var left := 0
	while foe._moves.current and (left > 0 or not foe._moves.is_open()):
		var now: int = foe._moves._strikes.size()      # ognuno si aggiunge quando si annuncia e se ne va quando cade
		if now < left:
			hits.append(foe._anim.current_animation_position)
		left = now
		await physics_frame
	var late := 0.0
	for i in hits.size():
		late = maxf(late, absf(hits[i] - 1.0 - 0.75 * i))
	_check(hits.size() == 3 and late < 0.07, "  %d colpi, tutti con la verga a terra (al più %.0f ms)" % [hits.size(), late * 1000.0])
	foe.free()
	_sweep()


func _fury() -> void:
	for way: String in ["tolls", "ash"]:
		var foe := await _spawn(way, 2, 3.0)
		foe.wake(true)
		await _frames(20)
		_check(foe._part("Wraps").visible and foe._part("Coins").visible, "%s: petto bendato, monete sugli occhi" % DEAD[way])
		foe.health.damage(foe.health.max_health * 0.55, _player.global_position)
		var torn := 0
		var silver := 0
		for i in 60 * 5:
			await physics_frame
			torn = maxi(torn, _bands().size())
			silver = maxi(silver, _enemies.find_children("*", "Shard", true, false).size())
			if not foe._part("Wraps").visible and foe._held <= 0.0:
				break
		_check(foe._moves.phase == 2 and not foe._part("Wraps").visible and not foe._part("Coins").visible, "  a metà vita le strappa")
		_check(torn >= 5 and silver == 2, "  %d brandelli, %d monete" % [torn, silver])
		var seen := {}
		for i in 60 * 25:
			if i % 150 == 0 and not foe._moves.current:
				_player.global_position = foe.global_position + foe.global_basis.z * (2.0 if i % 300 == 0 else 5.0) + Vector3.UP * 0.1
			await physics_frame
			if foe._moves.current:
				seen[foe._moves.current.id] = true
		_check(seen.has(&"tolls" if way == "tolls" else &"pyre"), "  e ha una mossa in più: %s" % ", ".join(seen.keys()))
		foe.free()
		_sweep()


## Dorme con la verga posata lì accanto; la prende quando si alza. Chi arde dorme spento.
func _coffin() -> void:
	var foe := await _spawn("calls", 1)
	foe.set_physics_process(false)
	foe.bury()
	_check(not foe._part("Staff").visible and foe._laid.size() == 1 and foe._laid[0].global_position.distance_to(foe.global_position) < 2.0, "nella bara: la verga è posata accanto")
	foe.take_up()
	await _seconds(foe.take_up_lasts() + 0.2)
	_check(foe._part("Staff").visible and foe._laid.is_empty() and foe.clip_idle == &"idle", "  la chiama e l'ha in mano")
	foe.free()
	foe = await _spawn("ash", 1)
	foe.set_physics_process(false)
	foe.bury()
	await _seconds(0.4)
	_check(foe._fire < 0.05, "nella bara: le mani sono spente")
	foe.take_up()
	await _seconds(foe.take_up_lasts() + 0.2)
	_check(foe._fire > 0.4 and foe.clip_idle == &"e_idle", "  si accendono (%.2f)" % foe._fire)
	foe.free()
	_sweep()


func _falls() -> void:
	for way: String in ["calls", "embers"]:
		var foe := await _spawn(way, 1)
		foe.wake(true)
		await _frames(30)
		foe.health.damage(1.0e6, foe.global_position - foe.global_basis.z)
		await _frames(5)
		_check(foe._anim.current_animation == foe.clip_dead, "%s cade" % DEAD[way])
		await _frames(280)
		_check(foe.has_node(^"Remains") and (foe._fires.is_empty() or foe._fire < 0.05), "  e di lui resta il mucchietto")
		foe.free()
		_sweep()


func _flat(v: Vector3) -> float:
	return Vector2(v.x, v.z).length()


func _sweep() -> void:
	for n in _enemies.get_children():
		n.free()


func _frames(count: int) -> void:
	for i in count:
		await physics_frame


func _seconds(count: float) -> void:
	await create_timer(count, false).timeout
