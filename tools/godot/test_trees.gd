extends SceneTree
## Prova headless degli alberi fatti da script (tree_node.gd, felling.gd; docs/gameplay.md → «Abbattere un albero»). Per ogni specie:
## lo stesso posto dà sempre lo stesso albero e insieme sono vari, sotto la chioma c'è il suo tappeto, la tacca cresce a ogni colpo e i
## rami si scuotono, resta il suo ceppo, la caduta finisce, gira alla larga dai muri e da chi taglia, chi ci cammina dentro la fa sparire
## prima, e lo stato torna dal salvataggio. Una specie nuova entra da sola.
## timeout 150 Godot_Game_Engine_4.7.2_console.exe --headless --path . --fixed-fps 60 --script tools/godot/test_trees.gd
## Deve dare `TREES ok`.

const WORLD := "res://game/world/"
const PLACE := "res://data/places/place_pine_forest.tres"

var _bad := 0
var _map: Node3D
var _player: CharacterBody3D
var _group: Node


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var save := root.get_node(^"SaveGame")
	save.path = "user://test_trees/character.json"
	save.enabled = false
	seed(5)
	var kinds: Array[PackedScene] = []
	for folder in DirAccess.get_directories_at(WORLD):
		for file in DirAccess.get_files_at(WORLD + folder) if folder.begins_with("tree_") else PackedStringArray():
			if file.ends_with(".tscn"):
				var scene: PackedScene = load(WORLD + folder + "/" + file)
				var tree := scene.instantiate()
				if &"butt" in tree:
					kinds.append(scene)
				tree.free()
	_check(not kinds.is_empty(), "specie trovate: %d" % kinds.size())
	for kind in kinds:
		_variety(kind)
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	_player = load("res://game/player/player.tscn").instantiate()
	world.add_child(_player)
	await process_frame
	for kind in kinds:
		await _in_the_land(kind)
	print("TREES ok" if _bad == 0 else "TREES %d errori" % _bad)
	quit(0 if _bad == 0 else 1)


func _check(ok: bool, what: String) -> void:
	print("ok   " if ok else "NO   ", what)
	if not ok:
		_bad += 1


func _file(kind: PackedScene) -> String:
	return kind.resource_path.get_file()


## Forma, specchio e giro vengono dal posto.
func _variety(kind: PackedScene) -> void:
	print("== " + _file(kind))
	var seen := {}
	var most := 0.0
	var same := true
	for i in 60:
		var twins: Array[String] = []
		for again in 2:
			var tree: Node3D = kind.instantiate()
			tree.position = Vector3(i * 3.7, 0.0, i * 1.3)
			tree.rotation.y = i * 0.7
			root.add_child(tree)
			most = maxf(most, absf(tree.rotation.y))
			twins.append("%s %s" % [tree._tree.mesh, tree.get_node(^"Model").scale.x])
			tree.free()
		same = same and twins[0] == twins[1]
		seen[twins[0]] = true
	var tree: Node3D = kind.instantiate()
	root.add_child(tree)
	_check(seen.size() == tree.looks.size() * (2 if tree.mirrors else 1), "si vedono tutte le forme%s (%d)" % [", dritte e specchiate" if tree.mirrors else "", seen.size()])
	_check(same and most <= tree.TURN + 0.001, "lo stesso posto dà lo stesso albero, girato al più di %.2f" % most)
	var surfaces: int = tree._tree.mesh.get_surface_count()
	_check((_file(kind) in load("res://game/world/ambience/snow_lay.gd").LEAFY) == (surfaces > 1), "sta fra gli alberi con la chioma (SnowLay.LEAFY) solo se ha le fronde")
	var girth: Variant = tree._tree.get_active_material(surfaces - 1).get_shader_parameter(&"girth")   # non scritto = quello dell'abete, nello shader
	_check(is_equal_approx(girth if girth else 0.19, tree.hit_radius), "la tacca è larga quanto il tronco (%.2f)" % tree.hit_radius)
	tree.free()


func _in_the_land(kind: PackedScene) -> void:
	print("== nel bosco: " + _file(kind))
	_map = load(PLACE).map_scene.instantiate()
	var props := _map.get_node(^"Props")
	props.landmarks = [] as Array[PackedScene]
	props.ruins = [] as Array[PackedScene]
	load("res://game/world/zones/zone_rules.gd").prepare(_map, load(PLACE))
	current_scene.add_child(_map)
	_group = _map.get_node(^"Props/Trees")
	for body: Variant in props.find_children("*", "StaticBody3D", true, false):
		if is_instance_valid(body) and body.global_position.length() < 16.0:
			body.free()
	var spots: Array[Vector3] = [Vector3(-8, 0, 0), Vector3(0, 0, 0), Vector3(8, 0, 0), Vector3(0, 0, 8), Vector3(5, 0, 8)]
	var trees: Array = spots.map(func(p: Vector3) -> Node3D: return _plant(kind, p))
	_map.lay_snow()
	_map.enter(_player)
	for foe in get_nodes_in_group(&"enemies"):
		foe.free()
	for i in 5:
		await physics_frame
	_litter(trees[0])
	await _cut(trees[0])
	await _by_a_wall(trees[1])
	await _walked_into(trees[2])
	_from_the_save(trees[3], trees[4])
	_map.free()


