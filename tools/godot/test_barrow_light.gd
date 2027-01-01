extends SceneTree
## Prova headless di luce e arredo dei tumuli (docs/dungeon.md → «Come è fatta la luce», «Arredo»): la mappa della luce è cotta e calda
## accanto alle torce, un braciere acceso dopo ci entra, la stanza si sveglia da un punto, l'arredo sta fuori da passaggio e trappole e
## non cambia nemici e bottino, 60 FPS solo là sotto. Porte e luce insieme: la stanza nuova parte dal nero e si accende a onda, stanza
## nascosta e cameretta sono buie finché sono chiuse, le trappole non si cuociono, scendere di un piano a metà onda non lascia niente.
## Uso: timeout 60 godot --headless --path . --script tools/godot/test_barrow_light.gd

var _bad := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print("ok   " if ok else "NO   ", what)
	if not ok:
		_bad += 1


func _run() -> void:
	root.get_node("SaveGame").enabled = false
	var settings = root.get_node("Settings")
	var world := Node3D.new()
	root.add_child(world)
	var player = load("res://game/player/player.tscn").instantiate()
	world.add_child(player)
	await process_frame
	var cap: int = settings.get_fps_cap()
	for place: String in ["hunter", "smith", "frost", "nameless"]:
		load("res://game/world/barrow/barrow.gd").next_seed = 5
		var map = load("res://game/world/barrow/barrow_%s.tscn" % place).instantiate()
		world.add_child(map)
		map.enter(player)
		_check(Engine.max_fps == maxi(cap, 60), "%s: 60 FPS dentro" % place)
		var light = map._light
		var settled := true
		var lit := true
		for room in map.rooms:
			for k in room.torches.size():
				if room.powers[k] > 0.01 and not room.covers(room.torches[k]):
					settled = settled and room.settled[k]
					lit = lit and _light_at(light, room.to_global(room.torches[k])) > 0.3
		_check(settled and lit, "%s: ogni torcia accesa è cotta nella mappa" % place)
		_check(map.rooms.all(func(room) -> bool: return room.air.multimesh.instance_count == 0 or room.air.multimesh.instance_count == room.air._items.size()), \
				"%s: fuochi e aria in un solo MultiMesh per stanza" % place)
		var hall = map.hall
		var at: Vector3 = hall.to_global(hall.torches[0])
		var before := _light_at(light, at)
		hall.process_mode = Node.PROCESS_MODE_INHERIT      # è lontana e ferma: la si accende da qui
		hall.light_flame(0, 2.4)
		for n in 400:                      # la cottura sta su un altro filo: tempo vero, non quello del gioco
			if hall.settled[0]:
				break
			OS.delay_msec(2)
			await process_frame
		_check(hall.settled[0] and _light_at(light, at) > before + 0.3, "%s: un braciere acceso dopo entra nella mappa" % place)
		var room = map.rooms[1]
		room.process_mode = Node.PROCESS_MODE_INHERIT
		room.dim()
		_check(room.lit_at(room.torches[0]) < 0.2, "%s: stanza in penombra" % place)
		room.light_up_from(room.global_position, 0.6)
		await create_timer(0.9).timeout
		_check(room.awake >= room.FULL and room.lit_at(room.torches[0]) == 1.0, "%s: e poi accesa" % place)
		map.exit_reached.emit()
		_check(Engine.max_fps == cap, "%s: fuori il limite scelto" % place)
		map.queue_free()
		await process_frame
	await _doors_and_light(world, player)
	await _down_mid_wave(world, player)
	_dressing()
	settings.set_smooth_barrows(false)
	settings.set_underground(true)
	_check(Engine.max_fps == cap, "spenta l'opzione, il limite vale anche sotto")
	settings.set_smooth_barrows(true)
	_check(Engine.max_fps == maxi(cap, 60), "riaccesa a tumulo aperto, vale subito")
	settings.set_underground(false)
	print("BARROW LIGHT ok" if _bad == 0 else "BARROW LIGHT NO: %d" % _bad)
	quit(1 if _bad else 0)


