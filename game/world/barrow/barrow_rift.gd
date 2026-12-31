class_name BarrowRift
extends Node3D
## Quello che c'è oltre i muri (docs/dungeon.md → «Oltre i muri»): sotto le stanze la collina è vuota, e i pavimenti stanno in piedi
## sull'orlo di una spaccatura. Un gradino di roccia attorno a ogni stanza, la parete che scende, sagome enormi con la testa fuori dalla
## nebbia e in fondo quello che fa luce in questo tumulo (BarrowData → «Oltre i muri»). Una mesh per stanza (a riquadri attorno alla sala di
## mezzo), opaca e senza luci: non sta mai più su del pavimento, quindi non copre niente. Di là da una porta ancora chiusa si vede solo
## nebbia (`shut`).

const SHADER := preload("res://game/world/barrow/barrow_rift.gdshader")
const STONE_TEX := preload("res://assets/environment/barrow/barrow_stone_base_albedo_height_v02.png")
const WIDE := 18                       ## metri di roccia a est e a ovest della stanza più larga: un punto ogni metro
const NORTH := 26                      ## oltre l'ultima stanza
const SOUTH := 12                      ## prima della prima
const LEDGE := 1.5                     ## il gradino attorno ai pavimenti: fin dove arriva la terra dei bordi bassi
const DEEP := -9.0
const UNDER := -1.6                    ## sotto i pavimenti: più giù del canale del Fabbro
const FAR := 1000.0
const TILE := 32                       ## lato dei riquadri attorno alla sala di mezzo: da nessun punto si vedono tutti
const UNSEEN := 20.0                   ## metri dai pavimenti oltre cui la roccia è comunque nera
const DARK := 4                        ## riquadri che gli shader sanno coprire di nebbia
const APART := 5.0                     ## metri fra una sagoma e l'altra

static var material: ShaderMaterial
static var _shapes: Dictionary[StringName, Mesh] = {}      ## pezzi del kit senza le UV dell'atlante: qui la trama la proietta lo shader

var _from := Vector2i.ZERO             # angolo della griglia (mondo XZ)
var _w := 0
var _h := 0
var _away := PackedFloat32Array()      # metri dal pavimento più vicino
var _near := PackedInt32Array()        # e il suo punto della griglia
var _light := PackedFloat32Array()     # la luce dei fuochi su quel pavimento
var _tall := PackedFloat32Array()
var _waves := FastNoiseLite.new()
var _rng := RandomNumberGenerator.new()


static func dress() -> ShaderMaterial:
	if material == null:
		material = ShaderMaterial.new()
		material.shader = SHADER
		material.set_shader_parameter(&"stone_tex", STONE_TEX)
		material.render_priority = 1       # dopo la pietra: sotto i pavimenti non si dipinge
	return material


## Quello che non si è ancora visto (mondo XZ, al più quattro riquadri): lì c'è solo nebbia.
static func shut(unseen: Array[Rect2]) -> void:
	var x := Vector4.ZERO
	var z := Vector4.ZERO
	var wide := Vector4.ONE * -100000.0
	var long := wide
	for i in mini(unseen.size(), DARK):
		var middle := unseen[i].get_center()
		x[i] = middle.x
		z[i] = middle.y
		wide[i] = unseen[i].size.x * 0.5
		long[i] = unseen[i].size.y * 0.5
	for one in BarrowKit.lit():
		one.set_shader_parameter(&"unseen_x", x)
		one.set_shader_parameter(&"unseen_z", z)
		one.set_shader_parameter(&"unseen_wide", wide)
		one.set_shader_parameter(&"unseen_long", long)


## Quanto si vede della roccia attorno alla sala del re (1 = come altrove): finché lui dorme, poco.
static func dim(amount: float) -> void:
	for one in BarrowKit.lit():
		one.set_shader_parameter(&"king_dark", amount)


