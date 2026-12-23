extends Node3D
## Falò acceso dei campi e dei ritrovi (docs/world.md → «Ambientazione»): la luce tremola e col buio il fuoco conta di più,
## come al focolare di casa (Ambience.fire). Scintille e fumo stanno nella scena.

@onready var _light: OmniLight3D = $Light
@onready var _energy: float = _light.light_energy
@onready var _ambience: Node = get_tree().get_first_node_in_group(&"ambience")
var _time := randf() * 20.0


func _process(delta: float) -> void:
	_time += delta
	_light.light_energy = _energy * (0.86 + 0.14 * sin(_time * 12.0) * sin(_time * 7.1 + 1.0)) * (_ambience.fire if _ambience else 1.0)
