class_name HaftBlend
extends SkeletonModifier3D
## Raccordo dei gesti con un'arma a due mani. Quando un gesto comincia o si lascia, gambe e bacino li porta l'AnimationTree; busto
## e braccia vanno qui dalla posa mostrata a quella nuova, nel tempo che ci mette un'arma pesante. La sinistra ci va seguendo il
## manico (l'arma è agganciata alla destra), non il corpo: così non se ne stacca. Pose e gesti restano cotti
## (tools/godot/bake_carry_weapon.gd): questo si accende solo in quei decimi di secondo, spento non costa niente.

## Busto e braccia; il primo si tiene nello spazio dello scheletro, o il bacino che si raddrizza prima se lo porterebbe dietro.
const BONES := [&"Spine", &"Chest", &"Neck", &"Head", &"RightShoulder", &"RightUpperArm", &"RightLowerArm", &"RightHand",
	&"B-handProp.R", &"LeftShoulder", &"LeftUpperArm", &"LeftLowerArm", &"LeftHand"]
const PROP := 8                            ## in BONES: l'osso dell'arma
const LET_GO := 0.12                       ## metri di cui la sinistra lascia il manico quando deve passare oltre la destra
## Il manico passa davanti a cosce e pancia, non dentro (_off_body): da quale osso a quale, e a quanti metri dalla linea fra i due,
## vestiti e mezzo manico compresi.
const BODY := [[&"LeftUpperLeg", &"LeftLowerLeg"], [&"RightUpperLeg", &"RightLowerLeg"], [&"Hips", &"Chest"]]
const CLEAR := 0.17
const BUTT := 0.3                          ## metri di manico sotto `Grip`


class Pose:
	var turns: Array[Quaternion] = []
	var slide := Vector3.ZERO              ## dove sta l'arma nella mano destra, che scorre lungo il manico
	var hold := Transform3D.IDENTITY       ## la mano sinistra, nello spazio dell'arma (+Y lungo il manico, verso la testa)
	var under := 0.0                       ## quanto la sinistra sta sotto la destra lungo il manico, m (negativo = sopra)

	## Metri fra il polso sinistro e il manico (0,1 quando lo tiene).
	func off() -> float:
		return Vector2(hold.origin.x, hold.origin.z).length()


var _ids: Array[int] = []
var _from: Pose
var _shown: Pose
var _passed := 0.0
var _seconds := 0.0
var _new_weapon := false
var _clip: Animation                       ## il colpo che si sta lasciando: sotto va avanti, così l'arma non si ferma di botto
var _clip_at := 0.0
var _tracks: Array[int] = []               ## le sue tracce di BONES, poi quella del bacino
var _seen := false                         ## il corpo si è già mostrato: prima non c'è una posa da cui partire


func _ready() -> void:
	active = false
	for bone: StringName in BONES:
		_ids.append(get_skeleton().find_bone(bone))


## Tiene la posa mostrata adesso e la lascia andare in `seconds`. `new_weapon` = in mano è appena cambiato qualcosa: è già al suo
## posto, ci vanno solo le braccia.
func catch_pose(seconds: float, new_weapon := false) -> void:
	if not _seen:
		return
	if not active:
		_from = _read()
	elif _passed > 0.0:                    # se no si parte di nuovo dalla stessa: non se n'è ancora mostrata un'altra
		_from = _shown
	_passed = 0.0
	_seconds = seconds
	_new_weapon = new_weapon
	_clip = null
	active = true


## Lascia un colpo che in questo fotogramma sarebbe al secondo `at` di `clip`.
func leave(clip: Animation, at: float, seconds: float) -> void:
	catch_pose(seconds)
	_clip = clip
	_clip_at = at
	_tracks.clear()
	for bone: StringName in BONES + [&"Hips"]:
		_tracks.append(clip.find_track(NodePath("%GeneralSkeleton:" + bone), Animation.TYPE_ROTATION_3D))


func _process_modification_with_delta(delta: float) -> void:
	_passed += delta
	if _clip:
		for i in _ids.size():
			if _tracks[i] >= 0:
				_from.turns[i] = _clip.rotation_track_interpolate(_tracks[i], _clip_at)
		_from.turns[0] = _clip.rotation_track_interpolate(_tracks[-1], _clip_at) * _from.turns[0]
		_clip_at = minf(_clip_at + delta, _clip.length)
	_show_between(smoothstep(0.0, 1.0, _passed / _seconds))


## Si spegne qui e non mentre lo scheletro si aggiorna: lì salterebbe un fotogramma (PoseBlend).
func _process(_delta: float) -> void:
	_seen = true
	if active and _passed >= _seconds:
		active = false


