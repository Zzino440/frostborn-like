extends SceneTree
## Terreno della zona «Pietraia» (game/world/zones/stone_field/), cotto una volta (docs/world.md → «Pietraia, cosa la
## distingue»): colline basse più mosse del bosco, fondo di ghiaia, roccia nuda dove la pendenza sale, chiazze di terra
## ed erba rada, niente sottobosco; piatto sotto la nebbia. Alberi, rocce, massi, raccoglibili e lupi NON stanno qui:
## li rimette a caso `ZoneProps` a ogni ingresso. Stampo: tools/godot/bake_zone_pines.gd.
## Texture: ghiaia e roccia (id 3 e 4 di game/world/terrain/terrain_assets.tres), terra 1, erba 0.
## Rifiuta di partire se il terreno esiste già: --force per rifarlo. Dopo, `stone_field.tscn` → `data_directory` = DATA_DIR.
##   Godot_Game_Engine_4.7.2_console.exe --headless --path . --script tools/godot/bake_zone_stone.gd [-- --force]

const SCENE := "res://game/world/zones/stone_field/stone_field.tscn"
const DATA_DIR := "res://game/world/zones/stone_field/terrain_data"
const GRASS := 0
const DIRT := 1
const GRAVEL := 3
const ROCK := 4
const SEED := 47
const PAINT_HALF := 52          ## lato/2 dell'area dipinta (m), oltre la nebbia (fog_full 42; zone da 72 m dal 2026-12-18)
const FLAT_FROM := 24.0         ## da qui il terreno scende a quota 0, piatto a FLAT_FROM + 6 = 30 prima della nebbia (fog_start 32): sopra lo strato basso (0,4 m) lo taglierebbe a gradini
const HILL_HEIGHT := 2.4
const BUMP_HEIGHT := 0.9        ## dossi rocciosi più fitti sopra le colline
const ROCK_SLOPE := Vector2(0.14, 0.34)   ## pendenza (m/m) dove la roccia nuda comincia e dove copre tutto

var _soil := FastNoiseLite.new()
var _grass := FastNoiseLite.new()
var _hills := FastNoiseLite.new()
var _bumps := FastNoiseLite.new()
var _jitter := FastNoiseLite.new()
var _tint := FastNoiseLite.new()


func _initialize() -> void:
	var i := 0
	for n in [_soil, _grass, _hills, _bumps, _jitter, _tint]:
		n.seed = SEED + i
		i += 1
	_soil.frequency = 0.07
	_soil.fractal_octaves = 3
	_grass.frequency = 0.05
	_grass.fractal_octaves = 3
	_hills.frequency = 0.025
	_bumps.frequency = 0.08
	_bumps.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	_jitter.frequency = 0.25
	_tint.frequency = 0.03
	if not "--force" in OS.get_cmdline_user_args() and DirAccess.dir_exists_absolute(DATA_DIR) \
			and not DirAccess.get_files_at(DATA_DIR).is_empty():
		printerr("Il terreno della zona esiste già (%s): rilancia con -- --force per rifarlo." % DATA_DIR)
		quit(1)
		return
	var assets: Terrain3DAssets = load("res://game/world/terrain/terrain_assets.tres")
	if assets.get_texture_count() <= ROCK:
		printerr("Mancano le texture di ghiaia e roccia (id %d e %d) in terrain_assets.tres." % [GRAVEL, ROCK])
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
			var slope := Vector2(_height(x + 1, z) - _height(x - 1, z), _height(x, z + 1) - _height(x, z - 1)).length() * 0.5
			var j := _jitter.get_noise_2d(x, z) * 0.08
			var r := smoothstep(ROCK_SLOPE.x, ROCK_SLOPE.y, slope + j)
			var d := smoothstep(-0.05, 0.3, _soil.get_noise_2d(x, z) + j)
			var g := smoothstep(0.25, 0.5, _grass.get_noise_2d(x, z) - j) * 0.7   # erba rada: mai piena
			t.data.set_control_base_id(p, GRAVEL)
			if r > 0.02:
				t.data.set_control_overlay_id(p, ROCK)
				t.data.set_control_blend(p, r)
			elif d >= g:
				t.data.set_control_overlay_id(p, DIRT)
				t.data.set_control_blend(p, d)
			else:
				t.data.set_control_overlay_id(p, GRASS)
				t.data.set_control_blend(p, g)
			var tint := Color.WHITE.lerp(Color(0.9, 0.88, 0.84), clampf(_tint.get_noise_2d(x, z) + 0.4, 0.0, 1.0))
			t.data.set_color(p, Color(tint.r, tint.g, tint.b, 0.5))
	t.data.update_maps()
	Ground.settle_instances(t)   # le felci salvate seguono le altezze nuove
	t.data.save_directory(DATA_DIR)
	print("Zona Pietraia: terreno salvato in %s" % DATA_DIR)
	quit()


func _height(x: float, z: float) -> float:
	var h := _hills.get_noise_2d(x, z) * HILL_HEIGHT + (_bumps.get_noise_2d(x, z) * 0.5 + 0.5) * BUMP_HEIGHT
	return h * (1.0 - smoothstep(FLAT_FROM, FLAT_FROM + 6.0, maxf(absf(x), absf(z))))
