extends SceneTree
## Un giocatore automatico: gioca la partita vera (main.tscn) dall'inizio, a tempo accelerato, e dice quanto ci mette ad
## arrivare a ogni traguardo (livelli, focolare, attrezzi, armi, re), quante volte muore e dove si blocca. Serve a tarare la
## progressione (docs/progression.md, docs/balance.md): test_progression.gd dice se si può arrivare in fondo, questo dice in
## quanto tempo. Gioca in modo semplice: cammina dritto, raccoglie quello che gli serve, combatte chi lo attacca, torna a casa,
## crea e costruisce. Non è una prova del gruppo run_tests.sh: dura minuti.
##   timeout 900 godot --headless --fixed-fps 30 --path . --script tools/godot/play_bot.gd -- --new-game [--minutes=90]
##       [--seed=1] [--skill=0.6] [--quiet] [--trace] [--from=1..4] [--moves=0] [--packs=0]
## `--skill` 0–1: quante volte schiva i colpi annunciati. Il tempo contato è quello di gioco, più qualche secondo per ogni
## pannello aperto e ogni viaggio (UI_SECONDS). `--from` parte da un atto già avanti (STARTS), con quello che la tabella di
## marcia dice che si ha a quel punto: così gli atti si misurano in parallelo. Per confronto: senza Giro e Balzo, senza branchi.
## Niente nomi di classe del gioco che usano gli autoload: con --script si compilano prima.

const DIR := "user://play_bot/"
const SAVE := DIR + "character.json"
const UI_SECONDS := {craft = 3.0, build = 6.0, travel = 12.0, station = 5.0, loot = 2.0, wear = 3.0}
const SPOT_CHEST := 2
const SPOT_STATION := 3
const ENEMY_GROUP := &"targets"
const ENEMY_ATTACK := 2          ## Enemy.State.ATTACK
const DODGE_SHARE := 0.6         ## quota dei colpi non annunciati che schiva, per `--skill`
const ON_HIM := 2.6              ## metri: un nemico più vicino di così gli è addosso
const BARROW := 3                ## PlaceData.Kind.BARROW
const STRONGER := 4              ## Forza in più prima di tornare dove è morto: un pezzo migliore, un paio di livelli
const SPARE_LIFE := 150.0        ## vita da avere da parte in cibo e cure: sotto, bacche e fibre si prendono passando
const BARROWS := "res://game/world/barrow/barrow_log.gd"
const PLAIN: Array[StringName] = [&"res_wood_base", &"res_stone_base", &"res_fiber_base", &"res_berry_base"]   ## si trovano ovunque
const SOUGHT := 0.3              ## una vena o una quercia che serve sembra tanto più vicina: ci si va per prima, finché c'è posto nella sacca
const WORN := 0.5                ## sotto questa quota di usi rimasti l'arma non basta per un tumulo: la ripara, o se ne porta un'altra
## Come si arriva all'inizio di ogni atto (docs/progression.md → «Tabella di marcia»): livello, gradino del focolare, re caduti,
## quello che si ha addosso, in mano e nei bauli.
const STARTS := {
	2: {level = 8, hearth = 3, kings = ["enemy_king_hunter"], minutes = 90.0,
		gear = ["wear/wear_helmet_hunter", "wear/wear_coat_hunter", "wear/wear_bracers_hunter", "wear/wear_trousers_hunter", "wear/wear_boots_hunter",
			"weapons/weapon_spear_bone", "tools/tool_pickaxe_iron", "tools/tool_axe_base"]},
	3: {level = 13, hearth = 4, kings = ["enemy_king_hunter", "enemy_king_smith"], minutes = 240.0,
		gear = ["wear/wear_helmet_studded", "wear/wear_coat_studded", "wear/wear_bracers_studded", "wear/wear_trousers_studded", "wear/wear_boots_studded",
			"weapons/weapon_sword_steel", "tools/tool_pickaxe_iron", "tools/tool_axe_iron", "bags/bag_backpack_base"]},
	4: {level = 19, hearth = 5, kings = ["enemy_king_hunter", "enemy_king_smith", "enemy_king_frost"], minutes = 450.0, cures = ["con_potion_frost"],
		gear = ["wear/wear_helmet_explorer", "wear/wear_coat_explorer", "wear/wear_bracers_explorer", "wear/wear_trousers_explorer", "wear/wear_boots_explorer",
			"weapons/weapon_sword_raven", "tools/tool_pickaxe_hard", "tools/tool_axe_iron", "bags/bag_backpack_travel"]},
}

var _main: Node
var _player: CharacterBody3D
var _progress: Node
var _hearth: Node
var _clock := 0.0                ## secondi giocati
var _minutes := 90.0
var _skill := 0.6
var _quiet := false
var _trace := false              ## ogni colpo preso e ogni nemico abbattuto
var _moves := true
var _packs := true
var _from := 1
var _nerve := 0.8                ## quota della Forza consigliata con cui prova un tumulo; dopo una sconfitta aspetta di più
var _holding := false            ## sta difendendo il fuoco
var _raid_nerve := 0.9           ## lo stesso per gli assalti
var _rng := RandomNumberGenerator.new()
var _stash := {}                 ## ItemData → quantità lasciata a casa (al posto dei bauli)
var _items: Array = []
var _recipes: Array = []
var _pieces: Array = []
var _log: Array[String] = []
var _count := {deaths = 0, kills = 0, visits = {}, stuck = 0, hits = 0, damage = 0.0, gathered = {}, fled = 0, mended = {}}
var _place_sources := {}         ## id del luogo → { id oggetto: [famiglia, gradino] }
var _places: Array = []
var _last_visit := {}
var _failed := {}                ## tumuli in cui non ce l'ha fatta
var _beaten := {}                ## id della terra → Forza con cui ci riprova, dopo esserci morto
var _tries := 0                        ## attese davanti a una porta che non si sblocca
var _avoid: Array[Node] = []     ## cose a cui non è riuscito ad arrivare in questa visita
var _started_ms := 0
var _station_script: GDScript
var _unix_start := 0.0
var _goal_text := ""
var _swinging := {}              ## nemici col colpo già visto partire
var _thumb := {}                 ## mossa pronta → da che secondo la tocca: chi gioca non la usa nell'istante in cui torna
var _signs: Array = []           ## avvisi a terra dei colpi annunciati (Telegraph)
var _loading := false
var _pending := {}               ## ItemData → quanti ne stanno facendo le stazioni di casa mentre si è fuori


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--minutes="):
			_minutes = arg.get_slice("=", 1).to_float()
		elif arg.begins_with("--seed="):
			_rng.seed = arg.get_slice("=", 1).to_int()
			seed(_rng.seed)
		elif arg.begins_with("--skill="):
			_skill = arg.get_slice("=", 1).to_float()
		elif arg.begins_with("--from="):
			_from = arg.get_slice("=", 1).to_int()
		elif arg == "--moves=0":
			_moves = false
		elif arg == "--packs=0":
			_packs = false
		elif arg == "--quiet":
			_quiet = true
		elif arg == "--trace":
			_trace = true
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	for f in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(DIR + f))
	var save_game: Node = root.get_node("SaveGame")
	save_game.path = SAVE
	save_game.enabled = true
	_progress = root.get_node("Progress")
	_hearth = root.get_node("Hearth")
	_station_script = load("res://game/systems/crafting/crafting_station.gd")
	_unix_start = Time.get_unix_time_from_system()
	_started_ms = Time.get_ticks_msec()
	_items = _load_all("res://data/items/")
	_recipes = _load_all("res://data/recipes/")
	_pieces = _load_all("res://data/build/")
	_places = _load_all("res://data/places/")
	_listen()
	change_scene_to_file("res://game/main/main.tscn")
	while current_scene == null:
		await process_frame
	_main = current_scene
	_player = _main.get_node("Player")
	while _player.process_mode == Node.PROCESS_MODE_DISABLED:
		await process_frame
	if not _packs:
		load("res://game/world/zones/zone_rules.gd").add(_scatter)
	process_frame.connect(_tick)
	physics_frame.connect(_watch)
	_player.health.damaged.connect(func(amount: float, _from: Vector3) -> void:
		_count.hits += 1
		_count.damage += amount
		if _trace:
			var by: Node3D = _player.health.attacker
			_note("colpo %.0f da %s, vita %.0f, %s" % [amount, by.data.id if by and &"data" in by else "?", _player.health.health,
					"combatte" if _player.attacking else ("raccoglie" if _player.gathering else "cammina o altro")]))
	_player.item_broken.connect(func(item: Resource) -> void: _note("rotto: %s" % item.display_name))
	if STARTS.has(_from):
		_start_later(STARTS[_from])
	while _clock < _minutes * 60.0:
		await _turn()
	_report()
	quit(0)


func _tick() -> void:
	if _loading:                     # la schermata di caricamento conta in millisecondi veri: qui non è tempo di gioco
		return
	_clock += root.get_process_delta_time()
	# Le stazioni lavorano con l'orologio vero: si sposta di quanto il gioco corre più del tempo vero.
	_station_script.clock_offset = _clock - (Time.get_unix_time_from_system() - _unix_start)


