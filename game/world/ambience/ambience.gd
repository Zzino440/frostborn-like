extends Node3D
## Luce della mappa: sole, cielo, luce ambiente, tonemap e nebbia di profondità.
## Versioni di prova da confrontare: tasto L (solo in debug) passa alla successiva.
## Quando se ne sceglie una, resta solo quella (docs/world.md → Decisioni).

@export var preset := 4   ## luce unica per tutte le mappe (D, dal 2026-12-21)
## Nebbia di profondità di questa terra: la luce resta quella unica, cambia solo l'aria. Trasparente = quella del preset.
@export var fog_color := Color(0, 0, 0, 0)
var amb_color := Color(0, 0, 0, 0)     ## tumuli: il freddo di questo, per chi ci cammina (alfa 0 = quello del preset)
@export var fog_begin := FOG_DEPTH_BEGIN   ## metri dalla camera di gioco dove comincia (il personaggio sta a 12,5): allontanandola si sposta con lei
@export var fog_end := FOG_DEPTH_END
@export_range(0.0, 1.0) var fog_max := 0.7   ## quanto copre in fondo (conta solo con `fog_color`)
@export_range(0.0, 1.5) var mist := 0.0      ## nebbia bassa che riempie le conche: quanto si infittisce ogni metro sotto `mist_level`
@export var mist_level := 0.0                ## quota (m) del suo pelo

# sun_elev / sun_yaw in gradi; yaw -135 = luce da dietro a sinistra rispetto alla camera,
# ombre verso il basso a destra dello schermo.
const PRESETS := [
	{
		"name": "0 · attuale (prima della taratura)",
		"sun_elev": 50.0, "sun_yaw": 30.0, "sun_color": Color(1, 0.96, 0.9), "sun_energy": 1.0, "shadow_blur": 1.0,
		"sky_top": Color(0.42, 0.53, 0.66), "sky_horizon": Color(0.74, 0.78, 0.82),
		"amb_sky": 1.0, "amb_color": Color(0, 0, 0), "amb_energy": 1.0,
		"tonemap": Environment.TONE_MAPPER_FILMIC, "exposure": 1.0, "white": 1.0,
		"saturation": 1.0, "contrast": 1.0, "glow": false, "grade": [],
		"fog_color": Color(0.78, 0.81, 0.84), "fog_max": 0.5, "clouds": 0.0,
	},
	{
		"name": "A · mattino limpido nordico",
		"sun_elev": 32.0, "sun_yaw": -140.0, "sun_color": Color(1.0, 0.92, 0.80), "sun_energy": 1.7, "shadow_blur": 1.5,
		"sky_top": Color(0.36, 0.50, 0.68), "sky_horizon": Color(0.78, 0.82, 0.86),
		"amb_sky": 0.6, "amb_color": Color(0.55, 0.65, 0.80), "amb_energy": 1.0,
		"tonemap": Environment.TONE_MAPPER_AGX, "exposure": 1.5, "white": 4.0,
		"saturation": 0.95, "contrast": 1.05, "glow": false,
		"grade": [Color(0.0, 0.005, 0.02), Color(0.50, 0.50, 0.48), Color(1.0, 0.98, 0.94)],
		"fog_color": Color(0.76, 0.81, 0.87), "fog_max": 0.5, "clouds": 0.45,
	},
	{
		"name": "B · coperto freddo",
		"sun_elev": 55.0, "sun_yaw": -125.0, "sun_color": Color(0.88, 0.92, 1.0), "sun_energy": 0.9, "shadow_blur": 3.0,
		"sky_top": Color(0.55, 0.60, 0.66), "sky_horizon": Color(0.78, 0.80, 0.82),
		"amb_sky": 0.5, "amb_color": Color(0.70, 0.75, 0.82), "amb_energy": 1.2,
		"tonemap": Environment.TONE_MAPPER_AGX, "exposure": 1.5, "white": 4.0,
		"saturation": 0.82, "contrast": 1.0, "glow": false,
		"grade": [Color(0.01, 0.015, 0.03), Color(0.48, 0.50, 0.52), Color(0.96, 0.98, 1.0)],
		"fog_color": Color(0.74, 0.77, 0.80), "fog_max": 0.6, "clouds": 0.0,
	},
	{
		"name": "C · tardo pomeriggio dorato",
		"sun_elev": 20.0, "sun_yaw": -150.0, "sun_color": Color(1.0, 0.78, 0.55), "sun_energy": 2.0, "shadow_blur": 1.5,
		"sky_top": Color(0.34, 0.45, 0.64), "sky_horizon": Color(0.86, 0.78, 0.68),
		"amb_sky": 0.5, "amb_color": Color(0.45, 0.55, 0.78), "amb_energy": 1.0,
		"tonemap": Environment.TONE_MAPPER_AGX, "exposure": 1.45, "white": 4.0,
		"saturation": 1.0, "contrast": 1.08, "glow": true,
		"grade": [Color(0.0, 0.01, 0.03), Color(0.515, 0.495, 0.465), Color(1.0, 0.975, 0.92)],
		"fog_color": Color(0.82, 0.80, 0.78), "fog_max": 0.5, "clouds": 0.4,
	},
	{
		# luce unica di tutte le mappe (2026-12-21), tarata sugli screenshot veri dell'utente di un survival mobile di
		# riferimento: cielo coperto, luce diffusa quasi tutta dal cielo, sole debole con ombre morbide e azzurrine, colori
		# spenti e contrasto basso, niente nero. Il PG si legge perché è la cosa più calda della scena (docs/world.md).
		"name": "D · coperto diffuso",
		"sun_elev": 50.0, "sun_yaw": -140.0, "sun_color": Color(1.0, 0.95, 0.88), "sun_energy": 0.75, "shadow_blur": 4.0,
		"sky_top": Color(0.58, 0.63, 0.68), "sky_horizon": Color(0.78, 0.80, 0.82),
		"amb_sky": 0.6, "amb_color": Color(0.62, 0.68, 0.72), "amb_energy": 1.2,
		"tonemap": Environment.TONE_MAPPER_AGX, "exposure": 1.5, "white": 4.0,
		"saturation": 0.85, "contrast": 1.0, "glow": false,
		"grade": [Color(0.01, 0.015, 0.03), Color(0.48, 0.50, 0.51), Color(0.96, 0.98, 1.0)],
		"fog_color": Color(0.46, 0.54, 0.60), "fog_max": 0.5, "clouds": 0.0,
	},
	{
		# al chiuso (tumuli): buio grigio-azzurro appena leggibile, il caldo lo mettono le torce (docs/dungeon.md).
		# `still`: stessa resa colore a ogni qualità e niente ombre del sole (ridisegnavano ogni corpo; le sostituisce BarrowLight)
		"name": "E · tumulo",
		"sun_elev": 62.0, "sun_yaw": -150.0, "sun_color": Color(0.62, 0.74, 0.95), "sun_energy": 0.16, "shadow_blur": 4.0,
		"sky_top": Color(0.004, 0.004, 0.006), "sky_horizon": Color(0.004, 0.004, 0.006),
		"amb_sky": 0.0, "amb_color": Color(0.46, 0.55, 0.70), "amb_energy": 0.9,
		"tonemap": Environment.TONE_MAPPER_FILMIC, "exposure": 1.5, "white": 4.0, "still": true,
		"saturation": 0.95, "contrast": 1.05, "glow": false,
		"grade": [], "fog_color": Color(0.004, 0.004, 0.006), "fog_max": 0.0, "clouds": 0.0,
	},
]

