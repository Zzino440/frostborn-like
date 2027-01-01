extends SceneTree
## Prova headless delle cripte (docs/dungeon.md → «Cripte»): la scala in ognuna delle sei terre, lontana dall'arrivo e raggiungibile; si
## scende e si risale e la terra è com'era; un PG-robot la finisce (sigillo una volta sola, baule, luce in fondo); ogni morto col nome
## combatte a modo suo; chi muore lì sotto ritrova il sacco nella terra.
## Uso: timeout 170 godot --headless --path . --fixed-fps 60 --script tools/godot/test_crypts.gd [-- parte]
## Esce con 0 se tutto passa (riga finale `CRYPTS ok`), 1 altrimenti.

const LANDS := ["pine_forest", "stone_field", "dark_wood", "rock_gorge", "dead_forest", "iron_peaks"]
const CLEAR := 20.0
const CALLS := 0                       ## CryptDeadData.Attitude: qui i nomi delle classi del gioco non ci sono ancora
const EMBERS := 1
const LEAPS := 2
const DRINKS := 3
const SHIELD := 4
const TWINS := 5

var _bad := 0
var _main: Node
var _player: CharacterBody3D
var _log: GDScript
var _bars: Array = []


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print("  ok  " if ok else "  NO  ", what)
	if not ok:
		_bad += 1


func _run() -> void:
	var save_game: Node = root.get_node("SaveGame")
	save_game.path = "user://test_crypts/character.json"
	save_game.enabled = false
	change_scene_to_file("res://game/main/main.tscn")
	while current_scene == null:
		await process_frame
	_main = current_scene
	_player = _main.get_node("Player")
	while _player.process_mode == Node.PROCESS_MODE_DISABLED:
		await process_frame
	Engine.max_fps = 0
	_log = load("res://game/world/crypt/crypt_log.gd")
	load("res://game/systems/events/game_events.gd").boss_started.connect(func(enemy: Node3D) -> void: _bars.append(enemy.health.display_name))
	var only := OS.get_cmdline_user_args()
	if only.is_empty() or "odds" in only:
		_when()
	if only.is_empty() or "lands" in only:
		await _in_every_land()
	if only.is_empty() or "run" in only:
		await _whole_run()
	if only.is_empty() or "dead" in only:
		await _every_dead()
	if only.is_empty() or "death" in only:
		await _dying_inside()
	print("CRYPTS ok" if _bad == 0 else "CRYPTS NO: %d" % _bad)
	quit(1 if _bad else 0)


## La prima visita niente, la seconda sicura, poi quasi due su tre; nessun nome due volte finché non si sono visti tutti.
func _when() -> void:
	var saga: Node = root.get_node("Saga")
	var forest: Resource = load("res://data/places/place_pine_forest.tres")
	var key := "place:%s" % forest.id
	saga.tallies[key] = 0
	_check(not range(40).any(func(_i: int) -> bool: return _log.hides_one(forest)), "prima visita: nessuna cripta")
	saga.tallies[key] = 1
	_check(range(40).all(func(_i: int) -> bool: return _log.hides_one(forest)), "seconda visita: c'è di sicuro")
	saga.tallies[key] = 4
	var times := range(600).filter(func(_i: int) -> bool: return _log.hides_one(forest)).size()
	_check(times > 300 and times < 420, "poi quasi due volte su tre: %d su 600" % times)
	_check(not _log.hides_one(load("res://data/places/place_barrow_hunter.tres")) and not _log.hides_one(load("res://data/places/place_base.tres")), "mai nei tumuli né a casa")
	saga.tallies.erase(key)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var count: int = _log.everyone().size()
	var met := {}
	for i in count:
		met[_log.pick(rng).id] = true
	_check(count == 12 and met.size() == count, "%d morti col nome, ognuno una volta prima di ricominciare" % count)
	_check(_log.pick(rng).id != met.keys()[-1], "e ricominciando non tocca all'ultimo")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(_log._save()))
	var before: Array = _log.met.duplicate()
	_log._load({})
	_check(_log.met.is_empty(), "partita nuova: nessuno incontrato")
	_log._load(saved)
	_check(_log.met == before, "chi si è incontrato resta nel salvataggio")
	_log._load({})


