extends SceneTree
## Prova headless delle rovine delle zone (docs/world.md → «Mappe più vive»): bosco di pini e Pietraia caricati più volte.
## 1–2 rovine diverse a visita, vicine tra loro (insediamento), lontane dall'arrivo e dentro la zona, niente alberi, rocce, raccoglibili, massi o lupi
## dentro il loro cerchio; il baule c'è a volte, col contenuto della tabella della zona, appoggiato a terra, fuori dai
## muri e con lo spazio davanti per il PG; svuotato esce dai contenitori e resta lì.
## timeout 240 Godot_Game_Engine_4.7.2_console.exe --headless --path . --fixed-fps 60 --script tools/godot/test_ruins.gd
## Esce con 0 se tutto passa (riga finale `RUINS ok`), 1 altrimenti.

const ZONES := ["res://game/world/zones/pine_forest/pine_forest.tscn", "res://game/world/zones/stone_field/stone_field.tscn"]
const RUNS := 20
const PLAYER_R := 0.3

var _fails := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for path in ZONES:
		var counts: Array[int] = []
		var chests := 0
		var ruins_total := 0
		var seen := {}
		for i in RUNS:
			var map: Node3D = load(path).instantiate()
			root.add_child(map)
			await process_frame
			var spawn: Vector3 = map.get_node("SpawnPoint").position
			var props: Node3D = map.get_node("Props")
			var terrain: Node = map.get_node("Terrain3D")
			var ruins: Array = props.get_node("Ruins").get_children() if props.has_node("Ruins") else []
			counts.append(ruins.size())
			_check(ruins.size() >= 1 and ruins.size() <= 2, "%s giro %d: rovine %d (1–2)" % [path.get_file(), i, ruins.size()])
			var kinds := ruins.map(func(n): return n.scene_file_path)
			_check(_as_set(kinds).size() == kinds.size(), "giro %d: due rovine uguali %s" % [i, kinds])
			for ruin: Node3D in ruins:
				ruins_total += 1
				seen[ruin.scene_file_path.get_file()] = true
				var r: float = ruin.get_meta(&"radius")
				var p := ruin.position
				_check(_flat(p - spawn) >= props.ruin_clear + r, "giro %d: rovina a %.1f m dall'arrivo" % [i, _flat(p - spawn)])
				_check(absf(p.x) <= props.half - r + 0.01 and absf(p.z) <= props.half - r + 0.01, "giro %d: rovina fuori zona %s" % [i, p])
				for group in ["Trees", "Rocks", "Pickups", "Enemies", "Boulders"]:
					if props.has_node(group):
						for n in props.get_node(group).get_children():
							if n is Node3D and _flat(n.position - p) < r:
								_check(false, "giro %d: %s %s dentro %s" % [i, group, n.name, ruin.name])
				for other: Node3D in ruins:
					if other != ruin:
						var gap := _flat(other.position - p) - r - float(other.get_meta(&"radius"))
						_check(gap >= 0.0 and gap <= 4.01, "giro %d: due rovine a %.1f m di distacco (0–4, insediamento)" % [i, gap])
				for chest in ruin.get_children().filter(func(n): return n.has_node("Loot")):
					chests += 1
					_check_chest(chest, props, terrain, i)
			map.free()
		print("%s: rovine per giro %s, bauli %d su %d rovine, tipi %s" % [path.get_file(), counts, chests, ruins_total, seen.keys()])
		_check(seen.size() == 3, "%s: in %d giri escono tutti e tre i tipi" % [path.get_file(), RUNS])
		_check(chests > 0, "%s: almeno un baule in %d giri" % [path.get_file(), RUNS])
	for path in ["res://game/world/ruins/ruin_hut.tscn", "res://game/world/ruins/ruin_palisade.tscn", "res://game/world/ruins/ruin_cart.tscn"]:
		_check_spot(load(path).instantiate())
	print("RUINS ok" if _fails == 0 else "RUINS %d errori" % _fails)
	quit(0 if _fails == 0 else 1)


## Contenuto nella tabella della zona; a terra; il pulsante lo trova; preso tutto esce dai contenitori.
func _check_chest(chest: Node3D, props: Node, terrain: Node, i: int) -> void:
	var loot: Node = chest.get_node("Loot")
	_check(chest.is_in_group(&"containers"), "giro %d: baule fuori dai contenitori" % i)
	_check(not loot.keep, "giro %d: baule delle rovine con deposito" % i)
	var ground: float = Ground.height(terrain.data, chest.global_position)
	_check(absf(chest.global_position.y - ground) < 0.02, "giro %d: baule staccato da terra (%.2f)" % [i, chest.global_position.y - ground])
	var found := {}
	for slot in loot.inventory.slots:
		if slot.item:
			found[slot.item] = found.get(slot.item, 0) + slot.quantity
	_check(not found.is_empty(), "giro %d: baule vuoto" % i)
	for item in found:
		var k: int = props.chest_items.find(item)
		_check(k >= 0, "giro %d: %s non è nella tabella della zona" % [i, item.id])
		if k >= 0:
			var c: Vector2i = props.chest_counts[k]
			_check(found[item] >= c.x and found[item] <= c.y, "giro %d: %s × %d (%d–%d)" % [i, item.id, found[item], c.x, c.y])
	var bag := Node.new()
	bag.set_script(_bag_script())
	root.add_child(bag)
	loot.take_all(bag)
	_check(loot.is_empty() and not chest.is_in_group(&"containers"), "giro %d: svuotato resta tra i contenitori" % i)
	_check(chest.is_inside_tree(), "giro %d: svuotato sparisce" % i)
	bag.free()


## Punto del baule e spazio davanti (dove si mette il PG) fuori dai box dei muri.
func _check_spot(ruin: Node3D) -> void:
	var spot: Marker3D = ruin.get_node("ChestSpot")
	var front := spot.position + spot.basis.z * 0.9
	for shape: CollisionShape3D in ruin.get_children().filter(func(n): return n is CollisionShape3D):
		var half: Vector3 = (shape.shape as BoxShape3D).size * 0.5
		for q in [spot.position, front]:
			var d: Vector3 = (q - shape.position).abs()
			var inside := d.x < half.x + PLAYER_R and d.z < half.z + PLAYER_R
			_check(not inside, "%s: %s dentro %s" % [ruin.name, "baule" if q == spot.position else "posto davanti al baule", shape.name])
	ruin.free()


func _bag_script() -> GDScript:
	var s := GDScript.new()
	s.source_code = "extends Node\nsignal gathered(item, n)\nvar inventory := Inventory.new()\nfunc _init():\n\tinventory.size = 30\n\tadd_child(inventory)\n"
	s.reload()
	return s


func _as_set(a: Array) -> Dictionary:
	var d := {}
	for x in a:
		d[x] = true
	return d


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
		printerr("FALLITO: " + what)


func _flat(v: Vector3) -> float:
	return Vector2(v.x, v.z).length()
