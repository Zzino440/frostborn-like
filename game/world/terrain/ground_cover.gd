class_name GroundCover
extends Node3D
## Manto a terra (docs/world.md → «Manto a terra»): quello che cresce e sta sul suolo in volume, sopra le texture dipinte. Ciuffi
## d'erba dove è dipinta l'erba, erba secca ed erica dove il suolo è povero, fiori a colonie, sassolini su terra e ghiaia, rametti
## nel sottobosco. Quanto di ogni cosa lo dice la mappa (GameMap.lush, dry, heath, bloom). Lo mette GameMap quando gli oggetti sono
## al loro posto. Non tocca il gioco: niente collisioni né raccolta.
##
## - Ogni cosa nasce dal suolo che ha sotto: stessa texture (bordi mossi compresi), stesso colore, più fitta contro rocce e tronchi.
## - MultiMesh a riquadri di CHUNK m, tutto geometria senza ritagli alfa (ground_cover.gdshader): copre pixel di terreno, che costano
##   di più. I conti si fanno fuori dal thread principale, dal punto di arrivo in fuori.
## - Sotto i pezzi della base e attorno a quello che si raccoglie non cresce niente.

enum Kind { GRASS, TALL, HEATH, FLOWER, STONE, TWIG }

const CHUNK := 8.0
const SIDE := 20                       ## posti per lato di un riquadro (uno ogni 0,4 m, spostato a caso)
const STEP := CHUNK / SIDE
const CLEAR_CELL := 0.5                ## m per punto della mappa dei posti vietati
const CLEAR_SIDE := 192
const PICKUP_CLEAR := 0.45             ## m liberi attorno a un raccoglibile
const SHADER := preload("res://game/world/terrain/ground_cover.gdshader")
const DRIFT := preload("res://assets/environment/ground/snow/ground_drift_v01.png")
const DRIFT_PERIOD := 27.0             ## questi quattro come in terrain_light.gdshader
const EDGE_WOBBLE := 4.0
const GROUND_SAT := 0.7
const GROUND_MEAN: Array[Color] = [Color(0.077, 0.079, 0.033), Color(0.121, 0.085, 0.052), Color(0.056, 0.043, 0.033),
		Color(0.132, 0.127, 0.109), Color(0.161, 0.160, 0.143)]
## Cosa nasce su ogni texture (erba, terra, sottobosco, ghiaia, roccia): probabilità a posto, nell'ordine di Kind.
const ODDS := [
	[0.80, 0.07, 0.01, 0.05, 0.003, 0.004],
	[0.06, 0.04, 0.03, 0.01, 0.030, 0.012],
	[0.10, 0.03, 0.03, 0.01, 0.006, 0.060],
	[0.02, 0.05, 0.04, 0.00, 0.060, 0.004],
	[0.01, 0.04, 0.02, 0.00, 0.040, 0.000],
]
const PETALS: Array[Color] = [Color(0.32, 0.32, 0.28), Color(0.36, 0.27, 0.06), Color(0.22, 0.15, 0.31)]   ## bianco, giallo, viola

static var _meshes: Dictionary[Kind, Mesh] = {}
static var _drift: Image
static var _order: PackedInt32Array    ## i posti di un riquadro mescolati: a qualità Bassa se ne vedono i primi, sparsi ovunque

var _map: GameMap
var _data: Terrain3DData
var _colors: Array[Color] = []
var _chunks: Dictionary[Vector2i, Array] = {}     ## riquadro → un MultiMeshInstance3D per Kind (null = niente)
var _closed := PackedByteArray()
var _task := -1
var _stop := false


func _init(map: GameMap) -> void:
	name = "GroundCover"
	_map = map
	_data = map.terrain.data
	var tints := map.terrain.assets.get_texture_colors()
	for id in GROUND_MEAN.size():
		var c := GROUND_MEAN[id]
		var grey := c.r * 0.3 + c.g * 0.59 + c.b * 0.11
		var tint: Color = tints[id]
		_colors.append(Color(lerpf(grey, c.r, GROUND_SAT) * tint.r, lerpf(grey, c.g, GROUND_SAT) * tint.g, lerpf(grey, c.b, GROUND_SAT) * tint.b))


