extends SceneTree
## Prova headless del menu cheat (docs/ui.md → «Menu cheat»): ogni sezione apre, lascia scorrere il dito e risponde a ogni
## tocco; zaino pieno detto; le due azioni che cancellano chiedono prima, e la domanda sparisce col pannello.
## Le misure sui tre schermi le guarda test_screens.gd.
## godot --headless --fixed-fps 60 --path . --script tools/godot/test_cheat.gd → CHEAT ok

const WOOD: ItemData = preload("res://data/items/resources/res_wood_base.tres")

var _fails := 0
var _main: Node
var _hud: Node
var _panel: Control
var _player: Node


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
	print("%s %s" % ["  ok  " if ok else "  NO  ", what])


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _button(text: String) -> Button:
	for b: Button in _panel.find_children("*", "Button", true, false):
		if b.text == text and b.is_visible_in_tree():
			return b
	return null


func _press(text: String) -> String:
	_button(text).pressed.emit()
	return _result()


func _result() -> String:
	return _panel.get_node(^"%Result").text


func _run() -> void:
	root.size = Vector2i(1280, 720)
	root.get_node(^"SaveGame").enabled = false
	root.get_node(^"Saga").plays_scenes = false
	change_scene_to_file("res://game/main/main.tscn")
	while current_scene == null or current_scene.name != "Main":
		await process_frame
	_main = current_scene
	_hud = _main.get_node(^"Hud")
	_player = _main.get_node(^"Player")
	_panel = _hud.get_node(^"%CheatPanel")
	while _main.get_node(^"LoadingScreen").visible:
		await process_frame
	var progress: Node = root.get_node(^"Progress")
	var hearth: Node = root.get_node(^"Hearth")
	_hud._toggle(_panel, true)
	await _frames(3)

	# Oggetti
	var shown := 0
	for i in _panel.CATEGORIES.size():
		_press(_panel.CATEGORIES[i][0])
		await _frames(2)
		shown += _slots().size()
	var there := 0
	for dir in DirAccess.get_directories_at("res://data/items"):
		there += Array(DirAccess.get_files_at("res://data/items/" + dir)).filter(func(f: String) -> bool: return f.ends_with(".tres")).size()
	_check(shown == there, "tutti gli oggetti del gioco in una categoria (%d su %d)" % [shown, there])
	_press("Risorse")
	await _frames(3)
	_player.inventory.clear()
	_press("10")
	_slot(WOOD).pressed.emit()
	_check(_player.inventory.get_item_count(WOOD) == 10 and _result() == "+10 " + WOOD.display_name, "un tocco dà la quantità scelta: «%s»" % _result())
	_press("Pila")
	_slot(WOOD).pressed.emit()
	_check(_player.inventory.get_item_count(WOOD) == 10 + WOOD.max_stack, "una pila")
	_slot(WOOD).button_down.emit()
	_slot(WOOD).long_pressed.emit()
	_slot(WOOD).pressed.emit()
	_check(_player.inventory.get_item_count(WOOD) == 10 + WOOD.max_stack, "aperta la scheda dell'oggetto, il rilascio non lo dà")
	for i in 60:
		_player.inventory.add_item(WOOD, WOOD.max_stack)
	_slot(WOOD).button_down.emit()
	_slot(WOOD).pressed.emit()
	_check(_result().begins_with("Zaino pieno"), "zaino pieno: «%s»" % _result())
	_check("non ci stanno" in _press("Corredo di prova"), "corredo a zaino pieno: «%s»" % _result())
	_player.inventory.clear()

	# Un pulsante che ferma il dito non lascia scorrere la pagina. Lo scorrimento vero col dito si prova solo su uno schermo tattile.
	var stuck := []
	for i in _panel._sections.size():
		_panel._show_section(i)
		for scroll: Node in _panel.get_node(^"%Page").find_children("*", "ScrollContainer", true, false):
			stuck.append_array(scroll.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.mouse_filter != Control.MOUSE_FILTER_PASS))
	_check(stuck.is_empty(), "ogni pulsante lascia scorrere la pagina")

	# Progressi
	_press("Progressi")
	await _frames(2)
	var level: int = progress.level
	_press("+1 livello")
	_check(progress.level == level + 1, "un livello, uno solo: «%s»" % _result())
	_press("+5 livelli")
	_check(progress.level == level + 6, "cinque livelli")
	_check(_press("+1 sigillo da ogni terra") != "", "sigilli: «%s»" % _result())
	var step: int = hearth.level
	for i in 9:
		_press("Focolare su di un gradino")
	_check(hearth.level > step and _result().begins_with("Prima deve cadere"), "il focolare sale, poi dice cosa manca: «%s»" % _result())
	for i in 5:
		_press("Abbatti il prossimo re")
	_check(progress.kings.size() == 4 and "già" in _result(), "quattro re, poi lo dice: «%s»" % _result())
	_check(_press("+1 tacca in questa terra").begins_with("Qui non"), "tacca nella base: «%s»" % _result())

	# Mondo, dalla base: quello che non si può lo dice e il pannello resta
	_press("Mondo")
	await _frames(2)
	for what: String in ["Il branco arriva fra 20 secondi", "Un viandante in pace", "Un viandante ostile"]:
		_check(_press(what).begins_with("Qui") and _panel.visible, "%s: «%s»" % [what, _result()])
	_check(_press("Un presagio su ogni terra aperta") != "", "presagi: «%s»" % _result())
	_check(_press("Rigenera alberi, rocce e lupi") != "", "rigenera: «%s»" % _result())
	_button("Un lupo davanti a te").pressed.emit()
	_check(not _panel.visible, "il lupo c'è e il pannello si chiude")
	_hud._toggle(_panel, true)
	await _frames(2)
	_check(_button("Torna alla base") != null, "si riapre sull'ultima sezione")

	# Grafica
	_press("Grafica")
	await _frames(2)
	_check(_press("Notte").begins_with("Notte"), "atmosfera: «%s»" % _result())
	_button("Nebbia: sì").button_pressed = false
	_check(get_first_node_in_group(&"ambience").debug_off.get("fog") == true and _button("Nebbia: no") != null, "nebbia spenta, e si legge")
	_hud._toggle(_panel, false)
	_hud._toggle(_panel, true)
	await _frames(2)
	_check(_button("Nebbia: no") != null, "riaperto, l'interruttore dice il vero")

	# Partita
	_press("Partita")
	await _frames(2)
	var plot: Node = _main.map.get_node(^"BasePlot")
	var ask: Control = _panel.get_node(^"%Ask")
	for spot: Variant in plot.walls.keys():
		plot.walls[spot].queue_free()
	plot.walls.clear()
	_press("Azzera le costruzioni")
	_check(ask.visible and plot.walls.is_empty(), "azzera le costruzioni: prima chiede")
	_check(_hud.close_top_panel() and not ask.visible and _panel.visible, "Indietro chiude la domanda, non il pannello")
	_press("Azzera le costruzioni")
	_hud._toggle(_panel, false)
	_hud._toggle(_panel, true)
	await _frames(2)
	_check(not ask.visible, "chiuso il pannello la domanda non torna")
	_press("Azzera le costruzioni")
	ask.get_node(^"%Confirm").pressed.emit()
	await _frames(2)
	_check(not plot.walls.is_empty() and "azzerate" in _result(), "col sì torna la casetta: «%s»" % _result())
	_press("Nuova partita")
	_check(ask.visible and current_scene == _main, "nuova partita: prima chiede")
	print("CHEAT ok" if _fails == 0 else "CHEAT: %d errori" % _fails)
	quit(0 if _fails == 0 else 1)


func _slots() -> Array:
	return _panel.get_node(^"%Page").find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b is ItemSlot)


func _slot(item: ItemData) -> ItemSlot:
	return _slots().filter(func(s: ItemSlot) -> bool: return s.item == item)[0]

