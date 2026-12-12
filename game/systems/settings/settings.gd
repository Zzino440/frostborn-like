extends Node
## Impostazioni del giocatore (autoload Settings): salvate in user://settings.cfg, applicate all'avvio.
## Volume per bus da 0 a 1: 1 = il livello del mix scritto in default_bus_layout.tres, non 0 dB
## (la musica al 100% resta di sottofondo). 0 o «muto» = bus spento; il muto tiene il volume per quando si riaccende.

signal changed

const PATH := "user://settings.cfg"
const BUSES: Array[StringName] = [&"Master", &"Music", &"SFX", &"Ambience"]

var _config := ConfigFile.new()
var _mix_db := {}   ## bus → volume del mix (dB) letto all'avvio


func _ready() -> void:
	for bus in BUSES:
		_mix_db[bus] = AudioServer.get_bus_volume_db(AudioServer.get_bus_index(bus))
	_config.load(PATH)   # al primo avvio il file non c'è: valgono i predefiniti
	for bus in BUSES:
		_apply(bus)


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


func reset() -> void:
	_config.clear()
	for bus in BUSES:
		_apply(bus)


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
