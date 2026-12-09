extends SceneTree
## Cuoce una posa ferma dei pacchetti "Human …" (cartella "Masked Poses": presa delle dita, attrezzo in spalla…) in una
## Animation con le sole rotazioni delle ossa scelte. Sorgente: .glb in playground/sandbox/anim_candidates/work/
## (tools/blender/fbx_anim_to_glb.py; nel .import `animation/remove_immutable_tracks=false`, altrimenti una posa ferma
## resta senza tracce).
##
## Godot --headless --path . --script tools/godot/bake_pose.gd -- <sorgente.glb> <out.tres> <inizio del nome dell'osso>…
## Dita della destra:   … -- humanpack_object_grip_hands.glb res://assets/third_party/human_pack/pose_grip_hands.tres RightThumb RightIndex RightMiddle RightRing RightLittle
## Attrezzo in spalla:  … -- humanpack_grip_shoulder01_r.glb <corpo>_carry_two_handed.tres RightShoulder RightUpperArm RightLowerArm RightHand
const SRC := "res://playground/sandbox/anim_candidates/work/"

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var library := load(SRC + args[0]) as AnimationLibrary
	var source := library.get_animation(library.get_animation_list()[0])
	var pose := Animation.new()
	pose.length = 0.1
	pose.loop_mode = Animation.LOOP_LINEAR
	var prefixes := Array(args.slice(2))
	for track in source.get_track_count():
		var bone := source.track_get_path(track).get_concatenated_subnames()
		if source.track_get_type(track) != Animation.TYPE_ROTATION_3D or not prefixes.any(func(prefix: String) -> bool: return bone.begins_with(prefix)):
			continue
		var out := pose.add_track(Animation.TYPE_ROTATION_3D)
		pose.track_set_path(out, source.track_get_path(track))
		pose.rotation_track_insert_key(out, 0.0, source.track_get_key_value(track, 0))
	ResourceSaver.save(pose, args[1])
	print("POSE %s  tracce %d" % [args[1], pose.get_track_count()])
	quit()