const DAY := 4                         ## indice della luce di tutte le terre: sopra ci scrive l'atmosfera
const OVERCAST := preload("res://data/world/light/overcast.tres")
const COLD_SUN := Color(0.72, 0.84, 1.0)       ## `chill` (assalto): verso dove si sposta il sole…
const COLD_AIR := Color(0.36, 0.48, 0.68)      ## …e la luce ambiente
const COLD := 0.55                             ## di quanto
const DIMMER := 0.8                            ## forza del sole
const NEAREST_FOG := 13.0                      ## la nebbia non comincia mai prima del PG, che sta a 12,5 m dalla camera
const NEAREST_FOG_END := 24.0                 ## …e non si chiude prima di così: attorno al PG i nemici si devono vedere
const GLOW_AT := Vector3(0.0, 2.2, 1.2)        ## chiarore del PG: sopra e verso la camera, rischiara il lato che si vede
const INDOOR := 5                      ## indice della luce dei tumuli
## Fin dove arriva l'ombra del sole, in distanze della camera: sfuma appena oltre l'ultimo pezzo di suolo che si vede. Una fascia
## sola invece di quattro (docs/optimization.md → «60 FPS»): attorno al PG la grana dell'ombra è la stessa, con un quarto della memoria
## (sul telefono l'atlante è 1024: `directional_shadow/size.mobile` in project.godot).
const SHADOW_REACH := 1.8
const FLASH := Color(0.75, 0.84, 1.0)          ## un lampo: di che colore, e quanta luce in più
const FLASH_POWER := 1.0