func _ready() -> void:
	if _meshes.is_empty():
		_drift = DRIFT.get_image()
		_make_meshes()
	Settings.changed.connect(_thin)
	var plot := _map.get_node_or_null(^"BasePlot") as BasePlot
	if plot:
		plot.changed.connect(_rebuilt.bind(plot))
	_closed = _close(plot)
	var chunks: Array[Vector2i] = []
	var half := ceili(float(_map.get_node(^"MapEdge").fog_full) / CHUNK)
	for z in range(-half, half):
		for x in range(-half, half):
			chunks.append(Vector2i(x, z))
	var from := Vector2(_map.spawn_point.position.x, _map.spawn_point.position.z) / CHUNK - Vector2.ONE * 0.5
	chunks.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return Vector2(a).distance_squared_to(from) < Vector2(b).distance_squared_to(from))
	_sow(chunks)


func _exit_tree() -> void:
	_stop = true
	_reap()


func _process(_delta: float) -> void:
	if WorkerThreadPool.is_group_task_completed(_task):
		_reap()


func _sow(chunks: Array[Vector2i]) -> void:
	_reap()
	_task = WorkerThreadPool.add_group_task(_fill.bind(chunks, _closed), chunks.size(), -1, false, "manto a terra")
	set_process(true)


func _reap() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_group_task_completion(_task)
		_task = -1
	set_process(false)


## Un pezzo della base costruito o tolto: si rifanno i riquadri dove è cambiato il vietato. Il resto rinasce uguale.
func _rebuilt(plot: BasePlot) -> void:
	var before := _closed
	_closed = _close(plot)
	var chunks: Array[Vector2i] = []
	for i in _closed.size():
		if _closed[i] != before[i]:
			var chunk := Vector2i((Vector2(i % CLEAR_SIDE - CLEAR_SIDE / 2, i / CLEAR_SIDE - CLEAR_SIDE / 2) * CLEAR_CELL / CHUNK).floor())
			if chunk not in chunks:
				chunks.append(chunk)
	if chunks:
		_sow(chunks)


## Dove non cresce niente.
func _close(plot: BasePlot) -> PackedByteArray:
	var closed := PackedByteArray()
	closed.resize(CLEAR_SIDE * CLEAR_SIDE)
	var areas: Array[Rect2] = []
	if plot:
		for spots: Array in [[plot.hearth_cell], plot.floors.keys(), plot.walls.keys(), plot.chests.keys(), plot.stations.keys(), plot.decor.keys()]:
			for spot in spots:
				areas.append(plot.footprint(spot).grow(0.1))
	for node: ResourceNode in _map.find_children("*", "ResourceNode", true, false):
		if node.tool == null and not node.is_queued_for_deletion():
			areas.append(Rect2(node.global_position.x, node.global_position.z, 0.0, 0.0).grow(PICKUP_CLEAR))
	for body: StaticBody3D in _map.find_children("*", "StaticBody3D", true, false):
		if body.has_meta(&"bare"):      # luoghi aperti in mezzo (lo scafo di una nave): niente erba dentro
			areas.append(Rect2(body.global_position.x, body.global_position.z, 0.0, 0.0).grow(body.get_meta(&"bare")))
		for area: Rect2 in body.get_meta(&"bare_areas", []):      # lo stesso, riquadro per riquadro (la scala di una cripta): sta dritto sugli assi
			areas.append(Rect2(area.position + Vector2(body.global_position.x, body.global_position.z), area.size))
	for area in areas:
		var from := Vector2i((area.position / CLEAR_CELL).floor()) + Vector2i.ONE * (CLEAR_SIDE / 2)
		var to := Vector2i((area.end / CLEAR_CELL).floor()) + Vector2i.ONE * (CLEAR_SIDE / 2)
		for z in range(maxi(from.y, 0), mini(to.y, CLEAR_SIDE - 1) + 1):
			for x in range(maxi(from.x, 0), mini(to.x, CLEAR_SIDE - 1) + 1):
				closed[z * CLEAR_SIDE + x] = 1
	return closed


