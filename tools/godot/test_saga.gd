extends SceneTree
## Prova headless della saga (docs/progression.md → «La storia»): dati a posto (ogni obiettivo e richiesta nomina cose che
## esistono), la catena si chiude tutta coi fatti di gioco in ordine e non chiede mai una cosa chiusa, versi e nome, pietre
## (una a uscita, Fama una volta sola), richieste dei corvi sempre possibili a ogni stadio, «Segna» con zaino e bauli, premi
## con lo zaino pieno, salvataggio a metà strada, segnalatore, pannello e pietra di casa in gioco.
## timeout 110 Godot_Game_Engine_4.7.2_console.exe --headless --path . --fixed-fps 60 --script tools/godot/test_saga.gd
## Scrive su un file di prova (user://test_saga/), mai sul salvataggio vero.

const SAVE := "user://test_saga/character.json"
const TITLE_MOST := [206.0, 238.0]      ## px del titolo nel segnalatore, col contatore accanto e senza
const TEXT_MOST := 78                   ## lettere: oltre, le righe sotto il titolo diventano tre

var _errors := 0
var _main: Node
var _save: Node
var _progress: Node
var _saga: Node
var _hearth: Node
var _seasons: Node
var _catalog: Script
var _events: Script
var _book: Script


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_save = root.get_node("SaveGame")
	_progress = root.get_node("Progress")
	_saga = root.get_node("Saga")
	_hearth = root.get_node("Hearth")
	_seasons = root.get_node("Seasons")
	_catalog = load("res://game/systems/saga/catalog.gd")
	_events = load("res://game/systems/events/game_events.gd")
	_book = load("res://game/systems/crafting/recipe_book.gd")
	_save.path = SAVE
	DirAccess.make_dir_recursive_absolute(SAVE.get_base_dir())
	for copy: String in ["", ".bak", ".day.bak"]:   # quelle della prova prima: il gioco le leggerebbe al posto del file che non c'è
		DirAccess.remove_absolute(SAVE + copy)
	root.size = Vector2i(1280, 720)
	_data()
	await _whole_chain()
	_names()
	_stones()
	await _ravens()
	await _in_game()
	await _scenes()
	print("SAGA %s" % ("ok" if _errors == 0 else "%d errori" % _errors))
	quit(0 if _errors == 0 else 1)


# --- dati -----------------------------------------------------------------

