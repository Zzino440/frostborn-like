extends RefCounted
## Gesti scritti a pose chiave per chi ha lo scheletro umanoide (re dei tumuli, morti delle cripte, il corpo del PG), senza crediti e
## senza Blender.
## Si dice dove vanno bacino, busto, testa, mani e piedi: braccia e gambe ci arrivano da sole. Le ricette stanno in
## bake_king_clips.gd; qui c'è il corpo. Stessi principi di tools/sculpt/motion.py: parte il bacino, poi petto, spalle, braccio; il
## peso va sul piede che regge; i piedi non scivolano; ogni colpo ha carico, scatto, oltre e ritorno lento.
##
## Assi del modello: +X la sua sinistra, +Y su, +Z davanti. Metri e gradi. Tutto è uno scarto dal fermo: a zero è il fermo.
##   p        bacino, dove                          pr   bacino: (gira a sinistra, piega in avanti, pende a sinistra)
##   c        petto sul bacino, idem                h    testa nel mondo, idem (il collo ci arriva finché può)
##   rh lh    mano: `arm(giro, su, quanto)` dalla sua spalla, `near(x, y, z)` portata dal busto, `fixed(x, y, z)` ferma nel mondo;
##            {metres = Vector3} come `fixed`, ma in metri veri di questo corpo (bake_staff_clips.gd: chi tiene un'asta lunga)
##   rg lg    come gira la mano: `turned(dita, palmo)` portata dal busto, `set_down(dita, palmo)` ferma nel mondo
##   rc lc    dita: 0 aperte, 1 pugno               re le  da che parte guarda il gomito (nel busto)     rs ls  spalla alzata (gradi)
##   rf lf    piede: scarto (m)                     rt lt  piede: (gira a sinistra, alza il tallone; sotto zero la punta)
## Le chiavi sono scritte sulle misure del signore dei tumuli: su un altro corpo si riportano da sole (`unit`, spalle).

const FPS := 30.0
const LEADS := {p = 0.055, pr = 0.045, c = 0.02, h = -0.035}      ## secondi: il bacino parte prima, la testa arriva dopo
const SPINE := {"Spine": 0.36, "Chest": 0.7, "UpperChest": 1.0}   ## quanto del giro del petto ha già ogni osso della schiena…
const SHORT_SPINE := {"Spine": 0.5, "Chest": 1.0}                 ## …e in un corpo che ha un osso in meno
const NECK := 0.5                      ## quanta della strada fra petto e testa fa il collo
const NECK_MOST := 75.0                ## gradi: più di così la testa non si stacca dal petto
const TWIST := 0.5                     ## parte del giro del polso che fa l'avambraccio
const FOLLOWS := 0.3                   ## quanto la spalla va dietro al braccio
const FINGERS := ["Index", "Middle", "Ring", "Little"]
const JOINTS := ["Proximal", "Intermediate", "Distal"]
const FIST := preload("res://assets/third_party/human_pack/pose_grip_hands.tres")
const LORD := {hips = 1.36, wide = 0.46, high = 2.05}             ## il corpo su cui sono scritte le chiavi
const TIDY := 0.0001                    ## le chiavi si scrivono con quattro decimali: il file pesa la metà e l'errore non si vede
const PLAIN := {p = Vector3.ZERO, pr = Vector3.ZERO, c = Vector3.ZERO, h = Vector3.ZERO, rf = Vector3.ZERO, lf = Vector3.ZERO,
		rt = Vector2.ZERO, lt = Vector2.ZERO, rc = 1.0, lc = 1.0, rs = 0.0, ls = 0.0}

var unit := 1.0                        ## questo corpo rispetto a quello delle chiavi
var report := ""

var _sk: Skeleton3D
var _scale := 1.0
var _wide := 0.0
var _high := 0.0
var _parent: PackedInt32Array = []
var _b: Dictionary[String, int] = {}
var _spine := SPINE
var _top := 0                          ## l'osso del petto a cui stanno attaccate le spalle
var _rest: Array[Transform3D] = []     ## a riposo, nello spazio del modello, in metri
var _idle: Array[Transform3D] = []     ## la prima posa del fermo, idem
var _idle_local: Array[Quaternion] = []
var _idle_place := {}                  ## osso → posizione locale nella clip del fermo (l'arma in mano)
var _still_bones: Array[int] = []      ## le ossa che il fermo muove
var _turn: Array[Quaternion] = []      ## la posa che si sta calcolando
var _at: PackedVector3Array = []
var _spin: Dictionary[int, float] = {}
var _home := {}                        ## maniglie delle mani nel fermo
var _missed := {}
var _low := 9.0
var _stretch := 0.0


