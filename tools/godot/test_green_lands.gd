extends SceneTree
## Prova headless di come si dispongono le due terre verdi (docs/world.md → «Mappe più vive», «Pietraia, cosa la distingue»): bosco
## di pini e Pietraia caricati RUNS volte, ogni volta a caso, e su ogni visita tutti i controlli. Fino al 2026-12-25 erano quattro
## prove (atmos, decor, ruins, stone_field) che caricavano ognuna le stesse terre. Le altre quattro terre: test_zones.gd.
## - Corvi e fuochi: corvi nel da–a di `crows`, nessuno sotto il terreno, i posati su un muro di rovina o accanto alle ossa e lontani
##   dall'arrivo; fuocherelli in circa `campfire_chance` delle rovine, fuori dal loro cerchio, a terra, senza luci vere; un corvo
##   posato col PG vicino decolla e torna a girare in cerchio.
## - Oggetti bassi: per ogni voce di `decor` quanti ne escono, dentro la zona, lontani dall'arrivo, da tronchi, rocce e tra loro, a
##   terra; raccoglibili e nemici fuori dal loro cerchio; assi e ossa attorno alle rovine, fuori dal cerchio; tronco e assi con la collisione.
## - Rovine: 1–2 diverse a visita, vicine tra loro, lontane dall'arrivo e dentro la zona, niente dentro il loro cerchio; il baule c'è a
##   volte, col contenuto della tabella della zona, a terra, fuori dai muri; svuotato esce dai contenitori e resta lì.
## - Pietraia: 1–2 giacimenti di ferro, 25 rocce, quasi tutti sassi, pochi pini, 10–13 draugr e 2–3 lupi lontani dall'arrivo e tra loro,
##   niente dentro un masso. Bosco di pini: niente ferro né massi, 7–9 draugr e 3–4 lupi.
## timeout 170 Godot_Game_Engine_4.7.2_console.exe --headless --path . --fixed-fps 60 --script tools/godot/test_green_lands.gd
## Esce con 0 se tutto passa (riga finale `GREEN LANDS ok`), 1 altrimenti.

const FIELD := "res://game/world/zones/stone_field/stone_field.tscn"
const PINE := "res://game/world/zones/pine_forest/pine_forest.tscn"
const RUNS := 20
const PLAYER_R := 0.3

var _fails := 0
var _sum := {}   ## conti di una terra su tutti i giri


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for path: String in [PINE, FIELD]:
		_sum = {crows = 0, perched = 0, ruins = 0, fires = 0, totals = {}, short = 0, ruin_decor = 0, counts = [], chests = 0, seen = {}, irons = [], trees = []}
		for i in RUNS:
			var map: Node3D = load(path).instantiate()
			root.add_child(map)
			await process_frame
			_crows_and_fires(map, path, i)
			_decor(map, path, i)
			if path == FIELD:
				_stone_field(map, i)
			else:
				_pine_forest(map, i)
			_ruins(map, path, i)   # per ultima: svuota i bauli
			map.free()
		_totals(path.get_file())
	await _test_takeoff()
	for path in ["res://game/world/tree_fir/tree_fir_log.tscn", "res://game/world/ruins/ruin_planks.tscn"]:
		var n: Node = load(path).instantiate()
		_check(n is StaticBody3D and n.get_children().any(func(c): return c is CollisionShape3D), "%s senza collisione" % path.get_file())
		n.free()
	for path in ["res://game/world/ruins/ruin_hut.tscn", "res://game/world/ruins/ruin_palisade.tscn", "res://game/world/ruins/ruin_cart.tscn"]:
		_check_spot(load(path).instantiate())
	print("GREEN LANDS ok" if _fails == 0 else "GREEN LANDS %d errori" % _fails)
	quit(0 if _fails == 0 else 1)


