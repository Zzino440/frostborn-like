class_name RaidWalls
extends Node
## I muri della base durante un assalto (Raid): hanno una vita solo adesso (`BuildPieceData.toughness`), tremano e si piegano
## sotto i colpi, a zero vanno in schegge, e quando l'assalto finisce tornano su da soli. Nel salvataggio non cambia niente:
## un muro caduto è solo nascosto, BasePlot lo ha sempre.
## Sa anche la strada: per ogni casella del recinto la prossima verso il focolare. Un varco, o una porta aperta, vale più di un
## muro; dove tutto è chiuso si passa dal punto più debole. Si rifà a ogni muro che cade e a ogni porta che si apre.

signal fell(piece: Node3D)

const BLOW := 0.5                          ## quota del danno di un colpo che passa al legno (il legno non mette vestiti migliori)
const STEPS: Array[Vector2i] = [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]
const WALL_TOLL := 4.0                     ## quante caselle di giro vale non doverlo abbattere…
const LIFE_TOLL := 0.08                    ## …più queste per ogni punto di vita che gli resta
const THING_TOLL := 30.0                   ## baule, stazione, arredo: non si colpiscono, ci si gira attorno
const TREE_TOLL := 1.5
const LEAN := 0.16                         ## quanto pende un muro quasi a terra (radianti)
const PLAN_FRAMES := 24                    ## ogni quanti passi di fisica chi sta fuori dal recinto sceglie da dove entrare
const HIT_SOUND := preload("res://game/systems/harvest/hit_sound_wood.tres")
const HIT_DEBRIS := preload("res://game/systems/harvest/hit_debris_wood.tres")
const FALL_SOUND := preload("res://game/systems/raid/wall_fall.tres")   ## scricchiola, e a 0,44 s è a terra: con lui (_fall)
const UP_SOUND := preload("res://game/ui/sounds/inv_material_place.tres")
const HIT_FX := preload("res://game/systems/harvest/hit_fx_wood.tscn")
const SPLINTER := Color(0.62, 0.47, 0.31)

var plot: BasePlot

var _life: Dictionary[Node3D, float] = {}          ## pezzi in piedi → vita rimasta
var _fallen: Array[Node3D] = []
var _bolts: Dictionary[Node3D, CollisionShape3D] = {}   ## porte → quello che le tiene chiuse
var _cost: Dictionary[Vector2i, float] = {}
var _next: Dictionary[Vector2i, Vector2i] = {}
var _plans: Dictionary[Node3D, Array] = {}         ## chi marcia da fuori → [passo di fisica, dove entra]
var _tweens: Dictionary[Node3D, Tween] = {}


func _ready() -> void:
	set_physics_process(false)


## Comincia l'assalto: ogni muro prende la sua vita, le porte si sbarrano (si aprono solo al PG).
func rise(on: BasePlot) -> void:
	plot = on
	for edge in plot.walls:
		var node := plot.walls[edge]
		var piece: BuildPieceData = node.get_meta(&"piece")
		_life[node] = piece.toughness
		node.add_to_group(Enemy.SIEGE)
		if piece.passable:
			_bolts[node] = _bolt(node)
	_survey()
	set_physics_process(true)


func is_standing(piece: Node3D) -> bool:
	return _life.has(piece)


func fallen() -> int:
	return _fallen.size()


## Un colpo a un muro, da `from`: trema, pende un po' di più, a zero viene giù.
func hit(piece: Node3D, damage: float, from: Vector3) -> void:
	if not _life.has(piece):
		return
	var most: float = piece.get_meta(&"piece").toughness
	_life[piece] -= damage * BLOW
	var away := (piece.global_position - from) * Vector3(1, 0, 1)
	var side := signf(piece.global_basis.z.dot(away)) if away != Vector3.ZERO else 1.0
	var at := piece.global_position - piece.global_basis.z * side * 0.2 + Vector3.UP * 0.9
	var fx := HIT_FX.instantiate() as Node3D
	fx.transform = Transform3D(Basis.looking_at(-piece.global_basis.z * side), at)
	add_child(fx)
	_sound(HIT_SOUND, at, 0.0)
	if _life[piece] <= 0.0:
		_fall(piece, side)
		return
	_sound(HIT_DEBRIS, at, -8.0)
	var model := piece.get_node(^"Model") as Node3D
	var lean := LEAN * side * (1.0 - _life[piece] / most)
	var tween := _tween(piece)
	model.position = Vector3(randf_range(-0.04, 0.04), 0.0, side * 0.09)
	tween.tween_property(model, ^"position", Vector3.ZERO, 0.22).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(model, ^"rotation:x", lean, 0.12)


