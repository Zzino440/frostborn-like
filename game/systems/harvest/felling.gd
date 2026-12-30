extends Node3D
## L'albero che si abbatte (tree_node.gd): il tronco cede sulla tacca e cade, i rami restano indietro e frustano, quelli sotto si
## piegano lungo il suolo, il fondo salta giù dal ceppo. Resta a terra REST secondi, o finché il PG non ci cammina dentro, e
## sprofonda. Albero e fondo del tronco sono figli suoi e se ne vanno con lui.
## I tempi seguono il suono montato (tree_fall_timber.ogg): chioma a terra a CRASH, fondo a terra a LAND.

const CRASH := 2.0
const DROP := 2.24
const LAND := 2.62
const REST := 6.0
const SINK := 1.8
const CUT_Y := 0.68                ## quota della tacca, la stessa di tools/trees/cut.py e di tree_wood.gdshader
const NEAR := 0.9                  ## metri dal tronco a terra a cui il PG lo fa sparire prima
const EARTH := Color(0.17, 0.135, 0.10, 0.62)      ## terra smossa del sottobosco

var tree: MeshInstance3D
var butt: GeometryInstance3D
var way := Vector3.FORWARD         ## verso della caduta, orizzontale
var size := 1.0
var brushed: Array[ResourceNode]   ## alberi che sfiora
var girth := 0.19                  ## raggio alla tacca
var lying: Vector3                 ## quelli di tree_node.gd
var sheds: Dictionary
var leans := false                 ## piegato dal vento verso +X del modello: cadendo rotola finché la piega non sta di fianco
var t := 0.0
var _hinge: float                  ## dal centro del tronco al legno che cede per ultimo
var _root: Vector3
var _basis: Basis
var _whip_way: Vector2
var _whip := 0.0
var _whip_speed := 0.0
var _land_angle: float
var _rest_angle: float
var _rest_at: Vector3
var _roll: float
var _was := 0.0
var _done := 0


func start(model: MeshInstance3D, cut_end: GeometryInstance3D, cut_angle: float, fall_way: Vector3, touched: Array[ResourceNode]) -> void:
	tree = model
	butt = cut_end
	way = fall_way
	brushed = touched
	_root = model.global_position
	_basis = model.global_basis
	size = _basis.y.length()           # get_scale() è negativa se l’albero è specchiato
	tree.set_instance_shader_parameter(&"chop", 0.0)
	tree.set_instance_shader_parameter(&"felled", 1.0)
	tree.extra_cull_margin = 2.5
	butt.set_instance_shader_parameter(&"chop_dir", cut_angle)
	butt.set_instance_shader_parameter(&"cut_new", 1.0)
	butt.set_instance_shader_parameter(&"snow_shed", 1.0)
	butt.set_instance_shader_parameter(&"felled", 1.0)
	var local := _basis.inverse() * way
	_whip_way = Vector2(local.x, local.z).normalized()
	var r := girth * size
	_hinge = girth * 0.68
	_rest_at = _root + way * 0.52 * size
	_rest_at.y = _ground(_rest_at) + r
	var reach := lying.x * size
	var prop := _rest_at + way * reach
	var top: float = _ground(prop) + lying.y * size
	for i in 6:                        # un dosso in mezzo tiene su il tronco
		var p := _rest_at + way * reach * (i + 1) / 6.0
		top = maxf(top, _rest_at.y + (_ground(p) + r * 0.95 - _rest_at.y) * 6.0 / (i + 1))
	_rest_angle = PI * 0.5 - atan2(top - _rest_at.y, reach)
	_land_angle = acos(clampf((top - _root.y - (CUT_Y + _hinge) * size) / reach, -0.9, 0.9))
	_roll = 0.10 * (1.0 if fmod(absf(_root.x * 7.0 + _root.z * 3.0), 2.0) > 1.0 else -1.0)
	if leans:                          # la piega in su: la chioma resterebbe per aria; in giù: il tronco entrerebbe nel suolo
		var bend := _basis.x.normalized()
		var high := atan2(-bend.dot(way), bend.dot(way.cross(Vector3.UP)))
		_roll = high - (0.10 if absf(high) < PI * 0.5 else signf(high) * PI - 0.10)
	_place(0.0)


func _process(delta: float) -> void:
	t += delta
	var angle := _angle(t)
	var speed := (angle - _was) / maxf(delta, 0.001)
	_was = angle
	# i rami: tirati indietro dall'aria, lanciati avanti dallo schianto
	var pull := -minf(0.10 * speed * speed, 0.42) if t < CRASH else 0.0
	if t >= CRASH and _done < 1:
		_done = 1
		_whip_speed += 3.6
		_crash()
	if t >= LAND and _done < 2:
		_done = 2
		_whip_speed += 1.5
		_thud()
	for i in 3:                        # molla a passi corti: regge anche a 20 FPS
		var h := delta / 3.0
		_whip_speed += ((pull - _whip) * 150.0 - _whip_speed * 7.0) * h
		_whip += _whip_speed * h
	tree.set_instance_shader_parameter(&"whip", _whip_way * _whip)
	tree.set_instance_shader_parameter(&"wind_weight", 1.0 - smoothstep(0.0, 1.5, t))
	_place(t)
	if t > LAND and t < LAND + REST and _walked_into():
		t = LAND + REST
	var down := (t - LAND - REST) / SINK
	if down > 0.0:
		var deep := 1.0 + 1.7 * down * down
		tree.set_instance_shader_parameter(&"felled", deep)
		butt.set_instance_shader_parameter(&"felled", deep)
	if down >= 1.0:
		queue_free()


