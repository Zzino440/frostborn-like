extends SceneTree
## Bozza della base, da ritoccare a mano nell'editor (Terrain3D per terreno e texture, alberi e rocce spostabili).
## Niente radura né sentiero: terreno a chiazze di erba, terra e sottobosco amalgamate su tutta la mappa, colline basse,
## pochi elementi distribuiti bene (Poisson con distanza minima, gruppetti e spazi radi dal rumore): pini verdi,
## secchi e spezzati misti, rocce spesso accanto agli alberi. Uno di ogni pino sempre vicino al punto di partenza.
## Salva il terreno in game/world/base/terrain_data/ e alberi e rocce come nodi in base.tscn.
## Rifiuta di partire se il terreno esiste già (cancellerebbe i ritocchi): --force per rifarlo da capo.
##   Godot_Game_Engine_4.7.2_console.exe --headless --path . --script tools/godot/bake_base_draft.gd [-- --force]

const SCENE := "res://game/world/base/base.tscn"
const DATA_DIR := "res://game/world/base/terrain_data"
const TREES := {
	"base": preload("res://game/world/tree_pine/tree_pine.tscn"),
	"dead": preload("res://game/world/tree_pine/tree_pine_dead.tscn"),
	"broken": preload("res://game/world/tree_pine/tree_pine_broken.tscn"),
}
const ROCK := preload("res://game/world/rock/rock.tscn")
const ROCK_IRON := preload("res://game/world/rock/rock_iron.tscn")
const ROCK_COPPER := preload("res://game/world/rock/rock_copper.tscn")
const GRASS := 0
const DIRT := 1
const FOREST := 2
const SEED := 11
const PAINT_HALF := 64          ## lato/2 dell'area dipinta (m), oltre la nebbia
const FLAT_FROM := 42.0         ## da qui verso l'esterno il terreno scende a quota 0 (sotto la nebbia)
const HILL_HEIGHT := 2.0
const SPAWN := Vector3(0, 0, 4)
const SPAWN_CLEAR := 3.5        ## raggio libero attorno al punto di partenza
const TREE_MIN_DIST := 5.5      ## distanza minima tra due alberi
const TREE_TRIES := 6000
const TREES_UNTIL := 46.0       ## alberi fino all'inizio della nebbia (più in là spunterebbero sopra)
const ROCKS := 40
## Uno di ogni pino nell'inquadratura iniziale (camera da sud, ~14×10 m attorno al PG).
const PINNED := [["base", Vector3(-5.5, 0, 1.5)], ["dead", Vector3(5.5, 0, 0.5)], ["broken", Vector3(3.5, 0, 8.0)]]

var _soil := FastNoiseLite.new()     ## chiazze di terra
var _moss := FastNoiseLite.new()     ## chiazze di sottobosco
var _hills := FastNoiseLite.new()
var _groves := FastNoiseLite.new()   ## dove gli alberi si raggruppano e dove si diradano
var _jitter := FastNoiseLite.new()


func _initialize() -> void:
	var force := "--force" in OS.get_cmdline_user_args()
	if not force and DirAccess.dir_exists_absolute(DATA_DIR) and not DirAccess.get_files_at(DATA_DIR).is_empty():
		printerr("Il terreno della base esiste già (%s): rilancia con -- --force per sovrascrivere i ritocchi." % DATA_DIR)
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(DATA_DIR)
	var i := 0
	for n in [_soil, _moss, _hills, _groves, _jitter]:
		n.seed = SEED + i
		i += 1
	_soil.frequency = 0.09
	_soil.fractal_octaves = 3
	_moss.frequency = 0.07
	_moss.fractal_octaves = 3
	_hills.frequency = 0.015
	_groves.frequency = 0.035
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
	var trees := _place_trees(base, t.data)
	_place_rocks(base, t.data, trees)
	base.get_node("SpawnPoint").position = SPAWN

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


func _height(x: float, z: float) -> float:
	var h := _hills.get_noise_2d(x, z) * HILL_HEIGHT * smoothstep(3.0, 10.0, Vector2(x - SPAWN.x, z - SPAWN.z).length())
	return h * (1.0 - smoothstep(FLAT_FROM, FLAT_FROM + 6.0, _dist(x, z)))


