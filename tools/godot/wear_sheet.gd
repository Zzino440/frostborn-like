extends SceneTree
## Confronto di chi usa il corpo, i capelli o la barba del PG, prima e dopo un cambio: il PG nudo e con ogni outfit di
## data/items/wear, gli abitanti e i nemici umani (trovati da soli: ogni scena con un CharacterModel).
## Per ognuno una striscia: davanti, dietro, 3/4, metà corsa di lato, camera di gioco; per gli abitanti anche la loro posa.
## Luce del gioco e pose a istanti fissi: due giri sugli stessi file danno le stesse strisce.
## In più conta la pelle che buca i capi durante la corsa (e nella posa degli abitanti), con lo stesso criterio di
## tools/blender/wear_check.py ma coi capi indossati tutti insieme e le clip vere del gioco: righe `PELLE` e misure.json.
## Solo misure, nessun esito: il confronto è col giro di prima. Un capo da solo si controlla con wear_check.py, i nomi con
## check_character.gd.
##
## Godot --path . --script tools/godot/wear_sheet.gd -- --out=<cartella> [--only=<parte del nome>]
const PLAYER := "res://game/player/player.tscn"
const WEAR := "res://data/items/wear"
const PEOPLE := ["res://game/world/folk/people", "res://game/world/enemies"]
const TILE := Vector2i(480, 750)
## Vista → [posizione della camera attorno al PG che guarda verso -Z, clip, istante (parte della durata)]
const VIEWS := [
	["davanti", Vector3(0, 0.15, -1), "idle", 0.0],
	["dietro", Vector3(0, 0.15, 1), "idle", 0.0],
	["tre quarti", Vector3(0.7, 0.25, -0.75), "idle", 0.0],
	["corsa", Vector3(1, 0.1, 0), "run", 0.5],
]
const RUN_STEPS := 12                     ## istanti della corsa in cui si misura la pelle
## Soglie di wear_check.py e wear_rules.py (metri).
const REACH := 0.012
const COVER := 0.05
const SKIN_OUT := 0.003

var _view := SubViewport.new()
var _camera := Camera3D.new()
var _report := {}


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := {}
	for arg in OS.get_cmdline_user_args():
		args[arg.get_slice("=", 0).trim_prefix("--")] = arg.get_slice("=", 1)
	var out: String = args["out"]
	DirAccess.make_dir_recursive_absolute(out)
	await _build_set()
	var outfits := {"nudo": []}
	for file in DirAccess.get_files_at(WEAR):
		var item := load(WEAR.path_join(file.trim_suffix(".remap"))) as ItemData
		var outfit := file.get_basename().get_slice("_", 2)
		outfits[outfit] = outfits.get(outfit, []) + [item]
	for outfit: String in outfits:
		await _sheet("pg_" + outfit, PLAYER, outfits[outfit], out, args.get("only", ""))
	for dir: String in PEOPLE:
		for file in DirAccess.get_files_at(dir):
			if file.trim_suffix(".remap").ends_with(".tscn"):
				await _sheet(file.get_slice(".", 0), dir.path_join(file.trim_suffix(".remap")), [], out, args.get("only", ""))
	FileAccess.open(out.path_join("misure.json"), FileAccess.WRITE).store_string(JSON.stringify(_report, "\t"))
	_view.queue_free()
	await process_frame
	quit()


func _build_set() -> void:
	_view.size = TILE
	_view.own_world_3d = true
	_view.msaa_3d = Viewport.MSAA_4X
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_view)
	var light := (load("res://game/world/ambience/ambience.tscn") as PackedScene).instantiate()
	light.get_node("Wind").process_mode = Node.PROCESS_MODE_DISABLED
	light.get_node("Wind/WindParticles").hide()   # aghi e pulviscolo a caso
	_view.add_child(light)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(60, 60)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.42, 0.42, 0.4)
	material.roughness = 0.95
	plane.material = material
	ground.mesh = plane
	_view.add_child(ground)
	_view.add_child(_camera)
	for i in 30:                              # cielo e ombre a regime, o la prima striscia cambia da un giro all'altro
		await process_frame


