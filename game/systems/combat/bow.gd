class_name Bow
extends Node3D
## Un arco in mano: il modello nella sinistra, la corda che segue le dita, la freccia incoccata e il tiro. Lo crea CharacterModel
## per ogni arma con `ItemData.bow`; il Player chiede solo `draw` quando il gesto parte e `loose` quando la freccia parte.
## Le frecce sono infinite: contarle, o sceglierle dallo zaino, si aggiunge in `loose` (TODO.md → «Archi del Cacciatore»).

const PROJECTILE := "res://game/systems/combat/projectile.gd"   ## caricata al tiro: porta con sé nemici e salvataggio, e questo script serve anche a chi cuoce le clip
const EYE := 1.3                       ## metri da terra a cui parte la freccia (HEIGHT di projectile.gd)
const HAND := &"B-handProp.L"          ## l'osso su cui l'arco è modellato: lungo +Y, tira verso +X
const DRAW_SOUND := preload("res://game/systems/combat/sounds/bow_draw.tres")
const LOOSE_SOUND := preload("res://game/systems/combat/sounds/arrow_shot.tres")
const DRAW_VOLUME := -4.0              ## dB: sotto quella degli arcieri nemici, che fa anche da avviso
const ASIDE := deg_to_rad(28.0)        ## quanto l'arco gira nel pugno mentre lo si porta: la corda passa accanto all'avambraccio
const REACH_STRING := 0.13             ## metri fra dita e corda a riposo a cui la prendono
const LATEST := 0.3                    ## secondi prima del tiro in cui le dita sono comunque sulla corda
const REST := Vector3(0.0, 0.045, 0.02)   ## dove l'asta appoggia, sopra il pugno
const SNAP := 0.07                     ## secondi in cui la corda torna a posto
const FAN := deg_to_rad(16.0)          ## fra una freccia e l'altra del Ventaglio, se vanno dritte…
const SEEKS := deg_to_rad(24.0)        ## …e di quanto ognuna può scostarsi per prendere qualcuno
const FAN_NOCK := deg_to_rad(9.0)      ## lo stesso, mentre sono incoccate: di più uscirebbero dal pugno

var data: BowData

var _skeleton: Skeleton3D
var _shape: MeshInstance3D             ## il modello con la chiave `draw` (0 = a riposo, 1 = tesa)
var _nock := 0.0                       ## x della corda a riposo e tesa
var _nock_full := 0.0
var _arrow: Node3D
var _others: Array[Node3D] = []        ## le altre del Ventaglio, incoccate ai due lati
var _left := 0.0                       ## secondi al tiro mentre si tende (0 = non si sta tendendo)
var _nocked := 1                       ## quante frecce sulla corda
var _on_string := false
var _pull := 0.0
var _aside := 1.0
var _fingers: Array[int] = []
var _voice: AudioStreamPlayer3D


static func make(item: ItemData, skeleton: Skeleton3D) -> Bow:
	var bow := Bow.new()
	bow.data = item.bow
	bow._skeleton = skeleton
	var model := item.held_scene.instantiate() as Node3D
	bow.add_child(model)
	bow._nock = (model.get_node(^"Nock") as Node3D).position.x
	bow._nock_full = (model.get_node(^"NockFull") as Node3D).position.x
	bow._shape = model.find_children("*", "MeshInstance3D", true, false)[0]
	bow._arrow = bow.data.arrow.instantiate()
	bow._arrow.hide()
	bow.add_child(bow._arrow)
	for i in 2:
		bow._others.append(bow._arrow.duplicate())
		bow.add_child(bow._others[i])
	return bow


func _ready() -> void:
	for bone in [&"RightIndexIntermediate", &"RightMiddleIntermediate"]:
		_fingers.append(_skeleton.find_bone(bone))
	_skeleton.skeleton_updated.connect(_follow_hand)   # a posa fatta: in _process le dita sarebbero quelle di prima


## Il gesto è partito: fra `seconds` la freccia parte (o le `arrows` del Ventaglio).
func draw(seconds: float, arrows := 1) -> void:
	_left = seconds
	_nocked = arrows
	_on_string = false
	_voice = AudioStreamPlayer3D.new()
	_voice.stream = DRAW_SOUND
	_voice.bus = &"SFX"
	_voice.volume_db = DRAW_VOLUME
	_voice.unit_size = 6.0
	_voice.finished.connect(_voice.queue_free)
	add_child(_voice)
	_voice.play(maxf(float(DRAW_SOUND.get_meta(&"lands")) - seconds, 0.0))


## Il tiro è annullato: la corda torna piano, la freccia resta in faretra.
func let_down() -> void:
	_left = 0.0
	_on_string = false
	_hide_arrows()
	if is_instance_valid(_voice):
		_voice.queue_free()


