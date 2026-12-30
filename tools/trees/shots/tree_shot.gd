extends SceneTree
## Foto, filmati e misure degli alberi (game/systems/harvest/tree_node.gd) dentro il gioco vero, senza toccare il salvataggio. Si lancia
## con shots.sh, che spiega i modi. `--tree=` scena della specie, `--today=` albero di confronto. Tolto `map`, la terra si sgombera
## attorno all'arrivo e ci si mettono gli alberi di prova prima di posare neve e aghi: come nel gioco.
## Niente nomi di classi del gioco: uno script lanciato così si compila prima dei suoi autoload.

const Lens := Vector3(0.0, 9.58, 8.03)     ## da dove guarda la camera di gioco

var a := {mode = "row", place = "pine_forest", atmosphere = "overcast", snow = "0", out = "", tree = "res://game/world/tree_fir/tree_fir.tscn",
		today = "res://game/world/tree_pine/tree_pine.tscn", seed = "7"}
var map: Node3D
var level: Script                      ## Ground
var player: CharacterBody3D
var camera: Camera3D
var at := Vector3(0, 0, 4)
var trees: Array[Node3D] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		var p := arg.trim_prefix("--").split("=")
		a[p[0]] = p[1] if p.size() > 1 else "si"
	if a.has("at"):
		at = Vector3(float(a.at.get_slice(",", 0)), 0, float(a.at.get_slice(",", 1)))
	var save := root.get_node(^"SaveGame")
	save.path = "user://tree_shot/character.json"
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
	world.add_child(camera)
	await process_frame
	player.inventory.grow_to(30)
	for part: String in ["helmet", "coat", "bracers", "trousers", "boots"]:
		var wear: Resource = load("res://data/items/wear/wear_%s_hunter.tres" % part)
		player.inventory.add_item(wear, 1)
		player.wear_item(wear)
	player.inventory.add_item(load("res://data/items/tools/tool_axe_base.tres"), 1)
	level = load("res://game/world/terrain/ground.gd")
	var place: Resource = load("res://data/places/place_%s.tres" % a.place)
	map = place.map_scene.instantiate()
	var props := map.get_node(^"Props")
	var pools := 0.0
	if a.mode != "map":
		props.landmarks = [] as Array[PackedScene]
		props.ruins = [] as Array[PackedScene]
		pools = props.ground_pools
		props.ground_pools = 0.0           # le ombre di contatto degli alberi che si tolgono resterebbero a terra
	load("res://game/world/zones/zone_rules.gd").prepare(map, place)
	world.add_child(map)
	load("res://game/world/ambience/snow_skin.gd").apply(map)
	if a.mode != "map":
		for body: Node3D in props.find_children("*", "StaticBody3D", true, false):
			if body.global_position.distance_to(at) < 26.0:
				body.queue_free()
		call("_plant_" + a.mode)
		props.ground_tint = Color.WHITE
		props.ground_patches = 0.0
		props.ground_pools = pools
		props._shade_ground(map.terrain.data, Array(trees.map(func(t: Node3D) -> Vector3: return t.position), TYPE_VECTOR3, &"", null), [] as Array[Vector3])
	map.lay_snow()
	root.get_node(^"Seasons").show_snow(float(a.snow))
	map.get_node(^"Ambience").set_atmosphere(load("res://data/world/light/%s.tres" % a.atmosphere))
	map.enter(player)
	player.health.invulnerable = true
	for foe in get_nodes_in_group(&"enemies"):
		foe.queue_free()
	camera.make_current()
	await call("_shoot_" + a.mode)
	quit()


func ground(p: Vector3) -> Vector3:
	return Vector3(p.x, level.height(map.terrain.data, p), p.z)


## Un albero di prova in `p`, dritto e non specchiato; `look` ≥ 0 sceglie la forma.
func plant(path: String, p: Vector3, look := -1) -> Node3D:
	var tree: Node3D = load(path).instantiate()
	if look >= 0:
		tree.looks = [tree.looks[look]] as Array[PackedScene]
	tree.position = ground(p)
	map.get_node(^"Props").get_child(0).add_child(tree)
	tree.rotation.y = 0.0
	tree.get_node(^"Model").scale.x = 1.0
	trees.append(tree)
	return tree


func wait(frames: int) -> void:
	for i in frames:
		await process_frame


func stand(p: Vector3) -> void:
	player.global_position = ground(p) + Vector3.UP * 0.05
	camera.call(&"snap")


func shot(name: String) -> void:
	root.get_texture().get_image().save_png("%s/%s_%s.png" % [a.out, a.mode, name])


func film(i: int) -> void:
	root.get_texture().get_image().save_jpg("%s/f%04d.jpg" % [a.out, i], 0.92)


func lens() -> Camera3D:
	var c := Camera3D.new()
	c.fov = 40.0
	current_scene.add_child(c)
	c.make_current()
	return c


