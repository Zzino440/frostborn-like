extends SceneTree
## Diagnostica offline: distanza angolare massima in finestre di 5 ms, per osso.
func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1:
		printerr("Uso: --script check_rotations.gd -- res://percorso/clip.tres")
		quit(1)
		return
	var clip := load(args[0]) as Animation
	if not clip:
		quit(1)
		return
	var found := false
	for track in clip.get_track_count():
		if clip.track_get_type(track) != Animation.TYPE_ROTATION_3D:
			continue
		var bone := String(clip.track_get_path(track).get_concatenated_subnames())
		if not (bone.ends_with("Arm") or bone.ends_with("Shoulder") or bone.ends_with("Hand")):
			continue
		found = true
		var peak := 0.0
		var when := 0.0
		for ms in range(ceili(clip.length * 1000) - 4):
			var t := ms * 0.001
			var a := clip.rotation_track_interpolate(track, t)
			var b := clip.rotation_track_interpolate(track, minf(t + 0.005, clip.length))
			var angle := rad_to_deg(a.angle_to(b))
			if angle > peak:
				peak = angle
				when = t
		print("%s: %.1f° / 5 ms, da %.3f s" % [bone, peak, when])
	if not found:
		printerr("Clip priva di tracce di rotazione per braccia/mani del profilo umanoide.")
	quit(0 if found else 1)
