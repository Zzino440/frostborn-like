extends SceneTree
## Fotografa le stanze di un tumulo col PG e la camera del gioco, senza caricare la base (docs/dungeon.md → «Come è fatto»).
## Uso: godot --path . --resolution 1280x720 --script tools/godot/barrow_shot.gd -- --place=hunter --out=<cartella> [--seed=5]
## [--only=Urns,Hall,…] (pezzi di nome, Hall = la sala del re) [--wake] (sala accesa col re in piedi) [--at=door|side] (davanti alla porta
## d'uscita o a quella della cameretta) [--ready] (sbarra tolta) [--open=N] (porta aperta e fotografata dopo N fotogrammi).
## `--place` è un tumulo, o una terra (dead_forest, stone_field, iron_peaks…): allora si vede la sua cripta.
## [--z=-2] (nella sala del re, metri a sud del centro) [--spot=x,z] (nelle stanze, dove sta il PG, in metri) [--after=N] (altri fotogrammi prima
## dello scatto) [--flood=4.5] (la fonderia tanti secondi dopo che si è entrati, col metallo che arriva) [--dawn] (stanza che si sta accendendo) [--torch=N] (da vicino il fuoco N della stanza,
## a --near=2.4 metri e --pitch=30 gradi, per --frames=4 fotogrammi ogni --every=7: con --fixed-fps 15 sono 1/15 di secondo; --stay = camera
## del gioco, ferma) [--bench] (tempo medio di un fotogramma). Stampa draw call e primitive.

