class_name BarrowHall
extends BarrowRoom
## La sala del re (docs/dungeon.md → «La sala del re»): rotonda, quattro pilastri dietro cui ripararsi (e che cadono: BarrowPillar), otto
## bracieri spenti e un sarcofago in fondo. Chi arriva in mezzo la accende: i bracieri prendono uno dopo l'altro, il coperchio cade, il re si alza.
## Caduto lui, dal pavimento sale il suo baule, si illumina la pietra del canto e il muro in fondo lascia passare la luce di fuori.

signal king_rose(king: Node3D)
signal king_fell
signal way_opened                      ## il muro in fondo si muove

const SIDES := 28
const RADIUS := CELL * SIDES / TAU
const CENTER := Vector3(0.0, 0.0, -1.0 - RADIUS)
const COFFIN := CENTER + Vector3(0.0, 0.0, -4.7)
const BRAZIERS: Array[float] = [28.0, -28.0, 66.0, -66.0, 104.0, -104.0, 146.0, -146.0]   ## gradi da sud, nell'ordine in cui si accendono
const STIRS := 5                       ## al braciere che prende, da sotto il coperchio si sente bussare
const WAKE := 8.6                      ## metri dal sarcofago a cui comincia tutto
const SONG_STONE := preload("res://game/systems/galdr/song_stone.tscn")
const GLOOM := 0.3                     ## quanto si vede la roccia attorno finché il re dorme (BarrowRift.dim)

var king: Node3D
var loot := {}                         ## oggetto → quantità del baule del re
var song: GaldrData

var coffin_size := Vector3.ONE         ## prima di `build`: quella di chi ci dorme (`BarrowData.king_coffin`)
var coffin: BarrowCoffin               ## `lay` ci mette il re
var _back_wall: MeshInstance3D
var _back_shape: CollisionShape3D
var _circle: MeshInstance3D
var _started := false


func build(seed_value: int, _mirrored := false) -> void:
	_rng.seed = seed_value
	_lay(seed_value)
	BarrowRift.dim(GLOOM)
	corridor = true
	add_child(air)
	add_child(melt)
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_iron.begin(Mesh.PRIMITIVE_TRIANGLES)
	_prop.begin(Mesh.PRIMITIVE_TRIANGLES)
	_drawn.begin(Mesh.PRIMITIVE_TRIANGLES)
	body.name = "Body"
	body.set_meta(&"surface", &"stone")
	add_child(body)
	var cells_across := int(ceil(RADIUS / CELL)) + 1
	for x in range(-cells_across, cells_across + 1):
		for z in range(-cells_across, cells_across + 1):
			var c := CENTER + Vector3(x * CELL, 0.0, z * CELL)
			var far := (c - CENTER).length()
			if far < RADIUS + 1.3:             # la sala del re è lastricata, in mezzo più che ai muri
				_ground(c, Vector2i(x, z), _worn(Vector2i(x, z), BarrowKit.look.paved + 0.4 - maxf(far - 4.0, 0.0) * 0.1))
	for side in [-1.0, 1.0]:
		add_piece("verge_%d" % _rng.randi_range(0, 2), Vector3(1.05 * side, 0.0, 0.1), -90.0 * side)
	for k in range(1, SIDES):
		_side(TAU * k / SIDES, k == SIDES / 2)
	_furnish_hall()
	add_ascent(CENTER + Vector3(0.0, 0.0, -RADIUS))      # dietro il muro in fondo
	melt.finish()
	_sew_drawn()
	_sew_bands()
	_finish(_tool, BarrowKit.STONE, "Stone")
	_finish(_iron, BarrowKit.IRON, "Iron")
	_finish(_prop, BarrowKit.PROP, "Props")
	_block(CENTER + Vector3.DOWN, Vector3(RADIUS * 2.0 + 8.0, 1.0, RADIUS * 2.0 + 14.0))
	_block(Vector3(-2.0, 0.0, 0.0), Vector3(2.0, 3.0, 3.0))
	_block(Vector3(2.0, 0.0, 0.0), Vector3(2.0, 3.0, 3.0))


