class_name FolkCamp
extends Node3D
## Il posto delle persone nella base (docs/folk.md): chi c'è già si trova seduto al fuoco, chi arriva entra a piedi dal prato.
## A ognuna una casella libera del recinto vicino al focolare o alla sua stazione, mai davanti a una stazione o a un baule: ce
## la chiede a BasePlot, e se il giocatore ci costruisce la persona si sposta. Un solo fumetto alla volta.

const TICK := 0.5
const WALK_IN := 9.0                         ## da quanto lontano entra chi arriva (m)
const CLEAR := 0.45                          ## spazio attorno a chi cammina
const HEAR := 11.0                           ## più lontano di così la riga non si leggerebbe
const PATIENCE := 1.2                        ## secondi di calma prima di parlare: prima si guarda la base

@export var plot: BasePlot

var folk: Dictionary[StringName, Person] = {}
var _waiting: Array[Array] = []              ## [persona, riga] da dire appena si vede la base
var _calm := 0.0
var _beside: Dictionary[StringName, Vector2i] = {}   ## accanto a cosa sta ognuno: se cambia (il capanno appena costruito) ci va


func _ready() -> void:
	Folk.arrived.connect(_on_arrived)
	Folk.spoke.connect(func(data: PersonData, text: String) -> void: _waiting.append([data, text]))
	plot.changed.connect(_make_room, CONNECT_DEFERRED)
	var tick := Timer.new()
	tick.wait_time = TICK
	tick.autostart = true
	tick.timeout.connect(_on_tick)
	add_child(tick)
	_fill.call_deferred()                      # dopo i _ready della mappa: alberi e pezzi sono al loro posto


func _fill() -> void:
	for id in Folk.here:
		if not folk.has(id):
			var one := _bring(Folk.person(id))
			one.stand_at(_spot(one.cell), _facing(one.cell))


## Il corpo, con la sua casella; dove metterlo lo decide chi chiama.
func _bring(data: PersonData) -> Person:
	var one := data.scene.instantiate() as Person
	one.data = data
	add_child(one)
	one.ground = _ground
	folk[data.id] = one
	one.cell = find_cell(data, one)
	_beside[data.id] = _anchor(data)
	return one


func _on_arrived(data: PersonData) -> void:
	if folk.has(data.id):
		return
	var one := _bring(data)
	var goal := _spot(one.cell)
	one.global_position = _way_in(goal)
	one.rotation.y = atan2(-(goal - one.global_position).x, -(goal - one.global_position).z)
	one.hide()                                 # finché la base non si vede
	_waiting.push_front([data, Folk.first_words(data)])


## Entra dal lato più sgombro; chiusa da ogni parte compare al suo posto.
func _way_in(goal: Vector3) -> Vector3:
	var turn := randf() * TAU
	for i in 16:
		var from := goal + Vector3.FORWARD.rotated(Vector3.UP, turn + i * TAU / 16.0) * WALK_IN
		if is_open(from, goal):
			from.y = _ground(from)
			return from
	return goal


## Da un punto all'altro in linea retta senza passare attraverso muri, arredi, alberi, il fuoco o un'altra persona.
func is_open(from: Vector3, to: Vector3) -> bool:
	var steps := ceili(from.distance_to(to) / 0.4)
	for i in steps:
		var p := from.lerp(to, i / float(steps))
		var area := Rect2(p.x - CLEAR, p.z - CLEAR, CLEAR * 2.0, CLEAR * 2.0)
		var on := plot.cell_at(p)
		if on == plot.hearth_cell or plot.object_on(on) != null or (_map() and _map().obstacle(area)):
			return false
		if plot.walls.keys().any(func(edge: Vector3i) -> bool: return plot.footprint(edge).intersects(area)):
			return false
	return true


