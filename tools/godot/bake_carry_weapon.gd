extends SceneTree
## Cuoce fermo, camminata e corsa di un corpo con un'arma a due mani davanti (BodyProfile.weapon_idle / walk / run): di traverso
## al petto, dal fianco sinistro a sopra la spalla destra, con le due mani sul manico. Parte dalle tre clip del corpo e ne tiene
## gambe, durata e sguardo; calma il busto, dà all'arma il suo peso (ritarda, la testa cede) e chiude le braccia con l'IK, chiave
## per chiave. L'osso B-handProp.R tiene la destra più su di `Grip`: nei colpi ci torna, scorrendo lungo il manico (HaftBlend).
## Posa scelta dall'utente fra tre il 2026-12-25 (docs/character.md → «Armi a due mani davanti al corpo»).
##
## Da rilanciare per ogni corpo nuovo, quando cambiano fermo o passi, o per cambiare i valori qui sotto. Stampa quanto manca al
## manico (deve essere 0) e quanto lavorano polsi, avambracci e gomiti.
##   Godot --headless --path . --script tools/godot/bake_all.gd -- arma_a_due_mani

## Metri dal petto (destra, su, avanti): dove stanno i due pugni.
const FISTS := {
	"idle": [Vector3(0.25, 0.05, 0.32), Vector3(-0.09, -0.25, 0.28)],
	"walk": [Vector3(0.25, 0.07, 0.32), Vector3(-0.10, -0.21, 0.29)],
	"run": [Vector3(0.24, 0.11, 0.33), Vector3(-0.12, -0.15, 0.31)],
}
const RIGHT_AT := 0.36                       ## il pugno destro sul manico: metri sopra `Grip`, verso la testa
const FACE := Vector3(-0.6, 0.6, 0.0)        ## verso dove guarda il piatto della lama
const ELBOWS := {"Right": Vector3(0.9, -0.8, -0.2), "Left": Vector3(-1.0, 0.1, -0.5)}   ## verso dove si piegano
const ELBOW_FREE := 60                       ## gradi di cui può scostarsene per stare più comodo
const SHOULDER_AHEAD := {"Right": 2.0, "Left": 4.0}   ## gradi in avanti
const QUIET := 0.6                           ## quanto resta del movimento del busto a mani libere
const FOREARM := 0.6                         ## quanto della torsione del polso la fa l'avambraccio
## Il peso: le braccia sono una molla smorzata fra il petto e l'arma.
const FIRM := 4.5                            ## Hz: più basso = arma più pesante
const DAMP := 0.8
const GIVE := 0.05                           ## radianti di cui cede la testa per ogni g di spinta
const FOLLOW := 0.7                          ## quanto l'arma segue la torsione del petto

const HANDLE := 0.05                         ## diametro del manico delle armi a due mani, metri
const HANDS := "res://playground/sandbox/anim_candidates/work/humanpack_object_grip_hands.glb"
const FINGERS := ["LeftThumb", "LeftIndex", "LeftMiddle", "LeftRing", "LeftLittle"]
const SIDES := ["Right", "Left"]

var _sk: Skeleton3D
var _body: BodyProfile
var _rest := {}                              ## osso → posa a riposo nello spazio dello scheletro
var _player := AnimationPlayer.new()
var _right := Vector3.ZERO                   ## i due pugni dell'andatura che si cuoce, negli assi dello scheletro
var _left := Vector3.ZERO
var _short := 0.0                            ## metri che mancano a un braccio per arrivare al manico
var _strain := {}


func _init() -> void:
	_bake.call_deferred()