## Scava attorno a queste stanze, dalle distanze dai muri trovate cuocendo la luce (`BarrowLight.Bake`).
func dig(rooms: Array[BarrowRoom], bakes: Dictionary[BarrowRoom, BarrowLight.Bake], seed_value: int) -> void:
	for old in get_children():
		old.queue_free()
	_rng.seed = hash([seed_value, "spaccatura"])
	_waves.seed = _rng.randi() & 0xffff
	_waves.frequency = 0.11
	_waves.fractal_octaves = 2
	var box: Rect2 = bakes[rooms[0]].area
	for room in rooms:
		box = box.merge(bakes[room].area)
	_from = Vector2i(floori(box.position.x) - WIDE, floori(box.position.y) - NORTH)
	_w = ceili(box.end.x) + WIDE - _from.x + 1
	_h = ceili(box.end.y) + SOUTH - _from.y + 1
	_measure(rooms, bakes)
	_spread()
	_carve()
	if rooms[0].is_hub():
		var stood: Array[Vector2] = []
		for y in range(0, _h - 1, TILE):
			for x in range(0, _w - 1, TILE):
				_lay(Rect2i(x, y, mini(TILE, _w - 1 - x), mini(TILE, _h - 1 - y)), stood)
		return
	var top := 0
	for i in range(rooms.size() - 1, -1, -1):                # da nord a sud, ognuna fino alla sua porta d'ingresso
		var end := _h - 1 if i == 0 else roundi(bakes[rooms[i]].area.end.y) - _from.y
		_lay(Rect2i(0, top, _w - 1, end - top), [])
		top = end


## Quanto è lontano ogni punto dal pavimento, dove la luce lo sa già: dentro e a due passi dai muri.
func _measure(rooms: Array[BarrowRoom], bakes: Dictionary[BarrowRoom, BarrowLight.Bake]) -> void:
	var n := _w * _h
	_away.resize(n)
	_away.fill(FAR)
	_near = PackedInt32Array(range(n))
	_light.resize(n)
	_light.fill(0.0)
	for room in rooms:
		var job := bakes[room]
		var corner := Vector2(_from) - job.area.position
		for z in range(ceili(-corner.y), floori(job.area.size.y - corner.y) + 1):
			for x in range(ceili(-corner.x), floori(job.area.size.x - corner.x) + 1):
				var edge := job.edge_at(x + corner.x, z + corner.y)
				if edge > -1.9:
					var k := z * _w + x
					_away[k] = minf(_away[k], maxf(-edge, 0.0))
					_light[k] = maxf(_light[k], job.floor_light(x + corner.x, z + corner.y))
		for cell in room.cells:                # le stanze nascoste per la luce sono roccia: qui sono già pavimento
			if room.is_solid(cell) or not room.covers(room.at(cell)):
				continue
			var at := room.to_global(room.at(cell))
			for z in range(-1, 2):
				for x in range(-1, 2):
					_away[(roundi(at.z) - _from.y + z) * _w + roundi(at.x) - _from.x + x] = 0.0


## Il resto a passi, da un punto al vicino: prima verso sud-est, poi tornando.
func _spread() -> void:
	for y in range(1, _h - 1):
		for x in range(1, _w - 1):
			var k := y * _w + x
			_step(k, k - 1, 1.0)
			_step(k, k - _w, 1.0)
			_step(k, k - _w - 1, 1.4142)
			_step(k, k - _w + 1, 1.4142)
	for y in range(_h - 2, 0, -1):
		for x in range(_w - 2, 0, -1):
			var k := y * _w + x
			_step(k, k + 1, 1.0)
			_step(k, k + _w, 1.0)
			_step(k, k + _w + 1, 1.4142)
			_step(k, k + _w - 1, 1.4142)


func _step(k: int, other: int, far: float) -> void:
	if _away[other] + far < _away[k]:
		_away[k] = _away[other] + far
		_near[k] = _near[other]


func _carve() -> void:
	_tall.resize(_w * _h)
	for y in _h:
		for x in _w:
			var k := y * _w + x
			var d := _away[k]
			if d < 0.35:
				_tall[k] = UNDER
				continue
			if d > 40.0:                           # l'orlo della griglia
				_tall[k] = DEEP
				continue
			var big := _waves.get_noise_2d(_from.x + x, _from.y + y)                       # dove la roccia sporge e dove si apre
			var rough := _waves.get_noise_2d((_from.x + x) * 3.3 + 200.0, (_from.y + y) * 3.3)
			var rim := LEDGE + 0.7 * maxf(big, -0.2) + 0.4 * rough
			var ledge := 0.05 - 0.2 * maxf(d - 0.8, 0.0) + 0.08 * rough
			var bottom := DEEP + 2.2 * big + 1.1 * rough + (4.8 + 2.5 * big) * smoothstep(8.0, 16.0, d)      # più in là la parete di fronte risale
			var tall := lerpf(ledge, bottom, smoothstep(rim, rim + 2.6 + big, d))
			if d > rim:                            # a gradoni, come si spacca la roccia
				var bank := tall / 1.7
				tall = lerpf(tall, (floorf(bank) + smoothstep(0.3, 0.8, bank - floorf(bank))) * 1.7, 0.7)
			_tall[k] = tall


