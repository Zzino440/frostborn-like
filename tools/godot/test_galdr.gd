extends SceneTree
## Prova headless dei galdr (docs/progression.md → «Galdr»): la pietra che ne insegna uno, l'effetto e la ricarica di tutti e
## sei, i danni che crescono coi re, il canto annullato da una schivata, le caselle salvate, le pietre nelle terre.
## timeout 170 Godot_Game_Engine_4.7.2_console.exe --headless --path . --fixed-fps 60 --script tools/godot/test_galdr.gd
## Deve dare `GALDR ok`.

const SAVE := "user://test_galdr/character.json"
const SONGS: Array[StringName] = [&"galdr_flame", &"galdr_shout", &"galdr_roots", &"galdr_stoneskin", &"galdr_wolf", &"galdr_lightning"]
const CAST := 26                       ## fotogrammi da quando si tocca a quando il canto è uscito (0,38 s)

var _fails := 0
var _main: Node
var _player: CharacterBody3D
var _progress: Node
var _start_at: Vector3
var _told: Array[String] = []          ## titoli degli annunci


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(SAVE.get_base_dir())
	for f in [SAVE, SAVE + ".bak", SAVE + ".day.bak"]:   # senza il file si ripartirebbe da una copia
		DirAccess.remove_absolute(f)
	var save_game: Node = root.get_node("SaveGame")
	save_game.path = SAVE
	save_game.enabled = true
	_progress = root.get_node("Progress")
	await _start()
	_check(_progress.all_songs().size() == SONGS.size(), "sei galdr nei dati")
	for song: Resource in _progress.all_songs():
		_check(song.verse.count("\n") == 1 and song.icon and song.sound and song.effect and song.place != &"", "%s: due versi, icona, suono, luogo" % song.title)
	await _stone()
	await _flame()
	await _shout()
	await _roots()
	await _stoneskin()
	await _wolf()
	await _lightning()
	await _interrupted()
	await _saved(save_game)
	await _in_the_lands()
	print("GALDR ok" if _fails == 0 else "GALDR %d errori" % _fails)
	quit(0 if _fails == 0 else 1)


## Leggere la pietra insegna il canto, lo mette nella prima casella e accende il pulsante; una volta sola.
func _stone() -> void:
	var stone: Node3D = load("res://game/systems/galdr/song_stone.tscn").instantiate()
	stone.galdr = _progress.song(&"galdr_flame")
	_main.map.add_child(stone)
	stone.global_position = _player.global_position + Vector3(0.0, 0.0, -1.4)
	await _frames(5)
	var buttons: Control = _main.get_node("Hud").get_node("%GaldrButtons")
	_check(not buttons.visible, "nessun canto: niente pulsanti")
	_check(_player.container != null and _player.container.get_parent() == stone, "la pietra si offre al pulsante contestuale")
	load("res://game/systems/events/game_events.gd").announced.connect(_on_announced)
	_player.gathering = true
	await _frames(2)
	_player.gathering = false
	for i in 120:
		await physics_frame
		if _progress.knows(&"galdr_flame"):
			break
	_check(_progress.knows(&"galdr_flame") and _progress.slots[0] == &"galdr_flame", "letta: Vampa imparata e pronta nella prima casella")
	_check(buttons.visible, "il pulsante del canto compare")
	await _until_free()
	await _frames(3)
	_check(_player.container == null, "già letta: non si offre più")
	await _frames(220)
	_check(_told.any(func(t: String) -> bool: return t.contains("Vampa")), "il nome del canto annunciato (%s)" % [_told])
	load("res://game/systems/events/game_events.gd").announced.disconnect(_on_announced)
	stone.queue_free()
	await _frames(3)


func _flame() -> void:
	var near := await _foe("wolf", Vector3(2.0, 0.0, 0.0))
	var far := await _foe("wolf", Vector3(-5.5, 0.0, 0.0), false)
	near.hold(3.0)                       # fermo: si misura la spinta, non quanto è già tornato addosso
	var from := _gap(near)
	await _sing(&"galdr_flame")
	await _frames(30)
	_check(is_equal_approx(near.health.max_health - near.health.health, 45.0), "Vampa: 45 danni a chi è vicino (%.0f)" % (near.health.max_health - near.health.health))
	_check(_gap(near) > from + 1.0, "e lo spinge via (%.1f → %.1f m)" % [from, _gap(near)])
	_check(far.health.health == far.health.max_health, "chi è lontano non la prende")
	_check(_left(&"galdr_flame") > 23.0, "torna in 25 s (%.1f)" % _left(&"galdr_flame"))
	_check(not _player.galdr.sing(0), "finché non torna non si ricanta")
	_progress.kings.assign([&"enemy_king_hunter", &"enemy_king_smith"])
	near.health.reset()
	near.global_position = _player.global_position + Vector3(2.0, 0.0, 0.0)
	await _sing(&"galdr_flame")
	await _frames(30)
	_check(is_equal_approx(near.health.max_health - near.health.health, 67.5), "con due re abbattuti +50%% (%.1f)" % (near.health.max_health - near.health.health))
	_progress.kings.clear()
	await _clear([near, far])


