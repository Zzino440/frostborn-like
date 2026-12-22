extends SceneTree
## Cuoce i due gesti che si fanno camminando, solo busto, testa e braccio sinistro (le gambe restano della locomozione, l'arma
## resta nella destra): il canto (mano aperta che si stende in avanti), da UAL1 (CC0), e il boccone (mano alla bocca), con la
## posa calcolata sullo scheletro del corpo: nessuna clip dei pacchetti porta la sinistra al viso.
## Lancia: Godot --headless --path . --script tools/godot/bake_gestures.gd
const SRC := "res://assets/third_party/quaternius/universal_animation_library/ual1_standard.glb"
const TRUNK := ["Spine", "Chest", "UpperChest", "Neck", "Head"]
const ARM := ["Shoulder", "UpperArm", "LowerArm", "Hand", "ThumbMetacarpal", "ThumbProximal", "ThumbDistal",
	"IndexProximal", "IndexIntermediate", "IndexDistal", "MiddleProximal", "MiddleIntermediate", "MiddleDistal",
	"RingProximal", "RingIntermediate", "RingDistal", "LittleProximal", "LittleIntermediate", "LittleDistal"]
const FPS := 30.0
const PROFILE := "res://assets/characters/human/body/char_body_base_male_profile.tres"
# Boccone. Misure in metri sullo scheletro a riposo, che guarda +z con la sinistra a +x.
const MOUTH := Vector3(0.0, 1.646, 0.141)             ## le labbra (profilo di body_head v10, prima di BodyProfile.head_scale)
const MORSEL := Vector3(0.01, 0.028, 0.030)           ## dov'è il boccone rispetto alle labbra, nello spazio della testa
const ELBOW := Vector3(1.0, -0.6, 0.3)                ## verso dove punta il gomito: in fuori e in basso, si legge anche dall'alto
const FINGERS := Vector3(-0.85, 0.42, -0.3)           ## verso dove vanno le dita: alla bocca, da sotto e da sinistra
const THUMB_UP := Vector3(0.0, 1.0, 0.25)             ## lato del pollice in alto: il palmo guarda il viso
## Gradi oltre il fermo: il busto si piega appena, la testa scende a prendere il boccone.
const NOD := {"Chest": 4.0, "Neck": 7.0, "Head": 11.0}
## Dita raccolte attorno al boccone, gradi di chiusura per falange dall'indice al mignolo.
const CURL := {"Index": [48.0, 50.0, 25.0], "Middle": [55.0, 55.0, 30.0], "Ring": [66.0, 65.0, 35.0], "Little": [74.0, 70.0, 40.0]}
## Secondi: la mano sale, aspetta la testa che scende (morso pieno a impact_time, 0,5) e torna giù. Il ritorno finisce oltre la
## clip apposta: sommato alla dissolvenza (fade_out) dura quanto la salita invece di scattare.
const HAND_KEYS := [0.0, 0.36, 0.54, 0.95]
const NOD_KEYS := [0.22, 0.47, 0.54, 0.95]

var _library: AnimationLibrary


func _initialize() -> void:
	_library = load(SRC)
	# Canto: la mano si raccoglie al petto, poi si stende. [secondo nella clip, clip di partenza, secondo di partenza]
	_bake("res://game/player/galdr_cast.tres", 0.75, [[0.0, &"Spell_Simple_Enter", 0.05], [0.26, &"Spell_Simple_Enter", 0.5],
			[0.30, &"Spell_Simple_Shoot", 0.0], [0.42, &"Spell_Simple_Shoot", 0.12], [0.75, &"Spell_Simple_Shoot", 0.45]])
	_bake_bite("res://game/player/eat_bite.tres", 0.9)
	quit()


func _bake(out: String, seconds: float, keys: Array) -> void:
	var clip := Animation.new()
	clip.length = seconds
	clip.step = 1.0 / FPS
	for bone: String in TRUNK + ARM.map(func(part: String) -> String: return "Left" + part):
		var path := NodePath("%GeneralSkeleton:" + bone)
		var track := -1
		for i in roundi(seconds * FPS) + 1:
			var at := minf(i / FPS, seconds)
			var turn: Variant = _sample(keys, at, path)
			if turn == null:
				break
			if track < 0:
				track = clip.add_track(Animation.TYPE_ROTATION_3D)
				clip.track_set_path(track, path)
			clip.rotation_track_insert_key(track, at, turn)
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


## Il boccone: dal fermo del corpo alla posa col boccone fra le labbra e ritorno. La colonna bassa resta della locomozione.
func _bake_bite(out: String, seconds: float) -> void:
	var body := load(PROFILE) as BodyProfile
	var scene := body.scene.instantiate()
	root.add_child(scene)
	var skeleton: Skeleton3D = scene.find_children("*", "Skeleton3D")[0]
	for track in body.idle.get_track_count():
		var bone := skeleton.find_bone(body.idle.track_get_path(track).get_concatenated_subnames())
		if bone >= 0 and body.idle.track_get_type(track) == Animation.TYPE_ROTATION_3D:
			skeleton.set_bone_pose_rotation(bone, body.idle.rotation_track_interpolate(track, 0.0))
	var bones: Array = NOD.keys() + ARM.map(func(part: String) -> String: return "Left" + part)
	bones = bones.filter(func(bone: String) -> bool: return skeleton.find_bone(bone) >= 0)
	var still := _turns(skeleton, bones)
	_pose_bite(skeleton, body.head_scale)
	var bite := _turns(skeleton, bones)
	var clip := Animation.new()
	clip.length = seconds
	clip.step = 1.0 / FPS
	for bone: String in bones:
		var track := clip.add_track(Animation.TYPE_ROTATION_3D)
		clip.track_set_path(track, NodePath("%GeneralSkeleton:" + bone))
		for i in roundi(seconds * FPS) + 1:
			var at := minf(i / FPS, seconds)
			var keys: Array = NOD_KEYS if NOD.has(bone) else HAND_KEYS
			var amount := smoothstep(keys[0], keys[1], at) * (1.0 - smoothstep(keys[2], keys[3], at))
			clip.rotation_track_insert_key(track, at, (still[bone] as Quaternion).slerp(bite[bone], amount))
	clip.optimize()
	print(out, " salvato ", ResourceSaver.save(clip, out), " tracce ", clip.get_track_count())
	scene.free()


