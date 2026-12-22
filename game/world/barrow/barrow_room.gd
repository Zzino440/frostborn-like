class_name BarrowRoom
extends Node3D
## Una stanza dei tumuli (docs/dungeon.md → «Le stanze»). La scena porta solo la **pianta**: un carattere = 2 m, il nord (−Z, verso
## cui si avanza) in alto. Da lì `build` cuce i pezzi del kit in una mesh sola, mette le collisioni, le torce e i segnaposti, che
## `Barrow` riempie (nemici, bauli, trappole). Una stanza nuova è un testo nuovo.
##   #  roccia piena          E  ingresso (sud)       X  uscita (nord)          .  pavimento        spazio  vuoto
##   T  muro con la torcia    S  loculi coi morti     N  nicchia con un draugr che dorme   n  nicchia vuota   F  fregio
##   K  lastra con un segno   V  muso che sputa dardi H  muro crepato           P  pilastro  p  spezzato       l  mozzato
##   B  braciere              D  sarcofago chiuso     C  contenitore            u  urne      o  macerie        t  stele
##   g  guardiano  a  arciere  w  chi porta l'ascia   v  sfiato del fuoco       d  lastra a scatto  A  ascia a pendolo
##   1 2 3  pilastri da girare  *  stanza nascosta dietro H, col baule in $ e un braciere in b (coperta finché non si sfonda)
##   q  roccia senza muro: lì c'è già la cornice della porta ad anelli
## Una riga vuota di roccia attorno la mette `build` da sé.

signal cleared                         ## niente più nemici vivi: la grata si alza

const CELL := 2.0
const SOLID := "#TSNnFKVq"
const KEEP_CLEAR := "XEHvdAV123"       ## accanto a questi segni niente ossa
const HIDDEN := "H*$b"
const LANDING := 2.4                   ## altezza del pianerottolo della scala d'ingresso
const NORTH := Vector2i(0, -1)
const EAST := Vector2i(1, 0)
const SOUTH := Vector2i(0, 1)
const WEST := Vector2i(-1, 0)
const CHEST := preload("res://game/world/ruins/ruin_chest.tscn")

@export_multiline var plan := ""
@export var corridor := false          ## ci si passa e basta: l'uscita non ha la grata
@export var night := 1.0               ## forza delle torce (meno di 1 = stanza più buia)
@export var way_in := false            ## prima stanza: l'ingresso è la scala che scende da fuori
@export var ring_door := false         ## l'uscita è la porta ad anelli: niente portale
@export var way_up := false            ## ultima stanza di una cripta: oltre l'uscita la scala risale alla luce

var cells: Dictionary[Vector2i, String] = {}
var exit_cell := Vector2i.ZERO         ## casella dell'uscita, con l'ingresso in (0, 0)
var torches: Array[Vector3] = []       ## punti luce nello spazio della stanza (torce e bracieri accesi)
var powers: Array[float] = []
var flames: Array[MeshInstance3D] = [] ## una per punto luce, stesso ordine
var spots: Dictionary[String, Array] = {}   ## carattere → caselle, per chi riempie la stanza
var enemies: Array[Node3D] = []        ## vivi o addormentati
var returning := 0                     ## caduti che si stanno rialzando (prova «Ritorno»): la stanza non è ancora vuota
var secret: BarrowSecret               ## muro crepato, se la stanza ne ha uno
var way_out := Vector3.ZERO            ## in cima alla scala d'uscita, dove ce n'è una (`add_ascent`)
var body := StaticBody3D.new()

var _cover: MeshInstance3D             ## tetto nero sulla stanza nascosta
var _tool := SurfaceTool.new()
var _iron := SurfaceTool.new()
var _prop := SurfaceTool.new()         ## arredi e legno (atlante)
var _black := SurfaceTool.new()        ## la roccia piena, che è solo buio
var _rng := RandomNumberGenerator.new()


