extends SceneTree
## Prova headless delle sale dei re che entrano nello scontro (docs/dungeon.md → «La sala combatte anche lei»), ognuna col suo tumulo vero:
## Vemund che carica in un pilastro lo butta giù e resta stordito, e le cariche che restavano non partono; a ogni martellata di Ketill la
## gola trabocca nello spicchio in cui sta il PG, accanto ai forni si resta asciutti, e caduto lui il metallo si ritira.
## Uso: timeout 150 godot --headless --path . --fixed-fps 60 --script tools/godot/test_king_halls.gd [-- --only=hunter|smith]   (riga finale `HALLS ok`)

const CHASE := 1                       ## Enemy.State

var _bad := 0
var _world: Node3D
var _player: CharacterBody3D
var _hall: Node3D
var _king: CharacterBody3D


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print("ok   " if ok else "NO   ", what)
	if not ok:
		_bad += 1


func _run() -> void:
	var only := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			only = arg.get_slice("=", 1)
	var save: Node = root.get_node("SaveGame")
	save.path = "user://test_king_halls/character.json"
	save.enabled = false
	for hall: Array in [["hunter", _pillars], ["smith", _spills]]:
		if only in ["", hall[0]]:
			await _enter(hall[0])
			await hall[1].call()
			_world.queue_free()
			await process_frame
	print("HALLS ok" if _bad == 0 else "HALLS NO: %d" % _bad)
	quit(1 if _bad else 0)


## Nella sala, col re già sveglio.
func _enter(which: String) -> void:
	_world = Node3D.new()
	root.add_child(_world)
	_player = load("res://game/player/player.tscn").instantiate()
	_world.add_child(_player)
	await process_frame
	load("res://game/world/barrow/barrow.gd").next_seed = 5
	var map: Node3D = load("res://game/world/barrow/barrow_%s.tscn" % which).instantiate()
	_world.add_child(map)
	map.enter(_player)
	map._omen.set_process(false)
	for i in map.rooms.size() - 1:
		for enemy: Node in map.rooms[i].enemies:
			if is_instance_valid(enemy):
				enemy.set_physics_process(false)
		if map.doors[i]:
			map.doors[i].open(true)
	map.here = map.rooms.size() - 1
	map._show_rooms()
	_hall = map.hall
	_king = _hall.king
	_player.health.max_health = 1.0e6
	_player.health.reset()
	_player.global_position = _hall.to_global(_hall.CENTER + Vector3(0.0, 0.1, 2.0))
	var frames := 0
	while not (_king.is_physics_processing() and _king.is_in_group(&"targets") and _king.is_fighting()) and frames < 1800:
		await physics_frame
		frames += 1
	_check(frames < 1800, "%s: sveglio e in piedi dopo %.1f s" % [which, frames / 60.0])


## Gli lascia pronta solo questa mossa, e aspetta che la cominci.
func _order(id: StringName) -> bool:
	for move in _king._moves._moves:
		_king._moves._ready_at[move] = 0.0 if move.id == id else INF
	for i in 60 * 4:
		_king._cooldown = 0.0
		await physics_frame
		if _king._moves.current:
			return _king._moves.current.id == id
	return false


## A metà vita, passata la furia.
func _second_half() -> void:
	var limit: float = _king.health.max_health * _king.data.phases[0]
	_king.health.damage(_king.health.health - limit + 1.0, _player.global_position, _player)
	for i in 60 * 6:
		await physics_frame
		if _king._moves.phase == 2 and _king._held <= 0.0 and i > 5:
			break


