class_name BarrowGate
extends StaticBody3D
## Grata di ferro fra due stanze: chiusa finché la stanza non è vuota (o risolta), poi scende nel pavimento.

const DEPTH := 2.35
const TIME := 1.5

var is_open := false

var _bars: MeshInstance3D
var _shape := CollisionShape3D.new()


func _init() -> void:
	set_meta(&"surface", &"rock")
	var box := BoxShape3D.new()
	box.size = Vector3(2.2, 3.0, 0.3)
	_shape.shape = box
	_shape.position.y = 1.5
	add_child(_shape)


func _ready() -> void:
	_bars = BarrowKit.piece("grate", BarrowKit.IRON)
	_bars.layers = 2
	add_child(_bars)


func open(quiet := false) -> void:
	if is_open:
		return
	is_open = true
	if quiet:
		_bars.position.y = -DEPTH
		_shape.disabled = true
		return
	BarrowKit.sound(self, BarrowKit.GRIND, global_position + Vector3.UP, 0.0, 1.35)
	BarrowKit.dust(self, global_position + Vector3.UP * 0.1, Vector3(1.0, 0.05, 0.15), 14)
	var tween := create_tween()
	tween.tween_property(_bars, ^"position:y", -DEPTH, TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	tween.parallel().tween_callback(_shape.set_deferred.bind(&"disabled", true)).set_delay(TIME * 0.6)
	tween.tween_callback(func() -> void: BarrowKit.sound(self, BarrowKit.CHAIN, global_position, -2.0, 0.7))


## Si richiude dietro chi entra (sala del re).
func close() -> void:
	if not is_open:
		return
	is_open = false
	_shape.set_deferred(&"disabled", false)
	BarrowKit.sound(self, BarrowKit.THUD, global_position + Vector3.UP, 0.0, 1.3)
	create_tween().tween_property(_bars, ^"position:y", 0.0, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
