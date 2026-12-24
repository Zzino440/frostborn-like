extends SceneTree
## Prova headless dell'assalto (docs/gameplay.md → «Assalto»): il corno dal gradino 2, tre ondate, chi marcia arriva al fuoco o
## abbatte il muro che lo ferma, perso per il fuoco e per la morte, i muri tornano com'erano, premio una volta sola e poi il baule.
## Uso: timeout 170 godot --headless --path . --fixed-fps 60 --script tools/godot/test_raid.gd
## Esce con 0 se tutto passa (riga finale `RAID ok`), 1 altrimenti.

const OFF := 0                         ## Raid.Phase: qui i nomi delle classi del gioco non ci sono ancora
const READY := 1
const WAVE := 2
const MARCH := 6                       ## Enemy.State

var _bad := 0
var _main: Node
var _player: CharacterBody3D
var _raid: Node3D
var _plot: Node3D
var _seasons: Node


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var save_game: Node = root.get_node("SaveGame")
	save_game.path = "user://test_raid/character.json"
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
	_seasons = root.get_node("Seasons")
	_raid = get_first_node_in_group(&"raid")
	_plot = _raid.plot
	for enemy in get_nodes_in_group(&"enemy"):
		if not enemy.get_parent() == _raid.enemies:
			enemy.queue_free()
	await _data()
	await _the_horn()
	await _fire_goes_out()
	await _walls_hold()
	await _death_ends_it()
	await _leaving()
	await _winning()
	print("RAID ok" if _bad == 0 else "RAID NO: %d" % _bad)
	quit(1 if _bad else 0)


func _data() -> void:
	var levels: Array = _raid.levels()
	_check(levels.size() == 7 and range(7).all(func(i: int) -> bool: return levels[i].level == i + 1), "sette assalti, uno per gradino")
	for raid: Resource in levels:
		var fine: bool = raid.title != "" and raid.text != "" and not raid.spoils.is_empty() and not raid.first_prize.is_empty()
		for wave in [1, 2, 3]:
			fine = fine and not raid.wave(wave).is_empty()
		_check(fine and raid.power > 0, "%d · %s: ondate, premio e baule (%d, %d, %d nemici)" % [raid.level, raid.title,
				raid.wave(1).size(), raid.wave(2).size(), raid.wave(3).size()])


func _the_horn() -> void:
	_check(not _raid.is_known() and not _raid.horn.visible, "focolare spento: niente corno")
	_hearth_to(2)
	await _frames(3)
	_check(_raid.is_known() and _raid.horn.visible, "gradino 2: il corno sta accanto al fuoco")
	_check(_raid.why_not(_raid.levels()[2]) == "Focolare 3" and _raid.why_not(_raid.levels()[0]) == "", "il terzo aspetta il gradino 3")
	var panel: Control = _main.get_node("Hud").open_panel(&"RaidPanel")
	await _frames(4)
	_check(panel.visible, "la scheda si apre")
	_main.get_node("Hud").close_panels()


## Nessuno difende: arrivano al focolare e lo spengono.
func _fire_goes_out() -> void:
	_player.shield(INF)
	_stand(Vector3(26, 0, 26))
	_raid.start(_raid.levels()[0])
	_check(_raid.phase == READY and _raid.sides.size() == 1 and _raid.seconds_left() == 15, "suonato: 15 secondi, da un lato solo")
	_check(not _raid.horn.use.active, "il corno non si risuona")
	_raid._left = 0.1
	await _until(func() -> bool: return not _raid.alive().is_empty(), 5.0)
	var first: Node3D = _raid.alive()[0]
	_check(first.state == MARCH and is_equal_approx(first.health.max_health, roundf(first.data.max_health * (_raid.LIFE + _raid.LIFE_STEP * _raid.data.level))), "il primo marcia, con la vita del livello")
	var from := _flat(first.global_position - _plot.hearth.global_position)
	_check(from > 20.0, "sbuca lontano dal fuoco (%.0f m)" % from)
	await _until(func() -> bool: return _raid.fire < 1.0, 40.0)
	_check(_raid.fire < 1.0, "arriva e colpisce il fuoco: ne resta %.2f" % _raid.fire)
	await _until(func() -> bool: return not _raid.is_running(), 120.0)
	_check(not _raid.is_running() and _raid.won.is_empty(), "senza difesa il fuoco si spegne: perso")
	_check(_plot.hearth.strength < 0.5, "la brace è bassa")
	await _until(func() -> bool: return not _raid.enemies.get_children().any(func(n: Node) -> bool: return n is CharacterBody3D), 14.0)
	_check(not _raid.enemies.get_children().any(func(n: Node) -> bool: return n is CharacterBody3D), "chi restava se n'è andato")
	_check(_raid.why_not(_raid.levels()[0]) == "", "si può riprovare subito")