## Quello che si giudica su tutti i giri insieme.
func _totals(land: String) -> void:
	print("%s: corvi %d in %d giri (posati %d), fuochi %d su %d rovine" % [land, _sum.crows, RUNS, _sum.perched, _sum.fires, _sum.ruins])
	if _sum.ruins >= 20:
		# a sorte: margine di 3,5 scarti (con poche rovine «dal 10 al 45%» sbagliava una volta ogni tanto)
		_check(absf(_sum.fires - _sum.ruins * 0.25) <= 3.5 * sqrt(_sum.ruins * 0.25 * 0.75), "%s: fuochi %d su %d rovine, lontano dal 25%%" % [land, _sum.fires, _sum.ruins])
	print("%s: oggetti bassi %s, attorno alle rovine %d, voci sotto il minimo %d" % [land, _sum.totals, _sum.ruin_decor, _sum.short])
	_check(_sum.short <= RUNS / 4, "%s: troppe voci sotto il minimo (%d)" % [land, _sum.short])
	_check(_sum.ruin_decor > 0, "%s: nessun oggetto attorno alle rovine" % land)
	print("%s: rovine per giro %s, bauli %d, tipi %s" % [land, _sum.counts, _sum.chests, _sum.seen.keys()])
	_check(_sum.seen.size() == 3, "%s: in %d giri escono tutti e tre i tipi" % [land, RUNS])
	_check(_sum.chests > 0, "%s: almeno un baule in %d giri" % [land, RUNS])
	if _sum.irons:
		print("%s: ferro per giro %s, pini per giro %s" % [land, _sum.irons, _sum.trees])


func _crows_and_fires(map: Node3D, path: String, i: int) -> void:
	var spawn: Vector3 = map.get_node("SpawnPoint").position
	var props: Node3D = map.get_node("Props")
	var data: Terrain3DData = map.get_node("Terrain3D").data
	var birds: Array = props.get_node("Crows").get_children() if props.has_node("Crows") else []
	_check(birds.size() >= props.crows.x and birds.size() <= props.crows.y, "%s giro %d: %d corvi (da %d a %d)" % [path.get_file(), i, birds.size(), props.crows.x, props.crows.y])
	_sum.crows += birds.size()
	for b: Crow in birds:
		var p := b.global_position
		_check(p.y >= Ground.height(data, p) - 0.05, "giro %d: %s sotto il terreno" % [i, b.name])
		if b.state == Crow.State.PERCHED:
			_sum.perched += 1
			_check(Vector2(p.x - spawn.x, p.z - spawn.z).length() > props.crow_clear - 0.01, "giro %d: %s posato sull'arrivo" % [i, b.name])
			_check(_on_perch(p, props, data), "giro %d: %s posato nel vuoto a %s" % [i, b.name, p])
		else:
			_check(p.y - Ground.height(data, p) > 2.5, "giro %d: %s in volo troppo basso" % [i, b.name])
	for ruin: Node3D in props.get_node("Ruins").get_children():
		_sum.ruins += 1
		for c: Node3D in ruin.get_children():
			if c.scene_file_path.ends_with("ruin_campfire.tscn"):
				_sum.fires += 1
				_check(Vector2(c.global_position.x - ruin.position.x, c.global_position.z - ruin.position.z).length() >= float(ruin.get_meta(&"radius")) - 0.01, "giro %d: fuoco dentro %s" % [i, ruin.name])
				_check(c.global_position.y - Ground.height(data, c.global_position) <= -0.03 and c.global_position.y - Ground.height(data, c.global_position) >= -0.05 - Ground.MAX_SINK, "giro %d: fuoco staccato da terra" % i)   # affondato sui terreni curvi (test_ground.gd)
				_check(c.find_children("*", "Light3D").is_empty(), "fuocherello con una luce")


