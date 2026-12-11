extends SceneTree
## Godot --headless --path . --script tools/godot/bake_left_grip.gd -- <clip_in> <clip_out.tres> [carica_extra_s] [t_apice] [t_rilascio]
## Rende a due mani un colpo di piccone che muove solo il corpo (es. le candidate di HY-Motion: .glb importato
## come AnimationLibrary, oppure .tres). Corpo, gambe e testa restano della clip; le due braccia seguono l'attrezzo:
## - dalla posa in spalla (BodyProfile.carry_two_handed) il piccone sale davanti al petto fino a un apice a due mani
##   (mani sopra e davanti alla fronte, attrezzo rovesciato dietro la testa): la sinistra apre le dita, prende il Grip2
##   e accompagna la carica. L'apice della clip non si usa: lì il braccio destro è teso sopra la testa e in due la stringono;
## - dall'apice a dopo il colpo il piccone raggiunge e poi segue la mano destra della clip, la sinistra resta sul Grip2;
## - nel recupero il piccone torna in spalla e la sinistra lascia il manico.
## Vincolare la sinistra per tutta la clip la portava attraverso il petto: in carica e nel recupero la clip tiene
## l'attrezzo con la sola destra, di fianco alla testa (misura: .claude/skills/animazione-personaggio/check_body_clip.gd).
## Apice e rilascio si ricavano dall'altezza della presa (si possono imporre in secondi della clip d'origine);
## carica_extra_s rallenta la sola carica e allunga la clip di altrettanto. L'IK c'è solo qui: l'Animation salvata si riproduce senza.
const PROFILE := preload("res://assets/third_party/quaternius/universal_base_characters/superhero_male_profile.tres")
const PICK := preload("res://assets/items/tools/pickaxe/tool_pickaxe_base_model_v03.glb")
const RATE := 120.0                              # campioni al secondo
const LEFT_POLE := Vector3(-0.85, -1.0, -0.18)   # gomiti bassi e laterali, come in bake_pickaxe_strike.gd
const RIGHT_POLE := Vector3(0.85, -1.0, -0.18)
const FORWARD := Vector3(0, 0, 1)                # avanti nello spazio dello scheletro (i modelli glTF guardano +Z)
const ARC := 0.10                                # in carica le mani passano davanti al viso di questo tanto (m)
const APEX := Vector3(0.10, 0.34, -0.30)         # Grip all'apice dal punto medio tra le spalle, col busto dritto (+X destra, -Z avanti); segue il busto
const JOIN := 0.12                               # secondi dopo l'apice in cui il piccone raggiunge la mano della clip
const FIST := 0.07                               # raggio del pugno sul manico: Grip e Grip2 restano fuori dal corpo di questo tanto
const VOLUMES := preload("res://tools/godot/body_volumes.gd")
const ARMS := ["LeftUpperArm", "LeftLowerArm", "LeftHand", "RightShoulder", "RightUpperArm", "RightLowerArm", "RightHand"]
var sk: Skeleton3D
var source: Animation
var elbow_axes := {}
var body := {}

func _init() -> void:
	call_deferred("_bake")

