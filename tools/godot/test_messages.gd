extends SceneTree
## Prova headless dei messaggi di gioco (docs/ui.md → «Messaggi»): un avviso resta il tempo di leggerlo, più è lungo più resta; tre
## avvisi da leggere non se ne vanno per il quarto né per gli oggetti raccolti, che aspettano e poi si vedono (sommati); tra gli
## oggetti il più vecchio lascia il posto; tutti gli avvisi e gli annunci si rileggono nel Diario della Saga, il più nuovo in alto.
## timeout 120 Godot_Game_Engine_4.7.2_console.exe --headless --path . --fixed-fps 60 --script tools/godot/test_messages.gd
## Esce con 0 se tutto passa (riga finale `MESSAGES ok`), 1 altrimenti.

const SAVE := "user://test_messages/character.json"

var _fails := 0
var _hud: Node
var _toasts: Node
var _events: Object = load("res://game/systems/events/game_events.gd")
var _log: Object = load("res://game/systems/events/message_log.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(SAVE.get_base_dir())
	for f in [SAVE, SAVE + ".bak"]:
		DirAccess.remove_absolute(f)
	var save_game: Node = root.get_node("SaveGame")
	save_game.path = SAVE
	save_game.enabled = true
	change_scene_to_file("res://game/main/main.tscn")
	while current_scene == null:
		await process_frame
	_hud = current_scene.get_node("Hud")
	_toasts = _hud.get_node("%ItemToasts")
	while current_scene.get_node("Player").process_mode == Node.PROCESS_MODE_DISABLED:
		await process_frame
	while _toasts.get_child_count() > 0 or _hud.get_node("%Announcer").is_busy():
		await process_frame

	await _reading_time()
	await _nobody_pushes()
	await _items_make_room()
	await _announcement()
	await _diary()
	print("MESSAGES ok" if _fails == 0 else "MESSAGES %d errori" % _fails)
	quit(0 if _fails == 0 else 1)


func _reading_time() -> void:
	_events.notice.emit(null, "Zaino pieno", "")
	var short := await _life()
	_events.notice.emit(null, "Zaino pieno", "3 Legno a terra, accanto a te, e altre cinque cose che non ci stanno")
	var long := await _life()
	_check(short > 2.5 and short < 4.0, "«Zaino pieno» resta %.1f s" % short)
	_check(long > short + 2.0 and long < 8.0, "un avviso lungo resta di più: %.1f s" % long)


## Secondi per cui l'unico avviso resta a schermo.
func _life() -> float:
	var frames := 0
	while _toasts.get_child_count() > 0:
		await process_frame
		frames += 1
	return frames / 60.0


func _nobody_pushes() -> void:
	for i in 4:
		_events.notice.emit(null, "Avviso %d" % i, "Uno che va letto")
	var wood: Resource = load("res://data/items/resources/res_wood_base.tres")
	for i in 2:
		_toasts.collect(wood, 2)
		await process_frame
	_check(_captions() == ["Avviso 0", "Avviso 1", "Avviso 2"], "i primi tre restano: %s" % [_captions()])
	while "Avviso 0" in _captions():
		await process_frame
	await process_frame
	_check("Avviso 3" in _captions(), "andato via il primo si vede il quarto: %s" % [_captions()])
	var pile: Array = _toasts.get_children().filter(func(t: Node) -> bool: return t.item == wood)
	_check(pile.size() == 1 and pile[0].quantity == 4, "e la legna raccolta intanto, sommata")
	while _toasts.get_child_count() > 0:
		await process_frame


func _items_make_room() -> void:
	for id: String in ["wood_base", "stone_base", "bone_base"]:
		_toasts.collect(load("res://data/items/resources/res_%s.tres" % id), 1)
		await process_frame
		await process_frame
	_events.notice.emit(null, "Un ululato", "Arrivano")
	_check(_captions() == ["Raccolto", "Raccolto", "Un ululato"], "un avviso prende il posto dell'oggetto più vecchio: %s" % [_captions()])
	while _toasts.get_child_count() > 0:
		await process_frame


func _announcement() -> void:
	var announcer: Control = _hud.get_node("%Announcer")
	_events.announced.emit("Il freddo morde", "La vita gelata torna solo accanto a un fuoco o con un cibo caldo")
	await process_frame
	var frames := 0
	while announcer.is_busy():
		await process_frame
		frames += 1
	_check(frames > 5.5 * 60.0 and frames < 9.0 * 60.0, "l'annuncio grande resta %.1f s" % (frames / 60.0))


func _diary() -> void:
	var titles: Array = _log.lines.map(func(line: Dictionary) -> String: return line.title)
	_check(titles.slice(0, 2) == ["Il freddo morde", "Un ululato"] and "Avviso 0" in titles and not "Raccolto" in titles,
			"nel Diario gli ultimi messaggi, dal più nuovo, senza gli oggetti: %s" % [titles.slice(0, 6)])
	_events.notice.emit(null, "Un ululato", "Arrivano")
	_events.notice.emit(null, "Un ululato", "Arrivano")
	_check(_log.lines[0].title == "Un ululato" and _log.lines[1].title == "Il freddo morde", "lo stesso due volte di fila è una riga sola")
	var panel: Control = _hud.open_panel(&"SagaPanel")
	panel.show_tab(&"log")
	await process_frame
	_check(panel.get_node("%LogList").get_child_count() == _log.lines.size(), "la linguetta Diario li elenca (%d)" % _log.lines.size())
	_hud.close_panels()


func _captions() -> Array:
	return _toasts.get_children().filter(func(t: Node) -> bool: return not t.is_queued_for_deletion()).map(func(t: Node) -> String: return t.caption)


func _check(ok: bool, what: String) -> void:
	print(("  ok  " if ok else "  NO  ") + what)
	if not ok:
		_fails += 1
