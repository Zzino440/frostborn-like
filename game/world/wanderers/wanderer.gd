class_name Wanderer
extends Enemy
## Un viandante (docs/gameplay.md → «Viandanti»): un altro che gira le terre e fa le stesse cose del PG. Taglia, scava e raccoglie,
## si batte con le bestie e coi morti, fruga chi ha abbattuto da solo, mangia se è ferito; con la borsa piena, o quando sente il
## branco, se ne va nella nebbia. Col PG è in pace finché il PG non lo colpisce; qualcuno no, da subito (`hostile`).
## Due stati insieme: `state` di Enemy quando si batte (CHASE, ATTACK, DEAD), `errand` per tutto il resto. Chi è in pace sta fra gli
## estranei (Targeting.STRANGERS), non fra i bersagli: si aggancia solo toccandolo. Chi c'è, quando e com'è fatto lo decide Wanderers.

## Si guarda attorno; lavora a un nodo; fruga un corpo; mangia; si volta verso il PG; se ne va; scappa; cambia posto.
enum Errand { LOOK, WORK, LOOT, EAT, GREET, LEAVE, FLEE, ROAM }

const GROUP := &"wanderers"
const PERSON_ON_MAP := preload("res://data/map_icons/map_icon_person.tres")
const FOE_ON_MAP := preload("res://data/map_icons/map_icon_raider.tres")
const PICK: ActionData = preload("res://data/actions/action_pickup_left.tres")   ## la destra tiene l'arma
const EAT: ActionData = preload("res://data/actions/action_eat.tres")
const EAT_SOUND := preload("res://assets/third_party/freesound/combat/eat_bite.ogg")
## Prende solo roba comune: minerali, legno duro e funghi li lascia al PG.
const TAKES: Array[StringName] = [&"res_wood_base", &"res_stone_base", &"res_fiber_base", &"res_berry_base"]
## Genere dell'arma → danno (volte quello dei dati), portata (m), ampiezza (gradi), secondi fra l'inizio di un colpo e del successivo.
const BLOWS := {"spear": [0.85, 2.1, 60.0, 2.0], "sword": [1.0, 1.9, 90.0, 2.3], "seax": [0.85, 1.75, 85.0, 1.95], "axe": [1.3, 2.2, 110.0, 2.9]}
const FROM_BEASTS := 0.55              ## quanto gli fanno i colpi di bestie e morti: ci è abituato

const THINK := 0.3                     ## secondi fra uno sguardo attorno e l'altro
const WALK := 2.0
const RUN_FROM := 16.0                 ## metri: più lontano ci va di corsa
const PAUSE := Vector2(1.5, 4.5)       ## secondi fra un lavoro e l'altro
const STAY := Vector2(180.0, 320.0)    ## secondi che passa in una terra: quasi sempre fino al branco
const BAG := 24                        ## pezzi raccolti con cui se ne va prima
const SEARCH := 24.0                   ## metri entro cui cerca qualcosa da fare
const ROAMS := 0.45                    ## quante volte, finito un lavoro, prima va a vedere un altro angolo…
const STROLL := Vector2(10.0, 22.0)    ## …a tanti metri da lì
const CLEAR := 7.0                     ## metri da un nemico entro cui non lavora…
const CLEAR_STRONG := 11.0             ## …e da uno forte
const ELBOW := 4.0                     ## non prende quello che il PG ha davanti
const TOO_NEAR := 5.5                  ## un nemico comune così vicino lo affronta
const HELPS := 9.0                     ## e uno che ha addosso il PG, da qui
const PACK := 5.0                      ## metri entro cui i compagni di chi attacca si svegliano con lui
const HUNTS := 0.15                    ## quante volte, invece di lavorare, va a cercarsene uno…
const HUNT_AT := 15.0                  ## …entro tanti metri
const HUNGRY := 0.6                    ## sotto questa quota di vita mangia
const MEAL := 0.35                     ## vita che gli rende, quota della sua
const GREETS := 6.0                    ## metri a cui saluta il PG
const HEARD := 15.0                    ## più lontano di così non dice niente: non si leggerebbe
const CROWD_SEES := 14.0               ## metri da cui un altro viandante vede chi è stato colpito
const SCARED := 0.4                    ## da bestie e morti scappa chiunque, sotto questa quota di vita
const LOST := 18.0                     ## scappando: a tanti metri da chi ha dietro è salvo
const GIVES_UP := 9.0                  ## secondi in cui, lasciato perdere il PG, non ci riprova

