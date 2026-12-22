extends SceneTree
## Cuoce un colpo d'attrezzo a due mani dalle clip di lavoro dei pacchetti "Human …": inizio + ciclo + fine in una clip sola
## (es. Mining - Begin, Mining01 - Loop Ground, Mining - Stop). Le sorgenti sono i .glb in
## playground/sandbox/anim_candidates/work/ (tools/blender/fbx_anim_to_glb.py con la corsa della sinistra adattata al manico,
## importati col retarget di humanpack_bone_map.tres). Resta anche la traccia dell'osso B-handProp.R: l'attrezzo è agganciato
## lì e scorre nella mano destra durante il colpo.
## Stampa i numeri per il .tres del gesto (data/actions/): impact_time, chain_from, chain_at e target_offset,
## misurati col punto dell'attrezzo più lontano sul lato che colpisce (+X del Grip). target_offset stampato è quel punto
## all'impatto: il centro del bersaglio va messo oltre, nel verso in cui guarda il filo (raggio del bersaglio meno ~2 cm).
##
## Una parte scritta `a~b~0.4` è la fusione di due clip con gli stessi tempi (40% di b): Mining01 ha il ciclo a terra
## (la punta arriva a 12 cm dal suolo) e quello a parete (1,17 m); fusi, la punta si ferma all'altezza del masso.
## rotazione_gradi (facoltativo): gira l'attrezzo attorno al manico per tutta la clip, con una traccia di rotazione
## dell'osso B-handProp.R. Serve al taglio laterale (TreeChopping02): il filo deve guardare nel verso della spazzata,
## mentre nella presa normale guarda verso le dita (giusto per i colpi dall'alto).
##
## velocita_estremi (facoltativo, default 1): accelera inizio e fine (tirare fuori e riporre l'attrezzo), non il ciclo.
## velocita_ciclo (facoltativo, default 1): accelera il ciclo dei colpi (anche il primo, che parte dalla carica).
##
## I piedi stanno dove li tiene il fermo del corpo (BodyProfile.idle) e non dove li vuole il pacchetto, che ha una guardia più
## larga: colpendo da fermi scivolavano di 5 cm all'inizio e alla fine. Busto, braccia e bacino non cambiano.
##
## Godot --headless --path . --script tools/godot/bake_work_clip.gd -- <out.tres> <attrezzo.glb> <inizio> <ciclo> <fine> [rotazione_gradi] [velocita_estremi] [velocita_ciclo]
const SRC := "res://playground/sandbox/anim_candidates/work/humanpack_%s.glb"
const PROFILE := preload("res://assets/characters/human/body/char_body_base_male_profile.tres")

func _init() -> void:
	_bake.call_deferred()


