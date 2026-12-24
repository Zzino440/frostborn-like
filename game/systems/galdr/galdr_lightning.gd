extends GaldrEffect
## Folgore: il fulmine cade sul bersaglio nell'istante del canto e salta a chi gli sta vicino (SPLASH del danno).

const SPLASH := 0.375                  ## 60 su 160
const TALL := 13.0
const LIFE := 0.42
const REDRAW := 0.07                   ## ogni quanto cambia strada: è quello che lo fa sembrare vivo

var _time := 0.0
var _next := 0.0
var _at := Vector3.ZERO
var _hits := PackedVector3Array()
var _bolt: MeshInstance3D
var _look := StandardMaterial3D.new()
var _ring: ShaderMaterial


func _begin() -> void:
	var to := body_of(target).global_position if target else global_position
	_at = Vector3(to.x, ground(to), to.z)
	_look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_look.disable_fog = true               # sul prato chiaro e nella foschia una luce sommata sbiadirebbe
	_look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_look.vertex_color_use_as_albedo = true
	_look.cull_mode = BaseMaterial3D.CULL_DISABLED
	_look.disable_receive_shadows = true
	_bolt = add_mesh(ImmediateMesh.new(), _at)
	for foe in foes(_at, song.reach):
		if foe != target:
			_hits.append(body_of(foe).global_position + Vector3.UP * 0.8 - _at)
			strike(foe, song.power * SPLASH)
	if target:
		strike(target, song.power)
		Haptics.tap(1.0)
	_ring = wave(_at, song.reach + 0.4, {color = Color(0.45, 0.7, 1.0), hot = Color(0.95, 0.99, 1.0), rough = 0.8, width = 0.35, trail = 2.4})
	flash(_at + Vector3.UP * 1.8, Color(0.7, 0.86, 1.0), 14.0, 13.0, LIFE + 0.1)
	Burst.spawn(get_parent(), _at + Vector3.UP * 0.4, {count = 26, color = Color(0.8, 0.93, 1.0), size = 0.11, speed = 8.0, seconds = 0.55,
			fall = -9.0, lift = 0.8, spread = 75.0, glow = true})
	Burst.spawn(get_parent(), _at + Vector3.UP * 0.2, {count = 10, color = Color(0.3, 0.3, 0.32, 0.55), size = 0.9, speed = 1.6, seconds = 1.1,
			fall = 0.8, radius = 0.5})
	shake(_at - global_position, 1.0)
	_process(0.0)


func _process(delta: float) -> void:
	_time += delta
	if _time >= _next:
		_next = _time + REDRAW
		_draw_bolt()
	var left := 1.0 - _time / LIFE
	_look.albedo_color = Color(1, 1, 1, clampf(left * 1.6, 0.0, 1.0))
	_ring.set_shader_parameter(&"front", song.reach * minf(_time / 0.18, 1.0))
	_ring.set_shader_parameter(&"fade", clampf(left * 1.4, 0.0, 1.0))
	if _time >= LIFE:
		queue_free()


## La strada del fulmine dal cielo al bersaglio, due rami e i salti verso gli altri: nastri rivolti alla camera.
func _draw_bolt() -> void:
	var mesh := _bolt.mesh as ImmediateMesh
	mesh.clear_surfaces()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _look)
	var camera := get_viewport().get_camera_3d()
	var eye := camera.global_position - _at if camera else Vector3(8, 12, 8)
	var top := Vector3(randf_range(-1.5, 1.5), TALL, randf_range(-1.5, 1.5))
	var path := _jagged(top, Vector3(0, 0.1, 0), 5, 1.0)
	_ribbon(mesh, path, eye, 0.075, 0.5)
	for k in 2:
		var from := path[randi_range(9, 22)]
		_ribbon(mesh, _jagged(from, from + Vector3(randf_range(-2.4, 2.4), -randf_range(1.5, 3.0), randf_range(-2.4, 2.4)), 3, 0.35), eye, 0.03, 0.2)
	for to in _hits:
		_ribbon(mesh, _jagged(Vector3(0, 0.9, 0), to, 4, 0.34), eye, 0.04, 0.24)
	mesh.surface_end()


## Una strada che si spezza a metà più volte: prima le svolte larghe, poi il tremolio fine.
static func _jagged(from: Vector3, to: Vector3, halvings: int, swing: float) -> PackedVector3Array:
	var path := PackedVector3Array([from, to])
	for k in halvings:
		var finer := PackedVector3Array([from])
		for i in path.size() - 1:
			finer.append(path[i].lerp(path[i + 1], randf_range(0.4, 0.6)) + Vector3(randf_range(-1, 1), randf_range(-0.3, 0.3), randf_range(-1, 1)) * swing)
			finer.append(path[i + 1])
		path = finer
		swing *= 0.5
	return path


## Un'anima bianca e stretta dentro un alone azzurro largo, che si assottigliano verso la fine. Una direzione sola per punto:
## i tratti si toccano senza scalini.
static func _ribbon(mesh: ImmediateMesh, path: PackedVector3Array, eye: Vector3, core: float, halo: float) -> void:
	var last := path.size() - 1
	var sides := PackedVector3Array()
	for i in path.size():
		var along := path[mini(i + 1, last)] - path[maxi(i - 1, 0)]
		sides.append(along.cross(eye - path[i]).normalized() * lerpf(1.0, 0.5, i / float(last)))
	for layer: Array in [[halo, Color(0.3, 0.58, 1.0, 0.6), Color(0.2, 0.45, 1.0, 0.0)], [core, Color(1.0, 1.0, 1.0, 1.0), Color(0.78, 0.92, 1.0, 0.85)]]:
		for i in last:
			for edge: float in [-layer[0], layer[0]]:
				var a := path[i]
				var b := path[i + 1]
				for corner: Array in [[a, layer[1]], [b, layer[1]], [b + sides[i + 1] * edge, layer[2]],
						[a, layer[1]], [b + sides[i + 1] * edge, layer[2]], [a + sides[i] * edge, layer[2]]]:
					mesh.surface_set_color(corner[1])
					mesh.surface_add_vertex(corner[0])