## Le lastre a cavallo del cerchio si spezzano appena fuori e cadono: più in là c'è il vuoto (BarrowRift).
func _ground(where: Vector3, cell: Vector2i, many: int) -> void:
	if (where - CENTER).length() < RADIUS - 1.0:
		super(where, cell, many)
		return
	var room_tool := _tool
	_tool = SurfaceTool.new()
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	super(where, cell, many)
	var arrays := _tool.commit_to_arrays()
	_tool = room_tool
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i in points.size():
		var out := points[i] - CENTER
		if Vector2(out.x, out.z).length() > RADIUS + 0.7 and (absf(points[i].x) > 1.3 or out.z < 0.0):
			points[i].y -= 3.0
	arrays[Mesh.ARRAY_VERTEX] = points
	var broken := ArrayMesh.new()
	broken.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_tool.append_from(broken, 0, Transform3D())


## Un lato del cerchio: muro pieno a nord, bordo basso verso la camera. `door` = il muro che si apre alla fine.
func _side(angle: float, door: bool) -> void:
	var out := Vector3(sin(angle), 0.0, cos(angle))
	var where := CENTER + out * RADIUS
	var turn := rad_to_deg(angle) + 180.0
	var low := out.z > 0.42
	if door:
		_back_wall = BarrowKit.piece(_wall_name(angle))
		_back_wall.layers = 2
		add_child(_back_wall)
		_back_wall.position = where
		_back_wall.rotation_degrees.y = turn
	elif low:
		add_piece("verge_%d" % _rng.randi_range(0, 2), where, turn)
	else:
		var shape := _wall_name(angle)
		_stand(shape, where, turn)
		if shape.begins_with("wall_") and not shape.begins_with("wall_upright") and _rng.randf() < 0.5:
			_stand("frieze", where, turn)
			_carve(Vector2(1.8, 0.45), Transform3D(Basis(Vector3.UP, deg_to_rad(turn)), where - out * 0.115 + Vector3.UP * 1.5), 0.0 if _ducks(where) else BarrowAir.STAYS)
	var wall := _fence(angle, RADIUS, Vector3(CELL + 0.3, 3.0, 1.4))
	if door:
		_back_shape = wall


## Un pezzo di muro del cerchio: resta intero. Il PG lo copre solo il lato appena a sud del centro, che si dissolve tutto insieme.
func _stand(piece: String, where: Vector3, turn: float) -> void:
	var pin := Vector2(where.x, where.z if _ducks(where) else STILL)       # −ALWAYS schiarirebbe la roccia (barrow_stone)
	(_prop if BarrowKit.is_prop(piece) else _tool).append_from(pinned(BarrowKit.mesh(piece), pin), 0, Transform3D(Basis(Vector3.UP, deg_to_rad(turn)), where))


func _ducks(where: Vector3) -> bool:
	return where.z > CENTER.z + 0.1


## Il pezzo che sta in un lato di muro intero: attorno al re un cerchio di pietre in piedi, ogni tanto un tratto a secco.
func _wall_name(angle: float) -> String:
	var degrees := absf(rad_to_deg(wrapf(angle, -PI, PI)))
	if degrees > 179.0:
		return "king_headwall"
	if absf(degrees - 128.6) < 3.0:
		return "niche"
	return ("wall_upright_%d" if _rng.randf() < 0.35 + BarrowKit.look.rough * 0.5 else "wall_%d") % _rng.randi_range(0, 2)


## Una scatola che chiude un lato del cerchio, da `near` metri dal centro in fuori.
func _fence(angle: float, near: float, size: Vector3) -> CollisionShape3D:
	var box := BoxShape3D.new()
	box.size = size
	var shape := CollisionShape3D.new()
	shape.shape = box
	shape.transform = Transform3D(Basis(Vector3.UP, angle), CENTER + Vector3(sin(angle), 0.0, cos(angle)) * (near + size.z * 0.5) + Vector3.UP * size.y * 0.5)
	body.add_child(shape)
	return shape