func _shout() -> void:
	var wolf := await _foe("wolf", Vector3(4.0, 0.0, 0.0))
	await _sing(&"galdr_shout")
	await _frames(30)
	var at := wolf.global_position
	await _frames(90)
	_check(at.distance_to(wolf.global_position) < 0.05 and _player.health.health == _player.health.max_health, "Urlo: chi è entro 7 m resta fermo")
	await _frames(90)
	_check(at.distance_to(wolf.global_position) > 0.3 or wolf.state == 2, "dopo 2,5 s riparte")
	await _clear([wolf])


func _roots() -> void:
	_check(not await _sing(&"galdr_roots"), "Radici: senza un nemico a tiro non parte")
	_check(_left(&"galdr_roots") == 0.0, "e non consuma la ricarica")
	var first := await _foe("draugr", Vector3(5.0, 0.0, 0.0))
	var second := await _foe("wolf", Vector3(6.5, 0.0, 1.5))
	await _sing(&"galdr_roots")
	await _frames(20)
	var at := first.global_position
	await _frames(200)
	_check(at.distance_to(first.global_position) < 0.05, "Radici: tiene fermo il bersaglio")
	await _frames(40)
	_check(is_equal_approx(first.health.max_health - first.health.health, 32.0) and is_equal_approx(second.health.max_health - second.health.health, 32.0),
			"8 danni al secondo per 4 s a lui e a chi gli sta vicino (%.0f, %.0f)" % [first.health.max_health - first.health.health, second.health.max_health - second.health.health])
	await _clear([first, second])


func _stoneskin() -> void:
	await _sing(&"galdr_stoneskin")
	var health: Node = _player.health
	health.damage(20.0, _player.global_position + Vector3.RIGHT)
	_check(is_equal_approx(health.max_health - health.health, 8.0), "Pelle di pietra: 20 diventano 8 (%.1f)" % (health.max_health - health.health))
	_check(_player.stats.has_buff(&"galdr_stoneskin"), "si vede fra gli effetti")
	await _frames(370)
	health.reset()
	health.damage(20.0, _player.global_position + Vector3.RIGHT)
	_check(is_equal_approx(health.max_health - health.health, 20.0), "dopo 6 s è finita")
	health.reset()


func _wolf() -> void:
	await _sing(&"galdr_wolf")
	_player.shield(60.0)                 # il draugr morso si sveglia: qui conta il lupo, non lo scontro
	await _frames(20)
	var brother: Node = _effect("galdr_wolf")
	_check(brother != null, "Fratello lupo: è accanto al PG")
	var foe := await _foe("draugr", Vector3(4.5, 0.0, 0.0))
	foe.health.max_health = 1000.0
	foe.health.reset()
	foe.wake_range = 0.0                 # sta fermo: conta solo quello che fa il lupo
	_player.set_enemy_target(foe.health, true)
	await _frames(300)
	_check(foe.health.health <= 1000.0 - 24.0 * 3.0, "morde il bersaglio (%.0f danni in 5 s)" % (1000.0 - foe.health.health))
	await _frames(20 * 60 - 300 + 90)
	_check(not is_instance_valid(brother), "dopo 20 s svanisce")
	_player.shield(0.0)
	await _clear([foe])


func _lightning() -> void:
	var first := await _foe("draugr", Vector3(6.0, 0.0, 0.0))
	var second := await _foe("draugr", Vector3(7.5, 0.0, 1.0))
	for foe: Node3D in [first, second]:
		foe.health.max_health = 500.0
		foe.health.reset()
	_player.set_enemy_target(first.health, true)
	await _sing(&"galdr_lightning")
	await _frames(10)
	_check(is_equal_approx(first.health.health, 340.0) and is_equal_approx(second.health.health, 440.0),
			"Folgore: 160 al bersaglio, 60 a chi gli sta vicino (%.0f, %.0f)" % [500.0 - first.health.health, 500.0 - second.health.health])
	await _clear([first, second])


## Una schivata prima che il canto esca lo annulla e non costa niente.
func _interrupted() -> void:
	_slot(&"galdr_flame")
	_player.galdr.refill()
	_player.galdr.sing(0)
	await _frames(8)
	_player.dodge()
	await _frames(60)
	_check(_left(&"galdr_flame") == 0.0 and _player.is_free(), "schivando il canto si annulla e la ricarica resta piena")
	for i in CAST + 4:                     # chi picchietta sul pulsante non lo fa ricominciare da capo (Player.break_off)
		_player.galdr.sing(0)
		await _frames(1)
	_check(_left(&"galdr_flame") > 0.0, "toccando ancora il pulsante a metà del gesto il canto esce lo stesso")


