extends SceneTree
## Cuoce le clip pesanti dei nemici grossi da clip che ci sono già, campionandole sul loro modello: lo stesso gesto con
## un altro tempo (carica lenta da leggere, colpo secco, ripresa) e piccole correzioni di posa. Niente crediti.
##   lord_smash = la picconata a due mani dei pacchetti Human a pugni chiusi: al colpo il busto si piega di più e il
##                bacino va avanti, coi piedi piantati.
##   lord_death = la caduta dei pacchetti Human col peso di un gigante, alzata perché resti sopra il terreno.
##   bear_slam  = `bear_rear_slam` (libreria Meshy): si alza di più sulle zampe dietro, cala, resta giù un attimo e
##                torna indietro una coppia di zampe alla volta.
##   bear_charge = il suo fermo mentre prepara la carica: arretra, abbassa la testa e raspa due volte.
## Stampa l'impatto (EnemyData.windup), misurato su mani o zampe.
##
## Godot --headless --path . --script tools/godot/bake_heavy_clips.gd [-- lord_smash bear_slam …]   (niente = tutte)

const PACK := "res://assets/third_party/human_pack/"
const LORD := "res://assets/creatures/lord/creature_lord_base_"
const BEAR := "res://assets/creatures/bear/creature_bear_base_"
const FPS := 30.0
## warp: istante nuovo → istante della clip di partenza. shift: istante → spostamento dell'osso radice (m, +Z = avanti).
## bend: istante → gradi in avanti, divisi tra le ossa di `bent`. turns: osso → la stessa tabella, solo per lui. planted: gambe (o paws:
## [spalla, piede] di una zampa) che restano dov'erano mentre il corpo si sposta. fade: s per lasciare la prima posa del fermo e per
## tornarci. cues: [secondo, cosa, osso], per Enemy.cue.
const RECIPES := {
	"lord_smash": {
		"model": LORD + "model_v01.glb", "source": PACK + "strike_mining.tres", "idle": PACK + "locomotion_idle01_guard.tres",
		"out": LORD + "smash_v01.tres", "fade": Vector2(0.25, 0.35),
		"warp": {0.0: 0.10, 0.55: 0.56, 1.05: 0.93, 1.24: 0.995, 1.35: 1.12, 1.80: 1.30, 2.50: 1.88},
		"shift": {0.0: Vector3.ZERO, 0.6: Vector3(0, 0, -0.06), 1.22: Vector3(0, 0, -0.10), 1.35: Vector3(0, 0, 0.30),
				1.80: Vector3(0, 0, 0.28), 2.30: Vector3.ZERO},
		"bend": {0.6: 0.0, 1.22: -6.0, 1.35: 16.0, 1.80: 14.0, 2.30: 0.0}, "bent": {"Spine": 0.5, "Chest": 0.5},
		"planted": ["Left", "Right"], "marks": ["LeftHand", "RightHand"],
	},
	"lord_death": {
		"model": LORD + "model_v01.glb", "source": PACK + "death_death01.tres", "idle": PACK + "locomotion_idle01_guard.tres",
		"out": LORD + "death_v01.tres", "fade": Vector2(0.25, 0.0),
		"warp": {0.0: 0.0, 0.70: 0.27, 1.15: 0.46, 1.45: 0.62, 1.70: 0.7666},
		"shift": {0.85: Vector3.ZERO, 1.15: Vector3(0, 0.22, 0)},
	},
	"bear_slam": {
		"model": BEAR + "model_v01.glb", "source": "bear_rear_slam", "idle": "bear_idle",
		"out": BEAR + "slam_v01.tres", "fade": Vector2(0.0, 0.65),
		"warp": {0.0: 0.0, 0.25: 0.09, 0.55: 0.24, 0.85: 0.40, 0.98: 0.50, 1.25: 0.60, 1.90: 0.66},
		"bend": {0.25: 0.0, 0.80: -16.0, 0.98: 6.0, 1.25: 0.0}, "bent": {"spine2": 0.5, "spine_03": 0.5, "neck_01": -0.6},
		"late": ["clavicle.R", "front*.R*", "rear*.L*"], "early": ["clavicle.L", "front*.L*", "rear*.R*"],
		"marks": ["frontToe.L", "frontToe.R"],
	},
	"bear_charge": {
		"model": BEAR + "model_v01.glb", "source": "bear_idle", "idle": "bear_idle",
		"out": BEAR + "charge_v01.tres", "fade": Vector2(0.0, 0.3), "warp": {0.0: 0.0, 1.4: 1.4},
		"shift": {0.0: Vector3.ZERO, 0.35: Vector3(0, -0.05, -0.20), 0.95: Vector3(0, -0.09, -0.28), 1.08: Vector3(0, -0.02, 0.14), 1.4: Vector3.ZERO},
		"paws": [["frontUpr.L", "frontFoot.L"], ["frontUpr.R", "frontFoot.R"], ["rearUpr.L", "rearFoot.L"], ["rearUpr.R", "rearFoot.R"]],
		"turns": {
			"neck_01": {0.0: 0.0, 0.35: 26.0, 0.95: 34.0, 1.08: 4.0}, "neck1": {0.0: 0.0, 0.35: 18.0, 0.95: 22.0, 1.08: 0.0},
			"head": {0.0: 0.0, 0.35: -16.0, 0.95: -34.0, 1.08: -8.0}, "jaw": {0.0: 0.0, 0.2: 20.0, 0.95: 30.0, 1.4: 0.0},
			"frontUpr.R": {0.0: 0.0, 0.18: -52.0, 0.36: 34.0, 0.54: -54.0, 0.74: 36.0, 0.92: 0.0},
			"frontLwr.R": {0.0: 0.0, 0.10: 62.0, 0.20: 34.0, 0.36: 0.0, 0.46: 66.0, 0.56: 34.0, 0.74: 0.0, 0.84: 40.0, 0.92: 0.0},
		},
		"cues": [[0.26, &"scrape", &"frontToe.R"], [0.63, &"scrape", &"frontToe.R"]],
	},
}