func _apart(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


# --- Vemund: i pilastri -------------------------------------------------------------------------------------------------------------------

func _pillars() -> void:
	var pillars := get_nodes_in_group(&"pillars")
	_check(pillars.size() == 4, "quattro pilastri in piedi")
	var script: Script = load("res://game/world/barrow/barrow_pillar.gd")
	var kinds := 0
	for piece: StringName in [&"pillar_stack_0", &"pillar_stack_1", &"pillar_rock_0", &"pillar_rock_1", &"pillar_stone"]:
		var bare: Array = script._take_apart(piece).bare
		if not bare.is_empty() and bare.all(func(stone: Mesh) -> bool: return script._closed(stone) == stone):
			kinds += 1
	_check(kinds == 5, "i massi che cadono sono chiusi anche sotto (%d pilastri su 5)" % kinds)
	var hurt := []
	_player.health.damaged.connect(func(amount: float, _from: Vector3) -> void: hurt.append(amount))
	await _charged(pillars[0], &"charge", hurt)
	await _back_to_him()
	await _second_half()
	await _charged(pillars[1], &"charges", hurt)
	# la seconda carica della serie non parte: lo stordimento la ferma
	var again := false
	for i in 60 * 2:
		again = again or _king._moves._dash_left > 0.0
		await physics_frame
	_check(not again, "  le cariche che restavano non partono")
	# le pietre cadute se ne vanno da sole
	for i in 60 * 8:
		await physics_frame
	var stones := _hall.find_children("*", "", false, false).filter(func(node: Node) -> bool: return node.get_script() and node.get_script().get_global_name() == &"Shard")
	_check(stones.is_empty(), "  le pietre cadute se ne vanno (%d rimaste)" % stones.size())
	# di striscio gli passa accanto, e un moncone non è più un pilastro
	var way := Vector3.FORWARD
	var on_the_way: Callable = load("res://game/world/barrow/barrow_pillar.gd").on_the_way
	var aside: Vector3 = pillars[2].global_position - way * 4.0
	_check(on_the_way.call(_king, aside, way, 6.0, 0.55) == pillars[2] and on_the_way.call(_king, aside + Vector3.RIGHT * 1.1, way, 6.0, 0.55) == null
			and on_the_way.call(_king, aside, way, 2.0, 0.55) == null, "di striscio, o se la corsa finisce prima, il pilastro resta su")
	_check(on_the_way.call(_king, pillars[0].global_position - way * 4.0, way, 6.0, 0.55) == null, "un moncone non lo stordisce più")


## Il PG si ripara dietro `pillar`, lui carica.
func _charged(pillar: Node3D, id: StringName, hurt: Array) -> void:
	var middle: Vector3 = _hall.to_global(_hall.CENTER)
	var out := ((pillar.global_position - middle) * Vector3(1, 0, 1)).normalized()
	_king.global_position = middle + out * 0.4
	_player.global_position = pillar.global_position + out * 1.4 + Vector3.UP * 0.05
	hurt.clear()
	var began := await _order(id)
	_check(began, "%s col PG dietro al pilastro" % id)
	var moves = _king._moves
	while moves.current and moves._strikes.is_empty():
		await physics_frame
	if moves._strikes.is_empty():
		_check(false, "  annunciata")
		return
	var strip: float = moves._strikes[0].reach
	_check(absf(strip - _apart(pillar.global_position, moves._strikes[0].origin)) < 0.3, "  la striscia a terra finisce al pilastro (%.1f m)" % strip)
	await physics_frame
	_check(pillar.is_processing(), "  il pilastro trema già")
	var high: float = pillar._trunk.height
	var shade: int = _hall.shades.find(Vector4(pillar.position.x, pillar.position.z, pillar.RADIUS, 1.0))
	for i in 60 * 3:
		if not pillar.stands:
			break
		await physics_frame
	_check(not pillar.stands and pillar._trunk.height < 1.6 and high > 2.5, "  crolla, e resta un moncone di %.2f m" % pillar._trunk.height)
	_check(shade >= 0 and _hall.shades[shade].w == 0.0, "  la luce gli passa sopra")
	_check(_king._held > 2.0 and _king._held <= 2.2 and moves.current == null and _king._anim.current_animation == &"dash/stun", "  il re è stordito (%.2f s) e la mossa è finita" % _king._held)
	var from := _king.global_position
	for i in 60:
		await physics_frame
	_check(_apart(from, _king.global_position) < 0.05 and hurt.is_empty(), "  resta lì, e dietro al pilastro non arriva niente")


## Finito lo stordimento torna a dargli la caccia da solo, senza restare incastrato nel moncone.
func _back_to_him() -> void:
	for move in _king._moves._moves:
		_king._moves._ready_at[move] = INF
	var frames := 0
	while _king._held > 0.0:
		await physics_frame
	var middle: Vector3 = _hall.to_global(_hall.CENTER)
	_player.global_position = middle * 2.0 - _king.global_position + Vector3.UP * 0.05
	while _apart(_king.global_position, _player.global_position) > 3.0 and frames < 60 * 12:
		await physics_frame
		frames += 1
	_check(frames < 60 * 12 and _king.state == CHASE and _king._anim.speed_scale > 0.2, "  poi si rialza e gli torna addosso (%.1f s)" % (frames / 60.0))


# --- Ketill: il metallo che trabocca ------------------------------------------------------------------------------------------------------

func _spills() -> void:
	var flood: Resource = _king.data.moves.filter(func(m: Resource) -> bool: return m.id == &"flood")[0]
	var stranger: Node3D = load(_king.scene_file_path).instantiate()
	stranger.process_mode = Node.PROCESS_MODE_DISABLED
	_world.add_child(stranger)
	_check(_king.can_make(flood) and not stranger.can_make(flood), "sa far traboccare la gola solo nella sua sala")
	stranger.queue_free()
	var up := 0
	var tris := 0
	for spill: MeshInstance3D in _hall._spills:
		var arrays := spill.mesh.surface_get_arrays(0)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var corners: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for k in range(0, corners.size(), 3):
			var a := points[corners[k]]
			tris += 1
			up += int((points[corners[k + 1]] - a).cross(points[corners[k + 2]] - a).y < 0.0)      # orario visto da sopra
	_check(tris > 0 and up == tris, "le lingue guardano in su: si vedono (%d facce su %d)" % [up, tris])
	var hurt := []
	_player.health.damaged.connect(func(amount: float, _from: Vector3) -> void: hurt.append(amount))
	await _second_half()
	_player.global_position = _hall.to_global(_hall.CENTER + Vector3(0.0, 0.05, 3.5))
	hurt.clear()
	var moves = _king._moves
	_check(await _order(&"flood"), "la martellata col PG a sud")
	while moves.current and moves._strikes.is_empty():
		await physics_frame
	var strike = moves._strikes[0]
	_check(_apart(strike.origin, _hall.to_global(_hall.CENTER)) < 0.01 and strike.dir.dot(_hall.global_basis.z) > 0.99, "  lo spicchio parte dal centro della sala, dalla parte del PG")
	_check(not _hall._spills[0].visible and hurt.is_empty(), "  annunciata, il metallo è ancora nella gola")
	while moves.current and not moves._strikes.is_empty() and moves._strikes[0] == strike:
		await physics_frame
	_check(_hall._spills[0].visible and _hall._spills[0].get_instance_shader_parameter(&"flood") > 2.0, "  al colpo il metallo è già a metà strada")
	_check(hurt.size() >= 1, "  chi ci sta dentro lo prende (%d colpi)" % hurt.size())
	for i in 60 * 3:
		await physics_frame
	_check(is_instance_valid(_hall._taken[2]) and _hall._spills[2].visible and not _hall._spills[1].visible and not _hall._spills[3].visible, "  la seconda martellata prende lo spicchio di fronte")
	_check(hurt.size() >= 4, "  restarci costa (%d colpi)" % hurt.size())
	await _dry("  poi si ritira")
	# accanto a un forno si passa sempre
	var beside: Vector3 = _hall.to_global(_hall.CENTER + Vector3(1.0, 0.0, 1.0).normalized() * 3.2 + Vector3.UP * 0.05)
	_player.global_position = beside
	hurt.clear()
	_check(await _order(&"flood"), "un'altra col PG accanto a un forno")
	for i in 60 * 5:
		_player.global_position = beside
		await physics_frame
	_check(hurt.is_empty() and _hall._spills.filter(func(spill: Node3D) -> bool: return spill.visible).size() == 2, "  due spicchi pieni e lì non arriva niente")
	# caduto lui, il metallo torna nella gola
	_king.health.damage(_king.health.health + 1.0, _player.global_position, _player)
	await _dry("caduto lui il metallo si ritira")


func _dry(what: String) -> void:
	for move in _king._moves._moves:
		_king._moves._ready_at[move] = INF
	var frames := 0
	while _hall._spills.any(func(spill: Node3D) -> bool: return spill.visible) and frames < 60 * 9:
		await physics_frame
		frames += 1
	_check(frames < 60 * 9 and _hall._pools.all(func(i: int) -> bool: return _hall.powers[i] < 0.05), "%s (%.1f s)" % [what, frames / 60.0])
