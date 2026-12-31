class_name Barrow
extends GameMap
## Un tumulo (docs/dungeon.md). Dai re le stanze stanno attorno a una sala di mezzo (BarrowCross): tre ali da fare nell'ordine che si vuole,
## in fondo a ognuna un segno della porta ad anelli, e coi tre segni la sala del re. Le cripte e il tumulo senza fondo hanno le stanze in
## fila. Una stanza si vede (e vive) solo quando la sua porta si apre, e la porta la apre il PG (BarrowDoor). `rooms` va dall'ingresso alla
## sala del re, e `doors[i]` è la porta che dà in `rooms[i + 1]`. Tutto viene da `seed_value`: lo stesso numero rifà la stessa discesa, che
## non si salva.

signal plan_changed                    ## una stanza nuova vista: la minimappa la aggiunge

const ENTRANCE := preload("res://game/world/barrow/rooms/room_entrance.tscn")
const GATE_ICON := preload("res://assets/ui/icons/ui_gate.tres")
const KEY_ICON := preload("res://assets/ui/icons/ui_key.tres")
const PLASH := preload("res://game/world/barrow/sounds/puddle_step_sound.tres")
const BANDAGE := preload("res://data/items/consumables/con_bandage_base.tres")
const SILVER := preload("res://data/items/resources/res_silver_barrow.tres")
const Keeper := preload("res://game/systems/audio/sound_keeper.gd")
const OUTSIDE := preload("res://assets/third_party/freesound/barrow/outside_air.ogg")
const AIR_FROM := Vector2(2.0, 9.0)    ## metri da una porta sul giorno: fin qui l'aria di fuori è piena, di là non arriva
const WAY_IN := Vector3(0.0, 0.1, 2.0) ## da dove comincia a camminare chi entra, rispetto all'arrivo: fra le pietre della porta
const WAY_OUT := 1.6                   ## fin dove cammina chi esce, oltre il punto da cui si esce: nella luce
const PACE := 1.9                      ## m/s di chi entra ed esce
const VEIL_AFTER := 0.65               ## secondi dal primo passo a quando la luce di fuori comincia a coprire tutto…
const VEIL_TIME := 0.7                 ## …e quanto ci mette
const GRACE := 0.8                     ## secondi fra la porta aperta e il primo passo di chi c'è dietro
const FAR_NORTH := 12.0                ## metri dalla porta oltre cui la stanza di là non entra nell'inquadratura (verso nord…
const FAR_SOUTH := 7.0                 ## …verso la camera…
const FAR_SIDE := 16.0                 ## …e di lato): lì si spegne
const FAR_BACK := 1.5                  ## quanto deve tornare vicina prima di riaccendersi
const VAST := 1000.0                   ## metri: più di qualsiasi tumulo
const HALL_SIDE := 13.0                ## dal mezzo della sala del re, metri a cui comincia il posto delle ali…
const LOW_SIDE := 9.0                  ## …e dal mezzo della navata, quello dell'ala bassa
const BLEND := 1.6                     ## di quanto si toccano le nebbie di due parti mai viste: ognuna sfuma sul bordo
const NEARER: Array[float] = [0.0, 0.35, 0.7, 1.0]         ## quanto si è vicini al re con 0–3 segni (BarrowOmen)
const WING_FIRE := 2.5                 ## forza del braciere di un'ala finita
const SIDE_ODDS := 0.6                 ## quante volte una cameretta segnata nella pianta c'è davvero (stanze in fila)
const SIDE_SHARE := 0.34               ## quota di una pila del baule del re che finisce in una cameretta
const REVEAL := 2.2                    ## secondi in cui si accendono i fuochi della stanza nuova
const CHASERS := 2                     ## morti che dormono lungo un corridoio, al più: la porta in fondo non aspetta che cadano, e vengono dietro
const CHASE_HEARS := 3.7               ## metri a cui sentono chi corre: anche in mezzo al corridoio
const NOISE := 9.5                     ## metri a cui si sentono una lastra che cade e una giara che va in pezzi…
const ROUSED := 2                      ## …e quanti morti sveglia, i più vicini
const HIDDEN: Array[StringName] = [&"fallen", &"grave"]      ## dietro un muro crepato: chi ci è morto, o quello che ci avevano nascosto
const LONELY: Array[StringName] = [&"tomb", &"tomb", &"fallen", &"jar"]        ## in una cameretta senza nessuno
const CROWDED: Array[StringName] = [&"fallen", &"jar"]
const NOOKS: Dictionary[StringName, Vector2] = {&"tomb": Vector2.ZERO, &"fallen": Vector2(0.5, 1.2), &"jar": Vector2(0.9, 0.8), &"coffer": Vector2(0.3, 0.9)}      ## metri dal centro della cameretta: via dalla porta, verso nord


## Un'ala della sala di mezzo. Chi le ha giurato aspetta in una nicchia accanto alla porta del re, e si alza quando il PG torna col suo segno.
class Wing:
	var rooms: Array[BarrowRoom] = []
	var fire := -1                     ## il suo braciere, nella sala
	var sworn: Array[BarrowSleeper] = []
	var owed := 0                      ## morti ancora da togliere alle nicchie dell'ala: stanno in quelle della sala
	var learned := false               ## la lastra è letta
	var greeted := false               ## e si è già tornati


static var next_seed := 0              ## prove e ricostruzioni: 0 = a caso

@export var data: BarrowData

var seed_value := 0
var rooms: Array[BarrowRoom] = []
var doors: Array[BarrowDoor] = []      ## `doors[i]` dà in `rooms[i + 1]` (null = porta ad anelli)
var hub: BarrowRoom                    ## la sala di mezzo (null = stanze in fila)
var hall: BarrowHall
var ring_door: RingDoor
var here := 0                          ## stanza in cui sta il PG
var place: PlaceData
var depths: BarrowDepths               ## tumulo senza fondo: chi tiene il conto dei piani (null = discesa normale)
var trials: Array[StringName] = []     ## prove accese davanti alla porta (BarrowTrials): valgono per questa discesa
var sure_side := false                 ## le camerette ci sono di sicuro, dove la pianta ne ha una (foto e prove)

var _rng := RandomNumberGenerator.new()
var _player: Node3D
var _relight := 0.0
var _light := BarrowLight.new()        ## torce cotte nella pietra, fuochi vivi, ombre sotto i piedi
var _rift := BarrowRift.new()          ## quello che c'è oltre i muri
var _omen := BarrowOmen.new()          ## i segni del re che si avvicina
var _stray := 1.5
var _left := false
var _known: Dictionary[BarrowRoom, bool] = {}      ## le stanze viste
var _ended := false                    ## si è aperto il fondo dell'ultima stanza: di là si vede
var _bars: Dictionary[BarrowRoom, BarrowDoor] = {}         ## la porta che si sblocca quando la stanza è finita…
var _steles: Dictionary[BarrowRoom, BarrowStele] = {}      ## …e la lastra che spunta
var _wings: Array[Wing] = []
var _warned: Dictionary[int, bool] = {}
var _exits: Array[Vector3] = []        ## punti da cui si esce (mondo)
var _grate: BarrowGate                 ## quella che cade alle spalle di chi entra nell'ultima sala
var _aside := {}                       ## oggetto → quantità spostati dal baule in fondo alle camerette
var _leftover := {}                    ## quello che resta nel prossimo baule della stanza (piani senza re)
var _shrines := 0
var _sides := 0
var _told := {}                        ## scene già viste nelle stanze di questa discesa (BarrowTale)
var _down := Vector3.INF               ## tumulo senza fondo: la scala per il piano sotto
var _veil: FogVeil                     ## la luce di fuori, che copre il passaggio alla mappa del mondo
var _air := AudioStreamPlayer.new()    ## l'aria di fuori, dalle porte da cui si vede il giorno


