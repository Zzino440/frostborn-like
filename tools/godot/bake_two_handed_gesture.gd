extends "res://tools/godot/bake_carry_weapon.gd"
## Cuoce un gesto che è di tutte le armi (capriola, raccolta) per chi ha in mano un'arma a due mani (ActionData.two_handed): gambe,
## busto, durata e tempi restano quelli della clip di partenza, l'arma va dove dice GESTURES e le braccia la seguono. Le mani stanno
## sul manico dove le tiene la posa (bake_carry_weapon.gd): entrando e uscendo non scorrono.
##   Godot --headless --path . --script tools/godot/bake_all.gd -- capriola_due_mani raccolta_due_mani

## `left` = anche la sinistra tiene il manico, se no fa quello che fa nella clip. `keys` = secondo, rispetto a cosa (petto o terra),
## pugno destro (destra, su, avanti, in metri), verso della testa dell'arma e verso del piatto della lama; in mezzo si passa piano.
## In più, se serve: di quanti radianti il fondo del manico gira in avanti a metà strada verso quella chiave, per passare davanti al
## ginocchio e non dentro.
const GESTURES := {
	# di traverso davanti al petto: rotolando non tocca terra e non passa nella testa
	"dodge_roll": {left = true, keys = [
		[0.0, "petto", Vector3(0.24, 0.2, 0.3), Vector3(1.0, 0.1, 0.0), Vector3(0.0, 0.0, 1.0)],
	]},
	# piantata accanto al piede destro: ci si appoggia mentre la sinistra raccoglie
	"pickup_loot_left": {left = false, keys = [
		[0.0, "petto", Vector3(0.25, 0.05, 0.32), Vector3(0.75, 0.66, 0.09), Vector3(-0.6, 0.6, 0.0)],
		[0.38, "terra", Vector3(0.44, 0.66, 0.66), Vector3(0.0, 1.0, 0.0), Vector3(-1.0, 0.0, 0.0), 0.5],
		[0.53, "terra", Vector3(0.44, 0.66, 0.66), Vector3(0.0, 1.0, 0.0), Vector3(-1.0, 0.0, 0.0)],
		[0.9, "petto", Vector3(0.25, 0.05, 0.32), Vector3(0.75, 0.66, 0.09), Vector3(-0.6, 0.6, 0.0)],
	]},
}


func _bake() -> void:
	var args := OS.get_cmdline_user_args()
	_body = load(args[0])
	var model := _body.scene.instantiate() as Node3D
	root.add_child(model)
	_sk = model.get_node("%GeneralSkeleton")
	for i in _sk.get_bone_count():
		_rest[_sk.get_bone_name(i)] = _sk.get_bone_global_rest(i)
	model.add_child(_player)
	_player.root_node = _player.get_path_to(model)
	_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_player.add_animation_library(&"", AnimationLibrary.new())
	_right = _axes(FISTS.idle[0])
	_left = _axes(FISTS.idle[1])
	var source: Animation = load(args[1])
	_player.get_animation_library(&"").add_animation(&"clip", source)
	_player.play(&"clip")
	ResourceSaver.save(_gesture(source, GESTURES[args[1].get_file().get_basename()]), args[2])
	quit()


func _gesture(source: Animation, gesture: Dictionary) -> Animation:
	var sides := SIDES if gesture.left else ["Right"]
	var held := []                           # per ogni chiave di GESTURES, come sta ogni mano sul manico
	for key: Array in gesture.keys:
		var pose := _pose_at(key[0])
		var hands := {}
		for side: String in sides:
			hands[side] = _comfortable(pose, _laid(pose, key), side)
			_short = 0.0
			_arm(pose, side, _laid(pose, key), hands[side])
			print("%.2f  %s: %s, manca al manico %.1f cm" % [key[0], side, _strain[side], _short * 100.0])
		held.append(hands)
	_short = 0.0
	var keys := {}
	# uscendo dal gesto HaftBlend legge dalla clip tutte le sue ossa: quelle che lì non ci sono entrano com'erano
	var missing := HaftBlend.BONES.filter(func(bone: StringName) -> bool:
		return source.find_track(NodePath("%GeneralSkeleton:" + bone), Animation.TYPE_ROTATION_3D) < 0 and bone != &"B-handProp.R" \
				and not sides.any(func(side: String) -> bool: return str(bone).begins_with(side) and not str(bone).ends_with("Shoulder")))
	var count := roundi(source.length * 60.0)
	for i in count + 1:
		var time := source.length * i / count
		var pose := _pose_at(time)
		var next := 0
		while next < gesture.keys.size() - 1 and gesture.keys[next][0] < time:
			next += 1
		var last := maxi(next - 1, 0)
		var share := smoothstep(gesture.keys[last][0], gesture.keys[next][0], time) if next > last else 1.0
		var from := _laid(pose, gesture.keys[last])
		var to := _laid(pose, gesture.keys[next])
		var around: float = gesture.keys[next][5] if gesture.keys[next].size() > 5 else 0.0
		var turn := Basis(Vector3.RIGHT, -around * 4.0 * share * (1.0 - share)) * from.basis.slerp(to.basis, share)
		var fist := (from * Vector3(0.0, RIGHT_AT, 0.0)).lerp(to * Vector3(0.0, RIGHT_AT, 0.0), share)
		var weapon := Transform3D(turn, fist - turn.y * RIGHT_AT)
		for side: String in sides:
			_arm(pose, side, weapon, [lerp_angle(held[last][side][0], held[next][side][0], share), lerp_angle(held[last][side][1], held[next][side][1], share)])
			for part: String in ["UpperArm", "LowerArm", "Hand"]:
				var up := _sk.get_bone_name(_sk.get_bone_parent(_sk.find_bone(side + part)))
				_key(keys, side + part, ((pose[up].basis as Basis).inverse() * pose[side + part].basis).get_rotation_quaternion())
		var prop: Transform3D = (pose.RightHand as Transform3D).affine_inverse() * weapon * _body.hand_socket().affine_inverse()
		_key(keys, "B-handProp.R", prop.basis.get_rotation_quaternion())
		keys.get_or_add("slide", []).append(prop.origin / _sk.motion_scale / _body.hand_scale)
		for bone: String in missing:
			_key(keys, bone, _sk.get_bone_pose_rotation(_sk.find_bone(bone)))
	print("manca al manico %.1f cm" % (_short * 100.0))
	return _clip(source, keys, count, gesture.left)


## Petto e spalle della clip a quel secondo.
func _pose_at(time: float) -> Dictionary:
	_player.seek(time, true)
	var at := {}
	for bone in ["Chest", "RightShoulder", "LeftShoulder"]:
		at[bone] = _sk.get_bone_global_pose(_sk.find_bone(bone)).orthonormalized()
	return at


## L'arma come la vuole una chiave di GESTURES (come `_weapon`, senza il peso).
func _laid(pose: Dictionary, key: Array) -> Transform3D:
	var frame: Transform3D = pose.Chest if key[1] == "petto" else Transform3D.IDENTITY
	var haft := _axes(key[3]).normalized()
	var face := _axes(key[4])
	var edge := haft.cross((face - haft * face.dot(haft)).normalized())
	var turn := frame.basis * Basis(edge, haft, edge.cross(haft))
	return Transform3D(turn, frame * _axes(key[2]) - turn.y * RIGHT_AT)
