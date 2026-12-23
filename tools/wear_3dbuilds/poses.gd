extends SceneTree
## Scrive le pose vere del PG (matrici osso × bind del corpo) per ogni gesto del gioco: le legge posetest.py.
const CLIPS := "res://assets/third_party/human_pack"
const OWN := ["dodge_roll", "sit_idle", "eat_bite", "galdr_cast", "bow_shot", "axe_chop", "pickaxe_strike", "spear_thrust"]

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	var scene := (load("res://game/player/player.tscn") as PackedScene).instantiate()
	var model: CharacterModel = scene.find_children("*", "Node3D", true, false).filter(func(n: Node) -> bool: return n is CharacterModel)[0]
	model.get_parent().remove_child(model)
	model.owner = null
	scene.free()
	model.transform = Transform3D.IDENTITY
	root.add_child(model)
	model.set_process(false)
	model._tree.active = false
	var skeleton := model.skeleton
	var skin := (model.model.find_child("body_torso", true, false) as MeshInstance3D).skin
	var binds := []
	for i in skin.get_bind_count():
		var bone := skin.get_bind_bone(i)
		if bone < 0:
			bone = skeleton.find_bone(skin.get_bind_name(i))
		binds.append([bone, skin.get_bind_pose(i), skeleton.get_bone_name(bone)])
	var map := load("res://assets/characters/human/animations/humanpack_bone_map.tres") as BoneMap
	var names := []
	for b in binds:
		names.append([b[2], map.get_skeleton_bone_name(b[2]) if map.profile.find_bone(b[2]) >= 0 else ""])
	var clips := {}
	for file in DirAccess.get_files_at(CLIPS):
		if file.ends_with(".tres") and not file.begins_with("pose_"):
			clips[file.get_basename()] = load(CLIPS.path_join(file))
	for n: String in OWN:
		clips[n] = load("res://game/player/%s.tres" % n)
	clips["carry_two_handed"] = model.body.carry_two_handed
	var player := AnimationPlayer.new()
	model.add_child(player)
	player.root_node = player.get_path_to(model.model)
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var library := AnimationLibrary.new()
	for n: String in clips:
		library.add_animation(n, model.for_body(clips[n]))
	player.add_animation_library(&"", library)
	var poses := []
	var file := FileAccess.open(out + ".bin", FileAccess.WRITE)
	_write(file, skeleton, binds, true)
	poses.append(["riposo", 0.0])
	for n: String in clips:
		var clip: Animation = player.get_animation(n)
		var steps := 1 if clip.length < 0.1 else clampi(ceili(clip.length / 0.07), 8, 24)
		var locomotion := n.begins_with("locomotion") or n.begins_with("idle") or n == "carry_two_handed"
		for i in steps:
			var at := clip.length * i / steps
			player.play(&"locomotion_idle01", 0.0)
			player.seek(0.0, true)
			player.play(n, 0.0)
			player.seek(at, true)
			if locomotion:
				for bone in ["LeftUpperArm", "RightUpperArm"]:
					var b := skeleton.find_bone(bone)
					skeleton.set_bone_pose_rotation(b, skeleton.get_bone_pose_rotation(b) * Quaternion(Vector3.LEFT, CharacterModel.COAT_ARMS_OUT))
			skeleton.force_update_all_bone_transforms()
			_write(file, skeleton, binds, false)
			poses.append([n, at])
	file.close()
	FileAccess.open(out + ".json", FileAccess.WRITE).store_string(JSON.stringify({"names": names, "poses": poses}))
	print("POSES %d pose, %d gesti, %d ossa" % [poses.size(), clips.size(), binds.size()])
	quit()

func _write(file: FileAccess, skeleton: Skeleton3D, binds: Array, rest: bool) -> void:
	for b in binds:
		var t: Transform3D = (skeleton.get_bone_global_rest(b[0]) if rest else skeleton.get_bone_global_pose(b[0])) * b[1]
		for v: Vector3 in [t.basis.x, t.basis.y, t.basis.z, t.origin]:
			file.store_float(v.x)
			file.store_float(v.y)
			file.store_float(v.z)
