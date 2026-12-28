extends SceneTree
## Prova headless della schermata Eroe e del livello nuovo (docs/progression.md): il filo della Fama somma i punti e riparte,
## salendo di livello la vita torna piena e si accende la luce, il pallino conta le scelte, dal pannello si incide, si mette un
## urlo sul pulsante, si rincide solo nella base; caduto un re il pannello della sua forza si apre da solo quando c'è calma e
## la scelta resta. Il nome scelto prende il posto del soprannome e torna col salvataggio.
## timeout 90 Godot_Game_Engine_4.7.2_console.exe --headless --path . --fixed-fps 60 --script tools/godot/test_hero.gd
## Scrive su un file di prova (user://test_hero/), mai sul salvataggio vero.

const SAVE := "user://test_hero/character.json"

var _errors := 0
var _main: Node
var _progress: Node
var _hud: Node
var _player: Node
var _panel: Node


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_progress = root.get_node("Progress")
	root.get_node("SaveGame").path = SAVE
	DirAccess.make_dir_recursive_absolute(SAVE.get_base_dir())
	DirAccess.remove_absolute(SAVE)
	root.size = Vector2i(1280, 720)
	_epithets()
	_schedule()
	_lend_songs()
	change_scene_to_file("res://game/main/main.tscn")
	while current_scene == null:
		await process_frame
	_main = current_scene
	while _main.get_node("LoadingScreen").visible:
		await process_frame
	_hud = _main.get_node("Hud")
	_player = _main.get_node("Player")
	_panel = _hud.get_node("%HeroPanel")
	await _fame_and_level()
	await _carving()
	await _songs()
	await _king()
	DirAccess.remove_absolute(SAVE)
	print("HERO %s" % ("ok" if _errors == 0 else "%d errori" % _errors))
	quit(0 if _errors == 0 else 1)


func _epithets() -> void:
	_progress._load({"level": 1})
	_check(_progress.epithet() == "Senza nome", "si comincia Senza nome")
	_check(_progress.epithet(7) == "Spaccalegna" and _progress.epithet(24) == "Flagello dei re", "il soprannome cambia coi livelli")
	_progress._load({"level": 25})
	_progress.chosen_name = "  Ásta Mano di Ferro la Lunga  "
	_check(_progress.epithet() == "Ásta Mano di Ferro", "il nome scelto prende il suo posto, tagliato a %d lettere (%s)" % [_progress.NAME_MAX, _progress.epithet()])
	_check(_progress._save().name == _progress.chosen_name, "il nome scelto sta nel salvataggio")
	var timer: Timer = root.get_node("SaveGame")._timer
	_check(not timer.is_stopped(), "scelto il nome si salva")
	timer.stop()
	_progress._load({"level": 25, "name": "Ásta"})
	_check(_progress.epithet() == "Ásta" and timer.is_stopped(), "letto da un salvataggio resta, senza farne scrivere un altro")
	_progress._load({})
	_check(_progress.chosen_name == "", "partita nuova: di nuovo senza nome")


## Rune per livello: 3, 5, 7… fino al 25, poi una a livello.
func _schedule() -> void:
	var given := []
	for level in range(1, 28):
		_progress._load({"level": level})
		if _progress.rune_points() > (given.size() if level > 1 else 0):
			given.append(level)
	_check(given == [3, 5, 7, 9, 11, 13, 15, 17, 19, 21, 23, 25, 26, 27], "una runa ai livelli %s" % [given])
	_progress._load({"level": 1})
	_check(_progress.next_rune_level() == 3, "la prima arriva al 3")