func _init(model: Node3D, idle: Animation) -> void:
	_sk = model.find_child("GeneralSkeleton", true, false)
	_scale = (model.global_transform.affine_inverse() * _sk.global_transform).basis.get_scale().y
	for i in _sk.get_bone_count():
		_parent.append(_sk.get_bone_parent(i))
		_b[_sk.get_bone_name(i)] = i
		var here := _sk.get_bone_rest(i)
		var above := _rest[_parent[i]] if _parent[i] >= 0 else Transform3D.IDENTITY
		_rest.append(above * Transform3D(Basis(here.basis.get_rotation_quaternion()), here.origin * _scale))
		_idle_local.append(here.basis.get_rotation_quaternion())
	if not _b.has("UpperChest"):
		_spine = SHORT_SPINE
	_top = _b[_spine.keys()[-1]]
	var hips := _rest[_b.Hips].origin
	for t in idle.get_track_count():
		var bone := _sk.find_bone(idle.track_get_path(t).get_concatenated_subnames())
		if bone < 0:
			continue
		if idle.track_get_type(t) == Animation.TYPE_ROTATION_3D:
			_idle_local[bone] = idle.rotation_track_interpolate(t, 0.0)
			_still_bones.append(bone)
		elif idle.track_get_type(t) == Animation.TYPE_POSITION_3D:
			if bone == _b.Hips:
				hips = idle.position_track_interpolate(t, 0.0) * _sk.motion_scale * _scale
			else:
				_idle_place[bone] = idle.position_track_interpolate(t, 0.0)
	for i in _rest.size():
		var above := _idle[_parent[i]] if _parent[i] >= 0 else Transform3D.IDENTITY
		_idle.append(above * Transform3D(Basis(_idle_local[i]), _offset(i)))
		if i == _b.Hips:
			_idle[i].origin = hips
	_turn.resize(_rest.size())
	_at.resize(_rest.size())
	_wide = absf(_rest[_b.LeftUpperArm].origin.x)
	_high = _rest[_b.LeftUpperArm].origin.y
	unit = _rest[_b.Hips].origin.y / LORD.hips
	for s: String in ["r", "l"]:
		var side := _side(s)
		var hand := _idle[_b[side + "Hand"]]
		var elbow := _idle[_b[side + "LowerArm"]].origin
		var shoulder := _idle[_b[side + "UpperArm"]].origin
		_home[s + "h"] = {at = hand.origin - shoulder, held = 0.0}
		_home[s + "g"] = {turn = (hand.basis * _rest[_b[side + "Hand"]].basis.inverse()).get_rotation_quaternion(), held = 0.0}
		_home[s + "e"] = (elbow - shoulder).slide((hand.origin - shoulder).normalized()).normalized()


func _side(s: String) -> String:
	return "Right" if s == "r" else "Left"


func _offset(bone: int) -> Vector3:
	return _sk.get_bone_rest(bone).origin * _scale


# --- come si scrive una mano --------------------------------------------------------------------------------------------------------------

## Braccio dalla spalla, nel busto: `yaw` 0 = davanti, + verso la sua sinistra; `up` gradi sopra l'orizzonte; `long` = quanto è teso.
static func arm(yaw: float, up: float, long: float) -> Dictionary:
	return {arm = Vector3(yaw, up, long)}


static func near(x: float, y: float, z: float) -> Dictionary:
	return {near = Vector3(x, y, z)}


static func fixed(x: float, y: float, z: float) -> Dictionary:
	return {fixed = Vector3(x, y, z)}


static func turned(fingers: Vector3, palm: Vector3) -> Dictionary:
	return {way = fingers, palm = palm, held = 0.0}


static func set_down(fingers: Vector3, palm: Vector3) -> Dictionary:
	return {way = fingers, palm = palm, held = 1.0}


## La mano in linea col braccio (stessi angoli di `arm`), il palmo verso la sua sinistra; `roll` lo gira attorno alle dita.
static func along(yaw: float, up: float, roll := 0.0) -> Dictionary:
	var fingers := Basis(Vector3.UP, deg_to_rad(yaw)) * Basis(Vector3.RIGHT, deg_to_rad(-up)) * Vector3.BACK
	return turned(fingers, Vector3.UP.cross(fingers).normalized().rotated(fingers, deg_to_rad(roll)))


