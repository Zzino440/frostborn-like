extends SceneTree
## Terreno della zona «Bosco di pini» (game/world/zones/pine_forest/), cotto una volta: colline basse e chiazze di
## erba, terra e molto sottobosco, piatto sotto la nebbia. Alberi, rocce e raccoglibili NON stanno qui: li rimette a caso
## `ZoneProps` a ogni ingresso. Stesse texture e pittura della base (tools/godot/bake_base_draft.gd).
## Rifiuta di partire se il terreno esiste già: --force per rifarlo.
##   Godot_Game_Engine_4.7.2_console.exe --headless --path . --script tools/godot/bake_zone_pines.gd [-- --force]

const SCENE := "res://game/world/zones/pine_forest/pine_forest.tscn"
const DATA_DIR := "res://game/world/zones/pine_forest/terrain_data"
const GRASS := 0
const DIRT := 1
const FOREST := 2
const SEED := 31
const PAINT_HALF := 52          ## lato/2 dell'area dipinta (m), oltre la nebbia (fog_full 42; zone da 72 m dal 2026-12-18)
const FLAT_FROM := 24.0         ## da qui il terreno scende a quota 0, piatto a FLAT_FROM + 6 = 30 prima della nebbia (fog_start 32): sopra lo strato basso (0,4 m) lo taglierebbe a gradini
const HILL_HEIGHT := 2.0
const SPAWN := Vector3(0, 0, 26)

var _soil := FastNoiseLite.new()
var _moss := FastNoiseLite.new()
var _hills := FastNoiseLite.new()
var _groves := FastNoiseLite.new()
var _jitter := FastNoiseLite.new()


func _initialize() -> void:
	var i := 0
	for n in [_soil, _moss, _hills, _groves, _jitter]:
		n.seed = SEED + i
		i += 1
	_soil.frequency = 0.09
	_soil.fractal_octaves = 3
	_moss.frequency = 0.06
	_moss.fractal_octaves = 3
	_hills.frequency = 0.02
	_groves.frequency = 0.035
	_jitter.frequency = 0.25
	if not "--force" in OS.get_cmdline_user_args() and DirAccess.dir_exists_absolute(DATA_DIR) \
			and not DirAccess.get_files_at(DATA_DIR).is_empty():
		printerr("Il terreno della zona esiste già (%s): rilancia con -- --force per rifarlo." % DATA_DIR)
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(DATA_DIR)
	var zone: Node3D = load(SCENE).instantiate()
	root.add_child(zone)
	await process_frame
	var t: Terrain3D = zone.get_node("Terrain3D")
	if t.get_region_size() != 128:
		t.change_region_size(128)
	for v in [Vector3(1, 0, 1), Vector3(-1, 0, 1), Vector3(1, 0, -1), Vector3(-1, 0, -1)]:
		if not t.data.has_regionp(v):
			t.data.add_region_blankp(v)
	for x in range(-PAINT_HALF, PAINT_HALF + 1):
		for z in range(-PAINT_HALF, PAINT_HALF + 1):
			var p := Vector3(x, 0, z)
			t.data.set_height(p, _height(x, z))
			var j := _jitter.get_noise_2d(x, z) * 0.08
			var d := smoothstep(0.08, 0.38, _soil.get_noise_2d(x, z) + j)
			var f := smoothstep(-0.25, 0.1, _moss.get_noise_2d(x, z) - j)   # più sottobosco che nella base
			var w := maxf(d, f) * smoothstep(0.0, 0.25, absf(d - f))
			t.data.set_control_base_id(p, GRASS)
			t.data.set_control_overlay_id(p, DIRT if d > f else FOREST)
			t.data.set_control_blend(p, w)
			var tint := Color.WHITE.lerp(Color(0.82, 0.86, 0.78), clampf(_groves.get_noise_2d(x, z) + 0.4, 0.0, 1.0))
			t.data.set_color(p, Color(tint.r, tint.g, tint.b, 0.5))
	t.data.update_maps()
	Ground.settle_instances(t)   # le felci salvate seguono le altezze nuove
	t.data.save_directory(DATA_DIR)
	print("Zona bosco di pini: terreno salvato in %s" % DATA_DIR)
	quit()


func _height(x: float, z: float) -> float:
	var h := _hills.get_noise_2d(x, z) * HILL_HEIGHT * smoothstep(3.0, 8.0, Vector2(x - SPAWN.x, z - SPAWN.z).length())
	return h * (1.0 - smoothstep(FLAT_FROM, FLAT_FROM + 6.0, maxf(absf(x), absf(z))))