func _in_every_land() -> void:
	_log.always = true
	for id: String in LANDS:
		for n in 2:
			await _load(id)
			await _frames(3)
			var doors := _doors()
			if doors.size() != 1:
				_check(false, "%s: %d scale" % [id, doors.size()])
				continue
			var door: Node3D = doors[0]
			var spawn: Vector3 = _main.map.get_node("SpawnPoint").global_position
			var away := _flat(door.global_position - spawn)
			var step: Vector3 = door.get_node("Doorstep").global_position
			var props: Node = _main.map.get_node("Props")
			var open: Dictionary = props._open
			var square := Vector2i(roundi(step.x), roundi(step.z))
			var reachable := open.is_empty() or [Vector2i.ZERO, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN].any(func(d: Vector2i) -> bool: return open.has(square + d))
			if not reachable:
				print("       il gradino %s non è fra le caselle raggiungibili" % step)
			_check(away >= CLEAR and reachable and _free(step), "%s: la scala c'è, a %.0f m dall'arrivo, e ci si arriva" % [id, away])
	_log.always = false


## Il PG ci sta in piedi?
func _free(at: Vector3) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	var body := CylinderShape3D.new()
	body.radius = 0.4
	body.height = 1.0
	query.shape = body
	query.collision_mask = 1
	query.exclude = [_player.get_rid()]
	query.transform = Transform3D(Basis(), at + Vector3.UP * 1.2)
	for hit in _main.get_world_3d().direct_space_state.intersect_shape(query, 4):
		if hit.collider and not hit.collider.get_class().contains("Terrain"):
			print("       sul gradino c'è %s" % hit.collider.get_path())
			return false
	return true


func _load(id: String) -> void:
	_main.map.free()
	_main._load_place(load("res://data/places/place_%s.tres" % id))
	_main._set_playing(true)
	_player.shield(INF)
	await _drawn()


## La minimappa nasconde la terra finché non l'ha ripresa dall'alto: senza schermo i fotogrammi glieli si dà a mano.
func _drawn() -> void:
	for i in 2:
		await process_frame
		RenderingServer.frame_post_draw.emit()
	await process_frame


func _doors() -> Array:
	return _main.map.find_children("*", "StaticBody3D", true, false).filter(func(n: Node) -> bool: return n.has_method(&"go_down"))


## Com'è la terra: posto, visibilità e modo di ogni nodo che le appartiene.
func _portrait(map: Node) -> Dictionary:
	var out := {}
	for node in map.get_children():
		if node.name != &"Below" and not (node is AudioStreamPlayer3D or node is SubViewport):   # suoni a perdere, ripresa della minimappa
			out[node.name] = [node.process_mode, node.visible if node is Node3D else true]
	for enemy in map.get_node("Props/Enemies").get_children():
		if enemy is AudioStreamPlayer3D:       # il ringhio di uno di loro, che finisce da sé
			continue
		out[enemy.get_path()] = [enemy.global_position, enemy.state, enemy.health.health]
	return out


func _same(before: Dictionary, after: Dictionary) -> bool:
	var changed := before.keys().filter(func(key: Variant) -> bool: return not after.has(key) or after[key] != before[key])
	for key: Variant in changed:
		print("       cambiato %s: %s → %s" % [key, before[key], after.get(key)])
	var added := after.keys().filter(func(key: Variant) -> bool: return not before.has(key))
	for key: Variant in added:
		print("       nuovo %s: %s" % [key, after[key]])
	return changed.is_empty() and added.is_empty()


## Quello della terra che da sotto si vede, si muove o si trova ancora. La musica no: sfuma, poi tace.
func _left_over(map: Node) -> Array:
	var out := []
	for node in map.find_children("*", "", true, false):
		if map.get_node("Below").is_ancestor_of(node) or node == map.get_node("Below") or map.get_node("Music").is_ancestor_of(node) or node == map.get_node("Music"):
			continue
		if (node is VisualInstance3D and node.is_visible_in_tree()) or (node.can_process() and (node.is_processing() or node.is_physics_processing())):
			out.append(node.name)
	return out + _crowds(map).keys()