## Un punto scritto per il signore, su questo corpo: le distanze si contano dalle spalle.
func _fit(at: Vector3) -> Vector3:
	var x := signf(at.x) * maxf(_wide + (absf(at.x) - LORD.wide) * unit, 0.0) if absf(at.x) > LORD.wide else at.x * _wide / LORD.wide
	return Vector3(x, _high + (at.y - LORD.high) * unit if at.y > 1.0 else at.y * unit, at.z * unit)


# --- la recita ----------------------------------------------------------------------------------------------------------------------------

## Da `keys` [[secondo, {maniglia: valore}], …] la funzione del tempo. Una maniglia non detta resta sulla sua ultima chiave; `null` = il
## fermo; nell'ultima chiave tutto torna al fermo (`home`). `hits` [[secondo, forza]] = il contraccolpo che risale il corpo; `tense`
## [[da, a]] = lo sforzo che lo fa tremare. `loop`: le chiavi sono un giro che si ripete.
func play(keys: Array, hits: Array = [], tense: Array = [], home := true, loop := false) -> Callable:
	var round: float = keys[-1][0]
	if loop:                                        # tre giri: si cuoce quello di mezzo, che ha già preso il ritmo
		var one := keys.slice(0, -1)
		keys = []
		for turn in 3:
			keys.append_array(one.map(func(key: Array) -> Array: return [key[0] + round * turn, key[1]]))
		keys.append([round * 3.0, one[0][1]])
		home = false
	var lanes := {}
	for handle: String in PLAIN:
		lanes[handle] = [[0.0, PLAIN[handle]]]
	for s: String in ["r", "l"]:
		for part: String in ["h", "g", "e"]:
			lanes[s + part] = [[0.0, _home[s + part]]]
	for key: Array in keys:
		for handle: String in key[1]:
			var value: Variant = key[1][handle]
			if value == null:
				value = PLAIN.get(handle, _home.get(handle))
			elif handle in ["p", "rf", "lf"]:
				value = value * unit
			var lane: Array = lanes[handle]
			if key[0] <= 0.0:
				lane.clear()
			lane.append([key[0], value])
	var end: float = keys[-1][0]
	for handle: String in lanes:
		if home and lanes[handle].size() > 1 and lanes[handle][-1][0] < end:
			lanes[handle].append([end, PLAIN.get(handle, _home.get(handle))])
	var body := func(t: float) -> Dictionary:       # quello che non dipende dalle mani
		var edge := clampf(minf(t, end - t) / 0.12, 0.0, 1.0)
		var c := {}
		for handle: String in PLAIN:
			c[handle] = _curve(lanes[handle], t + LEADS.get(handle, 0.0) * edge)
		for s: String in ["r", "l"]:
			c[s + "e"] = _curve(lanes[s + "e"], t)
		return c
	for s: String in ["r", "l"]:                    # ogni chiave di una mano, detta nei due spazi
		for key: Array in lanes[s + "h"]:
			key[1] = _hand_key(s, key[1], body.call(key[0]))
		for key: Array in lanes[s + "g"]:
			key[1] = _grip_key(s, key[1], body.call(key[0]))
	return func(t: float) -> Dictionary:
		if loop:
			t += round
		var c: Dictionary = body.call(t)
		var edge := 0.0 if loop else clampf(minf(t, end - t) / 0.12, 0.0, 1.0)
		c.c += Vector3(_drift(t, 1, 1.4), _drift(t, 2, 1.2), _drift(t, 3, 1.1)) * edge
		c.h += Vector3(_drift(t, 4, 2.0), _drift(t, 5, 1.6), _drift(t, 6, 2.0)) * edge
		for span: Array in tense:
			var k := clampf((t - span[0]) / 0.1, 0.0, 1.0) * clampf((span[1] - t) / 0.06, 0.0, 1.0)
			c.c += Vector3(0.6, 0.45, 0.65) * sin(t * 95.0) * k
		for hit: Array in hits:
			var u: float = t - hit[0]
			if u > 0.0:
				var w: float = hit[1] * exp(-u * 8.5) * sin(u * 30.0) * edge
				c.p += Vector3(0.0, -0.022, -0.010) * w * unit
				c.c += Vector3(1.5, 4.0, 1.0) * w
				var late := maxf(u - 0.05, 0.0)
				c.h += Vector3(1.0, 8.0, 2.5) * (hit[1] * exp(-late * 7.0) * sin(late * 24.0) * edge)
		c.p.x += 0.04 * unit * (minf(c.rf.y / 0.06, 1.0) - minf(c.lf.y / 0.06, 1.0))      # il peso va sul piede che resta a terra
		for s: String in ["r", "l"]:
			c[s + "h"] = _hand_curve(lanes[s + "h"], t)
			c[s + "g"] = _grip_curve(lanes[s + "g"], t)
		return c


