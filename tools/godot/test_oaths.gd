extends SceneTree
## Prova headless dei giuramenti (docs/progression.md → «I giuramenti»): si aprono col sesto gradino, uno alla volta, tre col
## settimo; uno in più con l'oro dell'impresa. Nelle terre le regole valgono (nemici più forti e di più, notte, branco in metà
## tempo, niente cure, niente urli, vestiti che non proteggono), nella base e nei tumuli no. La Fama in più si mette da parte e
## arriva solo tornando vivi con un sigillo, una volta sola; con tre insieme il sigillo vale due; chi cade o torna senza la
## perde. Resta nel salvataggio anche a metà viaggio. Pannello: scegliere, giurare, sciogliere.
## timeout 170 Godot_Game_Engine_4.7.2_console.exe --headless --path . --fixed-fps 60 --script tools/godot/test_oaths.gd
## Esce con 0 se tutto passa (riga finale `OATHS ok`), 1 altrimenti.

const LAND := "res://data/places/place_dark_wood.tres"
const BASE := "res://data/places/place_base.tres"
const BARROW := "res://data/places/place_barrow_smith.tres"

var _fails := 0
var _main: Node
var _player: CharacterBody3D
var _oaths: Node
var _progress: Node
var _hearth: Node
var _notices: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var save_game: Node = root.get_node("SaveGame")
	save_game.path = "user://test_oaths/character.json"
	save_game.enabled = false
	_progress = root.get_node("Progress")
	_hearth = root.get_node("Hearth")
	_oaths = _hearth.oaths
	var events: GDScript = load("res://game/systems/events/game_events.gd")
	events.notice.connect(func(_icon: Texture2D, title: String, _text: String) -> void: _notices.append(title))
	events.announced_with.connect(func(title: String, _text: String, _icons: Array) -> void: _notices.append(title))
	change_scene_to_file("res://game/main/main.tscn")
	while current_scene == null:
		await process_frame
	_main = current_scene
	_player = _main.get_node("Player")
	while _player.process_mode == Node.PROCESS_MODE_DISABLED:
		await process_frame
	root.get_node("Saga").tallies["place:place_dark_wood"] = 5
	root.get_node("Saga").notches._got[&"place_dark_wood"] = [&"oath"]   # la sua Fama non c'entra con quella messa da parte
	for ring in [1, 2, 3]:
		_progress.firsts["ring:%d" % ring] = true

	# 1. Quando si aprono
	_hearth.level = 5
	_check(_oaths.most() == 0, "al quinto gradino non ci sono")
	_swear(["silence"])
	_check(_oaths.sworn.is_empty(), "e non si può giurare")
	_hearth.level = 6
	_check(_oaths.most() == 1, "al sesto uno alla volta")
	_hearth.level = 7
	_check(_oaths.most() == 3, "al settimo tre insieme")
	root.get_node("Saga").feats._reached[&"feat_oaths"] = 3
	_check(_oaths.most() == 4, "con l'oro della parola data quattro")
	root.get_node("Saga").feats._reached.erase(&"feat_oaths")

	# 2. Regole sul mondo: si confronta la stessa terra con e senza
	_go(LAND)
	var plain: int = _enemies().size()
	var hunt: float = _main.map.get_node("Hunt").seconds()
	_go(BASE)
	_swear(["blood", "night", "prey"])
	_check(not _oaths.out and not _oaths.active(), "a casa la promessa c'è, le regole no")
	_go(LAND)
	_check(_enemies().all(func(e: Node) -> bool: return is_equal_approx(e.might, 1.3)), "Sangue: i nemici valgono 1,3")
	_check(_enemies().size() > plain, "Notte fonda: %d nemici invece di %d" % [_enemies().size(), plain])
	_check(root.get_node("Seasons").atmosphere_at(load(LAND)).resource_path.ends_with("night.tres"), "Notte fonda: si parte col buio")
	_check(is_equal_approx(_main.map.get_node("Hunt").seconds(), hunt * 0.5), "Preda: il branco dopo %d s invece di %d" % [_main.map.get_node("Hunt").seconds(), hunt])

	# 3. La Fama si mette da parte e arriva tornando col sigillo; con tre insieme il sigillo vale due
	var worth: float = _oaths.sworn.reduce(func(sum: float, o: Resource) -> float: return sum + o.fame, 0.0)
	var before := _fame()
	_progress.add(200)
	var given := _fame() - before
	_check(is_equal_approx(_oaths.earned, given * worth), "da parte %.0f su %d di Fama" % [_oaths.earned, given])
	_check(_oaths.proven.is_empty() and get_nodes_in_group(&"seal_bearer").size() == 1, "il sigillo ce l'ha ancora qualcuno")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(_oaths._save()))
	_oaths._load(saved)
	_check(_oaths.out and _oaths.sworn.size() == 3 and is_equal_approx(_oaths.earned, given * worth), "chiudendo il gioco a metà viaggio la promessa resta")
	_oaths._here = load(LAND)
	var seals: int = _progress.seals_of(2)
	get_first_node_in_group(&"seal_bearer").get_parent().health.damage(1000000.0, _player.global_position)
	await _frames(3)
	_check(_oaths.proven.has(&"place_dark_wood") and _progress.seals_of(2) == seals + 1, "abbattuto chi lo porta: basta tornare")
	var due: int = roundi(_oaths.earned)
	before = _fame()
	_go(BASE)
	_check(_fame() - before == due, "a casa: +%d di Fama, quella messa da parte (%d)" % [_fame() - before, due])
	_check(_progress.seals_of(2) == seals + 2, "tre insieme: il sigillo vale due")
	_check(_notices.has("Parola mantenuta") and _oaths.sworn.is_empty() and not _oaths.out, "parola mantenuta, e si ricomincia da liberi")
	_check(_oaths.best[&"place_dark_wood"] == 3 and root.get_node("Saga").tally(&"oath") == 3, "il segno sulla terra, e l'impresa ne conta tre")
	before = _fame()
	_go(LAND)
	_go(BASE)
	_check(_fame() == before and _enemies_might_plain(), "il viaggio dopo è come sempre")

	# 4. Senza sigillo, e cadendo
	_swear(["silence"])
	_go(LAND)
	_progress.add(100)
	before = _fame()
	_notices.clear()
	_go(BASE)
	_check(_fame() == before and _notices.has("Giuramento non mantenuto") and _oaths.best[&"place_dark_wood"] == 3, "senza sigillo niente di più")
	_swear(["silence"])
	_go(LAND)
	_progress.add(100)
	due = roundi(_oaths.earned)
	events.player_died.emit(load(LAND))
	_check(_oaths.broken == due and due > 0 and _oaths.sworn.is_empty(), "chi cade la perde: %d" % _oaths.broken)
	events.player_died.emit(load(LAND))
	_check(_oaths.broken == -1, "la morte dopo, senza promesse, non ne parla")

	# 5. Regole sul PG
	_go(BASE)
	for path in ["wear_coat_studded", "wear_trousers_studded"]:
		var piece: Resource = load("res://data/items/wear/%s.tres" % path)
		_player.inventory.add_item(piece)
		_player.wear_item(piece)
	var armor: float = _player.stats.value(0)
	_swear(["bare", "fast", "silence"])
	_check(armor > 0.0 and is_equal_approx(_player.health.defense, armor), "a casa i vestiti proteggono ancora (%.0f)" % armor)
	_go(LAND)
	_check(is_equal_approx(_player.health.defense, armor - _player.equipment.get_stat(0)), "Petto nudo: difesa %.0f" % _player.health.defense)
	var salve := _heal_item()
	_player.inventory.add_item(salve)
	_player.health.health = 10.0
	_check(not _player.can_use_now(salve) and "giurato" in _player.why_not(salve), "Digiuno: «%s»" % _player.why_not(salve))
	_progress.learn(&"galdr_fire") if _progress.song(&"galdr_fire") else _progress.learn(_progress.all_songs()[0].id)
	_check(not _player.galdr.sing(), "Silenzio: niente urli")
	_go(BARROW)
	_check(not _oaths.active() and is_equal_approx(_player.health.defense, armor), "nei tumuli non valgono")
	_go(LAND)
	_go(BASE)
	_check(is_equal_approx(_player.health.defense, armor) and _player.can_use_now(salve), "a casa tutto come prima")

	# 6. Il pannello
	var hud: Node = _main.get_node("Hud")
	var panel: Control = hud.open_panel(&"HearthPanel")
	panel._show_tab(&"oaths")
	await _frames(3)
	var tab: Control = panel.get_node("%Body").get_child(0)
	_check(tab._cards.size() == 6 and panel.get_node("%Oaths").visible, "sei schede")
	var cards: Array = tab._cards.values()
	for i in 4:
		cards[i].pressed.emit()
	_check(tab._picked.size() == 3 and not tab._picked.has(tab._cards.keys()[0]), "il quarto prende il posto del primo")
	tab._on_pressed()
	_check(_oaths.sworn.size() == 3 and not panel.visible, "giurato, e il pannello si chiude")
	hud.open_panel(&"HearthPanel")
	panel._show_tab(&"oaths")
	panel.get_node("%Body").get_child(0)._on_pressed()
	_check(_oaths.sworn.is_empty(), "a casa si scioglie")
	print("OATHS ok" if _fails == 0 else "OATHS %d errori" % _fails)
	quit(0 if _fails == 0 else 1)


