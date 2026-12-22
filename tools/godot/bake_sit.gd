extends SceneTree
## Ricava da Sitting_Idle di UAL1 (CC0) la clip da seduto per lo sgabello: bacino sopra l'origine del PG, all'altezza
## della seduta, così basta mettere il PG al centro dello sgabello.
## Godot_Game_Engine_4.7.2_console.exe --headless --path . --script tools/godot/bake_sit.gd -- game/player/sit_idle.tres
const SRC := "res://assets/third_party/quaternius/universal_animation_library/ual1_standard.glb"
const HIPS := ^"%GeneralSkeleton:Hips"
const SEAT := 0.42                         ## altezza dello sgabello (build_stool_wood.tscn)
const HIPS_OVER_SEAT := 0.1                ## il bacino è un osso: la carne sotto sta più in basso

func _initialize() -> void:
	var clip: Animation = (load(SRC) as AnimationLibrary).get_animation(&"Sitting_Idle").duplicate(true)
	clip.loop_mode = Animation.LOOP_LINEAR
	for t in range(clip.get_track_count() - 1, -1, -1):
		var type := clip.track_get_type(t)
		if type == Animation.TYPE_POSITION_3D and clip.track_get_path(t) == HIPS:
			var first: Vector3 = clip.track_get_key_value(t, 0)
			var shift := Vector3(-first.x, SEAT + HIPS_OVER_SEAT - first.y, -first.z)
			print("bacino nella sorgente %s, spostato di %s" % [first, shift])
			for key in clip.track_get_key_count(t):
				clip.track_set_key_value(t, key, clip.track_get_key_value(t, key) + shift)
		elif type != Animation.TYPE_ROTATION_3D:
			clip.remove_track(t)
	clip.optimize()
	print("salvato ", ResourceSaver.save(clip, OS.get_cmdline_user_args()[0]), " tracce ", clip.get_track_count())
	quit()
