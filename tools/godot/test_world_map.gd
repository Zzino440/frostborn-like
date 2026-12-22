extends SceneTree
## Prova headless della mappa del mondo (docs/dungeon.md → «Sulla mappa»): i quattro tumuli stanno sul plastico, il segnalino dice i
## sigilli, la modale apre la porta spendendoli una volta sola, le prove si accendono a re caduto, la terra nuova si mostra una volta.
## Quello che manca a ciò che si è segnato: anello sulle risorse, segno sui luoghi.
## Uso: timeout 60 godot --headless --path . --script tools/godot/test_world_map.gd

const BARROWS := ["hunter", "smith", "frost", "nameless"]

var _bad := 0
var _progress
var _entered := []


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print("ok   " if ok else "NO   ", what)
	if not ok:
		_bad += 1


func _run() -> void:
	var save = root.get_node("SaveGame")
	save.path = "user://test_world_map/character.json"
	save.enabled = false
	_progress = root.get_node("Progress")
	var barrows = load("res://game/world/barrow/barrow_log.gd")
	var trials = load("res://game/world/barrow/barrow_trials.gd")
	barrows.ensure()

	var map = await _open("place_base", 1)
	for id: String in BARROWS:
		var spot = _spot(map, id)
		var badge = map._badges[spot] if spot else null
		_check(badge != null and spot.find_children("Door", "MeshInstance3D", true, false).size() == 1, "%s: sul plastico, con la sua porta" % id)
	var hunter = _spot(map, "hunter")
	_check(map._badges[hunter]._soon.text == "Sigilli 0/3", "segnalino: Sigilli 0/3")
	map._select(_spot(map, "nameless"))
	_check(map.get_node("%TravelButton").disabled and "Nessun segno" in map.get_node("%SelInfo").text, "il quarto c'è da subito, senza nome e chiuso")
	map._select(_spot(map, "smith"))
	_check(map.get_node("%TravelButton").disabled and "Vemund" in map.get_node("%SelInfo").text, "un tumulo ancora tenuto dice quale re lo apre")
	map._select(hunter)
	_check(not map.get_node("%TravelButton").disabled, "al primo tumulo si va da subito")
	await _close(map)

	await _wanted_marks()

	for at: Array in [["place_barrow_hunter", false], ["place_pine_forest", true]]:
		var again = load("res://game/world/world_map/world_map.tscn").instantiate()
		again.current = load("res://data/places/%s.tres" % at[0])
		again.resumed = true
		root.add_child(again)
		await process_frame
		_check(again.get_node("%Modal").visible and again.get_node("%Back").visible == at[1], "ripartendo da %s: «Torna» %s" % [at[0], "c'è" if at[1] else "no, sarebbe una discesa senza sigilli"])
		await _close(again)

	map = await _open("place_barrow_hunter", 1)
	map._open_modal()
	var enter = map.get_node("%Enter")
	_check(enter.disabled and enter.text == "Porta chiusa", "senza sigilli la porta resta chiusa")
	for i in 4:
		_progress.add_seal(hunter_data().difficulty)
	map._open_modal()
	_check(not enter.disabled and enter.text == "Apri ed entra", "con tre sigilli: «Apri ed entra»")
	_check(not map.get_node("%Trials").visible, "niente prove finché il re è in piedi")
	enter.pressed.emit()
	_check(_entered.size() == 1 and _progress.seals_of(hunter_data().difficulty) == 1, "si entra e se ne spendono tre")
	map._open_modal()
	enter.pressed.emit()
	_check(_entered.size() == 2 and _progress.seals_of(hunter_data().difficulty) == 1, "a porta aperta si rientra gratis")
	await _close(map)

	barrows.close_door(&"place_barrow_hunter")
	_progress.beat_king(hunter_data().king)
	map = await _open("place_barrow_hunter", 40)
	map._open_modal()
	_check(map.get_node("%Trials").visible and map.get_node("%Enter").text == "Apri ed entra", "re caduto: un sigillo solo e le prove")
	var braziers: Array = map.get_node("%Braziers").get_children()
	for button in braziers:
		button.button_pressed = true
	_check(trials.lit.size() == 3 and braziers.filter(func(b) -> bool: return b.button_pressed).size() == 3, "al massimo tre bracieri accesi")
	map._open_modal()
	_check(trials.lit.is_empty(), "riaprendo la modale i bracieri sono spenti")
	await _close(map)

	map = await _open("place_base", 40)
	await create_timer(2.5).timeout
	var shown := 0
	for spot in map.get_node("Places").get_children():
		if spot.place.kings_needed == 1 and _progress.firsts.has("shown:" + spot.place.id):
			shown += 1
	_check(shown >= 1, "le terre appena aperte si mostrano (%d)" % shown)
	await _close(map)
	print("WORLD MAP ok" if _bad == 0 else "WORLD MAP NO: %d" % _bad)
	quit(1 if _bad else 0)


