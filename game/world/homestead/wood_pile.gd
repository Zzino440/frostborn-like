class_name WoodPile
extends MultiMeshInstance3D
## La catasta del taglialegna: un tronchetto per ogni legno pronto, dal basso in alto. Quella del capanno mostra i primi, quella
## della tettoia quelli oltre `first` (docs/gameplay.md → «La casa che lavora»). Un MultiMesh: tutta la catasta costa due draw call.
## Il conto è del capanno (Woodcutter), che la tettoia cerca nel recinto (il primo, se sono due) e può essere costruito dopo di lei.

const LOG := preload("res://assets/environment/buildings/homestead/build_firewood_log_model_v01.glb")
const WIDE := 0.226                ## da un tronco al suo vicino
const HIGH := 0.199                ## da una fila all'altra

@export var first := 0             ## legni del capanno che stanno da un'altra parte
@export var rows: Array[int] = [5, 5, 5, 5]   ## legni per fila, dal basso

var _hut: Woodcutter


func _ready() -> void:
	var body := get_parent().get_parent() as CollisionObject3D
	multimesh = _stacked()
	multimesh.visible_instance_count = 0
	if body.collision_layer == 0:   # il fantasma della Costruzione
		return
	if body is Woodcutter:
		_watch(body)
	elif body.get_parent() is BasePlot:
		(body.get_parent() as BasePlot).changed.connect(_find_hut, CONNECT_DEFERRED)
		_find_hut.call_deferred()


func _find_hut() -> void:
	if not is_instance_valid(_hut) or _hut.is_queued_for_deletion():
		_watch(get_node(^"/root/Homestead").hut())   # non per nome: le prove caricano questa classe prima degli autoload


func _watch(hut: Woodcutter) -> void:
	_hut = hut
	if hut:
		hut.changed.connect(_show)
	_show()


func _show() -> void:
	multimesh.visible_instance_count = clampi(_hut.stock() - first, 0, multimesh.instance_count) if is_instance_valid(_hut) else 0


## Le file si incastrano di mezzo tronco; ognuno è un po' avanti o indietro, girato e di un altro tono, sempre allo stesso modo.
func _stacked() -> MultiMesh:
	var out := MultiMesh.new()
	out.transform_format = MultiMesh.TRANSFORM_3D
	out.use_colors = true
	var model := LOG.instantiate()
	out.mesh = (model.get_child(0) as MeshInstance3D).mesh
	model.free()
	out.instance_count = rows.reduce(func(sum: int, row: int) -> int: return sum + row, 0)
	var dice := RandomNumberGenerator.new()
	dice.seed = 5
	var i := 0
	for row in rows.size():
		var shift := WIDE * 0.25 * (1 if row % 2 else -1) if row > 0 and rows[row] == rows[row - 1] or row == 0 and rows.size() > 1 and rows[1] == rows[0] else 0.0
		for k in rows[row]:
			var at := Vector3((k - (rows[row] - 1) * 0.5) * WIDE + shift, row * HIGH, dice.randf_range(-0.035, 0.035))
			var turn := Basis(Vector3.UP, dice.randf_range(-0.05, 0.05)) * Basis(Vector3.BACK, dice.randf() * TAU)
			out.set_instance_transform(i, Transform3D(turn.scaled(Vector3.ONE * dice.randf_range(0.93, 1.04)), at))
			var tone := dice.randf_range(0.82, 1.0)
			out.set_instance_color(i, Color(tone, tone * dice.randf_range(0.93, 1.0), tone * dice.randf_range(0.85, 1.0)))
			i += 1
	return out
