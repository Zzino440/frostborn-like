class_name Shard
extends MeshInstance3D
## Un pezzo che si stacca da un modello e vola via (la porta del Portachiusa): cade, rimbalza, si stende di piatto e resta a terra
## finché non va in polvere. Conti suoi e niente fisica: il pavimento di una cripta è piano, e i pezzi sono al massimo sei.
##   Shard.fling(stanza, mesh, dove, verso * 3.0, 0.4)

const GRAVITY := 11.0
const BOUNCE := 0.32                   ## quanta velocità gli resta a ogni rimbalzo
const RESTS := 7.0                     ## secondi a terra prima di sparire
const SINKS := 1.6                     ## …e in quanti affonda nella polvere

var _speed := Vector3.ZERO
var _spin := Vector3.ZERO              ## asse × radianti al secondo
var _floor := 0.0
var _middle := Vector3.ZERO            ## centro della mesh, nel suo spazio
var _thin := Vector3.UP                ## il suo lato sottile: a terra guarda in su
var _half := 0.05
var _down := false
var _age := 0.0


## `what` sciolto dal suo modello: `at` = dove sta adesso, `push` m/s, `lift` in più verso l'alto. Tiene i materiali che ha.
static func fling(parent: Node3D, what: MeshInstance3D, at: Transform3D, push: Vector3, lift: float, floor_y: float) -> Shard:
	var me := Shard.new()
	me.mesh = what.mesh
	for i in what.mesh.get_surface_count():
		me.set_surface_override_material(i, what.get_active_material(i))
	me.layers = what.layers
	parent.add_child(me)
	me.global_transform = at
	var box := me.get_aabb()
	me._middle = box.get_center()
	me._thin = box.get_shortest_axis()
	me._half = box.get_shortest_axis_size() * at.basis.get_scale().x * 0.5
	me._floor = floor_y
	me._speed = push + Vector3(randf_range(-0.7, 0.7), lift * randf_range(0.7, 1.2), randf_range(-0.7, 0.7))
	me._spin = (Vector3.UP.cross(push).normalized() + Vector3(randf_range(-0.6, 0.6), randf_range(-0.6, 0.6), randf_range(-0.6, 0.6))) * randf_range(3.0, 6.5)
	return me


func _physics_process(delta: float) -> void:
	_age += delta
	if _down:
		_settle(delta)
		return
	_speed.y -= GRAVITY * delta
	_turn(Quaternion(_spin.normalized(), _spin.length() * delta) if _spin.length() > 0.01 else Quaternion.IDENTITY)
	global_position += _speed * delta
	var low := _lowest()
	if low >= _floor or _speed.y >= 0.0:
		return
	global_position.y += _floor - low
	var hard := -_speed.y
	Flurry.puff(global_transform * _middle, clampi(roundi(hard * 2.0), 2, 9), {color = BarrowKit.DUST, spread = Vector3(0.25, 0.03, 0.25), speed = 0.6, lift = 0.35, size = 0.26, life = 0.9, fall = 1.2, bits = 0.3})
	_speed = Vector3(_speed.x * 0.55, hard * BOUNCE, _speed.z * 0.55)
	_spin *= 0.55
	if hard < 1.3:
		_down = true
		_age = 0.0


## A terra: si corica sul lato largo, scivola ancora un poco, e dopo un po' se lo mangia la polvere.
func _settle(delta: float) -> void:
	var up := (global_basis * _thin).normalized()
	var flat := Vector3.UP if up.y >= 0.0 else Vector3.DOWN
	if up.dot(flat) < 0.999:
		_turn(Quaternion.IDENTITY.slerp(Quaternion(up, flat), 1.0 - exp(-14.0 * delta)))
	_speed = _speed.lerp(Vector3.ZERO, 1.0 - exp(-6.0 * delta))
	global_position += Vector3(_speed.x, 0.0, _speed.z) * delta
	var sunk := clampf((_age - RESTS) / SINKS, 0.0, 1.0)
	global_position.y += _floor - _lowest() - sunk * (_half * 2.0 + 0.05)
	if sunk >= 1.0:
		queue_free()


func _turn(by: Quaternion) -> void:
	var there := global_transform * _middle
	global_basis = Basis(by) * global_basis
	global_position += there - global_transform * _middle


func _lowest() -> float:
	var box := get_aabb()
	var low := INF
	for i in 8:
		low = minf(low, (global_transform * box.get_endpoint(i)).y)
	return low