func _init() -> void:
	_bake.call_deferred()


func _bake() -> void:
	var names: Array = OS.get_cmdline_user_args()
	for recipe_name: String in (RECIPES.keys() if names.is_empty() else names):
		_cook(recipe_name, RECIPES[recipe_name])
	quit()


func _cook(recipe_name: String, r: Dictionary) -> void:
	var model := (load(r.model) as PackedScene).instantiate() as Node3D
	root.add_child(model)
	var sk: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0]
	var players := model.find_children("*", "AnimationPlayer", true, false)
	var player: AnimationPlayer
	if players.is_empty():
		player = AnimationPlayer.new()
		model.add_child(player)
		player.root_node = player.get_path_to(model)
	else:
		player = players[0]
	var library := AnimationLibrary.new()
	for key: String in ["source", "idle"]:
		library.add_animation(key, load(r[key]) if str(r[key]).begins_with("res://") else player.get_animation(r[key]))
	player.add_animation_library(&"bake", library)

	player.play(&"bake/idle")
	player.seek(0.0, true)
	var rest: Array[Transform3D] = []
	for b in sk.get_bone_count():
		rest.append(sk.get_bone_pose(b))

	# ossa mosse dalla clip di partenza; di posizione conta solo quella che cambia (la radice)
	var source := library.get_animation(&"source")
	var turned: Array[int] = []
	var moved := -1
	var prefix := ""
	for track in source.get_track_count():
		var path := str(source.track_get_path(track))
		var bone := sk.find_bone(path.get_slice(":", 1))
		if bone < 0:
			continue
		prefix = path.get_slice(":", 0) + ":"
		if source.track_get_type(track) == Animation.TYPE_ROTATION_3D:
			turned.append(bone)
		elif source.track_get_type(track) == Animation.TYPE_POSITION_3D and (moved < 0 or sk.get_bone_parent(bone) < 0):
			moved = bone

	for bone_name: String in r.get("bent", {}).keys() + r.get("turns", {}).keys() + r.get("paws", []).reduce(func(all: Array, paw: Array) -> Array: return all + paw, []):
		# l'import toglie le tracce ferme: l'osso piegato può non averne
		if not sk.find_bone(bone_name) in turned:
			turned.append(sk.find_bone(bone_name))

	var warp: Dictionary = r.warp
	var length: float = warp.keys()[-1]
	var fade: Vector2 = r.fade
	var count := int(length * FPS) + 1
	var turns := {}
	var shifts: Array[Vector3] = []
	player.play(&"bake/source")
	for i in count:
		var time := i / FPS
		sk.reset_bone_poses()                  # le ossa senza traccia ripartono da ferme, non dalla correzione di prima
		player.seek(_warped(warp, time), true)
		_adjust(sk, r, moved, time)
		for bone in turned:
			var back := maxf(_out(0.0, fade.x, time), _in(sk.get_bone_name(bone), r, length, time))
			if not turns.has(bone):
				turns[bone] = [] as Array[Quaternion]
			turns[bone].append(sk.get_bone_pose_rotation(bone).slerp(rest[bone].basis.get_rotation_quaternion(), back))
		var home := maxf(_out(0.0, fade.x, time), _in("", r, length, time))
		shifts.append(sk.get_bone_pose_position(moved).lerp(rest[moved].origin, home) / sk.motion_scale)

	var clip := Animation.new()
	clip.length = length
	for bone: int in turns:
		var track := clip.add_track(Animation.TYPE_ROTATION_3D)
		clip.track_set_path(track, prefix + sk.get_bone_name(bone))
		var values: Array[Quaternion] = turns[bone]
		var still := values.all(func(q: Quaternion) -> bool: return q.angle_to(values[0]) < 0.003)
		for i in (1 if still else count):
			clip.rotation_track_insert_key(track, i / FPS, values[i])
	var hips := clip.add_track(Animation.TYPE_POSITION_3D)
	clip.track_set_path(hips, prefix + sk.get_bone_name(moved))
	for i in count:
		clip.position_track_insert_key(hips, i / FPS, shifts[i])
	if r.has("cues"):
		clip.set_meta(&"cues", r.cues)
	var error := ResourceSaver.save(clip, r.out)
	library.add_animation(&"out", clip)
	print("CLIP %s err=%d  %.2f s  tracce %d%s" % [recipe_name, error, length, clip.get_track_count(),
			_impact(player, sk, r.marks, length) if r.has("marks") else ""])
	model.free()


