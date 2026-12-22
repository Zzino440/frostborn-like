class_name Boulder
extends StaticBody3D
## Masso o sperone non scavabile delle zone rocciose (docs/world.md → «Pietraia, cosa la distingue»): il modello della
## roccia di calcare scalato e affondato nel terreno, senza raccolta. Il corpo resta a scala 1 (Godot non vuole scale
## non uniformi sulle collisioni): si scala solo il modello e si rifà il cilindro di collisione su misura.
## Lo mette `ZoneProps`, che chiama `setup` prima di aggiungerlo.

const RADIUS := 0.66   ## raggio del modello a scala 1 (come la collisione di rock.tscn)
const HEIGHT := 1.06   ## altezza del modello a scala 1

var _wide := 2.0
var _tall := 2.0
var _sink := 0.3
var _tilt := 0.0
var _tilt_dir := 0.0
var _material: Material


## `wide`/`tall`: scala in pianta e in altezza; `sink`: quota dell'altezza sotto terra; `tilt`: inclinazione (rad);
## `material`: la roccia della zona (null = il calcare del modello).
func setup(wide: float, tall: float, sink: float, tilt: float, rng: RandomNumberGenerator, material: Material = null) -> void:
	_wide = wide
	_tall = tall
	_sink = sink
	_tilt = tilt
	_tilt_dir = rng.randf() * TAU
	_material = material


func _ready() -> void:
	var model: Node3D = $Model
	model.basis = Basis(Vector3(cos(_tilt_dir), 0, sin(_tilt_dir)), _tilt) * Basis.from_scale(Vector3(_wide, _tall, _wide))
	model.position.y = -HEIGHT * _tall * _sink
	if _material:
		(model.get_node(^"Boulder") as MeshInstance3D).material_override = _material
	var shape := CylinderShape3D.new()
	shape.radius = RADIUS * _wide * 0.9
	shape.height = HEIGHT * _tall * (1.0 - _sink)
	var collision: CollisionShape3D = $Collision
	collision.shape = shape
	collision.position.y = shape.height * 0.5
