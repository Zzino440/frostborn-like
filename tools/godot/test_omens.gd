extends SceneTree
## Prova headless dei presagi (docs/progression.md → «I presagi»): cominciano dal secondo gradino del focolare, cadono finita una
## giornata su una terra aperta e già imparata, mai su quella da cui si esce, mai lo stesso di fila; restano finché non ci si va,
## tre giornate al massimo; uno alla volta con due terre, due con di più. Ognuno cambia davvero la sua terra, in più e in meno, e
## resta dentro i limiti (nessun nemico oltre il doppio, un tipo non sparisce). Gelo, cielo, branco, bauli e sacchi in gioco.
## Salvataggio e mappa del mondo. Più funghi di quanti ne stiano sotto gli alberi: la mappa si apre lo stesso.
## timeout 170 Godot_Game_Engine_4.7.2_console.exe --headless --path . --fixed-fps 60 --script tools/godot/test_omens.gd
## Esce con 0 se tutto passa (riga finale `OMENS ok`), 1 altrimenti.

const PLACE := "res://data/places/place_%s.tres"
const LANDS := ["pine_forest", "stone_field", "dark_wood", "rock_gorge", "dead_forest", "iron_peaks"]

var _fails := 0
var _main: Node
var _player: CharacterBody3D
var _saga: Node
var _seasons: Node
var _omens: Node
var _progress: Node
var _hearth: Node
var _events: GDScript
var _notices: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var save_game: Node = root.get_node("SaveGame")
	save_game.path = "user://test_omens/character.json"
	save_game.enabled = false
	_saga = root.get_node("Saga")
	_seasons = root.get_node("Seasons")
	_omens = _seasons.omens
	_progress = root.get_node("Progress")
	_hearth = root.get_node("Hearth")
	_events = load("res://game/systems/events/game_events.gd")
	_events.announced.connect(func(title: String, text: String) -> void: _notices.append(title + " | " + text))
	change_scene_to_file("res://game/main/main.tscn")
	while current_scene == null:
		await process_frame
	_main = current_scene
	_player = _main.get_node("Player")
	while _player.process_mode == Node.PROCESS_MODE_DISABLED:
		await process_frame

	# 1. Quando cadono
	_check(_omens.all().size() == 7, "sette presagi")
	_hearth.level = 1
	_saga.tallies["place:place_pine_forest"] = 9
	_days(6)
	_check(_omens._active.is_empty(), "al primo gradino niente")
	_hearth.level = 2
	_saga.tallies["place:place_pine_forest"] = 1
	_omens._here = &"place_base"
	_days(4)
	_check(_omens._active.is_empty(), "e nemmeno su una terra che si sta imparando")
	_saga.tallies["place:place_pine_forest"] = 5
	_omens._here = &"place_pine_forest"
	_days(4)
	_check(_omens._active.is_empty(), "mai su quella da cui si esce")
	_omens._here = &"place_base"
	_days(1)
	_check(_omens._active.keys() == [&"place_pine_forest"], "il primo è sicuro")
	var most := 0
	var last: StringName = _omens._last
	var twice := false
	var wrong := false
	var fell := 0
	_saga.tallies["place:place_stone_field"] = 5
	for i in 200:
		_days(1)
		most = maxi(most, _omens._active.size())
		if _omens._last != last:
			fell += 1
		for land: StringName in _omens._active:
			var state: Dictionary = _omens._active[land]
			if state.left == 3:                      # caduto oggi
				twice = twice or (state.id == last)
				wrong = wrong or not _omens.can_fall(_omens.at(load("res://data/places/%s.tres" % land)), load("res://data/places/%s.tres" % land))
				last = state.id
	_check(most == 1 and not twice and not wrong and fell > 30, "con due terre uno alla volta, mai lo stesso di fila (%d in 200 giornate)" % fell)
	_progress.kings.assign([&"enemy_king_hunter"])
	for id: String in ["dark_wood", "rock_gorge"]:
		_saga.tallies["place:place_" + id] = 3
	most = 0
	for i in 60:
		_days(1)
		most = maxi(most, _omens._active.size())
	_check(most == 2, "con quattro terre anche due insieme")

	# 2. Resta finché non ci si va, tre giornate al massimo
	_hearth.level = 1                              # non ne cadono altri: si guardano questi
	_omens._active.clear()
	_fall("lost_caravan", "stone_field")
	_days(2)
	_check(_omens.at(_place("stone_field")) != null, "dopo due giornate c'è ancora")
	_days(1)
	_check(_omens.at(_place("stone_field")) == null, "dopo tre è passato")
	_fall("lost_caravan", "stone_field")
	_notices.clear()
	_go("stone_field")
	_check(_notices.any(func(n: String) -> bool: return n.begins_with("La carovana perduta")), "entrando lo si legge: %s" % [_notices])
	_check(_props().sacks.x >= 3 and _props().guarded_chance == 1.0 and _enemies().all(func(e: Node) -> bool: return e.might > 1.1), "sacchi, baule sorvegliato, nemici più forti")
	_days(1)
	_check(_omens.at(_place("stone_field")) == null, "visto, con la giornata finisce")

	# 3. Ognuno cambia la sua terra, e resta dentro i limiti
	var dress: GDScript = load("res://game/systems/seasons/omens.gd")
	for omen: Resource in _omens.all():
		for id: String in LANDS:
			var land := _place(id)
			if not _omens.can_fall(omen, land):
				continue
			var props: Node = land.map_scene.instantiate().get_node(^"Props")
			var was := _sizes(props)
			dress.dress(props, omen)
			var now := _sizes(props)
			var changed: bool = was != now or omen.cold > 0.0
			var fine := true
			for key: String in now:
				if key.begins_with("foe:"):
					fine = fine and now[key] <= was[key] * 2.0 + 0.01 and now[key] > 0.0
			_check(changed and fine, "%s su %s: %s" % [omen.title, land.title, _diff(was, now)])
			props.get_parent().free()

	# 4. Il gelo
	_fall("deep_frost", "stone_field")
	var field := _place("stone_field")
	_check(_seasons.snow_at(field) > 0.5 and _seasons.frost_at(field) > 0.0 and not _seasons.is_winter(), "il gelo è sceso: neve %.2f, d'estate" % _seasons.snow_at(field))
	_check(_seasons.atmosphere_at(field).resource_path.get_file().get_basename() in ["snowfall", "blizzard"] or "snow" in _seasons.atmosphere_at(field).resource_path or _seasons.SNOWY_SKIES.has(StringName(_seasons.atmosphere_at(field).resource_path.get_file().get_basename())), "e il cielo è da neve")
	_saga.tallies["place:place_stone_field"] = 9
	_go("stone_field")
	_check(_main.map.has_node("Cold") and not _main.map.has_node("Hunt"), "il freddo morde, il branco non caccia")
	_check(_main.map.get_node("Props/Landmarks").get_children().any(func(n: Node) -> bool: return "find_fire" in n.scene_file_path), "e il vecchio fuoco c'è")
	for enemy in _enemies():
		enemy.free()
	await _frames(720)                             # prima passa lo scudo d'ingresso
	_check(_player.health.frost > 0.0, "senza vestiti caldi si gela (%.2f)" % _player.health.frost)
	_days(1)
	_go("stone_field")
	_check(not _main.map.has_node("Cold") and _main.map.has_node("Hunt") and _seasons.snow_at(field) == 0.0, "la visita dopo è come sempre")

	# 5. Luna, frana, fuochi
	var plain: float = _main.map.get_node("Hunt").seconds()
	_go("base")
	_fall("landslide", "stone_field")
	_go("stone_field")
	_check(is_equal_approx(_main.map.get_node("Hunt").seconds(), plain * 0.7), "la frana: il branco dopo %d s invece di %d" % [_main.map.get_node("Hunt").seconds(), plain])
	_days(1)
	_go("base")
	_fall("grave_fires", "stone_field")
	_check(_seasons.atmosphere_at(field).resource_path.ends_with("night.tres"), "fuochi sui tumuli: di notte")
	_go("stone_field")
	_check(root.find_children("*", "StaticBody3D", true, false).filter(func(n: Node) -> bool: return n.get(&"kind") == 2).size() == 1, "col baule nascosto")

	# 6. Salvataggio e mappa del mondo
	_go("base")
	_omens._active.clear()
	_fall("wolf_moon", "dark_wood")
	var saved: Dictionary = JSON.parse_string(JSON.stringify({"active": _omens._active, "last": _omens._last}))
	_omens._load({})
	_check(_omens.at(_place("dark_wood")) == null, "vuoto")
	_omens._load(saved)
	_check(_omens.at(_place("dark_wood")).title == "Luna dei lupi" and _omens._last == &"wolf_moon", "chiudendo il gioco resta")
	var map: Node = load("res://game/world/world_map/world_map.tscn").instantiate()
	map.current = load(PLACE % "base")
	for id: String in ["dark_wood", "rock_gorge", "barrow_smith"]:      # le terre nuove parlano per prime
		_progress.firsts["shown:place_" + id] = true
	root.add_child(map)
	await process_frame
	await process_frame
	var badges := map.find_children("Omen", "PanelContainer", true, false)
	_check(badges.size() == 1, "un segno sul suo segnalino")
	_check(root.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return "Luna dei lupi" in l.text) and not _omens.tell(_place("dark_wood")), "e una riga la prima volta che si vede")
	for spot: Node in map.get_node("Places").get_children():
		if spot.place.id == &"place_dark_wood":
			map._select(spot)
	_check(map.get_node("%SelRavens").visible and map.get_node("%SelRavens").find_children("*", "Label", true, false).any(func(l: Label) -> bool: return "lupi il doppio" in l.text), "la scheda dice cosa cambia")
	map.free()

	# 7. Stagione piena nel Bosco cupo: quelli che non trovano un albero libero non crescono, e il caricamento finisce
	load("res://game/world/zones/zone_rules.gd").add(_more_mushrooms)
	_omens._active.clear()
	_fall("full_season", "dark_wood")
	_go("dark_wood")
	var trunks := _props().get_node(^"Trees").get_children()
	var grown := _props().get_node(^"Pickups").get_children().filter(func(n: Node) -> bool: return "mushroom" in n.scene_file_path)
	_check(grown.size() >= trunks.size() * 0.8 and grown.size() <= trunks.size() * 2, "stagione piena: %d gruppi di funghi su %d alberi" % [grown.size(), trunks.size()])
	print("OMENS ok" if _fails == 0 else "OMENS %d errori" % _fails)
	quit(0 if _fails == 0 else 1)


