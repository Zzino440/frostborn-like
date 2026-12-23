extends SceneTree
## Prova headless dei nemici in gruppetti (docs/gameplay.md → «Nemici in gruppetti»): nelle terre verdi dalla terza visita, nelle
## altre da subito. Quanti sono non cambia; uno su tre resta da solo, gli orsi sempre; un branco è fatto di simili, è della misura
## giusta, sta insieme e lontano dagli altri; nessuno vicino all'arrivo o alla nebbia. Il portasigillo tiene solo le sue guardie, mai
## un orso.
## timeout 170 Godot_Game_Engine_4.7.2_console.exe --headless --path . --script tools/godot/test_packs.gd
## Esce con 0 se tutto passa (riga finale `PACKS ok`), 1 altrimenti.

const LANDS := ["pine_forest", "stone_field", "dark_wood", "rock_gorge", "dead_forest", "iron_peaks"]
const GREEN := ["pine_forest", "stone_field"]
const VISITS := 4
const TOGETHER := 4.6            ## due dello stesso branco stanno più vicini di così, due branchi mai
const STRONG := ["wolf_alpha", "draugr_axe", "raider_chief", "guard_chief"]

var _fails := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var saga := root.get_node(^"Saga")
	var firsts: Dictionary = root.get_node(^"Progress").firsts
	for id: String in LANDS:
		var place: Resource = load("res://data/places/place_%s.tres" % id)
		var sizes := {}
		for visit in range(2, 2 + VISITS) if id in GREEN else range(VISITS):
			saga.tallies["place:%s" % place.id] = visit
			var map := _open(place)
			var props: Node3D = map.get_node(^"Props")
			var where := "%s, visita %d" % [id, visit + 1]
			var packs := _packs_in(props)
			var loose := packs.filter(func(pack: Array) -> bool: return pack.size() == 1)
			var total := 0
			for pack: Array in packs:
				total += pack.size()
				sizes[pack.size()] = sizes.get(pack.size(), 0) + 1
				if pack.size() == 1:
					continue
				var most: int = 3 if id in GREEN else 4
				_check(pack.size() <= most, "%s: %d insieme (al massimo %d)" % [where, pack.size(), most])
				_check(pack.all(func(foe: Node3D) -> bool: return foe.data.biped == pack[0].data.biped and foe.data.id != &"enemy_bear"), where + ": simili, senza orsi")
				_check(pack.all(func(foe: Node3D) -> bool: return foe.wander_radius <= 2.0), where + ": vagano poco")
				var air := INF
				for other: Node3D in _foes(props):
					if other not in pack:
						for foe: Node3D in pack:
							air = minf(air, _flat(other.position - foe.position))
				_check(air >= 11.9, "%s: un altro a %.1f m dal branco" % [where, air])
			_check(loose.size() >= roundi(total / 3.0), "%s: %d da soli su %d" % [where, loose.size(), total])
			_check(packs.size() > loose.size(), where + ": almeno un branco")
			_check_places(props, map, where)
			await process_frame
			map.free()
		saga.tallies.erase("place:%s" % place.id)
		print("%s: branchi per misura %s" % [id, sizes])

	# le prime due visite alle terre verdi: sparsi come prima
	for id: String in GREEN:
		var place: Resource = load("res://data/places/place_%s.tres" % id)
		for visit in 2:
			saga.tallies["place:%s" % place.id] = visit
			var map := _open(place)
			_check(_packs_in(map.get_node(^"Props")).all(func(pack: Array) -> bool: return pack.size() == 1), "%s, visita %d: nessun branco" % [id, visit + 1])
			await process_frame
			map.free()
		saga.tallies.erase("place:%s" % place.id)

	# chi porta il sigillo: le sue guardie e basta, anche se stava in un branco
	for id: String in ["stone_field", "dark_wood", "rock_gorge", "dead_forest"]:
		var place: Resource = load("res://data/places/place_%s.tres" % id)
		var guards: int = 2 if place.difficulty == 3 else 1
		firsts["ring:%d" % place.difficulty] = true
		for visit in 3:
			saga.tallies["place:%s" % place.id] = 2 + visit
			var map := _open(place)
			var props: Node3D = map.get_node(^"Props")
			var foes := _foes(props)
			var strong := foes.filter(func(foe: Node3D) -> bool: return foe.scene_file_path.get_file().get_basename() in STRONG)
			_check(strong.size() == 1, "%s: un portasigillo" % id)
			if strong.size() == 1:
				var near := foes.filter(func(foe: Node3D) -> bool: return foe != strong[0] and _flat(foe.home - strong[0].home) <= 6.0 and not foe.has_meta(&"chest_guard"))
				_check(near.size() <= guards, "%s: %d guardie accanto (al massimo %d)" % [id, near.size(), guards])
				_check(near.all(func(foe: Node3D) -> bool: return foe.data.id != &"enemy_bear"), id + ": nessun orso fra le guardie")
			_check_places(props, map, id + ", col portasigillo", 3.9)   # le guardie si mettono attorno a lui
			await process_frame
			map.free()
		firsts.erase("ring:%d" % place.difficulty)
		saga.tallies.erase("place:%s" % place.id)
	print("PACKS ok" if _fails == 0 else "PACKS %d errori" % _fails)
	quit(0 if _fails == 0 else 1)