func _fame_and_level() -> void:
	var bar: Node = _hud.get_node("%FameBar")
	_progress._load({"level": 2})
	_check(_hud.get_node("%Hero").get_children().all(func(dot: Node) -> bool: return dot.get("count") in [null, 0]), "al livello 2 niente da scegliere, niente pallino")
	_progress.add(10)
	_progress.add(14, "Prima volta: Piccone")
	_check(bar.get_node("%Gain").text == "+24" and bar.get_node("%Reason").text == "Prima volta: Piccone", "la barra somma i punti e dice perché")
	await _wait(0.6)
	_check(is_equal_approx(bar.get_node("%Bar").value, 0.12), "il filo sta a 24 su 200 (%.2f)" % bar.get_node("%Bar").value)
	_player.health.damage(60.0)
	_check(_player.health.health < _player.health.max_health, "PG ferito")
	_progress.add(200)
	await process_frame
	_check(_progress.level == 3 and _player.health.health == _player.health.max_health, "livello nuovo: vita piena (%.0f)" % _player.health.health)
	_check(_player.get_node_or_null("LevelUpFx") != null, "attorno al PG si accende la luce")
	_check(_hud.get_node("%Hero").get_children().any(func(dot: Node) -> bool: return dot.get("count") == 1), "il pallino sull'elmo: una runa da incidere")
	await _wait(3.2)
	_check(bar.get_node("%Level").text == "Liv. 3" and is_equal_approx(bar.get_node("%Bar").value, 24.0 / 300.0), "il filo è ripartito dal livello 3")
	_check(_player.get_node_or_null("LevelUpFx") == null, "la luce si toglie da sola")
	_progress.add(_progress.cost(3) + _progress.cost(4) + _progress.cost(5))
	await _wait(0.4)
	_check(_progress.level == 6 and _player.get_children().filter(func(n: Node) -> bool: return n.name.begins_with("LevelUpFx")).size() == 1, "tre livelli insieme, una luce sola")


## Tiene premuto «Incidi» finché la runa è incisa.
func _hold(card: Node) -> void:
	card._carve.button_down.emit()
	await _wait(1.0)
	card._carve.button_up.emit()


func _carving() -> void:
	_progress._load({"level": 5})
	_hud.open_panel(&"HeroPanel")
	await process_frame
	await process_frame
	var runes: Node = _panel.get_node("%Runes")
	_check(_panel.visible and runes.visible, "si apre sulle rune quando ce n'è una da incidere")
	_check(_panel.get_node("%Epithet").text == "Spaccalegna" and _panel.get_node("%Level").text == "Livello 5", "soprannome e livello")
	_check(_panel.get_node("%Power").text == str(_player.power()), "la Forza è quella del PG")
	_check(_panel.get_node("%Next").text.begins_with("Al livello 6: "), "cosa porta il livello dopo: «%s»" % _panel.get_node("%Next").text)
	var card: Node = runes._cards[1]
	_check(card._title.text == "Hagalaz" and card._carve.visible, "la scheda di Hagall mostra Hagalaz, da incidere")
	card._carve.button_down.emit()
	await _wait(0.1)
	card._carve.button_up.emit()
	_check(not _progress.has(&"rune_hagalaz") and card._carve.text == "Tieni premuto", "un tocco non basta: il pulsante dice di tenerlo premuto")
	card._carve.button_down.emit()
	await _wait(0.7)
	_check(card._stone.cut > 0.5 and not _progress.has(&"rune_hagalaz"), "tenendo premuto lo scalpello avanza (%.2f)" % card._stone.cut)
	card._carve.button_up.emit()
	await _wait(0.4)
	_check(card._stone.cut == 0.0 and not _progress.has(&"rune_hagalaz"), "lasciata a metà si ricomincia")
	await _hold(card)
	_check(_progress.has(&"rune_hagalaz") and card._title.text == "Hagalaz", "«Incidi» la incide, e la pietra resta un momento")
	await _wait(1.2)
	_check(card._title.text == "Naudiz", "poi la scheda passa a Naudiz")
	await _hold(runes._cards[0])
	await _wait(1.2)
	_check(_progress.carved.size() == 2 and _progress.rune_points() == 0 and not card._carve.visible, "finite le rune, «Incidi» sparisce")
	runes._branches[2].cells[6].pressed.emit()
	_check(runes._cards[2]._title.text == "Dagaz" and runes._cards[2]._state.text == "Dopo Ingwaz", "toccata nella fila, una runa lontana si legge")
	_check(not runes._forget.disabled, "nella base si rincide")
	runes._forget.pressed.emit()
	_panel.get_node("%AskForget").get_node("%Confirm").pressed.emit()
	_check(_progress.carved.is_empty() and _progress.rune_points() == 2, "rincise: tornano da scegliere")
	_progress.carve(_progress.choices()[0])
	var home: Vector3 = _player.global_position
	_player.global_position += Vector3(25.0, 0.0, 0.0)
	runes.refresh()
	_check(runes._forget.disabled, "fuori dal recinto no")
	_player.global_position = home
	_progress._load({"level": 40})
	for i in 16:
		_progress.carve(_progress.choices()[0])   # sempre la prima famiglia non finita
	runes._forget.pressed.emit()                  # «Torna alle rune»: l'ultima ha aperto un passo della via e si vedono quelli
	_check(runes._status.text == "Hai 8 rune da incidere: è rimasta una famiglia sola" and runes._cards[0]._state.text == "Incisa",
			"finite due famiglie si sceglie nella terza")
	while _progress.rune_points() > 0:
		_progress.carve(_progress.choices()[0])
	runes._forget.pressed.emit()
	_check(_progress.carved.size() == 24 and runes._status.text.begins_with("Le hai incise tutte"), "incise tutte e 24")
	_hud.close_panels()
	await process_frame


