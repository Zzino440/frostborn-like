class_name CoffinRise
extends RefCounted
## Come un morto si alza dal suo sarcofago (docs/dungeon.md → «Come si alza dal sarcofago»): spinge via il coperchio, si aggrappa ai
## bordi, si tira a sedere, guarda chi c'è, si mette in piedi, sale sul bordo e scende. Una clip sola, calcolata sulle misure di quel
## corpo e di quel sarcofago mentre la stanza si monta: vale per ogni scheletro umanoide, un re nuovo non vuole niente. In gioco è una
## clip come le altre, nessun calcolo.
## Le chiavi sono nello spazio del sarcofago, in metri: +Y su, +Z verso i piedi (da dove scende), +X la sua sinistra. Mani e piedi si
## dicono con un punto, braccia e gambe ci arrivano da sole (due ossa); ogni osso gira rispetto a com'è a riposo, quindi gli assi dello
## scheletro non contano.

const FPS := 30.0
## Il pezzo `sarcophagus` del kit, grande 1 (tools/blender/barrow_kit/props.py): mezze misure dentro e fuori, fondo e bordo.
const INSIDE := Vector3(0.445, 0.24, 1.07)
const OUTSIDE := Vector3(0.625, 0.85, 1.25)
const PLINTH := 0.875
const LID := Vector2(0.725, 0.17)      ## coperchio: mezza larghezza e spessore
const STEP_OUT := 0.95                 ## metri fra il sarcofago e dove si ferma

## I tempi del gesto, dalla prima spinta sul coperchio. Non sono ancora secondi: un corpo fermo da secoli ci mette di più in certi
## punti (`PACE`). I secondi li dà `when`, e la clip dura `when(LENGTH)`.
const SLIDES := 0.5                    ## il coperchio comincia a scorrere
const TIPS := 1.6                      ## è fuori dal bordo: si rovescia
const FALLS := 1.88                    ## tocca terra
const GRABS := [1.52, 2.35]            ## la destra, poi la sinistra, sul bordo
const LOOKS := 3.45                    ## seduto, alza la testa
const STANDS := 4.6                    ## in piedi
const RIM_STEP := 5.2                  ## il piede destro è sul bordo
const LANDS := 5.92                    ## il sinistro è a terra
const FOLLOWS := 6.3                   ## anche il destro
const LENGTH := 6.9
## Quanto rallenta, da quando a quando: si tira su a fatica, resta a testa bassa, in piedi rimette a posto il collo e le spalle.
const PACE: Array[Vector2] = [Vector2(1.9, 1.0), Vector2(2.2, 1.35), Vector2(2.9, 1.45), Vector2(3.2, 2.9), Vector2(3.4, 2.6), Vector2(3.6, 1.1), Vector2(4.5, 1.1),
		Vector2(4.64, 3.4), Vector2(4.82, 3.2), Vector2(4.98, 1.1), Vector2(5.2, 1.0)]
## Quando mani e piedi toccano davvero qualcosa: lì devono arrivare al loro punto (`worst`).
const TOUCH := {
	"RightHand": [[1.52, 3.5], [3.82, 3.95]], "LeftHand": [[2.35, 3.5], [3.82, 3.95]],
	"RightFoot": [[0.0, LENGTH]], "LeftFoot": [[0.0, LENGTH]],
}

const ARMS := ["Shoulder", "UpperArm", "LowerArm", "Hand"]
const FINGERS := ["Index", "Middle", "Ring", "Little"]
const JOINTS := {"Proximal": 34.0, "Intermediate": 46.0, "Distal": 28.0}      ## gradi delle dita chiuse sul bordo
const SPINE := {"Spine": 0.36, "Chest": 0.34, "UpperChest": 0.3}               ## come si divide la curva della schiena
const TWIST := 0.6                     ## parte della torsione del polso che fa l'avambraccio

var clip := Animation.new()
var out := 0.0                         ## metri dal centro del sarcofago a dove si ferma
var worst := {}                        ## per le prove: di quanto una mano o un piede non arriva al suo punto (m)

var _skeleton: Skeleton3D
var _scale := 1.0
var _in: Vector3
var _rim: Vector3
var _rest: Array[Transform3D] = []     ## riposo di ogni osso, nello spazio dello scheletro, in metri veri
var _idle: Array[Transform3D] = []     ## la prima posa del fermo, idem
var _idle_turn: Array[Quaternion] = [] ## …e le sue rotazioni locali
var _turn: Array[Quaternion] = []      ## la posa che si sta calcolando: rotazioni globali…
var _at: PackedVector3Array = []       ## …e dove sta ogni osso
var _bones: Dictionary[String, int] = {}
var _parent: PackedInt32Array = []
var _keys := {}
var _spin: Dictionary[String, float] = {}        ## quanto è girato ogni avambraccio
var _armed := false                    ## ha un'arma nella destra: la tiene
var _shield := false                   ## ha qualcosa nella sinistra


## `size` = quanto è grande il sarcofago rispetto al pezzo del kit. `who` guarda +Z, già alla scala del gioco.
static func of(who: Node3D, idle: Animation, size := Vector3.ONE) -> CoffinRise:
	var made := CoffinRise.new()
	made._read(who, idle, size)
	made._pose_keys()
	made._bake(idle)
	return made


# --- il corpo -----------------------------------------------------------------------------------------------------------------------------

