extends SceneTree
## Prova headless delle quattro terre arancioni e rosse (docs/world.md → «Le quattro terre nuove»): ognuna caricata più
## volte, ogni volta disposta a caso. Il suo materiale c'è sempre e nella quantità scritta nella scena, il luogo unico c'è
## sempre col baule buono e le sentinelle, i nemici stanno lontani dall'arrivo, niente sta dentro una rupe, e da dove si
## arriva si raggiunge a piedi tutto quello che si raccoglie, i bauli e i nemici. Le due terre verdi: test_green_lands.gd.
## Bauli (docs/balance.md → «Bottino delle rovine»), in tutte e sei: uno almeno a ogni visita, anche la prima, quanti ne
## dice la scena per tipo, lontani dall'arrivo e raggiungibili; le guardie sono nemici della visita e non in più; quello
## che c'è dentro va bene a ogni punto della partita, da zero a dopo l'ultimo re.
## timeout 170 Godot_Game_Engine_4.7.2_console.exe --headless --path . --script tools/godot/test_zones.gd
## Esce con 0 se tutto passa (riga finale `ZONES ok`), 1 altrimenti.

const LANDS := {
	"dark_wood": {tree = "tree_oak", trees = Vector2i(1, 1), ore = {}, foes = ["bear", "raider", "archer", "wolf_black"]},
	"rock_gorge": {tree = "", trees = Vector2i.ZERO, ore = {&"deposit_copper": Vector2i(1, 1), &"deposit_iron": Vector2i(1, 2)}, places = 2,
			foes = ["raider", "archer", "bear", "wolf_black"]},
	"dead_forest": {tree = "tree_oak_bare", trees = Vector2i(2, 3), ore = {&"deposit_frost": Vector2i(0, 1)},
			foes = ["undead_guard", "draugr_frost", "wolf_frost"]},
	"iron_peaks": {tree = "", trees = Vector2i.ZERO, ore = {&"deposit_frost": Vector2i(1, 2), &"deposit_iron": Vector2i(1, 2), &"deposit_copper": Vector2i(2, 3)}, places = 2,
			foes = ["undead_guard", "draugr_frost", "wolf_frost"]},
}
const GREEN := ["pine_forest", "stone_field"]
const VISITS := 5
const ROLLS := 250               ## bauli riempiti per ogni terra, tipo e punto della partita
const REACHES := [[1, 0], [4, 0], [8, 0], [11, 0], [12, 1], [16, 1], [18, 2], [22, 2], [24, 3], [25, 4]]   ## livello, re abbattuti
const SIMPLE := 0
const GUARDED := 1
const GOOD := 2
const SACK := 3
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
	await _check_green()
	for id: String in GREEN + LANDS.keys():
		_check_contents(id)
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
	# il luogo unico col baule; nella Gola e ai Picchi anche quello da guardare e basta (ossa del gigante, nave)
	var marks := props.get_node(^"Landmarks").get_children()
	_check(marks.size() == land.get("places", 1), where + ": i suoi luoghi ci sono: %d" % marks.size())
	marks = marks.filter(func(mark: Node3D) -> bool: return not _scenes(mark, "ruin_chest").is_empty())
	_check(marks.size() == 1, where + ": il luogo unico c'è")
	for mark: Node3D in marks:
		var chests := _scenes(mark, "ruin_chest")
		_check(chests.size() == 1 and chests[0].kind == GUARDED and not chests[0].get_node(^"Loot").is_empty(), where + ": il baule del luogo unico è pieno")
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
				if group == "Trees" and _reached(_flood(_walkable(props, map, data, false), spawn), node.position, 1.0 + _radius(node)):
					continue                     # chiuso solo da rocce: spaccata una, ci si arriva
				_check(false, "%s: %s a %s non si raggiunge" % [where, node.scene_file_path.get_file(), node.position])
	_check_chests(props, spawn, seen, where)
	if props.top > 0.0:
		for group: String in ["Trees", "Rocks", "Pickups", "Enemies"]:
			for node in props.get_node(group).get_children():
				if node is CollisionObject3D and Ground.height(data, node.position) > props.top:
					_check(false, "%s: %s in cima a una rupe" % [where, node.scene_file_path.get_file()])


