extends Node
## Vento della mappa, visibile: scrive i parametri globali di shader wind_dir, wind_strength e
## wind_gust (project.godot → shader_globals) che muovono la vegetazione (wind_sway.gdshader),
## e guida le particelle attorno alla camera: quello che vola in questa terra (`airborne`), fiocchi, folate che corrono a terra
## (bufera, polvere), banchi di nebbia bassa. Ogni terra ha il suo vento: docs/world.md → «L'aria di ogni terra».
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
## Velocità dei fiocchi (m/s) a vento 0 e a vento 1.
@export var particle_speed := Vector2(0.6, 4.5)
@export var airborne: PackedScene              ## cosa porta in giro (airs/): aghi, foglie, erba secca, cenere; null = niente
@export var dust := Color(1.0, 1.0, 1.0, 0.0)  ## polvere, o neve, che corre a terra nelle raffiche; alfa = quanta

const GROUND_SPAN := 96                ## m di lato della mappa delle altezze, un punto al metro (SPAN in veil.gdshader)
const CLEAR_SIDE := 512                ## punti per lato della mappa che dirada i banchi attorno ai tronchi…
const CLEAR_REACH := 0.7               ## …entro tanti metri dalla corteccia
const SNOW_VEIL := Color(0.88, 0.92, 0.97, 0.75)   ## folate della bufera; alfa anche di quelle di polvere
const SHAKES := Vector2(0.45, 0.25)    ## raffica da cui gli alberi si scrollano (SnowShed.sway), e sotto cui è passata
const SHAKEN := 6                      ## quanti, i più vicini a dove guarda la camera…
const SIGHT := 12.0                    ## …entro tanti metri
const FRONT := 10.0                    ## m/s con cui la raffica attraversa la vista

var air_boost := 1.0     # quanto soffia di più con l'atmosfera di adesso (Ambience)
var snowfall := 0.0:     # fiocchi che cadono, 0..1 (Ambience)
	set(value):
		if value == snowfall:
			return
		snowfall = value
		_snow.visible = value > 0.01
		_storm = smoothstep(0.55, 1.0, value)
		_settle_air()
var rainfall := 0.0:     # pioggia, 0..1 (Ambience)
	set(value):
		if value == rainfall:
			return
		rainfall = value
		if value > 0.0 and not _rain:
			_rain = Rain.new()
			_rain.read_ground(_heights)
			_particles.add_child(_rain)
		_rain.visible = value > 0.01
		_settle_air()
var mist := 0.0:         # banchi di nebbia bassa, 0..1 (Ambience)
	set(value):
		mist = value
		_mist.visible = value > 0.01
		_mist_look.set_shader_parameter(&"strength", value)
var mist_level := 0.0    # quota a cui galleggiano
var gust := 0.3          # raffica lisciata, 0..1; si arriva con una che cala, così la polvere si prepara sotto il caricamento
var _storm := 0.0        # bufera vera, 0..1: fiocchi veloci e folate
var _test_gust := 0.0    # raffica di prova del tasto V
var _blowing := false    # la raffica di adesso ha già scrollato gli alberi
var _bus := -1
var _time := 0.0
var _rain: Rain          # solo dove piove
var _heights: Texture2D  # altezze del terreno (read_ground)

@onready var _particles: Node3D = $WindParticles
@onready var _air: Node3D = airborne.instantiate() if airborne else null
@onready var _snow: GPUParticles3D = $WindParticles/Snow
@onready var _mist: GPUParticles3D = $WindParticles/Mist
@onready var _veils: GPUParticles3D = $WindParticles/Veils
@onready var _snow_look: ShaderMaterial = _snow.draw_pass_1.surface_get_material(0)
@onready var _mist_look: ShaderMaterial = _mist.draw_pass_1.surface_get_material(0)
@onready var _veils_look: ShaderMaterial = _veils.draw_pass_1.surface_get_material(0)


func _ready() -> void:
	_bus = AudioServer.get_bus_index(&"Gust")
	if _air:
		_particles.add_child(_air)


## Sotto terra: niente che voli, e un filo d'aria sempre uguale (lo leggono il fumo e lo scoppio del bastone). Non resta niente da rifare a
## ogni fotogramma; tornati fuori, il vento di quella terra riscrive i suoi.
func hold_still() -> void:
	_particles.visible = false
	RenderingServer.global_shader_parameter_set(&"wind_dir", Vector2.from_angle(deg_to_rad(direction_deg)))
	RenderingServer.global_shader_parameter_set(&"wind_strength", base_strength * 0.3)
	RenderingServer.global_shader_parameter_set(&"wind_gust", 0.0)
	set_process(false)


## Sotto la neve e la pioggia niente aghi né foglie in giro.
func _settle_air() -> void:
	if _air:
		_air.visible = maxf(snowfall, rainfall) < 0.3


## Altezze del terreno per l'aria, una volta per mappa: i banchi di nebbia svaniscono a riva, le folate seguono il suolo, foglie e
## aghi ci si posano. `edge` = dove comincia e dove è piena la nebbia ai bordi: i banchi svaniscono anche lì.
func read_ground(map: Node3D, data: Terrain3DData, edge: Vector2) -> void:
	var image := Image.create_empty(GROUND_SPAN, GROUND_SPAN, false, Image.FORMAT_RH)
	for z in GROUND_SPAN:
		for x in GROUND_SPAN:
			var h := data.get_height(Vector3(x + 0.5 - GROUND_SPAN * 0.5, 0.0, z + 0.5 - GROUND_SPAN * 0.5))
			image.set_pixel(x, z, Color(0.0 if is_nan(h) else h, 0.0, 0.0))
	_heights = ImageTexture.create_from_image(image)
	if _rain:
		_rain.read_ground(_heights)
	var clear := _part(map)
	for look: ShaderMaterial in [_mist_look, _veils_look]:
		look.set_shader_parameter(&"ground", _heights)
		look.set_shader_parameter(&"clear", clear)
		look.set_shader_parameter(&"edge", edge)
	for flying in _air.get_children() if _air else []:
		((flying as GPUParticles3D).process_material as ShaderMaterial).set_shader_parameter(&"ground", _heights)