## Quello che manca alla ricetta segnata: anello azzurro sull'icona e segno sui luoghi dove si trova.
func _wanted_marks() -> void:
	var saga = root.get_node("Saga")
	saga.done.assign(saga.objectives().map(func(o) -> StringName: return o.id))   # storia finita: conta solo «Segna»
	saga.pin(null)
	var map = await _open("place_base", 1)
	_check(_marked(map).is_empty() and map._wanted.is_empty(), "niente di segnato: nessun segno")
	await _close(map)

	saga.pin(load("res://data/recipes/recipe_res_ingot_iron_base.tres"))
	map = await _open("place_base", 1)
	_check(&"place_stone_field" in _marked(map), "manca il ferro: segnata la Pietraia (%s)" % [_marked(map)])
	map._select(_place(map, &"place_stone_field"))
	var ore = load("res://data/items/resources/res_ore_iron_base.tres")
	_check(_ringed(map.get_node("%SelResources")).has(ore), "scheda: anello sul minerale di ferro")
	map._select(_place(map, &"place_dark_wood"))
	_check(map.get_node("%SelResources").visible and map.get_node("%SelResources").get_child_count() == 6, "anche di una terra chiusa si vede cosa dà")
	map._select(_spot(map, "smith"))
	_check(not map.get_node("%SelResources").visible, "di un tumulo chiuso no")
	await _close(map)
	map = await _open("place_stone_field", 1)
	map._open_modal()
	_check(_ringed(map.get_node("%Resources")).has(ore), "finestra d'arrivo: lo stesso anello")
	await _close(map)

	var plank = load("res://data/items/resources/res_plank_base.tres")
	var pin = load("res://game/systems/crafting/recipe_data.gd").new()
	pin.result = plank
	pin.ingredients.assign({plank: 2})
	saga.pin(pin)
	map = await _open("place_base", 1)
	_check(map._wanted == [load("res://data/items/resources/res_wood_base.tres")] and _marked(map).front() == &"place_pine_forest" and _marked(map).size() <= 2,
			"mancano le assi: si cerca il legno, prima il Bosco di pini (%s)" % [_marked(map)])
	await _close(map)
	pin.ingredients.clear()
	saga.pin(pin)
	map = await _open("place_base", 1)
	_check(_marked(map).is_empty(), "non manca niente: nessun segno")
	await _close(map)
	saga.pin(null)
	saga.done.clear()


func _marked(map) -> Array:
	return map._badges.keys().filter(func(p) -> bool: return map._badges[p].find_child("Wanted", true, false) != null).map(func(p) -> StringName: return p.place.id)


func _ringed(row: Node) -> Array:
	return row.find_children("*", "TextureRect", true, false).filter(func(icon) -> bool: return icon.has_node("Wanted")).map(func(icon) -> Resource: return icon.get_meta(&"item"))


func _place(map, id: StringName):
	for spot in map.get_node("Places").get_children():
		if spot.place.id == id:
			return spot
	return null


func hunter_data():
	return load("res://data/places/place_barrow_hunter.tres")


func _open(at: String, power: int):
	var map = load("res://game/world/world_map/world_map.tscn").instantiate()
	map.current = load("res://data/places/%s.tres" % at)
	map.power = power
	map.place_entered.connect(func(place) -> void: _entered.append(place))
	root.add_child(map)
	await process_frame
	return map


func _close(map) -> void:
	map.queue_free()
	await process_frame


func _spot(map, id: String):
	for spot in map.get_node("Places").get_children():
		if spot.place.id == StringName("place_barrow_" + id):
			return spot
	return null