var hostile := false                   ## ce l'ha col PG
var errand := Errand.LOOK
var bag := {}                          ## oggetto → quanti: quello con cui è arrivato e quello che ha raccolto
var worn := {}                         ## oggetto → quota già consumata (ChestLoot)
var tools := {}                        ## ItemData.ToolFamily → l'attrezzo che tira fuori per lavorare

var _hero: Node3D
var _props: Node3D
var _edge := 33.0                      ## metri dal centro a cui comincia la nebbia in cui sparisce
var _wronged := false                  ## era in pace, e il PG l'ha colpito
var _think_in := 0.0
var _stay := 0.0
var _picked := 0                       ## pezzi raccolti in questa visita
var _restless := false                 ## finito un lavoro, prima del prossimo si sposta
var _meals := 2
var _nerve := 0.0                      ## quota di vita sotto cui scappa dal PG (0 = mai)
var _errand_time := 0.0
var _limit := 0.0                      ## secondi dopo cui lascia perdere, o che dura la pausa
var _spot: Node3D                      ## nodo o corpo a cui sta andando
var _stand := Vector3.ZERO             ## dove si mette per lavorarci, o da dove esce…
var _yaw := 0.0                        ## …e girato come
var _hurried := false
var _skipped := {}                     ## nodi a cui non è arrivato
var _prize: Enemy                      ## chi ha abbattuto da solo e deve ancora frugare
var _act: ActionData                   ## gesto in corso (null = nessuno)
var _act_time := 0.0                   ## secondi della sua clip
var _landed := false
var _tool_out := false
var _weapon: ItemData
var _met := false                      ## il PG gli è già passato vicino
var _warned := false                   ## gli ha già detto di abbassare l'arma
var _gave := false                     ## ha già diviso qualcosa con lui
var _hint_in := 0.0                    ## secondi prima di dirgli cosa ha visto
var _grudge_in := 0.0                  ## secondi prima di riprovarci col PG
var _line := Saying.new()


## Chi è: da chiamare prima di metterlo nella scena.
func become(title: String, look: CharacterAppearance, outfit: Array[ItemData], weapon: ItemData, worth: float, foe: bool, fame: int) -> void:
	var model := $Model as HumanoidModel
	model.appearance = look
	model.wear = outfit
	model.weapon = weapon
	might = worth
	hostile = foe
	data = data.duplicate()
	data.display_name = title
	data.fame = fame
	var how: Array = BLOWS[weapon.id.get_slice("_", 1)]
	var blow := data.moves[0].duplicate() as EnemyMoveData
	blow.damage *= how[0]
	blow.reach = how[1]
	blow.arc_deg = how[2]
	blow.distance.y = blow.reach - 0.1
	blow.windup = weapon.action.impact_time
	data.moves = [blow, data.moves[1]]
	data.attack_interval = how[3]


func _ready() -> void:
	super()
	_weapon = ($Model as HumanoidModel).weapon
	_stay = randf_range(STAY.x, STAY.y)
	_nerve = 0.32 if randf() < 0.45 else 0.0
	health.guard = _less_from_beasts
	add_child(_line)
	add_to_group(GROUP)
	_take_sides()