## Un tremolio lento e mai uguale: nessuno sta fermo come una statua.
static func _drift(t: float, seed_value: int, size: float) -> float:
	var a := seed_value * 1.7
	return size * (0.5 * sin(t * 2.1 + a) + 0.3 * sin(t * 3.7 + 2.3 * a) + 0.2 * sin(t * 7.3 + 4.1 * a))


## Curva morbida che non supera mai le sue chiavi: dove due sono uguali sta ferma.
static func _curve(keys: Array, t: float) -> Variant:
	if t <= keys[0][0]:
		return keys[0][1]
	for i in keys.size() - 1:
		if t < keys[i + 1][0]:
			var long: float = keys[i + 1][0] - keys[i][0]
			var x: float = (t - keys[i][0]) / long
			var x2 := x * x
			var x3 := x2 * x
			return keys[i][1] * (2.0 * x3 - 3.0 * x2 + 1.0) + _slope(keys, i) * (long * (x3 - 2.0 * x2 + x)) \
					+ keys[i + 1][1] * (3.0 * x2 - 2.0 * x3) + _slope(keys, i + 1) * (long * (x3 - x2))
	return keys[-1][1]


static func _slope(keys: Array, i: int) -> Variant:
	var value: Variant = keys[i][1]
	if i == 0 or i == keys.size() - 1:
		return value * 0.0
	var before: float = keys[i][0] - keys[i - 1][0]
	var after: float = keys[i + 1][0] - keys[i][0]
	var d0: Variant = (value - keys[i - 1][1]) / before
	var d1: Variant = (keys[i + 1][1] - value) / after
	if value is Vector3:
		return Vector3(_tame(d0.x, d1.x, before, after), _tame(d0.y, d1.y, before, after), _tame(d0.z, d1.z, before, after))
	if value is Vector2:
		return Vector2(_tame(d0.x, d1.x, before, after), _tame(d0.y, d1.y, before, after))
	return _tame(d0, d1, before, after)


static func _tame(d0: float, d1: float, before: float, after: float) -> float:
	if d0 * d1 <= 0.0:
		return 0.0
	var w0 := 2.0 * after + before
	var w1 := after + 2.0 * before
	return (w0 + w1) / (w0 / d0 + w1 / d1)


# --- mani: ogni chiave vale nei due spazi, portata dal busto e ferma nel mondo; `held` dice quale comanda ------------------------------------

func _hand_key(s: String, value: Dictionary, c: Dictionary) -> Dictionary:
	var chest := _chest(c)
	var shoulder := _shoulder(s, chest)
	var out := {held = 0.0}
	if value.has("at"):
		out.arm = value.at
	elif value.has("arm"):
		var a: Vector3 = value.arm
		var long := (_offset(_b[_side(s) + "LowerArm"]).length() + _offset(_b[_side(s) + "Hand"]).length()) * a.z
		out.arm = Basis(Vector3.UP, deg_to_rad(a.x)) * Basis(Vector3.RIGHT, deg_to_rad(-a.y)) * Vector3(0.0, 0.0, long)
	elif value.has("near"):
		out.arm = _fit(value.near) - _idle[_b[_side(s) + "UpperArm"]].origin
	elif value.has("metres"):
		out.world = value.metres
		out.held = 1.0
	else:
		out.world = _fit(value.fixed)
		out.held = 1.0
	if out.has("world"):
		out.arm = chest.turn.inverse() * (out.world - shoulder)
	else:
		out.world = shoulder + chest.turn * out.arm
	return out


func _hand_curve(keys: Array, t: float) -> Dictionary:
	var ways := keys.map(func(k: Array) -> Array: return [k[0], (k[1].arm as Vector3).normalized()])
	var longs := keys.map(func(k: Array) -> Array: return [k[0], (k[1].arm as Vector3).length()])
	var worlds := keys.map(func(k: Array) -> Array: return [k[0], k[1].world])
	var helds := keys.map(func(k: Array) -> Array: return [k[0], k[1].held])
	return {arm = (_curve(ways, t) as Vector3).normalized() * (_curve(longs, t) as float), world = _curve(worlds, t), held = _curve(helds, t)}


