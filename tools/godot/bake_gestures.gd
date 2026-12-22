extends SceneTree
## Cuoce da UAL1 (CC0) i due gesti che si fanno camminando, solo busto, testa e braccio sinistro (le gambe restano della
## locomozione, l'arma resta nella destra): il canto (mano aperta che si stende in avanti) e il boccone (mano alla bocca).
## Lancia: Godot --headless --path . --script tools/godot/bake_gestures.gd
const SRC := "res://assets/third_party/quaternius/universal_animation_library/ual1_standard.glb"
const TRUNK := ["Spine", "Chest", "UpperChest", "Neck", "Head"]
const ARM := ["Shoulder", "UpperArm", "LowerArm", "Hand", "ThumbMetacarpal", "ThumbProximal", "ThumbDistal",
	"IndexProximal", "IndexIntermediate", "IndexDistal", "MiddleProximal", "MiddleIntermediate", "MiddleDistal",
	"RingProximal", "RingIntermediate", "RingDistal", "LittleProximal", "LittleIntermediate", "LittleDistal"]
const FPS := 30.0

var _library: AnimationLibrary


func _initialize() -> void:
	_library = load(SRC)
	# Canto: la mano si raccoglie al petto, poi si stende. [secondo nella clip, clip di partenza, secondo di partenza]
	_bake("res://game/player/galdr_cast.tres", 0.75, [[0.0, &"Spell_Simple_Enter", 0.05], [0.26, &"Spell_Simple_Enter", 0.5],
			[0.30, &"Spell_Simple_Shoot", 0.0], [0.42, &"Spell_Simple_Shoot", 0.12], [0.75, &"Spell_Simple_Shoot", 0.45]], false)
	# Boccone: il braccio della fiaccola, specchiato, porta la mano davanti al viso.
	_bake("res://game/player/eat_bite.tres", 0.7, [[0.0, &"Idle_Torch", 0.0], [0.7, &"Idle_Torch", 0.6]], true)
	quit()


func _bake(out: String, seconds: float, keys: Array, mirrored: bool) -> void:
	var clip := Animation.new()
	clip.length = seconds
	clip.step = 1.0 / FPS
	var bones := TRUNK.map(func(b: String) -> Array: return [b, b])
	for part: String in ARM:
		bones.append(["Left" + part, ("Right" if mirrored else "Left") + part])
	for pair: Array in bones:
		var path := NodePath("%GeneralSkeleton:" + pair[0])
		var track := -1
		for i in roundi(seconds * FPS) + 1:
			var at := minf(i / FPS, seconds)
			var turn: Variant = _sample(keys, at, NodePath("%GeneralSkeleton:" + pair[1]))
			if turn == null:
				break
			if track < 0:
				track = clip.add_track(Animation.TYPE_ROTATION_3D)
				clip.track_set_path(track, path)
			var q: Quaternion = turn
			clip.rotation_track_insert_key(track, at, Quaternion(q.x, -q.y, -q.z, q.w) if mirrored else q)
	clip.optimize()
	print(out, " salvato ", ResourceSaver.save(clip, out), " tracce ", clip.get_track_count())


## La posa al secondo `at`: fra due chiavi della stessa clip si legge la clip, fra due clip diverse si sfuma.
func _sample(keys: Array, at: float, path: NodePath) -> Variant:
	for k in keys.size() - 1:
		var a: Array = keys[k]
		var b: Array = keys[k + 1]
		if at > b[0] and k < keys.size() - 2:
			continue
		var t := clampf(inverse_lerp(a[0], b[0], at), 0.0, 1.0)
		var from: Variant = _pose(a[1], lerpf(a[2], b[2], t) if a[1] == b[1] else a[2], path)
		if from == null or a[1] == b[1]:
			return from
		return (from as Quaternion).slerp(_pose(b[1], b[2], path), t)
	return null


func _pose(clip_name: StringName, at: float, path: NodePath) -> Variant:
	var source := _library.get_animation(clip_name)
	var track := source.find_track(path, Animation.TYPE_ROTATION_3D)
	return source.rotation_track_interpolate(track, at) if track >= 0 else null