## Resta fuori dalla terra finché `arrive` non lo fa entrare: già pronto, così arrivando non fa scatti.
func wait_outside() -> void:
	hide()
	process_mode = Node.PROCESS_MODE_DISABLED
	for group in [Targeting.GROUP, Targeting.STRANGERS, &"enemies"]:
		if is_in_group(group):
			remove_from_group(group)
	$MapMarker.remove_from_group(MapMarker.GROUP)


func arrive(at: Vector3) -> void:
	position = at
	process_mode = Node.PROCESS_MODE_INHERIT
	show()
	$MapMarker.add_to_group(MapMarker.GROUP)
	_take_sides()


## In pace o no: da che parte sta per il tocco, per i colpi e sulla minimappa.
func _take_sides() -> void:
	for group: StringName in [Targeting.GROUP, &"enemies", Targeting.STRANGERS]:
		if (group == Targeting.STRANGERS) == hostile:
			if is_in_group(group):
				remove_from_group(group)
		else:
			add_to_group(group)
	$MapMarker.icon = FOE_ON_MAP if hostile else PERSON_ON_MAP


func say(kind: StringName) -> void:
	_tell(Seasons.wanderers.line(kind))


func _tell(text: String) -> void:
	if text != "" and state != State.DEAD and _far(_hero) < HEARD:
		_line.say(text)


func after_player() -> bool:
	return hostile and errand != Errand.FLEE and super()


# --- battersi -------------------------------------------------------------

func _set_state(value: State) -> void:
	if value == State.CHASE and not hostile and not _rival:
		return                             # col PG non ce l'ha
	if value == State.RETURN:
		_grudge_in = GIVES_UP
	super(value)
	$MapMarker.alert = hostile and is_fighting()


func turn_on(who: Node3D) -> void:
	var fallen := _player as Enemy if _rival and is_instance_valid(_player) else null
	if who:
		_next()                            # ripone l'attrezzo e riprende l'arma
	super(who)
	if who or not fallen or fallen.state != State.DEAD:
		return
	if fallen.hurt_by_player:
		_share_out()
	else:
		_prize = fallen


## Va addosso a un nemico, che si gira contro di lui coi suoi compagni; chi ha già addosso il PG resta sul PG.
func _engage(foe: Enemy) -> void:
	turn_on(foe)
	for other in _foes(foe.global_position, PACK):
		if _plain(other) and not other.after_player():
			other.turn_on(self)
	if randf() < 0.4:
		say(&"fight")


## I nemici svegli e vivi entro `radius` metri da un punto. I viandanti no.
func _foes(at: Vector3, radius: float) -> Array[Enemy]:
	var out: Array[Enemy] = []
	for body in get_tree().get_nodes_in_group(&"enemies"):
		var foe := body as Enemy
		if foe and not foe is Wanderer and foe.state != State.DEAD and not foe.asleep and _flat(foe.global_position - at).length() < radius:
			out.append(foe)
	return out


## Uno qualunque: non un forte, un orso, uno col nome o chi sta di guardia a un baule. Quelli sono del PG.
func _plain(foe: Enemy) -> bool:
	return foe.data.rank == EnemyData.Rank.COMMON and foe.data.id != ZoneProps.LONER and not foe.has_meta(ZoneProps.GUARD) and not Saga.fifty.has_name(foe)


## Con quello ci si batte volentieri: uno qualunque, con un compagno al massimo.
func _fair(foe: Enemy) -> bool:
	var company := _foes(foe.global_position, PACK * 1.6)
	return company.size() <= 2 and company.all(_plain)


## Chi deve affrontare adesso: chi ce l'ha con lui, chi gli è troppo vicino, chi sta addosso al PG lì accanto.
func _threat() -> Enemy:
	var out: Enemy
	var nearest := INF
	for foe in _foes(global_position, HELPS):
		var far := _far(foe)
		var helping := foe.is_fighting() and foe.after_player() and not hostile
		if far < nearest and ((foe.is_fighting() and foe.prey() == self) or ((far < TOO_NEAR or helping) and _fair(foe))):
			out = foe
			nearest = far
	return out


