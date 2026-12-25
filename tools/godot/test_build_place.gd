extends SceneTree
## Prova headless di dove vanno i pezzi nella Costruzione (docs/gameplay.md → «Dove va il pezzo»): la casa in rovina si completa
## a forza di conferme, i muri seguono il contorno e poi si fermano, il dito prende il posto buono più vicino e un pezzo afferrato
## in alto non salta, un tocco sul fantasma costruisce, porta e finestra prendono il posto di un muro, gli arredi danno le spalle
## al muro. Poi «Sposta»: baule pieno, stazione al lavoro, muro, focolare. E i manichini, arredi come gli altri.
## timeout 180 Godot_Game_Engine_4.7.2_console.exe --headless --path . --fixed-fps 60 --script tools/godot/test_build_place.gd
## Esce con 0 se tutto passa (riga finale `BUILDPLACE ok`), 1 altrimenti.

const SAVE := "user://test_build_place/character.json"
const PIECE := "res://data/build/%s.tres"
const ITEM := "res://data/items/%s.tres"
const EDGE_N := 0
const EDGE_W := 1
const SPOT_CHEST := 2
const SPOT_STATION := 3
const SPOT_DECOR := 4
const SPOT_HEARTH := 5

var _fails := 0
var _main: Node
var _player: CharacterBody3D
var _plot: Node3D
var _panel: Control
var _wood: ItemData = load(ITEM % "resources/res_wood_base")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for f in [SAVE, SAVE + ".bak"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	var save_game: Node = root.get_node("SaveGame")
	save_game.path = SAVE
	save_game.enabled = true
	await _start()
	root.get_node("Hearth").level = 4
	_rich()
	await _open()

	# 1. La casa in rovina: un pavimento e tre muri, solo confermando
	_pick("build_floor_wood")
	_check(_panel._spot == Vector2i(6, 8) and _panel._reason == "", "pavimento: il buco della casa (%s)" % _panel._spot)
	_panel._on_confirm()
	_check(_beside(_panel._spot) > 0, "poi una casella attaccata alla casa (%s)" % _panel._spot)
	var laid: Node3D = _plot.floors[Vector2i(6, 8)].get_node("Model")
	var rest: float = _plot.floors.values()[0].get_node("Model").position.y
	_check(laid.position.y > rest + 0.2, "il pezzo posato scende dall'alto")
	await _frames(25)
	_check(is_equal_approx(laid.position.y, rest), "e si assesta alla quota degli altri")
	_panel._pick(-1)
	_pick("build_wall_wood")
	var walls := []
	while _panel._piece and walls.size() < 10:
		walls.append(_panel._spot)
		_panel._on_confirm()
	walls.sort()
	_check(walls == [Vector3i(6, 9, EDGE_N), Vector3i(7, 7, EDGE_W), Vector3i(7, 8, EDGE_W)], "muri: i tre che mancano (%s)" % [walls])
	_check(_panel._piece == null and "chiusa" in _panel._hint.text, "contorno chiuso: il fantasma se ne va e lo dice")
	_check(_plot.walls.keys().all(func(edge: Vector3i) -> bool: return _floors_at(edge) == 1), "nessun muro dentro casa")

	# 2. Una finestra prende il posto di un muro, senza costi; un muro non si propone al posto di una porta
	var wood := _count(_wood)
	_pick("build_wall_window_wood")
	var spot: Vector3i = _panel._spot
	_check(_plot.walls.has(spot) and _plot.walls[spot].get_meta(&"piece").id == &"build_wall_wood" and _panel._reason == "", "finestra: al posto di un muro pieno")
	_check(not _plot.walls[spot].visible, "il muro che c'è intanto sparisce")
	_panel._on_confirm()
	_check(_plot.walls[spot].get_meta(&"piece").id == &"build_wall_window_wood" and _count(_wood) == wood and _plot.walls.size() == 8,
			"finestra messa, legno uguale (%d)" % _count(_wood))
	_check(_panel._piece == null, "una basta: il fantasma se ne va")
	_plot.replace(spot, load(PIECE % "build_wall_window_log"))
	_pick("build_wall_door_wood")
	_panel._go_to(spot)
	_panel._refresh()
	_panel._on_confirm()
	_check(_plot.walls[spot].get_meta(&"piece").id == &"build_wall_door_log", "su un muro di tronchi viene la porta di tronchi")
	_plot.replace(spot, load(PIECE % "build_wall_wood"))
	for level in [["build_wall_wood", "build_wall_door_wood", "build_wall_window_wood"], ["build_wall_log", "build_wall_door_log", "build_wall_window_log"]]:
		var costs: Array = level.map(func(id: String) -> Dictionary: return _plot.paid_for(load(PIECE % id)))
		_check(costs[0] == costs[1] and costs[0] == costs[2], "%s: muro, porta e finestra costano uguale" % level[0])
	_panel._pick(-1)
	_pick("build_wall_wood")
	_check(not _plot.walls.has(_panel._spot), "muro: mai da solo al posto di una porta (%s)" % _panel._spot)

	# 3. Il dito: vicino prende il posto buono, lontano resta dov'è, in rosso
	var south: Vector3 = _plot.edge_transform(Vector3i(6, 9, EDGE_N)).origin
	_plot.remove(Vector3i(6, 9, EDGE_N))
	_panel._move_ghost(_panel._screen_of(south + Vector3(0.3, 0.0, 1.6)))
	_check(_panel._spot == Vector3i(6, 9, EDGE_N) and _panel._reason == "", "dito a un metro e mezzo dal muro che manca: ci va (%s)" % _panel._spot)
	_panel._move_ghost(_panel._screen_of(_plot.cell_transform(Vector2i(1, 2)).origin))
	_check(_panel._reason == "Serve un pavimento accanto", "dito lontano: dov'è puntato, col motivo (%s)" % _panel._reason)

	# 4. Afferrato in alto e trascinato di una casella, si muove di una casella; un tocco sul fantasma lo costruisce
	_panel._pick(-1)
	for x in 3:
		_plot.place(load(PIECE % "build_floor_wood"), Vector2i(x + 1, 2))
	_pick("build_wall_wood")
	_panel._go_to(Vector3i(1, 3, EDGE_N))
	_panel._refresh()
	await _frames(12)
	var top: Vector3 = _plot.edge_transform(Vector3i(1, 3, EDGE_N)).origin + Vector3.UP * 1.2
	var hold: Vector2 = _panel._screen_of(top)
	_touch(hold, true)
	_drag(hold, _panel._screen_of(top + Vector3(0.2, 0.0, 0.0)))
	_check(_panel._spot == Vector3i(1, 3, EDGE_N), "preso in cima: fermo finché il dito non si sposta davvero (%s)" % _panel._spot)
	_drag(hold, _panel._screen_of(top + Vector3(2.0, 0.0, 0.0)))
	_check(_panel._spot == Vector3i(2, 3, EDGE_N), "trascinato di una casella: una casella (%s)" % _panel._spot)
	_touch(_panel._screen_of(top + Vector3(2.0, 0.0, 0.0)), false)
	await _frames(12)
	var on: Vector2 = _panel._screen_of(_plot.edge_transform(Vector3i(2, 3, EDGE_N)).origin + Vector3.UP * 0.7)
	_touch(on, true)
	_touch(on, false)
	_check(_plot.walls.has(Vector3i(2, 3, EDGE_N)), "un tocco sul fantasma lo costruisce")
	_panel._pick(-1)

	# 5. Baule: contro un muro, con le spalle al muro, mai davanti alla porta
	_plot.place(load(PIECE % "build_wall_wood"), Vector3i(6, 9, EDGE_N))
	_player.inventory.add_item(load(ITEM % "build/build_chest_wood"), 1)
	_panel._on_tab(1)
	_pick("build_chest_wood")
	var cell := Vector2i(_panel._spot.x, _panel._spot.y)
	_check(_plot.floors.has(cell) and _backed(cell, _panel._turn), "baule contro un muro, spalle al muro (%s, verso %d)" % [cell, _panel._turn])
	_check(cell != Vector2i(5, 8), "non davanti alla porta")
	_panel._on_rotate()
	var turned: int = _panel._turn
	_panel._go_to(Vector3i(3, 2, SPOT_CHEST))
	_check(_panel._turn == turned, "girato a mano, il verso resta quello")
	_panel._go_to(Vector3i(5, 7, SPOT_CHEST))
	_panel._refresh()
	_panel._on_confirm()
	var chest_spot := Vector3i(5, 7, SPOT_CHEST)
	var chest: Node3D = _plot.node_at(chest_spot)
	chest.get_node("Loot").inventory.add_item(_wood, 7)

	# 6. Sposta: il baule pieno non si smantella ma si sposta, con dentro la sua roba
	_panel._set_target(chest_spot)
	_check(_panel._remove_button.disabled and not _panel._move_button.disabled, "baule pieno: Smantella spento, Sposta no")
	_panel._on_move()
	_check(_panel._moving == chest_spot and not chest.visible and _panel._reason == "", "in mano: dov'era si può rimettere (%s)" % _panel._reason)
	_check(_saved_cell("build_chest_wood") == [5.0, 7.0] or _saved_cell("build_chest_wood") == [5, 7], "nel salvataggio resta al suo posto")
	_panel._pick(-1)
	_check(chest.visible and _plot.lifted == null and _plot.node_at(chest_spot) == chest, "annullato: è dov'era")
	_panel._set_target(chest_spot)
	_panel._on_move()
	_panel._move_ghost(_panel._screen_of(_plot.cell_transform(Vector2i(6, 7)).origin))
	_panel._on_confirm()
	var moved := Vector3i(6, 7, SPOT_CHEST)
	_check(_plot.node_at(moved) == chest and _plot.node_at(chest_spot) == null and chest.visible, "spostato: lo stesso baule, alla casella accanto")
	_check(chest.get_node("Loot").inventory.get_item_count(_wood) == 7 and chest.global_position.distance_to(_plot.cell_transform(Vector2i(6, 7)).origin) < 0.01, "con dentro i suoi 7 legni")
	_check(_panel._target == moved and _count(load(ITEM % "build/build_chest_wood")) == 0, "resta scelto, senza costi")

	# 7. Stazione al lavoro: continua dov'è finita. Una sola per tipo non vieta di spostarla
	var bench_spot := Vector3i(3, 8, SPOT_STATION)
	_plot.place(load(PIECE % "build_workbench"), bench_spot)
	var bench: Node = _plot.node_at(bench_spot)
	bench.put(_wood, 6)
	bench.update()
	_check(_plot.removal_block(bench_spot) != "", "banco al lavoro: non si smantella")
	_panel._set_target(bench_spot)
	_panel._on_move()
	_panel._go_to(Vector3i(3, 6, SPOT_STATION))
	_panel._refresh()
	_check(_panel._reason == "", "banco: si può spostare (%s)" % _panel._reason)
	_panel._on_confirm()
	_check(_plot.node_at(Vector3i(3, 6, SPOT_STATION)) == bench and not bench.is_idle(), "il banco continua il suo lavoro")

	# 8. Un pavimento che regge muri o cose no; chiudere la Costruzione col pezzo in mano lo rimette dov'era
	_check(_plot.move_block(Vector2i(5, 8)) == "Regge dei muri" and _plot.move_block(Vector2i(6, 7)) != "", "pavimenti con sopra qualcosa: fermi")
	_check(_plot.move_block(Vector2i(3, 2)) == "", "pavimento libero: si sposta")
	_panel._set_target(Vector2i(3, 2))
	_panel._on_move()
	_panel.hide()
	await _frames(2)
	_check(_plot.lifted == null and _plot.floors[Vector2i(3, 2)].visible, "chiusa col pezzo in mano: è dov'era")

	# 9. Il focolare: si sposta e basta, col corno e la gente
	await _open()
	var old: Vector2i = _plot.hearth_cell
	var hearth_spot: Variant = _plot.piece_at(_plot.cell_transform(old).origin)
	_check(hearth_spot == Vector3i(old.x, old.y, SPOT_HEARTH), "il focolare si tocca come un pezzo")
	_panel._set_target(hearth_spot)
	_check(not _panel._remove_button.visible and not _panel._move_button.disabled, "solo Sposta")
	_panel._on_move()
	_panel._go_to(Vector3i(1, 2, SPOT_HEARTH))
	_panel._refresh()
	_check(_panel._reason == "Togli prima il pavimento", "su un pavimento no (%s)" % _panel._reason)
	_panel._go_to(Vector3i(8, 6, SPOT_HEARTH))
	_panel._refresh()
	_check(_panel._reason == "", "sull'erba sì (%s)" % _panel._reason)
	_panel._on_confirm()
	await _frames(5)
	_check(_plot.hearth_cell == Vector2i(8, 6) and _plot.hearth.visible and _flat(_plot.hearth.global_position - _plot.cell_transform(Vector2i(8, 6)).origin) < 0.01, "focolare spostato")
	var raid: Node = _main.map.get_node("Raid")
	_check(_flat(raid.horn.global_position - _plot.hearth.global_position) < 1.3, "il corno gli sta accanto")
	_check(_plot.check(load(PIECE % "build_stool_wood"), Vector3i(old.x, old.y, SPOT_DECOR)) == "", "dov'era si può costruire")
	_check(_main.map.get_node("Folk").folk.values().all(func(one: Node) -> bool: return one.cell != _plot.hearth_cell), "nessuno seduto nel fuoco")
	_panel.hide()

	# 10. Manichini: tre nella base nuova, si smantellano, si rifanno col Crafting
	var dummies: Array = _plot.decor.keys().filter(func(at: Vector3i) -> bool: return _plot.decor[at].get_meta(&"piece").id == &"build_dummy_straw")
	_check(dummies.size() == 3, "tre manichini nel recinto (%d)" % dummies.size())
	_check(_main.map.get_node_or_null("Dummies") == null, "e nessuno fuori")
	_check(_plot.decor[dummies[0]].is_in_group(&"targets"), "si agganciano ancora")
	var many := get_nodes_in_group(&"targets").size()
	await _open()
	_panel._set_target(dummies[0])
	_panel._on_remove()
	await _frames(2)
	_check(_count(load(ITEM % "build/build_dummy_straw")) == 1 and get_nodes_in_group(&"targets").size() == many - 1, "smantellato: nello zaino")
	_panel._on_tab(1)
	_pick("build_dummy_straw")
	_check(get_nodes_in_group(&"targets").size() == many - 1, "il fantasma non è un bersaglio")
	_check(not _plot.floors.has(Vector2i(_panel._spot.x, _panel._spot.y)), "va fuori casa da solo (%s)" % _panel._spot)
	_panel._on_confirm()
	_panel.hide()
	var recipe: Resource = load("res://data/recipes/recipe_build_dummy_straw.tres")
	for item: ItemData in recipe.ingredients:
		_player.inventory.add_item(item, recipe.ingredients[item])
	_check(load("res://game/systems/crafting/crafting.gd").craft(recipe, _player.inventory), "se ne crea un altro")

	# 11. Salva e rileggi: tutto dov'era stato spostato. Una partita di prima trova i manichini nel recinto, una volta sola
	save_game.save()
	await _restart()
	_check(_plot.hearth_cell == Vector2i(8, 6) and _plot.chests.has(moved) and _plot.stations.has(Vector3i(3, 6, SPOT_STATION)), "riletto: focolare, baule e banco dove li ha messi")
	_check(_plot.decor.size() == 3, "tre manichini, non sei (%d)" % _plot.decor.size())
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	saved.base.erase("dummies")
	saved.base.pieces = saved.base.pieces.filter(func(one: Dictionary) -> bool: return one.piece != "build_dummy_straw")
	saved.base.pieces.append({"piece": "build_stool_wood", "cell": [1, 10], "data": {}})
	var file := FileAccess.open(SAVE, FileAccess.WRITE)
	file.store_string(JSON.stringify(saved))
	file.close()
	await _restart()
	await _frames(5)
	_check(_plot.decor.size() == 3 and _count(load(ITEM % "build/build_dummy_straw")) == 2, "partita di prima: due nel recinto, quello senza posto nello zaino (%d, %d)" % [_plot.decor.size(), _count(load(ITEM % "build/build_dummy_straw"))])

	print("BUILDPLACE ok" if _fails == 0 else "BUILDPLACE %d errori" % _fails)
	quit(0 if _fails == 0 else 1)


func _open() -> void:
	_panel.show()
	await _frames(45)     # la camera arriva sul recinto


func _pick(id: String) -> void:
	_panel._pick(_plot.pieces.find(load(PIECE % id)))


func _rich() -> void:
	_player.inventory.clear()
	_player.inventory.add_item(_wood, 120)


func _count(item: ItemData) -> int:
	return _player.inventory.get_item_count(item)


func _beside(cell: Vector2i) -> int:
	return [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT].filter(func(side: Vector2i) -> bool: return _plot.floors.has(cell + side)).size()


func _floors_at(edge: Vector3i) -> int:
	return int(_plot.floors.has(Vector2i(edge.x, edge.y))) + int(_plot.floors.has(Vector2i(edge.x, edge.y - 1) if edge.z == EDGE_N else Vector2i(edge.x - 1, edge.y)))


## Alle spalle (il davanti dei modelli è +Z) c'è un muro.
func _backed(cell: Vector2i, turn: int) -> bool:
	var back: Vector3 = _plot.cell_transform(cell, turn) * Vector3(0.0, 0.0, -1.0)
	return _plot.walls.has(_plot.edge_at(back))


func _saved_cell(id: String) -> Array:
	for entry: Dictionary in _plot.to_dict().pieces:
		if entry.piece == id:
			return entry.cell
	return []


func _flat(v: Vector3) -> float:
	return Vector2(v.x, v.z).length()


func _touch(at: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	event.position = at
	event.global_position = at
	_panel._gui_input(event)


func _drag(from: Vector2, to: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = to
	event.global_position = to
	event.relative = to - from
	_panel._gui_input(event)


func _frames(count: int) -> void:
	for n in count:
		await process_frame
		await physics_frame


func _restart() -> void:
	_main.queue_free()
	await process_frame
	await _start()


func _start() -> void:
	change_scene_to_file("res://game/main/main.tscn")
	while current_scene == null or current_scene == _main:
		await process_frame
	_main = current_scene
	_player = _main.get_node("Player")
	while _player.process_mode == Node.PROCESS_MODE_DISABLED:
		await process_frame
	await _frames(10)
	_plot = _main.map.get_node("BasePlot")
	_panel = _main.find_child("BuildPanel", true, false)


func _check(ok: bool, what: String) -> void:
	print(("  ok  " if ok else "  NO  ") + what)
	if not ok:
		_fails += 1
