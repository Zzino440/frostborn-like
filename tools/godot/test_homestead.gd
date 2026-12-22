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
	var card: Node = root.find_child("Homecoming", true, false)
	card._fill(true)
	var first: Button = card.get_node("%Lines").get_child(0)
	_check(first.text == "Ritira tutto: 48 pezzi pronti", "scheda del ritorno: %s" % first.text)
	card.get_node("%Lines").get_child(0).pressed.emit()
	_check(ready == 48 and _supplies.waiting(_player) == 0 and _all() == here,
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
	_pinned()
	await _tight()
	_rare_seeds()
	await _pieces_away()
	await _file()
	events.notice.disconnect(hear)

	print("HOMESTEAD ok" if _fails == 0 else "HOMESTEAD %d errori" % _fails)
	_station.clock_offset = 0.0
	quit(0 if _fails == 0 else 1)


func _chest() -> Node:
	return _plot.node_at(Vector3i(1, 1, SPOT_CHEST)).get_node("Loot")


## «Rimetti al lavoro» e il pezzo segnato: quello che gli serve resta nei bauli, fibre delle funi comprese; il resto si divide.
func _pinned() -> void:
	var saga: Node = root.get_node("Saga")
	var fiber: ItemData = load(ITEM % "resources/res_fiber_base")
	var ore: ItemData = load(ITEM % "resources/res_ore_iron_base")
	var bench: Node = _plot.node_at(Vector3i(8, 2, SPOT_STATION))
	root.get_node("Progress").level = 25
	for at in [["build_forge", 4], ["build_loom", 6]]:
		_plot.place(load(PIECE % at[0]), Vector3i(8, at[1], SPOT_STATION))
	var forge: Node = _node("build_forge")
	var loom: Node = _node("build_loom")
	bench.last = load("res://data/recipes/recipe_res_plank_base.tres")
	forge.last = load("res://data/recipes/recipe_res_ingot_iron_base.tres")
	loom.last = load("res://data/recipes/recipe_res_cloth_base.tres")
	var stop := func() -> void:
		for station: Node in [bench, forge, loom]:
			station.material.item = null
			station.material.quantity = 0
			station.fuel_slot.item = null
			station.fuel_slot.quantity = 0
			station.output.inventory.clear()
			station.update()
	stop.call()
	_player.inventory.clear()
	_empty(_chest())
	var fill := func() -> void:
		_empty(_chest())
		_chest().inventory.add_item(_wood, 12)
		_chest().inventory.add_item(ore, 20)
		_chest().inventory.add_item(fiber, 14)
	fill.call()
	saga.pin(null)
	_check(_supplies.to_restart(_player) == 3 and _supplies.restart_all(_player) == 3 and [bench, forge, loom].all(func(n: Node) -> bool: return n.is_working())
			and bench.material.quantity == 8 and forge.fuel_slot.quantity == 4 and loom.material.quantity == 14,
			"poca legna: 8 al banco e 4 alla fucina, lavorano tutte (%d, %d, %d)" % [bench.material.quantity, forge.fuel_slot.quantity, loom.material.quantity])
	stop.call()
	fill.call()
	saga.pin(load("res://data/recipes/recipe_build_chest_wood.tres"))   # 10 legna, 4 fibre, 1 fune (3 fibre)
	_check(_supplies.restart_all(_player) == 2 and _chest().inventory.get_item_count(_wood) == 10 and _chest().inventory.get_item_count(fiber) == 8,
			"baule segnato: restano 10 legna e almeno 7 fibre (%d, %d)" % [_chest().inventory.get_item_count(_wood), _chest().inventory.get_item_count(fiber)])
	stop.call()
	_empty(_chest())
	_chest().inventory.add_item(_wood, 10)
	_check(_supplies.to_restart(_player) == 0 and _supplies.restart_all(_player) == 0 and _chest().inventory.get_item_count(_wood) == 10, "c'è solo quello che serve: niente parte")
	_player.inventory.add_item(_wood, 10)
	_check(_supplies.to_restart(_player) == 1, "i 10 dello zaino coprono il pezzo segnato: i bauli sono liberi")
	saga.pin(load("res://data/recipes/recipe_build_woodcutter.tres"))   # vuole assi, che mancano: farle è lavorare per lui
	_player.inventory.clear()
	_check(_supplies.restart_all(_player) == 1 and bench.is_working(), "le assi che mancano al pezzo segnato si fanno")
	saga.pin(null)
	stop.call()
	for at in [4, 6]:
		_plot.remove(Vector3i(8, at, SPOT_STATION))


## Poco posto: «Ritira tutto» lascia dov'è quello che non entra, e lo dice; senza bauli va nello zaino.
func _tight() -> void:
	var stone: ItemData = load(ITEM % "resources/res_stone_base")
	var garden: Node = _node("build_garden")
	var hut: Node = _node("build_woodcutter")
	_home.takes_meat = false
	for slots: Array in [_chest().inventory.slots, _player.inventory.slots]:
		for slot: Variant in slots:
			slot.item = stone
			slot.quantity = stone.max_stack
			slot.wear = 0.0
	_pass(100 * HOUR)
	for station in [garden, hut]:
		station.update()
	_chest().inventory.slots[0].item = _wood
	_chest().inventory.slots[0].quantity = 15
	var ready: int = _supplies.waiting(_player)
	var here := _all()
	_notices.clear()
	_check(_supplies.collect_all_and_tell(_player) == 5 and _supplies.waiting(_player) == ready - 5 and _all() == here,
			"quasi pieni: ritirati 5, il resto aspetta (%d)" % _supplies.waiting(_player))
	_check(_notices.size() == 2 and _notices[1] == "Magazzino pieno · %d pezzi aspettano dove sono" % (ready - 5), "e si dice: %s" % [_notices])
	_notices.clear()
	_check(_supplies.collect_all_and_tell(_player) == 0 and _notices.size() == 1 and _all() == here, "pieni del tutto: niente si muove")
	_player.inventory.clear()
	_empty(_chest())
	_plot.remove(Vector3i(1, 1, SPOT_CHEST))
	await process_frame
	var left: int = _supplies.waiting(_player)
	_check(left > 0 and _supplies.collect_all(_player).values().reduce(func(a: int, b: int) -> int: return a + b, 0) == left
			and _supplies.waiting(_player) == 0, "senza bauli va nello zaino (%d)" % left)
	_plot.place(load(PIECE % "build_chest_wood"), Vector3i(1, 1, SPOT_CHEST))
	_player.inventory.clear()


## Dopo l'ottavo un seme ogni venti; a zaino pieno esce alla presa dopo.
func _rare_seeds() -> void:
	var bush := (load("res://game/world/pickup/pickup_berry_bush.tscn") as PackedScene).instantiate()
	_home.picks = {}
	_home.found = {"res_seed_berry": 8}
	for i in 19:
		_home.on_plant_picked(bush, _player)
	_check(_player.inventory.get_item_count(_seed) == 0, "nove semi: non prima di venti prese")
	for slot: Variant in _player.inventory.slots:
		slot.item = _wood
		slot.quantity = _wood.max_stack
	_home.on_plant_picked(bush, _player)
	_check(_home.found.res_seed_berry == 8, "zaino pieno: il seme non si perde")
	_player.inventory.clear()
	_home.on_plant_picked(bush, _player)
	_check(_player.inventory.get_item_count(_seed) == 1 and _home.found.res_seed_berry == 9 and _home.picks.res_seed_berry == 0, "esce alla presa dopo")
	bush.free()
	_player.inventory.clear()


## Cambiare pianta, togliere la tettoia a catasta piena, smontare il capanno, un pezzo salvato che non ha più posto.
func _pieces_away() -> void:
	var garden: Node = _node("build_garden")
	var hut: Node = _node("build_woodcutter")
	var fiber: ItemData = load(ITEM % "resources/res_fiber_base")
	var fiber_seed: ItemData = load(ITEM % "resources/res_seed_fiber")
	_player.inventory.clear()
	_player.inventory.add_item(fiber_seed, 1)
	_pass(2 * HOUR)
	garden.update()
	var at: int = garden.plants.find_custom(func(plant: Variant) -> bool: return plant.gives == _berry)
	var ripe: int = garden.output.inventory.slots[at].quantity
	_check(garden.sow(at, load("res://data/plants/plant_fiber.tres"), _player) and _player.inventory.get_item_count(_berry) == ripe and ripe == 2
			and _player.inventory.get_item_count(_seed) == 1 and _player.inventory.get_item_count(fiber_seed) == 0, "cambiata pianta: raccolto e seme tornano (%d)" % ripe)
	_check(garden.grown(at) == 0.0 or garden.grown(at) < 0.01, "e la nuova riparte da zero")

	_pass(100 * HOUR)
	hut.update()
	_check(hut.stock() == 32, "catasta alta")
	_plot.remove(_spot("build_woodshed"))
	await _frames(3)
	_check(hut.stock() == 32 and hut.most() == 20 and _home.state() == &"full", "tolta la tettoia: i 32 legni restano")
	_supplies.collect_all(_player)
	_pass(200 * HOUR)
	hut.update()
	_check(hut.stock() == 20, "e poi si ferma a 20 (%d)" % hut.stock())
	_supplies.collect_all(_player)
	_home.fed = 30
	_plot.remove(_spot("build_woodcutter"))
	await _frames(3)
	_check(_home.fed == 30 and _home.hut() == null and _home.state() == &"no_hut", "smontato il capanno la ciotola resta piena")

	# un capanno costruito prima che arrivi lui: aspetta, niente tempo regalato
	root.get_node("Folk").here.erase(&"folk_bersi")
	_plot.place(load(PIECE % "build_woodcutter"), SPOTS[1])
	hut = _node("build_woodcutter")
	_pass(50 * HOUR)
	hut.update()
	root.get_node("Folk").here.append(&"folk_bersi")
	hut.update()
	_check(hut.stock() == 0, "costruito prima di Bersi: parte quando arriva (%d)" % hut.stock())

	# il focolare al posto dell'orto e del banco: tutto torna
	_player.inventory.clear()
	garden.update()
	var plants: Array = garden.to_save().plants
	var spot: Vector2i = _plot.hearth_cell
	_plot._load({"hearth": [spot.x, spot.y], "pieces": [
		{"piece": "build_garden", "cell": [spot.x, spot.y], "data": garden.to_save()},
		{"piece": "build_workbench", "cell": [spot.x, spot.y], "data": {"material": [_wood.resource_path, 30], "fuel": null, "items": [["res://data/items/resources/res_plank_base.tres", 3]]}}]})
	await _frames(3)
	var bag: Node = _player.inventory
	_check(bag.get_item_count(_seed) == plants.count("berry") and bag.get_item_count(fiber_seed) == plants.count("fiber")
			and bag.get_item_count(_berry) + bag.get_item_count(fiber) == garden.stock() and bag.get_item_count(load(ITEM % "build/build_garden")) == 1,
			"orto senza posto: semi, raccolto e pezzo tornano")
	_check(bag.get_item_count(_wood) == 30 and bag.get_item_count(load(ITEM % "resources/res_plank_base")) == 3, "e quello che il banco stava lavorando")


## Il file vero: due orti, ciotola e capanno riletti dal disco dopo una notte, e tutto contato una volta sola.
func _file() -> void:
	var save_game: Node = root.get_node("SaveGame")
	var seasons: Node = root.get_node("Seasons")
	_player.inventory.clear()
	_empty(_chest())
	_chest().inventory.add_item(_meat, 7)
	_plot.place(load(PIECE % "build_garden"), Vector3i(10, 2, SPOT_STATION))
	var second: Node = _plot.node_at(Vector3i(10, 2, SPOT_STATION))
	_player.inventory.add_item(_seed, 2)
	second.sow_empty(_player)
	_begin(_node("build_woodcutter"))
	_check(_home.fed == 6 and _chest().inventory.get_item_count(_meat) == 6, "ha mangiato appena seduto")
	_home.takes_meat = true
	save_game.save()
	_pass(4 * HOUR)
	for i in 2:   # chiuso, riaperto; e subito di nuovo
		_home.fed = 99
		seasons.days = 0
		var saved: Dictionary = save_game.load_data()
		if not &"folk_bersi" in root.get_node("Folk").here:   # finché data/folk/ non ha lui, il file lo scarta
			root.get_node("Folk").here.append(&"folk_bersi")
		_reload(saved.base)
		await _frames(3)
		var hut: Node = _node("build_woodcutter")
		second = _plot.node_at(Vector3i(10, 2, SPOT_STATION))
		_check(hut.stock() == 12 and _home.fed == 0, "dal file: 12 legni in 4 ore (%d, ciotola %d)" % [hut.stock(), _home.fed])
		_check(_chest().inventory.get_item_count(_meat) == 5 and second.stock() == 8 and _plot.stations.values().filter(
				func(node: Node) -> bool: return node is Garden).size() == 2, "due orti riletti, 8 pezzi dal secondo; carne %d" % _chest().inventory.get_item_count(_meat))
		save_game.save()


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
	hut.update()   # comincia…
	hut.update()   # …e, se può, mangia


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
