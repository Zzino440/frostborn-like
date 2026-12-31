class_name CloseButton
extends Button
## «Chiudi» dei pannelli a tutto schermo: si prende in tutta la striscia a destra, non solo sulla X (docs/ui.md → «Comandi»).
## Mentre è premuto la striscia si scurisce.

@onready var _strip: Control = get_parent().get_parent()      ## CloseStrip


func _ready() -> void:
	button_down.connect(func() -> void: _strip.self_modulate.a = 1.7)
	for over: Signal in [button_up, visibility_changed]:          # il pannello può chiudersi col dito ancora giù
		over.connect(func() -> void: _strip.self_modulate.a = 1.0)


func _has_point(point: Vector2) -> bool:
	return _strip.get_global_rect().has_point(get_global_transform() * point)
