extends SceneTree
## Foto da vicino di un outfit fermato in punti precisi dei gesti, con la luce del gioco: un PNG per momento e inquadratura (~15 s per sei foto).
## Quale pezzo si vede in un pixel di queste foto lo dice outfit_ray.py, con le stesse parole. Serve --fixed-fps 60.
## -- out=<prefisso> sets=<ID>,… clips=<gesto>@<frazione>/<frazione>,… cams=<nome>:x/y/z/dx/dy/dz/distanza,… [w=800] [h=800] [skip=<capo>] [held=items/…/<oggetto>]
## x/y/z = il punto guardato (metri, il PG guarda verso -Z), dx/dy/dz = da che parte sta la camera. Un nome che comincia per "chest" segue il petto. Capi del gioco o candidati del viewer.
const DIRS := ["res://data/items/wear/", "res://playground/model_review/candidate_wear/"]
const PARTS := ["helmet", "cap", "hood", "coat", "bracers", "gloves", "trousers", "boots"]
var _args := {}

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	RenderingServer.render_loop_enabled = false                                   # si disegna solo al momento della foto
	for a in OS.get_cmdline_user_args():
		_args[a.get_slice("=", 0)] = a.get_slice("=", 1)
	var view := SubViewport.new()
	view.size = Vector2i(int(_args.get("w", "800")), int(_args.get("h", "800")))
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var light := (load("res://game/world/ambience/ambience.tscn") as PackedScene).instantiate()
	light.get_node("Wind").process_mode = Node.PROCESS_MODE_DISABLED
	light.get_node("Wind/WindParticles").hide()
	view.add_child(light)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(60, 60)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.36, 0.37, 0.33)
	material.roughness = 0.95
	plane.material = material
	ground.mesh = plane
	view.add_child(ground)
	var camera := Camera3D.new()
	camera.fov = 26.0
	view.add_child(camera)
	for i in 10:
		await process_frame
	for id in String(_args["sets"]).split(","):
		var model := _body()
		view.add_child(model)
		_wear(model, id)
		var player := _player(model)
		for c in String(_args["clips"]).split(","):
			for t in c.get_slice("@", 1).split("/"):
				_pose(model, player, c.get_slice("@", 0), float(t))
				for shot in String(_args["cams"]).split(","):
					_aim(camera, model, shot)
					RenderingServer.render_loop_enabled = true
					for f in 2:
						await process_frame
					await RenderingServer.frame_post_draw
					RenderingServer.render_loop_enabled = false
					var image := view.get_texture().get_image()
					image.convert(Image.FORMAT_RGB8)
					image.save_png("%s_%s_%s_%s_%s.png" % [_args["out"], id, c.get_slice("@", 0), t, shot.get_slice(":", 0)])
		model.queue_free()
		await process_frame
	print("SHOTS ok")
	quit()

func _body() -> CharacterModel:
	var scene := (load("res://game/player/player.tscn") as PackedScene).instantiate()
	var model: CharacterModel = scene.find_children("*", "Node3D", true, false).filter(func(n: Node) -> bool: return n is CharacterModel)[0]
	model.get_parent().remove_child(model)
	model.owner = null
	scene.free()
	model.transform = Transform3D.IDENTITY
	return model

func _wear(model: CharacterModel, id: String) -> void:
	for part: String in PARTS:
		for dir: String in DIRS:
			var path := "%swear_%s_%s.tres" % [dir, part, id]
			if ResourceLoader.exists(path) and part != _args.get("skip", ""):
				var item: ItemData = load(path)
				model.set_wear(item.slot, item)
				break
	if _args.has("held"):
		model.equip(load("res://data/%s.tres" % _args["held"]))
	model.set_process(false)
	model._tree.active = false

func _player(model: CharacterModel) -> AnimationPlayer:
	var library := AnimationLibrary.new()
	var player := AnimationPlayer.new()
	model.add_child(player)
	player.root_node = player.get_path_to(model.model)
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for c: String in ["locomotion_idle01"] + Array(String(_args["clips"]).split(",")).map(func(x: String) -> String: return x.get_slice("@", 0)):
		if not library.has_animation(c):
			var path := "res://assets/third_party/human_pack/%s.tres" % c
			library.add_animation(c, model.for_body(load(path if ResourceLoader.exists(path) else "res://game/player/%s.tres" % c)))
	player.add_animation_library(&"", library)
	return player

func _pose(model: CharacterModel, player: AnimationPlayer, clip: String, at: float) -> void:
	player.play(&"locomotion_idle01", 0.0)                                         # le ossa che il gesto non muove restano quelle del fermo
	player.seek(0.0, true)
	player.play(clip, 0.0)
	player.seek(at * player.get_animation(clip).length, true)
	if clip.begins_with("locomotion"):
		for bone in ["LeftUpperArm", "RightUpperArm"]:
			var b := model.skeleton.find_bone(bone)
			model.skeleton.set_bone_pose_rotation(b, model.skeleton.get_bone_pose_rotation(b) * Quaternion(Vector3.LEFT, CharacterModel.COAT_ARMS_OUT))

func _aim(camera: Camera3D, model: CharacterModel, shot: String) -> void:
	var k := shot.get_slice(":", 1).split_floats("/")
	var at := Vector3(k[0], k[1], k[2])
	if shot.begins_with("chest"):
		at += model.skeleton.global_transform * model.skeleton.get_bone_global_pose(model.skeleton.find_bone("Chest")).origin
	camera.look_at_from_position(at + Vector3(k[3], k[4], k[5]).normalized() * k[6], at)
