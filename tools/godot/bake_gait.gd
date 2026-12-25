extends SceneTree
## Costruisce camminata e corsa del personaggio dalle curve del passo umano (analisi del cammino e della corsa: angoli di coscia,
## ginocchio e piede nel giro, tempi di appoggio e di volo), sulle misure dello scheletro del corpo. Fino al 2026-12-25 venivano
## dai pacchetti Human ritoccati: la corsa era uno scatto rallentato e la camminata teneva le ginocchia piegate.
##
## Come nasce il passo: il piede a terra rotola dal tallone alla punta senza scivolare (_grounded), quello in aria segue gli angoli
## di `thigh`, `knee` e `foot` raccordati ai due appoggi (_leg_path), il bacino sale e scende col peso (nella corsa con la gravità
## vera, _bounce), la gamba si chiude con l'IK. Busto, testa, spalle e braccia si muovono al contrario delle gambe, ognuno un poco
## in ritardo sul precedente. Dita e oggetti in mano restano quelli della clip che c'era. Il giro comincia col tallone sinistro a terra.
##
## Godot --headless --path . --script tools/godot/bake_gait.gd -- <profilo.tres> [walk01 run01]
## Stampa la velocità del piede in appoggio: va in walk_speed / jog_speed del profilo. Controllo: tools/godot/check_locomotion.gd.
## Draugr e signori dei tumuli hanno i passi di prima, più curvi (locomotion_*_guard.tres, bake_locomotion.gd).
const OUT := "res://assets/third_party/human_pack/locomotion_%s.tres"
const IDLE := "res://assets/third_party/human_pack/locomotion_idle01.tres"
const KEYS := 32
const G := 9.81
const HEEL := 0.06                         ## metri dalla caviglia al tallone, all'indietro
const TIP := 0.07                          ## metri dall'osso delle dita alla punta
const SOLE := 0.004                        ## la suola dello stivale: il piede scalzo resta appena sopra terra, come nel fermo
const JOIN := 0.12                         ## frazione di giro in cui il piede in aria prende la velocità di quello a terra, allo stacco e all'arrivo
const LAND := 0.45                         ## quanta della velocità del suolo ha già il piede quando arriva: il resto lo perde nell'urto
const RIGHT_ARM := 0.88                    ## la destra dondola un po' meno: due braccia uguali sembrano un metronomo

## Fasi in frazioni di giro, angoli in gradi, misure in metri. Coscia: dalla verticale, + in avanti; ginocchio: 0 = gamba tesa;
## piede: + punta in su. speed × cycle = lunghezza della falcata. Le curve del piede in aria vanno dallo stacco (stance) al nuovo appoggio.
const GAITS := {
	"walk01": {
		speed = 2.0, cycle = 0.88, stance = 0.58, under = 0.212,
		strike = 20.0, flat = 0.09, heel_off = 0.29, toe_off = 66.0, peel = 1.8, toe_roll = 24.0,
		width = 0.062, around = 0.018, toe_out = 6.0,
		thigh = {0.58: -12.0, 0.62: -4.0, 0.66: 5.0, 0.70: 14.0, 0.75: 24.0, 0.80: 31.0, 0.85: 34.0, 0.90: 34.0, 0.95: 32.0, 1.0: 29.0},
		knee = {0.58: 42.0, 0.62: 53.0, 0.66: 62.0, 0.70: 67.0, 0.75: 66.0, 0.80: 56.0, 0.85: 40.0, 0.90: 23.0, 0.95: 12.0, 1.0: 9.0},
		foot = {0.58: -66.0, 0.62: -66.0, 0.66: -58.0, 0.70: -46.0, 0.75: -29.0, 0.80: -12.0, 0.85: 3.0, 0.90: 15.0, 0.95: 21.0, 1.0: 20.0},
		height = 0.986, bob = 0.024, high = 0.295, sway = 0.024, sway_at = 0.29, surge = 0.01,
		hips_yaw = 7.0, hips_roll = 4.5, hips_pitch = 2.0,
		chest_yaw = 8.0, chest_roll = 1.5, chest_pitch = 6.0, nod = 1.0, head_pitch = 1.0,
		arm = Vector2(-6.0, 21.0), arm_late = 0.03, elbow = Vector2(29.0, 12.0), out = 9.0, inward = Vector2(14.0, 8.0), prone = 18.0, wrist = 7.0, shrug = 4.0,
	},
	"run01": {
		speed = 3.2, cycle = 0.74, stance = 0.353, under = 0.105,
		strike = 9.0, flat = 0.05, heel_off = 0.19, toe_off = 60.0, peel = 1.7, toe_roll = 26.0,
		width = 0.045, around = 0.015, toe_out = 4.0,
		thigh = {0.353: -19.0, 0.40: -21.0, 0.45: -17.0, 0.50: -7.0, 0.55: 7.0, 0.60: 22.0, 0.65: 36.0, 0.70: 46.0, 0.75: 51.0, 0.80: 51.0, 0.85: 47.0, 0.90: 40.0, 0.95: 32.0, 1.0: 26.0},
		knee = {0.353: 24.0, 0.40: 37.0, 0.45: 58.0, 0.50: 78.0, 0.55: 94.0, 0.60: 103.0, 0.65: 104.0, 0.70: 98.0, 0.75: 86.0, 0.80: 69.0, 0.85: 50.0, 0.90: 34.0, 0.95: 25.0, 1.0: 22.0},
		foot = {0.353: -60.0, 0.40: -77.0, 0.45: -90.0, 0.50: -96.0, 0.55: -93.0, 0.60: -84.0, 0.65: -71.0, 0.70: -55.0, 0.75: -37.0, 0.80: -19.0, 0.85: -3.0, 0.90: 8.0, 0.95: 12.0, 1.0: 9.0},
		height = 0.93, skew = 0.86, sway = 0.01, sway_at = 0.18, surge = 0.0,
		hips_yaw = 6.5, hips_roll = 5.0, hips_pitch = 9.0,
		chest_yaw = 15.0, chest_roll = 2.5, chest_pitch = 17.0, nod = 1.5, head_pitch = 4.0,
		arm = Vector2(-24.0, 32.0), arm_late = 0.03, elbow = Vector2(81.0, 9.0), out = 14.0, inward = Vector2(20.0, 10.0), prone = 8.0, wrist = 6.0, shrug = 6.0,
	},
}

