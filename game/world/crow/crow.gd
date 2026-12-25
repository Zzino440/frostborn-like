class_name Crow
extends Node3D
## Corvo dell'atmosfera delle zone (docs/world.md → «Mappe più vive»). Niente scheletro: si muovono pezzi rigidi dei
## modelli. In volo (`Fly`): ali staccate sulla spalla (WingL/WingR) con la punta piegata sul gomito (…Tip), battiti
## alternati a planate, virate inclinate. Posato (`Perch`, se c'è): testa (`Head`) che gira a scatti, becchettate,
## saltelli; con il PG a meno di `flee_dist` decolla gracchiando e si mette a girare in cerchio.
## ZoneProps lo mette con `circle()` o `perch_at()` subito dopo averlo aggiunto alla scena.

enum State { CIRCLE, PERCHED, TAKEOFF }

const GROUP := &"crows"

const REST_V := 35.0                    ## gradi: il modello ha le ali alzate a «V» come nel concept

@export var flee_dist := 5.0
@export var stays := false              ## posato su una cima stretta: niente saltelli, cadrebbe nel vuoto
@export var circle_height := Vector2(4.0, 6.5)    ## sopra il terreno: la camera è a ~9,6 m, più in alto non si vede
@export var circle_radius := Vector2(5.0, 10.0)
@export var speed := 4.0                ## m/s in cerchio
@export var climb := 0.6                ## m/s con cui, finito il decollo, sale fino alla quota del giro
@export var caws: Array[AudioStream] = []
@export var caw_pause := Vector2(8.0, 20.0)       ## secondi tra un verso e l'altro (chi sta su un nascondiglio insiste)

var state := State.CIRCLE

var _center := Vector3.ZERO
var _radius := 7.0
var _height := 5.0
var _cruise := 5.0                      ## quota del giro: `_height` ci sale piano dopo il decollo
var _angle := 0.0
var _dir := 1.0                         ## verso del giro
var _t := 0.0
var _flap := 0.0                        ## fase del battito
var _flapping := true
var _phase_left := 1.0                  ## secondi prima di passare da battito a planata o viceversa
var _caw_in := 8.0
var _idle_in := 1.0                     ## posato: prossimo gesto
var _vel := Vector3.ZERO
var _player: Node3D

@onready var _fly: Node3D = $Fly
@onready var _perch: Node3D = get_node_or_null(^"Perch")
@onready var _wing_l: Node3D = _fly.find_child("WingL")
@onready var _wing_r: Node3D = _fly.find_child("WingR")
@onready var _tip_l: Node3D = _fly.find_child("WingLTip")
@onready var _tip_r: Node3D = _fly.find_child("WingRTip")
@onready var _head: Node3D = _perch.find_child("Head") if _perch else null
@onready var _caw: AudioStreamPlayer3D = $Caw


## Uno schianto o un urlo in `at`: i corvi posati entro `reach` metri si alzano, uno dopo l'altro.
static func startle(at: Vector3, reach: float, from: Node) -> void:
	for crow: Crow in from.get_tree().get_nodes_in_group(GROUP):
		if crow.state == State.PERCHED and crow.global_position.distance_to(at) < reach:
			crow.create_tween().tween_callback(crow._take_off.bind(at)).set_delay(randf_range(0.05, 0.45))


func _ready() -> void:
	add_to_group(GROUP)
	_player = get_tree().get_first_node_in_group(&"player") as Node3D
	for m: GeometryInstance3D in _fly.find_children("*", "GeometryInstance3D"):
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # in volo l'ombra cadrebbe lontano, slegata
	_t = randf() * 10.0
	_caw_in = randf_range(4.0, 15.0)


## In cerchio attorno a `center` (a terra): altezza, raggio e verso a caso. Con `data` la quota si conta dal punto più
## alto del terreno sotto il giro: su un pendio non sfiora la collina.
func circle(center: Vector3, data: Terrain3DData = null) -> void:
	_center = center
	_radius = randf_range(circle_radius.x, circle_radius.y)
	if data:
		for i in 12:
			var y := Ground.height(data, center + Vector3(cos(TAU * i / 12.0), 0.0, sin(TAU * i / 12.0)) * _radius)
			if is_finite(y):
				_center.y = maxf(_center.y, y)
	_height = randf_range(circle_height.x, circle_height.y)
	_cruise = _height
	_dir = 1.0 if randf() < 0.5 else -1.0
	_angle = randf() * TAU
	_set_state(State.CIRCLE)
	_circle_step(0.0)


## Posato in `p` (sul terreno o in cima a un muro), girato verso `yaw`.
func perch_at(p: Vector3, yaw: float) -> void:
	if not _perch:
		circle(p)
		return
	global_position = p
	_center = p   # al decollo: quota da cui contare l'altezza del giro
	rotation = Vector3(0.0, yaw, 0.0)
	_set_state(State.PERCHED)


func _set_state(s: State) -> void:
	state = s
	var perched := s == State.PERCHED
	_fly.visible = not perched
	if _perch:
		_perch.visible = perched


