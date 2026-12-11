extends SceneTree
## Godot --headless --path . --script tools/godot/bake_pickaxe_strike.gd
## Traiettoria del Grip nello spazio del personaggio: tempo, posizione, inclinazione
## del manico dalla verticale verso la roccia, flessione del busto (gradi), spostamento del bacino.
const IMPACT := 1.03
const KEYS := [
	[0.0, Vector3(0.11, 1.33, -0.29), 8, 3, Vector3.ZERO],
	[0.22, Vector3(0.12, 1.25, -0.30), 20, 10, Vector3(0.025, -0.065, 0.02)],
	[0.76, Vector3(0.13, 1.73, 0.01), -62, -26, Vector3(0.045, -0.025, 0.065)],
	[0.84, Vector3(0.13, 1.75, 0.015), -68, -22, Vector3(0.028, -0.034, 0.038)],
	[IMPACT, Vector3(0.07, 1.12, -0.38), 108, 47, Vector3(-0.02, -0.09, 0.10)],
	[1.08, Vector3(0.07, 1.126, -0.379), 106, 52, Vector3(-0.024, -0.124, 0.09)],
	[1.25, Vector3(0.07, 1.13, -0.378), 105, 44, Vector3(-0.02, -0.115, 0.08)],
	[1.43, Vector3(0.06, 1.18, -0.37), 96, 31, Vector3(-0.015, -0.08, 0.04)],
	[1.85, Vector3(0.11, 1.33, -0.29), 8, 3, Vector3.ZERO],
]
const PROFILE := preload("res://assets/third_party/quaternius/universal_base_characters/superhero_male_profile.tres")
const PICK := preload("res://assets/items/tools/pickaxe/tool_pickaxe_base_model_v03.glb")
const OUTPUT := "res://game/player/pickaxe_strike.tres"
var sk: Skeleton3D
var idle_rot := {}
var elbow_axes := {}

func _init() -> void:
	call_deferred("_bake")

