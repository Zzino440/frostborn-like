extends SceneTree
## Prova headless dei Legati (docs/dungeon.md → «Le figure delle cripte»): i due aspetti, ogni mossa all'impatto della sua clip, la catena
## da un polso all'altro, le mosse in due (colpiscono insieme, e se se ne ferma uno si ferma anche l'altro), chi vola che non si tocca, chi
## resta solo che si porta dietro l'altro, lo usa, lo rimette in piedi, e la fine di tutti e due. Su un pavimento vuoto, coi numeri e le
## regole di CryptDead. Uso: timeout 200 godot --headless --path . --fixed-fps 60 --script tools/godot/test_bound.gd
## Riga finale `BOUND ok`.

const PAIRS := {brothers = "hadd_hake", sisters = "embla_ulfrun"}
## Gli stessi di IMPACT e AGAIN in tools/sculpt/bound_clips.py: secondi dell'impatto nelle clip, e fra un colpo e l'altro.
const IMPACT := {cuffs = 0.5, flog = 0.44, snap = 0.95, yank = 1.0, mow = 1.0, whirl = 1.2, flail = 1.1, slam = 1.15}
const AGAIN := {cuffs = 0.46, flog = 0.34}

## Dopo tutti gli altri, a fine fotogramma: quello che si vede davvero.
class Last extends Node:
	var tell := Callable()

	func _init(what: Callable) -> void:
		tell = what
		process_priority = 100

	func _process(_delta: float) -> void:
		tell.call()


var _bad := 0
var _world := Node3D.new()
var _player: CharacterBody3D
var _room: Node3D
var _dead: Node
var _a: Node3D                         ## il primo dei due…
var _b: Node3D                         ## …e l'altro


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print("ok   " if ok else "NO   ", what)
	if not ok:
		_bad += 1


func _run() -> void:
	var save_game: Node = root.get_node("SaveGame")
	save_game.path = "user://test_bound/character.json"
	save_game.enabled = false
	root.add_child(_world)
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(60.0, 1.0, 60.0)
	shape.position.y = -0.5
	ground.add_child(shape)
	_world.add_child(ground)
	_player = load("res://game/player/player.tscn").instantiate()
	_world.add_child(_player)
	var camera := Camera3D.new()
	camera.set_script(load("res://game/player/player_camera.gd"))
	camera.set(&"target", _player)
	_world.add_child(camera)
	await process_frame
	_player.health.max_health = 1.0e6
	_player.health.reset()
	await _looks()
	await _chain()
	await _snap()
	await _yank()
	await _mow()
	await _whirl()
	await _stopped()
	await _taking_turns()
	await _drags()
	await _flail()
	await _slam()
	await _rises()
	await _coffins()
	await _falls()
	print("BOUND ok" if _bad == 0 else "BOUND NO: %d" % _bad)
	quit(1 if _bad else 0)


## I due come li prepara la cripta, svegli, uno in `a` e l'altro in `b`; il PG in mezzo alla sala.
func _spawn(pair: String, look := 0, a := Vector3(-1.9, 0.0, 0.0), b := Vector3(1.9, 0.0, 0.0), awake := true) -> void:
	if _room:
		_room.free()
	_room = Node3D.new()
	_world.add_child(_room)
	_player.global_position = Vector3(0.0, 0.02, 20.0)            # i corpi nascono in mezzo alla sala: con lui lì lo sbalzerebbero via
	_player.shield(INF)
	_dead = load("res://game/world/crypt/crypt_dead.gd").new()
	_room.add_child(_dead)
	_dead.setup(load("res://data/crypts/dead/dead_%s.tres" % PAIRS[pair]), load("res://data/crypts/crypt_%s.tres" % ["easy", "medium", "hard"][look]), 1.0)
	_a = _dead.bodies[0]
	_b = _dead.bodies[1]
	for body: Node3D in [_a, _b]:
		body.visible = true
		body.add_to_group(&"targets")
		body.process_mode = Node.PROCESS_MODE_INHERIT
		body.global_position = a if body == _a else b
		body.home = body.global_position
		body.rotation.y = atan2(-body.position.x, -body.position.z)
	await _frames(2)
	_player.global_position = Vector3(0.0, 0.02, 0.0)
	_player.velocity = Vector3.ZERO
	if awake:
		_dead.start(0)
		_dead.start(1)


