class_name BarrowBake
extends Node
## La luce dei fuochi di un tumulo disegnata dalla scheda grafica in una mappa vista dall'alto, otto punti al metro, con le ombre vere
## di pilastri, arche e massi (docs/dungeon.md → «Come è fatta la luce»). Tre passi, uno dentro l'altro così il motore li fa in fila nello
## stesso fotogramma: le altezze di quello che ferma la luce (`_tall`), quello che non cambia mai (`_still`: luce fredda e contatto), i fuochi
## (`_fire`). I primi due si fanno montando il tumulo; il terzo ridisegna una stanza solo mentre un suo fuoco cambia. Ferma, non costa niente:
## la pietra legge una texture sola (`map`), quante che siano le torce. Le distanze e la luce che servono al gioco le tiene BarrowLight.

const PX := 8.0                        ## punti al metro
const MOST := 1024.0                   ## lato più lungo della mappa
const FIRES := 24                      ## fuochi che arrivano in una stanza (uguale in barrow_bake_fire.gdshader)
const ROCK := 2.8                      ## quanto è alta la roccia piena (m)
const HANGS := 0.35                    ## quello che comincia più in alto di così è appeso: la luce ci passa sotto
const FLAT := 0.13                     ## e quello più basso di così non fa ombra
const TALL := preload("res://game/world/barrow/barrow_bake_tall.gdshader")
const STILL := preload("res://game/world/barrow/barrow_bake_still.gdshader")
const FIRE := preload("res://game/world/barrow/barrow_bake_fire.gdshader")

var map: Texture2D                     ## R luce a terra, G sui muri, B luce fredda, A contatto

var _fire := SubViewport.new()
var _still := SubViewport.new()
var _tall := SubViewport.new()
var _camera := Camera3D.new()
var _solid := Node3D.new()             ## quello che ferma la luce
var _paint := ShaderMaterial.new()
var _from := Vector2.ZERO              ## angolo della mappa (mondo XZ)
var _px := PX
var _panes: Dictionary[BarrowRoom, MeshInstance2D] = {}        ## il posto di ogni stanza nella mappa, coi suoi fuochi
var _stills: Dictionary[BarrowRoom, MeshInstance2D] = {}
var _rocks: Dictionary[BarrowRoom, MeshInstance3D] = {}


func _init() -> void:
	name = "Bake"
	_paint.shader = TALL
	for port: SubViewport in [_fire, _still, _tall]:
		port.render_target_update_mode = SubViewport.UPDATE_DISABLED
		port.transparent_bg = port != _tall
		port.positional_shadow_atlas_size = 0
		port.gui_disable_input = true
	_fire.render_target_clear_mode = SubViewport.CLEAR_MODE_NEVER          # una stanza alla volta: le altre restano disegnate
	_fire.disable_3d = true
	_still.disable_3d = true
	add_child(_fire)
	_fire.add_child(_still)
	_still.add_child(_tall)
	_tall.own_world_3d = true
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.rotation.x = -PI * 0.5         # guarda giù: in alto nella mappa c'è il nord, a destra l'est
	_camera.near = 0.5
	_camera.far = 100.0
	_camera.environment = Environment.new()
	_camera.environment.background_mode = Environment.BG_COLOR
	_camera.environment.background_color = Color.BLACK
	_camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	_tall.add_child(_camera)
	_tall.add_child(_solid)
	map = _fire.get_texture()


## Prepara la mappa di queste stanze dentro `box` (mondo XZ). Ancora senza fuochi (`light`).
func build(rooms: Array[BarrowRoom], box: Rect2) -> void:
	for pane: MeshInstance2D in _panes.values() + _stills.values():
		pane.free()
	_panes.clear()
	_stills.clear()
	_rocks.clear()
	for old in _solid.get_children():
		old.free()
	_from = box.position
	_px = minf(PX, MOST / maxf(box.size.x, box.size.y))
	var size := Vector2i((box.size * _px).ceil())
	for port: SubViewport in [_fire, _still, _tall]:
		port.size = size
	_camera.size = size.y / _px
	_camera.position = Vector3(_from.x + size.x / _px * 0.5, 60.0, _from.y + size.y / _px * 0.5)
	for room in rooms:
		_stills[room] = _pane(STILL, room)
		_still.add_child(_stills[room])
		_panes[room] = _pane(FIRE, room)
		(_panes[room].material as ShaderMaterial).set_shader_parameter(&"still_map", _still.get_texture())
		_panes[room].visible = false
		_fire.add_child(_panes[room])
	_stand(rooms)
	for room in rooms:
		_rocks[room] = MeshInstance3D.new()
		_rocks[room].material_override = _paint
		_solid.add_child(_rocks[room])
		_rocks[room].global_position = room.global_position
		_rocks[room].mesh = _rock_of(room)
	_still.render_target_update_mode = SubViewport.UPDATE_ONCE
	_tall.render_target_update_mode = SubViewport.UPDATE_ONCE


