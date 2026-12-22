extends SceneTree
## Cuoce le variazioni del fermo dai pacchetti Human ("Human Crafting Animations", 30 fps, senza root motion →
## tools/blender/fbx_anim_to_glb.py → .glb in playground/sandbox/anim_candidates/idle/, retarget di humanpack_bone_map.tres):
## - idle_break01: Idle01_Break01 così com'è;
## - idle_shift02: Idle01→Idle02, IDLE02_LOOPS giri di Idle02, Idle02→Idle01, in fila in una clip sola.
## Le suona CharacterModel ogni tanto sopra il fermo (docs/character.md → "Fermo vivo").
##
## Godot --headless --path . --script tools/godot/bake_idle.gd
const SRC := "res://playground/sandbox/anim_candidates/idle/humanpack_%s.glb"
const OUT := "res://assets/third_party/human_pack/idle_%s.tres"
const IDLE02_LOOPS := 2
const PLAYBACK := {"idle01_break01": 0.85, "idle01_to_idle02": 0.6, "idle02": 0.68, "idle02_to_idle01": 0.6}   ## come bake_locomotion.gd: gesti calmi
const BAKES := {
	"break01": ["idle01_break01"],
	"shift02": ["idle01_to_idle02", "idle02", "idle02", "idle02_to_idle01"],
}


func _init() -> void:
	for out_name: String in BAKES:
		var clip := Animation.new()
		var offset := 0.0
		for part: String in BAKES[out_name]:
			var source := load(SRC % part) as AnimationLibrary
			var piece := source.get_animation(source.get_animation_list()[0])
			_append(clip, piece, offset, PLAYBACK[part])
			offset += piece.length / PLAYBACK[part]
		clip.length = offset
		clip.loop_mode = Animation.LOOP_NONE
		preload("res://tools/godot/bake_locomotion.gd").relax_hands(clip)
		ResourceSaver.save(clip, OUT % out_name)
		print("IDLE %s  %.2f s  %d tracce" % [OUT % out_name, clip.length, clip.get_track_count()])
	quit()


## Copia le tracce dello scheletro di `piece` in `clip`, spostate di `offset` secondi e suonate a `playback`.
func _append(clip: Animation, piece: Animation, offset: float, playback: float) -> void:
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
			clip.track_insert_key(target, offset + piece.track_get_key_time(track, key) / playback, piece.track_get_key_value(track, key))
