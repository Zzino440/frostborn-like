extends GaldrEffect
## Fratello lupo: un lupo di nebbia che combatte col PG. Gli corre accanto, si butta sul bersaglio agganciato (o sul nemico più
## vicino) e morde; finito il tempo si disfa. Attraversa corpi e muri: è nebbia, e non può restare incastrato.

const MODEL := preload("res://assets/creatures/wolf/creature_wolf_base_model_v01.glb")
const BITE := preload("res://assets/creatures/wolf/creature_wolf_base_bite_v01.tres")
const MIST := preload("res://game/systems/galdr/galdr_mist.gdshader")
const BITE_SOUND := preload("res://game/world/enemies/sounds/wolf_bite.tres")
const RUN := &"wolf_run_fight_forward"
const IDLE := &"wolf_idle"
const SPEED := 6.5
const RUN_CLIP_SPEED := 4.4            ## m/s a cui i piedi non scivolano
const BITE_REACH := 1.5
const BITE_EVERY := 1.15
const IMPACT := 0.38                   ## secondi nella clip del morso
const HEEL := Vector3(1.5, 0.0, 1.1)   ## dove sta quando ti segue: di fianco e un po' dietro
const FADE := 0.6

var _time := 0.0
var _cooldown := 0.0
var _bite_in := -1.0                   ## secondi all'impatto del morso partito (< 0 = nessuno)
var _prey: Health
var _wolf: Node3D
var _anim: AnimationPlayer
var _mist := ShaderMaterial.new()


func _begin() -> void:
	_mist.shader = MIST
	_wolf = MODEL.instantiate()
	add_child(_wolf)
	for mesh: MeshInstance3D in _wolf.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = _mist
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_anim = _wolf.find_children("*", "AnimationPlayer", true, false)[0]
	_anim.get_animation(RUN).loop_mode = Animation.LOOP_LINEAR
	_anim.get_animation(IDLE).loop_mode = Animation.LOOP_LINEAR
	var library := AnimationLibrary.new()
	library.add_animation(&"bite", BITE)
	_anim.add_animation_library(&"galdr", library)
	_anim.play(IDLE)
	_place(_heel())
	_wolf.rotation.y = caster.rotation.y
	create_tween().tween_property(_mist, ^"shader_parameter/veil", 1.0, FADE).from(0.0)
	var ring := wave(global_position, 2.2, {color = Color(0.5, 0.75, 0.86, 0.8), hot = Color(0.9, 0.98, 1.0), rough = 0.9, width = 0.25, trail = 1.6})
	var tween := create_tween()
	tween.tween_property(ring, ^"shader_parameter/front", 1.8, 0.5).from(0.1)
	tween.parallel().tween_property(ring, ^"shader_parameter/fade", 0.0, 0.8)
	_puff()


func _process(delta: float) -> void:
	_time += delta
	_cooldown -= delta
	if not is_instance_valid(caster) or not Health.of(caster).is_alive():
		_time = song.seconds
	if _time >= song.seconds:
		set_process(false)
		_puff()
		var tween := create_tween()
		tween.tween_property(_mist, ^"shader_parameter/veil", 0.0, FADE)
		tween.tween_callback(queue_free)
		return
	if _bite_in >= 0.0:
		_bite_in -= delta
		if _prey_ok():
			_turn(body_of(_prey).global_position - global_position, delta)
		if _bite_in < 0.0 and _prey_ok() and flat(body_of(_prey).global_position - global_position).length() <= BITE_REACH + 0.8:
			strike(_prey, song.power)
		return
	if _cooldown > BITE_EVERY - 0.75:      # il morso finisce prima di ripartire
		return
	if not _prey_ok():
		_prey = _choose()
	if _prey:
		var to := flat(body_of(_prey).global_position - global_position)
		if to.length() > BITE_REACH:
			_run(to, SPEED, to.length() - BITE_REACH * 0.8, delta)
		elif _cooldown <= 0.0:
			_cooldown = BITE_EVERY
			_bite_in = IMPACT
			_anim.speed_scale = 1.0
			_anim.play(&"galdr/bite", 0.1)
			_anim.queue(IDLE)
			sound(BITE_SOUND, global_position, -4.0)
		return
	var home := flat(_heel() - global_position)
	if home.length() > 0.5:
		_run(home, SPEED if home.length() > 2.0 else SPEED * 0.6, home.length(), delta)
	elif _anim.current_animation != IDLE:
		_anim.speed_scale = 1.0
		_anim.play(IDLE, 0.25)


## Il bersaglio del PG se c'è, altrimenti il nemico più vicino a chi canta entro `reach`: mai uno che non ha ancora visto
## nessuno (non sveglia la zona da solo).
func _choose() -> Health:
	var locked: Variant = caster.get(&"enemy_target")
	if is_instance_valid(locked) and locked.is_alive() and flat(body_of(locked).global_position - caster.global_position).length() <= song.reach + 3.0:
		return locked
	var best: Health
	var best_distance := INF
	for foe in foes(caster.global_position, song.reach):
		var body := body_of(foe)
		if body.has_method(&"unaware") and body.unaware():
			continue
		var distance := flat(body.global_position - global_position).length()
		if distance < best_distance:
			best = foe
			best_distance = distance
	return best


func _prey_ok() -> bool:
	return is_instance_valid(_prey) and _prey.is_alive() \
			and flat(body_of(_prey).global_position - caster.global_position).length() <= song.reach + 5.0


func _heel() -> Vector3:
	var facing: Node3D = caster.get(&"visual") if caster.get(&"visual") else caster
	return caster.global_position + facing.global_basis * HEEL


func _run(to: Vector3, speed: float, most: float, delta: float) -> void:
	_turn(to, delta)
	_place(global_position + to.normalized() * minf(speed * delta, most))
	if _anim.current_animation != RUN:
		_anim.play(RUN, 0.15)
	_anim.speed_scale = speed / RUN_CLIP_SPEED


func _turn(to: Vector3, delta: float) -> void:
	if flat(to).length_squared() > 0.001:
		_wolf.rotation.y = lerp_angle(_wolf.rotation.y, atan2(to.x, to.z), 1.0 - exp(-12.0 * delta))


func _place(at: Vector3) -> void:
	global_position = Vector3(at.x, _floor(at), at.z)


func _floor(at: Vector3) -> float:
	return ground(at) if _terrain else caster.global_position.y


func _puff() -> void:
	Burst.spawn(get_parent(), global_position + Vector3.UP * 0.5, {count = 16, color = Color(0.7, 0.88, 0.96, 0.5), size = 0.8, speed = 1.8,
			seconds = 0.9, fall = 0.3, radius = 0.5, lift = 0.3})
