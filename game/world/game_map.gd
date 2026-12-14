class_name GameMap
extends Node3D
## Radice di una mappa (base o zona): il terreno, gli oggetti e il bordo di nebbia.
## Non contiene il personaggio: lo porta main, che resta lo stesso da una mappa all'altra.
## Mappa persistente (la base): quello che si taglia o si raccoglie non torna. Lo stato di ogni ResourceNode sotto
## `Props` si salva in SaveGame (`world.<map_id>`), con chiave la posizione "x,z" (regge ai rinomini del bake):
## niente = intatto, "cut" = resta il ceppo, "gone" = tolto. I colpi a metà non si salvano (torna intero).
## Costruendo sopra un ceppo o un raccoglibile del recinto, quello sparisce per sempre (BasePlot.place → clear).

signal exit_reached

const TERRAIN_SHADER := preload("res://game/world/terrain/terrain_light.gdshader")

@export var persistent := false
@export var map_id := &"base"

var _state: Dictionary[String, String] = {}
var _stumps: Dictionary[String, Node3D] = {}
var _in_plot: Array[ResourceNode] = []   ## nodi intatti dentro o vicino al recinto: i soli che possono bloccare un pezzo

@onready var terrain: Terrain3D = $Terrain3D
@onready var spawn_point: Marker3D = $SpawnPoint


func _ready() -> void:
	add_to_group(&"game_map")
	# Shader leggero del terreno, su PC e telefono (nell'editor resta quello completo, per dipingere): docs/optimization.md
	terrain.material.shader_override = TERRAIN_SHADER
	terrain.material.shader_override_enabled = true
	$MapEdge.exit_reached.connect(func(_body: Node3D) -> void: exit_reached.emit())
	if persistent:   # dopo i _ready dei figli: Deposit ha già scelto rotazione e tinta, BasePlot ha messo i pezzi
		SaveGame.register_map(map_id, func() -> Dictionary: return _state.duplicate(), _restore)


func _exit_tree() -> void:
	if persistent:
		SaveGame.unregister_map(map_id)


## Mette il personaggio al punto di partenza e fa seguire a lui la collisione del terreno.
func enter(player: Node3D) -> void:
	terrain.collision_target = player
	var p := spawn_point.global_position
	player.global_position = Vector3(p.x, terrain.data.get_height(p) + 0.1, p.z)


## Rientro dalla mappa del mondo con «Torna»: dove era uscito, riportato 5 m dentro l'uscita (fuori dall'area che fa uscire).
func enter_from_edge(player: Node3D) -> void:
	var p := player.global_position
	var inside: float = $MapEdge.exit_at - 5.0
	var far := maxf(absf(p.x), absf(p.z))
	if far > inside:
		p.x *= inside / far
		p.z *= inside / far
	player.global_position = Vector3(p.x, terrain.data.get_height(p) + 0.1, p.z)


static func key_of(node: Node3D) -> String:
	return "%.2f,%.2f" % [node.global_position.x, node.global_position.z]


## Albero o roccia ancora in piedi nell'area (piano XZ) del recinto: blocca la costruzione (null = nessuno).
func obstacle(area: Rect2) -> ResourceNode:
	for node in _in_plot:
		if is_instance_valid(node) and not node.is_queued_for_deletion() and node.tool and _inside(node, area):
			return node
	return null


## Ceppi e raccoglibili nell'area tolti per sempre (un pezzo costruito sopra), senza materiale.
func clear(area: Rect2) -> void:
	var changed := false
	for key in _stumps.keys():
		if is_instance_valid(_stumps[key]) and _inside(_stumps[key], area):
			_stumps[key].queue_free()
			_stumps.erase(key)
			_state[key] = "gone"
			changed = true
	for node in _resources():
		if not node.tool and _inside(node, area):
			_state[key_of(node)] = "gone"
			node.queue_free()
			changed = true
	if changed:
		SaveGame.save_soon()


## Cheat: rimette alberi, rocce e raccoglibili come nella scena, tranne quelli sotto i pezzi costruiti.
func reset_resources() -> void:
	var fresh: Node = (load(scene_file_path) as PackedScene).instantiate()
	var props := fresh.get_node("Props")
	fresh.remove_child(props)
	fresh.free()
	var old := $Props
	var index := old.get_index()
	remove_child(old)
	old.queue_free()   # anche tronchi che cadono, ceppi, particelle e suoni
	add_child(props)
	move_child(props, index)
	_stumps.clear()
	_restore({})
	SaveGame.save_soon()


func _restore(saved: Dictionary) -> void:
	_state.clear()
	for node in _resources():
		var key := key_of(node)
		var was: String = saved.get(key, "")
		if was == "cut" and node.stump:
			_state[key] = "cut"
			_track_stump(key, node.restore_cut())
		elif was in ["cut", "gone"]:
			_state[key] = "gone"
			node.queue_free()
		else:
			node.depleted.connect(_on_depleted.bind(key))
	_clear_under_pieces()


## Quello che sta sotto un pezzo già costruito non c'è più (reset, o salvataggi con pezzi dove ora c'è un albero).
func _clear_under_pieces() -> void:
	var plot := get_node_or_null("BasePlot") as BasePlot
	if not plot:
		return
	for key in _stumps.keys():
		if plot.covers(_stumps[key].global_position, _radius(_stumps[key])):
			_stumps[key].queue_free()
			_stumps.erase(key)
			_state[key] = "gone"
	_in_plot.clear()
	var near := Rect2(Vector2(plot.corner().x, plot.corner().z), Vector2.ONE * plot.cells * BasePlot.CELL).grow(2.0)
	for node in _resources():
		if plot.covers(node.global_position, _radius(node)):
			_state[key_of(node)] = "gone"
			node.queue_free()
		elif near.has_point(Vector2(node.global_position.x, node.global_position.z)):
			_in_plot.append(node)


func _on_depleted(stump: Node3D, key: String) -> void:
	if stump:
		_state[key] = "cut"
		_track_stump(key, stump)
	else:
		_state[key] = "gone"
	SaveGame.save_soon()


func _track_stump(key: String, stump: Node3D) -> void:
	if stump:
		_stumps[key] = stump


## ResourceNode intatti sotto Props (alberi, rocce, raccoglibili): niente ceppi, particelle né tronchi che cadono.
func _resources() -> Array[ResourceNode]:
	var out: Array[ResourceNode] = []
	var props := get_node_or_null("Props")
	if not props:
		return out
	for group in props.get_children():
		for c in group.get_children():
			if c is ResourceNode and not c.is_queued_for_deletion():
				out.append(c)
	return out


func _inside(node: Node3D, area: Rect2) -> bool:
	return area.grow(_radius(node)).has_point(Vector2(node.global_position.x, node.global_position.z))


## Quanto il nodo sporge dal suo centro sul terreno: il raggio della sua `Collision` (cilindro o sfera) per la scala.
func _radius(node: Node3D) -> float:
	var shape := node.get_node_or_null("Collision") as CollisionShape3D
	var r: float = shape.shape.get("radius") if shape and shape.shape and shape.shape.get("radius") != null else 0.3
	return r * node.global_basis.get_scale().x