## Chi, della terra, sta nei gruppi che il giocatore, i nemici e la minimappa passano in rassegna: il posto nell'albero e quanti gruppi.
func _crowds(map: Node) -> Dictionary:
	var out := {}
	for group in map.find_children("*", "CryptEntrance", true, false)[0].CROWDS:
		for node in get_nodes_in_group(group):
			if map.is_ancestor_of(node) and not map.get_node("Below").is_ancestor_of(node):
				out["%s %s" % [group, map.get_path_to(node)]] = true
	return out


## La musica di sottofondo di questa mappa si sente (non è in pausa).
func _sounds(map: Node) -> bool:
	return map.get_node("Music").get_children().any(func(p: AudioStreamPlayer) -> bool: return p.playing and not p.stream_paused)


## Il PG-robot: scende, risale, riscende, la finisce, esce dalla luce in fondo.
func _whole_run() -> void:
	var progress: Node = root.get_node("Progress")
	_log.always = true
	await _load("pine_forest")
	var map: Node = _main.map
	for enemy in map.get_node("Props/Enemies").get_children():
		if enemy is CharacterBody3D:           # fermi da subito: uno che si accorge del robot cambia stato e gli ruba il pulsante
			enemy.set_physics_process(false)
	await _frames(20)
	var door: Node3D = _doors()[0]
	var way: Vector3 = door.get_node("Way").global_position
	_player.global_position = door.get_node("Doorstep").global_position + Vector3.UP * 0.2
	await _frames(12)
	_check(_log.seen_at(_main.place) == 1, "avvicinandosi la si scopre")
	_check(_player.container == door.get_node("Way/Loot"), "davanti alla porta il pulsante la offre")
	if _player.container != door.get_node("Way/Loot"):
		print("       offre %s, bersaglio %s, a %.2f m, zaino %s" % [_player.container, _player.target, _flat(_player.global_position - way), _player.is_free()])
	var hud: Node = _main.get_node("Hud")
	_check(hud.get_node("%GatherVerb").text == "Scendi", "e dice «Scendi»")
	var before := _portrait(map)
	var crowds := _crowds(map)
	await door.go_down(_player)
	var crypt: Node = door.crypt
	_check(crypt != null and _player.global_position.z > 390.0 and _player.global_position.y > 2.0, "si scende in cima alla scala")
	_check(get_first_node_in_group(&"game_map") == crypt and not map.get_node("Props").visible, "la terra dorme, la mappa è la cripta")
	_check(root.get_camera_3d().environment != null, "la camera ha il buio di sotto")
	var left := _left_over(map)
	_check(left.is_empty() and get_first_node_in_group(&"ambience") == crypt.get_node("Ambience"), "della terra non resta niente: né in vista, né in moto, né da agganciare, né il suo cielo %s" % [left])
	_check(crypt.rooms.size() == 4, "ingresso, due stanze e la sala: %d" % crypt.rooms.size())
	await door.come_up()
	await _drawn()
	_check(_same(before, _portrait(map)), "si risale: la terra è com'era")
	_check(_flat(_player.global_position - way) < 3.0 and get_first_node_in_group(&"game_map") == map, "davanti alla porta")
	_check(root.get_camera_3d().environment == null and not crypt.visible, "con la luce di fuori")
	_check(crowds == _crowds(map), "e chi si aggancia o sta sulla minimappa è di nuovo quello di prima")
	await door.go_down(_player)
	_player.shield(INF)
	_check(door.crypt == crypt and crypt.here == 0, "si riscende nella stessa cripta")
	var foe: Node = crypt.find_children("*", "Enemy", true, false)[0]
	var events: GDScript = load("res://game/systems/events/game_events.gd")
	events.boss_started.emit(foe)
	await _frames(90)
	events.boss_ended.emit(foe, true)
	await _frames(700)
	_check(not _sounds(map) and _sounds(crypt), "finito uno scontro sotto suona solo la musica di sotto")
	var seals: int = progress.seals_of(1)
	for i in crypt.rooms.size() - 1:
		var room = crypt.rooms[i]
		await _go(room.global_position)
		await _frames(4)
		_check(not crypt.rooms[i + 1].visible and not crypt.rooms[i + 1].present, "oltre la porta chiusa non c'è niente")
		for enemy in room.enemies:
			enemy.health.damage(100000.0)
		if not room.spot("1").is_empty():
			await _solve(crypt, room, i)
		await _seconds(3.0)
		await _open(crypt.doors[i])
		_check(crypt.here == i and crypt._way_open(i) and crypt.rooms[i + 1].visible, "stanza %d (%s): passata" % [i, room.name])
		await _go(room.to_global(room.at(room.exit_cell)))
	var vault = crypt.vault
	await _go(vault.global_position + Vector3(0, 0, -0.4))
	await _frames(6)
	_check(not crypt._grate.is_open and crypt.doors.size() == crypt.rooms.size() - 1, "la grata si chiude alle spalle")
	await _go(vault.global_position + Vector3(0, 0, -5.0))
	await _seconds(7.0)
	_check(vault.dead.is_up() and vault.dead.bodies[0].visible, "il morto si alza: %s" % vault.dead.who.title)
	_check(progress.seals_of(1) == seals, "il sigillo non c'è ancora")
	for i in 12:
		for body in vault.dead.bodies:
			if is_instance_valid(body):
				body.health.damage(1.0e6, _player.global_position)
		await _frames(10)
	await _seconds(4.5)
	_check(progress.seals_of(1) == seals + 1, "caduto: un pezzo di sigillo, uno solo")
	_check(_log.seen_at(_main.place) == 2, "la mappa del mondo sa che è vuota")
	var chests: Array = vault.find_children("*", "StaticBody3D", true, false).filter(func(n: Node) -> bool: return n.has_method(&"open_lid"))
	_check(chests.size() == 1 and vault.loot.size() >= 3, "il suo baule sale dal pavimento: %s" % ", ".join(vault.loot.keys().map(func(item: Resource) -> String: return "%s ×%d" % [item.display_name, vault.loot[item]])))
	_check(crypt._grate.is_open, "la grata dietro si riapre")
	await _open(vault.door)
	_check(vault.door.is_open, "la porta in fondo si apre")
	await _go(vault.to_global(vault.at(vault.exit_cell)))
	await _go(vault.to_global(vault.way_out))
	await _seconds(2.5)
	await _drawn()
	_check(_flat(_player.global_position - way) < 3.0 and map.get_node("Props").visible, "dalla luce in fondo si esce davanti alla porta")
	_check(_same(before, _portrait(map)), "e la terra è ancora com'era")
	_log.always = false


