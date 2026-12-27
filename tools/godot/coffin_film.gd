extends SceneTree
## Filma chi si alza dal sarcofago nella sua sala vera (docs/dungeon.md → «Come si alza dal sarcofago»), un JPG a fotogramma da montare con ffmpeg.
##   tools/godot/godot_bg.sh --path . --resolution 960x540 --fixed-fps 25 --script tools/godot/coffin_film.gd -- --place=frost --out=<cartella>
## `--place` è un tumulo (hunter, smith, frost, nameless) o una terra (dead_forest, iron_peaks…): allora si vede chi sta in fondo alla sua cripta.
## [--near] (camera di tre quarti sul sarcofago; senza, quella del gioco) [--side] (di fianco) [--dead=ottar] (nella cripta, questo morto)
## [--fps=25] (lo stesso di --fixed-fps) [--seconds=9] [--at=0.5,2,3.5] (solo questi istanti: la partenza è la prima mossa del coperchio) [--seed=5] [--weapon=weapon_axe_war] (in mano al PG:
## il Senza Nome la copia) [--z=5.5] (metri dal sarcofago a cui sta il PG).

var _asked := {place = "frost", out = "user://coffin", seconds = "9", seed = "5", weapon = "weapon_sword_steel", z = "5.5", fps = "25"}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		_asked[arg.get_slice("=", 0).trim_prefix("--")] = arg.get_slice("=", 1) if "=" in arg else "si"
	DirAccess.make_dir_recursive_absolute(_asked.out)
	seed(int(_asked.seed))
	var save: Node = root.get_node("SaveGame")
	save.path = "user://coffin_film/character.json"
	save.enabled = false
	var world := Node3D.new()
	root.add_child(world)
	var player: Node3D = load("res://game/player/player.tscn").instantiate()
	world.add_child(player)
	var camera := Camera3D.new()
	camera.fov = 40.0
	camera.set_script(load("res://game/player/player_camera.gd"))
	camera.set(&"target", player)
	world.add_child(camera)
	await process_frame
	player.inventory.grow_to(30)
	for path: String in ["weapons/" + _asked.weapon, "wear/wear_helmet_hunter", "wear/wear_coat_hunter", "wear/wear_bracers_hunter", "wear/wear_trousers_hunter", "wear/wear_boots_hunter"]:
		var item: Resource = load("res://data/items/%s.tres" % path)
		player.inventory.add_item(item, 1)
		if path.begins_with("wear"):
			player.wear_item(item)
		else:
			player.hold_item(item)
	load("res://game/world/barrow/barrow.gd").next_seed = int(_asked.seed)
	var land := "res://data/places/place_%s.tres" % _asked.place
	var crypt := ResourceLoader.exists(land)
	var map: Node3D = load("res://game/world/crypt/crypt.tscn" if crypt else "res://game/world/barrow/barrow_%s.tscn" % _asked.place).instantiate()
	if crypt:
		map.land = load(land)
		if _asked.has("dead"):
			map.who = load("res://data/crypts/dead/dead_%s.tres" % _asked.dead)
	world.add_child(map)
	map.enter(player)
	map._omen.set_process(false)
	player.health.invulnerable = true
	var room: Node3D = map.rooms[-1]
	for i in map.rooms.size() - 1:
		for enemy: Node in map.rooms[i].enemies:
			if is_instance_valid(enemy):
				enemy.set_physics_process(false)
		if map.doors[i]:
			map.doors[i].open(true)
	map.here = map.rooms.size() - 1
	map._show_rooms()
	var grave: Node3D = room._coffins[0] if crypt else room.coffin
	var coffin := grave.position
	var lid: Node3D = grave._lid
	player.global_position = room.to_global(coffin + Vector3(0.6, 0.1, float(_asked.z)))
	camera.call(&"snap")
	if _asked.has("near") or _asked.has("side"):
		camera.set_process(false)
		var from := Vector3(4.4, 3.4, 5.8) if _asked.has("near") else Vector3(6.4, 1.6, 1.2)
		camera.global_position = room.to_global(coffin + from)
		camera.look_at(room.to_global(coffin + Vector3(0.0, 1.05, 1.0)))
	var still := lid.transform
	var waited := 0
	while lid.transform.is_equal_approx(still) and waited < 900:
		await process_frame
		waited += 1
	var fps := float(_asked.fps)
	var only := Array(String(_asked.get("at", "")).split(",", false)).map(func(at: String) -> int: return roundi(float(at) * fps))
	var last: int = only.max() if only else roundi(float(_asked.seconds) * fps)
	for frame in last + 1:
		if only.is_empty() or frame in only:
			root.get_texture().get_image().save_jpg("%s/%04d.jpg" % [_asked.out, frame], 0.93)
		await process_frame
	print("FILM %s: %d fotogrammi (sarcofago in %s)" % [_asked.out, last + 1, grave.global_position.snappedf(0.1)])
	quit()
