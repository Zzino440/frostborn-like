extends SceneTree
## Prova headless di luce e arredo dei tumuli (docs/dungeon.md → «Come è fatta la luce», «Arredo»): la mappa della luce è cotta e calda
## accanto alle torce, un braciere acceso dopo ci entra, la stanza si sveglia da un punto, l'arredo sta fuori da passaggio e trappole e
## non cambia nemici e bottino, 60 FPS solo là sotto.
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
	_dressing()
	settings.set_smooth_barrows(false)
	settings.set_underground(true)
	_check(Engine.max_fps == cap, "spenta l'opzione, il limite vale anche sotto")
	settings.set_smooth_barrows(true)
	_check(Engine.max_fps == maxi(cap, 60), "riaccesa a tumulo aperto, vale subito")
	settings.set_underground(false)
	print("BARROW LIGHT ok" if _bad == 0 else "BARROW LIGHT NO: %d" % _bad)
	quit(1 if _bad else 0)


func _light_at(light, at: Vector3) -> float:
	var x := int((at.x - light._origin.x) / light.TEXEL)
	var y := int((at.z - light._origin.y) / light.TEXEL)
	return light._light_image.get_pixel(x, y).g


## Ogni pianta, cento semi: niente per terra nel passaggio, su trappole, porte, bauli, lastre.
func _dressing() -> void:
	var decor_script = load("res://game/world/barrow/barrow_decor.gd")
	for place: String in ["hunter", "nameless"]:
		load("res://game/world/barrow/barrow_kit.gd").dress(load("res://data/barrows/barrow_%s.tres" % place))
		var clean := true
		var placed := 0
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
				clean = clean and room.body.get_child_count() == shapes
				for cell: Vector2i in decor.on_ground:
					clean = clean and room.cells[cell] == "." and not decor._lane.has(cell)
				room.free()
		_check(clean, "%s: %d pezzi, tutti fuori dal passaggio e senza collisioni" % [place, placed])
