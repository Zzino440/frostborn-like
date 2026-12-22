extends SceneTree
## Godot --headless --path . --script tools/godot/bake_spear_thrust.gd
const PROFILE := preload("res://assets/third_party/quaternius/universal_base_characters/superhero_male_profile.tres")
const SPEAR := preload("res://assets/items/weapons/spear/weapon_spear_base_model_v01.glb")
const UAL := preload("res://assets/third_party/quaternius/universal_animation_library/ual1_standard.glb")
const OUTPUT := "res://game/player/spear_thrust.tres"
const BONES := ["Spine", "Chest", "Neck", "RightUpperArm", "RightLowerArm", "RightHand", "LeftUpperArm"]
## La clip muove solo BONES: bacino e clavicole restano del fermo o della corsa. Con questi scarti la punta all'impatto resta entro
## 2 cm da dov'era prima del fermo in contrapposto, sia da fermo sia di corsa (tools/godot/action_sheet.gd --against).
const AIM := Vector3(0.034, 0.055, -1.0)
const GRIP_SHIFT := Vector3(0.008, 0.013, -0.0075)

func _init() -> void:
	call_deferred("_bake")

func _bake() -> void:
	var model := PROFILE.scene.instantiate() as Node3D
	root.add_child(model)
	model.rotation.y = PI
	var sk := model.get_node("%GeneralSkeleton") as Skeleton3D
	var idle := UAL.get_animation(&"Idle")
	for i in idle.get_track_count():
		var bone := sk.find_bone(idle.track_get_path(i).get_concatenated_subnames())
		if bone < 0:
			continue
		match idle.track_get_type(i):
			Animation.TYPE_ROTATION_3D: sk.set_bone_pose_rotation(bone, idle.rotation_track_interpolate(i, 0))
			Animation.TYPE_POSITION_3D: sk.set_bone_pose_position(bone, idle.position_track_interpolate(i, 0) * sk.motion_scale)
	var spear := SPEAR.instantiate()
	var socket := PROFILE.hand_socket()
	socket.origin.z += (float(spear.get_node("Grip").get_meta("extras").handle_diameter) - PROFILE.grip_closed_diameter) / 2
	var clip := Animation.new()
	clip.resource_name = "spear_thrust"
	clip.length = 0.84
	var rest := {}
	var tracks := {}
	for name in BONES:
		var bone := sk.find_bone(name)
		rest[bone] = sk.get_bone_pose_rotation(bone)
		tracks[bone] = clip.add_track(Animation.TYPE_ROTATION_3D)
		clip.track_set_path(tracks[bone], NodePath("%GeneralSkeleton:" + name))
	var arm := sk.find_bone("RightUpperArm")
	var elbow := sk.find_bone("RightLowerArm")
	var hand := sk.find_bone("RightHand")
	var start := sk.global_transform * sk.get_bone_global_pose(hand) * socket
	var a := sk.get_bone_global_pose(arm)
	var b := sk.get_bone_global_pose(elbow)
	var c := sk.get_bone_global_pose(hand)
	var normal := (b.origin-a.origin).cross(c.origin-b.origin).normalized()
	var arm_frame := Basis.looking_at(sk.get_bone_pose_position(elbow).normalized(), a.basis.inverse()*normal)
	var fore_frame := Basis.looking_at(sk.get_bone_pose_position(hand).normalized(), b.basis.inverse()*normal)
	var upper := a.origin.distance_to(b.origin)
	var lower := b.origin.distance_to(c.origin)
	var aim := Basis(Quaternion(start.basis.y.normalized(), AIM.normalized())) * start.basis
	for i in 85:
		var t := i * 0.01
		var ready := smoothstep(0, 0.25, t) * (1-smoothstep(0.57, 0.84, t))
		var thrust := smoothstep(0.25, 0.40, t) * (1-smoothstep(0.43, 0.68, t))
		for bone: int in rest:
			sk.set_bone_pose_rotation(bone, rest[bone])
		var turn := deg_to_rad(-15*ready + 44*thrust)
		for name in ["Spine", "Chest", "Neck", "LeftUpperArm"]:
			var bone := sk.find_bone(name)
			var weight := -0.75 if name == "Neck" else 0.5
			var q := Quaternion(Vector3.UP, turn*weight) * Quaternion(Vector3.RIGHT, deg_to_rad((5*ready-17*thrust)*weight))
			if name == "LeftUpperArm":
				q = Quaternion(Vector3.RIGHT, deg_to_rad(20*ready-43*thrust))
			var parent := (sk.global_basis * sk.get_bone_global_pose(sk.get_bone_parent(bone)).basis).get_rotation_quaternion()
			sk.set_bone_pose_rotation(bone, parent.inverse()*q*parent*rest[bone])
		var grip := Transform3D(start.basis.slerp(aim, ready), start.origin.lerp(Vector3(0.32, 1.16, 0.07), ready))
		grip.origin = grip.origin.lerp(Vector3(0.23, 1.22, -0.58) + GRIP_SHIFT, thrust)
		var target := sk.global_transform.affine_inverse() * grip * socket.affine_inverse()
		var shoulder := sk.get_bone_global_pose(arm).origin
		var axis := shoulder.direction_to(target.origin)
		# Distensione progressiva: un limite secco farebbe scattare il gomito quasi dritto.
		var reach := upper + lower
		var d := maxf(shoulder.distance_to(target.origin), absf(upper-lower)+0.001)
		if d > 0.88 * reach:
			d = reach * (0.88 + 0.115 * (1-exp(-(d/reach-0.88)/0.115)))
		var along := (upper*upper-lower*lower+d*d)/(2*d)
		var pole := (sk.global_basis.inverse()*Vector3(0.8,-0.65,0.65)).slide(axis).normalized()
		var mid := shoulder + axis*along + pole*sqrt(maxf(0,upper*upper-along*along))
		var plane := pole.cross(axis).normalized()
		var upper_basis := Basis.looking_at(shoulder.direction_to(mid), plane)*arm_frame.inverse()
		var lower_basis := Basis.looking_at(mid.direction_to(shoulder+axis*d), plane)*fore_frame.inverse()
		var weight := smoothstep(0,0.20,t)*(1-smoothstep(0.63,0.84,t))
		for pair: Array in [[arm,sk.get_bone_global_pose(sk.get_bone_parent(arm)).basis.inverse()*upper_basis], [elbow,upper_basis.inverse()*lower_basis], [hand,lower_basis.inverse()*target.basis]]:
			var rot: Quaternion = pair[1].orthonormalized().get_rotation_quaternion()
			sk.set_bone_pose_rotation(pair[0], rest[pair[0]].slerp(rot,weight))
		for bone: int in tracks:
			clip.rotation_track_insert_key(tracks[bone], t, sk.get_bone_pose_rotation(bone))
	spear.free()
	model.free()
	quit(ResourceSaver.save(clip, OUTPUT))