func _ready() -> void:
	super()
	$Ambience/Wind.hold_still()            # sotto terra niente aghi di pino
	seed_value = next_seed if next_seed else randi()
	next_seed = 0
	_rng.seed = seed_value
	_prepare()
	add_child(_light)
	add_child(_rift)
	_omen.setup(self, _light)
	add_child(_omen)
	_air.stream = OUTSIDE
	_air.bus = &"Ambience"
	add_child(_air)
	exit_reached.connect(Settings.set_underground.bind(false))       # la mappa del mondo si apre sopra: il tumulo resta caricato
	_assemble()
	_show_rooms()


## Che discesa è: quale luogo, le prove accese davanti alla porta, il tumulo senza fondo (Crypt: la terra che ci sta sopra).
func _prepare() -> void:
	BarrowLog.ensure()
	place = load("res://data/places/%s.tres" % data.place)
	trials = BarrowTrials.lit.duplicate()
	BarrowTrials.lit.clear()
	if BarrowLog.go_deeper:
		BarrowLog.go_deeper = false
		depths = BarrowDepths.new()
		depths.setup(self)
		add_child(depths)


func enter(player: Node3D) -> void:
	super(player)
	_player = player
	var feet := player.get_node_or_null(^"Footsteps") as Footsteps
	if feet and not feet.trod.is_connected(_tread):
		feet.trod.connect(_tread)
	if depths:
		depths.bind(player)
	elif not trials.is_empty():
		var rules := trials.map(func(id: StringName) -> String: return BarrowTrials.ALL[id][1])
		GameEvents.announced.emit(place.title, " · ".join(rules))
	_ready_for(player)


## Un passo alza un filo di polvere, che si vede dove c'è luce; in una pozza schizza e allarga un anello.
func _tread(sole: Vector3, yaw: float, force: float) -> void:
	var room := rooms[here]
	var at := room.to_local(sole)
	var back := Vector3(-sin(yaw), 0.0, -cos(yaw)) * force
	for pool in room.waters:
		if Vector2(at.x - pool.x, at.z - pool.y).length() < pool.z:
			_light.ripple(sole)
			Flurry.puff(sole + Vector3.UP * 0.03, roundi(8.0 * force), {color = Color(Flurry.WATER, 0.8), ahead = back * -0.3, speed = 0.8, lift = 1.5, size = 0.12, life = 0.4,
					fall = 9.0, drag = 0.2, spread = 0.09, bits = 1.0})
			_player.sound_at(PLASH, sole, -9.0)
			return
	var lit := clampf(_light.bakes[room].lit(sole), 0.0, 1.0)
	if lit > 0.12:
		var glow := Flurry.STONE * BarrowKit.torch * 1.6
		Flurry.puff(sole + Vector3.UP * 0.06, roundi(3.0 * force), {color = Color(glow, 0.4 * lit), ahead = back * 0.3, speed = 0.22, lift = 0.3,
				size = 0.27, life = 0.8, fall = 0.25, drag = 1.6, spread = 0.07, bits = 0.0})


## Chi sta scendendo (BarrowDepths).
func visitor() -> Node3D:
	return _player


## Entra camminando dalla porta, e si ferma in cima alla scala.
func walk_in() -> void:
	await _step_inside(spawn_point.global_position + WAY_IN, spawn_point.global_position)


## Cammina nella luce della porta da cui sta uscendo.
func walk_out() -> void:
	var door := _nearest_door(_player.global_position)
	_player.lead(door + _outward(door) * WAY_OUT, PACE, 2.0)


func veil() -> FogVeil:
	return _veil


## Esce: la luce di fuori viene avanti dalla porta, copre tutto e sotto si apre la mappa del mondo (main).
func _leave() -> void:
	_player.frozen = true
	_player.shield(INF)
	if _veil == null:
		_veil = FogVeil.new(BarrowDay.color(BarrowKit.look), MapEdge.SMOKE)
		add_child(_veil)
	_veil.close(0.0, Vector2(0.0, _outward(_nearest_door(_player.global_position)).z))
	walk_out()
	await get_tree().create_timer(VEIL_AFTER, false).timeout
	await _veil.cover(VEIL_TIME)
	_player.frozen = false
	_player.shield(0.0)
	exit_reached.emit()


## Da fuori a dentro: intanto il punto da cui si esce, che è lì, non conta.
func _step_inside(from: Vector3, to: Vector3) -> void:
	_left = true
	_player.global_position = from
	(_player.visual as Node3D).global_rotation.y = atan2(from.x - to.x, from.z - to.z)
	await _player.lead(to, PACE, 2.0)
	_left = false


func _nearest_door(at: Vector3) -> Vector3:
	var nearest: Vector3 = _exits[0]
	for point in _exits:
		if point.distance_squared_to(at) < nearest.distance_squared_to(at):
			nearest = point
	return nearest


## Verso fuori: la porta da cui si scende guarda la camera, quella in cima alla scala d'uscita il nord.
func _outward(door: Vector3) -> Vector3:
	return Vector3.BACK if door == _exits[0] else Vector3.FORWARD


func _ready_for(player: Node3D) -> void:
	player.fasting = &"fast" in trials
	_light.follow(player)
	for room in rooms:
		for trap in room.find_children("*", "BarrowTrap", true, false):
			trap.player = player


## Tumulo senza fondo: via il piano appena fatto, sotto ce n'è un altro.
func rebuild() -> void:
	var old := get_node(^"Rooms")
	remove_child(old)
	old.queue_free()
	rooms.clear()
	doors.clear()
	_grate = null
	_aside.clear()
	_shrines = 0
	_sides = 0
	_warned.clear()
	hall = null
	hub = null
	ring_door = null
	here = 0
	_known.clear()
	_bars.clear()
	_steles.clear()
	_wings.clear()
	_ended = false
	_left = false
	_down = Vector3.INF
	_assemble()
	_show_rooms()
	_ready_for(_player)
	plan_changed.emit()
	_player.global_position = spawn_point.global_position
	BarrowKit.sound(self, BarrowKit.STAIRS, _player.global_position, -6.0)
	var camera := get_viewport().get_camera_3d()
	if camera and camera.has_method(&"snap"):
		camera.call(&"snap")


## «Torna» dalla mappa del mondo: rientra dalla porta da cui era uscito, un passo dentro.
func enter_from_edge(player: Node3D) -> void:
	var door := _nearest_door(player.global_position)
	var out := _outward(door)
	_step_inside(door + out * 0.6 + Vector3.UP * 0.1, door - out * 1.4)
	Settings.set_underground(true)
	if depths:
		depths.came_back()


func _enter_tree() -> void:
	super()
	Settings.set_underground(true)


func _exit_tree() -> void:
	super()
	Settings.set_underground(false)
	if is_instance_valid(_player):
		_player.fasting = false


# --- montaggio ---------------------------------------------------------------------------------------------------------------

func _assemble() -> void:
	var holder := Node3D.new()
	holder.name = "Rooms"
	add_child(holder)
	if depths:
		trials = depths.rules()
	BarrowKit.dress(depths.look() if depths else data)
	$Ambience.amb_color = BarrowKit.look.ambient.lerp(Color(0.5, 0.55, 0.62), 0.4)
	$Ambience.apply($Ambience.preset)
	($AmbientSound as AmbiencePlayer).dress(BarrowKit.look.near, BarrowKit.look.far)
	_told = {}
	spawn_point.position = Vector3(0.0, BarrowRoom.LANDING, 6.1)
	_exits = [to_global(Vector3(0.0, BarrowRoom.LANDING, 7.5))]
	var around: Array[BarrowRoom] = []
	if _spreads():
		around = _pick_wings()
	if around.is_empty():
		_in_a_row(holder)
	else:
		_crossing(holder, around)
	_mark_doors()
	_light.bake(rooms, BarrowTrials.HALF_LIGHT if &"dark" in trials else 1.0)
	_rift.dig(rooms, _light.bakes, seed_value)
	_know(0)
	_omen.begin()