## La freccia parte verso `at` (un punto a terra). `prey` = chi segue (null = va dritta); `hit(health) -> void` = chi ha preso.
func loose(shooter: CollisionObject3D, at: Vector3, prey: Node3D, hit: Callable) -> Node3D:
	_left = 0.0
	_on_string = false
	_hide_arrows()
	_pull = minf(_pull, 1.0)
	create_tween().tween_property(self, ^"_pull", 0.0, SNAP).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if prey:                           # la freccia mira a un metro da `at`: un lupo è più basso, un orso no
		at.y = _middle(prey) - 1.0
	var arrow: Node3D = load(PROJECTILE).shoot(data.arrow, shooter, at, null, null, 1.0, data.speed)
	arrow.strike = hit
	arrow.prey = prey
	arrow.steer = data.steer
	arrow.spare(get_tree().get_nodes_in_group(Targeting.STRANGERS).filter(func(one: Node) -> bool: return one != prey))
	return arrow


## Dove vanno `arrows` frecce tirate insieme verso `ahead`: la prima a `prey`, le altre aperte ai lati, ognuna al nemico più vicino
## alla sua direzione entro `reach` (null = nessuno, va dritta). Una voce a freccia: [chi, punto a terra].
static func fan(shooter: CollisionObject3D, ahead: Vector3, prey: Node3D, arrows: int, reach: float) -> Array:
	var from := shooter.global_position
	if prey:
		ahead = ((prey.global_position - from) * Vector3(1, 0, 1)).normalized()
	var out := [[prey, prey.global_position if prey else from + ahead * reach]]
	var taken: Array[Node3D] = [prey]
	for i in range(1, arrows):
		var way := ahead.rotated(Vector3.UP, FAN * ceilf(i / 2.0) * (1.0 if i % 2 else -1.0))
		var best: Node3D
		var off := SEEKS
		for foe in Melee.around(shooter, reach):
			var body := foe.get_parent() as Node3D
			var angle := way.angle_to((body.global_position - from) * Vector3(1, 0, 1))
			if angle < off and body not in taken and clear(shooter, body):
				best = body
				off = angle
		taken.append(best)
		out.append([best, best.global_position if best else from + way * reach])
	return out


## Fra l'arco di `shooter` e `target` non c'è niente che fermi la freccia: alberi, massi, muri, terreno. Altri nemici non contano.
static func clear(shooter: CollisionObject3D, target: Node3D) -> bool:
	var query := PhysicsRayQueryParameters3D.create(shooter.global_position + Vector3.UP * EYE, Vector3(target.global_position.x, _middle(target), target.global_position.z), 1, [shooter.get_rid()])
	var space := shooter.get_world_3d().direct_space_state
	for i in 6:
		var met := space.intersect_ray(query)
		if met.is_empty() or met.collider == target:
			return true
		if not Health.of(met.collider):
			return false
		query.exclude = query.exclude + [met.rid]
	return true


## Il centro del suo corpo.
static func heart(body: Node3D) -> Vector3:
	return Vector3(body.global_position.x, _middle(body), body.global_position.z)


## A che altezza sta il centro del suo corpo.
static func _middle(body: Node3D) -> float:
	var shapes := body.find_children("*", "CollisionShape3D", false, false)
	return (shapes[0] as Node3D).global_position.y if shapes else body.global_position.y + 1.0


func _process(delta: float) -> void:
	var drawing := _left > 0.0
	if drawing:
		_left = maxf(_left - delta, 0.001)
	_aside = move_toward(_aside, 0.0 if drawing else 1.0, delta / (0.2 if drawing else 0.5))
	rotation.y = ASIDE * _aside


## Le dita della destra tengono la corda da quando la raggiungono; prima, la freccia è in mano.
func _follow_hand() -> void:
	if _left <= 0.0:
		if _pull > 0.0 and not _on_string:
			_show_pull(_pull)
		elif _pull <= 0.0:
			_show_pull(0.0)
		return
	var hand := Vector3.ZERO
	for id in _fingers:
		hand += _skeleton.get_bone_global_pose(id).origin * 0.5
	hand = global_transform.affine_inverse() * (_skeleton.global_transform * hand)
	if not _on_string:
		_on_string = _left < LATEST or hand.distance_to(Vector3(_nock, 0.0, hand.z * 0.5)) < REACH_STRING
	var nock := hand
	if _on_string:
		_pull = move_toward(_pull, clampf((hand.x - _nock) / (_nock_full - _nock), 0.0, 1.0), 0.2)
		_show_pull(_pull)
		nock = Vector3(lerpf(_nock, _nock_full, _pull), 0.0, 0.0)
	_arrow.visible = true
	_arrow.transform = Transform3D(Basis.looking_at(REST - nock, Vector3.UP), nock)
	for i in _nocked - 1:
		_others[i].visible = true
		_others[i].transform = _arrow.transform.rotated_local(Vector3.RIGHT, FAN_NOCK * (1.0 - 2.0 * i))


func _hide_arrows() -> void:
	for arrow: Node3D in [_arrow] + _others:
		arrow.hide()


func _show_pull(amount: float) -> void:
	_shape.set_blend_shape_value(0, clampf(amount, -0.05, 1.0))
