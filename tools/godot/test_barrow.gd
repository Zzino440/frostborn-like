extends SceneTree
## Prova headless dei tumuli (docs/dungeon.md): ogni stanza ha una strada libera dall'ingresso all'uscita, lo stesso numero rifà la
## stessa discesa, attorno alla sala di mezzo niente si sovrappone, un PG-robot fa le tre ali e arriva in fondo (lastre, pilastri, porta ad
## anelli, re, baule, luce), i sigilli si spendono una volta sola.
## Uso: timeout 90 godot --headless --path . --script tools/godot/test_barrow.gd (e test_barrow_run.gd: tools/godot/run_tests.sh barrow)

const PLACES := ["hunter", "smith", "frost", "nameless"]
const BLOCKS := "PplBDCt123$b~mic"       ## caselle occupate da qualcosa di solido, o dal metallo fuso

var _bad := 0
var _player
var _save


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print("ok   " if ok else "NO   ", what)
	if not ok:
		_bad += 1


func _run() -> void:
	_save = root.get_node("SaveGame")
	_save.path = "user://test_barrow/character.json"
	_save.enabled = false
	var world := Node3D.new()
	root.add_child(world)
	_player = load("res://game/player/player.tscn").instantiate()
	world.add_child(_player)
	await process_frame
	await _checks(world)
	Engine.time_scale = 1.0
	print("BARROW ok" if _bad == 0 else "BARROW NO: %d" % _bad)
	quit(1 if _bad else 0)


## Le discese giocate da cima a fondo stanno in test_barrow_run.gd: così le due metà girano insieme.
func _checks(world: Node3D) -> void:
	_rooms_have_a_way()
	_walls_stay()
	await _scenes(world)
	await _same_seed(world)
	await _crossings(world)
	_doors_and_seals()
	await _foundry(world)
	await _secret_and_trials(world)
	await _nobody_out_of_reach(world)
	await _depths(world)


## Dall'ingresso all'uscita (e a ogni cosa da usare) senza attraversare muri, pilastri o bauli.
func _rooms_have_a_way() -> void:
	for file in DirAccess.get_files_at("res://game/world/barrow/rooms"):
		if not file.ends_with(".tscn"):
			continue
		var room = load("res://game/world/barrow/rooms/" + file).instantiate()
		root.add_child(room)
		room.with_side = true
		room.build(3)
		var seen := {Vector2i.ZERO: true}
		var open: Array[Vector2i] = [Vector2i.ZERO]
		while not open.is_empty():
			var cell: Vector2i = open.pop_back()
			for way: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
				var next := cell + way
				if not seen.has(next) and room.cells.has(next) and not room.is_solid(next):
					seen[next] = true
					if not room.cells[next] in BLOCKS:
						open.append(next)
		var all := true
		for cell in room.cells:
			if not room.is_solid(cell) and not seen.has(cell) and room.cells[cell] != "~":
				all = false
		_check(seen.has(room.exit_cell) and room.exit_cell != Vector2i.ZERO and all, "%s: si arriva dappertutto" % file)
		if room.side:                      # la cameretta non sta mai sulla strada
			_check(_way_without_side(room), "  si passa anche senza aprire la cameretta")
		if not room.spot("~").is_empty():
			_check(_crosses(room, "=") and _crosses(room, "-"), "  il canale si passa sia dalle grate sia dal ponte di pietra")
		room.queue_free()


## I muri di lato non vanno e vengono mentre si cammina: o restano interi, o se ne vanno con la porta, o seguono chi entra in una stanza
## di lato (BarrowRoom._side_pin). Dritte, specchiate, con e senza cameretta.
func _walls_stay() -> void:
	var files := Array(DirAccess.get_files_at("res://game/world/barrow/rooms")).filter(func(file: String) -> bool: return file.ends_with(".tscn")) \
			.map(func(file: String) -> String: return "res://game/world/barrow/rooms/" + file)
	files.append("res://game/world/crypt/crypt_vault.tscn")
	var restless := {}
	for file: String in files:
		for turn in 4:
			var room = load(file).instantiate()
			root.add_child(room)
			room.with_side = turn > 1 and room.plan.contains("G")
			room.build(5, turn % 2 == 1)
			for cell: Vector2i in room.cells:
				for way: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT]:
					if room.is_solid(cell) or not room.cells.has(cell + way) or not (room.is_solid(cell + way) or room.is_hidden(cell + way)) or room._to_spur(cell, way) == 0:
						continue
					if room.pin_of(cell, way).y == room.at(cell).z:
						restless["%s %s" % [file.get_file(), cell]] = true
			room.free()
	_check(restless.is_empty(), "nessun muro di lato che si abbassa da solo mentre si cammina %s" % [restless.keys()])


