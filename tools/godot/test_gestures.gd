extends SceneTree
## Prova headless dei gesti sulla UI (docs/ui.md → «Comandi», «Avvisi»): ogni pannello si chiude toccando la striscia a destra
## anche lontano dalla X; un oggetto trascinato sopra il personaggio non lo gira, il dito da solo sì; un avviso già fuori resta
## al suo posto quando si apre un pannello, aspetta lì sotto e poi riprende; uno lungo non copre la vita né la Saga; nel Crafting ogni
## ricetta sta nello schermo, gli ingredienti in una fila; un effetto attivo si presenta quando lo si vede e, toccato, apre la scheda,
## anche col secondo dito mentre si cammina.
## timeout 120 Godot_Game_Engine_4.7.2_console.exe --headless --path . --fixed-fps 60 --script tools/godot/test_gestures.gd
## Esce con 0 se tutto passa (riga finale `GESTURES ok`), 1 altrimenti.

const SIZES: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1608, 720), Vector2i(1024, 768)]

var _fails := 0
var _hud: Node
var _player: Node
var _events: Object = load("res://game/systems/events/game_events.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(1608, 720)
	root.get_node(^"SaveGame").enabled = false
	root.get_node(^"Saga").plays_scenes = false
	change_scene_to_file("res://game/main/main.tscn")
	while current_scene == null or current_scene.name != "Main":
		await process_frame
	_hud = current_scene.get_node(^"Hud")
	_player = current_scene.get_node(^"Player")
	while current_scene.get_node(^"LoadingScreen").visible or _player.process_mode == Node.PROCESS_MODE_DISABLED:
		await process_frame

	await _strip_closes()
	await _dragging_does_not_turn()
	await _notices_stay()
	await _notices_fit()
	await _recipes_fit()
	await _effects_say()
	await _effects_by_finger()
	print("GESTURES ok" if _fails == 0 else "GESTURES %d errori" % _fails)
	quit(0 if _fails == 0 else 1)


func _strip_closes() -> void:
	var stuck: Array[String] = []
	var seen := 0
	for panel: Control in _hud.get_node(^"Root").get_children().filter(func(c: Node) -> bool: return c.has_node(^"CloseStrip")):
		var strip: Control = panel.get_node(^"CloseStrip")
		_hud.open_panel(panel.name)
		await _frames(3)
		if not panel.visible:                   # si apre solo con qualcosa davanti: un baule, una stazione
			panel.show()
			await _frames(2)
		seen += 1
		await _tap(strip.get_global_rect().get_center() + Vector2(0, 150))
		if panel.visible:
			stuck.append(String(panel.name))
			panel.hide()
		await _frames(2)
	_check(seen >= 12 and stuck.is_empty(), "%d pannelli si chiudono toccando la striscia lontano dalla X%s" % [seen, "" if stuck.is_empty() else ", questi no: %s" % [stuck]])


func _dragging_does_not_turn() -> void:
	_player.inventory.clear()
	_player.inventory.add_item(load("res://data/items/resources/res_wood_base.tres"), 5)
	_hud.open_panel(&"InventoryPanel")
	await _frames(4)
	var panel: Control = _hud.get_node(^"%InventoryPanel")
	var turntable: Node3D = panel.get_node(^"%Turntable")
	var doll: Control = panel.get_node(^"%Preview")
	var middle := doll.get_global_rect().get_center()
	var from: Vector2 = panel._slots[0].get_global_rect().get_center()
	var before := turntable.rotation.y
	await _press(from)
	for i in 24:
		await _move(from.lerp(middle + Vector2(60, 0), i / 23.0))
	var dragging := root.gui_is_dragging()
	await _move(middle - Vector2(60, 0))
	_check(dragging and is_equal_approx(turntable.rotation.y, before), "un oggetto portato sopra il personaggio non lo gira")
	await _release(middle - Vector2(60, 0))
	await _press(middle)
	await _move(middle + Vector2(80, 0))
	_check(absf(turntable.rotation.y - before) > 0.1, "il dito da solo sì")
	await _release(middle + Vector2(80, 0))
	_hud.close_panels()
	await _frames(3)


func _notices_stay() -> void:
	var toasts: Node = _hud.get_node(^"%ItemToasts")
	while toasts.get_child_count() > 0 or _hud.get_node(^"%Announcer").is_busy():
		await process_frame
	_events.notice.emit(null, "Prima", "Un avviso già fuori quando si apre il menu")
	await _frames(40)
	var first: Control = toasts.get_child(0)
	first.born -= 5000                      # la prova corre più dell'orologio: nato da poco cambierebbe posto
	var place := first.global_position
	_hud.open_panel(&"InventoryPanel")
	await _frames(30)
	_check(is_instance_valid(first) and first.global_position.is_equal_approx(place) and not first.is_visible_in_tree(),
			"l'avviso di prima non si sposta e non copre il pannello")
	_events.notice.emit(null, "Dopo", "Uno arrivato col pannello aperto")
	await _frames(30)
	var second: Control = toasts.get_children().filter(func(t: Node) -> bool: return t.caption == "Dopo")[0]
	var box := second.get_global_rect()
	var strip: Control = _hud.get_node(^"%InventoryPanel/CloseStrip")
	_check(second.is_visible_in_tree() and box.position.y > 360.0 and box.end.x <= strip.global_position.x and box.end.y <= 720.0,
			"quello nuovo esce in basso a destra: %s" % box)
	_hud.close_panels()
	await _frames(5)
	_check(is_instance_valid(first) and first.global_position.is_equal_approx(place) and first.is_visible_in_tree(), "chiuso il menu il primo riprende dov'era")
	while toasts.get_child_count() > 0:
		await process_frame
	for i in 4:
		_events.notice.emit(null, "Avviso %d" % i, "Uno di quattro: l'ultimo aspetta il suo posto")
	await _frames(20)
	for toast: Control in toasts.get_children():
		toast.born -= 5000
	_hud.open_panel(&"InventoryPanel")
	await _frames(5)
	_events.notice.emit(null, "Avviso 3", "Uno di quattro: l'ultimo aspetta il suo posto")
	await _frames(20)
	_check(toasts.get_children().any(func(t: Control) -> bool: return t.caption == "Avviso 3" and t.is_visible_in_tree()), "uno rimasto in coda, se torna a pannello aperto, si legge")
	_hud.close_panels()
	while toasts.get_child_count() > 0:
		await process_frame


## In alto fra la vita e la Saga c'è poco posto sugli schermi stretti: il testo va a capo.
func _notices_fit() -> void:
	var toasts: Node = _hud.get_node(^"%ItemToasts")
	for window: Vector2i in SIZES:
		root.size = window
		await _frames(4)
		_events.notice.emit(load("res://assets/ui/icons/ui_bag.tres"), "Zaino pieno", "3 Legno a terra, accanto a te, e altre cinque cose")
		await _frames(20)
		var box: Rect2 = toasts.get_child(0).get_global_rect()
		var over := [&"Vitals", &"Saga"].filter(func(id: StringName) -> bool: return box.intersects(_hud.find_child(id, true, false).get_global_rect()))
		_check(over.is_empty(), "a %d×%d un avviso lungo sta fra la vita e la Saga %s" % [window.x, window.y, "" if over.is_empty() else "%s copre %s" % [box, over]])
		while toasts.get_child_count() > 0:
			await process_frame
	root.size = Vector2i(1608, 720)
	await _frames(4)


## Ogni ricetta scelta una volta, anche quelle con sei ingredienti: la scheda non finisce sotto la striscia né fuori dallo schermo.
func _recipes_fit() -> void:
	var panel: Control = _hud.open_panel(&"CraftingPanel")
	await _frames(3)
	var detail: Control = panel.find_child("Detail", true, false)
	for window: Vector2i in SIZES:
		root.size = window
		await _frames(4)
		var out: Array[String] = []
		var many := 0
		for i in panel._shown.size():
			panel._select(i)
			var row: Array = panel.get_node(^"%Ingredients").get_children()
			for box: Control in row:
				box.get_child(1).text = "bauli 120"          # la scritta più larga
			panel._fit_ingredients()
			await _frames(2)
			many = maxi(many, row.size())
			if row.any(func(box: Control) -> bool: return box.position.y != row[0].position.y):
				out.append("%s (ingredienti a capo)" % panel._shown[i].result.display_name)
			var corner := detail.get_global_rect().end
			if corner.x > panel.get_node(^"CloseStrip").global_position.x + 0.5 or corner.y > root.get_visible_rect().size.y + 0.5:
				out.append(panel._shown[i].result.display_name)
		_check(panel._shown.size() > 10 and out.is_empty(), "a %d×%d %d ricette, fino a %d ingredienti, stanno nello schermo %s" % [window.x, window.y, panel._shown.size(), many, "" if out.is_empty() else str(out)])
	root.size = Vector2i(1608, 720)
	_hud.close_panels()


## Chi si riposa lo legge sotto la vita e basta. Arrivato col menu aperto, un effetto aspetta la chiusura per presentarsi; rinnovato
## quando è quasi finito si ripresenta, prima no. Un tocco apre la scheda sulla sua riga, un altro la chiude.
func _effects_say() -> void:
	var strip: Control = _hud.get_node(^"Root/Play/BuffStrip")
	var card: Control = strip.get_node(^"%BuffCard")
	var stats: Node = _player.stats
	_player.armor.off = true
	stats.clear_buffs()
	_hud.open_panel(&"InventoryPanel")
	await _frames(3)
	root.get_node(^"Hearth").rest(_player)
	await _frames(240)
	_hud.close_panels()
	await _frames(3)
	_check(strip.shown.size() == 1 and strip._newest.title == "Riposato" and strip._name_left > 2.5, "chiuso il menu, l'effetto nuovo si presenta")
	await _frames(200)
	stats.buffs()[0].time_left -= 10.0
	root.get_node(^"Hearth").rest(_player)
	_check(strip._name_left <= 0.0, "rinnovato subito non si ripete")
	stats.buffs()[0].time_left = 30.0
	root.get_node(^"Hearth").rest(_player)
	_check(strip._name_left > 2.5, "rinnovato quando sta per finire sì")
	var toasts: Array = _hud.get_node(^"%ItemToasts").get_children()
	_check(not toasts.any(func(t: Node) -> bool: return t.caption == "Riposato"), "e nessun avviso lo dice una seconda volta")
	var at: Vector2 = strip.global_position + strip._center(0)
	var turns := [0]
	card.opened.connect(func(_on: bool) -> void: turns[0] += 1)
	await _tap(at)
	_check(card.visible and card._hot == 0 and card._words.size() == 1, "toccato, apre la scheda sulla sua riga")
	await _frames(400)
	_check(card.visible and turns[0] == 1, "col mouse fermo lì sopra resta aperta")
	await _tap(at)
	await _frames(30)
	_check(not card.visible and turns[0] == 2, "toccato di nuovo, la chiude, e lì sopra non si riapre")
	await _move(at + Vector2(500, 200), 0)
	await _move(at, 0)
	await _frames(30)
	_check(card.visible, "tornandoci sopra col mouse sì")
	await _move(at + Vector2(500, 200), 0)
	await _frames(40)
	_check(not card.visible, "e andandosene si chiude")


## Il dito vero, col mouse finto che Godot gli mette accanto (solo al primo): la scheda si apre e si chiude anche mentre l'altro pollice
## tiene il joystick, e il tocco che la chiude non preme la Saga, che lì sotto non si vede.
func _effects_by_finger() -> void:
	var strip: Control = _hud.get_node(^"Root/Play/BuffStrip")
	var card: Control = strip.get_node(^"%BuffCard")
	var saga: Node = root.get_node(^"Saga")
	var tap: Control = _hud.get_node(^"Root/Play/SagaTracker/Tap")
	var at: Vector2 = strip.global_position + strip._center(0)
	var open: bool = saga.tracker_open
	var stick := Vector2(220, 600)
	for finger in [1, 0]:
		if finger == 1:
			_finger(stick, true, 0)
			await _frames(3)
		await _touch(at, finger)
		_check(card.visible, "%s la apre" % ("il secondo dito, col joystick tenuto," if finger == 1 else "il dito"))
		await _touch(card.get_global_rect().get_center(), finger)
		await _frames(3)
		_check(not card.visible and saga.tracker_open == open, "un tocco sulla scheda la chiude, e la Saga lì sotto resta com'è")
		await _touch(at, finger)
		var beside := Vector2(tap.get_global_rect().get_center().x, tap.get_global_rect().end.y - 2.0)
		if card.get_global_rect().has_point(beside):
			beside = Vector2(900, 500)
		await _touch(beside, finger)
		await _frames(3)
		_check(not card.visible and saga.tracker_open == open, "uno accanto pure: %s" % beside)
		if finger == 1:
			_finger(stick, false, 0)
			await _frames(3)
	await _touch(tap.get_global_rect().get_center(), 0)
	_check(saga.tracker_open != open, "chiusa la scheda, la Saga risponde di nuovo")
	saga.tracker_open = open
	_player.armor.off = false


func _touch(at: Vector2, finger: int) -> void:
	_finger(at, true, finger)
	await _frames(2)
	_finger(at, false, finger)
	await _frames(2)


func _finger(at: Vector2, down: bool, finger: int) -> void:
	var event := InputEventScreenTouch.new()
	event.index = finger
	event.pressed = down
	event.position = root.get_final_transform() * at
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _tap(at: Vector2) -> void:
	await _press(at)
	await _release(at)


func _press(at: Vector2) -> void:
	await _move(at, 0)
	_button(at, true)
	await _frames(2)


func _release(at: Vector2) -> void:
	_button(at, false)
	await _frames(2)


func _button(at: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	event.pressed = down
	event.position = at
	event.global_position = at
	root.push_input(event, true)


var _last := Vector2.ZERO


func _move(at: Vector2, mask := MOUSE_BUTTON_MASK_LEFT) -> void:
	var event := InputEventMouseMotion.new()
	event.button_mask = mask
	event.position = at
	event.global_position = at
	event.relative = at - _last
	_last = at
	root.push_input(event, true)
	await process_frame


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _check(ok: bool, what: String) -> void:
	print(("  ok  " if ok else "  NO  ") + what)
	if not ok:
		_fails += 1