func _read(who: Node3D, idle: Animation, size: Vector3) -> void:
	_skeleton = who.find_child("GeneralSkeleton", true, false)
	_scale = absf((who.global_transform.affine_inverse() * _skeleton.global_transform).basis.get_scale().y)      # allo specchio (Bound) è negativa
	_in = INSIDE * size
	_rim = OUTSIDE * size
	out = _rim.z + STEP_OUT
	var turns: Array[Quaternion] = []
	for i in _skeleton.get_bone_count():
		var place := _skeleton.get_bone_rest(i)
		_parent.append(_skeleton.get_bone_parent(i))
		_bones[_skeleton.get_bone_name(i)] = i
		turns.append(place.basis.get_rotation_quaternion())
		var above := _rest[_parent[i]] if _parent[i] >= 0 else Transform3D.IDENTITY
		_rest.append(above * Transform3D(Basis(turns[i]), place.origin * _scale))
	_idle_turn = turns.duplicate()
	var hips := _rest[_bones.Hips].origin
	for t in idle.get_track_count():
		var bone := _skeleton.find_bone(idle.track_get_path(t).get_concatenated_subnames())
		if bone >= 0 and idle.track_get_type(t) == Animation.TYPE_ROTATION_3D:
			_idle_turn[bone] = idle.rotation_track_interpolate(t, 0.0)
		elif bone == _bones.Hips and idle.track_get_type(t) == Animation.TYPE_POSITION_3D:
			hips = idle.position_track_interpolate(t, 0.0) * _skeleton.motion_scale * _scale
	for i in _rest.size():
		var above := _idle[_parent[i]] if _parent[i] >= 0 else Transform3D.IDENTITY
		_idle.append(above * Transform3D(Basis(_idle_turn[i]), _offset(i)))
		if i == _bones.Hips:
			_idle[i].origin = hips
	for held: BoneAttachment3D in _skeleton.find_children("*", "BoneAttachment3D", true, false):
		if held.find_children("*", "MeshInstance3D", true, false):
			_armed = _armed or held.bone_name in [&"RightHand", &"B-handProp.R"]
			_shield = _shield or held.bone_name == &"LeftHand"


## Dov'è un osso rispetto al suo genitore, in metri, con gli assi del genitore.
func _offset(bone: int) -> Vector3:
	return _skeleton.get_bone_rest(bone).origin * _scale


func _long(from: String, to: String) -> float:
	return _rest[_bones[from]].origin.distance_to(_rest[_bones[to]].origin)


# --- le pose ------------------------------------------------------------------------------------------------------------------------------

func _key(channel: String, keys: Array) -> void:
	_keys[channel] = keys


