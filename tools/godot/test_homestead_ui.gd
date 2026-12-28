extends SceneTree
## Prova headless delle schede di «La casa che lavora» (docs/ui.md → «Orto», docs/folk.md → «Bersi»), coi tocchi veri: orto (seminare,
## raccogliere), taglialegna (senza capanno, al lavoro, a catasta piena, cibo, permesso sulla carne), il nome che torna col primo
## re, lui che si sposta accanto al capanno, i due pulsanti del Magazzino, «Cosa apre» su due colonne. Regole e conti: test_homestead.gd.
## Uso: timeout 300 godot --headless --path . --fixed-fps 60 --script tools/godot/test_homestead_ui.gd
## Esce con 0 se tutto passa (riga finale `HOMEUI ok`), 1 altrimenti.

const RES := "res://data/items/resources/res_%s.tres"
const BERSI := &"folk_bersi"
const VEMUND := &"enemy_king_hunter"

var _bad := 0
var _main: Node
var _player: CharacterBody3D
var _hud: Node
var _plot: Node3D
var _camp: Node3D
var _home: Node
var _folk: Node
var _said: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var save_game: Node = root.get_node("SaveGame")
	save_game.path = "user://test_homestead_ui/character.json"
	save_game.enabled = false
	root.get_node("Saga").plays_scenes = false
	change_scene_to_file("res://game/main/main.tscn")
	while current_scene == null:
		await process_frame
	_main = current_scene
	_player = _main.get_node("Player")
	while _player.process_mode == Node.PROCESS_MODE_DISABLED or _main.get_node("LoadingScreen").visible:
		await process_frame
	Engine.max_fps = 0
	_player.shield(INF)
	_hud = _main.get_node("Hud")
	_plot = _main.map.get_node("BasePlot")
	_camp = _main.map.get_node("Folk")
	_home = root.get_node("Homestead")
	_folk = root.get_node("Folk")
	_folk._load({})
	_folk.spoke.connect(func(_data: Resource, text: String) -> void: _said.append(text))
	_player.global_position = _plot.global_position + Vector3(3.0, 0.2, 4.0)
	root.get_node("Progress").kings.clear()
	root.get_node("Hearth").level = 3
	await _arrives()
	await _garden()
	await _hut()
	await _food()
	await _name()
	await _storehouse()
	await _hearth()
	print("HOMEUI ok" if _bad == 0 else "HOMEUI NO: %d" % _bad)
	quit(1 if _bad else 0)


func _arrives() -> void:
	_folk._come_home()
	await _frames(4)
	var bersi: Node3D = _camp.folk.get(BERSI)
	_check(bersi != null and _folk.name_of(bersi.data) == "Il taglialegna", "al focolare 3 arriva, e non sa come si chiama")
	_check(not _camp._waiting.is_empty() and "Non so come mi chiamo" in _camp._waiting[0][1] and "Dammi un tetto" in _camp._waiting[0][1], "la prima cosa che dice: chi è e cosa gli serve")
	_check("Dammi un tetto" in _folk.line(bersi.data), "finché il capanno non c'è lo chiede")
	bersi._on_used(_player)
	await _frames(4)
	var panel := _panel(&"FolkPanel")
	_check(panel.visible and _reads(panel, "Il taglialegna") and not _reads(panel, "Bersi") and _reads(panel, "Gli serve un tetto"), "senza capanno: la sua scheda dice cosa gli serve")
	await _tap(_button(panel, "Segna"))
	_check(root.get_node("Saga").pinned == load("res://data/recipes/recipe_build_woodcutter.tres") and _button(panel, "Segnato") != null, "«Segna» lo tiene sott'occhio")
	root.get_node("Saga").pin(null)
	_player.inventory.add_item(load("res://data/items/build/build_woodcutter.tres"), 1)
	await _frames(2)
	await _tap(_button(panel, "Mettilo nella base"))
	_check(_hud._build.visible and not panel.visible, "capanno nello zaino: si passa alla Costruzione")
	_hud.close_panels()
	_player.inventory.clear()