## Costruisce la stanza. `mirrored` = specchiata sull'asse nord–sud: la stessa pianta non si riconosce.
func build(seed_value: int, mirrored := false) -> void:
	_rng.seed = seed_value
	_read(mirrored)
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_iron.begin(Mesh.PRIMITIVE_TRIANGLES)
	_prop.begin(Mesh.PRIMITIVE_TRIANGLES)
	_black.begin(Mesh.PRIMITIVE_TRIANGLES)
	for cell in cells:
		if is_solid(cell):
			_cap(cell)
		else:
			_floor(cell)
	for cell in cells:
		if not is_solid(cell):
			for side: Vector2i in [NORTH, EAST, SOUTH, WEST]:
				if cells.has(cell + side) and is_solid(cell + side):
					_wall(cell, side)
				elif cells.get(cell + side) == "H" and not cells[cell] in HIDDEN:
					_hide(cell, side)
			_corners(cell)
			_furnish(cell)
	if exit_cell != Vector2i.ZERO:
		if not ring_door:
			add_piece("arch", at(exit_cell) + Vector3(0.0, 0.0, 1.0))
		add_piece("sill", at(exit_cell) + Vector3(0.0, 0.012, 1.0))
	if way_in:
		_stairs()
	else:
		_bones()
	if way_up:
		add_ascent(at(exit_cell) + Vector3(0.0, 0.0, -1.0))
		add_daylight(way_out)
	_sew_black()
	_finish(_tool, BarrowKit.STONE, "Stone")
	_finish(_iron, BarrowKit.IRON, "Iron")
	_finish(_prop, BarrowKit.PROP, "Props")
	_collide()


func is_solid(cell: Vector2i) -> bool:
	return not cells.has(cell) or cells[cell] in SOLID


## Il punto (mondo) sta sul pavimento di questa stanza.
func holds(point: Vector3) -> bool:
	var p := to_local(point) / CELL
	return not is_solid(Vector2i(roundi(p.x), roundi(p.z)))


## Centro della casella nello spazio della stanza.
func at(cell: Vector2i) -> Vector3:
	return Vector3(cell.x * CELL, 0.0, cell.y * CELL)


func spot(mark: String) -> Array:
	return spots.get(mark, [])


## Mesh del kit cucita nella stanza (`turn` in gradi attorno a Y).
func add_piece(piece: String, where: Vector3, turn := 0.0, iron := false, size := 1.0) -> void:
	var basis_turned := Basis(Vector3.UP, deg_to_rad(turn)).scaled(Vector3.ONE * size)
	var mesh := BarrowKit.mesh(piece)
	if piece.begins_with("pillar"):
		mesh = _pinned(mesh, Vector2(where.x, where.z))
	(_prop if BarrowKit.material_for(piece) == BarrowKit.PROP else _iron if iron else _tool).append_from(mesh, 0, Transform3D(basis_turned, where))


## Copia del pezzo col suo punto sul pavimento in UV2: davanti al PG si abbassa tutto insieme. Vertice per vertice (come i muri
## lunghi) un pilastro diventava una piramide nera.
func _pinned(mesh: Mesh, where: Vector2) -> ArrayMesh:
	var arrays := mesh.surface_get_arrays(0)
	var pins := PackedVector2Array()
	pins.resize(arrays[Mesh.ARRAY_VERTEX].size())
	pins.fill(where)
	arrays[Mesh.ARRAY_TEX_UV2] = pins
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out


func add_torch(where: Vector3, power: float, size: Vector2) -> void:
	var flame := BarrowKit.flame(size)
	add_child(flame)
	flame.position = where
	torches.append(where + Vector3.UP * size.y * 0.35)
	powers.append(power * night)
	flames.append(flame)


## Luce di fuori: una chiazza azzurra sul pavimento e il fascio che scende.
func add_daylight(where: Vector3) -> void:
	var pool := BarrowKit.daylight(Vector2(3.6, 4.6))
	add_child(pool)
	pool.position = where + Vector3.UP * 0.06
	pool.rotation_degrees.x = -90.0


