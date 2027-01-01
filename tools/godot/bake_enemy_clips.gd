extends SceneTree
## Cuoce le clip dei nemici armati da quelle che ci sono già (pacchetti Human), una volta sola:
## - draugr: fermo, passi, morte, pugni, tuffo e barcollo (bake_king_clips.gd) già ingobbiti (`BEND`). Prima li piegava un HunchModifier dopo l'animazione, a ogni
##   fotogramma e per ogni draugr: nove ossa di conto in meno, e la posa è la stessa;
## - draugr con l'ascia: le stesse, più il giro e la schiacciata a due mani, con le dita destre chiuse sul manico e più dritto (`BEND_AXE`);
## - i due pugni più vicini, un secondo fra l'uno e l'altro invece di uno e mezzo (`_sooner`: la clip sfumata in sé stessa);
## - posa della mano sinistra per HumanoidModel: l'arco nel pugno (quella con lo scudo la fa bake_king_clips.gd).
## Godot --headless --path . --script tools/godot/bake_enemy_clips.gd
## Alla fine dice di quanti millimetri le clip cotte si scostano dal modificatore (BAKE ok sotto i 10: sono i pugni, nell'istante più svelto).

const GRIP := "res://assets/third_party/human_pack/pose_grip_hands.tres"
const DRAUGR := "res://assets/creatures/draugr/"
const POSES := "res://assets/characters/human/poses/"
const GAP := 1.0 / 30.0                ## secondi al massimo fra una posa e l'altra delle ossa piegate
## Gradi per osso: positivi = in avanti per le ossa che salgono (schiena, collo), negativi per quelle che scendono (braccia).
const BEND := {
	&"Spine": 14.0, &"Chest": 12.0, &"UpperChest": 10.0, &"Neck": 14.0, &"Head": -28.0,
	&"LeftShoulder": 6.0, &"RightShoulder": 6.0, &"LeftUpperArm": -12.0, &"RightUpperArm": -12.0,
}
const BEND_AXE := {&"Spine": 6.0, &"Chest": 5.0, &"UpperChest": 4.0, &"Neck": 8.0, &"Head": -14.0}

var _skeleton: Skeleton3D
var _player: AnimationPlayer
var _worst := 0.0


func _initialize() -> void:
	_bake.call_deferred()


func _bake() -> void:
	var model: Node3D = load(DRAUGR + "creature_draugr_base_model_v01.glb").instantiate()
	root.add_child(model)
	_skeleton = model.get_node("Armature/GeneralSkeleton")
	_player = AnimationPlayer.new()
	model.add_child(_player)
	_player.root_node = _player.get_path_to(model)
	_player.add_animation_library(&"", AnimationLibrary.new())

	var grip: Animation = load(GRIP)
	var source: AnimationLibrary = load(DRAUGR + "creature_draugr_base_clips_v01.tres")
	var bare := AnimationLibrary.new()
	var axe := AnimationLibrary.new()
	for id in source.get_animation_list():
		bare.add_animation(id, _bent(source.get_animation(id), BEND))
		axe.add_animation(id, _bent(_closed(source.get_animation(id), grip), BEND_AXE))
	_save(bare, DRAUGR + "creature_draugr_base_clips_v02.tres")
	_save(axe, DRAUGR + "creature_draugr_axe_clips_v02.tres")
	_save(_bent(_sooner(load(DRAUGR + "creature_draugr_base_punches_v01.tres"), 0.60, 0.95, 0.47), BEND), DRAUGR + "creature_draugr_base_punches_v03.tres")
	for id: String in ["lunge", "lunge_run", "lunge_brake", "stumble"]:
		_save(_bent(load(DRAUGR + "creature_draugr_base_%s_v01.tres" % id), BEND), DRAUGR + "creature_draugr_base_%s_v02.tres" % id)
	_save(_bent(_closed(load(DRAUGR + "creature_draugr_base_stumble_v01.tres"), grip), BEND_AXE), DRAUGR + "creature_draugr_axe_stumble_v02.tres")
	_save(_bent(_closed(load("res://assets/third_party/human_pack/strike_attack2h01.tres"), grip), BEND_AXE), DRAUGR + "creature_draugr_axe_swing_v02.tres")
	_save(_bent(_closed(load("res://assets/third_party/human_pack/strike_attack2h02.tres"), grip), BEND_AXE), DRAUGR + "creature_draugr_axe_smash_v02.tres")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(POSES))
	_save(_left_fist(grip), POSES + "pose_left_fist.tres")
	print("BAKE %s: al massimo %.1f mm dal modificatore" % ["ok" if _worst < 0.01 else "NO", _worst * 1000.0])
	quit(0 if _worst < 0.01 else 1)