## Quella di chi comincia: solo lui, e solo questa. Vero quando è partita.
func _make(id: StringName) -> bool:
	for i in 60 * 5:
		for body: Node3D in [_a, _b]:
			for move in body._moves._moves:
				body._moves._ready_at[move] = 0.0 if move.id == id and body == _a else INF
		_a._cooldown = 0.0
		_a._sets = 0.1                             # l'hanno scelta, e si stanno mettendo a posto
		_a._next = id
		await physics_frame
		if _a._moves.current and _a._moves.current.id == id:
			return true
	return false


## Finché la mossa di `_a` dura: quante volte prende il PG, e se intanto l'altro ne comincia una sua.
func _through(each := Callable()) -> Dictionary:
	var out := {hits = 0, lost = 0.0, both = false, sweeps = 0.0}
	_player.shield(0.0)
	_player.health.reset()
	var was: float = _player.health.health
	while _a._moves.current:
		await physics_frame
		if not is_instance_valid(_a):
			break
		out.both = out.both or (is_instance_valid(_b) and _b._moves.current != null)
		if _player.health.health < was - 0.5:
			out.hits += 1
			out.lost += was - _player.health.health
		was = _player.health.health
		if each.is_valid():
			each.call()
	_player.shield(INF)
	return out


func _looks() -> void:
	for pair: String in PAIRS:
		for look in 3:
			await _spawn(pair, look, Vector3(-3.0, 0.0, 0.0), Vector3(3.0, 0.0, 0.0), false)
			var part := func(what: String) -> bool: return _a._part(what).visible and _b._part(what).visible
			_check(part.call("Shift") == (pair == "sisters") and part.call("Bare") == (pair == "brothers") and part.call("RootsBody") == (look == 0) and part.call("IceBody") == (look == 2),
				"%s, terra %d: camicia %s, radici %s, ghiaccio %s" % [pair, look, part.call("Shift"), part.call("RootsBody"), part.call("IceBody")])
			if look == 0:
				_check(_a._model.scale.x < 0.0 and _b._model.scale.x > 0.0, "  uno è lo specchio dell'altro")
				for move in _a.data.moves:
					var id := String(move.id)
					_check(absf(IMPACT[id] - move.windup) < 0.001 and _a._anim.has_animation(move.clip_name) and (move.count == 1 or absf(AGAIN[id] - move.every) < 0.001), "  %s: colpo a %.2f s%s" % [id, move.windup, ", poi ogni %.2f" % move.every if move.count > 1 else ""])


## La catena: un capo per polso, sul pavimento quando non tirano, mai più lunga di quella che è.
func _chain() -> void:
	await _spawn("brothers", 0, Vector3(-2.0, 0.0, -2.0), Vector3(2.0, 0.0, -2.0))
	var chain: Node3D = _a.chain
	var worst := {off = 0.0, long = 0.0, low = INF}
	await _frames(30)
	var last := Last.new(func() -> void:
		var long := 0.0
		for k in chain._now.size() - 1:
			long += chain._now[k].distance_to(chain._now[k + 1])
			worst.low = minf(worst.low, chain._now[k].y)
		worst.long = maxf(worst.long, long)
		worst.off = maxf(worst.off, maxf(chain.tip(0).distance_to(_a.wrist()), chain.tip(1).distance_to(_b.wrist()))))
	_room.add_child(last)
	await _frames(60 * 5)
	last.free()
	_check(chain == _b.chain and worst.off < 0.02, "la catena è una, da un polso all'altro (al più %.0f cm)" % (worst.off * 100.0))
	_check(worst.long < chain.LONG * 1.12 and worst.low > 0.0, "  lunga %.1f m, mai sotto il pavimento (%.2f)" % [worst.long, worst.low])
	_check(_a.global_position.distance_to(_b.global_position) < _a.SHORT + 0.5, "  e i due non si allontanano più di così (%.1f m)" % _a.global_position.distance_to(_b.global_position))


## Quando il colpo cade, tutti e due nel punto giusto della loro clip.
func _blow(id: StringName, mine: StringName, his: StringName, at: float) -> void:
	while _a._moves.current and not _a._moves.has_hit():
		await physics_frame
	var a: float = _a._anim.current_animation_position
	var b: float = _b._anim.current_animation_position
	_check(_a._anim.current_animation == mine and _b._anim.current_animation == his and absf(a - IMPACT[id]) < 0.06 and absf(b - at) < 0.06,
		"  colpiscono insieme: %s a %.2f s, %s a %.2f" % [_a._anim.current_animation, a, _b._anim.current_animation, b])


