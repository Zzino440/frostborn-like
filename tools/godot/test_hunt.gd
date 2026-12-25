extends SceneTree
## Prova headless della caccia del branco (docs/gameplay.md → «La caccia del branco»). Nella base, nelle prime due visite a una
## terra verde e nella prima alle altre non c'è; poi sì, col suo orologio attorno alla minimappa. Al tempo giusto: ululato, uccelli zitti, sera;
## poi buio, tamburi e i lupi di quella terra dalla nebbia, lontani dal PG, che gli vanno dietro ovunque. Non lasciano niente, non
## danno Fama e non contano per le imprese; mai più di quattro insieme; il vecchio fuoco dà due minuti in più. Sulla mappa del
## mondo il tempo si ferma, e con «Torna» riprende col cielo che c'era.
## timeout 170 Godot_Game_Engine_4.7.2_console.exe --headless --path . --fixed-fps 60 --script tools/godot/test_hunt.gd
## Esce con 0 se tutto passa (riga finale `HUNT ok`), 1 altrimenti.

const QUIET := 0                       ## Hunt.Phase: qui i nomi degli autoload e chi li usa non ci sono ancora
const SCENT := 1
const HERE := 2
const LANDS := {"pine_forest": ["wolf", 360.0], "stone_field": ["wolf", 360.0], "dark_wood": ["wolf_black", 330.0],
		"rock_gorge": ["wolf_black", 330.0], "dead_forest": ["wolf_frost", 300.0], "iron_peaks": ["wolf_frost", 300.0]}

var _fails := 0
var _main: Node
var _player: CharacterBody3D
var _saga: Node
var _progress: Node
var _notices: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var save_game: Node = root.get_node("SaveGame")
	save_game.path = "user://test_hunt/character.json"
	save_game.enabled = false
	_saga = root.get_node("Saga")
	_progress = root.get_node("Progress")
	var events: GDScript = load("res://game/systems/events/game_events.gd")
	events.notice.connect(func(_icon: Texture2D, title: String, _text: String) -> void: _notices.append(title))
	events.announced.connect(func(title: String, _text: String) -> void: _notices.append(title))
	change_scene_to_file("res://game/main/main.tscn")
	while current_scene == null:
		await process_frame
	_main = current_scene
	_player = _main.get_node("Player")
	while _player.process_mode == Node.PROCESS_MODE_DISABLED:
		await process_frame
	_player.base_health = 100000.0   # quella di partenza: salendo di livello per le imprese la vita si rifà da qui
	_player.update_max_health(true)

	_check(_hunt() == null and not _clock().visible, "nella base niente caccia e niente orologio")
	for visits in 3:
		_saga.tallies["place:place_pine_forest"] = visits
		_go("pine_forest")
		_check((_hunt() != null) == (visits >= 2), "Bosco di pini, visita %d: %s" % [visits + 1, "c'è" if visits >= 2 else "non ancora"])
	_go("dark_wood")
	_check(_hunt() == null, "la prima volta in una terra nuova non arrivano")
	for id: String in LANDS:
		_saga.tallies["place:place_" + id] = 5
		_go(id)
		_check(is_equal_approx(_hunt().seconds(), LANDS[id][1]) and _hunt()._wolf.resource_path.get_file() == LANDS[id][0] + ".tscn",
				"%s: arrivano dopo %d s, %s" % [id, _hunt().seconds(), _hunt()._wolf.resource_path.get_file()])

	await _whole("pine_forest")
	await _world_map()
	await _old_fire()
	print("HUNT ok" if _fails == 0 else "HUNT %d errori" % _fails)
	quit(0 if _fails == 0 else 1)


