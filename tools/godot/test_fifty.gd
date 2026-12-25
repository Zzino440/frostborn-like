extends SceneTree
## Prova headless dei cinquanta (docs/progression.md → «I cinquanta»): prima della caduta di Vemund i draugr sono draugr; dopo, a ogni
## uscita tre di loro portano un nome, mai due volte lo stesso e l'ultima dopo tutti gli altri; abbattuto uno, il conto e la Fama;
## chi si lascia in piedi si ritrova la volta dopo. Grim nella Foresta morta, il grazie di Odd, i racconti della gente uno a viaggio.
## L'impresa e la pietra per la casa, la lastra coi nomi nella linguetta Pietre, le righe di Ásta che ci stanno. Salvataggio.
## timeout 170 Godot_Game_Engine_4.7.2_console.exe --headless --path . --fixed-fps 60 --script tools/godot/test_fifty.gd
## Esce con 0 se tutto passa (riga finale `FIFTY ok`), 1 altrimenti.

const PLACE := "res://data/places/place_%s.tres"
const WHISPER := 118             ## lettere al massimo di una riga di Ásta

var _fails := 0
var _main: Node
var _saga: Node
var _fifty: Node
var _progress: Node
var _folk: Node
var _events: GDScript


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var save_game: Node = root.get_node("SaveGame")
	save_game.path = "user://test_fifty/character.json"
	save_game.enabled = false
	_saga = root.get_node("Saga")
	_fifty = _saga.fifty
	_progress = root.get_node("Progress")
	_folk = root.get_node("Folk")
	_events = load("res://game/systems/events/game_events.gd")
	change_scene_to_file("res://game/main/main.tscn")
	while current_scene == null:
		await process_frame
	_main = current_scene
	var player: Node = _main.get_node("Player")
	while player.process_mode == Node.PROCESS_MODE_DISABLED:
		await process_frame
	for ring in [1, 2, 3]:
		_progress.firsts["ring:%d" % ring] = true
	for id: String in ["pine_forest", "stone_field", "dead_forest", "dark_wood"]:
		_saga.tallies["place:place_" + id] = 5

	# 1. La lista
	var who: Dictionary = _fifty.WHO
	_check(who.size() + _fifty.ALIVE.size() == _fifty.ALL, "quarantotto da cercare e due vivi")
	var long: Array = who.keys().filter(func(id: StringName) -> bool: return ("%s. %s" % [id, who[id]]).length() > WHISPER)
	var lines: Dictionary = load("res://game/systems/saga/whispers.gd").LINES
	long.append_array(lines.keys().filter(func(id: StringName) -> bool: return lines[id].length() > WHISPER))
	_check(long.is_empty(), "le righe di Ásta sono corte %s" % [long])
	var clash: Array = who.keys().filter(func(id: StringName) -> bool: return String(id) in _saga.stage.NAMES)
	_check(clash.is_empty(), "nessuno ha un nome che il giocatore può scegliere %s" % [clash])

	# 2. Prima di Vemund
	_go("pine_forest")
	_check(_named().is_empty() and _fifty.count() == 0, "con Vemund in piedi i draugr sono draugr")

	# 3. Dopo
	_progress.kings.append(&"enemy_king_hunter")
	_go("base")
	_check(_fifty.count() == 2 and _fifty.found() == [&"Bersi", &"Hallbera"], "caduto lui, a casa sono già due")
	_go("dark_wood")
	var guards := get_nodes_in_group(&"targets").filter(func(body: Node) -> bool: return body.get(&"data") and String(body.data.id).begins_with("enemy_draugr"))
	_check(_named().size() == mini(guards.size(), 3), "dove non camminano draugr, al massimo chi fa la guardia a un baule (%d)" % guards.size())
	_go("pine_forest")
	var first: Dictionary = _named()
	_check(first.keys() == [&"Asmund", &"Dagny", &"Geir"], "tre draugr col nome: %s" % [first.keys()])
	var geir: Node = first[&"Geir"]
	var paid := {}
	_progress.fame_gained.connect(func(amount: int, reason: String) -> void: paid[reason] = amount)
	var bar: Node = _main.get_node("Hud").find_children("*", "", true, false).filter(func(n: Node) -> bool: return n.has_method(&"show_target"))[0]
	bar.show_target(geir.health)
	_check(bar._name.text == "Geir" and bar._name.self_modulate != Color.WHITE, "sopra la testa c'è scritto Geir, in azzurro")
	geir.health.damage(1000000.0, Vector3.ZERO)
	await _frames(3)
	_check(_fifty.count() == 3 and _saga.tally(&"named", &"Geir") == 1, "caduto Geir sono tre")
	_check(paid.get("Geir", 0) == _progress.worth(_fifty.FAME), "+%d di Fama col suo nome, oltre a quella del draugr" % paid.get("Geir", 0))
	_check(&"first_name" in _saga.told, "Ásta dice quanti ne mancano")
	var other: Array = get_nodes_in_group(&"targets").filter(func(body: Node) -> bool: return body.get(&"data") and body.data.id == &"enemy_draugr" and not body in first.values() and body != geir)
	other[0].health.damage(1000000.0, Vector3.ZERO)
	await _frames(3)
	_check(_fifty.count() == 3, "uno senza nome non conta")
	_go("stone_field")
	_check(_named().keys() == [&"Asmund", &"Dagny", &"Gudrun"], "chi si è lasciato in piedi si ritrova: %s" % [_named().keys()])

	# 4. Grim e il grazie di Odd
	_go("dead_forest")
	_check(not _named().has(&"Grim"), "Grim aspetta che cada Ketill")
	_progress.kings.append(&"enemy_king_smith")
	_go("dead_forest")
	var grim: Node = _named().get(&"Grim")
	_check(grim != null and _named().size() == 4, "nella Foresta morta c'è Grim, oltre ai tre")
	var had: int = _fifty.count()
	if grim:
		grim.health.damage(1000000.0, Vector3.ZERO)
	await _frames(3)
	_check(_saga.tally(&"smith", &"Grim") == 1 and _fifty.count() == had, "è un fabbro: non è dei cinquanta")
	_go("dead_forest")
	_check(not _named().has(&"Grim"), "e trovato una volta riposa")

	# 5. I racconti: uno a viaggio, in ordine, una volta sola
	for person: Resource in _folk.people():
		_check(person.tales.size() == 3 and person.tales.all(func(tale: String) -> bool: return tale.length() <= 80), "%s: tre racconti corti" % person.display_name)
	var odd: Resource = _folk.person(&"folk_odd")
	_folk.here.append(&"folk_odd")
	var seasons: Node = root.get_node("Seasons")
	var log: GDScript = load("res://game/systems/events/message_log.gd")
	_check(_folk.talk(odd) == odd.thanks and log.lines[0].title == "Odd", "Odd ringrazia per Grim, e resta nel Diario")
	_check(not _folk.talk(odd) in odd.tales, "fino al prossimo viaggio parla d'altro")
	var told: Array = []
	for i in 4:
		seasons.day_passed.emit(1)
		var said: String = _folk.talk(odd)
		if said in odd.tales:
			told.append(said)
	_check(told == Array(odd.tales), "poi i tre racconti, in ordine e basta")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(_folk._save()))
	_folk._load(saved)
	seasons.day_passed.emit(1)
	_check(not _folk.talk(odd) in odd.tales and odd.id in _folk._thanked, "riletto il salvataggio non ricomincia")
	var bersi: Resource = _folk.person(&"folk_bersi")
	_progress.kings.clear()
	_check(not _folk.talk(bersi) in bersi.tales, "Bersi non racconta finché non si ricorda chi è")
	_progress.kings.append(&"enemy_king_hunter")

	# 6. La lastra, l'impresa, l'ultima
	var panel: Node = _main.get_node("Hud").open_panel(&"SagaPanel")
	panel.show_tab(&"stones")
	await _frames(2)
	var row: Array = panel.get_node("%StoneList").get_children().filter(func(b: Button) -> bool: return "cinquanta" in b.text)
	_check(row.size() == 1 and "%d di 50" % _fifty.count() in row[0].text, "nella linguetta Pietre: «%s»" % (row[0].text.strip_edges() if row else ""))
	for id: StringName in who:
		if id != &"Eldrid" and _saga.tally(&"named", id) == 0:
			_events.happened.emit(&"named", id)
	_go("pine_forest")
	_check(_named().keys() == [&"Eldrid"], "Eldrid per ultima")
	_named()[&"Eldrid"].health.damage(1000000.0, Vector3.ZERO)
	await _frames(4)
	_check(_fifty.count() == 50 and &"fifty" in _saga.told, "cinquanta")
	_check(_saga.feats.golden(&"feat_names"), "l'impresa è d'oro")
	var stone: Resource = load("res://data/items/build/build_stone_fifty.tres")
	_check(player.inventory.get_item_count(stone) == 1 or _saga._owed.has(stone.resource_path), "la pietra è nello zaino")
	_go("pine_forest")
	_check(_named().is_empty(), "poi i draugr sono solo draugr")
	panel = _main.get_node("Hud").open_panel(&"SagaPanel")
	panel.show_tab(&"stones")
	await _frames(2)
	row = panel.get_node("%StoneList").get_children().filter(func(b: Button) -> bool: return "cinquanta" in b.text)
	row[0].pressed.emit()
	await _frames(30)
	var words: RichTextLabel = panel.get_node("%Slab").words
	_check(words.get_parsed_text().count(",") == 49 and words.get_content_height() <= words.size.y + 1.0,
			"sulla lastra ci stanno tutti (%d su %d)" % [words.get_content_height(), words.size.y])
	panel.get_node("%StoneList").get_child(1).pressed.emit()
	await _frames(2)
	print("FIFTY ok" if _fails == 0 else "FIFTY %d errori" % _fails)
	quit(0 if _fails == 0 else 1)


## Chi porta un nome in questa mappa: nome → draugr, in ordine alfabetico.
func _named() -> Dictionary:
	var out := {}
	for body: Node in get_nodes_in_group(&"targets"):
		if body.get(&"data") and String(body.data.id).begins_with("enemy_draugr") and body.health.display_name != body.data.display_name:
			out[StringName(body.health.display_name)] = body
	var names := out.keys()
	names.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	var sorted := {}
	for id: StringName in names:
		sorted[id] = out[id]
	return sorted


## Come «Entra» dalla mappa del mondo, senza i nemici che vagano.
func _go(id: String) -> void:
	var where: Resource = load(PLACE % id)
	_main.get_node("World").remove_child(_main.map)
	_main.map.free()
	_main._load_place(where)
	_events.place_entered.emit(where)


func _frames(count: int) -> void:
	for i in count:
		await physics_frame


func _check(ok: bool, what: String) -> void:
	print("  %s  %s" % ["ok" if ok else "NO", what])
	_fails += int(not ok)
