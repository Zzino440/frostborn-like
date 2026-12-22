extends SceneTree
## Prova headless delle fondamenta della progressione (docs/progression.md, docs/winter.md): calendario (giornate, fasi,
## inverno chiamato, fuoco acceso), Fama e livelli, rune guadagnate, saga che si conta da sola, salvataggio delle parti,
## partita vecchia che salta il prologo, giornata che passa uscendo da una zona, registro dei pannelli dell'HUD, ricette
## dalla cartella, usura nelle caselle.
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


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	PINE = load("res://data/places/place_pine_forest.tres")
	HOME = load("res://data/places/place_base.tres")
	_save = root.get_node("SaveGame")
	_seasons = root.get_node("Seasons")
	_progress = root.get_node("Progress")
	_saga = root.get_node("Saga")
	_save.path = SAVE
	DirAccess.make_dir_recursive_absolute(SAVE.get_base_dir())
	DirAccess.remove_absolute(SAVE)
	_calendar()
	_levels()
	_saga_counts()
	_recipes()
	await _saving()
	await _in_game()
	print("FOUNDATION %s" % ("ok" if _errors == 0 else "%d errori" % _errors))
	quit(0 if _errors == 0 else 1)


## L'anno: prologo, disgelo, fasi nell'ordine giusto, inverno che non finisce da solo, fuoco che apre l'anno nuovo.
func _calendar() -> void:
	_seasons._load({})
	_check(not _seasons.begun and _seasons.snow_at(HOME) > 0.5, "partita nuova: prologo con la neve")
	_check(_seasons.frost_at(PINE) == 0.0, "nel prologo non si gela")
	_seasons.raise_hearth()
	_check(_seasons.begun and _seasons.hearth_level == 1 and _seasons.snow_at(HOME) == 0.0, "focolare acceso: disgelo")
	var seen := []
	for i in _seasons.year_length():
		if seen.is_empty() or seen[-1] != _seasons.phase():
			seen.append(_seasons.phase())
		if i < _seasons.year_length() - 1:
			_seasons.pass_day()
	_check(seen == [0, 1, 2, 3], "fasi in ordine: %s" % [seen])
	_check(_seasons.trial_open() and _seasons.days_to_winter() == 0, "ultima giornata d'inverno: colle aperto")
	_seasons.pass_day()
	_check(_seasons.is_winter() and _seasons.trial_open(), "l'inverno dura finché non si accende il fuoco")
	_check(_seasons.snow_at(PINE) > 0.4 and _seasons.frost_at(PINE) > 0.0, "d'inverno neve e gelo nel bosco")
	_check(_seasons.frost_at(HOME) == 0.0, "nella base non si gela")
	_seasons.light_fire()
	_check(_seasons.fires == 1 and _seasons.year == 2 and _seasons.day == 1 and _seasons.thaw_day, "fuoco acceso: anno nuovo, disgelo")
	_seasons.pass_day()
	_check(not _seasons.thaw_day, "il disgelo dura una giornata")
	_seasons.call_winter()
	_check(_seasons.is_winter() and _seasons.phase_day() == 1, "inverno chiamato: prima giornata d'inverno")
	_check(_seasons.add_wood(25) == 25 and _seasons.pass_day().wood_burnt == 10 and _seasons.hearth_wood == 15, "d'inverno il focolare brucia 10 legna")
	for i in 3:
		_seasons.pass_day()
	_check(_seasons.hearth_wood == 0 and not _seasons.hearth_lit(), "legna finita: focolare spento")


func _levels() -> void:
	_seasons._load({"begun": true})
	_progress._load({})
	_check(_progress.level == 1 and _progress.runes_earned() == 0, "livello 1, nessuna runa")
	_progress.add(300)   # 100 + 200
	_check(_progress.level == 3 and _progress.fame == 0, "300 di Fama: livello 3")
	_check(_progress.runes_earned() == mini(1, _progress.runes().size()), "al livello 3 la prima runa")
	_check(_progress.stat(2) == 6.0, "+3 di vita a livello")
	_progress.add(30000 - 300)
	_check(_progress.level == 25, "30.000 di Fama: livello 25 (%d)" % _progress.level)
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


## Le parti si salvano e tornano; un salvataggio senza `parts` è di chi ha già giocato: niente prologo.
func _saving() -> void:
	_save.enabled = true
	_seasons._load({})
	_seasons.raise_hearth()
	_seasons.pass_day()
	_progress.add(150)
	_saga.note(&"chest", &"", 4)
	await process_frame
	change_scene_to_file("res://game/main/main.tscn")
	await _ready_main()
	_check(not _seasons.begun, "partita nuova: tutto da zero (il file non c'è)")
	_seasons.raise_hearth()
	_seasons.pass_day()
	_progress.add(150)
	_saga.note(&"chest", &"", 4)
	_save.save()
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	_check(data.parts.seasons.day == 2.0 and data.parts.progress.level == 2.0 and data.parts.saga.tallies["chest:"] == 4.0, "parti scritte nel file")
	_seasons._load({})
	_progress._load({})
	_saga._load({})
	_save.load_data()
	_check(_seasons.day == 2 and _seasons.begun and _progress.level == 2 and _saga.tally(&"chest") == 4, "parti rilette dal file")
	data.erase("parts")
	var file := FileAccess.open(SAVE, FileAccess.WRITE)
	file.store_string(JSON.stringify(data))
	file.close()
	_save.load_data()
	_check(_seasons.begun and _seasons.hearth_level == 1 and _seasons.day == 1, "salvataggio di prima delle stagioni: niente prologo")
	_save.enabled = false


func _in_game() -> void:
	var player: Node = _main.get_node("Player")
	var hud: Node = _main.get_node("Hud")
	_progress._load({"level": 5})
	_check(player.health.max_health == 112.0, "livello 5: 112 di vita (%.0f)" % player.health.max_health)
	_progress._load({})
	for panel: StringName in [&"HeroPanel", &"SagaPanel", &"HearthPanel", &"TraderPanel", &"GiftPanel", &"DeathPanel"]:
		var opened: Control = hud.open_panel(panel)
		_check(opened.visible and opened._player == player and hud._screens.has(opened), "pannello %s: si apre ed è legato al PG" % panel)
	hud._toggle(hud._inventory, true)
	_check(hud._panels.filter(func(p: Control) -> bool: return p.visible) == [hud._inventory], "uno solo aperto alla volta")
	_check(hud.close_panels() and not hud.close_panels(), "chiudi tutto: dice se c'era qualcosa")

	# Usura: la casella mostra quanto resta, il primo slot rapido quello dell'arma in mano
	player.inventory.slots[1].wear = AXE.durability * 0.5 if player.inventory.slots[1].item == AXE else 0.0
	hud._toggle(hud._inventory, true)
	await process_frame
	await process_frame
	_check(is_equal_approx(hud._inventory._slots[1].condition, 0.5), "accetta a metà: barra a metà (%.2f)" % hud._inventory._slots[1].condition)
	hud.close_panels()

	# Giornata: passa uscendo da una zona dopo 90 s, una volta sola a visita
	_seasons._load({"begun": true})
	_main._load_place(PINE)
	await process_frame
	var before: int = _seasons.day
	_main._stay = 10.0
	_main._end_day(false)
	_check(_seasons.day == before, "uscita dopo 10 s: la giornata non passa")
	_main._stay = 120.0
	_main._end_day(false)
	_main._end_day(true)
	_check(_seasons.day == before + 1, "uscita dopo 2 minuti: passa una giornata, una sola")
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
