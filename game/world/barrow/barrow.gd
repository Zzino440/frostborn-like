class_name Barrow
extends GameMap
## Un tumulo (docs/dungeon.md): la scala che scende, tre o quattro stanze pescate dal mazzo e mai uguali fra loro, la porta ad
## anelli, la sala del re e la luce in fondo. Le stanze stanno in fila verso nord; quella dopo si vede (e vive) solo quando la
## grata si apre. Tutto viene da `seed_value`: lo stesso numero rifà la stessa discesa. La discesa non si salva.

signal plan_changed                    ## una stanza nuova vista: la minimappa la aggiunge

const ENTRANCE := preload("res://game/world/barrow/rooms/room_entrance.tscn")
const ANTECHAMBER := preload("res://game/world/barrow/rooms/room_antechamber.tscn")
const CHEST := preload("res://game/world/ruins/ruin_chest.tscn")
const GATE_ICON := preload("res://assets/third_party/game_icons/dungeon_gate.svg")
const SILVER := preload("res://data/items/resources/res_silver_barrow.tres")
const LAMP_RANGE := 6.5

static var next_seed := 0              ## prove e ricostruzioni: 0 = a caso

@export var data: BarrowData

var seed_value := 0
var rooms: Array[BarrowRoom] = []
var gates: Array[BarrowGate] = []      ## uscita di ogni stanza (null = senza grata)
var hall: BarrowHall
var ring_door: RingDoor
var here := 0                          ## stanza in cui sta il PG
var place: PlaceData
var depths: BarrowDepths               ## tumulo senza fondo: chi tiene il conto dei piani (null = discesa normale)
var trials: Array[StringName] = []     ## prove accese davanti alla porta (BarrowTrials): valgono per questa discesa

var _rng := RandomNumberGenerator.new()
var _player: Node3D
var _lamps: Array[OmniLight3D] = []    ## due luci vere, solo per chi cammina: seguono i fuochi più vicini
var _relight := 0.0
var _stray := 1.5
var _left := false
var _seen := 0                         ## la stanza più avanti in cui si è stati
var _warned: Dictionary[int, bool] = {}
var _exits: Array[Vector3] = []        ## punti da cui si esce (mondo)
var _down := Vector3.INF               ## tumulo senza fondo: la scala per il piano sotto


func _ready() -> void:
	super()
	$Ambience.get_node(^"Wind/WindParticles").visible = false        # sotto terra niente aghi di pino
	seed_value = next_seed if next_seed else randi()
	next_seed = 0
	_rng.seed = seed_value
	_prepare()
	for i in 2:
		var lamp := BarrowKit.lamp(LAMP_RANGE)
		add_child(lamp)
		_lamps.append(lamp)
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
	if depths:
		depths.bind(player)
	elif not trials.is_empty():
		var rules := trials.map(func(id: StringName) -> String: return BarrowTrials.ALL[id][1])
		GameEvents.announced.emit(place.title, " · ".join(rules))
	_ready_for(player)


## Chi sta scendendo (BarrowDepths).
func visitor() -> Node3D:
	return _player


func _ready_for(player: Node3D) -> void:
	player.fasting = &"fast" in trials
	for room in rooms:
		for trap in room.find_children("*", "BarrowTrap", true, false):
			trap.player = player


## Tumulo senza fondo: via il piano appena fatto, sotto ce n'è un altro.
func rebuild() -> void:
	var old := get_node(^"Rooms")
	remove_child(old)
	old.queue_free()
	rooms.clear()
	gates.clear()
	_warned.clear()
	hall = null
	ring_door = null
	here = 0
	_seen = 0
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


## «Torna» dalla mappa del mondo: di nuovo in cima alla scala da cui era uscito, a un passo dall'uscita.
func enter_from_edge(player: Node3D) -> void:
	var nearest := _exits[0]
	for point in _exits:
		if point.distance_squared_to(player.global_position) < nearest.distance_squared_to(player.global_position):
			nearest = point
	player.global_position = nearest + (Vector3(0.0, 0.1, -1.4) if nearest == _exits[0] else Vector3(0.0, 0.1, 1.4))
	_left = false
	if depths:
		depths.came_back()