## 1 → 0 mentre lascia la posa del fermo.
func _out(from: float, to: float, time: float) -> float:
	return 1.0 - smoothstep(from, to, time) if to > from else 0.0


## 0 → 1 mentre torna alla posa del fermo: le zampe di `early` prima, quelle di `late` dopo.
func _in(bone_name: String, r: Dictionary, length: float, time: float) -> float:
	var span: float = r.fade.y
	if span <= 0.0:
		return 0.0
	var from := length - span
	var to := length
	if r.get("early", []).any(func(p: String) -> bool: return bone_name.match(p)):
		to -= span * 0.4
	elif r.get("late", []).any(func(p: String) -> bool: return bone_name.match(p)):
		from += span * 0.4
	return smoothstep(from, to, time)


## Istante della clip di partenza, con gli angoli del tempo arrotondati (media su ±0,03 s).
func _warped(warp: Dictionary, time: float) -> float:
	var total := 0.0
	for k in 5:
		var t := clampf(time + (k - 2) * 0.015, 0.0, warp.keys()[-1])
		var before: float = warp.keys()[0]
		for at: float in warp:
			if t <= at:
				total += remap(t, before, at, warp[before], warp[at]) if at > before else float(warp[at])
				break
			before = at
	return total / 5.0


## Valore di una tabella istante → valore, con passaggi morbidi; fuori dalla tabella vale il primo o l'ultimo.
func _table(table: Dictionary, time: float) -> Variant:
	var before: float = table.keys()[0]
	for at: float in table:
		if time <= at:
			return lerp(table[before], table[at], smoothstep(before, at, time)) if at > before else table[at]
		before = at
	return table[before]


## Le correzioni di posa: radice spostata, busto piegato, piedi rimessi dov'erano.
func _adjust(sk: Skeleton3D, r: Dictionary, moved: int, time: float) -> void:
	var ankles := {}
	for side: String in r.get("planted", []):
		ankles[side] = sk.get_bone_global_pose(sk.find_bone(side + "Foot"))
	var feet: Array = r.get("paws", []).map(func(paw: Array) -> Transform3D: return sk.get_bone_global_pose(sk.find_bone(paw[1])))
	if r.has("shift"):
		sk.set_bone_pose_position(moved, sk.get_bone_pose_position(moved) + (_table(r.shift, time) as Vector3))
	if r.has("bend"):
		for bone_name: String in r.bent:
			_tilt(sk, bone_name, float(_table(r.bend, time)) * r.bent[bone_name])
	for i in feet.size():
		_swing(sk, sk.find_bone(r.paws[i][0]), sk.find_bone(r.paws[i][1]), feet[i])
	for bone_name: String in r.get("turns", {}):
		_tilt(sk, bone_name, _table(r.turns[bone_name], time))
	for side: String in ankles:
		_plant(sk, side, ankles[side])


