extends SceneTree
## Le mesh dei corredi dei draugr, da tools/sculpt/draugr_guises.py (lì tutta la catena): cucite sullo `Skin` del corpo, si muovono con lui.
##   godot --headless --path . --script tools/godot/bake_guises.gd -- <cartella di lavoro>
## Riga finale `GUISES ok`.

const FOLDER := "res://assets/creatures/draugr/creature_draugr_"


func _initialize() -> void:
	_bake.call_deferred()


func _bake() -> void:
	var made: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0].path_join("guises.json")))
	var body: MeshInstance3D = load(FOLDER + "base_model_v01.glb").instantiate().find_children("*", "MeshInstance3D", true, false)[0]
	var ok: bool = made.bones == body.skin.get_bind_count()
	for guise: String in made:
		if guise != "bones":
			ok = _sew(made[guise], FOLDER + guise + "_model_v01.res") and ok
	print("GUISES ", "ok" if ok else "NO")
	quit(0 if ok else 1)


func _sew(from: Dictionary, path: String) -> bool:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in from.uv.size() / 2:
		tool.set_normal(Vector3(from.n[i * 3], from.n[i * 3 + 1], from.n[i * 3 + 2]))
		tool.set_uv(Vector2(from.uv[i * 2], from.uv[i * 2 + 1]))
		tool.set_bones(PackedInt32Array(from.bones.slice(i * 4, i * 4 + 4)))
		tool.set_weights(PackedFloat32Array(from.weights.slice(i * 4, i * 4 + 4)))
		tool.add_vertex(Vector3(from.v[i * 3], from.v[i * 3 + 1], from.v[i * 3 + 2]))
	for i: float in from.t:
		tool.add_index(int(i))
	tool.generate_tangents()
	var made := ImporterMesh.new()     # come fa l'importazione dei .glb: da lontano ne disegna una versione più leggera
	made.add_surface(Mesh.PRIMITIVE_TRIANGLES, tool.commit_to_arrays(), [], {}, load(FOLDER + "guise_material_v01.tres"), "guise")
	made.generate_lods(25.0, 60.0, [])
	var mesh := made.get_mesh()
	print(path.get_file(), ": ", from.t.size() / 3, " triangoli, ", made.get_surface_lod_count(0), " versioni leggere, ", mesh.get_aabb())
	return ResourceSaver.save(mesh, path, ResourceSaver.FLAG_COMPRESS) == OK