func _grip_key(s: String, value: Dictionary, c: Dictionary) -> Dictionary:
	var chest := _chest(c)
	var turn: Quaternion = value.turn if value.has("turn") else _palm(-1.0 if s == "r" else 1.0, value.way, value.palm)
	return {near = chest.turn.inverse() * turn, world = turn, held = 1.0} if value.held > 0.5 else {near = turn, world = chest.turn * turn, held = 0.0}


func _grip_curve(keys: Array, t: float) -> Dictionary:
	var helds := keys.map(func(k: Array) -> Array: return [k[0], k[1].held])
	return {near = _swing(keys, "near", t), world = _swing(keys, "world", t), held = _curve(helds, t)}


## Da una rotazione all'altra per la via più corta, frenando solo dove poi sta ferma.
static func _swing(keys: Array, space: String, t: float) -> Quaternion:
	if t <= keys[0][0]:
		return keys[0][1][space]
	for i in keys.size() - 1:
		if t < keys[i + 1][0]:
			var here: Quaternion = keys[i][1][space]
			var there: Quaternion = keys[i + 1][1][space]
			var from := 1.0 if i > 0 and here.angle_to(keys[i - 1][1][space]) > 0.05 else 0.0
			var into := 1.0 if i + 2 < keys.size() and there.angle_to(keys[i + 2][1][space]) > 0.05 else 0.0
			var x: float = (t - keys[i][0]) / (keys[i + 1][0] - keys[i][0])
			var x2 := x * x
			var x3 := x2 * x
			return here.slerp(there, clampf(3.0 * x2 - 2.0 * x3 + from * (x3 - 2.0 * x2 + x) + into * (x3 - x2), 0.0, 1.0))
	return keys[-1][1][space]


## Come gira una mano rispetto al riposo (posa a T: dita in fuori, palmo in giù) per puntare le dita lì e il palmo là.
static func _palm(s: float, fingers: Vector3, palm: Vector3) -> Quaternion:
	fingers = fingers.normalized()
	palm = palm.slide(fingers).normalized()
	var here := Basis(Vector3(s, 0, 0), Vector3.DOWN, Vector3(s, 0, 0).cross(Vector3.DOWN))
	return (Basis(fingers, palm, fingers.cross(palm)) * here.inverse()).get_rotation_quaternion()


# --- la posa ------------------------------------------------------------------------------------------------------------------------------

## (gira a sinistra, piega in avanti, pende a sinistra), gradi.
static func turning(a: Vector3) -> Quaternion:
	return Quaternion(Vector3.UP, deg_to_rad(a.x)) * Quaternion(Vector3.RIGHT, deg_to_rad(a.y)) * Quaternion(Vector3.FORWARD, deg_to_rad(a.z))


## Dove sta il petto e quanto è girato rispetto al fermo.
func _chest(c: Dictionary) -> Dictionary:
	var low := turning(c.pr)
	var high := turning(c.pr + c.c)
	var at: Vector3 = _idle[_b.Hips].origin + c.p
	var bone := _b.Hips
	var turn := low
	for part: String in _spine:
		var next := _b[part]
		at += turn * (_idle[next].origin - _idle[bone].origin)
		turn = low.slerp(high, _spine[part])
		bone = next
	return {at = at, turn = high}


func _shoulder(s: String, chest: Dictionary) -> Vector3:
	return chest.at + chest.turn * (_idle[_b[_side(s) + "UpperArm"]].origin - _idle[_top].origin)


## `settle` 1 = il fermo, osso per osso (all'inizio e in fondo alla clip).
func _pose(c: Dictionary, settle: float) -> void:
	var up := _parent[_b.Hips]
	while up >= 0:
		_turn[up] = _rest[up].basis.get_rotation_quaternion()
		up = _parent[up]
	var low := turning(c.pr)
	var high := turning(c.pr + c.c)
	_at[_b.Hips] = _idle[_b.Hips].origin + c.p
	_turn[_b.Hips] = low * _idle[_b.Hips].basis.get_rotation_quaternion()
	for part: String in _spine:
		_put(_b[part], low.slerp(high, _spine[part]) * _idle[_b[part]].basis.get_rotation_quaternion(), settle)
	var look := turning(c.h)
	var off := high.angle_to(look)
	if off > deg_to_rad(NECK_MOST):
		look = high.slerp(look, deg_to_rad(NECK_MOST) / off)
	_put(_b.Neck, high.slerp(look, NECK) * _idle[_b.Neck].basis.get_rotation_quaternion(), settle)
	_put(_b.Head, look * _idle[_b.Head].basis.get_rotation_quaternion(), settle)
	for s: String in ["r", "l"]:
		_leg(s, c, settle)
		_arm(s, c, settle, high)