func _solve(crypt: Node, room: Node, i: int) -> void:
	var stones: Array = room.get_children().filter(func(n: Node) -> bool: return n.has_signal(&"turned"))
	for a in 3:
		for b in 3:
			for c in 3:
				if crypt.doors[i].state != 0:
					return
				for k in 3:
					stones[k].shown = [a, b, c][k]
				stones[0].turned.emit()
				await _frames(60)


## Ognuno col suo nome sulla barra e il suo modo di combattere, nei tre anelli.
func _every_dead() -> void:
	var everyone: Array = _log.everyone()
	var at := 0
	_log.always = true
	for who in everyone:
		_log.met.assign(everyone.filter(func(one: Resource) -> bool: return one != who).map(func(one: Resource) -> StringName: return one.id))
		await _load(["pine_forest", "dark_wood", "dead_forest"][at % 3])
		at += 1
		await _frames(3)
		var door: Node3D = _doors()[0]
		await door.go_down(_player)
		_player.shield(INF)
		var crypt = door.crypt
		_check(crypt.who == who, "%s tocca a lui, l'unico mai visto" % who.id)
		var told := func(room: Node3D, how: String) -> bool: return room.shown.keys().any(func(tale: String) -> bool: return tale.begins_with(how))
		_check(told.call(crypt.vault, "tomb_") and told.call(crypt.rooms[0], "trace_") and not who.line.is_empty(), "  la tomba è la sua, e un segno di lui c'è già all'ingresso")
		if at <= 3:
			_ready_gear(crypt)
		_bars.clear()
		var vault = crypt.vault
		_player.global_position = vault.global_position + Vector3(0, 0.2, -4.5)
		var fell := [0]
		vault.fell.connect(func() -> void: fell[0] += 1)
		await _seconds(15.5 if who.attitude == TWINS else 13.5)
		_check(_bars.size() >= 1 and _bars[0] in ([who.title] + Array(who.names)), "%s: la barra dice «%s»" % [who.id, _bars[0] if _bars else "-"])
		var body = vault.dead.bodies[0]
		match int(who.attitude):
			CALLS:
				body.health.damage(body.health.max_health * 0.55, _player.global_position)
				_check(await _uses(body, &"call"), "  strappate le bende, batte la verga")
				await _seconds(2.5)
				var friends: Array = vault.get_children().filter(func(n: Node) -> bool: return n.has_method(&"wake") and not n in vault.dead.bodies)
				_check(friends.size() == 2 and friends[0].might < 1.0, "  a metà vita ne chiama %d, più deboli" % friends.size())
			EMBERS:
				_check(await _uses(body, &"fling"), "  lancia braci che restano a terra")
			LEAPS:
				var up := 0.0
				var away := -90                    # l'ultima volta che il PG si è allontanato
				for i in 1200:
					if i - away >= 90 and body.state != 2:
						away = i
						_player.global_position = body.global_position + Vector3(0, 0.1, 6.0 if body.global_position.z < vault.global_position.z - 8.0 else -5.0)
						body._cooldown = 0.0          # se no gli è già addosso quando può colpire, e da lì artiglia
					up = maxf(up, body.get_node("Model").position.y)
					await physics_frame
					if up > 1.2:
						break
				_check(up > 1.2, "  salta: %.1f m" % up)
				await _seconds(1.5)
				_check(absf(body.get_node("Model").position.y) < 0.05, "  e torna coi piedi a terra")
			DRINKS:
				body.health.damage(body.health.max_health * 0.5, _player.global_position)
				_player.shield(0.0)
				var low: float = body.health.health
				_player.health.damage(20.0, body.global_position, body)
				_check(body.health.health > low + 20.0, "  il colpo che prende gli ridà vita: +%d" % roundi(body.health.health - low))
				_player.shield(INF)
				_player.health.reset()
			SHIELD:
				body.set_physics_process(false)
				body.health.damage_reduction = body.data.guard
				var full: float = body.health.health
				body.health.damage(40.0, body.global_position + body.global_basis.z * 1.5)
				var front: float = full - body.health.health
				var hits := 0
				body.health.damage_reduction = 0.0
				while not body.broken and hits < 5:
					hits += 1
					body.health.damage(body.health.max_health * 0.13, body.global_position - body.global_basis.z * 1.5)
					body._piece_in = 0.0
				_check(front < 17.0 and body.data.guard == 0.0 and hits == (2 if who.half else 3), "  di fronte passano %d su 40, al colpo di fianco numero %d la porta va in pezzi" % [roundi(front), hits])
				full = body.health.health
				body.health.damage(40.0, body.global_position + body.global_basis.z * 1.5)
				_check(full - body.health.health > 39.0, "  da lì in poi i colpi passano interi")
				body.set_physics_process(true)
			TWINS:
				body.health.damage(1.0e6, _player.global_position)
				await _seconds(9.2)
				_check(vault.dead.bodies[0] != body and vault.dead.bodies[0].health.is_alive(), "  chi cade si rialza dopo 8 secondi")
				_check(fell[0] == 0, "  finché l'altro è in piedi non è finita")
				_check(vault.dead.bodies[0].data.fame == 0, "  rialzato non dà altra Fama")
		for body_now in vault.dead.bodies:
			body_now.health.damage(1.0e6, body_now.global_position - body_now.global_basis.z)
			await _frames(3)
		await _seconds(0.4)
		_check(fell[0] == 1, "  caduto una volta sola")
	_log.always = false
	_log._load({})