func _bake() -> void:
	var args := OS.get_cmdline_user_args()
	var parts: Array[Animation] = []
	for part in args.slice(2, 5):
		var names := part.split("~")
		var sources: Array[Animation] = []
		for source in names.slice(0, 2):
			var library := load(SRC % source) as AnimationLibrary
			sources.append(library.get_animation(library.get_animation_list()[0]))
		parts.append(sources[0] if names.size() < 3 else _mix(sources[0], sources[1], float(names[2])))
	var model := PROFILE.scene.instantiate() as Node3D
	root.add_child(model)
	var sk: Skeleton3D = model.get_node("%GeneralSkeleton")

	# Durata di ogni parte = tempo della sua ultima chiave (la lunghezza importata ha un fotogramma in più).
	var speed := float(args[6]) if args.size() > 6 else 1.0
	var cycle_speed := float(args[7]) if args.size() > 7 else 1.0
	var starts: Array[float] = []
	var lengths: Array[float] = []
	var scales: Array[float] = []
	var clip := Animation.new()
	clip.length = 0.0
	for part in parts:
		var hips := part.find_track(^"%GeneralSkeleton:Hips", Animation.TYPE_ROTATION_3D)
		starts.append(part.track_get_key_time(hips, 0))
		scales.append(cycle_speed if parts.size() == 3 and part == parts[1] else speed)
		lengths.append((part.track_get_key_time(hips, part.track_get_key_count(hips) - 1) - starts[-1]) / scales[-1])
		clip.length += lengths[-1]
	for bone in sk.get_bone_count():
		var path := NodePath("%GeneralSkeleton:" + sk.get_bone_name(bone))
		for type: int in [Animation.TYPE_POSITION_3D, Animation.TYPE_ROTATION_3D]:
			var found := parts.map(func(part: Animation) -> int: return part.find_track(path, type))
			if found.max() < 0:
				continue
			var track := clip.add_track(type)
			clip.track_set_path(track, path)
			var offset := 0.0
			for i in parts.size():
				if found[i] < 0:   # traccia tolta dall'import perché ferma: vale la posa di riposo
					var rest := sk.get_bone_rest(bone)
					_key(clip, track, type, offset, rest.origin / sk.motion_scale if type == Animation.TYPE_POSITION_3D else rest.basis.get_rotation_quaternion())
				else:
					for key in parts[i].track_get_key_count(found[i]):
						if i > 0 and key == 0:
							continue   # stessa posa dell'ultima chiave della parte prima
						_key(clip, track, type, offset + maxf(parts[i].track_get_key_time(found[i], key) - starts[i], 0.0) / scales[i], parts[i].track_get_key_value(found[i], key))
				offset += lengths[i]
	var prop := sk.find_bone(PROFILE.hand_bone)
	if args.size() > 5 and float(args[5]) != 0.0:
		var roll := clip.add_track(Animation.TYPE_ROTATION_3D)
		clip.track_set_path(roll, NodePath("%GeneralSkeleton:" + PROFILE.hand_bone))
		clip.rotation_track_insert_key(roll, 0.0, (sk.get_bone_rest(prop).basis * Basis(Vector3.UP, deg_to_rad(float(args[5])))).get_rotation_quaternion())
	_plant_like_idle(clip, model, sk)
	ResourceSaver.save(clip, args[0])

	# Misure: punto che colpisce = vertice dell'attrezzo più lontano lungo +X del Grip
	var item := (load(args[1]) as PackedScene).instantiate() as Node3D
	var to_grip := (item.get_node("Grip") as Node3D).transform.affine_inverse()
	var head := Vector3.ZERO
	for mesh: MeshInstance3D in item.find_children("*", "MeshInstance3D", true, false):
		for vertex: Vector3 in mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			var p := to_grip * (mesh.transform * vertex)
			if p.x > head.x:
				head = p
	var player := AnimationPlayer.new()
	model.add_child(player)
	player.root_node = player.get_path_to(model)
	var library := AnimationLibrary.new()
	library.add_animation(&"clip", clip)
	player.add_animation_library(&"", library)
	player.play(&"clip")
	var socket := PROFILE.hand_socket()
	var previous := Vector3.ZERO
	var fastest := 0.0
	var impact := 0.0
	var at := Vector3.ZERO
	var edge := Vector3.ZERO           # verso in cui guarda il lato che colpisce, all'impatto
	var time := 0.0
	var speeds: Array[float] = []
	var points: Array[Vector3] = []
	while time <= clip.length:
		player.seek(time, true)
		points.append(sk.get_bone_global_pose(prop) * socket * head)
		speeds.append(points[-1].distance_to(previous) / 0.005)
		previous = points[-1]
		time += 0.005
	speeds[0] = 0.0
	for i in speeds.size():
		fastest = maxf(fastest, speeds[i])
	var peak := speeds.find(fastest)
	for i in range(peak, speeds.size()):      # impatto: primo istante dopo il picco in cui la testa è quasi ferma
		if speeds[i] < 0.5:
			impact = i * 0.005
			at = points[i]
			player.seek(impact, true)
			edge = (sk.get_bone_global_pose(prop) * socket).basis.x
			break
	var begin := lengths[0]
	# il modello glTF guarda verso +Z, il gioco verso -Z: x e z cambiano segno
	print("WORK %s  %.2f s  tracce %d  | impact_time %.2f  chain_from %.2f  chain_at %.2f  | testa all'impatto: target_offset (%.2f, %.2f), altezza %.2f m, il filo guarda verso (%.2f, %.2f, %.2f), velocità massima %.1f m/s" % [
		args[0], clip.length, clip.get_track_count(), impact, begin, begin + lengths[1], -at.x, -at.z, at.y, -edge.x, edge.y, -edge.z, fastest])
	quit()