func _sheet(id: String, path: String, outfit: Array, out: String, only: String) -> void:
	if only and not only in id:
		return
	var scene := (load(path) as PackedScene).instantiate()
	var found := scene.find_children("*", "Node3D", true, false).filter(func(n: Node) -> bool: return n is CharacterModel)
	if found.is_empty():                      # un oggetto, o una creatura con un corpo suo
		await process_frame                   # liberata nello stesso fotogramma, il renderer protesta per i materiali
		scene.free()
		return
	var model: CharacterModel = found[0]
	model.get_parent().remove_child(model)    # solo il corpo: niente IA, vita, attrezzi di scena
	model.owner = null
	scene.free()
	model.transform = Transform3D(Basis.from_scale(model.basis.get_scale()), Vector3.ZERO)
	_view.add_child(model)
	model.set_process(false)                  # niente variazioni del fermo a caso
	for item: ItemData in outfit:
		model.set_wear(item.slot, item)
	var player := _player(model)
	var tall := model.scale.y
	var views := VIEWS.duplicate()
	if player.has_animation(&"folk/rest"):
		views.append(["al suo posto", Vector3(0.7, 0.25, -0.75), "folk/rest", 0.0])
	var strip := Image.create(TILE.x * (views.size() + 1), TILE.y, false, Image.FORMAT_RGB8)
	_camera.fov = 30.0
	for i in views.size():
		_pose(player, views[i][2], views[i][3])
		if model is FolkModel:
			model.show_held(not model.weapon or views[i][2] != "folk/rest")   # da seduto Bersi non ha l'accetta
		var center := Vector3(0, 0.98 * tall, 0)
		_camera.look_at_from_position(center + (views[i][1] as Vector3).normalized() * 4.7 * tall, center)
		await _shoot(strip, i if i < VIEWS.size() else i + 1)
	# Camera di gioco (player_camera.gd, main.tscn): stessa grandezza dei pixel di uno schermo alto 1080, ritagliata.
	_pose(player, "idle", 0.0)
	if model is FolkModel:
		model.show_held(true)
	model.rotation.y = PI * 0.8               # quasi di fronte alla camera, che nel gioco sta a +Z
	_camera.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(20.0)) * TILE.y / 1080.0))
	var look := Vector3(0, 0.9, 0)
	_camera.look_at_from_position(look + Vector3(0, sin(deg_to_rad(50.0)), cos(deg_to_rad(50.0))) * 12.5, look)
	await _shoot(strip, VIEWS.size())
	strip.save_png(out.path_join(id + ".png"))
	_report[id] = {"corpo": model.body.scene.resource_path.get_file(), "pelle": _skin_out(model, player)}
	print("PELLE ", id, "  ", _report[id])
	model.queue_free()
	await process_frame


func _shoot(strip: Image, column: int) -> void:
	for i in 3:                               # ossa agganciate, ombre
		await process_frame
	await RenderingServer.frame_post_draw
	var shot := _view.get_texture().get_image()
	shot.convert(Image.FORMAT_RGB8)
	strip.blit_rect(shot, Rect2i(Vector2i.ZERO, TILE), Vector2i(column * TILE.x, 0))


## L'AnimationPlayer del corpo: nemici e abitanti ce l'hanno già, al PG se ne mette uno al posto dell'AnimationTree.
func _player(model: CharacterModel) -> AnimationPlayer:
	var player: AnimationPlayer
	if model is HumanoidModel:
		player = model.find_children("*", "AnimationPlayer", false, false)[0]
	else:
		model._tree.active = false
		player = AnimationPlayer.new()
		model.add_child(player)
		player.root_node = player.get_path_to(model.model)
		var library := AnimationLibrary.new()
		library.add_animation(&"idle", model.for_body(model.body.idle))
		library.add_animation(&"run", model.for_body(model.body.run))
		player.add_animation_library(&"", library)
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	return player


func _pose(player: AnimationPlayer, clip: StringName, part: float) -> void:
	player.play(clip, 0.0)
	player.seek(player.get_animation(clip).length * part, true)