func _exit_tree() -> void:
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
	for lamp in _lamps:
		lamp.light_color = BarrowKit.fire.lerp(Color.WHITE, 0.2)
	var at := Vector3.ZERO
	for scene in _pick_rooms():
		var room: BarrowRoom = scene.instantiate()
		holder.add_child(room)
		room.position = at
		room.build(_rng.randi(), _rng.randf() < 0.5)
		rooms.append(room)
		at += room.at(room.exit_cell) + Vector3(0.0, 0.0, -BarrowRoom.CELL)
	spawn_point.position = Vector3(0.0, BarrowRoom.LANDING, 6.1)
	_exits = [to_global(Vector3(0.0, BarrowRoom.LANDING, 7.5))]
	_build_end(holder, at)


## Le stanze di questa discesa, dall'ingresso all'anticamera, mai due uguali.
func _pick_rooms() -> Array[PackedScene]:
	var deck := data.deck.duplicate()
	var picked: Array[PackedScene] = [ENTRANCE]
	for i in mini(_rng.randi_range(2, 3) if depths else data.rooms, deck.size()):
		picked.append(deck.pop_at(_rng.randi_range(0, deck.size() - 1)))
	if depths == null:
		picked.append(ANTECHAMBER)
	return picked


## In fondo, da `at` in poi: la sala del re, o la scala per il piano sotto. Poi le stanze si riempiono.
func _build_end(holder: Node3D, at: Vector3) -> void:
	if depths and not depths.is_king_floor():
		for i in rooms.size():
			_fill(i)
		rooms[-1].add_descent()
		_down = rooms[-1].to_global(rooms[-1].at(rooms[-1].exit_cell))
		return
	hall = BarrowHall.new()
	holder.add_child(hall)
	hall.position = at
	hall.build(_rng.randi())
	rooms.append(hall)
	for i in rooms.size() - 1:
		_fill(i)
	_fill_hall()
	if depths:
		_down = hall.to_global(hall.way_out)
	else:
		_exits.append(hall.to_global(hall.way_out))


## Riempie una stanza dai segnaposti della sua pianta.
func _fill(i: int) -> void:
	var room := rooms[i]
	for cell: Vector2i in _graves(room):
		_sleeper(room, cell)
	for cell: Vector2i in _some(room.spot("g")):
		_enemy(room, data.guards[_rng.randi_range(0, data.guards.size() - 1)], room.at(cell))
	for cell: Vector2i in room.spot("a"):
		_enemy(room, data.archer, room.at(cell))
	for cell: Vector2i in room.spot("w"):
		_enemy(room, data.champion, room.at(cell))
	for cell: Vector2i in room.spot("C"):
		_chest(room, room.at(cell))
	for cell: Vector2i in room.spot("$"):
		var hidden := _chest(room, room.at(cell))
		hidden.visible = false                 # nemmeno sulla minimappa, finché il muro è in piedi
		room.secret.found.connect(hidden.show)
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
	if room.ring_door:
		ring_door = RingDoor.new()
		ring_door.setup(_rng)
		room.add_child(ring_door)
		ring_door.position = room.at(room.exit_cell) + Vector3(0.0, 0.0, 1.0)
		ring_door.opened.connect(_show_rooms)
		gates.append(null)
	elif room.corridor:
		gates.append(null)
	else:
		var gate := BarrowGate.new()
		room.add_child(gate)
		gate.position = room.at(room.exit_cell) + Vector3(0.0, 0.0, 0.35)
		gates.append(gate)
		if not room.spot("1").is_empty():
			_riddle(room, i)
		elif room.enemies.is_empty():
			gate.open(true)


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
	if ring_door:
		_place_slabs()
	var king := (depths.king() if depths else data).king.instantiate()
	_toughen(king, 1.0)                        # il re ha già i numeri del suo anello (data/enemies/enemy_king_*.tres)
	hall.add_child(king)
	king.position = BarrowHall.COFFIN
	king.visible = false
	king.remove_from_group(Targeting.GROUP)
	king.process_mode = Node.PROCESS_MODE_DISABLED
	hall.king = king
	hall.enemies.append(king)
	for song in Progress.all_songs() if depths == null else []:
		if song.place == data.place and not Progress.knows(song.id):
			hall.song = song
	hall.king_rose.connect(_on_king_rose)
	hall.king_fell.connect(_on_king_fell)


## Tre lastre coi segni della porta ad anelli, in tre stanze diverse (le più lontane dall'ingresso se sono di più).
func _place_slabs() -> void:
	var where: Array[BarrowRoom] = []
	for room in rooms:
		if not room.spot("t").is_empty():
			where.append(room)
	for ring in 3:
		var room := where[(where.size() - 3 + ring) % where.size()] if where.size() >= 3 else where[ring % where.size()]
		var cells := room.spot("t")
		var stele := BarrowStele.new()
		stele.ring = ring
		stele.shown = ring_door.answer[ring]
		room.add_child(stele)
		stele.position = room.at(cells[ring % cells.size()] if where.size() < 3 else cells[0])
		stele.read.connect(func(which: int) -> void: ring_door.known[which] = true)