var sk: Skeleton3D
var g: Dictionary                          ## il passo che si sta costruendo
var rest := {}                             ## osso → posa a riposo nello spazio dello scheletro
var calm := {}                             ## osso → rotazione locale nel fermo
var drop: PackedFloat32Array               ## altezza del bacino nella corsa, lungo un passo
var short := 0.0                           ## metri che mancano alla gamba più tesa per arrivare al suo piede: deve restare 0


func _init() -> void:
	_bake.call_deferred()


func _bake() -> void:
	var args := Array(OS.get_cmdline_user_args())
	var profile := load(args[0]) as BodyProfile
	var model := profile.scene.instantiate() as Node3D
	root.add_child(model)
	sk = model.get_node("%GeneralSkeleton")
	for i in sk.get_bone_count():
		rest[sk.get_bone_name(i)] = sk.get_bone_global_rest(i)
	var idle := load(IDLE) as Animation
	for bone in ["LeftShoulder", "RightShoulder"]:
		calm[bone] = idle.rotation_track_interpolate(idle.find_track(NodePath("%GeneralSkeleton:" + bone), Animation.TYPE_ROTATION_3D), 0.0)
	for gait: String in (args.slice(1) if args.size() > 1 else GAITS.keys()):
		g = GAITS[gait]
		if g.has("skew"):
			_bounce()
		short = 0.0
		var clip := _write(load(OUT % gait) as Animation)
		ResourceSaver.save(clip, OUT % gait)
		print("PASSO %s  %.2f s, falcata %.2f m, %d passi al minuto: %.2f m/s" % [OUT % gait, clip.length, g.speed * g.cycle, roundi(120.0 / g.cycle), g.speed])
		if short > 0.001:
			printerr("  la gamba non arriva al piede per %.1f cm: bacino più basso o falcata più corta" % (short * 100.0))
	quit()


