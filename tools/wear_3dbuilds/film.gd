extends SceneTree
## Tre PG con l'outfit in prova (tre quarti, fianco, dietro) nei gesti del gioco: un PNG per fotogramma.
## -- <cartella> <ID> <cartella dei .tres> [gesti separati da virgola, coi nomi di SHOW]: i gesti si possono dividere fra più processi, ognuno con la sua cartella
const FPS := 24.0
const SHOW := [["fermo", "locomotion_idle01", 1.6], ["camminata", "locomotion_walk01", 2.2], ["corsa", "locomotion_run01", 2.4],
	["colpo a una mano", "strike_attack1h03", 0.0], ["colpo dall'alto", "strike_attack2h02", 0.0], ["piccone", "strike_mining", 0.0], ["affondo", "strike_polearm03", 0.0],
	["raccolta", "pickup_loot_right", 0.0], ["schivata", "dodge_roll", 0.0], ["seduto", "sit_idle", 1.6]]
const TURNS := [-0.35, -PI / 2, PI - 0.5]

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0]
	var outfit: String = args[1]
	var dir: String = args[2]
	var show := SHOW.filter(func(s: Array) -> bool: return args.size() < 4 or s[0] in args[3].split(","))
	var view := SubViewport.new()
	view.size = Vector2i(1280, 720)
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
	material.albedo_color = Color(0.42, 0.42, 0.4)
	material.roughness = 0.95
	plane.material = material
	ground.mesh = plane
	view.add_child(ground)
	var camera := Camera3D.new()
	view.add_child(camera)
	camera.fov = 26.0
	camera.look_at_from_position(Vector3(0, 1.75, -6.6), Vector3(0, 0.93, 0))
	var label := Label.new()
	label.position = Vector2(24, 16)
	label.add_theme_font_size_override("font_size", 28)
	label.add_theme_color_override("font_color", Color(0.1, 0.1, 0.12))
	view.add_child(label)
	var library := AnimationLibrary.new()
	var players: Array[AnimationPlayer] = []
	var models: Array[CharacterModel] = []
	for i in TURNS.size():
		var scene := (load("res://game/player/player.tscn") as PackedScene).instantiate()
		var model: CharacterModel = scene.find_children("*", "Node3D", true, false).filter(func(n: Node) -> bool: return n is CharacterModel)[0]
		model.get_parent().remove_child(model)
		model.owner = null
		scene.free()
		model.transform = Transform3D(Basis(Vector3.UP, TURNS[i]), Vector3((1 - i) * 1.6, 0, 0))
		view.add_child(model)
		model.set_process(false)
		model.set_outline_gap(50.0)          # niente sagoma dei coperti: in capriola la testa va sotto il pavimento, e da questa camera bassa si accendeva
		for file in DirAccess.get_files_at(dir):
			if file.begins_with("wear_") and file.ends_with("_%s.tres" % outfit):
				var item := load(dir.path_join(file)) as ItemData
				model.set_wear(item.slot, item)
		model._tree.active = false
		if i == 0:
			for s: Array in SHOW.filter(func(s: Array) -> bool: return s in show or s == SHOW[0]):
				var path := "res://assets/third_party/human_pack/%s.tres" % s[1]
				library.add_animation(s[1], model.for_body(load(path if ResourceLoader.exists(path) else "res://game/player/%s.tres" % s[1])))
		var player := AnimationPlayer.new()
		model.add_child(player)
		player.root_node = player.get_path_to(model.model)
		player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		player.add_animation_library(&"", library)
		players.append(player)
		models.append(model)
	for i in 30:
		await process_frame
	var shot := 0
	for s: Array in show:
		var clip := library.get_animation(s[1])
		var length: float = s[2] if s[2] > 0.0 else clip.length
		label.text = s[0]
		for f in int(length * FPS):
			for i in players.size():
				players[i].play(&"locomotion_idle01", 0.0)
				players[i].seek(0.0, true)
				players[i].play(s[1], 0.0)
				players[i].seek(fmod(f / FPS, clip.length), true)
				if (s[1] as String).begins_with("locomotion"):
					for bone in ["LeftUpperArm", "RightUpperArm"]:
						var skeleton := models[i].skeleton
						var b := skeleton.find_bone(bone)
						skeleton.set_bone_pose_rotation(b, skeleton.get_bone_pose_rotation(b) * Quaternion(Vector3.LEFT, CharacterModel.COAT_ARMS_OUT))
			await process_frame
			await RenderingServer.frame_post_draw
			view.get_texture().get_image().save_png("%s/f%04d.png" % [out, shot])
			shot += 1
	print("FILM %d fotogrammi" % shot)
	quit()