## Un banco di nebbia è un piano: contro un tronco finirebbe in una riga netta. Lì attorno si dirada, di più dal lato della camera,
## da cui se ne vede il piede.
func _part(map: Node3D) -> Texture2D:
	var image := Image.create_empty(CLEAR_SIDE, CLEAR_SIDE, false, Image.FORMAT_R8)
	image.fill(Color.WHITE)
	var grain := float(GROUND_SPAN) / CLEAR_SIDE
	for shape: CollisionShape3D in map.find_children("*", "CollisionShape3D", true, false):
		var trunk := shape.shape as CylinderShape3D
		if not trunk or trunk.height < 1.0 or shape.get_parent().is_queued_for_deletion():
			continue
		var at := Vector2(shape.global_position.x, shape.global_position.z + 0.1) / grain + Vector2.ONE * CLEAR_SIDE * 0.5
		var far := (trunk.radius + CLEAR_REACH) / grain
		for z in range(maxi(floori(at.y - far), 0), mini(ceili(at.y + far), CLEAR_SIDE)):
			for x in range(maxi(floori(at.x - far), 0), mini(ceili(at.x + far), CLEAR_SIDE)):
				var gap := at.distance_to(Vector2(x + 0.5, z + 0.5)) * grain - trunk.radius
				image.set_pixel(x, z, Color(minf(image.get_pixel(x, z).r, smoothstep(0.0, CLEAR_REACH, gap)), 0.0, 0.0))
	return ImageTexture.create_from_image(image)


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
	_update_particles(Vector3(dir.x, 0.0, dir.y), clampf(strength + gust, 0.0, 1.0), delta)
	if gust > SHAKES.x and not _blowing:
		_shake_trees(Vector3(dir.x, 0.0, dir.y))
	_blowing = gust > (SHAKES.y if _blowing else SHAKES.x)


## La raffica passa sugli alberi che si vedono, uno dopo l'altro nel verso del vento.
func _shake_trees(dir: Vector3) -> void:
	var focus := _particles.global_position
	var near := get_tree().get_nodes_in_group(SnowLay.GROUP).filter(func(tree: Node3D) -> bool: return tree.global_position.distance_to(focus) < SIGHT)
	near.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.global_position.distance_squared_to(focus) < b.global_position.distance_squared_to(focus))
	for tree: Node3D in near.slice(0, SHAKEN):
		var wait := (dir.dot(tree.global_position - focus) + SIGHT) / FRONT
		tree.create_tween().tween_callback(SnowShed.sway.bind(tree, dir, rainfall > 0.3)).set_delay(wait)


func _update_particles(dir: Vector3, force: float, delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera:   # sul terreno davanti alla camera, dove guarda
		var fwd := -camera.global_basis.z
		var dist := -camera.global_position.y / fwd.y if fwd.y < -0.1 else 8.0
		_particles.global_position = camera.global_position + fwd * dist
	var speed := lerpf(particle_speed.x, particle_speed.y, force)
	if _snow.visible:
		_snow.amount_ratio = pow(snowfall, 2.1)
		var fall := _snow.process_material as ParticleProcessMaterial
		var slant := dir * speed * lerpf(1.6, 2.8, _storm) + Vector3.DOWN * lerpf(1.1, 2.6, snowfall)
		fall.direction = slant.normalized()
		fall.initial_velocity_min = slant.length() * 0.8
		fall.initial_velocity_max = slant.length() * 1.2
		_snow.position = Vector3(0.0, 6.5, 0.0) - Vector3(slant.x, 0.0, slant.z) * 1.3   # nascono sopravento: di traverso, ne arrivano ovunque
		_snow_look.set_shader_parameter(&"rush", slant * lerpf(0.0, 0.028, _storm))
	if rainfall > 0.0:
		_rain.fall(_particles.global_position, rainfall, dir, force, delta)
	if _mist.visible:
		_mist.global_position.y = mist_level
		(_mist.process_material as ParticleProcessMaterial).direction = dir
	var dusty := dust.a * smoothstep(0.1, 0.8, gust) if Settings.get_quality() > 0 else 0.0
	_veils.visible = maxf(_storm, dusty) > 0.01
	if _veils.visible:
		(_veils.process_material as ParticleProcessMaterial).direction = dir
		_veils.position = Vector3(0.0, 1.8, 0.0) - dir * 10.0
		_veils_look.set_shader_parameter(&"tint", Color(dust, SNOW_VEIL.a).lerp(SNOW_VEIL, _storm))
		_veils_look.set_shader_parameter(&"strength", maxf(_storm * clampf(force * 1.2, 0.35, 1.0), dusty))


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if OS.is_debug_build() and key and key.pressed and not key.echo and key.keycode == KEY_V:
		var t := create_tween()
		t.tween_property(self, "_test_gust", 1.0, 3.0).set_trans(Tween.TRANS_SINE)
		t.tween_interval(4.0)
		t.tween_property(self, "_test_gust", 0.0, 5.0).set_trans(Tween.TRANS_SINE)