## Una casa chiusa attorno al fuoco: chi marcia abbatte un muro, e dopo torna su.
func _walls_hold() -> void:
	var wall: Resource = load("res://data/build/build_wall_wood.tres")
	var c: Vector2i = _plot.hearth_cell
	for x in range(-1, 2):
		_plot.place(wall, Vector3i(c.x + x, c.y - 1, _plot.EDGE_N))
		_plot.place(wall, Vector3i(c.x + x, c.y + 2, _plot.EDGE_N))
	for y in range(-1, 2):
		_plot.place(wall, Vector3i(c.x - 1, c.y + y, _plot.EDGE_W))
		_plot.place(wall, Vector3i(c.x + 2, c.y + y, _plot.EDGE_W))
	await _frames(4)
	var before := JSON.stringify(_plot.to_dict())
	_raid.start(_raid.levels()[0])
	_raid._left = 0.1
	var full := await _until(func() -> bool: return _raid.walls.fallen() > 0, 70.0)
	_check(full and _raid.fire == 1.0, "chiusi dentro: viene giù un muro prima che il fuoco sia toccato")
	_check(JSON.stringify(_plot.to_dict()) == before, "nel salvataggio la base è quella di prima")
	_main.get_node("Hud")._toggle(_main.get_node("Hud")._build, true)
	_check(not _main.get_node("Hud")._build.visible, "a metà assalto non si costruisce")
	await _until(func() -> bool: return _raid.fire < 1.0, 40.0)
	_check(_raid.fire < 1.0, "e dal varco arrivano al fuoco")
	_raid.call_off()
	await _seconds(4.0)
	var up: bool = _plot.walls.values().all(func(w: Node3D) -> bool:
		return w.get_node("Model").visible and w.get_node("Model").position.length() < 0.05 and not w.is_in_group(&"siege") \
				and w.find_children("Shape*", "CollisionShape3D", false, false).all(func(s: CollisionShape3D) -> bool: return not s.disabled))
	_check(up and JSON.stringify(_plot.to_dict()) == before, "finito: i muri sono di nuovo su, tutti")


func _death_ends_it() -> void:
	_raid.start(_raid.levels()[0])
	_raid._left = 0.1
	await _seconds(3.0)
	_player.shield(0.0)
	_player.health.damage(100000.0)
	await _frames(3)
	_check(not _raid.is_running() and _raid.won.is_empty(), "se cade il giocatore l'assalto finisce, perso")
	await _seconds(4.0)
	_main.get_node("Hud").close_panels()
	await _until(func() -> bool: return not _player.dead, 10.0)
	_player.shield(INF)
	await _seconds(7.0)


