extends SceneTree
## Icone di quello che si fa in casa (docs/gameplay.md → «La casa che lavora»): i quattro pezzi e il banco delle riparazioni, dalle
## loro scene, e i due semi, un cestino colmo. Stessa vista degli arredi di render_icon.py --prop: camera ortografica dall'alto a 30°,
## oggetto di tre quarti, fondo trasparente, 256 px. Serve la grafica (non headless):
##   Godot --path . --script tools/godot/make_home_icons.gd [-- id …]   (solo quelli)

const SIZE := 256
const BIG := 3                              ## si disegna più grande e poi si riduce: bordi puliti
const PIECES := {
	"build_garden": -35.0, "build_woodcutter": 24.0, "build_chopping_block": -20.0, "build_woodshed": 24.0, "build_mending_bench": -30.0,
}
const DIR := "res://assets/environment/buildings/%s/%s_icon_v01.png"
const FOLDERS := {"build_mending_bench": "mending_bench"}   ## dove va l'icona; gli altri in `homestead`
const SEEDS := {
	"res_seed_berry": [Color(0.27, 0.095, 0.06), Vector3(0.044, 0.038, 0.06), "res://assets/items/resources/seed_berry/%s_icon_v01.png"],
	"res_seed_fiber": [Color(0.74, 0.6, 0.34), Vector3(0.034, 0.032, 0.11), "res://assets/items/resources/seed_fiber/%s_icon_v01.png"],
}

var _view := SubViewport.new()
var _camera := Camera3D.new()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_view.size = Vector2i.ONE * SIZE * BIG
	_view.transparent_bg = true
	_view.own_world_3d = true
	_view.msaa_3d = Viewport.MSAA_4X
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_view)
	var air := WorldEnvironment.new()
	air.environment = Environment.new()
	air.environment.background_mode = Environment.BG_COLOR
	air.environment.background_color = Color(0, 0, 0, 0)
	air.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.environment.ambient_light_color = Color(0.78, 0.84, 0.92)
	air.environment.ambient_light_energy = 0.6
	_view.add_child(air)
	for light: Array in [[Vector3(-0.8, 0.75, 0.0), Color(1.0, 0.95, 0.86), 1.05], [Vector3(-0.35, -2.3, 0.0), Color(0.75, 0.87, 1.0), 0.45]]:
		var sun := DirectionalLight3D.new()
		sun.rotation = light[0]
		sun.light_color = light[1]
		sun.light_energy = light[2]
		sun.shadow_enabled = light[2] > 1.0
		sun.directional_shadow_max_distance = 20.0
		_view.add_child(sun)
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_view.add_child(_camera)
	_camera.rotation_degrees.x = -30.0
	var only := OS.get_cmdline_user_args()
	for id: String in PIECES:
		if only and not id in only:
			continue
		var piece: Node3D = load("res://game/systems/building/pieces/%s.tscn" % id).instantiate()
		_view.add_child(piece)
		if id == "build_garden":               # per nome: le classi del gioco si compilano prima degli autoload
			for i in 4:
				piece.plants[i] = load("res://data/plants/plant_%s.tres" % ["berry", "fiber"][(i + i / 2) % 2])
				piece.output.inventory.slots[i].item = piece.plants[i].gives
				piece.output.inventory.slots[i].quantity = 4
			piece._changed()
		var pile := piece.get_node_or_null(^"Look/Pile") as MultiMeshInstance3D
		if pile:
			pile.multimesh.visible_instance_count = pile.multimesh.instance_count
		await _shoot(piece, PIECES[id], DIR % [FOLDERS.get(id, "homestead"), id])
	for id: String in SEEDS:
		if only and not id in only:
			continue
		await _shoot(_seeds(SEEDS[id][0], SEEDS[id][1]), 0.0, SEEDS[id][2] % id)
	quit()


## Un cestino colmo di semi, qualcuno caduto davanti.
func _seeds(color: Color, size: Vector3) -> Node3D:
	var out := Node3D.new()
	out.add_child(load("res://game/world/folk/people/basket.tscn").instantiate())
	var dice := RandomNumberGenerator.new()
	dice.seed = 3
	for i in 330:
		var grain := MeshInstance3D.new()
		var ball := SphereMesh.new()
		ball.radius = 0.5
		ball.height = 1.0
		ball.radial_segments = 16
		ball.rings = 8
		var skin := StandardMaterial3D.new()
		skin.albedo_color = color.lightened(dice.randf_range(0.0, 0.12)).darkened(dice.randf_range(0.0, 0.25))
		skin.roughness = 0.45
		ball.material = skin
		grain.mesh = ball
		var angle := dice.randf() * TAU
		var far := sqrt(dice.randf())
		grain.position = Vector3(cos(angle) * far * 0.245, 0.245 + (1.0 - far * far) * 0.1 + dice.randf() * 0.02, sin(angle) * far * 0.245)
		if i < 9:                           # caduti davanti
			grain.position = Vector3(dice.randf_range(-0.3, 0.34), 0.025, dice.randf_range(0.3, 0.44))
		grain.rotation = Vector3(dice.randf_range(-0.4, 0.4), dice.randf() * TAU, 0.0)
		grain.scale = size * dice.randf_range(0.95, 1.25)
		out.add_child(grain)
	_view.add_child(out)
	return out


func _shoot(piece: Node3D, turn: float, path: String) -> void:
	piece.rotation_degrees.y = turn
	_camera.size = 4.0
	_camera.position = _camera.basis.z * 10.0
	for i in 50:
		await process_frame
	var seen := _view.get_texture().get_image().get_used_rect()
	var side := _view.size.x
	var per_px := _camera.size / side
	var off := Vector2(seen.get_center()) - Vector2.ONE * side * 0.5
	_camera.position += _camera.basis.x * off.x * per_px - _camera.basis.y * off.y * per_px
	_camera.size = maxf(seen.size.x, seen.size.y) * per_px * 1.06
	for i in 8:
		await process_frame
	var picture := _view.get_texture().get_image()
	picture.resize(SIZE, SIZE, Image.INTERPOLATE_LANCZOS)
	print(path.get_file(), " ", error_string(picture.save_png(path)))
	piece.queue_free()
	await process_frame