## Dalla direzione della camera di gioco, a `far` metri da `p`.
func aim(c: Camera3D, p: Vector3, far: float, from := Lens) -> void:
	c.look_at_from_position(p + from.normalized() * far, p)


func looks() -> int:
	var one: Node = load(a.tree).instantiate()
	var n: int = one.looks.size()
	one.free()
	return n


# --- in fila: l'albero di confronto e tutte le forme della specie

func _plant_row() -> void:
	var n := looks()
	if a.today != "":
		plant(a.today, at + Vector3(-2.1 * n, 0, -0.2))
	for i in n:
		plant(a.tree, at + Vector3(4.2 * (i + 1) - 2.1 * n, 0, -0.2), i)


func _shoot_row() -> void:
	stand(at + Vector3(0, 0, -2.6))
	await wait(100)
	shot("gioco")


# --- a terra: tronchi stesi e ossa, posati come fa ZoneProps; dalla camera di gioco, poi ognuno da vicino e di fianco

func _plant_low() -> void:
	var n := looks()
	for i in n:
		var tree := plant(a.tree, at + Vector3((i - (n - 1) * 0.5) * float(a.get("gap", "3.6")), 0, 0.8 * (i % 2)), i)
		level.settle(tree, map.terrain.data, tree.position, deg_to_rad(float(a.get("yaw", "0")) + 34.0 * (i - 1)), 1.0, true, true)


func _shoot_low() -> void:
	stand(at + Vector3(0, 0, -1.8))
	await wait(100)
	shot("gioco")
	stand(at + Vector3(16, 0, 0))
	var c := lens()
	for i in trees.size():
		for view: Array in [["sopra", Lens, 3.6], ["fianco", Vector3(0.5, 0.35, 1.0), 2.8]]:
			aim(c, trees[i].global_position + Vector3(0, 0.2, 0), view[2] * float(a.get("near", "1")), view[1])
			await wait(16)
			shot("%s_%d" % [view[0], i])


# --- da vicino: piede, centro, cima; e l'attacco delle fronde ai rami da tre lati

func _plant_close() -> void:
	for i in looks():
		plant(a.tree, at + Vector3((i - 1) * 5.5, 0, 0), i)


func _shoot_close() -> void:
	stand(at + Vector3(14, 0, 0))
	var c := lens()
	var side := Vector3(0.35, 0.32, 1.0)
	for view: Array in [["piede", Vector3(0, 0.55, 0), 4.2, Lens], ["centro", Vector3(0, 2.6, 0), 6.0, Lens], ["cima", Vector3(0, 4.6, 0), 5.0, Lens],
			["ramo_sx", Vector3(-0.75, 2.3, 0.3), 2.6, Lens], ["ramo_dx", Vector3(0.75, 2.9, 0.3), 2.6, Lens], ["ramo_lato", Vector3(0.2, 2.4, 0.5), 3.0, side]]:
		for i in trees.size():
			aim(c, trees[i].global_position + view[1], view[2], view[3])
			await wait(25)
			shot("%s_%d" % [view[0], i])


# --- la tacca ai tre colpi, il ceppo appena tagliato e quello ritrovato dal salvataggio

func _plant_notch() -> void:
	for i in 5:
		plant(a.tree, at + Vector3((i - 2) * 3.4, 0, 0), 0)


func _shoot_notch() -> void:
	var spots := trees.map(func(t: Node3D) -> Vector3: return t.global_position)
	for i in 3:
		trees[i].restore_hits(3 - i)
		trees[i]._tree.set_instance_shader_parameter(&"cut_new", 1.0)   # come mentre si taglia
	trees[3]._bitten = true                # come appena abbattuto
	trees[3].restore_cut()
	trees[4].restore_cut()
	stand(at + Vector3(0, 0, -1.6))
	await wait(60)
	shot("gioco")
	stand(at + Vector3(16, 0, 0))
	var c := lens()
	for i in 5:
		aim(c, spots[i] + Vector3(0, 0.55, 0), float(a.get("near", "1.7")))
		await wait(14)
		shot(str(i))


# --- filmato del vento: aria calma, raffica, calma. Con --fixed-fps 30

func _plant_wind() -> void:
	_plant_row()


func _shoot_wind() -> void:
	stand(at + Vector3(0, 0, 1.2))
	if a.has("near"):
		aim(lens(), trees[1].global_position + Vector3(0.5, 2.5, 0.3), 3.4)
	var wind := map.get_node(^"Ambience/Wind")
	await wait(45)
	for i in 330:
		var t := i / 30.0
		wind._test_gust = smoothstep(1.5, 4.0, t) - smoothstep(6.0, 9.5, t)
		await process_frame
		film(i)


# --- filmato del PG che abbatte l'albero con la sua accetta. Con --fixed-fps 30

