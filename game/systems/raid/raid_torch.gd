extends Node3D
## Fiaccola in mano a chi viene per il fuoco (RaidMood): una fiamma che trema e una luce sola, senza ombre. Morto lui, si spegne.

@export var flame: Fire
@export var light: OmniLight3D

var _time := randf() * 10.0
var _power := 1.0


func _process(delta: float) -> void:
	_time += delta
	flame.burn(_power)
	light.light_energy = (1.5 + 0.35 * sin(_time * 13.0) * sin(_time * 6.3)) * _power


func go_out() -> void:
	var tween := create_tween()
	tween.tween_property(self, ^"_power", 0.01, 0.7)
	tween.tween_callback(func() -> void:
		set_process(false)
		flame.hide()
		light.hide())
