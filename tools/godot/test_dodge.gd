extends SceneTree
## Prova headless della schivata (docs/combat.md → «Schivata»): verso dove e di quanto si sposta, i decimi senza danni, la
## ricarica, il vigore (chi rotola di continuo resta senza, chi schiva davvero no), il colpo d'arma interrotto prima dell'impatto,
## il muro che la ferma, i comandi che tornano, pulsante e tasto; il lampo di chi sta per colpire e quello che si guadagna a schivare.
## timeout 170 Godot_Game_Engine_4.7.2_console.exe --headless --path . --fixed-fps 60 --script tools/godot/test_dodge.gd
## Deve dare `DODGE ok`.

const SAVE := "user://test_dodge/character.json"

var _fails := 0
var _main: Node
var _player: CharacterBody3D
var _start_at: Vector3


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(SAVE.get_base_dir())
	for f in [SAVE, SAVE + ".bak", SAVE + ".day.bak"]:   # senza il file si ripartirebbe da una copia
		DirAccess.remove_absolute(f)
	var save_game: Node = root.get_node("SaveGame")
	save_game.path = SAVE
	save_game.enabled = true
	change_scene_to_file("res://game/main/main.tscn")
	while current_scene == null:
		await process_frame
	_main = current_scene
	_player = _main.get_node("Player")
	while _player.process_mode == Node.PROCESS_MODE_DISABLED:
		await process_frame
	await _frames(10)
	_start_at = _player.global_position
	await _way_and_length()
	await _training_dummy()
	await _from_target()
	await _breaks_a_blow()
	await _swing_and_trail()
	await _wall()
	await _against_a_bite()
	await _flash()
	await _pays()
	await _along_a_line()
	await _held_archer()
	await _embers()
	await _control_back()
	await _remembered()
	await _vigor()
	await _walk_and_run()
	await _button()
	print("DODGE ok" if _fails == 0 else "DODGE %d errori" % _fails)
	quit(0 if _fails == 0 else 1)


## Col joystick a destra va a destra, 3–3,6 m; i primi 0,35 s i colpi non arrivano, dopo sì; una seconda subito dopo no.
func _way_and_length() -> void:
	var health: Node = _player.health
	Input.action_press(&"move_right")
	_player.dodge()
	Input.action_release(&"move_right")
	await _frames(6)
	health.damage(20.0, _player.global_position + Vector3.RIGHT)
	_check(health.health == health.max_health, "mentre rotola il colpo non arriva")
	_check(_player.dodge_left() > 1.0, "la ricarica corre (%.2f s)" % _player.dodge_left())
	await _frames(24)                  # un quarto passa al rallentatore: il colpo di prima è schivato
	health.damage(20.0, _player.global_position + Vector3.RIGHT)
	_check(health.health < health.max_health, "dopo 0,4 s il colpo arriva")
	health.reset()
	await _frames(20)
	var gone := _player.global_position - _start_at
	_check(gone.x > 2.9 and gone.x < 3.7 and absf(gone.z) < 0.2, "va dove dice il joystick, %.2f m" % gone.x)
	var there := _player.global_position
	_player.dodge()
	await _frames(12)
	_check(there.distance_to(_player.global_position) < 0.1, "prima che torni non riparte")
	await _frames(30)
	_check(_player.dodge_left() == 0.0 and _player.is_free(), "dopo 1,2 s è pronta e il PG è libero")


## Il manichino della base non ruba il posto a nessuno: a mani nude non si aggancia da solo, con l'arma sì, e appena c'è un
## nemico vero, anche più lontano, si passa a lui.
func _training_dummy() -> void:
	_player.hold_item(null)
	var dummy := await _dummy(Vector3(0.0, 0.0, -2.0))
	await _frames(10)
	_check(_player.enemy_target == null, "a mani nude il manichino non si aggancia")
	_player.hold_item(load("res://data/items/weapons/weapon_spear_base.tres"))
	await _frames(10)
	_check(_player.enemy_target == dummy.get_node("Health"), "con la lancia sì")
	var wolf: Node3D = load("res://game/world/enemies/wolf.tscn").instantiate()
	wolf.process_mode = Node.PROCESS_MODE_DISABLED   # basta che ci sia
	_main.map.add_child(wolf)
	wolf.global_position = _player.global_position + Vector3(0.0, 0.0, 4.5)
	await _frames(10)
	_check(_player.enemy_target == wolf.get_node("Health"), "col lupo più lontano si passa al lupo")
	wolf.free()
	dummy.queue_free()
	_player.hold_item(null)
	await _frames(5)


