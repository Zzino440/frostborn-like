class_name BarrowHall
extends BarrowRoom
## La sala del re (docs/dungeon.md → «La sala del re»): rotonda, quattro pilastri dietro cui ripararsi, otto bracieri spenti e un
## sarcofago in fondo. Chi arriva in mezzo la accende: i bracieri prendono uno dopo l'altro, il coperchio cade, il re si alza.
## Caduto lui, dal pavimento sale il suo baule, si illumina la pietra del canto e il muro in fondo lascia passare la luce di fuori.

signal king_rose(king: Node3D)
signal king_fell

const SIDES := 28
const RADIUS := CELL * SIDES / TAU
const CENTER := Vector3(0.0, 0.0, -1.0 - RADIUS)
const COFFIN := CENTER + Vector3(0.0, 0.0, -4.7)
const BRAZIERS: Array[float] = [28.0, -28.0, 66.0, -66.0, 104.0, -104.0, 146.0, -146.0]   ## gradi da sud, nell'ordine in cui si accendono
const WAKE := 8.6                      ## metri dal sarcofago a cui comincia tutto
const CHEST := preload("res://game/world/ruins/ruin_chest.tscn")
const SONG_STONE := preload("res://game/systems/galdr/song_stone.tscn")

var king: Node3D
var loot := {}                         ## oggetto → quantità del baule del re
var song: GaldrData
var way_out := Vector3.ZERO            ## in cima alla scala d'uscita (spazio della sala)

var _lid: MeshInstance3D
var _back_wall: MeshInstance3D
var _back_shape: CollisionShape3D
var _circle: MeshInstance3D
var _started := false


func build(seed_value: int, _mirrored := false) -> void:
	_rng.seed = seed_value
	corridor = true
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_iron.begin(Mesh.PRIMITIVE_TRIANGLES)
	_black.begin(Mesh.PRIMITIVE_TRIANGLES)
	body.name = "Body"
	body.set_meta(&"surface", &"stone")
	add_child(body)
	var cells_across := int(ceil(RADIUS / CELL)) + 1
	for x in range(-cells_across, cells_across + 1):
		for z in range(-cells_across, cells_across + 1):
			var c := CENTER + Vector3(x * CELL, 0.0, z * CELL)
			if (c - CENTER).length() < RADIUS + 1.3:
				add_piece("floor_%d" % _rng.randi_range(0, 3), c, 90.0 * _rng.randi_range(0, 3))
	add_piece("floor_1", Vector3.ZERO)
	for side in [-1.0, 1.0]:
		add_piece("ledge", Vector3(1.05 * side, 0.0, 0.1), -90.0 * side)
	for k in range(1, SIDES):
		_side(TAU * k / SIDES, k == SIDES / 2)
	_furnish_hall()
	_exit_stairs()
	_sew_black()
	_finish(_tool, BarrowKit.STONE, "Stone")
	_finish(_iron, BarrowKit.IRON, "Iron")
	_block(CENTER + Vector3.DOWN, Vector3(RADIUS * 2.0 + 8.0, 1.0, RADIUS * 2.0 + 14.0))
	_block(Vector3(-2.0, 0.0, 0.0), Vector3(2.0, 3.0, 3.0))
	_block(Vector3(2.0, 0.0, 0.0), Vector3(2.0, 3.0, 3.0))


## Un lato del cerchio: muro pieno a nord, bordo basso verso la camera. `door` = il muro che si apre alla fine.
func _side(angle: float, door: bool) -> void:
	var out := Vector3(sin(angle), 0.0, cos(angle))
	var where := CENTER + out * RADIUS
	var turn := rad_to_deg(angle) + 180.0
	var low := out.z > 0.42
	if door:
		_back_wall = BarrowKit.piece("wall_1")
		_back_wall.layers = 2
		add_child(_back_wall)
		_back_wall.position = where
		_back_wall.rotation_degrees.y = turn
	elif low:
		add_piece("ledge", where, turn)
	else:
		var shape := "niche" if absf(absf(rad_to_deg(wrapf(angle, -PI, PI))) - 128.6) < 3.0 else "wall_%d" % _rng.randi_range(0, 2)
		add_piece(shape, where, turn)
		if shape != "niche" and _rng.randf() < 0.3:
			add_piece("frieze", where, turn)
			_carve(BarrowKit.BAND, Vector2(1.8, 0.45), where - out * 0.115 + Vector3.UP * 1.5, turn)
	if not door:
		_dark(angle, 0.2, 0.5)                 # il pavimento che sporge dal cerchio
		if not low:
			_dark(angle, 2.55, 1.0)            # la cima della roccia, che si abbassa col muro
	var wall := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(CELL + 0.3, 3.0, 1.4)
	wall.shape = box
	wall.transform = Transform3D(Basis(Vector3.UP, angle), where + out * 0.7 + Vector3.UP * 1.5)
	body.add_child(wall)
	if door:
		_back_shape = wall


