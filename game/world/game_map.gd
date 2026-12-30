class_name GameMap
extends Node3D
## Radice di una mappa (base o zona): il terreno, gli oggetti e il bordo di nebbia.
## Non contiene il personaggio: lo porta main, che resta lo stesso da una mappa all'altra.
## Mappa persistente (la base): quello che si taglia o si raccoglie non torna. Lo stato di ogni ResourceNode sotto
## `Props` si salva in SaveGame (`world.<map_id>`), con chiave la posizione "x,z" (regge ai rinomini del bake):
## niente = intatto, "3" = colpito, gli restano 3 colpi, "cut" = resta il ceppo, "gone" = tolto.
## Costruendo sopra un ceppo o un raccoglibile del recinto, quello sparisce per sempre (BasePlot.place → clear).
## Nemici sotto `Enemies` (Enemy): stato nella parte `enemies` (chiave "x,z" del punto di partenza): niente = vivo,
## {corpse: [x, z, yaw], loot: [[path, quantità], …]} = cadavere col bottino rimasto, "gone" = sparito.

signal exit_reached

const TERRAIN_SHADER := preload("res://game/world/terrain/terrain_light.gdshader")
const GROUND_DRIFT := preload("res://assets/environment/ground/snow/ground_drift_v01.png")
const SNOW_DETAIL := preload("res://assets/environment/ground/snow/ground_snow_base_detail_v01.png")
const CrownLitter := preload("res://game/world/terrain/crown_litter.gd")

@export var persistent := false
@export var map_id := &"base"
@export_group("Manto a terra")   ## quello che cresce in volume sul suolo (GroundCover)
@export var lush := 1.0          ## quanta erba
@export_range(0.0, 1.0) var dry := 0.0   ## quanta è secca: 0 verde, 1 tutta paglia
@export var heath := 1.0         ## quanta erica
@export var bloom := 1.0         ## quanti fiori
@export_group("")
@export var shafts := 0          ## lame di luce fra gli alberi (SunShafts)

var _state: Dictionary[String, String] = {}
var _stumps: Dictionary[String, Node3D] = {}
var _enemy_state := {}   ## chiave del nemico → Enemy.save_state() (solo i morti)
var _in_plot: Array[ResourceNode] = []   ## nodi intatti dentro o vicino al recinto: i soli che possono bloccare un pezzo

@onready var terrain: Terrain3D = get_node_or_null(^"Terrain3D")   ## null = mappa al chiuso
@onready var spawn_point: Marker3D = $SpawnPoint


## Zone (non persistenti): si entra da un bordo a caso, appena dentro la nebbia. Qui e non in _ready perché
## ZoneProps, nel suo _ready, lascia libero il giro attorno a SpawnPoint.
func _enter_tree() -> void:
	if persistent or not has_node(^"MapEdge"):
		return
	var edge: float = $MapEdge.fog_start - 1.0
	var along := randf_range(-edge, edge) * 0.75
	var out := edge if randf() < 0.5 else -edge
	$SpawnPoint.position = Vector3(out, 0, along) if randf() < 0.5 else Vector3(along, 0, out)


func _ready() -> void:
	add_to_group(&"game_map")
	# Shader leggero del terreno, su PC e telefono (nell'editor resta quello completo, per dipingere): docs/optimization.md
	if terrain:
		terrain.material.shader_override = TERRAIN_SHADER
		terrain.material.shader_override_enabled = true
		terrain.material.set_shader_param(&"drift_map", GROUND_DRIFT)
		terrain.material.set_shader_param(&"snow_detail", SNOW_DETAIL)
		add_child(GroundMarks.new(terrain))
	add_child(Flurry.new(terrain == null))
	if has_node(^"MapEdge"):
		$MapEdge.lay(terrain.data)
		$MapEdge.exit_reached.connect(func(_body: Node3D) -> void: exit_reached.emit())
	if persistent:   # dopo i _ready dei figli: Deposit ha già scelto rotazione e tinta, BasePlot ha messo i pezzi
		SaveGame.register_map(map_id, _save_state, _restore)


func _exit_tree() -> void:
	if persistent:
		SaveGame.unregister_map(map_id)


## La neve attorno agli oggetti e quello che cresce a terra, quando sono tutti al loro posto.
func lay_snow() -> void:
	if terrain:
		CrownLitter.paint(self, terrain.data)
		SnowLay.paint(self, terrain.data, $MapEdge.fog_full)
		GroundMaps.give(terrain)
		add_child(TerrainPlants.new(terrain))
		add_child(GroundCover.new(self))
		$Ambience/Wind.read_ground(self, terrain.data, Vector2($MapEdge.fog_start, $MapEdge.fog_full))
		if shafts > 0:
			add_child(SunShafts.new(self, shafts))


## Mette il personaggio al punto di partenza e fa seguire a lui la collisione del terreno.
func enter(player: Node3D) -> void:
	if terrain:
		terrain.collision_target = player
	var p := spawn_point.global_position
	player.global_position = Vector3(p.x, (Ground.height(terrain.data, p) if terrain else p.y) + 0.1, p.z)
	if not persistent:   # entrando dal bordo guarda verso il centro della zona (stesso verso di Player: -Z avanti)
		(player.get(&"visual") as Node3D).rotation.y = atan2(p.x, p.z)