## Nelle terre rosse, una volta su quattro, il suo corredo ha un pezzo già pronto e già usato; mai la casacca, e altrove mai.
func _ready_gear(crypt: Node) -> void:
	var progress: Node = root.get_node("Progress")
	var before: Dictionary = JSON.parse_string(JSON.stringify(progress._save()))
	progress._load({"level": 20, "kings": ["enemy_king_hunter", "enemy_king_smith"]})
	var found := {}
	var many := 0
	for i in 400:
		for item: Resource in crypt._dead_loot():
			if String(item.id).get_slice("_", 0) in ["weapon", "tool", "wear"]:
				found[item] = true
				many += 1
	progress._load(before)
	if crypt.land.difficulty < 3:
		_check(many == 0, "  %s: nel corredo nessun pezzo pronto" % crypt.land.title)
		return
	_check(many > 70 and many < 130 and found.size() > 8, "  %s: un pezzo pronto %d volte su 400, di %d tipi" % [crypt.land.title, many, found.size()])
	_check(found.keys().all(func(item: Resource) -> bool: return not "coat" in item.id and (not item.wears_out() or crypt.vault.worn[item] > 0.5)),
			"  mai la casacca, e quello che si consuma è già usato")
	crypt.vault.loot = crypt._dead_loot()


## La mossa la sceglie il caso, e in 25 secondi può non uscire mai: le altre si mettono a riposo, così tocca a lei.
func _uses(body: Node, id: StringName) -> bool:
	for move in body._moves._moves:
		if move.id != id:
			body._moves._ready_at[move] = INF
	for i in 1500:
		if body._moves.current and body._moves.current.id == id:
			return true
		await physics_frame
	return false


