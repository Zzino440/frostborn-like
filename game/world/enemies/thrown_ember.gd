class_name ThrownEmber
extends Node3D
## Una brace lanciata (EnemyMoveData.thrown): esce dalla mano più alta di chi la tira e cade dov'è il cerchio a terra, nell'istante in cui
## si chiude. Solo da vedere: il colpo è di EnemyMoves. Una fiamma e una scia, si toglie da sé.

const HIGH := 2.0                      ## metri a cui sale oltre la linea fra mano e terra
const TAIL := 1.9                      ## metri di scia
const WIDE := 0.42
const EMBER := Color(1.0, 0.42, 0.1)
const HANDS: Array[StringName] = [&"LeftHand", &"RightHand"]

var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _seconds := 1.0
var _time := 0.0
var _tail := WeaponTrail.tail(TAIL, WIDE, EMBER)


static func throw(who: Enemy, to: Vector3, seconds: float) -> ThrownEmber:
	var me := ThrownEmber.new()
	var hands := HANDS.map(func(bone: StringName) -> Vector3: return who.bone_at(bone).origin)
	me._from = hands[0] if hands[0].y > hands[1].y else hands[1]
	me._to = to
	me._seconds = maxf(seconds, 0.1)
	who.get_parent().add_child(me)
	me.global_position = me._from
	return me


func _ready() -> void:
	var flame := Fire.new()
	flame.wide = false
	flame.size = Vector2(0.4, 0.55)
	flame.halo = 0.6
	flame.sparks = 3
	add_child(flame)
	_tail.scale.z = 0.01
	add_child(_tail)


func _process(delta: float) -> void:
	_time += delta
	var t := minf(_time / _seconds, 1.0)
	var was := global_position
	global_position = _from.lerp(_to, t) + Vector3.UP * HIGH * 4.0 * t * (1.0 - t)
	if not was.is_equal_approx(global_position):
		_tail.look_at(global_position * 2.0 - was)
		_tail.scale = Vector3(1.0, 1.0, minf(was.distance_to(_from) / TAIL, 1.0) + 0.01)
	if t >= 1.0:
		queue_free()