## Le stanze stanno attorno a una sala di mezzo: solo dai re. Con meno di tre stanze (prove) non ci sarebbero tre ali.
func _spreads() -> bool:
	return depths == null and data.rooms > 2


## Una dopo l'altra verso nord, tutte dietro porte di legno.
func _in_a_row(holder: Node3D) -> void:
	var at := Vector3.ZERO
	var scenes := _pick_rooms()
	for scene in scenes:
		var room: BarrowRoom = scene.instantiate()
		holder.add_child(room)
		room.position = at
		room.deep = float(rooms.size()) / maxi(scenes.size() - 1, 1)
		if depths:                         # al re di questa pietra si arriva in cinque piani
			room.deep = ((depths.depth - 1) % BarrowDepths.KING_EVERY + room.deep) / BarrowDepths.KING_EVERY
		room.with_side = room.plan.contains("G") and _sides < most_sides() and (_rng.randf() < SIDE_ODDS or sure_side)
		_sides += int(room.with_side)
		room.told = _told
		room.build(_rng.randi(), _rng.randf() < 0.5)
		rooms.append(room)
		at += room.at(room.exit_cell) + Vector3(0.0, 0.0, -BarrowRoom.CELL)
	_build_end(holder, at)
	for i in rooms.size():
		rooms[i].before = rooms[i - 1] if i else null
		rooms[i].region = _north_of(rooms[i], -VAST, VAST)


## La sala di mezzo, le tre ali attorno (bassa, corta, lunga) e in fondo quella del re.
func _crossing(holder: Node3D, around: Array[BarrowRoom]) -> void:
	var cross := BarrowCross.new()
	var dead := mini(data.awake - 1, 2)
	cross.lay(around, _rng, dead, most_sides())
	hub = cross.hub
	rooms.append(hub)
	rooms.append_array(around)
	for i in rooms.size():
		var room := rooms[i]
		holder.add_child(room)
		var at: Vector2i = cross.spots.get(room, Vector2i.ZERO)
		room.position = Vector3(at.x, 0.0, at.y) * BarrowRoom.CELL
		room.deep = 0.6 if room == hub else 0.5 if i < 4 else 0.8
		room.told = _told
		room.build(_rng.randi(), room.flipped)
		if room == hub:
			continue
		_sides += int(room.with_side)
		room.before = hub if i < 4 else around[2]
		var inner := LOW_SIDE if room.loops else HALL_SIDE
		room.region = _north_of(room, inner, VAST) if at.x > 0 else _north_of(room, -VAST, -inner)
		if room.loops:                     # di là dalla sua uscita si è di nuovo nella sala
			room.region = room.region.intersection(Rect2(-VAST, room.to_global(room.far_end()).z, 2.0 * VAST, VAST))
		if i < 4:
			_wings.append(Wing.new())
			_wings[-1].owed = dead
		_wings[-1].rooms.append(room)
	_build_end(holder, hub.at(hub.exit_cell) + Vector3(0.0, 0.0, -BarrowRoom.CELL))
	hall.before = hub
	hall.region = _north_of(hall, -HALL_SIDE, HALL_SIDE)
	_close_ways(cross, dead)


## Da questa stanza in su, fra due metri a est della sala di mezzo.
func _north_of(room: BarrowRoom, west: float, east: float) -> Rect2:
	return Rect2(global_position.x + west, room.global_position.z + 1.0 - VAST, east - west, VAST)


## Le porte delle ali, sempre aperte a chi le spinge; quella fra le due stanze della lunga; la porta ad anelli; la strada che dall'ala bassa
## torna nella sala. E in fondo a ogni ala una lastra, ancora sotto terra.
func _close_ways(cross: BarrowCross, dead: int) -> void:
	for i in range(1, rooms.size() - 1):
		var room := rooms[i]
		var door := _door(room.before, cross.ways.get(room, room.before.exit_cell), i - 1)
		doors.append(door)
		if room.before == hub:
			door.unbar(true)
		else:
			_bars[room.before] = door
	ring_door = RingDoor.new()
	ring_door.setup(_rng)
	hub.add_child(ring_door)
	ring_door.position = hub.at(hub.exit_cell) + Vector3(0.0, 0.0, 1.0)
	ring_door.opening.connect(_reveal.bind(rooms.size() - 2, ring_door))
	ring_door.opened.connect(_show_rooms)
	doors.append(null)
	var low := rooms[1]
	var back := BarrowDoor.new()
	low.add_child(back)
	back.position = low.at(low.exit_cell) + Vector3(0.0, 0.0, 1.0)
	back.tell(&"hand", 0.5)
	_bars[low] = back
	var grate := BarrowGate.new()
	grate.stays = true
	hub.add_child(grate)
	grate.position = hub.at(cross.loop) + Vector3(0.0, 0.0, -1.0)
	back.opening.connect(grate.open)
	var rings: Array[int] = [0, 1, 2]
	for wing in _wings:
		var last: BarrowRoom = wing.rooms[-1]
		var stele := BarrowStele.new()
		stele.ring = rings.pop_at(_rng.randi_range(0, rings.size() - 1))
		stele.shown = ring_door.answer[stele.ring]
		last.add_child(stele)
		stele.position = last.at(last.exit_cell) + Vector3(0.0, 0.0, -0.35) if last.dead_end else last.at(last.spot("t")[0])
		stele.read.connect(_learn.bind(wing))
		stele.bury()
		_steles[last] = stele
		wing.fire = hub.fire_at(cross.fires[wing.rooms[0]])
		for cell: Vector2i in cross.graves[wing.rooms[0]].slice(0, maxi(dead - wing.owed, 1)):         # dove l'ala non ne aveva da dare, uno solo
			var sworn := _sleeper(hub, cell, true)
			if sworn:
				wing.sworn.append(sworn)
	for i in range(1, rooms.size() - 1):
		_try_unbar(rooms[i], true)


## Le stanze attorno alla sala di mezzo: la bassa, che deve starle accanto, poi la corta e una o due per la lunga. Vuoto = non ce n'è abbastanza.
func _pick_wings() -> Array[BarrowRoom]:
	var out: Array[BarrowRoom] = []
	var deck := data.deck.duplicate()
	var low := deck.filter(func(scene: PackedScene) -> bool: return BarrowCross.rows(scene) <= BarrowCross.LOW_ROWS)
	if low.is_empty():
		return out
	var picked: Array[PackedScene] = [low[_rng.randi_range(0, low.size() - 1)]]
	deck.erase(picked[0])
	for i in mini(data.rooms - 1, deck.size()):
		picked.append(deck.pop_at(_rng.randi_range(0, deck.size() - 1)))
	if picked.size() < 3:
		return out
	if data.signature:
		picked[-1] = data.signature
	for scene in picked:
		out.append(scene.instantiate())
	return out


## Camerette per discesa, al più.
func most_sides() -> int:
	return 2


## Le stanze in fila, dall'ingresso in poi, mai due uguali.
func _pick_rooms() -> Array[PackedScene]:
	var deck := data.deck.duplicate()
	var picked: Array[PackedScene] = [ENTRANCE]
	for i in mini(_rng.randi_range(2, 3) if depths else data.rooms, deck.size()):
		picked.append(deck.pop_at(_rng.randi_range(0, deck.size() - 1)))
	if depths == null and data.signature:
		picked[-1] = data.signature
	return picked