## Una posizione guasta (NaN) pianta il motore al primo raggio contro il terreno: si dice di chi è, e la partita finisce lì.
func _watch() -> void:
	var camera := root.get_camera_3d()
	if _player.global_position.is_finite() and (camera == null or camera.global_transform.is_finite()):
		return
	print("%6.1f    POSIZIONE GUASTA in %s: PG %s, passo %s, camera %s di %s, punto %s, distanza %s, inclinazione %s, sporta %s verso %s" % [_clock / 60.0, _main.place.id, _player.global_position,
			_player.velocity, camera.global_position, camera.get_path(), camera.get(&"_focus"), camera.get(&"distance"), camera.get(&"pitch_deg"), camera.get(&"_glance"), camera.get(&"_glance_at")])
	quit(3)


func _listen() -> void:
	node_added.connect(func(node: Node) -> void:
		if node is AudioStreamPlayer3D and node.owner == null and not node.finished.get_connections().is_empty():
			node.stream = null                # colpi e versi muti: a tempo accelerato il filo dell'audio di Godot ogni tanto cade
			node.finished.emit.call_deferred()   # (TODO.md → «Crash raro del motore») e la partita va persa. Si tolgono da sé lo stesso
		if node is MeshInstance3D and node.has_signal(&"landed"):
			_signs.append(node))
	var events: GDScript = load("res://game/systems/events/game_events.gd")
	_progress.level_up.connect(func(level: int) -> void:
		_mark("livello %d" % level)
		_carve.call_deferred())
	_hearth.raised.connect(func(level: int) -> void: _mark("focolare %d" % level))
	_progress.king_beaten.connect(func(king: StringName) -> void: _mark("RE ABBATTUTO %s" % king))
	_progress.galdr_learned.connect(func(song: Resource) -> void: _mark("urlo «%s»" % song.title))
	var notches: Node = root.get_node("Saga").notches
	notches.carved.connect(func(place: Resource, notch: Resource) -> void:
		_mark("tacca: %s, %s (%d di 8)" % [place.title, notches.title(place, notch), notches.count(place)]))
	events.crafted.connect(func(item: Resource, _n: int) -> void:
		if item.kind != 0 and _first(item.id):
			_mark("creato: %s" % item.display_name))
	events.enemy_killed.connect(func(data: Resource, _enemy: Node3D) -> void:
		_count.kills += 1
		if _trace:
			_note("abbattuto %s con %s, vita %.0f" % [data.id, _player.held.display_name if _player.held else "le mani", _player.health.health]))
	events.gathered.connect(func(item: Resource, n: int) -> void: _count.gathered[item.id] = _count.gathered.get(item.id, 0) + n)
	events.player_died.connect(func(place: Resource) -> void:
		_count.deaths += 1
		_beaten[place.id] = _player.power() + STRONGER
		_note("MORTO in %s (vita massima %d, Forza %d)" % [place.title, _player.health.max_health, _player.power()]))


var _seen := {}

func _first(key: StringName) -> bool:
	if _seen.has(key):
		return false
	_seen[key] = true
	return true


## Un traguardo: resta nel riassunto finale.
func _mark(what: String) -> void:
	_log.append("%5.1f min  %s" % [_clock / 60.0, what])
	if not _quiet:
		print("%6.1f  * %s" % [_clock / 60.0, what])


func _note(what: String) -> void:
	if not _quiet:
		print("%6.1f    %s" % [_clock / 60.0, what])


func _carve() -> void:
	while _progress.rune_points() > 0:
		var choices: Array = _progress.choices()
		if choices.is_empty() or not _progress.carve(choices[_rng.randi() % choices.size()]):
			return


# --- il giro: casa → zona → casa ---------------------------------------------------------------------------------------

func _turn() -> void:
	if _player.dead or _player.frozen:         # fermo = morto e già rinato (in un assalto, a casa): la schermata della morte è ancora lì
		await _until(func() -> bool: return not _player.dead, 10.0)
		_release()
		await _wait(UI_SECONDS.loot)
		_main.get_node("Hud").close_panels()   # finché è aperta il PG non si muove
		return
	_take_gifts()
	if _main.place.difficulty == 0 and _main.map.persistent:
		await _home()
	elif _main.place.kind == BARROW:
		await _barrow()
	else:
		await _zone()


## A casa: posa, ritira dalle stazioni, crea e costruisce tutto quello che serve e che si può, poi parte.
func _home() -> void:
	await _frames(3)
	_look_at_stations()
	_put_away()
	_collect_stations()
	for i in 40:                     # una cosa alla volta, dalla più importante
		if not await _do_something_useful():
			break
	_load_stations()
	_wear_best()
	_take_supplies()
	_mend()
	var need := _raw_needs()
	# Quello che c'è nella base stessa (rami, sassi, i primi alberi) si prende senza partire.
	if await _gather_here(need, 90.0, false) > 0:
		return
	if await _raid():
		return
	var place := _ready_barrow()
	if not place:
		place = _choose_place(need)
	if not place:
		_note("nessuna terra dove andare: aspetta un minuto")
		await _wait(60.0)
		return
	await _heal_up(0.95 if place.kind == BARROW else 0.8)
	if _hearth.is_lit():
		_hearth.rest(_player)
		await _wait(4.0)
	_pending = {}
	for item: Resource in _items:
		if _in_stations(item) > 0:
			_pending[item] = _in_stations(item)
	await _travel(place)


## Suona il corno, se c'è un assalto mai vinto alla sua Forza (o quello dopo una sconfitta, più forte). Vero se ha combattuto.
func _raid() -> bool:
	var raid: Node = get_first_node_in_group(&"raid")
	if not raid or not raid.is_known() or not _player.held or not _player.held.attack:
		return false
	var next: Resource = raid.suggested()
	if next.level in raid.won or raid.why_not(next) != "" or _player.power() < next.power * _raid_nerve:
		return false
	await _heal_up(0.95)
	return await _hold_fire(raid, next)


## Tiene il fuoco acceso: sta accanto al focolare e va incontro a chi arriva, prima chi è più vicino al fuoco.
func _hold_fire(raid: Node, level: Resource) -> bool:
	var from := _clock
	var hits: int = _count.hits
	raid.start(level)
	_holding = true
	var fire: Vector3 = raid.plot.hearth.global_position
	while raid.is_running() and not _player.dead:
		var foes: Array = raid.alive().filter(func(e: Variant) -> bool: return is_instance_valid(e) and _alive(e))
		foes.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.global_position.distance_to(fire) < b.global_position.distance_to(fire))
		if foes.is_empty() or foes[0].global_position.distance_to(fire) > 18.0:
			if _flat(fire) > 3.5:
				await _step_towards(fire)
			else:
				_release()
				await _heal()
				await _wait(0.2)
			continue
		await _fight(foes[0], 12.0)
	_release()
	_holding = false
	var good: bool = level.level in raid.won
	if not good:
		_raid_nerve += 0.1
	_mark("assalto %d %s: Forza %d su %d, fuoco %d%%, %d colpi presi, %.1f min" % [level.level, "VINTO" if good else "PERSO", _player.power(), level.power,
			roundi(raid.fire * 100.0), _count.hits - hits, (_clock - from) / 60.0])
	await _wait(6.0)
	return true


## In una terra: raccoglie quello che serve finché lo zaino è pieno o non c'è più niente, combatte, torna.
func _zone() -> void:
	var place: Resource = _main.place
	_avoid.clear()
	await _fetch_sack()
	var need := _raw_needs()
	var got: int = await _gather_here(need, 420.0, true)
	if _player.dead:
		return
	_note("%s: %d cose prese, vita %d/%d, livello %d, Forza %d — %s" % [place.title, got, _player.health.health,
			_player.health.max_health, _progress.level, _player.power(), _goal_text])
	await _go_home()


## Quello che aveva addosso quando è morto qui, prima di tutto il resto.
func _fetch_sack() -> void:
	var sacks: GDScript = load("res://game/systems/death/death_sack.gd")
	for body: Node3D in get_nodes_in_group(&"containers"):
		if body.get_script() == sacks and _main.map.is_ancestor_of(body):
			for i in 3:
				await _danger()
				if _player.dead or not is_instance_valid(body) or await _take(body):
					break
			if not _player.dead:
				_count.sacks = _count.get("sacks", 0) + 1
			return


# --- i tumuli ------------------------------------------------------------------------------------------------------------

## Il prossimo re da abbattere (quello a cui la strada è già aperta).
func _next_barrow() -> Resource:
	for place: Resource in _places:
		if place.kind == BARROW and place.map_scene and place.king != &"" and not _progress.has_beaten(place.king) and _progress.is_open(place):
			return place
	return null


## Un tumulo da provare adesso: la porta è aperta o i sigilli bastano, e la Forza è vicina a quella consigliata.
func _ready_barrow() -> Resource:
	var place := _next_barrow()
	if not place or _player.power() < place.power * _nerve:
		return null
	if place.id in _failed and _life_in_store() < SPARE_LIFE * 2.0:   # già respinto: ci torna con le scorte rifatte, come farebbe chiunque
		return null
	if _held_worn() and _stock(_player.held) < 2:
		return null
	return place if load(BARROWS).is_open(place) or _progress.can_open(place) else null