## Il gesto. Le altezze vengono dal sarcofago, le distanze dalle ossa: un re di due metri e settanta e un morto di due fanno la stessa cosa.
func _pose_keys() -> void:
	var leg := _long("LeftUpperLeg", "LeftLowerLeg") + _long("LeftLowerLeg", "LeftFoot")
	var trunk := _long("Hips", "Neck")
	var wide := absf(_rest[_bones.LeftUpperArm].origin.x)
	var palm := _long("LeftHand", "LeftMiddleProximal")
	var sole := minf(_rest[_bones.LeftFoot].origin.y, _idle[_bones.LeftFoot].origin.y)
	var tall: float = _idle[_bones.Hips].origin.y       # bacino da in piedi, dal pavimento
	var thick := trunk * 0.3                            # mezzo spessore del corpo
	var lies := minf(_in.z - _rest[_bones.Hips].origin.y - 0.03, 0.02)       # bacino da disteso (z): i piedi toccano quasi in fondo
	var ledge := _rim.z - 0.13 * leg                    # caviglia, col piede sul bordo
	var stance := ledge - 0.72 * leg                    # caviglia destra, in piedi nel sarcofago
	var foot_x := absf(_rest[_bones.LeftFoot].origin.x) * 0.72
	var home := Vector3(0.0, 0.0, out)
	var end := home + _idle[_bones.Hips].origin

	_key("hips", [[0.0, Vector3(0.0, _in.y + thick, lies)], [1.7, Vector3(0.0, _in.y + thick, lies)], [2.5, Vector3(0.0, _in.y + thick * 0.95, lies + 0.02)],
			[3.2, Vector3(0.0, _in.y + thick * 0.9, lies + 0.06)], [3.65, Vector3(0.0, _in.y + thick * 0.95, lies + 0.08)],
			[4.0, Vector3(0.02, _in.y + tall * 0.4, stance - 0.34 * leg)], [STANDS, Vector3(0.0, _in.y + tall * 0.99, stance + 0.03 * leg)],
			[4.85, Vector3(foot_x * 0.5, _in.y + tall * 0.965, stance + 0.09 * leg)], [RIM_STEP, Vector3(foot_x * 0.45, _in.y + tall * 0.97, stance + 0.36 * leg)],
			[5.5, Vector3(-foot_x * 0.35, _rim.y + tall * 0.84, ledge - 0.02 * leg)], [5.72, Vector3(-foot_x * 0.1, _rim.y + tall * 0.66, ledge + 0.33 * leg)],
			[LANDS, Vector3(foot_x * 0.35, tall * 0.92, out - 0.33 * leg)], [6.08, Vector3(foot_x * 0.5, tall * 0.8, out - 0.16 * leg)],
			[FOLLOWS, Vector3(foot_x * 0.2, tall * 0.88, out - 0.06 * leg)], [LENGTH - 0.15, end], [LENGTH, end]])
	# inclinazione (+ = in avanti), giro e fianco del bacino, in gradi
	_key("pelvis", [[0.0, Vector3(-90, 0, 0)], [2.2, Vector3(-90, 0, 0)], [2.75, Vector3(-62, -6, 0)], [3.2, Vector3(-28, 0, 0)], [3.65, Vector3(-18, 0, 0)],
			[4.0, Vector3(24, 4, 0)], [4.3, Vector3(18, 2, 0)], [STANDS, Vector3(-2, 0, 0)], [4.85, Vector3(4, 5, -4)], [RIM_STEP, Vector3(12, 9, 3)], [5.5, Vector3(8, 2, 3)],
			[5.75, Vector3(4, -9, -3)], [LANDS, Vector3(6, -10, -5)], [6.08, Vector3(15, -6, -3)], [FOLLOWS, Vector3(6, 0, 0)], [LENGTH, Vector3(0, 0, 0)]])
	# la schiena: il petto parte dopo il bacino e arriva dopo
	_key("back", [[0.0, Vector3(4, 0, 0)], [0.12, Vector3(9, 0, 0)], [0.4, Vector3(4, 0, 0)], [1.1, Vector3(10, 5, 0)], [1.9, Vector3(4, 0, 0)], [2.3, Vector3(12, -8, 0)],
			[2.8, Vector3(46, -5, 0)], [3.2, Vector3(48, 0, 0)], [LOOKS, Vector3(36, 0, 0)], [3.75, Vector3(38, 0, 0)], [4.1, Vector3(36, -5, 0)], [4.4, Vector3(20, 0, 0)],
			[STANDS + 0.06, Vector3(-9, 0, 0)], [4.95, Vector3(2, -8, 3)], [RIM_STEP, Vector3(18, -14, 0)], [5.52, Vector3(6, 0, -3)], [5.8, Vector3(4, 12, 2)],
			[LANDS, Vector3(10, 12, 4)], [6.14, Vector3(24, 6, 2)], [FOLLOWS + 0.1, Vector3(8, 0, 0)], [LENGTH, Vector3(0, 0, 0)]])
	# collo e testa: pende mentre si tira su, poi si alza a guardare
	_key("look", [[0.0, Vector3(8, 0, 0)], [1.6, Vector3(10, 0, 0)], [2.35, Vector3(4, 14, 0)], [2.75, Vector3(-8, 8, 6)], [3.15, Vector3(28, 0, 8)], [LOOKS, Vector3(-12, 0, 0)],
			[3.8, Vector3(-16, 0, 0)], [4.1, Vector3(-26, 0, 0)], [STANDS, Vector3(4, 0, 0)], [4.67, Vector3(6, 4, -17)], [4.71, Vector3(6, 4, -15)], [4.79, Vector3(-3, -6, 15)], [4.83, Vector3(-3, -5, 13)],
			[4.95, Vector3(3, 0, 0)], [RIM_STEP, Vector3(8, 6, 0)], [5.6, Vector3(-4, 0, 0)],
			[LANDS, Vector3(4, 0, 0)], [6.16, Vector3(-14, 0, 0)], [LENGTH, Vector3(0, 0, 0)]])
	# spalle: si alzano quando il peso è sulle mani
	_key("shrug", [[0.0, 0.0], [1.9, 0.0], [2.5, 10.0], [3.2, 13.0], [3.6, 9.0], [4.0, 16.0], [4.4, 4.0], [STANDS, -2.0], [4.72, 9.0], [4.82, -5.0], [4.95, 0.0], [LANDS, 0.0], [6.1, 7.0], [LENGTH, 0.0]])

	# un corpo secco che trema quando fa forza
	_key("shiver", [[0.0, 0.0], [1.3, 0.0], [1.5, 0.8], [2.3, 0.7], [2.7, 1.5], [3.1, 0.5], [3.45, 0.35], [3.9, 1.4], [4.5, 0.3], [5.0, 0.0], [LENGTH, 0.0]])

	# --- mani: polso, verso delle dita, verso del palmo
	var on_rim := Vector3(_in.x - palm * 0.1, _rim.y + 0.035 * _scale * 1.4, 0.0)
	var pull := lies - trunk * 0.15                     # dove si aggrappa (z), accanto ai fianchi: la spalla ci passa sopra senza schiacciare il braccio
	var above := _rim.y - _in.y - thick                 # …ma non più in là di dove il braccio arriva da disteso
	var arm_long := (_long("LeftUpperArm", "LeftLowerArm") + _long("LeftLowerArm", "LeftHand")) * 0.98
	var aside := on_rim.x - wide
	pull = minf(pull, lies - (_rest[_bones.LeftUpperArm].origin.y - _rest[_bones.Hips].origin.y) + sqrt(maxf(arm_long * arm_long - aside * aside - above * above, 0.0)))
	var push := lerpf(pull, stance - 0.25 * leg + 0.5 * trunk, 0.6)          # dove spinge per alzarsi, più vicino ai piedi
	var chest_y := _in.y + thick * 2.0
	for s: float in [1.0, -1.0]:
		var arm := "Left" if s > 0.0 else "Right"
		var wrist: Vector3 = _idle[_bones[arm + "Hand"]].origin - _idle[_bones.Hips].origin
		if _armed:                       # con l'arma davanti al petto l'altra mano aspetta lì accanto
			wrist.x = s * maxf(absf(wrist.x), wide * 0.95)
		var grab: float = GRABS[0] if s < 0.0 else GRABS[1]
		var rest_at := Vector3(on_rim.x * s, on_rim.y, pull)
		if _shield and s > 0.0:          # il pugno dietro lo scudo, che si appoggia di traverso sul bordo
			rest_at = Vector3(rest_at.x - 0.06, rest_at.y + 0.06, lies + trunk * 0.1)
		var lift_at := Vector3(rest_at.x, rest_at.y, push)
		var down := Vector3(0.0, -1.0, 0.0)
		var outward := Vector3(s, -0.12, 0.1)
		if _shield and s > 0.0:          # di taglio, non steso come un tavolo
			outward = Vector3(0.15, -0.1, 1.0)
			down = Vector3(-1.0, -0.35, 0.0)
		var at_hips := func(time: float, more: Vector3) -> Vector3:
			return _value("hips", time) + wrist + Vector3(more.x * s, more.y, more.z) * trunk
		var hand: Array = []
		var point: Array = []
		var flat: Array = []
		var curl: Array = []
		if _armed and s < 0.0:           # l'arma riposa sul petto, la lama verso la spalla
			hand = [[0.0, Vector3(-wide * 0.35, chest_y, lies)], [0.95, Vector3(-wide * 0.35, chest_y, lies)]]
			point = [[0.0, Vector3(0.9, -0.1, 0.35)], [0.95, Vector3(0.9, -0.1, 0.35)]]
			flat = [[0.0, down], [0.95, down]]
		elif _shield and s > 0.0:        # lo scudo sul petto
			hand = [[0.0, Vector3(0.0, chest_y, lies - trunk * 0.3)], [1.7, Vector3(0.0, chest_y, lies - trunk * 0.3)]]
			point = [[0.0, Vector3(-1.0, 0.0, 0.2)], [1.7, Vector3(-1.0, 0.0, 0.2)]]
			flat = [[0.0, Vector3.DOWN], [1.7, Vector3.DOWN]]
		else:                            # i palmi contro il coperchio
			var lid := Vector3(minf(wide * 0.75, _in.x * 0.62) * s, _rim.y - 0.13, lies - trunk * 0.55)
			hand = [[0.0, lid], [0.1, lid + Vector3.UP * 0.05], [0.3, lid], [SLIDES, lid], [0.95, lid + Vector3((0.02 if s > 0.0 else 0.24) * trunk, 0.0, 0.0)]]
			point = [[0.0, Vector3(0.15 * s, 0.0, -1.0)], [0.8, Vector3(0.3 * s, 0.1, -1.0)]]
			flat = [[0.0, Vector3.UP], [0.8, Vector3.UP]]
			if s > 0.0:                  # la sinistra lo accompagna, poi ricade
				hand.append_array([[1.35, lid + Vector3(0.0, 0.05, 0.05)], [1.8, Vector3(_in.x * 0.6, chest_y, lies - trunk * 0.35)]])
				point.append_array([[1.35, Vector3(0.6, 0.4, -0.7)], [1.8, Vector3(0.6, 0.8, 0.0)]])
				flat.append_array([[1.35, Vector3(0.5, 0.8, 0.3)], [1.8, Vector3(0.75, -0.5, 0.3)]])
		curl = [[0.0, 0.0], [grab - 0.16, 0.0], [grab + 0.05, 1.0], [3.92, 1.0], [4.25, 0.25], [LENGTH, 0.3]]
		hand.append_array([[grab - 0.14, rest_at + Vector3(-0.05 * s, 0.24 * trunk, -0.04)], [grab, rest_at], [3.5, rest_at], [3.66, rest_at.lerp(lift_at, 0.5) + Vector3.UP * 0.09],
				[3.82, lift_at], [3.96, lift_at],
				[4.4, at_hips.call(4.4, Vector3(0.3, 0.12, 0.05))], [STANDS + 0.08, at_hips.call(STANDS, Vector3(0.36, 0.06, -0.1))],
				[4.9, at_hips.call(4.9, Vector3(0.28, 0.05, -0.02))],
				[RIM_STEP, at_hips.call(RIM_STEP, Vector3(0.36, 0.24, 0.3 * s))], [5.55, at_hips.call(5.55, Vector3(0.5, 0.34, 0.05))],
				[5.8, at_hips.call(5.8, Vector3(0.56, 0.42, -0.2 * s))], [LANDS + 0.04, at_hips.call(LANDS, Vector3(0.5, 0.34, -0.1 * s))],
				[6.16, at_hips.call(6.16, Vector3(0.34, 0.02, 0.08))], [LENGTH - 0.1, home + _idle[_bones[arm + "Hand"]].origin], [LENGTH, home + _idle[_bones[arm + "Hand"]].origin]])
		point.append_array([[grab - 0.14, Vector3(0.55 * s, 0.8, 0.1)], [grab, outward], [4.1, outward], [4.4, Vector3(0.45 * s, -0.8, 0.25)], [STANDS, Vector3(0.3 * s, -1.0, 0.1)],
				[RIM_STEP, Vector3(0.45 * s, -0.8, 0.3)], [5.75, Vector3(0.7 * s, -0.6, 0.2)], [6.16, Vector3(0.3 * s, -1.0, 0.25)], [LENGTH, Vector3(0.15 * s, -1.0, 0.2)]])
		flat.append_array([[grab - 0.14, Vector3(0.75 * s, -0.55, 0.0)], [grab, down], [4.1, down], [4.4, Vector3(-0.7 * s, -0.4, -0.35)], [STANDS, Vector3(-1.0 * s, 0.0, -0.2)],
				[RIM_STEP, Vector3(-0.7 * s, -0.5, -0.2)], [5.75, Vector3(-0.5 * s, -0.8, -0.1)], [6.16, Vector3(-1.0 * s, 0.0, -0.1)], [LENGTH, Vector3(-1.0 * s, 0.0, -0.1)]])
		if _shield and s > 0.0:          # non spinge sul bordo: lo scudo viene su con lui
			hand = hand.filter(func(key: Array) -> bool: return key[0] <= 3.4 or key[0] >= 4.4)
			hand.insert(hand.size() - 10, [3.4, rest_at])
			hand.insert(hand.size() - 10, [4.0, at_hips.call(4.0, Vector3(0.3, 0.45, 0.4))])
		_key(arm + "Hand", hand)
		var grip: Array = []
		for i in point.size():
			grip.append([point[i][0], _palm_turn(s, point[i][1], flat[i][1])])
		_key(arm + "Grip", grip)
		_key(arm + "Curl", curl)
		var forced := Vector3(0.95 * s, -0.5, -0.1) if _shield and s > 0.0 else Vector3(0.7 * s, 0.6, -0.7)
		_key(arm + "Elbow", [[0.0, Vector3(0.9 * s, -0.5, 0.2)], [1.2, Vector3(0.9 * s, -0.4, 0.0)], [2.3, Vector3(0.9 * s, -0.5, -0.2)], [2.9, Vector3(0.6 * s, -0.1, -0.9)], [3.5, Vector3(0.6 * s, 0.1, -1.0) if forced.y > 0.0 else forced],
				[4.1, forced], [4.45, Vector3(0.8 * s, 0.0, -0.8)], [5.8, Vector3(0.6 * s, -0.25, -0.8)], [LENGTH, Vector3(0.6 * s, -0.1, -0.9)]])

		# --- piedi: caviglia, punta (gradi, + = giù) e in fuori
		var foot := "Left" if s > 0.0 else "Right"
		var heel := Vector3(foot_x * s, _in.y + sole, lies + leg * 0.965)
		var stand_z := stance + (0.16 * leg if s > 0.0 else 0.0)
		var planted := Vector3(foot_x * s, _in.y + sole, stand_z)
		var final: Vector3 = home + _idle[_bones[foot + "Foot"]].origin
		var late := 0.1 if s > 0.0 else 0.0
		var ankle: Array = [[0.0, heel + Vector3.UP * 0.05], [3.38 + late, heel + Vector3.UP * 0.05], [3.6 + late, heel.lerp(planted, 0.5) + Vector3.UP * 0.12 * leg], [3.82 + late, planted]]
		var toe: Array = [[0.0, Vector3(-68, 0, 0)], [3.38 + late, Vector3(-60, 0, 0)], [3.82 + late, Vector3(0, 8 * s, 0)]]
		if s < 0.0:                      # il destro: sul bordo, poi segue
			var top := Vector3(-foot_x * 0.75, _rim.y + sole, ledge)
			ankle.append_array([[4.74, planted], [5.0, planted.lerp(top, 0.45) + Vector3.UP * 0.34 * leg], [5.12, top + Vector3(0.0, 0.13 * leg, -0.06 * leg)], [RIM_STEP, top], [5.72, top],
					[LANDS, top + Vector3(0.0, 0.09 * leg, 0.05 * leg)], [6.12, top.lerp(final, 0.62) + Vector3.UP * 0.12 * leg], [FOLLOWS, final], [LENGTH, final]])
			toe.append_array([[4.74, Vector3(0, -8, 0)], [5.0, Vector3(16, -4, 0)], [RIM_STEP, Vector3(0, -6, 0)], [5.62, Vector3(2, -6, 0)], [LANDS, Vector3(46, -6, 0)], [6.14, Vector3(24, -4, 0)],
					[FOLLOWS, Vector3(0, 0, 0)], [LENGTH, Vector3(0, 0, 0)]])
		else:                            # il sinistro: spinge, passa sopra il bordo, atterra
			ankle.append_array([[5.16, planted], [5.36, planted + Vector3(0.0, 0.34 * leg, 0.02 * leg)], [5.52, Vector3(foot_x * 1.15, _rim.y + sole + 0.2 * leg, ledge - 0.24 * leg)],
					[5.68, Vector3(foot_x * 1.2, _rim.y + sole + 0.17 * leg, ledge + 0.36 * leg)], [LANDS, final], [LENGTH, final]])
			toe.append_array([[5.1, Vector3(0, 8, 0)], [5.32, Vector3(34, 8, 0)], [5.52, Vector3(26, 6, 0)], [5.75, Vector3(-14, 4, 0)], [LANDS - 0.03, Vector3(-6, 0, 0)], [LANDS + 0.05, Vector3(0, 0, 0)],
					[LENGTH, Vector3(0, 0, 0)]])
		_key(foot + "Foot", ankle)
		_key(foot + "Toe", toe)
		_key(foot + "Knee", [[0.0, Vector3(0.25 * s, 1.0, 0.1)], [3.3, Vector3(0.25 * s, 1.0, 0.1)], [3.9, Vector3(0.35 * s, 0.6, 1.0)], [STANDS, Vector3(0.12 * s, 0.1, 1.0)],
				[RIM_STEP, Vector3(0.25 * s, 0.2, 1.0)], [5.5, Vector3(0.25 * s, 0.1, 1.0)], [5.88, Vector3(0.35 * s, -0.7 if s < 0.0 else 0.1, 0.7)],
				[FOLLOWS, Vector3(0.25 * s, 0.0, 1.0)], [LENGTH, _idle_knee(foot)]])
	_key("settle", [[6.05, 0.0], [LENGTH - 0.05, 1.0]])


