extends SceneTree
## Le pose vere del PG in un JSON, per gli script di Blender che provano un capo in movimento (tools/blender/make_waist_wrap.py):
## per ogni clip che muove le gambe, STEPS istanti con la matrice di skinning (posa globale × bind) di ogni osso, in metri, assi glTF.
##
## Godot --headless --path . --script tools/godot/dump_skin_poses.gd -- --out=<file.json>
const PLAYER := "res://game/player/player.tscn"
const CLIPS := ["res://assets/third_party/human_pack", "res://assets/characters/human", "res://game/player"]
const STEPS := 16


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var out := OS.get_cmdline_user_args()[0].trim_prefix("--out=")
	var player := (load(PLAYER) as PackedScene).instantiate()
	var model := player.find_children("*", "CharacterModel", true, false)[0] as CharacterModel
	model.owner = null
	model.get_parent().remove_child(model)
	model.set_process(false)
	root.add_child(model)
	await process_frame
	model._tree.active = false
	var library := AnimationLibrary.new()
	for dir: String in CLIPS:
		for path in _files(dir):
			var clip := load(path) as Animation
			if clip and _moves_legs(clip):
				library.add_animation(path.get_file().get_basename(), model.for_body(clip))
	var clips := AnimationPlayer.new()
	model.add_child(clips)
	clips.root_node = clips.get_path_to(model.model)
	clips.add_animation_library(&"clips", library)
	var skeleton := model.skeleton
	var skin: Skin = (model.model.find_child("body_thigh", true, false) as MeshInstance3D).skin
	var bones := range(skin.get_bind_count()).map(func(i: int) -> String: return skin.get_bind_name(i))
	var poses := []
	for clip_name in library.get_animation_list():
		for step in STEPS:
			var time := library.get_animation(clip_name).length * step / STEPS
			skeleton.reset_bone_poses()
			clips.play("clips/" + clip_name)
			clips.seek(time, true)
			var matrices := []
			for i in bones.size():
				var t := skeleton.get_bone_global_pose(skeleton.find_bone(bones[i])) * skin.get_bind_pose(i)
				var b := t.basis
				matrices.append([b.x.x, b.y.x, b.z.x, t.origin.x, b.x.y, b.y.y, b.z.y, t.origin.y, b.x.z, b.y.z, b.z.z, t.origin.z])
			poses.append({"clip": clip_name, "t": time, "m": matrices})
	FileAccess.open(out, FileAccess.WRITE).store_string(JSON.stringify({"bones": bones, "poses": poses}))
	print("DUMP ok: %d clip, %d pose → %s" % [library.get_animation_list().size(), poses.size(), out])
	player.free()
	quit()


func _moves_legs(clip: Animation) -> bool:
	for i in clip.get_track_count():
		if String(clip.track_get_path(i)).ends_with("UpperLeg"):
			return true
	return false


func _files(dir: String) -> PackedStringArray:
	var found := PackedStringArray()
	for file in DirAccess.get_files_at(dir):
		if file.get_extension() == "tres":
			found.append(dir.path_join(file))
	for sub in DirAccess.get_directories_at(dir):
		found.append_array(_files(dir.path_join(sub)))
	return found
