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
const SONG_STONE := preload("res://game/systems/galdr/song_stone.tscn")

var king: Node3D
var loot := {}                         ## oggetto → quantità del baule del re
var song: GaldrData

var _lid: MeshInstance3D
var _back_wall: MeshInstance3D
var _back_shape: CollisionShape3D
var _circle: MeshInstance3D
var _started := false


func build(seed_value: int, _mirrored := false) -> void:
	_rng.seed = seed_value
	corridor = true
	add_child(air)
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_iron.begin(Mesh.PRIMITIVE_TRIANGLES)
	_prop.begin(Mesh.PRIMITIVE_TRIANGLES)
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
	add_ascent(CENTER + Vector3(0.0, 0.0, -RADIUS))      # dietro il muro in fondo
	_sew_black()
	_sew_bands()
	_finish(_tool, BarrowKit.STONE, "Stone")
	_finish(_iron, BarrowKit.IRON, "Iron")
	_finish(_prop, BarrowKit.PROP, "Props")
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
		_back_wall = BarrowKit.piece("king_headwall")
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
			_carve(Vector2(1.8, 0.45), where - out * 0.115 + Vector3.UP * 1.5, turn)
	if not door:
		_dark(angle, 0.2, 0.5)                 # il pavimento che sporge dal cerchio
		if not low:
			_dark(angle, 2.3, 1.0)            # la cima della roccia, che si abbassa col muro
	var wall := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(CELL + 0.3, 3.0, 1.4)
	wall.shape = box
	wall.transform = Transform3D(Basis(Vector3.UP, angle), where + out * 0.7 + Vector3.UP * 1.5)
	body.add_child(wall)
	if door:
		_back_shape = wall


## Fuori dal cerchio è terra che si perde nel buio: uno spicchio d'anello per lato, a questa altezza. `cut` = alfa dei vertici (barrow_stone.gdshader).
func _dark(angle: float, height: float, cut: float) -> void:
	var half := TAU / SIDES * 0.52
	var from := Vector3(sin(angle - half), 0.0, cos(angle - half))
	var to := Vector3(sin(angle + half), 0.0, cos(angle + half))
	var near := RADIUS + 0.36
	var far := RADIUS + 5.0
	var most := RADIUS + 1.9               # verso sud si ferma alla porta: oltre c'è il pavimento dell'anticamera
	var far_from := from * minf(far, most / maxf(from.z, 0.01))
	var far_to := to * minf(far, most / maxf(to.z, 0.01))
	var up := CENTER + Vector3.UP * height
	_black.set_normal(Vector3.UP)
	_black.set_color(Color(1, 0.4, 1, cut))
	_black.set_uv(Vector2(0, 1))
	for v: Vector3 in [from * near, to * near, far_to, from * near, far_to, far_from]:
		_black.add_vertex(up + v)
	for v: Vector3 in [from * near, far_to, to * near, from * near, far_from, far_to]:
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
		add_torch(c + Vector3.UP * 0.86, 0.0, Vector2(1.15, 1.5), BarrowKit.fire)
	add_piece("sarcophagus", COFFIN)
	for side in [-1.0, 1.0]:       # il sarcofago aperto si aggira: due scatole basse lasciano uscire il re
		_block(COFFIN + Vector3(0.66 * side, 0.0, 0.0), Vector3(0.24, 1.6, 2.6))
	for side: float in [-1.0, 1.0]:       # due zanne attorno alla testa del re, due figure di pietra ai lati del muro scolpito
		add_piece("king_tusk", COFFIN + Vector3(1.35 * side, 0.0, -1.1), 0.0 if side < 0.0 else 180.0)
		var angle := PI + side * 0.3
		var c := CENTER + Vector3(sin(angle), 0.0, cos(angle)) * (RADIUS - 0.8)
		add_piece("statue", c, rad_to_deg(angle) + 180.0)
		_block(c, Vector3(1.2, 2.8, 1.2))
	_lid = BarrowKit.piece("lid")
	_lid.layers = 2
	add_child(_lid)
	_lid.position = COFFIN + Vector3.UP * 0.85
	_circle = BarrowKit.carving(BarrowKit.CIRCLE, Vector2(7.4, 7.4))
	add_child(_circle)
	_circle.position = CENTER + Vector3.UP * 0.03
	_circle.rotation_degrees.x = -90.0


func holds(point: Vector3) -> bool:
	return BarrowTrap.flat(to_local(point), CENTER) < RADIUS


func light_area() -> Rect2:
	var wide := RADIUS + 5.0
	return Rect2(-wide, CENTER.z - RADIUS - 11.0, wide * 2.0, RADIUS * 2.0 + 13.0)


func edges(p: Vector3) -> Vector2:
	var out := p - CENTER
	var inside := RADIUS - Vector2(out.x, out.z).length()
	if inside < 1.0 and absf(p.x) < 1.3 + maxf(-inside, 0.0):       # il passaggio da sud e la scala a nord
		return Vector2(maxf(1.2 - absf(p.x), inside), 5.0)
	return Vector2(inside, inside if inside > 0.0 and out.z > RADIUS * 0.42 else 5.0)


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
		light_flame(i, 1.5)
		await _wait(0.34)
	await _wait(0.5)
	BarrowKit.glow(_circle, 0.5, 1.6)
	await open_coffin(_lid, COFFIN)
	await _wait(0.45)
	await climb_out(king, COFFIN)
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
	BarrowKit.dress_chest(chest)
	_raise(chest, COFFIN + Vector3(-2.0, 0.0, 1.3), 18.0)
	chest.fill(loot)
	if song:
		var stone := SONG_STONE.instantiate()
		stone.galdr = song
		_raise(stone, COFFIN + Vector3(2.2, 0.0, 1.75), -14.0)


func _open_back() -> void:
	BarrowKit.sound(self, BarrowKit.WALL, _back_wall.global_position, 2.0, 1.13)
	BarrowKit.dust(self, _back_wall.global_position + Vector3(0.0, 0.1, 0.3), Vector3(1.0, 0.05, 0.3), 24)
	var tween := create_tween()
	tween.tween_property(_back_wall, ^"position:y", -3.2, 2.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(func() -> void:
		_back_wall.visible = false
		_back_shape.set_deferred(&"disabled", true))
