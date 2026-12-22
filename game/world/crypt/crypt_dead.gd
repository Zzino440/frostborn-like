class_name CryptDead
extends Node
## Il morto col nome in fondo a una cripta: il corpo di un nemico dell'anello, coi numeri di CryptData e il modo di combattere di
## CryptDeadData. Quello che si dice con una mossa sta nei suoi `moves`; qui il resto: chi si alza alla chiamata, la vita bevuta, lo
## scudo che cade, i gemelli. Figlio della stanza (CryptVault).

signal fell                            ## caduto per davvero (i gemelli: tutti e due)

const SIZE := 1.1                      ## un po' più grande degli altri: si riconosce
const TWIN_HEALTH := 0.55              ## vita di ognuno dei due
const TWIN_WAIT := 8.0                 ## secondi per far cadere anche l'altro
const TWIN_RISES := 0.5                ## quota di vita con cui si rialza
const CALLED_MIGHT := 0.6              ## chi risponde alla chiamata vale meno dei morti delle nicchie
const DRUNK := 2.2                     ## vita ripresa per ogni punto tolto al PG
const DISARMED := 1.6                  ## secondi in cui resta scoperto quando perde lo scudo
const SIGHT := 14.0
const LEASH := 45.0

var who: CryptDeadData
var data: CryptData
var might := 1.0
var bodies: Array[Enemy] = []

var _player: Node3D
var _down: Enemy                       ## gemello a terra che sta per rialzarsi
var _count: Telegraph                  ## e il cerchio che dice quanto manca


## Prepara i corpi, nascosti e fermi finché la bara non si apre (`BarrowRoom.climb_out`).
func setup(which: CryptDeadData, ring: CryptData, worth: float) -> void:
	who = which
	data = ring
	might = worth
	for i in 2 if who.attitude == CryptDeadData.Attitude.TWINS else 1:
		_add_body(i, 1.0)
	get_parent().child_entered_tree.connect(_on_someone_came)


func _add_body(i: int, health_left: float) -> Enemy:
	var body: Enemy = data.bodies[who.build].instantiate()
	body.data = _numbers(body.data, i)
	body.might = might
	(body.get_node(^"Model") as Node3D).scale = Vector3.ONE * SIZE
	get_parent().add_child(body)
	body.health.health = body.health.max_health * health_left
	if i < bodies.size():
		bodies[i] = body
	else:
		bodies.append(body)
		body.visible = false
		body.remove_from_group(Targeting.GROUP)
		body.process_mode = Node.PROCESS_MODE_DISABLED
	body.health.died.connect(_on_died.bind(i), CONNECT_ONE_SHOT)
	if who.attitude == CryptDeadData.Attitude.SHIELD:
		body.health.damaged.connect(_on_struck.bind(body))
	return body


## La scheda del corpo con i suoi numeri: la risorsa è condivisa con le terre, qui se ne usa una copia.
func _numbers(from: EnemyData, i: int) -> EnemyData:
	var out: EnemyData = from.duplicate()
	var twins := who.attitude == CryptDeadData.Attitude.TWINS
	out.display_name = who.names[i] if twins else who.title
	out.rank = EnemyData.Rank.NAMED
	out.max_health = data.dead_health * (TWIN_HEALTH if twins else 1.0)
	out.fame = data.dead_fame / 2 if twins else data.dead_fame
	out.detect_range = SIGHT
	out.leash_range = LEASH
	out.phases = who.phases
	var stronger := data.dead_damage / from.attack.damage
	out.attack = from.attack.duplicate()
	out.attack.damage = data.dead_damage
	out.moves = [] as Array[EnemyMoveData]
	for move in from.moves if not from.moves.is_empty() else [_own_blow(from)]:
		out.moves.append(_scaled(move, stronger))
	for move in who.moves:
		out.moves.append(_scaled(move, data.dead_damage))
	for move in out.moves:
		if move.shape == EnemyMoveData.Shape.SUMMON:
			move.summon = data.called
	return out


func _scaled(move: EnemyMoveData, factor: float) -> EnemyMoveData:
	var out: EnemyMoveData = move.duplicate()
	out.damage *= factor
	out.stay_damage *= factor
	return out


## Il colpo di chi ha solo quello (draugr: due pugni nella stessa clip) detto come mossa, per metterlo accanto alle altre.
func _own_blow(from: EnemyData) -> EnemyMoveData:
	var blow := EnemyMoveData.new()
	blow.id = &"blow"
	blow.windup = from.windup
	blow.one_gesture = true
	blow.recover = 0.9
	blow.damage = from.attack.damage
	blow.reach = from.attack.reach
	blow.arc_deg = from.attack.arc_deg
	blow.count = 1 + from.more_impacts.size()
	if not from.more_impacts.is_empty():
		blow.every = from.more_impacts[0] - from.windup
	blow.distance = Vector2(0.0, from.attack.reach - 0.3)
	blow.sound = from.attack_sound
	blow.impact_sound = from.bite_hit_sound
	return blow