## Una discesa: una stanza dopo l'altra, il re, il suo baule, la luce in fondo.
func _barrow() -> void:
	var map: Node = _main.map
	var place: Resource = _main.place
	var from := _clock
	var end := _clock + 1500.0
	var opened := {}
	_mark("scende: %s (Forza %d su %d, vita %d)" % [place.title, _player.power(), place.power, _player.health.max_health])
	await _walk_point(map.rooms[0].to_global(Vector3(0.0, 0.0, -2.0)), 0.7, 8.0)       # giù dalla scala
	while _clock < end and not _player.dead and is_instance_valid(map) and _main.map == map:
		if await _danger():
			continue
		_avoid.assign(_avoid.filter(func(n: Variant) -> bool: return is_instance_valid(n)))
		var i: int = map.here
		var room: Node3D = map.rooms[i]
		if room == map.hall:
			await _king(map)
			break
		if _player.health.health < _player.health.limit() * 0.75:
			await _heal_up(0.9)              # fra uno scontro e l'altro si riprende fiato, come farebbe chiunque
		var foe := _nearest_of(room.enemies.filter(func(e: Variant) -> bool:
			return is_instance_valid(e) and _alive(e) and (room != map.hub or e.is_in_group(ENEMY_GROUP))))      # nella sala di mezzo aspettano la lastra della loro ala
		if foe:
			if await _walk_room(room, foe.global_position, 2.2):
				await _fight(foe, 20.0)          # chi dorme nella nicchia: il primo colpo è suo
			elif not _threat():
				await _wait(0.5)
			await physics_frame
			continue
		var chest := _nearest_of(room.find_children("*", "Node3D", true, false).filter(func(n: Node) -> bool:
			return n.has_node(^"Loot") and not &"verb" in n.get_node(^"Loot") and n not in _avoid and n.is_visible_in_tree()))
		if chest and not _bag_full():
			if await _walk_room(room, chest.global_position, 1.7):
				await _take(chest)
			if is_instance_valid(chest):         # un cadavere svuotato è già sparito
				_avoid.append(chest)
			continue
		if room.side and room.side.door.is_shut and not opened.has(room.side):
			opened[room.side] = true         # non si sa cosa c'è: una volta su due, e solo se sta bene
			if _player.health.health > _player.health.limit() * 0.6 and _rng.randf() < 0.5 and await _open_door(room, room.side.door):
				_note("apre una cameretta in %s: %s" % [room.name, room.side.Kind.keys()[room.side.kind]])
				await _wait(1.6)
			continue
		if room.side and room.side.door.is_open and _player.health.health < _player.health.limit() * 0.8:
			var stone := _nearest_of(room.side.find_children("*", "StaticBody3D", true, false).filter(func(n: Node) -> bool:
				return n.has_node(^"Loot") and n != room.side.door and &"verb" in n.get_node(^"Loot") and n.get_node(^"Loot").active and n not in _avoid))
			if stone:                        # la lastra che cura
				_avoid.append(stone)
				if await _walk_room(room, stone.global_position, 1.3):
					_player.choose_container(stone.get_node(^"Loot"))
					_player.gather()
					await _wait(1.5)
				continue
		if not room.solved:                  # i pilastri da girare
			if not await _puzzle(25.0):
				continue
			room.solved = true
			map._try_unbar(room)
			continue
		var stele: Node3D = map._steles.get(room)
		if stele and not map.ring_door.known[stele.ring]:
			if stele.buried:
				await _wait(1.0)             # spunta quando non si muove più niente
			elif await _walk_room(room, stele.global_position, 1.3):
				_player.choose_container(stele._use)
				_player.gather()
				await _wait(3.0)             # la si legge, e si guarda il segno
				_note("lastra letta in %s" % room.name)
			continue
		var on := _onward(map, room)
		var door: Node3D = on.door
		if door == map.ring_door and door != null and not door.is_open:
			await _walk_room(room, door.global_position, 2.4)
			if not await _puzzle(25.0):      # tre segni da ricordare: mezzo minuto. Se si alza chi ha giurato, prima si batte
				continue
			if not is_instance_valid(door):
				break
			door._solve()
			await _wait(5.6)                 # finisce di sprofondare a 5,1 s
			continue
		if door != null and not door.is_open:
			if door.state == 0 and _tries < 12:
				_tries += 1                  # la sbarra si sta ritirando, o c'è ancora qualcuno che non si vede
				await _wait(1.0)
			elif await _open_door(room, door):
				_tries = 0
				await _wait(0.4)
			elif not _threat() and not _player.dead:
				_count.stuck += 1
				_note("la porta di %s non si apre (%s, vivi %d)" % [room.name, door.State.keys()[door.state], room.alive()])
				door.open(true)
				_tries = 0
			continue
		if not await _walk_room(room, on.at, 0.7) and map.here == i and not _threat():
			_count.stuck += 1
			_player.global_position = on.at + Vector3(0.0, 0.1, 0.0)   # incastrato: lo dice il riassunto
			_note("incastrato nella stanza %s" % room.name)
			await _wait(1.0)
	_release()
	if _progress.has_beaten(place.king):
		_mark("esce da %s dopo %.1f min" % [place.title, (_clock - from) / 60.0])
	else:
		_nerve += 0.08
		_failed[place.id] = true
		_mark("non ce la fa in %s: stanza %d di %d, %.1f min" % [place.title, map.here + 1 if is_instance_valid(map) and _main.map == map else 0,
				map.rooms.size() if is_instance_valid(map) and _main.map == map else 0, (_clock - from) / 60.0])
	if _main.map == map and not _player.dead:
		_clock += UI_SECONDS.travel
		_main.go_home()
		await _loaded()


## Fermo a ragionare per `seconds`; falso = l'hanno interrotto, e si ricomincia dopo lo scontro.
func _puzzle(seconds: float) -> bool:
	return not await _until(func() -> bool: return _threat() != null or _player.dead, seconds)


## Dove si va da questa stanza: la porta (null = si passa) e il punto di là. In fila si va avanti; attorno alla sala di mezzo si fa un'ala per
## volta, si torna con la sua lastra, e alla fine c'è la porta ad anelli.
func _onward(map: Node, room: Node3D) -> Dictionary:
	const INSIDE := Vector3(0.0, 0.0, -1.4)
	var i: int = map.rooms.find(room)
	if map.hub == null:
		return {door = map.doors[i], at = map.rooms[i + 1].global_position + INSIDE}
	if room == map.hub:
		var left: Array = map._wings.filter(func(wing: Object) -> bool: return not wing.learned)
		if left.is_empty():
			return {door = map.ring_door, at = map.hall.global_position + INSIDE}
		var first: Node3D = left[0].rooms[0]
		return {door = map.doors[map.rooms.find(first) - 1], at = first.global_position + INSIDE}
	var mine: Object = map._wings.filter(func(wing: Object) -> bool: return room in wing.rooms)[0]
	if not mine.learned:
		return {door = map._bars[room], at = map.rooms[i + 1].global_position + INSIDE}
	if room.loops:
		return {door = map._bars[room], at = room.to_global(room.at(room.exit_cell + Vector2i(0, -2)))}
	return {door = null, at = room.global_position + Vector3(0.0, 0.0, 2.6)}


## Apre una porta come chiunque: ci va davanti e tocca il pulsante.
func _open_door(room: Node3D, door: Node3D) -> bool:
	if not await _walk_room(room, door.to_global(Vector3(0.0, 0.0, 1.2)), 0.6):
		return false
	_player.choose_container(door.get_node(^"Loot"))
	_player.gather()
	await _until(func() -> bool: return not is_instance_valid(door) or door.is_open or _player.dead, 5.0)
	return is_instance_valid(door) and door.is_open


func _king(map: Node) -> void:
	var hall: Node3D = map.hall
	_note("davanti al re: vita %d, colpi presi %d (%d di vita), nemici uccisi %d, pasti %d" % [_player.health.health, _count.hits, _count.damage, _count.kills, _count.get("meals", 0)])
	await _walk_point(hall.to_global(hall.COFFIN + Vector3(0.0, 0.0, 6.0)), 0.8, 20.0)
	await _until(func() -> bool: return hall.king.is_in_group(ENEMY_GROUP) or _player.dead, 20.0)
	var from := _clock
	while is_instance_valid(hall) and _alive(hall.king) and not _player.dead and _clock < from + 420.0 and _main.map == map:
		var pack := _nearest_of(get_nodes_in_group(ENEMY_GROUP).filter(func(e: Node) -> bool: return e != hall.king and e.has_method(&"unaware") and _alive(e) and not e.unaware() and _flat(e.global_position) < 9.0))
		if not await _fight(pack if pack else hall.king, 20.0 if pack else 3.0):   # prima i compagni che ha chiamato
			break
	if not is_instance_valid(hall) or _main.map != map or _alive(hall.king) or _player.dead:
		return
	_note("il re è caduto in %.0f s, vita rimasta %d/%d" % [_clock - from, _player.health.health, _player.health.max_health])
	await _wait(5.0)
	for body: Node in hall.find_children("*", "Node3D", true, false):
		if is_instance_valid(body) and body.has_node(^"Loot") and not _bag_full():
			await _take(body)
	if hall.song and not _progress.knows(hall.song.id):
		_progress.learn(hall.song.id)
		await _wait(4.0)
	await _wait(8.0)                     # la scala, la luce