## La clip che c'era con dentro il passo nuovo: le ossa che il passo non muove (dita, oggetti in mano) tengono le loro chiavi.
func _write(clip: Animation) -> Animation:
	var stretch: float = g.cycle / clip.length
	var keys := {}                         # osso → rotazioni locali
	var hips := []
	for i in KEYS + 1:
		var pose := _pose(fposmod(float(i) / KEYS, 1.0))
		hips.append(pose.Hips.origin / sk.motion_scale)
		for bone: String in pose:
			var up := sk.get_bone_name(sk.get_bone_parent(sk.find_bone(bone)))
			var parent: Basis = pose[up].basis if pose.has(up) else rest[up].basis
			var turn: Quaternion = (parent.inverse() * pose[bone].basis).get_rotation_quaternion()
			var list: Array = keys.get_or_add(bone, [])
			list.append(turn if list.is_empty() or turn.dot(list[-1]) > 0.0 else -turn)
	for track in range(clip.get_track_count() - 1, -1, -1):
		var bone := str(clip.track_get_path(track)).get_slice(":", 1)
		if keys.has(bone) and clip.track_get_type(track) != Animation.TYPE_SCALE_3D:
			clip.remove_track(track)
			continue
		var count := clip.track_get_key_count(track)
		for k in count:
			var at := k if stretch < 1.0 else count - 1 - k   # le chiavi non si scavalcano mai
			clip.track_set_key_time(track, at, clip.track_get_key_time(track, at) * stretch)
	clip.length = g.cycle
	var move := clip.add_track(Animation.TYPE_POSITION_3D)
	clip.track_set_path(move, NodePath("%GeneralSkeleton:Hips"))
	for i in KEYS + 1:
		clip.position_track_insert_key(move, g.cycle * i / KEYS, hips[i])
	for bone: String in keys:
		var track := clip.add_track(Animation.TYPE_ROTATION_3D)
		clip.track_set_path(track, NodePath("%GeneralSkeleton:" + bone))
		for i in KEYS + 1:
			clip.rotation_track_insert_key(track, g.cycle * i / KEYS, keys[bone][i])
	return clip


## Tutte le ossa mosse dal passo all'istante `p` del giro, nello spazio dello scheletro.
func _pose(p: float) -> Dictionary:
	var out := {Hips = _hips(p)}
	var yaw: float = g.chest_yaw * cos(TAU * (p - 0.03))
	var roll: float = -g.chest_roll * sin(TAU * p)
	var pitch: float = g.chest_pitch + g.nod * cos(2.0 * TAU * (p - 0.06))
	var hips: Vector3 = _hips_turn(p)
	out.Spine = _on(out.Hips, "Hips", "Spine", _turn((hips.x + yaw) * 0.5, (hips.y + roll) * 0.5, (hips.z + pitch) * 0.5))
	out.Chest = _on(out.Spine, "Spine", "Chest", _turn(yaw, roll, pitch))
	var gaze: float = g.head_pitch - g.nod * 0.5 * cos(2.0 * TAU * (p - 0.1))
	out.Neck = _on(out.Chest, "Chest", "Neck", _turn(yaw * 0.4, roll * 0.4, (pitch + gaze) * 0.5))
	out.Head = _on(out.Neck, "Neck", "Head", _turn(yaw * 0.12, roll * 0.2, gaze))
	for side in [1.0, -1.0]:
		var name := "Left" if side > 0.0 else "Right"
		_arm(out, name, side, fposmod(p + (0.0 if side > 0.0 else 0.5), 1.0), deg_to_rad(yaw))
		_leg(out, name, side, fposmod(p + (0.0 if side > 0.0 else 0.5), 1.0))
	return out


## Rotazione dalla posa a riposo: giro (+ verso sinistra), fianco sinistro in su, in avanti. Gradi.
func _turn(yaw: float, roll: float, pitch: float) -> Basis:
	return Basis(Vector3.UP, deg_to_rad(yaw)) * Basis(Vector3.BACK, deg_to_rad(roll)) * Basis(Vector3.RIGHT, deg_to_rad(pitch))


func _on(parent: Transform3D, parent_name: String, bone: String, turn: Basis) -> Transform3D:
	return Transform3D(turn * rest[bone].basis, parent * (rest[parent_name].affine_inverse() * rest[bone].origin))


# --- Bacino ----------------------------------------------------------------------------------

## Il fianco della gamba che arriva va avanti; il fianco della gamba in aria cede, quello che regge resta alto.
func _hips_turn(p: float) -> Vector3:
	return Vector3(-g.hips_yaw * cos(TAU * (p + 0.02)), g.hips_roll * sin(TAU * (p + 0.02)), g.hips_pitch)


