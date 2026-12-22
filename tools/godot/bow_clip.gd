extends SceneTree
## Bow clips made from UAL1 (CC0) pieces, no bow clip exists in the repo: legs/torso/left arm = Punch_Cross mirrored
## (left arm straight ahead), right arm = Sword_Attack wind-up (hand near the cheek).
##   bow_shot: 0 rest pose of `idle` -> DRAW aimed and drawn -> hold -> RELEASE right hand opens back -> idle
##   godot --headless --path . --script bow_clip.gd -- <out.tres>
const UAL := "res://assets/third_party/quaternius/universal_animation_library/ual1_standard.glb"
const IDLE := "res://assets/third_party/human_pack/locomotion_idle01.tres"
## Il bacino di UAL1 non porta con sé la colonna: durante il tiro sta com'è nella guardia, non piegata dal contrapposto del fermo.
const GUARD := "res://assets/third_party/human_pack/locomotion_idle01_guard.tres"
const DRAW := 0.45
const RELEASE := 0.85
const LENGTH := 1.35

func _initialize() -> void:
	var lib: AnimationLibrary = load(UAL)
	var cross := lib.get_animation(&"Punch_Cross")
	var sword := lib.get_animation(&"Sword_Attack")
	var idle: Animation = load(IDLE)
	var clip := Animation.new()
	clip.length = LENGTH
	var keys := {}   # path|type -> {time: value}
	for at in [0.0, LENGTH]:
		_pose(keys, idle, 0.0, false, func(_p): return true, at)
	for at in [DRAW, RELEASE]:
		_pose(keys, cross, 0.45, true, func(p): return not _right_arm(p), at)
		_pose(keys, sword, 0.25, false, _right_arm, at)
	_pose(keys, cross, 0.45, true, func(p): return not _right_arm(p), RELEASE + 0.12)
	_pose(keys, sword, 0.15, false, _right_arm, RELEASE + 0.12)
	for at in [DRAW, RELEASE, RELEASE + 0.12]:
		_pose(keys, load(GUARD), 0.0, false, func(p): return p.ends_with(":Spine"), at)
	for key: String in keys:
		var type := int(key.get_slice("|", 1))
		var track := clip.add_track(type)
		clip.track_set_path(track, NodePath(key.get_slice("|", 0)))
		var times: Array = keys[key].keys()
		times.sort()
		for t: float in times:
			clip.track_insert_key(track, t, keys[key][t])
	print("salvato ", ResourceSaver.save(clip, OS.get_cmdline_user_args()[0]), " tracce ", clip.get_track_count(), " lancio a ", RELEASE)
	quit()

static func _right_arm(p: String) -> bool:
	return ":Right" in p and ("Shoulder" in p or "Arm" in p or "Hand" in p or "Index" in p or "Middle" in p or "Ring" in p or "Little" in p or "Thumb" in p)

static func _pose(keys: Dictionary, src: Animation, at: float, mirror: bool, keep: Callable, key_at: float) -> void:
	for t in src.get_track_count():
		var type := src.track_get_type(t)
		if type != Animation.TYPE_ROTATION_3D and type != Animation.TYPE_POSITION_3D:
			continue
		var path := str(src.track_get_path(t))
		if mirror:
			path = path.replace(":Left", ":TMP").replace(":Right", ":Left").replace(":TMP", ":Right")
		if "handProp" in path or not keep.call(path) or (type == Animation.TYPE_POSITION_3D and not path.ends_with(":Hips")):
			continue
		var id := "%s|%d" % [path, type]
		if not id in keys:
			keys[id] = {}
		if type == Animation.TYPE_ROTATION_3D:
			var q := src.rotation_track_interpolate(t, at)
			keys[id][key_at] = Quaternion(q.x, -q.y, -q.z, q.w) if mirror else q
		else:
			var p := src.position_track_interpolate(t, at)
			keys[id][key_at] = Vector3(-p.x, p.y, p.z) if mirror else p
