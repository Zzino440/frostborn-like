extends SceneTree
## Cuoce i tre gesti degli urli (docs/combat.md → «Urli»), uno per parola: la stessa mossa sempre più grande, dal ruggito dei
## pacchetti (Angry01): si raccoglie il fiato con le braccia davanti al petto, poi il petto si apre, le braccia vanno in fuori
## e la testa si alza. Solo busto, testa e braccia: le gambe restano della locomozione, perché si grida camminando piano. La
## piega che nella clip fa il bacino passa alla colonna. Le dita della destra restano della presa.
## Lancia: bake_all.gd -- urli   (ricetta in tools/animations.json: <profilo> <sorgente.glb> <uscita 1> <uscita 2> <uscita 3>)
const SRC := "res://playground/sandbox/anim_candidates/"
const TRUNK := ["Spine", "Chest", "Neck", "Head"]
const ARM := ["Shoulder", "UpperArm", "LowerArm", "Hand"]
const FINGERS := ["ThumbMetacarpal", "ThumbProximal", "ThumbDistal", "IndexProximal", "IndexIntermediate", "IndexDistal",
	"MiddleProximal", "MiddleIntermediate", "MiddleDistal", "RingProximal", "RingIntermediate", "RingDistal",
	"LittleProximal", "LittleIntermediate", "LittleDistal"]
const FPS := 30.0
## Per ogni parola: quanto si allontanano dal fermo busto, braccio sinistro e braccio destro (1 = come nella clip), prima
## raccogliendo il fiato e poi gridando, e le chiavi [secondo del gesto, secondo della clip]. L'urlo esce a 0,38 s
## (ActionData.impact_time): lì le braccia sono appena aperte.
const WORDS := [
	{trunk = [0.4, 0.55], left = [0.55, 1.0], right = [0.15, 0.4], keys = [[0.0, 0.10], [0.14, 0.28], [0.26, 0.52], [0.38, 0.70], [0.80, 1.05]]},
	{trunk = [0.75, 0.8], left = [0.85, 1.05], right = [0.65, 0.85], keys = [[0.0, 0.10], [0.16, 0.30], [0.27, 0.52], [0.38, 0.72], [0.90, 1.20]]},
	{trunk = [1.1, 1.1], left = [1.05, 1.12], right = [1.0, 1.12], keys = [[0.0, 0.10], [0.17, 0.32], [0.27, 0.52], [0.38, 0.74], [1.30, 1.75]]},
]
const OPENS := 0.2                     ## da qui all'urlo si passa dalla raccolta al grido
const OUT := 0.38
const HIPS := 0.8                      ## quanta della piega del bacino passa alla colonna

var _skeleton: Skeleton3D
var _source: Animation
var _still := {}                       ## osso → rotazione da fermo


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var body := load(args[0]) as BodyProfile
	var scene := body.scene.instantiate()
	root.add_child(scene)
	_skeleton = scene.find_children("*", "Skeleton3D")[0]
	for track in body.idle.get_track_count():
		if body.idle.track_get_type(track) == Animation.TYPE_ROTATION_3D:
			_still[StringName(body.idle.track_get_path(track).get_concatenated_subnames())] = body.idle.rotation_track_interpolate(track, 0.0)
	var library := load(SRC + args[1]) as AnimationLibrary
	_source = library.get_animation(library.get_animation_list()[0])
	for i in WORDS.size():
		_bake(args[2 + i], WORDS[i])
	quit()


func _bake(out: String, word: Dictionary) -> void:
	var clip := Animation.new()
	clip.step = 1.0 / FPS
	clip.length = word.keys[-1][0]
	var left := ARM.map(func(part: String) -> String: return "Left" + part) + FINGERS.map(func(part: String) -> String: return "Left" + part)
	var right := ARM.map(func(part: String) -> String: return "Right" + part)
	for bone: String in TRUNK + left + right:
		if not _still.has(StringName(bone)):
			continue
		var amount: Array = word.trunk if bone in TRUNK else (word.left if bone in left else word.right)
		var track := clip.add_track(Animation.TYPE_ROTATION_3D)
		clip.track_set_path(track, NodePath("%GeneralSkeleton:" + bone))
		var last: Quaternion = _still[StringName(bone)]
		for i in roundi(clip.length * FPS) + 1:
			var at := minf(i / FPS, clip.length)
			var turn := _reach(_still[StringName(bone)], _pose(bone, _source_time(word.keys, at)), lerpf(amount[0], amount[1], smoothstep(OPENS, OUT, at)))
			if last.dot(turn) < 0.0:
				turn = -turn
			clip.rotation_track_insert_key(track, at, turn)
			last = turn
	clip.optimize()
	print(out, " salvato ", ResourceSaver.save(clip, out), "  ", clip.length, " s  tracce ", clip.get_track_count())


func _source_time(keys: Array, at: float) -> float:
	for k in keys.size() - 1:
		if at <= keys[k + 1][0]:
			var t := inverse_lerp(keys[k][0], keys[k + 1][0], at)
			return lerpf(keys[k][1], keys[k + 1][1], t)
	return keys[-1][1]


## Dal fermo verso la posa della clip, di `amount`: oltre 1 la supera.
func _reach(still: Quaternion, pose: Quaternion, amount: float) -> Quaternion:
	var turn := (still.inverse() * pose).normalized()
	if turn.w < 0.0:
		turn = -turn
	return still * Quaternion(turn.get_axis().normalized(), turn.get_angle() * amount) if turn.get_angle() > 0.001 else pose


func _pose(bone: String, at: float) -> Quaternion:
	var pose := _turn(bone, at)
	if bone != "Spine":
		return pose
	var lean := _turn("Hips", at) * _turn("Hips", 0.0).inverse()
	var hips: Quaternion = _still[&"Hips"]
	return hips.inverse() * Quaternion.IDENTITY.slerp(lean, HIPS) * hips * pose


func _turn(bone: String, at: float) -> Quaternion:
	var track := _source.find_track(NodePath("%GeneralSkeleton:" + bone), Animation.TYPE_ROTATION_3D)
	return _source.rotation_track_interpolate(track, at) if track >= 0 else _still[StringName(bone)]
