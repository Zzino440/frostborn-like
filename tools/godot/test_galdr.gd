extends SceneTree
## Prova headless degli urli (docs/progression.md → «Urli», docs/combat.md → «Urli»): la pietra che ne insegna uno, l'effetto e
## la ricarica di tutti e sei, i danni che crescono coi re, le parole tenendo premuto, l'urlo annullato da una schivata, quello
## sul pulsante salvato e cambiato solo in casa, le pietre nelle terre.
## timeout 170 Godot_Game_Engine_4.7.2_console.exe --headless --path . --fixed-fps 60 --script tools/godot/test_galdr.gd
## Deve dare `GALDR ok`.

const SAVE := "user://test_galdr/character.json"
const SONGS: Array[StringName] = [&"galdr_flame", &"galdr_shout", &"galdr_roots", &"galdr_stoneskin", &"galdr_wolf", &"galdr_lightning"]
const CAST := 26                       ## fotogrammi da quando si tocca a quando l'urlo è uscito (0,38 s)
const HUNTER: Array[StringName] = [&"enemy_king_hunter"]
const TWO_KINGS: Array[StringName] = [&"enemy_king_hunter", &"enemy_king_smith"]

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
	root.size = Vector2i(1280, 720)
	await _start()
	_check(_progress.all_songs().size() == SONGS.size(), "sei urli nei dati")
	for song: Resource in _progress.all_songs():
		_check(song.verse.count("\n") == 1 and song.icon and song.sound and song.effect and song.place != &"" and song.words.size() == 3,
				"%s: %s; due versi, icona, suono, luogo" % [song.title, " ".join(song.words)])
	await _stone()
	await _flame()
	await _shout()
	await _roots()
	await _stoneskin()
	await _wolf()
	await _lightning()
	await _interrupted()
	await _words()
	await _long_words()
	await _button()
	await _early()
	await _beside()
	await _at_the_hearth()
	_old_slots()
	await _saved(save_game)
	await _in_the_lands()
	print("GALDR ok" if _fails == 0 else "GALDR %d errori" % _fails)
	quit(0 if _fails == 0 else 1)


## Leggere la pietra insegna l'urlo, lo mette sul pulsante e lo accende; una volta sola.
func _stone() -> void:
	var stone: Node3D = load("res://game/systems/galdr/song_stone.tscn").instantiate()
	stone.galdr = _progress.song(&"galdr_flame")
	_main.map.add_child(stone)
	stone.global_position = _player.global_position + Vector3(0.0, 0.0, -1.4)
	await _frames(5)
	var buttons: Control = _main.get_node("Hud").get_node("%GaldrButtons")
	_check(not buttons.visible, "nessun urlo: niente pulsante")
	_check(_player.container != null and _player.container.get_parent() == stone, "la pietra si offre al pulsante contestuale")
	load("res://game/systems/events/game_events.gd").announced.connect(_on_announced)
	_player.gathering = true
	await _frames(2)
	_player.gathering = false
	for i in 120:
		await physics_frame
		if _progress.knows(&"galdr_flame"):
			break
	_check(_progress.knows(&"galdr_flame") and _progress.slots[0] == &"galdr_flame", "letta: Vampa imparata e pronta sul pulsante")
	_check(buttons.visible, "il pulsante dell'urlo compare")
	await _until_free()
	await _frames(3)
	_check(_player.container == null, "già letta: non si offre più")
	for i in 480:
		await physics_frame
		if _told.has("Urlo: Vampa"):
			break
	_check(_told.has("Urlo: Vampa") and stone.find_children("*", "Label3D", false, false).is_empty(), "svaniti i versi, il nome dell'urlo annunciato (%s)" % [_told])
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
	_check(not _player.galdr.sing(), "finché non torna non si rigrida")
	_progress.kings.assign(TWO_KINGS)
	near.health.reset()
	near.global_position = _player.global_position + Vector3(2.0, 0.0, 0.0)
	await _sing(&"galdr_flame")
	await _frames(30)
	_check(is_equal_approx(near.health.max_health - near.health.health, 67.5), "con due re abbattuti +50%%, toccando sempre una parola (%.1f)" % (near.health.max_health - near.health.health))
	_progress.kings.clear()
	await _clear([near, far])


