extends SceneTree
## Cuoce una clip dei pacchetti Human così com'è (o più clip in fila) in un .tres: solo le tracce dello scheletro,
## senza loop. Per i gesti che non hanno bisogno di misure né di un attrezzo: colpo subito, morte…
## Le sorgenti sono .glb in playground/sandbox/anim_candidates/ (tools/blender/fbx_anim_to_glb.py, retarget di
## humanpack_bone_map.tres); le ricette stanno in tools/animations.json.
##
## Godot --headless --path . --script tools/godot/bake_clip.gd -- <out.tres> <sorgente.glb> [altra_sorgente.glb…]
const SRC := "res://playground/sandbox/anim_candidates/"


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var clip := Animation.new()
	var offset := 0.0
	var joints: PackedStringArray = []
	for part in args.slice(1):
		var source := load(SRC + part) as AnimationLibrary
		var piece := source.get_animation(source.get_animation_list()[0])
		for track in piece.get_track_count():
			var path := piece.track_get_path(track)
			if not str(path).begins_with("%GeneralSkeleton:"):
				continue   # trasformazione dell'oggetto "Armature": sul corpo non esiste
			var type := piece.track_get_type(track)
			var target := clip.find_track(path, type)
			if target == -1:
				target = clip.add_track(type)
				clip.track_set_path(target, path)
			for key in piece.track_get_key_count(track):
				clip.track_insert_key(target, offset + piece.track_get_key_time(track, key), piece.track_get_key_value(track, key))
		offset += piece.length
		joints.append("%.3f" % offset)
	clip.length = offset
	clip.loop_mode = Animation.LOOP_NONE
	ResourceSaver.save(clip, args[0])
	print("CLIP %s  %.2f s  %d tracce, i pezzi finiscono a %s s" % [args[0], clip.length, clip.get_track_count(), ", ".join(joints)])
	quit()