func _hips(p: float) -> Transform3D:
	var turn := _hips_turn(p)
	var at := Vector3(g.sway * cos(TAU * (p - g.sway_at)), g.height, g.surge * sin(2.0 * TAU * (p - 0.05)))
	if g.has("skew"):
		var step := fposmod(p, 0.5) * 2.0 * (drop.size() - 1)
		at.y += lerpf(drop[int(step)], drop[mini(int(step) + 1, drop.size() - 1)], step - int(step))
	else:
		at.y += g.bob * cos(2.0 * TAU * (p - g.high))
	return Transform3D(_turn(turn.x, turn.y, turn.z) * rest.Hips.basis, at)


## Corsa: in aria il corpo cade con la gravità, a terra la gamba lo frena e lo rilancia (la spinta ha il colmo poco prima di metà
## appoggio). `drop` = metri sopra il punto più basso.
func _bounce() -> void:
	const N := 400
	var contact: float = g.stance * 2.0
	var push := PackedFloat32Array()
	var total := 0.0
	for i in N:
		var s := (i + 0.5) / N / contact
		push.append(sin(PI * pow(s, g.skew)) if s < 1.0 else 0.0)
		total += push[i]
	var dt: float = g.cycle * 0.5 / N
	var speed := PackedFloat32Array([0.0])
	for i in N:
		speed.append(speed[i] + G * (push[i] * N / total - 1.0) * dt)
	var mean := 0.0
	for i in N:
		mean += (speed[i] + speed[i + 1]) * 0.5 / N
	drop = PackedFloat32Array([0.0])
	var low := 0.0
	for i in N:
		drop.append(drop[i] + ((speed[i] + speed[i + 1]) * 0.5 - mean) * dt)
		low = minf(low, drop[i + 1])
	for i in N + 1:
		drop[i] -= low


# --- Gambe -----------------------------------------------------------------------------------

func _leg(out: Dictionary, name: String, side: float, p: float) -> void:
	var hip: Vector3 = out.Hips * (rest.Hips.affine_inverse() * rest[name + "UpperLeg"].origin)
	var way := Basis(Vector3.UP, deg_to_rad(side * g.toe_out))
	var foot := _leg_path(name, side, p)
	var ankle: Vector3 = foot.ankle
	var knee0: Vector3 = rest[name + "LowerLeg"].origin
	var thigh0: Vector3 = knee0 - rest[name + "UpperLeg"].origin
	var shin0: Vector3 = rest[name + "Foot"].origin - knee0
	var reach := ankle - hip
	var far := minf(reach.length(), (thigh0.length() + shin0.length()) * 0.9995)
	short = maxf(short, reach.length() - far)
	ankle = hip + reach.normalized() * far
	var bend := acos(clampf((thigh0.length_squared() + far * far - shin0.length_squared()) / (2.0 * thigh0.length() * far), -1.0, 1.0))
	var ahead := way * Vector3.BACK
	var axis := reach.normalized().cross(ahead).normalized()
	var knee := hip + (reach.normalized().rotated(axis, bend)) * thigh0.length()
	out[name + "UpperLeg"] = Transform3D(_aim(thigh0, knee - hip, ahead) * (rest[name + "UpperLeg"].basis as Basis), hip)
	out[name + "LowerLeg"] = Transform3D(_aim(shin0, ankle - knee, ahead) * rest[name + "LowerLeg"].basis, knee)
	out[name + "Foot"] = Transform3D(way * Basis(Vector3.RIGHT, -foot.pitch) * rest[name + "Foot"].basis, ankle)
	out[name + "Toes"] = Transform3D(way * Basis(Vector3.RIGHT, -foot.toes) * rest[name + "Toes"].basis,
			out[name + "Foot"] * (rest[name + "Foot"].affine_inverse() * rest[name + "Toes"].origin))


## Rotazione che porta la direzione `from` della posa a riposo su `to`, col davanti dell'osso verso `ahead`.
func _aim(from: Vector3, to: Vector3, ahead: Vector3) -> Basis:
	return _frame(to, ahead) * _frame(from, Vector3.BACK).inverse()


func _frame(along: Vector3, ahead: Vector3) -> Basis:
	var y := along.normalized()
	var z := (ahead - y * ahead.dot(y)).normalized()
	return Basis(y.cross(z), y, z)