func _bake() -> void:
	var path: String = OS.get_cmdline_user_args()[0]
	_body = load(path)
	var model := _body.scene.instantiate() as Node3D
	root.add_child(model)
	_sk = model.get_node("%GeneralSkeleton")
	for i in _sk.get_bone_count():
		_rest[_sk.get_bone_name(i)] = _sk.get_bone_global_rest(i)
	model.add_child(_player)
	_player.root_node = _player.get_path_to(model)
	_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL   # se no fra una chiave e l'altra avanza da solo
	_player.add_animation_library(&"", AnimationLibrary.new())
	for gait: String in FISTS:
		var source: Animation = _body.get(gait)
		_player.get_animation_library(&"").add_animation(gait, source)
		_right = _axes(FISTS[gait][0])
		_left = _axes(FISTS[gait][1])
		var clip := _cook(source, gait)
		var out := path.get_basename().trim_suffix("_profile") + "_weapon_%s.tres" % gait
		ResourceSaver.save(clip, out)
		_body.set("weapon_" + gait, load(out))
		print("%s  %.2f s  manca al manico %.1f cm  %s" % [out.get_file(), clip.length, _short * 100.0, _strain])
	ResourceSaver.save(_body, path)
	quit()


## Destra, su, avanti → assi dello scheletro, che guarda +Z e ha la sinistra a +X.
func _axes(v: Vector3) -> Vector3:
	return Vector3(-v.x, v.y, v.z)


func _cook(source: Animation, gait: String) -> Animation:
	var count := 32 if source.length < 2.0 else roundi(source.length * 8.0)
	var frames := []
	_player.play(gait)
	for i in count:
		_player.seek(source.length * i / count, true)
		var at := {}
		for bone in ["Hips", "Spine", "Chest", "Neck", "Head"]:
			at[bone] = _sk.get_bone_global_pose(_sk.find_bone(bone)).orthonormalized()
		frames.append(at)
	var spine := _mean(frames, "Spine")
	var chest := _mean(frames, "Chest")
	for i in count:
		frames[i] = _torso(frames[i], spine, chest)
	var sway := _swing(frames, source.length)
	var held := {}
	for side: String in SIDES:
		held[side] = _comfortable(frames[0], _weapon(frames[0], sway[0]), side)
	_short = 0.0
	var keys := {}
	for i in count + 1:
		var pose: Dictionary = frames[i % count].duplicate()
		var weapon := _weapon(pose, sway[i % count])
		for side: String in SIDES:
			_arm(pose, side, weapon, held[side])
		var prop: Transform3D = (pose.RightHand as Transform3D).affine_inverse() * weapon * _body.hand_socket().affine_inverse()
		_key(keys, "B-handProp.R", prop.basis.get_rotation_quaternion())
		keys.get_or_add("slide", []).append(prop.origin / _sk.motion_scale / _body.hand_scale)   # in gioco: motion_scale e for_body
		for bone: String in pose:
			if bone != "Hips":
				var up := _sk.get_bone_name(_sk.get_bone_parent(_sk.find_bone(bone)))
				_key(keys, bone, ((pose[up].basis as Basis).inverse() * pose[bone].basis).get_rotation_quaternion())
	return _clip(source, keys, count)


func _key(keys: Dictionary, bone: String, turn: Quaternion) -> void:
	var list: Array = keys.get_or_add(bone, [])
	list.append(turn if list.is_empty() or turn.dot(list[-1]) > 0.0 else -turn)


func _mean(frames: Array, bone: String) -> Quaternion:
	var sum := Vector4.ZERO
	for at: Dictionary in frames:
		var q: Quaternion = at[bone].basis.get_rotation_quaternion()
		var v := Vector4(q.x, q.y, q.z, q.w)
		sum += v if v.dot(sum) >= 0.0 else -v
	sum = sum.normalized()
	return Quaternion(sum.x, sum.y, sum.z, sum.w)


