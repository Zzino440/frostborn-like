extends SceneTree
## Prova headless della casa che lavora (docs/gameplay.md → «La casa che lavora»): i quattro pezzi si creano, si piazzano dalla
## Costruzione e si smontano senza perdere niente; orto, passo e cibo del taglialegna, anche a gioco chiuso; semi; «Ritira tutto»
## e «Rimetti al lavoro». Salvataggio in un file temporaneo (user://test_homestead/).
## timeout 180 Godot_Game_Engine_4.7.2_console.exe --headless --path . --fixed-fps 60 --script tools/godot/test_homestead.gd
## Esce con 0 se tutto passa (riga finale `HOMESTEAD ok`), 1 altrimenti.

const SAVE := "user://test_homestead/character.json"
const ITEM := "res://data/items/%s.tres"
const PIECE := "res://data/build/%s.tres"
const SPOT_CHEST := 2
const SPOT_STATION := 3
const HOUR := 3600.0
const PIECES := ["build_garden", "build_woodcutter", "build_chopping_block", "build_woodshed"]
const SPOTS := [Vector3i(1, 3, 3), Vector3i(3, 3, 3), Vector3i(1, 5, 3), Vector3i(3, 5, 3)]

var _fails := 0
var _main: Node
var _player: CharacterBody3D
var _plot: Node3D
var _home: Node
var _supplies: GDScript
var _station: GDScript
var _wood: ItemData
var _meat: ItemData
var _berry: ItemData
var _seed: ItemData
var _notices: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for f in [SAVE, SAVE + ".bak"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	var save_game: Node = root.get_node("SaveGame")
	save_game.path = SAVE
	save_game.enabled = true
	_home = root.get_node("Homestead")
	_supplies = load("res://game/systems/crafting/supplies.gd")
	_station = load("res://game/systems/crafting/crafting_station.gd")
	_station.clock_offset = 0.0
	_wood = load(ITEM % "resources/res_wood_base")
	_meat = load(ITEM % "resources/res_meat_wolf")
	_berry = load(ITEM % "resources/res_berry_base")
	_seed = load(ITEM % "resources/res_seed_berry")
	await _start()
	var hear := func(_icon: Variant, title: Variant, text: Variant) -> void: _notices.append("%s · %s" % [title, text])
	var events: GDScript = load("res://game/systems/events/game_events.gd")
	events.notice.connect(hear)
	var hearth: Node = root.get_node("Hearth")
	hearth.level = 5
	_plot.place(load(PIECE % "build_floor_wood"), Vector2i(1, 1))
	_plot.place(load(PIECE % "build_chest_wood"), Vector3i(1, 1, SPOT_CHEST))
	var home: Vector3 = _plot.cell_transform(Vector2i(6, 10)).origin
	_player.global_position = Vector3(home.x, _player.global_position.y, home.z)
	await _frames(5)
	var chest: Node = _plot.node_at(Vector3i(1, 1, SPOT_CHEST)).get_node("Loot")

	# 1. I quattro pezzi: creati dal Crafting, piazzati dalla Costruzione
	var crafting: GDScript = load("res://game/systems/crafting/crafting.gd")
	var build: Control = _main.find_child("BuildPanel", true, false)
	build.show()
	await process_frame
	build._on_tab(1)
	for i in PIECES.size():
		var recipe: Resource = load("res://data/recipes/recipe_%s.tres" % PIECES[i])
		_player.inventory.clear()
		for item: ItemData in recipe.ingredients:
			_player.inventory.add_item(item, recipe.ingredients[item])
		_check(crafting.craft(recipe, _player.inventory), "%s: creato" % PIECES[i])
		var piece: Resource = load(PIECE % PIECES[i])
		var at: int = _plot.pieces.find(piece)
		_check(at >= 0 and build._tiles[at].visible, "%s: negli Arredi" % PIECES[i])
		build._pick(at)
		build._move_ghost(build._screen_of(_plot.spot_transform(SPOTS[i]).origin))
		_check(build._reason == "", "%s: si può mettere (%s)" % [PIECES[i], build._reason])
		build._on_confirm()
		await process_frame
		_check(_plot.stations.values().any(func(node: Node) -> bool: return node.get_meta(&"piece") == piece)
				and _player.inventory.get_item_count(recipe.result) == 0, "%s: piazzato" % PIECES[i])
	build.hide()
	_check(_home.state() == &"no_one", "capanno senza Bersi: nessuno lavora")
	await _frames(3)
	var garden: Node = _node("build_garden")
	var hut: Node = _node("build_woodcutter")
	_check(hut.most() == 32 and is_equal_approx(hut.every, 960.0), "ceppo e tettoia contano (%d, %.0f s)" % [hut.most(), hut.every])

	# 2. Il secondo orto
	var garden_piece: Resource = load(PIECE % "build_garden")
	hearth.level = 4
	_check(_plot.check(garden_piece, Vector3i(8, 2, SPOT_STATION)) == "Un altro al focolare 5", "secondo orto al 4: no")
	hearth.level = 5
	_check(_plot.check(garden_piece, Vector3i(8, 2, SPOT_STATION)) == "", "secondo orto al 5: sì")
	_plot.place(garden_piece, Vector3i(8, 2, SPOT_STATION))
	_check(_plot.check(garden_piece, Vector3i(8, 4, SPOT_STATION)) == "Ne bastano 2", "terzo orto: no")
	_plot.remove(Vector3i(8, 2, SPOT_STATION))

	# 3. Orto
	_player.inventory.clear()
	_player.inventory.add_item(_seed, 3)
	_player.inventory.add_item(load(ITEM % "resources/res_seed_fiber"), 1)
	_check(garden.sow_empty(_player) == 4 and garden.free_plots() == 0 and _player.inventory.get_item_count(_seed) == 0, "seminati i 4 solchi")
	_pass(1.5 * HOUR)
	garden.update()
	_check(garden.stock() == 4, "1 h e mezza: uno a solco (%d)" % garden.stock())
	_supplies.collect_all(_player)
	_pass(0.5 * HOUR)
	garden.update()
	_check(garden.stock() == 4, "raccolto a metà: la mezz'ora resta (%d)" % garden.stock())
	root.get_node("Seasons").days += 1
	garden.update()
	_check(garden.stock() == 8, "un'uscita vale un'ora (%d)" % garden.stock())
	_pass(100 * HOUR)
	garden.update()
	_check(garden.stock() == 16, "pieno: 16 (%d)" % garden.stock())
	_check(_plot.removal_block(_spot("build_garden")) == "Raccogli prima l'orto", "pieno non si smantella")
	_empty(chest)
	_supplies.collect_all(_player)
	_check(_plot.refund(_spot("build_garden")).get(_seed, 0) >= 1, "smantellato rende i semi")

	# 4. Taglialegna: passo, cibo, gioco chiuso
	root.get_node("Folk").here.append(&"folk_bersi")
	_empty(chest)
	_player.inventory.clear()
	_begin(hut)
	_pass(24 * 60.0 * 3)
	hut.update()
	_check(hut.stock() == 3 and _home.fed == 0 and _home.state() == &"slow", "senza cibo: un legno ogni 24 min, mai fermo (%d)" % hut.stock())
	_begin(hut)
	chest.inventory.add_item(_meat, 7)
	_pass(16 * 60.0 * 12 + 24 * 60.0)   # 7 carni, ne lascia 5: 12 legni a passo pieno, il tredicesimo piano
	var saved: Dictionary = _plot.to_dict()
	_reload(saved)
	hut = _node("build_woodcutter")
	chest = _plot.node_at(Vector3i(1, 1, SPOT_CHEST)).get_node("Loot")
	_check(hut.stock() == 13 and _home.fed == 0 and chest.inventory.get_item_count(_meat) == 5,
			"a gioco chiuso: 12 legni pagati e 1 no, restano 5 carni (%d, %d, %d)" % [hut.stock(), _home.fed, chest.inventory.get_item_count(_meat)])
	await _frames(3)
	saved = _plot.to_dict()
	_reload(saved)
	hut = _node("build_woodcutter")
	chest = _plot.node_at(Vector3i(1, 1, SPOT_CHEST)).get_node("Loot")
	_check(hut.stock() == 13 and chest.inventory.get_item_count(_meat) == 5, "riletta subito: niente contato due volte")
	_begin(hut)
	_empty(chest)
	chest.inventory.add_item(_meat, 20)
	_pass(200 * HOUR)
	_reload(_plot.to_dict())
	hut = _node("build_woodcutter")
	chest = _plot.node_at(Vector3i(1, 1, SPOT_CHEST)).get_node("Loot")
	_check(hut.stock() == 32 and chest.inventory.get_item_count(_meat) == 14 and _home.fed == 4,
			"via una settimana: 32 legni, 6 carni, 4 legni ancora pagati (%d, %d, %d)" % [hut.stock(), chest.inventory.get_item_count(_meat), _home.fed])
	_check(_home.state() == &"full", "catasta piena")
	_begin(hut, false)
	_pass(24 * 60.0)
	hut.update()
	_check(hut.stock() == 1 and chest.inventory.get_item_count(_meat) == 14, "«Può prendere la carne» spento: non tocca i bauli")
	_player.inventory.add_item(load(ITEM % "consumables/con_meat_roast"), 1)
	_check(_home.feed(load(ITEM % "consumables/con_meat_roast"), _player) and _home.fed == 12 and _home.state() == &"working", "un arrosto a mano: 12 legni")
	_home.fed = 70
	_check(not _home.can_feed(_meat), "la ciotola non trabocca")
	_begin(hut)
	_home.fed = 5
	_empty(chest)
	_pass(16 * 60.0 * 2.5)
	_plot.remove(_spot("build_chopping_block"))
	await _frames(3)
	_check(hut.stock() == 2 and is_equal_approx(hut.done, 0.5) and is_equal_approx(hut.every, 1200.0), "ceppo tolto a metà: il fatto resta (%d, %.2f)" % [hut.stock(), hut.done])
	_station.clock_offset -= HOUR
	hut.update()
	_check(hut.stock() == 2 and hut.done >= 0.49, "orologio indietro: niente perso")

	# 5. Semi
	_home.picks = {}
	_home.found = {}
	_player.inventory.clear()
	var bush := (load("res://game/world/pickup/pickup_berry_bush.tscn") as PackedScene).instantiate()
	var got: Array[int] = []
	for i in 13:
		var before: int = _player.inventory.get_item_count(_seed)
		_home.on_plant_picked(bush, _player)
		if _player.inventory.get_item_count(_seed) > before:
			got.append(i + 1)
	bush.free()
	_check(got == [1, 5, 9, 13], "semi: il primo subito, poi uno ogni quattro (%s)" % [got])

	# 6. Ritira tutto, Rimetti al lavoro
	_empty(chest)
	_player.inventory.clear()
	var fame: int = root.get_node("Progress").fame
	_pass(16 * HOUR)
	garden = _node("build_garden")
	for station in [garden, hut]:
		station.update()
	var ready: int = _supplies.waiting(_player)
	var here := _all()
	_notices.clear()
	_check(ready == 48 and _supplies.collect_all_and_tell(_player) == 48 and _supplies.waiting(_player) == 0 and _all() == here,
			"ritirati tutti e 48, contati (%d)" % ready)
	_check(_notices.size() == 1 and _notices[0].begins_with("Ritirato · 32 Legno"), "un avviso solo: %s" % [_notices])
	_check(root.get_node("Progress").fame == fame, "niente Fama per quello che fanno gli altri")
	var bench_piece: Resource = load(PIECE % "build_workbench")
	_plot.place(bench_piece, Vector3i(8, 2, SPOT_STATION))
	var bench: Node = _plot.node_at(Vector3i(8, 2, SPOT_STATION))
	_empty(chest)
	chest.inventory.add_item(_wood, 60)
	bench.put(_wood, 4)
	_pass(24 * HOUR)
	bench.update()
	_supplies.collect_all(_player)
	_check(bench.is_idle() and bench.last != null and _supplies.to_restart(_player) == 1, "banco finito: si può rimettere al lavoro")
	here = _all()
	_check(_supplies.restart_all(_player) == 1 and bench.is_working() and _all() == here, "rimesso al lavoro coi bauli (%d legni)" % bench.material.quantity)
	events.notice.disconnect(hear)

	print("HOMESTEAD ok" if _fails == 0 else "HOMESTEAD %d errori" % _fails)
	_station.clock_offset = 0.0
	quit(0 if _fails == 0 else 1)


func _start() -> void:
	change_scene_to_file("res://game/main/main.tscn")
	while current_scene == null:
		await process_frame
	_main = current_scene
	_player = _main.get_node("Player")
	while _player.process_mode == Node.PROCESS_MODE_DISABLED:
		await process_frame
	_plot = _main.map.get_node("BasePlot")
	await _frames(10)


## Il recinto si svuota e si rilegge, come tornando a casa o riaprendo il gioco.
func _reload(saved: Dictionary) -> void:
	for built: Dictionary in [_plot.floors, _plot.walls, _plot.chests, _plot.stations, _plot.decor]:
		for node: Node in built.values():
			node.free()
		built.clear()
	_plot._load(saved)


func _node(piece: String) -> Node:
	return _plot.node_at(_spot(piece))


func _spot(piece: String) -> Variant:
	for spot: Vector3i in _plot.stations:
		if String(_plot.stations[spot].get_meta(&"piece").id) == piece:
			return spot
	return null


## Catasta e ciotola vuote, lavoro da cominciare adesso.
func _begin(hut: Node, takes_meat := true) -> void:
	hut.output.inventory.clear()
	hut.at = 0.0
	hut.done = 0.0
	_home.fed = 0
	_home.takes_meat = takes_meat
	hut.update()


func _empty(chest: Node) -> void:
	chest.inventory.clear()


## Tutti i pezzi fra zaino, bauli e stazioni.
func _all() -> Dictionary:
	var out := {}
	var slots: Array = _player.inventory.slots.duplicate()
	for spot: Variant in _plot.chests:
		slots.append_array(_plot.chests[spot].get_node("Loot").inventory.slots)
	for station: Node in _supplies.stations(_player):
		slots.append_array(station.output.inventory.slots)
		slots.append_array([station.material, station.fuel_slot])
	for slot: Variant in slots:
		if slot.item:
			out[slot.item.id] = out.get(slot.item.id, 0) + slot.quantity
	return out


func _pass(seconds: float) -> void:
	_station.clock_offset += seconds


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _check(ok: bool, what: String) -> void:
	print(("  ok  " if ok else "  NO  ") + what)
	if not ok:
		_fails += 1