func _less_from_beasts(amount: float) -> float:
	return amount * FROM_BEASTS if _hit_by_rival() else amount


func _on_damaged(amount: float, from: Vector3) -> void:
	if _hit_by_rival() and not is_fighting() and errand != Errand.FLEE:
		turn_on(health.attacker)
	super(amount, from)
	if not is_instance_valid(health.attacker) or health.attacker != _hero:
		return
	if not hostile:
		_provoke()
	elif health.is_alive() and not is_fighting() and errand != Errand.FLEE:
		_go_for_hero()


## Il PG l'ha colpito: adesso ce l'ha con lui, e chi ha visto anche.
func _provoke() -> void:
	_wronged = true
	hostile = true
	if health.is_alive():                  # il primo colpo può essere anche l'ultimo
		_take_sides()
		say(&"struck")
		_go_for_hero()
	for other: Wanderer in get_tree().get_nodes_in_group(GROUP):
		if not other.hostile and other.visible and _far(other) < CROWD_SEES:
			other._provoke()


func _go_for_hero() -> void:
	_next()
	if _rival:
		turn_on(null)
	_set_state(State.CHASE)


func _on_died() -> void:
	_act = null
	_line.hide()
	super()
	if _wronged and hurt_by_player:
		Seasons.wanderers.outlaw()


func _lie_down() -> void:
	super()
	for group in [Targeting.STRANGERS, &"enemies", GROUP]:
		if is_in_group(group):
			remove_from_group(group)


func _become_corpse(items: Dictionary) -> void:
	for item: ItemData in bag:
		items[item] = items.get(item, 0) + bag[item]
	super(items)
	for slot in LootContainer.of(self).inventory.slots:
		if worn.has(slot.item):
			slot.wear = slot.item.durability * float(worn[slot.item])


## Un nemico caduto sotto i colpi di tutti e due: ringrazia, e la prima volta divide quello che ha.
func _share_out() -> void:
	var spare := bag.keys().filter(func(item: ItemData) -> bool: return item.rarity == ItemData.Rarity.COMMON and item.max_stack > 1)
	if hostile or _gave or spare.is_empty() or _far(_hero) > HELPS:
		say(&"together")
		return
	_gave = true
	var item: ItemData = spare.pick_random()
	var count := mini(bag[item], 3)
	bag[item] -= count
	if bag[item] == 0:
		bag.erase(item)
	say(&"thanks")
	_hero.gather_item(item, count)


# --- il resto della vita --------------------------------------------------

func _live(delta: float) -> bool:
	if not _hero:
		_look_up()
	_line.position.y = data.bar_height + (0.75 if _hero and _hero.enemy_target == health else 0.1)   # agganciato, sopra il suo nome
	_stay -= delta
	_grudge_in -= delta
	_think_in -= delta
	if _think_in <= 0.0:
		_think_in = THINK
		_think()
	if is_fighting():
		return false
	home = global_position                 # il suo territorio è dove comincia a battersi
	_errand_time += delta
	match errand:
		Errand.LOOK:
			_stand_still(delta)
			if _errand_time >= _limit:
				_choose()
		Errand.WORK:
			_work(delta)
		Errand.LOOT:
			_loot(delta)
		Errand.EAT:
			if _acting(delta):
				_meals -= 1
				health.mend(health.max_health * MEAL, 5.0)
				sound(EAT_SOUND, self, 1.0, -4.0)
			elif _act_over():
				_next()
		Errand.GREET:
			_stand_still(delta)
			_face(_flat(_hero.global_position - global_position), delta)
			if _errand_time >= _limit:
				_next(0.2)
		Errand.ROAM:
			_go(_stand, delta)
			if _errand_time > _limit or _flat(_stand - global_position).length() < 1.0:
				_next()
		Errand.LEAVE, Errand.FLEE:
			_go(_stand, delta)
			if _outside(global_position) > _edge + 1.5:
				fade_away()
			elif errand == Errand.FLEE and _far(_player) > LOST:
				_next()
				turn_on(null)
	return true


