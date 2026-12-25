extends SceneTree
## Prova headless delle terre conosciute (docs/progression.md → «Le terre conosciute»): in ognuna delle sei terre il luogo unico c'è
## ed è un nodo che si trova camminando; ogni tacca si prende facendo quella cosa lì (e non altrove), una volta sola, con la sua
## Fama; a quattro il branco lascia un minuto in più, a otto due, un vecchio fuoco è già acceso e arriva lo stendardo. Chi muore
## durante la caccia non prende la notte del branco. Una partita di prima si ritrova quello che aveva già fatto. Salvataggio e
## mappa del mondo.
## timeout 170 Godot_Game_Engine_4.7.2_console.exe --headless --path . --fixed-fps 60 --script tools/godot/test_notches.gd
## Esce con 0 se tutto passa (riga finale `NOTCHES ok`), 1 altrimenti.

const LANDS := ["pine_forest", "stone_field", "dark_wood", "rock_gorge", "dead_forest", "iron_peaks"]
const PLACE := "res://data/places/place_%s.tres"
const GOOD := 2                  ## ChestLoot.Kind: qui i nomi di chi usa gli autoload non ci sono ancora

var _fails := 0
var _main: Node
var _player: CharacterBody3D
var _saga: Node
var _notches: Node
var _progress: Node
var _events: GDScript
var _notices: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var save_game: Node = root.get_node("SaveGame")
	save_game.path = "user://test_notches/character.json"
	save_game.enabled = false
	_saga = root.get_node("Saga")
	_notches = _saga.notches
	_progress = root.get_node("Progress")
	_events = load("res://game/systems/events/game_events.gd")
	_events.notice.connect(func(_icon: Texture2D, title: String, text: String) -> void: _notices.append(title + " | " + text))
	_events.announced.connect(func(title: String, text: String) -> void: _notices.append(title + " | " + text))
	_events.announced_with.connect(func(title: String, text: String, _icons: Array) -> void: _notices.append(title + " | " + text))
	change_scene_to_file("res://game/main/main.tscn")
	while current_scene == null:
		await process_frame
	_main = current_scene
	_player = _main.get_node("Player")
	while _player.process_mode == Node.PROCESS_MODE_DISABLED:
		await process_frame
	for ring in [1, 2, 3]:
		_progress.firsts["ring:%d" % ring] = true

	# 1. I dati
	_check(_notches.all().size() == 8, "otto tacche")
	for id: String in LANDS:
		var land: Resource = load(PLACE % id)
		var piece: Resource = load("res://data/build/build_banner_%s.tres" % id)
		_check(land.landmark != "" and land.harvest in land.resources and land.harvest_count > 0 and piece.cost.keys() == [_banner(id)] and piece.comfort == 2,
				"%s: %s, %d di %s, %s" % [land.title, land.landmark, land.harvest_count, land.harvest.display_name, _banner(id).display_name])
	for other: String in ["base", "barrow_hunter"]:
		_check(not load(PLACE % other).landmark, "%s non ha tacche" % other)

	# 2. Il luogo unico, in ogni terra
	for id: String in LANDS:
		_saga.tallies["place:place_" + id] = 5
		_go(id)
		var site: Node3D = _notches._site
		if not site:
			_check(false, "%s: il luogo unico non c'è" % id)
			continue
		_player.global_position = site.global_position + Vector3(site.get_meta(&"radius") + 9.0, 0, 0)
		_notches._look_around()
		var far: bool = _has(id, &"landmark")
		_player.global_position = site.global_position + Vector3(site.get_meta(&"radius") + 1.0, 0, 0)
		_notches._look_around()
		_check(not far and _has(id, &"landmark"), "%s: trovato da vicino, non da lontano" % load(PLACE % id).landmark)

	# 3. Le altre, nella Pietraia
	var here: Resource = load(PLACE % "stone_field")
	_go("stone_field")
	var plain: float = _main.map.get_node("Hunt").seconds()
	_go("base")
	_notices.clear()
	var paid: Array[int] = []
	_progress.fame_gained.connect(func(amount: int, reason: String) -> void:
		if reason == here.title:
			paid.append(amount))
	_events.gathered.emit(here.harvest, 500)
	_check(_notches.count(here) == 1, "il ferro preso altrove non conta")
	_go("stone_field")
	_events.gathered.emit(here.harvest, here.harvest_count - 5)
	_events.looted.emit(here.harvest, 4)
	_check(not _has("stone_field", &"harvest") and "%d di %d" % [here.harvest_count - 1, here.harvest_count] in _notches.text(here, _notch(&"harvest")), "manca un pezzo: «%s»" % _notches.text(here, _notch(&"harvest")))
	_events.gathered.emit(here.harvest, 1)
	_check(_has("stone_field", &"harvest") and paid == [_progress.worth(20)], "preso quello che dà: %s di Fama" % [paid])
	_events.gathered.emit(here.harvest, 50)
	_check(paid.size() == 1, "una volta sola")

	_go("base")
	var omens: Node = root.get_node("Seasons").omens
	omens.fall(omens.all().filter(func(o: Resource) -> bool: return o.good_chest)[0], here)     # un baule nascosto di sicuro
	_go("stone_field")
	omens._active.clear()
	var chests: Array = root.find_children("*", "StaticBody3D", true, false).filter(func(n: Node) -> bool: return n.get(&"kind") == GOOD)
	_check(chests.size() == 1, "un baule nascosto")
	load("res://game/systems/inventory/loot_container.gd").of(chests[0]).open()
	_check(_has("stone_field", &"chest"), "aperto il baule nascosto")

	_check(_notches.rank(here) == 0 and _notches.quiet(here) == 0.0, "con tre tacche ancora niente")
	get_first_node_in_group(&"seal_bearer").get_parent().health.damage(1000000.0, _player.global_position)
	await _frames(3)
	_check(_has("stone_field", &"bearer") and _notches.rank(here) == 1 and _said("Terra conosciuta"), "abbattuto chi porta il sigillo: quarta tacca, terra conosciuta")
	_go("base")
	_go("stone_field")
	_check(is_equal_approx(_main.map.get_node("Hunt").seconds(), plain + 60.0), "il branco un minuto dopo (%d s invece di %d)" % [_main.map.get_node("Hunt").seconds(), plain])

	_main.map.get_node("Hunt").hurry(0.0)
	await _frames(20)
	_check(_notches._hunted and not _has("stone_field", &"night"), "il branco è arrivato: conta solo se si esce")
	_events.player_died.emit(here)
	_go("base")
	_check(not _has("stone_field", &"night"), "morti: niente")
	_go("stone_field")
	_main.map.get_node("Hunt").hurry(0.0)
	await _frames(20)
	_go("base")
	_check(_has("stone_field", &"night"), "usciti vivi: la notte del branco")

	var stones: Array = _saga.all_stones().filter(func(s: Resource) -> bool: return s.place == here.id)
	_go("stone_field")
	_saga.read_stone(stones[0])
	var one: bool = _has("stone_field", &"stones")
	for stone: Resource in stones.slice(1):
		_saga.read_stone(stone)
	_check(stones.size() == 2 and not one and _has("stone_field", &"stones"), "le due pietre di Ásta")
	_events.happened.emit(&"crypt", &"dead_sigga")
	_check(_has("stone_field", &"crypt") and _notches.count(here) == 7, "la cripta: sette")
	var had: int = _player.inventory.get_item_count(_banner("stone_field"))
	_notices.clear()
	root.get_node("Hearth").oaths.best[here.id] = 1
	root.get_node("Hearth").oaths.kept.emit(10)
	_check(_has("stone_field", &"oath") and _notches.rank(here) == 2 and _said("Terra tua"), "il giuramento: otto, terra tua")
	_check(_player.inventory.get_item_count(_banner("stone_field")) == had + 1, "e lo stendardo nello zaino")
	_go("base")
	_go("stone_field")
	var fires: Array = _main.map.get_node("Props/Landmarks").get_children().filter(func(n: Node) -> bool: return n.scene_file_path.ends_with("find_fire_lit.tscn"))
	_check(fires.size() == 1 and fires[0].get_node("Fire").is_in_group(&"warm_fires") and fires[0].get_node("MapMarker").icon.always and not fires[0].get_node("Loot").active,
			"un vecchio fuoco già acceso, segnato sulla minimappa")
	_check(is_equal_approx(_main.map.get_node("Hunt").seconds(), plain + 120.0), "il branco due minuti dopo")
	if fires:
		_player.global_position = fires[0].global_position + Vector3(1.6, 0, 0)
		_player.velocity = Vector3.ZERO
		await _frames(240)
		_check(_player.stats.has_buff(&"rested"), "accanto si riposa")

	# 4. Salvataggio
	var saved: Dictionary = JSON.parse_string(JSON.stringify(_notches._save()))
	_notches._load({})
	_check(_notches.count(here) == 0, "vuoto")
	_notches._load(saved)
	_check(_notches.count(here) == 8 and _notches.count(load(PLACE % "dark_wood")) == 1, "chiudendo il gioco resta tutto")

	# 5. La mappa del mondo
	_go("base")
	var map: Node = load("res://game/world/world_map/world_map.tscn").instantiate()
	map.current = here
	map.power = 30
	root.add_child(map)
	await process_frame
	map._open_modal()
	await _frames(2)
	_check(map.get_node("%Notches").visible and map.get_node("%NotchGrid").get_child_count() == 8 and map.get_node("%NotchTitle").text == "Terra tua 8/8", "la finestra: «%s»" % map.get_node("%NotchTitle").text)
	map.get_node("%Modal").hide()
	for spot: Node in map.get_node("Places").get_children():
		if spot.place.id == &"place_dark_wood":
			map._select(spot)
	_check(map.get_node("%SelNotches").visible and map.get_node("%SelNotches").get_child_count() == 8, "la scheda in basso")
	for spot: Node in map.get_node("Places").get_children():
		if spot.place.id == &"place_barrow_hunter":
			map._select(spot)
	_check(not map.get_node("%SelNotches").visible, "un tumulo non ne ha")
	map.free()

	# 6. Una partita di prima: quello che si sa già arriva in una volta, con una riga sola
	_notches._load({})
	for stone: Resource in _saga.all_stones():
		if not stone.id in _saga.stones:
			_saga.stones.append(stone.id)
	_notices.clear()
	_go("base")
	_check(_notches.count(here) == 2 and _notices.filter(func(n: String) -> bool: return "tacche già tue" in n).size() == 1 and _notices.filter(func(n: String) -> bool: return "tacca" in n).is_empty(),
			"una partita di prima: %s" % [_notices])
	print("NOTCHES ok" if _fails == 0 else "NOTCHES %d errori" % _fails)
	quit(0 if _fails == 0 else 1)


func _has(id: String, notch: StringName) -> bool:
	return _notches.has(load(PLACE % id), notch)


func _banner(id: String) -> Resource:
	return load("res://data/items/build/build_banner_%s.tres" % id)


func _notch(id: StringName) -> Resource:
	return _notches.all().filter(func(n: Resource) -> bool: return n.id == id)[0]


func _said(what: String) -> bool:
	return _notices.any(func(n: String) -> bool: return n.begins_with(what))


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
