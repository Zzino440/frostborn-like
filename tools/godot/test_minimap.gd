extends SceneTree
## Prova headless della minimappa (docs/ui.md → «Minimappa»): segnalini di alberi, rocce, giacimenti, raccolti a mano e lupi nella
## base, tutto quello che si usa (stazioni, bauli, gente), mappa grande, lupo che ti ha visto, lupo ucciso = teschio oro, guardato dentro = teschio spento (salvato), svuotato = sparito; albero abbattuto = sparito;
## pianta della casetta letta da BasePlot. In headless non c'è resa: il fondo dall'alto non si controlla qui.
## timeout 180 Godot_Game_Engine_4.7.2_console.exe --headless --path . --fixed-fps 60 --script tools/godot/test_minimap.gd
## Esce con 0 se tutto passa (riga finale `MINIMAP ok`), 1 altrimenti.

const SAVE := "user://test_minimap/character.json"
const GROUP := &"map_markers"   ## MapMarker.GROUP: niente nomi di classe del gioco con --script (si compilano prima degli autoload)
const ICON_RUNESTONE := preload("res://data/map_icons/map_icon_runestone.tres")
const ICON_ROCK := preload("res://data/map_icons/map_icon_rock.tres")
const ICON_IRON := preload("res://data/map_icons/map_icon_iron.tres")
const ICON_COPPER := preload("res://data/map_icons/map_icon_copper.tres")
const ICON_HEARTH := preload("res://data/map_icons/map_icon_hearth.tres")
const ICON_ENEMY := preload("res://data/map_icons/map_icon_enemy.tres")
const ICON_STATION := preload("res://data/map_icons/map_icon_station.tres")
const ICON_CHEST := preload("res://data/map_icons/map_icon_container_opened.tres")
const ICON_USE := preload("res://data/map_icons/map_icon_use.tres")
const PICKUPS := {&"res_wood_base": "branch", &"res_stone_base": "pebble", &"res_fiber_base": "fiber", &"res_berry_base": "berry"}
const ICON_CLOSED := preload("res://data/map_icons/map_icon_corpse.tres")
const ICON_OPENED := preload("res://data/map_icons/map_icon_corpse_opened.tres")

