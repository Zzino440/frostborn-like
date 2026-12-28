extends SceneTree
## Prova headless delle fondamenta della progressione (docs/progression.md): giornate e neve, focolare che apre le stazioni,
## re che aprono le terre, sigilli dei tumuli, Fama e livelli, rune guadagnate, saga che si conta da sola, salvataggio delle
## parti, partita vecchia che trova il focolare acceso, giornata che passa uscendo da una zona, Forza, registro dei pannelli
## dell'HUD, ricette dalla cartella, usura nelle caselle.
## timeout 90 Godot_Game_Engine_4.7.2_console.exe --headless --path . --fixed-fps 60 --script tools/godot/test_foundation.gd
## Scrive su un file di prova (user://test_foundation/), mai sul salvataggio vero.

const SAVE := "user://test_foundation/character.json"
const WOOD: Resource = preload("res://data/items/resources/res_wood_base.tres")
const AXE: Resource = preload("res://data/items/tools/tool_axe_base.tres")

var PINE: Resource                      ## caricati in _run: tirano dentro le mappe, che usano gli autoload
var HOME: Resource
var _errors := 0
var _main: Node
var _save: Node
var _seasons: Node
var _progress: Node
var _saga: Node
var _hearth: Node


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	PINE = load("res://data/places/place_pine_forest.tres")
	HOME = load("res://data/places/place_base.tres")
	_save = root.get_node("SaveGame")
	_seasons = root.get_node("Seasons")
	_progress = root.get_node("Progress")
	_saga = root.get_node("Saga")
	_hearth = root.get_node("Hearth")
	_save.path = SAVE
	DirAccess.make_dir_recursive_absolute(SAVE.get_base_dir())
	for f in [SAVE, SAVE + ".bak"]:   # senza il file si riparte dal .bak
		DirAccess.remove_absolute(f)
	_calendar()
	_hearth_and_kings()
	_levels()
	_saga_counts()
	_recipes()
	await _saving()
	await _in_game()
	print("FOUNDATION %s" % ("ok" if _errors == 0 else "%d errori" % _errors))
	quit(0 if _errors == 0 else 1)


## Il tempo: una giornata a uscita, ogni tanto nevica, il gelo solo nei luoghi freddi.
func _calendar() -> void:
	_seasons._load({})
	_check(not _seasons.is_winter() and _seasons.snow_at(HOME) == 0.0, "partita nuova: niente neve")
	var snowy := 0
	for i in _seasons.GREEN_DAYS + _seasons.SNOW_DAYS:
		snowy += int(_seasons.is_winter())
		_seasons.pass_day()
	_check(snowy == _seasons.SNOW_DAYS and not _seasons.is_winter(), "nevica %d giornate, poi smette da sola" % snowy)
	_seasons._load({"days": _seasons.GREEN_DAYS})
	_check(_seasons.snow_at(PINE) > 0.4 and _seasons.frost_at(PINE) == 0.0, "neve nel bosco, ma non si gela")
	_seasons._load({})


