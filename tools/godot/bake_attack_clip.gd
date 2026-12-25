extends SceneTree
## Cuoce un attacco d'arma da una clip dei pacchetti Human (es. Attack1H04_R) così com'è, come bake_clip.gd, e stampa
## i numeri per il gesto (data/actions/): impact_time = istante in cui la punta dell'arma (vertice più lontano lungo +Y
## del Grip) è più veloce; chain_from / chain_at = coppia di istanti, prima e dopo l'impatto, in cui mani, testa e punta
## stanno più vicine: tenendo premuto la clip riparte da chain_from quando arriva a chain_at.
## Resta la traccia dell'osso B-handProp.R: l'arma è agganciata lì e segue la mano.
##
## Con `sul_manico` in fondo (nella ricetta: "sul_manico": true, armi a due mani) prima chiude la sinistra sul manico: _hold_haft.
##
## Godot --headless --path . --script tools/godot/bake_attack_clip.gd -- <out.tres> <arma.glb> <sorgente.glb> [sul_manico]
const SRC := "res://playground/sandbox/anim_candidates/"
const PROFILE := preload("res://assets/characters/human/body/char_body_base_male_profile.tres")
const STEP := 0.01
const TAIL := 0.15   ## chain_at almeno così prima della fine: fade_out del gesto ≤ TAIL (dopo, il colpo non riparte)


func _init() -> void:
	_bake.call_deferred()


func _bake() -> void:
	var args := OS.get_cmdline_user_args()
	var source := load(SRC + args[2]) as AnimationLibrary
	var piece := source.get_animation(source.get_animation_list()[0])
	var clip := Animation.new()
	for track in piece.get_track_count():
		var path := piece.track_get_path(track)
		if not str(path).begins_with("%GeneralSkeleton:"):
			continue   # trasformazione dell'oggetto "Armature": sul corpo non esiste
		var out := clip.add_track(piece.track_get_type(track))
		clip.track_set_path(out, path)
		for key in piece.track_get_key_count(track):
			clip.track_insert_key(out, piece.track_get_key_time(track, key), piece.track_get_key_value(track, key))
	clip.length = piece.length
	clip.loop_mode = Animation.LOOP_NONE

	# Punta dell'arma nello spazio del Grip
	var item := (load(args[1]) as PackedScene).instantiate() as Node3D
	var to_grip := (item.get_node("Grip") as Node3D).transform.affine_inverse()
	var tip := Vector3.ZERO
	for mesh: MeshInstance3D in item.find_children("*", "MeshInstance3D", true, false):
		for vertex: Vector3 in mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			var p := to_grip * (mesh.transform * vertex)
			if p.y > tip.y:
				tip = p

	var model := PROFILE.scene.instantiate() as Node3D
	root.add_child(model)
	var sk: Skeleton3D = model.get_node("%GeneralSkeleton")
	var player := AnimationPlayer.new()
	model.add_child(player)
	player.root_node = player.get_path_to(model)
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL   # se no fra una chiave e l'altra avanza da solo
	var library := AnimationLibrary.new()
	library.add_animation(&"clip", clip)
	player.add_animation_library(&"", library)
	player.play(&"clip")
	if args.size() > 3:
		_hold_haft(clip, sk, player, item.get_node("Grip").get_meta("extras").handle_diameter)
	ResourceSaver.save(clip, args[0])
	var prop := sk.find_bone(PROFILE.hand_bone)
	var socket := PROFILE.hand_socket()
	var marks: Array[int] = [sk.find_bone(&"RightHand"), sk.find_bone(&"LeftHand"), sk.find_bone(&"Head")]
	var poses: Array = []        # per istante: [mano destra, mano sinistra, testa, punta]
	var speeds: Array[float] = []
	var time := 0.0
	while time <= clip.length:
		player.seek(time, true)
		var pose := marks.map(func(b: int) -> Vector3: return sk.get_bone_global_pose(b).origin)
		pose.append(sk.get_bone_global_pose(prop) * socket * tip)
		speeds.append(0.0 if poses.is_empty() else pose[3].distance_to(poses[-1][3]) / STEP)
		poses.append(pose)
		time += STEP
	var peak := speeds.find(speeds.max())
	var best := INF
	var chain := Vector2i.ZERO
	# chain_at deve lasciare almeno fade_out del gesto prima della fine: da lì il OneShot sfuma già verso la locomozione
	for late in range(peak + int(0.15 / STEP), poses.size() - int(TAIL / STEP)):
		for early in range(0, peak - int(0.2 / STEP)):
			var d := 0.0
			for i in 4:
				d += (poses[late][i] as Vector3).distance_to(poses[early][i])
			if d < best:
				best = d
				chain = Vector2i(early, late)
	var at: Vector3 = poses[peak][3]
	# il modello glTF guarda verso +Z, il gioco verso -Z: x e z cambiano segno
	print("ATTACK %s  %.2f s  tracce %d  | impact_time %.2f  chain_from %.2f  chain_at %.2f (scarto %.3f m)  | punta all'impatto (%.2f, %.2f), altezza %.2f m, a %.2f m dal centro, velocità %.1f m/s" % [
		args[0], clip.length, clip.get_track_count(), peak * STEP, chain.x * STEP, chain.y * STEP, best,
		-at.x, -at.z, at.y, Vector2(at.x, at.z).length(), speeds[peak]])
	quit()