## Le scene (BarrowTale): una in ogni stanza e mai due uguali nella stessa discesa, senza cambiare nemici e bottino; la loro roba non
## sta su trappole, porte e cose da usare, e quella solida non chiude nessun angolo.
func _scenes(world: Node3D) -> void:
	var tale = load("res://game/world/barrow/barrow_tale.gd")
	for place: String in PLACES:
		var bare := 0
		var twice := 0
		var changed := 0
		var over := {}
		var shut := {}
		var done := {}
		for n in 4:
			var crowds := []
			for all: bool in [false, true]:         # come viene, poi con una scena in ogni posto
				tale.asked.assign([&"-"] if all else [])
				var map = _make(world, place, 40 + n)
				var seen := {}
				for room in map.rooms.filter(func(one) -> bool: return one != map.hall):
					bare += int(room.shown.is_empty())
					for one: StringName in room.shown:
						twice += int(seen.has(one))
						seen[one] = true
						if not done.has([one, room.scene_file_path, room.flipped]):
							done[[one, room.scene_file_path, room.flipped]] = true
							for mark: String in _over(room, tale.TALES[one], room.shown[one]):
								over["%s su %s (%s)" % [one, mark, room.name]] = true
							for cell: Vector2i in _shut_in(room):
								shut["%s: %s in %s" % [one, cell, room.name]] = true
				crowds.append(_crowd(map))
				map.queue_free()
				await process_frame
			changed += int(crowds[0] != crowds[1] or crowds[0].size() < 10)
		_check(bare == 0 and twice == 0, "%s: una scena in ogni stanza, mai due uguali (%d vuote, %d doppie)" % [place, bare, twice])
		_check(over.is_empty(), "  niente su trappole, porte, cose da usare, né di solido sulla strada %s" % [over.keys()])
		_check(shut.is_empty(), "  nessun angolo chiuso %s" % [shut.keys()])
		_check(changed == 0, "  nemici e bottino non cambiano")
	tale.asked.clear()


## Su cosa sta, oltre al pavimento libero, quello che in una scena è più alto di un palmo (due dita oltre il bordo non contano):
## caselle con qualcosa, e per la roba solida anche la strada.
func _over(room, things: Array, place: Transform3D) -> Array:
	var kit = load("res://game/world/barrow/barrow_kit.gd")
	var tale = load("res://game/world/barrow/barrow_tale.gd")
	var decor = load("res://game/world/barrow/barrow_decor.gd").new()
	decor._room = room
	decor._find_lane()
	var out := {}
	for thing: Array in things:
		var stand := place * Transform3D(Basis(Vector3.UP, deg_to_rad(thing[3])).scaled(Vector3.ONE * (thing[4] if thing.size() > 4 else 1.0)), Vector3(thing[1], 0.0, thing[2]))
		for point: Vector3 in kit.mesh(thing[0]).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			var at := stand * point
			var cell := Vector2i(roundi(at.x / 2.0), roundi(at.z / 2.0))
			if at.y < 0.1 or room.is_solid(cell) or maxf(absf(at.x - cell.x * 2.0), absf(at.z - cell.y * 2.0)) > 0.8:
				continue
			if not room.cells[cell] in "." + tale.MARKS:
				out[room.cells[cell]] = true
			elif room.cells[cell] == "." and decor._lane.has(cell) and tale.POSTS.has(thing[0]):
				out["la strada"] = true
	return out.keys()


## Le caselle di pavimento dove non si arriva, a passi di un quarto di metro, girando attorno agli ingombri tondi (il PG ha 0,35 m di raggio).
func _shut_in(room) -> Array:
	var posts: Array[Vector3] = []
	for shape in room.body.get_children():
		if shape is CollisionShape3D and shape.shape is CylinderShape3D:
			posts.append(Vector3(shape.position.x, shape.position.z, shape.shape.radius + 0.35))
	var seen := {Vector2i.ZERO: true}
	var open: Array[Vector2i] = [Vector2i.ZERO]
	var reached := {}
	while not open.is_empty():
		var spot: Vector2i = open.pop_back()
		for way: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var next := spot + way
			if seen.has(next):
				continue
			seen[next] = true
			var at := Vector2(next) * 0.25
			var cell := Vector2i(roundi(at.x / 2.0), roundi(at.y / 2.0))
			if room.is_solid(cell) or room.cells[cell] in BLOCKS or posts.any(func(post: Vector3) -> bool: return at.distance_to(Vector2(post.x, post.y)) < post.z):
				continue
			open.append(next)
			reached[cell] = true
	return room.cells.keys().filter(func(cell: Vector2i) -> bool: return room.cells[cell] in ".45" and not reached.has(cell))


## Chi e cosa c'è in una discesa: nemici, bauli e urne, al loro posto.
func _crowd(map) -> Array:
	var out := []
	for enemy in map.find_children("*", "CharacterBody3D", true, false):
		out.append([enemy.scene_file_path, enemy.global_position.snappedf(0.01), snappedf(enemy.global_rotation.y, 0.01)])
	for chest in map.find_children("Loot", "", true, false):
		if chest.get("inventory"):
			out.append([chest.get_parent().global_position.snappedf(0.01), chest.inventory.slots.map(func(slot) -> Array: return [slot.item, slot.quantity] if slot else [])])
	for urn in map.find_children("*", "BarrowUrn", true, false):
		out.append(urn.global_position.snappedf(0.01))
	return out


