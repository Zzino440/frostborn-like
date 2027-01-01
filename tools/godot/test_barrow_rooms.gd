extends "res://tools/godot/test_barrow.gd"
## Le stanze dei tumuli mentre si giocano (docs/dungeon.md → «Le stanze»): ogni pianta sta in ogni ala, dritta e specchiata; le trappole
## fanno male ai nemici secondo il grado, e la vampata a chi ci entra dopo; in un corridoio si passa coi morti alle spalle; chi custodisce un
## baule o segue un capo si alza quando qualcuno li tocca.
## Uso: timeout 90 godot --headless --path . --script tools/godot/test_barrow_rooms.gd

const ROOMS := "res://game/world/barrow/rooms/room_%s.tscn"


func _checks(world: Node3D) -> void:
	_every_wing()
	_shares(world)
	Engine.time_scale = 6.0
	await _chase(world)
	await _guarded(world)
	await _flare(world)


## Un tumulo con queste stanze, e basta.
func _with(world: Node3D, place: String, names: Array, seed_value: int):
	load("res://game/world/barrow/barrow.gd").next_seed = seed_value
	var map = load("res://game/world/barrow/barrow_%s.tscn" % place).instantiate()
	map.data = map.data.duplicate()
	var deck: Array[PackedScene] = []
	deck.assign(names.map(func(called: String) -> PackedScene: return load(ROOMS % called)))
	map.data.deck = deck
	map.data.rooms = deck.size()
	map.data.signature = null
	world.add_child(map)
	map.enter(_player)
	_player.health.invulnerable = true
	return map


func _room(map, called: String):
	return map.rooms.filter(func(room) -> bool: return room.scene_file_path == ROOMS % called)[0]


## Ogni stanza dei mazzi in ogni ala dove può finire, girata come capita: niente si tocca se non alle porte, e non arriva addosso alla
## sala del re. Senza costruire niente: solo le piante.
func _every_wing() -> void:
	var files := {}
	for place: String in PLACES:
		var barrow = load("res://data/barrows/barrow_%s.tres" % place)
		for scene in barrow.deck + ([barrow.signature] if barrow.signature else []):
			files[scene.resource_path] = true
	var Cross = load("res://game/world/barrow/barrow_cross.gd")
	var Room = load("res://game/world/barrow/barrow_room.gd")
	var rng := RandomNumberGenerator.new()
	for file: String in files:
		var wrong := {}
		var ways := {}
		var fits_low: bool = Cross.rows(load(file)) <= Cross.LOW_ROWS
		for slot in range(0 if fits_low else 1, 4):
			for n in 12:
				rng.seed = hash([file, slot, n])
				var around := Array([], TYPE_OBJECT, &"Node3D", Room)
				for called: String in ["urns", "catacomb", "pillar_hall", "riddle"]:
					around.append(load(file if around.size() == slot else ROOMS % called).instantiate())
				var cross = Cross.new()
				cross.lay(around, rng, 2, 2)
				cross.hub.sketch(false)
				ways[[slot, around[slot].flipped, signi(cross.spots[around[slot]].x)]] = true
				for what: String in _clashes(cross, around):
					wrong["%s (ala %d, %s)" % [what, slot, "specchiata" if around[slot].flipped else "dritta"]] = n
				cross.hub.free()
				for room in around:
					room.free()
		_check(wrong.is_empty() and ways.size() >= (8 if fits_low else 6) and ways.keys().any(func(way: Array) -> bool: return way[1]) \
				and ways.keys().any(func(way: Array) -> bool: return not way[1]), "%s sta in ogni ala, dritta e specchiata (%d modi) %s" % [file.get_file(), ways.size(), wrong])


func _clashes(cross, around: Array) -> Array:
	var out := []
	var all := {}
	var touching := 0
	for room in [cross.hub] + around:
		var corner: Vector2i = cross.spots.get(room, Vector2i.ZERO)
		for cell: Vector2i in room.cells:
			if all.has(corner + cell):
				touching += 1
				if not room.is_solid(cell) or all[corner + cell]:
					out.append("una stanza sopra l'altra")
			all[corner + cell] = not room.is_solid(cell)
			if room != cross.hub and corner.y + cell.y < cross.hub.exit_cell.y and absi(corner.x + cell.x) < cross.CLEAR:
				out.append("addosso alla sala del re")
	if touching != 4 * (around.size() + 1):
		out.append("muri in comune: %d" % touching)
	return out


## Quanto toglie una trappola: tre passaggi per uno comune, cinque per uno forte, quasi niente a chi ha un nome e ai re.
func _shares(world: Node3D) -> void:
	var trap = load("res://game/world/barrow/barrow_trap.gd")
	for pair: Array in [["draugr", 0.45], ["draugr_axe", 0.2], ["king_hunter", 0.05]]:
		var foe = load("res://game/world/enemies/%s.tscn" % pair[0]).instantiate()
		world.add_child(foe)
		foe.process_mode = Node.PROCESS_MODE_DISABLED
		trap.hurt(foe, Vector3.ZERO)
		var lost: float = 1.0 - foe.health.health / foe.health.max_health
		_check(absf(lost - pair[1]) < 0.01, "una trappola toglie a %s il %d%% (%.1f%%)" % [pair[0], roundi(pair[1] * 100.0), lost * 100.0])
		foe.free()