## La bara è aperta e lui è in piedi: va dritto dal PG.
func start(i: int) -> void:
	if not _player:
		_player = get_tree().get_first_node_in_group(&"player")
		if who.attitude == CryptDeadData.Attitude.DRINKS:
			_player.health.damaged.connect(_on_player_hurt)
	bodies[i].wake(true)


func is_up() -> bool:
	return bodies.any(func(body: Enemy) -> bool: return is_instance_valid(body) and body.health.is_alive())


# --- chi chiama -------------------------------------------------------------------------------------------------------------------

## Chi risponde alla chiamata esce dal pavimento, più debole.
func _on_someone_came(node: Node) -> void:
	var friend := node as Enemy
	if friend == null or friend in bodies or friend.data.rank >= EnemyData.Rank.NAMED:
		return
	friend.might = might * CALLED_MIGHT
	friend.ready.connect(func() -> void:
		friend.rise(1.1)
		BarrowKit.dust(get_parent(), friend.global_position + Vector3.UP * 0.1, Vector3(0.5, 0.05, 0.5), 18), CONNECT_ONE_SHOT)


# --- chi beve ---------------------------------------------------------------------------------------------------------------------

func _on_player_hurt(amount: float, _from: Vector3) -> void:
	var body := bodies[0]
	if not is_instance_valid(body) or _player.health.attacker != body or not body.health.is_alive():
		return
	body.health.heal(amount * DRUNK)
	DamageNumber.heal(get_parent(), body.global_position + Vector3.UP * (body.data.bar_height + 0.5), amount * DRUNK)


# --- lo scudo ---------------------------------------------------------------------------------------------------------------------

## Un colpo che non arriva da davanti gli porta via lo scudo: da lì è un nemico come gli altri.
func _on_struck(_amount: float, from: Vector3, body: Enemy) -> void:
	var to := from - body.global_position
	to.y = 0.0
	if body.data.guard <= 0.0 or body.global_basis.z.angle_to(to) <= deg_to_rad(body.data.guard_arc * 0.5):
		return
	body.data.guard = 0.0
	body.health.damage_reduction = 0.0
	if not body.health.is_alive():
		return
	body.hold(DISARMED)
	body.voice(body.data.guard_sound)
	var shield: Node3D = body.get_node(^"Model").drop_off_hand()
	if shield:
		var at := shield.global_position
		shield.reparent(get_parent())
		var fall := shield.create_tween().set_parallel()
		fall.tween_property(shield, ^"global_position", Vector3(at.x, get_parent().global_position.y + 0.06, at.z) + to.normalized() * 0.7, 0.5) \
				.set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		fall.tween_property(shield, ^"global_rotation", Vector3(-PI * 0.5, randf() * TAU, 0.0), 0.35)
	BarrowKit.dust(get_parent(), body.global_position + Vector3.UP, Vector3(0.3, 0.3, 0.3), 14)


# --- i gemelli --------------------------------------------------------------------------------------------------------------------

func _on_died(i: int) -> void:
	if who.attitude != CryptDeadData.Attitude.TWINS:
		fell.emit()
		return
	var other := bodies[1 - i]
	if _down != null or not other.health.is_alive():
		if is_instance_valid(_count):
			_count.cancel()
		_down = null
		fell.emit()
		return
	_down = bodies[i]
	GameEvents.boss_started.emit(other)      # la barra passa a chi è rimasto in piedi
	_count = Telegraph.circle(get_parent(), _down.global_position, 1.5, TWIN_WAIT, Telegraph.FROST)
	_count.landed.connect(_rise_again.bind(i))


## Il cerchio è pieno e l'altro è ancora in piedi: chi era caduto torna su, con metà vita e senza altra Fama da dare.
func _rise_again(i: int) -> void:
	if _down == null:
		return
	var fallen := _down
	_down = null
	var body := _add_body(i, TWIN_RISES)
	body.data.fame = 0
	body.global_position = fallen.global_position
	body.home = body.global_position
	body.rotation.y = fallen.rotation.y
	fallen.queue_free()
	body.rise(1.0)
	body.wake(true)
	BarrowKit.sound(get_parent(), BarrowKit.WAKE, body.global_position + Vector3.UP, -2.0)
	BarrowKit.dust(get_parent(), body.global_position + Vector3.UP * 0.2, Vector3(0.4, 0.1, 0.4), 18)
