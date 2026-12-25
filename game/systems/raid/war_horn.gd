extends StaticBody3D
## Il corno di guerra su un palo, nell'angolo della casella del focolare: lì non ci si costruisce niente (Raid lo mette in piedi
## dal secondo gradino). Il pulsante contestuale apre la scheda «Assalto».

const ICON := preload("res://assets/ui/icons/ui_war_horn_base_icon_v01.svg")
const CORNER := Vector3(0.84, 0.0, 0.84)       ## dal centro del focolare

@export var horn: Node3D
@export var blast: AudioStreamPlayer3D
@export var shape: CollisionShape3D

var use := Interactable.new()


func _ready() -> void:
	use.icon = ICON
	use.on_map = false                     # sta attaccato al focolare, che ha già il suo segno
	add_child(use)
	use.used.connect(func(_by: Node3D) -> void:
		var hud := get_tree().current_scene.get_node_or_null(^"Hud")
		if hud:
			hud.open_panel(&"RaidPanel"))
	stand(global_position, false)


func stand(hearth: Vector3, on: bool) -> void:
	global_position = hearth + CORNER
	visible = on
	shape.disabled = not on
	use.active = on


## Il richiamo: il corno si alza e vibra finché suona.
func sound() -> void:
	blast.play()
	var tween := create_tween()
	tween.tween_property(horn, ^"rotation:z", 0.32, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for i in 28:
		tween.tween_property(horn, ^"rotation:x", 0.03 if i % 2 == 0 else -0.03, 0.11)
	tween.tween_property(horn, ^"rotation", Vector3.ZERO, 0.5).set_trans(Tween.TRANS_SINE)