func _swear(ids: Array) -> void:
	var list: Variant = _oaths.sworn.duplicate()
	list.assign(_oaths.all().filter(func(o: Resource) -> bool: return String(o.id).trim_prefix("oath_") in ids))
	_oaths.swear(list)


## Come «Entra» dalla mappa del mondo.
func _go(path: String) -> void:
	var where: Resource = load(path)
	_main.get_node("World").remove_child(_main.map)
	_main.map.free()
	_main._load_place(where)
	(load("res://game/systems/events/game_events.gd") as GDScript).place_entered.emit(where)


func _enemies() -> Array[Node]:
	return _main.map.get_node("Props/Enemies").get_children()


func _enemies_might_plain() -> bool:
	return _oaths.factor(load(LAND), &"enemy_might") == 1.0


func _heal_item() -> Resource:
	for file in ResourceLoader.list_directory("res://data/items/consumables/"):
		var item: Resource = load("res://data/items/consumables/" + file)
		if item.heal > 0.0 and not item.is_food:
			return item
	return null


## Fama in tutto, livelli compresi.
func _fame() -> int:
	var total: int = _progress.fame
	for n in range(1, _progress.level):
		total += _progress.cost(n)
	return total


func _frames(count: int) -> void:
	for i in count:
		await physics_frame


func _check(ok: bool, what: String) -> void:
	print("  %s  %s" % ["ok" if ok else "NO", what])
	_fails += int(not ok)