func _put(bone: int, turn: Quaternion, settle: float) -> void:
	var above := _parent[bone]
	_at[bone] = _at[above] + _turn[above] * _offset(bone)
	if settle > 0.0:
		turn = turn.slerp((_turn[above] * _idle_local[bone]).normalized(), settle)
	_turn[bone] = turn.normalized()


func _leg(s: String, c: Dictionary, settle: float) -> void:
	var side := _side(s)
	var foot := _b[side + "Foot"]
	var toes := _b[side + "Toes"]
	var turn: Vector2 = c[s + "t"]
	var way := Quaternion(Vector3.UP, deg_to_rad(turn.x))
	var tip := Quaternion(Vector3.RIGHT, deg_to_rad(turn.y))
	var ankle := _idle[foot].origin
	var ground := Vector3(ankle.x, 0.0, ankle.z)
	var pivot := Vector3(_idle[toes].origin.x, 0.0, _idle[toes].origin.z) if turn.y > 0.0 else ground - Vector3(0.0, 0.0, 0.06 * unit)
	var at: Vector3 = ground + c[s + "f"] + way * (pivot - ground) + way * (tip * (ankle - pivot))
	var toe := _idle[toes].origin - ankle
	var knee := _idle[_b[side + "LowerLeg"]].origin - _idle[_b[side + "UpperLeg"]].origin
	knee = knee.slide((ankle - _idle[_b[side + "UpperLeg"]].origin).normalized()).normalized()
	var pole := way * (knee * 0.5 + Vector3(toe.x, 0.0, toe.z).normalized())
	_two(_b[side + "UpperLeg"], _b[side + "LowerLeg"], foot, at, pole, Vector3.BACK, settle)
	_put(foot, way * tip * _idle[foot].basis.get_rotation_quaternion(), settle)
	_put(toes, way * (Quaternion.IDENTITY if turn.y > 0.0 else tip) * _idle[toes].basis.get_rotation_quaternion(), settle)


func _arm(s: String, c: Dictionary, settle: float, chest: Quaternion) -> void:
	var side := _side(s)
	var out := -1.0 if s == "r" else 1.0
	var collar := _b[side + "Shoulder"]
	var upper := _b[side + "UpperArm"]
	var lower := _b[side + "LowerArm"]
	var hand := _b[side + "Hand"]
	var base := _shoulder(s, _chest(c))
	var goal: Vector3 = (base + chest * (c[s + "h"].arm as Vector3)).lerp(c[s + "h"].world, c[s + "h"].held)
	# la spalla va un po' dietro al braccio
	var still := chest * (_idle[upper].origin - _idle[collar].origin)
	var was := chest * ((_home[s + "h"].at as Vector3).normalized())
	var follow := _between(still.normalized(), (still.normalized() + ((goal - base).normalized() - was) * FOLLOWS).normalized())
	var lifted := Quaternion((chest * Vector3.BACK).normalized(), deg_to_rad(c[s + "s"] * out))
	_put(collar, lifted * follow * chest * _idle[collar].basis.get_rotation_quaternion(), settle)
	_two(upper, lower, hand, goal, chest * (c[s + "e"] as Vector3), Vector3.FORWARD, settle)
	var grip := (chest * (c[s + "g"].near as Quaternion)).slerp(c[s + "g"].world, c[s + "g"].held)
	# mezzo giro del polso lo fa l'avambraccio
	var way := (_rest[hand].origin - _rest[lower].origin).normalized()
	var fore := _turn[lower] * _rest[lower].basis.get_rotation_quaternion().inverse()
	var spin := fore.inverse() * grip
	var angle := wrapf(2.0 * atan2(Vector3(spin.x, spin.y, spin.z).dot(way), spin.w), -PI, PI)
	if _spin.has(hand):
		angle = _spin[hand] + wrapf(angle - _spin[hand], -PI, PI)
	_spin[hand] = angle
	_put(lower, fore * Quaternion(way, angle * TWIST) * _rest[lower].basis.get_rotation_quaternion(), settle)
	_put(hand, grip * _rest[hand].basis.get_rotation_quaternion(), settle)
	_low = minf(_low, _at[hand].y)
	for finger: String in FINGERS:
		for joint: String in JOINTS:
			_finger(side, finger + joint, c[s + "c"], settle)
	for joint: String in ["ThumbMetacarpal", "ThumbProximal", "ThumbDistal"]:
		_finger(side, joint, c[s + "c"], settle)