## Il focolare apre stazioni e bauli un gradino alla volta; i re aprono le terre; i sigilli i tumuli.
func _hearth_and_kings() -> void:
	_hearth._load({})
	_progress._load({})
	_check(_hearth.level == 0 and not _hearth.is_lit(), "partita nuova: focolare spento")
	var bench: Resource = load("res://data/build/build_workbench.tres")
	var forge: Resource = load("res://data/build/build_forge.tres")
	_check(not _hearth.allows(bench), "focolare spento: niente banco")
	_hearth.raise()
	_check(_hearth.level == 1 and _hearth.allows(bench) and not _hearth.allows(forge), "acceso: banco sì, fucina no")
	var chests: int = _hearth.max_chests()
	while _hearth.can_raise():
		_hearth.raise()
	_check(_hearth.next() != null and _hearth.next().king == _progress.KINGS[0], "si ferma dove serve il primo re (gradino %d)" % _hearth.level)
	_check(_hearth.max_chests() > chests, "col focolare più alto più bauli (%d)" % _hearth.max_chests())

	var far: Resource = load("res://data/places/place_dark_wood.tres")
	_check(far.kings_needed == 1 and not _progress.is_open(far) and _progress.why_closed(far) != "", "terre arancioni chiuse finché il primo re regna")
	var runes: int = _progress.runes_earned()
	_progress.beat_king(_progress.KINGS[0])
	_progress.beat_king(_progress.KINGS[0])
	_check(_progress.kings.size() == 1 and _progress.runes_earned() == mini(runes + 1, _progress.runes().size()), "un re conta una volta sola e dà una runa")
	_check(_progress.words_known() == 2 and _progress.slots.size() == 1, "col primo re una parola in più per gli urli, il pulsante resta uno")

	var barrow: Resource = load("res://game/world/world_map/place_data.gd").new()
	barrow.id = &"place_barrow_test"
	barrow.kind = 3
	barrow.difficulty = 1
	_check(_progress.seals_needed(barrow) == 3 and not _progress.open_barrow(barrow), "tumulo: 3 sigilli, senza non si apre")
	for i in 4:
		_progress.add_seal(1)
	_check(_progress.open_barrow(barrow) and _progress.seals_of(1) == 1 and _progress.seals_needed(barrow) == 1, "aperto con 3, poi ne basta 1")
	var data: Dictionary = JSON.parse_string(JSON.stringify(_progress._save()))
	_progress._load({})
	_progress._load(data)
	_check(_progress.kings.size() == 1 and _progress.seals_of(1) == 1 and _progress.seals_needed(barrow) == 1, "re e sigilli salvati e riletti")
	_progress._load({})
	_hearth._load({})
	_last_doors()


## Il finale non si salta: il Tumulo del Gelo vuole un sigillo da ognuna delle due terre rosse, la porta senza nome il focolare 6.
func _last_doors() -> void:
	var bearer: GDScript = load("res://game/world/enemies/seal_bearer.gd")
	var frost: Resource = load("res://data/places/place_barrow_frost.tres")
	var dead: Resource = load("res://data/places/place_dead_forest.tres")
	var peaks: Resource = load("res://data/places/place_iron_peaks.tres")
	for king in 2:
		_progress.beat_king(_progress.KINGS[king])
	_check("Foresta morta" in bearer.needs(frost)[0] and "Picchi di ferro" in bearer.needs(frost)[0], "Tumulo del Gelo: «%s»" % bearer.needs(frost)[0])
	for i in 4:
		_progress.add_seal(3, dead.id)
	_check(_progress.seals_counted(frost) == 2 and not _progress.open_barrow(frost) and _progress.seals_of(3) == 4, "quattro dalla stessa terra contano per due, e restano")
	_check("Picchi di ferro" in bearer.needs(frost)[0] and not "Foresta" in bearer.needs(frost)[0], "dice da dove manca: «%s»" % bearer.needs(frost)[0])
	_check(_progress.wants_seal(frost, peaks) and not _progress.wants_seal(frost, dead), "nelle cripte il sigillo c'è solo dove serve")
	_progress._load(JSON.parse_string(JSON.stringify(_progress._save())))
	_check(_progress.lands_missing(frost).keys() == [peaks.id], "da quali terre vengono resta nel salvataggio")
	_progress.add_seal(3, peaks.id)
	_check(bearer.needs(frost).is_empty() and _progress.open_barrow(frost) and _progress.seals_of(3) == 2, "col primo dai Picchi si apre, e ne spende tre")
	_check(_progress.seals_needed(frost) == 1 and _progress.lands_missing(frost).is_empty(), "poi ne basta uno, da dove si vuole")

	var last: Resource = load("res://data/places/place_barrow_nameless.tres")
	_progress.beat_king(_progress.KINGS[2])
	_check(bearer.door(3).id == last.id, "caduto Skarde i sigilli rossi servono alla quarta porta")
	_progress.add_seal(3, dead.id)
	_hearth.level = 5
	_check(_progress.seals_counted(last) == 3 and not _progress.open_barrow(last), "tre sigilli e focolare 5: la porta senza nome resta chiusa")
	_check(bearer.needs(last).size() == 1 and "gradino 6" in bearer.needs(last)[0], "e lo dice: «%s»" % bearer.needs(last)[0])
	_hearth.level = 6
	_check(bearer.needs(last).is_empty() and _progress.open_barrow(last), "col focolare 6 si apre")
	_hearth.level = 3
	_progress.add_seal(3)
	_check(_progress.can_open(last), "e le volte dopo non lo chiede più")

	# Chi giocava prima: i sigilli non sanno da dove vengono, ma se bastavano bastano ancora; con meno, si va avanti da lì
	_progress._load({"kings": ["enemy_king_hunter", "enemy_king_smith"], "seals": {"3": 3}, "firsts": ["ring:3"]})
	_check(_progress.can_open(frost), "salvataggio di prima con tre sigilli rossi: la porta si apre come allora")
	_progress._load({"kings": ["enemy_king_hunter", "enemy_king_smith"], "seals": {"3": 2}, "firsts": ["ring:3"]})
	_check(_progress.seals_counted(frost) == 1, "con due se ne contano uno, e servono le due terre")
	for land: Resource in [dead, peaks]:
		_progress.add_seal(3, land.id)
	_check(_progress.can_open(frost), "presi quelli, si apre")
	_progress._load({"kings": ["enemy_king_hunter", "enemy_king_smith", "enemy_king_frost"], "seals": {"3": 1}, "firsts": ["ring:3", "open:place_barrow_frost", "open:place_barrow_nameless"]})
	_hearth.level = 4
	_check(_progress.can_open(frost) and _progress.can_open(last), "porte già aperte una volta: un sigillo e basta, col focolare che si ha")
	_progress._load({})
	_hearth._load({})