## In fondo, da `at` in poi: la sala del re, o la scala per il piano sotto. Poi le stanze si riempiono.
func _build_end(holder: Node3D, at: Vector3) -> void:
	if depths and not depths.is_king_floor():
		for i in rooms.size():
			_fill(i)
		rooms[-1].add_descent()
		_down = rooms[-1].to_global(rooms[-1].at(rooms[-1].exit_cell))
		return
	hall = BarrowKit.look.hall.new() if BarrowKit.look.hall else BarrowHall.new()
	hall.coffin_size = (depths.king() if depths else data).king_coffin
	hall.chest = (depths.king() if depths else data).chest
	holder.add_child(hall)
	hall.position = at
	hall.build(_rng.randi())
	rooms.append(hall)
	for i in rooms.size() - 1:
		if rooms[i] != hub:
			_fill(i)
	_fill_hall()
	if depths:
		_down = hall.to_global(hall.way_out)
	else:
		_exits.append(hall.to_global(hall.way_out))


## Riempie una stanza dai segnaposti della sua pianta.
func _fill(i: int) -> void:
	var room := rooms[i]
	var graves := _graves(room)
	for wing in _wings:
		while wing.owed > 0 and room in wing.rooms and graves.size() >= 4:
			graves.remove_at(_rng.randi_range(0, graves.size() - 1))
			wing.owed -= 1
	while room.corridor and graves.size() > clampi(data.awake - 1, 0, CHASERS):
		graves.remove_at(_rng.randi_range(0, graves.size() - 1))
	if room.side:
		_plan_side(room.side, graves)
	for cell: Vector2i in graves:
		var sleeper := _sleeper(room, cell)
		if sleeper and room.corridor:
			sleeper.hears = CHASE_HEARS
	for cell: Vector2i in _some(room.spot("g")):
		_enemy(room, data.guards[_rng.randi_range(0, data.guards.size() - 1)], room.at(cell))
	for cell: Vector2i in room.spot("a"):
		_enemy(room, data.archer, room.at(cell))
	var chief: Node3D
	for cell: Vector2i in room.spot("w"):
		chief = _enemy(room, data.champion, room.at(cell))
		if chief:                              # ferito, chiama chi dorme nelle nicchie
			Health.of(chief).damaged.connect(func(_amount: float, _from: Vector3) -> void: _call_room(room), CONNECT_ONE_SHOT)
	for cell: Vector2i in room.spot("C"):
		var kept := _box(room, room.keeps, room.at(cell), _room_loot())
		LootContainer.of(kept).changed.connect(_call_room.bind(room), CONNECT_ONE_SHOT)        # aprirlo sveglia chi lo custodisce
	for cell: Vector2i in room.spot("c"):
		var taken := _set_aside(room)
		if not taken.is_empty():
			_box(room, &"coffer", room.at(cell), taken)
	for cell: Vector2i in room.spot("D"):      # in più dei bauli di sempre: roba tolta da quello in fondo, e niente Fama
		_box(room, &"tomb", room.at(cell), {} if depths else _set_aside(room, true)).announced = false
	if chief:
		_entrust(chief, room)
	for cell: Vector2i in room.spot("$"):
		var shape := HIDDEN[hash([seed_value, cell]) % HIDDEN.size()]
		var hidden := _box(room, shape, room.at(cell) + Vector3(0.0, 0.0, -0.5 if shape == &"fallen" else -0.2), _room_loot())
		hidden.visible = false                 # nemmeno sulla minimappa, né da toccare attraverso il muro
		hidden.remove_from_group(LootContainer.GROUP)
		room.secret.found.connect(func() -> void:
			hidden.show()
			hidden.add_to_group(LootContainer.GROUP))
	for cell: Vector2i in room.spot("u"):
		_urns(room, room.at(cell))
	for cell: Vector2i in room.spot("d"):
		_darts(room, cell)
	for cell: Vector2i in room.spot("A"):
		var axe := BarrowAxe.new()
		axe.room = room
		axe.phase = cell.y * 1.3
		room.add_child(axe)
		axe.position = room.at(cell)
	if room.secret:
		room.secret.found.connect(plan_changed.emit)
	_fires(room)
	if not room.spot("1").is_empty():
		_riddle(room)
	if hub == null:                            # attorno alla sala di mezzo le porte le mette `_close_ways`
		_bars[room] = _door(room, room.exit_cell, i)
		doors.append(_bars[room])
		_try_unbar(room, true)


## La porta da questa casella di `room` a `rooms[i + 1]`.
func _door(room: BarrowRoom, cell: Vector2i, i: int) -> BarrowDoor:
	var door := BarrowDoor.new()
	room.add_child(door)
	door.position = room.at(cell) + Vector3(0.0, 0.0, 1.0)
	door.opening.connect(_reveal.bind(i, door))
	door.opened.connect(_step_through.bind(i))
	return door


## Cosa c'è nella cameretta, e da dove viene: i morti dalle nicchie della stanza quando sono abbastanza, il bottino dal baule in fondo
## (nel tumulo senza fondo da quello della stanza). Non si aggiunge niente alla discesa, si sposta: docs/balance.md → «Camerette».
func _plan_side(side: BarrowSide, graves: Array) -> void:
	side.kind = BarrowSide.draw_kind(_rng)
	if side.kind == BarrowSide.Kind.SHRINE:
		_shrines += 1
		if _shrines > 1:
			side.kind = BarrowSide.Kind.BONES
	if side.has_bounty():
		side.bounty = _set_aside(side.room)
		if side.bounty.is_empty():
			side.kind = BarrowSide.Kind.AMBUSH if side.has_foes() else BarrowSide.Kind.BONES
	if side.has_foes():
		var many := mini(data.awake - 1, 2)
		for i in many if graves.size() >= 4 else 0:
			graves.remove_at(_rng.randi_range(0, graves.size() - 1))
		for i in many:
			var foe := _enemy(side.room, data.sleepers[_rng.randi_range(0, data.sleepers.size() - 1)],
					side.heart + Vector3(1.1 * (i - (many - 1) * 0.5), 0.0, -0.5 + 0.6 * i), side)
			side.foes.append(foe)
	if side.has_bounty():
		var shape := _side_shape(side)
		_box(side.room, shape, side.nook(NOOKS[shape]), side.bounty, side)
	side.found.connect(plan_changed.emit)
	side.close_up(_rng, data.place)


## In che cosa sta il bottino di una cameretta: un forziere se nella stanza c'è chi ne porta la chiave; dove aspettano i morti, qualcosa che ci
## stia con loro. Non pesca da `_rng`: cambierebbe il resto della discesa.
func _side_shape(side: BarrowSide) -> StringName:
	if data.champion and not side.room.spot("w").is_empty():
		return &"coffer"
	var shapes := CROWDED if side.has_foes() else LONELY
	return shapes[hash([seed_value, side.room.name]) % shapes.size()]


## Un terzo di una pila di materiali e un po' d'argento, tolti dal baule di chi sta in fondo. `sparing` (il sarcofago, che trovano tutti):
## mai l'ultimo pezzo di una cosa, e senza pescare da `_rng`, così la discesa non cambia per colpa sua.
func _set_aside(room: BarrowRoom, sparing := false) -> Dictionary:
	var out := {}
	if depths and not depths.is_king_floor():
		if room.spot("C").is_empty() and room.spot("$").is_empty():
			return out
		out = _chest_loot()                # il baule della stanza resta con le sole bende
		_leftover = {BANDAGE: out[BANDAGE]}
		out.erase(BANDAGE)
		return out
	var share := func(item: ItemData) -> int: return maxi(roundi(data.king_loot[item] * SIDE_SHARE), 1)
	var kinds := data.king_loot.keys().filter(func(item: ItemData) -> bool:
			return _aside.get(item, 0) + (share.call(item) if sparing else 0) < data.king_loot[item])
	if not kinds.is_empty():
		var item: ItemData = kinds[hash([seed_value, room.name]) % kinds.size() if sparing else _rng.randi_range(0, kinds.size() - 1)]
		out[item] = share.call(item)
	var silver := roundi(data.silver.x * 0.2)
	if silver > 0:
		out[SILVER] = silver
	for item: ItemData in out:
		_aside[item] = _aside.get(item, 0) + out[item]
	return out


