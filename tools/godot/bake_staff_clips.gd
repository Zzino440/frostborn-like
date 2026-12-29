extends SceneTree
## Cuoce i gesti del bastone del mago sul corpo del PG (docs/combat.md → «Il Veggente»): i tre colpi della catena, il Cerchio di braci e
## il Passo di cenere, scritti a pose chiave con gesture_rig.gd. Partono e tornano nel fermo col bastone (bake_staff.gd, da lanciare
## prima). Niente crediti, niente Blender.
##   timeout 60 Godot_Game_Engine_4.7.2_console.exe --headless --path . --script tools/godot/bake_staff_clips.gd [-- --only=cast_a,ring]
## Qui si dice dove va il bastone, non la mano: `held(pugno, verso della brace)`, in metri, coi piedi nell'origine, +X la sua sinistra,
## +Z davanti. Come girare la mano attorno all'asta e dove tenere il gomito li sceglie `_ease`: la presa più comoda per il polso, senza
## giravolte fra una posa e l'altra. Il pugno sta a 1,085 m dal puntale e a 0,48 dalla brace: sotto c'è più di un metro d'asta, che deve
## passare di fianco al corpo e non dentro. `haft` = quando tiene l'asta anche la sinistra: [da, a]; a che altezza lo sceglie lo script.
## Stampa quanto manca alle mani, quanto lavora il polso (oltre 70 / 40 gradi si vede) e quanto è vicina l'asta al busto.

const Rig := preload("res://tools/godot/gesture_rig.gd")
const PROFILE := "res://assets/characters/human/body/char_body_base_male_profile.tres"
const OUT := "res://assets/characters/human/poses/clip_staff_%s.tres"
const PALM := Vector3(0.00482, 0.08904, 0.0228)   ## bake_staff.gd
const HANDLE := 0.043                  ## diametro delle due impugnature
const REST_CURL := 0.62                ## quanto si chiudono le dita su quello spessore
const BUTT := 1.085                    ## metri di asta sotto il pugno
const TRUNK := 0.20                    ## metri dalla linea bacino–petto a cui l'asta tocca la veste
const HOLD_EASE := 0.10                ## secondi in cui la sinistra arriva sull'asta e la lascia

var _rig: RefCounted
var _sk: Skeleton3D
var _body: BodyProfile
var _grip := {}                        ## lato → il pugno nello spazio della mano, +Y lungo l'asta verso la brace, +X le nocche


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var only: PackedStringArray = []
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			only = arg.trim_prefix("--only=").split(",", false)
	_body = load(PROFILE)
	var model := _body.scene.instantiate() as Node3D
	root.add_child(model)
	_sk = model.get_node("%GeneralSkeleton")
	for s: String in ["r", "l"]:
		var side := -1.0 if s == "r" else 1.0
		_grip[s] = Transform3D(Basis(Vector3(0, side, 0), Vector3(-side, 0, 0), Vector3(0, 0, 1)), Vector3(-side * PALM.x, PALM.y, PALM.z) * _sk.motion_scale * _body.hand_scale) \
				* Transform3D(_body.hand_socket().basis, Vector3(0, 0, (HANDLE - _body.grip_closed_diameter) / 2.0))
	_rig = Rig.new(model, _body.staff_idle)
	var recipes := gestures()
	for name: String in recipes:
		if only and not name in only:
			continue
		var it: Dictionary = recipes[name]
		var clip: Animation = _rig.bake(it.keys[-1][0], _rig.play(_ease(_metres(it.keys)), it.get("hits", []), it.get("tense", [])), it.get("into", 0.10), it.get("back", 0.25), false, 60.0)
		clip.resource_name = "staff_" + name
		if it.has("haft"):
			_two_hands(model, clip, it.haft)
		clip.set_meta(&"impact", it.impact)
		var path := OUT % name
		var error := ResourceSaver.save(clip, path)
		print("CLIP %-7s impatto %.2f  %s  %d KB%s" % [name, it.impact, _rig.report, FileAccess.get_file_as_bytes(path).size() / 1024, "" if error == OK else "  ERRORE %d" % error])
		_judge(model, clip)
	model.free()
	quit()