## Senza joystick: via dal nemico agganciato.
func _from_target() -> void:
	var dummy := await _dummy(Vector3(0.0, 0.0, -2.0))
	_player.set_enemy_target(dummy.get_node("Health"), true)
	var before := _flat(dummy.global_position - _player.global_position).length()
	_player.dodge()
	await _frames(45)
	var after := _flat(dummy.global_position - _player.global_position).length()
	_check(after - before > 2.8, "col joystick fermo si allontana dal bersaglio (%.2f → %.2f m)" % [before, after])
	dummy.queue_free()
	await _frames(40)


## Un colpo a metà si lascia: l'impatto non arriva più e subito dopo si attacca di nuovo.
func _breaks_a_blow() -> void:
	var dummy := await _dummy(Vector3(0.0, 0.0, -1.2))
	var foe: Node = dummy.get_node("Health")
	_player.hold_item(load("res://data/items/weapons/weapon_sword_steel.tres"))
	_player.set_enemy_target(foe, true)
	_player.attacking = true
	await _frames(12)
	_check(_player.model.is_striking(), "il colpo è partito")
	_player.attacking = false
	_player.dodge()
	await _frames(50)
	_check(foe.health == foe.max_health, "schivando prima dell'impatto il colpo non arriva")
	_check(_player.is_free(), "finita la schivata è libero")
	await _frames(30)
	_player.attacking = true
	await _frames(6)
	_player.attacking = false
	for i in 150:
		await physics_frame
		if foe.health < foe.max_health:
			break
	_check(foe.health < foe.max_health, "e può colpire di nuovo")
	await _until_free()
	_player.hold_item(null)
	dummy.queue_free()
	await _frames(5)


## Fruscio e scia di ogni arma: un fruscio per colpo, appena prima dell'impatto, anche a vuoto; la scia c'è all'impatto e poi
## sparisce. Schivando prima, niente fruscio e niente scia.
func _swing_and_trail() -> void:
	var sight: float = _player.target_range
	_player.target_range = 0.0
	var trail: Node3D = _player._trail
	for id: String in ["weapon_sword_steel", "weapon_spear_base", "weapon_axe_war"]:
		_to_start()
		_player.hold_item(load("res://data/items/weapons/%s.tres" % id))
		await _frames(80)
		_player.runes.streak = 0           # dal primo colpo della sua catena
		var action: Resource = _player.held.action
		var heard: Array = []
		var playing: Array = []
		var listen := func(node: Node) -> void:
			if node is AudioStreamPlayer3D and node.stream == action.swing_sound:
				heard.append(Engine.get_physics_frames())
				playing.append(node)
		node_added.connect(listen)
		_player.attacking = true
		await _frames(2)
		_player.attacking = false
		var from := Engine.get_physics_frames() - 1
		await _frames(roundi(action.seconds(action.chain_from, action.impact_time) * 60.0))
		_check(trail.visible and trail.mesh.get_surface_count() == 1, "%s: scia all'impatto, un disegno solo" % id)
		await _until_free()
		await _frames(20)
		var at: float = (heard[0] - from) / 60.0 if heard else -1.0
		_check(heard.size() == 1 and absf(at - action.seconds(action.chain_from, action.swing_at)) < 0.06,
				"%s: un fruscio a %.2f s (impatto a %.2f)" % [id, at, action.seconds(action.chain_from, action.impact_time)])
		_check(not trail.visible and not trail.is_processing(), "%s: la scia sparisce" % id)
		playing.clear()
		_player.attacking = true
		await _frames(4)
		_player.attacking = false
		_player.dodge()
		await _frames(50)
		_check(playing.all(func(one: Variant) -> bool: return not is_instance_valid(one)) and not trail.visible, "%s: schivando prima niente fruscio né scia" % id)
		node_added.disconnect(listen)
	_player.hold_item(null)
	_player.target_range = sight
	await _frames(60)


func _wall() -> void:
	_to_start()
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(0.4, 4.0, 6.0)
	wall.add_child(shape)
	_main.map.add_child(wall)
	wall.global_position = _player.global_position + Vector3.RIGHT * 1.4
	await _frames(3)
	Input.action_press(&"move_right")
	_player.dodge()
	Input.action_release(&"move_right")
	await _frames(45)
	_check(_player.global_position.x < wall.global_position.x, "un muro la ferma")
	wall.queue_free()
	await _frames(40)