@onready var _sun: DirectionalLight3D = $Sun
@onready var _env: Environment = $WorldEnvironment.environment
@onready var _wind: Node = $Wind
@onready var _glow: OmniLight3D = $PlayerGlow
@onready var _clouds: CloudShadows = $CloudShadows
var _label: Label
## Quanto è fredda l'aria di adesso, 0–1: la muove l'assalto (RaidMood).
var chill := 0.0:
	set(value):
		chill = value
		_write_air()
## Quanto il cielo è acceso da un lampo adesso, 0–1 (Lightning).
var flash := 0.0:
	set(value):
		flash = value
		_write_air()
## Forza dei fuochi di questa atmosfera (BaseHearth, ForgeFire).
var fire := 1.0
var snowfall: float:   ## fiocchi che cadono adesso, 0–1
	get: return _air.snowfall
var dark: float:       ## quanto è buio adesso, 0–1: il chiarore che serve attorno al PG (GraveFire)
	get: return _air.player_glow
var shafts: float:     ## quanto si vedono adesso i fasci di luce fra gli alberi, 0–1 (SunShafts)
	get: return _air.shafts
var sky: AtmosphereData:   ## l'atmosfera scelta, quella verso cui si sta sfumando
	get: return _to
var _air := AtmosphereData.new()   ## quella che si vede adesso, anche a metà di una dissolvenza
var _from: AtmosphereData
var _to: AtmosphereData = OVERCAST
var _fade: Tween
var _player: Node3D
var _lightning: Lightning   ## solo dove c'è temporale
var _set_back := 0.0        ## m di cui la nebbia arretra adesso, perché la camera è più lontana del solito
var _grade_on := false   # correzione colore spenta di default (da rivalutare, TODO.md); G in debug
## Effetti spenti a mano dalla scheda Grafica del menu Cheat (solo debug, non salvati): chiave → true = spento.
## Chiavi: shadows, clouds, tonemap (resa colore lineare), adjust (regolazioni colore), fog.
var debug_off := {}

## Qualità Media e Bassa (Settings): resa colore Filmic (con le regolazioni colore solo a Media, dal 2026-12-21), con
## l'esposizione ritarata perché i colori restino vicini all'AgX. Bassa spegne anche le regolazioni e le ombre del sole.
## docs/optimization.md → «Qualità grafica».
const FAST_EXPOSURE := 0.8
## Nebbia di profondità dove una terra non dice la sua: comincia appena davanti al PG e vela il fondo dello schermo, che sta a ~21 m
## (27 negli angoli). Prima cominciava a 30: con questa camera non si vedeva mai.
const FOG_DEPTH_BEGIN := 11.5
const FOG_DEPTH_END := 32.0
const USUAL_DISTANCE := 12.5                   ## camera di gioco (PlayerCamera.distance): più lontana (zoom, Costruisci), la nebbia arretra con lei


func _ready() -> void:
	add_to_group(&"ambience")
	Settings.changed.connect(func(): apply(preset))
	_air.blend(_to, _to, 0.0)
	for arg in OS.get_cmdline_user_args():   # -- --light=N per gli screenshot da riga di comando
		if arg.begins_with("--light="):
			preset = int(arg.get_slice("=", 1))
	apply(preset)


## Passa a un'altra atmosfera in `seconds` (0 = subito).
func set_atmosphere(data: AtmosphereData, seconds := 0.0) -> void:
	if _fade:
		_fade.kill()
	_to = data
	if seconds <= 0.0:
		_air.blend(data, data, 0.0)
		apply(preset)
		return
	_from = _air.duplicate()
	_fade = create_tween()
	_fade.tween_method(func(t: float) -> void:
		_air.blend(_from, _to, t)
		_write_air(), 0.0, 1.0, seconds)
	_fade.tween_callback(func() -> void: apply(preset))   # il cielo dei riflessi cambia una volta sola, non a ogni fotogramma


## Luce neutra per la ripresa della minimappa, poi di nuovo quella di adesso.
func show_plain(on: bool) -> void:
	if on:
		_sun.rotation_degrees.x = -PRESETS[DAY].sun_elev
		_sun.light_color = PRESETS[DAY].sun_color
		_sun.light_energy = PRESETS[DAY].sun_energy
		_glow.visible = false
		RenderingServer.global_shader_parameter_set(&"ambient_now", Vector3.ONE * 0.5225)   # il grigio di Minimap._bake (0,75), lineare
	else:
		apply(preset)


