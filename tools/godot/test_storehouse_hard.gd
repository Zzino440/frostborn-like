extends SceneTree
## Prova headless cattiva del magazzino della base (docs/gameplay.md → «Il magazzino della base»): mosse a caso con posto scarso e
## conti a ogni passo, usura che non si perde, due stazioni sulla stessa legna, morte, baule tolto, salvataggio su file,
## argento venduto a zaino pieno, costo dello sguardo dell'HUD, e il giro intero «torno carico, deposito, assi, muro» coi tocchi veri.
## timeout 170 Godot_Game_Engine_4.7.2_console.exe --headless --path . --fixed-fps 60 --script tools/godot/test_storehouse_hard.gd
## Esce con 0 se tutto passa (riga finale `STOREHOUSE HARD ok`), 1 altrimenti.

const SAVE := "user://test_storehouse_hard/character.json"
const ITEM := "res://data/items/%s.tres"
const PIECE := "res://data/build/%s.tres"
const STEPS := 600

var _fails := 0
var _taps := 0
var _main: Node
var _player: CharacterBody3D
var _hud: Node
var _plot: Node3D
var _supplies: GDScript
var _wood: ItemData
var _axe: ItemData
var _stations: Array = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	seed(20261222)
	for f in [SAVE, SAVE + ".bak"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	var save_game: Node = root.get_node("SaveGame")
	save_game.path = SAVE
	save_game.enabled = true
	root.get_node("Saga").plays_scenes = false
	_supplies = load("res://game/systems/crafting/supplies.gd")
	_wood = load(ITEM % "resources/res_wood_base")
	_axe = load(ITEM % "tools/tool_axe_base")
	var stone: ItemData = load(ITEM % "resources/res_stone_base")
	var fiber: ItemData = load(ITEM % "resources/res_fiber_base")
	var plank: ItemData = load(ITEM % "resources/res_plank_base")
	var clock: GDScript = load("res://game/systems/crafting/crafting_station.gd")
	clock.clock_offset = 0.0
	change_scene_to_file("res://game/main/main.tscn")
	while current_scene == null:
		await process_frame
	_main = current_scene
	_player = _main.get_node("Player")
	_hud = _main.get_node("Hud")
	while _player.process_mode == Node.PROCESS_MODE_DISABLED:
		await process_frame
	_plot = _main.map.get_node("BasePlot")
	root.get_node("Hearth").level = 4
	root.get_node("Progress").level = 18
	for x in 4:
		_plot.place(load(PIECE % "build_floor_wood"), Vector2i(1 + x, 1))
	var spots := [Vector3i(1, 1, 2), Vector3i(2, 1, 2), Vector3i(3, 1, 2)]
	for spot: Vector3i in spots:
		_plot.place(load(PIECE % "build_chest_wood"), spot)
	_plot.place(load(PIECE % "build_workbench"), Vector3i(1, 3, 3))
	_plot.place(load(PIECE % "build_forge"), Vector3i(3, 3, 3))
	_stations = _plot.stations.values()
	var home := _plot.global_position + Vector3(2.0, 0.2, 4.0)
	_player.global_position = home
	await _frames(5)
	var loots := spots.map(func(spot: Vector3i) -> Node: return _plot.node_at(spot).get_node("Loot"))
	var bench: Node3D = _stations[0]
	var forge: Node3D = _stations[1]

	# 0. «Deposita» e la schermata sono d'accordo su cosa è una risorsa, per ogni oggetto del gioco
	var wrong := []
	for item: ItemData in _all_items():
		if _supplies.is_supply(item) != (_supplies.type_of(item) in [0, 1]):
			wrong.append(item.id)
	_check(wrong.is_empty(), "risorsa o no: stessi oggetti in Deposita e nel Magazzino %s" % [wrong])

	# 1. Mosse a caso con pochissimo posto: a ogni passo i conti tornano, pile e usura comprese
	for loot: Node in loots:
		for i in 18:
			loot.inventory.slots[i].item = load(ITEM % "wear/wear_boots_hunter")   # 18 caselle su 20 occupate
			loot.inventory.slots[i].quantity = 1
	_player.inventory.clear()
	for pair: Array in [[_wood, 73], [stone, 51], [fiber, 38], [plank, 25]]:
		pair[1] -= _player.inventory.add_item(pair[0], pair[1])
	for wear: float in [0.0, 3.0, 7.5]:
		_player.inventory.add_worn(_axe, wear)
	var kinds := [_wood, stone, fiber, plank, _axe]
	var before := _tally()
	var bad := ""
	var full := 0
	for step in STEPS:
		var item: ItemData = kinds.pick_random()
		var n := randi_range(1, 45)
		var want := before.duplicate()
		var move := randi_range(0, 6)
		match move:
			0:
				full += int(_supplies.stash(_player).y > 0)
			1, 2:
				_supplies.fetch(item, n, _player)
			3:
				if not item.wears_out():
					var station: Node3D = _stations.pick_random()
					var moved: int = station.put(item, _supplies.stored(_player).get(item, 0))
					_supplies.take_stored(item, moved, _player)
			4:
				var station: Node3D = _stations.pick_random()
				station.take_back([station.material, station.fuel_slot].pick_random(), _player.inventory, _player)
			5:
				if not item.wears_out() and _supplies.count(item, _player) >= n:
					_supplies.take(item, n, _player)
					want[item.id] = want.get(item.id, 0) - n
					var left: int = _supplies.give(item, n, _player)
					want[item.id] += n - left
			6:
				if not item.wears_out():
					var i := randi_range(0, _player.inventory.slots.size() - 1)
					loots.pick_random().put(i, _player)
		var now := _tally()
		for key: Variant in want:
			if now.get(key, 0) != want[key] and bad == "":
				bad = "passo %d, mossa %d, %s: %s invece di %s" % [step, move, key, now.get(key, 0), want[key]]
		if bad == "" and not _sane():
			bad = "passo %d, mossa %d: pila impossibile" % [step, move]
		before = now
	_check(bad == "", "%d mosse a caso, %d volte senza posto: niente perso, niente doppio %s" % [STEPS, full, bad])

	for station: Node3D in _stations:
		station.take_back(station.material, _player.inventory, _player)
		station.take_back(station.fuel_slot, _player.inventory, _player)
		station.material.clear()
		station.fuel_slot.clear()
		station.output.inventory.clear()
		station.update()

	# 2. Attrezzi: si spende il più consumato di tutti i bauli
	_clear(loots)
	loots[0].inventory.add_worn(_axe, 1.0)
	loots[1].inventory.add_worn(_axe, 9.0)
	loots[2].inventory.add_worn(_axe, 4.0)
	_supplies.take(_axe, 1, _player)
	_check(loots[1].is_empty() and not loots[0].is_empty() and not loots[2].is_empty(), "di tre accette nei bauli va via la più consumata")
	_supplies.take(_axe, 5, _player)
	_check(_tally().get(_axe.id, 0) == 0, "chiederne più di quante ce n'è le toglie tutte e basta")

	# 3. Due stazioni sulla stessa legna: 45 pezzi, la seconda prende il resto
	_clear(loots)
	loots[0].inventory.add_item(_wood, 22)
	loots[2].inventory.add_item(_wood, 23)
	var cap: int = bench.cap() if bench.has_method(&"cap") else bench.slot_cap   # 40 dal focolare 4 (docs/balance.md)
	var first: int = bench.put(_wood, _supplies.stored(_player)[_wood])
	_supplies.take_stored(_wood, first, _player)
	var second: int = forge.put(_wood, _supplies.stored(_player).get(_wood, 0))
	_supplies.take_stored(_wood, second, _player)
	_check(first == mini(45, cap) and second == mini(45 - first, forge.slot_cap) and _supplies.count(_wood, _player) == 45 - first - second,
			"banco e fucina: %d + %d, nei bauli il resto" % [first, second])
	for station: Node3D in _stations:
		station.take_back(station.material, _player.inventory, _player)
		station.take_back(station.fuel_slot, _player.inventory, _player)

	# 4. Un baule tolto non conta più nemmeno nello stesso fotogramma
	_clear(loots)
	_player.inventory.add_item(_wood, 7)
	_plot.remove(spots[2])
	_supplies.stash(_player)
	_check(_supplies.room(_player).y == 40 and loots[2].is_empty() and _supplies.count(_wood, _player) == 7, "baule appena smantellato: ci finisce niente")
	loots.resize(2)

	# 5. Su file: deposito e presa si salvano insieme, senza pezzi doppi o spariti
	save_game.save()
	_player.inventory.add_item(_wood, 13)
	_supplies.stash(_player)
	await create_timer(3.0).timeout
	_check(_on_file(save_game) == [0, 20], "Deposita si salva da solo: zaino %d, bauli %d" % _on_file(save_game))
	_supplies.take_stored(_wood, 5, _player)      # solo i bauli cambiano: lo zaino non fa partire niente
	await create_timer(3.0).timeout
	_check(_on_file(save_game) == [0, 15], "spesa dai soli bauli: si salva (zaino %d, bauli %d)" % _on_file(save_game))
	_supplies.fetch(_wood, 9, _player)
	await create_timer(3.0).timeout
	_check(_on_file(save_game) == [9, 6], "ripreso: si salva (zaino %d, bauli %d)" % _on_file(save_game))

	# 6. Venduto a zaino pieno: l'argento va nei bauli, non a terra
	var folk: Node = root.get_node("Folk")
	folk.trader.restock(1, {})
	var want_deal: Dictionary = folk.trader.wants[0]
	_clear(loots)
	loots[0].inventory.add_item(want_deal.item, want_deal.quantity + 1)
	_fill_bag()
	var sacks := _sacks()
	_check(folk.sell(want_deal, _player) and _supplies.stored(_player).get(folk.SILVER, 0) == load("res://game/systems/folk/trader.gd").pays(want_deal)
			and _sacks() == sacks, "venduto dai bauli a zaino pieno: argento nei bauli")

	# 7. Morte in casa: lo zaino va nel sacco, i bauli restano, il sacco non è magazzino
	_clear(loots)
	loots[0].inventory.add_item(_wood, 30)
	_player.inventory.add_item(_wood, 11)
	root.get_node("DeathSacks").drop(_player, root.get_node("DeathSacks")._place)
	await _frames(3)
	_check(_supplies.count(_wood, _player) == 30 and _sacks() == sacks + 1, "morto in casa: 30 nei bauli, 11 nel sacco che non conta")
	for body in get_nodes_in_group(&"containers"):
		if body.get_script() and "title" in body and body.title == "Il tuo sacco":
			body.get_node("Loot").take_all(_player)
	_check(_player.inventory.get_item_count(_wood) == 11, "ripreso il sacco: 11 nello zaino")

	# 8. Lo sguardo dell'HUD (2,5 volte al secondo e a ogni cambio dello zaino) non pesa
	_fill_bag_with(kinds)
	for loot: Node in loots:
		for i in 20:
			loot.inventory.add_item(kinds.pick_random(), 20)
	var button: Button = _hud.get_node("%Storehouse")
	var from := Time.get_ticks_usec()
	for i in 200:
		button._look()
	var each := (Time.get_ticks_usec() - from) / 200.0
	_check(each < 400.0, "sguardo dell'HUD: %.0f µs" % each)

	# 9. Il giro intero coi tocchi veri: torno carico, deposito, assi al banco, muro
	_clear(loots)
	for pair: Array in [[_wood, 60], [stone, 30], [fiber, 20], [load(ITEM % "resources/res_bone_base"), 9]]:
		_player.inventory.add_item(pair[0], pair[1])
	_hud.close_panels()
	_player.global_position = bench.global_position + Vector3(0.0, 0.1, 1.3)
	await create_timer(1.2).timeout
	var now_button: Button = _hud.get_node("%StashNow")
	_check(now_button.is_visible_in_tree(), "a casa carico: «Deposita» sull'HUD")
	await _tap(now_button)
	_check(_supplies.to_stash(_player) == 0 and _supplies.stored(_player).get(_wood, 0) == 60, "un tocco: tutto nei bauli")
	await _frames(2)
	_check(not now_button.visible and _taps == 1, "e il pulsante sparisce")
	_player.choose_container(bench.get_node("Loot"))   # un pino vicino vincerebbe
	_check(_player.container != null and _hud.get_node("%Gather").visible, "davanti al banco: la mano (%s, %.1f m)" % [_player.container, _player.global_position.distance_to(bench.global_position)])
	_hud._open_loot(bench.get_node("Loot"))        # la mano: il PG si china, qui si salta il gesto
	_taps += 1
	await _frames(3)
	var panel: Control = _hud.get_node("%StationPanel")
	var tile: Control = panel._store[panel._stored.find(_wood)]
	await _tap(tile)
	await _tap(tile)
	_check(bench.material.item == _wood and bench.is_working(), "doppio tocco su «Nei bauli»: il banco lavora")
	await _tap(panel.get_node("%Close"))
	clock.clock_offset += 100000.0
	bench.update()
	_hud._open_loot(bench.get_node("Loot"))
	_taps += 1
	await _frames(3)
	await _tap(panel.get_node("%Take"))
	_check(_supplies.count(plank, _player) > 0, "Ritira: %d assi" % _supplies.count(plank, _player))
	await _tap(panel.get_node("%Close"))
	await _tap(_hud.get_node("%Build"))
	var build: Control = _hud.get_node("%BuildPanel")
	var wall := -1
	for i in _plot.pieces.size():
		var piece: Resource = _plot.pieces[i]
		if wall < 0 and piece.kind == 1 and build._slots[i].is_visible_in_tree() and build._affordable(piece):
			wall = i
	var walls: int = _plot.walls.size()
	await _tap(build._slots[wall])
	await _frames(3)
	await _tap(build._confirm)
	_check(_plot.walls.size() == walls + 1, "muro costruito coi bauli")
	_hud.close_panels()
	print("  --  tocchi: %d (1 deposito, 4 per caricare il banco, 3 per ritirare, 3 per il muro)" % _taps)
	_check(_taps == 11, "giro intero in 11 tocchi")

	print("STOREHOUSE HARD ok" if _fails == 0 else "STOREHOUSE HARD %d errori" % _fails)
	quit(0 if _fails == 0 else 1)


## Un tocco vero in mezzo al comando: se qualcosa lo copre, non arriva.
func _tap(on: Control) -> void:
	var at := on.get_global_transform_with_canvas() * (on.size * 0.5)
	for down in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		click.position = at
		click.global_position = at
		root.push_input(click, true)
		await process_frame
	_taps += 1


## Tutto: zaino, bauli, caselle delle stazioni. Di quello che si consuma anche la somma dell'usura.
func _tally() -> Dictionary:
	var out := {}
	var lists: Array = [_player.inventory.slots]
	for chest: Node in _plot.chests.values():
		lists.append(chest.get_node("Loot").inventory.slots)
	for station: Node3D in _stations:
		lists.append([station.material, station.fuel_slot])
		lists.append(station.output.inventory.slots)
	for slots: Array in lists:
		for slot: RefCounted in slots:
			if slot.item:
				out[slot.item.id] = out.get(slot.item.id, 0) + slot.quantity
				if slot.item.wears_out():
					out["usura"] = out.get("usura", 0.0) + slot.wear
	return out


func _sane() -> bool:
	for list: Array in [_player.inventory.slots] + _plot.chests.values().map(func(c: Node) -> Array: return c.get_node("Loot").inventory.slots):
		for slot: RefCounted in list:
			if (slot.item == null) != (slot.quantity == 0) or slot.quantity < 0 or (slot.item and slot.quantity > slot.item.max_stack):
				return false
	return true


func _clear(loots: Array) -> void:
	_player.inventory.clear()
	for loot: Node in loots:
		loot.inventory.clear()


func _fill_bag() -> void:
	while _player.inventory.add_worn(load(ITEM % "tools/tool_pickaxe_iron"), 1.0):
		pass


func _fill_bag_with(kinds: Array) -> void:
	_player.inventory.clear()
	for i in _player.inventory.slots.size():
		_player.inventory.add_item(kinds.pick_random(), 20)


func _sacks() -> int:
	return get_nodes_in_group(&"containers").filter(func(b: Node) -> bool: return "title" in b and b.title in ["Il tuo sacco", "A terra"] and not b.is_queued_for_deletion()).size()


## [legno nello zaino, legno nei bauli] scritti nel file.
func _on_file(save_game: Node) -> Array:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	var bag := 0
	for entry: Variant in data.get("inventory", data.get("player", {}).get("inventory", [])):
		bag += int(entry[1]) if entry is Array and entry[0] == _wood.resource_path else 0
	var chests := 0
	for piece: Dictionary in data.base.pieces:
		if str(piece.piece).begins_with("build_chest"):
			for entry: Variant in piece.data["items"]:
				chests += int(entry[1]) if entry is Array and entry[0] == _wood.resource_path else 0
	return [bag, chests]


func _all_items() -> Array:
	var out := []
	var dirs := ["res://data/items/"]
	while dirs:
		var dir: String = dirs.pop_back()
		for file in ResourceLoader.list_directory(dir):
			if file.ends_with("/"):
				dirs.append(dir + file)
			elif file.ends_with(".tres"):
				var item: Resource = load(dir + file)
				if item is ItemData:
					out.append(item)
	return out


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _check(ok: bool, what: String) -> void:
	print(("  ok  " if ok else "  NO  ") + what)
	if not ok:
		_fails += 1