## Il morso vero di un lupo: schivato quando parte, non prende.
func _against_a_bite() -> void:
	_to_start()
	_main.map.get_node("FirstWolves").free()   # le armi prese qui chiamano i lupi della base: la schivata si allontanerebbe da loro
	for other in get_nodes_in_group(&"enemies"):
		other.free()
	var wolf: Node3D = load("res://game/world/enemies/wolf.tscn").instantiate()
	_main.map.add_child(wolf)
	wolf.global_position = _player.global_position + Vector3(0.0, 0.0, -4.0)
	wolf.home = wolf.global_position
	wolf._moves._moves = wolf.data.moves.filter(func(m: Resource) -> bool: return m.id == &"bite")   # il balzo parte da più lontano
	_player.health.reset()
	for i in 240:
		await physics_frame
		if wolf.state == 2:            # Enemy.State.ATTACK
			break
	_check(wolf.state == 2, "il lupo morde")
	_player.dodge()
	await _frames(36)
	_check(_player.health.health == _player.health.max_health, "schivato in tempo il morso va a vuoto")
	wolf.queue_free()
	await _frames(90)


## Ogni colpo in mischia si legge: almeno READ secondi, il lampo sul nemico e l'anello sul pulsante che si stringono insieme.
func _flash() -> void:
	var button: Control = _main.get_node("Hud").get_node("%DodgeButton").get_child(0)
	for id: String in ["wolf", "draugr", "raider", "draugr_axe"]:
		_player.health.reset()
		var foe := await _foe(id, 1.5)
		var from := Engine.get_physics_frames()
		var lit := 0
		var last := 2.0
		var closes := true
		while foe.blow_left() < INF and Engine.get_physics_frames() - from < 120:
			await process_frame
			if foe._sign.visible and button.closing >= 0.0:
				lit += 1
				closes = closes and button.closing <= last
				last = button.closing
			await physics_frame
			if foe._moves._strikes.is_empty():
				break
			if _player.health.health < _player.health.max_health:   # di una serie basta il primo: due di fila ammazzano
				break
		var waited := (Engine.get_physics_frames() - from) / 60.0
		_check(waited >= 0.58, "%s: il colpo si legge per %.2f s" % [id, waited])
		_check(lit >= 30 and closes and last < 0.12, "%s: lampo e pulsante accesi per %.2f s, fino al colpo (%.2f)" % [id, lit / 60.0, last])
		foe.free()
		await _frames(4)
	await process_frame
	_check(button.closing < 0.0, "senza colpi in arrivo il pulsante è spento")


## Schivato davvero: chi ha colpito perde l'equilibrio in avanti, poi si rimette in guardia ma resta scoperto per WINDOW secondi, e
## il primo colpo del PG fa la metà in più.
func _pays() -> void:
	var happened: Signal = load("res://game/systems/events/game_events.gd").happened
	_player.hold_item(load("res://data/items/weapons/weapon_sword_steel.tres"))
	for id: String in ["wolf", "draugr", "raider", "bear"]:
		_player.health.reset()
		var foe := await _foe(id, 1.5, -1, &"swipe" if id == "bear" else &"")
		var plain: float = _player.runes.against(foe.health)
		while foe.blow_left() > 0.3:
			await physics_frame
		var wins := [0]
		var count := func(what: StringName, _of: StringName) -> void: wins[0] += 1 if what == &"dodged" else 0
		happened.connect(count)
		_player.dodge()
		while foe._open_left <= 0.0 and foe.blow_left() < INF:
			await physics_frame
		var from := foe.global_position
		var leans := 0.0
		for i in 30:
			await physics_frame
			leans = maxf(leans, foe._sway.get_angle())
		var gone := _flat(foe.global_position - from).length()
		_check(gone > 0.3 and gone < 1.0, "%s: il colpo a vuoto se lo porta avanti di %.2f m" % [id, gone])
		_check(foe._anim.current_animation == &"moves/stumble" if foe.stumble else leans > 0.2, "%s: perde l'equilibrio (%s, %.0f°)" % [id, foe._anim.current_animation, rad_to_deg(leans)])
		_check(wins[0] == 1 and _player.health.health == _player.health.max_health, "%s: schivato (%d)" % [id, wins[0]])
		_check(is_equal_approx(_player.runes.against(foe.health), plain * 1.5), "%s: il prossimo colpo fa la metà in più" % id)
		var free := 0
		var rooted := 30                   # fotogrammi dalla schivata a quando si rimette in guardia
		while foe.blow_left() == INF and free < 400:
			await physics_frame
			free += 1
			if foe.state == 2:             # Enemy.State.ATTACK
				rooted += 1
		_check(rooted < 90, "%s: dopo %.2f s è di nuovo in guardia" % [id, rooted / 60.0])
		_check(free >= 100 and free < 400, "%s: poi per %.2f s non colpisce" % [id, free / 60.0])
		happened.disconnect(count)
		foe.free()
		await _frames(90)
	_player.hold_item(null)