## Bacino e piedi scritti in metri: il corpo delle chiavi (Rig.LORD) è più grande.
func _metres(keys: Array) -> Array:
	return keys.map(func(key: Array) -> Array:
		var out := {rc = REST_CURL}
		for handle: String in key[1]:
			var value: Variant = key[1][handle]
			out[handle] = value / _rig.unit if handle in ["p", "rf", "lf"] and value is Vector3 else value
		return [key[0], out])


## Di ogni posa col bastone (`staff`) sceglie come sta girata la mano attorno all'asta e, di poco, il gomito: la somma più piccola fra
## quanto si piega il polso, quanto gira l'avambraccio e quanto la mano ruota in più dell'asta da una posa all'altra.
func _ease(keys: Array) -> Array:
	var plain := keys.map(func(key: Array) -> Array:
		var it: Dictionary = (key[1] as Dictionary).duplicate()
		var staff: Array = it.get("staff", [])
		it.erase("staff")
		return [key[0], it.merged(_hand("r", staff[0], staff[1], 0.0)) if staff else it])
	var play: Callable = _rig.play(plain)
	var idle: Quaternion = _rig._home.rg.turn
	var steps := []                        # di ogni posa: [costo fin qui, costo suo, da quale scelta viene, giro della mano, giro del gomito, com'è girata la mano]
	for i in keys.size():
		var staff: Array = keys[i][1].get("staff", [])
		var row := []
		if staff.is_empty():
			row.append([0.0, 0.0, -1, 0.0, 0.0, idle])
		else:
			var c: Dictionary = play.call(keys[i][0])
			var pole: Vector3 = c.re
			for turn in range(-180, 180, 10):
				var hand := _hand("r", staff[0], staff[1], turn)
				var best := [INF, 0.0]
				for swing in [-40, -20, 0, 20, 40]:
					var cost := _strain(c, hand, pole, swing) + pow(swing / 60.0, 2.0) * 0.5
					if cost < best[0]:
						best = [cost, swing]
				row.append([0.0, best[0], -1, turn, best[1], hand.rg.turn])
		for choice: Array in row:
			var least := 0.0 if steps.is_empty() else INF
			for j in (steps[-1] as Array).size() if steps else 0:
				var from: Array = steps[-1][j]
				var way: float = from[0] + pow(rad_to_deg((from[5] as Quaternion).angle_to(choice[5])) / 100.0, 2.0)
				if way < least:
					least = way
					choice[2] = j
			choice[0] = least + choice[1]
		steps.append(row)
	var at := 0
	for i in range(keys.size() - 1, -1, -1):
		var choice: Array = steps[i][at]
		var staff: Array = keys[i][1].get("staff", [])
		if staff:
			var c: Dictionary = play.call(keys[i][0])
			(plain[i][1] as Dictionary).merge(_hand("r", staff[0], staff[1], choice[3]), true)
			plain[i][1].re = _swung(c, plain[i][1], c.re, choice[4])
			_strain(c, plain[i][1], c.re, choice[4])
		at = maxi(choice[2], 0)
	return plain


## Il gomito girato di `swing` gradi attorno alla linea spalla–mano.
func _swung(c: Dictionary, hand: Dictionary, pole: Vector3, swing: float) -> Vector3:
	var chest: Dictionary = _rig._chest(c)
	var line: Vector3 = (chest.turn as Quaternion).inverse() * ((hand.rh.metres as Vector3) - _rig._shoulder("r", chest))
	return pole.rotated(line.normalized(), deg_to_rad(swing))


## Quanto è scomoda quella posa per il braccio destro: 1 = al limite.
func _strain(c: Dictionary, hand: Dictionary, pole: Vector3, swing: float) -> float:
	var posed := c.duplicate()
	posed.rh = {arm = Vector3.FORWARD, world = hand.rh.metres, held = 1.0}
	posed.rg = {near = Quaternion.IDENTITY, world = hand.rg.turn, held = 1.0}
	posed.re = _swung(c, hand, pole, swing)
	_rig._spin.clear()
	_rig._pose(posed, 0.0)
	var wrist: int = _rig._b.RightHand
	var bend := _bend(_rig._at[wrist] - _rig._at[_rig._b.RightLowerArm], _rig._turn[wrist])
	return pow(bend.x / 60.0, 2.0) + pow(bend.y / 30.0, 2.0) + pow(rad_to_deg(_rig._spin[wrist]) / 95.0, 2.0) + pow(_rig._at[wrist].distance_to(hand.rh.metres) / 0.03, 2.0)