func _furnish_hall() -> void:
	for degrees in [45.0, 135.0, 225.0, 315.0]:
		var c := CENTER + Vector3(sin(deg_to_rad(degrees)), 0.0, cos(deg_to_rad(degrees))) * 4.9
		add_pillar(c)
	for degrees in BRAZIERS:
		var c := CENTER + Vector3(sin(deg_to_rad(degrees)), 0.0, cos(deg_to_rad(degrees))) * (RADIUS - 1.35)
		add_piece("brazier", c)
		add_piece("coals", c)
		add_post(c, 0.4, 1.2)
		add_torch(c + Vector3.UP * 0.86, 0.0, Vector2(1.35, 1.5), BarrowKit.fire)
	for side: float in [-1.0, 1.0]:       # due zanne attorno alla testa del re, due figure di pietra ai lati del muro scolpito
		add_piece("king_tusk", COFFIN + Vector3(1.5 * side, 0.0, -2.0), 0.0 if side < 0.0 else 180.0)
		var angle := PI + side * 0.3
		var c := CENTER + Vector3(sin(angle), 0.0, cos(angle)) * (RADIUS - 0.8)
		add_piece("statue", c, rad_to_deg(angle) + 180.0)
		_block(c, Vector3(1.2, 2.8, 1.2))
	_tomb(BarrowKit.CIRCLE)


## I suoi pilastri non si cuciono con la sala: possono cadere (BarrowPillar), e allora la luce passa dov'erano.
func add_pillar(where: Vector3) -> void:
	var piece := BarrowKit.look.pillars[_rng.randi_range(0, BarrowKit.look.pillars.size() - 1)]
	var pillar := BarrowPillar.of(piece, 0.0 if piece == &"pillar_stone" else _rng.randf_range(0.0, 360.0))
	pillar.position = where
	add_child(pillar)
	if piece == &"pillar_stone":           # la fascia scolpita se ne va con lui
		var band := BarrowKit.carving(BarrowKit.BAND, Vector2(0.62, 0.155))
		band.set_instance_shader_parameter(&"stays", 1.0)
		band.position = Vector3(0.0, 1.78, 0.34)
		pillar.add_child(band)
		pillar.fell.connect(band.queue_free)
	shades.append(Vector4(where.x, where.z, BarrowPillar.RADIUS, 1.0))
	pillar.fell.connect(_on_pillar_fell.bind(shades.size() - 1))


## `i` = il suo posto in `shades`: il moncone ha ancora il suo buio al piede, ma la luce gli passa sopra.
func _on_pillar_fell(i: int) -> void:
	shades[i].w = 0.0
	opened_up.emit()


## Il sarcofago col suo coperchio e il cerchio scolpito in mezzo alla sala.
func _tomb(circle: Texture2D) -> void:
	coffin = BarrowCoffin.place(self, COFFIN, coffin_size)
	_circle = BarrowKit.carving(circle, Vector2(7.4, 7.4))
	add_child(_circle)
	_circle.position = CENTER + Vector3.UP * 0.03
	_circle.rotation_degrees.x = -90.0


func holds(point: Vector3) -> bool:
	return BarrowTrap.flat(to_local(point), CENTER) < RADIUS


func far_end() -> Vector3:
	return CENTER + Vector3(0.0, 0.0, -RADIUS)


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


## Luce, coperchio, re.
func _awaken() -> void:
	coffin.kindled.connect(gasp)
	await _light_up()
	await coffin.open()
	Health.of(king).died.connect(_on_king_died, CONNECT_ONE_SHOT)
	king_rose.emit(king)


## I bracieri prendono uno dopo l'altro, poi il cerchio a terra.
func _light_up() -> void:
	create_tween().tween_method(BarrowRift.dim, GLOOM, 1.0, 3.2)
	for i in flames.size():
		light_flame(i, 1.5)
		if i == STIRS:
			coffin.stir()
		await _wait(0.34)
	await _wait(0.5)
	BarrowKit.glow(_circle, 0.5, 1.6)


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
	_raise(chest, COFFIN + Vector3(-2.2, 0.0, 1.3), 18.0)
	chest.fill(loot)
	if song:
		var stone := SONG_STONE.instantiate()
		stone.galdr = song
		_raise(stone, COFFIN + Vector3(2.2, 0.0, 2.9), -14.0)


func _open_back() -> void:
	way_opened.emit()
	let_day_in()
	BarrowKit.works(self, BarrowKit.WALL, _back_wall.global_position, 3.0, 1.13)
	BarrowKit.dust(_back_wall.global_position + Vector3(0.0, 0.1, 0.3), Vector3(1.0, 0.05, 0.3), 24)
	var tween := create_tween()
	tween.tween_property(_back_wall, ^"position:y", -3.2, 2.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(func() -> void:
		_back_wall.visible = false
		_back_shape.set_deferred(&"disabled", true))
