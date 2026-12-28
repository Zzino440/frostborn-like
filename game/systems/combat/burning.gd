class_name Burning
extends Node3D
## Chi è preso dal fuoco del bastone arde per un po': una fiamma addosso e una vampata ogni tanto (StaffData.burn). Riaccenderlo fa
## ripartire il conto, non lo raddoppia. Sta nella mappa e gli va dietro: se il corpo si sgretola, la fiamma si spegne e basta.

const META := &"burning"
const FADE := 0.35

static var ticking := false           ## la vampata sta togliendo vita adesso: non è un colpo, chi la prende non si lamenta (Enemy)

var _foe: Health
var _body: Node3D
var _hurt := Callable()
var _left := 0
var _every := 0.7
var _wait := 0.0
var _level := 0.0
var _high := 1.0
var _flame := Fire.new()


## `hurt.call(foe: Health)` a ogni vampata.
static func light(foe: Health, times: int, every: float, hurt: Callable) -> void:
	var body := foe.get_parent() as Node3D
	if not foe.is_alive() or not body.is_inside_tree():
		return
	var old: Variant = body.get_meta(META) if body.has_meta(META) else null
	var me: Burning = old if is_instance_valid(old) else null
	if me == null:
		me = Burning.new()
		me._foe = foe
		me._body = body
		me._wait = every
		me._high = foe.bar_height * 0.42
		body.set_meta(META, me)
		body.get_parent().add_child(me)
		me.global_position = body.global_position + Vector3.UP * me._high
	me._left = times
	me._every = every
	me._hurt = hurt


func _ready() -> void:
	_flame.wide = false
	_flame.size = Vector2(0.62, 0.8)
	_flame.halo = 0.35
	_flame.sparks = 4
	_flame.position.y = -0.25
	add_child(_flame)
	_flame.burn(0.0)


func _process(delta: float) -> void:
	var on := _left > 0 and is_instance_valid(_foe) and _foe.is_alive()
	_level = move_toward(_level, 0.85 if on else 0.0, delta / FADE)
	_flame.burn(_level)
	if is_instance_valid(_body) and _body.is_inside_tree():
		global_position = _body.global_position + Vector3.UP * _high
	if not on:
		if _level <= 0.0:
			queue_free()
		return
	_wait -= delta
	if _wait <= 0.0:
		_wait += _every
		_left -= 1
		_level = 1.35                      # la vampata si vede
		ticking = true
		_hurt.call(_foe)
		ticking = false