## Polso piegato (verso palmo o dorso, di lato), gradi.
static func _bend(fore: Vector3, hand: Quaternion) -> Vector2:
	var f := hand.inverse() * fore
	return Vector2(rad_to_deg(atan2(f.z, f.y)), rad_to_deg(atan2(f.x, f.y)))


# --- scorciatoie --------------------------------------------------------------------------------------------------------------------------

static func v(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, y, z)


## La destra che tiene il bastone lì: il pugno, e verso dove sta la brace.
static func held(fist: Vector3, up: Vector3) -> Array:
	return [fist, up.normalized()]


## La mano che stringe l'asta in `fist`: `turn` = gradi attorno all'asta, 0 = le nocche davanti (o in su, se l'asta è in piano).
func _hand(s: String, fist: Vector3, up: Vector3, turn: float) -> Dictionary:
	var face := (Vector3.BACK if absf(up.z) < 0.8 else Vector3.UP).slide(up).normalized().rotated(up, deg_to_rad(turn))
	var hand := Transform3D(Basis(face, up, face.cross(up)), fist) * (_grip[s] as Transform3D).affine_inverse()
	var rest := _sk.get_bone_global_rest(_sk.find_bone("RightHand" if s == "r" else "LeftHand")).basis
	return {s + "h": {metres = hand.origin}, s + "g": {turn = (hand.basis.orthonormalized() * rest.inverse()).get_rotation_quaternion(), held = 1.0}}


## La sinistra aperta verso il bersaglio.
func open_hand(yaw: float, up: float, long: float, curl := 0.25) -> Dictionary:
	return {lh = Rig.arm(yaw, up, long), lg = Rig.turned(v(-0.15, 0.95, 0.35), v(-0.1, -0.35, 0.95)), lc = curl}


func with(a: Dictionary, b: Dictionary) -> Dictionary:
	return a.merged(b, true)


# --- la sinistra sull'asta ----------------------------------------------------------------------------------------------------------------

## Dove dice `spans` la sinistra tiene l'asta sotto la destra: ci arriva e la lascia in HOLD_EASE. L'altezza è quella a cui arriva sempre,
## la più bassa possibile (le mani larghe danno più forza).
func _two_hands(model: Node3D, clip: Animation, spans: Array) -> void:
	var player := _player(model, clip)
	var arm := [&"LeftUpperArm", &"LeftLowerArm", &"LeftHand"].map(func(bone: StringName) -> int: return _sk.find_bone(bone))
	var right := _sk.find_bone(&"RightHand")
	var prop := _sk.find_bone(&"B-handProp.R")
	var count := roundi(clip.length * 60.0)
	var most := _sk.get_bone_rest(arm[1]).origin.length() + _sk.get_bone_rest(arm[2]).origin.length()
	var keys := {}
	for span: Array in spans:
		var best := [INF, 0.0]
		for step in range(18, 46, 2):
			var worst := 0.0
			for i in range(int(span[0] * 60.0), int(span[1] * 60.0) + 1):
				player.seek(i / 60.0, true)
				var goal := _left_hold(_sk.get_bone_global_pose(arm[2]), _haft(right, prop), step / 100.0)
				worst = maxf(worst, goal.origin.distance_to(_sk.get_bone_global_pose(arm[0]).origin) - most * 0.985)
			var cost := maxf(worst, 0.0) - step / 100000.0
			if cost < best[0]:
				best = [cost, step / 100.0]
		span.resize(3)
		span[2] = best[1]
	for i in count + 1:
		var t := clip.length * i / count
		player.seek(t, true)
		var free := _sk.get_bone_global_pose(arm[2])
		for span: Array in spans:
			var share := smoothstep(span[0] - HOLD_EASE, span[0], t) * (1.0 - smoothstep(span[1], span[1] + HOLD_EASE, t))
			if share <= 0.0:
				continue
			var on := _left_hold(free, _haft(right, prop), span[2])
			HaftBlend.reach(_sk, arm[0], arm[1], arm[2], free.interpolate_with(on, share))
			if share == 1.0 and _sk.get_bone_global_pose(arm[2]).origin.distance_to(on.origin) > _missed[0]:
				_missed = [_sk.get_bone_global_pose(arm[2]).origin.distance_to(on.origin), t, span[2]]
		for bone: int in arm:
			var q := _sk.get_bone_pose_rotation(bone)
			var list: Array = keys.get_or_add(bone, [])
			list.append(q if list.is_empty() or q.dot(list[-1]) > 0.0 else -q)
	for bone: int in keys:
		var track := clip.find_track(NodePath("%GeneralSkeleton:" + _sk.get_bone_name(bone)), Animation.TYPE_ROTATION_3D)
		while clip.track_get_key_count(track) > 0:
			clip.track_remove_key(track, 0)
		for i in count + 1:
			clip.rotation_track_insert_key(track, clip.length * i / count, keys[bone][i])
	player.free()


