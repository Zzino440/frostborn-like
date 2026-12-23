extends Node
## Vento della mappa, visibile: scrive i parametri globali di shader wind_dir, wind_strength e
## wind_gust (project.godot → shader_globals) che muovono la vegetazione (wind_sway.gdshader),
## e guida le particelle attorno alla camera: aghi e pulviscolo, fiocchi, folate della bufera, banchi di nebbia bassa.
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

const GROUND_SPAN := 96                ## m di lato della mappa delle altezze, un punto al metro (SPAN in veil.gdshader)

var air_boost := 1.0     # quanto soffia di più con l'atmosfera di adesso (Ambience)
var snowfall := 0.0:     # fiocchi che cadono, 0..1 (Ambience)
	set(value):
		if value == snowfall:
			return
		snowfall = value
		_snow.visible = value > 0.01
		for e in _emitters:
			e.visible = value < 0.3   # sotto la neve niente aghi né pulviscolo dorato
		_storm = smoothstep(0.55, 1.0, value)
		_veils.visible = _storm > 0.01
var mist := 0.0:         # banchi di nebbia bassa, 0..1 (Ambience)
	set(value):
		mist = value
		_mist.visible = value > 0.01
		_mist_look.set_shader_parameter(&"strength", value)
var mist_level := 0.0    # quota a cui galleggiano
var gust := 0.0          # raffica lisciata, 0..1
var _storm := 0.0        # bufera vera, 0..1: fiocchi veloci e folate
var _test_gust := 0.0    # raffica di prova del tasto V
var _bus := -1
var _time := 0.0

@onready var _particles: Node3D = $WindParticles
@onready var _emitters: Array[GPUParticles3D] = [$WindParticles/Needles, $WindParticles/Motes]
@onready var _snow: GPUParticles3D = $WindParticles/Snow
@onready var _mist: GPUParticles3D = $WindParticles/Mist
@onready var _veils: GPUParticles3D = $WindParticles/Veils
@onready var _snow_look: ShaderMaterial = _snow.draw_pass_1.surface_get_material(0)
@onready var _mist_look: ShaderMaterial = _mist.draw_pass_1.surface_get_material(0)
@onready var _veils_look: ShaderMaterial = _veils.draw_pass_1.surface_get_material(0)


func _ready() -> void:
	_bus = AudioServer.get_bus_index(&"Gust")


## Altezze del terreno per i veli d'aria, una volta per mappa: i banchi di nebbia svaniscono a riva, le folate seguono il suolo.
func read_ground(data: Terrain3DData) -> void:
	var image := Image.create_empty(GROUND_SPAN, GROUND_SPAN, false, Image.FORMAT_RH)
	for z in GROUND_SPAN:
		for x in GROUND_SPAN:
			var h := data.get_height(Vector3(x + 0.5 - GROUND_SPAN * 0.5, 0.0, z + 0.5 - GROUND_SPAN * 0.5))
			image.set_pixel(x, z, Color(0.0 if is_nan(h) else h, 0.0, 0.0))
	var heights := ImageTexture.create_from_image(image)
	_mist_look.set_shader_parameter(&"ground", heights)
	_veils_look.set_shader_parameter(&"ground", heights)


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
		_snow.amount_ratio = pow(snowfall, 2.1)
		var fall := _snow.process_material as ParticleProcessMaterial
		var slant := dir * speed * lerpf(1.6, 2.8, _storm) + Vector3.DOWN * lerpf(1.1, 2.6, snowfall)
		fall.direction = slant.normalized()
		fall.initial_velocity_min = slant.length() * 0.8
		fall.initial_velocity_max = slant.length() * 1.2
		_snow.position = Vector3(0.0, 6.5, 0.0) - Vector3(slant.x, 0.0, slant.z) * 1.3   # nascono sopravento: di traverso, ne arrivano ovunque
		_snow_look.set_shader_parameter(&"rush", slant * lerpf(0.0, 0.028, _storm))
	if _mist.visible:
		_mist.global_position.y = mist_level
		(_mist.process_material as ParticleProcessMaterial).direction = dir
	if _veils.visible:
		(_veils.process_material as ParticleProcessMaterial).direction = dir
		_veils.position = Vector3(0.0, 1.8, 0.0) - dir * 10.0
		_veils_look.set_shader_parameter(&"strength", _storm * clampf(force * 1.2, 0.35, 1.0))


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if OS.is_debug_build() and key and key.pressed and not key.echo and key.keycode == KEY_V:
		var t := create_tween()
		t.tween_property(self, "_test_gust", 1.0, 3.0).set_trans(Tween.TRANS_SINE)
		t.tween_interval(4.0)
		t.tween_property(self, "_test_gust", 0.0, 5.0).set_trans(Tween.TRANS_SINE)