var _fails := 0
var _main: Node
var _player: CharacterBody3D


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for f in [SAVE, SAVE + ".bak"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	var save_game: Node = root.get_node("SaveGame")
	save_game.path = SAVE
	save_game.enabled = true
	change_scene_to_file("res://game/main/main.tscn")   # come il gioco: la schermata di caricamento cerca current_scene
	while current_scene == null:
		await process_frame
	_main = current_scene
	_player = _main.get_node("Player")
	while _player.process_mode == Node.PROCESS_MODE_DISABLED:
		await process_frame
	await _frames(10)
	var map: Node = _main.map
	map.get_node("FirstWolves").bring_back()   # partita nuova: i lupi arrivano solo alla prima arma
	# Nella base c'è solo calcare (docs/gameplay.md → «Stazioni e metallo»): un giacimento di ferro e uno di rame
	# aggiunti qui per provare le loro icone.
	for scene in ["res://game/world/rock/rock_iron.tscn", "res://game/world/rock/rock_copper.tscn"]:
		var rock: Node3D = load(scene).instantiate()
		map.get_node("Props/Rocks").add_child(rock)
	await _frames(2)

	# 1. Un segnalino per ogni albero, roccia e lupo; icona giusta per categoria
	var counts := {}
	for m: Node in get_nodes_in_group(GROUP):
		counts[m.icon] = counts.get(m.icon, 0) + 1
	_check(counts.get(ICON_RUNESTONE, 0) == 1, "pietra di casa segnata")
	counts.erase(ICON_RUNESTONE)
	var trees := 0
	var by_hand := 0
	var rocks := {"rock": 0, "iron": 0, "copper": 0}
	for n: Node in map.find_children("*", "ResourceNode", true, false):
		if n.tool == null:
			by_hand += 1
			if n.get_node("MapMarker").icon.resource_path != "res://data/map_icons/map_icon_%s.tres" % PICKUPS[n.drop.id]:
				_check(false, "icona sbagliata per %s" % n.name)
		elif n.get("deposit") != null:
			rocks[str(n.deposit.id).trim_prefix("deposit_").replace("limestone", "rock")] += 1
		else:
			trees += 1
	var wolves := map.get_node("Enemies").get_children().filter(func(n): return n is CharacterBody3D).size()   # i suoni del lupo stanno lì accanto
	print("  alberi %d, rocce %s, lupi %d; segnalini %s" % [trees, rocks, wolves, counts.values()])
	var tree_marks := 0
	var tree_kinds := 0
	var hand_marks := 0
	for icon: Resource in counts:
		var kind: String = icon.resource_path.get_file().trim_prefix("map_icon_").trim_suffix(".tres")
		if kind.begins_with("tree"):
			tree_marks += counts[icon]
			tree_kinds += 1
		elif kind in PICKUPS.values():
			hand_marks += counts[icon]
	_check(tree_marks == trees and trees > 0 and tree_kinds >= 3, "alberi segnati: %d / %d, %d sagome" % [tree_marks, trees, tree_kinds])
	_check(hand_marks == by_hand and by_hand > 0, "raccolti a mano segnati: %d / %d" % [hand_marks, by_hand])
	_check(counts.get(ICON_ROCK, 0) == rocks.rock, "rocce segnate: %d / %d" % [counts.get(ICON_ROCK, 0), rocks.rock])
	_check(counts.get(ICON_IRON, 0) == rocks.iron and rocks.iron > 0, "ferro segnato: %d / %d" % [counts.get(ICON_IRON, 0), rocks.iron])
	_check(counts.get(ICON_COPPER, 0) == rocks.copper and rocks.copper > 0, "rame segnato: %d / %d" % [counts.get(ICON_COPPER, 0), rocks.copper])
	_check(counts.get(ICON_ENEMY, 0) == wolves and wolves > 0, "lupi segnati: %d / %d" % [counts.get(ICON_ENEMY, 0), wolves])
	_check(counts.get(ICON_HEARTH, 0) == 1, "focolare segnato")

	# 2. Pianta della casa iniziale, in rovina: 3 pavimenti, 5 bordi
	var minimap: Control = _main.get_node("Hud").get_node("%Minimap")
	_check(minimap._floors.size() == 3, "pavimenti in pianta: %d" % minimap._floors.size())
	_check(minimap._walls.size() >= 10, "muri in pianta (con varco della porta): %d punti" % minimap._walls.size())

	# Quello che si apre o si usa e non ha un segno suo: stazioni, bauli di casa, gente
	var used := {}
	for body: Node in get_nodes_in_group(&"containers"):
		if not body.has_node("MapMarker"):
			var shown: Resource = body.get_node("Loot").map_icon
			used[shown if shown else ICON_USE] = body.name
	print("  si usano: ", used.values())
	var station: Node3D = load("res://game/systems/building/pieces/build_workbench.tscn").instantiate()
	var chest: Node3D = load("res://game/systems/building/pieces/build_chest_wood.tscn").instantiate()
	map.add_child(station)
	map.add_child(chest)
	_check(station.is_in_group(&"containers") and station.get_node("Loot").map_icon == ICON_STATION, "banco col martello")
	_check(chest.is_in_group(&"containers") and chest.get_node("Loot").map_icon == ICON_CHEST, "baule di casa in oro spento")
	station.queue_free()
	chest.queue_free()

	# 3. Tocco = mappa grande e ritorno
	var tap := InputEventMouseButton.new()
	tap.button_index = MOUSE_BUTTON_LEFT
	tap.pressed = true
	minimap._gui_input(tap)
	await create_timer(0.3).timeout
	_check(minimap.radius_m() > minimap._map_half and minimap.size.x > 250.0, "mappa grande: %.1f m in %d px" % [minimap.radius_m(), minimap.size.x])
	_check(minimap._view(Vector2(30.0, 30.0)).is_equal_approx(minimap._map_center), "centrata sul luogo, non sul PG")
	_check(minimap.get_global_rect().end.y < _main.get_node("Hud/Root/Play/SpinButton").get_global_rect().position.y, "sopra le mosse, senza coprirle")
	_check(_main.get_node("Hud/%Settings").modulate.a == 0.0, "i pulsanti lì sotto si fanno da parte")
	minimap._gui_input(tap)
	await create_timer(0.3).timeout
	_check(is_equal_approx(minimap.radius_m(), 20.0) and is_equal_approx(minimap.size.x, 156.0), "di nuovo piccola: %.1f m" % minimap.radius_m())
	_check(_main.get_node("Hud/%Settings").modulate.a == 1.0, "e i pulsanti tornano")

	# 4. Lupo: ucciso = teschio oro, guardato dentro = aperto (anche nel salvataggio), svuotato = via
	var wolf: Node = map.get_node("Enemies").get_child(0)
	var marker: Node = wolf.get_node("MapMarker")
	_check(not marker.alert, "lupo tranquillo: niente alone")
	wolf._set_state(1)   # State.CHASE
	_check(marker.alert, "lupo che ti ha visto: alone")
	wolf.health.damage(9999.0, wolf.global_position)
	await _frames(2)
	_check(not marker.alert, "da morto niente alone")
	_check(marker.icon == ICON_CLOSED, "lupo morto = teschio oro")
	var loot: Node = wolf.get_node("Loot")
	loot.open()
	_check(marker.icon == ICON_OPENED, "guardato dentro = teschio spento")
	_check(wolf.save_state().get("opened") == true, "«aperto» nel salvataggio")
	loot.take_all(_player)
	await _frames(2)
	_check(not marker.is_in_group(GROUP), "svuotato = fuori dalla minimappa (affonda)")

	# 5. Albero abbattuto = sparito
	var tree: Node
	for n: Node in map.find_children("*", "ResourceNode", true, false):
		if n.tool != null and n.get("deposit") == null:
			tree = n
			break
	var tree_marker: Node = tree.get_node("MapMarker")
	tree.hits = 1
	tree.hit(tree.global_position + Vector3(1.0, 0.0, 0.0))
	await _frames(2)
	_check(not is_instance_valid(tree_marker) or not tree_marker.is_inside_tree(), "albero abbattuto = fuori dalla minimappa")

	print("MINIMAP ok" if _fails == 0 else "MINIMAP: %d controlli falliti" % _fails)
	quit(0 if _fails == 0 else 1)


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _check(ok: bool, what: String) -> void:
	print(("  ok  " if ok else "  NO  ") + what)
	if not ok:
		_fails += 1
