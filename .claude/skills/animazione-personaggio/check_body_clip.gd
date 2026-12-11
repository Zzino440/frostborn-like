extends SceneTree
## Diagnostica offline: braccia dentro il busto o la testa.
## Godot --headless --path . --script .claude/skills/animazione-personaggio/check_body_clip.gd -- res://percorso/clip.tres|.glb
## Il volume del corpo si ricava dalla mesh del profilo (tools/godot/body_volumes.gd: un ellissoide per osso di busto e testa).
## Si campionano gomito, avambraccio, polso e pugno di ogni braccio a 60 Hz e si stampa, per braccio, quanto entrano (m, già tolto il raggio del braccio) e quando. È un indizio: guarda il fotogramma.
const PROFILE := preload("res://assets/third_party/quaternius/universal_base_characters/superhero_male_profile.tres")
const VOLUMES := preload("res://tools/godot/body_volumes.gd")
const ARM_RADIUS := 0.04

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var res = load(OS.get_cmdline_user_args()[0])
	var clip: Animation = res if res is Animation else res.get_animation(res.get_animation_list()[0])
	var model := PROFILE.scene.instantiate() as Node3D
	root.add_child(model)
	var sk: Skeleton3D = model.get_node("%GeneralSkeleton")
	var idle := (load("res://assets/third_party/quaternius/universal_animation_library/ual1_standard.glb") as AnimationLibrary).get_animation(&"Idle")
	_pose(sk, idle, 0.0)
	var boxes: Dictionary = VOLUMES.measure(model, sk)
	for bone: int in boxes:
		var b: AABB = boxes[bone]
		print("volume %s: centro %s  semiassi %s" % [sk.get_bone_name(bone), b.get_center().snappedf(0.01), (b.size / 2).snappedf(0.01)])
	var steps := ceili(clip.length * 60.0)
	for side in ["Left", "Right"]:
		var upper := sk.find_bone(side + "UpperArm")
		var lower := sk.find_bone(side + "LowerArm")
		var hand := sk.find_bone(side + "Hand")
		var worst := 0.0
		var worst_t := 0.0
		var worst_what := ""
		var inside_from := -1.0
		var spans := []
		for i in steps + 1:
			var time := minf(i / 60.0, clip.length)
			_pose(sk, clip, time)
			var a := sk.get_bone_global_pose(upper).origin
			var e := sk.get_bone_global_pose(lower).origin
			var w := sk.get_bone_global_pose(hand).origin
			var f := sk.get_bone_global_pose(hand) * Vector3(0, 0.095, 0.025)
			var points := {"gomito": e, "avambraccio 1/3": e.lerp(w, 0.33), "avambraccio 2/3": e.lerp(w, 0.66), "polso": w, "pugno": f, "braccio 2/3": a.lerp(e, 0.66)}
			var deepest := 0.0
			for what: String in points:
				var found: Array = VOLUMES.depth(sk, boxes, points[what], ARM_RADIUS)
				deepest = maxf(deepest, found[0])
				if found[0] > worst:
					worst = found[0]
					worst_t = time
					worst_what = "%s in %s" % [what, sk.get_bone_name(found[2])]
			if deepest > 0.02 and inside_from < 0:
				inside_from = time
			elif deepest <= 0.02 and inside_from >= 0:
				spans.append("%.2f–%.2f" % [inside_from, time])
				inside_from = -1.0
		if inside_from >= 0:
			spans.append("%.2f–%.2f" % [inside_from, clip.length])
		print("%s: massimo %.3f m a %.2f s (%s); oltre 2 cm in: %s" % [side, worst, worst_t, worst_what, ", ".join(spans) if spans else "mai"])
	quit()

func _pose(sk: Skeleton3D, clip: Animation, time: float) -> void:
	for track in clip.get_track_count():
		var bone := sk.find_bone(clip.track_get_path(track).get_concatenated_subnames())
		if bone < 0:
			continue
		match clip.track_get_type(track):
			Animation.TYPE_ROTATION_3D:
				sk.set_bone_pose_rotation(bone, clip.rotation_track_interpolate(track, time))
			Animation.TYPE_POSITION_3D:
				sk.set_bone_pose_position(bone, clip.position_track_interpolate(track, time) * sk.motion_scale)