## Il giocatore ha costruito (o tolto) qualcosa: chi non ha più il suo posto, o adesso ha la sua stazione, se ne cerca un altro.
func _make_room() -> void:
	for id in folk:
		var one := folk[id]
		var anchor := _anchor(one.data)
		if _is_free(one.cell, one) and anchor == _beside[id]:
			continue
		_beside[id] = anchor
		one.cell = find_cell(one.data, one)
		var goal := _spot(one.cell)
		if is_open(one.global_position, goal):
			one.walk_to(goal, _facing(one.cell))
		else:
			one.stand_at(goal, _facing(one.cell))


## La casella libera più vicina a quella che preferisce.
func find_cell(data: PersonData, who: Person = null) -> Vector2i:
	var wanted := _anchor(data) + data.place
	var best := wanted
	var best_far := INF
	for x in plot.cells:
		for z in plot.cells:
			var at := Vector2i(x, z)
			var far := Vector2(at - wanted).length() + 0.01 * Vector2(at - plot.hearth_cell).length()
			if far < best_far and _is_free(at, who):
				best = at
				best_far = far
	return best


## Quello accanto a cui vuole stare: il suo pezzo se c'è, altrimenti il focolare.
func _anchor(data: PersonData) -> Vector2i:
	for spot: Vector3i in plot.stations:
		if plot.stations[spot].get_meta(&"piece").id == data.beside:
			return Vector2i(spot.x, spot.y)
	return plot.hearth_cell


## Una casella vuota, senza alberi né rocce, che non sia accanto (a croce) a una stazione, a un baule o al fuoco: lì davanti ci
## va il giocatore, e il pulsante deve offrirgli quelli. Nemmeno davanti a una porta o dove sta un'altra persona.
func _is_free(at: Vector2i, who: Person) -> bool:
	if not plot.in_plot(at) or at == plot.hearth_cell or plot.object_on(at) != null:
		return false
	for side: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		var near := at + side
		var on: Variant = plot.object_on(near)
		if near == plot.hearth_cell or (on != null and LootContainer.of(plot.node_at(on)) != null):
			return false
	for edge: Vector3i in [Vector3i(at.x, at.y, 0), Vector3i(at.x, at.y + 1, 0), Vector3i(at.x, at.y, 1), Vector3i(at.x + 1, at.y, 1)]:
		if plot.walls.has(edge) and plot.walls[edge].get_meta(&"piece").passable:
			return false
	for id in folk:
		if folk[id] != who and Vector2(folk[id].cell - at).length() < 1.5:
			return false
	return _map() == null or _map().obstacle(plot.footprint(at).grow(0.2)) == null


func _spot(cell: Vector2i) -> Vector3:
	var at := plot.cell_transform(cell).origin
	at.y = _ground(at)
	return at


## Verso il fuoco.
func _facing(cell: Vector2i) -> float:
	var way := Vector2(plot.hearth_cell - cell)
	return atan2(-way.x, -way.y)


func _ground(at: Vector3) -> float:
	var on := plot.cell_at(at)
	if plot.floors.has(on):
		return plot.corner().y
	return Ground.height(_map().terrain.data, at) if _map() and _map().terrain else plot.global_position.y


## Quando la base si vede davvero (niente caricamento né pannelli) parla chi ha qualcosa da dire, uno alla volta.
func _on_tick() -> void:
	for one: Person in folk.values():
		one.look_around()
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	var screen := get_tree().current_scene.get_node_or_null(^"LoadingScreen") as CanvasLayer if get_tree().current_scene else null
	if _waiting.is_empty() or not player or get_viewport().disable_3d or (screen and screen.visible):
		_calm = 0.0
		return
	_calm += TICK
	var one: Person = folk.get(_waiting[0][0].id)
	if not one:
		_waiting.pop_front()
		return
	if not one.visible:                        # appena arrivata: entra adesso, e si presenta quando si ferma
		one.show()
		one.walk_to(_spot(one.cell), _facing(one.cell))
	elif not one.is_walking() and _calm >= PATIENCE and one.global_position.distance_to(player.global_position) < HEAR:
		one.say(_waiting.pop_front()[1])
		_calm = -Person.SAY_TIME


func _map() -> GameMap:
	return get_parent() as GameMap
