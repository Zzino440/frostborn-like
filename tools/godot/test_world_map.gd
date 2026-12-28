extends SceneTree
## Prova headless della mappa del mondo (docs/dungeon.md → «Sulla mappa»): i quattro tumuli stanno sul plastico, il segnalino dice i
## sigilli, la modale apre la porta spendendoli una volta sola, le prove si accendono a re caduto, la terra nuova si mostra una volta.
## Le strade seguono i sentieri dipinti fra ogni coppia di luoghi, la nebbia sta sulle terre chiuse e si alza da quelle aperte.
## Quello che manca a ciò che si è segnato: anello sulle risorse, segno sui luoghi. Le richieste dei corvi sul luogo dove si fanno.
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
	_roads(map)
	_check(_foggy(map) == ["Bosco cupo", "Foresta morta", "Gola delle rocce", "Picchi di ferro"], "nebbia sulle quattro terre chiuse: %s" % [_foggy(map)])
	for id: String in BARROWS:
		var spot = _spot(map, id)
		var badge = map._badges[spot] if spot else null
		var parts: Array = spot.get_node("Model").get_children().map(func(part: Node) -> String: return part.name) if spot else []
		_check(badge != null and spot.get_node("Model").scene_file_path.contains(id) and spot.door != Vector3.ZERO, "%s: sul plastico, col suo tumulo e la sua porta" % id)
		_check(["Stone", "Props", "Air"].all(func(part: String) -> bool: return part in parts and spot.get_node("Model/" + part).get_active_material(0).shader.resource_path.contains("king_")),
				"%s: pietra, arredi e quello che si muove tengono i loro shader" % id)
	var hunter = _spot(map, "hunter")
	_check(map._badges[hunter]._state.text == "0/3", "segnalino: 0/3 sigilli")
	map._select(_spot(map, "nameless"))
	_check(map.get_node("%TravelButton").disabled and "Nessun segno" in map.get_node("%SelInfo").text, "il quarto c'è da subito, senza nome e chiuso")
	map._select(_spot(map, "smith"))
	_check(map.get_node("%TravelButton").disabled and "Vemund" in map.get_node("%SelInfo").text, "un tumulo ancora tenuto dice quale re lo apre")
	map._select(hunter)
	_check(not map.get_node("%TravelButton").disabled, "al primo tumulo si va da subito")
	await _close(map)

	await _wanted_marks()
	await _raven_marks()
	await _swift_feet()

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

	await _last_doors()
	for i in 3:
		_progress.add_seal(2)
	map = await _open("place_base", 40)
	var said: Array[String] = []                 # le righe sotto il titolo, man mano che passano
	for i in 100:
		await create_timer(0.1).timeout
		for line in map.get_node("UI/Root").get_children():
			if line is Label and line.text.contains(" · ") and not line.text in said:
				said.append(line.text)
	_check(said.size() == 3 and said.has("Bosco cupo · La strada è aperta") and said.has("Tumulo del Fabbro · Hai i sigilli: la porta si apre"),
			"le terre appena aperte si mostrano, e il tumulo di cui si hanno i sigilli: %s" % " / ".join(said))
	_check(_foggy(map) == ["Foresta morta", "Picchi di ferro"], "e la nebbia si alza da loro: resta su %s" % [_foggy(map)])
	await _close(map)
	map = await _open("place_base", 40)
	await create_timer(1.5).timeout
	_check(not map.get_node("UI/Root").get_children().any(func(line: Node) -> bool: return line is Label and line.text.contains(" · ")), "la volta dopo no")
	await _close(map)
	print("WORLD MAP ok" if _bad == 0 else "WORLD MAP NO: %d" % _bad)
	quit(1 if _bad else 0)