## Un riquadro, in un altro thread: solo conti, i nodi li tocca _pour.
func _fill(i: int, chunks: Array[Vector2i], closed: PackedByteArray) -> void:
	if _stop:
		return
	var chunk := chunks[i]
	var dice := RandomNumberGenerator.new()
	dice.seed = hash(chunk) ^ hash(_map.map_id)
	var out: Array[PackedFloat32Array] = []
	out.resize(Kind.size())
	for spot in _order:
		var p := Vector3((chunk.x * SIDE + spot % SIDE + dice.randf()) * STEP, 0.0, (chunk.y * SIDE + spot / SIDE + dice.randf()) * STEP)
		_grow(p, dice.randf(), dice.randf(), dice.randf() * TAU, dice.randf(), closed, out)
	_pour.call_deferred(chunk, out)


## Prova a far nascere qualcosa in `p`.
func _grow(p: Vector3, roll: float, size: float, yaw: float, luck: float, closed: PackedByteArray, out: Array[PackedFloat32Array]) -> void:
	var cell := Vector2i(floori(p.x / CLEAR_CELL), floori(p.z / CLEAR_CELL)) + Vector2i.ONE * (CLEAR_SIDE / 2)
	if cell.x < 0 or cell.y < 0 or cell.x >= CLEAR_SIDE or cell.y >= CLEAR_SIDE or closed[cell.y * CLEAR_SIDE + cell.x]:
		return
	var around := _data.get_pixel(Terrain3DRegion.TYPE_COLOR, p)
	if not is_finite(around.r):
		return
	var drift := _drift.get_pixel(posmod(floori(p.x / DRIFT_PERIOD * _drift.get_width()), _drift.get_width()),
			posmod(floori(p.z / DRIFT_PERIOD * _drift.get_height()), _drift.get_height()))
	# la texture che si vede qui: lo shader sposta la lettura con le dune, e fra due texture ne vince una a caso secondo il peso
	var painted := _data.get_control(Vector3(roundf(p.x + (drift.g - 0.5) * EDGE_WOBBLE), 0.0, roundf(p.z + (drift.b - 0.5) * EDGE_WOBBLE)))
	var id := mini((painted >> 22 if luck < float(painted >> 14 & 0xFF) / 255.0 else painted >> 27) & 0x1F, ODDS.size() - 1)
	var shelter := (around.a - 0.5) * 2.0      # >0 a ridosso di qualcosa, <0 sotto una chioma (SnowLay)
	# l'erba sta a macchie, più fitta a ridosso delle cose (dove non si passa) e rada sotto le chiome
	var patch := smoothstep(0.35, 0.65, drift.r)
	var near := 1.0 + maxf(shelter, 0.0) + minf(shelter, 0.0) * 0.7
	var clump := (0.35 + 0.75 * patch) * near
	var tufts := (0.15 + 1.6 * patch * patch) * near      # l'erba alta e l'erica stanno più raccolte
	var share: Array[float] = [_map.lush * clump, _map.lush * tufts * (0.6 + 2.0 * _map.dry), _map.heath * tufts,
			_map.bloom * smoothstep(0.55, 0.68, drift.b) * 3.0, 1.0, 1.0 - minf(shelter, 0.0)]
	var odds: Array = ODDS[id]
	var kind := -1
	for k in Kind.size():
		var chance: float = odds[k] * share[k]
		if roll < chance:
			kind = k
			break
		roll -= chance
	if kind < 0:
		return
	# posata sul triangolo di terreno che ha sotto
	var x0 := floorf(p.x)
	var z0 := floorf(p.z)
	var a := _data.get_height(Vector3(x0, 0.0, z0))
	var d := _data.get_height(Vector3(x0 + 1.0, 0.0, z0 + 1.0))
	var fx := p.x - x0
	var fz := p.z - z0
	var dx: float
	var dz: float
	if fx >= fz:
		var b := _data.get_height(Vector3(x0 + 1.0, 0.0, z0))
		dx = b - a
		dz = d - b
	else:
		var c := _data.get_height(Vector3(x0, 0.0, z0 + 1.0))
		dx = d - c
		dz = c - a
	p.y = a + dx * fx + dz * fz
	var up := Vector3(-dx, 1.0, -dz).normalized()
	if not is_finite(p.y) or up.y < 0.75:
		return
	var basis := Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, yaw)
	basis = basis.scaled_local(Vector3.ONE * lerpf(0.75, 1.25, size) * (1.0 + 0.3 * clampf(shelter, 0.0, 1.0)))
	var ground := _colors[id] * around
	var shade := (0.85 + 0.35 * drift.r) * lerpf(0.88, 1.12, luck)
	var tint: Color
	match kind:
		Kind.GRASS:
			tint = (ground * 1.7).lerp(Color(0.15, 0.115, 0.05) * around, clampf(_map.dry * 0.8 + (size - 0.6) * 0.5, 0.0, 0.9))
		Kind.TALL:
			tint = Color(0.17, 0.14, 0.07) * around
		Kind.HEATH:
			tint = Color(0.13, 0.075, 0.08) * around
		Kind.FLOWER:
			tint = PETALS[floori(drift.g * 7.0) % PETALS.size()]
		Kind.STONE:
			tint = ground.lerp(Color(0.12, 0.122, 0.115) * around, 0.6)
		Kind.TWIG:
			tint = Color(0.095, 0.068, 0.048) * around
	tint *= shade
	var bias := drift.r * 0.8 - (1.0 - up.y) * 1.6 + shelter
	# dalla neve alta spunta quello che sta a ridosso delle cose e qualche macchia in mezzo, non un ciuffo ogni tanto dappertutto
	var pokes := 1.0 if (kind == Kind.TALL and patch * smoothstep(0.45, 0.6, drift.g) > 0.7) or luck < maxf(shelter, 0.0) + 0.75 * smoothstep(0.6, 0.72, drift.g) else 0.0
	out[kind].append_array(PackedFloat32Array([basis.x.x, basis.y.x, basis.z.x, p.x, basis.x.y, basis.y.y, basis.z.y, p.y,
			basis.x.z, basis.y.z, basis.z.z, p.z, tint.r, tint.g, tint.b, 1.0, bias, luck, pokes, 0.0]))