## Il baule in fondo senza quello che è già nelle camerette.
func _without_aside(items: Dictionary) -> Dictionary:
	for item: ItemData in _aside:
		if items.has(item):
			items[item] = maxi(items[item] - _aside[item], 0)
			if items[item] == 0:
				items.erase(item)
	return items


## Il segno su ogni porta: una cosa vera di quello che c'è dietro, non tutto.
func _mark_doors() -> void:
	for i in doors.size():
		if doors[i] == null:
			continue
		var next: BarrowRoom = rooms[i + 1] if i + 1 < rooms.size() else null
		doors[i].tell(_sign_for(next), 0.0 if next == null else 0.2 if next is BarrowHall else 0.5)


func _sign_for(next: BarrowRoom) -> StringName:
	if next == null:
		return &"worn"
	if next == rooms[-1] and (next is BarrowHall or next.way_up):
		return &"crown"
	var truths: Array[StringName] = []
	for pair: Array in [["v", &"flame"], ["=", &"flame"], ["d", &"blade"], ["A", &"blade"], ["1", &"eye"], ["C", &"hoard"]]:
		if not next.spot(pair[0]).is_empty() and not pair[1] in truths:
			truths.append(pair[1])
	if not next.spot("w").is_empty() and data.champion:
		truths.append(&"axe")
	if not next.enemies.is_empty():
		truths.append(&"dead")
	if truths.is_empty():
		return &"hand"
	return &"worn" if _rng.randf() < 0.12 else truths[_rng.randi_range(0, truths.size() - 1)]


## Le nicchie da cui può alzarsi qualcuno.
func _graves(room: BarrowRoom) -> Array:
	return _some(room.spot("N"))


## I posti abitati, scelti a caso: la quota è del tumulo (`BarrowData.dwellers`), nel tumulo senza fondo sono tutti.
func _some(cells: Array) -> Array:
	if depths or data.dwellers >= 1.0 or cells.is_empty():
		return cells
	var out := cells.duplicate()
	while out.size() > maxi(roundi(cells.size() * data.dwellers), 1):
		out.remove_at(_rng.randi_range(0, out.size() - 1))
	return out


func _fill_hall() -> void:
	var king := (depths.king() if depths else data).king.instantiate()
	_toughen(king, 1.0)                        # il re ha già i numeri del suo anello (data/enemies/enemy_king_*.tres)
	hall.add_child(king)
	king.visible = false
	king.remove_from_group(Targeting.GROUP)
	king.process_mode = Node.PROCESS_MODE_DISABLED
	hall.king = king
	hall.coffin.lay(king)
	hall.enemies.append(king)
	for song in Progress.all_songs() if depths == null else []:
		if song.place == data.place and not Progress.knows(song.id):
			hall.song = song
	hall.king_rose.connect(_on_king_rose)
	hall.king_fell.connect(_on_king_fell)
	hall.way_opened.connect(_know.bind(rooms.size()))


func foes_to_come() -> Array[PackedScene]:
	var out: Array[PackedScene] = [depths.king().king if depths else data.king, data.archer, data.champion]
	out.append_array(data.guards + data.sleepers)
	var kinds := {}                            # le liste ripetono chi deve capitare più spesso
	for scene in out:
		if scene:
			kinds[scene] = true
	out.assign(kinds.keys())
	return out


## Tutta la discesa in un'occhiata dall'alto: la grafica di ogni stanza si prepara qui, al coperto, e non fermando il gioco alla sua porta.
func show_ahead() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:                     # prove senza camera
		return
	set_process(false)                     # `_show_rooms` le rinasconderebbe
	for room in rooms:
		room.show()
	var above := Camera3D.new()
	var ground := _light.bakes[rooms[0]].area
	for room in rooms:
		ground = ground.merge(_light.bakes[room].area)
	above.projection = Camera3D.PROJECTION_ORTHOGONAL
	above.size = ground.size.y + 30.0
	above.far = 100.0
	add_child(above)
	above.global_transform = Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3(ground.get_center().x, 50.0, ground.get_center().y))
	above.make_current()
	_light.give_shadows(true)
	for n in 3:
		await get_tree().process_frame
	_light.give_shadows(false)
	camera.make_current()
	above.queue_free()
	set_process(true)
	_show_rooms()


## `side` = sta nella cameretta: non conta per la stanza finché la sua porta è chiusa.
func _enemy(room: BarrowRoom, scene: PackedScene, where: Vector3, side: BarrowSide = null) -> Node3D:
	if scene == null:
		return null
	var enemy := scene.instantiate() as Node3D
	_toughen(enemy)
	(side if side else room).add_child(enemy)
	enemy.position = where
	enemy.home = enemy.global_position
	enemy.rotation.y = _rng.randf() * TAU
	if side == null:
		room.enemies.append(enemy)
	if not room.spot("~").is_empty():
		enemy.ford = room.way
	Health.of(enemy).died.connect(_on_enemy_died.bind(room, scene, enemy), CONNECT_DEFERRED)
	return enemy


## Vita e colpi del tumulo: la risorsa è condivisa con le terre, qui se ne usa una copia.
func _toughen(enemy: Node, own := data.strength) -> void:
	var strength := own * (BarrowTrials.STRONGER if &"blood" in trials else 1.0) * (depths.strength() if depths else 1.0)
	if strength == 1.0:
		return
	enemy.data = enemy.data.duplicate()
	enemy.data.max_health *= strength
	if enemy.data.attack:
		enemy.data.attack = enemy.data.attack.duplicate()
		enemy.data.attack.damage *= strength
	var moves: Variant = enemy.data.get(&"moves")       # le mosse di chi ne ha più d'una (re, guardie)
	if moves is Array:
		var harder: Array = moves.duplicate()
		for i in harder.size():
			harder[i] = harder[i].duplicate()
			harder[i].damage *= strength
			harder[i].stay_damage *= strength
		enemy.data.set(&"moves", harder)


## `bound` = ha giurato: aspetta che il PG torni col segno della sua ala.
func _sleeper(room: BarrowRoom, cell: Vector2i, bound := false) -> BarrowSleeper:
	if data.sleepers.is_empty():
		return null
	var side := Vector2i.ZERO
	for way: Vector2i in [BarrowRoom.SOUTH, BarrowRoom.EAST, BarrowRoom.WEST]:
		# Mai verso l'uscita (si sveglierebbe oltre la porta) né nelle stanze nascoste: lì nessuno lo trova e la porta resta sbarrata.
		if not room.is_solid(cell + way) and cell + way != room.exit_cell and not room.is_hidden(cell + way):
			side = way
			break
	var wall := room.wall_at(cell + side, -side)
	var enemy := _enemy(room, data.sleepers[_rng.randi_range(0, data.sleepers.size() - 1)], wall * Vector3(0.0, 0.0, -0.38))
	enemy.rotation.y = wall.basis.get_euler().y
	var sleeper := BarrowSleeper.new()
	sleeper.name = "Sleeper"
	sleeper.out = wall.basis.z
	sleeper.bound = bound
	enemy.add_child(sleeper)
	sleeper.woke.connect(_rouse.bind(room))
	return sleeper


## Uno si è svegliato: gli altri lo sentono, uno dopo l'altro.
func _rouse(room: BarrowRoom) -> void:
	if room.has_meta(&"roused"):
		return
	room.set_meta(&"roused", true)
	while is_inside_tree():
		await get_tree().create_timer(3.2, false).timeout
		if not is_inside_tree() or not is_instance_valid(room):   # uscito dal tumulo, o sceso al piano dopo
			return
		var next: BarrowSleeper = null
		for enemy in room.enemies:
			var sleeper := (enemy.get_node_or_null(^"Sleeper") if is_instance_valid(enemy) else null) as BarrowSleeper
			if sleeper and not sleeper.awake and not sleeper.bound and (next == null or enemy.global_position.distance_squared_to(_player.global_position) \
					< next.get_parent().global_position.distance_squared_to(_player.global_position)):
				next = sleeper
		if next == null:
			return
		if room.alive() - _asleep(room) < data.awake:
			next.wake()