func _enemy(room: BarrowRoom, scene: PackedScene, where: Vector3) -> Node3D:
	if scene == null:
		return null
	var enemy := scene.instantiate() as Node3D
	_toughen(enemy)
	room.add_child(enemy)
	enemy.position = where
	enemy.home = enemy.global_position
	enemy.rotation.y = _rng.randf() * TAU
	room.enemies.append(enemy)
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


func _sleeper(room: BarrowRoom, cell: Vector2i) -> void:
	if data.sleepers.is_empty():
		return
	var side := Vector2i.ZERO
	for way: Vector2i in [BarrowRoom.SOUTH, BarrowRoom.EAST, BarrowRoom.WEST]:
		# Mai verso l'uscita (si sveglierebbe oltre la grata) né nella stanza nascosta: lì nessuno lo trova e la grata resta chiusa.
		if not room.is_solid(cell + way) and cell + way != room.exit_cell and not room.cells[cell + way] in BarrowRoom.HIDDEN:
			side = way
			break
	var out := Vector3(side.x, 0.0, side.y)
	var enemy := _enemy(room, data.sleepers[_rng.randi_range(0, data.sleepers.size() - 1)], room.at(cell) + out * 0.62)
	enemy.rotation.y = atan2(out.x, out.z)
	var sleeper := BarrowSleeper.new()
	sleeper.name = "Sleeper"
	sleeper.out = out
	enemy.add_child(sleeper)
	sleeper.woke.connect(_rouse.bind(room))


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
			if sleeper and not sleeper.awake and (next == null or enemy.global_position.distance_squared_to(_player.global_position) \
					< next.get_parent().global_position.distance_squared_to(_player.global_position)):
				next = sleeper
		if next == null:
			return
		if room.alive() - _asleep(room) < data.awake:
			next.wake()


func _asleep(room: BarrowRoom) -> int:
	return room.enemies.filter(func(e: Variant) -> bool:
		return is_instance_valid(e) and e.has_node(^"Sleeper") and not e.get_node(^"Sleeper").awake).size()


func _chest(room: BarrowRoom, where: Vector3) -> Node3D:
	var chest: Node3D = CHEST.instantiate()
	room.add_child(chest)
	chest.position = where
	var items := {}
	var silver := _silver(data.side_silver.x, data.side_silver.y)
	if silver > 0:
		items[SILVER] = silver
	items[preload("res://data/items/consumables/con_bandage_base.tres")] = 1
	var side := data.side_loot.keys()
	if not side.is_empty():
		var item: ItemData = side[_rng.randi_range(0, side.size() - 1)]
		items[item] = data.side_loot[item]
	chest.fill(items)
	var lamp := BarrowKit.piece("urn_2", BarrowKit.CLAY)      # un lume accanto: il bottino si vede da lontano
	lamp.layers = 2
	room.add_child(lamp)
	lamp.position = where + Vector3(0.95, 0.0, 0.1)
	lamp.scale = Vector3.ONE * 0.8
	room.add_torch(where + Vector3(0.95, 0.42, 0.14), 1.3, Vector2(0.36, 0.62))
	return chest


func _urns(room: BarrowRoom, where: Vector3) -> void:
	for i in _rng.randi_range(2, 3):
		var urn := BarrowUrn.new()
		room.add_child(urn)
		var angle := TAU * i / 3.0 + _rng.randf()
		urn.position = where + Vector3(cos(angle), 0.0, sin(angle)) * _rng.randf_range(0.36, 0.55)
		urn.setup(_rng.randi_range(0, 2), _rng.randf() * TAU)
		var roll := _rng.randf()
		if roll < 0.16:
			urn.loot = SILVER
		elif roll < 0.42:
			urn.loot = preload("res://data/items/resources/res_bone_base.tres")
		elif roll < 0.55:
			urn.loot = preload("res://data/items/resources/res_cloth_base.tres")
		elif roll < 0.75:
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
	var wall := room.at(from) + Vector3(way, 0.0, 0.0)
	var length := 0.0
	var probe := from + Vector2i(way, 0)
	while not room.is_solid(probe):
		length += BarrowRoom.CELL
		probe.x += way
	trap.length = length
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
func _riddle(room: BarrowRoom, i: int) -> void:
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
			if gates[i].is_open or range(3).any(func(n: int) -> bool: return stones[n].shown != wanted[n]):
				return
			for n in 3:
				stones[n].lock()
				BarrowKit.glow(marks[n], 1.4)
			_open_gate(i))


