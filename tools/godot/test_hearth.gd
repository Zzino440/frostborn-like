extends SceneTree
## Prova headless del focolare (docs/progression.md → «Il focolare»): partita nuova spenta con rami e sassi vicini, si
## accende dal pannello, il costo esce da zaino e bauli, il re che manca blocca il gradino, pezzi chiusi con «Focolare N»
## in Costruzione e nel Crafting, niente si mette sulla sua casella, riposo e comodità, lupi solo alla prima arma,
## salvataggio e rilettura, base vecchia con un pezzo o una porta al suo posto. File temporaneo (user://test_hearth/).
## timeout 180 Godot_Game_Engine_4.7.2_console.exe --headless --path . --fixed-fps 60 --script tools/godot/test_hearth.gd
## Esce con 0 se tutto passa (riga finale `HEARTH ok`), 1 altrimenti.

const SAVE := "user://test_hearth/character.json"
const RES := "res://data/items/resources/res_%s.tres"
const PIECE := "res://data/build/%s.tres"
const SPOT_CHEST := 2
const SPOT_STATION := 3
const SPOT_DECOR := 4

var _fails := 0
var _main: Node
var _player: CharacterBody3D
var _plot: Node3D
var _hearth: Node
var _announced: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(1280, 720)
	for f in [SAVE, SAVE + ".bak"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	var save_game: Node = root.get_node("SaveGame")
	save_game.path = SAVE
	save_game.enabled = true
	_hearth = root.get_node("Hearth")
	await _start()
	var events: GDScript = load("res://game/systems/events/game_events.gd") if ResourceLoader.exists("res://game/systems/events/game_events.gd") else null
	if events:
		events.announced_with.connect(func(title: String, _text: String, _icons: Array) -> void: _announced.append(title))

	# 1. Partita nuova: spento, mani vuote, il necessario a pochi passi
	var body: Node3D = get_first_node_in_group(&"hearth")
	_check(_hearth.level == 0 and body != null and not body.get_node("Light").visible, "partita nuova: focolare spento")
	_check(_player.inventory.slots.all(func(s: Object) -> bool: return s.is_empty()), "mani vuote")
	var spawn: Vector3 = _main.map.spawn_point.global_position
	_check(_flat(body.global_position - spawn) < 6.0, "il focolare è a %.1f m da dove ci si sveglia" % _flat(body.global_position - spawn))
	var near := {}
	for node in _main.map.get_node("Props/Pickups").get_children():
		if _flat(node.global_position - spawn) <= 12.0:
			near[node.drop.id] = int(near.get(node.drop.id, 0)) + 1
	_check(int(near.get(&"res_wood_base", 0)) >= 6 and int(near.get(&"res_stone_base", 0)) >= 4, "rami e sassi entro 12 m: %s" % near)
	_check(_main.map.get_node_or_null("Enemies/Wolf1") == null, "niente lupi finché non c'è un'arma")

	# 2. Chiusi finché è spento: motivo in Costruzione, pezzo spento nel Crafting
	var bench: Resource = load(PIECE % "build_workbench")
	_check(_plot.check(bench, Vector3i(3, 3, SPOT_STATION)) == "Focolare 1", "banco col fuoco spento: «%s»" % _plot.check(bench, Vector3i(3, 3, SPOT_STATION)))
	_check(not _hearth.allows_item(load("res://data/items/build/build_workbench.tres")), "allows_item: banco chiuso")
	_check(_hearth.item_needs(load("res://data/items/build/build_loom.tres")) == "Focolare 4", "item_needs: telaio «Focolare 4»")
	_check(_hearth.allows_item(load(RES % "wood_base")), "allows_item: il legno non c'entra")
	var crafting: Control = _main.get_node("Hud/Root/CraftingPanel")
	_main.get_node("Hud")._open_crafting()
	await _frames(3)
	var shown: Array = crafting._shown.map(func(r: Resource) -> StringName: return r.result.id)
	var i: int = shown.find(&"build_workbench")
	_check(i >= 0 and crafting._badges[i].text == "Focolare 1", "Crafting: il banco si vede, chiuso")
	crafting._select(i)
	_check(crafting._craft.disabled and crafting._craft.text == "Focolare 1", "Crafting: «Crea» spento con il motivo")
	_check(crafting.why_closed(load("res://data/recipes/recipe_con_meat_roast.tres")) == "Serve il focolare acceso", "senza fuoco niente arrosto")
	_main.get_node("Hud").close_panels()

	# 3. Pulsante contestuale → pannello; senza materiali non si accende
	_place(body.global_position + Vector3(0.0, 0.0, 1.5))
	await _frames(5)
	_check(_player.container != null and _player.container.get_parent() == body, "il PG lo trova col pulsante contestuale")
	_player.container.use(_player)
	await _frames(3)
	var panel: Control = _main.get_node("Hud/Root/HearthPanel")
	_check(panel.visible and panel.get_node("%Title").text == "Focolare spento", "si apre il pannello: «%s»" % panel.get_node("%Title").text)
	_check(_button(panel, "Mancano materiali") != null, "senza materiali il pulsante è spento")
	_give({"wood_base": 7, "stone_base": 4})
	await _frames(2)
	var light := _button(panel, "Accendi il fuoco")
	_check(light != null and not light.disabled, "coi materiali: «Accendi il fuoco»")
	light.pressed.emit()
	light.pressed.emit()   # doppio tocco
	await _frames(3)
	_check(_hearth.level == 1 and _count("wood_base") == 1 and _count("stone_base") == 0, "acceso: legno e pietra spesi")
	_check(not panel.visible and body.get_node("Light").visible, "il pannello si chiude e il fuoco si vede")
	_check(events == null or not _announced.has("Focolare 1 · Brace"), "prima la fiammata, senza scritte sopra")
	await _frames(100)
	_check(events == null or _announced.has("Focolare 1 · Brace"), "poi l'annuncio: %s" % [_announced])
	_check(_plot.check(bench, Vector3i(3, 3, SPOT_STATION)) == "", "ora il banco si può mettere")

	# 4. Riposo: 3 s accanto al fuoco
	_check(not _player.stats.has_buff(&"rested"), "appena acceso non è ancora riposato")
	for n in 60 * 4:
		await physics_frame
	_check(_player.stats.has_buff(&"rested"), "dopo 3 s accanto: Riposato")
	var fame := 10
	_check(is_equal_approx(_player.stats.value(fame), 0.1 + root.get_node("Progress").stat(fame)), "riposato: +10%% di Fama (%.2f)" % _player.stats.value(fame))
	_check(_hearth.rest_minutes() == 8 and _hearth.comfort() == 0, "casa spoglia: 8 minuti")
	var progress: Node = root.get_node("Progress")
	var before: int = progress.fame
	progress.add(50)
	_check(progress.fame - before == roundi(50 * (1.0 + _player.stats.value(fame))), "50 di Fama da riposato = %d" % (progress.fame - before))

	# 5. Casella del focolare: occupata; accanto si costruisce
	var cell: Vector2i = _plot.hearth_cell
	var floor_piece: Resource = load(PIECE % "build_floor_wood")
	_check(_plot.check(floor_piece, cell) == "Qui c'è il focolare", "sulla sua casella niente pavimento")
	_check(_plot.check(floor_piece, cell + Vector2i(1, 0)) == "", "accanto sì (%s)" % _plot.check(floor_piece, cell + Vector2i(1, 0)))
	_check(_plot.covers(body.global_position), "la casella conta come coperta (niente sassi sotto il fuoco)")

	# 6. Paga anche coi bauli
	_plot.place(load(PIECE % "build_chest_wood"), Vector3i(5, 7, SPOT_CHEST))
	var chest: Node = _plot.chests.values()[0].get_node("Loot")
	chest.inventory.add_item(load(RES % "stone_base"), 14)
	chest.inventory.add_item(load(RES % "bone_base"), 9)
	_give({"wood_base": 24, "stone_base": 8})
	_check(_hearth.owned(load(RES % "stone_base"), _player) == 22 and _hearth.can_pay(_player), "conta zaino e bauli")
	_check(_hearth.pay_and_raise(_player) and _hearth.level == 2, "secondo gradino")
	_check(_count("stone_base") == 0 and chest.inventory.get_item_count(load(RES % "stone_base")) == 2
			and chest.inventory.get_item_count(load(RES % "bone_base")) == 1, "prima lo zaino, poi il baule")
	_check(not _hearth.pay_and_raise(_player) and _hearth.level == 2, "senza materiali non si sale")

	# 7. Il re che manca
	_hearth.level = 3
	for item: Resource in _hearth.next().cost:
		chest.inventory.add_item(item, _hearth.next().cost[item])
	_check(_hearth.can_pay(_player) and not _hearth.can_raise() and not _hearth.pay_and_raise(_player), "gradino 4: serve il re")
	_main.get_node("Hud").open_panel(&"HearthPanel")
	await _frames(3)
	_check(_button(panel, "Dopo re Vemund") != null, "pannello: «Dopo re Vemund»")
	var silver: Resource = load(RES % "silver_barrow")
	var where := "%s · %s" % [silver.display_name, silver.found]
	chest.inventory.remove_item(silver, 2)
	panel.refresh()
	_check(_label(panel, where), "pannello: dove si trova quello che manca («%s»)" % where)
	chest.inventory.add_item(silver, 2)
	panel.refresh()
	_check(not _label(panel, where), "trovato: la riga sparisce")
	_button(panel, "Segna").pressed.emit()
	await _frames(2)
	_check(root.get_node("Saga").pinned == _hearth.data(4), "«Segna» tiene il gradino sott'occhio")
	_check(_button(panel, "Ripensa le rune (2)") == null, "senza rune incise niente da ripensare")
	progress.carved.assign([&"fehu", &"uruz"])
	progress.changed.emit()
	await _frames(2)
	_check(_inside(panel), "il pannello sta tutto nello schermo")
	_button(panel, "Ripensa le rune (2)").pressed.emit()
	await _frames(2)
	_check(progress.carved.size() == 2, "un tocco solo non cancella niente")
	_button(panel, "Sì, ricomincio da capo").pressed.emit()
	await _frames(2)
	_check(progress.carved.is_empty() and _main.get_node("Hud/Root/HeroPanel").visible, "rune da scegliere di nuovo, si apre la schermata Eroe")
	_main.get_node("Hud").close_panels()
	progress.beat_king(&"enemy_king_hunter")
	_check(_hearth.pay_and_raise(_player) and _hearth.level == 4 and _hearth.max_chests() == 6, "col re caduto si sale (bauli %d)" % _hearth.max_chests())

	# 7b. Il riposo cresce coi gradini, e il pannello mostra il fuoco di quello scelto
	_check(_gives(_hearth) == {10: 0.1, 3: 0.5, 2: 10.0}, "gradino 4: Fama, cure e vita (%s)" % [_hearth.rest_lines()])
	_hearth.level = 7
	_check(_gives(_hearth) == {10: 0.2, 3: 0.5, 2: 10.0, 8: 0.2, 11: 0.15}, "gradino 7: %s" % [_hearth.rest_lines()])
	_hearth.level = 4
	_main.get_node("Hud").open_panel(&"HearthPanel")
	panel._pick(6)
	await _frames(3)
	_check(panel._model.is_inside_tree() and panel._model._hearth.shown == 6 and panel._model._hearth.stones[0].visible, "nel pannello il fuoco del gradino 6, con le pietre incise")
	_check(get_nodes_in_group(&"hearth").size() == 1, "quello del pannello non è un secondo focolare")
	_main.get_node("Hud").close_panels()

	# 8. Comodità: pezzi diversi, una volta sola; la pelliccia non chiude il passo
	_plot.place(load(PIECE % "build_table_wood"), Vector3i(1, 1, SPOT_DECOR))
	_plot.place(load(PIECE % "build_table_wood"), Vector3i(2, 1, SPOT_DECOR), 1)
	_check(_hearth.comfort() == 2 and _hearth.rest_minutes() == 10, "baule e due tavoli: 2 punti (%d)" % _hearth.comfort())
	_plot.place(load(PIECE % "build_rug_fur"), Vector3i(3, 1, SPOT_DECOR))
	_check(_hearth.comfort() == 4, "con la pelliccia 4 (%d)" % _hearth.comfort())
	var ideas: Array = _hearth.comfort_ideas()
	_check(ideas.size() == 3 and ideas.all(func(p: Resource) -> bool: return not _plot.has_piece(p.id) and not String(p.id).ends_with("_hunter")), "tre idee: %s" % [ideas.map(func(p: Resource) -> StringName: return p.id)])
	_check(_plot.check(load(PIECE % "build_stool_wood"), Vector3i(1, 1, SPOT_DECOR)) == "Occupato", "una casella, un oggetto")

	# 9. Ceppo da sedere: ci si siede col pulsante, ci si alza col joystick e il ceppo torna solido
	var seat_cell := Vector2i(9, 8)
	_check(_plot.check(load(PIECE % "build_stool_wood"), Vector3i(seat_cell.x, seat_cell.y, SPOT_DECOR)) == "", "il ceppo si può mettere")
	_plot.place(load(PIECE % "build_stool_wood"), Vector3i(seat_cell.x, seat_cell.y, SPOT_DECOR))
	var stool: Node3D = _plot.node_at(Vector3i(seat_cell.x, seat_cell.y, SPOT_DECOR))
	_place(stool.global_position + Vector3(0.0, 0.0, 0.8))
	await _frames(5)
	_check(_player.container != null and _player.container.get_parent() == stool, "il pulsante propone di sedersi")
	_player.stats._process(5000.0)   # finisce il riposo di prima
	_player.gather()
	await _frames(60 * 4)
	_check(_flat(_player.global_position - stool.global_position) < 0.1 and _player.model.is_striking(), "seduto sul ceppo")
	_check(_player.stats.has_buff(&"rested"), "seduto accanto al fuoco: Riposato")
	Input.action_press("move_right")
	await _frames(45)
	Input.action_release("move_right")
	await _frames(30)
	_check(_flat(_player.global_position - stool.global_position) > 0.7 and not _player.model.is_striking(), "si alza e cammina")
	_check(not stool.get_node("Shape0").disabled and stool.get_node("Loot").active, "il ceppo torna solido e di nuovo libero")

	# 10. Arriva la prima arma: i lupi vengono
	_place(_plot.cell_transform(Vector2i(8, 6)).origin)
	_player.health.max_health = 5000.0
	_player.health.health = 5000.0
	_player.inventory.add_item(load("res://data/items/weapons/weapon_spear_base.tres"))
	for n in 60 * 10:
		await physics_frame
	var wolf: Node = _main.map.get_node_or_null("Enemies/Wolf1")
	_check(wolf != null and wolf.state != 0, "dopo un'arma il primo lupo arriva (stato %s)" % [wolf.state if wolf else null])

	# 11. Salva, richiudi, rileggi
	var stew: Resource = load("res://data/items/consumables/con_stew_hunter.tres")
	_player.stats.add_buff(&"food", stew.display_name, stew.icon, stew.buffs, stew.buff_time)
	_player.stats.add_buff(&"galdr", "Canto", null, stew.buffs, 6.0)
	_player.stats._process(30.0)
	_player.stats.add_buff(&"galdr", "Canto", null, stew.buffs, 6.0)
	save_game.save()
	await _restart()
	_check(_hearth.level == 4 and _plot.hearth_cell == cell, "riletto: gradino 4, stessa casella")
	if _player.stats.has_method(&"restore"):   # il salvataggio degli effetti sta in PlayerStats (parte «effects»)
		var kept := {}
		for buff in _player.stats.buffs():
			kept[buff.id] = buff
		_check(kept.has(&"rested") and kept.has(&"food") and not kept.has(&"galdr"), "riletto: ancora riposato e sazio, il canto è finito (%s)" % [kept.keys()])
		_check(kept.has(&"food") and kept[&"food"].icon == stew.icon and kept[&"food"].time_left < stew.buff_time - 29.0
				and _player.health.max_health >= 120.0, "lo stufato riparte da dov'era: %d s, vita massima %d" % [kept[&"food"].time_left if kept.has(&"food") else 0, _player.health.max_health])
		_player.stats.restore({"buffs": [{"id": "rested", "title": "Riposato", "icon": "res://assets/third_party/game_icons/campfire.svg", "left": 60.0, "of": 600.0, "gives": []}]})
		_check(_player.stats.has_buff(&"rested"), "«Riposato» torna anche da un salvataggio con l'icona di prima")
	_check(_plot.decor.size() == 4 + 3 and int(_plot.decor[Vector3i(2, 1, SPOT_DECOR)].get_meta(&"turn")) == 1, "arredi riletti col loro verso, con i tre manichini di partenza")
	_check(_main.map.get_node_or_null("Enemies/Wolf1") != null or _main.map.get_node_or_null("Enemies/Wolf2") != null, "con un'arma i lupi ci sono da subito")

	# 12. Partita di prima del focolare: acceso, su una casella libera, senza togliere pezzi
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	saved.get("parts", saved).erase("hearth")
	saved.erase("hearth")
	saved.base.erase("hearth")
	saved.base.pieces.append({"piece": "build_floor_wood", "cell": [cell.x, cell.y], "data": {}})
	saved.base.pieces.append({"piece": "build_forge", "cell": [2, 5], "data": {}})
	var file := FileAccess.open(SAVE, FileAccess.WRITE)
	file.store_string(JSON.stringify(saved))
	file.close()
	_main.queue_free()
	await process_frame
	await _start()
	_check(_hearth.level == 2, "salvataggio vecchio con la fucina: già acceso al 2 (%d)" % _hearth.level)
	_check(_plot.floors.has(cell) and _plot.hearth_cell != cell and _plot.object_on(_plot.hearth_cell) == null,
			"il suo pavimento resta, il focolare si sposta in %s" % _plot.hearth_cell)

	# 13. Base vecchia coi bauli di troppo per il suo gradino, una porta che dà dove andrebbe il focolare, dati rovinati
	saved.base.pieces = []
	for x in 7:
		saved.base.pieces.append({"piece": "build_floor_wood", "cell": [x + 1, 3], "data": {}})
	saved.base.pieces.append({"piece": "build_floor_wood", "cell": [cell.x, cell.y - 1], "data": {}})
	saved.base.pieces.append({"piece": "build_wall_door_wood", "cell": [cell.x, cell.y], "edge": "N", "data": {}})
	for x in 7:
		saved.base.pieces.append({"piece": "build_chest_wood", "cell": [x + 1, 3], "data": {"items": [["res://data/items/resources/res_stone_base.tres", 3]]}})
	saved.base.hearth = "rovinato"
	file = FileAccess.open(SAVE, FileAccess.WRITE)
	file.store_string(JSON.stringify(saved))
	file.close()
	_main.queue_free()
	await process_frame
	await _start()
	_check(_plot.chests.size() == 7 and _hearth.max_chests() < 7, "i bauli già costruiti restano tutti, anche oltre il massimo (%d su %d)" % [_plot.chests.size(), _hearth.max_chests()])
	_check(_plot.walls.size() == 1 and _plot.hearth_cell not in [cell, cell + Vector2i.UP], "il focolare non sta davanti a una porta (%s)" % _plot.hearth_cell)

	print("HEARTH ok" if _fails == 0 else "HEARTH %d errori" % _fails)
	quit(0 if _fails == 0 else 1)


func _start() -> void:
	change_scene_to_file("res://game/main/main.tscn")
	while current_scene == null or current_scene == _main or not is_instance_valid(current_scene):
		await process_frame
	_main = current_scene
	_player = _main.get_node("Player")
	while _player.process_mode == Node.PROCESS_MODE_DISABLED:
		await process_frame
	await _frames(10)
	_plot = _main.map.get_node("BasePlot")


func _restart() -> void:
	_main.queue_free()
	await process_frame
	await _start()


func _give(items: Dictionary) -> void:
	for id: String in items:
		_player.inventory.add_item(load(RES % id), items[id])


func _count(id: String) -> int:
	return _player.inventory.get_item_count(load(RES % id))


func _gives(hearth: Node) -> Dictionary:
	var out := {}
	for gain: Resource in hearth.rest_gives():
		out[gain.stat] = snappedf(gain.value, 0.01)
	return out


func _button(panel: Control, text: String) -> Button:
	for button: Button in panel.find_children("*", "Button", true, false):
		if button.text == text and button.is_visible_in_tree():
			return button
	return null


func _label(panel: Control, text: String) -> bool:
	return panel.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return l.text == text and l.is_visible_in_tree())


## Nessun testo né pulsante esce dallo schermo.
func _inside(panel: Control) -> bool:
	var screen := Rect2(Vector2.ZERO, root.get_visible_rect().size).grow(1.0)
	for control: Control in panel.get_node("%Body").find_children("*", "Control", true, false):
		if control.is_visible_in_tree() and not screen.encloses(control.get_global_rect()):
			print("     fuori: %s %s" % [control, control.get_global_rect()])
			return false
	return true


func _place(at: Vector3) -> void:
	_player.global_position = Vector3(at.x, at.y + 0.1, at.z)
	_player.velocity = Vector3.ZERO


func _frames(n: int) -> void:
	for f in n:
		await physics_frame


func _flat(v: Vector3) -> float:
	return Vector2(v.x, v.z).length()


func _check(ok: bool, what: String) -> void:
	print(("  ok  " if ok else "  NO  ") + what)
	if not ok:
		_fails += 1