## L'atmosfera sopra la luce di base: stato di adesso → freddo dell'assalto → aria della terra.
func _write_air() -> void:
	RenderingServer.global_shader_parameter_set(&"rain_amount", _air.rainfall if preset == DAY else 0.0)   # al chiuso è asciutto
	if not is_node_ready():
		return
	if preset != DAY:
		_share_ambient()
		return
	_sun.rotation_degrees.x = -_air.sun_elevation
	_sun.light_color = _air.sun_color.lerp(COLD_SUN, COLD * chill)
	_sun.light_energy = _air.sun_energy * lerpf(1.0, DIMMER, chill)
	_sun.shadow_blur = _air.shadow_blur
	_sun.shadow_opacity = _air.shadow_opacity
	_sun.shadow_enabled = Settings.get_quality() > 0 and _air.shadow_opacity > 0.01 and not debug_off.get("shadows", false)
	_env.ambient_light_sky_contribution = 0.0
	_env.ambient_light_color = _air.ambient_color.lerp(COLD_AIR, COLD * chill)
	_env.ambient_light_energy = _air.ambient_energy
	var air := _air.air_tint
	if flash > 0.0:
		_env.ambient_light_color = _env.ambient_light_color.lerp(FLASH, flash)
		_env.ambient_light_energy += FLASH_POWER * flash
		air = air.lerp(FLASH * 1.5, flash)
	_share_ambient()
	_env.adjustment_saturation = _air.saturation
	_env.adjustment_contrast = _air.contrast
	var own := fog_color.a > 0.0
	_env.fog_light_color = (fog_color if own else PRESETS[DAY].fog_color as Color) * air
	_env.fog_depth_begin = maxf(fog_begin * _air.fog_reach, minf(fog_begin, NEAREST_FOG)) + _set_back
	_env.fog_depth_end = maxf(fog_end * _air.fog_reach, minf(fog_end, NEAREST_FOG_END)) + _set_back
	_env.fog_density = minf((fog_max if own else PRESETS[DAY].fog_max as float) * _air.fog_thickness, 0.85)
	RenderingServer.global_shader_parameter_set(&"air_tint", Vector3(air.r, air.g, air.b))
	_wind.air_boost = _air.wind
	_wind.snowfall = _air.snowfall
	_wind.rainfall = _air.rainfall
	get_tree().call_group(AmbiencePlayer.GROUP, &"set_rain", _air.rainfall)
	if _air.thunder > 0.0 and not _lightning:
		_lightning = Lightning.new(self)
		add_child(_lightning)
	if _lightning:
		_lightning.power = _air.thunder
	var still := mist * clampf(1.6 - 0.6 * _air.wind, 0.2, 1.0)   # il vento forte la porta via
	_env.fog_height = mist_level
	_env.fog_height_density = still
	var veil := _env.fog_light_color.srgb_to_linear()                # …e a chi se la calcola da sé (crypt_mouth.gdshader)
	RenderingServer.global_shader_parameter_set(&"air_fog", Vector4(veil.r, veil.g, veil.b, _env.fog_density if _env.fog_enabled else 0.0))
	RenderingServer.global_shader_parameter_set(&"air_reach", Vector4(_env.fog_depth_begin, _env.fog_depth_end, mist_level, still if _env.fog_enabled else 0.0))
	_wind.mist = minf(still, 1.0) if Settings.get_quality() > 0 else 0.0   # i banchi; quella che riempie le conche resta
	_wind.mist_level = mist_level + 0.42
	_glow.light_energy = _air.player_glow
	_glow.visible = _air.player_glow > 0.01
	fire = _air.fire


## La luce ambiente anche a chi la somma da sé (terrain_light.gdshader): lineare, come la usa Godot.
func _share_ambient() -> void:
	var c := _env.ambient_light_color.srgb_to_linear() * _env.ambient_light_energy
	RenderingServer.global_shader_parameter_set(&"ambient_now", Vector3(c.r, c.g, c.b))


func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera and &"distance" in camera and not is_equal_approx(_sun.directional_shadow_max_distance, camera.distance * SHADOW_REACH):
		_sun.directional_shadow_max_distance = camera.distance * SHADOW_REACH   # zoom, vista Costruisci
		_set_back = maxf(camera.distance - USUAL_DISTANCE, 0.0)
		_write_air()
	if not _glow.visible:
		return
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group(&"player") as Node3D
		if not _player:
			return
	_glow.global_position = _player.global_position + GLOW_AT