## Le due terre verdi: la prima visita al Bosco di pini ha due bauli semplici e nessuna guardia, poi escono tutti e tre i tipi.
func _check_green() -> void:
	var saga := root.get_node(^"Saga")
	for id: String in GREEN:
		var place: Resource = load("res://data/places/place_%s.tres" % id)
		var kinds := [0, 0, 0]
		var visits := 12
		for visit in visits:
			saga.tallies["place:%s" % place.id] = visit
			var map: Node3D = place.map_scene.instantiate()
			var props: Node3D = map.get_node(^"Props")
			props.place = place
			root.add_child(map)
			var spawn: Vector3 = map.get_node(^"SpawnPoint").position
			var where := "%s, visita %d" % [id, visit + 1]
			var here := _check_chests(props, spawn, _flood(_walkable(props, map, map.get_node(^"Terrain3D").data), spawn), where)
			if id == "pine_forest" and visit < 2:
				_check(here[SIMPLE] == 2 and here[GUARDED] == 0 and here[GOOD] == 0, where + ": due bauli semplici per imparare, %s" % [here])
			for kind in 3:
				kinds[kind] += here[kind]
			await process_frame
			map.free()
		saga.tallies.erase("place:%s" % place.id)
		print("%s: bauli in %d visite, semplici %d, sorvegliati %d, buoni %d" % ([id, visits] + kinds))
		_check(kinds[GUARDED] > 0, id + ": in %d visite esce il sorvegliato" % visits)


## I bauli di una visita: quanti per tipo, dove, chi li guarda. Ritorna quanti per tipo.
func _check_chests(props: Node3D, spawn: Vector3, seen: Dictionary, where: String) -> Array:
	var out := [0, 0, 0]
	var foes := props.get_node(^"Enemies").get_children().filter(func(n: Node) -> bool: return n is CharacterBody3D)
	var wanted := Vector2i.ZERO
	for count: Vector2i in props.enemy_counts:
		wanted += count
	_in_range(foes.size(), wanted, where + ": nemici, coi bauli quanti prima")
	for chest: Node3D in _scenes(props, "ruin_chest"):
		var at := chest.global_position
		out[chest.kind] += 1
		_check(not chest.get_node(^"Loot").is_empty() and chest.is_in_group(&"containers"), where + ": baule vuoto")
		_check(_flat(at - spawn) >= props.ruin_clear, "%s: baule a %.1f m dall'arrivo" % [where, _flat(at - spawn)])
		_check(_reached(seen, at + chest.global_basis.z * 0.9, 0.8), "%s: baule a %s non si raggiunge" % [where, at])
		var guards := foes.filter(func(foe: Node3D) -> bool: return foe.has_meta(&"chest_guard") and _flat(foe.global_position - at) < 8.0)
		if chest.kind == GUARDED:
			_check(guards.size() >= 1, where + ": il baule sorvegliato ha le sue guardie")
		elif chest.kind == GOOD:
			_check(_flat(at - spawn) >= props.chest_clear, where + ": il baule buono è lontano")
	for sack: Node3D in _scenes(props, "sack_lost"):
		_check(not sack.get_node(^"Loot").is_empty() and _reached(seen, sack.global_position, 1.2), where + ": sacco vuoto o irraggiungibile")
	_check(out[SIMPLE] >= 1, where + ": almeno un baule c'è")
	_check(out[GUARDED] <= 1 and out[GOOD] <= 1 and out[SIMPLE] <= 2, "%s: troppi bauli %s" % [where, out])
	return out