func _leaving() -> void:
	_check(_raid.lets_leave(), "fuori dall'assalto si esce e basta")
	_raid.start(_raid.levels()[0])
	_check(not _raid.lets_leave(), "in mezzo all'assalto prima si chiede")
	var edge: Node = _main.map.get_node("MapEdge")
	var bar: Control = get_first_node_in_group(&"raid_bar")
	var back := _player.global_position
	_player.global_position = Vector3(edge.exit_at - 3.0, back.y, 0)
	await _frames(5)
	_player.global_position.x = edge.exit_at + 0.5
	Input.action_press("move_right")
	await _frames(20)
	Input.action_release("move_right")
	await _frames(60)
	_check(bar.ask.visible and _main._world_map == null and not edge.veil.visible, "camminando nella nebbia: la domanda, e non si esce")
	bar.ask.confirmed.emit()
	await _frames(3)
	_check(not _raid.is_running() and _raid.won.is_empty() and _raid.horn.use.active, "andarsene lo chiude senza premio")
	bar.ask.hide()
	await _frames(60)
	_check(_main._world_map != null, "«Vado via»: si esce, senza doverci riprovare")
	_main._on_world_map_back()
	_player.global_position = back
	await _frames(5)


func _winning() -> void:
	var banner: Resource = _raid.levels()[0].first_prize.keys()[0]
	var progress: Node = root.get_node("Progress")
	var saga: Node = root.get_node("Saga")
	var most := await _fight_through()
	_check(_raid.won == ([1] as Array[int]) and _raid.phase == OFF, "tre ondate respinte: vinto")
	_check(most <= 6, "mai più di sei insieme (%d)" % most)
	_check(_player.inventory.has_item(banner), "lo stendardo è nello zaino")
	_check(saga.tally(&"raid") == 1, "la saga lo conta")
	_check(_raid.why_not(_raid.levels()[1]) == "Dopo la prossima uscita", "una vittoria per ritorno")
	var kept: Dictionary = JSON.parse_string(JSON.stringify(_raid._save()))
	_seasons.days += 1
	var level: int = progress.level
	var fame: float = progress.fame if "fame" in progress else 0.0
	await _fight_through()
	_check(_player.inventory.get_item_count(banner) == 1, "la seconda volta niente stendardo")
	_check(progress.level > level or progress.fame > fame, "ma altra Fama")
	_check(is_instance_valid(_raid._chest) and _flat(_raid._chest.global_position - _plot.hearth.global_position) < 6.0, "e un baule accanto al fuoco")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(_raid._save()))
	_raid._load(saved)
	await _frames(4)
	_check(_raid.won == ([1] as Array[int]) and is_instance_valid(_raid._chest) and JSON.stringify(JSON.parse_string(JSON.stringify(_raid._save().chest))) == JSON.stringify(saved.chest), "salvato e riletto: vittoria e baule")
	_raid._load(kept)
	await _frames(3)
	_check(not is_instance_valid(_raid._chest), "la partita di prima non ha il baule")


## Vince il primo assalto abbattendo chi arriva; quanti ce n'erano insieme al massimo.
func _fight_through() -> int:
	_player.shield(INF)
	_raid.start(_raid.levels()[0])
	var most := 0
	for i in 1200:
		if not _raid.is_running():
			break
		if _raid.phase != WAVE:
			_raid._left = minf(_raid._left, 0.1)
		most = maxi(most, _raid.alive().size())
		if i % 12 == 0:
			for enemy in _raid.alive().duplicate():
				enemy.health.damage(1.0e6, _player.global_position)
		await physics_frame
	await _frames(5)
	return most


func _hearth_to(level: int) -> void:
	var hearth: Node = root.get_node("Hearth")
	hearth.level = level
	hearth.changed.emit()


func _stand(at: Vector3) -> void:
	_player.global_position = at + Vector3.UP * (load("res://game/world/terrain/ground.gd").height(_main.map.terrain.data, at) + 0.1)


func _until(done: Callable, seconds: float) -> bool:
	for i in int(seconds * 60.0):
		if done.call():
			return true
		await physics_frame
	return done.call()


func _seconds(s: float) -> void:
	await _frames(int(s * 60.0))


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _flat(v: Vector3) -> float:
	return Vector2(v.x, v.z).length()


func _check(ok: bool, what: String) -> void:
	print("  ok  " if ok else "  NO  ", what)
	if not ok:
		_bad += 1