## Carica e freccia: col joystick fermo si esce di lato, e chi se ne toglie prima ha schivato lo stesso.
func _along_a_line() -> void:
	for id: String in ["bear", "archer"]:
		_player.health.reset()
		var foe := await _foe(id, 6.0, 5 if id == "bear" else 4)
		var line: Vector3 = foe._moves.line()
		while foe.blow_left(true) > 0.3 and foe.blow_left() < INF:
			await physics_frame
		var from := _player.global_position
		_player.dodge()
		await _frames(45)
		var gone := _flat(_player.global_position - from).normalized()
		_check(absf(gone.dot(line)) < 0.2, "%s: si esce di lato (%.2f)" % [id, absf(gone.dot(line))])
		_check(_player.health.health == _player.health.max_health and _player._slipped, "%s: schivato" % id)
		foe.free()
		await _frames(80)


## La freccia è già per aria quando un urlo ferma chi l'ha tirata: schivarla vale, anche rotolando nella sua direzione (non lo
## riprende più avanti), e lui è già scoperto così.
func _held_archer() -> void:
	_player.health.reset()
	var foe := await _foe("archer", 9.0, 4)
	while not is_instance_valid(foe._moves._arrow) and foe.state == 2:   # Enemy.State.ATTACK
		await physics_frame
	foe.hold(3.0)
	_player.dodge()
	await _frames(45)
	_check(_player._slipped and _player.health.health == _player.health.max_health, "arciere fermato: la sua freccia si schiva")
	_check(foe.state == 2 and foe._held > 0.0 and foe._open_left <= 0.0, "e lui resta fermo, senza altro")
	foe.free()
	await _frames(80)


## Braci rimaste a terra: rotolarci sopra non è schivare un colpo (niente premio), e chi ci resta si scotta.
func _embers() -> void:
	_player.health.reset()
	var foe := await _foe("archer", 9.0, 4)
	foe.hold(30.0)
	var move: Resource = load("res://data/crypts/moves/swathed_fling.tres").duplicate()
	move.stay_damage = 5.0
	foe._moves._leave_on_ground(load("res://game/systems/combat/telegraph.gd").circle(_main.map, _player.global_position, 8.0, 0.05), move)
	await _frames(20)
	_player.dodge()                        # mezzo secondo fra una scottatura e l'altra: la prima cade nella capriola
	await _frames(24)
	_check(not _player._slipped and _player.health.health == _player.health.max_health, "braci: rotolandoci sopra non scottano, e non è una schivata riuscita")
	await _frames(40)
	_check(_player.health.health < _player.health.max_health, "braci: chi ci resta si scotta")
	foe.free()
	_player.health.reset()
	await _frames(80)


## Un nemico solo davanti al PG a `away` metri, all'inizio del suo colpo (di forma `shape`, −1 = qualunque; o la mossa `move`).
func _foe(id: String, away: float, shape := -1, move := &"") -> Node3D:
	_to_start()
	var foe: Node3D = load("res://game/world/enemies/%s.tscn" % id).instantiate()
	foe.data = foe.data.duplicate()
	foe.data.moves = foe.data.moves.duplicate()    # `duplicate()` lascia l'elenco in comune con gli altri nemici uguali
	if shape >= 0:
		foe.data.moves.assign(foe.data.moves.filter(func(m: Resource) -> bool: return m.shape == shape))
	if move:
		foe.data.moves.assign(foe.data.moves.filter(func(m: Resource) -> bool: return m.id == move))
	_main.map.add_child(foe)
	for k in 16:                           # il focolare è lì accanto: da una parte senza niente in mezzo
		foe.global_position = _player.global_position + Vector3(0.0, 0.0, -away).rotated(Vector3.UP, k * TAU / 16.0)
		await physics_frame
		foe._player = _player
		if foe.sees_prey() and not foe.test_move(foe.global_transform, _flat(_player.global_position - foe.global_position) * 0.7):
			break
	foe.home = foe.global_position
	foe.look_at(foe.global_position - _flat(_player.global_position - foe.global_position))
	foe.hunt()
	foe._moves._ready_at.clear()           # la prima mossa pesante aspetterebbe un poco
	_player.set_enemy_target(foe.get_node("Health"), true)
	for i in 600:
		await physics_frame
		if foe.blow_left() < INF:
			break
	return foe