func _garden() -> void:
	var garden := _build("build_garden")
	_hud._open_loot(garden.get_node(^"Loot"))
	await _frames(3)
	var panel := _panel(&"GardenPanel")
	_check(panel.visible and _button(panel, "Non hai semi").disabled and _button(panel, "Niente da raccogliere").disabled, "orto vuoto senza semi: niente da premere")
	_check(_reads(panel, "I semi si trovano"), "e dice dove si trovano")
	var bag := _hud.get_node(^"%InventoryPanel") as Control
	await _tab()
	_check(not panel.visible and not bag.visible, "Tab davanti all'orto: chiude, lo Zaino non si apre")
	await _tab()
	_check(bag.visible, "Tab senza orto: apre lo Zaino")
	await _tab()
	_hud._open_loot(garden.get_node(^"Loot"))
	await _frames(3)
	_player.inventory.add_item(load(RES % "seed_berry"), 3)
	_player.inventory.add_item(load(RES % "seed_fiber"), 3)
	await _frames(2)
	await _tap(panel.find_child("Plot2", true, false))
	await _tap(panel.find_child("Sow_fiber", true, false))
	_check(garden.plants[2] != null and garden.plants[2].id == &"fiber" and garden.plants.count(null) == 3, "un tocco sul solco, uno sulla pianta: seminato lì")
	await _tap(_button(panel, "Semina i solchi vuoti"))
	_check(garden.free_plots() == 0 and not panel.get_node(^"%Sow").visible, "«Semina i solchi vuoti»: pieni tutti e quattro")
	var look: Node = garden.get_node(^"Look")
	_check(look._spots.all(func(n: Node) -> bool: return n != null), "e nell'orto si vedono")
	var fruit: Node3D = look._spots[garden.plants.find(load("res://data/plants/plant_berry.tres"))].find_children("*berr*", "MeshInstance3D", true, false)[0]
	_check(not fruit.visible, "ancora senza bacche")
	root.get_node("Seasons").days += 2
	garden.update()
	await _frames(40)
	_check(fruit.visible and _reads(panel, "2 / 4"), "due viaggi dopo ci sono: si vedono sulla pianta e nella scheda")
	await _tap(_button(panel, "Raccogli 8"))
	_check(garden.stock() == 0 and _player.inventory.get_item_count(load(RES % "berry_base")) == 4 and garden.free_plots() == 0, "«Raccogli»: tutto nello zaino, le piante restano")
	root.size = Vector2i(2400, 1080)
	await _frames(3)
	_check(_inside(panel), "tutto nello schermo anche a 2400×1080")
	root.size = Vector2i(1280, 720)
	_hud.close_panels()
	await _frames(2)


func _hut() -> void:
	var bersi: Node3D = _camp.folk[BERSI]
	var old: Vector2i = bersi.cell
	var hut := _build("build_woodcutter", Vector3i(1, 9, 3))
	await _frames(20)
	var spot := Vector2i.ZERO
	for at: Vector3i in _plot.stations:
		if _plot.stations[at] == hut:
			spot = Vector2i(at.x, at.y)
	_check(bersi.cell != old and Vector2(bersi.cell - spot).length() < 3.0, "messo il capanno, ci va: da %s a %s, il capanno è in %s" % [old, bersi.cell, spot])
	for i in 900:
		if not bersi.is_walking():
			break
		await physics_frame
	await _frames(40)
	_check(not bersi.is_walking() and bersi.busy and bersi.block.visible and not bersi.seat.visible and bersi.model._held.visible, "arrivato, spacca legna")
	var pile: MultiMeshInstance3D = hut.get_node(^"Look/Pile")
	hut.output.inventory.add_item(load(RES % "wood_base"), 7)
	hut.changed.emit()
	_check(pile.multimesh.visible_instance_count == 7, "un tronchetto per legno sulla catasta")
	hut.output.inventory.add_item(load(RES % "wood_base"), 13)
	hut.changed.emit()
	await _frames(40)
	_check(not bersi.busy and bersi.seat.visible and not bersi.model._held.visible, "catasta piena: si siede")
	_hud._open_loot(hut.get_node(^"Loot"))
	await _frames(3)
	var panel := _panel(&"FolkPanel")
	_check(panel.visible and _reads(panel, "Catasta piena: aspetta te") and _reads(panel, "20 / 20"), "dal capanno si apre la scheda di chi ci lavora")
	await _tap(_button(panel, "Prendi la legna"))
	_check(hut.stock() == 0 and _player.inventory.get_item_count(load(RES % "wood_base")) == 20 and _reads(panel, "Sta spaccando"), "presa la legna, riprende")
	await _frames(40)
	_check(bersi.busy, "e si rialza")
	hut.cap_wood = 32                              # con la tettoia i legni stanno su due caselle
	hut.output.inventory.add_item(load(RES % "wood_base"), 32)
	_home.touched()
	await _frames(3)
	await _tap(_button(panel, "Prendi la legna"))
	_check(hut.stock() == 0 and _player.inventory.get_item_count(load(RES % "wood_base")) == 52, "32 legni, un tocco solo (%d restano)" % hut.stock())
	hut.cap_wood = 20