func _pour(chunk: Vector2i, out: Array[PackedFloat32Array]) -> void:
	var nodes: Array = _chunks.get_or_add(chunk, [null, null, null, null, null, null])
	for kind: Kind in Kind.values():
		var node := nodes[kind] as MultiMeshInstance3D
		if node == null:
			if out[kind].is_empty():
				continue
			node = MultiMeshInstance3D.new()
			node.multimesh = MultiMesh.new()
			node.multimesh.transform_format = MultiMesh.TRANSFORM_3D
			node.multimesh.use_colors = true
			node.multimesh.use_custom_data = true
			node.multimesh.mesh = _meshes[kind]
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			nodes[kind] = node
			add_child(node)
		node.multimesh.instance_count = out[kind].size() / 20
		if not out[kind].is_empty():
			node.multimesh.buffer = out[kind]
	_thin_chunk(nodes)


## Qualità Bassa: metà di quello che cresce.
func _thin() -> void:
	for nodes in _chunks.values():
		_thin_chunk(nodes)


func _thin_chunk(nodes: Array) -> void:
	for kind in Kind.STONE:
		if nodes[kind]:
			nodes[kind].multimesh.visible_instance_count = nodes[kind].multimesh.instance_count / 2 if Settings.get_quality() == 0 else -1