func _asleep(room: BarrowRoom) -> int:
	return room.enemies.filter(func(e: Variant) -> bool:
		return is_instance_valid(e) and e.has_node(^"Sleeper") and not e.get_node(^"Sleeper").awake).size()


## Qualcosa da aprire (`shape`: BarrowContainer.SHAPES), col suo lume accanto. `side` = sta nella cameretta. Con niente dentro resta chiuso, e
## non si tocca.
func _box(room: BarrowRoom, shape: StringName, where: Vector3, loot: Dictionary, side: BarrowSide = null) -> BarrowContainer:
	var box := BarrowContainer.new(shape)
	var parent: Node3D = side if side else room
	parent.add_child(box)
	box.position = where
	box.rotation_degrees.y = hash(where.snappedf(0.1)) % 15 - 7
	box.settle(room)
	if not loot.is_empty():
		box.fill(loot)
	box.loud.connect(_call_near.bind(room, box))
	if not box.how.has("lamp"):
		return box
	var lamp := BarrowKit.piece(BarrowContainer.LAMP)      # un lume accanto: il bottino si vede da lontano
	lamp.layers = 2
	parent.add_child(lamp)
	lamp.position = where + box.how.lamp
	lamp.scale = Vector3.ONE * BarrowContainer.LAMP_SIZE
	var flame := lamp.position + BarrowContainer.LAMP_WICK
	if side:
		side.add_fire(flame, BarrowContainer.LAMP_POWER, BarrowContainer.LAMP_FLAME)
	else:
		room.add_torch(flame, BarrowContainer.LAMP_POWER, BarrowContainer.LAMP_FLAME)
	room.torches[-1] = lamp.position + BarrowContainer.LAMP_GLOW
	return box


## Il bottino di una stanza, o quello che ne resta quando la sua cameretta se n'è preso una parte.
func _room_loot() -> Dictionary:
	var out := _leftover if _leftover else _chest_loot()
	_leftover = {}
	return out


## Il capo della stanza ha alla cintura la chiave dei suoi forzieri: caduto lui si aprono.
func _entrust(chief: Node3D, room: BarrowRoom) -> void:
	var boxes := room.find_children("*", "BarrowContainer", true, false).filter(func(box: BarrowContainer) -> bool: return box.shape == &"coffer")
	if boxes.is_empty():
		return
	for box: BarrowContainer in boxes:
		box.lock("La chiave ce l'ha alla cintura chi comanda in questa stanza.")
	var key := BarrowContainer.hang_key(chief)
	Health.of(chief).died.connect(func() -> void:
			if is_instance_valid(key):
				key.queue_free()
			for box: Variant in boxes:
				if is_instance_valid(box):
					box.unlock()
			GameEvents.notice.emit(KEY_ICON, "La chiave del forziere", "L'aveva alla cintura.")
			if _player:
				_player.target_changed.emit(_player.target), CONNECT_ONE_SHOT)      # accanto al forziere il pulsante non è più un lucchetto


func _chest_loot() -> Dictionary:
	var items := {}
	var silver := _silver(data.side_silver.x, data.side_silver.y)
	if silver > 0:
		items[SILVER] = silver
	items[BANDAGE] = 1
	var side := data.side_loot.keys()
	if not side.is_empty():
		var item: ItemData = side[_rng.randi_range(0, side.size() - 1)]
		items[item] = data.side_loot[item]
	return items


func _urns(room: BarrowRoom, where: Vector3) -> void:
	for i in _rng.randi_range(2, 3):
		var urn := BarrowUrn.new()
		room.add_child(urn)
		var angle := TAU * i / 3.0 + _rng.randf()
		urn.position = where + Vector3(cos(angle), 0.0, sin(angle)) * _rng.randf_range(0.36, 0.55)
		urn.setup(_rng.randi_range(0, 2), _rng.randf() * TAU)
		var roll := _rng.randf()
		if roll > 0.95:
			urn.loot = SILVER
		elif roll < 0.26:
			urn.loot = preload("res://data/items/resources/res_bone_base.tres")
		elif roll < 0.39:
			urn.loot = preload("res://data/items/resources/res_cloth_base.tres")
		elif roll < 0.59:
			urn.loot = preload("res://data/items/consumables/con_salve_base.tres")   # la vita non torna da sola: qualcosa si trova qui


## La lastra scatta dal muso sulla stessa riga, il più vicino.
func _darts(room: BarrowRoom, cell: Vector2i) -> void:
	var from := Vector2i.ZERO
	for face: Vector2i in room.spot("V"):
		if face.y == cell.y and (from == Vector2i.ZERO or absi(face.x - cell.x) < absi(from.x - cell.x)):
			from = face
	var way := signi(cell.x - from.x)
	var trap := BarrowDarts.new()
	trap.room = room
	trap.direction = Vector3(way, 0.0, 0.0)
	var last := from + Vector2i(way, 0)
	var wall := room.wall_at(last, Vector2i(-way, 0)).origin
	while not room.is_solid(last + Vector2i(way, 0)):
		last.x += way
	trap.length = absf(room.wall_at(last, Vector2i(way, 0)).origin.x - wall.x)
	room.add_child(trap)
	trap.position = room.at(cell)
	trap.mouth = room.to_global(wall + Vector3(way * 0.3, 0.87, 0.0))


func _fires(room: BarrowRoom) -> void:
	var rows: Dictionary[int, Array] = {}
	for cell: Vector2i in room.spot("v"):
		if not rows.has(cell.y):
			rows[cell.y] = []
		rows[cell.y].append(room.to_global(room.at(cell)))
	var turn := 0.0
	for row in rows:
		var fire := BarrowFire.new()
		fire.room = room
		fire.vents.assign(rows[row])
		fire.offset = turn
		turn += 2.0
		room.add_child(fire)


## Tre pilastri da girare come dicono le lastre sui muri: a sinistra, in fondo, a destra.
func _riddle(room: BarrowRoom) -> void:
	room.solved = false
	var stones: Array[BarrowTurnstone] = []
	var slabs := room.spot("K")
	slabs.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.x < b.x)
	var wanted: Array[int] = []
	var marks: Array[MeshInstance3D] = []
	for k in 3:
		var sign_wanted := _rng.randi_range(0, 2)
		if k == 2 and wanted[0] == wanted[1] and sign_wanted == wanted[0]:
			sign_wanted = (sign_wanted + 1) % 3        # mai tre segni uguali
		wanted.append(sign_wanted)
		var stone := BarrowTurnstone.new()
		stone.shown = (wanted[k] + _rng.randi_range(1, 2)) % 3
		room.add_child(stone)
		stones.append(stone)
		marks.append(_slab_sign(room, slabs[k], BarrowKit.SIGNS[wanted[k]]))
	var cells: Array[Vector2i] = []
	for mark: String in ["1", "2", "3"]:
		cells.append(room.spot(mark)[0])
	cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.x < b.x)
	for k in 3:
		stones[k].position = room.at(cells[k])
		stones[k].turned.connect(func() -> void:
			if room.solved or range(3).any(func(n: int) -> bool: return stones[n].shown != wanted[n]):
				return
			for n in 3:
				stones[n].lock()
				BarrowKit.glow(marks[n], 1.4)
			room.solved = true
			_try_unbar(room))