func _decor(map: Node3D, path: String, i: int) -> void:
	var spawn: Vector3 = map.get_node("SpawnPoint").position
	var props: Node3D = map.get_node("Props")
	var data: Terrain3DData = map.get_node("Terrain3D").data
	var decor: Array = props.get_node("Decor").get_children()
	var by_kind := {}
	for n: Node3D in decor:
		by_kind[n.scene_file_path] = by_kind.get(n.scene_file_path, 0) + 1
	for k in props.decor.size():
		var got: int = by_kind.get(props.decor[k].resource_path, 0)
		var want: Vector2i = props.decor_counts[k]
		_sum.totals[props.decor[k].resource_path.get_file()] = _sum.totals.get(props.decor[k].resource_path.get_file(), 0) + got
		_check(got <= want.y, "%s giro %d: %s × %d (max %d)" % [path.get_file(), i, props.decor[k].resource_path.get_file(), got, want.y])
		if got < want.x:
			_sum.short += 1
	for n: Node3D in decor:
		var r: float = n.get_meta(&"radius")
		var p := n.position
		_check(absf(p.x) <= props.half + 0.01 and absf(p.z) <= props.half + 0.01, "giro %d: %s fuori zona" % [i, n.name])
		_check(_flat(p - spawn) >= props.spawn_clear + r - 0.01, "giro %d: %s sull'arrivo" % [i, n.name])
		if not &"under" in n:   # un tronco steso si poggia sulle gobbe: lo misura test_ground.gd
			_check(p.y - Ground.height(data, p) < -0.03 and p.y - Ground.height(data, p) > -0.5, "giro %d: %s staccato da terra" % [i, n.name])   # affondato di più sui terreni curvi (test_ground.gd)
		for t: Node3D in props.get_node("Trees").get_children():
			_check(_flat(t.position - p) >= 0.5 + r - 0.01, "giro %d: %s nel tronco di %s" % [i, n.name, t.name])
		for t: Node3D in props.get_node("Rocks").get_children():
			_check(_flat(t.position - p) >= 1.0 + r - 0.01, "giro %d: %s nella roccia %s" % [i, n.name, t.name])
		for o: Node3D in decor:
			if o != n:
				_check(_flat(o.position - p) >= r + float(o.get_meta(&"radius")) - 0.01, "giro %d: %s sopra %s" % [i, n.name, o.name])
		for g in ["Pickups", "Enemies"]:
			if props.has_node(g):
				for o: Node3D in props.get_node(g).get_children():
					_check(_flat(o.position - p) >= r - 0.01, "giro %d: %s %s dentro %s" % [i, g, o.name, n.name])
	for ruin: Node3D in props.get_node("Ruins").get_children():
		var rr: float = ruin.get_meta(&"radius")
		var near := ruin.get_children().filter(func(c): return c.scene_file_path in props.ruin_decor.map(func(s): return s.resource_path))
		_sum.ruin_decor += near.size()
		_check(near.size() <= props.ruin_decor_count.y, "giro %d: %d oggetti attorno a %s (max %d)" % [i, near.size(), ruin.name, props.ruin_decor_count.y])
		for c: Node3D in near:
			_check(_flat(c.global_position - ruin.position) >= rr - 0.01, "giro %d: %s dentro %s" % [i, c.name, ruin.name])


func _ruins(map: Node3D, path: String, i: int) -> void:
	var spawn: Vector3 = map.get_node("SpawnPoint").position
	var props: Node3D = map.get_node("Props")
	var ruins: Array = props.get_node("Ruins").get_children() if props.has_node("Ruins") else []
	_sum.counts.append(ruins.size())
	_check(ruins.size() >= 1 and ruins.size() <= 2, "%s giro %d: rovine %d (1–2)" % [path.get_file(), i, ruins.size()])
	var kinds := ruins.map(func(n): return n.scene_file_path)
	_check(_as_set(kinds).size() == kinds.size(), "giro %d: due rovine uguali %s" % [i, kinds])
	for ruin: Node3D in ruins:
		_sum.seen[ruin.scene_file_path.get_file()] = true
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
			_sum.chests += 1
			_check_chest(chest, props, map.get_node("Terrain3D"), i)