## La mano sinistra come sta, girata quanto basta per chiudersi sull'asta `low` metri sotto la destra.
func _left_hold(free: Transform3D, haft: Transform3D, low: float) -> Transform3D:
	var fist := free * (_grip.l as Transform3D)
	var turn := Basis(Quaternion(fist.basis.y.normalized(), haft.basis.y.normalized())) * free.basis
	return Transform3D(turn, haft * v(0.0, -low, 0.0) - turn * (_grip.l as Transform3D).origin)


var _missed := [0.0, 0.0, 0.0]            ## quanto manca alla sinistra per toccare l'asta, quando, e a che altezza la tiene


func _haft(right: int, prop: int) -> Transform3D:
	var pose := _sk.get_bone_pose(prop)
	pose.origin *= _body.hand_scale
	return _sk.get_bone_global_pose(right) * pose * Transform3D(_body.hand_socket().basis, Vector3(0, 0, (HANDLE - _body.grip_closed_diameter) / 2.0))


func _player(model: Node3D, clip: Animation) -> AnimationPlayer:
	var player := AnimationPlayer.new()
	model.add_child(player)
	player.root_node = player.get_path_to(model)
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	player.add_animation_library(&"", AnimationLibrary.new())
	player.get_animation_library(&"").add_animation(&"x", clip)
	player.play(&"x")
	return player


## Quanto lavora il polso destro e dove l'asta entra nel busto o nel terreno.
func _judge(model: Node3D, clip: Animation) -> void:
	var player := _player(model, clip)
	var right := _sk.find_bone(&"RightHand")
	var worst := {flex = [0.0, 0.0], side = [0.0, 0.0]}
	var near := [9.0, 0.0]
	var low := [9.0, 0.0]
	for i in roundi(clip.length * 30.0) + 1:
		var t := i / 30.0
		player.seek(t, true)
		var hand := _sk.get_bone_global_pose(right)
		var bend := _bend(hand.origin - _sk.get_bone_global_pose(_sk.find_bone(&"RightLowerArm")).origin, hand.basis.get_rotation_quaternion())
		for it: Array in [["flex", bend.x], ["side", bend.y]]:
			if absf(it[1]) > absf(worst[it[0]][0]):
				worst[it[0]] = [it[1], t]
		var haft := _haft(right, _sk.find_bone(&"B-handProp.R"))
		var butt := haft * v(0, -BUTT, 0)
		var line := Geometry3D.get_closest_points_between_segments(haft * v(0, 0.35, 0), butt, _sk.get_bone_global_pose(_sk.find_bone(&"Hips")).origin - v(0, 0.35, 0), _sk.get_bone_global_pose(_sk.find_bone(&"Head")).origin)
		var off := line[0].distance_to(line[1])
		if off < near[0]:
			near = [off, t]
		if minf(butt.y, (haft * v(0, 0.6, 0)).y) < low[0]:
			low = [minf(butt.y, (haft * v(0, 0.6, 0)).y), t]
	print("     polso %d° a %.2f, di lato %d° a %.2f · asta dal busto %.2f m a %.2f%s · punto più basso %.2f a %.2f · sinistra dall'asta %.3f a %.2f (%.2f sotto)" % [worst.flex[0], worst.flex[1],
			worst.side[0], worst.side[1], near[0], near[1], "  DENTRO" if near[0] < TRUNK else "", low[0], low[1], _missed[0], _missed[1], _missed[2]])
	_missed = [0.0, 0.0, 0.0]
	player.free()