func _slab_sign(room: BarrowRoom, cell: Vector2i, texture: Texture2D) -> MeshInstance3D:
	for way: Vector2i in [BarrowRoom.SOUTH, BarrowRoom.EAST, BarrowRoom.WEST]:
		if not room.is_solid(cell + way):
			var mark := BarrowKit.carving(texture, Vector2(0.95, 0.95))
			room.add_child(mark)
			mark.transform = room.wall_at(cell + way, -way) * Transform3D(Basis(), Vector3(0.0, 1.36, 0.16))
			mark.set_instance_shader_parameter(&"glow", Color(BarrowKit.fire, 0.35))
			mark.set_instance_shader_parameter(&"light", 0.9)
			mark.set_instance_shader_parameter(&"stays", float(room.pin_of(cell + way, -way).y <= BarrowRoom.STILL))
			return mark
	return null


# --- la discesa -----------------------------------------------------------------------------------------------------------------

func _physics_process(_delta: float) -> void:
	if _player == null or not _player.can_process():
		return
	var at := Vector2(_player.global_position.x, _player.global_position.z)
	while rooms[here].before and not rooms[here].region.grow(0.4).has_point(at):
		here = rooms.find(rooms[here].before)
		_show_rooms()                  # tornando indietro la stanza di prima ridà il suo pavimento
		_greet()
	var next := _ahead(at)
	while next > 0:
		here = next
		_enter_room()
		next = _ahead(at)
	if depths and _player.global_position.distance_squared_to(_down) < 1.2:
		depths.finish_floor()
	if not _left:
		for point in _exits:
			if _player.global_position.distance_squared_to(point) < 0.8:
				_left = true
				_leave()
	_hint_door()


## La stanza in cui si è appena entrati da quella in cui si era (0 = nessuna).
func _ahead(at: Vector2) -> int:
	for i in rooms.size():
		if rooms[i].before == rooms[here] and rooms[i].region.grow(-0.4).has_point(at):
			return i
	return 0


func _process(delta: float) -> void:
	_stray -= delta
	if _stray <= 0.0:
		_stray = 1.5
		_call_back_strays()
	_relight -= delta
	if _player == null or _relight > 0.0:
		return
	_relight = 0.12
	_show_rooms()                      # quella dietro si spegne allontanandosi, si riaccende tornando
	_breathe()


## L'aria di fuori si sente solo vicino a una porta da cui si vede il giorno: così si capisce da dove viene.
func _breathe() -> void:
	var far := INF
	for door in _exits:
		if door == _exits[0] or rooms[-1].day and rooms[-1].day.visible:
			far = minf(far, BarrowTrap.flat(_player.global_position, door))
	if far > AIR_FROM.y:
		_air.stop()
		return
	Keeper.slide(-34.0 * smoothstep(AIR_FROM.x, AIR_FROM.y, far), _air)
	if not _air.playing:
		_air.play(randf() * OUTSIDE.get_length())


## Chi finisce oltre i muri (spinto, o girando attorno a un ostacolo) non si può raggiungere, e la porta resterebbe sbarrata per
## sempre: torna al suo posto.
func _call_back_strays() -> void:
	for room in rooms:
		if not room.present:
			continue
		for enemy in room.enemies:
			if is_instance_valid(enemy) and enemy.is_in_group(Targeting.GROUP) and enemy.is_physics_processing() \
					and not rooms.any(func(other: BarrowRoom) -> bool: return other.visible and other.holds(enemy.global_position)):
				enemy.global_position = enemy.home


func _enter_room() -> void:
	_show_rooms()
	_know(here)
	plan_changed.emit()
	if rooms[here] == hall and is_instance_valid(hall.king) and Health.of(hall.king).is_alive():   # caduto e sparito: si rientra liberi
		_shut_behind()


## Una grata cade alle spalle di chi entra nell'ultima sala: da lì si esce solo a cose finite.
func _shut_behind() -> void:
	if _grate == null:
		var before := rooms[here].before
		_grate = BarrowGate.new()
		before.add_child(_grate)
		_grate.position = before.at(before.exit_cell) + Vector3(0.0, 0.0, 0.1 if before.ring_door else -0.5)   # oltre i battenti aperti
		_grate.open(true)
	_grate.close()


## Si vedono (e vivono) la stanza in cui si è, quella da cui si viene e quelle dopo, se la porta è aperta e sono abbastanza vicine da entrare
## nell'inquadratura. Attorno alla sala di mezzo si vede anche una stanza già vista di là dal vuoto, ma ferma. Le altre per il giocatore non ci
## sono (BarrowRoom.set_awake).
func _show_rooms() -> void:
	var at := rooms[here]
	for i in rooms.size():
		var room := rooms[i]
		var ahead := room.before == at
		var joined := ahead and _way_seen(i - 1) or at.before == room and _way_seen(here - 1)
		var on := room == at or (joined or hub != null and _known.has(room)) and _in_sight(room)
		if room.visible != on:
			room.visible = on
		room.set_awake(on and (room == at or joined and (not ahead or _way_open(i - 1))))


func _in_sight(room: BarrowRoom) -> bool:
	if _player == null:
		return true
	var more := FAR_BACK if room.visible else 0.0
	var at := Vector2(_player.global_position.x, _player.global_position.z)
	if _light.bakes[room].area.grow_individual(FAR_SIDE + more, FAR_SOUTH + more, FAR_SIDE + more, FAR_NORTH + more).has_point(at):
		return true
	return room.returning > 0 or (hub != null or room == rooms[here].before) and room.roused()      # chi insegue non sparisce con la sua stanza


## La porta che dà in `rooms[i + 1]` si sta aprendo: compare la stanza, buia, e i fuochi prendono dal più vicino al più lontano.
func _reveal(i: int, door: Node3D) -> void:
	if door is BarrowDoor:
		var room: BarrowRoom = door.get_parent()
		room.unveil(Vector2i((Vector2(door.position.x, door.position.z - 1.0) / BarrowRoom.CELL).round()))
	_know(i + 1)
	if i + 1 < rooms.size():
		_show_rooms()
		rooms[i + 1].light_up_from(door.global_position, REVEAL)
	plan_changed.emit()


## La stanza `i` si è vista. Di là dalle porte ancora chiuse c'è solo nebbia (BarrowRift): si apre anche il fondo dell'ultima, e si vede tutto.
func _know(i: int) -> void:
	_ended = _ended or i >= rooms.size()
	var last := rooms[-1]
	var room := rooms[mini(i, rooms.size() - 1)]
	while room:
		_known[room] = true
		room = room.before
	var unseen: Array[Rect2] = []
	for other in rooms:
		if not _known.has(other) and _known.has(other.before):
			unseen.append(other.region if other.loops else other.region.grow_individual(BLEND, 0.0, BLEND, 0.0))
	if _known.has(last) and not _ended:
		unseen.append(Rect2(last.region.position.x, last.to_global(last.far_end()).z - VAST, last.region.size.x, VAST))
	BarrowRift.shut(unseen)


## Porta aperta: di là ci si muove, ma chi aspettava lascia il tempo di guardare.
func _step_through(i: int) -> void:
	_show_rooms()
	if i + 1 < rooms.size():
		for enemy in rooms[i + 1].enemies:
			if is_instance_valid(enemy) and enemy.is_in_group(Targeting.GROUP):
				enemy.hold(GRACE)


## In fondo alla scala: le altre stanze cambiano a ogni discesa.
func sack_spot() -> Vector3:
	return rooms[0].to_global(Vector3(0.0, 0.0, -2.0))


## Pavimento delle stanze viste finora (minimappa).
func floor_plan() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for room in rooms:
		if _known.has(room):
			out.append_array(room.floor_plan())
	return out


## Quanto si è vicini al re, da 0 (appena scesi) a 1 (alla sua porta): la strada fatta, o i segni trovati (BarrowOmen).
func closeness() -> float:
	return NEARER[ring_door.known.count(true)] if hub else rooms[here].deep