func _food() -> void:
	var panel := _panel(&"FolkPanel")
	_home.fed = 0
	_home.touched()
	await _frames(2)
	_check(_reads(panel, "lavora lo stesso"), "senza cibo la scheda lo dice senza allarmi")
	_player.inventory.add_item(load("res://data/items/consumables/con_stew_hunter.tres"), 1)
	await _frames(2)
	await _tap(panel.find_child("con_stew_hunter", true, false))
	_check(_home.fed == 24 and _player.inventory.get_item_count(load("res://data/items/consumables/con_stew_hunter.tres")) == 0 and _reads(panel, "altri 24 legni"), "un tocco, uno stufato: 24 legni")
	await _tap(panel.find_child("con_stew_hunter", true, false))
	_check(_home.fed == 24, "quello che non hai non si può dare")
	var may := _button(panel, "Può prendere la carne")
	var other := Vector3i(-1, 0, 0)
	for i in 144:                                  # il secondo capanno, dal focolare 5: due cataste nella stessa scheda
		if other.x < 0 and _plot.check_grid(load("res://data/build/build_woodcutter.tres"), Vector3i(i % 12, i / 12, 3)) == "":
			other = Vector3i(i % 12, i / 12, 3)
	_plot.place(load("res://data/build/build_woodcutter.tres"), other)
	panel.refresh()
	await _frames(3)
	_check(_home.huts().size() == 2 and panel.find_children("*", "ProgressBar", true, false).size() == 2 and _inside(panel), "due capanni: due cataste, tutto nello schermo")
	_plot.remove(other)
	await _frames(2)
	panel.refresh()
	await _frames(3)
	may = _button(panel, "Può prendere la carne")
	await _tap(may)
	_check(not _home.takes_meat, "il permesso sulla carne si toglie")
	await _tap(_button(panel, "Può prendere la carne"))
	_check(_home.takes_meat and _inside(panel), "e si ridà")
	root.size = Vector2i(2400, 1080)
	await _frames(3)
	_check(_inside(panel), "tutto nello schermo anche a 2400×1080")
	root.size = Vector2i(1280, 720)
	_hud.close_panels()
	await _frames(2)


func _name() -> void:
	var data: Resource = _folk.person(BERSI)
	_said.clear()
	root.get_node("Progress").kings.assign([VEMUND])
	_folk.here.assign([BERSI])
	for i in 3:                                    # con Vemund caduto arriva anche Hallbera: il nome aspetta il suo turno
		if _said.is_empty():
			_folk._come_home()
	_check(_said == ([data.found_name] as Array[String]), "caduto Vemund, dice il suo nome")
	_check(_folk.name_of(data) == "Bersi" and _folk.full_name(data) == "Bersi, il taglialegna", "e da lì si chiama così")
	_folk._load(JSON.parse_string(JSON.stringify(_folk._save())))
	for i in 40:
		_folk._come_home()
	_check(_said.count(data.found_name) == 1 and not data.unnamed_lines[0] in _said, "una volta sola, anche riletto il salvataggio; e la riga di prima non torna più")
	_folk._load({})
	_check(_folk.first_words(data) == data.found_name, "se arriva dopo, si presenta col nome")


