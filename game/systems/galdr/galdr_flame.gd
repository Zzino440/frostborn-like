extends GaldrEffect
## Vampa: il fuoco parte da chi canta e si allarga in un anello; colpisce ognuno quando gli arriva addosso e lo spinge via.

const OPEN_TIME := 0.34                ## secondi per arrivare a `reach`
const LIFE := 0.95
const HEIGHT := 1.5
const PUSH := 9.0                      ## m/s: ~2,5 m più in là
const FLAMES := preload("res://game/systems/galdr/galdr_flames.gdshader")

var _time := 0.0
var _hit: Array[Health] = []
var _ring: ShaderMaterial
var _wall := ShaderMaterial.new()
var _curtain: MeshInstance3D


func _begin() -> void:
	_ring = wave(global_position, song.reach + 0.6, {rough = 0.9, width = 0.5, trail = 2.6})
	_wall.shader = FLAMES
	var tube := CylinderMesh.new()
	tube.top_radius = 1.0
	tube.bottom_radius = 0.9
	tube.height = 1.0
	tube.cap_top = false
	tube.cap_bottom = false
	tube.radial_segments = 28
	tube.rings = 1
	tube.material = _wall
	_curtain = add_mesh(tube, global_position)
	flash(global_position + Vector3.UP * 1.4, Color(1.0, 0.45, 0.16), 3.4, song.reach * 2.2, LIFE)
	Burst.spawn(get_parent(), global_position + Vector3.UP * 0.5, {count = 30, color = Color(1.0, 0.72, 0.3), end = Color(0.9, 0.2, 0.05, 0.01),
			size = 0.13, speed = 7.5, seconds = 0.9, fall = 1.2, lift = 0.5, spread = 85.0, drag = 5.0, glow = true})
	shake(Vector3.BACK, 0.5)
	_process(0.0)


func _process(delta: float) -> void:
	_time += delta
	var open := minf(_time / OPEN_TIME, 1.0)
	var front := song.reach * (1.0 - (1.0 - open) * (1.0 - open))
	var left := 1.0 - smoothstep(OPEN_TIME * 0.8, LIFE, _time)
	_ring.set_shader_parameter(&"front", front)
	_ring.set_shader_parameter(&"fade", left)
	_wall.set_shader_parameter(&"fade", left)
	var tall := HEIGHT * (0.5 + 0.5 * open) * (0.4 + 0.6 * left)
	_curtain.scale = Vector3(maxf(front, 0.2), tall, maxf(front, 0.2))
	_curtain.position.y = tall * 0.45
	if open < 1.0 or _hit.is_empty():
		for foe in foes(global_position, front):
			if not foe in _hit:
				_hit.append(foe)
				strike(foe, song.power)
				if body_of(foe).has_method(&"push"):
					body_of(foe).push(body_of(foe).global_position - global_position, PUSH)
	if _time >= LIFE:
		queue_free()