## La porta verso il re, dalla stanza in cui si è (null = si è in un'ala, o già da lui).
func door_ahead() -> Node3D:
	if hub:
		return ring_door if rooms[here] == hub else null
	return doors[here] if here < doors.size() else null


## Letta la lastra di un'ala: il suo anello si sblocca, e al ritorno nella sala qualcosa si muove. In fondo a un corridoio si muove subito: chi
## ci dorme ancora si alza, e la strada del ritorno è fra le trappole.
func _learn(ring: int, wing: Wing) -> void:
	ring_door.learn(ring)
	wing.learned = true
	if wing.rooms[-1].corridor:
		_call_room(wing.rooms[-1])


## Tornati nella sala con un segno in più: prende il braciere di quell'ala, e chi le aveva giurato si alza.
func _greet() -> void:
	if rooms[here] != hub:
		return
	for wing in _wings:
		if wing.learned and not wing.greeted:
			wing.greeted = true
			hub.light_flame(wing.fire, WING_FIRE)
			_call_all(wing.sworn)


## Chi in questa stanza dorme ancora si alza: hanno ferito il suo capo, aperto il baule che custodiva, letto la lastra in fondo al corridoio.
func _call_room(room: BarrowRoom) -> void:
	_call_all(room.enemies.filter(func(e: Variant) -> bool: return is_instance_valid(e) and e.has_node(^"Sleeper")) \
			.map(func(e: Node3D) -> Node: return e.get_node(^"Sleeper")))


## Un sarcofago che si apre, una giara in pezzi: chi dorme più vicino l'ha sentito.
func _call_near(room: BarrowRoom, from: Node3D) -> void:
	var away := func(e: Node3D) -> float: return BarrowTrap.flat(e.global_position, from.global_position)
	var near := room.enemies.filter(func(e: Variant) -> bool: return is_instance_valid(e) and e.has_node(^"Sleeper") and away.call(e) < NOISE)
	near.sort_custom(func(a: Node3D, b: Node3D) -> bool: return away.call(a) < away.call(b))
	_call_all(near.slice(0, ROUSED).map(func(e: Node3D) -> Node: return e.get_node(^"Sleeper")))


## Uno dopo l'altro.
func _call_all(dead: Array) -> void:
	for n in dead.size():
		get_tree().create_timer(0.7 + 0.5 * n, false).timeout.connect(_call_up.bind(dead[n]))


## Esce dalla nicchia e sa già dov'è il PG. Se l'hanno colpito mentre dormiva è già in piedi, o non c'è più.
func _call_up(sworn: Variant) -> void:
	if not is_instance_valid(sworn) or sworn.awake:
		return
	var enemy: Node3D = sworn.get_parent()
	sworn.wake()
	await sworn.tree_exited
	if is_instance_valid(enemy) and enemy.is_inside_tree():
		enemy.wake(true)


## Nella stanza `i + 1` si passa.
func _way_open(i: int) -> bool:
	return i >= 0 and i < doors.size() and (doors[i].is_open if doors[i] else ring_door.is_open)


## Dalla porta della stanza `i + 1` si vede qualcosa.
func _way_seen(i: int) -> bool:
	return i >= 0 and i < doors.size() and (not doors[i].is_shut if doors[i] else ring_door.is_open)


func _on_enemy_died(room: BarrowRoom, scene: PackedScene, enemy: Node3D) -> void:
	if &"again" in trials and not enemy.has_meta(&"again"):
		_come_back(room, scene, enemy)
		return
	if room.alive() == 0:
		room.cleared.emit()
		_try_unbar(room)


## Prova «Ritorno»: chi cade si rialza una volta sola, con metà vita.
func _come_back(room: BarrowRoom, scene: PackedScene, fallen: Node3D) -> void:
	room.returning += 1
	var where := fallen.position
	await get_tree().create_timer(2.6, false).timeout
	if not is_instance_valid(room):
		return
	room.returning -= 1
	if is_instance_valid(fallen):          # frugato e svuotato nel frattempo: è già sparito da solo
		fallen.queue_free()
	var enemy := _enemy(room, scene, where)
	enemy.set_meta(&"again", true)
	Health.of(enemy).health *= 0.5
	BarrowKit.sound(room, BarrowKit.WAKE, enemy.global_position + Vector3.UP, -2.0)
	BarrowKit.dust(enemy.global_position + Vector3.UP * 0.2, Vector3(0.4, 0.1, 0.4), 16)


## La stanza è finita quando non si muove più niente e l'enigma, se c'è, è risolto: la sbarra si ritira, e in fondo a un'ala spunta la lastra.
## Un corridoio non aspetta nessuno: si passa anche coi morti alle spalle. Aprire e leggere tocca al PG.
func _try_unbar(room: BarrowRoom, quiet := false) -> void:
	var door: BarrowDoor = _bars.get(room)
	var stele: BarrowStele = _steles.get(room)
	if not room.solved or (room.alive() > 0 and not room.corridor) or not (door and door.state == BarrowDoor.State.BARRED or stele and stele.buried):
		return
	if not quiet:
		await get_tree().create_timer(0.7, false).timeout
	if is_instance_valid(door):                # sceso al piano dopo prima che si ritirasse
		door.unbar(quiet)
	if is_instance_valid(stele):
		stele.rise(quiet)


## La prima volta che si arriva davanti a una porta sbarrata, o a quella del re senza i suoi segni, si dice perché.
func _hint_door() -> void:
	if rooms[here] == hub and ring_door.known.has(false) and not _warned.has(-1) \
			and BarrowTrap.flat(ring_door.global_position, _player.global_position) < 3.6:
		_warned[-1] = true
		GameEvents.notice.emit(GATE_ICON, "Tre anelli, tre segni", "Uno in fondo a ogni ala. Dove il braciere è spento c'è ancora da cercare.")
	var door: BarrowDoor = _bars.get(rooms[here])
	if door == null or door.state != BarrowDoor.State.BARRED or _warned.has(here) or BarrowTrap.flat(door.global_position, _player.global_position) > 2.4:
		return
	_warned[here] = true
	GameEvents.notice.emit(GATE_ICON, "La porta è sbarrata", "Si apre quando in questa stanza non si muove più niente." if rooms[here].solved \
			else "I pilastri guardano altrove: i segni giusti sono sui muri.")


func _on_king_rose(king: Node3D) -> void:
	if not king.has_method(&"rise"):       # i re che si annunciano da soli hanno già acceso la loro barra
		GameEvents.boss_started.emit(king)


func _on_king_fell() -> void:
	hall.loot = _without_aside(_king_loot())               # adesso, non montando la sala: l'oggetto unico in arrivo non si perde morendo prima
	if _grate:
		_grate.open()                      # si può tornare indietro a prendere quello che si è lasciato
	if not hall.king.has_method(&"rise"):
		GameEvents.boss_ended.emit(hall.king, true)
	if depths:
		return
	BarrowLog.close_door(data.place)
	Progress.beat_king(place.king, trials.size())


func _king_loot() -> Dictionary:
	var items := {SILVER: _silver(data.silver.x, data.silver.y)}
	items.merge(data.king_loot)
	if data.trophy and not Progress.has_beaten(place.king):
		items[data.trophy] = 1
	if not data.uniques.is_empty() and BarrowLog.unique_due(data.place, _rng.randf(), 0 if depths else trials.size()):
		items[data.uniques[_rng.randi_range(0, data.uniques.size() - 1)]] = 1
	return items


## Argento fra `low` e `high`, di più per ogni braciere di prova acceso.
func _silver(low: int, high: int) -> int:
	if depths:
		return roundi(_rng.randi_range(low, high) * depths.silver_factor())
	return roundi(_rng.randi_range(low, high) * (1.0 + BarrowTrials.SILVER * trials.size()))
