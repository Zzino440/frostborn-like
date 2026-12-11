extends SceneTree
## Godot --headless --path . --script tools/godot/bake_axe_chop.gd
## Taglio laterale a due mani: l'accetta carica dietro la spalla destra e spazza in orizzontale fino al tronco.
## Traiettoria del Grip nello spazio del personaggio: tempo, posizione, direzione del manico vista dall'alto
## (gradi da "avanti" verso destra), sua elevazione, flessione del busto (gradi), spostamento del bacino.
const IMPACT := 0.80
const TRUNK_CENTER := Vector2(-0.15, -0.80)   # x, z: tronco di prova davanti al personaggio (sandbox: PracticeTrunk)
const TRUNK_RADIUS := 0.15
const KEYS := [
	[0.0, Vector3(0.22, 1.22, -0.20), 95, 35, 2, Vector3.ZERO],
	[0.26, Vector3(0.27, 1.17, -0.17), 105, 28, 6, Vector3(0.02, -0.06, 0.0)],
	[0.56, Vector3(0.36, 1.20, -0.03), 150, 24, 5, Vector3(0.045, -0.09, 0.03)],
	[0.63, Vector3(0.37, 1.21, -0.02), 156, 25, 4, Vector3(0.04, -0.085, 0.03)],
	[IMPACT, Vector3(0.03, 1.00, -0.42), 24, -4, 20, Vector3(-0.035, -0.14, 0.02)],
	[0.85, Vector3(0.03, 1.00, -0.42), 24, -4, 24, Vector3(-0.04, -0.16, 0.015)],
	[1.02, Vector3(0.03, 1.00, -0.42), 24, -4, 19, Vector3(-0.035, -0.14, 0.02)],
	[1.18, Vector3(0.10, 1.04, -0.36), 38, 2, 12, Vector3(-0.02, -0.09, 0.02)],
	[1.55, Vector3(0.22, 1.22, -0.20), 95, 35, 2, Vector3.ZERO],
]
const PROFILE := preload("res://assets/third_party/quaternius/universal_base_characters/superhero_male_profile.tres")
const PICK := preload("res://assets/items/tools/axe/tool_axe_base_model_v01.glb")
const OUTPUT := "res://game/player/axe_chop.tres"
var sk: Skeleton3D
var idle_rot := {}
var elbow_axes := {}
var min_pole := {"Left": [180.0, 0.0], "Right": [180.0, 0.0]}
var pole_side := ""
var pole_time := 0.0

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
	right.origin.z += (float(pick.get_node("Grip").get_meta("extras").handle_diameter) - PROFILE.grip_closed_diameter) / 2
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
	var max_wrist := {"Left": [0.0, 0.0], "Right": [0.0, 0.0]}
	# Filo della lama: il vertice più lontano dal manico sul lato che colpisce (+X del Grip).
	var blade := Vector3.ZERO
	var back := 0.0
	for part: MeshInstance3D in pick.find_children("*", "MeshInstance3D", true, false):
		for vertex: Vector3 in part.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			var p := grip.affine_inverse() * part.transform * vertex
			if p.x > blade.x:
				blade = p
			back = minf(back, p.x)
	print("Lama nel Grip: ", blade, " (lato opposto ", back, ")")
	if blade.x < -back:
		printerr("La lama sta sul lato -X del Grip: va ruotato il Grip di 180° su Y nel modello.")
		quit(1)
		return
	for section in KEYS.size() - 1:
		var a: Array = KEYS[section]
		var b: Array = KEYS[section + 1]
		# Più campioni solo nella spazzata rapida: interpolando i polsi la presa non deve slittare.
		var steps := ceili((b[0] - a[0]) * (180 if b[0] == IMPACT else 60))
		for i in range(0 if section == 0 else 1, steps + 1):
			var t := float(i) / steps
			var s := smoothstep(0, 1, t)
			var swing := t * t * (2.45 - 1.45 * t) if b[0] == IMPACT else s
			var phi := deg_to_rad(lerpf(a[2], b[2], swing))
			var elev := deg_to_rad(lerpf(a[3], b[3], swing))
			var time := lerpf(a[0], b[0], t)
			var handle := Vector3(sin(phi) * cos(elev), sin(elev), -cos(phi) * cos(elev))
			var edge := Vector3(-cos(phi), 0, -sin(phi))   # il filo guarda nel verso della spazzata
			var pose := Transform3D(edge, handle, edge.cross(handle), a[1].lerp(b[1], swing))
			if b[0] == IMPACT:
				# Le mani girano davanti al torace, senza tagliare la curva tra carica e contatto.
				pose.origin += Vector3(0.05, 0, -0.07) * sin(PI * swing)
			var prev: Array = KEYS[maxi(0, section - 1)]
			var next: Array = KEYS[mini(KEYS.size() - 1, section + 2)]
			var shift: Vector3 = a[5].cubic_interpolate_in_time(b[5], prev[5], next[5], t, b[0]-a[0], prev[0]-a[0], next[0]-a[0])
			var pelvis: Vector3 = hip_rest + hip_frame.inverse() * shift
			sk.set_bone_pose_position(hips, pelvis)
			clip.position_track_insert_key(hip_track, time, pelvis / sk.motion_scale)
			var flex := cubic_interpolate_in_time(a[4], b[4], prev[4], next[4], t, b[0]-a[0], prev[0]-a[0], next[0]-a[0])
			var hip_turn := _turn(time + 0.075)
			var rib_turn := _turn(time)
			_bend("Hips", flex * 0.34, hip_turn * 0.40, -shift.x * 62)
			_bend("Spine", flex * 0.30, rib_turn * 0.25, -shift.x * 32)
			_bend("Chest", flex * 0.22, rib_turn * 0.21, 0)
			_bend("UpperChest", flex * 0.14, rib_turn * 0.14, 0)
			# Il collo compensa la torsione: lo sguardo resta rivolto al tronco.
			_bend("Neck", 8 * smoothstep(0, 0.25, time) * (1 - smoothstep(1.18, 1.55, time)) - flex * 0.40, -rib_turn * 0.72, shift.x * 70)
			sk.set_bone_pose_rotation(shoulder, shoulder_idle)
			pole_time = time
			for side in ["Right", "Left"]:
				var outside := 1 if side == "Right" else -1
				var foot_err := _limb(side + "UpperLeg", side + "LowerLeg", side + "Foot", feet[side], Vector3(0.20 * outside, 0, -1))
				max_foot_error = maxf(max_foot_error, foot_err)
				var wrist := pose * (right.affine_inverse() if side == "Right" else other * left.affine_inverse())
				# Gomiti bassi, aperti e un po' indietro: nella carica laterale il polso destro
				# sta sotto e fuori dalla spalla, un riferimento solo "basso e laterale" ci si allineava.
				# Il sinistro attraversa il petto: il suo gomito resta basso e davanti, altrimenti entra nel torace.
				pole_side = side
				var err := _limb(side + "UpperArm", side + "LowerArm", side + "Hand", sk.global_transform.affine_inverse() * wrist, Vector3(0.6, -0.6, 0.55) if side == "Right" else Vector3(-0.3, -0.8, -0.5))
				pole_side = ""
				if err > 0.012 and i == steps:
					print(b[0], " ", side, " ", err, " polso ", wrist.origin, " spalla ", sk.global_transform * sk.get_bone_global_pose(sk.find_bone(side + "UpperArm")).origin)
				max_error = maxf(max_error, err)
				var hand := sk.find_bone(side + "Hand")
				var bent := rad_to_deg(sk.get_bone_pose_rotation(hand).angle_to(sk.get_bone_rest(hand).basis.get_rotation_quaternion()))
				if bent > max_wrist[side][0]:
					max_wrist[side] = [bent, time]
			var take_right := smoothstep(0, 0.24, time) * (1 - smoothstep(1.18, 1.55, time))
			var take_left := smoothstep(0.05, 0.30, time) * (1 - smoothstep(1.15, 1.47, time))
			for bone: int in arm_rest:
				var weight := take_right if String(sk.get_bone_name(bone)).begins_with("Right") else take_left
				sk.set_bone_pose_rotation(bone, arm_rest[bone].slerp(sk.get_bone_pose_rotation(bone), weight))
			var spread := 0.78 * (smoothstep(0.03, 0.17, time) - smoothstep(0.20, 0.32, time)
					+ smoothstep(1.13, 1.23, time) - smoothstep(1.27, 1.50, time)) + 0.16 * take_left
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
				var cut := pose * blade
				print("Filo all'impatto: ", cut, "  distanza dalla superficie del tronco: ", Vector2(cut.x, cut.z).distance_to(TRUNK_CENTER) - TRUNK_RADIUS, " m")
	print("Errore massimo presa: ", max_error, " m")
	print("Errore massimo appoggio: ", max_foot_error, " m")
	for side in ["Right", "Left"]:
		print("%s: polo del gomito minimo %.0f° a %.2f s, polso piegato al massimo %.0f° a %.2f s" % [side, min_pole[side][0], min_pole[side][1], max_wrist[side][0], max_wrist[side][1]])
	var bad_pole: bool = min_pole["Left"][0] < 25 or min_pole["Right"][0] < 25
	pick.free()
	model.free()
	quit(1 if bad_pole or max_error > 0.012 or max_foot_error > 0.005 or ResourceSaver.save(clip, OUTPUT) != OK else 0)

func _turn(time: float) -> float:
	return -38 * smoothstep(0.14, 0.58, time) + 58 * smoothstep(0.63, 0.86, time) - 20 * smoothstep(1.02, 1.50, time)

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
	if pole_side:
		var between := rad_to_deg(pole.angle_to(axis))
		between = minf(between, 180 - between)
		if between < min_pole[pole_side][0]:
			min_pole[pole_side] = [between, pole_time]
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