func _data() -> void:
	var seen := {}
	var wrong: Array[String] = []
	var font: Font = load("res://assets/fonts/barlow/BarlowCondensed-Medium.ttf")
	for objective in _saga.objectives() + _saga.ravens.all():
		if seen.has(objective.id):
			wrong.append("%s doppio" % objective.id)
		seen[objective.id] = true
		var width: float = font.get_string_size(objective.title, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x
		if width > TITLE_MOST[int(objective.quantity == 1)] or objective.text.length() > TEXT_MOST or objective.text == "":
			wrong.append("%s: testo lungo o vuoto (titolo %d px)" % [objective.id, width])
		if not _exists(objective):
			wrong.append("%s: %s:%s non esiste" % [objective.id, objective.event, objective.target])
		if objective.fame < 50 or objective.fame > 300 or objective.quantity < 1:
			wrong.append("%s: Fama o quantità fuori misura" % objective.id)
		if objective.place != &"" and _catalog.place(objective.place) == null:
			wrong.append("%s: luogo %s" % [objective.id, objective.place])
	_check(wrong.is_empty(), "%d obiettivi e %d richieste: id, testi e bersagli a posto %s"
			% [_saga.objectives().size(), _saga.ravens.all().size(), "\n        ".join(wrong)])
	for chapter in _saga.chapters():
		_check(chapter.lines.size() == 4 and chapter.written_by.size() == 4
				and chapter.written_by.all(func(id: StringName) -> bool: return seen.has(id)), "strofa di «%s»: quattro versi, ognuno col suo passo" % chapter.title)
	var stones: Array = _saga.all_stones()
	var apart: Array[String] = []
	for file in ResourceLoader.list_directory("res://data/places/"):
		var real: Resource = load("res://data/places/" + file)
		var light: Resource = _catalog.place(real.id)
		if light == null or [light.title, light.difficulty, light.kings_needed, light.hearth_needed, light.king, light.is_open(), light.kind == 3] \
				!= [real.title, real.difficulty, real.kings_needed, real.hearth_needed, real.king, real.is_open(), real.kind == 3]:
			apart.append(real.id)
	_check(apart.is_empty() and _catalog.PLACES.size() == ResourceLoader.list_directory("res://data/places/").size(),
			"Catalog.PLACES dice le stesse cose dei luoghi %s" % str(apart))
	_check(stones.size() == 14 and stones.all(func(s: Resource) -> bool: return s.text.count("\n") == 1 and s.text.length() < 190),
			"14 pietre, due capoversi l'una")


func _exists(objective: Resource) -> bool:
	match objective.event:
		&"gathered", &"looted", &"made":
			return (_catalog.item(objective.target) != null or _coming(objective.target)) \
					and objective.or_targets.all(func(id: StringName) -> bool: return _catalog.item(id) != null)
		&"made_set":
			return not _saga._recipes_for(objective).is_empty() or _coming(objective.target)
		&"built":
			return _catalog.piece(objective.target) != null or _coming(objective.target)
		&"killed", &"king":
			return ResourceLoader.exists("res://data/enemies/%s.tres" % objective.target)
		&"place":
			return _catalog.place(objective.target) != null
		&"seal", &"hearth", &"stone", &"chest", &"floor":
			return true
	return false


## Pezzi che un altro ramo di lavoro porta con sé: qui la catena li salta, la prova lo dice.
func _coming(id: StringName) -> bool:
	print("  --  %s non c'è ancora: la saga lo salta" % id)
	return false                         # nel gioco unito non manca più niente


# --- la catena intera -----------------------------------------------------

func _whole_chain() -> void:
	_save.enabled = false
	for place in _catalog.places():              # le terre ancora senza mappa: qui si prova la catena, non la mappa
		if not place.is_open():
			print("  --  %s non ha ancora la mappa" % place.id)
			place.map_path = "-"
	_reset()
	var closed := [0]
	var openings: Array[int] = []
	var counter := func(_o: Resource) -> void: closed[0] += 1
	var opener := func(chapter: int) -> void: openings.append(chapter)
	_saga.completed.connect(counter)
	_saga.chapter_opened.connect(opener)
	var steps: int = _saga.objectives().filter(func(o: Resource) -> bool: return _saga._known(o)).size()
	var locked: Array[String] = []
	var stuck := ""
	for i in steps:
		var step: Resource = _saga.current()
		if not step:
			break
		# La Fama della saga da sola è circa un terzo di quella che si fa: qui si misura il resto con lo stesso passo.
		var wall: String = _saga.blocked(step)
		if wall.contains("livello"):
			_progress.level = maxi(_progress.level, _level_with(step))
			wall = _saga.blocked(step)
		if wall:
			locked.append("%s: %s" % [step.id, wall])
		_do(step)
		for frame in 4:
			await process_frame
		if _saga.current() == step:
			stuck = step.id
			break
	_check(stuck == "" and _saga.current() == null, "la catena si chiude tutta coi fatti in ordine (%d passi)%s" % [closed[0], " fermo a " + stuck if stuck else ""])
	_events.place_entered.emit(_catalog.place(&"place_barrow_nameless"))
	_events.happened.emit(&"floor", &"place_barrow_nameless")
	_check(_saga.deepest() == 15 and _saga.tally(&"floor") == 21, "il piano più profondo è di una discesa sola, non la somma")
	_check(locked.is_empty(), "nessun passo chiede una cosa chiusa %s" % "\n        ".join(locked))
	_check(openings == [1, 2, 3, 4], "gli atti si aprono in ordine: %s" % str(openings))
	var unwritten := 0
	for chapter in _saga.chapters():
		for i in 4:
			unwritten += int(not _saga.is_written(chapter, i))
	_check(unwritten == 0, "a saga finita ci sono tutti i versi")
	_saga.completed.disconnect(counter)
	_saga.chapter_opened.disconnect(opener)

	# Partita ricominciata: tutto a zero, senza annunci
	var noise := [0]
	var listener := func(_t: String, _s: String) -> void: noise[0] += 1
	_events.announced.connect(listener)
	_reset()
	await process_frame
	_check(_saga.current().id == &"saga_wood" and _saga.stones.is_empty() and _saga.hero_name == "" and noise[0] == 0, "partita nuova: saga da capo, in silenzio")
	_events.announced.disconnect(listener)


## Il livello che la tabella di marcia promette a chi arriva a quel passo (docs/progression.md).
func _level_with(step: Resource) -> int:
	return [5, 12, 18, 24, 25][step.chapter]


## Fa succedere un passo coi segnali del gioco, come lo farebbe chi gioca.
func _do(step: Resource) -> void:
	var missing: int = step.quantity - _saga.count(step)
	match step.event:
		&"gathered":
			_events.gathered.emit(_catalog.item(step.target), missing)
		&"looted":
			_events.looted.emit(_catalog.item(step.target), missing)
		&"made":
			_events.crafted.emit(_catalog.item(step.or_targets[-1] if step.or_targets else step.target), missing)   # dove si sceglie vale anche l'ultimo
		&"made_set":
			_events.produced.emit(_saga._recipes_for(step)[0].result, missing)
		&"built":
			_put_piece(step.target)
			_events.built.emit(_catalog.piece(step.target))
		&"killed":
			for i in missing:
				_events.enemy_killed.emit(load("res://data/enemies/%s.tres" % step.target), null)
		&"place":
			_events.place_entered.emit(_catalog.place(step.target))
		&"king":
			_progress.beat_king(step.target)
		&"seal":
			var ring := int(String(step.target))
			var lands: Array = _catalog.places().filter(func(p: Resource) -> bool: return p.difficulty == ring and p.king == &"")
			for i in missing:
				_progress.add_seal(ring, lands[i % lands.size()].id)
		&"hearth":
			_hearth.raise()
		&"floor":
			_events.place_entered.emit(_catalog.place(&"place_barrow_nameless"))   # una discesa nuova riparte dal primo piano
			for i in step.quantity:
				_events.happened.emit(&"floor", &"place_barrow_nameless")
		&"stone":
			for stone in _saga.all_stones().slice(0, step.quantity):
				_saga.read_stone(stone)


## Una stazione nella base ricordata dal salvataggio, come se fosse costruita.
func _put_piece(id: StringName, data := {}) -> void:
	var base: Dictionary = _save._loaded.get_or_add("base", {})
	var pieces: Array = base.get_or_add("pieces", [])
	pieces.append({"piece": String(id), "cell": [0, 0], "edge": 0, "data": data})


func _reset() -> void:
	_save._loaded = {}
	for part in [_hearth, _progress, _seasons, _saga, _saga.ravens]:
		part._load({})


# --- nome, pietre ---------------------------------------------------------

func _names() -> void:
	var stage: Node = _saga.stage
	_check(stage.clean_name("  Ásta-Líf 3!") == "Ásta-Líf " and stage.clean_name("x".repeat(40)).length() == stage.NAME_MAX, "il nome tiene lettere e accenti, niente numeri, al massimo 16")
	_check(stage.NAMES.all(func(n: String) -> bool: return stage.clean_name(n) == n and n.length() >= stage.NAME_MIN), "nomi proposti validi")
	_saga.set_name_chosen("Freydis")
	var last: Resource = _saga.chapters()[-1]
	_check(_saga.verse(last, 3).contains("«Freydis»") and _saga.ending == 1, "l'ultimo verso porta il nome scelto")
	var kept: Dictionary = JSON.parse_string(JSON.stringify(_saga._save()))
	_saga._load({})
	_saga._load(kept)
	_check(_saga.hero_name == "Freydis" and _saga.ending == 1, "nome e finale tornano dal salvataggio")


func _stones() -> void:
	_reset()
	# Il re: tre sigilli, poi la porta resta aperta finché è in piedi, anche per chi ci è morto dentro
	for i in 2:
		_progress.add_seal(1)
	var door: Dictionary = _saga.next_king()
	_check(door.have == 2 and door.need == 3 and not door.open, "due sigilli su tre")
	_progress.add_seal(1)
	_progress.open_barrow(_catalog.place(&"place_barrow_hunter"))
	door = _saga.next_king()
	_check(door.open and door.have >= door.need, "porta aperta e re in piedi: ti aspetta, niente altri sigilli")
	var pine: Resource = _catalog.place(&"place_pine_forest")
	var first: Resource = _saga.next_stone(pine.id)
	var fame: int = _progress.fame
	_saga.read_stone(first)
	_saga.read_stone(first)
	_check(_progress.fame == fame + _progress.FAME.stone and _saga.stones.size() == 1, "una pietra vale %d Fama, una volta sola" % _progress.FAME.stone)
	var second: Resource = _saga.next_stone(pine.id)
	_check(second != null and second != first, "la prossima visita ne porta un'altra")
	_saga.read_stone(second)
	_check(_saga.next_stone(pine.id) == null, "finite quelle del bosco, niente pietra")
	for king in _progress.KINGS.slice(0, 3):
		_progress.beat_king(king)
	_check(_saga.next_stone(pine.id) != null and _saga.next_stone(pine.id).id == &"stone_last", "dopo tre re l'ultima pietra si trova in qualunque terra")


# --- corvi ----------------------------------------------------------------

func _ravens() -> void:
	var ravens: Node = _saga.ravens
	for kings in 5:                              # 4 = dopo il finale: i corvi continuano a venire
		_reset()
		_check(ravens.active.is_empty() and not ravens.is_open(), "focolare basso: niente corvi")
		_progress.level = [5, 13, 19, 24, 25][kings]
		for king in _progress.KINGS.slice(0, kings):
			_progress.beat_king(king)
		for station in [&"build_workbench", &"build_forge", &"build_tannery", &"build_loom"].slice(0, 2 + kings):
			_put_piece(station)
		_hearth.level = 2
		_hearth.raised.emit(2)
		_check(ravens.active.size() == 3, "%d re: arrivano tre richieste" % kings)
		var bad: Array[String] = []
		var kinds := {}
		for round in 30:
			for request in ravens.requests():
				kinds[request.id] = true
				if not ravens.is_possible(request) or ravens.count(request) != 0 and round == 0:
					bad.append(request.id)
			await _serve(ravens, ravens.requests()[round % ravens.active.size()])
			_seasons.day_passed.emit(round)
			if ravens.active.size() != 3:
				bad.append("sono %d" % ravens.active.size())
		_check(bad.is_empty() and kinds.size() >= 8, "%d re: sempre tre, sempre possibili, %d diverse in 30 uscite %s" % [kings, kinds.size(), str(bad)])

	var request: Resource = ravens.requests()[0]
	var other: Resource = ravens.requests()[1]
	_check(ravens.swap(request) and not request.id in ravens.active and not ravens.swap(other), "se ne cambia una a uscita, non due")
	_seasons.day_passed.emit(99)
	_check(ravens.can_swap, "uscita dopo: si può cambiare di nuovo")
	var all: Array = ravens._all
	var only: Array[ObjectiveData] = [ravens.requests()[0]]
	ravens._all = only
	_saga.note(only[0].event, only[0].target, 1)
	var so_far: int = ravens.count(only[0])
	_check(not ravens.swap(only[0]) and ravens.can_swap and ravens.count(only[0]) == so_far, "non c'è altro da chiedere: resta quella, col suo conto")
	ravens._all = all

	# Il conto parte da quando il corvo arriva, e torna dal salvataggio
	var wolves: Resource = ravens.all().filter(func(o: Resource) -> bool: return o.id == &"req_wolves")[0]
	_saga.note(&"killed", &"enemy_wolf", 50)
	ravens._load({"active": ["req_wolves"], "base": {"req_wolves": _saga.tally(&"killed", &"enemy_wolf")}})
	_saga.note(&"killed", &"enemy_wolf", 3)
	var kept: Dictionary = JSON.parse_string(JSON.stringify(ravens._save()))
	ravens._load({})
	ravens._load(kept)
	_check(ravens.count(wolves) == 3 and ravens.active == ([&"req_wolves"] as Array[StringName]), "richiesta a metà: 3 lupi su 4 anche dopo aver ricaricato")

	# Partita di prima dei corvi, col focolare già alto: le prime tre arrivano tornando a casa. Un file sporco non fa danni
	ravens._load({})
	_events.place_entered.emit(_catalog.place(&"place_base"))
	_check(ravens.active.size() == 3 and ravens.unseen, "focolare già alto: le prime tre arrivano a casa")
	ravens._load({"active": ["req_wolves", "req_sparita", "req_wolves"], "past": null})
	_saga._load({"stones": ["stone_pine_1", "stone_sparita"], "done": ["saga_wood", "saga_sparita"]})
	_check(ravens.active.size() == 1 and _saga.stones.size() == 1 and _saga.current().id == &"saga_stone", "file con cose sparite o doppie: si salta quello che non c'è")
	var closed_then: Array = _saga.done.duplicate()
	_saga._load({"done": ["saga_runekeeper_coat"]})
	_check(_saga.done == [&"saga_epic_coat"], "impresa che ha cambiato nome: resta chiusa")
	_saga._load({"done": ["saga_warden_weapon"]})
	_check(_saga.done == [&"saga_raven_weapon"], "chi aveva fatto l'arma del guardiano non rifà quella del corvo")
	var up_to := func(id: StringName) -> Array:
		var ids: Array = _saga.objectives().map(func(o: Resource) -> StringName: return o.id).filter(func(each: StringName) -> bool: return each != &"saga_mending_bench")
		return ids.slice(0, ids.find(id) + 1)
	_saga._load({"done": up_to.call(&"saga_pickaxe_iron")})
	_check(_saga.current().id == &"saga_sword" and &"saga_mending_bench" in _saga.done, "chi era già oltre non torna indietro per il banco delle riparazioni")
	_saga._load({"done": up_to.call(&"saga_tannery")})
	_check(_saga.current().id == &"saga_mending_bench", "chi ci arriva adesso lo trova dopo la conceria")
	# Prima di un re si chiede il grado con cui lui è tarato, mai quello dopo: se no la guida porta davanti a Vemund con la spada di ferro (balance.md → «La curva»)
	var early := []
	for step: Resource in _saga.objectives():
		if step.event == &"made" and step.chapter > 0 and _catalog.item(step.target).rarity > step.chapter - 1:
			early.append(step.id)
	_check(early.is_empty(), "nessun passo chiede un grado prima del re che lo precede %s" % [early])
	_saga._load({"stones": ["stone_pine_1"], "done": closed_then})


func _serve(ravens: Node, request: Resource) -> void:
	var before: int = ravens.served_count
	if request.event == &"stone":
		_events.happened.emit(&"stone", &"prova")
	else:
		_saga.note(request.event, request.target, request.quantity)
	await process_frame
	await process_frame
	if ravens.served_count <= before:
		_check(false, "%s non si chiude" % request.id)


# --- in gioco -------------------------------------------------------------

func _in_game() -> void:
	_save.enabled = true
	_reset()
	_saga.plays_scenes = true                    # il primo avvio com'è davvero, col file che nasce mentre si carica
	change_scene_to_file("res://game/main/main.tscn")
	while current_scene == null:
		await process_frame
	_main = current_scene
	while _main.get_node("LoadingScreen").visible:
		await process_frame
	await process_frame
	_check(_saga.stage._on and _saga.started, "primo avvio: finito il caricamento parte il prologo")
	_saga.stage._skip()
	while _saga.stage._on:
		await process_frame
	_saga.plays_scenes = false
	var hud: Node = _main.get_node("Hud")
	var player: Node = _main.get_node("Player")
	var tracker: Control = hud.get_node("Root/Play/SagaTracker")
	_check(not paused, "«Salta»: si gioca")
	_check(tracker.visible and _title(tracker, "Step") == _saga.current().title, "segnalatore: «%s»" % _title(tracker, "Step"))
	await process_frame
	_check(tracker.get_node("Panel").size.x <= 340.0 and tracker.get_node("Panel").get_global_rect().end.y < 260.0, "segnalatore stretto e lontano dal joystick (%s)" % str(tracker.get_node("Panel").get_global_rect()))

	# «Segna»: zaino + bauli della base, dove si trova quello che manca, poi si toglie da solo
	var recipe: Resource = load("res://data/recipes/recipe_tool_axe_base.tres")
	var wood: Resource = load("res://data/items/resources/res_wood_base.tres")
	var need: int = recipe.ingredients[wood]
	_saga.pin(recipe)
	var state: Dictionary = _saga.pin_state()
	_check(state.item != null, "segnata l'accetta: manca %s, %s" % [state.item.display_name, state.hint])
	player.inventory.add_item(wood, need - 1)
	var bench := _save._base_save as Callable
	_save._base_save = func() -> Dictionary:
		return {"pieces": [{"piece": "build_chest_wood", "cell": [0, 0], "edge": 0, "data": {"items": [null, [wood.resource_path, 1]]}},
				{"piece": "build_workbench", "cell": [0, 0], "edge": 0, "data": {"items": [[wood.resource_path, 9]]}}]}
	_check(_save.in_chests() == {wood.resource_path: 1} and _saga.pin_state().get("item") != wood, "conta anche i bauli, non le stazioni")
	_save._base_save = bench
	_events.crafted.emit(recipe.result, 1)
	_check(_saga.pinned == null, "fatta: il segno si toglie da solo")

	# Premi con lo zaino pieno: aspettano una casella
	var rope: Resource = load("res://data/items/resources/res_rope_base.tres")
	var stone: Resource = load("res://data/items/resources/res_stone_base.tres")
	while player.inventory.add_item(stone, 100) == 0:
		pass
	_saga.give({rope: 2})
	_check(player.inventory.get_item_count(rope) == 0 and _saga._owed.size() == 1, "zaino pieno: il premio aspetta")
	player.inventory.remove_item(stone, 100)
	await process_frame
	await process_frame
	_check(player.inventory.get_item_count(rope) == 2 and _saga._owed.is_empty(), "liberata una casella: il premio arriva")

	# Il gioco si chiude con un premio ancora fuori: arriva alla riapertura
	_saga._owed = {rope.resource_path: 2}
	var closed: Dictionary = JSON.parse_string(JSON.stringify(_saga._save()))
	player.inventory.changed.disconnect(_saga._give_owed)
	_saga._load(closed)
	_events.place_entered.emit(_catalog.place(&"place_base"))
	await process_frame
	await process_frame
	_check(player.inventory.get_item_count(rope) == 4 and _saga._owed.is_empty(), "premio rimasto fuori prima di chiudere il gioco: arriva alla riapertura")

	# Un sussurro sotto un pannello (il dono del re) sparisce e torna quando si chiude
	while _saga.stage._whispering:
		await process_frame
	var band: Control = _saga.stage.get_node("%Whisper")
	_saga.stage.whisper("Una riga di prova, lunga il giusto per restare un po' sullo schermo.")
	await create_timer(1.0).timeout
	var seen := band.modulate.a
	hud.open_panel(&"SagaPanel")
	await create_timer(0.5).timeout
	var under := band.modulate.a
	hud.close_panels()
	await create_timer(1.2).timeout
	_check(seen > 0.9 and under == 0.0 and band.modulate.a > 0.9, "il sussurro non copre i pannelli: sparisce e poi torna (%.1f, %.1f, %.1f)" % [seen, under, band.modulate.a])
	hud.open_panel(&"SagaPanel")
	await create_timer(0.5).timeout
	_saga.stage.forget()                         # «Nuova partita» col sussurro ancora in attesa sotto le Impostazioni
	_saga.stage.whisper("Riga della partita nuova.")
	hud.close_panels()
	await create_timer(2.2).timeout
	_check(band.modulate.a > 0.9 and _saga.stage.get_node("%WhisperText").get_parsed_text() == "Riga della partita nuova.", "partita nuova: il sussurro di quella vecchia non torna")

	# Due passi chiusi di fila: si salutano tutti e due
	var two: Array = _saga.objectives().slice(0, 2)
	while tracker._saluting:
		await process_frame
	for objective in two:
		_saga.completed.emit(objective)
	await create_timer(tracker.DONE_SECONDS + 0.22 + 0.4).timeout
	_check(_title(tracker, "Step") == two[1].title and tracker.get_node("%Step").modulate.a > 0.9, "due passi chiusi di fila: si vede anche il secondo")

	# Salva e ricarica a metà strada
	_events.gathered.emit(wood, 6)
	for i in 4:
		await process_frame
	var step: StringName = _saga.current().id
	_saga.pin(load("res://data/recipes/recipe_tool_pickaxe_iron.tres"))
	_save.save()
	_saga._load({})
	_save.load_data()
	_check(_saga.current().id == step and step != &"saga_wood" and _saga.pinned != null, "salvato e ricaricato: stesso passo (%s), stesso segno" % step)
	_save.enabled = false

	# Pannello: le quattro linguette, dai corvi al re
	_hearth.level = 2
	_hearth.raised.emit(2)
	await create_timer(0.5).timeout
	var raven: Node3D = _main.map.find_child("Runestone", true, false)._raven
	_check(raven != null and raven.state == Crow.State.PERCHED, "tre richieste insieme: il corvo si posa sulla pietra e ci resta")
	for tab in [&"story", &"requests", &"stones", &"records"]:
		hud.open_panel(&"SagaPanel").show_tab(tab)
		await process_frame
	var panel: Control = hud.open_panel(&"SagaPanel")
	_check(panel.get_node(^"%Slab")._look != _saga.stage.get_node(^"%Slab")._look, "la lastra del cartello e quella della Saga hanno ognuna la sua scritta")
	panel.show_tab(&"requests")
	await process_frame
	_check(panel.get_node("%Cards").get_child_count() == 3 and not _saga.ravens.unseen, "pannello: tre richieste, il corvo le sa lette")
	hud.close_panels()
	await create_timer(0.5).timeout
	_check(raven.state != Crow.State.PERCHED, "richieste lette: il corvo vola via")

	# La richiesta che conta adesso sta nel segnalatore: quella del luogo, poi l'ultima che ha fatto un passo
	var ravens: Node = _saga.ravens
	ravens._load({"active": ["req_iron_ore", "req_wolves", "req_berries"]})
	for key: StringName in [&"req_iron_ore", &"req_wolves", &"req_berries"]:
		var asked: ObjectiveData = ravens._find(key)
		ravens._base[key] = _saga.tally(asked.event, asked.target)
	_saga.changed.emit()
	await create_timer(0.3).timeout
	_check(tracker.get_node("%Raven").visible and _title(tracker, "Raven") == "Ferro da beccare", "nel segnalatore una richiesta: «%s»" % _title(tracker, "Raven"))
	_save.place = "res://data/places/place_pine_forest.tres"
	_check(ravens.now().id == &"req_wolves", "nel bosco quella che si fa nel bosco")
	_events.gathered.emit(load("res://data/items/resources/res_berry_base.tres"), 3)
	await create_timer(0.3).timeout
	_check(_title(tracker, "Raven") == "Bacche mature" and tracker.get_node("Panel/Rows/Raven/Text/Line/Count").text == "3/10", "raccolte tre bacche: mostra le bacche, 3/10")
	_events.place_entered.emit(_catalog.place(&"place_pine_forest"))
	_check(ravens.now().id == &"req_wolves", "in un luogo nuovo si riparte da quella del luogo")
	_save.place = "res://data/places/place_base.tres"
	var font: Font = tracker.get_node("Panel/Rows/Raven/Text/Line/Title").get_theme_font(&"font")
	var long: Array = ravens.all().filter(func(o: ObjectiveData) -> bool:
		return tracker._raven_hint(o).length() > tracker.HINT_MOST or font.get_string_size(o.title, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x > TITLE_MOST[int(o.quantity == 1)])
	_check(long.is_empty(), "titoli e righe delle richieste ci stanno %s" % [long.map(func(o: ObjectiveData) -> String: return tracker._raven_hint(o))])
	_saga.pin(load("res://data/recipes/recipe_tool_pickaxe_iron.tres"))
	await create_timer(0.3).timeout
	_progress.add_seal(1)
	await create_timer(0.3).timeout
	_check(tracker.get_node("%King").visible and _hint(tracker, "King").contains("nemico più forte"), "un sigillo: la riga del re dice dove sono gli altri («%s»)" % _hint(tracker, "King"))
	_check(tracker.get_node("Panel").get_global_rect().end.y < 440.0, "con tutte le righe resta sopra il joystick (%s)" % str(tracker.get_node("Panel").get_global_rect().end.y))
	for i in 2:
		_progress.add_seal(1)
	await create_timer(0.3).timeout
	_check(_hint(tracker, "King").contains("mappa del mondo"), "tre sigilli: dice di andare ad aprire («%s»)" % _hint(tracker, "King"))
	_progress.open_barrow(_catalog.place(&"place_barrow_hunter"))
	await create_timer(0.3).timeout
	_check(_hint(tracker, "King").contains("Vemund"), "porta aperta: dice chi aspetta («%s»)" % _hint(tracker, "King"))

	# Un passo da creare, imparato il Crafting: dice cosa manca e dove; i passi di andare e di trovare si segnano sulla mappa del mondo
	var before: Array = _saga.done.duplicate()
	_saga.pin(null)
	var hearth: int = _hearth.level
	_hearth.level = 7
	_progress.level = 30
	_go_to(&"saga_tannery")
	_check(_saga.hint(_saga.current()).begins_with("Ti manca: "), "la conceria: «%s»" % _saga.hint(_saga.current()))
	for item: Resource in _saga.thing_now().ingredients:
		player.inventory.add_item(item, _saga.thing_now().ingredients[item])
	_check(_saga.hint(_saga.current()).begins_with("C'è tutto"), "coi materiali nello zaino: «%s»" % _saga.hint(_saga.current()))
	player.inventory.add_item(load("res://data/items/build/build_tannery.tres"), 1)
	_check(_saga.hint(_saga.current()).begins_with("Ce l'hai"), "creata e non ancora posata: «%s»" % _saga.hint(_saga.current()))
	_go_to(&"saga_seals_green")
	_check(_ids(_saga.places_to_mark(_real_places())) == [&"place_pine_forest", &"place_stone_field"], "tre sigilli: segnate le due terre verdi")
	var kings: Array = _progress.kings.duplicate()
	_progress.kings.assign(_progress.KINGS.slice(0, 2))
	var frost: Resource = _catalog.place(&"place_barrow_frost")
	_go_to(&"saga_seals_red")
	_check(_ids(_saga.places_to_mark(_real_places())) == [&"place_dead_forest", &"place_iron_peaks"], "sigilli rossi: segnate tutte e due le terre rosse")
	for i in 3:
		_progress.add_seal(3, &"place_dead_forest")
	_check(_ids(_saga.places_to_mark(_real_places())) == [&"place_iron_peaks"], "tre dalla Foresta morta: resta segnata l'altra")
	await create_timer(0.3).timeout
	var bearer: GDScript = load("res://game/world/enemies/seal_bearer.gd")
	_check(tracker.get_node("Panel/Rows/King/Text/Line/Count").text == "2/3" and bearer.needs(frost)[0].contains("dai Picchi di ferro"), "nel segnalatore 2/3, e si sa da dove («%s»)" % bearer.needs(frost)[0])
	_go_to(&"saga_barrow_frost")
	_check(_saga.hint(_saga.current()).contains("dai Picchi di ferro") and &"place_iron_peaks" in _ids(_saga.places_to_mark(_real_places())),
			"«Scendi dal Gelido» senza quel sigillo: dice di andarlo a prendere («%s»)" % _saga.hint(_saga.current()))
	# Tutte le frasi che una porta può dire stanno in due righe
	var said: Array[String] = []
	for lands: Array in [[], [&"place_dead_forest"], [&"place_dead_forest", &"place_dead_forest"], [&"place_iron_peaks"], [&"place_iron_peaks", &"place_iron_peaks"]]:
		_forget_seals()
		for land: StringName in lands:
			_progress.add_seal(3, land)
		said.append_array(bearer.needs(frost))
	_progress.kings.assign(_progress.KINGS.slice(0, 3))
	_forget_seals()
	_hearth.level = 5
	said.append_array(bearer.needs(_catalog.place(&"place_barrow_nameless")))
	_hearth.level = 7
	_check(said.size() == 7 and said.all(func(line: String) -> bool: return line.length() <= tracker.HINT_MOST), "quello che manca a una porta sta in due righe\n        %s" % "\n        ".join(said))
	_forget_seals()
	_progress.kings.assign(kings)
	_go_to(&"saga_draugr")
	_check(_ids(_saga.places_to_mark(_real_places())) == [&"place_pine_forest"], "tre draugr: segnato il bosco")
	var wordy: Array = _saga.objectives().filter(func(o: ObjectiveData) -> bool: return o.text.length() > tracker.HINT_MOST)
	_check(wordy.is_empty(), "i passi della saga ci stanno in due righe %s" % [wordy.map(func(o: ObjectiveData) -> String: return o.text)])
	_hearth.level = hearth
	_saga.done.assign(before)
	_saga.changed.emit()

	# A saga finita il segnalatore non resta vuoto: mostra una richiesta
	var kept: Array = _saga.done.duplicate()
	_saga.done.assign(_saga.objectives().map(func(o: Resource) -> StringName: return o.id))
	_saga.changed.emit()
	await create_timer(6.0).timeout
	_check(_title(tracker, "Step") == _saga.ravens.now().title and not tracker.get_node("%Raven").visible, "saga finita: il segnalatore mostra «%s»" % _title(tracker, "Step"))
	_saga.done.assign(kept)
	_saga.changed.emit()

	# La pietra di casa e quella del bosco
	var home: Node = _main.map.find_child("Runestone", true, false)
	_check(home != null and home._use.active and home.stone.id == &"stone_home", "la pietra di casa si legge")
	var plot: Node = _main.map.get_node("BasePlot")
	_check(home != null and not plot.is_inside(home.global_position) if plot.has_method(&"is_inside") else home != null, "la pietra di casa sta fuori dal recinto")
	for expected in [&"stone_pine_1", &"stone_pine_2"]:
		_enter_pines()
		await process_frame
		var found: Array = _main.map.find_children("*", "StaticBody3D", true, false).filter(func(n: Node) -> bool: return n.get_script() == home_script())
		_check(found.size() == 1 and found[0].stone.id == expected, "nel bosco una pietra sola, non letta (%s)" % expected)
		if found.size() == 1:
			_saga.read_stone(found[0].stone)
	_enter_pines()
	await process_frame
	_check(_main.map.find_children("*", "StaticBody3D", true, false).filter(func(n: Node) -> bool: return n.get_script() == home_script()).is_empty(), "lette tutte: nel bosco nessuna pietra")


## Come nel gioco, la mappa di prima si toglie: due terreni accesi insieme dividono il materiale e il motore può cadere.
func _enter_pines() -> void:
	_main.get_node("World").remove_child(_main.map)
	_main.map.free()
	_main._load_place(load("res://data/places/place_pine_forest.tres"))


# --- prologo e finale -----------------------------------------------------

## Il gioco come lo vede chi gioca: i cartelli partono da soli, fermano il mondo e lo lasciano andare.
func _scenes() -> void:
	var stage: Node = _saga.stage
	var home: Resource = _catalog.place(&"place_base")
	_reset()
	_saga.plays_scenes = true
	_events.place_entered.emit(home)
	await process_frame
	_check(stage._on and paused, "partita nuova: il prologo ferma il gioco")
	var seconds := 0.0
	while stage._on and seconds < 30.0:
		await process_frame
		seconds += 1.0 / 60.0
	_check(seconds < 12.0 and not paused, "il prologo passa da solo in %.1f s" % seconds)
	_check(&"wake" in _saga.told, "poi Ásta dice da dove cominciare")
	_events.place_entered.emit(home)
	await process_frame
	_check(not stage._on, "tornando a casa il prologo non si ripete")

	_progress.beat_king(&"enemy_king_nameless")
	while not stage.get_node("%NameBox").visible:
		stage._tapped = true
		await process_frame
	stage._on_name_changed("A")
	_check(stage.get_node("%Carve").disabled, "un nome di una lettera non si incide")
	stage._take_name(stage.get_node("%Suggestions").get_child(0).text)
	_check(not stage.get_node("%Carve").disabled, "un nome proposto sì: %s" % stage.get_node("%NameEdit").text)
	stage._take_name("Runa")
	stage._confirm_name()
	while stage._on:
		stage._tapped = true
		await process_frame
	_check(_saga.hero_name == "Runa" and _saga.ending == 1 and not paused and Engine.time_scale == 1.0, "caduto il Senza Nome: il nome è scelto, si torna a giocare")
	_events.place_entered.emit(home)
	await process_frame
	_check(stage._on, "a casa si canta la saga")
	while stage._on:
		stage._tapped = true
		await process_frame
	_check(_saga.ending == 2 and not paused, "saga cantata, una volta sola")
	_check(_saga.next_king().is_empty() == false, "restano gli altri re da contare")

	# Tornando a casa c'è prima il caricamento: la saga aspetta che si veda il gioco
	var loading: CanvasLayer = _main.get_node("LoadingScreen")
	_saga.ending = 1
	loading.show()
	_events.place_entered.emit(home)
	await create_timer(1.0).timeout
	_check(not stage._on and not paused, "sotto il caricamento non si canta")
	loading.hide()
	await create_timer(0.5).timeout
	_check(stage._on, "finito il caricamento sì")
	while stage._on:
		stage._tapped = true
		await process_frame

	# Il re e il PG cadono insieme: il nome lo chiedono in due, si sceglie una volta sola e il gioco riparte
	_reset()
	_saga.started = true
	_progress.beat_king(&"enemy_king_nameless")
	_events.player_respawned.emit()
	var asked := 0
	var left := 60.0
	while left > 0.0 and (_saga.ending != 2 or stage._on):
		if stage.get_node("%NameBox").visible and not stage.get_node("%NameEdit").text:
			asked += 1
			stage._take_name("Runa")
			stage._confirm_name()
		stage._tapped = true
		await process_frame
		left -= 1.0 / 60.0
	await create_timer(3.5).timeout
	_check(asked == 1 and _saga.ending == 2 and not paused and not stage._on, "caduti insieme: un nome solo, poi si gioca (chiesto %d volte, finale %d)" % [asked, _saga.ending])
	_saga.plays_scenes = false


func home_script() -> Script:
	return load("res://game/world/runestone/runestone.gd")


func _title(tracker: Control, row: String) -> String:
	return tracker.get_node("Panel/Rows/%s/Text/Line/Title" % row).text


func _forget_seals() -> void:
	_progress.seals = {}
	for key: String in _progress.firsts.keys():
		if key.begins_with("seal:"):
			_progress.firsts.erase(key)


func _hint(tracker: Control, row: String) -> String:
	return tracker.get_node("Panel/Rows/%s/Text/Hint" % row).text


## La saga ferma a quel passo: fatti tutti quelli di prima.
func _go_to(id: StringName) -> void:
	var ids: Array = _ids(_saga.objectives())
	_saga.done.assign(ids.slice(0, ids.find(id)))
	_saga.changed.emit()


func _ids(things: Array) -> Array:
	return things.map(func(thing: Resource) -> StringName: return thing.id)


func _real_places() -> Array[PlaceData]:
	var out: Array[PlaceData] = []
	for id: StringName in _catalog.PLACES:
		out.append(load("res://data/places/%s.tres" % id))
	return out


func _check(ok: bool, what: String) -> void:
	if not ok:
		_errors += 1
	print("  %s  %s" % ["ok" if ok else "NO", what])
