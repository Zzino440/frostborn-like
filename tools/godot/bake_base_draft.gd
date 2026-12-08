extends SceneTree
## Prima bozza della base, da ritoccare a mano nell'editor (Terrain3D per terreno e texture, alberi e rocce spostabili):
## radura al centro col punto di partenza, sentiero di terra che scende a sud fino alla nebbia, bosco tutto intorno
## più fitto verso i bordi e al nord, colline basse, terreno piatto sotto la nebbia.
## Salva il terreno in game/world/base/terrain_data/ e alberi e rocce come nodi in base.tscn.
## Rifiuta di partire se il terreno esiste già (cancellerebbe i ritocchi): --force per rifarlo da capo.
##   Godot_Game_Engine_4.7.2_console.exe --headless --path . --script tools/godot/bake_base_draft.gd [-- --force]

const SCENE := "res://game/world/base/base.tscn"
const DATA_DIR := "res://game/world/base/terrain_data"
const TREE := preload("res://game/world/tree_pine/tree_pine.tscn")
const ROCK := preload("res://game/world/rock/rock.tscn")
const GRASS := 0
const DIRT := 1
const FOREST := 2
const SEED := 11
const PAINT_HALF := 64          ## lato/2 dell'area dipinta (m), oltre la nebbia
const FLAT_FROM := 42.0         ## da qui verso l'esterno il terreno scende a quota 0 (sotto la nebbia)
const CLEARING := 13.0          ## raggio della radura centrale
const HILL_HEIGHT := 2.2
const TREE_SPACING := 4.2
const TREES_UNTIL := 46.0       ## alberi fino all'inizio della nebbia (più in là spunterebbero sopra)

var _forest := FastNoiseLite.new()
var _hills := FastNoiseLite.new()
var _jitter := FastNoiseLite.new()


func _initialize() -> void:
	var force := "--force" in OS.get_cmdline_user_args()
	if not force and DirAccess.dir_exists_absolute(DATA_DIR) and not DirAccess.get_files_at(DATA_DIR).is_empty():
		printerr("Il terreno della base esiste già (%s): rilancia con -- --force per sovrascrivere i ritocchi." % DATA_DIR)
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(DATA_DIR)
	for n in [_forest, _hills, _jitter]:
		n.seed = SEED
	_forest.frequency = 0.03
	_hills.frequency = 0.015
	_jitter.frequency = 0.25

	var base: Node3D = load(SCENE).instantiate()
	root.add_child(base)
	await process_frame
	var t: Terrain3D = base.get_node("Terrain3D")
	if t.get_region_size() != 128:
		t.change_region_size(128)
	for v in [Vector3(1, 0, 1), Vector3(-1, 0, 1), Vector3(1, 0, -1), Vector3(-1, 0, -1)]:
		if not t.data.has_regionp(v):
			t.data.add_region_blankp(v)
	_paint(t.data)
	t.data.update_maps()
	t.data.save_directory(DATA_DIR)

	for group in ["Props/Trees", "Props/Rocks"]:
		for c in base.get_node(group).get_children():
			c.free()
	_place_trees(base, t.data)
	_place_rocks(base, t.data)
	base.get_node("SpawnPoint").position = Vector3(0, 0, 4)

	var packed := PackedScene.new()
	packed.pack(base)
	var err := ResourceSaver.save(packed, SCENE)
	# In headless il materiale del terreno si salva con tutti i parametri dello shader a null e perde world_background:
	# si rimette com'era scritto a mano.
	var text := FileAccess.get_file_as_string(SCENE)
	var fix := RegEx.create_from_string("_shader_parameters = \\{[^}]*\\}")
	FileAccess.open(SCENE, FileAccess.WRITE).store_string(fix.sub(text, "world_background = 1"))
	print("Base: %d regioni, %d alberi, %d rocce, salvataggio scena: %s" % [
		t.data.get_region_count(), base.get_node("Props/Trees").get_child_count(),
		base.get_node("Props/Rocks").get_child_count(), error_string(err)])
	quit(0 if err == OK else 1)


func _dist(x: float, z: float) -> float:
	return maxf(absf(x), absf(z))


## Centro del sentiero (x) a una certa z: parte dalla radura e scende verso sud (z positiva).
func _path_x(z: float) -> float:
	return 5.0 * sin(z * 0.07) + 2.0 * sin(z * 0.16 + 1.3)