## Busto più calmo di quello a mani libere; collo e testa guardano dove guardavano, le spalle stanno appena avanti.
func _torso(at: Dictionary, spine: Quaternion, chest: Quaternion) -> Dictionary:
	var out := {Hips = at.Hips}
	out.Spine = _on(out, "Hips", "Spine", Basis(spine.slerp(at.Spine.basis.get_rotation_quaternion(), QUIET)))
	out.Chest = _on(out, "Spine", "Chest", Basis(chest.slerp(at.Chest.basis.get_rotation_quaternion(), QUIET)))
	out.Neck = _on(out, "Chest", "Neck", at.Neck.basis)
	out.Head = _on(out, "Neck", "Head", at.Head.basis)
	for side: String in SIDES:
		var bone := side + "Shoulder"
		var ahead := Basis(Vector3.UP, deg_to_rad(SHOULDER_AHEAD[side]) * (1.0 if side == "Right" else -1.0))
		out[bone] = _on(out, "Chest", bone, out.Chest.basis * ahead * _rest.Chest.basis.inverse() * _rest[bone].basis)
	return out


## L'osso attaccato al padre dov'è a riposo, girato come `turn` (spazio dello scheletro).
func _on(pose: Dictionary, parent: String, bone: String, turn: Basis) -> Transform3D:
	return Transform3D(turn.orthonormalized(), pose[parent] * ((_rest[parent] as Transform3D).affine_inverse() * _rest[bone].origin))


## L'arma nello spazio del suo Grip (+Y verso la testa, +X lato che colpisce): nella posa scelta, col suo peso.
func _weapon(pose: Dictionary, sway: Dictionary) -> Transform3D:
	var haft := (_right - _left).normalized()
	var face := _axes(FACE)
	var edge := haft.cross((face - haft * face.dot(haft)).normalized())
	if edge.z < 0.0:
		edge = -edge
	# la testa pesa: cede verso il basso facendo perno a metà fra le due mani
	var frame := Transform3D(sway.basis, Vector3(pose.Chest.origin.x, sway.height, pose.Chest.origin.z))
	var middle := (_right + _left) / 2.0
	var dip := Basis(haft.cross(Vector3.UP).normalized(), sway.dip)
	var turn := frame.basis * dip * Basis(edge, haft, edge.cross(haft))
	return Transform3D(turn, frame * (middle + dip * (_right - middle)) - turn.y * RIGHT_AT)


## Il peso dell'arma, chiave per chiave: imbardata e altezza inseguono quelle del petto, la testa cede quando le mani spingono in
## su. Si fa girare finché il giro si ripete uguale.
func _swing(frames: Array, seconds: float) -> Array[Dictionary]:
	var n := frames.size()
	var firm := TAU * FIRM
	var mean := _mean(frames, "Chest")
	var yaw := PackedFloat64Array()
	var height := PackedFloat64Array()
	var level := 0.0
	for at: Dictionary in frames:
		var off: Quaternion = at.Chest.basis.get_rotation_quaternion() * mean.inverse()
		yaw.append(FOLLOW * 2.0 * atan2(off.y * signf(off.w), absf(off.w)))
		height.append(at.Chest.origin.y)
		level += at.Chest.origin.y / n
	var out: Array[Dictionary] = []
	var at := Vector3.ZERO                   # imbardata, altezza, testa che cede
	var speed := Vector3.ZERO
	var fine := 24
	var dt := seconds / (n * fine)
	var laps := ceili(6.0 / seconds) + 2
	for lap in laps:
		for i in n:
			if lap == laps - 1:
				out.append({basis = Basis(Vector3.UP, at.x) * Basis(mean), height = level + at.y, dip = at.z})
			var next := (i + 1) % n
			var pull := Vector2(yaw[next] - yaw[i], height[next] - height[i]) / (dt * fine)
			for k in fine:
				var u := float(k) / fine
				var push := Vector3.ZERO
				push.x = firm * firm * (lerpf(yaw[i], yaw[next], u) - at.x) + 2.0 * DAMP * firm * (pull.x - speed.x)
				push.y = firm * firm * (lerpf(height[i], height[next], u) - level - at.y) + 2.0 * DAMP * firm * (pull.y - speed.y)
				push.z = -firm * firm * (at.z + GIVE * push.y / 9.81) - 2.0 * DAMP * firm * speed.z
				speed += push * dt
				at += speed * dt
	return out


