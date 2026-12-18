extends StaticBody3D
## Muro del kit a tronchi (tools/blender/make_build_kit.py): il modello ha più serie di tronchi, `Logs<serie><n>`.
## Si vede la serie A se il muro corre lungo X e la B se corre lungo Z (sfalsate di mezzo tronco: agli angoli le
## teste si incrociano), e una variante scelta dalla posizione (stessa a ogni avvio). Vale anche per il fantasma.

@export var model: Node3D


func _ready() -> void:
	set_notify_transform(true)
	_pick()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED and is_inside_tree():
		_pick()


func _pick() -> void:
	var serie := "B" if absf(global_basis.x.z) > 0.5 else "A"
	var count := 0
	while model.has_node("Logs%s%d" % [serie, count]):
		count += 1
	var p := global_position
	var pick := posmod(roundi(p.x * 2.0) * 31 + roundi(p.z * 2.0) * 17, maxi(count, 1))
	for child in model.get_children():
		if String(child.name).begins_with("Logs"):
			child.visible = child.name == StringName("Logs%s%d" % [serie, pick])
