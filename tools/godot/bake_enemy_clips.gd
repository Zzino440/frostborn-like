extends SceneTree
## Cuoce le clip dei nemici armati da quelle che ci sono già (pacchetti Human), una volta sola:
## - draugr: i due pugni più vicini, un secondo fra l'uno e l'altro invece di uno e mezzo (la clip sfumata in sé stessa);
## - draugr con l'ascia: le clip del draugr, il giro e la schiacciata a due mani con le dita destre chiuse sul manico;
## - posa della mano sinistra per HumanoidModel: l'arco nel pugno (quella con lo scudo la fa bake_king_clips.gd).
## Godot --headless --path . --script tools/godot/bake_enemy_clips.gd

const GRIP := "res://assets/third_party/human_pack/pose_grip_hands.tres"
const DRAUGR := "res://assets/creatures/draugr/"
const POSES := "res://assets/characters/human/poses/"


func _initialize() -> void:
	_save(_sooner(load(DRAUGR + "creature_draugr_base_punches_v01.tres"), 0.60, 0.95, 0.47), DRAUGR + "creature_draugr_base_punches_v02.tres")
	var grip: Animation = load(GRIP)
	var clips := AnimationLibrary.new()
	var base: AnimationLibrary = load(DRAUGR + "creature_draugr_base_clips_v01.tres")
	for id in base.get_animation_list():
		clips.add_animation(id, _closed(base.get_animation(id), grip))
	_save(clips, DRAUGR + "creature_draugr_axe_clips_v01.tres")
	_save(_closed(load("res://assets/third_party/human_pack/strike_attack2h01.tres"), grip), DRAUGR + "creature_draugr_axe_swing_v01.tres")
	_save(_closed(load("res://assets/third_party/human_pack/strike_attack2h02.tres"), grip), DRAUGR + "creature_draugr_axe_smash_v01.tres")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(POSES))
	_save(_left_fist(grip), POSES + "pose_left_fist.tres")
	quit()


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
		for i in int(clip.length * 30.0) + 1 if source.track_get_key_count(t) > 1 else 1:
			var at := i / 30.0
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
