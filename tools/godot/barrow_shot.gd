extends SceneTree
## Fotografa le stanze di un tumulo col PG e la camera del gioco, senza caricare la base (docs/dungeon.md → «Come è fatto»).
## Uso: godot --path . --resolution 1280x720 --script tools/godot/barrow_shot.gd -- --place=hunter --out=<cartella> [--seed=5]
## [--only=Hub,Urns,Hall,…] (pezzi di nome, Hub = la sala di mezzo, Hall = la sala del re) [--wake] (sala accesa col re in piedi) [--at=door|side] (davanti alla porta
## d'uscita o a quella della cameretta) [--ready] (sbarra tolta) [--open=N] (porta aperta e fotografata dopo N fotogrammi).
## `--place` è un tumulo, o una terra (dead_forest, stone_field, iron_peaks…): allora si vede la sua cripta, con in fondo --who=orm (data/crypts/dead).
## [--z=-2] (nella sala del re, metri a sud del centro) [--spot=x,z] (nelle stanze, dove sta il PG, in metri) [--after=N] (altri fotogrammi prima
## dello scatto) [--flood=4.5] (la fonderia tanti secondi dopo che si è entrati, col metallo che arriva) [--dawn] (stanza che si sta accendendo) [--torch=N] (da vicino il fuoco N della stanza,
## a --near=2.4 metri e --pitch=30 gradi, per --frames=4 fotogrammi ogni --every=7: con --fixed-fps 15 sono 1/15 di secondo; --stay = camera
## del gioco, ferma) [--bench] (tempo medio di un fotogramma). Stampa draw call e primitive.
## [--rooms=catacomb,gallery] (queste stanze al posto di quelle pescate) [--tale=boat,feast] (queste scene dove ci stanno, col PG lì accanto: solo le stanze che
## ne hanno una). [--sign=10,40,80] (un segno del re: uno scatto tanti fotogrammi dopo che è cominciato; col suono, in un filmato: aggiungere
## prima dei due trattini --write-movie <file.avi> --fixed-fps 30, e tagliare dai fotogrammi che stampa).
## [--walk=0,-2/0,-6/7.5,-10] (nella stessa stanza una foto per ogni punto, senza ricaricare: si vede se qualcosa va e viene; il terzo numero è
## la quota: 0,6.1,2.4 = in cima alla scala d'ingresso, `out` = in cima a quella d'uscita) [--won] (l'ultima sala già vinta, con la via aperta) [--pass=5,40,70] (chi entra, o
## con --won chi esce: uno scatto tanti fotogrammi dopo il primo passo) [--side] (la
## cameretta c'è di sicuro, dove la pianta ne ha una) [--unseal] (camerette aperte e muri crepati già giù) [--all] (nessuna porta chiusa: si
## vede tutto quello che c'è oltre) [--fast] (le attese non si disegnano: senza scheda video fa molto prima; vuole --fixed-fps 60 prima dei due trattini).