## Rientro dalla mappa del mondo con «Torna»: dove era uscito, riportato 3 m dentro l'uscita e girato verso la mappa.
func enter_from_edge(player: Node3D) -> void:
	var p := player.global_position
	(player.get(&"visual") as Node3D).rotation.y = atan2(p.x, p.z)
	var inside: float = $MapEdge.exit_at - 3.0
	var far := maxf(absf(p.x), absf(p.z))
	if far > inside:
		p.x *= inside / far
		p.z *= inside / far
	player.global_position = Vector3(p.x, Ground.height(terrain.data, p) + 0.1, p.z)


## Quello che copre lo schermo andando sulla mappa del mondo e tornando (null = niente).
func veil() -> FogVeil:
	var edge := get_node_or_null(^"MapEdge") as MapEdge
	return edge.veil if edge else null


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


## Nemici che arriveranno dopo (stanze ancora chiuse): la schermata di caricamento prepara i loro effetti di colpo.
func foes_to_come() -> Array[PackedScene]:
	return []


## Quello che si vedrà solo più avanti, disegnato una volta sotto la schermata di caricamento: se no la sua grafica si prepara, fermando
## il gioco, quando lo si incontra. Qui un oggetto per ogni aspetto (luoghi unici, bauli, arredo), come se fosse già in vista; nei
## tumuli le stanze ancora chiuse.
func show_ahead() -> void:
	var looks := {}
	for node: GeometryInstance3D in find_children("*", "GeometryInstance3D", true, false):
		if node.is_visible_in_tree():
			looks[_look(node)] = node
	var margins := {}
	for node: GeometryInstance3D in looks.values():
		margins[node] = node.extra_cull_margin
		node.extra_cull_margin = 16384.0       # il massimo: si disegna ovunque sia
	for n in 3:
		await get_tree().process_frame
	for node: Variant in margins:
		if is_instance_valid(node):
			node.extra_cull_margin = margins[node]


## Materiali e formato di ogni superficie: chi li ha uguali si disegna con la stessa grafica già pronta.
func _look(node: GeometryInstance3D) -> Array:
	var mesh: Mesh = node.multimesh.mesh if node is MultiMeshInstance3D and node.multimesh else node.get(&"mesh")
	var look := [node.material_override, node.material_overlay, node is MultiMeshInstance3D]
	for i in mesh.get_surface_count() if mesh else 0:
		look.append(node.get_active_material(i) if node is MeshInstance3D else mesh.surface_get_material(i))
		look.append(mesh.surface_get_format(i) if mesh is ArrayMesh else mesh.get_class())
	return look


## Dove si ritrova il sacco di chi è caduto qui (INF = dov'è caduto).
func sack_spot() -> Vector3:
	return Vector3.INF


## Cheat: rimette alberi, rocce, raccoglibili e nemici come nella scena, tranne quelli sotto i pezzi costruiti.
func reset_resources() -> void:
	var fresh: Node = (load(scene_file_path) as PackedScene).instantiate()
	for part in ["Props", "Enemies"]:
		if not has_node(part):
			continue
		var node := fresh.get_node(part)
		fresh.remove_child(node)
		var old := get_node(part)
		var index := old.get_index()
		remove_child(old)
		old.queue_free()   # anche tronchi che cadono, ceppi, particelle e suoni
		add_child(node)
		move_child(node, index)
	fresh.free()
	_stumps.clear()
	_restore({})
	SaveGame.save_soon()


func _save_state() -> Dictionary:
	var out := {}   # non tipizzato: `enemies` è un dizionario, il resto stringhe
	out.merge(_state)
	if not _enemy_state.is_empty():
		out["enemies"] = _enemy_state.duplicate(true)
	return out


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
			if was.is_valid_int():
				_state[key] = was
				node.restore_hits(int(was))
			node.struck.connect(_on_struck.bind(key))
			node.depleted.connect(_on_depleted.bind(key))
	_restore_enemies(saved.get("enemies", {}))
	_clear_under_pieces()


## Lupi morti: cadavere col bottino rimasto o spariti; gli altri vivi al loro punto.
func _restore_enemies(saved: Dictionary) -> void:
	_enemy_state.clear()
	var enemies := get_node_or_null("Enemies")
	if not enemies:
		return
	for enemy in enemies.get_children():
		if not enemy is Enemy:
			continue
		var key := key_of(enemy)
		var was = saved.get(key)
		if was is Dictionary:
			_enemy_state[key] = was
			enemy.restore_corpse(was)
		elif was == "gone":
			_enemy_state[key] = "gone"
			enemy.queue_free()
		if not enemy.is_queued_for_deletion():
			enemy.state_changed.connect(_on_enemy_changed.bind(enemy, key))


func _on_enemy_changed(enemy: Enemy, key: String) -> void:
	var now = enemy.save_state()
	if now == null:
		_enemy_state.erase(key)
	else:
		_enemy_state[key] = now
	SaveGame.save_soon()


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


func _on_struck(hits_left: int, key: String) -> void:
	_state[key] = str(hits_left)
	SaveGame.save_soon()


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