func _bake() -> void:
	var model := PROFILE.scene.instantiate() as Node3D
	root.add_child(model)
	model.rotation.y = PI
	sk = model.get_node("%GeneralSkeleton")
	var idle := (load("res://assets/third_party/quaternius/universal_animation_library/ual1_standard.glb") as AnimationLibrary).get_animation(&"Idle")
	var clip := Animation.new()
	clip.length = KEYS[-1][0]
	# Snapshot dell'Idle: riferimento per gli appoggi e dita già raccolte.
	for track in idle.get_track_count():
		var bone := sk.find_bone(idle.track_get_path(track).get_concatenated_subnames())
		if bone < 0:
			continue
		match idle.track_get_type(track):
			Animation.TYPE_ROTATION_3D:
				sk.set_bone_pose_rotation(bone, idle.rotation_track_interpolate(track, 0))
			Animation.TYPE_POSITION_3D:
				var pos := idle.position_track_interpolate(track, 0)
				sk.set_bone_pose_position(bone, pos * sk.motion_scale)
				var out := clip.add_track(Animation.TYPE_POSITION_3D)
				clip.track_set_path(out, idle.track_get_path(track))
				clip.position_track_insert_key(out, 0, pos)
	var pick := PICK.instantiate()
	var grip: Transform3D = pick.get_node("Grip").transform
	var other: Transform3D = grip.affine_inverse() * pick.get_node("Grip2").transform
	var right := PROFILE.hand_socket()
	right.origin.z += 0.005
	var left := Transform3D(Basis.FLIP_X, Vector3.ZERO) * right * Transform3D(Basis.FLIP_Z, Vector3.ZERO)
	# Pose locali effettivamente usate dalla locomozione: partenza e arrivo coincidono
	# anche per gomiti e polsi, non soltanto per la posizione dell'attrezzo.
	var arm_rest := {}
	for track in PROFILE.carry_two_handed.get_track_count():
		var bone := sk.find_bone(PROFILE.carry_two_handed.track_get_path(track).get_concatenated_subnames())
		arm_rest[bone] = PROFILE.carry_two_handed.rotation_track_interpolate(track, 0)
	for name in ["LeftUpperArm", "LeftLowerArm", "LeftHand"]:
		var bone := sk.find_bone(name)
		arm_rest[bone] = sk.get_bone_pose_rotation(bone)
	var open_hand := (load("res://assets/third_party/quaternius/universal_animation_library/ual1_standard.glb") as AnimationLibrary).get_animation(&"A_TPose")
	var shoulder := sk.find_bone("RightShoulder")
	var shoulder_idle := sk.get_bone_pose_rotation(shoulder)
	var fingers := {}
	for bone in sk.get_bone_count():
		var name := String(sk.get_bone_name(bone))
		if name.begins_with("Left") and ("Thumb" in name or "Index" in name or "Middle" in name or "Ring" in name or "Little" in name):
			var track := open_hand.find_track(NodePath("%GeneralSkeleton:" + name), Animation.TYPE_ROTATION_3D)
			if track >= 0:
				fingers[bone] = [sk.get_bone_pose_rotation(bone), open_hand.rotation_track_interpolate(track, 0)]
	for name in ["Hips", "Spine", "Chest", "UpperChest", "Neck"]:
		var bone := sk.find_bone(name)
		idle_rot[bone] = sk.get_bone_pose_rotation(bone)
	var hips := sk.find_bone("Hips")
	var hip_rest := sk.get_bone_pose_position(hips)
	var hip_track := clip.find_track(NodePath("%GeneralSkeleton:Hips"), Animation.TYPE_POSITION_3D)
	var hip_parent := sk.get_bone_parent(hips)
	var hip_frame := sk.global_basis
	if hip_parent >= 0:
		hip_frame *= sk.get_bone_global_pose(hip_parent).basis
	var feet := {}
	for side in ["Left", "Right"]:
		feet[side] = sk.get_bone_global_pose(sk.find_bone(side + "Foot"))
		var arm := sk.get_bone_global_pose(sk.find_bone(side + "UpperArm"))
		var forearm := sk.get_bone_global_pose(sk.find_bone(side + "LowerArm"))
		var hand := sk.get_bone_global_pose(sk.find_bone(side + "Hand"))
		var normal := (forearm.origin - arm.origin).cross(hand.origin - forearm.origin).normalized()
		elbow_axes[sk.find_bone(side + "UpperArm")] = arm.basis.inverse() * normal
		elbow_axes[sk.find_bone(side + "LowerArm")] = forearm.basis.inverse() * normal
	var tracks := {}
	var max_error := 0.0
	var max_foot_error := 0.0
	for section in KEYS.size() - 1:
		var a: Array = KEYS[section]
		var b: Array = KEYS[section + 1]
		# Più campioni solo nella discesa rapida: interpolando i polsi la presa non deve slittare.
		var steps := ceili((b[0] - a[0]) * (180 if b[0] == IMPACT else 60))
		for i in range(0 if section == 0 else 1, steps + 1):
			var t := float(i) / steps
			var s := smoothstep(0, 1, t)
			var swing := t * t * (2.45 - 1.45 * t) if b[0] == IMPACT else s
			var angle := deg_to_rad(lerpf(a[2], b[2], swing))
			var time := lerpf(a[0], b[0], t)
			# Piano obliquo dalla spalla fino alla roccia; in battuta il perno è la punta.
			var load_side := smoothstep(0.12, 0.73, time) * (1.0 - smoothstep(1.43, 1.85, time))
			var arc := Basis(Vector3.UP, deg_to_rad(-15.0 * load_side)) * Basis(Vector3.BACK, deg_to_rad(-24.0 * load_side))
			var handle := arc * Vector3(0, cos(angle), -sin(angle))
			var edge := arc * Vector3(0, -sin(angle), -cos(angle))
			var pose := Transform3D(edge, handle, edge.cross(handle), a[1].lerp(b[1], swing))
			if b[0] == IMPACT:
				# Le mani girano davanti al torace, senza tagliare la curva tra carica e contatto.
				pose.origin.z -= 0.16 * sin(PI * swing)
			var tip_offset := Vector3(0.000743, -0.407968, -0.318681) # Grip → punta del v03 nella posa di impatto
			pose.origin += (tip_offset - arc * tip_offset) * smoothstep(0.84, IMPACT, time)
			var prev: Array = KEYS[maxi(0, section - 1)]
			var next: Array = KEYS[mini(KEYS.size() - 1, section + 2)]
			var shift: Vector3 = a[4].cubic_interpolate_in_time(b[4], prev[4], next[4], t, b[0]-a[0], prev[0]-a[0], next[0]-a[0])
			var pelvis: Vector3 = hip_rest + hip_frame.inverse() * shift
			sk.set_bone_pose_position(hips, pelvis)
			clip.position_track_insert_key(hip_track, time, pelvis / sk.motion_scale)
			var flex := cubic_interpolate_in_time(a[3], b[3], prev[3], next[3], t, b[0]-a[0], prev[0]-a[0], next[0]-a[0])
			var hip_turn := _turn(time + 0.075)
			var rib_turn := _turn(time)
			_bend("Hips", flex * 0.34, hip_turn * 0.44, -shift.x * 62)
			_bend("Spine", flex * 0.30, rib_turn * 0.23, -shift.x * 32)
			_bend("Chest", flex * 0.22, rib_turn * 0.20, 0)
			_bend("UpperChest", flex * 0.14, rib_turn * 0.13, 0)
			# Il collo compensa la torsione: lo sguardo resta rivolto alla roccia.
			_bend("Neck", 13 * smoothstep(0, 0.25, time) * (1 - smoothstep(1.43, 1.85, time)) - flex * 0.40, -rib_turn * 0.72, shift.x * 70)
			sk.set_bone_pose_rotation(shoulder, shoulder_idle)
			for side in ["Right", "Left"]:
				var outside := 1 if side == "Right" else -1
				var foot_err := _limb(side + "UpperLeg", side + "LowerLeg", side + "Foot", feet[side], Vector3(0.20 * outside, 0, -1))
				max_foot_error = maxf(max_foot_error, foot_err)
				var wrist := pose * (right.affine_inverse() if side == "Right" else other * left.affine_inverse())
				# Il gomito guida resta basso e aperto anche al culmine della carica.
				# Un polo rivolto indietro si allineava al polso sinistro nella discesa.
				var elbow_pole := Vector3(outside * 0.85, -1.0, -0.18)
				var err := _limb(side + "UpperArm", side + "LowerArm", side + "Hand", sk.global_transform.affine_inverse() * wrist, elbow_pole)
				if err > 0.012 and i == steps:
					print(b[0], " ", side, " ", err, " polso ", wrist.origin, " spalla ", sk.global_transform * sk.get_bone_global_pose(sk.find_bone(side + "UpperArm")).origin)
				max_error = maxf(max_error, err)
			var take_right := smoothstep(0, 0.27, time) * (1 - smoothstep(1.48, 1.85, time))
			var take_left := smoothstep(0.055, 0.33, time) * (1 - smoothstep(1.45, 1.77, time))
			for bone: int in arm_rest:
				var weight := take_right if String(sk.get_bone_name(bone)).begins_with("Right") else take_left
				sk.set_bone_pose_rotation(bone, arm_rest[bone].slerp(sk.get_bone_pose_rotation(bone), weight))
			var spread := 0.78 * (smoothstep(0.03, 0.19, time) - smoothstep(0.22, 0.35, time)
					+ smoothstep(1.43, 1.53, time) - smoothstep(1.57, 1.80, time)) + 0.16 * take_left
			for bone: int in fingers:
				sk.set_bone_pose_rotation(bone, fingers[bone][0].slerp(fingers[bone][1], spread))
			for bone in sk.get_bone_count():
				var name := String(sk.get_bone_name(bone))
				if not tracks.has(bone):
					tracks[bone] = clip.add_track(Animation.TYPE_ROTATION_3D)
					clip.track_set_path(tracks[bone], NodePath("%GeneralSkeleton:" + name))
				elif not idle_rot.has(bone) and not arm_rest.has(bone) and not fingers.has(bone) and not (name.ends_with("Leg") or name.ends_with("Foot")):
					continue
				clip.rotation_track_insert_key(tracks[bone], time, sk.get_bone_pose_rotation(bone))
			if b[0] == IMPACT and i == steps:
				for part: MeshInstance3D in pick.find_children("*", "MeshInstance3D", true, false):
					var lowest := Vector3(0, INF, 0)
					for vertex: Vector3 in part.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
						var p := pose * grip.affine_inverse() * part.transform * vertex
						if p.y < lowest.y:
							lowest = p
					print("Punta all'impatto: ", lowest)
	print("Errore massimo presa: ", max_error, " m")
	print("Errore massimo appoggio: ", max_foot_error, " m")
	pick.free()
	model.free()
	quit(1 if max_error > 0.012 or max_foot_error > 0.005 or ResourceSaver.save(clip, OUTPUT) != OK else 0)