## Le ultime due porte dicono cosa manca: il sigillo di una terra, il focolare.
func _last_doors() -> void:
	var saved: Dictionary = JSON.parse_string(JSON.stringify(_progress._save()))
	var hearth = root.get_node("Hearth")
	var level: int = hearth.level
	var kings: Array = _progress.KINGS.map(func(id: StringName) -> String: return String(id))
	_progress._load({"level": 22, "kings": kings.slice(0, 2), "seals": {"3": 3}, "firsts": ["seal:place_dead_forest"]})
	var map = await _open("place_barrow_frost", 88)
	map._open_modal()
	_check(map._badges[_spot(map, "frost")]._state.text == "2/3" and map.get_node("%Enter").disabled and "dai Picchi di ferro" in map.get_node("%SealsNote").text,
			"Tumulo del Gelo, tre sigilli dalla stessa terra: 2/3 e «%s»" % map.get_node("%SealsNote").text)
	await _close(map)
	_progress._load({"level": 25, "kings": kings.slice(0, 3), "seals": {"3": 3}, "firsts": ["seal:place_dead_forest", "open:place_barrow_frost"]})
	hearth.level = 5
	map = await _open("place_barrow_nameless", 88)
	map._open_modal()
	_check(map._badges[_spot(map, "nameless")]._state.text == "5/6" and map.get_node("%Enter").disabled and "gradino 6" in map.get_node("%SealsNote").text,
			"porta senza nome, coi sigilli e il focolare 5: segnalino 5/6 e «%s»" % map.get_node("%SealsNote").text)
	await _close(map)
	hearth.level = 6
	map = await _open("place_barrow_nameless", 88)
	map._open_modal()
	_check(map._badges[_spot(map, "nameless")]._state.text == "3/3" and map.get_node("%Enter").text == "Apri ed entra", "col focolare 6 si apre")
	await _close(map)
	hearth.level = level
	_progress._load(saved)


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
	var gives: int = load("res://data/places/place_dark_wood.tres").resources.size()
	_check(map.get_node("%SelResources").visible and map.get_node("%SelResources").get_child_count() == gives, "anche di una terra chiusa si vede cosa dà")
	map._select(_spot(map, "smith"))
	_check(not map.get_node("%SelResources").visible, "di un tumulo chiuso no")
	await _close(map)
	map = await _open("place_stone_field", 1)
	map._open_modal()
	_check(_ringed(map.get_node("%Resources")).has(ore), "finestra d'arrivo: lo stesso anello")
	_check("rottami" in map.get_node("%Chests").text, "e cosa c'è nei bauli: %s" % map.get_node("%Chests").text)
	var icon: Control = map.get_node("%Resources").find_children("*", "TextureRect", true, false).filter(func(i) -> bool: return i.has_meta(&"item") and i.get_meta(&"item") == ore)[0]
	var sheet: Control = load("res://game/ui/inventory/item_slot.gd").sheet()
	for i in 3:                                   # la finestra si dispone
		await process_frame
	for down: bool in [true, false]:
		var press := InputEventMouseButton.new()
		press.button_index = MOUSE_BUTTON_LEFT
		press.position = icon.get_global_rect().get_center()
		press.pressed = down
		root.push_input(press, true)
		await process_frame
		_check(sheet.visible == down, "icona del ferro: %s" % ("premuta, si legge dove si trova" if down else "lasciata, la scheda si chiude"))
	await _close(map)

	var plank = load("res://data/items/resources/res_plank_base.tres")
	var pin = load("res://game/systems/crafting/recipe_data.gd").new()
	pin.result = plank
	pin.ingredients.assign({plank: 2})
	saga.pin(pin)
	map = await _open("place_base", 1)
	_check(map._wanted == [load("res://data/items/resources/res_wood_base.tres")] and _marked(map) == [&"place_pine_forest"],
			"mancano le assi: si cerca il legno, nel Bosco di pini (%s)" % [_marked(map)])
	await _close(map)
	pin.ingredients.clear()
	saga.pin(pin)
	map = await _open("place_base", 1)
	_check(_marked(map).is_empty(), "non manca niente: nessun segno")
	await _close(map)
	saga.pin(null)
	saga.done.clear()