func _shout() -> void:
	var wolf := await _foe("wolf", Vector3(4.0, 0.0, 0.0))
	await _sing(&"galdr_shout")
	await _frames(30)
	var at := wolf.global_position
	await _frames(90)
	_check(at.distance_to(wolf.global_position) < 0.05 and _player.health.health == _player.health.max_health, "Boato: chi è entro 7 m resta fermo")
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


## Una schivata prima che l'urlo esca lo annulla e non costa niente.
func _interrupted() -> void:
	_slot(&"galdr_flame")
	_player.galdr.refill()
	_player.galdr.sing()
	await _frames(8)
	_player.dodge()
	await _frames(60)
	_check(_left(&"galdr_flame") == 0.0 and _player.is_free(), "schivando l'urlo si annulla e la ricarica resta piena")
	for i in CAST + 4:                     # chi picchietta sul pulsante non lo fa ricominciare da capo (Player.break_off)
		_player.galdr.sing()
		await _frames(1)
	_check(_left(&"galdr_flame") > 0.0, "toccando ancora il pulsante a metà del gesto l'urlo esce lo stesso")
	_player.galdr.refill()
	await _until_free()
	_player.galdr.sing(true)
	await _frames(20)
	_player.halt()                         # uscito nella nebbia col pulsante premuto: si apre la mappa del mondo
	_player.galdr.let_go()
	await _frames(60)
	_check(_left(&"galdr_flame") == 0.0 and _shown() == "" and _player.is_free(), "fermandosi il gioco l'urlo tenuto si perde e non costa niente")


## Tenendo premuto se ne dicono di più: una in più per ognuno dei primi due re. Vampa: 45 danni entro 3,5 m, torna in 25 s.
func _words() -> void:
	var near := await _foe("draugr", Vector3(2.0, 0.0, 0.0), false)
	var mid := await _foe("draugr", Vector3(-4.0, 0.0, 0.0), false)
	var far := await _foe("draugr", Vector3(0.0, 0.0, -4.7), false)
	var all := [near, mid, far]
	var kings: Array[Array] = [[], HUNTER, TWO_KINGS]
	var harm := [45.0, 45.0 * 1.4 * 1.25, 45.0 * 1.9 * 1.5]
	for i in 3:
		_progress.kings.assign(kings[i])
		await _set_out(all, [Vector3(2.0, 0.0, 0.0), Vector3(-4.0, 0.0, 0.0), Vector3(0.0, 0.0, -4.7)])
		await _hold(&"galdr_flame", 90)
		await _frames(30)
		var lost := all.map(func(foe: Node3D) -> float: return foe.health.max_health - foe.health.health)
		_check(_player.galdr.said == i + 1 and is_equal_approx(lost[0], harm[i]), "%d re, tenuto premuto: %d parole, Vampa fa %.2f" % [i, _player.galdr.said, lost[0]])
		_check(is_equal_approx(lost[1], harm[i] if i > 0 else 0.0) and is_equal_approx(lost[2], harm[i] if i > 1 else 0.0),
				"  arriva a 4 m con due, a 4,7 con tre (%.0f, %.0f)" % [lost[1], lost[2]])
		_check(is_equal_approx(_player.galdr.total(_progress.song(&"galdr_flame")), 25.0 * [1.0, 1.35, 1.7][i]), "  torna in %.2f s" % _player.galdr.total(_progress.song(&"galdr_flame")))
	_check(is_equal_approx(_progress.song(&"galdr_flame").power, 45.0) and is_equal_approx(_progress.song(&"galdr_flame").reach, 3.5), "i numeri del .tres sono rimasti quelli")

	await _set_out(all, [Vector3(2.0, 0.0, 0.0), Vector3(-4.0, 0.0, 0.0), Vector3(0.0, 0.0, -4.7)])
	_hold(&"galdr_flame", 34)
	await _frames(33)
	_check(_left(&"galdr_flame") == 0.0 and _shown() == "ELD BRENN", "a metà della seconda parola non è ancora uscito («%s»)" % _shown())
	await _frames(4)
	_check(_left(&"galdr_flame") > 0.0 and _player.galdr.said == 1, "lasciato lì esce subito, con quella detta fino in fondo")
	await _frames(30)
	_check(is_equal_approx(near.health.max_health - near.health.health, 67.5) and mid.health.health == mid.health.max_health, "  e vale una parola sola")

	await _set_out(all, [Vector3(2.0, 0.0, 0.0), Vector3(-4.0, 0.0, 0.0), Vector3(0.0, 0.0, -4.7)])
	_hold(&"galdr_flame", 90)
	await _frames(56)
	_check(_player.galdr.said == 2 and _shown() == "ELD BRENN BÁL", "dette due parole, è alla terza")
	_player.dodge()
	await _frames(2)
	_check(_shown() == "", "schivando le parole spariscono")
	await _frames(60)
	_check(_left(&"galdr_flame") == 0.0 and near.health.health == near.health.max_health, "anche a due parole dette la schivata lo annulla e non costa niente")
	_progress.kings.clear()
	await _clear(all)