## Una zampa ha troppe ossa per `_plant`: gira tutta dalla spalla verso dov'era il piede (`was`), che resta piatto.
func _swing(sk: Skeleton3D, upper: int, foot: int, was: Transform3D) -> void:
	var hip := sk.get_bone_global_pose(upper).origin
	_aim(sk, upper, sk.get_bone_global_pose(foot).origin - hip, was.origin - hip)
	_face_as(sk, foot, was)


## Piega un osso in avanti di `degrees`.
func _tilt(sk: Skeleton3D, bone_name: String, degrees: float) -> void:
	var bone := sk.find_bone(bone_name)
	var axis := (sk.get_bone_global_pose(bone).basis.inverse() * Vector3.RIGHT).normalized()
	sk.set_bone_pose_rotation(bone, sk.get_bone_pose_rotation(bone) * Quaternion(axis, deg_to_rad(degrees)))


## Gamba a due ossa: la caviglia torna in `ankle`, il ginocchio resta dalla sua parte.
func _plant(sk: Skeleton3D, side: String, ankle: Transform3D) -> void:
	var upper := sk.find_bone(side + "UpperLeg")
	var lower := sk.find_bone(side + "LowerLeg")
	var foot := sk.find_bone(side + "Foot")
	var hip := sk.get_bone_global_pose(upper).origin
	var knee := sk.get_bone_global_pose(lower).origin
	var thigh := hip.distance_to(knee)
	var shin := knee.distance_to(sk.get_bone_global_pose(foot).origin)
	var to := ankle.origin - hip
	var reach := minf(to.length(), thigh + shin - 0.002)
	var dir := to.normalized()
	var along := (thigh * thigh - shin * shin + reach * reach) / (2.0 * reach)
	var outward := (knee - hip).slide(dir).normalized()
	var new_knee := hip + dir * along + outward * sqrt(maxf(thigh * thigh - along * along, 0.0))
	_aim(sk, upper, knee - hip, new_knee - hip)
	_aim(sk, lower, sk.get_bone_global_pose(foot).origin - new_knee, hip + dir * reach - new_knee)
	_face_as(sk, foot, ankle)


## Un osso girato nel mondo com'era.
func _face_as(sk: Skeleton3D, bone: int, was: Transform3D) -> void:
	var parent := sk.get_bone_global_pose(sk.get_bone_parent(bone)).basis.get_rotation_quaternion()
	sk.set_bone_pose_rotation(bone, parent.inverse() * was.basis.get_rotation_quaternion())


## Gira un osso (nello spazio dello scheletro) da una direzione a un'altra.
func _aim(sk: Skeleton3D, bone: int, from: Vector3, to: Vector3) -> void:
	var turn := Quaternion(from.normalized(), to.normalized()) * sk.get_bone_global_pose(bone).basis.get_rotation_quaternion()
	var parent := sk.get_bone_global_pose(sk.get_bone_parent(bone)).basis.get_rotation_quaternion()
	sk.set_bone_pose_rotation(bone, parent.inverse() * turn)


## L'istante in cui mani o zampe, dopo la discesa più veloce, si fermano; e dove.
func _impact(player: AnimationPlayer, sk: Skeleton3D, marks: Array, length: float) -> String:
	const STEP := 0.01
	player.play(&"bake/out")
	var points: Array[Vector3] = []
	var time := 0.0
	while time <= length:
		player.seek(time, true)
		var middle := Vector3.ZERO
		for mark: String in marks:
			middle += sk.get_bone_global_pose(sk.find_bone(mark)).origin / marks.size()
		points.append(middle)
		time += STEP
	var peak := 1
	for i in range(1, points.size()):
		if points[i - 1].y - points[i].y > points[peak - 1].y - points[peak].y:
			peak = i
	var fastest := points[peak - 1].y - points[peak].y
	for i in range(peak, points.size()):
		if points[i - 1].y - points[i].y < fastest * 0.25:
			return "  | impatto a %.2f s (scende a %.1f m/s), a %.2f m da terra e %.2f m avanti" % [i * STEP, fastest / STEP, points[i].y, points[i].z]
	return "  | impatto non trovato"