## Finito lo spostamento i comandi tornano subito, se il joystick o Attacco li chiedono; senza, la capriola finisce la sua posa.
func _control_back() -> void:
	_to_start()
	var sight: float = _player.target_range
	_player.target_range = 0.0         # il lupo della base non lo tira a sé
	await _frames(80)
	Input.action_press(&"move_left")
	_player.dodge()
	var free_at := await _frames_to_free()
	_check(free_at <= 31, "joystick tenuto: libero dopo %d fotogrammi (al massimo 31)" % free_at)
	var there := _player.global_position
	await _frames(12)
	Input.action_release(&"move_left")
	_check(_flat(_player.global_position - there).length() > 0.35, "e cammina subito (%.2f m in 0,2 s)" % _flat(_player.global_position - there).length())
	await _frames(80)
	_player.dodge()
	free_at = await _frames_to_free()
	_check(free_at > 31, "joystick fermo: la clip finisce (%d fotogrammi)" % free_at)
	await _frames(80)
	_player.hold_item(load("res://data/items/weapons/weapon_sword_steel.tres"))
	_player.dodge()
	await _frames(5)
	_player.attacking = true
	for i in 40:
		if _player._dodge_left <= 0.0 and _player._looping:
			free_at = i + 5
			break
		await physics_frame
	_check(free_at <= 32 and _player.model.is_striking(), "Attacco tenuto: il colpo parte dopo %d fotogrammi" % free_at)
	_player.attacking = false
	await _until_free()
	await _frames(20)
	_check(_player.model.held_model() != null and _player.is_free(), "e alla fine la spada è in mano e il PG è libero")
	_player.target_range = sight


## Una schivata chiesta troppo presto parte appena può (0,25 s), una chiesta prima si dimentica; mai dopo la morte, a comandi
## fermi o lasciati.
func _remembered() -> void:
	var times := [0]
	var count := func(_wait: float) -> void: times[0] += 1
	_player.dodged.connect(count)
	_to_start()
	await _rest()
	_player.dodge()
	await _frames(30)
	_player.dodge()                    # mancano 0,7 s: troppo presto
	await _frames(60)
	_check(times[0] == 1, "chiesta 0,7 s prima: dimenticata")
	_player.dodge()
	await _frames(60)
	_player.dodge()                    # mancano 0,2 s
	_check(times[0] == 2, "chiesta 0,2 s prima: per ora aspetta")
	await _frames(16)
	_check(times[0] == 3, "e parte da sola appena può")
	for how: String in ["comandi lasciati", "comandi fermi"]:
		await _rest()
		times[0] = 0
		_player.dodge()
		await _frames(62)
		_player.dodge()
		match how:
			"comandi lasciati":
				_player.release_buttons()
			"comandi fermi":
				_player.frozen = true
		await _frames(20)
		_player.frozen = false
		await _frames(20)
		_check(times[0] == 1, "%s: quella in attesa non parte più" % how)
	_player.dodged.disconnect(count)
	_check(_player.is_free(), "e il PG è libero")


## Tre tacche: rotolando di continuo se ne fanno tre, la quarta no finché non ne torna una; toccando lo stesso il pulsante lo dice.
## Un colpo schivato davvero rende la sua.
func _vigor() -> void:
	var button: Control = _main.get_node("Hud").get_node("%DodgeButton").get_child(0)
	var times := [0, 0]
	var count := func(_wait: float) -> void: times[0] += 1
	var refused := func() -> void: times[1] += 1
	_player.dodged.connect(count)
	_player.out_of_vigor.connect(refused)
	_to_start()
	await _rest()
	_check(_player.vigor() == _player.VIGOR and button.filled == _player.VIGOR, "riposato: %d tacche piene" % _player.VIGOR)
	for i in 5 * 60:                   # cinque secondi a premere sempre
		_player.dodge()
		await physics_frame
	_check(times[0] == 4, "in 5 s di pressioni continue rotola %d volte (prima cinque)" % times[0])
	_check(times[1] > 0, "e quando non ne ha più lo dice")
	_player.release_buttons()
	await _rest()
	var before: int = times[0]
	for i in _player.VIGOR:
		_player.dodge()
		await _frames(75)
	_check(times[0] - before == _player.VIGOR and _player.vigor() < 1.0 + 75.0 / 60.0 / _player.VIGOR_BACK, "tre di fila: resta con %.2f tacche" % _player.vigor())
	await _rest()
	_player.health.reset()
	var foe := await _foe("wolf", 1.5)
	while foe.blow_left() > 0.3:
		await physics_frame
	_player.dodge()
	await _frames(20)
	_check(_player._slipped and _player.vigor() == _player.VIGOR, "schivato davvero un morso: la tacca torna subito (%.2f)" % _player.vigor())
	foe.free()
	_player.dodged.disconnect(count)
	_player.out_of_vigor.disconnect(refused)