func _levels() -> void:
	_progress._load({})
	_check(_progress.level == 1 and _progress.runes_earned() == 0, "livello 1, nessuna runa")
	_progress.add(300)   # 100 + 200
	_check(_progress.level == 3 and _progress.fame == 0, "300 di Fama: livello 3")
	_check(_progress.runes_earned() == mini(1, _progress.runes().size()), "al livello 3 la prima runa")
	_check(_progress.stat(2) == 6.0, "+3 di vita a livello")
	var all: int = range(1, 25).reduce(func(sum: int, at: int) -> int: return sum + _progress.cost(at), 0)
	_progress.add(all - 300)
	_check(all == 74100 and _progress.level == 25 and _progress.fame == 0, "%d di Fama: livello 25 (%d)" % [all, _progress.level])
	_check(_progress.first("prova") and not _progress.first("prova"), "prima volta: una volta sola")
	_progress._load({})


## I conti partono dall'inizio e un obiettivo già fatto si chiude da solo.
func _saga_counts() -> void:
	_saga._load({})
	var gathered: Signal = load("res://game/systems/events/game_events.gd").gathered
	gathered.emit(WOOD, 3)
	_check(_saga.tally(&"gathered", &"res_wood_base") == 3 and _saga.tally(&"gathered") == 3, "la saga conta la legna")
	_saga._load({})
	_progress._load({})


func _recipes() -> void:
	var book: Script = load("res://game/systems/crafting/recipe_book.gd")
	var files := Array(DirAccess.get_files_at("res://data/recipes")).filter(func(f: String) -> bool: return f.ends_with(".tres"))
	_check(book.all().size() == files.size() and files.size() > 20, "ricette dalla cartella: %d" % files.size())
	var order: Array = book.all().map(func(r: Resource) -> int: return r.category)
	var sorted := order.duplicate()
	sorted.sort()
	_check(order == sorted, "ricette in ordine di categoria")


