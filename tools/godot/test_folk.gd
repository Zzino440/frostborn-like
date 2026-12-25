extends SceneTree
## Prova headless della gente al focolare (docs/folk.md): chi arriva e quando, il cesto che non si accumula, il filo di Odd che dura
## un viaggio, la fucina più svelta, nessuno che blocca una casella o il PG, tutto nel salvataggio.
## Uso: timeout 120 godot --headless --path . --fixed-fps 60 --script tools/godot/test_folk.gd
## Esce con 0 se tutto passa (riga finale `FOLK ok`), 1 altrimenti.

const SWORD := "res://data/items/weapons/weapon_sword_steel.tres"
const KINGS: Array[StringName] = [&"enemy_king_hunter", &"enemy_king_smith", &"enemy_king_frost"]

var _bad := 0
var _main: Node
var _player: CharacterBody3D
var _folk: Node
var _camp: Node3D
var _said: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var save_game: Node = root.get_node("SaveGame")
	save_game.path = "user://test_folk/character.json"
	save_game.enabled = false
	root.get_node("Saga").plays_scenes = false
	change_scene_to_file("res://game/main/main.tscn")
	while current_scene == null:
		await process_frame
	_main = current_scene
	_player = _main.get_node("Player")
	while _player.process_mode == Node.PROCESS_MODE_DISABLED:
		await process_frame
	Engine.max_fps = 0
	_player.shield(INF)
	_folk = root.get_node("Folk")
	_camp = _main.map.get_node("Folk")
	_folk._load({})
	_folk.spoke.connect(func(data: Resource, text: String) -> void: _said.append("%s|%s" % [data.id, text]))
	await _who_comes()
	await _panels()
	_basket()
	await _edge()
	await _room()
	await _saved()
	print("FOLK ok" if _bad == 0 else "FOLK NO: %d" % _bad)
	quit(1 if _bad else 0)


func _who_comes() -> void:
	var hearth: Node = root.get_node("Hearth")
	var progress: Node = root.get_node("Progress")
	progress.kings.clear()
	hearth.level = 2
	_folk._come_home()
	_check(_folk.here.is_empty() and _said.is_empty(), "focolare 2, nessun re: solo lui")
	hearth.level = 3
	_folk._come_home()
	_check(_folk.here == ([&"folk_bersi"] as Array[StringName]), "gradino 3: arriva il taglialegna")
	hearth.level = 4
	_folk._come_home()
	_check(_folk.here == ([&"folk_bersi", &"folk_yrsa"] as Array[StringName]), "gradino 4: arriva Yrsa")
	progress.kings.assign(KINGS)
	for id: StringName in [&"folk_hallbera", &"folk_odd", &"folk_ingunn"]:
		var before: int = _folk.here.size()
		_folk._come_home()
		_check(_folk.here.size() == before + 1 and _folk.here[-1] == id, "un ritorno, una persona: %s" % id)
	_said.clear()
	for i in 60:
		_folk._come_home()
	_check(_folk.here.size() == 5 and _said.size() == 60, "ci sono tutti: a ogni ritorno uno parla")
	var last := {}
	var twice := false
	for line in _said:
		var id := line.get_slice("|", 0)
		twice = twice or last.get(id, "") == line
		last[id] = line
	_check(not twice and last.size() == 5, "mai due volte di fila la stessa riga")
	await _frames(120)
	_check(_camp.folk.size() == 5, "cinque corpi nella base")


func _panels() -> void:
	var hud: Node = _main.get_node("Hud")
	for data: Resource in _folk.people():
		_check(data.portrait != null and data.scene != null and data.lines.size() >= 6, "%s: ritratto, corpo e %d righe" % [data.display_name, data.lines.size()])
		_camp.folk[data.id]._on_used(_player)
		await _frames(4)
		_check(hud.get_node("Root").get_children().any(func(n: Node) -> bool: return n is Control and n.visible and n.name in [&"FolkPanel", &"TraderPanel"]),
				"%s: il pulsante apre la sua scheda" % data.display_name)
		hud.close_panels()
		await _frames(2)
	var panel: Control = hud.open_panel(&"HearthPanel")
	panel._show_tab(&"home")
	await _frames(3)
	_check(panel.get_node("%Body").get_child_count() == 5, "«La casa»: cinque ritratti")
	hud.close_panels()