## Da che parte guarda il ginocchio nel fermo.
func _idle_knee(side: String) -> Vector3:
	var hip: Vector3 = _idle[_bones[side + "UpperLeg"]].origin
	var knee: Vector3 = _idle[_bones[side + "LowerLeg"]].origin
	var ankle: Vector3 = _idle[_bones[side + "Foot"]].origin
	var way := (ankle - hip).normalized()
	var bend := (knee - hip).slide(way)
	return bend.normalized() if bend.length() > 0.01 else Vector3.BACK


## Il secondo vero in cui arriva il momento `t` del gesto.
static func when(t: float) -> float:
	var out := minf(t, PACE[0].x) * PACE[0].y
	for i in PACE.size():
		var from := PACE[i]
		if t <= from.x:
			break
		var to := PACE[i + 1] if i + 1 < PACE.size() else Vector2(INF, from.y)
		var end := minf(t, to.x)
		var rate := from.y if to.x == INF else lerpf(from.y, to.y, (end - from.x) / (to.x - from.x))
		out += (from.y + rate) * 0.5 * (end - from.x)
	return out


## Il contrario di `when`.
static func _moment(seconds: float) -> float:
	var low := 0.0
	var high := LENGTH
	for i in 24:
		var middle := (low + high) * 0.5
		if when(middle) < seconds:
			low = middle
		else:
			high = middle
	return high