func _slab_sign(room: BarrowRoom, cell: Vector2i, texture: Texture2D) -> MeshInstance3D:
	for way: Vector2i in [BarrowRoom.SOUTH, BarrowRoom.EAST, BarrowRoom.WEST]:
		if not room.is_solid(cell + way):
			var out := Vector3(way.x, 0.0, way.y)
			var mark := BarrowKit.carving(texture, Vector2(0.95, 0.95))
			room.add_child(mark)
			mark.position = room.at(cell) + out * 1.16 + Vector3.UP * 1.36
			mark.rotation.y = atan2(out.x, out.z)
			mark.set_instance_shader_parameter(&"glow", Color(BarrowKit.fire, 0.35))
			mark.set_instance_shader_parameter(&"light", 0.9)
			return mark
	return null


# --- la discesa -----------------------------------------------------------------------------------------------------------------

func _physics_process(_delta: float) -> void:
	if _player == null or not _player.can_process():
		return
	var z := _player.global_position.z
	while here + 1 < rooms.size() and z < rooms[here + 1].global_position.z + 0.6:
		here += 1
		_enter_room()
	while here > 0 and z > rooms[here].global_position.z + 1.4:
		here -= 1
		_show_rooms()                  # tornando indietro la stanza di prima ridà il suo pavimento
	if depths and _player.global_position.distance_squared_to(_down) < 1.2:
		depths.finish_floor()
	if not _left:
		for point in _exits:
			if _player.global_position.distance_squared_to(point) < 0.8:
				_left = true
				exit_reached.emit()
	_hint_gate()


func _process(delta: float) -> void:
	_stray -= delta
	if _stray <= 0.0:
		_stray = 1.5
		_call_back_strays()
	_relight -= delta
	if _player == null or _relight > 0.0:
		return
	_relight = 0.12
	_light_up()


## Chi finisce oltre i muri (spinto, o girando attorno a un ostacolo) non si può raggiungere, e la grata resterebbe chiusa per
## sempre: torna al suo posto.
func _call_back_strays() -> void:
	for i in range(maxi(here - 1, 0), mini(here + 2, rooms.size())):
		for enemy in rooms[i].enemies:
			if is_instance_valid(enemy) and enemy.is_in_group(Targeting.GROUP) and enemy.is_physics_processing() \
					and not rooms.any(func(room: BarrowRoom) -> bool: return room.visible and room.holds(enemy.global_position)):
				enemy.global_position = enemy.home


func _enter_room() -> void:
	_show_rooms()
	_seen = maxi(_seen, here)
	plan_changed.emit()
	if rooms[here] == hall and is_instance_valid(hall.king) and Health.of(hall.king).is_alive():   # caduto e sparito: si rientra liberi
		_shut_behind()


## La grata cade alle spalle di chi entra nell'ultima sala; dove non c'era (porta ad anelli, corridoio) ne scende una nuova.
func _shut_behind() -> void:
	if gates[here - 1]:
		gates[here - 1].close()
		return
	var before := rooms[here - 1]          # nel tumulo senza fondo può essere una stanza senza porta ad anelli
	var gate := BarrowGate.new()
	before.add_child(gate)
	gate.position = before.at(before.exit_cell) + Vector3(0.0, 0.0, 0.1 if before.ring_door else 0.35)
	gate.open(true)
	gate.close()
	gates[here - 1] = gate


## Si vedono (e vivono) la stanza in cui si è, quella prima e quella dopo se la strada è aperta.
func _show_rooms() -> void:
	for i in rooms.size():
		var open := i <= here or (i == here + 1 and _way_open(here))
		var on := open and i >= here - 1
		rooms[i].visible = on
		rooms[i].process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED


## Pavimento delle stanze viste finora (minimappa).
func floor_plan() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for i in _seen + 1:
		out.append_array(rooms[i].floor_plan())
	return out


func _way_open(i: int) -> bool:
	if rooms[i].ring_door:
		return ring_door.is_open
	return gates[i] == null or gates[i].is_open