## Angolo e 1/misura della mappa (mondo XZ), per chi la legge.
func rect() -> Vector4:
	return Vector4(_from.x, _from.y, _px / _fire.size.x, _px / _fire.size.y)


## Il posto di una stanza nella mappa: solo dove c'è lei, che i rettangoli delle ali e della sala di mezzo si accavallano.
func _pane(shader: Shader, room: BarrowRoom) -> MeshInstance2D:
	var points := PackedVector2Array()
	var base := Vector2(room.global_position.x, room.global_position.z) - _from
	for strip in room.lit_plan():
		var a := ((strip.position + base) * _px).round()
		var b := ((strip.end + base) * _px).round()
		points.append_array([a, Vector2(b.x, a.y), b, a, b, Vector2(a.x, b.y)])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	var pane := MeshInstance2D.new()
	pane.mesh = ArrayMesh.new()
	(pane.mesh as ArrayMesh).add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter(&"tall_map", _tall.get_texture())
	material.set_shader_parameter(&"map_rect", rect())
	material.set_shader_parameter(&"metre", 1.0 / _px)
	pane.material = material
	return pane


## Le stanze da ridisegnare, ognuna coi fuochi che ci arrivano (mondo, w la forza).
func light(changed: Dictionary[BarrowRoom, PackedVector4Array]) -> void:
	for room in _panes:
		_panes[room].visible = changed.has(room)
		if changed.has(room):
			var fires := changed[room]
			var many := mini(fires.size(), FIRES)
			fires.resize(FIRES)
			var material: ShaderMaterial = _panes[room].material
			material.set_shader_parameter(&"many", many)
			material.set_shader_parameter(&"fires", fires)
	if not changed.is_empty():
		_fire.render_target_update_mode = SubViewport.UPDATE_ONCE


## Un muro è caduto, o una cameretta si è aperta: altezze e ombre si rifanno.
func dig(room: BarrowRoom) -> void:
	_rocks[room].mesh = _rock_of(room)
	_tall.render_target_update_mode = SubViewport.UPDATE_ONCE
	_still.render_target_update_mode = SubViewport.UPDATE_ONCE


## I pezzi in piedi di tutte le stanze (`BarrowRoom.casts`), uno per tipo: sono le mesh del kit, già sulla scheda. Chi può cadere (il terzo
## posto: BarrowPillar) sta per conto suo, e caduto resta alto quanto il suo moncone.
func _stand(rooms: Array[BarrowRoom]) -> void:
	var places: Dictionary[Mesh, Array] = {}
	for room in rooms:
		for cast in room.casts:
			var mesh: Mesh = cast[0]
			var place: Transform3D = room.global_transform * (cast[1] as Transform3D)
			var box := place * mesh.get_aabb()
			if box.position.y - room.global_position.y > HANGS or box.end.y - room.global_position.y < FLAT:
				continue
			if cast.size() > 2:
				var alone := MeshInstance3D.new()
				alone.mesh = mesh
				alone.material_override = _paint
				_solid.add_child(alone)
				alone.global_transform = place
				(cast[2] as BarrowPillar).fell.connect(alone.set_mesh.bind((cast[2] as BarrowPillar).stump()))
				continue
			if not places.has(mesh):
				places[mesh] = []
			places[mesh].append(place)
	for mesh in places:
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = mesh
		many.instance_count = places[mesh].size()
		for i in many.instance_count:
			many.set_instance_transform(i, places[mesh][i])
		var shown := MultiMeshInstance3D.new()
		shown.multimesh = many
		shown.material_override = _paint
		_solid.add_child(shown)


## La roccia piena della stanza: un tetto sulle caselle di muro, coi loro spigoli spostati, e su quelle che non si sono ancora viste.
func _rock_of(room: BarrowRoom) -> ArrayMesh:
	var points := PackedVector3Array()
	for cell in room.cells:
		if not room.blocks_light(cell):
			continue
		var ring := room.ring_of(cell)
		for i: int in [0, 1, 2, 0, 2, 3]:
			points.append(Vector3(ring[i].x, ROCK, ring[i].y))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	var out := ArrayMesh.new()
	if not points.is_empty():
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out
