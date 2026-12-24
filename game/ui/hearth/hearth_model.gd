class_name HearthModel
extends LiveView
## Il focolare com'è a un certo gradino, dal vivo nel suo pannello: lo stesso della base (BaseHearth.shown) in un mondo suo.

const HEARTH := preload("res://game/systems/hearth/base_hearth.tscn")

var _hearth: BaseHearth


func _ready() -> void:
	super()
	_hearth = HEARTH.instantiate()
	for part: NodePath in [^"MapMarker", ^"Shape0"]:      # non è un posto dove andare
		_hearth.get_node(part).free()
	_hearth.shown = 1
	%Viewport.add_child(_hearth)
	_on_visibility_changed()


## Cambiando gradino il fuoco divampa e si assesta.
func show_level(level: int) -> void:
	if level != _hearth.shown:
		_hearth.shown = level
		_hearth.flare()


func _on_visibility_changed() -> void:
	super()
	if _hearth:
		_hearth.process_mode = Node.PROCESS_MODE_INHERIT if is_visible_in_tree() else Node.PROCESS_MODE_DISABLED