## Caviglia e inclinazione del piede (radianti) e delle dita, tutto rispetto al suolo, all'istante `p` dopo l'appoggio di questo piede.
func _leg_path(name: String, side: float, p: float) -> Dictionary:
	if p <= g.stance:
		return _grounded(side, p)
	const E := 0.002
	var w := inverse_lerp(g.stance, 1.0, p)
	var w0 := minf((p - g.stance) / JOIN, 1.0)
	var w1 := maxf((p - 1.0) / JOIN + 1.0, 0.0)
	var out := {}
	# la strada dagli angoli, spostata perché parta e arrivi dove il piede tocca terra, con la stessa velocità
	var leave := _grounded(side, g.stance)
	var land := _grounded(side, 0.0)
	var free := _swung(name, side, p)
	var free0 := _swung(name, side, g.stance)
	var free1 := _swung(name, side, 1.0)
	for part: String in ["ankle", "pitch"]:
		var off0: Variant = leave[part] - free0[part]
		var off1: Variant = land[part] - free1[part]
		var pull0: Variant = ((leave[part] - _grounded(side, g.stance - E)[part]) - (_swung(name, side, g.stance + E)[part] - free0[part])) / E
		var pull1: Variant = ((_grounded(side, E)[part] - land[part]) - (free1[part] - _swung(name, side, 1.0 - E)[part])) / E
		var h := w * w * (3.0 - 2.0 * w)
		out[part] = free[part] + off0 * (1.0 - h) + off1 * h + pull0 * JOIN * (w0 * (1.0 - w0) * (1.0 - w0)) + pull1 * LAND * JOIN * (w1 * w1 * (w1 - 1.0))
	var curl: float = leave.toes - leave.pitch
	out.toes = out.pitch + lerpf(curl, deg_to_rad(6.0), smoothstep(0.0, 0.35, w)) * (1.0 - smoothstep(0.9, 1.0, w))
	return out


## Piede a terra: scende dal tallone, sta fermo, si alza sulle dita e infine sulla punta. Il punto che tocca non scivola: va
## indietro con la velocità del passo.
func _grounded(side: float, p: float) -> Dictionary:
	var name := "Left" if side > 0.0 else "Right"
	var tall: float = rest[name + "Foot"].origin.y + SOLE
	var ball: float = rest[name + "Toes"].origin.z - rest[name + "Foot"].origin.z
	var stride: float = g.speed * g.cycle
	var way := Basis(Vector3.UP, deg_to_rad(side * g.toe_out))
	var under := Vector3(side * g.width, 0.0, rest[name + "UpperLeg"].origin.z + stride * (g.under - p))   # la terra sotto la caviglia a piede piatto
	var pitch := 0.0
	var toes := 0.0
	var pivot := Vector3(0.0, 0.0, -HEEL)
	var lift := Vector3.ZERO
	if p < g.flat:
		pitch = deg_to_rad(g.strike) * pow(1.0 - p / g.flat, 1.6)
		toes = pitch
	elif p > g.heel_off:
		var s: float = (p - g.heel_off) / (g.stance - g.heel_off)
		pitch = -deg_to_rad(g.toe_off) * pow(s, g.peel)
		pivot.z = ball
		toes = -deg_to_rad(g.toe_roll) * pow(maxf(s - 0.65, 0.0) / 0.35, 1.8)
		lift = Vector3(0.0, sin(-toes) * TIP, TIP * (1.0 - cos(toes)))      # le dita rotolano sulla punta
	var arm := Vector3(0.0, tall, 0.0) - pivot
	return {ankle = under + way * (pivot + lift + Basis(Vector3.RIGHT, -pitch) * arm), pitch = pitch, toes = toes}


## Piede in aria come lo porterebbero gli angoli di anca e ginocchio di una persona.
func _swung(name: String, side: float, p: float) -> Dictionary:
	var hip: Vector3 = _hips(p if side > 0.0 else p + 0.5) * (rest.Hips.affine_inverse() * rest[name + "UpperLeg"].origin)
	var thigh := deg_to_rad(_curve(g.thigh, p))
	var shin := thigh - deg_to_rad(_curve(g.knee, p))
	var long: float = (rest[name + "LowerLeg"].origin - rest[name + "UpperLeg"].origin).length()
	var low: float = (rest[name + "Foot"].origin - rest[name + "LowerLeg"].origin).length()
	var w := inverse_lerp(g.stance, 1.0, p)
	return {
		ankle = Vector3(side * (g.width + g.around * sin(PI * clampf(w, 0.0, 1.0))), hip.y - cos(thigh) * long - cos(shin) * low, hip.z + sin(thigh) * long + sin(shin) * low),
		pitch = deg_to_rad(_curve(g.foot, p)),
	}


