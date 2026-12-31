extends Node
## Impostazioni del giocatore (autoload Settings): salvate in user://settings.cfg, applicate all'avvio.
## Volume per bus da 0 a 1: 1 = il livello del mix scritto in default_bus_layout.tres, non 0 dB
## (la musica al 100% resta di sottofondo). 0 o «muto» = bus spento; il muto tiene il volume per quando si riaccende.
## Grafica (docs/optimization.md): qualità Bassa/Media/Alta, risoluzione 3D (scelta a mano = «Personalizzata»),
## limite FPS (nei tumuli 60, se non lo si spegne), antialiasing (MSAA 2× sul 3D, sul PC anche FXAA), mostra FPS. Quello che la qualità accende o spegne nella scena lo applica Ambience.
## Gioco: vibrazione del telefono (la applica Haptics) e scossoni della camera (li legge chi muove la camera).

signal changed

const PATH := "user://settings.cfg"
const BUSES: Array[StringName] = [&"Master", &"Music", &"SFX", &"Ambience"]
const QUALITY_NAMES: Array[String] = ["Bassa", "Media", "Alta"]
## Larghezza in pixel a cui si disegna il 3D per qualità (poi ingrandito; l'interfaccia resta nativa):
## il costo della GPU segue i pixel. Telefono 2412 → Alta 0,6; PC 1920 → 0,75.
const QUALITY_WIDTH: Array[float] = [1200.0, 1440.0, 1440.0]
const MIN_SCALE := 0.5

var vibration: bool:
	get:
		return _config.get_value("game", "vibration", true)
	set(on):
		_config.set_value("game", "vibration", on)
		_apply_game()
var camera_shake: bool:
	get:
		return _config.get_value("game", "camera_shake", true)
	set(on):
		_config.set_value("game", "camera_shake", on)
		_apply_game()

var _config := ConfigFile.new()
var _hurry := false                    ## si sta caricando: niente limite di FPS (set_hurry)
var _underground := false   ## la mappa aperta è un tumulo o una cripta (`set_underground`)
var _mix_db := {}   ## bus → volume del mix (dB) letto all'avvio


func _ready() -> void:
	for bus in BUSES:
		_mix_db[bus] = AudioServer.get_bus_volume_db(AudioServer.get_bus_index(bus))
	_config.load(PATH)   # al primo avvio il file non c'è: valgono i predefiniti
	for bus in BUSES:
		_apply(bus)
	get_tree().root.size_changed.connect(_apply_graphics)
	_apply_graphics()
	_apply_game()


func get_volume(bus: StringName) -> float:
	return _config.get_value("audio", bus, 1.0)


func is_muted(bus: StringName) -> bool:
	return _config.get_value("audio", bus + "_muted", false)


func set_volume(bus: StringName, volume: float) -> void:
	_config.set_value("audio", bus, clampf(volume, 0.0, 1.0))
	_apply(bus)


func set_muted(bus: StringName, muted: bool) -> void:
	_config.set_value("audio", bus + "_muted", muted)
	_apply(bus)


func get_quality() -> int:
	return _config.get_value("graphics", "quality", 2)


## Vero se la risoluzione 3D è stata scelta a mano: la qualità si mostra come «Personalizzata».
func is_custom_scale() -> bool:
	return _config.has_section_key("graphics", "render_scale")


## Scala della risoluzione 3D (1 = nativa): quella scelta a mano, se c'è, se no quella della qualità.
func get_render_scale() -> float:
	if is_custom_scale():
		return _config.get_value("graphics", "render_scale")
	return quality_scale(get_quality())


func quality_scale(quality: int) -> float:
	return clampf(QUALITY_WIDTH[quality] / DisplayServer.window_get_size().x, MIN_SCALE, 1.0)


func get_fps_cap() -> int:
	return _config.get_value("graphics", "fps_cap", 30)


## 60 FPS dentro tumuli e cripte, qualunque sia il limite fuori: là sotto c'è poco da disegnare e si combatte da vicino.
func get_smooth_barrows() -> bool:
	return _config.get_value("graphics", "smooth_barrows", true)


func get_antialias() -> bool:
	return _config.get_value("graphics", "antialias", true)


func get_show_fps() -> bool:
	return _config.get_value("graphics", "show_fps", OS.is_debug_build())


## Scegliere una qualità toglie la risoluzione scelta a mano.
func set_quality(quality: int) -> void:
	_config.set_value("graphics", "quality", quality)
	if is_custom_scale():
		_config.erase_section_key("graphics", "render_scale")
	_apply_graphics()


func set_render_scale(scale: float) -> void:
	_config.set_value("graphics", "render_scale", clampf(scale, MIN_SCALE, 1.0))
	_apply_graphics()


func set_fps_cap(fps: int) -> void:
	_config.set_value("graphics", "fps_cap", fps)
	_apply_graphics()


func set_smooth_barrows(on: bool) -> void:
	_config.set_value("graphics", "smooth_barrows", on)
	_apply_graphics()


## Lo dicono tumuli e cripte quando ci si entra e quando si esce.
func set_underground(on: bool) -> void:
	if on == _underground:
		return
	_underground = on
	_apply_cap()


func set_antialias(on: bool) -> void:
	_config.set_value("graphics", "antialias", on)
	_apply_graphics()


func set_show_fps(show: bool) -> void:
	_config.set_value("graphics", "show_fps", show)
	changed.emit()


func reset() -> void:
	_config.clear()
	for bus in BUSES:
		_apply(bus)
	_apply_graphics()
	_apply_game()


## App dietro a un'altra: tutto zitto; al ritorno il volume generale com'era.
func set_silent(on: bool) -> void:
	if on:
		AudioServer.set_bus_mute(AudioServer.get_bus_index(&"Master"), true)
	else:
		_apply(&"Master")


## Lo chiama il pannello quando si chiude, non a ogni passo dello slider.
func save() -> void:
	_config.save(PATH)


func _apply(bus: StringName) -> void:
	var index := AudioServer.get_bus_index(bus)
	var volume := get_volume(bus)
	AudioServer.set_bus_mute(index, is_muted(bus) or volume <= 0.0)
	if volume > 0.0:
		AudioServer.set_bus_volume_db(index, _mix_db[bus] + linear_to_db(volume))
	changed.emit()


func _apply_graphics() -> void:
	get_tree().root.scaling_3d_scale = get_render_scale()
	get_tree().root.msaa_3d = Viewport.MSAA_2X if get_antialias() else Viewport.MSAA_DISABLED
	# aghi, foglie ed erba sono ritagli di texture: l'MSAA non li smussa. Sul telefono FXAA lavora a schermo pieno: spento finché non si misura
	get_tree().root.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if get_antialias() and not OS.has_feature("mobile") else Viewport.SCREEN_SPACE_AA_DISABLED
	_apply_cap()
	changed.emit()


func _apply_cap() -> void:
	if _hurry:
		Engine.max_fps = 0
		return
	Engine.max_fps = maxi(get_fps_cap(), 60) if _underground and get_smooth_barrows() else get_fps_cap()


## Schermata di caricamento: si contano fotogrammi, e a 30 al secondo si aspettava il doppio per niente.
func set_hurry(on: bool) -> void:
	_hurry = on
	_apply_cap()


func _apply_game() -> void:
	Haptics.on = vibration
	changed.emit()