static func _make_meshes() -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 7
	_order.resize(SIDE * SIDE)
	for i in _order.size():
		var j := dice.randi() % (i + 1)
		_order[i] = _order[j]
		_order[j] = i
	var green := ShaderMaterial.new()
	green.shader = SHADER
	var still := green.duplicate() as ShaderMaterial
	still.set_shader_parameter(&"grows", 0.0)
	_meshes[Kind.GRASS] = _tuft(dice, 6, Vector2(0.17, 0.3), 0.15, 0.4, 0.45, 0.075, green)
	_meshes[Kind.TALL] = _tuft(dice, 8, Vector2(0.34, 0.6), 0.09, 0.32, 0.35, 0.038, green)
	_meshes[Kind.HEATH] = _tuft(dice, 12, Vector2(0.1, 0.2), 0.2, 0.35, 0.1, 0.062, green)
	_meshes[Kind.FLOWER] = _flowers(dice, 7, green)
	_meshes[Kind.STONE] = _stones(dice, still)
	_meshes[Kind.TWIG] = _twig(dice, still)


## Un ciuffo: fili di tre triangoli che escono dal piede e ricadono in fuori (`lean`) e tutti un po' dalla stessa parte (`sweep`).
## Colore: dal piede scuro alla punta calda, nell'alfa l'altezza lungo il filo. Da lontano (LOD) restano un filo su due, poi su quattro.
static func _tuft(dice: RandomNumberGenerator, blades: int, tall: Vector2, spread: float, lean: float, sweep: float, width: float,
		material: Material) -> ArrayMesh:
	var points := PackedVector3Array()
	var colors := PackedColorArray()
	var full := PackedInt32Array()
	var half := PackedInt32Array()
	var few := PackedInt32Array()
	for i in blades:
		var turn := TAU * (i * 0.382 + dice.randf() * 0.1)          # angolo aureo: ogni metà dei fili resta sparsa attorno
		var out := Vector3(cos(turn), 0.0, sin(turn))
		var foot := out * spread * sqrt(dice.randf())
		var h := dice.randf_range(tall.x, tall.y)
		var fall := (out * lean * dice.randf_range(0.5, 1.4) + Vector3(sweep, 0.0, 0.0)) * h
		var w := fall.cross(Vector3.UP).normalized().rotated(Vector3.UP, dice.randf_range(-0.7, 0.7)) * width * dice.randf_range(0.8, 1.2) * 0.5
		var mid := foot + fall * 0.42 + Vector3.UP * h * 0.64
		var at := points.size()
		points.append_array([foot - w * 0.8, foot + w * 0.8, mid + w, mid - w, foot + fall + Vector3.UP * h])
		var glow := dice.randf_range(0.8, 1.0)
		colors.append_array([_blade(0.0, glow), _blade(0.0, glow), _blade(0.6, glow), _blade(0.6, glow), _blade(1.0, glow)])
		var tris := PackedInt32Array([at, at + 1, at + 2, at, at + 2, at + 3, at + 3, at + 2, at + 4])
		full.append_array(tris)
		if i % 2 == 0:
			half.append_array(tris)
		if i % 4 == 0:
			few.append_array(tris)
	return _commit(points, colors, full, {0.027: half, 0.04: few}, material)


static func _blade(high: float, glow: float) -> Color:
	var c := Color(0.32, 0.36, 0.36).lerp(Color(1.0, 1.0, 0.86), high) * glow
	return Color(c.r, c.g, c.b, high)