func _songs() -> void:
	var known: Array = _progress.all_songs()
	_progress._load({"level": 5, "songs": [str(known[0].id), str(known[1].id)]})
	_hud.open_panel(&"HeroPanel")
	await process_frame
	_panel.get_node("%SongsButton").pressed.emit()
	var tab: Node = _panel.get_node("%Songs")
	_check(tab._name.text == "Nessun urlo" and tab._note.text == "Tocca un urlo per metterlo qui", "pulsante vuoto: si sceglie")
	var first: Node = _card_of(tab, known[0].id)
	first.pressed.emit()
	_check(_progress.slots[0] == known[0].id and first.theme_type_variation == &"SlotSelected", "toccato, l'urlo va sul pulsante e la sua scheda si accende")
	_check(tab._words[0].text == known[0].words[0].to_upper() and tab._back[0].text == "" and tab._words[1].modulate.a < 1.0
			and tab._back[1].text == "torna quando cade il primo re", "si sa una parola su tre; la seconda torna col primo re")
	first.pressed.emit()
	_check(_progress.slots[0] == known[0].id, "toccato di nuovo resta lì")
	_check(_card_of(tab, known[2].id).disabled, "un urlo da trovare non si tocca")
	_progress._load({"level": 5, "kings": ["enemy_king_hunter"], "songs": [str(known[0].id)], "slots": [str(known[0].id)]})
	_check(tab._words[1].modulate.a == 1.0 and tab._back[1].text.replace("\u00a0", " ") == "più forte, torna in 34 s" and tab._back[2].text == "torna quando cade il secondo re",
			"caduto il primo se ne sanno due, e si legge cosa dà la seconda (%s)" % tab._back[1].text)
	_check(tab._note.text == "È sul pulsante accanto all'Attacco", "l'unico che si sa è già sul pulsante: non c'è niente da toccare")
	_hud.close_panels()
	await process_frame


## Senza galdr in data/galdr/ la linguetta sarebbe vuota: se ne prestano tre, solo in memoria.
func _lend_songs() -> void:
	if not _progress.all_songs().is_empty():
		return
	for place in [&"place_pine_forest", &"place_barrow_hunter", &"place_dark_wood"]:
		var song: Resource = load("res://game/systems/progress/galdr_data.gd").new()
		song.id = StringName("galdr_%s" % place)
		song.title = "Urlo di prova"
		song.place = place
		_progress._songs.append(song)


func _card_of(tab: Node, id: StringName) -> Node:
	for card in tab._cards:
		if card._song.id == id:
			return card
	return null