# --- i gesti ------------------------------------------------------------------------------------------------------------------------------

func gestures() -> Dictionary:
	var out := {}

	# 1 · sferzata: il bastone va indietro sopra la spalla destra, la sinistra apre verso il bersaglio; passo e frustata in avanti
	out.cast_a = {impact = 0.50, hits = [[0.52, 0.35]], keys = [
		[0.0, {}],
		[0.14, {p = v(-0.02, -0.02, -0.03), pr = v(-8, 1, 0), c = v(-10, -1, 0), h = v(0, 1, 0), staff = held(v(-0.37, 1.24, 0.17), v(-0.10, 0.97, -0.20)), re = v(-0.7, -0.6, -0.4), lh = Rig.arm(20, -40, 0.72), lc = 0.4}],
		[0.33, with({p = v(-0.05, -0.05, -0.09), pr = v(-22, 0, -2), c = v(-26, -7, -3), h = v(0, 1, 0), staff = held(v(-0.41, 1.54, -0.06), v(-0.26, 0.72, -0.64)), re = v(-0.9, 0.1, -0.3), rs = 6.0,
				lf = v(0.01, 0.07, 0.09), lt = Vector2(4, -8), rt = Vector2(-14, 0)}, open_hand(6, -2, 0.90))],
		[0.42, {p = v(-0.01, -0.07, 0.03), pr = v(-8, 7, 0), c = v(-8, 4, 0), staff = held(v(-0.40, 1.50, 0.22), v(-0.14, 0.96, 0.10)), lf = v(0.02, 0.03, 0.26)}],
		[0.50, with({p = v(0.02, -0.10, 0.14), pr = v(9, 10, 2), c = v(15, 14, 2), h = v(0, 6, 0), staff = held(v(-0.25, 1.17, 0.55), v(0.10, 0.37, 0.92)), re = v(-0.8, -0.3, -0.4), rs = 0.0,
				lf = v(0.03, 0, 0.30), lt = Vector2(6, 0), rt = Vector2(-10, 20)}, open_hand(58, -26, 0.72, 0.45))],
		[0.60, {p = v(0.03, -0.12, 0.17), pr = v(15, 12, 2), c = v(23, 18, 3), h = v(2, 9, 0), staff = held(v(-0.15, 1.01, 0.56), v(0.34, 0.05, 0.94)), rt = Vector2(-6, 28), lh = Rig.arm(84, -34, 0.68)}],
		[0.74, {p = v(0.03, -0.11, 0.16), pr = v(17, 11, 2), c = v(26, 16, 3), staff = held(v(-0.09, 0.98, 0.53), v(0.46, -0.04, 0.88))}],
		[0.96, {p = v(0.01, -0.06, 0.08), pr = v(5, 5, 0), c = v(8, 6, 0), h = v(0, 2, 0), staff = held(v(-0.28, 1.10, 0.40), v(0.10, 0.80, 0.58)), lf = v(0.02, 0.05, 0.14), lt = Vector2(2, 6), rt = Vector2(0, 6), lh = null, lg = null, lc = 0.8}],
		[1.25, {}]]}

	# 2 · rovescio: la brace passa sopra la spalla sinistra e torna in avanti da quella parte
	out.cast_b = {impact = 0.50, hits = [[0.52, 0.35]], keys = [
		[0.0, {}],
		[0.16, {p = v(0.03, -0.09, 0.08), pr = v(16, 6, 1), c = v(24, 8, 2), h = v(0, 3, 0), staff = held(v(0.0, 1.08, 0.44), v(0.62, 0.30, 0.72)), re = v(-0.8, -0.4, -0.2), lf = v(0.03, 0, 0.30), lt = Vector2(6, 0), rt = Vector2(-4, 14), lh = Rig.arm(40, -30, 0.55), lc = 0.4}],
		[0.33, {p = v(0.04, -0.07, -0.02), pr = v(24, 1, 3), c = v(34, -3, 4), h = v(4, 0, 0), staff = held(v(0.09, 1.36, 0.30), v(0.60, 0.68, -0.42)), re = v(-0.5, 0.2, 0.4), lh = Rig.arm(28, -12, 0.50), lf = v(0.03, 0, 0.30), rt = Vector2(-4, 4)}],
		[0.42, {p = v(0.02, -0.08, 0.05), pr = v(10, 5, 1), c = v(14, 4, 1), staff = held(v(-0.10, 1.36, 0.53), v(0.52, 0.72, 0.44))}],
		[0.50, with({p = v(-0.01, -0.10, 0.14), pr = v(-7, 9, -2), c = v(-10, 12, -2), h = v(0, 5, 0), staff = held(v(-0.32, 1.18, 0.56), v(0.02, 0.37, 0.93)), re = v(-0.8, -0.4, -0.2), rt = Vector2(-10, 22)}, open_hand(62, -22, 0.74, 0.35))],
		[0.60, {p = v(-0.02, -0.11, 0.15), pr = v(-14, 10, -2), c = v(-20, 13, -3), h = v(-2, 7, 0), staff = held(v(-0.42, 1.11, 0.47), v(-0.26, 0.15, 0.95)), rt = Vector2(-10, 26), lh = Rig.arm(72, -28, 0.76)}],
		[0.74, {p = v(-0.02, -0.10, 0.13), pr = v(-15, 9, -2), c = v(-22, 11, -3), staff = held(v(-0.47, 1.10, 0.38), v(-0.33, 0.16, 0.93))}],
		[0.84, {staff = held(v(-0.43, 1.10, 0.38), v(-0.12, 0.42, 0.90))}],
		[0.96, {p = v(0, -0.05, 0.06), pr = v(-5, 4, 0), c = v(-6, 4, 0), h = v(0, 1, 0), staff = held(v(-0.37, 1.12, 0.33), v(0.0, 0.90, 0.40)), lf = v(0.02, 0.05, 0.13), lt = Vector2(2, 6), rt = Vector2(0, 4), lh = null, lg = null, lc = 0.8}],
		[1.22, {}]]}

	# Nei gesti col bastone in alto l'asta pende di qualche centimetro in fuori: il cappuccio del cervo ha i palchi (larghi 27 cm per parte, alti fino a 2,2 m).
	# 3 · a due mani dall'alto: il fuoco si raccoglie sopra la testa un attimo, poi cala tutto in avanti
	out.cast_c = {impact = 0.70, hits = [[0.72, 0.9]], tense = [[0.38, 0.55]], haft = [[0.32, 0.98]], keys = [
		[0.0, {}],
		[0.16, {p = v(-0.01, -0.09, 0.06), pr = v(-10, 7, -1), c = v(-14, 9, -2), h = v(0, 3, 0), staff = held(v(-0.42, 1.18, 0.38), v(0.04, 0.55, 0.82)), re = v(-0.8, -0.3, -0.3), lf = v(0.03, 0, 0.30), lt = Vector2(6, 0), rt = Vector2(-8, 14), lh = Rig.arm(-22, -30, 0.80), lg = Rig.turned(v(-0.8, 0.1, 0.6), v(-0.55, -0.2, -0.8)), lc = 0.3}],
		[0.38, {p = v(-0.02, -0.03, -0.07), pr = v(-10, -4, 0), c = v(-12, -13, 0), h = v(0, -7, 0), staff = held(v(-0.29, 1.79, 0.11), v(-0.20, 0.76, -0.62)), re = v(-0.8, 0.5, 0.3), rs = 12.0, ls = 10.0,
				lh = Rig.near(-0.30, 2.15, 0.44), lg = Rig.turned(v(-0.5, 0.75, 0.4), v(-0.75, -0.3, -0.5)), le = v(0.5, 0.0, 0.8), lc = 0.85, lf = v(0.02, 0.06, 0.14), lt = Vector2(4, -6), rt = Vector2(-10, 0)}],
		[0.55, {p = v(-0.02, -0.04, -0.09), pr = v(-11, -6, 0), c = v(-12, -16, 0), h = v(0, -9, 0), staff = held(v(-0.29, 1.82, 0.05), v(-0.20, 0.68, -0.70)), lf = v(0.02, 0.08, 0.16)}],
		[0.63, {p = v(0.0, -0.08, 0.06), pr = v(-7, 6, 0), c = v(-9, 2, 0), h = v(0, 2, 0), staff = held(v(-0.27, 1.60, 0.42), v(0.04, 0.94, 0.33)), re = v(-0.8, 0.0, 0.0), rs = 6.0, ls = 4.0, lf = v(0.03, 0.02, 0.34)}],
		[0.70, {p = v(0.01, -0.16, 0.20), pr = v(-2, 14, 0), c = v(-6, 24, 0), h = v(0, 10, 0), staff = held(v(-0.24, 1.13, 0.60), v(0.14, 0.26, 0.955)), re = v(-0.8, -0.3, -0.3), rs = 0.0, ls = 0.0,
				lh = Rig.near(-0.42, 1.42, 0.40), lg = Rig.turned(v(-0.75, -0.35, 0.5), v(-0.45, 0.2, -0.85)), le = v(0.8, -0.5, 0.2), lf = v(0.03, 0, 0.38), lt = Vector2(6, 0), rt = Vector2(-8, 34)}],
		[0.80, {p = v(0.01, -0.19, 0.21), pr = v(0, 16, 0), c = v(-3, 29, 0), h = v(0, 14, 0), staff = held(v(-0.23, 1.00, 0.57), v(0.16, 0.06, 0.985))}],
		[0.98, {p = v(0.01, -0.17, 0.19), pr = v(0, 14, 0), c = v(-3, 25, 0), h = v(0, 9, 0), staff = held(v(-0.24, 1.02, 0.54), v(0.14, 0.14, 0.98))}],
		[1.22, {p = v(0.0, -0.07, 0.07), pr = v(0, 5, 0), c = v(0, 8, 0), h = v(0, 2, 0), staff = held(v(-0.32, 1.10, 0.36), v(-0.02, 0.88, 0.47)), lf = v(0.02, 0.05, 0.16), lt = Vector2(2, 6), rt = Vector2(0, 6), lh = null, lg = null, le = null, lc = 0.8}],
		[1.52, {}]]}

	# Cerchio di braci: il bastone sale dritto con tutte e due le mani e il puntale batte a terra
	out.ring = {impact = 0.62, hits = [[0.63, 1.0]], tense = [[0.36, 0.52]], haft = [[0.34, 0.98]], keys = [
		[0.0, {}],
		[0.14, {p = v(0, -0.05, 0.0), pr = v(-3, 4, 0), c = v(-3, 5, 0), h = v(0, 3, 0), staff = held(v(-0.29, 1.16, 0.28), v(-0.02, 1.0, 0.02)), lh = Rig.near(0.10, 1.60, 0.48), lg = Rig.turned(v(-0.85, 0.1, 0.5), v(-0.4, -0.1, -0.9)), lc = 0.3}],
		[0.36, {p = v(0, 0.02, 0.02), pr = v(0, -3, 0), c = v(0, -9, 0), h = v(0, -8, 0), staff = held(v(-0.12, 1.66, 0.33), v(0.0, 1.0, 0.09)), re = v(-0.9, 0.2, 0.1), rs = 10.0, ls = 6.0,
				lh = Rig.near(-0.14, 1.90, 0.56), lg = Rig.turned(v(-0.8, 0.2, 0.55), v(-0.5, -0.1, -0.85)), le = v(0.9, -0.2, 0.1), lc = 0.85, lt = Vector2(0, 14), rt = Vector2(0, 14)}],
		[0.52, {p = v(0, 0.04, 0.02), pr = v(0, -4, 0), c = v(0, -11, 0), h = v(0, -10, 0), staff = held(v(-0.12, 1.72, 0.31), v(0.0, 1.0, 0.06)), lt = Vector2(0, 20), rt = Vector2(0, 20)}],
		[0.62, {p = v(0, -0.19, -0.02), pr = v(-8, 8, 0), c = v(-14, 13, 0), h = v(0, 15, 0), staff = held(v(-0.11, 1.085, 0.48), v(0.0, 1.0, 0.03)), re = v(-0.9, -0.3, -0.1), rs = 0.0, ls = 0.0,
				lh = Rig.near(-0.10, 1.20, 0.60), le = v(0.9, -0.3, 0.0), lt = Vector2(6, 0), rt = Vector2(-10, 0), rf = v(-0.05, 0, -0.06), lf = v(0.05, 0, 0.04)}],
		[0.96, {p = v(0, -0.17, -0.02), pr = v(-7, 7, 0), c = v(-12, 11, 0), h = v(0, 4, 0), staff = held(v(-0.12, 1.085, 0.47), v(0.0, 1.0, 0.03))}],
		[1.18, {p = v(0, -0.05, 0.0), pr = v(0, 3, 0), c = v(0, 4, 0), h = v(0, 0, 0), staff = held(v(-0.25, 1.09, 0.32), v(-0.03, 1.0, 0.04)), lh = null, lg = null, le = null, lc = 0.8, rf = v(-0.02, 0.03, -0.02), lf = v(0, 0, 0)}],
		[1.42, {}]]}

	# Passo di cenere: si chiude nella veste girando su sé stesso (qui sparisce), ricompare basso e di là la mano fa scoppiare quello che ha lasciato
	out.step = {impact = 0.46, hits = [[0.38, 0.6]], keys = [
		[0.0, {}],
		[0.13, {p = v(0, -0.17, -0.02), pr = v(26, 10, 0), c = v(38, 20, 0), h = v(34, 18, 0), staff = held(v(-0.12, 1.08, 0.40), v(0.55, 0.62, 0.35)), re = v(-0.8, -0.3, -0.1), lh = Rig.near(-0.10, 1.75, 0.50), lg = Rig.turned(v(-0.9, 0.3, 0.2), v(-0.2, -0.1, -0.95)), lc = 0.6}],
		[0.26, {p = v(0, -0.26, 0.0), pr = v(-10, 14, 0), c = v(-22, 26, 0), h = v(-6, 14, 0), staff = held(v(-0.49, 1.10, 0.27), v(-0.33, 0.86, 0.38)), rf = v(-0.10, 0, -0.16), rt = Vector2(-20, 20), lf = v(0.06, 0, 0.16)}],
		[0.38, with({p = v(0, -0.27, 0.02), pr = v(-20, 14, 0), c = v(-24, 22, 0), h = v(0, 8, 0), staff = held(v(-0.48, 1.085, 0.20), v(-0.27, 0.96, 0.10)), re = v(-0.9, -0.2, -0.3)}, open_hand(2, 2, 0.94, 0.05))],
		[0.46, with({p = v(0, -0.25, 0.05), pr = v(-16, 13, 0), c = v(-16, 19, 0), h = v(0, 7, 0), staff = held(v(-0.48, 1.085, 0.20), v(-0.27, 0.96, 0.10))}, open_hand(0, 4, 0.99, 0.0))],
		[0.62, with({p = v(0, -0.23, 0.04), pr = v(-16, 11, 0), c = v(-16, 16, 0), h = v(0, 6, 0), staff = held(v(-0.47, 1.085, 0.20), v(-0.20, 0.98, 0.09))}, open_hand(2, 2, 0.95, 0.1))],
		[0.82, {p = v(0, -0.10, 0.01), pr = v(-6, 5, 0), c = v(-6, 7, 0), h = v(0, 2, 0), staff = held(v(-0.38, 1.09, 0.22), v(-0.04, 1.0, 0.05)), lh = null, lg = null, lc = 0.8, rf = v(-0.03, 0.05, -0.05), rt = Vector2(-4, 8), lf = v(0.02, 0, 0.10)}],
		[1.10, {}]]}
	return out