func _free_again(id: StringName) -> void:
	await _frames(100)
	_check(_a._pair == null and _b._with == null and _b._pair == null and not _a.chain.taut and _b.collision_layer != 0 and absf(_b.global_position.y) < 0.1, "  %s: poi sono liberi tutti e due" % id)


func _snap() -> void:
	await _spawn("brothers")
	_check(await _make(&"snap"), "lo strappo: parte")
	_player.shield(0.0)
	_player.health.reset()
	var whole: float = _player.health.health
	await _blow(&"snap", &"snap", &"snap", 0.95)
	await _frames(2)
	var chain: Node3D = _a.chain
	var bent := 0.0
	for k in chain._now.size():
		bent = maxf(bent, chain._now[k].distance_to(chain._now[0].lerp(chain._now[-1], k / float(chain._now.size() - 1))))
	_check(chain.taut and bent < 0.06, "  la catena è dritta (%.0f cm)" % (bent * 100.0))
	_check(_player.health.health < whole, "  prende chi ci sta in mezzo (%.0f)" % (whole - _player.health.health))
	_player.shield(INF)
	await _free_again(&"snap")


func _yank() -> void:
	await _spawn("brothers", 0, Vector3(-2.4, 0.0, 0.0), Vector3(2.4, 0.0, 0.0))
	_check(await _make(&"yank"), "il tiro: parte")
	var up := [0.0, 0.0]
	var solid := [false]
	var got: Dictionary = await _through(func() -> void:
		if _a._model.position.y > 0.3:
			up[1] += 1.0 / 60.0
			solid[0] = solid[0] or _a.collision_layer != 0
		up[0] = maxf(up[0], _a._model.position.y))
	_check(up[0] > 1.2 and not solid[0], "  vola alto %.1f m per %.2f s, e intanto non lo si tocca" % [up[0], up[1]])
	_check(got.hits == 1 and not got.both, "  gli piomba addosso una volta (%.0f)" % got.lost)
	_check(_a.collision_layer != 0, "  a terra torna a prenderle")
	await _free_again(&"yank")


func _mow() -> void:
	await _spawn("brothers", 0, Vector3(-1.9, 0.0, -4.0), Vector3(1.9, 0.0, -4.0))
	_check(await _make(&"mow"), "la falciata: parte")
	var from := [_a.global_position, _b.global_position]
	var ran := [false]
	var got: Dictionary = await _through(func() -> void: ran[0] = ran[0] or (_a._anim.current_animation == &"mow_run" and _b._anim.current_animation == &"mow_run"))
	var a := _flat(_a.global_position - from[0])
	var b := _flat(_b.global_position - from[1])
	_check(ran[0] and a > 2.5 and absf(a - b) < 0.6, "  corrono insieme (%.1f e %.1f m)" % [a, b])
	_check(got.hits == 1 and not got.both, "  e lo prende una volta sola (%.0f)" % got.lost)
	await _free_again(&"mow")
	await _spawn("brothers", 0, Vector3(-1.9, 0.0, -4.0), Vector3(1.9, 0.0, -4.0))
	await _make(&"mow")
	_player.global_position = Vector3(6.0, 0.02, 0.0)
	got = await _through()
	_check(got.hits == 0, "  di lato non prende")


func _whirl() -> void:
	await _spawn("sisters", 1, Vector3(0.0, 0.0, -2.2), Vector3(0.8, 0.0, -4.0))
	_check(await _make(&"whirl"), "il giro: parte")
	var centre: Vector3 = _a.global_position
	var far := [0.0]
	var turned := [0.0, _a.rotation.y]
	var solid := [false]
	var got: Dictionary = await _through(func() -> void:
		if _a._moves._sweep_left > 0.0:
			far[0] = maxf(far[0], _flat(_b.global_position - centre))
			turned[0] += absf(angle_difference(turned[1], _a.rotation.y))
			solid[0] = solid[0] or _b.collision_layer != 0
		turned[1] = _a.rotation.y)
	_check(turned[0] > TAU * 1.2 and absf(far[0] + _b.FEET - 4.6) < 0.3 and not solid[0], "  %.1f giri, i piedi arrivano a %.1f m e intanto non la si tocca" % [turned[0] / TAU, far[0] + _b.FEET])
	_check(got.hits == 1 and not got.both, "  lo prende una volta (%.0f)" % got.lost)
	await _free_again(&"whirl")


