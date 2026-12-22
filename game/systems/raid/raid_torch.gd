extends Node3D
## Fiaccola in mano a chi viene per il fuoco (RaidMood): una fiamma che trema e una luce sola, senza ombre. Morto lui, si spegne.

@export var flame: MeshInstance3D
@export var light: OmniLight3D

var _time := randf() * 10.0
var _power := 1.0


func _process(delta: float) -> void:
	_time += delta
	flame.global_basis = Basis.from_scale(Vector3.ONE * (0.94 + 0.08 * sin(_time * 11.0)) * _power)   # sempre dritta, comunque si muova la mano
	light.light_energy = (1.5 + 0.35 * sin(_time * 13.0) * sin(_time * 6.3)) * _power


func go_out() -> void:
	var tween := create_tween()
	tween.tween_property(self, ^"_power", 0.01, 0.7)
	tween.tween_callback(func() -> void:
		set_process(false)
		flame.hide()
		light.hide())
