## Il mondo che reagisce, in foto dal gioco vero (docs/world.md → «Segni a terra»). Non tocca il salvataggio.
##   timeout 120 tools/godot/godot_bg.sh --path . --resolution 1608x720 --script tools/godot/react_shot.gd -- --place=iron_peaks --out=C:/cartella --do=walk
## --do=walk (cammina, corre, rotola), tree (colpisce e abbatte l'abete più vicino), kill (abbatte i nemici più vicini, `--who=wolf`),
## grass (cammina fra le felci), idle (fermo: neve addosso, fiato). In più: --atmosphere=…, --snow=0–1, --seed=N, --name=prefisso, --quality=0|1|2, --zoom=metri,
## --calm (senza nemici).
extends SceneTree

var a := {place = "pine_forest", out = "", wear = "hunter", weapon = "weapon_sword_steel", do = "walk", seed = "7", atmosphere = "overcast", name = "", who = ""}
var player: CharacterBody3D
var camera: Camera3D
var map: Node3D
var shots := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		var p := arg.trim_prefix("--").split("=")
		a[p[0]] = p[1] if p.size() > 1 else "si"
	var save = root.get_node("SaveGame")
	save.path = "user://react_shot/character.json"
	save.enabled = false
	seed(int(a.seed))
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	player = load("res://game/player/player.tscn").instantiate()
	world.add_child(player)
	camera = Camera3D.new()
	camera.fov = 40.0
	camera.set_script(load("res://game/player/player_camera.gd"))
	camera.set(&"target", player)
	if a.has("zoom"):
		camera.set(&"distance", float(a.zoom))
	world.add_child(camera)
	await process_frame
	player.inventory.grow_to(30)
	for part in ["helmet", "coat", "bracers", "trousers", "boots"]:
		var f := "res://data/items/wear/wear_%s_%s.tres" % [part, a.wear]
		if ResourceLoader.exists(f):
			player.inventory.add_item(load(f), 1)
			player.wear_item(load(f))
	var w = load("res://data/items/weapons/%s.tres" % a.weapon)
	player.inventory.add_item(w, 1)
	player.hold_item(w)
	if a.place.begins_with("barrow"):
		await _tomb(world)
		quit()
		return
	var place = load("res://data/places/place_%s.tres" % a.place)
	map = place.map_scene.instantiate()
	load("res://game/world/zones/zone_rules.gd").prepare(map, place)
	world.add_child(map)
	load("res://game/world/ambience/snow_skin.gd").apply(map)
	map.lay_snow()
	var seasons = root.get_node("Seasons")
	seasons.show_snow(float(a.snow) if a.has("snow") else seasons.snow_at(place))
	map.get_node("Ambience").set_atmosphere(load("res://data/world/light/%s.tres" % a.atmosphere))
	map.enter(player)
	player.health.invulnerable = true
	camera.make_current()
	if a.has("quality"):
		root.get_node("Settings").set_quality(int(a.quality))
	if a.has("calm"):
		for enemy: Node3D in get_nodes_in_group(&"enemies"):
			enemy.global_position.y -= 60.0
			enemy.set_physics_process(false)
	await _wait(40)
	print("NEVE ", seasons.snow_shown)
	match a.do:
		"walk": await _walk()
		"tree": await _tree()
		"kill": await _kill()
		"grass": await _grass()
		"worn": await _worn()
		_: await _idle()
	quit()


func _walk() -> void:
	_go_to(_open_spot())
	await _wait(20)
	await _hold(["move_right"], 1.2)
	await _hold(["move_right", "move_down"], 0.8)
	await _hold(["move_down"], 0.5)
	await _hold(["move_left"], 1.3)
	await _shot("cammina")
	Input.action_press("move_left")
	Input.action_press("move_up")
	await _wait(6)
	player.dodge()
	await _wait(12)
	await _shot("rotola")
	await _wait(40)
	Input.action_release("move_left")
	Input.action_release("move_up")
	await _hold(["move_right"], 1.6)
	await _wait(30)
	await _shot("dopo")