## Fermato uno, finisce anche per l'altro.
func _stopped() -> void:
	await _spawn("brothers")
	await _make(&"snap")
	await _frames(20)
	_b.hold(0.4)
	await _frames(3)
	_check(_a._moves.current == null and not _a.chain.taut, "fermato chi aiuta, la mossa finisce per tutti e due")
	await _frames(30)
	_check(_b._with == null and _b._pair == null, "  e chi aiutava è di nuovo libero")
	await _spawn("sisters", 0, Vector3(0.0, 0.0, -2.2), Vector3(0.8, 0.0, -4.0))
	await _make(&"whirl")
	while _a._moves.current and _a._moves._sweep_left <= 0.0:
		await physics_frame
	await _frames(20)
	_a._break_off()
	await _frames(3)
	_check(not _b._aloft and _b.collision_layer != 0, "fermato chi gira, l'altra ricade")
	await _frames(150)
	_check(_b._with == null and _b._anim.current_animation != &"flier", "  e si rialza")


## Mai un colpo di tutti e due insieme, e non sempre gli stessi: ognuno i suoi, e almeno due di quelli che fanno in due.
func _taking_turns() -> void:
	for pair: String in PAIRS:
		await _spawn(pair, 2, Vector3(-3.0, 0.0, -2.0), Vector3(3.0, 0.0, -2.0))
		var together := 0
		var seen := {}
		var still := 0.0
		for i in 60 * 60:
			if i % 200 == 0:
				_player.global_position = Vector3(2.0 if i % 400 else -2.0, 0.02, 1.0 if i % 600 else -3.0)
			await physics_frame
			var going := [_a, _b].filter(func(one: Node3D) -> bool: return one._moves.current != null and not one._moves.is_open())
			together += int(going.size() == 2)
			for one: Node3D in going:
				seen[one._moves.current.id] = true
			still += 1.0 / 60.0 if going.is_empty() else 0.0
		_check(together == 0, "%s, un minuto: mai due colpi insieme" % pair)
		var paired := seen.keys().filter(func(id: StringName) -> bool: return id in _a.TOGETHER)
		_check(paired.size() >= 2 and seen.size() > paired.size(), "  mosse viste: %s; %.0f s senza colpi" % [", ".join(seen.keys()), still])


## Cade uno: l'altro urla, e da lì se lo porta dietro.
func _fell(pair: String, look := 0) -> void:
	await _spawn(pair, look, Vector3(-2.0, 0.0, -2.5), Vector3(1.0, 0.0, -3.0))
	await _frames(20)
	_b.health.damage(1.0e6, _player.global_position)
	await _frames(100)


func _drags() -> void:
	await _spawn("brothers", 0, Vector3(-2.0, 0.0, -2.5), Vector3(1.0, 0.0, -3.0))
	await _frames(20)
	_b.health.damage(1.0e6, _player.global_position)
	await _frames(30)
	_check(_a._anim.current_animation == &"moves/fury" and _a._moves.phase == 2 and _b.state == _b.State.DEAD, "caduto uno, l'altro urla")
	await _frames(70)
	for body: Node3D in [_a, _b]:
		for move in body._moves._moves:
			body._moves._ready_at[move] = INF
	_player.global_position = Vector3(0.0, 0.02, 8.0)
	var from: Vector3 = _b.global_position
	var worst := 0.0
	var high := 0.0
	for i in 60 * 3:
		await physics_frame
		if i > 60:
			worst = maxf(worst, _flat(_b.wrist() - _a.wrist()))
		high = maxf(high, absf(_b.global_position.y))
	_check(_flat(_b.global_position - from) > 3.0 and worst < _a.LEASH + 0.7, "  se lo trascina dietro (%.1f m, la mano al più a %.1f)" % [_flat(_b.global_position - from), worst])
	_check(high < 0.05 and not _b.has_node(^"Remains"), "  steso a terra, senza sgretolarsi")