func _look_up() -> void:
	_hero = get_tree().get_first_node_in_group(&"player")
	var map := get_tree().get_first_node_in_group(&"game_map")
	_props = map.get_node(^"Props")
	_edge = map.get_node(^"MapEdge").exit_at


## Tre volte al secondo: chi c'è attorno.
func _think() -> void:
	if is_fighting():
		if state == State.CHASE and health.health < health.max_health * (SCARED if _rival else _nerve):
			if not _rival:
				_nerve = 0.0               # dal PG ci prova una volta sola
			_leave(Errand.FLEE, &"flee")
		return
	if errand == Errand.FLEE:
		return
	var hunt := get_tree().get_first_node_in_group(Hunt.GROUP) as Hunt
	if hunt and hunt.phase != Hunt.Phase.QUIET:
		if errand != Errand.LEAVE or not _hurried:
			_leave(Errand.LEAVE, &"hunt")
			_hurried = true
		return
	var foe := _threat()
	if foe:
		_engage(foe)
	elif hostile:
		if not _hero.dead and _grudge_in <= 0.0 and _far(_hero) < data.detect_range:
			if not _met:
				_met = true
				say(&"outlaw" if Seasons.wanderers.is_outlaw() else &"attack")
			_go_for_hero()
	elif not _hero.dead:
		_meet()


## Il PG è vicino: lo saluta, lo avverte se gli punta l'arma, gli dice cosa ha visto.
func _meet() -> void:
	var far := _far(_hero)
	if _hero.enemy_target == health and far < HELPS and not _warned:
		_warned = true
		_turn_to_hero(&"aimed")
	elif far < GREETS and not _met:
		_met = true
		_hint_in = randf_range(7.0, 11.0)
		_turn_to_hero(&"greet")
		Seasons.wanderers.met()
	elif _met and _hint_in > 0.0 and far < HELPS:
		_hint_in -= THINK
		if _hint_in <= 0.0:
			_tell(Seasons.wanderers.hint(self))


func _turn_to_hero(kind: StringName) -> void:
	say(kind)
	if not _act:                           # se sta lavorando, parla e continua
		_begin(Errand.GREET, 2.2)


## Cosa fare adesso.
func _choose() -> void:
	if health.health < health.max_health * HUNGRY and _meals > 0:
		_begin(Errand.EAT)
		_gesture(EAT)
	elif _to_search(_prize):
		_spot = _prize
		_prize = null
		_stand = _spot.global_position
		_set_out(Errand.LOOT)
	elif _picked >= BAG or _stay <= 0.0:
		_leave(Errand.LEAVE, &"leave")
	else:
		var foe := _quarry() if randf() < HUNTS and health.health > health.max_health * 0.8 else null
		_spot = null if foe or _restless else _find_work()
		_restless = false
		if foe:
			_engage(foe)
		elif _spot:
			_line_up()
			_set_out(Errand.WORK)
		else:
			_stand = _elsewhere()
			_set_out(Errand.ROAM)


func _quarry() -> Enemy:
	var near := _foes(global_position, HUNT_AT).filter(func(foe: Enemy) -> bool: return foe.unaware() and _fair(foe))
	near.sort_custom(func(a: Enemy, b: Enemy) -> bool: return _far(a) < _far(b))
	return near[0] if not near.is_empty() else null


