extends SceneTree
## Prova headless del magazzino della base (docs/gameplay.md → «Il magazzino della base»): Costruzione, arredi e stazioni coi soli
## bauli, ritiro nei bauli a zaino pieno, «Deposita» con poco posto, schermata Magazzino, fuori dal recinto niente, salvataggio.
## A ogni passo si contano i pezzi: niente perso, niente doppio. Salvataggio in un file temporaneo (user://test_storehouse/).
## timeout 180 Godot_Game_Engine_4.7.2_console.exe --headless --path . --fixed-fps 60 --script tools/godot/test_storehouse.gd
## Esce con 0 se tutto passa (riga finale `STOREHOUSE ok`), 1 altrimenti.

const SAVE := "user://test_storehouse/character.json"
const ITEM := "res://data/items/%s.tres"
const PIECE := "res://data/build/%s.tres"
const SPOT_CHEST := 2
const SPOT_STATION := 3

var _fails := 0
var _main: Node
var _player: CharacterBody3D
var _hud: Node
var _plot: Node3D
var _supplies: GDScript
var _wood: ItemData
var _stone: ItemData
var _berry: ItemData
var _plank: ItemData


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for f in [SAVE, SAVE + ".bak"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	var save_game: Node = root.get_node("SaveGame")
	save_game.path = SAVE
	save_game.enabled = true
	_supplies = load("res://game/systems/crafting/supplies.gd")
	_wood = load(ITEM % "resources/res_wood_base")
	_stone = load(ITEM % "resources/res_stone_base")
	_berry = load(ITEM % "resources/res_berry_base")
	_plank = load(ITEM % "resources/res_plank_base")
	var station_script: GDScript = load("res://game/systems/crafting/crafting_station.gd")
	station_script.clock_offset = 0.0
	await _start()
	root.get_node("Hearth").level = 4
	root.get_node("Progress").level = 18
	for x in 3:
		_plot.place(load(PIECE % "build_floor_wood"), Vector2i(1 + x, 1))
	var spots := [Vector3i(1, 1, SPOT_CHEST), Vector3i(2, 1, SPOT_CHEST)]
	for spot: Vector3i in spots:
		_plot.place(load(PIECE % "build_chest_wood"), spot)
	_home()
	await _frames(5)
	var a: Node = _plot.node_at(spots[0]).get_node("Loot")
	var b: Node = _plot.node_at(spots[1]).get_node("Loot")

	# 1. Costruzione coi soli bauli: pavimento, potenziamento, smantella
	var build: Control = _hud.get_node("%BuildPanel")
	_player.inventory.clear()
	b.inventory.add_item(_wood, 60)
	b.inventory.add_item(_stone, 60)
	b.inventory.add_item(_plank, 40)
	b.inventory.add_item(load(ITEM % "resources/res_nail_iron_base"), 20)
	b.inventory.add_item(load(ITEM % "build/build_workbench"), 1)
	b.changed.emit()
	_hud._toggle(build, true)
	await _frames(2)
	var piece: Resource
	for p: Resource in _plot.pieces:
		if piece == null and p.kind == 1 and p.cost.has(_wood) and root.get_node("Hearth").allows(p):
			piece = p
	var cost: int = piece.cost[_wood]
	build._pick(_plot.pieces.find(piece))
	_check(build._reason == "" and build._stock.get_child_count() == piece.cost.size() * 2 + 1, "muro coi soli bauli: si può (%s)" % build._reason)
	build._on_confirm()
	_check(_total(_wood) == 60 - cost and _player.inventory.get_item_count(_wood) == 0, "il legno esce dal baule (%d su 60)" % _total(_wood))
	build._pick(-1)
	var wall: Variant = _plot.walls.keys().filter(func(edge: Vector3i) -> bool: return _plot.walls[edge].get_meta(&"piece") == piece and _plot.next_level(edge) != null)[0]
	var next: Resource = _plot.next_level(wall)
	var before := _all()
	build._set_target(wall)
	_check(build._affordable(next), "Potenzia coi soli bauli")
	build._on_upgrade()
	_check(_plot.walls[wall].get_meta(&"piece") == next and _spent(before, next.cost), "potenziato, tolto solo il suo costo")
	_player.inventory.clear()
	_fill_bag()
	before = _all()
	var refund: Dictionary = _plot.refund(wall)
	build._set_target(wall)
	build._on_remove()
	_check(not _plot.walls.has(wall) and refund.keys().all(func(item: ItemData) -> bool: return _all().get(item, 0) == before.get(item, 0) + refund[item]),
			"smantellato a zaino pieno: i materiali vanno nei bauli")
	_player.inventory.clear()

	# 2. Un arredo che sta in un baule si piazza
	var bench_piece: Resource = load(PIECE % "build_workbench")
	build._on_tab(1)
	build._pick(_plot.pieces.find(bench_piece))
	_check(build._reason == "", "banco nel baule: si piazza da lì (%s)" % build._reason)
	build._on_confirm()
	_check(_plot.stations.size() == 1 and _total(bench_piece.cost.keys()[0]) == 0, "piazzato, nel baule non c'è più")
	_hud.close_panels()

	# 3. Stazione caricata dai bauli, ritiro nei bauli a zaino pieno
	var bench: Node3D = _plot.stations.values()[0]
	_player.global_position = bench.global_position + Vector3(0.0, 0.1, 1.2)
	await _frames(3)
	var panel: Control = _hud.get_node("%StationPanel")
	_hud._open_loot(bench.get_node("Loot"))
	await _frames(2)
	_check(panel.visible and panel._stored.has(_wood) and not panel._stored.has(_stone) and panel.get_node("%Store").visible,
			"«Nei bauli»: il legno sì, la pietra no")
	var wood := _total(_wood)
	var cap: int = bench.cap() if bench.has_method(&"cap") else bench.slot_cap   # 40 dal focolare 4 (docs/balance.md)
	var load_in := mini(wood, cap)
	var at: int = panel.STORE + panel._stored.find(_wood)
	panel._tap(at)
	panel._tap(at)
	_check(bench.material.item == _wood and bench.material.quantity == load_in and _total(_wood) == wood - load_in and _player.inventory.get_item_count(_wood) == 0,
			"doppio tocco: %d legno dai bauli alla stazione, senza passare dallo zaino" % load_in)
	_fill_bag()
	station_script.clock_offset += 100000.0
	bench.update()
	var planks := _total(_plank)
	var made: int = bench.output.inventory.get_item_count(_plank)
	var told := [0]
	var hear := func(_item: Resource, quantity: int) -> void: told[0] += quantity
	load("res://game/systems/events/game_events.gd").produced.connect(hear)
	panel._take_output()
	load("res://game/systems/events/game_events.gd").produced.disconnect(hear)   # rimasto attaccato farebbe cadere Godot all'uscita
	_check(made > 0 and bench.output.is_empty() and _total(_plank) == planks + made and told[0] == made, "Ritira a zaino pieno: %d assi nei bauli" % made)
	panel._put_stored(panel._stored.find(_wood))
	wood = _total(_wood)
	var inside: int = bench.material.quantity
	panel._back(panel.MATERIAL)
	_check(inside > 0 and bench.material.is_empty() and _total(_wood) == wood + inside, "materiale ripreso a zaino pieno: torna nei bauli")
	_hud.close_panels()

	# 4. Deposita: solo le risorse, prima le pile iniziate, poi il posto che c'è
	for loot: Node in [a, b]:
		loot.inventory.clear()
	_player.inventory.clear()
	var axe: ItemData = load(ITEM % "tools/tool_axe_base")
	a.inventory.add_item(_stone, 5)
	b.inventory.add_item(_wood, 12)
	for i in 18:
		b.inventory.add_worn(axe, 1.0)
	for i in 19:
		a.inventory.add_worn(axe, 1.0)      # a: 20 su 20; b: una casella libera
	for pair: Array in [[_wood, 15], [_stone, 20], [_berry, 7]]:
		_player.inventory.add_item(pair[0], pair[1])
	var keeps := ["tools/tool_pickaxe_base", "weapons/weapon_spear_base", "consumables/con_bandage_base", "resources/res_meat_wolf", "build/build_chest_wood"]
	for path: String in keeps:
		_player.inventory.add_item(load(ITEM % path))
	before = _all()
	var done: Vector2i = _supplies.stash(_player)
	_check(_all() == before, "niente perso, niente doppio")
	_check(b.inventory.get_item_count(_wood) == 27 and a.inventory.get_item_count(_stone) == 20, "prima le pile già iniziate (legno %d, pietra %d)" % [
			b.inventory.get_item_count(_wood), a.inventory.get_item_count(_stone)])
	_check(done == Vector2i(15 + 15, 5 + 7) and _player.inventory.get_item_count(_stone) == 5 and _player.inventory.get_item_count(_berry) == 7,
			"baule quasi pieno: 30 messi via, 12 restano addosso (%s)" % done)
	_check(keeps.all(func(path: String) -> bool: return _player.inventory.get_item_count(load(ITEM % path)) == 1), "attrezzi, armi, cure, cibo e arredi restano addosso")

	# 5. Schermata Magazzino
	for loot: Node in [a, b]:
		loot.inventory.clear()
	a.inventory.add_item(_wood, 35)
	b.inventory.add_item(_wood, 13)
	b.inventory.add_worn(axe, 9.0)
	a.inventory.add_worn(axe, 2.0)
	a.inventory.add_item(load(ITEM % "consumables/con_bandage_base"), 3)
	_player.inventory.clear()
	await create_timer(0.6).timeout
	_check(_hud.get_node("%Storehouse").visible, "a casa coi bauli: icona sull'HUD")
	var store: Control = _hud.open_panel(&"StorehousePanel")
	await _frames(2)
	_check(store._items == [_wood, load(ITEM % "consumables/con_bandage_base"), axe] and store.get_node("%Room").text == "6 / 40 posti",
			"sommato per oggetto e per tipo (%s, %s)" % [store._items.map(func(i: ItemData) -> StringName: return i.id), store.get_node("%Room").text])
	store._tap(_wood)
	store._tap(_wood)
	_check(_player.inventory.get_item_count(_wood) == 20 and _total(_wood) == 28, "doppio tocco: una pila nello zaino (%d)" % _player.inventory.get_item_count(_wood))
	store._tap(axe)
	store._take(1)
	_check(_player.inventory.most_worn(axe).wear == 2.0, "degli attrezzi si prende il più intero, con la sua usura")
	store._tap(_wood)
	store._take(_total(_wood))
	_check(_player.inventory.get_item_count(_wood) == 48 and _total(_wood) == 0 and not _wood in store._items, "Prendi tutto")
	_fill_bag()
	store._tap(axe)
	store._take(1)
	_check(_total(axe) == 1, "zaino pieno: resta nel baule")
	_player.inventory.clear()
	_player.inventory.add_item(_wood, 48)
	store.stash()
	_check(_total(_wood) == 48 and _player.inventory.get_item_count(_wood) == 0, "Deposita dalla schermata")

	# 6. Fuori dal recinto: niente
	_hud.close_panels()
	_player.global_position = _plot.global_position + Vector3(26.0, 0.5, 0.0)
	await create_timer(0.6).timeout
	_player.inventory.add_item(_stone, 5)
	_check(_supplies.count(_wood, _player) == 0 and _supplies.stash(_player) == Vector2i(0, 5) and _player.inventory.get_item_count(_stone) == 5
			and _supplies.fetch(_wood, 5, _player) == 0, "fuori: i bauli non contano, non si deposita e non si prende")
	_check(not _hud.get_node("%Storehouse").visible, "fuori: niente icona")
	_hud._toggle(_hud._inventory, true)
	await _frames(2)
	_check(not _hud._inventory.get_node("%Stash").visible and not _hud._inventory.get_node("%Storehouse").visible, "fuori: nello Zaino niente Deposita né Magazzino")
	_hud.close_panels()

	# 7. Salvataggio
	_home()
	_supplies.stash(_player)
	before = _all()
	save_game.save()
	_main.queue_free()
	await process_frame
	await _start()
	_home()
	await _frames(3)
	_check(_all() == before and before.get(_wood) == 48 and before.get(_stone) == 5, "riletto dal salvataggio: tutto com'era")

	print("STOREHOUSE ok" if _fails == 0 else "STOREHOUSE %d errori" % _fails)
	quit(0 if _fails == 0 else 1)


func _start() -> void:
	change_scene_to_file("res://game/main/main.tscn")
	while current_scene == null:
		await process_frame
	_main = current_scene
	_player = _main.get_node("Player")
	_hud = _main.get_node("Hud")
	while _player.process_mode == Node.PROCESS_MODE_DISABLED:
		await process_frame
	_plot = _main.map.get_node("BasePlot")
	await _frames(10)


func _home() -> void:
	_player.global_position = _plot.global_position + Vector3(2.0, 0.2, 4.0)


## Lo zaino tutto occupato da pezzi che non si impilano.
func _fill_bag() -> void:
	while _player.inventory.add_worn(load(ITEM % "tools/tool_pickaxe_iron"), 1.0):
		pass


## Quanti nei bauli.
func _total(item: ItemData) -> int:
	return _supplies.stored(_player).get(item, 0)


## Tutto quello che c'è fra zaino e bauli.
func _all() -> Dictionary:
	var out := {}
	for pair: Array in [[_player.inventory.slots, 0]] + _supplies.chests(_player).map(func(loot: Node) -> Array: return [loot.inventory.slots, 0]):
		for slot: RefCounted in pair[0]:
			if slot.item:
				out[slot.item] = out.get(slot.item, 0) + slot.quantity
	return out


func _spent(before: Dictionary, cost: Dictionary) -> bool:
	var now := _all()
	return before.keys().all(func(item: ItemData) -> bool: return now.get(item, 0) == before[item] - cost.get(item, 0))


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _check(ok: bool, what: String) -> void:
	print(("  ok  " if ok else "  NO  ") + what)
	if not ok:
		_fails += 1
