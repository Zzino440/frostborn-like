extends SceneTree
## Prova cattiva della casa che lavora (docs/gameplay.md → «La casa che lavora»): mosse a caso (tempo che passa, uscite, orologio
## indietro, partita chiusa e riaperta dal file, pezzi smontati e rimessi, semina, cibo, bauli pieni) con i conti tenuti a parte, poi
## cinque giorni a 1, 2 e 4 visite coi pezzi veri: quota coperta e carne mangiata. Salva in user://test_homestead_hard/.
## timeout 170 Godot_Game_Engine_4.7.2_console.exe --headless --path . --fixed-fps 60 --script tools/godot/test_homestead_hard.gd
## Esce con 0 se tutto passa (riga finale `HOMEHARD ok`), 1 altrimenti.

const SAVE := "user://test_homestead_hard/character.json"
const RES := "res://data/items/resources/res_%s.tres"
const PIECE := "res://data/build/%s.tres"
const SPOT_CHEST := 2
const SPOTS := {"build_garden": Vector3i(1, 3, 3), "build_woodcutter": Vector3i(3, 3, 3), "build_chopping_block": Vector3i(1, 5, 3), "build_woodshed": Vector3i(3, 5, 3)}
const HOUR := 3600.0
const SEEDS := [1, 2, 3, 4]
const STEPS := 220
## Cinque giorni: [atto, aiuti, orti, legna e piante che servono a sessione, carne trovata a uscita] (balance_report.gd → AIUTI).
const ACTS := [["I", false, 1, 43, 31, 2], ["II", true, 2, 47, 67, 5]]
const GAPS := {1: [24.0], 2: [10.0, 14.0], 4: [4.0, 5.0, 5.0, 10.0]}
const DAYS := 5
const MOST := 0.9            ## quota massima (docs/balance.md → regola 7)