## Vertici di pelle che bucano un capo: dove, quanti e di quanti mm nell'istante peggiore.
func _skin_out(model: CharacterModel, player: AnimationPlayer) -> Dictionary:
	var skin: Array[MeshInstance3D] = []
	var wear := {}                            # mesh del capo → slot
	for region in CharacterModel.BODY_REGIONS:
		var part := model.model.find_child("body_" + region, true, false) as MeshInstance3D
		if part and part.visible:
			skin.append(part)
	for slot: int in model._wear:
		for mesh: MeshInstance3D in model._wear[slot]:
			if mesh.visible:
				wear[mesh] = (ItemData.Slot.find_key(slot) as String).to_lower()
	var moments := [["riposo", &"", 0.0]]
	for i in RUN_STEPS:
		moments.append(["corsa %d/%d" % [i, RUN_STEPS], &"run", float(i) / RUN_STEPS])
	if player.has_animation(&"folk/rest"):
		moments.append(["al suo posto", &"folk/rest", 0.0])
	var covered := {}                         # regione → vertici che a riposo stanno sotto un capo (o già lo bucano)
	var worst := {}
	for moment: Array in moments:
		var resting: bool = moment[1] == &""
		if not resting:
			_pose(player, moment[1], moment[2])
		var faces := PackedVector3Array()
		var owners := PackedStringArray()
		for mesh: MeshInstance3D in wear:
			for surface in mesh.mesh.get_surface_count():
				var material := mesh.get_active_material(surface) as BaseMaterial3D
				if material and material.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
					continue                      # carte di pelo: non sono una parete
				var points: PackedVector3Array = _skinned(model.skeleton, mesh, surface, resting)[0]
				var index: PackedInt32Array = mesh.mesh.surface_get_arrays(surface)[Mesh.ARRAY_INDEX]
				for i in index:
					faces.append(points[i])
				for i in index.size() / 3:
					owners.append(wear[mesh])
		if faces.is_empty():
			return {}
		var cloth := TriangleMesh.new()
		cloth.create_from_faces(faces)
		var now := {}
		for part in skin:
			for surface in part.mesh.get_surface_count():
				var posed := _skinned(model.skeleton, part, surface, resting)
				var key := "%s/%d" % [part.name, surface]
				if resting:
					covered[key] = _covered(cloth, posed)
				for i: int in covered[key]:
					var normal: Vector3 = posed[1][i]
					var hit := cloth.intersect_ray(posed[0][i] - normal * 0.0005, -normal)
					if hit.is_empty():
						continue
					var deep: float = hit["position"].distance_to(posed[0][i])
					var face: int = hit["face_index"]
					var side := (faces[face * 3] - faces[face * 3 + 2]).cross(faces[face * 3] - faces[face * 3 + 1])
					if deep > SKIN_OUT and deep < REACH and side.dot(normal) > 0.0:
						var where := "%s buca %s" % [part.name, owners[face]]
						var before: Array = now.get(where, [0, 0.0])
						now[where] = [before[0] + 1, maxf(before[1], snappedf(deep * 1000.0, 0.1))]
		for where: String in now:
			if not worst.has(where) or now[where][0] > worst[where]["vertici"]:
				worst[where] = {"vertici": now[where][0], "mm": now[where][1], "quando": moment[0]}
	return worst


func _covered(cloth: TriangleMesh, posed: Array) -> PackedInt32Array:
	var found := PackedInt32Array()
	var seen := {}                            # le cuciture UV raddoppiano i vertici: ognuno si conta una volta
	for i in posed[0].size():
		var point: Vector3 = posed[0][i]
		var normal: Vector3 = posed[1][i]
		if seen.has(point.snappedf(0.0001)):
			continue
		seen[point.snappedf(0.0001)] = true
		for ray: Array in [[normal, COVER], [-normal, REACH]]:
			var hit := cloth.intersect_ray(point + ray[0] * 0.0005, ray[0])
			if hit and hit["position"].distance_to(point) < ray[1]:
				found.append(i)
				break
	return found


## Punti e normali di una superficie nello spazio dello scheletro, nella posa di adesso o a riposo.
func _skinned(skeleton: Skeleton3D, mesh: MeshInstance3D, surface: int, resting: bool) -> Array:
	var arrays := mesh.mesh.surface_get_arrays(surface)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var binds: Array[Transform3D] = []
	for i in mesh.skin.get_bind_count():
		var bone := mesh.skin.get_bind_bone(i)
		if bone < 0:
			bone = skeleton.find_bone(mesh.skin.get_bind_name(i))
		binds.append((skeleton.get_bone_global_rest(bone) if resting else skeleton.get_bone_global_pose(bone)) * mesh.skin.get_bind_pose(i))
	var each := bones.size() / points.size()
	for v in points.size():
		var point := Vector3.ZERO
		var normal := Vector3.ZERO
		for i in range(v * each, (v + 1) * each):
			if weights[i] > 0.0:
				point += binds[bones[i]] * points[v] * weights[i]
				normal += binds[bones[i]].basis * normals[v] * weights[i]
		points[v] = point
		normals[v] = normal.normalized()
	return [points, normals]
