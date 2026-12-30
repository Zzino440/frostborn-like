extends SceneTree
## Oggetti delle zone a terra sui dislivelli. Bassi (felci, rametti, sassi, ossa, assi, piante): il piano della
## base non sta più di 5 cm sopra il terreno vero (raycast sulla collisione) sotto l'impronta. Tronchi stesi: né sepolti né sospesi
## lungo tutto il fusto (Ground.rest). Dritti (pini, rocce, massi,
## ceppi, fuocherello): sul bordo della base (raggio della collisione a cilindro) l'origine non sta più di 5 cm sopra
## il terreno. Le felci dell'instancer hanno l'origine a terra, anche dove un luogo unico ha spianato il terreno. Lancia: timeout 150 Godot_..._console.exe --headless --path . --script tools/godot/test_ground.gd
## Deve dare GROUND ok.

const ZONES := ["res://game/world/zones/stone_field/stone_field.tscn", "res://game/world/zones/pine_forest/pine_forest.tscn",
		"res://game/world/base/base.tscn"]
const LOW := ["pickup_stone.tscn", "pickup_branch.tscn", "ruin_bones.tscn", "ruin_planks.tscn", "plant_bush.tscn",
		"pickup_mushroom.tscn"]
const ENEMY := "res://game/world/enemies/enemy.gd"   # per percorso: la classe usa gli autoload e qui non si compilerebbe
const SAVED_FERN := Vector3(-27.5, 0.0, 24.5)   ## vicino a una felce salvata nel terreno della Pietraia
const UPRIGHT := ["tree_fir.tscn", "tree_fir_dead.tscn", "tree_fir_broken.tscn", "tree_fir_stump.tscn", "tree_scots.tscn", "tree_birch.tscn",
		"tree_birch_dead.tscn", "tree_birch_broken.tscn", "tree_birch_stump.tscn", "rock.tscn", "rock_iron.tscn", "rock_copper.tscn", "boulder.tscn",
		"ruin_campfire.tscn"]

var _space: PhysicsDirectSpaceState3D
var _failed := false


func _initialize() -> void:
	_run.call_deferred()   # a quel punto gli autoload ci sono e le scene si compilano


func _run() -> void:
	for path in ZONES:
		for round in 3:
			var scene: Node3D = load(path).instantiate()
			var terrain: Terrain3D = scene.get_node("Terrain3D")
			terrain.collision.mode = Terrain3DCollision.FULL_GAME
			root.add_child(scene)
			for i in 5:
				await physics_frame
			_space = scene.get_world_3d().direct_space_state
			var count := 0
			for node: Node3D in scene.find_children("*", "Node3D", true, false):
				if &"under" in node:
					_check_log(node, path.get_file())
					count += 1
				elif node.scene_file_path.get_file() in LOW:
					_check_base(node, path.get_file())
					count += 1
				elif node.scene_file_path.get_file() in UPRIGHT:
					_check_upright(node, path.get_file())
					count += 1
				elif node.get_script() and node.get_script().resource_path == ENEMY:
					_check_enemy(node, terrain, path.get_file())
					count += 1
			print("%s giro %d: oggetti %d, felci %d" % [path.get_file(), round, count, _check_ferns(terrain, path.get_file())])
			scene.free()
	var scene: Node3D = load(ZONES[0]).instantiate()
	var terrain: Terrain3D = scene.get_node("Terrain3D")
	terrain.collision.mode = Terrain3DCollision.FULL_GAME
	root.add_child(scene)
	var props: Node = scene.get_node("Props")
	props._level_ground(SAVED_FERN, 3.0, terrain.data)
	props.chest_items = props.chest_items.slice(0, 0)   # niente altri bauli: solo quello che si fa a terreno spianato
	props._place_chests(RandomNumberGenerator.new(), terrain.data, Vector3.ZERO)
	for i in 5:
		await physics_frame
	_space = scene.get_world_3d().direct_space_state
	print("terreno spianato: felci %d" % _check_ferns(terrain, "terreno spianato"))
	scene.free()
	print("GROUND FALLITO" if _failed else "GROUND ok")
	quit(1 if _failed else 0)