## Le parti si salvano e tornano; un salvataggio senza `parts` è di chi ha già giocato: focolare acceso.
func _saving() -> void:
	_save.enabled = true
	_hearth._load({"level": 2})
	_seasons.pass_day()
	_progress.add(150)
	_saga.note(&"chest", &"", 4)
	await process_frame
	change_scene_to_file("res://game/main/main.tscn")
	await _ready_main()
	_check(not _hearth.is_lit() and _seasons.days == 0, "partita nuova: tutto da zero (il file non c'è)")
	_check(_main.get_node("Player").inventory.slots.all(func(s: RefCounted) -> bool: return s.item == null), "si parte a mani vuote")
	_hearth.raise()
	_seasons.pass_day()
	_progress.add(150)
	_saga.note(&"chest", &"", 4)
	_save.save()
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	_check(data.parts.seasons.days == 1.0 and data.parts.hearth.level == 1.0 and data.parts.progress.level == 2.0
			and data.parts.saga.tallies["chest:"] == 4.0, "parti scritte nel file")
	_seasons._load({})
	_progress._load({})
	_saga._load({})
	_hearth._load({})
	_save.load_data()
	_check(_seasons.days == 1 and _hearth.level == 1 and _progress.level == 2 and _saga.tally(&"chest") == 4, "parti rilette dal file")
	data.erase("parts")
	var file := FileAccess.open(SAVE, FileAccess.WRITE)
	file.store_string(JSON.stringify(data))
	file.close()
	_save.load_data()
	_check(_hearth.level >= 1, "salvataggio di prima del focolare: lo trova acceso (gradino %d)" % _hearth.level)
	_save.enabled = false


func _in_game() -> void:
	var player: Node = _main.get_node("Player")
	var hud: Node = _main.get_node("Hud")
	_progress._load({"level": 5})
	_check(player.health.max_health == 112.0, "livello 5: 112 di vita (%.0f)" % player.health.max_health)
	_check(player.power() == 5 and player.power() == _progress.level, "a mani vuote la Forza è il livello")
	_progress._load({})
	for panel: StringName in [&"HeroPanel", &"SagaPanel", &"HearthPanel", &"TraderPanel", &"GiftPanel", &"DeathPanel"]:
		var opened: Control = hud.open_panel(panel)
		_check(opened.visible and opened._player == player and hud._screens.has(opened), "pannello %s: si apre ed è legato al PG" % panel)
	hud._toggle(hud._inventory, true)
	_check(hud._panels.filter(func(p: Control) -> bool: return p.visible) == [hud._inventory], "uno solo aperto alla volta")
	_check(hud.close_panels() and not hud.close_panels(), "chiudi tutto: dice se c'era qualcosa")

	# Usura: la casella mostra quanto resta, il primo slot rapido quello dell'arma in mano
	player.inventory.add_item(WOOD, 5)
	player.inventory.add_item(AXE, 1)
	player.inventory.slots[1].wear = AXE.durability * 0.5 if player.inventory.slots[1].item == AXE else 0.0
	hud._toggle(hud._inventory, true)
	await process_frame
	await process_frame
	_check(is_equal_approx(hud._inventory._slots[1].condition, 0.5), "accetta a metà: barra a metà (%.2f)" % hud._inventory._slots[1].condition)
	hud.close_panels()

	# Giornata: passa uscendo da una zona dopo 90 s, una volta sola a visita
	_seasons._load({})
	_main.map.free()   # come nel gioco: due terreni insieme dividono il materiale e il motore può cadere
	_main._load_place(PINE)
	await process_frame
	var before: int = _seasons.days
	_main._stay = 10.0
	_main._end_day(false)
	_check(_seasons.days == before, "uscita dopo 10 s: la giornata non passa")
	_main._stay = 120.0
	_main._end_day(false)
	_main._end_day(true)
	_check(_seasons.days == before + 1, "uscita dopo 2 minuti: passa una giornata, una sola")
	var enemies: int = _main.map.get_node("Props/Enemies").get_child_count()
	_check(enemies >= 3 and enemies <= 7, "prima visita al bosco: pochi nemici (%d)" % enemies)


func _ready_main() -> void:
	while current_scene == null:
		await process_frame
	_main = current_scene
	while _main.get_node("LoadingScreen").visible:
		await process_frame


func _check(ok: bool, what: String) -> void:
	if not ok:
		_errors += 1
	print("  %s  %s" % ["ok" if ok else "NO", what])