## Dall'ingresso all'uscita chiudendo le caselle `shut`.
func _crosses(room, shut: String) -> bool:
	var seen := {Vector2i.ZERO: true}
	var open: Array[Vector2i] = [Vector2i.ZERO]
	while not open.is_empty():
		var cell: Vector2i = open.pop_back()
		for way: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var next := cell + way
			if not seen.has(next) and room.cells.has(next) and not room.is_solid(next) and not room.cells[next] in BLOCKS + shut:
				seen[next] = true
				open.append(next)
	return seen.has(room.exit_cell)


func _way_without_side(room) -> bool:
	var seen := {Vector2i.ZERO: true}
	var open: Array[Vector2i] = [Vector2i.ZERO]
	while not open.is_empty():
		var cell: Vector2i = open.pop_back()
		for way: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var next := cell + way
			if not seen.has(next) and room.cells.has(next) and not room.is_solid(next) and not room.cells[next] in room.SIDE:
				seen[next] = true
				if not room.cells[next] in BLOCKS:
					open.append(next)
	return seen.has(room.exit_cell)


func _make(world: Node3D, place: String, seed_value: int):
	load("res://game/world/barrow/barrow.gd").next_seed = seed_value
	var map = load("res://game/world/barrow/barrow_%s.tscn" % place).instantiate()
	world.add_child(map)
	map.enter(_player)
	_player.health.invulnerable = true
	return map


func _plan(map) -> Array:
	return map.rooms.map(func(room) -> String: return room.plan) + [map.ring_door.answer]


func _same_seed(world: Node3D) -> void:
	for place: String in PLACES:
		var a = _make(world, place, 11)
		var first := _plan(a)
		var names := {}
		for room in a.rooms:
			names[room.plan] = true
		_check(names.size() == a.rooms.size(), "%s: %d stanze tutte diverse" % [place, a.rooms.size()])
		_check(a.rooms.any(func(room) -> bool: return not room.spot("t").is_empty()), "%s: le lastre della porta ci sono" % place)
		a.queue_free()
		await process_frame
		var b = _make(world, place, 11)
		_check(_plan(b) == first, "%s: stesso numero, stessa discesa" % place)
		b.queue_free()
		await process_frame


## La sala di mezzo: tre ali, una lastra in fondo a ognuna e ognuna per un anello diverso; le stanze non si toccano se non alle porte, da ogni
## punto si arriva dappertutto, e il posto di una stanza (`region`) è suo e di chi le sta dietro. Chi ha giurato c'è in ogni ala.
func _crossings(world: Node3D) -> void:
	for place: String in PLACES:
		var wrong := {}
		var looks := {}
		for seed_value in range(1, 7):
			var map = _make(world, place, seed_value)
			var last: int = map.rooms.size() - 1
			var all := {}
			var touching := 0
			for room in map.rooms.slice(0, last):
				var corner := Vector2i(roundi(room.global_position.x / 2.0), roundi(room.global_position.z / 2.0))
				for cell: Vector2i in room.cells:
					if all.has(corner + cell):
						touching += 1
						if not room.is_solid(cell) or all[corner + cell]:
							wrong["una stanza sopra l'altra"] = seed_value
					all[corner + cell] = not room.is_solid(cell)
					if room.is_solid(cell):
						continue
					for other in map.rooms.slice(1):
						var inside: bool = other.region.has_point(Vector2(corner + cell) * 2.0)
						if inside != _behind(other, room):
							wrong["%s nel posto di %s" % [room.name, other.name]] = seed_value
			if touching != 4 * last:                     # a ogni passaggio, i quattro spigoli dei due muri
				wrong["muri in comune: %d" % touching] = seed_value
			var seen := {Vector2i.ZERO: true}
			var open: Array[Vector2i] = [Vector2i.ZERO]
			while not open.is_empty():
				var cell: Vector2i = open.pop_back()
				for way: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
					if all.get(cell + way, false) and not seen.has(cell + way):
						seen[cell + way] = true
						open.append(cell + way)
			if all.keys().any(func(cell: Vector2i) -> bool: return all[cell] and not seen.has(cell)):
				wrong["non si arriva dappertutto"] = seed_value
			var rings: Array = map._wings.map(func(wing) -> int: return map._steles[wing.rooms[-1]].ring)
			rings.sort()
			if rings != [0, 1, 2] or map._wings.any(func(wing) -> bool: return wing.fire < 0 or wing.sworn.is_empty()):
				wrong["lastre %s, bracieri o giurati" % [rings]] = seed_value
			looks[map.hub.plan] = true
			map.queue_free()
			await process_frame
		_check(wrong.is_empty(), "%s: tre ali attorno alla sala di mezzo, ognuna al suo posto %s" % [place, wrong])
		_check(looks.size() >= 4, "  e la sala cambia da una discesa all'altra (%d piante su 6)" % looks.size())


## `room` è questa stanza, o le sta dietro.
func _behind(room, other) -> bool:
	while other:
		if other == room:
			return true
		other = other.before
	return false