func _bake() -> void:
	var args := OS.get_cmdline_user_args()
	var source_res = load(args[0])
	source = source_res if source_res is Animation else source_res.get_animation(source_res.get_animation_list()[0])
	var extra := float(args[2]) if args.size() > 2 else 0.0
	var model := PROFILE.scene.instantiate() as Node3D
	root.add_child(model)
	model.rotation.y = PI
	sk = model.get_node("%GeneralSkeleton")
	body = VOLUMES.measure(model, sk)

	# Punto di partenza: Idle (pugni chiusi, braccio sinistro lungo il fianco), poi la clip sopra.
	var idle := (load("res://assets/third_party/quaternius/universal_animation_library/ual1_standard.glb") as AnimationLibrary).get_animation(&"Idle")
	for track in idle.get_track_count():
		var bone := sk.find_bone(idle.track_get_path(track).get_concatenated_subnames())
		if bone >= 0 and idle.track_get_type(track) == Animation.TYPE_ROTATION_3D:
			sk.set_bone_pose_rotation(bone, idle.rotation_track_interpolate(track, 0))
	# Assi del gomito dalla posa di Idle: guidano anche la torsione del braccio (niente salti sopra la testa).
	for side in ["Left", "Right"]:
		var arm := sk.get_bone_global_pose(sk.find_bone(side + "UpperArm"))
		var forearm := sk.get_bone_global_pose(sk.find_bone(side + "LowerArm"))
		var hand := sk.get_bone_global_pose(sk.find_bone(side + "Hand"))
		var normal := (forearm.origin - arm.origin).cross(hand.origin - forearm.origin).normalized()
		elbow_axes[sk.find_bone(side + "UpperArm")] = arm.basis.inverse() * normal
		elbow_axes[sk.find_bone(side + "LowerArm")] = forearm.basis.inverse() * normal
	# Pose di raccordo: braccio destro in spalla (profilo), sinistro e dita come in Idle; dita aperte da A_TPose.
	var rest := {}
	for name in ["LeftUpperArm", "LeftLowerArm", "LeftHand"]:
		rest[sk.find_bone(name)] = sk.get_bone_pose_rotation(sk.find_bone(name))
	for track in PROFILE.carry_two_handed.get_track_count():
		rest[sk.find_bone(PROFILE.carry_two_handed.track_get_path(track).get_concatenated_subnames())] = PROFILE.carry_two_handed.rotation_track_interpolate(track, 0)
	var open_hand := (load("res://assets/third_party/quaternius/universal_animation_library/ual1_standard.glb") as AnimationLibrary).get_animation(&"A_TPose")
	var fingers := {}
	for bone in sk.get_bone_count():
		var name := String(sk.get_bone_name(bone))
		if name.begins_with("Left") and ("Thumb" in name or "Index" in name or "Middle" in name or "Ring" in name or "Little" in name):
			var track := open_hand.find_track(NodePath("%GeneralSkeleton:" + name), Animation.TYPE_ROTATION_3D)
			if track >= 0:
				fingers[bone] = [sk.get_bone_pose_rotation(bone), open_hand.rotation_track_interpolate(track, 0)]

	# Piccone nella destra come in CharacterModel.hold/_socket; sinistra = presa destra specchiata, sul Grip2.
	var pick := PICK.instantiate()
	var grip: Transform3D = pick.get_node("Grip").transform
	var other: Transform3D = grip.affine_inverse() * pick.get_node("Grip2").transform
	var diameter: float = pick.get_node("Grip").get_meta("extras", {}).get("handle_diameter", PROFILE.grip_closed_diameter)
	var right := PROFILE.hand_socket()
	right.origin.z += (diameter - PROFILE.grip_closed_diameter) / 2.0
	var left := Transform3D(Basis.FLIP_X, Vector3.ZERO) * right * Transform3D(Basis.FLIP_Z, Vector3.ZERO)
	var right_hand := sk.find_bone("RightHand")
	var left_hand := sk.find_bone("LeftHand")
	var left_shoulder := sk.find_bone("LeftUpperArm")
	var right_shoulder := sk.find_bone("RightUpperArm")
	var chest := sk.find_bone("UpperChest")
	var chest_idle := sk.get_bone_global_pose(chest).basis
	var reach := (sk.get_bone_pose_position(sk.find_bone("LeftLowerArm")).length()
			+ sk.get_bone_pose_position(left_hand).length()) * 0.98

	# Fasi dalla clip d'origine: impatto = presa più bassa, apice = più alta prima dell'impatto,
	# rilascio = quando dopo il colpo la presa è risalita oltre metà della corsa.
	var low := INF
	var high := -INF
	var impact := 0.0
	var top := 0.0
	var samples := ceili(source.length * RATE)
	for i in samples + 1:
		_apply(minf(i / RATE, source.length))
		var y := (sk.get_bone_global_pose(right_hand) * right).origin.y
		if y < low:
			low = y
			impact = i / RATE
	for i in samples + 1:
		if i / RATE >= impact:
			break
		_apply(i / RATE)
		var y := (sk.get_bone_global_pose(right_hand) * right).origin.y
		if y > high:
			high = y
			top = i / RATE
	var release := source.length
	for i in range(ceili(impact * RATE), samples + 1):
		_apply(minf(i / RATE, source.length))
		if (sk.get_bone_global_pose(right_hand) * right).origin.y > lerpf(low, high, 0.55):
			release = i / RATE
			break
	if args.size() > 3:
		top = float(args[3])
	if args.size() > 4:
		release = float(args[4])
	_apply(top)
	# Orientamento dell'attrezzo all'apice, rispetto al busto: l'apice ruota col busto e la testa non finisce tra le braccia.
	var top_basis := (sk.get_bone_global_pose(chest).basis * chest_idle.inverse()).inverse() * (sk.get_bone_global_pose(right_hand) * right).basis

	# Tempi della clip cotta: la carica dura `extra` in più, il resto scorre alla velocità d'origine.
	var length := source.length + extra
	var t_top := top + extra
	var t_release := release + extra
	var grab_start := 0.05
	var grab_end := minf(0.30, t_top * 0.65)
	# La sinistra lascia subito, quando il piccone è ancora davanti a braccia tese: più tardi il braccio, tornando
	# lungo il fianco, striscerebbe sul ventre. La destra da sola lo riporta in spalla.
	var let_go_start := t_release + 0.04
	var let_go_end := minf(t_release + 0.36, length - 0.05)

	var clip := Animation.new()
	clip.length = length
	var copied := {}                     # traccia d'origine → traccia cotta, per le ossa che restano della clip
	for track in source.get_track_count():
		if String(source.track_get_path(track).get_concatenated_subnames()) in ARMS:
			continue
		copied[track] = clip.add_track(source.track_get_type(track))
		clip.track_set_path(copied[track], source.track_get_path(track))
	var baked := {}                      # osso → traccia delle braccia e delle dita sinistre
	for bone: int in ARMS.map(func(n): return sk.find_bone(n)) + fingers.keys():
		baked[bone] = clip.add_track(Animation.TYPE_ROTATION_3D)
		clip.track_set_path(baked[bone], NodePath("%GeneralSkeleton:" + sk.get_bone_name(bone)))
	var shoulder := sk.find_bone("RightShoulder")
	var right_arm: Array = ["RightUpperArm", "RightLowerArm", "RightHand"].map(func(n): return sk.find_bone(n))
	var left_arm: Array = ["LeftUpperArm", "LeftLowerArm", "LeftHand"].map(func(n): return sk.find_bone(n))

	var max_error := 0.0
	var worst_time := 0.0
	var max_shift := 0.0
	var shift_time := 0.0
	var max_push := 0.0
	var steps := ceili(length * RATE)
	for i in steps + 1:
		var time := minf(i / RATE, length)
		var from := time * top / t_top if time < t_top else time - extra
		_apply(from)
		for track: int in copied:
			match source.track_get_type(track):
				Animation.TYPE_ROTATION_3D:
					clip.rotation_track_insert_key(copied[track], time, source.rotation_track_interpolate(track, from))
				Animation.TYPE_POSITION_3D:
					clip.position_track_insert_key(copied[track], time, source.position_track_interpolate(track, from))
		var clip_pose := sk.get_bone_global_pose(right_hand) * right
		# Ai due capi le braccia sono le rotazioni vere di trasporto: il raccordo con la locomozione non scatta.
		var take_right := smoothstep(0.0, 0.20, time) * (1.0 - smoothstep(length - 0.30, length, time))
		var take_left := smoothstep(grab_start, grab_end, time) * (1.0 - smoothstep(let_go_start, let_go_end, time))
		sk.set_bone_pose_rotation(shoulder, rest[shoulder].slerp(sk.get_bone_pose_rotation(shoulder), take_right))
		for bone: int in right_arm:
			sk.set_bone_pose_rotation(bone, rest[bone])
		var carry_pose := sk.get_bone_global_pose(right_hand) * right
		# Dove deve stare il Grip: spalla → apice passando davanti al viso, poi la clip, poi di nuovo in spalla.
		var lean := sk.get_bone_global_pose(chest).basis * chest_idle.inverse()
		var apex := Transform3D(lean * top_basis, (sk.get_bone_global_pose(left_shoulder).origin + sk.get_bone_global_pose(right_shoulder).origin) / 2
				+ lean * (sk.global_basis.inverse() * APEX))
		var tool := clip_pose
		if time < t_top:
			var up := smoothstep(0.04, t_top, time)
			tool = carry_pose.interpolate_with(apex, up)
			tool.origin += FORWARD * ARC * sin(PI * up)
		elif time < t_top + JOIN:
			tool = apex.interpolate_with(clip_pose, smoothstep(t_top, t_top + JOIN, time))
		elif time > t_release:
			tool = clip_pose.interpolate_with(carry_pose, smoothstep(t_release, length, time))
		# I due pugni fuori da busto e testa: il piccone si sposta quanto serve, senza ruotare.
		for pass_ in 4:
			for point: Vector3 in [tool.origin, (tool * other).origin]:
				var found: Array = VOLUMES.depth(sk, body, point, FIST)
				if found[0] > 0.0:
					tool.origin += found[1] * found[0]
					max_push = maxf(max_push, found[0])
		# Fuori portata della sinistra (apice alto): tutto il piccone si avvicina alla sua spalla quanto manca, senza ruotare.
		var wrist := tool * other * left.affine_inverse()
		var from_shoulder := sk.get_bone_global_pose(left_shoulder).origin
		var gap := maxf(0.0, from_shoulder.distance_to(wrist.origin) - reach) * take_left
		tool.origin += (from_shoulder - wrist.origin).normalized() * gap
		if gap > max_shift:
			max_shift = gap
			shift_time = time
		_limb("RightUpperArm", "RightLowerArm", "RightHand", tool * right.affine_inverse(), RIGHT_POLE)
		for bone: int in right_arm:
			sk.set_bone_pose_rotation(bone, rest[bone].slerp(sk.get_bone_pose_rotation(bone), take_right))
		# A runtime il piccone è figlio della mano destra: il bersaglio della sinistra si prende da lì, dopo il raccordo.
		wrist = sk.get_bone_global_pose(right_hand) * right * other * left.affine_inverse()
		var err := _limb("LeftUpperArm", "LeftLowerArm", "LeftHand", wrist, LEFT_POLE)
		if take_left >= 1.0 and err > max_error:
			max_error = err
			worst_time = time
		for bone: int in left_arm:
			sk.set_bone_pose_rotation(bone, rest[bone].slerp(sk.get_bone_pose_rotation(bone), take_left))
		# Dita: si aprono mentre la mano va al manico o lo lascia, restano appena aperte sul manico da 5 cm.
		var spread := 0.78 * (smoothstep(grab_start - 0.02, lerpf(grab_start, grab_end, 0.5), time) - smoothstep(lerpf(grab_start, grab_end, 0.6), grab_end + 0.02, time)
				+ smoothstep(let_go_start - 0.02, lerpf(let_go_start, let_go_end, 0.3), time) - smoothstep(lerpf(let_go_start, let_go_end, 0.4), let_go_end + 0.03, time)) + 0.16 * take_left
		for bone: int in fingers:
			sk.set_bone_pose_rotation(bone, fingers[bone][0].slerp(fingers[bone][1], spread))
		for bone: int in baked:
			clip.rotation_track_insert_key(baked[bone], time, sk.get_bone_pose_rotation(bone))
	print("LEFT_GRIP %s → %s  len=%.2fs  apice=%.2fs  rilascio=%.2fs  sinistra sul manico %.2f–%.2fs  errore massimo presa=%.3f m @ %.2fs  piccone avvicinato al massimo di %.2f m @ %.2fs  spinto fuori dal corpo al massimo di %.2f m" % [
		args[0].get_file(), args[1].get_file(), length, t_top, t_release, grab_end, let_go_start, max_error, worst_time, max_shift, shift_time, max_push])
	pick.free()
	model.free()
	quit(0 if ResourceSaver.save(clip, args[1]) == OK else 1)

## Mette lo scheletro nella posa della clip d'origine a quell'istante.
func _apply(time: float) -> void:
	for track in source.get_track_count():
		var bone := sk.find_bone(source.track_get_path(track).get_concatenated_subnames())
		if bone < 0:
			continue
		match source.track_get_type(track):
			Animation.TYPE_ROTATION_3D:
				sk.set_bone_pose_rotation(bone, source.rotation_track_interpolate(track, time))
			Animation.TYPE_POSITION_3D:
				sk.set_bone_pose_position(bone, source.position_track_interpolate(track, time) * sk.motion_scale)

## Come in bake_pickaxe_strike.gd: spalla→gomito→polso sul bersaglio (spazio dello scheletro), piano del gomito dal polo.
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
	if elbow_axes.has(bone):
		var local := Basis.looking_at(sk.get_bone_pose_position(child).normalized(), elbow_axes[bone])
		var aim := Basis.looking_at(to.normalized(), (parent.inverse() * normal).normalized())
		sk.set_bone_pose_rotation(bone, (aim * local.inverse()).get_rotation_quaternion())
		return
	sk.set_bone_pose_rotation(bone, Quaternion(from.normalized(), to.normalized()) * rest.get_rotation_quaternion())