## Fusione di due clip con le stesse tracce e gli stessi tempi, campionata a 60 fotogrammi al secondo.
func _mix(a: Animation, b: Animation, weight: float) -> Animation:
	var mix := Animation.new()
	mix.length = a.length
	for track in a.get_track_count():
		var type := a.track_get_type(track)
		var other := b.find_track(a.track_get_path(track), type)
		if type != Animation.TYPE_POSITION_3D and type != Animation.TYPE_ROTATION_3D:
			continue
		var out := mix.add_track(type)
		mix.track_set_path(out, a.track_get_path(track))
		var last := a.track_get_key_time(track, a.track_get_key_count(track) - 1)
		var time := a.track_get_key_time(track, 0)
		while time < last + 0.0001:
			if type == Animation.TYPE_POSITION_3D:
				var p := a.position_track_interpolate(track, time)
				mix.position_track_insert_key(out, time, p.lerp(b.position_track_interpolate(other, time), weight) if other >= 0 else p)
			else:
				var q := a.rotation_track_interpolate(track, time)
				mix.rotation_track_insert_key(out, time, q.slerp(b.rotation_track_interpolate(other, time), weight) if other >= 0 else q)
			time += 1.0 / 60.0
	return mix


## Sposta (e gira) i piedi di tutta la clip di quanto il primo fotogramma dista dal fermo, e ricalcola le gambe con l'IK.
func _plant_like_idle(clip: Animation, model: Node3D, sk: Skeleton3D) -> void:
	var player := AnimationPlayer.new()
	model.add_child(player)
	player.root_node = player.get_path_to(model)
	var library := AnimationLibrary.new()
	library.add_animation(&"clip", clip)
	library.add_animation(&"idle", PROFILE.idle)
	player.add_animation_library(&"", library)
	var legs := {}
	for side: String in ["Left", "Right"]:
		legs[side] = [sk.find_bone(side + "UpperLeg"), sk.find_bone(side + "LowerLeg"), sk.find_bone(side + "Foot")]
	var shift := {}
	for source: String in ["idle", "clip"]:
		player.play(source)
		player.seek(0.0, true)
		for side: String in legs:
			var foot := sk.get_bone_global_pose(legs[side][2])
			if source == "idle":
				shift[side] = foot
			else:
				shift[side] = [shift[side].origin - foot.origin, (shift[side].basis * foot.basis.inverse()).orthonormalized()]
	var keys := []
	for i in ceili(clip.length * 60.0) + 1:
		var time := minf(i / 60.0, clip.length)
		player.seek(time, true)
		for side: String in legs:
			var bones: Array = legs[side]
			var hip := sk.get_bone_global_pose(bones[0])
			var knee := sk.get_bone_global_pose(bones[1])
			var foot := sk.get_bone_global_pose(bones[2])
			var goal: Vector3 = foot.origin + shift[side][0] - hip.origin
			var l1 := hip.origin.distance_to(knee.origin)
			var l2 := knee.origin.distance_to(foot.origin)
			var d := minf(goal.length(), l1 + l2 - 0.001)
			var axis := goal.normalized()
			var along := (l1 * l1 - l2 * l2 + d * d) / (2.0 * d)
			var bend := (Quaternion((foot.origin - hip.origin).normalized(), axis) * (knee.origin - hip.origin)).slide(axis).normalized()
			var to_knee := axis * along + bend * sqrt(maxf(l1 * l1 - along * along, 0.0))
			var thigh := Basis(Quaternion((knee.origin - hip.origin).normalized(), to_knee.normalized())) * hip.basis
			var shin := Basis(Quaternion((foot.origin - knee.origin).normalized(), (axis * d - to_knee).normalized())) * knee.basis
			var parent := sk.get_bone_global_pose(sk.get_bone_parent(bones[0])).basis
			keys.append([bones[0], time, parent.inverse() * thigh])
			keys.append([bones[1], time, thigh.inverse() * shin])
			keys.append([bones[2], time, shin.inverse() * shift[side][1] * foot.basis])
	player.free()
	for side: String in legs:
		for bone: int in legs[side]:
			var track := clip.find_track(NodePath("%GeneralSkeleton:" + sk.get_bone_name(bone)), Animation.TYPE_ROTATION_3D)
			for key in range(clip.track_get_key_count(track) - 1, -1, -1):
				clip.track_remove_key(track, key)
			for key: Array in keys:
				if key[0] == bone:
					clip.rotation_track_insert_key(track, key[1], (key[2] as Basis).orthonormalized().get_rotation_quaternion())


func _key(clip: Animation, track: int, type: int, time: float, value: Variant) -> void:
	if type == Animation.TYPE_POSITION_3D:
		clip.position_track_insert_key(track, time, value)
	else:
		clip.rotation_track_insert_key(track, time, value)