func _doors_and_seals() -> void:
	var progress = root.get_node("Progress")
	var barrows = load("res://game/world/barrow/barrow_log.gd")
	var place = load("res://data/places/place_barrow_hunter.tres")
	barrows.ensure()
	_check(not barrows.is_open(place) and not barrows.open_door(place), "senza sigilli la porta resta chiusa")
	for i in 3:
		progress.add_seal(place.difficulty)
	_check(barrows.open_door(place) and progress.seals_of(place.difficulty) == 0, "tre sigilli la aprono e si consumano")
	_check(barrows.open_door(place) and barrows.is_open(place), "poi si rientra senza spenderne altri")
	var kept: Dictionary = JSON.parse_string(JSON.stringify(barrows._save()))
	barrows._load({})
	_check(not barrows.is_open(place), "partita nuova: porta chiusa")
	barrows._load(kept)
	_check(barrows.is_open(place), "dal salvataggio: porta ancora aperta")
	var dry := 0
	while not barrows.unique_due(&"prova", 0.99):
		dry += 1
	_check(dry == 4, "oggetto unico sicuro alla quinta discesa")
	_check(not barrows.unique_due(&"prova", 0.85, 3) and barrows.unique_due(&"prova", 0.99), "tre bracieri a vuoto: sicuro alla seconda")
	_check(barrows.unique_due(&"prova", 0.55, 2) and barrows.unique_odds(&"prova") == 1, "con due bracieri 3 volte su 5, poi si ricomincia")


## Un PG-robot invulnerabile: fa le tre ali, legge, torna, gira gli anelli e va dal re.
func _whole_run(world: Node3D, place: String, seed_value: int) -> void:
	Engine.time_scale = 6.0
	var map = _make(world, place, seed_value)
	var beaten := []
	var on_king := func(id: StringName) -> void: beaten.append(id)
	root.get_node("Progress").king_beaten.connect(on_king)
	await _frames(10)
	_check(_player.global_position.y > 2.0, "%s: si parte in cima alla scala" % place)
	await _go(map.hub.global_position)
	await _frames(4)
	_check(map.here == 0 and _nothing_beyond(map), "  la sala di mezzo: oltre le porte non c'è niente, né vista, né mossa, né mappa, né bersagli")
	var before: Array = map.ring_door.shown.duplicate()
	for ring in 3:
		await map.ring_door.turn(ring)
	_check(map.ring_door.shown == before, "  senza lastre gli anelli non girano")
	for n: int in [1, 2, 0] if seed_value % 2 else [2, 0, 1]:       # le ali si fanno nell'ordine che si vuole
		await _wing(map, map._wings[n], place)
	for ring in 3:
		while map.ring_door.shown[ring] != map.ring_door.answer[ring]:
			await map.ring_door.turn(ring)
	await _seconds(7.0)
	_check(map._way_open(map.rooms.size() - 2) and map.hall.visible and map.hall.present, "  coi tre segni la porta ad anelli si apre")
	await _go(map.hall.global_position + Vector3(0, 0, -0.4))
	await _frames(6)
	_check(map.here == map.rooms.size() - 1, "%s: nella sala del re" % place)
	_check(map._grate != null and not map._grate.is_open, "  la grata cade alle spalle")
	_check(map._omen.hushed, "  tace tutto finché dorme")
	await _go(map.hall.to_global(map.hall.CENTER))
	await _seconds(14.0)                     # fuochi, colpi da dentro e risveglio (CoffinRise) ne chiedono poco più di dodici
	_check(map.floor_plan().size() > 30, "  la minimappa ha la pianta di tutte le stanze viste")
	var king = map.hall.king
	_check(king.visible and king.is_physics_processing() and king.global_position.y > -0.5, "  il re si alza e combatte")
	_check(not map._omen.hushed and map.get_node(^"Music")._quiet_for.has(&"king"), "  e il silenzio lascia il posto alla sua musica")
	king.health.damage(1.0e6)
	await _seconds(9.0)
	_check(beaten.size() == 1 or root.get_node("Progress").has_beaten(load("res://data/places/place_barrow_%s.tres" % place).king), "  il re è caduto e resta segnato")
	_check(not load("res://game/world/barrow/barrow_log.gd").is_open(map.place), "  la porta fuori si richiude")
	var chests: Array = map.hall.find_children("*", "StaticBody3D", true, false).filter(func(n) -> bool: return n.has_method(&"open_lid"))
	_check(chests.size() == 1 and not map.hall.loot.is_empty(), "  il baule del re è uscito, con dentro qualcosa")
	_check(map._grate.is_open, "  caduto il re la grata alle spalle si riapre")
	var last: int = map.rooms.size() - 1
	if is_instance_valid(king):
		king.queue_free()                  # il corpo sparisce: si torna indietro e si rientra
	await _go(map.hub.to_global(map.hub.at(map.hub.exit_cell)) + Vector3(0, 0, 3.0))
	var went_back: bool = map.here == 0
	await _go(map.hall.to_global(map.hall.CENTER))
	_check(went_back and map.here == last and map._grate.is_open, "  si torna nella sala di mezzo e si rientra, la grata resta aperta")
	var out := [false]
	map.exit_reached.connect(func() -> void: out[0] = true)
	await _go(map.hall.to_global(map.hall.way_out))
	for i in 12:                           # cammina nella luce, poi la nebbia copre tutto
		if not out[0]:
			await _seconds(0.25)
	_check(out[0], "  in cima alla scala si esce")
	root.get_node("Progress").king_beaten.disconnect(on_king)
	map.queue_free()
	await process_frame