func apply(index: int) -> void:
	preset = posmod(index, PRESETS.size())
	var p: Dictionary = PRESETS[preset]
	_sun.rotation_degrees = Vector3(-p.sun_elev, p.sun_yaw, 0.0)
	_sun.light_color = p.sun_color
	_sun.light_energy = p.sun_energy
	_sun.shadow_blur = p.shadow_blur
	var sky: ProceduralSkyMaterial = _env.sky.sky_material
	var tint := _air.air_tint if preset == DAY else Color.WHITE   # i metalli riflettono l'aria di adesso
	sky.sky_top_color = p.sky_top * tint
	sky.sky_horizon_color = p.sky_horizon * tint
	sky.ground_horizon_color = p.sky_horizon * tint
	_env.background_mode = Environment.BG_COLOR if p.amb_sky == 0.0 else Environment.BG_SKY   # al chiuso niente cielo: nero
	_env.background_color = p.sky_top
	_env.ambient_light_sky_contribution = p.amb_sky
	# dove il cielo non ci mette niente non va nemmeno letto: con la sorgente «cielo» ogni pixel lo leggeva per moltiplicarlo per zero
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR if preset == DAY or p.amb_sky == 0.0 else Environment.AMBIENT_SOURCE_SKY
	_env.ambient_light_color = amb_color if amb_color.a > 0.0 else p.amb_color
	_env.ambient_light_energy = p.amb_energy
	var quality := Settings.get_quality()
	var fast := quality < 2
	_sun.shadow_enabled = quality > 0 and not p.has("still") and not debug_off.get("shadows", false)
	_env.tonemap_mode = Environment.TONE_MAPPER_LINEAR if debug_off.get("tonemap", false) \
			else Environment.TONE_MAPPER_FILMIC if fast else p.tonemap
	_env.tonemap_exposure = p.exposure * (FAST_EXPOSURE if fast and not p.has("still") else 1.0)
	_env.tonemap_white = p.white
	_env.adjustment_enabled = quality > 0 and not debug_off.get("adjust", false)   # anche a Media (scelta dell'utente del 2026-12-21)
	_env.adjustment_saturation = p.saturation
	_env.adjustment_contrast = p.contrast
	_env.adjustment_color_correction = _grade_texture(p.grade) if _grade_on else null
	_env.glow_enabled = p.glow
	_env.glow_intensity = 0.3
	_env.glow_hdr_threshold = 1.2
	# Per distanza e non esponenziale, che velava tutto lo schermo allo stesso modo (docs/world.md → Decisioni).
	# fog_max = opacità massima, raggiunta a fog_end.
	_env.fog_mode = Environment.FOG_MODE_DEPTH
	_env.fog_depth_begin = fog_begin
	_env.fog_depth_end = fog_end
	_env.fog_light_color = fog_color if fog_color.a > 0.0 else p.fog_color
	_env.fog_density = fog_max if fog_color.a > 0.0 else p.fog_max
	_env.fog_enabled = p.amb_sky > 0.0 and not debug_off.get("fog", false)   # al chiuso no: tingerebbe di bruno il nero attorno alle stanze
	_clouds.strength = 0.0 if debug_off.get("clouds", false) else p.clouds   # ombre di nuvole (cloud_shadows.gd): niente col cielo coperto
	_sun.shadow_opacity = 1.0
	_glow.visible = false
	fire = 1.0
	_write_air()


## Correzione colore: curve per canale da tre toni (ombre, medi, luci); vuoto = nessuna.
func _grade_texture(tones: Array) -> Texture2D:
	if tones.is_empty():
		return null
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	g.colors = PackedColorArray(tones)
	var tex := GradientTexture1D.new()
	tex.gradient = g
	return tex


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if OS.is_debug_build() and key and key.pressed and not key.echo and key.keycode == KEY_L:
		apply(preset + 1)
		_show_name()
	elif OS.is_debug_build() and key and key.pressed and not key.echo and key.keycode == KEY_G:
		# confronto: correzione colore accesa/spenta sulla stessa luce
		_grade_on = not _grade_on
		apply(preset)
		_show_name()


func _show_name() -> void:
	if not _label:
		var layer := CanvasLayer.new()
		layer.layer = 100
		add_child(layer)
		_label = Label.new()
		_label.position = Vector2(20, 20)
		_label.add_theme_font_size_override("font_size", 22)
		_label.add_theme_color_override("font_outline_color", Color.BLACK)
		_label.add_theme_constant_override("outline_size", 6)
		layer.add_child(_label)
	var grade := "SÌ" if _env.adjustment_color_correction else "NO"
	_label.text = "Luce: %s   (L = prossima)\nCorrezione colore: %s   (G = accendi/spegni)" % [PRESETS[preset].name, grade]
	_label.modulate.a = 1.0
	create_tween().tween_property(_label, "modulate:a", 0.0, 1.0).set_delay(2.5)