func _plant(kind: PackedScene, p: Vector3) -> Node3D:
	var tree: Node3D = kind.instantiate()
	tree.position = Vector3(p.x, load("res://game/world/terrain/ground.gd").height(_map.terrain.data, p), p.z)
	_group.add_child(tree)
	return tree


## Quello che lo shader del terreno mostra sotto il tronco: legge i pesi un po' più in là, secondo le dune.
func _litter(tree: Node3D) -> void:
	var data: Terrain3DData = _map.terrain.data
	var cover: Script = load("res://game/world/terrain/ground_cover.gd")
	var dune: Color = load("res://game/world/terrain/ground_maps.gd").dune_at(cover.DRIFT.get_image(), tree.global_position.x, tree.global_position.z)
	var read: Vector3 = (tree.global_position + Vector3(dune.g - 0.5, 0.0, dune.b - 0.5) * cover.EDGE_WOBBLE).round()
	var shown := data.get_control_overlay_id(read) if data.get_control_blend(read) > 0.5 else data.get_control_base_id(read)
	_check(shown == tree.litter_id, "sotto il tronco si vede il suo tappeto (%d)" % shown)


func _cut(tree: Node3D) -> void:
	var from := tree.global_position + Vector3(0.2, 0.0, 0.95)
	var full: int = tree.hits
	var left: Array[int] = []
	var stumps: Array[Node3D] = []
	var notch: Array[float] = []
	var shaken := true
	var mirror: float = tree.get_node(^"Model").scale.x
	tree.struck.connect(func(n: int) -> void: left.append(n))
	tree.depleted.connect(func(s: Node3D) -> void: stumps.append(s))
	for i in full:
		if i > 0:
			notch.append(tree._tree.get_instance_shader_parameter(&"chop"))
		var calm: float = tree._speed
		tree.hit(from)
		shaken = shaken and (i == full - 1 or tree._speed > calm + 1.0)
		await _frames(20)
	_check(range(full - 1, 0, -1) == left, "un segnale a ogni colpo: %s" % [left])
	_check(range(1, full).all(func(i: int) -> bool: return is_equal_approx(notch[i - 1], float(i) / full)), "la tacca cresce a ogni colpo: %s" % [notch])
	_check(shaken, "a ogni colpo i rami si scuotono")
	_check(stumps.size() == 1 and stumps[0].is_in_group(&"stump") and stumps[0].get_node(^"Model").scale.x == mirror, "resta il suo ceppo, girato come lui")
	var fell := _falling()
	_check(fell != null and fell.way.dot((fell._root - from).normalized()) > 0.0, "cade dalla parte opposta a chi taglia")
	var frames := await _gone(fell)
	_check(frames < 60 * 12, "e dopo %.1f s se n'è andato" % (frames / 60.0))


## Un muro dove cadrebbe: gira alla larga.
func _by_a_wall(tree: Node3D) -> void:
	var at := tree.global_position
	var blocked := Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(tree.WAYS_DEG[0]))
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(1.6, 3.0, 0.3)
	wall.add_child(shape)
	_map.add_child(wall)
	wall.look_at_from_position(at + blocked * minf(3.0, tree.lying.z) + Vector3.UP, at + Vector3.UP)
	for i in 3:
		await physics_frame
	tree.hits = 1
	tree.hit(at + Vector3.BACK)
	var fell := _falling()
	_check(fell.way.angle_to(blocked) > deg_to_rad(30.0) and fell.way.z < 0.3, "un muro davanti: cade da un'altra parte (%.0f°)" % rad_to_deg(fell.way.angle_to(blocked)))
	wall.free()
	await _gone(fell)


## Chi cammina nel tronco a terra non ci passa attraverso a lungo: sprofonda subito.
func _walked_into(tree: Node3D) -> void:
	_player.global_position = tree.global_position + Vector3(0.0, 0.0, 9.0)
	tree.hits = 1
	tree.hit(tree.global_position + Vector3.BACK)
	var fell := _falling()
	await _frames(ceili((fell.LAND + 0.5) * 60.0))
	_player.global_position = fell._rest_at + fell.way * 2.0
	var sink: float = fell.SINK
	var frames := await _gone(fell)
	_check(frames < (sink + 0.5) * 60.0, "ci si cammina dentro: sprofonda subito (%.1f s)" % (frames / 60.0))


func _from_the_save(half: Node3D, tree: Node3D) -> void:
	var full: int = half.hits
	half.restore_hits(full - 1)
	_check(is_equal_approx(half._tree.get_instance_shader_parameter(&"chop"), 1.0 / full), "ritrovato a metà ha la sua tacca")
	var stump: Node3D = tree.restore_cut()
	var mesh: Node = stump.find_children("*", "MeshInstance3D", true, false)[0]
	_check(stump.scene_file_path == tree.stump.resource_path and mesh.get_instance_shader_parameter(&"cut_new") in [null, 0.0], "ritrovato tagliato è un ceppo vecchio")


func _falling() -> Node3D:
	for node in _group.get_children():
		if node.name.ends_with("Falling"):
			return node
	return null


## Quanti fotogrammi finché sparisce.
func _gone(fell: Node3D) -> int:
	var frames := 0
	while is_instance_valid(fell) and frames < 2000:
		await process_frame
		frames += 1
	return frames


func _frames(n: int) -> void:
	for i in n:
		await process_frame