func _saved(save_game: Node) -> void:
	_progress.set_song(0, &"galdr_roots")
	save_game.save()
	_progress._load({})
	_main.queue_free()
	await process_frame
	await _start()
	_check(_progress.songs.size() == SONGS.size() and _progress.slots[0] == &"galdr_roots", "canti e casella riletti dal salvataggio")
	_check(_main.get_node("Hud").get_node("%GaldrButtons").visible, "e il pulsante c'è già")


## Nel Bosco di pini la pietra c'è di sicuro dalla seconda visita, con due guardie; imparato il canto, mai più.
func _in_the_lands() -> void:
	var pine: Resource = load("res://data/places/place_pine_forest.tres")
	_progress.songs.clear()
	_progress.firsts["place:place_pine_forest"] = true
	_main._show_world_map(false)
	await _frames(5)
	_main._on_place_entered(pine)
	await _loaded()
	var stones := get_nodes_in_group(&"containers").filter(func(n: Node) -> bool: return n.scene_file_path.ends_with("song_stone.tscn"))
	_check(stones.size() == 1 and stones[0].galdr.id == &"galdr_flame", "dalla seconda visita la pietra c'è, col canto della terra")
	if stones.size() == 1:
		var guards := get_nodes_in_group(&"targets").filter(func(n: Node3D) -> bool: return n.global_position.distance_to(stones[0].global_position) < 4.0)
		_check(guards.size() >= 2, "due guardie accanto (%d)" % guards.size())
		_check(stones[0].global_position.distance_to(_main.map.spawn_point.global_position) > 14.0, "lontana dall'arrivo")
	_progress.learn(&"galdr_flame")
	_main._show_world_map(false)
	await _frames(5)
	_main._on_place_entered(pine)
	await _loaded()
	_check(not get_nodes_in_group(&"containers").any(func(n: Node) -> bool: return n.scene_file_path.ends_with("song_stone.tscn")), "imparato il canto, la pietra non c'è più")


# --- attrezzi -------------------------------------------------------------

## La mappa nuova è pronta e la schermata di caricamento si è tolta.
func _loaded() -> void:
	await _frames(20)
	while _main.get_node("LoadingScreen").visible:
		await process_frame


func _on_announced(title: String, _text: String) -> void:
	_told.append(title)


## Canta `id` dalla prima casella appena possibile e aspetta che esca; falso = rifiutato.
func _sing(id: StringName) -> bool:
	_slot(id)
	_player.galdr.refill()
	_player.health.reset()
	await _until_free()
	var ok: bool = _player.galdr.sing(0)
	await _frames(CAST)
	return ok


func _slot(id: StringName) -> void:
	_progress.learn(id)
	_progress.set_song(0, id)


func _left(id: StringName) -> float:
	return _player.galdr.left(_progress.song(id))


## Un nemico vero a `offset` dal PG; `still` = senza inseguire (non sposta le misure).
func _foe(kind: String, offset: Vector3, still := true) -> Node3D:
	_player.global_position = _start_at
	_player.velocity = Vector3.ZERO
	var foe: Node3D = load("res://game/world/enemies/%s.tscn" % kind).instantiate()
	_main.map.add_child(foe)
	foe.global_position = _player.global_position + offset
	foe.home = foe.global_position
	if not still:
		foe.wake_range = 0.0
	await _frames(1)
	return foe


func _gap(foe: Node3D) -> float:
	var to := foe.global_position - _player.global_position
	return Vector2(to.x, to.z).length()


func _effect(script_name: String) -> Node:
	for node in _main.map.get_children():
		var script := node.get_script() as Script
		if script and script.resource_path.ends_with(script_name + ".gd"):
			return node
	return null


func _clear(foes: Array) -> void:
	for foe: Node in foes:
		foe.queue_free()
	_player.set_enemy_target(null)
	_player.health.reset()
	await _frames(3)


func _until_free() -> void:
	for i in 240:
		if _player.is_free():
			return
		await physics_frame


func _start() -> void:
	change_scene_to_file("res://game/main/main.tscn")
	while current_scene == null:
		await process_frame
	_main = current_scene
	_player = _main.get_node("Player")
	while _player.process_mode == Node.PROCESS_MODE_DISABLED:
		await process_frame
	await _frames(10)
	_start_at = _player.global_position
	for foe in get_nodes_in_group(&"targets"):      # manichini e lupi della base: qui contano solo i nemici messi dalla prova
		foe.queue_free()
	await _frames(3)


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _check(ok: bool, what: String) -> void:
	print(("  ok  " if ok else "  NO  ") + what)
	if not ok:
		_fails += 1