## Un'ala dalla porta alla lastra, e ritorno: dalla bassa per l'altra porta, dalle altre rifacendo la strada.
func _wing(map, wing, place: String) -> void:
	for room in wing.rooms:
		var i: int = map.rooms.find(room)
		var way: Vector3 = map.doors[i - 1].global_position
		_check(not map._way_open(i - 1) and not room.visible, "%s, %s: la porta aspetta il PG" % [place, room.name])
		_check(await _open(map.doors[i - 1]), "  si apre")
		_check(map._way_open(i - 1) and room.visible and room.present, "  la strada si apre")
		await _go(Vector3(way.x, 0.0, way.z - 3.0))
		await _frames(4)
		_check(map.here == i and room.visible and _nothing_beyond(map), "  ci si entra, e oltre le altre porte non c'è niente")
		if room.side and room.side.kind in [1, 2]:
			_check(room.side.foes.all(func(foe) -> bool: return not foe.is_in_group(&"targets") and not foe in room.enemies), "  chi sta nella cameretta non conta e non si può agganciare")
		if room.alive() > 0:
			await _seconds(1.0)
			_check(not map._steles.has(room) or map._steles[room].buried != room.corridor,
					"  %s" % ("in un corridoio la lastra non aspetta nessuno" if room.corridor else "finché si muove qualcosa la lastra sta sotto"))
		for enemy in room.enemies:
			enemy.health.damage(100000.0)
		if not room.spot("1").is_empty():
			await _solve(room)
		await _seconds(4.0)
	var stele = map._steles[wing.rooms[-1]]
	await _go(stele.global_position + Vector3(0.0, 0.0, 1.0))
	_player.choose_container(stele._use)
	_check(not stele.buried and _player.container == stele._use, "  finita l'ala spunta la lastra, e si legge")
	stele._use.use(_player)
	await _seconds(0.5)
	_check(map.ring_door.known[stele.ring] and map.hub.powers[wing.fire] < 0.01, "  il suo anello si sblocca")
	if wing.rooms[0].loops:
		_check(await _open(map._bars[wing.rooms[0]]), "  dalla bassa si torna per un'altra porta")
	await _go(map.hub.to_global(map.hub.at(map.hub.exit_cell)) + Vector3(0.0, 0.0, 5.0))
	await _seconds(6.0)
	_check(map.here == 0 and map.hub.visible and _player.is_on_floor(), "  si torna nella sala di mezzo")
	_check(map.hub.powers[wing.fire] > 1.0, "  il suo braciere prende")
	var up: Array = map.hub.enemies.filter(func(e) -> bool: return is_instance_valid(e) and e.is_in_group(&"targets"))
	_check(up.size() == wing.sworn.size() and up.all(func(e) -> bool: return not e.unaware()), "  e chi le aveva giurato si alza (%d)" % up.size())
	for enemy in up:
		enemy.health.damage(100000.0)
	await _seconds(1.0)


## La fonderia e la sala coi forni: ci sono sempre e solo dal Fabbro. Il metallo parte quando si entra, nel canale non si cade e i nemici lo passano dai ponti.
func _foundry(world: Node3D) -> void:
	for place: String in PLACES:
		for seed_value in [1, 2, 3]:
			var there = _make(world, place, seed_value)
			var many: int = there.rooms.filter(func(room) -> bool: return room.has_node(^"Forge")).size()
			if many != int(place == "smith"):
				_check(false, "%s, discesa %d: %d fonderie" % [place, seed_value, many])
			if there.hall.get_script().resource_path.ends_with("barrow_forge_hall.gd") != (place == "smith"):
				_check(false, "%s: la sala del re è quella di un altro" % place)
			there.queue_free()
			await process_frame
	Engine.time_scale = 6.0
	var map = _make(world, "smith", 8)
	var room = map.rooms.filter(func(r) -> bool: return r.has_node(^"Forge"))[0]
	var i: int = map.rooms.find(room)
	for k in i:
		if map.doors[k]:
			map.doors[k].open(true)
	await _go(room.global_position)
	var forge = room.get_node(^"Forge")
	await _seconds(1.0)
	_check(map.here == i and forge._time < 0.0 and forge._fire.process_mode == Node.PROCESS_MODE_DISABLED, "fonderia: sulla soglia è ancora spenta, e le grate non bruciano")
	_check(not room.spot("c").is_empty() and room.find_children("*", "StaticBody3D", true, false).any(func(n) -> bool: return n.has_method(&"open_lid")), "  c'è il baule del giro lungo")
	await _go(room.to_global(Vector3(0.0, 0.0, -5.0)))
	await _seconds(9.0)
	_check(forge._calm > 0.0 and forge._lights.is_empty() and forge._fire.process_mode != Node.PROCESS_MODE_DISABLED, "  dentro, il metallo arriva in fondo e parte la trappola")
	await _go(room.to_global(Vector3(0.0, 0.0, -2.0)))
	var channel: Array = room.spot("~")
	var bridges: Array = room.spot("=") + room.spot("-")
	var wet := 0
	for enemy in room.enemies:             # ognuno dalla parte opposta al PG, tutti insieme
		enemy.global_position = room.to_global(room.at(room.exit_cell) + Vector3(randf_range(-0.5, 0.5), 0.0, 2.5))
		enemy.data = enemy.data.duplicate()
		enemy.data.keep = Vector2.ZERO
		enemy.hunt()
	var over := {}
	var arrived := {}
	for n in 60 * 14:
		await physics_frame
		for enemy in room.enemies:
			if not is_instance_valid(enemy) or not enemy.health.is_alive():
				arrived[enemy] = true          # una vampata mentre passava
				continue
			var at: Vector3 = room.to_local(enemy.global_position)
			var cell := Vector2i(roundi(at.x / 2.0), roundi(at.z / 2.0))
			if cell in channel:
				wet += 1
			if cell in bridges:
				over[enemy] = true
			if at.z > -7.0:
				arrived[enemy] = true
	_check(wet == 0, "  nessun nemico finisce nel metallo (%d)" % wet)
	_check(arrived.size() == room.enemies.size() and over.size() > 0, "  dall'altra riva arrivano tutti dal PG, passando sui ponti (%d di %d)" % [arrived.size(), room.enemies.size()])
	for from: Vector2i in channel.filter(func(cell: Vector2i) -> bool: return room.cells.get(cell + Vector2i.DOWN, "#") == "."):
		_player.global_position = room.to_global(room.at(from) + Vector3(0.0, 0.1, 2.0))
		_player.velocity = Vector3.ZERO
		for n in 40:
			_player.velocity = Vector3(0.0, -1.0, -6.0)
			_player.move_and_slide()
			await physics_frame
		if room.to_local(_player.global_position).z < room.at(from).z + 1.0:
			wet += 1
	_check(wet == 0, "  il PG dalla riva non ci cade")
	map.queue_free()
	await process_frame