func _finger(side: String, joint: String, curl: float, settle: float) -> void:
	if not _b.has(side + joint):
		return
	var bone := _b[side + joint]
	var open := _sk.get_bone_rest(bone).basis.get_rotation_quaternion()
	var track := FIST.find_track(NodePath("%GeneralSkeleton:Right" + joint), Animation.TYPE_ROTATION_3D)
	var shut := open
	if track >= 0:
		shut = FIST.track_get_key_value(track, 0)
		if side == "Left":
			shut = Quaternion(shut.x, -shut.y, -shut.z, shut.w)
	_put(bone, _turn[_parent[bone]] * open.slerp(shut, curl), settle)


static func _between(a: Vector3, b: Vector3) -> Quaternion:
	return Quaternion(a, b) if a.dot(b) > -0.9999 else Quaternion(a.cross(Vector3.UP).normalized(), PI)


## Due ossa che portano la punta in `goal`, col gomito o il ginocchio verso `pole` (a riposo guarda `rest_pole`).
func _two(a: int, b: int, tip: int, goal: Vector3, pole: Vector3, rest_pole: Vector3, settle: float) -> void:
	_at[a] = _at[_parent[a]] + _turn[_parent[a]] * _offset(a)
	var la := _offset(b).length()
	var lb := _offset(tip).length()
	var way := (goal - _at[a]).normalized()
	var far := clampf(_at[a].distance_to(goal), absf(la - lb) + 0.02, (la + lb) * 0.997)
	var along := (la * la - lb * lb + far * far) / (2.0 * far)
	var aside := pole.slide(way).normalized()
	var joint := _at[a] + way * along + aside * sqrt(maxf(la * la - along * along, 0.0))
	var end := _at[a] + way * far
	var hinge := way.cross(aside)
	_missed[tip] = maxf(_missed.get(tip, 0.0), end.distance_to(goal))
	var first := _aim(_rest[b].origin - _rest[a].origin, rest_pole, joint - _at[a], hinge) * _rest[a].basis.get_rotation_quaternion()
	var second := _aim(_rest[tip].origin - _rest[b].origin, rest_pole, end - joint, hinge) * _rest[b].basis.get_rotation_quaternion()
	_put(a, first, settle)
	_put(b, second, settle)


## La rotazione che porta l'osso da `rest_way` a `way`, col cardine da quello di riposo a `hinge`.
static func _aim(rest_way: Vector3, rest_pole: Vector3, way: Vector3, hinge: Vector3) -> Quaternion:
	rest_way = rest_way.normalized()
	way = way.normalized()
	var from := rest_way.cross(rest_pole).normalized()
	var to := hinge.slide(way).normalized()
	return (Basis(way, to, way.cross(to)) * Basis(rest_way, from, rest_way.cross(from)).inverse()).get_rotation_quaternion()


# --- la clip ------------------------------------------------------------------------------------------------------------------------------

