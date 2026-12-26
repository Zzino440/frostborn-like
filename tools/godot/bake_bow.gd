extends SceneTree
## Cuoce le tre clip dell'arco del PG (docs/character.md → «Arco»):
##   tiro: dalla posa di trasporto alla corda (LIFT), poi BowShot01 dei pacchetti: Load, un attimo di mira, Release, e ritorno.
##   trasporto: braccio e mano sinistri fermi accanto al fianco, col braccio alto dell'arco in avanti, sopra fermo, passi e corsa.
##   balzo indietro: lo stesso tiro, più svelto, sulle gambe di un salto (Jump01) che atterra prima che la freccia parta.
##   godot --headless --path . --script tools/godot/bake_bow.gd
## Stampa i tempi per data/actions/action_bow_draw.tres e action_move_leap_back.tres.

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
const JUMP := "res://playground/sandbox/anim_candidates/bow/humanpack_jump01.glb"
const LEAP := "res://assets/third_party/human_pack/strike_bow_leap_back.tres"
const LEAP_TIMES := Vector3(0.18, 0.30, 0.20)   ## LIFT, DRAW e AIM del balzo
const AIRBORNE := Vector2(0.12, 0.48)   ## secondi in cui i piedi sono staccati da terra
const SETTLED := 0.72       ## le gambe del salto sono tornate quelle del tiro
const HEIGHT := 0.42        ## metri sotto i piedi in cima al salto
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

	var carry: Animation = ResourceLoader.load(CARRY, "", ResourceLoader.CACHE_MODE_REPLACE)
	var shot := _shot(model, carry, load_clip, release, Vector3(LIFT, DRAW, AIM))
	print("tiro ", ResourceSaver.save(shot, SHOT), " impact_time ", LIFT + DRAW + AIM, " lunga ", shot.length)
	var leap := _shot(model, carry, load_clip, release, LEAP_TIMES)
	_jump(model, leap, _clip_of(JUMP))
	print("balzo ", ResourceSaver.save(leap, LEAP), " impact_time ", LEAP_TIMES.x + LEAP_TIMES.y + LEAP_TIMES.z, " in aria ", AIRBORNE, " lunga ", leap.length)
	quit()


## Il tiro intero: `times` = quanto durano alzare l'arco, tendere e mirare.
func _shot(model: CharacterModel, carry: Animation, load_clip: Animation, release: Animation, times: Vector3) -> Animation:
	var impact := times.x + times.y + times.z
	var shot := Animation.new()
	shot.length = impact + RELEASE + BACK
	var idle := model.body.idle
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
		for i in int(times.y * FPS) + 1:
			var share := i / (times.y * FPS)
			shot.track_insert_key(track, times.x + share * times.y, _at(load_clip, t, lerpf(LOAD.x, LOAD.y, share)))
		for i in int(RELEASE * FPS) + 1:
			shot.track_insert_key(track, impact + i / FPS, _at(release, out, i / FPS))
		shot.track_insert_key(track, shot.length, start)
	return shot


## Sotto il tiro `clip` mette le gambe del salto. Il bacino resta di fianco come nel tiro, e la sua altezza si ricava dai piedi:
## a terra ci poggiano, in aria ne sono staccati quanto dice HEIGHT.
func _jump(model: CharacterModel, clip: Animation, jump: Animation) -> void:
	var bones := model.skeleton
	var hips := clip.find_track(^"%GeneralSkeleton:Hips", Animation.TYPE_POSITION_3D)
	var feet := [bones.find_bone("LeftFoot"), bones.find_bone("RightFoot"), bones.find_bone("LeftToes"), bones.find_bone("RightToes")]
	var sole := PackedFloat32Array()
	var legs := {}
	for t in clip.get_track_count():
		var bone := clip.track_get_path(t).get_concatenated_subnames()
		if "Leg" in bone or "Foot" in bone or "Toe" in bone:
			legs[t] = jump.find_track(clip.track_get_path(t), Animation.TYPE_ROTATION_3D)
	var new_keys := {}
	var steps := int(SETTLED * FPS * 2.0)
	for i in steps + 1:
		var time := i / (FPS * 2.0)
		var share := smoothstep(0.0, 0.1, time) * (1.0 - smoothstep(AIRBORNE.y + 0.04, SETTLED, time))
		var from := remap(time, 0.0, AIRBORNE.x, 0.0, 0.14)
		if time > AIRBORNE.x:
			from = remap(time, AIRBORNE.x, AIRBORNE.y, 0.14, 1.04)
		if time > AIRBORNE.y:
			from = remap(time, AIRBORNE.y, SETTLED, 1.04, 1.3)
		for t in clip.get_track_count():
			var id := bones.find_bone(clip.track_get_path(t).get_concatenated_subnames())
			if clip.track_get_type(t) == Animation.TYPE_POSITION_3D:
				if id >= 0:
					bones.set_bone_pose_position(id, clip.position_track_interpolate(t, time))
				continue
			var turn := clip.rotation_track_interpolate(t, time)
			if legs.has(t):
				turn = turn.slerp(jump.rotation_track_interpolate(legs[t], from), share)
				new_keys.get_or_add(t, []).append([time, turn])
			bones.set_bone_pose_rotation(id, turn)
		var lowest := INF
		for f in feet.size():
			var y := bones.get_bone_global_pose(feet[f]).origin.y
			if i == 0:
				sole.append(y)             # da fermo: quanto stanno sopra la suola
			lowest = minf(lowest, y - sole[f])
		var up := clampf(inverse_lerp(AIRBORNE.x, AIRBORNE.y, time), 0.0, 1.0)
		var at := clip.position_track_interpolate(hips, time)
		at.y += 4.0 * up * (1.0 - up) * HEIGHT - lowest
		new_keys.get_or_add(hips, []).append([time, at])
	for t: int in new_keys:
		for k in range(clip.track_get_key_count(t) - 1, -1, -1):
			if clip.track_get_key_time(t, k) <= SETTLED + 0.001:
				clip.track_remove_key(t, k)
		for key: Array in new_keys[t]:
			clip.track_insert_key(t, key[0], key[1])


func _clip(name: String) -> Animation:
	return _clip_of(CLIPS % name)


func _clip_of(path: String) -> Animation:
	var library: AnimationLibrary = load(path)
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