## Il re che si avvicina: più roba sua andando verso la sua porta; un segno quando è tutto fermo, più vicino a ogni lastra letta, mai durante
## uno scontro né nella fonderia; coi tre segni, silenzio davanti alla sua porta finché non ci si allontana.
func _omens(world: Node3D) -> void:
	Engine.time_scale = 6.0
	for place: String in PLACES:
		var map = _make(world, place, 8)
		var omen = map._omen
		var share: Array = map.rooms.map(func(room) -> float: return room.grown(1.0))
		_check(is_equal_approx(share[-1], 1.0) and range(1, map.rooms.size() - 1).all(func(i: int) -> bool: return share[i] > 0.9), "%s: c'è roba sua dappertutto %s" % [place, share])
		if place == "hunter":              # chi si ferma ad annusare dietro la porta copre la luce che passa sotto
			var door = map.doors[0]
			door.loom(1.5)
			await _seconds(1.0)
			var dark: float = door.gleaming().get_instance_shader_parameter(&"intensity")
			await _seconds(2.5)
			_check(dark < 0.2 * door.gleam and is_equal_approx(door.gleaming().get_instance_shader_parameter(&"intensity"), door.gleam), "  un'ombra davanti alla luce sotto la porta, poi se ne va")
		for door in map.doors:
			if door:
				door.open(true)
		var fight = map.rooms.filter(func(room) -> bool: return room != map.hall and room != map.hub and not room.enemies.is_empty())[0]
		await _go(fight.to_global(Vector3(0.0, 0.0, -1.5)))
		var hunter = fight.enemies[0]
		if hunter.has_node(^"Sleeper"):
			hunter.get_node(^"Sleeper").wake()
		hunter.hunt()
		_check(not await _sign(omen), "  finché uno lo insegue, niente segni")
		for enemy in fight.enemies:
			enemy.health.damage(1.0e6)
		var heard := []
		var still := 0                     # dove i fuochi sono trappole, o c'è il metallo, il re tace
		for n in 4:                        # un'ala, una lastra, l'ala dopo; poi la sala
			var room = map._wings[n].rooms[-1] if n < 3 else map.hub
			await _go(room.to_global(Vector3(0.0, 0.0, -1.5)))
			for enemy in room.enemies if room != map.hub else []:
				enemy.health.damage(1.0e6)
			if await _sign(omen):
				heard.append(omen.near)
			elif room.spots.has("O") or room.spots.has("v"):
				still += 1
			if n < 3:
				map.ring_door.learn(map._steles[room].ring)
		var rising := heard.duplicate()
		rising.sort()
		_check(heard.size() == 4 - still and heard == rising and heard[-1] == 1.0, "  un segno in ogni ala, più vicino a ogni lastra %s" % [heard])
		await _seconds(6.0)
		_check(map._light.stirred == omen.CALM, "  poi i fuochi tornano come prima")
		var sounds: Array = [map.get_node(^"Music"), map.get_node(^"AmbientSound")]
		await _go(map.ring_door.global_position + Vector3(0.0, 0.0, 4.0))
		await _seconds(0.5)
		_check(omen.hushed and sounds[0]._quiet_for.has(&"door") and sounds[1]._quiet and not await _sign(omen), "  davanti alla sua porta tace tutto")
		await _go(map.hub.global_position)
		await _seconds(0.5)
		_check(not omen.hushed and sounds[0]._quiet_for.is_empty() and not sounds[1]._quiet, "  se ci si allontana i suoni tornano")
		map.queue_free()
		await process_frame