## Chi ha una durata dura di più e non fa più male.
func _long_words() -> void:
	_progress.kings.assign(TWO_KINGS)
	await _hold(&"galdr_stoneskin", 90)
	_check(_effect("galdr_stoneskin")._stones.scale.x > 1.2, "Pelle di pietra, tre parole: le schegge sono più grosse")
	var health: Node = _player.health
	health.damage(20.0, _player.global_position + Vector3.RIGHT)
	_check(_player.galdr.said == 3 and is_equal_approx(health.max_health - health.health, 8.0), "Pelle di pietra, tre parole: 20 diventano ancora 8 (%.1f)" % (health.max_health - health.health))
	await _frames(540)
	_check(_player.stats.has_buff(&"galdr_stoneskin"), "dopo 9 s c'è ancora")
	await _frames(90)
	_check(not _player.stats.has_buff(&"galdr_stoneskin"), "dopo 10,5 è finita")
	_progress.kings.assign(HUNTER)
	var foe := await _foe("draugr", Vector3(5.0, 0.0, 0.0))
	foe.health.max_health = 1000.0
	foe.health.reset()
	await _hold(&"galdr_roots", 60)
	var at := foe.global_position
	await _frames(300)
	_check(at.distance_to(foe.global_position) < 0.05, "Radici, due parole: a 5 s è ancora fermo")
	await _frames(60)
	_check(is_equal_approx(1000.0 - foe.health.health, 50.0), "in 5,4 s cinque strette, senza danno in più a colpo (%.0f)" % (1000.0 - foe.health.health))
	_progress.kings.clear()
	await _clear([foe])


## Il pulsante vero, toccato mentre l'altro dito tiene il joystick: il dito che scende e si alza, l'HUD nascosto a dito premuto.
func _button() -> void:
	var hud: Node = _main.get_node("Hud")
	var stick: Vector2 = hud.get_node("Joystick").get_global_rect().get_center()
	var at: Vector2 = hud.get_node("%GaldrButtons").button.get_global_rect().get_center()
	_progress.kings.assign(TWO_KINGS)
	_slot(&"galdr_flame")
	_touch(stick, true, 0)
	for hidden in [false, true, false]:    # la terza volta: dopo un HUD nascosto la prima pressione conta
		_player.galdr.refill()
		await _until_free()
		_touch(at, true, 1)
		await _frames(30)
		_check(_player.galdr.spoken() > 1.0 and _left(&"galdr_flame") == 0.0, "dito giù, con l'altro sul joystick: è alla seconda parola")
		if hidden:
			hud.hide()
		else:
			_touch(at, false, 1)
		await _frames(3)
		_check(_left(&"galdr_flame") > 0.0 and _player.galdr.said == 1, "HUD nascosto a dito premuto: come lasciarlo" if hidden else "dito su: esce")
		hud.show()
		_touch(at, false, 1)
	_touch(stick, false, 0)
	await _until_free()
	_told.clear()
	load("res://game/systems/events/game_events.gd").announced.connect(_on_announced)
	_progress.kings.clear()
	for king in [&"enemy_king_hunter", &"enemy_king_smith", &"enemy_king_frost"]:
		_progress.beat_king(king)
	load("res://game/systems/events/game_events.gd").announced.disconnect(_on_announced)
	_check(_told.count("Una parola torna alla tua voce") == 2 and _progress.words_known() == 3, "i primi due re ridanno una parola e lo si annuncia, il terzo no")
	_progress.kings.clear()
	await _frames(40)                    # GiftPanel smette di aspettare la calma: si aprirebbe sopra il pulsante


