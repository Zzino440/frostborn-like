extends ResourceNode
## Albero fatto da script (tools/trees/README.md): una scena per specie; forma, specchio e giro li dà il posto in cui sta, sempre gli
## stessi. A ogni colpo la tacca si apre dove batte l'accetta e i rami si scuotono; all'ultimo l'albero cade (felling.gd) e resta un
## ceppo che combacia. docs/gameplay.md → «Abbattere un albero».

const Felling := preload("res://game/systems/harvest/felling.gd")
const TURN := 0.6                      ## la camera non gira mai e l'albero è fatto per quella vista: si gira al più di tanto (radianti)
const BITE_DEG := -55.0                ## il filo dell'accetta arriva dalla sinistra di chi taglia
const WAYS_DEG: Array[float] = [-25.0, 20.0, -65.0, 60.0, -100.0, 95.0]   ## dove cade rispetto a «lontano da chi taglia», dal preferito
const PATH := Vector2(2.2, 1.0)        ## lo spazio che occupa cadendo, largo e alto; lungo quanto è a terra
const AGING := 120.0                   ## secondi in cui il taglio fresco ingrigisce e si copre di nuovo di neve
const SHOWN := Vector3(-0.56, 0.0, 0.83)   ## da che parte guarda il taglio di un ceppo ritrovato dal salvataggio: verso la camera

@export var looks: Array[PackedScene]  ## le forme della specie, un .glb con una mesh sola ciascuna
@export var butt: PackedScene          ## il fondo del tronco che cade
@export var litter_id := 2             ## texture del terreno che la chioma lascia sotto di sé (crown_litter.gd)
@export var litter_far := 2.7          ## …e fin dove, in metri dal tronco
@export var mirrors := true            ## ogni forma vale anche specchiata; no per quelli piegati dal vento, che soffia sempre da lì (e pendono verso +X)
@export var lying := Vector3(3.5, 0.40, 4.6)      ## a terra: metri dal fondo a cui i rami tengono su il tronco, quanto, e quanto è lungo
@export var sheds := {Litter.Kind.NEEDLES: 30, Litter.Kind.SPRIG: 10}   ## quello che vola quando tocca terra; il primo se ne va anche col vento

static var _meshes: Dictionary[PackedScene, Mesh] = {}

var _tree: MeshInstance3D
var _full: int                         ## colpi da intero
var _cut_at := 0.0                     ## da dove si apre la tacca: angolo attorno al tronco, nel verso del modello
var _bitten := false
var _push_way: Vector3
var _push := 0.0                       ## di quanti metri sono spostati i rami, con la loro velocità
var _speed := 0.0


func _ready() -> void:
	super()
	set_process(false)
	_full = hits
	var dice := RandomNumberGenerator.new()
	dice.seed = hash(global_position.snapped(Vector3(0.01, 0.01, 0.01)))
	rotation.y = wrapf(rotation.y, -PI, PI) / PI * TURN
	($Model as Node3D).scale.x = -1.0 if dice.randf() >= 0.5 and mirrors else 1.0
	_tree = $Model.find_children("*", "MeshInstance3D", true, false)[0]
	_tree.mesh = mesh_of(looks[dice.randi() % looks.size()])
	_open_toward(SHOWN)


## I rami tornano a posto oscillando.
func _process(delta: float) -> void:
	for i in 3:                        # a passi corti: regge anche a 20 FPS
		_speed += (-_push * 260.0 - _speed * 9.0) * delta / 3.0
		_push += _speed * delta / 3.0
	var way := _tree.global_basis.inverse() * _push_way
	_tree.set_instance_shader_parameter(&"whip", Vector2(way.x, way.z) * _push)
	if absf(_push) < 0.0005 and absf(_speed) < 0.01:
		set_process(false)


## I rami si scuotono verso `way`: un colpo d'accetta, un albero vicino che cade.
func shake(way: Vector3, force: float) -> void:
	_push_way = way
	_speed += force
	set_process(true)


func restore_hits(left: int) -> void:
	super(left)
	_tree.set_instance_shader_parameter(&"chop", 1.0 - float(hits) / _full)
	_bitten = hits < _full