## Il prossimo segno adesso, se può: vero se è arrivato.
func _sign(omen) -> bool:
	var before: int = omen.told
	omen._wait = 0.0
	await _seconds(1.5)
	return omen.told > before


## Ogni morto esce dalla nicchia verso la sua stanza, mai verso la porta; chi finisce oltre i muri torna indietro: se resta vivo e
## irraggiungibile la grata non si apre più. Le asce tagliano anche chi viene da un'altra stanza.
func _nobody_out_of_reach(world: Node3D) -> void:
	Engine.time_scale = 6.0
	var barrow_data = load("res://data/barrows/barrow_hunter.tres")
	var deck: Array = barrow_data.deck
	barrow_data.deck = deck.filter(func(scene) -> bool: return scene.resource_path.get_file() in ["room_gallery.tscn", "room_catacomb.tscn", "room_trap_corridor.tscn"])
	var barrows = load("res://game/world/barrow/barrow_log.gd")
	var dry: Dictionary = barrows.dry_runs.duplicate()
	for seed_value in [1, 2, 3, 4]:
		var map = _make(world, "hunter", seed_value)
		var out := 0
		var asleep := 0
		for room in map.rooms:
			for enemy in room.enemies:
				var sleeper = enemy.get_node_or_null(^"Sleeper")
				if sleeper:
					asleep += 1
					var to: Vector3 = room.to_local(enemy.global_position + sleeper.out * sleeper.STEP_OUT) / 2.0
					var cell := Vector2i(roundi(to.x), roundi(to.z))
					if not room.holds(enemy.global_position + sleeper.out * sleeper.STEP_OUT) or cell == room.exit_cell or room.cells[cell] in room.HIDDEN:
						out += 1
		_check(asleep > 6 and out == 0, "discesa %d: i %d morti nelle nicchie escono dentro la stanza" % [seed_value, asleep])
		if seed_value == 4:
			var fight = map.rooms.filter(func(room) -> bool: return room != map.hall and room != map.hub and not room.enemies.is_empty())[0]
			var enemy = fight.enemies[0]
			for k in range(map.rooms.find(fight)):
				map.doors[k].open(true)
			await _go(fight.global_position + Vector3(0, 0, -0.5))
			enemy.get_node(^"Sleeper").wake()
			await _seconds(1.5)
			enemy.global_position += Vector3(60.0, 0.0, 0.0)
			await _seconds(2.0)
			_check(fight.holds(enemy.global_position), "  chi finisce oltre i muri torna nella stanza")
			var axe = map.find_children("*", "BarrowAxe", true, false)[0]
			enemy.health.reset()
			axe.strike_foes(func(body) -> bool: return body == enemy, Vector3.ZERO)
			_check(enemy.health.health < enemy.health.max_health, "  le trappole feriscono chi viene da un'altra stanza")
			var by: Vector3 = axe.player.global_position
			_check(axe.hush(by) == 0.0 and axe.hush(by + Vector3(6, 0, 0)) < -9.0 and axe.hush(by + Vector3(10, 0, 0)) == -INF,
					"  le trappole si sentono piano da lontano e per niente oltre 9 m dal PG")
		map.queue_free()
		await process_frame
	_check(barrows.dry_runs == dry, "entrare senza abbattere il re non tocca la garanzia dell'oggetto unico")
	barrow_data.deck = deck


## Il muro crepato si sfonda; con «Ritorno» chi cade si rialza una volta, con «Digiuno» il cibo non cura.
func _secret_and_trials(world: Node3D) -> void:
	var trials = load("res://game/world/barrow/barrow_trials.gd")
	for id: StringName in [&"again", &"fast", &"blood"]:
		trials.toggle(id, true)
	Engine.time_scale = 6.0
	var map = _make(world, "hunter", 8)
	_check(map.trials.size() == 3 and trials.lit.is_empty(), "le prove valgono per una discesa sola")
	_check(_player.fasting, "  digiuno: quello che cura non si usa")
	var with_secret: Array = map.rooms.filter(func(room) -> bool: return room.secret != null)
	_check(not with_secret.is_empty(), "  c'è una stanza nascosta")
	if not with_secret.is_empty():
		var room = with_secret[0]
		_wake_room(map, room)
		var hidden: Array = room.find_children("*", "StaticBody3D", true, false).filter(func(n) -> bool: return n.has_method(&"open_lid") and not n.visible)
		_check(hidden.size() == 1, "  il suo baule non si vede sulla minimappa")
		room.secret.smash()
		await _seconds(6.0)
		_check(hidden[0].visible, "  sfondato il muro il baule c'è")
		_check(not is_instance_valid(room._cover), "  sfondato il muro si vede dentro")
	var fighting: Array = map.rooms.filter(func(room) -> bool: return room != map.hall and room != map.hub and not room.enemies.is_empty())
	var fight = fighting[0]
	_wake_room(map, fight)
	var many: int = fight.alive()
	for enemy in fight.enemies.duplicate():
		enemy.health.damage(1.0e6)
	await _frames(3)
	_check(fight.alive() == many, "  ritorno: chi cade conta ancora")
	fight.enemies[0].queue_free()          # frugato e svuotato prima che si rialzi
	await _seconds(4.0)
	_check(fight.enemies.filter(func(e) -> bool: return is_instance_valid(e) and e.health.is_alive()).size() == many, "  ritorno: si rialzano")
	map.queue_free()
	await process_frame
	_check(not _player.fasting, "  usciti, si mangia di nuovo")


