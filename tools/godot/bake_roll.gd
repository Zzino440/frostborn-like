extends SceneTree
## Ritaglia e accelera Roll di UAL1 (CC0) in una clip da schivata: secondi FROM–TO della sorgente in SECONDS.
const SRC := "res://assets/third_party/quaternius/universal_animation_library/ual1_standard.glb"
const FROM := 0.05
const TO := 1.10
const SECONDS := 0.62

func _initialize() -> void:
	var out := OS.get_cmdline_user_args()[0]
	var src: Animation = (load(SRC) as AnimationLibrary).get_animation(&"Roll")
	var clip := Animation.new()
	clip.length = SECONDS
	clip.step = 1.0 / 30.0
	var steps := int(ceil(SECONDS * 60.0))
	for t in src.get_track_count():
		var type := src.track_get_type(t)
		if type != Animation.TYPE_ROTATION_3D and type != Animation.TYPE_POSITION_3D:
			continue
		var track := clip.add_track(type)
		clip.track_set_path(track, src.track_get_path(t))
		for i in steps + 1:
			var at := SECONDS * i / steps
			var s := lerpf(FROM, TO, at / SECONDS)
			if type == Animation.TYPE_ROTATION_3D:
				clip.rotation_track_insert_key(track, at, src.rotation_track_interpolate(t, s))
			else:
				clip.position_track_insert_key(track, at, src.position_track_interpolate(t, s))
	clip.optimize()
	print("salvato ", ResourceSaver.save(clip, out), " tracce ", clip.get_track_count())
	quit()