## Morire lì sotto: la base come sempre, il sacco nella terra, niente di quel buio addosso.
func _dying_inside() -> void:
	_log.always = true
	await _load("pine_forest")
	await _frames(10)
	var land: Resource = _main.place
	_player.inventory.add_item(load("res://data/items/resources/res_wood_base.tres"), 7)
	await _doors()[0].go_down(_player)
	_player.shield(0.0)
	_player.health.damage(1.0e6, _player.global_position)
	await _seconds(4.0)
	_check(_main.place.id == &"place_base" and get_first_node_in_group(&"game_map") == _main.map, "si rinasce a casa")
	_check(root.get_camera_3d().environment == null, "con la luce di casa")
	_check(root.get_node("DeathSacks").has(land), "il sacco aspetta nella terra")
	_log.always = false
	await _load("pine_forest")
	await _frames(20)
	var sacks: Array = _main.map.find_children("*", "Node3D", true, false).filter(func(n: Node) -> bool: return n.scene_file_path.ends_with("death_sack.tscn"))
	_check(sacks.size() == 1 and absf(sacks[0].global_position.z) < 60.0, "e tornandoci lo si ritrova")


# --- robot --------------------------------------------------------------------------------------------------------------------------

## Davanti alla porta, col pulsante.
func _open(door: Node3D) -> void:
	await _go(door.to_global(Vector3(0.0, 0.0, 1.2)))
	_player.choose_container(door.get_node(^"Loot"))
	_player.gather()
	await _seconds(3.0)


func _go(at: Vector3) -> void:
	_player.global_position = at + Vector3.UP * 0.15
	_player.velocity = Vector3.ZERO
	await _frames(3)


func _flat(v: Vector3) -> float:
	return Vector2(v.x, v.z).length()


func _frames(count: int) -> void:
	for i in count:
		await physics_frame


func _seconds(time: float) -> void:
	await _frames(roundi(time * 60.0))
