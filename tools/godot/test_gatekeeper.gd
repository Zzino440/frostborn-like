extends SceneTree
## Prova headless del Portachiusa (docs/dungeon.md → «Le figure delle cripte»): la porta ferma i colpi di fronte e perde pezzi di
## fianco, contro un muro resta stordito, senza porta cambia mosse e passi, muore senza lasciare la porta in aria; ogni mossa arriva
## all'impatto della sua clip. Uso: timeout 120 godot --headless --path . --fixed-fps 60 --script tools/godot/test_gatekeeper.gd
## Riga finale `GATEKEEPER ok`.

const SCENE := "res://game/world/enemies/gatekeeper.tscn"
## Secondi dell'impatto nelle clip: gli stessi di IMPACT in tools/sculpt/gatekeeper_clips.py.
const IMPACT := {shove = 0.62, swing = 0.74, plant = 1.0, charge = 0.95, smash = 1.0, sweep = 0.85, hew = 0.66}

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
	save_game.path = "user://test_gatekeeper/character.json"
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
	await _clips()
	await _door()
	await _wall()
	await _fury()
	await _falls()
	print("GATEKEEPER ok" if _bad == 0 else "GATEKEEPER NO: %d" % _bad)
	quit(1 if _bad else 0)


func _spawn(half := false, look := 0) -> Node3D:
	var foe: Node3D = load(SCENE).instantiate()
	foe.half = half
	foe.look = look
	_enemies.add_child(foe)
	foe.global_position = _player.global_position + Vector3(0.0, 0.0, -4.0)
	foe.home = foe.global_position
	await _frames(3)
	return foe


func _clips() -> void:
	var foe := await _spawn()
	for move in foe.data.moves:
		_check(absf(IMPACT[String(move.id)] - move.windup) < 0.001 and foe._anim.has_animation(move.clip_name), "%s: colpo a %.2f s, clip al suo posto" % [move.id, move.windup])
	_check(foe.data != load("res://data/enemies/enemy_gatekeeper.tres"), "i suoi numeri sono suoi: la porta che si rompe non tocca gli altri")
	var shown := func(what: String) -> bool: return foe._model.find_child(what, true, false).visible
	_check(shown.call("RootsBody") and not shown.call("IceBody"), "terre verdi: radici, niente ghiaccio")
	foe.free()
	foe = await _spawn(false, 2)
	_check(foe._model.find_child("IceDoor", true, false).visible and not foe._model.find_child("RootsDoor", true, false).visible, "terre rosse: ghiaccio, niente radici")
	foe.free()


func _hurt(foe: Node3D, dir: float, much := 40.0) -> float:
	var before: float = foe.health.health
	foe.health.damage(much, foe.global_position + foe.global_basis.z * dir)
	return before - foe.health.health


func _door() -> void:
	for half: bool in [false, true]:
		var foe := await _spawn(half)
		foe.truce = true
		foe.set_physics_process(false)
		foe.health.damage_reduction = foe.data.guard
		var front := _hurt(foe, 1.5)
		_check(front < 17.0 and foe._pieces.size() == (4 if half else 6), "%s: di fronte passano %.0f su 40 e la porta resta com'è" % ["mezza porta" if half else "porta intera", front])
		foe.health.damage_reduction = 0.0
		var side: float = foe.health.max_health * 0.07
		_hurt(foe, -1.5, side)
		_check(foe._pieces.size() == (4 if half else 6) and _shards() == 0, "un colpo di lato la scheggia e basta")
		_hurt(foe, -1.5, side)
		_hurt(foe, -1.5, side)
		_check(foe._pieces.size() == (3 if half else 5), "qualche colpo di fila di lato: un pezzo solo")
		_check(_shards() == 1, "e il pezzo vola via")
		foe._piece_in = 0.0
		_hurt(foe, -1.5, side)
		if not half:
			_check(not foe.broken, "al secondo regge ancora")
			foe._piece_in = 0.0
			_hurt(foe, -1.5, side)
			_hurt(foe, -1.5, side)
		_check(foe.broken and foe._pieces.is_empty() and foe._moves.phase == 2 and foe._anim.current_animation == &"break", "poi va in pezzi: seconda fase, con %d%% di vita" % roundi(100.0 * foe.health.health / foe.health.max_health))
		foe.set_physics_process(true)
		await _frames(150)
		foe.health.damage_reduction = 0.0
		_check(_hurt(foe, 1.5) > 39.0, "da lì di fronte passa tutto")
		_check(_shards_low(), "i pezzi sono a terra")
		foe.free()
		_sweep()