var _fails := 0
var _main: Node
var _player: CharacterBody3D
var _plot: Node3D
var _home: Node
var _seasons: Node
var _save: Node
var _supplies: GDScript
var _station: GDScript
var _wood: ItemData
var _meat: ItemData
var _roast: ItemData
var _dice := RandomNumberGenerator.new()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for f in [SAVE, SAVE + ".bak", SAVE + ".day.bak"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	_save = root.get_node("SaveGame")
	_save.path = SAVE
	_save.enabled = true
	_home = root.get_node("Homestead")
	_seasons = root.get_node("Seasons")
	_supplies = load("res://game/systems/crafting/supplies.gd")
	_station = load("res://game/systems/crafting/crafting_station.gd")
	_station.clock_offset = 0.0
	_wood = load(RES % "wood_base")
	_meat = load(RES % "meat_wolf")
	_roast = load("res://data/items/consumables/con_meat_roast.tres")
	change_scene_to_file("res://game/main/main.tscn")
	while current_scene == null:
		await process_frame
	_main = current_scene
	_player = _main.get_node("Player")
	while _player.process_mode == Node.PROCESS_MODE_DISABLED:
		await process_frame
	_plot = _main.map.get_node("BasePlot")
	await _frames(10)
	root.get_node("Hearth").level = 5
	root.get_node("Folk").here.assign([&"folk_bersi"])
	var home: Vector3 = _plot.cell_transform(Vector2i(6, 10)).origin
	_player.global_position = Vector3(home.x, _player.global_position.y, home.z)
	await _frames(3)
	await _full_pile()
	_odd_plant()
	for number: int in SEEDS:
		await _shuffle(number)
	_cost()
	for act: Array in ACTS:
		for visits: int in GAPS:
			_days(act, visits)
	_station.clock_offset = 0.0
	print("HOMEHARD ok" if _fails == 0 else "HOMEHARD NO: %d" % _fails)
	quit(1 if _fails else 0)


# --- casi singoli ---------------------------------------------------------

## A catasta piena non mangia, nemmeno riaprendo la partita.
func _full_pile() -> void:
	_fresh(2)
	var hut := _node("build_woodcutter")
	hut.update()
	hut.output.inventory.add_item(_wood, 32)
	_home.fed = 0
	_chest(0).inventory.add_item(_meat, 12)
	for i in 3:
		_pass(5 * HOUR)
		await _close_and_open()
		_node("build_woodcutter").update()
	_check(_count(_meat) == 12 and _home.fed == 0, "catasta piena e tre riaperture: carne intatta (%d, ciotola %d)" % [_count(_meat), _home.fed])


## Un solco con del raccolto ma una pianta che il gioco non conosce più: seminandoci sopra non si perde.
func _odd_plant() -> void:
	_fresh(1)
	var garden := _node("build_garden")
	var berry: ItemData = load(RES % "berry_base")
	garden.load_saved({"items": [[berry.resource_path, 3], null, null, null], "plants": ["una_mai_vista", "", "", ""], "since": [0, 0, 0, 0]})
	_player.inventory.add_item(load(RES % "seed_fiber"), 1)
	_check(garden.sow(0, load("res://data/plants/plant_fiber.tres"), _player) and _count(berry) == 3, "pianta sconosciuta: il raccolto torna (%d)" % _count(berry))


# --- mosse a caso ---------------------------------------------------------

## I conti a parte: legni, bacche e fibre solo in più e mai più di quanto il tempo permette; semi (anche nei solchi) e pezzi sempre
## gli stessi; la carne che manca è tutta nella ciotola; mai sotto la scorta; chiudere e riaprire non cambia niente.
func _shuffle(number: int) -> void:
	_dice.seed = number
	_fresh(1 + number % 2)
	for id in ["berry", "fiber"]:
		_player.inventory.add_item(load(RES % ("seed_" + id)), 5)
	_chest(0).inventory.add_item(_meat, 30)
	_player.inventory.add_item(_roast, 6)
	_node("build_woodcutter").update()
	var bad := PackedStringArray()
	var start := _tally()
	var first: int = _home.fed
	var worked := 0.0          # ore della casa passate
	var fast := 0              # legni pagati col cibo
	var given := 0             # legni di cibo dato a mano
	var moves := {}
	for step in STEPS:
		var before := _tally()
		var fed: int = _home.fed
		var what: String = ["wait", "wait", "trip", "back", "close", "close", "collect", "sow", "swap", "feed", "leave", "take", "put", "toggle", "stuff"][_dice.randi() % 15]
		var by_hand := 0
		var spent := 0.0
		match what:
			"wait":
				spent = _dice.randf_range(0.01, 9.0)
				_pass(spent * HOUR)
			"trip":
				_seasons.pass_day()
				spent = 1.0
			"back":
				_station.now()
				_pass(-_dice.randf_range(0.1, 30.0) * HOUR)
			"close":
				spent = _dice.randf_range(0.0, 12.0)
				_save.save()
				_pass(spent * HOUR)
				await _close_and_open()
			"collect":
				_supplies.collect_all_and_tell(_player)
			"sow":
				for garden in _gardens():
					garden.sow_empty(_player)
			"swap":
				for garden in _gardens():
					garden.sow(_dice.randi() % 4, PlantData.all()[_dice.randi() % 2], _player)
			"feed":
				if _home.feed(_roast, _player):
					by_hand = 1
			"leave", "take":
				_dismantle(SPOTS.keys()[_dice.randi() % 4])
			"put":
				for id: String in SPOTS:
					_put_back(id)
			"toggle":
				_home.set_takes_meat(not _home.takes_meat)
			"stuff":       # zaino pieno di roba che non si impila, o di nuovo vuoto
				var axe: ItemData = load("res://data/items/tools/tool_axe_base.tres")
				if _player.inventory.has_item(axe):
					_player.inventory.remove_item(axe, 99)
				else:
					_player.inventory.add_item(axe, 99)
		moves[what] = int(moves.get(what, 0)) + 1
		await _frames(1)
		for station: Node in _supplies.stations(_player):
			station.update()
		var after := _tally()
		worked += spent
		given += by_hand * 12
		var ate: int = before.meat - after.meat
		var paid: int = ate * 6 + by_hand * 12 + fed - _home.fed
		fast += paid
		for id in ["seed_berry", "seed_fiber", "pieces"]:
			if after[id] != start[id]:
				bad.append("%d %s: %s %d → %d" % [step, what, id, before[id], after[id]])
		for id in ["wood", "berry", "fiber"]:
			if after[id] < before[id]:
				bad.append("%d %s: persi %d %s" % [step, what, before[id] - after[id], id])
		if paid < 0 or paid > after.wood - before.wood:
			bad.append("%d %s: %d legni pagati, %d fatti" % [step, what, paid, after.wood - before.wood])
		if before.roast - after.roast != by_hand:
			bad.append("%d %s: arrosto sparito" % [step, what])
		if ate > 0 and after.meat < 5:
			bad.append("%d %s: carne sotto la scorta (%d)" % [step, what, after.meat])
		if after.wood - before.wood > ceili((spent + 0.02) / (960.0 / HOUR)) + 1 or after.berry + after.fiber - before.berry - before.fiber > 8 * ceili(spent + 0.02):
			bad.append("%d %s: troppo in %.1f h: %d legni" % [step, what, spent, after.wood - before.wood])
		if start.seed_berry != after.seed_berry or bad.size() > 6:
			break
	var end := _tally()
	_check(bad.is_empty(), "mosse a caso %d: %.0f ore, %d legni (%d pagati), %d bacche, %d fibre, carne %d → %d  %s" % [number, worked, end.wood - start.wood, fast,
			end.berry - start.berry, end.fiber - start.fiber, start.meat, end.meat, "" if bad.is_empty() else "\n      ".join(bad)])
	_check(first + given + (start.meat - end.meat) * 6 == fast + _home.fed, "ogni cibo contato una volta: %d + %d×6 = %d + %d" % [first + given, start.meat - end.meat, fast, _home.fed])


## Il pezzo smontato come fa la Costruzione: solo se si può e se c'è posto per quello che torna.
func _dismantle(id: String) -> void:
	var spot: Vector3i = SPOTS[id]
	if not _plot.node_at(spot) or _plot.removal_block(spot) != "":
		return
	var refund: Dictionary = _plot.refund(spot)
	if not _supplies.has_room(refund, _player, _plot.node_at(spot)):
		return
	_plot.remove(spot)
	for item: ItemData in refund:
		_supplies.give(item, refund[item], _player)


func _put_back(id: String) -> void:
	var piece: Resource = load(PIECE % id)
	var item: ItemData = piece.cost.keys()[0]
	if not _plot.node_at(SPOTS[id]) and _supplies.count(item, _player) > 0:
		_supplies.take(item, 1, _player)
		_plot.place(piece, SPOTS[id])


func _tally() -> Dictionary:
	var out := {"pieces": 0}
	for id in ["wood_base", "berry_base", "fiber_base", "meat_wolf", "seed_berry", "seed_fiber"]:
		out[id.trim_suffix("_base").trim_suffix("_wolf")] = _count(load(RES % id))
	out["roast"] = _count(_roast)
	for garden in _gardens():
		for plant: PlantData in garden.plants:
			if plant:
				out["seed_" + String(plant.id)] += 1
	for id: String in SPOTS:
		out.pieces += int(_plot.node_at(SPOTS[id]) != null) + _count(load(PIECE % id).cost.keys()[0])
	return out


# --- quanto costa a ogni fotogramma ----------------------------------------

func _cost() -> void:
	_fresh(6)
	for i in 6:
		_chest(i).inventory.add_item(_wood, 390)
	_player.inventory.add_item(load(RES % "seed_berry"), 8)
	for garden in _gardens():
		garden.sow_empty(_player)
	var t := Time.get_ticks_usec()
	for i in 100:
		for station: Node in _supplies.stations(_player):
			station.update()
	var second := (Time.get_ticks_usec() - t) / 100.0
	t = Time.get_ticks_usec()
	for i in 100:
		_home.state()
	var look := (Time.get_ticks_usec() - t) / 100.0
	_pass(24.0 * 365.0 * HOUR)
	t = Time.get_ticks_usec()
	for station: Node in _supplies.stations(_player):
		station.update()
	var year := Time.get_ticks_usec() - t
	print("  costo: %.0f µs al secondo per tutti i pezzi, %.0f µs ogni mezzo secondo per Bersi, un anno fuori %.0f µs" % [second, look, year])
	_check(second < 4000.0 and look < 1000.0 and year < 50000.0, "niente che pesi sui fotogrammi")


# --- cinque giorni --------------------------------------------------------

## Due uscite a visita, «Ritira tutto» a ogni rientro, quello che serve si consuma, la carne trovata va nei bauli.
func _days(act: Array, visits: int) -> void:
	for food in [true, false]:
		_fresh(4, act[2] == 2, act[1])
		_home.takes_meat = food
		_player.inventory.add_item(load(RES % "seed_berry"), 4)
		_player.inventory.add_item(load(RES % "seed_fiber"), 4)
		for garden in _gardens():
			garden.sow_empty(_player)
		_node("build_woodcutter").update()
		var got := {}
		var ate := 0
		var taps := 0
		var homecomings := 0
		var sessions := 0
		for day in DAYS:
			for gap: float in GAPS[visits]:
				_pass(gap * HOUR)
				sessions += 1
				for trip in 3:   # chi apre il gioco, e poi i due rientri
					if trip > 0:
						_pass(HOUR / 6.0)
						_seasons.pass_day()
						_supplies.store(_meat, act[5], _player)
					var meat := _count(_meat)
					var here: Dictionary = _supplies.collect_all(_player)
					ate += meat - _count(_meat)
					homecomings += 1
					taps += int(not here.is_empty())
					for item: ItemData in here:
						got[item] = got.get(item, 0) + here[item]
						_supplies.take(item, here[item], _player)   # speso
		var wood: float = float(got.get(_wood, 0)) / sessions / act[3]
		var plants: float = float(got.get(load(RES % "berry_base"), 0) + got.get(load(RES % "fiber_base"), 0)) / sessions / act[4]
		_check(wood <= MOST and plants <= MOST and wood > 0.2, "atto %s, %d al giorno%s: legna %.0f%%, piante %.0f%%, carne %.1f a visita, %d ritiri in %d rientri" % [
				act[0], visits, "" if food else " senza cibo", wood * 100.0, plants * 100.0, float(ate) / sessions, taps, homecomings])


# --- aiuti ----------------------------------------------------------------

## Recinto rifatto da zero: bauli, un orto (o due) e il capanno coi suoi aiuti; zaino e ciotola vuoti.
func _fresh(chests: int, two := false, helpers := true) -> void:
	for built: Dictionary in [_plot.floors, _plot.walls, _plot.chests, _plot.stations, _plot.decor]:
		for node: Node in built.values():
			node.free()
		built.clear()
	_player.inventory.clear()
	_home._load({})
	for i in chests:
		_plot.place(load(PIECE % "build_floor_wood"), Vector2i(i, 1))
		_plot.place(load(PIECE % "build_chest_wood"), Vector3i(i, 1, SPOT_CHEST))
	for id: String in SPOTS:
		if helpers or not id in ["build_chopping_block", "build_woodshed"]:
			_plot.place(load(PIECE % id), SPOTS[id])
	if two:
		_plot.place(load(PIECE % "build_garden"), Vector3i(5, 3, 3))
	_node("build_woodcutter")._read_helpers()


func _close_and_open() -> void:
	_save.save()
	for built: Dictionary in [_plot.floors, _plot.walls, _plot.chests, _plot.stations, _plot.decor]:
		for node: Node in built.values():
			node.free()
		built.clear()
	_home.fed = 77
	var saved: Dictionary = _save.load_data()
	for i in _player.inventory.slots.size():
		_player.inventory.slots[i].item = null
		_player.inventory.slots[i].quantity = 0
	_save.apply(_player, saved)
	_plot._load(saved.base)
	await _frames(2)


func _node(id: String) -> Node:
	return _plot.node_at(SPOTS[id])


func _gardens() -> Array:
	return _plot.stations.values().filter(func(node: Node) -> bool: return node is Garden)


func _chest(i: int) -> Node:
	return _plot.node_at(Vector3i(i, 1, SPOT_CHEST)).get_node("Loot")


## In tutto: zaino, bauli e pezzi pronti.
func _count(item: ItemData) -> int:
	var total: int = _supplies.count(item, _player)
	for station: Node in _supplies.stations(_player):
		total += station.output.inventory.get_item_count(item)
	return total


func _pass(seconds: float) -> void:
	_station.clock_offset += seconds


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _check(ok: bool, what: String) -> void:
	print(("  ok  " if ok else "  NO  ") + what)
	if not ok:
		_fails += 1