## Il valore di un canale al momento `t`: curva morbida che non supera mai le sue chiavi (dove due chiavi sono uguali sta ferma).
func _value(channel: String, t: float) -> Variant:
	var keys: Array = _keys[channel]
	if t <= keys[0][0]:
		return keys[0][1]
	for i in keys.size() - 1:
		if t < keys[i + 1][0]:
			var long: float = keys[i + 1][0] - keys[i][0]
			var x: float = (t - keys[i][0]) / long
			var a: Variant = keys[i][1]
			var b: Variant = keys[i + 1][1]
			var into: Variant = _slope(keys, i)
			var from: Variant = _slope(keys, i + 1)
			var x2 := x * x
			var x3 := x2 * x
			return a * (2.0 * x3 - 3.0 * x2 + 1.0) + into * (long * (x3 - 2.0 * x2 + x)) + b * (3.0 * x2 - 2.0 * x3) + from * (long * (x3 - x2))
	return keys[-1][1]


func _slope(keys: Array, i: int) -> Variant:
	var value: Variant = keys[i][1]
	if i == 0 or i == keys.size() - 1:
		return value * 0.0
	var before: float = keys[i][0] - keys[i - 1][0]
	var after: float = keys[i + 1][0] - keys[i][0]
	var d0: Variant = (value - keys[i - 1][1]) / before
	var d1: Variant = (keys[i + 1][1] - value) / after
	if value is Vector3:
		return Vector3(_tame(d0.x, d1.x, before, after), _tame(d0.y, d1.y, before, after), _tame(d0.z, d1.z, before, after))
	return _tame(d0, d1, before, after)