## Il dito giù quando l'urlo non può ancora partire: parte appena può, una volta sola per pressione.
func _early() -> void:
	var hud: Node = _main.get_node("Hud")
	var buttons: Node = hud.get_node("%GaldrButtons")
	var finger := func(down: bool) -> void: _touch(buttons.button.get_global_rect().get_center(), down, 1)
	var meat: Resource = load("res://data/items/consumables/con_meat_roast.tres")
	_player.inventory.add_item(meat)
	_progress.kings.assign(TWO_KINGS)
	_slot(&"galdr_flame")
	for what in ["durante una schivata", "durante un boccone", "poco prima che torni"]:
		_player.galdr.refill()
		_player.health.reset()
		await _until_free()
		if what == "durante una schivata":
			_player.dodge()
		elif what == "durante un boccone":
			_player.health.damage(20.0, _player.global_position + Vector3.RIGHT)
			_player.use_item(meat)
		else:
			_player.galdr._left[&"galdr_flame"] = 0.5
		await _frames(12)
		finger.call(true)
		await _frames(3)
		_check(_player.galdr.spoken() < 0.0 and buttons.is_processing(), "%s il dito va giù: aspetta" % what)
		await _frames(120)
		_check(_left(&"galdr_flame") > 0.0 and _player.galdr.said == 3, "  e appena può grida tutte e tre le parole")
		_player.galdr.refill()
		await _frames(40)
		_check(_left(&"galdr_flame") == 0.0 and _player.galdr.spoken() < 0.0 and not buttons.is_processing(), "  tenuto ancora giù non ricomincia")
		finger.call(false)

	finger.call(true)
	await _frames(4)
	finger.call(false)
	await _frames(6)
	finger.call(true)
	await _frames(80)
	_check(_left(&"galdr_flame") > 0.0 and _player.galdr.said == 3, "un tocco e poi giù, mentre dice la prima parola: tutte e tre")
	_player.process_mode = Node.PROCESS_MODE_DISABLED   # una schermata di caricamento
	await _frames(90)
	_player.process_mode = Node.PROCESS_MODE_INHERIT
	await _frames(2)
	_check(absf(buttons.button._left - _left(&"galdr_flame")) < 0.1, "dopo un caricamento il pulsante segna la ricarica vera (%.1f e %.1f s)" % [buttons.button._left, _left(&"galdr_flame")])
	finger.call(false)

	await _until_free()
	_player.galdr._left[&"galdr_flame"] = 0.3
	finger.call(true)
	hud.open_panel(&"HeroPanel")
	await _frames(40)
	_check(_left(&"galdr_flame") == 0.0 and _player.galdr.spoken() < 0.0, "un pannello si apre sopra il dito: non parte da solo lì sotto")
	hud.close_panels()
	finger.call(false)
	await _frames(3)

	_slot(&"galdr_roots")
	var refused := [0]
	var on_notice := func(_icon: Texture2D, _title: String, _text: String) -> void: refused[0] += 1
	load("res://game/systems/events/game_events.gd").notice.connect(on_notice)
	finger.call(true)
	await _frames(30)
	_check(refused[0] == 1 and _player.galdr.spoken() < 0.0, "Radici tenuto premuto senza nemici: lo dice una volta sola")
	load("res://game/systems/events/game_events.gd").notice.disconnect(on_notice)
	var foe := await _foe("draugr", Vector3(5.0, 0.0, 0.0))
	await _frames(5)
	_check(_player.galdr.spoken() >= 0.0, "  arriva un nemico a tiro: parte")
	finger.call(false)
	await _until_free()
	_progress.kings.clear()
	await _clear([foe])