## Fuori dal cerchio è tutto nero: uno spicchio d'anello per lato, a questa altezza. `cut` = alfa dei vertici (barrow_stone.gdshader).
func _dark(angle: float, height: float, cut: float) -> void:
	var half := TAU / SIDES * 0.52
	var from := Vector3(sin(angle - half), 0.0, cos(angle - half))
	var to := Vector3(sin(angle + half), 0.0, cos(angle + half))
	var near := RADIUS + 0.36
	var far := RADIUS + 5.0
	var up := CENTER + Vector3.UP * height
	_black.set_normal(Vector3.UP)
	_black.set_color(Color(0, 0, 0, cut))
	for v: Vector3 in [from * near, to * near, to * far, from * near, to * far, from * far]:
		_black.add_vertex(up + v)
	for v: Vector3 in [from * near, to * far, to * near, from * near, from * far, to * far]:
		_black.add_vertex(up + v)


func _furnish_hall() -> void:
	for degrees in [45.0, 135.0, 225.0, 315.0]:
		var c := CENTER + Vector3(sin(deg_to_rad(degrees)), 0.0, cos(deg_to_rad(degrees))) * 4.9
		add_piece("pillar", c, degrees)
		_block(c, Vector3(0.95, 3.0, 0.95))
	for degrees in BRAZIERS:
		var c := CENTER + Vector3(sin(deg_to_rad(degrees)), 0.0, cos(deg_to_rad(degrees))) * (RADIUS - 1.35)
		add_piece("brazier", c)
		add_piece("coals", c)
		_block(c, Vector3(0.7, 1.2, 0.7))
		add_torch(c + Vector3.UP * 0.86, 0.0, Vector2(0.85, 1.25))
		flames[-1].set_instance_shader_parameter(&"intensity", 0.0)
	add_piece("sarcophagus", COFFIN)
	for side in [-1.0, 1.0]:       # il sarcofago aperto si aggira: due scatole basse lasciano uscire il re
		_block(COFFIN + Vector3(0.66 * side, 0.0, 0.0), Vector3(0.24, 1.6, 2.6))
	_lid = BarrowKit.piece("lid")
	_lid.layers = 2
	add_child(_lid)
	_lid.position = COFFIN + Vector3.UP * 0.85
	_circle = BarrowKit.carving(BarrowKit.CIRCLE, Vector2(7.4, 7.4))
	add_child(_circle)
	_circle.position = CENTER + Vector3.UP * 0.03
	_circle.rotation_degrees.x = -90.0


## Dietro il muro in fondo: due metri di passaggio e la scala che sale alla luce.
func _exit_stairs() -> void:
	var from := CENTER + Vector3(0.0, 0.0, -RADIUS)
	add_piece("floor_2", from + Vector3(0.0, 0.0, -1.0))
	add_piece("stairs", from + Vector3(0.0, 0.0, -5.6), 180.0)
	for side in [-1.0, 1.0]:
		for i in 3:
			for level in 2:
				add_piece("wall_%d" % _rng.randi_range(0, 2), from + Vector3(1.2 * side, 2.4 * level, -1.35 - 2.0 * i), -90.0 * side)
	var ramp := CollisionShape3D.new()
	var slope := ConvexPolygonShape3D.new()
	slope.points = PackedVector3Array([from + Vector3(-1.4, 0, -1.8), from + Vector3(1.4, 0, -1.8), from + Vector3(-1.4, LANDING, -5.5),
			from + Vector3(1.4, LANDING, -5.5), from + Vector3(-1.4, LANDING, -9.0), from + Vector3(1.4, LANDING, -9.0),
			from + Vector3(-1.4, 0, -9.0), from + Vector3(1.4, 0, -9.0)])
	ramp.shape = slope
	body.add_child(ramp)
	_block(from + Vector3(-1.7, 0.0, -5.0), Vector3(1.0, 6.0, 7.4))
	_block(from + Vector3(1.7, 0.0, -5.0), Vector3(1.0, 6.0, 7.4))
	way_out = from + Vector3(0.0, LANDING, -6.4)


func holds(point: Vector3) -> bool:
	return BarrowTrap.flat(to_local(point), CENTER) < RADIUS