## Cammina dentro una stanza seguendo la pianta (muri e pilastri li conosce); falso = non ci è arrivato.
func _walk_room(room: Node3D, at: Vector3, stop: float) -> bool:
	const WAYS: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
	var blocks := "PplBDCt123~mic"       # e il metallo fuso della fonderia: si passa sui ponti
	if room.secret and not room.secret._broken:
		blocks += "H"                    # il muro crepato, finché non si sfonda
	if room.side and not room.side.door.is_open:
		blocks += "G"                    # la cameretta, finché è chiusa
	var cell_of := func(where: Vector3) -> Vector2i:
		var p: Vector3 = room.to_local(where) / float(room.CELL)
		return Vector2i(roundi(p.x), roundi(p.z))
	var start: Vector2i = cell_of.call(_player.global_position)
	var goal: Vector2i = cell_of.call(at)
	var came := {goal: goal}
	var open: Array[Vector2i] = [goal]
	while not open.is_empty() and not came.has(start):
		var cell: Vector2i = open.pop_front()
		for way in WAYS:
			var next := cell + way
			if came.has(next) or (next != start and (room.is_solid(next) or room.cells[next] in blocks)):
				continue
			came[next] = cell
			open.append(next)
	var end := _clock + 30.0
	var cell := start
	while came.has(cell) and cell != goal and _clock < end:
		cell = came[cell]
		if cell == goal:
			break
		if not await _walk_point(room.to_global(room.at(cell)), 0.7, 5.0):
			return false
	return await _walk_point(at, stop, 8.0)


func _nearest_of(nodes: Array) -> Node3D:
	var best: Node3D
	for node: Node3D in nodes:
		if best == null or _flat(node.global_position) < _flat(best.global_position):
			best = node
	return best


## Una forza per ogni re caduto.
func _take_gifts() -> void:
	while _progress.king_waiting() != &"":
		var gifts: Array = _progress.gifts_of(_progress.king_waiting()).filter(func(g: Resource) -> bool: return not _progress.has_gift(g.id))
		var gift: Resource = gifts[_rng.randi() % gifts.size()]
		_progress.take_gift(gift)
		_mark("dono: %s" % gift.title)


## Si parte da un atto già avanti: livello, focolare, re, equipaggiamento.
func _start_later(state: Dictionary) -> void:
	while _progress.level < state.level:
		_progress.add(_progress.cost() - _progress.fame)
	for king: String in state.kings:
		_progress.beat_king(StringName(king))
	while _hearth.level < state.hearth and _hearth.can_raise():
		_hearth.raise()
	for name: String in state.gear:
		var path := "res://data/items/%s.tres" % name
		if not ResourceLoader.exists(path):
			_note("manca %s" % path)
			continue
		var item: Resource = load(path)
		if item.bag_size > 0:
			_player.wear_item(item)
		else:
			_stash[item] = 1
	for name: String in ["con_salve_base", "con_bandage_base", "con_meat_roast"] + state.get("cures", []):   # chi è arrivato fin qui ne ha da parte
		if ResourceLoader.exists("res://data/items/consumables/%s.tres" % name):
			_stash[load("res://data/items/consumables/%s.tres" % name)] = 8
		else:
			_note("manca %s" % name)
	for piece: Resource in _pieces:
		if piece.kind == SPOT_STATION and piece.unlock_tier <= _hearth.level:
			_look_at_stations()
			if not _has_station_piece(piece):
				_build(piece)
	_clock = state.minutes * 60.0
	_minutes += state.minutes
	_mark("si parte dall'atto %d: livello %d, focolare %d, re %d" % [_from, _progress.level, _hearth.level, _progress.kings.size()])


# --- decisioni ----------------------------------------------------------------------------------------------------------

## Le cose da fare in ordine d'importanza: attrezzi e arma, focolare, stazioni, equipaggiamento migliore, cure.
func _goals() -> Array:
	var out := []
	var barrow := _next_barrow()
	for family in [2, 1]:            # accetta, poi piccone: senza non si va avanti
		var tool: Resource = _best_makeable(func(item: Resource) -> bool: return item.tool_family == family, func(item: Resource) -> float: return item.tool_tier)
		if tool:
			out.append({what = "attrezzo", item = tool})
		var simple: Resource = _spare(func(item: Resource) -> bool: return item.tool_family == family)
		if simple and simple != tool:    # rotto quello che aveva: intanto se ne rifà uno qualsiasi
			out.push_front({what = "attrezzo", item = simple})
	var weapon: Resource = _best_makeable(func(item: Resource) -> bool: return item.kind == 2 and item.attack != null, _weapon_value)
	var spare: Resource = _spare(func(item: Resource) -> bool: return item.kind == 2 and item.attack != null)
	if not spare and _held_worn() and _stock(_player.held) < 2 and not _can_mend():   # sta per rompersi e il banco non c'è ancora
		spare = _player.held
	if spare:                        # rotta l'ultima: prima di tutto se ne rifà una qualsiasi
		out.push_front({what = "arma", item = spare})
	if weapon:
		out.append({what = "arma", item = weapon})
	if _hearth.can_raise():
		var fire := {what = "focolare", cost = _hearth.next().cost}
		if barrow and _progress.hearth_missing(barrow):   # la prossima porta lo vuole: prima quello
			out.push_front(fire)
		else:
			out.append(fire)
	for piece: Resource in _pieces:
		if piece.kind == SPOT_STATION and piece.unlock_tier <= _hearth.level and not _has_station_piece(piece):
			out.append({what = "costruisci", piece = piece, cost = piece.cost})
	for slot in 5:
		var wear: Resource = _best_makeable(func(item: Resource) -> bool: return item.kind == 3 and item.slot == slot, _wear_value)
		if wear:
			out.append({what = "vestito", item = wear})
	var bag: Resource = _best_makeable(func(item: Resource) -> bool: return item.bag_size > _player.inventory.slots.size(), func(item: Resource) -> float: return item.bag_size)
	if bag:
		out.append({what = "zaino", item = bag})
	for piece: Resource in _pieces:  # la seconda di quelle che lavorano, dal focolare che la lascia mettere giù
		var here := _stations().filter(func(node: Node) -> bool: return node.scene_file_path == piece.scene.resource_path).size() if piece.scene else 0
		if here > 0 and here < piece.more_at.size() and _hearth.level >= piece.more_at[here]:
			out.append({what = "costruisci", piece = piece, cost = piece.cost})
	for cure in _cures():            # con quello che avanza: la più forte che si riesce a fare
		if _stock(cure) < 8:
			out.append({what = "cura", item = cure})
	return out


## Cibo e cure che si sanno fare adesso, dalla più forte.
func _cures() -> Array:
	var out := []
	for recipe: Resource in _recipes:
		if recipe.result.heal > 0.0 and recipe.result not in out and _can_use(recipe) and _obtainable(recipe):
			out.append(recipe.result)
	out.sort_custom(func(a: Resource, b: Resource) -> bool: return a.heal > b.heal)
	return out


## Quanta vita si ha da parte, in cibo e cure.
func _life_in_store() -> float:
	var total := 0.0
	for item: Resource in _items:
		if item.heal > 0.0:
			total += item.heal * _stock(item)
	return total


func _held_worn() -> bool:
	return _player.held != null and _player.held.attack != null and _player.held_condition() < WORN


func _can_mend() -> bool:
	return load("res://game/systems/crafting/mending.gd").unlocked()


## Senza più armi, o senza un attrezzo: il più semplice da rifare, quello che chiede meno roba grezza ancora da trovare.
func _spare(fits: Callable) -> Resource:
	if _player.held and fits.call(_player.held) or _best_owned(fits, func(_item: Resource) -> float: return 0.0):
		return null
	var best: Resource
	var least := INF
	for recipe: Resource in _recipes:
		if fits.call(recipe.result) and _can_use(recipe) and _obtainable(recipe):
			var lacks := 0.0
			var raw: Dictionary = _plan({recipe.result: 1}).raw
			for item: Resource in raw:
				lacks += raw[item]
			if lacks < least:
				best = recipe.result
				least = lacks
	return best


## Il migliore che si potrebbe creare adesso (livello e stazione ci sono) e che è meglio di quello che si ha già.
func _best_makeable(fits: Callable, value: Callable) -> Resource:
	var owned := -1.0
	for item: Resource in _items:
		if fits.call(item) and (_stock(item) > 0 or _worn(item)):
			owned = maxf(owned, value.call(item))
	var best: Resource
	var best_value := owned
	for recipe: Resource in _recipes:
		var item: Resource = recipe.result
		if fits.call(item) and value.call(item) > best_value and _can_use(recipe) and _obtainable(recipe):
			best = item
			best_value = value.call(item)
	return best


func _weapon_value(item: Resource) -> float:
	return item.attack.damage * item.action.blows_per_second() if item.action else 0.0


func _wear_value(item: Resource) -> float:
	var total := float(item.power)
	for modifier: Resource in item.modifiers:
		total += absf(modifier.value) * 0.01
	return total


func _can_use(recipe: Resource) -> bool:
	return recipe.level <= _progress.level and (recipe.station == &"" or _known_stations.has(recipe.station))


## Tutto ciò che serve si trova in una terra già aperta o si ha già.
func _obtainable(recipe: Resource) -> bool:
	for item: Resource in recipe.ingredients:
		if not _reachable(item, 0):
			return false
	return true