func _paint(data: Terrain3DData) -> void:
	for x in range(-PAINT_HALF, PAINT_HALF + 1):
		for z in range(-PAINT_HALF, PAINT_HALF + 1):
			var p := Vector3(x, 0, z)
			data.set_height(p, _height(x, z))
			var j := _jitter.get_noise_2d(x, z) * 0.08
			var d := smoothstep(0.02, 0.32, _soil.get_noise_2d(x, z) + j)
			var f := smoothstep(0.0, 0.3, _moss.get_noise_2d(x, z) - j)
			# Due texture per punto: erba sotto, sopra la più forte tra terra e sottobosco. Dove le due si
			# scambiano la miscela torna a zero (riga d'erba), così il cambio di texture non fa gradini.
			var w := maxf(d, f) * smoothstep(0.0, 0.25, absf(d - f))
			data.set_control_base_id(p, GRASS)
			data.set_control_overlay_id(p, DIRT if d > f else FOREST)
			data.set_control_blend(p, w)
			var tint := Color.WHITE.lerp(Color(0.85, 0.88, 0.8), clampf(_groves.get_noise_2d(x, z) + 0.3, 0.0, 1.0))
			data.set_color(p, Color(tint.r, tint.g, tint.b, 0.5))


func _pick_variant(rng: RandomNumberGenerator) -> String:
	var r := rng.randf()
	return "base" if r < 0.6 else ("dead" if r < 0.8 else "broken")


## Poisson a lancio casuale: punti uniformi su tutta la mappa con distanza minima, accettati più spesso dove il
## rumore dei boschetti è alto (gruppetti) e meno dove è basso (spazi aperti). Restituisce le posizioni.
func _place_trees(base: Node3D, data: Terrain3DData) -> Array[Vector3]:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	var parent := base.get_node("Props/Trees")
	var placed: Array[Vector3] = []
	for pin in PINNED:
		var pos: Vector3 = pin[1]
		pos.y = data.get_height(pos)
		_add(parent, base, TREES[pin[0]], pos, rng.randf() * TAU, Vector3.ONE * rng.randf_range(0.9, 1.1))
		placed.append(pos)
	for k in TREE_TRIES:
		var px := rng.randf_range(-TREES_UNTIL, TREES_UNTIL)
		var pz := rng.randf_range(-TREES_UNTIL, TREES_UNTIL)
		var pos := Vector3(px, 0, pz)
		if Vector2(px - SPAWN.x, pz - SPAWN.z).length() < SPAWN_CLEAR + 2.0:
			continue
		if rng.randf() > 0.25 + 0.75 * smoothstep(-0.4, 0.4, _groves.get_noise_2d(px, pz)):
			continue
		var ok := true
		for q in placed:
			if Vector2(q.x - px, q.z - pz).length() < TREE_MIN_DIST:
				ok = false
				break
		if not ok:
			continue
		pos.y = data.get_height(pos)
		_add(parent, base, TREES[_pick_variant(rng)], pos, rng.randf() * TAU, Vector3.ONE * rng.randf_range(0.8, 1.2))
		placed.append(pos)
	return placed


## Metà delle rocce ai piedi di un albero, le altre sparse; mai sopra un tronco né sul punto di partenza.
## Una su dieci è un giacimento di ferro e una su dieci di rame (Rock4, 14… ferro; Rock8, 18… rame).
func _place_rocks(base: Node3D, data: Terrain3DData, trees: Array[Vector3]) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED + 1
	var parent := base.get_node("Props/Rocks")
	var placed := 0
	while placed < ROCKS:
		var px: float
		var pz: float
		if rng.randf() < 0.5:
			var t := trees[rng.randi() % trees.size()]
			var a := rng.randf() * TAU
			var r := rng.randf_range(1.0, 2.2)
			px = t.x + cos(a) * r
			pz = t.z + sin(a) * r
		else:
			px = rng.randf_range(-44.0, 44.0)
			pz = rng.randf_range(-44.0, 44.0)
		if Vector2(px - SPAWN.x, pz - SPAWN.z).length() < SPAWN_CLEAR:
			continue
		var near_trunk := false
		for q in trees:
			if Vector2(q.x - px, q.z - pz).length() < 0.9:
				near_trunk = true
				break
		if near_trunk:
			continue
		var s := rng.randf_range(0.5, 1.5)
		var scene: PackedScene = ROCK_IRON if placed % 10 == 3 else ROCK_COPPER if placed % 10 == 7 else ROCK
		_add(parent, base, scene, Vector3(px, data.get_height(Vector3(px, 0, pz)), pz), rng.randf() * TAU, Vector3.ONE * s)
		placed += 1


func _add(parent: Node, owner_node: Node, scene: PackedScene, pos: Vector3, yaw: float, scale: Vector3) -> void:
	var n: Node3D = scene.instantiate()
	parent.add_child(n)
	n.owner = owner_node
	n.name = "%s%d" % [n.name, parent.get_child_count()]
	n.transform = Transform3D(Basis(Vector3.UP, yaw).scaled(scale), pos)