func floor_plan() -> Array[Rect2]:
	var out: Array[Rect2] = []
	var middle := to_global(CENTER)
	for z in range(-8, 9):
		var half := sqrt(RADIUS * RADIUS - z * z)
		out.append(Rect2(middle.x - half, middle.z + z - 0.5, half * 2.0, 1.0))
	return out


func _physics_process(_delta: float) -> void:
	if _started or king == null:
		return
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	if player and BarrowTrap.flat(player.global_position, to_global(COFFIN)) < WAKE and Health.of(player).is_alive():
		_started = true
		_awaken()


## Bracieri, coperchio, re.
func _awaken() -> void:
	for i in flames.size():
		light_flame(i, 2.4)
		await _wait(0.34)
	await _wait(0.5)
	BarrowKit.glow(_circle, 0.5, 1.6)
	BarrowKit.sound(self, BarrowKit.SLIDE, to_global(COFFIN), 1.0)
	BarrowKit.dust(self, to_global(COFFIN) + Vector3.UP * 0.9, Vector3(0.6, 0.05, 1.2), 24)
	var slide := create_tween()
	slide.tween_property(_lid, ^"position:x", COFFIN.x + 0.75, 1.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	slide.tween_property(_lid, ^"position", COFFIN + Vector3(1.55, 0.42, 0.0), 0.28).set_ease(Tween.EASE_IN)
	slide.parallel().tween_property(_lid, ^"rotation:z", deg_to_rad(-52.0), 0.28)
	await slide.finished
	BarrowKit.sound(self, BarrowKit.SLAB, to_global(COFFIN), 2.0)
	BarrowKit.dust(self, to_global(COFFIN) + Vector3(1.5, 0.2, 0.0), Vector3(0.4, 0.1, 1.2), 26)
	await _wait(0.45)
	king.visible = true
	king.global_position = to_global(COFFIN) + Vector3.DOWN * 1.3
	king.rotation.y = 0.0
	king.process_mode = Node.PROCESS_MODE_INHERIT
	king.set_physics_process(false)
	BarrowKit.sound(self, BarrowKit.KING_RISE, to_global(COFFIN) + Vector3.UP, 3.0)
	var rise := create_tween()
	rise.tween_property(king, ^"global_position:y", global_position.y + 0.3, 1.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	rise.tween_interval(0.5)
	rise.tween_property(king, ^"global_position", to_global(COFFIN + Vector3(0.0, 0.0, 2.2)), 0.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await rise.finished
	king.home = king.global_position
	king.set_physics_process(true)
	king.add_to_group(Targeting.GROUP)
	Health.of(king).died.connect(_on_king_died, CONNECT_ONE_SHOT)
	king_rose.emit(king)


func _on_king_died() -> void:
	king_fell.emit()
	await _wait(1.6)
	_reward()
	await _wait(1.2)
	_open_back()


## Il baule sale dal pavimento a sinistra del sarcofago, la pietra del canto a destra: fra i pilastri, dove si vedono subito.
## Hanno una luce loro: quelle che seguono il PG non ci arrivano.
func _reward() -> void:
	var lamp := BarrowKit.lamp(6.5)
	add_child(lamp)
	lamp.position = COFFIN + Vector3(0.0, 2.6, 3.2)
	create_tween().tween_property(lamp, ^"light_energy", 2.2, 1.5)
	var chest := CHEST.instantiate()
	_raise(chest, COFFIN + Vector3(-2.0, 0.0, 1.3), 18.0)
	chest.fill(loot)
	if song:
		var stone := SONG_STONE.instantiate()
		stone.galdr = song
		_raise(stone, COFFIN + Vector3(2.2, 0.0, 1.75), -14.0)


func _raise(node: Node3D, where: Vector3, turn: float) -> void:
	add_child(node)
	node.position = where + Vector3.DOWN * 1.8
	node.rotation_degrees.y = turn
	BarrowKit.dust(self, to_global(where) + Vector3.UP * 0.1, Vector3(0.6, 0.05, 0.5), 20)
	BarrowKit.sound(self, BarrowKit.SLIDE, to_global(where), -2.0, 0.92)
	create_tween().tween_property(node, ^"position:y", 0.0, 1.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _open_back() -> void:
	BarrowKit.sound(self, BarrowKit.WALL, _back_wall.global_position, 2.0, 1.13)
	BarrowKit.dust(self, _back_wall.global_position + Vector3(0.0, 0.1, 0.3), Vector3(1.0, 0.05, 0.3), 24)
	var tween := create_tween()
	tween.tween_property(_back_wall, ^"position:y", -2.75, 2.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(func() -> void:
		_back_wall.visible = false
		_back_shape.set_deferred(&"disabled", true))


func _wait(seconds: float) -> Signal:
	return get_tree().create_timer(seconds, false).timeout