## Finché il vigore non è di nuovo tutto.
func _rest() -> void:
	await _until_free()
	await _frames(90)
	for i in 900:
		if _player.vigor() >= _player.VIGOR:
			return
		await physics_frame


func _frames_to_free() -> int:
	for i in 90:
		if _player.is_free():
			return i
		await physics_frame
	return 90


## Pulsante e tasto dell'HUD: grandi abbastanza e collegati.
func _button() -> void:
	_to_start()
	await _rest()
	var holder: Control = _main.get_node("Hud").get_node("%DodgeButton") if _main.get_node("Hud").has_node("%DodgeButton") else null
	_check(holder != null and holder.size.x >= 72.0 and holder.is_visible_in_tree(), "pulsante della schivata grande almeno 72 px")
	var times := [0]
	_player.dodged.connect(func(_wait: float) -> void: times[0] += 1)
	(holder.get_child(0) as Button).pressed.emit()
	_check(times[0] == 1, "toccato: rotola")
	await _frames(90)
	var key := InputEventKey.new()
	key.keycode = KEY_ALT
	key.pressed = true
	Input.parse_input_event(key)
	await _frames(3)
	_check(times[0] == 2, "Alt: rotola")
	await _frames(60)
	_player.dodge()                    # troppo presto dopo Alt: resta in attesa, e intanto muore
	_player.health.damage(10000.0)
	var before: int = times[0]
	_player.dodge()
	await _frames(20)
	_check(times[0] == before, "da morto no, nemmeno quella in attesa")


## Da tastiera si cammina, con Maiusc tenuto si corre (e non si rotola); il joystick spinto a fondo corre da solo.
func _walk_and_run() -> void:
	_to_start()
	await _frames(90)
	var rolls := [0]
	_player.dodged.connect(func(_wait: float) -> void: rolls[0] += 1)
	_key(KEY_D, true)
	await _frames(30)
	_check(absf(_pace() - _player.model.body.walk_speed) < 0.1, "tasto di direzione: cammina (%.2f m/s)" % _pace())
	_key(KEY_SHIFT, true)
	await _frames(20)
	_check(absf(_pace() - _player.speed) < 0.1, "con Maiusc tenuto: corre (%.2f m/s)" % _pace())
	_key(KEY_SHIFT, false)
	await _frames(20)
	_check(absf(_pace() - _player.model.body.walk_speed) < 0.1, "lasciato Maiusc: di nuovo al passo (%.2f m/s)" % _pace())
	_key(KEY_D, false)
	await _frames(20)
	Input.action_press(&"move_left")
	await _frames(30)
	_check(absf(_pace() - _player.speed) < 0.1, "joystick a fondo: corre (%.2f m/s)" % _pace())
	Input.action_release(&"move_left")
	_check(rolls[0] == 0, "Maiusc non rotola più")


func _pace() -> float:
	return Vector2(_player.velocity.x, _player.velocity.z).length()


func _key(code: Key, down: bool) -> void:
	var key := InputEventKey.new()
	key.keycode = code
	key.physical_keycode = code
	key.pressed = down
	Input.parse_input_event(key)


func _dummy(offset: Vector3) -> Node3D:
	_to_start()
	var dummy: Node3D = load("res://game/world/dummy/training_dummy.tscn").instantiate()
	_main.map.add_child(dummy)
	dummy.global_position = _player.global_position + offset
	await _frames(4)
	return dummy


func _to_start() -> void:
	_player.global_position = _start_at
	_player.velocity = Vector3.ZERO


func _until_free() -> void:
	for i in 240:
		if _player.is_free():
			return
		await physics_frame


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _check(ok: bool, what: String) -> void:
	print(("  ok  " if ok else "  NO  ") + what)
	if not ok:
		_fails += 1