func _wall() -> void:
	var foe := await _spawn()
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(8.0, 6.0, 1.0)
	shape.shape = box
	wall.add_child(shape)
	_enemies.add_child(wall)
	var dir := _player.global_position - foe.global_position
	dir.y = 0.0
	dir = dir.normalized()
	wall.global_position = foe.global_position + dir * 3.6 + Vector3.UP
	wall.look_at(wall.global_position + dir)
	foe.wake(true)
	_only(foe, &"charge")
	_player.global_position = foe.global_position + dir * 6.0
	var crashed := false
	for i in 60 * 8:
		await physics_frame
		_only(foe, &"charge")
		if foe._anim.current_animation == &"crash":
			crashed = true
			break
	_check(crashed and foe._held > 1.5 and foe._pieces.size() == 5, "carica contro un muro: stordito %.1f s, un pezzo in meno" % foe._held)
	wall.free()
	foe.free()
	_sweep()


## Prepara solo questa mossa.
func _only(foe: Node3D, id: StringName) -> void:
	for move in foe._moves._moves:
		foe._moves._ready_at[move] = 0.0 if move.id == id else INF


func _fury() -> void:
	var foe := await _spawn()
	foe.wake(true)
	await _frames(20)
	foe.health.damage(foe.health.max_health * 0.95, foe.global_position + foe.global_basis.z)       # la porta ne ferma una parte
	if not foe.broken:
		foe.health.damage_reduction = 0.0
		foe.health.damage(foe.health.health - foe.health.max_health * 0.4, foe.global_position + foe.global_basis.z)
	_check(foe.broken, "sotto metà vita la porta scoppia da sola")
	var seen := {}
	for i in 60 * 25:
		_player.global_position = foe.global_position + foe.global_basis.z * 2.0 if i % 120 == 0 and foe._held <= 0.0 and not foe._moves.current else _player.global_position
		await physics_frame
		if foe._moves.current:
			seen[foe._moves.current.id] = true
	_check(seen.size() == 3 and seen.has(&"hew") and seen.has(&"smash") and seen.has(&"sweep"), "in furia usa solo le mosse a due mani: %s" % ", ".join(seen.keys()))
	foe._set_state(3)
	foe._moves.reset()
	foe._set_state(0)
	_check(foe._moves.phase == 2, "tornato al suo posto resta in furia: la porta non ricresce")
	foe.free()
	_sweep()


func _falls() -> void:
	var foe := await _spawn(false, 1)
	foe.wake(true)
	await _frames(30)
	foe.health.damage(1.0e6, foe.global_position - foe.global_basis.z)
	await _frames(5)
	_check(foe.broken and foe._pieces.is_empty() and foe._anim.current_animation == &"death", "cade con la porta che va in pezzi")
	await _frames(240)
	_check(foe.has_node(^"Remains"), "e di lui resta il mucchietto")
	await _frames(60 * 8)
	_check(_shards() == 0, "i pezzi se li mangia la polvere")
	foe.free()


func _shards() -> int:
	return _enemies.get_children().filter(func(n: Node) -> bool: return n is MeshInstance3D and n.has_method(&"_settle")).size()


func _shards_low() -> bool:
	return _enemies.get_children().filter(func(n: Node) -> bool: return n.has_method(&"_settle")).all(func(n: Node3D) -> bool: return n._down)


func _sweep() -> void:
	for n in _enemies.get_children():
		if n.has_method(&"_settle"):
			n.free()


func _frames(count: int) -> void:
	for i in count:
		await physics_frame