func _shed() -> void:
	SnowShed.shake(self, 0.22 if hits > 0 else 0.12)   # il resto lo perde quando tocca terra


func _hit_fx(from: Vector3) -> void:
	var bite := _bite_from(from)
	super(global_position + bite)
	if not _bitten:                    # chi poi colpisce da un altro lato continua la stessa tacca
		_bitten = true
		_open_toward(bite)
		_tree.set_instance_shader_parameter(&"chop", 0.0)
	_tree.set_instance_shader_parameter(&"cut_new", 1.0)
	create_tween().tween_property(_tree, "instance_shader_parameters/chop", 1.0 - float(hits) / _full, 0.06)


func _sway_from(from: Vector3) -> void:
	shake(-_bite_from(from), 1.9)


func _fall(from: Vector3) -> void:
	_play(fall_sound, fall_volume_db)
	var brushed: Array[ResourceNode] = []
	var way := _clear_way(_away_from(from), brushed)
	super._hit_fx(global_position + way)   # dall'altra parte il legno si strappa
	var end := MeshInstance3D.new()
	end.mesh = mesh_of(butt)
	var fell := Felling.new()
	fell.name = name + "Falling"
	get_parent().add_child(fell)
	fell.add_child(end)
	_tree.reparent(fell)
	fell.girth = hit_radius
	fell.lying = lying
	fell.sheds = sheds
	fell.leans = not mirrors
	fell.start(_tree, end, _cut_at, way, brushed)


## Il ceppo sta girato come l'albero e col taglio dalla stessa parte; appena tagliato è chiaro e senza neve.
func _place_stump(s: Node3D) -> void:
	super(s)
	(s.get_node(^"Model") as Node3D).scale.x = ($Model as Node3D).scale.x
	var mesh: MeshInstance3D = s.get_node(^"Model").find_children("*", "MeshInstance3D", true, false)[0]
	mesh.set_instance_shader_parameter(&"chop_dir", _cut_at)
	if not _bitten:                    # dal salvataggio: tagliato da tempo
		return
	for look: String in ["cut_new", "snow_shed"]:
		mesh.set_instance_shader_parameter(look, 1.0)
		s.create_tween().tween_property(mesh, "instance_shader_parameters/" + look, 0.0, AGING)


func _away_from(from: Vector3) -> Vector3:
	var away := global_position - from
	away.y = 0.0
	return away.normalized() if away.length_squared() > 0.0001 else Vector3.FORWARD


func _bite_from(from: Vector3) -> Vector3:
	return -_away_from(from).rotated(Vector3.UP, deg_to_rad(BITE_DEG))


func _open_toward(way: Vector3) -> void:
	var local := _tree.global_basis.inverse() * way
	_cut_at = atan2(local.z, local.x)
	_tree.set_instance_shader_parameter(&"chop_dir", _cut_at)


## Dove cade: dalla parte più libera, meglio su un altro albero che su un muro o una roccia, mai verso chi taglia. In `brushed` mette
## gli alberi che sfiora.
func _clear_way(away: Vector3, brushed: Array[ResourceNode]) -> Vector3:
	var size := global_basis.y.length()
	var query := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(PATH.x, PATH.y, lying.z) * size
	query.shape = box
	query.exclude = [get_rid()]
	var best := away
	var least := INF
	for turn in WAYS_DEG:
		var way := away.rotated(Vector3.UP, deg_to_rad(turn))
		query.transform = Transform3D(Basis.looking_at(way), global_position + (way * (lying.z * 0.5 + 0.6) + Vector3.UP * 1.1) * size)
		var trees: Array[ResourceNode] = []
		var weight := 0.0
		for met: Dictionary in get_world_3d().direct_space_state.intersect_shape(query):
			if met.collider is StaticBody3D:   # il terreno non lo è
				var tree := met.collider as ResourceNode
				weight += 1.0 if tree and tree.falls else 2.0
				if tree and tree.falls:
					trees.append(tree)
		if weight < least:
			least = weight
			best = way
			brushed.assign(trees)
	return best


static func mesh_of(scene: PackedScene) -> Mesh:
	if not _meshes.has(scene):
		var root := scene.instantiate()
		_meshes[scene] = (root.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
		root.free()
	return _meshes[scene]