## Quanto girare la mano attorno al manico e quanto scostare il gomito perché polso e avambraccio stiano più comodi possibile,
## uguali per tutto il giro: [mano, gomito] in radianti.
func _comfortable(pose: Dictionary, weapon: Transform3D, side: String) -> Array:
	var best := []
	var least := INF
	for elbow in range(-ELBOW_FREE, ELBOW_FREE + 1, 5):
		for hand in range(-180, 180, 4):
			var held := [deg_to_rad(hand), deg_to_rad(elbow)]
			var effort := _arm(pose.duplicate(), side, weapon, held) + pow(elbow / 45.0, 2.0)
			if effort < least:
				least = effort
				best = held
	return best


## Chiude un braccio sul manico: mette le ossa in `pose` e restituisce la fatica del polso.
func _arm(pose: Dictionary, side: String, weapon: Transform3D, held: Array) -> float:
	var s := -1.0 if side == "Right" else 1.0
	# il pugno: per la destra l'osso B-handProp.R, per la sinistra il suo specchio; lo spessore del manico allontana l'asse dal palmo
	var prop := Transform3D(Basis(Vector3(0, s, 0), Vector3(-s, 0, 0), Vector3(0, 0, 1)),
			Vector3(-s * 0.00482, 0.08904, 0.0228) * _sk.motion_scale * _body.hand_scale)
	var grip := prop * Transform3D(_body.hand_socket().basis, Vector3(0, 0, (HANDLE - _body.grip_closed_diameter) / 2.0))
	var along := RIGHT_AT if side == "Right" else RIGHT_AT - _right.distance_to(_left)
	var hand := weapon * Transform3D(Basis(Vector3.UP, held[0]), Vector3(0, along, 0)) * grip.affine_inverse()
	hand.basis = hand.basis.orthonormalized()
	var from: Vector3 = pose[side + "Shoulder"] * ((_rest[side + "Shoulder"] as Transform3D).affine_inverse() * _rest[side + "UpperArm"].origin)
	var upper0: Vector3 = _rest[side + "LowerArm"].origin - _rest[side + "UpperArm"].origin
	var fore0: Vector3 = _rest[side + "Hand"].origin - _rest[side + "LowerArm"].origin
	var to := hand.origin - from
	var far := minf(to.length(), (upper0.length() + fore0.length()) * 0.995)
	_short = maxf(_short, to.length() - far)
	to = to.normalized()
	var bend := acos(clampf((upper0.length_squared() + far * far - fore0.length_squared()) / (2.0 * upper0.length() * far), -1.0, 1.0))
	var pole: Vector3 = pose.Chest.basis * _axes(ELBOWS[side])
	pole = (pole - to * pole.dot(to)).normalized().rotated(to, held[1])
	var upper := (to * cos(bend) + pole * sin(bend)).normalized()
	var elbow := from + upper * upper0.length()
	var wrist := from + to * far
	var fore := (wrist - elbow).normalized()
	var hinge := upper.cross(fore).normalized()
	pose[side + "UpperArm"] = Transform3D(_aim(upper0, upper, hinge.cross(upper)) * _rest[side + "UpperArm"].basis, from)
	var neutral := _aim(fore0, fore, hinge.cross(fore))
	var bent := (hand.basis * (neutral * (_rest[side + "Hand"].basis as Basis)).inverse()).get_rotation_quaternion()
	var twist := wrapf(2.0 * atan2(Vector3(bent.x, bent.y, bent.z).dot(fore), bent.w), -PI, PI)
	pose[side + "LowerArm"] = Transform3D(Basis(fore, twist * FOREARM) * neutral * _rest[side + "LowerArm"].basis, elbow)
	pose[side + "Hand"] = Transform3D(hand.basis, wrist)
	# gradi: polso verso palmo o dorso (corsa umana ±70), verso pollice o mignolo (20–35), avambraccio (±85; 0 = pollice in su a
	# gomito piegato)
	var f := hand.basis.inverse() * fore
	var flex := rad_to_deg(atan2(f.z, f.y))
	var aside := rad_to_deg(atan2(f.x * -s, f.y))
	var spin := rad_to_deg(-s * twist)
	_strain[side] = "polso %d/%d, avambraccio %d, gomito %d" % [roundi(flex), roundi(aside), roundi(spin), roundi(rad_to_deg(PI - upper.angle_to(fore)))]
	return pow(flex / 45.0, 2.0) + pow(aside / 25.0, 2.0) + pow(spin / 75.0, 2.0) + pow(maxf(0.0, absf(spin) - 80.0) / 10.0, 2.0) \
			+ pow(maxf(0.0, absf(aside) - 25.0) / 8.0, 2.0)


