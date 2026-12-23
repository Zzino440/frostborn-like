extends GaldrEffect
## Boato: tre onde corrono fino a `reach` metri; chi le prende resta fermo per `seconds`, con un anello ai piedi che si consuma.

const OPEN_TIME := 0.5
const TAIL := 0.45

var _time := 0.0
var _hit: Array[Health] = []
var _ring: ShaderMaterial


func _begin() -> void:
	_ring = wave(global_position, song.reach + 0.5, {color = Color(0.5, 0.78, 0.92), hot = Color(0.94, 0.99, 1.0), width = 0.3,
			trail = 0.9, rings = 3.0, gap = 1.25})
	flash(global_position + Vector3.UP * 1.8, Color(0.62, 0.86, 1.0), 2.2, song.reach, 0.6)
	Burst.spawn(get_parent(), global_position + Vector3.UP * 0.2, {count = 18, color = Color(0.72, 0.78, 0.8, 0.45), size = 0.7,
			speed = 9.0, seconds = 0.6, fall = 0.2, lift = 0.06, spread = 180.0, drag = 9.0})
	shake(Vector3.BACK, 0.7)


func _process(delta: float) -> void:
	_time += delta
	var open := minf(_time / OPEN_TIME, 1.0)
	var front := (song.reach + 0.3) * sin(open * PI * 0.5)
	_ring.set_shader_parameter(&"front", front + maxf(_time - OPEN_TIME, 0.0) * 2.0)
	_ring.set_shader_parameter(&"fade", 1.0 - smoothstep(OPEN_TIME * 0.7, OPEN_TIME + TAIL, _time))
	if open < 1.0 or _hit.is_empty():
		for foe in foes(global_position, minf(front, song.reach)):
			if not foe in _hit:
				_hit.append(foe)
				var body := body_of(foe)
				if body.has_method(&"hold"):
					body.hold(song.seconds)
					HoldMark.put(body, song.seconds, Color(0.56, 0.84, 0.95))
	if _time >= OPEN_TIME + TAIL:
		queue_free()