## Chiude la sinistra sul manico dove la clip la lascia staccata (le mani dei pacchetti sono più grandi delle nostre), chiave per
## chiave. Dove il braccio non arriva la mano scorre lungo il manico. Cambia solo il braccio sinistro: l'arma fa la strada di prima.
func _hold_haft(clip: Animation, sk: Skeleton3D, player: AnimationPlayer, handle: float) -> void:
	var fists: Dictionary[String, Transform3D] = {}   # il centro del pugno chiuso su quel manico, +Y lungo il manico
	for side: String in ["Right", "Left"]:
		var prop := sk.get_bone_rest(sk.find_bone("B-handProp." + side[0]))
		prop.origin = prop.origin * PROFILE.hand_scale + Vector3(0.0, 0.0, (handle - PROFILE.grip_closed_diameter) / 2.0)
		fists[side] = prop * PROFILE.hand_socket()
	var right := sk.find_bone(&"RightHand")
	var arm := [&"LeftUpperArm", &"LeftLowerArm", &"LeftHand"].map(func(bone: StringName) -> int: return sk.find_bone(bone))
	var count := roundi(clip.length * 60.0)
	var keys := {}
	for i in count + 1:
		player.seek(clip.length * i / count, true)
		var left := sk.get_bone_global_pose(arm[2])
		var haft := sk.get_bone_global_pose(right) * fists["Right"]
		var fist := left * fists["Left"]
		var along := (haft.affine_inverse() * fist.origin).y
		var turn := Basis(Quaternion(fist.basis.y, haft.basis.y)) * left.basis
		var shoulder := sk.get_bone_global_pose(arm[0]).origin
		var elbow := sk.get_bone_global_pose(arm[1]).origin
		var length := (shoulder.distance_to(elbow) + elbow.distance_to(left.origin)) * 0.985
		var hand := Transform3D(turn, haft * Vector3(0.0, along, 0.0) - turn * fists["Left"].origin)
		var over := shoulder.distance_to(hand.origin) - length
		if over > 0.0:
			for slide in range(-60, 61):
				var at := haft * Vector3(0.0, along + slide * 0.005, 0.0) - turn * fists["Left"].origin
				var still := maxf(shoulder.distance_to(at) - length, 0.0)
				if still * 10.0 + absf(slide * 0.005) < over * 10.0:
					over = still + absf(slide * 0.0005)
					hand.origin = at
		HaftBlend.reach(sk, arm[0], arm[1], arm[2], hand)
		for bone: int in arm:
			var q := sk.get_bone_pose_rotation(bone)
			var list: Array = keys.get_or_add(bone, [])
			list.append(q if list.is_empty() or q.dot(list[-1]) > 0.0 else -q)
	for bone: int in keys:
		var track := clip.find_track(NodePath("%GeneralSkeleton:" + sk.get_bone_name(bone)), Animation.TYPE_ROTATION_3D)
		while clip.track_get_key_count(track) > 0:
			clip.track_remove_key(track, 0)
		for i in count + 1:
			clip.rotation_track_insert_key(track, clip.length * i / count, keys[bone][i])