## Le parole stanno dalla parte opposta al bersaglio, mai sul suo nome e la sua vita; ogni parola ha il suo gesto, sempre più grande.
func _beside() -> void:
	_progress.kings.assign(TWO_KINGS)
	var bar: Control = _main.get_node("Hud/Root/TargetBar")
	var camera := root.get_camera_3d()
	for side: float in [1.0, -1.0]:
		var foe := await _foe("draugr", camera.global_basis.x * 1.5 * side, false)
		_player.set_enemy_target(foe.health, true)
		_hold(&"galdr_shout", 65)
		var steps := [null, null, null]
		for i in 62:
			await _frames(1)
			if _player.galdr.spoken() >= 0.0:
				steps[_player.galdr.said] = _player.model._step
		var line: Label3D = _player.galdr._line
		line.billboard = BaseMaterial3D.BILLBOARD_DISABLED   # girata verso la camera la sua misura è un cubo
		await process_frame
		var box := line.get_aabb()
		var points := root.get_visible_rect().size.y * 0.5 / tan(deg_to_rad(camera.fov) * 0.5)   # `fixed_size`: grande come a un metro
		var words := Rect2(camera.unproject_position(line.global_position) + Vector2(box.position.x, -box.end.y) * points, Vector2(box.size.x, box.size.y) * points)
		_check(words.size.x > 200.0 and bar.visible and not words.intersects(bar.get_global_rect()),
				"bersaglio a %s: le tre parole non gli coprono la vita (%s, %s)" % ["destra" if side > 0.0 else "sinistra", words, bar.get_global_rect()])
		_check(steps == load("res://data/actions/action_galdr_cast.tres").links(), "  ogni parola ha il suo gesto (%s)" % [steps.map(func(step: Resource) -> String: return step.clip.resource_path.get_file() if step else "nessuno")])
		_player.dodge()
		await _frames(30)
		_check(_player.model.rotation.x == 0.0, "  schivando torna dritto")
		await _clear([foe])
	_progress.kings.clear()


## Dalla schermata Eroe l'urlo sul pulsante si cambia solo dentro il recinto della base.
func _at_the_hearth() -> void:
	_slot(&"galdr_flame")
	var hud: Node = _main.get_node("Hud")
	var panel: Node = hud.open_panel(&"HeroPanel")
	await process_frame
	panel.get_node("%SongsButton").pressed.emit()
	var tab: Node = panel.get_node("%Songs")
	var card: Button = tab._cards.filter(func(c: Node) -> bool: return c._song.id == &"galdr_wolf")[0]
	var home := _player.global_position
	_player.global_position += Vector3(25.0, 0.0, 0.0)
	tab.refresh()
	card.pressed.emit()
	_check(card.disabled and _progress.slots[0] == &"galdr_flame" and tab._note.text == "Si cambiano al focolare", "fuori casa l'urlo non si cambia")
	_player.global_position = home
	tab.refresh()
	card.pressed.emit()
	_check(not card.disabled and _progress.slots[0] == &"galdr_wolf", "in casa sì")
	hud.close_panels()
	await _frames(3)


## Un salvataggio di quando le caselle erano due: sul pulsante resta la prima piena, gli urli imparati ci sono tutti.
func _old_slots() -> void:
	var before: Dictionary = JSON.parse_string(JSON.stringify(_progress._save()))
	var known := ["galdr_flame", "galdr_shout", "galdr_roots"]
	for slots: Array in [["galdr_shout", "galdr_roots"], ["", "galdr_shout"], ["galdr_shout"]]:
		_progress._load({"level": 9, "songs": known, "slots": slots})
		_check(_progress.slots == ([&"galdr_shout"] as Array[StringName]) and _progress.songs.size() == 3, "caselle %s: resta Boato" % [slots])
	_check(_progress._save().slots is Array and _progress._save().slots.size() == 1, "si salva ancora come lista: una versione vecchia la legge")
	_progress._load(before)


func _saved(save_game: Node) -> void:
	_progress.set_song(&"galdr_roots")
	save_game.save()
	_progress._load({})
	_main.queue_free()
	await process_frame
	await _start()
	_check(_progress.songs.size() == SONGS.size() and _progress.slots[0] == &"galdr_roots", "urli e pulsante riletti dal salvataggio")
	_check(_main.get_node("Hud").get_node("%GaldrButtons").visible, "e il pulsante c'è già")