func _reachable(item: Resource, depth: int) -> bool:
	if _stock(item) > 0 or _found_in_open(item):
		return true
	if depth > 5:
		return false
	for recipe: Resource in _recipes:
		if recipe.result == item and _can_use(recipe) and recipe.ingredients.keys().all(func(i: Resource) -> bool: return _reachable(i, depth + 1)):
			return true
	return false


func _found_in_open(item: Resource) -> bool:
	for place: Resource in _places:
		if place.map_scene and _progress.is_open(place):
			var needs: Variant = _sources(place).get(item.id)
			if needs and (needs[0] == 0 or _tool_tier(needs[0]) >= needs[1]):
				return true
	return false


func _tool_tier(family: int) -> int:
	var best := 0
	for item: Resource in _items:
		if item.tool_family == family and _stock(item) > 0:
			best = maxi(best, item.tool_tier)
	return best


## Fa la prima cosa possibile con quello che c'è a casa; falso = manca materiale per tutto.
func _do_something_useful() -> bool:
	var goals := _goals()
	var kept := _door_fire(goals)
	for goal: Dictionary in goals:
		var cost: Dictionary = goal.cost if goal.has("cost") else {goal.item: _stock(goal.item) + 1}
		var plan := _plan(cost, kept.used if kept and goal != goals[0] else {})
		if not plan.raw.is_empty():
			continue
		var steps: Array = plan.steps.filter(func(s: Array) -> bool: return not s[0].queued)
		if plan.steps.any(func(s: Array) -> bool: return s[0].queued):
			continue                     # deve lavorare una stazione: ci pensa _load_stations
		for step: Array in steps:
			for n in step[1]:
				if not _craft(step[0]):
					return false
			await _wait(UI_SECONDS.craft + step[0].craft_time * step[1])
		if goal.what == "focolare":
			for item: Resource in cost:
				_spend(item, cost[item])
			_hearth.raise()
			await _wait(UI_SECONDS.build)
		elif goal.what == "costruisci":
			if not _build(goal.piece):
				return false
			await _wait(UI_SECONDS.build)
		elif goal.what == "zaino":
			_bring(goal.item, 1)
			var before: Resource = _player.equipment.get_item(goal.item.slot)
			_player.wear_item(goal.item)
			if before:                    # quello di prima non serve più: non occupa una casella
				_player.inventory.remove_item(before)
		return true
	return false


## Il piano del focolare che la prossima porta vuole, se è quello che manca: la sua roba non si spende in altro.
func _door_fire(goals: Array) -> Dictionary:
	var barrow := _next_barrow()
	return _plan(goals[0].cost) if barrow and _progress.hearth_missing(barrow) and goals and goals[0].what == "focolare" else {}


## Cosa manca per avere `cost`: materiali grezzi da trovare e ricette da fare, in ordine. `kept` = quello che è già promesso ad altro.
func _plan(cost: Dictionary, kept := {}) -> Dictionary:
	var plan := {raw = {}, steps = [], used = kept.duplicate()}
	for item: Resource in cost:
		_expand(item, cost[item], plan, 0)
	return plan


func _expand(item: Resource, count: int, plan: Dictionary, depth: int) -> void:
	var free: int = _stock(item) + _in_stations(item) - plan.used.get(item, 0)
	var take := clampi(free, 0, count)
	plan.used[item] = plan.used.get(item, 0) + take
	count -= take
	if count <= 0:
		return
	if depth < 6:
		var ways: Array = _recipes.filter(func(r: Resource) -> bool: return r.result == item and _can_use(r))
		for recipe: Resource in ways.slice(1) + ways.slice(0, 1):   # prima l'altra strada (lingotti dai rottami), per quello che c'è già in casa
			var times := ceili(count / float(recipe.result_quantity))
			if recipe != ways[0]:
				times = mini(times, recipe.ingredients.keys().map(func(part: Resource) -> int:
					return maxi(_stock(part) - plan.used.get(part, 0), 0) / recipe.ingredients[part]).min())
			if times <= 0:
				continue
			for part: Resource in recipe.ingredients:
				_expand(part, recipe.ingredients[part] * times, plan, depth + 1)
			plan.steps.append([recipe, times])
			count -= times * recipe.result_quantity
		if not ways.is_empty():
			return
	plan.raw[item] = plan.raw.get(item, 0) + count


## I materiali grezzi che servono per i prossimi traguardi (i primi contano di più: si raccoglie per tre alla volta).
func _raw_needs() -> Dictionary:
	var need := {}
	var goals := _goals()
	_goal_text = "punta a " + ", ".join(goals.slice(0, 3).map(func(g: Dictionary) -> String:
		return g.item.display_name if g.has("item") else (g.piece.display_name if g.has("piece") else "focolare %d" % (_hearth.level + 1))))
	var fire := _door_fire(goals)
	if fire:
		_goal_text += " (al focolare della porta manca %s)" % ", ".join(fire.raw.keys().map(func(item: Resource) -> String: return "%d %s" % [fire.raw[item], item.display_name]))
	var cures := _cures()
	if _life_in_store() < SPARE_LIFE and not cures.is_empty():   # bacche e fibre si prendono passando, prima di restare senza
		var simplest: Resource = cures.back()
		for item: Resource in _plan({simplest: _stock(simplest) + 4}).raw:
			need[item] = 1
		if _life_ahead() < _player.health.max_health * 0.5 and _life_in_store() <= 0.0 and not need.is_empty():
			_goal_text = "punta a curarsi"      # ferito e a mani vuote: prima di tutto quello
			return need
	for goal: Dictionary in goals.slice(0, 4):
		var plan := _plan(goal.cost if goal.has("cost") else {goal.item: _stock(goal.item) + 1})
		for item: Resource in plan.raw:
			need[item] = maxi(need.get(item, 0), plan.raw[item])
	return need


## Dove si trova di più di quello che serve, fra le terre aperte e alla portata; a parità la meno visitata.
func _choose_place(need: Dictionary) -> Resource:
	var best: Resource
	var best_value := -INF
	var barrow := _next_barrow()
	var fire: Dictionary = _door_fire(_goals()).get("raw", {})
	for place: Resource in _places:
		if not place.map_scene or place.difficulty == 0 or place.kind == BARROW or not _progress.is_open(place):
			continue
		var gap: float = maxf(place.power - _player.power(), 0.0)
		var value: float = -gap * 0.2 - _count.visits.get(place.id, 0) * 0.05
		if gap > 0.0 and (_player.power() < _beaten.get(place.id, 0) or _life_ahead() < _player.health.max_health * 0.5):
			value -= 10.0                # troppo forte per lui: non ci torna con la stessa roba, né ferito. Prima si rinforza altrove
		if barrow and place.difficulty == barrow.difficulty and _progress.wants_seal(barrow, place):
			value += 4.0 if _progress.lands_missing(barrow).has(place.id) else 2.0     # lì c'è chi porta i sigilli che mancano
		var sources := _sources(place)
		for item: Resource in need:
			var needs: Variant = sources.get(item.id)
			if needs and (needs[0] == 0 or _tool_tier(needs[0]) >= needs[1]):
				value += 6.0 if fire.has(item) else 3.0
		if value > best_value:
			best = place
			best_value = value
	return best


# --- zaino, casa e stazioni -----------------------------------------------------------------------------------------------

func _stock(item: Resource) -> int:
	return _player.inventory.get_item_count(item) + _stash.get(item, 0) + (1 if _player.held == item or _worn(item) else 0)


func _worn(item: Resource) -> bool:
	return item.kind == 3 and _player.equipment.worn.get(item.slot) == item


## Quello che le stazioni hanno già fatto o faranno con ciò che hanno dentro (fuori casa: com'era alla partenza).
func _in_stations(item: Resource) -> int:
	if not _plot():
		return _pending.get(item, 0)
	var total := 0
	for node: Node in _plot().stations.values():
		if not &"output" in node:
			continue
		total += node.output.inventory.get_item_count(item)
		var recipe: Resource = node.recipe()
		if recipe and recipe.result == item:
			total += node.batches() * recipe.result_quantity
	return total


func _spend(item: Resource, count: int) -> void:
	var from_stash := mini(count, _stash.get(item, 0))
	_stash[item] = _stash.get(item, 0) - from_stash
	count -= from_stash
	var from_bag := mini(count, _player.inventory.get_item_count(item))
	if from_bag > 0:
		_player.inventory.remove_item(item, from_bag)
	if count > from_bag:                 # il pezzo da migliorare è quello che ha addosso o in mano
		if _player.held == item:
			_player.restore({}, null)
		elif _worn(item):
			_player.restore({item.slot: null}, _player.held, _player.held_wear)


func _bring(item: Resource, count: int) -> void:
	var missing: int = count - _player.inventory.get_item_count(item)
	var take := mini(maxi(missing, 0), _stash.get(item, 0))
	if take > 0:
		_stash[item] -= take - _player.inventory.add_item(item, take)


func _craft(recipe: Resource) -> bool:
	for item: Resource in recipe.ingredients:
		if _stock(item) < recipe.ingredients[item]:
			return false
	for item: Resource in recipe.ingredients:
		_spend(item, recipe.ingredients[item])
	_stash[recipe.result] = _stash.get(recipe.result, 0) + recipe.result_quantity
	load("res://game/systems/events/game_events.gd").crafted.emit(recipe.result, recipe.result_quantity)
	return true