## Pendenza monotona (Fritsch–Carlson).
static func _tame(d0: float, d1: float, before: float, after: float) -> float:
	if d0 * d1 <= 0.0:
		return 0.0
	var w0 := 2.0 * after + before
	var w1 := after + 2.0 * before
	return (w0 + w1) / (w0 / d0 + w1 / d1)


# --- la clip ------------------------------------------------------------------------------------------------------------------------------

func _bake(idle: Animation) -> void:
	clip.length = when(LENGTH)
	var shown: Array[int] = []             # le ossa del fermo: le altre restano come sono
	var tracks := {}
	for t in idle.get_track_count():
		var bone := _skeleton.find_bone(idle.track_get_path(t).get_concatenated_subnames())
		if bone < 0 or idle.track_get_type(t) not in [Animation.TYPE_ROTATION_3D, Animation.TYPE_POSITION_3D]:
			continue
		var type := idle.track_get_type(t)
		if type == Animation.TYPE_POSITION_3D and bone != _bones.Hips:      # l'arma nella mano: dov'è nel fermo
			var place := clip.add_track(type)
			clip.track_set_path(place, idle.track_get_path(t))
			clip.position_track_insert_key(place, 0.0, idle.position_track_interpolate(t, 0.0))
		elif type == Animation.TYPE_ROTATION_3D:
			shown.append(bone)
	var prefix := "%" + _skeleton.name + ":"
	var moved: Array[int] = []
	for part: String in ["Hips", "Spine", "Chest", "UpperChest", "Neck", "Head"]:
		if _bones.has(part):
			moved.append(_bones[part])
	for side: String in ["Left", "Right"]:
		for part: String in ARMS + ["UpperLeg", "LowerLeg", "Foot"]:
			moved.append(_bones[side + part])
		if not _held(side):
			for finger: String in FINGERS:
				for joint: String in JOINTS:
					if _bones.has(side + finger + joint):
						moved.append(_bones[side + finger + joint])
	for bone in shown + moved:
		if not tracks.has(bone):
			tracks[bone] = clip.add_track(Animation.TYPE_ROTATION_3D)
			clip.track_set_path(tracks[bone], NodePath(prefix + _skeleton.get_bone_name(bone)))
	var hips := clip.add_track(Animation.TYPE_POSITION_3D)
	clip.track_set_path(hips, NodePath(prefix + "Hips"))
	for bone: int in tracks:
		if bone not in moved:
			clip.rotation_track_insert_key(tracks[bone], 0.0, _idle_turn[bone])
	var last := {}
	for frame in ceili(clip.length * FPS) + 1:
		var t := minf(frame / FPS, clip.length)
		_pose(_moment(t), t)
		clip.position_track_insert_key(hips, t, (_at[_bones.Hips] - Vector3(0.0, 0.0, out)) / (_scale * _skeleton.motion_scale))
		for bone in moved:
			var turn := _local(bone)
			if last.has(bone) and turn.dot(last[bone]) < 0.0:
				turn = -turn
			last[bone] = turn
			clip.rotation_track_insert_key(tracks[bone], t, turn)