## Porta un osso da com'è a riposo (lungo `from`) a stare lungo `to`, con `front` dove a riposo guarda avanti.
func _aim(from: Vector3, to: Vector3, front: Vector3) -> Basis:
	return _frame(to, front) * _frame(from, Vector3.BACK).inverse()


func _frame(along: Vector3, ahead: Vector3) -> Basis:
	var y := along.normalized()
	var z := (ahead - y * ahead.dot(y)).normalized()
	return Basis(y.cross(z), y, z)


## La clip di partenza con dentro busto, braccia, arma e (`closed_left`) dita della sinistra chiuse sul manico; il resto com'era.
func _clip(source: Animation, keys: Dictionary, count: int, closed_left := true) -> Animation:
	var clip := Animation.new()
	clip.length = source.length
	clip.loop_mode = source.loop_mode
	for track in source.get_track_count():
		var bone := source.track_get_path(track).get_concatenated_subnames()
		if keys.has(bone) or closed_left and FINGERS.any(func(finger: String) -> bool: return bone.begins_with(finger)):
			continue
		var to := _track(clip, bone, source.track_get_type(track))
		for k in source.track_get_key_count(track):
			clip.track_insert_key(to, source.track_get_key_time(track, k), source.track_get_key_value(track, k))
	var hands := load(HANDS) as AnimationLibrary if closed_left else null
	var closed := hands.get_animation(hands.get_animation_list()[0]) if closed_left else null
	var curl := clampf(inverse_lerp(_body.grip_open_diameter, _body.grip_closed_diameter, HANDLE), 0.0, 1.0)
	for track in closed.get_track_count() if closed_left else 0:
		var bone := closed.track_get_path(track).get_concatenated_subnames()
		if closed.track_get_type(track) == Animation.TYPE_ROTATION_3D and FINGERS.any(func(finger: String) -> bool: return bone.begins_with(finger)):
			var loose := _body.idle.find_track(closed.track_get_path(track), Animation.TYPE_ROTATION_3D)
			var open: Quaternion = _body.idle.track_get_key_value(loose, 0) if loose >= 0 else _sk.get_bone_rest(_sk.find_bone(bone)).basis.get_rotation_quaternion()
			clip.rotation_track_insert_key(_track(clip, bone, Animation.TYPE_ROTATION_3D), 0.0, open.slerp(closed.track_get_key_value(track, 0), curl))
	for bone: String in keys:
		var to := _track(clip, "B-handProp.R", Animation.TYPE_POSITION_3D) if bone == "slide" else _track(clip, bone, Animation.TYPE_ROTATION_3D)
		for k in keys[bone].size():
			clip.track_insert_key(to, clip.length * k / count, keys[bone][k])
	return clip


func _track(clip: Animation, bone: String, type: Animation.TrackType) -> int:
	var track := clip.add_track(type)
	clip.track_set_path(track, NodePath("%GeneralSkeleton:" + bone))
	return track