## Angolo dalla verticale: parte piano, accelera come un'asta che cade; dopo lo schianto rimbalza e si ferma.
func _angle(s: float) -> float:
	if s < CRASH:
		return _land_angle * (cosh(3.2 * s / CRASH) - 1.0) / (cosh(3.2) - 1.0)
	var after := s - CRASH
	var base := lerpf(_land_angle, _rest_angle, smoothstep(DROP, LAND, s))
	var jolt := 0.028 * exp(-9.0 * (s - LAND)) * sin((s - LAND) * TAU * 3.2) if s > LAND else 0.0
	return base + 0.078 * exp(-6.0 * after) * sin(after * TAU * 2.2) - jolt


func _place(s: float) -> void:
	var angle := _angle(s)
	var up := Vector3.UP * cos(angle) + way * sin(angle)                    # verso della cima
	var hinge := _root + Vector3.UP * CUT_Y * size + way * _hinge * size
	var at := hinge - (way * cos(angle) - Vector3.UP * sin(angle)) * _hinge * size
	if s > DROP:                                                            # il fondo scivola dal ceppo e cade
		var k := minf((s - DROP) / (LAND - DROP), 1.0)
		var from := at
		at = from.lerp(_rest_at, 1.0 - (1.0 - k) * (1.0 - k) * 0.9 if k < 1.0 else 1.0)
		var high := from.y - _rest_at.y
		at.y = _rest_at.y + high * (1.0 - k * k) + 0.05 * size * sin(k * PI)
		if s > LAND:
			at.y += 0.035 * size * absf(sin((s - LAND) * TAU * 2.0)) * exp(-9.0 * (s - LAND))
	var turned := Basis(Vector3.UP.cross(way), angle) * _basis
	turned = Basis(up, _roll * (smoothstep(0.7, LAND, s) if leans else smoothstep(CRASH - 0.3, LAND + 0.15, s))) * turned
	tree.global_transform = Transform3D(turned, at - up * CUT_Y * size)
	butt.global_transform = tree.global_transform


func _ground(p: Vector3) -> float:
	return Ground.height(GroundMarks.here.terrain.data, p) if GroundMarks.here else _root.y


func _walked_into() -> bool:
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	if player == null:
		return false
	var to := player.global_position - _rest_at
	to.y = 0.0
	return (to - way * clampf(to.dot(way), 0.0, lying.z * size)).length() < NEAR


func _snowy() -> bool:
	return get_node(^"/root/Seasons").snow_shown >= SnowShed.FROM


## La chioma tocca terra: lascia la neve che aveva, stampa i rami nel manto, alza terra bassa ai due lati, perde aghi e rametti.
## Da vicino lo sente anche la camera.
func _crash() -> void:
	SnowShed.strip(self, 1.0)
	for touched: Variant in brushed:
		if is_instance_valid(touched) and touched.is_in_group(SnowLay.GROUP):
			SnowShed.sway(touched, way, false)
			if touched.has_method(&"shake"):
				touched.shake(way, 1.2)
	if GroundMarks.here == null:
		return
	Crow.startle(_root, SnowShed.SCARES, GroundMarks.here)
	var aside := way.cross(Vector3.UP)
	var dice := Flurry.dice
	var long := lying.z * size
	var leafy: bool = tree.mesh.get_surface_count() > 1
	var boughs := 13 if leafy else roundi(lying.z)
	GroundMarks.drag(GroundMarks.Kind.TRUNK, _root + way * 0.6, _root + way * maxf(long * 0.46, 1.3), true, false)
	for i in boughs:                   # a lisca di pesce, più corti verso la cima, e la punta
		var along := clampf((i + dice.randf_range(-0.4, 0.4)) / boughs, 0.0, 1.0)
		var side := (1.0 if i % 2 else -1.0) * (1.0 if i < boughs - 1 else 0.0)
		var go := (way * dice.randf_range(0.7, 1.3) + aside * side).normalized()
		GroundMarks.leave(GroundMarks.Kind.BRANCH, _root + way * lerpf(0.29, 0.96, along) * long + go * lerpf(0.72, 0.42, along) * size, atan2(go.x, go.z))
	var middle := _root + way * long * 0.7
	var wide := Vector3(absf(way.x) * 0.33 * long + 0.3, 0.1, absf(way.z) * 0.33 * long + 0.3)
	for side: float in [-1.0, 1.0]:
		var at := middle + aside * side * (0.7 if leafy else 0.35)
		if _snowy():
			Flurry.puff(at, 26 if leafy else 14, {spread = wide, speed = 1.2, lift = 1.5, ahead = aside * side * 1.5, size = 0.55, life = 1.2, fall = 1.6, drag = 1.9})
		else:
			Flurry.puff(at, 15 if leafy else 9, {color = EARTH, spread = wide, speed = 0.9, lift = 0.6, ahead = aside * side * 1.9, size = 0.42, life = 0.95, fall = 0.9, drag = 2.2, bits = 0.35})
	for kind: Litter.Kind in sheds:
		Litter.toss(kind, middle + Vector3.UP * 0.3, sheds[kind], _root.y, {spread = wide * 1.2 + Vector3(0.2, 0.1, 0.2), speed = 2.0, lift = 2.6, life = 3.0})
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	var near := 1.0 - player.global_position.distance_to(_root) / SnowShed.SHAKE_FROM if player else 0.0
	if near > 0.0:
		Haptics.tap(0.5 * near)
		player.nudge_camera(way, 0.45 * near)


## Il fondo salta giù dal ceppo e batte a terra.
func _thud() -> void:
	Flurry.puff(_root + way * 0.55 + Vector3.UP * 0.08, 10, {color = Flurry.SNOW if _snowy() else EARTH, spread = 0.22, speed = 0.9, lift = 0.5, size = 0.3, life = 0.7, fall = 1.2, drag = 2.2, bits = 0.35})