func _held(side: String) -> bool:
	return _armed if side == "Right" else _shield


func _local(bone: int) -> Quaternion:
	return (_turn[_parent[bone]].inverse() * _turn[bone]).normalized() if _parent[bone] >= 0 else _turn[bone]


## La posa al momento `t`, osso per osso, in metri nello spazio del sarcofago; `seconds` muove il tremito.
func _pose(t: float, seconds := 0.0) -> void:
	if _turn.is_empty():
		_turn.resize(_rest.size())
		_at.resize(_rest.size())
	var settle := smoothstep(0.0, 1.0, _value("settle", t) as float)
	var root := _parent[_bones.Hips]
	while root >= 0:
		_turn[root] = _rest[root].basis.get_rotation_quaternion()
		root = _parent[root]
	var tilt := _euler(_value("pelvis", t))
	var stand := (_idle[_bones.Hips].basis * _rest[_bones.Hips].basis.inverse()).get_rotation_quaternion()
	tilt = tilt.slerp(stand, settle)
	_at[_bones.Hips] = _value("hips", t)
	_turn[_bones.Hips] = tilt * _rest[_bones.Hips].basis.get_rotation_quaternion()

	var shiver: float = _value("shiver", t)
	var back: Vector3 = _value("back", t) + Vector3(sin(seconds * 31.0), sin(seconds * 23.0 + 1.0), sin(seconds * 27.0 + 2.0)) * 0.7 * shiver
	var bends := tilt
	var share := 0.0 if _bones.has("UpperChest") else SPINE.UpperChest * 0.5
	for part: String in SPINE:
		if _bones.has(part):
			bends = bends * _euler(back * (SPINE[part] + share))
			_turn_to(part, bends, settle)
	var look: Vector3 = _value("look", t) + Vector3(sin(seconds * 37.0 + 3.0), sin(seconds * 29.0), sin(seconds * 25.0 + 4.0)) * 1.3 * shiver
	bends = bends * _euler(look * 0.45)
	_turn_to("Neck", bends, settle)
	_turn_to("Head", bends * _euler(look * 0.55), settle)
	for side: String in ["Left", "Right"]:
		_leg(side, t, settle)
		_arm(side, t, settle)


static func _euler(degrees: Vector3) -> Quaternion:
	return Quaternion(Vector3.UP, deg_to_rad(degrees.y)) * Quaternion(Vector3.RIGHT, deg_to_rad(degrees.x)) * Quaternion(Vector3.BACK, deg_to_rad(degrees.z))


## Un osso girato di `delta` rispetto al riposo (assi del mondo); `settle` lo porta alla posa del fermo.
func _turn_to(part: String, delta: Quaternion, settle: float) -> void:
	var bone := _bones[part]
	_set_turn(bone, delta * _rest[bone].basis.get_rotation_quaternion(), settle)


func _set_turn(bone: int, turn: Quaternion, settle: float) -> void:
	var above := _parent[bone]
	_at[bone] = _at[above] + _turn[above] * _offset(bone)
	if settle > 0.0:
		turn = turn.slerp((_turn[above] * _idle_turn[bone]).normalized(), settle)
	_turn[bone] = turn.normalized()


func _leg(side: String, t: float, settle: float) -> void:
	var toe: Vector3 = _value(side + "Toe", t)
	var foot := _bones[side + "Foot"]
	var stand := (_idle[foot].basis * _rest[foot].basis.inverse()).get_rotation_quaternion()
	var flat := _euler(toe).slerp(stand, smoothstep(LANDS - 0.3, LANDS, t) if side == "Left" else smoothstep(FOLLOWS - 0.3, FOLLOWS, t))
	_two(side + "UpperLeg", side + "LowerLeg", side + "Foot", _value(side + "Foot", t), _value(side + "Knee", t), Vector3.BACK, flat, 0.0, t)
	var tidy := smoothstep(0.75, 1.0, settle)
	if tidy > 0.0:
		for part: String in ["UpperLeg", "LowerLeg", "Foot"]:
			_set_turn(_bones[side + part], _turn[_bones[side + part]], tidy)


