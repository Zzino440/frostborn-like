extends SceneTree
## Confronto dei gesti del PG prima e dopo un cambio di corpo, fermo o passi: li suona tutti (data/actions/) nel vero
## AnimationTree di CharacterModel, partendo dal fermo e dalla corsa, con l'oggetto che li usa in mano.
## Per ogni gesto: una striscia di fotogrammi di 3/4 e un JSON con mani, piedi, impugnatura e punta all'impatto.
## Con --against stampa quanto si sono spostati rispetto a un giro precedente (i numeri di impact_time e target_offset
## valgono finché impugnatura e punta all'impatto restano dov'erano).
##
## Godot --path . --script tools/godot/action_sheet.gd -- --out=<cartella> [--against=<cartella>/actions.json]
const PROFILE := "res://assets/characters/human/body/char_body_base_male_profile.tres"
const STEP := 1.0 / 60.0
const SHOTS := 8
const TILE := Vector2i(220, 300)
const BONES := ["Hips", "Head", "LeftHand", "RightHand", "LeftFoot", "RightFoot"]


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := {}
	for arg in OS.get_cmdline_user_args():
		args[arg.get_slice("=", 0).trim_prefix("--")] = arg.get_slice("=", 1)
	var out: String = args["out"]
	DirAccess.make_dir_recursive_absolute(out)
	var items := _items()
	var report := {}
	for file in DirAccess.get_files_at("res://data/actions"):
		var action := load("res://data/actions/" + file.trim_suffix(".remap")) as ActionData
		for speed: float in [0.0, 3.2]:
			var key := "%s_%s" % [file.get_basename(), "corsa" if speed > 0.0 else "fermo"]
			report[key] = await _play(action, items.get(action.resource_path), speed, out.path_join(key + ".png"))
			print("ACTION ", key, "  ", report[key]["impact"])
	# Colpo subito e morte non sono in data/actions: stanno nel profilo del corpo e partono da soli.
	var body := load(PROFILE) as BodyProfile
	for event: String in ["hit", "death"]:
		var action := ActionData.new()
		action.clip = body.get(event)
		action.impact_time = action.clip.length * (0.5 if event == "hit" else 0.95)
		for speed: float in [0.0, 3.2]:
			var key := "%s_%s" % [event, "corsa" if speed > 0.0 else "fermo"]
			report[key] = await _play(action, null, speed, out.path_join(key + ".png"), event)
			print("ACTION ", key, "  ", report[key]["impact"])
	FileAccess.open(out.path_join("actions.json"), FileAccess.WRITE).store_string(JSON.stringify(report, "\t"))
	if args.has("against"):
		_compare(JSON.parse_string(FileAccess.get_file_as_string(args["against"])), report)
	quit()


## Gesto → il primo oggetto che lo usa (attrezzi e armi).
func _items() -> Dictionary:
	var found := {}
	for dir in ["res://data/items/tools", "res://data/items/weapons"]:
		for file in DirAccess.get_files_at(dir):
			var item := load(dir.path_join(file.trim_suffix(".remap"))) as ItemData
			if item and item.action and not found.has(item.action.resource_path):
				found[item.action.resource_path] = item
	return found


func _play(action: ActionData, item: ItemData, speed: float, path: String, event := "") -> Dictionary:
	var view := SubViewport.new()
	view.size = TILE
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.45, 0.47, 0.5)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.75, 0.8, 0.9)
	view.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 140, 0)
	view.add_child(sun)
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.mesh = PlaneMesh.new()
	(floor_mesh.mesh as PlaneMesh).size = Vector2(6, 6)
	view.add_child(floor_mesh)
	var camera := Camera3D.new()
	view.add_child(camera)
	camera.fov = 40.0
	camera.look_at_from_position(Vector3(2.4, 1.7, -2.9), Vector3(0, 0.95, -0.2))
	var appearance := CharacterAppearance.new()
	appearance.body = load(PROFILE)
	var model := CharacterModel.new()
	model.appearance = appearance
	view.add_child(model)
	model.set_process(false)          # niente variazioni del fermo a caso: il giro deve essere ripetibile
	var tree := model._tree
	tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	model.equip(item)
	if event.is_empty():
		model.set_action(action)
	model.set_move_speed(speed)
	tree["parameters/locomotion/blend_position"] = speed
	tree.advance(0.0)
	for i in 120:
		tree.advance(STEP)
	var clip_seconds := action.clip.length / action.speed
	var impact := action.impact_time / action.speed
	var before := _sample(model)
	match event:
		"hit": model.hit()
		"death": model.set_dead(true)
		_: model.strike()
	var total := int((clip_seconds + 0.35) / STEP)
	var strip := Image.create(TILE.x * SHOTS, TILE.y, false, Image.FORMAT_RGB8)
	var at_impact := {}
	var lowest := INF
	for i in total:
		tree.advance(STEP)
		await process_frame
		var now := _sample(model)
		lowest = minf(lowest, minf(now["LeftFoot"][1], now["RightFoot"][1]))
		if at_impact.is_empty() and (i + 1) * STEP >= impact:
			at_impact = now
		if i % maxi(total / SHOTS, 1) == 0 and i / maxi(total / SHOTS, 1) < SHOTS:
			await RenderingServer.frame_post_draw
			var shot := view.get_texture().get_image()
			shot.convert(Image.FORMAT_RGB8)
			strip.blit_rect(shot, Rect2i(Vector2i.ZERO, TILE), Vector2i(i / maxi(total / SHOTS, 1) * TILE.x, 0))
	strip.save_png(path)
	view.queue_free()
	return {"before": before, "impact": at_impact, "lowest_foot": snappedf(lowest, 0.001)}


func _sample(model: CharacterModel) -> Dictionary:
	var sample := {}
	for bone: String in BONES:
		sample[bone] = _list(model.global_transform.affine_inverse() * model.skeleton.global_transform
				* model.skeleton.get_bone_global_pose(model.skeleton.find_bone(bone)).origin)
	var held := model.held_model()
	if held:
		var grip := held.get_node_or_null("Grip") as Node3D
		var pose := model.global_transform.affine_inverse() * (model.skeleton.global_transform
				* model.skeleton.get_bone_global_pose(model.skeleton.find_bone(model.body.hand_bone))) * held.transform
		var hold := grip.transform if grip else Transform3D.IDENTITY
		sample["Grip"] = _list(pose * hold.origin)
		sample["Manico a 0,4 m"] = _list(pose * hold * Vector3(0, 0.4, 0))
	return sample


func _list(v: Vector3) -> Array:
	return [snappedf(v.x, 0.001), snappedf(v.y, 0.001), snappedf(v.z, 0.001)]


func _compare(old: Dictionary, now: Dictionary) -> void:
	for key: String in now:
		if not old.has(key):
			continue
		var line := ""
		for moment in ["before", "impact"]:
			for point: String in now[key][moment]:
				if old[key][moment].has(point):
					var a: Array = old[key][moment][point]
					var b: Array = now[key][moment][point]
					var far := Vector3(a[0], a[1], a[2]).distance_to(Vector3(b[0], b[1], b[2]))
					if far > 0.02:
						line += "  %s %s %.0f cm" % ["partenza" if moment == "before" else "impatto", point, far * 100.0]
		print("DIFF ", key, line if line else "  uguale (entro 2 cm)")
