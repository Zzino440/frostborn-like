class_name BarrowTurnstone
extends StaticBody3D
## Pilastro a tre facce (lupo, corvo, serpente): ogni tocco lo gira di un terzo. La faccia che conta è quella verso chi guarda.

signal turned

const TIME := 0.9
const TURN_ICON := preload("res://assets/third_party/game_icons/cog.svg")

var shown := 0                         ## segno rivolto a sud, indice in BarrowKit.SIGNS
var locked := false

var _model: MeshInstance3D
var _signs: Array[MeshInstance3D] = []
var _use := Interactable.new()
var _turning := false


func _ready() -> void:
	set_meta(&"surface", &"rock")
	_model = BarrowKit.piece("turnstone")
	_model.layers = 2
	add_child(_model)
	for i in 3:
		var angle := deg_to_rad(120.0 * i)
		var carving := BarrowKit.carving(BarrowKit.SIGNS[i], Vector2(0.62, 0.62))
		_model.add_child(carving)
		carving.position = Vector3(sin(angle), 0.0, cos(angle)) * 0.385 + Vector3.UP * 0.86
		carving.rotation.y = angle
		carving.set_instance_shader_parameter(&"stays", 1.0)
		_signs.append(carving)
	_model.rotation.y = deg_to_rad(-120.0 * shown)
	var shape := CollisionShape3D.new()
	var cylinder := CylinderShape3D.new()
	cylinder.radius = 0.55
	cylinder.height = 2.0
	shape.shape = cylinder
	shape.position.y = 1.0
	add_child(shape)
	_use.icon = TURN_ICON
	add_child(_use)
	_use.used.connect(func(_player: Node3D) -> void: turn())


func turn() -> void:
	if _turning or locked:
		return
	_turning = true
	shown = (shown + 1) % 3
	BarrowKit.sound(self, BarrowKit.GRIND, global_position, -2.0, 1.7)
	BarrowKit.dust(self, global_position + Vector3.UP * 0.1, Vector3(0.5, 0.05, 0.5), 10)
	var tween := create_tween()
	tween.tween_property(_model, ^"rotation:y", _model.rotation.y - deg_to_rad(120.0), TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tween.finished
	_turning = false
	turned.emit()


## Risolto: fermo per sempre, col segno acceso.
func lock() -> void:
	locked = true
	_use.active = false
	BarrowKit.glow(_signs[shown], 1.0, 0.8)
