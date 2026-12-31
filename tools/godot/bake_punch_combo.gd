extends SceneTree
## Cuoce i pugni alternati del draugr a mani nude (docs/gameplay.md → «Secondo nemico: draugr»): AttackPunch01_R poi
## AttackPunch01_L del pacchetto Melee in un'unica clip, rallentata di `lento` (colpi lenti e pesanti). Stampa i due
## impatti (istante in cui il pugno è più veloce): il primo va in `EnemyMoveData.windup`, la distanza fra i due in `every`.
## Le misure si prendono sul corpo del PG: stesso profilo umanoide del draugr, cambiano solo le proporzioni.
##
## Godot --headless --path . --script tools/godot/bake_punch_combo.gd -- <out.tres> [lento=1.3]
const SRC := "res://playground/sandbox/anim_candidates/combat/"
const PROFILE := preload("res://assets/characters/human/body/char_body_base_male_profile.tres")
const STEP := 0.01


func _init() -> void:
	_bake.call_deferred()


func _bake() -> void:
	var args := OS.get_cmdline_user_args()
	var slow := float(args[1]) if args.size() > 1 else 1.3
	var clip := Animation.new()
	var offset := 0.0
	var halves: Array[float] = []
	for file in ["humanpack_punch01_r.glb", "humanpack_punch01_l.glb"]:
		var source := load(SRC + file) as AnimationLibrary
		var piece := source.get_animation(source.get_animation_list()[0])
		for track in piece.get_track_count():
			var path := piece.track_get_path(track)
			if not str(path).begins_with("%GeneralSkeleton:"):
				continue   # trasformazione dell'oggetto "Armature": sul corpo non esiste
			var out := clip.find_track(path, piece.track_get_type(track))
			if out < 0:
				out = clip.add_track(piece.track_get_type(track))
				clip.track_set_path(out, path)
			for key in piece.track_get_key_count(track):
				clip.track_insert_key(out, (offset + piece.track_get_key_time(track, key)) * slow, piece.track_get_key_value(track, key))
		offset += piece.length
		halves.append(offset * slow)
	clip.length = offset * slow
	clip.loop_mode = Animation.LOOP_NONE
	ResourceSaver.save(clip, args[0])

	var model := PROFILE.scene.instantiate() as Node3D
	root.add_child(model)
	var sk: Skeleton3D = model.get_node("%GeneralSkeleton")
	var player := AnimationPlayer.new()
	model.add_child(player)
	player.root_node = player.get_path_to(model)
	var library := AnimationLibrary.new()
	library.add_animation(&"clip", clip)
	player.add_animation_library(&"", library)
	player.play(&"clip")
	var impacts: Array[String] = []
	var start := 0.0
	for half in 2:
		var bone := sk.find_bone(&"RightHand" if half == 0 else &"LeftHand")
		var best := Vector2(0.0, 0.0)   # (istante, velocità)
		var last := Vector3.INF
		var time := start
		var reach := 0.0
		while time <= halves[half]:
			player.seek(time, true)
			var at := sk.get_bone_global_pose(bone).origin
			if last != Vector3.INF:
				var speed := at.distance_to(last) / STEP
				if speed > best.y:
					best = Vector2(time, speed)
					reach = Vector2(at.x, at.z).length()
			last = at
			time += STEP
		impacts.append("%.2f s (%.1f m/s, pugno a %.2f m)" % [best.x, best.y, reach])
		start = halves[half]
	print("PUNCH %s  %.2f s (destro fino a %.2f s)  tracce %d  | impatti: destro %s, sinistro %s" % [
		args[0], clip.length, halves[0], clip.get_track_count(), impacts[0], impacts[1]])
	quit()
