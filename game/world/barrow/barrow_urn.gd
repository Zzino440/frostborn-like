class_name BarrowUrn
extends StaticBody3D
## Urna funeraria: si rompe passandoci contro, rotolandoci sopra o con un colpo. Dentro, ogni tanto, qualcosa di piccolo.

const TOUCH := 0.62

var loot: ItemData                     ## null = vuota
var quantity := 1

var _player: Node3D
var _broken := false
var _model: MeshInstance3D


func setup(kind: int, turn: float) -> void:
	_model = BarrowKit.piece("urn_%d" % kind, BarrowKit.CLAY)
	_model.layers = 2
	_model.rotation.y = turn
	add_child(_model)
	var shape := CollisionShape3D.new()
	var cylinder := CylinderShape3D.new()
	cylinder.radius = 0.22
	cylinder.height = 0.6
	shape.shape = cylinder
	shape.position.y = 0.3
	add_child(shape)
	var health := Health.new()
	health.name = "Health"
	health.max_health = 1.0
	add_child(health)
	health.died.connect(break_open)


func _physics_process(_delta: float) -> void:
	if _player == null:
		_player = get_tree().get_first_node_in_group(&"player")
	elif BarrowTrap.flat(_player.global_position, global_position) < TOUCH:
		break_open()


func break_open() -> void:
	if _broken:
		return
	_broken = true
	set_physics_process(false)
	collision_layer = 0
	_model.queue_free()
	BarrowKit.sound(get_parent(), BarrowKit.SETTLE, global_position, -3.0, randf_range(1.9, 2.3))
	BarrowKit.dust(get_parent(), global_position + Vector3.UP * 0.25, Vector3(0.15, 0.2, 0.15), 8)
	for i in 6:
		var shard := BarrowKit.piece("shard", BarrowKit.CLAY)
		shard.layers = 2
		add_child(shard)
		var angle := randf() * TAU
		shard.position = Vector3(cos(angle) * 0.12, randf_range(0.15, 0.5), sin(angle) * 0.12)
		shard.rotation = Vector3(randf() * TAU, randf() * TAU, 0.0)
		var out := Vector3(cos(angle), 0.0, sin(angle)) * randf_range(0.25, 0.7)
		var tween := shard.create_tween()
		tween.tween_property(shard, ^"position", shard.position * Vector3(1, 0, 1) + out + Vector3.UP * 0.03, randf_range(0.22, 0.4)) \
				.set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		tween.parallel().tween_property(shard, ^"rotation:x", -PI * 0.5, 0.3)
		tween.tween_interval(6.0)
		tween.tween_property(shard, ^"scale", Vector3.ONE * 0.01, 0.4)
	if loot and _player == null:
		_player = get_tree().get_first_node_in_group(&"player")
	if loot and _player:
		_player.gather_item(loot, quantity)
	get_tree().create_timer(7.5, false).timeout.connect(queue_free)