func _more_mushrooms(props: Node, _where: Resource) -> void:
	props.extra_pickup_counts.assign(props.extra_pickup_counts.map(func(count: Vector2i) -> Vector2i: return count * 5))


func _place(id: String) -> Resource:
	return load(PLACE % id)


func _fall(omen: String, land: String) -> void:
	_omens.fall(_omens.all().filter(func(o: Resource) -> bool: return o.id == StringName(omen))[0], _place(land))


func _days(count: int) -> void:
	for i in count:
		_seasons.day_passed.emit(_seasons.days)


func _props() -> Node:
	return _main.map.get_node(^"Props")


func _enemies() -> Array[Node]:
	return _props().get_node(^"Enemies").get_children()


## Quello che una zona dispone, per confrontarla prima e dopo.
func _sizes(props: Node) -> Dictionary:
	var out := {rami = (1.0 - props.stone_share) * props.pickups, sassi = props.stone_share * props.pickups, alberi = props.tree_max, sacchi = props.sacks.x + props.sacks.y,
			sorvegliato = props.guarded_chance, nascosto = props.good_chance, forza = props.enemy_might}
	var ores := 0.0
	for count: Vector2i in props.ore_counts:
		ores += (count.x + count.y) * 0.5
	out.minerale = ores if ores else (props.ore_min + props.ore_max) * 0.5
	var plants := 0.0
	for count: Vector2i in props.extra_pickup_counts:
		plants += (count.x + count.y) * 0.5
	out.piante = plants
	for i in props.enemies.size():
		var name: String = props.enemies[i].resource_path.get_file().get_basename()
		out["foe:" + name] = (props.enemy_counts[i].x + props.enemy_counts[i].y) * 0.5
	return out


func _diff(was: Dictionary, now: Dictionary) -> String:
	var out := PackedStringArray()
	for key: String in now:
		if not is_equal_approx(was[key], now[key]):
			out.append("%s %.1f→%.1f" % [key.trim_prefix("foe:"), was[key], now[key]])
	return ", ".join(out)


func _go(id: String) -> void:
	var where := _place(id)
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