## `into`, `back` = secondi per lasciare la posa del fermo e per tornarci (0 = la clip non comincia, o non finisce, nel fermo).
func bake(length: float, handles: Callable, into := 0.12, back := 0.25, loop := false, fps := FPS) -> Animation:
	var clip := Animation.new()
	clip.length = length
	clip.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	_missed.clear()
	_spin.clear()
	_low = 9.0
	var count := roundi(length * fps) + 1
	var moved := range(_sk.get_bone_count()).filter(_moves)
	var turns := {}
	var hips: PackedVector3Array = []
	for i in count:
		var t := length * i / (count - 1)
		var settle := 0.0
		if into > 0.0:
			settle = 1.0 - smoothstep(0.0, into, t)
		if back > 0.0:
			settle = maxf(settle, smoothstep(length - back, length, t))
		var c: Dictionary = handles.call(t)
		c.p = (c.p as Vector3).lerp(Vector3.ZERO, settle)
		_pose(c, settle)
		hips.append(_at[_b.Hips] / (_scale * _sk.motion_scale))
		for bone: int in moved:
			var local := (_turn[_parent[bone]].inverse() * _turn[bone]).normalized() if _parent[bone] >= 0 else _turn[bone]
			var list: Array = turns.get_or_add(bone, [])
			list.append(-local if not list.is_empty() and local.dot(list[-1]) < 0.0 else local)
	for bone in _still_bones:
		if not turns.has(bone):
			turns[bone] = [_idle_local[bone]]
	var prefix := "%" + _sk.name + ":"
	for bone: int in turns:
		var track := clip.add_track(Animation.TYPE_ROTATION_3D)
		clip.track_set_path(track, NodePath(prefix + _sk.get_bone_name(bone)))
		var list: Array = turns[bone]
		var still := list.all(func(q: Quaternion) -> bool: return q.angle_to(list[0]) < 0.003)
		var fingers := _is_finger(bone)
		for i in (1 if still else count):
			if fingers and i % 2 == 1 and i < count - 1:
				continue                       # per le dita bastano metà delle chiavi
			clip.rotation_track_insert_key(track, length * i / (count - 1), _tidy(list[i]))
	var move := clip.add_track(Animation.TYPE_POSITION_3D)
	clip.track_set_path(move, NodePath(prefix + "Hips"))
	for i in count:
		clip.position_track_insert_key(move, length * i / (count - 1), hips[i].snappedf(TIDY))
	for bone: int in _idle_place:
		var place := clip.add_track(Animation.TYPE_POSITION_3D)
		clip.track_set_path(place, NodePath(prefix + _sk.get_bone_name(bone)))
		clip.position_track_insert_key(place, 0.0, _idle_place[bone])
	clip.optimize(0.01, 0.01, 4)
	report = "%.2f s  mancati: mani %.2f %.2f piedi %.2f %.2f  polso più basso %.2f" % [length, _missed[_b.RightHand], _missed[_b.LeftHand], _missed[_b.RightFoot], _missed[_b.LeftFoot], _low]
	return clip


## Una posa ferma: `key` come una chiave di `play`; solo braccia e mani.
func still(key: Dictionary) -> Animation:
	_pose(play([[0.0, {}], [1.0, key], [2.0, {}]]).call(1.0), 0.0)
	var clip := Animation.new()
	clip.length = 0.1
	for bone in _sk.get_bone_count():
		var name := _sk.get_bone_name(bone)
		if _moves(bone) and (name.begins_with("Left") or name.begins_with("Right")) and not ["Leg", "Foot", "Toe"].any(func(part: String) -> bool: return part in name):
			var track := clip.add_track(Animation.TYPE_ROTATION_3D)
			clip.track_set_path(track, NodePath("%" + _sk.name + ":" + name))
			clip.rotation_track_insert_key(track, 0.0, _tidy((_turn[_parent[bone]].inverse() * _turn[bone]).normalized()))
	return clip


## Come sta una cosa nello spazio di quella mano, nell'ultima posa calcolata: `how` = come guarda nel mondo, e dove rispetto al polso.
func in_hand(s: String, how: Transform3D) -> Transform3D:
	var hand := _b[_side(s) + "Hand"]
	return Transform3D(Basis(_turn[hand]), Vector3.ZERO).inverse() * how


static func _tidy(q: Quaternion) -> Quaternion:
	return Quaternion(snappedf(q.x, TIDY), snappedf(q.y, TIDY), snappedf(q.z, TIDY), snappedf(q.w, TIDY))


## Le ossa che un gesto muove: del corpo umanoide tutte, tranne gli occhi; l'osso dell'arma no.
func _moves(bone: int) -> bool:
	var name := _sk.get_bone_name(bone)
	return _spine.has(name) or name in ["Hips", "Neck", "Head"] or ((name.begins_with("Left") or name.begins_with("Right")) and not "Eye" in name)


func _is_finger(bone: int) -> bool:
	var name := _sk.get_bone_name(bone)
	return ["Thumb", "Index", "Middle", "Ring", "Little"].any(func(part: String) -> bool: return part in name)


## La stessa recita dall'altra mano.
static func mirrored(keys: Array) -> Array:
	return keys.map(func(key: Array) -> Array:
		var out := {}
		for handle: String in key[1]:
			var value: Variant = key[1][handle]
			var name := handle if handle in ["p", "pr", "c", "h"] else ("l" if handle[0] == "r" else "r") + handle[1]
			if value is Vector3:
				value *= Vector3(-1, 1, -1) if handle in ["pr", "c", "h"] else Vector3(-1, 1, 1)
			elif value is Vector2:
				value *= Vector2(-1, 1)
			elif value is Dictionary:
				value = (value as Dictionary).duplicate()
				for part: String in value:
					if value[part] is Vector3:
						value[part] *= Vector3(-1, 1, 1)
			out[name] = value
		return [key[0], out])