func _flail() -> void:
	await _fell("brothers")
	_check(await _make(&"flail"), "lo fa girare: parte")
	var high := [0.0]
	var got: Dictionary = await _through(func() -> void: high[0] = maxf(high[0], _b.bone_at(&"Chest").origin.y))
	_check(got.hits == 1 and high[0] > 0.7, "  il corpo a %.1f m da terra, lo prende una volta (%.0f)" % [high[0], got.lost])
	await _frames(30)
	_check(_b._anim.current_animation in [&"death", &""] and absf(_b.global_position.y) < 0.05, "  poi ricade")


func _slam() -> void:
	await _fell("sisters", 1)
	_check(await _make(&"slam"), "lo usa come un maglio: parte")
	var high := [0.0]
	var got: Dictionary = await _through(func() -> void: high[0] = maxf(high[0], _b.bone_at(&"Hips").origin.y))
	_check(high[0] > 2.4 and got.hits == 1, "  gli passa sopra la testa (%.1f m) e lo sbatte giù addosso al PG (%.0f)" % [high[0], got.lost])
	_check(absf(_b.global_position.y) < 0.05 and absf(_b.global_basis.y.y - 1.0) < 0.01, "  e lo lascia steso")


## Non è caduto anche lui in tempo: lo rimette in piedi, attaccato alla stessa catena.
func _rises() -> void:
	await _fell("brothers")
	var chain: Node3D = _a.chain
	var burnt: float = _a.health.max_health * 0.5
	for i in 60 * 9:
		await physics_frame
		if _dead.bodies[1] != _b:
			break
	_b = _dead.bodies[1]
	_check(_b.health.is_alive() and absf(_b.health.health - burnt) < 2.0 and _b.chain == chain and _b.twin == _a and _a.twin == _b, "dopo otto secondi è di nuovo in piedi, con metà vita e la stessa catena")
	_check(_a._moves.phase == 1 and chain.out == chain.LONG, "  e tornano a battersi in due")
	await _frames(20)
	_check(_b._anim.current_animation == &"revive", "  lo tira su")
	await _frames(60 * 3)
	_check(chain.tip(1).distance_to(_b.wrist()) < 0.12 and _b.state != _b.State.DEAD, "  e la catena è al suo polso")


## Nella bara: la catena passa sul bordo, e quando sono scesi tutti e due la strattonano.
func _coffins() -> void:
	await _spawn("sisters", 2, Vector3(-2.0, 0.0, -4.0), Vector3(2.0, 0.0, -4.0), false)
	for body: Node3D in [_a, _b]:
		body.rotation.y = 0.0
		body.set_physics_process(false)
		body.bury()
		body.visible = false
	await _seconds(1.0)
	var chain: Node3D = _a.chain
	var over := Array(chain._now).filter(func(p: Vector3) -> bool: return absf(p.y - 0.87) < 0.03).size()
	_check(over == 2 and chain._inside[0] > 0 and chain._inside[1] > 0, "nelle bare: la catena passa sui due bordi, dentro ne resta (%d e %d punti)" % [chain._inside[0], chain._inside[1]])
	for body: Node3D in [_a, _b]:
		body.visible = true
	_a.take_up()
	await _seconds(0.5)
	_check(_a.clip_idle == &"stand", "  il primo aspetta l'altro")
	_b.take_up()
	await _seconds(3.0)
	_check(_a.clip_idle == &"idle" and _b.clip_idle == &"idle" and chain.out == chain.LONG, "  poi si svegliano insieme, e la catena è fuori")
	for body: Node3D in [_a, _b]:
		body.set_physics_process(true)


func _falls() -> void:
	await _fell("brothers", 2)
	var fell := [false]
	_dead.fell.connect(func() -> void: fell[0] = true)
	_a.health.damage(1.0e6, _player.global_position)
	await _frames(5)
	_check(fell[0] and _a._anim.current_animation == _a.clip_dead, "caduto anche l'altro, è finita")
	await _frames(330)
	_check(_a.has_node(^"Remains") and _b.has_node(^"Remains"), "  e di tutti e due resta il mucchietto")
	_check(not _a.chain._ends[0].is_valid() and not _a.chain._ends[1].is_valid(), "  la catena resta a terra")


func _flat(v: Vector3) -> float:
	return Vector2(v.x, v.z).length()


func _frames(count: int) -> void:
	for i in count:
		await physics_frame


func _seconds(count: float) -> void:
	await create_timer(count, false).timeout