## Oltre l'uscita la scala continua a scendere, nel buio (tumulo senza fondo).
func add_descent() -> void:
	var top := at(exit_cell) + Vector3(0.0, 0.0, -1.0)
	var steps := BarrowKit.piece("stairs")
	steps.layers = 2
	add_child(steps)
	steps.position = top + Vector3.DOWN * LANDING
	for side in [-1.0, 1.0]:
		for i in 2:
			var wall := BarrowKit.piece("wall_%d" % i)
			wall.layers = 2
			add_child(wall)
			wall.position = top + Vector3(1.1 * side, -1.6, -1.0 - 2.0 * i)
			wall.rotation_degrees.y = -90.0 * side
	_block(top + Vector3(0.0, 0.0, -0.9), Vector3(4.0, 3.0, 1.0))


## La scala che risale alla luce: due metri di passaggio da `from` verso nord, poi i gradini. Da chiamare mentre si costruisce.
func add_ascent(from: Vector3) -> void:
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


# --- chi si alza da una bara (sala del re, cripte) --------------------------------------------------------------------------------

## Il coperchio scorre di lato e cade.
func open_coffin(lid: Node3D, coffin: Vector3) -> void:
	BarrowKit.sound(self, BarrowKit.SLIDE, to_global(coffin), 1.0)
	BarrowKit.dust(self, to_global(coffin) + Vector3.UP * 0.9, Vector3(0.6, 0.05, 1.2), 24)
	var slide := create_tween()
	slide.tween_property(lid, ^"position:x", coffin.x + 0.75, 1.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	slide.tween_property(lid, ^"position", coffin + Vector3(1.55, 0.42, 0.0), 0.28).set_ease(Tween.EASE_IN)
	slide.parallel().tween_property(lid, ^"rotation:z", deg_to_rad(-52.0), 0.28)
	await slide.finished
	BarrowKit.sound(self, BarrowKit.SLAB, to_global(coffin), 2.0)
	BarrowKit.dust(self, to_global(coffin) + Vector3(1.5, 0.2, 0.0), Vector3(0.4, 0.1, 1.2), 26)


## Il morto si alza, scavalca il bordo e scende: solo adesso si può colpire.
func climb_out(who: Node3D, coffin: Vector3) -> void:
	who.visible = true
	who.global_position = to_global(coffin) + Vector3.DOWN * 1.3
	who.rotation.y = 0.0
	who.process_mode = Node.PROCESS_MODE_INHERIT
	who.set_physics_process(false)
	BarrowKit.sound(self, BarrowKit.KING_RISE, to_global(coffin) + Vector3.UP, 3.0)
	var rise := create_tween()
	rise.tween_property(who, ^"global_position:y", global_position.y + 0.3, 1.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	rise.tween_interval(0.5)
	rise.tween_property(who, ^"global_position", to_global(coffin + Vector3(0.0, 0.0, 2.2)), 0.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await rise.finished
	who.home = who.global_position
	who.set_physics_process(true)
	who.add_to_group(Targeting.GROUP)


## Una cosa sale dal pavimento: il baule di chi è caduto, la pietra del canto.
func _raise(node: Node3D, where: Vector3, turn: float) -> void:
	add_child(node)
	node.position = where + Vector3.DOWN * 1.8
	node.rotation_degrees.y = turn
	BarrowKit.dust(self, to_global(where) + Vector3.UP * 0.1, Vector3(0.6, 0.05, 0.5), 20)
	BarrowKit.sound(self, BarrowKit.SLIDE, to_global(where), -2.0, 0.92)
	create_tween().tween_property(node, ^"position:y", 0.0, 1.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _wait(seconds: float) -> Signal:
	return get_tree().create_timer(seconds, false).timeout


func _read(mirrored: bool) -> void:
	var rows := plan.split("\n", false)
	var origin := Vector2i.ZERO
	var read: Dictionary[Vector2i, String] = {}
	var width := 0
	for row in rows:
		width = maxi(width, row.length())
	for r in rows.size():
		var row := rows[r].rpad(width)
		if mirrored:
			row = row.reverse()
		for c in row.length():
			if row[c] == " ":
				continue
			read[Vector2i(c, r)] = row[c]
			if row[c] == "E":
				origin = Vector2i(c, r)
	for cell in read:
		cells[cell - origin] = read[cell]
	for cell in cells.keys():
		if not is_solid(cell):
			for x in [-1, 0, 1]:
				for y in [-1, 0, 1]:
					var near: Vector2i = cell + Vector2i(x, y)
					if not cells.has(near) and near != Vector2i(0, 1) and not (cells[cell] == "X" and near == cell + NORTH):
						cells[near] = "#"
	for cell in cells:
		var mark := cells[cell]
		if mark == "X":
			exit_cell = cell
		if not spots.has(mark):
			spots[mark] = []
		spots[mark].append(cell)


## Tetto nero sulla roccia piena: chiude i vuoti fra una stanza e l'altra. Verso la camera sta sotto il pavimento, o coprirebbe il
## bordo di roccia della stanza con un taglio dritto.
func _cap(cell: Vector2i) -> void:
	var c := at(cell)
	var open := func(x: int, z: int) -> bool: return cells.has(cell + Vector2i(x, z)) and not is_solid(cell + Vector2i(x, z))
	if open.call(0, -1) or open.call(0, -2) or (open.call(1, -1) and not open.call(1, 0)) or (open.call(-1, -1) and not open.call(-1, 0)) \
			or [EAST, WEST, SOUTH + EAST, SOUTH + WEST].any(func(way: Vector2i) -> bool: return cells.get(cell + way) == "X"):       # lì accanto comincia il bordo della stanza dopo
		c.y -= 2.9
	_black.set_normal(Vector3.UP)
	_black.set_color(Color(0, 0, 0, 1))
	var a := c + Vector3(-1, 2.55, -1)
	var b := c + Vector3(1, 2.55, -1)
	var d := c + Vector3(1, 2.55, 1)
	var e := c + Vector3(-1, 2.55, 1)
	for v: Vector3 in [a, b, d, a, d, e]:
		_black.add_vertex(v)


func _floor(cell: Vector2i) -> void:
	add_piece("floor_%d" % _rng.randi_range(0, 3), at(cell), 90.0 * _rng.randi_range(0, 3))


func _wall(cell: Vector2i, side: Vector2i) -> void:
	var where := at(cell) + Vector3(side.x, 0.0, side.y)
	if side == SOUTH:
		add_piece("ledge", where, 180.0)
		return
	var turn := 0.0 if side == NORTH else 90.0 if side == WEST else -90.0
	var mark := cells[cell + side]
	if (cells[cell] == "X" or cells[cell] in HIDDEN) and mark in "Nn":
		mark = "#"                     # la nicchia accanto all'uscita, o alla stanza nascosta, si apre solo sulla stanza
	match mark:
		"N", "n":
			add_piece("niche", where, turn)
		"S":
			add_piece("shelves", where, turn)
		"q":
			return
		_:
			add_piece("wall_%d" % _rng.randi_range(0, 2), where, turn)
	var out := Vector3(-side.x, 0.0, -side.y)
	match mark:
		"T":
			add_piece("torch_iron", where, turn, true)
			add_piece("torch_wood", where, turn)
			add_torch(where + out * 0.27 + Vector3.UP * 1.86, 1.9, Vector2(0.42, 0.72))
		"F":
			add_piece("frieze", where, turn)
			_carve(BarrowKit.BAND, Vector2(1.8, 0.45), where + out * 0.115 + Vector3.UP * 1.5, turn)
		"K":
			add_piece("slab", where, turn)
		"V":
			add_piece("dart_face", where, turn)
		"#":
			if _rng.randf() < 0.16:
				add_piece("roots_%d" % _rng.randi_range(0, 1), where, turn)


## Dove due lati si incontrano ad angolo la roccia riempie anche il quadrato fra le due cime (e fra i due bordi verso la camera).
func _corners(cell: Vector2i) -> void:
	var turns := {NORTH + WEST: 0.0, NORTH + EAST: -90.0, SOUTH + EAST: 180.0, SOUTH + WEST: 90.0}
	for way: Vector2i in turns:
		if [Vector2i(way.x, 0), Vector2i(0, way.y), way].all(func(side: Vector2i) -> bool: return cells.has(cell + side) and is_solid(cell + side) and cells[cell + side] != "q"):
			add_piece("wall_corner" if way.y < 0 else "rock_edge_corner", at(cell) + Vector3(way.x, 0.0, way.y), turns[way])


## Muro crepato fra la stanza e quella nascosta, che resta sotto un tetto nero finché non lo si sfonda.
func _hide(cell: Vector2i, side: Vector2i) -> void:
	secret = BarrowSecret.new()
	add_child(secret)
	secret.position = at(cell) + Vector3(side.x, 0.0, side.y)
	secret.rotation_degrees.y = 0.0 if side == NORTH else 90.0 if side == WEST else -90.0
	secret.found.connect(_reveal)
	var dark := SurfaceTool.new()
	dark.begin(Mesh.PRIMITIVE_TRIANGLES)
	dark.set_normal(Vector3.UP)
	dark.set_color(Color(0, 0, 0, 0.5))
	for hidden in cells:
		if not cells[hidden] in HIDDEN:
			continue
		var c := at(hidden)
		for v: Vector3 in [Vector3(-1, 3, -1.6), Vector3(1, 3, -1.6), Vector3(1, 3, 1.42), Vector3(-1, 3, -1.6), Vector3(1, 3, 1.42), Vector3(-1, 3, 1.42)]:
			dark.add_vertex(c + v)
		for way: Vector2i in [SOUTH, EAST, WEST]:       # e i fianchi, che da sud si vedrebbe dentro
			if cells.get(hidden + way, "") in HIDDEN:
				continue
			var out := Vector3(way.x, 0.0, way.y)
			var across := out.cross(Vector3.UP)
			var face := c + out * (0.7 if hidden + way == cell else 1.42 if way == SOUTH else 1.0)     # dietro il muro crepato, davanti al bordo basso
			var a := face - across
			var b := face + across
			for v: Vector3 in [a, b, b + Vector3.UP * 3, a, b + Vector3.UP * 3, a + Vector3.UP * 3, a, b + Vector3.UP * 3, b, a, a + Vector3.UP * 3, b + Vector3.UP * 3]:
				dark.add_vertex(v)
	_cover = MeshInstance3D.new()
	_cover.mesh = dark.commit()
	_cover.material_override = BarrowKit.STONE
	_cover.layers = 2
	_cover.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_cover)


## Il muro è caduto: via il tetto, il braciere prende.
func _reveal() -> void:
	_cover.free()
	for i in flames.size():
		if cells.get(Vector2i((torches[i] / CELL).round().x, (torches[i] / CELL).round().z)) == "b":
			await get_tree().create_timer(0.5, false).timeout
			light_flame(i, 2.4)


## Un fuoco spento prende: fiamma e luce salgono insieme.
func light_flame(i: int, power: float) -> void:
	BarrowKit.sound(self, BarrowKit.IGNITE, flames[i].global_position, -1.0, randf_range(0.9, 1.1))
	create_tween().tween_method(func(v: float) -> void:
			flames[i].set_instance_shader_parameter(&"intensity", v)
			powers[i] = v * power * night, 0.0, 1.0, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _carve(texture: Texture2D, size: Vector2, where: Vector3, turn: float) -> MeshInstance3D:
	var sign_mesh := BarrowKit.carving(texture, size)
	add_child(sign_mesh)
	sign_mesh.position = where
	sign_mesh.rotation_degrees.y = turn
	return sign_mesh


func _furnish(cell: Vector2i) -> void:
	var c := at(cell)
	match cells[cell]:
		"P":
			add_piece("pillar", c)
			_block(c, Vector3(0.95, 3.0, 0.95))
			_carve(BarrowKit.BAND, Vector2(0.62, 0.155), c + Vector3(0.0, 1.78, 0.37), 0.0)
		"p":
			add_piece("pillar_broken", c, 90.0 * _rng.randi_range(0, 3))
			_block(c, Vector3(0.95, 1.4, 0.95))
		"l":
			add_piece("pillar_low", c)
			_block(c, Vector3(0.95, 1.4, 0.95))
		"B":
			add_piece("brazier", c)
			add_piece("coals", c)
			_block(c, Vector3(0.7, 1.2, 0.7))
			add_torch(c + Vector3.UP * 0.86, 2.5, Vector2(0.8, 1.1))
		"D":
			add_piece("sarcophagus", c)
			add_piece("lid", c + Vector3(0.0, 0.85, 0.0), _rng.randf_range(-4.0, 4.0))
			_block(c, Vector3(1.4, 1.6, 2.6))
		"v":
			add_piece("vent", c)
		"b":
			add_piece("brazier", c)
			add_piece("coals", c)
			_block(c, Vector3(0.7, 1.2, 0.7))
			add_torch(c + Vector3.UP * 0.86, 0.0, Vector2(0.8, 1.1))
			flames[-1].set_instance_shader_parameter(&"intensity", 0.0)
		"o":
			add_piece("rubble", c + Vector3(_rng.randf_range(-0.3, 0.3), 0.0, _rng.randf_range(-0.3, 0.3)), _rng.randf_range(0.0, 360.0), false, 0.85)


## Ossa e corna lungo i muri, sepolte col re: basse, si attraversano; mai dove coprirebbero una trappola o una porta.
func _bones() -> void:
	var places: Array[Transform3D] = []
	for cell in cells:
		if cells[cell] != "." or _rng.randf() > 0.22 or places.size() == 3:
			continue
		var sides: Array[Vector2i] = [EAST, WEST, NORTH]
		if sides.any(func(side: Vector2i) -> bool: return cells.get(cell + side, "#") in KEEP_CLEAR) or cells.get(cell + SOUTH, "#") in KEEP_CLEAR:
			continue
		for side in sides:
			if is_solid(cell + side):
				var spot_on := at(cell) + Vector3(side.x, 0.0, side.y) * 0.3
				places.append(Transform3D(Basis(Vector3.UP, _rng.randf_range(0.0, TAU)) * _rng.randf_range(0.7, 0.9), spot_on))
				break
	if places.is_empty():
		return
	var heap := MultiMesh.new()
	heap.transform_format = MultiMesh.TRANSFORM_3D
	heap.mesh = BarrowKit.bones()
	heap.instance_count = places.size()
	for i in places.size():
		heap.set_instance_transform(i, places[i])
	var shown := MultiMeshInstance3D.new()
	shown.multimesh = heap
	shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shown)


## Scala d'ingresso: dal pianerottolo (2,4 m più in alto, con la luce di fuori) giù fino alla prima casella.
func _stairs() -> void:
	add_piece("stairs", Vector3(0.0, 0.0, 4.75))
	for side in [-1.0, 1.0]:
		for i in 3:
			for level in 2:
				add_piece("wall_%d" % _rng.randi_range(0, 2), Vector3(1.2 * side, 2.4 * level, 1.95 + 2.0 * i), -90.0 * side)
	add_piece("floor_0", Vector3(0.0, LANDING, 5.85), 0.0, false, 1.22)
	add_piece("floor_2", Vector3(0.0, LANDING, 8.25), 90.0, false, 1.22)
	add_daylight(Vector3(0.0, LANDING, 6.6))
	var ramp := CollisionShape3D.new()
	var slope := ConvexPolygonShape3D.new()
	slope.points = PackedVector3Array([Vector3(-1.4, 0, 0.9), Vector3(1.4, 0, 0.9), Vector3(-1.4, LANDING, 4.6), Vector3(1.4, LANDING, 4.6),
			Vector3(-1.4, LANDING, 8.0), Vector3(1.4, LANDING, 8.0), Vector3(-1.4, 0, 8.0), Vector3(1.4, 0, 8.0)])
	ramp.shape = slope
	body.add_child(ramp)
	_block(Vector3(-1.7, 0.0, 4.4), Vector3(1.0, 6.0, 7.2))
	_block(Vector3(1.7, 0.0, 4.4), Vector3(1.0, 6.0, 7.2))
	_block(Vector3(0.0, 0.0, 8.4), Vector3(4.0, 6.0, 1.0))


func _block(where: Vector3, size: Vector3) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = where + Vector3.UP * size.y * 0.5
	body.add_child(shape)


## I neri scritti a mano entrano nella mesh della stanza: `append_from` cuce solo quello che ha gli indici.
func _sew_black() -> void:
	_black.index()
	_tool.append_from(_black.commit(), 0, Transform3D())


func _finish(tool_used: SurfaceTool, material: Material, called: String) -> void:
	var mesh := tool_used.commit()
	if mesh == null or mesh.get_surface_count() == 0:
		return
	var node := MeshInstance3D.new()
	node.name = called
	node.mesh = mesh
	node.material_override = material
	node.layers = 2                        # la pietra ha le torce nello shader: le luci vere sono per chi ci cammina
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


## Roccia piena a file (una scatola per ogni tratto) e un pavimento solo.
func _collide() -> void:
	body.name = "Body"
	body.set_meta(&"surface", &"stone")
	add_child(body)
	var low := Vector2i(1000, 1000)
	var high := Vector2i(-1000, -1000)
	for cell in cells:
		low = low.min(cell)
		high = high.max(cell)
	for z in range(low.y, high.y + 1):
		var start := low.x
		while start <= high.x:
			if not (cells.has(Vector2i(start, z)) and is_solid(Vector2i(start, z))):
				start += 1
				continue
			var end := start
			while end < high.x and cells.has(Vector2i(end + 1, z)) and is_solid(Vector2i(end + 1, z)):
				end += 1
			_block((at(Vector2i(start, z)) + at(Vector2i(end, z))) * 0.5, Vector3((end - start + 1) * CELL, 3.0, CELL))
			start = end + 1
	var size := Vector2(high - low + Vector2i.ONE) * CELL
	var middle := (at(low) + at(high)) * 0.5
	_block(middle + Vector3.DOWN, Vector3(size.x, 1.0, size.y))


## Il pavimento in pianta, una striscia per ogni tratto di riga (minimappa; piano XZ del mondo, metri). La stanza nascosta c'è
## solo dopo aver sfondato il muro.
func floor_plan() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for cell in cells:
		if not _on_plan(cell) or _on_plan(cell + WEST):
			continue
		var end := cell
		while _on_plan(end + EAST):
			end += EAST
		var corner := to_global(at(cell)) - Vector3(CELL, 0.0, CELL) * 0.5
		out.append(Rect2(corner.x, corner.z, (end.x - cell.x + 1) * CELL, CELL))
	return out


func _on_plan(cell: Vector2i) -> bool:
	return not is_solid(cell) and not (is_instance_valid(_cover) and cells[cell] in HIDDEN)


func alive() -> int:
	var n := returning
	for enemy in enemies:
		if is_instance_valid(enemy) and Health.of(enemy).is_alive():
			n += 1
	return n