## Una caccia intera: fiutato, arrivo, ondate.
func _whole(id: String) -> void:
	_go(id)
	for enemy in _main.map.get_node(^"Props/Enemies").get_children():   # qui contano solo loro
		enemy.free()
	var hunt := _hunt()
	var birds: Timer = _main.map.get_node(^"AmbientSound")._bird_timer
	var ambience: Node = _main.map.get_node(^"Ambience")
	await _seconds(1.0)
	_check(hunt.phase == QUIET and hunt.seconds() < 359.5 and hunt.share() > 0.99, "il tempo scorre da subito: %.1f s" % hunt.seconds())
	_check(_clock().visible, "l'orologio si vede")
	hunt._left = 0.5
	_notices.clear()
	await _seconds(1.0)
	_check(hunt.phase == SCENT and absf(hunt.seconds() - 90.0) < 1.0, "novanta secondi prima lo fiutano: %.1f" % hunt.seconds())
	_check("Un ululato lontano" in _notices, "e lo si legge: %s" % [_notices])
	_check(birds.is_stopped(), "gli uccelli tacciono")
	_check(ambience._to.resource_path.ends_with("sunset.tres"), "scende la sera: %s" % ambience._to.resource_path.get_file())
	hunt._left = 0.5
	await _seconds(1.0)
	_check(hunt.phase == HERE and hunt.wave == 1 and "Il branco è qui" in _notices, "arrivano: %s" % [_notices])
	_check(ambience._to.resource_path.ends_with("night.tres"), "ed è notte: %s" % ambience._to.resource_path.get_file())
	_check(hunt._drums.playing, "coi tamburi")
	_check(hunt._pack.size() == 2, "la prima volta due: %d" % hunt._pack.size())
	for wolf: Node3D in hunt._pack:
		var far := _flat(wolf.global_position - _player.global_position)
		_check(far > 15.0, "sbucano lontano: %.1f m" % far)
		_check(wolf.data.fame == 0 and wolf.data.id == &"hunter" and wolf.data.attack.damage > 0.0, "come i lupi della terra, ma senza Fama (%s, %d)" % [wolf.data.id, wolf.data.fame])
	var at := _player.global_position
	await _seconds(9.0)
	var near: float = INF
	for wolf: Node3D in hunt._pack:
		near = minf(near, _flat(wolf.global_position - _player.global_position))
	_check(near < 4.0, "e gli vanno addosso: %.1f m" % near)
	# dall'altra parte della terra: niente territorio
	_player.global_position = Vector3(-signf(at.x) * 24.0, at.y + 0.5, -signf(at.z) * 24.0)
	await _seconds(2.0)
	_check(hunt._pack.all(func(w: Node) -> bool: return w.is_fighting()), "anche cambiando angolo di terra gli stanno dietro")
	# caduti: niente bottino, niente Fama, niente imprese (prima si paga quello che spetta per le visite segnate a mano qui sopra)
	_saga.note(&"test", &"")
	await _seconds(0.5)
	var fame: int = _progress.fame + _progress.level * 1000000
	var wolves: int = _saga.tally(&"killed", &"enemy_wolf")
	var first: Node = hunt._pack[0]
	first.health.attacker = _player
	first.health.damage(99999.0, _player.global_position)
	await _seconds(0.5)
	_check(first not in hunt._pack and not first.is_in_group(&"containers"), "caduto non lascia bottino")
	var now: int = _progress.fame + _progress.level * 1000000
	_check(now == fame and _saga.tally(&"killed", &"enemy_wolf") == wolves, "né Fama (%d → %d) né imprese (%d → %d)" % [fame, now, wolves, _saga.tally(&"killed", &"enemy_wolf")])
	# le ondate dopo: al massimo quattro vivi, sempre un po' più forti
	for wave in 3:
		hunt._left = 0.2
		await _seconds(3.0)
	_check(hunt.wave == 4 and hunt._pack.size() == 4, "alla quarta ondata mai più di quattro: %d" % hunt._pack.size())
	_check(hunt._pack.back().might > hunt._pack[0].might, "e più forti: ×%.2f" % hunt._pack.back().might)
	_player.health.damage(1e9, _player.global_position)
	await _seconds(0.5)
	_check(not hunt.is_processing(), "caduto il PG, basta")
	await _until(func() -> bool: return _main.place.difficulty == 0, 8.0)
	_main.get_node("Hud").close_panels()
	await _seconds(0.5)


## Sul plastico il tempo si ferma; tornando riprende, col cielo di prima anche se la giornata è passata.
func _world_map() -> void:
	_go("stone_field")
	var hunt := _hunt()
	hunt.hurry(60.0)
	await _seconds(1.0)
	var sky: String = hunt._sky.resource_path
	var left: float = hunt.seconds()
	_main._stay = 500.0
	_main._open_world_map()
	await _seconds(2.0)
	_check(is_equal_approx(hunt.seconds(), left), "sulla mappa del mondo il tempo si ferma: %.1f" % hunt.seconds())
	_main._on_world_map_back()
	await _seconds(1.0)
	_check(hunt.seconds() < left, "e tornando riprende: %.1f" % hunt.seconds())
	_check(_main.map.get_node(^"Ambience")._to.resource_path == sky, "col cielo che c'era")


func _old_fire() -> void:
	_go("iron_peaks")
	var hunt := _hunt()
	var fire: Node3D
	for n in _main.map.get_node(^"Props/Landmarks").get_children():
		if n.scene_file_path.ends_with("find_fire.tscn"):
			fire = n
	_player.inventory.add_item(load("res://data/items/resources/res_wood_base.tres"), 5)
	var left: float = hunt.seconds()
	fire.get_node(^"Loot").used.emit(_player)
	_check(is_equal_approx(hunt.seconds(), left + 120.0), "il vecchio fuoco dà due minuti in più: %.0f → %.0f" % [left, hunt.seconds()])


func _go(id: String) -> void:
	_main.map.free()
	_main._load_place(load("res://data/places/place_%s.tres" % id))


func _hunt() -> Node:
	return _main.map.get_node_or_null(^"Hunt")


func _clock() -> Control:
	return _main.get_node("Hud").find_child("HuntClock", true, false)


func _flat(v: Vector3) -> float:
	return Vector2(v.x, v.z).length()


func _seconds(time: float) -> void:
	for i in ceili(time * 60.0):
		await physics_frame


func _until(done: Callable, most: float) -> void:
	for i in ceili(most * 60.0):
		if done.call():
			return
		await physics_frame


func _check(ok: bool, what: String) -> void:
	print(("  ok   " if ok else "  NO   ") + what)
	_fails += int(not ok)