func _king() -> void:
	_progress._load({"level": 8})
	var panel: Node = _hud.get_node("%GiftPanel")
	var wolf: Node3D = load("res://game/world/enemies/wolf.tscn").instantiate()
	_main.map.add_child(wolf)
	wolf.global_position = _player.global_position + Vector3(6.0, 0.0, 0.0)
	_player.health.invulnerable = true
	await _wait(1.5)
	_check(not wolf.unaware(), "un lupo che ha visto il PG è vicino")
	_progress.beat_king(&"enemy_king_hunter")
	await _wait(4.5)
	_check(not panel.visible, "finché c'è lui il pannello aspetta")
	var announcer: Control = _hud.get_node("%Announcer")
	while announcer.is_busy():
		await process_frame
	load("res://game/systems/events/game_events.gd").announced.emit("Una parola torna alla tua voce", "")
	wolf.queue_free()
	await _wait(1.2)
	_check(panel.visible and panel._cards.size() == 3, "tornata la calma si apre: tre forze")
	_check(not announcer.visible, "l'annuncio che era fuori non resta disegnato sopra la scelta")
	_check(panel.get_node("%Take").disabled, "senza scegliere non si prende niente")
	await _wait(3.0)
	_hud.close_panels()
	await process_frame
	await process_frame
	_check(announcer.visible and announcer.modulate.a > 0.0, "chiuso il pannello riprende da dov'era")
	_check(_progress.king_waiting() == &"enemy_king_hunter", "chiuso senza scegliere: la scelta aspetta")
	_hud.open_panel(&"HeroPanel")
	await process_frame
	await process_frame
	_panel.get_node("%GiftsButton").pressed.emit()
	_panel.get_node("%Gifts")._cards[0]._choose.pressed.emit()
	await process_frame
	_check(panel.visible and not _panel.visible, "dalla schermata Eroe si torna a scegliere")
	panel._cards[1].pressed.emit()
	panel.get_node("%Take").pressed.emit()
	await process_frame
	_check(_progress.gifts == ([&"gift_hunter_2"] as Array[StringName]) and not panel.visible, "presa la seconda, il pannello si chiude")
	_check(is_equal_approx(_player.stats.value(5), 0.05), "e vale: +5% di passo")
	_progress.take_gift(_progress.gifts_of(&"enemy_king_hunter")[0])
	_check(_progress.gifts.size() == 1, "una forza sola finché non cade di nuovo")
	await _king_again(panel)
	_player.health.invulnerable = false


## Le altre due forze: due bracieri, poi tre; meno non basta, e il conto resta nel salvataggio.
func _king_again(panel: Node) -> void:
	var king := &"enemy_king_hunter"
	var card: Node = _panel.get_node("%Gifts")._cards[0]
	_check(_progress.trials_for_next(king) == 2, "per la seconda servono due bracieri")
	_progress.beat_king(king, 1)
	_check(_progress.king_waiting() == &"", "con uno solo niente")
	_progress.beat_king(king, 2)
	_check(_progress.king_waiting() == king and _progress.kings.size() == 1, "con due un'altra forza, e il re conta una volta sola")
	await _wait(4.0)
	_check(panel.visible and panel._cards.size() == 2, "il pannello si riapre con le due che restano (%d)" % panel._cards.size())
	panel._cards[0].pressed.emit()
	panel.get_node("%Take").pressed.emit()
	await process_frame
	_check(_progress.gifts.size() == 2 and not panel.visible, "presa anche quella")
	_progress.beat_king(king, 2)
	_check(_progress.king_waiting() == &"" and _progress.trials_for_next(king) == 3, "due bracieri ancora non bastano più: ne servono tre")
	card.refresh()
	_check(card._text.text.contains("tre bracieri") and not card._choose.visible, "lo dice il riquadro del re: %s" % card._text.text)
	var kept: Dictionary = JSON.parse_string(JSON.stringify(_progress._save()))
	_progress._load(kept)
	_check(_progress.gifts_earned(king) == 2, "riletto dal salvataggio resta così")
	_progress.beat_king(king, 3)
	_hud.open_panel(&"GiftPanel")
	await process_frame
	_check(panel._cards.size() == 1 and not panel.get_node("%Take").disabled, "l'ultima è già scelta")
	panel.get_node("%Take").pressed.emit()
	await process_frame
	_check(_progress.gifts.size() == 3 and _progress.trials_for_next(king) == 0, "con tre bracieri le ha cedute tutte")
	_progress._load({"level": 8, "kings": ["enemy_king_smith"]})
	_progress.beat_king(&"enemy_king_smith", 3)
	_check(_progress.gifts_earned(&"enemy_king_smith") == 3, "tre bracieri subito valgono anche per i due")


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _check(ok: bool, what: String) -> void:
	print(("  ok  " if ok else "  NO  ") + what)
	if not ok:
		_errors += 1