## Curva morbida per i punti {fase: valore}.
func _curve(points: Dictionary, p: float) -> float:
	var at := points.keys()
	var i := 0
	while i < at.size() - 2 and p > at[i + 1]:
		i += 1
	var slope := func(k: int) -> float:
		if k == 0 or k == at.size() - 1:
			var j := mini(k, at.size() - 2)
			return (points[at[j + 1]] - points[at[j]]) / (at[j + 1] - at[j])
		var before: float = at[k] - at[k - 1]
		var after: float = at[k + 1] - at[k]
		return ((points[at[k + 1]] - points[at[k]]) / after * before + (points[at[k]] - points[at[k - 1]]) / before * after) / (before + after)
	return cubic_interpolate_hermite(points[at[i]], points[at[i + 1]], slope.call(i), slope.call(i + 1), at[i + 1] - at[i], p - at[i])


static func cubic_interpolate_hermite(a: float, b: float, slope_a: float, slope_b: float, width: float, x: float) -> float:
	var t := x / width
	return a * (2.0 * t * t * t - 3.0 * t * t + 1.0) + slope_a * width * (t * t * t - 2.0 * t * t + t) \
			+ b * (3.0 * t * t - 2.0 * t * t * t) + slope_b * width * (t * t * t - t * t)


# --- Braccia ---------------------------------------------------------------------------------

## Il braccio è tutto indietro quando il piede della sua parte tocca terra; il gomito e il polso arrivano dopo la spalla.
func _arm(out: Dictionary, name: String, side: float, p: float, chest_yaw: float) -> void:
	var much := 1.0 if side > 0.0 else RIGHT_ARM
	var swing := func(late: float) -> float: return -cos(TAU * (p - g.arm_late - late)) * much   # -1 tutto indietro, +1 tutto avanti
	var shoulder: Basis = out.Chest.basis * rest.Chest.basis.inverse() * Basis(Vector3.UP, -side * deg_to_rad(g.shrug) * swing.call(0.0)) * rest.Chest.basis
	out[name + "Shoulder"] = Transform3D(shoulder * Basis(calm[name + "Shoulder"]), out.Chest * (rest.Chest.affine_inverse() * rest[name + "Shoulder"].origin))
	var raise := deg_to_rad(g.arm.x + g.arm.y * swing.call(0.0))
	var bend := deg_to_rad(g.elbow.x + g.elbow.y * swing.call(0.06))
	var inward := deg_to_rad(g.inward.x + g.inward.y * swing.call(0.03))
	var away := deg_to_rad(g.out)
	var facing := Basis(Vector3.UP, chest_yaw * 0.5)
	var aside := Vector3(side, 0.0, 0.0)
	var upper := facing * ((Vector3.DOWN * cos(raise) + Vector3.BACK * sin(raise)) * cos(away) + aside * sin(away))
	var front := facing * (Vector3.UP * sin(raise) + Vector3.BACK * cos(raise))
	front = front.rotated(upper, side * inward)
	var hinge := upper.cross(front)
	var fore := upper.rotated(hinge, bend)
	var fore_front := front.rotated(hinge, bend)
	var from: Vector3 = rest[name + "UpperArm"].origin
	var elbow: Vector3 = rest[name + "LowerArm"].origin
	var at: Vector3 = out[name + "Shoulder"] * (rest[name + "Shoulder"].affine_inverse() * from)
	out[name + "UpperArm"] = Transform3D(_aim_arm(elbow - from, upper, front) * rest[name + "UpperArm"].basis, at)
	at += upper * (elbow - from).length()
	var twist := Basis(fore, side * deg_to_rad(g.prone))
	var turn := twist * _aim_arm(rest[name + "Hand"].origin - elbow, fore, fore_front)
	out[name + "LowerArm"] = Transform3D(turn * rest[name + "LowerArm"].basis, at)
	at += fore * (rest[name + "Hand"].origin - elbow).length()
	out[name + "Hand"] = Transform3D(Basis(hinge, -deg_to_rad(g.wrist) * swing.call(0.25)) * turn * rest[name + "Hand"].basis, at)


func _aim_arm(from: Vector3, to: Vector3, front: Vector3) -> Basis:
	return _frame(to, front) * _frame(from, Vector3.BACK).inverse()
