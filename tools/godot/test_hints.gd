extends SceneTree
## Prova headless dei primi passi (hint_bubble.gd): una riga alla volta accanto al comando giusto, sparisce quando la cosa è fatta,
## non torna dopo il riavvio; chi aveva già una partita non li vede. Uso: godot --headless --fixed-fps 60 --path . --script tools/godot/test_hints.gd → HINTS ok

const SAVE := "user://test_hints/character.json"

var _fails := 0
var _main: Node
var _player
var _bubble


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
	print("%s %s" % ["  ok  " if ok else "  NO  ", what])


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var save := root.get_node(^"SaveGame")
	for copy in ["", ".bak", ".day.bak"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE + copy))
	save.path = SAVE
	save.enabled = true
	await _start()
	await create_timer(0.8).timeout
	var stick := Vector2(128, 568)   # centro del joystick a riposo
	_check(_bubble._now == &"move" and _bubble.visible, "si comincia dal joystick")
	_check(absf(_bubble.get_global_rect().get_center().x - stick.x) < 60.0 and _bubble.get_global_rect().end.y < stick.y - 80.0 \
			and _bubble.position.x >= 16.0, "sopra il joystick, dentro lo schermo")
	for i in 4:
		_player.global_position += Vector3(0.9, 0, 0)
		await create_timer(0.3).timeout
	_check(_bubble._done.has(&"move") and _bubble._now != &"move", "camminato: non serve più")

	for file: String in ["res_wood_base", "res_stone_base", "res_fiber_base"]:
		_player.inventory.add_item(load("res://data/items/resources/%s.tres" % file), 20)
	await create_timer(0.6).timeout
	_player.gathered.emit(load("res://data/items/resources/res_wood_base.tres"), 1)
	await create_timer(0.6).timeout
	_check(_bubble._now == &"", "a fuoco spento niente: legno e pietra servono al focolare (%s)" % _bubble._now)
	root.get_node(^"Hearth").raise()
	await create_timer(0.6).timeout
	_check(_bubble._now == &"craft", "acceso il fuoco tocca al Crafting (%s)" % _bubble._now)
	_main.get_node("Hud")._open_crafting()
	await create_timer(0.6).timeout
	_check(_bubble._done.has(&"craft"), "aperto il Crafting: fatto")
	_main.get_node("Hud").close_panels()
	await create_timer(0.6).timeout
	_check(_bubble._now == &"bag", "poi lo zaino (%s)" % _bubble._now)
	var progress := root.get_node(^"Progress")
	while progress.level < 3:
		progress.add(progress.cost())
	await create_timer(0.6).timeout
	_check(_bubble._now == &"rune", "una runa da incidere passa avanti (%s)" % _bubble._now)
	_check(_bubble.position.y > _main.get_node("Hud/%Hero").get_global_rect().end.y, "in alto la riga sta sotto il pulsante")

	save.save()
	_main.queue_free()
	await process_frame
	await _start()
	_check(_bubble._done.has(&"move") and _bubble._done.has(&"craft") and not _bubble._done.has(&"bag"), "dopo il riavvio non ripete quello che si sa")

	_bubble._restore({})
	_check(_bubble._done.size() == 7 and [&"vigor", &"flash", &"leap", &"spin", &"shout"].all(func(id: StringName) -> bool: return not _bubble._done.has(id)),
			"chi giocava già vede solo la schivata, le mosse e le parole dell'urlo")

	await _moves()
	await _vigor()

	progress.learn(&"galdr_stoneskin")
	await create_timer(0.6).timeout
	_check(_bubble._now == &"", "con una parola sola non c'è niente da tenere premuto (%s)" % _bubble._now)
	progress.kings.append(&"enemy_king_hunter")
	await create_timer(0.6).timeout
	var shout: Control = _main.get_node("Hud/%GaldrButtons").button
	_check(_bubble._now == &"shout" and _bubble.get_global_rect().end.y <= shout.global_position.y, "con la seconda parola si indica l'urlo (%s)" % _bubble._now)
	_player.galdr.sing(true)
	await create_timer(1.0).timeout
	_check(_bubble._done.has(&"shout") and _bubble._now != &"shout", "detta: non serve più")

	print("HINTS ok" if _fails == 0 else "HINTS %d errori" % _fails)
	quit(0 if _fails == 0 else 1)


## Le mosse: una riga accanto al pulsante appena servono, il Giro solo con più di un nemico vicino.
func _moves() -> void:
	_player.restore({}, load("res://data/items/weapons/weapon_sword_steel.tres"))
	var wolves: Array[Node3D] = [_wolf(Vector3(1.6, 0, 0))]
	root.get_node(^"Seasons").days = 2
	_player.moves.changed.emit()
	await create_timer(0.6).timeout
	var leap: Control = _main.get_node("Hud/%LeapButton")
	_check(_bubble._now == &"leap" and _bubble.get_global_rect().end.y <= leap.global_position.y, "con un nemico si indica il Balzo, sopra il pulsante (%s)" % _bubble._now)
	_player.use_move(leap.move)
	await create_timer(1.6).timeout
	_check(_bubble._done.has(&"leap") and _bubble._now == &"", "fatto: non serve più, e il Giro aspetta un gruppo (%s)" % _bubble._now)
	wolves.append(_wolf(Vector3(-1.6, 0, 0)))
	await create_timer(0.6).timeout
	_check(_bubble._now == &"spin", "con due nemici vicini si indica il Giro (%s)" % _bubble._now)
	_player.use_move(_main.get_node("Hud/%SpinButton").move)
	await create_timer(1.6).timeout
	_check(_bubble._done.has(&"spin") and _bubble._now == &"", "fatto anche quello (%s)" % _bubble._now)
	for wolf in wolves:
		wolf.free()


## Rimasto senza vigore: una riga accanto alla Schivata, finché non ne torna un po', e poi mai più.
func _vigor() -> void:
	_player._vigor = 0.0
	await create_timer(0.6).timeout
	var dodge: Control = _main.get_node("Hud/%DodgeButton")
	_check(_bubble._now == &"vigor" and _bubble.get_global_rect().end.y <= dodge.global_position.y, "finito il vigore si dice come torna (%s)" % _bubble._now)
	_player._vigor = 1.5
	await create_timer(0.6).timeout
	_check(_bubble._now == &"vigor", "tornata una tacca resta ancora, il tempo di leggere")
	_player._vigor = 2.5
	await create_timer(0.6).timeout
	_player._vigor = 0.0
	await create_timer(0.6).timeout
	_check(_bubble._done.has(&"vigor") and _bubble._now == &"", "una volta sola (%s)" % _bubble._now)


func _wolf(offset: Vector3) -> Node3D:
	var wolf: Node3D = load("res://game/world/enemies/wolf.tscn").instantiate()
	_main.map.add_child(wolf)
	wolf.set_physics_process(false)
	wolf.global_position = _player.global_position + offset
	wolf.health.max_health = 1.0e6
	wolf.health.health = 1.0e6
	return wolf


func _start() -> void:
	change_scene_to_file("res://game/main/main.tscn")
	await process_frame
	while current_scene == null or not current_scene.is_node_ready():
		await process_frame
	_main = current_scene
	_player = _main.get_node("Player")
	_bubble = _main.get_node("Hud/Root/Play/HintBubble")
	while _main.get_node("LoadingScreen").visible:
		await process_frame
	await process_frame