func _put_away() -> void:
	for slot in _player.inventory.slots:
		if not slot.is_empty() and slot.item.tool_family == 0 and (slot.item.durability == 0 or slot.item.kind == 3):
			_stash[slot.item] = _stash.get(slot.item, 0) + slot.quantity
			_player.inventory.remove_item(slot.item, slot.quantity)


## «Ripara tutto» di quello che usa, coi materiali di casa.
func _mend() -> void:
	var mending: GDScript = load("res://game/systems/crafting/mending.gd")
	var pieces: Array = mending.due(_player)
	var price: Dictionary = mending.cost(pieces)
	for item: Resource in price:
		_bring(item, price[item])
	var spent: Dictionary = mending.mend(pieces, _player)
	for item: Resource in spent:
		_count.mended[item.id] = _count.mended.get(item.id, 0) + spent[item]
	if not price.is_empty():
		_note("ripara %s%s" % [mending.words(spent) if not spent.is_empty() else "niente", "" if spent == price else " (gli servivano %s)" % mending.words(price)])


## Attrezzi, armi e cure da portare con sé.
func _take_supplies() -> void:
	for family in [1, 2]:
		var tool := _best_owned(func(item: Resource) -> bool: return item.tool_family == family, func(item: Resource) -> float: return item.tool_tier)
		if tool:
			_bring(tool, 1)
	var weapon := _best_owned(func(item: Resource) -> bool: return item.kind == 2 and item.attack != null, _weapon_value)
	if weapon and _player.held != weapon:
		_bring(weapon, 1)
		_player.hold_item(weapon)
	elif weapon and _held_worn():    # quella di scorta nella sacca, per quando si rompe
		_bring(weapon, 1)
	for item: Resource in _items:
		if item.heal > 0.0:
			_bring(item, mini(8, _stock(item)))


func _wear_best() -> void:
	for slot in 6:
		var best := _best_owned(func(item: Resource) -> bool: return item.kind == 3 and item.slot == slot, _wear_value)
		if best and not _worn(best):
			_bring(best, 1)
			_player.wear_item(best)


func _best_owned(fits: Callable, value: Callable) -> Resource:
	var best: Resource
	for item: Resource in _items:
		if fits.call(item) and (_stock(item) > 0 or _worn(item)) and (best == null or value.call(item) > value.call(best)):
			best = item
	return best


func _plot() -> Node:
	return _main.map.get_node_or_null(^"BasePlot")


func _stations() -> Array:
	return _plot().stations.values().filter(func(n: Node) -> bool: return &"output" in n) if _plot() else []


## Le stazioni che ci sono a casa (si guarda quando ci si è).
func _look_at_stations() -> void:
	if not _plot():
		return
	_known_stations = {}
	_known_pieces = {}
	for node: Node in _plot().stations.values():
		_known_pieces[node.scene_file_path] = true
		if &"station" in node:
			_known_stations[node.station] = true

var _known_stations := {}
var _known_pieces := {}


func _has_station_piece(piece: Resource) -> bool:
	return piece.scene == null or _known_pieces.has(piece.scene.resource_path)


func _collect_stations() -> void:
	for node: Node in _stations():
		node.update()
		for slot in node.output.inventory.slots:
			if not slot.is_empty():
				_stash[slot.item] = _stash.get(slot.item, 0) + slot.quantity
				load("res://game/systems/events/game_events.gd").produced.emit(slot.item, slot.quantity)
				node.output.inventory.remove_item(slot.item, slot.quantity)
		node.update()


## Mette nelle stazioni quello che i traguardi chiedono (una ricetta alla volta per stazione).
func _load_stations() -> void:
	for goal: Dictionary in _goals():
		var plan := _plan(goal.cost if goal.has("cost") else {goal.item: _stock(goal.item) + 1})
		for step: Array in plan.steps:
			var recipe: Resource = step[0]
			if not recipe.queued:
				continue
			var left: int = step[1]
			var same: Array = _stations().filter(func(node: Node) -> bool: return node.station == recipe.station and (node.material.is_empty() or recipe.ingredients.has(node.material.item)))
			for n in same.size():        # con due stazioni uguali, metà per una
				var node: Node = same[n]
				var times := ceili(left / float(same.size() - n))
				for item: Resource in recipe.ingredients:
					times = mini(times, _stock(item) / recipe.ingredients[item])
				if times <= 0:
					continue
				left -= times
				for item: Resource in recipe.ingredients:
					var moved: int = node.put(item, recipe.ingredients[item] * times)
					_spend(item, moved)
				_clock += UI_SECONDS.station


func _build(piece: Resource) -> bool:
	var plot := _plot()
	if not plot:
		return false
	for x in plot.cells:
		for z in plot.cells:
			var spot := Vector3i(x, z, SPOT_STATION)
			if plot.check(piece, spot) == "":
				for item: Resource in piece.cost:
					_spend(item, piece.cost[item])
				plot.place(piece, spot)
				load("res://game/systems/events/game_events.gd").built.emit(piece)
				_look_at_stations()
				_mark("costruito: %s" % piece.display_name)
				return true
	_note("non c'è posto per %s" % piece.display_name)
	return false


# --- muoversi, raccogliere, combattere ---------------------------------------------------------------------------------------

## Raccoglie nella mappa attuale quello che serve, il più vicino prima, finché c'è posto e tempo. Quante cose ha preso.
func _gather_here(need: Dictionary, seconds: float, wander: bool) -> int:
	var until := _clock + seconds
	var got := 0
	while _clock < until and not _player.dead:
		await physics_frame              # mai un giro senza un fotogramma
		if wander and _hunted():         # il branco sta arrivando: si esce con quello che c'è
			_count.hunted = _count.get("hunted", 0) + 1
			break
		if await _danger():
			continue
		if _life_ahead() < _player.health.max_health * 0.35 and wander:
			if not await _heal():
				if not await _heal_up(0.6) and got > 0:   # senza niente da mangiare e senza bottino da salvare raccoglie lo stesso
					break
		var goal := _nearest_useful(need, wander)
		if not goal:
			break
		var before := _bag_total()
		if await _take(goal):
			var gained := _bag_total() - before
			got += maxi(gained, 0)
			need = _raw_needs()
		if _bag_full():
			break
	return got


## Il branco arriva fra poco, o è già qui (Hunt).
func _hunted() -> bool:
	var hunt: Node = _main.map.get_node_or_null(^"Hunt")
	return hunt != null and hunt.phase > 0 and (hunt.phase == 2 or hunt.seconds() < 30.0)


func _bag_total() -> int:
	var total := 0
	for slot in _player.inventory.slots:
		total += slot.quantity
	return total


func _bag_full() -> bool:
	return _player.inventory.slots.all(func(slot: Object) -> bool: return not slot.is_empty())


## Il nodo, baule o nemico utile più vicino (un nemico conta come 6 m più lontano: si va da lui se dà quello che serve).
func _nearest_useful(need: Dictionary, wander: bool) -> Node3D:
	var best: Node3D
	var best_distance := INF
	for node: Node3D in _resource_nodes(_main.map):
		if node in _avoid or not _player.can_gather(node) or not (need.has(node.drop) or (node.extra_drop and need.has(node.extra_drop))):
			continue
		var distance := _flat(node.global_position) * (1.0 if node.drop.id in PLAIN else SOUGHT)
		if distance < best_distance:
			best = node
			best_distance = distance
	if wander or _player.held:
		for body: Node3D in get_nodes_in_group(&"containers"):
			if body in _avoid or not body.has_node(^"Loot") or body.get_node(^"Loot").keep or body.get_node(^"Loot").inventory.slots.all(func(s: Object) -> bool: return s.is_empty()):
				continue
			var distance := _flat(body.global_position) * 0.6
			if distance < best_distance:
				best = body
				best_distance = distance
		for body: Node3D in get_nodes_in_group(ENEMY_GROUP):
			if body in _avoid or not body.has_method(&"unaware") or not _alive(body) or not _player.held \
					or _player.health.health < _player.health.max_health * 0.35:   # malconcio non va a cercarli
				continue
			var distance := _flat(body.global_position) + 6.0
			if distance < best_distance:
				best = body
				best_distance = distance
	return best


func _resource_nodes(map: Node) -> Array:
	var out := []
	var script: Script = load("res://game/systems/harvest/resource_node.gd")
	for node in map.find_children("*", "StaticBody3D", true, false):
		var s: Script = node.get_script()
		while s and s != script:
			s = s.get_base_script()
		if s and node.hits > 0 and not node.is_queued_for_deletion():
			out.append(node)
	return out


func _alive(body: Node) -> bool:
	var health := body.get_node_or_null(^"Health")
	return health != null and health.is_alive()