## Tumulo senza fondo: due piani, un aiuto scelto, poi il piano del re.
func _depths(world: Node3D) -> void:
	var barrows = load("res://game/world/barrow/barrow_log.gd")
	barrows.go_deeper = true
	var map = _make(world, "nameless", 3)
	var depths = map.depths
	_check(depths != null and not barrows.go_deeper and map.hall == null, "senza fondo: piano 1, senza sala del re")
	var health: float = _player.health.max_health
	for floor_number in [1, 4]:
		depths.depth = floor_number
		_check(map.doors[-1] != null and not map.doors[-1].is_open, "  anche la scala per il piano sotto ha la sua porta")
		for door in map.doors:
			if door:
				door.open(true)
		await _go(map._down)
		await _seconds(1.0)
		var view = depths.get_children()[-1] if depths.get_child_count() else null
		_check(view != null and _player.frozen, "  piano %d finito: si sceglie" % floor_number)
		view.chosen.emit(1)
		view.queue_free()
		_player.frozen = false
		await _frames(4)
		_check(depths.depth == floor_number + 1 and map.here == 0 and _player.global_position.y > 2.0, "  si riparte in cima alla scala del piano %d" % depths.depth)
		_check(is_equal_approx(map.rooms[0].deep, floor_number / 5.0), "  e il re è un piano più vicino")
	_check(_player.health.max_health > health, "  l'aiuto scelto vale")
	_check(barrows.depth_record == 4, "  il record resta")
	_check(map.hall != null and depths.is_king_floor() and map.trials.size() == 1, "  al quinto piano c'è un re, con una regola in più")
	var arms := 0
	for i in 200:
		arms += map._king_loot().keys().filter(func(item) -> bool: return item in map.data.uniques).size()
	_check(arms > 60 and arms < 100, "  le armi del Senza Nome non piovono: %d ogni 200 re dei piani" % arms)
	map.queue_free()
	await process_frame
	await process_frame
	_check(is_equal_approx(_player.health.max_health, health), "  usciti, l'aiuto finisce")
	var feats: Node = root.get_node("Saga").feats
	feats._reached[&"feat_floors"] = 3
	barrows.go_deeper = true
	map = _make(world, "nameless", 3)
	_check(map.depths.taken.size() == 1, "  con l'oro dei piani si parte già con un aiuto")
	feats._reached.clear()
	map.queue_free()
	await process_frame
	await process_frame
	barrows._load({})


func _solve(room) -> void:
	var stones: Array = room.find_children("*", "", true, false).filter(func(n) -> bool: return n.has_method(&"lock"))
	_check(stones.size() == 3, "  tre pilastri da girare")
	for a in 3:
		for b in 3:
			for c in 3:
				if stones[0].locked:
					return
				await stones[2].turn()
			await stones[1].turn()
		await stones[0].turn()


## Le stanze mai viste: niente si vede, si muove, sta sulla minimappa o si può agganciare.
func _nothing_beyond(map) -> bool:
	var plan: Array = map.floor_plan()
	for room in map.rooms:
		if map._known.has(room):
			continue
		if room.visible or room.present:
			return false
		var middle: Vector3 = room.to_global(room.at(room.exit_cell if room.exit_cell != Vector2i.ZERO else Vector2i(0, -3)))
		if plan.any(func(tile: Rect2) -> bool: return tile.has_point(Vector2(middle.x, middle.z))):
			print("       sulla mappa %s" % room.name)
			return false
		for group: StringName in [&"targets", &"containers", &"map_markers"]:
			for node: Node in get_nodes_in_group(group):
				if room.is_ancestor_of(node):
					print("       %s nel gruppo %s da %s" % [node.name, group, room.name])
					return false
	return true


## Come il giocatore: davanti alla porta, pulsante, e si aspetta che i battenti siano fermi.
func _open(door) -> bool:
	await _go(door.to_global(Vector3(0.0, 0.0, 1.2)))
	_player.choose_container(door.get_node(^"Loot"))
	var use = door.get_node(^"Loot")
	if _player.container != use:
		print("       il pulsante offre %s" % _player.container)
		return false
	use.use(_player)
	await _seconds(1.8)
	return door.is_open


## Accesa senza passarci: le prove guardano una stanza sola.
func _wake_room(map, room) -> void:
	map.set_process(false)
	map.set_physics_process(false)
	room.visible = true
	room.set_awake(true)


func _go(where: Vector3) -> void:
	_player.global_position = where + Vector3.UP * 0.1
	_player.velocity = Vector3.ZERO
	await _frames(3)


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _seconds(s: float) -> void:
	await create_timer(s, true, true).timeout