func _tree() -> void:
	var best: Node3D = null
	for node: Node3D in map.find_children("*", "ResourceNode", true, false):
		if node.falls and "tree_fir.tscn" in node.scene_file_path and node.global_position.length() < 26.0 \
				and (best == null or _crowd(node) < _crowd(best)):
			best = node
	var at := best.global_position
	_go_to(at + Vector3(-1.2, 0.0, 1.0))
	for enemy in get_nodes_in_group(&"enemies"):
		enemy.set_physics_process(false)
	await _wait(40)
	await _shot("albero_prima")
	best.hit(player.global_position)
	await _wait(14)
	await _shot("albero_colpo")
	await _wait(50)
	best.hit(player.global_position)
	await _wait(70)
	await _shot("albero_due")
	best.hits = 1
	best.hit(player.global_position)
	await _wait(150)
	await _shot("albero_cade")
	await _wait(150)
	await _shot("albero_dopo")


## Nei tumuli: un nemico per tipo, stanza dopo stanza, abbattuto e fotografato (--place=barrow_nameless --who=king).
func _tomb(world: Node3D) -> void:
	load("res://game/world/barrow/barrow.gd").next_seed = int(a.seed)
	map = load("res://game/world/barrow/%s.tscn" % a.place).instantiate()
	world.add_child(map)
	map.enter(player)
	player.health.invulnerable = true
	camera.make_current()
	var seen := {}
	for i in map.rooms.size():
		var room = map.rooms[i]
		if i > 0 and map.doors[i - 1]:
			map.doors[i - 1].open(true)
		map.here = i
		map._show_rooms()
		for enemy in room.find_children("*", "CharacterBody3D", true, false):
			var kind: String = enemy.scene_file_path.get_file().get_basename()
			if seen.has(kind) or (a.who != "" and not a.who in kind) or seen.size() >= 3 or not enemy.is_in_group(&"enemies"):
				continue
			seen[kind] = true
			enemy.asleep = false
			enemy.set_physics_process(false)
			enemy.get_node("Shape").disabled = true
			if "king" in kind:                  # già fuori dal sarcofago, coi bracieri accesi
				room.set_physics_process(false)
				for flame in room.flames.size():
					room.light_flame(flame, 0.1)
				enemy.visible = true
				enemy.process_mode = Node.PROCESS_MODE_INHERIT
				enemy.global_position = room.to_global(room.CENTER + Vector3(-1.0, 0.0, 3.5))
				enemy.home = enemy.global_position
			_go_to(enemy.global_position + Vector3(1.7, 0.0, 0.5))
			await _wait(260)                    # la stanza si accende piano
			enemy.health.attacker = player
			enemy.health.damage(99999.0, player.global_position)
			for step in [6, 12, 14, 16, 22, 90]:
				await _wait(step)
				await _shot(kind)
			enemy._vanish()
			await _wait(34)
			await _shot(kind)


## Neve addosso, gambe imbiancate, sporco: gli stati messi a mano, uno per foto; poi una capriola con la neve addosso.
func _worn() -> void:
	_go_to(_open_spot())
	var w: Node = player.get_node(^"Weathering")
	await _wait(30)
	for state: Array in [["neve_mezza", 0.5, 0.0, 0.0], ["neve", 1.0, 1.0, 0.0], ["gambe", 0.0, 1.0, 0.0], ["sporco", 0.0, 0.0, 1.0], ["sporco_mezzo", 0.0, 0.0, 0.45]]:
		w.snow = state[1]
		w.legs = state[2]
		w.dirt = state[3]
		await _wait(8)
		await _shot(state[0])
	w.snow = 1.0
	Input.action_press("move_left")
	await _wait(10)
	player.dodge()
	await _wait(9)
	await _shot("scrolla")
	Input.action_release("move_left")
	await _wait(100)
	await _shot("fiato")


## Fra le felci più fitte: prima, camminandoci in mezzo, dopo.
func _grass() -> void:
	var best := Vector3.ZERO
	var most := -1
	var spots: Array[Vector3] = []
	for id: int in map.terrain.assets.mesh_list.size():
		var held: Dictionary = map.terrain.data.get_region(Vector2i.ZERO).instances if map.terrain.data.get_region(Vector2i.ZERO) else {}
		for cell: Vector2i in held.get(id, {}):
			for t: Transform3D in held[id][cell][0]:
				spots.append(t.origin)
	var ball := SphereShape3D.new()
	ball.radius = 2.2
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = ball
	for p in spots:
		query.transform.origin = p + Vector3.UP
		var walls := player.get_world_3d().direct_space_state.intersect_shape(query, 8).filter(func(h: Dictionary) -> bool: return h.collider is StaticBody3D and not h.collider is Terrain3D)
		var n := spots.filter(func(q: Vector3) -> bool: return q.distance_squared_to(p) < 5.0).size() - walls.size() * 20
		if n > most and p.length() < 24.0:
			most = n
			best = p
	print("FELCI ", spots.size(), " attorno ", most, " ", best)
	_go_to(best + Vector3(-2.0, 0.0, 0.0))
	await _wait(30)
	await _shot("felci_prima")
	for i in 4:
		await _hold(["move_right"], 0.8)
		await _hold(["move_left"], 0.8)
	await _hold(["move_left"], 0.6)
	await _shot("felci_dopo")