## Il nodo più comodo fra quelli di roba comune, lontano dai nemici e dal PG.
func _find_work() -> ResourceNode:
	var best: ResourceNode
	var least := INF
	for part: NodePath in [^"Trees", ^"Rocks", ^"Pickups"]:
		var group := _props.get_node_or_null(part)
		for thing in group.get_children() if group else []:
			var node := thing as ResourceNode
			if not node or node.hits <= 0 or not node.drop or not node.drop.id in TAKES or _skipped.has(node.get_instance_id()):
				continue
			var far := _far(node)
			var score := far + randf_range(0.0, 12.0)   # non sempre il più vicino: girerebbe in tondo
			if far < SEARCH and score < least and _outside(node.global_position) < _edge - 3.0 and _quiet_at(node):
				best = node
				least = score
	return best


## Un altro angolo di quella terra, libero e tranquillo.
func _elsewhere() -> Vector3:
	var out := Vector3.ZERO
	for i in 12:
		var way := Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU) * randf_range(STROLL.x, STROLL.y)
		out = _flat(global_position) + way
		if _outside(out) < _edge - 6.0 and not _props._blocked(out, 0.9) and _foes(out, CLEAR_STRONG).is_empty():
			break
	return out.clamp(Vector3(6.0 - _edge, 0.0, 6.0 - _edge), Vector3(_edge - 6.0, 0.0, _edge - 6.0))


func _quiet_at(node: ResourceNode) -> bool:
	var at := node.global_position
	if _hero.target == node or _flat(_hero.global_position - at).length() < ELBOW:
		return false
	return _foes(at, CLEAR_STRONG).all(func(foe: Enemy) -> bool:
		return foe.data.rank == EnemyData.Rank.COMMON and _flat(foe.global_position - at).length() > CLEAR)


## Dove mettersi perché l'attrezzo (o la mano) arrivi sul nodo: la misura è quella del gesto del PG, che però guarda verso −Z.
func _line_up() -> void:
	var offset := _action_for(_spot).target_offset
	var way := _flat(_spot.global_position - global_position)
	_yaw = atan2(way.x, way.z) - atan2(-offset.x, -offset.y)
	_stand = _spot.global_position - Vector3(-offset.x, 0.0, -offset.y).rotated(Vector3.UP, _yaw)


func _action_for(node: ResourceNode) -> ActionData:
	return tools[node.tool.tool_family].action if node.tool else PICK


func _work(delta: float) -> void:
	var node := _spot as ResourceNode if is_instance_valid(_spot) else null
	if not _act:
		if not node or node.hits <= 0:
			_next(0.1)                     # l'ha preso un altro
		elif _settled(delta):
			if node.tool:
				_model.take(tools[node.tool.tool_family])
				_tool_out = true
			_gesture(_action_for(node))
	elif _acting(delta):
		if node and node.hits > 0:
			_pocket(node.yield_per_hit())
			node.hit(global_position)
	elif node and node.hits > 0 and _landed and _act.chain_at > 0.0 and _act_time >= _act.chain_at:
		_gesture(_act, _act.chain_from)
	elif _act_over():
		_restless = randf() < ROAMS
		_next()


## Arriva al suo posto e si gira; falso = sta ancora andando.
func _settled(delta: float) -> bool:
	var way := _flat(_stand - global_position)
	if way.length() > 0.35:
		_go(_stand, delta)
		if _errand_time > _limit:          # non ci arriva
			_skipped[_spot.get_instance_id()] = true
			_next()
		return false
	_rest()
	velocity = way / 0.12
	move_and_slide()
	_snap()
	rotation.y = rotate_toward(rotation.y, _yaw, 9.0 * delta)
	return absf(angle_difference(rotation.y, _yaw)) < 0.05


## Un corpo che il PG non ha ancora guardato. (Variant: intanto può essere sparito.)
func _to_search(body: Variant) -> bool:
	return is_instance_valid(body) and body.is_in_group(LootContainer.GROUP) and not LootContainer.of(body).opened