func _stone_field(map: Node3D, i: int) -> void:
	var spawn: Vector3 = map.get_node("SpawnPoint").position
	var props: Node3D = map.get_node("Props")
	var rocks := props.get_node("Rocks").get_children()
	var iron := rocks.filter(func(n): return n.get("deposit") and n.deposit.id == &"deposit_iron").size()
	_sum.irons.append(iron)
	_check(iron >= 1 and iron <= 2, "giro %d: giacimenti di ferro %d (1–2)" % [i, iron])
	_check(rocks.size() == 25, "giro %d: rocce %d (25)" % [i, rocks.size()])
	var pickups := props.get_node("Pickups").get_children().filter(func(n): return n.scene_file_path.ends_with("pickup_stone.tscn") \
			or n.scene_file_path.ends_with("pickup_branch.tscn"))   # ciuffi e cespugli a parte (`extra_pickups`)
	var stones := pickups.filter(func(n): return n.scene_file_path.ends_with("pickup_stone.tscn")).size()
	_check(stones >= 0.8 * pickups.size(), "giro %d: sassi %d su %d" % [i, stones, pickups.size()])
	var trees := props.get_node("Trees").get_child_count()
	_sum.trees.append(trees)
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


func _pine_forest(map: Node3D, i: int) -> void:
	var props: Node3D = map.get_node("Props")
	_check(props.get_node("Rocks").get_children().all(func(n): return not n.get("deposit") or n.deposit.id == &"deposit_limestone"),
			"bosco di pini, giro %d: solo calcare" % i)
	_check(not props.has_node("Boulders"), "bosco di pini: niente massi")
	_check_enemies(props.get_node("Enemies").get_children(), Vector2i(7, 9), Vector2i(3, 4), "bosco di pini, giro %d" % i)


func _check_enemies(nodes: Array, draugr: Vector2i, wolves: Vector2i, where: String) -> void:
	var d := nodes.filter(func(n): return n.data.display_name == "Draugr").size()
	var w := nodes.filter(func(n): return n.data.display_name == "Lupo").size()
	_check(d >= draugr.x and d <= draugr.y and w >= wolves.x and w <= wolves.y and d + w == nodes.size(),
			"%s: draugr %d, lupi %d" % [where, d, w])


## Un corvo posato a terra, il PG finto a 2 m: deve decollare gracchiando, salire e passare al giro in cerchio.
func _test_takeoff() -> void:
	var player := Node3D.new()
	player.add_to_group(&"player")
	root.add_child(player)
	var bird: Crow = load("res://game/world/crow/crow.tscn").instantiate()
	root.add_child(bird)
	bird.perch_at(Vector3(0, 0, -2), 0.0)
	_check(bird.get_node("Perch").visible and not bird.get_node("Fly").visible, "posato: modello sbagliato")
	for f in 60 * 4:
		await process_frame
	_check(bird.state == Crow.State.CIRCLE, "decollo: dopo 4 s stato %d invece del cerchio" % bird.state)
	_check(bird.global_position.y > 3.0, "decollo: quota %.2f" % bird.global_position.y)
	_check(bird.get_node("Fly").visible and not bird.get_node("Perch").visible, "in volo: modello sbagliato")
	print("decollo: stato %d, quota %.2f, distanza dal PG %.1f" % [bird.state, bird.global_position.y, Vector2(bird.global_position.x, bird.global_position.z).length()])
	bird.free()
	player.free()


func _on_perch(p: Vector3, props: Node3D, data: Terrain3DData) -> bool:
	if absf(p.y - Ground.height(data, p)) < 0.05:     # a terra: accanto alle ossa
		for b in props.find_children("*", "Node3D", true, false):
			if b.scene_file_path.ends_with("ruin_bones.tscn") and Vector2(b.global_position.x - p.x, b.global_position.z - p.z).length() < 1.0:
				return true
		return false
	for ruin: Node3D in props.get_node("Ruins").get_children():   # su un muro: in cima a una box di collisione
		for w in ruin.get_children():
			if w is CollisionShape3D and w.shape is BoxShape3D:
				var local: Vector3 = w.global_transform.affine_inverse() * p
				var h: Vector3 = w.shape.size * 0.5
				if absf(local.y - h.y) < 0.02 and absf(local.x) <= h.x + 0.01 and absf(local.z) <= h.z + 0.01:
					return true
	return false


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
		if _fails <= 30:
			printerr("FALLITO: " + what)


func _flat(v: Vector3) -> float:
	return Vector2(v.x, v.z).length()