## 0..1: quanto un punto è sentiero. Solo a sud della radura.
func _path_weight(x: float, z: float) -> float:
	if z < -2.0:
		return 0.0
	var d := absf(x - _path_x(z)) + _jitter.get_noise_2d(x * 1.7, z * 1.7) * 0.6
	return smoothstep(2.8, 1.3, d) * smoothstep(-2.0, 6.0, z)


## > 0 bosco, < 0 prato. Niente bosco nella radura, più fitto verso i bordi e al nord.
func _forest_value(x: float, z: float) -> float:
	var r := Vector2(x, z).length()
	return _forest.get_noise_2d(x, z) * 0.6 + (r - 27.0) / 20.0 - z / 90.0 \
		+ _jitter.get_noise_2d(x, z) * 0.05


func _forest_weight(x: float, z: float) -> float:
	return smoothstep(-0.12, 0.12, _forest_value(x, z))


func _height(x: float, z: float) -> float:
	var r := Vector2(x, z).length()
	var h := _hills.get_noise_2d(x, z) * HILL_HEIGHT * smoothstep(CLEARING * 0.6, CLEARING + 8.0, r)
	h *= 1.0 - smoothstep(FLAT_FROM, FLAT_FROM + 6.0, _dist(x, z))
	return h - _path_weight(x, z) * 0.15


func _paint(data: Terrain3DData) -> void:
	for x in range(-PAINT_HALF, PAINT_HALF + 1):
		for z in range(-PAINT_HALF, PAINT_HALF + 1):
			var p := Vector3(x, 0, z)
			var wf := _forest_weight(x, z)
			var wp := _path_weight(x, z)
			data.set_height(p, _height(x, z))
			var tint := Color.WHITE.lerp(Color(0.9, 0.92, 0.85), smoothstep(-0.3, -0.12, _forest_value(x, z))) \
				.lerp(Color(0.78, 0.8, 0.76), wf)
			data.set_color(p, Color(tint.r, tint.g, tint.b, 0.5))
			if wp > 0.01:
				data.set_control_base_id(p, FOREST if wf > 0.5 else GRASS)
				data.set_control_overlay_id(p, DIRT)
				data.set_control_blend(p, wp)
			else:
				data.set_control_base_id(p, GRASS)
				data.set_control_overlay_id(p, FOREST)
				data.set_control_blend(p, wf)


func _place_trees(base: Node3D, data: Terrain3DData) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	var parent := base.get_node("Props/Trees")
	var x := -TREES_UNTIL
	while x <= TREES_UNTIL:
		var z := -TREES_UNTIL
		while z <= TREES_UNTIL:
			var px := x + rng.randf_range(-1.5, 1.5)
			var pz := z + rng.randf_range(-1.5, 1.5)
			if _forest_weight(px, pz) > 0.8 and _path_weight(px, pz) < 0.01 and rng.randf() < 0.75:
				var s := rng.randf_range(0.8, 1.3)
				_add(parent, base, TREE, Vector3(px, data.get_height(Vector3(px, 0, pz)), pz), rng.randf() * TAU, Vector3.ONE * s)
			z += TREE_SPACING
		x += TREE_SPACING


func _place_rocks(base: Node3D, data: Terrain3DData) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED + 1
	var parent := base.get_node("Props/Rocks")
	var placed := 0
	while placed < 30:
		var px := rng.randf_range(-44.0, 44.0)
		var pz := rng.randf_range(-44.0, 44.0)
		if _path_weight(px, pz) > 0.01 or Vector2(px, pz).length() < 6.0:
			continue
		var s := rng.randf_range(0.6, 1.6)
		_add(parent, base, ROCK, Vector3(px, data.get_height(Vector3(px, 0, pz)), pz), rng.randf() * TAU, Vector3.ONE * s)
		placed += 1


func _add(parent: Node, owner_node: Node, scene: PackedScene, pos: Vector3, yaw: float, scale: Vector3) -> void:
	var n: Node3D = scene.instantiate()
	parent.add_child(n)
	n.owner = owner_node
	n.name = "%s%d" % [n.name, parent.get_child_count()]
	n.transform = Transform3D(Basis(Vector3.UP, yaw).scaled(scale), pos)