func _basket() -> void:
	var gift: Dictionary = _folk.gifts[&"folk_hallbera"].duplicate()
	var many := 0
	for item: Resource in gift:
		many += gift[item]
	_check(gift.size() == 2 and many <= 5, "nel cesto: %s" % ", ".join(gift.keys().map(func(i: Resource) -> String: return "%s ×%d" % [i.display_name, gift[i]])))
	_folk._on_day_passed(1)
	_check(_folk.gifts[&"folk_hallbera"] == gift, "se non lo svuoti non si accumula")
	_player.inventory.slots.map(func(s: Object) -> void: s.quantity = 0; s.item = null)
	_folk.take_gift(&"folk_hallbera", _player)
	_check(_folk.gifts[&"folk_hallbera"].is_empty() and gift.keys().all(func(i: Resource) -> bool: return _player.inventory.get_item_count(i) == gift[i]), "preso, è nello zaino")
	_folk.take_gift(&"folk_hallbera", _player)
	_check(gift.keys().all(func(i: Resource) -> bool: return _player.inventory.get_item_count(i) == gift[i]), "una volta sola per viaggio")
	_folk._on_day_passed(2)
	_check(not _folk.gifts[&"folk_hallbera"].is_empty(), "dopo il viaggio è di nuovo pieno")


func _edge() -> void:
	var sword: Resource = load(SWORD)
	var iron: Resource = load("res://data/items/resources/res_ingot_iron_base.tres")
	var station: GDScript = load("res://game/systems/crafting/crafting_station.gd")
	_check(is_equal_approx(station.pace_of(&"forge"), station.pace * 0.75) and is_equal_approx(station.pace_of(&"loom"), station.pace), "la fucina ci mette un quarto in meno, il telaio no")
	_player.inventory.add_item(sword, 1)
	_player.hold_item(sword)
	await _frames(2)
	_check(_folk.can_sharpen(_player) == "Serve un lingotto di ferro", "senza lingotto niente filo")
	_player.inventory.add_item(iron, 2)
	var before: float = _player.stats.value(_damage_stat())
	_check(_folk.sharpen(_player) and _player.inventory.get_item_count(iron) == 1, "affilata per un lingotto")
	_check(is_equal_approx(_player.stats.value(_damage_stat()) - before, 0.15), "+15%% di danno (%.2f)" % (_player.stats.value(_damage_stat()) - before))
	_check(_folk.can_sharpen(_player) == "È già affilata" and not _folk.sharpen(_player), "due volte no")
	_player.hold_item(null)
	await _frames(2)
	_check(is_equal_approx(_player.stats.value(_damage_stat()), before), "a mani vuote il filo non conta")
	_player.hold_item(sword)
	await _frames(2)
	_folk._on_day_passed(3)
	_check(is_equal_approx(_player.stats.value(_damage_stat()), before) and _folk.sharp == &"", "finito il viaggio, finito il filo")


func _damage_stat() -> int:
	return load("res://game/items/stat_modifier.gd").Stat.WEAPON_DAMAGE


func _room() -> void:
	var plot: Node3D = _camp.plot
	var cells: Array = _camp.folk.values().map(func(p: Node3D) -> Vector2i: return p.cell)
	_check(cells.all(func(c: Vector2i) -> bool: return plot.in_plot(c) and c != plot.hearth_cell and plot.object_on(c) == null), "ognuno ha una casella vuota: %s" % [cells])
	_check(_camp.find_children("*", "CollisionObject3D", true, false).all(func(n: Node) -> bool: return n is Area3D or n.collision_layer == 0), "nessuno ha un corpo che blocca")
	var one: Node3D = _camp.folk[&"folk_hallbera"]
	var old: Vector2i = one.cell
	var chest: Resource = load("res://data/build/build_chest_wood.tres")
	var spot := Vector3i(old.x, old.y, plot.SPOT_CHEST)
	plot.place(load("res://data/build/build_floor_wood.tres"), old)
	plot.place(chest, spot)
	await _frames(10)
	_check(one.cell != old and plot.object_on(one.cell) == null, "ci si costruisce sopra: si sposta da %s a %s" % [old, one.cell])
	await _frames(400)
	_check(not one.is_walking(), "e ci arriva")


func _saved() -> void:
	var kept: Dictionary = JSON.parse_string(JSON.stringify(_folk._save()))
	var here: Array = _folk.here.duplicate()
	_folk._load({})
	_check(_folk.here.is_empty() and _folk.gifts.is_empty(), "partita nuova: nessuno")
	_folk._load(kept)
	_check(_folk.here == here and not _folk.gifts[&"folk_hallbera"].is_empty() and _folk.trader.offers.size() == 5, "riletto: ci sono tutti, col cesto e la coperta")
	_folk._load({"here": ["nessuno", 3], "gifts": {"folk_odd": {"cosa": 2}}, "trader": {"offers": [["x", 1, 9, false], 4]}})
	_check(_folk.here.is_empty() and _folk.trader.offers.is_empty(), "un salvataggio storto non rompe niente")


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _check(ok: bool, what: String) -> void:
	print("  ok  " if ok else "  NO  ", what)
	if not ok:
		_bad += 1