## Mette lo scheletro fra la posa tenuta e quella che ha adesso (`share` 0–1).
func _show_between(share: float) -> void:
	var bones := get_skeleton()
	var now := _read()
	var hips := bones.get_bone_global_pose(bones.get_bone_parent(_ids[0])).basis.get_rotation_quaternion()
	for i in _ids.size():
		if i != PROP or not _new_weapon:
			var turn := _from.turns[i].slerp(now.turns[i], share)
			bones.set_bone_pose_rotation(_ids[i], hips.inverse() * turn if i == 0 else turn)
	if not _new_weapon:
		bones.set_bone_pose_position(_ids[PROP], _from.slide.lerp(now.slide, share))
		var push := _off_body(bones) * smoothstep(0.0, 0.3, minf(share, 1.0 - share))
		reach(bones, _ids[5], _ids[6], _ids[7], bones.get_bone_global_pose(_ids[7]).translated(push))
		var hold := _from.hold.interpolate_with(now.hold, share)
		if _from.under * now.under < 0.0:
			hold.origin += Vector3(hold.origin.x, 0.0, hold.origin.z).normalized() * LET_GO * 4.0 * share * (1.0 - share)
		var alone := smoothstep(0.25, 0.45, maxf(_from.off(), now.off()))   # se non tiene il manico va o torna per conto suo
		reach(bones, _ids[10], _ids[11], _ids[12],
				(bones.get_bone_global_pose(_ids[PROP]) * hold).interpolate_with(bones.get_bone_global_pose(_ids[12]), alone))
	_shown = _read()


## Di quanto spostare l'arma, com'è adesso, perché il manico non tagli il corpo.
func _off_body(bones: Skeleton3D) -> Vector3:
	var weapon := bones.get_bone_global_pose(_ids[PROP])
	var push := Vector3.ZERO
	for part: Array in BODY:
		var from := bones.get_bone_global_pose(bones.find_bone(part[0])).origin
		var to := bones.get_bone_global_pose(bones.find_bone(part[1])).origin
		var near := Geometry3D.get_closest_points_between_segments(weapon * Vector3(0.0, -BUTT, 0.0) + push, weapon * Vector3(0.0, BUTT, 0.0) + push, from, to)
		var off := near[0] - near[1]
		if off.length() >= CLEAR:
			continue
		var ahead := (Vector3.BACK + Vector3.UP).slide((to - from).normalized()).normalized()   # davanti, o sopra se la coscia è alzata
		var out := off - ahead * minf(2.0 * off.dot(ahead), 0.0)
		push += out.normalized() * CLEAR - off
	return push


func _read() -> Pose:
	var bones := get_skeleton()
	var pose := Pose.new()
	for i in _ids.size():
		pose.turns.append(bones.get_bone_global_pose(_ids[i]).basis.get_rotation_quaternion() if i == 0 else bones.get_bone_pose_rotation(_ids[i]))
	pose.slide = bones.get_bone_pose_position(_ids[PROP])
	var weapon := bones.get_bone_global_pose(_ids[PROP]).affine_inverse()
	pose.hold = weapon * bones.get_bone_global_pose(_ids[12])
	pose.under = (weapon * bones.get_bone_global_pose(_ids[7]).origin).y - pose.hold.origin.y
	return pose


## Porta una mano in `hand` (spazio dello scheletro): il gomito si apre o si chiude quanto serve, poi il braccio gira tutto insieme
## attorno alla spalla. Il giro della mano lo prende l'avambraccio, non il polso. Serve anche alle cotture (bake_attack_clip.gd).
static func reach(bones: Skeleton3D, upper_id: int, lower_id: int, hand_id: int, hand: Transform3D) -> void:
	var upper := bones.get_bone_global_pose(upper_id)
	var lower := bones.get_bone_global_pose(lower_id)
	var elbow := lower.origin - upper.origin
	var fore := bones.get_bone_global_pose(hand_id).origin - lower.origin
	var to := hand.origin - upper.origin
	var far := clampf(to.length(), absf(elbow.length() - fore.length()) * 1.001, (elbow.length() + fore.length()) * 0.999)
	var bent := acos((far * far - elbow.length_squared() - fore.length_squared()) / (2.0 * elbow.length() * fore.length()))
	var fold := Quaternion(elbow.cross(fore).normalized(), bent - elbow.angle_to(fore))
	fore = fold * fore
	var swing := Quaternion((elbow + fore).normalized(), to.normalized())
	var wrist := bones.get_bone_pose_rotation(hand_id)
	upper.basis = Basis(swing) * upper.basis
	lower = Transform3D(Basis(swing * fold) * lower.basis, upper.origin + swing * elbow)
	var spin := lower.basis.get_rotation_quaternion().inverse() * hand.basis.get_rotation_quaternion() * wrist.inverse()
	var along := (lower.basis.inverse() * (swing * fore)).normalized()   # l'osso non punta proprio al polso
	var turn := along * along.dot(Vector3(spin.x, spin.y, spin.z))
	lower.basis *= Basis(Quaternion(turn.x, turn.y, turn.z, spin.w).normalized())
	bones.set_bone_global_pose(upper_id, upper)
	bones.set_bone_global_pose(lower_id, lower)
	bones.set_bone_global_pose(hand_id, Transform3D(hand.basis, lower.origin + swing * fore))
