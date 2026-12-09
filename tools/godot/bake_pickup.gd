extends SceneTree
## Cuoce il gesto "raccogli da terra" dalle due metà di Loot01 (HUMAN PACK/Human Crafting Animations.zip → fbx →
## tools/blender/fbx_anim_to_glb.py → .glb importati col retarget di humanpack_bone_map.tres):
## inginocchiata (Begin) + risalita (Stop) in una clip sola, accelerata fino a `durata`.
## Con `sinistra` il gesto è specchiato: raccoglie la mano sinistra; il braccio destro non ha tracce, resta all'attrezzo.
##
## Godot --headless --path . --script tools/godot/bake_pickup.gd -- <out.tres> <durata_s> [sinistra]
const SRC := "res://playground/sandbox/anim_candidates/humanpack_%s.glb"
const PROFILE := preload("res://assets/third_party/quaternius/universal_base_characters/superhero_male_profile.tres")

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var mirror := args.size() > 2 and args[2] == "sinistra"
	var parts: Array[Animation] = []
	for part in ["loot_begin", "loot_stop"]:
		var library := load(SRC % part) as AnimationLibrary
		parts.append(library.get_animation(library.get_animation_list()[0]))
	var total := parts[0].length + parts[1].length
	var speed := total / float(args[1])
	var model := PROFILE.scene.instantiate() as Node3D
	var sk: Skeleton3D = model.get_node("%GeneralSkeleton")

	var clip := Animation.new()
	clip.length = total / speed
	for bone in sk.get_bone_count():
		var bone_name := sk.get_bone_name(bone)
		var source := bone_name
		if mirror and bone_name.begins_with("Right") and not bone_name.contains("Leg") and not bone_name.contains("Foot") and not bone_name.contains("Toes"):
			continue   # il braccio destro resta alla locomozione e alla posa di trasporto: l'attrezzo non va a terra
		if mirror:
			source = bone_name.replace("Left", "@").replace("Right", "Left").replace("@", "Right")
		for type: int in [Animation.TYPE_POSITION_3D, Animation.TYPE_ROTATION_3D]:
			var path := NodePath("%GeneralSkeleton:" + source)
			var found := [parts[0].find_track(path, type), parts[1].find_track(path, type)]
			if found[0] < 0 and found[1] < 0:
				continue
			var track := clip.add_track(type)
			clip.track_set_path(track, NodePath("%GeneralSkeleton:" + bone_name))
			var offset := 0.0
			for i in 2:
				var part := parts[i]
				if found[i] < 0:   # traccia tolta dall'import perché ferma: vale la posa di riposo
					var rest := sk.get_bone_rest(sk.find_bone(source))
					_key(clip, track, type, offset / speed, rest.origin / sk.motion_scale if type == Animation.TYPE_POSITION_3D else rest.basis.get_rotation_quaternion(), mirror)
				else:
					for key in part.track_get_key_count(found[i]):
						if i == 1 and key == 0:
							continue   # stessa posa dell'ultima chiave della prima metà
						_key(clip, track, type, (offset + part.track_get_key_time(found[i], key)) / speed, part.track_get_key_value(found[i], key), mirror)
				offset += part.length
	ResourceSaver.save(clip, args[0])
	print("PICKUP %s  %.2f s (originale %.2f s, a terra a %.2f s)%s  tracce %d" % [args[0], clip.length, total, parts[0].length / speed, "  specchiato" if mirror else "", clip.get_track_count()])
	quit()


func _key(clip: Animation, track: int, type: int, time: float, value: Variant, mirror: bool) -> void:
	if type == Animation.TYPE_POSITION_3D:
		var p: Vector3 = value
		clip.position_track_insert_key(track, time, Vector3(-p.x, p.y, p.z) if mirror else p)
	else:
		var q: Quaternion = value
		clip.rotation_track_insert_key(track, time, Quaternion(q.x, -q.y, -q.z, q.w) if mirror else q)