func _turn(time: float) -> float:
	return -22 * smoothstep(0.16, 0.78, time) + 35 * smoothstep(0.84, 1.10, time) - 13 * smoothstep(1.20, 1.80, time)

func _bend(name: String, pitch: float, yaw: float, roll: float) -> void:
	var bone := sk.find_bone(name)
	var rotation := Quaternion.from_euler(Vector3(pitch, yaw, roll) * (PI / 180))
	sk.set_bone_pose_rotation(bone, idle_rot[bone] * rotation)

func _limb(root_name: String, middle_name: String, end_name: String, wrist: Transform3D, bend: Vector3) -> float:
	var upper := sk.find_bone(root_name)
	var lower := sk.find_bone(middle_name)
	var hand := sk.find_bone(end_name)
	var shoulder := sk.get_bone_global_pose(upper).origin
	var offset := wrist.origin - shoulder
	var axis := offset.normalized()
	var l1 := sk.get_bone_pose_position(lower).length()
	var l2 := sk.get_bone_pose_position(hand).length()
	var d := clampf(offset.length(), absf(l1 - l2) + 0.0001, l1 + l2 - 0.0001)
	var along := (l1*l1 - l2*l2 + d*d) / (2*d)
	var pole := sk.global_basis.inverse() * bend
	var elbow := shoulder + along * axis + sqrt(maxf(0, l1*l1 - along*along)) * pole.slide(axis).normalized()
	var normal := pole.cross(axis).normalized()
	_aim(upper, lower, elbow, normal)
	_aim(lower, hand, wrist.origin, normal)
	sk.set_bone_pose_rotation(hand, (sk.get_bone_global_pose(lower).basis.inverse() * wrist.basis).orthonormalized().get_rotation_quaternion())
	return sk.get_bone_global_pose(hand).origin.distance_to(wrist.origin)

func _aim(bone: int, child: int, target: Vector3, normal: Vector3) -> void:
	var parent := sk.get_bone_global_pose(sk.get_bone_parent(bone)).basis
	var rest := sk.get_bone_rest(bone).basis
	var from := rest * sk.get_bone_pose_position(child)
	var to := parent.inverse() * (target - sk.get_bone_global_pose(bone).origin)
	# Il piano del gomito determina anche la torsione: evita il salto di 180°
	# quando il braccio passa sopra la testa e si allinea all'asse di riposo.
	if elbow_axes.has(bone):
		var local := Basis.looking_at(sk.get_bone_pose_position(child).normalized(), elbow_axes[bone])
		var aim := Basis.looking_at(to.normalized(), (parent.inverse() * normal).normalized())
		sk.set_bone_pose_rotation(bone, (aim * local.inverse()).get_rotation_quaternion())
		return
	sk.set_bone_pose_rotation(bone, Quaternion(from.normalized(), to.normalized()) * rest.get_rotation_quaternion())