const SET := ["helmet", "coat", "bracers", "trousers", "boots"]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var asked := {place = "hunter", out = "user://", seed = "5", only = ""}
	for arg in OS.get_cmdline_user_args():
		var pair := arg.trim_prefix("--").split("=")
		asked[pair[0]] = pair[1] if pair.size() > 1 else "si"
	root.disable_3d = asked.has("fast")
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
	var tales := Array(String(asked.get("tale", "")).split(",", false)).map(func(tale: String) -> StringName: return StringName(tale))
	load("res://game/world/barrow/barrow_tale.gd").asked.assign(tales)
	var land := "res://data/places/place_%s.tres" % asked.place
	var map = load("res://game/world/crypt/crypt.tscn" if ResourceLoader.exists(land) else "res://game/world/barrow/barrow_%s.tscn" % asked.place).instantiate()
	var rooms := Array(String(asked.get("rooms", "")).split(",", false)).map(func(room: String) -> PackedScene: return load("res://game/world/barrow/rooms/room_%s.tscn" % room))
	if ResourceLoader.exists(land):    # --place=dead_forest: la cripta di quella terra
		map.land = load(land)
		if asked.has("who"):
			map.who = load("res://data/crypts/dead/dead_%s.tres" % asked.who)
		if not rooms.is_empty():
			var ring = map.BY_RING[map.land.difficulty]
			ring.fights.assign(rooms.slice(0, 1))
			ring.deck.assign(rooms.slice(1))
			ring.rooms = rooms.size()
	elif not rooms.is_empty():
		map.data = map.data.duplicate()
		map.data.deck.assign(rooms)
		map.data.rooms = rooms.size()
		map.data.signature = null
	if asked.has("side"):
		map.sure_side = true
	world.add_child(map)
	map.enter(player)
	map._omen.set_process(false)       # i segni del re arrivano quando vogliono: le foto no
	player.health.invulnerable = true
	if asked.has("unseal"):
		for room in map.rooms:
			if room.side:
				room.side.door.open(true)
			if room.secret:
				room.secret.smash()
		await create_timer(2.6).timeout
	for room in map.rooms:                 # fermi tutti: anche quelli della stanza prima, che se no vengono a disturbare la foto
		for enemy in room.enemies:
			enemy.set_physics_process(false)
	for i in map.rooms.size():
		var room = map.rooms[i]
		var called: String = "Hall" if room == map.hall else "hub" if room == map.hub else String(room.scene_file_path.get_file().get_basename()).trim_prefix("room_")
		if asked.only and not Array(asked.only.to_lower().split(",")).any(func(part: String) -> bool: return called == "Hall" if part == "hall" else called.to_lower().contains(part)):
			continue
		var tale = room.shown.keys().filter(func(one: StringName) -> bool: return one in tales)
		if not tales.is_empty() and tale.is_empty():
			continue
		for k in i:
			if map.doors[k]:
				map.doors[k].open(true)
		map.here = i
		map._show_rooms()
		for k in range(map.rooms.size() + 1) if asked.has("all") else [i]:
			map._know(k)
		if room == map.hall:
			player.global_position = room.to_global(room.CENTER + Vector3(0.0, 0.1, float(asked.z) if asked.has("z") else 3.5 if asked.has("wake") else 7.0))
		else:
			var spot: PackedStringArray = String(asked.get("spot", "")).split(",")
			var here: Vector3 = _beside(room, room.shown[tale[0]].origin) if tale else _spot(room)
			player.global_position = room.to_global(here if spot.size() < 2 else Vector3(float(spot[0]), 0.0, float(spot[1]))) + Vector3.UP * 0.1
			var door = room.side.door if asked.get("at") == "side" and room.side else map._bars.get(room, map.ring_door) if asked.get("at") == "door" else null
			if door:
				player.global_position = door.global_position + door.global_basis.z * 1.9 + Vector3.UP * 0.1
				player.visual.global_rotation.y = door.global_rotation.y
				if (asked.has("ready") or asked.has("open")) and door.has_method(&"unbar"):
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
			for n in 900:
				if map.rooms.all(func(other) -> bool: return other.awake >= other.FULL):
					break
				await process_frame
		var forge = room.get_node_or_null(^"Forge")
		if forge and not asked.has("dawn"):       # la fonderia col canale già pieno
			Engine.time_scale = 4.0
			while forge._calm == 0.0 and forge._time < float(asked.get("flood", "100")):
				await process_frame
			Engine.time_scale = 1.0
		for n in int(asked.get("after", "0")):
			await process_frame
		for n in 70 if room == map.hall and asked.has("wake") and not root.disable_3d else 1 if asked.has("torch") and asked.has("dawn") else int(asked.get("open", 30)):
			await process_frame
		if root.disable_3d:
			if room == map.hall and asked.has("wake"):     # bracieri, coperchio, re: a tempo di gioco
				await create_timer(9.0).timeout
			while not map._light._tasks.is_empty():         # la luce si cuoce a tempo vero, su un altro filo
				OS.delay_msec(5)
				await process_frame
			await _draw()
		if asked.has("sign"):              # la polvere che cade va avanti solo se si disegna
			await process_frame            # dopo che _draw ha rispento il 3D
			root.disable_3d = false
			map._omen._still = 1.0
			print("SEGNO %s: dal fotogramma %d" % [called, Engine.get_frames_drawn()])
			map._omen.give(player)
			var gone := 0
			for wait: String in asked.sign.split(","):
				while gone < int(wait):
					await process_frame
					gone += 1
				root.get_texture().get_image().save_png("%s/%s_%s_segno_%03d.png" % [asked.out, asked.place, called, gone])
			root.disable_3d = asked.has("fast")
			continue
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
		if asked.has("won") and room == map.rooms[-1]:
			if room == map.hall:
				room._reward()
				room._open_back()
			else:
				room.door.open(true)
				room.unveil()
			map._know(map.rooms.size())
			for n in 200:
				await process_frame
		if asked.has("pass"):              # chi entra (prima stanza) o chi esce (l'ultima, con --won), a tempo di gioco
			if room == map.rooms[0]:
				map.walk_in()
			else:
				player.global_position = room.to_global(room.way_out + Vector3(0.0, 0.1, 0.7))
				map._left = true
				map._leave()
			camera.call(&"snap")
			var gone := 0
			for wait: String in asked.pass.split(","):
				while gone < int(wait):
					await process_frame
					gone += 1
				if root.disable_3d:
					await _draw()
				root.get_texture().get_image().save_png("%s/%s_%s_passo_%03d.png" % [asked.out, asked.place, called, gone])
			continue
		if asked.has("walk"):
			for stop: String in asked.walk.split("/"):
				var high := float(stop.get_slice(",", 2)) if stop.get_slice_count(",") > 2 else 0.0
				player.global_position = room.to_global(room.way_out + Vector3.UP * 0.1 if stop == "out" else Vector3(float(stop.get_slice(",", 0)), high + 0.1, float(stop.get_slice(",", 1))))
				camera.call(&"snap")
				for n in 22:
					await process_frame
				if root.disable_3d:
					await _draw()
				var here := "%s/%s_%s_%s.png" % [asked.out, asked.place, called, stop.replace(",", "_")]
				root.get_texture().get_image().save_png(here)
				_weigh(here)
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
		_weigh(file)
	quit()


func _weigh(file: String) -> void:
	print("FOTO %s: %d draw call, %d primitive" % [file.get_file(), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])


## Riaccende il 3D per i pochi fotogrammi dello scatto; al giro dopo si aspetta di nuovo senza disegnare.
func _draw() -> void:
	root.disable_3d = false
	for n in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	(func() -> void: root.disable_3d = true).call_deferred()


## A tre passi da una scena, verso sud e verso il centro della stanza.
func _beside(room, scene: Vector3) -> Vector3:
	var best := Vector3.ZERO
	var want := scene + Vector3(-signf(scene.x) * 2.0, 0.0, 1.6)
	for cell: Vector2i in room.cells:
		var at: Vector3 = room.at(cell)
		if room.cells[cell] == "." and at.distance_to(scene) > 1.9 and at.distance_to(want) < best.distance_to(want):
			best = at
	return best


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
