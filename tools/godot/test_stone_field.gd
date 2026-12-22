extends SceneTree
## Prova headless della Pietraia (docs/world.md → «Pietraia, cosa la distingue»): la zona caricata più volte, ogni volta
## col suo seed. Ferro 1–2 giacimenti, ~25 rocce, raccoglibili quasi tutti sassi, 10–13 draugr e 2–3 lupi lontani dall'arrivo e tra loro (fino al 2026-12-21 2–3 lupi),
## massi lontani dall'arrivo e niente dentro un masso. Bosco di pini: niente ferro né massi, 7–9 draugr e 3–4 lupi.
## timeout 180 Godot_Game_Engine_4.7.2_console.exe --headless --path . --fixed-fps 60 --script tools/godot/test_stone_field.gd
## Esce con 0 se tutto passa (riga finale `STONE_FIELD ok`), 1 altrimenti.

const FIELD := "res://game/world/zones/stone_field/stone_field.tscn"
const PINE := "res://game/world/zones/pine_forest/pine_forest.tscn"
const RUNS := 20

var _fails := 0
var _trees: Array[int] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var irons: Array[int] = []
	for i in RUNS:
		var map: Node3D = load(FIELD).instantiate()
		root.add_child(map)
		await process_frame
		var spawn: Vector3 = map.get_node("SpawnPoint").position
		var props: Node = map.get_node("Props")
		var rocks := props.get_node("Rocks").get_children()
		var iron := rocks.filter(func(n): return n.get("deposit") and n.deposit.id == &"deposit_iron").size()
		irons.append(iron)
		_check(iron >= 1 and iron <= 2, "giro %d: giacimenti di ferro %d (1–2)" % [i, iron])
		_check(rocks.size() == 25, "giro %d: rocce %d (25)" % [i, rocks.size()])
		var pickups := props.get_node("Pickups").get_children().filter(func(n): return n.scene_file_path.ends_with("pickup_stone.tscn") \
				or n.scene_file_path.ends_with("pickup_branch.tscn"))   # ciuffi e cespugli a parte (`extra_pickups`)
		var stones := pickups.filter(func(n): return n.scene_file_path.ends_with("pickup_stone.tscn")).size()
		_check(stones >= 0.8 * pickups.size(), "giro %d: sassi %d su %d" % [i, stones, pickups.size()])
		var trees := props.get_node("Trees").get_child_count()
		_trees.append(trees)
		_check(trees <= 20, "giro %d: pini %d (pochi)" % [i, trees])
		var boulders := props.get_node("Boulders").get_children()
		_check(boulders.size() >= 6, "giro %d: massi %d" % [i, boulders.size()])
		var wolves := props.get_node("Enemies").get_children().filter(func(n): return n is CharacterBody3D)
		_check_enemies(wolves, Vector2i(10, 13), Vector2i(2, 3), "giro %d" % i)
		for w in wolves:
			_check(_flat(w.position - spawn) >= 20.0, "giro %d: nemico a %.1f m dall'arrivo" % [i, _flat(w.position - spawn)])
			_check(maxf(absf(w.position.x), absf(w.position.z)) <= 24.01, "giro %d: nemico a %s, vicino al bordo" % [i, w.position])
			for v in wolves:
				if v != w and not (v.has_meta(&"chest_guard") and w.has_meta(&"chest_guard")):   # le due guardie di un baule stanno insieme
					_check(_flat(v.position - w.position) >= 7.0, "giro %d: due nemici a %.1f m" % [i, _flat(v.position - w.position)])
		for b in boulders:
			var r: float = b.get_node("Collision").shape.radius
			_check(_flat(b.position - spawn) > 8.0, "giro %d: masso a %.1f m dall'arrivo" % [i, _flat(b.position - spawn)])
			for group in ["Trees", "Rocks", "Pickups", "Enemies"]:
				for n in props.get_node(group).get_children():
					if n is Node3D and _flat(n.position - b.position) < r:
						_check(false, "giro %d: %s %s dentro un masso" % [i, group, n.name])
		map.free()
	print("ferro per giro: %s" % [irons])
	print("pini per giro: %s" % [_trees])

	var pine: Node3D = load(PINE).instantiate()
	root.add_child(pine)
	await process_frame
	var props: Node = pine.get_node("Props")
	_check(props.get_node("Rocks").get_children().all(func(n): return not n.get("deposit") or n.deposit.id == &"deposit_limestone"),
			"bosco di pini: solo calcare")
	_check(not props.has_node("Boulders"), "bosco di pini: niente massi")
	_check_enemies(props.get_node("Enemies").get_children(), Vector2i(7, 9), Vector2i(3, 4), "bosco di pini")
	pine.free()

	print("STONE_FIELD ok" if _fails == 0 else "STONE_FIELD %d errori" % _fails)
	quit(0 if _fails == 0 else 1)


func _check_enemies(nodes: Array, draugr: Vector2i, wolves: Vector2i, where: String) -> void:
	var d := nodes.filter(func(n): return n.data.display_name == "Draugr").size()
	var w := nodes.filter(func(n): return n.data.display_name == "Lupo").size()
	_check(d >= draugr.x and d <= draugr.y and w >= wolves.x and w <= wolves.y and d + w == nodes.size(),
			"%s: draugr %d, lupi %d" % [where, d, w])


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
		printerr("FALLITO: " + what)


func _flat(v: Vector3) -> float:
	return Vector2(v.x, v.z).length()