## Quello che c'è dentro, da zero a dopo ogni re: mai niente che non si saprebbe ancora fare, mai la casacca, mai un grado
## oltre quello della terra; armi e attrezzi già consumati; il baule buono ha sempre dell'argento o un pezzo pronto.
func _check_contents(id: String) -> void:
	var loot: GDScript = load("res://game/world/zones/chests/chest_loot.gd")
	var book: GDScript = load("res://game/systems/crafting/recipe_book.gd")
	var place: Resource = load("res://data/places/place_%s.tres" % id)
	var map: Node = place.map_scene.instantiate()
	var props: Node = map.get_node(^"Props")
	var here: Array = props.chest_items + props.rich_items + props.needed_items   # le cose di questa terra
	_check(here.all(func(item: ItemData) -> bool: return item in place.chests) and place.chests.all(func(item: ItemData) -> bool: return item in here),
			id + ": la scheda del luogo dice quello che c'è nei bauli")
	_check(props.needed_items.all(func(item: ItemData) -> bool: return loot.WANTED.has(item.id.trim_prefix("res_"))), id + ": dei materiali che servono si sa quanti")
	if id == "pine_forest":
		_check(not props.chest_items.any(func(item: ItemData) -> bool: return "plank" in item.id or "ingot" in item.id or "nail" in item.id),
				"Bosco di pini: niente roba da banco o da fucina nei bauli semplici")
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for at: Array in REACHES:
		if at[1] < place.kings_needed:
			continue
		var made := {&"wear_boots_hunter": true, &"wear_helmet_studded": true}
		var reach := {level = at[0], kings = at[1], best = {ItemData.Slot.LEGS: 5}, made = made}
		var where := "%s, livello %d e %d re" % ([id] + at)
		for kind in 4:
			for n in ROLLS:
				var found: Dictionary = loot.contents(kind, props, place.difficulty, reach, rng)
				var gear: Array = found.items.keys().filter(func(item: ItemData) -> bool: return item.max_stack == 1)
				_check(found.items.size() >= 1 and found.items.size() <= 12, where + ": %d cose in un baule" % found.items.size())
				_check(gear.size() <= 1, where + ": un pezzo pronto al massimo")
				for item: ItemData in found.items:
					_check(found.items[item] >= 1 and found.items[item] <= item.max_stack, "%s: %s × %d" % [where, item.id, found.items[item]])
					_check(kind == SACK or item in here or item in gear or item == loot.SILVER, "%s: %s non è di questa terra" % [where, item.id])
				for item: ItemData in gear:
					_check(book.making(item).any(func(r: Resource) -> bool: return r.level <= at[0]), "%s: %s prima della sua ricetta" % [where, item.id])
					_check(not String(item.id).begins_with("wear_coat") and not made.has(item.id), "%s: %s non si trova" % [where, item.id])
					_check(not item.can_wear() or item.power > reach.best.get(item.slot, 0), "%s: %s, ha già di meglio" % [where, item.id])
					_check(item.wears_out() == found.worn.has(item) and found.worn.get(item, 0.5) < 1.0, "%s: %s consumato" % [where, item.id])
					_check(not (place.difficulty == 1 and ("explorer" in item.id or "raven" in item.id or "stag" in item.id or "hard" in item.id)) and not (place.difficulty < 3 and ("wolf" in item.id or "jarl" in item.id or "cinder" in item.id)),
							"%s: %s è di un'altra terra" % [where, item.id])
				if kind == GOOD:
					_check(gear.size() == 1 or found.items.has(loot.SILVER), where + ": il baule buono vale il viaggio")
	map.free()


## Celle su cui il personaggio può stare: niente collisioni di alberi, rocce (se `rocks`), massi, rupi e luoghi, e niente pareti del
## terreno.
func _walkable(props: Node3D, map: Node3D, data: Terrain3DData, rocks := true) -> Dictionary:
	var blocked := {}
	for shape: CollisionShape3D in map.find_children("*", "CollisionShape3D", true, false):
		var body := shape.get_parent() as CollisionObject3D
		if not body is StaticBody3D or body.get_parent() is MapEdge or not (body.collision_layer & 1):
			continue
		if not rocks and body.get_parent().name == &"Rocks":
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
