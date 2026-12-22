extends SceneTree
## Prova headless delle quattro terre arancioni e rosse (docs/world.md → «Le quattro terre nuove»): ognuna caricata più
## volte, ogni volta disposta a caso. Il suo materiale c'è sempre e nella quantità scritta nella scena, il luogo unico c'è
## sempre col baule buono e le sentinelle, i nemici stanno lontani dall'arrivo, niente sta dentro una rupe, e da dove si
## arriva si raggiunge a piedi tutto quello che si raccoglie, i bauli e i nemici. Le due terre verdi: test_stone_field.gd.
## timeout 170 Godot_Game_Engine_4.7.2_console.exe --headless --path . --script tools/godot/test_zones.gd
## Esce con 0 se tutto passa (riga finale `ZONES ok`), 1 altrimenti.

const LANDS := {
	"dark_wood": {tree = "tree_oak", trees = Vector2i(5, 7), ore = {}, foes = ["bear", "raider", "archer", "wolf"]},
	"rock_gorge": {tree = "", trees = Vector2i.ZERO, ore = {&"deposit_copper": Vector2i(3, 4), &"deposit_iron": Vector2i(1, 2)},
			foes = ["raider", "archer", "bear", "wolf"]},
	"dead_forest": {tree = "tree_oak_bare", trees = Vector2i(2, 3), ore = {&"deposit_frost": Vector2i(0, 1)},
			foes = ["undead_guard", "draugr_frost", "wolf_frost"]},
	"iron_peaks": {tree = "", trees = Vector2i.ZERO, ore = {&"deposit_frost": Vector2i(3, 4), &"deposit_iron": Vector2i(3, 4)},
			foes = ["undead_guard", "draugr_frost", "wolf_frost"]},
}
const VISITS := 5
const ENEMIES_MAX := 14          ## col portasigillo e la sua scorta si resta entro i 16 del telefono
const HUMAN := ["raider", "archer", "undead_guard"]   ## nemici col corpo del personaggio: al massimo quattro
const CELL := 0.5                ## passo della griglia su cui si cammina (m)
const BODY := 0.35               ## raggio del personaggio
const EXIT := 36.0               ## fin dove si cammina: la nebbia

var _fails := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for id: String in LANDS:
		var place: Resource = load("res://data/places/place_%s.tres" % id)
		_check(place.is_open() and place.kings_needed > 0 and place.power > 0 and place.resources.size() >= 3, "%s: scheda del luogo completa" % id)
		var slowest := 0
		for visit in VISITS:
			var t := Time.get_ticks_msec()
			var map: Node3D = place.map_scene.instantiate()
			map.get_node(^"Props").place = place
			root.add_child(map)
			slowest = maxi(slowest, Time.get_ticks_msec() - t)
			_check_visit(id, map, "%s, visita %d" % [id, visit + 1])
			await process_frame
			map.free()
		print("%s: %d visite, la più lenta a caricarsi %d ms" % [id, VISITS, slowest])
	print("ZONES ok" if _fails == 0 else "ZONES %d errori" % _fails)
	quit(0 if _fails == 0 else 1)


func _check_visit(id: String, map: Node3D, where: String) -> void:
	var land: Dictionary = LANDS[id]
	var props: Node3D = map.get_node(^"Props")
	var data: Terrain3DData = map.get_node(^"Terrain3D").data
	var spawn: Vector3 = map.get_node(^"SpawnPoint").position
	_check(String(map.map_id) == "place_" + id, where + ": map_id del luogo")
	# il materiale della terra
	if land.tree != "":
		_in_range(_scenes(props.get_node(^"Trees"), land.tree).size(), land.trees, where + ": alberi di legno duro")
	var ores := {}
	for rock in props.get_node(^"Rocks").get_children():
		if rock.get("deposit"):
			ores[rock.deposit.id] = ores.get(rock.deposit.id, 0) + 1
	for deposit: StringName in land.ore:
		_in_range(ores.get(deposit, 0), land.ore[deposit], "%s: %s" % [where, deposit])
	# il luogo unico
	var marks := props.get_node(^"Landmarks").get_children()
	_check(marks.size() == 1, where + ": il luogo unico c'è")
	for mark: Node3D in marks:
		var chests := _scenes(mark, "ruin_chest")
		_check(chests.size() == 1 and not chests[0].get_node(^"Loot").is_empty(), where + ": il baule buono è pieno")
		for box in mark.find_children("Post*", "Marker3D"):
			_check(_flat(box.global_position - spawn) >= 19.9, where + ": sentinella lontana dall'arrivo")
	# i nemici
	var foes := props.get_node(^"Enemies").get_children().filter(func(n: Node) -> bool: return n is CharacterBody3D)
	var humans := foes.filter(func(n: Node) -> bool: return n.scene_file_path.get_file().get_basename() in HUMAN)
	_check(foes.size() >= 7 and foes.size() <= ENEMIES_MAX, "%s: %d nemici" % [where, foes.size()])
	_check(humans.size() <= 4, "%s: %d nemici col corpo del personaggio" % [where, humans.size()])
	for foe: Node3D in foes:
		_check(foe.scene_file_path.get_file().get_basename() in land.foes, where + ": nemico di un'altra terra")
		_check(maxf(absf(foe.position.x), absf(foe.position.z)) <= props.half - props.enemy_edge + 0.1, "%s: %s troppo vicino alla nebbia" % [where, foe.name])
		_check(_flat(foe.position - spawn) >= 19.9, "%s: %s a %.1f m dall'arrivo" % [where, foe.name, _flat(foe.position - spawn)])
	# si arriva a piedi dappertutto
	var walk := _walkable(props, map, data)
	var seen := _flood(walk, spawn)
	_check(seen.size() > 0, where + ": l'arrivo è libero")
	_check(_near_edge(seen), where + ": dall'arrivo si raggiunge un altro bordo per uscire")
	for group: String in ["Trees", "Rocks", "Pickups", "Enemies"]:
		for node in props.get_node(group).get_children():
			if node is CollisionObject3D and not _reached(seen, node.position, 1.0 + _radius(node)):
				_check(false, "%s: %s a %s non si raggiunge" % [where, node.scene_file_path.get_file(), node.position])
	for chest: Node3D in _scenes(props, "ruin_chest"):
		_check(_reached(seen, chest.global_position + chest.global_basis.z * 0.9, 0.8), "%s: baule a %s non si raggiunge" % [where, chest.global_position])
	if props.top > 0.0:
		for group: String in ["Trees", "Rocks", "Pickups", "Enemies"]:
			for node in props.get_node(group).get_children():
				if node is CollisionObject3D and Ground.height(data, node.position) > props.top:
					_check(false, "%s: %s in cima a una rupe" % [where, node.scene_file_path.get_file()])