## Un pezzo della griglia in una mesh sola, con le sagome che ci stanno in piedi (`stood` = quelle già messe). Colori come i pezzi del kit
## (R luce nelle fessure, G quale trama), UV: x luce che trabocca dalla stanza, y metri dal pavimento (/ 20).
func _lay(part: Rect2i, stood: Array[Vector2]) -> void:
	var closest := FAR
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var index := PackedInt32Array()
	for y in range(part.position.y, part.end.y + 1):
		for x in range(part.position.x, part.end.x + 1):
			var k := y * _w + x
			var d := _away[k]
			closest = minf(closest, d)
			var wx := float(_from.x + x)
			var wz := float(_from.y + y)
			var loose := clampf(d - 1.0, 0.0, 1.0) * 0.55                      # lontano dai pavimenti nessuna riga resta dritta
			points.append(Vector3(wx + loose * _waves.get_noise_2d(wx * 5.0, wz * 5.0 + 50.0), _tall[k], wz + loose * _waves.get_noise_2d(wx * 5.0 + 70.0, wz * 5.0)))
			var west := _tall[k - 1] if x > 0 else _tall[k]
			var east := _tall[k + 1] if x < _w - 1 else _tall[k]
			var north := _tall[k - _w] if y > 0 else _tall[k]
			var south := _tall[k + _w] if y < _h - 1 else _tall[k]
			normals.append(Vector3(west - east, 2.0, north - south).normalized())
			colors.append(Color(clampf(1.0 - 0.09 * maxf(west + east + north + south - 4.0 * _tall[k], 0.0), 0.45, 1.0), 0.5, 0.0, 0.5))
			var from := _near[k]
			var lit := 0.0
			if from != k and d < 9.0:              # la luce esce solo dal lato basso, verso la camera
				lit = _light[from] * exp(-d * 0.42) * smoothstep(0.1, 0.9, -Vector2(from % _w - x, floori(float(from) / _w) - y).normalized().y)
			uvs.append(Vector2(lit, clampf(d / 20.0, 0.0, 1.0)))
	if closest > UNSEEN:
		return
	var wide := part.size.x + 1
	for y in part.size.y:
		for x in part.size.x:
			var a := y * wide + x
			var b := a + 1
			var c := a + wide
			var e := c + 1
			if absf(points[a].y - points[e].y) < absf(points[b].y - points[c].y):
				index.append_array([a, b, e, a, e, c])
			else:
				index.append_array([a, b, c, b, e, c])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = index
	var rock := ArrayMesh.new()
	rock.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.append_from(rock, 0, Transform3D())
	_giants(tool, part, stood)
	var node := MeshInstance3D.new()
	node.mesh = tool.commit()
	node.material_override = dress()
	node.layers = 2
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


## Pezzi del kit grandi quattro volte, in piedi sul fondo: la testa esce dalla nebbia ma resta sotto il pavimento, e guarda chi cammina.
func _giants(tool: SurfaceTool, part: Rect2i, stood: Array[Vector2]) -> void:
	var look := BarrowKit.look
	if look.giants.is_empty():
		return
	var top := part.position.y
	var end := part.end.y
	for n in 60 if part.size.x == _w - 1 else part.get_area() / 22:
		var x := _rng.randi_range(maxi(part.position.x, 1), mini(part.end.x, _w - 2))
		var y := _rng.randi_range(top + 1, end - 1) if end > top + 2 else top
		var k := y * _w + x
		var where := Vector2(x, y)
		if _away[k] < 4.4 or _away[k] > 8.5 or stood.any(func(other: Vector2) -> bool: return other.distance_to(where) < APART):
			continue
		stood.append(where)
		var shape := _shape(look.giants[_rng.randi_range(0, look.giants.size() - 1)])
		var box := shape.get_aabb()
		var foot := _tall[k] - 0.6
		var size := (_rng.randf_range(-1.9, -0.6) - foot) / box.end.y
		var toward := Vector2(_near[k] % _w - x, floori(float(_near[k]) / _w) - y)
		tool.append_from(shape, 0, Transform3D(Basis(Vector3.UP, atan2(toward.x, toward.y) + _rng.randf_range(-0.3, 0.3)).scaled(Vector3.ONE * size),
				Vector3(_from.x + x, foot, _from.y + y)))


static func _shape(piece: StringName) -> Mesh:
	if not _shapes.has(piece):
		var arrays := BarrowKit.mesh(piece).surface_get_arrays(0)
		arrays[Mesh.ARRAY_TEX_UV] = null
		arrays[Mesh.ARRAY_TANGENT] = null
		var bare := ArrayMesh.new()
		bare.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		_shapes[piece] = bare
	return _shapes[piece]