## Nel Bosco di pini la pietra c'è di sicuro dalla seconda visita, con due guardie; imparato l'urlo, mai più. Nel Bosco cupo la
## guarda un orso solo (docs/gameplay.md → «Nemici in gruppetti»).
func _in_the_lands() -> void:
	var pine: Resource = load("res://data/places/place_pine_forest.tres")
	_progress.songs.clear()
	_progress.firsts["place:place_pine_forest"] = true
	_main._show_world_map(false)
	await _frames(5)
	_main._on_place_entered(pine)
	await _loaded()
	var stones := get_nodes_in_group(&"containers").filter(func(n: Node) -> bool: return n.scene_file_path.ends_with("song_stone.tscn"))
	_check(stones.size() == 1 and stones[0].galdr.id == &"galdr_flame", "dalla seconda visita la pietra c'è, con l'urlo della terra")
	if stones.size() == 1:
		var guards := get_nodes_in_group(&"targets").filter(func(n: Node3D) -> bool: return n.global_position.distance_to(stones[0].global_position) < 4.0)
		_check(guards.size() >= 2, "due guardie accanto (%d)" % guards.size())
		_check(stones[0].global_position.distance_to(_main.map.spawn_point.global_position) > 14.0, "lontana dall'arrivo")
	_progress.learn(&"galdr_flame")
	_main._show_world_map(false)
	await _frames(5)
	_main._on_place_entered(pine)
	await _loaded()
	_check(not get_nodes_in_group(&"containers").any(func(n: Node) -> bool: return n.scene_file_path.ends_with("song_stone.tscn")), "imparato l'urlo, la pietra non c'è più")

	_progress.firsts["place:place_dark_wood"] = true
	_main._show_world_map(false)
	await _frames(5)
	_main._on_place_entered(load("res://data/places/place_dark_wood.tres"))
	await _loaded()
	stones = get_nodes_in_group(&"containers").filter(func(n: Node) -> bool: return n.scene_file_path.ends_with("song_stone.tscn"))
	_check(stones.size() == 1 and get_nodes_in_group(&"targets").filter(func(n: Node3D) -> bool:
			return n.global_position.distance_to(stones[0].global_position) < 4.0).size() == 1, "nel Bosco cupo la guarda un orso solo")


# --- attrezzi -------------------------------------------------------------

## La mappa nuova è pronta e la schermata di caricamento si è tolta.
func _loaded() -> void:
	await _frames(20)
	while _main.get_node("LoadingScreen").visible:
		await process_frame


func _on_announced(title: String, _text: String) -> void:
	_told.append(title)


## Mette `id` sul pulsante, lo tocca appena possibile e aspetta che esca; falso = rifiutato.
func _sing(id: StringName) -> bool:
	_slot(id)
	_player.galdr.refill()
	_player.health.reset()
	await _until_free()
	var ok: bool = _player.galdr.sing()
	await _frames(CAST)
	return ok


## Lo stesso, tenendo premuto per `frames` fotogrammi.
func _hold(id: StringName, frames: int) -> void:
	_slot(id)
	_player.galdr.refill()
	_player.health.reset()
	await _until_free()
	_player.galdr.sing(true)
	await _frames(frames)
	_player.galdr.let_go()


func _slot(id: StringName) -> void:
	_progress.learn(id)
	_progress.set_song(id)


func _touch(at: Vector2, down: bool, finger: int) -> void:
	var event := InputEventScreenTouch.new()
	event.index = finger
	event.pressed = down
	event.position = root.get_final_transform() * at
	Input.parse_input_event(event)
	Input.flush_buffered_events()


## Le parole sopra la testa adesso.
func _shown() -> String:
	return _player.galdr._line.text if _player.galdr._line else ""


## Ognuno al suo posto attorno al PG, a vita piena (tanta: contano i danni).
func _set_out(foes: Array, offsets: Array) -> void:
	await _frames(60)                    # quello che è stato spinto via si è fermato
	for i in foes.size():
		foes[i].health.max_health = 1000.0
		foes[i].health.reset()
		foes[i].global_position = _player.global_position + offsets[i]
		foes[i].hold(10.0)               # preso il primo colpo si è svegliato
	await _frames(2)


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
	get_first_node_in_group(&"base_plot").decor.clear()      # i manichini sono arredi della base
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