func _plant_chop() -> void:
	plant(a.tree, at, int(a.get("look", "0")))
	for off: Vector3 in [Vector3(-4.6, 0, -2.2), Vector3(4.9, 0, -3.4), Vector3(-5.2, 0, 3.0)]:
		plant(a.tree, at + off)
	trees[0].rotation.y = float(a.get("yaw", "0"))
	if a.has("mirror"):
		trees[0].get_node(^"Model").scale.x = -1.0


func _shoot_chop() -> void:
	var from := deg_to_rad(float(a.get("from", "0")))
	stand(at + Vector3(sin(from), 0, cos(from)) * 0.95)
	player.visual.rotation.y = from
	if trees[0].tier > 1:                      # la quercia non cede all'accetta di pietra
		player.inventory.add_item(load("res://data/items/tools/tool_axe_iron.tres"), 1)
	var spot := trees[0].global_position
	if a.has("near"):
		aim(lens(), spot + Vector3(float(a.get("nx", "0")), float(a.get("ny", "0.7")), float(a.get("nz", "0"))), float(a.near) if a.near != "si" else 3.2)
	await wait(60)
	trees[0].depleted.connect(func(_stump: Node3D) -> void: player._gather_pressed = false; player.gathering = false)
	var only: PackedStringArray = a.get("only", "").split(",", false)
	for i in int(a.get("frames", "420")):
		if i == 15:
			player.gathering = true
			player._gather_pressed = true
			player.gather()
		if a.has("walk") and i == int(a.walk):     # poi va verso il tronco a terra
			player.global_position = ground(spot + Vector3(float(a.get("wx", "-1")), 0, float(a.get("wz", "-2"))))
		await process_frame
		if only.is_empty() or str(i) in only:
			film(i)


# --- la terra com'è, dove gli alberi sono più fitti

func _shoot_map() -> void:
	var all := map.find_children("*", "Node3D", true, false).filter(func(n: Node3D) -> bool: return a.only in n.scene_file_path if a.has("only") else n.get(&"falls") == true)
	var spots := []
	for tree: Node3D in all:
		var near := 0
		for other: Node3D in all:
			var d := other.global_position - tree.global_position
			near += int(absf(d.x) < 9.0 and d.z > -7.0 and d.z < 5.0)
		spots.append([near, tree.global_position + Vector3(2.0, 0, 1.4)])
	spots.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
	if a.has("near"):                          # il piede di ogni albero, da vicino
		stand(Vector3(0, 0, 4))
		var c := lens()
		for i in mini(int(a.get("n", "3")), all.size()):
			aim(c, all[i].global_position + Vector3(0, 0.3, 0), float(a.near) if a.near != "si" else 3.0)
			await wait(20)
			shot("piede_%s_%s_%02d" % [a.place, a.atmosphere, i])
		return
	var seen: Array[Vector3] = []
	for spot: Array in spots:
		if seen.size() < int(a.get("n", "3")) and seen.all(func(o: Vector3) -> bool: return o.distance_to(spot[1]) > 11.0):
			seen.append(spot[1])
			stand(spot[1])
			await wait(60)
			shot("%s_%s_%d" % [a.place, a.atmosphere, seen.size() - 1])


# --- millisecondi di GPU di 40 alberi per tipo, stessa scena, a turno

func _plant_cost() -> void:
	pass


func _shoot_cost() -> void:
	Engine.max_fps = 0
	var view := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(view, true)
	root.scaling_3d_scale = 2.0
	root.msaa_3d = Viewport.MSAA_2X
	stand(at)
	var sets: Array[Node3D] = []
	var names: PackedStringArray = ["vuoto", "confronto"]
	for i in looks():
		names.append("forma %d" % i)
	for k in names.size():
		var group := Node3D.new()
		current_scene.add_child(group)
		var dice := RandomNumberGenerator.new()
		dice.seed = 3
		for i in 40 if k > 0 else 0:
			var tree := plant(a.today if k == 1 else a.tree, at + Vector3(((i % 8) - 3.5) * 2.3 + dice.randf_range(-0.4, 0.4), 0, 4.2 - (i / 8) * 2.6 + dice.randf_range(-0.4, 0.4)), k - 2)
			tree.rotation.y = dice.randf_range(-0.6, 0.6)
			tree.reparent(group)
		sets.append(group)
	var times := names.duplicate() as Array
	for k in names.size():
		times[k] = []
	for turn in 6:
		for k in names.size():
			for j in names.size():
				sets[j].visible = j == k
			await wait(25)
			var sum := 0.0
			for i in 60:
				await process_frame
				sum += RenderingServer.viewport_get_measured_render_time_gpu(view)
			times[k].append(sum / 60.0)
			if turn == 0:
				shot(names[k].replace(" ", "_"))
	for k in names.size():
		times[k].sort()
		print("COSTO %s: %.2f ms (%.2f–%.2f)" % [names[k], (times[k][2] + times[k][3]) * 0.5, times[k][0], times[k][5]])