## Tumulo del Cacciatore con le stanze in fila, come le cripte: dopo l'ingresso una catacomba con cameretta e muro crepato.
func _doors_and_light(world: Node3D, player) -> void:
	var kit = load("res://game/world/barrow/barrow_kit.gd")
	load("res://game/world/barrow/barrow.gd").next_seed = 2      # la cameretta ha un fuoco suo
	var map = load("res://game/world/barrow/barrow_hunter.tscn").instantiate()
	map.data = map.data.duplicate()
	map.data.rooms = 1
	map.data.deck = map.data.deck.duplicate()
	map.data.deck.assign([load("res://game/world/barrow/rooms/room_catacomb.tscn")])
	map.sure_side = true
	world.add_child(map)
	map.enter(player)
	_check(kit.STONE.get_shader_parameter(&"wake").w < -1000.0, "rientrando niente è rimasto al buio dalla volta prima")
	var first = map.rooms[0]
	var next = map.rooms[1]
	_check(first._plugs.size() == 1 and not next.visible, "porta chiusa: di là niente, e la roccia sul passaggio")
	player.global_position = map.doors[0].to_global(Vector3(0.0, 0.1, 1.6))
	map.doors[0].unbar(true)
	map.doors[0].open()
	_check(next.visible and next.awake == 0.0 and kit.STONE.get_shader_parameter(&"wake").z == 0.0 and kit.STONE.get_shader_parameter(&"wake").w > -1000.0, \
			"la stanza nuova compare già al buio, non un fotogramma dopo")
	_check(kit.waking().all(func(m) -> bool: return m.get_shader_parameter(&"wake") == kit.STONE.get_shader_parameter(&"wake")), "  segni, fiamme e pietra aspettano la stessa onda")
	var bodies: Array = next.enemies.filter(func(e) -> bool: return e.name != &"King")
	_check(not bodies.is_empty() and bodies.all(func(e) -> bool: return not e.visible), "  chi c'è dentro non galleggia nel nero")
	await create_timer(0.7).timeout
	_check(next.awake > 0.0 and next.awake < next.FULL and not map.doors[0].is_open, "  la luce avanza mentre i battenti girano")
	await create_timer(2.6).timeout
	_check(next.awake >= next.FULL and next._unlit.is_empty() and bodies.all(func(e) -> bool: return e.visible), "  e alla fine si vede tutto")
	_check(first._plugs.is_empty() and first.find_children("Plug*", "MeshInstance3D", false, false).is_empty(), "  roccia compresa: se n'è andata")
	player.global_position = next.to_global(Vector3(0.0, 0.1, -1.0))
	await create_timer(0.3).timeout
	_check(map.here == 1 and next.present, "  ci si entra")

	for one in bodies:                     # fermi dove sono, e uno solo sveglio
		one.process_mode = Node.PROCESS_MODE_DISABLED
		one.asleep = one != bodies[0]
	var burning: Array = range(next.torches.size()).filter(func(k: int) -> bool: return next.powers[k] > 0.5 and not next.covers(next.torches[k]))
	var place: Vector3 = next.to_global(next.torches[burning[0]])
	bodies[0].global_position = Vector3(place.x, 0.0, place.z)
	player.global_position = bodies[0].global_position + Vector3(0.0, 0.1, 8.0)
	await create_timer(0.8).timeout
	var lamp = map._light._lamps[2]
	_check(lamp.light_energy > 0.05 and lamp.global_position.distance_to(bodies[0].global_position) < 6.0, "  chi è sveglio lontano dal PG ha addosso la luce dei suoi fuochi")
	bodies[0].asleep = true
	await create_timer(0.8).timeout
	_check(lamp.light_energy < 0.05, "  e se nessuno è sveglio quella luce si spegne")
	player.global_position = next.to_global(Vector3(0.0, 0.1, -1.0))

	var secret_fires := range(next.torches.size()).filter(func(k: int) -> bool: return next.covers(next.torches[k]))
	var chest: Array = secret_fires.filter(func(k: int) -> bool: return next.powers[k] > 0.01)
	_check(next.secret != null and not chest.is_empty() and secret_fires.all(func(k: int) -> bool: return not next.settled[k]), "stanza nascosta: i suoi fuochi non sono nella mappa")
	map._light._burn()
	_check(kit.STONE.get_shader_parameter(&"live_power").x == 0.0, "  e non passano il muro")
	_check(not _on_plan(map, next.to_global(next.at(next.spot("$")[0]))), "  la minimappa non la mostra")
	next.secret.smash()
	await create_timer(3.4).timeout
	await _cooked(map._light)
	_check(secret_fires.filter(func(k: int) -> bool: return next.powers[k] > 0.01).size() >= 2 and secret_fires.all(func(k: int) -> bool: return next.settled[k] or next.covers(next.torches[k])), \
			"  sfondato il muro il lume del baule e il braciere si cuociono")
	_check(_on_plan(map, next.to_global(next.at(next.spot("$")[0]))), "  e la minimappa la mostra")

	var side = next.side
	var fire: int = side._fires[0]
	var at: Vector3 = next.to_global(next.torches[fire])
	var before := _light_at(map._light, at)
	_check(before < 0.05 and side.cover != null and not side.visible and next.powers[fire] == 0.0, "cameretta chiusa: nera, il suo fuoco spento")
	side.door.open()
	_check(side.visible and not next.covers(next.torches[fire]), "  aperta: si vede dentro")
	await create_timer(1.6).timeout
	await _cooked(map._light)
	_check(next.settled[fire] and _light_at(map._light, at) > before + 0.3, "  e il suo fuoco finisce nella mappa")

	next.add_torch(Vector3.ZERO, 0.0, Vector2.ONE)     # come lo sfiato di una trappola che sta bruciando mentre cade un muro
	next.powers[-1] = 3.0
	next.opened_up.emit()
	await _cooked(map._light)
	_check(not next.settled[-1], "un fuoco che va e viene non resta cotto nella pietra")
	map.queue_free()
	await process_frame