const SET := ["helmet", "coat", "bracers", "trousers", "boots"]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var asked := {place = "hunter", out = "user://", seed = "5", only = ""}
	for arg in OS.get_cmdline_user_args():
		var pair := arg.trim_prefix("--").split("=")
		asked[pair[0]] = pair[1] if pair.size() > 1 else "si"
	var save = root.get_node("SaveGame")
	save.path = "user://barrow_shot/character.json"
	save.enabled = false
	var world := Node3D.new()
	root.add_child(world)
	var player = load("res://game/player/player.tscn").instantiate()
	world.add_child(player)
	var camera := Camera3D.new()
	camera.fov = 40.0
	camera.set_script(load("res://game/player/player_camera.gd"))
	camera.set(&"target", player)
	world.add_child(camera)
	await process_frame
	player.inventory.grow_to(30)
	for path: String in ["weapons/weapon_sword_steel"] + SET.map(func(part: String) -> String: return "wear/wear_%s_hunter" % part):
		var item = load("res://data/items/%s.tres" % path)
		player.inventory.add_item(item, 1)
		if item.kind == 3:
			player.wear_item(item)
		else:
			player.hold_item(item)
	load("res://game/world/barrow/barrow.gd").next_seed = int(asked.seed)
	var land := "res://data/places/place_%s.tres" % asked.place
	var map = load("res://game/world/crypt/crypt.tscn" if ResourceLoader.exists(land) else "res://game/world/barrow/barrow_%s.tscn" % asked.place).instantiate()
	if ResourceLoader.exists(land):    # --place=dead_forest: la cripta di quella terra
		map.land = load(land)
	world.add_child(map)
	map.enter(player)
	player.health.invulnerable = true
	for i in map.rooms.size():
		var room = map.rooms[i]
		var called: String = "Hall" if room == map.hall else String(room.scene_file_path.get_file().get_basename()).trim_prefix("room_")
		if asked.only and not Array(asked.only.to_lower().split(",")).any(func(part: String) -> bool: return called == "Hall" if part == "hall" else called.to_lower().contains(part)):
			continue
		for k in i:
			if map.doors[k]:
				map.doors[k].open(true)
		map.here = i
		map._show_rooms()
		if room == map.hall:
			player.global_position = room.to_global(room.CENTER + Vector3(0.0, 0.1, float(asked.z) if asked.has("z") else 3.5 if asked.has("wake") else 7.0))
		else:
			var spot: PackedStringArray = String(asked.get("spot", "")).split(",")
			player.global_position = room.to_global(_spot(room) if spot.size() < 2 else Vector3(float(spot[0]), 0.0, float(spot[1]))) + Vector3.UP * 0.1
			for enemy in room.enemies:
				if is_instance_valid(enemy):
					enemy.set_physics_process(false)
			var door = room.side.door if asked.get("at") == "side" and room.side else map.doors[i] if asked.get("at") == "door" else null
			if door:
				player.global_position = door.global_position + door.global_basis.z * 1.9 + Vector3.UP * 0.1
				player.visual.global_rotation.y = door.global_rotation.y
				if asked.has("ready") or asked.has("open"):
					door.unbar(true)
				if asked.has("open"):
					for n in 4:
						await process_frame
					door.open()
		camera.call(&"snap")
		if asked.has("dawn"):              # la stanza a metà del suo risveglio, come quando si apre la porta
			while map.rooms.any(func(other) -> bool: return other.awake < other.FULL):      # si accende una stanza alla volta: prima finiscono le altre
				await process_frame
			room.light_up_from(room.global_position + Vector3(0.0, 0.0, 1.0), 2.6)
		if not asked.has("dawn") and not asked.has("open"):
			var late := Time.get_ticks_msec() + 9000
			while Time.get_ticks_msec() < late and map.rooms.any(func(other) -> bool: return other.awake < other.FULL):
				await process_frame
		var forge = room.get_node_or_null(^"Forge")
		if forge and not asked.has("dawn"):       # la fonderia col canale già pieno
			Engine.time_scale = 4.0
			while forge._calm == 0.0 and forge._time < float(asked.get("flood", "100")):
				await process_frame
			Engine.time_scale = 1.0
		for n in int(asked.get("after", "0")):
			await process_frame
		for n in 70 if room == map.hall and asked.has("wake") else 1 if asked.has("torch") and asked.has("dawn") else int(asked.get("open", 30)):
			await process_frame
		if asked.has("torch"):
			if not asked.has("stay"):
				camera.set_process(false)
				camera.set_physics_process(false)
				var fire: Vector3 = room.to_global(room.torches[int(asked.torch)])
				var tilt := deg_to_rad(float(asked.get("pitch", "30")))
				camera.global_position = fire + Vector3(0.0, sin(tilt), cos(tilt)) * float(asked.get("near", "2.4"))
				camera.look_at(fire + Vector3.UP * 0.12)
			for n in int(asked.get("frames", "4")):
				for wait in int(asked.get("every", "7")):
					await process_frame
				root.get_texture().get_image().save_png("%s/%s_%s_torcia_%03d.png" % [asked.out, asked.place, called, n])
			print("FOTO torce di %s: %s" % [called, room.torches])
			continue
		var file := "%s/%s_%d_%s.png" % [asked.out, asked.place, i, called]
		root.get_texture().get_image().save_png(file)
		if asked.has("bench"):             # tempo medio di un fotogramma col renderer del momento (senza limite di FPS)
			Engine.max_fps = 0
			var begun := Time.get_ticks_usec()
			var work := _cpu()
			for n in 24:
				await process_frame
			print("TEMPO %s: %.0f ms a fotogramma, %.0f ms di CPU" % [called, (Time.get_ticks_usec() - begun) / 24000.0, (_cpu() - work) / 24.0])
		print("FOTO %s: %d draw call, %d primitive" % [file.get_file(), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
	quit()


## Una casella libera un po' a sud del centro: si vede la stanza davanti.
func _spot(room) -> Vector3:
	var low := 1000
	var high := -1000
	for cell: Vector2i in room.cells:
		low = mini(low, cell.y)
		high = maxi(high, cell.y)
	var want := Vector2(0.0, (low * 2.0 + high * 3.0) / 5.0)
	var best := Vector2i.ZERO
	for cell: Vector2i in room.cells:
		if room.cells[cell] == "." and (best == Vector2i.ZERO or Vector2(cell).distance_to(want) < Vector2(best).distance_to(want)):
			best = cell
	return room.at(best)


## Millisecondi di CPU spesi finora da questo processo, tutti i fili (Linux): col renderer software è il costo del disegno, e non
## cambia se la macchina sta facendo altro.
func _cpu() -> float:
	var out: Array = []
	OS.execute("cat", ["/proc/%d/stat" % OS.get_process_id()], out)
	var parts: PackedStringArray = String(out[0]).get_slice(") ", 1).split(" ")
	return (int(parts[11]) + int(parts[12])) * 10.0