## Va dalla cosa e la prende (o la combatte). Falso = non ci è arrivato.
func _take(goal: Node3D) -> bool:
	if goal.is_in_group(ENEMY_GROUP):
		return await _fight(goal)
	var container := goal.has_node(^"Loot")
	if not await _walk_to(goal, 1.5 if container else 0.9):
		if is_instance_valid(goal) and not _player.dead and not _threat():
			_avoid.append(goal)
			_count.stuck += 1
		return false
	if container:
		if _player.container == null:
			_player.choose_container(goal.get_node(^"Loot"))
		var loot: LootContainer = goal.get_node(^"Loot")
		var work := loot.work_left()
		_player.gather()
		await _wait(1.2 + work)
		if work > 0.0 and is_instance_valid(loot) and not loot.opened:   # l'hanno interrotto: ci riprova
			return false
		if is_instance_valid(goal) and goal.has_node(^"Loot"):
			goal.get_node(^"Loot").take_all(_player)
			_main.get_node("Hud").close_panels()
			await _wait(UI_SECONDS.loot)
			if is_instance_valid(goal):
				_avoid.append(goal)
		return true
	var id := goal.get_instance_id()
	_player.gathering = true
	await _until(func() -> bool:
		return not is_instance_id_valid(id) or instance_from_id(id).is_queued_for_deletion() or _threat() or _player.dead or _bag_full(), 12.0)
	_player.gathering = false
	await _until(func() -> bool: return _player.is_free(), 2.0)
	if is_instance_id_valid(id) and not _threat() and not _bag_full() and not instance_from_id(id).is_queued_for_deletion():
		_avoid.append(goal)
	return true


## Un nemico sveglio e vicino: si combatte (o si scappa).
func _threat() -> Node3D:
	var best: Node3D
	var best_distance := 7.0
	for body: Node3D in get_nodes_in_group(ENEMY_GROUP):
		if body.has_method(&"unaware") and _alive(body) and not body.unaware():   # i manichini non hanno `unaware`
			var distance := _flat(body.global_position)
			if distance < best_distance:
				best = body
				best_distance = distance
	return best


func _danger() -> bool:
	var enemy := _threat()
	if not enemy:
		return false
	await _fight(enemy)
	await physics_frame                  # chi chiama ricomincia da capo: mai un giro senza un fotogramma
	return true


func _fight(enemy: Node3D, seconds := 60.0) -> bool:
	if not _player.held or not _player.held.attack:
		_take_supplies()
		if not _player.held or not _player.held.attack:
			return await _flee()
	if _flat(enemy.global_position) > 7.5 and not await _walk_to(enemy, 5.0):   # più vicino ci va da solo, col bersaglio agganciato
		if is_instance_valid(enemy):
			_avoid.append(enemy)
		return false
	var end := _clock + seconds
	var dodged := {}
	var backing := false             ## aspetta che la cura torni, lontano dai colpi
	while is_instance_valid(enemy) and _alive(enemy) and not _player.dead and _clock < end:
		_player.set_enemy_target(enemy.get_node(^"Health"), true)
		var share: float = _life_ahead() / _player.health.max_health
		if share < 0.6 and not await _heal(true) and share < 0.3 and not _holding and _best_cure() == null:   # la cura arriva man mano: si mangia presto. Davanti al suo fuoco non scappa
			_player.attacking = false
			return await _flee()
		if share < 0.35 and _player.cure_left() > 0.0 and is_instance_valid(enemy):   # la prossima cura deve ancora tornare: tiene le distanze finché può
			backing = true
			_steer(((_player.global_position - enemy.global_position) * Vector3(1, 0, 1)).normalized())
		elif backing:
			backing = false
			_release()
		_player.attacking = not backing
		_sing()
		if _moves:
			_use_moves(enemy)
		await _dodge_blows()
		for warning in _warnings():
			if not is_instance_valid(warning):   # esploso mentre si schivava quello prima
				continue
			if not dodged.has(warning) and warning.covers(_player.global_position):
				dodged[warning] = true
				if _rng.randf() < _skill:
					_player.attacking = false
					var away: Vector3 = (_player.global_position - warning.global_position) * Vector3(1, 0, 1)
					_steer(away.normalized() if away.length() > 0.1 else Vector3.RIGHT)
					_player.dodge()
					await _wait(0.5)
					_release()
		await physics_frame
	_player.attacking = false
	if backing:
		_release()
	return true


## Un colpo normale (morso, pugno) in arrivo da vicino: lo schiva una parte delle volte, come chi ha imparato a leggerlo.
func _dodge_blows() -> void:
	for body: Node3D in get_nodes_in_group(ENEMY_GROUP):
		if not body.has_method(&"unaware") or body.state != ENEMY_ATTACK or _flat(body.global_position) > ON_HIM:
			_swinging.erase(body.get_instance_id())
			continue
		if _swinging.has(body.get_instance_id()):
			continue
		_swinging[body.get_instance_id()] = true
		if _rng.randf() > _skill * DODGE_SHARE or _player.dodge_left() > 0.0:
			continue
		await _until(func() -> bool: return not is_instance_valid(body) or body.blow_left() <= 0.2 or not is_finite(body.blow_left()), 2.0)
		if _player.dead or not is_instance_valid(body):
			return
		_player.attacking = false
		_steer(_player.global_basis.x if _rng.randf() < 0.5 else -_player.global_basis.x)
		_player.dodge()
		_count.dodges = _count.get("dodges", 0) + 1
		await _wait(0.45)
		_release()
		return


## L'urlo pronto e a tiro. Finché nessuno gli è addosso tiene premuto, per dire tutte le parole che sa, e comincia un po' prima;
## appena qualcuno gli arriva addosso lascia, ed esce con quelle dette.
func _sing() -> void:
	var song: Resource = _player.galdr.chosen()
	var near := _flat_threat()
	if near < ON_HIM:
		_player.galdr.let_go()
	if song and near < (4.0 if _progress.words_known() == 1 else 6.0) and _player.galdr.ready_to_sing(song) and _player.galdr.sing(near >= ON_HIM):
		_count.songs = _count.get("songs", 0) + 1


## Giro e Balzo, fino a un paio di secondi dopo che sono tornati: il Balzo per arrivare addosso a qualcuno o per fermargli il
## colpo, il Giro col bersaglio a portata.
func _use_moves(enemy: Node3D) -> void:
	if not is_instance_valid(enemy):
		return
	var far := _flat(enemy.global_position)
	for move: Resource in _player.moves.ALL:
		if not _player.moves.known(move) or not _player.moves.fits(move) or _player.moves.left(move) > 0.0:
			if _thumb.erase(move.id) and _player.moves.left(move) > 0.0:
				_count.moves = _count.get("moves", 0) + 1
			continue
		if not _thumb.has(move.id):
			_thumb[move.id] = _clock + _rng.randf_range(0.2, 2.5)
		var action: Resource = _player.moves.now(move).action
		var useful: bool = far > 2.5 or enemy.get("state") == ENEMY_ATTACK if action.leap > 0.0 else (action.arrows > 1 or far < 2.3)
		if _clock >= _thumb[move.id] and useful:
			_player.use_move(move)
			return


func _scatter(props: Node3D, _place: Resource) -> void:
	props.enemy_pack = Vector2i.ONE


func _flat_threat() -> float:
	var enemy := _threat()
	return _flat(enemy.global_position) if enemy else INF


## Avvisi a terra ancora da scoppiare (li raccoglie `node_added`: cercarli nella scena a ogni fotogramma costa troppo).
func _warnings() -> Array:
	_signs = _signs.filter(func(sign: Variant) -> bool: return is_instance_valid(sign) and sign.is_inside_tree())
	return _signs


## Vita di adesso più quella che sta tornando: con un boccone già in corso non se ne mangia subito un altro.
func _life_ahead() -> float:
	return _player.health.health + _player.health.mending()


## La cura più forte che ha addosso, anche se adesso deve aspettare (null = nessuna).
func _best_cure() -> Resource:
	var best: Resource
	for slot in _player.inventory.slots:
		if not slot.is_empty() and slot.item.heal > 0.0 and (best == null or slot.item.heal > best.heal):
			best = slot.item
	return best


## In uno scontro (`strong`) la cura più forte che non va sprecata, perché la prossima fa aspettare; fuori, la più debole.
func _heal(strong := false) -> bool:
	var lost: float = _player.health.limit() - _life_ahead()
	var slots: Array = _player.inventory.slots.filter(func(slot: Object) -> bool: return not slot.is_empty() and slot.item.heal > 0.0)
	slots.sort_custom(func(a: Object, b: Object) -> bool: return a.item.heal > b.item.heal if strong else a.item.heal < b.item.heal)
	if strong:                       # quelle che renderebbero più di quanto manca, in fondo
		slots = slots.filter(func(slot: Object) -> bool: return slot.item.heal * 0.8 <= lost) + slots.filter(func(slot: Object) -> bool: return slot.item.heal * 0.8 > lost)
	for slot in slots:
		if not _player.can_use_now(slot.item):
			continue
		_player.attacking = false        # si mangia camminando: smette di colpire e si allontana un attimo
		_player.gathering = false
		await _until(func() -> bool: return _player.is_free() or _player.dead, 1.5)
		if _player.dead or not _player.use_item(slot.item):
			return false
		var foe := _threat()
		if foe:
			_steer(((_player.global_position - foe.global_position) * Vector3(1, 0, 1)).normalized())
		await _until(func() -> bool: return _player.is_free() or _player.dead, 1.5)
		_release()
		_count.meals = _count.get("meals", 0) + 1
		return true
	return await _mix()