## Finito: chi è caduto si rialza, chi pende si raddrizza, gratis.
func restore() -> void:
	set_physics_process(false)
	for door in _bolts:
		_bolts[door].queue_free()
	_bolts.clear()
	for piece in _life:
		piece.remove_from_group(Enemy.SIEGE)
		var model := piece.get_node(^"Model") as Node3D
		if model.rotation.x != 0.0:
			_tween(piece).tween_property(model, ^"rotation:x", 0.0, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var wait := 0.0
	for piece in _fallen:
		_stand_up(piece, wait)
		wait += 0.18
	_life.clear()
	_fallen.clear()
	_plans.clear()


## Il prossimo punto verso il focolare per chi sta lì (Enemy.march_to).
func road(who: Node3D) -> Vector3:
	var at := who.global_position
	var cell := plot.cell_at(at)
	if cell == plot.hearth_cell:
		return plot.hearth.global_position
	if not _next.has(cell):
		return _way_in(who)
	var to := _next[cell]
	var aim := plot.cell_transform(to).origin
	var edge := _edge(cell, to)
	if plot.walls.has(edge) and plot.walls[edge].get_meta(&"piece").passable:   # il varco è stretto: prima ci si mette davanti
		var gap := plot.edge_transform(edge).origin
		var ahead := Vector3(to.x - cell.x, 0, to.y - cell.y)
		var off := (at - gap) * Vector3(1, 0, 1)
		if absf(off.dot(ahead.cross(Vector3.UP))) > 0.3:
			return gap - ahead * 0.75
	return aim


func _physics_process(_delta: float) -> void:
	var moved := false
	for door in _bolts:
		var bolt := _bolts[door]
		var free: bool = door.is_open() or not _life.has(door)
		if bolt.disabled != free:
			bolt.set_deferred(&"disabled", free)
			moved = true
	if moved:
		_survey()


# --- cadere e rialzarsi ---------------------------------------------------

func _fall(piece: Node3D, side: float) -> void:
	_life.erase(piece)
	_fallen.append(piece)
	piece.remove_from_group(Enemy.SIEGE)
	for shape: CollisionShape3D in piece.find_children("Shape*", "CollisionShape3D", false, false):
		shape.set_deferred(&"disabled", true)
	var at := piece.global_position + Vector3.UP * 0.7
	_sound(FALL_SOUND, at, -6.0)
	Burst.spawn(self, at, {count = 26, color = SPLINTER, size = 0.16, speed = 4.2, seconds = 0.8, fall = -9.0, radius = 0.7, drag = 0.6})
	Burst.spawn(self, at + Vector3.DOWN * 0.4, {count = 12, color = Color(0.55, 0.51, 0.45, 0.55), size = 0.9, speed = 1.3, seconds = 0.9, fall = 0.2, radius = 0.8})
	var model := piece.get_node(^"Model") as Node3D
	var tween := _tween(piece)
	tween.tween_property(model, ^"rotation:x", side * PI * 0.47, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(model, ^"position:y", -0.6, 0.5).set_delay(0.5)
	tween.tween_callback(model.hide)
	_survey()
	fell.emit(piece)


func _stand_up(piece: Node3D, wait: float) -> void:
	var model := piece.get_node(^"Model") as Node3D
	var tween := _tween(piece)
	tween.tween_interval(wait)
	tween.tween_callback(func() -> void:
		model.rotation.x = 0.0
		model.position = Vector3.DOWN * 1.7
		model.show()
		_sound(UP_SOUND, piece.global_position, -4.0))
	tween.tween_property(model, ^"position", Vector3.ZERO, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	while _player_on(piece):               # sotto i piedi del PG aspetta che si sposti
		await get_tree().create_timer(0.3, false).timeout
		if not is_instance_valid(piece) or not is_inside_tree():
			return
	for shape: CollisionShape3D in piece.find_children("Shape*", "CollisionShape3D", false, false):
		shape.set_deferred(&"disabled", false)


func _player_on(piece: Node3D) -> bool:
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	if not player:
		return false
	var off := piece.to_local(player.global_position)
	return absf(off.x) < 1.5 and absf(off.z) < 0.6


## Sbarra nel varco della porta: come i muri, ferma chi marcia finché non viene giù; davanti al PG si apre.
func _bolt(door: Node3D) -> CollisionShape3D:
	var box := BoxShape3D.new()
	box.size = Vector3(1.0, 1.46, 0.2)
	var bolt := CollisionShape3D.new()
	bolt.shape = box
	bolt.position = Vector3.UP * 0.73
	bolt.disabled = door.is_open()
	door.add_child(bolt)
	return bolt


func _tween(piece: Node3D) -> Tween:
	if _tweens.get(piece):
		_tweens[piece].kill()
	_tweens[piece] = create_tween()
	return _tweens[piece]


func _sound(stream: AudioStream, at: Vector3, volume_db: float) -> void:
	var p := AudioStreamPlayer3D.new()
	p.stream = stream
	p.bus = &"SFX"
	p.volume_db = volume_db
	p.unit_size = 7.0
	p.finished.connect(p.queue_free)
	add_child(p)
	p.global_position = at
	p.play()


# --- la strada ------------------------------------------------------------

## Dal focolare in fuori, casella per casella, quanto costa arrivarci; un giro di caselle in più attorno al recinto.
func _survey() -> void:
	_cost = {plot.hearth_cell: 0.0}
	_next.clear()
	_plans.clear()
	var todo: Array[Vector2i] = [plot.hearth_cell]
	while not todo.is_empty():
		var here: Vector2i = todo.pop_front()
		for step in STEPS:
			var from := here + step
			if from.x < -1 or from.y < -1 or from.x > plot.cells or from.y > plot.cells:
				continue
			var cost := _cost[here] + 1.0 + _toll(from, here)
			if cost < _cost.get(from, INF) - 0.001:
				_cost[from] = cost
				_next[from] = here
				todo.append(from)


func _toll(from: Vector2i, to: Vector2i) -> float:
	var toll := 0.0
	var wall: Node3D = plot.walls.get(_edge(from, to))
	if wall and _life.has(wall) and not (_bolts.has(wall) and _bolts[wall].disabled):
		toll += WALL_TOLL + _life[wall] * LIFE_TOLL
	var on: Variant = plot.object_on(to)
	if on != null and not plot.node_at(on).get_meta(&"piece").passable:
		toll += THING_TOLL
	var map := plot.get_parent() as GameMap
	if map and plot.in_plot(to) and map.obstacle(plot.footprint(to)):
		toll += TREE_TOLL
	return toll


## Il bordo tra due caselle vicine.
static func _edge(a: Vector2i, b: Vector2i) -> Vector3i:
	if a.x == b.x:
		return Vector3i(a.x, maxi(a.y, b.y), BasePlot.EDGE_N)
	return Vector3i(maxi(a.x, b.x), a.y, BasePlot.EDGE_W)


## Da fuori: la casella del giro esterno da cui la strada intera è più corta.
func _way_in(who: Node3D) -> Vector3:
	var now := Engine.get_physics_frames()
	var plan: Array = _plans.get(who, [])
	if not plan.is_empty() and now - plan[0] < PLAN_FRAMES:
		return plan[1]
	var at := who.global_position
	var best := INF
	var out := plot.hearth.global_position
	for cell in _cost:
		if plot.in_plot(cell):
			continue
		var door := plot.cell_transform(cell).origin
		var cost: float = at.distance_to(door) / BasePlot.CELL + _cost[cell]
		if cost < best:
			best = cost
			out = door
	_plans[who] = [now, out]
	return out