## I corvi: quante richieste si fanno in ogni luogo, e quali.
func _raven_marks() -> void:
	var ravens = root.get_node("Saga").ravens
	var map = await _open("place_base", 1)
	_check(_asked_of(map).is_empty(), "senza richieste nessun corvo")
	await _close(map)
	ravens._load({"active": ["req_iron_ore", "req_wolves", "req_wood_pile"], "base": {}})
	map = await _open("place_base", 1)
	_check(_asked_of(map) == {&"place_pine_forest": "2", &"place_stone_field": "1"}, "due nel bosco (lupi e legna), una alla Pietraia (%s)" % [_asked_of(map)])
	map._select(_place(map, &"place_stone_field"))
	_check(_lines(map.get_node("%SelRavens")) == ["Ferro da beccare 0/6"], "la scheda dice quale: %s" % [_lines(map.get_node("%SelRavens"))])
	map._select(_place(map, &"place_dark_wood"))
	_check(not map.get_node("%SelRavens").visible, "dove non ce ne sono, niente")
	await _close(map)
	ravens._load({"active": ["req_planks", "req_stone_orange"], "base": {}})
	map = await _open("place_pine_forest", 1)
	_check(_asked_of(map) == {&"place_pine_forest": "1"}, "le assi si fanno a casa, la pietra è nella prima terra che ne ha una (%s)" % [_asked_of(map)])
	map._open_modal()
	_check(_lines(map.get_node("%Ravens")) == ["La mano di Ásta"], "anche nella finestra d'arrivo: %s" % [_lines(map.get_node("%Ravens"))])
	await _close(map)
	ravens._load({})


## Da ogni luogo a ogni altro: la strada parte e arriva accanto ai modellini, senza salti, e sta tutta sul plastico.
func _roads(map) -> void:
	var bad: Array[String] = []
	var spots: Array = map.get_node("Places").get_children()
	for from in spots:
		for to in spots:
			if from == to:
				continue
			var road = map._route_curve(from, to)
			var points: PackedVector3Array = road.get_baked_points()
			var jump := 0.0
			for i in range(1, road.point_count):
				jump = maxf(jump, road.get_point_position(i).distance_to(road.get_point_position(i - 1)))
			var ends := maxf(Vector2(points[0].x - from.position.x, points[0].z - from.position.z).length(),
					Vector2(points[-1].x - to.position.x, points[-1].z - to.position.z).length())
			if ends > 3.2 or jump > 6.0:
				bad.append("%s → %s (capi a %.1f m, salto di %.1f m)" % [from.name, to.name, ends, jump])
	_check(bad.is_empty(), "le %d strade seguono i sentieri: %s" % [spots.size() * (spots.size() - 1), bad])


## Le terre ancora coperte dalla nebbia fitta, in ordine alfabetico.
func _foggy(map) -> Array:
	var out := []
	var mists: Dictionary = map.get_node("Diorama")._mists
	for spot in mists:
		if mists[spot].get_instance_shader_parameter(&"cover") > 0.9:
			out.append(spot.place.title)
	out.sort()
	return out


## L'oro dei luoghi visti: si viaggia in metà tempo.
func _swift_feet() -> void:
	var feats = root.get_node("Saga").feats
	var map = await _open("place_base", 1)
	var path = map._route_curve(_place(map, &"place_base"), _place(map, &"place_pine_forest"))
	var seconds: float = map._duration(path)
	feats._reached[&"feat_places"] = 3
	_check(is_equal_approx(map._duration(path), seconds * 0.5), "con l'oro dei luoghi: %.1f s invece di %.1f" % [map._duration(path), seconds])
	feats._reached.clear()
	await _close(map)


## Luogo → il numero accanto al corvo del segnalino.
func _asked_of(map) -> Dictionary:
	var out := {}
	for spot in map.get_node("Places").get_children():
		var mark = map._badges[spot].find_child("Ravens", true, false)
		if mark:
			out[spot.place.id] = _lines(mark)[0]
	return out


func _lines(box: Node) -> Array:
	return box.find_children("*", "Label", true, false).map(func(label) -> String: return label.text)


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