## La clip con le ossa di `bend` già piegate, attorno all'asse destra-sinistra dello scheletro, i genitori prima dei figli.
func _bent(source: Animation, bend: Dictionary) -> Animation:
	var bones := []
	for bone: StringName in bend:
		bones.append([_skeleton.find_bone(bone), deg_to_rad(bend[bone])])
	bones.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var clip := source.duplicate() as Animation
	for entry: Array in bones:             # prima si tolgono tutte: togliendone una i numeri delle altre scalano
		var old := clip.find_track(_path(entry[0]), Animation.TYPE_ROTATION_3D)
		if old >= 0:
			clip.remove_track(old)
	var tracks := {}
	for entry: Array in bones:
		tracks[entry[0]] = clip.add_track(Animation.TYPE_ROTATION_3D)
		clip.track_set_path(tracks[entry[0]], _path(entry[0]))
	var last := {}
	for at in _times(source):
		_fold(source, at, bones)
		for entry: Array in bones:
			var turn := _skeleton.get_bone_pose_rotation(entry[0])
			if last.has(entry[0]) and turn.dot(last[entry[0]]) < 0.0:
				turn = -turn                   # la strada corta fra una posa e l'altra
			last[entry[0]] = turn
			clip.rotation_track_insert_key(tracks[entry[0]], at, turn)
	_check(source, clip, bones)
	return clip


## Gli istanti da cuocere: tutte le chiavi delle ossa della clip (fra una e l'altra il movimento è dritto), e mai più radi di GAP.
func _times(clip: Animation) -> Array[float]:
	var all: Array[float] = [0.0, clip.length]
	for t in clip.get_track_count():
		if clip.track_get_type(t) == Animation.TYPE_ROTATION_3D:
			for k in clip.track_get_key_count(t):
				all.append(minf(clip.track_get_key_time(t, k), clip.length))
	all.sort()
	var out: Array[float] = [0.0]
	for at in all:
		var last: float = out[-1]
		if at - last < 0.002:
			continue
		var parts := ceili((at - last) / GAP - 0.01)
		for i in parts:
			out.append(lerpf(last, at, (i + 1.0) / parts))
	return out


func _path(bone: int) -> NodePath:
	return NodePath("%GeneralSkeleton:" + _skeleton.get_bone_name(bone))


## La posa di `clip` all'istante `at`, piegata.
func _fold(clip: Animation, at: float, bones: Array) -> void:
	_pose(clip, at)
	for entry: Array in bones:
		var axis: Vector3 = (_skeleton.get_bone_global_pose(entry[0]).basis.inverse() * Vector3.RIGHT).normalized()
		_skeleton.set_bone_pose_rotation(entry[0], _skeleton.get_bone_pose_rotation(entry[0]) * Quaternion(axis, entry[1]))


func _pose(clip: Animation, at: float) -> void:
	var id := StringName(str(clip.get_instance_id()))
	var library := _player.get_animation_library(&"")
	if not library.has_animation(id):
		library.add_animation(id, clip)
	_skeleton.reset_bone_poses()
	_player.play(id)
	_player.seek(at, true)


## Le pose cotte contro quelle piegate sul momento, a metà fra una chiave e l'altra: di quanto si sposta l'osso più lontano dal suo posto.
func _check(source: Animation, clip: Animation, bones: Array) -> void:
	var worst := 0.0
	var when := 0.0
	for i in 40:
		var at := source.length * (i + 0.37) / 40.0
		_fold(source, at, bones)
		var due := range(_skeleton.get_bone_count()).map(func(bone: int) -> Vector3: return _skeleton.get_bone_global_pose(bone).origin)
		_pose(clip, at)
		for bone in _skeleton.get_bone_count():
			var off := _skeleton.get_bone_global_pose(bone).origin.distance_to(due[bone])
			if off > worst:
				worst = off
				when = at
	_worst = maxf(_worst, worst)
	if worst > 0.01:
		print("  %s: %.1f mm a %.2f s" % [source.resource_path.get_file(), worst * 1000.0, when])


## Salta `cut` secondi della clip: fra `from` e `to` passa piano da com'era a com'è più avanti.
func _sooner(source: Animation, from: float, to: float, cut: float) -> Animation:
	var clip := Animation.new()
	clip.length = source.length - cut
	for t in source.get_track_count():
		var type := source.track_get_type(t)
		var read: Callable = {Animation.TYPE_ROTATION_3D: source.rotation_track_interpolate, Animation.TYPE_POSITION_3D: source.position_track_interpolate,
				Animation.TYPE_SCALE_3D: source.scale_track_interpolate}[type]
		var track := clip.add_track(type)
		clip.track_set_path(track, source.track_get_path(t))
		for i in int(clip.length * 90.0) + 1 if source.track_get_key_count(t) > 1 else 1:
			var at := i / 90.0
			var weight := smoothstep(from, to, at)
			var before: Variant = read.call(t, at)
			var after: Variant = read.call(t, at + cut)
			clip.track_insert_key(track, at, before.slerp(after, weight) if type == Animation.TYPE_ROTATION_3D else before.lerp(after, weight))
	return clip


## La clip con le dita destre chiuse (posa ferma).
func _closed(source: Animation, grip: Animation) -> Animation:
	var clip := source.duplicate() as Animation
	for t in grip.get_track_count():
		if "Right" in str(grip.track_get_path(t)) and grip.track_get_type(t) == Animation.TYPE_ROTATION_3D:
			_set_still(clip, grip.track_get_path(t), grip.track_get_key_value(t, 0))
	return clip


## Dita sinistre chiuse a specchio di quelle destre.
func _left_fist(grip: Animation) -> Animation:
	var pose := Animation.new()
	pose.length = 0.1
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