## Fiorellini: steli sottili con in cima una testa piccola. I colori dei vertici valgono per la testa; gli steli sono quasi neri.
static func _flowers(dice: RandomNumberGenerator, heads: int, material: Material) -> ArrayMesh:
	var points := PackedVector3Array()
	var colors := PackedColorArray()
	var full := PackedInt32Array()
	for i in heads:
		var turn := TAU * (i * 0.382 + dice.randf() * 0.1)
		var foot := Vector3(cos(turn), 0.0, sin(turn)) * 0.2 * sqrt(dice.randf())
		var top := foot * 1.25 + Vector3.UP * dice.randf_range(0.12, 0.24)
		var w := Vector3(0.007, 0.0, 0.0)
		var r := dice.randf_range(0.013, 0.023)
		var at := points.size()
		points.append_array([foot - w, foot + w, top])
		colors.append_array([Color(0.1, 0.12, 0.08, 0.0), Color(0.1, 0.12, 0.08, 0.0), Color(0.15, 0.2, 0.12, 1.0)])
		full.append_array([at, at + 1, at + 2])
		# la testa: una piramide bassa a quattro facce, più scura sotto
		points.append_array([top + Vector3(0, r * 0.9, 0), top + Vector3(r, 0, 0), top + Vector3(0, 0, r), top - Vector3(r, 0, 0), top - Vector3(0, 0, r)])
		colors.append_array([Color(1, 1, 1, 1), Color(0.75, 0.75, 0.75, 1), Color(0.65, 0.65, 0.65, 1), Color(0.75, 0.75, 0.75, 1), Color(0.65, 0.65, 0.65, 1)])
		for k in 4:
			full.append_array([at + 3, at + 4 + k, at + 4 + (k + 1) % 4])
	return _commit(points, colors, full, {}, material)


static func _commit(points: PackedVector3Array, colors: PackedColorArray, full: PackedInt32Array, lods: Dictionary, material: Material) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = full
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], lods)
	mesh.surface_set_material(0, material)
	return mesh


## Tre sassolini schiacciati, a facce piane, col piede scuro.
static func _stones(dice: RandomNumberGenerator, material: Material) -> ArrayMesh:
	var ball := SphereMesh.new()
	ball.radial_segments = 6
	ball.rings = 2
	ball.radius = 1.0
	ball.height = 2.0
	var faces := ball.get_faces()
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	for stone: Array in [[Vector3.ZERO, 0.075], [Vector3(0.13, 0.0, 0.05), 0.04], [Vector3(-0.06, 0.0, 0.14), 0.03]]:
		var r: float = stone[1]
		var moved := {}
		for v in faces:
			var key := v.snappedf(0.01)
			if not moved.has(key):
				moved[key] = Vector3(v.x * dice.randf_range(0.8, 1.35), v.y * dice.randf_range(0.45, 0.7) + 0.2, v.z * dice.randf_range(0.65, 1.1))
			var at: Vector3 = moved[key]
			var shade := lerpf(0.35, 1.0, clampf(at.y * 1.3 + 0.2, 0.0, 1.0))
			tool.set_color(Color(shade, shade, shade))
			tool.add_vertex(stone[0] + at * r)
	tool.generate_normals()
	tool.set_material(material)
	return tool.commit()


## Un rametto secco posato, con due biforcazioni.
static func _twig(dice: RandomNumberGenerator, material: Material) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	var a := Vector3(-0.28, 0.02, 0.0)
	var b := Vector3(0.02, 0.045, 0.05)
	var c := Vector3(0.3, 0.025, -0.02)
	for stick: Array in [[a, b, 0.018, 0.015], [b, c, 0.015, 0.005], [b, Vector3(0.17, 0.05, 0.2), 0.011, 0.004],
			[a.lerp(b, 0.5), Vector3(-0.02, 0.05, -0.15), 0.011, 0.004]]:
		var from: Vector3 = stick[0]
		var to: Vector3 = stick[1]
		var side := (to - from).cross(Vector3.UP).normalized()
		var up := side.cross(to - from).normalized()
		for i in 3:
			var d0 := side * cos(TAU * i / 3.0 + 0.5) + up * sin(TAU * i / 3.0 + 0.5)
			var d1 := side * cos(TAU * (i + 1) / 3.0 + 0.5) + up * sin(TAU * (i + 1) / 3.0 + 0.5)
			var shade := dice.randf_range(0.7, 1.0)
			for v: Vector3 in [from + d0 * stick[2], to + d1 * stick[3], from + d1 * stick[2], from + d0 * stick[2], to + d0 * stick[3], to + d1 * stick[3]]:
				tool.set_color(Color(shade, shade, shade))
				tool.add_vertex(v)
	tool.generate_normals()
	tool.set_material(material)
	return tool.commit()