## Il corridoio delle asce: la lastra è già su, chi corre li sveglia e chi va piano no, letta la lastra si alzano tutti.
func _chase(world: Node3D) -> void:
	var map = _with(world, "frost", ["offering", "axe_gallery", "urns"], 5)
	var room = _room(map, "axe_gallery")
	var dead: Array = room.enemies.map(func(enemy) -> Node: return enemy.get_node(^"Sleeper"))
	_check(dead.size() == 2 and room.alive() == 2, "corridoio delle asce: ci dormono in due (%d)" % dead.size())
	_check(not map._steles[room].buried, "  e la lastra in fondo non aspetta che cadano")
	_wake_room(map, room)
	_player.process_mode = Node.PROCESS_MODE_DISABLED      # la sua velocità la dice la prova
	_player.global_position = Vector3(room.global_position.x, 0.1, dead[0].get_parent().global_position.z)
	_player.velocity = Vector3(0.0, 0.0, -1.5)
	await _frames(20)
	_check(dead.all(func(one) -> bool: return not one.awake), "  chi va piano in mezzo non li sveglia")
	_player.velocity = Vector3(0.0, 0.0, -4.5)
	await _frames(6)
	_check(dead[0].awake, "  chi corre sì")
	_player.process_mode = Node.PROCESS_MODE_INHERIT
	_player.velocity = Vector3.ZERO
	map.queue_free()
	await process_frame
	map = _with(world, "frost", ["offering", "axe_gallery", "urns"], 5)
	room = _room(map, "axe_gallery")
	_wake_room(map, room)
	var stele = map._steles[room]
	await _go(stele.global_position + Vector3(0.0, 0.0, 1.0))
	stele._use.use(_player)
	await _seconds(4.0)
	_check(room.enemies.all(func(enemy) -> bool: return not enemy.has_node(^"Sleeper") and not enemy.unaware()), "  letta la lastra si alzano tutti, e sanno dov'è il PG")
	_check(dead.size() == room.alive(), "  e la strada del ritorno è fra le asce")
	map.queue_free()
	await process_frame


## Aprire il baule in mezzo alle lastre, o ferire chi porta l'ascia, sveglia le nicchie.
func _guarded(world: Node3D) -> void:
	var map = _with(world, "frost", ["offering", "ambush_hall", "axe_gallery"], 5)
	var room = _room(map, "offering")
	_wake_room(map, room)
	await _go(room.to_global(Vector3(0.0, 0.0, -2.0)))
	await _seconds(1.0)
	_check(room.enemies.size() == 2 and room.enemies.all(func(enemy) -> bool: return enemy.has_node(^"Sleeper")), "l'offerta: nelle nicchie dormono in due")
	var chest: Node = room.get_children().filter(func(n) -> bool: return n.has_method(&"open_lid"))[0]     # non quello di un'eventuale cameretta
	chest.get_node(^"Loot").open()
	await _seconds(4.0)
	_check(room.enemies.all(func(enemy) -> bool: return not enemy.has_node(^"Sleeper") and not enemy.unaware()), "  aperto il baule si alzano")
	room = _room(map, "ambush_hall")
	_wake_room(map, room)
	await _go(room.to_global(Vector3(0.0, 0.0, -2.0)))
	await _seconds(1.0)
	var asleep: Array = room.enemies.filter(func(enemy) -> bool: return enemy.has_node(^"Sleeper"))
	var chief: Array = room.enemies.filter(func(enemy) -> bool: return not enemy in asleep)
	_check(asleep.size() == 2 and chief.size() == 1, "l'agguato: chi porta l'ascia e due nelle nicchie")
	chief[0].health.damage(1.0)
	await _seconds(4.0)
	_check(asleep.all(func(enemy) -> bool: return not enemy.has_node(^"Sleeper") and not enemy.unaware()), "  ferito lui, si alzano gli altri")
	map.queue_free()
	await process_frame


## La vampata prende anche chi ci entra quando brucia già, una volta sola; e alla prossima di nuovo.
func _flare(world: Node3D) -> void:
	var map = _with(world, "frost", ["guard_fire", "ambush_hall", "axe_gallery"], 5)
	var room = _room(map, "guard_fire")
	_wake_room(map, room)
	Engine.time_scale = 1.0
	var fire = room.find_children("*", "BarrowFire", true, false)[0]
	var guard = room.enemies.filter(func(enemy) -> bool: return enemy.data.rank == 0)[0]
	for enemy in room.enemies:
		enemy.set_physics_process(false)
	fire._time = fire.QUIET + fire.WARN + 0.3
	await _frames(3)
	guard.global_position = fire.vents[2] + Vector3(0.0, 0.1, 0.0)
	await _frames(30)
	var left: float = guard.health.health / guard.health.max_health
	_check(absf(left - 0.55) < 0.01, "fra le guardie e il PG: chi attraversa la vampata già accesa brucia una volta (%.2f)" % left)
	fire._time = fire.QUIET + fire.WARN
	await _frames(30)
	fire._time = 0.0
	await _frames(3)
	fire._time = fire.QUIET + fire.WARN
	await _frames(30)
	left = guard.health.health / guard.health.max_health
	_check(left < 0.2, "  e alla prossima di nuovo (%.2f)" % left)
	map.queue_free()
	await process_frame