func _on_enemy_died(room: BarrowRoom, scene: PackedScene, enemy: Node3D) -> void:
	if &"again" in trials and not enemy.has_meta(&"again"):
		_come_back(room, scene, enemy)
		return
	var i := rooms.find(room)
	if room.alive() == 0 and gates[i] and not gates[i].is_open:
		room.cleared.emit()
		_open_gate(i)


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
	BarrowKit.dust(room, enemy.global_position + Vector3.UP * 0.2, Vector3(0.4, 0.1, 0.4), 16)


func _open_gate(i: int) -> void:
	var gate := gates[i]
	await get_tree().create_timer(0.7, false).timeout
	if is_instance_valid(gate):                # sceso al piano dopo prima che si alzasse
		gate.open()
		_show_rooms()


## La prima volta che si arriva davanti a una grata chiusa si dice perché.
func _hint_gate() -> void:
	var gate := gates[here] if here < gates.size() else null
	if gate == null or gate.is_open or _warned.has(here) or BarrowTrap.flat(gate.global_position, _player.global_position) > 2.0:
		return
	_warned[here] = true
	var riddle := not rooms[here].spot("1").is_empty()
	GameEvents.notice.emit(GATE_ICON, "La grata è chiusa", "I pilastri guardano altrove: i segni giusti sono sui muri." if riddle \
			else "Si apre quando in questa stanza non si muove più niente.")


func _on_king_rose(king: Node3D) -> void:
	if not king.has_method(&"rise"):       # i re che si annunciano da soli hanno già acceso la loro barra
		GameEvents.boss_started.emit(king)


func _on_king_fell() -> void:
	hall.loot = _king_loot()               # adesso, non montando la sala: l'oggetto unico in arrivo non si perde morendo prima
	if gates[rooms.size() - 2]:
		_open_gate(rooms.size() - 2)       # si può tornare indietro a prendere quello che si è lasciato
	if not hall.king.has_method(&"rise"):
		GameEvents.boss_ended.emit(hall.king, true)
	if depths:
		return
	BarrowLog.close_door(data.place)
	Progress.beat_king(place.king)


func _king_loot() -> Dictionary:
	var items := {SILVER: _silver(data.silver.x, data.silver.y)}
	items.merge(data.king_loot)
	if data.trophy and not Progress.has_beaten(place.king):
		items[data.trophy] = 1
	if not data.uniques.is_empty() and BarrowLog.unique_due(data.place, _rng.randf()):
		items[data.uniques[_rng.randi_range(0, data.uniques.size() - 1)]] = 1
	return items


## Argento fra `low` e `high`, di più per ogni braciere di prova acceso.
func _silver(low: int, high: int) -> int:
	if depths:
		return roundi(_rng.randi_range(low, high) * depths.silver_factor())
	return roundi(_rng.randi_range(low, high) * (1.0 + BarrowTrials.SILVER * trials.size()))


# --- luce -----------------------------------------------------------------------------------------------------------------------------

## Gli otto fuochi più vicini vanno alla pietra. Delle due luci vere una sta sul PG (la torcia che porta), l'altra sul fuoco più vicino.
func _light_up() -> void:
	var near: Array = []
	var from := _player.global_position + Vector3(0.0, 0.0, -1.5)
	var dim := BarrowTrials.HALF_LIGHT if &"dark" in trials else 1.0
	for i in range(maxi(here - 1, 0), mini(here + 2, rooms.size())):
		var room := rooms[i]
		if not room.visible:
			continue
		for k in room.torches.size():
			if room.powers[k] > 0.01:
				var at := room.to_global(room.torches[k])
				near.append([at.distance_squared_to(from), at, room.powers[k] * dim])
				room.flames[k].visible = at.z < _player.global_position.z + 0.9 or at.y < 1.3
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var torches := PackedVector4Array()
	for k in mini(near.size(), BarrowKit.MAX_TORCHES):
		torches.append(Vector4(near[k][1].x, near[k][1].y, near[k][1].z, near[k][2]))
	BarrowKit.light_stone(torches)
	_lamps[0].global_position = _player.global_position + Vector3(0.0, 2.3, 1.1)
	_lamps[0].light_energy = 0.9
	var lamp := _lamps[1]
	if near.is_empty():
		lamp.light_energy = 0.0
		return
	if lamp.global_position.distance_squared_to(near[0][1]) > 0.5:
		lamp.global_position = near[0][1] + Vector3.UP * 0.4
		lamp.light_energy = 0.0
	lamp.light_energy = lerpf(lamp.light_energy, near[0][2] * 1.3, 0.35)