func _arm(side: String, t: float, settle: float) -> void:
	var s := 1.0 if side == "Left" else -1.0
	var trunk := _bones.UpperChest if _bones.has("UpperChest") else _bones.Chest
	var chest := (_turn[trunk] * _rest[trunk].basis.get_rotation_quaternion().inverse())
	_turn_to(side + "Shoulder", chest * Quaternion(Vector3.BACK, deg_to_rad(_value("shrug", t) * s)), settle)
	_two(side + "UpperArm", side + "LowerArm", side + "Hand", _value(side + "Hand", t), _value(side + "Elbow", t), Vector3.FORWARD,
			_grip(side, t), TWIST, t)
	if settle > 0.0:
		for part: String in ["UpperArm", "LowerArm", "Hand"]:
			_set_turn(_bones[side + part], _turn[_bones[side + part]], settle)
	if _held(side):
		return
	for i in FINGERS.size():                 # si chiudono una dopo l'altra, dal mignolo
		var finger: String = FINGERS[i]
		var curl: float = _value(side + "Curl", t - (FINGERS.size() - 1 - i) * 0.05)
		for joint: String in JOINTS:
			if _bones.has(side + finger + joint):
				var bone := _bones[side + finger + joint]
				var rest := _skeleton.get_bone_rest(bone).basis.get_rotation_quaternion() * Quaternion(Vector3.RIGHT, deg_to_rad(JOINTS[joint] * curl))
				_set_turn(bone, _turn[_parent[bone]] * rest, settle)


## Come gira una mano rispetto al riposo (posa a T: dita in fuori, palmo in giù) per puntare le dita lì e il palmo là.
static func _palm_turn(s: float, fingers: Vector3, palm: Vector3) -> Quaternion:
	fingers = fingers.normalized()
	palm = palm.slide(fingers).normalized()
	var here := Basis(Vector3(s, 0, 0), Vector3.DOWN, Vector3(s, 0, 0).cross(Vector3.DOWN))
	return (Basis(fingers, palm, fingers.cross(palm)) * here.inverse()).get_rotation_quaternion()


## Il polso al momento `t`: da una chiave all'altra per la via più corta, frenando solo dove poi sta fermo.
func _grip(side: String, t: float) -> Quaternion:
	var keys: Array = _keys[side + "Grip"]
	for i in keys.size() - 1:
		if t < keys[i + 1][0]:
			var here: Quaternion = keys[i][1]
			var there: Quaternion = keys[i + 1][1]
			var from := 1.0 if i > 0 and here.angle_to(keys[i - 1][1]) > 0.05 else 0.0
			var into := 1.0 if i + 2 < keys.size() and there.angle_to(keys[i + 2][1]) > 0.05 else 0.0
			var x: float = (t - keys[i][0]) / (keys[i + 1][0] - keys[i][0])
			var x2 := x * x
			var x3 := x2 * x
			return here.slerp(there, clampf(3.0 * x2 - 2.0 * x3 + from * (x3 - 2.0 * x2 + x) + into * (x3 - x2), 0.0, 1.0))
	return keys[-1][1]


## Due ossa che portano la punta in `goal`, col gomito o il ginocchio verso `pole` (a riposo guarda `rest_pole`); la mano o il piede
## gira di `end` rispetto al riposo.
func _two(upper: String, lower: String, tip: String, goal: Vector3, pole: Vector3, rest_pole: Vector3, end: Quaternion, twist: float, t: float) -> void:
	var a := _bones[upper]
	var b := _bones[lower]
	var c := _bones[tip]
	_at[a] = _at[_parent[a]] + _turn[_parent[a]] * _offset(a)
	var long_a := _offset(b).length()
	var long_b := _offset(c).length()
	var way := (goal - _at[a]).normalized()
	var far := clampf(_at[a].distance_to(goal), absf(long_a - long_b) + 0.02, (long_a + long_b) * 0.995)
	var along := (long_a * long_a - long_b * long_b + far * far) / (2.0 * far)
	var aside := pole.slide(way).normalized()
	var joint := _at[a] + way * along + aside * sqrt(maxf(long_a * long_a - along * along, 0.0))
	var reached := _at[a] + way * far
	var hinge := way.cross(aside)
	var way_a := (_rest[b].origin - _rest[a].origin).normalized()
	var way_b := (_rest[c].origin - _rest[b].origin).normalized()
	_turn[a] = (_aim(way_a, rest_pole, (joint - _at[a]).normalized(), hinge) * _rest[a].basis.get_rotation_quaternion()).normalized()
	_at[b] = joint
	var fore := _aim(way_b, rest_pole, (reached - joint).normalized(), hinge)
	if twist > 0.0:                      # il polso non gira da solo: una parte la fa l'avambraccio
		var spin := fore.inverse() * end
		var angle := wrapf(2.0 * atan2(Vector3(spin.x, spin.y, spin.z).dot(way_b), spin.w), -PI, PI)
		if _spin.has(tip):               # la stessa di un fotogramma prima, non quella dall'altra parte del giro
			angle = _spin[tip] + wrapf(angle - _spin[tip], -PI, PI)
		_spin[tip] = angle
		fore = fore * Quaternion(way_b, angle * twist)
	_turn[b] = (fore * _rest[b].basis.get_rotation_quaternion()).normalized()
	_at[c] = reached
	_turn[c] = (end * _rest[c].basis.get_rotation_quaternion()).normalized()
	var miss := reached.distance_to(goal)
	if miss > (worst.get(tip, [0.0, 0.0]) as Array)[0] and not (tip == "LeftHand" and _shield) and TOUCH[tip].any(func(span: Array) -> bool: return t >= span[0] and t <= span[1]):
		worst[tip] = [miss, t]


## La rotazione che porta l'osso da `rest_way` a `way`, col cardine da quello di riposo a `hinge`.
static func _aim(rest_way: Vector3, rest_pole: Vector3, way: Vector3, hinge: Vector3) -> Quaternion:
	var from := rest_way.cross(rest_pole).normalized()
	var to := hinge.slide(way).normalized()
	return (Basis(way, to, way.cross(to)) * Basis(rest_way, from, rest_way.cross(from)).inverse()).get_rotation_quaternion()