func _loot(delta: float) -> void:
	if not _act:
		if not _to_search(_spot) or _errand_time > _limit:
			_next(0.1)
		elif _far(_spot) > 1.0:
			_go(_spot.global_position, delta)
		else:
			_gesture(PICK)
	elif _acting(delta):
		if _to_search(_spot):
			var loot := LootContainer.of(_spot)
			for slot in loot.inventory.slots:
				if slot.item:
					bag[slot.item] = bag.get(slot.item, 0) + slot.quantity
			loot.inventory.clear()
			loot.emptied.emit()
	elif _act_over():
		_next()


func _pocket(items: Dictionary) -> void:
	for item: ItemData in items:
		bag[item] = bag.get(item, 0) + items[item]
		_picked += items[item]


## Verso la nebbia: per andarsene il bordo più vicino, per scappare quello dalla parte opposta a chi lo insegue.
func _leave(how: Errand, kind: StringName) -> void:
	say(kind)
	var from := _flat(global_position - _player.global_position).normalized() if how == Errand.FLEE else Vector3.ZERO
	var least := INF
	for side: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
		var far := _edge - global_position.dot(side) - 25.0 * from.dot(side)
		if far < least:
			least = far
			_stand = _flat(global_position) * (Vector3.ONE - side.abs()) + side * (_edge + 3.0)
	_begin(how)
	_hurried = how == Errand.FLEE
	if is_fighting():
		_set_state(State.MARCH)


# --- passi e gesti --------------------------------------------------------

func _begin(what: Errand, limit := 0.0) -> void:
	_put_away()
	errand = what
	_errand_time = 0.0
	_limit = limit


## Finito, o interrotto: un attimo e si guarda di nuovo attorno.
func _next(pause := randf_range(PAUSE.x, PAUSE.y)) -> void:
	_begin(Errand.LOOK, pause)


func _set_out(what: Errand) -> void:
	var far := _flat(_stand - global_position).length()
	_begin(what, far / WALK * 1.6 + 4.0)
	_hurried = far > RUN_FROM


func _go(to: Vector3, delta: float) -> void:
	var pace := State.MARCH if _hurried else State.WANDER
	if state != pace:
		_set_state(pace)
	_move(_flat(to - global_position), data.speed if _hurried else WALK, delta)


func _stand_still(delta: float) -> void:
	_rest()
	_move(Vector3.ZERO, 0.0, delta)


func _rest() -> void:
	if state != State.IDLE:
		_set_state(State.IDLE)


## Fa partire un gesto (o lo ripete da `from`, colpi di fila).
func _gesture(action: ActionData, from := 0.0) -> void:
	var clip := StringName("work/" + action.resource_path.get_file().get_basename())
	if not _anim.has_animation_library(&"work"):
		_anim.add_animation_library(&"work", AnimationLibrary.new())
	if not _anim.has_animation(clip):
		_anim.get_animation_library(&"work").add_animation(StringName(String(clip).get_slice("/", 1)), _model.fit_clip(action.clip))
	_rest()
	_restart(clip, action.fade_in)
	if from > 0.0:
		_anim.seek(from)
	_anim.speed_scale = action.speed
	_act = action
	_act_time = from
	_landed = false


## Un passo del gesto; vero = la mano arriva proprio adesso.
func _acting(delta: float) -> bool:
	velocity = Vector3.ZERO
	_snap()
	_act_time += delta * _act.speed
	if _landed or _act_time < _act.impact_time:
		return false
	_landed = true
	return true


func _act_over() -> bool:
	return _act_time >= _act.clip.length - _act.fade_out


## Lascia il gesto e riprende l'arma.
func _put_away() -> void:
	if _act and not is_fighting():
		_pose(clip_idle)
	_act = null
	if _tool_out:
		_tool_out = false
		_model.take(_weapon)


func _far(what: Node3D) -> float:
	return _flat(what.global_position - global_position).length() if is_instance_valid(what) else INF


## Metri dal centro della mappa, sul lato più lontano.
func _outside(at: Vector3) -> float:
	return maxf(absf(at.x), absf(at.z))
