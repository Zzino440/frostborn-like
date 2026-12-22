extends SceneTree
## Prova headless della minimappa (docs/ui.md → «Minimappa»): segnalini di alberi, rocce, giacimenti e lupi nella base,
## lupo ucciso = teschio oro, guardato dentro = teschio spento (salvato), svuotato = sparito; albero abbattuto = sparito;
## pianta della casetta letta da BasePlot. In headless non c'è resa: il fondo dall'alto non si controlla qui.
## timeout 180 Godot_Game_Engine_4.7.2_console.exe --headless --path . --fixed-fps 60 --script tools/godot/test_minimap.gd
## Esce con 0 se tutto passa (riga finale `MINIMAP ok`), 1 altrimenti.

const SAVE := "user://test_minimap/character.json"
const GROUP := &"map_markers"   ## MapMarker.GROUP: niente nomi di classe del gioco con --script (si compilano prima degli autoload)
const ICON_RUNESTONE := preload("res://data/map_icons/map_icon_runestone.tres")
const ICON_TREE := preload("res://data/map_icons/map_icon_tree.tres")
const ICON_ROCK := preload("res://data/map_icons/map_icon_rock.tres")
const ICON_IRON := preload("res://data/map_icons/map_icon_iron.tres")
const ICON_COPPER := preload("res://data/map_icons/map_icon_copper.tres")
const ICON_HEARTH := preload("res://data/map_icons/map_icon_hearth.tres")
const ICON_ENEMY := preload("res://data/map_icons/map_icon_enemy.tres")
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
	var rocks := {"rock": 0, "iron": 0, "copper": 0}
	for n: Node in map.find_children("*", "ResourceNode", true, false):
		if n.tool == null:
			continue
		if n.get("deposit") != null:
			rocks[str(n.deposit.id).trim_prefix("deposit_").replace("limestone", "rock")] += 1
		else:
			trees += 1
	var wolves := map.get_node("Enemies").get_children().filter(func(n): return n is CharacterBody3D).size()   # i suoni del lupo stanno lì accanto
	print("  alberi %d, rocce %s, lupi %d; segnalini %s" % [trees, rocks, wolves, counts.values()])
	_check(counts.get(ICON_TREE, 0) == trees and trees > 0, "alberi segnati: %d / %d" % [counts.get(ICON_TREE, 0), trees])
	_check(counts.get(ICON_ROCK, 0) == rocks.rock, "rocce segnate: %d / %d" % [counts.get(ICON_ROCK, 0), rocks.rock])
	_check(counts.get(ICON_IRON, 0) == rocks.iron and rocks.iron > 0, "ferro segnato: %d / %d" % [counts.get(ICON_IRON, 0), rocks.iron])
	_check(counts.get(ICON_COPPER, 0) == rocks.copper and rocks.copper > 0, "rame segnato: %d / %d" % [counts.get(ICON_COPPER, 0), rocks.copper])
	_check(counts.get(ICON_ENEMY, 0) == wolves and wolves > 0, "lupi segnati: %d / %d" % [counts.get(ICON_ENEMY, 0), wolves])
	_check(counts.get(ICON_HEARTH, 0) == 1, "focolare segnato")
	_check(counts.size() == 6, "nessun'altra icona (raccoglibili, ceppi): %d tipi" % counts.size())

	# 2. Pianta della casa iniziale, in rovina: 3 pavimenti, 5 bordi
	var minimap: Control = _main.get_node("Hud").get_node("%Minimap")
	_check(minimap._floors.size() == 3, "pavimenti in pianta: %d" % minimap._floors.size())
	_check(minimap._walls.size() >= 10, "muri in pianta (con varco della porta): %d punti" % minimap._walls.size())

	# 3. Tocco = zoom lontano e ritorno
	var tap := InputEventMouseButton.new()
	tap.button_index = MOUSE_BUTTON_LEFT
	tap.pressed = true
	minimap._gui_input(tap)
	await create_timer(0.3).timeout
	_check(is_equal_approx(minimap._radius_m, minimap._map_half), "zoom lontano: %.1f m" % minimap._radius_m)
	minimap._gui_input(tap)
	await create_timer(0.3).timeout
	_check(is_equal_approx(minimap._radius_m, 20.0), "zoom vicino: %.1f m" % minimap._radius_m)

	# 4. Lupo: ucciso = teschio oro, guardato dentro = aperto (anche nel salvataggio), svuotato = via
	var wolf: Node = map.get_node("Enemies").get_child(0)
	var marker: Node = wolf.get_node("MapMarker")
	wolf.health.damage(9999.0, wolf.global_position)
	await _frames(2)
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
