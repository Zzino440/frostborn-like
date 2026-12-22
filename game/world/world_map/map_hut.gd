extends MeshInstance3D
## La casa dell'accampamento sulla mappa del mondo: le pareti di graticcio vere della base (LogsA0 di ogni modello, le altre sono
## varianti) e un tetto di paglia a due falde, cuciti in una mesh sola. Misure vere: la scala la dà il nodo.

const WALL := preload("res://assets/environment/buildings/wall/build_wall_wattle_model_v01.glb")
const DOOR := preload("res://assets/environment/buildings/wall/build_wall_door_wattle_model_v01.glb")
const STRAW := preload("res://assets/environment/buildings/wall/build_wattle_straw.tres")
const EAVE := 1.3        ## mezza larghezza del tetto (m)
const LONG := 1.35       ## mezza lunghezza
const LOW := 1.35        ## quota della gronda
const TOP := 2.65        ## quota del colmo

var _tools: Dictionary[Material, SurfaceTool] = {}


func _ready() -> void:
	for side in 4:
		var model := (DOOR if side == 0 else WALL).instantiate()
		var turn := Transform3D(Basis(Vector3.UP, side * PI / 2.0), Vector3.ZERO) * Transform3D(Basis.IDENTITY, Vector3(0, 0, 1))
		for part: String in ["LogsA0", "DoorLeaf"]:
			var node := model.find_child(part, true, false) as MeshInstance3D
			if node:
				for i in node.mesh.get_surface_count():
					_tool(node.mesh.surface_get_material(i)).append_from(node.mesh, i, turn * node.transform)
		model.free()
	_roof()
	var out := ArrayMesh.new()
	for material in _tools:
		_tools[material].set_material(material)
		_tools[material].commit(out)
	mesh = out
	_tools.clear()


func _tool(material: Material) -> SurfaceTool:
	if not _tools.has(material):
		_tools[material] = SurfaceTool.new()
		_tools[material].begin(Mesh.PRIMITIVE_TRIANGLES)
	return _tools[material]


## Due falde e i due timpani, di paglia; il lato sotto resta scoperto, dall'alto non si vede.
func _roof() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s: float in [-1.0, 1.0]:
		var low_a := Vector3(s * EAVE, LOW, -s * LONG)
		var low_b := Vector3(s * EAVE, LOW, s * LONG)
		var top_a := Vector3(0, TOP, -s * LONG)
		var top_b := Vector3(0, TOP, s * LONG)
		_face(st, [low_a, top_a, top_b, low_a, top_b, low_b], [Vector2(0, 1), Vector2(0, 0), Vector2(1.5, 0), Vector2(0, 1), Vector2(1.5, 0), Vector2(1.5, 1)])
		var z := s * 1.02
		_face(st, [Vector3(-s * EAVE, LOW, z), Vector3(0, TOP, z), Vector3(s * EAVE, LOW, z)], [Vector2(0, 1), Vector2(0.5, 0), Vector2(1, 1)])
	st.generate_normals()
	st.generate_tangents()
	var wet := STRAW.duplicate() as StandardMaterial3D    # paglia bagnata: più scura di quella delle pareti
	wet.albedo_color = Color(0.72, 0.66, 0.58)
	_tool(wet).append_from(st.commit(), 0, Transform3D.IDENTITY)


func _face(st: SurfaceTool, points: Array, uvs: Array) -> void:
	for i in points.size():
		st.set_uv(uvs[i])
		st.add_vertex(points[i])
