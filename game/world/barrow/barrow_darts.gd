class_name BarrowDarts
extends BarrowTrap
## Lastra a scatto: chi ci mette il piede la sente cedere, la striscia si disegna e il muso nel muro sputa i dardi. Poi si riarma.

const STEP := 0.62                     ## metri dal centro della lastra
const WARN := 0.75
const REARM := 2.4
const WIDTH := 1.0

var mouth := Vector3.ZERO              ## bocca del muso (mondo)
var direction := Vector3.RIGHT
var length := 6.0

var _plate: MeshInstance3D
var _wait := 0.0


func _ready() -> void:
	_plate = BarrowKit.piece("plate")
	_plate.layers = 2
	_plate.position.y = 0.05
	add_child(_plate)


func _physics_process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	if player and flat(player.global_position, global_position) < STEP:
		_click()
		return
	for enemy in room.enemies:
		if is_instance_valid(enemy) and Health.of(enemy).is_alive() and flat(enemy.global_position, global_position) < STEP:
			_click()
			return


func _click() -> void:
	_wait = WARN + REARM
	var quiet := hush(global_position)     # può pestarla anche un nemico, lontano
	if quiet > -INF:
		BarrowKit.sound(self, BarrowKit.CLICK, global_position, quiet)
	var tween := create_tween()
	tween.tween_property(_plate, ^"position:y", -0.03, 0.08)
	tween.tween_interval(WARN + REARM - 0.5)
	tween.tween_property(_plate, ^"position:y", 0.05, 0.35)
	var ground := Vector3(mouth.x, 0.0, mouth.z)
	var warning := Telegraph.line(room, ground, direction, length, WIDTH, WARN)
	await warning.landed
	if not is_inside_tree():
		return
	quiet = hush(global_position)
	if quiet > -INF:
		BarrowKit.sound(self, BarrowKit.DARTS, mouth, quiet - 2.0)
	for i in 3:
		_dart(Vector3(0.0, 0.12 * (i - 1), 0.0) + direction.cross(Vector3.UP) * 0.24 * (i - 1), 0.05 * i)
	strike(func(body: Node3D) -> bool: return warning.covers(body.global_position), mouth)


func _dart(offset: Vector3, delay: float) -> void:
	var dart := MeshInstance3D.new()
	var shaft := BoxMesh.new()
	shaft.size = Vector3(0.03, 0.03, 0.5)
	dart.mesh = shaft
	dart.material_override = BarrowKit.IRON
	add_child(dart)
	dart.global_transform = Transform3D(Basis.looking_at(direction), mouth + offset)
	var tween := dart.create_tween()
	tween.tween_property(dart, ^"global_position", mouth + offset + direction * length, length / 22.0).set_delay(delay)
	tween.tween_callback(dart.queue_free)