## Celle su cui il personaggio può stare: niente collisioni di alberi, rocce, massi, rupi e luoghi, e niente pareti del terreno.
func _walkable(props: Node3D, map: Node3D, data: Terrain3DData) -> Dictionary:
	var blocked := {}
	for shape: CollisionShape3D in map.find_children("*", "CollisionShape3D", true, false):
		var body := shape.get_parent() as CollisionObject3D
		if not body is StaticBody3D or body.get_parent() is MapEdge or not (body.collision_layer & 1):
			continue
		var r := 0.0
		if shape.shape is CylinderShape3D:
			r = shape.shape.radius
		elif shape.shape is BoxShape3D:
			r = Vector2(shape.shape.size.x, shape.shape.size.z).length() * 0.5
		var o := shape.global_position
		var inv := shape.global_transform.affine_inverse()
		for x in range(floori((o.x - r - BODY) / CELL), ceili((o.x + r + BODY) / CELL) + 1):
			for z in range(floori((o.z - r - BODY) / CELL), ceili((o.z + r + BODY) / CELL) + 1):
				var p := Vector3(x * CELL, o.y, z * CELL)
				var inside := _flat(p - o) < r + BODY
				if shape.shape is BoxShape3D:
					var q: Vector3 = (inv * p).abs() - shape.shape.size * 0.5
					inside = Vector2(maxf(q.x, 0.0), maxf(q.z, 0.0)).length() < BODY
				if inside:
					blocked[Vector2i(x, z)] = true
	var out := {}
	var reach := int(EXIT / CELL)
	for x in range(-reach, reach + 1):
		for z in range(-reach, reach + 1):
			if not blocked.has(Vector2i(x, z)):
				out[Vector2i(x, z)] = Ground.height(data, Vector3(x * CELL, 0, z * CELL))
	return out


## Celle che si raggiungono a piedi dall'arrivo (niente gradini oltre i 45°).
func _flood(walk: Dictionary, from: Vector3) -> Dictionary:
	var seen := {}
	var todo: Array[Vector2i] = []
	var start := Vector2i(roundi(from.x / CELL), roundi(from.z / CELL))
	if walk.has(start):
		seen[start] = true
		todo.append(start)
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n := c + d
			if not seen.has(n) and walk.has(n) and absf(walk[n] - walk[c]) <= CELL:
				seen[n] = true
				todo.append(n)
	return seen


func _reached(seen: Dictionary, p: Vector3, within: float) -> bool:
	var c := Vector2i(roundi(p.x / CELL), roundi(p.z / CELL))
	var n := ceili(within / CELL)
	for x in range(-n, n + 1):
		for z in range(-n, n + 1):
			if Vector2(x, z).length() * CELL <= within and seen.has(c + Vector2i(x, z)):
				return true
	return false


## Almeno due lati diversi della nebbia sono raggiungibili: si può sempre uscire, anche senza tornare sui propri passi.
func _near_edge(seen: Dictionary) -> bool:
	var edge := int(EXIT / CELL) - 2
	var sides := {}
	for c: Vector2i in seen:
		if absi(c.x) >= edge or absi(c.y) >= edge:
			sides[Vector2i(signi(c.x) if absi(c.x) >= edge else 0, signi(c.y) if absi(c.y) >= edge else 0)] = true
	return sides.size() >= 2


func _radius(node: Node3D) -> float:
	var shape := node.get_node_or_null(^"Collision") as CollisionShape3D
	return shape.shape.radius if shape and shape.shape is CylinderShape3D else 0.3


func _scenes(under: Node, scene: String) -> Array:
	return under.find_children("*", "Node3D", true, false).filter(func(n: Node) -> bool: return n.scene_file_path.get_file().get_basename() == scene)


func _in_range(n: int, wanted: Vector2i, what: String) -> void:
	_check(n >= wanted.x and n <= wanted.y, "%s %d (%d–%d)" % [what, n, wanted.x, wanted.y])


func _flat(v: Vector3) -> float:
	return Vector2(v.x, v.z).length()


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
		printerr("FALLITO: " + what)
