extends SceneTree
## Cuoce le clip ferme delle persone della base (docs/folk.md) da UAL1 (CC0), una volta sola:
## - chi parla da seduto: Sitting_Talking, bacino all'altezza della seduta come in bake_sit.gd;
## - chi lavora in ginocchio: Fixing_Kneeling, solo le rotazioni e il bacino, che gira a vuoto.
## Godot --headless --path . --script tools/godot/bake_folk_clips.gd

const SRC := "res://assets/third_party/quaternius/universal_animation_library/ual1_standard.glb"
const DIR := "res://game/world/folk/clips/"
const HIPS := ^"%GeneralSkeleton:Hips"
const SEAT := 0.42                         ## altezza della seduta (il ceppo, scalato come build_stool_wood.tscn)
const HIPS_OVER_SEAT := 0.1


func _initialize() -> void:
	var ual: AnimationLibrary = load(SRC)
	_bake(ual.get_animation(&"Sitting_Talking"), "folk_sit_talk", SEAT + HIPS_OVER_SEAT)
	_bake(ual.get_animation(&"Fixing_Kneeling"), "folk_kneel_work", -1.0)
	quit()


## `hips` >= 0 = quota del bacino, sopra l'origine; altrimenti resta quella della clip, centrata a terra.
func _bake(source: Animation, file: String, hips: float) -> void:
	var clip: Animation = source.duplicate(true)
	clip.resource_name = file
	clip.loop_mode = Animation.LOOP_LINEAR
	for t in range(clip.get_track_count() - 1, -1, -1):
		var type := clip.track_get_type(t)
		if type == Animation.TYPE_POSITION_3D and clip.track_get_path(t) == HIPS:
			var first: Vector3 = clip.track_get_key_value(t, 0)
			var shift := Vector3(-first.x, hips - first.y if hips >= 0.0 else 0.0, -first.z)
			for key in clip.track_get_key_count(t):
				clip.track_set_key_value(t, key, clip.track_get_key_value(t, key) + shift)
		elif type != Animation.TYPE_ROTATION_3D:
			clip.remove_track(t)
	clip.optimize()
	print(file, " ", error_string(ResourceSaver.save(clip, DIR + file + ".tres")), " tracce ", clip.get_track_count())