## Tumulo senza fondo: si scende mentre l'ultima stanza si sta ancora accendendo.
func _down_mid_wave(world: Node3D, player) -> void:
	var kit = load("res://game/world/barrow/barrow_kit.gd")
	load("res://game/world/barrow/barrow_log.gd").go_deeper = true
	load("res://game/world/barrow/barrow.gd").next_seed = 3
	var map = load("res://game/world/barrow/barrow_nameless.tscn").instantiate()
	world.add_child(map)
	map.enter(player)
	var room = map.rooms[1]
	room.light_up_from(room.global_position, 2.0)
	await create_timer(0.3).timeout
	var wave: Tween = room._waking
	_check(wave.is_running(), "si scende a metà onda")
	map.rebuild()
	await process_frame
	await process_frame
	_check(not is_instance_valid(room) and not wave.is_valid(), "  l'onda muore con la sua stanza")
	_check(kit.STONE.get_shader_parameter(&"wake").w < -1000.0 and map._light.bakes.size() == map.rooms.size(), "  la luce è solo delle stanze nuove")
	await create_timer(0.3).timeout
	_check(map._light._lamps[1].light_energy < 0.05 or map.rooms.any(func(r) -> bool: return range(r.torches.size()).any(func(k: int) -> bool: \
			return player.global_position.distance_to(r.to_global(r.torches[k])) < 9.0)), "  la luce vera viene da un fuoco che c'è")
	_check(_seams(map._light), "  la luce accanto a una porta non finisce tagliata sul confine")
	map.queue_free()
	await process_frame


func _cooked(light) -> void:
	for n in 600:                          # sta su un altro filo: tempo vero
		if light._tasks.is_empty():
			return
		OS.delay_msec(2)
		await process_frame


func _on_plan(map, at: Vector3) -> bool:
	return map.floor_plan().any(func(tile: Rect2) -> bool: return tile.has_point(Vector2(at.x, at.z)))


func _light_at(light, at: Vector3) -> float:
	var x := int((at.x - light._origin.x) / light.TEXEL)
	var y := int((at.z - light._origin.y) / light.TEXEL)
	return light._light_image.get_pixel(x, y).g


## Ogni pianta, sei semi: niente per terra nel passaggio, su trappole, porte, bauli, lastre. Fermano chi cammina solo i massi, tondi e
## in un angolo.
func _dressing() -> void:
	var decor_script = load("res://game/world/barrow/barrow_decor.gd")
	for place: String in ["hunter", "nameless"]:
		load("res://game/world/barrow/barrow_kit.gd").dress(load("res://data/barrows/barrow_%s.tres" % place))
		var clean := true
		var placed := 0
		var boulders := 0
		for file in DirAccess.get_files_at("res://game/world/barrow/rooms"):
			if not file.ends_with(".tscn"):
				continue
			for n in 6:
				var room = load("res://game/world/barrow/rooms/" + file).instantiate()
				root.add_child(room)
				room.build(n + 1)
				var shapes: int = room.body.get_child_count()
				var decor = decor_script.new()
				decor._room = room
				decor._look = load("res://data/barrows/barrow_%s.tres" % place)
				decor._rng.seed = n
				decor._dress()
				placed += decor._used.size()
				for i in range(shapes, room.body.get_child_count()):
					var stone: CollisionShape3D = room.body.get_child(i)
					var cell: Vector2i = room.cell_at(stone.position)
					boulders += 1
					clean = clean and stone.shape is CylinderShape3D and decor.on_ground.has(cell) and decor._walls(cell).size() > 1
				for cell: Vector2i in decor.on_ground:
					clean = clean and room.cells[cell] == "." and not decor._lane.has(cell)
				room.free()
		_check(clean and boulders > 0, "%s: %d pezzi, tutti fuori dal passaggio; fermano solo i %d massi negli angoli" % [place, placed, boulders])


## Mezzo metro oltre il confine fra due stanze resta almeno metà della luce che c'è mezzo metro prima.
func _seams(light) -> bool:
	for i in range(1, light._rooms.size()):
		var door: Vector3 = light._rooms[i].global_position
		var at := func(z: float) -> float:
			var p := Vector2i(((Vector2(door.x + 0.25, door.z + z) - light._origin) / light.TEXEL).floor())
			return light._light_image.get_pixelv(p).r
		if at.call(1.25) > 0.2 and at.call(0.75) < at.call(1.25) * 0.5:
			return false
	return true
