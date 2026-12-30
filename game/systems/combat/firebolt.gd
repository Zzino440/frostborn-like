extends "res://game/systems/combat/projectile.gd"
## Il dardo di fuoco del bastone (Staff.cast): vola come una freccia ma segue di più il bersaglio e non resta piantato, scoppia. Chi lo
## tira gli dà `prey` e `strike` e ascolta `popped`, poi `launch`: chi gli sta addosso lo prende già lì.

signal popped(at: Vector3, caught: Health)   ## scoppiato lì; `caught` = chi ha preso in pieno (null = una cosa, la terra, nessuno)

const FLAME_FLY := preload("res://game/systems/combat/sounds/staff_fly.tres")
const FLY_VOLUME := -11.0              ## dB: sotto il lancio (Player.SWING_VOLUME) e molto sotto lo scoppio
const HUSH := 0.05                      ## secondi in cui lancio e volo si spengono sotto lo scoppio, che se no ci si confonde dentro
const EMBER := Color(1.0, 0.42, 0.1)
const TRAIL := Vector2(1.9, 0.36)      ## scia: lunga, larga
const SIZE := Vector2(0.42, 0.55)
const BIG := 1.7                       ## il colpo forte
const MARK := 2.8                      ## metri del segno a terra

var golden := false
var whoosh: AudioStreamPlayer3D        ## il suono del lancio, di chi lo tira
var beast: PackedScene                 ## la bestia di fuoco del terzo colpo, e il segno che lascia (StaffData); null = solo il fuoco
var flies := false
var mark: Texture2D

var _flame := Fire.new()
var _stag: FireStag


## Parte da `from` (la brace) verso `at`, un punto a terra. Fra chi tira e la brace c'è un metro: si guarda prima lì.
func launch(shooter: CollisionObject3D, from: Vector3, at: Vector3, speed: float) -> void:
	_shooter = shooter
	_past.append(shooter.get_rid())
	var big := BIG if golden else 1.0
	_tail = WeaponTrail.tail(TRAIL.x * big, TRAIL.y * big, EMBER)
	_tail.scale.z = 0.01
	add_child(_tail)
	add_child(_shaft)
	_flame.wide = false
	_flame.size = SIZE * big
	_flame.halo = 0.7
	_flame.sparks = 5 if golden else 3
	_flame.top_level = true
	add_child(_flame)
	_flame.burn(1.0 if beast == null else 0.0)
	var way := at + Vector3.UP - from
	_velocity = way.normalized() * speed
	global_position = shooter.global_position + Vector3.UP * HEIGHT
	var near := _ahead(from)
	if near and _meets(near):
		return
	global_position = from
	_velocity.y += ARC * way.length() / speed * 0.5
	look_at(from + _velocity)
	_place_flame()
	if beast:
		_stag = FireStag.follow(get_parent(), beast, self, from, flies)
		_tail.hide()                       # il fuoco è lui
	_air = _sound(FLAME_FLY)
	_air.volume_db = FLY_VOLUME


func _physics_process(delta: float) -> void:
	super(delta)
	_place_flame()
	if _left <= 0.0 and is_physics_processing():
		_hush()
		popped.emit(global_position, null)


func _place_flame() -> void:
	_flame.global_position = global_position - Vector3.UP * _flame.size.y * 0.35


func _meets(hit: Dictionary) -> bool:
	var health := Health.of(hit.collider)
	if health and not health.is_alive():
		health = null
	if health:
		var safe := health.invulnerable
		if strike.is_valid():
			strike.call(health)
		if safe:
			_past.append(hit.rid)
			return false
	set_physics_process(false)
	_hush()
	if beast and _stag == null:            # addosso: nasce e si sfalda lì
		FireStag.follow(get_parent(), beast, self, global_position, flies).scatter(_velocity)
	elif is_instance_valid(_stag):
		_stag.scatter()
	if mark:
		HornMark.burn(get_parent(), mark, Vector3(hit.position.x, _shooter.global_position.y, hit.position.z), _velocity, MARK)
	popped.emit(hit.position, health)
	_pop(hit.position)
	queue_free()
	return true


func _hush() -> void:
	for sound: Variant in [whoosh, _air]:
		if is_instance_valid(sound):
			var close: Tween = sound.create_tween()
			close.tween_property(sound, ^"volume_db", -40.0, HUSH)
			close.tween_callback(sound.queue_free)


## Lo scoppio (FireBlast): quello forte è lo stesso, più grande.
func _pop(at: Vector3) -> void:
	var map := get_tree().get_first_node_in_group(&"game_map")
	var terrain: Terrain3D = map.terrain if map else null          # nei tumuli non c'è: la pietra è piana, sotto i piedi di chi tira
	var ground := Ground.height(terrain.data, at) if terrain else _shooter.global_position.y
	FireBlast.spawn(get_parent(), at, ground, BIG if golden else 1.0, Ground.normal(terrain.data, at) if terrain else Vector3.UP)
