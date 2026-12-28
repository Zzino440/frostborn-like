class_name BarrowGate
extends StaticBody3D
## Grata di ferro che cade alle spalle di chi entra nell'ultima sala e si rialza a cose finite. Una chiude anche la strada che dall'ala bassa
## torna nella sala di mezzo, finché non la si apre da dentro. Fra le altre stanze c'è BarrowDoor.

const DEPTH := 2.35
const TIME := 1.5

var is_open := false
var stays := false                     ## non si abbassa coi muri davanti al PG: si deve vedere che è chiusa (da dire prima di metterla nella scena)

var _bars: MeshInstance3D
var _shape := CollisionShape3D.new()


func _init() -> void:
	set_meta(&"surface", &"stone")
	var box := BoxShape3D.new()
	box.size = Vector3(2.2, 3.0, 0.3)
	_shape.shape = box
	_shape.position.y = 1.5
	add_child(_shape)


func _ready() -> void:
	_bars = BarrowKit.piece("grate", BarrowKit.IRON)
	if stays:
		_bars.mesh = BarrowRoom.pinned(_bars.mesh, Vector2(0.001, -BarrowRoom.ALWAYS))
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
	BarrowKit.works(self, BarrowKit.GATE_OPEN, global_position + Vector3.UP)
	BarrowKit.dust(global_position + Vector3.UP * 0.1, Vector3(1.0, 0.05, 0.15), 14)
	var tween := create_tween()
	tween.tween_property(_bars, ^"position:y", -DEPTH, TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	tween.parallel().tween_callback(_shape.set_deferred.bind(&"disabled", true)).set_delay(TIME * 0.6)


## Si richiude dietro chi entra (sala del re).
func close() -> void:
	if not is_open:
		return
	is_open = false
	_shape.set_deferred(&"disabled", false)
	BarrowKit.works(self, BarrowKit.GATE_CLOSE, global_position + Vector3.UP, 2.0)
	create_tween().tween_property(_bars, ^"position:y", 0.0, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