func _kill() -> void:
	var seen := {}
	for enemy: Node3D in get_nodes_in_group(&"enemies"):
		var kind: String = enemy.scene_file_path.get_file().get_basename()
		if seen.has(kind) or (a.who != "" and not a.who in kind):
			continue
		seen[kind] = true
		for other: Node3D in get_nodes_in_group(&"enemies"):   # gli altri stanno lontani dalla foto
			if other != enemy and other.global_position.distance_to(enemy.global_position) < 30.0:
				other.global_position.y -= 50.0
				other.process_mode = Node.PROCESS_MODE_DISABLED
		_go_to(enemy.global_position + Vector3(1.7, 0.0, 0.5))
		await _wait(30)
		if a.has("reload"):                      # già morto, come quando si riapre la partita
			var saved := {loot = [["res://data/items/resources/res_bone_base.tres", 2]], corpse = [enemy.global_position.x, enemy.global_position.z, 0.7]}
			enemy.restore_corpse(saved)
			await _wait(30)
			await _shot(kind)
			continue
		enemy.health.damage(1.0, player.global_position)
		await _wait(6)
		enemy.health.attacker = player
		enemy.health.damage(9999.0, player.global_position)
		for step in [6, 12, 14, 16, 22, 70]:
			await _wait(step)
			await _shot(kind)
		enemy._vanish()
		await _wait(34)
		await _shot(kind)
		if seen.size() >= 3:
			return


func _idle() -> void:
	_go_to(_open_spot())
	if a.has("off"):
		for light: Light3D in root.find_children("*", "OmniLight3D", true, false):
			if a.off == "luci":
				light.visible = false
		if a.off == "segni":
			map.terrain.material.set_shader_param(&"marks_deep", 0.0)
			map.terrain.material.set_shader_param(&"marks_relief", 0.0)
	for i in 4:
		await _wait(int(a.get("every", "120")))
		await _shot("fermo")


## Un posto libero vicino al centro: niente corpi solidi entro 7 m, suolo quasi piano.
func _open_spot() -> Vector3:
	var ball := SphereShape3D.new()
	ball.radius = 7.0
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = ball
	var space := player.get_world_3d().direct_space_state
	var ground = load("res://game/world/terrain/ground.gd")
	var best := Vector3.ZERO
	var score := INF
	for x in range(-20, 21, 4):
		for z in range(-20, 21, 4):
			var p := Vector3(x, 0, z)
			p.y = ground.height(map.terrain.data, p)
			query.transform = Transform3D(Basis(), p + Vector3.UP + Vector3.BACK * 2.0)
			var hit := space.intersect_shape(query, 32).filter(func(h: Dictionary) -> bool: return h.collider is StaticBody3D and not h.collider is Terrain3D)
			var tilt := 0.0
			for side in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
				tilt += absf(ground.height(map.terrain.data, p + side * 4.0) - p.y)
			var s := p.length() * 0.05 + hit.size() * 2.0 + tilt * 1.5
			if s < score:
				score = s
				best = p
	print("POSTO ", best, " voto ", score)
	return best


func _crowd(node: Node3D) -> float:
	var n := 0.0
	for body: Node3D in map.find_children("*", "StaticBody3D", true, false):
		n += maxf(8.0 - body.global_position.distance_to(node.global_position), 0.0)
	return n


func _go_to(p: Vector3) -> void:
	player.global_position = Vector3(p.x, load("res://game/world/terrain/ground.gd").height(map.terrain.data, p) + 0.1, p.z) if map.terrain else p + Vector3.UP * 0.1
	camera.call(&"snap")


func _hold(actions: Array, seconds: float) -> void:
	for x in actions:
		Input.action_press(x)
	await _wait(roundi(seconds * 60))
	for x in actions:
		Input.action_release(x)


func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame


func _shot(what: String) -> void:
	await process_frame
	await process_frame
	root.get_texture().get_image().save_png("%s/%s%s_%02d_%s.png" % [a.out, a.name, a.place, shots, what])
	shots += 1
	print("FOTO ", what)