## La zona come la prepara il gioco, con le sue regole ma senza i luoghi trovati per strada.
func _open(place: Resource) -> Node3D:
	var map: Node3D = place.map_scene.instantiate()
	var props: Node3D = map.get_node(^"Props")
	props.place = place
	root.get_node(^"Seasons")._dress_zone(props, place)
	if root.get_node(^"Progress").firsts.has("ring:%d" % place.difficulty):
		load("res://game/world/enemies/seal_bearer.gd")._dress(props, place)
	root.add_child(map)
	return map


func _foes(props: Node3D) -> Array:
	return props.get_node(^"Enemies").get_children().filter(func(n: Node) -> bool: return n is CharacterBody3D and not n.is_queued_for_deletion())


## Chi sta con chi, dalle distanze. Le sentinelle dei luoghi unici e dei bauli hanno il loro posto e non contano.
func _packs_in(props: Node3D) -> Array:
	var posts := props.find_children("Post*", "Marker3D", true, false)
	var left := _foes(props).filter(func(foe: Node3D) -> bool:
		return not posts.any(func(post: Node3D) -> bool: return _flat(post.global_position - foe.global_position) < 0.5))
	var packs := []
	while not left.is_empty():
		var pack := [left.pop_back()]
		for foe: Node3D in pack:             # cresce mentre la si scorre
			for other: Node3D in left.duplicate():
				if _flat(other.position - foe.position) < TOGETHER:
					pack.append(other)
					left.erase(other)
		packs.append(pack)
	return packs


func _check_places(props: Node3D, map: Node3D, where: String, over := 0.1) -> void:
	var spawn: Vector3 = map.get_node(^"SpawnPoint").position
	var foes := _foes(props)
	var wanted := Vector2i.ZERO
	for count: Vector2i in props.enemy_counts:
		wanted += count
	_check(foes.size() >= wanted.x and foes.size() <= wanted.y, "%s: %d nemici (%d–%d)" % [where, foes.size(), wanted.x, wanted.y])
	for foe: Node3D in foes:
		_check(maxf(absf(foe.position.x), absf(foe.position.z)) <= props.half - props.enemy_edge + over, "%s: %s troppo vicino alla nebbia" % [where, foe.name])
		_check(_flat(foe.position - spawn) >= 19.9, "%s: %s a %.1f m dall'arrivo" % [where, foe.name, _flat(foe.position - spawn)])


func _flat(v: Vector3) -> float:
	return Vector2(v.x, v.z).length()


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
		print("  NO  " + what)
