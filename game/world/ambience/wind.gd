extends Node
## Vento della mappa, visibile: scrive i parametri globali di shader wind_dir, wind_strength e
## wind_gust (project.godot → shader_globals) che muovono la vegetazione (wind_sway.gdshader),
## e guida le particelle di aghi e pulviscolo attorno alla camera.
## La raffica si misura dal suono: il volume del bus "Gust" (AmbiencePlayer) diventa wind_gust,
## così quella che si vede coincide con quella che si sente. Tasto V (solo debug): raffica di prova.

## Verso dove soffia, in gradi sul piano (0 = verso +X, 90 = verso +Z).
@export_range(0.0, 360.0) var direction_deg := 20.0
## Vento di fondo, senza raffiche (0..1).
@export var base_strength := 0.25
## Quanto il vento di fondo sale e scende piano da solo.
@export var drift := 0.1
## Volume del bus Gust (dB) che vale raffica 0 e raffica 1.
@export var gust_db := Vector2(-42.0, -12.0)
## Secondi per seguire la raffica quando sale e quando cala.
@export var gust_attack := 1.0
@export var gust_release := 2.5
## Velocità delle particelle (m/s) a vento 0 e a vento 1.
@export var particle_speed := Vector2(0.6, 4.5)

var air_boost := 1.0     # quanto soffia di più con l'atmosfera di adesso (Ambience)
var snowfall := 0.0:     # fiocchi che cadono, 0..1 (Ambience)
	set(value):
		if value == snowfall:
			return
		snowfall = value
		_snow.visible = value > 0.01
		for e in _emitters:
			e.visible = value < 0.3   # sotto la neve niente aghi né pulviscolo dorato
var gust := 0.0          # raffica lisciata, 0..1
var _test_gust := 0.0    # raffica di prova del tasto V
var _bus := -1
var _time := 0.0

@onready var _particles: Node3D = $WindParticles
@onready var _emitters: Array[GPUParticles3D] = [$WindParticles/Needles, $WindParticles/Motes]
@onready var _snow: GPUParticles3D = $WindParticles/Snow


func _ready() -> void:
	_bus = AudioServer.get_bus_index(&"Gust")


func _process(delta: float) -> void:
	_time += delta
	var level := _test_gust
	if _bus >= 0:
		var db := maxf(AudioServer.get_bus_peak_volume_left_db(_bus, 0), AudioServer.get_bus_peak_volume_right_db(_bus, 0))
		level = maxf(level, clampf(inverse_lerp(gust_db.x, gust_db.y, db), 0.0, 1.0))
	gust = lerpf(gust, level, 1.0 - exp(-delta / (gust_attack if level > gust else gust_release)))
	var strength := maxf(base_strength * air_boost + drift * (0.6 * sin(_time * 0.13) + 0.4 * sin(_time * 0.31 + 1.0)), 0.0)
	var dir := Vector2.from_angle(deg_to_rad(direction_deg))
	RenderingServer.global_shader_parameter_set(&"wind_dir", dir)
	RenderingServer.global_shader_parameter_set(&"wind_strength", strength)
	RenderingServer.global_shader_parameter_set(&"wind_gust", gust)
	_update_particles(Vector3(dir.x, 0.0, dir.y), clampf(strength + gust, 0.0, 1.0))


func _update_particles(dir: Vector3, force: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera:   # sul terreno davanti alla camera, dove guarda
		var fwd := -camera.global_basis.z
		var dist := -camera.global_position.y / fwd.y if fwd.y < -0.1 else 8.0
		_particles.global_position = camera.global_position + fwd * dist
	var speed := lerpf(particle_speed.x, particle_speed.y, force)
	for e in _emitters:
		var mat := e.process_material as ParticleProcessMaterial
		mat.direction = dir
		mat.initial_velocity_min = speed * 0.7
		mat.initial_velocity_max = speed * 1.2
		e.amount_ratio = lerpf(0.2, 1.0, gust)
	if _snow.visible:
		_snow.amount_ratio = snowfall
		var fall := _snow.process_material as ParticleProcessMaterial
		var slant := dir * speed * 1.6 + Vector3.DOWN * lerpf(1.1, 2.4, snowfall)
		fall.direction = slant.normalized()
		fall.initial_velocity_min = slant.length() * 0.8
		fall.initial_velocity_max = slant.length() * 1.2


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if OS.is_debug_build() and key and key.pressed and not key.echo and key.keycode == KEY_V:
		var t := create_tween()
		t.tween_property(self, "_test_gust", 1.0, 3.0).set_trans(Tween.TRANS_SINE)
		t.tween_interval(4.0)
		t.tween_property(self, "_test_gust", 0.0, 5.0).set_trans(Tween.TRANS_SINE)
