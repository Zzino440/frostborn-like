extends SceneTree
## Cuoce le due clip dell'arco del PG (docs/character.md → «Arco»):
##   tiro: dalla posa di trasporto alla corda (LIFT), poi BowShot01 dei pacchetti: Load, un attimo di mira, Release, e ritorno.
##   trasporto: braccio e mano sinistri fermi accanto al fianco, col braccio alto dell'arco in avanti, sopra fermo, passi e corsa.
##   godot --headless --path . --script tools/godot/bake_bow.gd
## Stampa i tempi per data/actions/action_bow_draw.tres.

const CLIPS := "res://playground/sandbox/anim_candidates/bow/humanpack_bow_shot_%s.glb"
const SHOT := "res://assets/third_party/human_pack/strike_bow_shot01.tres"
const CARRY := "res://assets/characters/human/body/char_body_base_male_carry_bow.tres"
const FPS := 30.0
const LIFT := 0.24          ## secondi per alzare l'arco e portare la destra alla corda
const LOAD := Vector2(0.10, 0.42)   ## il pezzo di Load che serve: dalle dita alla corda alla tensione piena
const DRAW := 0.38          ## secondi in cui lo si suona: più lento dell'originale, che è uno strappo
const AIM := 0.22           ## fermo a corda tesa
const RELEASE := 0.62       ## di Release: poi l'originale fa un passo, qui si torna a riposo
const BACK := 0.3
## Dove sta il pugno mentre porta l'arco (spazio dello scheletro: +X a sinistra, +Z avanti) e dove punta il braccio alto.
const FIST := Vector3(0.36, 0.86, 0.10)
const UPPER_LIMB := Vector3(0.10, 0.38, 0.92)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var model: CharacterModel = CharacterModel.new()
	model.appearance = CharacterAppearance.new()
	model.appearance.body = load("res://assets/characters/human/body/char_body_base_male_profile.tres")
	root.add_child(model)
	await process_frame
	model._tree.active = false
	var load_clip := _clip("load")
	var release := _clip("release")
	print("trasporto ", ResourceSaver.save(_carry(model, load_clip), CARRY))

	var impact := LIFT + DRAW + AIM
	var length := impact + RELEASE + BACK
	var shot := Animation.new()
	shot.length = length
	var idle := model.body.idle
	var carry: Animation = ResourceLoader.load(CARRY, "", ResourceLoader.CACHE_MODE_REPLACE)
	for t in load_clip.get_track_count():
		var path := load_clip.track_get_path(t)
		var type := load_clip.track_get_type(t)
		if "handProp" in str(path) or not type in [Animation.TYPE_ROTATION_3D, Animation.TYPE_POSITION_3D]:
			continue
		var out := release.find_track(path, type)
		var rest := carry.find_track(path, type)
		var rests := carry
		if rest < 0:
			rest = idle.find_track(path, type)
			rests = idle
		if out < 0 or rest < 0:
			continue
		var track := shot.add_track(type)
		shot.track_set_path(track, path)
		var start: Variant = _at(rests, rest, 0.0)
		shot.track_insert_key(track, 0.0, start)
		for i in int(DRAW * FPS) + 1:
			var share := i / (DRAW * FPS)
			shot.track_insert_key(track, LIFT + share * DRAW, _at(load_clip, t, lerpf(LOAD.x, LOAD.y, share)))
		for i in int(RELEASE * FPS) + 1:
			shot.track_insert_key(track, impact + i / FPS, _at(release, out, i / FPS))
		shot.track_insert_key(track, length, start)
	print("tiro ", ResourceSaver.save(shot, SHOT), " impact_time ", impact, " lunga ", length)
	quit()


func _clip(name: String) -> Animation:
	var library: AnimationLibrary = load(CLIPS % name)
	return library.get_animation(library.get_animation_list()[0])


func _at(clip: Animation, track: int, time: float) -> Variant:
	return clip.rotation_track_interpolate(track, time) if clip.track_get_type(track) == Animation.TYPE_ROTATION_3D \
			else clip.position_track_interpolate(track, time)


## Braccio e dita sinistri: dal fermo, la mano portata dove dicono FIST e UPPER_LIMB, le dita chiuse come nel tiro.
func _carry(model: CharacterModel, shot: Animation) -> Animation:
	var bones := model.skeleton
	bones.reset_bone_poses()
	for t in model.body.idle.get_track_count():
		var id := bones.find_bone(model.body.idle.track_get_path(t).get_concatenated_subnames())
		if id >= 0 and model.body.idle.track_get_type(t) == Animation.TYPE_ROTATION_3D:
			bones.set_bone_pose_rotation(id, model.body.idle.rotation_track_interpolate(t, 0.0))
	var hand := bones.find_bone("LeftHand")
	var fist := bones.get_bone_rest(bones.find_bone("B-handProp.L"))
	fist.origin *= model.body.hand_scale
	var y := UPPER_LIMB.normalized()
	var x := Vector3.DOWN.slide(y).normalized()    # la corda (-X) sta dalla parte dell'avambraccio: in su
	var bow := Transform3D(Basis(x, y, x.cross(y)), FIST)
	HaftBlend.reach(bones, bones.find_bone("LeftUpperArm"), bones.find_bone("LeftLowerArm"), hand, bow * fist.affine_inverse())
	var out := Animation.new()
	out.length = 0.1
	for id in bones.get_bone_count():
		var bone := bones.get_bone_name(id)
		if not bone.begins_with("Left") or "Leg" in bone or "Foot" in bone or "Toe" in bone:
			continue
		var path := NodePath("%GeneralSkeleton:" + bone)
		var turn := bones.get_bone_pose_rotation(id)
		if not "Arm" in bone and not bone in ["LeftShoulder", "LeftHand"]:
			var finger := shot.find_track(path, Animation.TYPE_ROTATION_3D)
			if finger >= 0:
				turn = shot.rotation_track_interpolate(finger, LOAD.y)
		var track := out.add_track(Animation.TYPE_ROTATION_3D)
		out.track_set_path(track, path)
		out.rotation_track_insert_key(track, 0.0, turn)
	return out
