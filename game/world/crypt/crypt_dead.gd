class_name CryptDead
extends Node
## Il morto col nome in fondo a una cripta: il corpo di un nemico dell'anello, coi numeri di CryptData e il modo di combattere di
## CryptDeadData. Quello che si dice con una mossa sta nei suoi `moves`; qui il resto: chi si alza alla chiamata, la vita bevuta, i
## gemelli. Le figure delle cripte hanno già tutto di loro (CryptFigure). Figlio della stanza (CryptVault).

signal fell                            ## caduto per davvero (i gemelli: tutti e due)

const SIZE := 1.1                      ## un po' più grande degli altri: si riconosce
const TWIN_HEALTH := 0.6               ## vita di ognuno dei due
const TWIN_WAIT := 8.0                 ## secondi per far cadere anche l'altro
const TWIN_RISES := 0.5                ## quota di vita con cui si rialza
const CALLED_MIGHT := 0.6              ## chi risponde alla chiamata vale meno dei morti delle nicchie
const DRUNK := 2.2                     ## vita ripresa per ogni punto tolto al PG
const SIGHT := 14.0
const LEASH := 45.0

var who: CryptDeadData
var data: CryptData
var might := 1.0
var bodies: Array[Enemy] = []

var _player: Node3D
var _down: Enemy                       ## gemello a terra che sta per rialzarsi
var _count: Telegraph                  ## e il cerchio che dice quanto manca


## Prepara i corpi, nascosti e fermi finché la bara non si apre (`BarrowCoffin.open`).
func setup(which: CryptDeadData, ring: CryptData, worth: float) -> void:
	who = which
	data = ring
	might = worth
	for i in 2 if who.attitude == CryptDeadData.Attitude.TWINS else 1:
		_add_body(i, 1.0)
	_tie()
	get_parent().child_entered_tree.connect(_on_someone_came)


## I due sono legati alla stessa catena (Bound).
func _tie() -> void:
	if bodies.size() == 2 and bodies[0] is Bound:
		bodies[0].tie(bodies[1])


func _add_body(i: int, health_left: float) -> Enemy:
	var body: Enemy = data.bodies[who.build].instantiate()
	body.data = _numbers(body.data, i)
	body.might = might
	var figure := body as CryptFigure
	(body.get_node(^"Model") as Node3D).scale = Vector3.ONE * SIZE * (figure.size if figure else 1.0)
	if figure:
		figure.look = data.look
		figure.dress(who, i)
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
	if not who.phases.is_empty():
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

## Chi risponde alla chiamata (Enemy.come_when_called) vale meno.
func _on_someone_came(node: Node) -> void:
	var friend := node as Enemy
	if friend == null or friend in bodies or friend.data.rank >= EnemyData.Rank.NAMED:
		return
	friend.might = might * CALLED_MIGHT


# --- chi beve ---------------------------------------------------------------------------------------------------------------------

func _on_player_hurt(amount: float, _from: Vector3) -> void:
	var body := bodies[0]
	if not is_instance_valid(body) or _player.health.attacker != body or not body.health.is_alive():
		return
	body.health.heal(amount * DRUNK)
	if body is CryptFigure:
		body.drank(_player.global_position)
	DamageNumber.heal(get_parent(), body.global_position + Vector3.UP * (body.data.bar_height + 0.5), amount * DRUNK)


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


## Chi è rimasto se lo trascina dietro, o lo fa volare: il cerchio lo segue, per terra.
func _process(_delta: float) -> void:
	if _down and is_instance_valid(_count):
		_count.global_position = Vector3(_down.global_position.x, _count.global_position.y, _down.global_position.z)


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
	_tie()
	body.wake(true)
	body.rise(1.0)
	BarrowKit.sound(get_parent(), BarrowKit.WAKE, body.global_position + Vector3.UP, -2.0)
	BarrowKit.dust(body.global_position + Vector3.UP * 0.2, Vector3(0.4, 0.1, 0.4), 18)