func _storehouse() -> void:
	var panel := _panel(&"StorehousePanel")
	var hut: Node = _home.hut()
	_player.inventory.clear()
	_plot.place(load("res://data/build/build_floor_wood.tres"), Vector2i(10, 10))
	var chest := _build("build_chest_wood", Vector3i(10, 10, _plot.SPOT_CHEST))
	_check(chest != null, "un baule")
	hut.output.inventory.add_item(load(RES % "wood_base"), 9)
	_hud.open_panel(&"StorehousePanel")
	await _frames(3)
	var collect: Button = panel.get_node(^"%Collect")
	_check(collect.visible and collect.text == "Ritira tutto (9)" and collect.size.y >= 64.0 and not panel.get_node(^"%Restart").visible, "orto e capanno: «%s», niente da rimettere al lavoro" % collect.text)
	await _tap(collect)
	_check(hut.stock() == 0 and not collect.visible and _player.inventory.get_item_count(load(RES % "wood_base")) == 0, "un tocco: nei bauli, e il pulsante sparisce")
	var bench := _build("build_workbench")
	bench.last = load("res://data/recipes/recipe_res_plank_base.tres")
	panel.refresh()
	await _frames(2)
	var again: Button = panel.get_node(^"%Restart")
	_check(again.visible and again.text == "Rimetti al lavoro (1)", "il banco è fermo e nei bauli c'è legno: «%s»" % again.text)
	await _tap(again)
	_check(bench.is_working() and not again.visible, "un tocco e riparte")
	_hud.close_panels()


func _hearth() -> void:
	var panel: Control = _hud.open_panel(&"HearthPanel")
	for level in range(1, 8):
		panel._pick(level)
		await _frames(3)
		_check(_inside(panel) and panel.get_node(^"%Body").get_global_rect().end.x <= 1280.0 - 104.0 - 24.0, "gradino %d: tutto nello schermo" % level)
	panel._show_tab(&"home")
	await _frames(3)
	_check(panel.get_node(^"%Body").get_child_count() == 5 and _inside(panel), "«La casa»: cinque posti")
	_hud.close_panels()


# --- aiuti ----------------------------------------------------------------

func _panel(panel_name: StringName) -> Control:
	return _hud.get_node(NodePath("Root/" + panel_name))


## Mette il pezzo nella prima casella dove si può (o dove si dice) e lo restituisce.
func _build(id: String, wanted := Vector3i(-1, 0, 0)) -> Node:
	var piece: Resource = load("res://data/build/%s.tres" % id)
	var where := wanted
	for i in 144:
		if where.x < 0 and _plot.check(piece, Vector3i(i % 12, i / 12, 3)) == "":
			where = Vector3i(i % 12, i / 12, 3)
	_plot.place(piece, where)
	return _plot.node_at(where)


func _button(top: Node, text: String) -> Button:
	for button: Button in top.find_children("*", "Button", true, false):
		if button.is_visible_in_tree() and button.text.begins_with(text):
			return button
	return null


func _reads(top: Node, text: String) -> bool:
	return top.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return l.is_visible_in_tree() and text in l.text)


## Tocco vero: giù e su nel punto, passando dalla finestra.
func _tap(button: Control) -> void:
	if not button:
		_check(false, "manca il pulsante da toccare")
		return
	var at: Vector2 = button.get_global_transform_with_canvas() * (button.size * 0.5)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = root.get_final_transform() * at
		event.global_position = event.position
		Input.parse_input_event(event)
		await process_frame
	await _frames(2)


func _inside(panel: Control) -> bool:
	var screen := Rect2(Vector2.ZERO, root.get_visible_rect().size).grow(1.0)
	return panel.find_children("*", "Control", true, false).all(func(c: Control) -> bool:
		return not c.is_visible_in_tree() or not (c is Button or c is Label) or screen.encloses(c.get_global_rect()))


func _tab() -> void:
	var key := InputEventKey.new()
	key.keycode = KEY_TAB
	key.physical_keycode = KEY_TAB
	key.pressed = true
	Input.parse_input_event(key)
	await _frames(3)


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _check(ok: bool, what: String) -> void:
	print("  ok  " if ok else "  NO  ", what)
	if not ok:
		_bad += 1