func _process(delta: float) -> void:
	_t += delta
	match state:
		State.CIRCLE:
			_circle_step(delta)
			_wings(delta)
			_caw_in -= delta
			if _caw_in <= 0.0:
				_caw_in = randf_range(caw_pause.x, caw_pause.y)
				if randf() < 0.5:
					_play_caw()
		State.PERCHED:
			_perched_step(delta)
		State.TAKEOFF:
			_takeoff_step(delta)


func _circle_step(delta: float) -> void:
	_angle += _dir * speed / _radius * delta
	_height = move_toward(_height, _cruise, climb * delta)
	var radial := Vector3(cos(_angle), 0.0, sin(_angle))
	var bob := sin(_t * 0.8) * 0.35 - (sin(_flap) * 0.04 if _flapping else 0.0)
	global_position = _center + radial * _radius + Vector3.UP * (_height + bob)
	var forward := Vector3(-sin(_angle), 0.0, cos(_angle)) * _dir
	basis = Basis.looking_at(forward, Vector3.UP).rotated(forward, _dir * -0.35)   # si inclina verso il centro


## Ali: battiti (più veloci in decollo) alternati a planate quasi piatte con un'ondeggiata.
func _wings(delta: float, fast := false) -> void:
	_phase_left -= delta
	if _phase_left <= 0.0 and not fast:
		_flapping = not _flapping
		_phase_left = randf_range(1.0, 2.2) if _flapping else randf_range(1.5, 4.0)
	var elev := 2.0 + sin(_t * 1.3) * 3.0
	var tip := 4.0
	if _flapping or fast:
		_flap += delta * TAU * (6.5 if fast else 4.0)
		elev = 5.0 + 38.0 * sin(_flap)
		tip = -30.0 * maxf(0.0, cos(_flap))    # nella risalita la punta resta indietro, piegata sul gomito
	_set_wing(elev, tip)


func _set_wing(elev: float, tip: float) -> void:
	var r := deg_to_rad(elev - REST_V)
	_wing_r.rotation.z = r
	_wing_l.rotation.z = -r
	if _tip_r:
		_tip_r.rotation.z = deg_to_rad(tip)
		_tip_l.rotation.z = -deg_to_rad(tip)


func _perched_step(delta: float) -> void:
	if _player and _flat(_player.global_position - global_position) < flee_dist:
		_take_off(_player.global_position)
		return
	_idle_in -= delta
	if _idle_in > 0.0:
		return
	_idle_in = randf_range(0.6, 2.5)
	var tw := create_tween()
	var roll := randf()
	if roll < 0.5 and _head:                                   # testa che gira a scatti
		tw.tween_property(_head, ^"rotation:y", randf_range(-1.0, 1.0), 0.08)
	elif roll < 0.8 or stays:                                  # becchettata
		tw.tween_property(_perch, ^"rotation:x", -0.6, 0.12)
		tw.tween_property(_perch, ^"rotation:x", 0.0, 0.18)
	else:                                                      # saltello di lato o in avanti
		var dir := Vector3.FORWARD.rotated(Vector3.UP, rotation.y + randf_range(-1.2, 1.2))
		var from := global_position
		var to := from + dir * 0.2
		rotation.y += randf_range(-0.6, 0.6)
		tw.tween_method(func(k: float) -> void:
			global_position = from.lerp(to, k) + Vector3.UP * sin(k * PI) * 0.12, 0.0, 1.0, 0.25)


## Via da `danger`.
func _take_off(danger: Vector3) -> void:
	if state != State.PERCHED:
		return
	var away := _flat_dir(global_position - danger)
	_vel = away * 3.0 + Vector3.UP * 3.5
	rotation = Vector3(0.0, atan2(-away.x, -away.z), 0.0)
	_set_state(State.TAKEOFF)
	_play_caw()


func _takeoff_step(delta: float) -> void:
	global_position += _vel * delta
	_vel = _vel.lerp(_flat_dir(_vel) * speed + Vector3.UP * 1.0, delta * 1.5)
	var forward := _flat_dir(_vel)
	basis = Basis.looking_at(forward, Vector3.UP).rotated(forward.cross(Vector3.UP), -0.25)   # muso in su
	_wings(delta, true)
	var ground := _center.y
	if global_position.y > ground + circle_height.x or _vel.y < 1.2:
		_dir = 1.0 if randf() < 0.5 else -1.0
		_radius = randf_range(circle_radius.x, circle_radius.y)
		var to_center := forward.cross(Vector3.UP) * -_dir          # il centro sta dal lato della virata
		_center = Vector3(global_position.x, ground, global_position.z) + to_center * _radius
		_height = global_position.y - ground
		_cruise = maxf(_height, randf_range(circle_height.x, circle_height.y))
		var radial := _flat_dir(global_position - _center)
		_angle = atan2(radial.z, radial.x)
		_flapping = true
		_phase_left = 1.5
		_set_state(State.CIRCLE)


func _play_caw() -> void:
	if caws.is_empty():
		return
	_caw.stream = caws[randi() % caws.size()]
	_caw.pitch_scale = randf_range(0.92, 1.08)
	_caw.play()


func _flat(v: Vector3) -> float:
	return Vector2(v.x, v.z).length()


func _flat_dir(v: Vector3) -> Vector3:
	var f := Vector3(v.x, 0.0, v.z)
	return f.normalized() if f.length() > 0.001 else Vector3.FORWARD