func _turns(skeleton: Skeleton3D, bones: Array) -> Dictionary:
	var turns := {}
	for bone: String in bones:
		turns[bone] = skeleton.get_bone_pose_rotation(skeleton.find_bone(bone))
	return turns


## Testa giù e boccone fra pollice e indice davanti alle labbra: il polso si ricava dal boccone, spalla e gomito dal polso.
func _pose_bite(skeleton: Skeleton3D, head_scale: float) -> void:
	for bone: String in NOD:
		var id := skeleton.find_bone(bone)
		skeleton.set_bone_pose_rotation(id, skeleton.get_bone_pose_rotation(id) * Quaternion(Vector3.RIGHT, deg_to_rad(NOD[bone])))
	for finger: String in CURL:
		for i in 3:
			_bend(skeleton, "Left" + finger + ["Proximal", "Intermediate", "Distal"][i], Vector3.RIGHT, CURL[finger][i])
	var head := skeleton.find_bone("Head")
	var morsel := _global(skeleton, head) * (skeleton.get_bone_global_rest(head).affine_inverse() * MOUTH * head_scale + MORSEL)
	var hand := skeleton.find_bone("LeftHand")
	var held := _global(skeleton, hand).affine_inverse() * (_tip(skeleton, "LeftIndexDistal").lerp(_tip(skeleton, "LeftThumbDistal"), 0.5))
	var y := FINGERS.normalized()
	var x := -(THUMB_UP - y * THUMB_UP.dot(y)).normalized()
	var grasp := Basis(x, y, x.cross(y))
	var wrist := morsel - grasp * held
	# Due ossa: il gomito sta sul cerchio attorno alla linea spalla-polso, dalla parte di ELBOW.
	var upper := skeleton.find_bone("LeftUpperArm")
	var lower := skeleton.find_bone("LeftLowerArm")
	var shoulder := _global(skeleton, upper).origin
	var a := skeleton.get_bone_rest(lower).origin.length()
	var b := skeleton.get_bone_rest(hand).origin.length()
	var reach := shoulder.direction_to(wrist)
	var far := minf(shoulder.distance_to(wrist), (a + b) * 0.99)
	var along := (a * a - b * b + far * far) / (2.0 * far)
	var elbow := shoulder + reach * along + (ELBOW - reach * ELBOW.dot(reach)).normalized() * sqrt(a * a - along * along)
	var up := shoulder.direction_to(elbow)
	var fore := elbow.direction_to(wrist)
	var hinge := up.cross(fore).normalized()          # asse del gomito: Z dell'omero, X dell'avambraccio
	_turn_global(skeleton, upper, Basis(up.cross(hinge), up, hinge))
	var forearm := Basis(hinge, fore, hinge.cross(fore))
	# La torsione del polso la fa per due terzi l'avambraccio, come in un braccio vero.
	var twist := (skeleton.get_bone_rest(hand).basis.inverse() * forearm.inverse() * grasp).get_rotation_quaternion()
	var angle := wrapf(2.0 * atan2(twist.y, twist.w), -PI, PI)
	_turn_global(skeleton, lower, forearm * Basis(Vector3.UP, angle * 0.67))
	_turn_global(skeleton, hand, grasp)
	print("boccone: gomito ", rad_to_deg(up.angle_to(fore)), "°, torsione ", rad_to_deg(angle), "°, polso piegato ",
			rad_to_deg(fore.angle_to(y)), "°, spalla-polso ", shoulder.distance_to(wrist), " m, gomito in ", elbow, ", polso in ", wrist, ", bocca ", morsel)


func _bend(skeleton: Skeleton3D, bone: String, axis: Vector3, degrees: float) -> void:
	var id := skeleton.find_bone(bone)
	skeleton.set_bone_pose_rotation(id, skeleton.get_bone_rest(id).basis.get_rotation_quaternion() * Quaternion(axis, deg_to_rad(degrees)))


func _tip(skeleton: Skeleton3D, bone: String) -> Vector3:
	return _global(skeleton, skeleton.find_bone(bone)) * Vector3(0.0, 0.022, 0.0)


func _turn_global(skeleton: Skeleton3D, bone: int, basis: Basis) -> void:
	var parent := _global(skeleton, skeleton.get_bone_parent(bone)).basis
	skeleton.set_bone_pose_rotation(bone, (parent.inverse() * basis).get_rotation_quaternion())


## La posa globale composta osso per osso: qui, senza fotogrammi, get_bone_global_pose resta ferma alla prima lettura.
func _global(skeleton: Skeleton3D, bone: int) -> Transform3D:
	var parent := skeleton.get_bone_parent(bone)
	return (_global(skeleton, parent) if parent >= 0 else Transform3D.IDENTITY) * skeleton.get_bone_pose(bone)