func _check_ferns(terrain: Terrain3D, zone: String) -> int:
	var ferns := 0
	for region in terrain.data.get_regions_active():
		for mesh_id in region.instances:
			for cell in region.instances[mesh_id]:
				for t: Transform3D in region.instances[mesh_id][cell][0]:
					var o := t.origin + Vector3(region.location.x, 0, region.location.y) * region.region_size * terrain.vertex_spacing
					var y := _ground(o.x, o.z)
					if not is_nan(y):
						_check(absf(o.y - y) < 0.02, "%s: felce a %s staccata di %.2f m" % [zone, o, o.y - y])
						ferns += 1
	return ferns


func _check_base(node: Node3D, zone: String) -> void:
	var box := Ground.model_box(node)   # nello spazio del nodo: niente angoli vuoti se è girato in diagonale
	var o := node.global_position
	var n := node.global_basis.y.normalized()
	for i in 3:
		for j in 3:
			var q := node.global_transform * Vector3(lerpf(box.position.x, box.end.x, 0.15 + 0.35 * i), 0.0,
					lerpf(box.position.z, box.end.z, 0.15 + 0.35 * j))
			var y := _ground(q.x, q.z)
			if is_nan(y):
				continue
			var base := o.y - (n.x * (q.x - o.x) + n.z * (q.z - o.z)) / n.y
			_check(base - y <= 0.05, "%s: %s a %s sollevato di %.2f m" % [zone, node.scene_file_path.get_file(), o, base - y])


func _check_log(node: Node3D, zone: String) -> void:
	for i in node.under.size() - 1:
		for k in 5:
			var at: Vector2 = node.under[i].lerp(node.under[i + 1], k / 4.0)
			var q := node.global_transform * Vector3(at.x, 0.0, 0.0)
			var y := _ground(q.x, q.z)
			if not is_nan(y):
				_check(q.y - y <= Ground.MAX_AIR + 0.02 and q.y + at.y - y >= -Ground.SOFT - 0.03,
						"%s: %s a %s sta a %.2f m dal suolo" % [zone, node.scene_file_path.get_file(), q, q.y - y])


func _check_upright(node: Node3D, zone: String) -> void:
	var r: float = node.get_meta(&"radius", 0.3) * 0.6   # fuocherello: il cerchio di pietre
	for c in node.find_children("*", "CollisionShape3D", true, false):
		if (c as CollisionShape3D).shape is CylinderShape3D:
			r = ((c as CollisionShape3D).shape as CylinderShape3D).radius
			break
	var o := node.global_position
	for i in 8:
		var d := Vector3(cos(TAU * i / 8.0), 0, sin(TAU * i / 8.0)) * r
		var y := _ground(o.x + d.x, o.z + d.z)
		if not is_nan(y):
			_check(o.y - y <= 0.05, "%s: %s a %s sollevato di %.2f m sul bordo" % [zone, node.scene_file_path.get_file(), o, o.y - y])


## Nemico (lupo) posato da `Enemy._snap`: le quattro zampe sul piano inclinato del corpo stanno entro 10 cm dal terreno.
func _check_enemy(e: Node3D, terrain: Terrain3D, zone: String) -> void:
	e._terrain = terrain   # qui la mappa non ha il suo script (niente autoload): il terreno glielo si passa a mano
	e._snap(true)
	var up: Vector3 = e.global_basis * (Basis(e._tilt) * Vector3.UP)
	var o := e.global_position
	var f: Vector3 = _flat(e.global_basis.z).normalized() * e._half_len
	var r: Vector3 = _flat(e.global_basis.x).normalized() * e._half_wid
	for d: Vector3 in [f, -f, r, -r]:
		var y := Ground.height(terrain.data, o + d)
		var foot := o.y - (up.x * d.x + up.z * d.z) / up.y
		_check(absf(foot - y) <= 0.1, "%s: lupo a %s con una zampa a %.2f m dal terreno" % [zone, o, foot - y])


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


## Altezza del terreno da un raycast sulla sua collisione, saltando gli oggetti della zona.
func _ground(x: float, z: float) -> float:
	var skip: Array[RID] = []
	for i in 8:
		var q := PhysicsRayQueryParameters3D.create(Vector3(x, 50, z), Vector3(x, -50, z))
		q.exclude = skip
		var hit := _space.intersect_ray(q)
		if hit.is_empty():
			return NAN
		var c: Object = hit.collider
		if c == null or not c is Node or c is Terrain3D or (c as Node).get_parent() is Terrain3D:
			return hit.position.y
		skip.append(hit.rid)
	return NAN


func _check(ok: bool, msg: String) -> void:
	if not ok:
		_failed = true
		print("FALLITO: ", msg)
