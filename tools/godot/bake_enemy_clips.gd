extends SceneTree
## Cuoce le clip dei nemici armati da quelle che ci sono già (pacchetti Human e UAL1, CC0), una volta sola:
## - draugr con l'ascia: le clip del draugr e la schiacciata a due mani con le dita destre chiuse sul manico;
## - pose del braccio sinistro per HumanoidModel: scudo tenuto davanti, arco nel pugno;
## - urlo di un corpo umanoide (capo dei predoni, re): si raccoglie, poi petto in fuori e braccia aperte.
## Godot --headless --path . --script tools/godot/bake_enemy_clips.gd

const GRIP := "res://assets/third_party/human_pack/pose_grip_hands.tres"
const UAL := "res://assets/third_party/quaternius/universal_animation_library/ual1_standard.glb"
const DRAUGR := "res://assets/creatures/draugr/"
const POSES := "res://assets/characters/human/poses/"
const BODY := "res://assets/characters/human/body/char_body_base_male_profile.tres"
const SHOUT_KEYS := [[0.0, 0.0], [0.3, -0.35], [0.7, 1.0], [1.25, 0.92], [1.7, 0.0]]   ## secondi, quanto è aperto (sotto zero: raccolto)
## Gradi a braccia aperte attorno all'asse dello scheletro (che guarda +Z): x = destra-sinistra, z = avanti.
const SHOUT_BEND := {
	&"Spine": [Vector3.RIGHT, -7.0], &"Chest": [Vector3.RIGHT, -8.0], &"UpperChest": [Vector3.RIGHT, -8.0],
	&"Neck": [Vector3.RIGHT, -6.0], &"Head": [Vector3.RIGHT, -16.0],
	&"LeftUpperArm": [Vector3.BACK, 62.0], &"RightUpperArm": [Vector3.BACK, -62.0],
	&"LeftLowerArm": [Vector3.BACK, 34.0], &"RightLowerArm": [Vector3.BACK, -34.0],
}
const LEFT_ARM := ["LeftShoulder", "LeftUpperArm", "LeftLowerArm", "LeftHand"]


func _initialize() -> void:
	var grip: Animation = load(GRIP)
	var clips := AnimationLibrary.new()
	var base: AnimationLibrary = load(DRAUGR + "creature_draugr_base_clips_v01.tres")
	for id in base.get_animation_list():
		clips.add_animation(id, _closed(base.get_animation(id), grip))
	_save(clips, DRAUGR + "creature_draugr_axe_clips_v01.tres")
	_save(_closed(load("res://assets/third_party/human_pack/strike_attack2h02.tres"), grip), DRAUGR + "creature_draugr_axe_smash_v01.tres")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(POSES))
	var ual: AnimationLibrary = load(UAL)
	_save(_left_pose(ual.get_animation(&"Spell_Simple_Idle"), 0.0, grip, LEFT_ARM), POSES + "pose_left_shield.tres")
	_save(_left_pose(null, 0.0, grip, []), POSES + "pose_left_fist.tres")
	_save(_shout(), POSES + "clip_shout.tres")
	quit()


## Dalla prima posa del fermo, tutte le ossa: quelle di SHOUT_BEND girano attorno agli assi dello scheletro.
func _shout() -> Animation:
	var body: Resource = load(BODY)
	var model := (body.scene as PackedScene).instantiate()
	root.add_child(model)
	var skeleton := model.find_child("GeneralSkeleton", true, false) as Skeleton3D
	var idle: Animation = body.idle
	var clip := Animation.new()
	clip.length = SHOUT_KEYS[-1][0]
	for key: Array in SHOUT_KEYS:
		for t in idle.get_track_count():
			var bone := skeleton.find_bone(str(idle.track_get_path(t)).get_slice(":", 1))
			if bone < 0:
				continue
			if idle.track_get_type(t) == Animation.TYPE_ROTATION_3D:
				skeleton.set_bone_pose_rotation(bone, idle.rotation_track_interpolate(t, 0.0))
			elif idle.track_get_type(t) == Animation.TYPE_POSITION_3D:
				skeleton.set_bone_pose_position(bone, idle.position_track_interpolate(t, 0.0))
		for i in skeleton.get_bone_count():   # i genitori vengono prima dei figli
			var bend: Array = SHOUT_BEND.get(StringName(skeleton.get_bone_name(i)), [])
			if bend:
				var axis := (skeleton.get_bone_global_pose(i).basis.inverse() * (bend[0] as Vector3)).normalized()
				skeleton.set_bone_pose_rotation(i, skeleton.get_bone_pose_rotation(i) * Quaternion(axis, deg_to_rad(bend[1] * key[1])))
		for t in idle.get_track_count():
			var path := idle.track_get_path(t)
			var bone := skeleton.find_bone(str(path).get_slice(":", 1))
			var type := idle.track_get_type(t)
			if bone < 0 or not type in [Animation.TYPE_ROTATION_3D, Animation.TYPE_POSITION_3D]:
				continue
			var track := clip.find_track(path, type)
			if track < 0:
				track = clip.add_track(type)
				clip.track_set_path(track, path)
				clip.track_set_interpolation_type(track, Animation.INTERPOLATION_CUBIC)
			if type == Animation.TYPE_ROTATION_3D:
				clip.rotation_track_insert_key(track, key[0], skeleton.get_bone_pose_rotation(bone))
			else:
				clip.position_track_insert_key(track, key[0], skeleton.get_bone_pose_position(bone))
	model.queue_free()
	return clip


## La clip con le dita destre chiuse (posa ferma).
func _closed(source: Animation, grip: Animation) -> Animation:
	var clip := source.duplicate() as Animation
	for t in grip.get_track_count():
		if "Right" in str(grip.track_get_path(t)) and grip.track_get_type(t) == Animation.TYPE_ROTATION_3D:
			_set_still(clip, grip.track_get_path(t), grip.track_get_key_value(t, 0))
	return clip


## Braccio sinistro preso da `arm` a `at` secondi, dita chiuse a specchio di quelle destre.
func _left_pose(arm: Animation, at: float, grip: Animation, bones: Array) -> Animation:
	var pose := Animation.new()
	pose.length = 0.1
	if arm:
		for t in arm.get_track_count():
			if arm.track_get_type(t) == Animation.TYPE_ROTATION_3D and str(arm.track_get_path(t)).get_slice(":", 1) in bones:
				_set_still(pose, NodePath("%GeneralSkeleton:" + str(arm.track_get_path(t)).get_slice(":", 1)), arm.rotation_track_interpolate(t, at))
	for t in grip.get_track_count():
		var path := str(grip.track_get_path(t))
		if "Right" in path and grip.track_get_type(t) == Animation.TYPE_ROTATION_3D:
			var q: Quaternion = grip.track_get_key_value(t, 0)
			_set_still(pose, NodePath(path.replace(":Right", ":Left")), Quaternion(q.x, -q.y, -q.z, q.w))
	return pose


func _set_still(clip: Animation, path: NodePath, rotation: Quaternion) -> void:
	var old := clip.find_track(path, Animation.TYPE_ROTATION_3D)
	if old >= 0:
		clip.remove_track(old)
	var track := clip.add_track(Animation.TYPE_ROTATION_3D)
	clip.track_set_path(track, path)
	clip.rotation_track_insert_key(track, 0.0, rotation)


func _save(what: Resource, path: String) -> void:
	print(path, "  ", error_string(ResourceSaver.save(what, path)))