## Un unguento da quello che c'è nello zaino, anche lontano da casa; al giro dopo lo usa.
func _mix() -> bool:
	if _threat():
		return false
	for recipe: Resource in _recipes:
		if recipe.station == &"" and recipe.result.heal > 0.0 and _can_use(recipe) \
				and recipe.ingredients.keys().all(func(i: Resource) -> bool: return _player.inventory.get_item_count(i) >= recipe.ingredients[i]):
			for item: Resource in recipe.ingredients:
				_player.inventory.remove_item(item, recipe.ingredients[item])
			_player.inventory.add_item(recipe.result, recipe.result_quantity)
			await _wait(UI_SECONDS.craft + recipe.craft_time)
			return true
	return false


## Mangia e si medica finché la vita non arriva a `share` (da sola non torna): vero se ci è riuscito.
func _heal_up(share: float) -> bool:
	while not _threat() and not _player.dead and _player.health.health < _player.health.limit() * share:
		if _player.health.mending() > 0.0:
			await _wait(0.5)
			continue
		if _main.map.persistent:        # in casa attinge ai bauli
			_take_supplies()
		if not await _heal():
			return false
		await _wait(0.5)
	return not _threat() and not _player.dead


## Troppo pericoloso: corre verso il bordo più vicino e torna a casa.
func _flee() -> bool:
	_count.fled += 1
	_note("scappa da %s (vita %d%s)" % [_main.place.title, _player.health.health, "" if _player.held else ", senza arma"])
	if not _main.map.persistent:
		await _go_home()
		return false
	await physics_frame              # nemici ancora lontani: chi chiama ricomincia, mai un giro senza un fotogramma
	var end := _clock + 12.0         # a casa non si esce: si corre via da lui finché molla
	while _clock < end and _threat() and not _player.dead:
		var away: Vector3 = _player.global_position - _threat().global_position
		await _step_towards(_player.global_position + (away * Vector3(1, 0, 1)).normalized() * 6.0)
	_release()
	return false


func _go_home() -> void:
	if _main.map.persistent or _player.dead:
		return
	var edge: Node = _main.map.get_node_or_null(^"MapEdge")
	if edge:
		var p := _player.global_position
		var out := Vector3(signf(p.x) * edge.exit_at, p.y, p.z) if absf(p.x) > absf(p.z) else Vector3(p.x, p.y, signf(p.z) * edge.exit_at)
		await _walk_point(out, 1.0, 40.0, false)
	if _player.dead:
		return
	_clock += UI_SECONDS.travel
	_main._end_day(false)            # nel gioco si passa dal plastico, che chiude la giornata
	_main.go_home()
	await _loaded()


## Aspetta che la schermata di caricamento abbia finito.
func _loaded() -> void:
	_loading = true
	await process_frame
	while _player.process_mode == Node.PROCESS_MODE_DISABLED or _main.get_node("LoadingScreen").visible:
		await process_frame
	_loading = false
	await _frames(3)


func _travel(place: Resource) -> void:
	_release()
	_count.visits[place.id] = _count.visits.get(place.id, 0) + 1
	_clock += UI_SECONDS.travel
	_main._show_world_map(false)
	await _frames(2)
	_main._on_place_entered(place)
	await _loaded()
	if _first(place.id):
		_mark("prima volta: %s" % place.title)
	var omen: Resource = root.get_node("Seasons").omens.at(place)
	if omen:
		_mark("presagio: %s, %s" % [place.title, omen.title])


func _walk_to(goal: Node3D, stop: float) -> bool:
	var id := goal.get_instance_id()
	var end := _clock + 45.0
	while _clock < end and is_instance_id_valid(id) and not _player.dead:
		if not goal.is_in_group(ENEMY_GROUP) and _threat():
			_release()
			return false
		if _flat(goal.global_position) <= stop or (_player.target == goal and _flat(goal.global_position) < 1.6):
			_release()
			return true
		if not await _step_towards(goal.global_position):
			break
	_release()
	return is_instance_id_valid(id) and _flat(goal.global_position) <= stop + 0.6


func _walk_point(at: Vector3, stop: float, seconds: float, careful := true) -> bool:
	var end := _clock + seconds
	while _clock < end and not _player.dead:
		if careful and _threat():
			break
		if _flat(at) <= stop:
			_release()
			return true
		if not await _step_towards(at):
			break
	_release()
	return false


var _slow := 0
var _side := 1.0

## Un quarto di secondo di cammino verso il punto; se non avanza gira attorno all'ostacolo. Falso = bloccato del tutto.
func _step_towards(at: Vector3) -> bool:
	var to := (at - _player.global_position) * Vector3(1, 0, 1)
	var from := _player.global_position
	_steer(to.normalized())
	await _wait(0.25)
	if ((_player.global_position - from) * Vector3(1, 0, 1)).length() > 0.25:
		_slow = maxi(_slow - 1, 0)
		return true
	_slow += 2
	if _slow > 24:
		_slow = 0
		return false
	if _slow % 8 == 0:
		_side = -_side
	_steer(to.normalized().rotated(Vector3.UP, _side * PI * (0.5 if _slow < 12 else 0.75)))
	await _wait(0.35 + 0.1 * _slow)
	return true


func _steer(dir: Vector3) -> void:
	var cam := root.get_camera_3d()
	var d := dir.rotated(Vector3.UP, -cam.global_rotation.y) if cam else dir
	for pair: Array in [["move_right", d.x], ["move_left", -d.x], ["move_down", d.z], ["move_up", -d.z]]:
		if pair[1] > 0.02:
			Input.action_press(pair[0], pair[1])
		else:
			Input.action_release(pair[0])


func _release() -> void:
	for action: String in ["move_right", "move_left", "move_down", "move_up"]:
		Input.action_release(action)


func _flat(at: Vector3) -> float:
	return ((at - _player.global_position) * Vector3(1, 0, 1)).length()


func _wait(seconds: float) -> void:
	var end := _clock + seconds
	while _clock < end:
		await process_frame


func _until(done: Callable, seconds: float) -> bool:
	var end := _clock + seconds
	while _clock < end:
		if done.call():
			return true
		await process_frame
	return done.call()


func _frames(count: int) -> void:
	for i in count:
		await physics_frame


# --- cosa c'è nelle mappe (come test_progression.gd) -----------------------------------------------------------------------

func _sources(place: Resource) -> Dictionary:
	if _place_sources.has(place.id):
		return _place_sources[place.id]
	var out := {}
	var map: Node = place.map_scene.instantiate()
	_scan(map, out)
	var props := map.get_node_or_null(^"Props")
	if props:
		for property in props.get_property_list():
			if not property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
				continue
			var value: Variant = props.get(property.name)
			for thing: Variant in (value if value is Array else [value]):
				if thing is PackedScene:
					var node: Node = thing.instantiate()
					_scan(node, out)
					node.free()
				elif thing is Resource and &"tool_family" in thing and str(property.name).begins_with("chest"):
					out[thing.id] = [0, 0]
		var always: Array = ["res://game/world/pickup/pickup_branch.tscn", "res://game/world/pickup/pickup_stone.tscn", "res://game/world/tree_pine/tree_pine.tscn"]
		if &"rocks" in props and props.rocks > 0:
			always.append("res://game/world/rock/rock.tscn")
		for path: String in always:
			if ResourceLoader.exists(path):
				var node: Node = load(path).instantiate()
				_scan(node, out)
				node.free()
	map.free()
	_place_sources[place.id] = out
	return out


func _scan(node: Node, out: Dictionary) -> void:
	if &"drop" in node and node.drop:
		var family: int = node.tool.tool_family if node.tool else 0
		_source(out, node.drop, family, node.tier)
		if &"extra_drop" in node and node.extra_drop:
			_source(out, node.extra_drop, family, node.tier)
	if &"data" in node and node.data and &"chance_drops" in node.data:
		for item: Resource in node.data.drops.keys() + node.data.chance_drops.keys():
			_source(out, item, 0, 0)
	for child in node.get_children():
		_scan(child, out)


func _source(out: Dictionary, item: Resource, family: int, tier: int) -> void:
	var known: Variant = out.get(item.id)
	if known == null or known[1] > tier:
		out[item.id] = [family, tier]


func _load_all(dir: String) -> Array:
	var out := []
	for file in ResourceLoader.list_directory(dir):
		if file.ends_with("/"):
			out.append_array(_load_all(dir + file))
		elif file.ends_with(".tres"):
			out.append(load(dir + file))
	return out


func _report() -> void:
	print("\n== RIASSUNTO: %.0f minuti di gioco in %.0f s ==" % [_clock / 60.0, (Time.get_ticks_msec() - _started_ms) / 1000.0])
	for line in _log:
		print(line)
	print("livello %d, focolare %d, Forza %d, re %d" % [_progress.level, _hearth.level, _player.power(), _progress.kings.size()])
	print("morti %d, fughe %d, nemici uccisi %d, colpi presi %d (%d di vita), schivate %d, mosse %d, mangiato %d, sacchi ripresi %d, cose irraggiungibili %d" % [_count.deaths, _count.fled,
			_count.kills, _count.hits, _count.damage, _count.get("dodges", 0), _count.get("moves", 0), _count.get("meals", 0), _count.get("sacks", 0), _count.stuck])
	print("visite: ", _count.visits)
	print("raccolto: ", _count.gathered)
	print("speso in riparazioni: ", _count.mended)
	var goals := _goals()
	print("adesso punta a: ", ", ".join(goals.slice(0, 5).map(func(g: Dictionary) -> String:
		return g.item.display_name if g.has("item") else (g.piece.display_name if g.has("piece") else "focolare"))))
