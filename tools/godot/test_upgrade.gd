extends SceneTree
## Prova headless del Potenzia (docs/gameplay.md → «Livelli di pavimenti e muri»): la casetta parte al livello 1,
## il pannello Costruisci mostra Potenzia sul pezzo scelto, potenziare toglie il costo del livello 2 e sostituisce il
## pezzo sul posto, smantellando torna il pagato di tutti i livelli, il livello resta dopo il salvataggio.
## Il livello 2 costa assi (dal banco da lavoro, docs/gameplay.md → «Stazioni e metallo»).
## timeout 180 Godot_Game_Engine_4.7.2_console.exe --headless --path . --fixed-fps 60 --script tools/godot/test_upgrade.gd
## Esce con 0 se tutto passa (riga finale `UPGRADE ok`), 1 altrimenti.

const SAVE := "user://test_upgrade/character.json"
const WOOD: ItemData = preload("res://data/items/resources/res_wood_base.tres")
const PLANK: ItemData = preload("res://data/items/resources/res_plank_base.tres")
const NAIL: ItemData = preload("res://data/items/resources/res_nail_iron_base.tres")
const WALL: Resource = preload("res://data/build/build_wall_wood.tres")
const WALL_LOG: Resource = preload("res://data/build/build_wall_log.tres")
const FLOOR_PLANK: Resource = preload("res://data/build/build_floor_plank.tres")
const EDGE_N := 0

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
	await _start()
	var plot: Node3D = _main.map.get_node("BasePlot")
	var edge := Vector3i(6, 7, EDGE_N)
	var cell := Vector2i(5, 7)

	# 1. Casetta al livello 1, catena nei dati
	_check(plot.node_at(edge).get_meta(&"piece") == WALL, "muro della casetta al livello 1")
	_check(plot.next_level(edge) == WALL_LOG and WALL_LOG.level == 2, "il livello successivo è il muro di tronchi")
	_check(plot.next_level(cell) == FLOOR_PLANK, "il pavimento passa alle assi")
	_check(not WALL_LOG in plot.pieces, "il livello 2 non sta nella colonna dei pezzi")

	# 2. Pannello: Potenzia sul pezzo scelto, rifiutato senza assi
	var panel: Control = _main.get_node("Hud").get_node("%BuildPanel")
	panel.show()
	await _frames(2)
	_player.inventory.clear()
	panel._set_target(edge)
	_check(panel._upgrade_button.visible and panel._upgrade_button.disabled, "senza assi: Potenzia visibile ma spento")
	panel._on_upgrade()
	await _frames(2)
	_check(plot.node_at(edge).get_meta(&"piece") == WALL, "senza assi non cambia")

	# 3. Potenzia: toglie il costo, sostituisce sul posto, il pezzo resta scelto
	_player.inventory.add_item(WOOD, 10)
	panel._refresh()
	_check(panel._upgrade_button.disabled, "col solo legno: Potenzia spento")
	_player.inventory.add_item(PLANK, 10)
	panel._refresh()
	_check(panel._upgrade_button.disabled, "con le sole assi: Potenzia spento (servono i chiodi)")
	_player.inventory.add_item(NAIL, WALL_LOG.cost[NAIL])
	panel._refresh()
	_check(not panel._upgrade_button.disabled, "con 10 assi e i chiodi: Potenzia acceso")
	var old: Node3D = plot.node_at(edge)
	var where: Transform3D = old.global_transform
	panel._on_upgrade()
	await _frames(2)
	var now: Node3D = plot.node_at(edge)
	_check(now != old and now.get_meta(&"piece") == WALL_LOG, "potenziato: c'è il muro di tronchi")
	_check(now.global_transform.is_equal_approx(where), "stesso posto e verso")
	_check(not is_instance_valid(old), "il muro di prima non c'è più")
	_check(_player.inventory.get_item_count(PLANK) == 10 - WALL_LOG.cost[PLANK] and not _player.inventory.has_item(NAIL)
			and _player.inventory.get_item_count(WOOD) == 10,
			"tolte %d assi e i chiodi, il legno resta (assi %d)" % [WALL_LOG.cost[PLANK], _player.inventory.get_item_count(PLANK)])
	_check(panel._target == edge and not panel._upgrade_button.visible, "resta scelto; all'ultimo livello niente Potenzia")
	_check(plot.refund(edge).get(WOOD, 0) == WALL.cost[WOOD] and plot.refund(edge).get(PLANK, 0) == WALL_LOG.cost[PLANK]
			and plot.refund(edge).get(NAIL, 0) == WALL_LOG.cost[NAIL],
			"smantellando torna il costo dei due livelli (%s)" % plot.refund(edge))
	panel._set_target(null)

	# 4. Tutti insieme: solo quelli che si possono pagare, dal più vicino; un tocco li mostra, il secondo conferma
	var other := Vector3i(5, 7, EDGE_N)
	var alike: Array = plot.alike(other)
	_check(alike.size() > 3 and alike[0] == other and not edge in alike and alike.all(func(s: Variant) -> bool: return s is Vector3i),
			"come lui ce ne sono %d, tutti muri del suo livello" % alike.size())
	_player.inventory.clear()
	_player.inventory.add_item(PLANK, WALL_LOG.cost[PLANK] * 2 + 1)
	_player.inventory.add_item(NAIL, WALL_LOG.cost[NAIL] * 2)
	panel._set_target(other)
	_check(panel._all_button.visible and not panel._all_button.disabled and "2 su %d" % alike.size() in panel._all_button.text,
			"materiali per due: «%s»" % panel._all_button.text)
	panel._on_upgrade_all()
	_check(panel._together.size() == 2 and plot.node_at(other).get_meta(&"piece") == WALL and not panel._upgrade_button.visible,
			"il primo tocco li mostra soltanto: «%s»" % panel._all_button.text)
	panel._remove.get_child(0).pressed.emit()
	_check(panel._together.is_empty() and panel._target == other and panel._upgrade_button.visible, "✗ torna al pezzo toccato")
	panel._on_upgrade_all()
	panel._on_upgrade_all()
	await _frames(60)
	var done: Array = alike.filter(func(s: Variant) -> bool: return plot.node_at(s).get_meta(&"piece").level == 2)
	_check(done == alike.slice(0, 2) and not panel._working, "il secondo ne potenzia %d, i più vicini" % done.size())
	_check(_player.inventory.get_item_count(PLANK) == 1 and not _player.inventory.has_item(NAIL), "pagati tutti e due, non di più")
	panel._set_target(alike[2])
	_check(panel._all_button.visible and panel._all_button.disabled, "senza più materiali: Tutti spento")
	panel._set_target(null)
	panel.hide()

	# 5. Salvataggio: il livello resta
	save_game.save()
	await _restart()
	plot = _main.map.get_node("BasePlot")
	_check(plot.node_at(edge) != null and plot.node_at(edge).get_meta(&"piece") == WALL_LOG, "riletto al livello 2")
	_check(plot.node_at(other).get_meta(&"piece") == WALL_LOG and plot.node_at(alike[-1]).get_meta(&"piece").level == 1, "anche gli altri, e chi non è stato toccato")

	print("UPGRADE ok" if _fails == 0 else "UPGRADE %d errori" % _fails)
	quit(0 if _fails == 0 else 1)


func _start() -> void:
	change_scene_to_file("res://game/main/main.tscn")
	while current_scene == null:
		await process_frame
	_main = current_scene
	_player = _main.get_node("Player")
	while _player.process_mode == Node.PROCESS_MODE_DISABLED:
		await process_frame
	await _frames(10)


func _restart() -> void:
	_main.queue_free()
	await process_frame
	await _start()


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _check(ok: bool, what: String) -> void:
	print(("  ok  " if ok else "  NO  ") + what)
	if not ok:
		_fails += 1
